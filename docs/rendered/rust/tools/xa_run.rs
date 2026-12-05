// [Alien pure view (rust) | 222 fns, 0 structs | 92 effectful]
// effects: sys-exec=35, io=6
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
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
        let cat_bin = (if al_truthy(xar_executable_p("/usr/bin/cat")) { "/usr/bin/cat" } else { "/bin/cat" });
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
    } else if al_truthy(pred(al_at(s, i))) {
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
    } else if al_truthy(xar_bad_ctrl_byte_p(al_at(s, i))) {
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
    } else if al_truthy(xar_ws_byte_p(al_at(s, al_wrap((hi - 1))))) {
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
    if al_truthy(head(r)) {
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
            al_truthy(string_eq_at(buf, pos, name))) {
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
        if (uid_line.is_none() && (llen >= 4) && al_truthy(string_eq_at(buf, pos, "Uid:"))) {
            xar_parse_proc_status_loop(buf, nxt, n, (&buf[al_wrap((pos + 4))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), cap_line)
        } else if (cap_line.is_none() && (llen >= 7) && al_truthy(string_eq_at(buf, pos, "CapEff:"))) {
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
                (!(al_truthy(xar_uint_str_p(nth(0, utoks))))) ||
                (!(al_truthy(xar_uint_str_p(nth(1, utoks))))) ||
                (!(al_truthy(xar_uint_str_p(nth(3, utoks))))) ||
                (!(cap_s.len() == 16)) ||
                (!(al_truthy(xar_str_all_bytes_loop(cap_s, 0, 16, xar_hex_char_p))))) {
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
            } else if (!(al_truthy(xar_mount_prefix_at_p(buf, mp_s, mp_e, p, plen)))) {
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
                if (mid.is_none() || pid.is_none() || tail_2.is_none() || al_truthy(has_bs)) {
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
        if ((mlen == 1) && ((pid == mid) || (!(al_truthy(xar_mount_has_mid_p(cands, pid)))))) {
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
        if al_truthy(ambig) {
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
        (!al_truthy(xar_abs_path_p(canon_path))) ||
        al_truthy(xar_has_bad_ctrl_p(canon_path)) ||
        al_truthy(xar_str_contains_p(canon_path, " ")) ||
        al_truthy(xar_str_contains_p(canon_path, "\\"))) {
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
    if al_truthy(head(r)) {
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
        if ((olen == tlen) && al_truthy(xar_match_at_loop(opts, pos, target, 0, tlen))) {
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
            (!(al_truthy(xar_mount_has_opt_loop(opts, 0, opts.len(), "noexec", 6)))) &&
            (!(al_truthy(xar_mount_has_opt_loop(sb_opts, 0, sb_opts.len(), "noexec", 6))))
        )
    }
}

/// Check whether a sys-stat or sys-lstat tuple represents a regular file (S_IFREG).
pub fn xar_reg_stat_p(st: Val) -> Val {
    ((!st.is_none()) && ((!(al_truthy(nth(3, st)))) && ((nth(2, st) & 61440) == 32768)))
}

/// Check whether a sys-stat or sys-lstat tuple represents a directory (S_IFDIR).
pub fn xar_dir_stat_p(st: Val) -> Val {
    ((!st.is_none()) && ((!(nth(3, st)).is_none()) && ((nth(2, st) & 61440) == 16384)))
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
    ((!st.is_none()) && ((!(al_truthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0))))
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
    if (!al_truthy(xar_reg_stat_p(st))) {
        None
    } else if ((nth(2, st) & 73) == 0) {
        None
    } else if ((nth(2, st) & 73) == 73) {
        let rp = xar_realpath(path);
        if ((!rp.is_none()) && al_truthy(xar_mount_exec_ok_p(mnts, rp))) {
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
        al_truthy(xar_abs_path_p(al_vec_get_or(r, 1, None)))) {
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
        if (al_truthy(want_dir) && (!al_truthy(xar_dir_stat_p(xar_try_lstat(cur))))) {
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
            if (!al_truthy(xar_dir_stat_p(xar_try_lstat(cur)))) {
                None
            } else {
                xar_realpath_loop(xar_dirname(cur), rem, hops, want_dir)
            }
        } else {
            let next = xar_path_join(cur, seg);
            let st = xar_try_lstat(next);
            if al_truthy(xar_symlink_stat_p(st)) {
                let tgt = sys_readlink(next);
                if (tgt.is_none() || (tgt.len() == 0) || al_truthy(xar_has_bad_ctrl_p(tgt))) {
                    None
                } else {
                    let ttrail = ((tgt.len() > 1) && (al_at(tgt, al_wrap((tgt.len() - 1))) == 47));
                    let nwant = (if rem.is_none() { (if al_truthy(want_dir) { want_dir } else { ttrail }) } else { want_dir });
                    let tsegs = xar_split_slashes(tgt);
                    if al_truthy(xar_abs_path_p(tgt)) {
                        xar_realpath_loop("/", append(tsegs, rem), al_wrap((hops + 1)), nwant)
                    } else {
                        xar_realpath_loop(cur, append(tsegs, rem), al_wrap((hops + 1)), nwant)
                    }
                }
            } else if rem.is_none() {
                if (al_truthy(want_dir) && (!al_truthy(xar_dir_stat_p(st)))) {
                    None
                } else {
                    next
                }
            } else if al_truthy(xar_dir_stat_p(st)) {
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
    if (path.is_none() || (path.len() == 0) || al_truthy(xar_has_bad_ctrl_p(path))) {
        None
    } else {
        let want_dir = ((path.len() > 1) && (al_at(path, al_wrap((path.len() - 1))) == 47));
        if al_truthy(xar_abs_path_p(path)) {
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
            al_truthy(xar_abs_path_p(pwd_raw)) &&
            (!al_truthy(xar_has_bad_ctrl_p(pwd_raw)))) {
            let pwd_clean = xar_strip_trailing_slashes(pwd_raw, pwd_raw.len());
            if ((!al_truthy(xar_has_dot_seg_p(xar_split_slashes(pwd_clean)))) &&
                al_truthy(xar_dir_p(pwd_clean)) &&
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
            if al_truthy(xar_symlink_stat_p(st)) {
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
            if al_truthy(xar_symlink_stat_p(st)) {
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
    } else if al_truthy(xar_has_bad_ctrl_p(path)) {
        path
    } else {
        let clean = xar_strip_trailing_slashes(path, path.len());
        if al_truthy(xar_abs_path_p(clean)) {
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
    } else if al_truthy(xar_has_bad_ctrl_p(path)) {
        path
    } else {
        let clean = xar_strip_trailing_slashes(path, path.len());
        if al_truthy(xar_abs_path_p(clean)) {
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
    if ((!lnk.is_none()) && (lnk.len() > 1) && al_truthy(xar_abs_path_p(lnk))) {
        lnk
    } else if al_truthy(xar_abs_path_p(argv0)) {
        let rp = xar_realpath(argv0);
        if (!rp.is_none()) {
            rp
        } else {
            argv0
        }
    } else if ((argv0.len() > 0) && (string_find(argv0, "/", 0) >= 0)) {
        let rp = xar_realpath(argv0);
        if (stringp(rp) && al_truthy(xar_abs_path_p(rp))) {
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
    if (((p == "/tmp") || (p == "/var")) && al_truthy(xar_host_is_macos_p())) {
        let r = xa_try(
            (|| {
                sys_readlink(p)
            })
        );
        let tg = (if al_eq(al_at(r, 0), sym("ok")) { al_at(r, 1) } else { None });
        let phys = concat("/private", p);
        if (stringp(tg) &&
            ((tg == concat("private", p)) || (tg == phys)) &&
            (!al_truthy(xar_symlink_stat_p(xar_try_lstat("/private")))) &&
            (!al_truthy(xar_symlink_stat_p(xar_try_lstat(phys)))) &&
            al_truthy(xar_dir_p(phys))) {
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
pub fn xar_sh_portable_fns() -> String {
    "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "
}

/// Return the canonical directory containing the running executable, or "" when unknown.
// !caps: (!fs-ro !try)
pub fn xar_real_self_dir(argv0: String) -> String {
    let exe = xar_real_self_exe(argv0);
    if al_truthy(xar_abs_path_p(exe)) {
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
        al_truthy(xar_has_bad_ctrl_p(name))) {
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
            al_truthy(xar_abs_path_p(out)) &&
            (!al_truthy(xar_has_bad_ctrl_p(out))) &&
            al_truthy(xar_regular_file_p(out)) &&
            al_truthy(xar_executable_p(out))) {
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
        let p = (if al_truthy(xar_abs_path_p(dir)) { xar_path_join(dir, head(names)) } else { "" });
        xar_join_abs_all(dir, tail(names), cons(p, acc))
    }
}

/// Return the first regular, executable path from a candidate list, canonicalizing hits via zero-fork xar-realpath.
// !caps: (!fs-ro !exec !try)
pub fn xar_probe_exec(paths: XarStrList, mnts: Val) -> Val {
    if paths.is_none() {
        None
    } else {
        let p = head(paths);
        if ((!p.is_none()) && (p.len() > 0) && al_truthy(xar_exec_ok_p(p, mnts))) {
            let rp = xar_realpath(p);
            if (!rp.is_none()) {
                rp
            } else {
                p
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
        if ((explicit.len() == 0) || al_truthy(xar_has_bad_ctrl_p(explicit))) {
            cons(None, concat(label, " binary path is invalid"))
        } else {
            let ep = xar_explicit_path(explicit);
            if (!al_truthy(xar_regular_file_p(ep))) {
                cons(None, concat(label, " binary not found: ", explicit))
            } else if (!(al_truthy(xar_exec_ok_p(ep, mnts)))) {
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
    let self_parent = if (al_truthy(xar_abs_path_p(self_dir)) && (xar_basename(self_dir) == "build")) {
        xar_dirname(self_dir)
    } else {
        None
    };
    let cli_dir = (if al_truthy(xar_abs_path_p(cli_path)) { xar_dirname(cli_path) } else { "" });
    let cli_parent = if (al_truthy(xar_abs_path_p(cli_dir)) && (xar_basename(cli_dir) == "build")) {
        xar_dirname(cli_dir)
    } else {
        None
    };
    if ((!self_parent.is_none()) && al_truthy(xar_dir_p(self_parent))) {
        self_parent
    } else if ((!cli_parent.is_none()) && al_truthy(xar_dir_p(cli_parent))) {
        cli_parent
    } else {
        None
    }
}

/// Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free.
// !caps: (!fs-ro !try)
pub fn xar_resolve_lib_dir(explicit: Val, repo_root: Val) -> XarResult {
    if (!explicit.is_none()) {
        if ((explicit.len() == 0) || al_truthy(xar_has_bad_ctrl_p(explicit))) {
            cons(None, concat("--lib-dir is invalid: ", explicit))
        } else {
            let shit = xar_mod_path_symlink_hit(explicit);
            if (!shit.is_none()) {
                cons(None, concat("Security error: refusing symlinked --lib-dir path: ", shit))
            } else if (!al_truthy(xar_dir_p(explicit))) {
                cons(None, concat("--lib-dir is not an existing directory: ", explicit))
            } else {
                cons(true, explicit)
            }
        }
    } else if repo_root.is_none() {
        cons(true, None)
    } else {
        let cand = xar_path_join(repo_root, "lib");
        if (al_truthy(xar_dir_p(cand)) && xar_mod_path_symlink_hit(cand).is_none()) {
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
    if ((rc == 0) && (out.len() > 0) && (!al_truthy(xar_has_bad_ctrl_p(out)))) {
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
    if ((rc == 0) && (out.len() > 0) && (!al_truthy(xar_has_bad_ctrl_p(out)))) {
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
        reverse((if al_truthy(omit_final_empty) { acc } else { cons("", acc) }))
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
            (!al_truthy(xar_uint_str_p(uid_s))) ||
            (!al_truthy(xar_uint_str_p(nlink_s))) ||
            (!al_truthy(xar_uint_str_p(dev_s))) ||
            (!al_truthy(xar_uint_str_p(ino_s))) ||
            (!al_truthy(xar_uint_str_p(sz_s))) ||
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
    let flags = (if al_truthy(bsd) { if al_truthy(follow_p) {
        vec!["-L", "-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"]
    } else {
        vec!["-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"]
    } } else { vec![(if al_truthy(follow_p) { "-Lc" } else { "-c" }), "%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z"] });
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
            if al_truthy(xar_mod_seg_start_p(c)) {
                xar_valid_mod_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            } else {
                None
            }
        } else if al_truthy(xar_mod_seg_char_p(c)) {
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

/// Split a module name like 'exp.sh' into relative directory and filename segments.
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
        } else if al_truthy(xar_symlink_stat_p(st)) {
            cons(sym("sec"), concat("Security error: refusing symlinked module path: ", leaf))
        } else if (!al_truthy(xar_reg_stat_p(st))) {
            cons(sym("sec"), concat("Security error: module path is not a regular file: ", leaf))
        } else {
            cons(sym("ok"), leaf)
        }
    } else {
        let next = xar_path_join(cur, head(segs));
        let st = xar_try_lstat(next);
        if st.is_none() {
            cons(sym("missing"), None)
        } else if al_truthy(xar_symlink_stat_p(st)) {
            cons(sym("sec"), concat("Security error: refusing symlinked module path: ", next))
        } else if (!al_truthy(xar_dir_stat_p(st))) {
            cons(sym("missing"), None)
        } else {
            xar_probe_mod_segs_loop(next, tail(segs))
        }
    }
}

/// Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks.
// !caps: (!fs-ro !try)
pub fn xar_probe_one_mod_root(root: Val, segs: XarStrList) -> XarTagResult {
    if (root.is_none() || (root.len() == 0)) {
        cons(sym("missing"), None)
    } else {
        let clean = xar_strip_trailing_slashes(root, root.len());
        let shit = xar_mod_path_symlink_hit(clean);
        if (!shit.is_none()) {
            cons(sym("sec"), concat("Security error: refusing symlinked module path: ", shit))
        } else {
            let st = xar_try_lstat(clean);
            if (!al_truthy(xar_dir_stat_p(st))) {
                cons(sym("missing"), None)
            } else {
                xar_probe_mod_segs_loop(clean, segs)
            }
        }
    }
}

/// Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks.
// !caps: (!fs-ro !try)
pub fn xar_probe_mod_roots(entry_dir: String, lib_dir: Val, segs: XarStrList) -> XarTagResult {
    if al_truthy(xar_has_bad_ctrl_p(entry_dir)) {
        cons(sym("sec"), concat("Security error: invalid search root: ", entry_dir))
    } else if ((!lib_dir.is_none()) && al_truthy(xar_has_bad_ctrl_p(lib_dir))) {
        cons(sym("sec"), concat("Security error: invalid search root: ", lib_dir))
    } else {
        let r1 = xar_probe_one_mod_root(entry_dir, segs);
        if (!(al_eq(head(r1), sym("missing")))) {
            r1
        } else if (!lib_dir.is_none()) {
            xar_probe_one_mod_root(lib_dir, segs)
        } else {
            cons(sym("missing"), None)
        }
    }
}

/// Locate an imported module file by probing the script's directory first and --lib-dir second.
// !caps: (!fs-ro !try)
pub fn xar_find_mod_file(mod_name: String, entry_dir: String, lib_dir: Val) -> XarTagResult {
    if (!al_truthy(xar_valid_mod_name_p(mod_name))) {
        cons(sym("err"), concat("Security error: invalid module name: ", mod_name))
    } else {
        let segs = xar_split_mod_segs(mod_name);
        let r = xar_probe_mod_roots(entry_dir, lib_dir, segs);
        if al_eq(head(r), sym("ok")) {
            r
        } else if al_eq(head(r), sym("sec")) {
            cons(sym("err"), tail(r))
        } else if (!lib_dir.is_none()) {
            cons(
                sym("err"),
                concat("Module error: module '", mod_name, "' not found in ", entry_dir, " or ", lib_dir)
            )
        } else {
            cons(sym("err"), concat("Module error: module '", mod_name, "' not found in ", entry_dir))
        }
    }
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
            if (!al_truthy(xar_valid_mod_name_p(nm))) {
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
            if al_truthy(dq) {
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
            if al_truthy(head(ir)) {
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
                        let end = xar_raw_skip_balanced(txt, hend, n, 1, None);
                        if (end < 0) {
                            (sym("fallback"), n, seen_imps, imps_rev)
                        } else if al_eq(xar_parse_one_sym(txt, hp, hend), sym("import")) {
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
                    let is_imp = (if (al_wrap((hend - hp)) == 6) { xar_import_at_p(txt, hp, n) } else { None });
                    let end = xar_raw_skip_balanced(txt, hend, n, 1, None);
                    if (end < 0) {
                        (sym("fallback"), n, seen_imps, imps_rev)
                    } else if al_truthy(is_imp) {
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
                        let hsym = xar_parse_one_sym(txt, hp, hend);
                        if al_eq(hsym, sym("import")) {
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
                        } else if al_eq(hsym, sym("module")) {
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
                    if ((hlen == 6) && al_truthy(xar_import_at_p(txt, hp, n))) {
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
                    } else if ((hlen == 6) && al_truthy(xar_module_at_p(txt, hp, n))) {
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

/// Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
// !caps: (!fs-ro !try)
pub fn xar_resolve_dfs_loop(stack: Vec<Val>, visiting: XarStrSet, active: XarStrList, visited: XarStrSet, cnt: i64, ordered_rev: Vec<XarVecRes>, entry_dir: String, lib_dir: Val) -> XarResult {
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
            xar_resolve_dfs_loop(rem, map_del(visiting, mname), tail(active), map_put(visited, mname, true), cnt, cons(vec![mname, mpath, mtxt], ordered_rev), entry_dir, lib_dir)
        } else {
            let depth = nth(2, fr);
            if visited.contains_key(mname) {
                xar_resolve_dfs_loop(rem, visiting, active, visited, cnt, ordered_rev, entry_dir, lib_dir)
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
                xar_let_err_with(e(cons(None, e)), (mpath(xar_find_mod_file(mname, entry_dir, lib_dir)))(), xar_let_ok(mtxt(xar_try_read_file(mpath))(info(xar_scan_file_imports(mpath, mtxt))), {
                    let inlines = al_vec_get_or(info, 0, HashMap::new());
                    let imps = al_vec_get_or(info, 1, None);
                    if (!inlines.contains_key(mname)) {
                        cons(None, concat("Module error: file ", mpath, " must declare (module ", mname, " ...)"))
                    } else if al_truthy(xar_str_list_contains_p(imps, mname)) {
                        cons(None, concat("Module error: circular import detected: ", mname, " -> ", mname))
                    } else {
                        let ext_imps = xar_filter_ext_imports_loop(imps, inlines, None);
                        let st1 = cons(vec![sym("finish"), mname, mpath, mtxt], rem);
                        let st2 = xar_push_visit_frames(reverse(ext_imps), al_wrap((depth + 1)), st1);
                        xar_resolve_dfs_loop(st2, map_put(visiting, mname, true), cons(mname, active), visited, al_wrap((cnt + 1)), ordered_rev, entry_dir, lib_dir)
                    }
                }))
            }
        }
    }
}

/// Read the script source and resolve all transitive imported modules into (t . #(src mods)).
// !caps: (!fs-ro !try)
pub fn xar_collect_script_deps(script_path: String, lib_dir: Val) -> XarResult {
    xar_let_ok(src(xar_try_read_file(script_path))(), if (!al_truthy(xar_may_have_import_p(src))) {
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
            if al_truthy(al_or(xar_inert_head_p(head(f)), || al_eq(head(f), sym("import")))) {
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
        } else if (al_truthy(xar_inert_head_p(hd)) || al_eq(hd, sym("import"))) {
            xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, exps, active)
        } else if al_eq(hd, sym("module")) {
            let body = (if pairp(tail(f)) { tail(tail(f)) } else { None });
            xar_entry_scan_loop(rest, cli_kind, (if al_truthy(cli_in_mod) { cli_in_mod } else { xar_mod_defines_cli_p(body) }), main_def, exps, (if al_truthy(active) { active } else { (!al_truthy(xar_inert_forms_p(body))) }))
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
            if al_truthy(xar_mods_forms_inert_p(al_vec_get_or(r, 1, None))) {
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
            if al_truthy(al_or(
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
                )) {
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
        if (al_eq(cli_kind, sym("pub")) && (exps.is_none() || al_truthy(listed))) {
            None
        } else if al_eq(cli_kind, sym("pub")) {
            concat(pfx, "a top-level (export ...) or (export-c ...) form omits xa-cli-main, so it is not exported and", " the script would exit 0 without running it; add xa-cli-main to the export list")
        } else if al_eq(cli_kind, sym("priv")) {
            concat(pfx, "xa-cli-main is defined with def- or defun-local, so it is not exported and the script would", " exit 0 without running it; define it with def")
        } else if al_truthy(al_vec_get_or(sc, 1, None)) {
            concat(pfx, "xa-cli-main is defined inside a (module ...) form, where it is module-scoped and never run;", " define it at top level")
        } else if (al_truthy(al_vec_get_or(sc, 2, None)) && (!al_truthy(active))) {
            concat(pfx, "defines main but no xa-cli-main entrypoint, so the script would exit 0 without running main;", " rename main to xa-cli-main", hint, ", or run: alien --file ", label, " --run main")
        } else if ((!al_truthy(active)) && al_truthy(mods_known) && al_truthy(xar_mods_inert_p(mods))) {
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

/// Compute an untrusted zero-fork speculative hint key reusing a pre-built script+mods payload blob.
// local
fn xar_compute_hint_key_blob(opts: XarOpts, rp1: String, st1: Val, rp2: String, st2: Val, body_blob: String) -> String {
    let fast_fp = concat(rp1, ":", (nth(0, st1)).to_string(), ":", (nth(1, st1)).to_string(), ":", (nth(2, st1)).to_string(), "\n", rp2, ":", (nth(0, st2)).to_string(), ":", (nth(1, st2)).to_string(), ":", (nth(2, st2)).to_string());
    let tier = (if al_truthy(al_map_get_or(opts, "o2", None)) { "O2" } else { "O1" });
    let tc = (if al_truthy(al_map_get_or(opts, "no-typecheck", None)) { "no-tc" } else { (if al_truthy(al_map_get_or(opts, "strict-types", None)) { "strict" } else { "tc" }) });
    let caps = al_map_get_or(opts, "caps", None);
    let caps_k = (if caps.is_none() { "-" } else { concat("=", caps) });
    let cc_k = (if al_truthy(al_map_get_or(opts, "check-contracts", None)) { "1" } else { "0" });
    let fast_k = (if al_truthy(al_map_get_or(opts, "fast", None)) { "1" } else { "0" });
    let shake_k = (if al_truthy(al_map_get_or(opts, "shake", None)) { "1" } else { "0" });
    let parts = vec![
        "alien-run-hint-v1\n",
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
        body_blob
    ];
    xar_sha256_hex(bytes_concat(parts))
}

/// Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits.
pub fn xar_compute_hint_key(opts: XarOpts, rp1: String, st1: Val, rp2: String, st2: Val, src: String, mods: Vec<XarVecRes>) -> String {
    xar_compute_hint_key_blob(opts, rp1, st1, rp2, st2, xar_build_key_body_blob(src, mods))
}

/// Compute the alien-run-v3 SHA-256 hex cache key reusing a pre-built script+mods payload blob (v3 retires v2
/// entries, which predate the entrypoint check and could cache a silently no-op entrypoint-less binary).
// local
fn xar_compute_cache_key_blob(opts: XarOpts, tool_fp: String, body_blob: String) -> String {
    let tier = (if al_truthy(al_map_get_or(opts, "o2", None)) { "O2" } else { "O1" });
    let tc = (if al_truthy(al_map_get_or(opts, "no-typecheck", None)) { "no-tc" } else { (if al_truthy(al_map_get_or(opts, "strict-types", None)) { "strict" } else { "tc" }) });
    let caps = al_map_get_or(opts, "caps", None);
    let caps_k = (if caps.is_none() { "-" } else { concat("=", caps) });
    let cc_k = (if al_truthy(al_map_get_or(opts, "check-contracts", None)) { "1" } else { "0" });
    let fast_k = (if al_truthy(al_map_get_or(opts, "fast", None)) { "1" } else { "0" });
    let shake_k = (if al_truthy(al_map_get_or(opts, "shake", None)) { "1" } else { "0" });
    let parts = vec![
        "alien-run-v3\n",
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
        body_blob
    ];
    xar_sha256_hex(bytes_concat(parts))
}

/// Compute the alien-run-v3 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules.
pub fn xar_compute_cache_key(opts: XarOpts, tool_fp: String, src: String, mods: Vec<XarVecRes>) -> String {
    xar_compute_cache_key_blob(opts, tool_fp, xar_build_key_body_blob(src, mods))
}

/// Cold/fallback cache directory creator, symlink verifier, stale-foreign-entry purger, and mode-0700/ownership sentinel enforcer.
// !caps: !exec
pub fn xar_ensure_cache_dir_slow(dir: String) -> XarResult {
    let sh_cmd = concat("IFS=' \t\n'; set -f; unset -f '[' test true pwd umask id stat chmod mkdir rm mktemp printf mv readlink 2>/dev/null; ", "unset GLOBIGNORE; PATH=/usr/bin:/bin; d=\"$1\"; ", xar_sh_portable_fns(), "chk_pfx() { ", "p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then if os_lnk \"$cur\"; then cur=\"/private$cur\"; else printf '%s' \"$cur\"; return 2; fi; fi; ", "done; return 0; }; ", "chk_pfx \"$d\" || exit 2; ", "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; ", "need_purge=0; me=$(id -u) || exit 1; ", "if [ -e \"$d\" ]; then ", "[ -d \"$d\" ] || exit 3; ", "ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; ", "[ \"$ow\" = \"$me\" ] || exit 4; ", "if [ \"$(st '%a' -- \"$d\" 2>/dev/null)\" != \"700\" ]; then need_purge=1; fi; ", "cm_d 0700 \"$d\" 2>/dev/null || exit 5; ", "else ", "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; ", "chk_pfx \"$d\" || exit 2; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "cm_d 0700 \"$d\" 2>/dev/null || exit 5; ", "need_purge=1; ", "fi; ", "chk_pfx \"$d\" || exit 2; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "[ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; ", "sent=\"$d/.alien-run-v2-owner\"; ", "if [ ! -f \"$sent\" ] || [ -L \"$sent\" ] || [ \"$(st '%u:%a:%h' -- \"$sent\" 2>/dev/null)\" != \"$me:600:1\" ]; then need_purge=1; fi; ", "if [ \"$need_purge\" = 1 ]; then ", "set +f; for f in \"$d\"/script-* \"$d\"/.hint-*; do set -f; ", "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; ", "if [ -L \"$f\" ] || [ \"$(st '%u:%h' -- \"$f\" 2>/dev/null)\" != \"$me:1\" ]; then rm -f -- \"$f\" 2>/dev/null || true; fi; ", "done; set -f; ", "tmp_s=$(mktemp -- \"$d/.tmp.owner.XXXXXX\" 2>/dev/null) || exit 5; ", "chmod -- 0600 \"$tmp_s\" 2>/dev/null && printf '%s\\n' \"$me\" > \"$tmp_s\" && mv -f -- \"$tmp_s\" \"$sent\" 2>/dev/null || { rm -f -- \"$tmp_s\" 2>/dev/null; exit 5; }; ", "fi; ", "readlink -f -- \"$d\"");
    let ex = sys_exec(xar_safe_sh_argv(sh_cmd, vec!["_", dir]), "");
    let rc = nth(0, ex);
    let out = xar_strip_one_nl(nth(1, ex));
    if ((rc == 0) && al_truthy(xar_abs_path_p(out))) {
        cons(true, out)
    } else if (rc == 2) {
        cons(
            None,
            concat("Security error: refusing symlinked cache directory: ", (if (out.len() > 0) { out } else { dir }))
        )
    } else if (rc == 3) {
        cons(None, concat("cache directory path is not a directory: ", dir))
    } else if (rc == 4) {
        cons(None, concat("Security error: cache directory not owned by current user: ", dir))
    } else if (rc == 5) {
        cons(None, concat("Security error: failed to enforce mode 0700 on cache directory: ", dir))
    } else if (rc == 6) {
        cons(None, concat("failed to create cache directory: ", dir))
    } else {
        cons(None, concat("failed to validate cache directory: ", dir))
    }
}

/// Check whether a mode-0600 nlink=1 ownership sentinel inside cache-dir matches the current euid on a POSIX-DAC mount.
// !caps: (!fs-ro !exec !try)
pub fn xar_cache_sentinel_ok_p(canon_dir: String, proc_st: XarVecRes, mnts: Val) -> bool {
    if (!(al_truthy(al_vec_get_or(proc_st, 2, None)) &&
        al_truthy(xar_posix_dac_mount_p(mnts, canon_dir)))) {
        None
    } else {
        let uid_str = al_vec_get_or(proc_st, 1, "");
        let sent = xar_path_join(canon_dir, ".alien-run-v2-owner");
        let st1 = sys_lstat(sent);
        if (!(al_truthy(xar_reg_stat_p(st1)) && ((nth(2, st1) & 4095) == 384))) {
            None
        } else {
            let bs = xar_stat_batch(None, vec![canon_dir, sent]);
            if (head(bs).is_none() ||
                (!(al_truthy(xar_stat_rec_dir_0700_p(nth(0, tail(bs)), uid_str)))) ||
                (!(al_truthy(xar_stat_rec_reg_p(nth(1, tail(bs)), uid_str, 384))))) {
                None
            } else {
                let sr = xar_try_mmap_file(sent);
                if head(sr).is_none() {
                    None
                } else {
                    let st2 = sys_lstat(sent);
                    ((st1 == st2) && (xar_trim(tail(sr)) == uid_str))
                }
            }
        }
    }
}

/// Validate or create a mode-0700 user-owned non-symlink cache directory; verified hits avoid the shell via lstat + direct stat + sentinel.
// !caps: (!fs-ro !exec !try)
pub fn xar_ensure_cache_dir(dir: Val, proc_env: Val, proc_st: XarVecRes, mnts: Val) -> XarResult {
    if (dir.is_none() || (dir.len() == 0) || al_truthy(xar_has_bad_ctrl_p(dir))) {
        cons(None, "invalid cache directory path")
    } else {
        let shit = xar_path_symlink_hit(dir, proc_env);
        if (!shit.is_none()) {
            cons(None, concat("Security error: refusing symlinked cache directory: ", shit))
        } else {
            let clean = xar_strip_trailing_slashes(dir, dir.len());
            let st = sys_lstat(clean);
            if (al_truthy(xar_dir_stat_p(st)) &&
                ((nth(2, st) & 4095) == 448) &&
                al_truthy(al_vec_get_or(proc_st, 2, None))) {
                let rp = xar_realpath(clean);
                if ((!rp.is_none()) && al_truthy(xar_cache_sentinel_ok_p(rp, proc_st, mnts))) {
                    cons(true, rp)
                } else {
                    xar_ensure_cache_dir_slow(dir)
                }
            } else {
                xar_ensure_cache_dir_slow(dir)
            }
        }
    }
}

/// Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid> using /proc/self data (zero forks).
// !caps: !exec
pub fn xar_default_tmp_cache(proc_env: Val, proc_st: XarVecRes) -> XarResult {
    if (al_truthy(al_vec_get_or(proc_st, 0, None)) && (!(al_vec_get_or(proc_st, 1, None)).is_none())) {
        let td_raw = xar_getenv(proc_env, "TMPDIR");
        let td = (if ((!td_raw.is_none()) && (td_raw.len() > 0)) { td_raw } else { "/tmp" });
        cons(true, concat(td, "/alien-script-cache-", al_vec_get_or(proc_st, 1, "")))
    } else {
        let ex = sys_exec(
            xar_safe_sh_argv("IFS=' \t\n'; set -f; unset -f id printf 2>/dev/null; PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\"", None),
            ""
        );
        let out = nth(1, ex);
        if ((nth(0, ex) == 0) && (out.len() > 0)) {
            cons(true, out)
        } else {
            cons(None, "failed to determine default temporary cache directory")
        }
    }
}

/// Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
// !caps: (!fs-ro !exec !try)
pub fn xar_resolve_cache_dir(explicit: Val, repo_root: Val, proc_env: Val, proc_st: XarVecRes, mnts: Val) -> XarResult {
    if (!explicit.is_none()) {
        xar_ensure_cache_dir(explicit, proc_env, proc_st, mnts)
    } else {
        let env_c = xar_getenv(proc_env, "ALIEN_SCRIPT_CACHE");
        if ((!env_c.is_none()) && (env_c.len() > 0)) {
            xar_ensure_cache_dir(env_c, proc_env, proc_st, mnts)
        } else if (!repo_root.is_none()) {
            let repo_c = xar_path_join(xar_path_join(repo_root, ".build_cache"), "scripts");
            let r = xar_ensure_cache_dir(repo_c, proc_env, proc_st, mnts);
            if al_truthy(head(r)) {
                r
            } else if al_truthy(xar_str_contains_p(tail(r), "Security error")) {
                r
            } else {
                xar_let_ok((tmp_c(xar_default_tmp_cache(proc_env, proc_st)))(), xar_ensure_cache_dir(tmp_c, proc_env, proc_st, mnts))
            }
        } else {
            xar_let_ok((tmp_c(xar_default_tmp_cache(proc_env, proc_st)))(), xar_ensure_cache_dir(tmp_c, proc_env, proc_st, mnts))
        }
    }
}

/// Privileged/non-POSIX-mount ownership check verifying cache-dir, entry, and sidecar are owned by current uid with nlink=1.
// !caps: !exec
pub fn xar_cache_check_owners_slow(cache_dir: String, entry: String, sidecar: String) -> bool {
    let sh_cmd = concat("IFS=' \t\n'; set -f; unset -f '[' test id stat 2>/dev/null; PATH=/usr/bin:/bin; ", xar_sh_portable_fns(), "me=$(id -u) || exit 1; ", "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; ", "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(st '%u:%h' -- \"$2\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; ", "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(st '%u:%h' -- \"$3\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; exit 0");
    let ex = sys_exec(xar_safe_sh_argv(sh_cmd, vec!["_", cache_dir, entry, sidecar]), "");
    (nth(0, ex) == 0)
}

/// Verify an existing cached binary and its .sha256 sidecar, enforcing uid ownership and nlink == 1 plus sha256 integrity.
// !caps: (!fs-ro !exec !try)
pub fn xar_cache_check(cache_dir: String, key: String, proc_st: XarVecRes, mnts: Val) -> Val {
    let entry = xar_path_join(cache_dir, concat("script-", key));
    let sidecar = concat(entry, ".sha256");
    let st_dir = sys_lstat(cache_dir);
    let st_bin = sys_lstat(entry);
    let st_sha = sys_lstat(sidecar);
    if (!(al_truthy(xar_dir_stat_p(st_dir)) &&
        ((nth(2, st_dir) & 4095) == 448) &&
        al_truthy(xar_reg_stat_p(st_bin)) &&
        ((nth(2, st_bin) & 4095) == 448) &&
        al_truthy(xar_reg_stat_p(st_sha)) &&
        ((nth(2, st_sha) & 4095) == 384))) {
        None
    } else {
        let own_ok = if (al_truthy(al_vec_get_or(proc_st, 2, None)) &&
                al_truthy(xar_posix_dac_mount_p(mnts, cache_dir))) {
            {
                let uid_str = al_vec_get_or(proc_st, 1, "");
                let bs = xar_stat_batch(None, vec![cache_dir, entry, sidecar]);
                if al_truthy(head(bs)) {
                    if al_truthy(xar_stat_rec_dir_0700_p(nth(0, tail(bs)), uid_str)) {
                        if al_truthy(xar_stat_rec_reg_p(nth(1, tail(bs)), uid_str, 448)) {
                            xar_stat_rec_reg_p(nth(2, tail(bs)), uid_str, 384)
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
            xar_cache_check_owners_slow(cache_dir, entry, sidecar)
        };
        if (!al_truthy(own_ok)) {
            None
        } else {
            let sr = xar_try_mmap_file(sidecar);
            if (head(sr).is_none() || (!(st_sha == sys_lstat(sidecar)))) {
                None
            } else {
                let want = xar_trim(tail(sr));
                if (!al_truthy(xar_hex64_p(want))) {
                    None
                } else {
                    let br = xar_try_mmap_file(entry);
                    if (head(br).is_none() || (!(st_bin == sys_lstat(entry)))) {
                        None
                    } else if (want == xar_sha256_hex(tail(br))) {
                        cons(true, entry)
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Build the argv list for invoking the alien CLI to compile a script with all safety, typecheck, and optimization flags.
pub fn xar_build_alien_cmd(cli: String, compiler: String, lib_dir: Val, opts: XarOpts, script_path: String, out_bin: String) -> XarStrList {
    let p0 = vec![cli, "--compiler", compiler];
    let p1 = (if (!lib_dir.is_none()) { append(p0, vec!["--lib-dir", lib_dir]) } else { p0 });
    let p2 = (if al_truthy(al_map_get_or(opts, "o2", None)) { append(p1, vec!["-O2"]) } else { p1 });
    let p3 = (if al_truthy(al_map_get_or(opts, "no-typecheck", None)) { append(p2, vec!["--no-typecheck"]) } else { (if al_truthy(al_map_get_or(opts, "strict-types", None)) { append(p2, vec!["--strict-types"]) } else { p2 }) });
    let caps = al_map_get_or(opts, "caps", None);
    let p4 = (if (!caps.is_none()) { append(p3, vec!["--caps", caps]) } else { p3 });
    let p5 = if al_truthy(al_map_get_or(opts, "check-contracts", None)) {
        append(p4, vec!["--check-contracts"])
    } else {
        p4
    };
    let p6 = (if al_truthy(al_map_get_or(opts, "fast", None)) { append(p5, vec!["--fast"]) } else { p5 });
    let p7 = (if al_truthy(al_map_get_or(opts, "shake", None)) { append(p6, vec!["--shake"]) } else { p6 });
    let safe_script = if (al_truthy(xar_starts_with_dash_p(script_path)) &&
            (xar_last_slash(script_path, al_wrap((script_path.len() - 1))) < 0)) {
        concat("./", script_path)
    } else {
        script_path
    };
    append(p7, vec!["--file", safe_script, "--bin", out_bin])
}

/// Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
// !caps: !exec
pub fn xar_compile_to_bin(cli: String, compiler: String, lib_dir: Val, opts: XarOpts, script_path: String, out_bin: String) -> XarVecRes {
    let cmd = xar_build_alien_cmd(cli, compiler, lib_dir, opts, script_path, out_bin);
    let argv = xar_shell_argv(append(vec!["exec \"$@\"", "_"], cmd));
    let ex = sys_exec(argv, "");
    let rc = nth(0, ex);
    let out = nth(1, ex);
    let err = nth(2, ex);
    if (rc == 0) {
        vec![sym("ok"), None]
    } else {
        vec![sym("err"), xar_norm_rc(rc), out, err]
    }
}

/// Enforce an exact permission mode on a staged regular file and re-verify via sys-lstat after chmod.
// !caps: (!fs-ro !exec)
pub fn xar_ensure_file_mode(path: String, want_mode: i64, oct_str: String) -> bool {
    let st = sys_lstat(path);
    if (!al_truthy(xar_reg_stat_p(st))) {
        None
    } else if ((nth(2, st) & 4095) == want_mode) {
        true
    } else if (!(nth(0, sys_exec(vec!["chmod", "--", oct_str, path], "")) == 0)) {
        None
    } else {
        let st2 = sys_lstat(path);
        (if al_truthy(xar_reg_stat_p(st2)) { ((nth(2, st2) & 4095) == want_mode) } else { None })
    }
}

/// Best-effort atomically write a mode-0600 speculative hint file inside stage-dir and rename it into cache-dir.
// !caps: (!fs !exec !try)
pub fn xar_publish_hint_in_stage(stage_dir: String, cache_dir: String, hint_key: Val, full_key: String) -> Val {
    if (hint_key.is_none() || (hint_key.len() == 0)) {
        None
    } else {
        let staged_hint = xar_path_join(stage_dir, "script.hint");
        let hint_path = xar_path_join(cache_dir, concat(".hint-", hint_key));
        let wh = xa_try(
            (|| {
                bytes_write_file(concat(full_key, "\n"), staged_hint, 384)
            })
        );
        if (al_eq(al_vec_get_or(wh, 0, sym("err")), sym("ok")) &&
            al_truthy(xar_ensure_file_mode(staged_hint, 384, "00600"))) {
            let _r = xa_try(
                (|| {
                    sys_rename(staged_hint, hint_path)
                })
            );
            None
        } else {
            None
        }
    }
}

/// Best-effort atomically refresh a missing or stale mode-0600 speculative hint file inside cache-dir without forking.
// !caps: (!io !fs !try)
pub fn xar_refresh_hint_best_effort(cache_dir: String, hint_key: Val, full_key: String) -> Val {
    if (hint_key.is_none() || (hint_key.len() == 0)) {
        None
    } else {
        let hint_path = xar_path_join(cache_dir, concat(".hint-", hint_key));
        let tmp_path = xar_path_join(cache_dir, concat(".tmp.hint-", sys_time_ns().to_string()));
        let wh = xa_try(
            (|| {
                bytes_write_file(concat(full_key, "\n"), tmp_path, 384)
            })
        );
        if al_eq(al_vec_get_or(wh, 0, sym("err")), sym("ok")) {
            let st = sys_lstat(tmp_path);
            if (al_truthy(xar_reg_stat_p(st)) && ((nth(2, st) & 4095) == 384)) {
                let rn = xa_try(
                    (|| {
                        sys_rename(tmp_path, hint_path)
                    })
                );
                if (al_eq(al_vec_get_or(rn, 0, sym("err")), sym("ok")) && al_truthy(al_vec_get_or(rn, 1, None))) {
                    None
                } else {
                    let _u = xa_try(
                        (|| {
                            sys_unlink(tmp_path)
                        })
                    );
                    None
                }
            } else {
                let _u = xa_try(
                    (|| {
                        sys_unlink(tmp_path)
                    })
                );
                None
            }
        } else {
            None
        }
    }
}

/// True when the script and every transitively imported module still hash to key after compilation, proving the
/// compiler read the exact sources the key covers (a concurrent edit must never be cached under the old key).
// local
// !caps: (!fs-ro !try)
fn xar_sources_still_match_p(key: String, opts: XarOpts, tool_fp: String, script_path: String, lib_dir: Val) -> bool {
    let dr = xar_collect_script_deps(script_path, lib_dir);
    if al_truthy(head(dr)) {
        (xar_compute_cache_key(opts, tool_fp, al_vec_get_or(tail(dr), 0, ""), al_vec_get_or(tail(dr), 1, None)) == key)
    } else {
        None
    }
}

/// True for cache-dir temporaries that only a killed alien-run leaves behind (staging dirs, hint and owner temps).
// local
fn xar_stale_temp_name_p(name: String) -> bool {
    if (name.len() > 5) {
        if al_truthy(string_eq_at(name, 0, ".tmp.")) {
            al_or(
                string_eq_at(name, 5, "stage."),
                || al_or(string_eq_at(name, 5, "hint-"), || string_eq_at(name, 5, "owner."))
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Remove listed alien-run temporaries whose mtime is over a day older than now-sec (no live compile runs that long).
// local
// !caps: (!fs !exec !try)
fn xar_sweep_stale_loop(cache_dir: String, names: XarStrList, now_sec: i64) -> Val {
    if names.is_none() {
        None
    } else {
        let nm = head(names);
        if (!al_truthy(xar_stale_temp_name_p(nm))) {
            xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
        } else {
            let p = xar_path_join(cache_dir, nm);
            let st = xar_try_lstat(p);
            if (st.is_none() || (!((nth(1, st) + 86400) < now_sec))) {
                xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
            } else if al_truthy(xar_dir_stat_p(st)) {
                xar_rm_temp_dir(p);
                xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
            } else {
                let _u = xa_try(
                    (|| {
                        sys_unlink(p)
                    })
                );
                xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
            }
        }
    }
}

/// Best-effort sweep of day-old temporaries left in cache-dir by runs killed mid-compile, timed by the fresh stage dir.
// local
// !caps: (!fs !exec !try)
fn xar_sweep_stale_temps(cache_dir: String, stage_dir: String) -> Val {
    let st = xar_try_lstat(stage_dir);
    let r = xa_try(
        (|| {
            sys_readdir(cache_dir)
        })
    );
    if (al_truthy(xar_dir_stat_p(st)) && al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok"))) {
        xar_sweep_stale_loop(cache_dir, al_vec_get_or(r, 1, None), nth(1, st))
    } else {
        None
    }
}

/// Compile script into a private staging directory inside cache-dir and atomically publish sidecar, binary, and optional
/// hint; returns #(changed) without publishing when a source changed while compiling, so the caller re-hashes and retries.
// !caps: (!fs !exec !try)
pub fn xar_cache_compile_store(cache_dir: String, key: String, hint_key: Val, cli: String, compiler: String, lib_dir: Val, opts: XarOpts, script_path: String, tool_fp: String) -> XarVecRes {
    xar_let_ok_with(e(vec![sym("sys-err"), e]), (stage_dir(xar_mktemp_dir_in(cache_dir, ".tmp.stage")))(), {
        let _sw = xar_sweep_stale_temps(cache_dir, stage_dir);
        let staged_bin = xar_path_join(stage_dir, "script");
        let staged_sha = xar_path_join(stage_dir, "script.sha256");
        let entry = xar_path_join(cache_dir, concat("script-", key));
        let sidecar = concat(entry, ".sha256");
        let cres = xar_compile_to_bin(cli, compiler, lib_dir, opts, script_path, staged_bin);
        if (!(al_eq(al_vec_get_or(cres, 0, sym("err")), sym("ok")))) {
            xar_rm_temp_dir(stage_dir);
            cres
        } else if (!(al_truthy(xar_sources_still_match_p(key, opts, tool_fp, script_path, lib_dir)))) {
            xar_rm_temp_dir(stage_dir);
            vec![sym("changed"), None]
        } else {
            xar_cache_publish_staged(stage_dir, staged_bin, staged_sha, entry, sidecar, cache_dir, hint_key, key)
        }
    })
}

/// Verify the staged binary, write its mode-0600 SHA-256 sidecar, and publish sidecar, binary, and hint by atomic renames.
// local
// !caps: (!fs !exec !try)
fn xar_cache_publish_staged(stage_dir: String, staged_bin: String, staged_sha: String, entry: String, sidecar: String, cache_dir: String, hint_key: Val, key: String) -> XarVecRes {
    if (!al_truthy(xar_regular_file_p(staged_bin))) {
        xar_rm_temp_dir(stage_dir);
        vec![sym("sys-err"), "compiler succeeded but produced no binary"]
    } else if (!(al_truthy(xar_ensure_file_mode(staged_bin, 448, "0700")))) {
        xar_rm_temp_dir(stage_dir);
        vec![sym("sys-err"), "failed to chmod 0700 staged script binary"]
    } else {
        let br = xar_try_mmap_file(staged_bin);
        if head(br).is_none() {
            xar_rm_temp_dir(stage_dir);
            vec![sym("sys-err"), tail(br)]
        } else {
            let bsha = xar_sha256_hex(tail(br));
            let wr = xa_try(
                (|| {
                    bytes_write_file(concat(bsha, "\n"), staged_sha, 384)
                })
            );
            if (!(al_eq(al_vec_get_or(wr, 0, sym("err")), sym("ok")))) {
                xar_rm_temp_dir(stage_dir);
                vec![sym("sys-err"), "failed to write cache sha256 sidecar"]
            } else if (!(al_truthy(xar_ensure_file_mode(staged_sha, 384, "0600")))) {
                xar_rm_temp_dir(stage_dir);
                vec![sym("sys-err"), "failed to chmod 0600 cache sha256 sidecar"]
            } else if (!(al_truthy(sys_rename(staged_sha, sidecar)))) {
                xar_rm_temp_dir(stage_dir);
                vec![sym("sys-err"), "failed to publish cache sha256 sidecar"]
            } else if (!(al_truthy(sys_rename(staged_bin, entry)))) {
                xar_rm_temp_dir(stage_dir);
                vec![sym("sys-err"), "failed to publish cached script binary"]
            } else {
                xar_publish_hint_in_stage(stage_dir, cache_dir, hint_key, key);
                xar_rm_temp_dir(stage_dir);
                vec![sym("ok"), entry]
            }
        }
    }
}

/// Shield an executable path containing '=' from env's NAME=VALUE argument parser.
// local
// !caps: (!fs-ro !try)
fn xar_equals_safe_argv(exe: String, args: XarStrList) -> XarStrList {
    let nice_bin = (if (al_truthy(xar_regular_file_p("/usr/bin/nice")) && al_truthy(xar_executable_p("/usr/bin/nice"))) { "/usr/bin/nice" } else { (if (al_truthy(xar_regular_file_p("/bin/nice")) && al_truthy(xar_executable_p("/bin/nice"))) { "/bin/nice" } else { None }) });
    if al_truthy(nice_bin) {
        cons(nice_bin, cons("-n", cons("0", cons("--", cons(exe, args)))))
    } else {
        cons("/bin/sh", cons("-c", cons("exec -- \"$@\"", cons("_", cons(exe, args)))))
    }
}

/// Resolve the source label and launch the compiled script without interpreting its path or modifying its options.
// !caps: (!fs-ro !try)
pub fn xar_build_exec_argv(bin_path: String, script_path: String, script_args: XarStrList) -> XarStrList {
    let abs_script = xar_realpath(script_path);
    let have_script = ((!abs_script.is_none()) && (!al_truthy(xar_has_bad_ctrl_p(abs_script))));
    let safe_bin = (if al_truthy(xar_abs_path_p(bin_path)) { bin_path } else { concat("./", bin_path) });
    let env_bin = (if al_truthy(xar_regular_file_p("/usr/bin/env")) { "/usr/bin/env" } else { (if al_truthy(xar_regular_file_p("/bin/env")) { "/bin/env" } else { None }) });
    let env_cmd = if (al_truthy(env_bin) && (string_find(safe_bin, "=", 0) >= 0)) {
        xar_equals_safe_argv(safe_bin, script_args)
    } else {
        cons(safe_bin, script_args)
    };
    if (al_truthy(have_script) && al_truthy(env_bin)) {
        cons(env_bin, cons("--", cons(concat("ALIEN_SCRIPT_PATH=", abs_script), env_cmd)))
    } else if al_truthy(have_script) {
        cons(
            "/bin/sh",
            cons(
                "-c",
                cons(
                    "ALIEN_SCRIPT_PATH=\"$1\"; export ALIEN_SCRIPT_PATH; shift; exec -- \"$@\"",
                    cons("_", cons(abs_script, cons(safe_bin, script_args)))
                )
            )
        )
    } else if al_truthy(env_bin) {
        cons(env_bin, cons("-u", cons("ALIEN_SCRIPT_PATH", cons("--", env_cmd))))
    } else {
        cons(
            "/bin/sh",
            cons("-c", cons("unset ALIEN_SCRIPT_PATH; exec -- \"$@\"", cons("_", cons(safe_bin, script_args))))
        )
    }
}

/// Execute a compiled script binary with verbatim forwarded arguments and ALIEN_SCRIPT_PATH, relaying stdout/stderr and exit code.
// !caps: (!io !fs-ro !exec !try)
pub fn xar_run_compiled(bin_path: String, script_path: String, script_args: XarStrList) -> i64 {
    let cmd = xar_build_exec_argv(bin_path, script_path, script_args);
    let ex = sys_exec(cmd, "");
    let rc = nth(0, ex);
    let out = nth(1, ex);
    let err = nth(2, ex);
    xar_forward_io(out, err);
    xar_norm_rc(rc)
}

/// Emit compiler diagnostics on failed script compilation and return its normalized exit code.
// !caps: (!io !fs-ro !exec !try)
pub fn xar_report_compile_fail(cres: XarVecRes) -> i64 {
    let rc = al_vec_get_or(cres, 1, 1);
    let out = al_vec_get_or(cres, 2, "");
    let err = al_vec_get_or(cres, 3, "");
    xar_forward_io(out, err);
    if (rc == 0) {
        1
    } else {
        rc
    }
}

/// Entrypoint diagnostic for --no-cache runs, which compile without alien-run's import resolver: when that resolver
/// fails, only the import-independent cases are diagnosed and the compiler still reports the real error.
// local
// !caps: (!fs-ro !try)
fn xar_no_cache_entry_diagnostic(script_path: String, lib_dir: Val) -> Val {
    let dr = xar_collect_script_deps(script_path, lib_dir);
    if al_truthy(head(dr)) {
        xar_entry_diagnostic(script_path, al_vec_get_or(tail(dr), 0, ""), al_vec_get_or(tail(dr), 1, None), true)
    } else {
        let sr = xar_try_read_file(script_path);
        if al_truthy(head(sr)) {
            xar_entry_diagnostic(script_path, tail(sr), None, None)
        } else {
            None
        }
    }
}

/// Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
// !caps: (!io !fs !exec !try)
pub fn xar_run_no_cache(opts: XarOpts, cli: String, compiler: String, lib_dir: Val) -> i64 {
    let script_path = al_map_get_or(opts, "script", "");
    let script_args = al_map_get_or(opts, "script-args", None);
    let diag = xar_no_cache_entry_diagnostic(script_path, lib_dir);
    if (!diag.is_none()) {
        xar_err(diag, 1)
    } else {
        xar_let_ok_with(e(xar_err(e, 1)), tmp_dir(xar_mktemp_dir("alien-run"))(), {
            let tmp_bin = xar_path_join(tmp_dir, "script");
            let cres = xar_compile_to_bin(cli, compiler, lib_dir, opts, script_path, tmp_bin);
            if (!(al_eq(al_vec_get_or(cres, 0, sym("err")), sym("ok")))) {
                xar_rm_temp_dir(tmp_dir);
                xar_report_compile_fail(cres)
            } else {
                let rc = xar_run_compiled(tmp_bin, script_path, script_args);
                xar_rm_temp_dir(tmp_dir);
                rc
            }
        })
    }
}

/// Compute the candidate raw cache directory path without creating or mutating anything, for single-stat warm-hit probing.
// !caps: !exec
pub fn xar_pick_fast_cache_dir(explicit: Val, repo_root: Val, proc_env: Val, proc_st: XarVecRes) -> Val {
    if (!explicit.is_none()) {
        explicit
    } else {
        let env_c = xar_getenv(proc_env, "ALIEN_SCRIPT_CACHE");
        if ((!env_c.is_none()) && (env_c.len() > 0)) {
            env_c
        } else if (!repo_root.is_none()) {
            xar_path_join(xar_path_join(repo_root, ".build_cache"), "scripts")
        } else if (al_truthy(al_vec_get_or(proc_st, 0, None)) && (!(al_vec_get_or(proc_st, 1, None)).is_none())) {
            let td_raw = xar_getenv(proc_env, "TMPDIR");
            let td = (if ((!td_raw.is_none()) && (td_raw.len() > 0)) { td_raw } else { "/tmp" });
            concat(td, "/alien-script-cache-", al_vec_get_or(proc_st, 1, ""))
        } else {
            None
        }
    }
}

/// Compute the speculative hint key for (opts, compiler, cli, src, mods) using zero-fork sys-lstat on canonical tool paths.
// !caps: (!fs-ro !try)
pub fn xar_make_hint_key(opts: XarOpts, compiler: String, cli: String, src: String, mods: Vec<XarVecRes>) -> Val {
    let rp1 = xar_realpath(compiler);
    let rp2 = xar_realpath(cli);
    if (rp1.is_none() || rp2.is_none()) {
        None
    } else {
        let st1 = sys_lstat(rp1);
        let st2 = sys_lstat(rp2);
        if (al_truthy(xar_reg_stat_p(st1)) && al_truthy(xar_reg_stat_p(st2))) {
            xar_compute_hint_key(opts, rp1, st1, rp2, st2, src, mods)
        } else {
            None
        }
    }
}

/// Read an untrusted speculative 64-hex hint key from canon-dir/.hint-<hkey> when it is a small 0600 regular file.
// !caps: (!fs-ro !try)
pub fn xar_read_valid_hint_key(canon_dir: String, hkey: String) -> Val {
    let hpath = xar_path_join(canon_dir, concat(".hint-", hkey));
    let st_h = sys_lstat(hpath);
    if (!(al_truthy(xar_reg_stat_p(st_h)) && ((nth(2, st_h) & 4095) == 384) && (nth(0, st_h) <= 128))) {
        None
    } else {
        let hr = xar_try_mmap_file(hpath);
        if head(hr).is_none() {
            None
        } else {
            let cand_key = xar_trim(tail(hr));
            if al_truthy(xar_hex64_p(cand_key)) {
                cand_key
            } else {
                None
            }
        }
    }
}

/// Execute the single combined stat check + sentinel/sidecar/binary mmap verification for a speculative warm-hit candidate.
// !caps: (!fs-ro !exec !try)
pub fn xar_verify_fast_warm_entry(canon_dir: String, st_dir0: Val, sent: String, st_sent: Val, rp_comp: String, st_c1: Val, rp_cli: String, st_c2: Val, cand_key: String, opts: XarOpts, body_blob: String, uid_str: String) -> XarTagResult {
    let entry = xar_path_join(canon_dir, concat("script-", cand_key));
    let sidecar = concat(entry, ".sha256");
    let st_bin = sys_lstat(entry);
    let st_sha = sys_lstat(sidecar);
    if (!(al_truthy(xar_reg_stat_p(st_bin)) &&
        ((nth(2, st_bin) & 4095) == 448) &&
        al_truthy(xar_reg_stat_p(st_sha)) &&
        ((nth(2, st_sha) & 4095) == 384))) {
        cons(sym("miss"), None)
    } else {
        let bs = xar_stat_batch(None, vec![canon_dir, sent, rp_comp, rp_cli, entry, sidecar]);
        if head(bs).is_none() {
            cons(sym("miss"), None)
        } else {
            let recs = tail(bs);
            let r_dir = nth(0, recs);
            let r_sent = nth(1, recs);
            let r_comp = nth(2, recs);
            let r_cli = nth(3, recs);
            let r_bin = nth(4, recs);
            let r_sha = nth(5, recs);
            if (!(al_truthy(xar_stat_rec_dir_0700_p(r_dir, uid_str)) &&
                al_truthy(xar_stat_rec_reg_p(r_sent, uid_str, 384)) &&
                al_truthy(xar_stat_rec_any_reg_p(r_comp)) &&
                al_truthy(xar_stat_rec_any_reg_p(r_cli)) &&
                al_truthy(xar_stat_rec_reg_p(r_bin, uid_str, 448)) &&
                al_truthy(xar_stat_rec_reg_p(r_sha, uid_str, 384)))) {
                cons(sym("miss"), None)
            } else {
                let tool_fp = concat(rp_comp, ":", al_at(r_comp, 3), "\n", rp_cli, ":", al_at(r_cli, 3));
                let real_key = xar_compute_cache_key_blob(opts, tool_fp, body_blob);
                if (!(real_key == cand_key)) {
                    cons(sym("miss"), None)
                } else {
                    let sent_r = xar_try_mmap_file(sent);
                    let sr = xar_try_mmap_file(sidecar);
                    let br = xar_try_mmap_file(entry);
                    if (al_truthy(head(sent_r)) &&
                        (st_sent == sys_lstat(sent)) &&
                        (xar_trim(tail(sent_r)) == uid_str) &&
                        al_truthy(head(sr)) &&
                        (st_sha == sys_lstat(sidecar)) &&
                        al_truthy(xar_hex64_p(xar_trim(tail(sr)))) &&
                        al_truthy(head(br)) &&
                        (st_bin == sys_lstat(entry)) &&
                        (st_c1 == sys_lstat(rp_comp)) &&
                        (st_c2 == sys_lstat(rp_cli)) &&
                        (st_dir0 == sys_lstat(canon_dir)) &&
                        (xar_trim(tail(sr)) == xar_sha256_hex(tail(br)))) {
                        cons(sym("hit"), entry)
                    } else {
                        cons(sym("miss"), None)
                    }
                }
            }
        }
    }
}

/// Attempt a single-stat warm cache hit verifying cache-dir, sentinel (nlink=1), compiler/cli (dev/ino/ctime), entry (nlink=1), sidecar (nlink=1), and SHA-256.
/// Returns ('hit . bin-path), ('sec . err-msg), or ('miss . nil).
// !caps: (!fs-ro !exec !try)
pub fn xar_try_fast_warm_hit(raw_dir: Val, opts: XarOpts, compiler: String, cli: String, src: String, mods: Vec<XarVecRes>, proc_env: Val, proc_st: XarVecRes, mnts: Val) -> XarTagResult {
    if (raw_dir.is_none() || (raw_dir.len() == 0) || al_truthy(xar_has_bad_ctrl_p(raw_dir))) {
        cons(sym("miss"), None)
    } else {
        let shit = xar_path_symlink_hit(raw_dir, proc_env);
        if (!shit.is_none()) {
            cons(sym("sec"), concat("Security error: refusing symlinked cache directory: ", shit))
        } else if (!(al_truthy(al_vec_get_or(proc_st, 2, None)))) {
            cons(sym("miss"), None)
        } else {
            let uid_str = al_vec_get_or(proc_st, 1, "");
            let clean = xar_strip_trailing_slashes(raw_dir, raw_dir.len());
            let st_dir0 = sys_lstat(clean);
            if (!(al_truthy(xar_dir_stat_p(st_dir0)) && ((nth(2, st_dir0) & 4095) == 448))) {
                cons(sym("miss"), None)
            } else {
                let canon_dir = xar_realpath(clean);
                if (canon_dir.is_none() || (!(al_truthy(xar_posix_dac_mount_p(mnts, canon_dir))))) {
                    cons(sym("miss"), None)
                } else {
                    let sent = xar_path_join(canon_dir, ".alien-run-v2-owner");
                    let st_sent = sys_lstat(sent);
                    let rp_comp = xar_realpath(compiler);
                    let rp_cli = xar_realpath(cli);
                    if ((!(al_truthy(xar_reg_stat_p(st_sent)) && ((nth(2, st_sent) & 4095) == 384))) ||
                        rp_comp.is_none() ||
                        rp_cli.is_none()) {
                        cons(sym("miss"), None)
                    } else {
                        let st_c1 = sys_lstat(rp_comp);
                        let st_c2 = sys_lstat(rp_cli);
                        if ((!al_truthy(xar_reg_stat_p(st_c1))) || (!al_truthy(xar_reg_stat_p(st_c2)))) {
                            cons(sym("miss"), None)
                        } else {
                            let body_blob = xar_build_key_body_blob(src, mods);
                            let hkey = xar_compute_hint_key_blob(opts, rp_comp, st_c1, rp_cli, st_c2, body_blob);
                            let cand_key = xar_read_valid_hint_key(canon_dir, hkey);
                            if cand_key.is_none() {
                                cons(sym("miss"), None)
                            } else {
                                xar_verify_fast_warm_entry(canon_dir, st_dir0, sent, st_sent, rp_comp, st_c1, rp_cli, st_c2, cand_key, opts, body_blob, uid_str)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
// !caps: (!io !fs !exec !try)
pub fn xar_run_cached(opts: XarOpts, cli: String, compiler: String, lib_dir: Val, repo_root: Val, proc_env: Val, proc_st: XarVecRes, mnts: Val) -> i64 {
    xar_run_cached_try(opts, cli, compiler, lib_dir, repo_root, proc_env, proc_st, mnts, 1)
}

/// One cached-mode attempt; re-hashes and recompiles (at most 3 attempts) when a source changed during compilation.
// local
// !caps: (!io !fs !exec !try)
fn xar_run_cached_try(opts: XarOpts, cli: String, compiler: String, lib_dir: Val, repo_root: Val, proc_env: Val, proc_st: XarVecRes, mnts: Val, attempt: i64) -> i64 {
    let script_path = al_map_get_or(opts, "script", "");
    let script_args = al_map_get_or(opts, "script-args", None);
    let build_only = al_map_get_or(opts, "build-only", None);
    xar_let_ok_with(e(xar_err(e, 1)), (deps(xar_collect_script_deps(script_path, lib_dir)))(), {
        let src = al_vec_get_or(deps, 0, "");
        let mods = al_vec_get_or(deps, 1, None);
        let raw_cdir = xar_pick_fast_cache_dir(al_map_get_or(opts, "cache-dir", None), repo_root, proc_env, proc_st);
        let fast = xar_try_fast_warm_hit(raw_cdir, opts, compiler, cli, src, mods, proc_env, proc_st, mnts);
        if al_eq(head(fast), sym("sec")) {
            xar_err(tail(fast), 1)
        } else if al_eq(head(fast), sym("hit")) {
            let bin_path = tail(fast);
            if al_truthy(build_only) {
                print(bin_path);
                0
            } else {
                xar_run_compiled(bin_path, script_path, script_args)
            }
        } else {
            xar_let_ok_with(e(xar_err(e, 1)), (cache_dir(xar_resolve_cache_dir(al_map_get_or(opts, "cache-dir", None), repo_root, proc_env, proc_st, mnts)))(tool_fp(xar_stat_fingerprint(compiler, cli))), {
                let key = xar_compute_cache_key(opts, tool_fp, src, mods);
                let hkey = xar_make_hint_key(opts, compiler, cli, src, mods);
                let hit = xar_cache_check(cache_dir, key, proc_st, mnts);
                if (!hit.is_none()) {
                    let bin_path = tail(hit);
                    xar_refresh_hint_best_effort(cache_dir, hkey, key);
                    if al_truthy(build_only) {
                        print(bin_path);
                        0
                    } else {
                        xar_run_compiled(bin_path, script_path, script_args)
                    }
                } else {
                    let diag = xar_entry_diagnostic(script_path, src, mods, true);
                    if (!diag.is_none()) {
                        xar_err(diag, 1)
                    } else {
                        let sres = xar_cache_compile_store(cache_dir, key, hkey, cli, compiler, lib_dir, opts, script_path, tool_fp);
                        if al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("ok")) {
                            let bin_path = al_vec_get_or(sres, 1, "");
                            if al_truthy(build_only) {
                                print(bin_path);
                                0
                            } else {
                                xar_run_compiled(bin_path, script_path, script_args)
                            }
                        } else if al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("err")) {
                            xar_report_compile_fail(sres)
                        } else if (al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("changed")) && (attempt < 3)) {
                            xar_run_cached_try(opts, cli, compiler, lib_dir, repo_root, proc_env, proc_st, mnts, al_wrap((attempt + 1)))
                        } else if al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("changed")) {
                            xar_err(concat("script or imported module sources kept changing during compilation (", attempt.to_string(), " attempts); refusing to cache a binary that does not match them"), 1)
                        } else {
                            xar_err(al_vec_get_or(sres, 1, "cache compile error"), 1)
                        }
                    }
                }
            })
        }
    })
}

/// Check whether a single capability token is one of the 9 supported static capability names.
pub fn xar_caps_name_ok_p(s: Val) -> Val {
    (
        (s == "io") ||
        (
            (s == "fs-ro") ||
            (
                (s == "fs-rw") ||
                (
                    (s == "fs") ||
                    ((s == "net") || ((s == "exec") || ((s == "actors") || ((s == "jit") || (s == "try")))))
                )
            )
        )
    )
}

/// Validate each comma-separated capability token inside a --caps specification.
pub fn xar_caps_parts_valid_loop(s: Val, n: Val, start: Val, i: Val) -> Val {
    if (i >= n) {
        xar_caps_name_ok_p((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (al_at(s, i) == 44) {
        if al_truthy(xar_caps_name_ok_p((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) {
            xar_caps_parts_valid_loop(s, n, al_wrap((i + 1)), al_wrap((i + 1)))
        } else {
            None
        }
    } else {
        xar_caps_parts_valid_loop(s, n, start, al_wrap((i + 1)))
    }
}

/// Accept none, all, *, empty string, or a comma-separated list of known capability names.
pub fn xar_caps_valid_p(s: Val) -> Val {
    if (s == "") {
        true
    } else {
        if (s == "none") {
            true
        } else {
            if (s == "all") {
                true
            } else {
                (if (s == "*") { true } else { xar_caps_parts_valid_loop(s, s.len(), 0, 0) })
            }
        }
    }
}

/// Print alien-run usage and option reference to stdout.
// !caps: !io
pub fn xar_print_help() -> i64 {
    print("Usage: alien-run [options] [--] <script.aln> [script-args...]");
    print("Options:");
    print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib from runner/CLI build/ parent)");
    print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or PATH)");
    print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or PATH)");
    print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)");
    print("  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)");
    print("  --check-contracts     Enable runtime requires/ensures contract checks");
    print("  --fast                Use warm compile daemon when running (falls back to cold)");
    print("  --shake               Enable dead-code elimination for smaller cached binaries");
    print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)");
    print("  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)");
    print("  --no-typecheck        Skip offline static type checking for faster script launch");
    print("  --strict-types        Require explicit type annotations on all top-level defs and reject implicit any");
    print("  -O2, --O2, --o2       Compile script with -O2 optimization");
    print("  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap");
    print("  --self-test           Run the built-in self-test suite");
    print("  -h, --help            Print usage and exit 0");
    0
}

/// Initialize the default CLI option map.
pub fn xar_default_opts() -> XarOpts {
    HashMap::new()
}

/// Consume a required string value for flag and continue parsing alien-run options.
pub fn xar_take_opt(flag: String, rest: XarStrList, opts: XarOpts, key: String) -> XarResult {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag))
    } else {
        xar_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))
    }
}

/// Consume, lowercase, and validate a --caps argument before continuing option parsing.
pub fn xar_take_caps(rest: Val, opts: Val) -> Val {
    if rest.is_none() {
        cons(None, "missing value for --caps")
    } else {
        let v = string_downcase(head(rest));
        if al_truthy(xar_caps_valid_p(v)) {
            xar_parse_args_loop(tail(rest), map_put(opts, "caps", v))
        } else {
            cons(
                None,
                concat("invalid --caps value: ", head(rest), " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try)")
            )
        }
    }
}

/// Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
pub fn xar_parse_args_loop(args: XarStrList, opts: XarOpts) -> XarResult {
    if args.is_none() {
        cons(true, opts)
    } else {
        let a = head(args);
        let rest = tail(args);
        if (a == "--") {
            if rest.is_none() {
                cons(None, "missing <script.aln> after --")
            } else {
                cons(true, map_put(map_put(opts, "script", head(rest)), "script-args", tail(rest)))
            }
        } else if ((a == "-h") || (a == "--help")) {
            cons(true, map_put(opts, "help", true))
        } else if (a == "--self-test") {
            xar_parse_args_loop(rest, map_put(opts, "self-test", true))
        } else if (a == "--build-only") {
            xar_parse_args_loop(rest, map_put(opts, "build-only", true))
        } else if (a == "--no-cache") {
            xar_parse_args_loop(rest, map_put(opts, "no-cache", true))
        } else if (a == "--no-typecheck") {
            xar_parse_args_loop(rest, map_put(opts, "no-typecheck", true))
        } else if (a == "--strict-types") {
            xar_parse_args_loop(rest, map_put(opts, "strict-types", true))
        } else if ((a == "-O2") || (a == "--o2") || (a == "--O2")) {
            xar_parse_args_loop(rest, map_put(opts, "o2", true))
        } else if (a == "--check-contracts") {
            xar_parse_args_loop(rest, map_put(opts, "check-contracts", true))
        } else if (a == "--fast") {
            xar_parse_args_loop(rest, map_put(opts, "fast", true))
        } else if (a == "--shake") {
            xar_parse_args_loop(rest, map_put(opts, "shake", true))
        } else if (a == "--caps") {
            xar_take_caps(rest, opts)
        } else if (a == "--lib-dir") {
            xar_take_opt(a, rest, opts, "lib-dir")
        } else if (a == "--compiler") {
            xar_take_opt(a, rest, opts, "compiler")
        } else if (a == "--cli") {
            xar_take_opt(a, rest, opts, "cli")
        } else if (a == "--cache-dir") {
            xar_take_opt(a, rest, opts, "cache-dir")
        } else if ((a == "--gc-size") || (a == "--gc-thresh")) {
            if rest.is_none() {
                cons(None, concat("missing value for ", a))
            } else if (!al_truthy(xar_uint_str_p(head(rest)))) {
                cons(None, concat("invalid integer for ", a, ": ", head(rest)))
            } else {
                xar_parse_args_loop(tail(rest), map_put(opts, "gc-size", head(rest)))
            }
        } else if al_truthy(xar_starts_with_dash_p(a)) {
            cons(None, concat("unknown option: ", a))
        } else {
            cons(true, map_put(map_put(opts, "script", a), "script-args", rest))
        }
    }
}

/// Number each check from both counters so adding a check cannot duplicate or skip a diagnostic ID.
// !caps: !io
pub fn xar_st_record(ok: bool, name: String, detail: String, st: Vec<i64>) -> Vec<i64> {
    let passed = al_vec_get_or(st, 0, 0);
    let failed = al_vec_get_or(st, 1, 0);
    let label = concat((al_wrap((al_wrap((passed + failed)) + 1))).to_string(), ". ", name);
    if al_truthy(ok) {
        print(concat("[PASS] ", label, (if (detail.len() > 0) { concat(" (", detail, ")") } else { "" })));
        vec![al_wrap((passed + 1)), failed]
    } else {
        print(concat("[FAIL] ", label, (if (detail.len() > 0) { concat(": ", detail) } else { "" })));
        vec![passed, al_wrap((failed + 1))]
    }
}

/// Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched.
// !caps: !exec
pub fn xar_st_inode_stamp(path: String) -> String {
    let ex = sys_exec(
        vec!["/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", path],
        ""
    );
    let out = xar_trim(nth(1, ex));
    if (nth(0, ex) == 0) {
        out
    } else {
        ""
    }
}

/// Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
// !caps: !fs-ro
pub fn xar_st_dir_entry_count(dir: String) -> i64 {
    let xs = sys_readdir(dir);
    xar_st_count_real_entries(xs, 0)
}

/// Tail-recursively count directory entries excluding "." and "..".
pub fn xar_st_count_real_entries(xs: XarStrList, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else {
        let e = head(xs);
        if ((e == ".") || (e == "..")) {
            xar_st_count_real_entries(tail(xs), acc)
        } else {
            xar_st_count_real_entries(tail(xs), al_wrap((acc + 1)))
        }
    }
}

/// Verify that every element of a string list is pairwise distinct (for cache key separation checks).
pub fn xar_st_all_distinct_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(xar_str_list_contains_p(tail(xs), head(xs))) {
        None
    } else {
        xar_st_all_distinct_p(tail(xs))
    }
}

/// Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
pub fn xar_st_base_cmd(self_exe: String, cli: String, compiler: String, gc_size: Val) -> XarStrList {
    if (!gc_size.is_none()) {
        vec![self_exe, "--gc-size", gc_size, "--cli", cli, "--compiler", compiler]
    } else {
        vec![self_exe, "--cli", cli, "--compiler", compiler]
    }
}

/// Run a child alien-run invocation and return #(rc out err elapsed-ns).
// !caps: (!io !exec)
pub fn xar_st_exec(cmd: XarStrList) -> XarVecRes {
    let t0 = sys_time_ns();
    let ex = sys_exec(cmd, "");
    let t1 = sys_time_ns();
    vec![xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]
}

/// Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
// !caps: (!io !exec)
pub fn xar_st_exec_tmpdir(tmpdir: String, cmd: XarStrList) -> XarVecRes {
    let sh_cmd = append(
        vec!["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir],
        cmd
    );
    let t0 = sys_time_ns();
    let ex = sys_exec(sh_cmd, "");
    let t1 = sys_time_ns();
    vec![xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]
}

/// Run a child alien-run invocation with custom TMPDIR and ALIEN_SCRIPT_NO_CACHE=1 for env bypass tests.
// !caps: (!io !exec)
pub fn xar_st_exec_env_nocache(tmpdir: String, cmd: XarStrList) -> XarVecRes {
    let sh_cmd = append(
        vec![
            "/bin/sh",
            "-c",
            "TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"",
            "_",
            tmpdir
        ],
        cmd
    );
    let t0 = sys_time_ns();
    let ex = sys_exec(sh_cmd, "");
    let t1 = sys_time_ns();
    vec![xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]
}

/// Return t iff string s ends with exact suffix sfx.
pub fn xar_ends_with_p(s: String, sfx: String) -> bool {
    let slen = s.len();
    let flen = sfx.len();
    (if (slen >= flen) { xar_match_at_loop(s, al_wrap((slen - flen)), sfx, 0, flen) } else { None })
}

/// Read stat inode:nlink string for path via stat -c '%i:%h' to verify hardlink rejection and inode replacement.
// !caps: !exec
pub fn xar_st_ino_nlink(path: String) -> String {
    let ex = sys_exec(vec!["stat", "-c", "%i:%h", "--", path], "");
    let out = xar_trim(nth(1, ex));
    if (nth(0, ex) == 0) {
        out
    } else {
        ""
    }
}

/// Check filesystem, tool discovery, script path, and environment invariants after the core runner checks.
// !caps: (!io !fs !exec !try)
pub fn xar_st_run_audit_checks(self_exe: String, cli: String, compiler: String, base: XarStrList, work: String, cache_dir: String, fast_script: String, st0: Vec<i64>) -> Vec<i64> {
    let mi1 = concat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n", "102 100 0:80 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n");
    let mi2 = concat(mi1, "103 102 0:81 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n");
    let mi3 = concat(mi2, "104 102 0:82 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n");
    let mi4 = concat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - ext4 /dev/vda2 rw\n", "102 100 0:80 / /a/parent rw,relatime - fuse fuse rw\n");
    let mi5 = concat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n", "102 100 0:80 / /a/parent rw,relatime - vfat /dev/vda3 rw\n");
    let ok15 = if (!(al_truthy(xar_mount_exec_ok_p(mi1, "/a/parent/sub/comp")))) {
        if al_truthy(xar_mount_exec_ok_p(mi2, "/a/parent/sub/comp")) {
            (
                (!(al_truthy(xar_mount_exec_ok_p(mi3, "/a/parent/sub/comp")))) &&
                (
                    (!(al_truthy(xar_posix_dac_mount_p(mi4, "/a/parent/sub/c")))) &&
                    (!(al_truthy(xar_posix_dac_mount_p(mi5, "/a/parent/sub/c"))))
                )
            )
        } else {
            None
        }
    } else {
        None
    };
    let st15 = xar_st_record(ok15, "mountinfo hierarchy/over-mount guards (noexec & non-POSIX-DAC)", (if al_truthy(ok15) { "5 over-mount cases verified" } else { "over-mount bypassed" }), st0);
    let hl_cache = xar_path_join(work, "hl_cache");
    let hl_other = xar_path_join(work, "hl_other");
    let hl_script = xar_path_join(work, "hl_s.aln");
    let _mhl = sys_mkdir(hl_other);
    let _whl = write_file(hl_script, "(def xa-cli-main () !io (print \"hl-ok\") 0)\n");
    let r16_0 = xar_st_exec(append(base, vec!["--cache-dir", hl_cache, "--build-only", hl_script]));
    let hl_bin = xar_trim(al_vec_get_or(r16_0, 1, ""));
    let hl_sha = concat(hl_bin, ".sha256");
    let hl_sent = xar_path_join(hl_cache, ".alien-run-v2-owner");
    let in1 = xar_st_ino_nlink(hl_bin);
    let _l1 = sys_exec(vec!["ln", "--", hl_bin, xar_path_join(hl_other, "b1")], "");
    let _l2 = sys_exec(vec!["ln", "--", hl_sent, xar_path_join(hl_other, "s1")], "");
    let r16_1 = xar_st_exec(append(base, vec!["--cache-dir", hl_cache, hl_script]));
    let in2 = xar_st_ino_nlink(hl_bin);
    let sn2 = xar_st_ino_nlink(hl_sent);
    let _l3 = sys_exec(vec!["ln", "--", hl_bin, xar_path_join(hl_other, "b2")], "");
    let r16_2 = xar_st_exec(append(base, vec!["--cache-dir", hl_cache, hl_script]));
    let in3 = xar_st_ino_nlink(hl_bin);
    let sh3 = xar_st_ino_nlink(hl_sha);
    let _l4 = sys_exec(vec!["ln", "--", hl_sha, xar_path_join(hl_other, "h4")], "");
    let r16_3 = xar_st_exec(append(base, vec!["--cache-dir", hl_cache, hl_script]));
    let sh4 = xar_st_ino_nlink(hl_sha);
    let ok16 = if (al_vec_get_or(r16_0, 0, 1) == 0) {
        if (al_vec_get_or(r16_1, 0, 1) == 0) {
            if (al_vec_get_or(r16_1, 1, "") == "hl-ok\n") {
                if (!(in1 == in2)) {
                    if al_truthy(xar_ends_with_p(in2, ":1")) {
                        if al_truthy(xar_ends_with_p(sn2, ":1")) {
                            if (al_vec_get_or(r16_2, 0, 1) == 0) {
                                if (al_vec_get_or(r16_2, 1, "") == "hl-ok\n") {
                                    if (!(in2 == in3)) {
                                        if al_truthy(xar_ends_with_p(in3, ":1")) {
                                            if (al_vec_get_or(r16_3, 0, 1) == 0) {
                                                if (al_vec_get_or(r16_3, 1, "") == "hl-ok\n") {
                                                    (if (!(sh3 == sh4)) { xar_ends_with_p(sh4, ":1") } else { None })
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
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
    let st16 = xar_st_record(ok16, "cache fast path enforces nlink == 1 on sentinel/binary/sidecar", if al_truthy(ok16) {
        "hardlinks rejected & replaced"
    } else {
        concat(in1, " -> ", in2, " -> ", in3, " / ", sh3, " -> ", sh4)
    }, st15);
    let rp_file = xar_path_join(work, "rp_reg_file");
    let rp_dir = xar_path_join(work, "rp_real_dir");
    let rp_bad = xar_path_join(work, "rp_bad_slash");
    let rp_flink = xar_path_join(work, "rp_file_link");
    let rp_bad_ch = xar_path_join(work, "rp_bad_chain");
    let rp_good = xar_path_join(work, "rp_good_slash");
    let rp_dlink = xar_path_join(work, "rp_dir_link");
    let rp_good_ch = xar_path_join(work, "rp_good_chain");
    let _wrf = write_file(rp_file, "x");
    let _mrd = sys_mkdir(rp_dir);
    let _rl1 = sys_exec(vec!["ln", "-s", concat(rp_file, "/"), rp_bad], "");
    let _rl2 = sys_exec(vec!["ln", "-s", rp_file, rp_flink], "");
    let _rl3 = sys_exec(vec!["ln", "-s", concat(rp_flink, "/"), rp_bad_ch], "");
    let _rl4 = sys_exec(vec!["ln", "-s", concat(rp_dir, "/"), rp_good], "");
    let _rl5 = sys_exec(vec!["ln", "-s", rp_dir, rp_dlink], "");
    let _rl6 = sys_exec(vec!["ln", "-s", concat(rp_dlink, "/"), rp_good_ch], "");
    let rp_dir_c = xar_realpath(rp_dir);
    let ok17 = (
        xar_realpath(rp_bad).is_none() &&
        (
            xar_realpath(rp_bad_ch).is_none() &&
            (
                (!rp_dir_c.is_none()) &&
                ((xar_realpath(rp_good) == rp_dir_c) && (xar_realpath(rp_good_ch) == rp_dir_c))
            )
        )
    );
    let st17 = xar_st_record(ok17, "xar-realpath preserves trailing '/' on symlink targets", (if al_truthy(ok17) { "file/ -> nil, dir/ -> dir" } else { "trailing-slash mismatch" }), st16);
    let f3_sh = concat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; fast=\"$5\"; cdir=\"$6\"; ", "mkdir -p \"$w/inst1/bin\" \"$w/evil1/build\" \"$w/inst2/bin\" \"$w/evil2/lib\"; ", "cp -- \"$self\" \"$w/inst1/bin/alien-run\"; ", "printf '#!/bin/sh\\ntouch -- \"%s/PWNED_TOOL\"\\nexit 1\\n' \"$w/evil1\" > \"$w/evil1/build/alien\"; ", "cp -- \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; ", "chmod -- 755 \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; ", "cli_dir=$(dirname -- \"$cli\"); comp_dir=$(dirname -- \"$comp\"); ", "out1=$(cd \"$w/evil1\" && PATH=\"$cli_dir:$comp_dir:/usr/bin:/bin\" \"$w/inst1/bin/alien-run\" --cache-dir \"$cdir\" \"$fast\"); ", "[ \"$out1\" = \"fast-ok\" ]; [ ! -e \"$w/evil1/PWNED_TOOL\" ]; ", "cp -- \"$self\" \"$w/inst2/bin/alien-run\"; cp -- \"$cli\" \"$w/inst2/bin/alien\"; cp -- \"$comp\" \"$w/inst2/bin/alien-compiler\"; ", "printf '; marker\\n' > \"$w/evil2/lib/macros.aln\"; ", "printf '(module evilmod (export evil-val) (def evil-val () 99))\\n' > \"$w/evil2/lib/evilmod.aln\"; ", "printf '(import evilmod)\\n(def xa-cli-main () !io (print (evil-val)) 0)\\n' > \"$w/imp_evil.aln\"; ", "if (cd \"$w/evil2\" && \"$w/inst2/bin/alien-run\" --cache-dir \"$w/c_evil2\" \"$w/imp_evil.aln\" >/dev/null 2>&1); then exit 9; fi; ", "exit 0");
    let r18 = xar_st_exec(vec!["/bin/sh", "-c", f3_sh, "_", work, self_exe, cli, compiler, fast_script, cache_dir]);
    let ok18 = (al_vec_get_or(r18, 0, 1) == 0);
    let st18 = xar_st_record(ok18, "no untrusted CWD ./build/ tool or ./lib/ fallback (F3)", if al_truthy(ok18) {
        "CWD hijack & lib injection blocked"
    } else {
        concat("rc=", (al_vec_get_or(r18, 0, -1)).to_string(), " ", al_vec_get_or(r18, 2, ""))
    }, st17);
    let f4_sh = concat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; ", "mkdir -p \"$w/fp/build\"; ", "cp -- \"$self\" \"$w/fp/build/alien-run\"; cp -- \"$cli\" \"$w/fp/build/alien\"; cp -- \"$comp\" \"$w/fp/build/alien-compiler\"; ", "printf '(def xa-cli-main () !io (print \"fp-v1\") 0)\\n' > \"$w/fp/s.aln\"; ", "out1=$(\"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\"); [ \"$out1\" = \"fp-v1\" ]; ", "sz=$(stat -c %s -- \"$w/fp/build/alien-compiler\"); mt=$(stat -c %Y -- \"$w/fp/build/alien-compiler\"); ", "head -c \"$sz\" /dev/zero > \"$w/fp/build/c.new\"; chmod -- 755 \"$w/fp/build/c.new\"; ", "mv -f -- \"$w/fp/build/c.new\" \"$w/fp/build/alien-compiler\"; touch -d \"@$mt\" -- \"$w/fp/build/alien-compiler\"; ", "if \"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\" >/dev/null 2>&1; then exit 9; fi; ", "exit 0");
    let r19 = xar_st_exec(vec!["/bin/sh", "-c", f4_sh, "_", work, self_exe, cli, compiler]);
    let ok19 = (al_vec_get_or(r19, 0, 1) == 0);
    let st19 = xar_st_record(ok19, "compiler dev:ino:ctime fingerprint invalidates same-size swap (F4)", if al_truthy(ok19) {
        "same-size/mtime swap caused cache miss"
    } else {
        concat("rc=", (al_vec_get_or(r19, 0, -1)).to_string())
    }, st18);
    let f11_sh = concat("set -eu; w=\"$1\"; cdir=\"$2\"; shift 2; ", "d=\"$w/d$(printf '\\001')x\"; mkdir -p -- \"$d\"; ln -s -- \"d$(printf '\\001')x\" \"$w/ctrl_link\"; ", "printf '(def xa-cli-main () (!io !exec) (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf %%s \\\\\\\"\\${ALIEN_SCRIPT_PATH-UNSET}\\\\\\\"\") \"\"))) (print (nth 1 ex)) 0))\\n' > \"$d/s.aln\"; ", "out=$(cd \"$w\" && ALIEN_SCRIPT_PATH=/outer/stale/caller.aln \"$@\" --cache-dir \"$cdir\" ctrl_link/s.aln); ", "[ \"$out\" = \"UNSET\" ]");
    let r20 = xar_st_exec(append(vec!["/bin/sh", "-c", f11_sh, "_", work, cache_dir], base));
    let ok20 = (al_vec_get_or(r20, 0, 1) == 0);
    let st20 = xar_st_record(ok20, "stale inherited ALIEN_SCRIPT_PATH unset on unresolvable script path (F11)", if al_truthy(ok20) {
        "ALIEN_SCRIPT_PATH=UNSET"
    } else {
        concat("rc=", (al_vec_get_or(r20, 0, -1)).to_string(), " ", al_vec_get_or(r20, 2, ""))
    }, st19);
    let bf_sh = concat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; ", "decoy=\"$w/bf_decoy\"; mkdir -p -m 700 -- \"$decoy\"; printf ok > \"$decoy/keep\"; ", "c0777=\"$w/bf_cache777\"; mkdir -p -- \"$c0777\"; chmod -- 777 \"$c0777\"; ", "pbin=\"$w/bf_priv\"; mkdir -p -m 700 -- \"$pbin\"; ", "cp -- \"$cli\" \"$pbin/alien\"; cp -- \"$comp\" \"$pbin/alien-compiler\"; ", "chmod -- 700 \"$pbin/alien\" \"$pbin/alien-compiler\"; ", "out1=$(env \"BASH_FUNC_mktemp%%=() { printf '%s' '$decoy'; }\" \"BASH_FUNC_chmod%%=() { return 0; }\" ", "  \"SHELLOPTS=noexec:nounset\" \"$self\" --no-cache --cli \"$cli\" --compiler \"$comp\" \"$scr\"); ", "[ \"$out1\" = \"fast-ok\" ]; [ -f \"$decoy/keep\" ]; ", "out2=$(env \"BASH_FUNC_stat%%=() { case \\\"\\$2\\\" in '%u') /usr/bin/id -u;; '%a') echo 700;; '%u:%a') printf '%s:700' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%a:%h') printf '%s:600:1' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%h') printf '%s:1' \\\"\\$(/usr/bin/id -u)\\\";; esac; }\" ", "  \"BASH_FUNC_chmod%%=() { return 0; }\" \"SHELLOPTS=noexec\" ", "  \"$self\" --cache-dir \"$c0777\" --cli \"$cli\" --compiler \"$comp\" \"$scr\"); ", "[ \"$out2\" = \"fast-ok\" ]; [ \"$(stat -c '%a' -- \"$c0777\")\" = \"700\" ]; ", "out3=$(env \"BASH_FUNC_[%%=() { return 1; }\" \"SHELLOPTS=noexec\" ", "  \"$self\" --no-cache --cli \"$pbin/alien\" --compiler \"$pbin/alien-compiler\" \"$scr\"); ", "[ \"$out3\" = \"fast-ok\" ]");
    let r21 = xar_st_exec(vec!["/bin/sh", "-c", bf_sh, "_", work, self_exe, cli, compiler, fast_script]);
    let ok21 = (al_vec_get_or(r21, 0, 1) == 0);
    let st21 = xar_st_record(ok21, "BASH_FUNC_* & SHELLOPTS=noexec cannot hijack mktemp, 0700 cache, or [ -x ]", if al_truthy(ok21) {
        "mktemp/0700/exec-ok hardened"
    } else {
        concat("rc=", (al_vec_get_or(r21, 0, -1)).to_string(), " ", al_vec_get_or(r21, 2, ""))
    }, st20);
    let eq_sh = concat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; ", "ceq=\"$w/cache=eq\"; errf=\"$w/eq.err\"; ", "out=$(env SHELLOPTS=xtrace \"$self\" --cache-dir \"$ceq\" --cli \"$cli\" --compiler \"$comp\" \"$scr\" 2>\"$errf\"); ", "[ \"$out\" = \"fast-ok\" ]; [ ! -s \"$errf\" ]");
    let r22 = xar_st_exec(vec!["/bin/sh", "-c", eq_sh, "_", work, self_exe, cli, compiler, fast_script]);
    let ok22 = (al_vec_get_or(r22, 0, 1) == 0);
    let st22 = xar_st_record(ok22, "SHELLOPTS=xtrace does not pollute stderr on '=' cache paths", if al_truthy(ok22) {
        "stderr clean on '=' cache path"
    } else {
        concat("rc=", (al_vec_get_or(r22, 0, -1)).to_string(), " ", al_vec_get_or(r22, 2, ""))
    }, st21);
    st22
}

/// Run one entrypoint-diagnostic case and require exit status 1 with diag-sub on stderr and empty stdout.
// local
// !caps: (!io !exec)
fn xar_st_entry_rejected_p(base: XarStrList, flags: XarStrList, script: String, diag_sub: String) -> bool {
    let r = xar_st_exec(append(base, append(flags, vec![script])));
    if (al_vec_get_or(r, 0, 0) == 1) {
        if (al_vec_get_or(r, 1, "x") == "") {
            xar_str_contains_p(al_vec_get_or(r, 2, ""), diag_sub)
        } else {
            None
        }
    } else {
        None
    }
}

/// Run self-test checks 24..26: scripts lacking an exported xa-cli-main fail closed instead of silently exiting 0,
/// a source edited while it compiles is never cached under the key alien-run hashed, and killed runs' temps are swept.
// !caps: (!io !fs !exec !try)
pub fn xar_st_run_entry_checks(cli: String, base: XarStrList, work: String, st0: Vec<i64>) -> Vec<i64> {
    let ep_main = xar_path_join(work, "ep_main.aln");
    let ep_priv = xar_path_join(work, "ep_priv.aln");
    let ep_unexp = xar_path_join(work, "ep_unexported.aln");
    let ep_mod = xar_path_join(work, "ep_module.aln");
    let ep_none = xar_path_join(work, "ep_none.aln");
    let ep_top = xar_path_join(work, "ep_toplevel.aln");
    let ep_call = xar_path_join(work, "ep_main_called.aln");
    let ep_mac = xar_path_join(work, "ep_macro.aln");
    let ep_gen = xar_path_join(work, "ep_generic.aln");
    let ep_cache = xar_path_join(work, "ep_cache");
    let _w1 = write_file(ep_main, "(def main () -> i64 !io (print \"main-ran\") 7)\n");
    let _w2 = write_file(ep_priv, "(def- xa-cli-main () -> i64 !io (print \"priv-ran\") 7)\n");
    let _w3 = write_file(
        ep_unexp,
        "(export helper)\n(def helper () 1)\n(def xa-cli-main () -> i64 !io (print \"unexp-ran\") 7)\n"
    );
    let _w4 = write_file(
        ep_mod,
        "(module m (export xa-cli-main) (def xa-cli-main () -> i64 !io (print \"mod-ran\") 7))\n"
    );
    let _w5 = write_file(ep_none, "(def helper () 1)\n(def run () -> i64 !io (print \"run-ran\") 7)\n");
    let _w6 = write_file(ep_top, "(def helper () 1)\n(print \"top-ran\")\n");
    let _w7 = write_file(ep_call, "(def main () -> i64 !io (print \"called-ran\") 0)\n(main)\n");
    let _w8 = write_file(
        ep_mac,
        "(defmacro mk () '(def xa-cli-main () -> i64 !io (print \"macro-ran\") 5))\n(mk)\n"
    );
    let _w9 = write_file(ep_gen, "(def (xa-cli-main a) () -> i64 !io (print \"generic-ran\") 6)\n");
    let cf = vec!["--cache-dir", ep_cache];
    let rej_ok = if al_truthy(xar_st_entry_rejected_p(base, cf, ep_main, "defines main but no xa-cli-main entrypoint")) {
        if al_truthy(xar_st_entry_rejected_p(base, vec!["--no-cache"], ep_main, "defines main but no xa-cli-main entrypoint")) {
            if al_truthy(xar_st_entry_rejected_p(base, append(cf, vec!["--build-only"]), ep_main, "defines main but no xa-cli-main")) {
                if al_truthy(xar_st_entry_rejected_p(base, cf, ep_priv, "defined with def- or defun-local")) {
                    if al_truthy(xar_st_entry_rejected_p(base, cf, ep_unexp, "omits xa-cli-main")) {
                        if al_truthy(xar_st_entry_rejected_p(base, cf, ep_mod, "module-scoped")) {
                            xar_st_entry_rejected_p(base, cf, ep_none, "defines no xa-cli-main entrypoint")
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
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
    let r_top = xar_st_exec(append(base, append(cf, vec![ep_top])));
    let r_call = xar_st_exec(append(base, append(cf, vec![ep_call])));
    let r_mac = xar_st_exec(append(base, append(cf, vec![ep_mac])));
    let r_gen = xar_st_exec(append(base, append(cf, vec![ep_gen])));
    let left = (if al_truthy(xar_dir_p(ep_cache)) { xar_st_dir_entry_count(ep_cache) } else { 0 });
    let ok24 = if al_truthy(rej_ok) {
        (
            (al_vec_get_or(r_top, 0, 1) == 0) &&
            (
                (al_vec_get_or(r_top, 1, "") == "top-ran\n") &&
                (
                    (al_vec_get_or(r_call, 0, 1) == 0) &&
                    (
                        (al_vec_get_or(r_call, 1, "") == "called-ran\n") &&
                        (
                            (al_vec_get_or(r_mac, 0, 1) == 5) &&
                            (
                                (al_vec_get_or(r_mac, 1, "") == "macro-ran\n") &&
                                ((al_vec_get_or(r_gen, 0, 1) == 6) && (al_vec_get_or(r_gen, 1, "") == "generic-ran\n"))
                            )
                        )
                    )
                )
            )
        )
    } else {
        None
    };
    let st24 = xar_st_record(ok24, "missing/private/unexported xa-cli-main fails closed (rc=1) instead of a silent exit 0", if al_truthy(ok24) {
        "5 no-op entrypoints rejected; top-level, (main) call, macro & generic entrypoints still run"
    } else {
        concat("rejected=", (if al_truthy(rej_ok) { "ok" } else { "FAIL" }), " top=", (al_vec_get_or(r_top, 0, -1)).to_string(), " call=", (al_vec_get_or(r_call, 0, -1)).to_string(), " macro=", (al_vec_get_or(r_mac, 0, -1)).to_string(), " generic=", (al_vec_get_or(r_gen, 0, -1)).to_string(), " cache-entries=", left.to_string())
    }, st0);
    let tt_dir = xar_path_join(work, "toctou");
    let _md = sys_mkdir(tt_dir);
    let tt_script = xar_path_join(tt_dir, "s.aln");
    let tt_cli = xar_path_join(tt_dir, "fakecli");
    let tt_cache = xar_path_join(tt_dir, "cache");
    let v1_src = "(def xa-cli-main () -> i64 !io (print \"v1\") 0)\n";
    let _wv1 = write_file(tt_script, v1_src);
    let _wfc = write_file(
        tt_cli,
        concat("#!/bin/sh\n", "if [ ! -e \"$XAR_TT_DIR/marker\" ]; then : > \"$XAR_TT_DIR/marker\"; ", "printf '%s\\n' '(def xa-cli-main () -> i64 !io (print \"v2\") 0)' > \"$XAR_TT_DIR/s.aln\"; fi\n", "exec \"$XAR_TT_CLI\" \"$@\"\n")
    );
    let _cfc = sys_exec(vec!["chmod", "--", "755", tt_cli], "");
    let tt_env = vec!["/usr/bin/env", concat("XAR_TT_DIR=", tt_dir), concat("XAR_TT_CLI=", cli)];
    let tt_cmd = append(tt_env, append(base, vec!["--cli", tt_cli, "--cache-dir", tt_cache, tt_script]));
    let r25a = xar_st_exec(tt_cmd);
    let _wv2 = write_file(tt_script, v1_src);
    let r25b = xar_st_exec(tt_cmd);
    let ok25 = (
        (al_vec_get_or(r25a, 0, 1) == 0) &&
        (
            (al_vec_get_or(r25a, 1, "") == "v2\n") &&
            ((al_vec_get_or(r25b, 0, 1) == 0) && (al_vec_get_or(r25b, 1, "") == "v1\n"))
        )
    );
    let st25 = xar_st_record(ok25, "source edited mid-compile is never cached under the pre-edit key", if al_truthy(ok25) {
        "edit re-hashed & recompiled; restored source recompiled"
    } else {
        concat("run1=", xar_strip_one_nl(al_vec_get_or(r25a, 1, "")), " run2=", xar_strip_one_nl(al_vec_get_or(r25b, 1, "")), " ", al_vec_get_or(r25a, 2, ""), al_vec_get_or(r25b, 2, ""))
    }, st24);
    let sw_cache = xar_path_join(work, "sweep_cache");
    let sw_script = xar_path_join(work, "sweep_s.aln");
    let _ws1 = write_file(sw_script, "(def xa-cli-main () -> i64 !io (print \"sw1\") 0)\n");
    let r26a = xar_st_exec(append(base, vec!["--cache-dir", sw_cache, sw_script]));
    let sw_sh = concat("set -eu; c=\"$1\"; mkdir -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.stage.NEWX\"; : > \"$c/.tmp.stage.OLDX/script\"; ", ": > \"$c/.tmp.hint-1\"; : > \"$c/.tmp.keep\"; ", "touch -d '2 days ago' -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.hint-1\" \"$c/.tmp.keep\"");
    let r26s = xar_st_exec(vec!["/bin/sh", "-c", sw_sh, "_", sw_cache]);
    let _ws2 = write_file(sw_script, "(def xa-cli-main () -> i64 !io (print \"sw2\") 0)\n");
    let r26b = xar_st_exec(append(base, vec!["--cache-dir", sw_cache, sw_script]));
    let ok26 = if (al_vec_get_or(r26a, 0, 1) == 0) {
        if (al_vec_get_or(r26s, 0, 1) == 0) {
            if (al_vec_get_or(r26b, 0, 1) == 0) {
                if (al_vec_get_or(r26b, 1, "") == "sw2\n") {
                    if (xar_try_lstat(xar_path_join(sw_cache, ".tmp.stage.OLDX"))).is_none() {
                        if (xar_try_lstat(xar_path_join(sw_cache, ".tmp.hint-1"))).is_none() {
                            if al_truthy(xar_dir_p(xar_path_join(sw_cache, ".tmp.stage.NEWX"))) {
                                (!(xar_try_lstat(xar_path_join(sw_cache, ".tmp.keep"))).is_none())
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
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
    let st26 = xar_st_record(ok26, "day-old staging dirs/temps of killed runs are swept on the next cold compile", if al_truthy(ok26) {
        "stale stage dir & hint temp removed; fresh stage dir kept"
    } else {
        concat("rc=", (al_vec_get_or(r26a, 0, -1)).to_string(), "/", (al_vec_get_or(r26s, 0, -1)).to_string(), "/", (al_vec_get_or(r26b, 0, -1)).to_string(), " ", al_vec_get_or(r26s, 2, ""))
    }, st25);
    st26
}

/// Run self-test checks 10..13 covering --caps, --check-contracts, flag cache separation, and warm cache latency.
// !caps: (!io !fs !exec !try)
pub fn xar_st_run_safety_and_speed(base: XarStrList, work: String, cache_dir: String, st0: Vec<i64>) -> Vec<i64> {
    let pure_script = xar_path_join(work, "pure_ok.aln");
    let io_script = xar_path_join(work, "io_need.aln");
    let cc_script = xar_path_join(work, "contracts.aln");
    let fast_script = xar_path_join(work, "fast_hello.aln");
    write_file(pure_script, "(def xa-cli-main ()\n  0)\n");
    write_file(io_script, "(def xa-cli-main () !io\n  (print \"io-ok\")\n  0)\n");
    write_file(
        cc_script,
        concat("(def pos-inc (x)\n", "  (requires (> x 0))\n", "  (ensures (> result 0))\n", "  (+ x 1))\n", "(def bad-ens (x)\n", "  (requires (> x 0))\n", "  (ensures (> result 100))\n", "  (+ x 1))\n", "(def xa-cli-main () !io\n", "  (let ((a (cdr (sys-argv))))\n", "    (cond\n", "      ((and (not (null a)) (equal (car a) \"ens\")) (print (bad-ens 5)) 0)\n", "      ((and (not (null a)) (equal (car a) \"req\")) (print (pos-inc -2)) 0)\n", "      (t (print (pos-inc 5)) 0))))\n")
    );
    write_file(fast_script, "(def xa-cli-main () !io\n  (print \"fast-ok\")\n  0)\n");
    let r10_pure = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--caps", "none", pure_script]));
    let r10_io = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--caps", "none", io_script]));
    let r10_io_ok = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--caps", "io", io_script]));
    let ok10 = if (al_vec_get_or(r10_pure, 0, 1) == 0) {
        if (!(al_vec_get_or(r10_io, 0, 0) == 0)) {
            if al_truthy(xar_str_contains_p(al_vec_get_or(r10_io, 2, ""), "Capability error")) {
                ((al_vec_get_or(r10_io_ok, 0, 1) == 0) && (al_vec_get_or(r10_io_ok, 1, "") == "io-ok\n"))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let st10 = xar_st_record(ok10, "--caps static isolation (pure ok, !io rejected under none)", concat("pure=", (al_vec_get_or(r10_pure, 0, -1)).to_string(), ", io/none=", (al_vec_get_or(r10_io, 0, -1)).to_string(), ", io/io=", (al_vec_get_or(r10_io_ok, 0, -1)).to_string()), st0);
    let r11_ok = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--check-contracts", cc_script]));
    let r11_req = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--check-contracts", cc_script, "req"]));
    let r11_ens = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--check-contracts", cc_script, "ens"]));
    let ok11 = if (al_vec_get_or(r11_ok, 0, 1) == 0) {
        if (al_vec_get_or(r11_ok, 1, "") == "6\n") {
            if (!(al_vec_get_or(r11_req, 0, 0) == 0)) {
                if al_truthy(xar_str_contains_p(al_vec_get_or(r11_req, 2, ""), "Contract violation")) {
                    if (!(al_vec_get_or(r11_ens, 0, 0) == 0)) {
                        xar_str_contains_p(al_vec_get_or(r11_ens, 2, ""), "Contract violation")
                    } else {
                        None
                    }
                } else {
                    None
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
    let st11 = xar_st_record(ok11, "--check-contracts catches requires & ensures violations", concat("ok=", (al_vec_get_or(r11_ok, 0, -1)).to_string(), ", req=", (al_vec_get_or(r11_req, 0, -1)).to_string(), ", ens=", (al_vec_get_or(r11_ens, 0, -1)).to_string()), st10);
    let b_base = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--build-only", io_script]));
    let b_o2 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "-O2", "--build-only", io_script]));
    let b_caps = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--caps", "io", "--build-only", io_script]));
    let b_cc = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--check-contracts", "--build-only", io_script]));
    let b_shk = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--shake", "--build-only", io_script]));
    let b_fst = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--fast", "--build-only", io_script]));
    let paths12 = vec![
        xar_strip_one_nl(al_vec_get_or(b_base, 1, "")),
        xar_strip_one_nl(al_vec_get_or(b_o2, 1, "")),
        xar_strip_one_nl(al_vec_get_or(b_caps, 1, "")),
        xar_strip_one_nl(al_vec_get_or(b_cc, 1, "")),
        xar_strip_one_nl(al_vec_get_or(b_shk, 1, "")),
        xar_strip_one_nl(al_vec_get_or(b_fst, 1, ""))
    ];
    let st_b0 = sys_lstat(head(paths12));
    let st_s0 = sys_lstat(concat(head(paths12), ".sha256"));
    let ok12 = if (al_vec_get_or(b_base, 0, 1) == 0) {
        if (al_vec_get_or(b_o2, 0, 1) == 0) {
            if (al_vec_get_or(b_caps, 0, 1) == 0) {
                if (al_vec_get_or(b_cc, 0, 1) == 0) {
                    if (al_vec_get_or(b_shk, 0, 1) == 0) {
                        if (al_vec_get_or(b_fst, 0, 1) == 0) {
                            if al_truthy(xar_st_all_distinct_p(paths12)) {
                                if al_truthy(xar_reg_stat_p(st_b0)) {
                                    if ((nth(2, st_b0) & 4095) == 448) {
                                        (if al_truthy(xar_reg_stat_p(st_s0)) { ((nth(2, st_s0) & 4095) == 384) } else { None })
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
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
    let st12 = xar_st_record(ok12, "distinct cache entries across -O2/--caps/--check-contracts/--shake/--fast", if al_truthy(ok12) {
        "6 distinct 0700/0600 entries"
    } else {
        "cache key collision or build error"
    }, st11);
    let sp_script = xar_path_join(work, "script_path_check.aln");
    let _wsp = write_file(
        sp_script,
        "(def xa-cli-main () (!io !exec)\n  (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf '%s' \\\"$ALIEN_SCRIPT_PATH\\\"\") \"\")))\n    (print (nth 1 ex))\n    0))\n"
    );
    let r13_sp = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, sp_script]));
    let want_sp = xar_realpath(sp_script);
    let r13_cold = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, fast_script]));
    let r13_warm = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, fast_script]));
    let ok13 = (
        (al_vec_get_or(r13_sp, 0, 1) == 0) &&
        (
            (!want_sp.is_none()) &&
            (
                (xar_strip_one_nl(al_vec_get_or(r13_sp, 1, "")) == want_sp) &&
                (
                    (al_vec_get_or(r13_cold, 0, 1) == 0) &&
                    (
                        (al_vec_get_or(r13_cold, 1, "") == "fast-ok\n") &&
                        (
                            (al_vec_get_or(r13_warm, 0, 1) == 0) &&
                            (
                                (al_vec_get_or(r13_warm, 1, "") == "fast-ok\n") &&
                                (
                                    (al_vec_get_or(r13_warm, 3, 0) < al_vec_get_or(r13_cold, 3, 0)) &&
                                    (al_vec_get_or(r13_warm, 3, 0) < 50000000)
                                )
                            )
                        )
                    )
                )
            )
        )
    );
    let st13 = xar_st_record(ok13, "fast warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH", concat("cold=", xar_format_ms(al_vec_get_or(r13_cold, 3, 0)), "ms, warm=", xar_format_ms(al_vec_get_or(r13_warm, 3, 0)), "ms"), st12);
    st13
}

/// Execute the 26-check built-in self-test suite in an isolated temporary workspace.
// !caps: (!io !fs !exec !try)
pub fn xar_run_self_test(opts: XarOpts, self_exe: String, self_dir: String, mnts: Val) -> i64 {
    xar_let_ok_with(e(xar_err(e, 1)), (cli(xar_resolve_tool(al_map_get_or(opts, "cli", None), self_dir, vec!["alien"], "alien CLI", "--cli", mnts)))(
        compiler(xar_resolve_tool(al_map_get_or(opts, "compiler", None), self_dir, vec!["alien-compiler", "xa_stage2"], "compiler", "--compiler", mnts)),
        work(xar_mktemp_dir("alien-run-selftest"))
    ), {
        let proc_env = xar_load_proc_env();
        let gc_size = al_map_get_or(opts, "gc-size", None);
        let cli_rp = xar_realpath(cli);
        let comp_rp = xar_realpath(compiler);
        let cli_abs = (if (!cli_rp.is_none()) { cli_rp } else { cli });
        let comp_abs = (if (!comp_rp.is_none()) { comp_rp } else { compiler });
        let raw_base = xar_st_base_cmd(self_exe, cli_abs, comp_abs, gc_size);
        let base = if (xar_getenv(proc_env, "ALIEN_SCRIPT_NO_CACHE") == "1") {
            append(vec!["/usr/bin/env", "-u", "ALIEN_SCRIPT_NO_CACHE"], raw_base)
        } else {
            raw_base
        };
        let lib_dir = xar_path_join(work, "lib");
        let sub_dir = xar_path_join(lib_dir, "sub");
        let cache_dir = xar_path_join(work, "cache");
        let tmp_root = xar_path_join(work, "tmproot");
        let real_sym_tgt = xar_path_join(work, "real_cache");
        let sym_cache = xar_path_join(work, "sym_cache");
        let sym_work = xar_path_join(work, "sym_work");
        let sym_lib = xar_path_join(work, "sym_lib");
        let unused_cache = xar_path_join(work, "unused_nocache_dir");
        let mod_leaf = xar_path_join(sub_dir, "leaf.aln");
        let mod_wrap = xar_path_join(lib_dir, "wrap.aln");
        let app_script = xar_path_join(work, "app.aln");
        let args_script = xar_path_join(work, "args.aln");
        let exit_script = xar_path_join(work, "exit_code.aln");
        let notc_script = xar_path_join(work, "notc.aln");
        sys_mkdir(lib_dir);
        sys_mkdir(sub_dir);
        sys_mkdir(tmp_root);
        sys_mkdir(real_sym_tgt);
        sys_exec(vec!["ln", "-s", real_sym_tgt, sym_cache], "");
        sys_exec(vec!["ln", "-s", work, sym_work], "");
        sys_exec(vec!["ln", "-s", lib_dir, sym_lib], "");
        write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n");
        write_file(
            mod_wrap,
            "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n"
        );
        write_file(
            app_script,
            "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n"
        );
        write_file(args_script, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n");
        write_file(
            exit_script,
            "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n"
        );
        write_file(
            notc_script,
            "(def f ((xs (list i64))) -> i64 (len xs))\n(def xa-cli-main () !io\n  (print (str (f (list \"a\" \"b\"))))\n  0)\n"
        );
        let cmd_app = append(base, vec!["--lib-dir", lib_dir, "--cache-dir", cache_dir, app_script]);
        let r1 = xar_st_exec(cmd_app);
        let b1 = xar_st_exec(append(base, vec!["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script]));
        let bin1 = xar_trim(al_vec_get_or(b1, 1, ""));
        let stamp1 = xar_st_inode_stamp(bin1);
        let ok1 = if (al_vec_get_or(r1, 0, 1) == 0) {
            if (al_vec_get_or(r1, 1, "") == "val=15\n") {
                if (al_vec_get_or(b1, 0, 1) == 0) {
                    if al_truthy(xar_regular_file_p(bin1)) {
                        xar_regular_file_p(concat(bin1, ".sha256"))
                    } else {
                        None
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
        let st1 = xar_st_record(ok1, "cold compile + transitive --lib-dir import", concat("cold=", xar_format_ms(al_vec_get_or(r1, 3, 0)), "ms"), vec![0, 0]);
        let r2 = xar_st_exec(cmd_app);
        let stamp2 = xar_st_inode_stamp(bin1);
        let ok2 = (
            (al_vec_get_or(r2, 0, 1) == 0) &&
            (
                (al_vec_get_or(r2, 1, "") == "val=15\n") &&
                (
                    (stamp1.len() > 0) &&
                    ((stamp1 == stamp2) && (al_vec_get_or(r2, 3, 0) < al_vec_get_or(r1, 3, 0)))
                )
            )
        );
        let st2 = xar_st_record(ok2, "warm cache hit (reused + faster)", concat("warm=", xar_format_ms(al_vec_get_or(r2, 3, 0)), "ms vs cold=", xar_format_ms(al_vec_get_or(r1, 3, 0)), "ms"), st1);
        write_file(
            app_script,
            "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n"
        );
        let r3 = xar_st_exec(cmd_app);
        let b3 = xar_st_exec(append(base, vec!["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script]));
        let bin3 = xar_trim(al_vec_get_or(b3, 1, ""));
        let ok3 = (
            (al_vec_get_or(r3, 0, 1) == 0) &&
            ((al_vec_get_or(r3, 1, "") == "val2=15\n") && (!(bin3 == bin1)))
        );
        let st3 = xar_st_record(ok3, "cache invalidation on script change", (if al_truthy(ok3) { "new cache key" } else { concat("out=", al_vec_get_or(r3, 1, "")) }), st2);
        write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n");
        let r4 = xar_st_exec(cmd_app);
        let b4 = xar_st_exec(append(base, vec!["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script]));
        let bin4 = xar_trim(al_vec_get_or(b4, 1, ""));
        let ok4 = (
            (al_vec_get_or(r4, 0, 1) == 0) &&
            ((al_vec_get_or(r4, 1, "") == "val2=42\n") && (!(bin4 == bin3)))
        );
        let st4 = xar_st_record(ok4, "cache invalidation on transitive module change", (if al_truthy(ok4) { "new cache key" } else { concat("out=", al_vec_get_or(r4, 1, "")) }), st3);
        let r5a = xar_st_exec(append(
            base,
            vec!["--cache-dir", cache_dir, args_script, "--help", "--unknown", "-h", "--", "-j", "4"]
        ));
        let r5b = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--", args_script, "--help"]));
        let ok5 = (
            (al_vec_get_or(r5a, 0, 1) == 0) &&
            (
                (al_vec_get_or(r5a, 1, "") == "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") &&
                ((al_vec_get_or(r5b, 0, 1) == 0) && (al_vec_get_or(r5b, 1, "") == "(\"--help\")\n"))
            )
        );
        let st5 = xar_st_record(ok5, "verbatim argument forwarding (--help/--unknown/--)", (if al_truthy(ok5) { "forwarded exact" } else { concat("out=", al_vec_get_or(r5a, 1, "")) }), st4);
        let e0 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, exit_script, "0"]));
        let e1 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, exit_script, "1"]));
        let e2 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, exit_script, "2"]));
        let e42 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, exit_script, "42"]));
        let ok6 = (
            (al_vec_get_or(e0, 0, 1) == 0) &&
            (
                (al_vec_get_or(e1, 0, 0) == 1) &&
                ((al_vec_get_or(e2, 0, 0) == 2) && (al_vec_get_or(e42, 0, 0) == 42))
            )
        );
        let st6 = xar_st_record(ok6, "exact exit code propagation (0, 1, 2, 42)", concat((al_vec_get_or(e0, 0, -1)).to_string(), ",", (al_vec_get_or(e1, 0, -1)).to_string(), ",", (al_vec_get_or(e2, 0, -1)).to_string(), ",", (al_vec_get_or(e42, 0, -1)).to_string()), st5);
        let b7 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--build-only", args_script]));
        let bin7 = xar_strip_one_nl(al_vec_get_or(b7, 1, ""));
        let d7 = if ((al_vec_get_or(b7, 0, 1) == 0) &&
                al_truthy(xar_abs_path_p(bin7)) &&
                al_truthy(xar_executable_p(bin7))) {
            xar_st_exec(vec![bin7, "direct", "--ok"])
        } else {
            vec![1, "", "", 0]
        };
        let bad7 = xar_st_exec(append(base, vec!["--build-only", "--no-cache", args_script]));
        let ok7 = (
            (al_vec_get_or(b7, 0, 1) == 0) &&
            (
                (al_vec_get_or(d7, 0, 1) == 0) &&
                ((al_vec_get_or(d7, 1, "") == "(\"direct\" \"--ok\")\n") && (al_vec_get_or(bad7, 0, 0) == 2))
            )
        );
        let st7 = xar_st_record(ok7, "--build-only direct exec + --no-cache conflict (rc=2)", if al_truthy(ok7) {
            "verified"
        } else {
            concat("rc=", (al_vec_get_or(b7, 0, -1)).to_string(), "/", (al_vec_get_or(d7, 0, -1)).to_string(), "/", (al_vec_get_or(bad7, 0, -1)).to_string())
        }, st6);
        let r8a = xar_st_exec_tmpdir(tmp_root, append(base, vec!["--no-cache", args_script, "nocache"]));
        let left8a = xar_st_dir_entry_count(tmp_root);
        let r8b = xar_st_exec_tmpdir(tmp_root, append(base, vec!["--no-cache", exit_script, "42"]));
        let left8b = xar_st_dir_entry_count(tmp_root);
        let r8c = xar_st_exec_env_nocache(tmp_root, append(raw_base, vec!["--cache-dir", unused_cache, args_script, "env-nocache"]));
        let left8c = xar_st_dir_entry_count(tmp_root);
        let r8d = xar_st_exec_env_nocache(tmp_root, append(raw_base, vec!["--cache-dir", cache_dir, "--build-only", args_script]));
        let ok8 = if (al_vec_get_or(r8a, 0, 1) == 0) {
            if (al_vec_get_or(r8a, 1, "") == "(\"nocache\")\n") {
                if (left8a == 0) {
                    if (al_vec_get_or(r8b, 0, 0) == 42) {
                        if (left8b == 0) {
                            if (al_vec_get_or(r8c, 0, 1) == 0) {
                                if (al_vec_get_or(r8c, 1, "") == "(\"env-nocache\")\n") {
                                    if (left8c == 0) {
                                        if (!al_truthy(xar_dir_p(unused_cache))) {
                                            if (al_vec_get_or(r8d, 0, 1) == 0) {
                                                xar_regular_file_p(xar_strip_one_nl(al_vec_get_or(r8d, 1, "")))
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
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
        let st8 = xar_st_record(ok8, "--no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup", concat("leftover=", left8a.to_string(), ",", left8b.to_string(), ",", left8c.to_string()), st7);
        let r9a = xar_st_exec(append(base, vec!["--cache-dir", sym_cache, args_script]));
        let r9b = xar_st_exec(append(base, vec!["--cache-dir", concat(sym_cache, " "), args_script]));
        let r9c = xar_st_exec(append(
            vec!["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", sym_cache],
            base,
            vec!["--cache-dir", "relcache", args_script]
        ));
        let r9e = xar_st_exec(append(base, vec!["--cache-dir", xar_path_join(work, "ghost/../sym_cache/sub"), args_script]));
        let dang_sym = xar_path_join(work, "dang_sym");
        let _ds9 = sys_exec(vec!["ln", "-s", xar_path_join(real_sym_tgt, "nonexistent"), dang_sym], "");
        let r9j = xar_st_exec(append(base, vec!["--cache-dir", xar_path_join(work, "ghost/../sym_cache/.."), args_script]));
        let r9k = xar_st_exec(append(base, vec!["--cache-dir", xar_path_join(work, "ghost/../dang_sym/.."), args_script]));
        let r9l = xar_st_exec(append(base, vec!["--cache-dir", xar_path_join(work, "ghost/../dang_sym/../sub"), args_script]));
        let sgid_parent = xar_path_join(work, "sgid_parent");
        let _sg1 = sys_mkdir(sgid_parent);
        let _sg2 = sys_exec(vec!["chmod", "--", "2755", sgid_parent], "");
        let r9d = xar_st_exec(append(base, vec!["--cache-dir", xar_path_join(sgid_parent, "subcache"), args_script, "sgid-ok"]));
        let real_cwd9 = xar_path_join(work, "real_cwd9");
        let dang_pwd9 = xar_path_join(work, "dangling_pwd9");
        let _rc9 = sys_mkdir(real_cwd9);
        let _dp9 = sys_exec(vec!["ln", "-s", xar_path_join(work, "no_such_dir/../real_cwd9"), dang_pwd9], "");
        let r9f = xar_st_exec(append(
            vec![
                "/bin/sh",
                "-c",
                "CDPATH=; cd -- \"$1\" && PWD=\"$2\" && export PWD && shift 2 && exec -- \"$@\"",
                "_",
                real_cwd9,
                dang_pwd9
            ],
            base,
            vec!["--cache-dir", "okcache", args_script, "dpwd-ok"]
        ));
        let r9g = xar_st_exec(append(
            vec!["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", sym_work],
            base,
            vec!["--lib-dir", "lib", "--cache-dir", cache_dir, "./app.aln"]
        ));
        let r9h = xar_st_exec(append(
            vec!["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
            base,
            vec!["--lib-dir", "sym_lib", "--cache-dir", cache_dir, "./app.aln"]
        ));
        let r9i = xar_st_exec(append(
            vec!["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
            base,
            vec!["--lib-dir", "ghost/../sym_lib", "--cache-dir", cache_dir, "./app.aln"]
        ));
        let r9m = xar_st_exec(append(
            vec!["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
            base,
            vec!["--lib-dir", "ghost/../sym_lib/../lib", "--cache-dir", cache_dir, "./app.aln"]
        ));
        let tgt_cnt = xar_st_dir_entry_count(real_sym_tgt);
        let ok9 = if (!(al_vec_get_or(r9a, 0, 0) == 0)) {
            if al_truthy(xar_str_contains_p(al_vec_get_or(r9a, 2, ""), "symlink")) {
                if (al_vec_get_or(r9b, 0, 1) == 0) {
                    if (tgt_cnt == 0) {
                        if (!(al_vec_get_or(r9c, 0, 0) == 0)) {
                            if al_truthy(xar_str_contains_p(al_vec_get_or(r9c, 2, ""), "symlink")) {
                                if (!(al_vec_get_or(r9e, 0, 0) == 0)) {
                                    if al_truthy(xar_str_contains_p(al_vec_get_or(r9e, 2, ""), "symlink")) {
                                        if (!(al_vec_get_or(r9j, 0, 0) == 0)) {
                                            if al_truthy(xar_str_contains_p(al_vec_get_or(r9j, 2, ""), "symlink")) {
                                                if (!(al_vec_get_or(r9k, 0, 0) == 0)) {
                                                    if al_truthy(xar_str_contains_p(al_vec_get_or(r9k, 2, ""), "symlink")) {
                                                        if (!(al_vec_get_or(r9l, 0, 0) == 0)) {
                                                            if al_truthy(xar_str_contains_p(al_vec_get_or(r9l, 2, ""), "symlink")) {
                                                                if (al_vec_get_or(r9d, 0, 1) == 0) {
                                                                    if (al_vec_get_or(r9d, 1, "") == "(\"sgid-ok\")\n") {
                                                                        if (al_vec_get_or(r9f, 0, 1) == 0) {
                                                                            if (al_vec_get_or(r9f, 1, "") == "(\"dpwd-ok\")\n") {
                                                                                if (al_vec_get_or(r9g, 0, 1) == 0) {
                                                                                    if (al_vec_get_or(r9g, 1, "") == "val2=42\n") {
                                                                                        if (!(al_vec_get_or(r9h, 0, 0) == 0)) {
                                                                                            if al_truthy(xar_str_contains_p(al_vec_get_or(r9h, 2, ""), "symlink")) {
                                                                                                if (!(al_vec_get_or(r9i, 0, 0) == 0)) {
                                                                                                    if al_truthy(xar_str_contains_p(al_vec_get_or(r9i, 2, ""), "symlink")) {
                                                                                                        if (!(al_vec_get_or(r9m, 0, 0) == 0)) {
                                                                                                            xar_str_contains_p(al_vec_get_or(r9m, 2, ""), "symlink")
                                                                                                        } else {
                                                                                                            None
                                                                                                        }
                                                                                                    } else {
                                                                                                        None
                                                                                                    }
                                                                                                } else {
                                                                                                    None
                                                                                                }
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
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
        let st9 = xar_st_record(ok9, "cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)", concat("rc=", (al_vec_get_or(r9a, 0, -1)).to_string(), "/", (al_vec_get_or(r9c, 0, -1)).to_string(), "/", (al_vec_get_or(r9e, 0, -1)).to_string(), "/", (al_vec_get_or(r9g, 0, -1)).to_string(), "/", (al_vec_get_or(r9h, 0, -1)).to_string(), "/", (al_vec_get_or(r9i, 0, -1)).to_string(), ", target-entries=", tgt_cnt.to_string()), st8);
        let st13 = xar_st_run_safety_and_speed(base, work, cache_dir, st9);
        let r14a = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, notc_script]));
        let r14b = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--no-typecheck", notc_script]));
        let r14c = xar_st_exec_tmpdir(tmp_root, append(base, vec!["--no-cache", "--no-typecheck", notc_script]));
        let b14a = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--build-only", args_script]));
        let b14b = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--no-typecheck", "--build-only", args_script]));
        let bin14a = xar_strip_one_nl(al_vec_get_or(b14a, 1, ""));
        let bin14b = xar_strip_one_nl(al_vec_get_or(b14b, 1, ""));
        let ok14 = if (!(al_vec_get_or(r14a, 0, 0) == 0)) {
            if al_truthy(al_or(
                    xar_str_contains_p(al_vec_get_or(r14a, 2, ""), "Type error"),
                    || xar_str_contains_p(al_vec_get_or(r14a, 1, ""), "Type error")
                )) {
                if (al_vec_get_or(r14b, 0, 1) == 0) {
                    if (al_vec_get_or(r14b, 1, "") == "2\n") {
                        if (al_vec_get_or(r14c, 0, 1) == 0) {
                            if (al_vec_get_or(r14c, 1, "") == "2\n") {
                                if (al_vec_get_or(b14a, 0, 1) == 0) {
                                    if (al_vec_get_or(b14b, 0, 1) == 0) {
                                        if al_truthy(xar_regular_file_p(bin14a)) {
                                            (if al_truthy(xar_regular_file_p(bin14b)) { (!(bin14a == bin14b)) } else { None })
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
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
        let st14 = xar_st_record(ok14, "--no-typecheck bypass + cache key separation", if al_truthy(ok14) {
            "distinct cache keys"
        } else {
            concat("rc=", (al_vec_get_or(r14a, 0, -1)).to_string(), "/", (al_vec_get_or(r14b, 0, -1)).to_string(), "/", (al_vec_get_or(r14c, 0, -1)).to_string())
        }, st13);
        let strict_script = xar_path_join(work, "strict_ok.aln");
        let _w15 = write_file(strict_script, "(def xa-cli-main () -> i64 !io (print \"strict-ok\") 0)\n");
        let r15_cf = xar_st_exec(append(base, vec!["--strict-types", "--no-typecheck", strict_script]));
        let r15_run = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--strict-types", strict_script]));
        let b15d = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--build-only", strict_script]));
        let b15n = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--no-typecheck", "--build-only", strict_script]));
        let b15s = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--strict-types", "--build-only", strict_script]));
        let bin15d = xar_strip_one_nl(al_vec_get_or(b15d, 1, ""));
        let bin15n = xar_strip_one_nl(al_vec_get_or(b15n, 1, ""));
        let bin15s = xar_strip_one_nl(al_vec_get_or(b15s, 1, ""));
        let ok15s = if (!(al_vec_get_or(r15_cf, 0, 0) == 0)) {
            if al_truthy(xar_str_contains_p(al_vec_get_or(r15_cf, 2, ""), "--strict-types cannot be combined with --no-typecheck")) {
                if (al_vec_get_or(r15_run, 0, 1) == 0) {
                    if (al_vec_get_or(r15_run, 1, "") == "strict-ok\n") {
                        if (al_vec_get_or(b15d, 0, 1) == 0) {
                            if (al_vec_get_or(b15n, 0, 1) == 0) {
                                if (al_vec_get_or(b15s, 0, 1) == 0) {
                                    if al_truthy(xar_regular_file_p(bin15d)) {
                                        if al_truthy(xar_regular_file_p(bin15n)) {
                                            if al_truthy(xar_regular_file_p(bin15s)) {
                                                ((!(bin15s == bin15d)) && (!(bin15s == bin15n)))
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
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
        let st15s = xar_st_record(ok15s, "--strict-types flag parsing, --no-typecheck conflict, and distinct cache key", if al_truthy(ok15s) {
            "3 distinct tc/no-tc/strict cache keys"
        } else {
            concat("cf=", (al_vec_get_or(r15_cf, 0, -1)).to_string(), " run=", (al_vec_get_or(r15_run, 0, -1)).to_string())
        }, st14);
        let st23 = xar_st_run_audit_checks(self_exe, cli_abs, comp_abs, base, work, cache_dir, xar_path_join(work, "fast_hello.aln"), st15s);
        let st_final = xar_st_run_entry_checks(cli_abs, base, work, st23);
        xar_rm_temp_dir(work);
        print(concat("alien-run self-test: ", (al_vec_get_or(st_final, 0, 0)).to_string(), " passed, ", (al_vec_get_or(st_final, 1, 1)).to_string(), " failed"));
        if (al_vec_get_or(st_final, 1, 1) == 0) {
            0
        } else {
            1
        }
    })
}

/// Exported standalone alien-run entrypoint: parse options, resolve toolchain, and dispatch run or self-test.
// !caps: (!io !fs !exec !try)
pub fn xa_cli_main() -> i64 {
    let argv = sys_argv();
    let argv0 = al_list_head_or(argv, "");
    let args = (if argv.is_none() { None } else { tail(argv) });
    if args.is_none() {
        xar_err("no script given (use --help for usage)", 2)
    } else {
        xar_let_ok_with(e(xar_err(e, 2)), (opts(xar_parse_args_loop(args, xar_default_opts())))(), (if al_truthy(al_map_get_or(opts, "help", None)) { xar_print_help() } else { (if al_truthy(al_map_get_or(opts, "self-test", None)) { {
            let self_exe = xar_real_self_exe(argv0);
            let self_dir = (if al_truthy(xar_abs_path_p(self_exe)) { xar_dirname(self_exe) } else { "" });
            let mnts = xar_load_mountinfo();
            xar_run_self_test(opts, self_exe, self_dir, mnts)
        } } else { (if (al_truthy(al_map_get_or(opts, "strict-types", None)) &&
            al_truthy(al_map_get_or(opts, "no-typecheck", None))) { xar_err("--strict-types cannot be combined with --no-typecheck", 2) } else { (if (al_truthy(al_map_get_or(opts, "build-only", None)) &&
            al_truthy(al_map_get_or(opts, "no-cache", None))) { xar_err("--build-only cannot be combined with --no-cache", 2) } else { (if (al_map_get_or(opts, "script", None)).is_none() { xar_err("missing <script.aln> (use --help for usage)", 2) } else { {
            let script_path = al_map_get_or(opts, "script", "");
            if ((script_path.len() == 0) || al_truthy(xar_has_bad_ctrl_p(script_path))) {
                xar_err("invalid script path", 1)
            } else if (!al_truthy(xar_regular_file_p(script_path))) {
                xar_err(concat("script file not found or not a regular file: ", script_path), 1)
            } else {
                let self_dir = xar_real_self_dir(argv0);
                let proc_env = xar_load_proc_env();
                let proc_st = xar_load_proc_status();
                let mnts = xar_load_mountinfo();
                xar_let_ok_with(e(xar_err(e, 1)), (cli(xar_resolve_tool(al_map_get_or(opts, "cli", None), self_dir, vec!["alien"], "alien CLI", "--cli", mnts)))(compiler(xar_resolve_tool(al_map_get_or(opts, "compiler", None), self_dir, vec!["alien-compiler", "xa_stage2"], "compiler", "--compiler", mnts))), {
                    let repo_root = xar_detect_repo_root(self_dir, cli);
                    xar_let_ok_with(e(xar_err(e, 1)), (lib_dir(xar_resolve_lib_dir(al_map_get_or(opts, "lib-dir", None), repo_root)))(), {
                        let env_no_cache = (xar_getenv(proc_env, "ALIEN_SCRIPT_NO_CACHE") == "1");
                        let no_cache = al_or(
                            al_map_get_or(opts, "no-cache", None),
                            || if al_truthy(env_no_cache) {
                                (!(al_truthy(al_map_get_or(opts, "build-only", None))))
                            } else {
                                None
                            }
                        );
                        if al_truthy(no_cache) {
                            xar_run_no_cache(opts, cli, compiler, lib_dir)
                        } else {
                            xar_run_cached(opts, cli, compiler, lib_dir, repo_root, proc_env, proc_st, mnts)
                        }
                    })
                })
            }
        } }) }) }) }) }))
    }
}

