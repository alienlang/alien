// [Alien pure view (rust) | 108 fns, 0 structs | 49 effectful]
// effects: sys-exec=22
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Short-circuiting Result binder: (t . val) binds val; (nil . err) returns early.
defmacro(xar_let_ok, bnds(_rest, body), (if bnds.is_none() { (if tail(body).is_none() { head(body) } else { quasiquote(unquote_splicing(body)) }) } else { {
    let b = head(bnds);
    quasiquote({
    let res_ = unquote(nth(1, b));
    if head(res_).is_none() {
        res_
    } else {
        let unquote: Car<B> = tail(res_);
        xar_let_ok(unquote(tail(bnds)), unquote_splicing(body))
    }
})
} }));

/// Result binder invoking custom error handler (evar ebody) on (nil . err).
defmacro(xar_let_ok_with, err_spec(bnds, _rest, body), (if bnds.is_none() { (if tail(body).is_none() { head(body) } else { quasiquote(unquote_splicing(body)) }) } else { {
    let b = head(bnds);
    let evar = head(err_spec);
    let ebody = head(tail(err_spec));
    quasiquote({
    let res_ = unquote(nth(1, b));
    if head(res_).is_none() {
        let unquote: Evar = tail(res_);
        unquote(ebody)
    } else {
        let unquote: Car<B> = tail(res_);
        xar_let_ok_with(unquote(err_spec), unquote(tail(bnds)), unquote_splicing(body))
    }
})
} }));

/// Tagged-error binder invoking custom error handler (evar ebody) on ('err . msg).
defmacro(xar_let_err_with, err_spec(bnds, _rest, body), (if bnds.is_none() { (if tail(body).is_none() { head(body) } else { quasiquote(unquote_splicing(body)) }) } else { {
    let b = head(bnds);
    let evar = head(err_spec);
    let ebody = head(tail(err_spec));
    quasiquote({
    let res_ = unquote(nth(1, b));
    if al_eq(head(res_), sym("err")) {
        let unquote: Evar = tail(res_);
        unquote(ebody)
    } else {
        let unquote: Car<B> = tail(res_);
        xar_let_err_with(unquote(err_spec), unquote(tail(bnds)), unquote_splicing(body))
    }
})
} }));

/// Write non-empty text to stdout without duplicating a trailing newline.
// !caps: !io
pub fn xar_write_stdout(s: Val) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (al_at(s, -1) == 10) {
        print((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        print(s)
    }
}

/// Write non-empty text to fd 2 via print-err without duplicating a trailing newline.
// !caps: !io
pub fn xar_print_err_raw(s: Val, n: Val) -> Val {
    if (al_at(s, -1) == 10) {
        print_err((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        print_err(s)
    }
}

/// Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise.
// !caps: (!io !fs-ro)
pub fn xar_write_stderr(s: Val) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (!sys_stat("/dev/stderr").is_none()) {
        xar_print_err_raw(s, n)
    } else {
        xar_write_stdout(s)
    }
}

/// Relay captured child stdout and stderr faithfully without adding spurious blank lines.
// !caps: (!io !fs-ro)
pub fn xar_forward_io(out: Val, err: Val) -> Val {
    xar_write_stdout(out);
    xar_write_stderr(err);
    None
}

/// Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
pub fn xar_norm_rc(rc: Val) -> Val {
    if (rc < 0) {
        al_wrap((128 + al_wrap((0 - rc))))
    } else {
        rc
    }
}

/// Print an alien-run error line to stderr and return the requested process exit code.
// !caps: (!io !fs-ro)
pub fn xar_err(msg: Val, code: Val) -> Val {
    xar_write_stderr(concat("alien-run: error: ", msg, "\n"));
    code
}

/// Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
pub fn xar_hex_nibble(v: Val) -> Val {
    if (v < 10) {
        bytes_byte(al_wrap((48 + v)))
    } else {
        bytes_byte(al_wrap((87 + v)))
    }
}

/// Tail-recursively convert a raw byte string into a lowercase hexadecimal string.
pub fn xar_bytes_to_hex_loop(b: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let c = al_at(b, i);
        xar_bytes_to_hex_loop(b, al_wrap((i + 1)), n, cons(xar_hex_nibble((c & 15)), cons(xar_hex_nibble(((c >> 4) & 15)), acc)))
    }
}

/// Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256.
pub fn xar_sha256_hex(s: Val) -> Val {
    let raw = sha256(s);
    xar_bytes_to_hex_loop(raw, 0, raw.len(), None)
}

/// Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f').
pub fn xar_hex_char_p(c: Val) -> Val {
    (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102)))
}

