// [Alien pure view (rust) | 53 fns, 0 structs | 24 effectful]
// effects: sys-exec=7, spawn=1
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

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
    if ((v.len() > 0) &&
        (v.len() <= 2) &&
        al_truthy(&(xat_all_digits(v, 0, v.len()))) &&
        ((v as i64) < 24)) {
        map_put(cfg, "only", (v as i64))
    } else {
        map_put(cfg, "bad-arg", concat("--only expects a phase number 0..23, got '", xat_trunc(v, 40), "'"))
    }
}

/// Validate and store `--jobs N` (strictly 1..64).
pub fn xat_parse_jobs(cfg: Val, v: Val) -> Val {
    if ((v.len() > 0) && (v.len() <= 2) && al_truthy(&(xat_all_digits(v, 0, v.len())))) {
        let n = (v as i64);
        if ((n >= 1) && (n <= 64)) {
            map_put(cfg, "jobs", n)
        } else {
            map_put(cfg, "bad-arg", concat("--jobs expects an integer 1..64, got '", xat_trunc(v, 40), "'"))
        }
    } else {
        map_put(cfg, "bad-arg", concat("--jobs expects an integer 1..64, got '", xat_trunc(v, 40), "'"))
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
    let tok = if (c < 0) {
        s
    } else {
        (&s[0..c] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    };
    if (!((tok.len() > 0) &&
        (tok.len() <= 2) &&
        al_truthy(&(xat_all_digits(tok, 0, tok.len()))) &&
        ((tok as i64) < 24))) {
        cons(concat("--phases expects comma-separated numbers 0..23, got '", xat_trunc(s, 40), "'"), None)
    } else {
        let p = (tok as i64);
        if al_truthy(&(xat_int_in_list(p, acc))) {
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
    if (args.is_none() || al_truthy(&(cfg.get("bad-arg")))) {
        cfg
    } else {
        let a = head(args);
        let rem = tail(args);
        if (al_truthy(&(member(
                a,
                vec![
                    "--dir",
                    "--compiler",
                    "--eval",
                    "--linker",
                    "--cli",
                    "--only",
                    "--phases",
                    "--jobs",
                    "--skip-out",
                    "--summary-out",
                    "--work-dir",
                    "--regress-dir"
                ]
            ))) &&
            (rem.is_none() ||
                (head(rem) == "") ||
                al_truthy(&(xat_startswith(head(rem), "--"))) ||
                (head(rem) == "-h"))) {
            map_put(cfg, "bad-arg", concat("missing value for ", a))
        } else if ((a == "--dir") && pairp(rem)) {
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
        } else if (a == "--skip-bootstrap") {
            xat_parse_args_loop(rem, map_put(cfg, "skip-bootstrap", true))
        } else if ((a == "--skip-out") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), map_put(cfg, "skip-out", head(rem)))
        } else if ((a == "--summary-out") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), map_put(cfg, "summary-out", head(rem)))
        } else if ((a == "--work-dir") && pairp(rem)) {
            xat_parse_args_loop(tail(rem), if ((head(rem).len() > 1) && (al_at(head(rem), 0) == 47)) {
                map_put(cfg, "work-dir", head(rem))
            } else {
                map_put(cfg, "bad-arg", concat("--work-dir expects an absolute path, got '", xat_trunc(head(rem), 60), "'"))
            })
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
    if (!cfg.get("bad-arg").is_none()) {
        cfg
    } else if ((cfg.get("only") >= 0) && (!cfg.get("phases").is_none())) {
        map_put(cfg, "bad-arg", "--only and --phases cannot be combined")
    } else if ((!cfg.get("skip-bootstrap").is_none()) && (cfg.get("only") == 2)) {
        map_put(cfg, "bad-arg", "--skip-bootstrap cannot be combined with --only 2")
    } else {
        cfg
    }
}

/// Create a private 0700 run directory under the requested parent or the system temp root.
// !caps: !exec
pub fn xat_mktemp_dir(parent: Val) -> Val {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            concat("PATH=/usr/bin:/bin; umask 077; d=$1; ", "if [ -n \"$d\" ]; then mkdir -p \"$d\" || exit 1; else d=${TMPDIR:-/tmp}; fi; ", "case $d in /*) ;; *) d=$PWD/$d ;; esac; mktemp -d \"$d/xa_self_test.XXXXXXXX\""),
            "sh",
            parent
        ],
        ""
    );
    let rc = nth(0, ex);
    let td = xat_rstrip_nl(nth(1, ex));
    if ((rc == 0) && (td.len() > 0) && (al_at(td, 0) == 47)) {
        cons(true, td)
    } else {
        cons(None, concat("Could not create private temp dir: ", xat_trim(nth(2, ex))))
    }
}

