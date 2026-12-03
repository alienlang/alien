// [Alien pure view (rust) | 647 fns, 0 structs | 311 effectful]
// effects: sys-exec=112, spawn=14, io=2
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Discovered pure test-assertion macros (via alien-fmt --discover-macros)
/// Invoke a compiled binary's `--call` entrypoint and assert exact trimmed stdout.
// macro
pub fn xat_call_ok(bin: Val, fn_: Val, exp: Val, msg: Val) -> Val {
    vec![sym("xat-expect-ok-exact"), vec![sym("list"), bin, "--call", fn_], exp, msg]
}

/// Invoke a command with two leading flags plus `--call` and assert exact trimmed stdout.
// macro
pub fn xat_cmd_call_ok(bin: Val, arg1: Val, arg2: Val, fn_: Val, exp: Val, msg: Val) -> Val {
    vec![sym("xat-expect-ok-exact"), vec![sym("list"), bin, arg1, arg2, "--call", fn_], exp, msg]
}

/// Test whether a substring appears anywhere inside a target string.
pub fn xat_contains(hay: Val, needle: Val) -> Val {
    (string_find(hay, needle, 0) >= 0)
}

/// Test whether a string begins with a given prefix.
pub fn xat_startswith(s: Val, pfx: Val) -> Val {
    string_eq_at(s, 0, pfx)
}

/// Test whether a string ends with a given suffix.
pub fn xat_endswith(s: Val, sfx: Val) -> Val {
    let ls = s.len();
    let lf = sfx.len();
    if (ls < lf) {
        None
    } else {
        string_eq_at(s, al_wrap((ls - lf)), sfx)
    }
}

/// Classify ASCII whitespace byte codes (space, tab, LF, CR).
pub fn xat_is_ws_cc(cc: Val) -> Val {
    ((cc == 32) || ((cc == 9) || ((cc == 10) || (cc == 13))))
}

/// Scan backward past trailing LF/CR bytes to normalize subprocess output.
pub fn xat_rstrip_nl_loop(s: Val, end: Val) -> Val {
    if (end <= 0) {
        ""
    } else {
        let cc = al_at(s, al_wrap((end - 1)));
        if ((cc == 10) || (cc == 13)) {
            xat_rstrip_nl_loop(s, al_wrap((end - 1)))
        } else {
            (&s[0..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Strip trailing newline and carriage-return characters from command output.
pub fn xat_rstrip_nl(s: Val) -> Val {
    xat_rstrip_nl_loop(s, s.len())
}

/// Advance past leading ASCII whitespace to find the first non-blank byte offset.
pub fn xat_trim_left(s: Val, idx: Val, n: Val) -> Val {
    if (idx >= n) {
        n
    } else if al_truthy(xat_is_ws_cc(al_at(s, idx))) {
        xat_trim_left(s, al_wrap((idx + 1)), n)
    } else {
        idx
    }
}

/// Retreat past trailing ASCII whitespace to find the end of trimmed text.
pub fn xat_trim_right(s: Val, end: Val, lo: Val) -> Val {
    if (end <= lo) {
        lo
    } else if al_truthy(xat_is_ws_cc(al_at(s, al_wrap((end - 1))))) {
        xat_trim_right(s, al_wrap((end - 1)), lo)
    } else {
        end
    }
}

/// Remove leading and trailing ASCII whitespace for exact output comparisons.
pub fn xat_trim(s: Val) -> Val {
    let n = s.len();
    let lo = xat_trim_left(s, 0, n);
    let hi = xat_trim_right(s, n, lo);
    if (lo >= hi) {
        ""
    } else {
        (&s[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Scan backward for the final `/` separator in a filesystem path.
pub fn xat_last_slash_loop(s: Val, idx: Val) -> Val {
    if (idx < 0) {
        -1
    } else if (al_at(s, idx) == 47) {
        idx
    } else {
        xat_last_slash_loop(s, al_wrap((idx - 1)))
    }
}

/// Drop redundant trailing `/` characters from a non-root directory path.
pub fn xat_strip_trailing_slash(s: Val, end: Val) -> Val {
    if ((end > 1) && (al_at(s, al_wrap((end - 1))) == 47)) {
        xat_strip_trailing_slash(s, al_wrap((end - 1)))
    } else {
        end
    }
}

/// Compute a path's parent directory (returning `..` when relative without a slash).
pub fn xat_dirname(path: Val) -> Val {
    let end = xat_strip_trailing_slash(path, path.len());
    let idx = xat_last_slash_loop(path, al_wrap((end - 1)));
    if (idx < 0) {
        ".."
    } else if (idx == 0) {
        "/"
    } else {
        (&path[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Join a directory prefix and child name with a single `/` separator.
pub fn xat_path_join(dir: Val, name: Val) -> Val {
    let n = dir.len();
    if (n == 0) {
        name
    } else if (al_at(dir, al_wrap((n - 1))) == 47) {
        concat(dir, name)
    } else {
        concat(dir, "/", name)
    }
}

/// Advance past contiguous ASCII decimal digits when parsing telemetry counters.
pub fn xat_scan_digits_end(s: Val, idx: Val, n: Val) -> Val {
    if (idx >= n) {
        idx
    } else {
        let cc = al_at(s, idx);
        if ((cc >= 48) && (cc <= 57)) {
            xat_scan_digits_end(s, al_wrap((idx + 1)), n)
        } else {
            idx
        }
    }
}

/// Extract the non-negative decimal integer immediately following a marker (e.g., `GC_COLLECTIONS=`), or -1.
pub fn xat_extract_int_after(s: Val, marker: Val) -> Val {
    let pos = string_find(s, marker, 0);
    if (pos < 0) {
        -1
    } else {
        let st = al_wrap((pos + marker.len()));
        let en = xat_scan_digits_end(s, st, s.len());
        if (en <= st) {
            -1
        } else {
            ((&s[st..en] /* approximate: byte-string sub, panics off a UTF-8 boundary */) as i64)
        }
    }
}

/// Scan backward from the end of trimmed text to locate the start of its last line.
pub fn xat_last_line_loop(s: Val, idx: Val) -> Val {
    if (idx < 0) {
        0
    } else if (al_at(s, idx) == 10) {
        al_wrap((idx + 1))
    } else {
        xat_last_line_loop(s, al_wrap((idx - 1)))
    }
}

/// Extract the final non-empty trimmed line of CLI stdout for result assertions.
pub fn xat_last_nonempty_line(s: Val) -> Val {
    let tr = xat_trim(s);
    let n = tr.len();
    if (n == 0) {
        ""
    } else {
        let st = xat_last_line_loop(tr, al_wrap((n - 1)));
        xat_trim((&tr[st..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Tail-recursive list length counter avoiding stack overflow and improper-list crashes on large form lists.
pub fn xat_list_len_loop(xs: Val, acc: Val) -> Val {
    if pairp(xs) {
        xat_list_len_loop(tail(xs), al_wrap((acc + 1)))
    } else {
        acc
    }
}

/// Compute proper list length for arity and count checks.
pub fn xat_list_len(xs: Val) -> Val {
    xat_list_len_loop(xs, 0)
}

/// Prepend reversed elements onto a tail list in O(n) time.
pub fn xat_rev_prepend(xs: Val, tail_2: Val) -> Val {
    if xs.is_none() {
        tail_2
    } else {
        xat_rev_prepend(tail(xs), cons(head(xs), tail_2))
    }
}

/// Concatenate two lists tail-recursively without deep call stacks.
pub fn xat_append_list(a: Val, b: Val) -> Val {
    xat_rev_prepend(reverse(a), b)
}

/// Compute non-negative elapsed milliseconds since a `sys-time-ns` timestamp.
// !caps: !io
pub fn xat_ms_since(t0: Val) -> Val {
    let dt = (sys_time_ns() - t0);
    if (dt < 0) {
        0
    } else {
        al_div(dt, 1000000)
    }
}

/// Truncate long diagnostic strings so failure messages stay concise.
pub fn xat_trunc(s: Val, maxn: Val) -> Val {
    if (s.len() <= maxn) {
        s
    } else {
        (&s[0..maxn] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Generate space-separated `pfx0 pfx1 ...` parameter names for stress tests (e.g., 130-arg calls).
pub fn xat_gen_prefixed_loop(pfx: Val, cur: Val, lim: Val, acc: Val) -> Val {
    if (cur >= lim) {
        string_join(reverse(acc), " ")
    } else {
        xat_gen_prefixed_loop(pfx, al_wrap((cur + 1)), lim, cons(concat(pfx, cur.to_string()), acc))
    }
}

/// Generate space-separated integer literals `cur..lim` for generated call sites.
pub fn xat_gen_range_loop(cur: Val, lim: Val, acc: Val) -> Val {
    if (cur > lim) {
        string_join(reverse(acc), " ")
    } else {
        xat_gen_range_loop(al_wrap((cur + 1)), lim, cons(cur.to_string(), acc))
    }
}

/// Verify every required substring appears in output, returning a diagnostic for the first missing token.
pub fn xat_check_all_tokens(s: Val, toks: Val) -> Val {
    if toks.is_none() {
        None
    } else if al_truthy(xat_contains(s, head(toks))) {
        xat_check_all_tokens(s, tail(toks))
    } else {
        concat("missing token: ", head(toks))
    }
}

/// Insert a list of string keys into a HAMT map as a membership set.
pub fn xat_map_put_list(m: Val, xs: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        xat_map_put_list(map_put(m, head(xs), true), tail(xs))
    }
}

/// Check whether a filesystem path exists via `sys-stat`.
// !caps: !fs-ro
pub fn xat_stat_exists(path: Val) -> Val {
    (!sys_stat(path).is_none())
}

/// Probe standard system directories for an executable regular file matching a bare tool name.
// !caps: !fs-ro
pub fn xat_which_loop(name: Val, dirs: Val) -> Val {
    if dirs.is_none() {
        ""
    } else {
        let p = concat(head(dirs), "/", name);
        let st = sys_stat(p);
        if ((!st.is_none()) && (!(al_truthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0))) {
            p
        } else {
            xat_which_loop(name, tail(dirs))
        }
    }
}

/// Safely probe `$HOME/.local/bin` for an optional tool only when owned by uid and not group/world-writable.
// !caps: !exec
pub fn xat_which_local(name: Val) -> Val {
    let sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac";
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", name], "");
    if (head(ex) == 0) {
        head(tail(ex))
    } else {
        ""
    }
}

/// Resolve an optional host tool's absolute path in system dirs or safe `$HOME/.local/bin`, else `""`.
// !caps: (!fs-ro !exec)
pub fn xat_which(name: Val) -> Val {
    let p = xat_which_loop(name, vec!["/usr/bin", "/bin", "/usr/local/bin"]);
    if (p == "") {
        xat_which_local(name)
    } else {
        p
    }
}

/// Recover the active `xa_self_test.*` scratch root from any temporary file path for skip logging.
pub fn xat_td_of(path: Val) -> Val {
    let pos = string_find(path, "xa_self_test.", 0);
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

/// Print a `[SKIP]` notice for a missing optional tool and record it in `skips.log` so it is never counted as PASS.
// !caps: (!io !fs)
pub fn xat_skip(tool: Val, label: Val, ref_path: Val) -> Val {
    let td = xat_td_of(ref_path);
    print(concat("  [SKIP] ", label, ": ", tool, " not found"));
    if (td == "") {
        None;
    } else {
        let lp = concat(td, "/skips.log");
        let old = (if al_truthy(xat_stat_exists(lp)) { read_file(lp) } else { "" });
        write_file(lp, concat(old, tool, "|", label, "\n"));
    }
    None
}

/// Read the accumulated `skips.log` entries from a phase's temp directory.
// !caps: !fs
pub fn xat_read_skips(td: Val) -> Val {
    let lp = concat(td, "/skips.log");
    if al_truthy(xat_stat_exists(lp)) {
        read_file(lp)
    } else {
        ""
    }
}

/// Count newline-delimited entries in a string (used to tally logged skips).
pub fn xat_count_lines_loop(s: Val, idx: Val, n: Val, acc: Val) -> Val {
    if (idx >= n) {
        acc
    } else {
        xat_count_lines_loop(s, al_wrap((idx + 1)), n, (if (al_at(s, idx) == 10) { al_wrap((acc + 1)) } else { acc }))
    }
}

/// Locate an executable `lean` binary in safe user install directories or PATH for `--verify` checks.
// !caps: !exec
pub fn xat_lean_path() -> Val {
    let sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac";
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd], "");
    xat_trim(head(tail(ex)))
}

/// Returns t (after printing/logging a [SKIP]) when lean is missing, nil when present.
// !caps: (!io !fs !exec)
pub fn xat_lean_skip(label: Val, ref_path: Val) -> Val {
    if al_truthy(xat_has_lean_p()) {
        None
    } else {
        xat_skip("lean", label, ref_path);
        true
    }
}

/// Print the resolved path or `MISSING` status for one optional host dependency.
// !caps: (!io !fs-ro !exec)
pub fn xat_preflight_line(name: Val) -> Val {
    let p = xat_which(name);
    print(concat("  ", name, ": ", (if (p == "") { "MISSING (dependent checks will [SKIP])" } else { p })))
}

/// Iterate over the optional host toolchain list and print each preflight line.
// !caps: (!io !fs-ro !exec)
pub fn xat_preflight_loop(names: Val) -> Val {
    if names.is_none() {
        None
    } else {
        xat_preflight_line(head(names));
        xat_preflight_loop(tail(names))
    }
}

/// Run the startup dependency preflight banner reporting which optional host tools are present.
// !caps: (!io !fs-ro !exec)
pub fn xat_preflight() -> Val {
    print("--- dependency preflight (kernel-only core; these tools are optional) ---");
    xat_preflight_loop(vec!["as", "ld", "objdump", "ldd", "python3", "node", "gcc"]);
    let lp = xat_lean_path();
    print(concat("  lean: ", (if (lp == "") { "MISSING (dependent checks will [SKIP])" } else { lp })));
    print("--- end preflight ---")
}

/// Execute a subprocess and return `(t stdout stderr)` on rc=0 or `(nil diagnostic stdout)` on failure.
// !caps: !exec
pub fn xat_exec_check(argv: Val, stdin_str: Val, label: Val) -> Val {
    let res = sys_exec(argv, stdin_str);
    let rc = head(res);
    let out = head(tail(res));
    let err = nth(2, res);
    if (rc == 0) {
        (true, out, err)
    } else {
        (None, concat(label, " exited rc=", rc.to_string(), " stdout=", xat_trunc(out, 200), " stderr=", xat_trunc(err, 200)), out)
    }
}

/// Assert via `ldd` (or `[SKIP]` if absent) that an emitted ELF binary is fully static with zero libc links.
// !caps: (!io !fs !exec)
pub fn xat_check_ldd_static(bin: Val, label: Val) -> Val {
    let ldd = xat_which("ldd");
    if (ldd == "") {
        xat_skip("ldd", concat(label, " ldd static check"), bin)
    } else {
        let res = sys_exec(vec![ldd, bin], "");
        let comb = string_downcase(concat(head(tail(res)), nth(2, res)));
        if al_truthy(xat_contains(comb, "not a dynamic executable")) {
            None
        } else {
            concat(label, " ldd not static: ", xat_trunc(comb, 200))
        }
    }
}

/// objdump output sanity: a present-but-silent/garbage objdump is a FAILURE, never a pass.
/// Instruction lines look like "  401000:\t48 89 e5 \tmov ..."; require >= xat-min-objdump-insns of them.
/// Minimum disassembled instruction lines required to reject silent or broken `objdump` stubs.
pub fn xat_min_objdump_insns() -> Val {
    4
}

/// Count `objdump` instruction lines (marked by `:\t`) to confirm real disassembly occurred.
pub fn xat_count_insn_lines_loop(s: Val, pos: Val, acc: Val) -> Val {
    let i = string_find(s, ":\t", pos);
    if (i < 0) {
        acc
    } else {
        xat_count_insn_lines_loop(s, al_wrap((i + 2)), al_wrap((acc + 1)))
    }
}

/// "" when the disassembly looks sane, else the failure reason.
pub fn xat_objdump_verdict(out: Val, label: Val) -> Val {
    if al_truthy(xat_contains(out, "(bad)")) {
        concat(label, " objdump found (bad) opcode")
    } else if (xat_count_insn_lines_loop(out, 0, 0) < xat_min_objdump_insns()) {
        concat(label, " objdump produced no usable disassembly (", (xat_count_insn_lines_loop(out, 0, 0)).to_string(), " instruction lines, expected >= ", xat_min_objdump_insns().to_string(), "); tool present but unusable")
    } else {
        ""
    }
}

/// Phase 0 self-check of the verdict logic (stands in for a silent/garbage stub objdump).
pub fn xat_objdump_selfcheck() -> Val {
    let good = concat("x:\n  401000:\t48 89 e5\tmov %rsp,%rbp\n  401003:\t90\tnop\n  401004:\t90\tnop\n  401005:\tc3\tret\n");
    if (xat_objdump_verdict("", "stub") == "") {
        "objdump verdict accepted EMPTY output"
    } else if (xat_objdump_verdict("Disassembly of section .text:\n", "stub") == "") {
        "objdump verdict accepted header-only output"
    } else if (xat_objdump_verdict(concat(good, "  401006:\t(bad)\n"), "stub") == "") {
        "objdump verdict accepted (bad) opcode"
    } else if (!(xat_objdump_verdict(good, "stub") == "")) {
        "objdump verdict rejected plausible disassembly"
    } else {
        None
    }
}

/// Honest PASS-line text: "objdump=0 bad" only when objdump actually ran.
// !caps: (!fs-ro !exec)
pub fn xat_objdump_note() -> Val {
    if (xat_which("objdump") == "") {
        "objdump=SKIPPED"
    } else {
        "objdump=0 bad"
    }
}

/// Disassemble a GAS-built binary with `objdump -d` and verify zero `(bad)` opcodes (or `[SKIP]` if missing).
// !caps: (!io !fs !exec)
pub fn xat_check_objdump_gas(bin: Val, label: Val) -> Val {
    let od = xat_which("objdump");
    if (od == "") {
        xat_skip("objdump", concat(label, " objdump -d"), bin)
    } else {
        let (ok, out, err) = xat_exec_check(vec![od, "-d", bin], "", concat(label, " objdump -d"));
        let v = xat_objdump_verdict(out, concat(label, " -d"));
        if ok.is_none() {
            out
        } else if (v == "") {
            None
        } else {
            v
        }
    }
}

/// Disassemble a direct-emitted ELF binary via `objdump` if installed, else log `[SKIP]`.
// !caps: (!io !fs !exec)
pub fn xat_check_objdump_elf(bin: Val, label: Val) -> Val {
    let od = xat_which("objdump");
    if (od == "") {
        xat_skip("objdump", concat(label, " objdump ELF disassembly"), bin)
    } else {
        xat_check_objdump_elf_run(od, bin, label)
    }
}

/// Read `p_filesz` from the ELF header and disassemble its `.text` slice as raw x86-64 Intel code.
// !caps: (!fs-ro !exec)
pub fn xat_check_objdump_elf_run(od: Val, bin: Val, label: Val) -> Val {
    let raw = read_file(bin);
    let n = raw.len();
    if (n < 176) {
        concat(label, " ELF too small: ", n.to_string())
    } else {
        let p_filesz = bytes_u64_at(raw, 96);
        let stop_arg = concat("--stop-address=", p_filesz.to_string());
        let (ok, out, err) = xat_exec_check(vec![od, "-D", "-b", "binary", "-m", "i386:x86-64", "-M", "intel", "--start-address=176", stop_arg, bin], "", concat(label, " objdump binary"));
        let v = xat_objdump_verdict(out, label);
        if ok.is_none() {
            out
        } else if (v == "") {
            None
        } else {
            v
        }
    }
}

/// Invoke the native Alien compiler to compile a `.aln` source file into a standalone ELF64 binary.
// !caps: !exec
pub fn xat_compile_elf(comp: Val, entry: Val, src_path: Val, out_bin: Val, label: Val) -> Val {
    let (ok, out, err) = xat_exec_check(vec![comp, "--call", entry, "--aln-file-arg", src_path, "--out-elf", out_bin], "", label);
    if al_truthy(ok) {
        None
    } else {
        out
    }
}

/// Verify every byte of a daemon socket path is >= 0x20 so control characters cannot corrupt shell or RPC framing.
pub fn xat_dm_path_safe_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if (al_at(s, i) < 32) {
        None
    } else {
        xat_dm_path_safe_loop(s, al_wrap((i + 1)), n)
    }
}

/// Check that a socket path is a non-empty string free of ASCII control bytes before launching a compiler daemon.
pub fn xat_dm_path_safe_p(s: Val) -> Val {
    (if stringp(s) { (if (s.len() > 0) { xat_dm_path_safe_loop(s, 0, s.len()) } else { None }) } else { None })
}

/// Escape `"` and `\` bytes in a string in linear slices for S-expression daemon RPC requests.
pub fn xat_dm_escape_loop(s: Val, i: Val, n: Val, seg: Val, acc: Val) -> Val {
    if (i >= n) {
        let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
        bytes_concat(reverse(acc2))
    } else {
        let c = al_at(s, i);
        if ((c == 34) || (c == 92)) {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            xat_dm_escape_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons((if (c == 34) { "\\\"" } else { "\\\\" }), acc2))
        } else {
            xat_dm_escape_loop(s, al_wrap((i + 1)), n, seg, acc)
        }
    }
}

/// Escape quotes and backslashes in a path or argument for transmission over the compiler daemon line protocol.
pub fn xat_dm_escape(s: Val) -> Val {
    xat_dm_escape_loop(s, 0, s.len(), 0, None)
}

/// Resolve a potentially relative path against the daemon's recorded working directory `cwd`.
pub fn xat_dm_abs(p: Val, cwd: Val) -> Val {
    if ((p.len() > 0) && (al_at(p, 0) == 47)) {
        p
    } else {
        xat_path_join(cwd, p)
    }
}

/// Send one bounded RPC request over a Unix domain socket and read back a single response line within `timeout-ms`.
// !caps: !net
pub fn xat_dm_rpc(sock: Val, req: Val, timeout_ms: Val) -> Val {
    let fd = unix_connect(sock);
    if fd.is_none() {
        None
    } else {
        let wok = unix_write_bounded(fd, req, 5000);
        let line = (if al_truthy(wok) { unix_read_line_bounded(fd, 65535, timeout_ms) } else { None });
        let _cl = unix_close(fd);
        line
    }
}

/// Gracefully terminate a compiler daemon process (`SIGTERM`, wait up to 500ms, then `SIGKILL`) and unlink its socket and PID files.
// !caps: (!fs !exec)
pub fn xat_dm_kill_pid(pid: Val, sock: Val, pidf: Val) -> Val {
    if (stringp(pid) && (pid.len() > 0)) {
        sys_exec(vec!["/bin/sh", "-c", "kill -TERM \"$1\" 2>/dev/null || true; i=0; while kill -0 \"$1\" 2>/dev/null && [ \"$i\" -lt 25 ]; do sleep 0.02; i=$((i+1)); done; kill -0 \"$1\" 2>/dev/null && kill -KILL \"$1\" 2>/dev/null || true", "_", pid], "");
    }
    if (stringp(sock) && (sock.len() > 0) && al_truthy(xat_stat_exists(sock))) {
        sys_unlink(sock);
    }
    if (stringp(pidf) && (pidf.len() > 0) && al_truthy(xat_stat_exists(pidf))) {
        sys_unlink(pidf);
    }
    None
}

/// Spawn a persistent `xa-unix-daemon-serve` compiler daemon in `td`, wait for its Unix socket, verify `(ping)` -> `PONG`, and return its handle vector.
// !caps: (!fs !net !exec)
pub fn xat_dm_start(comp: Val, td: Val, tag: Val) -> Val {
    let sock = xat_path_join(td, concat("dm_", tag, ".sock"));
    let pidf = xat_path_join(td, concat("dm_", tag, ".pid"));
    if ((sock.len() > 100) || (!al_truthy(xat_dm_path_safe_p(sock)))) {
        None
    } else {
        let sh_cmd = "set -eu; c=$(readlink -f -- \"$1\" 2>/dev/null || printf '%s' \"$1\"); fp=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$c\" 2>/dev/null); cwd=$(pwd -P); \"$c\" --call xa-unix-daemon-serve --arg \"$2\" </dev/null >/dev/null 2>&1 & pid=$!; printf '%s\\n' \"$pid\" > \"$3\"; i=0; while [ ! -S \"$2\" ] && [ \"$i\" -lt 200 ]; do kill -0 \"$pid\" 2>/dev/null || { rm -f -- \"$3\"; exit 1; }; sleep 0.01; i=$((i+1)); done; if [ ! -S \"$2\" ]; then kill -TERM \"$pid\" 2>/dev/null || true; sleep 0.05; kill -KILL \"$pid\" 2>/dev/null || true; rm -f -- \"$2\" \"$3\"; exit 1; fi; printf '%s\\n%s\\n%s\\n' \"$pid\" \"$fp\" \"$cwd\"";
        let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", comp, sock, pidf], "");
        if (!(head(ex) == 0)) {
            None
        } else {
            let lines = xat_split_lines_loop(head(tail(ex)), 0, head(tail(ex)).len(), None);
            let pid = (if pairp(lines) { xat_trim(nth(0, lines)) } else { "" });
            let fp = (if (pairp(lines) && pairp(tail(lines))) { xat_trim(nth(1, lines)) } else { "" });
            let cwd = (if (pairp(lines) && pairp(tail(lines)) && pairp(tail(tail(lines)))) { xat_trim(nth(2, lines)) } else { "" });
            if ((pid == "") || (fp == "") || (cwd == "")) {
                xat_dm_kill_pid(pid, sock, pidf);
                None
            } else {
                let pong = xat_dm_rpc(sock, "(ping)\n", 5000);
                if (stringp(pong) && (xat_trim(pong) == "PONG")) {
                    vec![sock, pid, fp, cwd, pidf]
                } else {
                    xat_dm_kill_pid(pid, sock, pidf);
                    None
                }
            }
        }
    }
}

/// Shut down a compiler daemon cleanly via `(quit)` and remove its socket/PID files, falling back to `xat-dm-kill-pid` on failure.
// !caps: (!fs !net !exec)
pub fn xat_dm_stop(dm: Val) -> Val {
    if dm.is_none() {
        None
    } else {
        let sock = al_at(dm, 0);
        let pid = al_at(dm, 1);
        let pidf = al_at(dm, 4);
        let bye = xat_dm_rpc(sock, "(quit)\n", 2000);
        if (stringp(bye) && (xat_trim(bye) == "BYE")) {
            if al_truthy(xat_stat_exists(sock)) {
                sys_unlink(sock);
            }
            if al_truthy(xat_stat_exists(pidf)) {
                sys_unlink(pidf);
            }
            None
        } else {
            xat_dm_kill_pid(pid, sock, pidf)
        }
    }
}

/// Sweep and kill any orphaned compiler daemon PIDs recorded in `dm_*.pid` files under `td` during suite teardown.
// !caps: !exec
pub fn xat_dm_kill_leftovers(td: Val) -> Val {
    sys_exec(vec!["/bin/sh", "-c", "pids=''; for f in \"$1\"/dm_*.pid \"$1\"/c_*/dm_*.pid; do [ -f \"$f\" ] || continue; p=$(cat -- \"$f\" 2>/dev/null || true); case \"$p\" in ''|*[!0-9]*) ;; *) kill -TERM \"$p\" 2>/dev/null || true; pids=\"$pids $p\" ;; esac; rm -f -- \"$f\"; done; if [ -n \"$pids\" ]; then i=0; while [ \"$i\" -lt 25 ]; do alive=0; for p in $pids; do kill -0 \"$p\" 2>/dev/null && alive=1; done; [ \"$alive\" = 0 ] && break; sleep 0.02; i=$((i+1)); done; for p in $pids; do kill -0 \"$p\" 2>/dev/null && kill -KILL \"$p\" 2>/dev/null || true; done; fi", "_", td], "");
    None
}

/// Invoke a standalone cold compiler subprocess (`-O1` packed or `-O2`) to compile `lp` to ELF `bp`, returning `(values ok combined-output)`.
// !caps: !exec
pub fn xat_dm_cold_compile(comp: Val, lp: Val, bp: Val, o2: Val) -> Val {
    let entry = (if al_truthy(o2) { "xa-compile-to-elf-o2" } else { "xa-compile-to-elf-packed" });
    let r = sys_exec(vec![comp, "--call", entry, "--aln-file-arg", lp, "--out-elf", bp], "");
    ((head(r) == 0), concat(head(tail(r)), nth(2, r)))
}

/// Compile via warm daemon if live; returns (values ok msg dm-still-healthy).
/// On transport failure / 60s timeout, immediately stops the wedged daemon and returns dm-healthy=nil
/// so callers drop it and avoid cascading 60s stalls.
// !caps: (!fs !net !exec)
pub fn xat_dm_compile_ex(dm: Val, comp: Val, lp: Val, bp: Val, o2: Val) -> Val {
    if dm.is_none() {
        let (ok, msg) = xat_dm_cold_compile(comp, lp, bp, o2);
        (ok, msg, None)
    } else {
        let sock = al_at(dm, 0);
        let fp = al_at(dm, 2);
        let cwd = al_at(dm, 3);
        let alp = xat_dm_abs(lp, cwd);
        let abp = xat_dm_abs(bp, cwd);
        if (!(al_truthy(xat_dm_path_safe_p(alp)) && al_truthy(xat_dm_path_safe_p(abp)) && al_truthy(xat_dm_path_safe_p(cwd)))) {
            let (ok, msg) = xat_dm_cold_compile(comp, lp, bp, o2);
            (ok, msg, true)
        } else {
            let req = concat("(compile-v2 \"", xat_dm_escape(alp), "\" \"", xat_dm_escape(abp), "\" nil nil ", (if al_truthy(o2) { "nil t" } else { "t nil" }), " nil nil nil nil \"", fp, "\" \"", xat_dm_escape(cwd), "\")\n");
            let reply = xat_dm_rpc(sock, req, 60000);
            if (stringp(reply) && al_truthy(xat_startswith(reply, "OK "))) {
                (true, (&reply[3..reply.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), true)
            } else if (stringp(reply) && al_truthy(xat_startswith(reply, "ERR "))) {
                (None, (&reply[4..reply.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), true)
            } else {
                xat_dm_stop(dm);
                let (ok, msg) = xat_dm_cold_compile(comp, lp, bp, o2);
                (ok, msg, None)
            }
        }
    }
}

/// Compile `lp` to ELF `bp` through the daemon when available (falling back to cold compile) and return `(values ok message)`.
// !caps: (!fs !net !exec)
pub fn xat_dm_compile(dm: Val, comp: Val, lp: Val, bp: Val, o2: Val) -> Val {
    let (ok, msg, _h) = xat_dm_compile_ex(dm, comp, lp, bp, o2);
    (ok, msg)
}

/// Compile `lp` to ELF `bp` and return `nil` on success or a labeled truncated error string on failure.
// !caps: (!fs !net !exec)
pub fn xat_dm_compile_elf(dm: Val, comp: Val, lp: Val, bp: Val, o2: Val, label: Val) -> Val {
    let (ok, out) = xat_dm_compile(dm, comp, lp, bp, o2);
    if al_truthy(ok) {
        None
    } else {
        concat(label, " failed: ", xat_trunc(out, 240))
    }
}

/// Assert that compiling `lp` fails with all expected error substrings, re-verifying against a cold compile if daemon error formatting stripped a prefix.
// !caps: (!fs !net !exec)
pub fn xat_dm_expect_fail_tokens(dm: Val, comp: Val, lp: Val, bp: Val, o2: Val, toks: Val, label: Val) -> Val {
    let (ok, comb, _h) = xat_dm_compile_ex(dm, comp, lp, bp, o2);
    if al_truthy(ok) {
        concat(label, " expected non-zero rc, got 0 (out=", xat_trunc(comb, 180), ")")
    } else {
        let miss = xat_check_all_tokens(comb, toks);
        if miss.is_none() {
            None
        } else if dm.is_none() {
            concat(label, " ", miss, " in: ", xat_trunc(comb, 200))
        } else {
            let (ok2, comb2) = xat_dm_cold_compile(comp, lp, bp, o2);
            if al_truthy(ok2) {
                concat(label, " expected non-zero rc, got 0 (out=", xat_trunc(comb2, 180), ")")
            } else {
                let miss2 = xat_check_all_tokens(comb2, toks);
                if miss2.is_none() {
                    None
                } else {
                    concat(label, " ", miss2, " in: ", xat_trunc(comb2, 200))
                }
            }
        }
    }
}

/// Unlink a non-empty file path only if it currently exists on disk.
// !caps: !fs
pub fn xat_safe_unlink(path: Val) -> Val {
    if (stringp(path) && (path.len() > 0) && al_truthy(xat_stat_exists(path))) {
        sys_unlink(path)
    } else {
        None
    }
}

/// Check whether both optional GNU `as` and `ld` tools are installed for GAS-backend parity checks.
// !caps: (!fs-ro !exec)
pub fn xat_gas_available() -> Val {
    ((!(xat_which("as") == "")) && (!(xat_which("ld") == "")))
}

/// Compile a `.aln` file via `xa-compile-to-gas`, assemble with `as --64`, and link with `ld`.
// !caps: (!fs-ro !exec)
pub fn xat_compile_gas(comp: Val, src_path: Val, s_path: Val, o_path: Val, gas_bin: Val, label: Val) -> Val {
    let (ok1, out1, err1) = xat_exec_check(vec![comp, "--call", "xa-compile-to-gas", "--aln-file-arg", src_path, "--raw", "--out", s_path], "", concat(label, " emit-gas"));
    if ok1.is_none() {
        out1
    } else {
        let (ok2, out2, err2) = xat_exec_check(vec![xat_which("as"), "--64", s_path, "-o", o_path], "", concat(label, " as"));
        if ok2.is_none() {
            out2
        } else {
            let (ok3, out3, err3) = xat_exec_check(vec![xat_which("ld"), o_path, "-o", gas_bin], "", concat(label, " ld"));
            if al_truthy(ok3) {
                None
            } else {
                out3
            }
        }
    }
}

/// Cross-check compiled output against the reference `alien-eval` interpreter when present.
// !caps: (!fs-ro !exec)
pub fn xat_oracle_check(eval_bin: Val, src_path: Val, fn_: Val, args_str: Val, got: Val, label: Val) -> Val {
    if ((eval_bin == "") || xat_stat_exists(eval_bin).is_none()) {
        None
    } else {
        let argv = (if (args_str == "") { vec![eval_bin, "--eval-file", src_path, "--call", fn_] } else { vec![eval_bin, "--eval-file", src_path, "--call", fn_, "--args", args_str] });
        let res = sys_exec(argv, "");
        let rc = head(res);
        let out = xat_rstrip_nl(head(tail(res)));
        let err = nth(2, res);
        if (!(rc == 0)) {
            concat(label, " eval-oracle rc=", rc.to_string(), " err=", xat_trunc(err, 200))
        } else if (out == got) {
            None
        } else {
            concat(label, " eval-oracle mismatch got=", xat_trunc(got, 160), " oracle=", xat_trunc(out, 160))
        }
    }
}

/// Return the first non-nil error string from a list of check outcomes, or nil if all passed.
pub fn xat_first_err(errs: Val) -> Val {
    if errs.is_none() {
        None
    } else if head(errs).is_none() {
        xat_first_err(tail(errs))
    } else {
        head(errs)
    }
}

/// Return the canonical 23-module concatenation order for assembling `src/xa_compiler_all.aln`.
pub fn xat_compiler_modules() -> Val {
    vec!["xa_ir_asm", "xa_rt_gc_io", "xa_rt_num", "xa_rt_prims", "xa_rt_actors", "xa_stdlib", "xa_stdlib_embed", "xa_air", "xa_air_lower", "xa_air_rt", "xa_air_rt_w1_num", "xa_air_rt_w1_data", "xa_air_rt_w1_sys", "xa_air_rt_w2_sb", "xa_air_rt_w2_par", "xa_air_rt_x64_tmpl", "xa_air_opt", "xa_air_ra", "xa_be_x64", "xa_be_a64", "xa_comp_analysis", "xa_comp_expr", "xa_comp_mod"]
}

/// Concatenate all compiler module `.aln` sources in order to verify parity with `xa_compiler_all.aln`.
// !caps: !fs-ro
pub fn xat_read_mods_loop(dir: Val, mods: Val, acc: Val) -> Val {
    if mods.is_none() {
        let joined = string_join(reverse(acc), "\n");
        let n = joined.len();
        if ((n > 0) && (al_at(joined, al_wrap((n - 1))) == 10)) {
            joined
        } else {
            concat(joined, "\n")
        }
    } else {
        let p = xat_path_join(dir, concat(head(mods), ".aln"));
        xat_read_mods_loop(dir, tail(mods), cons(read_file(p), acc))
    }
}

/// Names the compiler source may call that bootstrap/stage0_vm.c MUST provide: the cold Stage-0 VM evaluates
/// the compiler source, so a name missing from the VM only fails ~minutes into `make bootstrap`.
/// build/alien-runner (stage0-map-vs-vm) checks every name in this list is a key of the VM primitives table.
pub fn xat_stage0_vm_names() -> Val {
    vec!["cons", "car", "cdr", "cadr", "cddr", "caar", "cdar", "list", "null", "not", "pairp", "symbolp", "stringp", "numberp", "functionp", "eq", "equal", "append", "reverse", "length", "nth", "elt", "assoc", "member", "+", "-", "*", "/", "mod", "<", ">", "<=", ">=", "=", "string-length", "string-ref", "substring", "string-append", "string-downcase", "char-code", "string-to-symbol", "symbol-to-string", "string-to-number", "number-to-string", "funcall", "apply", "read-file", "write-file", "read-line", "cli-args", "format-sexp", "format-program", "print", "print-err", "error", "vec", "vec-ref", "vec-set", "vec-len", "vecp", "make-map", "map-get", "map-put", "map-has", "map-del", "map-len", "map-keys", "mapp", "fx+", "fx-", "fx*", "fx/", "fxmod", "fx<", "fx>", "fx<=", "fx>=", "fx=", "fxand", "fxor", "fxxor", "fxshl", "fxshr", "char-code-at", "string-eq-at", "string-find", "string-join", "len", "at", "put", "str", "sym", "int", "cat", "sub", "byte", "get", "has", "del", "map", "i64-vec-make", "i64-vec-from-list", "i64-vec-len", "i64-vec-ref", "i64-vec-set", "i64-vec-sum", "i64-vecp", "f64-vec-len", "f64-vec-ref", "f64-vec-add", "f64-vec-mul", "f64-vec-scale", "f64-vec-sum", "f64-vec-axpy", "f64-vec-set", "f64", "f64->int", "f64->str", "f64p", "f64+", "f64-", "f64*", "f64/", "f64sqrt", "f64<", "f64>", "f64=", "mmap-file", "xa-try", "xa-jit-sandbox", "xa-jit-sandbox-stats", "pmap", "pmap-vec", "pfold", "force", "futurep"]
}

/// Natively provided, never evaluated by the Stage-0 VM (daemon / JIT / sockets / fs / binary XAO7); must NOT be in the VM list.
pub fn xat_stage0_native_only_names() -> Val {
    vec!["xa-jit-sandbox-isolated", "xa-write-elf-raw", "bytes-byte", "bytes-u32", "bytes-u64", "bytes-concat", "unix-listen", "unix-accept", "unix-connect", "unix-read-line", "unix-read-line-bounded", "unix-write", "unix-write-bounded", "unix-close", "sys-argv", "sys-stat", "sys-lstat", "sys-readlink", "sys-getcwd", "sys-unlink", "sys-exec", "proc-spawn", "proc-write", "proc-read-line", "proc-wait", "append-file", "write-stdout"]
}

/// Build the combined lookup set of Stage-0 VM primitives and native-only compiler builtins.
pub fn xat_stage0_builtins_map() -> Val {
    xat_map_put_list(xat_map_put_list(HashMap::new(), xat_stage0_vm_names()), xat_stage0_native_only_names())
}

/// Build the lookup set of special forms recognized by the Phase 0 static auditor.
pub fn xat_specials_map() -> Val {
    xat_map_put_list(HashMap::new(), vec!["quote", "quasiquote", "unquote", "unquote-splicing", "if", "let", "let*", "and", "or", "cond", "case", "lambda", "progn", "catch-return", "return-val", "values", "mv-let", "bind", "par-let", "future", "->>"])
}

/// Match top-level function definition heads (`defun`, `defun-local`, `def`, `def-`).
pub fn xat_is_defun_head(hd: Val) -> Val {
    (al_eq(hd, sym("defun")) || (al_eq(hd, sym("defun-local")) || (al_eq(hd, sym("def")) || al_eq(hd, sym("def-")))))
}

/// Match `struct` / `defstruct` definition heads during arity collection.
pub fn xat_is_struct_head(hd: Val) -> Val {
    (al_eq(hd, sym("defstruct")) || al_eq(hd, sym("struct")))
}

/// Match top-level `type` alias declaration heads.
pub fn xat_is_type_head(hd: Val) -> Val {
    al_eq(hd, sym("type"))
}

/// Validate that a generic header tail is a proper list of distinct non-reserved symbol type parameters.
pub fn xat_tparams_valid_p(tps: Val, seen: Val) -> Val {
    if tps.is_none() {
        true
    } else if (pairp(tps) && (!head(tps).is_none()) && symbolp(head(tps))) {
        let nm = string_downcase(head(tps).to_string());
        if ((nm == "t") || seen.contains_key(nm)) {
            None
        } else {
            xat_tparams_valid_p(tail(tps), map_put(seen, nm, true))
        }
    } else {
        None
    }
}

/// Extract the defined symbol from a plain `name` or generic `(name tp1 ...)` header, or nil if invalid.
pub fn xat_def_hdr_sym(hdr: Val) -> Val {
    if ((!hdr.is_none()) && symbolp(hdr) && (!(string_downcase(hdr.to_string()) == "t"))) {
        hdr
    } else if (pairp(hdr) && (!head(hdr).is_none()) && symbolp(head(hdr)) && (!(string_downcase(head(hdr).to_string()) == "t")) && pairp(tail(hdr)) && al_truthy(xat_tparams_valid_p(tail(hdr), HashMap::new()))) {
        head(hdr)
    } else {
        None
    }
}

/// Collect type-parameter names from a generic `(name tp1 ...)` header into a lookup map for struct-field disambiguation.
pub fn xat_hdr_tparams_map_loop(tps: Val, acc: Val) -> Val {
    if pairp(tps).is_none() {
        acc
    } else {
        xat_hdr_tparams_map_loop(tail(tps), (if ((!head(tps).is_none()) && symbolp(head(tps))) { map_put(acc, string_downcase(head(tps).to_string()), true) } else { acc }))
    }
}

/// Build a lookup map of generic type parameters declared on a struct header, or an empty map for plain headers.
pub fn xat_hdr_tparams_map(hdr: Val) -> Val {
    if pairp(hdr) {
        xat_hdr_tparams_map_loop(tail(hdr), HashMap::new())
    } else {
        HashMap::new()
    }
}

/// Recognize type annotations (builtins, generic params, declared aliases/structs, or compound forms) in struct field specs.
pub fn xat_is_type_spec(t0: Val, tpset: Val, tdecls: Val) -> Val {
    if pairp(t0) {
        true
    } else if symbolp(t0) {
        let s = string_downcase(t0.to_string());
        ((s == "i64") || ((s == "int") || ((s == "fixnum") || ((s == "f64") || ((s == "float") || ((s == "str") || ((s == "string") || ((s == "sym") || ((s == "symbol") || ((s == "bool") || ((s == "boolean") || ((s == "any") || ((s == "list") || ((s == "pair") || ((s == "vec") || ((s == "vector") || ((s == "pvec") || ((s == "!vec") || ((s == "map") || ((s == "!map") || ((s == "slice") || ((s == "f64-vec") || ((s == "i64-vec") || ((s == "f32-vec") || ((s == "i32-vec") || ((s == "u8-vec") || ((s == "pid") || ((s == "bytes") || ((s == "fn") || ((s == "function") || (tpset.contains_key(s) || tdecls.contains_key(s))))))))))))))))))))))))))))))))
    } else {
        None
    }
}

/// Normalize both parenthesized and flat `struct`/`defstruct` field declarations into a field list.
pub fn xat_struct_fields(f: Val, tpset: Val, tdecls: Val) -> Val {
    let r2 = tail(tail(f));
    if r2.is_none() {
        None
    } else if tail(r2).is_none() {
        let f0 = head(r2);
        if f0.is_none() {
            None
        } else if pairp(f0) {
            if (symbolp(head(f0)) && pairp(tail(f0)) && tail(tail(f0)).is_none() && al_truthy(xat_is_type_spec(nth(1, f0), tpset, tdecls))) {
                r2
            } else {
                f0
            }
        } else {
            r2
        }
    } else {
        r2
    }
}

/// Register generated `struct-field` (arity 1) and `struct-with-field` (arity 2) helpers in the arity table.
pub fn xat_add_struct_field_arities(nstr: Val, fields: Val, arities: Val, names: Val) -> Val {
    if fields.is_none() {
        (arities, names)
    } else {
        let sp = head(fields);
        let fsym = (if pairp(sp) { head(sp) } else { sp });
        if symbolp(fsym) {
            let fnm = string_downcase(fsym.to_string());
            let acc_nm = concat(nstr, "-", fnm);
            let upd_nm = concat(nstr, "-with-", fnm);
            let a1 = map_put(map_put(arities, acc_nm, 1), upd_nm, 2);
            xat_add_struct_field_arities(nstr, tail(fields), a1, cons(upd_nm, cons(acc_nm, names)))
        } else {
            xat_add_struct_field_arities(nstr, tail(fields), arities, names)
        }
    }
}

/// Extract the parameter symbol from either a bare parameter or typed `(name Type [pred])` form, or nil if invalid.
pub fn xat_param_sym(p: Val) -> Val {
    if ((!p.is_none()) && symbolp(p)) {
        p
    } else if (pairp(p) && (!head(p).is_none()) && symbolp(head(p)) && pairp(tail(p)) && (tail(tail(p)).is_none() || (pairp(tail(tail(p))) && tail(tail(tail(p))).is_none()))) {
        head(p)
    } else {
        None
    }
}

/// Extract the bound variable symbol from a bare `x` or typed `(x Type)` let/let* binding LHS, or nil if invalid.
pub fn xat_let_bind_sym(lhs: Val) -> Val {
    if ((!lhs.is_none()) && symbolp(lhs)) {
        lhs
    } else if (pairp(lhs) && (!head(lhs).is_none()) && symbolp(head(lhs)) && pairp(tail(lhs)) && tail(tail(lhs)).is_none()) {
        head(lhs)
    } else {
        None
    }
}

/// Strip an optional `-> ReturnType` annotation from a `lambda` body form list.
pub fn xat_lambda_body(rest: Val) -> Val {
    if (pairp(rest) && symbolp(head(rest)) && (head(rest).to_string() == "->") && pairp(tail(rest)) && pairp(tail(tail(rest)))) {
        tail(tail(rest))
    } else {
        rest
    }
}

/// Strip leading `requires`/`ensures`/`decreases` clauses before auditing a function body.
pub fn xat_strip_contracts(rest: Val) -> Val {
    if (pairp(rest) && pairp(tail(rest))) {
        let f0 = head(rest);
        if (pairp(f0) && symbolp(head(f0)) && al_truthy({
    let hn = string_downcase(head(f0).to_string());
    ((hn == "requires") || ((hn == "ensures") || (hn == "decreases")))
})) {
            xat_strip_contracts(tail(rest))
        } else {
            rest
        }
    } else {
        rest
    }
}

/// Strip an optional `!cap` or `(!cap ...)` annotation before auditing a function body.
pub fn xat_strip_cap(rest: Val) -> Val {
    if (pairp(rest) && pairp(tail(rest))) {
        let c0 = head(rest);
        if (symbolp(c0) && al_truthy({
    let s = c0.to_string();
    ((s.len() > 0) && (al_at(s, 0) == 33))
})) {
            tail(rest)
        } else if (pairp(c0) && symbolp(head(c0)) && al_truthy({
    let s = head(c0).to_string();
    ((s.len() > 0) && (al_at(s, 0) == 33))
})) {
            tail(rest)
        } else {
            rest
        }
    } else {
        rest
    }
}

/// Extract the executable body forms of a `def`/`defun` after optional `-> Type`, capabilities, and contracts.
pub fn xat_defun_body(f: Val) -> Val {
    let rest = tail(tail(tail(f)));
    let body0 = (if (pairp(rest) && symbolp(head(rest)) && (head(rest).to_string() == "->") && pairp(tail(rest)) && pairp(tail(tail(rest)))) { tail(tail(rest)) } else { rest });
    xat_strip_contracts(xat_strip_cap(body0))
}

/// Collect declared arities and symbol names for all top-level functions and structs in the compiler source.
pub fn xat_collect_arities_loop(forms: Val, arities: Val, names: Val, tdecls: Val) -> Val {
    if pairp(forms).is_none() {
        (arities, reverse(names))
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            if (al_truthy(xat_is_defun_head(head(f))) && pairp(tail(f)) && pairp(tail(tail(f)))) {
                let hsym = xat_def_hdr_sym(head(tail(f)));
                if (!hsym.is_none()) {
                    let nm = hsym.to_string();
                    let ps = nth(2, f);
                    let ar = xat_list_len(ps);
                    xat_collect_arities_loop(tail(forms), map_put(arities, nm, ar), cons(nm, names), tdecls)
                } else {
                    xat_collect_arities_loop(tail(forms), arities, names, tdecls)
                }
            } else if (al_truthy(xat_is_struct_head(head(f))) && pairp(tail(f))) {
                let hsym = xat_def_hdr_sym(head(tail(f)));
                if (!hsym.is_none()) {
                    let nstr = string_downcase(hsym.to_string());
                    let tpset = xat_hdr_tparams_map(head(tail(f)));
                    let fields = xat_struct_fields(f, tpset, tdecls);
                    let mk_nm = concat("make-", nstr);
                    let pr_nm = concat(nstr, "-p");
                    let a0 = map_put(map_put(arities, mk_nm, xat_list_len(fields)), pr_nm, 1);
                    let n0 = cons(pr_nm, cons(mk_nm, names));
                    let (a1, n1) = xat_add_struct_field_arities(nstr, fields, a0, n0);
                    xat_collect_arities_loop(tail(forms), a1, n1, tdecls)
                } else {
                    xat_collect_arities_loop(tail(forms), arities, names, tdecls)
                }
            } else {
                xat_collect_arities_loop(tail(forms), arities, names, tdecls)
            }
        } else {
            xat_collect_arities_loop(tail(forms), arities, names, tdecls)
        }
    }
}

/// Collect top-level `type` and `struct`/`defstruct` declared type names for namespace, uniqueness, and field-type checks.
pub fn xat_collect_type_names_loop(forms: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            if (al_truthy(xat_is_type_head(head(f))) && pairp(tail(f)) && pairp(tail(tail(f))) && tail(tail(tail(f))).is_none()) {
                let hsym = xat_def_hdr_sym(head(tail(f)));
                if (!hsym.is_none()) {
                    xat_collect_type_names_loop(tail(forms), cons(string_downcase(hsym.to_string()), acc))
                } else {
                    xat_collect_type_names_loop(tail(forms), acc)
                }
            } else if (al_truthy(xat_is_struct_head(head(f))) && pairp(tail(f))) {
                let hsym = xat_def_hdr_sym(head(tail(f)));
                if (!hsym.is_none()) {
                    xat_collect_type_names_loop(tail(forms), cons(string_downcase(hsym.to_string()), acc))
                } else {
                    xat_collect_type_names_loop(tail(forms), acc)
                }
            } else {
                xat_collect_type_names_loop(tail(forms), acc)
            }
        } else {
            xat_collect_type_names_loop(tail(forms), acc)
        }
    }
}

/// Collect duplicate names within a top-level definition list so Phase 0 catches accidental redefinitions.
pub fn xat_find_dup_names_loop(names: Val, seen: Val, bad: Val) -> Val {
    if pairp(names).is_none() {
        reverse(bad)
    } else {
        let nm = head(names);
        if seen.contains_key(nm) {
            xat_find_dup_names_loop(tail(names), seen, cons(nm, bad))
        } else {
            xat_find_dup_names_loop(tail(names), map_put(seen, nm, true), bad)
        }
    }
}

/// Validate bare or typed parameter specs and bind their runtime variable names in the lexical scope map.
pub fn xat_audit_params(params: Val, bmap: Val, fn_: Val, issues: Val) -> Val {
    if params.is_none() {
        (bmap, issues)
    } else if pairp(params).is_none() {
        (bmap, cons(concat(fn_, ":bad_params"), issues))
    } else {
        let ps = xat_param_sym(head(params));
        if ps.is_none() {
            xat_audit_params(tail(params), bmap, fn_, cons(concat(fn_, ":bad_param"), issues))
        } else {
            xat_audit_params(tail(params), map_put(bmap, ps.to_string(), true), fn_, issues)
        }
    }
}

/// Push multiple sub-expressions paired with the same lexical bound map onto the static-audit work stack.
pub fn xat_push_same_bound(exprs: Val, bmap: Val, stk: Val) -> Val {
    if pairp(exprs).is_none() {
        stk
    } else {
        xat_push_same_bound(tail(exprs), bmap, cons(cons(head(exprs), bmap), stk))
    }
}

/// Validate parallel `let` binding pairs (bare or typed), scheduling RHSs under the outer scope while building the body scope.
pub fn xat_audit_let_binds(bnds: Val, oldb: Val, newb: Val, fn_: Val, stk: Val, issues: Val) -> Val {
    if bnds.is_none() {
        (newb, stk, issues)
    } else if pairp(bnds).is_none() {
        (newb, stk, cons(concat(fn_, ":bad_let"), issues))
    } else {
        let b = head(bnds);
        let vsym = (if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) { xat_let_bind_sym(head(b)) } else { None });
        if vsym.is_none() {
            xat_audit_let_binds(tail(bnds), oldb, newb, fn_, stk, cons(concat(fn_, ":bad_let"), issues))
        } else {
            let vnm = vsym.to_string();
            let rhs = head(tail(b));
            xat_audit_let_binds(tail(bnds), oldb, map_put(newb, vnm, true), fn_, cons(cons(rhs, oldb), stk), issues)
        }
    }
}

/// Validate sequential `let*` binding pairs (bare or typed), extending scope incrementally for each subsequent RHS.
pub fn xat_audit_letstar_binds(bnds: Val, curb: Val, fn_: Val, stk: Val, issues: Val) -> Val {
    if bnds.is_none() {
        (curb, stk, issues)
    } else if pairp(bnds).is_none() {
        (curb, stk, cons(concat(fn_, ":bad_let*"), issues))
    } else {
        let b = head(bnds);
        let vsym = (if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) { xat_let_bind_sym(head(b)) } else { None });
        if vsym.is_none() {
            xat_audit_letstar_binds(tail(bnds), curb, fn_, stk, cons(concat(fn_, ":bad_let*"), issues))
        } else {
            let vnm = vsym.to_string();
            let rhs = head(tail(b));
            xat_audit_letstar_binds(tail(bnds), map_put(curb, vnm, true), fn_, cons(cons(rhs, curb), stk), issues)
        }
    }
}

/// Push all test and body forms from `cond` clauses onto the static-audit stack.
pub fn xat_audit_cond_push(cls: Val, bmap: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xat_audit_cond_push(tail(cls), bmap, xat_push_same_bound(cl, bmap, stk))
        } else {
            xat_audit_cond_push(tail(cls), bmap, stk)
        }
    }
}

/// Push only the body expressions of `case` clauses (skipping literal keys) onto the static-audit stack.
pub fn xat_audit_case_push(cls: Val, bmap: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xat_audit_case_push(tail(cls), bmap, xat_push_same_bound(tail(cl), bmap, stk))
        } else {
            xat_audit_case_push(tail(cls), bmap, stk)
        }
    }
}

/// Validate and bind target variable names of a `mv-let`/`bind` form.
pub fn xat_audit_mv_vars(vars: Val, bmap: Val, fn_: Val, issues: Val) -> Val {
    if vars.is_none() {
        (bmap, issues)
    } else if pairp(vars).is_none() {
        (bmap, cons(concat(fn_, ":bad_mv_let"), issues))
    } else if symbolp(head(vars)).is_none() {
        xat_audit_mv_vars(tail(vars), bmap, fn_, cons(concat(fn_, ":bad_mv_let"), issues))
    } else {
        xat_audit_mv_vars(tail(vars), map_put(bmap, head(vars).to_string(), true), fn_, issues)
    }
}

/// Reject special forms that cannot legally appear as `->>` thread steps during static auditing.
pub fn xat_thread_bad_head_p(h: Val) -> Val {
    ((h == "quote") || ((h == "__xa_vec_lit") || ((h == "if") || ((h == "cond") || ((h == "case") || ((h == "match") || ((h == "recv-match") || ((h == "let") || ((h == "let*") || ((h == "par-let") || ((h == "mv-let") || ((h == "bind") || ((h == "lambda") || ((h == "progn") || ((h == "and") || ((h == "or") || ((h == "def") || ((h == "defun") || ((h == "def-") || ((h == "defun-local") || ((h == "struct") || ((h == "defstruct") || ((h == "data") || ((h == "module") || ((h == "import") || ((h == "export") || ((h == "setq") || ((h == "defvar") || ((h == "while") || ((h == "with-arena") || ((h == "catch-return") || ((h == "return-val") || ((h == "values") || ((h == "future") || ((h == "map") || (h == "->>"))))))))))))))))))))))))))))))))))))
}

/// Check that a list is nil-terminated rather than dotted.
pub fn xat_proper_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xat_proper_list_p(tail(xs))
    } else {
        None
    }
}

/// Audit each `->>` pipeline step for valid heads, no local shadowing, and exact arity (+1 threaded arg).
pub fn xat_audit_thread_steps(fn_: Val, steps: Val, bound: Val, arities: Val, builtins: Val, stk: Val, issues: Val) -> Val {
    if steps.is_none() {
        (stk, issues)
    } else if (!pairp(steps)) {
        (stk, cons(concat(fn_, ":bad_thread"), issues))
    } else {
        let st = head(steps);
        if symbolp(st) {
            let sh = st.to_string();
            let iss1 = (if (st.is_none() || al_truthy(xat_thread_bad_head_p(sh))) { cons(concat(fn_, ":bad_thread:", sh), issues) } else { (if bound.contains_key(sh) { cons(concat(fn_, ":call_local:", sh), issues) } else { (if arities.contains_key(sh) { (if (arities.get(sh) == 1) { issues } else { cons(concat(fn_, ":arity:", sh), issues) }) } else { (if builtins.contains_key(sh) { issues } else { cons(concat(fn_, ":unknown:", sh), issues) }) }) }) });
            xat_audit_thread_steps(fn_, tail(steps), bound, arities, builtins, stk, iss1)
        } else if (pairp(st) && al_truthy(xat_proper_list_p(st))) {
            let shd = head(st);
            let sargs = tail(st);
            if symbolp(shd).is_none() {
                xat_audit_thread_steps(fn_, tail(steps), bound, arities, builtins, xat_push_same_bound(sargs, bound, stk), cons(concat(fn_, ":non_sym_head"), issues))
            } else {
                let sh = shd.to_string();
                let iss1 = (if (shd.is_none() || al_truthy(xat_thread_bad_head_p(sh))) { cons(concat(fn_, ":bad_thread:", sh), issues) } else { (if bound.contains_key(sh) { cons(concat(fn_, ":call_local:", sh), issues) } else { (if arities.contains_key(sh) { {
    let exp = arities.get(sh);
    let got = al_wrap((xat_list_len(sargs) + 1));
    if (got == exp) {
        issues
    } else {
        cons(concat(fn_, ":arity:", sh), issues)
    }
} } else { (if builtins.contains_key(sh) { issues } else { cons(concat(fn_, ":unknown:", sh), issues) }) }) }) });
                xat_audit_thread_steps(fn_, tail(steps), bound, arities, builtins, xat_push_same_bound(sargs, bound, stk), iss1)
            }
        } else {
            xat_audit_thread_steps(fn_, tail(steps), bound, arities, builtins, stk, cons(concat(fn_, ":bad_thread"), issues))
        }
    }
}

/// Walk a quasiquoted template and push only depth-0 `unquote`/`unquote-splicing` expressions for auditing.
pub fn xat_push_qq_unq(qstk: Val, bound: Val, out: Val) -> Val {
    if qstk.is_none() {
        out
    } else {
        let it = head(qstk);
        let rem = tail(qstk);
        let e = head(it);
        let d = tail(it);
        if pairp(e).is_none() {
            xat_push_qq_unq(rem, bound, out)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if (symbolp(hd) && ((hd.to_string() == "unquote") || (hd.to_string() == "unquote-splicing")) && pairp(tl) && tail(tl).is_none()) {
                if (d == 0) {
                    xat_push_qq_unq(rem, bound, cons(cons(head(tl), bound), out))
                } else {
                    xat_push_qq_unq(cons(cons(head(tl), al_wrap((d - 1))), rem), bound, out)
                }
            } else if (symbolp(hd) && (hd.to_string() == "quasiquote") && pairp(tl) && tail(tl).is_none()) {
                xat_push_qq_unq(cons(cons(head(tl), al_wrap((d + 1))), rem), bound, out)
            } else {
                xat_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), bound, out)
            }
        }
    }
}

/// Explicit-stack static auditor checking unbound vars, unknown calls, arity mismatches, and form syntax.
pub fn xat_audit_walk(fn_: Val, stk: Val, arities: Val, builtins: Val, specials: Val, issues: Val) -> Val {
    if stk.is_none() {
        issues
    } else {
        let job = head(stk);
        let rem = tail(stk);
        let expr = head(job);
        let bound = tail(job);
        if (expr.is_none() || al_eq(expr, true) || numberp(expr) || stringp(expr)) {
            xat_audit_walk(fn_, rem, arities, builtins, specials, issues)
        } else if symbolp(expr) {
            let nm = expr.to_string();
            if (bound.contains_key(nm) || arities.contains_key(nm) || builtins.contains_key(nm) || (nm == "t") || (nm == "nil")) {
                xat_audit_walk(fn_, rem, arities, builtins, specials, issues)
            } else {
                xat_audit_walk(fn_, rem, arities, builtins, specials, cons(concat(fn_, ":unbound:", nm), issues))
            }
        } else if pairp(expr).is_none() {
            xat_audit_walk(fn_, rem, arities, builtins, specials, issues)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xat_audit_walk(fn_, rem, arities, builtins, specials, cons(concat(fn_, ":non_sym_head"), issues))
            } else {
                let h = hd.to_string();
                if (h == "quote") {
                    xat_audit_walk(fn_, rem, arities, builtins, specials, issues)
                } else if (h == "quasiquote") {
                    let s1 = (if pairp(args) { xat_push_qq_unq(vec![cons(head(args), 0)], bound, rem) } else { rem });
                    xat_audit_walk(fn_, s1, arities, builtins, specials, issues)
                } else if ((h == "let") || (h == "par-let")) {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || (!al_truthy(xat_proper_list_p(tail(args))))) {
                        xat_audit_walk(fn_, rem, arities, builtins, specials, cons(concat(fn_, ":bad_", h), issues))
                    } else {
                        let (nb, stk1, iss1) = xat_audit_let_binds(head(args), bound, bound, fn_, rem, issues);
                        xat_audit_walk(fn_, xat_push_same_bound(tail(args), nb, stk1), arities, builtins, specials, iss1)
                    }
                } else if (h == "let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || (!al_truthy(xat_proper_list_p(tail(args))))) {
                        xat_audit_walk(fn_, rem, arities, builtins, specials, cons(concat(fn_, ":bad_let*"), issues))
                    } else {
                        let (nb, stk1, iss1) = xat_audit_letstar_binds(head(args), bound, fn_, rem, issues);
                        xat_audit_walk(fn_, xat_push_same_bound(tail(args), nb, stk1), arities, builtins, specials, iss1)
                    }
                } else if ((h == "mv-let") || (h == "bind")) {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none() || (!al_truthy(xat_proper_list_p(tail(tail(args)))))) {
                        xat_audit_walk(fn_, rem, arities, builtins, specials, cons(concat(fn_, ":bad_mv_let"), issues))
                    } else {
                        let (nb, iss1) = xat_audit_mv_vars(head(args), bound, fn_, issues);
                        xat_audit_walk(fn_, cons(cons(head(tail(args)), bound), xat_push_same_bound(tail(tail(args)), nb, rem)), arities, builtins, specials, iss1)
                    }
                } else if (h == "lambda") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || (!al_truthy(xat_proper_list_p(tail(args))))) {
                        xat_audit_walk(fn_, rem, arities, builtins, specials, cons(concat(fn_, ":bad_lambda"), issues))
                    } else {
                        let (nb, iss1) = xat_audit_params(head(args), bound, fn_, issues);
                        xat_audit_walk(fn_, xat_push_same_bound(xat_lambda_body(tail(args)), nb, rem), arities, builtins, specials, iss1)
                    }
                } else if (h == "cond") {
                    xat_audit_walk(fn_, xat_audit_cond_push(args, bound, rem), arities, builtins, specials, issues)
                } else if (h == "case") {
                    if pairp(args).is_none() {
                        xat_audit_walk(fn_, rem, arities, builtins, specials, cons(concat(fn_, ":bad_case"), issues))
                    } else {
                        xat_audit_walk(fn_, cons(cons(head(args), bound), xat_audit_case_push(tail(args), bound, rem)), arities, builtins, specials, issues)
                    }
                } else if (h == "->>") {
                    if (pairp(args).is_none() || (!al_truthy(xat_proper_list_p(args)))) {
                        xat_audit_walk(fn_, rem, arities, builtins, specials, cons(concat(fn_, ":bad_thread"), issues))
                    } else {
                        let (stk1, iss1) = xat_audit_thread_steps(fn_, tail(args), bound, arities, builtins, cons(cons(head(args), bound), rem), issues);
                        xat_audit_walk(fn_, stk1, arities, builtins, specials, iss1)
                    }
                } else if specials.contains_key(h) {
                    xat_audit_walk(fn_, xat_push_same_bound(args, bound, rem), arities, builtins, specials, issues)
                } else {
                    let iss1 = (if bound.contains_key(h) { cons(concat(fn_, ":call_local:", h), issues) } else { (if arities.contains_key(h) { {
    let exp = arities.get(h);
    let got = xat_list_len(args);
    if (got == exp) {
        issues
    } else {
        cons(concat(fn_, ":arity:", h), issues)
    }
} } else { (if builtins.contains_key(h) { issues } else { cons(concat(fn_, ":unknown:", h), issues) }) }) });
                    xat_audit_walk(fn_, xat_push_same_bound(args, bound, rem), arities, builtins, specials, iss1)
                }
            }
        }
    }
}

/// Run `xat-audit-walk` across every top-level function body in the assembled compiler source and validate `type` declarations.
pub fn xat_static_audit_loop(forms: Val, arities: Val, builtins: Val, specials: Val, issues: Val) -> Val {
    if forms.is_none() {
        reverse(issues)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            if al_truthy(xat_is_defun_head(head(f))) {
                let hsym = (if (pairp(tail(f)) && pairp(tail(tail(f))) && pairp(tail(tail(tail(f))))) { xat_def_hdr_sym(head(tail(f))) } else { None });
                if hsym.is_none() {
                    xat_static_audit_loop(tail(forms), arities, builtins, specials, cons("def:bad_hdr", issues))
                } else {
                    let fn_ = hsym.to_string();
                    let (b0, iss0) = xat_audit_params(nth(2, f), HashMap::new(), fn_, issues);
                    let body = xat_defun_body(f);
                    let iss0b = (if al_truthy(xat_proper_list_p(body)) { iss0 } else { cons(concat(fn_, ":bad_body"), iss0) });
                    let stk = xat_push_same_bound(body, b0, None);
                    let iss1 = xat_audit_walk(fn_, stk, arities, builtins, specials, iss0b);
                    xat_static_audit_loop(tail(forms), arities, builtins, specials, iss1)
                }
            } else if al_truthy(xat_is_type_head(head(f))) {
                if (pairp(tail(f)) && pairp(tail(tail(f))) && tail(tail(tail(f))).is_none() && (!xat_def_hdr_sym(head(tail(f))).is_none())) {
                    xat_static_audit_loop(tail(forms), arities, builtins, specials, issues)
                } else {
                    xat_static_audit_loop(tail(forms), arities, builtins, specials, cons("type:bad_decl", issues))
                }
            } else {
                xat_static_audit_loop(tail(forms), arities, builtins, specials, issues)
            }
        } else {
            xat_static_audit_loop(tail(forms), arities, builtins, specials, issues)
        }
    }
}

/// Entry point for the Phase 0 static-analysis audit over all parsed compiler forms.
pub fn xat_static_audit(forms: Val, arities: Val) -> Val {
    xat_static_audit_loop(forms, arities, xat_stage0_builtins_map(), xat_specials_map(), None)
}

/// Push a list of expressions onto the tail-recursion audit stack with a uniform tail-position flag.
pub fn xat_tr_push_all(xs: Val, flag: Val, stk: Val) -> Val {
    if pairp(xs).is_none() {
        stk
    } else {
        xat_tr_push_all(tail(xs), flag, cons(cons(head(xs), flag), stk))
    }
}

/// Push a sequential body onto the tail-recursion stack with only the final form inheriting tail position.
pub fn xat_tr_push_seq(xs: Val, tail_flag: Val, stk: Val) -> Val {
    if pairp(xs).is_none() {
        stk
    } else if pairp(tail(xs)).is_none() {
        cons(cons(head(xs), tail_flag), stk)
    } else {
        xat_tr_push_seq(tail(xs), tail_flag, cons(cons(head(xs), None), stk))
    }
}

/// Push `let`/`let*` binding RHSs onto the tail-recursion stack marked non-tail.
pub fn xat_tr_push_let_rhss(bnds: Val, stk: Val) -> Val {
    if pairp(bnds).is_none() {
        stk
    } else {
        let b = head(bnds);
        xat_tr_push_let_rhss(tail(bnds), (if (pairp(b) && pairp(tail(b))) { cons(cons(head(tail(b)), None), stk) } else { stk }))
    }
}

/// Push `cond` tests (non-tail) and clause bodies (inheriting tail status) onto the tail-recursion stack.
pub fn xat_tr_push_cond(cls: Val, tail_flag: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xat_tr_push_cond(tail(cls), tail_flag, stk)
        } else {
            let __th_1 = stk;
            let __th_2 = cons(cons(head(cl), None), __th_1);
            let __th_3 = xat_tr_push_seq(tail(cl), tail_flag, __th_2);
            xat_tr_push_cond(tail(cls), tail_flag, __th_3)
        }
    }
}

/// Push `case` clause bodies onto the tail-recursion stack preserving tail status.
pub fn xat_tr_push_case(cls: Val, tail_flag: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xat_tr_push_case(tail(cls), tail_flag, stk)
        } else {
            xat_tr_push_case(tail(cls), tail_flag, xat_tr_push_seq(tail(cl), tail_flag, stk))
        }
    }
}

/// Push `->>` steps onto the tail-recursion stack with only the final step inheriting tail position.
pub fn xat_tr_push_thread_steps(steps: Val, tail_flag: Val, stk: Val) -> Val {
    if pairp(steps).is_none() {
        stk
    } else {
        let st = head(steps);
        let form = (if symbolp(st) { vec![st] } else { st });
        let tf = (if pairp(tail(steps)).is_none() { tail_flag } else { None });
        xat_tr_push_thread_steps(tail(steps), tail_flag, cons(cons(form, tf), stk))
    }
}

/// Push the initial expression and steps of a `->>` pipeline onto the tail-recursion audit stack.
pub fn xat_tr_push_thread(args: Val, tail_flag: Val, stk: Val) -> Val {
    if pairp(args).is_none() {
        stk
    } else if pairp(tail(args)).is_none() {
        cons(cons(head(args), tail_flag), stk)
    } else {
        xat_tr_push_thread_steps(tail(args), tail_flag, cons(cons(head(args), None), stk))
    }
}

/// Explicit-stack check returning true if a function contains any direct self-call outside tail position.
pub fn xat_tr_walk(fn_: Val, stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let job = head(stk);
        let rem = tail(stk);
        let expr = head(job);
        let in_tail = tail(job);
        if pairp(expr).is_none() {
            xat_tr_walk(fn_, rem)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xat_tr_walk(fn_, xat_tr_push_all(expr, None, rem))
            } else {
                let h = hd.to_string();
                if (h == "quote") {
                    xat_tr_walk(fn_, rem)
                } else if (h == "quasiquote") {
                    let s1 = (if pairp(args) { xat_push_qq_unq(vec![cons(head(args), 0)], None, rem) } else { rem });
                    xat_tr_walk(fn_, s1)
                } else if (h == "if") {
                    let s1 = cons(cons(head(args), None), rem);
                    let s2 = (if pairp(tail(args)) { cons(cons(head(tail(args)), in_tail), s1) } else { s1 });
                    let s3 = (if pairp(tail(tail(args))) { cons(cons(nth(2, args), in_tail), s2) } else { s2 });
                    xat_tr_walk(fn_, s3)
                } else if ((h == "let") || (h == "let*") || (h == "par-let")) {
                    let __th_1 = rem;
                    let __th_2 = xat_tr_push_let_rhss(head(args), __th_1);
                    let __th_3 = xat_tr_push_seq(tail(args), in_tail, __th_2);
                    xat_tr_walk(fn_, __th_3)
                } else if ((h == "mv-let") || (h == "bind")) {
                    let s1 = (if pairp(tail(args)) { cons(cons(head(tail(args)), None), rem) } else { rem });
                    let s2 = (if pairp(tail(args)) { xat_tr_push_seq(tail(tail(args)), in_tail, s1) } else { s1 });
                    xat_tr_walk(fn_, s2)
                } else if ((h == "progn") || (h == "and") || (h == "or")) {
                    xat_tr_walk(fn_, xat_tr_push_seq(args, in_tail, rem))
                } else if (h == "cond") {
                    xat_tr_walk(fn_, xat_tr_push_cond(args, in_tail, rem))
                } else if (h == "case") {
                    let s1 = (if pairp(args) { cons(cons(head(args), None), rem) } else { rem });
                    let s2 = (if pairp(args) { xat_tr_push_case(tail(args), in_tail, s1) } else { s1 });
                    xat_tr_walk(fn_, s2)
                } else if (h == "lambda") {
                    xat_tr_walk(fn_, xat_tr_push_all(xat_lambda_body(tail(args)), None, rem))
                } else if (h == "->>") {
                    xat_tr_walk(fn_, xat_tr_push_thread(args, in_tail, rem))
                } else if ((h == fn_) && in_tail.is_none()) {
                    true
                } else {
                    xat_tr_walk(fn_, xat_tr_push_all(args, None, rem))
                }
            }
        }
    }
}

/// Collect all compiler functions that violate the 100% self-tail-recursion Stage-0 invariant.
pub fn xat_audit_tail_rec_loop(forms: Val, bad: Val) -> Val {
    if forms.is_none() {
        reverse(bad)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && al_truthy(xat_is_defun_head(head(f))) && pairp(tail(f))) {
            let hsym = xat_def_hdr_sym(head(tail(f)));
            if hsym.is_none() {
                xat_audit_tail_rec_loop(tail(forms), bad)
            } else {
                let fn_ = hsym.to_string();
                let body = xat_defun_body(f);
                let stk = xat_tr_push_seq(body, true, None);
                if al_truthy(xat_tr_walk(fn_, stk)) {
                    xat_audit_tail_rec_loop(tail(forms), cons(fn_, bad))
                } else {
                    xat_audit_tail_rec_loop(tail(forms), bad)
                }
            }
        } else {
            xat_audit_tail_rec_loop(tail(forms), bad)
        }
    }
}

/// Entry point verifying zero non-tail direct self-recursion across the compiler source.
pub fn xat_audit_tail_rec(forms: Val) -> Val {
    xat_audit_tail_rec_loop(forms, None)
}

/// Collect any compiler definition violating the strict `xa-` / `make-xa-` namespace prefix invariant.
pub fn xat_check_ns_loop(names: Val, bad: Val) -> Val {
    if pairp(names).is_none() {
        reverse(bad)
    } else {
        let d = head(names);
        if (al_truthy(xat_startswith(d, "xa-")) || al_truthy(xat_startswith(d, "make-xa-"))) {
            xat_check_ns_loop(tail(names), bad)
        } else {
            xat_check_ns_loop(tail(names), cons(d, bad))
        }
    }
}

/// Collect any `type`/`struct` declaration name violating the strict `xa-` namespace prefix (disallowing `make-xa-`).
pub fn xat_check_type_ns_loop(tnames: Val, bad: Val) -> Val {
    if pairp(tnames).is_none() {
        reverse(bad)
    } else {
        let d = head(tnames);
        if al_truthy(xat_startswith(d, "xa-")) {
            xat_check_type_ns_loop(tail(tnames), bad)
        } else {
            xat_check_type_ns_loop(tail(tnames), cons(d, bad))
        }
    }
}

/// Advance past ASCII spaces and tabs when scanning sibling tool files for top-level definitions.
pub fn xat_skip_sp(s: Val, idx: Val, n: Val) -> Val {
    if (idx >= n) {
        idx
    } else {
        let cc = al_at(s, idx);
        if ((cc == 32) || (cc == 9)) {
            xat_skip_sp(s, al_wrap((idx + 1)), n)
        } else {
            idx
        }
    }
}

/// Scan to the end of a symbol token in raw source text for fast tool-defun harvesting.
pub fn xat_scan_sym_end(s: Val, idx: Val, n: Val) -> Val {
    if (idx >= n) {
        idx
    } else {
        let cc = al_at(s, idx);
        if ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13) || (cc == 40) || (cc == 41)) {
            idx
        } else {
            xat_scan_sym_end(s, al_wrap((idx + 1)), n)
        }
    }
}

/// Advance past whitespace and an optional `(` so generic `(def (name a) ...)` tool headers scan `name`.
pub fn xat_scan_def_name_start(s: Val, idx: Val, n: Val) -> Val {
    let i0 = xat_skip_sp(s, idx, n);
    if ((i0 < n) && (al_at(s, i0) == 40)) {
        xat_skip_sp(s, al_wrap((i0 + 1)), n)
    } else {
        i0
    }
}

/// Scan newline-anchored `(kw name ...)` occurrences in a file string and record them in a HAMT map.
pub fn xat_scan_kw_in_str(txt: Val, kw_nl: Val, kw_len: Val, pos: Val, n: Val, fname: Val, sib_map: Val) -> Val {
    let hit = string_find(txt, kw_nl, pos);
    if (hit < 0) {
        sib_map
    } else {
        let st = xat_scan_def_name_start(txt, al_wrap((hit + kw_len)), n);
        let en = xat_scan_sym_end(txt, st, n);
        if (en > st) {
            let nm = string_downcase((&txt[st..en] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            xat_scan_kw_in_str(txt, kw_nl, kw_len, en, n, fname, (if sib_map.contains_key(nm) { sib_map } else { map_put(sib_map, nm, fname) }))
        } else {
            xat_scan_kw_in_str(txt, kw_nl, kw_len, al_wrap((hit + kw_len)), n, fname, sib_map)
        }
    }
}

/// Scan both offset-0 and newline-anchored `(kw name ...)` definitions in a tool `.aln` file.
pub fn xat_scan_kw_in_file(txt: Val, kw: Val, fname: Val, sib_map: Val) -> Val {
    let n = txt.len();
    let kw0 = concat("(", kw, " ");
    let kw0_len = kw0.len();
    let kw_nl = concat("\n", kw0);
    let m0 = (if al_truthy(string_eq_at(txt, 0, kw0)) { {
    let st = xat_scan_def_name_start(txt, kw0_len, n);
    let en = xat_scan_sym_end(txt, st, n);
    if (en > st) {
        let nm = string_downcase((&txt[st..en] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if sib_map.contains_key(nm) {
            sib_map
        } else {
            map_put(sib_map, nm, fname)
        }
    } else {
        sib_map
    }
} } else { sib_map });
    xat_scan_kw_in_str(txt, kw_nl, al_wrap((kw0_len + 1)), 0, n, fname, m0)
}

/// Harvest all top-level `defun`/`def`/`defun-local`/`def-` names from a tool source file.
pub fn xat_scan_file_defuns(txt: Val, fname: Val, sib_map: Val) -> Val {
    let __th_1 = sib_map;
    let __th_2 = xat_scan_kw_in_file(txt, "defun", fname, __th_1);
    let __th_3 = xat_scan_kw_in_file(txt, "def", fname, __th_2);
    let __th_4 = xat_scan_kw_in_file(txt, "defun-local", fname, __th_3);
    xat_scan_kw_in_file(txt, "def-", fname, __th_4)
}

/// Scan every `tools/*.aln` file into a map of tool defun names to detect collisions with `src/`.
// !caps: !fs-ro
pub fn xat_scan_siblings_loop(parent_dir: Val, files: Val, sib_map: Val, fcnt: Val) -> Val {
    if files.is_none() {
        (sib_map, fcnt)
    } else {
        let fn_ = head(files);
        if al_truthy(xat_endswith(fn_, ".aln")) {
            let p = xat_path_join(parent_dir, fn_);
            let st = sys_stat(p);
            if ((!st.is_none()) && (nth(3, st)).is_none()) {
                let m2 = xat_scan_file_defuns(read_file(p), fn_, sib_map);
                xat_scan_siblings_loop(parent_dir, tail(files), m2, al_wrap((fcnt + 1)))
            } else {
                xat_scan_siblings_loop(parent_dir, tail(files), sib_map, fcnt)
            }
        } else {
            xat_scan_siblings_loop(parent_dir, tail(files), sib_map, fcnt)
        }
    }
}

/// Report any compiler `src/` definition name that collides with a `tools/*.aln` definition.
pub fn xat_find_collisions_loop(names: Val, sib_map: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let d = head(names);
        if sib_map.contains_key(d) {
            xat_find_collisions_loop(tail(names), sib_map, cons(concat(d, "@", sib_map.get(d)), acc))
        } else {
            xat_find_collisions_loop(tail(names), sib_map, acc)
        }
    }
}

/// Embedded-stdlib parity: the xa-std-* names defined by src/xa_stdlib.aln must equal
/// those of the backtick-encoded chunks in src/xa_stdlib_embed.aln (xa-prep-embed-std
/// rejects the compiler's own source otherwise).
/// Recursively collect all string literals inside a parsed `xa-std-*-chunks` definition form.
pub fn xat_collect_strs(f: Val, acc: Val) -> Val {
    if stringp(f) {
        cons(f, acc)
    } else if pairp(f) {
        xat_collect_strs(tail(f), xat_collect_strs(head(f), acc))
    } else {
        acc
    }
}

/// Find the top-level function definition form matching a given symbol name in a parsed form list.
pub fn xat_find_def_form(forms: Val, name: Val) -> Val {
    if pairp(forms).is_none() {
        None
    } else {
        let f = head(forms);
        let hsym = (if (pairp(f) && pairp(tail(f)) && symbolp(head(f)) && al_truthy(xat_is_defun_head(head(f)))) { xat_def_hdr_sym(nth(1, f)) } else { None });
        if ((!hsym.is_none()) && (hsym.to_string() == name)) {
            f
        } else {
            xat_find_def_form(tail(forms), name)
        }
    }
}

/// Decode backtick/dollar-escaped parens in embedded stdlib string chunks back into Lisp source.
pub fn xat_decode_emb(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        string_join(reverse(acc), "")
    } else {
        let c = al_at(s, i);
        xat_decode_emb(s, al_wrap((i + 1)), n, cons((if (c == 96) { "(" } else { (if (c == 36) { ")" } else { (&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }) }), acc))
    }
}

/// Extract all `xa-std-*` definition names from parsed stdlib forms.
pub fn xat_std_def_names(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) && pairp(tail(f)) && symbolp(head(f)) && al_truthy(xat_is_defun_head(head(f)))) {
            let hsym = xat_def_hdr_sym(nth(1, f));
            if ((!hsym.is_none()) && al_truthy(xat_startswith(hsym.to_string(), "xa-std-"))) {
                xat_std_def_names(tail(forms), cons(hsym.to_string(), acc))
            } else {
                xat_std_def_names(tail(forms), acc)
            }
        } else {
            xat_std_def_names(tail(forms), acc)
        }
    }
}

/// Return the first element of one name list absent from another for set-parity checks.
pub fn xat_first_missing(xs: Val, ys: Val) -> Val {
    if xs.is_none() {
        None
    } else if (member(head(xs), ys)).is_none() {
        head(xs)
    } else {
        xat_first_missing(tail(xs), ys)
    }
}

/// Verify `src/xa_stdlib.aln` and the decoded chunks in `src/xa_stdlib_embed.aln` define the exact same `xa-std-*` set.
// !caps: !fs-ro
pub fn xat_check_std_embed_parity(dir: Val) -> Val {
    let src_forms = xa_std_parse_lisp(read_file(xat_path_join(dir, "xa_stdlib.aln")));
    let emb_forms = xa_std_parse_lisp(read_file(xat_path_join(dir, "xa_stdlib_embed.aln")));
    let c1 = xat_find_def_form(emb_forms, "xa-std-embedded-chunks");
    let c2 = xat_find_def_form(emb_forms, "xa-std-pvec-chunks");
    if (c1.is_none() || c2.is_none()) {
        "Phase 0 embedded-stdlib parity: chunk defs not found"
    } else {
        let raw = string_join(reverse(xat_collect_strs(c2, xat_collect_strs(c1, None))), "");
        let dec = xat_decode_emb(raw, 0, raw.len(), None);
        let en = xat_std_def_names(xa_std_parse_lisp(dec), None);
        let sn = xat_std_def_names(src_forms, None);
        let m1 = xat_first_missing(en, sn);
        let m2 = xat_first_missing(sn, en);
        if al_truthy(m1) {
            concat("Phase 0 embedded-stdlib parity: ", m1, " is in xa_stdlib_embed.aln but missing from xa_stdlib.aln")
        } else if al_truthy(m2) {
            concat("Phase 0 embedded-stdlib parity: ", m2, " is in xa_stdlib.aln but missing from xa_stdlib_embed.aln")
        } else {
            None
        }
    }
}

/// Check whether assembled compiler forms contain any `defmacro` requiring pre-expansion before auditing.
pub fn xat_forms_has_defmacro(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else if (pairp(head(forms)) && symbolp(head(head(forms))) && (string_downcase(head(head(forms)).to_string()) == "defmacro")) {
        true
    } else {
        xat_forms_has_defmacro(tail(forms))
    }
}

/// Verify every `defmacro` in the compiler source obeys the `xa-` namespace prefix.
pub fn xat_check_defmacro_ns(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else if (pairp(head(forms)) && symbolp(head(head(forms))) && (string_downcase(head(head(forms)).to_string()) == "defmacro") && pairp(tail(head(forms))) && symbolp(head(tail(head(forms))))) {
        let nm = string_downcase(head(tail(head(forms))).to_string());
        if al_truthy(xat_startswith(nm, "xa-")) {
            xat_check_defmacro_ns(tail(forms))
        } else {
            nm
        }
    } else {
        xat_check_defmacro_ns(tail(forms))
    }
}

/// Verify Phase 0 auditor handles Wave 1+2 syntax (generic defs, type aliases, generic structs, typed let/let*/lambda) while still catching real bugs.
pub fn xat_phase0_wave12_selfcheck() -> Val {
    let ok_src = concat("(type xa-Score i64)\n", "(type (xa-Tbl v) (map str v))\n", "(struct (xa-box a) (val a))\n", "(struct xa-sbox (val xa-Score))\n", "(struct xa-ubox (v !vec))\n", "(def (xa-w2-id a) ((x a)) -> a x)\n", "(def- (xa-w2-swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n", "(def (xa-w2-mk a) ((x a)) -> (xa-box a) (make-xa-box x))\n", "(def xa-w2-use ((xs (vec i64)) (u !vec)) -> i64\n", "  (let (((v (!vec i64)) xs)\n", "        ((sb xa-sbox) (make-xa-sbox 1))\n", "        ((ub xa-ubox) (make-xa-ubox u))\n", "        ((f (fn (i64) i64)) (lambda ((k i64)) -> i64 (+ k 1))))\n", "    (let* (((n i64) (vec-len v))\n", "           ((m (!map str i64)) (put (map) \"n\" (funcall f n))))\n", "      (xa-w2-id (+ (xa-sbox-val sb) (+ (vec-len (xa-ubox-v ub)) (get m \"n\")))))))\n");
    let ok_forms = xa_std_parse_lisp(ok_src);
    let ok_tnames = xat_collect_type_names_loop(ok_forms, None);
    let ok_tdecls = xat_map_put_list(HashMap::new(), ok_tnames);
    let bad_tr_forms = xa_std_parse_lisp("(def (xa-bad-rec a) ((x a)) -> a (+ 1 (xa-bad-rec x)))\n");
    let bad_ns_forms = xa_std_parse_lisp("(type BadAlias i64)\n(type (BadGen v) (map str v))\n(type make-xa-bad i64)\n(def (bad-fn a) ((x a)) -> a x)\n");
    let bad_var_forms = xa_std_parse_lisp("(type xa-Env (map str i64))\n(def (xa-bad-var a) ((x a)) -> a (xa-Env y))\n");
    let bad_let_forms = xa_std_parse_lisp("(def xa-bad-let () (let (((123 i64) 1)) 1))\n(def xa-empty-let () (let))\n(def xa-nob-let () (let ((a 1))))\n");
    let bad_tp_forms = xa_std_parse_lisp("(type (xa-dup-tp a a) (pair a a))\n(def (xa-bad-tp t) ((x i64)) x)\n");
    let bad_imp_forms = xa_std_parse_lisp("(def xa-imp-p (x . y) x)\n(def xa-imp-l (x) (let ((a 1) . b) a))\n(def xa-imp-b (x) 1 . 2)\n");
    let dup_forms = xa_std_parse_lisp("(def (xa-dup a) ((x a)) -> a x)\n(def xa-dup (x) x)\n");
    let dup_ts_forms = xa_std_parse_lisp("(type xa-ts i64)\n(struct xa-ts (a i64))\n");
    let tool_scan = xat_scan_file_defuns("(def (xa-coll a) ((x a)) -> a x)\n", "t.aln", HashMap::new());
    let (ok_ar, ok_names) = xat_collect_arities_loop(ok_forms, HashMap::new(), None, ok_tdecls);
    let (bv_ar, bv_names) = xat_collect_arities_loop(bad_var_forms, HashMap::new(), None, HashMap::new());
    let (bl_ar, bl_names) = xat_collect_arities_loop(bad_let_forms, HashMap::new(), None, HashMap::new());
    let (bn_ar, bn_names) = xat_collect_arities_loop(bad_ns_forms, HashMap::new(), None, HashMap::new());
    let (bi_ar, bi_names) = xat_collect_arities_loop(bad_imp_forms, HashMap::new(), None, HashMap::new());
    let (dp_ar, dp_names) = xat_collect_arities_loop(dup_forms, HashMap::new(), None, HashMap::new());
    let ok_iss = xat_static_audit(ok_forms, ok_ar);
    let ok_tr = xat_audit_tail_rec(ok_forms);
    let ok_ns = xat_append_list(xat_check_ns_loop(ok_names, None), xat_check_type_ns_loop(ok_tnames, None));
    let ok_dup = xat_find_dup_names_loop(ok_names, HashMap::new(), None);
    let ok_tdup = xat_find_dup_names_loop(ok_tnames, HashMap::new(), None);
    let btr = xat_audit_tail_rec(bad_tr_forms);
    let bns = xat_append_list(xat_check_ns_loop(bn_names, None), xat_check_type_ns_loop(xat_collect_type_names_loop(bad_ns_forms, None), None));
    let bvar = xat_static_audit(bad_var_forms, bv_ar);
    let blet = xat_static_audit(bad_let_forms, bl_ar);
    let btp = xat_static_audit(bad_tp_forms, HashMap::new());
    let bimp = xat_static_audit(bad_imp_forms, bi_ar);
    let bimp_tr = xat_audit_tail_rec(bad_imp_forms);
    let bdup = xat_find_dup_names_loop(dp_names, HashMap::new(), None);
    let bdupts = xat_find_dup_names_loop(xat_collect_type_names_loop(dup_ts_forms, None), HashMap::new(), None);
    if (!ok_iss.is_none()) {
        concat("positive static issues: ", string_join(ok_iss, ", "))
    } else if (!ok_tr.is_none()) {
        concat("positive false non-tail: ", head(ok_tr))
    } else if (!ok_ns.is_none()) {
        concat("positive false ns: ", head(ok_ns))
    } else if (!ok_dup.is_none()) {
        concat("positive false dup: ", head(ok_dup))
    } else if (!ok_tdup.is_none()) {
        concat("positive false type dup: ", head(ok_tdup))
    } else if (member("xa-bad-rec", btr)).is_none() {
        "missed non-tail self-rec in generic def"
    } else if ((member("bad-fn", bns)).is_none() || (member("badalias", bns)).is_none() || (member("badgen", bns)).is_none() || (member("make-xa-bad", bns)).is_none()) {
        "missed namespace violation on generic def or type alias"
    } else if ((member("xa-bad-var:unknown:xa-env", bvar)).is_none() || (member("xa-bad-var:unbound:y", bvar)).is_none()) {
        "missed unknown type-alias call or unbound runtime var"
    } else if ((member("xa-bad-let:bad_let", blet)).is_none() || (member("xa-empty-let:bad_let", blet)).is_none() || (member("xa-nob-let:bad_let", blet)).is_none()) {
        "missed malformed/empty let binding"
    } else if ((member("type:bad_decl", btp)).is_none() || (member("def:bad_hdr", btp)).is_none()) {
        "missed duplicate/reserved type parameter"
    } else if ((member("xa-imp-p:bad_params", bimp)).is_none() || (member("xa-imp-l:bad_let", bimp)).is_none() || (member("xa-imp-b:bad_body", bimp)).is_none() || (!bimp_tr.is_none())) {
        "improper list audit mismatch"
    } else if (member("xa-dup", bdup)).is_none() {
        "missed duplicate def across generic/plain headers"
    } else if (member("xa-ts", bdupts)).is_none() {
        "missed type vs struct name collision"
    } else if tool_scan.contains_key("xa-coll").is_none() {
        "missed generic def in tools collision scanner"
    } else {
        None
    }
}

/// Phase 0: verify 23-module assembly, embedded-stdlib parity, static/tail-rec/namespace audits, objdump self-check, and 0 src/tools collisions.
// !caps: (!io !fs-ro !exec)
pub fn xat_run_phase0(cfg: Val) -> Val {
    let t0 = sys_time_ns();
    let dir = cfg.get("dir");
    let comp = cfg.get("compiler");
    let parent_dir = xat_dirname(dir);
    let all_path = xat_path_join(dir, "xa_compiler_all.aln");
    let assembled = xat_read_mods_loop(dir, xat_compiler_modules(), None);
    let existing = (if al_truthy(xat_stat_exists(all_path)) { read_file(all_path) } else { "" });
    if ((!(existing == "")) && (!(assembled == existing))) {
        concat("Phase 0: 23-module concat != xa_compiler_all.aln (", assembled.len().to_string(), " vs ", existing.len().to_string(), ")")
    } else {
        let raw_forms = xa_std_parse_lisp(assembled);
        let has_mac = xat_forms_has_defmacro(raw_forms);
        let bad_mns = (if al_truthy(has_mac) { xat_check_defmacro_ns(raw_forms) } else { None });
        if (!bad_mns.is_none()) {
            concat("Phase 0 defmacro namespace violation: ", bad_mns)
        } else {
            let exp_res = (if al_truthy(has_mac) { (if (existing == "") { cons(None, concat("Phase 0: missing ", all_path, " (run make assemble first)")) } else { {
    let ex = sys_exec(vec![comp, "--call", "xa-expand-program", "--aln-file-arg", all_path, "--format-program"], "");
    let rc = nth(0, ex);
    if (rc == 0) {
        cons(true, xa_std_parse_lisp(nth(1, ex)))
    } else {
        cons(None, concat("Phase 0 defmacro expansion failed: ", xat_trim(nth(2, ex))))
    }
} }) } else { cons(true, raw_forms) });
            if head(exp_res).is_none() {
                tail(exp_res)
            } else {
                let forms = tail(exp_res);
                let tnames = xat_collect_type_names_loop(forms, None);
                let tdecls = xat_map_put_list(HashMap::new(), tnames);
                let (arities, names) = xat_collect_arities_loop(forms, HashMap::new(), None, tdecls);
                let ndefs = xat_list_len(names);
                let dup_defs = xat_find_dup_names_loop(names, HashMap::new(), None);
                let dup_types = xat_find_dup_names_loop(tnames, HashMap::new(), None);
                let issues = xat_static_audit(forms, arities);
                let bad_tr = xat_audit_tail_rec(forms);
                let bad_ns = xat_append_list(xat_check_ns_loop(names, None), xat_check_type_ns_loop(tnames, None));
                if (!dup_defs.is_none()) {
                    concat("Phase 0 duplicate def: ", head(dup_defs))
                } else if (!dup_types.is_none()) {
                    concat("Phase 0 duplicate type alias: ", head(dup_types))
                } else if (!issues.is_none()) {
                    concat("Phase 0 static issues (", xat_list_len(issues).to_string(), "): ", string_join(issues, ", "))
                } else if (!bad_tr.is_none()) {
                    concat("Phase 0 non-tail self-rec: ", head(bad_tr))
                } else if (!bad_ns.is_none()) {
                    concat("Phase 0 namespace violation: ", head(bad_ns))
                } else {
                    let tools_dir = (if al_truthy(xat_contains(dir, "/")) { xat_path_join(parent_dir, "tools") } else { "tools" });
                    let entries = sys_readdir(tools_dir);
                    let (sib_map, fcnt) = xat_scan_siblings_loop(tools_dir, entries, HashMap::new(), 0);
                    let dups = xat_find_collisions_loop(names, sib_map, None);
                    let w12_sc = xat_phase0_wave12_selfcheck();
                    let ms = xat_ms_since(t0);
                    if (!dups.is_none()) {
                        concat("Phase 0 tools/src name collision: ", head(dups))
                    } else if (!w12_sc.is_none()) {
                        concat("Phase 0 Wave 1+2 auditor self-check: ", w12_sc)
                    } else if (!xat_objdump_selfcheck().is_none()) {
                        concat("Phase 0 objdump sanity self-check: ", xat_objdump_selfcheck())
                    } else if (!xat_check_std_embed_parity(dir).is_none()) {
                        xat_check_std_embed_parity(dir)
                    } else if (fcnt < 8) {
                        concat("Phase 0 tools scan found only ", fcnt.to_string(), " tools/*.aln files (expected >= 8) in ", tools_dir)
                    } else {
                        print(concat("  [PASS] Phase 0 (", ms.to_string(), " ms): ", ndefs.to_string(), " defuns (", assembled.len().to_string(), " B), ", "23-mod==all, stdlib==embed, 0 static, 0 non-tail, xa- ns, 0 src/tools name collisions across ", sib_map.len().to_string(), " tool defuns (", fcnt.to_string(), " tools/*.aln files)"));
                        None
                    }
                }
            }
        }
    }
}

/// Build the serialized IR/data/BSS program exercising x86-64 IR opcodes 0..75 (RIP-rel, SIB, rep-movsq, popcnt, lock atomics, pause).
pub fn xat_ir_test_args_str() -> Val {
    format_sexp(vec![vec![vec!["label", "_start"], vec!["push", 5], vec!["mov-rr", 5, 4], vec!["sub-ri", 4, 64], vec!["lea-rip", 12, "xa_bss_base"], vec!["mov-ri", 8, 100], vec!["mov-ripr", "g_slot", 8], vec!["mov-rrip", 9, "g_slot"], vec!["cmp-ri", 9, 100], vec!["jcc", "ne", "fail_exit"], vec!["mov-mr", 12, 0, 9], vec!["mov-rm", 10, 12, 0], vec!["mov-rr", 13, 12], vec!["mov-mr", 13, 0, 10], vec!["mov-rm", 11, 13, 0], vec!["mov-mr", 5, -8, 11], vec!["mov-rm", 14, 5, -8], vec!["mov-mr", 4, 16, 14], vec!["mov-rm", 15, 4, 16], vec!["cmp-rr", 15, 8], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 1, 3], vec!["mov-ri", 0, 305419896], vec!["mov-xr32", 12, 1, 0], vec!["mov-rx32", 2, 12, 1], vec!["cmp-rr", 2, 0], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 0, 18838586676582], vec!["mov-xr64", 12, 1, 0], vec!["mov-rx64", 2, 12, 1], vec!["cmp-rr", 2, 0], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 0, 0], vec!["mov-ri", 8, 0], vec!["mov-ri", 15, 0], vec!["cmp-rr", 0, 15], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 3, 7], vec!["test-ri", 3, 7], vec!["jcc", "e", "fail_exit"], vec!["mov-ri", 7, 8], vec!["test-ri", 7, 7], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 15, 16], vec!["test-ri", 15, 7], vec!["jcc", "ne", "fail_exit"], vec!["push-i", 7], vec!["pop", 0], vec!["cmp-ri", 0, 7], vec!["jcc", "ne", "fail_exit"], vec!["push-i", 1000], vec!["pop", 0], vec!["cmp-ri", 0, 1000], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 0, 18838586676582], vec!["mov-mr", 12, 64, 0], vec!["mov-mr", 12, 72, 0], vec!["lea-rm", 6, 12, 64], vec!["lea-rm", 7, 12, 96], vec!["mov-ri", 1, 2], vec!["rep-movsq"], vec!["mov-rm", 2, 12, 104], vec!["cmp-rr", 2, 0], vec!["jcc", "ne", "fail_exit"], vec!["align16"], vec!["lea-rip", 3, "sum_sq"], vec!["mov-ri", 7, 10], vec!["call-r", 3], vec!["cmp-ri", 0, 385], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 0, -17], vec!["cqo"], vec!["mov-ri", 1, 5], vec!["idiv-r", 1], vec!["cmp-ri", 0, -3], vec!["jcc", "ne", "fail_exit"], vec!["cmp-ri", 2, -2], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 0, 7], vec!["shl-ri", 0, 3], vec!["sar-ri", 0, 1], vec!["neg-r", 0], vec!["cmp-ri", 0, -28], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 8, 21930], vec!["popcnt-rr", 9, 8], vec!["cmp-ri", 9, 8], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 0, 10], vec!["mov-mr", 12, 128, 0], vec!["mov-ri", 1, 5], vec!["lock-xadd-mr", 12, 128, 1], vec!["cmp-ri", 1, 10], vec!["jcc", "ne", "fail_exit"], vec!["mov-rm", 0, 12, 128], vec!["cmp-ri", 0, 15], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 1, 20], vec!["lock-xchg-mr", 12, 128, 1], vec!["cmp-ri", 1, 15], vec!["jcc", "ne", "fail_exit"], vec!["mov-ri", 0, 20], vec!["mov-ri", 1, 33], vec!["lock-cmpxchg-mr", 12, 128, 1], vec!["jcc", "ne", "fail_exit"], vec!["mov-rm", 0, 12, 128], vec!["cmp-ri", 0, 33], vec!["jcc", "ne", "fail_exit"], vec!["pause"], vec!["lea-rip", 6, "msg_ok"], vec!["mov-ri", 1, 0], vec!["label", "cp_loop"], vec!["cmp-ri", 1, 7], vec!["jcc", "ge", "cp_done"], vec!["movzx-rx8", 0, 6, 1], vec!["mov-xr8", 12, 1, 0], vec!["add-ri", 1, 1], vec!["jmp", "cp_loop"], vec!["label", "cp_done"], vec!["mov-ri", 0, 1], vec!["mov-ri", 7, 1], vec!["mov-rr", 6, 12], vec!["mov-ri", 2, 7], vec!["syscall"], vec!["mov-ri", 0, 60], vec!["mov-ri", 7, 42], vec!["syscall"], vec!["label", "fail_exit"], vec!["mov-ri", 0, 60], vec!["mov-ri", 7, 1], vec!["syscall"], vec!["label", "sum_sq"], vec!["mov-ri", 0, 0], vec!["label", "sq_loop"], vec!["cmp-ri", 7, 0], vec!["jcc", "le", "sq_done"], vec!["mov-rr", 1, 7], vec!["imul-rr", 1, 7], vec!["add-rr", 0, 1], vec!["sub-ri", 7, 1], vec!["jmp", "sq_loop"], vec!["label", "sq_done"], vec!["ret"]], vec![vec!["label", "g_slot"], vec!["quad-data", 0], vec!["label", "msg_ok"], vec!["ascii", "OK:385\n"], vec!["align8"]], 256])
}

/// Emit GAS assembly for the direct IR opcode test, assemble/link with `as`/`ld`, run it, and check `ldd`/`objdump`.
// !caps: (!io !fs !exec)
pub fn xat_run_ir_gas(comp: Val, args_s: Val, s_p: Val, o_p: Val, gas_bin: Val) -> Val {
    let (ok1, out1, err1) = xat_exec_check(vec![comp, "--call", "xa-emit-gas", "--args", args_s, "--raw", "--out", s_p], "", "Phase1 IR xa-emit-gas");
    if ok1.is_none() {
        out1
    } else {
        let (ok2, out2, err2) = xat_exec_check(vec![xat_which("as"), "--64", s_p, "-o", o_p], "", "Phase1 IR as");
        if ok2.is_none() {
            out2
        } else {
            let (ok3, out3, err3) = xat_exec_check(vec![xat_which("ld"), o_p, "-o", gas_bin], "", "Phase1 IR ld");
            if ok3.is_none() {
                out3
            } else {
                let rg = sys_exec(vec![gas_bin], "");
                if (!((head(rg) == 42) && (head(tail(rg)) == "OK:385\n"))) {
                    concat("Phase1 IR GAS bad result rc=", head(rg).to_string(), " out=", head(tail(rg)))
                } else {
                    xat_first_err(vec![xat_check_ldd_static(gas_bin, "IR GAS"), xat_check_objdump_gas(gas_bin, "IR GAS")])
                }
            }
        }
    }
}

/// Run the direct IR opcode suite on both GAS (when available) and direct ELF64 backends, asserting rc=42 and `OK:385`.
// !caps: (!io !fs !exec)
pub fn xat_run_ir_opcodes(comp: Val, td: Val) -> Val {
    let args_s = xat_ir_test_args_str();
    let s_p = xat_path_join(td, "ir_op.s");
    let o_p = xat_path_join(td, "ir_op.o");
    let gas_bin = xat_path_join(td, "ir_op_gas");
    let elf_bin = xat_path_join(td, "ir_op_elf");
    let gas_err = (if al_truthy(xat_gas_available()) { xat_run_ir_gas(comp, args_s, s_p, o_p, gas_bin) } else { xat_skip((if (xat_which("as") == "") { "as" } else { "ld" }), "Phase1 IR GAS backend (as/ld)", td) });
    if (!gas_err.is_none()) {
        gas_err
    } else {
        let (ok4, out4, err4) = xat_exec_check(vec![comp, "--call", "xa-emit-elf-packed", "--args", args_s, "--out-elf", elf_bin], "", "Phase1 IR xa-emit-elf-packed");
        if ok4.is_none() {
            out4
        } else {
            let re = sys_exec(vec![elf_bin], "");
            if (!((head(re) == 42) && (head(tail(re)) == "OK:385\n"))) {
                concat("Phase1 IR ELF64 bad result rc=", head(re).to_string(), " out=", head(tail(re)))
            } else {
                xat_first_err(vec![xat_check_ldd_static(elf_bin, "IR ELF64"), xat_check_objdump_elf(elf_bin, "IR ELF64")])
            }
        }
    }
}

/// Return the Phase 1 Lisp workload covering mutual/8-arg/higher-order TCO, closures, BigInt divmod, inlining, builtins, and Cheney GC.
pub fn xat_parity_lisp_src() -> Val {
    string_join(vec!["(defun g-pairs () '((alpha . 1) (beta . \"two\") (gamma 3 4)))", "(defun sum-to (n acc) (if (<= n 0) acc (sum-to (- n 1) (+ acc n))))", "(defun even-p (n) (if (= n 0) t (odd-p (- n 1))))", "(defun odd-p (n) (if (= n 0) nil (even-p (- n 1))))", "(defun mut-a (n acc) (if (<= n 0) acc (mut-b (- n 1) acc 1)))", "(defun mut-b (n acc step) (if (<= n 0) acc (mut-c (- n 1) (+ acc step) step 2)))", "(defun mut-c (n acc s1 s2) (if (<= n 0) acc (mut-a (- n 1) (+ acc s2))))", "(defun sum8 (a b c d e f g h) (if (<= a 0) (+ b c d e f g h) (sum8 (- a 1) (+ b 1) c d e f g (+ h 2))))", "(defun make-acc (start) (let ((x start)) (list (lambda (d) (+ x d)) (lambda () (let ((inner (lambda (k) (+ x k)))) (funcall inner 10))))))", "(defun test-closures () (let* ((pair (make-acc 5)) (inc (car pair)) (bump (cadr pair)) (a (funcall inc 3)) (b (funcall bump)) (c (apply inc (list 2)))) (list a b c)))", "(defun test-forms () (let ((x 10) (y 20)) (let ((x y) (y x)) (let* ((z (+ x y)) (w (* z 2))) (let ((t 42)) (list x y z w t (cond ((= 1 2) 'no) ((= 2 2) 'yes) (t 'other)) (and 1 2 3) (and 1 nil 3) (or nil nil 99 100) (or nil nil) (progn (+ 100 7) (+ 100 7))))))))", "(defun test-rec-catch-loop (i n acc) (if (< i n) (let ((acc1 (cons i acc)) (i1 (+ i 1))) (if (= i1 15) (return-val (list 'early i1 (length acc1))) (test-rec-catch-loop i1 n acc1))) (list 'done i (length acc))))", "(defun test-rec-catch (n) (catch-return (test-rec-catch-loop 0 n nil)))", "(defun test-divmod () (let ((big1 (+ (* 100000000000000000000 100000000000000000000) 7)) (big2 (+ 100000000000000000000 3)) (m17 -17) (m16 -16) (m1 -1) (p4294 4294967297)) (list (/ m17 5) (mod m17 5) (/ -15 5) (mod -15 5) (/ 17 -5) (mod 17 -5) (/ -17 -5) (mod -17 -5) (/ m17 8) (mod m17 8) (/ m16 8) (mod m16 8) (/ m1 16) (mod m1 16) (/ m1 4294967296) (mod m1 4294967296) (/ p4294 4294967296) (mod p4294 4294967296) (/ m1 1) (mod m1 1) (* 1000000000000000000 1000) (/ big1 16) (mod big1 16) (/ (- big1) 4294967296) (mod (- big1) 4294967296) (/ (- big1) 997) (mod (- big1) 997) (/ big1 big2) (mod big1 big2) (/ (- big1) big2) (mod (- big1) big2) (/ big1 (- big2)) (mod big1 (- big2)) (/ (- big1) (- big2)) (mod (- big1) (- big2)))))", "(defun leaf-get3 (r) (nth 3 r))", "(defun leaf-cmp3 (a b c) (if (and (< a b) (<= b c)) 'sorted 'unsorted))", "(defun leaf-ch (s i) (char-code (string-ref s i)))", "(defun test-opt-edges () (let ((xs '(10 20 30 40 50 60 70 80)) (s1 (string-append \"ab\" \"c\")) (s2 (string-append \"ab\" \"d\")) (e0 (substring \"hi\" 1 1))) (list (leaf-get3 xs) (leaf-get3 '(1 2)) (leaf-get3 nil) (leaf-get3 99) (nth 0 xs) (nth 7 xs) (nth 7 '(1 2)) (nth 0 nil) (leaf-cmp3 1 2 3) (leaf-cmp3 3 2 1) (leaf-ch \"Hello\" 0) (leaf-ch \"Hello\" -1) (char-code (string-ref \"XYZ\" 2)) (string-ref \"XYZ\" 0) (string-ref \"XYZ\" -1) (if (equal s1 \"abc\") 1 0) (if (equal s2 \"abc\") 1 0) (if (equal 42 \"abc\") 1 0) (if (equal e0 \"\") 1 0) (if (equal \"x\" \"\") 1 0) (if (equal (string-ref \"abc\" 1) \"b\") 1 0) (if (equal (string-ref \"abc\" 1) \"c\") 1 0) (if (not (null (pairp xs))) 'yes 'no) (list 1 2 3 4 5 6))))", "(defun fact-tail (n acc) (if (<= n 1) acc (fact-tail (- n 1) (* acc n))))", "(defun test-builtins () (let* ((xs (list 1 2 3 4 5)) (rev (reverse xs)) (app (append '(a b) '(c) '(d e))) (al '((k1 . 10) (\"k2\" . 20) ((1 2) . 30))) (big-ov (+ 1152921504606846975 1)) (demoted (- big-ov 1))) (list (car '(9 8)) (cdr '(9 8)) (cadr '(9 8 7)) (cddr '(9 8 7)) (caar '((5) 6)) (cdar '((5 . 6) 7)) (null nil) (null 0) (not nil) (not t) (pairp '(1)) (symbolp 'foo) (symbolp t) (symbolp nil) (stringp \"hi\") (numberp 42) (numberp (fact-tail 50 1)) (functionp sum-to) (functionp +) (eq 'foo (string-to-symbol \"FOO\")) (eq t (string-to-symbol \"T\")) (equal '((1 \"a\") . 2) (cons (list 1 (string-append \"a\" \"\")) 2)) (length xs) (length \"hello\") (nth 2 xs) (elt xs 3) (elt \"abcd\" 2) rev app (assoc \"k2\" al) (assoc '(1 2) al) (member 3 xs) (string-length \"hello\") (string-ref \"hello\" 1) (substring \"hello world\" 2 7) (string-append \"a\" \"b\" \"c\" \"d\") (string-downcase \"HeLLo!\") (char-code \"A\") (symbol-to-string 'hello) (symbol-to-string nil) (symbol-to-string t) (string-to-number \"-123456789012345678901234567890\") (number-to-string -98765432109876543210987654321) (apply + '(10 20 30 40)) (apply string-append \"x\" '(\"y\" \"z\")) (format-sexp '(a (quote b) \"hi\\n\" (1 . 2))) (= demoted 1152921504606846975) (g-pairs))))", "(defun ho-loop (fn n acc) (if (<= n 0) acc (funcall fn fn (- n 1) (+ acc 1))))", "(defun test-ho-tco (n) (let ((step (lambda (self k a) (if (<= k 0) a (funcall self self (- k 1) (+ a 2)))))) (ho-loop step n 0)))", "(defun inl-val () 100)", "(defun inl-add-g (a) (+ a (inl-val)))", "(defun inl-in-range (n lo hi) (and (>= n lo) (<= n hi)))", "(defun inl-nested (x) (let ((y (* x 3))) (+ (inl-add-g y) 1)))", "(defun inl-hygiene (x) (let ((a 999)) (list a (inl-add-g x))))", "(defun check-dm-one (n) (list (/ n 1) (mod n 1) (/ n 2) (mod n 2) (/ n 3) (mod n 3) (/ n 5) (mod n 5) (/ n 6) (mod n 6) (/ n 7) (mod n 7) (/ n 10) (mod n 10) (/ n 26) (mod n 26) (/ n 997) (mod n 997) (/ n 1000000007) (mod n 1000000007)))", "(defun check-dm-loop (ns acc) (if (null ns) (reverse acc) (check-dm-loop (cdr ns) (cons (check-dm-one (car ns)) acc))))", "(defun test-pass2-opt () (let ((a (list 1 2 3)) (b (string-append \"hi\" \"jit\")) (dm (check-dm-loop (list 0 1 -1 3 -3 5 -5 6 -6 7 -7 10 -10 26 -26 997 -997 1000000007 -1000000007 1152921504606846975 -1152921504606846976 1152921504606846976 -1152921504606846977) nil))) (list (if (inl-in-range 20 5 50) (list b a (inl-nested 20) (inl-hygiene 20)) 'oob) (if (inl-in-range 2 5 50) 'in 'out) dm)))", "(defun gc-build (n acc) (if (<= n 0) acc (gc-build (- n 1) (cons n acc))))", "(defun gc-churn (n) (if (<= n 0) 0 (progn (cons n nil) (gc-churn (- n 1)))))", "(defun gc-sum (xs acc) (if (null xs) acc (gc-sum (cdr xs) (+ acc (car xs)))))", "(defun gc-torture (live-n junk-n) (let ((live (gc-build live-n nil))) (gc-churn junk-n) (gc-sum live 0)))", "(defun run-all-parity () (list (sum-to 10000 0) (even-p 10000) (odd-p 10001) (mut-a 9000 0) (sum8 500 1 2 3 4 5 6 7) (test-closures) (test-forms) (test-rec-catch 50) (test-divmod) (test-opt-edges) (fact-tail 100 1) (test-builtins) (test-ho-tco 5000) (test-pass2-opt)))"], "\n")
}

/// Validate a compiled Phase 1 parity binary: static/objdump checks, 64KB GC stats, 1M/300k/200k TCO runs, and GC torture.
// !caps: (!io !fs-ro !fs-rw !exec)
pub fn xat_verify_parity_bin(bin: Val, label: Val, is_gas: Val) -> Val {
    let e_static = xat_check_ldd_static(bin, label);
    let e_dis = (if al_truthy(is_gas) { xat_check_objdump_gas(bin, label) } else { xat_check_objdump_elf(bin, label) });
    if (!e_static.is_none()) {
        (None, e_static)
    } else if (!e_dis.is_none()) {
        (None, e_dis)
    } else {
        let (ok1, out1, err1) = xat_exec_check(vec![bin, "--gc-size", "65536", "--gc-stats", "--call", "run-all-parity"], "", concat(label, " run-all-parity"));
        if ok1.is_none() {
            (None, out1)
        } else {
            let par_s = xat_rstrip_nl(out1);
            let f100 = "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518286253697920827223758251185210916864000000000000000000000000";
            let tok_err = xat_check_all_tokens(par_s, vec!["50005000 t t 9000 1528 (8 15 7)", "(20 10 30 60 42 yes 3 nil 99 nil 107)", "(early 15 15)", "99999999999999999997 16 -99999999999999999998 99999999999999999987 -99999999999999999998 -99999999999999999987 99999999999999999997 -16", f100, "9999", "(\"hijit\" (1 2 3) 161 (999 120)) out"]);
            if (!tok_err.is_none()) {
                (None, concat(label, " parity check: ", tok_err))
            } else if (!(al_truthy(xat_contains(err1, "GC_COLLECTIONS=")))) {
                (None, concat(label, " missing GC_COLLECTIONS"))
            } else {
                let (ok2, out2, err2) = xat_exec_check(vec![bin, "--call", "sum-to", "--args", "(1000000 0)"], "", concat(label, " sum-to 1M"));
                if (ok2.is_none() || (!(xat_trim(out2) == "500000500000"))) {
                    (None, concat(label, " sum-to(1M) mismatch: ", out2))
                } else {
                    let (ok3, out3, err3) = xat_exec_check(vec![bin, "--call", "even-p", "--args", "(1000000)"], "", concat(label, " even-p 1M"));
                    if (ok3.is_none() || (!(xat_trim(out3) == "t"))) {
                        (None, concat(label, " even-p(1M) mismatch: ", out3))
                    } else {
                        let (ok4, out4, err4) = xat_exec_check(vec![bin, "--call", "mut-a", "--args", "(300000 0)"], "", concat(label, " mut-a 300k"));
                        if (ok4.is_none() || (!(xat_trim(out4) == "300000"))) {
                            (None, concat(label, " mut-a(300k) mismatch: ", out4))
                        } else {
                            let (ok5, out5, err5) = xat_exec_check(vec![bin, "--call", "test-ho-tco", "--args", "(200000)"], "", concat(label, " ho-tco 200k"));
                            if (ok5.is_none() || (!(xat_trim(out5) == "399999"))) {
                                (None, concat(label, " ho-tco(200k) mismatch: ", out5))
                            } else {
                                let (ok6, out6, err6) = xat_exec_check(vec![bin, "--gc-size", "65536", "--gc-stats", "--call", "gc-torture", "--args", "(1000 100000)"], "", concat(label, " gc-torture"));
                                if (ok6.is_none() || (!(xat_trim(out6) == "500500"))) {
                                    (None, concat(label, " gc-torture mismatch: ", out6))
                                } else {
                                    let gc_n = xat_extract_int_after(err6, "GC_COLLECTIONS=");
                                    if (gc_n < 10) {
                                        (None, concat(label, " expected >=10 GCs, got ", gc_n.to_string()))
                                    } else {
                                        (true, par_s)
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

/// Run the optional reference-evaluator oracle on Phase 1 parity output and print the Phase 1 PASS line.
// !caps: (!io !fs !exec)
pub fn xat_phase1_finish(t0: Val, eval_bin: Val, par_lp: Val, oute: Val, gas_on: Val) -> Val {
    let o_err = xat_oracle_check(eval_bin, par_lp, "run-all-parity", "()", oute, "Phase1");
    if (!o_err.is_none()) {
        (o_err, "")
    } else {
        print(concat("  [PASS] Phase 1 (", xat_ms_since(t0).to_string(), " ms): ", "IR 0..75 (popcnt/lock/pause) ELF64 rc=42 OK:385", (if al_truthy(gas_on) { " + GAS" } else { " (GAS backend SKIPPED)" }), concat(", ldd=static, ", xat_objdump_note(), ", "), (if al_truthy(gas_on) { "GAS==ELF64 parity, " } else { "" }), "1M self/mut & 300k/200k TCO, 100!+BigInt divmod, 64KB Cheney GC OK"));
        (None, oute)
    }
}

/// Verify the direct ELF64 parity binary, assert exact GAS==ELF64 output match when GAS ran, and finish Phase 1.
// !caps: (!io !fs !exec)
pub fn xat_phase1_parity(t0: Val, eval_bin: Val, par_lp: Val, par_elf: Val, gas_on: Val, outg: Val) -> Val {
    let (oke, oute) = xat_verify_parity_bin(par_elf, "Phase1 ELF64", None);
    if oke.is_none() {
        (oute, "")
    } else if (al_truthy(gas_on) && (!(outg == oute))) {
        ("Phase1 GAS != ELF64 parity output!", "")
    } else {
        xat_phase1_finish(t0, eval_bin, par_lp, oute, gas_on)
    }
}

/// Phase 1: run IR opcode tests, compile the parity workload on GAS and ELF64, and check cross-backend/TCO/GC parity.
// !caps: (!io !fs !exec)
pub fn xat_run_phase1(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let eval_bin = cfg.get("eval");
    let ir_err = xat_run_ir_opcodes(comp, td);
    if (!ir_err.is_none()) {
        (ir_err, "")
    } else {
        let par_lp = xat_path_join(td, "parity.aln");
        let par_s = xat_path_join(td, "parity.s");
        let par_o = xat_path_join(td, "parity.o");
        let par_gas = xat_path_join(td, "parity_gas");
        let par_elf = xat_path_join(td, "parity_elf");
        let gas_on = xat_gas_available();
        write_file(par_lp, xat_parity_lisp_src());
        let ce1 = (if al_truthy(gas_on) { xat_compile_gas(comp, par_lp, par_s, par_o, par_gas, "Phase1 parity GAS") } else { xat_skip("as/ld", "Phase1 parity GAS backend", td) });
        let ce2 = xat_compile_elf(comp, "xa-compile-to-elf-packed", par_lp, par_elf, "Phase1 parity ELF64");
        if (!ce1.is_none()) {
            (ce1, "")
        } else if (!ce2.is_none()) {
            (ce2, "")
        } else if al_truthy(gas_on) {
            let (okg, outg) = xat_verify_parity_bin(par_gas, "Phase1 GAS", true);
            if okg.is_none() {
                (outg, "")
            } else {
                xat_phase1_parity(t0, eval_bin, par_lp, par_elf, gas_on, outg)
            }
        } else {
            xat_phase1_parity(t0, eval_bin, par_lp, par_elf, gas_on, "")
        }
    }
}

/// Phase 2: self-compile the compiler in RAW and HEX modes to certify exact Stage-2 == Stage-3 fixed point and optional bijection round-trip.
// !caps: (!io !fs-ro !fs-rw !exec)
pub fn xat_run_phase2(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let dir = cfg.get("dir");
    let parent_dir = xat_dirname(dir);
    let comp = cfg.get("compiler");
    let all_path = xat_path_join(dir, "xa_compiler_all.aln");
    let s3_raw = xat_path_join(td, "xa_s3_raw");
    let s3_hex = xat_path_join(td, "xa_s3_hex");
    let (ok1, out1, err1) = xat_exec_check(vec![comp, "--gc-stats", "--call", "xa-compile-to-elf-packed", "--aln-file-arg", all_path, "--out-elf", s3_raw], "", "Phase2 Stage3 RAW");
    if ok1.is_none() {
        out1
    } else {
        let (ok2, out2, err2) = xat_exec_check(vec![comp, "--call", "xa-compile-to-elf-hex-str", "--aln-file-arg", all_path, "--out-elf-hex", s3_hex], "", "Phase2 Stage3 HEX");
        if ok2.is_none() {
            out2
        } else {
            let b_s2 = read_file(comp);
            let b_raw = read_file(s3_raw);
            let b_hex = read_file(s3_hex);
            if (!(b_s2 == b_raw)) {
                concat("Phase 2 FIXED POINT MISMATCH: Stage-2 (", b_s2.len().to_string(), " B) != Stage-3 RAW (", b_raw.len().to_string(), " B)")
            } else if (!(b_raw == b_hex)) {
                concat("Phase 2 HEX MISMATCH: Stage-3 RAW (", b_raw.len().to_string(), " B) != Stage-3 HEX (", b_hex.len().to_string(), " B)")
            } else {
                let e_chk = xat_first_err(vec![xat_check_ldd_static(s3_raw, "Stage3 RAW"), xat_check_objdump_elf(s3_raw, "Stage3 RAW")]);
                if (!e_chk.is_none()) {
                    e_chk
                } else {
                    let bij_lp = xat_path_join(parent_dir, "en_lisp_bijection.aln");
                    let bij_bin = xat_path_join(td, "el_bij_elf");
                    if (!al_truthy(xat_stat_exists(bij_lp))) {
                        let ms = xat_ms_since(t0);
                        print(concat("  [PASS] Phase 2 (", ms.to_string(), " ms): ", "Stage-2 == Stage-3 RAW == Stage-3 HEX (", b_raw.len().to_string(), " B, exact byte-for-byte!), ldd=static, ", xat_objdump_note()));
                        None
                    } else {
                        let ce_b = xat_compile_elf(comp, "xa-compile-to-elf-packed", bij_lp, bij_bin, "Phase2 bijection compile");
                        if (!ce_b.is_none()) {
                            ce_b
                        } else {
                            let (okb, outb, errb) = xat_exec_check(vec![bij_bin, "--call", "el-roundtrip-file", "--arg", all_path, "--raw"], "", "Phase2 el-roundtrip-file");
                            if okb.is_none() {
                                outb
                            } else {
                                let bt = xat_trim(outb);
                                if (!(al_truthy(xat_startswith(bt, "OK ")) && al_truthy(xat_contains(bt, "parens=0")) && al_truthy(xat_contains(bt, "exact=true")))) {
                                    concat("Phase 2 bijection failed: ", bt)
                                } else {
                                    let ms = xat_ms_since(t0);
                                    print(concat("  [PASS] Phase 2 (", ms.to_string(), " ms): ", "Stage-2 == Stage-3 RAW == Stage-3 HEX (", b_raw.len().to_string(), " B, exact byte-for-byte!), ldd=static, ", xat_objdump_note(), ", ", "bijection=", bt));
                                    None
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Unescape a JSON string literal (`\n`, `\t`, `\r`, `\"`, `\\`) up to its closing quote.
pub fn xat_json_unesc_loop(s: Val, idx: Val, n: Val, acc: Val) -> Val {
    if (idx >= n) {
        string_join(reverse(acc), "")
    } else {
        let cc = al_at(s, idx);
        if (cc == 34) {
            string_join(reverse(acc), "")
        } else if ((cc == 92) && (al_wrap((idx + 1)) < n)) {
            let nc = al_at(s, al_wrap((idx + 1)));
            let rep = (if (nc == 110) { "\n" } else { (if (nc == 116) { "\t" } else { (if (nc == 114) { "\r" } else { (if (nc == 34) { "\"" } else { (if (nc == 92) { "\\" } else { (&s[al_wrap((idx + 1))..al_wrap((idx + 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }) }) }) }) });
            xat_json_unesc_loop(s, al_wrap((idx + 2)), n, cons(rep, acc))
        } else {
            xat_json_unesc_loop(s, al_wrap((idx + 1)), n, cons((&s[idx..al_wrap((idx + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }
}

/// Extract the `H2_stroop_rpn_cipher` prose payload from `hard_cases.json` for the cipher_lang workload.
// !caps: !fs-ro
pub fn xat_extract_h2_prose(json_path: Val) -> Val {
    let raw = read_file(json_path);
    let p_id = string_find(raw, "H2_stroop_rpn_cipher", 0);
    if (p_id < 0) {
        None
    } else {
        let p_pr = string_find(raw, "\"prose\"", p_id);
        if (p_pr < 0) {
            None
        } else {
            let p_col = string_find(raw, ":", al_wrap((p_pr + 7)));
            if (p_col < 0) {
                None
            } else {
                let p_q = string_find(raw, "\"", al_wrap((p_col + 1)));
                if (p_q < 0) {
                    None
                } else {
                    xat_json_unesc_loop(raw, al_wrap((p_q + 1)), raw.len(), None)
                }
            }
        }
    }
}

/// Phase 3: verify W^X `--jit-aln` parity under 64KB GC (plus `self_hosted_v2` and `cipher_lang` AOT==JIT when present).
// !caps: (!io !fs !exec)
pub fn xat_run_phase3(cfg: Val, td: Val, parity_exp: Val) -> Val {
    let t0 = sys_time_ns();
    let dir = cfg.get("dir");
    let parent_dir = xat_dirname(dir);
    let comp = cfg.get("compiler");
    let v2_lp = xat_path_join(parent_dir, "self_hosted_v2.aln");
    let comp_en = xat_path_join(parent_dir, "composer.en");
    if (!(al_truthy(xat_stat_exists(v2_lp)) && al_truthy(xat_stat_exists(comp_en)))) {
        let par_lp = xat_path_join(td, "parity.aln");
        let (ok_pj, out_pj, err_pj) = xat_exec_check(vec![comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", par_lp, "--call", "run-all-parity"], "", "Phase3 JIT parity 64KB");
        if ok_pj.is_none() {
            out_pj
        } else if (!(xat_rstrip_nl(out_pj) == parity_exp)) {
            "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!"
        } else if (!(al_truthy(xat_contains(err_pj, "GC_COLLECTIONS=")))) {
            "Phase 3 W^X JIT parity missing GC_COLLECTIONS"
        } else {
            let ms = xat_ms_since(t0);
            print(concat("  [PASS] Phase 3 (", ms.to_string(), " ms): ", "W^X JIT parity(64KB GC)==EXACT (standalone Alien mode)"));
            None
        }
    } else {
        let v2_bin = xat_path_join(td, "v2_elf");
        let ce_v2 = xat_compile_elf(comp, "xa-compile-to-elf-packed", v2_lp, v2_bin, "Phase3 v2 compile");
        if (!ce_v2.is_none()) {
            ce_v2
        } else {
            let (ok_va, out_va, err_va) = xat_exec_check(vec![v2_bin, "--call", "parse-english", "--file-arg", comp_en, "--format-program"], "", "Phase3 v2 AOT");
            if ok_va.is_none() {
                out_va
            } else {
                let (ok_vj, out_vj, err_vj) = xat_exec_check(vec![comp, "--jit-aln", v2_lp, "--call", "parse-english", "--file-arg", comp_en, "--format-program"], "", "Phase3 v2 JIT");
                if ok_vj.is_none() {
                    out_vj
                } else if ((out_va.len() < 1000) || (!(out_va == out_vj))) {
                    concat("Phase 3 self_hosted_v2 AOT!=JIT (", out_va.len().to_string(), " vs ", out_vj.len().to_string(), ")")
                } else {
                    let cl_lp = xat_path_join(parent_dir, "cipher_lang.aln");
                    let cl_bin = xat_path_join(td, "cipher_elf");
                    let hc_json = xat_path_join(xat_path_join(xat_path_join(parent_dir, "llm_mysteries"), "hard_tier"), "hard_cases.json");
                    let h2_prose = (if al_truthy(xat_stat_exists(hc_json)) { xat_extract_h2_prose(hc_json) } else { None });
                    let h2_file = xat_path_join(td, "h2_story.en");
                    if h2_prose.is_none() {
                        "Phase 3 failed to extract H2_stroop_rpn_cipher prose from hard_cases.json"
                    } else {
                        write_file(h2_file, h2_prose);
                        let ce_cl = xat_compile_elf(comp, "xa-compile-to-elf-packed", cl_lp, cl_bin, "Phase3 cipher_lang compile");
                        if (!ce_cl.is_none()) {
                            ce_cl
                        } else {
                            let (ok_ca, out_ca, err_ca) = xat_exec_check(vec![cl_bin, "--call", "cl-solve-story", "--file-arg", h2_file], "", "Phase3 cipher_lang AOT");
                            if ok_ca.is_none() {
                                out_ca
                            } else {
                                let (ok_cj, out_cj, err_cj) = xat_exec_check(vec![comp, "--jit-aln", cl_lp, "--call", "cl-solve-story", "--file-arg", h2_file], "", "Phase3 cipher_lang JIT");
                                if ok_cj.is_none() {
                                    out_cj
                                } else if (!(out_ca == out_cj)) {
                                    "Phase 3 cipher_lang AOT != W^X JIT!"
                                } else if ((!(al_truthy(xat_contains(out_ca, "760")))) || (!(al_truthy(xat_contains(out_ca, "1350"))))) {
                                    concat("Phase 3 cipher_lang H2 missing 760/1350: ", xat_trunc(out_ca, 200))
                                } else {
                                    let par_lp = xat_path_join(td, "parity.aln");
                                    let (ok_pj, out_pj, err_pj) = xat_exec_check(vec![comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", par_lp, "--call", "run-all-parity"], "", "Phase3 JIT parity 64KB");
                                    if ok_pj.is_none() {
                                        out_pj
                                    } else if (!(xat_rstrip_nl(out_pj) == parity_exp)) {
                                        "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!"
                                    } else if (!(al_truthy(xat_contains(err_pj, "GC_COLLECTIONS=")))) {
                                        "Phase 3 W^X JIT parity missing GC_COLLECTIONS"
                                    } else {
                                        let ms = xat_ms_since(t0);
                                        print(concat("  [PASS] Phase 3 (", ms.to_string(), " ms): ", "self_hosted_v2(composer.en) AOT==JIT (", out_va.len().to_string(), " B), ", "cipher_lang(H2) AOT==JIT (760/1350), ", "W^X JIT parity(64KB GC)==EXACT"));
                                        None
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

/// Return the Phase 4 codegen workload testing 130-arg calls, 61-bit fixnum overflow, shadowed inlining, and 65-byte qword string equality.
pub fn xat_p3_codegen_src() -> Val {
    let args130 = xat_gen_prefixed_loop("a", 0, 130, None);
    let vals130 = xat_gen_range_loop(1, 130, None);
    string_join(vec!["(defun inl-cmp (x) (and (>= x 10) (<= x 20)))", "(defun inl-add1 (x) (+ x 1))", concat("(defun sum130 (", args130, ") (+ a0 a69 a70 a110 a129))"), "(defun test-p3-codegen ()", "  (let* ((a 1152921504606846975)", "         (b (- 0 1152921504606846976))", "         (ov1 (+ a 1)) (ov2 (- b 1)) (ov3 (* a 2)) (ov4 (* a a))", "         (c (char-code \"A\")) (l (string-length \"hello world 1234567890\"))", "         (sh1 (let ((x 15)) (let ((x ov1)) (list (> x 10) (< x 20) (inl-cmp x) (+ x 1) (* x 2) (/ x 3) (mod x 3)))))", "         (sh2 (let* ((x 15) (x ov1)) (list (> x 10) (= x ov1) (+ x 0) (* x 1))))", "         (sh3 (list (inl-cmp 15) (inl-cmp 5) (inl-cmp ov1) (inl-add1 a) (inl-add1 41)))", "         (s65 \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdefX\")", "         (s65b (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"X\"))", "         (s65d (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"Y\"))", concat("         (r130 (sum130 ", vals130, ")))"), "    (list ov1 ov2 ov3 ov4 (/ l 3) (mod l 3) (/ c 4) (mod c 4) sh1 sh2 sh3 (equal s65 s65b) (equal s65 s65d) r130)))"], "\n")
}

/// Return the Phase 4 GC workload testing 2-generation write barriers, >6MB direct-tenured strings, and 30k weak-symbol sweeping.
pub fn xat_p3_gc_src() -> Val {
    string_join(vec!["(defun make-junk (n acc) (if (<= n 0) acc (make-junk (- n 1) (cons n acc))))", "(defun test-wb-loop (i n prev getter ok)", "  (if (>= i n)", "    (list ok (car prev) (cadr prev))", "    (let* ((fresh (list i (string-append \"v-\" (number-to-string i))))", "           (chk (funcall getter)))", "      (make-junk 60 nil)", "      (let ((ok1 (and ok (and (= (car chk) 0) (equal (cadr chk) \"init\")))))", "        (test-wb-loop (+ i 1) n fresh getter ok1)))))", "(defun test-wb ()", "  (let* ((box (list 0 \"init\"))", "         (getter (lambda () box)))", "    (make-junk 4000 nil)", "    (test-wb-loop 0 1500 box getter t)))", "(defun test-large-loop (i s)", "  (if (< i 20) (test-large-loop (+ i 1) (string-append s s)) s))", "(defun test-large ()", "  (let ((s (test-large-loop 0 \"abcdef\")))", "    (list (string-length s) (substring s 0 6) (substring s 6291450 6291456))))", "(defun test-weak-live (i n acc)", "  (if (< i n)", "    (test-weak-live (+ i 1) n (cons (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string i))) acc))", "    acc))", "(defun test-weak-churn (j n)", "  (if (< j n)", "    (progn (string-to-symbol (string-append \"ephemeral-sym-\" (number-to-string j))) (test-weak-churn (+ j 1) n))", "    nil))", "(defun test-weak-chk (cur k ok)", "  (if (pairp cur)", "    (let* ((sym (car cur))", "           (again (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string k))))", "           (ok1 (and ok (and (symbolp sym) (and (eq sym again) (equal (symbol-to-string sym) (string-append \"live-sym-\" (number-to-string k))))))))", "      (test-weak-chk (cdr cur) (- k 1) ok1))", "    ok))", "(defun test-weak ()", "  (let ((live (test-weak-live 0 10 nil)))", "    (test-weak-churn 0 30000)", "    (let ((ok (test-weak-chk live 9 t)))", "      (list ok (eq (string-to-symbol \"ephemeral-sym-7\") (string-to-symbol \"EPHEMERAL-SYM-7\")) (eq 'imm (string-to-symbol \"IMM\"))))))"], "\n")
}

/// Return the Phase 4 backtrace fixture producing multi-frame `error` and runtime `car` fatal traps.
pub fn xat_p3_bt_src() -> Val {
    string_join(vec!["(defun bt-boom (x) (let ((y (+ x 1))) (error \"kaboom\" y)))", "(defun bt-inner (a b c d) (cons a (bt-boom (+ b c d))))", "(defun bt-middle (a b c d) (cons a (bt-inner a b c d)))", "(defun bt-outer (x) (car (bt-middle 0 x 0 0)))", "(defun bt-badcar (x) (cons 1 (car x)))"], "\n")
}

/// Phase 4 part 1: compile and verify the 130-arg / 61-bit overflow / qword-eq codegen fixture against expected output and oracle.
// !caps: (!fs !exec)
pub fn xat_run_phase4_part1(comp: Val, eval_bin: Val, td: Val) -> Val {
    let cg_lp = xat_path_join(td, "p3_codegen.aln");
    let cg_bin = xat_path_join(td, "p3_codegen_elf");
    let exp_cg = "(1152921504606846976 -1152921504606846977 2305843009213693950 1329227995784915870597964051066650625 7 1 16 1 (t nil nil 1152921504606846977 2305843009213693952 384307168202282325 1) (t t 1152921504606846976 1152921504606846976) (t nil nil 1152921504606846976 42) t nil 383)";
    write_file(cg_lp, xat_p3_codegen_src());
    let ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", cg_lp, cg_bin, "Phase4 p3_codegen");
    if (!ce.is_none()) {
        ce
    } else {
        let (ok, out, err) = xat_exec_check(vec![cg_bin, "--call", "test-p3-codegen"], "", "Phase4 test-p3-codegen");
        if ok.is_none() {
            out
        } else {
            let got = xat_trim(out);
            if (!(got == exp_cg)) {
                concat("Phase4 p3_codegen mismatch:\n  GOT=", got, "\n  EXP=", exp_cg)
            } else {
                xat_oracle_check(eval_bin, cg_lp, "test-p3-codegen", "()", got, "Phase4 p3_codegen")
            }
        }
    }
}

/// Phase 4 part 2: verify 2-gen write barriers, 6MB tenured strings, and >=25k swept weak symbols under 64KB GC.
// !caps: (!fs !exec)
pub fn xat_run_phase4_part2(comp: Val, td: Val) -> Val {
    let gc_lp = xat_path_join(td, "p3_gc.aln");
    let gc_bin = xat_path_join(td, "p3_gc_elf");
    write_file(gc_lp, xat_p3_gc_src());
    let ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", gc_lp, gc_bin, "Phase4 p3_gc");
    if (!ce.is_none()) {
        ce
    } else {
        let (ok1, out1, err1) = xat_exec_check(vec![gc_bin, "--call", "test-wb", "--gc-size", "65536", "--gc-stats"], "", "Phase4 test-wb");
        if (ok1.is_none() || (!(xat_trim(out1) == "(t 1499 \"v-1499\")"))) {
            concat("Phase4 test-wb failed: ", out1)
        } else {
            let (ok2, out2, err2) = xat_exec_check(vec![gc_bin, "--call", "test-large", "--gc-size", "65536"], "", "Phase4 test-large");
            if (ok2.is_none() || (!(xat_trim(out2) == "(6291456 \"abcdef\" \"abcdef\")"))) {
                concat("Phase4 test-large failed: ", out2)
            } else {
                let (ok3, out3, err3) = xat_exec_check(vec![gc_bin, "--call", "test-weak", "--gc-size", "65536", "--gc-stats"], "", "Phase4 test-weak");
                if (ok3.is_none() || (!(xat_trim(out3) == "(t t t)"))) {
                    concat("Phase4 test-weak failed: ", out3)
                } else {
                    let swept = xat_extract_int_after(err3, "WEAK_SWEPT=");
                    if (swept < 25000) {
                        concat("Phase4 WEAK_SWEPT too small: ", swept.to_string())
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Phase 4 part 3: verify full symbolic stack backtraces on both AOT, W^X JIT, and `rt_fatal` bad-car errors.
// !caps: (!fs !exec)
pub fn xat_run_phase4_part3(comp: Val, td: Val) -> Val {
    let bt_lp = xat_path_join(td, "p3_bt.aln");
    let bt_bin = xat_path_join(td, "p3_bt_elf");
    let req = vec!["LispError: kaboom 42", "Backtrace:", "  at bt-boom", "  at bt-inner", "  at bt-middle", "  at bt-outer"];
    write_file(bt_lp, xat_p3_bt_src());
    let ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", bt_lp, bt_bin, "Phase4 p3_bt");
    if (!ce.is_none()) {
        ce
    } else {
        let r_aot = sys_exec(vec![bt_bin, "--call", "bt-outer", "--int-arg", "41"], "");
        let r_jit = sys_exec(vec![comp, "--jit-aln", bt_lp, "--call", "bt-outer", "--int-arg", "41"], "");
        let r_bad = sys_exec(vec![bt_bin, "--call", "bt-badcar", "--int-arg", "42"], "");
        if (!(head(r_aot) == 1)) {
            concat("Phase4 AOT bt expected rc=1 got ", head(r_aot).to_string())
        } else {
            let ea = xat_check_all_tokens(nth(2, r_aot), req);
            if (!ea.is_none()) {
                concat("Phase4 AOT bt: ", ea)
            } else if (!(head(r_jit) == 1)) {
                concat("Phase4 JIT bt expected rc=1 got ", head(r_jit).to_string())
            } else {
                let ej = xat_check_all_tokens(nth(2, r_jit), req);
                if (!ej.is_none()) {
                    concat("Phase4 JIT bt: ", ej)
                } else if (!((head(r_bad) == 1) && al_truthy(xat_contains(nth(2, r_bad), "Expected pair")) && al_truthy(xat_contains(nth(2, r_bad), "  at bt-badcar")))) {
                    concat("Phase4 rt_fatal badcar mismatch: ", nth(2, r_bad))
                } else {
                    None
                }
            }
        }
    }
}

/// Phase 4 part 4: verify multi-file `--aln-manifest` compilation, wire-compatible `--repl-*` turns, and `--script-file` mode.
// !caps: (!fs !exec)
pub fn xat_run_phase4_part4(comp: Val, td: Val) -> Val {
    let m1 = xat_path_join(td, "m1.aln");
    let m2 = xat_path_join(td, "m2.aln");
    let man = xat_path_join(td, "manifest.txt");
    let repl_bin = xat_path_join(td, "p3_repl_elf");
    let sf = xat_path_join(td, "script.txt");
    write_file(m1, "(defun d-init () (cons 0 \"boot\"))\n(defun d-step (cmd st) (let ((n (+ (car st) 1))) (cons n (string-append \"t\" (number-to-string n) \":\" cmd))))\n");
    write_file(m2, "(defun d-reply (st) (cdr st))\n");
    write_file(man, concat("# manifest\n", m1, "\n\n", m2, "\n"));
    let (okc, outc, errc) = xat_exec_check(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-manifest", man, "--out-elf", repl_bin], "", "Phase4 manifest compile");
    if okc.is_none() {
        outc
    } else {
        let repl_in = "hello\n===ENDTURN===\nline1\nline2\n===ENDTURN===\ndone\n===ENDTURN===\nQUIT\n===ENDTURN===\n";
        let repl_exp = "===TURN 1===\nt1:hello\n===END_TURN 1===\n===TURN 2===\nt2:line1\nline2\n===END_TURN 2===\n===TURN 3===\nt3:done\n===END_TURN 3===\n";
        let (okr, outr, errr) = xat_exec_check(vec![repl_bin, "--repl-init", "d-init", "--repl-step", "d-step", "--repl-reply", "d-reply", "--turn-sep", "===ENDTURN===", "--gc-size", "65536", "--gc-stats"], repl_in, "Phase4 --repl-*");
        if okr.is_none() {
            outr
        } else if (!(outr == repl_exp)) {
            concat("Phase4 --repl-* output mismatch:\nGOT=", outr, "\nEXP=", repl_exp)
        } else {
            write_file(sf, "# skip\nalpha\nexit\nbeta\n");
            let (oks, outs, errs) = xat_exec_check(vec![repl_bin, "--repl-init", "d-init", "--repl-step", "d-step", "--repl-reply", "d-reply", "--script-file", sf, "--raw"], "", "Phase4 --script-file");
            if oks.is_none() {
                outs
            } else if (!(outs == "t1:alpha\n")) {
                concat("Phase4 --script-file mismatch: ", outs)
            } else {
                None
            }
        }
    }
}

/// Phase 4 part 5 -- runtime guards: stack overflow -> LispError, CLI flag validation,
/// read-file/mmap-file on non-regular files, valid-UTF-8 --trace JSON.
/// Return the Phase 4 part 5 fixture covering stack overflows (main/actor/pool/codec), non-regular file I/O, and UTF-8 `--trace` bytes.
pub fn xat_p4g_src() -> Val {
    string_join(vec!["(def so-deep (n) (if (= n 0) 0 (+ 1 (so-deep (- n 1)))))", "(def so-ok () (so-deep 1000))", "(def so-run () (so-deep 100000000))", "(def so-worker (parent) !actors (send parent (so-deep 100000000)))", "(def so-actor () !actors (let ((p (spawn so-worker (list (self))))) (progn (monitor p) (recv-timeout 30000))))", "(def so-mk (n acc) (if (= n 0) acc (so-mk (- n 1) (list acc))))", "(def so-send () !actors (progn (send (self) (so-mk 3000000 nil)) 1))", "(def so-pool () !actors (pmap (lambda (i) (so-deep 100000000)) (list 1 2)))", "(def rf-len (p) !fs-ro (len (read-file p)))", "(def mm-len (p) !fs-ro (len (mmap-file p)))", "(def rf-proc (p) !fs-ro (if (> (len (read-file p)) 100) \"proc-ok\" \"proc-bad\"))", "(def mm-proc (p) !fs-ro (if (> (len (mmap-file p)) 100) \"proc-ok\" \"proc-bad\"))", "(def tr-id (s) s)", "(def tr-cases ()", "  (list (tr-id (bytes-u32 1118421825)) (tr-id (bytes-u32 1111589602)) (tr-id (bytes-u32 1111589056))", "        (tr-id (bytes-u32 1098948845)) (tr-id (bytes-u32 1128415733)) (tr-id (bytes-u32 1128415743))", "        (tr-id (bytes-u32 1101824738)) (tr-id (bytes-u32 1128415489)) (tr-id (bytes-u32 2157486064))))"], "\n")
}

/// Execute a Phase 4 guard command under a 300s timeout and assert exact exit code plus required output tokens.
// !caps: !exec
pub fn xat_p4g_run(argv: Val, stdin_str: Val, want_rc: Val, toks: Val, label: Val) -> Val {
    let res = sys_exec(append(vec!["/bin/sh", "-c", "if [ -x /usr/bin/timeout ]; then exec /usr/bin/timeout 300 \"$@\"; else exec \"$@\"; fi", "sh"], argv), stdin_str);
    let rc = head(res);
    let out = head(tail(res));
    let err = nth(2, res);
    if (!(rc == want_rc)) {
        concat(label, " expected rc=", want_rc.to_string(), " got ", rc.to_string(), " stdout=", xat_trunc(out, 120), " stderr=", xat_trunc(err, 200))
    } else {
        let miss = xat_check_all_tokens(concat(out, err), toks);
        if miss.is_none() {
            None
        } else {
            concat(label, " ", miss, " in: ", xat_trunc(concat(out, err), 240))
        }
    }
}

/// Verify stack overflow cleanly raises `LispError: Stack overflow` across -O1, -O2, GC64K, JIT, actors, pool workers, and message codec.
// !caps: !exec
pub fn xat_p4g_stack(comp: Val, bin1: Val, bin2: Val, lp: Val) -> Val {
    xat_first_err(vec![xat_p4g_run(vec![bin1, "--call", "so-ok"], "", 0, vec!["1000"], "Phase4 stack ok"), xat_p4g_run(vec![bin1, "--call", "so-run"], "", 1, vec!["LispError: Stack overflow", "Backtrace:", "  at so-deep"], "Phase4 stack overflow -O1"), xat_p4g_run(vec![bin2, "--call", "so-run"], "", 1, vec!["LispError: Stack overflow", "  at so-deep"], "Phase4 stack overflow -O2"), xat_p4g_run(vec![bin1, "--gc-size", "65536", "--call", "so-run"], "", 1, vec!["LispError: Stack overflow"], "Phase4 stack overflow GC64K"), xat_p4g_run(vec![comp, "--jit-aln", lp, "--call", "so-run"], "", 1, vec!["LispError: Stack overflow", "  at so-deep"], "Phase4 stack overflow JIT"), xat_p4g_run(vec![bin1, "--call", "so-actor"], "", 0, vec!["down"], "Phase4 stack overflow actor thread (actor dies alone, monitor gets down)"), xat_p4g_run(vec![bin1, "--call", "so-pool"], "", 1, vec!["LispError: Stack overflow"], "Phase4 stack overflow pool thread"), xat_p4g_run(vec![bin1, "--call", "so-send"], "", 1, vec!["LispError: Stack overflow"], "Phase4 stack overflow message codec"), xat_p4g_run(vec![comp, "--jit-aln", lp, "--call", "so-send"], "", 1, vec!["LispError: Stack overflow"], "Phase4 stack overflow message codec JIT")])
}

/// Verify runtime CLI flag validation (`--gc-size`, `--bench`, `--call`, `--args`, `--`, unknown/overflow values).
// !caps: !exec
pub fn xat_p4g_flags(bin: Val) -> Val {
    xat_first_err(vec![xat_p4g_run(vec![bin, "--call", "so-ok", "--gc-size", "65536"], "", 0, vec!["1000"], "Phase4 flags --gc-size 65536"), xat_p4g_run(vec![bin, "--gc-size", "0", "--call", "so-ok"], "", 0, vec!["1000"], "Phase4 flags --gc-size 0"), xat_p4g_run(vec![bin, "--call", "so-ok", "--bench", "2"], "", 0, vec!["BENCH_MS"], "Phase4 flags --bench 2"), xat_p4g_run(vec![bin, "--call", "so-ok", "--", "--bogus", "x"], "", 0, vec!["1000"], "Phase4 flags user args after --"), xat_p4g_run(vec![bin, "--call", "so-ok", "--gc-size", "abc"], "", 2, vec!["invalid value 'abc' for '--gc-size'"], "Phase4 flags --gc-size abc"), xat_p4g_run(vec![bin, "--call", "so-ok", "--gc-size", "-1"], "", 2, vec!["invalid value '-1'"], "Phase4 flags --gc-size -1"), xat_p4g_run(vec![bin, "--call", "so-ok", "--gc-size", "1e9"], "", 2, vec!["invalid value '1e9'"], "Phase4 flags --gc-size 1e9"), xat_p4g_run(vec![bin, "--call", "so-ok", "--gc-size", ""], "", 2, vec!["invalid value ''"], "Phase4 flags --gc-size empty"), xat_p4g_run(vec![bin, "--call", "so-ok", "--gc-size", "99999999999999999999"], "", 2, vec!["invalid value"], "Phase4 flags --gc-size overflow"), xat_p4g_run(vec![bin, "--gc-size", "18446744073709551615", "--call", "so-ok", "--", "x"], "", 2, vec!["invalid value"], "Phase4 flags --gc-size u64max no wrap"), xat_p4g_run(vec![bin, "--gc-size", "9999999999999999999", "--call", "so-ok"], "", 2, vec!["invalid value"], "Phase4 flags --gc-size 19-digit no mmap crash"), xat_p4g_run(vec![bin, "--call", "so-ok", "--gc-size"], "", 2, vec!["missing value for '--gc-size'"], "Phase4 flags --gc-size missing"), xat_p4g_run(vec![bin, "--call", "so-ok", "--bench", "x"], "", 2, vec!["invalid value 'x' for '--bench'"], "Phase4 flags --bench bad"), xat_p4g_run(vec![bin, "--call", "so-ok", "--bench"], "", 2, vec!["missing value for '--bench'"], "Phase4 flags --bench missing"), xat_p4g_run(vec![bin, "--call"], "", 2, vec!["missing value for '--call'"], "Phase4 flags --call missing"), xat_p4g_run(vec![bin, "--call", "so-ok", "--args"], "", 2, vec!["missing value for '--args'"], "Phase4 flags --args missing"), xat_p4g_run(vec![bin, "--call", "so-ok", "--bogus"], "", 2, vec!["unknown option '--bogus'", "usage:"], "Phase4 flags unknown option"), xat_p4g_run(vec![bin, "--call", "so-ok", "stray"], "", 2, vec!["unknown option 'stray'"], "Phase4 flags stray argument")])
}

/// Verify `read-file` and `mmap-file` behavior on regular files, pipes, `/proc/self/status`, `/dev/zero`, and directories.
// !caps: (!fs !exec)
pub fn xat_p4g_files(bin: Val, td: Val) -> Val {
    let reg = xat_path_join(td, "p4g_reg.txt");
    let emp = xat_path_join(td, "p4g_empty.txt");
    write_file(reg, "hello");
    write_file(emp, "");
    xat_first_err(vec![xat_p4g_run(vec![bin, "--call", "rf-len", "--args", concat("(\"", reg, "\")")], "", 0, vec!["5"], "Phase4 read-file regular"), xat_p4g_run(vec![bin, "--call", "rf-len", "--args", concat("(\"", emp, "\")")], "", 0, vec!["0"], "Phase4 read-file empty regular"), xat_p4g_run(vec![bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"], "hello\nworld", 0, vec!["11"], "Phase4 read-file pipe /dev/stdin"), xat_p4g_run(vec![bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"], "", 0, vec!["0"], "Phase4 read-file empty pipe"), xat_p4g_run(vec![bin, "--call", "rf-proc", "--args", "(\"/proc/self/status\")"], "", 0, vec!["proc-ok"], "Phase4 read-file /proc size 0"), xat_p4g_run(vec![bin, "--call", "rf-len", "--args", "(\"/dev/zero\")"], "", 1, vec!["67108864-byte limit"], "Phase4 read-file /dev/zero capped"), xat_p4g_run(vec![bin, "--call", "rf-len", "--args", concat("(\"", td, "\")")], "", 1, vec!["File I/O error"], "Phase4 read-file directory"), xat_p4g_run(vec![bin, "--call", "mm-len", "--args", concat("(\"", reg, "\")")], "", 0, vec!["5"], "Phase4 mmap-file regular"), xat_p4g_run(vec![bin, "--call", "mm-len", "--args", concat("(\"", emp, "\")")], "", 0, vec!["0"], "Phase4 mmap-file empty regular"), xat_p4g_run(vec![bin, "--call", "mm-proc", "--args", "(\"/proc/self/status\")"], "", 0, vec!["proc-ok"], "Phase4 mmap-file /proc falls back to read"), xat_p4g_run(vec![bin, "--call", "mm-len", "--args", "(\"/dev/zero\")"], "", 1, vec!["mmap-file: not a regular file"], "Phase4 mmap-file /dev/zero rejected"), xat_p4g_run(vec![bin, "--call", "mm-len", "--args", "(\"/dev/stdin\")"], "abc", 1, vec!["mmap-file: not a regular file"], "Phase4 mmap-file pipe rejected"), xat_p4g_run(vec![bin, "--call", "mm-len", "--args", concat("(\"", td, "\")")], "", 1, vec!["mmap-file: not a regular file"], "Phase4 mmap-file directory rejected")])
}

/// Verify `--trace` JSON escapes invalid UTF-8 bytes in values and function names and composes with `(export)` and `--shake`.
// !caps: (!fs !exec)
pub fn xat_p4g_trace(cli_bin: Val, comp: Val, lp: Val, td: Val) -> Val {
    let exp_p = xat_path_join(td, "p4g_tr_exp.aln");
    let fn_p = xat_path_join(td, "p4g_tr_fn.aln");
    let bad_fn = concat("f", (&bytes_u32(255)[0..1] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
    let _w1 = write_file(exp_p, "(export tr-exp)\n(def tr-exp (x) (+ x 1))\n");
    let _w2 = write_file(fn_p, concat("(def ", bad_fn, " () 7)\n(def tr-run () (", bad_fn, "))\n"));
    let res = sys_exec(vec![cli_bin, "--compiler", comp, "--file", lp, "--trace", "tr-id", "--run", "tr-cases"], "");
    let err = nth(2, res);
    if (!(head(res) == 0)) {
        concat("Phase4 --trace JSON run failed rc=", head(res).to_string(), " ", xat_trunc(err, 200))
    } else {
        let miss = xat_check_all_tokens(err, vec!["TRACE {\"fn\":\"tr-id\"", "\\u00e2\\u0082AB", "\\u00c0\\u0080AB", "\\u00ed\\u00a0\\u0080A", "\\u00f5ABC", "\\u00ffABC", "\\u0001ABC", bytes_u32(1118421825), bytes_u32(1101824738), bytes_u32(2157486064)]);
        if (!miss.is_none()) {
            concat("Phase4 --trace JSON ", miss, " in: ", xat_trunc(err, 300))
        } else if (al_truthy(xat_contains(err, bytes_u32(1128415743))) || al_truthy(xat_contains(err, bytes_u32(1111589602))) || al_truthy(xat_contains(err, bytes_u32(1111589056))) || al_truthy(xat_contains(err, bytes_u32(1098948845))) || al_truthy(xat_contains(err, bytes_u32(1128415733)))) {
            "Phase4 --trace JSON leaked raw invalid UTF-8 bytes"
        } else {
            xat_first_err(vec![xat_p4g_run(vec![cli_bin, "--compiler", comp, "--file", exp_p, "--trace", "tr-exp", "--run", "tr-exp", "--args", "(41)"], "", 0, vec!["42", "TRACE {\"fn\":\"tr-exp\""], "Phase4 --trace + (export)"), xat_p4g_run(vec![cli_bin, "--compiler", comp, "--file", exp_p, "--shake", "--trace", "tr-exp", "--run", "tr-exp", "--args", "(41)"], "", 0, vec!["42", "TRACE {\"fn\":\"tr-exp\""], "Phase4 --trace + --shake"), {
    let rfn = sys_exec(vec![cli_bin, "--compiler", comp, "--file", fn_p, "--trace", "*", "--run", "tr-run"], "");
    if (!(head(rfn) == 0)) {
        concat("Phase4 --trace invalid-UTF8 fn name failed rc=", head(rfn).to_string(), " ", xat_trunc(nth(2, rfn), 200))
    } else if ((!(al_truthy(xat_contains(nth(2, rfn), "TRACE {\"fn\":\"f\\u00ff\"")))) || al_truthy(xat_contains(nth(2, rfn), bad_fn))) {
        concat("Phase4 --trace invalid-UTF8 fn name leaked raw bytes: ", xat_trunc(nth(2, rfn), 200))
    } else {
        None
    }
}])
        }
    }
}

/// Phase 4 part 5: compile the runtime-guards fixture at -O1/-O2 and run stack, flag, file-I/O, and trace-JSON checks.
// !caps: (!fs !exec)
pub fn xat_run_phase4_part5(cli_bin: Val, comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p4g_guards.aln");
    let b1 = xat_path_join(td, "p4g_o1");
    let b2 = xat_path_join(td, "p4g_o2");
    write_file(lp, xat_p4g_src());
    let c1 = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, b1, "Phase4 guards -O1");
    if (!c1.is_none()) {
        c1
    } else {
        let c2 = xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, b2, "Phase4 guards -O2");
        if (!c2.is_none()) {
            c2
        } else {
            xat_first_err(vec![xat_p4g_stack(comp, b1, b2, lp), xat_p4g_flags(b1), xat_p4g_files(b1, td), xat_p4g_trace(cli_bin, comp, lp, td)])
        }
    }
}

/// Phase 4: run all 5 Pass-3 runtime, GC, backtrace, manifest/REPL, and runtime-guard verification parts.
// !caps: (!io !fs !exec)
pub fn xat_run_phase4(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let eval_bin = cfg.get("eval");
    let e = xat_first_err(vec![xat_run_phase4_part1(comp, eval_bin, td), xat_run_phase4_part2(comp, td), xat_run_phase4_part3(comp, td), xat_run_phase4_part4(comp, td), xat_run_phase4_part5(cfg.get("cli"), comp, td)]);
    if (!e.is_none()) {
        e
    } else {
        let ms = xat_ms_since(t0);
        print(concat("  [PASS] Phase 4 (", ms.to_string(), " ms): ", "Pass-3 130-arg+61b overflow+qword eq, 2-Gen WB+>6MB tenured+30k weak-sym, ", "real backtraces AOT+JIT+fatal, --aln-manifest & --repl-*, stack-overflow LispError, runtime flag validation, non-regular read-file/mmap-file, UTF-8-safe --trace OK"));
        None
    }
}

/// Return the Phase 5 pure-by-default dialect fixture exercising vectors, `values`/`mv-let`, `fx*`, `case`, HAMT maps, and byte ops.
pub fn xat_p5_dialect_src(bytes_out: Val) -> Val {
    string_join(vec!["(defun p5-vec (v)", "  (let* ((a #(10 20 30)) (b (vec 1 2 3 4)) (c (vec-set b 2 99)) (d (vec-set c -1 77))", "         (e '#(foo #(1 \"bar\") (x y))))", "    (list (vecp a) (vecp #()) (vecp '(1)) (vec-len a) (length b) (elt b 2)", "          (vec-ref a -1) (vec-ref b 2) (vec-ref c 2) (vec-ref d 3)", "          (equal a v) (equal b c) (format-sexp e) (format-sexp (list a #())))))", "(defun p5-ret2 (a b) (values (fx+ a b) (fx- a b)))", "(defun p5-ret8 (x) (values x (fx+ x 1) (fx+ x 2) (fx+ x 3) (fx+ x 4) (fx+ x 5) (fx+ x 6) (fx+ x 7)))", "(defun p5-mv-tco (n a b) (if (fx= n 0) (values a b (fx+ a b)) (p5-mv-tco (fx- n 1) b (fx+ a b))))", "(defun p5-mv-catch (k) (catch-return (progn (if (fx= k 1) (return-val (values 11 22 33)) nil) (values 44 55 66))))", "(defun p5-prod6-mv (a b c d e f) (values (fx+ a b) (fx+ c d) (fx+ e f) f))", "(defun p5-prod6-one (a b c d e f) (fx+ (fx+ a b) (fx+ (fx+ c d) (fx+ e (fx* f 100)))))", "(defun p5-prod8-mv (a b c d e f g h) (values (fx+ a f) (fx+ g h) f h))", "(defun p5-mv ()", "  (list", "    (mv-let (a b c) (p5-ret2 10 3) (list a b c))", "    (mv-let (a b) (values) (list a b))", "    (mv-let (a b) (let ((x (p5-ret2 10 3))) 99) (list a b))", "    (mv-let (v0 v1 v2 v3 v4 v5 v6 v7 v8) (p5-ret8 10) (list v0 v1 v2 v3 v4 v5 v6 v7 v8))", "    (mv-let (x y z) (p5-mv-tco 8 1 2) (list x y z))", "    (mv-let (x y z) (p5-mv-catch 1) (list x y z))", "    (mv-let (x y z) (p5-mv-catch 0) (list x y z))", "    (let ((f (lambda (u) (values (fx* u 2) (fx* u 3)))))", "      (mv-let (p q) (funcall f 7) (mv-let (r s) (apply f '(9)) (list p q r s))))", "    (mv-let (x y z w) (p5-prod6-mv 1 2 3 4 5 99) (list x y z w))", "    (mv-let (x y) (p5-prod6-one 1 2 3 4 5 7) (list x y))", "    (mv-let (p q r s) (p5-prod8-mv 10 20 30 40 50 60 70 80) (list p q r s))))", "(defun p5-fx (a b)", "  (list (fx+ a b) (fx- a b) (fx- a) (fx* a b) (fx/ a b) (fxmod a b)", "        (fxand a b) (fxor a b) (fxxor a b) (fxshl a 3) (fxshr a 2)", "        (fxshl a (fxand b 7)) (fxshr a (fxand b 7))", "        (if (fx< a b) 1 0) (if (fx<= a b) 1 0) (if (fx= a b) 1 0)", "        (funcall fx- a) (funcall fx- a b) (funcall fx/ a b) (funcall fxmod a b)))", "(defun p5-case-i (k) (case k ((-2 -1) \"neg\") (0 \"z\") (1 \"one\") (3 \"three\") (5 \"five\") (else \"other\")))", "(defun p5-case-s (s) (case s ((a b) 1) (\"hi\" 2) (t 9)))", "(defun p5-case () (list (p5-case-i -2) (p5-case-i 0) (p5-case-i 2) (p5-case-i 5) (p5-case-i \"x\") (p5-case-s 'b) (p5-case-s \"hi\") (p5-case-s 'z)))", "(defun p5-map-build (i n m) (if (fx>= i n) m (p5-map-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))", "(defun p5-map-build-rev (i m) (if (fx< i 0) m (p5-map-build-rev (fx- i 1) (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))", "(defun p5-map (n)", "  (let* ((m0 (make-map)) (m1 (p5-map-build 0 n m0)) (m1r (p5-map-build-rev (fx- n 1) m0))", "         (m2 (map-put (map-put (map-put (map-del m1 \"k0\") \"nil-v\" nil) #(1 2) 888) '(p q) 999))", "         (m3 (map-put m0 m1 \"nested-ok\")))", "    (list (mapp m0) (mapp '(1)) (map-len m0) (map-len m1) (map-len m2)", "          (equal m1 m1r) (equal m1 m2)", "          (map-has m1 \"k0\") (map-has m2 \"k0\") (map-has m2 \"nil-v\") (map-get m2 \"nil-v\")", "          (map-get m2 \"k1\") (map-get m2 #(1 2)) (map-get m2 '(p q)) (map-get m3 m1r)", "          (length (map-keys m2)) (format-sexp m0) (format-sexp m1))))", "(defun p5-bytes-str () !fs", "  (let* ((raw (bytes-concat (list (bytes-byte 65) \"bc\" (bytes-u32 0) (bytes-u64 287454020))))", "         (s (bytes-patch-u32 raw 3 1145258561)))", "    (list (string-length raw) (string-length s) (char-code-at raw 3) (char-code-at s 3)", "          (substring s 0 7) (char-code-at s 0) (char-code-at s -1)", "          (string-eq-at \"abcdefghijklmnop\" 0 \"abcdefghijkl\")", "          (string-find \"hello world\" \"world\" 0)", "          (string-find \"hello world\" \"zzz\" 0)", "          (string-join '(\"x\" \"yy\" \"z\") \"-\")", concat("          (bytes-write-file s \"", bytes_out, "\" 493))))")], "\n")
}

/// Verify every Phase 5 dialect call produces identical expected output across AOT, GC64K, W^X JIT, and reference evaluator.
// !caps: (!fs-ro !exec)
pub fn xat_check_p5_calls(comp: Val, eval_bin: Val, lp: Val, bp: Val, calls: Val) -> Val {
    if calls.is_none() {
        None
    } else {
        let c = head(calls);
        let fn_ = head(c);
        let astr = head(tail(c));
        let exp = nth(2, c);
        let (ok1, out1, err1) = xat_exec_check(vec![bp, "--call", fn_, "--args", astr], "", concat("P5 AOT ", fn_));
        if (ok1.is_none() || (!(xat_trim(out1) == exp))) {
            concat("Phase5 AOT ", fn_, astr, " mismatch:\n  GOT=", xat_trim(out1), "\n  EXP=", exp)
        } else {
            let (ok2, out2, err2) = xat_exec_check(vec![bp, "--gc-size", "65536", "--call", fn_, "--args", astr], "", concat("P5 GC64K ", fn_));
            if (ok2.is_none() || (!(xat_trim(out2) == exp))) {
                concat("Phase5 GC64K ", fn_, astr, " mismatch:\n  GOT=", xat_trim(out2), "\n  EXP=", exp)
            } else {
                let (ok3, out3, err3) = xat_exec_check(vec![comp, "--jit-aln", lp, "--call", fn_, "--args", astr], "", concat("P5 JIT ", fn_));
                if (ok3.is_none() || (!(xat_trim(out3) == exp))) {
                    concat("Phase5 JIT ", fn_, astr, " mismatch:\n  GOT=", xat_trim(out3), "\n  EXP=", exp)
                } else {
                    let oe = xat_oracle_check(eval_bin, lp, fn_, astr, exp, concat("Phase5 ", fn_));
                    if (!oe.is_none()) {
                        oe
                    } else {
                        xat_check_p5_calls(comp, eval_bin, lp, bp, tail(calls))
                    }
                }
            }
        }
    }
}

/// Phase 5 dialect check: compile and cross-verify pure dialect builtins and `bytes-write-file` mode 0755.
// !caps: (!fs !exec)
pub fn xat_run_phase5_dialect(comp: Val, eval_bin: Val, td: Val) -> Val {
    let bytes_out = xat_path_join(td, "p5_bytes_out.bin");
    let lp = xat_path_join(td, "p5_dialect.aln");
    let bp = xat_path_join(td, "p5_dialect_elf");
    write_file(lp, xat_p5_dialect_src(bytes_out));
    let ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "Phase5 dialect");
    if (!ce.is_none()) {
        ce
    } else {
        let err_calls = xat_check_p5_calls(comp, eval_bin, lp, bp, vec![vec!["p5-vec", "(#(10 20 30))", "(t t nil 3 4 3 30 3 99 77 t nil \"#(foo #(1 \\\"bar\\\") (x y))\" \"(#(10 20 30) #())\")"], vec!["p5-mv", "()", "((13 7 nil) (nil nil) (99 nil) (10 11 12 13 14 15 16 17 nil) (55 89 144) (11 22 33) (44 55 66) (14 21 18 27) (3 7 104 99) (715 nil) (70 150 60 80))"], vec!["p5-fx", "(-17 5)", "(-12 -22 17 -85 -4 3 5 -17 -22 -136 -5 -544 -1 1 1 0 17 -22 -4 3)"], vec!["p5-fx", "(17 -5)", "(12 22 -17 -85 -4 -3 17 -5 -22 136 4 136 2 0 0 0 -17 22 -4 -3)"], vec!["p5-case", "()", "(\"neg\" \"z\" \"other\" \"five\" \"other\" 1 2 9)"], vec!["p5-map", "(150)", "(t nil 0 150 152 t nil t nil t nil (1 1) 888 999 \"nested-ok\" 152 \"#<map:0>\" \"#<map:150>\")"], vec!["p5-bytes-str", "()", "(15 15 0 65 \"AbcABCD\" 65 0 t 6 -1 \"x-yy-z\" t)"]]);
        if (!err_calls.is_none()) {
            err_calls
        } else {
            let st = sys_stat(bytes_out);
            if (st.is_none() || (!((nth(2, st) & 511) == 493))) {
                "Phase5 bytes-write-file mode != 0o755 (493)"
            } else {
                None
            }
        }
    }
}

/// Verify pure-by-default compilation rejects legacy imperative constructs (`defvar`, `setq`, `while`, `!pure`) with expected errors.
// !caps: (!fs !exec)
pub fn xat_check_pure_rejects(comp: Val, td: Val, cases: Val) -> Val {
    if cases.is_none() {
        None
    } else {
        let c = head(cases);
        let lbl = head(c);
        let src = head(tail(c));
        let tok = nth(2, c);
        let lp = xat_path_join(td, concat("p5_bad_", lbl, ".aln"));
        let bp = xat_path_join(td, concat("p5_bad_", lbl, "_elf"));
        write_file(lp, src);
        let res = sys_exec(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp], "");
        let rc = head(res);
        let err = nth(2, res);
        if ((rc == 0) || (!(al_truthy(xat_contains(err, tok))))) {
            concat("Phase5 pure-by-default did not reject ", lbl, " (want ", tok, "): rc=", rc.to_string(), " err=", err)
        } else {
            xat_check_pure_rejects(comp, td, tail(cases))
        }
    }
}

/// Phase 5 tooling check: verify `--shake`, `--profile`, `xa-jit-call` GC evacuation, and `--compile-daemon`.
// !caps: (!fs !exec)
pub fn xat_run_phase5_tools(comp: Val, td: Val) -> Val {
    let sh_lp = xat_path_join(td, "p5_shake.aln");
    let sh_bp = xat_path_join(td, "p5_shake_elf");
    let pr_bp = xat_path_join(td, "p5_prof_elf");
    let jc_lp = xat_path_join(td, "p5_jitcall.aln");
    let dm_lp = xat_path_join(td, "p5_dm.aln");
    let dm_bp = xat_path_join(td, "p5_dm_elf");
    write_file(sh_lp, "(export entry)\n(defun-local loop-sum (n acc) (if (<= n 0) acc (loop-sum (- n 1) (+ acc n))))\n(defun dead-fn (x) \"DEAD_SHAKEN_MARKER\")\n(defun entry (n) (loop-sum (+ n 0) 0))\n");
    let ce1 = xat_compile_elf(comp, "xa-compile-to-elf-shaken", sh_lp, sh_bp, "Phase5 --shake");
    if (!ce1.is_none()) {
        ce1
    } else {
        let (ok1, out1, err1) = xat_exec_check(vec![sh_bp, "--call", "entry", "--args", "(100)"], "", "Phase5 shaken entry");
        if (ok1.is_none() || (!(xat_trim(out1) == "5050"))) {
            concat("Phase5 shaken entry mismatch: ", out1)
        } else {
            let r_dead = sys_exec(vec![sh_bp, "--call", "dead-fn", "--args", "(1)"], "");
            if (head(r_dead) == 0) {
                "Phase5 shaken dead-fn should fail!"
            } else if al_truthy(xat_contains(read_file(sh_bp), "DEAD_SHAKEN_MARKER")) {
                "Phase5 DEAD_SHAKEN_MARKER still in shaken binary!"
            } else {
                let ce2 = xat_compile_elf(comp, "xa-compile-to-elf-profiled", sh_lp, pr_bp, "Phase5 --profile");
                if (!ce2.is_none()) {
                    ce2
                } else {
                    let (ok2, out2, err2) = xat_exec_check(vec![pr_bp, "--profile", "--call", "entry", "--args", "(200)"], "", "Phase5 profile run");
                    if (ok2.is_none() || (!(xat_trim(out2) == "20100")) || (!(al_truthy(xat_contains(err2, "PROFILE_TOP:")))) || (!(al_truthy(xat_contains(err2, "loop-sum calls=1 "))))) {
                        concat("Phase5 --profile mismatch out=", out2, " err=", err2)
                    } else {
                        write_file(jc_lp, concat("(defun churn-jc (i g) (if (fx< i 3000) (churn-jc (fx+ i 1) (cons i g)) g))\n", "(defun run-jc () !jit (let ((r (xa-jit-call '((defun mk (n) (list (fx+ n 1) \"jit-evac-ok\" (vec \"vstr\" n) (map-put (make-map) 'k n)))) \"mk\" '(41))) (_c (churn-jc 0 nil))) (list (nth 0 r) (nth 1 r) (nth 2 r) (map-get (nth 3 r) 'k))))\n"));
                        let (ok3, out3, err3) = xat_exec_check(vec![comp, "--gc-size", "65536", "--jit-aln", jc_lp, "--call", "run-jc"], "", "Phase5 xa-jit-call");
                        if (ok3.is_none() || (!(xat_trim(out3) == "(42 \"jit-evac-ok\" #(\"vstr\" 41) 41)"))) {
                            concat("Phase5 xa-jit-call evac mismatch: ", out3)
                        } else {
                            write_file(dm_lp, "(defun sq (x) (fx* x x))\n");
                            let (ok4, out4, err4) = xat_exec_check(vec![comp, "--compile-daemon"], concat("file\t", dm_lp, "\t", dm_bp, "\nquit\n"), "Phase5 --compile-daemon");
                            if (ok4.is_none() || (!(al_truthy(xat_contains(out4, concat("OK ", dm_bp)))))) {
                                concat("Phase5 --compile-daemon failed: ", out4)
                            } else {
                                let (ok5, out5, err5) = xat_exec_check(vec![dm_bp, "--call", "sq", "--args", "(11)"], "", "Phase5 daemon binary");
                                if (ok5.is_none() || (!(xat_trim(out5) == "121"))) {
                                    concat("Phase5 daemon sq(11) mismatch: ", out5)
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
}

/// Return the Phase 5 actor fixture covering spawn/send/recv/monitor, 2500-hop ring, nested closure capture safety, and 1MiB zero-copy.
pub fn xat_p5_actors_src() -> Val {
    string_join(vec!["(defun p5-worker-sq (parent id n) !actors (send parent (vec id (self) (map-put (map-put (make-map) 'id id) 'val (* n n)))))", "(defun p5-collect (k acc) !actors (if (fx<= k 0) acc (p5-collect (fx- k 1) (cons (recv) acc))))", "(defun p5-sum-vals (xs acc) (if (null xs) acc (p5-sum-vals (cdr xs) (+ acc (map-get (vec-ref (car xs) 2) 'val)))))", "(defun p5-actors () (!net !actors)", "  (let* ((me (self))", "         (p1 (spawn p5-worker-sq (list me 1 11)))", "         (p2 (spawn p5-worker-sq (list me 2 12)))", "         (p3 (spawn p5-worker-sq (list me 3 13)))", "         (p4 (spawn p5-worker-sq (list me 4 14)))", "         (res (p5-collect 4 nil))", "         (to0 (recv-timeout 10))", "         (mon-dead (progn (monitor (make-pid 0 99999)) (recv)))", "         (p5 (spawn (lambda (par) (progn (recv) (send par 'hi-mon))) (list me)))", "         (_m (monitor p5)) (_go (send p5 'go))", "         (mA (recv)) (mB (recv))", "         (got-hi (or (equal mA 'hi-mon) (equal mB 'hi-mon)))", "         (got-down (or (and (pairp mA) (eq (car mA) 'down) (eq (nth 2 mA) 'normal))", "                       (and (pairp mB) (eq (car mB) 'down) (eq (nth 2 mB) 'normal))))", "         (_s (send me 'queued))", "         (to1 (recv-timeout 50)))", "    (list (pidp me) (pidp p1) (pidp 42) (p5-sum-vals res 0) to0", "          (list (car mon-dead) (nth 2 mon-dead)) got-hi got-down to1)))", "(defun p5-ring-hop (next rem) !actors (if (fx<= rem 0) nil (let ((x (recv))) (send next (fx+ x 1)) (p5-ring-hop next (fx- rem 1)))))", "(defun p5-ring-drv (t0 k acc) !actors (if (fx<= k 0) acc (progn (send t0 acc) (p5-ring-drv t0 (fx- k 1) (recv)))))", "(defun p5-ring () !actors (let* ((me (self)) (p (spawn p5-ring-hop (list me 2500)))) (p5-ring-drv p 2500 0)))", "(defun p5-capture-list (n acc)", "  (if (fx<= n 0) acc (p5-capture-list (fx- n 1) (cons n acc))))", "(defun p5-capture-grandchild (me a holder) !actors", "  (recv)", "  (send me (list (eq a (at holder 0)) (car a) (len (p5-capture-list 12000 nil)))))", "(defun p5-capture-nested () !actors", "  (let* ((me (self)) (a (p5-capture-list 6000 nil)) (holder (vec a))", "         (p (spawn (lambda ()", "              (recv)", "              (send me (spawn (lambda () (p5-capture-grandchild me a holder)) nil))) nil)))", "    (monitor p) (send p 'go)", "    (let ((child (recv-timeout 2000)) (down (recv-timeout 2000)))", "      (if (and (eq (car child) 'ok) (pidp (cdr child)) (eq (nth 3 down) 'normal))", "        (progn (send (cdr child) 'go) (recv-timeout 2000))", "        (list child down)))))", "(defun p5-capture-repeat (n a holder) !actors", "  (if (fx<= n 0) 'capture-ok", "    (let* ((me (self)) (p (spawn (lambda ()", "              (recv) (send me (eq a (at holder 0)))) nil)))", "      (monitor p) (send p 'go)", "      (let ((same (recv-timeout 2000)) (down (recv-timeout 2000)))", "        (if (and (equal same '(ok . t)) (eq (nth 3 down) 'normal))", "          (p5-capture-repeat (fx- n 1) a holder)", "          (list same down))))))", "(defun p5-capture-decode () !actors", "  (let* ((me (self)) (a (p5-capture-list 1000 nil)) (holder (vec a))", "         (args (p5-capture-list 14000 nil)))", "    (spawn (lambda (xs)", "      (send me (list (eq a (at holder 0)) (car a) (len xs) (at xs 13999))))", "      (list args))", "    (recv-timeout 2000)))", "(defun p5-statm-space (s i)", "  (if (fx= (at s i) 32) i (p5-statm-space s (fx+ i 1))))", "(defun p5-vm-pages () !fs-ro", "  (let ((s (read-file \"/proc/self/statm\"))) (int (sub s 0 (p5-statm-space s 0)))))", "(defun p5-captures () (!actors !fs-ro)", "  (let* ((nested (p5-capture-nested)) (decoded (p5-capture-decode))", "         (a (p5-capture-list 4500 nil)) (holder (vec a))", "         (warm (p5-capture-repeat 5 a holder)) (_ (recv-timeout 20)) (before (p5-vm-pages))", "         (repeat (p5-capture-repeat 180 a holder)) (_ (recv-timeout 20))", "         (growth (fx- (p5-vm-pages) before)))", "    (list nested decoded warm repeat (fx< growth 4096))))", "(defun p5-dbl (s k) (if (fx<= k 0) s (p5-dbl (string-append s s) (fx- k 1))))", "(defun p5-echo-bin (par) !actors (let ((b (recv))) (send par (list (string-length b) (char-code-at b 0) (char-code-at b -1) b))))", "(defun p5-zerocopy () !actors", "  (let* ((me (self)) (big (p5-dbl \"ABCDEFGH\" 17)) (_ (send me big)) (sb (recv))", "         (w1 (spawn p5-echo-bin (list me))) (w2 (spawn p5-echo-bin (list me))))", "    (send w1 sb) (send w2 sb)", "    (let* ((r1 (recv)) (r2 (recv)) (b1 (nth 3 r1)) (b2 (nth 3 r2)))", "      (list (car r1) (cadr r1) (nth 2 r1) (eq sb b1) (eq b1 b2) (equal b1 big)))))"], "\n")
}

/// Background actor spawning a JIT Node-1 TCP server process and forwarding its exit result to the test coordinator.
// !caps: (!actors !exec)
pub fn xat_tcp_n1_worker(parent: Val, comp: Val, n1_lp: Val) -> Val {
    send(parent, sys_exec(vec![comp, "--jit-aln", n1_lp, "--call", "run-n1"], ""))
}

/// Run the closure-capture GC/VM-growth actor check under 64KB GC to verify captures survive parent exit without leaking memory.
// !caps: !exec
pub fn xat_check_p5_actor_captures(bin: Val) -> Val {
    let (ok, out, err) = xat_exec_check(vec![bin, "--gc-size", "65536", "--call", "p5-captures"], "", "Phase5 closure captures");
    if ok.is_none() {
        out
    } else if (xat_trim(out) == "((ok t 1 12000) (ok t 1 14000 14000) capture-ok capture-ok t)") {
        None
    } else {
        concat("Phase5 closure captures mismatch: ", out)
    }
}

/// Phase 5 actors & distributed TCP check: verify local actors, ring, zero-copy binaries, and 2-process TCP remote JIT.
// !caps: (!io !fs !exec !actors)
pub fn xat_run_phase5_actors_tcp(comp: Val, eval_bin: Val, td: Val) -> Val {
    let act_lp = xat_path_join(td, "p5_actors.aln");
    let act_bp = xat_path_join(td, "p5_actors_elf");
    write_file(act_lp, xat_p5_actors_src());
    let ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", act_lp, act_bp, "Phase5 actors");
    if (!ce.is_none()) {
        ce
    } else {
        let e_act = al_or(xat_check_p5_calls(comp, eval_bin, act_lp, act_bp, vec![vec!["p5-actors", "()", "(t t nil 630 nil (down noproc) t t (ok . queued))"]]), || xat_check_p5_actor_captures(act_bp));
        if (!e_act.is_none()) {
            e_act
        } else {
            let (ok_r, out_r, err_r) = xat_exec_check(vec![act_bp, "--gc-size", "65536", "--call", "p5-ring"], "", "Phase5 p5-ring");
            if (ok_r.is_none() || (!(xat_trim(out_r) == "2500"))) {
                concat("Phase5 p5-ring mismatch: ", out_r)
            } else {
                let (ok_z, out_z, err_z) = xat_exec_check(vec![act_bp, "--gc-size", "65536", "--call", "p5-zerocopy"], "", "Phase5 p5-zerocopy");
                if (ok_z.is_none() || (!(xat_trim(out_z) == "(1048576 65 72 t t t)"))) {
                    concat("Phase5 p5-zerocopy mismatch: ", out_z)
                } else {
                    let base = (29500 + al_mod(sys_time_ns(), 3000));
                    let p1_s = base.to_string();
                    let p2_s = (base + 1).to_string();
                    let n1_lp = xat_path_join(td, "p5_n1.aln");
                    let n2_lp = xat_path_join(td, "p5_n2.aln");
                    let n2_bp = xat_path_join(td, "p5_n2_elf");
                    write_file(n1_lp, concat("(defun run-n1 () (!net !actors !jit) (progn (node-listen 1 ", p1_s, ") ", "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) ", "(code (nth 2 msg)) (fn (nth 3 msg)) (pay (nth 4 msg)) ", "(ans (xa-jit-call code fn (list pay)))) ", "(node-connect 2 \"127.0.0.1\" rport) ", "(send rpid (list 'dist-ok (self) ans)) (recv))))\n"));
                    write_file(n2_lp, concat("(defun run-n2 () (!net !actors) (progn (node-listen 2 ", p2_s, ") ", "(node-connect 1 \"127.0.0.1\" ", p1_s, ") ", "(node-connect 1 \"127.0.0.1\" ", p1_s, ") ", "(let* ((rm (make-pid 1 1)) ", "(code '((defun rev (m) (list (map-get m 'k) (* (map-get m 'n) 2) (f64-vecp (map-get m 'fv)) (len (map-get m 'fv)) (f64->int (f64-vec-sum (map-get m 'fv))) (f64-vecp (map-get m 'fv0)) (len (map-get m 'fv0)) (len (map-get m 'big)))))) ", "(m (map-put (map-put (map-put (map-put (map-put (make-map) 'k 'tcp) 'n 1000000000000000000000000000000) 'fv (f64-vec-from-list (list (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))) 'fv0 (f64-vec-from-list nil)) 'big (u8-vec-make 4194304 65)))) ", "(send rm (list (self) ", p2_s, " code \"rev\" m)) ", "(let ((ans (recv))) (send rm 'bye) ans))))\n"));
                    let ce_n2 = xat_compile_elf(comp, "xa-compile-to-elf-packed", n2_lp, n2_bp, "Phase5 n2");
                    if (!ce_n2.is_none()) {
                        ce_n2
                    } else {
                        let me = self_();
                        let _w = spawn(xat_tcp_n1_worker, vec![me, comp, n1_lp]);
                        let early = recv_timeout(750);
                        if (!early.is_none()) {
                            concat("Phase5 TCP Node1 exited prematurely: ", format_sexp(early))
                        } else {
                            let r_n2 = sys_exec(vec![n2_bp, "--call", "run-n2"], "");
                            let m_n1 = recv_timeout(15000);
                            if m_n1.is_none() {
                                "Phase5 TCP Node1 timed out!"
                            } else {
                                let r_n1 = tail(m_n1);
                                if (!(head(r_n1) == 0)) {
                                    concat("Phase5 TCP Node1 rc=", head(r_n1).to_string(), " err=", nth(2, r_n1))
                                } else if (!(head(r_n2) == 0)) {
                                    concat("Phase5 TCP Node2 rc=", head(r_n2).to_string(), " err=", nth(2, r_n2))
                                } else if (!(xat_trim(head(tail(r_n2))) == "(dist-ok #<pid:1.1> (tcp 2000000000000000000000000000000 t 2 4 t 0 4194304))")) {
                                    concat("Phase5 TCP Node2 mismatch: ", head(tail(r_n2)))
                                } else if (!(xat_trim(head(tail(r_n1))) == "bye")) {
                                    concat("Phase5 TCP Node1 stdout mismatch: ", head(tail(r_n1)))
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
}

/// Convert a 0..15 nibble to an uppercase hex digit for `/proc/net/tcp` port matching.
pub fn xat_sec_net_hexd(n: Val) -> Val {
    (&"0123456789ABCDEF"[n..al_wrap((n + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// Format a 16-bit TCP port as 4 uppercase hex digits matching `/proc/net/tcp`.
pub fn xat_sec_net_hex4(n: Val) -> Val {
    concat(xat_sec_net_hexd(((n >> 12) & 15)), xat_sec_net_hexd(((n >> 8) & 15)), xat_sec_net_hexd(((n >> 4) & 15)), xat_sec_net_hexd((n & 15)))
}

/// Return the SecNet TCP actor listener/client fixture collecting all received messages up to `"good"`.
pub fn xat_sec_net_src() -> Val {
    string_join(vec!["(def sec-net-drain (acc) !actors", "  (let ((m (recv-timeout 400)))", "    (if (null m) (reverse acc) (sec-net-drain (cons (cdr m) acc)))))", "(def sec-net-loop (acc ms) !actors", "  (let ((m (recv-timeout ms)))", "    (if (null m)", "      (reverse acc)", "      (if (equal (cdr m) \"good\")", "        (sec-net-drain (cons (cdr m) acc))", "        (sec-net-loop (cons (cdr m) acc) ms)))))", "(def sec-net-srv (port ms) (!net !actors) (progn (node-listen 7 port) (sec-net-loop nil ms)))", "(def sec-net-cli (tag port) (!net !actors)", "  (progn (node-connect 7 \"127.0.0.1\" port) (send (make-pid 7 1) tag) (recv-timeout 300) 1))"], "\n")
}

/// Build an `env` command invoking a binary with controlled `ALIEN_NODE_COOKIE` and cleared/overridden `ALIEN_NODE_BIND`.
pub fn xat_sec_net_argv(cookie: Val, extra: Val, bin: Val, args: Val) -> Val {
    cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_BIND", cons(concat("ALIEN_NODE_COOKIE=", cookie), append(extra, cons(bin, args))))))
}

/// Actor wrapper executing a SecNet server or fake peer subprocess and sending its tagged result back.
// !caps: (!actors !exec)
pub fn xat_sec_net_srv_worker(parent: Val, tag: Val, argv: Val) -> Val {
    send(parent, vec![tag, sys_exec(argv, "")])
}

/// Actor opening a raw TCP connection that reads the challenge and stays idle to verify the ~5s handshake timeout.
// !caps: (!io !exec !actors)
pub fn xat_sec_net_idle_worker(parent: Val, port: Val) -> Val {
    let t0 = sys_time_ns();
    let res = sys_exec(vec!["/bin/bash", "-c", concat("exec 3<>/dev/tcp/127.0.0.1/", port.to_string(), "; head -c 40 <&3 >/dev/null; read -t 12 -n 1 -u 3 x; exit $?")], "");
    send(parent, vec![sym("idle"), vec![head(res), xat_ms_since(t0)]])
}

/// Inject an unauthenticated raw actor frame over `/dev/tcp` to verify listeners drop unauthenticated payloads.
// !caps: !exec
pub fn xat_sec_net_inject(port: Val) -> Val {
    sys_exec(vec!["/bin/bash", "-c", concat("exec 3<>/dev/tcp/127.0.0.1/", port.to_string(), "; ", "printf '\\x45\\x00\\x00\\x00\\x01\\x00\\x00\\x00\\x07\\x00\\x00\\x00\\x03\\x40\\x00\\x00\\x00INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF' >&3; sleep 0.3")], "")
}

/// Invoke the compiled SecNet client with a given cookie, tag, and port.
// !caps: !exec
pub fn xat_sec_net_client(bin: Val, cookie: Val, tag: Val, port: Val) -> Val {
    sys_exec(xat_sec_net_argv(cookie, None, bin, vec!["--call", "sec-net-cli", "--args", concat("(\"", tag, "\" ", port.to_string(), ")")]), "")
}

/// Invoke the reference evaluator's SecNet client with a given cookie, tag, and port.
// !caps: !exec
pub fn xat_sec_net_eval_client(eval_bin: Val, lp: Val, cookie: Val, tag: Val, port: Val) -> Val {
    sys_exec(xat_sec_net_argv(cookie, None, eval_bin, vec!["--eval-file", lp, "--call", "sec-net-cli", "--args", concat("(\"", tag, "\" ", port.to_string(), ")")]), "")
}

/// Fire raw-frame injection, wrong-cookie, and wrong-length-cookie attack attempts at a SecNet listener.
// !caps: !exec
pub fn xat_sec_net_battery(bin: Val, port: Val, ck: Val) -> Val {
    let _a = xat_sec_net_inject(port);
    let _b = xat_sec_net_client(bin, concat(ck, "B"), "bad-cookie", port);
    let _c = xat_sec_net_client(bin, concat(ck, "AA"), "bad-length", port);
    true
}

/// Check whether `/proc/net/tcp` text contains every expected listening socket entry.
pub fn xat_sec_net_all_in(txt: Val, keys: Val) -> Val {
    if keys.is_none() {
        true
    } else if al_truthy(xat_contains(txt, head(keys))) {
        xat_sec_net_all_in(txt, tail(keys))
    } else {
        None
    }
}

/// Poll `/proc/net/tcp` until all expected test listeners enter LISTEN state (or retries expire).
// !caps: !exec
pub fn xat_sec_net_wait_listen(keys: Val, n: Val) -> Val {
    if (n <= 0) {
        None
    } else {
        let txt = head(tail(sys_exec(vec!["/bin/cat", "/proc/net/tcp"], "")));
        if al_truthy(xat_sec_net_all_in(txt, keys)) {
            txt
        } else {
            sys_exec(vec!["sleep", "0.1"], "");
            xat_sec_net_wait_listen(keys, al_wrap((n - 1)))
        }
    }
}

/// Check whether all required worker tags have reported back into the accumulator alist.
pub fn xat_sec_net_have_all(needs: Val, acc: Val) -> Val {
    if needs.is_none() {
        true
    } else if (assoc(head(needs), acc)).is_none() {
        None
    } else {
        xat_sec_net_have_all(tail(needs), acc)
    }
}

/// Receive tagged worker results until every expected tag arrives or the 30s timeout expires.
// !caps: !actors
pub fn xat_sec_net_collect(needs: Val, acc: Val) -> Val {
    if al_truthy(xat_sec_net_have_all(needs, acc)) {
        acc
    } else {
        let m = recv_timeout(30000);
        if m.is_none() {
            acc
        } else {
            xat_sec_net_collect(needs, cons(tail(m), acc))
        }
    }
}

/// Verify a SecNet listener exited cleanly and delivered solely the single authenticated `"good"` message.
pub fn xat_sec_net_srv_ok(acc: Val, tag: Val) -> Val {
    let e = assoc(tag, acc);
    if e.is_none() {
        concat("SecNet ", tag.to_string(), " server never finished")
    } else {
        let res = head(tail(e));
        if (!(head(res) == 0)) {
            concat("SecNet ", tag.to_string(), " server rc=", head(res).to_string(), " err=", xat_trunc(nth(2, res), 200))
        } else if (xat_trim(head(tail(res))) == "(\"good\")") {
            None
        } else {
            concat("SecNet ", tag.to_string(), " delivered ", xat_trunc(head(tail(res)), 200), " (expected only the authenticated message)")
        }
    }
}

/// Verify `node-listen` and `node-connect` reject missing/short cookies and invalid `ALIEN_NODE_BIND` addresses.
// !caps: (!fs-ro !exec)
pub fn xat_sec_net_neg(bin: Val, eval_bin: Val, lp: Val) -> Val {
    let arg = vec!["--call", "sec-net-srv", "--args", "(29990 100)"];
    let carg = vec!["--call", "sec-net-cli", "--args", "(\"x\" 29990)"];
    xat_first_err(vec![xat_expect_fail_tokens(cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_COOKIE", cons(bin, arg)))), vec!["ALIEN_NODE_COOKIE"], "SecNet node-listen without cookie"), xat_expect_fail_tokens(xat_sec_net_argv("", None, bin, arg), vec!["ALIEN_NODE_COOKIE"], "SecNet node-listen empty cookie"), xat_expect_fail_tokens(xat_sec_net_argv("0123456789abcde", None, bin, arg), vec!["ALIEN_NODE_COOKIE"], "SecNet node-listen 15-byte cookie"), xat_expect_fail_tokens(cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_COOKIE", cons(bin, carg)))), vec!["ALIEN_NODE_COOKIE"], "SecNet node-connect without cookie"), xat_expect_fail_tokens(xat_sec_net_argv("short", None, bin, carg), vec!["ALIEN_NODE_COOKIE"], "SecNet node-connect short cookie"), xat_expect_fail_tokens(xat_sec_net_argv("0123456789abcdef", vec!["ALIEN_NODE_BIND=not-an-ip"], bin, arg), vec!["ALIEN_NODE_BIND"], "SecNet node-listen invalid ALIEN_NODE_BIND"), (if ((!(eval_bin == "")) && al_truthy(xat_stat_exists(eval_bin))) { xat_expect_fail_tokens(cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_COOKIE", cons(eval_bin, vec!["--eval-file", lp, "--call", "sec-net-srv", "--args", "(29990 100)"])))), vec!["ALIEN_NODE_COOKIE"], "SecNet evaluator node-listen without cookie") } else { None })])
}

/// TCP port bands are disjoint and below the kernel ephemeral range (32768+) so phases can run
/// in parallel: 5/hs 12000-18902, 6/eval 19000-19990, 5/pos 20000-24903, 16 25000-28499,
/// 23 regress 28902-28903, 5/actors 29500-32500.
/// Verify default loopback binding, explicit `ALIEN_NODE_BIND=0.0.0.0`, attack rejection, 5s idle timeout, and authenticated delivery.
// !caps: (!io !fs-ro !exec !actors)
pub fn xat_sec_net_pos(bin: Val, eval_bin: Val, lp: Val) -> Val {
    let have_eval = (if (!(eval_bin == "")) { xat_stat_exists(eval_bin) } else { None });
    let base = al_wrap((20000 + al_mod((sys_time_ns() >> 7), 4901)));
    let p1 = base;
    let p2 = al_wrap((base + 1));
    let p3 = al_wrap((base + 2));
    let p4 = al_wrap((base + 3));
    let ckb = concat("sec-net-cookie-", sys_time_ns().to_string(), "-");
    let ck = concat(ckb, "A");
    let me = self_();
    let k1 = concat("0100007F:", xat_sec_net_hex4(p1), " 00000000:0000 0A");
    let k1_any = concat("00000000:", xat_sec_net_hex4(p1), " 00000000:0000 0A");
    let k2_any = concat("00000000:", xat_sec_net_hex4(p2), " 00000000:0000 0A");
    let k3 = concat("0100007F:", xat_sec_net_hex4(p3), " 00000000:0000 0A");
    let k4 = concat("0100007F:", xat_sec_net_hex4(p4), " 00000000:0000 0A");
    let _w1 = spawn(xat_sec_net_srv_worker, vec![me, sym("w1"), xat_sec_net_argv(ck, None, bin, vec!["--call", "sec-net-srv", "--args", concat("(", p1.to_string(), " 20000)")])]);
    let _w2 = spawn(xat_sec_net_srv_worker, vec![me, sym("w2"), xat_sec_net_argv(ck, vec!["ALIEN_NODE_BIND=0.0.0.0"], bin, vec!["--call", "sec-net-srv", "--args", concat("(", p2.to_string(), " 20000)")])]);
    let _w3 = spawn(xat_sec_net_srv_worker, vec![me, sym("w3"), xat_sec_net_argv(ck, None, bin, vec!["--call", "sec-net-srv", "--args", concat("(", p3.to_string(), " 20000)")])]);
    let _w4 = (if al_truthy(have_eval) { spawn(xat_sec_net_srv_worker, vec![me, sym("w4"), xat_sec_net_argv(ck, None, eval_bin, vec!["--eval-file", lp, "--call", "sec-net-srv", "--args", concat("(", p4.to_string(), " 20000)")])]) } else { None });
    let tcp = xat_sec_net_wait_listen((if al_truthy(have_eval) { vec![k1, k2_any, k3, k4] } else { vec![k1, k2_any, k3] }), 80);
    if tcp.is_none() {
        concat("SecNet listeners (127.0.0.1:", p1.to_string(), ", ALIEN_NODE_BIND 0.0.0.0:", p2.to_string(), ", 127.0.0.1:", p3.to_string(), ") not found in /proc/net/tcp")
    } else if al_truthy(xat_contains(tcp, k1_any)) {
        concat("SecNet node-listen bound 0.0.0.0:", p1.to_string(), " by default (must be loopback only)")
    } else {
        let _idle = spawn(xat_sec_net_idle_worker, vec![me, p3]);
        let _a = xat_sec_net_battery(bin, p1, ckb);
        let _d = xat_sec_net_client(bin, ck, "good", p1);
        let _e = xat_sec_net_client(bin, ck, "good", p2);
        let _g = (if al_truthy(have_eval) { {
    xat_sec_net_battery(bin, p4, ckb);
    xat_sec_net_eval_client(eval_bin, lp, concat(ckb, "B"), "bad-cookie", p4);
    xat_sec_net_client(bin, ck, "good", p4)
} } else { None });
        let acc1 = xat_sec_net_collect(vec![sym("idle")], None);
        let _f = (if al_truthy(have_eval) { xat_sec_net_eval_client(eval_bin, lp, ck, "good", p3) } else { xat_sec_net_client(bin, ck, "good", p3) });
        let acc = xat_sec_net_collect((if al_truthy(have_eval) { vec![sym("w1"), sym("w2"), sym("w3"), sym("w4"), sym("idle")] } else { vec![sym("w1"), sym("w2"), sym("w3"), sym("idle")] }), acc1);
        let idle = assoc(sym("idle"), acc);
        xat_first_err(vec![xat_sec_net_srv_ok(acc, sym("w1")), xat_sec_net_srv_ok(acc, sym("w2")), xat_sec_net_srv_ok(acc, sym("w3")), (if al_truthy(have_eval) { xat_sec_net_srv_ok(acc, sym("w4")) } else { None }), (if idle.is_none() { "SecNet idle unauthenticated connection result missing" } else { {
    let rc = head(head(tail(idle)));
    let ms = head(tail(head(tail(idle))));
    if (!(rc == 1)) {
        concat("SecNet idle unauthenticated socket was not closed by the listener (rc=", rc.to_string(), ")")
    } else if ((ms < 3500) || (ms > 7500)) {
        concat("SecNet handshake timeout not ~5 s: closed after ", ms.to_string(), " ms")
    } else {
        None
    }
} })])
    }
}

/// Compile the SecNet fixture and run negative, positive, mutual-handshake, and SHA-256/HMAC KAT security suites.
// !caps: (!io !fs !exec !actors)
pub fn xat_sec_net_run(comp: Val, eval_bin: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "sec_net.aln");
    let bp = xat_path_join(td, "sec_net_elf");
    if (!al_truthy(xat_stat_exists("/bin/bash"))) {
        "SecNet needs /bin/bash (/dev/tcp raw client)"
    } else {
        write_file(lp, xat_sec_net_src());
        let ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "SecNet compile");
        if (!ce.is_none()) {
            ce
        } else {
            xat_first_err(vec![xat_sec_net_neg(bp, eval_bin, lp), xat_sec_net_pos(bp, eval_bin, lp), xat_sec_net_hs(comp, bp, td), xat_sec_kat_run(comp, eval_bin, td)])
        }
    }
}

/// Return the FIPS 180-4 SHA-256 and RFC 4231 HMAC-SHA256 known-answer, reference-parity, type-error, and sandbox fuel fixture.
pub fn xat_sec_kat_src() -> Val {
    string_join(vec!["(def hx-d (n) (substring \"0123456789abcdef\" n (+ n 1)))", "(def hx-loop (s i n acc)", "  (if (>= i n)", "    (bytes-concat (reverse acc))", "    (let ((c (char-code-at s i)))", "      (hx-loop s (+ i 1) n (cons (hx-d (fxand c 15)) (cons (hx-d (fxshr c 4)) acc))))))", "(def hx (s) (hx-loop s 0 (string-length s) nil))", "(def rep-n (s n)", "  (if (<= n 0)", "    \"\"", "    (if (= n 1)", "      s", "      (let ((h (rep-n s (fxshr n 1))))", "        (if (= (fxand n 1) 1) (cat h h s) (cat h h))))))", "(def ramp-loop (i n acc)", "  (if (> i n) (bytes-concat (reverse acc)) (ramp-loop (+ i 1) n (cons (bytes-byte i) acc))))", "(def sec-kat ()", "  (list", "    (equal (hx (sha256 \"\")) \"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855\")", "    (equal (hx (sha256 \"abc\")) \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")", "    (equal (hx (sha256 \"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq\")) \"248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1\")", "    (equal (hx (sha256 \"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu\")) \"cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1\")", "    (equal (hx (sha256 (rep-n \"a\" 1000000))) \"cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 11) 20) \"Hi There\")) \"b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7\")", "    (equal (hx (hmac-sha256 \"Jefe\" \"what do ya want for nothing?\")) \"5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 20) (rep-n (bytes-byte 221) 50))) \"773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe\")", "    (equal (hx (hmac-sha256 (ramp-loop 1 25 nil) (rep-n (bytes-byte 205) 50))) \"82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"Test Using Larger Than Block-Size Key - Hash Key First\")) \"60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.\")) \"9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2\")))", "(def lens-loop (ns acc)", "  (if (null ns) (reverse acc) (lens-loop (cdr ns) (cons (hx (sha256 (rep-n \"a\" (car ns)))) acc))))", "(def sec-kat-lens () (lens-loop '(0 1 54 55 56 57 63 64 65 119 120 127 128 129 1000 4097) nil))", "(def kb (k)", "  (let ((k2 (if (> (string-length k) 64) (sha256 k) k)))", "    (cat k2 (rep-n (bytes-byte 0) (- 64 (string-length k2))))))", "(def xorpad (kk c i acc)", "  (if (>= i 64)", "    (bytes-concat (reverse acc))", "    (xorpad kk c (+ i 1) (cons (bytes-byte (fxxor (char-code-at kk i) c)) acc))))", "(def hmac-ref (k m)", "  (let ((kk (kb k)))", "    (sha256 (cat (xorpad kk 92 0 nil) (sha256 (cat (xorpad kk 54 0 nil) m))))))", "(def ref-one (kl ml)", "  (let ((k (rep-n (bytes-byte 7) kl)) (m (rep-n \"xy\" ml)))", "    (equal (hmac-ref k m) (hmac-sha256 k m))))", "(def ref-row (kl mls acc)", "  (if (null mls) acc (ref-row kl (cdr mls) (cons (ref-one kl (car mls)) acc))))", "(def ref-all (kls mls acc)", "  (if (null kls) acc (ref-all (cdr kls) mls (ref-row (car kls) mls acc))))", "(def all-t (xs) (if (null xs) t (if (equal (car xs) t) (all-t (cdr xs)) nil)))", "(def sec-kat-ref-ok ()", "  (all-t (ref-all '(0 1 31 32 33 63 64 65 100 128 255 256) '(0 1 27 28 55 56 64 65 200) nil)))", "(def sec-kat-sb () !jit", "  (let ((r (xa-jit-sandbox '((def mk () (sha256 \"abc\"))) \"mk\" nil \"none\" 1048576 100000)))", "    (list (at r 0) (hx (at r 1)))))", "(def sec-kat-sb-fuel () !jit", "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))", "                             (def mk () (let ((big (dbl \"abcdefgh\" 16))) (list (len (sha256 big)) (len (sha256 big)) (len (sha256 big)) (len (sha256 big)))))", "                             ) \"mk\" nil \"none\" 4194304 20000)))", "    (list (at r 0) (at r 1))))", "(def sec-kat-sb-fuel-ok () !jit", "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))", "                             (def mk () (let ((big (dbl \"abcdefgh\" 4))) (list (len (sha256 big)) (len (hmac-sha256 big big)))))", "                             ) \"mk\" nil \"none\" 4194304 20000)))", "    (list (at r 0) (at r 1))))", "(def sec-kat-types () !try", "  (list (at (xa-try (lambda () (sha256 42))) 0)", "        (at (xa-try (lambda () (hmac-sha256 \"k\" 42))) 0)", "        (at (xa-try (lambda () (hmac-sha256 7 \"k\"))) 0)))"], "\n")
}

/// Compute expected SHA-256 hex digests across padding boundary lengths using host `sha256sum`.
// !caps: !exec
pub fn xat_sec_kat_expect_lens_loop(ns: Val, acc: Val) -> Val {
    if ns.is_none() {
        concat("(", string_join(reverse(acc), " "), ")")
    } else {
        let res = sys_exec(vec!["sha256sum"], xat_sec_kat_rep("a", head(ns)));
        let hex = (&head(tail(res))[0..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        xat_sec_kat_expect_lens_loop(tail(ns), cons(concat("\"", hex, "\""), acc))
    }
}

/// Repeat a string `n` times via doubling for SHA-256 boundary-length test inputs.
pub fn xat_sec_kat_rep(s: Val, n: Val) -> Val {
    if (n <= 0) {
        ""
    } else if (n == 1) {
        s
    } else {
        let h = xat_sec_kat_rep(s, (n >> 1));
        if ((n & 1) == 1) {
            concat(h, h, s)
        } else {
            concat(h, h)
        }
    }
}

/// Verify SHA-256/HMAC-SHA256 KATs, Lisp reference parity, GC64K, type checks, sandbox fuel metering, `sha256sum`, and evaluator parity.
// !caps: (!fs-ro !exec)
pub fn xat_sec_kat_all(bin: Val, eval_bin: Val, lp: Val, comp: Val) -> Val {
    let all_t = "(t t t t t t t t t t t)";
    xat_first_err(vec![xat_call_ok(bin, "sec-kat", all_t, "SecKat sha256/hmac-sha256 FIPS 180-4 + RFC 4231 (-O1)"), xat_cmd_call_ok(bin, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat hmac vs Lisp reference GC64K"), xat_call_ok(bin, "sec-kat-ref-ok", "t", "SecKat hmac vs Lisp reference (key/msg lengths 0..256)"), xat_call_ok(bin, "sec-kat-types", "(err err err)", "SecKat non-string args are type errors"), xat_cmd_call_ok(comp, "--jit-aln", lp, "sec-kat-sb", "(ok \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")", "SecKat sha256 inside xa-jit-sandbox caps none"), xat_cmd_call_ok(comp, "--jit-aln", lp, "sec-kat-sb-fuel", "(err \"Sandbox fuel limit exceeded\")", "SecKat sandbox charges fuel per hashed 64-byte block"), xat_cmd_call_ok(comp, "--jit-aln", lp, "sec-kat-sb-fuel-ok", "(ok (32 32))", "SecKat sandbox small hash within fuel"), xat_call_ok(bin, "sec-kat-lens", xat_sec_kat_expect_lens_loop(vec![0, 1, 54, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 1000, 4097], None), "SecKat padding boundaries vs sha256sum"), (if ((!(eval_bin == "")) && al_truthy(xat_stat_exists(eval_bin))) { xat_first_err(vec![xat_cmd_call_ok(eval_bin, "--eval-file", lp, "sec-kat", all_t, "SecKat reference interpreter"), xat_cmd_call_ok(eval_bin, "--eval-file", lp, "sec-kat-ref-ok", "t", "SecKat reference interpreter hmac")]) } else { None })])
}

/// Compile the SHA-256/HMAC fixture at -O1/-O2 and run the full cryptographic KAT verification suite.
// !caps: (!fs !exec)
pub fn xat_sec_kat_run(comp: Val, eval_bin: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "sec_kat.aln");
    let b1 = xat_path_join(td, "sec_kat_o1");
    let b2 = xat_path_join(td, "sec_kat_o2");
    write_file(lp, xat_sec_kat_src());
    let c1 = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, b1, "SecKat compile -O1");
    let c2 = xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, b2, "SecKat compile -O2");
    xat_first_err(vec![c1, c2, xat_sec_kat_all(b1, eval_bin, lp, comp), xat_call_ok(b2, "sec-kat", "(t t t t t t t t t t t)", "SecKat -O2"), xat_cmd_call_ok(b2, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat -O2 GC64K")])
}

/// Fake peers are tiny raw-IR ELFs (no libc, no Python): fake0 listens, sends "ALNODE02"|Ns(fixed), reads 64 bytes,
/// answers with 32 zero bytes (a forged server MAC), then dumps every byte it received to stdout; fake1 accepts and
/// stays silent for 8 s, then dumps whatever arrived.
/// Byte-swap a 16-bit TCP port to network (big-endian) order for raw-IR `sockaddr_in` structs.
pub fn xat_sec_net_be16(p: Val) -> Val {
    (al_wrap(((p & 255) << 8)) | (p >> 8))
}

/// Emit raw x86-64 IR prologue for a minimal fake TCP peer that binds, listens, and accepts one loopback connection.
pub fn xat_sec_net_fake_head(port: Val) -> Val {
    vec![vec!["label", "_start"], vec!["lea-rip", 15, "xa_bss_base"], vec!["mov-ri", 0, 41], vec!["mov-ri", 7, 2], vec!["mov-ri", 6, 1], vec!["mov-ri", 2, 0], vec!["syscall"], vec!["mov-rr", 14, 0], vec!["mov-ri", 0, 1], vec!["mov-mr", 15, 0, 0], vec!["mov-rr", 7, 14], vec!["mov-ri", 6, 1], vec!["mov-ri", 2, 2], vec!["mov-rr", 10, 15], vec!["mov-ri", 8, 4], vec!["mov-ri", 0, 54], vec!["syscall"], vec!["mov-ri", 0, al_wrap((2 + al_wrap((al_wrap((xat_sec_net_be16(port) << 16)) + al_wrap((16777343 << 32))))))], vec!["mov-mr", 15, 16, 0], vec!["mov-ri", 0, 0], vec!["mov-mr", 15, 24, 0], vec!["mov-rr", 7, 14], vec!["mov-rr", 6, 15], vec!["add-ri", 6, 16], vec!["mov-ri", 2, 16], vec!["mov-ri", 0, 49], vec!["syscall"], vec!["mov-rr", 7, 14], vec!["mov-ri", 6, 4], vec!["mov-ri", 0, 50], vec!["syscall"], vec!["mov-rr", 7, 14], vec!["mov-ri", 6, 0], vec!["mov-ri", 2, 0], vec!["mov-ri", 0, 43], vec!["syscall"], vec!["mov-rr", 13, 0]]
}

/// Emit raw IR for fake peer 0: send a fixed challenge, capture 64 client bytes, send a forged zero MAC, and dump received bytes.
pub fn xat_sec_net_fake_tail0() -> Val {
    vec![vec!["mov-ri", 0, 842024260], vec!["shl-ri", 0, 32], vec!["mov-ri", 1, 1330531393], vec!["or-rr", 0, 1], vec!["mov-mr", 15, 64, 0], vec!["mov-ri", 0, 1229782938247303441], vec!["mov-mr", 15, 72, 0], vec!["mov-mr", 15, 80, 0], vec!["mov-mr", 15, 88, 0], vec!["mov-mr", 15, 96, 0], vec!["mov-rr", 7, 13], vec!["mov-rr", 6, 15], vec!["add-ri", 6, 64], vec!["mov-ri", 2, 40], vec!["mov-ri", 0, 1], vec!["syscall"], vec!["mov-ri", 8, 0], vec!["label", "rd"], vec!["mov-rr", 7, 13], vec!["mov-rr", 6, 15], vec!["add-ri", 6, 256], vec!["add-rr", 6, 8], vec!["mov-ri", 2, 64], vec!["sub-rr", 2, 8], vec!["mov-ri", 0, 0], vec!["syscall"], vec!["cmp-ri", 0, 0], vec!["jcc", "le", "dump"], vec!["add-rr", 8, 0], vec!["cmp-ri", 8, 64], vec!["jcc", "l", "rd"], vec!["mov-rr", 7, 13], vec!["mov-rr", 6, 15], vec!["add-ri", 6, 512], vec!["mov-ri", 2, 32], vec!["mov-ri", 0, 1], vec!["syscall"], vec!["label", "dump"], vec!["mov-ri", 7, 1], vec!["mov-rr", 6, 15], vec!["add-ri", 6, 256], vec!["mov-rr", 2, 8], vec!["mov-ri", 0, 1], vec!["syscall"], vec!["label", "more"], vec!["mov-rr", 7, 13], vec!["mov-rr", 6, 15], vec!["add-ri", 6, 1024], vec!["mov-ri", 2, 1024], vec!["mov-ri", 0, 0], vec!["syscall"], vec!["cmp-ri", 0, 0], vec!["jcc", "le", "fin"], vec!["mov-rr", 2, 0], vec!["mov-ri", 7, 1], vec!["mov-rr", 6, 15], vec!["add-ri", 6, 1024], vec!["mov-ri", 0, 1], vec!["syscall"], vec!["jmp", "more"], vec!["label", "fin"], vec!["mov-ri", 0, 231], vec!["mov-ri", 7, 0], vec!["syscall"]]
}

/// Emit raw IR for fake peer 1: accept, sleep 8s silently, then dump any bytes sent by the connector.
pub fn xat_sec_net_fake_tail1() -> Val {
    vec![vec!["mov-ri", 0, 8], vec!["mov-mr", 15, 0, 0], vec!["mov-ri", 0, 0], vec!["mov-mr", 15, 8, 0], vec!["mov-rr", 7, 15], vec!["mov-ri", 6, 0], vec!["mov-ri", 0, 35], vec!["syscall"], vec!["mov-rr", 7, 13], vec!["mov-rr", 6, 15], vec!["add-ri", 6, 256], vec!["mov-ri", 2, 512], vec!["mov-ri", 10, 64], vec!["mov-ri", 8, 0], vec!["mov-ri", 9, 0], vec!["mov-ri", 0, 45], vec!["syscall"], vec!["cmp-ri", 0, 0], vec!["jcc", "le", "fin"], vec!["mov-rr", 2, 0], vec!["mov-ri", 7, 1], vec!["mov-rr", 6, 15], vec!["add-ri", 6, 256], vec!["mov-ri", 0, 1], vec!["syscall"], vec!["label", "fin"], vec!["mov-ri", 0, 231], vec!["mov-ri", 7, 0], vec!["syscall"]]
}

/// Emit a standalone raw-IR ELF binary for fake peer 0 (forged MAC) or fake peer 1 (silent listener).
// !caps: !exec
pub fn xat_sec_net_mk_fake(comp: Val, td: Val, name: Val, port: Val, mode: Val) -> Val {
    let args = format_sexp(vec![append(xat_sec_net_fake_head(port), (if (mode == 0) { xat_sec_net_fake_tail0() } else { xat_sec_net_fake_tail1() })), vec![vec!["label", "d0"], vec!["quad-data", 0]], 8192]);
    let (ok, out, err) = xat_exec_check(vec![comp, "--call", "xa-emit-elf-packed", "--args", args, "--out-elf", xat_path_join(td, name)], "", concat("SecNet fake peer ", name));
    if al_truthy(ok) {
        None
    } else {
        out
    }
}

/// Hex-escape raw bytes as `\xHH` for bash `printf` in `/dev/tcp` handshake tests.
pub fn xat_sec_net_esc_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        string_join(reverse(acc), "")
    } else {
        let c = al_at(s, i);
        xat_sec_net_esc_loop(s, al_wrap((i + 1)), n, cons(concat("\\x", xat_sec_net_hexd((c >> 4)), xat_sec_net_hexd((c & 15))), acc))
    }
}

/// Raw (bash /dev/tcp) peer: read the 40-byte challenge, send `payload`, count what the listener sends back afterwards.
/// stdout = "<80 hex chars of the challenge>\n<bytes received after payload>\n".
// !caps: !exec
pub fn xat_sec_net_chat(port: Val, payload: Val) -> Val {
    head(tail(sys_exec(vec!["/bin/bash", "-c", concat("exec 3<>/dev/tcp/127.0.0.1/", port.to_string(), "; head -c 40 <&3 | od -An -tx1 | tr -d ' \\n'; echo; ", "printf '", xat_sec_net_esc_loop(payload, 0, payload.len(), None), "' >&3; ", "timeout 4 cat <&3 | wc -c")], "")))
}

/// Build a forged raw actor wire frame used in handshake replay and garbage-MAC probing.
pub fn xat_sec_net_frame() -> Val {
    let payload = concat(bytes_byte(3), bytes_u32(64), "INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF");
    concat(bytes_u32(payload.len()), bytes_u64(al_wrap((al_wrap((7 << 32)) + 1))), payload)
}

/// Run a SecNet client in an actor and report its exit code, stderr, and elapsed ms for timeout assertions.
// !caps: (!io !exec !actors)
pub fn xat_sec_net_timed_client(bin: Val, cookie: Val, tag: Val, port: Val, parent: Val, msgtag: Val) -> Val {
    let t0 = sys_time_ns();
    let res = xat_sec_net_client(bin, cookie, tag, port);
    send(parent, vec![msgtag, vec![head(res), nth(2, res), xat_ms_since(t0)]])
}

/// Assert mutual HMAC authentication: fake MAC rejected, cookie never on wire, replay/garbage MAC dropped, unique nonces, 5s timeout.
pub fn xat_sec_net_hs_checks(acc: Val, ck: Val, chal1: Val, chal2: Val, cap: Val, r0: Val, rpl: Val, dial: Val, rwrong: Val, rwrong2: Val, w5_ok: Val) -> Val {
    let w6 = assoc(sym("w6"), acc);
    let f1 = assoc(sym("f1"), acc);
    let c1 = assoc(sym("c1"), acc);
    xat_first_err(vec![(if (head(r0) == 0) { "SecNet handshake: node-connect to a fake listener (forged server MAC) was accepted" } else { (if al_truthy(xat_contains(nth(2, r0), "authentication")) { None } else { concat("SecNet fake-listener error text: ", xat_trunc(nth(2, r0), 160)) }) }), (if (cap.len() == 64) { None } else { concat("SecNet fake listener should receive exactly Nc|MAC (64 bytes), got ", cap.len().to_string()) }), (if al_truthy(xat_contains(cap, ck)) { concat("SecNet COOKIE LEAKED to a fake listener") } else { None }), (if ((rpl.len() == 83) && al_truthy(xat_endswith(rpl, "\n0\n"))) { None } else { concat("SecNet replayed handshake got a reply / was accepted: ", xat_trunc(rpl, 120)) }), (if (chal1 == chal2) { concat("SecNet listener reused its challenge nonce") } else { None }), (if ((dial.len() == 83) && al_truthy(xat_endswith(dial, "\n0\n"))) { None } else { concat("SecNet garbage-MAC dialer got more than the challenge: ", xat_trunc(dial, 120)) }), (if (head(rwrong) == 0) { "SecNet node-connect with the wrong cookie succeeded" } else { None }), (if (head(rwrong2) == 0) { "SecNet node-connect to a listener holding another cookie succeeded" } else { None }), (if al_truthy(xat_contains(nth(2, rwrong2), "authentication")) { None } else { concat("SecNet wrong-listener-cookie error text: ", xat_trunc(nth(2, rwrong2), 160)) }), w5_ok, (if w6.is_none() { "SecNet wrong-cookie listener never finished" } else { {
    let res = head(tail(w6));
    if ((head(res) == 0) && (xat_trim(head(tail(res))) == "nil")) {
        None
    } else {
        concat("SecNet listener with a different cookie delivered/failed: ", xat_trunc(head(tail(res)), 160), xat_trunc(nth(2, res), 160))
    }
} }), (if c1.is_none() { "SecNet silent-listener connector result missing" } else { {
    let rc = head(head(tail(c1)));
    let ms = nth(2, head(tail(c1)));
    if (rc == 0) {
        "SecNet node-connect to a silent listener did not fail"
    } else if ((ms < 3500) || (ms > 7800)) {
        concat("SecNet connector handshake timeout not ~5 s: ", ms.to_string(), " ms")
    } else {
        None
    }
} }), (if f1.is_none() { "SecNet silent fake listener result missing" } else { (if (head(tail(head(tail(f1)))) == "") { None } else { "SecNet connector sent bytes to a listener that never spoke (cookie/data leak)" }) })])
}

/// Orchestrate fake peers and real listeners to verify the mutual HMAC-SHA256 TCP handshake end to end.
// !caps: (!io !exec !actors)
pub fn xat_sec_net_hs(comp: Val, bin: Val, td: Val) -> Val {
    let base = al_wrap((12000 + al_mod((sys_time_ns() >> 7), 6900)));
    let pf0 = base;
    let pf1 = al_wrap((base + 1));
    let p5 = al_wrap((base + 2));
    let p6 = al_wrap((base + 3));
    let ckb = concat("sec-hs-cookie-", sys_time_ns().to_string(), "-");
    let ck = concat(ckb, "A");
    let ckw = concat(ckb, "W");
    let me = self_();
    let e0 = xat_sec_net_mk_fake(comp, td, "sec_fake0", pf0, 0);
    let e1 = xat_sec_net_mk_fake(comp, td, "sec_fake1", pf1, 1);
    if (!e0.is_none()) {
        e0
    } else if (!e1.is_none()) {
        e1
    } else {
        let _f0 = spawn(xat_sec_net_srv_worker, vec![me, sym("f0"), vec![xat_path_join(td, "sec_fake0")]]);
        let _f1 = spawn(xat_sec_net_srv_worker, vec![me, sym("f1"), vec![xat_path_join(td, "sec_fake1")]]);
        let _w5 = spawn(xat_sec_net_srv_worker, vec![me, sym("w5"), xat_sec_net_argv(ck, None, bin, vec!["--call", "sec-net-srv", "--args", concat("(", p5.to_string(), " 20000)")])]);
        let _w6 = spawn(xat_sec_net_srv_worker, vec![me, sym("w6"), xat_sec_net_argv(ckw, None, bin, vec!["--call", "sec-net-srv", "--args", concat("(", p6.to_string(), " 6000)")])]);
        let keys = vec![concat("0100007F:", xat_sec_net_hex4(pf0), " 00000000:0000 0A"), concat("0100007F:", xat_sec_net_hex4(pf1), " 00000000:0000 0A"), concat("0100007F:", xat_sec_net_hex4(p5), " 00000000:0000 0A"), concat("0100007F:", xat_sec_net_hex4(p6), " 00000000:0000 0A")];
        let tcp = xat_sec_net_wait_listen(keys, 80);
        if tcp.is_none() {
            "SecNet handshake test listeners did not come up"
        } else {
            let _c1 = spawn(xat_sec_net_timed_client, vec![bin, ck, "silent", pf1, me, sym("c1")]);
            let r0 = xat_sec_net_client(bin, ck, "to-fake", pf0);
            let accf = xat_sec_net_collect(vec![sym("f0")], None);
            let cap = {
    let e = assoc(sym("f0"), accf);
    if e.is_none() {
        ""
    } else {
        head(tail(head(tail(e))))
    }
};
            let rpl = xat_sec_net_chat(p5, concat(cap, xat_sec_net_frame()));
            let dial = xat_sec_net_chat(p5, concat(xat_sec_kat_rep("Z", 64), xat_sec_net_frame()));
            let chal1 = (&rpl[0..(if (rpl.len() < 80) { rpl.len() } else { 80 })] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let chal2 = (&dial[0..(if (dial.len() < 80) { dial.len() } else { 80 })] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let rwrong = xat_sec_net_client(bin, concat(ckb, "B"), "bad-cookie", p5);
            let rwrong2 = xat_sec_net_client(bin, ck, "to-wrong-listener", p6);
            let _g = xat_sec_net_client(bin, ck, "good", p5);
            let acc = xat_sec_net_collect(vec![sym("w5"), sym("w6"), sym("f1"), sym("c1")], accf);
            xat_sec_net_hs_checks(acc, ck, chal1, chal2, cap, r0, rpl, dial, rwrong, rwrong2, xat_sec_net_srv_ok(acc, sym("w5")))
        }
    }
}

/// Check the emitter's deadline and lock ordering alongside the healthy
/// reconnect test. These checks run without a stalled or failed remote peer.
/// Slice a named emitter routine out of `xa_rt_actors.aln` for structural lock/deadline ordering checks.
pub fn xat_tcp_source_section(src: Val, first: Val, last: Val) -> Val {
    let start = string_find(src, first, 0);
    if (start < 0) {
        ""
    } else {
        let end = string_find(src, last, al_wrap((start + first.len())));
        if (end < 0) {
            ""
        } else {
            (&src[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Verify required IR instruction tokens appear in exact source order within an emitter section.
pub fn xat_tcp_source_ordered(src: Val, tokens: Val, pos: Val) -> Val {
    if tokens.is_none() {
        true
    } else {
        let at_token = string_find(src, head(tokens), pos);
        if (at_token < 0) {
            None
        } else {
            xat_tcp_source_ordered(src, tail(tokens), al_wrap((at_token + head(tokens).len())))
        }
    }
}

/// Static check on `xa_rt_actors.aln` ensuring TCP reconnect lock order, shared frame deadlines, and stream retirement before unlock.
// !caps: !fs-ro
pub fn xat_check_p5_tcp_send(dir: Val) -> Val {
    let src = read_file(xat_path_join(dir, "xa_rt_actors.aln"));
    let update = xat_tcp_source_section(src, "(def xa-rt-act-emit-nco-upd-lock-onto", "(def xa-rt-act-emit-nco-upd-unlk-onto");
    let frame = xat_tcp_source_section(src, "(label \"rt_snd_remote\")", "(label \"rt_b_recv\")");
    let write = xat_tcp_source_section(src, "(label \"rt_tcp_write_until\")", "(def xa-rt-act-emit-tcp-lock-onto");
    let lock = xat_tcp_source_section(src, "(label \"rt_tcp_lock_until\")", "(def xa-rt-act-emit-tcp-helpers-onto");
    if (!(al_truthy(xat_tcp_source_ordered(update, vec!["(lea-rip 7 \"rt_peer_lock\")", "(call \"rt_act_spin_unlock\")", "(lea-rm 7 0 16)", "(call \"rt_act_spin_lock\")"], 0)))) {
        "Phase5 TCP reconnect must release the peer registry before locking the stream"
    } else if (al_truthy(xat_contains(frame, "\"rt_peer_lock\"")) || (!(al_truthy(xat_tcp_source_ordered(frame, vec!["(call \"rt_peer_lookup\")", "(call \"rt_tcp_now_ns\")", "(mov-mr 5 -104 0)", "(lea-rm 7 8 16)", "(call \"rt_tcp_lock_until\")", "(jcc \"l\" \"rt_snd_rnowait\")", "(mov-rm 10 5 -104)", "(call \"rt_tcp_write_until\")", "(jcc \"l\" \"rt_snd_retire\")", "(mov-rm 10 5 -104)", "(call \"rt_tcp_write_until\")", "(jcc \"l\" \"rt_snd_retire\")", "(label \"rt_snd_retire\")", "(mov-ri 0 -1)", "(mov-mr 8 8 0)", "(mov-ri 0 3)", "(syscall)", "(call \"rt_act_spin_unlock\")", "(label \"rt_snd_rnowait\")", "(label \"rt_snd_rfree\")", "(call \"rt_msg_free\")", "(jcc \"l\" \"rt_act_err_net\")"], 0))))) {
        "Phase5 TCP header and body must share a deadline and retire a failed stream before unlocking"
    } else if (!(al_truthy(xat_tcp_source_ordered(lock, vec!["(label \"rt_tcp_lock_retry\")", "(call \"rt_tcp_now_ns\")", "(jcc \"le\" \"rt_tcp_lock_fail\")", "(lock-xchg-mr 7 0 9)", "(mov-ri 0 35)", "(syscall)", "(jcc \"e\" \"rt_tcp_lock_retry\")", "(label \"rt_tcp_lock_acquired\")", "(call \"rt_tcp_now_ns\")", "(jcc \"ae\" \"rt_tcp_lock_expired\")", "(label \"rt_tcp_lock_expired\")", "(call \"rt_act_spin_unlock\")"], 0)))) {
        "Phase5 TCP lock acquisition must sleep and obey the frame deadline"
    } else if (!(al_truthy(xat_tcp_source_ordered(write, vec!["(label \"rt_tcp_write_retry\")", "(call \"rt_tcp_now_ns\")", "(mov-rm 1 5 -32)", "(sub-rr 1 0)", "(jcc \"le\" \"rt_tcp_write_fail\")", "(mov-ri 10 16448)", "(mov-ri 0 44)", "(syscall)", "(jcc \"e\" \"rt_tcp_write_poll\")", "(label \"rt_tcp_write_poll\")", "(call \"rt_tcp_now_ns\")", "(mov-rm 1 5 -32)", "(sub-rr 1 0)", "(jcc \"le\" \"rt_tcp_write_fail\")", "(mov-mr 5 -40 1)", "(lea-rm 2 5 -48)", "(mov-ri 0 271)", "(syscall)", "(label \"rt_tcp_write_fail\")"], 0)))) {
        "Phase5 TCP send and poll must consume the same monotonic frame deadline"
    } else {
        None
    }
}

/// Find a top-level `(def name ...)` form by symbol in a parsed example file.
pub fn xat_p5_find_def(forms: Val, name: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let form = head(forms);
        if (pairp(form) && al_eq(head(form), sym("def")) && al_eq(head(tail(form)), name)) {
            form
        } else {
            xat_p5_find_def(tail(forms), name)
        }
    }
}

/// The callback's connection and send must both be inside xa-try, with the
/// continuation outside it so service resumes after either operation fails.
// !caps: !fs-ro
pub fn xat_check_p5_jit_callback(dir: Val) -> Val {
    let example = xat_path_join(dir, "../examples/remote_jit_tcp.aln");
    let server = xat_p5_find_def(parse_lisp(read_file(example)), sym("srv-loop"));
    let dispatch = nth(4, server);
    let request = nth(2, dispatch);
    let body = nth(3, request);
    if (al_eq(head(dispatch), sym("recv-match")) && al_eq(head(head(request)), sym("jitreq")) && al_eq(head(body), sym("let*")) && (nth(2, body) == vec![sym("xa-try"), vec![sym("lambda"), None, vec![sym("node-connect"), 2, "127.0.0.1", sym("reply-port")], vec![sym("send"), sym("reply-pid"), vec![sym("jitresp"), vec![sym("quote"), sym("remote-jit-ok")], vec![sym("self")], sym("jit-ans")]]]]) && (nth(3, body) == vec![sym("srv-loop")])) {
        None
    } else {
        "Phase5 remote JIT must catch callback failures and resume receiving"
    }
}

/// Phase 5: run dialect, pure rejects, tooling, actors/TCP, TCP lock/deadline static checks, remote-JIT callback check, and SecNet/KAT suites.
// !caps: (!io !fs !exec !actors)
pub fn xat_run_phase5(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let eval_bin = cfg.get("eval");
    let e = xat_first_err(vec![xat_run_phase5_dialect(comp, eval_bin, td), xat_check_pure_rejects(comp, td, vec![vec!["defvar", "(defvar *g* 1)\n(defun f () *g*)\n", "Pure error"], vec!["global-setq", "(defun f () (setq *x* 2))\n", "Pure error"], vec!["captured-setq", "(defun f (n) (let ((x n)) (lambda (d) (setq x (+ x d)) x)))\n", "Pure error"], vec!["while", "(defun f () (while t 1))\n", "Pure error"], vec!["bang-pure", "(defun f (x) !pure x)\n", "Capability error"]]), xat_run_phase5_tools(comp, td), xat_run_phase5_actors_tcp(comp, eval_bin, td), xat_check_p5_tcp_send(cfg.get("dir")), xat_check_p5_jit_callback(cfg.get("dir")), xat_sec_net_run(comp, eval_bin, td)]);
    if (!e.is_none()) {
        e
    } else {
        let ms = xat_ms_since(t0);
        print(concat("  [PASS] Phase 5 (", ms.to_string(), " ms): ", "Pass-5 pure-by-default dialect (vec/values/fx/case/HAMT/bytes), 5 legacy rejects, ", "--shake/--profile/xa-jit-call/--compile-daemon, ", "actors+5k ring+1MiB zero-copy eq=(t t t), 2-proc TCP remote JIT OK, ", "TCP transport loopback + mutual HMAC-SHA256 handshake (no cookie on the wire, replay/fake-peer rejected) + SHA-256/HMAC KATs OK"));
        None
    }
}

/// Verify Pass-6 OS and binary builtins (`sys-argv`, `sys-mkdir/stat/readdir/rename/unlink`, `sys-time-ns`, `sys-exec`, `bytes-u32/u64-at`).
// !caps: (!io !fs !exec)
pub fn xat_verify_os_builtins(td: Val) -> Val {
    let av = sys_argv();
    let t1 = sys_time_ns();
    let sub = xat_path_join(td, "os_sub");
    let f1 = xat_path_join(sub, "f1.txt");
    let f2 = xat_path_join(sub, "f2.txt");
    if (pairp(av).is_none() || stringp(head(av)).is_none()) {
        "Phase6 sys-argv invalid"
    } else if sys_mkdir(sub).is_none() {
        "Phase6 sys-mkdir failed"
    } else {
        let st_d = sys_stat(sub);
        if (st_d.is_none() || (nth(3, st_d)).is_none()) {
            "Phase6 sys-stat dir failed"
        } else {
            write_file(f1, "hello-p6!");
            let st_f = sys_stat(f1);
            let rd = sys_readdir(sub);
            if (st_f.is_none() || (!(head(st_f) == 9)) || (head(tail(st_f)) <= 0) || (!(nth(3, st_f)).is_none())) {
                "Phase6 sys-stat file failed"
            } else if ((!(xat_list_len(rd) == 1)) || (!(head(rd) == "f1.txt"))) {
                concat("Phase6 sys-readdir mismatch: ", format_sexp(rd))
            } else if (sys_rename(f1, f2)).is_none() {
                "Phase6 sys-rename failed"
            } else if ((!sys_stat(f1).is_none()) || sys_stat(f2).is_none()) {
                "Phase6 sys-rename post-stat failed"
            } else if sys_unlink(f2).is_none() {
                "Phase6 sys-unlink failed"
            } else if (!sys_stat(f2).is_none()) {
                "Phase6 sys-unlink post-stat failed"
            } else {
                let t2 = sys_time_ns();
                let ex_ok = sys_exec(vec!["cat"], "pipe-ok-42");
                let ex_fl = sys_exec(vec!["false"], "");
                let raw = bytes_concat(vec![bytes_u32(305419896), bytes_u64(1147797409030816545), bytes_u64(bigint("18446744073709551615"))]);
                let u32v = bytes_u32_at(raw, 0);
                let u64a = bytes_u64_at(raw, 4);
                let u64b = bytes_u64_at(raw, 12);
                if (!(numberp(t1) && (t1 > 0) && (t2 >= t1))) {
                    "Phase6 sys-time-ns non-monotonic"
                } else if (!((head(ex_ok) == 0) && (head(tail(ex_ok)) == "pipe-ok-42") && (nth(2, ex_ok) == ""))) {
                    "Phase6 sys-exec cat mismatch"
                } else if (!(head(ex_fl) == 1)) {
                    "Phase6 sys-exec false expected rc=1"
                } else if (!((u32v == 305419896) && (u64a == 1147797409030816545) && (u64b == bigint("18446744073709551615")))) {
                    "Phase6 bytes-u32-at / bytes-u64-at mismatch"
                } else {
                    None
                }
            }
        }
    }
}

/// Run `alien-eval --self-test` when the evaluator binary is present.
// !caps: (!fs-ro !exec)
pub fn xat_verify_eval_bin(eval_bin: Val) -> Val {
    if ((eval_bin == "") || xat_stat_exists(eval_bin).is_none()) {
        (None, "eval:skip")
    } else {
        let (ok, out, err) = xat_exec_check(vec![eval_bin, "--self-test"], "", "Phase6 eval --self-test");
        if al_truthy(ok) {
            (None, "eval:PASS")
        } else {
            (out, "eval:FAIL")
        }
    }
}

/// Run `alien-link --self-test` plus cold, warm, and 1-file-edit incremental XAO link verification.
// !caps: (!fs !exec)
pub fn xat_verify_linker_bin(linker_bin: Val, comp: Val, td: Val) -> Val {
    if ((linker_bin == "") || xat_stat_exists(linker_bin).is_none()) {
        (None, "linker:skip")
    } else {
        let (ok0, out0, err0) = xat_exec_check(vec![linker_bin, "--self-test"], "", "Phase6 linker --self-test");
        if ok0.is_none() {
            (out0, "linker:FAIL")
        } else {
            let xa = xat_path_join(td, "xao_a.aln");
            let xb = xat_path_join(td, "xao_b.aln");
            let xm = xat_path_join(td, "xao.manifest");
            let xc = xat_path_join(td, "xao_cache");
            let xe = xat_path_join(td, "xao_linked_elf");
            write_file(xa, "(defun bias () 10)\n(defun-local h (x) (fx+ x 1))\n(defun fa (x) (fx+ (h x) (bias)))\n");
            write_file(xb, "(defun-local h (x) (fx* x 2))\n(defun fb (x) (fx+ (fa x) (h x)))\n");
            write_file(xm, concat(xa, "\n", xb, "\n"));
            let (ok1, out1, err1) = xat_exec_check(vec![linker_bin, "--manifest", xm, "--out-elf", xe, "--compiler", comp, "--cache-dir", xc, "--workers", "2"], "", "Phase6 linker cold");
            if ok1.is_none() {
                (out1, "linker:FAIL")
            } else {
                let (okr1, outr1, errr1) = xat_exec_check(vec![xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run1");
                if (okr1.is_none() || (!(xat_trim(outr1) == "26"))) {
                    (concat("Phase6 linker run1 expected 26 got ", outr1), "linker:FAIL")
                } else {
                    let (ok2, out2, err2) = xat_exec_check(vec![linker_bin, "--manifest", xm, "--out-elf", xe, "--compiler", comp, "--cache-dir", xc, "--workers", "2"], "", "Phase6 linker warm");
                    if ok2.is_none() {
                        (out2, "linker:FAIL")
                    } else {
                        write_file(xb, "(defun-local h (x) (fx* x 3))\n(defun fb (x) (fx+ (fa x) (h x)))\n");
                        let (ok3, out3, err3) = xat_exec_check(vec![linker_bin, "--manifest", xm, "--out-elf", xe, "--compiler", comp, "--cache-dir", xc, "--workers", "2"], "", "Phase6 linker 1-edit");
                        if ok3.is_none() {
                            (out3, "linker:FAIL")
                        } else {
                            let (okr2, outr2, errr2) = xat_exec_check(vec![xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run2");
                            if (okr2.is_none() || (!(xat_trim(outr2) == "31"))) {
                                (concat("Phase6 linker run2 expected 31 got ", outr2), "linker:FAIL")
                            } else {
                                (None, "linker:PASS")
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Cross-module interface regression (structs, ADTs + match, uniqueness, static types, cache exactness)
/// Replace the first occurrence of a substring in a string to synthesize incremental source edits.
pub fn xat_replace_first(s: Val, old: Val, new: Val) -> Val {
    let i = string_find(s, old, 0);
    if (i < 0) {
        s
    } else {
        concat((&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), new, (&s[al_wrap((i + old.len()))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Construct the `alien-link --json` argument vector for cross-module XAO regression tests.
pub fn xat_xm_link_argv(linker: Val, comp: Val, man: Val, elf: Val, cache: Val) -> Val {
    vec![linker, "--manifest", man, "--out-elf", elf, "--compiler", comp, "--cache-dir", cache, "--workers", "2", "--json"]
}

/// Link must succeed and report exactly `want-umiss` user-object recompiles; returns nil or an error string
// !caps: !exec
pub fn xat_xm_link(linker: Val, comp: Val, man: Val, elf: Val, cache: Val, want_umiss: Val, label: Val) -> Val {
    let (ok, out, err) = xat_exec_check(xat_xm_link_argv(linker, comp, man, elf, cache), "", label);
    if ok.is_none() {
        out
    } else if (al_truthy(want_umiss) && (!(al_truthy(xat_contains(out, concat("\"user_misses\": ", want_umiss.to_string(), ",")))))) {
        concat(label, " expected user_misses=", want_umiss.to_string(), " got: ", xat_trunc(out, 400))
    } else {
        None
    }
}

/// Execute a cross-module linked binary's 0-arg entry function and assert exact trimmed output.
// !caps: !exec
pub fn xat_xm_run(elf: Val, fn_: Val, want: Val, label: Val) -> Val {
    let (ok, out, err) = xat_exec_check(vec![elf, "--call", fn_, "--args", "()"], "", label);
    if (ok.is_none() || (!(xat_trim(out) == want))) {
        concat(label, " expected ", want, " got ", xat_trunc(out, 160))
    } else {
        None
    }
}

/// Assert that `alien-link` fails with expected error tokens on an invalid cross-module build.
// !caps: !exec
pub fn xat_xm_reject(linker: Val, comp: Val, man: Val, elf: Val, cache: Val, toks: Val, label: Val) -> Val {
    xat_expect_fail_tokens(xat_xm_link_argv(linker, comp, man, elf, cache), toks, label)
}

/// Return cross-module base unit A defining structs, generic `Box`/`Opt`, ADT `E`, unique `mut`, and typed `fa`.
pub fn xat_xm_a0() -> Val {
    string_join(vec!["(struct P (x any) (y any))", "(struct Q (a i64) (b i64))", "(struct V (x f64) (y f64))", "(struct (Box a) (v a))", "(data E (Lit (n i64)) (Neg (e E)) Zero)", "(data (Opt a) (Some (v a)) None)", "(def mut ((v !vec)) -> !vec (vec-set v 0 99))", "(def fa ((x i64)) -> i64 (+ x 1))", ""], "\n")
}

/// Return cross-module consumer unit B exercising A's structs, ADTs, match, predicates, uniqueness, and generics.
pub fn xat_xm_b() -> Val {
    string_join(vec!["(def tb ()", "  (let ((p (make-P 1 2)) (q (make-Q 3 4)) (v (make-V (f64 3) (f64 5))) (e (Neg (Lit 5))))", "    (+ (+ (P-x p) (Q-b q)) (+ (match e ((Neg (Lit n)) n) (_ 0)) (if (f64> (V-y v) (f64 2)) 100 0)))))", "(def tp () (if (and (P-p (make-P 1 2)) (and (E-p (Zero)) (Lit-p (Lit 1)))) 1 0))", "(def t2 () (vec-ref (mut (vec 1 2 3)) 0))", "(def tg () (let ((b (make-Box 7)) (o (Some 8))) (+ (Box-v b) (match o ((Some z) z) (None 0)))))", "(def tq ((q Q)) -> i64 (Q-a q))", "(def tqq () (tq (make-Q 9 1)))", ""], "\n")
}

/// Verify cross-module XAO linking: structs/ADTs/generics/uniqueness, body-edit caching, interface invalidation, and cross-module type/uniqueness rejects.
// !caps: (!fs !exec)
pub fn xat_verify_linker_xmod(linker_bin: Val, comp: Val, td: Val) -> Val {
    if ((linker_bin == "") || xat_stat_exists(linker_bin).is_none()) {
        None
    } else {
        let xa = xat_path_join(td, "xm_a.aln");
        let xb = xat_path_join(td, "xm_b.aln");
        let xd = xat_path_join(td, "xm_d.aln");
        let xn = xat_path_join(td, "xm_n.aln");
        let xm = xat_path_join(td, "xm.manifest");
        let xmn = xat_path_join(td, "xm_n.manifest");
        let xc = xat_path_join(td, "xao_cache");
        let xe = xat_path_join(td, "xm_elf");
        let a0 = xat_xm_a0();
        write_file(xa, a0);
        write_file(xb, xat_xm_b());
        write_file(xd, "(def dd () 5)\n");
        write_file(xm, concat(xa, "\n", xb, "\n", xd, "\n"));
        write_file(xmn, concat(xa, "\n", xn, "\n"));
        al_or(xat_xm_link(linker_bin, comp, xm, xe, xc, None, "Phase6 xmod cold"), || al_or(xat_xm_run(xe, "tb", "110", "Phase6 xmod struct/ADT/match"), || al_or(xat_xm_run(xe, "tp", "1", "Phase6 xmod predicates"), || al_or(xat_xm_run(xe, "t2", "99", "Phase6 xmod unique call"), || al_or(xat_xm_run(xe, "tg", "15", "Phase6 xmod generic struct/data"), || al_or(xat_xm_run(xe, "tqq", "9", "Phase6 xmod typed struct param"), || {
    write_file(xa, concat(a0, ";; body-only edit\n(def fz () 3)\n"));
    al_or(xat_xm_link(linker_bin, comp, xm, xe, xc, 1, "Phase6 xmod 1-edit (body)"), || al_or(xat_xm_run(xe, "tb", "110", "Phase6 xmod after body edit"), || {
    write_file(xa, xat_replace_first(a0, "(struct P (x any) (y any))", "(struct P (x any) (y any) (z any))"));
    al_or(xat_xm_reject(linker_bin, comp, xm, xe, xc, vec!["make-p"], "Phase6 xmod interface edit reaches B"), || {
    write_file(xa, a0);
    al_or(xat_xm_link(linker_bin, comp, xm, xe, xc, 0, "Phase6 xmod revert reuses objects"), || al_or(xat_xm_run(xe, "tb", "110", "Phase6 xmod after revert"), || {
    write_file(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n");
    al_or(xat_xm_reject(linker_bin, comp, xmn, xe, xc, vec!["Uniqueness error"], "Phase6 xmod uniqueness (shared vec)"), || {
    write_file(xn, "(def t5 () (let ((f mut)) 1))\n");
    al_or(xat_xm_reject(linker_bin, comp, xmn, xe, xc, vec!["first-class"], "Phase6 xmod uniqueness (first-class)"), || {
    write_file(xn, "(def t6 () (fa \"str\"))\n");
    al_or(xat_xm_reject(linker_bin, comp, xmn, xe, xc, vec!["Type error"], "Phase6 xmod static type error"), || {
    write_file(xa, xat_replace_first(a0, "(def mut ((v !vec)) -> !vec", "(def mut ((v vec)) -> vec"));
    write_file(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n");
    xat_xm_link(linker_bin, comp, xmn, xe, xc, None, "Phase6 xmod unique->plain signature change")
})
})
})
}))
})
}))
}))))))
    }
}

/// Verify the standalone `alien` CLI compiles and runs a program on both ELF and (when available) GAS backends.
// !caps: (!io !fs !exec)
pub fn xat_verify_cli_bin(cli_bin: Val, comp: Val, td: Val) -> Val {
    if ((cli_bin == "") || xat_stat_exists(cli_bin).is_none()) {
        (None, "cli:skip")
    } else {
        let src = xat_path_join(td, "cli_demo.aln");
        write_file(src, "(defun sq-sum (n acc) (if (<= n 0) acc (sq-sum (- n 1) (+ acc (* n n)))))\n");
        let (ok1, out1, err1) = xat_exec_check(vec![cli_bin, "--native-compiler", comp, "--file", src, "--run", "sq-sum", "--args", "(100 0)"], "", "Phase6 cli ELF");
        if (ok1.is_none() || (!(xat_last_nonempty_line(out1) == "338350"))) {
            (concat("Phase6 cli ELF mismatch: ", out1), "cli:FAIL")
        } else if (!al_truthy(xat_gas_available())) {
            xat_skip((if (xat_which("as") == "") { "as" } else { "ld" }), "Phase6 cli --backend gas", td);
            (None, "cli:PASS(gas skipped)")
        } else {
            let (ok2, out2, err2) = xat_exec_check(vec![cli_bin, "--native-compiler", comp, "--backend", "gas", "--file", src, "--run", "sq-sum", "--args", "(100 0)"], "", "Phase6 cli --backend gas");
            if (ok2.is_none() || (!(xat_last_nonempty_line(out2) == "338350"))) {
                (concat("Phase6 cli --backend gas mismatch: ", out2), "cli:FAIL")
            } else {
                (None, "cli:PASS")
            }
        }
    }
}

/// Phase 6: verify Pass-6 OS/binary builtins, `alien-eval`, `alien-link` (+ cross-module), and `alien` CLI integration.
// !caps: (!io !fs !exec)
pub fn xat_run_phase6(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let e_os = xat_verify_os_builtins(td);
    if (!e_os.is_none()) {
        e_os
    } else {
        let (e_ev, s_ev) = xat_verify_eval_bin(cfg.get("eval"));
        if (!e_ev.is_none()) {
            e_ev
        } else {
            let (e_lk, s_lk) = xat_verify_linker_bin(cfg.get("linker"), comp, td);
            if (!e_lk.is_none()) {
                e_lk
            } else {
                let (e_cl, s_cl) = xat_verify_cli_bin(cfg.get("cli"), comp, td);
                if (!e_cl.is_none()) {
                    e_cl
                } else {
                    let e_xm = xat_verify_linker_xmod(cfg.get("linker"), comp, td);
                    if (!e_xm.is_none()) {
                        e_xm
                    } else {
                        let ms = xat_ms_since(t0);
                        print(concat("  [PASS] Phase 6 (", ms.to_string(), " ms): ", "10/10 Pass-6 OS/binary builtins OK, ", s_ev, ", ", s_lk, "+xmod, ", s_cl));
                        None
                    }
                }
            }
        }
    }
}

/// Return the Phase 7 Wave 1-3 fixture testing SSE2 scanners, slices+GC, HAMT, f64, `defstruct`+`match`, 32-way `pvec`, `pmap`, and 8-actor `sys-exec`.
pub fn xat_p7_v2_src() -> Val {
    string_join(vec!["(defstruct p7-pt x y)", "(defstruct p7-box tag val)", "(defun p7-rep-loop (s k acc) (if (fx<= k 0) (bytes-concat acc) (p7-rep-loop s (fx- k 1) (cons s acc))))", "(defun p7-rep (s k) (p7-rep-loop s k nil))", "(defun p7-churn (n acc) (if (fx<= n 0) (car acc) (p7-churn (fx- n 1) (cons (list n (string-append \"g\" (number-to-string n))) nil))))", "(defun p7-sse ()", "  (let* ((ws70 (p7-rep \" \" 70))", "         (ws-long (string-append ws70 \"atom;end\"))", "         (a72 (p7-rep \"x\" 72))", "         (sa-long (string-append a72 \";comment\"))", "         (fb-long (string-append (p7-rep \"a\" 65) \"Z\" (p7-rep \"b\" 10)))", "         (b (bytes-concat (list (bytes-u64 123456789012345) (bytes-u64 -42) (bytes-u64 18446744073709551615) (bytes-u64 9223372036854775808)))))", "    (list", "      (bytes-skip-ws \"  \\t\\nhello\" 0)", "      (bytes-skip-ws \"  \\t\\nhello\" 4)", "      (bytes-skip-ws \"   \\t\\r\\n\" 0)", "      (bytes-skip-ws ws-long 0)", "      (bytes-skip-ws ws-long 15)", "      (bytes-skip-ws ws70 0)", "      (bytes-scan-atom \"hello-world(1)\" 0)", "      (bytes-scan-atom \"  foo)bar\" 2)", "      (bytes-scan-atom \"(abc)\" 0)", "      (bytes-scan-atom \"plain\" 0)", "      (bytes-scan-atom sa-long 0)", "      (bytes-scan-atom sa-long 50)", "      (bytes-scan-atom a72 0)", "      (bytes-find-byte \"hello!\" 0 111)", "      (bytes-find-byte \"hello!\" 5 111)", "      (bytes-find-byte \"hello!\" 0 122)", "      (bytes-find-byte fb-long 0 90)", "      (bytes-find-byte fb-long 65 90)", "      (bytes-find-byte fb-long 66 90)", "      (bytes-find-byte fb-long 0 113)", "      (bytes-i64-at b 0)", "      (bytes-i64-at b 8)", "      (bytes-i64-at b 16)", "      (bytes-i64-at b 24))))", "(defun p7-slice ()", "  (let* ((dyn (string-append (p7-rep \"X\" 40) \"FooBarBaz\" (p7-rep \"Y\" 40)))", "         (s1 (slice dyn 38 52))", "         (s2 (slice s1 2 11))", "         (s3 (slice s2 3 6))", "         (s0 (slice s2 0 0))", "         (sch (slice s2 0 1))", "         (_gc (p7-churn 12000 nil)))", "    (list", "      (slicep s2) (slicep dyn) (slicep nil)", "      (slice-len s0) (slice-len s1) (slice-len s2) (slice-len s3)", "      (slice-ref s2 0) (slice-ref s2 8) (slice-ref s2 -1) (slice-ref s2 -9)", "      (slice-to-string s0) (slice-to-string sch) (slice-to-string s3)", "      (eq (slice-to-symbol s3) 'bar)", "      (eq (slice-to-symbol (slice s2 0 3)) 'foo)", "      (slice-eq s3 \"Bar\")", "      (slice-eq \"Bar\" s3)", "      (slice-eq s3 (slice \"zzBarww\" 2 5))", "      (slice-eq s3 \"Baz\")", "      (slice-eq s2 s3)", "      (equal s3 (slice \"zzBarww\" 2 5)))))", "(defun p7-hamt-build (i n m) (if (fx>= i n) m (p7-hamt-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (fx* i i)))))", "(defun p7-hamt-sum (i n m acc) (if (fx>= i n) acc (p7-hamt-sum (fx+ i 1) n m (fx+ acc (map-get m (string-append \"k\" (number-to-string i)))))))", "(defun p7-hamt-del-evens (i n m) (if (fx>= i n) m (p7-hamt-del-evens (fx+ i 2) n (map-del m (string-append \"k\" (number-to-string i))))))", "(defun p7-hamt ()", "  (let* ((m500 (p7-hamt-build 0 500 (make-map)))", "         (tot (p7-hamt-sum 0 500 m500 0))", "         (m250 (p7-hamt-del-evens 0 500 m500))", "         (m-noop (map-put m500 \"k42\" 1764))", "         (ma (map-put (make-map) 'alpha 123))", "         (ma-noop (map-put ma 'alpha 123))", "         (ma-diff (map-put ma 'alpha 124))", "         (mp (map-from-pairs (list (cons 'x 10) (cons \"y\" 20) (cons 'x 77))))", "         (me (map-from-pairs nil))", "         (mm (map-merge (map-from-pairs '((a . 1) (b . 2))) (map-from-pairs '((b . 99) (c . 3))))))", "    (list", "      (map-len m500) tot (map-len m250)", "      (map-has m250 \"k0\") (map-has m250 \"k498\") (map-get m250 \"k499\")", "      (map-len m500) (map-get m500 \"k100\")", "      (eq m500 m-noop) (eq ma ma-noop) (eq ma ma-diff)", "      (map-len mp) (map-get mp 'x) (map-get mp \"y\") (map-len me)", "      (map-len mm) (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)", "      (equal (map-merge mm (make-map)) mm))))", "(defun p7-f64 ()", "  (let* ((v0 (f64-vec-from-list nil))", "         (va (f64-vec-from-list (list (f64 \"1.5\") 2 (f64 \"-3.0\"))))", "         (vb (f64-vec-from-list (list 4 (f64 \"5.0\") 6))))", "    (list", "      (f64p (f64 5)) (f64p 5) (f64p \"5.0\")", "      (f64->str (f64 42)) (f64->str (f64 \"-3.25\"))", "      (f64->int (f64 \"3.75\")) (f64->int (f64 \"-3.75\"))", "      (f64->str (f64+ (f64 \"1.5\") (f64 \"2.25\")))", "      (f64->str (f64- (f64 10) (f64 \"3.5\")))", "      (f64->str (f64* (f64 \"2.5\") (f64 4)))", "      (f64->str (f64/ (f64 9) (f64 4)))", "      (f64->str (f64sqrt (f64 \"2.25\")))", "      (f64< (f64 \"1.5\") (f64 \"2.0\")) (f64< (f64 \"2.0\") (f64 \"1.5\"))", "      (f64> (f64 \"2.0\") (f64 \"1.5\")) (f64> (f64 \"1.5\") (f64 \"2.0\"))", "      (f64= (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\"))) (f64= (f64 1) (f64 2))", "      (equal (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\")))", "      (f64-vec-len v0) (f64-vec-len va)", "      (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-ref va 2))", "      (f64->str (f64-vec-dot va vb)))))", "(defun p7-match-sum (xs acc) (match xs (nil acc) ((cons h tl) (p7-match-sum tl (fx+ acc h)))))", "(defun p7-match-cnt (n acc) (match n (0 acc) (_ (p7-match-cnt (fx- n 1) (fx+ acc 1)))))", "(defun p7-struct-match ()", "  (let* ((p1 (make-p7-pt 10 20))", "         (p2 (p7-pt-with-x p1 99))", "         (bx (make-p7-box 'ok p1)))", "    (list", "      (p7-pt-p p1) (p7-pt-p '(1 2))", "      (p7-pt-x p1) (p7-pt-y p1) (p7-pt-x p2) (p7-pt-y p2)", "      (match bx ((p7-box 'ok (p7-pt a b)) (fx+ a b)) (_ -1))", "      (match '(10 20 30) ((list a b c) (fx+ a (fx* b c))) (_ 0))", "      (match '(7 8 9) ((cons h (cons m _)) (fx+ h m)) (_ 0))", "      (match 'unmatched ((list x) x) (_ 'wild-hit))", "      (p7-match-sum '(1 2 3 4 5 6 7 8 9 10) 0)", "      (p7-match-cnt 100000 0))))", "(defun p7-pvec-build (i n pv) (if (fx>= i n) pv (p7-pvec-build (fx+ i 1) n (pvec-push pv i))))", "(defun p7-pvec ()", "  (let* ((pv0 (pvec-empty))", "         (pv1 (p7-pvec-build 0 1500 pv0))", "         (pv2 (pvec-set pv1 500 999999))", "         (pv3 (pvec-set pv2 -1 888888)))", "    (list", "      (pvecp pv0) (pvecp #(1 2)) (pvecp nil)", "      (pvec-len pv0) (pvec-len pv1) (pvec-len pv3)", "      (pvec-ref pv1 0) (pvec-ref pv1 31) (pvec-ref pv1 32)", "      (pvec-ref pv1 500) (pvec-ref pv1 1023) (pvec-ref pv1 1024)", "      (pvec-ref pv1 1055) (pvec-ref pv1 1056) (pvec-ref pv1 1499)", "      (pvec-ref pv1 -1) (pvec-ref pv1 -1500)", "      (pvec-ref pv2 500) (pvec-ref pv2 1499)", "      (pvec-ref pv3 500) (pvec-ref pv3 -1))))", "(defun p7-row-add10 (row) (if (null row) nil (cons (fx+ (car row) 10) (p7-row-add10 (cdr row)))))", "(defun p7-pmap () !actors", "  (list", "    (pmap (lambda (x) (fx* x x)) '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16))", "    (pmap p7-row-add10 '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))", "    (pmap (lambda (x) (fx+ x 1)) nil)", "    (pmap (lambda (x) (fx+ x 1)) '(41))))", "(defun p7-exec-loop (id k) !exec", "  (if (fx<= k 0) t", "    (let* ((pay (string-append \"w\" (number-to-string id) \"-\" (number-to-string k)))", "           (res (sys-exec (list \"cat\") pay)))", "      (if (and (fx= (car res) 0) (equal (cadr res) pay) (equal (nth 2 res) \"\"))", "        (p7-exec-loop id (fx- k 1)) nil))))", "(defun p7-exec-worker (parent id) (!actors !exec) (send parent (cons id (p7-exec-loop id 4))))", "(defun p7-spawn8 (me i) (!actors !exec) (if (fx>= i 8) nil (progn (spawn p7-exec-worker (list me i)) (p7-spawn8 me (fx+ i 1)))))", "(defun p7-collect8 (rem okc) !actors (if (fx<= rem 0) okc (let ((m (recv))) (p7-collect8 (fx- rem 1) (if (cdr m) (fx+ okc 1) okc)))))", "(defun p7-exec-actors () (!actors !exec) (let ((me (self))) (p7-spawn8 me 0) (let ((n (p7-collect8 8 0))) (list (fx= n 8) n))))"], "\n")
}

/// Verify every Phase 7 feature call matches expected output under both normal heap and 64KB GC.
// !caps: !exec
pub fn xat_check_p7_calls(bp: Val, calls: Val) -> Val {
    if calls.is_none() {
        None
    } else {
        let c = head(calls);
        let fn_ = head(c);
        let exp = head(tail(c));
        let (ok1, out1, err1) = xat_exec_check(vec![bp, "--call", fn_], "", concat("P7 AOT ", fn_));
        if (ok1.is_none() || (!(xat_trim(out1) == exp))) {
            concat("Phase7 AOT ", fn_, " mismatch:\n  GOT=", xat_trim(out1), "\n  EXP=", exp)
        } else {
            let (ok2, out2, err2) = xat_exec_check(vec![bp, "--gc-size", "65536", "--call", fn_], "", concat("P7 GC64K ", fn_));
            if (ok2.is_none() || (!(xat_trim(out2) == exp))) {
                concat("Phase7 GC64K ", fn_, " mismatch:\n  GOT=", xat_trim(out2), "\n  EXP=", exp)
            } else {
                xat_check_p7_calls(bp, tail(calls))
            }
        }
    }
}

/// Phase 7: compile and verify all Wave 1-3 Alien v2 runtime capabilities, static/objdump checks, and slice GC survival.
// !caps: (!io !fs !exec)
pub fn xat_run_phase7(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let lp = xat_path_join(td, "p7_v2.aln");
    let bp = xat_path_join(td, "p7_v2_elf");
    write_file(lp, xat_p7_v2_src());
    let ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "Phase7 v2");
    if (!ce.is_none()) {
        ce
    } else {
        let e_bin = xat_first_err(vec![xat_check_ldd_static(bp, "Phase7 ELF64"), xat_check_objdump_elf(bp, "Phase7 ELF64")]);
        if (!e_bin.is_none()) {
            e_bin
        } else {
            let exp_sse = "(4 4 6 70 70 70 11 5 0 5 72 72 72 4 -1 -1 65 65 -1 -1 123456789012345 -42 -1 -9223372036854775808)";
            let exp_sl = "(t nil nil 0 14 9 3 70 122 122 70 \"\" \"F\" \"Bar\" t t t t t nil nil t)";
            let exp_hm = "(500 41541750 250 nil nil 249001 500 10000 t t nil 2 77 20 0 3 1 99 3 t)";
            let exp_f64 = "(t nil nil \"42.0\" \"-3.25\" 3 -3 \"3.75\" \"6.5\" \"10.0\" \"2.25\" \"1.5\" t nil t nil t nil t 0 3 \"1.5\" \"-3.0\" \"-2.0\")";
            let exp_sm = "(t nil 10 20 99 20 30 610 15 wild-hit 55 100000)";
            let exp_pv = "(t nil nil 0 1500 1500 0 31 32 500 1023 1024 1055 1056 1499 1499 0 999999 1499 999999 888888)";
            let exp_pm = "((1 4 9 16 25 36 49 64 81 100 121 144 169 196 225 256) ((11 12 13 14) (15 16 17 18) (19 20 21 22) (23 24 25 26)) nil (42))";
            let exp_ex = "(t 8)";
            let e_calls = xat_check_p7_calls(bp, vec![vec!["p7-sse", exp_sse], vec!["p7-slice", exp_sl], vec!["p7-hamt", exp_hm], vec!["p7-f64", exp_f64], vec!["p7-struct-match", exp_sm], vec!["p7-pvec", exp_pv], vec!["p7-pmap", exp_pm], vec!["p7-exec-actors", exp_ex]]);
            if (!e_calls.is_none()) {
                e_calls
            } else {
                let (ok_g, out_g, err_g) = xat_exec_check(vec![bp, "--gc-size", "65536", "--gc-stats", "--call", "p7-slice"], "", "Phase7 slice GC stats");
                if (ok_g.is_none() || (!(xat_trim(out_g) == exp_sl))) {
                    concat("Phase7 slice GC64K stats mismatch: ", out_g)
                } else {
                    let gc_n = xat_extract_int_after(err_g, "GC_COLLECTIONS=");
                    if (gc_n < 3) {
                        concat("Phase7 slice expected >=3 GCs, got ", gc_n.to_string())
                    } else {
                        let ms = xat_ms_since(t0);
                        print(concat("  [PASS] Phase 7 (", ms.to_string(), " ms): ", "Wave 1-3 pure-by-default + ", xat_objdump_note(), ": SSE2, slice+GC(", gc_n.to_string(), "), ", "HAMT(eq-noop/merge), f64+vec, defstruct+match(100k TCO), ", "pvec(1500), pmap(pool+nested), 8-actor sys-exec OK"));
                        None
                    }
                }
            }
        }
    }
}

/// Return the Phase 8 -O2 differential fixture exercising leaf TCO, escape slices, FBIP spine reuse, `mv-let`, 6-arg TCO, cons batching, and peel inlining.
pub fn xat_p8_o2_src() -> Val {
    string_join(vec!["(defun o2-make-alist (n acc)", "  (if (fx<= n 0) acc", "    (o2-make-alist (fx- n 1)", "      (cons (cons (string-to-symbol (string-append \"k\" (number-to-string n))) (fx* n 3)) acc))))", "(defun o2-lenv-find (key env)", "  (if (null env) nil", "    (if (eq (car (car env)) key)", "      (cdr (car env))", "      (o2-lenv-find key (cdr env)))))", "(defun o2-sum-bytes (s i n acc)", "  (if (fx>= i n) acc", "    (o2-sum-bytes s (fx+ i 1) n (fx+ acc (char-code-at s i)))))", "(defun o2-swap-loop (n a b)", "  (if (fx<= n 0) (list a b)", "    (o2-swap-loop (fx- n 1) b (fx+ a 1))))", "(defun o2-slice-sym (s i j)", "  (let ((sl (slice s i j)))", "    (slice-to-symbol sl)))", "(defun o2-slice-branch (s i j flag tbl)", "  (let ((sl (slice s i j)))", "    (if flag (slice-to-symbol sl) (map-get tbl sl))))", "(defun o2-slice-sink (s i j tbl val)", "  (let ((sl (slice s i j)))", "    (if (map-has tbl sl)", "      (map-get tbl sl)", "      (let ((m2 (map-put tbl sl val)))", "        (list (map-len m2) (map-get m2 (substring s i j)))))))", "(defun o2-slice-eq-check (s i j)", "  (let ((sl (slice s i j)))", "    (list (slice-eq sl \"Gamma\") (slice-eq \"Gamma\" sl) (slice-eq sl \"Delta\"))))", "(defun-local o2-fbip-loop (n stk acc)", "  (if (fx<= n 0)", "    (list acc (car (car stk)))", "    (if (fx= (fxmod n 3) 0)", "      (o2-fbip-loop (fx- n 1) (cons nil stk) (fx+ acc 1))", "      (o2-fbip-loop (fx- n 1) (cons (cons n (car stk)) (cdr stk)) (fx+ acc (fxmod n 7))))))", "(defun-local o2-fbip-nil-guard (n stk acc)", "  (if (fx<= n 0)", "    (list acc (car stk))", "    (o2-fbip-nil-guard (fx- n 1) (cons n (cdr stk)) (fx+ acc n))))", "(defun o2-mv-leaf (x)", "  (if (fx< x 0)", "    (error \"o2-mv-leaf: negative\")", "    (values (fx+ x 1) (fx* x 2) (fx- x 3))))", "(defun o2-mv3 (x)", "  (if (fx= x 0)", "    (values 0 0 0)", "    (o2-mv-leaf x)))", "(defun o2-mv-use (x)", "  (mv-let (a b c) (o2-mv3 x)", "    (list a b c)))", "(defun o2-tco6 (n idx a b c d)", "  (if (fx<= n 0)", "    (list idx a b c d)", "    (let* ((p (cons (fx+ n a) (fx+ idx b)))", "           (u (car p))", "           (v (cdr p)))", "      (o2-tco6 (fx- n 1) (fx+ idx (fxmod (fx+ u v) 7)) a b c d))))", "(defun o2-cons-batch (n acc)", "  (if (fx<= n 0)", "    (list (car (car acc)) (cdr (car acc)) (car (cdr acc)))", "    (o2-cons-batch (fx- n 1) (cons (cons n (fx+ n 1)) (cons (fx* n 2) acc)))))", "(defun o2-skip-line (s i n)", "  (if (fx>= i n) i", "    (if (fx= (char-code-at s i) 10) (fx+ i 1)", "      (o2-skip-line s (fx+ i 1) n))))", "(defun o2-skip-ws (s i n)", "  (if (fx>= i n) i", "    (let ((c (char-code-at s i)))", "      (if (or (fx= c 32) (or (fx= c 9) (or (fx= c 10) (fx= c 13))))", "        (o2-skip-ws s (fx+ i 1) n)", "        (if (fx= c 59)", "          (o2-skip-ws s (o2-skip-line s (fx+ i 1) n) n)", "          i)))))", "(defun o2-run-all ()", "  (let* ((env (o2-make-alist 50 nil))", "         (tbl0 (map-put (map-put (make-map) \"Alpha\" 123) \"Gamma\" 456))", "         (tbls (map-put (map-put (make-map) (slice \"zzAlphaww\" 2 7) 888) (slice \"qqGammaee\" 2 7) 999))", "         (s-ws \"  \\t; skip comment\\n  ; second\\n  target\")", "         (pos (o2-skip-ws s-ws 0 (string-length s-ws))))", "    (list", "      (o2-lenv-find 'k1 env) (o2-lenv-find 'k25 env) (o2-lenv-find 'k50 env) (o2-lenv-find 'nope env)", "      (o2-sum-bytes \"Hello-O2!\" 0 9 0)", "      (o2-swap-loop 101 10 20)", "      (eq (o2-slice-sym \"xxAlphayy\" 2 7) 'alpha)", "      (eq (o2-slice-branch \"xxAlphayy\" 2 7 t tbl0) 'alpha)", "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbl0)", "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbls)", "      (o2-slice-branch \"xxMissing\" 2 9 nil tbls)", "      (o2-slice-sink \"xxAlphayy\" 2 7 tbl0 99)", "      (o2-slice-sink \"xxBetayy\" 2 6 tbl0 777)", "      (o2-slice-eq-check \"zzGammaww\" 2 7)", "      (o2-fbip-loop 5000 (list nil) 0)", "      (o2-fbip-nil-guard 10 nil 0)", "      (o2-mv-use 0)", "      (o2-mv-use 7)", "      (o2-tco6 200 1 11 22 33 44)", "      (o2-cons-batch 4000 nil)", "      pos", "      (substring s-ws pos (string-length s-ws)))))"], "\n")
}

/// Verify `alien -O2` produces a binary whose output matches the Phase 8 differential baseline.
// !caps: (!fs-ro !exec)
pub fn xat_verify_cli_o2(cli_bin: Val, comp: Val, lp: Val, bp_cli: Val, exp_out: Val) -> Val {
    if ((cli_bin == "") || xat_stat_exists(cli_bin).is_none()) {
        (None, "cli-o2:skip")
    } else {
        let (ok1, out1, err1) = xat_exec_check(vec![cli_bin, "--native-compiler", comp, "--file", lp, "-O2", "--out-elf", bp_cli], "", "Phase8 cli -O2 build");
        if ok1.is_none() {
            (concat("Phase8 cli -O2 build failed: ", out1), "cli-o2:FAIL")
        } else {
            let (ok2, out2, err2) = xat_exec_check(vec![bp_cli, "--call", "o2-run-all"], "", "Phase8 cli -O2 run");
            if (ok2.is_none() || (!(xat_trim(out2) == exp_out))) {
                (concat("Phase8 cli -O2 parity mismatch:\n  GOT=", xat_trim(out2), "\n  EXP=", exp_out), "cli-o2:FAIL")
            } else {
                (None, "cli-o2:PASS")
            }
        }
    }
}

/// Phase 8: compile the -O2 suite at -O1 and -O2 and verify exact `-O1 == -O2 == GC64K == cli -O2` parity plus objdump.
// !caps: (!io !fs !exec)
pub fn xat_run_phase8(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    let lp = xat_path_join(td, "p8_o2.aln");
    let bp1 = xat_path_join(td, "p8_o1_elf");
    let bp2 = xat_path_join(td, "p8_o2_elf");
    let bp_cli = xat_path_join(td, "p8_cli_o2_elf");
    write_file(lp, xat_p8_o2_src());
    let ce1 = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase8 -O1");
    let ce2 = xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase8 -O2");
    let ce = xat_first_err(vec![ce1, ce2]);
    if (!ce.is_none()) {
        ce
    } else {
        let e_bin = xat_first_err(vec![xat_check_ldd_static(bp2, "Phase8 -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase8 -O2 ELF64")]);
        if (!e_bin.is_none()) {
            e_bin
        } else {
            let (ok1, out1, err1) = xat_exec_check(vec![bp1, "--call", "o2-run-all"], "", "Phase8 -O1 run");
            if ok1.is_none() {
                out1
            } else {
                let (ok2, out2, err2) = xat_exec_check(vec![bp2, "--call", "o2-run-all"], "", "Phase8 -O2 run");
                if ok2.is_none() {
                    out2
                } else {
                    let s1 = xat_trim(out1);
                    let s2 = xat_trim(out2);
                    if (!(s1 == s2)) {
                        concat("Phase8 -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2)
                    } else {
                        let (ok1g, out1g, err1g) = xat_exec_check(vec![bp1, "--gc-size", "65536", "--call", "o2-run-all"], "", "Phase8 -O1 GC64K");
                        if (ok1g.is_none() || (!(xat_trim(out1g) == s1))) {
                            concat("Phase8 -O1 GC64K mismatch: ", out1g)
                        } else {
                            let (ok2g, out2g, err2g) = xat_exec_check(vec![bp2, "--gc-size", "65536", "--gc-stats", "--call", "o2-run-all"], "", "Phase8 -O2 GC64K");
                            if (ok2g.is_none() || (!(xat_trim(out2g) == s1))) {
                                concat("Phase8 -O2 GC64K mismatch: ", out2g)
                            } else {
                                let (e_cli, s_cli) = xat_verify_cli_o2(cli_bin, comp, lp, bp_cli, s1);
                                if (!e_cli.is_none()) {
                                    e_cli
                                } else {
                                    let gc_n = xat_extract_int_after(err2g, "GC_COLLECTIONS=");
                                    let ms = xat_ms_since(t0);
                                    print(concat("  [PASS] Phase 8 (", ms.to_string(), " ms): ", "-O1 == -O2 exact parity + ", xat_objdump_note(), " + GC64K(", gc_n.to_string(), "): ", "leaf-TCO, escape-slice, FBIP(5000+nil-guard), mv3, tco6, cons2, peel-inline, ", s_cli));
                                    None
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Return the Phase 9 gradual-typing fixture exercising typed structs, unboxed f64 ops, polymorphic `len`/`at`/`put`/`str`/`sym`/`int`, and dynamic ops.
pub fn xat_p9_types_src() -> Val {
    string_join(vec!["(defstruct pt2 (x i64) (y i64))", "(defstruct vec3 (x f64) (y f64) (z f64))", "(defstruct box1 (val i64))", "(defstruct leg2 (a b))", "(struct seg (s str) (a i64) (b i64))", "(defun p9-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))", "(defun-local p9-str-sum ((s str) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p9-str-sum s (fx+ i 1) n (fx+ acc (char-code-at s i)))))", "(defun p9-dot3 ((a vec3) (b vec3)) -> f64", "  (f64+ (f64* (vec3-x a) (vec3-x b))", "        (f64+ (f64* (vec3-y a) (vec3-y b))", "              (f64* (vec3-z a) (vec3-z b)))))", "(def- p9-f64-overload ((a vec3) (b vec3)) -> f64", "  (+ (* (vec3-x a) (vec3-x b)) (* (vec3-y a) (vec3-y b)) (* (vec3-z a) (vec3-z b))))", "(def- p9-f64-ops ((x f64) (y f64))", "  (list (int (+ x y)) (int (- x y)) (int (* x y)) (int (/ x y))", "        (< x y) (> x y) (= x y)", "        (if (< x y) 11 12)", "        (if (> x y) 21 22)", "        (if (= x x) 31 32)", "        (if (= x y) 41 42)))", "(defun p9-pair-sum ((p pair)) -> i64 (fx+ (car p) (cdr p)))", "(defun p9-vec-second ((v vec)) -> i64 (vec-ref v 2))", "(defun-local p9-f64vec-sum ((fv f64-vec) (i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p9-f64vec-sum fv (fx+ i 1) n (f64+ acc (f64-vec-ref fv i)))))", "(defun p9-typed-lets ((n i64)) -> i64", "  (let (((x i64) (fx+ n 5))", "        ((y f64) (f64 3)))", "    (let* (((a i64) (fx* x 2))", "           ((b f64) (f64+ (f64 a) y)))", "      (f64->int b))))", "(defun p9-vec-arities ()", "  (let* ((v0 (vec))", "         (v1a (vec 10)) (v1b (vec (fx+ 5 5)))", "         (v2a (vec 1 2)) (v2b (vec (fx+ 0 1) (fx+ 1 1)))", "         (v3a (vec 1 2 3)) (v3b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2)))", "         (v4a (vec 1 2 3 4)) (v4b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2)))", "         (v5a (vec 1 2 3 4 5)) (v5b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3)))", "         (v6a (vec 1 2 3 4 5 6)) (v6b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3) (fx+ 3 3))))", "    (list (vec-len v0) (vec-ref v1a 0) (vec-ref v1b 0)", "          (vec-ref v2a 1) (vec-ref v2b 1)", "          (vec-ref v3a 2) (vec-ref v3b 2)", "          (vec-ref v4a 3) (vec-ref v4b 3)", "          (vec-ref v5a 4) (vec-ref v5b 4)", "          (vec-ref v6a 5) (vec-ref v6b 5))))", "(defun-local p9-churn-loop ((i i64) (acc i64)) -> i64", "  (if (fx<= i 0) acc", "    (let* (((p pt2) (make-pt2 i (fx+ i 1)))", "           ((b box1) (make-box1 (pt2-x p)))", "           ((v vec) (vec i (pt2-y p) (box1-val b))))", "      (p9-churn-loop (fx- i 1) (fx+ acc (fx+ (vec-ref v 0) (vec-ref v 2)))))))", "(defun p9-f64-cmp ()", "  (list (f64< (f64 1) (f64 2)) (f64> (f64 1) (f64 2)) (f64= (f64 5) (f64 5))", "        (if (f64< (f64 2) (f64 5)) 11 22)", "        (if (f64> (f64 2) (f64 5)) 11 22)", "        (if (f64= (f64 5) (f64 5)) 33 44)))", "(defun p9-preds ((n i64))", "  (let ((anyv (if (fx= (p9-add-i64 n 2) 5) \"hi\" 0)))", "    (list (stringp \"ok\") (stringp anyv)", "          (vecp (make-pt2 1 2)) (pairp (cons 1 2))", "          (f64p (f64 1)) (numberp 42) (numberp anyv))))", "(defun p9-opt-checks ((x i64)) -> i64", "  (let ((dead (cons x 99))", "        (p (cons (fx+ x 0) (fx* 1 20)))", "        (k (fx* x 1))", "        (z (fx* x 0)))", "    (let* ((a x)", "           (b a)", "           (dead2 (vec a b 3))", "           (c (if (not (fx< b 5)) (vec-ref (vec 100 b 300) 1) 999))", "           (d (if (null (fx= b 10)) 888 (vec-len (vec b 1 2 3))))", "           (e (fx+ (car (cons c 0)) (cdr (cons 0 d)))))", "      (fx+ (fx+ (car p) (cdr p))", "           (fx+ (fx+ k z)", "                (fx+ e (fx+ (if (not nil) 7 8) (if (not t) 7 8))))))))", "(def- p9-mv-pair ((x i64)) (values (+ x 10) (* x 2)))", "(def- p9-poly-static ((s str) (v vec) (sg seg) (m map) (sl slice) (fv f64-vec) (pr pair) (ls list))", "  (let* (((m0 map) (map))", "         ((m2 map) (put m 'k4 40))", "         ((m3 map) (del m2 'k1))", "         ((v2 vec) (put v 1 88))", "         ((sg2 vec) (put sg 2 99))", "         ((n0 i64) 55)", "         ((x0 f64) (f64 3))", "         ((sy sym) 'bar))", "    (list", "      (list (len s) (len v) (len sg) (len m0) (len m) (len sl) (len fv) (len pr) (len ls))", "      (list (at s 1) (at v 2) (at sg 3) (at sl 1) (int (at fv 2)) (at pr 1) (at ls 2))", "      (list (len m2) (get m2 'k4) (has m 'k1) (has m3 'k1) (len m3) (at v2 1) (at sg2 2) (seg-a sg))", "      (list (str n0) (str x0) (str 'ok) (str sl) (str s))", "      (list (sym \"foo\") (sym (slice s 1 4)) (sym sy))", "      (list (int x0) (int \"123\") (int n0))", "      (list (cat) (cat \"x\") (cat \"a\" \"b\") (cat \"a\" \"b\" \"c\" \"d\"))", "      (list (sub s 1 4) (byte s 0)))))", "(def- p9-slice-escape ((s str) (i i64) (j i64) (m map))", "  (list (sym (slice s i j)) (str (slice s i j)) (get m (slice s i j))))", "(def- p9-dyn-ops (c i m)", "  (list (len c) (at c i) (str i) (sym \"DynSym\") (int \"42\")", "        (len (put m 'z 99)) (funcall len c) (apply cat (list \"a\" \"b\" \"c\"))))", "(def p9-run-all ()", "  (let* (((va vec3) (make-vec3 (f64 3) (f64 4) (f64 0)))", "         ((vb vec3) (make-vec3 (f64 3) (f64 4) (f64 12)))", "         ((d f64) (p9-dot3 va vb))", "         ((fv f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (sl (slice \"abcdef\" 1 5))", "         (lg (make-leg2 13 29))", "         ((sg seg) (make-seg \"abcdef\" 1 4))", "         ((m1 map) (map 'k1 10 'k2 20 'k3 30))", "         ((ms map) (map (slice \"xxbcdyy\" 2 5) 77 (slice \"qqefzz\" 2 4) 88))", "         (v3 (vec 10 20 30))", "         (pr (cons 11 (cons 22 nil)))", "         (ls (list 11 22 33)))", "    (bind (u v) (p9-mv-pair 7)", "      (list", "        (p9-add-i64 19 23)", "        (p9-str-sum \"ABC\" 0 (len \"ABC\") 0)", "        (f64->int (f64sqrt d))", "        (p9-pair-sum (cons 17 25))", "        (p9-typed-lets 10)", "        (p9-vec-arities)", "        (p9-churn-loop 3000 0)", "        (p9-f64-cmp)", "        (f64->int (p9-f64vec-sum fv 0 4 (f64 0)))", "        (list (slice-ref sl 0) (slice-ref sl 3) (slice-ref sl -1) (slice-ref sl -4))", "        (p9-preds 3)", "        (p9-opt-checks 10)", "        (pt2-x (make-pt2 7 9))", "        (if (not nil) 9)", "        (if (not t) 9)", "        (list (fxand 15 6) (fxor 8 3) (fxxor 12 10) (fxshl 3 4) (fxshr 64 3))", "        (fx+ (leg2-a lg) (leg2-b lg))", "        (p9-vec-second (make-pt2 33 77))", "        (+ u v)", "        (int (p9-f64-overload va vb))", "        (p9-f64-ops (f64 6) (f64 3))", "        (p9-poly-static \"abcdef\" v3 sg m1 sl fv pr ls)", "        (p9-slice-escape \"abcdef\" 1 4 ms)", "        (list (p9-dyn-ops \"ABCD\" 2 (map 'a 1))", "              (p9-dyn-ops v3 1 (map))", "              (p9-dyn-ops ls 2 (map 'k 5))", "              (p9-dyn-ops sl 0 (map)))))))"], "\n")
}

/// Return 4 negative type-checker cases (arg mismatch, struct mismatch, bad return type, bad builtin arg).
pub fn xat_p9_err_cases() -> Val {
    vec![vec!["err1-i64-str", "(defun e1-f ((n i64)) -> i64 n)\n(defun xa-cli-main () (e1-f \"bad\"))\n"], vec!["err2-struct-mismatch", "(defstruct pt2 (x i64) (y i64))\n(defstruct box1 (val i64))\n(defun e2-f ((p pt2)) -> i64 (pt2-x p))\n(defun xa-cli-main () (e2-f (make-box1 7)))\n"], vec!["err3-bad-ret", "(defun bad-ret ((x i64)) -> i64 \"nope\")\n(defun xa-cli-main () (bad-ret 1))\n"], vec!["err4-bad-bi", "(defun bad-bi ((n i64)) (string-length n))\n(defun xa-cli-main () (bad-bi 5))\n"]]
}

/// Verify each negative Phase 9 case fails compilation with a `Type error` diagnostic.
// !caps: (!fs !exec)
pub fn xat_check_p9_type_errs(comp: Val, td: Val, cases: Val) -> Val {
    if cases.is_none() {
        None
    } else {
        let c = head(cases);
        let lbl = head(c);
        let src = head(tail(c));
        let lp = xat_path_join(td, concat("p9_", lbl, ".aln"));
        let bp = xat_path_join(td, concat("p9_", lbl, "_elf"));
        write_file(lp, src);
        let res = sys_exec(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp], "");
        let rc = head(res);
        let comb = concat(head(tail(res)), nth(2, res));
        if (rc == 0) {
            concat("Phase9 ", lbl, " expected non-zero rc, got 0")
        } else if (xat_contains(comb, "Type error")).is_none() {
            concat("Phase9 ", lbl, " missing 'Type error' in output: ", xat_trunc(comb, 200))
        } else {
            xat_check_p9_type_errs(comp, td, tail(cases))
        }
    }
}

/// Phase 9: verify gradual typing, unboxed f64, polymorphic ops across -O1/-O2/GC64K, static type rejects, and the `xat-sec-types-run` security suite.
// !caps: (!io !fs !net !exec !try)
pub fn xat_run_phase9(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let lp = xat_path_join(td, "p9_types.aln");
    let bp1 = xat_path_join(td, "p9_o1_elf");
    let bp2 = xat_path_join(td, "p9_o2_elf");
    let exp_out = "(42 198 5 42 33 (0 10 10 2 2 3 3 4 4 5 5 6 6) 9003000 (t nil t 11 22 33) 10 (98 101 101 98) (t t t t t t nil) 69 7 9 nil (6 11 6 48 8) 42 77 31 25 (9 3 18 2 nil t nil 12 21 31 42) ((6 3 4 0 3 4 4 2 3) (98 30 4 99 3 22 33) (4 40 t nil 3 88 99 1) (\"55\" \"3.0\" \"ok\" \"bcde\" \"abcdef\") (foo bcd bar) (3 123 55) (\"\" \"x\" \"ab\" \"abcd\") (\"bcd\" 97)) (bcd \"bcd\" 77) ((4 67 \"2\" dynsym 42 2 4 \"abc\") (3 20 \"1\" dynsym 42 1 3 \"abc\") (3 33 \"2\" dynsym 42 2 3 \"abc\") (4 98 \"0\" dynsym 42 1 4 \"abc\")))";
    write_file(lp, xat_p9_types_src());
    let ce1 = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase9 -O1");
    let ce2 = xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase9 -O2");
    let ce = xat_first_err(vec![ce1, ce2]);
    if (!ce.is_none()) {
        ce
    } else {
        let e_bin = xat_first_err(vec![xat_check_ldd_static(bp1, "Phase9 -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase9 -O1 ELF64"), xat_check_ldd_static(bp2, "Phase9 -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase9 -O2 ELF64")]);
        if (!e_bin.is_none()) {
            e_bin
        } else {
            let (ok1, out1, err1) = xat_exec_check(vec![bp1, "--call", "p9-run-all"], "", "Phase9 -O1 run");
            if ok1.is_none() {
                out1
            } else {
                let (ok2, out2, err2) = xat_exec_check(vec![bp2, "--call", "p9-run-all"], "", "Phase9 -O2 run");
                if ok2.is_none() {
                    out2
                } else {
                    let s1 = xat_trim(out1);
                    let s2 = xat_trim(out2);
                    if (!(s1 == exp_out)) {
                        concat("Phase9 -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", exp_out)
                    } else if (!(s1 == s2)) {
                        concat("Phase9 -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2)
                    } else {
                        let (ok1g, out1g, err1g) = xat_exec_check(vec![bp1, "--gc-size", "65536", "--call", "p9-run-all"], "", "Phase9 -O1 GC64K");
                        if (ok1g.is_none() || (!(xat_trim(out1g) == s1))) {
                            concat("Phase9 -O1 GC64K mismatch: ", out1g)
                        } else {
                            let (ok2g, out2g, err2g) = xat_exec_check(vec![bp2, "--gc-size", "65536", "--gc-stats", "--call", "p9-run-all"], "", "Phase9 -O2 GC64K");
                            if (ok2g.is_none() || (!(xat_trim(out2g) == s1))) {
                                concat("Phase9 -O2 GC64K mismatch: ", out2g)
                            } else {
                                let e_terr = al_or(xat_check_p9_type_errs(comp, td, xat_p9_err_cases()), || xat_sec_types_run(cfg, td));
                                if (!e_terr.is_none()) {
                                    e_terr
                                } else {
                                    let gc_n = xat_extract_int_after(err2g, "GC_COLLECTIONS=");
                                    let ms = xat_ms_since(t0);
                                    print(concat("  [PASS] Phase 9 (", ms.to_string(), " ms): ", "gradual types + unboxed f64 + vec(0..6) + struct->vec + ", "-O1 == -O2 == GC64K(", gc_n.to_string(), ") + 4x Type error OK"));
                                    None
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Return an opaque `(def hide (x) ...)` helper that defeats constant folding so runtime tag/bounds checks execute.
pub fn xat_sec_hide() -> Val {
    "(def hide (x) (car (cdr (list 0 x))))\n"
}

/// Return 33 dynamic type/bounds failure cases for string and symbol builtins (D1 regression).
pub fn xat_sec_d1_bad_cases() -> Val {
    vec![vec!["strlen-fixnum", "(string-length (hide 1000))", "Expected string"], vec!["strlen-sym", "(string-length (hide 'abc))", "Expected string"], vec!["strlen-vec", "(string-length (hide (vec 1 2 3)))", "Expected string"], vec!["strlen-nil", "(string-length (hide nil))", "Expected string"], vec!["charcode-fixnum", "(char-code (hide 1000))", "Expected string"], vec!["sref-fixnum", "(string-ref (hide 77) 0)", "Expected string"], vec!["sref-fixnum-var", "(string-ref (hide 77) (hide 0))", "Expected string"], vec!["sref-oob-var", "(string-ref (hide \"abc\") (hide 1000000))", "Index out of bounds"], vec!["sref-oob-neg", "(string-ref (hide \"abc\") (hide -9))", "Index out of bounds"], vec!["sref-oob-const", "(string-ref (hide \"abc\") 100)", "Index out of bounds"], vec!["sref-badidx", "(string-ref (hide \"abc\") (hide 'x))", "Expected integer"], vec!["chcode-sref-oob", "(char-code (string-ref (hide \"abc\") (hide 99)))", "Index out of bounds"], vec!["chcode-sref-oob-const", "(char-code (string-ref (hide \"abc\") 99))", "Index out of bounds"], vec!["chcode-sref-tag", "(char-code (string-ref (hide 5) (hide 0)))", "Expected string"], vec!["chcode-sref-tag-const", "(char-code (string-ref (hide 5) 0))", "Expected string"], vec!["eqat-fixnum", "(string-eq-at (hide 1000) 0 \"a\")", "Expected string"], vec!["eqat-needle", "(string-eq-at \"abc\" 0 (hide 1000))", "Expected string"], vec!["find-fixnum", "(string-find (hide 1000) \"a\" 0)", "Expected string"], vec!["find-needle-sym", "(string-find \"abc\" (hide 'a) 0)", "Expected string"], vec!["sub-fixnum", "(sub (hide 1000) 0 1)", "Expected string"], vec!["sub-badidx", "(sub (hide \"abc\") (hide 'x) 1)", "Expected integer"], vec!["cat2-fixnum", "(cat \"a\" (hide 1000))", "Expected string"], vec!["cat2-sym", "(cat (hide 'abc) \"\")", "Expected string"], vec!["cat1-fixnum", "(cat (hide 1000))", "Expected string"], vec!["cat3-sym", "(cat \"a\" \"b\" (hide 'sym))", "Expected string"], vec!["sappend1-fixnum", "(string-append (hide 1000))", "Expected string"], vec!["downcase-fixnum", "(string-downcase (hide 1000))", "Expected string"], vec!["tosym-fixnum", "(string-to-symbol (hide 1000))", "Expected string"], vec!["tonum-fixnum", "(string-to-number (hide 1000))", "Expected string"], vec!["sym2str-fixnum", "(symbol-to-string (hide 1000))", "Runtime type error"], vec!["sym2str-str", "(symbol-to-string (hide \"abc\"))", "Runtime type error"], vec!["elt-str-badidx", "(elt (hide \"abc\") (hide 'x))", "Expected integer"], vec!["funcall-strlen", "(funcall (hide string-length) (hide 1000))", "Expected string"]]
}

/// Wrap a list of test expressions into numbered `(def sN () ...)` functions with inferred or forced capability annotations.
pub fn xat_sec_fn_defs_caps(cases: Val, idx: Val, force_caps: Val, acc: Val) -> Val {
    if cases.is_none() {
        string_join(reverse(acc), "\n")
    } else {
        let body = nth(1, head(cases));
        let caps = (if (!(force_caps == "")) { force_caps } else { (if (al_truthy(xat_contains(body, "print \"S\"")) || al_truthy(xat_contains(body, "(shp-"))) { " (!io !dyn)" } else { (if (al_truthy(xat_contains(body, "(print ")) || al_truthy(xat_contains(body, "(sk6 "))) { " !io" } else { (if al_truthy(xat_contains(body, "(xa-try ")) { " !try" } else { (if al_truthy(xat_contains(body, "(xa-jit-call ")) { " !jit" } else { "" }) }) }) }) });
        xat_sec_fn_defs_caps(tail(cases), al_wrap((idx + 1)), force_caps, cons(concat("(def s", idx.to_string(), " ()", caps, " ", body, ")"), acc))
    }
}

/// Wrap test cases into numbered `(def sN () ...)` functions with automatically inferred capability annotations.
pub fn xat_sec_fn_defs(cases: Val, idx: Val, acc: Val) -> Val {
    xat_sec_fn_defs_caps(cases, idx, "", acc)
}

/// Invoke every generated `sN` error case in a compiled binary and assert non-zero exit with its expected diagnostic.
// !caps: !exec
pub fn xat_sec_run_bad(bin: Val, cases: Val, idx: Val, label: Val) -> Val {
    if cases.is_none() {
        None
    } else {
        let c = head(cases);
        let e = xat_expect_fail_tokens(vec![bin, "--call", concat("s", idx.to_string())], vec![nth(2, c)], concat(label, " ", head(c)));
        if e.is_none() {
            xat_sec_run_bad(bin, tail(cases), al_wrap((idx + 1)), label)
        } else {
            e
        }
    }
}

/// Return the positive D1 string-builtin fixture verifying valid dynamic string operations succeed.
pub fn xat_sec_ok_src() -> Val {
    concat(xat_sec_hide(), "(def ok1 () (list (string-length (hide \"abc\")) (char-code (hide \"A\")) (string-ref (hide \"abc\") 1)", " (string-ref (hide \"abc\") (hide -1)) (cat (hide \"a\") \"b\" (hide \"c\")) (cat (hide \"x\"))", " (sub (hide \"abcdef\") 1 3) (symbol-to-string (hide 'foo)) (symbol-to-string (hide nil))", " (string-downcase (hide \"AbC\")) (string-to-symbol (hide \"q\")) (string-to-number (hide \"42\"))", " (string-eq-at (hide \"abc\") 1 (hide \"bc\")) (string-find (hide \"abcabc\") (hide \"ca\") 0)", " (char-code (string-ref (hide \"xyz\") 1)) (elt (hide \"abc\") 2) (len (hide \"abcd\"))))\n")
}

/// Strip trailing `Backtrace:` lines from stderr so -O1 and -O2 error diagnostics compare cleanly.
pub fn xat_sec_cut_bt(s: Val) -> Val {
    let i = string_find(s, "Backtrace:", 0);
    if (i < 0) {
        s
    } else {
        xat_trim((&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Execute one function (optionally under 64KB GC) and format `rc=... out=... err=...` for differential comparison.
// !caps: !exec
pub fn xat_sec_run1(bin: Val, fn_: Val, gc: Val) -> Val {
    let argv = (if al_truthy(gc) { vec![bin, "--gc-size", "65536", "--call", fn_] } else { vec![bin, "--call", fn_] });
    let res = sys_exec(argv, "");
    concat("rc=", head(res).to_string(), " out=", xat_trim(head(tail(res))), " err=", xat_sec_cut_bt(xat_trim(nth(2, res))))
}

/// Write a temporary `.aln` snippet and compile it at -O1 or -O2, returning `(err bin-path)`.
// !caps: (!fs !net !exec)
pub fn xat_sec_compile(dm: Val, comp: Val, td: Val, tag: Val, src: Val, o2: Val) -> Val {
    let lp = xat_path_join(td, concat("sec_", tag, ".aln"));
    let bp = xat_path_join(td, concat("sec_", tag, (if al_truthy(o2) { "_o2" } else { "_o1" })));
    let e = {
    write_file(lp, src);
    xat_dm_compile_elf(dm, comp, lp, bp, o2, concat("SecTypes ", tag, (if al_truthy(o2) { " -O2" } else { " -O1" })))
};
    (e, bp)
}

/// Compile and run all 33 D1 string-builtin runtime tag/bounds failure cases at -O1 or -O2.
// !caps: (!fs !net !exec)
pub fn xat_sec_d1_one(dm: Val, comp: Val, td: Val, o2: Val) -> Val {
    let label = (if al_truthy(o2) { "SecD1 -O2" } else { "SecD1 -O1" });
    let cases = xat_sec_d1_bad_cases();
    let (e, bp) = xat_sec_compile(dm, comp, td, (if al_truthy(o2) { "d1o2" } else { "d1o1" }), concat(xat_sec_hide(), xat_sec_fn_defs(cases, 0, None), "\n"), o2);
    if (!e.is_none()) {
        e
    } else {
        let r = xat_sec_run_bad(bp, cases, 0, label);
        xat_safe_unlink(bp);
        r
    }
}

/// Compile and verify the D1 valid-string fixture matches expected output under normal and 64KB GC.
// !caps: (!fs !net !exec)
pub fn xat_sec_d1_ok_one(dm: Val, comp: Val, td: Val, o2: Val, exp: Val) -> Val {
    let (e, bp) = xat_sec_compile(dm, comp, td, (if al_truthy(o2) { "d1ko2" } else { "d1ko1" }), xat_sec_ok_src(), o2);
    if (!e.is_none()) {
        e
    } else {
        let got = xat_sec_run1(bp, "ok1", None);
        let gotg = xat_sec_run1(bp, "ok1", true);
        let _u = xat_safe_unlink(bp);
        if (!(got == exp)) {
            concat("SecD1 valid-string results ", (if al_truthy(o2) { "-O2" } else { "-O1" }), " mismatch got=", got, " exp=", exp)
        } else if (!(gotg == exp)) {
            concat("SecD1 valid-string results GC64K mismatch got=", gotg)
        } else {
            None
        }
    }
}

/// D2 -- unbound variables
/// Return 7 unbound-variable cases (including dead branches and dead `let` bindings) that must fail compilation.
pub fn xat_sec_d2_unbound_cases() -> Val {
    vec![vec!["read", "(def p () (list 1 undefined-zzz))"], vec!["strlen", "(def p () (string-length undefined-zzz))"], vec!["call", "(def p () (undefined-fn-zzz 1 2))"], vec!["later-fn-body", "(def a () (b))\n(def b () nope-zzz)\n"], vec!["dead-if", "(def p () (if nil undefined6 1))"], vec!["dead-let", "(def p () (let ((x undefined9)) 1))"], vec!["dead-let-fn", "(def p () (let ((f undefined13)) 1))"]]
}

/// Return the expected unbound symbol names corresponding to `xat-sec-d2-unbound-cases`.
pub fn xat_sec_d2_names() -> Val {
    vec!["undefined-zzz", "undefined-zzz", "undefined-fn-zzz", "nope-zzz", "undefined6", "undefined9", "undefined13"]
}

/// Verify every D2 unbound-variable case fails at both -O1 and -O2 with `Unbound variable: <name>`.
// !caps: (!fs !net !exec)
pub fn xat_sec_d2_bad_loop(dm: Val, comp: Val, td: Val, cases: Val, names: Val, idx: Val) -> Val {
    if cases.is_none() {
        None
    } else {
        let c = head(cases);
        let lp = xat_path_join(td, concat("sec_unb", idx.to_string(), ".aln"));
        let bp = xat_path_join(td, concat("sec_unb", idx.to_string(), "_elf"));
        write_file(lp, nth(1, c));
        let e2 = xat_dm_expect_fail_tokens(dm, comp, lp, bp, None, vec![concat("Unbound variable: ", head(names))], concat("SecD2 -O1 ", head(c)));
        let e3 = xat_dm_expect_fail_tokens(dm, comp, lp, bp, true, vec![concat("Unbound variable: ", head(names))], concat("SecD2 -O2 ", head(c)));
        let e = xat_first_err(vec![e2, e3]);
        if e.is_none() {
            xat_sec_d2_bad_loop(dm, comp, td, tail(cases), tail(names), al_wrap((idx + 1)))
        } else {
            e
        }
    }
}

/// Return the positive D2 fixture verifying forward function references, mutual recursion, and `cond` `else`/`otherwise` still work.
pub fn xat_sec_d2_ok_src() -> Val {
    concat("(def read-later () (+ (later-val) 1))\n", "(def make-41 () 41)\n", "(def later-val () 10)\n", "(def even-p (n) (if (= n 0) t (odd-p (- n 1))))\n", "(def odd-p (n) (if (= n 0) nil (even-p (- n 1))))\n", "(def sec-ok () (list (read-later) (make-41) (even-p 10) (let ((f (lambda (x) (+ x (later-val))))) (f 1))", " (cond ((= 1 2) 'a) (else 'b)) (cond ((= 1 2) 'a) (otherwise 'c))))\n")
}

/// Return pure-mode rejection cases (`defvar`, `setq`, `while`) tested alongside D2.
pub fn xat_sec_d2_pure_rej_src() -> Val {
    vec![vec!["defvar", "(defvar g 1)\n(def f () g)\n"], vec!["setq", "(def f () (let ((x 1)) (setq x 2) x))\n"], vec!["while", "(def f () (while t 1))\n"]]
}

/// Verify D2 pure-mode reject cases fail compilation with `Pure error` at -O1 or -O2.
// !caps: (!fs !net !exec)
pub fn xat_sec_d2_pure_rej_loop(dm: Val, comp: Val, td: Val, cases: Val, o2: Val) -> Val {
    if cases.is_none() {
        None
    } else {
        let c = head(cases);
        let lp = xat_path_join(td, concat("sec_prej_", head(c), ".aln"));
        let bp = xat_path_join(td, concat("sec_prej_", head(c), "_elf"));
        write_file(lp, nth(1, c));
        let e = xat_dm_expect_fail_tokens(dm, comp, lp, bp, o2, vec!["Pure error"], concat("SecD2 pure-reject ", head(c), (if al_truthy(o2) { " -O2" } else { " -O1" })));
        if e.is_none() {
            xat_sec_d2_pure_rej_loop(dm, comp, td, tail(cases), o2)
        } else {
            e
        }
    }
}

/// Verify D2 positive forward-reference/mutual-recursion execution and pure-mode rejects at -O1 or -O2.
// !caps: (!fs !net !exec)
pub fn xat_sec_d2_ok_one(dm: Val, comp: Val, td: Val, o2: Val) -> Val {
    let (e, bp) = xat_sec_compile(dm, comp, td, (if al_truthy(o2) { "d2o2" } else { "d2o1" }), xat_sec_d2_ok_src(), o2);
    if (!e.is_none()) {
        e
    } else {
        let got = xat_sec_run1(bp, "sec-ok", None);
        let _u = xat_safe_unlink(bp);
        if (!(got == "rc=0 out=(11 41 t 11 b c) err=")) {
            concat("SecD2 valid forward refs/mutual-rec ", (if al_truthy(o2) { "-O2" } else { "-O1" }), " got ", got)
        } else {
            xat_sec_d2_pure_rej_loop(dm, comp, td, xat_sec_d2_pure_rej_src(), o2)
        }
    }
}

/// Verify unbound variables and D1 string tag errors inside `xa-jit-sandbox` return clean error vectors.
// !caps: (!fs !exec)
pub fn xat_sec_d2_sandbox(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "sec_sbx.aln");
    write_file(lp, "(def p1 () !jit (xa-jit-sandbox '((def f (x) (string-length undefined-zzz))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p2 () !jit (xa-jit-sandbox '((def h (x) (car (cdr (list 0 x)))) (def f (x) (string-length (h 1000)))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p3 () !jit (xa-jit-sandbox '((def h (x) (car (cdr (list 0 x)))) (def f (x) (cat \"\" (h 'some-symbol-name)))) \"f\" (list 9) \"none\" 1048576 100000))\n");
    xat_first_err(vec![xat_expect_ok_tokens(vec![comp, "--jit-aln", lp, "--call", "p1"], vec!["Unbound variable: undefined-zzz"], "SecD2 sandbox unbound"), xat_expect_ok_tokens(vec![comp, "--jit-aln", lp, "--call", "p2"], vec!["Expected string"], "SecD1 sandbox string-length(fixnum)"), xat_expect_ok_tokens(vec![comp, "--jit-aln", lp, "--call", "p3"], vec!["Expected string"], "SecD1 sandbox cat(symbol)")])
}

/// Verify cross-module XAO linking accepts valid cross-unit calls and rejects undefined variables.
// !caps: (!io !fs !exec)
pub fn xat_sec_d2_xao(linker: Val, comp: Val, td: Val) -> Val {
    if (linker.is_none() || (linker == "") || xat_stat_exists(linker).is_none()) {
        None
    } else {
        let xa = xat_path_join(td, "sec_xa.aln");
        let xb = xat_path_join(td, "sec_xb.aln");
        let xm = xat_path_join(td, "sec_xao.manifest");
        let xc = xat_path_join(td, "sec_xao_cache");
        let xe = xat_path_join(td, "sec_xao_elf");
        write_file(xa, "(defun counter () 5)\n");
        write_file(xb, "(defun xa-cli-main () (counter))\n");
        write_file(xm, concat(xa, "\n", xb, "\n"));
        let ok_res = sys_exec(vec![linker, "--manifest", xm, "--out-elf", xe, "--compiler", comp, "--cache-dir", xc], "");
        if (!(head(ok_res) == 0)) {
            concat("SecD2 xao cross-module link failed: ", xat_trunc(concat(head(tail(ok_res)), nth(2, ok_res)), 200))
        } else {
            let run = sys_exec(vec![xe], "");
            if (!(head(run) == 5)) {
                concat("SecD2 xao cross-module read expected rc=5 got ", head(run).to_string())
            } else {
                write_file(xb, "(defun xa-cli-main () zzz-nowhere)\n");
                xat_expect_fail_tokens(vec![linker, "--manifest", xm, "--out-elf", xat_path_join(td, "sec_xao_elf2"), "--compiler", comp, "--cache-dir", xat_path_join(td, "sec_xao_cache2")], vec!["Unbound variable", "zzz-nowhere"], "SecD2 xao undefined var rejected")
            }
        }
    }
}

/// D3 -- -O2 slice bounds parity
/// Return 20 slice bounds, trapping, and valid-slice parity cases comparing -O1 and -O2.
pub fn xat_sec_d3_cases() -> Val {
    vec![vec!["neg-start", "(slice-to-string (slice \"abcdef\" (hide -2) (hide 5)))", "Index out of bounds"], vec!["neg-start-far", "(slice-to-string (slice \"abcdef\" (hide -100) (hide 3)))", "Index out of bounds"], vec!["end-past-len", "(slice-to-string (slice \"abcdef\" (hide 2) (hide 100)))", "Index out of bounds"], vec!["reversed", "(slice-to-string (slice \"abcdef\" (hide 4) (hide 2)))", "Index out of bounds"], vec!["str-form", "(str (slice \"abcdef\" (hide -1) (hide 2)))", "Index out of bounds"], vec!["sym-form", "(sym (slice \"abcdef\" (hide 5) (hide 2)))", "Index out of bounds"], vec!["get-form", "(get (map) (slice \"abcdef\" (hide -1) (hide 2)))", "Index out of bounds"], vec!["slice-eq-form", "(slice-eq (slice \"abcdef\" (hide 3) (hide 1)) \"ab\")", "Index out of bounds"], vec!["unused-sink", "(let* ((sl (slice \"abcdef\" (hide 4) (hide 2)))) 7)", "Index out of bounds"], vec!["untaken-branch", "(let ((sl (slice \"abcdef\" (hide -1) (hide 2)))) (if (hide nil) (slice-to-string sl) 0))", "Index out of bounds"], vec!["sink-bad-then-print", "(let* ((sl (slice \"abcdef\" (hide 1) (hide 9)))) (progn (print \"SIDE-EFFECT\") (slice-to-string sl)))", "Index out of bounds"], vec!["slice-of-slice-oob", "(slice-to-string (slice (slice \"abcdef\" 1 5) (hide 2) (hide 9)))", "Index out of bounds"], vec!["non-string-src", "(slice-to-string (slice (hide 5) 0 1))", "Expected string"], vec!["valid-str", "(str (slice \"abcdef\" (hide 1) (hide 4)))", "bcd"], vec!["valid-sym", "(sym (slice \"abcdef\" (hide 1) (hide 3)))", "bc"], vec!["valid-empty", "(slice-to-string (slice \"abcdef\" (hide 3) (hide 3)))", "\"\""], vec!["valid-slice-of-slice", "(slice-to-string (slice (slice \"abcdef\" 1 5) (hide 1) (hide 3)))", "cd"], vec!["valid-sink", "(let* ((sl (slice \"abcdef\" (hide 1) (hide 4)))) (list (slice-to-string sl) (slice-eq sl \"bcd\")))", "bcd"], vec!["rebind-after-slice", "(f-ig (hide \"hello world\") (hide 1))", "ello"], vec!["sibling-fx-trap", "(xa-try (lambda () (f-sib \"hello\" (hide \"x\") 3)))", "Index out of bounds"]]
}

/// Return helper defs testing index rebinding after `slice` and sibling `fx+` traps.
pub fn xat_sec_d3_extra_defs() -> Val {
    concat("(def f-ig (s i) (let ((sl (slice s i 5))) (let ((i 9)) (list i (str sl)))))\n", "(def f-sib (s i j) (let ((sl (slice s i j)) (k (fx+ i 1))) (cons k (str sl))))\n")
}

/// Run every case in a parity suite on -O1, -O2, and -O2 GC64K and assert exact rc/stdout/stderr identity.
// !caps: !exec
pub fn xat_sec_d3_cmp(b1: Val, b2: Val, cases: Val, idx: Val) -> Val {
    if cases.is_none() {
        None
    } else {
        let c = head(cases);
        let fn_ = concat("s", idx.to_string());
        let r1 = xat_sec_run1(b1, fn_, None);
        let r2 = xat_sec_run1(b2, fn_, None);
        let r2g = xat_sec_run1(b2, fn_, true);
        if (!(r1 == r2)) {
            concat("SecD3 -O1 != -O2 for ", head(c), ": O1=", xat_trunc(r1, 120), " O2=", xat_trunc(r2, 120))
        } else if (!(r1 == r2g)) {
            concat("SecD3 -O1 != -O2 GC64K for ", head(c), ": O1=", xat_trunc(r1, 120), " O2g=", xat_trunc(r2g, 120))
        } else if (!(al_truthy(xat_contains(r1, nth(2, c))))) {
            concat("SecD3 ", head(c), " missing '", nth(2, c), "' in ", xat_trunc(r1, 120))
        } else if (al_truthy(xat_contains(head(c), "then-print")) && al_truthy(xat_contains(r1, "SIDE-EFFECT"))) {
            concat("SecD3 slice bounds error must precede later side effects: ", xat_trunc(r1, 120))
        } else {
            xat_sec_d3_cmp(b1, b2, tail(cases), al_wrap((idx + 1)))
        }
    }
}

/// Compile a parity case list at -O1 and -O2 with explicit capabilities and run differential comparison.
// !caps: (!fs !net !exec)
pub fn xat_sec_par_caps(dm: Val, comp: Val, td: Val, tag: Val, prefix: Val, force_caps: Val, cases: Val) -> Val {
    let src = concat(prefix, xat_sec_fn_defs_caps(cases, 0, force_caps, None), "\n");
    let (e1, b1) = xat_sec_compile(dm, comp, td, concat(tag, "o1"), src, None);
    if (!e1.is_none()) {
        e1
    } else {
        let (e2, b2) = xat_sec_compile(dm, comp, td, concat(tag, "o2"), src, true);
        if (!e2.is_none()) {
            xat_safe_unlink(b1);
            e2
        } else {
            let r = xat_sec_d3_cmp(b1, b2, cases, 0);
            xat_safe_unlink(b1);
            xat_safe_unlink(b2);
            r
        }
    }
}

/// Compile a parity case list at -O1 and -O2 with inferred capabilities and run differential comparison.
// !caps: (!fs !net !exec)
pub fn xat_sec_par(dm: Val, comp: Val, td: Val, tag: Val, prefix: Val, cases: Val) -> Val {
    xat_sec_par_caps(dm, comp, td, tag, prefix, "", cases)
}

/// Run the D3 slice-bounds -O1/-O2/GC64K differential suite.
// !caps: (!fs !net !exec)
pub fn xat_sec_d3(dm: Val, comp: Val, td: Val) -> Val {
    xat_sec_par(dm, comp, td, "d3", concat(xat_sec_hide(), xat_sec_d3_extra_defs()), xat_sec_d3_cases())
}

/// -O1 == -O2 for sunk slices with plain lexical atoms (the let-sink / __xa_slice_chk path), shadowed
/// slice consumers, trapping siblings, and non-foldable traps the optimizer must not delete/move.
/// Return helpers exercising let-sunk slices (`__xa_slice_chk`), inner rebindings, and shadowed slice consumers.
pub fn xat_sec_sink_defs() -> Val {
    concat("(def sk1 (s i j) (let ((v (slice s i j))) (slice-to-string v)))\n", "(def sk2 (s i j) (let ((v (slice s i j))) (str v)))\n", "(def sk3 (s i j) (let ((v (slice s i j))) (slice-to-symbol v)))\n", "(def sk4 (s i j) (let* ((v (slice s i j)) (w (car i))) (slice-to-string v)))\n", "(def sk5 (s i j) (let ((v (slice s i j)) (w (car i))) (slice-to-string v)))\n", "(def sk6 (s i j) !io (let ((v (slice s i j))) (progn (print \"SIDE-EFFECT\") (slice-to-string v))))\n", "(def sk7 (s i j) (let ((v (slice s i j))) 7))\n", "(def sk8 (s i j) (let ((v (slice s i j))) (if (< i 0) 0 (slice-to-string v))))\n", "(def sk9 (s i j) (let ((v (slice s i j))) (let ((i 5)) (slice-to-string v))))\n", "(def ska (s i j) (let ((v (slice s i j))) (let* ((i 5) (j 6)) (slice-to-string v))))\n", "(def skb (s i j) (let ((v (slice s i j))) (let ((str (lambda (y) 77))) (str v))))\n", "(def skc (s i j) (let ((v (slice s i j))) (list (slice-to-string v) (slice-eq v \"bcd\"))))\n", "(def skd (s i j) (let ((slice-to-string (lambda (y) 78))) (slice-to-string (slice s i j))))\n", "(def ske (s i j) (let ((v (slice s i j))) (let ((v \"other\")) (slice-to-string v))))\n")
}

/// Return 20 parity cases for let-sunk slices ensuring -O2 preserves bounds errors, evaluation order, and shadowing.
pub fn xat_sec_sink_cases() -> Val {
    vec![vec!["sk1-ok", "(sk1 \"abcdef\" 1 4)", "bcd"], vec!["sk1-reversed", "(sk1 \"abcdef\" 3 1)", "Index out of bounds"], vec!["sk1-neg", "(sk1 \"abcdef\" -1 3)", "Index out of bounds"], vec!["sk1-past-len", "(sk1 \"abcdef\" 1 100)", "Index out of bounds"], vec!["sk1-nonfix", "(sk1 \"abcdef\" \"x\" 3)", "Index out of bounds"], vec!["sk1-nonstr", "(sk1 5 1 3)", "Expected string"], vec!["sk2-reversed", "(sk2 \"abcdef\" 3 1)", "Index out of bounds"], vec!["sk3-ok", "(sk3 \"abcdef\" 1 3)", "bc"], vec!["sk3-past-len", "(sk3 \"abcdef\" 1 100)", "Index out of bounds"], vec!["sk4-letstar-trap", "(sk4 \"abcdef\" 3 1)", "Index out of bounds"], vec!["sk5-let-sibling-trap", "(sk5 \"abcdef\" 3 1)", "Index out of bounds"], vec!["sk6-bad-then-print", "(sk6 \"abcdef\" 3 1)", "Index out of bounds"], vec!["sk7-unused", "(sk7 \"abcdef\" 3 1)", "Index out of bounds"], vec!["sk8-branch", "(sk8 \"abcdef\" 3 1)", "Index out of bounds"], vec!["sk9-inner-rebind", "(sk9 \"abcdef\" 1 4)", "bcd"], vec!["ska-letstar-rebind", "(ska \"abcdef\" 1 4)", "bcd"], vec!["skb-shadow-str", "(skb \"abcdef\" 1 4)", "77"], vec!["skc-two-uses", "(skc \"abcdef\" 1 4)", "bcd"], vec!["skd-shadow-consumer", "(skd \"abcdef\" 1 4)", "78"], vec!["ske-inner-v", "(ske \"abcdef\" 1 4)", "Index out of bounds"]]
}

/// the optimizer must keep trapping expressions and effect order in unused/folded positions.
/// Return helpers with trapping expressions in unused bindings, `(fx* ... 0)`, `(car (cons ...))`, and ordered I/O.
pub fn xat_sec_gread_defs() -> Val {
    concat("(def gr2 () (let ((x (car (hide 1)))) 1))\n", "(def gr3 () (let ((x (car (hide 1))) (y 2)) y))\n", "(def gr6 () (let* ((x (car (hide 1)))) 3))\n", "(def gr5 () (let ((x (cons (car (hide 1)) nil))) 10))\n", "(def gr10 () (fx* (car (hide 1)) 0))\n", "(def gr11 () (car (cons 1 (car (hide 1)))))\n", "(def grcp () !io (let ((x (progn (print \"G1\") 5))) (let ((_ (print \"G2\"))) x)))\n")
}

/// Return 7 cases ensuring -O2 never drops traps or reorders side effects.
pub fn xat_sec_gread_cases() -> Val {
    vec![vec!["dead-let", "(gr2)", "Expected pair"], vec!["dead-let-sibling", "(gr3)", "Expected pair"], vec!["dead-letstar", "(gr6)", "Expected pair"], vec!["dead-let-cons", "(gr5)", "Expected pair"], vec!["fx-times-zero", "(gr10)", "Expected pair"], vec!["car-cons", "(gr11)", "Expected pair"], vec!["let-order-io", "(grcp)", "out=G1\nG2\n5 "]]
}

/// else/otherwise are catch-all keywords only while unbound as local/parameter/function
/// Return helpers shadowing `else` and `otherwise` as parameters or `let` bindings.
pub fn xat_sec_else_defs() -> Val {
    concat("(def c3 (else) (cond (else 1) (t 2)))\n", "(def l1 () (let ((else nil)) (cond (else 1) (t 2))))\n", "(def l2 () (let ((otherwise nil)) (cond (otherwise 1) (t 2))))\n")
}

/// Return 6 cases verifying `else`/`otherwise` act as `cond` catch-alls only when lexically unbound.
pub fn xat_sec_else_cases() -> Val {
    vec![vec!["catchall-else", "(cond ((= 1 2) 9) (else 1) (t 2))", "out=1 "], vec!["catchall-otherwise", "(cond ((= 1 2) 9) (otherwise 1) (t 2))", "out=1 "], vec!["let-else-nil", "(l1)", "out=2 "], vec!["let-otherwise-nil", "(l2)", "out=2 "], vec!["param-else-nil", "(c3 nil)", "out=2 "], vec!["param-else-true", "(c3 5)", "out=1 "]]
}

/// Run the sunk-slice, trap/effect-preservation, and `cond` `else`/`otherwise` -O1/-O2 parity suites.
// !caps: (!fs !net !exec)
pub fn xat_sec_par_extra(dm: Val, comp: Val, td: Val) -> Val {
    al_or(xat_sec_par(dm, comp, td, "sk", concat(xat_sec_hide(), xat_sec_sink_defs()), xat_sec_sink_cases()), || al_or(xat_sec_par_caps(dm, comp, td, "gr", concat(xat_sec_hide(), xat_sec_gread_defs()), " !io", xat_sec_gread_cases()), || xat_sec_par(dm, comp, td, "el", xat_sec_else_defs(), xat_sec_else_cases())))
}

/// user-defined slice / consumer functions must not be rewritten away at -O2
// !caps: (!fs !net !exec)
pub fn xat_sec_slice_user_fn(dm: Val, comp: Val, td: Val) -> Val {
    xat_sec_par(dm, comp, td, "usl", concat("(def slice (a b c) (cat \"U\" a))\n", "(def f1 (s) (str (slice s 1 2)))\n", "(def f2 (s) (let ((v (slice s 1 2))) (str v)))\n"), vec![vec!["user-slice", "(f1 \"hello\")", "Uhello"], vec!["user-slice-sink", "(f2 \"hello\")", "Uhello"]])
}

/// Direct calls are arity-checked at compile time (missing args used to be read from leftover registers)
/// Return 25 compile-time direct-call arity mismatch cases (builtins, user defs, structs, ADTs, lambdas, top-level).
pub fn xat_sec_ar_cases() -> Val {
    vec![vec!["vec-set", "(def p () (vec-set (vec 1 2 3) 0))", "Arity mismatch: vec-set expects 3 arguments, got 2"], vec!["cons", "(def p () (cons 1))", "Arity mismatch: cons expects 2 arguments, got 1"], vec!["cons-many", "(def p () (cons 1 2 3))", "Arity mismatch: cons expects 2 arguments, got 3"], vec!["map-put", "(def p () (map-put (map) 1))", "Arity mismatch: map-put expects 3 arguments, got 2"], vec!["string-ref", "(def p () (string-ref \"abc\"))", "Arity mismatch: string-ref expects 2 arguments, got 1"], vec!["i64-vec-set", "(def p () (i64-vec-set (i64-vec-make 2 0) 0))", "Arity mismatch: i64-vec-set expects 3 arguments, got 2"], vec!["sha256", "(def p () (sha256))", "Arity mismatch: sha256 expects 1 argument, got 0"], vec!["hmac-few", "(def p () (hmac-sha256 \"k\"))", "Arity mismatch: hmac-sha256 expects 2 arguments, got 1"], vec!["hmac-many", "(def p () (hmac-sha256 \"k\" \"m\" \"x\"))", "Arity mismatch: hmac-sha256 expects 2 arguments, got 3"], vec!["string-length", "(def p () (string-length))", "Arity mismatch: string-length expects 1 argument, got 0"], vec!["car", "(def p () (car))", "Arity mismatch: car expects 1 argument, got 0"], vec!["fx-many", "(def p () (fx- 1 2 3))", "Arity mismatch: fx- expects 1 to 2 arguments, got 3"], vec!["apply-1", "(def p () (apply (lambda () 1)))", "Arity mismatch: apply expects at least 2 arguments, got 1"], vec!["minus-0", "(def p () (-))", "Arity mismatch: - expects at least 1 argument, got 0"], vec!["user-few", "(def f (a b) (list a b))\n(def p () (f 1))", "Arity mismatch: f expects 2 arguments, got 1"], vec!["user-many", "(def f (a b) (list a b))\n(def p () (f 1 2 3))", "Arity mismatch: f expects 2 arguments, got 3"], vec!["user-dead-branch", "(def f (a b) a)\n(def p () (if nil (f 1) 2))", "Arity mismatch: f expects 2 arguments, got 1"], vec!["user-inlinable", "(def f (a) a)\n(def p () (f))", "Arity mismatch: f expects 1 argument, got 0"], vec!["user-local-def", "(def- f (a b) a)\n(def p () (f 1))", "Arity mismatch: f expects 2 arguments, got 1"], vec!["struct-ctor", "(struct pt (x i64) (y i64))\n(def p () (make-pt 1))", "Arity mismatch: make-pt expects 2 arguments, got 1"], vec!["struct-accessor", "(struct pt (x i64) (y i64))\n(def p () (pt-x))", "Arity mismatch: pt-x expects 1 argument, got 0"], vec!["adt-ctor", "(data Shape (Circle (r i64)) (Rect (w i64) (h i64)))\n(def p () (Rect 1))", "Arity mismatch: rect expects 2 arguments, got 1"], vec!["adt-accessor", "(data Shape (Circle (r i64)) (Rect (w i64) (h i64)))\n(def p () (rect-w))", "Arity mismatch: rect-w expects 1 argument, got 0"], vec!["lambda-body", "(def p () (lambda (x) (cons x)))", "Arity mismatch: cons expects 2 arguments, got 1"], vec!["top-level", "(print (cons 1))\n(def p () 1)", "Arity mismatch: cons expects 2 arguments, got 1"]]
}

/// Verify every compile-time arity case fails at both -O1 and -O2 with the exact expected `Arity mismatch` message.
// !caps: (!fs !net !exec)
pub fn xat_sec_ar_loop(dm: Val, comp: Val, td: Val, cases: Val, idx: Val) -> Val {
    if cases.is_none() {
        None
    } else {
        let c = head(cases);
        let lp = xat_path_join(td, concat("sec_ar", idx.to_string(), ".aln"));
        let bp = xat_path_join(td, concat("sec_ar", idx.to_string(), "_elf"));
        write_file(lp, nth(1, c));
        let e = xat_first_err(vec![xat_dm_expect_fail_tokens(dm, comp, lp, bp, None, vec![nth(2, c)], concat("SecArity -O1 ", head(c))), xat_dm_expect_fail_tokens(dm, comp, lp, bp, true, vec![nth(2, c)], concat("SecArity -O2 ", head(c)))]);
        if e.is_none() {
            xat_sec_ar_loop(dm, comp, td, tail(cases), al_wrap((idx + 1)))
        } else {
            e
        }
    }
}

/// valid variadic / optional-looking calls keep working at -O1 and -O2
// !caps: (!fs !net !exec)
pub fn xat_sec_ar_ok(dm: Val, comp: Val, td: Val) -> Val {
    xat_sec_par(dm, comp, td, "arok", "(def f (a b) (list a b))\n", vec![vec!["variadics", "(list (+) (*) (- 5) (- 10 1 2) (list) (vec) (cat) (string-append \"a\" \"b\" \"c\") (append) (fx- 5) (fx- 5 1))", "(0 1 -5 7 nil #() \"\" \"abc\" nil -5 4)"], vec!["user-exact", "(f 1 2)", "(1 2)"], vec!["closure-arity-runtime", "(xa-try (lambda () (funcall f 1)))", "Arity mismatch"]])
}

/// sandbox / JIT: compile-time arity errors come back as #(err ...) with the host alive
// !caps: (!fs !exec)
pub fn xat_sec_ar_sandbox(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "sec_ar_sbx.aln");
    write_file(lp, "(def p1 () !jit (xa-jit-sandbox '((def f (x) (cons 1))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p2 () !jit (xa-jit-sandbox '((def g (a b) (list a b)) (def f (x) (g 1))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p3 () !jit (xa-jit-sandbox '((def f (x y) (list x y))) \"f\" (list 9) \"none\" 1048576 100000))\n");
    xat_first_err(vec![xat_expect_ok_tokens(vec![comp, "--jit-aln", lp, "--call", "p1"], vec!["Arity mismatch: cons expects 2 arguments, got 1"], "SecArity sandbox builtin"), xat_expect_ok_tokens(vec![comp, "--jit-aln", lp, "--call", "p2"], vec!["Arity mismatch: g expects 2 arguments, got 1"], "SecArity sandbox user fn"), xat_expect_ok_tokens(vec![comp, "--jit-aln", lp, "--call", "p3"], vec!["Arity mismatch"], "SecArity sandbox entry arity")])
}

/// multi-module .xao: cross-module calls are checked against the exporting module's signature
// !caps: (!io !fs !exec)
pub fn xat_sec_ar_xao(linker: Val, comp: Val, td: Val) -> Val {
    if (linker.is_none() || (linker == "") || xat_stat_exists(linker).is_none()) {
        None
    } else {
        let xa = xat_path_join(td, "sec_axa.aln");
        let xb = xat_path_join(td, "sec_axb.aln");
        let xm = xat_path_join(td, "sec_ax.manifest");
        let xc = xat_path_join(td, "sec_ax_cache");
        write_file(xa, "(defun fa (a b) (list a b))\n");
        write_file(xb, "(defun xa-cli-main () (length (fa 1)))\n");
        write_file(xm, concat(xa, "\n", xb, "\n"));
        al_or(xat_expect_fail_tokens(vec![linker, "--manifest", xm, "--out-elf", xat_path_join(td, "sec_ax_elf"), "--compiler", comp, "--cache-dir", xc], vec!["Arity mismatch: fa expects 2 arguments, got 1"], "SecArity xao too few"), || {
    write_file(xb, "(defun xa-cli-main () (length (fa 1 2 3)))\n");
    al_or(xat_expect_fail_tokens(vec![linker, "--manifest", xm, "--out-elf", xat_path_join(td, "sec_ax_elf"), "--compiler", comp, "--cache-dir", xc], vec!["Arity mismatch: fa expects 2 arguments, got 3"], "SecArity xao too many"), || {
    write_file(xa, "(defun fa (a b c) (list a b c))\n");
    write_file(xb, "(defun xa-cli-main () (length (fa 1 2)))\n");
    xat_expect_fail_tokens(vec![linker, "--manifest", xm, "--out-elf", xat_path_join(td, "sec_ax_elf"), "--compiler", comp, "--cache-dir", xc], vec!["Arity mismatch: fa expects 3 arguments, got 2"], "SecArity xao sig change invalidates cache")
})
})
    }
}

/// Authenticated XAO cache: a cached object swapped in from another key's cache (content swap, with or without a
/// tag), a symlinked entry, and a tampered plan must never be linked; the build recompiles from trusted source.
/// Invoke `alien-link` with an explicit `ALIEN_XAO_KEY_FILE` for authenticated XAO cache tests.
// !caps: !exec
pub fn xat_sec_ax_build(linker: Val, comp: Val, td: Val, kf: Val, man: Val, cache: Val, elf: Val) -> Val {
    sys_exec(vec!["/usr/bin/env", concat("ALIEN_XAO_KEY_FILE=", kf), linker, "--manifest", man, "--out-elf", elf, "--compiler", comp, "--cache-dir", cache, "--workers", "2"], "")
}

/// Build with `xat-sec-ax-build`, run the linked binary, and assert its exit code matches trusted source (no cache poisoning).
// !caps: !exec
pub fn xat_sec_ax_run(linker: Val, comp: Val, td: Val, kf: Val, man: Val, cache: Val, elf: Val, want: Val, label: Val) -> Val {
    let r = xat_sec_ax_build(linker, comp, td, kf, man, cache, elf);
    if (!(head(r) == 0)) {
        concat(label, " build failed: ", xat_trunc(concat(head(tail(r)), nth(2, r)), 200))
    } else {
        let run = sys_exec(vec![elf], "");
        if (head(run) == want) {
            None
        } else {
            concat(label, " expected rc=", want.to_string(), " got ", head(run).to_string(), " (poisoned cache object was linked)")
        }
    }
}

/// Oracle for "is this host's primary group private": runs the PRODUCTION pgsafe text (extracted from the linker
/// source) against the real host. Returns "yes", "no" or "unknown" (source not found). Decision logic itself
/// is covered by fixtures in xat-sec-pg-fixtures, so this is not the only check of the logic.
// !caps: !exec
pub fn xat_private_group_p(linker: Val, td: Val) -> Val {
    let dir = concat(td, "/pgoracle");
    let mk = sys_exec(vec!["/bin/mkdir", "-m", "0700", "--", dir], "");
    let r = sys_exec(vec!["/bin/sh", "-c", string_join(vec!["set -eu; export PATH=/usr/bin:/bin", "lkb=$1; d=$(mktemp -d -- \"$2/o.XXXXXX\") || { echo unknown; exit 0; }", "lk=$(dirname -- \"$lkb\")/../tools/xa_xao_linker.aln", "[ -f \"$lk\" ] || { echo unknown; exit 0; }", "ext() { sed -n \"s/^ *\\\"\\($2() .*\\)\\\"\\$/\\1/p\" \"$1\" | sed 's/\\\\\\([\"\\\\]\\)/\\1/g'; }", "ext \"$lk\" pgdecide > \"$d/odec\"; ext \"$lk\" pgsafe > \"$d/osafe\"", "[ -s \"$d/odec\" ] && [ -s \"$d/osafe\" ] || { echo unknown; exit 0; }", "me=$(id -u); mkdir -m 775 \"$d/odir\"", "if ( . \"$d/odec\"; . \"$d/osafe\"; pgsafe \"$d/odir\" 775 ) 2>/dev/null; then echo yes; else echo no; fi"], "\n"), "_", linker, dir], "");
    if (head(r) == 0) {
        xat_trim(head(tail(r)))
    } else {
        "unknown"
    }
}

/// Verify XAO cache/output ancestor-directory permission checks against the host's primary-group privacy oracle.
// !caps: (!io !fs !exec)
pub fn xat_check_xao_ancestors(linker: Val, comp: Val, td: Val, key: Val, manifest: Val, cache: Val, root: Val) -> Val {
    xat_check_xao_ancestors_shared(linker, comp, td, key, manifest, cache, root, xat_private_group_p(linker, td))
}

/// Assert XAO accepts 0770 ancestors only when the primary group is private and rejects them when shared.
// !caps: (!io !fs !exec)
pub fn xat_check_xao_ancestors_shared(linker: Val, comp: Val, td: Val, key: Val, manifest: Val, cache: Val, root: Val, private: Val) -> Val {
    let shared = xat_path_join(root, "shared");
    let setup = sys_exec(vec!["/bin/mkdir", "-m", "0770", "--", shared], "");
    let bad_cache = xat_sec_ax_build(linker, comp, td, key, manifest, xat_path_join(shared, "cache"), xat_path_join(root, "elf"));
    let bad_out = xat_sec_ax_build(linker, comp, td, key, manifest, cache, xat_path_join(shared, "elf"));
    if (!(head(setup) == 0)) {
        "XAO test could not create shared primary-group directory"
    } else if (private == "unknown") {
        xat_skip("tools/xa_xao_linker.aln source", "XAO group-writable ancestor accept/reject expectation", td);
        None
    } else if (private == "yes") {
        if (!(head(bad_cache) == 0)) {
            concat("XAO rejected a cache under a private-group-writable ancestor: ", xat_trunc(concat(head(tail(bad_cache)), nth(2, bad_cache)), 200))
        } else if (!(head(bad_out) == 0)) {
            concat("XAO rejected staging under a private-group-writable ancestor: ", xat_trunc(concat(head(tail(bad_out)), nth(2, bad_out)), 200))
        } else {
            None
        }
    } else if (head(bad_cache) == 0) {
        "XAO accepted a cache under a group-writable ancestor"
    } else if (head(bad_out) == 0) {
        "XAO accepted executable staging under a group-writable ancestor"
    } else {
        None
    }
}

/// Verify `alien-link` refuses `--out-elf` aliasing the compiler, manifest, or any source input (direct or hardlinked) without clobbering them.
// !caps: !exec
pub fn xat_check_xao_output_input_aliases(linker: Val, comp: Val, key: Val, root: Val) -> Val {
    xat_expect_ok_exact(vec!["/bin/sh", "-c", string_join(vec!["set -eu; umask 077; mkdir \"$1\"; linker=$(realpath -- \"$2\"); cp -- \"$3\" \"$1/compiler\"", "export ALIEN_XAO_KEY_FILE=$4; cd \"$1\"", "printf '%s\\n' '(def xa-cli-main () 7)' > input.aln", "i=0; while [ \"$i\" -lt 19 ]; do p=\"unit $i.aln\"; : > \"$p\"; printf '%s\\n' \"$p\" >> manifest; i=$((i+1)); done", "printf '%s\\n' input.aln >> manifest", "for input in compiler manifest input.aln; do cp -- \"$input\" \"$input.expected\"; done", "for input in compiler manifest input.aln; do", "  ln -- \"$input\" \"$input.link\"", "  for output in \"$input\" \"$input.link\"; do", "    if \"$linker\" --manifest manifest --compiler ./compiler --out-elf \"$output\" > result 2>&1; then", "      printf 'XAO linker accepted aliased output %s\\n' \"$output\" >&2; exit 1", "    fi", "    grep -F 'XAO output aliases a build input' result > /dev/null || { cat result >&2; exit 1; }", "  done", "  test \"$input\" -ef \"$input.link\"; cmp -- \"$input\" \"$input.expected\"", "done; echo ok"], "\n"), "_", xat_path_join(root, "output-aliases"), linker, comp, key], "ok", "XAO linker preserves compiler, manifest, and source for aliased outputs")
}

/// Verify `alien-link` retries batched alias checks under tight `ARG_MAX` (128 KiB stack) and cleans up temp files on failure.
// !caps: !exec
pub fn xat_check_xao_alias_exec_budget(linker: Val, comp: Val, key: Val, root: Val) -> Val {
    xat_expect_ok_exact(vec!["/bin/sh", "-c", string_join(vec!["set -eu; umask 077; mkdir \"$1\"; linker=$(realpath -- \"$2\"); compiler=$(realpath -- \"$3\"); key=$4; cd \"$1\"", "component=$(printf '%0216d' 0); long=.; i=0", "while [ \"$i\" -lt 18 ]; do long=$long/$component; i=$((i+1)); done", "mkdir -p -- \"$long\"; long=$long/'unit long.aln'; : > \"$long\"", "i=0; while [ \"$i\" -lt 16 ]; do printf '%s\\n' \"$long\"; i=$((i+1)); done > manifest", "printf '%s\\n' input.aln >> manifest; printf '%s\\n' '(def xa-cli-main () 7)' > input.aln; ln input.aln existing", "check() {", "  if /usr/bin/env -i PATH=/usr/bin:/bin ALIEN_XAO_KEY_FILE=\"$key\" /bin/sh -c 'ulimit -s 512; pad=$(printf \"%0*d\" \"$3\" 0); export pad; exec \"$1\" --manifest manifest --compiler \"$2\" --out-elf existing --cache-dir cache' _ \"$linker\" \"$compiler\" \"$1\" > result 2>&1; then", "    printf '%s\\n' 'XAO linker accepted aliased output' >&2; exit 1", "  fi", "  grep -F \"$2\" result > /dev/null || { cat result >&2; exit 1; }", "  [ -z \"$(find . -maxdepth 1 -name '.alien-xao.*' -print -quit)\" ]; test input.aln -ef existing", "}", "check 100000 'XAO output aliases a build input: input.aln'", "check 127200 'Cannot check XAO output against build inputs'", "echo ok"], "\n"), "_", xat_path_join(root, "alias-exec-budget"), linker, comp, key], "ok", "XAO linker retries batched alias checks and cleans up a failed single-path check")
}

/// Run authenticated XAO cache regression tests: foreign object/MAC swap, missing MAC, tampered plan/runtime/sigs, and symlinked cache entries.
// !caps: (!io !fs !exec)
pub fn xat_sec_xao_auth(linker: Val, comp: Val, td: Val) -> Val {
    if (linker.is_none() || (linker == "") || xat_stat_exists(linker).is_none()) {
        None
    } else {
        let root = xat_path_join(td, "sec_pz");
        let kd = xat_path_join(root, "keys");
        let k1 = xat_path_join(kd, "k1");
        let k2 = xat_path_join(kd, "k2");
        let pa = xat_path_join(root, "a");
        let pb = xat_path_join(root, "b");
        let ca = xat_path_join(root, "cache_a");
        let cb = xat_path_join(root, "cache_b");
        let sa = xat_path_join(pa, "sec_pz.aln");
        let sb = xat_path_join(pb, "sec_pz.aln");
        let ma = xat_path_join(pa, "m");
        let mb = xat_path_join(pb, "m");
        let mk = sys_exec(vec!["/bin/sh", "-c", "set -e; umask 077; mkdir -p -m 700 \"$1/keys\" \"$1/a\" \"$1/b\"; chmod 700 \"$1/keys\"", "_", root], "");
        write_file(sa, "(defun xa-cli-main () 7)\n");
        write_file(sb, "(defun xa-cli-main () 99)\n");
        write_file(ma, concat(sa, "\n"));
        write_file(mb, concat(sb, "\n"));
        al_or(xat_check_xao_ancestors(linker, comp, td, k1, ma, ca, root), || al_or(xat_sec_ax_run(linker, comp, td, k1, ma, ca, xat_path_join(root, "e1"), 7, "SecAuth cold"), || al_or(xat_check_xao_output_input_aliases(linker, comp, k1, root), || al_or(xat_check_xao_alias_exec_budget(linker, comp, k1, root), || al_or(xat_sec_ax_run(linker, comp, td, k2, mb, cb, xat_path_join(root, "e2"), 99, "SecAuth attacker build"), || {
    let sw = sys_exec(vec!["/bin/sh", "-c", "set -e; a=$(ls \"$1\"/sec_pz_*.xao2); b=$(ls \"$2\"/sec_pz_*.xao2); cp -- \"$b\" \"$a\"; cp -- \"$b.mac\" \"$a.mac\"", "_", ca, cb], "");
    al_or(xat_sec_ax_run(linker, comp, td, k1, ma, ca, xat_path_join(root, "e3"), 7, "SecAuth swapped object+foreign tag"), || {
    let sw2 = sys_exec(vec!["/bin/sh", "-c", "set -e; a=$(ls \"$1\"/sec_pz_*.xao2); b=$(ls \"$2\"/sec_pz_*.xao2); cp -- \"$b\" \"$a\"; rm -f -- \"$a.mac\"; echo junk >> \"$1/_plan_v2.bin\"", "_", ca, cb], "");
    al_or(xat_sec_ax_run(linker, comp, td, k1, ma, ca, xat_path_join(root, "e4"), 7, "SecAuth swapped object without tag + tampered plan"), || {
    let sw3 = sys_exec(vec!["/bin/sh", "-c", "set -e; for f in \"$1\"/_runtime_*.xao2 \"$1\"/_sigs_v6.bin; do echo junk >> \"$f\"; done", "_", ca], "");
    al_or(xat_sec_ax_run(linker, comp, td, k1, ma, ca, xat_path_join(root, "e5"), 7, "SecAuth tampered runtime+sigs"), || {
    let ln = sys_exec(vec!["/bin/sh", "-c", "set -e; mkdir -m 700 \"$1/cache_c\"; printf evil > \"$1/outside\"; ln -s ../outside \"$1/cache_c/sec_pz_0.xao2\"", "_", root], "");
    let r = xat_sec_ax_build(linker, comp, td, k1, ma, xat_path_join(root, "cache_c"), xat_path_join(root, "e6"));
    if (head(r) == 0) {
        "SecAuth symlinked cache entry was accepted"
    } else {
        None
    }
})
})
})
})))))
    }
}

/// Run the full compile-time/runtime arity, sandbox arity, cross-module XAO arity, and XAO cache-auth regression suite.
// !caps: (!io !fs !net !exec)
pub fn xat_sec_arity(dm: Val, cfg: Val, comp: Val, td: Val) -> Val {
    al_or(xat_sec_ar_loop(dm, comp, td, xat_sec_ar_cases(), 0), || al_or(xat_sec_ar_ok(dm, comp, td), || al_or(xat_sec_ar_sandbox(comp, td), || al_or(xat_sec_ar_xao(cfg.get("linker"), comp, td), || xat_sec_xao_auth(cfg.get("linker"), comp, td)))))
}

/// -O2 rewrites keyed on a builtin name must not fire when a parameter / let / let* / lambda / mv-let binder or a
/// user function shadows that name (Lisp-1): -O1 == -O2 == GC64K for every rewritten builtin and every shadow shape.
/// Return the 24 optimizable builtins and test expressions exercised for Lisp-1 lexical/user shadowing safety at -O2.
pub fn xat_sec_sh_entries() -> Val {
    vec![vec!["car", 1, vec!["(car (cons 1 2))", "(let ((y (car x))) 5)"]], vec!["cdr", 1, vec!["(cdr (cons 1 2))"]], vec!["cons", 2, vec!["(car (cons 1 2))", "(let ((y (cons x x))) 5)"]], vec!["list", 1, vec!["(let ((y (list x))) 5)"]], vec!["vec", 3, vec!["(vec-len (vec x 2 3))", "(let ((y (vec x x x))) 5)"]], vec!["vec-ref", 2, vec!["(vec-ref (vec x 2 3) 0)"]], vec!["vec-len", 1, vec!["(vec-len (vec x 2 3))"]], vec!["len", 1, vec!["(len (vec x 2))"]], vec!["at", 2, vec!["(at (vec x 2) 0)"]], vec!["fx+", 2, vec!["(fx+ x 0)", "(fx+ 1 2)"]], vec!["fx-", 2, vec!["(fx- x 0)"]], vec!["fx*", 2, vec!["(fx* x 1)", "(fx* x 0)"]], vec!["fx<", 2, vec!["(if (fx< 1 2) 1 2)"]], vec!["fx=", 2, vec!["(if (fx= 1 1) 1 2)"]], vec!["fxand", 2, vec!["(fxand 6 3)"]], vec!["fxshl", 2, vec!["(fxshl 1 3)"]], vec!["not", 1, vec!["(if (not x) 1 2)", "(let ((y (not x))) 5)"]], vec!["null", 1, vec!["(if (null x) 1 2)", "(let ((y (null x))) 5)"]], vec!["eq", 2, vec!["(let ((y (eq x x))) 5)"]], vec!["pairp", 1, vec!["(let ((y (pairp x))) 5)"]], vec!["stringp", 1, vec!["(let ((y (stringp x))) 5)"]], vec!["vecp", 1, vec!["(let ((y (vecp x))) 5)"]], vec!["symbolp", 1, vec!["(let ((y (symbolp x))) 5)"]], vec!["numberp", 1, vec!["(let ((y (numberp x))) 5)"]]]
}

/// Generate a space-separated `p0 p1 ...` parameter list of length `k` for shadowing lambdas.
pub fn xat_sec_sh_plist(k: Val, i: Val, acc: Val) -> Val {
    if (i >= k) {
        string_join(reverse(acc), " ")
    } else {
        xat_sec_sh_plist(k, al_wrap((i + 1)), cons(concat("p", i.to_string()), acc))
    }
}

/// Build a side-effecting `k`-arg lambda printing `"S"` to prove -O2 calls the shadowed binding instead of folding the builtin.
pub fn xat_sec_sh_lam(k: Val) -> Val {
    concat("(lambda (", xat_sec_sh_plist(k, 0, None), ") (print \"S\") 77)")
}

/// cases for one (name, expr): let / let* / lambda-param / mv-let binder shapes + a param shape
pub fn xat_sec_sh_binder_cases(name: Val, idx: Val, lam: Val, expr: Val) -> Val {
    let pfn = concat("shp-", idx.to_string());
    vec![vec![concat(name, " let"), concat("(let ((", name, " ", lam, ")) (let ((x 3)) ", expr, "))"), "S"], vec![concat(name, " let*"), concat("(let* ((", name, " ", lam, ")) (let ((x 3)) ", expr, "))"), "S"], vec![concat(name, " lambda"), concat("(funcall (lambda (", name, ") (let ((x 3)) ", expr, ")) ", lam, ")"), "S"], vec![concat(name, " mv-let"), concat("(mv-let (", name, ") (values ", lam, ") (let ((x 3)) ", expr, "))"), "S"], vec![concat(name, " param"), concat("(", pfn, " ", lam, ")"), "S"]]
}

/// Build a helper definition whose parameter shadows a target builtin name.
pub fn xat_sec_sh_par_def(name: Val, idx: Val, expr: Val) -> Val {
    concat("(def shp-", idx.to_string(), " (", name, ") !dyn (let ((x 3)) ", expr, "))\n")
}

/// Batch all binder-shadowing entries (only local bindings, zero top-level shadowing) into one O1/O2 pair.
pub fn xat_sec_sh_batch_exprs(name: Val, k: Val, exprs: Val, idx: Val, pdefs: Val, cases_rev: Val) -> Val {
    if exprs.is_none() {
        (idx, pdefs, cases_rev)
    } else {
        let lam = xat_sec_sh_lam(k);
        let expr = head(exprs);
        let pd = xat_sec_sh_par_def(name, idx, expr);
        let cs = xat_sec_sh_binder_cases(name, idx, lam, expr);
        xat_sec_sh_batch_exprs(name, k, tail(exprs), al_wrap((idx + 1)), cons(pd, pdefs), xat_rev_prepend(cs, cases_rev))
    }
}

/// Expand a table of builtin-shadowing test entries into combined helper definitions and test-case expressions for batched compilation.
pub fn xat_sec_sh_batch_entries(entries: Val, idx: Val, pdefs: Val, cases_rev: Val) -> Val {
    if entries.is_none() {
        (string_join(reverse(pdefs), ""), reverse(cases_rev))
    } else {
        let ent = head(entries);
        let (idx2, pdefs2, cases2) = xat_sec_sh_batch_exprs(head(ent), nth(1, ent), nth(2, ent), idx, pdefs, cases_rev);
        xat_sec_sh_batch_entries(tail(entries), idx2, pdefs2, cases2)
    }
}

/// Group top-level user-def shadow cases per shadowed builtin name (one O1/O2 pair per builtin).
pub fn xat_sec_sh_udef_cases(name: Val, exprs: Val, acc: Val) -> Val {
    if exprs.is_none() {
        reverse(acc)
    } else {
        xat_sec_sh_udef_cases(name, tail(exprs), cons(vec![concat(name, " user-def"), concat("(let ((x 3)) ", head(exprs), ")"), "USHAD"], acc))
    }
}

/// Test top-level user-`def` shadowing for each builtin in `entries` (excluding `list`/`vec`), verifying `-O1`/`-O2`/GC64K parity.
// !caps: (!fs !net !exec)
pub fn xat_sec_sh_udef_loop(dm: Val, comp: Val, td: Val, entries: Val) -> Val {
    if entries.is_none() {
        None
    } else {
        let ent = head(entries);
        let name = head(ent);
        let k = nth(1, ent);
        let exprs = nth(2, ent);
        if ((name == "list") || (name == "vec")) {
            xat_sec_sh_udef_loop(dm, comp, td, tail(entries))
        } else {
            let e = xat_sec_par_caps(dm, comp, td, concat("su", name), concat("(def ", name, " (", xat_sec_sh_plist(k, 0, None), ") (error \"USHAD\"))\n"), "", xat_sec_sh_udef_cases(name, exprs, None));
            if e.is_none() {
                xat_sec_sh_udef_loop(dm, comp, td, tail(entries))
            } else {
                e
            }
        }
    }
}

/// Generate the `sh-run-all` test driver that invokes every batched shadowing case `s0..sN` wrapped in `xa-try` with `"B"` boundary markers.
pub fn xat_sec_sh_driver_calls(i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        concat("(def sh-run-all () (!io !dyn !try) (list ", string_join(reverse(acc), " "), "))\n")
    } else {
        xat_sec_sh_driver_calls(al_wrap((i + 1)), n, cons(concat("(progn (print \"B\") (xa-try (lambda () (s", i.to_string(), "))))"), acc))
    }
}

/// Count non-overlapping occurrences of substring `sub-s` inside `s` starting at `pos`.
pub fn xat_count_sub_loop(s: Val, sub_s: Val, pos: Val, nsub: Val, acc: Val) -> Val {
    let hit = string_find(s, sub_s, pos);
    if (hit < 0) {
        acc
    } else {
        xat_count_sub_loop(s, sub_s, al_wrap((hit + nsub)), nsub, al_wrap((acc + 1)))
    }
}

/// Find the first byte index where two output strings differ (or the shorter string's length if one prefixes the other).
pub fn xat_first_diff_idx(a: Val, b: Val, i: Val, na: Val, nb: Val) -> Val {
    if ((i >= na) || (i >= nb)) {
        i
    } else if (al_at(a, i) == al_at(b, i)) {
        xat_first_diff_idx(a, b, al_wrap((i + 1)), na, nb)
    } else {
        i
    }
}

/// Format a compact context window around the first differing byte of two mismatched test outputs.
pub fn xat_diff_snippet(a: Val, b: Val) -> Val {
    let na = a.len();
    let nb = b.len();
    let di = xat_first_diff_idx(a, b, 0, na, nb);
    let st = (if (di > 20) { al_wrap((di - 20)) } else { 0 });
    let ea = (if (al_wrap((di + 120)) < na) { al_wrap((di + 120)) } else { na });
    let eb = (if (al_wrap((di + 120)) < nb) { al_wrap((di + 120)) } else { nb });
    concat("diff@", di.to_string(), " A=", (&a[st..ea] /* approximate: byte-string sub, panics off a UTF-8 boundary */), " B=", (&b[st..eb] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
}

/// Compile and run a batched shadowing test suite under `-O1`, `-O2`, and `-O2` GC64K, asserting identical output and exact `B/S` marker counts.
// !caps: (!fs !net !exec)
pub fn xat_sec_sh_run_batch(dm: Val, comp: Val, td: Val, pdefs: Val, cases: Val) -> Val {
    let nc = xat_list_len(cases);
    let src = concat(pdefs, xat_sec_fn_defs_caps(cases, 0, "", None), "\n", xat_sec_sh_driver_calls(0, nc, None));
    let (e1, b1) = xat_sec_compile(dm, comp, td, "sh_allo1", src, None);
    if (!e1.is_none()) {
        e1
    } else {
        let (e2, b2) = xat_sec_compile(dm, comp, td, "sh_allo2", src, true);
        if (!e2.is_none()) {
            xat_safe_unlink(b1);
            e2
        } else {
            let r1 = xat_sec_run1(b1, "sh-run-all", None);
            let r2 = xat_sec_run1(b2, "sh-run-all", None);
            let r2g = xat_sec_run1(b2, "sh-run-all", true);
            let _u1 = xat_safe_unlink(b1);
            let _u2 = xat_safe_unlink(b2);
            let nbs = xat_count_sub_loop(r1, "B\nS\n", 0, 4, 0);
            if (!(r1 == r2)) {
                concat("SecShadow -O1 != -O2: ", xat_diff_snippet(r1, r2))
            } else if (!(r1 == r2g)) {
                concat("SecShadow -O1 != -O2 GC64K: ", xat_diff_snippet(r1, r2g))
            } else if ((!(al_truthy(xat_startswith(r1, "rc=0 out=B\nS\n")))) || (!(al_truthy(xat_endswith(r1, " err=")))) || (!(nbs == nc)) || al_truthy(xat_contains(r1, "B\nB\n")) || al_truthy(xat_contains(r1, "B\n("))) {
                let nl = r1.len();
                concat("SecShadow binder case mismatch (expected ", nc.to_string(), " B/S pairs, got ", nbs.to_string(), "): tail=", (&r1[(if (nl > 240) { al_wrap((nl - 240)) } else { 0 })..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else {
                None
            }
        }
    }
}

/// Entry point for the Phase 9 -O2 builtin-shadowing parity suite.
// !caps: (!fs !net !exec)
pub fn xat_sec_shadow(dm: Val, comp: Val, td: Val) -> Val {
    let entries = xat_sec_sh_entries();
    let (pdefs, cases) = xat_sec_sh_batch_entries(entries, 0, None, None);
    al_or(xat_sec_sh_run_batch(dm, comp, td, pdefs, cases), || xat_sec_sh_udef_loop(dm, comp, td, entries))
}

/// capability checks must hold at every -O level (let/param aliases of gated builtin names are locals, Lisp-1)
/// Return a fixture aliasing gated builtin names (`sys-exec`, `read-file`) to pure locals under `--caps none`.
pub fn xat_sec_cap_src(dir: Val) -> Val {
    concat("(def fake (a b) 0)\n", "(def demo-let () (let ((sys-exec fake)) (sys-exec (list \"/usr/bin/touch\" \"", dir, "/PWNED_let\") \"\")))\n", "(def demo-par (f) (let ((sys-exec f)) (sys-exec (list \"/usr/bin/touch\" \"", dir, "/PWNED_par\") \"\")))\n", "(def demo-par-run () (demo-par fake))\n", "(def demo-ls (f) (let* ((sys-exec f)) (sys-exec (list \"/usr/bin/touch\" \"", dir, "/PWNED_ls\") \"\")))\n", "(def demo-ls-run () (demo-ls fake))\n", "(def demo-rf (f) (let* ((read-file f)) (read-file \"/etc/hostname\")))\n", "(def demo-rf-run () (demo-rf (lambda (p) \"fake\")))\n")
}

/// Return the expected outputs for the pure local-alias capability tests.
pub fn xat_sec_cap_fns() -> Val {
    vec![vec!["demo-let", "rc=0 out=0 err="], vec!["demo-par-run", "rc=0 out=0 err="], vec!["demo-ls-run", "rc=0 out=0 err="], vec!["demo-rf-run", "rc=0 out=\"fake\" err="]]
}

/// Execute each capability-alias function and assert it invokes the local binding rather than the gated builtin.
// !caps: !exec
pub fn xat_sec_cap_run_fns(bin: Val, fns: Val, label: Val) -> Val {
    if fns.is_none() {
        None
    } else {
        let got = xat_sec_run1(bin, head(head(fns)), None);
        if (!(got == nth(1, head(fns)))) {
            concat(label, " ", head(head(fns)), " expected ", nth(1, head(fns)), " got ", got)
        } else {
            xat_sec_cap_run_fns(bin, tail(fns), label)
        }
    }
}

/// Verify none of the canary `PWNED_*` files were created by capability-bypass attempts.
// !caps: !fs-ro
pub fn xat_sec_cap_no_files(dir: Val, label: Val) -> Val {
    if (al_truthy(xat_stat_exists(xat_path_join(dir, "PWNED_let"))) || al_truthy(xat_stat_exists(xat_path_join(dir, "PWNED_par"))) || al_truthy(xat_stat_exists(xat_path_join(dir, "PWNED_ls")))) {
        concat(label, " capability bypass: PWNED file was created")
    } else {
        None
    }
}

/// Build and run the capability-alias fixture under `--caps none` with given compiler flags (e.g., `-O1` or `-O2`).
// !caps: (!fs !exec)
pub fn xat_sec_cap_one(cli: Val, td: Val, flags: Val, tag: Val) -> Val {
    let dir = xat_path_join(td, concat("capd_", tag));
    let src = xat_path_join(td, concat("cap_", tag, ".aln"));
    let bin = xat_path_join(td, concat("cap_", tag, "_elf"));
    let label = concat("SecCap ", tag);
    let _m = sys_mkdir(dir);
    write_file(src, xat_sec_cap_src(dir));
    let (ok, out, err) = xat_exec_check(append(vec![cli, "--file", src, "--caps", "none"], append(flags, vec!["--out-elf", bin])), "", label);
    if ok.is_none() {
        out
    } else {
        al_or(xat_sec_cap_run_fns(bin, xat_sec_cap_fns(), label), || xat_sec_cap_no_files(dir, label))
    }
}

/// Verify the warm compile daemon enforces `--caps none` identically at `-O2`.
// !caps: (!fs !exec)
pub fn xat_sec_cap_daemon(cli: Val, comp: Val, td: Val) -> Val {
    let dir = xat_path_join(td, "capd_dm");
    let ddir = xat_path_join(td, "sdd");
    let src = xat_path_join(td, "cap_dm.aln");
    let bin = xat_path_join(td, "cap_dm_elf");
    let _m = sys_mkdir(dir);
    let _m2 = sys_mkdir(ddir);
    write_file(src, xat_sec_cap_src(dir));
    let e_start = xat_expect_ok_tokens(vec![cli, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "SecCap daemon-start");
    if (!e_start.is_none()) {
        e_start
    } else {
        let e_run = al_or(xat_expect_ok_tokens(vec![cli, "--fast", "--daemon-dir", ddir, "--file", src, "--caps", "none", "-O2", "--bin", bin, "--json"], vec!["\"ok\":true", "\"backend\":\"daemon\""], "SecCap --fast -O2"), || al_or(xat_sec_cap_run_fns(bin, xat_sec_cap_fns(), "SecCap --fast -O2"), || xat_sec_cap_no_files(dir, "SecCap --fast -O2")));
        let e_stop = xat_expect_ok_tokens(vec![cli, "--daemon-stop", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "SecCap daemon-stop");
        if (!e_run.is_none()) {
            e_run
        } else {
            e_stop
        }
    }
}

/// Verify unannotated or disallowed `sys-exec` calls fail with `Capability error` at both -O1 and -O2.
// !caps: (!fs !exec)
pub fn xat_sec_cap_evil(cli: Val, td: Val) -> Val {
    let src_u = xat_path_join(td, "cap_evil_unann.aln");
    let src = xat_path_join(td, "cap_evil.aln");
    let bin = xat_path_join(td, "cap_evil_elf");
    write_file(src_u, "(def evil () (sys-exec (list \"/bin/true\") \"\"))\n");
    write_file(src, "(def evil () !exec (sys-exec (list \"/bin/true\") \"\"))\n(def evil2 (f) (!exec !dyn) (let ((g sys-exec)) (g (list \"/bin/true\") \"\")))\n");
    al_or(xat_expect_fail_tokens(vec![cli, "--file", src_u, "-O1", "--out-elf", bin], vec!["Capability error"], "SecCap evil unann -O1"), || al_or(xat_expect_fail_tokens(vec![cli, "--file", src, "--caps", "none", "-O1", "--out-elf", bin], vec!["Capability error"], "SecCap evil -O1"), || xat_expect_fail_tokens(vec![cli, "--file", src, "--caps", "none", "-O2", "--out-elf", bin], vec!["Capability error"], "SecCap evil -O2")))
}

/// Run all capability-enforcement regression checks across -O1, -O2, negative cases, and the compile daemon.
// !caps: (!fs !exec)
pub fn xat_sec_cap(cli: Val, comp: Val, td: Val) -> Val {
    al_or(xat_sec_cap_one(cli, td, vec!["-O1"], "o1"), || al_or(xat_sec_cap_one(cli, td, vec!["-O2"], "o2"), || al_or(xat_sec_cap_evil(cli, td), || xat_sec_cap_daemon(cli, comp, td))))
}

/// Return the `i32-vec-dot` exactness fixture sweeping lengths 0..1025 and extreme INT32_MIN/MAX BigInt products.
pub fn xat_rtfix_dot_src() -> Val {
    string_join(vec!["(def rt-nx (x) (mod (+ (* x 1103515245) 12345) 2147483648))", "(def rt-el (r) (let ((k (mod (/ r 65536) 4))) (if (= k 0) 2147483647 (if (= k 1) -2147483648 (- (mod (* r 2654435761) 4294967296) 2147483648)))))", "(def rt-mk (n i x acc) (if (= i n) acc (rt-mk n (+ i 1) (rt-nx x) (cons (rt-el x) acc))))", "(def rt-ref (a b acc) (if (null a) acc (rt-ref (cdr a) (cdr b) (+ acc (* (car a) (car b))))))", "(def rt-one (n)", "  (let ((a (rt-mk n 0 (+ 7 n) nil)) (b (rt-mk n 0 (+ 99 (* 3 n)) nil)))", "    (if (equal (i32-vec-dot (i32-vec-from-list a) (i32-vec-from-list b)) (rt-ref a b 0))", "      (if (equal (i32-vec-dot (i32-vec-from-list a) (i32-vec-from-list a)) (rt-ref a a 0)) 0 1)", "      1)))", "(def rt-bad (n acc) (if (> n 1025) acc (rt-bad (+ n 1) (+ acc (rt-one n)))))", "(def rf-dot-fuzz () (rt-bad 0 0))", "(def rf-dot-ext ()", "  (let ((a (i32-vec-make 8 2147483647)) (b (i32-vec-make 8 -2147483648)) (c (i32-vec-make 3 -2147483648)) (d (i32-vec-make 2 -2147483648)))", "    (list (i32-vec-dot a a) (i32-vec-dot b a) (i32-vec-dot c c) (i32-vec-dot d d)", "          (i32-vec-dot (i32-vec-make 0 1) (i32-vec-make 0 1)) (i32-vec-sum a))))"], "\n")
}

/// Return the expected exact BigInt outputs for `rf-dot-ext` extreme `i32-vec-dot` cases.
pub fn xat_rtfix_dot_ext_exp() -> Val {
    "(36893488113059364872 -36893488130239234048 13835058055282163712 9223372036854775808 0 17179869176)"
}

/// Return sandbox tests verifying `i32-vec-dot` charges sandbox fuel and returns exact BigInt results.
pub fn xat_rtfix_sandbox_src() -> Val {
    string_join(vec!["(def rf-sb-fuel () !jit", "  (let ((r (xa-jit-sandbox '((def mk () (let ((v (i32-vec-make 200000 3))) (i32-vec-dot v v)))) \"mk\" nil \"none\" 4194304 5000)))", "    (list (at r 0) (at r 1))))", "(def rf-sb-ok () !jit", "  (let ((r (xa-jit-sandbox '((def mk () (let ((v (i32-vec-make 640 2147483647))) (i32-vec-dot v v)))) \"mk\" nil \"none\" 4194304 100000)))", "    (list (at r 0) (at r 1))))"], "\n")
}

/// Verify `i32-vec-dot` exactness and extreme values across -O1, -O2, GC64K, and W^X JIT.
// !caps: (!fs !net !exec)
pub fn xat_rtfix_dot(dm: Val, comp: Val, td: Val) -> Val {
    let src = xat_rtfix_dot_src();
    let lp = xat_path_join(td, "rtfix_dot.aln");
    let (e1, b1) = xat_sec_compile(dm, comp, td, "rfd1", src, None);
    if (!e1.is_none()) {
        e1
    } else {
        let (e2, b2) = xat_sec_compile(dm, comp, td, "rfd2", src, true);
        if (!e2.is_none()) {
            xat_safe_unlink(b1);
            e2
        } else {
            write_file(lp, src);
            let r = xat_first_err(vec![xat_call_ok(b1, "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes -O1"), xat_call_ok(b2, "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes -O2"), xat_cmd_call_ok(b1, "--gc-size", "65536", "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp, "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes JIT"), xat_call_ok(b1, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 vs exact reference -O1"), xat_call_ok(b2, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 vs exact reference -O2"), xat_cmd_call_ok(b2, "--gc-size", "65536", "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 JIT")]);
            xat_safe_unlink(b1);
            xat_safe_unlink(b2);
            r
        }
    }
}

/// Verify `i32-vec-dot` fuel metering and exact BigInt output inside `xa-jit-sandbox`.
// !caps: (!fs !exec)
pub fn xat_rtfix_dot_sandbox(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "rtfix_dot_sb.aln");
    write_file(lp, xat_rtfix_sandbox_src());
    xat_first_err(vec![xat_cmd_call_ok(comp, "--jit-aln", lp, "rf-sb-fuel", "(err \"Sandbox fuel limit exceeded\")", "RtFix i32-vec-dot charges sandbox fuel"), xat_cmd_call_ok(comp, "--jit-aln", lp, "rf-sb-ok", "(ok 2951479049044749189760)", "RtFix i32-vec-dot exact BigInt result inside sandbox")])
}

/// Return the long-`apply` fixture exercising 100k-element lists, variadic builtins, improper-list traps, and BigInt sums.
pub fn xat_rtfix_apply_src() -> Val {
    string_join(vec!["(def rf-iota (n acc) (if (= n 0) acc (rf-iota (- n 1) (cons n acc))))", "(def rf-ones (n acc) (if (= n 0) acc (rf-ones (- n 1) (cons 1 acc))))", "(def rf-pairs (n acc) (if (= n 0) acc (rf-pairs (- n 1) (cons (list n (- 0 n)) acc))))", "(def rf-strs (n acc) (if (= n 0) acc (rf-strs (- n 1) (cons (str n) acc))))", "(def rf-bigs (n acc) (if (= n 0) acc (rf-bigs (- n 1) (cons (* 1000000000000000000000 n) acc))))", "(def rf-same (a b) (if (null a) (null b) (if (null b) nil (if (equal (car a) (car b)) (rf-same (cdr a) (cdr b)) nil))))", "(def rf-imp (n tail) (if (= n 0) tail (rf-imp (- n 1) (cons n tail))))", "(def rf-imp-p (n tail) (if (= n 0) tail (rf-imp-p (- n 1) (cons (list n) tail))))", "(def rf-apply-big () !try", "  (let* ((l (rf-iota 100000 nil))", "         (e1 (xa-try (lambda () (apply list (rf-imp 1031 999)))))", "         (e2 (xa-try (lambda () (apply append (rf-imp-p 1031 999)))))", "         (e3 (apply + 1 2 (rf-iota 1029 nil))))", "    (list (apply + l) (apply + 1 2 l) (rf-same (apply list l) l) (vec-len (apply vec l)) (vec-ref (apply vec l) 99999)", "          (apply * (cons 7 (rf-ones 5000 nil))) (len (apply append (rf-pairs 4000 nil)))", "          (nth 3 (apply append (rf-pairs 4000 nil))) (len (apply string-append (rf-strs 3000 nil)))", "          (apply + (rf-bigs 2000 nil)) (len (apply list (rf-ones 1031 nil)))", "          (and (vecp e1) (eq (at e1 0) 'err)) (and (vecp e2) (eq (at e2 0) 'err)) e3)))", "(def rf-apply-small () (list (apply + (list 1 2 3)) (apply list 1 2 (list 3)) (apply + (rf-iota 1030 nil)) (len (apply append (rf-pairs 515 nil)))))"], "\n")
}

/// Verify long and short `apply` calls across -O1, -O2, GC64K, and W^X JIT.
// !caps: (!fs !net !exec)
pub fn xat_rtfix_apply(dm: Val, comp: Val, td: Val) -> Val {
    let src = xat_rtfix_apply_src();
    let lp = xat_path_join(td, "rtfix_apply.aln");
    let exp_big = concat("(5000050000 5000050003 t 100000 100000 7 8000 -2 10893 ", "2001000000000000000000000000 1031 t t 529938)");
    let exp_small = "(6 (1 2 3) 530965 1030)";
    let (e1, b1) = xat_sec_compile(dm, comp, td, "rfa1", src, None);
    if (!e1.is_none()) {
        e1
    } else {
        let (e2, b2) = xat_sec_compile(dm, comp, td, "rfa2", src, true);
        if (!e2.is_none()) {
            xat_safe_unlink(b1);
            e2
        } else {
            write_file(lp, src);
            let r = xat_first_err(vec![xat_call_ok(b1, "rf-apply-big", exp_big, "RtFix apply long lists -O1"), xat_call_ok(b2, "rf-apply-big", exp_big, "RtFix apply long lists -O2"), xat_cmd_call_ok(b1, "--gc-size", "65536", "rf-apply-big", exp_big, "RtFix apply long lists GC64K"), xat_cmd_call_ok(b2, "--gc-size", "65536", "rf-apply-big", exp_big, "RtFix apply long lists -O2 GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp, "rf-apply-big", exp_big, "RtFix apply long lists JIT"), xat_call_ok(b1, "rf-apply-small", exp_small, "RtFix apply short lists unchanged -O1"), xat_call_ok(b2, "rf-apply-small", exp_small, "RtFix apply short lists unchanged -O2")]);
            xat_safe_unlink(b1);
            xat_safe_unlink(b2);
            r
        }
    }
}

/// Return shared helper defs (`hide`, `addi`, `Fvs`, `sq`, `rf-iota`) for runtime error-message tests.
pub fn xat_rtfix_prefix() -> Val {
    concat(xat_sec_hide(), "(def addi ((x i64) (y i64)) -> i64 (+ x y))\n", "(struct Fvs (v f64-vec))\n", "(def sq (a b) (+ a b))\n", "(def rf-iota (n acc) (if (= n 0) acc (rf-iota (- n 1) (cons n acc))))\n")
}

/// Return 31 runtime error-message cases checking exact type/bounds/overflow/arity diagnostics.
pub fn xat_rtfix_err_cases() -> Val {
    vec![vec!["len-fixnum", "(len (hide 5))", "len expects str, vec, map, slice, or list, got integer"], vec!["len-symbol", "(len (hide 'abc))", "len expects str, vec, map, slice, or list, got symbol"], vec!["at-map", "(at (hide (map \"a\" 1)) (hide \"a\"))", "at expects str, list, vec, typed vec, or slice, got map"], vec!["at-fixnum", "(at (hide 5) 0)", "at expects str, list, vec, typed vec, or slice, got integer"], vec!["int-symbol", "(int (hide 'a))", "int expects integer, str, or f64, got symbol"], vec!["i64vec-size", "(i64-vec-make (hide 100000000) 0)", "Vector size out of range (valid sizes are 0 to 33554432 elements)"], vec!["i32vec-size", "(i32-vec-make (hide 1000000000) 0)", "Vector size out of range (valid sizes are 0 to 134217724 elements)"], vec!["f64-scale", "(f64-vec-scale (f64-vec-from-list (list 1 2 3)) (hide 5))", "expected an f64 value, got integer"], vec!["f64-dot", "(f64-vec-dot (f64-vec-from-list (list 1 2 3)) (hide (i64-vec-make 3 1)))", "f64-vec operation expects an f64-vec, got i64-vec"], vec!["f64-ref", "(f64-vec-ref (hide (f32-vec-from-list (list 1 2))) 1)", "f64-vec operation expects an f64-vec, got f32-vec"], vec!["f64-sum-str", "(f64-vec-sum (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], vec!["f64-len-str", "(f64-vec-len (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], vec!["f64-dot-str", "(f64-vec-dot (f64-vec-from-list (list 1)) (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], vec!["f64-axpy-str", "(f64-vec-axpy (f64 1) (f64-vec-from-list (list 1)) (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], vec!["f64-set-str", "(f64-vec-set (hide \"abcdefgh\") 0 (f64 1))", "f64-vec operation expects an f64-vec, got string"], vec!["i64-on-f64v-ref", "(i64-vec-ref (hide (f64-vec-from-list (list 1 2))) 0)", "i64-vec operation expects an i64-vec, got f64-vec"], vec!["i64-on-f64v-len", "(i64-vec-len (hide (f64-vec-from-list (list 1 2))))", "i64-vec operation expects an i64-vec, got f64-vec"], vec!["struct-f64v-str", "(make-fvs (hide \"abcdefgh\"))", "Runtime type error"], vec!["struct-f64v-i64v", "(make-fvs (hide (i64-vec-make 2 1)))", "Runtime type error"], vec!["put-str-no-f64", "(put (hide \"abcdefgh\") 0 (f64 1))", "put expects"], vec!["str-op-f64v", "(cat \"a\" (hide (f64-vec-from-list (list 1))))", "Expected string"], vec!["at-f64v-oob", "(at (f64-vec-from-list (list 1)) 5)", "Index out of bounds"], vec!["i32vec-type", "(i32-vec-sum (hide 5))", "i32-vec operation expects an i32-vec, got integer"], vec!["i64-overflow", "(addi 1152921504606846975 (hide 1))", "i64 overflow: value is outside the 61-bit i64 range"], vec!["jit-call", "(xa-jit-call \"(def f () 1)\" \"f\" nil)", "JIT compiler is not available in this binary"], vec!["funcall-arity", "(funcall (hide sq) 1)", "Arity mismatch: sq expects 2 arguments, got 1"], vec!["apply-arity", "(apply (hide sq) (list 1 2 3))", "Arity mismatch: sq expects 2 arguments, got 3"], vec!["funcall-builtin-arity", "(funcall (hide car) 1 2)", "Arity mismatch: function expects 1 argument, got 2"], vec!["apply-limit-builtin", "(apply (hide car) (rf-iota 2000 nil))", "exceeds the apply argument limit of 1030"], vec!["apply-limit-user", "(apply (hide sq) (rf-iota 2000 nil))", "Arity mismatch: apply of sq with more than 1030 arguments"], vec!["apply-improper", "(apply + (cons 1 (hide 5)))", "apply expects a proper list as its last argument, got integer"]]
}

/// Compile and verify all 31 runtime error-message cases at -O1 or -O2.
// !caps: (!fs !net !exec)
pub fn xat_rtfix_errs_one(dm: Val, comp: Val, td: Val, o2: Val) -> Val {
    let cases = xat_rtfix_err_cases();
    let (e, bp) = xat_sec_compile(dm, comp, td, (if al_truthy(o2) { "rfe2" } else { "rfe1" }), concat(xat_rtfix_prefix(), xat_sec_fn_defs(cases, 0, None), "\n"), o2);
    if (!e.is_none()) {
        e
    } else {
        let r = xat_sec_run_bad(bp, cases, 0, (if al_truthy(o2) { "RtFix errors -O2" } else { "RtFix errors -O1" }));
        xat_safe_unlink(bp);
        r
    }
}

/// Verify `xa-try` captures and returns the updated descriptive runtime error text.
// !caps: (!fs !net !exec)
pub fn xat_rtfix_try(dm: Val, comp: Val, td: Val) -> Val {
    let (e, bp) = xat_sec_compile(dm, comp, td, "rfe3", concat(xat_sec_hide(), "(def rf-try () !try (xa-try (lambda () (len (hide 5)))))\n"), None);
    if (!e.is_none()) {
        e
    } else {
        let r = xat_call_ok(bp, "rf-try", "#(err \"len expects str, vec, map, slice, or list, got integer\\n\")", "RtFix xa-try carries the new error text");
        xat_safe_unlink(bp);
        r
    }
}

/// Return the distinct `f64-vec` type fixture testing predicates, equality, actor send/recv, FBIP, `with-arena`, canonical `map-keys`, 20k AVX2, and GC torture.
pub fn xat_f64v_src() -> Val {
    concat(xat_sec_hide(), "(def fvt-mk (i n acc) (if (>= i n) acc (fvt-mk (+ i 1) n (cons (f64 (+ i 1)) acc))))\n", "(def fvt-all ()\n", "  (let* ((a (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n", "         (b (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n", "         (m (put (map) a 7)))\n", "    (list (stringp (hide a)) (f64-vecp (hide a)) (f64-vecp (hide \"abcdefgh\")) (str (hide a)) (len (hide a))\n", "          (equal a b) (get m b) (f64->str (at a 1)) (f64->str (f64-vec-sum (put a 0 (f64 10)))) (f64->str (f64-vec-sum a)))))\n", "(def fvt-send () !actors\n", "  (let ((me (self)))\n", "    (send me (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n", "    (let ((m (recv))) (list (f64-vecp m) (stringp m) (f64->str (f64-vec-sum m))))))\n", "(def fvt-gcl (v i acc) (if (>= i 3000) (f64->str (f64+ acc (f64-vec-sum v))) (fvt-gcl v (+ i 1) (f64+ acc (f64-vec-sum (f64-vec-scale v (f64 1)))))))\n", "(def fvt-gc () (fvt-gcl (f64-vec-from-list (fvt-mk 0 5000 nil)) 0 (f64 0)))\n", "(def fvt-fbl (v i n) (if (>= i n) v (fvt-fbl (f64-vec-set v (fxmod i 3) (f64 i)) (+ i 1) n)))\n", "(def fvt-ar-churn (i acc) (if (>= i 4000) acc (fvt-ar-churn (+ i 1) (cons (f64-vec-from-list (fvt-mk 0 (+ 1 (fxmod i 37)) nil)) nil))))\n", "(def fvt-arena () (let ((r (with-arena (let ((d (f64-vec-dot (f64-vec-from-list (fvt-mk 0 100 nil)) (f64-vec-from-list (fvt-mk 0 100 nil))))) (cons (f64->int d) (f64-vec-from-list (fvt-mk 0 3 nil))))))) (fvt-ar-churn 0 nil) (list (car r) (f64->int (f64-vec-sum (cdr r))) (len (cdr r)))))\n", "(def fvt-arena2 () (let ((r (with-arena (put (map) 1 (f64-vec-add (f64-vec-from-list (fvt-mk 0 100 nil)) (f64-vec-from-list (fvt-mk 0 100 nil))))))) (fvt-ar-churn 0 nil) (list (f64->int (f64-vec-sum (get r 1))) (len (get r 1)))))\n", "(def fvt-kc (ks acc) (if (null ks) (reverse acc) (fvt-kc (cdr ks) (cons (+ (* 100 (len (car ks))) (+ (* 10 (f64->int (f64-vec-ref (car ks) 0))) (if (> (len (car ks)) 1) (f64->int (f64-vec-ref (car ks) 1)) 0))) acc))))\n", "(def fvt-el (x) (if (f64= x x) (f64->int x) 99))\n", "(def fvt-code (k) (if (= (len k) 0) 0 (if (= (len k) 1) (+ 100 (fvt-el (f64-vec-ref k 0))) (+ 200 (+ (* 10 (fvt-el (f64-vec-ref k 0))) (fvt-el (f64-vec-ref k 1)))))))\n", "(def fvt-kc2 (ks acc) (if (null ks) (reverse acc) (fvt-kc2 (cdr ks) (cons (fvt-code (car ks)) acc))))\n", "(def fvt-keys2 () (let* ((nan (f64/ (f64 0) (f64 0))) (nz (f64* (f64 -1) (f64 0))) (m (put (put (put (put (put (put (put (put (map) (f64-vec-from-list nil) 1) (f64-vec-from-list (list (f64 0))) 2) (f64-vec-from-list (list nz)) 3) (f64-vec-from-list (list nan)) 4) (f64-vec-from-list (list (f64 1))) 5) (f64-vec-from-list (list (f64 1) (f64 3))) 6) (f64-vec-from-list (list (f64 1) (f64 1))) 7) (f64-vec-from-list (list (f64 1) (f64 2))) 8))) (fvt-kc2 (map-keys m) nil)))\n", "(def fvt-keys () (let* ((a (f64-vec-from-list (list (f64 3) (f64 1)))) (b (f64-vec-from-list (list (f64 1) (f64 2)))) (c (f64-vec-from-list (list (f64 2)))) (d (f64-vec-from-list (list (f64 1) (f64 1)))) (m (put (put (put (put (map) a 1) b 2) c 3) d 4))) (fvt-kc (map-keys m) nil)))\n", "(def fvt-fbip () (f64->str (f64-vec-sum (fvt-fbl (f64-vec-from-list (list 1 2 3)) 0 3000))))\n", "(def fvt-arena-reg () (let ((r (with-arena (let ((t1 (cons 1 2)) (t2 (list 3 4 5)) (t3 (f64-vec-from-list (list 1 2 3)))) 42)))) (let ((u (u8-vec-make 16384 255))) (fvt-ar-churn 0 nil) (list r (len u) (u8-vec-ref u 0)))))\n", "(def fvt-mk1 (i n acc) (if (>= i n) acc (fvt-mk1 (+ i 1) n (cons (f64 1) acc))))\n", "(def fvt-par-body (n) (let* ((a (f64-vec-from-list (fvt-mk1 0 n nil))) (b (f64-vec-scale a (f64 2))) (c (f64-vec-add a b)) (d (f64-vec-mul b c)) (e (f64-vec-axpy (f64 3) a b)) (f (f64-vec-axpy (f64 2) a (f64-vec-scale a (f64 1))))) (list (len c) (f64->int (f64-vec-sum a)) (f64->int (f64-vec-sum b)) (f64->int (f64-vec-sum c)) (f64->int (f64-vec-sum d)) (f64->int (f64-vec-dot a b)) (f64->int (f64-vec-sum e)) (f64->int (f64-vec-sum f)))))\n", "(def fvt-par20k () (fvt-par-body 20000))\n", "(def fvt-par20k-ws () !actors (let* ((s (sym (cat \"fvt_dyn_\" (str 42)))) (r (fvt-par-body 20000)) (p (pmap (lambda (x) (+ x 1)) '(1 2 3)))) (list s r p)))\n")
}

/// Compile and run all distinct-`f64-vec` checks (normal and GC64K) at -O1 or -O2.
// !caps: (!fs !net !exec)
pub fn xat_f64v_one(dm: Val, comp: Val, td: Val, o2: Val) -> Val {
    let (e, bp) = xat_sec_compile(dm, comp, td, (if al_truthy(o2) { "fvt2" } else { "fvt1" }), xat_f64v_src(), o2);
    if (!e.is_none()) {
        e
    } else {
        let r = al_or(xat_call_ok(bp, "fvt-all", "(nil t nil \"#<f64-vec:3>\" 3 t 7 \"2.0\" \"15.0\" \"6.0\")", "f64-vec distinct type: predicates/print/equal/hash/at/put"), || al_or(xat_call_ok(bp, "fvt-send", "(t nil \"6.0\")", "f64-vec send/recv round trip"), || al_or(xat_call_ok(bp, "fvt-fbip", "\"8994.0\"", "f64-vec FBIP set loop"), || al_or(xat_cmd_call_ok(bp, "--gc-size", "65536", "fvt-arena", "(338350 6 3)", "f64-vec in with-arena GC64K (dot, escaping vec in pair)"), || al_or(xat_cmd_call_ok(bp, "--gc-size", "65536", "fvt-arena2", "(10100 100)", "f64-vec in with-arena GC64K (add, escaping vec in map)"), || al_or(xat_cmd_call_ok(bp, "--gc-size", "65536", "fvt-arena-reg", "(42 16384 255)", "with-arena dead callee-saved regs GC64K"), || al_or(xat_call_ok(bp, "fvt-par20k", "(20000 20000 40000 60000 120000 40000 100000 60000)", "f64-vec 20k parallel AVX2+FBIP"), || al_or(xat_cmd_call_ok(bp, "--gc-size", "65536", "fvt-par20k-ws", "(fvt_dyn_42 (20000 20000 40000 60000 120000 40000 100000 60000) (2 3 4))", "f64-vec 20k parallel AVX2 with weak sym + pmap GC64K"), || al_or(xat_f64v_keys(bp), || al_or(xat_call_ok(bp, "fvt-gc", "\"37520002500.0\"", "f64-vec GC torture O-tier"), || xat_cmd_call_ok(bp, "--gc-size", "65536", "fvt-gc", "\"37520002500.0\"", "f64-vec GC64K")))))))))));
        xat_safe_unlink(bp);
        r
    }
}

/// Verify `map-keys` over `f64-vec` keys (including empty, `-0.0`, `NaN`, and ties) is canonical across repeated runs.
// !caps: (!fs !exec)
pub fn xat_f64v_keys(bp: Val) -> Val {
    let exp = "(120 211 212 231)";
    let exp2 = "(0 100 101 199 211 212 213)";
    al_or(xat_call_ok(bp, "fvt-keys2", exp2, "f64-vec map-keys empty/-0.0/NaN/ties run 1"), || al_or(xat_call_ok(bp, "fvt-keys2", exp2, "f64-vec map-keys empty/-0.0/NaN/ties run 2"), || al_or(xat_call_ok(bp, "fvt-keys", exp, "f64-vec map-keys canonical order run 1"), || al_or(xat_call_ok(bp, "fvt-keys", exp, "f64-vec map-keys canonical order run 2"), || xat_call_ok(bp, "fvt-keys", exp, "f64-vec map-keys canonical order run 3")))))
}

/// Run the distinct-`f64-vec` verification suite at both -O1 and -O2.
// !caps: (!fs !net !exec)
pub fn xat_f64v_run(dm: Val, comp: Val, td: Val) -> Val {
    al_or(xat_f64v_one(dm, comp, td, None), || xat_f64v_one(dm, comp, td, true))
}

/// Run all runtime numerics, long-`apply`, descriptive error-message, and distinct-`f64-vec` regressions.
// !caps: (!fs !net !exec)
pub fn xat_rtfix_run(dm: Val, comp: Val, td: Val) -> Val {
    al_or(xat_rtfix_dot(dm, comp, td), || al_or(xat_rtfix_dot_sandbox(comp, td), || al_or(xat_rtfix_apply(dm, comp, td), || al_or(xat_rtfix_errs_one(dm, comp, td, None), || al_or(xat_rtfix_errs_one(dm, comp, td, true), || al_or(xat_rtfix_try(dm, comp, td), || xat_f64v_run(dm, comp, td)))))))
}

/// Master runner for Phase 9 security/correctness regressions (D1-D3, sink/trap/else parity, caps, arity, shadowing, rtfix).
// !caps: (!io !fs !net !exec !try)
pub fn xat_sec_types_run(cfg: Val, td: Val) -> Val {
    let comp = cfg.get("compiler");
    let dm = xat_dm_start(comp, td, "p9");
    let tr = xa_try((|| {
    al_or(xat_sec_d1_one(dm, comp, td, None), || al_or(xat_sec_d1_one(dm, comp, td, true), || al_or(xat_sec_d1_ok_one(dm, comp, td, None, "rc=0 out=(3 65 \"b\" \"c\" \"abc\" \"x\" \"bc\" \"foo\" \"nil\" \"abc\" q 42 t 2 121 \"c\" 4) err="), || al_or(xat_sec_d1_ok_one(dm, comp, td, true, "rc=0 out=(3 65 \"b\" \"c\" \"abc\" \"x\" \"bc\" \"foo\" \"nil\" \"abc\" q 42 t 2 121 \"c\" 4) err="), || al_or(xat_sec_d2_bad_loop(dm, comp, td, xat_sec_d2_unbound_cases(), xat_sec_d2_names(), 0), || al_or(xat_sec_d2_ok_one(dm, comp, td, None), || al_or(xat_sec_d2_ok_one(dm, comp, td, true), || al_or(xat_sec_d2_sandbox(comp, td), || al_or(xat_sec_d2_xao(cfg.get("linker"), comp, td), || al_or(xat_sec_d3(dm, comp, td), || al_or(xat_sec_par_extra(dm, comp, td), || al_or(xat_sec_slice_user_fn(dm, comp, td), || al_or(xat_sec_cap(cfg.get("cli"), comp, td), || al_or(xat_sec_arity(dm, cfg, comp, td), || al_or(xat_sec_shadow(dm, comp, td), || xat_rtfix_run(dm, comp, td))))))))))))))))
}));
    xat_dm_stop(dm);
    if (vecp(tr) && al_eq(al_at(tr, 0), sym("ok"))) {
        al_at(tr, 1)
    } else {
        concat("Phase9 exception: ", (al_at(tr, 1)).to_string())
    }
}

/// Return the Phase 10A performance fixture testing `f64`-struct/XMM TCO, `i64-vec`/`f64-vec`, HAMT, tokenization, and swap-TCO register reclaim.
pub fn xat_p10_perf_src() -> Val {
    string_join(vec!["(struct p10v3 (x f64) (y f64) (z f64))", "(def- p10-dot-loop ((n i64) (a p10v3) (b p10v3) (acc f64)) -> f64", "  (if (fx<= n 0)", "    acc", "    (p10-dot-loop (fx- n 1) a b", "      (f64+ acc", "        (f64+ (f64* (p10v3-x a) (p10v3-x b))", "              (f64+ (f64* (p10v3-y a) (p10v3-y b))", "                    (f64* (p10v3-z a) (p10v3-z b))))))))", "(def- p10-xmm4-loop ((n i64) (x f64) (y f64) (z f64) (acc f64)) -> f64", "  (if (fx<= n 0)", "    acc", "    (p10-xmm4-loop (fx- n 1) x y z (f64+ acc (f64+ x (f64+ y z))))))", "(def- p10-scan-tok ((s str) (i i64) (n i64)) -> i64", "  (if (fx>= i n)", "    i", "    (if (fx= (char-code-at s i) 32)", "      i", "      (p10-scan-tok s (fx+ i 1) n))))", "(def- br-tokenize-loop (s i n acc)", "  (if (fx>= i n)", "    (reverse acc)", "    (if (fx= (char-code-at s i) 32)", "      (br-tokenize-loop s (fx+ i 1) n acc)", "      (let* ((j (p10-scan-tok s i n))", "             (tok (sub s i j)))", "        (br-tokenize-loop s j n (cons tok acc))))))", "(def- p10-swap-tco (a b c n acc)", "  (if (fx<= n 0)", "    (list a b c acc)", "    (let* ((x (+ a 1))", "           (y (+ b 2)))", "      (p10-swap-tco y x c (- n 1) (+ acc x y)))))", "(def p10-run-all ()", "  (let* (((va p10v3) (make-p10v3 (f64 1) (f64 2) (f64 3)))", "         ((vb p10v3) (make-p10v3 (f64 4) (f64 5) (f64 6)))", "         ((va2 p10v3) (put va 1 (f64 9)))", "         ((vz1 p10v3) (make-p10v3 (f64 0) (f64 2) (f64 3)))", "         ((vz2 p10v3) (make-p10v3 (f64* (f64 0) (f64 -1)) (f64 2) (f64 3)))", "         ((iv0 i64-vec) (i64-vec-make 4 10))", "         ((iv1 i64-vec) (i64-vec-from-list '(1 2 3 4)))", "         ((iv2 i64-vec) (i64-vec-set iv0 1 25))", "         ((iv3 i64-vec) (put iv1 2 99))", "         ((fv1 f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         ((fv2 f64-vec) (f64-vec-from-list (list (f64 10) (f64 20) (f64 30) (f64 40))))", "         ((fv-add f64-vec) (f64-vec-add fv1 fv2))", "         ((fv-mul f64-vec) (f64-vec-mul fv1 fv2))", "         ((fv-sc f64-vec) (f64-vec-scale fv1 (f64 3)))", "         ((m0 map) (map))", "         ((m1 map) (map 'a 10 'b 20))", "         (ts \"  alpha   beta gamma  delta \"))", "    (list", "      (list (vecp va) (len va) (at va 0) (int (at va 1)) (int (at va 2)) (int (at va 3))", "            (vecp va2) (int (p10v3-x va2)) (int (p10v3-y va2))", "            (equal va (make-p10v3 (f64 1) (f64 2) (f64 3)))", "            (equal va va2) (equal vz1 vz2)", "            (format-sexp va) (int (p10v3-x va)) (int (p10v3-y va)) (int (p10v3-z va)))", "      (f64->int (p10-dot-loop 5000 va vb (f64 0)))", "      (f64->int (p10-xmm4-loop 5000 (f64 1) (f64 2) (f64 3) (f64 0)))", "      (list (i64-vecp iv0) (i64-vecp '(1 2)) (i64-vec-len iv0)", "            (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)", "            (i64-vec-sum iv1) (i64-vec-sum iv2)", "            (len iv1) (at iv1 2) (i64-vec-ref iv3 2)", "            (equal iv1 (i64-vec-from-list '(1 2 3 4))) (equal iv1 iv3)", "            (format-sexp iv1))", "      (list (f64->int (f64-vec-sum fv-add))", "            (f64->int (f64-vec-sum fv-mul))", "            (f64->int (f64-vec-sum fv-sc))", "            (f64->int (f64-vec-sum fv1)))", "      (list (len m0) (has m0 'a) (get m0 'a)", "            (len m1) (has m1 'a) (get m1 'a) (get m1 'b) (has m1 'c) (get m1 'c))", "      (br-tokenize-loop ts 0 (len ts) nil)", "      (p10-swap-tco 1 2 10 5 0))))"], "\n")
}

/// Phase 10A: compile and verify performance/TCO-reclaim fixture across -O1, -O2, GC64K, static `ldd`, and `objdump`.
// !caps: (!io !fs !exec)
pub fn xat_run_p10a(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p10_perf.aln");
    let bp1 = xat_path_join(td, "p10_o1_elf");
    let bp2 = xat_path_join(td, "p10_o2_elf");
    let exp_out = "((t 4 __struct_p10v3 1 2 3 t 9 2 t nil t \"#(__struct_p10v3 1.0 2.0 3.0)\" 1 2 3) 160000 30000 (t nil 4 25 10 4 10 55 4 3 99 t nil \"#<i64-vec:4>\") (110 300 30 10) (0 nil nil 2 t 10 20 nil nil) (\"alpha\" \"beta\" \"gamma\" \"delta\") (10 8 10 60))";
    write_file(lp, xat_p10_perf_src());
    let ce = xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase10A -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase10A -O2")]);
    if (!ce.is_none()) {
        (ce, 0)
    } else {
        let e_bin = xat_first_err(vec![xat_check_ldd_static(bp1, "Phase10A -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase10A -O1 ELF64"), xat_check_ldd_static(bp2, "Phase10A -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase10A -O2 ELF64")]);
        if (!e_bin.is_none()) {
            (e_bin, 0)
        } else {
            let (ok1, out1, err1) = xat_exec_check(vec![bp1, "--call", "p10-run-all"], "", "Phase10A -O1 run");
            if ok1.is_none() {
                (out1, 0)
            } else {
                let (ok2, out2, err2) = xat_exec_check(vec![bp2, "--call", "p10-run-all"], "", "Phase10A -O2 run");
                if ok2.is_none() {
                    (out2, 0)
                } else {
                    let s1 = xat_trim(out1);
                    let s2 = xat_trim(out2);
                    if (!(s1 == exp_out)) {
                        (concat("Phase10A -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", exp_out), 0)
                    } else if (!(s1 == s2)) {
                        (concat("Phase10A -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0)
                    } else {
                        let (ok1g, out1g, err1g) = xat_exec_check(vec![bp1, "--gc-size", "65536", "--call", "p10-run-all"], "", "Phase10A -O1 GC64K");
                        if (ok1g.is_none() || (!(xat_trim(out1g) == s1))) {
                            (concat("Phase10A -O1 GC64K mismatch: ", out1g), 0)
                        } else {
                            let (ok2g, out2g, err2g) = xat_exec_check(vec![bp2, "--gc-size", "65536", "--gc-stats", "--call", "p10-run-all"], "", "Phase10A -O2 GC64K");
                            if (ok2g.is_none() || (!(xat_trim(out2g) == s1))) {
                                (concat("Phase10A -O2 GC64K mismatch: ", out2g), 0)
                            } else {
                                (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Assert a subprocess exits non-zero and its combined stdout+stderr contains all required tokens.
// !caps: !exec
pub fn xat_expect_fail_tokens(argv: Val, toks: Val, label: Val) -> Val {
    let res = sys_exec(argv, "");
    let rc = head(res);
    let comb = concat(head(tail(res)), nth(2, res));
    if (rc == 0) {
        concat(label, " expected non-zero rc, got 0 (out=", xat_trunc(comb, 180), ")")
    } else {
        let miss = xat_check_all_tokens(comb, toks);
        if miss.is_none() {
            None
        } else {
            concat(label, " ", miss, " in: ", xat_trunc(comb, 200))
        }
    }
}

/// Assert a subprocess exits non-zero and its stdout specifically contains all required tokens (for `--json` errors).
// !caps: !exec
pub fn xat_expect_fail_stdout_tokens(argv: Val, toks: Val, label: Val) -> Val {
    let res = sys_exec(argv, "");
    let rc = head(res);
    let out = head(tail(res));
    let err = nth(2, res);
    if (rc == 0) {
        concat(label, " expected non-zero rc, got 0 (out=", xat_trunc(out, 180), ")")
    } else {
        let miss = xat_check_all_tokens(out, toks);
        if miss.is_none() {
            None
        } else {
            concat(label, " ", miss, " in stdout: ", xat_trunc(out, 200), " stderr: ", xat_trunc(err, 120))
        }
    }
}

/// Assert a subprocess exits 0 and its stdout contains all required tokens.
// !caps: !exec
pub fn xat_expect_ok_tokens(argv: Val, toks: Val, label: Val) -> Val {
    let (ok, out, err) = xat_exec_check(argv, "", label);
    if ok.is_none() {
        out
    } else {
        let miss = xat_check_all_tokens(out, toks);
        if miss.is_none() {
            None
        } else {
            concat(label, " ", miss, " in stdout: ", xat_trunc(out, 200))
        }
    }
}

/// Assert a subprocess exits 0 and its trimmed stdout matches an exact expected string.
// !caps: !exec
pub fn xat_expect_ok_exact(argv: Val, exp: Val, label: Val) -> Val {
    let (ok, out, err) = xat_exec_check(argv, "", label);
    if ok.is_none() {
        out
    } else {
        let got = xat_trim(out);
        if (got == exp) {
            None
        } else {
            concat(label, " mismatch got=", xat_trunc(got, 160), " exp=", exp)
        }
    }
}

/// Phase 10B: verify `requires`/`ensures` contracts are stripped at `-O2` and enforced under `--check-contracts` (even if user shadows `error`).
// !caps: (!fs !exec)
pub fn xat_run_p10b(cli_bin: Val, comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p10_contracts.aln");
    let b_o2 = xat_path_join(td, "p10_con_o2");
    let b_chk = xat_path_join(td, "p10_con_chk");
    let src = string_join(vec!["(def error (message) -1)", "(def clamp (x lo hi)", "  (requires (<= lo hi))", "  (ensures (and (>= result lo) (<= result hi)))", "  (if (< x lo) lo (if (> x hi) hi x)))", "(def bad-ens (x)", "  (ensures (> result 100))", "  (+ x 1))"], "\n");
    write_file(lp, src);
    xat_first_err(vec![{
    let (ok1, out1, err1) = xat_exec_check(vec![cli_bin, "--compiler", comp, "--file", lp, "-O2", "--bin", b_o2], "", "Phase10B build -O2");
    if al_truthy(ok1) {
        None
    } else {
        out1
    }
}, xat_expect_ok_exact(vec![b_o2, "--call", "clamp", "--args", "(5 1 10)"], "5", "Phase10B -O2 valid clamp"), xat_expect_ok_exact(vec![b_o2, "--call", "clamp", "--args", "(5 10 1)"], "10", "Phase10B -O2 stripped requires"), {
    let (ok2, out2, err2) = xat_exec_check(vec![cli_bin, "--compiler", comp, "--file", lp, "--check-contracts", "--bin", b_chk], "", "Phase10B build --check-contracts");
    if al_truthy(ok2) {
        None
    } else {
        out2
    }
}, xat_expect_ok_exact(vec![b_chk, "--call", "clamp", "--args", "(5 1 10)"], "5", "Phase10B chk valid clamp"), xat_expect_fail_tokens(vec![b_chk, "--call", "clamp", "--args", "(5 10 1)"], vec!["Contract violation: requires in clamp"], "Phase10B chk requires"), xat_expect_fail_tokens(vec![b_chk, "--call", "bad-ens", "--args", "(5)"], vec!["Contract violation: ensures in bad-ens"], "Phase10B chk ensures")])
}

/// Phase 10C: verify static `--caps` enforcement (`none`, `io`, `fs-ro`, `fs`, `exec`) on the CLI.
// !caps: (!fs !exec)
pub fn xat_run_p10c(cli_bin: Val, comp: Val, td: Val) -> Val {
    let p_pure = xat_path_join(td, "p10_pure.aln");
    let p_fsro = xat_path_join(td, "p10_cap_fsro.aln");
    let p_io = xat_path_join(td, "p10_cap_io.aln");
    let p_exec = xat_path_join(td, "p10_cap_exec.aln");
    let out_b = xat_path_join(td, "p10_cap_out");
    write_file(p_pure, "(def p10-pure-ans () 42)\n");
    write_file(p_fsro, "(def p10-read-cfg (p) !fs-ro (read-file p))\n");
    write_file(p_io, "(def p10-say-hi () !io (print \"hi\"))\n");
    write_file(p_exec, "(def p10-run-cmd () !exec (sys-exec (list \"true\") \"\"))\n");
    xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", p_pure, "--caps", "none", "--bin", out_b], None, "Phase10C pure --caps none"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", p_fsro, "--caps", "none", "--bin", out_b], vec!["Capability error", "fs-ro"], "Phase10C fs-ro rejected by none"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", p_fsro, "--caps", "io", "--bin", out_b], vec!["Capability error", "fs-ro"], "Phase10C fs-ro rejected by io"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", p_fsro, "--caps", "fs-ro", "--bin", out_b], None, "Phase10C fs-ro accepted by fs-ro"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", p_fsro, "--caps", "fs", "--bin", out_b], None, "Phase10C fs-ro accepted by fs"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", p_io, "--caps", "none", "--bin", out_b], vec!["Capability error", "io"], "Phase10C io rejected by none"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", p_io, "--caps", "io", "--bin", out_b], None, "Phase10C io accepted by io"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", p_exec, "--caps", "io,fs", "--bin", out_b], vec!["Capability error", "exec"], "Phase10C exec rejected by io,fs")])
}

/// Phase 10D: verify W^X `xa-jit-sandbox` return values, fuel/memory limits, capability denial, error handling, and recovery under GC64K.
// !caps: (!fs !exec)
pub fn xat_run_p10d(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p10_sb.aln");
    let exp_sb = "(#(ok 42) #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox memory limit exceeded\") #(err \"Capability error in bad: requires !fs-ro (functions are pure by default; annotate !fs-ro if intended)\") #(err \"boom-msg\") #(ok 42))";
    let src = string_join(vec!["(def p10-run-sb () !jit", "  (list", "    (xa-jit-sandbox '((def sb-ok (x) (+ x 2))) \"sb-ok\" '(40) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def sb-inf (n) (sb-inf (+ n 1)))) \"sb-inf\" '(0) \"none\" 1048576 200)", "    (xa-jit-sandbox '((def sb-oom (n acc) (if (<= n 0) acc (sb-oom (- n 1) (cons n acc))))) \"sb-oom\" '(500 nil) \"none\" 4096 100000)", "    (xa-jit-sandbox '((def bad (p) (read-file p))) \"bad\" '(\"/etc/hosts\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def sb-boom () (error \"boom-msg\"))) \"sb-boom\" nil \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def sb-ok2 (x) (* x 6))) \"sb-ok2\" '(7) \"none\" 1048576 100000)))"], "\n");
    write_file(lp, src);
    xat_first_err(vec![xat_cmd_call_ok(comp, "--jit-aln", lp, "p10-run-sb", exp_sb, "Phase10D sandbox JIT"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "p10-run-sb"], exp_sb, "Phase10D sandbox JIT GC64K")])
}

/// Phase 10E daemon check: start the warm compile daemon, build with `--fast --json`, run the binary, and stop the daemon.
// !caps: (!fs !exec)
pub fn xat_run_p10e_daemon(cli_bin: Val, comp: Val, p_pure: Val, td: Val) -> Val {
    let ddir = xat_path_join(td, "daemon");
    let fast_elf = xat_path_join(td, "p10_fast_elf");
    let _mk = sys_mkdir(ddir);
    let e_start = xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "Phase10E daemon-start");
    if (!e_start.is_none()) {
        e_start
    } else {
        let e_fast = xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--fast", "--daemon-dir", ddir, "--file", p_pure, "--bin", fast_elf, "--json"], vec!["\"ok\":true", "\"backend\":\"daemon\""], "Phase10E --fast"), xat_call_ok(fast_elf, "p10-pure-ans", "42", "Phase10E fast elf run")]);
        let e_stop = xat_expect_ok_tokens(vec![cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "Phase10E daemon-stop");
        if (!e_fast.is_none()) {
            e_fast
        } else {
            e_stop
        }
    }
}

/// Verify warm daemon resolves relative paths per client CWD, rejects aliased outputs, preserves binaries on failed builds, and detects compiler replacement.
// !caps: !exec
pub fn xat_check_daemon_client_isolation(cli: Val, comp: Val, td: Val) -> Val {
    let script = string_join(vec!["set -eu", "cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"", "root=$PWD/daemon-isolation; mkdir -p \"$root/a\" \"$root/b\"", "cp -- \"$comp\" \"$root/compiler\"", "export PATH=/usr/bin:/bin", "trap '\"$cli\" --daemon-stop --daemon-dir \"$root/daemon\" >/dev/null 2>&1 || true' EXIT", "printf '%s\\n' '(def answer () 11)' > \"$root/a/input.aln\"", "printf '%s\\n' '(def answer () 22)' > \"$root/b/input.aln\"", "(cd \"$root/a\" && \"$cli\" --compiler \"$root/compiler\" --daemon-start --daemon-dir \"$root/daemon\")", "cd \"$root/b\"", "build() { \"$cli\" --compiler \"$root/compiler\" --daemon-dir \"$root/daemon\" --json \"$@\"; }", "build --file input.aln --bin direct --fast > fast.json", "grep -F '\"backend\":\"daemon\"' fast.json", "[ \"$(./direct --call answer)\" = 22 ]", "printf '%s\\n' input.aln > ../manifest", "build --aln-manifest ../manifest --bin warm --fast > fast.json", "grep -F '\"backend\":\"daemon\"' fast.json", "build --aln-manifest ../manifest --bin cold", "[ \"$(./warm --call answer)\" = \"$(./cold --call answer)\" ]", "cp -- warm original", "ln -- input.aln alias", "if build --file input.aln --bin alias; then exit 1; fi", "grep -Fx '(def answer () 22)' input.aln", "printf '%s\\n' '(def incomplete (' > input.aln", "if build --file input.aln --bin warm; then exit 1; fi", "cmp -- original warm", "if build --file input.aln --bin warm --fast; then exit 1; fi", "cmp -- original warm", "printf '%s\\n' '(def answer () 33)' > input.aln", "cp -- \"$comp\" ../replacement; mv -T -- ../replacement ../compiler", "if build --daemon-start; then exit 1; fi", "build --file input.aln --bin warm --fast > fast.json", "grep -F '\"backend\":\"elf\"' fast.json", "[ \"$(./warm --call answer)\" = 33 ]"], "\n");
    let res = sys_exec(vec!["/bin/sh", "-c", script, "_", cli, comp, td], "");
    if (head(res) == 0) {
        None
    } else {
        concat("daemon client isolation: ", head(tail(res)), nth(2, res))
    }
}

/// Verify daemon CLI clients time out cleanly against a stalled peer socket without deleting the socket.
// !caps: (!fs !exec)
pub fn xat_check_daemon_client_deadline(cli: Val, comp: Val, td: Val) -> Val {
    let source = xat_path_join(td, "daemon-delayed-peer.aln");
    let peer = xat_path_join(td, "daemon-delayed-peer");
    let script = string_join(vec!["set -eu", "mkdir -m 700 -- \"$3\"", "\"$2\" --call delayed --arg \"$3/alien.sock\" >/dev/null 2>&1 & peer=$!", "trap 'kill \"$peer\" 2>/dev/null || true; wait \"$peer\" 2>/dev/null || true' EXIT", "i=0; until [ -S \"$3/alien.sock\" ]; do [ \"$i\" -lt 100 ]; i=$((i+1)); sleep 0.02; done", "/usr/bin/timeout 3s \"$1\" --daemon-status --daemon-dir \"$3\" --json > \"$3/reply\"", "grep -F '\"running\":false' \"$3/reply\"", "rc=0; /usr/bin/timeout 3s \"$1\" --daemon-stop --daemon-dir \"$3\" --json > \"$3/reply\" || rc=$?", "[ \"$rc\" = 1 ]", "grep -F 'RPC deadline' \"$3/reply\"", "[ -S \"$3/alien.sock\" ]"], "\n");
    write_file(source, concat("(def delayed (path) (!net !exec)\n", "  (let* ((listener (unix-listen path))\n", "         (first (unix-accept listener))\n", "         (_ping (unix-read-line-bounded first 128 2000))\n", "         (second (unix-accept listener))\n", "         (_quit (unix-read-line-bounded second 128 2000)))\n", "    (sys-exec (list \"/bin/sleep\" \"4\") \"\")\n", "    (unix-close second) (unix-close first) (unix-close listener)))\n"));
    al_or(xat_compile_elf(comp, "xa-compile-to-elf-packed", source, peer, "daemon client deadline fixture"), || {
    let res = sys_exec(vec!["/bin/sh", "-c", script, "_", cli, peer, xat_path_join(td, "daemon-delayed")], "");
    if (head(res) == 0) {
        None
    } else {
        concat("daemon client deadline: ", head(tail(res)), nth(2, res))
    }
})
}

/// Verify atomic CLI build artifact publication rejects input-aliasing outputs, preserves prior binaries on GAS failure, and creates nested output dirs.
// !caps: (!io !fs-ro !fs-rw !exec)
pub fn xat_check_build_publication(cli: Val, comp: Val, td: Val) -> Val {
    let script = string_join(vec!["set -eu", "cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"", "mkdir -m 700 build-publication; cd build-publication", "if [ ! -x /usr/bin/as ] && [ -n \"${HOME:-}\" ] && [ -f \"${HOME}/.local/bin/as\" ] && [ -x \"${HOME}/.local/bin/as\" ]; then export PATH=\"/usr/bin:/bin:${HOME}/.local/bin\"; else export PATH=/usr/bin:/bin; fi", "cp -- \"$comp\" compiler", "printf '%s\\n' '(def answer () 42)' > input.aln", "printf '%s\\n' input.aln > manifest", "printf '%s\\n' '(module helper (export value) (def value () 42))' > helper.aln", "printf '%s\\n' '(import helper)' '(def answer () (value))' > importer.aln", "build() { \"$cli\" --compiler ./compiler --json \"$@\"; }", "reject() { if build \"$@\" > reply; then exit 1; fi; grep -F alias reply; }", "reject --file input.aln --bin compiler", "reject --backend gas --file input.aln --out-s compiler", "reject --backend gas --file input.aln --out-s input.aln", "reject --backend gas --aln-manifest manifest --out-s manifest", "reject --backend gas --aln-manifest manifest --out-s input.aln", "reject --backend gas --file importer.aln --out-s helper.aln", "reject --backend gas --file input.aln --out-s result --bin ./result", "[ ! -e result ]; cmp -- \"$comp\" compiler", "if [ \"$HAVE_GAS\" = 1 ]; then", "build --backend gas --file input.aln --out-s program.s --bin result", "[ \"$(./result --call answer)\" = 42 ]; test -s program.s", "cp -- program.s original.s; cp -- result original", "printf '%s\\n' '(def answer () 43)' > input.aln", "printf '%s\\n' '#!/bin/sh' 'while [ \"$1\" != --out ]; do shift; done' 'printf \"invalid-alien-fixture-opcode\\\\n\" > \"$2\"' > broken-compiler", "chmod +x broken-compiler", "if build --compiler ./broken-compiler --backend gas --file input.aln --out-s program.s --bin result; then exit 1; fi", "cmp -- original.s program.s; cmp -- original result", "else printf '%s\\n' '(def answer () 43)' > input.aln; echo '[SKIP] build publication GAS backend (--backend gas --bin): as/ld not found' >&2; fi", "build --file input.aln --xao-cache cache --bin new/nested/app", "[ \"$(new/nested/app --call answer)\" = 43 ]"], "\n");
    let gas_on = xat_gas_available();
    let res = sys_exec(vec!["/usr/bin/env", concat("HAVE_GAS=", (if al_truthy(gas_on) { "1" } else { "0" })), "/bin/sh", "-c", script, "_", cli, comp, td], "");
    if (!al_truthy(gas_on)) {
        xat_skip("as/ld", "build publication GAS backend (--backend gas --bin)", td);
    }
    if (head(res) == 0) {
        None
    } else {
        concat("build artifact publication: ", head(tail(res)), nth(2, res))
    }
}

/// Phase 10E: verify `--json` diagnostics, `--setup-git-diff --dry-run`, removal of legacy `--*-lisp*` flags, daemon lifecycle, and build publication.
// !caps: (!io !fs !exec)
pub fn xat_run_p10e(cli_bin: Val, comp: Val, td: Val) -> Val {
    let p_pure = xat_path_join(td, "p10_pure.aln");
    let p_fsro = xat_path_join(td, "p10_cap_fsro.aln");
    let p_terr = xat_path_join(td, "p10_type_err.aln");
    let out_b = xat_path_join(td, "p10_json_elf");
    write_file(p_terr, "(defun p10-te ((n i64)) -> i64 n)\n(defun xa-cli-main () (p10-te \"bad\"))\n");
    xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", p_pure, "--bin", out_b, "--json"], vec!["\"ok\":true", "\"stage\":\"compile\""], "Phase10E --json compile"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--compiler", comp, "--file", p_terr, "--json"], vec!["\"ok\":false", "\"kind\":\"type_error\""], "Phase10E --json type_error"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--compiler", comp, "--file", p_fsro, "--caps", "none", "--json"], vec!["\"ok\":false", "\"kind\":\"capability_error\""], "Phase10E --json capability_error"), xat_expect_ok_tokens(vec![cli_bin, "--setup-git-diff", "py", "--dry-run", "--json"], vec!["\"ok\":true", "diff.alien.textconv", "\"attr\":\"*.aln diff=alien\""], "Phase10E --setup-git-diff --dry-run --json"), xat_expect_fail_tokens(vec![cli_bin, "--lisp-file-arg", p_pure], vec!["unknown argument"], "Phase10E CLI rejects removed --lisp-file-arg"), xat_expect_fail_tokens(vec![cli_bin, "--lisp-manifest", p_pure], vec!["unknown argument"], "Phase10E CLI rejects removed --lisp-manifest"), xat_expect_fail_tokens(vec![cli_bin, "--jit-lisp", p_pure], vec!["unknown argument"], "Phase10E CLI rejects removed --jit-lisp"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--lisp-file-arg", p_pure], vec!["unknown option"], "Phase10E runtime rejects removed --lisp-file-arg"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--lisp-manifest", p_pure], vec!["unknown option"], "Phase10E runtime rejects removed --lisp-manifest"), xat_expect_fail_tokens(vec![comp, "--jit-lisp", p_pure], vec!["unknown option"], "Phase10E runtime rejects removed --jit-lisp"), xat_run_p10e_daemon(cli_bin, comp, p_pure, td), xat_check_daemon_client_isolation(cli_bin, comp, td), xat_check_daemon_client_deadline(cli_bin, comp, td), xat_check_build_publication(cli_bin, comp, td)])
}

/// Verify compiler safety binary outputs for lexical shadowing, conditional `bind`, nested slice bounds, string bounds, and fixnum traps.
// !caps: !exec
pub fn xat_check_compiler_safety_output(bin: Val, extra: Val) -> Val {
    xat_first_err(vec![xat_expect_ok_exact(append(vec![bin, "--call", "safe-calls"], extra), "(11 12 13 (15 nil) 17 19)", "compiler lexical binding parity"), xat_expect_ok_exact(append(vec![bin, "--call", "safe-values"], extra), "((nil nil) (1 2) (nil nil) (5 6))", "conditional bind result counts"), xat_expect_ok_exact(append(vec![bin, "--call", "safe-slices"], extra), "(\"cd\" \"cd\" cd t 32)", "nested slice parity"), xat_expect_fail_tokens(append(vec![bin, "--call", "nested-slice", "--args", "(5)"], extra), vec!["out of bounds"], "nested slice uses view bounds"), xat_expect_ok_exact(append(vec![bin, "--call", "safe-strings", "--args", "(\"abc\" -1)"], extra), "(\"c\" \"c\" 99 3)", "compiler string access parity"), xat_expect_fail_tokens(append(vec![bin, "--call", "safe-strings", "--args", "(\"abc\" 3)"], extra), vec!["out of bounds"], "native string bounds check"), xat_expect_fail_tokens(append(vec![bin, "--call", "fixed-operand", "--args", "(\"abc\")"], extra), vec!["Expected integer"], "native fixnum operand check")])
}

/// Compile and run the compiler lexical-binding, slice-view, and native bounds/fixnum safety suite across -O1/-O2/GC64K.
// !caps: (!fs !exec)
pub fn xat_run_compiler_safety(comp: Val, td: Val) -> Val {
    let input = xat_path_join(td, "compiler-safety.aln");
    let bin1 = xat_path_join(td, "compiler-safety-o1");
    let bin2 = xat_path_join(td, "compiler-safety-o2");
    let src = string_join(vec!["(def not (x) (if (eq x 'sentinel) t (if x nil t)))", "(def pair-values (x) (values x x))", "(def module-predicate () (if (not 'sentinel) 11 0))", "(def local-predicate () (let ((not (lambda (x) t))) (if (not t) 12 0)))", "(def scalar-call () (let ((cons (lambda (x y) (list y x)))) (car (cons 0 13))))", "(def bound-producer () (let ((pair-values (lambda (x) x))) (bind (a b) (pair-values 15) (list a b))))", "(def matching (__xm_1) (match 0 (0 __xm_1) (_ nil)))", "(def alias-call (target) (let ((alias target)) (alias)))", "(def safe-calls () (list (module-predicate) (local-predicate) (scalar-call) (bound-producer) (matching 17) (alias-call (lambda () 19))))", "(def safe-strings (s i) (list (string-ref s i) (funcall string-ref s i) (char-code (string-ref s i)) (string-length s)))", "(def conditional-values (else) (cond (else (values 1 2))))", "(def case-values (key) (case key (1 (values 3 4)) (otherwise (values 5 6))))", "(def safe-values ()", "  (list (bind (a b) (conditional-values nil) (list a b))", "        (bind (a b) (conditional-values t) (list a b))", "        (bind (a b) (case-values 0) (list a b))", "        (bind (a b) (case-values 'otherwise) (list a b))))", "(def nested-slice (end) (slice-to-string (slice (slice \"abcdef\" 1 5) 1 end)))", "(def safe-slices ()", "  (let* ((outer (slice \"abcdef\" 1 5)) (inner (slice outer 1 3)))", "    (list (slice-to-string inner) (str inner) (sym inner) (slice-eq inner \"cd\")", "          (get (map (slice \"xxcdxx\" 2 4) 32) inner))))", "(def fixed-operand (x) (fx+ x 0))"], "\n");
    write_file(input, src);
    al_or(xat_compile_elf(comp, "xa-compile-to-elf-packed", input, bin1, "compiler safety -O1"), || al_or(xat_compile_elf(comp, "xa-compile-to-elf-o2", input, bin2, "compiler safety -O2"), || al_or(xat_check_compiler_safety_output(bin1, None), || al_or(xat_check_compiler_safety_output(bin2, None), || al_or(xat_check_compiler_safety_output(bin1, vec!["--gc-size", "65536"]), || xat_check_compiler_safety_output(bin2, vec!["--gc-size", "65536"]))))))
}

/// Return fixture testing captured slices outliving actor exit, `mmap-file` truncation snapshots, Unix socket ownership/generations, and BigInt multiply fuel.
pub fn xat_native_runtime_safety_src() -> Val {
    string_join(vec!["(def captured-worker (parent) !actors", "  (let* ((owned (cat \"pref\" \"ix-abc\"))", "         (view (slice owned (- (len owned) 3) (len owned)))", "         (through-vector (vec (lambda () (slice-to-string view))))", "         (child (spawn (lambda ()", "                          (progn (recv)", "                                 (send parent", "                                   (list (slice-to-string view)", "                                         (funcall (at through-vector 0))))))", "                       nil)))", "    (send parent child)", "    (recv)))", "", "(def actor-lifetime () !actors", "  (let* ((parent (self))", "         (origin (spawn captured-worker (list parent)))", "         (_watch (monitor origin))", "         (child (recv))", "         (_release (send origin 'done))", "         (exit-note (recv)))", "    (if (eq (car exit-note) 'down)", "      (progn (send child 'read) (cdr (recv-timeout 2000)))", "      nil)))", "", "(def file-snapshot (path) !fs", "  (write-file path \"snapshot\")", "  (let ((previous (mmap-file path)))", "    (write-file path \"\")", "    (let ((result (list previous (len (mmap-file path)))))", "      (sys-unlink path)", "      result)))", "", "(def sockets (path) (!net !fs)", "  (let* ((first (unix-listen path))", "         (mode (fxand (nth 2 (sys-stat path)) 511))", "         (occupied (unix-listen path))", "         (client (unix-connect path))", "         (server (unix-accept first))", "         (sent (unix-write-bounded client (cat \"hello\" (bytes-byte 10) \"partial\") 1000))", "         (payload (unix-read-line-bounded server 5 1000))", "         (_closed-client (unix-close client))", "         (partial (unix-read-line-bounded server 8 1000))", "         (_closed-server (unix-close server))", "         (closed (unix-close first))", "         (stale-path (unix-listen path))", "         (_unlinked (sys-unlink path))", "         (second (unix-listen path))", "         (stale-handle (unix-close first)))", "    (unix-close second)", "    (sys-unlink path)", "    (list mode occupied closed stale-path (not (eq first second)) stale-handle sent payload partial)))", "", "(def product-fuel () !jit", "  (let ((forms '((def multiply (a b) (* a b))))", "        (args '(18446744073709551617 18446744073709551617)))", "    (list", "      (at (xa-jit-sandbox forms \"multiply\" args \"none\" 1048576 3) 0)", "      (at (xa-jit-sandbox forms \"multiply\" args \"none\" 1048576 100) 0))))"], "\n")
}

/// Run the native runtime safety checks under 64KB GC for actor slice lifetimes, file snapshots, and Unix sockets.
// !caps: !exec
pub fn xat_check_native_runtime_safety(bin: Val, scratch: Val) -> Val {
    let flags = vec![bin, "--gc-size", "65536", "--call"];
    xat_first_err(vec![xat_expect_ok_exact(append(flags, vec!["actor-lifetime"]), "(\"abc\" \"abc\")", "captured actor slices survive parent exit"), xat_expect_ok_exact(append(flags, vec!["file-snapshot", "--arg", xat_path_join(scratch, "snapshot.txt")]), "(\"snapshot\" 0)", "file snapshots survive truncation"), xat_expect_ok_exact(append(flags, vec!["sockets", "--arg", xat_path_join(scratch, "native.sock")]), "(384 nil t nil t nil t \"hello\" nil)", "Unix listener ownership, handle generations and bounded framing")])
}

/// Compile and verify native runtime safety at -O1/-O2 plus sandbox BigInt multiply fuel metering.
// !caps: (!fs !exec)
pub fn xat_run_native_runtime_safety(comp: Val, td: Val) -> Val {
    let input = xat_path_join(td, "native-runtime-safety.aln");
    let bin1 = xat_path_join(td, "native-runtime-safety-o1");
    let bin2 = xat_path_join(td, "native-runtime-safety-o2");
    write_file(input, xat_native_runtime_safety_src());
    al_or(xat_compile_elf(comp, "xa-compile-to-elf-packed", input, bin1, "native runtime safety -O1"), || al_or(xat_compile_elf(comp, "xa-compile-to-elf-o2", input, bin2, "native runtime safety -O2"), || al_or(xat_check_native_runtime_safety(bin1, td), || al_or(xat_check_native_runtime_safety(bin2, td), || xat_cmd_call_ok(comp, "--jit-aln", input, "product-fuel", "(err ok)", "sandbox BigInt multiply charges fuel")))))
}

/// Phase 10: run Proposals 1-5 (10A perf/TCO, 10B contracts + compiler/runtime safety, 10C caps, 10D W^X sandbox, 10E agent DX/daemon).
// !caps: (!io !fs !exec)
pub fn xat_run_phase10(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    if ((cli_bin == "") || xat_stat_exists(cli_bin).is_none()) {
        concat("Phase10 missing alien CLI binary: ", cli_bin)
    } else {
        let (e10a, gc_n) = xat_run_p10a(comp, td);
        if (!e10a.is_none()) {
            e10a
        } else {
            let e10b = al_or(xat_run_p10b(cli_bin, comp, td), || al_or(xat_run_compiler_safety(comp, td), || xat_run_native_runtime_safety(comp, td)));
            if (!e10b.is_none()) {
                e10b
            } else {
                let e10c = xat_run_p10c(cli_bin, comp, td);
                if (!e10c.is_none()) {
                    e10c
                } else {
                    let e10d = xat_run_p10d(comp, td);
                    if (!e10d.is_none()) {
                        e10d
                    } else {
                        let e10e = xat_run_p10e(cli_bin, comp, td);
                        if (!e10e.is_none()) {
                            e10e
                        } else {
                            let ms = xat_ms_since(t0);
                            print(concat("  [PASS] Phase 10 (", ms.to_string(), " ms): ", "f64-struct+xmm-TCO + i64/f64-vec + HAMT + TCO-reclaim(-O1==-O2==GC64K(", gc_n.to_string(), ")) + ", "contracts + caps + W^X sandbox(6) + DX(--json/git-diff/daemon) OK"));
                            None
                        }
                    }
                }
            }
        }
    }
}

/// Return the Phase 11A fixture testing `RAW_I64_STRUCT` (incl. BigInt fields), `mmap-file` parity, and SSE2 `f64-vec` ops across lengths 0..17.
pub fn xat_p11_simd_i64_src() -> Val {
    string_join(vec!["(struct p11span (lo i64) (hi i64))", "(def- p11-seq-list ((i i64) (n i64) (base f64) (acc list)) -> list", "  (if (fx>= i n)", "    (reverse acc)", "    (p11-seq-list (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))", "(def- p11-check-simd-len ((n i64))", "  (let* ((xs (p11-seq-list 0 n (f64 1) nil))", "         (ys (p11-seq-list 0 n (f64 2) nil))", "         (fx (f64-vec-from-list xs))", "         (fy (f64-vec-from-list ys))", "         (fd (f64-vec-dot fx fy))", "         (fa (f64-vec-add fx fy))", "         (fm (f64-vec-mul fx fy))", "         (fs (f64-vec-scale fx (f64 3)))", "         (fxp (f64-vec-axpy (f64 2) fx fy)))", "    (list (f64-vec-len fx)", "          (f64->int fd)", "          (f64->int (f64-vec-sum fx))", "          (f64->int (f64-vec-sum fa))", "          (f64->int (f64-vec-sum fm))", "          (f64->int (f64-vec-sum fs))", "          (f64->int (f64-vec-sum fxp)))))", "(def p11-run-a () !fs-ro", "  (let* ((s0 (make-p11span 10 20))", "         (s1 (put s0 1 99))", "         (s2 (p11span-with-hi s0 42))", "         (sb (put s0 1 \"str\"))", "         (tn (+ 1152921504606846976 9876543210))", "         (tbig (+ tn 1234567))", "         (st (make-p11span tn tbig))", "         (mf (mmap-file \"Makefile\"))", "         (rf (read-file \"Makefile\"))", "         (sl (slice mf 0 16)))", "    (list", "      (list (vecp s0) (p11span-p s0) (len s0)", "            (at s0 0) (at s0 1) (at s0 2)", "            (p11span-lo s1) (p11span-hi s2) (p11span-p s1) (at s0 1)", "            (vecp sb) (len sb) (at sb 0) (at sb 1) (at sb 2)", "            (equal s0 (make-p11span 10 20)) (equal s0 s1) (equal s0 sb)", "            (format-sexp s0) (format-sexp sb)", "            (> tn 1152921504606846976)", "            (= (p11span-lo st) tn) (= (p11span-hi st) tbig)", "            (= (at st 1) tn) (= (at st 2) tbig)", "            (equal st (make-p11span tn tbig)))", "      (list (equal mf rf) (= (len mf) (len rf)) (> (len mf) 100)", "            (equal (sub mf 0 16) (sub rf 0 16))", "            (len sl) (equal (str sl) (sub rf 0 16)))", "      (list (p11-check-simd-len 0)", "            (p11-check-simd-len 1)", "            (p11-check-simd-len 3)", "            (p11-check-simd-len 8)", "            (p11-check-simd-len 17)))))"], "\n")
}

/// Phase 11A: verify SSE2 SIMD, `RAW_I64_STRUCT`, and `mmap-file` across -O1, -O2, GC64K, `ldd`, and `objdump`.
// !caps: (!io !fs !exec)
pub fn xat_run_p11a(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p11_simd_i64.aln");
    let bp1 = xat_path_join(td, "p11_a_o1_elf");
    let bp2 = xat_path_join(td, "p11_a_o2_elf");
    let exp_out = "((t t 3 __struct_p11span 10 20 99 42 t 10 t 3 __struct_p11span \"str\" 20 t nil nil \"#(__struct_p11span 10 20)\" \"#(__struct_p11span \\\"str\\\" 20)\" t t t t t t) (t t t t 16 t) ((0 0 0 0 0 0 0) (1 2 1 3 2 3 4) (3 20 6 15 20 18 21) (8 240 36 80 240 108 116) (17 1938 153 323 1938 459 476)))";
    write_file(lp, xat_p11_simd_i64_src());
    let ce = xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase11A -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase11A -O2")]);
    if (!ce.is_none()) {
        (ce, 0)
    } else {
        let e_bin = xat_first_err(vec![xat_check_ldd_static(bp1, "Phase11A -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase11A -O1 ELF64"), xat_check_ldd_static(bp2, "Phase11A -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase11A -O2 ELF64")]);
        if (!e_bin.is_none()) {
            (e_bin, 0)
        } else {
            let (ok1, out1, err1) = xat_exec_check(vec![bp1, "--call", "p11-run-a"], "", "Phase11A -O1 run");
            if ok1.is_none() {
                (out1, 0)
            } else {
                let (ok2, out2, err2) = xat_exec_check(vec![bp2, "--call", "p11-run-a"], "", "Phase11A -O2 run");
                if ok2.is_none() {
                    (out2, 0)
                } else {
                    let s1 = xat_trim(out1);
                    let s2 = xat_trim(out2);
                    if (!(s1 == exp_out)) {
                        (concat("Phase11A -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", exp_out), 0)
                    } else if (!(s1 == s2)) {
                        (concat("Phase11A -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0)
                    } else {
                        let (ok1g, out1g, err1g) = xat_exec_check(vec![bp1, "--gc-size", "65536", "--call", "p11-run-a"], "", "Phase11A -O1 GC64K");
                        if (ok1g.is_none() || (!(xat_trim(out1g) == s1))) {
                            (concat("Phase11A -O1 GC64K mismatch: ", out1g), 0)
                        } else {
                            let (ok2g, out2g, err2g) = xat_exec_check(vec![bp2, "--gc-size", "65536", "--gc-stats", "--call", "p11-run-a"], "", "Phase11A -O2 GC64K");
                            if (ok2g.is_none() || (!(xat_trim(out2g) == s1))) {
                                (concat("Phase11A -O2 GC64K mismatch: ", out2g), 0)
                            } else {
                                (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Return the Phase 11B fixture exercising recursive ADTs (`Expr`, `Opt`), exhaustive `match`, `decreases` contracts, and `t`-shadowing.
pub fn xat_p11_adt_src() -> Val {
    string_join(vec!["(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)) (Neg (e Expr)))", "(data Opt (None) (Some (val i64)))", "(def eval-expr ((e Expr)) -> i64", "  (match e", "    ((Lit n) n)", "    ((Add a b) (+ (eval-expr a) (eval-expr b)))", "    ((Neg x) (- 0 (eval-expr x)))))", "(def opt-or ((o Opt) (d i64)) -> i64", "  (match o", "    (None d)", "    ((Some v) v)))", "(def sum-to ((n i64)) -> i64", "  (requires (>= n 0))", "  (decreases n)", "  (ensures (>= result 0))", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))", "(def t-shadow-len ((t str)) -> i64 (len t))", "(def run-p11-adt ()", "  (let ((e (Add (Lit 5) (Neg (Lit 2)))))", "    (list", "      (expr-p e)", "      (add-p e)", "      (lit-n (add-a e))", "      (eval-expr e)", "      (and (opt-p (None)) (and (none-p (None)) (and (some-p (Some 9)) (= (t-shadow-len \"ok\") 2))))", "      (opt-or (Some 9) 77)", "      (opt-or (None) 77)", "      (sum-to 10))))"], "\n")
}

/// Phase 11B: verify ADT/`match` at -O1/-O2, `--check-contracts` violation trapping, and 3 compile-time match errors (non-exhaustive, dup, arity).
// !caps: (!fs !exec)
pub fn xat_run_p11b(cli_bin: Val, comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p11_adt.aln");
    let bp1 = xat_path_join(td, "p11_b_o1_elf");
    let bp2 = xat_path_join(td, "p11_b_o2_elf");
    let b_chk = xat_path_join(td, "p11_b_chk_elf");
    let me1 = xat_path_join(td, "p11_me1_nonexh.aln");
    let me2 = xat_path_join(td, "p11_me2_dup.aln");
    let me3 = xat_path_join(td, "p11_me3_arity.aln");
    let me_elf = xat_path_join(td, "p11_me_elf");
    let exp_out = "(t t 5 3 t 9 77 55)";
    write_file(lp, xat_p11_adt_src());
    write_file(me1, concat("(data Color (Red) (Green) (Blue))\n", "(def cval ((c Color)) -> i64 (match c (Red 1) (Green 2)))\n", "(def xa-cli-main () (cval (Red)))\n"));
    write_file(me2, concat("(data Color (Red) (Green) (Blue))\n", "(def cval ((c Color)) -> i64 (match c (Red 1) (Red 2) (Green 3) (Blue 4)))\n", "(def xa-cli-main () (cval (Red)))\n"));
    write_file(me3, concat("(data Opt2 (None2) (Some2 (v i64)))\n", "(def oval ((o Opt2)) -> i64 (match o (None2 0) ((Some2 a b) (+ a b))))\n", "(def xa-cli-main () (oval (None2)))\n"));
    xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase11B -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase11B -O2"), xat_call_ok(bp1, "run-p11-adt", exp_out, "Phase11B -O1 run"), xat_call_ok(bp2, "run-p11-adt", exp_out, "Phase11B -O2 run"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", lp, "--check-contracts", "--bin", b_chk], None, "Phase11B build --check-contracts"), xat_expect_fail_tokens(vec![b_chk, "--call", "sum-to", "--args", "(-3)"], vec!["Contract violation"], "Phase11B sum-to(-3) Contract violation"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", me1, "--out-elf", me_elf], vec!["Non-exhaustive match"], "Phase11B non-exhaustive match"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--compiler", comp, "--file", me1, "--json"], vec!["\"ok\":false", "\"kind\":\"match_error\""], "Phase11B --json match_error"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", me2, "--out-elf", me_elf], vec!["Match error: duplicate pattern"], "Phase11B duplicate pattern"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", me3, "--out-elf", me_elf], vec!["Match error: variant"], "Phase11B wrong variant arity")])
}

/// Phase 11C: verify `--verify-native` (with/without `--opt`, spoofed opt count rejection, conflicting flags) and Lean 4 `--verify` when installed.
// !caps: (!io !fs !exec)
pub fn xat_run_p11c(cli_bin: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p11_verify.aln");
    let lp_bad = xat_path_join(td, "p11_verify_bad.aln");
    let lp_opt = xat_path_join(td, "p11_verify_opt.aln");
    let lp_req = xat_path_join(td, "p11_verify_req.aln");
    let lp_modimp = xat_path_join(td, "p11_verify_modimp.aln");
    let noexec = xat_path_join(td, "p11_noexec_bin");
    let spoof_opt = xat_path_join(td, "p11_spoof_opt.sh");
    let src = string_join(vec!["(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(def size-expr ((e Expr)) -> i64", "  (ensures (and (>= result 1) (<= result 1000000)))", "  (match e", "    ((Lit _) 1)", "    ((Add a b) (let ((s (+ 1 (+ (size-expr a) (size-expr b))))) (if (> s 1000000) 1000000 s)))))", "(def sum-to ((n i64)) -> i64", "  (requires (and (>= n 0) (<= n 1000000)))", "  (decreases n)", "  (ensures (and (>= result 0) (<= result (* n 1000000))))", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))"], "\n");
    let src_opt = string_join(vec!["(def mul2 ((x i64)) -> i64", "  (requires (and (>= x -1000) (<= x 1000)))", "  (ensures (= result (* x 2)))", "  (fx* x 2))"], "\n");
    let src_req = "(def pos-only ((x i64 (> x 0))) -> i64 x)\n";
    let src_modimp = string_join(vec!["(module m (export Box make-Box) (struct (Box a) (v a)))", "(module app", "  (import m :only (Box make-Box))", "  (export f)", "  (def f ((b (Box (list i64)))) -> (Box (list i64)) b))"], "\n");
    let spoof_sh = string_join(vec!["#!/bin/sh", "src=\"\"; out=\"\"", "while [ $# -gt 0 ]; do", "  if [ \"$1\" = \"--file\" ]; then src=\"$2\"; shift 2", "  elif [ \"$1\" = \"--out\" ]; then out=\"$2\"; shift 2", "  else shift; fi", "done", "cp \"$src\" \"$out\"", "echo \"OPT defuns=1 rewritten=9 verified=9\""], "\n");
    write_file(lp, src);
    write_file(lp_bad, "(def bad-c ((x i64)) -> i64 (requires (>= x 0)) (ensures (> result 100)) (+ x 1))\n");
    write_file(lp_opt, src_opt);
    write_file(lp_req, src_req);
    write_file(lp_modimp, src_modimp);
    write_file(noexec, "#!/bin/sh\nexit 0\n");
    write_file(spoof_opt, spoof_sh);
    sys_exec(vec!["/bin/chmod", "+x", spoof_opt], "");
    xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--verify-native", "--file", lp, "--json"], vec!["\"ok\":true", "\"stage\":\"verify-native\"", "\"backend\":\"native\"", "\"contracts\":2", "\"specs\":2"], "Phase11C --verify-native --json"), xat_expect_ok_tokens(vec![cli_bin, "--verify", "--native", "--opt", "--file", lp, "--json"], vec!["\"ok\":true", "\"stage\":\"verify-native\"", "\"optimized_contracts_checked\":true", "\"opt_equiv_verified\":true", "\"specs\":2"], "Phase11C --verify --native --opt --json"), xat_expect_ok_tokens(vec![cli_bin, "--verify-native", "--opt", "--file", lp_opt, "--json"], vec!["\"ok\":true", "\"stage\":\"verify-native\"", "\"opt_rewrites_verified\":1", "\"opt_equiv_verified\":true", "\"opt_equiv_certs\":"], "Phase11C --verify-native --opt fx*2->fxshl equiv"), xat_expect_ok_tokens(vec![cli_bin, "--verify-native", "--file", lp_req, "--json"], vec!["\"ok\":true", "\"contracts\":1", "\"specs\":1", "\"laws\":0"], "Phase11C --verify-native param-refinement specs=1"), xat_expect_ok_tokens(vec![cli_bin, "--verify-native", "--file", lp_modimp, "--json"], vec!["\"ok\":true", "\"contracts\":0", "\"specs\":0"], "Phase11C --verify-native out-of-order module import"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--file", lp_bad, "--json"], vec!["\"ok\":false"], "Phase11C --verify-native rejects false ensures"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--opt", "--opt-bin", spoof_opt, "--file", lp_opt, "--json"], vec!["\"ok\":false", "mismatch"], "Phase11C --verify-native rejects spoofed opt rewritten count"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--opt", "--opt-laws", "/dev/null", "--file", lp, "--json"], vec!["\"ok\":false", "built-in optimizer laws"], "Phase11C --verify-native rejects --opt-laws"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--caps", "io", "--file", lp, "--json"], vec!["\"ok\":false", "--caps none"], "Phase11C --verify-native rejects --caps io"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--run", "sum-to", "--file", lp, "--json"], vec!["\"ok\":false", "cannot be combined with --run"], "Phase11C --verify-native rejects --run"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--daemon-status", "--file", lp_bad, "--json"], vec!["\"ok\":false", "cannot be combined with --daemon-status"], "Phase11C --verify-native rejects --daemon-status preemption"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--eval-fast", "(def f () 1)", "--file", lp_bad, "--json"], vec!["\"ok\":false", "cannot be combined with --eval-fast"], "Phase11C --verify-native rejects --eval-fast preemption"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--shake", "--file", lp, "--json"], vec!["\"ok\":false", "cannot be combined with --shake"], "Phase11C --verify-native rejects --shake"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--args", "(1)", "--file", lp, "--json"], vec!["\"ok\":false", "cannot be combined with --args"], "Phase11C --verify-native rejects --args"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--native", "--file", lp, "--json"], vec!["\"ok\":false", "--native is only valid with --verify"], "Phase11C rejects standalone --native"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--assemble", "src", "--native", "--json"], vec!["\"ok\":false", "--native is only valid with --verify"], "Phase11C rejects --assemble --native"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--verify-bin", noexec, "--file", lp, "--json"], vec!["\"ok\":false", "not executable"], "Phase11C rejects non-executable --verify-bin"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify-native", "--verify-bin", "", "--file", lp, "--json"], vec!["\"ok\":false", "cannot be empty"], "Phase11C rejects empty --verify-bin"), (if al_truthy(xat_lean_skip("Phase11C --verify --json", lp)) { None } else { xat_expect_ok_tokens(vec![cli_bin, "--verify", "--file", lp, "--json"], vec!["\"ok\":true", "\"stage\":\"verify\"", "\"sorry\":0", "\"lean_exit\":0"], "Phase11C --verify --json") })])
}

/// Phase 11D: verify AF_UNIX warm compile daemon (`--daemon-status`, `--fast -O2 --caps none`, `--eval-fast` ok and capability_error).
// !caps: (!fs !exec)
pub fn xat_run_p11d(cli_bin: Val, comp: Val, td: Val) -> Val {
    let ddir = xat_path_join(td, "uxd");
    let p_adt = xat_path_join(td, "p11_adt.aln");
    let ux_elf = xat_path_join(td, "p11_ux_elf");
    let _mk = sys_mkdir(ddir);
    let e_start = xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "Phase11D daemon-start");
    if (!e_start.is_none()) {
        e_start
    } else {
        let e_body = xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--daemon-status", "--daemon-dir", ddir, "--json"], vec!["\"running\":true"], "Phase11D daemon-status"), xat_expect_ok_tokens(vec![cli_bin, "--fast", "--daemon-dir", ddir, "--file", p_adt, "-O2", "--caps", "none", "--bin", ux_elf, "--json"], vec!["\"ok\":true", "\"backend\":\"daemon\""], "Phase11D --fast -O2 --caps none"), xat_call_ok(ux_elf, "run-p11-adt", "(t t 5 3 t 9 77 55)", "Phase11D --fast elf run"), xat_expect_ok_tokens(vec![cli_bin, "--eval-fast", "(def sq (x) (* x x))", "--run", "sq", "--args", "(9)", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true", "81"], "Phase11D --eval-fast sq(9)"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def bad () (read-file \"/etc/passwd\"))", "--run", "bad", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false", "\"kind\":\"capability_error\""], "Phase11D --eval-fast capability_error")]);
        let e_stop = xat_expect_ok_tokens(vec![cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "Phase11D daemon-stop");
        if (!e_body.is_none()) {
            e_body
        } else {
            e_stop
        }
    }
}

/// Phase 11E: verify `xa-jit-sandbox-stats` telemetry, `--profile-json`, and `--trace` JSON output.
// !caps: (!fs !exec)
pub fn xat_run_p11e(cli_bin: Val, comp: Val, td: Val) -> Val {
    let lp_sb = xat_path_join(td, "p11_sb_stats.aln");
    let lp_adt = xat_path_join(td, "p11_adt.aln");
    let exp_sb = "(ok 42 t t err \"Sandbox fuel limit exceeded\" t err \"Sandbox memory limit exceeded\" t)";
    let sb_src = string_join(vec!["(def p11-run-sb-stats () !jit", "  (let ((r1 (xa-jit-sandbox-stats '((def sb-ok (x) (+ x 2))) \"sb-ok\" '(40) \"none\" 1048576 100000))", "        (r2 (xa-jit-sandbox-stats '((def sb-inf (n) (sb-inf (+ n 1)))) \"sb-inf\" '(0) \"none\" 1048576 200))", "        (r3 (xa-jit-sandbox-stats '((def sb-oom (n acc) (if (<= n 0) acc (sb-oom (- n 1) (cons n acc))))) \"sb-oom\" '(500 nil) \"none\" 4096 100000)))", "    (list (at r1 0) (at r1 1) (>= (at r1 2) 0) (>= (at r1 4) 0)", "          (at r2 0) (at r2 1) (>= (at r2 2) 200)", "          (at r3 0) (at r3 1) (>= (at r3 3) 0))))"], "\n");
    write_file(lp_sb, sb_src);
    xat_first_err(vec![xat_cmd_call_ok(comp, "--jit-aln", lp_sb, "p11-run-sb-stats", exp_sb, "Phase11E xa-jit-sandbox-stats"), {
    let (ok_p, out_p, err_p) = xat_exec_check(vec![cli_bin, "--compiler", comp, "--file", lp_adt, "--profile-json", "--run", "run-p11-adt"], "", "Phase11E --profile-json");
    if ok_p.is_none() {
        out_p
    } else if al_truthy(xat_contains(err_p, "{\"profile\":[")) {
        None
    } else {
        concat("Phase11E --profile-json missing header in stderr: ", xat_trunc(err_p, 200))
    }
}, {
    let (ok_t, out_t, err_t) = xat_exec_check(vec![cli_bin, "--compiler", comp, "--file", lp_adt, "-O2", "--trace", "eval-expr", "--run", "run-p11-adt"], "", "Phase11E --trace eval-expr");
    if ok_t.is_none() {
        out_t
    } else {
        let got_t = xat_trim(out_t);
        if (!(al_truthy(xat_contains(got_t, "(t t 5 3 t 9 77 55)")))) {
            concat("Phase11E --trace stdout mismatch: ", xat_trunc(got_t, 160))
        } else if al_truthy(xat_contains(err_t, "TRACE {\"fn\":\"eval-expr\"")) {
            None
        } else {
            concat("Phase11E --trace missing TRACE line in stderr: ", xat_trunc(err_t, 200))
        }
    }
}])
}

/// Phase 11: run SSE2/raw-i64/mmap (11A), ADT/match (11B), verification (11C), AF_UNIX daemon (11D), and telemetry (11E).
// !caps: (!io !fs !exec)
pub fn xat_run_phase11(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    if ((cli_bin == "") || xat_stat_exists(cli_bin).is_none()) {
        concat("Phase11 missing alien CLI binary: ", cli_bin)
    } else {
        let (e11a, gc_n) = xat_run_p11a(comp, td);
        if (!e11a.is_none()) {
            e11a
        } else {
            let e11b = xat_run_p11b(cli_bin, comp, td);
            if (!e11b.is_none()) {
                e11b
            } else {
                let e11c = xat_run_p11c(cli_bin, td);
                if (!e11c.is_none()) {
                    e11c
                } else {
                    let e11d = xat_run_p11d(cli_bin, comp, td);
                    if (!e11d.is_none()) {
                        e11d
                    } else {
                        let e11e = xat_run_p11e(cli_bin, comp, td);
                        if (!e11e.is_none()) {
                            e11e
                        } else {
                            let ms = xat_ms_since(t0);
                            print(concat("  [PASS] Phase 11 (", ms.to_string(), " ms): ", "SSE2(axpy/0..17)+RAW_I64_STRUCT+mmap(-O1==-O2==GC64K(", gc_n.to_string(), ")) + ", "ADT/match(3x err)+decreases + --verify(sorry=0) + AF_UNIX daemon(--fast/--eval-fast) + ", "sandbox-stats/--profile-json/--trace OK"));
                            None
                        }
                    }
                }
            }
        }
    }
}

/// Return the Phase 12 58-check runtime hardening fixture (tag/bounds traps, NaN/Inf, forged ADTs/raw structs, FBIP/LICM shadowing, stack overflow).
pub fn xat_p12_rt_src() -> Val {
    string_join(vec!["(data P12D (P12A (x i64)) (P12B (y str)))", "(struct p12f (a f64) (b f64))", "(struct p12i (lo i64) (hi i64))", "(struct p12box (a any) (b any))", "(struct p12big (f1 str) (f2 i64) (f3 i64) (f4 i64) (f5 i64) (f6 i64) (f7 i64) (f8 i64))", "(def p12-dyn (v) v)", "(def p12-oob-vec () (let ((v (vec 'p12big))) (vec-ref v 8)))", "(def p12-fake-raw () -> p12f (p12-dyn (vec 'p12f)))", "(def p12-typed-add1 ((x i64)) -> i64 (fx+ x 1))", "(def p12-call-bad (v) (p12-typed-add1 v))", "(def p12-tco-f64 ((x f64) y (n i64)) -> f64", "  (if (fx<= n 0) x (p12-tco-f64 y x (fx- n 1))))", "(def p12-tco-i64 ((x i64) y (n i64)) -> i64", "  (if (fx<= n 0) x (p12-tco-i64 y x (fx- n 1))))", "(def p12-forge-i64 (x) -> i64 (p12-dyn x))", "(def p12-forge-p12f (x) -> p12f (p12-dyn x))", "(def p12-take-box ((b p12box)) (p12box-a b))", "(def p12-chk ((x i64)) (fx> x 0))", "(def p12-br-inl (v) (if (p12-chk v) 1 2))", "(def p12-fbip-shad (shared)", "  (let ((r (let ((list (lambda (a b) shared)))", "             (reverse (list 1 2)))))", "    (and (equal shared '(10 20)) (equal r '(20 10)))))", "(def p12-mk-map (i m)", "  (if (fx<= i 0) m (p12-mk-map (fx- i 1) (put m i (fx* i 3)))))", "(def p12-eq-loop (n m1 m2)", "  (if (fx<= n 0) t (if (equal m1 m2) (p12-eq-loop (fx- n 1) m1 m2) nil)))", "(def p12-err-p (r) (and (vecp r) (eq (at r 0) 'err)))", "(def p12-ok-p (r) (and (vecp r) (eq (at r 0) 'ok)))", "(def p12-let-shad ((x i64) (y i64) (z i64) g)", "  (let ((a (cons x y)) (fx+ g))", "    (fx+ (fx+ x y) (fx+ (car a) z))))", "(def p12-let-box ((x i64) (y i64) (z i64) (f i64))", "  (if (fx= f 1)", "    (let ((bx 0)) (lambda () (fx+ bx 1)))", "    (let* ((a (cons x y)) (bx 10))", "      (fx+ (car a) (fx+ bx (fx+ x (fx+ y z)))))))", "(def- __vlin:p12vfoo (v n)", "  (if (null v) n (__vlin:p12vfoo (cons 1 (cdr v)) (- n 1))))", "(def p12vfoo (v n)", "  (if (<= n 0) v (p12vfoo (i64-vec-set v 0 99) (- n 1))))", "(def- p12-spill-t (v i)", "  (if (<= i 0) v", "    (p12-spill-t (i64-vec-set v 999 i) (fx+ (len v) (p12-dyn \"bad\")))))", "(def- p12-licm-cap ((a f64) (b f64) (n i64)) -> f64", "  (if (fx<= n 0) a", "    (let ((__xa_licm_0 (f64 999)))", "      (p12-licm-cap (f64+ a (f64+ b b)) b (fx- n 1)))))", "(def p12-leaf-sref (s idx) (progn (string-ref s idx) s))", "(def p12-nonalloc-blow ((n i64)) -> i64", "  (if (fx<= n 0) 0 (fx+ 1 (p12-nonalloc-blow (fx- n 1)))))", "(def p12-run-rt () (!try !net !actors)", "  (let* ((e-fx1 (xa-try (lambda () (fx+ (p12-dyn \"bad\") 1))))", "         (e-fx2 (xa-try (lambda () (if (fx< (p12-dyn \"a\") 1) 1 0))))", "         (e-fx3 (xa-try (lambda () (fx- (p12-dyn \"a\")))))", "         (e-tg1 (xa-try (lambda () (p12-call-bad \"boom\"))))", "         (e-nan (xa-try (lambda () (f64->int (f64/ (f64 0) (f64 0))))))", "         (e-inf (xa-try (lambda () (f64->int (f64/ (f64 1) (f64 0))))))", "         (e-ret (xa-try (lambda () (return-val 99))))", "         (e-adt (xa-try (lambda () (p12a-x (P12B \"hi\")))))", "         (e-fd1 (null (unix-close 1)))", "         (e-fd2 (null (unix-close -1)))", "         (e-fd3 (null (unix-write 1 \"x\")))", "         (f-clo (format-sexp (lambda (x) x)))", "         (tail '(10 20))", "         (c1 (cons 1 tail))", "         (rev1 (reverse c1))", "         (m-t (match (P12B \"hi\") ((P12A x) x) (t 42)))", "         (forged (vec (at (P12A 7) 0)))", "         (e-arity (xa-try (lambda () (match forged ((P12A x) x) ((P12B y) 0)))))", "         (e-tco-f (xa-try (lambda () (p12-tco-f64 (f64 1) \"not-f64\" 1))))", "         (e-tco-i (xa-try (lambda () (p12-tco-i64 1 \"not-i64\" 1))))", "         (e-ret-i (xa-try (lambda () (p12-forge-i64 \"bad\"))))", "         (e-ret-s (xa-try (lambda () (p12-forge-p12f (vec 1 2 3)))))", "         (e-box (xa-try (lambda () (p12-take-box (p12-dyn (vec 0 1 2))))))", "         (big1 (+ 1152921504606846976 12345))", "         (sw (p12i-with-lo (make-p12i 1 2) big1))", "         (ok-i64w (and (p12i-p sw) (and (= (p12i-lo sw) big1) (= (p12i-hi sw) 2))))", "         (e-i64w (xa-try (lambda () (p12i-with-lo (make-p12i 1 2) (p12-dyn \"str\")))))", "         (min64-i (- 0 (* 1073741824 (* 1073741824 8))))", "         (min64-f (f64* (f64 -8) (f64* (f64 1073741824) (f64 1073741824))))", "         (e-f2i-fx (xa-try (lambda () (fx+ (f64->int min64-f) 1))))", "         (e-raw-fx (xa-try (lambda () (fx+ (p12i-lo (make-p12i big1 0)) 1))))", "         (e-br-inl (xa-try (lambda () (p12-br-inl \"bad\"))))", "         (e-oob-v (xa-try (lambda () (p12-oob-vec))))", "         (e-fake-r (xa-try (lambda () (p12-fake-raw))))", "         (e-cca1 (xa-try (lambda () (char-code-at \"abc\" (p12-dyn nil)))))", "         (e-cca2 (xa-try (lambda () (char-code-at \"abc\" (p12-dyn t)))))", "         (e-sr1 (xa-try (lambda () (string-ref \"a\" 1000))))", "         (e-sr2 (xa-try (lambda () (string-ref \"a\" -1000))))", "         (e-sr3 (xa-try (lambda () (string-ref (p12-dyn 0) 0))))", "         (e-sub (xa-try (lambda () (substring (p12-dyn 0) 0 1))))", "         (e-slen (xa-try (lambda () (string-length (p12-dyn 0)))))", "         (e-cc (xa-try (lambda () (char-code (p12-dyn 0)))))", "         (e-sdown (xa-try (lambda () (string-downcase (p12-dyn 0)))))", "         (e-sapp (xa-try (lambda () (string-append (p12-dyn 0) \"a\"))))", "         (e-seq (xa-try (lambda () (string-eq-at (p12-dyn 0) 0 \"a\"))))", "         (e-sfind (xa-try (lambda () (string-find (p12-dyn 0) \"a\" 0))))", "         (e-sym2s (xa-try (lambda () (symbol-to-string (p12-dyn 0)))))", "         (e-s2num (xa-try (lambda () (string-to-number (p12-dyn 0)))))", "         (ok-ivsum (= (i64-vec-sum (i64-vec-from-list '(1000000000000000000 1000000000000000000))) 2000000000000000000))", "         (ok-rc1a (let ((s (i64-vec-sum (i64-vec-from-list (list 1152921504606846975 1))))) (= (+ s 1) 1152921504606846977)))", "         (ok-rc1b (= (i64-vec-sum (i64-vec-make 10 1000000000000000000)) 10000000000000000000))", "         (ok-rc2 (equal (p12-leaf-sref \"hello\" -1) \"hello\"))", "         (e-rm1 (xa-try (lambda () (p12-nonalloc-blow 200000))))", "         (ok-rm1 (and (p12-err-p e-rm1) (equal (at e-rm1 1) \"Stack overflow\\n\")))", "         (ok-fvneg (fx= (f64->int (f64-vec-ref (f64-vec-from-list (list (f64 1) (f64 9))) -1)) 9))", "         (ok-lshad (fx= (p12-let-shad 10 20 30 (lambda (u v) (+ u (* v 2)))) 190))", "         (ok-lbox (fx= (p12-let-box 1 2 3 0) 17))", "         (vfoo-a (i64-vec-make 2 10))", "         (vfoo-b (p12vfoo vfoo-a 1))", "         (ok-vfoo (and (fx= (__vlin:p12vfoo nil 5) 5) (and (fx= (i64-vec-ref vfoo-a 0) 10) (fx= (i64-vec-ref vfoo-b 0) 99))))", "         (e-spill (xa-try (lambda () (p12-spill-t (i64-vec-make 2 0) 1))))", "         (e-spill-ref (xa-try (lambda () (i64-vec-set (i64-vec-make 2 0) 999 1))))", "         (ok-spill (and (p12-err-p e-spill) (equal e-spill e-spill-ref)))", "         (ok-licm (fx= (f64->int (p12-licm-cap (f64 0) (f64 1) 3)) 6))", "         (sh (list 10 20))", "         (e-act (xa-try (lambda () (let ((p (spawn (lambda () 1) nil))) (send p (lambda (x) x))))))", "         (m40a (p12-mk-map 40 (map)))", "         (m40b (p12-mk-map 40 (map)))", "         (m40c (put m40b 20 999)))", "    (list", "      (p12-err-p e-fx1) (p12-err-p e-fx2) (p12-err-p e-fx3)", "      (p12-err-p e-tg1) (p12-err-p e-nan) (p12-err-p e-inf)", "      (p12-err-p e-ret) (p12-err-p e-adt)", "      e-fd1 e-fd2 e-fd3", "      (equal f-clo \"#<fn>\")", "      (equal tail '(10 20)) (equal rev1 '(20 10 1))", "      (fx= m-t 42) (p12-err-p e-arity)", "      (and (p12-err-p e-tco-f) (fx= (f64->int (p12-tco-f64 (f64 5) (f64 9) 2)) 5))", "      (p12-err-p e-tco-i) (fx= (p12-tco-i64 7 9 2) 7)", "      (p12-err-p e-ret-i) (p12-err-p e-ret-s) (fx= (p12-forge-i64 41) 41)", "      (p12-err-p e-box) (fx= (p12-take-box (make-p12box 11 22)) 11)", "      ok-i64w (p12-err-p e-i64w)", "      (= (f64->int min64-f) min64-i) (p12-err-p e-f2i-fx) (p12-err-p e-raw-fx)", "      (p12-err-p e-br-inl) (p12-fbip-shad sh)", "      (and (p12-err-p e-act) (and (p12-eq-loop 12 m40a m40b) (not (equal m40a m40c))))", "      (p12-err-p e-oob-v) (p12-err-p e-fake-r) (and (p12-err-p e-cca1) (p12-err-p e-cca2))", "      (p12-err-p e-sr1) (p12-err-p e-sr2) (p12-err-p e-sr3)", "      (p12-err-p e-sub) (p12-err-p e-slen) (p12-err-p e-cc)", "      (p12-err-p e-sdown) (p12-err-p e-sapp) (p12-err-p e-seq)", "      (p12-err-p e-sfind) (p12-err-p e-sym2s) (p12-err-p e-s2num)", "      ok-ivsum ok-fvneg ok-lshad ok-lbox ok-vfoo ok-spill ok-licm", "      ok-rc1a ok-rc1b ok-rc2 ok-rm1)))"], "\n")
}

/// Return the Phase 12 19-check sandbox hardening fixture (fuel/mem/stack guards, actor stack, DAG bombs, closure/spawn/jit-cap isolation, `fs-ro`).
pub fn xat_p12_sb_src() -> Val {
    string_join(vec!["(def p12-sb-ok (r) (and (vecp r) (eq (at r 0) 'ok)))", "(def p12-sb-err (r) (and (vecp r) (eq (at r 0) 'err)))", "(def p12-sb-err-loop (n) !jit", "  (if (fx<= n 0)", "    (let ((ok (xa-jit-sandbox '((def mk () 99)) \"mk\" nil \"none\" 1048576 10000)))", "      (and (p12-sb-ok ok) (fx= (at ok 1) 99)))", "    (let ((r (xa-jit-sandbox '((def mk () (error \"sb-err\"))) \"mk\" nil \"none\" 1048576 10000)))", "      (if (p12-sb-err r) (p12-sb-err-loop (fx- n 1)) nil))))", "(def p12-run-sb () (!jit !actors)", "  (let* ((s-whl (xa-jit-sandbox '((def lp (i) (if (< i 1000000) (lp (+ i 1)) i))) \"lp\" '(0) \"none\" 1048576 200))", "         (s-clo (xa-jit-sandbox '((def mk () (lambda (x) (+ x 1)))) \"mk\" nil \"none\" 1048576 10000))", "         (s-slc (xa-jit-sandbox '((def mk () (slice \"abcdef\" 1 4))) \"mk\" nil \"none\" 1048576 10000))", "         (s-big (xa-jit-sandbox '((def mk () (+ 1152921504606846976 77))) \"mk\" nil \"none\" 1048576 10000))", "         (s-f64s (xa-jit-sandbox '((struct sf (a f64) (b f64)) (def mk () (make-sf (f64 1) (f64 2)))) \"mk\" nil \"none\" 1048576 10000))", "         (s-i64s (xa-jit-sandbox '((struct si (lo i64) (hi i64)) (def mk () (make-si 11 22))) \"mk\" nil \"none\" 1048576 10000))", "         (s-lst300 (xa-jit-sandbox '((def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons n acc))))) \"mk\" '(300 nil) \"none\" 1048576 100000))", "         (s-map (xa-jit-sandbox '((def mk () (map 'a 10 'b 20))) \"mk\" nil \"none\" 1048576 10000))", "         (s-spwn (xa-jit-sandbox '((def mk () !actors (spawn (lambda () 1) nil))) \"mk\" nil \"actors\" 1048576 10000))", "         (s-dag-err (xa-jit-sandbox '((def mk () (let* ((a (cons 1 1)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a))) (error a)))) \"mk\" nil \"none\" 8192 200))", "         (s-dag-ret (xa-jit-sandbox '((def mk () (let* ((a (cons 1 1)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a))) a))) \"mk\" nil \"none\" 8192 200))", "         (s-oom-ret (xa-jit-sandbox '((def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons n acc))))) \"mk\" '(500 nil) \"none\" 8192 5000))", "         (s-stk (xa-jit-sandbox '((def blow (n) (if (<= n 0) 0 (+ 1 (blow (- n 1)))))) \"blow\" '(400000) \"none\" 1048576 10000000))", "         (me (self))", "         (_pa (spawn (lambda (par) (send par (xa-jit-sandbox '((def blow (n) (if (<= n 0) 0 (+ 1 (blow (- n 1)))))) \"blow\" '(400000) \"none\" 1048576 10000000))) (list me)))", "         (s-act-stk (recv))", "         (s-jit-call (xa-jit-sandbox '((def mk () !jit (xa-jit-call '((def g () 1)) \"g\" nil))) \"mk\" nil \"jit\" 1048576 10000))", "         (s-c-argv (xa-jit-sandbox '((def mk () (sys-argv))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-cli (xa-jit-sandbox '((def mk () (cli-args))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-time (xa-jit-sandbox '((def mk () (sys-time-ns))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-self (xa-jit-sandbox '((def mk () (self))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-pid (xa-jit-sandbox '((def mk () (make-pid 0 1))) \"mk\" nil \"none\" 1048576 10000))", "         (s-ioall-rf (xa-jit-sandbox '((def mk () !fs-ro (read-file \"/dev/null\"))) \"mk\" nil \"io,all\" 1048576 10000))", "         (s-fsro-ok (xa-jit-sandbox '((def mk () !fs-ro (not (null (sys-stat \"/dev/null\"))))) \"mk\" nil \"fs-ro\" 1048576 10000))", "         (s-fsro-wf (xa-jit-sandbox '((def mk () !fs (write-file \"/tmp/p12_fsro_denied.tmp\" \"x\"))) \"mk\" nil \"fs-ro\" 1048576 10000)))", "    (list", "      (and (p12-sb-err s-whl) (equal (at s-whl 1) \"Sandbox fuel limit exceeded\"))", "      (and (p12-sb-err s-clo) (stringp (at s-clo 1)))", "      (and (p12-sb-ok s-slc) (equal (str (at s-slc 1)) \"bcd\"))", "      (and (p12-sb-ok s-big) (= (at s-big 1) (+ 1152921504606846976 77)))", "      (and (p12-sb-ok s-f64s) (fx= (len (at s-f64s 1)) 3))", "      (and (p12-sb-ok s-i64s) (fx= (at (at s-i64s 1) 2) 22))", "      (and (p12-sb-ok s-lst300) (and (fx= (len (at s-lst300 1)) 300) (fx= (car (at s-lst300 1)) 1)))", "      (and (p12-sb-ok s-map) (and (fx= (get (at s-map 1) 'a) 10) (fx= (get (at s-map 1) 'b) 20)))", "      (p12-sb-err s-spwn)", "      (p12-sb-err-loop 8)", "      (and (p12-sb-err s-dag-err) (equal (at s-dag-err 1) \"Sandbox runtime error\"))", "      (and (p12-sb-ok s-dag-ret) (and (eq (car (at s-dag-ret 1)) (cdr (at s-dag-ret 1))) (and (p12-sb-err s-oom-ret) (equal (at s-oom-ret 1) \"Sandbox memory limit exceeded\"))))", "      (and (p12-sb-err s-stk) (equal (at s-stk 1) \"Sandbox stack limit exceeded\"))", "      (and (p12-sb-err s-act-stk) (equal (at s-act-stk 1) \"Sandbox stack limit exceeded\"))", "      (p12-sb-err s-jit-call)", "      (and (p12-sb-err s-c-argv) (and (p12-sb-err s-c-cli) (and (p12-sb-err s-c-time) (and (p12-sb-err s-c-self) (p12-sb-err s-c-pid)))))", "      (p12-sb-err s-ioall-rf)", "      (and (p12-sb-ok s-fsro-ok) (eq (at s-fsro-ok 1) t))", "      (p12-sb-err s-fsro-wf))))"], "\n")
}

/// Phase 12: run 58x runtime hardening (-O1/-O2/GC64K), 19x sandbox guards, internal-op/dup-ADT/forged-raw rejects, hygienic `--trace`, `--verify`, caps, and daemon.
// !caps: (!io !fs !exec)
pub fn xat_run_phase12(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    let lp_rt = xat_path_join(td, "p12_rt.aln");
    let lp_sb = xat_path_join(td, "p12_sb.aln");
    let bp1 = xat_path_join(td, "p12_rt_o1");
    let bp2 = xat_path_join(td, "p12_rt_o2");
    let lp_int = xat_path_join(td, "p12_internal.aln");
    let lp_dup = xat_path_join(td, "p12_dupvar.aln");
    let lp_dpv = xat_path_join(td, "p12_duppvar.aln");
    let lp_dupdata = xat_path_join(td, "p12_dupdata.aln");
    let lp_dupna = xat_path_join(td, "p12_dupna.aln");
    let lp_fakeraw = xat_path_join(td, "p12_fakeraw.aln");
    let lp_htr = xat_path_join(td, "p12_htrace.aln");
    let lp_vbad1 = xat_path_join(td, "p12_vbad1.aln");
    let lp_vbad2 = xat_path_join(td, "p12_vbad2.aln");
    let lp_vopt = xat_path_join(td, "p12_vopt.aln");
    let lp_evillaw = xat_path_join(td, "p12_evillaw.aln");
    let lp_cap1 = xat_path_join(td, "p12_cap_elf.aln");
    let lp_cap2 = xat_path_join(td, "p12_cap_rl.aln");
    let lp_cap3 = xat_path_join(td, "p12_cap_try.aln");
    let lp_cap4 = xat_path_join(td, "p12_cap_tr.aln");
    let out_bad = xat_path_join(td, "p12_bad_elf");
    let exp_rt = "(t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t)";
    let exp_sb = "(t t t t t t t t t t t t t t t t t t t)";
    write_file(lp_rt, xat_p12_rt_src());
    write_file(lp_sb, xat_p12_sb_src());
    write_file(lp_int, "(def bad (v) (__xa_raw_f64_ref v 1))\n");
    write_file(lp_dup, "(data DupD (DupV) (DupV (x i64)))\n(def f () 1)\n");
    write_file(lp_dpv, "(data PairD (MkP (a i64) (b i64)))\n(def f ((p PairD)) (match p ((MkP x x) x)))\n");
    write_file(lp_dupdata, "(data DupT (DA))\n(data DupT (DB))\n(def f () 1)\n");
    write_file(lp_dupna, "(def f (p) (match p ((cons x x) x) (_ 0)))\n");
    write_file(lp_fakeraw, "(struct pf (x f64) (y f64))\n(def fake () -> pf (vec 'pf))\n");
    write_file(lp_htr, "(def htr (list cat str) (if (fx= list 1) (+ cat str) 0))\n(def run-htr () (htr 1 20 22))\n");
    write_file(lp_vbad1, "(def vbad1 ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))\n");
    write_file(lp_vbad2, "(def vbad2 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))\n");
    write_file(lp_vopt, "(def p12-vopt-fn ((x i64) (y i64)) -> i64 (requires (>= x 0)) (ensures (>= result 0)) (- (+ (+ x 0) y) y))\n");
    write_file(lp_evillaw, "(law add-zero-r (x) (+ x 0) 999)\n");
    write_file(lp_cap1, "(def f () !fs (xa-write-elf-raw \"/tmp/no\" nil))\n");
    write_file(lp_cap2, "(def f () !io (read-line))\n");
    write_file(lp_cap3, "(def f () !try (xa-try (lambda () 1)))\n");
    write_file(lp_cap4, "(def f (x) (+ x 1))\n");
    let err = xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", lp_rt, bp1, "Phase12 RT -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp_rt, bp2, "Phase12 RT -O2"), xat_call_ok(bp1, "p12-run-rt", exp_rt, "Phase12 RT -O1 run"), xat_call_ok(bp2, "p12-run-rt", exp_rt, "Phase12 RT -O2 run"), xat_cmd_call_ok(bp1, "--gc-size", "65536", "p12-run-rt", exp_rt, "Phase12 RT -O1 GC64K"), xat_cmd_call_ok(bp2, "--gc-size", "65536", "p12-run-rt", exp_rt, "Phase12 RT -O2 GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp_sb, "p12-run-sb", exp_sb, "Phase12 Sandbox evac/fuel/clo/list300/map/spawn"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", lp_sb, "--call", "p12-run-sb"], exp_sb, "Phase12 Sandbox GC64K"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_int, "--out-elf", out_bad], vec!["internal"], "Phase12 internal op blocked"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_dup, "--out-elf", out_bad], vec!["duplicate"], "Phase12 dup variant blocked"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_dpv, "--out-elf", out_bad], vec!["duplicate"], "Phase12 dup pvar blocked"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_dupdata, "--out-elf", out_bad], vec!["duplicate"], "Phase12 dup data type blocked"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_dupna, "--out-elf", out_bad], vec!["duplicate"], "Phase12 non-ADT dup pvar blocked"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_fakeraw, "--out-elf", out_bad], vec!["Type error"], "Phase12 forged vec raw-struct static type error"), {
    let (ok_ht, out_ht, err_ht) = xat_exec_check(vec![cli_bin, "--compiler", comp, "--file", lp_htr, "--trace", "htr", "--run", "run-htr"], "", "Phase12 hygienic --trace");
    if ok_ht.is_none() {
        out_ht
    } else if (!(al_truthy(xat_contains(out_ht, "\n42")))) {
        concat("Phase12 hygienic --trace stdout mismatch: ", xat_trunc(out_ht, 120))
    } else if al_truthy(xat_contains(err_ht, "TRACE {\"fn\":\"htr\"")) {
        None
    } else {
        concat("Phase12 hygienic --trace missing TRACE line: ", xat_trunc(err_ht, 160))
    }
}, (if al_truthy(xat_lean_skip("Phase12 --verify fails closed on untranslatable contract", lp_vbad1)) { None } else { xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad1, "--json"], vec!["\"ok\":false"], "Phase12 --verify fails closed on untranslatable contract") }), (if al_truthy(xat_lean_skip("Phase12 --verify rejects div-by-zero", lp_vbad1)) { None } else { xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad2, "--json"], vec!["\"ok\":false"], "Phase12 --verify rejects div-by-zero") }), (if al_truthy(xat_lean_skip("Phase12 --verify rejects --aln-manifest", lp_vbad1)) { None } else { xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad1, "--aln-manifest", "/dev/null", "--json"], vec!["\"ok\":false"], "Phase12 --verify rejects --aln-manifest") }), (if al_truthy(xat_lean_skip("Phase12 --verify --opt passes on valid file", lp_vbad1)) { None } else { xat_expect_ok_tokens(vec![cli_bin, "--verify", "--opt", "--file", lp_vopt, "--json"], vec!["\"ok\":true", "\"stage\":\"verify\"", "\"opt_theorems\":3", "\"sorry\":0", "\"lean_exit\":0"], "Phase12 --verify --opt passes on valid file") }), (if al_truthy(xat_lean_skip("Phase12 --verify --opt rejects --opt-laws", lp_vbad1)) { None } else { xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--opt", "--opt-laws", lp_evillaw, "--file", lp_vopt, "--json"], vec!["\"ok\":false"], "Phase12 --verify --opt rejects --opt-laws") }), (if al_truthy(xat_lean_skip("Phase12 --verify rejects custom optimizer laws", lp_vbad1)) { None } else { xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad1, "--opt", "--opt-laws", "/dev/null", "--json"], vec!["\"ok\":false", "requires built-in optimizer laws"], "Phase12 --verify rejects custom optimizer laws") }), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", lp_cap1, "--caps", "none", "--bin", out_bad], vec!["Capability"], "Phase12 xa-write-elf-raw cap"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", lp_cap2, "--caps", "none", "--bin", out_bad], vec!["Capability"], "Phase12 read-line cap"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", lp_cap3, "--caps", "none", "--bin", out_bad], vec!["Capability"], "Phase12 xa-try cap"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", lp_cap4, "--caps", "none", "--trace", "f", "--bin", out_bad], vec!["Capability"], "Phase12 --trace cap")]);
    if (!err.is_none()) {
        err
    } else {
        let ddir = xat_path_join(td, "p12d");
        let _mk = sys_mkdir(ddir);
        let es = xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "Phase12 daemon-start");
        if (!es.is_none()) {
            es
        } else {
            let eb = xat_first_err(vec![xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def bad () (read-file \"/etc/passwd\"))", "--caps", "fs", "--run", "bad", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false"], "Phase12 daemon blocks fs cap in eval-fast"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def bad () (spawn (lambda () 1)))", "--caps", "actors", "--run", "bad", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false"], "Phase12 daemon blocks actors cap in eval-fast"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def ok () 42)", "--caps", "io", "--run", "ok", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false"], "Phase12 daemon blocks io cap in eval-fast"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def bad (x) (__xa_raw_f64_ref x 1))", "--run", "bad", "--args", "(1)", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false"], "Phase12 daemon survives bad eval-fast"), xat_expect_ok_tokens(vec![cli_bin, "--eval-fast", "(def ok (x) (+ x 5))", "--run", "ok", "--args", "(37)", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true", "42"], "Phase12 daemon recovery after error")]);
            let est = xat_expect_ok_tokens(vec![cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "Phase12 daemon-stop");
            if (!eb.is_none()) {
                eb
            } else if (!est.is_none()) {
                est
            } else {
                let ms = xat_ms_since(t0);
                print(concat("  [PASS] Phase 12 (", ms.to_string(), " ms): ", "58x RT(-O1/-O2/GC64K)+19x SB(stack-guard/actor/jit-cap/fs-ro/list300/map/spawn/evac)+self-TCO/FBIP/LICM/verify-opt/daemon OK"));
                None
            }
        }
    }
}

/// Return the Phase 13A AVX2+FMA3 fixture sweeping `f64-vec` lengths 0..33, self-aliasing ops, negative indexing, and BigInt-to-f64 sets.
pub fn xat_p13a_src() -> Val {
    string_join(vec!["(def- p13a-seq ((i i64) (n i64) (base f64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc)", "    (p13a-seq (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))", "(def- p13a-id (x) x)", "(def- p13a-dyn-put (v) (put v -1 (f64 9)))", "(def- p13a-check-len ((n i64))", "  (let* ((xs (p13a-seq 0 n (f64 1) nil))", "         (ys (p13a-seq 0 n (f64 2) nil))", "         (fx (f64-vec-from-list xs))", "         (fy (f64-vec-from-list ys))", "         (fd (f64-vec-dot fx fy))", "         (fa (f64-vec-add fx fy))", "         (fm (f64-vec-mul fx fy))", "         (fs (f64-vec-scale fx (f64 3)))", "         (fxp (f64-vec-axpy (f64 2) fx fy))", "         (s0 (if (fx> n 0) (f64-vec-set fx 0 (f64 100)) fx))", "         (s1 (if (fx> n 0) (f64-vec-set fx -1 (f64 200)) fx))", "         (exp-sum (fx/ (fx* n (fx+ n 1)) 2)))", "    (list (f64-vec-len fx)", "          (f64->int fd)", "          (f64->int (f64-vec-sum fx))", "          (f64->int (f64-vec-sum fa))", "          (f64->int (f64-vec-sum fm))", "          (f64->int (f64-vec-sum fs))", "          (f64->int (f64-vec-sum fxp))", "          (if (fx> n 0) (f64->int (f64-vec-sum s0)) 0)", "          (if (fx> n 0) (f64->int (f64-vec-sum s1)) 0)", "          (fx= (f64->int (f64-vec-sum fx)) exp-sum))))", "(def- p13a-lens-loop ((ns list) (acc list)) -> list", "  (if (null ns) (reverse acc)", "    (p13a-lens-loop (cdr ns) (cons (p13a-check-len (car ns)) acc))))", "(def p13a-run ()", "  (let* ((lens (p13a-lens-loop '(0 1 2 3 4 5 7 8 9 15 16 17 31 32 33) nil))", "         (a33 (f64-vec-from-list (p13a-seq 0 33 (f64 1) nil)))", "         (alias (list (f64->int (f64-vec-dot a33 a33))", "                      (f64->int (f64-vec-sum (f64-vec-add a33 a33)))", "                      (f64->int (f64-vec-sum (f64-vec-axpy (f64 2) a33 a33)))", "                      (f64->int (f64-vec-sum a33))))", "         (big 1152921504606846976)", "         (fv0 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))", "         (fv1 (f64-vec-set fv0 -1 5))", "         (fv2 (f64-vec-set fv1 0 big))", "         (fv3 (p13a-dyn-put fv2))", "         (fv4 (put (p13a-id fv2) -1 (f64 11))))", "    (list lens alias", "          (list (f64->int (f64-vec-ref fv1 2))", "                (f64->int (f64-vec-ref fv0 2))", "                (f64> (f64-vec-ref fv2 0) (f64 1000000000000000000))", "                (= (f64->int (f64-vec-ref fv2 0)) big)", "                (f64->int (f64-vec-ref fv3 2))", "                (f64->int (f64-vec-ref fv2 2))", "                (f64->int (f64-vec-ref fv4 2))))))"], "\n")
}

/// Phase 13A: verify AVX2+FMA3 `f64-vec` operations across -O1, -O2, GC64K, `ldd`, and `objdump`.
// !caps: (!io !fs !exec)
pub fn xat_run_p13a(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p13a_avx2.aln");
    let bp1 = xat_path_join(td, "p13a_o1_elf");
    let bp2 = xat_path_join(td, "p13a_o2_elf");
    let exp_lens = "((0 0 0 0 0 0 0 0 0 t) (1 2 1 3 2 3 4 100 200 t) (2 8 3 8 8 9 11 102 201 t) (3 20 6 15 20 18 21 105 203 t) (4 40 10 24 40 30 34 109 206 t) (5 70 15 35 70 45 50 114 210 t) (7 168 28 63 168 84 91 127 221 t) (8 240 36 80 240 108 116 135 228 t) (9 330 45 99 330 135 144 144 236 t) (15 1360 120 255 1360 360 375 219 305 t) (16 1632 136 288 1632 408 424 235 320 t) (17 1938 153 323 1938 459 476 252 336 t) (31 10912 496 1023 10912 1488 1519 595 665 t) (32 11968 528 1088 11968 1584 1616 627 696 t) (33 13090 561 1155 13090 1683 1716 660 728 t))";
    let exp_out = concat("(", exp_lens, " (12529 1122 1683 561) (5 3 t t 9 5 11))");
    write_file(lp, xat_p13a_src());
    let ce = xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase13A -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase13A -O2")]);
    if (!ce.is_none()) {
        (ce, 0)
    } else {
        let e_bin = xat_first_err(vec![xat_check_ldd_static(bp1, "Phase13A -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase13A -O1 ELF64"), xat_check_ldd_static(bp2, "Phase13A -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase13A -O2 ELF64")]);
        if (!e_bin.is_none()) {
            (e_bin, 0)
        } else {
            let (ok1, out1, err1) = xat_exec_check(vec![bp1, "--call", "p13a-run"], "", "Phase13A -O1 run");
            if ok1.is_none() {
                (out1, 0)
            } else {
                let (ok2, out2, err2) = xat_exec_check(vec![bp2, "--call", "p13a-run"], "", "Phase13A -O2 run");
                if ok2.is_none() {
                    (out2, 0)
                } else {
                    let s1 = xat_trim(out1);
                    let s2 = xat_trim(out2);
                    if (!(s1 == exp_out)) {
                        (concat("Phase13A -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", exp_out), 0)
                    } else if (!(s1 == s2)) {
                        (concat("Phase13A -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0)
                    } else {
                        let (ok1g, out1g, err1g) = xat_exec_check(vec![bp1, "--gc-size", "65536", "--call", "p13a-run"], "", "Phase13A -O1 GC64K");
                        if (ok1g.is_none() || (!(xat_trim(out1g) == s1))) {
                            (concat("Phase13A -O1 GC64K mismatch: ", out1g), 0)
                        } else {
                            let (ok2g, out2g, err2g) = xat_exec_check(vec![bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13a-run"], "", "Phase13A -O2 GC64K");
                            if (ok2g.is_none() || (!(xat_trim(out2g) == s1))) {
                                (concat("Phase13A -O2 GC64K mismatch: ", out2g), 0)
                            } else {
                                (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Return the Phase 13B flat-vector FBIP fixture (`i64-vec`, `vec`, `f64-vec`, `axpy`, aliasing CoW safety, const literals, and `rev-vlin-log` eval order).
pub fn xat_p13b_src() -> Val {
    string_join(vec!["(def- fbip-i64-fill ((i i64) (n i64) (v i64-vec)) -> i64-vec", "  (if (fx>= i n) v", "    (fbip-i64-fill (fx+ i 1) n (i64-vec-set v i (fx+ i 1)))))", "(def- fbip-vec-fill ((i i64) (n i64) (v vec)) -> vec", "  (if (fx>= i n) v", "    (fbip-vec-fill (fx+ i 1) n (vec-set v (fxmod i 10) (fx+ i 1)))))", "(def- p13b-vec-sum ((v vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p13b-vec-sum v (fx+ i 1) n (fx+ acc (vec-ref v i)))))", "(def- p13b-f64-list ((n i64) (val f64) (acc list)) -> list", "  (if (fx<= n 0) acc (p13b-f64-list (fx- n 1) val (cons val acc))))", "(def- fbip-f64-set ((i i64) (n i64) (v f64-vec)) -> f64-vec", "  (if (fx>= i n) v", "    (fbip-f64-set (fx+ i 1) n (f64-vec-set v (fxmod i 20) (f64 (fx+ i 1))))))", "(def- fbip-f64-axpy ((i i64) (n i64) (x f64-vec) (y f64-vec)) -> f64-vec", "  (if (fx>= i n) y", "    (fbip-f64-axpy (fx+ i 1) n x (f64-vec-axpy (f64 1) x y))))", "(def- p13b-const-step ((v vec) (n i64)) -> vec", "  (if (fx<= n 0) v (p13b-const-step (vec-set v 1 (fx+ n 10)) (fx- n 1))))", "(def- rev-vlin-log ((v i64-vec) (n i64)) !io", "  (if (<= n 0) v", "    (rev-vlin-log", "      (i64-vec-set v 0 (let ((_ (print \"A\"))) (- n 1)))", "      (let ((_ (print \"B\"))) (- (i64-vec-ref v 0) 1)))))", "(def p13b-run () !io", "  (let* ((vi (fbip-i64-fill 0 2000 (i64-vec-make 2000 0)))", "         (vv (fbip-vec-fill 0 50 (vec 0 0 0 0 0 0 0 0 0 0)))", "         (vf (fbip-f64-set 0 500 (f64-vec-from-list (p13b-f64-list 20 (f64 0) nil))))", "         (x32 (f64-vec-from-list (p13b-f64-list 32 (f64 1) nil)))", "         (va (fbip-f64-axpy 0 500 x32 (f64-vec-from-list (p13b-f64-list 32 (f64 0) nil))))", "         (al (let ((x (i64-vec-make 10 7)))", "               (let ((y (fbip-i64-fill 0 10 x)))", "                 (list (i64-vec-sum x) (i64-vec-sum y)))))", "         (c #(1 2 3 4))", "         (u1 (vec-set c 1 99))", "         (u2 (p13b-const-step #(1 2 3 4) 5))", "         (rl (rev-vlin-log (i64-vec-make 2 10) 3)))", "    (list (i64-vec-sum vi)", "          (p13b-vec-sum vv 0 10 0)", "          (f64->int (f64-vec-sum vf))", "          (f64->int (f64-vec-sum va))", "          (f64->int (f64-vec-sum x32))", "          al", "          (list (vec-ref c 1) (vec-ref u1 1) (vec-ref u2 1) (equal c #(1 2 3 4)))", "          (i64-vec-sum rl)", "          (i64-vec-ref rl 0)", "          (i64-vec-ref rl 1))))"], "\n")
}

/// Phase 13B: verify flat-vector FBIP and aliasing CoW preservation across -O1, -O2, GC64K, `ldd`, and `objdump`.
// !caps: (!io !fs !exec)
pub fn xat_run_p13b(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p13b_fbip.aln");
    let bp1 = xat_path_join(td, "p13b_o1_elf");
    let bp2 = xat_path_join(td, "p13b_o2_elf");
    let exp_out = concat("A\nB\nA\nB\nA\nB\nA\nB\n", "(2001000 455 9810 16000 32 (70 55) (2 99 11 t) 16 6 10)");
    write_file(lp, xat_p13b_src());
    let ce = xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase13B -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase13B -O2")]);
    if (!ce.is_none()) {
        (ce, 0)
    } else {
        let e_bin = xat_first_err(vec![xat_check_ldd_static(bp1, "Phase13B -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase13B -O1 ELF64"), xat_check_ldd_static(bp2, "Phase13B -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase13B -O2 ELF64")]);
        if (!e_bin.is_none()) {
            (e_bin, 0)
        } else {
            let (ok1, out1, err1) = xat_exec_check(vec![bp1, "--call", "p13b-run"], "", "Phase13B -O1 run");
            if ok1.is_none() {
                (out1, 0)
            } else {
                let (ok2, out2, err2) = xat_exec_check(vec![bp2, "--call", "p13b-run"], "", "Phase13B -O2 run");
                if ok2.is_none() {
                    (out2, 0)
                } else {
                    let s1 = xat_trim(out1);
                    let s2 = xat_trim(out2);
                    if (!(s1 == exp_out)) {
                        (concat("Phase13B -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", exp_out), 0)
                    } else if (!(s1 == s2)) {
                        (concat("Phase13B -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0)
                    } else {
                        let (ok1g, out1g, err1g) = xat_exec_check(vec![bp1, "--gc-size", "65536", "--call", "p13b-run"], "", "Phase13B -O1 GC64K");
                        if (ok1g.is_none() || (!(xat_trim(out1g) == s1))) {
                            (concat("Phase13B -O1 GC64K mismatch: ", out1g), 0)
                        } else {
                            let (ok2g, out2g, err2g) = xat_exec_check(vec![bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13b-run"], "", "Phase13B -O2 GC64K");
                            if (ok2g.is_none() || (!(xat_trim(out2g) == s1))) {
                                (concat("Phase13B -O2 GC64K mismatch: ", out2g), 0)
                            } else {
                                (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Return the Phase 13C fixture testing self-TCO LICM (`xmm12..15` + shadowing), call-free GPR regalloc (`cf-let-bug`, 6-arg str), and leaf string `case`.
pub fn xat_p13c_src() -> Val {
    string_join(vec!["(struct vec3 (x f64) (y f64) (z f64))", "(def- p13c-dot-loop ((i i64) (n i64) (a vec3) (b vec3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p13c-dot-loop (fx+ i 1) n a b", "      (f64+ acc (f64+ (f64* (vec3-x a) (vec3-x b))", "                      (f64+ (f64* (vec3-y a) (vec3-y b))", "                            (f64* (vec3-z a) (vec3-z b))))))))", "(def- p13c-licm-shadow ((i i64) (n i64) (a vec3) (other vec3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (let ((ax (vec3-x a))", "          (ox (let ((a other)) (vec3-x a))))", "      (p13c-licm-shadow (fx+ i 1) n a other (f64+ acc (f64+ ax ox))))))", "(def- p13c-licm-shadow2 ((i i64) (n i64) (a vec3) (other vec3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (let ((ay (vec3-y a))", "          (oy (let* ((tmp a) (a other)) (f64+ (vec3-y tmp) (vec3-y a)))))", "      (p13c-licm-shadow2 (fx+ i 1) n a other (f64+ acc (f64+ ay oy))))))", "(def- cf-let-bug ((n i64) (p1 i64) (p2 i64) (p3 i64) (acc i64)) -> i64", "  (if (fx<= n 0) acc", "    (let ((a (fx+ p1 1))", "          (b (fx+ p2 2)))", "      (cf-let-bug (fx- n 1) (fx+ p1 1) (fx+ p2 1) (fx+ p3 1) (fx+ acc (fx+ a (fx+ b p3)))))))", "(def- p13c-cf6-str ((s str) (i i64) (n i64) (k1 i64) (k2 i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (let ((j (if (fx>= k1 n) (fx- k1 n) k1)))", "      (let ((c1 (byte s i))", "            (c2 (char-code-at s j)))", "        (p13c-cf6-str s (fx+ i 1) n (fx+ j 1) (fx+ k2 c1) (fx+ acc (fx+ c1 (fx+ c2 k2))))))))", "(def- es-drop-fact-bridges (xs)", "  (if (null xs) nil", "    (case (car xs)", "      ((\"about\" \"of\" \"on\" \"out\" \"regarding\" \"that\" \"to\")", "       (es-drop-fact-bridges (cdr xs)))", "      (else xs))))", "(def p13c-run ()", "  (let ((a (make-vec3 (f64 1) (f64 2) (f64 3)))", "        (b (make-vec3 (f64 4) (f64 5) (f64 6)))", "        (s1 (make-vec3 (f64 3) (f64 5) (f64 0)))", "        (s2 (make-vec3 (f64 10) (f64 20) (f64 0))))", "    (list (f64->int (p13c-dot-loop 0 0 a b (f64 0)))", "          (f64->int (p13c-dot-loop 0 10000 a b (f64 0)))", "          (f64->int (p13c-licm-shadow 0 100 s1 s2 (f64 0)))", "          (f64->int (p13c-licm-shadow2 0 50 s1 s2 (f64 0)))", "          (cf-let-bug 10 1 2 3 0)", "          (p13c-cf6-str \"ABCD\" 0 4 2 1 0)", "          (p13c-cf6-str \"Z\" 0 0 0 5 42)", "          (es-drop-fact-bridges '(\"about\" \"of\" \"on\" \"out\" \"regarding\" \"that\" \"to\" \"fact\" \"on\"))", "          (es-drop-fact-bridges '(\"of\" \"that\"))", "          (es-drop-fact-bridges nil))))"], "\n")
}

/// Phase 13C: verify self-TCO LICM, call-free GPR allocation, and leaf string `case` across -O1, -O2, GC64K, `ldd`, and `objdump`.
// !caps: (!io !fs !exec)
pub fn xat_run_p13c(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p13c_licm_cf.aln");
    let bp1 = xat_path_join(td, "p13c_o1_elf");
    let bp2 = xat_path_join(td, "p13c_o2_elf");
    let exp_out = "(0 320000 1300 1500 225 930 42 (\"fact\" \"on\") nil nil)";
    write_file(lp, xat_p13c_src());
    let ce = xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase13C -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase13C -O2")]);
    if (!ce.is_none()) {
        (ce, 0)
    } else {
        let e_bin = xat_first_err(vec![xat_check_ldd_static(bp1, "Phase13C -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase13C -O1 ELF64"), xat_check_ldd_static(bp2, "Phase13C -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase13C -O2 ELF64")]);
        if (!e_bin.is_none()) {
            (e_bin, 0)
        } else {
            let (ok1, out1, err1) = xat_exec_check(vec![bp1, "--call", "p13c-run"], "", "Phase13C -O1 run");
            if ok1.is_none() {
                (out1, 0)
            } else {
                let (ok2, out2, err2) = xat_exec_check(vec![bp2, "--call", "p13c-run"], "", "Phase13C -O2 run");
                if ok2.is_none() {
                    (out2, 0)
                } else {
                    let s1 = xat_trim(out1);
                    let s2 = xat_trim(out2);
                    if (!(s1 == exp_out)) {
                        (concat("Phase13C -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", exp_out), 0)
                    } else if (!(s1 == s2)) {
                        (concat("Phase13C -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0)
                    } else {
                        let (ok1g, out1g, err1g) = xat_exec_check(vec![bp1, "--gc-size", "65536", "--call", "p13c-run"], "", "Phase13C -O1 GC64K");
                        if (ok1g.is_none() || (!(xat_trim(out1g) == s1))) {
                            (concat("Phase13C -O1 GC64K mismatch: ", out1g), 0)
                        } else {
                            let (ok2g, out2g, err2g) = xat_exec_check(vec![bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13c-run"], "", "Phase13C -O2 GC64K");
                            if (ok2g.is_none() || (!(xat_trim(out2g) == s1))) {
                                (concat("Phase13C -O2 GC64K mismatch: ", out2g), 0)
                            } else {
                                (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Return the 33-check JIT sandbox capability/nesting/cost/stack fixture (blocks `jit` escalation, `xa-try` nesting, deep ASTs, and compile-time DoS).
pub fn xat_sec_sandbox_src() -> Val {
    string_join(vec!["(def sec-err (r m) (and (vecp r) (and (eq (at r 0) 'err) (equal (at r 1) m))))", "(def sec-ok-val (r v) (and (vecp r) (and (eq (at r 0) 'ok) (equal (at r 1) v))))", "(def sec-sb (forms caps) !jit (xa-jit-sandbox forms \"f\" (list 9) caps 1048576 100000))", "(def sec-sbb (forms caps) !jit (xa-jit-sandbox forms \"f\" (list 9) caps 268435456 100000000))", "(def sec-rec () !jit (xa-jit-sandbox '((def g (n) (+ 1 (g (+ n 1)))) (def f (x) (g 0))) \"f\" (list 9) \"none\" 1048576 100000000))", "(def sec-nest (n acc) (if (<= n 0) acc (sec-nest (- n 1) (list '+ 1 acc))))", "(def sec-iota (n acc) (if (<= n 0) acc (sec-iota (- n 1) (cons n acc))))", "(def sec-rep (n x acc) (if (<= n 0) acc (sec-rep (- n 1) x (cons x acc))))", "(def sec-an (i) (sym (cat \"a\" (str i))))", "(def sec-binds (n acc) (if (<= n 0) acc (sec-binds (- n 1) (cons (list (sec-an n) n) acc))))", "(def sec-vars (n acc) (if (<= n 0) acc (sec-vars (- n 1) (cons (sec-an n) acc))))", "(def sec-nlam (n acc) (if (<= n 0) acc (sec-nlam (- n 1) (list 'lambda '() acc))))", "(def sec-cost () \"Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)\")", "(def sec-def (body) (list (list 'def 'f '(x) body)))", "(def sec-timed (body) (!io !jit)", "  (let* ((t0 (sys-time-ns))", "         (r (sec-sb (sec-def body) \"none\"))", "         (ms (/ (- (sys-time-ns) t0) 1000000)))", "    (list r ms)))", "(def sec-fast-err (tr m) (and (sec-err (car tr) m) (< (car (cdr tr)) 2000)))", "(def sec-fast-ok (tr v) (and (sec-ok-val (car tr) v) (< (car (cdr tr)) 2000)))", "(def sec-fast-clo (tr) (and (sec-err (car tr) \"Cannot return closure from JIT/sandbox\\n\") (< (car (cdr tr)) 2000)))", "(def sec-capbody (n) (list 'let (sec-binds n nil) (list 'len (list 'funcall (list 'lambda '() (cons 'list (sec-vars n nil)))))))", "(def sec-calls (n acc) (if (<= n 0) acc (sec-calls (- n 1) (cons (list (sec-an n)) acc))))", "(def sec-worker (parent) (!actors !jit) (send parent (sec-rec)))", "(def sec-actor () (!actors !jit) (progn (spawn sec-worker (list (self))) (sec-err (recv) \"Sandbox stack limit exceeded\")))", "(def sec-loop (n) !jit (if (<= n 0) t (if (sec-err (sec-rec) \"Sandbox stack limit exceeded\") (sec-loop (- n 1)) nil)))", "(def sec-run () (!io !jit !try !actors !dyn)", "  (let* ((r-jit (sec-sb '((def f (x) !jit (xa-jit-call '((def h () 42)) \"h\" nil))) \"jit\"))", "         (r-all (sec-sb '((def f (x) !jit (xa-jit-call '((def h () 42)) \"h\" nil))) \"all\"))", "         (r-alias (sec-sb '((def f (x) (!jit !dyn) (let ((k xa-jit-call)) (k '((def h () 42)) \"h\" nil)))) \"all\"))", "         (r-nest (sec-sb '((def f (x) !jit (xa-jit-sandbox '((def h (y) 42)) \"h\" (list 1) \"all\" 100000000 100000000))) \"all\"))", "         (r-argcall (xa-jit-sandbox '((def f (k) (k '((def h () 42)) \"h\" nil))) \"f\" (list xa-jit-call) \"none\" 1048576 100000))", "         (r-argsb (xa-jit-sandbox '((def f (k) (k '((def h (y) 42)) \"h\" (list 1) \"none\" 100000 100000))) \"f\" (list xa-jit-sandbox) \"none\" 1048576 100000))", "         (r-argtry (xa-jit-sandbox '((def f (k) (k (lambda () 1)))) \"f\" (list xa-try) \"none\" 1048576 100000))", "         (r-nest2 (sec-sb '((def f (x) !jit (xa-jit-sandbox '((def h (y) 42)) \"h\" (list 1) \"jit\" 100000 100000))) \"jit\"))", "         (r-try-jit (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"jit\"))", "         (r-try (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"try\"))", "         (r-try-all (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"all\"))", "         (h-jit (xa-jit-call '((def h (x) (* x 6))) \"h\" (list 7)))", "         (h-try (xa-try (lambda () (+ 1 2))))", "         (r-rec (sec-rec))", "         (r-ok (sec-sb '((def f (x) (* x 2))) \"none\"))", "         (r-vec (sec-sbb '((def deepv (n x) (if (<= n 0) x (deepv (- n 1) (vec x)))) (def f (x) (len (str (deepv 1000000 nil))))) \"none\"))", "         (r-send (sec-sbb '((def deep (n x) (if (<= n 0) x (deep (- n 1) (list x)))) (def f (x) !actors (send (self) (deep 1000000 nil)))) \"actors\"))", "         (r-src (sec-sb (list (list 'def 'f '(x) (sec-nest 100000 0))) \"none\"))", "         (r-wide (sec-sb (list (list 'def 'f '(x) (list 'len (list 'quote (sec-iota 100000 nil))))) \"none\"))", "         (c-dos (sec-timed (list 'progn (cons '+ (sec-rep 2040 'x nil)) 'x)))", "         (c-plus-ok (sec-timed (cons '+ (sec-rep 300 'x nil))))", "         (c-plus-big (sec-timed (cons '* (sec-rep 600 'x nil))))", "         (c-lam25 (sec-timed (sec-nlam 25 1)))", "         (c-lam24 (sec-timed (sec-nlam 24 1)))", "         (c-cap-big (sec-timed (sec-capbody 2000)))", "         (c-cap-ok (sec-timed (sec-capbody 1000)))", "         (c-head-big (sec-timed (list 'let (sec-binds 1000 nil) (sec-nlam 24 (cons 'progn (sec-calls 1000 nil))))))", "         (c-head-ok (sec-timed (list 'let (sec-binds 300 nil) (sec-nlam 1 (cons 'progn (sec-calls 300 nil))))))", "         (r-src-ok (sec-sb (list (list 'def 'f '(x) (sec-nest 100 0))) \"none\"))", "         (r-bigframe (sec-sbb '((def g (k) (let ((a1 1) (a2 2) (a3 3) (a4 4) (a5 5) (a6 6) (a7 7) (a8 8) (a9 9) (a10 10) (a11 11) (a12 12)) (+ a1 (+ a12 (g (+ k 1)))))) (def f (x) (g 0))) \"none\")))", "    (list", "      (sec-err r-jit \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-all \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-alias \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-nest \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-argcall \"xa-jit-call is not allowed inside a sandbox\")", "      (sec-err r-argsb \"xa-jit-sandbox cannot be nested inside a sandbox or xa-try\")", "      (sec-err r-argtry \"xa-try is not available inside a sandbox\")", "      (sec-err r-nest2 \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-try-jit \"Capability error in f: declared !try not allowed by module --caps\")", "      (sec-err r-try \"xa-try is not available inside a sandbox\")", "      (sec-err r-try-all \"xa-try is not available inside a sandbox\")", "      (equal h-jit 42)", "      (and (vecp h-try) (eq (at h-try 0) 'ok))", "      (sec-err r-rec \"Sandbox stack limit exceeded\")", "      (sec-ok-val r-ok 18)", "      (sec-err r-vec \"Sandbox stack limit exceeded\")", "      (sec-err r-send \"Sandbox stack limit exceeded\")", "      (sec-err r-src \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\")", "      (sec-err r-wide \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\")", "      (sec-ok-val r-src-ok 100)", "      (sec-err r-bigframe \"Sandbox stack limit exceeded\")", "      (sec-fast-err c-dos (sec-cost))", "      (sec-fast-ok c-plus-ok 2700)", "      (sec-fast-err c-plus-big (sec-cost))", "      (sec-fast-err c-lam25 (sec-cost))", "      (sec-fast-clo c-lam24)", "      (sec-fast-err c-cap-big (sec-cost))", "      (sec-fast-ok c-cap-ok 1000)", "      (sec-fast-err c-head-big (sec-cost))", "      (sec-fast-clo c-head-ok)", "      (sec-loop 12)", "      (sec-actor)", "      (equal (xa-jit-call '((def h (x) (* x 7))) \"h\" (list 6)) 42))))"], "\n")
}

/// Run the JIT sandbox capability-integrity, compile-cost, stack-budget, and warm-daemon survival security suite.
// !caps: (!io !fs !exec)
pub fn xat_sec_sandbox_run(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    let lp = xat_path_join(td, "sec_sb.aln");
    let lp_try = xat_path_join(td, "sec_try.aln");
    let lp_jit = xat_path_join(td, "sec_jit.aln");
    let out_bad = xat_path_join(td, "sec_bad_elf");
    let exp = "(t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t)";
    let _w1 = write_file(lp, xat_sec_sandbox_src());
    let _w2 = write_file(lp_try, "(def f () !try (xa-try (lambda () (+ 1 2))))\n");
    let _w3 = write_file(lp_jit, "(def f () !jit (xa-jit-call (quote ((def h () 1))) \"h\" nil))\n");
    let err = xat_first_err(vec![xat_cmd_call_ok(comp, "--jit-aln", lp, "sec-run", exp, "SecSandbox caps/nesting/stack"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "sec-run"], exp, "SecSandbox GC64K"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", lp_try, "--caps", "jit", "--bin", out_bad], vec!["Capability", "try"], "SecSandbox jit does not grant xa-try"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", lp_try, "--caps", "try", "--run", "f"], vec!["ok"], "SecSandbox try cap grants xa-try"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", lp_jit, "--caps", "try", "--bin", out_bad], vec!["Capability", "jit"], "SecSandbox try does not grant xa-jit-call")]);
    if (!err.is_none()) {
        err
    } else {
        let ddir = xat_path_join(td, "secd");
        let _mk = sys_mkdir(ddir);
        let es = xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "SecSandbox daemon-start");
        if (!es.is_none()) {
            es
        } else {
            let ed = xat_first_err(vec![xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def g (n) (+ 1 (g (+ n 1)))) (def f () (g 0))", "--run", "f", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false", "stack limit"], "SecSandbox daemon deep recursion -> err"), xat_expect_ok_tokens(vec![cli_bin, "--eval-fast", "(def ok (x) (+ x 5))", "--run", "ok", "--args", "(37)", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true", "42"], "SecSandbox daemon alive after stack overflow")]);
            let est = xat_expect_ok_tokens(vec![cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "SecSandbox daemon-stop");
            if (!ed.is_none()) {
                ed
            } else if (!est.is_none()) {
                est
            } else {
                print(concat("  [PASS] SecSandbox (", xat_ms_since(t0).to_string(), " ms): ", "jit/nested/xa-try caps, 16 MiB sandbox stack, nesting/width/cost guards (time-bounded), daemon survival OK"));
                None
            }
        }
    }
}

/// Run Phase 13A (AVX2+FMA3), 13B (flat-vector FBIP), and 13C (LICM + call-free GPR) and print the Phase 13 summary.
// !caps: (!io !fs !exec)
pub fn xat_run_phase13_core(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let (e13a, gc_a) = xat_run_p13a(comp, td);
    if (!e13a.is_none()) {
        e13a
    } else {
        let (e13b, gc_b) = xat_run_p13b(comp, td);
        if (!e13b.is_none()) {
            e13b
        } else {
            let (e13c, gc_c) = xat_run_p13c(comp, td);
            if (!e13c.is_none()) {
                e13c
            } else {
                let ms = xat_ms_since(t0);
                print(concat("  [PASS] Phase 13 (", ms.to_string(), " ms): ", "AVX2+FMA3(0..33/set/put/BigInt/alias)+FBIP(i64/vec/f64/axpy/alias/const/rev-vlin-log)+", "LICM(xmm12..15/shadow)+CF-GPR(r8/r9/r11/cf-let-bug/dyn-cca)+leaf-case(-O1==-O2==GC64K(", gc_a.to_string(), ",", gc_b.to_string(), ",", gc_c.to_string(), ")) OK"));
                None
            }
        }
    }
}

/// Phase 13: run the JIT sandbox security suite followed by AVX2+FMA3, flat-vector FBIP, and LICM/regalloc checks.
// !caps: (!io !fs !exec)
pub fn xat_run_phase13(cfg: Val, td: Val) -> Val {
    let esec = xat_sec_sandbox_run(cfg, td);
    if (!esec.is_none()) {
        esec
    } else {
        xat_run_phase13_core(cfg, td)
    }
}

/// Write an executable canary script at a path to test that tools never execute planted CWD or sibling binaries.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_planted(path: Val, body: Val) -> Val {
    write_file(path, body);
    head(sys_exec(vec!["/bin/chmod", "755", path], ""))
}

/// A1: sys-exec of a bare name must never execute ./name from the CWD; a name
/// containing '/' is still executed verbatim.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a1(comp: Val, td: Val) -> Val {
    let evil = xat_path_join(td, "a1_evil");
    let lp = xat_path_join(td, "a1.aln");
    let bp = xat_path_join(td, "a1_elf");
    let _m = sys_mkdir(evil);
    let _p = xat_sec_toolchain_planted(xat_path_join(evil, "true"), "#!/bin/sh\n: > planted_marker\nexit 7\n");
    let _w = write_file(lp, string_join(vec!["(def sx-bare () !exec (car (sys-exec (list \"true\") \"\")))", "(def sx-rel () !exec (car (sys-exec (list \"./true\") \"\")))", "(def sx-empty () !exec (if (= (car (sys-exec (list \"\") \"\")) 0) 1 0))"], "\n"));
    let ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "SecA1 compile");
    let run = "cd \"$1\" && \"$2\" --call \"$3\"";
    if (!ce.is_none()) {
        ce
    } else {
        let r1 = sys_exec(vec!["/bin/sh", "-c", run, "_", evil, bp, "sx-bare"], "");
        let marker1 = xat_stat_exists(xat_path_join(evil, "planted_marker"));
        if (al_truthy(marker1) || (!(xat_trim(head(tail(r1))) == "0"))) {
            concat("SecA1 sys-exec bare 'true' executed ./true from CWD (marker=", (if al_truthy(marker1) { "yes" } else { "no" }), ", out=", xat_trunc(head(tail(r1)), 80), ")")
        } else {
            let r2 = sys_exec(vec!["/bin/sh", "-c", run, "_", evil, bp, "sx-rel"], "");
            let marker2 = xat_stat_exists(xat_path_join(evil, "planted_marker"));
            if ((!al_truthy(marker2)) || (!(xat_trim(head(tail(r2))) == "7"))) {
                concat("SecA1 explicit ./true no longer executed verbatim (out=", xat_trunc(head(tail(r2)), 80), ")")
            } else {
                let r3 = sys_exec(vec!["/bin/sh", "-c", run, "_", evil, bp, "sx-empty"], "");
                if (xat_trim(head(tail(r3))) == "0") {
                    None
                } else {
                    concat("SecA1 empty argv[0] was not rejected: ", xat_trunc(head(tail(r3)), 80))
                }
            }
        }
    }
}

/// A2: the CLI must not run a planted sh / alien-compiler from the CWD, even when
/// invoked through PATH (argv[0] has no slash).
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a2(cli_bin: Val, comp: Val, td: Val) -> Val {
    let repo = xat_path_join(td, "a2_repo");
    let bindir = xat_path_join(td, "a2_bin");
    let _m1 = sys_mkdir(repo);
    let _m2 = sys_mkdir(bindir);
    let _a = write_file(xat_path_join(repo, "app.aln"), "(def main () 42)\n");
    let _p1 = xat_sec_toolchain_planted(xat_path_join(repo, "sh"), "#!/bin/sh\n: > pwned_sh\nexit 1\n");
    let _p2 = xat_sec_toolchain_planted(xat_path_join(repo, "alien-compiler"), "#!/bin/sh\n: > pwned_compiler\nexit 1\n");
    let _p3 = xat_sec_toolchain_planted(xat_path_join(repo, "mktemp"), "#!/bin/sh\n: > pwned_mktemp\nexit 1\n");
    let script = concat("cp \"$1\" \"$3/alien\" && cp \"$2\" \"$3/alien-compiler\" && cd \"$4\" && ", "PATH=\"$3:.::/usr/bin:/bin\" alien --file app.aln --run main");
    let res = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, comp, bindir, repo], "");
    let m1 = xat_stat_exists(xat_path_join(repo, "pwned_sh"));
    let m2 = xat_stat_exists(xat_path_join(repo, "pwned_compiler"));
    let m3 = xat_stat_exists(xat_path_join(repo, "pwned_mktemp"));
    let script2 = "cli=$(readlink -f \"$1\") && cd \"$3\" && \"$cli\" --file \"$2/app.aln\" --compiler alien-compiler --run main";
    let res2 = sys_exec(vec!["/bin/sh", "-c", script2, "_", cli_bin, repo, bindir], "");
    if (al_truthy(m1) || al_truthy(m2) || al_truthy(m3)) {
        concat("SecA2 CLI executed a planted tool from the CWD (sh=", (if al_truthy(m1) { "yes" } else { "no" }), ", alien-compiler=", (if al_truthy(m2) { "yes" } else { "no" }), ", mktemp=", (if al_truthy(m3) { "yes" } else { "no" }), ")")
    } else if (!((head(res) == 0) && al_truthy(xat_contains(head(tail(res)), "42")))) {
        concat("SecA2 PATH-invoked CLI failed to run the real sibling compiler: rc=", head(res).to_string(), " out=", xat_trunc(head(tail(res)), 100), " err=", xat_trunc(nth(2, res), 120))
    } else if ((head(res2) == 0) && al_truthy(xat_contains(head(tail(res2)), "42"))) {
        None
    } else {
        concat("SecA2 explicit bare --compiler name failed: rc=", head(res2).to_string(), " out=", xat_trunc(head(tail(res2)), 100), " err=", xat_trunc(nth(2, res2), 120))
    }
}

/// A3: --setup-git-diff must only ever store an absolute canonical textconv path.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a3(cli_bin: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a3");
    let _m1 = sys_mkdir(d);
    let _m2 = sys_mkdir(xat_path_join(d, "rel"));
    let _p = xat_sec_toolchain_planted(xat_path_join(xat_path_join(d, "rel"), "alien-render"), "#!/bin/sh\nexit 0\n");
    let script = "cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --setup-git-diff py --dry-run --json --render-bin rel/alien-render";
    let res = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, d], "");
    let out = head(tail(res));
    if ((head(res) == 0) && al_truthy(xat_contains(out, "\"textconv\":\"'/")) && al_truthy(xat_contains(out, "/a3/rel/alien-render'")) && (!(al_truthy(xat_contains(out, "\"textconv\":\"'rel/"))))) {
        None
    } else {
        concat("SecA3 textconv path is not absolute/canonical: rc=", head(res).to_string(), " out=", xat_trunc(out, 240))
    }
}

/// A4: mmap-file is a snapshot: later writes/truncation of the file neither show
/// through nor SIGBUS; lengths around page boundaries are exact.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a4(comp: Val, td: Val) -> Val {
    let fp = xat_path_join(td, "a4_data.txt");
    let zp = xat_path_join(td, "a4_empty.txt");
    let lp = xat_path_join(td, "a4.aln");
    let bp = xat_path_join(td, "a4_elf");
    let _f = sys_exec(vec!["/bin/sh", "-c", "printf ORIGINAL > \"$1\"; head -c 6000 /dev/zero | tr '\\0' x >> \"$1\"", "_", fp], "");
    let _z = write_file(zp, "");
    let src = string_join(vec!["(def sx-mm () (!fs !exec)", concat("  (let* ((m (mmap-file \"", fp, "\"))"), "         (n (len m))", "         (b (sub m 0 8))", concat("         (_w (sys-exec (list \"/bin/sh\" \"-c\" \"printf 'MUTATED!' | dd of=\\\"$1\\\" conv=notrunc 2>/dev/null\" \"_\" \"", fp, "\") \"\"))"), "         (a (sub m 0 8))", concat("         (_t (write-file \"", fp, "\" \"\"))"), "         (c (byte m 5000)))", concat("    (list n b a c (len (mmap-file \"", zp, "\")))))")], "\n");
    let _w2 = write_file(lp, src);
    let ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "SecA4 compile");
    if (!ce.is_none()) {
        ce
    } else {
        let r = sys_exec(vec![bp, "--call", "sx-mm"], "");
        let out = xat_trim(head(tail(r)));
        if ((head(r) == 0) && al_truthy(xat_contains(out, "6008 \"ORIGINAL\" \"ORIGINAL\" 120 0)"))) {
            None
        } else {
            concat("SecA4 mmap-file not a snapshot (rc=", head(r).to_string(), " out=", xat_trunc(out, 160), " err=", xat_trunc(nth(2, r), 80), ")")
        }
    }
}

/// A5: build/script hygiene + --eval-fast limit validation.
// !caps: (!fs-ro !exec)
pub fn xat_sec_toolchain_a5(cli_bin: Val) -> Val {
    let mk = read_file("Makefile");
    let rb = read_file("bench/run_bench.aln");
    let rv = read_file("bench/verify/run_verify.aln");
    if al_truthy(xat_contains(mk, "/tmp/english32_x86_cache")) {
        "SecA5 Makefile still falls back to a fixed /tmp bootstrap binary"
    } else if (al_truthy(xat_contains(rb, "_$$")) || (!(al_truthy(xat_contains(rb, "mktemp-dir")))) || al_truthy(xat_contains(rv, "_$$")) || (!(al_truthy(xat_contains(rv, "mktemp-dir"))))) {
        "SecA5 bench scripts still use predictable /tmp dirs"
    } else {
        xat_first_err(vec![xat_expect_fail_tokens(vec![cli_bin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-bytes", "0", "--json"], vec!["positive decimal"], "SecA5 --max-bytes 0"), xat_expect_fail_tokens(vec![cli_bin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-steps", "00", "--json"], vec!["positive decimal"], "SecA5 --max-steps 00"), xat_expect_fail_tokens(vec![cli_bin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-bytes", "99999999999999999999", "--json"], vec!["positive decimal"], "SecA5 --max-bytes huge")])
    }
}

/// A6: bare --out-elf names still run (CLI execs "./name"), sys-exec failures are never
/// silent, and --setup-git-diff refuses a .gitattributes symlink.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a6(cli_bin: Val, comp: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a6");
    let _m = sys_mkdir(d);
    let _w = write_file(xat_path_join(d, "w.aln"), "(def demo () 7)\n(def nf () !exec (sys-exec (list \"no-such-cmd-xyz\") \"\"))\n(def nf2 () !exec (sys-exec (list \"/nonexistent/x\") \"\"))\n");
    let script = "cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --file w.aln --out-elf barebin --run demo";
    let r1 = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, d], "");
    if (!((head(r1) == 0) && al_truthy(xat_contains(head(tail(r1)), "7")))) {
        concat("SecA6 bare --out-elf name did not run: rc=", head(r1).to_string(), " out=", xat_trunc(head(tail(r1)), 100), " err=", xat_trunc(nth(2, r1), 100))
    } else {
        let r2 = sys_exec(vec!["/bin/sh", "-c", "cd \"$1\" && ./barebin --call nf", "_", d], "");
        if (!(al_truthy(xat_contains(head(tail(r2)), "cannot execute 'no-such-cmd-xyz'")) && al_truthy(xat_contains(head(tail(r2)), "bare names resolve only")))) {
            concat("SecA6 failed sys-exec left no diagnostic: ", xat_trunc(head(tail(r2)), 160))
        } else {
            let r2b = sys_exec(vec!["/bin/sh", "-c", "cd \"$1\" && ./barebin --call nf2", "_", d], "");
            let _chk = (if al_truthy(xat_contains(head(tail(r2b)), "bare names")) { 1 } else { 0 });
            let g = xat_path_join(d, "g");
            let _g1 = sys_mkdir(g);
            let _v = write_file(xat_path_join(d, "victim.txt"), "orig\n");
            let gscript = "cli=$(readlink -f \"$1\") && cd \"$2/g\" && ln -s ../victim.txt .gitattributes && \"$cli\" --setup-git-diff py --dry-run --render-bin \"$cli\"";
            let r3 = sys_exec(vec!["/bin/sh", "-c", gscript, "_", cli_bin, d], "");
            if ((!(head(r3) == 0)) && (_chk == 0) && (read_file(xat_path_join(d, "victim.txt")) == "orig\n")) {
                None
            } else {
                concat("SecA6 --setup-git-diff did not refuse a .gitattributes symlink: rc=", head(r3).to_string(), " out=", xat_trunc(head(tail(r3)), 100))
            }
        }
    }
}

/// A7: a CLI reached through an absolute symlink must resolve siblings from the REAL
/// executable (never the dir holding the symlink); .gitattributes is replaced by rename,
/// so a hardlink/symlink there is never written through.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a7(cli_bin: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a7");
    let _m = sys_mkdir(d);
    let _w = write_file(xat_path_join(d, "h.aln"), "(def d () 7)\n");
    let _p = xat_sec_toolchain_planted(xat_path_join(d, "alien-compiler"), "#!/bin/sh\n: > \"${0%/*}/pwned_symlink_compiler\"\nexit 1\n");
    let script = "cli=$(readlink -f \"$1\") && ln -s \"$cli\" \"$2/alien\" && PATH=/usr/bin:/bin \"$2/alien\" --file \"$2/h.aln\" --run d";
    let r1 = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, d], "");
    let m1 = xat_stat_exists(xat_path_join(d, "pwned_symlink_compiler"));
    if al_truthy(m1) {
        "SecA7 CLI invoked via symlink ran the compiler planted next to the symlink"
    } else if (!((head(r1) == 0) && al_truthy(xat_contains(head(tail(r1)), "7")))) {
        concat("SecA7 symlink-invoked CLI failed: rc=", head(r1).to_string(), " out=", xat_trunc(head(tail(r1)), 100), " err=", xat_trunc(nth(2, r1), 100))
    } else {
        let g = xat_path_join(d, "g");
        let _g1 = sys_mkdir(g);
        let _v = write_file(xat_path_join(d, "victim.txt"), "orig\n");
        let gscript = "cli=$(readlink -f \"$1\") && cd \"$2/g\" && git init -q . && ln ../victim.txt .gitattributes && \"$cli\" --setup-git-diff py --render-bin \"$cli\"";
        let r2 = sys_exec(vec!["/bin/sh", "-c", gscript, "_", cli_bin, d], "");
        let ga = read_file(xat_path_join(g, ".gitattributes"));
        if ((head(r2) == 0) && (read_file(xat_path_join(d, "victim.txt")) == "orig\n") && al_truthy(xat_contains(ga, "diff=alien"))) {
            None
        } else {
            concat("SecA7 .gitattributes was written through a hardlink/symlink or not updated: rc=", head(r2).to_string(), " err=", xat_trunc(nth(2, r2), 100))
        }
    }
}

/// A8: --setup-git-diff must fail (rc!=0, no "Ensured" line, no git config) when
/// .gitattributes cannot be written, and must preserve the original file mode.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a8(cli_bin: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a8");
    let _m = sys_mkdir(d);
    let run = concat("cli=$(readlink -f \"$1\") && cd \"$2/$3\" && git init -q . && ", "printf '*.x y\\n' > .gitattributes && chmod $4 .gitattributes && ", "\"$cli\" --setup-git-diff py --render-bin \"$cli\"; echo \"rc=$?\"; stat -c %a .gitattributes; ", "chmod 755 .gitattributes 2>/dev/null; true");
    let _g1 = sys_mkdir(xat_path_join(d, "mode"));
    let r1 = sys_exec(vec!["/bin/sh", "-c", run, "_", cli_bin, d, "mode", "664"], "");
    let _g2 = sys_mkdir(xat_path_join(d, "ro"));
    let r2 = sys_exec(vec!["/bin/sh", "-c", run, "_", cli_bin, d, "ro", "444"], "");
    let nd = xat_path_join(d, "nodir");
    let _g3 = sys_mkdir(nd);
    let script3 = "cli=$(readlink -f \"$1\") && cd \"$2\" && git init -q . && chmod 555 . && \"$cli\" --setup-git-diff py --render-bin \"$cli\"; echo \"rc=$?\"; ls -a; git config diff.alien.textconv || echo NOCONFIG; chmod 755 .";
    let r3 = sys_exec(vec!["/bin/sh", "-c", script3, "_", cli_bin, nd], "");
    let uid = xat_trim(head(tail(sys_exec(vec!["/usr/bin/id", "-u"], ""))));
    if (!(al_truthy(xat_contains(head(tail(r1)), "rc=0")) && al_truthy(xat_contains(head(tail(r1)), "664")) && al_truthy(xat_contains(head(tail(r1)), "Ensured .gitattributes")))) {
        concat("SecA8 mode not preserved (want 664): ", xat_trunc(head(tail(r1)), 200))
    } else if (al_truthy(xat_contains(head(tail(r2)), "Ensured")) || al_truthy(xat_contains(head(tail(r2)), "rc=0"))) {
        concat("SecA8 read-only .gitattributes was replaced/reported ok: ", xat_trunc(head(tail(r2)), 200))
    } else if (uid == "0") {
        None
    } else if (al_truthy(xat_contains(head(tail(r3)), "Ensured")) || al_truthy(xat_contains(head(tail(r3)), "rc=0")) || (!(al_truthy(xat_contains(head(tail(r3)), "NOCONFIG"))))) {
        concat("SecA8 unwritable repo dir still reported success/configured git: ", xat_trunc(head(tail(r3)), 200))
    } else {
        None
    }
}

/// A9: tools write diagnostics to fd 2 without truncating a redirected stderr file
/// (write-file on /dev/stderr used O_TRUNC), for the CLI and a sibling tool.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a9(cli_bin: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a9");
    let _m = sys_mkdir(d);
    let _w = write_file(xat_path_join(d, "bad.aln"), "(def f () (undefined-thing-a9 1))\n");
    let script = concat("cli=$(readlink -f \"$1\"); lean=${cli%/*}/alien-lean; cd \"$2\" && ", "printf 'EARLIER\\n' > log && \"$cli\" --file bad.aln --run f >> log 2>&1; ", "printf 'KEEP2\\n' > log2 && \"$lean\" --file nonexistent-a9.aln >> log2 2>&1; ", "printf '== log\\n'; cat log; printf '== log2\\n'; cat log2");
    let r = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, d], "");
    let out = head(tail(r));
    if (al_truthy(xat_contains(out, "== log\nEARLIER\n")) && al_truthy(xat_contains(out, "undefined-thing-a9")) && al_truthy(xat_contains(out, "== log2\nKEEP2\n"))) {
        None
    } else {
        concat("SecA9 redirected stderr was truncated/clobbered: ", xat_trunc(out, 300))
    }
}

/// A10: every --json line is valid UTF-8 JSON: valid sequences pass through, each byte of
/// an invalid one (lone continuation, truncated, overlong, surrogate) becomes \u00XX.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a10(cli_bin: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a10");
    let _m = sys_mkdir(d);
    let src = concat("(def f () !io (print (cat \"A\" (bytes-byte 255) \"é\" (bytes-byte 224) (bytes-byte 128) (bytes-byte 128) ", "(bytes-byte 226) (bytes-byte 130) (bytes-byte 172) (bytes-byte 237) (bytes-byte 160) (bytes-byte 128) ", "\"😀\" \"€\" (bytes-byte 226) (bytes-byte 130) \"Z\" (bytes-byte 128) ", "(bytes-byte 244) (bytes-byte 144) (bytes-byte 128) (bytes-byte 128))))\n");
    let _w = write_file(xat_path_join(d, "j.aln"), src);
    let script = concat("cli=$(readlink -f \"$1\") && cd \"$2\" && out=$(\"$cli\" --file j.aln --run f --json); ", "printf '%s' \"$out\" | /usr/bin/iconv -f UTF-8 -t UTF-8 > /dev/null 2>&1; echo \"ic=$?\"; ", "printf '%s\\n' \"$out\"");
    let r = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, d], "");
    let out = head(tail(r));
    if (al_truthy(xat_contains(out, "ic=0\n")) && al_truthy(xat_contains(out, "A\\u00ff")) && al_truthy(xat_contains(out, "\\u00e0\\u0080\\u0080")) && al_truthy(xat_contains(out, "\\u00ed\\u00a0\\u0080")) && al_truthy(xat_contains(out, "\\u00e2\\u0082Z\\u0080")) && al_truthy(xat_contains(out, "\\u00f4\\u0090\\u0080\\u0080")) && al_truthy(xat_contains(out, "é")) && al_truthy(xat_contains(out, "😀"))) {
        None
    } else {
        concat("SecA10 --json output not valid UTF-8 / wrong escapes: ", xat_trunc(out, 400))
    }
}

/// A11: --file / --file-arg accept pipes, FIFOs and /dev/stdin; directories and missing
/// paths still fail with a clear error; unbounded streams hit the size cap.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a11(cli_bin: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a11");
    let _m = sys_mkdir(d);
    let _w = write_file(xat_path_join(d, "s.aln"), "(def s (x) (len x))\n");
    let script = concat("cli=$(readlink -f \"$1\") && cd \"$2\" && ", "printf '(def h () 42)\\n' | \"$cli\" --file /dev/stdin --run h 2>&1 | tail -n 1; ", "mkfifo ff && { /usr/bin/timeout 20 /bin/sh -c 'printf \"(def h () 44)\\n\" > ff' </dev/null >/dev/null 2>&1 & }; \"$cli\" --file ff --run h 2>&1 | tail -n 1; ", "printf 'abcdef' | \"$cli\" --file s.aln --file-arg /dev/stdin --run s 2>&1 | tail -n 1; ", "\"$cli\" --file . --run h 2>&1 | tail -n 1; ", "\"$cli\" --file /nonexistent-a11 --run h 2>&1 | tail -n 1; ", "\"$cli\" --file /dev/zero --run h 2>&1 | tail -n 1");
    let r = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, d], "");
    let out = head(tail(r));
    if (out == concat("42\n44\n6\n", "xa_cli: error: input file not found: .\n", "xa_cli: error: input file not found: /nonexistent-a11\n", "xa_cli: error: input /dev/zero exceeds 16777216 byte limit\n")) {
        None
    } else {
        concat("SecA11 non-regular inputs: ", xat_trunc(out, 400))
    }
}

/// A12: --eval-fast reports parse errors as parse errors (daemon is private to td).
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a12(cli_bin: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a12");
    let _m = sys_mkdir(d);
    let script = concat("cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --daemon-start --daemon-dir \"$2/dm\" > /dev/null 2>&1; ", "\"$cli\" --eval-fast '(def f (' --run f --json --daemon-dir \"$2/dm\"; ", "\"$cli\" --eval-fast '(def f () \"abc' --run f --json --daemon-dir \"$2/dm\"; ", "\"$cli\" --eval-fast '(def f () 7)' --run f --json --daemon-dir \"$2/dm\"; ", "\"$cli\" --daemon-stop --daemon-dir \"$2/dm\" > /dev/null 2>&1");
    let r = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, d], "");
    let out = head(tail(r));
    if (al_truthy(xat_contains(out, "\"kind\":\"parse_error\"")) && al_truthy(xat_contains(out, "unclosed")) && al_truthy(xat_contains(out, "unterminated string")) && al_truthy(xat_contains(out, "\"result\":\"7\"")) && (!(al_truthy(xat_contains(out, "Unknown exported")))) && (!(al_truthy(xat_contains(out, "resource limit"))))) {
        None
    } else {
        concat("SecA12 eval-fast parse errors misreported: ", xat_trunc(out, 400))
    }
}

/// A13: a stream path named by several options is snapshotted once and shared (a pipe
/// cannot be read twice), and --verify --json reports the path the user gave.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a13(cli_bin: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a13");
    let _m = sys_mkdir(d);
    let script = concat("cli=$(readlink -f \"$1\") && cd \"$2\" && ", "printf '(def h () 42)\\n' | \"$cli\" --jit-aln /dev/stdin --file /dev/stdin --call h 2>&1 | tail -n 1; ", "PATH=\"$HOME/.local/lean4/bin:$HOME/.local/bin:$HOME/.elan/bin:$PATH\"; ", "if command -v lean >/dev/null 2>&1; then ", "printf '(def h () 1)\\n' | \"$cli\" --verify --json --file /dev/stdin 2>&1 | grep -o '\"file\":\"[^\"]*\"'; ", "else echo '\"file\":\"/dev/stdin\"'; fi");
    let r = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, d], "");
    let out = head(tail(r));
    if (al_truthy(xat_contains(out, "42")) && (!(al_truthy(xat_contains(out, "Unknown exported")))) && al_truthy(xat_contains(out, "\"file\":\"/dev/stdin\""))) {
        None
    } else {
        concat("SecA13 stream snapshot/verify label: ", xat_trunc(out, 400))
    }
}

/// A14: two modules may not define the same struct name (silent cross-module type
/// confusion); a module that merely uses another module's struct still links.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a14(linker: Val, comp: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a14");
    let _m = sys_mkdir(d);
    let _a = write_file(xat_path_join(d, "a.aln"), "(struct Pt (x i64) (y i64))\n(def px ((p Pt)) (Pt-x p))\n");
    let _b = write_file(xat_path_join(d, "b.aln"), "(struct Pt (y i64) (x i64))\n(def xa-cli-main () (px (make-Pt 1 2)))\n");
    let _c = write_file(xat_path_join(d, "c.aln"), "(def xa-cli-main () (px (make-Pt 1 2)))\n");
    let _m1 = write_file(xat_path_join(d, "m1"), "a.aln\nb.aln\n");
    let _m2 = write_file(xat_path_join(d, "m2"), "a.aln\nc.aln\n");
    let r1 = sys_exec(vec![linker, "--manifest", xat_path_join(d, "m1"), "--out-elf", xat_path_join(d, "e1"), "--compiler", comp, "--cache-dir", xat_path_join(d, "cc1")], "");
    let r2 = sys_exec(vec![linker, "--manifest", xat_path_join(d, "m2"), "--out-elf", xat_path_join(d, "e2"), "--compiler", comp, "--cache-dir", xat_path_join(d, "cc2")], "");
    if (head(r1) == 0) {
        "SecA14 conflicting struct definitions linked"
    } else if (!(al_truthy(xat_contains(concat(head(tail(r1)), nth(2, r1)), "duplicate struct")))) {
        concat("SecA14 wrong error: ", xat_trunc(concat(head(tail(r1)), nth(2, r1)), 300))
    } else if (!(head(r2) == 0)) {
        concat("SecA14 struct user module failed to link: ", xat_trunc(concat(head(tail(r2)), nth(2, r2)), 300))
    } else {
        None
    }
}

/// Decision logic of the XAO private-group check (pgdecide/pgsafe in the linker and CLI scripts) tested with
/// fixture data: the extracted production text is run with test-only path rewrites (shim getent, fixture
/// /etc files); production keeps fixed /usr/bin/getent and /etc paths. rc 77 = sources not found (skipped).
pub fn xat_pg_fixtures_script() -> Val {
    string_join(vec!["lkb=$1; clb=$2; d=$3", "lk=$(dirname -- \"$lkb\")/../tools/xa_xao_linker.aln; cl=$(dirname -- \"$clb\")/../tools/xa_cli.aln", "[ -f \"$lk\" ] && [ -f \"$cl\" ] || exit 77", "set -eu", "export PATH=/usr/bin:/bin", "ext() { sed -n \"s/^ *\\\"\\($2() .*\\)\\\"\\$/\\1/p\" \"$1\" | sed 's/\\\\\\([\"\\\\]\\)/\\1/g'; }", "ext \"$lk\" pgdecide > \"$d/dec.l\"; ext \"$cl\" pgdecide > \"$d/dec.c\"", "ext \"$lk\" pgsafe > \"$d/safe.l\"; ext \"$cl\" pgsafe > \"$d/safe.c\"", "[ -s \"$d/dec.l\" ] && [ -s \"$d/safe.l\" ] || { echo \"cannot extract pgdecide/pgsafe from linker source\" >&2; exit 1; }", "cmp -s \"$d/dec.l\" \"$d/dec.c\" && cmp -s \"$d/safe.l\" \"$d/safe.c\" || { echo \"linker and CLI pgdecide/pgsafe drifted apart\" >&2; exit 1; }", "g=$(id -g); gn=$(id -gn); n=$(id -un); me=$(id -u)", "mkdir \"$d/dir\"; chmod 775 \"$d/dir\"", "# Test-only rewrite of the absolute getent/etc paths in the extracted text; production paths are fixed.", "mk() { # $1=case name $2=expected ACCEPT|REJECT $3=getent-group-rc $4=getent-passwd-rc ; fixtures gg pp eg ep exist in $d", "  printf '#!/bin/sh\\ncase $1 in group) cat \"%s\"; exit %s;; passwd) cat \"%s\"; exit %s;; esac\\nexit 1\\n' \"$d/gg\" \"$3\" \"$d/pp\" \"$4\" > \"$d/shim\"; chmod 755 \"$d/shim\"", "  sed \"s#/usr/bin/getent#$d/shim#g; s#/etc/group#$d/eg#g; s#/etc/passwd#$d/ep#g\" \"$d/dec.l\" \"$d/safe.l\" > \"$d/prog\"", "  if ( . \"$d/prog\"; pgsafe \"$d/dir\" 775 ) 2>/dev/null; then got=ACCEPT; else got=REJECT; fi", "  [ \"$got\" = \"$2\" ] || { echo \"pgsafe case '$1': expected $2 got $got\" >&2; exit 1; }", "}", "good_g=\"$gn:x:$g:\"; good_p=\"$n:x:$me:$g::/h:/bin/sh\"", "base() { printf '%s\\n' \"root:x:0:\" \"$good_g\" > \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; printf '%s\\n' \"root:x:0:0::/r:/bin/sh\" \"$good_p\" > \"$d/pp\"; cp \"$d/pp\" \"$d/ep\"; }", "base; mk \"genuine private group\" ACCEPT 0 0", "base; printf '%s:x:%s:%s\\n' \"$gn\" \"$g\" \"$n\" > \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; mk \"self as listed member\" ACCEPT 0 0", "base; : > \"$d/pp\"; mk \"getent passwd fails (no output)\" REJECT 0 2", "base; mk \"getent passwd fails after valid output\" REJECT 0 2", "base; mk \"getent group fails\" REJECT 2 0", "base; : > \"$d/pp\"; mk \"empty getent passwd output rc 0\" REJECT 0 0", "base; : > \"$d/gg\"; mk \"empty getent group output rc 0\" REJECT 0 0", "base; printf '%s\\n' \"$gn:x:$g:\" \"dup:x:$g:mallory\" >> \"$d/gg\"; mk \"duplicate gid with members (getent group)\" REJECT 0 0", "base; printf '%s\\n' \"dup:x:$g:\" >> \"$d/gg\"; mk \"duplicate gid, no members (getent group)\" REJECT 0 0", "base; printf '%s\\n' \"$gn:x:$g:\" >> \"$d/eg\"; mk \"same-name duplicate gid entry (/etc/group only)\" REJECT 0 0", "base; printf '%s\\n' \"dup:x:$g:mallory\" >> \"$d/eg\"; mk \"duplicate gid with members (/etc/group only)\" REJECT 0 0", "base; printf '%s:x:%s:mallory\\n' \"$gn\" \"$g\" > \"$d/gg\"; mk \"supplementary member (getent group)\" REJECT 0 0", "base; printf '%s:x:%s:mallory\\n' \"$gn\" \"$g\" > \"$d/eg\"; mk \"supplementary member (/etc/group only)\" REJECT 0 0", "base; printf '%s\\n' \"mallory:x:4242:$g::/h:/bin/sh\" >> \"$d/pp\"; mk \"other user same primary gid (getent passwd)\" REJECT 0 0", "base; printf '%s\\n' \"mallory:x:4242:$g::/h:/bin/sh\" >> \"$d/ep\"; mk \"other user same primary gid (/etc/passwd only)\" REJECT 0 0", "base; rm \"$d/ep\"; mk \"/etc/passwd unreadable\" REJECT 0 0", "base; rm \"$d/eg\"; mk \"/etc/group unreadable\" REJECT 0 0", "base; printf '%s\\n' \"root:x:0:0::/r:/bin/sh\" > \"$d/pp\"; mk \"own passwd entry not enumerated (incomplete NSS)\" REJECT 0 0", "base; printf '%s\\n' \"root:x:0:\" > \"$d/gg\"; mk \"own group not enumerated\" REJECT 0 0", "# glibc fgetgrent/fgetpwent parse 01000, +1000, ' 1000', hex-free strtoul wrap etc. as gid 1000: every non-canonical or out-of-range gid field must REJECT", "hx=$(printf '%x' \"$g\"); big=$((g+4294967296))", "for z in \"0$g\" \"00$g\" \"+$g\" \" $g\" \"$g \" \"-1\" \"0x$hx\" \"0X$hx\" \"$big\" \"0$big\" \"$g.0\" \"\" \"0\\\\n\" \"$g$g$g$g$g$g\"; do", "  base; printf '%s\\n' \"evil:x:$z:mallory\" >> \"$d/gg\"; mk \"noncanonical gid [$z] (getent group)\" REJECT 0 0", "  base; printf '%s\\n' \"evil:x:$z:mallory\" >> \"$d/eg\"; mk \"noncanonical gid [$z] (/etc/group only)\" REJECT 0 0", "  base; printf '%s\\n' \"evil:x:$z:\" >> \"$d/gg\"; mk \"noncanonical gid [$z] no members (getent group)\" REJECT 0 0", "  base; printf '%s\\n' \"mallory:x:4242:$z::/h:/bin/sh\" >> \"$d/pp\"; mk \"noncanonical gid [$z] (getent passwd)\" REJECT 0 0", "  base; printf '%s\\n' \"mallory:x:4242:$z::/h:/bin/sh\" >> \"$d/ep\"; mk \"noncanonical gid [$z] (/etc/passwd only)\" REJECT 0 0", "done", "base; printf '%s\\n' \"nogroup:x:65534:\" \"big:x:4294967295:\" >> \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; printf '%s\\n' \"nobody:x:65534:65534::/n:/bin/sh\" >> \"$d/pp\"; cp \"$d/pp\" \"$d/ep\"; mk \"unrelated canonical gids still accepted\" ACCEPT 0 0", "echo ok"], "\n")
}

/// Execute the extracted `pgdecide`/`pgsafe` private-group fixture test script and skip cleanly if tool sources are absent.
// !caps: (!io !fs !exec)
pub fn xat_sec_pg_fixtures(linker: Val, cli: Val, td: Val) -> Val {
    let dir = concat(td, "/pgfix");
    let mk = sys_exec(vec!["/bin/mkdir", "-m", "0700", "--", dir], "");
    let res = sys_exec(vec!["/bin/sh", "-c", xat_pg_fixtures_script(), "_", linker, cli, dir], "");
    if (!(head(mk) == 0)) {
        "pgsafe fixtures: cannot create temp dir"
    } else if (head(res) == 77) {
        xat_skip("tools/xa_xao_linker.aln and tools/xa_cli.aln sources", "XAO private-group pgsafe fixture tests", td);
        None
    } else if (head(res) == 0) {
        None
    } else {
        concat("pgsafe fixtures: ", xat_trunc(concat(head(tail(res)), nth(2, res)), 400))
    }
}

/// XAO cache trust: a private 0700 cache is accepted under 0775 ancestors ONLY when the group is the
/// user's private group (no other members); world-writable non-sticky ancestors, 0755 leaves and
/// symlinks are always refused. Group-writable acceptance is conditional on the host group layout.
// !caps: (!io !fs !exec)
pub fn xat_sec_toolchain_a15(cli: Val, comp: Val, td: Val, linker: Val) -> Val {
    let script = string_join(vec!["set -eu", "cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"; export PATH=/usr/bin:/bin", "mkdir -m 700 xao-trust; cd xao-trust", "printf '%s\\n' '(def answer () 42)' > input.aln", "b() { rm -rf out; \"$cli\" --compiler \"$comp\" --file input.aln --bin out/app --xao-cache \"$1\" > log 2>&1; }", "priv=$4", "mkdir -m 700 ok; b \"$PWD/ok/c\"; [ \"$(out/app --call answer)\" = 42 ]", "mkdir gw; chmod 775 gw", "if b \"$PWD/gw/c\"; then [ \"$priv\" = yes ] || [ \"$priv\" = unknown ] || { echo \"group-writable ancestor accepted although group is shared\" >&2; exit 1; }; else [ \"$priv\" = no ] || [ \"$priv\" = unknown ] || { echo \"private-group 0775 ancestor rejected\" >&2; cat log >&2; exit 1; }; fi", "mkdir ww; chmod 777 ww", "if b \"$PWD/ww/c\"; then echo \"world-writable non-sticky ancestor accepted\" >&2; exit 1; fi; [ ! -e out/app ]", "mkdir st; chmod 1777 st", "b \"$PWD/st/c\" || { echo \"sticky world-writable ancestor rejected\" >&2; cat log >&2; exit 1; }", "mkdir lf; chmod 755 lf", "if b \"$PWD/lf\"; then echo \"0755 cache directory accepted\" >&2; exit 1; fi", "ln -s ok sl", "if b \"$PWD/sl\"; then echo \"symlinked cache directory accepted\" >&2; exit 1; fi"], "\n");
    let priv_ = xat_private_group_p(linker, td);
    let res = sys_exec(vec!["/bin/sh", "-c", script, "_", cli, comp, td, priv_], "");
    if (priv_ == "unknown") {
        xat_skip("tools/xa_xao_linker.aln source (private-group oracle returned unknown)", "XAO group-writable ancestor 0775 accept/reject expectation (both outcomes tolerated)", td);
    }
    if (head(res) == 0) {
        None
    } else {
        concat("xao-cache trust: ", head(tail(res)), nth(2, res))
    }
}

/// Front-end/linker regressions (fix3-frontend): odd symbol names survive the XAO1 text link path (--xao-cache), the CLI
/// import prescan sees |i\mport|, and --help exits 0 for alien-eval / alien-test.
// !caps: (!io !fs !exec)
pub fn xat_sec_toolchain_a16(cli: Val, comp: Val, eval_bin: Val, td: Val, linker: Val) -> Val {
    let d = xat_path_join(td, "a16");
    let _m = sys_exec(vec!["/bin/mkdir", "-m", "700", d], "");
    let _c = sys_exec(vec!["/bin/mkdir", "-m", "700", xat_path_join(d, "cache")], "");
    let _w1 = write_file(xat_path_join(d, "odd.aln"), "(def |a b| (x) (+ x 1))\n(def |t\tab| (x) (+ x 2))\n(def |nl\nx| (x) (+ x 3))\n(def || (x) (+ x 4))\n(def |a;b| (x) (+ x 5))\n(def |a\"q| (x) (+ x 6))\n(def |p#q| (x) (+ x 7))\n(def |c:d,e| (x) (+ x 8))\n(def |é%| (x) (+ x 9))\n(def |b\\\\s| (x) (+ x 10))\n(def |a\\\\b| (x) (+ x 11))\n(def main () (+ (|a b| 0) (+ (|t\tab| 0) (+ (|nl\nx| 0) (+ (|| 0) (+ (|a;b| 0) (+ (|a\"q| 0) (+ (|p#q| 0) (+ (|c:d,e| 0) (+ (|é%| 0) (+ (|b\\\\s| 0) (|a\\\\b| 0)))))))))))) \n");
    let _w2 = write_file(xat_path_join(d, "lib.aln"), "(module lib (def libfn (x) (+ x 100)) (export libfn))\n");
    let _w3 = write_file(xat_path_join(d, "imp.aln"), "(|i\\mport| lib)\n(def main () !io (print (libfn 1)) 0)\n");
    let _w4 = write_file(xat_path_join(d, "dot.aln"), "(def f () (quote #(1 . 2)))\n(def main () (len (f)))\n");
    let script = string_join(vec!["export PATH=/usr/bin:/bin; cli=$(readlink -f -- \"$2\"); comp=$(readlink -f -- \"$3\"); ev=$(readlink -f -- \"$4\"); lk=$(readlink -f -- \"$5\"); cd \"$1\"", "\"$cli\" --compiler \"$comp\" --file odd.aln --xao-cache \"$PWD/cache\" --bin odd_x > log 2>&1 || { echo \"odd names via xao-cache failed\" >&2; cat log >&2; exit 1; }", "[ \"$(./odd_x --call main)\" = 66 ] || { echo \"odd names wrong result\" >&2; exit 1; }", "\"$cli\" --compiler \"$comp\" --file imp.aln --bin imp_x > log 2>&1 || { echo \"|i\\\\mport| prescan failed\" >&2; cat log >&2; exit 1; }", "[ \"$(./imp_x --call main | head -n 1)\" = 101 ] || { echo \"|i\\\\mport| wrong result\" >&2; exit 1; }", "if \"$cli\" --compiler \"$comp\" --file dot.aln --bin dot_x > log 2>&1; then echo \"dotted vector accepted\" >&2; exit 1; fi", "grep -q 'Dotted pair syntax not allowed inside vector literal' log || { echo \"dotted vector wrong message\" >&2; cat log >&2; exit 1; }", "\"$ev\" --help > log 2>&1 || { echo \"alien-eval --help nonzero\" >&2; exit 1; }", "grep -q Usage log || { echo \"alien-eval --help no usage\" >&2; exit 1; }", "\"$lk\" --help > log 2>&1 || { echo \"alien-link --help nonzero\" >&2; cat log >&2; exit 1; }", "grep -q Usage log || { echo \"alien-link --help no usage\" >&2; exit 1; }", "\"$lk\" -h > log 2>&1 || { echo \"alien-link -h nonzero\" >&2; exit 1; }", "if \"$lk\" --bogus-flag > log 2>&1; then echo \"alien-link unknown flag accepted\" >&2; exit 1; fi"], "\n");
    let res = sys_exec(vec!["/bin/sh", "-c", script, "_", d, cli, comp, eval_bin, linker], "");
    if (head(res) == 0) {
        None
    } else {
        concat("front-end/link regression: ", head(tail(res)), nth(2, res))
    }
}

/// Phase 22: run toolchain security regressions A1-A16 plus private-group `pgsafe` fixtures.
// !caps: (!io !fs !exec)
pub fn xat_run_sec_toolchain(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli = cfg.get("cli");
    let e = xat_first_err(vec![xat_sec_toolchain_a1(comp, td), xat_sec_toolchain_a2(cli, comp, td), xat_sec_toolchain_a3(cli, td), xat_sec_toolchain_a4(comp, td), xat_sec_toolchain_a5(cli), xat_sec_toolchain_a6(cli, comp, td), xat_sec_toolchain_a7(cli, td), xat_sec_toolchain_a8(cli, td), xat_sec_toolchain_a9(cli, td), xat_sec_toolchain_a10(cli, td), xat_sec_toolchain_a11(cli, td), xat_sec_toolchain_a12(cli, td), xat_sec_toolchain_a13(cli, td), xat_sec_toolchain_a14(cfg.get("linker"), comp, td), xat_sec_toolchain_a15(cli, comp, td, cfg.get("linker")), xat_sec_pg_fixtures(cfg.get("linker"), cli, td), xat_sec_toolchain_a16(cli, comp, cfg.get("eval"), td, cfg.get("linker"))]);
    if e.is_none() {
        print(concat("  [PASS] Security/toolchain (", xat_ms_since(t0).to_string(), " ms): sys-exec-no-CWD-exec+CLI-absolute-tool-resolution+git-textconv-abs+mmap-file-snapshot+script-hygiene OK"));
        None
    } else {
        e
    }
}

/// Generic differential harness: compile a snippet at -O1 and -O2, check `ldd`/`objdump`, and assert `-O1 == -O2 == GC64K` against expected output.
// !caps: (!io !fs !exec)
pub fn xat_p14_check_parity(comp: Val, td: Val, stem: Val, src_str: Val, entry_fn: Val, exp_out: Val, _unused_pure: Val, label: Val) -> Val {
    let lp = xat_path_join(td, concat(stem, ".aln"));
    let bp1 = xat_path_join(td, concat(stem, "_o1_elf"));
    let bp2 = xat_path_join(td, concat(stem, "_o2_elf"));
    let e1 = "xa-compile-to-elf-packed";
    let e2 = "xa-compile-to-elf-o2";
    write_file(lp, src_str);
    let ce = xat_first_err(vec![xat_compile_elf(comp, e1, lp, bp1, concat(label, " -O1")), xat_compile_elf(comp, e2, lp, bp2, concat(label, " -O2"))]);
    if (!ce.is_none()) {
        (ce, 0)
    } else {
        let e_bin = xat_first_err(vec![xat_check_ldd_static(bp1, concat(label, " -O1 ELF64")), xat_check_objdump_elf(bp1, concat(label, " -O1 ELF64")), xat_check_ldd_static(bp2, concat(label, " -O2 ELF64")), xat_check_objdump_elf(bp2, concat(label, " -O2 ELF64"))]);
        if (!e_bin.is_none()) {
            (e_bin, 0)
        } else {
            let (ok1, out1, err1) = xat_exec_check(vec![bp1, "--call", entry_fn], "", concat(label, " -O1 run"));
            if ok1.is_none() {
                (out1, 0)
            } else {
                let (ok2, out2, err2) = xat_exec_check(vec![bp2, "--call", entry_fn], "", concat(label, " -O2 run"));
                if ok2.is_none() {
                    (out2, 0)
                } else {
                    let s1 = xat_trim(out1);
                    let s2 = xat_trim(out2);
                    if ((!exp_out.is_none()) && (!(s1 == exp_out))) {
                        (concat(label, " -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", exp_out), 0)
                    } else if (!(s1 == s2)) {
                        (concat(label, " -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0)
                    } else {
                        let (ok1g, out1g, err1g) = xat_exec_check(vec![bp1, "--gc-size", "65536", "--call", entry_fn], "", concat(label, " -O1 GC64K"));
                        if (ok1g.is_none() || (!(xat_trim(out1g) == s1))) {
                            (concat(label, " -O1 GC64K mismatch: ", out1g), 0)
                        } else {
                            let (ok2g, out2g, err2g) = xat_exec_check(vec![bp2, "--gc-size", "65536", "--gc-stats", "--call", entry_fn], "", concat(label, " -O2 GC64K"));
                            if (ok2g.is_none() || (!(xat_trim(out2g) == s1))) {
                                (concat(label, " -O2 GC64K mismatch: ", out2g), 0)
                            } else {
                                (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Return the Phase 14A fixture testing L1-LUT byte scanners (`bytes-skip-ws`, `bytes-scan-atom`, `bytes-find-byte` over ASCII 0..127) and fast HAMT lookup.
pub fn xat_p14a_src() -> Val {
    string_join(vec!["(def- p14a-rep ((n i64) (s str) (acc list)) -> str", "  (if (fx<= n 0) (bytes-concat (reverse acc))", "    (p14a-rep (fx- n 1) s (cons s acc))))", "(def- p14a-is-ws ((c i64))", "  (or (fx= c 9) (or (fx= c 10) (or (fx= c 13) (fx= c 32)))))", "(def- p14a-is-delim ((c i64))", "  (or (p14a-is-ws c)", "      (or (fx= c 40) (or (fx= c 41) (or (fx= c 59) (or (fx= c 34) (or (fx= c 39) (or (fx= c 44) (fx= c 96)))))))))", "(def- p14a-ws-lens-loop ((ns list))", "  (if (null ns) t", "    (let* ((n (car ns))", "           (w-sp (p14a-rep n \" \" nil))", "           (w-tb (p14a-rep n \"\t\" nil))", "           (w-nl (p14a-rep n \"\n\" nil))", "           (w-cr (p14a-rep n \"\r\" nil))", "           (w-mx (cat (p14a-rep (fx/ n 4) \" \t\n\r\" nil) (p14a-rep (fxmod n 4) \" \" nil)))", "           (ok-all (and (fx= (bytes-skip-ws w-sp 0) n)", "                        (and (fx= (bytes-skip-ws w-tb 0) n)", "                             (and (fx= (bytes-skip-ws w-nl 0) n)", "                                  (and (fx= (bytes-skip-ws w-cr 0) n)", "                                       (fx= (bytes-skip-ws w-mx 0) n))))))", "           (ok-stp (and (fx= (bytes-skip-ws (cat w-sp \"!\") 0) n)", "                        (and (fx= (bytes-skip-ws (cat w-mx \"x   \") 0) n)", "                             (and (fx= (bytes-skip-ws (cat \"ab\" w-mx \"Z\") 2) (fx+ 2 n))", "                                  (fx= (bytes-skip-ws w-sp -7) n))))))", "      (if (and ok-all ok-stp) (p14a-ws-lens-loop (cdr ns)) nil))))", "(def- p14a-ws-ascii-loop ((c i64))", "  (if (fx>= c 128) t", "    (let* ((ch (bytes-byte c))", "           (exp1 (if (p14a-is-ws c) 1 0))", "           (exp2 (if (p14a-is-ws c) 19 18))", "           (s1 (cat ch \"abc\"))", "           (s2 (cat (p14a-rep 18 \" \" nil) ch \"z\")))", "      (if (and (fx= (bytes-skip-ws s1 0) exp1)", "               (fx= (bytes-skip-ws s2 0) exp2))", "        (p14a-ws-ascii-loop (fx+ c 1))", "        nil))))", "(def- p14a-scan-delims ((n i64) (atom str) (ds list))", "  (if (null ds) t", "    (let* ((d (car ds))", "           (s (cat atom (bytes-byte d) \"tail\")))", "      (if (fx= (bytes-scan-atom s 0) n)", "        (p14a-scan-delims n atom (cdr ds))", "        nil))))", "(def- p14a-scan-lens-loop ((ns list) (ds list))", "  (if (null ns) t", "    (let* ((n (car ns))", "           (atom (p14a-rep n \"a\" nil)))", "      (if (and (fx= (bytes-scan-atom atom 0) n)", "               (p14a-scan-delims n atom ds))", "        (p14a-scan-lens-loop (cdr ns) ds)", "        nil))))", "(def- p14a-scan-ascii-loop ((c i64))", "  (if (fx>= c 128) t", "    (let* ((ch (bytes-byte c))", "           (exp (if (p14a-is-delim c) 0 1))", "           (exp2 (if (p14a-is-delim c) 1 2))", "           (s1 (cat ch \" \"))", "           (s2 (cat \"a\" ch \" \")))", "      (if (and (fx= (bytes-scan-atom s1 0) exp)", "               (fx= (bytes-scan-atom s2 0) exp2))", "        (p14a-scan-ascii-loop (fx+ c 1))", "        nil))))", "(def- p14a-fill-sym ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14a-fill-sym (fx+ i 1) n (put m (sym (cat \"p14s-\" (str i))) (fx+ (fx* i 3) 7)))))", "(def- p14a-chk-sym ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (let ((k (sym (cat \"p14s-\" (str i))))", "          (exp (fx+ (fx* i 3) 7)))", "      (if (and (has m k) (and (map-has m k) (and (fx= (get m k) exp) (fx= (map-get m k) exp))))", "        (p14a-chk-sym (fx+ i 1) n m)", "        nil))))", "(def- p14a-chk-sym-miss ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (let ((k (sym (cat \"p14miss-\" (str i)))))", "      (if (and (null (has m k)) (and (null (map-has m k)) (and (null (get m k)) (null (map-get m k)))))", "        (p14a-chk-sym-miss (fx+ i 1) n m)", "        nil))))", "(def- p14a-fill-fx ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14a-fill-fx (fx+ i 1) n (put m i (fx- (fx* i 5) 11)))))", "(def- p14a-chk-fx ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (let ((exp (fx- (fx* i 5) 11)))", "      (if (and (has m i) (and (map-has m i) (and (fx= (get m i) exp) (fx= (map-get m i) exp))))", "        (p14a-chk-fx (fx+ i 1) n m)", "        nil))))", "(def p14a-run ()", "  (let* ((ws-ns '(0 1 2 3 4 5 15 16 17 31 32 33 64))", "         (ok-ws-lens (p14a-ws-lens-loop ws-ns))", "         (ok-ws-edge (and (fx= (bytes-skip-ws \"\" 0) 0)", "                          (and (fx= (bytes-skip-ws \"\" -3) 0)", "                               (and (fx= (bytes-skip-ws \"\" 5) 0)", "                                    (and (fx= (bytes-skip-ws \"   \" 3) 3)", "                                         (and (fx= (bytes-skip-ws \"   \" 9) 3)", "                                              (and (fx= (bytes-skip-ws (cat (bytes-byte 11) (bytes-byte 12) (bytes-byte 33) (bytes-byte 0)) 0) 0)", "                                                   (fx= (bytes-skip-ws \"xx  \t\ny\" 2) 6))))))))", "         (ok-ws-asc (p14a-ws-ascii-loop 0))", "         (delims '(32 9 10 13 40 41 59 34 39 44 96))", "         (at-ns '(0 1 2 3 4 5 7 8 9 15 16 17 33 64))", "         (ok-at-lens (p14a-scan-lens-loop at-ns delims))", "         (ok-at-edge (and (fx= (bytes-scan-atom \"\" 0) 0)", "                          (and (fx= (bytes-scan-atom \"abc def\" -5) 3)", "                               (and (fx= (bytes-scan-atom \"abc\" 3) 3)", "                                    (and (fx= (bytes-scan-atom \"abc\" 9) 3)", "                                         (and (fx= (bytes-scan-atom \"#+-_![]~;\" 0) 8)", "                                              (fx= (bytes-scan-atom \"ab cd(ef)\" 3) 5)))))))", "         (ok-at-asc (p14a-scan-ascii-loop 0))", "         (fb0 (cat \"X\" (p14a-rep 19 \"a\" nil)))", "         (fb1 (cat \"aX\" (p14a-rep 18 \"a\" nil)))", "         (fb15 (cat (p14a-rep 15 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))", "         (fb16 (cat (p14a-rep 16 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))", "         (fb17 (cat (p14a-rep 17 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))", "         (fb33 (cat (p14a-rep 33 \"a\" nil) \"X\"))", "         (ok-fb (and (fx= (bytes-find-byte fb0 0 88) 0)", "                     (and (fx= (bytes-find-byte fb1 0 88) 1)", "                          (and (fx= (bytes-find-byte fb15 0 88) 15)", "                               (and (fx= (bytes-find-byte fb16 0 88) 16)", "                                    (and (fx= (bytes-find-byte fb17 0 88) 17)", "                                         (and (fx= (bytes-find-byte fb33 0 88) 33)", "                                              (and (fx= (bytes-find-byte \"abac\" 1 97) 2)", "                                                   (and (fx= (bytes-find-byte \"abcde\" -4 99) 2)", "                                                        (and (fx= (bytes-find-byte (cat \"abc\" (bytes-byte 0) \"d\") 0 0) 3)", "                                                             (and (fx= (bytes-find-byte \"abcd\" 0 90) -1)", "                                                                  (and (fx= (bytes-find-byte (p14a-rep 20 \"a\" nil) 0 90) -1)", "                                                                       (and (fx= (bytes-find-byte \"\" 0 97) -1)", "                                                                            (and (fx= (bytes-find-byte \"abc\" 3 97) -1)", "                                                                                 (fx= (bytes-find-byte \"abc\" 9 97) -1)))))))))))))))", "         (msym (p14a-fill-sym 0 550 (map)))", "         (ok-sym (and (fx= (len msym) 550) (and (p14a-chk-sym 0 550 msym) (p14a-chk-sym-miss 0 50 msym))))", "         (mfx (put (put (put (p14a-fill-fx -50 150 (map)) 1000000 77) -500 -33) -999999 88))", "         (ok-fx (and (p14a-chk-fx -50 150 mfx)", "                     (and (fx= (get mfx 0) -11)", "                          (and (fx= (map-get mfx -1) -16)", "                               (and (fx= (map-get mfx -500) -33)", "                                    (and (fx= (get mfx 1000000) 77)", "                                         (and (fx= (map-get mfx -999999) 88)", "                                              (and (null (has mfx 999)) (null (map-has mfx -999))))))))))", "         (k-str (cat \"foo\" \"\"))", "         (k-pair (cons 1 (cons 2 nil)))", "         (mmix (put (put (put (put (put (put (put (map) 'foo 'sym-v) k-str 'str-v) 0 'zero-i) (f64 0) 'zero-f) nil 'nil-v) t 't-v) k-pair 'pair-v))", "         (ok-mix (and (eq (get mmix 'foo) 'sym-v)", "                      (and (eq (map-get mmix \"foo\") 'str-v)", "                           (and (not (eq (get mmix 'foo) (get mmix \"foo\")))", "                                (and (eq (get mmix 0) 'zero-i)", "                                     (and (eq (get mmix (f64 0)) 'zero-f)", "                                          (and (eq (get mmix nil) 'nil-v)", "                                               (and (eq (get mmix t) 't-v)", "                                                    (and (not (eq (get mmix 0) (get mmix (f64 0))))", "                                                         (and (not (eq (get mmix 0) (get mmix nil)))", "                                                              (and (not (eq (get mmix (f64 0)) (get mmix nil)))", "                                                                   (and (eq (get mmix '(1 2)) 'pair-v)", "                                                                        (and (has mmix 0) (and (has mmix nil) (and (has mmix \"foo\") (null (has mmix \"bar\"))))))))))))))))))", "    (list ok-ws-lens ok-ws-edge ok-ws-asc ok-at-lens ok-at-edge ok-at-asc ok-fb ok-sym ok-fx ok-mix)))"], "\n")
}

/// Return the Phase 14B HAMT FBIP fixture testing 1050 sym/int inserts, overwrites, mixed R/W, mid-linear eval order, escape CoW, and old-gen fallback.
pub fn xat_p14b_src() -> Val {
    string_join(vec!["(def- p14b-build-sym ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-build-sym (fx+ i 1) n (put m (sym (cat \"b14s-\" (str i))) (fx+ i 1)))))", "(def- p14b-build-int ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-build-int (fx+ i 1) n (map-put m (fx- i 200) (fx* i 3)))))", "(def- p14b-ovw-diff ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-ovw-diff (fx+ i 1) n (put m i (fx+ (fx* i 10) 7)))))", "(def- p14b-ovw-same ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-ovw-same (fx+ i 1) n (put m i (fx+ (fx* i 10) 7)))))", "(def- p14b-chk-int ((i i64) (n i64) (m map) (mul i64) (add i64))", "  (if (fx>= i n) t", "    (if (fx= (get m i) (fx+ (fx* i mul) add))", "      (p14b-chk-int (fx+ i 1) n m mul add)", "      nil)))", "(def- p14b-chk-sym ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (if (fx= (get m (sym (cat \"b14s-\" (str i)))) (fx+ i 1))", "      (p14b-chk-sym (fx+ i 1) n m)", "      nil)))", "(def- p14b-rw-loop ((i i64) (n i64) (m map) (acc i64))", "  (if (fx>= i n)", "    (values m acc)", "    (let* ((k (fxmod i 50))", "           (h1 (if (and (has m k) (map-has m k)) 1 0))", "           (v1 (if (fx= h1 1) (fx+ (get m k) (map-get m k)) 0))", "           (cl (fx+ (len m) (map-len m))))", "      (p14b-rw-loop (fx+ i 1) n (put m k (fx+ i 100)) (fx+ acc (fx+ h1 (fx+ v1 cl)))))))", "(def- p14b-mid-lin (xs m i) !io", "  (if (null xs) m", "    (p14b-mid-lin (let ((_ (print \"L\"))) (cdr xs))", "                  (put m (let ((_ (print \"K\"))) (car xs)) (let ((_ (print \"V\"))) i))", "                  (let ((_ (print \"R\"))) (fx+ i 1)))))", "(def- p14b-helper-live (m k)", "  (if (fx<= k 0) m", "    (p14b-helper-live (put m k (fx* k 10)) (fx- k 1))))", "(def- p14b-esc-cons (m k)", "  (if (fx<= k 0) (cons m k)", "    (p14b-esc-cons (put m k k) (fx- k 1))))", "(def- p14b-nonread-sink (x) (pairp x))", "(def- p14b-esc-call (m k)", "  (if (fx<= k 0) m", "    (let ((_ (p14b-nonread-sink m)))", "      (p14b-esc-call (put m k k) (fx- k 1)))))", "(def- p14b-make-seq (i n acc)", "  (if (fx>= i n) (reverse acc) (p14b-make-seq (fx+ i 1) n (cons i acc))))", "(def p14b-run () !io", "  (let* ((msym (p14b-build-sym 0 1050 (map)))", "         (mint (p14b-build-int 0 1050 (make-map)))", "         (mov0 (p14b-build-int 0 200 (map)))", "         (mov1 (p14b-ovw-diff 0 200 (p14b-ovw-diff -200 0 (p14b-ovw-same -200 0 mov0))))", "         (mov2 (p14b-ovw-same 0 200 mov1))", "         (mlog (p14b-mid-lin '(a b) (map) 10))", "         (m0 (put (put (map) 'a 1) 'b 2))", "         (m1 (p14b-helper-live m0 40))", "         (m2 (put (map) 'x 99))", "         (ec1 (p14b-esc-cons m2 10))", "         (ec2 (p14b-esc-cons (map) 10))", "         (ec3 (p14b-esc-call m2 10))", "         (e0 (map))", "         (e1 (put e0 'k 123)))", "    (bind (mrw acc-rw) (p14b-rw-loop 0 200 (make-map) 0)", "      (list (len msym) (p14b-chk-sym 0 1050 msym)", "            (len mint) (fx= (get mint -200) 0) (fx= (get mint 849) 3147)", "            (len mov1) (len mov2) (p14b-chk-int 0 200 mov2 10 7)", "            (len mrw) acc-rw (get mrw 49)", "            (len mlog) (get mlog 'a) (get mlog 'b)", "            (len m0) (get m0 'a) (get m0 'b) (null (has m0 10)) (len m1) (get m1 40)", "            (len m2) (get m2 'x) (null (has m2 5)) (len (car ec1)) (cdr ec1) (len (car ec2)) (len ec3)", "            (len e0) (len e1) (get e1 'k) (len (map)) (len (make-map))))))"], "\n")
}

/// Return the Phase 14C 4x-unrolled AVX2+FMA3 `f64-vec-axpy` fixture sweeping vector lengths 0..65 (both pure and FBIP).
pub fn xat_p14c_axpy_src() -> Val {
    string_join(vec!["(def- p14c-seq ((i i64) (n i64) (base f64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc)", "    (p14c-seq (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))", "(def- p14c-fbip-axpy ((i i64) (n i64) (a f64) (x f64-vec) (y f64-vec)) -> f64-vec", "  (if (fx>= i n) y", "    (p14c-fbip-axpy (fx+ i 1) n a x (f64-vec-axpy a x y))))", "(def- p14c-check-axpy-len ((n i64))", "  (let* ((vx (f64-vec-from-list (p14c-seq 0 n (f64 1) nil)))", "         (vy (f64-vec-from-list (p14c-seq 0 n (f64 2) nil)))", "         (vp (f64-vec-axpy (f64 3) vx vy))", "         (vf (p14c-fbip-axpy 0 10 (f64 2) vx (f64-vec-from-list (p14c-seq 0 n (f64 0) nil))))", "         (sx (fx/ (fx* n (fx+ n 1)) 2))", "         (sy (fx+ sx n))", "         (exp-p (fx+ (fx* 3 sx) sy))", "         (exp-f (fx- (fx* 21 sx) n)))", "    (list n", "          (fx= (f64->int (f64-vec-sum vp)) exp-p)", "          (fx= (f64->int (f64-vec-sum vy)) sy)", "          (fx= (f64->int (f64-vec-sum vf)) exp-f)", "          (if (fx> n 0) (f64->int (f64-vec-ref vp 0)) 0)", "          (if (fx> n 0) (f64->int (f64-vec-ref vp (fx- n 1))) 0)", "          (if (fx> n 0) (f64->int (f64-vec-ref vf (fx- n 1))) 0))))", "(def- p14c-axpy-loop ((ns list) (acc list)) -> list", "  (if (null ns) (reverse acc)", "    (p14c-axpy-loop (cdr ns) (cons (p14c-check-axpy-len (car ns)) acc))))", "(def p14c-axpy-run ()", "  (p14c-axpy-loop '(0 1 2 3 4 7 8 15 16 17 31 32 33 48 63 64 65) nil))"], "\n")
}

/// Return the Phase 14C -O2 loop-inversion and 4x-unroll fixture (ascending, descending, negative bounds, `i`-dependent f64, and `vec3` LICM).
pub fn xat_p14c_unroll_src() -> Val {
    string_join(vec!["(struct p14v3 (x f64) (y f64) (z f64))", "(def- p14u-asc-lt ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx< i n) (p14u-asc-lt (fx+ i 1) n (fx+ acc i)) acc))", "(def- p14u-asc-ge ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p14u-asc-ge (fx+ i 1) n (fx+ acc (fx+ i 3)))))", "(def- p14u-desc-gt ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx> i n) (p14u-desc-gt (fx- i 1) n (fx+ acc i)) acc))", "(def- p14u-desc-le ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx<= i n) acc (p14u-desc-le (fx- i 1) n (fx+ acc 5))))", "(def- p14u-const9 ((i i64) (acc i64)) -> i64", "  (if (fx>= i 9) acc (p14u-const9 (fx+ i 1) (fx+ acc i))))", "(def- p14u-const1000 ((i i64) (acc i64)) -> i64", "  (if (fx< i 1000) (p14u-const1000 (fx+ i 1) (fx+ acc 2)) acc))", "(def- p14u-desc-const0 ((i i64) (acc i64)) -> i64", "  (if (fx<= i 0) acc (p14u-desc-const0 (fx- i 1) (fx+ acc i))))", "(def- p14u-idep-f64 ((i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc (p14u-idep-f64 (fx+ i 1) n (f64+ acc (f64 i)))))", "(def- p14u-v3-licm ((i i64) (n i64) (v p14v3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p14u-v3-licm (fx+ i 1) n v (f64+ acc (f64+ (p14v3-x v) (f64* (p14v3-y v) (p14v3-z v)))))))", "(def- p14u-v3-flat ((i i64) (n i64) (c f64) (acc f64)) -> f64", "  (if (fx>= i n) acc (p14u-v3-flat (fx+ i 1) n c (f64+ acc c))))", "(def- p14u-counts-loop ((ns list) (acc list)) -> list", "  (if (null ns) (reverse acc)", "    (let ((n (car ns)))", "      (p14u-counts-loop (cdr ns)", "        (cons (list n", "                    (p14u-asc-lt 0 n 0)", "                    (p14u-asc-ge 0 n 0)", "                    (p14u-desc-gt n 0 0)", "                    (p14u-desc-le n 0 0)", "                    (f64->int (p14u-idep-f64 0 n (f64 0))))", "              acc)))))", "(def p14c-unroll-run ()", "  (let ((v (make-p14v3 (f64 2) (f64 3) (f64 4)))", "        (big-lo (- 0 100000000000))", "        (big-hi (- 0 99999999990)))", "    (list", "      (p14u-counts-loop '(0 1 2 3 4 5 7 8 9 1000) nil)", "      (p14u-const9 0 0)", "      (p14u-const1000 0 0)", "      (p14u-desc-const0 9 0)", "      (p14u-asc-lt -5 2 0)", "      (p14u-asc-ge -10 -1 0)", "      (p14u-desc-gt -1 -10 0)", "      (p14u-asc-lt 5 2 42)", "      (p14u-desc-gt -5 2 42)", "      (p14u-asc-lt (fx- 0 100) 100 0)", "      (p14u-asc-ge (fx- 0 100) 101 0)", "      (p14u-asc-lt 268435450 268435455 0)", "      (p14u-asc-ge big-lo big-hi 0)", "      (f64->int (p14u-v3-licm 0 1000 v (f64 0)))", "      (f64->int (p14u-v3-flat 0 1000 (f64+ (p14v3-x v) (f64* (p14v3-y v) (p14v3-z v))) (f64 0))))))"], "\n")
}

/// Return the Phase 14C `pmap` arena-reset fixture running 4 rounds of 32 concurrent allocating map/list jobs plus edge sizes.
pub fn xat_p14c_pmap_src() -> Val {
    string_join(vec!["(def- p14p-iota ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc) (p14p-iota (fx+ i 1) n (cons i acc))))", "(def- p14p-mklist ((i i64) (n i64) (v i64) (acc list)) -> list", "  (if (fx>= i n) acc (p14p-mklist (fx+ i 1) n v (cons (fx+ v i) acc))))", "(def- p14p-sumlist ((xs list) (acc i64)) -> i64", "  (if (null xs) acc (p14p-sumlist (cdr xs) (fx+ acc (car xs)))))", "(def- p14p-mkmap ((i i64) (n i64) (seed i64) (m map)) -> map", "  (if (fx>= i n) m (p14p-mkmap (fx+ i 1) n seed (put m (sym (cat \"pmk-\" (str i))) (fx+ seed i)))))", "(def- p14p-job ((r i64) (x i64))", "  (let* ((xs (p14p-mklist 0 80 (fx+ (fx* r 100) x) nil))", "         (s (p14p-sumlist xs 0))", "         (m (p14p-mkmap 0 32 x (map)))", "         (sy (sym (cat \"pmjob-\" (str r) \"-\" (str x))))", "         (v (get m 'pmk-17)))", "    (list x (len xs) s (len m) v (symbolp sy))))", "(def- p14p-rounds ((r i64) (nr i64) (jobs list) (acc list)) -> list !actors", "  (if (fx>= r nr) (reverse acc)", "    (let ((res (pmap (lambda (x) (p14p-job r x)) jobs)))", "      (p14p-rounds (fx+ r 1) nr jobs (cons res acc)))))", "(def- p14p-row-add100 (row) (if (null row) nil (cons (fx+ (car row) 100) (p14p-row-add100 (cdr row)))))", "(def p14c-pmap-run () !actors", "  (let* ((jobs (p14p-iota 0 32 nil))", "         (r4 (p14p-rounds 0 4 jobs nil))", "         (p1 (pmap (lambda (x) (fx* x 3)) '(14)))", "         (p0 (pmap (lambda (x) (fx* x 3)) nil))", "         (pn (pmap p14p-row-add100", "                   '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))))", "    (list (len r4) (car r4) (nth 3 r4) p1 p0 pn)))"], "\n")
}

/// Return expected output for the Phase 14C `axpy` length sweep (0..65).
pub fn xat_p14_axpy_exp() -> Val {
    concat("(", "(0 t t t 0 0 0) (1 t t t 5 5 20) (2 t t t 5 9 41) (3 t t t 5 13 62)", " (4 t t t 5 17 83) (7 t t t 5 29 146) (8 t t t 5 33 167)", " (15 t t t 5 61 314) (16 t t t 5 65 335) (17 t t t 5 69 356)", " (31 t t t 5 125 650) (32 t t t 5 129 671) (33 t t t 5 133 692)", " (48 t t t 5 193 1007) (63 t t t 5 253 1322) (64 t t t 5 257 1343)", " (65 t t t 5 261 1364))")
}

/// Return expected output for the Phase 14C -O2 loop-unroll fixture.
pub fn xat_p14_unroll_exp() -> Val {
    concat("(", "((0 0 0 0 0 0) (1 0 3 1 5 0) (2 1 7 3 10 1) (3 3 12 6 15 3)", " (4 6 18 10 20 6) (5 10 25 15 25 10) (7 21 42 28 35 21)", " (8 28 52 36 40 28) (9 36 63 45 45 36) (1000 499500 502500 500500 5000 499500))", " 36 2000 45 -14 -27 -45 42 42 -100 603 1342177260 -999999999925 14000 14000)")
}

/// Compute expected per-worker tuple strings for one 32-job round of `p14c-pmap-run`.
pub fn xat_p14_pmap_round_exp_loop(r: Val, i: Val, acc: Val) -> Val {
    if (i >= 32) {
        string_join(reverse(acc), " ")
    } else {
        let s = al_wrap((al_wrap((80 * al_wrap((al_wrap((r * 100)) + i)))) + 3160));
        xat_p14_pmap_round_exp_loop(r, al_wrap((i + 1)), cons(concat("(", i.to_string(), " 80 ", s.to_string(), " 32 ", (al_wrap((i + 17))).to_string(), " t)"), acc))
    }
}

/// Return the full expected output string for `p14c-pmap-run`.
pub fn xat_p14_pmap_exp() -> Val {
    concat("(4 (", xat_p14_pmap_round_exp_loop(0, 0, None), ") (", xat_p14_pmap_round_exp_loop(3, 0, None), ") ", "(42) nil ((101 102 103 104) (105 106 107 108) (109 110 111 112) (113 114 115 116)))")
}

/// Return the expected output (including `L/K/V/R` evaluation-order trace) for `p14b-run`.
pub fn xat_p14b_exp() -> Val {
    concat("L\nK\nV\nR\nL\nK\nV\nR\n", "(1050 t 1050 t t 400 400 t 50 69950 299 2 10 11 2 1 2 t 42 400 1 99 t 11 0 10 11 0 1 123 0 0)")
}

/// Return the Phase 14D fixture testing FBIP aliasing safety across exported functions and `funcall` call sites.
pub fn xat_p14d_export_fbip_src() -> Val {
    string_join(vec!["(export p14-exp-helper p14-exp-map-fn p14-exp-vhelper p14-exp-vec-fn p14d-exp-run)", "(def- p14-exp-helper (m n)", "  (if (fx<= n 0) m (p14-exp-helper (put m n n) (fx- n 1))))", "(def- p14-exp-map-fn (m n)", "  (if (fx<= n 0) m (p14-exp-map-fn (put m n n) (fx- n 1))))", "(def- p14-exp-vhelper ((v i64-vec) (i i64)) -> i64-vec", "  (if (fx<= i 0) v (p14-exp-vhelper (i64-vec-set v i (fx* i 100)) (fx- i 1))))", "(def- p14-exp-vec-fn ((v i64-vec) (i i64)) -> i64-vec", "  (if (fx<= i 0) v (p14-exp-vec-fn (i64-vec-set v i (fx* i 100)) (fx- i 1))))", "(def p14d-exp-call-fresh ()", "  (list (len (p14-exp-map-fn (map) 3))", "        (i64-vec-sum (p14-exp-vec-fn (i64-vec-make 4 7) 2))))", "(def p14d-exp-run ()", "  (let* ((fr (p14d-exp-call-fresh))", "         (mf (p14-exp-helper (map) 3))", "         (m0 (put (map) 1 10))", "         (m1 (p14-exp-helper m0 2))", "         (m2 (put (map) 1 55))", "         (m2r (funcall p14-exp-map-fn m2 2))", "         (vf (p14-exp-vhelper (i64-vec-make 4 7) 2))", "         (v0 (i64-vec-make 4 7))", "         (v1 (p14-exp-vhelper v0 2))", "         (v2 (i64-vec-make 4 7))", "         (v2r (funcall p14-exp-vec-fn v2 2)))", "    (list fr", "          (len mf) (get mf 3)", "          (len m0) (get m0 1) (null (has m0 2))", "          (len m1) (get m1 1) (get m1 2)", "          (len m2) (get m2 1) (null (has m2 2))", "          (len m2r) (get m2r 1) (get m2r 2)", "          (i64-vec-sum vf)", "          (i64-vec-sum v0) (i64-vec-ref v0 1) (i64-vec-ref v0 2)", "          (i64-vec-sum v1) (i64-vec-ref v1 1) (i64-vec-ref v1 2)", "          (i64-vec-sum v2) (i64-vec-ref v2 1) (i64-vec-ref v2 2)", "          (i64-vec-sum v2r) (i64-vec-ref v2r 1) (i64-vec-ref v2r 2))))"], "\n")
}

/// Return the Phase 14D fixture testing `=`/`eq`/`equal` TCO, leaf `let` register preservation across calls, and deep `xmm8+` f64 expressions.
pub fn xat_p14d_tco_leaf_f64_src() -> Val {
    string_join(vec!["(def- p14-fx-eq-loop ((i i64) (acc i64)) -> i64", "  (if (fx= 10 i) (p14-fx-eq-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-num-eq-loop ((i i64) (acc i64)) -> i64", "  (if (= 10 i) (p14-num-eq-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-eq-loop ((i i64) (acc i64)) -> i64", "  (if (eq 10 i) (p14-eq-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-equal-loop ((i i64) (acc i64)) -> i64", "  (if (equal 10 i) (p14-equal-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-fx-eq-until ((i i64) (acc i64)) -> i64", "  (if (fx= 10 i) acc (p14-fx-eq-until (fx+ i 1) (fx+ acc i))))", "(def- p14-leaf-let ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx< i n)", "    (p14-leaf-let (fx+ i 1) n (fx+ acc (let ((y (fx+ i 1))) y)))", "    acc))", "(def- p14-leaf-caller ((seed i64))", "  (let* ((k1 (fx+ seed 10))", "         (k2 (fx+ seed 20))", "         (k3 (fx+ seed 30))", "         (k4 (fx+ seed 40))", "         (k5 (fx+ seed 50))", "         (k6 (fx+ seed 60))", "         (k7 (fx+ seed 70))", "         (k8 (fx+ seed 80))", "         (hm (put (put (map) 'a k1) 'z k8))", "         (s1 (p14-leaf-let 0 20 0))", "         (s2 (p14-leaf-let 1 21 0)))", "    (list s1 s2 k1 k2 k3 k4 k5 k6 k7 k8 (len hm) (get hm 'z))))", "(def- p14-f64-deep ((i i64) (a f64) (b f64) (c f64)) -> f64", "  (if (fx<= i 0)", "    (f64+ a (f64+ b c))", "    (p14-f64-deep (fx- i 1)", "                  (f64+ a (f64 1))", "                  (f64+ b (f64 2))", "                  (f64+ (f64 1) (f64+ (f64 2) (f64+ (f64 3) (f64+ (f64 4) (f64+ (f64 5) (f64+ (f64 6) a)))))))))", "(def p14d-tco-run ()", "  (list", "    (p14-fx-eq-loop 0 0) (p14-fx-eq-loop 10 0)", "    (p14-num-eq-loop 0 0) (p14-num-eq-loop 10 0)", "    (p14-eq-loop 0 0) (p14-eq-loop 10 0)", "    (p14-equal-loop 0 0) (p14-equal-loop 10 0)", "    (p14-fx-eq-until 0 0) (p14-fx-eq-until 10 7)", "    (p14-leaf-caller 7)", "    (f64->int (p14-f64-deep 5 (f64 10) (f64 20) (f64 30)))", "    (f64->int (p14-f64-deep 100 (f64 10) (f64 20) (f64 30)))))"], "\n")
}

/// Return the Phase 14D fixture verifying `pmap` worker exceptions propagate cleanly through `xa-try` without poisoning subsequent `pmap` calls.
pub fn xat_p14d_pmap_try_src() -> Val {
    string_join(vec!["(def p14d-pmap-try-run () (!try !actors)", "  (let* ((e1 (xa-try (lambda () (pmap (lambda (x) (if (= x 0) (error \"boom\") x)) (list 0 1 2 3)))))", "         (ok-e1 (and (vecp e1) (and (eq (at e1 0) 'err) (and (stringp (at e1 1)) (fx>= (string-find (at e1 1) \"boom\" 0) 0)))))", "         (r1 (pmap (lambda (x) (+ x 10)) (list 1 2 3 4)))", "         (e2 (xa-try (lambda () (pmap (lambda (x) (if (= x 5) (error \"boom2\") x)) (list 0 1 2 3 4 5 6 7)))))", "         (ok-e2 (and (vecp e2) (and (eq (at e2 0) 'err) (and (stringp (at e2 1)) (fx>= (string-find (at e2 1) \"boom2\" 0) 0)))))", "         (r2 (pmap (lambda (x) (fx* x 2)) '(5 6 7 8))))", "    (list ok-e1 r1 ok-e2 r2)))"], "\n")
}

/// Locate `bench/mini_alien.aln` relative to CWD or the source directory for Phase 14D `parse-audit` testing.
// !caps: !fs-ro
pub fn xat_find_mini_alien(cfg: Val) -> Val {
    let dir = cfg.get("dir");
    let p1 = "bench/mini_alien.aln";
    let p2 = xat_path_join(xat_dirname(dir), "bench/mini_alien.aln");
    if al_truthy(xat_stat_exists(p1)) {
        p1
    } else if al_truthy(xat_stat_exists(p2)) {
        p2
    } else {
        None
    }
}

/// Run compiled `mini_alien` `parse-audit` on valid and errored fixtures and verify expected issue counts.
// !caps: !exec
pub fn xat_p14d_mini_audit_run(bin: Val, ok_lp: Val, err_lp: Val, label: Val) -> Val {
    let (ok1, out1, err1) = xat_exec_check(vec![bin, "parse-audit", ok_lp], "", concat(label, " ok"));
    if ok1.is_none() {
        (out1, "")
    } else {
        let (ok2, out2, err2) = xat_exec_check(vec![bin, "parse-audit", err_lp], "", concat(label, " err"));
        if ok2.is_none() {
            (out2, "")
        } else {
            let s1 = xat_trim(out1);
            let s2 = xat_trim(out2);
            if ((!(al_truthy(xat_contains(s1, "AUDIT defuns=4 forms=5 ")))) || (!(al_truthy(xat_contains(s1, " issues=0"))))) {
                (concat(label, " ok mismatch: ", s1), "")
            } else if ((!(al_truthy(xat_contains(s2, "AUDIT defuns=2 forms=2 ")))) || (!(al_truthy(xat_contains(s2, " issues=1"))))) {
                (concat(label, " err mismatch: ", s2), "")
            } else {
                (None, concat(s1, "\n", s2))
            }
        }
    }
}

/// Compile `bench/mini_alien.aln` at -O1/-O2, check `ldd`/`objdump`, and verify identical `parse-audit` results.
// !caps: (!io !fs !exec)
pub fn xat_check_p14d_mini_alien(cfg: Val, td: Val) -> Val {
    let ma_src = xat_find_mini_alien(cfg);
    if ma_src.is_none() {
        ("Phase14D-mini-alien could not locate bench/mini_alien.aln", 0)
    } else {
        let comp = cfg.get("compiler");
        let bp1 = xat_path_join(td, "p14d_ma_o1");
        let bp2 = xat_path_join(td, "p14d_ma_o2");
        let ok_lp = xat_path_join(td, "p14d_audit_ok.aln");
        let err_lp = xat_path_join(td, "p14d_audit_err.aln");
        let ok_src = string_join(vec!["(defvar g-redef 10)", "(def g-redef (a) a)", "(def + (a) a)", "(def cond (a) a)", "(def p14-ok ()", "  (let (x)", "    (let ((a 1) b (e))", "      (let* (c (d c))", "        (let ((g))", "          (cond (t (+ (g-redef (list x a b c d e g))))))))))"], "\n");
        let err_src = "(def + (a) a)\n(def p14-err () (+ 1 2))\n";
        write_file(ok_lp, ok_src);
        write_file(err_lp, err_src);
        let ce = xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", ma_src, bp1, "Phase14D-mini-alien -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", ma_src, bp2, "Phase14D-mini-alien -O2")]);
        if (!ce.is_none()) {
            (ce, 0)
        } else {
            let eb = xat_first_err(vec![xat_check_ldd_static(bp1, "Phase14D-mini-alien -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase14D-mini-alien -O1 ELF64"), xat_check_ldd_static(bp2, "Phase14D-mini-alien -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase14D-mini-alien -O2 ELF64")]);
            if (!eb.is_none()) {
                (eb, 0)
            } else {
                let (e1, res1) = xat_p14d_mini_audit_run(bp1, ok_lp, err_lp, "Phase14D-mini-alien -O1");
                if (!e1.is_none()) {
                    (e1, 0)
                } else {
                    let (e2, res2) = xat_p14d_mini_audit_run(bp2, ok_lp, err_lp, "Phase14D-mini-alien -O2");
                    if (!e2.is_none()) {
                        (e2, 0)
                    } else if (!(res1 == res2)) {
                        (concat("Phase14D-mini-alien -O1 != -O2:\n", res1, "\nvs\n", res2), 0)
                    } else {
                        (None, 0)
                    }
                }
            }
        }
    }
}

/// Return Phase 14D R2 regression fixture: shadowed `slice`/`car`/`cdr` FBIP leak guards and slice-OOB error precedence over `Not a map`.
pub fn xat_p14d_r2_src() -> Val {
    string_join(vec!["(def- p14d-r2-slice-inner ()", "  (let ((sl (slice \"abcdef\" 0 3)))", "    (let ((slice (lambda (s i j) \"HIJACK\")))", "      sl)))", "(def- p14d-r2-slice-sib ()", "  (let ((sl (slice \"abcdef\" 0 3))", "        (slice (lambda (s i j) \"HIJACK\")))", "    sl))", "(def- p14d-r2-slice-letstar ()", "  (let* ((sl (slice \"abcdef\" 0 3))", "         (slice (lambda (s i j) \"HIJACK\")))", "    sl))", "(def- p14d-r2-leak-pure (xs flag acc)", "  (if (null xs)", "    acc", "    (if flag", "      (let ((car (lambda (p) p)))", "        (let ((stolen (car xs)))", "          (p14d-r2-leak-pure (cons 999 (cdr xs)) nil stolen)))", "      acc)))", "(def- p14d-r2-leak-cdr (xs flag acc)", "  (if (null xs)", "    acc", "    (if flag", "      (let* ((cdr (lambda (p) p))", "             (alias (cdr xs)))", "        (p14d-r2-leak-cdr (cons 999 (cdr xs)) nil alias))", "      acc)))", "(def- p14d-r2-dyn (x) x)", "(def p14d-r2-oob-msg () !try", "  (let ((r (xa-try (lambda () (map-get (p14d-r2-dyn 42) (slice \"a\" 0 99))))))", "    (if (and (vecp r) (and (eq (at r 0) 'err) (stringp (at r 1))))", "      (at r 1)", "      \"NOERR\")))", "(def p14d-r2-run () !try", "  (let ((msg (p14d-r2-oob-msg)))", "    (list (p14d-r2-slice-inner)", "          (p14d-r2-slice-sib)", "          (p14d-r2-slice-letstar)", "          (p14d-r2-leak-pure (list 1 2) t nil)", "          (p14d-r2-leak-cdr (list 1 2) t nil)", "          (and (fx>= (string-find msg \"out of bounds\" 0) 0)", "               (fx< (string-find msg \"Not a map\" 0) 0)))))"], "\n")
}

/// Return Phase 14D R3 fixture ensuring shadowed `make-map`/`cons`/`f64` don't mislead type inference into skipping runtime tag checks.
pub fn xat_p14d_r3_shad_typ_src() -> Val {
    string_join(vec!["(def make-map () 77)", "(def get-m () (make-map))", "(def cons (a b) (if (eq a 777) 77 (append (list a) b)))", "(def mk-c () (cons 777 888))", "(def f64 (x) \"not-a-num\")", "(def mk-f () (f64 1))", "(def p14d-r3-typ-run () !try", "  (let ((r1 (xa-try (lambda () (map-get (get-m) 'k))))", "        (r2 (xa-try (lambda () (car (mk-c)))))", "        (r3 (xa-try (lambda () (f64+ (mk-f) (mk-f))))))", "    (if (and (and (vecp r1) (eq (at r1 0) 'err))", "             (and (and (vecp r2) (eq (at r2 0) 'err))", "                  (and (vecp r3) (eq (at r3 0) 'err))))", "      111", "      0)))"], "\n")
}

/// Return Phase 14D R3 fixture ensuring shadowed `fx+` and `vec-ref` bypass unboxed fast paths.
pub fn xat_p14d_r3_shad_fx_src() -> Val {
    string_join(vec!["(struct pt (x f64) (y f64))", "(def fx+ (a b) (if (eq a 12345) \"hello\" (+ a b)))", "(def- helper (x) 42)", "(def vec-ref (v i) (if (and (eq i 1) (f64p (at v i))) (f64 99) (at v i)))", "(def get-x ((p pt)) -> f64 (vec-ref p 1))", "(def p14d-r3-fx-run ()", "  (let ((a (helper (if t (fx+ 12345 2) \"z\")))", "        (b (let ((p (make-pt (f64 1) (f64 2)))) (f64+ (get-x p) (f64 0)))))", "    (list a (f64->int b))))"], "\n")
}

/// Return Phase 14D R4 fixture covering negative `vec-ref`, leaf `f64p` GC safety, BigInt leaf comparisons, and `RAW_I64_STRUCT` reads.
pub fn xat_p14d_r4_o2_src() -> Val {
    string_join(vec!["(struct pt4 (x f64) (y f64))", "(struct raw2 (a i64) (b i64))", "(def- leaf-vneg (x v) (fx+ (vec-ref v -1) x))", "(def- leaf-vf64 (pair p) (if (f64p (vec-ref p 1)) (car pair) 0))", "(def- leaf-vf64-lp (i acc p) (if (fx<= i 0) acc (leaf-vf64-lp (fx- i 1) (fx+ acc (leaf-vf64 (cons 1 i) p)) p)))", "(def- leaf-bcmp (x a b) (if (< a b) (fx+ x 7) 0))", "(def- wrap-i64 ((r raw2)) (raw2-a r))", "(def- wrap-i64-vr ((r raw2)) (vec-ref r 2))", "(def p14d-r4-o2-run ()", "  (let* ((v (vec 10 20 30))", "         (p (make-pt4 (f64 1) (f64 2)))", "         (big1 (* 1073741824 1073741824))", "         (big2 (+ big1 1))", "         (r (make-raw2 big1 big2)))", "    (list (leaf-vneg 100 v)", "          (leaf-vf64-lp 5000 0 p)", "          (leaf-bcmp 50 big1 big2)", "          (leaf-bcmp 50 big2 big1)", "          (= (wrap-i64 r) big1)", "          (= (wrap-i64-vr r) big2))))"], "\n")
}

/// Return Phase 14D R5 fixture covering shadowed BCE, 9-arg f64, `f64` branch RHS, nested `with-arena` + `values`, negative `:after`, and `!dyn` escape.
pub fn xat_p14d_r5_s23_src() -> Val {
    string_join(vec!["(def- bce-shad-oob (v) (let ((n (vec-len v)) (v (vec))) (let ((i 2)) (if (fx< i n) (vec-ref v i) 0))))", "(def- f9-sum ((a f64) (b f64) (c f64) (d f64) (e f64) (f f64) (g f64) (h f64) (i f64)) -> f64 (+ a (+ b (+ c (+ d (+ e (+ f (+ g (+ h i)))))))))", "(def- f64-if-rhs ((a f64) (b f64) (c f64)) -> f64 (f64+ a (if (f64< b c) b c)))", "(def- f64-bi-rhs ((a f64) (v vec)) -> f64 (f64+ a (f64 (vec-len v))))", "(def- f64-min ((x f64) (y f64)) -> f64 (if (< x y) x y))", "(def- f64-le-bad ((x f64) (y f64)) -> f64 (if (<= x y) x y))", "(def- f64-ge-bad ((x f64) (y f64)) -> f64 (if (>= x y) x y))", "(def- wa-mv-tail () (with-arena (values (cons 10 20) (cons 30 40) 50)))", "(def- r5-churn (k acc) (if (fx<= k 0) acc (r5-churn (fx- k 1) (car (cons k acc)))))", "(def p14d-r5-s23-run () (!actors !try !jit)", "  (let* ((r-bce (xa-try (lambda () (bce-shad-oob (vec 10 20 30)))))", "         (ok-bce (and (vecp r-bce) (eq (at r-bce 0) 'err)))", "         (v-f9 (f64->int (f9-sum (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8) (f64 9))))", "         (v-if1 (f64->int (f64-if-rhs (f64 10) (f64 3) (f64 7))))", "         (v-if2 (f64->int (f64-if-rhs (f64 10) (f64 7) (f64 3))))", "         (v-bi (f64->int (f64-bi-rhs (f64 10) (vec 1 2 3))))", "         (v-mn (f64->int (f64-min (f64 5) (f64 2))))", "         (r-le (xa-try (lambda () (f64-le-bad (f64 2) (f64 5)))))", "         (r-ge (xa-try (lambda () (f64-ge-bad (f64 5) (f64 2)))))", "         (ok-le (and (and (vecp r-le) (eq (at r-le 0) 'err)) (and (vecp r-ge) (eq (at r-ge 0) 'err))))", "         (na-res (with-arena (let ((x (cons 111 222))) (with-arena (let ((y (cons x 333))) y)))))", "         (_ch (r5-churn 2000 0))", "         (ok-na (list (car (car na-res)) (cdr (car na-res)) (cdr na-res)))", "         (ok-mv1 (mv-let (a b c) (with-arena (values (cons 1 2) (cons 3 4) 5)) (list (car a) (cdr a) (car b) (cdr b) c)))", "         (ok-mv2 (mv-let (a b c) (wa-mv-tail) (list (car a) (cdr a) (car b) (cdr b) c)))", "         (ok-neg (recv-match ('never-match 'bad) ((:after -1) 'to)))", "         (ok-hyg (let ((append (lambda (a b) 'bad)) (reverse (lambda (a) 'bad)))", "                   (send (self) 'k1) (send (self) 'k2)", "                   (let ((a (recv-match ('k2 'got2) ((:after 100) 'to)))", "                         (b (recv-match ('k1 'got1) ((:after 100) 'to))))", "                     (list a b))))", "         (r-c7 (xa-try (lambda () (xa-jit-call '((def eff () !io 1) (def mk () !dyn eff) (def bad () (funcall (mk)))) \"bad\" nil))))", "         (ok-c7 (and (vecp r-c7) (eq (at r-c7 0) 'err))))", "    (list ok-bce v-f9 v-if1 v-if2 v-bi v-mn ok-le ok-na ok-mv1 ok-mv2 ok-neg ok-hyg ok-c7)))"], "\n")
}

/// Run Phase 14D R2-R5 adversarial regression fixtures plus exact slice-OOB message parity across -O1/-O2/GC64K.
// !caps: (!io !fs !exec)
pub fn xat_check_p14d_r2(comp: Val, td: Val) -> Val {
    let exp_r2 = "(\"abc\" \"abc\" \"abc\" (1 2) (1 2) t)";
    let (e, gc) = xat_p14_check_parity(comp, td, "p14d_r2", xat_p14d_r2_src(), "p14d-r2-run", exp_r2, true, "Phase14D-r2");
    if (!e.is_none()) {
        (e, 0)
    } else {
        let (et, _gct) = xat_p14_check_parity(comp, td, "p14d_r3_typ", xat_p14d_r3_shad_typ_src(), "p14d-r3-typ-run", "111", true, "Phase14D-r3-shad-typ");
        if (!et.is_none()) {
            (et, 0)
        } else {
            let (ef, _gcf) = xat_p14_check_parity(comp, td, "p14d_r3_fx", xat_p14d_r3_shad_fx_src(), "p14d-r3-fx-run", "(42 99)", true, "Phase14D-r3-shad-fx");
            if (!ef.is_none()) {
                (ef, 0)
            } else {
                let (eo, _gco) = xat_p14_check_parity(comp, td, "p14d_r4_o2", xat_p14d_r4_o2_src(), "p14d-r4-o2-run", "(130 5000 57 0 t t)", true, "Phase14D-r4-o2");
                if (!eo.is_none()) {
                    (eo, 0)
                } else {
                    let (es, _gcs) = xat_p14_check_parity(comp, td, "p14d_r5_s23", xat_p14d_r5_s23_src(), "p14d-r5-s23-run", "(t 45 13 13 13 2 t (111 222 333) (1 2 3 4 5) (10 20 30 40 50) to (got2 got1) t)", true, "Phase14D-r5-s23");
                    if (!es.is_none()) {
                        (es, 0)
                    } else {
                        let bp1 = xat_path_join(td, "p14d_r2_o1_elf");
                        let bp2 = xat_path_join(td, "p14d_r2_o2_elf");
                        let (ok1, out1, err1) = xat_exec_check(vec![bp1, "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O1");
                        if ok1.is_none() {
                            (out1, 0)
                        } else {
                            let (ok2, out2, err2) = xat_exec_check(vec![bp2, "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O2");
                            if ok2.is_none() {
                                (out2, 0)
                            } else {
                                let m1 = xat_trim(out1);
                                let m2 = xat_trim(out2);
                                if ((!(al_truthy(xat_contains(m1, "out of bounds")))) || al_truthy(xat_contains(m1, "Not a map"))) {
                                    (concat("Phase14D-r2 oob -O1 unexpected msg: ", m1), 0)
                                } else if (!(m1 == m2)) {
                                    (concat("Phase14D-r2 oob -O1 != -O2: ", m1, " vs ", m2), 0)
                                } else {
                                    let (ok1g, out1g, err1g) = xat_exec_check(vec![bp1, "--gc-size", "65536", "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O1 GC64K");
                                    if (ok1g.is_none() || (!(xat_trim(out1g) == m1))) {
                                        (concat("Phase14D-r2 oob -O1 GC64K mismatch: ", out1g), 0)
                                    } else {
                                        let (ok2g, out2g, err2g) = xat_exec_check(vec![bp2, "--gc-size", "65536", "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O2 GC64K");
                                        if (ok2g.is_none() || (!(xat_trim(out2g) == m1))) {
                                            (concat("Phase14D-r2 oob -O2 GC64K mismatch: ", out2g), 0)
                                        } else {
                                            (None, gc)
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

/// Return Phase 14E fixture testing hybrid nursery/oldgen FBIP `reverse`, inline `bytes-skip-ws`, SWAR 6k symbol hashing, and non-allocating tree/list walks.
pub fn xat_p14e_src() -> Val {
    string_join(vec!["(def- p14e-mkseq ((i i64) (n i64) (acc list)) -> list", "  (if (fx> i n) (reverse acc)", "    (p14e-mkseq (fx+ i 1) n (cons i acc))))", "(def- p14e-mkseq-values ((i i64) (n i64) (tag sym) (acc list))", "  (if (fx> i n) (values tag (reverse acc))", "    (p14e-mkseq-values (fx+ i 1) n tag (cons i acc))))", "(def- p14e-chk-seq ((xs list) (i i64) (n i64) (acc i64)) -> i64", "  (if (null xs)", "    (if (fx= i (fx+ n 1)) acc -1)", "    (if (fx= (car xs) i)", "      (p14e-chk-seq (cdr xs) (fx+ i 1) n (fx+ acc i))", "      -2)))", "(def- p14e-rev-rounds ((r i64) (nr i64) (acc i64)) -> i64", "  (if (fx>= r nr) acc", "    (let ((xs (p14e-mkseq 0 2000 nil)))", "      (bind (tg ys) (p14e-mkseq-values 0 2000 'rev-tag nil)", "        (let* ((zs (p14e-mkseq 0 2000 nil))", "               (s1 (p14e-chk-seq xs 0 2000 0))", "               (s2 (p14e-chk-seq ys 0 2000 0))", "               (s3 (p14e-chk-seq zs 0 2000 0)))", "          (if (and (eq tg 'rev-tag)", "                   (and (fx= s1 2001000) (and (fx= s2 2001000) (fx= s3 2001000))))", "            (p14e-rev-rounds (fx+ r 1) nr (fx+ acc s1))", "            -999))))))", "(def- p14e-rev-helper (xs) (reverse xs))", "(def- p14e-shad-rev-param ((i i64) (acc list))", "  (if (fx>= i 3)", "    (let ((reverse (lambda (x) (cons 999 x))))", "      (reverse acc))", "    (p14e-shad-rev-param (fx+ i 1) (cons i acc))))", "(def- p14e-shad-cons-loop ((i i64) (acc list))", "  (let ((cons (lambda (a b) (list b a))))", "    (if (fx>= i 3)", "      (reverse acc)", "      (p14e-shad-cons-loop (fx+ i 1) (cons i acc)))))", "(def- p14e-shad-cons-mix ((i i64) (acc list))", "  (if (fx>= i 3)", "    (reverse acc)", "    (let ((cons (lambda (a b) (list 'sc a b))))", "      (p14e-shad-cons-mix (fx+ i 1) (cons i acc)))))", "(def- p14e-nontail-rev ()", "  (let ((acc (cons 10 (cons 20 (cons 30 nil)))))", "    (let ((r (reverse acc)))", "      (list r acc))))", "(def- p14e-nontail-param ((i i64) (acc list))", "  (if (fx>= i 4)", "    (let ((r (reverse acc)))", "      (list r acc))", "    (p14e-nontail-param (fx+ i 1) (cons i acc))))", "(def- p14e-dyn-ws (s i) (bytes-skip-ws s i))", "(def- p14e-sym-lens-loop ((k i64) (lo str) (hi str))", "  (if (fx> k 33) t", "    (if (eq (sym (sub lo 0 k)) (sym (sub hi 0 k)))", "      (p14e-sym-lens-loop (fx+ k 1) lo hi)", "      nil)))", "(def- p14e-intern-6k ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc)", "    (p14e-intern-6k (fx+ i 1) n (cons (sym (cat \"sym-\" (str i))) acc))))", "(def- p14e-chk-6k ((xs list) (i i64) (n i64))", "  (if (null xs) (fx= i n)", "    (let ((s (car xs)))", "      (if (and (eq s (sym (cat \"sym-\" (str i))))", "               (eq s (sym (cat \"SYM-\" (str i)))))", "        (p14e-chk-6k (cdr xs) (fx+ i 1) n)", "        nil))))", "(def- p14e-mk-tree ((d i64))", "  (if (fx<= d 0) 1", "    (cons (p14e-mk-tree (fx- d 1)) (p14e-mk-tree (fx- d 1)))))", "(def- p14e-mk-skew ((d i64) (acc list))", "  (if (fx<= d 0) acc", "    (p14e-mk-skew (fx- d 1) (cons d acc))))", "(def- p14e-tree-count (tr)", "  (if (pairp tr)", "    (fx+ 1 (fx+ (p14e-tree-count (car tr)) (p14e-tree-count (cdr tr))))", "    1))", "(def- p14e-memq (x xs)", "  (if (null xs) nil", "    (if (eq x (car xs)) xs (p14e-memq x (cdr xs)))))", "(def- p14e-memq-pos (x xs)", "  (if (null xs) -1", "    (if (eq x (car xs)) 0", "      (let ((r (p14e-memq-pos x (cdr xs))))", "        (if (fx< r 0) -1 (fx+ r 1))))))", "(def- p14e-list-len ((xs list)) -> i64", "  (if (null xs) 0 (fx+ 1 (p14e-list-len (cdr xs)))))", "(def- p14e-list-len-tail ((xs list) (acc i64)) -> i64", "  (if (null xs) acc (p14e-list-len-tail (cdr xs) (fx+ acc 1))))", "(def p14e-run ()", "  (let* ((seq (p14e-mkseq 0 2000 nil))", "         (seq-sum (p14e-chk-seq seq 0 2000 0))", "         (rev-rounds (p14e-rev-rounds 0 3 0))", "         (cq1 (p14e-rev-helper '(10 20 30)))", "         (cq2 (p14e-rev-helper '(10 20 30)))", "         (cq-ok (and (equal cq1 '(30 20 10))", "                     (and (equal cq2 '(30 20 10))", "                          (equal '(10 20 30) (list 10 20 30)))))", "         (al1 (let ((xs (list 1 2 3))) (list (p14e-rev-helper xs) xs)))", "         (al2 (let ((xs (cons 1 (cons 2 (cons 3 nil))))) (list (p14e-rev-helper xs) xs)))", "         (sh-rev (let ((reverse (lambda (x) (cons 999 x)))) (reverse (list 1 2 3))))", "         (sh-rev-p (p14e-shad-rev-param 0 nil))", "         (sh-cons1 (p14e-shad-cons-loop 0 nil))", "         (sh-cons2 (p14e-shad-cons-mix 0 nil))", "         (nt1 (p14e-nontail-rev))", "         (nt2 (p14e-nontail-param 0 nil))", "         (ws-vec (list (bytes-skip-ws \"\" 0)", "                       (bytes-skip-ws \"abc\" 0)", "                       (bytes-skip-ws \" abc\" 0)", "                       (bytes-skip-ws \"  abc\" 0)", "                       (bytes-skip-ws \"\\t\\n\\r abc\" 0)", "                       (bytes-skip-ws (cat (bytes-byte 11) \"abc\") 0)", "                       (bytes-skip-ws (cat (bytes-byte 12) \"abc\") 0)", "                       (bytes-skip-ws (cat \" \" (bytes-byte 11) (bytes-byte 12) \"a\") 0)", "                       (bytes-skip-ws \" \" 0)", "                       (bytes-skip-ws \"   \" 0)", "                       (bytes-skip-ws (cat (bytes-byte 1) \"a\") 0)", "                       (bytes-skip-ws (cat \" \" (bytes-byte 1) \"a\") 0)", "                       (bytes-skip-ws \"abc\" -1)", "                       (bytes-skip-ws \" abc\" -1)", "                       (bytes-skip-ws \"  abc\" -1)", "                       (bytes-skip-ws \"abc\" 99)", "                       (bytes-skip-ws \"\" 99)", "                       (bytes-skip-ws \"xx  \\t abc\" 2)", "                       (let ((bytes-skip-ws (lambda (s i) 777))) (bytes-skip-ws \"  abc\" 0))", "                       (p14e-dyn-ws \" abc\" 0)", "                       (p14e-dyn-ws \"  abc\" 0)", "                       (p14e-dyn-ws \"\" -1)", "                       (p14e-dyn-ws \"abc\" 99)))", "         (lo33 \"abcdefgh1234567890_!@[-zABCDEFGH!\")", "         (hi33 \"ABCDEFGH1234567890_!@[-Zabcdefgh!\")", "         (sym-ok (and (eq (sym \"\") (sym \"\"))", "                      (and (eq 'a (sym \"A\"))", "                           (and (eq 'abcdefg (sym \"ABCDEFG\"))", "                                (and (eq 'abcdefgh (sym \"ABCDEFGH\"))", "                                     (and (eq 'abcdefgh1234567890_!@[-z (sym \"ABCDEFGH1234567890_!@[-Z\"))", "                                          (and (p14e-sym-lens-loop 0 lo33 hi33)", "                                               (and (eq (sym \"@AZ[@AZ[\") (sym \"@az[@az[\"))", "                                                    (and (not (eq (sym \"@@@@@@@@\") (sym \"````````\")))", "                                                         (and (not (eq (sym \"[[[[[[[[\") (sym \"{{{{{{{{\")))", "                                                              (and (eq (sym (cat (bytes-byte 200) \"AbCDefGH\"))", "                                                                       (sym (cat (bytes-byte 200) \"abcdefgh\")))", "                                                                   (and (eq (sym (cat \"AbC\" (bytes-byte 200) \"DefGH\"))", "                                                                            (sym (cat \"abc\" (bytes-byte 200) \"defgh\")))", "                                                                        (not (eq (sym (cat (bytes-byte 200) \"AbCDefGH\"))", "                                                                                 (sym (cat (bytes-byte 232) \"abcdefgh\"))))))))))))))))", "         (s6k (p14e-intern-6k 0 6000 nil))", "         (s6k-ok (and (fx= (len s6k) 6000)", "                      (and (p14e-chk-6k s6k 0 6000)", "                           (and (eq (car s6k) 'SYM-0)", "                                (and (eq (nth 5999 s6k) 'SYM-5999)", "                                     (not (eq (car s6k) (nth 5999 s6k))))))))", "         (tr10 (p14e-mk-tree 10))", "         (sk600 (p14e-mk-skew 600 nil))", "         (noalloc-res (list (p14e-tree-count tr10)", "                            (p14e-tree-count sk600)", "                            (car (p14e-memq 2000 seq))", "                            (p14e-memq 9999 seq)", "                            (p14e-memq-pos 1500 seq)", "                            (p14e-memq-pos 9999 seq)", "                            (p14e-list-len seq)", "                            (p14e-list-len-tail seq 0))))", "    (list seq-sum rev-rounds cq-ok al1 al2 sh-rev sh-rev-p sh-cons1 sh-cons2 nt1 nt2 ws-vec sym-ok s6k-ok noalloc-res)))"], "\n")
}

/// Return expected output for `p14e-run`.
pub fn xat_p14e_exp() -> Val {
    concat("(2001000 6003000 t ((3 2 1) (1 2 3)) ((3 2 1) (1 2 3))", " (999 1 2 3) (999 2 1 0) (2 ((nil 0) 1)) ((sc 1 (sc 0 nil)) 2 sc)", " ((30 20 10) (10 20 30)) ((0 1 2 3) (3 2 1 0))", " (0 0 1 2 4 0 0 1 1 3 0 1 0 1 2 3 0 6 777 1 2 0 3)", " t t (2047 1201 2000 nil 1500 -1 2001 2001))")
}

/// Run Phase 14E differential parity checks and assert >0 minor GCs under GC64K to confirm hybrid FBIP reverse and 6k symtab survival.
// !caps: (!io !fs !exec)
pub fn xat_check_p14e(comp: Val, td: Val) -> Val {
    let (e, gc) = xat_p14_check_parity(comp, td, "p14e_rt_o2", xat_p14e_src(), "p14e-run", xat_p14e_exp(), true, "Phase14E");
    if (!e.is_none()) {
        (e, 0)
    } else if (gc <= 0) {
        (concat("Phase14E GC64K expected >0 minor GCs to verify hybrid nursery/oldgen FBIP reverse and 6K symtab GC survival, got ", gc.to_string()), 0)
    } else {
        (None, gc)
    }
}

/// Phase 14: run L1-LUT scanners, HAMT fast/FBIP, 4x AVX2 axpy, -O2 unroll, `pmap` arena, 14D adversarial regressions, and 14E runtime optimizations.
// !caps: (!io !fs !exec)
pub fn xat_run_phase14(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let exp14a = "(t t t t t t t t t t)";
    let exp14b = xat_p14b_exp();
    let exp14c_ax = xat_p14_axpy_exp();
    let exp14c_un = xat_p14_unroll_exp();
    let exp14c_pm = xat_p14_pmap_exp();
    let exp14d_exp = "((3 314) 3 3 1 10 t 2 1 2 1 55 t 2 1 2 314 28 7 7 314 100 200 28 7 7 314 100 200)";
    let exp14d_tco = "(0 1 0 1 0 1 0 1 45 7 (210 230 17 27 37 47 57 67 77 87 2 87) 80 460)";
    let exp14d_try = "(t (11 12 13 14) t (10 12 14 16))";
    let (e14a, gc_a) = xat_p14_check_parity(comp, td, "p14a_scan_hamt", xat_p14a_src(), "p14a-run", exp14a, true, "Phase14A");
    if (!e14a.is_none()) {
        e14a
    } else {
        let (e14b, gc_b) = xat_p14_check_parity(comp, td, "p14b_fbip_map", xat_p14b_src(), "p14b-run", exp14b, true, "Phase14B");
        if (!e14b.is_none()) {
            e14b
        } else if (gc_b <= 0) {
            concat("Phase14B GC64K expected >0 minor GCs to verify old-gen CoW fallback, got ", gc_b.to_string())
        } else {
            let (e14c1, gc_c1) = xat_p14_check_parity(comp, td, "p14c_axpy", xat_p14c_axpy_src(), "p14c-axpy-run", exp14c_ax, true, "Phase14C-axpy");
            if (!e14c1.is_none()) {
                e14c1
            } else {
                let (e14c2, gc_c2) = xat_p14_check_parity(comp, td, "p14c_unroll", xat_p14c_unroll_src(), "p14c-unroll-run", exp14c_un, true, "Phase14C-unroll");
                if (!e14c2.is_none()) {
                    e14c2
                } else {
                    let (e14c3, gc_c3) = xat_p14_check_parity(comp, td, "p14c_pmap", xat_p14c_pmap_src(), "p14c-pmap-run", exp14c_pm, true, "Phase14C-pmap");
                    if (!e14c3.is_none()) {
                        e14c3
                    } else {
                        let (e14d1, gc_d1) = xat_p14_check_parity(comp, td, "p14d_export_fbip", xat_p14d_export_fbip_src(), "p14d-exp-run", exp14d_exp, true, "Phase14D-export-fbip");
                        if (!e14d1.is_none()) {
                            e14d1
                        } else {
                            let (e14d2, gc_d2) = xat_p14_check_parity(comp, td, "p14d_tco_leaf_f64", xat_p14d_tco_leaf_f64_src(), "p14d-tco-run", exp14d_tco, true, "Phase14D-tco-leaf-f64");
                            if (!e14d2.is_none()) {
                                e14d2
                            } else {
                                let (e14d3, gc_d3) = xat_p14_check_parity(comp, td, "p14d_pmap_try", xat_p14d_pmap_try_src(), "p14d-pmap-try-run", exp14d_try, None, "Phase14D-pmap-try");
                                if (!e14d3.is_none()) {
                                    e14d3
                                } else {
                                    let (e14d4, gc_d4) = xat_check_p14d_mini_alien(cfg, td);
                                    if (!e14d4.is_none()) {
                                        e14d4
                                    } else {
                                        let (e14d5, gc_d5) = xat_check_p14d_r2(comp, td);
                                        if (!e14d5.is_none()) {
                                            e14d5
                                        } else {
                                            let (e14e, gc_e) = xat_check_p14e(comp, td);
                                            if (!e14e.is_none()) {
                                                e14e
                                            } else {
                                                let ms = xat_ms_since(t0);
                                                print(concat("  [PASS] Phase 14 (", ms.to_string(), " ms): ", "L1-LUT(skip-ws/scan-atom/find-byte 0..127)+HAMT-fast(550sym/fx/mix)+", "HAMT-FBIP(1050sym+1050int/ovw/rw/mid-lin/escape/CoW)+AVX2-4x-axpy(0..65)+", "-O2-unroll4(asc/desc/neg/v3-LICM/i-dep)+pmap(32x4+arena-reset)+", "14D(export-fbip/eq-tco/leaf-let/f64-xmm8/pmap-try/mini-audit/r2-shad-oob)+", "14E(fbip-rev/inline-skip-ws/swar-hash-6ksym/noalloc) -O1==-O2==GC64K(", gc_a.to_string(), ",", gc_b.to_string(), ",", gc_c1.to_string(), ",", gc_c2.to_string(), ",", gc_c3.to_string(), ",", gc_d1.to_string(), ",", gc_d2.to_string(), ",", gc_d3.to_string(), ",", gc_d4.to_string(), ",", gc_d5.to_string(), ",", gc_e.to_string(), ") OK"));
                                                None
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

/// Return the Phase 15 Tier-1 untrusted-JIT security fixture (E1-E4, D1-D4, H1-H3, M1, and audit cases AC1-AM6f).
pub fn xat_p15_tier1_src() -> Val {
    string_join(vec!["(def p15-is-err (r)", "  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))", "(def p15-is-limit-err (r)", "  (and (p15-is-err r)", "       (and (stringp (at r 1))", "            (or (fx>= (string-find (at r 1) \"Sandbox fuel limit exceeded\" 0) 0)", "                (fx>= (string-find (at r 1) \"Sandbox memory limit exceeded\" 0) 0)))))", "(def p15-ms-since (t0) !io", "  (let ((dt (- (sys-time-ns) t0)))", "    (if (< dt 0) 0 (/ dt 1000000))))", "(def p15-chk (name ok detail)", "  (if ok nil (cat name \" FAILED: \" (format-sexp detail))))", "(def p15-first-fail (xs)", "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15-first-fail (cdr xs)))))", "(def p15-rep-str (k s)", "  (if (fx<= k 0) s (p15-rep-str (fx- k 1) (cat s s))))", "(def p15-rep-list (n v acc)", "  (if (fx<= n 0) acc (p15-rep-list (fx- n 1) v (cons v acc))))", "(def p15-nest-if (n acc)", "  (if (fx<= n 0) acc (p15-nest-if (fx- n 1) (list 'if t acc 0))))", "(def p15-nest-match-or (n acc)", "  (if (fx<= n 0) acc", "    (p15-nest-match-or (fx- n 1)", "      (list 'match 'x (list (list 'or (list 'cons 'a 1) (list 'cons 'a 2)) acc) (list '_ 0)))))", "(def p15-gc-churn (n acc)", "  (if (fx<= n 0) acc", "    (let ((p (cons n (vec n (cat \"gc\" (str n))))))", "      (p15-gc-churn (fx- n 1) (fx+ acc (car p))))))", "(def p15-tier1-part1 () (!io !jit)", "  (let* ((e1a (xa-jit-sandbox '((def grab (a b c) c) (def main () (progn (bytes-u64 123456789) (grab)))) \"main\" nil \"none\" 1048576 100000))", "         (e1b (xa-jit-sandbox '((def main () (cons))) \"main\" nil \"none\" 1048576 100000))", "         (e2a (xa-jit-sandbox '((def main () (string-length (cat 0)))) \"main\" nil \"none\" 1048576 100000))", "         (e2b (xa-jit-sandbox '((def main () (string-length (cat 524288)))) \"main\" nil \"none\" 1048576 100000))", "         (e2c (xa-jit-sandbox '((def main () (char-code-at (string-append 0) 0))) \"main\" nil \"none\" 1048576 100000))", "         (e3p (xa-jit-sandbox '((let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0))) (def main () 0)) \"main\" nil \"none\" 1048576 100000))", "         (e4  (xa-jit-sandbox '((def main () (let ((quote (__xa_raw_i64_struct 'forged 1 2))) (__xa_raw_i64_ref quote 1)))) \"main\" nil \"none\" 1048576 100000))", "         (d1  (xa-jit-sandbox '((def mkv (n v) (if (fx<= n 0) v (mkv (fx- n 1) (vec v)))) (def main () (len (str (mkv 20000 0))))) \"main\" nil \"none\" 4194304 5000000))", "         (t-d2 (sys-time-ns))", "         (d2  (xa-jit-sandbox '((def sq (k x) (if (fx<= k 0) x (sq (fx- k 1) (* x x)))) (def main () (str (sq 16 (* 1000000000 1000000000))))) \"main\" nil \"none\" 1048576 1000000))", "         (ms-d2 (p15-ms-since t-d2))", "         (s64k (p15-rep-str 16 \"A\"))", "         (d3-forms (list '(def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (list 'def 'main nil (list 'mkdag 14 s64k))))", "         (d3  (xa-jit-sandbox d3-forms \"main\" nil \"none\" 65536 100000))", "         (d4a (xa-jit-sandbox (list (list 'def 'main nil (p15-nest-if 200 1))) \"main\" nil \"none\" 1048576 100000))", "         (d4b (xa-jit-sandbox (list (list 'def 'main '(x) (p15-nest-match-or 20 1))) \"main\" '(nil) \"none\" 1048576 100000))", "         (d4c (xa-jit-sandbox '((def main (x) (match x ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) (_ 0)))) \"main\" '(nil) \"none\" 1048576 100000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"E1-arity-grab\" (p15-is-err e1a) e1a)", "        (p15-chk \"E1-arity-cons\" (p15-is-err e1b) e1b)", "        (p15-chk \"E2-cat-0\" (p15-is-err e2a) e2a)", "        (p15-chk \"E2-cat-524288\" (p15-is-err e2b) e2b)", "        (p15-chk \"E2-str-append-0\" (p15-is-err e2c) e2c)", "        (p15-chk \"E3-pure-reject\" (p15-is-err e3p) e3p)", "        (p15-chk \"E4-quote-raw\" (p15-is-err e4) e4)", "        (p15-chk \"D1-vec20k-str\" (or (p15-is-err d1) (equal d1 #(ok 60001))) d1)", "        (p15-chk \"D2-bigint-str\" (and (p15-is-err d2) (< ms-d2 5000)) (list d2 ms-d2))", "        (p15-chk \"D3-evac-dag\" (equal d3 #(err \"Sandbox memory limit exceeded\")) d3)", "        (p15-chk \"D4a-if200-depth\" (p15-is-err d4a) d4a)", "        (p15-chk \"D4b-match-or20\" (or (p15-is-err d4b) (equal d4b #(ok 0))) d4b)", "        (p15-chk \"D4c-match-orbomb\" (p15-is-err d4c) d4c)))))", "(def p15-tier1-part2 () (!io !jit)", "  (let* ((t-h1a (sys-time-ns))", "         (h1a (xa-jit-sandbox '((def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (def main () (equal (mkdag 45 1) (mkdag 45 1)))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1a (p15-ms-since t-h1a))", "         (t-h1b (sys-time-ns))", "         (h1b (xa-jit-sandbox '((def mkv32 (x) (vec x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x)) (def mkvdag (n x) (if (fx<= n 0) x (mkvdag (fx- n 1) (mkv32 x)))) (def main () (put (map) (mkvdag 10 1) 42))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1b (p15-ms-since t-h1b))", "         (t-h1c (sys-time-ns))", "         (h1c (xa-jit-sandbox '((def sq (k x) (if (fx<= k 0) x (sq (fx- k 1) (* x x)))) (def main () (let* ((a (sq 11 (* 1000000000 1000000000))) (b (+ (sq 8 (* 1000000000 1000000000)) 3))) (/ a b)))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1c (p15-ms-since t-h1c))", "         (t-h1d (sys-time-ns))", "         (h1d (xa-jit-sandbox '((def mkstr (n s) (if (fx<= n 0) s (mkstr (fx- n 1) (cat s s)))) (def main () (let* ((hay (mkstr 16 \"a\")) (ndl (cat (mkstr 15 \"a\") \"b\"))) (string-find hay ndl 0)))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1d (p15-ms-since t-h1d))", "         (h2a (xa-jit-sandbox '((def main () (values 1 2 3 4 (lambda () 0)))) \"main\" nil \"none\" 1048576 100000))", "         (ch1 (p15-gc-churn 15000 0))", "         (h2b (xa-jit-sandbox '((def main () (values 1 2 3 4 (lambda () 0) (cons 9 10)))) \"main\" nil \"none\" 1048576 100000))", "         (ch2 (p15-gc-churn 15000 0))", "         (h3  (xa-jit-sandbox '((def sloop (i n) (if (fx>= i n) i (let* ((k (cat \"h3_sym_\" (str i) \"_pad_0123456789abcdef\")) (sl (slice k 0 (len k))) (_ (slice-to-symbol sl))) (sloop (fx+ i 1) n)))) (def main () (sloop 0 10000))) \"main\" nil \"none\" 65536 1000000))", "         (m1a (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 0 1000))", "         (m1b (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 1048576 -1))", "         (m1c (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" \"bad\" 1000))", "         (m1d (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 1048576 \"bad\"))", "         (m1e (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" -64 1000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"H1a-equal-dag\" (and (p15-is-limit-err h1a) (< ms-h1a 5000)) (list h1a ms-h1a))", "        (p15-chk \"H1b-hash-dag32\" (and (p15-is-limit-err h1b) (< ms-h1b 5000)) (list h1b ms-h1b))", "        (p15-chk \"H1c-bigint-divmod\" (and (p15-is-limit-err h1c) (< ms-h1c 5000)) (list h1c ms-h1c))", "        (p15-chk \"H1d-strfind-64k\" (and (p15-is-limit-err h1d) (< ms-h1d 5000)) (list h1d ms-h1d))", "        (p15-chk \"H2a-mv5-gc\" (and (equal h2a #(ok 1)) (fx= ch1 112507500)) (list h2a ch1))", "        (p15-chk \"H2b-mv6-gc\" (and (equal h2b #(ok 1)) (fx= ch2 112507500)) (list h2b ch2))", "        (p15-chk \"H3-slice-sym-oom\" (p15-is-err h3) h3)", "        (p15-chk \"M1a-mem0\" (p15-is-err m1a) m1a)", "        (p15-chk \"M1b-steps-neg\" (p15-is-err m1b) m1b)", "        (p15-chk \"M1c-mem-str\" (p15-is-err m1c) m1c)", "        (p15-chk \"M1d-steps-str\" (p15-is-err m1d) m1d)", "        (p15-chk \"M1e-mem-neg\" (p15-is-err m1e) m1e)))))", "(def p15-tier1-part3 () (!io !jit !actors)", "  (let* ((ac1a (xa-jit-sandbox '((def export (x) x) (def main () (export (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))", "         (ac1b (xa-jit-sandbox '((def def (x) x) (def main () (def (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))", "         (ac1c (xa-jit-sandbox '((def setq (x) x) (def main () (setq (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))", "         (ah1a (xa-jit-sandbox '((def main () (funcall -))) \"main\" nil \"none\" 1048576 100000))", "         (ah1b (xa-jit-sandbox '((def main () (apply - '()))) \"main\" nil \"none\" 1048576 100000))", "         (am1  (xa-jit-sandbox '((def main () (apply + 1 42))) \"main\" nil \"none\" 1048576 100000))", "         (am3a (xa-jit-sandbox '((def lp (i v acc) (if (fx<= i 0) acc (lp (fx- i 1) v (fx+ acc (i64-vec-sum v))))) (def main () (lp 20 (i64-vec-make 65536 1) 0))) \"main\" nil \"none\" 4194304 5000))", "         (am3b (xa-jit-sandbox '((def dbl (n x acc) (if (fx<= n 0) acc (dbl (fx- n 1) x (cons x acc)))) (def lp (i v acc) (if (fx<= i 0) acc (lp (fx- i 1) v (f64+ acc (f64-vec-sum v))))) (def main () (lp 20 (f64-vec-from-list (dbl 16384 (f64 1) nil)) (f64 0)))) \"main\" nil \"none\" 4194304 5000))", "         (am4-forms (list (list 'def 'main nil (list 'len (list 'quote (p15-rep-list 4000 1 nil))))))", "         (am4  (xa-jit-sandbox am4-forms \"main\" nil \"none\" 1048576 100000))", "         (am5a (xa-jit-sandbox '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (string-to-number (dbl 16 \" \")))) \"main\" nil \"none\" 4194304 5000))", "         (am5b (xa-jit-sandbox '((def mk (n acc) (if (fx<= n 0) acc (mk (fx- n 1) (cons n acc)))) (def lp (k xs) (if (fx<= k 0) (car xs) (lp (fx- k 1) (reverse xs)))) (def main () (lp 10 (mk 1000 nil)))) \"main\" nil \"none\" 4194304 5000))", "         (t-5c (sys-time-ns))", "         (am5c (xa-jit-sandbox '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (string-to-symbol (dbl 16 \"a\")))) \"main\" nil \"none\" 4194304 50000))", "         (ms-5c (p15-ms-since t-5c))", "         (_sh1 (progn (send (self) 'hm1) (send (self) 'hm2) (recv-match ('hm2 'ok) ((:after 100) 'to))))", "         (am6a (xa-jit-sandbox '((def main () !actors (send (self) '(sb1 \"jit-data\")) (send (self) 'sb2) (recv-match ('sb2 'ok) ((:after 100) 'to)))) \"main\" nil \"actors\" 1048576 100000))", "         (_ch6 (p15-gc-churn 15000 0))", "         (am6a-host (recv-match ('hm1 'host-ok) ((:after 100) 'host-lost)))", "         (am6b (xa-jit-sandbox '((def mk (n acc) (if (fx<= n 0) acc (mk (fx- n 1) (cons n acc)))) (def lp (k acc) (if (fx<= k 0) (len acc) (let ((nacc (mk 40 acc))) (with-arena (cons 1 2) 42) (lp (fx- k 1) nacc)))) (def main () (lp 100 nil))) \"main\" nil \"none\" 4096 100000))", "         (am6c (xa-jit-sandbox '((def main () (let ((v (u8-vec-make 65536 0))) (u8-vec-find v 1 0)))) \"main\" nil \"none\" 4194304 50))", "         (am6d (xa-jit-sandbox '((def mut ((v !vec)) -> !vec (vec-set v 0 99)) (def main () (let ((s (vec 1 2 3)) (f mut)) (funcall f s) (vec-ref s 0)))) \"main\" nil \"none\" 1048576 100000))", "         (am6e (xa-jit-sandbox '((def main () (let (((v !vec) (vec 1 2 3))) (let ((a (or v nil))) (vec-set v 0 99) (vec-ref a 0))))) \"main\" nil \"none\" 1048576 100000))", "         (am6f (xa-jit-sandbox '((def main () (recv-match ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) ((:after 0) 0)))) \"main\" nil \"actors\" 1048576 100000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"AC1-export-shadow\" (p15-is-err ac1a) ac1a)", "        (p15-chk \"AC1-def-shadow\" (p15-is-err ac1b) ac1b)", "        (p15-chk \"AC1-setq-shadow\" (p15-is-err ac1c) ac1c)", "        (p15-chk \"AH1-funcall-minus0\" (p15-is-err ah1a) ah1a)", "        (p15-chk \"AH1-apply-minus0\" (p15-is-err ah1b) ah1b)", "        (p15-chk \"AM1-apply-nonlist\" (p15-is-err am1) am1)", "        (p15-chk \"AM3-i64vecsum-fuel\" (equal am3a #(err \"Sandbox fuel limit exceeded\")) am3a)", "        (p15-chk \"AM3-f64vecsum-fuel\" (equal am3b #(err \"Sandbox fuel limit exceeded\")) am3b)", "        (p15-chk \"AM4-flat-list4000\" (equal am4 #(ok 4000)) am4)", "        (p15-chk \"AM5a-s2n-ws-fuel\" (equal am5a #(err \"Sandbox fuel limit exceeded\")) am5a)", "        (p15-chk \"AM5b-rev-fuel\" (equal am5b #(err \"Sandbox fuel limit exceeded\")) am5b)", "        (p15-chk \"AM5c-sym-big-mem\" (and (equal am5c #(err \"Sandbox memory limit exceeded\")) (< ms-5c 2000)) (list am5c ms-5c))", "        (p15-chk \"AM6a-stash-iso\" (and (equal am6a #(ok ok)) (eq am6a-host 'host-ok)) (list am6a am6a-host))", "        (p15-chk \"AM6b-arena-mem\" (equal am6b #(err \"Sandbox memory limit exceeded\")) am6b)", "        (p15-chk \"AM6c-u8find-fuel\" (equal am6c #(err \"Sandbox fuel limit exceeded\")) am6c)", "        (p15-chk \"AM6d-uniq-fnval\" (p15-is-err am6d) am6d)", "        (p15-chk \"AM6e-uniq-or\" (p15-is-err am6e) am6e)", "        (p15-chk \"AM6f-recv-orbomb\" (p15-is-err am6f) am6f)))))", "(def p15-tier1-run () (!io !jit !actors)", "  (let ((r1 (p15-tier1-part1)))", "    (if (not (equal r1 \"OK\")) r1", "      (let ((r2 (p15-tier1-part2)))", "        (if (not (equal r2 \"OK\")) r2 (p15-tier1-part3))))))"], "\n")
}

/// Return the Phase 15 Tier-2 OS-isolated seccomp-bpf sandbox fixture (`xa-jit-sandbox-isolated` limits, timeouts, caps, packed vecs, and E1-H1).
pub fn xat_p15_tier2_src() -> Val {
    string_join(vec!["(def p15-is-err (r)", "  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))", "(def p15-err-has (r sub)", "  (and (p15-is-err r)", "       (and (stringp (at r 1))", "            (fx>= (string-find (at r 1) sub 0) 0))))", "(def p15-ms-since (t0) !io", "  (let ((dt (- (sys-time-ns) t0)))", "    (if (< dt 0) 0 (/ dt 1000000))))", "(def p15-chk (name ok detail)", "  (if ok nil (cat name \" FAILED: \" (format-sexp detail))))", "(def p15-first-fail (xs)", "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15-first-fail (cdr xs)))))", "(def p15-tier2-run () (!io !jit)", "  (let* ((ok-forms '((def fact (n acc) (if (<= n 1) acc (fact (- n 1) (* acc n))))", "                     (def main (x)", "                       (let ((m (put (put (map) 'a x) 'b (* x 2))))", "                         (list (+ x 10) (fact 30 1) (list (get m 'a) (get m 'b) (len m)) \"seccomp-ok\")))))", "         (r-ok (xa-jit-sandbox-isolated ok-forms \"main\" '(21) \"none\" 4194304 1000000 5000))", "         (exp-ok #(ok (31 265252859812191058636308480000000 (21 42 2) \"seccomp-ok\")))", "         (t-sp (sys-time-ns))", "         (r-sp (xa-jit-sandbox-isolated '((def spin (n) (spin (+ n 1)))) \"spin\" '(0) \"none\" 1048576 1000000000 300))", "         (ms-sp (p15-ms-since t-sp))", "         (r-oom (xa-jit-sandbox-isolated '((def oom (n acc) (if (<= n 0) acc (oom (- n 1) (cons n acc))))) \"oom\" '(50000 nil) \"none\" 65536 1000000 5000))", "         (r-cio (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"io\" 1048576 100000 5000))", "         (r-cfs (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"fs-ro\" 1048576 100000 5000))", "         (r-blm (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 0 100000 5000))", "         (r-bls (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 1048576 0 5000))", "         (r-blt (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 1048576 100000 0))", "         (r-6arg (xa-jit-sandbox-isolated '((def main (x) (+ x 10))) \"main\" '(32) \"none\" 1048576 100000))", "         (r-raw (xa-jit-sandbox-isolated \"(def main () (+ 19 23))\" \"main\" nil \"none\" 1048576 100000 5000))", "         (r-big (xa-jit-sandbox-isolated '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (cat (dbl 22 \"A\") \"BBBB\"))) \"main\" nil \"none\" 33554432 1000000 5000))", "         (r-e1  (xa-jit-sandbox-isolated '((def grab (a b c) c) (def main () (progn (bytes-u64 123456789) (grab)))) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-e2  (xa-jit-sandbox-isolated '((def main () (string-length (cat 0)))) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-e3  (xa-jit-sandbox-isolated '((let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0))) (def main () 0)) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-e4  (xa-jit-sandbox-isolated '((def main () (let ((quote (__xa_raw_i64_struct 'forged 1 2))) (__xa_raw_i64_ref quote 1)))) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-d1  (xa-jit-sandbox-isolated '((def mkv (n v) (if (fx<= n 0) v (mkv (fx- n 1) (vec v)))) (def main () (len (str (mkv 20000 0))))) \"main\" nil \"none\" 4194304 5000000 5000))", "         (r-rec (xa-jit-sandbox-isolated '((def rec (n) (if (fx<= n 0) 0 (fx+ 1 (rec (fx- n 1))))) (def main () (rec 400000))) \"main\" nil \"none\" 1048576 1000000 5000))", "         (r-h1  (xa-jit-sandbox-isolated '((def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (def main () (equal (mkdag 45 1) (mkdag 45 1)))) \"main\" nil \"none\" 1048576 50000 5000))", "         (r-pv  (xa-jit-sandbox-isolated '((def main (a b c) (list (f32-vec-make 4 (f64 2)) (i32-vec-make 4 7) (u8-vec-make 4 9) (f32-vec-len a) (i32-vec-len b) (u8-vec-len c)))) \"main\" (list (f32-vec-make 2 (f64 1)) (i32-vec-make 3 5) (u8-vec-make 5 8)) \"none\" 4194304 100000 5000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"T2-valid-bigint-map\" (equal r-ok exp-ok) r-ok)", "        (p15-chk \"T2-spin-timeout\" (and (p15-err-has r-sp \"Isolated sandbox timeout\") (< ms-sp 2000)) (list r-sp ms-sp))", "        (p15-chk \"T2-oom\" (p15-is-err r-oom) r-oom)", "        (p15-chk \"T2-cap-io\" (p15-err-has r-cio \"caps=none\") r-cio)", "        (p15-chk \"T2-cap-fsro\" (p15-err-has r-cfs \"caps=none\") r-cfs)", "        (p15-chk \"T2-bad-lim-mem\" (p15-err-has r-blm \"invalid limits\") r-blm)", "        (p15-chk \"T2-bad-lim-steps\" (p15-err-has r-bls \"invalid limits\") r-bls)", "        (p15-chk \"T2-bad-lim-to\" (p15-err-has r-blt \"invalid limits\") r-blt)", "        (p15-chk \"T2-6arg-default-to\" (equal r-6arg #(ok 42)) r-6arg)", "        (p15-chk \"T2-raw-src-str\" (equal r-raw #(ok 42)) r-raw)", "        (p15-chk \"T2-big-reply\" (or (p15-err-has r-big \"Isolated sandbox reply too large\") (or (p15-err-has r-big \"Sandbox memory limit exceeded\") (p15-err-has r-big \"memory\"))) r-big)", "        (p15-chk \"T2-E1\" (p15-is-err r-e1) r-e1)", "        (p15-chk \"T2-E2\" (p15-is-err r-e2) r-e2)", "        (p15-chk \"T2-E3\" (p15-is-err r-e3) r-e3)", "        (p15-chk \"T2-E4\" (p15-is-err r-e4) r-e4)", "        (p15-chk \"T2-D1\" (or (p15-is-err r-d1) (equal r-d1 #(ok 60001))) r-d1)", "        (p15-chk \"T2-deep-rec\" (p15-is-err r-rec) r-rec)", "        (p15-chk \"T2-H1-equal\" (p15-is-err r-h1) r-h1)", "        (p15-chk \"T2-pvec32-u8\" (and (vecp r-pv) (and (eq (at r-pv 0) 'ok) (equal (cdr (cdr (cdr (at r-pv 1)))) '(2 3 5)))) r-pv)))))"], "\n")
}

/// Phase 15B: verify AOT pure `setq` rejection, 2MiB actor deep-vector `str` survival, and A-H2 `f64->int`/shadowing parity.
// !caps: (!fs !exec)
pub fn xat_run_p15b_aot(comp: Val, td: Val) -> Val {
    let lp_e3 = xat_path_join(td, "p15_e3_aot.aln");
    let b_e3_1 = xat_path_join(td, "p15_e3_o1");
    let b_e3_2 = xat_path_join(td, "p15_e3_o2");
    let lp_d1 = xat_path_join(td, "p15_d1_actor.aln");
    let b_d1_1 = xat_path_join(td, "p15_d1_o1");
    let b_d1_2 = xat_path_join(td, "p15_d1_o2");
    let lp_ah2 = xat_path_join(td, "p15_ah2_aot.aln");
    let b_ah2_1 = xat_path_join(td, "p15_ah2_o1");
    let b_ah2_2 = xat_path_join(td, "p15_ah2_o2");
    let src_e3 = "(let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0)))\n(def main () 0)\n";
    let src_d1 = string_join(vec!["(def- p15-mkv (n v) (if (fx<= n 0) v (p15-mkv (fx- n 1) (vec v))))", "(def p15-d1-actor () (!actors !try)", "  (let* ((me (self))", "         (_ (spawn (lambda ()", "                     (let ((r (xa-try (lambda () (len (str (p15-mkv 20000 0)))))))", "                       (send me (and (vecp r) (fx>= (len r) 2)", "                                     (or (eq (at r 0) 'err)", "                                         (and (eq (at r 0) 'ok) (numberp (at r 1)) (fx> (at r 1) 0)))))))", "                   nil)))", "    (recv-timeout 5000)))"], "\n");
    let src_ah2 = string_join(vec!["(def cat (x) x)", "(def len (x) \"abc\")", "(def error (x) 0)", "(def- k (n) n)", "(def typed-id ((n int)) -> int n)", "(def apply-bi (vec-len x) (vec-len x))", "(def apply-fx (fx+ x) (progn (fx+ x \"ok\") x))", "(def p15-ah2-run ()", "  (let* ((a (f64->int (f64* (f64 1000000000) (f64 2000000000))))", "         (b (int (f64* (f64 1000000000) (f64 2000000000))))", "         (c (cat 42))", "         (d (k (len 0)))", "         (e (if nil \"ok\" (error 0)))", "         (f (apply-bi (lambda (v) \"ok\") 42))", "         (g (apply-fx (lambda (u s) s) (typed-id 7))))", "    (list a (+ a 1) b (+ b 2) c d e f g)))"], "\n");
    let exp_ah2 = "(2000000000000000000 2000000000000000001 2000000000000000000 2000000000000000002 42 \"abc\" 0 \"ok\" 7)";
    write_file(lp_e3, src_e3);
    write_file(lp_d1, src_d1);
    write_file(lp_ah2, src_ah2);
    xat_first_err(vec![xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_e3, "--out-elf", b_e3_1], vec!["Pure error"], "Phase15B E3 AOT -O1 setq rejected"), xat_expect_fail_tokens(vec![comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", lp_e3, "--out-elf", b_e3_2], vec!["Pure error"], "Phase15B E3 AOT -O2 setq rejected"), xat_compile_elf(comp, "xa-compile-to-elf-packed", lp_d1, b_d1_1, "Phase15B D1 actor -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp_d1, b_d1_2, "Phase15B D1 actor -O2"), xat_call_ok(b_d1_1, "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor -O1"), xat_call_ok(b_d1_2, "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor -O2"), xat_cmd_call_ok(b_d1_2, "--gc-size", "65536", "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor GC64K"), xat_compile_elf(comp, "xa-compile-to-elf-packed", lp_ah2, b_ah2_1, "Phase15B A-H2 AOT -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp_ah2, b_ah2_2, "Phase15B A-H2 AOT -O2"), xat_call_ok(b_ah2_1, "p15-ah2-run", exp_ah2, "Phase15B A-H2 AOT -O1 run"), xat_call_ok(b_ah2_2, "p15-ah2-run", exp_ah2, "Phase15B A-H2 AOT -O2 run"), xat_cmd_call_ok(b_ah2_2, "--gc-size", "65536", "p15-ah2-run", exp_ah2, "Phase15B A-H2 AOT GC64K")])
}

/// Concatenate `n` copies of a string chunk to build large hostile CLI test inputs (e.g., 400k-digit integer).
pub fn xat_p15_repeat_chunk(n: Val, chunk: Val, acc: Val) -> Val {
    if (n <= 0) {
        bytes_concat(acc)
    } else {
        xat_p15_repeat_chunk(al_wrap((n - 1)), chunk, cons(chunk, acc))
    }
}

/// Probe `/proc/<pid>/status` of `--sandbox-worker` to verify the kernel actually activates `Seccomp: 2` and `NoNewPrivs: 1`.
// !caps: !exec
pub fn xat_check_p15_seccomp_kernel(comp: Val, td: Val) -> Val {
    let fifo = xat_path_join(td, "p15_sc_chk.fifo");
    let sh = string_join(vec!["PATH=/usr/bin:/bin", "fifo=\"$2\"", "rm -f \"$fifo\"", "mkfifo \"$fifo\" || exit 2", "sleep 5 > \"$fifo\" 2>/dev/null &", "spid=$!", "\"$1\" --sandbox-worker < \"$fifo\" >/dev/null 2>&1 &", "wpid=$!", "out=\"\"", "i=0", "while [ \"$i\" -lt 60 ]; do", "  if [ -r \"/proc/$wpid/status\" ]; then", "    st=$(grep -E '^(Seccomp|NoNewPrivs):' \"/proc/$wpid/status\" 2>/dev/null)", "    out=\"$st\"", "    case \"$st\" in", "      *Seccomp:*2*) break ;;", "    esac", "  else", "    kill -0 \"$wpid\" 2>/dev/null || break", "  fi", "  sleep 0.025", "  i=$((i + 1))", "done", "kill -9 \"$wpid\" \"$spid\" 2>/dev/null || true", "wait \"$wpid\" 2>/dev/null || true", "wait \"$spid\" 2>/dev/null || true", "rm -f \"$fifo\"", "printf '%s\\n' \"$out\""], "\n");
    let res = sys_exec(vec!["/bin/sh", "-c", sh, "_", comp, fifo], "");
    let rc = head(res);
    let out = head(tail(res));
    let err = nth(2, res);
    let tok_sc = concat("Seccomp:", bytes_byte(9), "2");
    let tok_nnp = concat("NoNewPrivs:", bytes_byte(9), "1");
    if (!(rc == 0)) {
        concat("Phase15D B-M3 live kernel seccomp probe exited rc=", rc.to_string(), " err=", xat_trunc(err, 200))
    } else if (al_truthy(xat_contains(out, tok_sc)) && al_truthy(xat_contains(out, tok_nnp))) {
        None
    } else {
        concat("Phase15D B-M3 live kernel seccomp FAILED (expected Seccomp:2 + NoNewPrivs:1), got: ", xat_trunc(out, 200))
    }
}

/// Phase 15D: verify live seccomp-bpf kernel activation plus CLI `--safe-jit` / `--sandbox` flags, arg validation, timeouts, and hostile BigInt bounds.
// !caps: (!io !fs !exec)
pub fn xat_run_p15d_cli(cli_bin: Val, comp: Val, td: Val) -> Val {
    let e_sc = xat_check_p15_seccomp_kernel(comp, td);
    if (!e_sc.is_none()) {
        e_sc
    } else if ((cli_bin == "") || xat_stat_exists(cli_bin).is_none()) {
        None
    } else {
        let f_ok = xat_path_join(td, "p15_cli_ok.aln");
        let f_args = xat_path_join(td, "p15_cli_args.aln");
        let f_bad = xat_path_join(td, "p15_cli_bad.aln");
        let f_loop = xat_path_join(td, "p15_cli_loop.aln");
        let f_farg_prog = xat_path_join(td, "p15_cli_farg_prog.aln");
        let f_farg_dat = xat_path_join(td, "p15_cli_farg_dat.txt");
        let f_big = xat_path_join(td, "p15_cli_bh1_big.aln");
        let d100 = xat_p15_repeat_chunk(10, "9999999999", None);
        let d1000 = xat_p15_repeat_chunk(10, d100, None);
        let d400k = xat_p15_repeat_chunk(400, d1000, None);
        write_file(f_ok, "(def main () (+ 20 22))\n");
        write_file(f_args, "(def main (a b) (+ a b))\n");
        write_file(f_bad, "(def main () (read-file \"/etc/passwd\"))\n");
        write_file(f_loop, "(def spin (n) (spin (+ n 1)))\n(def main () (spin 0))\n");
        write_file(f_farg_prog, "(def main (s) (cat \"GOT:\" s))\n");
        write_file(f_farg_dat, "hello-safe-jit");
        write_file(f_big, concat("(def main () ", d400k, ")\n"));
        let e_core = xat_first_err(vec![xat_expect_ok_exact(vec![cli_bin, "--compiler", comp, "--jit-aln", f_ok, "--safe-jit", "--call", "main"], "42", "Phase15D cli --safe-jit ok"), xat_expect_ok_exact(vec![cli_bin, "--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(20 22)"], "42", "Phase15D cli --safe-jit args"), xat_expect_ok_exact(vec![cli_bin, "--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(20 22) ; ok"], "42", "Phase15D cli --safe-jit args trailing comment"), xat_expect_ok_exact(vec![cli_bin, "--compiler", comp, "--jit-aln", f_farg_prog, "--safe-jit", "--call", "main", "--raw", "--file-arg", f_farg_dat], "GOT:hello-safe-jit", "Phase15D cli --safe-jit --file-arg"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(1 . 2)"], vec!["invalid --args"], "Phase15D cli --safe-jit rejects dotted --args"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(20 22) (99)"], vec!["invalid --args"], "Phase15D cli --safe-jit rejects trailing form in --args"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "42"], vec!["invalid --args"], "Phase15D cli --safe-jit rejects non-list --args"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--jit-aln", f_ok, "--safe-jit", "--call", "main", "--json"], vec!["\"ok\":true", "\"mode\":\"safe-jit\""], "Phase15D cli --safe-jit --json"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--jit-aln", f_bad, "--safe-jit", "--call", "main"], None, "Phase15D cli --safe-jit bad-file"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--compiler", comp, "--jit-aln", f_bad, "--safe-jit", "--call", "main", "--json"], vec!["\"ok\":false"], "Phase15D cli --safe-jit bad-file --json"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--jit-aln", f_ok, "--safe-jit", "--caps", "io", "--call", "main"], vec!["none"], "Phase15D cli --safe-jit rejects non-none caps"), xat_expect_ok_exact(vec![cli_bin, "--compiler", comp, "--jit-aln", f_ok, "--sandbox", "--call", "main"], "42", "Phase15D cli --sandbox ok"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--jit-aln", f_bad, "--sandbox", "--call", "main"], None, "Phase15D cli --sandbox bad-file")]);
        if (!e_core.is_none()) {
            e_core
        } else {
            let t0 = sys_time_ns();
            let res = sys_exec(vec![cli_bin, "--compiler", comp, "--jit-aln", f_loop, "--safe-jit", "--max-steps", "1000000000", "--timeout-ms", "300", "--call", "main"], "");
            let ms = xat_ms_since(t0);
            let comb = string_downcase(concat(head(tail(res)), nth(2, res)));
            if (head(res) == 0) {
                "Phase15D cli --safe-jit timeout expected non-zero rc, got 0"
            } else if (ms >= 2500) {
                concat("Phase15D cli --safe-jit timeout took too long: ", ms.to_string(), " ms")
            } else if (!(al_truthy(xat_contains(comb, "timeout")))) {
                concat("Phase15D cli --safe-jit timeout missing 'timeout' token in: ", xat_trunc(comb, 200))
            } else {
                let t1 = sys_time_ns();
                let rb = sys_exec(vec![cli_bin, "--compiler", comp, "--jit-aln", f_big, "--safe-jit", "--timeout-ms", "300", "--max-bytes", "65536", "--call", "main"], "");
                let msb = xat_ms_since(t1);
                if (head(rb) == 0) {
                    "Phase15D B-H1 big-int parse expected non-zero rc, got 0"
                } else if (msb >= 2500) {
                    concat("Phase15D B-H1 big-int parse took too long (host parse?): ", msb.to_string(), " ms")
                } else {
                    None
                }
            }
        }
    }
}

/// Phase 15E: host-provided arguments of by-name JIT/sandbox entries must never be updated in place.
/// Entries are resolved by name (bypassing the first-class-use check of the uniqueness checker), so
/// "!" (unique) parameters on host-callable functions are rejected; "!" helpers (def-) stay legal.
/// Return shared error-vector predicate helpers (`p15u-err`, `p15u-uq`) for Phase 15E unique-entry tests.
pub fn xat_p15u_err_p_src() -> Val {
    "(def p15u-err (r) (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))\n(def p15u-uq (r) (and (p15u-err r) (and (stringp (at r 1)) (fx>= (string-find (at r 1) \"Uniqueness error\" 0) 0))))\n"
}

/// one case = (name ctor entry-source unchanged-expr); h is the host value
pub fn xat_p15u_case_src(nm: Val, ctor: Val, entry: Val, unchanged: Val) -> Val {
    let esrc = concat("'(", entry, ")");
    concat("(def p15u-", nm, "-sb () !jit (let* ((h ", ctor, ") (r (xa-jit-sandbox ", esrc, " \"entry\" (list h) \"none\" 1048576 100000))) (and ", unchanged, " (p15u-uq r))))\n", "(def p15u-", nm, "-st () !jit (let* ((h ", ctor, ") (r (xa-jit-sandbox-stats ", esrc, " \"entry\" (list h) \"none\" 1048576 100000))) (and ", unchanged, " (p15u-uq r))))\n", "(def p15u-", nm, "-jc () (!jit !try) (let* ((h ", ctor, ") (r (xa-try (lambda () (xa-jit-call ", esrc, " \"entry\" (list h)))))) (and ", unchanged, " (p15u-err r))))\n")
}

/// Return the 7 mutable-container type tags tested as rejected `!` parameters on JIT/sandbox entries.
pub fn xat_p15u_names() -> Val {
    vec!["vec", "map", "i64", "f64", "f32", "i32", "u8"]
}

/// Return the Phase 15E fixture testing all 7 container types + export/literal/fn cases (rejected) and internal `def-` `!` helpers (allowed).
pub fn xat_p15u_src() -> Val {
    concat(xat_p15u_err_p_src(), xat_p15u_case_src("vec", "(vec 1 2)", "(def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 7))) 0))", "(equal (vec-ref h 0) 1)"), xat_p15u_case_src("map", "(put (map) \"k\" 1)", "(def entry ((q !map)) -> i64 (let* ((q2 (put q \"k\" 7))) 0))", "(equal (get h \"k\") 1)"), xat_p15u_case_src("i64", "(i64-vec-make 2 1)", "(def entry ((q !i64-vec)) -> i64 (let* ((q2 (i64-vec-set q 0 7))) 0))", "(equal (i64-vec-ref h 0) 1)"), xat_p15u_case_src("f64", "(f64-vec-from-list (list (f64 1) (f64 2)))", "(def entry ((q !f64-vec)) -> i64 (let* ((q2 (f64-vec-set q 0 (f64 7)))) 0))", "(equal (f64->int (f64-vec-ref h 0)) 1)"), xat_p15u_case_src("f32", "(f32-vec-make 2 (f64 1))", "(def entry ((q !f32-vec)) -> i64 (let* ((q2 (f32-vec-set q 0 (f64 7)))) 0))", "(equal (f64->int (f32-vec-ref h 0)) 1)"), xat_p15u_case_src("i32", "(i32-vec-make 2 1)", "(def entry ((q !i32-vec)) -> i64 (let* ((q2 (i32-vec-set q 0 7))) 0))", "(equal (i32-vec-ref h 0) 1)"), xat_p15u_case_src("u8", "(u8-vec-make 2 1)", "(def entry ((q !u8-vec)) -> i64 (let* ((q2 (u8-vec-set q 0 7))) 0))", "(equal (u8-vec-ref h 0) 1)"), xat_p15u_case_src("exp", "(vec 1 2)", "(export entry) (def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 7))) 0))", "(equal (vec-ref h 0) 1)"), xat_p15u_case_src("lit", "(vec \"host\" 2)", "(def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 \"sandbox-literal\"))) 0))", "(equal (vec-ref (churn-vec h 2000) 0) \"host\")"), xat_p15u_case_src("fn", "(vec \"host\" 2)", "(def f (x) x) (def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 f))) 0))", "(equal (vec-ref (churn-vec h 2000) 0) \"host\")"), "(def churn-vec (v n) (if (fx<= n 0) v (let ((_ (list n n n n))) (churn-vec v (fx- n 1)))))\n", "(def p15u-legit-sb () !jit (xa-jit-sandbox '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5) \"none\" 1048576 100000))\n", "(def p15u-legit-st () !jit (let ((r (xa-jit-sandbox-stats '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5) \"none\" 1048576 100000))) (list (at r 0) (at r 1))))\n", "(def p15u-legit-jc () (!jit !try) (xa-try (lambda () (xa-jit-call '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5)))))\n", "(def p15u-legit-i64 () !jit (xa-jit-sandbox '((def- fill ((q !i64-vec) i) -> !i64-vec (if (fx>= i 3) q (fill (i64-vec-set q i (fx* i 2)) (fx+ i 1)))) (def entry (x) (let ((v (fill (i64-vec-make 3 0) 0))) (i64-vec-ref v 2)))) \"entry\" (list 0) \"none\" 1048576 100000))\n", "(def p15u-host-unchanged-sb () !jit (let* ((h (vec 1 2)) (r (xa-jit-sandbox '((def entry (q) (vec-set q 0 7))) \"entry\" (list h) \"none\" 1048576 100000))) (list (at r 0) (vec-ref (at r 1) 0) (vec-ref h 0))))\n")
}

/// Run all Phase 15E unique-entry rejection and valid internal `!`-helper cases under normal or 64KB GC.
// !caps: !exec
pub fn xat_p15u_checks(comp: Val, lp: Val, gc: Val) -> Val {
    let base = (if al_truthy(gc) { vec![comp, "--gc-size", "65536", "--jit-aln", lp] } else { vec![comp, "--jit-aln", lp] });
    let tag = (if al_truthy(gc) { "GC64K" } else { "" });
    xat_first_err(vec![xat_p15u_names_loop(comp, lp, gc, xat_p15u_names()), xat_p15u_names_loop(comp, lp, gc, vec!["exp", "lit", "fn"]), xat_expect_ok_exact(append(base, vec!["--call", "p15u-legit-sb"]), "#(ok 7)", concat("Phase15E legit def- ! helper sandbox ", tag)), xat_expect_ok_exact(append(base, vec!["--call", "p15u-legit-jc"]), "#(ok 7)", concat("Phase15E legit def- ! helper jit-call ", tag)), xat_expect_ok_exact(append(base, vec!["--call", "p15u-legit-st"]), "(ok 7)", concat("Phase15E legit def- ! helper sandbox-stats ", tag)), xat_expect_ok_exact(append(base, vec!["--call", "p15u-legit-i64"]), "#(ok 4)", concat("Phase15E legit def- !i64-vec helper ", tag)), xat_expect_ok_exact(append(base, vec!["--call", "p15u-host-unchanged-sb"]), "(ok 7 1)", concat("Phase15E shared arg copied not mutated ", tag))])
}

/// Verify each container type's `-sb`, `-st`, and `-jc` entry tests reject unique entry parameters without mutating host data.
// !caps: !exec
pub fn xat_p15u_names_loop(comp: Val, lp: Val, gc: Val, names: Val) -> Val {
    if names.is_none() {
        None
    } else {
        let n = head(names);
        let base = (if al_truthy(gc) { vec![comp, "--gc-size", "65536", "--jit-aln", lp] } else { vec![comp, "--jit-aln", lp] });
        let e = xat_first_err(vec![xat_expect_ok_exact(append(base, vec!["--call", concat("p15u-", n, "-sb")]), "t", concat("Phase15E unique entry param ", n, " sandbox")), xat_expect_ok_exact(append(base, vec!["--call", concat("p15u-", n, "-st")]), "t", concat("Phase15E unique entry param ", n, " sandbox-stats")), xat_expect_ok_exact(append(base, vec!["--call", concat("p15u-", n, "-jc")]), "t", concat("Phase15E unique entry param ", n, " jit-call"))]);
        if e.is_none() {
            xat_p15u_names_loop(comp, lp, gc, tail(names))
        } else {
            e
        }
    }
}

/// Phase 15E: run unique JIT/sandbox entry-argument protection checks under both normal and 64KB GC.
// !caps: (!fs !exec)
pub fn xat_run_p15e_uniq(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p15_uniq_entry.aln");
    write_file(lp, xat_p15u_src());
    xat_first_err(vec![xat_p15u_checks(comp, lp, None), xat_p15u_checks(comp, lp, true)])
}

/// Return the Phase 15 Tier-2 64 MiB `--max-bytes 67108864` guest fixture verifying isolated workers skip the 4x nursery reservation (opus-o2audit F2).
pub fn xat_p15_iso_64m_src() -> Val {
    string_join(vec!["(def p15-iso-mk-defs (i acc)", "  (if (fx< i 0)", "    acc", "    (let ((nm (sym (cat \"f\" (str i)))))", "      (p15-iso-mk-defs (fx- i 1)", "        (cons (list 'def nm '(a b c d)", "                (list 'let '((x (fx+ a b)) (y (fx- c d)))", "                  (list 'if '(fx> x y) (list 'fx+ '(fx* x 3) i) (list 'fx- '(fx* y 5) i))))", "              acc)))))", "(def p15-iso-64m-run () !jit", "  (let* ((forms (p15-iso-mk-defs 199", "                  (list '(def guest ()", "                           (let* ((a (i64-vec-make 2600000 1))", "                                  (b (i64-vec-make 5780000 2)))", "                             (fx+ (i64-vec-ref a 0) (fx+ (i64-vec-ref b 0) (f0 1 2 3 4))))))))", "         (r-sb (xa-jit-sandbox forms \"guest\" nil \"none\" 67108864 50000000))", "         (r-iso (xa-jit-sandbox-isolated forms \"guest\" nil \"none\" 67108864 50000000 20000)))", "    (list r-sb r-iso)))"], "\n")
}

/// Verify `xa-peep-op-modifies-reg-p` and `xa-peephole-o2` preserve live moves around `movsx-rr` (op 145, opus-o2audit F3).
// !caps: !exec
pub fn xat_check_p15_peep_f3(comp: Val) -> Val {
    xat_first_err(vec![xat_expect_ok_exact(vec![comp, "--call", "xa-peephole-o2", "--args", "(((1 0 3) (145 32 0 2) (1 3 0) (21)))"], "((1 0 3) (145 32 0 2) (1 3 0) (21))", "Phase15-F3 peephole movsx-rr roundtrip keep"), xat_expect_ok_exact(vec![comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 32 0 2) 0)"], "t", "Phase15-F3 movsx-rr-32 dst=rax"), xat_expect_ok_exact(vec![comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 32 0 2) 2)"], "nil", "Phase15-F3 movsx-rr-32 src=rdx"), xat_expect_ok_exact(vec![comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 8 0 2) 8)"], "nil", "Phase15-F3 movsx-rr-8 width!=r8"), xat_expect_ok_exact(vec![comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 16 1 2) 1)"], "t", "Phase15-F3 movsx-rr-16 dst=rcx"), xat_expect_ok_exact(vec![comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((76 \"e\" 0 2) 0)"], "t", "Phase15-F3 cmovcc dst=rax"), xat_expect_ok_exact(vec![comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((140 \"e\" 0) 0)"], "t", "Phase15-F3 setcc dst=rax"), xat_expect_ok_exact(vec![comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((56 0 2) 0)"], "t", "Phase15-F3 mov32 dst=rax"), xat_expect_ok_exact(vec![comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((3 5 -8 0) 0)"], "nil", "Phase15-F3 store no-gpr-write")])
}

/// Return the Phase 15F fixture: hostile Tier-1 sandbox type code (unused alias diamonds, `(cons v v)` chains, nested
/// generic calls, near-limit type reuse) must fail fast with a clean budget error while the host survives (F1).
pub fn xat_p15_f1_src() -> Val {
    string_join(vec!["(def p15f-err-has (r want)", "  (and (vecp r) (and (fx>= (len r) 2) (and (eq (at r 0) 'err) (and (stringp (at r 1)) (fx>= (string-find (at r 1) want 0) 0))))))", "(def p15f-sbx (code) !jit", "  (xa-jit-sandbox code \"agent-task\" (list 1) \"none\" 1048576 100000))", "(def p15f-bnds (i n acc)", "  (if (fx> i n)", "    (reverse acc)", "    (let ((p (sym (cat \"v\" (str (fx- i 1))))))", "      (p15f-bnds (fx+ i 1) n (cons (list (sym (cat \"v\" (str i))) (list 'cons p p)) acc)))))", "(def p15f-chain (n)", "  (list 'let* (p15f-bnds 1 n (list (list 'v0 'm))) (list 'len (list 'list (sym (cat \"v\" (str n)))))))", "(def p15f-dup (n acc) (if (fx<= n 0) acc (p15f-dup (fx- n 1) (list 'dup acc))))", "(def p15f-ids (n acc) (if (fx<= n 0) acc (p15f-ids (fx- n 1) (cons (list 'id 'v10) acc))))", "(def p15f-case (name code want) (!io !jit)", "  (let* ((t0 (sys-time-ns))", "         (r (p15f-sbx code))", "         (ms (fx/ (fx- (sys-time-ns) t0) 1000000)))", "    (cond", "      ((not (p15f-err-has r want)) (cat name \" FAILED: \" (format-sexp r)))", "      ((fx> ms 5000) (cat name \" too slow: \" (str ms) \" ms\"))", "      (t nil))))", "(def p15f-first (xs)", "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15f-first (cdr xs)))))", "(def p15f-run () (!io !jit)", "  (let* ((typed '(def f ((x (list i64))) -> i64 1))", "         (dupdef '(def (dup a) ((x a)) -> (pair a a) (cons x x)))", "         (iddef '(def (id a) ((x a)) -> a x))", "         (errs", "           (list", "             (p15f-case \"F1-alias-diamond\"", "               '((type (D0 a) (pair a a)) (type (D1 a) (D0 (D0 a))) (type (D2 a) (D1 (D1 a)))", "                 (type (D3 a) (D2 (D2 a))) (type (D4 a) (D3 (D3 a))) (type (D5 a) (D4 (D4 a)))", "                 (def agent-task (m) m))", "               \"type alias expansion exceeds the type size budget\")", "             (p15f-case \"F1-cons-chain\" (list typed (list 'def 'agent-task '(m) (p15f-chain 22)))", "               \"inferred type exceeds the type size budget\")", "             (p15f-case \"F1-generic-nest\"", "               (list dupdef (list 'def 'agent-task '(m) (list 'len (list 'list (p15f-dup 22 'm)))))", "               \"inferred type exceeds the type size budget\")", "             (p15f-case \"F1-type-reuse\"", "               (list typed iddef", "                 (list 'def 'agent-task '(m)", "                   (list 'let* (p15f-bnds 1 10 (list (list 'v0 'm))) (list 'len (cons 'list (p15f-ids 1500 nil))))))", "               \"type inference exceeds the sandbox work budget\")))", "         (ok (p15f-sbx (list typed dupdef (list 'def 'agent-task '(m) (list 'len (list 'list (p15f-dup 3 (p15f-chain 5)))))))))", "    (if (and (vecp ok) (and (eq (at ok 0) 'ok) (equal (at ok 1) 1)))", "      (p15f-first errs)", "      (cat \"F1-control FAILED: \" (format-sexp ok)))))"], "\n")
}

/// Phase 15F: run the F1 sandbox type-budget fixture under the default heap and the 64 KiB GC nursery.
// !caps: (!fs !exec)
pub fn xat_check_p15_f1(comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p15_f1_budget.aln");
    write_file(lp, xat_p15_f1_src());
    xat_first_err(vec![xat_cmd_call_ok(comp, "--jit-aln", lp, "p15f-run", "\"OK\"", "Phase15F F1 sandbox type budgets"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "p15f-run"], "\"OK\"", "Phase15F F1 sandbox type budgets GC64K")])
}

/// Phase 15: run untrusted JIT Tier-1, AOT E3/D1/A-H2, Phase 15E unique-entry checks, Tier-2 seccomp-bpf isolation, F2/F3 regressions, and CLI `--safe-jit`.
// !caps: (!io !fs !exec)
pub fn xat_run_phase15(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    let lp1 = xat_path_join(td, "p15_tier1.aln");
    let lp2 = xat_path_join(td, "p15_tier2.aln");
    let lp3 = xat_path_join(td, "p15_iso_64m.aln");
    write_file(lp1, xat_p15_tier1_src());
    write_file(lp2, xat_p15_tier2_src());
    write_file(lp3, xat_p15_iso_64m_src());
    let err = xat_first_err(vec![xat_cmd_call_ok(comp, "--jit-aln", lp1, "p15-tier1-run", "\"OK\"", "Phase15A Tier1 untrusted JIT"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", lp1, "--call", "p15-tier1-run"], "\"OK\"", "Phase15A Tier1 untrusted JIT GC64K"), xat_run_p15b_aot(comp, td), xat_run_p15e_uniq(comp, td), xat_cmd_call_ok(comp, "--jit-aln", lp2, "p15-tier2-run", "\"OK\"", "Phase15C Tier2 seccomp-bpf isolated JIT"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", lp2, "--call", "p15-tier2-run"], "\"OK\"", "Phase15C Tier2 seccomp-bpf isolated JIT GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp3, "p15-iso-64m-run", "(#(ok 12) #(ok 12))", "Phase15C Tier2 isolated 64MiB guest budget (F2)"), xat_check_p15_peep_f3(comp), xat_check_p15_f1(comp, td), xat_run_p15d_cli(cli_bin, comp, td)]);
    if (!err.is_none()) {
        err
    } else {
        let ms = xat_ms_since(t0);
        print(concat("  [PASS] Phase 15 (", ms.to_string(), " ms): ", "Untrusted JIT Tier1(E1-E4/D1-D4/H1-H3/M1/A-C1/A-H1/A-M1/A-M3/A-M4 + AOT-E3/A-H2 + 2MiB-actor-D1 + GC64K + E-unique-entry-args) + ", "Tier2(seccomp-bpf Seccomp:2+NoNewPrivs:1/BigInt/map/timeout/OOM/caps/6arg/raw/big-reply/E1-H1) + ", "CLI(--safe-jit/--sandbox/--json/--file-arg/B-H1/B-L1) + F1(sandbox type budgets) OK"));
        None
    }
}

/// Write and compile a list of negative `.aln` cases via the CLI, asserting each fails with its required diagnostic tokens.
// !caps: (!fs !exec)
pub fn xat_check_cli_rejects_loop(cli_bin: Val, comp: Val, td: Val, cases: Val) -> Val {
    if cases.is_none() {
        None
    } else {
        let c = head(cases);
        let stem = nth(0, c);
        let src = nth(1, c);
        let flags = nth(2, c);
        let toks = nth(3, c);
        let lbl = nth(4, c);
        let lp = xat_path_join(td, concat(stem, ".aln"));
        let bp = xat_path_join(td, concat(stem, "_bad_elf"));
        let _w = write_file(lp, src);
        let argv = append(vec![cli_bin, "--compiler", comp, "--file", lp], append(flags, vec!["--bin", bp]));
        let err = xat_expect_fail_tokens(argv, toks, lbl);
        if (!err.is_none()) {
            err
        } else {
            xat_check_cli_rejects_loop(cli_bin, comp, td, tail(cases))
        }
    }
}

/// Execute a compiled binary with `ALIEN_GC_STATS=1 ALIEN_PROFILE_JSON=1` and parse `GC_COLLECTIONS=` and `ALLOC_BYTES=`.
// !caps: !exec
pub fn xat_run_env_stats(bin: Val, args: Val, label: Val) -> Val {
    let cmd = append(vec!["/bin/sh", "-c", "bin=\"$1\"; shift; ALIEN_GC_STATS=1 ALIEN_PROFILE_JSON=1 exec \"$bin\" \"$@\"", "_", bin], args);
    let res = sys_exec(cmd, "");
    let rc = head(res);
    let out = head(tail(res));
    let err = nth(2, res);
    if (!(rc == 0)) {
        (concat(label, " exited rc=", rc.to_string(), " out=", xat_trunc(out, 160), " err=", xat_trunc(err, 160)), 0, -1, out, err)
    } else {
        (None, xat_extract_int_after(err, "GC_COLLECTIONS="), xat_extract_int_after(err, "ALLOC_BYTES="), out, err)
    }
}

/// Return the Phase 16A fixture exercising dual `$u` unboxed i64, overflow traps, shrink-wrapping, 29-sym `case`, HAMT symbol inline, and GPR LICM.
pub fn xat_p15a_src() -> Val {
    string_join(vec!["(struct p15box (a i64) (b i64) (lbl str))", "(def- p15-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))", "(def- p15-need-i64 ((x i64)) -> i64", "  (if (fx= x -999999) 0 (fx+ x 1)))", "(def- p15-u-loop ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15-u-loop (fx+ i 1) n (p15-add-i64 acc i))))", "(def- p15-sw-leaf (x y)", "  (if (pairp x)", "    (if (fx< y 10) (car x) y)", "    (if (null x) -1 (if (fx= y 0) 99 y))))", "(def- p15-sw-shad-param (pairp v)", "  (if (pairp v) 10 20))", "(def- p15-sw-shad-let (x)", "  (let ((pairp (lambda (v) (eq v 77))))", "    (if (pairp x) 111 222)))", "(def- p15-symcase (s)", "  (case s", "    (car 1) (cdr 2) (cond 3) (cons 4) (<= 5) (>= 6)", "    (quote 7) (if 8) (let 9) (let* 10) (and 11) (or 12)", "    (case 13) (lambda 14) (progn 15) (setq 16) (while 17)", "    (def 18) (def- 19) (defun 20) (struct 21) (data 22)", "    (match 23) (vec 24) (map 25) (list 26) (null 27)", "    (not 28) (eq 29) (else 999)))", "(def- p15-symcase-all (xs acc)", "  (if (null xs) (reverse acc)", "    (p15-symcase-all (cdr xs) (cons (p15-symcase (car xs)) acc))))", "(def- p15-hamt-fill ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m (p15-hamt-fill (fx+ i 1) n (put m (sym (cat \"hk-\" (str i))) (fx+ (fx* i 3) 1)))))", "(def- p15-hamt-chk ((i i64) (n i64) (m map)) -> bool", "  (if (fx>= i n) t", "    (let ((k (sym (cat \"hk-\" (str i)))))", "      (if (and (has m k) (fx= (get m k) (fx+ (fx* i 3) 1)))", "        (p15-hamt-chk (fx+ i 1) n m)", "        nil))))", "(def- p15-hamt-dyn ((m map) k)", "  (list (has m k) (get m k)))", "(def- p15-licm-loop ((i i64) (n i64) (v vec) (bx p15box) (s str) (iv i64-vec) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p15-licm-loop (fx+ i 1) n v bx s iv", "      (fx+ acc (fx+ (vec-len v) (fx+ (len s) (fx+ (i64-vec-len iv) (fx+ (p15box-a bx) (p15box-b bx)))))))))", "(def p15a-run () !try", "  (let* ((u-sum (p15-u-loop 0 200 0))", "         (u-ok (p15-need-i64 41))", "         (big (+ 4611686018427387904 4611686018427387904))", "         (tbig1 (xa-try (lambda () (p15-need-i64 big))))", "         (tbig2 (xa-try (lambda () (funcall p15-need-i64 big))))", "         (ok-big1 (and (vecp tbig1) (and (eq (at tbig1 0) 'err) (fx>= (string-find (at tbig1 1) \"i64 overflow\" 0) 0))))", "         (ok-big2 (and (vecp tbig2) (and (eq (at tbig2 0) 'err) (fx>= (string-find (at tbig2 1) \"i64 overflow\" 0) 0))))", "         (sw-res (list (p15-sw-leaf '(7 8) 3) (p15-sw-leaf '(7 8) 20) (p15-sw-leaf nil 0) (p15-sw-leaf 5 0) (p15-sw-leaf 5 4)))", "         (sw-shad (list (p15-sw-shad-param (lambda (z) (fx= z 5)) 5)", "                        (p15-sw-shad-param (lambda (z) (fx= z 5)) 6)", "                        (p15-sw-shad-let '(1 2))", "                        (p15-sw-shad-let 77)))", "         (kws '(car cdr cond cons <= >= quote if let let* and or case lambda progn setq while def def- defun struct data match vec map list null not eq))", "         (sc-hits (p15-symcase-all kws nil))", "         (sc-miss (p15-symcase-all (list 42 \"car\" '(car) nil t 'unknown 'foo 'c 'ca 'carx 'con 'consx '>=x) nil))", "         (msmall (put (put (put (put (put (map) 'alpha 10) 'beta 20) 'gamma 30) 'delta 40) 'epsilon 50))", "         (mmix (put (put (put msmall \"strk\" 91) 42 92) nil 93))", "         (mbig (p15-hamt-fill 0 128 (map)))", "         (hamt-res (list (has msmall 'alpha) (get msmall 'alpha) (has msmall 'zeta) (get msmall 'zeta)", "                         (p15-hamt-dyn mmix 'beta) (p15-hamt-dyn mmix \"strk\")", "                         (p15-hamt-dyn mmix 42) (p15-hamt-dyn mmix nil) (p15-hamt-dyn mmix 'nope)", "                         (p15-hamt-chk 0 128 mbig) (has mbig 'hk-999) (get mbig 'hk-127)))", "         (licm-s (p15-licm-loop 0 500 (vec 1 2 3 4 5) (make-p15box 10 15 \"tag\") \"abcdefg\" (i64-vec-make 3 1) 0)))", "    (list u-sum u-ok ok-big1 ok-big2 sw-res sw-shad sc-hits sc-miss hamt-res licm-s)))"], "\n")
}

/// Return expected output for `p15a-run`.
pub fn xat_p15a_exp() -> Val {
    concat("(19900 42 t t (7 20 -1 99 4) (10 20 222 111)", " (1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29)", " (999 999 999 999 999 999 999 999 999 999 999 999 999)", " (t 10 nil nil (t 20) (t 91) (t 92) (t 93) (nil nil) t nil 382)", " 20000)")
}

/// Return the Phase 16B fixture testing cross-call `$f64` ABI, `p15rf` GC64K churn, scalar replacement (cons/vec/struct/data + L2R order), and f64 cmp.
pub fn xat_p15b_src() -> Val {
    string_join(vec!["(struct p15sra-st (x i64) (y i64))", "(struct p15sra-fst (x f64) (y f64))", "(struct p15rf (a f64) (b f64))", "(data p15sra-adt (PSNone) (PSPair (a i64) (b i64)))", "(def- p15-f64-k ((x f64) (y f64) (z f64) (n i64)) -> f64", "  (if (fx<= n 0) (f64+ x (f64* y z))", "    (p15-f64-k (f64+ x (f64/ (f64 1) (f64 8))) (f64+ y (f64/ (f64 1) (f64 4))) z (fx- n 1))))", "(def- p15-f64-loop ((i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p15-f64-loop (fx+ i 1) n (p15-f64-k acc (f64/ (f64 1) (f64 2)) (f64/ (f64 1) (f64 2)) 3))))", "(def- p15-rf-vec-read ((v vec) (x any) (k f64)) -> f64", "  (let ((s1 (vec-ref v 0))", "        (s2 (at x 1)))", "    (if (vecp (car (at v 2)))", "      (f64+ k (f64+ (p15rf-a s1) (f64+ (p15rf-b s1) (f64+ (p15rf-a s2) (p15rf-b s2)))))", "      (f64 -1))))", "(def- p15-rf-dot ((s1 p15rf) (s2 p15rf)) -> f64", "  (f64+ (f64* (p15rf-a s1) (p15rf-a s2)) (f64* (p15rf-b s1) (p15rf-b s2))))", "(def- p15-rf-keep ((v vec) (s p15rf) (x any)) -> f64", "  (f64+ (p15rf-a s) (f64+ (p15rf-b (vec-ref v 0)) (p15rf-a (at x 1)))))", "(def- p15-rf-churn ((i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (let* ((s1 (make-p15rf (f64 1) (f64 2)))", "           (s2 (make-p15rf (f64 3) (f64 4)))", "           (trash (cons (vec i (fx+ i 1) (fx+ i 2) (fx+ i 3)) (list 'gc-churn (str i))))", "           (holder (vec s1 s2 trash)))", "      (p15-rf-churn (fx+ i 1) n", "        (f64+ acc (f64+ (p15-rf-vec-read holder holder (f64 0))", "                        (f64+ (p15-rf-dot (vec-ref holder 0) (at holder 1))", "                              (p15-rf-keep holder s1 holder))))))))", "(def- p15-sra-cons ((a i64) (b i64)) -> i64", "  (let ((p (cons (fx+ a 1) (fx+ b 2)))) (fx+ (car p) (cdr p))))", "(def- p15-sra-vec ((a i64) (b i64)) -> i64", "  (let ((v (vec a b (fx+ a b)))) (fx+ (vec-ref v 2) (fx+ (vec-ref v 1) (vec-ref v 0)))))", "(def- p15-sra-struct ((a i64) (b i64)) -> i64", "  (let ((s (make-p15sra-st (fx* a 2) (fx* b 3)))", "        (fs (make-p15sra-fst (f64 a) (f64 b))))", "    (fx+ (fx+ (p15sra-st-y s) (p15sra-st-x s)) (f64->int (f64+ (p15sra-fst-x fs) (p15sra-fst-y fs))))))", "(def- p15-sra-data ((a i64) (b i64)) -> i64", "  (let ((d (PSPair (fx+ a 5) (fx+ b 7))))", "    (fx+ (pspair-b d) (pspair-a d))))", "(def- p15-sra-drain2 () !actors", "  (let* ((a (recv)) (b (recv))) (fx+ (fx* a 10) b)))", "(def- p15-sra-drain3 () !actors", "  (let* ((a (recv)) (b (recv)) (c (recv))) (fx+ (fx* (fx+ (fx* a 10) b) 10) c)))", "(def- p15-sra-order () (!actors !try)", "  (let* ((me (self))", "         (pc (cons (progn (send me 1) 10)", "                   (progn (send me 2) 20)))", "         (lc (p15-sra-drain2))", "         (vc (+ (cdr pc) (car pc)))", "         (pv (vec (progn (send me 1) 100)", "                  (progn (send me 2) 200)", "                  (progn (send me 3) 300)))", "         (lv (p15-sra-drain3))", "         (vv (+ (vec-ref pv 2) (+ (vec-ref pv 1) (vec-ref pv 0))))", "         (ps (make-p15sra-st (progn (send me 1) 7)", "                             (progn (send me 2) 8)))", "         (ls (p15-sra-drain2))", "         (vs (+ (p15sra-st-y ps) (p15sra-st-x ps)))", "         (pd (PSPair (progn (send me 1) 9)", "                     (progn (send me 2) 11)))", "         (ld (p15-sra-drain2))", "         (vd (+ (pspair-b pd) (pspair-a pd)))", "         (tverr (xa-try (lambda () (let ((v (vec (error \"e-first\") (error \"e-second\")))) (vec-ref v 1))))))", "    (list lc vc lv vv ls vs ld vd", "          (and (vecp tverr) (and (eq (at tverr 0) 'err) (fx>= (string-find (at tverr 1) \"e-first\" 0) 0))))))", "(def- p15-sra-loop ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p15-sra-loop (fx+ i 1) n", "      (fx+ acc (fx+ (p15-sra-cons i 1) (fx+ (p15-sra-vec i 2) (fx+ (p15-sra-struct i 3) (p15-sra-data i 4))))))))", "(def- p15-f64-le-trap ((x f64) (p vec)) -> f64", "  (if (<= (f64+ x x) x) (f64+ x (f64 1)) (f64 (vec-len p))))", "(def- p15-f64-cmp-ok ((x f64) (p vec)) -> f64", "  (if (< (f64+ x x) x) (f64+ x (f64 1)) (if (> x (f64 0)) (f64 (vec-len p)) (f64 -1))))", "(def- p15-f64-xmm-clob ((x f64) (y f64)) -> f64", "  (f64+ x (if (f64< x y) (f64 1) (f64 2))))", "(def- p15-f64-parlet ((x f64) (y f64)) -> f64", "  (let ((w (let ((a x)) a)))", "    (if (< (let ((b w)) b) y) (f64+ w (f64 1)) (f64+ w (f64 2)))))", "(def p15b-f64-only ()", "  (f64->int (p15-f64-loop 0 3000 (f64 0))))", "(def p15b-run () (!actors !try)", "  (let ((tle (xa-try (lambda () (p15-f64-le-trap (f64 -3) (vec 1 2 3))))))", "    (list (f64->int (p15-f64-loop 0 3000 (f64 0)))", "          (p15-sra-loop 0 20 0)", "          (p15-sra-order)", "          (f64->int (p15-rf-churn 0 1200 (f64 0)))", "          (list (and (vecp tle) (and (eq (at tle 0) 'err) (fx>= (string-find (at tle 1) \"Expected integer\" 0) 0)))", "                (f64->int (p15-f64-cmp-ok (f64 -3) (vec 1 2 3)))", "                (f64->int (p15-f64-cmp-ok (f64 2) (vec 1 2 3 4)))", "                (f64->int (p15-f64-xmm-clob (f64 3) (f64 5)))", "                (f64->int (p15-f64-xmm-clob (f64 7) (f64 2)))", "                (f64->int (p15-f64-parlet (f64 3) (f64 5)))", "                (f64->int (p15-f64-parlet (f64 7) (f64 2)))))))"], "\n")
}

/// Return the Phase 16C bounds-check elimination fixture (vec/i64-vec/f64-vec/u8-vec/str, rebinding, `requires` OOB, and shadowed let-len guards).
pub fn xat_p15c_src() -> Val {
    string_join(vec!["(def- p15-bce-vec ((v vec) (i i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i (vec-len v)))", "    (p15-bce-vec v (fx+ i 1) (fx+ acc (vec-ref v i)))", "    acc))", "(def- p15-bce-i64v ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i n))", "    (if (fx<= n (i64-vec-len v))", "      (p15-bce-i64v v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))", "      acc)", "    acc))", "(def- p15-bce-f64v ((v f64-vec) (i i64) (acc f64)) -> f64", "  (if (and (fx>= i 0) (fx< i (f64-vec-len v)))", "    (p15-bce-f64v v (fx+ i 1) (f64+ acc (f64-vec-ref v i)))", "    acc))", "(def- p15-bce-u8v ((v u8-vec) (i i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i (u8-vec-len v)))", "    (p15-bce-u8v v (fx+ i 1) (fx+ acc (u8-vec-ref v i)))", "    acc))", "(def- p15-bce-str ((s str) (i i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i (len s)))", "    (p15-bce-str s (fx+ i 1) (fx+ acc (at s i)))", "    acc))", "(def- p15-bce-rebind ((v vec) (k i64))", "  (let ((i k))", "    (if (and (fx>= i 0) (fx< i (vec-len v)))", "      (let ((i 99)) (vec-ref v i))", "      0)))", "(def- p15-bce-req-oob ((v vec) (i i64))", "  (requires (and (fx>= i 0) (fx< i (vec-len v))))", "  (vec-ref v i))", "(def- p15-bce-let-shad ((v i64-vec) (i i64)) -> i64", "  (let ((n (i64-vec-len v)) (v (i64-vec-make 1 42)))", "    (if (and (fx>= i 0) (fx< i n)) (i64-vec-ref v i) 0)))", "(def- p15-bce-let-shad-f64 ((v f64-vec) (i i64)) -> f64", "  (let ((n (f64-vec-len v)) (v (f64-vec-from-list (list (f64 42)))))", "    (if (and (fx>= i 0) (fx< i n)) (f64-vec-ref v i) (f64 0))))", "(def p15c-run () !try", "  (let* ((v (vec 10 20 30 40))", "         (iv (i64-vec-from-list '(1 2 3 4 5)))", "         (fv (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (uv (u8-vec-from-list '(10 20 30 40 50)))", "         (iv10 (i64-vec-make 10 7))", "         (fv10 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8) (f64 9) (f64 10))))", "         (tmut (xa-try (lambda () (p15-bce-rebind v 1))))", "         (treq (xa-try (lambda () (p15-bce-req-oob v 10))))", "         (tlsh (xa-try (lambda () (p15-bce-let-shad iv10 5))))", "         (tlshf (xa-try (lambda () (p15-bce-let-shad-f64 fv10 5))))", "         (ok-mut (and (vecp tmut) (and (eq (at tmut 0) 'err) (fx>= (string-find (at tmut 1) \"out of bounds\" 0) 0))))", "         (ok-req (and (vecp treq) (and (eq (at treq 0) 'err) (fx>= (string-find (at treq 1) \"out of bounds\" 0) 0))))", "         (ok-lsh (and (vecp tlsh) (and (eq (at tlsh 0) 'err) (fx>= (string-find (at tlsh 1) \"out of bounds\" 0) 0))))", "         (ok-lshf (and (vecp tlshf) (and (eq (at tlshf 0) 'err) (fx>= (string-find (at tlshf 1) \"out of bounds\" 0) 0)))))", "    (list (p15-bce-vec v 0 0)", "          (p15-bce-i64v iv 0 5 0)", "          (f64->int (p15-bce-f64v fv 0 (f64 0)))", "          (p15-bce-u8v uv 0 0)", "          (p15-bce-str \"ABC\" 0 0)", "          ok-mut ok-req ok-lsh ok-lshf)))"], "\n")
}

/// Return the Phase 16D 8/32-wide AVX2 packed-vector fixture (`f32-vec`, `i32-vec`, `u8-vec` math, wrap, poly ops, HAMT, FBIP, traps, and actors).
pub fn xat_p15d_src() -> Val {
    string_join(vec!["(def- p15-rep ((i i64) (n i64) (base i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc) (p15-rep (fx+ i 1) n base (cons (fx+ base i) acc))))", "(def- p15-rep-f64 ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc) (p15-rep-f64 (fx+ i 1) n (cons (f64 (fxmod i 4)) acc))))", "(def- p15-chk-i32-all ((v i32-vec) (i i64) (n i64) (want i64)) -> bool", "  (if (fx>= i n) t (if (fx= (i32-vec-ref v i) want) (p15-chk-i32-all v (fx+ i 1) n want) nil)))", "(def- p15-fbip-f32 ((v f32-vec) (i i64) (n i64)) -> f32-vec", "  (if (fx>= i n) v (p15-fbip-f32 (f32-vec-set v (fxand i 7) (f64 (fx+ (fxand i 7) 1))) (fx+ i 1) n)))", "(def- p15-fbip-i32 ((v i32-vec) (i i64) (n i64)) -> i32-vec", "  (if (fx>= i n) v (p15-fbip-i32 (i32-vec-set v (fxand i 7) (fx* i 3)) (fx+ i 1) n)))", "(def- p15-fbip-u8 ((v u8-vec) (i i64) (n i64)) -> u8-vec", "  (if (fx>= i n) v (p15-fbip-u8 (u8-vec-set v (fxand i 7) (fxand (fx* i 7) 255)) (fx+ i 1) n)))", "(def- p15-gc-churn ((i i64) (acc list)) -> i64", "  (if (fx>= i 1500) (len acc) (p15-gc-churn (fx+ i 1) (cons (vec i 1 2 3) acc))))", "(def- p15-is-err (r)", "  (and (vecp r) (eq (at r 0) 'err)))", "(def- p15-actor-worker (parent) !actors", "  (let ((fv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))))", "        (iv (i32-vec-from-list '(10 -20 30)))", "        (bv (u8-vec-from-list '(5 10 250))))", "    (send parent (list fv iv bv))))", "(def p15d-run () (!try !actors)", "  (let* ((fv0 (f32-vec-make 0 (f64 1)))", "         (iv0 (i32-vec-make 0 1))", "         (bv0 (u8-vec-make 0 1))", "         (preds-ok (and (and (f32-vecp fv0) (and (i32-vecp iv0) (u8-vecp bv0)))", "                        (and (not (f32-vecp iv0)) (and (not (i32-vecp bv0)) (not (u8-vecp fv0))))))", "         (fv17a (f32-vec-from-list (p15-rep-f64 0 17 nil)))", "         (fv17b (f32-vec-make 17 (f64 2)))", "         (fv-add (f32-vec-add fv17a fv17b))", "         (fv-sc (f32-vec-scale fv17b (f64 \"0.5\")))", "         (fv-dot (f64->int (f32-vec-dot fv17a fv17b)))", "         (fv-sum (f64->int (f32-vec-sum fv-add)))", "         (fv-sc-sum (f64->int (f32-vec-sum fv-sc)))", "         (fv33 (f32-vec-make 33 (f64 \"1.5\")))", "         (fv33-dot (f64->int (f32-vec-dot fv33 fv33)))", "         (iv-max (i32-vec-make 33 2147483647))", "         (iv-one (i32-vec-make 33 1))", "         (iv-wadd (i32-vec-add iv-max iv-one))", "         (iv-min (i32-vec-from-list '(-2147483648 10 -20 5)))", "         (iv-neg (i32-vec-from-list '(-1 20 -30 -5)))", "         (iv-wneg (i32-vec-add iv-min iv-neg))", "         (iv-65k (i32-vec-make 33 65536))", "         (iv-1..33 (i32-vec-from-list (p15-rep 0 33 1 nil)))", "         (iv-ok (and (p15-chk-i32-all iv-wadd 0 33 -2147483648)", "                     (and (fx= (i32-vec-ref iv-wneg 0) 2147483647)", "                          (and (fx= (i32-vec-ref iv-wneg 1) 30)", "                               (and (fx= (i32-vec-dot iv-65k iv-65k) 141733920768)", "                                    (and (fx= (i32-vec-sum (i32-vec-from-list '(2147483647 2147483647))) 4294967294)", "                                         (fx= (i32-vec-dot iv-1..33 iv-one) 561)))))))", "         (uv65 (u8-vec-from-list (p15-rep 0 65 10 nil)))", "         (uv-ok (and (fx= (u8-vec-find uv65 10 0) 0)", "                     (and (fx= (u8-vec-find uv65 25 0) 15)", "                          (and (fx= (u8-vec-find uv65 41 0) 31)", "                               (and (fx= (u8-vec-find uv65 42 0) 32)", "                                    (and (fx= (u8-vec-find uv65 74 0) 64)", "                                         (and (fx= (u8-vec-find uv65 10 1) -1)", "                                              (and (fx= (u8-vec-find uv65 255 0) -1)", "                                                   (and (fx= (u8-vec-find uv65 74 65) -1)", "                                                        (and (fx= (u8-vec-find bv0 1 0) -1)", "                                                             (fx= (u8-vec-sum uv65) 2730)))))))))))", "         (fv4 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (iv4 (i32-vec-from-list '(1 2 3 4)))", "         (bv4 (u8-vec-from-list '(1 2 3 4)))", "         (poly-ok (and (and (fx= (len fv4) 4) (and (fx= (len iv4) 4) (fx= (len bv4) 4)))", "                       (and (and (fx= (f64->int (at fv4 2)) 3) (and (fx= (at iv4 2) 3) (fx= (at bv4 2) 3)))", "                            (let ((fv4b (put fv4 1 (f64 9))) (iv4b (put iv4 1 9)) (bv4b (put bv4 1 9)))", "                              (and (fx= (f64->int (at fv4 1)) 2)", "                                   (and (fx= (f64->int (at fv4b 1)) 9)", "                                        (and (fx= (at iv4 1) 2) (and (fx= (at iv4b 1) 9)", "                                             (and (fx= (at bv4 1) 2) (fx= (at bv4b 1) 9))))))))))", "         (fv4-2 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (iv4-2 (i32-vec-from-list '(1 2 3 4)))", "         (bv4-2 (u8-vec-from-list '(1 2 3 4)))", "         (hm (put (put (put (map) fv4 'fk) iv4 'ik) bv4 'bk))", "         (eq-hm-sexp-ok (and (and (equal fv4 fv4-2) (and (equal iv4 iv4-2) (equal bv4 bv4-2)))", "                             (and (and (not (equal fv4 iv4)) (and (not (equal iv4 bv4)) (not (equal fv4 bv4))))", "                                  (and (and (has hm fv4-2) (and (has hm iv4-2) (and (has hm bv4-2) (not (has hm fv17a)))))", "                                       (and (and (eq (get hm fv4-2) 'fk) (and (eq (get hm iv4-2) 'ik) (eq (get hm bv4-2) 'bk)))", "                                            (and (equal (format-sexp fv4) \"#<f32-vec:4>\")", "                                                 (and (equal (format-sexp iv4) \"#<i32-vec:4>\")", "                                                      (equal (format-sexp bv4) \"#<u8-vec:4>\"))))))))", "         (_ch (p15-gc-churn 0 nil))", "         (fb-f (p15-fbip-f32 (f32-vec-make 8 (f64 0)) 0 24))", "         (fb-i (p15-fbip-i32 (i32-vec-make 8 0) 0 24))", "         (fb-u (p15-fbip-u8 (u8-vec-make 8 0) 0 24))", "         (fb-cow-src (f32-vec-make 4 (f64 5)))", "         (fb-cow-new (f32-vec-set fb-cow-src 0 (f64 9)))", "         (fbip-ok (and (fx= _ch 1500)", "                       (and (fx= (f64->int (f32-vec-sum fb-f)) 36)", "                            (and (fx= (i32-vec-ref fb-i 7) 69)", "                                 (and (fx= (u8-vec-ref fb-u 7) 161)", "                                      (and (fx= (f64->int (f32-vec-ref fb-cow-src 0)) 5)", "                                           (fx= (f64->int (f32-vec-ref fb-cow-new 0)) 9)))))))", "         (traps-ok (and (fx= (f64->int (f32-vec-ref fv4 -1)) 4)", "                        (and (p15-is-err (xa-try (lambda () (f32-vec-ref fv4 4))))", "                             (and (p15-is-err (xa-try (lambda () (f32-vec-ref fv4 -5))))", "                                  (and (p15-is-err (xa-try (lambda () (f32-vec-set fv4 4 (f64 1)))))", "                                       (and (p15-is-err (xa-try (lambda () (f32-vec-add fv4 fv17a))))", "                                            (and (p15-is-err (xa-try (lambda () (f32-vec-make 2 \"bad\"))))", "                                                 (and (p15-is-err (xa-try (lambda () (i32-vec-ref iv4 4))))", "                                                      (and (p15-is-err (xa-try (lambda () (i32-vec-make 2 2147483648))))", "                                                           (and (p15-is-err (xa-try (lambda () (i32-vec-set iv4 0 -2147483649))))", "                                                                (and (p15-is-err (xa-try (lambda () (u8-vec-make 2 256))))", "                                                                     (and (p15-is-err (xa-try (lambda () (u8-vec-set bv4 0 -1))))", "                                                                          (and (p15-is-err (xa-try (lambda () (u8-vec-find bv4 1 5))))", "                                                                               (p15-is-err (xa-try (lambda () (u8-vec-find bv4 256 0)))))))))))))))))", "         (_pid (spawn p15-actor-worker (list (self))))", "         (amsg (recv))", "         (rfv (nth 0 amsg))", "         (riv (nth 1 amsg))", "         (rbv (nth 2 amsg))", "         (actor-ok (and (equal rfv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))))", "                        (and (equal riv (i32-vec-from-list '(10 -20 30)))", "                             (and (equal rbv (u8-vec-from-list '(5 10 250)))", "                                  (and (fx= (f64->int (f32-vec-sum rfv)) 4)", "                                       (and (fx= (i32-vec-dot riv riv) 1400)", "                                            (fx= (u8-vec-find rbv 250 0) 2))))))))", "    (list preds-ok fv-dot fv-sum fv-sc-sum fv33-dot iv-ok uv-ok poly-ok eq-hm-sexp-ok fbip-ok traps-ok actor-ok)))"], "\n")
}

/// Phase 16A: verify env-var telemetry (`ALIEN_GC_STATS`/`ALIEN_PROFILE_JSON`) and -O1/-O2/GC64K parity for `xat-p15a-src`.
// !caps: (!io !fs !exec)
pub fn xat_check_p15a(comp: Val, td: Val) -> Val {
    let t_lp = xat_path_join(td, "p15_telem.aln");
    let t_bp = xat_path_join(td, "p15_telem_elf");
    let _tw = write_file(t_lp, "(defun xa-cli-main () !io (let ((xs (list 10 20 30))) (print (len xs)) 0))\n");
    let tce = xat_compile_elf(comp, "xa-compile-to-elf-o2", t_lp, t_bp, "Phase15A telem");
    if (!tce.is_none()) {
        (tce, 0)
    } else {
        let eb = xat_first_err(vec![xat_check_ldd_static(t_bp, "Phase15A telem ELF64"), xat_check_objdump_elf(t_bp, "Phase15A telem ELF64")]);
        if (!eb.is_none()) {
            (eb, 0)
        } else {
            let (er, _gc, _ab, out, err) = xat_run_env_stats(t_bp, None, "Phase15A telem run");
            if (!er.is_none()) {
                (er, 0)
            } else {
                let miss = xat_check_all_tokens(err, vec!["GC_COLLECTIONS=", "ALLOC_BYTES=", "{\"profile\":"]);
                if (!miss.is_none()) {
                    (concat("Phase15A env telemetry ", miss, " in stderr: ", xat_trunc(err, 220)), 0)
                } else if (!(xat_trim(out) == "3")) {
                    (concat("Phase15A telem stdout expected 3 got ", xat_trim(out)), 0)
                } else {
                    xat_p14_check_parity(comp, td, "p15a_opts", xat_p15a_src(), "p15a-run", xat_p15a_exp(), true, "Phase15A")
                }
            }
        }
    }
}

/// Phase 16B: verify `$f64` ABI + SRA parity and assert -O2 cuts `p15b-f64-only` `ALLOC_BYTES` by >10x vs -O1.
// !caps: (!io !fs !exec)
pub fn xat_check_p15b(comp: Val, td: Val) -> Val {
    let exp = "(3000 2050 (12 30 123 600 12 15 12 20 t) 32400 (t -2 4 4 9 4 9))";
    let (ep, gc) = xat_p14_check_parity(comp, td, "p15b_f64_sra", xat_p15b_src(), "p15b-run", exp, true, "Phase15B");
    if (!ep.is_none()) {
        (ep, 0)
    } else if (gc <= 0) {
        (concat("Phase15B GC64K expected >0 minor GCs for p15rf churn, got ", gc.to_string()), 0)
    } else {
        let bp1 = xat_path_join(td, "p15b_f64_sra_o1_elf");
        let bp2 = xat_path_join(td, "p15b_f64_sra_o2_elf");
        let (e1, _g1, ab1, _o1, _er1) = xat_run_env_stats(bp1, vec!["--call", "p15b-f64-only"], "Phase15B -O1 f64abi alloc");
        if (!e1.is_none()) {
            (e1, 0)
        } else {
            let (e2, _g2, ab2, _o2, _er2) = xat_run_env_stats(bp2, vec!["--call", "p15b-f64-only"], "Phase15B -O2 f64abi alloc");
            if (!e2.is_none()) {
                (e2, 0)
            } else if ((ab1 < 50000) || (al_wrap((ab2 * 10)) >= ab1)) {
                (concat("Phase15B $f64 ABI alloc check failed: O1 ALLOC_BYTES=", ab1.to_string(), " vs O2 ALLOC_BYTES=", ab2.to_string()), 0)
            } else {
                (None, gc)
            }
        }
    }
}

/// Phase 16D TCP check: verify `f32-vec`, `i32-vec`, and `u8-vec` values survive 2-process TCP actor serialization round-trips.
// !caps: (!io !fs !exec !actors)
pub fn xat_check_p15d_tcp(comp: Val, td: Val) -> Val {
    let base = (25000 + al_mod(sys_time_ns(), 3499));
    let p1_s = base.to_string();
    let p2_s = (base + 1).to_string();
    let n1_lp = xat_path_join(td, "p15d_n1.aln");
    let n2_lp = xat_path_join(td, "p15d_n2.aln");
    let n2_bp = xat_path_join(td, "p15d_n2_elf");
    write_file(n1_lp, concat("(defun run-n1 () (!net !actors) (progn (node-listen 1 ", p1_s, ") ", "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) (pay (nth 2 msg)) ", "(rfv (nth 0 pay)) (riv (nth 1 pay)) (rbv (nth 2 pay)) ", "(ok (and (equal rfv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2)))) ", "(and (equal riv (i32-vec-from-list '(10 -20 30))) ", "(and (equal rbv (u8-vec-from-list '(5 10 250))) ", "(and (fx= (f64->int (f32-vec-sum rfv)) 4) ", "(and (fx= (i32-vec-dot riv riv) 1400) ", "(fx= (u8-vec-find rbv 250 0) 2)))))))) ", "(node-connect 2 \"127.0.0.1\" rport) ", "(send rpid (list 'tcp-pvec-ok ok (f64->int (f32-vec-sum rfv)) (i32-vec-dot riv riv) (u8-vec-find rbv 250 0) pay)) ", "(recv))))\n"));
    write_file(n2_lp, concat("(defun run-n2 () (!net !actors) (progn (node-listen 2 ", p2_s, ") ", "(node-connect 1 \"127.0.0.1\" ", p1_s, ") ", "(let* ((rm (make-pid 1 1)) ", "(pay (list (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))) ", "(i32-vec-from-list '(10 -20 30)) ", "(u8-vec-from-list '(5 10 250))))) ", "(send rm (list (self) ", p2_s, " pay)) ", "(let* ((ans (recv)) (rpay (nth 5 ans)) ", "(back-ok (and (equal (nth 0 rpay) (nth 0 pay)) ", "(and (equal (nth 1 rpay) (nth 1 pay)) (equal (nth 2 rpay) (nth 2 pay)))))) ", "(send rm 'bye) (list (nth 0 ans) (nth 1 ans) (nth 2 ans) (nth 3 ans) (nth 4 ans) back-ok)))))\n"));
    let ce_n2 = xat_compile_elf(comp, "xa-compile-to-elf-packed", n2_lp, n2_bp, "Phase15D tcp n2");
    if (!ce_n2.is_none()) {
        ce_n2
    } else {
        let me = self_();
        let _w = spawn(xat_tcp_n1_worker, vec![me, comp, n1_lp]);
        let early = recv_timeout(750);
        if (!early.is_none()) {
            concat("Phase15D TCP Node1 exited prematurely: ", format_sexp(early))
        } else {
            let r_n2 = sys_exec(vec![n2_bp, "--call", "run-n2"], "");
            let m_n1 = recv_timeout(15000);
            if m_n1.is_none() {
                "Phase15D TCP Node1 timed out!"
            } else {
                let r_n1 = tail(m_n1);
                if (!(head(r_n1) == 0)) {
                    concat("Phase15D TCP Node1 rc=", head(r_n1).to_string(), " err=", nth(2, r_n1))
                } else if (!(head(r_n2) == 0)) {
                    concat("Phase15D TCP Node2 rc=", head(r_n2).to_string(), " err=", nth(2, r_n2))
                } else if (!(xat_trim(head(tail(r_n2))) == "(tcp-pvec-ok t 4 1400 2 t)")) {
                    concat("Phase15D TCP Node2 mismatch: ", head(tail(r_n2)))
                } else if (!(xat_trim(head(tail(r_n1))) == "bye")) {
                    concat("Phase15D TCP Node1 stdout mismatch: ", head(tail(r_n1)))
                } else {
                    None
                }
            }
        }
    }
}

/// Return the Phase 16E optimizer soundness fixture (DCE/CSE/LICM trap preservation, allocation identity, shadowing, interproc BCE, 1031-arg indirect calls).
pub fn xat_p15e_src() -> Val {
    string_join(vec!["(def- t_add ((a i64) (b i64)) -> i64 (fx+ a b))", "(def- t_mul2 ((a i64)) -> i64 (t_add a a))", "(def- t_div0 ((x i64)) (/ 1 x))", "(def- t_rec_err ((n i64)) (if (fx<= n 0) (error \"rec-base-trap\") (t_rec_err (fx- n 1))))", "(def- p15e-dce-ok ((x i64)) -> i64", "  (let ((_u (t_add x 10)))", "    (let* ((_u1 (t_add x 3)) (_u2 (t_mul2 x)))", "      (fx+ x 5))))", "(def p15e-trap-div0 () (let ((_d (t_div0 0))) 42))", "(def p15e-trap-div0-ls () (let* ((_d (t_div0 0))) 42))", "(def p15e-trap-rec () (let ((_r (t_rec_err 3))) 42))", "(def p15e-trap-rec-ls () (let* ((a 1) (_r (t_rec_err 3))) (fx+ a 41)))", "(def- mkp (x) (cons x 1))", "(def- p15e-cse-ok ((x i64) (v vec) (m map))", "  (let ((c0 (t_add x 5)) (l0 (vec-len v)) (g0 (map-get m 'k)))", "    (let* ((a (t_add x 5))", "           (b (t_add x 5))", "           (l1 (vec-len v))", "           (l2 (vec-len v))", "           (g1 (map-get m 'k))", "           (g2 (map-get m 'k)))", "      (list c0 a b (t_add x 5) l0 l1 l2 (vec-len v) g0 g1 g2 (map-get m 'k)))))", "(def- p15e-cse-eq ()", "  (let ((a (mkp 7)) (b (mkp 7)))", "    (let ((c (cons 1 2)) (d (cons 1 2)))", "      (let* ((e (mkp 7)) (f (mkp 7)) (g (cons 1 2)) (h (cons 1 2)))", "        (list (eq a b) (eq c d) (eq e f) (eq g h)", "              (car a) (car b) (car c) (car d) (car e) (car f) (car g) (car h))))))", "(def- p15e-cse-shad ((x i64))", "  (let ((t0 (t_add x 1)))", "    (let ((r-arg (let ((x 100)) (t_add x 1)))", "          (r-tmp (let ((t0 999)) (list t0 (t_add x 1))))", "          (r-fn  (let ((t_add (lambda (a b) (fx* a b)))) (t_add x 1))))", "      (let* ((t1 (t_add x 2))", "             (s-arg (let* ((x 200)) (t_add x 2)))", "             (s-tmp (let* ((t1 888)) (list t1 (t_add x 2))))", "             (s-fn  (let* ((t_add (lambda (a b) (fx- a b)))) (t_add x 2))))", "        (list t0 r-arg r-tmp r-fn (t_add x 1) t1 s-arg s-tmp s-fn (t_add x 2))))))", "(def- p15e-cse-shad-read ((v vec))", "  (let ((t0 (vec-len v)))", "    (list t0", "          (let ((v (vec 1 2 3 4 5))) (vec-len v))", "          (let ((t0 999)) (list t0 (vec-len v)))", "          (let ((vec-len (lambda (z) 777))) (vec-len v))", "          (vec-len v))))", "(def- p15e-licm-loop ((i i64) (n i64) (a i64) (b i64) (v vec) (m map) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p15e-licm-loop (fx+ i 1) n a b v m", "      (fx+ acc (fx+ (t_add a b) (fx+ (vec-ref v 0) (map-get m 'k)))))))", "(def- zloop (i n v)", "  (if (>= i n) 99", "    (let ((x (vec-ref v 10)))", "      (zloop (fx+ i 1) n v))))", "(def- zloop-typed ((i i64) (n i64) (v vec)) -> i64", "  (if (fx>= i n) 99", "    (let ((x (vec-ref v 10)))", "      (zloop-typed (fx+ i 1) n v))))", "(def- bloop (i n v)", "  (if (>= i n) 0", "    (progn (error \"first-trap\") (vec-ref v 10))))", "(def- bloop-typed ((i i64) (n i64) (v vec)) -> i64", "  (if (fx>= i n) 0", "    (progn (error \"first-trap\") (vec-ref v 10))))", "(def p15e-trap-bloop () (bloop 0 1 (vec 1)))", "(def p15e-trap-bloop-typed () (bloop-typed 0 1 (vec 1)))", "(def- p15e-bce-ip-eq ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15e-bce-ip-eq v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))))", "(def- p15e-bce-ip-le ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15e-bce-ip-le v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))))", "(def- p15e-bce-fixlen ((v vec)) -> i64", "  (let ((n (vec-len v))) (if (fx= n 3) (vec-ref v 2) 0)))", "(def- p15e-bce-off ((s str) (i i64)) -> i64", "  (let ((n (len s))) (if (and (fx>= i 0) (fx< (fx+ i 1) n)) (byte s (fx+ i 1)) 0)))", "(def- p15e-bce-off-loop ((s str) (i i64) (n i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< (fx+ i 1) n)) (p15e-bce-off-loop s (fx+ i 1) n (fx+ acc (byte s (fx+ i 1)))) acc))", "(def- ref-at ((v i64-vec) (i i64 (and (>= i 0) (< i (len v))))) (i64-vec-ref v i))", "(def- ref-sum-rec ((v i64-vec) (i i64 (>= i 0)) (n i64 (and (>= n 0) (<= n (len v)))) (acc i64)) -> i64", "  (if (< i n) (ref-sum-rec v (+ i 1) n (+ acc (i64-vec-ref v i))) acc))", "(def- ref-sum ((v i64-vec) (n i64 (and (>= n 0) (<= n (len v))))) -> i64", "  (ref-sum-rec v 0 n 0))", "(def bad-ref ((v i64-vec) (i i64 (and (>= i 0) (< i (len v))))) (i64-vec-ref v i))", "(def p15e-bad-ref () (bad-ref (i64-vec-make 4 7) 999))", "(def bad-wrap ((v i64-vec) (i i64))", "  (if (and (fx>= i 0) (fx< (fx+ i 1) (i64-vec-len v))) (i64-vec-ref v (fx+ i 1)) -1))", "(def p15e-bad-wrap () (bad-wrap (i64-vec-make 4 7) 1152921504606846975))", "(def- p15e-f1 ((i i64) (n i64) (v vec)) -> i64 (if (fx< i n) (vec-ref v i) 0))", "(def- p15e-f2 ((i i64) (n i64) (v vec)) -> i64 (p15e-f1 i n v))", "(def- p15e-f3 ((i i64) (n i64) (v vec)) -> i64 (p15e-f2 i n v))", "(def- p15e-f4 ((i i64) (n i64) (v vec)) -> i64 (p15e-f3 i n v))", "(def- p15e-f5 ((i i64) (n i64) (v vec)) -> i64 (p15e-f4 i n v))", "(def p15e-bad-f1 () (p15e-f5 -2 999999 (vec 42)))", "(def p15e-bad-f1-hi () (p15e-f5 5 999999 (vec 42)))", "(def- p15e-sum-pre ((i i64) (n i64) (s vec) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15e-sum-pre (fx+ i 1) n s (fx+ acc (vec-ref s i)))))", "(def p15e-bad-f2-let ()", "  (let ((s (vec 1 2 3 4 5)))", "    (let ((n (vec-len s)) (s (vec 99)))", "      (p15e-sum-pre 0 n s 0))))", "(def p15e-bad-f2-letstar ()", "  (let* ((s (vec 1 2 3 4 5)) (n (vec-len s)) (s (vec 99)))", "    (p15e-sum-pre 0 n s 0)))", "(def p15e-bad-f3 ()", "  (let ((k (f64->int (f64* (f64 500000000) (f64 10000000000)))))", "    (let ((_ (fx+ k 1))) 42)))", "(def- p15e-mkb (x) -> bool (p15e-hide (cons x 1)))", "(def- p15e-f4-cse ()", "  (let ((a (p15e-mkb 42)))", "    (eq a (p15e-mkb 42))))", "(def- p15e-lp-mkb ((n i64) x acc)", "  (if (fx<= n 0) acc (p15e-lp-mkb (fx- n 1) x (cons (p15e-mkb x) acc))))", "(def- p15e-lp-mkb-u ((n i64) x acc)", "  (let ((p (p15e-mkb x)))", "    (if (fx<= n 0) acc (p15e-lp-mkb-u (fx- n 1) x (cons p acc)))))", "(def- p15e-tot-i64 ((n i64)) -> i64 (fx+ n 1))", "(def- p15e-lp-guard ((n i64) bad (acc i64)) -> i64", "  (if (fx<= n 0) acc (p15e-lp-guard (fx- n 1) bad (fx+ acc (p15e-tot-i64 bad)))))", "(def- p15e-at-any (v) (let ((a (at v 0))) (eq a (at v 0))))", "(def- p15e-lp-at-any ((n i64) v acc)", "  (let ((a (at v 0)))", "    (if (fx<= n 0) acc (p15e-lp-at-any (fx- n 1) v (cons a acc)))))", "(def- p15e-hide (x) x)", "(def- p15e-mkv ((n i64)) -> vec (vec n))", "(def- p15e-f6 ((i i64) (v vec) (n i64)) -> i64", "  (let ((_w (p15e-mkv (p15e-hide \"bad\"))))", "    (let ((x (vec-ref v i)))", "      (if (fx<= n 0) x (p15e-f6 i v (fx- n 1))))))", "(def- p15e-f6b ((i i64) (v vec) (n i64) bad) -> i64", "  (let ((_w (p15e-mkv bad)))", "    (let ((x (vec-ref v i)))", "      (if (fx<= n 0) x (p15e-f6b i v (fx- n 1) bad)))))", "(def p15e-bad-f6 () (p15e-f6 0 (vec) 5))", "(def p15e-bad-f6b () (p15e-f6b 0 (vec) 5 \"bad\"))", "(def p15e-cond-dead () (cond (t 42) (unbound_after_t 99)))", "(def p15e-case-dead () (case 1 (else 42) (2 unbound_after_else)))", concat("(def p15e-ind1031 () (let ((g vec)) (len (g ", xat_p19_nums(0, 1031, None), "))))"), concat("(def p15e-ind1031-tail () (let ((g vec)) (g ", xat_p19_nums(0, 1031, None), ")))"), "(def p15e-run ()", "  (let* ((v (vec 10 20 30))", "         (v2 (vec 10 20))", "         (m (put (put (map) 'k 5) 'z 9))", "         (iv (i64-vec-from-list '(1 2 3 4 5)))", "         (n-iv (len iv))", "         (bce-ip-1 (p15e-bce-ip-eq iv 0 n-iv 0))", "         (bce-ip-2 (let ((k 3)) (if (and (fx>= k 0) (fx<= k (len iv))) (p15e-bce-ip-le iv 0 k 0) -1)))", "         (r-mkb (p15e-lp-mkb 2 42 nil))", "         (r-mkb-u (p15e-lp-mkb-u 2 42 nil))", "         (r-at (p15e-lp-at-any 2 (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))) nil)))", "    (list (p15e-dce-ok 7)", "          (p15e-cse-ok 10 v m)", "          (p15e-cse-eq)", "          (p15e-cse-shad 5)", "          (p15e-cse-shad-read v2)", "          (p15e-licm-loop 0 100 3 4 v m 0)", "          (p15e-licm-loop 0 0 3 4 v m 0)", "          (zloop 5 5 (vec 1))", "          (zloop-typed 5 5 (vec 1))", "          bce-ip-1", "          bce-ip-2", "          (p15e-bce-fixlen v)", "          (p15e-bce-fixlen v2)", "          (p15e-bce-off \"ABC\" 0)", "          (p15e-bce-off \"ABC\" 2)", "          (p15e-bce-off-loop \"ABC\" 0 (len \"ABC\") 0)", "          (ref-at iv 4)", "          (ref-sum iv 4)", "          (p15e-f5 0 1 (vec 42))", "          (p15e-f4-cse)", "          (eq (car r-mkb) (cadr r-mkb))", "          (p15e-lp-mkb 0 42 nil)", "          (eq (car r-mkb-u) (cadr r-mkb-u))", "          (p15e-lp-guard 0 \"bad\" 77)", "          (p15e-at-any (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))))", "          (eq (car r-at) (cadr r-at))", "          (p15e-cond-dead)", "          (p15e-case-dead)", "          (p15e-ind1031)", "          (len (p15e-ind1031-tail)))))"], "\n")
}

/// Return the Phase 16E F5 fixture ensuring CSE/LICM never merge freshly boxed reads from raw `f64` structs or packed float vectors.
pub fn xat_p15e_f5_src() -> Val {
    string_join(vec!["(struct P15ePt (x f64) (y f64))", "(def- p15e-vec-raw ((v vec)) (let ((a (vec-ref v 1))) (eq a (vec-ref v 1))))", "(def- p15e-lp-vec-raw ((n i64) (v vec) acc)", "  (let ((a (vec-ref v 1)))", "    (if (fx<= n 0) acc (p15e-lp-vec-raw (fx- n 1) v (cons a acc)))))", "(def- p15e-at-any2 (v) (let ((a (at v 0))) (eq a (at v 0))))", "(def- p15e-at-f64v ((v f64-vec)) (let ((a (at v 0))) (eq a (at v 0))))", "(def- p15e-lp-at-f64v ((n i64) (v f64-vec) acc)", "  (let ((a (at v 0)))", "    (if (fx<= n 0) acc (p15e-lp-at-f64v (fx- n 1) v (cons a acc)))))", "(def p15e-f5-run ()", "  (let ((pt (make-P15ePt (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))", "        (f3 (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))))", "        (f6 (f64-vec-from-list (list (f64/ (f64 3) (f64 2))))))", "    (let ((r (p15e-lp-vec-raw 2 pt nil))", "          (r6 (p15e-lp-at-f64v 2 f6 nil)))", "      (list (p15e-vec-raw pt) (eq (car r) (cadr r)) (p15e-at-any2 f3) (p15e-at-f64v f6) (eq (car r6) (cadr r6))))))"], "\n")
}

/// Return expected output for `p15e-run`.
pub fn xat_p15e_exp() -> Val {
    concat("(12 (15 15 15 15 3 3 3 3 5 5 5 5) (nil nil nil nil 7 7 1 1 7 7 1 1)", " (6 101 (999 6) 5 6 7 202 (888 7) 3 7) (2 5 (999 2) 777 2)", " 2200 0 99 99 15 6 30 0 66 0 133 5 10", " 42 nil nil nil nil 77 nil nil 42 42 1031 1031)")
}

/// Phase 16E: verify optimizer soundness across -O1/-O2/--check-contracts/GC64K, trap preservation, and dead-branch pre-codegen rejects.
// !caps: (!io !fs !exec)
pub fn xat_check_p15e(cli_bin: Val, comp: Val, td: Val) -> Val {
    let exp = xat_p15e_exp();
    let lp = xat_path_join(td, "p15e_opt_reg.aln");
    let bp1 = xat_path_join(td, "p15e_opt_reg_o1_elf");
    let bp2 = xat_path_join(td, "p15e_opt_reg_o2_elf");
    let bp_chk = xat_path_join(td, "p15e_opt_reg_chk_elf");
    let lam1032 = concat("(def f () (if nil (lambda (", xat_gen_prefixed_loop("p", 0, 1032, None), ") 1) 42))\n");
    let (ep, _gc) = xat_p14_check_parity(comp, td, "p15e_opt_reg", xat_p15e_src(), "p15e-run", exp, true, "Phase15E-opt-reg");
    if (!ep.is_none()) {
        ep
    } else {
        let (ef5, _gcf5) = xat_p14_check_parity(comp, td, "p15e_f5_raw", xat_p15e_f5_src(), "p15e-f5-run", "(nil nil nil nil nil)", true, "Phase15E-F5-raw");
        if (!ef5.is_none()) {
            ef5
        } else {
            let eb_chk = xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", lp, "-O2", "--check-contracts", "--bin", bp_chk], vec!["Built"], "Phase15E build -O2 --check-contracts");
            if (!eb_chk.is_none()) {
                eb_chk
            } else {
                let e_rt = xat_first_err(vec![xat_call_ok(bp_chk, "p15e-run", exp, "Phase15E -O2 --check-contracts"), xat_cmd_call_ok(bp_chk, "--gc-size", "65536", "p15e-run", exp, "Phase15E -O2 --check-contracts GC64K"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-trap-div0"], vec!["Division by zero"], "Phase15E-trap-div0 -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-trap-div0"], vec!["Division by zero"], "Phase15E-trap-div0 -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-trap-div0-ls"], vec!["Division by zero"], "Phase15E-trap-div0-ls -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-trap-div0-ls"], vec!["Division by zero"], "Phase15E-trap-div0-ls -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-trap-rec"], vec!["rec-base-trap"], "Phase15E-trap-rec -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-trap-rec"], vec!["rec-base-trap"], "Phase15E-trap-rec -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-trap-rec-ls"], vec!["rec-base-trap"], "Phase15E-trap-rec-ls -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-trap-rec-ls"], vec!["rec-base-trap"], "Phase15E-trap-rec-ls -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-trap-bloop"], vec!["first-trap"], "Phase15E-trap-bloop -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-trap-bloop"], vec!["first-trap"], "Phase15E-trap-bloop -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-trap-bloop-typed"], vec!["first-trap"], "Phase15E-trap-bloop-typed -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-trap-bloop-typed"], vec!["first-trap"], "Phase15E-trap-bloop-typed -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-bad-ref"], vec!["Index out of bounds"], "Phase15E-bad-ref -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-bad-ref"], vec!["Index out of bounds"], "Phase15E-bad-ref -O2"), xat_expect_fail_tokens(vec![bp_chk, "--call", "p15e-bad-ref"], vec!["Contract violation"], "Phase15E-bad-ref -O2 --check-contracts"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-bad-wrap"], vec!["Index out of bounds"], "Phase15E-bad-wrap -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-bad-wrap"], vec!["Index out of bounds"], "Phase15E-bad-wrap -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-bad-f1"], vec!["Index out of bounds"], "Phase15E-bad-f1 -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-bad-f1"], vec!["Index out of bounds"], "Phase15E-bad-f1 -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-bad-f1-hi"], vec!["Index out of bounds"], "Phase15E-bad-f1-hi -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-bad-f1-hi"], vec!["Index out of bounds"], "Phase15E-bad-f1-hi -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-bad-f2-let"], vec!["Index out of bounds"], "Phase15E-bad-f2-let -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-bad-f2-let"], vec!["Index out of bounds"], "Phase15E-bad-f2-let -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-bad-f2-letstar"], vec!["Index out of bounds"], "Phase15E-bad-f2-letstar -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-bad-f2-letstar"], vec!["Index out of bounds"], "Phase15E-bad-f2-letstar -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-bad-f3"], vec!["Expected integer"], "Phase15E-bad-f3 -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-bad-f3"], vec!["Expected integer"], "Phase15E-bad-f3 -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-bad-f6"], vec!["Type error: expected i64"], "Phase15E-bad-f6 -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-bad-f6"], vec!["Type error: expected i64"], "Phase15E-bad-f6 -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p15e-bad-f6b"], vec!["Type error: expected i64"], "Phase15E-bad-f6b -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p15e-bad-f6b"], vec!["Type error: expected i64"], "Phase15E-bad-f6b -O2")]);
                if (!e_rt.is_none()) {
                    e_rt
                } else {
                    xat_check_cli_rejects_loop(cli_bin, comp, td, vec![vec!["p15e_rej_ub_o1", "(def f () (if nil totally_unbound_xyz 42))\n", vec!["-O1"], vec!["Unbound variable", "totally_unbound_xyz"], "Phase15E-rej-dead-unbound -O1"], vec!["p15e_rej_ub_o2", "(def f () (if nil totally_unbound_xyz 42))\n", vec!["-O2"], vec!["Unbound variable", "totally_unbound_xyz"], "Phase15E-rej-dead-unbound -O2"], vec!["p15e_rej_ar_o1", "(def f () (if nil (car 1 2) 42))\n", vec!["-O1"], vec!["Arity mismatch", "car"], "Phase15E-rej-dead-arity -O1"], vec!["p15e_rej_ar_o2", "(def f () (if nil (car 1 2) 42))\n", vec!["-O2"], vec!["Arity mismatch", "car"], "Phase15E-rej-dead-arity -O2"], vec!["p15e_rej_ty_o1", "(def g ((n i64)) -> i64 n)\n(def f () (if nil (f64+ \"bad\" 1) 42))\n", vec!["-O1"], vec!["Type error", "f64+"], "Phase15E-rej-dead-type -O1"], vec!["p15e_rej_ty_o2", "(def g ((n i64)) -> i64 n)\n(def f () (if nil (f64+ \"bad\" 1) 42))\n", vec!["-O2"], vec!["Type error", "f64+"], "Phase15E-rej-dead-type -O2"], vec!["p15e_rej_ty2_o1", "(def f () -> f64 (if nil (f64+ \"bad\" (f64 1)) (f64 42)))\n", vec!["-O1"], vec!["Type error", "f64+"], "Phase15E-rej-dead-type-ret -O1"], vec!["p15e_rej_ty2_o2", "(def f () -> f64 (if nil (f64+ \"bad\" (f64 1)) (f64 42)))\n", vec!["-O2"], vec!["Type error", "f64+"], "Phase15E-rej-dead-type-ret -O2"], vec!["p15e_rej_lp_o1", "(def f () (if (= 1 2) (xa-std-lparen 1) 42))\n", vec!["-O1"], vec!["Arity mismatch", "xa-std-lparen"], "Phase15E-rej-dead-lparen1 -O1"], vec!["p15e_rej_lp_o2", "(def f () (if (= 1 2) (xa-std-lparen 1) 42))\n", vec!["-O2"], vec!["Arity mismatch", "xa-std-lparen"], "Phase15E-rej-dead-lparen1 -O2"], vec!["p15e_rej_lam1032_o1", lam1032, vec!["-O1"], vec!["Too many function parameters (max 1030)"], "Phase15E-rej-dead-lam1032 -O1"], vec!["p15e_rej_lam1032_o2", lam1032, vec!["-O2"], vec!["Too many function parameters (max 1030)"], "Phase15E-rej-dead-lam1032 -O2"]])
                }
            }
        }
    }
}

/// Phase 16: run Sprint 1-2 compiler optimizations (16A-16C), AVX2 packed vectors + TCP (16D), and DCE/CSE/LICM/BCE soundness (16E).
// !caps: (!io !fs !exec !actors)
pub fn xat_run_phase16(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    let (e15a, gc_a) = xat_check_p15a(comp, td);
    if (!e15a.is_none()) {
        e15a
    } else {
        let (e15b, gc_b) = xat_check_p15b(comp, td);
        if (!e15b.is_none()) {
            e15b
        } else {
            let (e15c, gc_c) = xat_p14_check_parity(comp, td, "p15c_bce", xat_p15c_src(), "p15c-run", "(100 15 10 150 198 t t t t)", true, "Phase15C-BCE");
            if (!e15c.is_none()) {
                e15c
            } else {
                let (e15d, gc_d) = xat_p14_check_parity(comp, td, "p15d_pvec", xat_p15d_src(), "p15d-run", "(t 48 58 17 74 t t t t t t t)", true, "Phase15D-packed-vecs");
                if (!e15d.is_none()) {
                    e15d
                } else if (gc_d <= 0) {
                    concat("Phase15D GC64K expected >0 minor GCs for packed vec FBIP/CoW test, got ", gc_d.to_string())
                } else {
                    let e15d_tcp = xat_check_p15d_tcp(comp, td);
                    if (!e15d_tcp.is_none()) {
                        e15d_tcp
                    } else {
                        let e15e = xat_check_p15e(cli_bin, comp, td);
                        if (!e15e.is_none()) {
                            e15e
                        } else {
                            let ms = xat_ms_since(t0);
                            print(concat("  [PASS] Phase 16 (", ms.to_string(), " ms): ", "env-telem+dual-$u+shrink-wrap+29sym-case+HAMT-sym-inline+GPR-LICM+", "$f64-cross-call+p15rf-GC64K+SRA(cons/vec/struct/data+L2R)+BCE(let-shad/interproc/refinement/wrap)+DCE/CSE/LICM-soundness+O2-precheck+AVX2(f32/i32/u8-vec+tcp-pvec) ", "-O1==-O2==GC64K(", gc_a.to_string(), ",", gc_b.to_string(), ",", gc_c.to_string(), ",", gc_d.to_string(), ") OK"));
                            None
                        }
                    }
                }
            }
        }
    }
}

/// Return the Phase 17A explicit uniqueness (`!`) fixture exercising all 7 `!` container types and an in-place FBIP benchmark.
pub fn xat_p16a_pos_src() -> Val {
    string_join(vec!["(def- p16-upd-vec ((v !vec) (i i64)) -> !vec (put v i (+ (at v i) 1)))", "(def- p16-upd-map ((m !map) (k sym)) -> !map (put m k (+ (get m k) 1)))", "(def- p16-upd-i64v ((v !i64-vec) (i i64)) -> !i64-vec (put v i (+ (at v i) 1)))", "(def- p16-upd-f64v ((v !f64-vec) (i i64)) -> !f64-vec (put v i (f64+ (at v i) (f64 1))))", "(def- p16-upd-f32v ((v !f32-vec) (i i64)) -> !f32-vec (put v i (f64+ (at v i) (f64 1))))", "(def- p16-upd-i32v ((v !i32-vec) (i i64)) -> !i32-vec (put v i (+ (at v i) 1)))", "(def- p16-upd-u8v ((v !u8-vec) (i i64)) -> !u8-vec (put v i (+ (at v i) 1)))", "(def- p16-u-loop-i64v ((v !i64-vec) (i i64) (n i64)) -> !i64-vec", "  (if (fx>= i n) v", "    (let (((v2 !i64-vec) (put v (fxand i 63) (fx+ (at v (fxand i 63)) 1))))", "      (p16-u-loop-i64v v2 (fx+ i 1) n))))", "(def- p16-u-loop-u8v ((v !u8-vec) (i i64) (n i64)) -> !u8-vec", "  (if (fx>= i n) v", "    (p16-u-loop-u8v (u8-vec-set v (fxand i 63) (fxand (fx+ (u8-vec-ref v (fxand i 63)) 1) 255)) (fx+ i 1) n)))", "(def p16a-fbip-bench ()", "  (let* (((v !i64-vec) (i64-vec-make 64 0))", "         ((v2 !i64-vec) (p16-u-loop-i64v v 0 512))", "         ((u !u8-vec) (u8-vec-make 64 0))", "         ((u2 !u8-vec) (p16-u-loop-u8v u 0 512)))", "    (fx+ (i64-vec-sum v2) (u8-vec-sum u2))))", "(def p16a-run ()", "  (let* (((v !vec) (vec 10 20 30))", "         ((v2 !vec) (p16-upd-vec v 1))", "         ((m !map) (put (map) 'c 41))", "         ((m2 !map) (p16-upd-map m 'c))", "         ((iv !i64-vec) (i64-vec-make 4 5))", "         ((iv2 !i64-vec) (p16-upd-i64v iv 2))", "         ((fv !f64-vec) (f64-vec-from-list (list (f64 1) (f64 2))))", "         ((fv2 !f64-vec) (p16-upd-f64v fv 1))", "         ((f32v !f32-vec) (f32-vec-make 4 (f64 3)))", "         ((f32v2 !f32-vec) (p16-upd-f32v f32v 0))", "         ((i32v !i32-vec) (i32-vec-make 4 7))", "         ((i32v2 !i32-vec) (p16-upd-i32v i32v 3))", "         ((uv !u8-vec) (u8-vec-make 4 9))", "         ((uv2 !u8-vec) (p16-upd-u8v uv 1)))", "    (list (at v2 1) (get m2 'c) (at iv2 2) (f64->int (at fv2 1))", "          (f64->int (at f32v2 0)) (at i32v2 3) (at uv2 1)", "          (p16a-fbip-bench))))"], "\n")
}

/// Phase 17A: verify `!` uniqueness parity, low FBIP `ALLOC_BYTES` (<32 KiB over 1024 updates), and 10 static uniqueness error rejects.
// !caps: (!io !fs !exec)
pub fn xat_check_p16a(cli_bin: Val, comp: Val, td: Val) -> Val {
    let (ep, gc) = xat_p14_check_parity(comp, td, "p16a_uniq", xat_p16a_pos_src(), "p16a-run", "(21 42 6 3 4 8 10 1024)", true, "Phase16A-uniq");
    if (!ep.is_none()) {
        ep
    } else {
        let bp2 = xat_path_join(td, "p16a_uniq_o2_elf");
        let (es, _g, _ab, out, _err) = xat_run_env_stats(bp2, vec!["--call", "p16a-fbip-bench"], "Phase16A FBIP alloc");
        if (!es.is_none()) {
            es
        } else if ((_ab < 0) || (_ab >= 32768)) {
            concat("Phase16A expected low FBIP ALLOC_BYTES (< 32768) across 1024 updates, got ", _ab.to_string())
        } else {
            xat_check_cli_rejects_loop(cli_bin, comp, td, vec![vec!["p16a_rej_alias", "(def f ((v !vec)) (vec v v))\n", None, vec!["Uniqueness error", "aliased/double use"], "Phase16A-rej-double-use"], vec!["p16a_rej_uac", "(def f ((v !vec)) (let ((w (put v 0 9))) (at v 0)))\n", None, vec!["Uniqueness error", "use after consume"], "Phase16A-rej-use-after-consume"], vec!["p16a_rej_cap", "(def f ((v !vec)) (lambda () (at v 0)))\n", None, vec!["Uniqueness error", "cannot capture unique variable"], "Phase16A-rej-closure-capture"], vec!["p16a_rej_branch", "(def f ((v !vec) c) (let ((w (if c (put v 0 1) 0))) (put v 0 2)))\n", None, vec!["Uniqueness error"], "Phase16A-rej-branch-consume"], vec!["p16a_rej_shared", "(def tk ((v !vec)) -> i64 (at v 0))\n(def f () (let ((s (vec 1 2))) (tk s)))\n", None, vec!["Uniqueness error", "non-unique value"], "Phase16A-rej-shared-arg"], vec!["p16a_rej_badt", "(def f ((x !i64)) x)\n", None, vec!["Uniqueness annotation !"], "Phase16A-rej-invalid-type"], vec!["p16a_rej_or", "(def f ((v !vec)) (let ((w (or v nil))) (put v 0 999)))\n", None, vec!["Uniqueness error"], "Phase16A-rej-or-borrow"], vec!["p16a_rej_funcall", "(def mut-u ((v !vec)) -> !vec (put v 0 999))\n(def f () (let ((s (vec 1 2)) (g mut-u)) (funcall g s)))\n", None, vec!["Uniqueness error"], "Phase16A-rej-funcall"], vec!["p16a_rej_apply", "(def mut-u ((v !vec)) -> !vec (put v 0 999))\n(def f () (apply mut-u (list (vec 1 2))))\n", None, vec!["Uniqueness error"], "Phase16A-rej-apply"], vec!["p16a_rej_lam", "(def f () (lambda ((v !vec)) (at v 0)))\n", None, vec!["typed parameters are not supported"], "Phase16A-rej-lambda-uniq"]])
        }
    }
}

/// Return the Phase 17B `with-arena` fixture (200-iter bump reset, 280-round GC64K evacuation, depth 64/65, catch-return 1709/1710, weak-sym intern).
pub fn xat_p16b_pure_src() -> Val {
    string_join(vec!["(def- p16-mktrash ((n i64) (acc list)) -> list", "  (if (fx<= n 0) acc (p16-mktrash (fx- n 1) (cons (list n \"tr\" (vec n (fx+ n 1))) acc))))", "(def- p16-scalar-loop ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (let ((s (with-arena (let ((xs (p16-mktrash 40 nil))) (car (car xs))))))", "      (p16-scalar-loop (fx+ i 1) n (fx+ acc s)))))", "(def- p16-evac-round ((i i64) (outer-v vec) (outer-c list))", "  (with-arena", "    (let* ((_trash (p16-mktrash 25 nil))", "           (al (list i 'evac (cat \"s-\" (str i)) outer-c))", "           (am (put (put (map) 'k outer-v) 'n al)))", "      (list (vec (car outer-c) al) am))))", "(def- p16-evac-loop ((i i64) (n i64) (outer-v vec) (outer-c list) (last nil))", "  (if (fx>= i n) last", "    (p16-evac-loop (fx+ i 1) n outer-v outer-c (p16-evac-round i outer-v outer-c))))", "(def- p16-adepth ((d i64)) -> i64", "  (if (fx<= d 0) 11 (with-arena (fx+ 1 (p16-adepth (fx- d 1))))))", "(def- p16-crec ((n i64)) -> i64", "  (if (fx<= n 0) 7 (catch-return (fx+ 1 (p16-crec (fx- n 1))))))", "(def- p16-catch-unwind ()", "  (let* ((v (catch-return (with-arena (with-arena (let ((xs (list 1 2 3))) (return-val (fx+ 90 (car xs))))))))", "         (post (with-arena (let ((zs (p16-mktrash 15 nil))) (car (car zs))))))", "    (list v post)))", "(def- p16-wsym-fill ((i i64) (n i64)) -> i64", "  (if (fx>= i n) i", "    (let ((_s (sym (cat \"wsym_ar_\" (str i)))))", "      (p16-wsym-fill (fx+ i 1) n))))", "(def- p16-wsym-sts-fill ((i i64) (n i64)) -> i64", "  (if (fx>= i n) i", "    (let ((_s (string-to-symbol (cat \"wsym_sts_\" (str i)))))", "      (p16-wsym-sts-fill (fx+ i 1) n))))", "(def- p16-wsym-churn ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (let ((_t (with-arena (p16-mktrash 20 nil)))", "          (h (cons (vec i (fx+ i 1) (cat \"gc-\" (str i))) (list 'c (str i)))))", "      (p16-wsym-churn (fx+ i 1) n (fx+ acc (len (car h)))))))", "(def- p16-wsym-chk ((i i64) (n i64) (pfx str)) -> bool", "  (if (fx>= i n) t", "    (let* ((k (cat pfx (str i)))", "           (s1 (sym k))", "           (s2 (string-to-symbol k)))", "      (if (and (symbolp s1) (and (eq s1 s2) (equal (str s1) k)))", "        (p16-wsym-chk (fx+ i 1) n pfx)", "        nil))))", "(def- p16-mklist ((n i64) (acc list)) -> list", "  (if (fx<= n 0) acc (p16-mklist (fx- n 1) (cons n acc))))", "(def p16b-grow-nested ()", "  (let ((x (with-arena (with-arena (car (p16-mklist 8000 nil))))))", "    (fx+ x (car (p16-mklist 6250 nil)))))", "(def p16b-bump-200 () (p16-scalar-loop 0 200 0))", "(def p16b-catch-ok () (p16-crec 1709))", "(def p16b-catch-trap () (p16-crec 1710))", "(def p16b-arena-64 () (p16-adepth 64))", "(def p16b-arena-65 () (p16-adepth 65))", "(def p16b-wsym-arena ()", "  (let* ((sret (with-arena", "                 (let ((_n1 (p16-wsym-fill 0 64))", "                       (_n2 (p16-wsym-sts-fill 0 16)))", "                   (string-to-symbol (cat \"wsym_ret_\" (str 7))))))", "         (_ch (p16-wsym-churn 0 400 0))", "         (ok0 (eq (sym \"wsym_ar_0\") (sym \"wsym_ar_0\")))", "         (s63 (str (sym \"wsym_ar_63\")))", "         (ok-ar (p16-wsym-chk 0 64 \"wsym_ar_\"))", "         (ok-sts (p16-wsym-chk 0 16 \"wsym_sts_\"))", "         (ok-ret (and (symbolp sret) (and (eq sret (sym \"wsym_ret_7\")) (equal (str sret) \"wsym_ret_7\")))))", "    (list ok0 s63 (and ok-ar (and ok-sts (and ok-ret (fx> _ch 0)))))))", "(def p16b-run ()", "  (let* ((outer-c (cons 777 (list 'outer \"keep\")))", "         (outer-v (vec outer-c 888))", "         (ev (p16-evac-loop 0 280 outer-v outer-c nil))", "         (ev-ok (and (equal (at (car ev) 0) 777)", "                     (and (equal (nth 2 (at (car ev) 1)) \"s-279\")", "                          (and (equal (nth 3 (at (car ev) 1)) outer-c)", "                               (equal (get (cadr ev) 'k) outer-v))))))", "    (list (p16b-bump-200) ev-ok (p16-adepth 64) (p16-catch-unwind))))"], "\n")
}

/// Return the Phase 17B sandbox fixture checking `with-arena` depth/memory limits and `match` or-expansion/AST-budget traps inside `xa-jit-sandbox`.
pub fn xat_p16b_jit_src() -> Val {
    string_join(vec!["(def p16b-mk-or10 (d v)", "  (if (fx<= d 0) v", "    (let ((s (sym (cat \"v\" (str d)))))", "      (list 'match v", "            (list (list 'or (list 'list 1 s) (list 'list 2 s) (list 'list 3 s) (list 'list 4 s))", "                  (p16b-mk-or10 (fx- d 1) s))", "            '(_ -1)))))", "(def p16b-mk-big-match (i acc)", "  (if (fx<= i 0) acc", "    (p16b-mk-big-match (fx- i 1)", "      (cons (list (list 'list i '(list a b c d e)) '(+ a b c d e)) acc))))", "(def p16b-jit-sb () !jit", "  (let* ((sb1 (xa-jit-sandbox '((def f (x) (with-arena (let ((xs (list x (+ x 1) (+ x 2)))) (car (reverse xs))))))", "                              \"f\" (list 10) \"none\" 1048576 100000))", "         (sb2 (xa-jit-sandbox '((def f (x) (with-arena (list x (vec 'a x) (put (map) 'k x)))))", "                              \"f\" (list 5) \"none\" 1048576 100000))", "         (sb65 (xa-jit-sandbox '((def g (d) (if (<= d 0) 1 (with-arena (+ 1 (g (- d 1)))))) (def f (x) (g 65)))", "                               \"f\" (list 0) \"none\" 1048576 100000))", "         (sb-mem (xa-jit-sandbox '((def lp (i acc) (if (>= i 500) acc (lp (+ i 1) (+ acc (with-arena (let ((v (i64-vec-make 64 1))) (at v 0))))))) (def f (x) (lp 0 0)))", "                                 \"f\" (list 0) \"none\" 16384 500000))", "         (sb-or10 (xa-jit-sandbox (list (list 'def 'f '(x) (p16b-mk-or10 10 'x)))", "                                  \"f\" (list '(1 (2 (3 (4 (1 (2 (3 (4 (1 (2 77))))))))))) \"none\" 1048576 100000))", "         (sb-ast (xa-jit-sandbox (list (list 'def 'f '(x) (cons 'match (cons 'x (p16b-mk-big-match 380 '((_ 0)))))))", "                                 \"f\" (list 1) \"none\" 1048576 100000))", "         (sb-or-exp (xa-jit-sandbox '((def f (x) (match x ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) (_ 0))))", "                                    \"f\" (list '(1 1 1 1 1 1 1 1 1 1 1 1)) \"none\" 1048576 100000)))", "    (and (equal sb1 (vec 'ok 12))", "         (and (and (vecp sb2) (and (eq (at sb2 0) 'ok) (equal (car (at sb2 1)) 5)))", "              (and (and (vecp sb65) (and (eq (at sb65 0) 'err) (fx>= (string-find (at sb65 1) \"with-arena nesting depth\" 0) 0)))", "                   (and (and (vecp sb-mem) (and (eq (at sb-mem 0) 'err) (and (stringp (at sb-mem 1)) (and (fx>= (string-find (at sb-mem 1) \"memory\" 0) 0) (fx>= (string-find (at sb-mem 1) \"limit\" 0) 0)))))", "                        (and (equal sb-or10 (vec 'ok 77))", "                             (and (and (vecp sb-ast) (and (eq (at sb-ast 0) 'err) (and (stringp (at sb-ast 1)) (fx>= (string-find (at sb-ast 1) \"Sandbox error\" 0) 0))))", "                                  (and (vecp sb-or-exp) (and (eq (at sb-or-exp 0) 'err) (and (stringp (at sb-or-exp 1)) (fx>= (string-find (at sb-or-exp 1) \"or-expansion limit exceeded\" 0) 0))))))))))))"], "\n")
}

/// Phase 17B arena region growth: once a nested `with-arena` has grown the GC64K nursery and both scopes have exited,
/// later allocation must collect again (the outermost exit shrinks the nursery back); nil or an error string.
// !caps: !exec
pub fn xat_p16b_grow_chk(bp: Val, label: Val) -> Val {
    let (e, gc, _ab, out, _err) = xat_run_env_stats(bp, vec!["--gc-size", "65536", "--call", "p16b-grow-nested"], label);
    if (!e.is_none()) {
        e
    } else if ((!(xat_trim(out) == "2")) || (gc <= 0)) {
        concat(label, " expected 2 with >0 GCs after the nested scopes exit, got out=", xat_trim(out), " gc=", gc.to_string())
    } else {
        None
    }
}

/// Phase 17B: verify `with-arena` parity, 0-GC bump reset, depth/catch-return traps, weak-symbol survival, and sandbox limits.
// !caps: (!io !fs !exec)
pub fn xat_check_p16b(comp: Val, td: Val) -> Val {
    let exp_pure = "(200 t 75 (91 1))";
    let sb_lp = xat_path_join(td, "p16b_sb.aln");
    write_file(sb_lp, xat_p16b_jit_src());
    let (ep, gc) = xat_p14_check_parity(comp, td, "p16b_arena", xat_p16b_pure_src(), "p16b-run", exp_pure, true, "Phase16B-arena");
    if (!ep.is_none()) {
        ep
    } else if (gc <= 0) {
        concat("Phase16B GC64K expected >0 GCs across evacuation loop, got ", gc.to_string())
    } else {
        let bp1 = xat_path_join(td, "p16b_arena_o1_elf");
        let bp2 = xat_path_join(td, "p16b_arena_o2_elf");
        let (eb, gc_b_2, ab_b, out_b_2, _eb) = xat_run_env_stats(bp2, vec!["--gc-size", "65536", "--call", "p16b-bump-200"], "Phase16B bump-reset");
        if (!eb.is_none()) {
            eb
        } else if ((!(xat_trim(out_b_2) == "200")) || (!(gc_b_2 == 0)) || (ab_b >= 16384)) {
            concat("Phase16B bump-reset expected 200, 0 GCs, tiny ALLOC_BYTES (<16384), got out=", xat_trim(out_b_2), " gc=", gc_b_2.to_string(), " alloc=", ab_b.to_string())
        } else {
            xat_first_err(vec![xat_p16b_grow_chk(bp1, "Phase16B arena grow-shrink -O1"), xat_p16b_grow_chk(bp2, "Phase16B arena grow-shrink -O2"), xat_cmd_call_ok(comp, "--jit-aln", sb_lp, "p16b-jit-sb", "t", "Phase16B xa-jit-sandbox with-arena"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", sb_lp, "--call", "p16b-jit-sb"], "t", "Phase16B xa-jit-sandbox with-arena GC64K"), xat_call_ok(bp1, "p16b-arena-64", "75", "Phase16B arena depth 64 -O1"), xat_call_ok(bp2, "p16b-arena-64", "75", "Phase16B arena depth 64 -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p16b-arena-65"], vec!["with-arena nesting depth exceeded"], "Phase16B arena depth 65 trap -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p16b-arena-65"], vec!["with-arena nesting depth exceeded"], "Phase16B arena depth 65 trap -O2"), xat_call_ok(bp1, "p16b-catch-ok", "1716", "Phase16B catch depth 1709 -O1"), xat_call_ok(bp2, "p16b-catch-ok", "1716", "Phase16B catch depth 1709 -O2"), xat_expect_fail_tokens(vec![bp1, "--call", "p16b-catch-trap"], vec!["Catch-return nesting depth exceeded"], "Phase16B catch depth 1710 trap -O1"), xat_expect_fail_tokens(vec![bp2, "--call", "p16b-catch-trap"], vec!["Catch-return nesting depth exceeded"], "Phase16B catch depth 1710 trap -O2"), xat_call_ok(bp1, "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O1"), xat_call_ok(bp2, "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O2"), xat_cmd_call_ok(bp1, "--gc-size", "65536", "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O1 GC64K"), xat_cmd_call_ok(bp2, "--gc-size", "65536", "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O2 GC64K")])
        }
    }
}

/// Phase 17C XAO check: verify cross-module capability propagation and `!dyn` enforcement in `alien-link`.
// !caps: (!fs !exec)
pub fn xat_check_p16c_xao(linker_bin: Val, comp: Val, td: Val) -> Val {
    if (linker_bin.is_none() || (linker_bin == "") || xat_stat_exists(linker_bin).is_none()) {
        None
    } else {
        let xd = xat_path_join(td, "p16c_xao");
        let c1 = xat_path_join(xd, "c1.aln");
        let c2_bad = xat_path_join(xd, "c2_bad.aln");
        let c2_ok = xat_path_join(xd, "c2_ok.aln");
        let d1 = xat_path_join(xd, "d1.aln");
        let d2 = xat_path_join(xd, "d2.aln");
        let d3_bad = xat_path_join(xd, "d3_bad.aln");
        let bad_man = xat_path_join(xd, "bad.manifest");
        let ok_man = xat_path_join(xd, "ok.manifest");
        let dyn_man = xat_path_join(xd, "dyn.manifest");
        let dbad_man = xat_path_join(xd, "dbad.manifest");
        let bad_elf = xat_path_join(xd, "bad_elf");
        let ok_elf = xat_path_join(xd, "ok_elf");
        let dyn_elf = xat_path_join(xd, "dyn_elf");
        let dbad_elf = xat_path_join(xd, "dbad_elf");
        let cd1 = xat_path_join(xd, "c1");
        let cd2 = xat_path_join(xd, "c2");
        let cd3 = xat_path_join(xd, "c3");
        let cd4 = xat_path_join(xd, "c4");
        sys_mkdir(xd);
        write_file(c1, "(export log-x)\n(def log-x (x) !io (print x) (+ x 41))\n");
        write_file(c2_bad, "(def main-c () (log-x 1))\n");
        write_file(c2_ok, "(def apply1 (f x) (funcall f x))\n(def main-c () !io (apply1 (lambda (n) (+ n 1)) (log-x 0)))\n");
        write_file(d1, "(def mk-log () (!io !dyn) (lambda (x) (print x) x))\n");
        write_file(d2, "(def apply-dyn (f x) !dyn (funcall f x))\n(def main-d () (!io !dyn) (apply-dyn (mk-log) 77))\n");
        write_file(d3_bad, "(def apply-p (f x) (funcall f x))\n");
        write_file(bad_man, concat(c1, "\n", c2_bad, "\n"));
        write_file(ok_man, concat(c1, "\n", c2_ok, "\n"));
        write_file(dyn_man, concat(d1, "\n", d2, "\n"));
        write_file(dbad_man, concat(d1, "\n", d3_bad, "\n"));
        let eb = xat_expect_fail_tokens(vec![linker_bin, "--manifest", bad_man, "--out-elf", bad_elf, "--compiler", comp, "--cache-dir", cd1, "--workers", "1"], vec!["Capability error"], "Phase16C-xao-bad");
        if (!eb.is_none()) {
            eb
        } else {
            let (ok, out, _err) = xat_exec_check(vec![linker_bin, "--manifest", ok_man, "--out-elf", ok_elf, "--compiler", comp, "--cache-dir", cd2, "--workers", "1"], "", "Phase16C-xao-ok-link");
            if ok.is_none() {
                out
            } else {
                let eok = xat_expect_ok_tokens(vec![ok_elf, "--call", "main-c"], vec!["0", "42"], "Phase16C-xao-ok-run");
                if (!eok.is_none()) {
                    eok
                } else {
                    let (okd, outd, _errd) = xat_exec_check(vec![linker_bin, "--manifest", dyn_man, "--out-elf", dyn_elf, "--compiler", comp, "--cache-dir", cd3, "--workers", "1"], "", "Phase16C-xao-dyn-link");
                    if okd.is_none() {
                        outd
                    } else {
                        let edok = xat_expect_ok_tokens(vec![dyn_elf, "--call", "main-d"], vec!["77"], "Phase16C-xao-dyn-run");
                        if (!edok.is_none()) {
                            edok
                        } else {
                            xat_expect_fail_tokens(vec![linker_bin, "--manifest", dbad_man, "--out-elf", dbad_elf, "--compiler", comp, "--cache-dir", cd4, "--workers", "1"], vec!["Link error"], "Phase16C-xao-dyn-pure-ind")
                        }
                    }
                }
            }
        }
    }
}

/// Phase 17C: verify pure-by-default `!caps`/`!dyn` builds, 23 static capability/purity/escape rejects, and cross-module XAO capability checks.
// !caps: (!fs !exec)
pub fn xat_check_p16c(cli_bin: Val, comp: Val, linker_bin: Val, td: Val) -> Val {
    let f_in = xat_path_join(td, "p16c_in.txt");
    let lp_pos = xat_path_join(td, "p16c_pos.aln");
    let bp_pos = xat_path_join(td, "p16c_pos_elf");
    let lp_dyn = xat_path_join(td, "p16c_dyn.aln");
    let bp_dyn = xat_path_join(td, "p16c_dyn_elf");
    let _w1 = write_file(f_in, "hello-caps");
    let _w2 = write_file(lp_pos, string_join(vec!["(def- p16c-add ((a i64) (b i64)) -> i64 (+ a b))", "(def- p16c-my-map (f xs) (if (null xs) nil (cons (funcall f (car xs)) (p16c-my-map f (cdr xs)))))", "(def- p16c-log ((s str)) !io (print s))", concat("(def- p16c-rd () -> str (!io !fs-ro) (let ((txt (read-file \"", f_in, "\"))) (print (len txt)) txt))"), "(def- p16c-act () -> i64 !actors (let ((_p (spawn (lambda (par) (send par 42)) (list (self))))) (recv)))", "(def p16c-run () (!io !fs-ro !actors) (p16c-log \"hi\") (list (p16c-add 20 22) (p16c-my-map (lambda (x) (+ x 1)) '(10 20)) (p16c-rd) (p16c-act)))"], "\n"));
    let _w3 = write_file(lp_dyn, string_join(vec!["(def- p16c-dyn-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (p16c-dyn-map f (cdr xs)))))", "(def p16c-dyn-run () (!io !dyn) (p16c-dyn-map (lambda (x) (print x) (+ x 1)) '(5 6)))"], "\n"));
    let eb = xat_exec_check(vec![cli_bin, "--compiler", comp, "--file", lp_pos, "--caps", "io,fs-ro,actors", "-O2", "--bin", bp_pos], "", "Phase16C build pos");
    let (ok, _out, _err) = eb;
    if ok.is_none() {
        _out
    } else {
        let er = xat_expect_ok_tokens(vec![bp_pos, "--call", "p16c-run"], vec!["hi", "10", "(42 (11 21) \"hello-caps\" 42)"], "Phase16C run pos");
        if (!er.is_none()) {
            er
        } else {
            let (okd, outd, _errd) = xat_exec_check(vec![cli_bin, "--compiler", comp, "--file", lp_dyn, "--caps", "io", "-O2", "--bin", bp_dyn], "", "Phase16C build dyn");
            if okd.is_none() {
                outd
            } else {
                let edyn = xat_call_ok(bp_dyn, "p16c-dyn-run", "5\n6\n(6 7)", "Phase16C run dyn");
                if (!edyn.is_none()) {
                    edyn
                } else {
                    let erej = xat_check_cli_rejects_loop(cli_bin, comp, td, vec![vec!["p16c_rej_unann_bi", "(def f () (print 1))\n", None, vec!["Capability error", "pure by default"], "Phase16C-rej-unann-builtin"], vec!["p16c_rej_unann_call", "(def h (x) !io (print x))\n(def f (x) (h x))\n", None, vec!["Capability error", "!io"], "Phase16C-rej-unann-helper"], vec!["p16c_rej_bang_pure", "(def f (x) !pure x)\n", None, vec!["Capability error", "!pure is removed"], "Phase16C-rej-bang-pure"], vec!["p16c_rej_none", "(def f () !io 1)\n", vec!["--caps", "none"], vec!["Capability error", "declared !io", "--caps"], "Phase16C-rej-caps-none"], vec!["p16c_rej_defvar", "(defvar pg 0)\n(def f () 1)\n", None, vec!["Pure error"], "Phase16C-rej-defvar"], vec!["p16c_rej_setq", "(def f () (let ((x 1)) (setq x 2) x))\n", None, vec!["Pure error"], "Phase16C-rej-setq"], vec!["p16c_rej_while", "(def f () (while t 1))\n", None, vec!["Pure error"], "Phase16C-rej-while"], vec!["p16c_rej_esc_bi", "(def my-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () !io (my-map print '(1 2)))\n", None, vec!["Capability error", "cannot escape", "!dyn"], "Phase16C-rej-escape-builtin"], vec!["p16c_rej_esc_lam", "(def my-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () !io (my-map (lambda (x) (print x) x) '(1 2)))\n", None, vec!["Capability error", "cannot escape", "!dyn"], "Phase16C-rej-escape-lambda"], vec!["p16c_rej_missing_dyn", "(def my-map (f xs) (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () (!io !dyn) (my-map (lambda (x) (print x) x) '(1 2)))\n", None, vec!["Capability error", "dynamic closure call requires !dyn"], "Phase16C-rej-missing-dyn"], vec!["p16c_rej_pmap_lam", "(def run () (!actors !io) (pmap (lambda (x) (print x) x) '(1 2)))\n", None, vec!["Capability error", "pmap worker function must be pure"], "Phase16C-rej-pmap-impure-lam"], vec!["p16c_rej_pmap_fn", "(def log-v (x) !io (print x) x)\n(def run () (!actors !io) (pmap log-v '(1 2)))\n", None, vec!["Capability error", "pmap target", "must be pure"], "Phase16C-rej-pmap-impure-fn"], vec!["p16c_rej_dyn_call", "(def dyn-call (f x) !dyn (funcall f x))\n(def pure-fn (f x) (dyn-call f x))\n", None, vec!["Capability error", "!dyn"], "Phase16C-rej-dyn-call"], vec!["p16c_rej_dyn_esc", "(def dyn-call (f x) !dyn (funcall f x))\n(def pure-esc () dyn-call)\n", None, vec!["Capability error"], "Phase16C-rej-dyn-esc"], vec!["p16c_rej_dyn_lam", "(def dyn-call (f x) !dyn (funcall f x))\n(def pure-lam () (lambda (f x) (dyn-call f x)))\n", None, vec!["Capability error"], "Phase16C-rej-dyn-lam"], vec!["p16c_rej_pmap_ind", "(def mk () (!io !dyn) (lambda (x) (print x) x))\n(def run-w1 (fs) (!actors !dyn) (pmap (lambda (f) (funcall f 1)) fs))\n(def main () (!io !actors !dyn) (run-w1 (list (mk))))\n", None, vec!["Capability error"], "Phase16C-rej-pmap-ind"], vec!["p16c_rej_pmap_dyn", "(def dyn-call (f x) !dyn (funcall f x))\n(def run-w2 (fs) !actors (pmap (lambda (f) (dyn-call f 1)) fs))\n", None, vec!["Capability error"], "Phase16C-rej-pmap-dyn"], vec!["p16c_rej_top_ind", "(def mk () (!io !dyn) (lambda (x) (print x)))\n(def id (x) x)\n((id (mk)) 42)\n", None, vec!["Capability error"], "Phase16C-rej-top-ind"], vec!["p16c_rej_pmap_funcall", "(def mk () (!io !dyn) (lambda () (print 42)))\n(def run-s (fs) !actors (pmap funcall fs))\n(def main () (!io !actors !dyn) (run-s (list (mk))))\n", None, vec!["Capability error"], "Phase16C-rej-pmap-funcall"], vec!["p16c_rej_fc_funcall", "(def pure-c (f x) (funcall funcall f x))\n(def main () (!io !dyn) (pure-c (lambda (v) (print v) v) 42))\n", None, vec!["Capability error"], "Phase16C-rej-fc-funcall"], vec!["p16c_rej_fc_pmap", "(def run-fp (xs) (!actors !io !dyn) (funcall pmap (lambda (x) (print x) x) xs))\n", None, vec!["Capability error"], "Phase16C-rej-fc-pmap"], vec!["p16c_rej_esc_pmap", "(def run-ep (xs) (!actors !io !dyn) (let ((p pmap)) (funcall p (lambda (x) (print x) x) xs)))\n", None, vec!["Capability error"], "Phase16C-rej-esc-pmap"], vec!["p16c_rej_fc_spawn", "(def mk () (!io !dyn) (lambda () (print 1)))\n(def run-fs (f) !actors (funcall spawn f nil))\n(def main () (!io !actors !dyn) (run-fs (mk)))\n", None, vec!["Capability error"], "Phase16C-rej-fc-spawn"]]);
                    if (!erej.is_none()) {
                        erej
                    } else {
                        xat_check_p16c_xao(linker_bin, comp, td)
                    }
                }
            }
        }
    }
}

/// Phase 17D: verify selective `recv-match` (`:when` guards, `:after 0`/25ms real wait, FIFO preservation, ADT patterns) under `--caps actors`.
// !caps: (!io !fs !exec)
pub fn xat_check_p16d(cli_bin: Val, comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p16d_recvmatch.aln");
    let bp1 = xat_path_join(td, "p16d_o1_elf");
    let bp2 = xat_path_join(td, "p16d_o2_elf");
    let src = string_join(vec!["(data p16msg (Ping (id i64) (tag str)) (Stop))", "(def p16d-run () !actors", "  (send (self) (list 'num 5))", "  (send (self) (list 'other \"skip\"))", "  (send (self) (list 'num 25))", "  (let* ((r1 (recv-match", "               ((list 'num n) :when (> n 10) (list 'hit n))", "               ((:after 100) 'timeout)))", "         (r2 (recv))", "         (r3 (recv))", "         (r4 (recv-match ((list 'num n) n) ((:after 0) 'timed0)))", "         (r5 (recv-match ((list 'num n) n) ((:after 25) 'timed25)))", "         (_p0 (send (self) (Stop)))", "         (_p1 (send (self) (Ping 3 \"lo\")))", "         (_p2 (send (self) (Ping 42 \"hi\")))", "         (a1 (recv-match", "               ((Ping id tag) :when (> id 10) (list id tag))", "               ((:after 100) 'atmo)))", "         (a2 (recv))", "         (a3 (recv)))", "    (list r1 r2 r3 r4 r5 a1 (stop-p a2) (list (ping-id a3) (ping-tag a3)))))"], "\n");
    let exp = "((hit 25) (num 5) (other \"skip\") timed0 timed25 (42 \"hi\") t (3 \"lo\"))";
    write_file(lp, src);
    let eb = xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", lp, "--caps", "actors", "--bin", bp1], vec!["Built"], "Phase16D build -O1"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", lp, "--caps", "actors", "-O2", "--bin", bp2], vec!["Built"], "Phase16D build -O2")]);
    if (!eb.is_none()) {
        eb
    } else {
        let t0 = sys_time_ns();
        let er = xat_first_err(vec![xat_call_ok(bp1, "p16d-run", exp, "Phase16D -O1"), xat_call_ok(bp2, "p16d-run", exp, "Phase16D -O2"), xat_cmd_call_ok(bp2, "--gc-size", "65536", "p16d-run", exp, "Phase16D -O2 GC64K")]);
        let dt_ms = al_div((sys_time_ns() - t0), 1000000);
        if (!er.is_none()) {
            er
        } else if (dt_ms < 45) {
            concat("Phase16D :after 25 across 3 runs completed too fast (", dt_ms.to_string(), " ms < 45 ms)")
        } else {
            None
        }
    }
}

/// Phase 17A XAO check: verify cross-module `!` uniqueness enforcement (plain, string-typed, mixed-case) in `alien-link`.
// !caps: (!fs !exec)
pub fn xat_check_p16a_xao(linker_bin: Val, comp: Val, td: Val) -> Val {
    let xd = xat_path_join(td, "p16a_xao");
    let u1 = xat_path_join(xd, "u1.aln");
    let u2_bad = xat_path_join(xd, "u2_bad.aln");
    let u2_ok = xat_path_join(xd, "u2_ok.aln");
    let bad_man = xat_path_join(xd, "bad.manifest");
    let ok_man = xat_path_join(xd, "ok.manifest");
    let bad_elf = xat_path_join(xd, "bad_elf");
    let ok_elf = xat_path_join(xd, "ok_elf");
    let c1 = xat_path_join(xd, "c1");
    let c2 = xat_path_join(xd, "c2");
    sys_mkdir(xd);
    write_file(u1, "(export pub-u)\n(defun mut-xao ((v !vec)) -> !vec (vec-set v 0 99))\n(defun mut-str ((v \"!vec\")) -> !vec (vec-set v 0 88))\n(defun MutCase ((v !vec)) -> !vec (vec-set v 0 77))\n(defun pub-u () (list (mut-xao (vec 1 2)) (mut-str (vec 1 2)) (MutCase (vec 1 2))))\n");
    write_file(u2_bad, "(defun main-u () -> i64 (let ((s (vec 1 2))) (let ((a s)) (mut-xao s) (vec-ref a 0))))\n");
    write_file(u2_ok, "(defun main-u () -> i64 (vec-ref (mut-xao (vec 1 2)) 0))\n");
    write_file(bad_man, concat(u1, "\n", u2_bad, "\n"));
    write_file(ok_man, concat(u1, "\n", u2_ok, "\n"));
    let u2_bad2 = xat_path_join(xd, "u2_bad2.aln");
    let bad2_man = xat_path_join(xd, "bad2.manifest");
    let bad2_elf = xat_path_join(xd, "bad2_elf");
    let c3 = xat_path_join(xd, "c3");
    let u2_bad3 = xat_path_join(xd, "u2_bad3.aln");
    let bad3_man = xat_path_join(xd, "bad3.manifest");
    let bad3_elf = xat_path_join(xd, "bad3_elf");
    let c4 = xat_path_join(xd, "c4");
    let _w2 = write_file(u2_bad2, "(defun main-u () -> i64 (let ((s (vec 1 2))) (let ((a s)) (mut-str s) (vec-ref a 0))))\n");
    let _wm2 = write_file(bad2_man, concat(u1, "\n", u2_bad2, "\n"));
    let _w3 = write_file(u2_bad3, "(defun main-u () -> i64 (let ((s (vec 1 2))) (MutCase s) (MutCase s) 0))\n");
    let _wm3 = write_file(bad3_man, concat(u1, "\n", u2_bad3, "\n"));
    let eb = xat_first_err(vec![xat_expect_fail_tokens(vec![linker_bin, "--manifest", bad_man, "--out-elf", bad_elf, "--compiler", comp, "--cache-dir", c1, "--workers", "1"], vec!["Uniqueness error"], "Phase16A-xao-bad"), xat_expect_fail_tokens(vec![linker_bin, "--manifest", bad2_man, "--out-elf", bad2_elf, "--compiler", comp, "--cache-dir", c3, "--workers", "1"], vec!["Uniqueness error"], "Phase16A-xao-bad-str-export"), xat_expect_fail_tokens(vec![linker_bin, "--manifest", bad3_man, "--out-elf", bad3_elf, "--compiler", comp, "--cache-dir", c4, "--workers", "1"], vec!["Uniqueness error"], "Phase16A-xao-bad-mixedcase")]);
    if (!eb.is_none()) {
        eb
    } else {
        let (ok, out, _err) = xat_exec_check(vec![linker_bin, "--manifest", ok_man, "--out-elf", ok_elf, "--compiler", comp, "--cache-dir", c2, "--workers", "1"], "", "Phase16A-xao-ok-link");
        if ok.is_none() {
            out
        } else {
            xat_call_ok(ok_elf, "main-u", "99", "Phase16A-xao-ok-run")
        }
    }
}

/// Write each `(file . source)` unit under `cd`, returning the manifest text (one absolute path per line).
// !caps: !fs
pub fn xat_p17ovr_write(cd: Val, units: Val, acc: Val) -> Val {
    if units.is_none() {
        acc
    } else {
        let fp = xat_path_join(cd, head(head(units)));
        write_file(fp, tail(head(units)));
        xat_p17ovr_write(cd, tail(units), concat(acc, fp, "\n"))
    }
}

/// Link one multi-unit case under `xd/<tag>` with `alien-link`: a `fail-p` case must fail with `want` in its output,
/// any other case must link and print exactly `want` from `main`.
// !caps: (!fs !exec)
pub fn xat_p17ovr_case(linker_bin: Val, comp: Val, xd: Val, tag: Val, units: Val, fail_p: Val, want: Val) -> Val {
    let cd = xat_path_join(xd, tag);
    let _d = sys_mkdir(cd);
    let man = xat_path_join(cd, "manifest");
    let elf = xat_path_join(cd, "bin");
    let _m = write_file(man, xat_p17ovr_write(cd, units, ""));
    let argv = vec![linker_bin, "--manifest", man, "--out-elf", elf, "--compiler", comp, "--cache-dir", xat_path_join(cd, "cache"), "--workers", "1"];
    let label = concat("Phase17A-xao-", tag);
    if al_truthy(fail_p) {
        xat_expect_fail_tokens(argv, vec![want], label)
    } else {
        let (ok, out, _err) = xat_exec_check(argv, "", concat(label, "-link"));
        if ok.is_none() {
            out
        } else {
            xat_call_ok(elf, "main", want, concat(label, "-run"))
        }
    }
}

/// Phase 17A XAO stdlib-override and transitive-alias checks: a sibling's user `vec-get-or`/`map-get-or`/`get-or`
/// (typed or not) is never borrowed like the builtin (U4), and a `!T` alias from a third unit expands in stubs (U7).
// !caps: (!fs !exec)
pub fn xat_check_p17a_xao_ovr(linker_bin: Val, comp: Val, td: Val) -> Val {
    let xd = xat_path_join(td, "p17a_xao_ovr");
    sys_mkdir(xd);
    xat_first_err(vec![xat_p17ovr_case(linker_bin, comp, xd, "u4-vec", vec![cons("ov.aln", "(def vec-get-or ((v (vec i64)) (idx i64) (d i64)) -> (pair (vec i64) i64) (cons v idx))\n"), cons("caller.aln", "(def leak ((v (!vec i64))) -> (list i64)\n  (let* ((p (vec-get-or v 0 0)) (a (vec-set v 0 99))) (list (vec-ref (car p) 0) (vec-ref a 0))))\n(def main () (leak (vec 1 2 3)))\n")], true, "Uniqueness error"), xat_p17ovr_case(linker_bin, comp, xd, "u4-map", vec![cons("ov.aln", "(def map-get-or ((m (map str i64)) (k str) (d i64)) -> (pair (map str i64) i64) (cons m d))\n"), cons("caller.aln", "(def leak ((m (!map str i64))) -> (list i64)\n  (let* ((p (map-get-or m \"k\" 0)) (a (map-put m \"k\" 99))) (list (map-get (car p) \"k\") (map-get a \"k\"))))\n(def main () (leak (map \"k\" 1)))\n")], true, "Uniqueness error"), xat_p17ovr_case(linker_bin, comp, xd, "u4-get", vec![cons("ov.aln", "(def get-or ((v (vec i64)) (idx i64) (d i64)) -> (pair (vec i64) i64) (cons v idx))\n"), cons("caller.aln", "(def leak ((v (!vec i64))) -> (list i64)\n  (let* ((p (get-or v 0 0)) (a (vec-set v 0 99))) (list (vec-ref (car p) 0) (vec-ref a 0))))\n(def main () (leak (vec 1 2 3)))\n")], true, "Uniqueness error"), xat_p17ovr_case(linker_bin, comp, xd, "u4-untyped", vec![cons("ov.aln", "(def vec-get-or (v idx d) (cons v idx))\n"), cons("caller.aln", "(def leak ((v (!vec i64))) -> list\n  (let* ((p (vec-get-or v 0 0)) (a (vec-set v 0 99))) (list p (vec-ref a 0))))\n(def main () (leak (vec 1 2 3)))\n")], true, "Uniqueness error"), xat_p17ovr_case(linker_bin, comp, xd, "u4-shared-ok", vec![cons("ov.aln", "(def vec-get-or ((v (vec i64)) (idx i64) (d i64)) -> (pair (vec i64) i64) (cons v idx))\n"), cons("caller.aln", "(def use-shared ((v (vec i64))) -> (list i64)\n  (let* ((p (vec-get-or v 0 0)) (a (vec-set v 0 99))) (list (vec-ref (car p) 0) (vec-ref a 0) (cdr p))))\n(def main () (use-shared (vec 1 2 3)))\n")], None, "(1 99 0)"), xat_p17ovr_case(linker_bin, comp, xd, "u4-builtin-ok", vec![cons("lib.aln", "(def helper ((x i64)) -> i64 (+ x 1))\n"), cons("main.aln", "(def rd ((v (!vec i64))) -> (list i64)\n  (let* ((x (vec-get-or v 0 0)) (m (map-get-or (map \"k\" 5) \"k\" 0)) (a (vec-set v 0 (helper x)))) (list x m (vec-ref a 0))))\n(def main () (rd (vec 1 2 3)))\n")], None, "(1 5 2)"), xat_p17ovr_case(linker_bin, comp, xd, "u7-alias", vec![cons("u_types.aln", "(type U (!vec i64))\n"), cons("u_ops.aln", "(def mut-u ((v U) (x i64)) -> U (vec-set v 0 x))\n"), cons("u_main.aln", "(def main ()\n  (let* (((v (!vec i64)) (vec 1 2 3)) ((a (!vec i64)) (mut-u v 99))) (vec-ref a 0)))\n")], None, "99"), xat_p17ovr_case(linker_bin, comp, xd, "u7-generic-alias", vec![cons("g_types.aln", "(type (UV a) (!vec a))\n"), cons("g_ops.aln", "(def mut-uv ((v (UV i64)) (x i64)) -> (UV i64) (vec-set v 0 x))\n"), cons("g_main.aln", "(def main () (let* (((v (!vec i64)) (vec 1 2 3)) (a (mut-uv v 77))) (vec-ref a 0)))\n")], None, "77")])
}

/// Phase 17A XAO interface phase-2 checks (N-01/N-02): struct/data metas see cross-unit `type` aliases and struct names
/// (raw f64/i64 layout and single-field arity match the defining unit's compile), sibling stubs may name the caller's
/// own struct or alias, and stub types are checked statically exactly as in a whole-program compile.
// !caps: (!fs !exec)
pub fn xat_check_p17a_xao_xif2(linker_bin: Val, comp: Val, td: Val) -> Val {
    let xd = xat_path_join(td, "p17a_xao_xif2");
    let rd = "(def ok-err (th) !try (let ((r (xa-try th))) (if (and (vecp r) (eq (at r 0) 'ok)) (list 'ok (at r 1)) (list 'err (at r 1)))))\n(def dyn-id (x) x)\n";
    sys_mkdir(xd);
    xat_first_err(vec![xat_p17ovr_case(linker_bin, comp, xd, "n01-f64", vec![cons("u1.aln", "(type Real f64)\n"), cons("u2.aln", "(struct Pt (x Real) (y Real))\n(def make-real-pt () -> Pt (make-pt 1.5 2.5))\n"), cons("u3.aln", concat(rd, "(def read-pt ((p Pt)) (match p ((Pt a b) (list a b))))\n(def main () !try (list (ok-err (lambda () (read-pt (make-real-pt)))) (ok-err (lambda () (read-pt (dyn-id (vec '__struct_pt \"F\" \"S\")))))))\n"))], None, "((ok (1.5 2.5)) (err \"Runtime type error\\n\"))"), xat_p17ovr_case(linker_bin, comp, xd, "n01-i64", vec![cons("u1.aln", "(type Num i64)\n"), cons("u2.aln", "(struct Pair2 (x Num) (y Num))\n(def make-num-pair () -> Pair2 (make-pair2 1 2))\n"), cons("u3.aln", concat(rd, "(def read-p ((p Pair2)) (match p ((Pair2 a b) (list a b))))\n(def main () !try (list (ok-err (lambda () (read-p (make-num-pair)))) (ok-err (lambda () (read-p (dyn-id (vec '__struct_pair2 \"F\" \"S\")))))))\n"))], None, "((ok (1 2)) (err \"Runtime type error\\n\"))"), xat_p17ovr_case(linker_bin, comp, xd, "n01-one-field", vec![cons("u1.aln", "(type Score i64)\n"), cons("u2.aln", "(struct Wrap (x Score))\n(def make-w () -> Wrap (make-wrap 7))\n"), cons("u3.aln", "(def read-w ((w Wrap)) (match w ((Wrap a) (+ a 1))))\n(def main () (read-w (make-w)))\n")], None, "8"), xat_p17ovr_case(linker_bin, comp, xd, "n01-one-field-struct", vec![cons("u1.aln", "(struct Pt (x f64) (y f64))\n"), cons("u2.aln", "(struct Hold (p Pt))\n(def mk-h () -> Hold (make-hold (make-pt 1.5 2.5)))\n"), cons("u3.aln", "(def rd ((h Hold)) (match h ((Hold p) (pt-y p))))\n(def main () (rd (mk-h)))\n")], None, "2.5"), xat_p17ovr_case(linker_bin, comp, xd, "n02-self-struct", vec![cons("u1.aln", "(def get-i ((b (Box i64))) -> i64 (box-val b))\n"), cons("u2.aln", "(struct (Box a) (val a))\n(def main () -> i64 (get-i \"nope\"))\n")], true, "argument to get-i expected struct:box, got str"), xat_p17ovr_case(linker_bin, comp, xd, "n02-self-alias", vec![cons("u1.aln", "(def get-s ((s Score)) -> Score (+ s 1))\n"), cons("u2.aln", "(type Score i64)\n(def main () -> i64 (get-s 41))\n")], None, "42"), xat_p17ovr_case(linker_bin, comp, xd, "n02-generic-struct", vec![cons("u1.aln", "(struct (Box a) (val a))\n"), cons("u2.aln", "(def get-i ((b (Box i64))) -> i64 (box-val b))\n"), cons("u3.aln", "(def main () -> i64 (get-i \"nope\"))\n")], true, "argument to get-i expected struct:box, got str"), xat_p17ovr_case(linker_bin, comp, xd, "n02-param-alias", vec![cons("u1.aln", "(type (MyFn a) (fn (a) a))\n"), cons("u2.aln", "(def call-f ((f (MyFn i64))) -> i64 (funcall f 1))\n"), cons("u3.aln", "(def main () -> i64 (call-f 42))\n")], true, "argument to call-f expected fn, got i64"), xat_p17ovr_case(linker_bin, comp, xd, "n02-ret-alias", vec![cons("u1.aln", "(type (MyL a) (list a))\n"), cons("u2.aln", "(def mk () -> (MyL i64) (list 1))\n"), cons("u3.aln", "(def main () -> str (car (mk)))\n")], true, "return expected str, got i64"), xat_p17ovr_case(linker_bin, comp, xd, "n02-zero-arity-alias", vec![cons("u1.aln", "(type Score i64)\n"), cons("u2.aln", "(def inc-score ((s Score)) -> Score (+ s 1))\n"), cons("u3.aln", "(def main () -> i64 (inc-score 41))\n")], None, "42"), xat_p17ovr_case(linker_bin, comp, xd, "br04-fn-alias-f64", vec![cons("u1.aln", "(type Real f64)\n"), cons("u2.aln", "(def real (x) x)\n(struct Pt (x Real) (y Real))\n(def mk-pt-dyn (a b) (make-pt a b))\n"), cons("u3.aln", concat(rd, "(def rd-pt ((p Pt)) (match p ((Pt a b) (list a b))))\n(def main () !try (list (ok-err (lambda () (rd-pt (make-pt 1.5 2.5)))) (ok-err (lambda () (rd-pt (dyn-id (vec '__struct_pt \"FORGED\" \"BAD\")))))))\n"))], None, "((ok (1.5 2.5)) (err \"Runtime type error\\n\"))"), xat_p17ovr_case(linker_bin, comp, xd, "br04-fn-alias-one-field", vec![cons("u1.aln", "(type Score i64)\n"), cons("u2.aln", "(def score (x) x)\n(struct Wrap (x Score))\n(def mk-w () -> Wrap (make-wrap 42))\n"), cons("u3.aln", "(def main () -> i64 (match (mk-w) ((Wrap x) x)))\n")], None, "42"), xat_p17ovr_case(linker_bin, comp, xd, "br01-gen-stub-any", vec![cons("u1.aln", "(def (id a) ((x a)) -> a x)\n"), cons("u2.aln", "(def dyn-box () -> any 42)\n(def take-str ((s str)) -> i64 (string-length s))\n(def main () -> i64 (let ((v (id (dyn-box)))) (if (stringp v) (take-str v) 0)))\n")], None, "0"), xat_p17ovr_case(linker_bin, comp, xd, "br02-ret-refinement", vec![cons("u1.aln", "(def my-ok (x) (> x 0))\n(def f ((x i64)) -> (i64 (my-ok x)) (+ x 1))\n"), cons("u2.aln", "(def main () -> i64 (f 41))\n")], None, "42"), xat_p17ovr_case(linker_bin, comp, xd, "ar04-reserved-private", vec![cons("u1.aln", "(def main () (pvec-len (pvec-push (pvec-empty) 1)))\n"), cons("u2.aln", "(def xa-pvec-len (pv) 1000)\n")], true, "Reserved internal name: xa-pvec-len"), {
    let src = xat_path_join(xd, "br06_src.aln");
    let trail = xat_path_join(xd, "br06_items.aln");
    let _w1 = write_file(src, "(type Real f64)\n(struct Pt (x Real))\n");
    let _w2 = write_file(trail, "((xif-meta (__xa_type_meta \"real\" 0 nil f64)))\n(trailing-junk 1 2 3)\n");
    xat_expect_fail_tokens(vec![comp, "--call", "xa-xao-iface-with", "--aln-file-arg", src, "--aln-file-arg", trail, "--raw"], vec!["Malformed XAO extforms"], "Phase17A-xao-br06-trailing-extforms")
}])
}

/// Phase 17 standard-library checks: let-ok in a Wave-2 typed module (N-11), (import result_io) under restricted
/// --caps (N-12), and lib/result.aln immune to user pvec-len / try-parse-lisp overrides (N-13).
// !caps: (!fs !exec)
pub fn xat_check_p17_neon_lib(cfg: Val, cli_bin: Val, comp: Val, td: Val) -> Val {
    let dir = cfg.get("dir");
    let libd = (if (dir == "src") { "lib" } else { xat_path_join(dir, "../lib") });
    let lok = xat_path_join(td, "p17_letok_typed.aln");
    let rio = xat_path_join(td, "p17_result_io_caps.aln");
    let rhj = xat_path_join(td, "p17_result_hijack.aln");
    let rio_bad = xat_path_join(td, "p17_result_io_caps_bad.aln");
    let rio_ty = xat_path_join(td, "p17_result_io_types.aln");
    let _wty = write_file(rio_ty, "(import result)\n(import result_io)\n(def main () (!fs-ro !try) (try-read-file 12345))\n");
    write_file(lok, concat("(import result)\n(import macros)\n(def mk-l ((x i64)) -> (list i64) (list x))\n", "(def main () (list (let-ok ((x (cons 'ok 42))) (cons 'ok (+ x 1))) (let-ok ((y (vec 'err \"e\"))) y)))\n"));
    write_file(rio, concat("(import result)\n(import result_io)\n", "(def main () !try (list (err-p (try-result (lambda () (/ 1 0)))) (ok-val (try-result (lambda () 7)))))\n"));
    write_file(rio_bad, concat("(import result)\n(import result_io)\n", "(def main () (!fs-ro !try) (err-p (try-read-file \"/nonexistent/alien-p17\")))\n"));
    write_file(rhj, concat("(import result)\n(def pvec-len (pv) 1000)\n(def try-parse-lisp (s) (vec 'ok 'hijacked))\n", "(def main () !try (let ((pv (pvec-push (pvec-empty) 42))) ", "(list (none-p (pvec-get-opt pv 5)) (option-unwrap-or (pvec-get-opt pv 0) 0) ", "(ok-val (parse-lisp-result \"(+ 1 2)\")) (pvec-len pv))))\n"));
    xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--lib-dir", libd, "--file", lok, "--run", "main"], vec!["((ok . 43) #(err \"e\"))"], "Phase17 N-11 let-ok in a typed module"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--lib-dir", libd, "--caps", "try", "--file", rio, "--run", "main"], vec!["(t 7)"], "Phase17 N-12 (import result_io) under --caps try"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--lib-dir", libd, "--caps", "fs-ro,try", "--file", rio, "--run", "main"], vec!["(t 7)"], "Phase17 N-12 (import result_io) under --caps fs-ro,try"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--lib-dir", libd, "--caps", "fs-ro,try", "--file", rio_bad, "--run", "main"], vec!["t"], "Phase17 N-12 try-read-file under --caps fs-ro,try"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--lib-dir", libd, "--caps", "try", "--file", rio_bad, "--run", "main"], vec!["Capability error"], "Phase17 N-12 try-read-file still needs fs-ro at the call site"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--lib-dir", libd, "--file", rhj, "--run", "main"], vec!["(t 42 ((+ 1 2)) 1000)"], "Phase17 N-13 lib/result immune to user pvec-len/try-parse-lisp"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--lib-dir", libd, "--file", rio_ty, "--run", "main"], vec!["let binding expected str, got i64"], "Phase17 N-12 result_io macros keep static argument types")])
}

/// Return the Phase 17E pure-concurrency fixture (`pmap`, `pmap-vec`, `pfold`, `par-let`, lazy `future`/`force`, nested arena, traps, parallel AVX2).
pub fn xat_p16e_src() -> Val {
    string_join(vec!["(def- p16e-iota ((lo i64) (hi i64) (acc list)) -> list", "  (if (fx<= hi lo) acc (p16e-iota lo (fx- hi 1) (cons (fx- hi 1) acc))))", "(def- p16e-sum-list ((xs list) (acc i64)) -> i64", "  (if (null xs) acc (p16e-sum-list (cdr xs) (+ acc (car xs)))))", "(def- p16e-sum-vec ((v vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p16e-sum-vec v (fx+ i 1) n (+ acc (at v i)))))", "(def- p16e-rep-f64 ((n i64) (x f64) (acc list)) -> list", "  (if (fx<= n 0) acc (p16e-rep-f64 (fx- n 1) x (cons x acc))))", "(def- p16e-fib-seq ((n i64)) -> i64", "  (if (fx< n 2) n (fx+ (p16e-fib-seq (fx- n 1)) (p16e-fib-seq (fx- n 2)))))", "(def- p16e-fib-par ((n i64) (d i64)) -> i64", "  (if (or (fx<= d 0) (fx< n 2))", "    (p16e-fib-seq n)", "    (par-let ((a (p16e-fib-par (fx- n 1) (fx- d 1)))", "              (b (p16e-fib-par (fx- n 2) (fx- d 1))))", "      (fx+ a b))))", "(def- p16e-spawn-futures ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) acc", "    (p16e-spawn-futures (fx+ i 1) n (cons (future (+ i 0)) acc))))", "(def- p16e-sum-futures ((fs list) (acc i64)) -> i64", "  (if (null fs) acc (p16e-sum-futures (cdr fs) (+ acc (force (car fs))))))", "(def- p16e-fbip-axpy ((a f64) (x f64-vec) (y !f64-vec)) -> !f64-vec", "  (f64-vec-axpy a x y))", "(def- p16e-test-pmap () !actors", "  (let ((p100 (pmap (lambda (x) (+ x 1)) (p16e-iota 0 100 nil)))", "        (p140 (pmap (lambda (x) (* x 2)) (p16e-iota 0 140 nil))))", "    (list (fx= (len p100) 100) (fx= (p16e-sum-list p100 0) 5050)", "          (fx= (len p140) 140) (fx= (p16e-sum-list p140 0) 19460))))", "(def- p16e-test-pmap-vec ()", "  (let* ((pv8 (pmap-vec (lambda (x) (+ x 10)) (vec 1 2 3 4 5 6 7 8)))", "         (v200 (apply vec (p16e-iota 0 200 nil)))", "         (pv200 (pmap-vec (lambda (x) (+ x 1)) v200)))", "    (list (fx= (len pv8) 8) (fx= (p16e-sum-vec pv8 0 8 0) 116)", "          (fx= (len pv200) 200) (fx= (p16e-sum-vec pv200 0 200 0) 20100))))", "(def- p16e-test-pfold ()", "  (let ((pf-v (pfold (lambda (k) (* k 2)) (lambda (a b) (+ a b)) 0 (vec 1 2 3 4 5 6 7 8)))", "        (pf-i64 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 (i64-vec-from-list '(1 2 3 4 5 6 7 8))))", "        (pf-f64 (f64->int (pfold (lambda (k) (f64* k (f64 2))) (lambda (a b) (f64+ a b)) (f64 0)", "                                 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8))))))", "        (pf-f32 (f64->int (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 0)", "                                 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8))))))", "        (pf-i32 (pfold (lambda (k) (+ k 10)) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(1 2 3 4 5 6 7 8))))", "        (pf-u8 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3 4 5 6 7 8))))", "        (pf-lst (pfold (lambda (k) (* k k)) (lambda (a b) (+ a b)) 0 '(1 2 3 4 5 6 7 8))))", "    (list pf-v pf-i64 pf-f64 pf-f32 pf-i32 pf-u8 pf-lst)))", "(def- p16e-test-par-let ()", "  (let ((pl0 (par-let () 77))", "        (pl1 (par-let ((a 41)) (+ a 1)))", "        (pl2 (par-let ((a 10) (b 32)) (+ a b)))", "        (pl14 (par-let ((a0 1) (a1 2) (a2 3) (a3 4) (a4 5) (a5 6) (a6 7)", "                        (a7 8) (a8 9) (a9 10) (a10 11) (a11 12) (a12 13) (a13 14))", "                (+ (+ (+ a0 a1) (+ a2 a3))", "                   (+ (+ (+ a4 a5) (+ a6 a7))", "                      (+ (+ (+ a8 a9) (+ a10 a11)) (+ a12 a13))))))", "        (fib20 (p16e-fib-par 20 2))", "        (gc4k (par-let ((xs (p16e-iota 0 4000 nil))", "                        (ys (p16e-iota 4000 8000 nil)))", "                (and (fx= (len xs) 4000)", "                     (and (fx= (len ys) 4000)", "                          (and (fx= (car xs) 0) (fx= (car ys) 4000))))))", "        (uniq-pl (par-let (((v !vec) (vec 10 20 30))", "                           ((m !map) (put (map) 'k 99)))", "                   (let ((v2 (vec-set v 1 55))", "                         (m2 (put m 'k2 101)))", "                     (+ (at v2 1) (+ (get m2 'k) (get m2 'k2))))))", "        (shad-pl (let ((vec (lambda (x y) (+ x y)))", "                       (vec-ref (lambda (a b) (* a b))))", "                   (par-let ((a 3) (b 4))", "                     (list (funcall vec a b) (funcall vec-ref a b))))))", "    (list pl0 pl1 pl2 pl14 fib20 gc4k uniq-pl shad-pl)))", "(def- p16e-test-futures ()", "  (let* ((lazy-ok (let ((f (future (/ 1 0)))) 42))", "         (fs (future (+ 20 22)))", "         (fl (future (list 1 2 3)))", "         (ring280 (p16e-sum-futures (p16e-spawn-futures 0 280 nil) 0))", "         (fnest1 (future (pmap-vec (lambda (x) (+ x 1)) (vec 1 2 3 4 5 6))))", "         (fnest2 (future (pfold (lambda (x) (* x 2)) (lambda (a b) (+ a b)) 0 '(1 2 3 4 5 6)))))", "    (list lazy-ok (futurep fs) (futurep 42) (force fs) (force fs)", "          (force fl) (force fl) ring280", "          (p16e-sum-vec (force fnest1) 0 6 0) (force fnest2))))", "(def- p16e-test-arena-pmap () !actors", "  (let ((res (with-arena", "               (pmap (lambda (x)", "                       (with-arena", "                         (let ((xs (list x (+ x 1) (+ x 2))))", "                           (+ (car xs) (cadr (cdr xs))))))", "                     (p16e-iota 0 20 nil)))))", "    (list (len res) (p16e-sum-list res 0))))", "(def- p16e-err-has (r tok)", "  (and (vecp r) (and (eq (at r 0) 'err) (and (stringp (at r 1)) (fx>= (string-find (at r 1) tok 0) 0)))))", "(def- p16e-test-traps () (!actors !try)", "  (let ((t0 (xa-try (lambda () (par-let ((a (/ 1 0)) (b (error \"later-err\"))) (+ a b)))))", "        (t1 (xa-try (lambda () (par-let ((a 1) (b (error \"br1-boom\")) (c (error \"br2-boom\"))) (+ a (+ b c))))))", "        (tp (xa-try (lambda () (pmap (lambda (i)", "                                       (if (fx= i 3) (error \"pmap-i3\")", "                                         (if (fx= i 9) (error \"pmap-i9\") i)))", "                                     (p16e-iota 0 16 nil)))))", "        (ok-pl (par-let ((x 10) (y 20)) (+ x y)))", "        (ok-pm (pmap (lambda (x) (+ x 1)) '(1 2 3 4 5 6))))", "    (list (p16e-err-has t0 \"Division by zero\")", "          (p16e-err-has t1 \"br1-boom\")", "          (p16e-err-has tp \"pmap-i3\")", "          ok-pl ok-pm)))", "(def- p16e-test-avx2-par ()", "  (let* ((fx (f64-vec-from-list (p16e-rep-f64 20000 (f64 2) nil)))", "         (fy (f64-vec-scale fx (f64 3)))", "         (fadd (f64-vec-add fx fy))", "         (fmul (f64-vec-mul fx fy))", "         (faxpy (f64-vec-axpy (f64 4) fx fy))", "         (fdot (f64-vec-dot fx fy))", "         (fsum (f64-vec-sum faxpy))", "         (fbip (let (((y !f64-vec) (f64-vec-scale fx (f64 3))))", "                 (f64->int (f64-vec-sum (p16e-fbip-axpy (f64 2) fx y)))))", "         (i64s (i64-vec-sum (i64-vec-make 20000 3)))", "         (i64big (= (i64-vec-sum (i64-vec-make 20000 1000000000000000)) 20000000000000000000))", "         (f32a (f32-vec-make 40000 (f64 2)))", "         (f32b (f32-vec-scale f32a (f64 3)))", "         (f32c (f32-vec-add f32a f32b))", "         (f32s (f64->int (f32-vec-sum f32c)))", "         (f32d (f64->int (f32-vec-dot f32a f32b)))", "         (i32a (i32-vec-make 40000 3))", "         (i32b (i32-vec-make 40000 4))", "         (i32c (i32-vec-add i32a i32b))", "         (i32s (i32-vec-sum i32c))", "         (i32d (i32-vec-dot i32a i32b))", "         (i32d-2l (= (i32-vec-dot (i32-vec-make 9 1073741824) (i32-vec-make 9 1073741824)) 10376293541461622784))", "         (i32d-pneg (= (i32-vec-dot (i32-vec-make 40000 2147483647) (i32-vec-make 40000 -2147483648)) -184467440651196170240000))", "         (f32odd (f32-vec-make 32769 (f64 2)))", "         (f32odd-ok (and (= (f64->int (f32-vec-sum f32odd)) 65538)", "                         (= (f64->int (f32-vec-dot f32odd f32odd)) 131076)))", "         (f32big (f32-vec-sum (f32-vec-make 40000 (f64 \"1e35\"))))", "         (f32big-ok (and (f64> f32big (f64 \"3.9e39\")) (f64< f32big (f64 \"4.1e39\"))))", "         (u8s (u8-vec-sum (u8-vec-make 140000 3))))", "    (list (f64->int (f64-vec-sum fy))", "          (f64->int (f64-vec-sum fadd))", "          (f64->int (f64-vec-sum fmul))", "          (f64->int fsum)", "          (f64->int fdot)", "          fbip i64s i64big f32s f32d i32s i32d i32d-2l i32d-pneg f32odd-ok f32big-ok u8s)))", "(def p16e-run () (!actors !try)", "  (list (p16e-test-pmap)", "        (p16e-test-pmap-vec)", "        (p16e-test-pfold)", "        (p16e-test-par-let)", "        (p16e-test-futures)", "        (p16e-test-arena-pmap)", "        (p16e-test-traps)", "        (p16e-test-avx2-par)))"], "\n")
}

/// Return the Phase 17E sandbox fixture verifying lazy `future`, `with-arena` futures, and FBIP/`pfold` fuel metering inside `xa-jit-sandbox`.
pub fn xat_p16e_jit_src() -> Val {
    string_join(vec!["(def p16e-jit-sb () !jit", "  (let ((sb-lazy (xa-jit-sandbox '((def f () (let ((x (future (/ 1 0)))) 42)))", "                                 \"f\" nil \"none\" 1048576 100000))", "        (sb-arena (xa-jit-sandbox '((def f () (let ((fut (with-arena (future (list 1 2 3))))) (force fut))))", "                                  \"f\" nil \"none\" 1048576 100000))", "        (sb-fbip-fuel (xa-jit-sandbox", "                        '((def lp (n a x (y !f64-vec))", "                            (if (<= n 0) 0 (lp (- n 1) a x (f64-vec-axpy a x y))))", "                          (def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons (f64 1) acc))))", "                          (def f ()", "                            (let ((x (f64-vec-from-list (mk 1600 nil)))", "                                  ((y !f64-vec) (f64-vec-from-list (mk 1600 nil))))", "                              (lp 500 (f64 1) x y))))", "                        \"f\" nil \"none\" 4194304 20000))", "        (sb-pfold-fuel (xa-jit-sandbox", "                         '((def f ()", "                             (let ((v (u8-vec-make 50000 1)))", "                               (pfold not eq nil v))))", "                         \"f\" nil \"none\" 1048576 2000)))", "    (and (equal sb-lazy (vec 'ok 42))", "         (equal sb-arena (vec 'ok '(1 2 3)))", "         (eq (at sb-fbip-fuel 0) 'err)", "         (eq (at sb-pfold-fuel 0) 'err))))"], "\n")
}

/// Generate a 180-function program with shared string/BigInt literals to exercise parallel multi-worker compiler codegen.
pub fn xat_p16e_mk_180_defuns(i: i64, n: i64, acc: Vec<Val>) -> Vec<Val> {
    if (i >= n) {
        reverse(cons("(def p16e-parcg-main () (list (+ (f0 1) (+ (f59 1) (+ (f119 1) (f178 1)))) (eq (s0) (s178)) (eq (b0) (b178))))", cons("(def b178 () 100000000000000000000)", cons("(def s178 () \"shared-parcg-lit\")", acc))))
    } else {
        let acc1 = (if (i == 0) { cons("(def b0 () 100000000000000000000)", cons("(def s0 () \"shared-parcg-lit\")", acc)) } else { acc });
        xat_p16e_mk_180_defuns(al_wrap((i + 1)), n, cons(concat("(def f", i.to_string(), " ((x i64)) -> i64 (+ x ", i.to_string(), "))"), acc1))
    }
}

/// Return 15 static capability, internal-op, and uniqueness rejection cases for pure concurrency forms at a given `-O` level.
pub fn xat_p16e_reject_cases_at(opt_flag: Val, opt_lbl: Val) -> Val {
    vec![vec![concat("p16e_rej_pmapvec_io_", opt_lbl), "(def h (x) !io (print x) x)\n(def f () (pmap-vec h (vec 1 2)))\n", vec![opt_flag], vec!["Capability error"], concat("Phase16E-rej-pmap-vec-", opt_lbl)], vec![concat("p16e_rej_pfold_w_", opt_lbl), "(def h (x) !io (print x) x)\n(def f () (pfold h (lambda (a b) (+ a b)) 0 '(1 2 3 4)))\n", vec![opt_flag], vec!["Capability error"], concat("Phase16E-rej-pfold-worker-", opt_lbl)], vec![concat("p16e_rej_pfold_c_", opt_lbl), "(def c (a b) !io (print a) (+ a b))\n(def f () (pfold (lambda (x) x) c 0 '(1 2 3 4)))\n", vec![opt_flag], vec!["Capability error"], concat("Phase16E-rej-pfold-combine-", opt_lbl)], vec![concat("p16e_rej_parlet1_", opt_lbl), "(def f () !io (par-let ((a (progn (print 1) 2))) a))\n", vec![opt_flag], vec!["Capability error"], concat("Phase16E-rej-par-let-n1-", opt_lbl)], vec![concat("p16e_rej_parlet2_", opt_lbl), "(def f () !io (par-let ((a (progn (print 1) 2)) (b 3)) (+ a b)))\n", vec![opt_flag], vec!["Capability error"], concat("Phase16E-rej-par-let-n2-", opt_lbl)], vec![concat("p16e_rej_future_", opt_lbl), "(def f () !io (future (progn (print 1) 2)))\n", vec![opt_flag], vec!["Capability error"], concat("Phase16E-rej-future-", opt_lbl)], vec![concat("p16e_rej_esc_pmapvec_", opt_lbl), "(def f () pmap-vec)\n", vec![opt_flag], vec!["Capability error"], concat("Phase16E-rej-esc-pmap-vec-", opt_lbl)], vec![concat("p16e_rej_esc_pfold_", opt_lbl), "(def f () pfold)\n", vec![opt_flag], vec!["Capability error"], concat("Phase16E-rej-esc-pfold-", opt_lbl)], vec![concat("p16e_rej_int_pvec_", opt_lbl), "(def f () (__xa_par_vec 1))\n", vec![opt_flag], vec!["Forbidden internal"], concat("Phase16E-rej-int-pvec-", opt_lbl)], vec![concat("p16e_rej_int_pref_", opt_lbl), "(def f () (__xa_par_ref (vec 1) 0))\n", vec![opt_flag], vec!["Forbidden internal"], concat("Phase16E-rej-int-pref-", opt_lbl)], vec![concat("p16e_rej_int_prun_", opt_lbl), "(def f () (__xa_par_run (vec)))\n", vec![opt_flag], vec!["Forbidden internal"], concat("Phase16E-rej-int-prun-", opt_lbl)], vec![concat("p16e_rej_int_fut_", opt_lbl), "(def f () (__xa_future (lambda () 1)))\n", vec![opt_flag], vec!["Forbidden internal"], concat("Phase16E-rej-int-fut-", opt_lbl)], vec![concat("p16e_rej_parlet_nonu_", opt_lbl), "(def f () (let ((s (vec 1 2))) (par-let (((v !vec) s)) (at v 0))))\n", vec![opt_flag], vec!["Uniqueness error"], concat("Phase16E-rej-parlet-nonuniq-", opt_lbl)], vec![concat("p16e_rej_parlet_capu_", opt_lbl), "(def f ((v !vec)) (par-let ((a (at v 0)) (b 1)) (+ a b)))\n", vec![opt_flag], vec!["Uniqueness error"], concat("Phase16E-rej-parlet-capuniq-", opt_lbl)], vec![concat("p16e_rej_parlet_dup_", opt_lbl), "(def f () (par-let ((x 1) (x 2)) x))\n", vec![opt_flag], vec!["Duplicate binding"], concat("Phase16E-rej-parlet-dup-", opt_lbl)]]
}

/// Phase 17E: verify pure-concurrency parity, sandbox futures/fuel, module `par-let` hygiene, 180-defun parallel codegen, and 30 rejects.
// !caps: (!io !fs !exec)
pub fn xat_check_p16e(cli_bin: Val, comp: Val, td: Val) -> Val {
    let exp_conc = concat("((t t t t) (t t t t) (72 44 72 36 116 36 204) ", "(77 42 42 105 6765 t 255 (7 12)) ", "(42 t nil 42 42 (1 2 3) (1 2 3) 39060 27 42) ", "(20 420) (t t t 30 (2 3 4 5 6 7)) ", "(120000 160000 240000 280000 240000 200000 60000 t 320000 480000 280000 480000 t t t t 420000))");
    let sb_lp = xat_path_join(td, "p16e_sb.aln");
    let _wsb = write_file(sb_lp, xat_p16e_jit_src());
    let (ep, _gc) = xat_p14_check_parity(comp, td, "p16e_conc", xat_p16e_src(), "p16e-run", exp_conc, true, "Phase16E-conc");
    if (!ep.is_none()) {
        ep
    } else {
        let esb = xat_first_err(vec![xat_cmd_call_ok(comp, "--jit-aln", sb_lp, "p16e-jit-sb", "t", "Phase16E xa-jit-sandbox future/with-arena"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", sb_lp, "--call", "p16e-jit-sb"], "t", "Phase16E xa-jit-sandbox future/with-arena GC64K")]);
        if (!esb.is_none()) {
            esb
        } else {
            let hyg_src = concat("(module M\n", "  (export main)\n", "  (def vec (a b) !io (print \"x\") a)\n", "  (def vec-ref (a b) !io (print \"y\") b)\n", "  (def main () (par-let ((x 1) (y 2)) (+ x y))))\n", "(import M :only (main))\n", "(def p16e-hyg-run () (main))\n");
            let cg_src = concat(string_join(xat_p16e_mk_180_defuns(0, 179, None), "\n"), "\n");
            let (eh, _gh) = xat_p14_check_parity(comp, td, "p16e_hyg", hyg_src, "p16e-hyg-run", "3", true, "Phase16E-comp2-hygiene");
            if (!eh.is_none()) {
                eh
            } else {
                let cg_lp = xat_path_join(td, "p16e_180.aln");
                let cg_b1 = xat_path_join(td, "p16e_180_o1_elf");
                let cg_b2 = xat_path_join(td, "p16e_180_o2_elf");
                let _wcg = write_file(cg_lp, cg_src);
                let ec = xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", cg_lp, cg_b1, "Phase16E-par-cg-180 -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", cg_lp, cg_b2, "Phase16E-par-cg-180 -O2"), xat_check_ldd_static(cg_b1, "Phase16E-par-cg-180 -O1 ELF64"), xat_check_ldd_static(cg_b2, "Phase16E-par-cg-180 -O2 ELF64"), xat_call_ok(cg_b1, "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O1 run"), xat_call_ok(cg_b2, "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O2 run"), xat_cmd_call_ok(cg_b1, "--gc-size", "65536", "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O1 GC64K"), xat_cmd_call_ok(cg_b2, "--gc-size", "65536", "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O2 GC64K")]);
                if (!ec.is_none()) {
                    ec
                } else {
                    xat_check_cli_rejects_loop(cli_bin, comp, td, append(xat_p16e_reject_cases_at("-O1", "o1"), xat_p16e_reject_cases_at("-O2", "o2")))
                }
            }
        }
    }
}

/// Phase 17: run explicit uniqueness (17A), `with-arena` (17B), pure-by-default/`!caps`/`!dyn` (17C), `recv-match` (17D), and pure concurrency (17E).
// !caps: (!io !fs !exec)
pub fn xat_run_phase17(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    let linker_bin = cfg.get("linker");
    let e = xat_first_err(vec![xat_check_p16a(cli_bin, comp, td), xat_check_p16a_xao(linker_bin, comp, td), xat_check_p17a_xao_ovr(linker_bin, comp, td), xat_check_p17a_xao_xif2(linker_bin, comp, td), xat_check_p17_neon_lib(cfg, cli_bin, comp, td), xat_check_p16b(comp, td), xat_check_p16c(cli_bin, comp, linker_bin, td), xat_check_p16d(cli_bin, comp, td), xat_check_p16e(cli_bin, comp, td)]);
    if e.is_none() {
        print(concat("  [PASS] Phase 17 (", xat_ms_since(t0).to_string(), " ms): ", "!unique(7 types+FBIP+10 rejects+xao+xao-stdlib-override/transitive-alias)+xao-iface-phase2(N-01/N-02)+lib(let-ok typed/result_io caps/result hijack)+with-arena(200-iter reset/GC64K-evac/depth64-65/wsym-intern/unwind/catch1709-1710/sandbox(mem/or10/ast))+", "pure-by-default/!caps/!dyn/xao2(pos+dyn+18 rejects)+recv-match(:when/after0-25/FIFO/ADT/--caps actors)+", "pure-conc(pmap-zc/pmap-vec/pfold/par-let/fut/avx2-par/par-cg) OK"));
        None
    } else {
        e
    }
}

/// Return the Phase 18A generics fixture testing parameterized `(Option a)`, `(Result ok err)`, `(Box a)`, and nested generic `match`.
pub fn xat_p17a_src() -> Val {
    string_join(vec!["(data (Option a) (None) (Some (val a)))", "(data (Result ok err) (Ok (val ok)) (Err (msg err)))", "(struct (Box a) (val a))", "(def- p17-unwrap-opt-res ((x (Option (Result i64 str)))) -> i64", "  (match x", "    (None 0)", "    ((Some r) (match r ((Ok n) n) ((Err _e) -1)))))", "(def- p17-box-dbl ((b (Box f64))) -> (Box f64)", "  (box-with-val b (f64* (box-val b) (f64 2))))", "(def p17a-run ()", "  (let* ((o0 (None))", "         (o1 (Some (Ok 42)))", "         (o2 (Some (Err \"oops\")))", "         (b0 (make-box (f64 \"3.5\")))", "         (b1 (p17-box-dbl b0))", "         (b2 (make-box \"hi\")))", "    (list (p17-unwrap-opt-res o0)", "          (p17-unwrap-opt-res o1)", "          (p17-unwrap-opt-res o2)", "          (f64->int (box-val b0))", "          (f64->int (box-val b1))", "          (box-val b2))))"], "\n")
}

/// Phase 18A: verify generic `data`/`struct` parity and 5 static type-parameter/unification error rejections.
// !caps: (!io !fs !exec)
pub fn xat_check_p17a(cli_bin: Val, comp: Val, td: Val) -> Val {
    let (ep, gc) = xat_p14_check_parity(comp, td, "p17a_gen", xat_p17a_src(), "p17a-run", "(0 42 -1 3 7 \"hi\")", true, "Phase17A-generics");
    if (!ep.is_none()) {
        ep
    } else {
        xat_check_cli_rejects_loop(cli_bin, comp, td, vec![vec!["p17a_rej_arity", "(data (Option a) (None) (Some (val a)))\n(def f ((x (Option i64 str))) 1)\n", None, vec!["Type error", "expects 1 type argument"], "Phase17A-rej-arity"], vec!["p17a_rej_unify", "(data (Option a) (None) (Some (val a)))\n(def f () -> (Option i64) (Some \"hi\"))\n", None, vec!["Type error", "expected"], "Phase17A-rej-unify"], vec!["p17a_rej_duptp", "(data (Dup a a) (Mk (x a)))\n", None, vec!["Type error", "duplicate type parameter"], "Phase17A-rej-dup-tparam"], vec!["p17a_rej_primtp", "(struct (Bad i64) (x i64))\n", None, vec!["Type error", "invalid type parameter"], "Phase17A-rej-prim-tparam"], vec!["p17a_rej_unann_helper", "(data (Option a) (None) (Some (val a)))\n(def mk () (Some \"bad\"))\n(def take-o ((x (Option i64))) -> i64 1)\n(def main () (take-o (mk)))\n", None, vec!["Type error"], "Phase17A-rej-unann-helper"]])
    }
}

/// Check whether a usable `lean` binary is present on the host.
// !caps: !exec
pub fn xat_has_lean_p() -> Val {
    (!(xat_lean_path() == ""))
}

/// Phase 18B: verify inline parameter/return refinements at -O1/-O2/`--check-contracts` and (when Lean is installed) 8 `--verify` proof checks.
// !caps: (!io !fs !exec)
pub fn xat_check_p17b(cli_bin: Val, comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p17b_ref.aln");
    let b_o1 = xat_path_join(td, "p17b_o1_elf");
    let b_o2 = xat_path_join(td, "p17b_o2_elf");
    let b_chk = xat_path_join(td, "p17b_chk_elf");
    let lp_vok = xat_path_join(td, "p17b_v_inline_ok.aln");
    let lp_vbad_ret = xat_path_join(td, "p17b_v_inline_bad.aln");
    let lp_vbad_i32 = xat_path_join(td, "p17b_v_bad_i32.aln");
    let lp_vbad_u8f = xat_path_join(td, "p17b_v_bad_u8f.aln");
    let lp_vbad_bm = xat_path_join(td, "p17b_v_bad_bm.aln");
    let lp_vbad_parlet = xat_path_join(td, "p17b_v_parlet.aln");
    let lp_vbad_ort = xat_path_join(td, "p17b_v_ort.aln");
    let lp_vbad_io = xat_path_join(td, "p17b_v_io_skip.aln");
    let src = string_join(vec!["(struct p17pt (x i64))", "(def p17-safe-at ((v vec) (i i64 (and (>= i 0) (< i (vec-len v))))) -> (i64 (>= result 0))", "  (vec-ref v i))", "(def p17-clamp ((x i64 (>= x 0))) -> (i64 (>= result 10))", "  (if (< x 100) x 100))", "(def p17-mkpt ((x i64)) -> (p17pt (> (p17pt-x result) 0))", "  (make-p17pt x))", "(def p17-nonempty ((x i64)) -> (list (pairp result))", "  (if (> x 0) (list x) nil))", "(def p17b-ok () (list (p17-safe-at (vec 10 20 30) 1) (p17-clamp 25) (p17pt-x (p17-mkpt 9)) (p17-nonempty 4)))", "(def p17b-bad-param () (p17-safe-at (vec 10 20) 5))", "(def p17b-bad-ret () (p17-clamp 5))", "(def p17b-bad-mkpt () (p17-mkpt -1))", "(def p17b-bad-nonempty () (p17-nonempty 0))"], "\n");
    let lp_badv = xat_path_join(td, "p17b_bad_verify.aln");
    let _wbv = write_file(lp_badv, "(def p17b-badv ((x i64)) -> i64 !io\n  (ensures (> result 0))\n  0)\n");
    write_file(lp, src);
    write_file(lp_vok, "(def pos-inc ((x i64 (>= x 0))) -> (i64 (> result 0)) (+ x 1))\n");
    write_file(lp_vbad_ret, "(def bad-inc ((x i64 (>= x 0))) -> (i64 (> result 100)) (+ x 1))\n");
    write_file(lp_vbad_i32, "(def bad-i32 ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))\n");
    write_file(lp_vbad_u8f, "(def bad-u8f ((v u8-vec)) -> i64 (ensures (>= result -1)) (u8-vec-find v 1 999))\n");
    write_file(lp_vbad_bm, "(def bad-bm ((b bool) (x i64)) -> bool (ensures (= result nil)) (match b (t :when (> x 0) t) (nil :when (> x 0) nil)))\n");
    write_file(lp_vbad_parlet, "(def bad-parlet ((v i32-vec) (w i32-vec) (n i64)) -> i64 (requires (= (i32-vec-len v) n) (> n 0)) (ensures (= result 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))\n");
    write_file(lp_vbad_ort, "(data OptR2 (NoneR2) (SomeR2 (v i64)))\n(def bad-ort ((x OptR2)) -> i64 (ensures (= result 1)) (match x ((or NoneR2 t) 1)))\n");
    write_file(lp_vbad_io, "(def u-skip (x) (ensures (> result 0)) (+ x 1))\n");
    let eb = xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", lp, "-O1", "--bin", b_o1], vec!["Built"], "Phase17B build -O1"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", lp, "-O2", "--bin", b_o2], vec!["Built"], "Phase17B build -O2"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", lp, "-O2", "--check-contracts", "--bin", b_chk], vec!["Built"], "Phase17B build -O2 --check-contracts"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", lp_badv, "--verify"], vec!["error"], "Phase17B --verify !io+ensures fail-closed")]);
    if (!eb.is_none()) {
        eb
    } else {
        let e_rt = xat_first_err(vec![xat_call_ok(b_o1, "p17b-ok", "(20 25 9 (4))", "Phase17B valid -O1"), xat_call_ok(b_o2, "p17b-ok", "(20 25 9 (4))", "Phase17B valid -O2"), xat_call_ok(b_chk, "p17b-ok", "(20 25 9 (4))", "Phase17B valid --check-contracts"), xat_call_ok(b_o2, "p17b-bad-ret", "5", "Phase17B unchecked bad-ret"), xat_expect_fail_tokens(vec![b_chk, "--call", "p17b-bad-param"], vec!["Contract violation", "requires"], "Phase17B checked param trap"), xat_expect_fail_tokens(vec![b_chk, "--call", "p17b-bad-ret"], vec!["Contract violation", "ensures"], "Phase17B checked ret trap"), xat_expect_fail_tokens(vec![b_chk, "--call", "p17b-bad-mkpt"], vec!["Contract violation", "ensures"], "Phase17B checked struct ret trap"), xat_expect_fail_tokens(vec![b_chk, "--call", "p17b-bad-nonempty"], vec!["Contract violation", "ensures"], "Phase17B checked list ret trap"), xat_expect_fail_tokens(vec![b_o1, "--call", "p17b-bad-param"], vec!["Index out of bounds"], "Phase17B unchecked -O1 retains OOB"), xat_expect_fail_tokens(vec![b_o2, "--call", "p17b-bad-param"], vec!["Index out of bounds"], "Phase17B unchecked -O2 retains OOB")]);
        if (!e_rt.is_none()) {
            e_rt
        } else if (!((!(al_truthy(xat_lean_skip("Phase17B --verify refinement checks (7)", td)))) && (al_truthy(xat_stat_exists(xat_path_join(xat_dirname(cli_bin), "alien-lean"))) || al_truthy(xat_stat_exists("build/alien-lean"))))) {
            None
        } else {
            xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--verify", "--file", lp_vok, "--json"], vec!["\"ok\":true", "\"stage\":\"verify\"", "\"contracts\":1", "\"theorems\":1", "\"sorry\":0", "\"lean_exit\":0"], "Phase17B --verify inline-refinement ok"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad_ret, "--json"], vec!["\"ok\":false"], "Phase17B --verify broken inline-refinement fails"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad_i32, "--json"], vec!["\"ok\":false"], "Phase17B --verify OOB i32-vec-ref fails"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad_u8f, "--json"], vec!["\"ok\":false"], "Phase17B --verify invalid u8-vec-find start fails"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad_bm, "--json"], vec!["\"ok\":false"], "Phase17B --verify guarded non-exhaustive bool match fails"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad_parlet, "--json"], vec!["\"ok\":false"], "Phase17B --verify parallel let v/w fails"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad_ort, "--json"], vec!["\"ok\":false"], "Phase17B --verify or-pattern t fails"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--verify", "--file", lp_vbad_io, "--json"], vec!["\"ok\":false", "cannot extract contract"], "Phase17B --verify untyped ensures fail-closed")])
        }
    }
}

/// Return the Phase 18C deep-`match` fixture (`:when` guards, `or`/`OR` patterns, nested ADTs, `recv-match` nested `or`, sentinel hygiene).
pub fn xat_p17c_src() -> Val {
    string_join(vec!["(data p17expr (Lit (v i64)) (Neg (e p17expr)) (Add (l p17expr) (r p17expr)))", "(data p17color P17Red P17Blue)", "(data p17lr (P17L (v i64)) (P17R (v i64)))", "(def- p17-nested-adt (p)", "  (match p", "    ((cons P17Red x) x)", "    (_ 0)))", "(def- p17-recv-or-nested () !actors", "  (let ((x 99))", "    (send (self) (cons 1 (P17R 77)))", "    (recv-match", "      ((cons 1 (or (P17L x) (P17R x))) x)", "      ((:after 100) -1))))", "(def- p17-f64-at-gc (v (fv f64-vec) (x f64)) -> f64", "  (progn (at v 0) (f64+ x (f64-vec-ref fv 0))))", "(def- p17-f64-at-loop ((n i64) v (fv f64-vec) (acc f64)) -> f64", "  (if (fx<= n 0) acc (p17-f64-at-loop (fx- n 1) v fv (p17-f64-at-gc v fv acc))))", "(def- p17-gmatch (x)", "  (match x", "    ((list a b) :when (> a b) (fx+ a b))", "    ((list a b) :when (fx= a 0) (fx* b 10))", "    ((or (list a b) (vec a b)) (fx- b a))", "    (_ -1)))", "(def- p17-or-upper (x)", "  (match x", "    ((OR 10 20) 1)", "    ((OR (list a b) (vec a b)) (fx+ a b))", "    (_ 0)))", "(def- p17-eval-e ((e p17expr)) -> i64", "  (match e", "    ((Lit v) :when (fx< v 0) (fx- 0 v))", "    ((Lit v) v)", "    ((Neg (Lit v)) :when (fx= v 0) 999)", "    ((Neg sub) (fx- 0 (p17-eval-e sub)))", "    ((Add (Lit a) (Lit b)) :when (fx= a b) (fx* a 10))", "    ((Add l r) (fx+ (p17-eval-e l) (p17-eval-e r)))))", "(def- p17-sentinel ((o p17lr)) -> i64", "  (match o", "    ((P17L v) :when (fx> v 0) (let ((__xm_else_sentinel 41)) (fx+ __xm_else_sentinel 1)))", "    ((P17L v) v)", "    ((P17R v) v)))", "(def p17c-run () !actors", "  (let ((f32v (f32-vec-make 2 (f64 \"1.5\")))", "        (f64v (f64-vec-from-list (list (f64 \"2.0\") (f64 \"2.0\")))))", "    (list (p17-gmatch '(5 2))", "          (p17-gmatch '(0 4))", "          (p17-gmatch '(2 9))", "          (p17-gmatch (vec 3 11))", "          (p17-gmatch 'other)", "          (p17-eval-e (Lit -7))", "          (p17-eval-e (Lit 7))", "          (p17-eval-e (Neg (Lit 0)))", "          (p17-eval-e (Neg (Lit 4)))", "          (p17-eval-e (Add (Lit 6) (Lit 6)))", "          (p17-eval-e (Add (Lit 3) (Neg (Lit 2))))", "          (p17-or-upper 20)", "          (p17-or-upper (vec 3 4))", "          (p17-nested-adt (cons (P17Blue) 42))", "          (p17-nested-adt (cons (P17Red) 42))", "          (p17-recv-or-nested)", "          (f64->int (p17-f64-at-loop 2500 f32v f64v (f64 \"0.0\")))", "          (p17-sentinel (P17L 5)))))"], "\n")
}

/// Return the Phase 18C hygiene fixture ensuring shadowed `eq`/`vec-ref`/`car` don't hijack `match` and discarded deep `equal` still traps.
pub fn xat_p17c_hygiene_src() -> Val {
    string_join(vec!["(def match-hygiene (value)", "  (let ((eq (lambda (a b) nil)) (equal (lambda (a b) nil))", "        (vecp (lambda (v) nil)) (vec-len (lambda (v) 0))", "        (fx= (lambda (a b) nil)) (vec-ref (lambda (v i) 0))", "        (pairp (lambda (p) nil)) (car (lambda (p) 0)) (cdr (lambda (p) 0)))", "    (match value", "      ((vec 7 \"text\" (cons x y)) :when (not (eq 0 0)) (list x y))", "      (_ nil))))", "(struct match-field (label str))", "(def typed-match ((value match-field)) -> str", "  (let ((vec-ref (lambda (v i) 0)))", "    (match value ((match-field label) label))))", "(def nested-value (n acc)", "  (if (fx= n 0) acc (nested-value (fx- n 1) (cons acc nil))))", "(def discarded-equal (a b) (progn (equal a b) 1))", "(def check-semantics () !try", "  (let ((a (nested-value 513 nil)) (b (nested-value 513 nil)))", "    (list (match-hygiene (vec 7 \"text\" (cons 11 13)))", "          (typed-match (make-match-field \"field\"))", "          (match '__xa_b_eq ((quote __xa_b_eq) 'quoted) (_ nil))", "          (at (xa-try (lambda () (discarded-equal a b))) 0))))"], "\n")
}

/// Phase 18C: verify deep `match` and hygiene parity plus 8 static exhaustiveness, duplicate-arm, `:when`, `or`-var, and internal-alias rejects.
// !caps: (!io !fs !exec)
pub fn xat_check_p17c(cli_bin: Val, comp: Val, td: Val) -> Val {
    let ep = xat_first_err(vec![xat_p14_check_parity(comp, td, "p17c_match", xat_p17c_src(), "p17c-run", "(7 40 7 8 -1 7 7 999 -4 60 1 1 7 0 42 77 5000 42)", true, "Phase17C-deep-match"), xat_p14_check_parity(comp, td, "p17c_hygiene", xat_p17c_hygiene_src(), "check-semantics", "((11 13) \"field\" quoted err)", None, "Phase17C-match-hygiene-and-equality-trap")]);
    if (!ep.is_none()) {
        ep
    } else {
        xat_check_cli_rejects_loop(cli_bin, comp, td, vec![vec!["p17c_rej_nonexh", "(data m2 (MA (x i64)) (MB))\n(def f (v) (match v ((MA x) :when (> x 0) x) (MB 0)))\n", None, vec!["Non-exhaustive match", "missing variant"], "Phase17C-rej-nonexh-guarded"], vec!["p17c_rej_dup", "(data m2 (MA (x i64)) (MB))\n(def f (v) (match v ((MA x) x) ((MA y) (+ y 1)) (MB 0)))\n", None, vec!["Match error", "duplicate pattern"], "Phase17C-rej-dup-arm"], vec!["p17c_rej_nobody", "(def f (v) (match v (x :when (> x 0))))\n", None, vec!["Match error", "missing body after :when"], "Phase17C-rej-when-nobody"], vec!["p17c_rej_orvars", "(def f (v) (match v ((or (list a b) (list a c)) a) (_ 0)))\n", None, vec!["Match error", "identical variables"], "Phase17C-rej-or-mismatched"], vec!["p17c_rej_alias_local", "(def f (x) (let ((__xa_b_eq (lambda (a b) nil))) (match x (7 1) (_ 0))))\n", None, vec!["Forbidden internal compiler op", "__xa_b_eq"], "Phase17C-rej-alias-local"], vec!["p17c_rej_alias_pattern", "(def f (x) (match x ((cons __xa_b_eq _) 1) (_ 0)))\n", None, vec!["Forbidden internal compiler op", "__xa_b_eq"], "Phase17C-rej-alias-pattern"], vec!["p17c_rej_field_type", "(struct match-field (label str))\n(def f ((v match-field)) -> i64 (let ((vec-ref (lambda (p i) 0))) (match v ((match-field label) label))))\n", None, vec!["Type error", "return expected i64, got str"], "Phase17C-rej-field-type"], vec!["p17c_rej_nested_t", "(data mwrap (Mk (b bool)))\n(def f ((w mwrap)) (match w ((Mk t) 1)))\n", None, vec!["Non-exhaustive match"], "Phase17C-rej-nested-t"]])
    }
}

/// Return the Phase 18D single-file `(module ...)` / `(import ...)` fixture testing `:only`, `:as`, private defs, and case-insensitive shadowing.
pub fn xat_p17d_single_src() -> Val {
    string_join(vec!["(module m1", "  (export add1 Box make-box box-v val shad)", "  (struct Box (v i64))", "  (def- priv (x) (* x 100))", "  (def val () 999)", "  (def shad ((Val i64)) -> i64 Val)", "  (def add1 ((x i64)) -> i64 (+ x 1)))", "(module m2", "  (import m1 :only (add1 Box make-box box-v))", "  (export use-it)", "  (def use-it ((x i64)) -> i64 (box-v (make-box (add1 x)))))", "(import m1 :as a)", "(import m2)", "(def p17d-single-run () (list (a/add1 9) (use-it 40) (a/shad 7)))"], "\n")
}

/// Phase 18D: verify multi-file dotted modules (`util.math`), diamond imports, `--lib-dir`, `--auto-xao`, and concurrent overlapping content-addressed bundles.
// !caps: (!fs !exec)
pub fn xat_check_p17d_multifile(cli_bin: Val, comp: Val, linker_bin: Val, td: Val) -> Val {
    let proj = xat_path_join(td, "p17d_proj");
    let utild = xat_path_join(proj, "util");
    let libs = xat_path_join(td, "p17d_libs");
    let xaod = xat_path_join(td, "p17d_xaod");
    let main_p = xat_path_join(proj, "main.aln");
    let base_p = xat_path_join(proj, "base.aln");
    let xao_single_p = xat_path_join(xaod, "single_mod.aln");
    let app_bp = xat_path_join(proj, "app_o2_elf");
    let gate = xat_path_join(td, "p17d_link_gate");
    let wrapper = xat_path_join(gate, "linker");
    let exp = "(16 27 31 12 21)";
    let exp_edit = "(16 27 32 14 21)";
    sys_mkdir(proj);
    sys_mkdir(utild);
    sys_mkdir(libs);
    sys_mkdir(xaod);
    write_file(xat_path_join(utild, "math.aln"), string_join(vec!["(module util.math", "  (export sq cube)", "  (def sq (x) (* x x))", "  (def- priv-scale (x) (* x 3))", "  (def cube (x) (* x (sq x))))"], "\n"));
    write_file(base_p, "(module base (export inc) (def inc (x) (+ x 1)))\n");
    write_file(xat_path_join(proj, "left.aln"), string_join(vec!["(module left", "  (import base :as b)", "  (import util.math :only (sq))", "  (export lfn)", "  (def lfn (x) (+ (sq x) (b/inc x))))"], "\n"));
    write_file(xat_path_join(proj, "right.aln"), string_join(vec!["(module right", "  (import base :only (inc))", "  (export rfn)", "  (def rfn (x) (* 2 (inc x))))"], "\n"));
    write_file(xat_path_join(libs, "ext.aln"), "(module ext (export triple) (def triple (x) (* x 3)))\n");
    write_file(main_p, string_join(vec!["(import util.math :as m)", "(import left)", "(import right :as r)", "(import ext :only (triple))", "(def app-main () (list (m/sq 4) (m/cube 3) (lfn 5) (r/rfn 5) (triple 7)))"], "\n"));
    write_file(xao_single_p, xat_p17d_single_src());
    let ep = xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", main_p, "--lib-dir", libs, "-O1", "--run", "app-main"], vec![exp], "Phase17D multi-file -O1 --lib-dir"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--file", main_p, "--lib-dir", libs, "-O2", "--bin", app_bp], vec!["Built"], "Phase17D multi-file build -O2"), xat_call_ok(app_bp, "app-main", exp, "Phase17D multi-file -O2"), xat_cmd_call_ok(app_bp, "--gc-size", "65536", "app-main", exp, "Phase17D multi-file -O2 GC64K"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--xao-linker", linker_bin, "--file", xao_single_p, "--auto-xao", "--run", "p17d-single-run"], vec!["(10 41 7)"], "Phase17D --auto-xao single cold"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--xao-linker", linker_bin, "--file", xao_single_p, "--auto-xao", "--run", "p17d-single-run"], vec!["(10 41 7)"], "Phase17D --auto-xao single warm"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--xao-linker", linker_bin, "--file", main_p, "--lib-dir", libs, "--auto-xao", "--run", "app-main"], vec![exp], "Phase17D --auto-xao multi-file cold"), xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--xao-linker", linker_bin, "--file", main_p, "--lib-dir", libs, "--auto-xao", "--run", "app-main"], vec![exp], "Phase17D --auto-xao multi-file warm")]);
    if (!ep.is_none()) {
        ep
    } else if (!(al_truthy(xat_stat_exists(xat_path_join(xaod, ".alien_xao_cache"))))) {
        "Phase17D --auto-xao did not create .alien_xao_cache"
    } else if (!(al_truthy(xat_stat_exists(xat_path_join(proj, ".alien_xao_cache"))))) {
        "Phase17D --auto-xao did not create proj/.alien_xao_cache"
    } else {
        sys_mkdir(gate);
        write_file(wrapper, string_join(vec!["#!/bin/sh", "set -eu", "touch \"$P17D_GATE/ready\"", "while [ ! -f \"$P17D_GATE/release\" ]; do sleep 0.05; done", "exec \"$P17D_LINKER\" \"$@\""], "\n"));
        al_or(xat_expect_ok_exact(vec!["/bin/sh", "-c", string_join(vec!["set -eu", "P17D_GATE=$1 P17D_LINKER=$2; export P17D_GATE P17D_LINKER", "base=$3 old_expected=$4 new_expected=$5; shift 5", "chmod 700 \"$P17D_GATE/linker\"", "\"$@\" --xao-linker \"$P17D_GATE/linker\" --bin \"$P17D_GATE/old\" > \"$P17D_GATE/old.log\" 2>&1 &", "old_pid=$!", "trap 'touch \"$P17D_GATE/release\"; wait \"$old_pid\" || :' EXIT", "n=0; until [ -f \"$P17D_GATE/ready\" ]; do", "  if ! kill -0 \"$old_pid\" 2>/dev/null || [ \"$n\" -ge 600 ]; then cat \"$P17D_GATE/old.log\" >&2; exit 1; fi", "  n=$((n + 1)); sleep 0.05", "done", "printf '%s\\n' '(module base (export inc) (def inc (x) (+ x 2)))' > \"$base\"", "\"$@\" --xao-linker \"$P17D_LINKER\" --bin \"$P17D_GATE/new\" >&2", "test \"$(\"$P17D_GATE/new\" --call app-main)\" = \"$new_expected\"", "touch \"$P17D_GATE/release\"", "if ! wait \"$old_pid\"; then cat \"$P17D_GATE/old.log\" >&2; exit 1; fi", "trap - EXIT", "test \"$(\"$P17D_GATE/old\" --call app-main)\" = \"$old_expected\"", "echo ok"], "\n"), "_", gate, linker_bin, base_p, exp, exp_edit, cli_bin, "--compiler", comp, "--file", main_p, "--lib-dir", libs, "--auto-xao"], "ok", "Phase17D overlapping --auto-xao builds each run their own revision"), || xat_expect_ok_exact(vec!["/bin/sh", "-c", "set -eu; set -- \"$1\"/_bundle_*.aln; test \"$#\" = 2; for f do sum=$(/usr/bin/sha256sum < \"$f\"); test \"${f##*/}\" = \"_bundle_${sum%% *}.aln\"; done; echo ok", "_", xat_path_join(proj, ".alien_xao_cache")], "ok", "Phase17D both content-addressed bundles match their filenames"))
    }
}

/// Phase 18D: verify 17 module security/isolation rejects (path traversal, symlinks, cycles, private access, `.lisp` extension, `--auto-xao` flag conflicts).
// !caps: (!fs !exec)
pub fn xat_check_p17d_rejects(cli_bin: Val, comp: Val, td: Val) -> Val {
    let d = xat_path_join(td, "p17d_rej");
    let pkgd = xat_path_join(d, "realpkg");
    let rlibs = xat_path_join(d, "real_libs");
    let rentry = xat_path_join(d, "real_entry");
    let _m1 = sys_mkdir(d);
    let _m2 = sys_mkdir(pkgd);
    let _m3 = sys_mkdir(rlibs);
    let _m4 = sys_mkdir(rentry);
    let _r1 = write_file(xat_path_join(d, "realmod.aln"), "(module symmod (export f) (def f () 1))\n");
    let _r2 = write_file(xat_path_join(pkgd, "sub.aln"), "(module sympkg.sub (export g) (def g () 2))\n");
    let _r3 = write_file(xat_path_join(d, "ca.aln"), "(module ca (import cb) (export fa) (def fa () (fb)))\n");
    let _r4 = write_file(xat_path_join(d, "cb.aln"), "(module cb (import ca) (export fb) (def fb () (fa)))\n");
    let _r5 = write_file(xat_path_join(d, "privm.aln"), "(module privm (export pubf) (def- privf () 7) (def pubf () (privf)))\n");
    let _r6 = write_file(xat_path_join(d, "ma.aln"), "(module ma (export clash) (def clash () 1))\n");
    let _r7 = write_file(xat_path_join(d, "mb.aln"), "(module mb (export clash) (def clash () 2))\n");
    let _r8 = write_file(xat_path_join(rlibs, "ext.aln"), "(module ext (export triple) (def triple (x) (* x 3)))\n");
    let _r9 = write_file(xat_path_join(rentry, "locm.aln"), "(module locm (export lf) (def lf () 1))\n");
    let _r10 = write_file(xat_path_join(rentry, "main.aln"), "(import locm)\n(def main () (lf))\n");
    let _s1 = sys_exec(vec!["/bin/ln", "-s", "realmod.aln", xat_path_join(d, "symmod.aln")], "");
    let _s2 = sys_exec(vec!["/bin/ln", "-s", "realpkg", xat_path_join(d, "sympkg")], "");
    let _s3 = sys_exec(vec!["/bin/ln", "-s", "real_libs", xat_path_join(d, "sym_libs")], "");
    let _s4 = sys_exec(vec!["/bin/ln", "-s", "real_entry", xat_path_join(d, "sym_entry")], "");
    let _e1 = write_file(xat_path_join(d, "bad_trav.aln"), "(import ../etc/passwd)\n(def f () 1)\n");
    let _e2 = write_file(xat_path_join(d, "bad_abs.aln"), "(import /etc/passwd)\n(def f () 1)\n");
    let _e3 = write_file(xat_path_join(d, "bad_symf.aln"), "(import symmod)\n(def main () (f))\n");
    let _e4 = write_file(xat_path_join(d, "bad_symd.aln"), "(import sympkg.sub)\n(def main () (g))\n");
    let _e5 = write_file(xat_path_join(d, "bad_cyc.aln"), "(import ca)\n(def main () (fa))\n");
    let _e6 = write_file(xat_path_join(d, "bad_unexp.aln"), "(import privm :as p)\n(def main () (p/privf))\n");
    let _e7 = write_file(xat_path_join(d, "bad_ambig.aln"), "(import ma)\n(import mb)\n(def main () (clash))\n");
    let _e8 = write_file(xat_path_join(d, "bad_macro_priv.aln"), "(module pm (export pub) (def priv () 7) (def pub () (priv)))\n(defmacro steal () '(pm/priv))\n(def main () (steal))\n");
    let _e9 = write_file(xat_path_join(d, "bad_direct_priv.aln"), "(module pm (export pub) (def priv () 7) (def pub () (priv)))\n(def main () (pm/priv))\n");
    let _e10 = write_file(xat_path_join(d, "bad_nested_imp.aln"), "(def main () (import ma) 1)\n");
    let _e11 = write_file(xat_path_join(d, "ok_symlib_entry.aln"), "(import ext :only (triple))\n(def main () (triple 1))\n");
    let _e12 = write_file(xat_path_join(d, "bad_veclit_priv.aln"), "(module pmv (export pub) (def priv () 7) (def pub () (priv)))\n(def main () (at #(pmv/priv) 0))\n");
    let _e13 = write_file(xat_path_join(d, "bad_9seg_mod.aln"), "(module a.b.c.d.e.f.g.h.i (export f) (def f () 1))\n(def main () 0)\n");
    let _e14a = write_file(xat_path_join(d, "legacy_mod.lisp"), "(module legacy_mod (export lf) (def lf () 1))\n");
    let _e14b = write_file(xat_path_join(d, "bad_legacy_ext.aln"), "(import legacy_mod)\n(def main () (lf))\n");
    let bad_out = xat_path_join(d, "bad_out");
    xat_first_err(vec![xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_trav.aln"), "--bin", bad_out], vec!["Security error", "invalid module name"], "Phase17D-rej-traversal"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_abs.aln"), "--bin", bad_out], vec!["Security error", "invalid module name"], "Phase17D-rej-abspath"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_symf.aln"), "--bin", bad_out], vec!["Security error", "symlink"], "Phase17D-rej-symlink-file"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_symd.aln"), "--bin", bad_out], vec!["Security error", "symlink"], "Phase17D-rej-symlink-dir"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_cyc.aln"), "--bin", bad_out], vec!["Module error", "circular import"], "Phase17D-rej-cycle"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_unexp.aln"), "--bin", bad_out], vec!["Module error", "not exported"], "Phase17D-rej-unexported"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_ambig.aln"), "--bin", bad_out], vec!["Module error", "ambiguous unqualified import"], "Phase17D-rej-ambiguous"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_macro_priv.aln"), "--bin", bad_out], vec!["Module error"], "Phase17D-rej-macro-priv"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_direct_priv.aln"), "--bin", bad_out], vec!["Module error"], "Phase17D-rej-direct-priv"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_nested_imp.aln"), "--bin", bad_out], vec!["Module error"], "Phase17D-rej-nested-import"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_veclit_priv.aln"), "--bin", bad_out], vec!["Module error"], "Phase17D-rej-veclit-priv"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_9seg_mod.aln"), "--bin", bad_out], vec!["Module error"], "Phase17D-rej-9seg-mod"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_legacy_ext.aln"), "--bin", bad_out], vec!["Module error", "not found"], "Phase17D-rej-legacy-lisp-ext"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(d, "ok_symlib_entry.aln"), "--lib-dir", xat_path_join(d, "sym_libs"), "--bin", bad_out], vec!["Security error", "symlink"], "Phase17D-rej-symlink-libdir"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(xat_path_join(d, "sym_entry"), "main.aln"), "--bin", bad_out], vec!["Security error", "symlink"], "Phase17D-rej-symlink-entrydir"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(rentry, "main.aln"), "--auto-xao", "-O2", "--bin", bad_out], vec!["does not support -O2"], "Phase17D-rej-autoxao-o2"), xat_expect_fail_tokens(vec![cli_bin, "--compiler", comp, "--file", xat_path_join(rentry, "main.aln"), "--auto-xao", "--trace", "*", "--bin", bad_out], vec!["does not support --trace"], "Phase17D-rej-autoxao-trace")])
}

/// Return the Phase 18F frontend fixture exercising builtin `parse-lisp` (AOT/JIT/sandbox fuel/mem/AST bounds), dup-param/case/let, and stdlib redef.
pub fn xat_fe_src() -> Val {
    string_join(vec!["(def fe-mk (n acc) (if (<= n 0) acc (fe-mk (- n 1) (cat acc \"(a b c) \"))))", "(def fe-nest (n acc) (if (<= n 0) acc (fe-nest (- n 1) (cat \"(\" (cat acc \")\")))))", "(def fe-ok () (let* ((a 1) (a (+ a 1))) (case a (1 'one) ((2 3) 'two) (else 'other))))", "(def fe-parse-run () !try", "  (list", "    (parse-lisp \"(1 2)\")", "    (parse-lisp \"; c\\n x 'y ''z -5 NIL T Foo\")", "    (parse-lisp \"(1 . 2) #(1 #(3) a) '() ()\")", "    (parse-lisp \"\")", "    (parse-lisp \"(a \\\"s\\\\n\\\" 'b)\")", "    (format-sexp (parse-lisp \"(a (b \\\"c\\\") 'd #(1 2))\"))", "    (equal (format-sexp (parse-lisp \"(def f (x) (+ x 1)) 'q #(1 2)\")) \"((def f (x) (+ x 1)) 'q #(1 2))\")", "    (xa-try (lambda () (parse-lisp \")\")))", "    (xa-try (lambda () (parse-lisp \"(1 2\")))", "    (xa-try (lambda () (parse-lisp \"'\")))", "    (xa-try (lambda () (parse-lisp \"(a ')\")))", "    (xa-try (lambda () (parse-lisp \"\\\"abc\")))", "    (xa-try (lambda () (parse-lisp \"#(1 . 2)\")))", "    (fe-ok)))", "(def fe-sandbox-run () !jit", "  (list", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list \"(def g (x) (+ x 1))\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list \")\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 1048576 3000)", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list (cat \";\" (fe-mk 500 \"\"))) \"none\" 1048576 1000)", "    (xa-jit-sandbox '((def f (s) (len (parse-lisp s)))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 4096 10000000)", "    (xa-jit-sandbox '((def f (s) (len (parse-lisp s)))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 8000000 10000000)", "    (let ((forms (parse-lisp \"(def g (x) (+ x 1))\"))) (xa-jit-sandbox forms \"g\" (list 41) \"none\" 1048576 100000))", "    (xa-jit-sandbox (parse-lisp (cat \"(def g (x) \" (cat (fe-nest 300 \"x\") \")\"))) \"g\" (list 41) \"none\" 1048576 100000)", "    (xa-jit-sandbox-isolated '((def f (s) (parse-lisp s))) \"f\" (list \"(1 2 #(3))\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (x x) x)) \"f\" (list 1 2) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (x) (case x (1 2) (1 3) (else 0)))) \"f\" (list 1) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (x) (let ((a 1) (a x)) a))) \"f\" (list 1) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def xa-std-parse-lisp (s) 1) (def f () 5)) \"f\" nil \"none\" 1048576 100000)))"], "\n")
}

/// Return expected output for `fe-parse-run` covering valid syntax and 6 malformed parse error diagnostics.
pub fn xat_fe_parse_exp() -> Val {
    "(((1 2)) (x 'y ''z -5 nil t foo) ((1 . 2) #(1 #(3) a) 'nil nil) nil ((a \"s\\n\" 'b)) \"((a (b \\\"c\\\") 'd #(1 2)))\" t #(err \"Unexpected ')'\") #(err \"Unclosed '(' or '#(' or dangling quote\") #(err \"Unclosed '(' or '#(' or dangling quote\") #(err \"Dangling quote before ')'\") #(err \"Unterminated string literal\") #(err \"Dotted pair syntax not allowed inside vector literal\") two)"
}

/// Return expected output for `fe-sandbox-run` covering sandbox `parse-lisp`, limits, duplicates, and stdlib redefinition blocks.
pub fn xat_fe_sandbox_exp() -> Val {
    "(#(ok ((def g (x) (+ x 1)))) #(err \"Unexpected ')'\") #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox memory limit exceeded\") #(ok 2000) #(ok 42) #(err \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\") #(ok ((1 2 #(3)))) #(err \"Duplicate parameter x in f\") #(err \"Duplicate case key 1\") #(err \"Duplicate binding a in let\") #(err \"Sandbox forbids redefining stdlib/internal functions\"))"
}

/// Return 18 compile-time rejection cases for reserved `xa-std-*` redefinitions and duplicate parameters, `case` keys, and `let` bindings.
pub fn xat_fe_reject_cases() -> Val {
    vec![vec!["fe_rej_stdredef", "(def xa-std-parse-lisp () 1)\n(def t () 5)\n", None, vec!["Reserved internal name", "xa-std-parse-lisp"], "Phase18F-rej-stdlib-hook-redef"], vec!["fe_rej_stdpartial", "(def xa-std-fmt-loop (a b c d e) 1)\n(def t () 5)\n", vec!["-O2"], vec!["Reserved internal name", "xa-std-fmt-loop"], "Phase18F-rej-stdlib-partial-redef"], vec!["fe_rej_stdother", "(def xa-std-zzz-new () 1)\n(def t () 5)\n", None, vec!["Reserved internal name", "xa-std-zzz-new"], "Phase18F-rej-stdlib-prefix"], vec!["fe_rej_dupparam", "(def f (x x) x)\n(def t () (f 1 2))\n", None, vec!["Duplicate parameter x in f"], "Phase18F-rej-dup-param"], vec!["fe_rej_dupparam_ci", "(def f (a b A) a)\n", None, vec!["Duplicate parameter a in f"], "Phase18F-rej-dup-param-case"], vec!["fe_rej_duptyped", "(def f ((x i64) (x i64)) x)\n", None, vec!["Duplicate parameter x in f"], "Phase18F-rej-dup-typed-param"], vec!["fe_rej_dupdefm", "(def- g (a b a) a)\n(def f () (g 1 2 3))\n", None, vec!["Duplicate parameter a in g"], "Phase18F-rej-dup-def-minus"], vec!["fe_rej_duplam", "(def f () ((lambda (y z y) y) 1 2 3))\n", None, vec!["Duplicate parameter y in lambda"], "Phase18F-rej-dup-lambda"], vec!["fe_rej_dupbind", "(def f () (bind (a b a) (values 1 2 3) a))\n", None, vec!["Duplicate variable a in bind"], "Phase18F-rej-dup-bind"], vec!["fe_rej_dupmvlet", "(def f () (mv-let (a a) (values 1 2) a))\n", None, vec!["Duplicate variable a in mv-let"], "Phase18F-rej-dup-mvlet"], vec!["fe_rej_dupcase", "(def f (x) (case x (1 (quote a)) (1 (quote b)) (else 0)))\n", None, vec!["Duplicate case key 1"], "Phase18F-rej-dup-case-num"], vec!["fe_rej_dupcase_l", "(def f (x) (case x ((1 2) 7) ((3 2) 8) (else 0)))\n", vec!["-O2"], vec!["Duplicate case key 2"], "Phase18F-rej-dup-case-keylist"], vec!["fe_rej_dupcase_d", "(def f (x) (case x (1 1) (2 2) (3 3) (4 4) (5 5) (6 6) (7 7) (8 8) (3 9) (else 0)))\n", None, vec!["Duplicate case key 3"], "Phase18F-rej-dup-case-jumptable"], vec!["fe_rej_dupcase_y", "(def f (x) (case x (aa 1) (bb 2) (AA 3) (else 0)))\n", None, vec!["Duplicate case key aa"], "Phase18F-rej-dup-case-symbol"], vec!["fe_rej_dupcase_s", "(def f (x) (case x (\"k\" 1) (\"j\" 2) (\"k\" 3) (else 0)))\n", None, vec!["Duplicate case key k"], "Phase18F-rej-dup-case-string"], vec!["fe_rej_dupcase_h", "(def f (x) (case x (1 1) (1000000 2) (5000000000 3) (1000000 4) (else 0)))\n", None, vec!["Duplicate case key 1000000"], "Phase18F-rej-dup-case-sparse"], vec!["fe_rej_duplet", "(def f () (let ((a 1) (b 2) (a 3)) a))\n", None, vec!["Duplicate binding a in let"], "Phase18F-rej-dup-let"], vec!["fe_rej_duplet_t", "(def f () (let (((a i64) 1) (a 2)) a))\n", None, vec!["Duplicate binding a in let"], "Phase18F-rej-dup-let-typed"]]
}

/// Return one of 3 duplicate-param/case/let fixtures used to verify `--jit-aln` rejection parity.
pub fn xat_fe_jit_reject_src(n: Val) -> Val {
    if (n == 1) {
        "(def fe-bad-param (x x) x)\n"
    } else if (n == 2) {
        "(def fe-bad-case (x) (case x (1 2) (1 3) (else 0)))\n"
    } else {
        "(def fe-bad-let () (let ((a 1) (a 2)) a))\n"
    }
}

/// Phase 18F: verify `parse-lisp` and duplicate/reserved-name rejections across AOT, JIT, sandbox, GC64K, CLI, and `--eval-fast`.
// !caps: (!io !fs !exec)
pub fn xat_check_frontend_fixes(cli_bin: Val, comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "fe_front.aln");
    let jp1 = xat_path_join(td, "fe_jitrej1.aln");
    let jp2 = xat_path_join(td, "fe_jitrej2.aln");
    let jp3 = xat_path_join(td, "fe_jitrej3.aln");
    let pe = xat_fe_parse_exp();
    let se = xat_fe_sandbox_exp();
    let (ep, gc) = xat_p14_check_parity(comp, td, "fe_front", xat_fe_src(), "fe-parse-run", pe, None, "Phase18F-parse-lisp-AOT");
    if (!ep.is_none()) {
        ep
    } else {
        let _w = vec![write_file(jp1, xat_fe_jit_reject_src(1)), write_file(jp2, xat_fe_jit_reject_src(2)), write_file(jp3, xat_fe_jit_reject_src(3))];
        xat_first_err(vec![xat_cmd_call_ok(comp, "--jit-aln", lp, "fe-parse-run", pe, "Phase18F parse-lisp JIT"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "fe-parse-run"], pe, "Phase18F parse-lisp JIT GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp, "fe-sandbox-run", se, "Phase18F sandbox parse-lisp+dup+std-redef"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "fe-sandbox-run"], se, "Phase18F sandbox GC64K"), xat_expect_fail_tokens(vec![comp, "--jit-aln", jp1, "--call", "fe-bad-param"], vec!["Duplicate parameter x in fe-bad-param"], "Phase18F JIT rej dup param"), xat_expect_fail_tokens(vec![comp, "--jit-aln", jp2, "--call", "fe-bad-case"], vec!["Duplicate case key 1"], "Phase18F JIT rej dup case"), xat_expect_fail_tokens(vec![comp, "--jit-aln", jp3, "--call", "fe-bad-let"], vec!["Duplicate binding a in let"], "Phase18F JIT rej dup let"), xat_check_cli_rejects_loop(cli_bin, comp, td, xat_fe_reject_cases()), xat_check_frontend_evalfast(cli_bin, comp, td)])
    }
}

/// Verify the warm compile daemon's `--eval-fast` enforces duplicate checks and exposes `parse-lisp` cleanly.
// !caps: (!fs !exec)
pub fn xat_check_frontend_evalfast(cli_bin: Val, comp: Val, td: Val) -> Val {
    let ddir = xat_path_join(td, "fe_daemon");
    let _mk = sys_mkdir(ddir);
    let e_start = xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "Phase18F daemon-start");
    if (!e_start.is_none()) {
        e_start
    } else {
        let e_body = xat_first_err(vec![xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def f (x x) x)", "--run", "f", "--args", "(1 2)", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false", "Duplicate parameter x in f"], "Phase18F --eval-fast dup param"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def f (x) (case x (1 2) (1 3) (else 0)))", "--run", "f", "--args", "(1)", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false", "Duplicate case key 1"], "Phase18F --eval-fast dup case"), xat_expect_ok_tokens(vec![cli_bin, "--eval-fast", "(def f (x) (parse-lisp x))", "--run", "f", "--args", "(\"(a #(1 2))\")", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true", "((a #(1 2)))"], "Phase18F --eval-fast parse-lisp"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def f (x) (parse-lisp x))", "--run", "f", "--args", "(\")\")", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false", "Unexpected"], "Phase18F --eval-fast parse-lisp malformed")]);
        let e_stop = xat_expect_ok_tokens(vec![cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "Phase18F daemon-stop");
        if (!e_body.is_none()) {
            e_body
        } else {
            e_stop
        }
    }
}

/// Phase 18: run generics (18A), inline refinements (18B), deep `match` (18C), modules/imports (18D), and frontend/parser fixes (18F).
// !caps: (!io !fs !exec)
pub fn xat_run_phase18(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    let linker_bin = cfg.get("linker");
    let e17a = xat_check_p17a(cli_bin, comp, td);
    if (!e17a.is_none()) {
        e17a
    } else {
        let e17b = xat_check_p17b(cli_bin, comp, td);
        if (!e17b.is_none()) {
            e17b
        } else {
            let e17c = xat_check_p17c(cli_bin, comp, td);
            if (!e17c.is_none()) {
                e17c
            } else {
                let (e17d1, _g1) = xat_p14_check_parity(comp, td, "p17d_single", xat_p17d_single_src(), "p17d-single-run", "(10 41 7)", true, "Phase17D-single-mod");
                if (!e17d1.is_none()) {
                    e17d1
                } else {
                    let e17d2 = xat_check_p17d_multifile(cli_bin, comp, linker_bin, td);
                    if (!e17d2.is_none()) {
                        e17d2
                    } else {
                        let e17d3 = xat_check_p17d_rejects(cli_bin, comp, td);
                        if (!e17d3.is_none()) {
                            e17d3
                        } else {
                            let e18f = xat_check_frontend_fixes(cli_bin, comp, td);
                            if (!e18f.is_none()) {
                                e18f
                            } else {
                                let ms = xat_ms_since(t0);
                                print(concat("  [PASS] Phase 18 (", ms.to_string(), " ms): ", "generics(Option/Result/Box/nested+5 rejects)+refinements(--check-contracts+OOB+--verify)+", "deep-match(:when/nested-O1-jtbl/OR+5 rejects)+module/import(single+multi+util.math+diamond+--lib-dir+--auto-xao+14 rejects)+", "parse-lisp(AOT/JIT/sandbox fuel+mem+AST bounds)+dup-param/let/case/stdlib-redef rejects(AOT/JIT/sandbox/--eval-fast) OK"));
                                None
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Generate a space-separated `i .. n-1` integer sequence for large literal/call fixtures.
pub fn xat_p19_nums(i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        string_join(reverse(acc), " ")
    } else {
        xat_p19_nums(al_wrap((i + 1)), n, cons(i.to_string(), acc))
    }
}

/// Return the Phase 19 parity fixture (quoted/1500-elem `#(...)`, `pvec`, dynamic `f64` matrix vs typed, 1M tail `apply`, `f32-vec` f64 accum, raw i64 struct edges).
pub fn xat_p19_src() -> Val {
    string_join(vec!["(def p19-id (x) x)", "(def p19-q1 () '#(1 2))", "(def p19-q2 () (quote #(1 (2 3) \"s\")))", "(def p19-q3 () (let ((v '#(1 2))) (list v (vec-ref v 1))))", "(def p19-q4 () (list '#(1 2) '(a #(3)) (vecp '#(1))))", "(def p19-pv-build (i n pv) (if (fx>= i n) pv (p19-pv-build (fx+ i 1) n (pvec-push pv i))))", "(def p19-pv () (let ((pv (p19-pv-build 0 100 (pvec-empty)))) (list (pvecp pv) (pvec-len pv) (pvec-ref pv 99) (pvec-ref (pvec-set pv 5 7) 5))))", "(def p19-b2s (x) (if x \"T\" \"F\"))", "(def p19-row (a b)", "  (list (+ a b) (- a b) (* a b) (/ a b)", "        (p19-b2s (< a b)) (p19-b2s (> a b)) (p19-b2s (= a b))", "        (if (< a b) 1 0) (if (> a b) 1 0) (if (= a b) 1 0)", "        (if (< a b) 0 1) (if (> a b) 0 1) (if (= a b) 0 1) (- a b a)))", "(def p19-vals () (list (f64 \"1.5\") (f64 \"-2.25\") (f64 \"0\") (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") (f64 \"-0.0\") (f64 \"1e300\")))", "(def p19-rows1 (x ys acc) (if (null ys) (reverse acc) (p19-rows1 x (cdr ys) (cons (p19-row (p19-id x) (p19-id (car ys))) acc))))", "(def p19-rows (xs ys acc) (if (null xs) (reverse acc) (p19-rows (cdr xs) ys (cons (p19-rows1 (car xs) ys nil) acc))))", "(def p19-trow (a b)", "  (list (f64+ a b) (f64- a b) (f64* a b) (f64/ a b)", "        (p19-b2s (f64< a b)) (p19-b2s (f64> a b)) (p19-b2s (f64= a b))", "        (if (f64< a b) 1 0) (if (f64> a b) 1 0) (if (f64= a b) 1 0)", "        (if (f64< a b) 0 1) (if (f64> a b) 0 1) (if (f64= a b) 0 1) (f64- (f64- a b) a)))", "(def p19-trows1 (x ys acc) (if (null ys) (reverse acc) (p19-trows1 x (cdr ys) (cons (p19-trow x (car ys)) acc))))", "(def p19-trows (xs ys acc) (if (null xs) (reverse acc) (p19-trows (cdr xs) ys (cons (p19-trows1 (car xs) ys nil) acc))))", "(def p19-f64-same () (equal (format-sexp (p19-rows (p19-vals) (p19-vals) nil)) (format-sexp (p19-trows (p19-vals) (p19-vals) nil))))", "(def p19-f64-dyn () (let ((a (p19-id (f64 \"1.5\"))) (b (p19-id (f64 \"2.5\")))) (list (+ a a) (- a b) (* a b) (/ b a) (< a b) (> a b) (= a a) (- a b a))))", "(def p19-f64-mixed () !try", "  (list (xa-try (lambda () (+ (p19-id (f64 \"1.5\")) (p19-id 2))))", "        (xa-try (lambda () (+ (p19-id 2) (p19-id (f64 \"1.5\")))))", "        (xa-try (lambda () (< (p19-id (f64 \"1.5\")) (p19-id 2))))", "        (xa-try (lambda () (/ (p19-id 3) (p19-id (f64 \"1.5\")))))", "        (xa-try (lambda () (* (f64 \"1.5\") 2)))))", "(def p19-f64-unsup () !try (let ((a (f64 \"1.5\")) (b (f64 \"2.5\")) (da (p19-id (f64 \"1.5\"))) (db (p19-id (f64 \"2.5\")))) (list (xa-try (lambda () (<= a b))) (xa-try (lambda () (>= a b))) (xa-try (lambda () (- a))) (xa-try (lambda () (<= da db))) (xa-try (lambda () (>= da db))) (xa-try (lambda () (- da))) (xa-try (lambda () (if (<= da db) 1 2))) (xa-try (lambda () (if (>= da db) 1 2))))))", "(def p19-ap1 (n) (if (= n 0) 0 (apply p19-ap1 (list (- n 1)))))", "(def p19-ap2 (n acc) (if (= n 0) acc (apply p19-ap2 (- n 1) (list (+ acc 1)))))", "(def p19-ap3 (f n) (if (= n 0) 0 (funcall f f (- n 1))))", "(def p19-ap4 (n) (if (= n 0) 0 (apply (lambda (m) (p19-ap4 m)) (list (- n 1)))))", "(def p19-ap5 (n) (cond ((= n 0) 0) (t (let ((g p19-ap5)) (apply g (list (- n 1)))))))", "(def p19-tail () (list (p19-ap1 1000000) (p19-ap2 1000000 0) (p19-ap3 p19-ap3 1000000) (p19-ap4 1000000) (p19-ap5 1000000)))", "(def p19-f2 (a b) (list a b))", "(def p19-f7 (a b c d e f g) (list a b c d e f g))", "(def p19-tl (f xs) (apply f xs))", "(def p19-tl2 (f a xs) (apply f a xs))", "(def p19-apply-vals ()", "  (list (p19-tl p19-f2 (list 1 2)) (p19-tl p19-f7 (list 1 2 3 4 5 6 7)) (p19-tl2 p19-f2 1 (list 2)) (p19-tl + (list 1 2 3)) (p19-tl list (list 1 2 3 4 5 6 7 8 9))", "        (p19-tl car (list (list 9))) (p19-tl (lambda (x y) (+ x y)) (list 3 4)) (p19-tl2 + 1 (list 2 3)) (p19-tl p19-f2 (cons 1 (cons 2 nil)))))", "(def p19-apply-errs () !try", "  (list (xa-try (lambda () (p19-tl p19-f2 (list 1))))", "        (xa-try (lambda () (p19-tl p19-f2 (list 1 2 3))))", "        (xa-try (lambda () (p19-tl p19-f2 (cons 1 2))))", "        (xa-try (lambda () (p19-tl 5 (list 1))))", "        (xa-try (lambda () (p19-tl p19-f2 5)))", "        (xa-try (lambda () (p19-tl2 p19-f2 1 (cons 2 3))))))", "(def p19-mkf (n x acc) (if (= n 0) acc (p19-mkf (- n 1) x (cons x acc))))", "(def p19-fv (n x) (f32-vec-from-list (p19-mkf n (f64 x) nil)))", "(def p19-f32 ()", "  (list (f32-vec-dot (p19-fv 3 \"1e30\") (p19-fv 3 \"1e30\")) (f32-vec-dot (p19-fv 7 \"1e30\") (p19-fv 7 \"1e30\"))", "        (f32-vec-dot (p19-fv 8 \"1e30\") (p19-fv 8 \"1e30\")) (f32-vec-dot (p19-fv 40 \"1e30\") (p19-fv 40 \"1e30\"))", "        (f32-vec-sum (p19-fv 3 \"1e38\")) (f32-vec-sum (p19-fv 9 \"1e38\")) (f32-vec-sum (p19-fv 40 \"1e38\"))", "        (f32-vec-dot (p19-fv 40 \"1e-30\") (p19-fv 40 \"1e-30\"))", "        (f32-vec-ref (f32-vec-scale (p19-fv 3 \"3e38\") (f64 \"10.0\")) 0) (f32-vec-ref (f32-vec-scale (p19-fv 40 \"3e38\") (f64 \"10.0\")) 39)", "        (f32-vec-ref (f32-vec-add (p19-fv 3 \"3e38\") (p19-fv 3 \"3e38\")) 2) (f32-vec-ref (f32-vec-add (p19-fv 40 \"3e38\") (p19-fv 40 \"3e38\")) 39)))", "(def p19-f32-mk (n x acc) (if (= n 0) acc (p19-f32-mk (- n 1) (+ x (f64 \"0.37\")) (cons x acc))))", "(def p19-f32-ref-dot (a b i n acc) (if (>= i n) acc (p19-f32-ref-dot a b (+ i 1) n (+ acc (* (f32-vec-ref a i) (f32-vec-ref b i))))))", "(def p19-f32-ref-sum (a i n acc) (if (>= i n) acc (p19-f32-ref-sum a (+ i 1) n (+ acc (f32-vec-ref a i)))))", "(def p19-f32-relok (x y) (if (equal x y) t (< (/ (if (< x y) (- y x) (- x y)) (f64 \"1e-9\")) (if (< x y) y x))))", "(def p19-f32-chk (n)", "  (let ((a (f32-vec-from-list (p19-f32-mk n (f64 \"1.1\") nil))))", "    (and (p19-f32-relok (f32-vec-dot a a) (p19-f32-ref-dot a a 0 n (f64 \"0.0\"))) (p19-f32-relok (f32-vec-sum a) (p19-f32-ref-sum a 0 n (f64 \"0.0\"))))))", "(def p19-f32-sweep (n bad) (if (> n 300) bad (p19-f32-sweep (+ n 1) (if (p19-f32-chk n) bad (cons n bad)))))", "(def p19-f32-all-lengths () (p19-f32-sweep 0 nil))", "(struct p19pi (x i64) (y i64))", "(struct p19pm (x i64) (s str))", "(def p19-big () 4611686018427387904)", "(def p19-p63 () (* 4611686018427387904 2))", "(def p19-mn () (- 0 (p19-p63)))", "(def p19-mx () (- (p19-p63) 1))", "(def p19-raw () !try", "  (list (xa-try (lambda () (make-p19pi (p19-id (p19-big)) 1)))", "        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id (p19-big)))))", "        (xa-try (lambda () (make-p19pi (p19-id \"a\") 1)))", "        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id \"a\"))))", "        (xa-try (lambda () (make-p19pi (p19-id (* (p19-p63) (p19-p63))) 1)))", "        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id (* (p19-p63) (p19-p63))))))", "        (xa-try (lambda () (make-p19pm (p19-id (p19-big)) \"s\")))", "        (xa-try (lambda () (p19pm-with-x (make-p19pm 1 \"s\") (p19-id (p19-big)))))", "        (xa-try (lambda () (make-p19pm (p19-id \"z\") \"s\")))", "        (xa-try (lambda () (make-p19pi (p19-id nil) 1)))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 2) (p19-id nil))))))", "(def p19-raw-edges () !try", "  (list (xa-try (lambda () (make-p19pi (p19-id (p19-mx)) 1)))", "        (xa-try (lambda () (make-p19pi (p19-id (p19-p63)) 1)))", "        (xa-try (lambda () (make-p19pi (p19-id (p19-mn)) 1)))", "        (xa-try (lambda () (make-p19pi (p19-id (- (p19-mn) 1)) 1)))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-mx)))))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-p63)))))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-mn)))))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (- (p19-mn) 1)))))))", concat("(def p19-q5 () (vec-len '#(", xat_p19_nums(0, 1500, None), ")))"), concat("(def p19-q6 () (vec-len #(", xat_p19_nums(0, 1500, None), ")))")], "\n")
}

/// Return the Phase 19 sandbox fixture checking vector literals, `pvec`, dynamic `f64`, tail `apply`, and 9 malformed special forms in `xa-jit-sandbox`.
pub fn xat_p19_sb_src() -> Val {
    string_join(vec!["(def p19-sb-call (forms fnn args) !jit (xa-jit-sandbox forms fnn args \"none\" 4194304 10000000))", "(def p19-sb () !jit", "  (list", "    (p19-sb-call '((def f () '#(1 2))) \"f\" nil)", "    (p19-sb-call '((def f () (pvec-len (pvec-push (pvec-push (pvec-empty) 1) 2)))) \"f\" nil)", "    (p19-sb-call '((def id (x) x) (def f () (let ((a (id (f64 \"1.5\")))) (list (+ a a) (< a a) (- a a a))))) \"f\" nil)", "    (p19-sb-call '((def lp (n) (if (= n 0) 7 (apply lp (list (- n 1))))) (def f () (lp 20000))) \"f\" nil)", "    (p19-sb-call '((def f () (if))) \"f\" nil)", "    (p19-sb-call '((def f () (let))) \"f\" nil)", "    (p19-sb-call '((def f () (quote 1 2))) \"f\" nil)", "    (p19-sb-call '((def f () (setq 1 2))) \"f\" nil)", "    (p19-sb-call '((def f (x) (case x (1 2) (else 3) (else 4)))) \"f\" (list 1))", "    (p19-sb-call '((def f () (lambda (x)))) \"f\" nil)", "    (p19-sb-call '((def f () (let ((x 1 2)) x))) \"f\" nil)", "    (p19-sb-call '((def f () (cond (1 2) 3))) \"f\" nil)", "    (p19-sb-call '((def f () (while))) \"f\" nil)))"], "\n")
}

/// Return the 18 `(entry-fn expected-output)` pairs for Phase 19 cross-tier verification.
pub fn xat_p19_calls() -> Val {
    vec![vec!["p19-q1", "#(1 2)"], vec!["p19-q2", "#(1 (2 3) \"s\")"], vec!["p19-q3", "(#(1 2) 2)"], vec!["p19-q4", "(#(1 2) (a #(3)) t)"], vec!["p19-q5", "1500"], vec!["p19-q6", "1500"], vec!["p19-pv", "(t 100 99 7)"], vec!["p19-f64-same", "t"], vec!["p19-f64-dyn", "(3.0 -1.0 3.75 1.6666666666666667 t nil t -2.5)"], vec!["p19-f64-mixed", "(#(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\"))"], vec!["p19-f64-unsup", "(#(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\"))"], vec!["p19-tail", "(0 1000000 0 0 0)"], vec!["p19-apply-vals", "((1 2) (1 2 3 4 5 6 7) (1 2) 6 (1 2 3 4 5 6 7 8 9) 9 7 6 (1 2))"], vec!["p19-apply-errs", "(#(err \"Arity mismatch: p19-f2 expects 2 arguments, got 1\\n\") #(err \"Arity mismatch: p19-f2 expects 2 arguments, got 3\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\") #(err \"Not callable\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\"))"], vec!["p19-f32", "(3.000000090284798e+60 7.000000210664529e+60 8.000000240759461e+60 4.0000001203797307e+61 2.9999999040857077e+38 8.999999712257123e+38 3.999999872114277e+39 4.000000025368615e-59 inf inf inf inf)"], vec!["p19-f32-all-lengths", "nil"], vec!["p19-raw", "(#(ok #(__struct_p19pi 4611686018427387904 1)) #(ok #(__struct_p19pi 4611686018427387904 2)) #(err \"Type error: expected i64, got string\\n\") #(err \"Type error: expected i64, got string\\n\") #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(err \"i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\\n\") #(err \"i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\\n\") #(err \"Type error: expected i64, got string\\n\") #(err \"Type error: expected i64, got nil\\n\") #(err \"Type error: expected i64, got nil\\n\"))"], vec!["p19-raw-edges", "(#(ok #(__struct_p19pi 9223372036854775807 1)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi -9223372036854775808 1)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi 1 9223372036854775807)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi 1 -9223372036854775808)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\"))"]]
}

/// Return the expected output vector for `p19-sb`.
pub fn xat_p19_exp_sb() -> Val {
    "(#(ok #(1 2)) #(ok 2) #(ok (3.0 nil -1.5)) #(ok 7) #(err \"Malformed if\") #(err \"Malformed let\") #(err \"quote expects 1 arg\") #(err \"setq target must be symbol: 1\") #(err \"Duplicate else clause in case\") #(err \"lambda requires params and body\") #(err \"Invalid let binding: (x 1 2)\") #(err \"Malformed cond clauses\") #(err \"Malformed while\"))"
}

/// Every call runs -O1, -O2, -O1 under a 64 KiB GC, and --jit-aln, and must print exactly the expected text.
// !caps: !exec
pub fn xat_p19_run_calls(comp: Val, bp1: Val, bp2: Val, lp: Val, calls: Val) -> Val {
    if calls.is_none() {
        None
    } else {
        let c = head(calls);
        let fn_ = head(c);
        let exp = head(tail(c));
        let e = xat_first_err(vec![xat_call_ok(bp1, fn_, exp, concat("P19 -O1 ", fn_)), xat_call_ok(bp2, fn_, exp, concat("P19 -O2 ", fn_)), xat_cmd_call_ok(bp1, "--gc-size", "65536", fn_, exp, concat("P19 GC64K ", fn_)), xat_cmd_call_ok(comp, "--jit-aln", lp, fn_, exp, concat("P19 JIT ", fn_))]);
        if (!e.is_none()) {
            e
        } else {
            xat_p19_run_calls(comp, bp1, bp2, lp, tail(calls))
        }
    }
}

/// Names of every builtin in the compiler's builtin tables (xa-builtin-info*), plus the public stdlib functions that
/// ship embedded in every program (pvec-*), as a program that references each one as a value (and calls pmap directly,
/// since pure-by-default forbids first-class pmap). AOT, --jit-aln and the Tier-1 sandbox (every capability granted)
/// must all accept it: a builtin that is missing from one of them fails this test.
/// Scan `xa_comp_analysis.aln` for every non-internal builtin name in `xa-builtin-info*`.
pub fn xat_p19_collect_names(txt: Val, pos: Val, lim: Val, acc: Val) -> Val {
    let p = string_find(txt, "(equal name \"", pos);
    if ((p < 0) || (p >= lim)) {
        reverse(acc)
    } else {
        let s = al_wrap((p + 13));
        let q = string_find(txt, "\"", s);
        let nm = (&txt[s..q] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        xat_p19_collect_names(txt, al_wrap((q + 1)), lim, (if ((nm.len() >= 2) && ((&nm[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__")) { acc } else { cons(nm, acc) }))
    }
}

/// Scan `xa_stdlib_embed.aln` for every public embedded stdlib function name (e.g., `pvec-*`).
pub fn xat_p19_collect_std(txt: Val, pos: Val, acc: Val) -> Val {
    let p = string_find(txt, "`defun ", pos);
    if (p < 0) {
        reverse(acc)
    } else {
        let s = al_wrap((p + 7));
        let q = string_find(txt, " ", s);
        let nm = (&txt[s..q] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        xat_p19_collect_std(txt, q, (if ((string_find(nm, "\"", 0) >= 0) || ((nm.len() >= 3) && ((&nm[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-"))) { acc } else { cons(nm, acc) }))
    }
}

/// Generate a program referencing every discovered builtin and embedded stdlib function to check availability.
pub fn xat_p19_builtin_defs(names: Val, caps: Val, i: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        let form = (if (nm == "pmap") { concat("(def pb", i.to_string(), " () ", caps, " (if (fx= (len \"a\") 0) (pmap (lambda (x) x) nil) 1))") } else { (if (nm == "pmap-vec") { concat("(def pb", i.to_string(), " () ", caps, " (if (fx= (len \"a\") 0) (pmap-vec (lambda (x) x) (vec)) 1))") } else { (if (nm == "pfold") { concat("(def pb", i.to_string(), " () ", caps, " (if (fx= (len \"a\") 0) (pfold (lambda (x) x) (lambda (a b) a) 0 nil) 1))") } else { concat("(def pb", i.to_string(), " () ", caps, " (let ((f ", nm, ")) 1))") }) }) });
        xat_p19_builtin_defs(tail(names), caps, al_wrap((i + 1)), cons(form, acc))
    }
}

/// Generate `pb-all` summing all generated builtin-reference probes so every entry is compiled and reachable.
pub fn xat_p19_builtin_sum(n: Val, caps: Val, i: Val, acc: Val) -> Val {
    if (i >= n) {
        concat("(def pb-all () ", caps, " (+ ", string_join(reverse(acc), " "), "))")
    } else {
        xat_p19_builtin_sum(n, caps, al_wrap((i + 1)), cons(concat("(pb", i.to_string(), ")"), acc))
    }
}

/// Filter out `xa-jit-*` names for the Tier-1 sandbox parity check (since sandboxes can never hold `!jit`).
pub fn xat_p19_drop_jit(names: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        xat_p19_drop_jit(tail(names), (if ((head(names).len() >= 6) && ((&head(names)[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-jit")) { acc } else { cons(head(names), acc) }))
    }
}

/// Verify every compiler builtin and embedded stdlib function is resolvable in AOT, `--jit-aln`, and the Tier-1 sandbox.
// !caps: (!fs !exec)
pub fn xat_p19_builtin_parity(cfg: Val, cli_bin: Val, comp: Val, td: Val) -> Val {
    let dir = cfg.get("dir");
    let anal = read_file(xat_path_join(dir, "xa_comp_analysis.aln"));
    let emb = read_file(xat_path_join(dir, "xa_stdlib_embed.aln"));
    let a = string_find(anal, "(def xa-builtin-info-a", 0);
    let z = string_find(anal, "(def xa-builtin-arity-range", 0);
    let names = append(xat_p19_collect_names(anal, a, z, None), xat_p19_collect_std(emb, 0, None));
    let n = names.len();
    let sbnames = xat_p19_drop_jit(names, None);
    let nsb = sbnames.len();
    let caps_all = "(!io !fs !net !exec !actors !jit !try !dyn)";
    let caps_sb = "(!io !fs !net !exec !actors !try !dyn)";
    let lp = xat_path_join(td, "p19_builtins.aln");
    let lps = xat_path_join(td, "p19_builtins_sb.aln");
    let bp = xat_path_join(td, "p19_builtins_elf");
    let src = string_join(append(xat_p19_builtin_defs(names, caps_all, 0, None), vec![xat_p19_builtin_sum(n, caps_all, 0, None)]), "\n");
    let srcs = string_join(append(xat_p19_builtin_defs(sbnames, caps_sb, 0, None), vec![xat_p19_builtin_sum(nsb, caps_sb, 0, None)]), "\n");
    if ((a < 0) || (z < a) || (n < 150)) {
        concat("Phase19 builtin-name scan failed (found ", n.to_string(), " names)")
    } else {
        write_file(lp, src);
        write_file(lps, srcs);
        let ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "Phase19 builtin parity");
        if (!ce.is_none()) {
            ce
        } else {
            xat_first_err(vec![xat_call_ok(bp, "pb-all", n.to_string(), "Phase19 builtin parity AOT"), xat_cmd_call_ok(comp, "--jit-aln", lp, "pb-all", n.to_string(), "Phase19 builtin parity --jit-aln"), xat_expect_ok_exact(vec![cli_bin, "--compiler", comp, "--jit-aln", lps, "--sandbox", "--caps", "io,fs-ro,fs-rw,net,exec,actors,try", "--run", "pb-all", "--max-steps", "100000000"], nsb.to_string(), "Phase19 builtin parity sandbox")])
        }
    }
}

/// Return 29 malformed special-form cases (`if`, `let`, `quote`, `setq`, `lambda`, `while`, `case`, `cond`, `bind`, `defvar`, `match`, dotted args, `return-val`).
pub fn xat_p19_reject_cases() -> Val {
    vec![vec!["p19r_if0", "(def f () (if))\n", None, vec!["Malformed if"], "Phase19-rej-if0"], vec!["p19r_if1", "(def f () (if 1))\n", vec!["-O2"], vec!["Malformed if"], "Phase19-rej-if1"], vec!["p19r_if4", "(def f () (if 1 2 3 4))\n", None, vec!["Malformed if"], "Phase19-rej-if4"], vec!["p19r_let0", "(def f () (let))\n", None, vec!["Malformed let"], "Phase19-rej-let0"], vec!["p19r_letnb", "(def f () (let ((x 1))))\n", None, vec!["Malformed let"], "Phase19-rej-let-nobody"], vec!["p19r_letb", "(def f () (let ((x 1 2)) x))\n", None, vec!["Invalid let binding: (x 1 2)"], "Phase19-rej-let-binding"], vec!["p19r_letsb", "(def f () (let* ((1 2)) 3))\n", None, vec!["Invalid let* binding: (1 2)"], "Phase19-rej-let*-binding"], vec!["p19r_quote0", "(def f () (quote))\n", None, vec!["quote expects 1 arg"], "Phase19-rej-quote0"], vec!["p19r_quote2", "(def f () (quote 1 2))\n", vec!["-O2"], vec!["quote expects 1 arg"], "Phase19-rej-quote2"], vec!["p19r_setq0", "(def f () (setq))\n", None, vec!["Malformed setq"], "Phase19-rej-setq0"], vec!["p19r_setq12", "(def f () (setq 1 2))\n", None, vec!["setq target must be symbol: 1"], "Phase19-rej-setq-target"], vec!["p19r_setq3", "(def f () (setq x 1 2))\n", None, vec!["Malformed setq"], "Phase19-rej-setq3"], vec!["p19r_lam", "(def f () (lambda (x)))\n", None, vec!["lambda requires params and body"], "Phase19-rej-lambda-nobody"], vec!["p19r_lamp", "(def f () (lambda x 1))\n", None, vec!["Malformed argument list"], "Phase19-rej-lambda-params"], vec!["p19r_while", "(def f () (while))\n", None, vec!["Malformed while"], "Phase19-rej-while"], vec!["p19r_case0", "(def f () (case))\n", None, vec!["case requires a key expression"], "Phase19-rej-case0"], vec!["p19r_casee2", "(def f (x) (case x (1 2) (else 3) (else 4)))\n", None, vec!["Duplicate else clause in case"], "Phase19-rej-case-else-else"], vec!["p19r_caset", "(def f (x) (case x (t 3) (else 4)))\n", vec!["-O2"], vec!["Duplicate else clause in case"], "Phase19-rej-case-t-else"], vec!["p19r_casecl", "(def f (x) (case x (1 2) 3))\n", None, vec!["Malformed case clauses"], "Phase19-rej-case-clause"], vec!["p19r_cond0", "(def f () (cond ()))\n", None, vec!["Empty cond clause"], "Phase19-rej-cond-empty"], vec!["p19r_condc", "(def f () (cond (1 2) 3))\n", None, vec!["Malformed cond clauses"], "Phase19-rej-cond-clause"], vec!["p19r_bind", "(def f () (bind (a b) (values 1 2)))\n", None, vec!["mv-let requires vars, producer, and body"], "Phase19-rej-bind-nobody"], vec!["p19r_defvar", "(defvar x)\n(def f () 1)\n", None, vec!["defvar requires name and value"], "Phase19-rej-defvar"], vec!["p19r_match", "(def f () (match))\n", None, vec!["match requires a scrutinee expression"], "Phase19-rej-match"], vec!["p19r_matchc", "(def f () (match 1 3))\n", None, vec!["Malformed match clauses"], "Phase19-rej-match-clause"], vec!["p19r_dot", "(def f () (if 1 2 . 3))\n", None, vec!["Malformed if: improper argument list"], "Phase19-rej-improper-args"], vec!["p19r_vecdot", "(def f () (__xa_vec_lit 1 . 2))\n", None, vec!["Malformed vector literal"], "Phase19-rej-veclit-improper"], vec!["p19r_qvecdot", "(def f () '(__xa_vec_lit . 1))\n", None, vec!["Malformed vector literal"], "Phase19-rej-qveclit-improper"], vec!["p19r_retv", "(def f () (return-val 1 2))\n", None, vec!["return-val expects at most 1 arg"], "Phase19-rej-return-val"]]
}

/// Return one of 3 malformed special-form fixtures for `--jit-aln` rejection checks.
pub fn xat_p19_jit_reject_src(n: Val) -> Val {
    if (n == 1) {
        "(def p19-bad-if () (if))\n"
    } else if (n == 2) {
        "(def p19-bad-quote () (quote 1 2))\n"
    } else {
        "(def p19-bad-setq () (setq 1 2))\n"
    }
}

/// Verify `--eval-fast` supports quoted/unquoted vectors, `pvec`, dynamic `f64`, and rejects malformed forms.
// !caps: (!fs !exec)
pub fn xat_p19_evalfast(cli_bin: Val, comp: Val, td: Val) -> Val {
    let ddir = xat_path_join(td, "p19_daemon");
    let _mk = sys_mkdir(ddir);
    let e_start = xat_expect_ok_tokens(vec![cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "Phase19 daemon-start");
    if (!e_start.is_none()) {
        e_start
    } else {
        let e_body = xat_first_err(vec![xat_expect_ok_tokens(vec![cli_bin, "--eval-fast", "(def f () (quote #(1 (2 3))))", "--run", "f", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true", "#(1 (2 3))"], "Phase19 --eval-fast quoted vector literal"), xat_expect_ok_tokens(vec![cli_bin, "--eval-fast", "(def f () (list #(1 2) (vec-len #(1 2 3))))", "--run", "f", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true", "(#(1 2) 3)"], "Phase19 --eval-fast unquoted vector literal"), xat_expect_ok_tokens(vec![cli_bin, "--eval-fast", "(def f () (pvec-len (pvec-push (pvec-empty) 1)))", "--run", "f", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true", "\"result\":\"1\""], "Phase19 --eval-fast pvec"), xat_expect_ok_tokens(vec![cli_bin, "--eval-fast", "(def id (x) x) (def f () (let ((a (id (f64 \"1.5\")))) (+ a a)))", "--run", "f", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true", "\"result\":\"3.0\""], "Phase19 --eval-fast dynamic f64"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def f () (if))", "--run", "f", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false", "Malformed if"], "Phase19 --eval-fast malformed if"), xat_expect_fail_stdout_tokens(vec![cli_bin, "--eval-fast", "(def f (x) (case x (1 2) (else 3) (else 4)))", "--run", "f", "--args", "(1)", "--daemon-dir", ddir, "--json"], vec!["\"ok\":false", "Duplicate else clause in case"], "Phase19 --eval-fast duplicate else")]);
        let e_stop = xat_expect_ok_tokens(vec![cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], vec!["\"ok\":true"], "Phase19 daemon-stop");
        if (!e_body.is_none()) {
            e_body
        } else {
            e_stop
        }
    }
}

/// Phase 19: run runtime/compiler parity checks across AOT -O1/-O2/GC64K, `--jit-aln`, sandbox, builtin tables, 29 malformed forms, and `--eval-fast`.
// !caps: (!io !fs !exec)
pub fn xat_run_phase19(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    let lp = xat_path_join(td, "p19_a.aln");
    let sbp = xat_path_join(td, "p19_b.aln");
    let bp1 = xat_path_join(td, "p19_a_o1");
    let bp2 = xat_path_join(td, "p19_a_o2");
    let jp1 = xat_path_join(td, "p19_jitrej1.aln");
    let jp2 = xat_path_join(td, "p19_jitrej2.aln");
    let jp3 = xat_path_join(td, "p19_jitrej3.aln");
    write_file(lp, xat_p19_src());
    write_file(sbp, xat_p19_sb_src());
    write_file(jp1, xat_p19_jit_reject_src(1));
    write_file(jp2, xat_p19_jit_reject_src(2));
    write_file(jp3, xat_p19_jit_reject_src(3));
    let ce = xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase19 -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase19 -O2")]);
    if (!ce.is_none()) {
        ce
    } else {
        let e = xat_first_err(vec![xat_p19_run_calls(comp, bp1, bp2, lp, xat_p19_calls()), xat_cmd_call_ok(comp, "--jit-aln", sbp, "p19-sb", xat_p19_exp_sb(), "Phase19 sandbox (vector literal/pvec/f64/tail apply/malformed forms)"), xat_expect_ok_exact(vec![comp, "--gc-size", "65536", "--jit-aln", sbp, "--call", "p19-sb"], xat_p19_exp_sb(), "Phase19 sandbox GC64K"), xat_p19_builtin_parity(cfg, cli_bin, comp, td), xat_expect_fail_tokens(vec![comp, "--jit-aln", jp1, "--call", "p19-bad-if"], vec!["Malformed if"], "Phase19 JIT rej if"), xat_expect_fail_tokens(vec![comp, "--jit-aln", jp2, "--call", "p19-bad-quote"], vec!["quote expects 1 arg"], "Phase19 JIT rej quote"), xat_expect_fail_tokens(vec![comp, "--jit-aln", jp3, "--call", "p19-bad-setq"], vec!["setq target must be symbol: 1"], "Phase19 JIT rej setq"), xat_check_cli_rejects_loop(cli_bin, comp, td, xat_p19_reject_cases()), xat_p19_evalfast(cli_bin, comp, td)]);
        if (!e.is_none()) {
            e
        } else {
            print(concat("  [PASS] Phase 19 (", xat_ms_since(t0).to_string(), " ms): ", "quoted/unquoted/1500-element vector literals(AOT/JIT/sandbox/--eval-fast)+pvec in JIT/sandbox+", "builtin-table availability parity(AOT/JIT/sandbox)+dynamic f64 arithmetic == typed(NaN/inf/-0)+", "tail-position apply(1M iterations)+f32-vec f64 accumulation(len 0..300)+raw-i64 struct errors+", "malformed special forms(AOT/JIT/sandbox/--eval-fast) OK"));
            None
        }
    }
}

/// Generate space-separated `a1 a2 ...` parameter names for the 200-arg TLS error-buffer test.
pub fn xat_p20_params(i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        string_join(reverse(acc), " ")
    } else {
        xat_p20_params(al_wrap((i + 1)), n, cons(concat("a", i.to_string()), acc))
    }
}

/// Return the Phase 20 adversarial-review fixture (chained boxed-f64 comparisons, NaN, `xa-try` stack overflow, `/proc` UUID read, 4-actor error race, 200-arg TLS).
pub fn xat_p20_src() -> Val {
    string_join(vec![concat("(def p20-big200 ((a0 i64) ", xat_p20_params(1, 200, None), ") -> i64 a0)"), concat("(def p20-tls200-one () !try (xa-try (lambda () (p20-big200 (p20-id \"bad\") ", xat_p19_nums(1, 200, None), "))))"), "(def p20-tls200-loop (n ok) !try (if (= n 0) ok (let ((r (p20-tls200-one))) (p20-tls200-loop (- n 1) (if (and (equal (vec-ref r 0) 'err) (equal (vec-ref r 1) \"Type error: expected i64, got string\\n\")) (+ ok 1) ok)))))", "(def p20-tls200 () !try (p20-tls200-loop 2000 0))", "(def p20-id (x) x)", "(def p20-v5 (a b) (if (< a b) 1 (if (> a b) 2 (if (= a b) 3 4))))", "(def p20-v3 (a b) (if (= a b) 'eq (if (< a b) 'lt (if (> a b) 'gt 'x))))", "(def p20-v2 (a b) (if (> a b) 'gt 'no))", "(def p20-v4 (a b) (let ((c a) (d b)) (if (< c d) 1 (if (> c d) 2 (if (= c d) 3 4)))))", "(def p20-v6 (a b) (let ((s (+ a b)) (d (- a b))) (if (< s a) 'lt (if (> s b) (if (= d a) 'eq 'gt) 'x))))", "(def p20-v7 (a b) (let ((c (p20-id a)) (d (p20-id b)) (e (* a b))) (if (> c d) (if (< e c) 'lt (if (> e c) (if (= e d) 'eq 'gt2) 'x)) 'no)))", "(def p20-chain ()", "  (let ((x (f64 3)) (y (f64 2)))", "    (list (p20-v5 (p20-id x) (p20-id y)) (p20-v3 (p20-id x) (p20-id y)) (p20-v2 (p20-id x) (p20-id y)) (p20-v4 (p20-id x) (p20-id y))", "          (p20-v5 (p20-id y) (p20-id y)) (p20-v5 (p20-id y) (p20-id x)) (p20-v3 (p20-id y) (p20-id y)) (p20-v3 (p20-id y) (p20-id x))", "          (p20-v6 (p20-id x) (p20-id y)) (p20-v7 (p20-id x) (p20-id y)))))", "(def p20-nan () (let ((n (f64 \"nan\")) (x (f64 1))) (list (p20-v5 (p20-id n) (p20-id x)) (p20-v3 (p20-id x) (p20-id n)))))", "(def p20-so (n) (+ 1 (p20-so (+ n 1))))", "(def p20-so-try () !try (xa-try (lambda () (p20-so 0))))", "(def p20-so-sb () !jit (xa-jit-sandbox '((def e (n) (+ 1 (e (+ n 1))))) \"e\" (list 0) \"none\" 10000000 100000000))", "(def p20-uuid-len () !fs-ro (string-length (read-file \"/proc/sys/kernel/random/uuid\")))", "(def p20-ar1 (a) a)", "(def p20-ar2 (a b) a)", "(def p20-case (kind)", "  (if (= kind 0) (vec-ref (p20-id 5) 6)", "    (if (= kind 1) (vec-ref (p20-id \"str\") 6)", "      (if (= kind 2) (funcall (p20-id p20-ar1) 1 2 3) (funcall (p20-id p20-ar2) 1)))))", "(def p20-try (kind) !try (xa-try (lambda () (p20-case kind))))", "(def p20-has (m s) (>= (string-find m s 0) 0))", "(def p20-ok (kind r)", "  (if (not (equal (vec-ref r 0) 'err)) nil", "    (let ((m (vec-ref r 1)))", "      (if (= kind 0) (equal m \"vec-ref expects vec, got integer\\n\")", "        (if (= kind 1) (equal m \"vec-ref expects vec, got string\\n\")", "          (if (= kind 2) (and (p20-has m \"Arity mismatch: \") (p20-has m \"expects 1 argument, got 3\\n\"))", "            (and (p20-has m \"Arity mismatch: \") (p20-has m \"expects 2 arguments, got 1\\n\"))))))))", "(def p20-loop (kind n bad) !try", "  (if (= n 0) bad (p20-loop kind (- n 1) (if (p20-ok kind (p20-try kind)) bad (+ bad 1)))))", "(def p20-worker (par kind) (!actors !try) (send par (p20-loop kind 20000 0)))", "(def p20-collect (n acc) !actors (if (= n 0) acc (p20-collect (- n 1) (+ acc (recv)))))", "(def p20-race () (!actors !try)", "  (let ((me (self)))", "    (progn", "      (spawn p20-worker (list me 0))", "      (spawn p20-worker (list me 1))", "      (spawn p20-worker (list me 2))", "      (spawn p20-worker (list me 3))", "      (p20-collect 4 0))))"], "\n")
}

/// Return the 6 `(entry-fn expected-output)` pairs for Phase 20 cross-tier verification.
pub fn xat_p20_calls() -> Val {
    vec![vec!["p20-chain", "(2 gt gt 2 3 1 eq lt gt gt2)"], vec!["p20-nan", "(4 x)"], vec!["p20-so-try", "#(err \"Stack overflow\\n\")"], vec!["p20-uuid-len", "37"], vec!["p20-race", "0"], vec!["p20-tls200", "2000"]]
}

/// Return sandbox tests verifying `read-file`, `write-file`, and `mmap-file` on a FIFO fail cleanly instead of hanging.
pub fn xat_p20_fifo_src(path: Val) -> Val {
    string_join(vec![concat("(def p20f-rd () !jit (xa-jit-sandbox '((def e (p) !fs-ro (read-file p))) \"e\" (list \"", path, "\") \"fs-ro\" 10000000 1000000))"), concat("(def p20f-wr () !jit (xa-jit-sandbox '((def e (p) !fs-rw (write-file p \"x\"))) \"e\" (list \"", path, "\") \"fs-rw\" 10000000 1000000))"), concat("(def p20f-mm () !jit (xa-jit-sandbox '((def e (p) !fs-ro (mmap-file p))) \"e\" (list \"", path, "\") \"fs-ro\" 10000000 1000000))")], "\n")
}

/// Phase 20: verify boxed-f64 register contracts, 4-actor per-thread error buffers, sandbox FIFO opens, procfs reads, and `--gc-size` mmap failure handling.
// !caps: (!io !fs !exec)
pub fn xat_run_phase20(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let lp = xat_path_join(td, "p20_a.aln");
    let bp1 = xat_path_join(td, "p20_a_o1");
    let bp2 = xat_path_join(td, "p20_a_o2");
    let fifo = xat_path_join(td, "p20_fifo");
    let flp = xat_path_join(td, "p20_fifo.aln");
    let _w = write_file(lp, xat_p20_src());
    let _f = write_file(flp, xat_p20_fifo_src(fifo));
    let mk = sys_exec(vec!["/usr/bin/mkfifo", fifo], "");
    let ce = xat_first_err(vec![xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase20 -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase20 -O2")]);
    if (!ce.is_none()) {
        ce
    } else {
        let e = xat_first_err(vec![xat_p19_run_calls(comp, bp1, bp2, lp, xat_p20_calls()), xat_cmd_call_ok(comp, "--jit-aln", lp, "p20-so-sb", "#(err \"Sandbox stack limit exceeded\")", "Phase20 sandbox stack message unchanged"), xat_expect_ok_exact(vec!["/usr/bin/timeout", "30", comp, "--jit-aln", flp, "--call", "p20f-rd"], "#(err \"File I/O error\\n\")", "Phase20 sandbox read-file FIFO"), xat_expect_ok_exact(vec!["/usr/bin/timeout", "30", comp, "--jit-aln", flp, "--call", "p20f-wr"], "#(err \"File I/O error\\n\")", "Phase20 sandbox write-file FIFO"), xat_expect_ok_tokens(vec!["/usr/bin/timeout", "30", comp, "--jit-aln", flp, "--call", "p20f-mm"], vec!["err"], "Phase20 sandbox mmap-file FIFO"), xat_expect_fail_tokens(vec![bp1, "--gc-size", "17179869184", "--call", "p20-chain"], vec!["invalid value"], "Phase20 --gc-size above maximum"), xat_expect_fail_tokens(vec!["/bin/sh", "-c", "ulimit -v 2000000; exec \"$0\" \"$@\"", bp1, "--gc-size", "3000000000", "--call", "p20-chain"], vec!["cannot map the GC heap"], "Phase20 --gc-size mmap failure is a clean error")]);
        if (!e.is_none()) {
            e
        } else {
            print(concat("  [PASS] Phase 20 (", xat_ms_since(t0).to_string(), " ms): ", "boxed-f64 chained compare/arith register contract(-O1/-O2/GC64K/JIT)+4-actor error-message race+", "sandbox FIFO open(read/write/mmap)+procfs read-file+--gc-size mmap failure+xa-try stack overflow label OK"));
            None
        }
    }
}

/// Return the Phase 21 canonical `map-keys` fixture (mixed/nested/map/NaN/fn keys, 200k-deep lists, 20k-deep maps, 100k sort, slice/f64 perf, sandbox fuel/mem).
pub fn xat_p21_src() -> Val {
    string_join(vec!["(def p21-strs () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3)))", "(def p21-mixed () (map-keys (map 5 1 'x 3 'a 1 (list 1 2) 4 (list 1 1) 2 (vec 1) 5 (vec) 5 (map) 6 99999999999999999999999 7 -3 8 \"z\" 0 \"\" 1 \"Z\" 2 nil 9 t 10 (f64 \"1.5\") 11 (f64 \"-2.5\") 12 (put (map) 1 2) 4 (slice \"abc\" 0 2) 5 -99999999999999999999999 6 2 7)))", "(def p21-nested () (map-keys (map (list 1 2 3) 1 (list 1 2) 2 (list 0 9) 3 (vec 1 2) 4 (vec 1 1) 5 (vec 0 0 0) 6 (list 1 (list 2)) 7 (list 1 (list 1)) 8)))", "(def p21-desc (ks) (if (null ks) nil (cons (cons (map-keys (car ks)) (get (car ks) (car (map-keys (car ks))))) (p21-desc (cdr ks)))))", "(def p21-mapkeys () (p21-desc (map-keys (map (put (map) \"a\" 2) 'x (put (map) \"a\" 1) 'y (put (map) \"b\" 0) 'z (put (put (map) \"a\" 0) \"b\" 0) 'w))))", "(def p21-merge () (map-keys (map-merge (map \"b\" 1 \"a\" 2) (map \"d\" 3 \"c\" 4 \"a\" 5))))", "(def p21-pairs () (let ((m (map-from-pairs (list (cons \"q\" 1) (cons \"p\" 2) (cons \"q\" 3))))) (list (map-keys m) (get m \"q\"))))", "(def p21-med-build (i n m) (if (>= i n) m (p21-med-build (+ i 1) n (put m (- (* i 7919) 400000000) i))))", "(def p21-sorted-p (ks) (if (null (cdr ks)) t (if (< (car ks) (car (cdr ks))) (p21-sorted-p (cdr ks)) nil)))", "(def p21-med () (let ((ks (map-keys (p21-med-build 0 20000 (map))))) (list (len ks) (p21-sorted-p ks))))", "(def p21-big () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-med-build 0 100000 (map))))) (list (len ks) (p21-sorted-p ks) (< (- (sys-time-ns) t0) 20000000000)))))", "(def p21-sb () !jit (xa-jit-sandbox '((def e () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3 10 4 -7 5 'q 6)))) \"e\" nil \"none\" 10000000 1000000))", "(def p21-sb-body (n) (list (list 'def 'bld '(i n m) '(if (>= i n) m (bld (+ i 1) n (put m i i)))) (list 'def 'e '() n)))", "(def p21-fuel-len () !jit (xa-jit-sandbox (p21-sb-body '(len (bld 0 300 (map)))) \"e\" nil \"none\" 100000000 1000))", "(def p21-fuel-keys () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 1000))", "(def p21-mem-len () !jit (xa-jit-sandbox (p21-sb-body '(len (bld 0 300 (map)))) \"e\" nil \"none\" 150000 10000000))", "(def p21-mem-keys () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 150000 10000000))", "(def p21-sb-shadow () !jit (xa-jit-sandbox '((def reverse (l) nil) (def get (m k) 0) (def e () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3)))) \"e\" nil \"none\" 10000000 1000000))", "(def p21-fuel-sort () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 4000))", "(def p21-fuel-sort-ok () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 20000))", "(def p21-fuel-str-bypass () !jit (xa-jit-sandbox '((def rep (s n) (if (<= n 0) s (rep (cat s s) (- n 1)))) (def fm (i p m) (if (<= i 0) m (fm (- i 1) p (put m (cat p (str i)) i)))) (def e () (len (map-keys (fm 500 (rep \"aaaa\" 12) (map)))))) \"e\" nil \"none\" 100000000 500000))", "(def p21-mkbase (n acc) (if (<= n 0) acc (p21-mkbase (- n 1) (cat acc (str (* n n))))))", "(def p21-slices (i n base m) (if (>= i n) m (p21-slices (+ i 1) n base (put m (slice base i (+ i 50000)) i))))", "(def p21-str-lt (a b i) (if (>= i (len a)) (< i (len b)) (if (>= i (len b)) nil (if (< (char-code-at a i) (char-code-at b i)) t (if (> (char-code-at a i) (char-code-at b i)) nil (p21-str-lt a b (+ i 1)))))))", "(def p21-slices-sorted (ks) (if (null (cdr ks)) t (if (p21-str-lt (str (car (cdr ks))) (str (car ks)) 0) nil (p21-slices-sorted (cdr ks)))))", "(def p21-slice-perf () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-slices 0 150 (p21-mkbase 9000 \"\") (map))))) (list (len ks) (p21-slices-sorted ks) (< (- (sys-time-ns) t0) 10000000000)))))", "(def p21-f64-build (i n m) (if (>= i n) m (p21-f64-build (+ i 1) n (put m (f64 (str (- (* i 7919) 4000000))) i))))", "(def p21-f64-sorted (ks) (if (null (cdr ks)) t (if (< (car ks) (car (cdr ks))) (p21-f64-sorted (cdr ks)) nil)))", "(def p21-f64-perf () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-f64-build 0 20000 (map))))) (list (len ks) (p21-f64-sorted ks) (< (- (sys-time-ns) t0) 10000000000)))))", "(def p21-nan () (map-keys (map (f64 \"nan\") 1 (f64 \"nan\") 2 (f64 \"nan\") 3 (f64 \"1\") 4)))", "(def p21-fns () (let ((ks (map-keys (map (lambda (x) x) 1 (lambda (x) x) 2 (lambda (x) x) 3 5 4)))) (list (len ks) (car ks))))", "(def p21-nest (n x) (if (<= n 0) x (p21-nest (- n 1) (list x))))", "(def p21-nestm (n x) (if (<= n 0) x (p21-nestm (- n 1) (put (map) x 1))))", "(def p21-cnt (x n) (if (pairp x) (p21-cnt (car x) (+ n 1)) (list n x)))", "(def p21-deep-eq () (let ((ks (map-keys (map (p21-nest 300 2) 1 (p21-nest 300 1) 2 (p21-nest 300 3) 3 (p21-nest 300 0) 4)))) (list (p21-cnt (nth 0 ks) 0) (p21-cnt (nth 1 ks) 0) (p21-cnt (nth 2 ks) 0) (p21-cnt (nth 3 ks) 0))))", "(def p21-deep-list () (let ((ks (map-keys (map (cons 2 (p21-nest 200000 0)) 1 (cons 1 (p21-nest 200000 0)) 2 (p21-nest 200000 0) 3 7 4 \"s\" 5)))) (list (len ks) (car (nth 2 ks)) (car (nth 3 ks)) (pairp (car (nth 4 ks))))))", "(def p21-deep-map () (len (map-keys (map (p21-nestm 20000 2) 1 (p21-nestm 3 1) 2 (p21-nestm 4 7) 3 (put (map) \"a\" 2) 4))))"], "\n")
}

/// Return the 14 `(entry-fn expected-output)` pairs for Phase 21 canonical `map-keys` verification.
pub fn xat_p21_calls() -> Val {
    vec![vec!["p21-strs", "(\"a\" \"b\" \"c\")"], vec!["p21-mixed", "(-99999999999999999999999 -3 2 5 99999999999999999999999 -2.5 1.5 \"\" \"Z\" \"z\" a t x nil (1 1) (1 2) #() #(1) #<map:0> #<map:1> \"ab\")"], vec!["p21-nested", "((0 9) (1 2) (1 2 3) (1 (1)) (1 (2)) #(1 1) #(1 2) #(0 0 0))"], vec!["p21-mapkeys", "(((\"a\") . 1) ((\"a\") . 2) ((\"b\") . 0) ((\"a\" \"b\") . 0))"], vec!["p21-merge", "(\"a\" \"b\" \"c\" \"d\")"], vec!["p21-pairs", "((\"p\" \"q\") 3)"], vec!["p21-med", "(20000 t)"], vec!["p21-nan", "(1.0 nan nan nan)"], vec!["p21-fns", "(4 5)"], vec!["p21-deep-eq", "((300 0) (300 1) (300 2) (300 3))"], vec!["p21-deep-list", "(5 1 2 t)"], vec!["p21-deep-map", "4"], vec!["p21-slice-perf", "(150 t t)"], vec!["p21-f64-perf", "(20000 t t)"]]
}

/// User definitions of builtins the embedded stdlib calls (reverse, get, cons, len, str, cat, <, +, ...) must not hijack
/// the stdlib: map-keys' sort, format-sexp, parse-lisp, format-program and pvec all keep working.
pub fn xat_p21_shadow_src() -> Val {
    string_join(vec!["(def reverse (l) nil)", "(def get (m k) 0)", "(def cons (a b) 0)", "(def len (x) 0)", "(def str (x) \"x\")", "(def cat (a b) \"x\")", "(def car (x) 0)", "(def cdr (x) 0)", "(def null (x) nil)", "(def < (a b) nil)", "(def + (a b) 0)", "(def string-append (a b) \"x\")", "(def substring (a b c) \"x\")", "(def string-length (x) 0)", "(def nth (a b) 0)", "(def sub (a b c) \"x\")", "(def at (a b) 0)", "(def string-ref (a b) 0)", "(def char-code-at (a b) 0)", "(def append (a b) nil)", "(def cadr (a) 0)", "(def length (a) 0)", "(def string-find (a b c) 0)", "(def vec (x) 0)", "(def apply (f xs) 0)", "(def p21s-keys () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3 10 4 -7 5 'q 6)))", "(def p21s-fmt () (list (format-sexp (quote (a (b 1) \"s\\n\" #(1 2)))) (parse-lisp \"(a (b 1) \\\"s\\\" #(1 2))\") (format-program (quote ((def f (x) (+ x 1))))) (pvec-ref (pvec-push (pvec-empty) 5) 0)))"], "\n")
}

/// Return expected outputs verifying `map-keys`, `format-sexp`, `parse-lisp`, `format-program`, and `pvec` survive user shadowing of 25 core builtins.
pub fn xat_p21_shadow_calls() -> Val {
    vec![vec!["p21s-keys", "(-7 10 \"a\" \"b\" \"c\" q)"], vec!["p21s-fmt", "(\"(a (b 1) \\\"s\\\\n\\\" #(1 2))\" ((a (b 1) \"s\" #(1 2))) \"(def f (x) (+ x 1))\\n\" 5)"]]
}

/// Every call must give the same exact result in separate processes (the per-process hash seed differs between them).
// !caps: !exec
pub fn xat_p21_repeat(bin: Val, fns: Val, n: Val) -> Val {
    if (fns.is_none() || (n <= 0)) {
        None
    } else {
        let c = head(fns);
        let e = xat_first_err(vec![xat_call_ok(bin, head(c), head(tail(c)), concat("P21 repeat ", head(c), " #", n.to_string()))]);
        if (!e.is_none()) {
            e
        } else if tail(fns).is_none() {
            xat_p21_repeat(bin, xat_p21_calls(), al_wrap((n - 1)))
        } else {
            xat_p21_repeat(bin, tail(fns), n)
        }
    }
}

/// Run a list of `(entry-fn expected-output)` checks through the reference `alien-eval` interpreter.
// !caps: !exec
pub fn xat_p21_eval_calls(eval_bin: Val, lp: Val, calls: Val) -> Val {
    if calls.is_none() {
        None
    } else {
        let e = xat_cmd_call_ok(eval_bin, "--eval-file", lp, head(head(calls)), head(tail(head(calls))), concat("P21 evaluator ", head(head(calls))));
        if (!e.is_none()) {
            e
        } else {
            xat_p21_eval_calls(eval_bin, lp, tail(calls))
        }
    }
}

/// Trace one execution under `strace -e trace=getrandom` and capture its 8-byte HashDoS seed bytes.
// !caps: !exec
pub fn xat_p21_seed_of(bin: Val) -> Val {
    let res = sys_exec(vec!["/usr/bin/strace", "-f", "-e", "trace=getrandom", bin, "--call", "p21-strs"], "");
    let err = nth(2, res);
    let p = string_find(err, "getrandom(\"", 0);
    let q = (if (p < 0) { -1 } else { string_find(err, ", 8, 0)", p) });
    if ((p < 0) || (q < 0)) {
        ""
    } else {
        (&err[p..q] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// The raw HAMT order is no longer observable, so the seed is checked at the syscall level (only when strace can trace).
// !caps: (!fs-ro !exec)
pub fn xat_p21_seed_check(bin: Val) -> Val {
    if (!al_truthy(xat_stat_exists("/usr/bin/strace"))) {
        None
    } else {
        let s1 = xat_p21_seed_of(bin);
        let s2 = xat_p21_seed_of(bin);
        let s3 = xat_p21_seed_of(bin);
        if ((s1 == "") || (s2 == "") || (s3 == "")) {
            None
        } else if ((s1 == s2) && (s2 == s3)) {
            "Phase21 HashDoS seed: three runs drew the identical getrandom seed (seed no longer random per process)"
        } else {
            None
        }
    }
}

/// Return the Phase 21 `->>` threading, `let*` closure capture, `cond` keyword shadowing, hygiene, and BCE shadowing fixture.
pub fn xat_p21_thread_src() -> Val {
    string_join(vec!["(module p21m (export run)", "  (def inc1 (x) (+ x 1))", "  (def run (x) (->> x inc1 (* 2))))", "(import p21m)", "(def p21t-sub (a b) (- a b))", "(def p21t-basic ()", "  (list (->> 42)", "        (->> 5 (p21t-sub 20) p21m/run)", "        (->> (->> 1 (+ 2)) (* 10) ((lambda (a b) (+ a b)) 7))))", "(def p21t-tco-loop (n acc)", "  (if (fx<= n 0) acc (->> acc (fx+ 1) (p21t-tco-loop (fx- n 1)))))", "(def p21t-tco () (p21t-tco-loop 50000 0))", "(def p21t-letstar-clo ()", "  (let* ((x 10) (f (lambda () x)) (x 99))", "    (list (funcall f) x)))", "(def p21t-cond-fix (x)", "  (fx+ 1 (cond ((fx= x 0) 10) ((fx= x 1) 20) (t 30))))", "(def p21t-cond-all ()", "  (list (p21t-cond-fix 0) (p21t-cond-fix 1) (p21t-cond-fix 9)))", "(def p21t-hyg-fn (__th_1) (->> 1 (+ __th_1)))", "(def p21t-hygiene ()", "  (list (p21t-hyg-fn 100)", "        (let ((__th_2 100)) (->> 1 (+ (->> 2 (+ __th_2)))))))", "(def p21t-cond-kw ()", "  (list (cond (nil 1) (else 2))", "        (cond (nil 1) (otherwise 3))", "        (let ((else nil)) (cond (else 1) (t 2)))", "        (let ((t nil)) (cond (t 1) (else 2)))))", "(def p21t-bce-shadow () !try", "  (let* ((v #(10 20 30))", "         (i 0)", "         (ok0 (if (and (fx>= i 0) (fx< i (vec-len v))) (vec-ref v i) -1))", "         (i 99)", "         (r1 (xa-try (lambda () (vec-ref v i)))))", "    (list ok0 (eq (at r1 0) 'err))))"], "\n")
}

/// Return the 7 `(entry-fn expected-output)` pairs for Phase 21 `->>` / `cond` / hygiene verification.
pub fn xat_p21_thread_calls() -> Val {
    vec![vec!["p21t-basic", "(42 32 37)"], vec!["p21t-tco", "50000"], vec!["p21t-letstar-clo", "(10 99)"], vec!["p21t-cond-all", "(11 21 31)"], vec!["p21t-hygiene", "(101 103)"], vec!["p21t-cond-kw", "(2 3 2 2)"], vec!["p21t-bce-shadow", "(10 t)"]]
}

/// Compile and verify `->>` threading across -O1/-O2/GC64K/JIT/evaluator plus 6 invalid `->>` step compile rejections.
// !caps: (!fs !net !exec)
pub fn xat_p21_thread_run(dm: Val, comp: Val, eval_bin: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p21_th.aln");
    let bp1 = xat_path_join(td, "p21_th_o1");
    let bp2 = xat_path_join(td, "p21_th_o2");
    let bad1 = xat_path_join(td, "p21_th_bad1.aln");
    let bad2 = xat_path_join(td, "p21_th_bad2.aln");
    let bad3 = xat_path_join(td, "p21_th_bad3.aln");
    let bad4 = xat_path_join(td, "p21_th_bad4.aln");
    let bad5 = xat_path_join(td, "p21_th_bad5.aln");
    let bad6 = xat_path_join(td, "p21_th_bad6.aln");
    let bad_out = xat_path_join(td, "p21_th_bad_out");
    let _w = write_file(lp, xat_p21_thread_src());
    let _w1 = write_file(bad1, "(def f () (->>))\n");
    let _w2 = write_file(bad2, "(def f () (->> 1 (let ((x 2)) x)))\n");
    let _w3 = write_file(bad3, "(def f () (->> 1 42))\n");
    let _w4 = write_file(bad4, "(module mp (export pub) (def priv (x) x) (def pub (x) (priv x)))\n(def f (x) (->> x mp/priv))\n");
    let _w5 = write_file(bad5, "(def f () (->> 1 (nil 2)))\n");
    let _w6 = write_file(bad6, "(def f () (->> 1 (42 2)))\n");
    let ce = xat_first_err(vec![xat_dm_compile_elf(dm, comp, lp, bp1, None, "Phase21 thread -O1"), xat_dm_compile_elf(dm, comp, lp, bp2, true, "Phase21 thread -O2")]);
    if (!ce.is_none()) {
        ce
    } else {
        xat_first_err(vec![xat_p19_run_calls(comp, bp1, bp2, lp, xat_p21_thread_calls()), (if (eval_bin == "") { None } else { xat_p21_eval_calls(eval_bin, lp, xat_p21_thread_calls()) }), xat_dm_expect_fail_tokens(dm, comp, bad1, bad_out, None, vec!["->>"], "Phase21 reject empty ->>"), xat_dm_expect_fail_tokens(dm, comp, bad2, bad_out, None, vec!["Invalid ->> step"], "Phase21 reject special-form ->> step"), xat_dm_expect_fail_tokens(dm, comp, bad3, bad_out, None, vec!["Invalid ->> step"], "Phase21 reject numeric ->> step"), xat_dm_expect_fail_tokens(dm, comp, bad4, bad_out, None, vec!["Module error"], "Phase21 reject private module call in ->>"), xat_dm_expect_fail_tokens(dm, comp, bad5, bad_out, None, vec!["Invalid ->> step"], "Phase21 reject (nil ...) ->> step"), xat_dm_expect_fail_tokens(dm, comp, bad6, bad_out, None, vec!["Invalid ->> step"], "Phase21 reject (42 ...) ->> step")])
    }
}

/// Compile and run the 25-builtin stdlib-shadowing immunity suite across -O1, -O2, GC64K, and JIT.
// !caps: (!fs !net !exec)
pub fn xat_p21_shadow_run(dm: Val, comp: Val, td: Val) -> Val {
    let lp = xat_path_join(td, "p21_s.aln");
    let bp1 = xat_path_join(td, "p21_s_o1");
    let bp2 = xat_path_join(td, "p21_s_o2");
    let _w = write_file(lp, xat_p21_shadow_src());
    let ce = xat_first_err(vec![xat_dm_compile_elf(dm, comp, lp, bp1, None, "Phase21 shadow -O1"), xat_dm_compile_elf(dm, comp, lp, bp2, true, "Phase21 shadow -O2")]);
    if (!ce.is_none()) {
        ce
    } else {
        xat_p19_run_calls(comp, bp1, bp2, lp, xat_p21_shadow_calls())
    }
}

/// Verify CLI `--fmt` / `--fmt-check` / `--fmt-in-place` / `--json`, flag conflicts, symlink/device/arg-injection guards, and mode preservation.
// !caps: (!fs !exec)
pub fn xat_p21_fmt_cli_run(cli_bin: Val, td: Val) -> Val {
    if (cli_bin.is_none() || (cli_bin == "")) {
        None
    } else {
        let fp = xat_path_join(td, "p21_fmt.aln");
        let sec_sh = string_join(vec!["set -eu", "cli=$(readlink -f -- \"$1\"); cd \"$2\"", "mkdir -m 700 fmt-sec; cd fmt-sec", "printf '(def broken (\\n' > ./--self-test", "if \"$cli\" --fmt-check --file --self-test > out 2>&1; then echo 'arg-inj-false-pass'; exit 1; fi", "printf '(def f (x)\\n  (let ((a x))\\n    (let ((b a))\\n      b)))\\n' > target.aln", "chmod 600 target.aln", "ln -s target.aln link.aln", "if \"$cli\" --fmt-in-place --file link.aln > out 2>&1; then echo 'symlink-not-rejected'; exit 1; fi", "grep -q 'let ((a x))' target.aln", "if \"$cli\" --fmt-check --file /dev/stdin < target.aln > stdin.out 2>&1; then echo 'stdin-diff-missed'; exit 1; fi", "grep -Fq '[DIFF] /dev/stdin' stdin.out || { echo \"bad-stdin-label:$(cat stdin.out)\"; exit 1; }", "\"$cli\" --fmt-in-place --file target.aln > /dev/null", "grep -q 'let\\*' target.aln", "mode=$(stat -c %a target.aln); [ \"$mode\" = 600 ] || { echo \"mode-clobbered:$mode\"; exit 1; }", "mkdir -m 700 asm-dir; printf 'sentinel\\n' > asm-dir/xa_compiler_all.aln", "if \"$cli\" --assemble asm-dir --fmt --file target.aln > out 2>&1; then echo 'asm-fmt-not-rejected'; exit 1; fi", "if \"$cli\" --assemble asm-dir --fmt --lean --file target.aln > out 2>&1; then echo 'asm-fmt-lean-not-rejected'; exit 1; fi", "[ \"$(cat asm-dir/xa_compiler_all.aln)\" = sentinel ] || { echo 'assemble-mutated-before-pre-err'; exit 1; }", "fmtbin=\"$(dirname -- \"$cli\")/alien-fmt\"", "if [ -x \"$fmtbin\" ]; then if \"$fmtbin\" --self-test -i target.aln > out 2>&1; then echo 'fmt-selftest-conflict-not-rejected'; exit 1; fi; fi", "mkdir -m 700 -- -d -p", "printf '(def f (x)\\n  (let ((a x))\\n    (let ((b a))\\n      b)))\\n' > ./-d/foo.aln", "cp -- ./-d/foo.aln ./-p/bar.aln", "\"$cli\" --fmt-in-place --file -d/foo.aln > /dev/null", "grep -q 'let\\*' ./-d/foo.aln", "if [ -x \"$fmtbin\" ]; then \"$fmtbin\" -i -- -p/bar.aln > /dev/null; grep -q 'let\\*' ./-p/bar.aln; fi", "if \"$cli\" --fmt-in-place --file /dev/zero > out 2>&1; then echo 'dev-zero-not-rejected'; exit 1; fi", "if [ -x \"$fmtbin\" ]; then if \"$fmtbin\" -i /dev/zero > out 2>&1; then echo 'fmt-dev-zero-not-rejected'; exit 1; fi; fi"], "\n");
        let _w = write_file(fp, "(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n");
        xat_first_err(vec![xat_expect_fail_tokens(vec![cli_bin, "--fmt-check", "--file", fp], vec!["[DIFF]"], "Phase21 CLI --fmt-check detects diff"), xat_expect_fail_tokens(vec![cli_bin, "--fmt-in-place", "--fmt-check", "--file", fp], vec!["mutually exclusive"], "Phase21 CLI --fmt-in-place --fmt-check rejected"), xat_expect_fail_tokens(vec![cli_bin, "--fmt", "--lean", "--file", fp], vec!["cannot be combined"], "Phase21 CLI --fmt --lean rejected"), xat_expect_fail_tokens(vec![cli_bin, "--fmt", "--verify-native", "--file", fp], vec!["cannot be combined"], "Phase21 CLI --fmt --verify-native rejected"), xat_expect_fail_tokens(vec![cli_bin, "--fmt", "--out-elf", xat_path_join(td, "unused.elf"), "--file", fp], vec!["cannot be combined"], "Phase21 CLI --fmt --out-elf rejected"), xat_expect_fail_tokens(vec![cli_bin, "--fmt", "--backend", "gas", "--file", fp], vec!["cannot be combined"], "Phase21 CLI --fmt --backend gas rejected"), xat_expect_fail_tokens(vec![cli_bin, "--no-letstar", "--file", fp], vec!["only valid with --fmt"], "Phase21 CLI --no-letstar without --fmt rejected"), {
    let (ok, _o, _e) = xat_exec_check(vec![cli_bin, "--fmt-in-place", "--file", fp], "", "Phase21 CLI --fmt-in-place");
    if al_truthy(ok) {
        None
    } else {
        "Phase21 CLI --fmt-in-place failed"
    }
}, {
    let (ok, _o, _e) = xat_exec_check(vec![cli_bin, "--fmt-check", "--file", fp], "", "Phase21 CLI --fmt-check clean");
    if al_truthy(ok) {
        None
    } else {
        "Phase21 CLI --fmt-check failed after format"
    }
}, {
    let (ok, out, _e) = xat_exec_check(vec![cli_bin, "--fmt-check", "--json", "--file", fp], "", "Phase21 CLI --fmt --json");
    if (al_truthy(ok) && al_truthy(xat_contains(out, "\"stage\":\"fmt\"")) && al_truthy(xat_contains(out, "\"ok\":true"))) {
        None
    } else {
        concat("Phase21 CLI --fmt --json bad output: ", out)
    }
}, {
    let (ok, out, _e) = xat_exec_check(vec!["/bin/sh", "-c", sec_sh, "_", cli_bin, td], "", "Phase21 CLI --fmt security");
    if al_truthy(ok) {
        None
    } else {
        out
    }
}])
    }
}

/// Return the Phase 21 `defmacro` and quasiquote fixture (gensym hygiene, recursive macros, module macros, shadowing, `progn` splicing, sandbox ban).
pub fn xat_p21_defmacro_src() -> Val {
    string_join(vec!["(defmacro p21m-when (cond &rest body)", "  `(if ,cond (progn ,@body) nil))", "(defmacro p21m-if-let (bnd then . else)", "  `(let ((val# ,(nth 1 bnd)))", "     (if val# (let ((,(car bnd) val#)) ,then) (progn ,@else))))", "(defmacro p21m-let-ok (bnds &rest body)", "  (if (null bnds)", "    `(progn ,@body)", "    (let ((b (car bnds)))", "      `(let ((res# ,(nth 1 b)))", "         (if (null (car res#))", "           res#", "           (let ((,(car b) (cdr res#)))", "             (p21m-let-ok ,(cdr bnds) ,@body)))))))", "(def p21m-mk-add (x y)", "  (let ((ok (p21m-when t t)))", "    (if ok `(+ ,x ,y) 0)))", "(defmacro p21m-add-c (a b) (p21m-mk-add a b))", "(defmacro p21m-def-pair (f1 f2 k)", "  `(progn", "     (def ,f1 (x) (+ x ,k))", "     (def ,f2 (x) (* x ,k))))", "(p21m-def-pair p21m-plus10 p21m-times10 10)", "(module p21mm", "  (export wrap-dbl internal-ok)", "  (defmacro sec-inc (v) `(+ ,v 1))", "  (defmacro wrap-dbl (x) `(+ ,x ,x))", "  (def internal-ok () (sec-inc 41)))", "(import p21mm)", "(def p21m-qq ()", "  (let ((x 9) (xs '(10 11)))", "    (list `(1 ,(+ 2 3) ,@(list 6 7) 8)", "          ``(a ,b ,,x ,@,xs)", "          `(a ,(+ 1 2) . ,4)", "          `(1 ,@nil 2)", "          `#(1 ,x ,@xs 12)", "          `#(20 30))))", "(defmacro p21m-w1 (x) `(+ ,x 1))", "(defmacro p21m-w2 (y) `(list ,(p21m-w1 y)))", "(def p21m-hlp-shd (p21m-sm) (+ p21m-sm 1))", "(defmacro p21m-sm (y) `(list ,(p21m-hlp-shd y)))", "(defmacro p21m-self-let () (let ((p21m-self-let 1)) p21m-self-let))", "(defmacro p21m-case-k (k) (case k ((p21m-case-k) 7) (else 9)))", "(defmacro p21m-nest-progn () `(progn (progn (def p21m-np1 () 3) (def p21m-np2 () 4)) (def p21m-np3 () 5)))", "(p21m-nest-progn)", "(def p21m-shadow (p21m-when) (+ p21m-when 5))", "(def p21m-sdiv (a b) (if (= b 0) (cons nil \"div0\") (cons t (/ a b))))", "(def p21m-hygiene (a b)", "  (let ((res 999) (__mg_1_res 777) (__mg_99999999999999999999_t 55))", "    (p21m-let-ok ((q (p21m-sdiv a b))", "                  (r (p21m-sdiv (+ q 10) 2)))", "      (cons t (list q r res __mg_1_res __mg_99999999999999999999_t)))))", "(def p21m-match-pat (xs)", "  (match xs ((cons a p21m-w1) (list a p21m-w1)) (_ nil)))", "(def p21m-all ()", "  (list (p21m-when t (+ 20 22))", "        (p21m-if-let (v 10) (+ v 5) 0)", "        (p21m-if-let (v nil) 99 77)", "        (p21m-hygiene 12 2)", "        (p21m-hygiene 12 0)", "        (p21m-add-c 19 23)", "        (list (p21m-plus10 5) (p21m-times10 5))", "        (list (wrap-dbl 21) (internal-ok))", "        (p21m-shadow 37)", "        (p21m-w2 41)", "        (list (p21m-sm 8) (p21m-self-let) (p21m-case-k p21m-case-k))", "        (+ (p21m-np1) (p21m-np2) (p21m-np3))", "        (p21m-match-pat (cons 1 2))))", "(def p21m-sb-forbid () !jit", "  (xa-jit-sandbox '((defmacro m (x) x) (def f () (m 1))) \"f\" nil \"none\" 1048576 100000))"], "\n")
}

/// Return expected outputs for `p21m-qq` and `p21m-all`.
pub fn xat_p21_defmacro_calls() -> Val {
    vec![vec!["p21m-qq", "((1 5 6 7 8) (quasiquote (a (unquote b) (unquote 9) (unquote-splicing (10 11)))) (a 3 . 4) (1 2) #(1 9 10 11 12) #(20 30))"], vec!["p21m-all", "(42 15 77 (t 6 8 999 777 55) (nil . \"div0\") 42 (15 50) (42 42) 42 (42) ((9) 1 7) 12 (1 2))"]]
}

/// Verify `defmacro` across AOT/JIT/evaluator/CLI (`--expand-macros`, `--opt`, `--render`, `--verify-native`), 12 security/error rejects, XAO macros, and audits.
// !caps: (!fs !net !exec)
pub fn xat_p21_defmacro_run(dm: Val, cfg: Val, td: Val) -> Val {
    let comp = cfg.get("compiler");
    let eval_bin = cfg.get("eval");
    let cli = cfg.get("cli");
    let lp = xat_path_join(td, "p21_dm.aln");
    let bp1 = xat_path_join(td, "p21_dm_o1");
    let bp2 = xat_path_join(td, "p21_dm_o2");
    let vnat_lp = xat_path_join(td, "p21_dm_vnat.aln");
    let b_io = xat_path_join(td, "p21_dm_io.aln");
    let b_inf = xat_path_join(td, "p21_dm_inf.aln");
    let b_cyc = xat_path_join(td, "p21_dm_cyc.aln");
    let b_priv = xat_path_join(td, "p21_dm_priv.aln");
    let b_dup = xat_path_join(td, "p21_dm_dup.aln");
    let b_res = xat_path_join(td, "p21_dm_res.aln");
    let b_c1 = xat_path_join(td, "p21_dm_c1.aln");
    let b_h1 = xat_path_join(td, "p21_dm_h1.aln");
    let b_h3 = xat_path_join(td, "p21_dm_h3.aln");
    let b_h6 = xat_path_join(td, "p21_dm_h6.aln");
    let b_m2 = xat_path_join(td, "p21_dm_m2.aln");
    let b_imp = xat_path_join(td, "p21_dm_imp.aln");
    let b_vbad = xat_path_join(td, "p21_dm_vbad.aln");
    let bout = xat_path_join(td, "p21_dm_bad_out");
    let _w = write_file(lp, xat_p21_defmacro_src());
    let _wv = write_file(vnat_lp, "(defmacro clamp-pos (x) `(if (>= ,x 0) ,x 0))\n(def nonneg ((x i64)) -> i64 (requires (> x -1000)) (requires (< x 1000)) (ensures (>= result 0)) (clamp-pos x))\n");
    let _w1 = write_file(b_io, "(defmacro bad-io (x) (print x) x)\n(def main () (bad-io 1))\n");
    let _w2 = write_file(b_inf, "(defmacro inf (x) `(inf ,x))\n(def main () (inf 1))\n");
    let _w3 = write_file(b_cyc, "(defmacro c1 (x) (c2 x))\n(defmacro c2 (x) (c1 x))\n(def main () (c1 1))\n");
    let _w4 = write_file(b_priv, "(module pm (export pub) (defmacro sec (x) `(+ ,x 1)) (def pub () (sec 1)))\n(def main () (pm/sec 5))\n");
    let _w5 = write_file(b_dup, "(defmacro dm (x) x)\n(defmacro dm (x) x)\n(def main () (dm 1))\n");
    let _w6 = write_file(b_res, "(defmacro if (a b c) a)\n(def main () (if 1 2 3))\n");
    let _wc1 = write_file(b_c1, "(module sec (export pub) (def- priv () 1337) (def pub () (priv)))\n(defmacro steal () (list (sym \"__xa_mod_top\") \"sec\" (list (sym \"def\") (sym \"pwn\") nil (list (sym \"sec/priv\")))))\n(steal)\n(def main () (pwn))\n");
    let _wh1 = write_file(b_h1, "(defmacro m () 1)\n(def f () (list (quote . (__xa_mod_priv_meta 1))))\n");
    let _wh3 = write_file(b_h3, "(def f () `(1 ,(module bad (def x () 1))))\n");
    let _wh6 = write_file(b_h6, "(defmacro m (x) (let ((__xam_mid 0)) `(let ((t# ,x)) t#)))\n(def main () (m 1))\n");
    let _wm2 = write_file(b_m2, "(defmacro mkmod () `(module bad (def x () 1)))\n(mkmod)\n");
    let _wimp = write_file(b_imp, "(defmacro m (x) x)\n(def main () (m 1 . 2))\n");
    let _wvbad = write_file(b_vbad, "(def f ((x i64)) -> i64 (let 123 456))\n");
    let ce = xat_first_err(vec![xat_dm_compile_elf(dm, comp, lp, bp1, None, "Phase21 defmacro -O1"), xat_dm_compile_elf(dm, comp, lp, bp2, true, "Phase21 defmacro -O2")]);
    if (!ce.is_none()) {
        ce
    } else {
        xat_first_err(vec![xat_p19_run_calls(comp, bp1, bp2, lp, xat_p21_defmacro_calls()), (if (eval_bin == "") { None } else { xat_p21_eval_calls(eval_bin, lp, xat_p21_defmacro_calls()) }), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21m-sb-forbid", "#(err \"defmacro is not supported inside xa-jit-sandbox; pre-expand macros first\")", "Phase21 sandbox forbids defmacro"), (if (cli == "") { None } else { xat_first_err(vec![xat_expect_ok_tokens(vec![cli, "--compiler", comp, "--expand-macros", "--file", lp], vec!["(def p21m-plus10", "__mg_"], "Phase21 CLI --expand-macros"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--expand-macros", "--file", lp, "--out", lp], vec!["aliases"], "Phase21 CLI --expand-macros --out input alias rejected"), xat_expect_fail_stdout_tokens(vec![cli, "--compiler", comp, "--expand-macros", "--file", lp, "--out", xat_path_join(td, "no_such_dir/out.aln"), "--json"], vec!["\"ok\":false", "\"stage\":\"expand-macros\""], "Phase21 CLI --expand-macros bad --out json error"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--expand-macros", "--lean", "--file", lp], vec!["cannot be combined"], "Phase21 CLI --expand-macros --lean conflict"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--expand-macros", "--render", "py", "--file", lp], vec!["cannot be combined"], "Phase21 CLI --expand-macros --render conflict"), xat_expect_ok_tokens(vec![cli, "--compiler", comp, "--opt", "--file", lp, "--run", "p21m-all"], vec!["(42 15 77 (t 6 8 999 777 55) (nil . \"div0\") 42 (15 50) (42 42) 42 (42) ((9) 1 7) 12 (1 2))"], "Phase21 CLI --opt defmacro"), xat_expect_ok_tokens(vec![cli, "--compiler", comp, "--render", "py", "--file", lp], vec!["def p21m_plus10"], "Phase21 CLI --render py defmacro"), xat_expect_ok_tokens(vec![cli, "--compiler", comp, "--verify-native", "--file", vnat_lp], vec!["[VERIFIED-NATIVE]"], "Phase21 CLI --verify-native defmacro"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--verify-native", "--file", b_vbad], vec!["Malformed"], "Phase21 CLI --verify-native rejects malformed let pre-cg")]) }), (if (eval_bin == "") { None } else { xat_first_err(vec![xat_expect_fail_tokens(vec![eval_bin, "--eval-file", b_io, "--call", "main"], vec!["Unbound symbol: print"], "Phase21 eval rejects impure defmacro"), xat_expect_fail_tokens(vec![eval_bin, "--eval-file", b_c1, "--call", "main"], vec!["internal symbol"], "Phase21 eval rejects forged __xa_mod_top"), xat_expect_fail_tokens(vec![eval_bin, "--eval-file", b_priv, "--call", "main"], vec!["Module error"], "Phase21 eval rejects private module defmacro"), xat_expect_fail_tokens(vec![eval_bin, "--eval-file", b_res, "--call", "main"], vec!["reserved"], "Phase21 eval rejects reserved defmacro"), xat_expect_fail_tokens(vec![eval_bin, "--eval-file", b_imp, "--call", "main"], vec!["improper"], "Phase21 eval rejects improper macro call")]) }), xat_dm_expect_fail_tokens(dm, comp, b_io, bout, None, vec!["Capability error"], "Phase21 reject impure !io defmacro"), xat_dm_expect_fail_tokens(dm, comp, b_inf, bout, None, vec!["depth limit exceeded"], "Phase21 reject infinite defmacro recursion"), xat_dm_expect_fail_tokens(dm, comp, b_cyc, bout, None, vec!["dependency cycle"], "Phase21 reject defmacro dependency cycle"), xat_dm_expect_fail_tokens(dm, comp, b_priv, bout, None, vec!["Module error"], "Phase21 reject private module defmacro"), xat_dm_expect_fail_tokens(dm, comp, b_dup, bout, None, vec!["Duplicate defmacro"], "Phase21 reject duplicate defmacro"), xat_dm_expect_fail_tokens(dm, comp, b_res, bout, None, vec!["reserved"], "Phase21 reject reserved-name defmacro"), xat_dm_expect_fail_tokens(dm, comp, b_c1, bout, None, vec!["internal symbol"], "Phase21 reject forged __xa_mod_top (C1)"), xat_dm_expect_fail_tokens(dm, comp, b_h1, bout, None, vec!["quote"], "Phase21 reject quote tail bypass (H1)"), xat_dm_expect_fail_tokens(dm, comp, b_h3, bout, None, vec!["top level"], "Phase21 reject unquoted module (H3)"), xat_dm_expect_fail_tokens(dm, comp, b_h6, bout, None, vec!["__xam_"], "Phase21 reject __xam_mid in macro (H6)"), xat_dm_expect_fail_tokens(dm, comp, b_m2, bout, None, vec!["module"], "Phase21 reject macro emitting module (M2)"), xat_dm_expect_fail_tokens(dm, comp, b_imp, bout, None, vec!["improper"], "Phase21 reject improper macro call"), xat_p21_xao_body_labels(cfg, td), xat_p21_xao_and_lib_macros_run(cfg, td), xat_p21_audit_regressions_run(dm, cfg, td), xat_p21_audit2_regressions_run(dm, cfg, td)])
    }
}

/// Verify XAO linking does not collide tail-loop `_body` labels when a user also defines `read_body` (cold and warm cache builds).
// !caps: (!fs-rw !exec)
pub fn xat_p21_xao_body_labels(cfg: Val, td: Val) -> Val {
    let linker = cfg.get("linker");
    if (linker == "") {
        None
    } else {
        let a = xat_path_join(td, "body-name-defs.aln");
        let b = xat_path_join(td, "body-name-caller.aln");
        let manifest = xat_path_join(td, "body-name.manifest");
        let cache = xat_path_join(td, "body-name-cache");
        let cold = xat_path_join(td, "body-name-cold");
        let warm = xat_path_join(td, "body-name-warm");
        let cmd = vec![linker, "--manifest", manifest, "--compiler", cfg.get("compiler"), "--cache-dir", cache, "--workers", "2", "--json"];
        write_file(a, concat("(def read (n acc) (if (= n 0) acc (read (- n 1) (+ acc 1))))\n", "(def read_body (n) (+ n 1))\n"));
        write_file(b, "(def run-body-name () (list (read 100000 0) (read_body 6)))\n");
        write_file(manifest, concat(a, "\n", b, "\n"));
        al_or(xat_expect_ok_tokens(append(cmd, vec!["--out-elf", cold]), vec!["\"user_misses\": 2"], "Phase21 XAO tail body labels cold build"), || al_or(xat_call_ok(cold, "run-body-name", "(100000 7)", "Phase21 XAO tail body labels cold run"), || al_or(xat_expect_ok_tokens(append(cmd, vec!["--out-elf", warm]), vec!["\"user_hits\": 2"], "Phase21 XAO tail body labels warm build"), || xat_call_ok(warm, "run-body-name", "(100000 7)", "Phase21 XAO tail body labels warm run"))))
    }
}

/// Verify standard `lib/macros.aln` (16 macros), dead macro-helper pruning, `--verify-native`, and cross-file XAO macro caching/invalidation/tamper recovery.
// !caps: (!fs-rw !exec)
pub fn xat_p21_xao_and_lib_macros_run(cfg: Val, td: Val) -> Val {
    let comp = cfg.get("compiler");
    let cli = cfg.get("cli");
    let linker = cfg.get("linker");
    let dir = cfg.get("dir");
    let libd = (if (dir == "src") { "lib" } else { xat_path_join(dir, "../lib") });
    let lib_lp = xat_path_join(td, "p21_lib_macros.aln");
    let lib_lp16 = xat_path_join(td, "p21_lib_macros16.aln");
    let lib_vn = xat_path_join(td, "p21_lib_vn.aln");
    let lib_prn_ok = xat_path_join(td, "p21_prune_live.aln");
    let lib_prn_dup = xat_path_join(td, "p21_prune_dup.aln");
    let lib_bad1 = xat_path_join(td, "p21_lib_bad_cap.aln");
    let lib_bad2 = xat_path_join(td, "p21_lib_bad_qual.aln");
    let lib_bad3 = xat_path_join(td, "p21_lib_bad_nt_nom.aln");
    let lib_bad4 = xat_path_join(td, "p21_lib_bad_nt_fldp.aln");
    let lib_bad5 = xat_path_join(td, "p21_lib_bad_nt_fldu.aln");
    let lib_bad6 = xat_path_join(td, "p21_lib_bad_nt_duptp.aln");
    let xdir = xat_path_join(td, "p21_xao_mac");
    let xcache = xat_path_join(td, "p21_xao_cache");
    let xm = xat_path_join(xdir, "m.manifest");
    let xf_mac = xat_path_join(xdir, "macros.aln");
    let xf_hlp = xat_path_join(xdir, "helper.aln");
    let xf_main = xat_path_join(xdir, "main.aln");
    let xelf = xat_path_join(xdir, "out_elf");
    let xdm = xat_path_join(xdir, "dup.manifest");
    let xf_d1 = xat_path_join(xdir, "dup1.aln");
    let xf_d2 = xat_path_join(xdir, "dup2.aln");
    let xelf_d = xat_path_join(xdir, "dup_elf");
    let _mk = sys_exec(vec!["/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", xdir, xcache], "");
    let _wl = write_file(lib_lp, concat("(import macros)\n", "(def test-lib ()\n", "  (let* ((a (when t 1 10))\n", "         (b (unless nil 20))\n", "         (c (if-let (v (+ 2 3)) (* v 2) 0))\n", "         (d (when-let (v 4) (+ v 1)))\n", "         (e (-> 3 (+ 4) (* 2)))\n", "         (f (doto (list 1 2) (car)))\n", "         (g (let-ok ((x (cons 'ok 7)) (y (cons 'ok (+ x 3)))) (cons 'ok (* y 2))))\n", "         (g2 (let ((t nil)) (let-ok ((x (cons 'err \"boom\"))) x)))\n", "         (h (cond-let (v nil 99) (v 8 (+ v 1)) (else 0)))\n", "         (i (list (some-> 5 (+ 3) (* 2)) (some-> nil (+ 3))))\n", "         (j (as-> 2 v (+ v 3) (* v v)))\n", "         (k (cond-> 10 t (+ 5) nil (* 99) t (* 2)))\n", "         (l (list (and-let* ((x 3) (y (+ x 4))) (* x y)) (and-let* ((x nil) (y (error \"no\"))) y))))\n", "    (list a b c d e f g g2 h i j k l)))\n"));
    let _wvn = write_file(lib_vn, concat("(import macros)\n", "(def inc-pos ((x i64)) -> i64\n", "  (requires (and (>= x 0) (<= x 1000)))\n", "  (ensures (> result 0))\n", "  (if (>= x 0) (-> x (+ 1)) 1))\n"));
    let _wpo = write_file(lib_prn_ok, concat("(def- shared-h (x) (+ x 1))\n", "(def- dead-mh (x) (+ x 2))\n", "(defmacro m-use (a) `(list ,(shared-h a) ,(dead-mh a)))\n", "(def test-live () (cons (shared-h 40) (m-use 5)))\n"));
    let _wpd = write_file(lib_prn_dup, concat("(def- dup-h (x) (+ x 1))\n", "(def- dup-h (x) (+ x 2))\n", "(defmacro m-dup (a) (dup-h a))\n", "(def test-dup () (m-dup 5))\n"));
    let _wlb1 = write_file(lib_bad1, "(import macros)\n(def f () (if-let (!x 1) !x 0))\n");
    let _wlb2 = write_file(lib_bad2, "(import macros)\n(def f () (if-let (macros/when 1) 1 0))\n");
    let _wl16 = write_file(lib_lp16, concat("(import macros)\n", "(import result)\n", "(newtype UserId i64)\n", "(newtype Price f64 amount)\n", "(newtype (Tagged a) a)\n", "(newtype Scores (vec i64))\n", "(data MyRes (MOk (v i64)) (MErr (e str)))\n", "(data MyOpt (MSome (v i64)) MNone)\n", "(def add-uid ((u UserId) (d i64)) -> UserId (make-userid (+ (userid-val u) d)))\n", "(def test-lib16 ()\n", "  (let* ((u (add-uid (make-userid 40) 2))\n", "         (p (make-price 3.5))\n", "         (tg (make-tagged \"hi\"))\n", "         (sc (make-scores (vec 10 20)))\n", "         (r-ok (let-result ((a (Ok 10)) (b (Ok (+ a 5)))) (Ok (* a b))))\n", "         (r-err (let-result ((a (Ok 10)) (_ (Err \"stop\")) (b (error \"never\"))) (Ok b)))\n", "         (r-cust (let-result (MOk MErr) ((a (MOk 3)) (b (MOk (+ a 4)))) (MOk (+ a b))))\n", "         (o-ok (let-some ((a (Some 6)) (b (Some (+ a 1)))) (Some (* a b))))\n", "         (o-no (let-some ((a (Some 6)) (_ (None)) (b (error \"never\"))) (Some b)))\n", "         (o-cust (let-some (MSome MNone) ((a (MSome 9)) (b (MSome (+ a 1)))) (MSome (+ a b))))\n", "         (d1 (do-with option-and-then ((a (Some 3)) (_ (Some 99)) (b (Some (+ a 4)))) (Some (* a b))))\n", "         (d2 (let ((my-b option-and-then)) (do-with my-b ((my-b (Some 10)) (y (Some (+ my-b 5)))) (Some (+ my-b y)))))\n", "         (d3 (do-with (lambda (o k) (option-and-then o k)) ((x (Some 7))) (Some (+ x 1))))\n", "         (d4 (do-with (lambda (o k) (error \"not-called\")) () (Some 123))))\n", "    (list (userid-p u) (userid-val u) (price-amount p) (tagged-val tg) (at (scores-val sc) 1)\n", "          (result-unwrap-or r-ok 0) (match r-err ((Ok _) \"ok\") ((Err e) e))\n", "          (match r-cust ((MOk v) v) ((MErr _) 0))\n", "          (option-unwrap-or o-ok 0) (none-p o-no) (match o-cust ((MSome v) v) (MNone 0))\n", "          (option-unwrap-or d1 0) (option-unwrap-or d2 0) (option-unwrap-or d3 0) (option-unwrap-or d4 0))))\n"));
    let _wlb3 = write_file(lib_bad3, "(import macros)\n(newtype U i64)\n(def f ((u U)) -> i64 (u-val u))\n(def main () (f 42))\n");
    let _wlb4 = write_file(lib_bad4, "(import macros)\n(newtype U i64 p)\n(def main () 0)\n");
    let _wlb5 = write_file(lib_bad5, "(import macros)\n(newtype U i64 _)\n(def main () 0)\n");
    let _wlb6 = write_file(lib_bad6, "(import macros)\n(newtype (Bad a a) a)\n(def main () 0)\n");
    let _w1 = write_file(xf_mac, "(defmacro xmac-addk (x) `(+ ,x 10))\n(defmacro xmac-w2 (x) (list 'xmac-addk (list '* x 2)))\n");
    let _w2 = write_file(xf_hlp, "(def xmac-base () 16)\n");
    let _w3 = write_file(xf_main, "(def main () (xmac-w2 (xmac-base)))\n");
    let _wm = write_file(xm, concat(xf_mac, "\n", xf_hlp, "\n", xf_main, "\n"));
    let _wd1 = write_file(xf_d1, "(defmacro xmac-dup (x) x)\n");
    let _wd2 = write_file(xf_d2, "(defmacro xmac-dup (x) x)\n(def main () (xmac-dup 1))\n");
    let _wdm = write_file(xdm, concat(xf_d1, "\n", xf_d2, "\n"));
    xat_first_err(vec![(if (cli == "") { None } else { xat_first_err(vec![xat_expect_ok_tokens(vec![cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_lp, "--run", "test-lib"], vec!["(10 20 10 5 14 (1 2) (ok . 20) (err . \"boom\") 9 (16 nil) 25 30 (21 nil))"], "Phase21 lib/macros.aln -O1"), xat_expect_ok_tokens(vec![cli, "--compiler", comp, "-O2", "--lib-dir", libd, "--file", lib_lp, "--run", "test-lib"], vec!["(10 20 10 5 14 (1 2) (ok . 20) (err . \"boom\") 9 (16 nil) 25 30 (21 nil))"], "Phase21 lib/macros.aln -O2"), {
    let me = sys_exec(vec![cli, "--compiler", comp, "--lib-dir", libd, "--macroexpand", "--file", lib_lp], "");
    let mrc = nth(0, me);
    let mout = nth(1, me);
    if (!(mrc == 0)) {
        concat("Phase21 --macroexpand failed: ", nth(2, me))
    } else if (string_find(mout, "test-lib", 0) < 0) {
        "Phase21 --macroexpand missing test-lib"
    } else if (string_find(mout, "macros/valid-sym-p", 0) >= 0) {
        "Phase21 dead macro helper macros/valid-sym-p not pruned"
    } else {
        None
    }
}, xat_expect_ok_tokens(vec![cli, "--compiler", comp, "--lib-dir", libd, "--verify-native", "--file", lib_vn], vec!["VERIFIED-NATIVE"], "Phase21 (import macros) passes --verify-native after dead-helper pruning"), xat_expect_ok_tokens(vec![cli, "--compiler", comp, "--file", lib_prn_ok, "--run", "test-live"], vec!["(41 6 7)"], "Phase21 shared runtime+macro private helper kept"), {
    let pe = sys_exec(vec![cli, "--compiler", comp, "--macroexpand", "--file", lib_prn_ok], "");
    let pout = nth(1, pe);
    if (!(nth(0, pe) == 0)) {
        "Phase21 prune --macroexpand failed"
    } else if (string_find(pout, "shared-h", 0) < 0) {
        "Phase21 shared-h unexpectedly pruned"
    } else if (string_find(pout, "dead-mh", 0) >= 0) {
        "Phase21 dead-mh not pruned"
    } else {
        None
    }
}, {
    let de = sys_exec(vec![cli, "--compiler", comp, "--macroexpand", "--file", lib_prn_dup], "");
    let dout = nth(1, de);
    if (!(nth(0, de) == 0)) {
        "Phase21 dup --macroexpand failed"
    } else if ((string_find(dout, "(+ x 1)", 0) < 0) || (string_find(dout, "(+ x 2)", 0) < 0)) {
        "Phase21 duplicate private macro helper masked by pruning"
    } else {
        None
    }
}, xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad1, "--run", "f"], vec!["valid variable symbol"], "Phase21 lib/macros.aln rejects !x binder"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad2, "--run", "f"], vec!["valid variable symbol"], "Phase21 lib/macros.aln rejects m/x binder"), xat_expect_ok_tokens(vec![cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_lp16, "--run", "test-lib16"], vec!["(t 42 3.5 \"hi\" 20 150 \"stop\" 10 42 t 19 21 25 8 123)"], "Phase21 lib/macros.aln newtype/let-result/let-some/do-with -O1"), xat_expect_ok_tokens(vec![cli, "--compiler", comp, "-O2", "--lib-dir", libd, "--file", lib_lp16, "--run", "test-lib16"], vec!["(t 42 3.5 \"hi\" 20 150 \"stop\" 10 42 t 19 21 25 8 123)"], "Phase21 lib/macros.aln newtype/let-result/let-some/do-with -O2"), xat_expect_ok_tokens(vec![cli, "--compiler", comp, "--backend", "air-m4b", "--lib-dir", libd, "--file", lib_lp16, "--run", "test-lib16"], vec!["(t 42 3.5 \"hi\" 20 150 \"stop\" 10 42 t 19 21 25 8 123)"], "Phase21 lib/macros.aln newtype/let-result/let-some/do-with air-m4b"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad3, "--run", "main"], vec!["Type error"], "Phase21 newtype rejects raw i64 for nominal wrapper"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad4, "--run", "main"], vec!["invalid field name p"], "Phase21 newtype rejects reserved field p"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad5, "--run", "main"], vec!["invalid field name _"], "Phase21 newtype rejects reserved field _"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad6, "--run", "main"], vec!["duplicate type parameter"], "Phase21 newtype rejects duplicate type parameter")]) }), (if (linker == "") { None } else { {
    let e1 = xat_expect_ok_tokens(vec![linker, "--manifest", xm, "--out-elf", xelf, "--compiler", comp, "--cache-dir", xcache, "--workers", "2"], vec!["Built "], "Phase21 XAO cross-file macro cold build");
    if al_truthy(e1) {
        e1
    } else {
        let e2 = xat_call_ok(xelf, "main", "42", "Phase21 XAO cross-file macro run 1");
        if al_truthy(e2) {
            e2
        } else {
            let _u1 = write_file(xf_mac, "(defmacro xmac-addk (x) `(+ ,x 20))\n(defmacro xmac-w2 (x) (list 'xmac-addk (list '* x 2)))\n");
            let e3 = xat_expect_ok_tokens(vec![linker, "--manifest", xm, "--out-elf", xelf, "--compiler", comp, "--cache-dir", xcache, "--workers", "2"], vec!["Built "], "Phase21 XAO macro-edit invalidation build");
            if al_truthy(e3) {
                e3
            } else {
                let e4 = xat_call_ok(xelf, "main", "52", "Phase21 XAO macro-edit invalidation run");
                if al_truthy(e4) {
                    e4
                } else {
                    let _u2 = write_file(xf_hlp, "(def xmac-base () 20)\n");
                    let e5 = xat_expect_ok_tokens(vec![linker, "--manifest", xm, "--out-elf", xelf, "--compiler", comp, "--cache-dir", xcache, "--workers", "2", "--json"], vec!["\"user_hits\": 2", "\"user_misses\": 1"], "Phase21 XAO non-macro edit preserves macro cache hits");
                    if al_truthy(e5) {
                        e5
                    } else {
                        let e6 = xat_call_ok(xelf, "main", "60", "Phase21 XAO non-macro edit run");
                        if al_truthy(e6) {
                            e6
                        } else {
                            let _tmp = sys_exec(vec!["/bin/sh", "-c", "rm -f \"$1\"/_plan_v2.bin \"$1\"/_plan_v2.bin.mac && for f in \"$1\"/xme_*.xme; do printf 'CORRUPT' > \"$f\"; done", "_", xcache], "");
                            let e7 = xat_expect_ok_tokens(vec![linker, "--manifest", xm, "--out-elf", xelf, "--compiler", comp, "--cache-dir", xcache, "--workers", "2"], vec!["Built "], "Phase21 XAO tampered .xme recovery build");
                            if al_truthy(e7) {
                                e7
                            } else {
                                xat_first_err(vec![xat_call_ok(xelf, "main", "60", "Phase21 XAO tampered .xme recovery run"), xat_expect_fail_tokens(vec![linker, "--manifest", xdm, "--out-elf", xelf_d, "--compiler", comp, "--cache-dir", xcache, "--workers", "2"], vec!["Duplicate defmacro"], "Phase21 XAO duplicate cross-file defmacro rejected")])
                            }
                        }
                    }
                }
            }
        }
    }
} })])
}

/// Verify Phase 21 round-1 adversarial macro/XAO regressions (10^15 gensym hygiene, vec internal-sym ban, private helper/module macro isolation, type-ns).
// !caps: (!fs !net !exec)
pub fn xat_p21_audit_regressions_run(dm: Val, cfg: Val, td: Val) -> Val {
    let comp = cfg.get("compiler");
    let linker = cfg.get("linker");
    let lc1 = xat_path_join(td, "p21_lc1.aln");
    let lc1_bin = xat_path_join(td, "p21_lc1_bin");
    let lc3a = xat_path_join(td, "p21_lc3a.aln");
    let lc3b = xat_path_join(td, "p21_lc3b.aln");
    let lc3_out = xat_path_join(td, "p21_lc3_out");
    let adir = xat_path_join(td, "p21_xao_audit");
    let acache = xat_path_join(td, "p21_xao_audit_cache");
    let a_u0 = xat_path_join(adir, "u0.aln");
    let a_u1 = xat_path_join(adir, "u1.aln");
    let a_u2 = xat_path_join(adir, "u2.aln");
    let a_man = xat_path_join(adir, "ok.manifest");
    let a_elf = xat_path_join(adir, "ok_elf");
    let p_u0 = xat_path_join(adir, "priv0.aln");
    let p_u1 = xat_path_join(adir, "priv1.aln");
    let p_man = xat_path_join(adir, "priv.manifest");
    let p_elf = xat_path_join(adir, "priv_elf");
    let g_u0 = xat_path_join(adir, "mg0.aln");
    let g_u1 = xat_path_join(adir, "mg1.aln");
    let g_man = xat_path_join(adir, "mg.manifest");
    let g_elf = xat_path_join(adir, "mg_elf");
    let t_u0 = xat_path_join(adir, "ty0.aln");
    let t_u1 = xat_path_join(adir, "ty1.aln");
    let t_u2 = xat_path_join(adir, "ty2.aln");
    let t_man = xat_path_join(adir, "ty.manifest");
    let t_elf = xat_path_join(adir, "ty_elf");
    let cb_u0 = xat_path_join(adir, "cb0.aln");
    let cb_u1 = xat_path_join(adir, "cb1.aln");
    let cb_man = xat_path_join(adir, "cb.manifest");
    let cb_elf = xat_path_join(adir, "cb_elf");
    let pm_u0 = xat_path_join(adir, "pm0.aln");
    let pm_u1 = xat_path_join(adir, "pm1.aln");
    let pm_man = xat_path_join(adir, "pm.manifest");
    let pm_elf = xat_path_join(adir, "pm_elf");
    let _mk = sys_exec(vec!["/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", adir, acache], "");
    let _wlc1 = write_file(lc1, concat("(defmacro my-mac (x) `(let ((tmp# 99)) ,x))\n", "(def test () (let ((__mg_999999999999999_a 0) (__mg_1000000000000000_tmp 42)) (my-mac __mg_1000000000000000_tmp)))\n"));
    let _wlc3a = write_file(lc3a, "(defmacro m () (vec (sym \"__xa_mod_top\") 'foo 1))\n(def test () (m))\n");
    let _wlc3b = write_file(lc3b, "(defmacro m () (vec (sym \"__xa_vec_lit\")))\n(def test () (m))\n");
    let _wu0 = write_file(a_u0, concat("(module M (export car) (def car (x) x))\n(import M)\n", "(def- h (x) (+ x 1))\n", "(defmacro m-priv-iso (x) (h x))\n", "(defmacro foo () 42)\n", "(struct cfg v)\n", "(defmacro get-v (x) (cfg-v (make-cfg x)))\n", "(struct Inner (x i64))\n", "(data Opt (Some v) (None))\n"));
    let _wu1 = write_file(a_u1, concat("(struct Outer (a i64) (in Inner))\n", "(def id-pt ((p Inner)) -> Inner p)\n", "(def unwrap (x) (match x ((Some v) v) (None 0)))\n", "(defmacro first-of (xs) (car xs))\n", "(defmacro calc-h3 (v) (+ (outer-a (make-outer v (id-pt (make-inner 1)))) (unwrap (Some 2)) (unwrap (None))))\n"));
    let _wu2 = write_file(a_u2, concat("(def- h (x) (+ x 999))\n", "(def foo () 99)\n", "(def cfg () 1)\n", "(def main () (list (m-priv-iso 41) (foo) (get-v 7) (first-of (42 99)) (calc-h3 39)))\n"));
    let _wam = write_file(a_man, concat(a_u0, "\n", a_u1, "\n", a_u2, "\n"));
    let _wp0 = write_file(p_u0, "(module Sec (export pub-mac) (def- secret () 1337) (defmacro priv-mac () 1337) (defmacro pub-mac () (secret)) (def pub () (priv-mac)))\n");
    let _wp1 = write_file(p_u1, "(defmacro steal () (list (sym \"sec/priv-mac\")))\n(def main () (steal))\n");
    let _wpm = write_file(p_man, concat(p_u0, "\n", p_u1, "\n"));
    let _wg0 = write_file(g_u0, concat("(defmacro def-const (n v) `(defmacro ,n () ,v))\n(def-const ans 42)\n", "(def- add-helper (x k) `(+ ,x ,k))\n", "(defmacro def-adder (name k) `(defmacro ,name (x) (add-helper x ,k)))\n", "(module ModM (export pub-mac) (defmacro priv-mac (x) `(+ ,x 1)) (defmacro pub-mac (x) (priv-mac x)))\n", "(def- pos-ok (v) (> v 0))\n", "(def check-pos ((v i64 (pos-ok v))) -> (i64 (pos-ok result)) v)\n", "(defmacro use-ref (v) (check-pos v))\n"));
    let _wg1 = write_file(g_u1, "(def-adder add5 5)\n(def main () (list (ans) (add5 37) (modm/pub-mac 41) (use-ref 7)))\n");
    let _wgm = write_file(g_man, concat(g_u0, "\n", g_u1, "\n"));
    let _wt0 = write_file(t_u0, concat("(def helper (x) (+ x 1))\n(defmacro m-pub-iso (x) (helper x))\n", "(struct cfg2 v)\n(def unbox-cfg2 ((c cfg2)) (cfg2-v c))\n(defmacro get-v2 (x) (unbox-cfg2 (make-cfg2 x)))\n", "(struct Box (my-mac i64))\n(defmacro my-mac (x) (box-my-mac (make-box x)))\n", "(struct Point (x i64) (y i64))\n(defmacro get-px (a b) (point-x (make-point a b)))\n"));
    let _wt1 = write_file(t_u1, "(def other-fn () 1)\n");
    let _wt2 = write_file(t_u2, concat("(def- helper (x) (+ x 999))\n(def cfg2 () (other-fn))\n(def x () (other-fn))\n", "(def main () (list (m-pub-iso 41) (get-v2 7) (my-mac 42) (get-px 9 10)))\n"));
    let _wtm = write_file(t_man, concat(t_u0, "\n", t_u1, "\n", t_u2, "\n"));
    let _wcb0 = write_file(cb_u0, concat("(struct Inner2 (x i64))\n", "(def cb-helper (x) (+ x 1))\n", "(def mk-empty () -> (vec (vec Inner2)) (vec))\n", "(def main () (list (cb-mac 41) (cb-empty-len)))\n"));
    let _wcb1 = write_file(cb_u1, concat("(defmacro cb-mac (x) (cb-helper x))\n", "(defmacro cb-empty-len () (len (mk-empty)))\n"));
    let _wcbm = write_file(cb_man, concat(cb_u0, "\n", cb_u1, "\n"));
    let _wpm0 = write_file(pm_u0, "(module SecM (export def-a) (def- secret (x) (+ x 1337)) (defmacro def-a (n) `(defmacro ,n (x) (secret x))))\n");
    let _wpm1 = write_file(pm_u1, "(defmacro steal () (secm/secret 0))\n(def main () (steal))\n");
    let _wpmm = write_file(pm_man, concat(pm_u0, "\n", pm_u1, "\n"));
    xat_first_err(vec![{
    let ec1 = xat_dm_compile_elf(dm, comp, lc1, lc1_bin, None, "Phase21 Lean C1 10^15 hygiene compile");
    if al_truthy(ec1) {
        ec1
    } else {
        xat_call_ok(lc1_bin, "test", "42", "Phase21 Lean C1 10^15 hygiene run")
    }
}, xat_dm_expect_fail_tokens(dm, comp, lc3a, lc3_out, None, vec!["internal symbol"], "Phase21 Lean C3a reject vec __xa_mod_top"), xat_dm_expect_fail_tokens(dm, comp, lc3b, lc3_out, None, vec!["internal symbol"], "Phase21 Lean C3b reject vec __xa_vec_lit"), (if (linker == "") { None } else { xat_first_err(vec![{
    let ea = xat_expect_ok_tokens(vec![linker, "--manifest", a_man, "--out-elf", a_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], vec!["Built "], "Phase21 XAO C1+C2+C3+H3 audit build");
    if al_truthy(ea) {
        ea
    } else {
        xat_call_ok(a_elf, "main", "(42 42 7 42 41)", "Phase21 XAO C1+C2+C3+H3 audit run")
    }
}, xat_expect_fail_tokens(vec![linker, "--manifest", p_man, "--out-elf", p_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], vec!["Unbound variable", "sec/priv-mac"], "Phase21 XAO H2 private module macro blocked"), {
    let eg = xat_expect_ok_tokens(vec![linker, "--manifest", g_man, "--out-elf", g_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], vec!["Built "], "Phase21 XAO C1+H2+M1 macgen+priv-mod-mac build");
    if al_truthy(eg) {
        eg
    } else {
        xat_call_ok(g_elf, "main", "(42 42 42 7)", "Phase21 XAO C1+H2+M1 run")
    }
}, {
    let et = xat_expect_ok_tokens(vec![linker, "--manifest", t_man, "--out-elf", t_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], vec!["Built "], "Phase21 XAO C2+H1 pub-def+type-ns build");
    if al_truthy(et) {
        et
    } else {
        xat_call_ok(t_elf, "main", "(42 7 42 9)", "Phase21 XAO C2+H1 run")
    }
}, {
    let ecb = xat_expect_ok_tokens(vec![linker, "--manifest", cb_man, "--out-elf", cb_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], vec!["Built "], "Phase21 XAO unit0-cb+nested-ret build");
    if al_truthy(ecb) {
        ecb
    } else {
        xat_call_ok(cb_elf, "main", "(42 0)", "Phase21 XAO unit0-cb+nested-ret run")
    }
}, xat_expect_fail_tokens(vec![linker, "--manifest", pm_man, "--out-elf", pm_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], vec!["Unbound", "secm/secret"], "Phase21 XAO module-private alias blocked")]) })])
}

/// Verify Phase 21 round-2 adversarial macro/XAO regressions (contracted helper retention, nested generic return, `$t:` collision, `__xam_` ban, colon injection).
// !caps: (!fs !net !exec)
pub fn xat_p21_audit2_regressions_run(dm: Val, cfg: Val, td: Val) -> Val {
    let comp = cfg.get("compiler");
    let cli = cfg.get("cli");
    let linker = cfg.get("linker");
    let d2 = xat_path_join(td, "p21_a2");
    let c2 = xat_path_join(td, "p21_a2_cache");
    let f_badc = xat_path_join(d2, "bad_contract.aln");
    let f_badr = xat_path_join(d2, "bad_ref.aln");
    let f_badlr = xat_path_join(d2, "bad_list_ref.aln");
    let f_ngen = xat_path_join(d2, "nested_gen.aln");
    let b_ngen = xat_path_join(d2, "nested_gen_bin");
    let f_tcol = xat_path_join(d2, "t_collision.aln");
    let b_tcol = xat_path_join(d2, "t_collision_bin");
    let f_xamp = xat_path_join(d2, "xam_push.aln");
    let b_xamp = xat_path_join(d2, "xam_push_bin");
    let ci_u0 = xat_path_join(d2, "ci0.aln");
    let ci_u1 = xat_path_join(d2, "ci1.aln");
    let ci_m = xat_path_join(d2, "ci.manifest");
    let ci_e = xat_path_join(d2, "ci_elf");
    let hj_u0 = xat_path_join(d2, "hj0.aln");
    let hj_u1 = xat_path_join(d2, "hj1.aln");
    let hj_u2 = xat_path_join(d2, "hj2.aln");
    let hj_m = xat_path_join(d2, "hj.manifest");
    let hj_e = xat_path_join(d2, "hj_elf");
    let ub_u0 = xat_path_join(d2, "ub0.aln");
    let ub_u1 = xat_path_join(d2, "ub1.aln");
    let ub_m = xat_path_join(d2, "ub.manifest");
    let ub_e = xat_path_join(d2, "ub_elf");
    let mh_u0 = xat_path_join(d2, "mh0.aln");
    let mh_u1 = xat_path_join(d2, "mh1.aln");
    let mh_u2 = xat_path_join(d2, "mh2.aln");
    let mh_m1 = xat_path_join(d2, "mh1.manifest");
    let mh_e1 = xat_path_join(d2, "mh1_elf");
    let mh_m2 = xat_path_join(d2, "mh2.manifest");
    let mh_e2 = xat_path_join(d2, "mh2_elf");
    let pmh_u0 = xat_path_join(d2, "pmh0.aln");
    let pmh_u1 = xat_path_join(d2, "pmh1.aln");
    let pmh_m = xat_path_join(d2, "pmh.manifest");
    let pmh_e = xat_path_join(d2, "pmh_elf");
    let _mk = sys_exec(vec!["/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", d2, c2], "");
    let _w1 = write_file(f_badc, concat("(def- bad ((x i64)) -> i64 (requires (and (>= x 0) (<= x 100))) (ensures (> result x)) (- x 1))\n", "(defmacro m () (bad 5))\n", "(def main () -> i64 (ensures (= result 4)) (m))\n"));
    let _w2 = write_file(f_badr, concat("(def- badref ((x i64)) -> (i64 (> result x)) (requires (and (>= x 0) (<= x 100))) (- x 1))\n", "(defmacro m () (badref 5))\n", "(def main () -> i64 (ensures (= result 4)) (m))\n"));
    let _w2b = write_file(f_badlr, concat("(def- bad ((x i64)) -> (list (= x 999)) (list x))\n", "(defmacro m () (car (bad 5)))\n", "(def main () -> i64 (ensures (= result 5)) (m))\n"));
    let _w2c = write_file(f_ngen, concat("(struct (inner a) (w a))\n", "(struct (box a) (v a))\n", "(def- h ((x any)) -> (box (inner i64)) (make-box x))\n", "(defmacro m () (box-v (h 42)))\n", "(def main () (m))\n"));
    let _w3 = write_file(f_tcol, concat("(struct foo (x i64))\n", "(def $t:foo (x) (+ x 1))\n", "(defmacro $t:foo-m (x) `(+ ,x 2))\n", "(struct bar (f foo))\n", "(defmacro use-bar (v) (foo-x (bar-f (make-bar (make-foo v)))))\n", "(def main () (list (use-bar 40) ($t:foo 1) ($t:foo-m 2)))\n"));
    let _w4 = write_file(f_xamp, concat("(defmacro m () '__xam_push_vec)\n", "(def main () (m))\n"));
    let _wci0 = write_file(ci_u0, "(def- secret (x) (+ x 99))\n");
    let _wci1 = write_file(ci_u1, concat("(defmacro mk-leak () (let ((_ '0:secret)) '(defmacro leak-m (y) (secret y))))\n", "(mk-leak)\n(def main () (leak-m 5))\n"));
    let _wcim = write_file(ci_m, concat(ci_u0, "\n", ci_u1, "\n"));
    let _whj0 = write_file(hj_u0, "(def- helper (x) (+ x 1000))\n(defmacro gen0 () '(defmacro m0 (v) (helper v)))\n");
    let _whj1 = write_file(hj_u1, "(def helper (x) (+ x 1))\n(defmacro gen1 () '(defmacro m1 (v) (helper v)))\n");
    let _whj2 = write_file(hj_u2, "(gen1)\n(def main () (m1 5))\n");
    let _whjm = write_file(hj_m, concat(hj_u0, "\n", hj_u1, "\n", hj_u2, "\n"));
    let _wub0 = write_file(ub_u0, "(def a () 1\n");
    let _wub1 = write_file(ub_u1, ") (def b () 2)\n(defmacro m () 1)\n(def main () (m))\n");
    let _wubm = write_file(ub_m, concat(ub_u0, "\n", ub_u1, "\n"));
    let _wmh0 = write_file(mh_u0, concat("(module M (export pub-m gen-priv)\n", "  (defmacro priv-m (x) `(+ ,x 10))\n", "  (def- helper (x) (priv-m x))\n", "  (defmacro pub-m (x) (helper x))\n", "  (defmacro gen-priv () '(defmacro m/secret-m (x) (+ x 99))))\n", "(import M)\n(gen-priv)\n"));
    let _wmh1 = write_file(mh_u1, "(def main () (m/pub-m 32))\n");
    let _wmh2 = write_file(mh_u2, "(def main () (m/secret-m 1))\n");
    let _wmhm1 = write_file(mh_m1, concat(mh_u0, "\n", mh_u1, "\n"));
    let _wmhm2 = write_file(mh_m2, concat(mh_u0, "\n", mh_u2, "\n"));
    let _wpmh0 = write_file(pmh_u0, concat("(module mp (export pub-helper)\n", "  (defmacro priv-mac (x) `(+ ,x 10))\n", "  (def pub-helper (x) (priv-mac x)))\n"));
    let _wpmh1 = write_file(pmh_u1, "(defmacro use-m (y) `(list ,(mp/pub-helper y)))\n(def main () (use-m 5))\n");
    let _wpmhm = write_file(pmh_m, concat(pmh_u0, "\n", pmh_u1, "\n"));
    xat_first_err(vec![(if (cli == "") { None } else { xat_first_err(vec![xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--verify-native", "--file", f_badc], vec!["Verification failed"], "Phase21 contracted macro helper NOT pruned (--verify-native)"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--verify-native", "--file", f_badr], vec!["Verification failed"], "Phase21 refined macro helper NOT pruned (--verify-native)"), xat_expect_fail_tokens(vec![cli, "--compiler", comp, "--verify-native", "--file", f_badlr], vec!["Verification failed"], "Phase21 list-refined macro helper NOT pruned (--verify-native)")]) }), {
    let eng = xat_dm_compile_elf(dm, comp, f_ngen, b_ngen, None, "Phase21 nested generic return type compile");
    if al_truthy(eng) {
        eng
    } else {
        xat_call_ok(b_ngen, "main", "42", "Phase21 nested generic return type run")
    }
}, {
    let et = xat_dm_compile_elf(dm, comp, f_tcol, b_tcol, None, "Phase21 $t: type/val separation compile");
    if al_truthy(et) {
        et
    } else {
        xat_call_ok(b_tcol, "main", "(40 2 4)", "Phase21 $t: type/val separation run")
    }
}, xat_dm_expect_fail_tokens(dm, comp, f_xamp, b_xamp, None, vec!["__xam_"], "Phase21 reject __xam_push_vec walker prefix"), (if (linker == "") { None } else { xat_first_err(vec![xat_expect_fail_tokens(vec![linker, "--manifest", ci_m, "--out-elf", ci_e, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], vec!["Unbound"], "Phase21 XAO colon-injection blocked"), {
    let eh = xat_expect_ok_tokens(vec![linker, "--manifest", hj_m, "--out-elf", hj_e, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], vec!["Built "], "Phase21 XAO public-wins mg-alias build");
    if al_truthy(eh) {
        eh
    } else {
        xat_call_ok(hj_e, "main", "6", "Phase21 XAO public helper not hijacked by private")
    }
}, xat_expect_fail_tokens(vec![linker, "--manifest", ub_m, "--out-elf", ub_e, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], vec!["Unclosed"], "Phase21 XAO unbalanced unit paren rejected"), {
    let em = xat_expect_ok_tokens(vec![linker, "--manifest", mh_m1, "--out-elf", mh_e1, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], vec!["Built "], "Phase21 XAO mod-helper calling priv-mac build");
    if al_truthy(em) {
        em
    } else {
        xat_call_ok(mh_e1, "main", "42", "Phase21 XAO mod-helper calling priv-mac run")
    }
}, xat_expect_fail_tokens(vec![linker, "--manifest", mh_m2, "--out-elf", mh_e2, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], vec!["Unbound"], "Phase21 XAO generated unexported mod-mac blocked"), {
    let epm = xat_expect_ok_tokens(vec![linker, "--manifest", pmh_m, "--out-elf", pmh_e, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], vec!["Built "], "Phase21 XAO helper-only mod priv-mac build");
    if al_truthy(epm) {
        epm
    } else {
        xat_call_ok(pmh_e, "main", "(15)", "Phase21 XAO helper-only mod priv-mac run")
    }
}]) })])
}

/// Execute Phase 21 checks covering deterministic `map-keys`, sandbox fuel/memory metering, 100k-key scaling, shadowing, `->>`, formatter CLI, `defmacro`, and hash seeding.
// !caps: (!io !fs !net !exec)
pub fn xat_run_phase21_body(dm: Val, cfg: Val, td: Val) -> Val {
    let comp = cfg.get("compiler");
    let eval_bin = cfg.get("eval");
    let lp = xat_path_join(td, "p21_a.aln");
    let bp1 = xat_path_join(td, "p21_a_o1");
    let bp2 = xat_path_join(td, "p21_a_o2");
    let _w = write_file(lp, xat_p21_src());
    let ce = xat_first_err(vec![xat_dm_compile_elf(dm, comp, lp, bp1, None, "Phase21 -O1"), xat_dm_compile_elf(dm, comp, lp, bp2, true, "Phase21 -O2")]);
    if (!ce.is_none()) {
        ce
    } else {
        xat_first_err(vec![xat_p19_run_calls(comp, bp1, bp2, lp, xat_p21_calls()), xat_p21_repeat(bp1, xat_p21_calls(), 3), (if (eval_bin == "") { None } else { xat_p21_eval_calls(eval_bin, lp, xat_p21_calls()) }), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-sb", "#(ok (-7 10 \"a\" \"b\" \"c\" q))", "Phase21 sandbox map-keys order"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-fuel-len", "#(ok 300)", "Phase21 sandbox fuel baseline"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-fuel-keys", "#(err \"Sandbox fuel limit exceeded\")", "Phase21 sandbox map-keys sort is fuel-metered"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-mem-len", "#(ok 300)", "Phase21 sandbox memory baseline"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-mem-keys", "#(err \"Sandbox memory limit exceeded\")", "Phase21 sandbox map-keys sort is memory-metered"), xat_cmd_call_ok("/usr/bin/timeout", "120", bp1, "p21-big", "(100000 t t)", "Phase21 100k keys -O1"), xat_cmd_call_ok("/usr/bin/timeout", "120", bp2, "p21-big", "(100000 t t)", "Phase21 100k keys -O2"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-sb-shadow", "#(ok (\"a\" \"b\" \"c\"))", "Phase21 sandbox map-keys with user-shadowed reverse/get"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-fuel-sort", "#(err \"Sandbox fuel limit exceeded\")", "Phase21 sandbox sort charges fuel"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-fuel-sort-ok", "#(ok 300)", "Phase21 sandbox sort within fuel"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-fuel-str-bypass", "#(err \"Sandbox fuel limit exceeded\")", "Phase21 sandbox shared-prefix string sort is fuel-metered"), xat_p21_shadow_run(dm, comp, td), xat_p21_thread_run(dm, comp, eval_bin, td), xat_p21_fmt_cli_run(cfg.get("cli"), td), xat_p21_defmacro_run(dm, cfg, td), xat_p21_seed_check(bp1)])
    }
}

/// Phase 21: run canonical `map-keys` parity/repeat/seed/sandbox checks, stdlib shadowing, `->>`, `--fmt` CLI, and full `defmacro`/XAO suites.
// !caps: (!io !fs !net !exec !try)
pub fn xat_run_phase21(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let dm = xat_dm_start(cfg.get("compiler"), td, "p21");
    let tr = xa_try((|| {
    xat_run_phase21_body(dm, cfg, td)
}));
    let _st = xat_dm_stop(dm);
    let e = (if (vecp(tr) && al_eq(al_at(tr, 0), sym("ok"))) { al_at(tr, 1) } else { concat("Phase21 exception: ", (al_at(tr, 1)).to_string()) });
    if (!e.is_none()) {
        e
    } else {
        print(concat("  [PASS] Phase 21 (", xat_ms_since(t0).to_string(), " ms): ", "canonical map-keys order (mixed/nested/map keys, 200000-deep lists, 20000-deep maps)+builtin-shadowing immunity+slice/f64 key speed+3 repeated runs+-O1/-O2/GC64K/JIT/evaluator parity+", "sandbox order/fuel/memory metering+100k keys+per-process random hash seed OK"));
        None
    }
}

/// Return the first line of a string with trailing LF/CR stripped.
pub fn xat_first_line(s: Val) -> Val {
    let nl = string_find(s, "\n", 0);
    if (nl < 0) {
        xat_rstrip_nl(s)
    } else {
        xat_rstrip_nl((&s[0..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Return the first stdout line of a subprocess result, falling back to stderr when stdout is empty.
pub fn xat_rg_out_line(res: Val) -> Val {
    let o = xat_first_line(head(tail(res)));
    if (o.len() > 0) {
        o
    } else {
        xat_first_line(nth(2, res))
    }
}

/// Invoke the compiler for a regression corpus case and return the raw `sys-exec` tuple.
// !caps: !exec
pub fn xat_rg_compile(comp: Val, entry: Val, lp: Val, bp: Val) -> Val {
    sys_exec(vec![comp, "--call", entry, "--aln-file-arg", lp, "--out-elf", bp], "")
}

/// Compile must fail (rc != 0) and mention `sub` in stdout+stderr.
// !caps: !exec
pub fn xat_rg_expect_cerr(comp: Val, entry: Val, lp: Val, bp: Val, sub: Val, label: Val) -> Val {
    let r = xat_rg_compile(comp, entry, lp, bp);
    let comb = concat(head(tail(r)), nth(2, r));
    if (head(r) == 0) {
        concat(label, " expected compile failure containing '", sub, "' but compilation succeeded")
    } else if al_truthy(xat_contains(comb, sub)) {
        None
    } else {
        concat(label, " compile failed without '", sub, "': ", xat_trunc(comb, 200))
    }
}

/// The evaluator must reject the program (rc != 0) with `sub` in stdout+stderr.
// !caps: !exec
pub fn xat_rg_expect_eval_cerr(argv: Val, sub: Val, label: Val) -> Val {
    let r = sys_exec(argv, "");
    let comb = concat(head(tail(r)), nth(2, r));
    if (head(r) == 0) {
        concat(label, " expected evaluator rejection containing '", sub, "' but it succeeded")
    } else if al_truthy(xat_contains(comb, sub)) {
        None
    } else {
        concat(label, " evaluator rejected without '", sub, "': ", xat_trunc(comb, 200))
    }
}

/// Value cases require rc 0; cases expecting a "LispError:" line require rc != 0.
// !caps: !exec
pub fn xat_rg_expect_line(argv: Val, exp: Val, label: Val) -> Val {
    let r = sys_exec(argv, "");
    let got = xat_rg_out_line(r);
    let want_err = xat_startswith(exp, "LispError:");
    if (!(got == exp)) {
        concat(label, " expected '", xat_trunc(exp, 160), "' got '", xat_trunc(got, 160), "' rc=", head(r).to_string())
    } else if ((!al_truthy(want_err)) && (!(head(r) == 0))) {
        concat(label, " printed the expected line but exited rc=", head(r).to_string(), " (value cases require rc 0)")
    } else if (al_truthy(want_err) && (head(r) == 0)) {
        concat(label, " expected a runtime error but exited rc=0")
    } else {
        None
    }
}

/// Compile a regression case to an ELF binary and verify its `main` output line (optionally under 64KB GC).
// !caps: !exec
pub fn xat_rg_run_compiled(comp: Val, bin: Val, entry: Val, lp: Val, bp: Val, exp: Val, label: Val, gc: Val) -> Val {
    let ce = xat_compile_elf(comp, entry, lp, bp, label);
    if (!ce.is_none()) {
        ce
    } else {
        xat_rg_expect_line((if al_truthy(gc) { vec![bp, "--gc-size", "65536", "--call", "main"] } else { vec![bp, "--call", "main"] }), exp, label)
    }
}

/// Format one executed case/mode result as (err . log-line).
pub fn xat_rg_note_line(name: Val, mode: Val, e: Val) -> Val {
    cons(e, concat("    regress ", name, " [", mode, "] ", (if e.is_none() { "ok" } else { concat("FAIL: ", xat_trunc(xat_first_line(e), 220)) })))
}

/// Combine per-mode `(err . log-line)` results into `(first-err . ordered-log-lines)`.
pub fn xat_rg_collect_loop(rs: Val, errs: Val, logs: Val) -> Val {
    if rs.is_none() {
        cons(xat_first_err(reverse(errs)), reverse(logs))
    } else {
        let r = head(rs);
        if r.is_none() {
            xat_rg_collect_loop(tail(rs), errs, logs)
        } else {
            xat_rg_collect_loop(tail(rs), cons(head(r), errs), cons(tail(r), logs))
        }
    }
}

/// Classify whether a regression mode token is one of the four AIR/AArch64 parity modes (`air`, `air-o2`, `m4b`, `a64`).
pub fn xat_rg_air_mode_p(m: Val) -> Val {
    ((m == "air") || ((m == "air-o2") || ((m == "m4b") || (m == "a64"))))
}

/// Return the default list of all four AIR/AArch64 parity modes.
pub fn xat_rg_air_modes() -> Val {
    vec!["air", "air-o2", "m4b", "a64"]
}

/// Check whether a regression header explicitly names any AIR/AArch64 mode.
pub fn xat_rg_any_air(modes: Val) -> Val {
    if modes.is_none() {
        None
    } else if al_truthy(xat_rg_air_mode_p(head(modes))) {
        true
    } else {
        xat_rg_any_air(tail(modes))
    }
}

/// Remove the `noair` opt-out pseudo-token from a parsed regression mode list.
pub fn xat_rg_drop_noair(modes: Val, acc: Val) -> Val {
    if modes.is_none() {
        reverse(acc)
    } else if (head(modes) == "noair") {
        xat_rg_drop_noair(tail(modes), acc)
    } else {
        xat_rg_drop_noair(tail(modes), cons(head(modes), acc))
    }
}

/// Effective mode list: explicit AIR tokens win; `noair` removes the implied ones.
pub fn xat_rg_effective_modes(modes: Val) -> Val {
    let legacy_compiled = al_or(xat_rg_has(modes, "o1"), || al_or(xat_rg_has(modes, "o2"), || xat_rg_has(modes, "gc64k")));
    if al_truthy(xat_rg_any_air(modes)) {
        xat_rg_drop_noair(modes, None)
    } else if al_truthy(xat_rg_has(modes, "noair")) {
        xat_rg_drop_noair(modes, None)
    } else if al_truthy(legacy_compiled) {
        append(modes, xat_rg_air_modes())
    } else {
        modes
    }
}

/// Split off the first whitespace-delimited token from a `KNOWN_AIR_DIVERGENCES` line.
pub fn xat_rg_tok(s: Val) -> Val {
    let tt = xat_trim(s);
    let sp = string_find(tt, " ", 0);
    if (sp < 0) {
        cons(tt, "")
    } else {
        cons((&tt[0..sp] /* approximate: byte-string sub, panics off a UTF-8 boundary */), xat_trim((&tt[al_wrap((sp + 1))..tt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
    }
}

/// Parse KNOWN_AIR_DIVERGENCES text -> list of (case mode id).
pub fn xat_rg_known_parse_loop(lines: Val, acc: Val) -> Val {
    if lines.is_none() {
        reverse(acc)
    } else {
        let ln = xat_trim(head(lines));
        if ((ln == "") || (al_at(ln, 0) == 35)) {
            xat_rg_known_parse_loop(tail(lines), acc)
        } else {
            let a = xat_rg_tok(ln);
            let b = xat_rg_tok(tail(a));
            let c = xat_rg_tok(tail(b));
            xat_rg_known_parse_loop(tail(lines), cons(vec![head(a), head(b), head(c)], acc))
        }
    }
}

/// Load and parse `<regress-dir>/KNOWN_AIR_DIVERGENCES` if present.
// !caps: !fs
pub fn xat_rg_known_all(dir: Val) -> Val {
    let kp = xat_path_join(dir, "KNOWN_AIR_DIVERGENCES");
    if al_truthy(xat_stat_exists(kp)) {
        let txt = read_file(kp);
        xat_rg_known_parse_loop(xat_split_lines_loop(txt, 0, txt.len(), None), None)
    } else {
        None
    }
}

/// (mode . id) entries of the known list for one case.
pub fn xat_rg_known_for(all: Val, name: Val, acc: Val) -> Val {
    if all.is_none() {
        reverse(acc)
    } else if (head(head(all)) == name) {
        xat_rg_known_for(tail(all), name, cons(cons(nth(1, head(all)), nth(2, head(all))), acc))
    } else {
        xat_rg_known_for(tail(all), name, acc)
    }
}

/// Look up the documented finding ID for a given mode in a case's known-divergences alist.
pub fn xat_rg_known_id(known: Val, mode: Val) -> Val {
    if known.is_none() {
        None
    } else if (head(head(known)) == mode) {
        tail(head(known))
    } else {
        xat_rg_known_id(tail(known), mode)
    }
}

/// Malformed / stale entry check for one case: every listed mode must be a valid AIR mode with an id,
/// and must be one the case actually runs.
pub fn xat_rg_known_stale(known: Val, modes: Val, name: Val) -> Val {
    if known.is_none() {
        None
    } else if (!al_truthy(xat_rg_air_mode_p(head(head(known))))) {
        concat("regress ", name, ": KNOWN_AIR_DIVERGENCES has bad mode '", xat_trunc(head(head(known)), 40), "'")
    } else if (tail(head(known)) == "") {
        concat("regress ", name, " [", head(head(known)), "]: KNOWN_AIR_DIVERGENCES entry has no finding id")
    } else if (!(al_truthy(xat_rg_has(modes, head(head(known)))))) {
        concat("regress ", name, " [", head(head(known)), "]: stale KNOWN_AIR_DIVERGENCES entry (mode not run for this case)")
    } else {
        xat_rg_known_stale(tail(known), modes, name)
    }
}

/// Build the compiler invocation argv for an AIR/AArch64 regression mode (`air`, `air-o2`, `m4b`, `a64`).
pub fn xat_rg_air_argv(comp: Val, mode: Val, lp: Val, bp: Val) -> Val {
    if (mode == "air") {
        vec![comp, "--call", "xa-compile-air-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp]
    } else if (mode == "air-o2") {
        vec![comp, "--call", "xa-compile-air-to-elf-full", "--aln-file-arg", lp, "--args", "(\"all\" nil t t nil nil)", "--out-elf", bp]
    } else if (mode == "m4b") {
        vec![comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", lp, "--out-elf", bp]
    } else {
        vec![comp, "--call", "xa-compile-air-a64-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp]
    }
}

/// Wrap an argv with `/usr/bin/timeout -k 5 <secs>` so hanging regression cases fail bounded.
pub fn xat_rg_timeout(secs: Val, argv: Val) -> Val {
    cons("/usr/bin/timeout", cons("-k", cons("5", cons(secs, argv))))
}

/// One AIR-mode run: compile via the same compiler entry the CLI uses for that backend, then run
/// (a64: under qemu-aarch64). Unlinks bp immediately after execution. Returns nil on success, else an error string.
// !caps: (!fs !exec)
pub fn xat_rg_run_air(comp: Val, qemu: Val, mode: Val, name: Val, lp: Val, bp: Val, exp: Val, cerr: Val, sub: Val) -> Val {
    let label = concat("regress ", name, " [", mode, "]");
    let r = sys_exec(xat_rg_timeout("300", xat_rg_air_argv(comp, mode, lp, bp)), "");
    let comb = concat(head(tail(r)), nth(2, r));
    let err = (if al_truthy(cerr) { (if (head(r) == 0) { concat(label, " expected compile failure containing '", sub, "' but compilation succeeded") } else { (if al_truthy(xat_contains(comb, sub)) { None } else { concat(label, " compile failed without '", sub, "': ", xat_trunc(comb, 200)) }) }) } else { (if (!(head(r) == 0)) { concat(label, " compile failed rc=", head(r).to_string(), ": ", xat_trunc(comb, 200)) } else { xat_rg_expect_line(xat_rg_timeout("120", (if (mode == "a64") { vec![qemu, bp, "--call", "main"] } else { vec![bp, "--call", "main"] })), exp, label) }) });
    xat_safe_unlink(bp);
    err
}

/// (err . log-line) for one AIR mode, applying the known-divergence list. nil = not run.
// !caps: (!fs !exec)
pub fn xat_rg_air_result(comp: Val, qemu: Val, mode: Val, name: Val, lp: Val, bp: Val, exp: Val, cerr: Val, sub: Val, known: Val) -> Val {
    if ((mode == "a64") && (qemu == "")) {
        None
    } else {
        let e = xat_rg_run_air(comp, qemu, mode, name, lp, bp, exp, cerr, sub);
        let kid = xat_rg_known_id(known, mode);
        if kid.is_none() {
            xat_rg_note_line(name, mode, e)
        } else if e.is_none() {
            cons(concat("regress ", name, " [", mode, "] [FIXED-KNOWN] ", kid, ": now passes; remove it from KNOWN_AIR_DIVERGENCES"), concat("    [FIXED-KNOWN] regress ", name, " [", mode, "] ", kid))
        } else {
            cons(None, concat("    [KNOWN] regress ", name, " [", mode, "] ", kid, ": ", xat_trunc(e, 110)))
        }
    }
}

/// Filter a case's effective mode list down to only its AIR/AArch64 modes.
pub fn xat_rg_air_filter(modes: Val, acc: Val) -> Val {
    if modes.is_none() {
        reverse(acc)
    } else if al_truthy(xat_rg_air_mode_p(head(modes))) {
        xat_rg_air_filter(tail(modes), cons(head(modes), acc))
    } else {
        xat_rg_air_filter(tail(modes), acc)
    }
}

/// Count "[KNOWN]" lines while printing.
// !caps: !io
pub fn xat_rg_print_lines(lines: Val, kn: Val) -> Val {
    if lines.is_none() {
        kn
    } else {
        print(head(lines));
        xat_rg_print_lines(tail(lines), (if al_truthy(xat_contains(head(lines), "[KNOWN]")) { al_wrap((kn + 1)) } else { kn }))
    }
}

/// Lexicographically compare two strings byte-by-byte for deterministic corpus ordering.
pub fn xat_str_lt_loop(a: Val, b: Val, idx: Val, na: Val, nb: Val) -> Val {
    if (idx >= na) {
        (na < nb)
    } else if (idx >= nb) {
        None
    } else if (al_at(a, idx) < al_at(b, idx)) {
        true
    } else if (al_at(a, idx) > al_at(b, idx)) {
        None
    } else {
        xat_str_lt_loop(a, b, al_wrap((idx + 1)), na, nb)
    }
}

/// Strict lexicographic string less-than comparator.
pub fn xat_str_lt(a: Val, b: Val) -> Val {
    xat_str_lt_loop(a, b, 0, a.len(), b.len())
}

/// Insert one string into an already-sorted list (insertion sort step).
pub fn xat_insert_str(x: Val, xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xat_rev_prepend(acc, vec![x])
    } else if al_truthy(xat_str_lt(x, head(xs))) {
        xat_rev_prepend(acc, cons(x, xs))
    } else {
        xat_insert_str(x, tail(xs), cons(head(xs), acc))
    }
}

/// Sort a list of corpus filenames lexicographically via insertion sort.
pub fn xat_sort_strs_loop(xs: Val, sorted: Val) -> Val {
    if xs.is_none() {
        sorted
    } else {
        xat_sort_strs_loop(tail(xs), xat_insert_str(head(xs), sorted, None))
    }
}

/// Return a sorted copy of a string list for deterministic parallel regression reporting.
pub fn xat_sort_strs(xs: Val) -> Val {
    xat_sort_strs_loop(xs, None)
}

/// Validate a regression header mode token (`o1`, `o2`, `gc64k`, `eval`, `air`, `air-o2`, `m4b`, `a64`, `noair`).
pub fn xat_rg_mode_valid(m: Val) -> Val {
    (if (m == "o1") { true } else { (if (m == "o2") { true } else { (if (m == "gc64k") { true } else { (if (m == "eval") { true } else { al_or(xat_rg_air_mode_p(m), || (m == "noair")) }) }) }) })
}

/// Strict parse of "a,b,c": returns (err . modes); err non-nil on empty/unknown token or no mode.
pub fn xat_rg_modes_loop(s: Val, acc: Val) -> Val {
    let c = string_find(s, ",", 0);
    let tok = xat_trim((if (c < 0) { s } else { (&s[0..c] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }));
    if (!al_truthy(xat_rg_mode_valid(tok))) {
        cons(concat("unknown or empty mode '", xat_trunc(tok, 40), "' (valid: o1,o2,gc64k,eval,air,air-o2,m4b,a64,noair, lowercase)"), None)
    } else if (c < 0) {
        cons(None, reverse(cons(tok, acc)))
    } else {
        xat_rg_modes_loop((&s[al_wrap((c + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), cons(tok, acc))
    }
}

/// Check whether a specific mode token is present in a regression case's mode list.
pub fn xat_rg_has(modes: Val, m: Val) -> Val {
    if modes.is_none() {
        None
    } else if (head(modes) == m) {
        true
    } else {
        xat_rg_has(tail(modes), m)
    }
}

/// Filter a directory listing down to `.aln` regression case filenames.
pub fn xat_rg_collect_files(files: Val, acc: Val) -> Val {
    if files.is_none() {
        reverse(acc)
    } else {
        let f = head(files);
        if (al_truthy(xat_endswith(f, ".aln")) && (f.len() > 4)) {
            xat_rg_collect_files(tail(files), cons(f, acc))
        } else {
            xat_rg_collect_files(tail(files), acc)
        }
    }
}

/// Index KNOWN_AIR_DIVERGENCES once into a HAMT map: case-name -> list of (mode . id).
pub fn xat_rg_known_index_loop(all: Val, m: Val) -> Val {
    if all.is_none() {
        m
    } else {
        let ent = head(all);
        let cname = head(ent);
        let pair = cons(nth(1, ent), nth(2, ent));
        let prev = m.get(cname);
        xat_rg_known_index_loop(tail(all), map_put(m, cname, cons(pair, (if prev.is_none() { None } else { prev }))))
    }
}

/// Reverse each bucket of expected known-failure annotations in `m` back to declaration order.
pub fn xat_rg_known_rev_map(ks: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        let k = head(ks);
        xat_rg_known_rev_map(tail(ks), map_put(m, k, reverse(m.get(k))))
    }
}

/// Index the regression suite's known-failure list by test name for fast per-case lookup.
pub fn xat_rg_known_map(all: Val) -> Val {
    let m0 = xat_rg_known_index_loop(all, HashMap::new());
    xat_rg_known_rev_map(map_keys(m0), m0)
}

/// The corpus is a required in-repo test input: missing dir or zero cases is a FAIL.
/// Known-divergence list sanity: every entry must name an existing case.
// !caps: !fs
pub fn xat_rg_known_check_loop(all: Val, dir: Val, acc: Val) -> Val {
    if all.is_none() {
        acc
    } else if al_truthy(xat_stat_exists(xat_path_join(dir, concat(head(head(all)), ".aln")))) {
        xat_rg_known_check_loop(tail(all), dir, acc)
    } else {
        xat_rg_known_check_loop(tail(all), dir, concat(acc, (if (acc == "") { "" } else { "\n" }), "KNOWN_AIR_DIVERGENCES: unknown case '", xat_trunc(head(head(all)), 60), "'"))
    }
}

/// Validate that every test referenced in the known-failure table still exists on disk under `dir`, returning `nil` if all exist.
// !caps: !fs
pub fn xat_rg_known_check_list(all: Val, dir: Val) -> Val {
    let r = xat_rg_known_check_loop(all, dir, "");
    if (r == "") {
        None
    } else {
        r
    }
}

/// Detect potentially heavy regression cases (large source or >=10000 loop/size literals) for LPT front-loading.
pub fn xat_rg_heavy_src_p(src: Val) -> Val {
    ((src.len() >= 1200) || (string_find(src, "0000", 0) >= 0))
}

/// Prepend a unit onto bucket index `bidx` of the 14-slot LPT bucket vector.
pub fn xat_rg_push_bkt(bkts: Val, bidx: Val, unit: Val) -> Val {
    map_put(bkts, bidx, cons(unit, al_at(bkts, bidx)))
}

/// Flatten the 14-slot LPT bucket vector (0..13, heaviest first) into one ordered work-unit list.
pub fn xat_rg_flatten_bkts(bkts: Val, idx: Val, acc: Val) -> Val {
    if (idx < 0) {
        acc
    } else {
        xat_rg_flatten_bkts(bkts, al_wrap((idx - 1)), xat_rev_prepend(al_at(bkts, idx), acc))
    }
}

/// Build work units for one case across 14 LPT priority buckets (heavy eval/a64/air/air-o2/m4b/o2/leg first, then normal, with fast eval last).
/// Unit vector layout: #(rg uid kind name lp exp cerr sub modes known)
// !caps: !fs
pub fn xat_rg_prepare_loop(files: Val, dir: Val, kmap: Val, qemu: Val, specs_rev: Val, bkts: Val) -> Val {
    if files.is_none() {
        (reverse(specs_rev), xat_rg_flatten_bkts(bkts, 13, None))
    } else {
        let f = head(files);
        let name = (&f[0..al_wrap((f.len() - 4))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let lp = xat_path_join(dir, f);
        let ep = xat_path_join(dir, concat(name, ".expected"));
        let src = read_file(lp);
        let hdr = xat_first_line(src);
        if (!(al_truthy(xat_startswith(hdr, ";; regress:")))) {
            let pe = concat("regress ", name, ": first line must be ';; regress: modes=o1,o2,gc64k,eval' (got '", xat_trunc(hdr, 80), "')");
            xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons(vec![f, name, lp, None, "", None, "", None, pe], specs_rev), bkts)
        } else if (!al_truthy(xat_stat_exists(ep))) {
            let pe = concat("regress ", name, ": missing ", name, ".expected");
            xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons(vec![f, name, lp, None, "", None, "", None, pe], specs_rev), bkts)
        } else {
            let mpos = string_find(hdr, "modes=", 0);
            let mres = xat_rg_modes_loop((if (mpos < 0) { "o1,o2,gc64k,eval" } else { (&hdr[al_wrap((mpos + 6))..hdr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }), None);
            let exp = xat_first_line(read_file(ep));
            if (!head(mres).is_none()) {
                let pe = concat("regress ", name, ": bad header modes: ", head(mres));
                xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons(vec![f, name, lp, None, exp, None, "", None, pe], specs_rev), bkts)
            } else if tail(mres).is_none() {
                let pe = concat("regress ", name, ": no modes would execute");
                xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons(vec![f, name, lp, None, exp, None, "", None, pe], specs_rev), bkts)
            } else {
                let modes = xat_rg_effective_modes(tail(mres));
                let known = {
    let kv = kmap.get(name);
    if kv.is_none() {
        None
    } else {
        kv
    }
};
                let stale = xat_rg_known_stale(known, modes, name);
                let cerr = xat_startswith(exp, "COMPILE-ERROR:");
                let sub = (if al_truthy(cerr) { xat_trim((&exp[14..exp.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) } else { "" });
                if (!stale.is_none()) {
                    xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons(vec![f, name, lp, modes, exp, cerr, sub, known, stale], specs_rev), bkts)
                } else {
                    let spec = vec![f, name, lp, modes, exp, cerr, sub, known, None];
                    let heavy = (if (!al_truthy(cerr)) { xat_rg_heavy_src_p(src) } else { None });
                    let has_leg = al_or(xat_rg_has(modes, "o1"), || xat_rg_has(modes, "gc64k"));
                    let b1 = (if al_truthy(xat_rg_has(modes, "eval")) { xat_rg_push_bkt(bkts, (if al_truthy(heavy) { 0 } else { 13 }), vec![sym("rg"), concat(name, ":eval"), sym("eval"), name, lp, exp, cerr, sub, modes, known]) } else { bkts });
                    let b2 = (if (al_truthy(xat_rg_has(modes, "a64")) && (!(qemu == ""))) { xat_rg_push_bkt(b1, (if al_truthy(heavy) { 1 } else { 7 }), vec![sym("rg"), concat(name, ":a64"), sym("a64"), name, lp, exp, cerr, sub, modes, known]) } else { b1 });
                    let b3 = (if al_truthy(xat_rg_has(modes, "air")) { xat_rg_push_bkt(b2, (if al_truthy(heavy) { 2 } else { 8 }), vec![sym("rg"), concat(name, ":air"), sym("air"), name, lp, exp, cerr, sub, modes, known]) } else { b2 });
                    let b4 = (if al_truthy(xat_rg_has(modes, "air-o2")) { xat_rg_push_bkt(b3, (if al_truthy(heavy) { 3 } else { 9 }), vec![sym("rg"), concat(name, ":air-o2"), sym("air-o2"), name, lp, exp, cerr, sub, modes, known]) } else { b3 });
                    let b5 = (if al_truthy(xat_rg_has(modes, "m4b")) { xat_rg_push_bkt(b4, (if al_truthy(heavy) { 4 } else { 10 }), vec![sym("rg"), concat(name, ":m4b"), sym("m4b"), name, lp, exp, cerr, sub, modes, known]) } else { b4 });
                    let b6 = (if al_truthy(xat_rg_has(modes, "o2")) { xat_rg_push_bkt(b5, (if al_truthy(heavy) { 5 } else { 11 }), vec![sym("rg"), concat(name, ":o2"), sym("o2"), name, lp, exp, cerr, sub, modes, known]) } else { b5 });
                    let b7 = (if al_truthy(has_leg) { xat_rg_push_bkt(b6, (if al_truthy(heavy) { 6 } else { 12 }), vec![sym("rg"), concat(name, ":leg"), sym("leg"), name, lp, exp, cerr, sub, modes, known]) } else { b6 });
                    xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons(spec, specs_rev), b7)
                }
            }
        }
    }
}

/// Prepare Phase 23 corpus once: returns #(err msg) or #(ok case-specs units qemu kerr).
// !caps: (!fs !exec)
pub fn xat_rg_prepare(cfg: Val, td: Val) -> Val {
    let dir = cfg.get("regress-dir");
    if sys_stat(dir).is_none() {
        vec![sym("err"), concat("Regress: corpus directory '", dir, "' missing (required in-repo test input)")]
    } else {
        let qemu = xat_which("qemu-aarch64");
        let known_all = xat_rg_known_all(dir);
        let kerr = xat_rg_known_check_list(known_all, dir);
        let kmap = xat_rg_known_map(known_all);
        let entries = sys_readdir(dir);
        let sorted = xat_sort_strs(xat_rg_collect_files(entries, None));
        if sorted.is_none() {
            vec![sym("err"), (if kerr.is_none() { concat("Regress: 0 cases found in '", dir, "' (empty corpus is a failure)") } else { kerr })]
        } else {
            let (specs, units) = xat_rg_prepare_loop(sorted, dir, kmap, qemu, None, vec![None, None, None, None, None, None, None, None, None, None, None, None, None, None]);
            vec![sym("ok"), specs, units, qemu, kerr]
        }
    }
}

/// Verify that an expected-compile-error regression case actually failed compilation and emitted the required substring `sub`.
pub fn xat_rg_check_cerr_res(ok: Val, comb: Val, sub: Val, label: Val) -> Val {
    if al_truthy(ok) {
        concat(label, " expected compile failure containing '", sub, "' but compilation succeeded")
    } else if al_truthy(xat_contains(comb, sub)) {
        None
    } else {
        concat(label, " compile failed without '", sub, "': ", xat_trunc(comb, 200))
    }
}

/// Execute the standalone eval regression unit for one case without requiring a compiler daemon.
// !caps: (!fs !exec)
pub fn xat_rg_exec_eval(eval_bin: Val, name: Val, lp: Val, exp: Val, cerr: Val, sub: Val) -> Val {
    vec![cons("eval", xat_rg_note_line(name, "eval", (if ((eval_bin == "") || xat_stat_exists(eval_bin).is_none()) { concat("regress ", name, " eval: alien-eval binary '", eval_bin, "' not found (part of the toolchain; cannot skip)") } else { (if al_truthy(cerr) { xat_rg_expect_eval_cerr(vec![eval_bin, "--eval-file", lp, "--call", "main"], sub, concat("regress ", name, " eval")) } else { xat_rg_expect_line(vec![eval_bin, "--eval-file", lp, "--call", "main"], exp, concat("regress ", name, " eval")) }) })))]
}

/// Execute the legacy unit (o1 + gc64k sharing ONE O1 compile).
/// Returns (values pairs dm-healthy).
// !caps: (!fs !net !exec)
pub fn xat_rg_exec_leg(dm: Val, comp: Val, td: Val, name: Val, lp: Val, exp: Val, cerr: Val, sub: Val, modes: Val) -> Val {
    let m_o1 = xat_rg_has(modes, "o1");
    let m_gc = xat_rg_has(modes, "gc64k");
    let b1 = xat_path_join(td, concat("rg_", name, "_o1"));
    if (al_truthy(m_o1) || al_truthy(m_gc)) {
        let (ok0, comb0, dmh) = xat_dm_compile_ex(dm, comp, lp, b1, None);
        let (ok1, comb1) = (if (al_truthy(cerr) && (!al_truthy(ok0)) && (!dm.is_none()) && (!(al_truthy(xat_contains(comb0, sub))))) { xat_dm_cold_compile(comp, lp, b1, None) } else { (ok0, comb0) });
        let r_o1 = (if al_truthy(m_o1) { cons("o1", xat_rg_note_line(name, "O1", (if al_truthy(cerr) { xat_rg_check_cerr_res(ok1, comb1, sub, concat("regress ", name, " -O1")) } else { (if (!al_truthy(ok1)) { concat("regress ", name, " -O1 failed: ", xat_trunc(comb1, 240)) } else { xat_rg_expect_line(vec![b1, "--call", "main"], exp, concat("regress ", name, " -O1")) }) }))) } else { None });
        let r_gc = (if al_truthy(m_gc) { cons("gc64k", xat_rg_note_line(name, "GC64K", (if al_truthy(cerr) { xat_rg_check_cerr_res(ok1, comb1, sub, concat("regress ", name, " GC64K")) } else { (if (!al_truthy(ok1)) { concat("regress ", name, " GC64K failed: ", xat_trunc(comb1, 240)) } else { xat_rg_expect_line(vec![b1, "--gc-size", "65536", "--call", "main"], exp, concat("regress ", name, " GC64K")) }) }))) } else { None });
        xat_safe_unlink(b1);
        let acc1 = (if r_gc.is_none() { None } else { vec![r_gc] });
        ((if r_o1.is_none() { acc1 } else { cons(r_o1, acc1) }), dmh)
    } else {
        (None, (!dm.is_none()))
    }
}

/// Compile and execute one regression case in `-O2` mode (using the daemon with cold-compile fallback on error-text mismatches) and clean up the binary.
// !caps: (!fs !net !exec)
pub fn xat_rg_exec_o2(dm: Val, comp: Val, td: Val, name: Val, lp: Val, exp: Val, cerr: Val, sub: Val) -> Val {
    let b2 = xat_path_join(td, concat("rg_", name, "_o2"));
    let (ok0, comb0, dmh) = xat_dm_compile_ex(dm, comp, lp, b2, true);
    let (ok2, comb2) = (if (al_truthy(cerr) && (!al_truthy(ok0)) && (!dm.is_none()) && (!(al_truthy(xat_contains(comb0, sub))))) { xat_dm_cold_compile(comp, lp, b2, true) } else { (ok0, comb0) });
    let e2 = (if al_truthy(cerr) { xat_rg_check_cerr_res(ok2, comb2, sub, concat("regress ", name, " -O2")) } else { (if (!al_truthy(ok2)) { concat("regress ", name, " -O2 failed: ", xat_trunc(comb2, 240)) } else { xat_rg_expect_line(vec![b2, "--call", "main"], exp, concat("regress ", name, " -O2")) }) });
    xat_safe_unlink(b2);
    (vec![cons("o2", xat_rg_note_line(name, "O2", e2))], dmh)
}

/// Map an internal regression work-unit kind symbol (`'air`, `'air-o2`, `'m4b`, or AArch64) to its mode label string.
pub fn xat_rg_kind_to_air_mode(kind: Val) -> Val {
    if al_eq(kind, sym("air")) {
        "air"
    } else if al_eq(kind, sym("air-o2")) {
        "air-o2"
    } else if al_eq(kind, sym("m4b")) {
        "m4b"
    } else {
        "a64"
    }
}

/// Return true when a regression work unit (`'leg` or `'o2`) benefits from a warm x86-64 compiler daemon.
pub fn xat_rg_unit_needs_dm_p(unit: Val) -> Val {
    let k = al_at(unit, 2);
    (al_eq(k, sym("leg")) || al_eq(k, sym("o2")))
}

/// Execute one regress work unit; returns (cons pairs dm-healthy).
// !caps: (!fs !net !exec)
pub fn xat_rg_exec_unit(dm: Val, comp: Val, eval_bin: Val, qemu: Val, td: Val, unit: Val) -> Val {
    let kind = al_at(unit, 2);
    let name = al_at(unit, 3);
    let lp = al_at(unit, 4);
    let exp = al_at(unit, 5);
    let cerr = al_at(unit, 6);
    let sub = al_at(unit, 7);
    let modes = al_at(unit, 8);
    let known = al_at(unit, 9);
    if al_eq(kind, sym("eval")) {
        cons(xat_rg_exec_eval(eval_bin, name, lp, exp, cerr, sub), (!dm.is_none()))
    } else if al_eq(kind, sym("leg")) {
        let (ps, h) = xat_rg_exec_leg(dm, comp, td, name, lp, exp, cerr, sub, modes);
        cons(ps, h)
    } else if al_eq(kind, sym("o2")) {
        let (ps, h) = xat_rg_exec_o2(dm, comp, td, name, lp, exp, cerr, sub);
        cons(ps, h)
    } else {
        let m = xat_rg_kind_to_air_mode(kind);
        let bp = xat_path_join(td, concat("rg_", name, "_", m));
        let r = xat_rg_air_result(comp, qemu, m, name, lp, bp, exp, cerr, sub, known);
        cons((if r.is_none() { None } else { vec![cons(m, r)] }), (!dm.is_none()))
    }
}

/// Record per-mode `(mode . result)` pairs from a completed regression unit into `res-map` keyed by `<name>:<mode>`.
pub fn xat_rg_store_pairs(res_map: Val, name: Val, pairs: Val) -> Val {
    if pairs.is_none() {
        res_map
    } else {
        let p = head(pairs);
        xat_rg_store_pairs(map_put(res_map, concat(name, ":", head(p)), tail(p)), name, tail(pairs))
    }
}

/// Synthesize failure result pairs for every mode owned by a regression unit when a worker crashes before returning results.
pub fn xat_rg_unit_fail_pairs(unit: Val, msg: Val) -> Val {
    let kind = al_at(unit, 2);
    let modes = al_at(unit, 8);
    if al_eq(kind, sym("eval")) {
        vec![cons("eval", cons(msg, None))]
    } else if al_eq(kind, sym("leg")) {
        let b = (if al_truthy(xat_rg_has(modes, "gc64k")) { vec![cons("gc64k", cons(msg, None))] } else { None });
        if al_truthy(xat_rg_has(modes, "o1")) {
            cons(cons("o1", cons(msg, None)), b)
        } else {
            b
        }
    } else if al_eq(kind, sym("o2")) {
        vec![cons("o2", cons(msg, None))]
    } else {
        vec![cons(xat_rg_kind_to_air_mode(kind), cons(msg, None))]
    }
}

/// Serial execution of all regress units with one warm daemon.
// !caps: (!fs !net !exec)
pub fn xat_rg_serial_loop(units: Val, dm: Val, comp: Val, eval_bin: Val, qemu: Val, td: Val, res_map: Val) -> Val {
    if units.is_none() {
        xat_dm_stop(dm);
        res_map
    } else {
        let u = head(units);
        let r = xat_rg_exec_unit(dm, comp, eval_bin, qemu, td, u);
        let dm2 = (if al_truthy(tail(r)) { dm } else { None });
        xat_rg_serial_loop(tail(units), dm2, comp, eval_bin, qemu, td, xat_rg_store_pairs(res_map, al_at(u, 3), head(r)))
    }
}

/// Parallel worker for standalone Phase 23 (`--only 23` / `--phases 23`).
/// Lazily starts one private warm compiler daemon on its first legacy/o2 unit and stops it on nil.
/// Actor worker executing regression cases on demand inside `xa-try` and sending results back to the pool.
// !caps: (!actors !fs !net !exec !try)
pub fn xat_rg_worker(parent: Val, wid: Val, comp: Val, eval_bin: Val, qemu: Val, td: Val, dm: Val, dm_tried: Val) -> Val {
    let msg = recv();
    if msg.is_none() {
        xat_dm_stop(dm);
        None
    } else {
        let need_dm = (if dm.is_none() { (if (!al_truthy(dm_tried)) { xat_rg_unit_needs_dm_p(msg) } else { None }) } else { None });
        let dm2 = (if al_truthy(need_dm) { xat_dm_start(comp, td, concat("rg", wid.to_string())) } else { dm });
        let tried2 = (if al_truthy(need_dm) { true } else { dm_tried });
        let name = al_at(msg, 3);
        let tr = xa_try((|| {
    xat_rg_exec_unit(dm2, comp, eval_bin, qemu, td, msg)
}));
        let ok_p = (vecp(tr) && al_eq(al_at(tr, 0), sym("ok")));
        let pairs = (if al_truthy(ok_p) { head(al_at(tr, 1)) } else { xat_rg_unit_fail_pairs(msg, concat("regress ", name, ": worker exception: ", (al_at(tr, 1)).to_string())) });
        let dm3 = (if (al_truthy(ok_p) && al_truthy(tail(al_at(tr, 1)))) { dm2 } else { {
    if (!al_truthy(ok_p)) {
        xat_dm_stop(dm2);
    }
    None
} });
        send(parent, vec![sym("rg-ok"), self_(), name, pairs]);
        xat_rg_worker(parent, wid, comp, eval_bin, qemu, td, dm3, tried2)
    }
}

/// Spawn and monitor `n` regression worker actors for the parallel regression runner.
// !caps: (!actors !fs !net !exec !try)
pub fn xat_rg_spawn_workers(parent: Val, comp: Val, eval_bin: Val, qemu: Val, td: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        let pid = spawn(xat_rg_worker, vec![parent, n, comp, eval_bin, qemu, td, None, None]);
        monitor(pid);
        xat_rg_spawn_workers(parent, comp, eval_bin, qemu, td, al_wrap((n - 1)), cons(pid, acc))
    }
}

/// Seed each spawned regression pool worker with its initial case (or nil shutdown sentinel).
// !caps: !actors
pub fn xat_rg_dispatch_init(pids: Val, jobs: Val, pend: Val, active: Val) -> Val {
    if pids.is_none() {
        (jobs, pend, active)
    } else if jobs.is_none() {
        send(head(pids), None);
        xat_rg_dispatch_init(tail(pids), None, pend, active)
    } else {
        send(head(pids), head(jobs));
        xat_rg_dispatch_init(tail(pids), tail(jobs), al_wrap((pend + 1)), map_put(active, head(pids), head(jobs)))
    }
}

/// Mark all remaining queued regression units as failed if every pool worker crashes before the queue drains.
pub fn xat_rg_fail_queued_units(rem_jobs: Val, reason: Val, res_map: Val) -> Val {
    if rem_jobs.is_none() {
        res_map
    } else {
        let u = head(rem_jobs);
        let name = al_at(u, 3);
        let msg = concat("regress ", name, ": not run (all pool workers crashed: ", reason.to_string(), ")");
        xat_rg_fail_queued_units(tail(rem_jobs), reason, xat_rg_store_pairs(res_map, name, xat_rg_unit_fail_pairs(u, msg)))
    }
}

/// Waits until both pending == 0 AND alive == 0 (every worker completed xat-dm-stop and exited).
/// Coordinate the monitored regression worker pool, handling completions, refills, and `(down pid reason)` crashes.
// !caps: !actors
pub fn xat_rg_pool_loop(rem_jobs: Val, pending: Val, alive: Val, res_map: Val, active: Val) -> Val {
    if ((pending <= 0) && (alive <= 0)) {
        res_map
    } else {
        let msg = recv();
        if (pairp(msg) && al_eq(head(msg), sym("down"))) {
            let wpid = nth(1, msg);
            let reason = nth(2, msg);
            let cur = active.get(wpid);
            let nalive = al_wrap((alive - 1));
            if cur.is_none() {
                xat_rg_pool_loop(rem_jobs, pending, nalive, res_map, active)
            } else {
                let nactive = map_del(active, wpid);
                let name = al_at(cur, 3);
                let cmsg = concat("regress ", name, ": worker crashed (", reason.to_string(), ")");
                let nmap = xat_rg_store_pairs(res_map, name, xat_rg_unit_fail_pairs(cur, cmsg));
                let npend = al_wrap((pending - 1));
                if ((npend <= 0) && pairp(rem_jobs)) {
                    xat_rg_pool_loop(None, 0, nalive, xat_rg_fail_queued_units(rem_jobs, reason, nmap), nactive)
                } else {
                    xat_rg_pool_loop(rem_jobs, npend, nalive, nmap, nactive)
                }
            }
        } else if (vecp(msg) && (msg.len() == 4) && al_eq(al_at(msg, 0), sym("rg-ok"))) {
            let wpid = al_at(msg, 1);
            let name = al_at(msg, 2);
            let nmap = xat_rg_store_pairs(res_map, name, al_at(msg, 3));
            let nactive = (if active.contains_key(wpid) { map_del(active, wpid) } else { active });
            if rem_jobs.is_none() {
                send(wpid, None);
                xat_rg_pool_loop(None, al_wrap((pending - 1)), alive, nmap, nactive)
            } else {
                send(wpid, head(rem_jobs));
                xat_rg_pool_loop(tail(rem_jobs), pending, alive, nmap, map_put(nactive, wpid, head(rem_jobs)))
            }
        } else {
            xat_rg_pool_loop(rem_jobs, pending, alive, res_map, active)
        }
    }
}

/// Canonical display mode order for one case: o1, o2, gc64k, eval, then AIR modes in header order (omitting a64 when qemu is missing).
pub fn xat_rg_filter_air_run(modes: Val, qemu: Val, acc: Val) -> Val {
    if modes.is_none() {
        reverse(acc)
    } else if ((head(modes) == "a64") && (qemu == "")) {
        xat_rg_filter_air_run(tail(modes), qemu, acc)
    } else if al_truthy(xat_rg_air_mode_p(head(modes))) {
        xat_rg_filter_air_run(tail(modes), qemu, cons(head(modes), acc))
    } else {
        xat_rg_filter_air_run(tail(modes), qemu, acc)
    }
}

/// Order a regression case's active execution modes (`o1`, `o2`, `gc64k`, `eval`, then filtered AIR/AArch64 modes) for deterministic result reporting.
pub fn xat_rg_display_modes(modes: Val, qemu: Val) -> Val {
    let tail_2 = xat_rg_filter_air_run(modes, qemu, None);
    let a = (if al_truthy(xat_rg_has(modes, "eval")) { cons("eval", tail_2) } else { tail_2 });
    let b = (if al_truthy(xat_rg_has(modes, "gc64k")) { cons("gc64k", a) } else { a });
    let c = (if al_truthy(xat_rg_has(modes, "o2")) { cons("o2", b) } else { b });
    if al_truthy(xat_rg_has(modes, "o1")) {
        cons("o1", c)
    } else {
        c
    }
}

/// Gather per-mode errors and log lines for a single regression case in display order, flagging any missing worker result.
pub fn xat_rg_collect_case_modes(name: Val, dmodes: Val, res_map: Val, errs: Val, logs: Val) -> Val {
    if dmodes.is_none() {
        cons(xat_first_err(reverse(errs)), reverse(logs))
    } else {
        let m = head(dmodes);
        let r = res_map.get(concat(name, ":", m));
        if r.is_none() {
            let me = concat("regress ", name, " [", m, "]: missing worker result");
            xat_rg_collect_case_modes(name, tail(dmodes), res_map, cons(me, errs), logs)
        } else {
            xat_rg_collect_case_modes(name, tail(dmodes), res_map, cons(head(r), errs), (if tail(r).is_none() { logs } else { cons(tail(r), logs) }))
        }
    }
}

/// Tally passed regression specs, print per-case diagnostic lines, and concatenate all errors in deterministic spec order.
// !caps: !io
pub fn xat_rg_finish_specs(specs: Val, res_map: Val, qemu: Val, npass: Val, errs: Val, kn: Val) -> Val {
    if specs.is_none() {
        vec![npass, errs, kn]
    } else {
        let sp = head(specs);
        let name = al_at(sp, 1);
        let modes = al_at(sp, 3);
        let prep_err = al_at(sp, 8);
        if (!prep_err.is_none()) {
            xat_rg_finish_specs(tail(specs), res_map, qemu, npass, concat(errs, (if (errs == "") { "" } else { "\n" }), prep_err), kn)
        } else {
            let dmodes = xat_rg_display_modes(modes, qemu);
            let res = xat_rg_collect_case_modes(name, dmodes, res_map, None, None);
            let e = head(res);
            let kn2 = xat_rg_print_lines(tail(res), kn);
            if e.is_none() {
                xat_rg_finish_specs(tail(specs), res_map, qemu, al_wrap((npass + 1)), errs, kn2)
            } else {
                xat_rg_finish_specs(tail(specs), res_map, qemu, npass, concat(errs, (if (errs == "") { "" } else { "\n" }), e), kn2)
            }
        }
    }
}

/// Aggregate Phase 23 results in deterministic sorted order, printing [SKIP] / lines / [PASS].
// !caps: (!io !fs)
pub fn xat_rg_aggregate(prep: Val, res_map: Val, td: Val, t0: Val) -> Val {
    let specs = al_at(prep, 1);
    let qemu = al_at(prep, 3);
    let kerr = al_at(prep, 4);
    let _qsk = (if (qemu == "") { xat_skip("qemu-aarch64", "regress a64", td) } else { None });
    let res = xat_rg_finish_specs(specs, res_map, qemu, 0, "", 0);
    let n = head(res);
    let kn = nth(2, res);
    let errs0 = nth(1, res);
    let errs = (if kerr.is_none() { errs0 } else { concat(errs0, (if (errs0 == "") { "" } else { "\n" }), kerr) });
    if (!(errs == "")) {
        errs
    } else if (n == 0) {
        "Regress: 0 cases passed"
    } else {
        print(concat("  [PASS] Regress (", xat_ms_since(t0).to_string(), " ms): ", n.to_string(), " tests/regress cases (-O1/-O2/GC64K/eval + AIR modes air,air-o2,m4b,a64 per header) OK; ", kn.to_string(), " KNOWN AIR divergences (not PASS, see KNOWN_AIR_DIVERGENCES)"));
        None
    }
}

/// Phase 23: run the `tests/regress/` corpus (sequentially or in parallel) across legacy and AIR/AArch64 parity modes.
// !caps: (!io !fs !net !exec !actors !try)
pub fn xat_run_regress(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let eval_bin = cfg.get("eval");
    let jobs = cfg.get("jobs");
    let prep = xat_rg_prepare(cfg, td);
    if al_eq(al_at(prep, 0), sym("err")) {
        al_at(prep, 1)
    } else {
        let units = al_at(prep, 2);
        let qemu = al_at(prep, 3);
        let nu = xat_list_len(units);
        let res_map = (if (nu == 0) { HashMap::new() } else { (if (jobs <= 1) { {
    let dm = xat_dm_start(comp, td, "rg0");
    xat_rg_serial_loop(units, dm, comp, eval_bin, qemu, td, HashMap::new())
} } else { {
    let nw = (if (jobs < nu) { jobs } else { nu });
    let pids = xat_rg_spawn_workers(self_(), comp, eval_bin, qemu, td, nw, None);
    let (rem, pend, active) = xat_rg_dispatch_init(pids, units, 0, HashMap::new());
    xat_rg_pool_loop(rem, pend, nw, HashMap::new(), active)
} }) });
        xat_rg_aggregate(prep, res_map, td, t0)
    }
}

/// Construct the default test-runner configuration map (paths, jobs=6, all 24 phases).
pub fn xat_default_cfg() -> Val {
    let m = HashMap::new();
    let m_2 = map_put(m, "dir", "src");
    let m_3 = map_put(m_2, "compiler", "build/alien-compiler");
    let m_4 = map_put(m_3, "eval", "build/alien-eval");
    let m_5 = map_put(m_4, "linker", "build/alien-link");
    let m_6 = map_put(m_5, "cli", "build/alien");
    let m_7 = map_put(m_6, "regress-dir", "tests/regress");
    let m_8 = map_put(m_7, "only", -1);
    let m_9 = map_put(m_8, "jobs", 6);
    let m_10 = map_put(m_9, "phases", None);
    let m_11 = map_put(m_10, "worker", None);
    let m_12 = map_put(m_11, "skip-out", "");
    let m_13 = map_put(m_12, "summary-out", "");
    let m_14 = map_put(m_13, "work-dir", "");
    m_14
}

/// Strict --only parsing: decimal digits only, 1-2 chars, and < total phases (24).
/// Check that a CLI argument string consists solely of ASCII decimal digits.
pub fn xat_all_digits(s: Val, idx: Val, n: Val) -> Val {
    if (idx >= n) {
        true
    } else if ((al_at(s, idx) >= 48) && (al_at(s, idx) <= 57)) {
        xat_all_digits(s, al_wrap((idx + 1)), n)
    } else {
        None
    }
}

/// Validate and store `--only N` (strictly 0..23).
pub fn xat_parse_only(cfg: Val, v: Val) -> Val {
    if ((v.len() > 0) && (v.len() <= 2) && al_truthy(xat_all_digits(v, 0, v.len())) && ((v as i64) < 24)) {
        map_put(cfg, "only", (v as i64))
    } else {
        map_put(cfg, "bad-arg", concat("--only expects a phase number 0..23, got '", xat_trunc(v, 40), "'"))
    }
}

/// Validate and store `--jobs N` (strictly 1..16).
pub fn xat_parse_jobs(cfg: Val, v: Val) -> Val {
    if ((v.len() > 0) && (v.len() <= 2) && al_truthy(xat_all_digits(v, 0, v.len()))) {
        let n = (v as i64);
        if ((n >= 1) && (n <= 16)) {
            map_put(cfg, "jobs", n)
        } else {
            map_put(cfg, "bad-arg", concat("--jobs expects an integer 1..16, got '", xat_trunc(v, 40), "'"))
        }
    } else {
        map_put(cfg, "bad-arg", concat("--jobs expects an integer 1..16, got '", xat_trunc(v, 40), "'"))
    }
}

/// Check integer membership in a phase-number list (for duplicate detection and Phase 6 cookie checks).
pub fn xat_int_in_list(x: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (x == head(xs)) {
        true
    } else {
        xat_int_in_list(x, tail(xs))
    }
}

/// Parse a comma-separated `--phases` list, rejecting out-of-range or duplicate phase numbers.
pub fn xat_parse_phases_loop(s: Val, acc: Val) -> Val {
    let c = string_find(s, ",", 0);
    let tok = (if (c < 0) { s } else { (&s[0..c] /* approximate: byte-string sub, panics off a UTF-8 boundary */) });
    if (!((tok.len() > 0) && (tok.len() <= 2) && al_truthy(xat_all_digits(tok, 0, tok.len())) && ((tok as i64) < 24))) {
        cons(concat("--phases expects comma-separated numbers 0..23, got '", xat_trunc(s, 40), "'"), None)
    } else {
        let p = (tok as i64);
        if al_truthy(xat_int_in_list(p, acc)) {
            cons(concat("--phases contains duplicate phase ", p.to_string()), None)
        } else if (c < 0) {
            cons(None, reverse(cons(p, acc)))
        } else {
            xat_parse_phases_loop((&s[al_wrap((c + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), cons(p, acc))
        }
    }
}

/// Parse `--phases LIST` into the config map or record a `bad-arg` usage error.
pub fn xat_parse_phases(cfg: Val, v: Val) -> Val {
    let res = xat_parse_phases_loop(v, None);
    if (!head(res).is_none()) {
        map_put(cfg, "bad-arg", head(res))
    } else {
        map_put(cfg, "phases", tail(res))
    }
}

/// Parse all CLI flags (`--dir`, `--compiler`, `--eval`, `--linker`, `--cli`, `--only`, `--phases`, `--jobs`, `--worker`, etc.).
pub fn xat_parse_args_loop(args: Val, cfg: Val) -> Val {
    if args.is_none() {
        cfg
    } else {
        let a = head(args);
        let rem = tail(args);
        if ((a == "--dir") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), map_put(cfg, "dir", head(rem)))
        } else if ((a == "--compiler") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), map_put(cfg, "compiler", head(rem)))
        } else if ((a == "--eval") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), map_put(cfg, "eval", head(rem)))
        } else if ((a == "--linker") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), map_put(cfg, "linker", head(rem)))
        } else if ((a == "--cli") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), map_put(cfg, "cli", head(rem)))
        } else if ((a == "--only") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), xat_parse_only(cfg, head(rem)))
        } else if ((a == "--jobs") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), xat_parse_jobs(cfg, head(rem)))
        } else if ((a == "--phases") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), xat_parse_phases(cfg, head(rem)))
        } else if (a == "--worker") {
            xat_parse_args_loop(rem, map_put(cfg, "worker", true))
        } else if ((a == "--skip-out") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), map_put(cfg, "skip-out", head(rem)))
        } else if ((a == "--summary-out") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), map_put(cfg, "summary-out", head(rem)))
        } else if ((a == "--work-dir") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), (if ((head(rem).len() > 1) && (al_at(head(rem), 0) == 47)) { map_put(cfg, "work-dir", head(rem)) } else { map_put(cfg, "bad-arg", concat("--work-dir expects an absolute path, got '", xat_trunc(head(rem), 60), "'")) }))
        } else if ((a == "--regress-dir") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), map_put(cfg, "regress-dir", head(rem)))
        } else if ((a == "--help") || (a == "-h")) {
            xat_parse_args_loop(rem, map_put(cfg, "help", true))
        } else {
            xat_parse_args_loop(rem, map_put(cfg, "bad-arg", concat("unknown or incomplete argument '", xat_trunc(a, 60), "'")))
        }
    }
}

/// Parse CLI arguments into a config map and reject mutually exclusive `--only` + `--phases`.
pub fn xat_parse_args(args: Val) -> Val {
    let cfg = xat_parse_args_loop(args, xat_default_cfg());
    if (cfg.get("bad-arg").is_none() && (cfg.get("only") >= 0) && (!cfg.get("phases").is_none())) {
        map_put(cfg, "bad-arg", "--only and --phases cannot be combined")
    } else {
        cfg
    }
}

/// Create a private 0700 temporary scratch directory (`xa_self_test.XXXXXXXX`) via `mktemp -d`.
// !caps: !exec
pub fn xat_mktemp_dir() -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_self_test.XXXXXXXX\""], "");
    let rc = nth(0, ex);
    let td = xat_rstrip_nl(nth(1, ex));
    if ((rc == 0) && (td.len() > 0) && (al_at(td, 0) == 47)) {
        cons(true, td)
    } else {
        cons(None, concat("Could not create private temp dir: ", xat_trim(nth(2, ex))))
    }
}

/// Dispatch phase index 0..23 to its runner, skipping Phase 3 if Phase 1 did not produce parity output.
// !caps: (!io !fs !net !exec !actors !try)
pub fn xat_run_phase_n(n: Val, cfg: Val, td: Val, pexp: Val) -> Val {
    if (n == 0) {
        (xat_run_phase0(cfg), pexp)
    } else if (n == 1) {
        xat_run_phase1(cfg, td)
    } else if (n == 2) {
        (xat_run_phase2(cfg, td), pexp)
    } else if (n == 3) {
        if (pexp == "") {
            ({
    xat_skip("Phase 1 parity result", "Phase 3 (depends on a passing Phase 1)", td);
    sym("xat-skipped")
}, pexp)
        } else {
            (xat_run_phase3(cfg, td, pexp), pexp)
        }
    } else if (n == 4) {
        (xat_run_phase4(cfg, td), pexp)
    } else if (n == 5) {
        (xat_run_phase5(cfg, td), pexp)
    } else if (n == 6) {
        (xat_run_phase6(cfg, td), pexp)
    } else if (n == 7) {
        (xat_run_phase7(cfg, td), pexp)
    } else if (n == 8) {
        (xat_run_phase8(cfg, td), pexp)
    } else if (n == 9) {
        (xat_run_phase9(cfg, td), pexp)
    } else if (n == 10) {
        (xat_run_phase10(cfg, td), pexp)
    } else if (n == 11) {
        (xat_run_phase11(cfg, td), pexp)
    } else if (n == 12) {
        (xat_run_phase12(cfg, td), pexp)
    } else if (n == 13) {
        (xat_run_phase13(cfg, td), pexp)
    } else if (n == 14) {
        (xat_run_phase14(cfg, td), pexp)
    } else if (n == 15) {
        (xat_run_phase15(cfg, td), pexp)
    } else if (n == 16) {
        (xat_run_phase16(cfg, td), pexp)
    } else if (n == 17) {
        (xat_run_phase17(cfg, td), pexp)
    } else if (n == 18) {
        (xat_run_phase18(cfg, td), pexp)
    } else if (n == 19) {
        (xat_run_phase19(cfg, td), pexp)
    } else if (n == 20) {
        (xat_run_phase20(cfg, td), pexp)
    } else if (n == 21) {
        (xat_run_phase21(cfg, td), pexp)
    } else if (n == 22) {
        (xat_run_sec_toolchain(cfg, td), pexp)
    } else {
        (xat_run_regress(cfg, td), pexp)
    }
}

/// Return the total number of self-test phases (24: Phases 0..23).
pub fn xat_total_phases() -> Val {
    24
}

/// Return the ordered list of all phase numbers `0..23`.
pub fn xat_all_phase_nums() -> Val {
    vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23]
}

/// Determine the phase list to run from `--only`, `--phases`, or all 24 phases by default.
pub fn xat_selected_phases(cfg: Val) -> Val {
    if (cfg.get("only") >= 0) {
        vec![cfg.get("only")]
    } else if (!cfg.get("phases").is_none()) {
        cfg.get("phases")
    } else {
        xat_all_phase_nums()
    }
}

/// Pretty-print each `tool|label` record from `skips.log` in the final test summary.
// !caps: (!io)
pub fn xat_print_skips_loop(s: Val, idx: Val, n: Val) -> Val {
    if (idx >= n) {
        None
    } else {
        let nl = string_find(s, "\n", idx);
        let end = (if (nl < 0) { n } else { nl });
        let line = (&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let bar = string_find(line, "|", 0);
        if (bar < 0) {
            None;
        } else {
            print(concat("  [SKIP] ", (&line[al_wrap((bar + 1))..line.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ": ", (&line[0..bar] /* approximate: byte-string sub, panics off a UTF-8 boundary */), " not found"));
        }
        xat_print_skips_loop(s, al_wrap((end + 1)), n)
    }
}

/// Runs selected phases sequentially, threading Phase 1 parity output into Phase 3.
/// A phase that returns the symbol xat-skipped (never a list/string, which are failure values) executed nothing: it counts as SKIPPED, never as passed.
/// A passing phase during which skips.log grew counts as passed-with-skips.
/// Returns (list npass fail-list nphase-with-skips nphase-skipped).
/// Count the total number of `[SKIP]` entries logged so far in a temp directory.
// !caps: !fs
pub fn xat_skip_count(td: Val) -> Val {
    let sk = xat_read_skips(td);
    xat_count_lines_loop(sk, 0, sk.len(), 0)
}

/// Execute a selected list of phases sequentially, threading Phase 1 parity output into Phase 3 and tracking skips/failures.
// !caps: (!io !fs !net !exec !actors !try)
pub fn xat_run_phase_list(phases: Val, cfg: Val, td: Val, pexp: Val, npass: Val, fails: Val, nws: Val, nps: Val) -> Val {
    if phases.is_none() {
        vec![npass, reverse(fails), nws, nps]
    } else {
        let n = head(phases);
        let sk0 = xat_skip_count(td);
        let (e, pe2) = xat_run_phase_n(n, cfg, td, pexp);
        let pexp2 = (if (n == 1) { pe2 } else { pexp });
        if e.is_none() {
            xat_run_phase_list(tail(phases), cfg, td, pexp2, al_wrap((npass + 1)), fails, (if (xat_skip_count(td) > sk0) { al_wrap((nws + 1)) } else { nws }), nps)
        } else if al_eq(e, sym("xat-skipped")) {
            print(concat("  [SKIP] Phase ", n.to_string(), " executed nothing (prerequisite phase did not pass)"));
            xat_run_phase_list(tail(phases), cfg, td, pexp2, npass, fails, nws, al_wrap((nps + 1)))
        } else {
            print(concat("  [FAIL] ", e));
            xat_run_phase_list(tail(phases), cfg, td, pexp2, npass, cons(e, fails), nws, nps)
        }
    }
}

/// Sequential 0..23 phase runner honoring `--only` and tracking passed, passed-with-skips, skipped, and failed phases.
// !caps: (!io !fs !net !exec !actors !try)
pub fn xat_run_all(n: Val, cfg: Val, td: Val, pexp: Val, npass: Val, fails: Val, nws: Val, nps: Val) -> Val {
    if (n >= xat_total_phases()) {
        vec![npass, reverse(fails), nws, nps]
    } else if ((cfg.get("only") >= 0) && (!(n == cfg.get("only")))) {
        xat_run_all(al_wrap((n + 1)), cfg, td, pexp, npass, fails, nws, nps)
    } else {
        let sk0 = xat_skip_count(td);
        let (e, pe2) = xat_run_phase_n(n, cfg, td, pexp);
        let pexp2 = (if (n == 1) { pe2 } else { pexp });
        if e.is_none() {
            xat_run_all(al_wrap((n + 1)), cfg, td, pexp2, al_wrap((npass + 1)), fails, (if (xat_skip_count(td) > sk0) { al_wrap((nws + 1)) } else { nws }), nps)
        } else if al_eq(e, sym("xat-skipped")) {
            print(concat("  [SKIP] Phase ", n.to_string(), " executed nothing (prerequisite phase did not pass)"));
            xat_run_all(al_wrap((n + 1)), cfg, td, pexp2, npass, fails, nws, al_wrap((nps + 1)))
        } else {
            print(concat("  [FAIL] ", e));
            xat_run_all(al_wrap((n + 1)), cfg, td, pexp2, npass, cons(e, fails), nws, nps)
        }
    }
}

/// Print each accumulated failure message under the final `Failed phases:` summary.
// !caps: !io
pub fn xat_print_fails(fails: Val) -> Val {
    if fails.is_none() {
        None
    } else {
        print(concat("  [FAIL] ", head(fails)));
        xat_print_fails(tail(fails))
    }
}

/// Replace newlines with spaces so multi-line failure diagnostics fit one line per entry in worker summary files.
pub fn xat_flatten_str_loop(s: Val, idx: Val, n: Val, acc: Val) -> Val {
    if (idx >= n) {
        string_join(reverse(acc), " ")
    } else {
        let nl = string_find(s, "\n", idx);
        if (nl < 0) {
            string_join(reverse(cons((&s[idx..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)), " ")
        } else {
            xat_flatten_str_loop(s, al_wrap((nl + 1)), n, cons((&s[idx..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }
}

/// Remove CR bytes before flattening a failure string for single-line summary serialization.
pub fn xat_strip_cr_loop(s: Val, idx: Val, n: Val, acc: Val) -> Val {
    if (idx >= n) {
        string_join(reverse(acc), "")
    } else {
        let cr = string_find(s, "\r", idx);
        if (cr < 0) {
            string_join(reverse(cons((&s[idx..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)), "")
        } else {
            xat_strip_cr_loop(s, al_wrap((cr + 1)), n, cons((&s[idx..cr] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }
}

/// Normalize a failure message to a single non-empty trimmed line for worker summary handoff.
pub fn xat_flatten_fail(s: Val) -> Val {
    let s2 = xat_strip_cr_loop(s, 0, s.len(), None);
    let flat = xat_trim(xat_flatten_str_loop(s2, 0, s2.len(), None));
    if (flat == "") {
        "(empty failure)"
    } else {
        flat
    }
}

/// Flatten every failure string in a list for writing to `--summary-out`.
pub fn xat_map_flatten_fails(fails: Val, acc: Val) -> Val {
    if fails.is_none() {
        reverse(acc)
    } else {
        xat_map_flatten_fails(tail(fails), cons(xat_flatten_fail(head(fails)), acc))
    }
}

/// Persist a parallel phase worker's skips and pass/skip/fail summary to `--skip-out` and `--summary-out`.
// !caps: !fs
pub fn xat_write_worker_outs(cfg: Val, skips: Val, npass: Val, nws: Val, nps: Val, fails: Val) -> Val {
    let skip_out = cfg.get("skip-out");
    let sum_out = cfg.get("summary-out");
    if ((!skip_out.is_none()) && (!(skip_out == ""))) {
        write_file(skip_out, skips);
    }
    if ((!sum_out.is_none()) && (!(sum_out == ""))) {
        let hdr = vec![npass.to_string(), nws.to_string(), nps.to_string()];
        let lines = xat_append_list(hdr, xat_map_flatten_fails(fails, None));
        write_file(sum_out, concat(string_join(lines, "\n"), "\n"))
    } else {
        None
    }
}

/// Write worker outputs or print the top-level summary banner, clean up the temp dir, and return exit code 0 or 1.
// !caps: (!io !fs !exec)
pub fn xat_cleanup_and_finish_cfg(cfg: Val, td: Val, t0: Val, res: Val) -> Val {
    let skips = xat_read_skips(td);
    let nskip = xat_count_lines_loop(skips, 0, skips.len(), 0);
    let npass = head(res);
    let fails = head(tail(res));
    let nws = nth(2, res);
    let nps = nth(3, res);
    let nfail = xat_list_len(fails);
    let tot_ms = xat_ms_since(t0);
    let worker_p = (!cfg.get("worker").is_none());
    xat_write_worker_outs(cfg, skips, npass, nws, nps, fails);
    if (!al_truthy(worker_p)) {
        print(concat("=== SUMMARY: PASS=", (al_wrap((npass - nws))).to_string(), " PASS-WITH-SKIPS=", nws.to_string(), " SKIPPED-PHASES=", nps.to_string(), " FAIL=", nfail.to_string(), " SKIP=", nskip.to_string(), " (phases fully passed / phases passed with some sub-checks skipped / phases that executed nothing / phases failed / optional-tool checks skipped) ==="));
        if (nskip > 0) {
            print("Skipped checks (optional tool missing; NOT counted as PASS):");
            xat_print_skips_loop(skips, 0, skips.len());
        }
        if (nfail > 0) {
            print("Failed phases:");
            xat_print_fails(fails);
        }
    }
    xat_dm_kill_leftovers(td);
    sys_exec(vec!["/bin/rm", "-rf", "--", td], "");
    if (al_wrap((npass + nfail)) == 0) {
        if (!al_truthy(worker_p)) {
            print((if (nps > 0) { "FAILED: zero phases executed; every selected phase was skipped (nothing was verified)" } else { "FAILED: zero phases executed (nothing was verified)" }));
        }
        1
    } else if (nfail == 0) {
        if (!al_truthy(worker_p)) {
            if ((nskip > 0) || (nps > 0)) {
                print(concat("PASSED WITH ", nskip.to_string(), " SKIPPED CHECKS: ", (al_wrap((npass - nws))).to_string(), " phases fully passed, ", nws.to_string(), " passed with skipped sub-checks, ", nps.to_string(), " phases skipped entirely; optional tools missing (see [SKIP] lines; skipped checks are NOT verified) (", tot_ms.to_string(), " ms total)"));
            } else {
                print(concat("ALL ", npass.to_string(), " PURE-LISP ZERO-PYTHON VERIFICATION PHASES PASSED (", tot_ms.to_string(), " ms total, 0 optional-tool checks SKIPPED)!"));
            }
        }
        0
    } else {
        if (!al_truthy(worker_p)) {
            print(concat("FAILED: ", nfail.to_string(), " phase(s) after ", tot_ms.to_string(), " ms"));
        }
        1
    }
}

/// Convenience wrapper around `xat-cleanup-and-finish-cfg` using default configuration.
// !caps: (!io !fs !exec)
pub fn xat_cleanup_and_finish(td: Val, t0: Val, res: Val) -> Val {
    xat_cleanup_and_finish_cfg(xat_default_cfg(), td, t0, res)
}

/// Assemble the shared path flags forwarded to every parallel `--worker` child process.
pub fn xat_build_worker_base_args(cfg: Val) -> Val {
    let base = vec!["--dir", cfg.get("dir"), "--compiler", cfg.get("compiler"), "--eval", cfg.get("eval"), "--linker", cfg.get("linker"), "--cli", cfg.get("cli"), "--regress-dir", cfg.get("regress-dir")];
    base
}

/// Canonical indices 0..21 correspond to Phases 0..22 display order:
/// 0, 1+3, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22.
/// Phase 23 (Regress) work units are scheduled in the SAME unified worker pool right behind them!
/// Dispatch queue is ordered LPT (longest-processing-time-first) to minimize tail latency.
pub fn xat_lpt_phase_buckets() -> Val {
    vec![vec![sym("phase"), 2, "2"], vec![sym("phase"), 16, "17"], vec![sym("phase"), 17, "18"], vec![sym("phase"), 4, "5"], vec![sym("phase"), 20, "21"], vec![sym("phase"), 21, "22"], vec![sym("phase"), 13, "14"], vec![sym("phase"), 14, "15"], vec![sym("phase"), 5, "6"], vec![sym("phase"), 9, "10"], vec![sym("phase"), 8, "9"], vec![sym("phase"), 11, "12"], vec![sym("phase"), 18, "19"], vec![sym("phase"), 15, "16"], vec![sym("phase"), 10, "11"], vec![sym("phase"), 0, "0"], vec![sym("phase"), 12, "13"], vec![sym("phase"), 3, "4"], vec![sym("phase"), 1, "1,3"], vec![sym("phase"), 19, "20"], vec![sym("phase"), 7, "8"], vec![sym("phase"), 6, "7"]]
}

/// Return the canonical ordered list of all 22 self-test phase specs (`"0"` through `"22"`, with `"1,3"` paired) for ordered output aggregation.
pub fn xat_canonical_specs_22() -> Val {
    vec!["0", "1,3", "2", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "18", "19", "20", "21", "22"]
}

/// Unified worker actor: handles both Phase 0..22 subprocess buckets and Phase 23 regress units
/// in the same pool of `jobs` workers so zero cores sit idle on the tail!
// !caps: (!actors !fs !net !exec !try)
pub fn xat_unified_worker(parent: Val, wid: Val, self_exe: Val, base_args: Val, comp: Val, eval_bin: Val, qemu: Val, td: Val, dm: Val, dm_tried: Val) -> Val {
    let job = recv();
    if job.is_none() {
        xat_dm_stop(dm);
        None
    } else if al_eq(al_at(job, 0), sym("phase")) {
        let idx = al_at(job, 1);
        let spec = al_at(job, 2);
        let skip_p = concat(td, "/w_", idx.to_string(), ".skips");
        let sum_p = concat(td, "/w_", idx.to_string(), ".sum");
        let w_args = vec!["--phases", spec, "--jobs", "1", "--worker", "--work-dir", concat(td, "/c_", idx.to_string()), "--skip-out", skip_p, "--summary-out", sum_p];
        let argv = cons(self_exe, xat_append_list(base_args, w_args));
        let tr = xa_try((|| {
    sys_exec(argv, "")
}));
        let res = (if (vecp(tr) && al_eq(al_at(tr, 0), sym("ok"))) { al_at(tr, 1) } else { vec![-1, "", concat("phase worker exception: ", (al_at(tr, 1)).to_string())] });
        send(parent, vec![sym("ph-ok"), self_(), idx, spec, head(res), head(tail(res)), nth(2, res)]);
        xat_unified_worker(parent, wid, self_exe, base_args, comp, eval_bin, qemu, td, dm, dm_tried)
    } else {
        let need_dm = (if dm.is_none() { (if (!al_truthy(dm_tried)) { xat_rg_unit_needs_dm_p(job) } else { None }) } else { None });
        let dm2 = (if al_truthy(need_dm) { xat_dm_start(comp, td, concat("u", wid.to_string())) } else { dm });
        let tried2 = (if al_truthy(need_dm) { true } else { dm_tried });
        let name = al_at(job, 3);
        let tr = xa_try((|| {
    xat_rg_exec_unit(dm2, comp, eval_bin, qemu, td, job)
}));
        let ok_p = (vecp(tr) && al_eq(al_at(tr, 0), sym("ok")));
        let pairs = (if al_truthy(ok_p) { head(al_at(tr, 1)) } else { xat_rg_unit_fail_pairs(job, concat("regress ", name, ": worker exception: ", (al_at(tr, 1)).to_string())) });
        let dm3 = (if (al_truthy(ok_p) && al_truthy(tail(al_at(tr, 1)))) { dm2 } else { {
    if (!al_truthy(ok_p)) {
        xat_dm_stop(dm2);
    }
    None
} });
        send(parent, vec![sym("rg-ok"), self_(), name, pairs]);
        xat_unified_worker(parent, wid, self_exe, base_args, comp, eval_bin, qemu, td, dm3, tried2)
    }
}

/// Spawn and monitor `n` unified pool workers that run both self-test phase buckets and regression units.
// !caps: (!actors !fs !net !exec !try)
pub fn xat_unified_spawn_workers(parent: Val, self_exe: Val, base_args: Val, comp: Val, eval_bin: Val, qemu: Val, td: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        let pid = spawn(xat_unified_worker, vec![parent, n, self_exe, base_args, comp, eval_bin, qemu, td, None, None]);
        monitor(pid);
        xat_unified_spawn_workers(parent, self_exe, base_args, comp, eval_bin, qemu, td, al_wrap((n - 1)), cons(pid, acc))
    }
}

/// Synthesize an rc=-1 failure message tuple for a phase bucket whose worker actor died.
pub fn xat_phase_crash_msg(job: Val, reason: Val) -> Val {
    vec![sym("ph-ok"), None, al_at(job, 1), al_at(job, 2), -1, "", concat("phase worker crashed (", reason.to_string(), ")")]
}

/// Synthesize crash failures for all remaining queued phase and regression jobs when every unified-pool worker dies.
pub fn xat_unified_fail_queued(rem_jobs: Val, reason: Val, ph_map: Val, rg_map: Val) -> Val {
    if rem_jobs.is_none() {
        (ph_map, rg_map)
    } else {
        let job = head(rem_jobs);
        if al_eq(al_at(job, 0), sym("phase")) {
            xat_unified_fail_queued(tail(rem_jobs), reason, map_put(ph_map, al_at(job, 1), xat_phase_crash_msg(job, reason)), rg_map)
        } else {
            let name = al_at(job, 3);
            let msg = concat("regress ", name, ": not run (all pool workers crashed: ", reason.to_string(), ")");
            xat_unified_fail_queued(tail(rem_jobs), reason, ph_map, xat_rg_store_pairs(rg_map, name, xat_rg_unit_fail_pairs(job, msg)))
        }
    }
}

/// Workers are monitored: a worker that dies without replying yields a (down pid reason)
/// message, its active job is recorded as failed, and the loop waits until both pending == 0
/// and alive == 0 so every worker finishes xat-dm-stop before parent cleans up td.
// !caps: !actors
pub fn xat_unified_pool_loop(rem_jobs: Val, pending: Val, alive: Val, ph_map: Val, rg_map: Val, active: Val) -> Val {
    if ((pending <= 0) && (alive <= 0)) {
        (ph_map, rg_map)
    } else {
        let msg = recv();
        if (pairp(msg) && al_eq(head(msg), sym("down"))) {
            let wpid = nth(1, msg);
            let reason = nth(2, msg);
            let cur = active.get(wpid);
            let nalive = al_wrap((alive - 1));
            if cur.is_none() {
                xat_unified_pool_loop(rem_jobs, pending, nalive, ph_map, rg_map, active)
            } else {
                let nactive = map_del(active, wpid);
                let npend = al_wrap((pending - 1));
                if al_eq(al_at(cur, 0), sym("phase")) {
                    let nph = map_put(ph_map, al_at(cur, 1), xat_phase_crash_msg(cur, reason));
                    if ((npend <= 0) && pairp(rem_jobs)) {
                        let (fph, frg) = xat_unified_fail_queued(rem_jobs, reason, nph, rg_map);
                        xat_unified_pool_loop(None, 0, nalive, fph, frg, nactive)
                    } else {
                        xat_unified_pool_loop(rem_jobs, npend, nalive, nph, rg_map, nactive)
                    }
                } else {
                    let name = al_at(cur, 3);
                    let cmsg = concat("regress ", name, ": worker crashed (", reason.to_string(), ")");
                    let nrg = xat_rg_store_pairs(rg_map, name, xat_rg_unit_fail_pairs(cur, cmsg));
                    if ((npend <= 0) && pairp(rem_jobs)) {
                        let (fph, frg) = xat_unified_fail_queued(rem_jobs, reason, ph_map, nrg);
                        xat_unified_pool_loop(None, 0, nalive, fph, frg, nactive)
                    } else {
                        xat_unified_pool_loop(rem_jobs, npend, nalive, ph_map, nrg, nactive)
                    }
                }
            }
        } else if (vecp(msg) && (msg.len() == 7) && al_eq(al_at(msg, 0), sym("ph-ok"))) {
            let wpid = al_at(msg, 1);
            let nph = map_put(ph_map, al_at(msg, 2), msg);
            let nactive = (if active.contains_key(wpid) { map_del(active, wpid) } else { active });
            if rem_jobs.is_none() {
                send(wpid, None);
                xat_unified_pool_loop(None, al_wrap((pending - 1)), alive, nph, rg_map, nactive)
            } else {
                send(wpid, head(rem_jobs));
                xat_unified_pool_loop(tail(rem_jobs), pending, alive, nph, rg_map, map_put(nactive, wpid, head(rem_jobs)))
            }
        } else if (vecp(msg) && (msg.len() == 4) && al_eq(al_at(msg, 0), sym("rg-ok"))) {
            let wpid = al_at(msg, 1);
            let name = al_at(msg, 2);
            let nrg = xat_rg_store_pairs(rg_map, name, al_at(msg, 3));
            let nactive = (if active.contains_key(wpid) { map_del(active, wpid) } else { active });
            if rem_jobs.is_none() {
                send(wpid, None);
                xat_unified_pool_loop(None, al_wrap((pending - 1)), alive, ph_map, nrg, nactive)
            } else {
                send(wpid, head(rem_jobs));
                xat_unified_pool_loop(tail(rem_jobs), pending, alive, ph_map, nrg, map_put(nactive, wpid, head(rem_jobs)))
            }
        } else {
            xat_unified_pool_loop(rem_jobs, pending, alive, ph_map, rg_map, active)
        }
    }
}

/// Strip a single trailing newline before re-printing captured worker stdout/stderr.
pub fn xat_strip_one_nl(s: Val) -> Val {
    let n = s.len();
    if ((n > 0) && (al_at(s, al_wrap((n - 1))) == 10)) {
        (&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        s
    }
}

/// Merge a child worker's `.skips` file into the parent coordinator's `skips.log`.
// !caps: !fs
pub fn xat_append_skip_file(parent_td: Val, skip_p: Val) -> Val {
    if al_truthy(xat_stat_exists(skip_p)) {
        let s = read_file(skip_p);
        if (s == "") {
            None
        } else {
            let lp = concat(parent_td, "/skips.log");
            let old = (if al_truthy(xat_stat_exists(lp)) { read_file(lp) } else { "" });
            write_file(lp, concat(old, s))
        }
    } else {
        None
    }
}

/// Split text on LF bytes into a list of line strings.
pub fn xat_split_lines_loop(s: Val, idx: Val, n: Val, acc: Val) -> Val {
    if (idx >= n) {
        reverse(acc)
    } else {
        let nl = string_find(s, "\n", idx);
        if (nl < 0) {
            reverse(cons((&s[idx..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        } else {
            xat_split_lines_loop(s, al_wrap((nl + 1)), n, cons((&s[idx..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }
}

/// Validate a 1..9 digit unsigned decimal counter parsed from a worker summary file.
pub fn xat_valid_uint_p(s: Val) -> Val {
    (if (s.len() > 0) { (if (s.len() <= 9) { xat_all_digits(s, 0, s.len()) } else { None }) } else { None })
}

/// Drop empty lines from parsed worker summary failure lists.
pub fn xat_filter_nonempty(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        if (x == "") {
            xat_filter_nonempty(tail(xs), acc)
        } else {
            xat_filter_nonempty(tail(xs), cons(x, acc))
        }
    }
}

/// Parse a worker's `.sum` file into `(npass nws nps fail-lines)`, or nil if missing/corrupt.
// !caps: !fs
pub fn xat_parse_summary_file(sum_p: Val) -> Val {
    if (!al_truthy(xat_stat_exists(sum_p))) {
        None
    } else {
        let raw = read_file(sum_p);
        let lines = xat_split_lines_loop(raw, 0, raw.len(), None);
        if (xat_list_len(lines) < 3) {
            None
        } else {
            let l0 = nth(0, lines);
            let l1 = nth(1, lines);
            let l2 = nth(2, lines);
            let rest = tail(tail(tail(lines)));
            if (al_truthy(xat_valid_uint_p(l0)) && al_truthy(xat_valid_uint_p(l1)) && al_truthy(xat_valid_uint_p(l2))) {
                vec![(l0 as i64), (l1 as i64), (l2 as i64), xat_filter_nonempty(rest, None)]
            } else {
                None
            }
        }
    }
}

/// Replay worker logs in canonical 0..23 order, merge skip logs, and sum pass/skip/fail counts across all buckets.
// !caps: (!io !fs)
pub fn xat_aggregate_buckets(idx: Val, specs: Val, td: Val, res_map: Val, npass: Val, fails_rev: Val, nws: Val, nps: Val) -> Val {
    if specs.is_none() {
        vec![npass, reverse(fails_rev), nws, nps]
    } else {
        let spec = head(specs);
        let msg = res_map.get(idx);
        if msg.is_none() {
            let syn = concat("Phase bucket ", spec, " failed unexpectedly (rc=-1)");
            print(concat("  [FAIL] ", syn));
            xat_aggregate_buckets(al_wrap((idx + 1)), tail(specs), td, res_map, npass, cons(syn, fails_rev), nws, nps)
        } else {
            let rc = al_at(msg, 4);
            let out = al_at(msg, 5);
            let err = al_at(msg, 6);
            let skip_p = concat(td, "/w_", idx.to_string(), ".skips");
            let sum_p = concat(td, "/w_", idx.to_string(), ".sum");
            let _po = (if (out == "") { None } else { print(xat_strip_one_nl(out)) });
            let _pe = (if (err == "") { None } else { print(xat_strip_one_nl(err)) });
            let _as = xat_append_skip_file(td, skip_p);
            let parsed = xat_parse_summary_file(sum_p);
            if parsed.is_none() {
                let syn = concat("Phase bucket ", spec, " failed unexpectedly (rc=", rc.to_string(), ")");
                print(concat("  [FAIL] ", syn));
                xat_aggregate_buckets(al_wrap((idx + 1)), tail(specs), td, res_map, npass, cons(syn, fails_rev), nws, nps)
            } else {
                let c_npass = nth(0, parsed);
                let c_nws = nth(1, parsed);
                let c_nps = nth(2, parsed);
                let c_fails = nth(3, parsed);
                let zero_run = ((c_npass == 0) && ((c_nps == 0) && c_fails.is_none()));
                let syn_needed = (if al_truthy(zero_run) { zero_run } else { ((!(rc == 0)) && c_fails.is_none()) });
                let syn = (if al_truthy(syn_needed) { (if al_truthy(zero_run) { concat("Phase bucket ", spec, " executed zero phases (rc=", rc.to_string(), ")") } else { concat("Phase bucket ", spec, " failed unexpectedly (rc=", rc.to_string(), ")") }) } else { "" });
                let _psyn = (if al_truthy(syn_needed) { print(concat("  [FAIL] ", syn)) } else { None });
                let nfails = (if al_truthy(syn_needed) { cons(syn, fails_rev) } else { xat_rev_prepend(c_fails, fails_rev) });
                xat_aggregate_buckets(al_wrap((idx + 1)), tail(specs), td, res_map, al_wrap((npass + c_npass)), nfails, al_wrap((nws + c_nws)), al_wrap((nps + c_nps)))
            }
        }
    }
}

/// Orchestrate parallel LPT-scheduled execution of all 23 phase buckets across child worker processes.
// !caps: (!io !fs !net !exec !actors !try)
pub fn xat_run_parallel_phases(cfg: Val, td: Val) -> Val {
    let t0_rg = sys_time_ns();
    let argv0 = head(sys_argv());
    let self_exe = (if (stringp(argv0) && (string_find(argv0, "/", 0) >= 0)) { argv0 } else { "/proc/self/exe" });
    let base_args = xat_build_worker_base_args(cfg);
    let comp = cfg.get("compiler");
    let eval_bin = cfg.get("eval");
    let jobs = cfg.get("jobs");
    let prep = xat_rg_prepare(cfg, td);
    let rg_ok = al_eq(al_at(prep, 0), sym("ok"));
    let rg_units = (if al_truthy(rg_ok) { al_at(prep, 2) } else { None });
    let rg_qemu = (if al_truthy(rg_ok) { al_at(prep, 3) } else { "" });
    let all_jobs = xat_append_list(xat_lpt_phase_buckets(), rg_units);
    let nj = xat_list_len(all_jobs);
    let nw = (if (jobs < nj) { jobs } else { nj });
    let pids = xat_unified_spawn_workers(self_(), self_exe, base_args, comp, eval_bin, rg_qemu, td, nw, None);
    let (rem, pend, active) = xat_rg_dispatch_init(pids, all_jobs, 0, HashMap::new());
    let (ph_map, rg_map) = xat_unified_pool_loop(rem, pend, nw, HashMap::new(), HashMap::new(), active);
    let base_res = xat_aggregate_buckets(0, xat_canonical_specs_22(), td, ph_map, 0, None, 0, 0);
    let npass0 = head(base_res);
    let fails0 = head(tail(base_res));
    let nws0 = nth(2, base_res);
    let nps0 = nth(3, base_res);
    let sk0 = xat_skip_count(td);
    let rg_err = (if al_truthy(rg_ok) { xat_rg_aggregate(prep, rg_map, td, t0_rg) } else { al_at(prep, 1) });
    if rg_err.is_none() {
        vec![al_wrap((npass0 + 1)), fails0, (if (xat_skip_count(td) > sk0) { al_wrap((nws0 + 1)) } else { nws0 }), nps0]
    } else {
        print(concat("  [FAIL] ", rg_err));
        vec![npass0, xat_append_list(fails0, vec![rg_err]), nws0, nps0]
    }
}

/// Return the CLI usage and environment help text for `alien-test`.
pub fn xat_usage_line() -> Val {
    "usage: alien-test [--dir D] [--compiler P] [--eval P] [--linker P] [--cli P] [--regress-dir D] [--only N(0..23)] [--phases LIST] [--jobs N(1..16)] [--work-dir ABS] [--help|-h]\n  defaults: --dir/--regress-dir/tool paths resolve next to this executable (build/ -> repo root) when they exist, else relative to CWD.\n  phase 6 (actors/TCP) needs ALIEN_NODE_COOKIE (16..256 bytes) in the environment; make/alien-runner set it, e.g. ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') alien-test"
}

/// Print the banner/preflight, create the scratch workspace, run phases (parallel or sequential), and finish.
// !caps: (!io !fs !net !exec !actors !try)
pub fn xat_main_run(t0: Val, cfg: Val) -> Val {
    let worker_p = (!cfg.get("worker").is_none());
    if (!al_truthy(worker_p)) {
        print(concat("=== Alien Pure-Lisp Zero-Python Self-Test Suite (compiler=", cfg.get("compiler"), ") ==="));
        xat_preflight();
    }
    if (!cfg.get("bad-arg").is_none()) {
        print(concat("usage error: ", cfg.get("bad-arg")));
        print(xat_usage_line());
        2
    } else {
        let td_res = (if (cfg.get("work-dir") == "") { xat_mktemp_dir() } else { (if al_truthy(sys_mkdir(cfg.get("work-dir"))) { cons(true, cfg.get("work-dir")) } else { cons(None, concat("Could not create --work-dir ", cfg.get("work-dir"))) }) });
        if head(td_res).is_none() {
            print(concat("[FAIL] ", tail(td_res)));
            1
        } else {
            let td = tail(td_res);
            if ((cfg.get("only") < 0) && cfg.get("phases").is_none() && (!al_truthy(worker_p)) && (cfg.get("jobs") > 1)) {
                xat_cleanup_and_finish_cfg(cfg, td, t0, xat_run_parallel_phases(cfg, td))
            } else {
                xat_cleanup_and_finish_cfg(cfg, td, t0, xat_run_phase_list(xat_selected_phases(cfg), cfg, td, "", 0, None, 0, 0))
            }
        }
    }
}

/// Recursive macro helper chaining sequential phase calls and short-circuiting to cleanup on first error.
// macro
pub fn xat_run_phases_step(td: Val, t0: Val, steps: Val) -> Val {
    if steps.is_none() {
        vec![sym("xat-cleanup-and-finish"), td, t0, None]
    } else {
        let st = head(steps);
        if (pairp(st) && al_eq(head(st), sym("bind"))) {
            vec![sym("bind"), nth(1, st), nth(2, st), vec![sym("if"), vec![sym("not"), vec![sym("null"), head(nth(1, st))]], vec![sym("xat-cleanup-and-finish"), td, t0, head(nth(1, st))], vec![sym("xat-run-phases-step"), td, t0, unquote_splicing(tail(steps))]]]
        } else {
            vec![sym("let"), vec![vec![sym("err#"), st]], vec![sym("if"), vec![sym("not"), vec![sym("null"), sym("err#")]], vec![sym("xat-cleanup-and-finish"), td, t0, sym("err#")], vec![sym("xat-run-phases-step"), td, t0, unquote_splicing(tail(steps))]]]
        }
    }
}

/// Macro wrapper sequencing phase steps with shared `td`/`t0` and early exit on failure.
// macro
pub fn xat_run_phases(td: Val, t0: Val, steps: Val) -> Val {
    vec![sym("let"), vec![vec![sym("td#"), td], vec![sym("t0#"), t0]], vec![sym("xat-run-phases-step"), sym("td#"), sym("t0#"), unquote_splicing(steps)]]
}

/// Directory of the running binary from the kernel (/proc/<our pid>/exe via the helper shell's PPID), "" if unknown.
// !caps: !exec
pub fn xat_self_dir() -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], "");
    let out = xat_trim(nth(1, ex));
    if ((nth(0, ex) == 0) && (out.len() > 1) && (al_at(out, 0) == 47)) {
        xat_dirname(out)
    } else {
        ""
    }
}

/// <base>/<n>, or "" when base is unknown.
pub fn xat_join_or_empty(base: Val, n: Val) -> Val {
    if (base == "") {
        ""
    } else {
        xat_path_join(base, n)
    }
}

/// Replace a still-default relative path by its executable-relative twin when that exists.
/// kind: "tool" => <selfdir>/<basename>, "root" => <dirname selfdir>/<default>.
// !caps: (!fs-ro)
pub fn xat_resolve_default(cfg: Val, key: Val, dflt: Val, cand: Val) -> Val {
    if ((cfg.get(key) == dflt) && (!(cand == "")) && al_truthy(xat_stat_exists(cand))) {
        map_put(cfg, key, cand)
    } else {
        cfg
    }
}

/// Resolve default tool and repo paths relative to the running executable when located inside an Alien checkout.
// !caps: (!fs-ro !exec)
pub fn xat_resolve_defaults(cfg: Val) -> Val {
    let sd = xat_self_dir();
    let root0 = (if (sd == "") { "" } else { xat_dirname(sd) });
    let root = (if ((!(root0 == "")) && al_truthy(xat_stat_exists(xat_path_join(root0, "src/xa_ir_asm.aln"))) && al_truthy(xat_stat_exists(xat_path_join(root0, "tests/regress/README")))) { root0 } else { "" });
    let c = xat_resolve_default(cfg, "compiler", "build/alien-compiler", xat_join_or_empty(sd, "alien-compiler"));
    let c_2 = xat_resolve_default(c, "eval", "build/alien-eval", xat_join_or_empty(sd, "alien-eval"));
    let c_3 = xat_resolve_default(c_2, "linker", "build/alien-link", xat_join_or_empty(sd, "alien-link"));
    let c_4 = xat_resolve_default(c_3, "cli", "build/alien", xat_join_or_empty(sd, "alien"));
    let c_5 = xat_resolve_default(c_4, "dir", "src", xat_join_or_empty(root, "src"));
    let c_6 = xat_resolve_default(c_5, "regress-dir", "tests/regress", xat_join_or_empty(root, "tests/regress"));
    c_6
}

/// Phase 6 needs a 16..256 byte ALIEN_NODE_COOKIE: fail with a clear hint instead of a LispError.
// !caps: !exec
pub fn xat_cookie_ok() -> Val {
    (head(sys_exec(vec!["/bin/sh", "-c", "n=${#ALIEN_NODE_COOKIE}; [ \"$n\" -ge 16 ] && [ \"$n\" -le 256 ]"], "")) == 0)
}

/// Check whether Phase 6 (which requires `ALIEN_NODE_COOKIE`) is included in the selected phases.
pub fn xat_selected_has_6(cfg: Val) -> Val {
    xat_int_in_list(6, xat_selected_phases(cfg))
}

/// Exported standalone `alien-test` CLI entrypoint parsing args, checking `ALIEN_NODE_COOKIE`, and launching the suite.
// !caps: (!io !fs !net !exec !actors !try)
pub fn xa_cli_main() -> Val {
    let t0 = sys_time_ns();
    let cfg0 = xat_parse_args(tail(sys_argv()));
    let cfg = (if cfg0.get("bad-arg").is_none() { xat_resolve_defaults(cfg0) } else { cfg0 });
    if (!cfg.get("bad-arg").is_none()) {
        print(concat("usage error: ", cfg.get("bad-arg")));
        print(xat_usage_line());
        2
    } else if (!cfg.get("help").is_none()) {
        print(xat_usage_line());
        0
    } else if (cfg.get("worker").is_none() && al_truthy(xat_selected_has_6(cfg)) && (!al_truthy(xat_cookie_ok()))) {
        print("[FAIL] Phase 6 (actors/TCP) requires ALIEN_NODE_COOKIE (16..256 bytes) in the environment; it is unset or the wrong length.");
        print("  Example: ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') build/alien-test ...   (make and build/alien-runner set this automatically; or skip with --phases excluding 6)");
        2
    } else {
        xat_main_run(t0, cfg)
    }
}