/// Tail-recursively verify that every byte of a string is lowercase hexadecimal.
pub fn xar_hex64_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(xar_hex_char_p(al_at(s, i))) {
        xar_hex64_loop(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest.
pub fn xar_hex64_p(s: Val) -> Val {
    (if stringp(s) { (if (s.len() == 64) { xar_hex64_loop(s, 0, 64) } else { None }) } else { None })
}

/// Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags.
pub fn xar_bad_ctrl_byte_p(cc: Val) -> Val {
    ((cc < 32) || (cc == 127))
}

/// Tail-recursively scan a string for disallowed ASCII control bytes.
pub fn xar_has_bad_ctrl_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(xar_bad_ctrl_byte_p(al_at(s, i))) {
        true
    } else {
        xar_has_bad_ctrl_loop(s, al_wrap((i + 1)), n)
    }
}

/// Return true if a string contains any unsafe control byte.
pub fn xar_has_bad_ctrl_p(s: Val) -> Val {
    if s.is_none() {
        None
    } else {
        xar_has_bad_ctrl_loop(s, 0, s.len())
    }
}

/// Strip at most one trailing LF byte without altering leading or trailing spaces in filenames.
pub fn xar_strip_one_nl(s: Val) -> Val {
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

/// Tail-recursively check that every byte in a string is an ASCII decimal digit ('0'-'9').
pub fn xar_uint_str_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if ((al_at(s, i) >= 48) && (al_at(s, i) <= 57)) {
        xar_uint_str_loop(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Validate that a string is a non-empty unsigned ASCII decimal integer.
pub fn xar_uint_str_p(s: Val) -> Val {
    (if stringp(s) { (if (s.len() > 0) { xar_uint_str_loop(s, 0, s.len()) } else { None }) } else { None })
}

/// Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
pub fn xar_ws_byte_p(cc: Val) -> Val {
    ((cc == 32) || ((cc == 9) || ((cc == 10) || (cc == 13))))
}

/// Advance past leading ASCII whitespace to find the first non-blank index.
pub fn xar_trim_left(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        i
    } else if al_truthy(xar_ws_byte_p(al_at(s, i))) {
        xar_trim_left(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
pub fn xar_trim_right(s: Val, lo: Val, hi: Val) -> Val {
    if (hi <= lo) {
        lo
    } else if al_truthy(xar_ws_byte_p(al_at(s, al_wrap((hi - 1))))) {
        xar_trim_right(s, lo, al_wrap((hi - 1)))
    } else {
        hi
    }
}

/// Strip leading and trailing ASCII whitespace, returning empty string for nil.
pub fn xar_trim(s: Val) -> Val {
    if s.is_none() {
        ""
    } else {
        let n = s.len();
        let lo = xar_trim_left(s, 0, n);
        let hi = xar_trim_right(s, lo, n);
        (&s[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Scan backward to find the last '/' separator in a path, or -1 if none.
pub fn xar_last_slash(s: Val, i: Val) -> Val {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == 47) {
        i
    } else {
        xar_last_slash(s, al_wrap((i - 1)))
    }
}

/// Strip trailing slashes from a POSIX path while preserving root "/".
pub fn xar_strip_trailing_slashes(path: Val, hi: Val) -> Val {
    if ((hi > 1) && (al_at(path, al_wrap((hi - 1))) == 47)) {
        xar_strip_trailing_slashes(path, al_wrap((hi - 1)))
    } else {
        (&path[0..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Return the parent directory portion of a POSIX path.
pub fn xar_dirname(path: Val) -> Val {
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
pub fn xar_basename(path: Val) -> Val {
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
pub fn xar_path_join(dir: Val, name: Val) -> Val {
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
pub fn xar_abs_path_p(p: Val) -> Val {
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
pub fn xar_starts_with_dash_p(s: Val) -> Val {
    ((!s.is_none()) && ((s.len() > 0) && (al_at(s, 0) == 45)))
}

/// Compare needle bytes against haystack starting at pos.
pub fn xar_match_at_loop(hay: Val, pos: Val, needle: Val, j: Val, nlen: Val) -> Val {
    if (j >= nlen) {
        true
    } else if (al_at(hay, al_wrap((pos + j))) == al_at(needle, j)) {
        xar_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    } else {
        None
    }
}

/// Linearly scan haystack positions for the first occurrence of needle.
pub fn xar_str_find_loop(hay: Val, pos: Val, maxpos: Val, needle: Val, nlen: Val) -> Val {
    if (pos > maxpos) {
        -1
    } else if al_truthy(xar_match_at_loop(hay, pos, needle, 0, nlen)) {
        pos
    } else {
        xar_str_find_loop(hay, al_wrap((pos + 1)), maxpos, needle, nlen)
    }
}

/// Return true if needle occurs anywhere inside haystack.
pub fn xar_str_contains_p(hay: Val, needle: Val) -> Val {
    if (hay.is_none() || needle.is_none()) {
        None
    } else {
        let hlen = hay.len();
        let nlen = needle.len();
        if (nlen == 0) {
            true
        } else if (nlen > hlen) {
            None
        } else {
            (xar_str_find_loop(hay, 0, al_wrap((hlen - nlen)), needle, nlen) >= 0)
        }
    }
}

/// Test string list membership by structural equality.
pub fn xar_str_list_contains_p(xs: Val, target: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == target) {
        true
    } else {
        xar_str_list_contains_p(tail(xs), target)
    }
}

/// Format a nanosecond duration as milliseconds rounded to one decimal place.
pub fn xar_format_ms(dt_ns: Val) -> Val {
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

/// Check via sys-stat that a path exists and is a regular file (S_IFREG).
// !caps: !fs-ro
pub fn xar_regular_file_p(path: Val) -> Val {
    let st = sys_stat(path);
    ((!st.is_none()) && ((!(al_truthy(nth(3, st)))) && ((nth(2, st) & 61440) == 32768)))
}

/// Check via sys-stat that a path exists and is a directory.
// !caps: !fs-ro
pub fn xar_dir_p(path: Val) -> Val {
    let st = sys_stat(path);
    ((!st.is_none()) && (!(nth(3, st)).is_none()))
}

/// Check via sys-stat that a non-directory path has at least one execute permission bit.
// !caps: !fs-ro
pub fn xar_executable_p(path: Val) -> Val {
    let st = sys_stat(path);
    ((!st.is_none()) && ((!(al_truthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0))))
}

/// Verify via shell test -x that the current user actually has execute permission on path.
// !caps: !exec
pub fn xar_exec_ok_p(path: Val) -> Val {
    (nth(0, sys_exec(vec!["/bin/sh", "-c", "[ -x \"$1\" ]", "_", path], "")) == 0)
}

/// Walk every prefix component of a path (expanding logical $PWD for relative paths) and return the first symlink found.
// !caps: !exec
pub fn xar_path_symlink_hit(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0)) {
        None
    } else if al_truthy(xar_has_bad_ctrl_p(path)) {
        path
    } else {
        let sh_cmd = concat("PATH=/usr/bin:/bin; p=\"$1\"; ", "while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "[ -n \"$p\" ] || exit 0; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || exit 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "[ -n \"$seg\" ] || continue; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; exit 2; fi; ", "done; exit 0");
        let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", path], "");
        if (nth(0, ex) == 2) {
            nth(1, ex)
        } else {
            None
        }
    }
}

/// Resolve canonical absolute path via readlink -f, stripping only the single trailing newline.
// !caps: !exec
pub fn xar_realpath(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0) || al_truthy(xar_has_bad_ctrl_p(path))) {
        None
    } else {
        let ex = sys_exec(vec!["/bin/sh", "-c", "PATH=/usr/bin:/bin; readlink -f -- \"$1\" 2>/dev/null", "_", path], "");
        let out = xar_strip_one_nl(nth(1, ex));
        if ((nth(0, ex) == 0) && al_truthy(xar_abs_path_p(out))) {
            out
        } else {
            None
        }
    }
}

/// Return the canonical absolute path of the running executable via /proc/$PPID/exe, falling back to argv0.
// !caps: !exec
pub fn xar_real_self_exe(argv0: Val) -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "PATH=/usr/bin:/bin; readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], "");
    let out = xar_strip_one_nl(nth(1, ex));
    if ((nth(0, ex) == 0) && (out.len() > 1) && al_truthy(xar_abs_path_p(out))) {
        out
    } else if al_truthy(xar_abs_path_p(argv0)) {
        argv0
    } else {
        ""
    }
}

/// Return the canonical directory containing the running executable, or "" when unknown.
// !caps: !exec
pub fn xar_real_self_dir(argv0: Val) -> Val {
    let exe = xar_real_self_exe(argv0);
    if al_truthy(xar_abs_path_p(exe)) {
        xar_dirname(exe)
    } else {
        ""
    }
}

/// Resolve a binary name on PATH, accepting only absolute executable hits to prevent CWD hijacking.
// !caps: (!fs-ro !exec)
pub fn xar_which(name: Val) -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) [ -x \"$p\" ] && printf %s \"$p\" ;; esac", "_", name], "");
    let rc = nth(0, ex);
    let out = xar_strip_one_nl(nth(1, ex));
    if ((rc == 0) && al_truthy(xar_abs_path_p(out)) && al_truthy(xar_regular_file_p(out)) && al_truthy(xar_executable_p(out))) {
        out
    } else {
        None
    }
}

/// Join candidate binary names onto an absolute directory path for sibling probing.
pub fn xar_join_abs_all(dir: Val, names: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let p = (if al_truthy(xar_abs_path_p(dir)) { xar_path_join(dir, head(names)) } else { "" });
        xar_join_abs_all(dir, tail(names), cons(p, acc))
    }
}

/// Return the first regular, executable path from a candidate list, canonicalizing relative hits.
// !caps: (!fs-ro !exec)
pub fn xar_probe_exec(paths: Val) -> Val {
    if paths.is_none() {
        None
    } else {
        let p = head(paths);
        if ((!p.is_none()) && (p.len() > 0) && al_truthy(xar_regular_file_p(p)) && al_truthy(xar_executable_p(p)) && al_truthy(xar_exec_ok_p(p))) {
            let rp = xar_realpath(p);
            if (!rp.is_none()) {
                rp
            } else {
                p
            }
        } else {
            xar_probe_exec(tail(paths))
        }
    }
}

/// Search candidate binary names on trusted PATH and return the first hit.
// !caps: (!fs-ro !exec)
pub fn xar_which_first(names: Val) -> Val {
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

/// Resolve an explicit or auto-discovered helper binary (sibling of self, build/ fallback, or trusted PATH).
// !caps: (!fs-ro !exec)
pub fn xar_resolve_tool(explicit: Val, self_dir: Val, names: Val, rel_fallbacks: Val, label: Val, flag: Val) -> Val {
    if (!explicit.is_none()) {
        if ((explicit.len() == 0) || al_truthy(xar_has_bad_ctrl_p(explicit))) {
            cons(None, concat(label, " binary path is invalid"))
        } else {
            let ep = xar_explicit_path(explicit);
            if (!al_truthy(xar_regular_file_p(ep))) {
                cons(None, concat(label, " binary not found: ", explicit))
            } else if (!(al_truthy(xar_executable_p(ep)) && al_truthy(xar_exec_ok_p(ep)))) {
                cons(None, concat(label, " binary is not executable: ", explicit))
            } else {
                cons(true, ep)
            }
        }
    } else {
        let sib = xar_probe_exec(xar_join_abs_all(self_dir, names, None));
        if (!sib.is_none()) {
            cons(true, sib)
        } else {
            let rel = xar_probe_exec(rel_fallbacks);
            if (!rel.is_none()) {
                cons(true, rel)
            } else {
                let wh = xar_which_first(names);
                if (!wh.is_none()) {
                    cons(true, wh)
                } else {
                    cons(None, concat("no native ", head(names), " found (pass ", flag, " <path> or run 'make all')"))
                }
            }
        }
    }
}

/// Detect the Alien repository root from the runner's build/ parent, CLI's build/ parent, or CWD with Alien markers.
// !caps: (!fs-ro !exec)
pub fn xar_detect_repo_root(self_dir: Val, cli_path: Val) -> Val {
    let self_parent = (if (al_truthy(xar_abs_path_p(self_dir)) && (xar_basename(self_dir) == "build")) { xar_dirname(self_dir) } else { None });
    let cli_dir = (if al_truthy(xar_abs_path_p(cli_path)) { xar_dirname(cli_path) } else { "" });
    let cli_parent = (if (al_truthy(xar_abs_path_p(cli_dir)) && (xar_basename(cli_dir) == "build")) { xar_dirname(cli_dir) } else { None });
    if ((!self_parent.is_none()) && al_truthy(xar_dir_p(self_parent))) {
        self_parent
    } else if ((!cli_parent.is_none()) && al_truthy(xar_dir_p(cli_parent))) {
        cli_parent
    } else {
        let cwd = xar_realpath(".");
        if ((!cwd.is_none()) && (al_truthy(xar_regular_file_p(xar_path_join(cwd, "src/xa_compiler_all.aln"))) || al_truthy(xar_regular_file_p(xar_path_join(cwd, "lib/macros.aln"))))) {
            cwd
        } else {
            None
        }
    }
}

/// Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free.
// !caps: (!fs-ro !exec)
pub fn xar_resolve_lib_dir(explicit: Val, repo_root: Val) -> Val {
    if (!explicit.is_none()) {
        if ((explicit.len() == 0) || al_truthy(xar_has_bad_ctrl_p(explicit))) {
            cons(None, concat("--lib-dir is invalid: ", explicit))
        } else {
            let shit = xar_path_symlink_hit(explicit);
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
        if (al_truthy(xar_dir_p(cand)) && xar_path_symlink_hit(cand).is_none()) {
            cons(true, cand)
        } else {
            cons(true, None)
        }
    }
}

/// Create a mode-0700 private temporary directory under $TMPDIR or /tmp.
// !caps: !exec
pub fn xar_mktemp_dir(pfx: Val) -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"", "_", pfx], "");
    let rc = nth(0, ex);
    let out = nth(1, ex);
    if ((rc == 0) && (out.len() > 0)) {
        cons(true, out)
    } else {
        cons(None, "failed to create private temporary directory")
    }
}

/// Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem.
// !caps: !exec
pub fn xar_mktemp_dir_in(parent: Val, pfx: Val) -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"", "_", parent, pfx], "");
    let rc = nth(0, ex);
    let out = nth(1, ex);
    if ((rc == 0) && (out.len() > 0)) {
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

/// Compute stable stat fingerprints (dev:ino:size:mtime:ctime) for compiler and CLI binaries.
// !caps: !exec
pub fn xar_stat_fingerprint(compiler: Val, cli: Val) -> Val {
    let sh_cmd = concat("PATH=/usr/bin:/bin; ", "a=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$1\" 2>/dev/null) || exit 1; ", "b=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$2\" 2>/dev/null) || exit 1; ", "printf '%s\\n%s' \"$a\" \"$b\"");
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", compiler, cli], "");
    let rc = nth(0, ex);
    let out = nth(1, ex);
    if ((rc == 0) && (out.len() > 0)) {
        cons(true, out)
    } else {
        cons(None, "failed to stat compiler/CLI binaries for cache fingerprint")
    }
}

/// Parse Alien source via builtin parse-lisp under xa-try, normalizing errors to (nil . msg).
// !caps: !try
pub fn xar_parse_lisp(src: Val) -> Val {
    let r = xa_try((|| {
    parse_lisp(src)
}));
    if al_eq(al_at(r, 0), sym("ok")) {
        cons(true, al_at(r, 1))
    } else {
        cons(None, xar_lc_first(al_at(r, 1)))
    }
}

/// Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
pub fn xar_ascii_tolower(c: Val) -> Val {
    if ((c >= 65) && (c <= 90)) {
        al_wrap((c + 32))
    } else {
        c
    }
}

/// Test whether the 6 bytes at index i spell 'import' case-insensitively.
pub fn xar_import_at_p(s: Val, i: Val, n: Val) -> Val {
    ((al_wrap((i + 6)) <= n) && ((xar_ascii_tolower(al_at(s, i)) == 105) && ((xar_ascii_tolower(al_at(s, al_wrap((i + 1)))) == 109) && ((xar_ascii_tolower(al_at(s, al_wrap((i + 2)))) == 112) && ((xar_ascii_tolower(al_at(s, al_wrap((i + 3)))) == 111) && ((xar_ascii_tolower(al_at(s, al_wrap((i + 4)))) == 114) && (xar_ascii_tolower(al_at(s, al_wrap((i + 5)))) == 116)))))))
}

/// Conservative prescan for any potential import form or '|'/'\' escape that requires full parsing.
pub fn xar_may_have_import_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(xar_import_at_p(s, i, n)) {
        true
    } else if (al_at(s, i) == 124) {
        true
    } else if (al_at(s, i) == 92) {
        true
    } else {
        xar_may_have_import_loop(s, al_wrap((i + 1)), n)
    }
}

/// Return true if source text could contain an (import ...) form and needs AST import scanning.
pub fn xar_may_have_import_p(s: Val) -> Val {
    if s.is_none() {
        None
    } else {
        xar_may_have_import_loop(s, 0, s.len())
    }
}

/// Check whether a byte is a valid leading character of a module segment (letter or underscore).
pub fn xar_mod_seg_start_p(c: Val) -> Val {
    (((c >= 65) && (c <= 90)) || (((c >= 97) && (c <= 122)) || (c == 95)))
}

/// Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen).
pub fn xar_mod_seg_char_p(c: Val) -> Val {
    al_or(xar_mod_seg_start_p(c), || (((c >= 48) && (c <= 57)) || (c == 45)))
}

/// Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset).
pub fn xar_valid_mod_name_loop(s: Val, i: Val, n: Val, seg_len: Val, seg_cnt: Val) -> Val {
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
pub fn xar_valid_mod_name_p(name: Val) -> Val {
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
pub fn xar_split_mod_segs_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else if (al_at(s, i) == 46) {
        xar_split_mod_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        xar_split_mod_segs_loop(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Split a module name like 'exp.sh' into relative directory and filename segments.
pub fn xar_split_mod_segs(name: Val) -> Val {
    xar_split_mod_segs_loop(name, 0, name.len(), 0, None)
}

/// Convert module path segments into shell arguments, appending '.aln' to the leaf filename.
pub fn xar_mod_probe_args_loop(segs: Val, acc: Val) -> Val {
    if segs.is_none() {
        reverse(acc)
    } else if tail(segs).is_none() {
        reverse(cons(concat(head(segs), ".aln"), acc))
    } else {
        xar_mod_probe_args_loop(tail(segs), cons(head(segs), acc))
    }
}

/// Safely probe a module under entry-dir first and optional lib-dir second in one symlink-safe shell check.
// !caps: !exec
pub fn xar_probe_mod_roots(entry_dir: Val, lib_dir: Val, segs: Val) -> Val {
    if al_truthy(xar_has_bad_ctrl_p(entry_dir)) {
        cons(sym("sec"), concat("Security error: invalid search root: ", entry_dir))
    } else if ((!lib_dir.is_none()) && al_truthy(xar_has_bad_ctrl_p(lib_dir))) {
        cons(sym("sec"), concat("Security error: invalid search root: ", lib_dir))
    } else {
        let sh_cmd = concat("PATH=/usr/bin:/bin; r1=\"$1\"; r2=\"$2\"; shift 2; ", "probe_one() { ", "r=\"$1\"; shift; ", "while [ \"${#r}\" -gt 1 ]; do case \"$r\" in */) r=\"${r%/}\";; *) break;; esac; done; ", "[ -n \"$r\" ] || return 1; ", "p=\"$r\"; case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "[ -n \"$seg\" ] || continue; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; ", "done; ", "cur=\"$r\"; if [ ! -e \"$cur\" ] || [ ! -d \"$cur\" ]; then return 1; fi; ", "while [ \"$#\" -gt 1 ]; do ", "case \"$cur\" in */) cur=\"${cur}$1\";; *) cur=\"${cur}/$1\";; esac; ", "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; ", "if [ ! -e \"$cur\" ] || [ ! -d \"$cur\" ]; then return 1; fi; ", "shift; done; ", "case \"$cur\" in */) cur=\"${cur}$1\";; *) cur=\"${cur}/$1\";; esac; ", "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; ", "if [ ! -e \"$cur\" ]; then return 1; fi; ", "if [ ! -f \"$cur\" ]; then printf '%s' \"$cur\"; return 3; fi; ", "printf '%s' \"$cur\"; return 0; }; ", "probe_one \"$r1\" \"$@\"; rc=$?; ", "if [ \"$rc\" -ne 1 ]; then exit \"$rc\"; fi; ", "if [ -n \"$r2\" ]; then probe_one \"$r2\" \"$@\"; exit $?; fi; ", "exit 1");
        let args = xar_mod_probe_args_loop(segs, None);
        let cmd = append(vec!["/bin/sh", "-c", sh_cmd, "_", entry_dir, (if lib_dir.is_none() { "" } else { lib_dir })], args);
        let ex = sys_exec(cmd, "");
        let rc = nth(0, ex);
        let out = nth(1, ex);
        if (rc == 0) {
            cons(sym("ok"), out)
        } else if (rc == 2) {
            cons(sym("sec"), concat("Security error: refusing symlinked module path: ", out))
        } else if (rc == 3) {
            cons(sym("sec"), concat("Security error: module path is not a regular file: ", out))
        } else {
            cons(sym("missing"), None)
        }
    }
}

/// Locate an imported module file by probing the script's directory first and --lib-dir second.
// !caps: !exec
pub fn xar_find_mod_file(mod_name: Val, entry_dir: Val, lib_dir: Val) -> Val {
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
            cons(sym("err"), concat("Module error: module '", mod_name, "' not found in ", entry_dir, " or ", lib_dir))
        } else {
            cons(sym("err"), concat("Module error: module '", mod_name, "' not found in ", entry_dir))
        }
    }
}

/// Format a non-symbol (import ...) argument for error diagnostics.
pub fn xar_format_bad_mod_arg(arg: Val) -> Val {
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
pub fn xar_check_import_form(form: Val, cur_mod: Val, seen_imps: Val, imps_rev: Val) -> Val {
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
pub fn xar_scan_mod_children(forms: Val, cur_mod: Val, seen_imps: Val, imps_rev: Val) -> Val {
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
pub fn xar_scan_ast_mods_loop(forms: Val, inlines: Val, seen_imps: Val, imps_rev: Val) -> Val {
    if (!pairp(forms)) {
        cons(true, vec![inlines, reverse(imps_rev)])
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("module"))) {
            let mname = (if (pairp(tail(f)) && symbolp(head(tail(f)))) { head(tail(f)).to_string() } else { None });
            let in2 = (if (!mname.is_none()) { map_put(inlines, mname, true) } else { inlines });
            xar_let_ok((cr((if pairp(tail(f)) { xar_scan_mod_children(tail(tail(f)), mname, seen_imps, imps_rev) } else { cons(true, cons(seen_imps, imps_rev)) })))(), xar_scan_ast_mods_loop(tail(forms), in2, head(cr), tail(cr)))
        } else if (pairp(f) && al_eq(head(f), sym("import"))) {
            xar_let_ok((ir(xar_check_import_form(f, None, seen_imps, imps_rev)))(), xar_scan_ast_mods_loop(tail(forms), inlines, head(ir), tail(ir)))
        } else {
            xar_scan_ast_mods_loop(tail(forms), inlines, seen_imps, imps_rev)
        }
    }
}

/// Extract inline module names and ordered external import names from parsed top-level AST forms.
pub fn xar_scan_ast_mods_imports(forms: Val) -> Val {
    xar_scan_ast_mods_loop(forms, HashMap::new(), HashMap::new(), None)
}

/// Filter out inline-defined modules from an import list so only external file dependencies remain.
pub fn xar_filter_ext_imports_loop(imps: Val, inlines: Val, acc: Val) -> Val {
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
pub fn xar_format_cycle_loop(active: Val, target: Val, acc: Val) -> Val {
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
pub fn xar_push_visit_frames(imps: Val, depth: Val, stack: Val) -> Val {
    if imps.is_none() {
        stack
    } else {
        xar_push_visit_frames(tail(imps), depth, cons(vec![sym("visit"), head(imps), depth], stack))
    }
}

/// Parse an Alien source file and extract its inline module names and import list.
// !caps: !try
pub fn xar_scan_file_imports(path: Val, txt: Val) -> Val {
    xar_let_ok_with(e(cons(None, concat("parse error in ", path, ": ", e))), forms(xar_parse_lisp(txt))(), xar_scan_ast_mods_imports(forms))
}

/// Safely read a file under xa-try, converting runtime I/O errors into (nil . msg).
// !caps: (!fs-ro !try)
pub fn xar_try_read_file(path: Val) -> Val {
    let r = xa_try((|| {
    read_file(path)
}));
    if al_eq(al_at(r, 0), sym("ok")) {
        cons(true, al_at(r, 1))
    } else {
        cons(None, concat("cannot read ", path, ": ", (if stringp(al_at(r, 1)) { al_at(r, 1) } else { format_sexp(al_at(r, 1)) })))
    }
}

/// Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
// !caps: (!fs-ro !exec !try)
pub fn xar_resolve_dfs_loop(stack: Val, visiting: Val, active: Val, visited: Val, cnt: Val, ordered_rev: Val, entry_dir: Val, lib_dir: Val) -> Val {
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
                cons(None, concat("Module error: circular import detected: ", xar_format_cycle_loop(active, mname, vec![mname])))
            } else if (depth > 64) {
                cons(None, "Module error: import recursion depth exceeds limit (64)")
            } else if (cnt >= 256) {
                cons(None, "Module error: resolved module count exceeds limit (256)")
            } else {
                xar_let_err_with(e(cons(None, e)), (mpath(xar_find_mod_file(mname, entry_dir, lib_dir)))(), xar_let_ok(mtxt(xar_try_read_file(mpath))(info(xar_scan_file_imports(mpath, mtxt))), {
    let inlines = al_at(info, 0);
    let imps = al_at(info, 1);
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
// !caps: (!fs-ro !exec !try)
pub fn xar_collect_script_deps(script_path: Val, lib_dir: Val) -> Val {
    xar_let_ok(src(xar_try_read_file(script_path))(), (if (!al_truthy(xar_may_have_import_p(src))) { cons(true, vec![src, None]) } else { xar_let_ok((info(xar_scan_file_imports(script_path, src)))(), {
    let inlines = al_at(info, 0);
    let imps = al_at(info, 1);
    let ext_imps = xar_filter_ext_imports_loop(imps, inlines, None);
    if ext_imps.is_none() {
        cons(true, vec![src, None])
    } else {
        let entry_dir = xar_dirname(script_path);
        let init_st = xar_push_visit_frames(reverse(ext_imps), 1, None);
        xar_let_ok((mods(xar_resolve_dfs_loop(init_st, HashMap::new(), None, HashMap::new(), 0, None, entry_dir, lib_dir)))(), cons(true, vec![src, mods]))
    }
}) }))
}

/// Append length-framed module name and source byte entries onto the SHA-256 preimage list.
pub fn xar_key_append_mods(mods: Val, acc: Val) -> Val {
    if mods.is_none() {
        reverse(acc)
    } else {
        let m = head(mods);
        let mname = al_at(m, 0);
        let mtxt = al_at(m, 2);
        let entry = bytes_concat(vec!["mod:", mname.len().to_string(), ":", mname, ":", mtxt.len().to_string(), ":", mtxt, "\n"]);
        xar_key_append_mods(tail(mods), cons(entry, acc))
    }
}

/// Compute the single SHA-256 hex cache key covering version tag, optimization tier, tool fingerprint, script, and transitive modules.
pub fn xar_compute_cache_key(o2: Val, tool_fp: Val, src: Val, mods: Val) -> Val {
    let tier = (if al_truthy(o2) { "O2" } else { "O1" });
    let hdr = vec!["alien-run-v1\n", "tier:", tier.len().to_string(), ":", tier, "\n", "tools:", tool_fp.len().to_string(), ":", tool_fp, "\n", "script:", src.len().to_string(), ":", src, "\n"];
    let parts = append(hdr, xar_key_append_mods(mods, None));
    xar_sha256_hex(bytes_concat(parts))
}

/// Validate or create a mode-0700 user-owned non-symlink cache directory and return its canonical path.
// !caps: !exec
pub fn xar_ensure_cache_dir(dir: Val) -> Val {
    if (dir.is_none() || (dir.len() == 0) || al_truthy(xar_has_bad_ctrl_p(dir))) {
        cons(None, "invalid cache directory path")
    } else {
        let sh_cmd = concat("PATH=/usr/bin:/bin; d=\"$1\"; ", "p=\"$d\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || exit 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "[ -n \"$seg\" ] || continue; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; exit 2; fi; ", "done; ", "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; ", "if [ -e \"$d\" ]; then ", "[ -d \"$d\" ] || exit 3; ", "me=$(id -u) || exit 1; ", "ow=$(stat -c '%u' -- \"$d\" 2>/dev/null) || exit 1; ", "[ \"$ow\" = \"$me\" ] || exit 4; ", "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; ", "else ", "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; ", "fi; ", "me=$(id -u) || exit 1; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "[ \"$(stat -c '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; ", "readlink -f -- \"$d\"");
        let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", dir], "");
        let rc = nth(0, ex);
        let out = xar_strip_one_nl(nth(1, ex));
        if ((rc == 0) && al_truthy(xar_abs_path_p(out))) {
            cons(true, out)
        } else if (rc == 2) {
            cons(None, concat("Security error: refusing symlinked cache directory: ", (if (out.len() > 0) { out } else { dir })))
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
}

/// Read $ALIEN_SCRIPT_CACHE from the process environment, returning "" when unset.
// !caps: !exec
pub fn xar_get_env_cache() -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "printf %s \"${ALIEN_SCRIPT_CACHE:-}\""], "");
    if (nth(0, ex) == 0) {
        nth(1, ex)
    } else {
        ""
    }
}

/// Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid>.
// !caps: !exec
pub fn xar_default_tmp_cache() -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\""], "");
    let out = nth(1, ex);
    if ((nth(0, ex) == 0) && (out.len() > 0)) {
        cons(true, out)
    } else {
        cons(None, "failed to determine default temporary cache directory")
    }
}

/// Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
// !caps: !exec
pub fn xar_resolve_cache_dir(explicit: Val, repo_root: Val) -> Val {
    if (!explicit.is_none()) {
        xar_ensure_cache_dir(explicit)
    } else {
        let env_c = xar_get_env_cache();
        if (env_c.len() > 0) {
            xar_ensure_cache_dir(env_c)
        } else if (!repo_root.is_none()) {
            let repo_c = xar_path_join(xar_path_join(repo_root, ".build_cache"), "scripts");
            let r = xar_ensure_cache_dir(repo_c);
            if al_truthy(head(r)) {
                r
            } else if al_truthy(xar_str_contains_p(tail(r), "Security error")) {
                r
            } else {
                xar_let_ok(tmp_c(xar_default_tmp_cache())(), xar_ensure_cache_dir(tmp_c))
            }
        } else {
            xar_let_ok(tmp_c(xar_default_tmp_cache())(), xar_ensure_cache_dir(tmp_c))
        }
    }
}

/// Verify an existing cached binary and its .sha256 sidecar (ownership, non-symlink, executable, exact SHA-256 match).
// !caps: (!fs-ro !exec !try)
pub fn xar_cache_check(cache_dir: Val, key: Val) -> Val {
    let entry = xar_path_join(cache_dir, concat("script-", key));
    let sidecar = concat(entry, ".sha256");
    let sh_cmd = concat("PATH=/usr/bin:/bin; me=$(id -u) || exit 1; ", "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(stat -c '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; ", "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(stat -c '%u' -- \"$2\" 2>/dev/null)\" = \"$me\" ] || exit 1; ", "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(stat -c '%u' -- \"$3\" 2>/dev/null)\" = \"$me\" ] || exit 1; exit 0");
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", cache_dir, entry, sidecar], "");
    if (!(nth(0, ex) == 0)) {
        None
    } else {
        let sr = xar_try_read_file(sidecar);
        if head(sr).is_none() {
            None
        } else {
            let want = xar_trim(tail(sr));
            if (!al_truthy(xar_hex64_p(want))) {
                None
            } else {
                let br = xar_try_read_file(entry);
                if head(br).is_none() {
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

/// Build the argv list for invoking the alien CLI to compile a script to an ELF binary.
pub fn xar_build_alien_cmd(cli: Val, compiler: Val, lib_dir: Val, o2: Val, script_path: Val, out_bin: Val) -> Val {
    let p0 = vec![cli, "--compiler", compiler];
    let p1 = (if (!lib_dir.is_none()) { append(p0, vec!["--lib-dir", lib_dir]) } else { p0 });
    let p2 = (if al_truthy(o2) { append(p1, vec!["-O2"]) } else { p1 });
    let safe_script = (if (al_truthy(xar_starts_with_dash_p(script_path)) && (xar_last_slash(script_path, al_wrap((script_path.len() - 1))) < 0)) { concat("./", script_path) } else { script_path });
    append(p2, vec!["--file", safe_script, "--bin", out_bin])
}

/// Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
// !caps: !exec
pub fn xar_compile_to_bin(cli: Val, compiler: Val, lib_dir: Val, o2: Val, script_path: Val, out_bin: Val) -> Val {
    let cmd = xar_build_alien_cmd(cli, compiler, lib_dir, o2, script_path, out_bin);
    let ex = sys_exec(cmd, "");
    let rc = nth(0, ex);
    let out = nth(1, ex);
    let err = nth(2, ex);
    if (rc == 0) {
        vec![sym("ok"), None]
    } else {
        vec![sym("err"), xar_norm_rc(rc), out, err]
    }
}

/// Compile script into a private staging directory inside cache-dir and atomically publish sidecar before binary.
// !caps: (!fs !exec !try)
pub fn xar_cache_compile_store(cache_dir: Val, key: Val, cli: Val, compiler: Val, lib_dir: Val, o2: Val, script_path: Val) -> Val {
    xar_let_ok_with(e(vec![sym("sys-err"), e]), (stage_dir(xar_mktemp_dir_in(cache_dir, ".tmp.stage")))(), {
    let staged_bin = xar_path_join(stage_dir, "script");
    let staged_sha = xar_path_join(stage_dir, "script.sha256");
    let entry = xar_path_join(cache_dir, concat("script-", key));
    let sidecar = concat(entry, ".sha256");
    let cres = xar_compile_to_bin(cli, compiler, lib_dir, o2, script_path, staged_bin);
    if (!(al_eq(al_at(cres, 0), sym("ok")))) {
        xar_rm_temp_dir(stage_dir);
        cres
    } else if (!al_truthy(xar_regular_file_p(staged_bin))) {
        xar_rm_temp_dir(stage_dir);
        vec![sym("sys-err"), "compiler succeeded but produced no binary"]
    } else {
        let chm = sys_exec(vec!["chmod", "00755", "--", staged_bin], "");
        if (!(nth(0, chm) == 0)) {
            xar_rm_temp_dir(stage_dir);
            vec![sym("sys-err"), "failed to chmod 755 staged script binary"]
        } else {
            let br = xar_try_read_file(staged_bin);
            if head(br).is_none() {
                xar_rm_temp_dir(stage_dir);
                vec![sym("sys-err"), tail(br)]
            } else {
                let bsha = xar_sha256_hex(tail(br));
                let wr = xa_try((|| {
    bytes_write_file(concat(bsha, "\n"), staged_sha, 384)
}));
                if (!(al_eq(al_at(wr, 0), sym("ok")))) {
                    xar_rm_temp_dir(stage_dir);
                    vec![sym("sys-err"), "failed to write cache sha256 sidecar"]
                } else if (!(al_truthy(sys_rename(staged_sha, sidecar)))) {
                    xar_rm_temp_dir(stage_dir);
                    vec![sym("sys-err"), "failed to publish cache sha256 sidecar"]
                } else if (!(al_truthy(sys_rename(staged_bin, entry)))) {
                    xar_rm_temp_dir(stage_dir);
                    vec![sym("sys-err"), "failed to publish cached script binary"]
                } else {
                    xar_rm_temp_dir(stage_dir);
                    vec![sym("ok"), entry]
                }
            }
        }
    }
})
}

/// Execute a compiled script binary with verbatim forwarded arguments and relay stdout/stderr and exit code.
// !caps: (!io !fs-ro !exec)
pub fn xar_run_compiled(bin_path: Val, script_args: Val) -> Val {
    let ex = sys_exec(cons(bin_path, script_args), "");
    let rc = nth(0, ex);
    let out = nth(1, ex);
    let err = nth(2, ex);
    xar_forward_io(out, err);
    xar_norm_rc(rc)
}

/// Emit compiler diagnostics on failed script compilation and return its normalized exit code.
// !caps: (!io !fs-ro)
pub fn xar_report_compile_fail(cres: Val) -> Val {
    let rc = al_at(cres, 1);
    let out = al_at(cres, 2);
    let err = al_at(cres, 3);
    xar_forward_io(out, err);
    if (rc == 0) {
        1
    } else {
        rc
    }
}

/// Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
// !caps: (!io !fs !exec !try)
pub fn xar_run_no_cache(opts: Val, cli: Val, compiler: Val, lib_dir: Val) -> Val {
    let script_path = opts.get("script");
    let script_args = opts.get("script-args");
    let o2 = opts.get("o2");
    xar_let_ok_with(e(xar_err(e, 1)), tmp_dir(xar_mktemp_dir("alien-run"))(), {
    let tmp_bin = xar_path_join(tmp_dir, "script");
    let cres = xar_compile_to_bin(cli, compiler, lib_dir, o2, script_path, tmp_bin);
    if (!(al_eq(al_at(cres, 0), sym("ok")))) {
        xar_rm_temp_dir(tmp_dir);
        xar_report_compile_fail(cres)
    } else {
        let rc = xar_run_compiled(tmp_bin, script_args);
        xar_rm_temp_dir(tmp_dir);
        rc
    }
})
}

/// Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
// !caps: (!io !fs !exec !try)
pub fn xar_run_cached(opts: Val, cli: Val, compiler: Val, lib_dir: Val, repo_root: Val) -> Val {
    let script_path = opts.get("script");
    let script_args = opts.get("script-args");
    let o2 = opts.get("o2");
    let build_only = opts.get("build-only");
    xar_let_ok_with(e(xar_err(e, 1)), (cache_dir(xar_resolve_cache_dir(opts.get("cache-dir"), repo_root)))(deps(xar_collect_script_deps(script_path, lib_dir)), tool_fp(xar_stat_fingerprint(compiler, cli))), {
    let src = al_at(deps, 0);
    let mods = al_at(deps, 1);
    let key = xar_compute_cache_key(o2, tool_fp, src, mods);
    let hit = xar_cache_check(cache_dir, key);
    if (!hit.is_none()) {
        let bin_path = tail(hit);
        if al_truthy(build_only) {
            print(bin_path);
            0
        } else {
            xar_run_compiled(bin_path, script_args)
        }
    } else {
        let sres = xar_cache_compile_store(cache_dir, key, cli, compiler, lib_dir, o2, script_path);
        if al_eq(al_at(sres, 0), sym("ok")) {
            let bin_path = al_at(sres, 1);
            if al_truthy(build_only) {
                print(bin_path);
                0
            } else {
                xar_run_compiled(bin_path, script_args)
            }
        } else if al_eq(al_at(sres, 0), sym("err")) {
            xar_report_compile_fail(sres)
        } else {
            xar_err(al_at(sres, 1), 1)
        }
    }
})
}

/// Print alien-run usage and option reference to stdout.
// !caps: !io
pub fn xar_print_help() -> Val {
    print("Usage: alien-run [options] [--] <script.aln> [script-args...]");
    print("Options:");
    print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib if present)");
    print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or build/alien-compiler)");
    print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or build/alien)");
    print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)");
    print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)");
    print("  --no-cache            Bypass binary cache and compile into a private temp dir (cleaned up after run)");
    print("  -O2, --o2             Compile script with -O2 optimization");
    print("  --self-test           Run built-in self-test suite");
    print("  -h, --help            Print usage and exit 0");
    0
}

/// Initialize the default CLI option map.
pub fn xar_default_opts() -> Val {
    map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(HashMap::new(), "lib-dir", None), "compiler", None), "cli", None), "cache-dir", None), "build-only", None), "no-cache", None), "o2", None), "self-test", None), "help", None), "gc-size", None), "script", None)
}

/// Consume a required string value for flag and continue parsing alien-run options.
pub fn xar_take_opt(flag: Val, rest: Val, opts: Val, key: Val) -> Val {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag))
    } else {
        xar_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))
    }
}

/// Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
pub fn xar_parse_args_loop(args: Val, opts: Val) -> Val {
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
        } else if ((a == "-O2") || (a == "--o2") || (a == "--O2")) {
            xar_parse_args_loop(rest, map_put(opts, "o2", true))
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

/// Record one self-test check result, printing [PASS] or [FAIL] and incrementing pass/fail counters.
// !caps: !io
pub fn xar_st_record(ok: Val, name: Val, detail: Val, st: Val) -> Val {
    let passed = al_at(st, 0);
    let failed = al_at(st, 1);
    if al_truthy(ok) {
        print(concat("[PASS] ", name, (if (detail.len() > 0) { concat(" (", detail, ")") } else { "" })));
        vec![al_wrap((passed + 1)), failed]
    } else {
        print(concat("[FAIL] ", name, (if (detail.len() > 0) { concat(": ", detail) } else { "" })));
        vec![passed, al_wrap((failed + 1))]
    }
}

/// Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched.
// !caps: !exec
pub fn xar_st_inode_stamp(path: Val) -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", path], "");
    let out = xar_trim(nth(1, ex));
    if (nth(0, ex) == 0) {
        out
    } else {
        ""
    }
}

/// Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
// !caps: !fs-ro
pub fn xar_st_dir_entry_count(dir: Val) -> Val {
    let xs = sys_readdir(dir);
    xar_st_count_real_entries(xs, 0)
}