/// Run the native phase subset and mark Linux-only or otherwise unported coverage separately.
// !caps: (!io !fs !exec)
pub fn xat_darwin_phase(n: Val, cfg: Val, td: Val) -> Val {
    let phase = n.to_string();
    let label = concat("Phase ", phase, ": Linux ELF/kernel or unported fixtures");
    append_file(xat_path_join(td, "skips.log"), concat("Darwin|", label, "\n"));
    if (!(al_truthy(&(xat_int_in_list(n, vec![1, 6, 7, 8, 9, 17, 18, 19, 21]))))) {
        sym("xat-skipped")
    } else {
        let root = xat_sl_root(cfg.get("dir"));
        let cwd = sys_getcwd();
        let r = sys_exec(
            vec![
                "/bin/sh",
                "-c",
                "cd \"$1\" || exit; shift; exec \"$@\"",
                "sh",
                root,
                "build/alien-run",
                "--lib-dir",
                "lib",
                "tests/multi_target/darwin_portable_test.aln",
                "--",
                phase,
                td,
                xat_dm_abs(cfg.get("compiler"), cwd),
                xat_dm_abs(cfg.get("eval"), cwd),
                xat_dm_abs(cfg.get("cli"), cwd)
            ],
            ""
        );
        if (head(tail(r)) == "") {
            None;
        } else {
            print(xat_rstrip_nl(head(tail(r))));
        }
        if (head(r) == 0) {
            None
        } else {
            concat("Darwin Phase ", phase, " failed (rc=", head(r).to_string(), "): ", nth(2, r))
        }
    }
}

