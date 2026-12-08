// [Alien pure view (rust) | 15 fns, 0 structs | 7 effectful]
// effects: sys-exec=3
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Count CPUs visible to this process, not the caller's OpenMP thread request. Fall back to serial if unknown.
// local
// !caps: (!fs-ro !exec)
fn xal_st_cpus() -> i64 {
    if (!al_truthy(&(xal_executable_p("/usr/bin/nproc")))) {
        1
    } else {
        let ex = sys_exec(vec!["/bin/sh", "-c", "unset OMP_NUM_THREADS OMP_THREAD_LIMIT; exec /usr/bin/nproc"], "");
        let raw = xal_trim_right(nth(1, ex));
        let nbytes = raw.len();
        if ((head(ex) == 0) &&
            (nbytes > 0) &&
            (nbytes <= 9) &&
            al_truthy(&(xal_all_digits(raw, 0, nbytes)))) {
            let n = (raw as i64);
            if (n > 0) {
                n
            } else {
                1
            }
        } else {
            1
        }
    }
}

/// Resolves Lean, selects serial or parallel self-test execution, and prints the summary banner with elapsed time.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_self_test_in(opts: HashMap<String, Val>, tmp_dir: String) -> i64 {
    let t0 = sys_time_ns();
    let lean_bin = xal_resolve_lean(al_map_get_or(opts, "lean", None));
    let cpus = (if lean_bin.is_none() { 1 } else { xal_st_cpus() });
    let cap = (if (cpus >= 48) { 16 } else { 8 });
    let njobs = xal_min2(cpus, xal_min2(cap, al_map_get_or(opts, "jobs", 12)));
    let threads = xal_min2(3, al_wrap(al_div(xal_min2(24, cpus), njobs)));
    let pre_ok = if al_truthy(&(xal_st_prelude_opaque())) {
        (if al_truthy(&(xal_st_t18c_lean_erasure())) { xal_st_mv_boxing() } else { None })
    } else {
        None
    };
    let res = if al_truthy(&(pre_ok)) {
        xal_run_self_test_suites(lean_bin, tmp_dir, njobs, threads)
    } else {
        cons(None, 0)
    };
    let all_ok = head(res);
    let skips = tail(res);
    let ms = xal_format_ms((sys_time_ns() - t0));
    print(concat("SELF-TEST ", (if (!al_truthy(&(all_ok))) { "FAILED" } else { (if (skips > 0) { concat("PASSED WITH ", skips.to_string(), " SKIPPED CHECKS (suite-level; lean not found; not counted as PASS)") } else { "ALL PASSED" }) }), " in ", ms, " ms"));
    if al_truthy(&(all_ok)) {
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
    print("  --roots <a,b,...>    Extract only these definitions and their callees (module-qualified names optional)");
    print("  --emit-prelude       Emit standalone shared AlienPrelude.lean module");
    print("  --import-prelude     Import shared AlienPrelude instead of inlining the prelude");
    print("  --lean <path>        Explicit lean4 binary path for --self-test");
    print("  --jobs <N>           Requested Lean workers for --self-test (1..16; capped at 8 on narrower hosts)");
    print("  --stats              Print LEAN stats line");
    print("  --self-test          Extract suite & verify live with Lean 4 kernel (0 sorry)");
    print("  --help, -h           Show this help message");
    0
}

/// Default to a wide-host worker request; execution applies the affinity and thread caps.
pub fn xal_default_opts() -> HashMap<String, Val> {
    map_put(map_put(HashMap::new(), "module", "AlienExtracted"), "jobs", 12)
}

/// Consumes a required string argument following a CLI flag and resumes argument parsing.
pub fn xal_take_str(flag: String, rest: XalStrlist, opts: HashMap<String, Val>, key: String) -> XalRespair {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag))
    } else {
        xal_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))
    }
}