/// Tail-recursively count directory entries excluding "." and "..".
pub fn xar_st_count_real_entries(xs: Val, acc: Val) -> Val {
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

/// Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
pub fn xar_st_base_cmd(self_exe: Val, cli: Val, compiler: Val, gc_size: Val) -> Val {
    if (!gc_size.is_none()) {
        vec![self_exe, "--gc-size", gc_size, "--cli", cli, "--compiler", compiler]
    } else {
        vec![self_exe, "--cli", cli, "--compiler", compiler]
    }
}

/// Run a child alien-run invocation and return #(rc out err elapsed-ns).
// !caps: (!io !exec)
pub fn xar_st_exec(cmd: Val) -> Val {
    let t0 = sys_time_ns();
    let ex = sys_exec(cmd, "");
    let t1 = sys_time_ns();
    vec![xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]
}

/// Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
// !caps: (!io !exec)
pub fn xar_st_exec_tmpdir(tmpdir: Val, cmd: Val) -> Val {
    let sh_cmd = append(vec!["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir], cmd);
    let t0 = sys_time_ns();
    let ex = sys_exec(sh_cmd, "");
    let t1 = sys_time_ns();
    vec![xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]
}

/// Execute the 9-check built-in self-test suite in an isolated temporary workspace.
// !caps: (!io !fs !exec !try)
pub fn xar_run_self_test(opts: Val, self_exe: Val, self_dir: Val) -> Val {
    xar_let_ok_with(e(xar_err(e, 1)), (cli(xar_resolve_tool(opts.get("cli"), self_dir, vec!["alien"], vec!["build/alien"], "alien CLI", "--cli")))(compiler(xar_resolve_tool(opts.get("compiler"), self_dir, vec!["alien-compiler", "xa_stage2"], vec!["build/alien-compiler"], "compiler", "--compiler")), work(xar_mktemp_dir("alien-run-selftest"))), {
    let gc_size = opts.get("gc-size");
    let base = xar_st_base_cmd(self_exe, cli, compiler, gc_size);
    let lib_dir = xar_path_join(work, "lib");
    let sub_dir = xar_path_join(lib_dir, "sub");
    let cache_dir = xar_path_join(work, "cache");
    let tmp_root = xar_path_join(work, "tmproot");
    let real_sym_tgt = xar_path_join(work, "real_cache");
    let sym_cache = xar_path_join(work, "sym_cache");
    let mod_leaf = xar_path_join(sub_dir, "leaf.aln");
    let mod_wrap = xar_path_join(lib_dir, "wrap.aln");
    let app_script = xar_path_join(work, "app.aln");
    let args_script = xar_path_join(work, "args.aln");
    let exit_script = xar_path_join(work, "exit_code.aln");
    sys_mkdir(lib_dir);
    sys_mkdir(sub_dir);
    sys_mkdir(tmp_root);
    sys_mkdir(real_sym_tgt);
    sys_exec(vec!["ln", "-s", real_sym_tgt, sym_cache], "");
    write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n");
    write_file(mod_wrap, "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n");
    write_file(app_script, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n");
    write_file(args_script, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n");
    write_file(exit_script, "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n");
    let cmd_app = append(base, vec!["--lib-dir", lib_dir, "--cache-dir", cache_dir, app_script]);
    let r1 = xar_st_exec(cmd_app);
    let b1 = xar_st_exec(append(base, vec!["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script]));
    let bin1 = xar_trim(al_at(b1, 1));
    let stamp1 = xar_st_inode_stamp(bin1);
    let ok1 = (if (al_at(r1, 0) == 0) { (if (al_at(r1, 1) == "val=15\n") { (if (al_at(b1, 0) == 0) { (if al_truthy(xar_regular_file_p(bin1)) { xar_regular_file_p(concat(bin1, ".sha256")) } else { None }) } else { None }) } else { None }) } else { None });
    let st1 = xar_st_record(ok1, "1. cold compile + transitive --lib-dir import", concat("cold=", xar_format_ms(al_at(r1, 3)), "ms"), vec![0, 0]);
    let r2 = xar_st_exec(cmd_app);
    let stamp2 = xar_st_inode_stamp(bin1);
    let ok2 = ((al_at(r2, 0) == 0) && ((al_at(r2, 1) == "val=15\n") && ((stamp1.len() > 0) && ((stamp1 == stamp2) && (al_at(r2, 3) < al_at(r1, 3))))));
    let st2 = xar_st_record(ok2, "2. warm cache hit (reused + faster)", concat("warm=", xar_format_ms(al_at(r2, 3)), "ms vs cold=", xar_format_ms(al_at(r1, 3)), "ms"), st1);
    write_file(app_script, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n");
    let r3 = xar_st_exec(cmd_app);
    let b3 = xar_st_exec(append(base, vec!["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script]));
    let bin3 = xar_trim(al_at(b3, 1));
    let ok3 = ((al_at(r3, 0) == 0) && ((al_at(r3, 1) == "val2=15\n") && (!(bin3 == bin1))));
    let st3 = xar_st_record(ok3, "3. cache invalidation on script change", (if al_truthy(ok3) { "new cache key" } else { concat("out=", al_at(r3, 1)) }), st2);
    write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n");
    let r4 = xar_st_exec(cmd_app);
    let b4 = xar_st_exec(append(base, vec!["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script]));
    let bin4 = xar_trim(al_at(b4, 1));
    let ok4 = ((al_at(r4, 0) == 0) && ((al_at(r4, 1) == "val2=42\n") && (!(bin4 == bin3))));
    let st4 = xar_st_record(ok4, "4. cache invalidation on transitive module change", (if al_truthy(ok4) { "new cache key" } else { concat("out=", al_at(r4, 1)) }), st3);
    let r5a = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, args_script, "--help", "--unknown", "-h", "--", "-j", "4"]));
    let r5b = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--", args_script, "--help"]));
    let ok5 = ((al_at(r5a, 0) == 0) && ((al_at(r5a, 1) == "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") && ((al_at(r5b, 0) == 0) && (al_at(r5b, 1) == "(\"--help\")\n"))));
    let st5 = xar_st_record(ok5, "5. verbatim argument forwarding (--help/--unknown/--)", (if al_truthy(ok5) { "forwarded exact" } else { concat("out=", al_at(r5a, 1)) }), st4);
    let e0 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, exit_script, "0"]));
    let e1 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, exit_script, "1"]));
    let e2 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, exit_script, "2"]));
    let e42 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, exit_script, "42"]));
    let ok6 = ((al_at(e0, 0) == 0) && ((al_at(e1, 0) == 1) && ((al_at(e2, 0) == 2) && (al_at(e42, 0) == 42))));
    let st6 = xar_st_record(ok6, "6. exact exit code propagation (0, 1, 2, 42)", concat((al_at(e0, 0)).to_string(), ",", (al_at(e1, 0)).to_string(), ",", (al_at(e2, 0)).to_string(), ",", (al_at(e42, 0)).to_string()), st5);
    let b7 = xar_st_exec(append(base, vec!["--cache-dir", cache_dir, "--build-only", args_script]));
    let bin7 = xar_strip_one_nl(al_at(b7, 1));
    let d7 = (if ((al_at(b7, 0) == 0) && al_truthy(xar_abs_path_p(bin7)) && al_truthy(xar_executable_p(bin7))) { xar_st_exec(vec![bin7, "direct", "--ok"]) } else { vec![1, "", ""] });
    let bad7 = xar_st_exec(append(base, vec!["--build-only", "--no-cache", args_script]));
    let ok7 = ((al_at(b7, 0) == 0) && ((al_at(d7, 0) == 0) && ((al_at(d7, 1) == "(\"direct\" \"--ok\")\n") && (al_at(bad7, 0) == 2))));
    let st7 = xar_st_record(ok7, "7. --build-only direct exec + --no-cache conflict (rc=2)", (if al_truthy(ok7) { "verified" } else { concat("rc=", (al_at(b7, 0)).to_string(), "/", (al_at(d7, 0)).to_string(), "/", (al_at(bad7, 0)).to_string()) }), st6);
    let r8a = xar_st_exec_tmpdir(tmp_root, append(base, vec!["--no-cache", args_script, "nocache"]));
    let left8a = xar_st_dir_entry_count(tmp_root);
    let r8b = xar_st_exec_tmpdir(tmp_root, append(base, vec!["--no-cache", exit_script, "42"]));
    let left8b = xar_st_dir_entry_count(tmp_root);
    let ok8 = ((al_at(r8a, 0) == 0) && ((al_at(r8a, 1) == "(\"nocache\")\n") && ((left8a == 0) && ((al_at(r8b, 0) == 42) && (left8b == 0)))));
    let st8 = xar_st_record(ok8, "8. --no-cache temp directory cleanup", concat("leftover=", left8a.to_string(), ",", left8b.to_string()), st7);
    let r9a = xar_st_exec(append(base, vec!["--cache-dir", sym_cache, args_script]));
    let r9b = xar_st_exec(append(base, vec!["--cache-dir", concat(sym_cache, " "), args_script]));
    let r9c = xar_st_exec(append(vec!["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", sym_cache], base, vec!["--cache-dir", "relcache", args_script]));
    let sgid_parent = xar_path_join(work, "sgid_parent");
    let _sg1 = sys_mkdir(sgid_parent);
    let _sg2 = sys_exec(vec!["chmod", "2755", "--", sgid_parent], "");
    let r9d = xar_st_exec(append(base, vec!["--cache-dir", xar_path_join(sgid_parent, "subcache"), args_script, "sgid-ok"]));
    let tgt_cnt = xar_st_dir_entry_count(real_sym_tgt);
    let ok9 = (if (!(al_at(r9a, 0) == 0)) { (if al_truthy(xar_str_contains_p(al_at(r9a, 2), "symlink")) { (if (al_at(r9b, 0) == 0) { (if (tgt_cnt == 0) { (if (!(al_at(r9c, 0) == 0)) { (if al_truthy(xar_str_contains_p(al_at(r9c, 2), "symlink")) { ((al_at(r9d, 0) == 0) && (al_at(r9d, 1) == "(\"sgid-ok\")\n")) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let st9 = xar_st_record(ok9, "9. cache security guards (symlink/trailing-space/symlink-cwd/setgid)", concat("rc=", (al_at(r9a, 0)).to_string(), "/", (al_at(r9c, 0)).to_string(), ", target-entries=", tgt_cnt.to_string()), st8);
    xar_rm_temp_dir(work);
    print(concat("alien-run self-test: ", (al_at(st9, 0)).to_string(), " passed, ", (al_at(st9, 1)).to_string(), " failed"));
    if (al_at(st9, 1) == 0) {
        0
    } else {
        1
    }
})
}

/// Exported standalone alien-run entrypoint: parse options, resolve toolchain, and dispatch run or self-test.
// !caps: (!io !fs !exec !try)
pub fn xa_cli_main() -> Val {
    let argv = sys_argv();
    let argv0 = (if argv.is_none() { "" } else { head(argv) });
    let args = (if argv.is_none() { None } else { tail(argv) });
    if args.is_none() {
        xar_err("no script given (use --help for usage)", 2)
    } else {
        xar_let_ok_with(e(xar_err(e, 2)), (opts(xar_parse_args_loop(args, xar_default_opts())))(), (if al_truthy(opts.get("help")) { xar_print_help() } else { (if al_truthy(opts.get("self-test")) { {
    let self_exe = xar_real_self_exe(argv0);
    let self_dir = (if al_truthy(xar_abs_path_p(self_exe)) { xar_dirname(self_exe) } else { "" });
    xar_run_self_test(opts, self_exe, self_dir)
} } else { (if (al_truthy(opts.get("build-only")) && al_truthy(opts.get("no-cache"))) { xar_err("--build-only cannot be combined with --no-cache", 2) } else { (if opts.get("script").is_none() { xar_err("missing <script.aln> (use --help for usage)", 2) } else { {
    let script_path = opts.get("script");
    if ((script_path.len() == 0) || al_truthy(xar_has_bad_ctrl_p(script_path))) {
        xar_err("invalid script path", 1)
    } else if (!al_truthy(xar_regular_file_p(script_path))) {
        xar_err(concat("script file not found or not a regular file: ", script_path), 1)
    } else {
        let self_dir = xar_real_self_dir(argv0);
        xar_let_ok_with(e(xar_err(e, 1)), (cli(xar_resolve_tool(opts.get("cli"), self_dir, vec!["alien"], vec!["build/alien"], "alien CLI", "--cli")))(compiler(xar_resolve_tool(opts.get("compiler"), self_dir, vec!["alien-compiler", "xa_stage2"], vec!["build/alien-compiler"], "compiler", "--compiler"))), {
    let repo_root = xar_detect_repo_root(self_dir, cli);
    xar_let_ok_with(e(xar_err(e, 1)), (lib_dir(xar_resolve_lib_dir(opts.get("lib-dir"), repo_root)))(), (if al_truthy(opts.get("no-cache")) { xar_run_no_cache(opts, cli, compiler, lib_dir) } else { xar_run_cached(opts, cli, compiler, lib_dir, repo_root) }))
})
    }
} }) }) }) }))
    }
}