/// Dispatch phase index 0..23, using the native Mach-O subset instead of executing Linux ELF fixtures on Darwin.
// !caps: (!io !fs !net !exec !actors !try)
pub fn xat_run_phase_n(n: Val, cfg: Val, td: Val, pexp: Val) -> Val {
    if (n == 0) {
        (xat_run_phase0(cfg), pexp)
    } else if al_truthy(&(cfg.get("darwin"))) {
        (xat_darwin_phase(n, cfg, td), pexp)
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

/// Ensure phase 1 produces its parity data before phase 3 when both are requested.
pub fn xat_order_phase_deps(phases: Val, defer_3: Val) -> Val {
    if phases.is_none() {
        None
    } else if (head(phases) == 1) {
        if al_truthy(&(defer_3)) {
            cons(1, cons(3, tail(phases)))
        } else {
            phases
        }
    } else if ((head(phases) == 3) && al_truthy(&(xat_int_in_list(1, tail(phases))))) {
        xat_order_phase_deps(tail(phases), true)
    } else {
        cons(head(phases), xat_order_phase_deps(tail(phases), defer_3))
    }
}

/// Determine the phase list to run from `--only`, `--phases`, or all 24 phases by default.
pub fn xat_selected_phases(cfg: Val) -> Val {
    if (cfg.get("only") >= 0) {
        vec![cfg.get("only")]
    } else if (!cfg.get("phases").is_none()) {
        xat_order_phase_deps(cfg.get("phases"), None)
    } else {
        xat_all_phase_nums()
    }
}

/// Pretty-print each `tool|label` record from `skips.log` in the final test summary (tool "=": a forwarded child skip,
/// printed verbatim).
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
            let tool = (&line[0..bar] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let label = (&line[al_wrap((bar + 1))..line.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            print(concat("  [SKIP] ", label, (if (tool == "Darwin") { " on Darwin" } else { (if (tool == "=") { "" } else { concat(": ", tool, " not found") }) })));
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
        let (e, pe2) = if ((n == 2) && (!cfg.get("skip-bootstrap").is_none())) {
    {
        xat_skip("=", "Phase 2: omitted via --skip-bootstrap", td);
        (sym("xat-skipped"), pexp)
    }
} else {
    xat_run_phase_n(n, cfg, td, pexp)
};
        let pexp2 = (if (n == 1) { pe2 } else { pexp });
        if e.is_none() {
            xat_run_phase_list(tail(phases), cfg, td, pexp2, al_wrap((npass + 1)), fails, (if (xat_skip_count(td) > sk0) { al_wrap((nws + 1)) } else { nws }), nps)
        } else if al_eq(e, sym("xat-skipped")) {
            print(concat("  [SKIP] Phase ", n.to_string(), " executed nothing"));
            xat_run_phase_list(tail(phases), cfg, td, pexp2, npass, fails, nws, al_wrap((nps + 1)))
        } else {
            print(concat("  [FAIL] ", e));
            xat_run_phase_list(tail(phases), cfg, td, pexp2, npass, cons(e, fails), nws, nps)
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
            string_join(
                reverse(cons((&s[idx..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)),
                " "
            )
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
            string_join(
                reverse(cons((&s[idx..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)),
                ""
            )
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
    if (!al_truthy(&(worker_p))) {
        print(concat("=== SUMMARY: PASS=", (al_wrap((npass - nws))).to_string(), " PASS-WITH-SKIPS=", nws.to_string(), " SKIPPED-PHASES=", nps.to_string(), " FAIL=", nfail.to_string(), " SKIP=", nskip.to_string(), " (phases fully passed / phases passed with some sub-checks skipped / phases that executed nothing / phases failed / optional-tool checks skipped) ==="));
        if (nskip > 0) {
            print("Skipped checks (NOT counted as PASS):");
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
        if (!al_truthy(&(worker_p))) {
            print(
                if (nps > 0) {
                    "FAILED: zero phases executed; every selected phase was skipped (nothing was verified)"
                } else {
                    "FAILED: zero phases executed (nothing was verified)"
                }
            );
        }
        1
    } else if (nfail == 0) {
        if (!al_truthy(&(worker_p))) {
            if ((nskip > 0) || (nps > 0)) {
                print(concat("PASSED WITH ", nskip.to_string(), " SKIPPED CHECKS: ", (al_wrap((npass - nws))).to_string(), " phases fully passed, ", nws.to_string(), " passed with skipped sub-checks, ", nps.to_string(), " phases skipped entirely (see [SKIP] lines; skipped checks are NOT verified) (", tot_ms.to_string(), " ms total)"));
            } else {
                print(concat("ALL ", npass.to_string(), " PURE-LISP ZERO-PYTHON VERIFICATION PHASES PASSED (", tot_ms.to_string(), " ms total, 0 optional-tool checks SKIPPED)!"));
            }
        }
        0
    } else {
        if (!al_truthy(&(worker_p))) {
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
    let base = vec![
        "--dir",
        cfg.get("dir"),
        "--compiler",
        cfg.get("compiler"),
        "--eval",
        cfg.get("eval"),
        "--linker",
        cfg.get("linker"),
        "--cli",
        cfg.get("cli"),
        "--regress-dir",
        cfg.get("regress-dir")
    ];
    base
}

/// Canonical indices 0..21 correspond to Phases 0..22 display order:
/// 0, 1+3, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22.
/// Phase 23 (Regress) work units are scheduled in the SAME unified worker pool right behind them!
/// Dispatch queue is ordered LPT (longest-processing-time-first) to minimize tail latency.
pub fn xat_lpt_phase_buckets() -> Val {
    vec![
        vec![sym("phase"), 5, "6"],
        vec![sym("phase"), 16, "17"],
        vec![sym("phase"), 17, "18"],
        vec![sym("phase"), 20, "21"],
        vec![sym("phase"), 2, "2"],
        vec![sym("phase"), 21, "22"],
        vec![sym("phase"), 14, "15"],
        vec![sym("phase"), 12, "13"],
        vec![sym("phase"), 4, "5"],
        vec![sym("phase"), 10, "11"],
        vec![sym("phase"), 11, "12"],
        vec![sym("phase"), 8, "9"],
        vec![sym("phase"), 18, "19"],
        vec![sym("phase"), 9, "10"],
        vec![sym("phase"), 13, "14"],
        vec![sym("phase"), 0, "0"],
        vec![sym("phase"), 15, "16"],
        vec![sym("phase"), 19, "20"],
        vec![sym("phase"), 3, "4"],
        vec![sym("phase"), 1, "1,3"],
        vec![sym("phase"), 6, "7"],
        vec![sym("phase"), 7, "8"]
    ]
}

/// Filter Phase 2 bucket out of LPT list when --skip-bootstrap is set.
pub fn xat_filter_lpt_buckets(buckets: Val, skip_boot: Val) -> Val {
    if buckets.is_none() {
        None
    } else if (al_truthy(&(skip_boot)) && (al_at(head(buckets), 2) == "2")) {
        xat_filter_lpt_buckets(tail(buckets), skip_boot)
    } else {
        cons(head(buckets), xat_filter_lpt_buckets(tail(buckets), skip_boot))
    }
}

/// Return the canonical ordered list of all 22 self-test phase specs (`"0"` through `"22"`, with `"1,3"` paired) for ordered output aggregation.
pub fn xat_canonical_specs_22() -> Val {
    vec![
        "0",
        "1,3",
        "2",
        "4",
        "5",
        "6",
        "7",
        "8",
        "9",
        "10",
        "11",
        "12",
        "13",
        "14",
        "15",
        "16",
        "17",
        "18",
        "19",
        "20",
        "21",
        "22"
    ]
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
        let w_args = vec![
            "--phases",
            spec,
            "--jobs",
            "1",
            "--worker",
            "--work-dir",
            concat(td, "/c_", idx.to_string()),
            "--skip-out",
            skip_p,
            "--summary-out",
            sum_p
        ];
        let argv = cons(self_exe, xat_append_list(base_args, w_args));
        let tr = xa_try(
            (|| {
                sys_exec(argv, "")
            })
        );
        let res = if (vecp(tr) && al_eq(al_at(tr, 0), sym("ok"))) {
            al_at(tr, 1)
        } else {
            vec![-1, "", concat("phase worker exception: ", (al_at(tr, 1)).to_string())]
        };
        send(parent, vec![sym("ph-ok"), self_(), idx, spec, head(res), head(tail(res)), nth(2, res)]);
        xat_unified_worker(parent, wid, self_exe, base_args, comp, eval_bin, qemu, td, dm, dm_tried)
    } else {
        let need_dm = if dm.is_none() {
            (if (!al_truthy(&(dm_tried))) { xat_rg_unit_needs_dm_p(job) } else { None })
        } else {
            None
        };
        let dm2 = (if al_truthy(&(need_dm)) { xat_dm_start(comp, td, concat("u", wid.to_string())) } else { dm });
        let tried2 = (if al_truthy(&(need_dm)) { true } else { dm_tried });
        let name = al_at(job, 3);
        let tr = xa_try(
            (|| {
                xat_rg_exec_unit(dm2, comp, eval_bin, qemu, td, job)
            })
        );
        let ok_p = (vecp(tr) && al_eq(al_at(tr, 0), sym("ok")));
        let pairs = if al_truthy(&(ok_p)) {
            head(al_at(tr, 1))
        } else {
            xat_rg_unit_fail_pairs(
                job,
                concat("regress ", name, ": worker exception: ", (al_at(tr, 1)).to_string())
            )
        };
        let dm3 = if (al_truthy(&(ok_p)) && al_truthy(&(tail(al_at(tr, 1))))) {
            dm2
        } else {
            {
                if (!al_truthy(&(ok_p))) {
                    xat_dm_stop(dm2);
                }
                None
            }
        };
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
        let pid = spawn(
            xat_unified_worker,
            vec![parent, n, self_exe, base_args, comp, eval_bin, qemu, td, None, None]
        );
        monitor(pid);
        xat_unified_spawn_workers(parent, self_exe, base_args, comp, eval_bin, qemu, td, al_wrap((n - 1)), cons(pid, acc))
    }
}

/// Synthesize an rc=-1 failure message tuple for a phase bucket whose worker actor died.
pub fn xat_phase_crash_msg(job: Val, reason: Val) -> Val {
    vec![
        sym("ph-ok"),
        None,
        al_at(job, 1),
        al_at(job, 2),
        -1,
        "",
        concat("phase worker crashed (", reason.to_string(), ")")
    ]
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
            if rem_jobs.is_none() {
                send(wpid, None);
                xat_unified_pool_loop(None, al_wrap((pending - 1)), alive, ph_map, nrg, map_del(active, wpid))
            } else {
                send(wpid, head(rem_jobs));
                xat_unified_pool_loop(tail(rem_jobs), pending, alive, ph_map, nrg, map_put(active, wpid, head(rem_jobs)))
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
    if al_truthy(&(xat_stat_exists(skip_p))) {
        let s = read_file(skip_p);
        if (s == "") {
            None
        } else {
            let lp = concat(parent_td, "/skips.log");
            let old = (if al_truthy(&(xat_stat_exists(lp))) { read_file(lp) } else { "" });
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
    if (s.len() > 0) {
        (if (s.len() <= 9) { xat_all_digits(s, 0, s.len()) } else { None })
    } else {
        None
    }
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
    if (!al_truthy(&(xat_stat_exists(sum_p)))) {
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
            if (al_truthy(&(xat_valid_uint_p(l0))) &&
                al_truthy(&(xat_valid_uint_p(l1))) &&
                al_truthy(&(xat_valid_uint_p(l2)))) {
                vec![(l0 as i64), (l1 as i64), (l2 as i64), xat_filter_nonempty(rest, None)]
            } else {
                None
            }
        }
    }
}

/// Replay worker logs in canonical 0..23 order (honoring skip-boot for bucket 2), merge skip logs, and sum pass/skip/fail counts.
// !caps: (!io !fs)
pub fn xat_aggregate_buckets_sb(idx: Val, specs: Val, td: Val, res_map: Val, skip_boot: Val, npass: Val, fails_rev: Val, nws: Val, nps: Val) -> Val {
    if (pairp(specs) && al_truthy(&(skip_boot)) && (head(specs) == "2")) {
        print("  [SKIP] Phase 2 omitted via --skip-bootstrap");
        xat_skip("=", "Phase 2: omitted via --skip-bootstrap", td);
        xat_aggregate_buckets_sb(al_wrap((idx + 1)), tail(specs), td, res_map, skip_boot, npass, fails_rev, nws, al_wrap((nps + 1)))
    } else if specs.is_none() {
        vec![npass, reverse(fails_rev), nws, nps]
    } else {
        let one = xat_aggregate_buckets(idx, vec![head(specs)], td, res_map, npass, fails_rev, nws, nps);
        xat_aggregate_buckets_sb(al_wrap((idx + 1)), tail(specs), td, res_map, skip_boot, head(one), reverse(head(tail(one))), nth(2, one), nth(3, one))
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
                let syn_needed = (if al_truthy(&(zero_run)) { zero_run } else { ((!(rc == 0)) && c_fails.is_none()) });
                let syn = if al_truthy(&(syn_needed)) {
                    if al_truthy(&(zero_run)) {
                        concat("Phase bucket ", spec, " executed zero phases (rc=", rc.to_string(), ")")
                    } else {
                        concat("Phase bucket ", spec, " failed unexpectedly (rc=", rc.to_string(), ")")
                    }
                } else {
                    ""
                };
                let _psyn = (if al_truthy(&(syn_needed)) { print(concat("  [FAIL] ", syn)) } else { None });
                let nfails = if al_truthy(&(syn_needed)) {
                    cons(syn, fails_rev)
                } else {
                    xat_rev_prepend(c_fails, fails_rev)
                };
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
    let rg_units = (if al_truthy(&(rg_ok)) { al_at(prep, 2) } else { None });
    let rg_qemu = (if al_truthy(&(rg_ok)) { al_at(prep, 3) } else { "" });
    let skip_boot = (!cfg.get("skip-bootstrap").is_none());
    let all_jobs = xat_append_list(xat_filter_lpt_buckets(xat_lpt_phase_buckets(), skip_boot), rg_units);
    let nj = xat_list_len(all_jobs);
    let nw = (if (jobs < nj) { jobs } else { nj });
    let pids = xat_unified_spawn_workers(self_(), self_exe, base_args, comp, eval_bin, rg_qemu, td, nw, None);
    let (rem, pend, active) = xat_rg_dispatch_init(pids, all_jobs, 0, HashMap::new());
    let (ph_map, rg_map) = xat_unified_pool_loop(rem, pend, nw, HashMap::new(), HashMap::new(), active);
    let base_res = xat_aggregate_buckets_sb(0, xat_canonical_specs_22(), td, ph_map, skip_boot, 0, None, 0, 0);
    let npass0 = head(base_res);
    let fails0 = head(tail(base_res));
    let nws0 = nth(2, base_res);
    let nps0 = nth(3, base_res);
    let sk0 = xat_skip_count(td);
    let rg_err = (if al_truthy(&(rg_ok)) { xat_rg_aggregate(prep, rg_map, td, t0_rg) } else { al_at(prep, 1) });
    if rg_err.is_none() {
        vec![
            al_wrap((npass0 + 1)),
            fails0,
            (if (xat_skip_count(td) > sk0) { al_wrap((nws0 + 1)) } else { nws0 }),
            nps0
        ]
    } else {
        print(concat("  [FAIL] ", rg_err));
        vec![npass0, xat_append_list(fails0, vec![rg_err]), nws0, nps0]
    }
}

/// Return the CLI usage and environment help text for `alien-test`.
pub fn xat_usage_line() -> Val {
    "usage: alien-test [--dir D] [--compiler P] [--eval P] [--linker P] [--cli P] [--regress-dir D] [--only N(0..23)] [--phases LIST] [--jobs N(1..64)] [--skip-bootstrap] [--work-dir ABS] [--help|-h]\n  --work-dir is a parent for per-run scratch; existing contents are preserved.\n  defaults: --dir/--regress-dir/tool paths resolve next to this executable (build/ -> repo root) when they exist, else relative to CWD.\n  phase 6 (actors/TCP) needs ALIEN_NODE_COOKIE (16..256 bytes) in the environment; make/alien-runner set it, e.g. ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') alien-test"
}

/// Print the banner/preflight, create the scratch workspace, run phases (parallel or sequential), and finish.
// !caps: (!io !fs !net !exec !actors !try)
pub fn xat_main_run(t0: Val, cfg: Val) -> Val {
    let worker_p = (!cfg.get("worker").is_none());
    if (!al_truthy(&(worker_p))) {
        print(concat("=== Alien Pure-Lisp Zero-Python Self-Test Suite (compiler=", cfg.get("compiler"), ") ==="));
        xat_preflight();
    }
    if (!cfg.get("bad-arg").is_none()) {
        print(concat("usage error: ", cfg.get("bad-arg")));
        print(xat_usage_line());
        2
    } else {
        let td_res = xat_mktemp_dir(cfg.get("work-dir"));
        if head(td_res).is_none() {
            print(concat("[FAIL] ", tail(td_res)));
            1
        } else {
            let td = tail(td_res);
            if ((cfg.get("only") < 0) &&
                cfg.get("phases").is_none() &&
                (!al_truthy(&(worker_p))) &&
                (!al_truthy(&(cfg.get("darwin")))) &&
                (cfg.get("jobs") > 1)) {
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

/// Find the executable directory via Linux procfs, else argv/PATH and bounded BSD readlink resolution.
// !caps: (!io !exec)
pub fn xat_self_dir() -> Val {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            concat("xat_path=$PATH; PATH=/usr/bin:/bin; p=$(readlink \"/proc/$PPID/exe\" 2>/dev/null); xat_proc=$p; ", "if [ -z \"$p\" ]; then p=$1; case $p in */*) ;; *) p=$(PATH=$xat_path command -v \"$p\") || exit 1 ;; esac; fi; case $p in /*) ;; *) p=$PWD/$p ;; esac; ", "i=0; while [ -L \"$p\" ]; do [ \"$i\" -lt 40 ] || exit 1; q=$(readlink \"$p\") || exit 1; case $q in /*) p=$q ;; *) p=${p%/*}/$q ;; esac; i=$((i+1)); done; ", "[ -n \"$xat_proc\" ] || { [ -f \"$p\" ] && [ -x \"$p\" ] || exit 1; }; CDPATH= cd -P \"${p%/*}/.\" && pwd -P"),
            "_",
            head(sys_argv())
        ],
        ""
    );
    let out = xat_rstrip_nl(nth(1, ex));
    if ((nth(0, ex) == 0) && (out.len() > 0) && (al_at(out, 0) == 47)) {
        out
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
    if ((cfg.get(key) == dflt) && (!(cand == "")) && al_truthy(&(xat_stat_exists(cand)))) {
        map_put(cfg, key, cand)
    } else {
        cfg
    }
}

/// Resolve default tool and repo paths relative to the running executable when located inside an Alien checkout.
// !caps: (!io !fs-ro !exec)
pub fn xat_resolve_defaults(cfg: Val) -> Val {
    let sd = xat_self_dir();
    let root0 = (if (sd == "") { "" } else { xat_dirname(sd) });
    let root = if ((!(root0 == "")) &&
            al_truthy(&(xat_stat_exists(xat_path_join(root0, "src/xa_ir_asm.aln")))) &&
            al_truthy(&(xat_stat_exists(xat_path_join(root0, "tests/regress/README"))))) {
        root0
    } else {
        ""
    };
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
    (head(sys_exec(
        vec!["/bin/sh", "-c", "n=${#ALIEN_NODE_COOKIE}; [ \"$n\" -ge 16 ] && [ \"$n\" -le 256 ]"],
        ""
    )) == 0)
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
    let cfg = if cfg0.get("bad-arg").is_none() {
        map_put(xat_resolve_defaults(cfg0), "darwin", (head(tail(sys_exec(vec!["uname", "-sm"], ""))) == "Darwin arm64\n"))
    } else {
        cfg0
    };
    if (!cfg.get("bad-arg").is_none()) {
        print(concat("usage error: ", cfg.get("bad-arg")));
        print(xat_usage_line());
        2
    } else if (!cfg.get("help").is_none()) {
        print(xat_usage_line());
        0
    } else if ((!al_truthy(&(cfg.get("darwin")))) &&
        cfg.get("worker").is_none() &&
        al_truthy(&(xat_selected_has_6(cfg))) &&
        (!al_truthy(&(xat_cookie_ok())))) {
        print("[FAIL] Phase 6 (actors/TCP) requires ALIEN_NODE_COOKIE (16..256 bytes) in the environment; it is unset or the wrong length.");
        print("  Example: ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') build/alien-test ...   (make and build/alien-runner set this automatically; or skip with --phases excluding 6)");
        2
    } else {
        xat_main_run(t0, cfg)
    }
}