/// Parses and bounds-checks the `--jobs` worker count string as an integer in `1..16`.
pub fn xal_parse_jobs_str(s: String) -> Val {
    let n = s.len();
    if ((n == 0) || (!(al_truthy(&(xal_all_digits(s, 0, n)))))) {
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
pub fn xal_take_jobs(rest: XalStrlist, opts: HashMap<String, Val>) -> XalRespair {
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
pub fn xal_parse_args_loop(args: XalStrlist, opts: HashMap<String, Val>) -> XalRespair {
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
        } else if (a == "--roots") {
            xal_take_str(a, rest, opts, "roots")
        } else if (a == "--emit-prelude") {
            xal_parse_args_loop(rest, map_put(opts, "emit-prelude", true))
        } else if (a == "--import-prelude") {
            xal_parse_args_loop(rest, map_put(opts, "import-prelude", true))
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
    concat("LEAN defuns=", dcnt.to_string(), " pure_ok=", (if al_truthy(&(pure_ok)) { "t" } else { "nil" }), " lean_lines=", lcnt.to_string(), " ms=", ms.to_string())
}

/// Splits a `--roots` value at commas, dropping empty segments.
// local
fn xal_split_commas(s: String, i: i64, start: i64, acc: Vec<String>) -> Vec<String> {
    if (i == s.len()) {
        reverse(
            if (i > start) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            }
        )
    } else if (al_at(s, i) == 44) {
        xal_split_commas(s, al_wrap((i + 1)), al_wrap((i + 1)), if (i > start) {
            cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        })
    } else {
        xal_split_commas(s, al_wrap((i + 1)), start, acc)
    }
}

/// Parses for `--roots` slicing: the f64 check runs now, the non-UTF-8 check after pruning (xal-roots-prune).
// local
fn xal_parse_lisp_for_roots(src: String) -> XalRespair {
    let r = try_parse_lisp(src);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        cons(None, concat("parse error: ", (al_at(r, 1)).to_string()))
    } else if al_truthy(&(xal_has_f64_p(vec![al_at(r, 1)]))) {
        cons(
            None,
            "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)"
        )
    } else {
        cons(true, al_at(r, 1))
    }
}

/// Reads an Alien source file, extracts it to Lean 4, writes to `--out` or stdout, and optionally prints stats.
// !caps: (!io !fs)
pub fn xal_run_extract_file(opts: HashMap<String, Val>) -> i64 {
    let in_path = al_map_get_or(opts, "file", None);
    if in_path.is_none() {
        xal_err("missing --file <in.aln> (or pass --self-test / --help)")
    } else if (!al_truthy(&(xal_regular_file_p(in_path)))) {
        xal_err(concat("input file not found: ", in_path))
    } else {
        let t0 = sys_time_ns();
        let roots_s = al_map_get_or(opts, "roots", None);
        let roots = (if roots_s.is_none() { None } else { xal_split_commas(roots_s, 0, 0, None) });
        let src = read_file(in_path);
        let pres = (if ((!roots_s.is_none()) && roots.is_none()) { cons(None, "--roots needs at least one name") } else { (if roots.is_none() { xal_parse_lisp_guarded(src) } else { xal_parse_lisp_for_roots(src) }) });
        if head(pres).is_none() {
            xal_err(concat("parse error in ", in_path, ": ", tail(pres)))
        } else {
            let mod_name = al_map_get_or(opts, "module", "AlienExtracted");
            let out_path = al_map_get_or(opts, "out", None);
            let want_stats = al_map_get_or(opts, "stats", None);
            let (ok, res, dcnt, lcnt) = xal_translate_program_roots(
    xal_t18c_lean_erase_forms(tail(pres), None),
    mod_name,
    (if al_truthy(&(opts.get("import-prelude"))) { sym("open") } else { None }),
    roots
);
            if ok.is_none() {
                xal_err(res)
            } else {
                let ms = xal_ms_since(t0);
                let st_line = xal_format_stats(dcnt, true, lcnt, ms);
                if (!out_path.is_none()) {
                    write_file(out_path, res);
                    if al_truthy(&(want_stats)) {
                        print(st_line);
                    }
                } else {
                    xal_write_stdout(res);
                    if al_truthy(&(want_stats)) {
                        xal_write_stderr(concat(st_line, "\n"));
                    }
                }
                0
            }
        }
    }
}

/// Emits the standalone shared AlienPrelude.lean module to `--out` or stdout.
// local
// !caps: (!io !fs)
fn xal_run_emit_prelude(opts: HashMap<String, Val>) -> i64 {
    let out_path = al_map_get_or(opts, "out", None);
    let res = xal_emit_prelude_standalone();
    if (!out_path.is_none()) {
        write_file(out_path, res);
    } else {
        xal_write_stdout(res);
    }
    0
}

/// Exported `alien-lean` CLI entrypoint dispatching `--help`, `--self-test`, `--emit-prelude`, and single-file Lean 4 extraction.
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
            if al_truthy(&(opts.get("help"))) {
                xal_print_help()
            } else if al_truthy(&(opts.get("self-test"))) {
                xal_run_self_test(opts)
            } else if al_truthy(&(opts.get("emit-prelude"))) {
                xal_run_emit_prelude(opts)
            } else {
                xal_run_extract_file(opts)
            }
        }
    }
}

