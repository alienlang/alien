// [Alien pure view (rust) | 175 fns, 0 structs | 90 effectful]
// effects: sys-exec=1, spawn=1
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
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

use exp::str as s;

use exp::cli as cli;

use exp::sh as sh;

use exp::testkit as tk;

/// List of string tokens (argv, lines, file paths, tool names).
pub type XrtStrList = Vec<String>;

/// Fixed-arity command result triple #(rc stdout stderr).
pub type XrtCmdRes = (i64, String, String);

/// Timed job execution result #(rc stdout stderr elapsed-ms).
pub type XrtJobRes = (i64, String, String, i64);

/// Immutable runner accounting state #(fails-rev skipped-rev skiplines-rev capture-p captured-rev).
pub type XrtState = (XrtStrList, XrtStrList, XrtStrList, bool, XrtStrList);

/// Tagged job specification #(kind label log-save payload).
pub type XrtJob = (Symbol, String, String, Val);

/// Indexed actor-wave work item #(idx job).
pub type XrtIdxJob = (i64, XrtJob);

/// Map from string keys to boolean membership flags.
pub type XrtStrSet = HashMap<String, bool>;

/// Map from worker actor PID to boolean live-monitor membership.
pub type XrtPidSet = HashMap<Pid, bool>;

/// Map from worker actor PID to its active indexed job item.
pub type XrtActiveMap = HashMap<Pid, XrtIdxJob>;

/// Map from 0-based submission index to settled timed job result.
pub type XrtResMap = HashMap<i64, XrtJobRes>;

/// Immutable runner configuration map.
pub type XrtCfg = HashMap<String, Val>;

/// Convert a dynamic exp.sh ExecRes vector into a statically checked #(rc stdout stderr) tuple.
pub fn xrt_as_cmd_res(r: Vec<Val>) -> XrtCmdRes {
    vec![al_at(r, 0), al_at(r, 1), al_at(r, 2)]
}

/// Write non-empty text to stdout without adding a duplicate trailing newline.
// !caps: !io
pub fn xrt_write_stdout(text: String) -> Val {
    let n = text.len();
    if (n == 0) {
        None
    } else if (al_at(text, al_wrap((n - 1))) == 10) {
        print((&text[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        print(text)
    }
}

/// Write non-empty text to stderr via print-err without adding a duplicate trailing newline.
// !caps: !io
pub fn xrt_write_stderr(text: String) -> Val {
    let n = text.len();
    if (n == 0) {
        None
    } else if (al_at(text, al_wrap((n - 1))) == 10) {
        print_err((&text[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        print_err(text)
    }
}

/// Combine captured stdout and stderr strings without gluing adjacent lines when stdout lacks a trailing LF.
pub fn xrt_combine_output(out: String, err: String) -> String {
    if (err.len() == 0) {
        out
    } else if (out.len() == 0) {
        err
    } else if (al_at(out, al_wrap((out.len() - 1))) == 10) {
        concat(out, err)
    } else {
        concat(out, "\n", err)
    }
}

/// Check whether a string contains no unsafe control bytes (CR, LF, NUL) or '..' path segments.
pub fn xrt_safe_home_p(home: Val) -> Val {
    (
        stringp(home) &&
        (
            (home.len() > 0) &&
            (
                (al_at(home, 0) == 47) &&
                (
                    (bytes_find_byte(home, 0, 0) < 0) &&
                    (
                        (bytes_find_byte(home, 0, 10) < 0) &&
                        (
                            (bytes_find_byte(home, 0, 13) < 0) &&
                            ((!(al_truthy(&(s::ends_with(home, "/.."))))) && (!(al_truthy(&(s::contains(home, "/../"))))))
                        )
                    )
                )
            )
        )
    )
}

/// Build the augmented PATH including rootless user tool directories.
pub fn xrt_augment_path(home: Val, base_path: Val) -> Val {
    let base = (if stringp(base_path) { base_path } else { "/usr/bin:/bin" });
    if (!al_truthy(&(xrt_safe_home_p(home)))) {
        base
    } else {
        s::join_nonempty(
            vec![
                concat(home, "/.local/bin"),
                concat(home, "/.local/lean4/bin"),
                concat(home, "/.elan/bin"),
                concat(home, "/.cargo/bin"),
                base
            ],
            ":"
        )
    }
}

/// Test whether dir looks like an Alien repository root containing compiler sources and CLI tool.
// !caps: !fs-ro
pub fn xrt_repo_root_p(dir: Val) -> Val {
    if stringp(dir) {
        if (dir.len() > 0) {
            if al_truthy(&(sh::file_p(sh::path_join(dir, "src/xa_ir_asm.aln")))) {
                sh::file_p(sh::path_join(dir, "tools/xa_cli.aln"))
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

/// Walk upward from dir (bounded to 16 levels) to locate an enclosing Alien repository root, or nil.
// !caps: !fs-ro
pub fn xrt_walk_up_repo(dir: Option<String>, depth: i64) -> Option<String> {
    if (dir.is_none() || (depth <= 0)) {
        None
    } else if al_truthy(&(xrt_repo_root_p(dir))) {
        dir
    } else {
        let parent = sh::dirname(dir);
        if (parent == dir) {
            None
        } else {
            xrt_walk_up_repo(parent, al_wrap((depth - 1)))
        }
    }
}

/// Scan colon-separated absolute PATH directories in order for an executable regular file matching name.
// !caps: !fs-ro
pub fn xrt_which_in_dirs(name: String, dirs: XrtStrList) -> Option<String> {
    if dirs.is_none() {
        None
    } else {
        let d = head(dirs);
        if ((d.len() == 0) || (!(al_at(d, 0) == 47))) {
            xrt_which_in_dirs(name, tail(dirs))
        } else {
            let p = sh::path_join(d, name);
            if (al_truthy(&(sh::file_p(p))) && al_truthy(&(sh::exec_p(p)))) {
                p
            } else {
                xrt_which_in_dirs(name, tail(dirs))
            }
        }
    }
}

/// Locate a bare executable strictly along search-path in PATH precedence order with zero forks.
// !caps: !fs-ro
pub fn xrt_which_in_path(name: Val, search_path: Val) -> Option<String> {
    if ((!stringp(name)) ||
        (name.len() == 0) ||
        (name == ".") ||
        (name == "..") ||
        al_truthy(&(s::contains(name, "/")))) {
        None
    } else if ((!stringp(search_path)) || (search_path.len() == 0)) {
        None
    } else {
        xrt_which_in_dirs(name, s::split_char(search_path, ":"))
    }
}

/// Resolve the canonical path of the running executable via /proc/self/exe with PATH/slash-safe argv0 fallback.
// !caps: (!fs-ro !exec)
pub fn xrt_self_exe(argv0: String, base_path: String) -> String {
    let lnk = sys_readlink("/proc/self/exe");
    if (stringp(lnk) && (lnk.len() > 1) && (al_at(lnk, 0) == 47) && al_truthy(&(sh::file_p(lnk)))) {
        lnk
    } else if ((argv0.len() > 0) && al_truthy(&(s::contains(argv0, "/")))) {
        let rp = sh::realpath(argv0);
        if (stringp(rp) && al_truthy(&(sh::file_p(rp)))) {
            rp
        } else {
            ""
        }
    } else if (argv0.len() > 0) {
        let hit = xrt_which_in_path(argv0, base_path);
        if (!hit.is_none()) {
            hit
        } else {
            ""
        }
    } else {
        ""
    }
}

/// Detect the Alien repository root from ALIEN_REPO_ROOT, CWD, ALIEN_SCRIPT_PATH ancestors, executable ancestors, or CWD ancestors.
// !caps: !fs-ro
pub fn xrt_detect_repo_root(env_repo: Option<String>, cur_dir: String, self_exe: String, env_script: Option<String>) -> String {
    let d_sp = (if ((!env_script.is_none()) && (env_script.len() > 0)) { sh::dirname(env_script) } else { "" });
    let d1 = (if (self_exe.len() > 0) { sh::dirname(self_exe) } else { "" });
    if ((!env_repo.is_none()) && (env_repo.len() > 0) && al_truthy(&(xrt_repo_root_p(env_repo)))) {
        env_repo
    } else if al_truthy(&(xrt_repo_root_p(cur_dir))) {
        cur_dir
    } else {
        let from_sp = (if (d_sp.len() > 0) { xrt_walk_up_repo(d_sp, 16) } else { None });
        if (!from_sp.is_none()) {
            from_sp
        } else {
            let from_exe = (if (d1.len() > 0) { xrt_walk_up_repo(d1, 16) } else { None });
            if (!from_exe.is_none()) {
                from_exe
            } else {
                let up = xrt_walk_up_repo(cur_dir, 16);
                if (!up.is_none()) {
                    up
                } else {
                    cur_dir
                }
            }
        }
    }
}

/// Test whether path is a non-symlink regular file with at least one read permission bit via sys-lstat.
// !caps: !fs-ro
pub fn xrt_plain_reg_file_p(path: Val) -> Val {
    if ((!stringp(path)) || (path.len() == 0)) {
        None
    } else {
        let st = sys_lstat(path);
        (
            (!st.is_none()) &&
            (
                (!(al_truthy(&(nth(3, st))))) &&
                (((nth(2, st) & 61440) == 32768) && (!((nth(2, st) & 292) == 0)))
            )
        )
    }
}

/// Filter sys-readdir entries (excluding hidden dotfiles) by prefix, suffix, exclusion, and regular-file status.
// !caps: !fs-ro
pub fn xrt_filter_dir_files(abs_dir: Val, rel_dir: Val, entries: Val, pfx: Val, sfx: Val, excl: Val, acc: Val) -> Val {
    if entries.is_none() {
        s::sort_strings(acc)
    } else {
        let nm = head(entries);
        if ((nm.len() > 0) &&
            (!(al_at(nm, 0) == 46)) &&
            ((pfx.len() == 0) || al_truthy(&(s::starts_with(nm, pfx)))) &&
            ((sfx.len() == 0) || al_truthy(&(s::ends_with(nm, sfx)))) &&
            (excl.is_none() || (!(nm == excl))) &&
            al_truthy(&(sh::file_p(sh::path_join(abs_dir, nm))))) {
            xrt_filter_dir_files(abs_dir, rel_dir, tail(entries), pfx, sfx, excl, cons(sh::path_join(rel_dir, nm), acc))
        } else {
            xrt_filter_dir_files(abs_dir, rel_dir, tail(entries), pfx, sfx, excl, acc)
        }
    }
}

/// List sorted repo-relative regular files under rel-dir matching optional prefix, suffix, and exclusion.
// !caps: !fs-ro
pub fn xrt_list_matching_files(repo_root: Val, rel_dir: Val, pfx: Val, sfx: Val, excl: Val) -> Val {
    let abs_dir = sh::path_join(repo_root, rel_dir);
    if (!al_truthy(&(sh::dir_p(abs_dir)))) {
        None
    } else {
        xrt_filter_dir_files(abs_dir, rel_dir, sys_readdir(abs_dir), pfx, sfx, excl, None)
    }
}

/// Parse NUL-delimited /proc/self/environ into a map keeping only keys in want-set (zero forks).
// local
fn xrt_parse_proc_env_loop(buf: String, pos: i64, n: i64, want: XrtStrSet, acc: HashMap<String, String>) -> HashMap<String, String> {
    if (pos >= n) {
        acc
    } else {
        let nul = bytes_find_byte(buf, pos, 0);
        let end = (if (nul < 0) { n } else { nul });
        let eqp = bytes_find_byte(buf, pos, 61);
        if ((eqp > pos) && (eqp < end)) {
            let k = (&buf[pos..eqp] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if want.contains_key(k) {
                xrt_parse_proc_env_loop(buf, al_wrap((end + 1)), n, want, map_put(acc, k, (&buf[al_wrap((eqp + 1))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
            } else {
                xrt_parse_proc_env_loop(buf, al_wrap((end + 1)), n, want, acc)
            }
        } else {
            xrt_parse_proc_env_loop(buf, al_wrap((end + 1)), n, want, acc)
        }
    }
}

/// Build a membership map from a list of environment variable names.
// local
fn xrt_str_list_to_set(xs: XrtStrList, acc: XrtStrSet) -> XrtStrSet {
    if xs.is_none() {
        acc
    } else {
        xrt_str_list_to_set(tail(xs), map_put(acc, head(xs), true))
    }
}

/// Read requested environment variables directly from /proc/self/environ without forking, falling back to exp.sh/getenv-many.
// local
// !caps: (!fs-ro !exec !try)
fn xrt_getenv_many(names: XrtStrList) -> HashMap<String, String> {
    let r = xa_try(
        (|| -> String {
            read_file("/proc/self/environ")
        })
    );
    if (vecp(r) && al_eq(al_at(r, 0), sym("ok"))) {
        let buf = al_at(r, 1);
        xrt_parse_proc_env_loop(buf, 0, buf.len(), xrt_str_list_to_set(names, Map::new()), Map::new())
    } else {
        sh::getenv_many(names)
    }
}

/// Load runner environment variables without forking when procfs is available and construct the immutable config map.
// !caps: (!fs-ro !exec !try)
pub fn xrt_build_config(argv0: Val) -> Val {
    let envm = xrt_getenv_many(vec![
        "HOME",
        "PATH",
        "ALIEN_TEST_JOBS",
        "ALIEN_DEPS_DONE",
        "CC",
        "MAKE",
        "FULL_A64_COMPILER",
        "ALIEN_REPO_ROOT",
        "ALIEN_SCRIPT_PATH",
        "OMP_NUM_THREADS",
        "OMP_THREAD_LIMIT"
    ]);
    let cur = sys_getcwd();
    let home = (if envm.contains_key("HOME") { envm.get("HOME") } else { "" });
    let base_path = (if envm.contains_key("PATH") { envm.get("PATH") } else { "/usr/bin:/bin" });
    let aug_path = xrt_augment_path(home, base_path);
    let self_exe = xrt_self_exe(argv0, aug_path);
    let env_repo = (if envm.contains_key("ALIEN_REPO_ROOT") { envm.get("ALIEN_REPO_ROOT") } else { None });
    let env_script = (if envm.contains_key("ALIEN_SCRIPT_PATH") { envm.get("ALIEN_SCRIPT_PATH") } else { None });
    let repo = xrt_detect_repo_root(env_repo, cur, self_exe, env_script);
    let script_path = s::join_nonempty(vec![sh::path_join(repo, "build"), aug_path], ":");
    let cc_val = (if envm.contains_key("CC") { envm.get("CC") } else { "cc" });
    let make_val = (if envm.contains_key("MAKE") { envm.get("MAKE") } else { "make" });
    let full_a64 = if (envm.contains_key("FULL_A64_COMPILER") && (envm.get("FULL_A64_COMPILER").len() > 0)) {
        envm.get("FULL_A64_COMPILER")
    } else {
        "1"
    };
    let deps_done = (envm.contains_key("ALIEN_DEPS_DONE") && (envm.get("ALIEN_DEPS_DONE").len() > 0));
    let has_env_jobs = envm.contains_key("ALIEN_TEST_JOBS");
    let env_jobs = (if al_truthy(&(has_env_jobs)) { envm.get("ALIEN_TEST_JOBS") } else { None });
    let has_omp_env = (
        (envm.contains_key("OMP_NUM_THREADS") && (envm.get("OMP_NUM_THREADS").len() > 0)) ||
        (envm.contains_key("OMP_THREAD_LIMIT") && (envm.get("OMP_THREAD_LIMIT").len() > 0))
    );
    let need_cd = (!(cur == repo));
    HashMap::from([
        ("repo", repo),
        ("cwd", cur),
        ("need-cd", need_cd),
        ("self-exe", self_exe),
        ("home", home),
        ("aug-path", aug_path),
        ("script-path", script_path),
        ("cc", cc_val),
        ("make", make_val),
        ("full-a64", full_a64),
        ("deps-done", deps_done),
        ("has-env-jobs", has_env_jobs),
        ("env-jobs", env_jobs),
        ("has-omp-env", has_omp_env)
    ])
}

/// Declare CLI option specs parsed by exp.cli (keeping jobs as string for strict 1..9999 validation).
pub fn xrt_cli_specs() -> Val {
    vec![
        vec!["jobs", sym("str"), "-j", None, "Max parallel jobs (1..9999; default auto 1..8)"],
        vec!["gc-size", sym("str"), None, None, "Runtime GC nursery size in bytes (ELF _start flag)"],
        vec!["gc-thresh", sym("str"), None, None, "Runtime GC threshold in bytes (ELF _start flag)"],
        vec!["fast", sym("flag"), None, None, "Run the default AlienWeb suite (web only)"],
        vec!["full", sym("flag"), None, None, "Include long fuzz and DST suites (web only)"]
    ]
}

/// Format the concise usage string plus exp.cli option details.
pub fn xrt_usage_text(prog: Val) -> Val {
    let p = (if (stringp(prog) && (prog.len() > 0)) { prog } else { "alien-runner" });
    concat("usage: ", p, " [-j N|--jobs N] [deps|test|web|examples|verify|all|fuzz|summary-selftest]\n\n", cli::format_usage(p, "Native Alien test, examples, and verification runner.", xrt_cli_specs()))
}

/// Scan past leading '0' bytes in an all-digit string, returning the index of the first non-zero digit.
pub fn xrt_skip_zeros(raw: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        n
    } else if (al_at(raw, i) == 48) {
        xrt_skip_zeros(raw, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Strictly validate a jobs string (digits only, 1..9999 after stripping leading zeros) without huge-int noise.
pub fn xrt_validate_jobs(raw: Val) -> Val {
    if ((!stringp(raw)) || (!al_truthy(&(s::digits_p(raw))))) {
        cli::err(concat("ERROR: invalid jobs value '", (if stringp(raw) { raw } else { "" }), "' (expected positive integer >= 1)"))
    } else {
        let n = raw.len();
        let nz = xrt_skip_zeros(raw, 0, n);
        let norm = (&raw[nz..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let nl = norm.len();
        if (nl > 4) {
            cli::err(concat("ERROR: invalid jobs value '", raw, "' (expected positive integer 1..9999)"))
        } else if (nl == 0) {
            cli::err(concat("ERROR: invalid jobs value '", raw, "' (expected positive integer >= 1)"))
        } else {
            let v = string_to_number(norm);
            if (v < 1) {
                cli::err(concat("ERROR: invalid jobs value '", raw, "' (expected positive integer >= 1)"))
            } else {
                cli::ok(v)
            }
        }
    }
}

/// Strictly validate a --gc-size or --gc-thresh value (unsigned decimal integer 0..4294967296).
pub fn xrt_validate_gc_opt(flag: Val, raw: Val) -> Val {
    if raw.is_none() {
        cli::ok(None)
    } else if ((!stringp(raw)) || (!al_truthy(&(s::digits_p(raw))))) {
        cli::err(concat("ERROR: invalid value '", (if stringp(raw) { raw } else { "" }), "' for '", flag, "' (expected integer 0..4294967296)"))
    } else {
        let n = raw.len();
        let nz = xrt_skip_zeros(raw, 0, n);
        let norm = (&raw[nz..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if (norm.len() == 0) {
            cli::ok(0)
        } else if (norm.len() > 10) {
            cli::err(concat("ERROR: invalid value '", raw, "' for '", flag, "' (expected integer 0..4294967296)"))
        } else {
            let v = string_to_number(norm);
            if (v > 4294967296) {
                cli::err(concat("ERROR: invalid value '", raw, "' for '", flag, "' (expected integer 0..4294967296)"))
            } else {
                cli::ok(v)
            }
        }
    }
}

/// Reject `--gc-size=...` or `--gc-thresh=...` forms before `--` because ELF `_start` only accepts space-separated values.
pub fn xrt_check_raw_gc_eq(args: Val) -> Val {
    if args.is_none() {
        cli::ok(true)
    } else if (head(args) == "--") {
        cli::ok(true)
    } else if (al_truthy(&(s::starts_with(head(args), "--gc-size="))) ||
        al_truthy(&(s::starts_with(head(args), "--gc-thresh=")))) {
        cli::err(concat("ERROR: unsupported syntax '", head(args), "' (use space-separated --gc-size N / --gc-thresh N)"))
    } else {
        xrt_check_raw_gc_eq(tail(args))
    }
}

/// Parse comma-separated strictly ascending Linux CPU range tokens (e.g. "0,2-3") into inclusive (lo . hi) pairs, or nil on invalid syntax.
// local
fn xrt_parse_cpu_range_list(parts: XrtStrList, prev_hi: i64, acc: Vec<(i64, i64)>) -> Option<Vec<(i64, i64)>> {
    if parts.is_none() {
        if acc.is_none() {
            None
        } else {
            reverse(acc)
        }
    } else {
        let seg = s::trim(head(parts));
        let dash = s::index_of(seg, "-");
        if (seg.len() == 0) {
            None
        } else if (dash < 0) {
            if al_truthy(&(s::digits_p(seg))) {
                let v = string_to_number(seg);
                if ((v >= 0) && (v <= 65536) && (v > prev_hi)) {
                    xrt_parse_cpu_range_list(tail(parts), v, cons(cons(v, v), acc))
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            let lo_s = (&seg[0..dash] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let hi_s = (&seg[al_wrap((dash + 1))..seg.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if ((lo_s.len() > 0) &&
                (hi_s.len() > 0) &&
                al_truthy(&(s::digits_p(lo_s))) &&
                al_truthy(&(s::digits_p(hi_s)))) {
                let lo = string_to_number(lo_s);
                let hi = string_to_number(hi_s);
                if ((lo >= 0) && (hi >= lo) && (hi <= 65536) && (lo > prev_hi)) {
                    xrt_parse_cpu_range_list(tail(parts), hi, cons(cons(lo, hi), acc))
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Sum the number of CPUs covered by a list of inclusive (lo . hi) ranges.
// local
fn xrt_sum_cpu_ranges(rs: Vec<(i64, i64)>, acc: i64) -> i64 {
    if rs.is_none() {
        acc
    } else {
        let r = head(rs);
        xrt_sum_cpu_ranges(tail(rs), al_wrap((acc + al_wrap((al_wrap((tail(r) - head(r))) + 1)))))
    }
}

/// Count CPUs in the intersection of two sorted disjoint inclusive (lo . hi) range lists in O(|a| + |b|).
// local
fn xrt_intersect_cpu_ranges(a: Vec<(i64, i64)>, b: Vec<(i64, i64)>, acc: i64) -> i64 {
    if (a.is_none() || b.is_none()) {
        acc
    } else {
        let ra = head(a);
        let rb = head(b);
        let alo = head(ra);
        let ahi = tail(ra);
        let blo = head(rb);
        let bhi = tail(rb);
        let lo = (if (alo > blo) { alo } else { blo });
        let hi = (if (ahi < bhi) { ahi } else { bhi });
        let add = (if (lo <= hi) { al_wrap((al_wrap((hi - lo)) + 1)) } else { 0 });
        if (ahi <= bhi) {
            xrt_intersect_cpu_ranges(tail(a), b, al_wrap((acc + add)))
        } else {
            xrt_intersect_cpu_ranges(a, tail(b), al_wrap((acc + add)))
        }
    }
}

/// Extract the trimmed Cpus_allowed_list value from /proc/self/status text, or nil.
// local
fn xrt_extract_cpus_allowed(txt: String) -> Option<String> {
    let key = "\nCpus_allowed_list:";
    let klen = key.len();
    let p0 = if al_truthy(&(s::starts_with(txt, "Cpus_allowed_list:"))) {
        18
    } else {
        {
            let hit = string_find(txt, key, 0);
            if (hit < 0) {
                -1
            } else {
                al_wrap((hit + klen))
            }
        }
    };
    if (p0 < 0) {
        None
    } else {
        let nl = bytes_find_byte(txt, p0, 10);
        let end = (if (nl < 0) { txt.len() } else { nl });
        let val = s::trim((&txt[p0..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if (val.len() > 0) {
            val
        } else {
            None
        }
    }
}

/// Count effective affinity-allowed online CPUs via /proc/self/status Cpus_allowed_list intersected with sysfs online, or -1 if unavailable.
// local
// !caps: (!fs-ro !try)
fn xrt_detect_affinity_cpus() -> i64 {
    let rs = xa_try(
        (|| -> String {
            read_file("/proc/self/status")
        })
    );
    if (!(vecp(rs) && al_eq(al_at(rs, 0), sym("ok")))) {
        -1
    } else {
        let allowed_s = xrt_extract_cpus_allowed(al_at(rs, 1));
        if allowed_s.is_none() {
            -1
        } else {
            let allowed = xrt_parse_cpu_range_list(s::split_char(allowed_s, ","), -1, None);
            if allowed.is_none() {
                -1
            } else {
                let ro = xa_try(
                    (|| -> String {
                        read_file("/sys/devices/system/cpu/online")
                    })
                );
                let online = if (vecp(ro) && al_eq(al_at(ro, 0), sym("ok"))) {
                    {
                        let ot = s::trim(al_at(ro, 1));
                        if (ot.len() > 0) {
                            xrt_parse_cpu_range_list(s::split_char(ot, ","), -1, None)
                        } else {
                            None
                        }
                    }
                } else {
                    None
                };
                if (!online.is_none()) {
                    xrt_intersect_cpu_ranges(allowed, online, 0)
                } else {
                    xrt_sum_cpu_ranges(allowed, 0)
                }
            }
        }
    }
}

/// Auto-detect default parallel job count honoring process CPU affinity (taskset/cpuset) and OMP_* env vars, clamped to 1..8.
// local
// !caps: (!fs-ro !exec !try)
fn xrt_detect_jobs_with(has_omp_env: bool) -> i64 {
    let fast_n = (if al_truthy(&(has_omp_env)) { -1 } else { xrt_detect_affinity_cpus() });
    let n = (if (fast_n > 0) { fast_n } else { sh::nproc() });
    if (n < 1) {
        4
    } else if (n > 8) {
        8
    } else {
        n
    }
}

/// Auto-detect default parallel job count honoring process CPU affinity (falling back to exp.sh/nproc), clamped to 1..8.
// !caps: (!fs-ro !exec !try)
pub fn xrt_detect_jobs() -> Val {
    xrt_detect_jobs_with(None)
}

/// Clamp a parallel worker count to the 1..16 range accepted by Alien tool --jobs flags.
pub fn xrt_cap16(n: Val) -> Val {
    if (n > 16) {
        16
    } else if (n < 1) {
        1
    } else {
        n
    }
}

/// Recognize a supported subcommand before probing the toolchain.
pub fn xrt_valid_cmd_p(cmd: Val) -> Val {
    (
        (cmd == "deps") ||
        (
            (cmd == "test") ||
            (
                (cmd == "web") ||
                (
                    (cmd == "examples") ||
                    ((cmd == "verify") || ((cmd == "all") || ((cmd == "fuzz") || (cmd == "summary-selftest"))))
                )
            )
        )
    )
}

/// System-path optional tools probed strictly via exp.sh/sys-which.
pub fn xrt_sys_tools() -> Val {
    vec!["as", "ld", "objdump", "ldd", "python3", "node", "gcc"]
}

/// PATH/user-dir optional tools probed via exp.sh/which (with specialized probes for lean and qemu-aarch64).
pub fn xrt_path_tools() -> Val {
    vec!["rustc", "cargo", "lean", "make", "timeout", "qemu-aarch64", "go", "erlc", "erl"]
}

/// Required native binaries under build/ that must exist and be executable for any gate to run.
pub fn xrt_required_bins() -> Val {
    vec![
        "alien-compiler",
        "alien",
        "alien-link",
        "alien-eval",
        "alien-air-eval",
        "alien-opt",
        "alien-test",
        "alien-lean",
        "alien-verify",
        "alien-render",
        "alien-fuzz",
        "alien-ir-verify",
        "alien-fmt",
        "alien-run",
        "alien-runner"
    ]
}

/// Probe an optional tool along aug-path in PATH order (checking qemu-aarch64-static fallback for qemu-aarch64).
// !caps: !fs-ro
pub fn xrt_probe_path_tool(name: String, aug_path: String) -> Option<String> {
    let hit = xrt_which_in_path(name, aug_path);
    if (!hit.is_none()) {
        hit
    } else if (name == "qemu-aarch64") {
        xrt_which_in_path("qemu-aarch64-static", aug_path)
    } else {
        None
    }
}

/// Probe and print status lines for system-path optional host tools.
// !caps: (!io !fs-ro !exec)
pub fn xrt_deps_sys_loop(tools: Val) -> Val {
    if tools.is_none() {
        None
    } else {
        let tname = head(tools);
        let hit = sh::sys_which(tname);
        if stringp(hit) {
            print(concat("  found    ", tname, ": ", hit));
        } else {
            print(concat("  MISSING  ", tname, " (dependent checks will [SKIP]; checked /usr/bin, /bin, /usr/local/bin, ~/.local/bin)"));
        }
        xrt_deps_sys_loop(tail(tools))
    }
}

/// Probe and print status lines for PATH/user-dir optional host tools in PATH precedence order.
// !caps: (!io !fs-ro)
pub fn xrt_deps_path_loop(tools: Val, aug_path: Val) -> Val {
    if tools.is_none() {
        None
    } else {
        let tname = head(tools);
        let hit = xrt_probe_path_tool(tname, aug_path);
        if stringp(hit) {
            print(concat("  found    ", tname, ": ", hit));
        } else {
            print(concat("  MISSING  ", tname, " (dependent checks will [SKIP])"));
        }
        xrt_deps_path_loop(tail(tools), aug_path)
    }
}

/// Check that every required build/<bin> artifact exists and is executable, returning missing names.
// !caps: (!io !fs-ro)
pub fn xrt_deps_bins_loop(repo_root: Val, bins: Val, missing_rev: Val) -> Val {
    if bins.is_none() {
        reverse(missing_rev)
    } else {
        let b = head(bins);
        let p = sh::path_join(repo_root, concat("build/", b));
        if (al_truthy(&(sh::file_p(p))) && al_truthy(&(sh::exec_p(p)))) {
            xrt_deps_bins_loop(repo_root, tail(bins), missing_rev)
        } else {
            print(concat("  MISSING  build/", b, " (REQUIRED: build it first, see Makefile)"));
            xrt_deps_bins_loop(repo_root, tail(bins), cons(b, missing_rev))
        }
    }
}

/// Run the full dependency preflight; fail closed (exit 1) if any required build/ binary is missing.
// !caps: (!io !fs-ro !exec)
pub fn xrt_run_deps(repo_root: Val, aug_path: Val) -> Val {
    print("--- dependency preflight (kernel-only core; everything below is OPTIONAL) ---");
    xrt_deps_sys_loop(xrt_sys_tools());
    xrt_deps_path_loop(xrt_path_tools(), aug_path);
    let missing = xrt_deps_bins_loop(repo_root, xrt_required_bins(), None);
    print("--- end preflight ---");
    if missing.is_none() {
        0
    } else {
        print_err(concat("FATAL: required build artifacts missing: ", string_join(missing, " "), " (not optional tools; nothing was verified)"));
        1
    }
}

/// Construct a fresh immutable runner state #(fails-rev skipped-rev skiplines-rev capture-p captured-rev).
pub fn xrt_new_state(capture_p: bool) -> XrtState {
    vec![None, None, None, capture_p, None]
}

/// Emit one line either directly to stdout (normal mode) or into the state capture buffer (selftest mode).
// !caps: !io
pub fn xrt_emit_line(st: XrtState, line: String) -> XrtState {
    if al_truthy(&(al_at(st, 3))) {
        vec![al_at(st, 0), al_at(st, 1), al_at(st, 2), true, cons(line, al_at(st, 4))]
    } else {
        print(line);
        st
    }
}

/// Emit captured multi-line step output directly to stdout or append its lines to the state capture buffer.
pub fn xrt_emit_output_lines(lines: XrtStrList, cap_rev: XrtStrList) -> XrtStrList {
    if lines.is_none() {
        cap_rev
    } else {
        xrt_emit_output_lines(tail(lines), cons(head(lines), cap_rev))
    }
}

/// Emit a step's combined output string to stdout or into the selftest capture buffer without extra blank lines.
// !caps: !io
pub fn xrt_emit_output(st: XrtState, text: String) -> XrtState {
    if (text.len() == 0) {
        st
    } else if al_truthy(&(al_at(st, 3))) {
        vec![
            al_at(st, 0),
            al_at(st, 1),
            al_at(st, 2),
            true,
            xrt_emit_output_lines(s::split_lines(text), al_at(st, 4))
        ]
    } else {
        xrt_write_stdout(text);
        st
    }
}

/// Return the full newline-joined text captured in a selftest state.
pub fn xrt_captured_text(st: XrtState) -> String {
    string_join(reverse(al_at(st, 4)), "\n")
}

/// Prepend formatted "  (<label>) <skip-line>" entries onto skiplines-rev in submission order.
pub fn xrt_append_skiplines(label: String, skips: XrtStrList, skiplines_rev: XrtStrList) -> XrtStrList {
    if skips.is_none() {
        skiplines_rev
    } else {
        xrt_append_skiplines(label, tail(skips), cons(concat("  (", label, ") ", head(skips)), skiplines_rev))
    }
}

/// Test whether path is a symbolic link without following it via sys-lstat (zero forks).
// !caps: !fs-ro
pub fn xrt_symlink_p(path: Val) -> bool {
    if ((!stringp(path)) || (path.len() == 0)) {
        None
    } else {
        let st = sys_lstat(path);
        ((!st.is_none()) && ((nth(2, st) & 61440) == 40960))
    }
}

/// Save step output and exit code sidecar (<path> and <path>.rc) safely, refusing symlinks and catching I/O errors.
// !caps: (!io !fs !try)
pub fn xrt_save_log(log_save: String, text: String, rc: i64) -> Val {
    if (log_save.len() > 0) {
        let rc_path = concat(log_save, ".rc");
        if (al_truthy(&(xrt_symlink_p(log_save))) || al_truthy(&(xrt_symlink_p(rc_path)))) {
            print_err(concat("WARNING: refusing to write log through symlink: ", log_save));
            None
        } else {
            let tr = xa_try(
                (|| -> bool {
                    write_file(log_save, text);
                    write_file(rc_path, concat(rc.to_string(), "\n"));
                    true
                })
            );
            if al_eq(al_at(tr, 0), sym("ok")) {
                None
            } else {
                print_err(concat("WARNING: failed to save log ", log_save, ": ", (al_at(tr, 1)).to_string()));
                None
            }
        }
    } else {
        None
    }
}

/// Emit a step's header, output, and [PASS]/[PASS-WITH-SKIPS]/[FAIL] verdict, updating runner state.
// !caps: (!io !fs !try)
pub fn xrt_record_step(st: XrtState, label: String, combined: String, rc: i64, dur_str: String, log_save: String) -> XrtState {
    let _sv = xrt_save_log(log_save, combined, rc);
    let st1 = xrt_emit_line(st, concat(">>> ", label));
    let st2 = xrt_emit_output(st1, combined);
    let skips = if ((string_find(combined, "[SKIP]", 0) >= 0) ||
            (string_find(combined, "elf_vs_gas=SKIPPED(", 0) >= 0)) {
        tk::skip_scan(combined)
    } else {
        None
    };
    let nsk = skips.len();
    let dur_sfx = (if (dur_str.len() > 0) { concat(" (", dur_str, ")") } else { "" });
    if (!(rc == 0)) {
        let st3 = xrt_emit_line(st2, concat("[FAIL] ", label, " (rc=", rc.to_string(), ")"));
        vec![cons(label, al_at(st3, 0)), al_at(st3, 1), al_at(st3, 2), al_at(st3, 3), al_at(st3, 4)]
    } else if (nsk > 0) {
        let tools = tk::skip_tools(skips);
        let tools_disp = (if (tools.len() > 0) { tools } else { "see [SKIP] lines" });
        let tools_sum = (if (tools.len() > 0) { tools } else { "unspecified" });
        let verdict = concat("[PASS-WITH-SKIPS] ", label, " (", nsk.to_string(), " skipped: ", tools_disp, "; skipped checks are NOT verified)", dur_sfx);
        let step_rec = concat("  ", label, ": ", nsk.to_string(), " skipped (", tools_sum, ")");
        let st3 = xrt_emit_line(st2, verdict);
        vec![
            al_at(st3, 0),
            cons(step_rec, al_at(st3, 1)),
            xrt_append_skiplines(label, skips, al_at(st3, 2)),
            al_at(st3, 3),
            al_at(st3, 4)
        ]
    } else {
        xrt_emit_line(st2, concat("[PASS] ", label, dur_sfx))
    }
}

/// Emit every string in xs sequentially through xrt-emit-line.
// !caps: !io
pub fn xrt_emit_list(st: XrtState, xs: XrtStrList) -> XrtState {
    if xs.is_none() {
        st
    } else {
        xrt_emit_list(xrt_emit_line(st, head(xs)), tail(xs))
    }
}

/// Emit failure labels prefixed with two spaces through xrt-emit-line.
// !caps: !io
pub fn xrt_emit_fails(st: XrtState, xs: XrtStrList) -> XrtState {
    if xs.is_none() {
        st
    } else {
        xrt_emit_fails(xrt_emit_line(st, concat("  ", head(xs))), tail(xs))
    }
}

/// Print the honest final runner summary and return (cons rc final-state); skips never yield plain all-passed.
// !caps: !io
pub fn xrt_summary(st: XrtState) -> (i64, XrtState) {
    let fails = reverse(al_at(st, 0));
    let skipped = reverse(al_at(st, 1));
    let skiplines = reverse(al_at(st, 2));
    let nsteps = skipped.len();
    let nskips = skiplines.len();
    let st1 = xrt_emit_line(st, "=== alien-runner summary ===");
    let st2 = if (nsteps > 0) {
        {
            let sa = xrt_emit_line(st1, concat("SKIPPED: ", nskips.to_string(), " skipped check(s) in ", nsteps.to_string(), " step(s) (optional tools missing; NOT verified):"));
            let sb = xrt_emit_list(sa, skipped);
            xrt_emit_list(sb, skiplines)
        }
    } else {
        st1
    };
    if (!fails.is_none()) {
        let st3 = xrt_emit_line(st2, "FAILED steps:");
        let st4 = xrt_emit_fails(st3, fails);
        cons(1, st4)
    } else if (nsteps > 0) {
        let st3 = xrt_emit_line(st2, concat("PASSED-WITH-SKIPS: all executed steps passed, but ", nskips.to_string(), " check(s) were skipped (see SKIPPED list above); this is NOT a full pass"));
        cons(0, st3)
    } else {
        let st3 = xrt_emit_line(st2, "all steps passed (0 checks skipped)");
        cons(0, st3)
    }
}

/// Whitelist of intentionally allowed duplicate top-level definitions (currently empty).
pub fn xrt_dup_defs_allow() -> Val {
    None
}

/// Test whether byte c is ASCII horizontal/vertical whitespace (space, tab, VT, FF, CR).
pub fn xrt_hws_byte_p(c: Val) -> Val {
    ((c == 32) || ((c == 9) || ((c == 11) || ((c == 12) || (c == 13)))))
}

/// Test whether byte c belongs to [a-z0-9-] for matching def-* definition form keywords.
pub fn xrt_def_dash_byte_p(c: Val) -> Val {
    (((c >= 97) && (c <= 122)) || (((c >= 48) && (c <= 57)) || (c == 45)))
}

/// Verify every byte in kw[i..n) is in [a-z0-9-].
pub fn xrt_all_def_dash_p(kw: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(&(xrt_def_dash_byte_p(al_at(kw, i)))) {
        xrt_all_def_dash_p(kw, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Test whether a column-0 form head matches def|defun|defun-local|defmacro|defvar|defconst|defstruct|defn|def-[a-z0-9-]*.
pub fn xrt_def_keyword_p(kw: Val) -> Val {
    if (kw == "def") {
        true
    } else {
        if (kw == "defun") {
            true
        } else {
            if (kw == "defun-local") {
                true
            } else {
                if (kw == "defmacro") {
                    true
                } else {
                    if (kw == "defvar") {
                        true
                    } else {
                        if (kw == "defconst") {
                            true
                        } else {
                            if (kw == "defstruct") {
                                true
                            } else {
                                if (kw == "defn") {
                                    true
                                } else {
                                    if (kw.len() >= 4) {
                                        if al_truthy(&(s::starts_with(kw, "def-"))) {
                                            xrt_all_def_dash_p(kw, 4, kw.len())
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
                }
            }
        }
    }
}

/// Test whether byte c terminates the defined name token in dup_defs_check (whitespace or []()).
pub fn xrt_name_delim_p(c: Val) -> Val {
    al_or(
        xrt_hws_byte_p(c),
        || ((c == 10) || ((c == 40) || ((c == 41) || ((c == 91) || (c == 93)))))
    )
}

/// Scan forward over non-whitespace bytes to find the end of a column-0 form keyword.
pub fn xrt_scan_kw_end(ln: Val, i: Val, n: Val) -> Val {
    if ((i < n) &&
        (!(al_truthy(&(xrt_hws_byte_p(al_at(ln, i)))))) &&
        (!(al_at(ln, i) == 40)) &&
        (!(al_at(ln, i) == 41)) &&
        (!(al_at(ln, i) == 91)) &&
        (!(al_at(ln, i) == 93))) {
        xrt_scan_kw_end(ln, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Scan forward past horizontal whitespace bytes.
pub fn xrt_skip_hws(ln: Val, i: Val, n: Val) -> Val {
    if ((i < n) && al_truthy(&(xrt_hws_byte_p(al_at(ln, i))))) {
        xrt_skip_hws(ln, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Scan forward over name token bytes (anything except whitespace, '[', ']', '(', ')').
pub fn xrt_scan_name_end(ln: Val, i: Val, n: Val) -> Val {
    if ((i < n) && (!(al_truthy(&(xrt_name_delim_p(al_at(ln, i))))))) {
        xrt_scan_name_end(ln, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Extract the top-level defined symbol name from a column-0 source line (plain or generic header), or return nil if not a definition.
pub fn xrt_extract_def_name(ln: String) -> Option<String> {
    let n = ln.len();
    if ((n < 5) || (!(al_at(ln, 0) == 40))) {
        None
    } else {
        let kw_end = xrt_scan_kw_end(ln, 1, n);
        let kw = (&ln[1..kw_end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if ((!al_truthy(&(xrt_def_keyword_p(kw)))) ||
            (kw_end >= n) ||
            (!(al_truthy(&(xrt_hws_byte_p(al_at(ln, kw_end))))))) {
            None
        } else {
            let nm0 = xrt_skip_hws(ln, kw_end, n);
            let nm_start = if ((nm0 < n) && (al_at(ln, nm0) == 40)) {
                xrt_skip_hws(ln, al_wrap((nm0 + 1)), n)
            } else {
                nm0
            };
            let nm_end = xrt_scan_name_end(ln, nm_start, n);
            if (nm_end > nm_start) {
                (&ln[nm_start..nm_end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                None
            }
        }
    }
}

/// Test whether byte c ends a bare atom for the builtin reader (xa-std-is-delim: tab, LF, CR, space, `"`, `'`, `(`,
/// `)`, `,`, `;`, backtick), so the duplicate-definition scanner opens literals exactly where parse-lisp does.
pub fn xrt_reader_delim_p(c: i64) -> bool {
    (
        (c == 9) ||
        (
            (c == 10) ||
            (
                (c == 13) ||
                (
                    (c == 32) ||
                    (
                        (c == 34) ||
                        ((c == 39) || ((c == 40) || ((c == 41) || ((c == 44) || ((c == 59) || (c == 96))))))
                    )
                )
            )
        )
    )
}

/// Test whether ln[i] exists and is byte b.
pub fn xrt_byte_at_p(ln: String, i: i64, n: i64, b: i64) -> bool {
    ((i < n) && (al_at(ln, i) == b))
}

/// Advance the reader's lexical state over ln[i..n): 0 = code, 34 = inside a "string", 124 = inside a |symbol| (both
/// span lines; a backslash escapes one byte). `at-tok` marks a token start, the only place `|` opens a symbol.
pub fn xrt_lex_line_state(ln: String, i: i64, n: i64, st: i64, at_tok: bool) -> i64 {
    if (i >= n) {
        st
    } else {
        let c = al_at(ln, i);
        if (!(st == 0)) {
            if (c == 92) {
                xrt_lex_line_state(ln, al_wrap((i + 2)), n, st, None)
            } else if (c == st) {
                xrt_lex_line_state(ln, al_wrap((i + 1)), n, 0, true)
            } else {
                xrt_lex_line_state(ln, al_wrap((i + 1)), n, st, None)
            }
        } else if (!al_truthy(&(at_tok))) {
            if al_truthy(&(xrt_reader_delim_p(c))) {
                xrt_lex_line_state(ln, i, n, 0, true)
            } else {
                xrt_lex_line_state(ln, al_wrap((i + 1)), n, 0, None)
            }
        } else if (c == 59) {
            0
        } else if ((c == 34) || (c == 124)) {
            xrt_lex_line_state(ln, al_wrap((i + 1)), n, c, None)
        } else if (((c == 44) && al_truthy(&(xrt_byte_at_p(ln, al_wrap((i + 1)), n, 64)))) ||
            ((c == 35) && al_truthy(&(xrt_byte_at_p(ln, al_wrap((i + 1)), n, 40))))) {
            xrt_lex_line_state(ln, al_wrap((i + 2)), n, 0, true)
        } else if al_truthy(&(xrt_reader_delim_p(c))) {
            xrt_lex_line_state(ln, al_wrap((i + 1)), n, 0, true)
        } else {
            xrt_lex_line_state(ln, al_wrap((i + 1)), n, 0, None)
        }
    }
}

/// Return the lexical state after one whole line, skipping the byte walk when no byte can change it.
pub fn xrt_line_end_state(ln: String, st: i64) -> i64 {
    if (st == 0) {
        if ((bytes_find_byte(ln, 0, 34) < 0) && (bytes_find_byte(ln, 0, 124) < 0)) {
            0
        } else {
            xrt_lex_line_state(ln, 0, ln.len(), 0, true)
        }
    } else if ((bytes_find_byte(ln, 0, st) < 0) && (bytes_find_byte(ln, 0, 92) < 0)) {
        st
    } else {
        xrt_lex_line_state(ln, 0, ln.len(), st, None)
    }
}

/// Collect column-0 definition names from lines that start outside every multi-line string or |symbol| literal
/// (embedded source payloads hold column-0 `(defun ...` text), returning (values names state-at-EOF).
pub fn xrt_collect_def_names_lines(lines: XrtStrList, st: i64, acc: XrtStrList) -> (XrtStrList, i64) {
    if lines.is_none() {
        (acc, st)
    } else {
        let ln = head(lines);
        let nm = (if (st == 0) { xrt_extract_def_name(ln) } else { None });
        xrt_collect_def_names_lines(tail(lines), xrt_line_end_state(ln, st), (if nm.is_none() { acc } else { cons(nm, acc) }))
    }
}

/// Drop a line-0 `#!` shebang, which the builtin reader skips as a comment.
pub fn xrt_drop_shebang(lines: XrtStrList) -> XrtStrList {
    if ((!lines.is_none()) && al_truthy(&(s::starts_with(head(lines), "#!")))) {
        tail(lines)
    } else {
        lines
    }
}

/// Collect column-0 definition names across repo-relative files via pure read-file, returning (values names bad)
/// where bad lists the files that end inside a string or |symbol| literal (their line states cannot be trusted).
// !caps: !fs-ro
pub fn xrt_collect_def_names_files(root_dir: String, rel_files: XrtStrList, acc: XrtStrList, bad: XrtStrList) -> (XrtStrList, XrtStrList) {
    if rel_files.is_none() {
        (acc, bad)
    } else {
        let rel = head(rel_files);
        let full = sh::path_join(root_dir, rel);
        let src = (if al_truthy(&(sh::file_p(full))) { read_file(full) } else { "" });
        let (acc2, st): (XrtStrList, i64) = xrt_collect_def_names_lines(xrt_drop_shebang(s::split_lines(src)), 0, acc);
        xrt_collect_def_names_files(root_dir, tail(rel_files), acc2, (if (st == 0) { bad } else { cons(rel, bad) }))
    }
}

/// Format the failure for files whose source ends inside a string or |symbol| literal.
pub fn xrt_unterminated_msg(files: XrtStrList) -> String {
    concat("unterminated string or |symbol| literal (duplicate-definition scan cannot trust its line state) in:\n", string_join(reverse(files), "\n"), "\n")
}

/// Scan a sorted list of strings and return sorted unique names that appear at least twice (excluding whitelist).
pub fn xrt_find_sorted_dups(xs: XrtStrList, prev: Option<String>, prev_dup: bool, allow: XrtStrList, acc: XrtStrList) -> XrtStrList {
    if xs.is_none() {
        reverse(acc)
    } else {
        let cur = head(xs);
        if ((!prev.is_none()) && (cur == prev)) {
            if (al_truthy(&(prev_dup)) || (!(member(cur, allow)).is_none())) {
                xrt_find_sorted_dups(tail(xs), cur, true, allow, acc)
            } else {
                xrt_find_sorted_dups(tail(xs), cur, true, allow, cons(cur, acc))
            }
        } else {
            xrt_find_sorted_dups(tail(xs), cur, None, allow, acc)
        }
    }
}

/// Compute sorted unique duplicate definition names from an unsorted list of extracted names.
pub fn xrt_dup_names_only(names: XrtStrList) -> XrtStrList {
    xrt_find_sorted_dups(s::sort_strings(names), None, None, xrt_dup_defs_allow(), None)
}

/// Check each tools/*.aln file individually for duplicate top-level definitions and unterminated literals.
// !caps: !fs-ro
pub fn xrt_dup_defs_tools_loop(root_dir: String, files: XrtStrList, out_rev: XrtStrList, fail_p: bool) -> (bool, XrtStrList) {
    if files.is_none() {
        (fail_p, out_rev)
    } else {
        let rel = head(files);
        let (names, bad): (XrtStrList, XrtStrList) = xrt_collect_def_names_files(root_dir, vec![rel], None, None);
        let dups = xrt_dup_names_only(names);
        let out1 = (if bad.is_none() { out_rev } else { cons(xrt_unterminated_msg(bad), out_rev) });
        let out2 = if dups.is_none() {
            out1
        } else {
            cons(concat("duplicate top-level definition in ", rel, ":\n", string_join(dups, "\n"), "\n"), out1)
        };
        xrt_dup_defs_tools_loop(root_dir, tail(files), out2, (if al_truthy(&(fail_p)) { fail_p } else { ((!bad.is_none()) || (!dups.is_none())) }))
    }
}

/// Check tools/*.aln (per file) and src/xa_*.aln (across modules, excluding xa_compiler_all.aln) for duplicate defs.
// !caps: !fs-ro
pub fn xrt_dup_defs_check(root_dir: String) -> XrtCmdRes {
    let tool_files = xrt_list_matching_files(root_dir, "tools", "", ".aln", None);
    let src_files = xrt_list_matching_files(root_dir, "src", "xa_", ".aln", "xa_compiler_all.aln");
    let (fail1, out1): (bool, XrtStrList) = xrt_dup_defs_tools_loop(root_dir, tool_files, None, None);
    let (src_names, src_bad): (XrtStrList, XrtStrList) = xrt_collect_def_names_files(root_dir, src_files, None, None);
    let src_dups = xrt_dup_names_only(src_names);
    let out1b = (if src_bad.is_none() { out1 } else { cons(xrt_unterminated_msg(src_bad), out1) });
    let fail2 = (if al_truthy(&(fail1)) { fail1 } else { ((!src_bad.is_none()) || (!src_dups.is_none())) });
    let out2 = if src_dups.is_none() {
        out1b
    } else {
        cons(
            concat("duplicate top-level definition across src/xa_*.aln:\n", string_join(src_dups, "\n"), "\n"),
            out1b
        )
    };
    vec![(if al_truthy(&(fail2)) { 1 } else { 0 }), bytes_concat(reverse(out2)), ""]
}

/// Scan one line of tools/bootstrap/stage0_vm.c for every `reg_builtin(vm, "<nonempty>"` registration.
pub fn xrt_scan_vm_builtins_line(ln: Val, pos: Val, n: Val, have: Val) -> Val {
    let hit = string_find(ln, "reg_builtin(vm,", pos);
    if (hit < 0) {
        have
    } else {
        let p1 = xrt_skip_hws(ln, al_wrap((hit + 15)), n);
        if ((p1 < n) && (al_at(ln, p1) == 34)) {
            let q2 = bytes_find_byte(ln, al_wrap((p1 + 1)), 34);
            if (q2 < 0) {
                have
            } else if (q2 > al_wrap((p1 + 1))) {
                let nm = (&ln[al_wrap((p1 + 1))..q2] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                xrt_scan_vm_builtins_line(ln, al_wrap((q2 + 1)), n, map_put(have, nm, true))
            } else {
                xrt_scan_vm_builtins_line(ln, al_wrap((q2 + 1)), n, have)
            }
        } else {
            xrt_scan_vm_builtins_line(ln, al_wrap((hit + 15)), n, have)
        }
    }
}

/// Scan tools/bootstrap/stage0_vm.c line-by-line for every `reg_builtin(vm, "<name>"` registration and return a HAMT set.
pub fn xrt_scan_vm_builtins_lines(lines: Val, have: Val) -> Val {
    if lines.is_none() {
        have
    } else {
        let ln = head(lines);
        xrt_scan_vm_builtins_lines(tail(lines), xrt_scan_vm_builtins_line(ln, 0, ln.len(), have))
    }
}

/// Find the byte offset of the first unquoted ';' comment character on a Lisp line, or n if absent.
pub fn xrt_lisp_comment_cut(ln: Val, i: Val, n: Val, in_str: Val, esc: Val) -> Val {
    if (i >= n) {
        n
    } else {
        let c = al_at(ln, i);
        if al_truthy(&(in_str)) {
            if al_truthy(&(esc)) {
                xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, true, None)
            } else if (c == 92) {
                xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, true, true)
            } else if (c == 34) {
                xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, None, None)
            } else {
                xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, true, None)
            }
        } else if (c == 34) {
            xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, true, None)
        } else if (c == 59) {
            i
        } else {
            xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, None, None)
        }
    }
}

/// Extract every double-quoted string literal on a comment-stripped line, deduplicating via seen map.
pub fn xrt_extract_quoted_loop(ln: String, pos: i64, n: i64, seen: XrtStrSet, acc_rev: XrtStrList) -> (XrtStrSet, XrtStrList) {
    let q1 = bytes_find_byte(ln, pos, 34);
    if ((q1 < 0) || (al_wrap((q1 + 1)) >= n)) {
        (seen, acc_rev)
    } else {
        let q2 = bytes_find_byte(ln, al_wrap((q1 + 1)), 34);
        if (q2 < 0) {
            (seen, acc_rev)
        } else {
            let nm = (&ln[al_wrap((q1 + 1))..q2] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if ((nm.len() > 0) && (!seen.contains_key(nm))) {
                xrt_extract_quoted_loop(ln, al_wrap((q2 + 1)), n, map_put(seen, nm, true), cons(nm, acc_rev))
            } else {
                xrt_extract_quoted_loop(ln, al_wrap((q2 + 1)), n, seen, acc_rev)
            }
        }
    }
}

/// Parse xat-stage0-vm-names and xat-stage0-native-only-names from tools/xa_self_test.aln lines.
pub fn xrt_parse_stage0_lists(lines: XrtStrList, sec: i64, seen_v: XrtStrSet, vmn_rev: XrtStrList, seen_n: XrtStrSet, nat_rev: XrtStrList) -> (XrtStrList, XrtStrList) {
    if lines.is_none() {
        (reverse(vmn_rev), reverse(nat_rev))
    } else {
        let ln = head(lines);
        let sec2 = (if al_truthy(&(s::contains(ln, "(def xat-stage0-vm-names"))) { 1 } else { (if al_truthy(&(s::contains(ln, "(def xat-stage0-native-only-names"))) { 2 } else { (if al_truthy(&(s::contains(ln, "(def xat-stage0-builtins-map"))) { 0 } else { sec }) }) });
        if ((sec2 == 1) || (sec2 == 2)) {
            let n = ln.len();
            let cut = xrt_lisp_comment_cut(ln, 0, n, None, None);
            let clean = if (cut < n) {
                (&ln[0..cut] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                ln
            };
            if (sec2 == 1) {
                let (sv2, vr2): (XrtStrSet, XrtStrList) = xrt_extract_quoted_loop(clean, 0, clean.len(), seen_v, vmn_rev);
                xrt_parse_stage0_lists(tail(lines), sec2, sv2, vr2, seen_n, nat_rev)
            } else {
                let (sn2, nr2): (XrtStrSet, XrtStrList) = xrt_extract_quoted_loop(clean, 0, clean.len(), seen_n, nat_rev);
                xrt_parse_stage0_lists(tail(lines), sec2, seen_v, vmn_rev, sn2, nr2)
            }
        } else {
            xrt_parse_stage0_lists(tail(lines), sec2, seen_v, vmn_rev, seen_n, nat_rev)
        }
    }
}

/// Partition names into those missing from have (want-present = nil) or unexpectedly present (want-present = t).
pub fn xrt_filter_have(names: XrtStrList, have: XrtStrSet, want_present: bool, acc: XrtStrList) -> XrtStrList {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        let in_h = have.contains_key(nm);
        if al_truthy(&((if al_truthy(&(want_present)) { in_h } else { (!al_truthy(&(in_h))) }))) {
            xrt_filter_have(tail(names), have, want_present, cons(nm, acc))
        } else {
            xrt_filter_have(tail(names), have, want_present, acc)
        }
    }
}

/// Pure Alien port of stage0_map_check: verify xat-stage0-vm-names vs tools/bootstrap/stage0_vm.c builtins.
// !caps: !fs-ro
pub fn xrt_stage0_map_check(repo_root: String) -> XrtCmdRes {
    let vm_path = sh::path_join(repo_root, "tools/bootstrap/stage0_vm.c");
    let st_path = sh::path_join(repo_root, "tools/self_test/xa_st_core.aln");
    if (!al_truthy(&(sh::file_p(vm_path)))) {
        vec![1, "", concat("missing ", vm_path, "\n")]
    } else if (!al_truthy(&(sh::file_p(st_path)))) {
        vec![1, "", concat("missing ", st_path, "\n")]
    } else {
        let vm_src = read_file(vm_path);
        let have = xrt_scan_vm_builtins_lines(s::split_lines(vm_src), HashMap::new());
        let st_src = read_file(st_path);
        let (vmn, nat): (XrtStrList, XrtStrList) = xrt_parse_stage0_lists(s::split_lines(st_src), 0, HashMap::new(), None, HashMap::new(), None);
        let miss = xrt_filter_have(vmn, have, None, None);
        let both = xrt_filter_have(nat, have, true, None);
        let m1 = if miss.is_none() {
            None
        } else {
            vec![concat("names in xat-stage0-vm-names missing from stage0_vm.c: ", string_join(miss, " "))]
        };
        let m2 = if both.is_none() {
            m1
        } else {
            append(
                m1,
                vec![concat("names in xat-stage0-native-only-names that stage0_vm.c provides (move them): ", string_join(both, " "))]
            )
        };
        let m3 = if (vmn.is_none() || nat.is_none()) {
            append(m2, vec!["could not parse the stage0 name lists"])
        } else {
            m2
        };
        if m3.is_none() {
            vec![0, "", ""]
        } else {
            vec![1, concat(string_join(m3, "\n"), "\n"), ""]
        }
    }
}

/// Resolve an executable command token (slash path or strict PATH-order lookup along search-path).
// !caps: !fs-ro
pub fn xrt_resolve_bin_in_path(bin: Val, search_path: String) -> Option<String> {
    if ((!stringp(bin)) || (bin.len() == 0)) {
        None
    } else if al_truthy(&(s::contains(bin, "/"))) {
        if (al_truthy(&(sh::file_p(bin))) && al_truthy(&(sh::exec_p(bin)))) {
            bin
        } else {
            None
        }
    } else {
        xrt_which_in_path(bin, search_path)
    }
}

/// Compile tools/bootstrap/stage0_vm.c with CC into a private temp dir and run --self-test ([SKIP] if CC absent).
// !caps: (!fs !exec)
pub fn xrt_stage0_vm_selftest(repo_root: String, cc_cmd: Val, aug_path: String) -> XrtCmdRes {
    let parts0 = s::split_ws((if stringp(cc_cmd) { cc_cmd } else { "" }));
    let parts = (if parts0.is_none() { vec!["cc"] } else { parts0 });
    let cc_bin = head(parts);
    let resolved = xrt_resolve_bin_in_path(cc_bin, aug_path);
    if resolved.is_none() {
        vec![0, concat("[SKIP] stage0_vm --self-test: ", cc_bin, " not found\n"), ""]
    } else {
        let s0d = sh::mktemp_dir("alien-s0vm");
        if s0d.is_none() {
            vec![1, "", "stage0_vm_selftest: failed to create temp dir\n"]
        } else {
            let out_bin = sh::path_join(s0d, "stage0_vm");
            let src_c = sh::path_join(repo_root, "tools/bootstrap/stage0_vm.c");
            let envp = vec![cons("PATH", aug_path)];
            let compile_argv = append(
                cons(resolved, tail(parts)),
                vec!["-O2", "-std=c11", "-Wall", "-Wextra", "-o", out_bin, src_c, "-lm"]
            );
            let cr = xrt_as_cmd_res(sh::exec_env(envp, compile_argv, ""));
            if (!(al_at(cr, 0) == 0)) {
                sh::rm_rf(s0d);
                cr
            } else {
                let rr = xrt_as_cmd_res(sh::exec_env(envp, vec![out_bin, "--self-test"], ""));
                sh::rm_rf(s0d);
                vec![
                    al_at(rr, 0),
                    xrt_combine_output(xrt_combine_output(al_at(cr, 1), al_at(cr, 2)), al_at(rr, 1)),
                    al_at(rr, 2)
                ]
            }
        }
    }
}

/// Canonical ordered list of the 101 compiler modules matching Makefile COMPILER_MODULES.
pub fn xrt_compiler_modules() -> Val {
    vec![
        "src/xa_ir_asm.aln",
        "src/xa_ir_asm_enc.aln",
        "src/xa_obj_elf.aln",
        "src/xa_obj_macho.aln",
        "src/xa_obj_coff.aln",
        "src/xa_obj_wasm.aln",
        "src/xa_stdlib.aln",
        "src/xa_stdlib_embed.aln",
        "src/xa_air.aln",
        "src/xa_air_fmt.aln",
        "src/xa_air_verify.aln",
        "src/xa_air_selftest.aln",
        "src/xa_air_lower.aln",
        "src/xa_air_lower_plan.aln",
        "src/xa_air_lower_expr.aln",
        "src/xa_air_lower_mod.aln",
        "src/xa_air_lower_dual.aln",
        "src/xa_air_lower_h2l.aln",
        "src/xa_air_lower_h2l_ops.aln",
        "src/xa_air_lower_h2l_flow.aln",
        "src/xa_air_lower_tvec.aln",
        "src/xa_ffi_abi.aln",
        "src/xa_air_rt.aln",
        "src/xa_air_rt_expand.aln",
        "src/xa_air_rt_core.aln",
        "src/xa_air_rt_core_str.aln",
        "src/xa_air_rt_link.aln",
        "src/xa_air_rt_pal.aln",
        "src/xa_air_rt_pal_ffi.aln",
        "src/xa_air_rt_pal_lib.aln",
        "src/xa_air_rt_pal_win.aln",
        "src/xa_air_rt_w1_num.aln",
        "src/xa_air_rt_w1_num_big.aln",
        "src/xa_air_rt_w1_data.aln",
        "src/xa_air_rt_w1_data_hamt_a.aln",
        "src/xa_air_rt_w1_data_hamt_b.aln",
        "src/xa_air_rt_w1_data_str.aln",
        "src/xa_air_rt_w1_data_pvec.aln",
        "src/xa_air_rt_w1_data_bytes.aln",
        "src/xa_air_rt_w1_data_poly.aln",
        "src/xa_air_rt_w1_data_aead.aln",
        "src/xa_air_rt_w1_sys.aln",
        "src/xa_air_rt_w1_sys_gc.aln",
        "src/xa_air_rt_w1_sys_gc_b.aln",
        "src/xa_air_rt_w1_sys_io.aln",
        "src/xa_air_rt_w1_fd.aln",
        "src/xa_air_rt_w1_uring.aln",
        "src/xa_air_rt_w2_sb.aln",
        "src/xa_air_rt_w2_sb_iso.aln",
        "src/xa_air_rt_w2_par.aln",
        "src/xa_air_rt_w2_par_lock.aln",
        "src/xa_air_rt_w2_par_pool.aln",
        "src/xa_air_rt_w2_par_tcp.aln",
        "src/xa_air_rt_x64_tmpl.aln",
        "src/xa_air_rt_x64_tmpl_core.aln",
        "src/xa_air_rt_x64_tmpl_num.aln",
        "src/xa_air_rt_x64_tmpl_data.aln",
        "src/xa_air_rt_x64_tmpl_sys.aln",
        "src/xa_air_rt_x64_tmpl_sb.aln",
        "src/xa_air_rt_x64_tmpl_par.aln",
        "src/xa_air_rt_x64_tmpl_pal.aln",
        "src/xa_air_opt.aln",
        "src/xa_air_opt_airh.aln",
        "src/xa_air_opt_sroa.aln",
        "src/xa_air_opt_ipa.aln",
        "src/xa_air_opt_airl_a.aln",
        "src/xa_air_opt_licm.aln",
        "src/xa_air_opt_loop.aln",
        "src/xa_air_opt_loop_vec.aln",
        "src/xa_air_opt_loop_slp.aln",
        "src/xa_air_opt_kb.aln",
        "src/xa_air_opt_airl_b.aln",
        "src/xa_air_opt_pwf.aln",
        "src/xa_air_opt_selftest.aln",
        "src/xa_air_ra.aln",
        "src/xa_air_ra_live.aln",
        "src/xa_air_ra_alloc.aln",
        "src/xa_air_ra_emit.aln",
        "src/xa_be_x64.aln",
        "src/xa_be_x64_isel_a.aln",
        "src/xa_be_x64_isel_b.aln",
        "src/xa_be_x64_term.aln",
        "src/xa_be_x64_peep.aln",
        "src/xa_be_x64_opts_a.aln",
        "src/xa_be_x64_opts_b.aln",
        "src/xa_be_x64_api.aln",
        "src/xa_be_x64_selftest_a.aln",
        "src/xa_be_x64_selftest_b.aln",
        "src/xa_be_x64_leaf.aln",
        "src/xa_be_a64.aln",
        "src/xa_be_a64_asm_a.aln",
        "src/xa_be_a64_asm_b.aln",
        "src/xa_be_a64_elf.aln",
        "src/xa_be_a64_abi.aln",
        "src/xa_be_a64_isel_a.aln",
        "src/xa_be_a64_isel_b.aln",
        "src/xa_be_a64_term.aln",
        "src/xa_be_a64_api_a.aln",
        "src/xa_be_a64_api_b.aln",
        "src/xa_be_a64_peep.aln",
        "src/xa_be_a64_prog_a.aln",
        "src/xa_be_a64_prog_b.aln",
        "src/xa_be_a64_selftest_a.aln",
        "src/xa_be_a64_selftest_b.aln",
        "src/xa_be_wasm.aln",
        "src/xa_be_wasm_isel.aln",
        "src/xa_comp_mac.aln",
        "src/xa_comp_mac_struct.aln",
        "src/xa_comp_mac_match.aln",
        "src/xa_comp_mpat.aln",
        "src/xa_comp_mac_expand.aln",
        "src/xa_comp_mac_hygiene.aln",
        "src/xa_comp_mac_module.aln",
        "src/xa_comp_traits.aln",
        "src/xa_comp_traits_mono.aln",
        "src/xa_comp_traits_prepass.aln",
        "src/xa_comp_traits_mp.aln",
        "src/xa_comp_traits_at.aln",
        "src/xa_comp_traits_xu.aln",
        "src/xa_comp_tref.aln",
        "src/xa_comp_trdyn.aln",
        "src/xa_comp_types.aln",
        "src/xa_comp_types_unify.aln",
        "src/xa_comp_types_join.aln",
        "src/xa_comp_types_bipoly.aln",
        "src/xa_comp_types_apply.aln",
        "src/xa_comp_types_chk.aln",
        "src/xa_comp_types_strict.aln",
        "src/xa_comp_o2.aln",
        "src/xa_comp_o2_rewrite.aln",
        "src/xa_comp_o2_fbip.aln",
        "src/xa_comp_o2_noalloc.aln",
        "src/xa_comp_caps.aln",
        "src/xa_comp_caps_check.aln",
        "src/xa_comp_borrow.aln",
        "src/xa_comp_effclaim.aln",
        "src/xa_comp_sym.aln",
        "src/xa_comp_vecn.aln",
        "src/xa_comp_refine.aln",
        "src/xa_comp_refine_ctr.aln",
        "src/xa_comp_rec.aln",
        "src/xa_comp_rec_ty.aln",
        "src/xa_comp_mty.aln",
        "src/xa_comp_mod.aln",
        "src/xa_comp_mod_xao.aln",
        "src/xa_comp_mod_iface.aln",
        "src/xa_comp_mod_macro.aln",
        "src/xa_comp_mod_mprelude.aln",
        "src/xa_comp_mod_mir.aln",
        "src/xa_comp_mod_tramp.aln",
        "src/xa_comp_mod_m4b.aln",
        "src/xa_comp_mod_obj.aln",
        "src/xa_comp_modscope.aln",
        "src/xa_comp_word.aln",
        "src/xa_comp_aead_x64.aln",
        "src/xa_comp_aead_a64.aln",
        "src/xa_dwarf_cfi.aln",
        "src/xa_dwarf.aln",
        "src/xa_dwarf_obj.aln",
        "src/xa_dwarf_stmt.aln",
        "src/xa_dwarf_a64.aln",
        "src/xa_dwarf_loc.aln",
        "src/xa_acr_driver.aln",
        "src/xa_acr_x64_switch.aln",
        "src/xa_acr_a64_switch.aln",
        "src/xa_acr_links.aln",
        "src/xa_acr_runtime.aln",
        "src/xa_acr_runtime_core.aln",
        "src/xa_acr_runtime_sched.aln",
        "src/xa_acr_dirty_io.aln",
        "src/xa_acr_dirty_io_pool.aln",
        "src/xa_acr_reactor.aln",
        "src/xa_acr_reactor_uring.aln",
        "src/xa_acr_reactor_core.aln",
        "src/xa_acr_reactor_net.aln",
        "src/xa_acr_reactor_node.aln",
        "src/xa_acr_reactor_tcp.aln",
        "src/xa_acr_uring_pbuf.aln",
        "src/xa_acr_par.aln",
        "src/xa_acr_pass.aln",
        "src/xa_acr_compile.aln",
        "src/xa_acr_compile_a64.aln"
    ]
}

/// Populate stub compiler module files under temp-dir/src for assemble atomicity verification.
// !caps: !fs
pub fn xrt_write_stub_modules(dir: Val, mods: Val) -> Val {
    if mods.is_none() {
        None
    } else {
        let m = head(mods);
        write_file(sh::path_join(dir, m), concat(";; ", m, "\n"));
        xrt_write_stub_modules(dir, tail(mods))
    }
}

/// Compare two regular files byte-for-byte without nesting xa-try (caller provides error boundary).
// !caps: !fs-ro
pub fn xrt_files_eq_raw(p1: Val, p2: Val) -> Val {
    if al_truthy(&(sh::file_p(p1))) {
        (if al_truthy(&(sh::file_p(p2))) { (read_file(p1) == read_file(p2)) } else { None })
    } else {
        None
    }
}

/// Run optional Makefile assemble stale-rebuild, failure-preservation, and SIGTERM interruption checks.
// !caps: (!fs !exec)
pub fn xrt_assemble_make_checks(repo_root: String, d: String, out: String, expected: String, last: String, make_parts: XrtStrList, make_resolved: String, to_resolved: String, aug_path: String) -> XrtCmdRes {
    let envp = vec![cons("PATH", aug_path), cons("MAKEFLAGS", None), cons("MFLAGS", None), cons("MAKELEVEL", None)];
    let mk_argv = append(
        cons(make_resolved, tail(make_parts)),
        vec!["--no-print-directory", "-s", "-C", d, "assemble"]
    );
    let cp_ok = sh::cp_file(sh::path_join(repo_root, "Makefile"), sh::path_join(d, "Makefile"));
    if (!al_truthy(&(cp_ok))) {
        vec![1, "", "assemble-atomicity: failed to copy Makefile\n"]
    } else {
        let r1 = xrt_as_cmd_res(sh::exec_env(envp, mk_argv, ""));
        if (!(al_at(r1, 0) == 0)) {
            r1
        } else if (!(al_truthy(&(xrt_files_eq_raw(out, expected))))) {
            vec![1, "", "assemble-atomicity: make assemble output mismatch\n"]
        } else {
            write_file(out, "stale\n");
            let r2 = xrt_as_cmd_res(sh::exec_env(envp, mk_argv, ""));
            if (!(al_at(r2, 0) == 0)) {
                r2
            } else if (!(al_truthy(&(xrt_files_eq_raw(out, expected))))) {
                vec![1, "", "assemble-atomicity: make assemble failed to rebuild stale output\n"]
            } else {
                let last_bak = sh::path_join(d, "last-module");
                if (!(al_truthy(&(sys_rename(last, last_bak))) && al_truthy(&(sys_mkdir(last))))) {
                    vec![1, "", "assemble-atomicity: failed to replace last module with directory\n"]
                } else {
                    let r3 = xrt_as_cmd_res(sh::exec_env(envp, mk_argv, ""));
                    if (al_at(r3, 0) == 0) {
                        vec![1, "", "make assemble unexpectedly succeeded on directory module\n"]
                    } else if (!(al_truthy(&(xrt_files_eq_raw(out, expected))))) {
                        vec![1, "", "assemble-atomicity: make assemble clobbered output on error\n"]
                    } else {
                        sh::rm_rf(last);
                        let sig_sh = concat("set -eu; d=\"$1\"; last=\"$2\"; out=\"$3\"; exp=\"$4\"; to_bin=\"$5\"; shift 5; ", "writer=\"\"; cleanup_sig() { [ -z \"$writer\" ] || { kill -TERM \"$writer\" 2>/dev/null || true; wait \"$writer\" 2>/dev/null || true; }; rm -f -- \"$last\"; }; ", "trap 'cleanup_sig' EXIT; trap 'cleanup_sig; trap - EXIT; exit 1' HUP INT TERM; ", "mkfifo \"$last\"; ", "\"$to_bin\" 10s \"$@\" > \"$d/interruption\" 2>&1 & writer=$!; ", "while :; do set -- \"$d/src\"/.xa_compiler_all.*; [ ! -s \"$1\" ] || break; ", "if ! kill -0 \"$writer\" 2>/dev/null; then cat \"$d/interruption\"; exit 1; fi; ", "sleep 0.05 2>/dev/null || sleep 1; done; ", "kill -TERM \"$writer\"; if wait \"$writer\" 2>/dev/null; then exit 1; fi; writer=\"\"; ", "rm -f -- \"$last\"; cmp \"$out\" \"$exp\"");
                        let sig_argv = append(vec!["/bin/sh", "-c", sig_sh, "_", d, last, out, expected, to_resolved], mk_argv);
                        let r4 = xrt_as_cmd_res(sh::exec_env(envp, sig_argv, ""));
                        sys_rename(last_bak, last);
                        r4
                    }
                }
            }
        }
    }
}

/// Return the final element of a non-empty list, or nil if empty.
// local
fn xrt_last_item(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        xrt_last_item(tail(xs))
    }
}

/// Port of assemble_atomicity_check: test build/alien --assemble atomicity + optional make assemble checks.
// !caps: (!fs !exec)
pub fn xrt_assemble_atomicity_check(repo_root: String, make_cmd: Val, aug_path: String) -> XrtCmdRes {
    let d = sh::mktemp_dir("alien-asm");
    if d.is_none() {
        vec![1, "", "assemble-atomicity: failed to create temp dir\n"]
    } else {
        let src_dir = sh::path_join(d, "src");
        let alien_bin = sh::path_join(repo_root, "build/alien");
        let out = sh::path_join(d, "src/xa_compiler_all.aln");
        let expected = sh::path_join(d, "expected");
        let mods = xrt_compiler_modules();
        let last_mod = xrt_last_item(mods);
        let last = sh::path_join(d, last_mod);
        let last_bak = sh::path_join(d, "last-module");
        let old_link = sh::path_join(d, "old");
        if (!al_truthy(&(sys_mkdir(src_dir)))) {
            sh::rm_rf(d);
            vec![1, "", "assemble-atomicity: failed to create src dir\n"]
        } else {
            xrt_write_stub_modules(d, mods);
            let r0 = xrt_as_cmd_res(sh::exec_cmd(vec![alien_bin, "--assemble", src_dir], ""));
            if (!(al_at(r0, 0) == 0)) {
                sh::rm_rf(d);
                r0
            } else if (!al_truthy(&(sh::file_p(out)))) {
                sh::rm_rf(d);
                vec![1, "", "assemble-atomicity: build/alien --assemble produced no output\n"]
            } else {
                write_file(expected, read_file(out));
                if (!(al_truthy(&(sys_rename(last, last_bak))) && al_truthy(&(sys_mkdir(last))))) {
                    sh::rm_rf(d);
                    vec![1, "", "assemble-atomicity: failed to stage directory module\n"]
                } else {
                    let r1 = xrt_as_cmd_res(sh::exec_cmd(vec![alien_bin, "--assemble", src_dir], ""));
                    if (al_at(r1, 0) == 0) {
                        sh::rm_rf(d);
                        vec![1, "", "build/alien --assemble unexpectedly succeeded on directory module\n"]
                    } else if (!(al_truthy(&(xrt_files_eq_raw(out, expected))))) {
                        sh::rm_rf(d);
                        vec![1, "", "assemble-atomicity: build/alien --assemble clobbered output on error\n"]
                    } else {
                        sh::rm_rf(last);
                        if (!(al_truthy(&(sys_rename(last_bak, last))))) {
                            sh::rm_rf(d);
                            vec![1, "", "assemble-atomicity: failed to restore last module\n"]
                        } else {
                            write_file(out, "previous\n");
                            let hl_ok = sh::hardlink(out, old_link);
                            let r2 = if al_truthy(&(hl_ok)) {
                                xrt_as_cmd_res(sh::exec_cmd(vec![alien_bin, "--assemble", src_dir], ""))
                            } else {
                                vec![1, "", "assemble-atomicity: hardlink failed\n"]
                            };
                            if (!(al_at(r2, 0) == 0)) {
                                sh::rm_rf(d);
                                r2
                            } else if ((!al_truthy(&(sh::file_p(old_link)))) || (!(read_file(old_link) == "previous\n"))) {
                                sh::rm_rf(d);
                                vec![1, "", "assemble-atomicity: build/alien --assemble overwrote hardlink in place\n"]
                            } else if (!(al_truthy(&(xrt_files_eq_raw(out, expected))))) {
                                sh::rm_rf(d);
                                vec![1, "", "assemble-atomicity: hardlink replacement output mismatch\n"]
                            } else {
                                let mp0 = s::split_ws((if stringp(make_cmd) { make_cmd } else { "" }));
                                let mp = (if mp0.is_none() { vec!["make"] } else { mp0 });
                                let mbin = head(mp);
                                let mres = xrt_resolve_bin_in_path(mbin, aug_path);
                                let tres = xrt_which_in_path("timeout", aug_path);
                                if ((!mres.is_none()) && (!tres.is_none())) {
                                    let rm = xrt_assemble_make_checks(repo_root, d, out, expected, last, mp, mres, tres, aug_path);
                                    sh::rm_rf(d);
                                    rm
                                } else {
                                    let sk = concat(if mres.is_none() {
                                        concat("[SKIP] assemble-atomicity (make assemble checks): ", mbin, " not found\n")
                                    } else {
                                        ""
                                    }, if tres.is_none() {
                                        "[SKIP] assemble-atomicity (make assemble checks): timeout not found\n"
                                    } else {
                                        ""
                                    });
                                    sh::rm_rf(d);
                                    vec![0, sk, ""]
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Build argv invoking a ported executable Alien script through build/alien-run.
pub fn xrt_aln_script(repo_root: Val, aln_rel: Val, extra_args: Val) -> Val {
    cons(sh::path_join(repo_root, "build/alien-run"), cons(aln_rel, extra_args))
}

/// Build argv invoking one of the kept POSIX shell scripts through /bin/sh.
pub fn xrt_sh_script(sh_rel: Val, extra_args: Val) -> Val {
    cons("/bin/sh", cons(sh_rel, extra_args))
}

/// Execute argv inside repo-root with env-pairs, skipping the cd shell wrapper when already in repo-root.
// !caps: !exec
pub fn xrt_exec_in_repo(repo_root: String, need_cd: bool, env_pairs: Val, argv: XrtStrList) -> XrtCmdRes {
    xrt_as_cmd_res(if al_truthy(&(need_cd)) {
        sh::exec_in_dir(repo_root, env_pairs, argv, "")
    } else {
        sh::exec_env(env_pairs, argv, "")
    })
}

/// Run bench/verify/run_verify.aln --summary-selftest directly via build/alien-run (zero bash dependency).
// !caps: (!fs-ro !exec)
pub fn xrt_verify_summary_selftest(repo_root: String, need_cd: bool, script_path: String) -> XrtCmdRes {
    let aln_abs = sh::path_join(repo_root, "bench/verify/run_verify.aln");
    let envp = vec![cons("PATH", script_path)];
    if (!al_truthy(&(sh::file_p(aln_abs)))) {
        vec![1, "", "[FAIL] bench/verify/run_verify.aln: file not found\n"]
    } else {
        xrt_exec_in_repo(repo_root, need_cd, envp, xrt_aln_script(repo_root, "bench/verify/run_verify.aln", vec!["--summary-selftest"]))
    }
}

/// Run bench/verify/run_verify.aln directly via build/alien-run (zero bash dependency; fails closed if missing).
// !caps: (!fs-ro !exec)
pub fn xrt_run_verify_cmd(repo_root: String, need_cd: bool, script_path: String, extra_args: XrtStrList) -> XrtCmdRes {
    let aln_abs = sh::path_join(repo_root, "bench/verify/run_verify.aln");
    let envp = vec![cons("PATH", script_path)];
    if (!al_truthy(&(sh::file_p(aln_abs)))) {
        vec![1, "", "[FAIL] bench/verify/run_verify.aln: file not found\n"]
    } else {
        xrt_exec_in_repo(repo_root, need_cd, envp, xrt_aln_script(repo_root, "bench/verify/run_verify.aln", extra_args))
    }
}

/// Run a raw-socket TCP wire/auth check script for a given target inside a private temp dir ([SKIP] if python3 missing).
// !caps: (!fs-ro !exec)
pub fn xrt_tcp_check(repo_root: String, need_cd: bool, script_path: String, kind: String, be: String) -> XrtCmdRes {
    let is_wire = (kind == "wire");
    let label_base = (if al_truthy(&(is_wire)) { "tcp-wire-and-mailbox-cap" } else { "tcp-handshake-negative-auth" });
    let sh_rel = (if al_truthy(&(is_wire)) { "tests/act_tcp_check.sh" } else { "tests/act_auth_check.sh" });
    let pfx = (if al_truthy(&(is_wire)) { "acttcp" } else { "actauth" });
    if ((!(be == "aarch64")) && (xrt_which_in_path("python3", script_path)).is_none()) {
        vec![0, concat("[SKIP] ", label_base, " (", be, "): python3 not found\n"), ""]
    } else {
        let td = sh::mktemp_dir(pfx);
        if td.is_none() {
            vec![1, "", concat(label_base, ": failed to create temp dir\n")]
        } else {
            let res = xrt_exec_in_repo(repo_root, need_cd, vec![cons("PATH", script_path), cons("TARGET", be)], xrt_sh_script(sh_rel, vec![td]));
            sh::rm_rf(td);
            res
        }
    }
}

/// Run a script inside a private temp dir passed as its final argument, removing the temp dir afterward.
// !caps: (!fs-ro !exec)
pub fn xrt_temp_cmd(repo_root: String, need_cd: bool, pfx: String, argv_prefix: XrtStrList, env_pairs: Val) -> XrtCmdRes {
    let td = sh::mktemp_dir(pfx);
    if td.is_none() {
        vec![1, "", concat(pfx, ": failed to create temp dir\n")]
    } else {
        let res = xrt_exec_in_repo(repo_root, need_cd, env_pairs, append(argv_prefix, vec![td]));
        sh::rm_rf(td);
        res
    }
}

/// Run the ELF showcase after delaying the compiler beyond the old fixed startup wait.
// !caps: (!fs !exec !try)
pub fn xrt_run_remote_jit_elf(repo_root: String, need_cd: bool, script_path: String, bin: String, work: String) -> XrtCmdRes {
    let ck = sh::rand_hex(24);
    let env = vec![cons("PATH", script_path), cons("ALIEN_NODE_COOKIE", ck)];
    let sleep_bin = sh::sys_which("sleep");
    if sleep_bin.is_none() {
        let r = xrt_exec_in_repo(repo_root, need_cd, env, vec![bin, "--call", "demo", "--args", "(\"build/alien-compiler\")"]);
        vec![
            al_at(r, 0),
            concat("[SKIP] delayed remote JIT startup: sleep not found\n", al_at(r, 1)),
            al_at(r, 2)
        ]
    } else {
        let comp = sh::path_join(work, "remote_jit_delayed_compiler");
        let wrapper = concat("#!/bin/sh\n", sleep_bin, " 1 || exit $?\nexec build/alien-compiler \"$@\"\n");
        if al_truthy(&(sh::write_atomic(comp, wrapper, 448))) {
            xrt_exec_in_repo(repo_root, need_cd, env, vec![bin, "--call", "demo", "--args", format_sexp(vec![comp])])
        } else {
            vec![1, "", "remote_jit_tcp: failed to stage delayed compiler\n"]
        }
    }
}

/// Check that a server launch failure reports the child exit and leaves no staged files behind.
// !caps: (!fs-ro !exec)
pub fn xrt_ex_remote_jit_cleanup(repo_root: String, need_cd: bool, script_path: String, bin: String) -> XrtCmdRes {
    let td = sh::mktemp_dir("rjitfail");
    if td.is_none() {
        vec![1, "", "remote_jit_tcp cleanup: failed to create temp dir"]
    } else {
        let env = vec![
            cons("PATH", script_path),
            cons("TMPDIR", td),
            cons("ALIEN_NODE_BIND", "127.0.0.1"),
            cons("ALIEN_NODE_COOKIE", sh::rand_hex(24))
        ];
        let r = xrt_exec_in_repo(repo_root, need_cd, env, vec![bin, "--call", "demo", "--args", format_sexp(vec![sh::path_join(td, "missing-compiler")])]);
        let left = sys_readdir(td);
        let cleaned = sh::rm_rf(td);
        if (!((al_at(r, 0) == 1) &&
            al_truthy(&(s::contains(al_at(r, 2), "Remote JIT server exited (rc=127):"))))) {
            vec![
                1,
                al_at(r, 1),
                concat("remote_jit_tcp cleanup: expected the server's launch failure: ", al_at(r, 2))
            ]
        } else if al_truthy(&(left)) {
            vec![1, "", concat("remote_jit_tcp cleanup: staging directory leaked: ", format_sexp(left))]
        } else if cleaned.is_none() {
            vec![1, "", "remote_jit_tcp cleanup: failed to remove test temp dir"]
        } else {
            vec![0, "", ""]
        }
    }
}

/// Compile examples/remote_jit_tcp.aln into the runner's private work directory and run it against a delayed
/// build/alien-compiler JIT server, requiring the exact shipped-AST reply.
// !caps: (!fs !exec !try)
pub fn xrt_ex_remote_jit(repo_root: String, need_cd: bool, script_path: String, work: String) -> XrtCmdRes {
    let want = "(remote-jit-ok #<pid:1.1> (shipped-ast 2000000000000000000000000000000 4))";
    let bin = sh::path_join(work, "ex_remote_jit");
    let env0 = vec![cons("PATH", script_path)];
    let r1 = xrt_exec_in_repo(repo_root, need_cd, env0, vec!["build/alien", "--file", "examples/remote_jit_tcp.aln", "--out-elf", bin]);
    if (!(al_at(r1, 0) == 0)) {
        r1
    } else {
        let r2 = xrt_run_remote_jit_elf(repo_root, need_cd, script_path, bin, work);
        let out2 = s::rstrip_nl(al_at(r2, 1));
        let base_out = xrt_combine_output(al_at(r1, 1), concat(out2, "\n"));
        let base_err = xrt_combine_output(al_at(r1, 2), al_at(r2, 2));
        if (!(al_at(r2, 0) == 0)) {
            vec![al_at(r2, 0), xrt_combine_output(al_at(r1, 1), al_at(r2, 1)), base_err]
        } else if (!(al_truthy(&(s::ends_with(out2, want))))) {
            vec![
                1,
                xrt_combine_output(al_at(r1, 1), concat("FAIL: remote_jit_tcp unexpected output: ", out2, "\n")),
                base_err
            ]
        } else {
            let r3 = xrt_ex_remote_jit_cleanup(repo_root, need_cd, script_path, bin);
            vec![
                al_at(r3, 0),
                xrt_combine_output(base_out, al_at(r3, 1)),
                xrt_combine_output(base_err, al_at(r3, 2))
            ]
        }
    }
}

/// Compile and run the loopback exchange in both a native binary and two evaluator processes.
// !caps: (!fs-ro !exec)
pub fn xrt_ex_tcp_actors(repo_root: String, need_cd: bool, script_path: String, work: String) -> XrtCmdRes {
    let bin = sh::path_join(work, "ex_tcp_actors");
    let env0 = vec![cons("PATH", script_path)];
    let r1 = xrt_exec_in_repo(repo_root, need_cd, env0, vec!["build/alien", "--file", "examples/tcp_actors.aln", "--out-elf", bin]);
    if (!(al_at(r1, 0) == 0)) {
        r1
    } else {
        let env = cons(cons("ALIEN_NODE_BIND", "127.0.0.1"), cons(cons("ALIEN_NODE_COOKIE", sh::rand_hex(24)), env0));
        let r2 = xrt_exec_in_repo(repo_root, need_cd, env, vec![bin, "--call", "demo"]);
        if (!(al_at(r2, 0) == 0)) {
            r2
        } else {
            let r3 = xrt_exec_in_repo(repo_root, need_cd, env, vec![
                "build/alien-eval",
                "--eval-file",
                "examples/tcp_actors.aln",
                "--call",
                "demo-with-server",
                "--args",
                "((\"build/alien-eval\" \"--eval-file\" \"examples/tcp_actors.aln\"))"
            ]);
            let want = "(tcp-actors-ok 2000000000000000000000000000000 4)";
            if (!(al_at(r3, 0) == 0)) {
                r3
            } else if (!((s::rstrip_nl(al_at(r2, 1)) == want) && (s::rstrip_nl(al_at(r3, 1)) == want))) {
                vec![
                    1,
                    xrt_combine_output(al_at(r2, 1), al_at(r3, 1)),
                    "TCP actor exchange returned an unexpected result"
                ]
            } else {
                vec![
                    0,
                    xrt_combine_output(al_at(r1, 1), al_at(r2, 1)),
                    xrt_combine_output(al_at(r1, 2), al_at(r2, 2))
                ]
            }
        }
    }
}

/// Construct a tagged job spec vector #(kind label log-save payload).
pub fn xrt_mk_job(kind: Symbol, label: String, log_save: String, payload: Val) -> XrtJob {
    vec![kind, label, log_save, payload]
}

/// Construct a plain external command job spec #(cmd label log-save #(argv env-pairs cwd timeout-secs)).
pub fn xrt_cmd_job(label: String, log_save: String, argv: XrtStrList, env_pairs: Val, cwd: Val, timeout_secs: Val) -> XrtJob {
    xrt_mk_job(sym("cmd"), label, log_save, vec![argv, env_pairs, cwd, timeout_secs])
}

/// Return the first n elements of xs in order.
// local
fn xrt_take_n(xs: Val, n: i64, acc: Val) -> Val {
    if (xs.is_none() || (n <= 0)) {
        reverse(acc)
    } else {
        xrt_take_n(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))
    }
}

/// Drop the first n elements of xs and return the remaining tail.
// local
fn xrt_drop_n(xs: Val, n: i64) -> Val {
    if (xs.is_none() || (n <= 0)) {
        xs
    } else {
        xrt_drop_n(tail(xs), al_wrap((n - 1)))
    }
}

/// Run build/alien-fmt --check in bounded argv batches so large shard counts never overflow sys-exec argv limits.
// local
// !caps: !exec
fn xrt_fmt_check_batched(files: Val, envp: Val, dir: Val, out_acc: String, err_acc: String, rc_acc: i64) -> XrtCmdRes {
    if files.is_none() {
        vec![rc_acc, out_acc, err_acc]
    } else {
        let batch = xrt_take_n(files, 100, None);
        let rest = xrt_drop_n(files, 100);
        let argv = cons("build/alien-fmt", cons("--check", batch));
        let r = xrt_as_cmd_res(if dir.is_none() {
            sh::exec_env(envp, argv, "")
        } else {
            sh::exec_in_dir(dir, envp, argv, "")
        });
        let rc2 = (if (!(al_at(r, 0) == 0)) { al_at(r, 0) } else { rc_acc });
        xrt_fmt_check_batched(rest, envp, dir, xrt_combine_output(out_acc, al_at(r, 1)), xrt_combine_output(err_acc, al_at(r, 2)), rc2)
    }
}

/// Execute one tagged job; the caller owns the outer error boundary for reporting unhandled failures.
// !caps: (!io !fs !exec !try)
pub fn xrt_exec_job(job: XrtJob) -> XrtJobRes {
    let kind = al_at(job, 0);
    let pay = al_at(job, 3);
    let t0 = sys_time_ns();
    let res = (if al_eq(kind, sym("cmd")) { {
        let argv = al_at(pay, 0);
        let envp = al_at(pay, 1);
        let dir = al_at(pay, 2);
        let tsecs = al_at(pay, 3);
        xrt_as_cmd_res((if (dir.is_none() && tsecs.is_none()) { sh::exec_env(envp, argv, "") } else { (if dir.is_none() { sh::exec_timeout(tsecs, envp, argv, "") } else { (if tsecs.is_none() { sh::exec_in_dir(dir, envp, argv, "") } else { {
            let sh_argv = cons(
                "/bin/sh",
                cons(
                    "-c",
                    cons(
                        "CDPATH=; d=\"$1\"; case \"$d\" in -) d=\"./-\";; esac; cd -- \"$d\" && shift && exec -- \"$@\"",
                        cons("_", cons(dir, argv))
                    )
                )
            );
            sh::exec_timeout(tsecs, envp, sh_argv, "")
        } }) }) }))
    } } else { (if al_eq(kind, sym("temp-cmd")) { xrt_temp_cmd(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3), al_at(pay, 4)) } else { (if al_eq(kind, sym("dup-defs")) { xrt_dup_defs_check(pay) } else { (if al_eq(kind, sym("stage0-map")) { xrt_stage0_map_check(pay) } else { (if al_eq(kind, sym("stage0-vm")) { xrt_stage0_vm_selftest(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2)) } else { (if al_eq(kind, sym("assemble-atomicity")) { xrt_assemble_atomicity_check(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2)) } else { (if al_eq(kind, sym("fmt-check")) { xrt_fmt_check_batched(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), "", "", 0) } else { (if al_eq(kind, sym("verify-selftest")) { xrt_verify_summary_selftest(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2)) } else { (if al_eq(kind, sym("verify-cmd")) { xrt_run_verify_cmd(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3)) } else { (if al_eq(kind, sym("tcp-check")) { xrt_tcp_check(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3), al_at(pay, 4)) } else { (if al_eq(kind, sym("ex-remote-jit")) { xrt_ex_remote_jit(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3)) } else { (if al_eq(kind, sym("ex-tcp-actors")) { xrt_ex_tcp_actors(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3)) } else { vec![1, "", concat("alien-runner: unknown job kind: ", kind.to_string())] }) }) }) }) }) }) }) }) }) }) }) });
    let t1 = sys_time_ns();
    let ms = (if (t1 > t0) { al_div((t1 - t0), 1000000) } else { 0 });
    vec![al_at(res, 0), al_at(res, 1), al_at(res, 2), ms]
}

/// Execute one job spec guarded by a single-depth xa-try boundary, returning #(rc out err elapsed-ms).
// !caps: (!io !fs !exec !try)
pub fn xrt_exec_job_safe(job: XrtJob) -> XrtJobRes {
    let t0 = sys_time_ns();
    let tr = xa_try(
        (|| -> XrtJobRes {
            xrt_exec_job(job)
        })
    );
    if al_eq(al_at(tr, 0), sym("ok")) {
        al_at(tr, 1)
    } else {
        let t1 = sys_time_ns();
        let ms = (if (t1 > t0) { al_div((t1 - t0), 1000000) } else { 0 });
        vec![1, "", concat("alien-runner: unhandled step error: ", (al_at(tr, 1)).to_string(), "\n"), ms]
    }
}

/// Run one job serially and record its output and verdict in runner state (no duration suffix on serial runs).
// !caps: (!io !fs !exec !try)
pub fn xrt_run_serial_step(st: XrtState, job: XrtJob) -> XrtState {
    let res = xrt_exec_job_safe(job);
    let comb = xrt_combine_output(al_at(res, 1), al_at(res, 2));
    xrt_record_step(st, al_at(job, 1), comb, al_at(res, 0), "", al_at(job, 2))
}

/// Run a list of jobs serially in order, threading runner state.
// !caps: (!io !fs !exec !try)
pub fn xrt_run_serial_list(st: XrtState, jobs: Vec<XrtJob>) -> XrtState {
    if jobs.is_none() {
        st
    } else {
        xrt_run_serial_list(xrt_run_serial_step(st, head(jobs)), tail(jobs))
    }
}

/// Test whether every job in jobs has kind 'cmd so the wave can delegate directly to exp.sh/run-parallel.
pub fn xrt_all_cmd_jobs_p(jobs: Vec<XrtJob>) -> bool {
    if jobs.is_none() {
        true
    } else if al_eq(al_at(head(jobs), 0), sym("cmd")) {
        xrt_all_cmd_jobs_p(tail(jobs))
    } else {
        None
    }
}

/// Convert a list of 'cmd jobs into exp.sh/run-parallel 5-element spec vectors #(id argv env-pairs cwd timeout-secs).
pub fn xrt_jobs_to_sh_specs(jobs: Vec<XrtJob>, acc: Val) -> Val {
    if jobs.is_none() {
        reverse(acc)
    } else {
        let j = head(jobs);
        let pay = al_at(j, 3);
        xrt_jobs_to_sh_specs(tail(jobs), cons(vec![al_at(j, 1), al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3)], acc))
    }
}

/// Replay ordered subprocess results; missing or mismatched records must never turn into a passing wave.
// !caps: (!io !fs !try)
pub fn xrt_record_sh_results(st: XrtState, jobs: Vec<XrtJob>, results: Val) -> XrtState {
    if jobs.is_none() {
        if results.is_none() {
            st
        } else {
            xrt_record_step(st, "unexpected extra wave result", "", 1, "", "")
        }
    } else {
        let j = head(jobs);
        let label = al_at(j, 1);
        let r = head(results);
        let st2 = (if results.is_none() { xrt_record_step(st, label, "[FAIL] wave job produced no result\n", 1, "", al_at(j, 2)) } else { (if (!(al_at(r, 0) == label)) { xrt_record_step(st, label, "[FAIL] wave result does not match its job\n", 1, "", al_at(j, 2)) } else { {
            let comb = xrt_combine_output(al_at(r, 2), al_at(r, 3));
            let sec_str = concat((al_div(al_at(r, 4), 1000)).to_string(), "s");
            xrt_record_step(st, label, comb, al_at(r, 1), sec_str, al_at(j, 2))
        } }) });
        xrt_record_sh_results(st2, tail(jobs), tail(results))
    }
}

/// OS-thread worker actor loop executing heterogeneous wave jobs until receiving a nil shutdown sentinel.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_wave_worker_loop(parent: Pid) -> Val {
    let msg = recv();
    if msg.is_none() {
        None
    } else {
        let idx = al_at(msg, 0);
        let job = al_at(msg, 1);
        let res = xrt_exec_job_safe(job);
        send(parent, vec![sym("xrt-done"), self_(), idx, res]);
        xrt_wave_worker_loop(parent)
    }
}

/// Tag each job with its 0-based submission index, returning (values total indexed-items).
pub fn xrt_index_jobs(jobs: Vec<XrtJob>, idx: i64, acc: Vec<XrtIdxJob>) -> (i64, Vec<XrtIdxJob>) {
    if jobs.is_none() {
        (idx, reverse(acc))
    } else {
        xrt_index_jobs(tail(jobs), al_wrap((idx + 1)), cons(vec![idx, head(jobs)], acc))
    }
}

/// Spawn and monitor nw bounded OS-thread worker actors reporting back to parent.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_spawn_workers(parent: Pid, nw: i64, acc: Vec<Pid>) -> Vec<Pid> {
    if (nw <= 0) {
        acc
    } else {
        let pid = spawn(xrt_wave_worker_loop, vec![parent]);
        monitor(pid);
        xrt_spawn_workers(parent, al_wrap((nw - 1)), cons(pid, acc))
    }
}

/// Build a HAMT membership set tracking monitored worker PIDs whose DOWN notices have not yet been drained.
pub fn xrt_init_live(pids: Vec<Pid>, acc: XrtPidSet) -> XrtPidSet {
    if pids.is_none() {
        acc
    } else {
        xrt_init_live(tail(pids), map_put(acc, head(pids), true))
    }
}

/// Dispatch one initial job to each worker actor and return (values rem-jobs pending active-map).
// !caps: !actors
pub fn xrt_dispatch_init(pids: Vec<Pid>, items: Vec<XrtIdxJob>, pending: i64, active: XrtActiveMap) -> (Vec<XrtIdxJob>, i64, XrtActiveMap) {
    if (pids.is_none() || items.is_none()) {
        (items, pending, active)
    } else {
        let wpid = head(pids);
        let item = head(items);
        send(wpid, item);
        xrt_dispatch_init(tail(pids), tail(items), al_wrap((pending + 1)), map_put(active, wpid, item))
    }
}

/// Synthesize failure results for queued items if every monitored worker crashes unexpectedly.
pub fn xrt_fail_remaining(rem_items: Vec<XrtIdxJob>, reason: Val, results: XrtResMap) -> XrtResMap {
    if rem_items.is_none() {
        results
    } else {
        let item = head(rem_items);
        let idx = al_at(item, 0);
        let err_res = vec![
            1,
            "",
            concat("[FAIL] wave job wrapper died without reporting a result: ", reason.to_string(), "\n"),
            0
        ];
        xrt_fail_remaining(tail(rem_items), reason, map_put(results, idx, err_res))
    }
}

/// Coordinator loop collecting OS-thread worker results and monitor DOWN notices while feeding queued jobs.
// !caps: !actors
pub fn xrt_wave_coord_loop(rem_items: Vec<XrtIdxJob>, pending: i64, results: XrtResMap, active: XrtActiveMap, live: XrtPidSet) -> (XrtResMap, XrtPidSet) {
    if (pending <= 0) {
        (results, live)
    } else {
        let ev = {
            let __xar_msg = recv(); // recv-match
            if ((is_vec(__xar_msg) && __xar_msg.len() == 4 && (__xar_msg[0] == sym("xrt-done"))) &&
                (|wpid, idx, res| live.contains_key(wpid))(__xar_msg[1], __xar_msg[2], __xar_msg[3])) {
                let wpid = __xar_msg[1];
                let idx = __xar_msg[2];
                let res = __xar_msg[3];
                vec![sym("done"), wpid, idx, res]
            } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
                (|wpid, reason| live.contains_key(wpid))(head(tail(__xar_msg)), head(tail(tail(__xar_msg))))) {
                let wpid = head(tail(__xar_msg));
                let reason = head(tail(tail(__xar_msg)));
                vec![sym("down"), wpid, reason]
            } else {
                None
            }
        };
        if al_eq(al_at(ev, 0), sym("done")) {
            let wpid = al_at(ev, 1);
            let idx = al_at(ev, 2);
            let res = al_at(ev, 3);
            let results1 = map_put(results, idx, res);
            let active1 = (if active.contains_key(wpid) { map_del(active, wpid) } else { active });
            if rem_items.is_none() {
                send(wpid, None);
                xrt_wave_coord_loop(None, al_wrap((pending - 1)), results1, active1, live)
            } else {
                let nxt = head(rem_items);
                send(wpid, nxt);
                xrt_wave_coord_loop(tail(rem_items), pending, results1, map_put(active1, wpid, nxt), live)
            }
        } else {
            let wpid = al_at(ev, 1);
            let reason = al_at(ev, 2);
            let live1 = map_del(live, wpid);
            if (!active.contains_key(wpid)) {
                xrt_wave_coord_loop(rem_items, pending, results, active, live1)
            } else {
                let item = active.get(wpid);
                let idx = al_at(item, 0);
                let err_res = vec![
                    1,
                    "",
                    concat("[FAIL] wave job wrapper died without reporting a result: ", reason.to_string(), "\n"),
                    0
                ];
                let results1 = map_put(results, idx, err_res);
                let active1 = map_del(active, wpid);
                let pending1 = al_wrap((pending - 1));
                if ((pending1 <= 0) && pairp(rem_items)) {
                    (xrt_fail_remaining(rem_items, reason, results1), live1)
                } else {
                    xrt_wave_coord_loop(rem_items, pending1, results1, active1, live1)
                }
            }
        }
    }
}

/// Drain remaining worker monitor DOWN notices so none leak into subsequent wave calls.
// !caps: !actors
pub fn xrt_drain_downs(live: XrtPidSet) -> Val {
    if (live.len() <= 0) {
        None
    } else {
        let wpid = {
            let __xar_msg = recv(); // recv-match
            if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
                (|p| live.contains_key(p))(head(tail(__xar_msg)))) {
                let p = head(tail(__xar_msg));
                p
            } else {
                None
            }
        };
        xrt_drain_downs(map_del(live, wpid))
    }
}

/// Replay indexed actor-pool results 0..total-1 in deterministic submission order into runner state.
// !caps: (!io !fs !try)
pub fn xrt_record_actor_results(st: XrtState, jobs: Vec<XrtJob>, idx: i64, results: XrtResMap) -> XrtState {
    if jobs.is_none() {
        st
    } else {
        let j = head(jobs);
        let raw = (if results.contains_key(idx) { results.get(idx) } else { None });
        let r = (if (!raw.is_none()) { raw } else { vec![1, "", "[FAIL] wave job produced no result\n", 0] });
        let comb = xrt_combine_output(al_at(r, 1), al_at(r, 2));
        let sec_str = concat((al_div(al_at(r, 3), 1000)).to_string(), "s");
        let st2 = xrt_record_step(st, al_at(j, 1), comb, al_at(r, 0), sec_str, al_at(j, 2));
        xrt_record_actor_results(st2, tail(jobs), al_wrap((idx + 1)), results)
    }
}

/// Clamp a wave worker count to 1..64 so high -j values are not artificially capped to 16 on Wave 1.
pub fn xrt_clamp_wave_jobs(n: Val) -> i64 {
    if (!numberp(n)) {
        1
    } else if (n < 1) {
        1
    } else if (n > 64) {
        64
    } else {
        n
    }
}

/// Identify known multi-second Wave 1 and example jobs so LPT scheduling dispatches them first to minimize straggler tails.
// local
fn xrt_heavy_job_p(label: String) -> bool {
    (
        (label == "air-m6-selfhost") ||
        (
            (label == "air-m4b-selftest") ||
            (
                (label == "air-m5b-selftest") ||
                (
                    (label == "alien-fmt --check") ||
                    (
                        (label == "alien-ir-verify --self-test") ||
                        (
                            (label == "cli-flag-handling") ||
                            (
                                (label == "air-m3-selftest") ||
                                (
                                    (label == "air-m4b-jit-selftest") ||
                                    (
                                        (label == "air-m6-features") ||
                                        (
                                            (label == "alien-s-selftest") ||
                                            (
                                                (label == "alien-s-num-selftest") ||
                                                (
                                                    (label == "sync-doc-links --check") ||
                                                    (
                                                        (label == "stage0_vm --self-test") ||
                                                        (
                                                            (label == "alien-opt --self-test") ||
                                                            (
                                                                (label == "alien-render --self-test") ||
                                                                (
                                                                    (label == "alien-verify --self-test") ||
                                                                    (
                                                                        (label == "example: remote_jit_tcp.aln") ||
                                                                        ((label == "example: macros_demo.aln") || (label == "example: tcp_actors.aln"))
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Partition indexed wave items into heavy-first LPT dispatch order while keeping original 0-based indices for deterministic replay.
// local
fn xrt_prioritize_items(items: Vec<XrtIdxJob>, heavy: Vec<XrtIdxJob>, light: Vec<XrtIdxJob>) -> Vec<XrtIdxJob> {
    if items.is_none() {
        append(reverse(heavy), reverse(light))
    } else {
        let it = head(items);
        let lbl = al_at(al_at(it, 1), 1);
        if al_truthy(&(xrt_heavy_job_p(lbl))) {
            xrt_prioritize_items(tail(items), cons(it, heavy), light)
        } else {
            xrt_prioritize_items(tail(items), heavy, cons(it, light))
        }
    }
}

/// Execute a wave of jobs using the monitored OS-thread actor pool with LPT dispatch and deterministic submission-order replay.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_run_wave_actors(st: XrtState, max_jobs: Val, jobs: Vec<XrtJob>) -> XrtState {
    if jobs.is_none() {
        st
    } else {
        let mj = xrt_clamp_wave_jobs(max_jobs);
        let (total, items): (i64, Vec<XrtIdxJob>) = xrt_index_jobs(jobs, 0, None);
        let dispatch_items = xrt_prioritize_items(items, None, None);
        let nw = (if (mj < total) { mj } else { total });
        let pids = xrt_spawn_workers(self_(), nw, None);
        let live0 = xrt_init_live(pids, Map::new());
        let (rem, pend, active): (Vec<XrtIdxJob>, i64, XrtActiveMap) = xrt_dispatch_init(pids, dispatch_items, 0, Map::new());
        let (res_map, live_rem): (XrtResMap, XrtPidSet) = xrt_wave_coord_loop(rem, pend, Map::new(), active, live0);
        let _drain = xrt_drain_downs(live_rem);
        xrt_record_actor_results(st, jobs, 0, res_map)
    }
}

/// Execute a wave of jobs with bounded concurrency (delegating pure-cmd waves to exp.sh/run-parallel).
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_run_wave(st: XrtState, max_jobs: Val, jobs: Vec<XrtJob>) -> XrtState {
    if jobs.is_none() {
        st
    } else if al_truthy(&(xrt_all_cmd_jobs_p(jobs))) {
        let mj = xrt_cap16((if numberp(max_jobs) { max_jobs } else { 1 }));
        let specs = xrt_jobs_to_sh_specs(jobs, None);
        let results = sh::run_parallel(mj, specs);
        xrt_record_sh_results(st, jobs, results)
    } else {
        xrt_run_wave_actors(st, max_jobs, jobs)
    }
}

/// Collect xa_*.aln files from tool shard subdirectories under tools/ (excluding cli, scripts, bootstrap, ci).
// local
// !caps: !fs-ro
fn xrt_tool_shard_files_loop(repo_root: Val, tools_abs: Val, entries: Val, acc: Val) -> Val {
    if entries.is_none() {
        acc
    } else {
        let e = head(entries);
        if ((e == ".") ||
            (e == "..") ||
            al_truthy(&(s::starts_with(e, "."))) ||
            (e == "cli") ||
            (e == "scripts") ||
            (e == "bootstrap") ||
            (e == "ci")) {
            xrt_tool_shard_files_loop(repo_root, tools_abs, tail(entries), acc)
        } else {
            let sub_abs = sh::path_join(tools_abs, e);
            if al_truthy(&(sh::dir_p(sub_abs))) {
                let rel_dir = concat("tools/", e);
                xrt_tool_shard_files_loop(repo_root, tools_abs, tail(entries), append(acc, xrt_list_matching_files(repo_root, rel_dir, "xa_", ".aln", None)))
            } else {
                xrt_tool_shard_files_loop(repo_root, tools_abs, tail(entries), acc)
            }
        }
    }
}

/// Discover all xa_*.aln tool shard files across tools/<subdir>/ (excluding tools/cli/).
// local
// !caps: !fs-ro
fn xrt_tool_shard_files(repo_root: Val) -> Val {
    let tools_abs = sh::path_join(repo_root, "tools");
    if (!al_truthy(&(sh::dir_p(tools_abs)))) {
        None
    } else {
        xrt_tool_shard_files_loop(repo_root, tools_abs, s::sort_strings(sys_readdir(tools_abs)), None)
    }
}

/// Static benchmark source paths checked by alien-fmt --check.
// local
fn xrt_fmt_check_bench_files() -> Val {
    vec![
        "bench/vib_rotor/alien_arm.aln",
        "bench/vib_rotor/run.aln",
        "bench/plasma_mhd/alien_arm.aln",
        "bench/plasma_mhd/run.aln",
        "bench/echem_battery/alien_arm.aln",
        "bench/echem_battery/run.aln",
        "bench/power_grid/alien_arm.aln",
        "bench/power_grid/run.aln",
        "bench/astro_ephem/alien_arm.aln",
        "bench/astro_ephem/run.aln",
        "bench/rf_network/alien_arm.aln",
        "bench/rf_network/run.aln",
        "bench/sph_xpbd/alien_arm.aln",
        "bench/sph_xpbd/run.aln",
        "bench/color_cie/alien_arm.aln",
        "bench/color_cie/run.aln",
        "bench/mvg/alien_arm.aln",
        "bench/mvg/run.aln",
        "bench/sharm_optics/alien_arm.aln",
        "bench/sharm_optics/run.aln",
        "bench/mplan/alien_arm.aln",
        "bench/mplan/run.aln",
        "bench/poly2d/alien_arm.aln",
        "bench/poly2d/run.aln",
        "bench/gopt/alien_arm.aln",
        "bench/gopt/run.aln",
        "bench/heat_transfer/alien_arm.aln",
        "bench/heat_transfer/run.aln",
        "bench/manifold/alien_arm.aln",
        "bench/manifold/run.aln",
        "bench/bvp_colloc/alien_arm.aln",
        "bench/bvp_colloc/run.aln",
        "bench/tomo_radon/alien_arm.aln",
        "bench/tomo_radon/run.aln",
        "bench/struct_frame/alien_arm.aln",
        "bench/struct_frame/run.aln",
        "bench/sat/run.aln",
        "bench/sat/sat_alien.aln",
        "bench/sat/dlx_alien.aln",
        "bench/sat/maxsat_alien.aln",
        "bench/specfn/alien_arm.aln",
        "bench/specfn/run.aln",
        "bench/seis_ray/alien_arm.aln",
        "bench/seis_ray/run.aln",
        "bench/quad_nd/alien_arm.aln",
        "bench/quad_nd/run.aln",
        "bench/pcloud/alien_arm.aln",
        "bench/pcloud/run.aln",
        "bench/robo/alien_arm.aln",
        "bench/robo/run.aln",
        "bench/pgm/alien_arm.aln",
        "bench/pgm/run.aln",
        "bench/interp_rbf/alien_arm.aln",
        "bench/interp_rbf/run.aln",
        "bench/tsa/alien_arm.aln",
        "bench/tsa/run.aln",
        "bench/nfilt/alien_arm.aln",
        "bench/nfilt/run.aln",
        "bench/ntheory/alien_arm.aln",
        "bench/ntheory/run.aln",
        "bench/ssm/alien_arm.aln",
        "bench/ssm/run.aln",
        "bench/sysid/alien_arm.aln",
        "bench/sysid/run.aln",
        "bench/ecc/alien_arm.aln",
        "bench/ecc/run.aln",
        "bench/orbital/alien_arm.aln",
        "bench/orbital/run.aln",
        "bench/cas_poly/alien_arm.aln",
        "bench/cas_poly/run.aln",
        "bench/geodesy/alien_arm.aln",
        "bench/geodesy/run.aln",
        "bench/dist_copula/run.aln",
        "bench/dist_copula/alien_arm.aln",
        "bench/prox_opt/alien_arm.aln",
        "bench/prox_opt/run.aln",
        "bench/mini_alien.aln",
        "bench/workload_eval.aln",
        "bench/survival/run.aln",
        "bench/survival/alien_arm.aln",
        "bench/f64_bench_run.aln",
        "bench/hmac_bench_run.aln",
        "bench/milp/run.aln",
        "bench/milp/alien_arm.aln",
        "bench/run_bench.aln",
        "bench/verify/verif_targets.aln",
        "bench/verify/opt_law_obligations.aln",
        "bench/verify/audit_verif.aln",
        "bench/verify/run_verify.aln",
        "bench/pdf/pdf_report.aln",
        "bench/pdf/run_pdf_bench.aln",
        "bench/linalg_fft/alien_arm.aln",
        "bench/linalg_fft/run_bench.aln",
        "bench/graph_analytics/alien_arm.aln",
        "bench/graph_analytics/run.aln",
        "bench/econ/alien_arm.aln",
        "bench/econ/run.aln",
        "bench/tensor_decomp/alien_arm.aln",
        "bench/tensor_decomp/run.aln",
        "bench/sig_stats/alien_arm.aln",
        "bench/sig_stats/run.aln",
        "bench/bzip2_xz/run.aln",
        "bench/bzip2_xz/worker.aln",
        "bench/audio/run.aln",
        "bench/audio/bench_audio.aln",
        "bench/ot/run.aln",
        "bench/ot/alien_arm.aln",
        "bench/tsdb/run.aln",
        "bench/tsdb/driver.aln",
        "bench/tsdb/fixtures.aln",
        "bench/search/run.aln",
        "bench/search/bm25_alien.aln",
        "bench/search/hnsw_alien.aln",
        "bench/raster/scene.aln",
        "bench/raster/run.aln",
        "bench/physics2d/scene.aln",
        "bench/physics2d/run.aln",
        "bench/physics3d/scene.aln",
        "bench/physics3d/run.aln",
        "bench/gif_webp/run.aln",
        "bench/gif_webp/alien_arm.aln",
        "bench/raft/run.aln",
        "bench/raft/driver.aln",
        "bench/ecc_qr/alien_arm.aln",
        "bench/ecc_qr/run.aln",
        "bench/crypto_proto/alien_arm.aln",
        "bench/crypto_proto/run.aln",
        "bench/rope_crdt/workload.aln",
        "bench/rope_crdt/run.aln",
        "bench/h2_ws/run.aln",
        "bench/h2_ws/driver.aln",
        "bench/h2_ws/fixtures.aln",
        "bench/peg/fixtures.aln",
        "bench/peg/peg_alien.aln",
        "bench/peg/run.aln",
        "bench/scicomp/run.aln",
        "bench/scicomp/bench_scicomp.aln",
        "bench/sparse_direct/run.aln",
        "bench/sparse_direct/alien_arm.aln",
        "bench/multigrid/run.aln",
        "bench/multigrid/alien_arm.aln",
        "bench/stiff_ode/run.aln",
        "bench/stiff_ode/alien_arm.aln",
        "bench/nlp_opt/run.aln",
        "bench/nlp_opt/alien_arm.aln",
        "bench/fem/run.aln",
        "bench/fem/alien.aln",
        "bench/fem2d/run.aln",
        "bench/fem2d/alien.aln",
        "bench/bem_hmatrix/run.aln",
        "bench/bem_hmatrix/alien.aln",
        "bench/cfd/run.aln",
        "bench/cfd/alien.aln",
        "bench/fvm_euler/run.aln",
        "bench/fvm_euler/alien.aln",
        "bench/aero_vlm/run.aln",
        "bench/aero_vlm/alien.aln",
        "bench/acoust_room/run.aln",
        "bench/acoust_room/alien.aln",
        "bench/em_fdtd/run.aln",
        "bench/em_fdtd/alien_arm.aln",
        "bench/gp_bo/run.aln",
        "bench/gp_bo/alien.aln",
        "bench/spectral_pde/run.aln",
        "bench/spectral_pde/alien.aln",
        "bench/fmm_levelset/run.aln",
        "bench/fmm_levelset/alien.aln",
        "bench/raytrace/run.aln",
        "bench/raytrace/raytrace_alien.aln",
        "bench/vision/vision_alien.aln",
        "bench/vision/run.aln",
        "bench/bio/alien_arm.aln",
        "bench/bio/run.aln",
        "bench/pathfind/driver.aln",
        "bench/pathfind/run.aln",
        "bench/cas/run.aln",
        "bench/cas/bench_cas.aln",
        "bench/dsp/run.aln",
        "bench/dsp/alien_arm.aln",
        "bench/prob/alien_arm.aln",
        "bench/prob/run.aln",
        "bench/bayes_nuts/alien_arm.aln",
        "bench/bayes_nuts/run.aln",
        "bench/spice/alien_arm.aln",
        "bench/spice/run.aln",
        "bench/hydro_pipe/alien_arm.aln",
        "bench/hydro_pipe/run.aln",
        "bench/quant/alien_arm.aln",
        "bench/quant/run.aln",
        "bench/html5/alien_arm.aln",
        "bench/html5/run.aln",
        "bench/jsonschema/run.aln",
        "bench/jsonschema/alien_arm.aln",
        "bench/jsonschema/fixtures.aln",
        "bench/datalog/fixtures.aln",
        "bench/datalog/datalog_alien.aln",
        "bench/datalog/run.aln",
        "bench/geom3d/alien_arm.aln",
        "bench/geom3d/run.aln",
        "bench/delaunay/alien_arm.aln",
        "bench/delaunay/run.aln",
        "bench/hull3d/alien_arm.aln",
        "bench/hull3d/run.aln",
        "bench/spatial/alien_arm.aln",
        "bench/spatial/run.aln",
        "bench/nbody/alien_arm.aln",
        "bench/nbody/run.aln",
        "bench/md_thermo/alien_arm.aln",
        "bench/md_thermo/run.aln",
        "bench/chem_kinetics/alien_arm.aln",
        "bench/chem_kinetics/run.aln",
        "bench/cheb/alien_arm.aln",
        "bench/cheb/run.aln",
        "bench/ann/alien_arm.aln",
        "bench/ann/run.aln",
        "bench/cone/alien_arm.aln",
        "bench/cone/run.aln",
        "bench/sdp/alien_arm.aln",
        "bench/sdp/run.aln",
        "bench/ddg/alien_arm.aln",
        "bench/ddg/run.aln",
        "bench/slam/alien_arm.aln",
        "bench/slam/run.aln",
        "bench/control/alien_arm.aln",
        "bench/control/run.aln",
        "bench/wavelet/alien_arm.aln",
        "bench/wavelet/run.aln",
        "bench/nurbs/alien_arm.aln",
        "bench/nurbs/run.aln",
        "bench/stoch/alien_arm.aln",
        "bench/stoch/run.aln",
        "bench/quantum/alien_arm.aln",
        "bench/quantum/run.aln",
        "bench/netflow/alien_arm.aln",
        "bench/netflow/run.aln",
        "bench/textidx/alien_arm.aln",
        "bench/textidx/run.aln"
    ]
}

/// Static test source paths checked by alien-fmt --check.
// local
fn xrt_fmt_check_test_files() -> Val {
    vec![
        "tests/exp_vib_rotor_test.aln",
        "tests/exp_vib_rotor_edge_test.aln",
        "tests/exp_vib_rotor_review_test.aln",
        "tests/exp_plasma_mhd_test.aln",
        "tests/exp_plasma_mhd_edge_test.aln",
        "tests/exp_plasma_mhd_review_test.aln",
        "tests/exp_echem_battery_test.aln",
        "tests/exp_echem_battery_edge_test.aln",
        "tests/exp_echem_battery_review_test.aln",
        "tests/exp_power_grid_test.aln",
        "tests/exp_power_grid_edge_test.aln",
        "tests/exp_power_grid_review_test.aln",
        "tests/exp_astro_ephem_test.aln",
        "tests/exp_astro_ephem_edge_test.aln",
        "tests/exp_rf_network_test.aln",
        "tests/exp_rf_network_edge_test.aln",
        "tests/exp_rf_network_review_test.aln",
        "tests/exp_sph_xpbd_test.aln",
        "tests/exp_sph_xpbd_edge_test.aln",
        "tests/exp_color_cie_test.aln",
        "tests/exp_color_cie_edge_test.aln",
        "tests/exp_mvg_sfm_test.aln",
        "tests/exp_mvg_sfm_edge_test.aln",
        "tests/exp_sharm_optics_test.aln",
        "tests/exp_sharm_optics_edge_test.aln",
        "tests/exp_mplan_ompl_test.aln",
        "tests/exp_mplan_ompl_edge_test.aln",
        "tests/exp_poly2d_bool_test.aln",
        "tests/exp_poly2d_bool_edge_test.aln",
        "tests/exp_poly2d_offset_regress_test.aln",
        "tests/exp_gopt_cmaes_test.aln",
        "tests/exp_gopt_cmaes_edge_test.aln",
        "tests/exp_manifold_tsne_test.aln",
        "tests/exp_manifold_tsne_edge_test.aln",
        "tests/exp_manifold_review_test.aln",
        "tests/exp_heat_transfer_test.aln",
        "tests/exp_heat_transfer_edge_test.aln",
        "tests/exp_heat_transfer_review_test.aln",
        "tests/exp_quad_cubature_test.aln",
        "tests/exp_quad_cubature_edge_test.aln",
        "tests/exp_bvp_colloc_test.aln",
        "tests/exp_bvp_colloc_edge_test.aln",
        "tests/exp_tomo_radon_test.aln",
        "tests/exp_struct_frame_test.aln",
        "tests/exp_struct_frame_edge_test.aln",
        "tests/exp_tomo_radon_edge_test.aln",
        "tests/exp_tomo_radon_review_test.aln",
        "tests/exp_specfn_test.aln",
        "tests/exp_specfn_edge_test.aln",
        "tests/exp_seis_ray_test.aln",
        "tests/exp_seis_ray_edge_test.aln",
        "tests/exp_pcloud_icp_test.aln",
        "tests/exp_pcloud_icp_edge_test.aln",
        "tests/exp_pcloud_scaling_test.aln",
        "tests/exp_pgm_hmm_crf_test.aln",
        "tests/exp_pgm_hmm_crf_edge_test.aln",
        "tests/exp_interp_rbf_test.aln",
        "tests/exp_interp_rbf_edge_test.aln",
        "tests/exp_interp_rbf_scale_test.aln",
        "tests/exp_tsa_arima_garch_test.aln",
        "tests/exp_tsa_arima_garch_edge_test.aln",
        "tests/exp_tsa_scaling_test.aln",
        "tests/exp_nfilt_ukf_pf_test.aln",
        "tests/exp_nfilt_ukf_pf_edge_test.aln",
        "tests/exp_ssm_kalman_test.aln",
        "tests/exp_ssm_kalman_edge_test.aln",
        "tests/exp_ssm_kalman_review_test.aln",
        "tests/exp_sysid_dmd_test.aln",
        "tests/exp_sysid_dmd_edge_test.aln",
        "tests/exp_orbital_test.aln",
        "tests/exp_orbital_edge_test.aln",
        "tests/exp_orbital_review_test.aln",
        "tests/exp_geodesy_test.aln",
        "tests/exp_geodesy_edge_test.aln",
        "tests/exp_geodesy_regress_test.aln",
        "tests/exp_dist_copula_test.aln",
        "tests/exp_dist_copula_edge_test.aln",
        "tests/exp_prox_opt_test.aln",
        "tests/exp_prox_opt_edge_test.aln",
        "tests/compiler/p10_phi_clo_sroa_test.aln",
        "tests/compiler/p11_ipa_ret_sroa_test.aln",
        "tests/compiler/p11_autovec_v4_wasm_simd_test.aln",
        "tests/compiler/p11_ra_loop_opt_test.aln",
        vec!["p12-typefacts", "tests/compiler/p12_typefacts_debug_compat_test.aln", "run", None],
        vec!["p12-scalar-fp-los", "tests/compiler/p12_scalar_fp_los_test.aln", "run", None],
        vec!["p12-compile-speed-inliner", "tests/compiler/p12_compile_speed_inliner_test.aln", "run", None],
        "tests/multi_target/p10_a64_codegen_w2_test.aln",
        "tests/multi_target/p10_mt_apple_android_ml_test.aln",
        "tests/multi_target/p11_mt_gpu_fp16_wasm_test.aln",
        "tests/multi_target/p12_wasm32_opt_w2_test.aln",
        "tests/tooling_harness_check.aln",
        "tests/t2_cli_flags.aln",
        "tests/act2_oom_check.aln",
        "tests/rt3_tls_check.aln",
        "tests/dwarf_debuginfo_test.aln",
        "tests/run_alien_s_selftest.aln",
        "tests/run_alien_s_num_selftest.aln",
        "tests/run_alien_s_s2_mmio_test.aln",
        "tests/alien_s_s2_mmio_test.aln",
        "tests/run_air_selftest.aln",
        "tests/run_air_m1_selftest.aln",
        "tests/run_air_m2_selftest.aln",
        "tests/run_air_m3_selftest.aln",
        "tests/run_air_m4b_selftest.aln",
        "tests/run_air_m4b_jit_selftest.aln",
        "tests/air_m4b_jit_driver.aln",
        "tests/run_air_m4b_gen_templates.aln",
        "tests/air_m4b_gen_templates.aln",
        "tests/run_air_m5a_selftest.aln",
        "tests/run_air_m5b_selftest.aln",
        "tests/air_m6_features_test.aln",
        "tests/air_m6_selfhost.aln",
        "tests/run_exp_pkg_test.aln",
        "tests/run_exp_fs_safe_test.aln",
        "tests/exp_bio_test.aln",
        "tests/exp_bio_edge_test.aln",
        "tests/exp_cone_test.aln",
        "tests/exp_cone_edge_test.aln",
        "tests/exp_cone_review_test.aln",
        "tests/exp_sdp_solver_test.aln",
        "tests/exp_sdp_solver_edge_test.aln",
        "tests/exp_smt_test.aln",
        "tests/exp_smt_edge_test.aln",
        "tests/exp_cfd_test.aln",
        "tests/exp_cfd_edge_test.aln",
        "tests/exp_gp_bo_test.aln",
        "tests/exp_gp_bo_edge_test.aln",
        "tests/exp_gp_bo_review_test.aln",
        "tests/exp_spectral_pde_test.aln",
        "tests/exp_spectral_pde_edge_test.aln",
        "tests/exp_fmm_levelset_test.aln",
        "tests/exp_fmm_levelset_edge_test.aln",
        "tests/exp_cfd_ns_regress_test.aln",
        "tests/exp_fvm_euler_test.aln",
        "tests/exp_fvm_euler_edge_test.aln",
        "tests/exp_aero_vlm_test.aln",
        "tests/exp_aero_vlm_edge_test.aln",
        "tests/exp_acoust_room_test.aln",
        "tests/exp_acoust_room_edge_test.aln",
        "tests/exp_fdtd_test.aln",
        "tests/exp_fdtd_edge_test.aln",
        "tests/exp_sparse_direct_test.aln",
        "tests/exp_sparse_direct_edge_test.aln",
        "tests/exp_multigrid_test.aln",
        "tests/exp_multigrid_edge_test.aln",
        "tests/exp_multigrid_review_test.aln",
        "tests/exp_stiff_dae_test.aln",
        "tests/exp_stiff_dae_edge_test.aln",
        "tests/exp_stiff_dae_review_test.aln",
        "tests/exp_nlp_opt_test.aln",
        "tests/exp_nlp_opt_edge_test.aln",
        "tests/exp_nlp_opt_review_test.aln",
        "tests/exp_bzip2_xz_test.aln",
        "tests/exp_bzip2_xz_edge_test.aln",
        "tests/run_exp_bzip2_xz_oracle.aln",
        "tests/exp_script_pure_test.aln",
        "tests/exp_script_os_test.aln",
        "tests/exp_script_raises_test.aln",
        "tests/exp_pkg_test.aln",
        "tests/exp_fs_safe_test.aln",
        "tests/exp_sse_jsonrpc_test.aln",
        "tests/exp_sse_regress_test.aln",
        "tests/exp_jsonrpc_regress_test.aln",
        "tests/exp_lib_fastpaths_test.aln",
        "tests/exp_lsp_test.aln",
        "tests/exp_lsp_e2e_test.aln",
        "tests/exp_prop_test.aln",
        "tests/exp_prop_cli_test.aln",
        "tests/exp_regex_test.aln",
        "tests/exp_regex_redos_test.aln",
        "tests/exp_regex_diff_test.aln",
        "tests/exp_regex_perf_time.aln",
        "tests/exp_deflate_test.aln",
        "tests/exp_deflate_bomb_time.aln",
        "tests/exp_zstd_test.aln",
        "tests/exp_lz4_test.aln",
        "tests/exp_compression_scale_test.aln",
        "tests/exp_compression_mutations_test.aln",
        "tests/exp_crypto_test.aln",
        "tests/exp_crypto_mem_test.aln",
        "tests/exp_crypto_proto_test.aln",
        "tests/exp_crypto_proto_hostile_test.aln",
        "tests/exp_webauth_test.aln",
        "tests/exp_wasm_test.aln",
        "tests/exp_wasm_e2e_test.aln",
        "tests/exp_wasm_scale_test.aln",
        "tests/exp_archive_test.aln",
        "tests/exp_archive_bomb_time.aln",
        "tests/exp_sat_test.aln",
        "tests/exp_sql_test.aln",
        "tests/exp_sql_dos_time.aln",
        "tests/exp_toml_test.aln",
        "tests/exp_toml_dos_time.aln",
        "tests/exp_toml_mem_test.aln",
        "tests/exp_cbor_scale_test.aln",
        "tests/exp_graph_comm_test.aln",
        "tests/exp_graph_comm_edge_test.aln",
        "tests/exp_graph_comm_review_test.aln",
        "tests/exp_graph_test.aln",
        "tests/exp_diff_test.aln",
        "tests/exp_diff_scale_test.aln",
        "tests/exp_datetime_test.aln",
        "tests/exp_datetime_cron_time.aln",
        "tests/exp_markdown_test.aln",
        "tests/exp_markdown_redos_test.aln",
        "tests/exp_semver_test.aln",
        "tests/exp_http1_test.aln",
        "tests/exp_csv_test.aln",
        "tests/exp_csv_scale_test.aln",
        "tests/exp_template_test.aln",
        "tests/exp_template_bomb_time.aln",
        "tests/exp_glob_test.aln",
        "tests/exp_glob_redos_test.aln",
        "tests/exp_cbor_test.aln",
        "tests/exp_cbor_bomb_time.aln",
        "tests/exp_xml_test.aln",
        "tests/exp_xml_scale_test.aln",
        "tests/exp_cidr_test.aln",
        "tests/exp_cidr_scale_test.aln",
        "tests/exp_jsonpath_test.aln",
        "tests/exp_jsonpath_dos_time.aln",
        "tests/exp_yaml_test.aln",
        "tests/exp_yaml_bomb_time.aln",
        "tests/exp_uri_test.aln",
        "tests/exp_uri_scale_test.aln",
        "tests/exp_protobuf_test.aln",
        "tests/exp_protobuf_bomb_time.aln",
        "tests/exp_dns_test.aln",
        "tests/exp_dns_scale_test.aln",
        "tests/exp_graphql_test.aln",
        "tests/exp_graphql_dos_time.aln",
        "tests/exp_asn1_test.aln",
        "tests/exp_asn1_scale_test.aln",
        "tests/exp_sketch_test.aln",
        "tests/exp_sketch_scale_test.aln",
        "tests/exp_mime_test.aln",
        "tests/exp_mime_scale_test.aln",
        "tests/exp_cron_test.aln",
        "tests/exp_cron_scale_test.aln",
        "tests/exp_unicode_test.aln",
        "tests/exp_unicode_scale_test.aln",
        "tests/exp_unicode_python_test.aln",
        "tests/exp_thrift_compact_test.aln",
        "tests/exp_snappy_test.aln",
        "tests/exp_parquet_test.aln",
        "tests/exp_parquet_scale_test.aln",
        "tests/exp_parquet_fuzz_test.aln",
        "tests/exp_parquet_oracle_test.aln",
        "tests/exp_parquet_hostile_test.aln",
        "tests/exp_image_test.aln",
        "tests/exp_png_test.aln",
        "tests/exp_jpeg_test.aln",
        "tests/exp_image_scale_test.aln",
        "tests/exp_sqlite_test.aln",
        "tests/exp_sqlite_scale_test.aln",
        "tests/exp_sqlite_oracle_test.aln",
        "tests/exp_git_test.aln",
        "tests/exp_git_scale_test.aln",
        "tests/exp_git_oracle_test.aln",
        "tests/exp_survival_test.aln",
        "tests/exp_survival_edge_test.aln",
        "tests/exp_survival_review_test.aln",
        "tests/exp_econ_causal_test.aln",
        "tests/exp_econ_causal_edge_test.aln",
        "tests/exp_econ_causal_review_test.aln",
        "tests/exp_stats_test.aln",
        "tests/exp_stats_numeric_review_test.aln",
        "tests/exp_ntheory_test.aln",
        "tests/exp_ntheory_edge_test.aln",
        "tests/exp_sig_stats_test.aln",
        "tests/exp_sig_stats_edge_test.aln",
        "tests/exp_sig_stats_review_test.aln",
        "tests/exp_trees_test.aln",
        "tests/exp_cheb_test.aln",
        "tests/exp_cheb_edge_test.aln",
        "tests/exp_cheb_review_test.aln",
        "tests/exp_combopt_test.aln",
        "tests/exp_combopt_edge_test.aln",
        "tests/exp_combopt_milp_review_test.aln",
        "tests/exp_milp_test.aln",
        "tests/exp_milp_edge_test.aln",
        "tests/exp_milp_review_test.aln",
        "tests/exp_flatbuffers_test.aln",
        "tests/exp_arrow_ipc_test.aln",
        "tests/exp_arrow_ipc_hostile_test.aln",
        "tests/exp_arrow_ipc_oracle_test.aln",
        "tests/exp_arrow_ipc_scale_test.aln",
        "tests/exp_arrow_ipc_regress_test.aln",
        "tests/exp_pdf_test.aln",
        "tests/exp_pdf_hostile_test.aln",
        "tests/exp_pdf_oracle_test.aln",
        "tests/exp_pdf_scale_test.aln",
        "tests/exp_fft_test.aln",
        "tests/exp_linalg_test.aln",
        "tests/exp_linalg_fft_oracle_test.aln",
        "tests/exp_tensor_decomp_test.aln",
        "tests/exp_tensor_decomp_edge_test.aln",
        "tests/exp_tensor_decomp_scale_test.aln",
        "tests/exp_autodiff_test.aln",
        "tests/exp_autodiff_edge_test.aln",
        "tests/exp_autodiff_review_test.aln",
        "tests/exp_geom3d_test.aln",
        "tests/exp_geom3d_edge_test.aln",
        "tests/exp_geom3d_review_test.aln",
        "tests/exp_ddg_test.aln",
        "tests/exp_ddg_edge_test.aln",
        "tests/exp_ddg_review_test.aln",
        "tests/exp_slam_test.aln",
        "tests/exp_slam_edge_test.aln",
        "tests/exp_slam_review_test.aln",
        "tests/exp_stoch_test.aln",
        "tests/exp_stoch_edge_test.aln",
        "tests/exp_stoch_review_test.aln",
        "tests/exp_robo_dyn_ik_test.aln",
        "tests/exp_robo_dyn_ik_edge_test.aln",
        "tests/exp_delaunay_test.aln",
        "tests/exp_delaunay_review_test.aln",
        "tests/exp_delaunay_voronoi_test.aln",
        "tests/exp_delaunay_voronoi_edge_test.aln",
        "tests/exp_hull3d_tet_test.aln",
        "tests/exp_hull3d_tet_edge_test.aln",
        "tests/exp_spatial_test.aln",
        "tests/exp_spatial_edge_test.aln",
        "tests/exp_spatial_review_test.aln",
        "tests/exp_nbody_test.aln",
        "tests/exp_nbody_edge_test.aln",
        "tests/exp_md_thermo_test.aln",
        "tests/exp_md_thermo_edge_test.aln",
        "tests/exp_md_thermo_review_test.aln",
        "tests/exp_chem_kinetics_test.aln",
        "tests/exp_chem_kinetics_edge_test.aln",
        "tests/exp_chem_kinetics_review_test.aln",
        "tests/exp_ann_test.aln",
        "tests/exp_ann_edge_test.aln",
        "tests/exp_binfmt_test.aln",
        "tests/exp_binfmt_hostile_test.aln",
        "tests/exp_binfmt_oracle_test.aln",
        "tests/exp_audio_test.aln",
        "tests/exp_audio_hostile_test.aln",
        "tests/exp_audio_oracle_test.aln",
        "tests/exp_audio_regress_test.aln",
        "tests/exp_audio_mem_test.aln",
        "tests/exp_ot_test.aln",
        "tests/exp_ot_edge_test.aln",
        "tests/exp_ot_regress_test.aln",
        "tests/exp_tsdb_test.aln",
        "tests/exp_tsdb_hostile_test.aln",
        "tests/exp_tsdb_regress_test.aln",
        "tests/exp_search_test.aln",
        "tests/exp_search_hostile_test.aln",
        "tests/exp_geo_test.aln",
        "tests/exp_geo_hostile_test.aln",
        "tests/exp_geo_regress_test.aln",
        "tests/exp_xlsx_test.aln",
        "tests/exp_xlsx_regress_test.aln",
        "tests/exp_xlsx_hostile_test.aln",
        "tests/exp_xlsx_oracle_test.aln",
        "tests/exp_raster_test.aln",
        "tests/exp_raster_hostile_test.aln",
        "tests/exp_physics2d_test.aln",
        "tests/exp_physics2d_edge_test.aln",
        "tests/exp_physics2d_review_test.aln",
        "tests/exp_physics3d_test.aln",
        "tests/exp_physics3d_edge_test.aln",
        "tests/exp_physics3d_review_test.aln",
        "tests/exp_x509_test.aln",
        "tests/exp_x509_hostile_test.aln",
        "tests/exp_x509_oracle_test.aln",
        "tests/exp_x509_regress_test.aln",
        "tests/exp_gif_webp_test.aln",
        "tests/exp_gif_webp_hostile_test.aln",
        "tests/exp_gif_oracle_test.aln",
        "tests/exp_raft_test.aln",
        "tests/exp_raft_hostile_test.aln",
        "tests/exp_rope_crdt_test.aln",
        "tests/exp_rope_crdt_hostile_test.aln",
        "tests/exp_rope_crdt_oracle_test.aln",
        "tests/exp_ecc_qr_test.aln",
        "tests/exp_ecc_qr_edge_test.aln",
        "tests/exp_rope_crdt_regress_test.aln",
        "tests/exp_h2_ws_test.aln",
        "tests/exp_h2_ws_hostile_test.aln",
        "tests/exp_h2_ws_regress_test.aln",
        "tests/exp_peg_test.aln",
        "tests/exp_peg_hostile_test.aln",
        "tests/exp_scicomp_test.aln",
        "tests/exp_scicomp_oracle_test.aln",
        "tests/exp_scicomp_fuzz_test.aln",
        "tests/exp_scicomp_regress_test.aln",
        "tests/exp_fem_test.aln",
        "tests/exp_fem_edge_test.aln",
        "tests/exp_fem2d_test.aln",
        "tests/exp_fem2d_edge_test.aln",
        "tests/exp_bem_hmatrix_test.aln",
        "tests/exp_bem_hmatrix_edge_test.aln",
        "tests/exp_bem_hmatrix_review_test.aln",
        "tests/exp_raytrace_test.aln",
        "tests/exp_raytrace_hostile_test.aln",
        "tests/exp_raytrace_regress_test.aln",
        "tests/exp_vision_test.aln",
        "tests/exp_vision_regress_test.aln",
        "tests/exp_vision_hostile_test.aln",
        "tests/exp_vision_oracle_test.aln",
        "tests/exp_pathfind_test.aln",
        "tests/exp_pathfind_hostile_test.aln",
        "tests/exp_cas_test.aln",
        "tests/exp_cas_hostile_test.aln",
        "tests/exp_cas_oracle_test.aln",
        "tests/exp_cas_regress_test.aln",
        "tests/exp_cas_groebner_test.aln",
        "tests/exp_cas_groebner_edge_test.aln",
        "tests/exp_dsp_test.aln",
        "tests/exp_dsp_hostile_test.aln",
        "tests/exp_dsp_oracle_test.aln",
        "tests/exp_prob_test.aln",
        "tests/exp_prob_edge_test.aln",
        "tests/exp_bayes_nuts_test.aln",
        "tests/exp_bayes_nuts_edge_test.aln",
        "tests/exp_spice_test.aln",
        "tests/exp_spice_edge_test.aln",
        "tests/exp_spice_review_test.aln",
        "tests/exp_hydro_pipe_test.aln",
        "tests/exp_hydro_pipe_edge_test.aln",
        "tests/exp_hydro_pipe_review_test.aln",
        "tests/exp_quant_test.aln",
        "tests/exp_quant_hostile_test.aln",
        "tests/exp_quant_regress_test.aln",
        "tests/exp_html5_test.aln",
        "tests/exp_html5_hostile_test.aln",
        "tests/exp_html5_regress_test.aln",
        "tests/exp_jsonschema_test.aln",
        "tests/exp_jsonschema_hostile_test.aln",
        "tests/exp_jsonschema_regress_test.aln",
        "tests/exp_datalog_test.aln",
        "tests/exp_datalog_hostile_test.aln",
        "tests/exp_control_test.aln",
        "tests/exp_control_edge_test.aln",
        "tests/exp_wavelet_test.aln",
        "tests/exp_wavelet_edge_test.aln",
        "tests/exp_quantum_test.aln",
        "tests/exp_quantum_edge_test.aln",
        "tests/exp_ecc_coding_test.aln",
        "tests/exp_ecc_coding_edge_test.aln",
        "tests/exp_nurbs_test.aln",
        "tests/exp_nurbs_edge_test.aln",
        "tests/exp_nurbs_review_test.aln",
        "tests/exp_netflow_test.aln",
        "tests/exp_netflow_edge_test.aln",
        "tests/exp_textidx_test.aln",
        "tests/exp_textidx_edge_test.aln"
    ]
}

/// Collect all source files checked by alien-fmt --check (excluding the generated src/xa_compiler_all.aln).
// !caps: !fs-ro
pub fn xrt_fmt_check_files(repo_root: Val) -> Val {
    let src_fs = xrt_list_matching_files(repo_root, "src", "xa_", ".aln", "xa_compiler_all.aln");
    let tool_fs = xrt_list_matching_files(repo_root, "tools", "xa_", ".aln", None);
    let tool_shard_fs = xrt_tool_shard_files(repo_root);
    let lib_fs = xrt_list_matching_files(repo_root, "lib", "", ".aln", None);
    let exp_fs = xrt_list_matching_files(repo_root, "lib/exp", "", ".aln", None);
    let ml_fs = xrt_list_matching_files(repo_root, "lib/exp/ml", "", ".aln", None);
    let ex_fs = xrt_list_matching_files(repo_root, "examples", "", ".aln", None);
    let bench_fs = xrt_fmt_check_bench_files();
    let script_fs = xrt_list_matching_files(repo_root, "tools/scripts", "", ".aln", None);
    let test_fs = xrt_fmt_check_test_files();
    append(
        src_fs,
        append(
            tool_fs,
            append(
                tool_shard_fs,
                append(
                    lib_fs,
                    append(exp_fs, append(ml_fs, append(ex_fs, append(bench_fs, append(script_fs, test_fs)))))
                )
            )
        )
    )
}

/// Adds the experimental compression gates to the regular test wave.
pub fn xrt_compression_jobs(cfg: Val) -> Val {
    let repo = cfg.get("repo");
    let wd = (if al_truthy(&(cfg.get("need-cd"))) { repo } else { None });
    let env = vec![cons("PATH", cfg.get("script-path"))];
    vec![
        xrt_cmd_job("exp-zstd-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["zstd"]), env, wd, None),
        xrt_cmd_job("exp-lz4-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["lz4"]), env, wd, None)
    ]
}

/// Adds P10-MT1/P11-MT1 multi-target ML and P12-C3 wasm32 optimization checks.
pub fn xrt_mt_ml_jobs(cfg: Val) -> Val {
    let repo = cfg.get("repo");
    let wd = (if al_truthy(&(cfg.get("need-cd"))) { repo } else { None });
    let env = vec![cons("PATH", cfg.get("script-path"))];
    vec![
        xrt_cmd_job("p10-mt-apple-android-ml", "", xrt_aln_script(repo, "tests/multi_target/p10_mt_apple_android_ml_test.aln", None), env, wd, 300),
        xrt_cmd_job("p11-mt-gpu-fp16-wasm", "", xrt_aln_script(repo, "tests/multi_target/p11_mt_gpu_fp16_wasm_test.aln", None), env, wd, 300),
        xrt_cmd_job("p12-wasm32-opt-w2", "", xrt_aln_script(repo, "tests/multi_target/p12_wasm32_opt_w2_test.aln", None), env, wd, 120)
    ]
}

/// Build Wave 1 core, actor, TLS, Alien-S, and AIR selftest jobs in deterministic order.
// local
fn xrt_wave1_core_jobs(repo: Val, need_cd: Val, wd: Val, self_exe: Val, script_path: Val, env_s: Val, env_m5b: Val) -> Val {
    vec![
        xrt_cmd_job("alien-runner summary-selftest", "", vec![self_exe, "summary-selftest"], vec![cons("PATH", script_path), cons("ALIEN_TEST_JOBS", None)], wd, None),
        xrt_mk_job(sym("verify-selftest"), "run_verify --summary-selftest", "", vec![repo, need_cd, script_path]),
        xrt_mk_job(sym("dup-defs"), "no-duplicate-toplevel-defs", "", repo),
        xrt_cmd_job("cli-flag-handling", "", xrt_aln_script(repo, "tests/t2_cli_flags.aln", None), env_s, wd, None),
        xrt_mk_job(sym("tcp-check"), "tcp-wire-and-mailbox-cap", "", vec![repo, need_cd, script_path, "wire", "x86-64"]),
        xrt_mk_job(sym("tcp-check"), "tcp-wire-and-mailbox-cap (aarch64)", "", vec![repo, need_cd, script_path, "wire", "aarch64"]),
        xrt_mk_job(sym("tcp-check"), "tcp-handshake-negative-auth", "", vec![repo, need_cd, script_path, "auth", "x86-64"]),
        xrt_mk_job(sym("tcp-check"), "tcp-handshake-negative-auth (aarch64)", "", vec![repo, need_cd, script_path, "auth", "aarch64"]),
        xrt_mk_job(sym("temp-cmd"), "actor-oom-isolation", "", vec![
            repo,
            need_cd,
            "actoom",
            xrt_aln_script(repo, "tests/act2_oom_check.aln", None),
            vec![cons("PATH", script_path), cons("TARGET", "x86-64")]
        ]),
        xrt_mk_job(sym("temp-cmd"), "actor-oom-isolation (aarch64)", "", vec![
            repo,
            need_cd,
            "actoom",
            xrt_aln_script(repo, "tests/act2_oom_check.aln", None),
            vec![cons("PATH", script_path), cons("TARGET", "aarch64")]
        ]),
        xrt_mk_job(sym("temp-cmd"), "tls-layout-sandbox", "", vec![repo, need_cd, "tlschk", xrt_aln_script(repo, "tests/rt3_tls_check.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "dwarf-debuginfo (-g)", "", vec![repo, need_cd, "dwarf", xrt_aln_script(repo, "tests/dwarf_debuginfo_test.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "alien-s-selftest", "", vec![repo, need_cd, "alien-s", xrt_aln_script(repo, "tests/run_alien_s_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "alien-s-s2-mmio-test", "", vec![
            repo,
            need_cd,
            "alien-s-mmio",
            xrt_aln_script(repo, "tests/run_alien_s_s2_mmio_test.aln", None),
            env_s
        ]),
        xrt_cmd_job("alien-s-num-selftest", "", xrt_aln_script(repo, "tests/run_alien_s_num_selftest.aln", vec!["--use-compiler", "build/alien-compiler"]), env_s, wd, None),
        xrt_mk_job(sym("temp-cmd"), "air-selftest", "", vec![repo, need_cd, "air-st", xrt_aln_script(repo, "tests/run_air_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m1-selftest", "", vec![repo, need_cd, "air-m1", xrt_aln_script(repo, "tests/run_air_m1_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m2-selftest", "", vec![repo, need_cd, "air-m2", xrt_aln_script(repo, "tests/run_air_m2_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m3-selftest", "", vec![repo, need_cd, "air-m3", xrt_aln_script(repo, "tests/run_air_m3_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m4b-selftest", "", vec![repo, need_cd, "air-m4b", xrt_aln_script(repo, "tests/run_air_m4b_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m4b-jit-selftest", "", vec![
            repo,
            need_cd,
            "air-m4b-jit",
            xrt_aln_script(repo, "tests/run_air_m4b_jit_selftest.aln", None),
            env_s
        ]),
        xrt_mk_job(sym("temp-cmd"), "air-m5a-selftest", "", vec![repo, need_cd, "air-m5a", xrt_aln_script(repo, "tests/run_air_m5a_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m5b-selftest", "", vec![
            repo,
            need_cd,
            "air-m5b",
            xrt_aln_script(repo, "tests/run_air_m5b_selftest.aln", None),
            env_m5b
        ]),
        xrt_mk_job(sym("temp-cmd"), "air-m6-features", "", vec![repo, need_cd, "air-m6f", xrt_aln_script(repo, "tests/air_m6_features_test.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m6-selfhost", "", vec![repo, need_cd, "air-m6s", xrt_aln_script(repo, "tests/air_m6_selfhost.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "p10-autovec-v3", "", vec![
            repo,
            need_cd,
            "p10-autovec-v3",
            xrt_aln_script(repo, "tests/compiler/p10_autovec_v3_test.aln", None),
            env_s
        ]),
        xrt_mk_job(sym("temp-cmd"), "p10-phi-clo-sroa", "", vec![
            repo,
            need_cd,
            "p10pcs",
            xrt_aln_script(repo, "tests/compiler/p10_phi_clo_sroa_test.aln", None),
            env_s
        ]),
        xrt_mk_job(sym("temp-cmd"), "p11-ipa-ret-sroa", "", vec![
            repo,
            need_cd,
            "p11ipa",
            xrt_aln_script(repo, "tests/compiler/p11_ipa_ret_sroa_test.aln", None),
            env_s
        ]),
        xrt_mk_job(sym("temp-cmd"), "p11-autovec-v4-wasm-simd", "", vec![
            repo,
            need_cd,
            "p11-autovec-v4",
            xrt_aln_script(repo, "tests/compiler/p11_autovec_v4_wasm_simd_test.aln", None),
            env_s
        ]),
        xrt_mk_job(sym("temp-cmd"), "p11-ra-loop-opt", "", vec![
            repo,
            need_cd,
            "p11rlo",
            xrt_aln_script(repo, "tests/compiler/p11_ra_loop_opt_test.aln", None),
            env_s
        ])
    ]
}

/// Build Wave 1 exp-* jobs (first half) to stay under the 150-LOC function cap.
// local
fn xrt_wave1_exp_jobs_a(repo: Val, env_s: Val, wd: Val) -> Val {
    vec![
        xrt_cmd_job("exp-pkg-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["pkg"]), env_s, wd, None),
        xrt_cmd_job("exp-fs-safe-test", "", xrt_aln_script(repo, "tests/run_exp_fs_safe_test.aln", None), env_s, wd, None),
        xrt_cmd_job("exp-script-pure-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["pure"]), env_s, wd, None),
        xrt_cmd_job("exp-script-os-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["os"]), env_s, wd, None),
        xrt_cmd_job("exp-lib-fastpaths-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["fastpaths"]), env_s, wd, None),
        xrt_cmd_job("exp-lsp-e2e-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["lsp"]), env_s, wd, None),
        xrt_cmd_job("exp-prop-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["prop"]), env_s, wd, None),
        xrt_cmd_job("exp-regex-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["regex"]), env_s, wd, None),
        xrt_cmd_job("exp-deflate-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["deflate"]), env_s, wd, None),
        xrt_cmd_job("exp-bzip2-xz-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["bzip2xz"]), env_s, wd, None),
        xrt_cmd_job("exp-crypto-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["crypto"]), env_s, wd, None),
        xrt_cmd_job("exp-webauth-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["webauth"]), env_s, wd, None),
        xrt_cmd_job("exp-wasm-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["wasm"]), env_s, wd, None),
        xrt_cmd_job("exp-archive-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["archive"]), env_s, wd, None),
        xrt_cmd_job("exp-sql-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["sql"]), env_s, wd, None),
        xrt_cmd_job("exp-toml-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["toml"]), env_s, wd, None),
        xrt_cmd_job("exp-graph-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["graph"]), env_s, wd, None),
        xrt_cmd_job("exp-diff-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["diff"]), env_s, wd, None),
        xrt_cmd_job("exp-datetime-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["datetime"]), env_s, wd, None),
        xrt_cmd_job("exp-markdown-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["markdown"]), env_s, wd, None),
        xrt_cmd_job("exp-semver-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["semver"]), env_s, wd, None),
        xrt_cmd_job("exp-http1-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["http1"]), env_s, wd, None),
        xrt_cmd_job("exp-csv-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["csv"]), env_s, wd, None),
        xrt_cmd_job("exp-template-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["template"]), env_s, wd, None),
        xrt_cmd_job("exp-glob-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["glob"]), env_s, wd, None),
        xrt_cmd_job("exp-cbor-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["cbor"]), env_s, wd, None),
        xrt_cmd_job("exp-msgpack-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["msgpack"]), env_s, wd, None),
        xrt_cmd_job("exp-xml-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["xml"]), env_s, wd, None),
        xrt_cmd_job("exp-cidr-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["cidr"]), env_s, wd, None),
        xrt_cmd_job("exp-jsonpath-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["jsonpath"]), env_s, wd, None),
        xrt_cmd_job("exp-yaml-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["yaml"]), env_s, wd, None),
        xrt_cmd_job("exp-uri-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["uri"]), env_s, wd, None),
        xrt_cmd_job("exp-protobuf-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["protobuf"]), env_s, wd, None),
        xrt_cmd_job("exp-dns-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["dns"]), env_s, wd, None),
        xrt_cmd_job("exp-graphql-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["graphql"]), env_s, wd, None),
        xrt_cmd_job("exp-asn1-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["asn1"]), env_s, wd, None),
        xrt_cmd_job("exp-sketch-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["sketch"]), env_s, wd, None),
        xrt_cmd_job("exp-mime-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["mime"]), env_s, wd, None),
        xrt_cmd_job("exp-cron-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["cron"]), env_s, wd, None),
        xrt_cmd_job("exp-unicode-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["unicode"]), env_s, wd, None),
        xrt_cmd_job("exp-thrift-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["thrift"]), env_s, wd, None),
        xrt_cmd_job("exp-snappy-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["snappy"]), env_s, wd, None),
        xrt_cmd_job("exp-parquet-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["parquet"]), env_s, wd, None),
        xrt_cmd_job("exp-image-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["png", "jpeg", "image"]), env_s, wd, None),
        xrt_cmd_job("exp-sqlite-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["sqlite"]), env_s, wd, None),
        xrt_cmd_job("exp-git-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["git"]), env_s, wd, None),
        xrt_cmd_job("exp-flatbuffers-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["flatbuffers"]), env_s, wd, None),
        xrt_cmd_job("exp-cheb-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["cheb"]), env_s, wd, None)
    ]
}

/// Build Wave 1 exp-* jobs (second half) to stay under the 150-LOC function cap.
// local
fn xrt_wave1_exp_jobs_b(repo: Val, env_s: Val, wd: Val) -> Val {
    vec![
        xrt_cmd_job("exp-vib-rotor-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["vib_rotor"]), env_s, wd, None),
        xrt_cmd_job("exp-heat-transfer-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["heat_transfer"]), env_s, wd, None),
        xrt_cmd_job("exp-echem-battery-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["echem_battery"]), env_s, wd, None),
        xrt_cmd_job("exp-sph-xpbd-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["sph_xpbd"]), env_s, wd, None),
        xrt_cmd_job("exp-color-cie-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["color_cie"]), env_s, wd, None),
        xrt_cmd_job("exp-plasma-mhd-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["plasma_mhd"]), env_s, wd, None),
        xrt_cmd_job("exp-astro-ephem-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["astro_ephem"]), env_s, wd, None),
        xrt_cmd_job("exp-rf-network-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["rf_network"]), env_s, wd, None),
        xrt_cmd_job("exp-power-grid-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["power_grid"]), env_s, wd, None),
        xrt_cmd_job("exp-sharm-optics-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["sharm_optics"]), env_s, wd, None),
        xrt_cmd_job("exp-mvg-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["mvg"]), env_s, wd, None),
        xrt_cmd_job("exp-mplan-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["mplan"]), env_s, wd, None),
        xrt_cmd_job("exp-manifold-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["manifold"]), env_s, wd, None),
        xrt_cmd_job("exp-bvp-colloc-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["bvp_colloc"]), env_s, wd, None),
        xrt_cmd_job("exp-specfn-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["specfn"]), env_s, wd, None),
        xrt_cmd_job("exp-quad-nd-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["quad_nd"]), env_s, wd, None),
        xrt_cmd_job("exp-interp-rbf-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["interp_rbf"]), env_s, wd, None),
        xrt_cmd_job("exp-tsa-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["tsa"]), env_s, wd, None),
        xrt_cmd_job("exp-sat-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["sat"]), env_s, wd, None),
        xrt_cmd_job("exp-nfilt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["nfilt"]), env_s, wd, None),
        xrt_cmd_job("exp-ssm-kalman-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["ssm"]), env_s, wd, None),
        xrt_cmd_job("exp-sysid-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["sysid"]), env_s, wd, None),
        xrt_cmd_job("exp-ecc-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["ecc"]), env_s, wd, None),
        xrt_cmd_job("exp-geodesy-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["geodesy"]), env_s, wd, None),
        xrt_cmd_job("exp-gopt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["gopt"]), env_s, wd, None),
        xrt_cmd_job("exp-prox-opt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["prox_opt"]), env_s, wd, None),
        xrt_cmd_job("exp-survival-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["survival"]), env_s, wd, None),
        xrt_cmd_job("exp-econ-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["econ"]), env_s, wd, None),
        xrt_cmd_job("exp-milp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["milp"]), env_s, wd, None),
        xrt_cmd_job("exp-dist-copula-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["dist_copula"]), env_s, wd, None),
        xrt_cmd_job("exp-ntheory-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["ntheory"]), env_s, wd, None),
        xrt_cmd_job("exp-stats-trees-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["stats", "trees"]), env_s, wd, None),
        xrt_cmd_job("exp-sig-stats-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["sig_stats"]), env_s, wd, None),
        xrt_cmd_job("exp-graph-analytics-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["graph_comm"]), env_s, wd, None),
        xrt_cmd_job("exp-cfd-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["cfd"]), env_s, wd, None),
        xrt_cmd_job("exp-fvm-euler-aero-vlm-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["fvm_euler", "aero_vlm"]), env_s, wd, None),
        xrt_cmd_job("exp-fdtd-acoust-room-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["fdtd", "acoust_room"]), env_s, wd, None),
        xrt_cmd_job("exp-combopt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["combopt"]), env_s, wd, None),
        xrt_cmd_job("exp-arrow-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["arrow"]), env_s, wd, None),
        xrt_cmd_job("exp-pdf-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["pdf"]), env_s, wd, None),
        xrt_cmd_job("exp-fft-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["fft", "tomo_radon"]), env_s, wd, None),
        xrt_cmd_job("exp-gp-bo-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["gp_bo"]), env_s, wd, None),
        xrt_cmd_job("exp-spectral-pde-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["spectral_pde"]), env_s, wd, None),
        xrt_cmd_job("exp-fmm-levelset-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["fmm_levelset"]), env_s, wd, None),
        xrt_cmd_job("exp-tensor-decomp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["tensor_decomp"]), env_s, wd, None),
        xrt_cmd_job("exp-linalg-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["linalg"]), env_s, wd, None),
        xrt_cmd_job("exp-autodiff-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["autodiff"]), env_s, wd, None),
        xrt_cmd_job("exp-geom3d-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["geom3d"]), env_s, wd, None),
        xrt_cmd_job("exp-delaunay-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["delaunay"]), env_s, wd, None),
        xrt_cmd_job("exp-hull3d-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["hull3d"]), env_s, wd, None),
        xrt_cmd_job("exp-poly2d-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["poly2d"]), env_s, wd, None),
        xrt_cmd_job("exp-struct-frame-seis-ray-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["struct_frame", "seis_ray"]), env_s, wd, None),
        xrt_cmd_job("exp-pcloud-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["pcloud"]), env_s, wd, None),
        xrt_cmd_job("exp-orbital-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["orbital"]), env_s, wd, None),
        xrt_cmd_job("exp-pgm-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["pgm"]), env_s, wd, None),
        xrt_cmd_job("exp-spatial-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["spatial"]), env_s, wd, None),
        xrt_cmd_job("exp-nbody-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["nbody"]), env_s, wd, None),
        xrt_cmd_job("exp-md-thermo-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["md_thermo"]), env_s, wd, None),
        xrt_cmd_job("exp-chem-kinetics-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["chem_kinetics"]), env_s, wd, None),
        xrt_cmd_job("exp-cone-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["cone"]), env_s, wd, None),
        xrt_cmd_job("exp-sdp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["sdp"]), env_s, wd, None),
        xrt_cmd_job("exp-ann-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["ann"]), env_s, wd, None),
        xrt_cmd_job("exp-ddg-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["ddg"]), env_s, wd, None),
        xrt_cmd_job("exp-binfmt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["binfmt"]), env_s, wd, None),
        xrt_cmd_job("exp-bpe-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["bpe"]), env_s, wd, None),
        xrt_cmd_job("exp-audio-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["audio"]), env_s, wd, None),
        xrt_cmd_job("exp-ot-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["ot"]), env_s, wd, None),
        xrt_cmd_job("exp-tsdb-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["tsdb"]), env_s, wd, None),
        xrt_cmd_job("exp-cp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["cp"]), env_s, wd, None),
        xrt_cmd_job("exp-smt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["smt"]), env_s, wd, None),
        xrt_cmd_job("exp-timeseries-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["timeseries"]), env_s, wd, None),
        xrt_cmd_job("exp-search-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["search"]), env_s, wd, None),
        xrt_cmd_job("exp-geo-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["geo"]), env_s, wd, None),
        xrt_cmd_job("exp-xlsx-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["xlsx"]), env_s, wd, None),
        xrt_cmd_job("exp-raster-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["raster"]), env_s, wd, None),
        xrt_cmd_job("exp-physics2d-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["physics2d"]), env_s, wd, None),
        xrt_cmd_job("exp-physics3d-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["physics3d"]), env_s, wd, None),
        xrt_cmd_job("exp-robo-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["robo"]), env_s, wd, None),
        xrt_cmd_job("exp-x509-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["x509"]), env_s, wd, None),
        xrt_cmd_job("exp-gif-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["gif"]), env_s, wd, None),
        xrt_cmd_job("exp-automata-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["automata"]), env_s, wd, None),
        xrt_cmd_job("exp-bio-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["bio"]), env_s, wd, None),
        xrt_cmd_job("exp-raft-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["raft"]), env_s, wd, None),
        xrt_cmd_job("exp-cryptoproto-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["cryptoproto"]), env_s, wd, None),
        xrt_cmd_job("exp-eccqr-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["eccqr"]), env_s, wd, None),
        xrt_cmd_job("exp-ropecrdt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["ropecrdt"]), env_s, wd, None),
        xrt_cmd_job("exp-http2-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["http2"]), env_s, wd, None),
        xrt_cmd_job("exp-peg-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["peg"]), env_s, wd, None),
        xrt_cmd_job("exp-scicomp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["scicomp"]), env_s, wd, None),
        xrt_cmd_job("exp-sparse-direct-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["sparse_direct"]), env_s, wd, None),
        xrt_cmd_job("exp-multigrid-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["multigrid"]), env_s, wd, None),
        xrt_cmd_job("exp-stiff-dae-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["stiff_dae"]), env_s, wd, None),
        xrt_cmd_job("exp-nlp-opt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["nlp_opt"]), env_s, wd, None),
        xrt_cmd_job("exp-fem-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["fem", "fem2d", "bem_hmatrix"]), env_s, wd, None),
        xrt_cmd_job("exp-raytrace-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["raytrace"]), env_s, wd, None),
        xrt_cmd_job("exp-vision-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["vision"]), env_s, wd, None),
        xrt_cmd_job("exp-pathfind-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["pathfind"]), env_s, wd, None),
        xrt_cmd_job("exp-cas-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["cas"]), env_s, wd, None),
        xrt_cmd_job("exp-cas-groebner-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["cas_groebner"]), env_s, wd, None),
        xrt_cmd_job("exp-dsp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["dsp"]), env_s, wd, None),
        xrt_cmd_job("exp-spice-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["spice"]), env_s, wd, None),
        xrt_cmd_job("exp-hydro-pipe-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["hydro_pipe"]), env_s, wd, None),
        xrt_cmd_job("exp-prob-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["prob"]), env_s, wd, None),
        xrt_cmd_job("exp-bayes-nuts-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["bayes_nuts"]), env_s, wd, None),
        xrt_cmd_job("exp-quant-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["quant"]), env_s, wd, None),
        xrt_cmd_job("exp-html5-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["html5"]), env_s, wd, None),
        xrt_cmd_job("exp-jsonschema-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["jsonschema"]), env_s, wd, None),
        xrt_cmd_job("exp-datalog-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["datalog"]), env_s, wd, None),
        xrt_cmd_job("exp-slam-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["slam"]), env_s, wd, None),
        xrt_cmd_job("exp-control-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["control"]), env_s, wd, None),
        xrt_cmd_job("exp-wavelet-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["wavelet"]), env_s, wd, None),
        xrt_cmd_job("exp-stoch-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["stoch"]), env_s, wd, None),
        xrt_cmd_job("exp-quantum-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["quantum"]), env_s, wd, None),
        xrt_cmd_job("exp-netflow-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["netflow"]), env_s, wd, None),
        xrt_cmd_job("exp-textidx-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", vec!["textidx"]), env_s, wd, None)
    ]
}

/// Build Wave 1 jobs for the exp-* package, scripting, and library suites in deterministic order.
// local
fn xrt_wave1_exp_jobs(repo: Val, env_s: Val, wd: Val) -> Val {
    append(xrt_wave1_exp_jobs_a(repo, env_s, wd), xrt_wave1_exp_jobs_b(repo, env_s, wd))
}

/// Build Wave 1 tool self-test, stage0, formatting, and doc-link check jobs in deterministic order.
// local
fn xrt_wave1_tool_jobs(cfg: Val, repo: Val, need_cd: Val, wd: Val, aug_path: Val, script_path: Val, env_s: Val, irv_log: Val, fmt_files: Val) -> Val {
    vec![
        xrt_cmd_job("alien-run --self-test", "", vec!["build/alien-run", "--self-test"], env_s, wd, None),
        xrt_cmd_job("alien-air-eval --self-test", "", vec!["build/alien-air-eval", "--self-test"], env_s, wd, None),
        xrt_cmd_job("tooling-harness-check", "", xrt_aln_script(repo, "tests/tooling_harness_check.aln", None), env_s, wd, None),
        xrt_mk_job(sym("temp-cmd"), "node-auth-negative", "", vec![
            repo,
            need_cd,
            "nodeauth",
            xrt_sh_script("tests/node_auth_check.sh", None),
            vec![cons("PATH", script_path), cons("TARGET", "x86-64")]
        ]),
        xrt_mk_job(sym("temp-cmd"), "node-auth-negative (aarch64)", "", vec![
            repo,
            need_cd,
            "nodeauth",
            xrt_sh_script("tests/node_auth_check.sh", None),
            vec![cons("PATH", script_path), cons("TARGET", "aarch64")]
        ]),
        xrt_mk_job(sym("assemble-atomicity"), "assemble-atomicity", "", vec![repo, cfg.get("make"), aug_path]),
        xrt_mk_job(sym("stage0-map"), "stage0-map-vs-vm", "", repo),
        xrt_mk_job(sym("stage0-vm"), "stage0_vm --self-test", "", vec![repo, cfg.get("cc"), aug_path]),
        xrt_cmd_job("alien-opt --self-test", "", vec!["build/alien-opt", "--self-test"], env_s, wd, None),
        xrt_cmd_job("alien-render --self-test", "", vec!["build/alien-render", "--self-test"], env_s, wd, None),
        xrt_cmd_job("alien --reader-self-test", "", vec!["build/alien", "--reader-self-test"], env_s, wd, None),
        xrt_cmd_job("alien-ir-verify --self-test", irv_log, vec!["build/alien-ir-verify", "--self-test"], env_s, wd, None),
        xrt_cmd_job("alien-verify --self-test", "", vec!["build/alien-verify", "--self-test"], env_s, wd, None),
        xrt_cmd_job("alien-fmt --self-test", "", vec!["build/alien-fmt", "--self-test"], env_s, wd, None),
        xrt_mk_job(sym("fmt-check"), "alien-fmt --check", "", vec![fmt_files, env_s, wd]),
        xrt_cmd_job("sync-doc-links --check", "", xrt_aln_script(repo, "tools/scripts/sync-doc-links.aln", vec!["--check"]), env_s, wd, None),
        xrt_cmd_job("update-bench-docs --check", "", xrt_aln_script(repo, "tools/scripts/update-bench-docs.aln", vec!["--check"]), env_s, wd, None)
    ]
}

/// Build the complete Wave 1 fast-check job list with exact parity plus Wave 1/2 scripting suites.
// !caps: !fs-ro
pub fn xrt_wave1_jobs(cfg: Val, irv_log: Val) -> Val {
    let repo = cfg.get("repo");
    let need_cd = cfg.get("need-cd");
    let wd = (if al_truthy(&(need_cd)) { repo } else { None });
    let self_exe = cfg.get("self-exe");
    let aug_path = cfg.get("aug-path");
    let script_path = cfg.get("script-path");
    let env_s = vec![cons("PATH", script_path)];
    let env_m5b = vec![cons("PATH", script_path), cons("FULL_A64_COMPILER", cfg.get("full-a64"))];
    let fmt_files = xrt_fmt_check_files(repo);
    append(
        xrt_wave1_core_jobs(repo, need_cd, wd, self_exe, script_path, env_s, env_m5b),
        append(
            xrt_wave1_exp_jobs(repo, env_s, wd),
            xrt_wave1_tool_jobs(cfg, repo, need_cd, wd, aug_path, script_path, env_s, irv_log, fmt_files)
        )
    )
}

/// Build the Wave 2 heavy suite job list (alien-test, alien-lean, alien-fuzz) with per-suite sub-job counts and a fresh cookie.
// !caps: !fs-ro
pub fn xrt_wave2_jobs(cfg: Val, test_config: Val, test_jobs: Val, lean_jobs: Val, fuzz_jobs: Val, lean_log: Val) -> Val {
    let repo = cfg.get("repo");
    let wd = (if al_truthy(&(cfg.get("need-cd"))) { repo } else { None });
    let script_path = cfg.get("script-path");
    let tj_str = xrt_cap16(test_jobs).to_string();
    let lj_str = xrt_cap16(lean_jobs).to_string();
    let fj_str = xrt_cap16(fuzz_jobs).to_string();
    let env_s = vec![cons("PATH", script_path)];
    let env_test = vec![
        cons("PATH", script_path),
        cons("XDG_CONFIG_HOME", test_config),
        cons("ALIEN_XAO_KEY_FILE", ""),
        cons("ALIEN_NODE_COOKIE", sh::rand_hex(24))
    ];
    vec![
        xrt_cmd_job("alien-test", "", vec![
            "build/alien-test",
            "--jobs",
            tj_str,
            "--dir",
            "src",
            "--compiler",
            "build/alien-compiler",
            "--eval",
            "build/alien-eval",
            "--linker",
            "build/alien-link",
            "--cli",
            "build/alien"
        ], env_test, wd, None),
        xrt_cmd_job("alien-lean --self-test", lean_log, vec!["build/alien-lean", "--self-test", "--jobs", lj_str], env_s, wd, None),
        xrt_cmd_job("alien-fuzz --self-test --ir-verify", "", vec!["build/alien-fuzz", "--self-test", "--ir-verify", "--jobs", fj_str], env_s, wd, None)
    ]
}

/// Select native Mach-O tests only on the host for which the compiler and tools are built as Mach-O.
// local
// !caps: !exec
fn xrt_darwin_arm64_p() -> bool {
    let r = sys_exec(vec!["/usr/bin/uname", "-sm"], "");
    ((head(r) == 0) && (head(tail(r)) == "Darwin arm64\n"))
}

/// Run the native phases plus host-independent source hygiene instead of executing Linux ELF test drivers.
// local
// !caps: (!io !fs !exec !try)
fn xrt_darwin_test_body(st: XrtState, cfg: Val) -> XrtState {
    let repo = cfg.get("repo");
    let wd = (if al_truthy(&(cfg.get("need-cd"))) { repo } else { None });
    let envp = vec![cons("PATH", cfg.get("script-path"))];
    xrt_run_serial_list(st, vec![
        xrt_cmd_job("alien-test (native Mach-O phases)", "", vec!["build/alien-test"], envp, wd, None),
        xrt_mk_job(sym("fmt-check"), "alien-fmt --check", "", vec![xrt_fmt_check_files(repo), envp, wd]),
        xrt_cmd_job("sync-doc-links --check", "", xrt_aln_script(repo, "tools/scripts/sync-doc-links.aln", vec!["--check"]), envp, wd, None),
        xrt_cmd_job("update-bench-docs --check", "", xrt_aln_script(repo, "tools/scripts/update-bench-docs.aln", vec!["--check"]), envp, wd, None)
    ])
}

/// Run Wave 1 and Wave 2 test suites with CPU partitioning (3-way Wave 2 concurrency when jobs >= 6), returning updated runner state.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_do_linux_test_body(st: Val, cfg: Val, jobs: Val, lean_log: Val, irv_log: Val) -> Val {
    let test_config = sh::mktemp_dir("alien-tcfg");
    if test_config.is_none() {
        xrt_record_step(st, "test-config", "failed to create temp XDG_CONFIG_HOME dir\n", 1, "", "")
    } else {
        let w1 = append(xrt_wave1_jobs(cfg, irv_log), append(xrt_compression_jobs(cfg), xrt_mt_ml_jobs(cfg)));
        let st1 = (if (jobs > 1) { xrt_run_wave(st, jobs, w1) } else { xrt_run_serial_list(st, w1) });
        let st2 = (if (jobs >= 6) { {
            let q = al_div(jobs, 4);
            let lj = (if (q < 2) { 2 } else { q });
            let fj = lj;
            let r = (jobs - (lj + fj));
            let tj = (if (r < 2) { 2 } else { r });
            xrt_run_wave(st1, 3, xrt_wave2_jobs(cfg, test_config, tj, lj, fj, lean_log))
        } } else { (if (jobs >= 4) { {
            let sj = al_div(jobs, 2);
            xrt_run_wave(st1, 2, xrt_wave2_jobs(cfg, test_config, sj, sj, sj, lean_log))
        } } else { (if (jobs >= 2) { xrt_run_wave(st1, 1, xrt_wave2_jobs(cfg, test_config, jobs, jobs, jobs, lean_log)) } else { xrt_run_serial_list(st1, xrt_wave2_jobs(cfg, test_config, 1, 1, 1, lean_log)) }) }) });
        sh::rm_rf(test_config);
        st2
    }
}

/// Use the native phase dispatcher on Darwin and retain the full Linux suite elsewhere.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_do_test_body(st: Val, cfg: Val, jobs: Val, lean_log: Val, irv_log: Val) -> Val {
    if al_truthy(&(xrt_darwin_arm64_p())) {
        xrt_darwin_test_body(st, cfg)
    } else {
        xrt_do_linux_test_body(st, cfg, jobs, lean_log, irv_log)
    }
}

/// Build and execute the six showcase jobs inside a caller-owned private run directory, parallelizing when jobs > 1.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_run_examples_work(st: Val, cfg: Val, work: Val, jobs: Val) -> Val {
    let repo = cfg.get("repo");
    let need_cd = cfg.get("need-cd");
    let wd = (if al_truthy(&(need_cd)) { repo } else { None });
    let script_path = cfg.get("script-path");
    let env_s = vec![cons("PATH", script_path)];
    let ex_jobs = vec![
        xrt_cmd_job("example: hello_pure.aln", "", vec!["build/alien", "--strict-types", "--file", "examples/hello_pure.aln", "--run", "demo"], env_s, wd, None),
        xrt_cmd_job("example: macros_demo.aln", "", vec!["build/alien", "--lib-dir", "lib", "--file", "examples/macros_demo.aln", "--run", "demo"], env_s, wd, None),
        xrt_cmd_job("example: traits_demo.aln", "", vec![
            "build/alien",
            "--strict-types",
            "--caps",
            "none",
            "--file",
            "examples/traits_demo.aln",
            "--run",
            "main"
        ], env_s, wd, None),
        xrt_cmd_job("example: multicore_actors.aln", "", vec!["build/alien", "--strict-types", "--file", "examples/multicore_actors.aln", "--run", "demo"], env_s, wd, None),
        xrt_mk_job(sym("ex-remote-jit"), "example: remote_jit_tcp.aln", "", vec![repo, need_cd, script_path, work]),
        xrt_mk_job(sym("ex-tcp-actors"), "example: tcp_actors.aln", "", vec![repo, need_cd, script_path, work])
    ];
    if (jobs > 1) {
        xrt_run_wave(st, jobs, ex_jobs)
    } else {
        xrt_run_serial_list(st, ex_jobs)
    }
}

/// Clean example binaries on both passing and failing steps, keeping concurrent runs independent.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_do_examples_body(st: Val, cfg: Val, jobs: Val) -> Val {
    let work = sh::mktemp_dir("alien-examples");
    if work.is_none() {
        xrt_record_step(st, "examples workspace", "failed to create temp dir", 1, "", "")
    } else {
        let out = xrt_run_examples_work(st, cfg, work, jobs);
        if al_truthy(&(sh::rm_rf(work))) {
            out
        } else {
            xrt_record_step(out, "examples workspace", concat("could not clean ", work), 1, "", "")
        }
    }
}

/// Validate that a string is a decimal number matching ^[0-9]+(\.[0-9]+)?$.
pub fn xrt_dec_num_str_p(txt: Val) -> Val {
    let dot = s::index_of(txt, ".");
    if (dot < 0) {
        s::digits_p(txt)
    } else {
        if al_truthy(&(s::digits_p((&txt[0..dot] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))) {
            s::digits_p((&txt[al_wrap((dot + 1))..txt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            None
        }
    }
}

/// Match anchored `^SELF-TEST ALL PASSED in [0-9]+(\.[0-9]+)? ms$` in an alien-lean log.
pub fn xrt_lean_all_passed_line_p(ln: Val) -> Val {
    let pfx = "SELF-TEST ALL PASSED in ";
    let sfx = " ms";
    if al_truthy(&(s::starts_with(ln, pfx))) {
        if al_truthy(&(s::ends_with(ln, sfx))) {
            {
                let start = pfx.len();
                let end = al_wrap((ln.len() - sfx.len()));
                if (end > start) {
                    xrt_dec_num_str_p((&ln[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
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

/// Scan lines to check whether any line satisfies xrt-lean-all-passed-line-p.
pub fn xrt_any_lean_all_passed_p(lines: Val) -> Val {
    if lines.is_none() {
        None
    } else if al_truthy(&(xrt_lean_all_passed_line_p(head(lines)))) {
        true
    } else {
        xrt_any_lean_all_passed_p(tail(lines))
    }
}

/// Verify that a saved alien-lean log represents a complete, skip-free, passing run eligible for reuse in `all`.
// !caps: (!fs-ro !try)
pub fn xrt_lean_log_reusable_p(log_path: Val) -> Val {
    let rc_path = concat(log_path, ".rc");
    if (!(al_truthy(&(xrt_plain_reg_file_p(log_path))) && al_truthy(&(xrt_plain_reg_file_p(rc_path))))) {
        None
    } else {
        let rc_raw = sh::read_file_or(rc_path, None);
        if (rc_raw.is_none() || (!(s::trim(rc_raw) == "0"))) {
            None
        } else {
            let body = sh::read_file_or(log_path, None);
            if stringp(body) {
                if al_truthy(&(xrt_any_lean_all_passed_p(s::split_lines(body)))) {
                    (
                        (!(al_truthy(&(s::contains(body, "[SKIP]"))))) &&
                        (
                            (!(al_truthy(&(s::contains(body, "[FAIL]"))))) &&
                            (
                                (!(al_truthy(&(s::contains(body, "SELF-TEST FAILED"))))) &&
                                (!(al_truthy(&(s::contains(body, "SKIPPED CHECKS")))))
                            )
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
}

/// Verify that a saved alien-ir-verify log represents a clean passing run eligible for reuse in `all`.
// !caps: (!fs-ro !try)
pub fn xrt_irv_log_reusable_p(log_path: Val) -> Val {
    let rc_path = concat(log_path, ".rc");
    if (!(al_truthy(&(xrt_plain_reg_file_p(log_path))) && al_truthy(&(xrt_plain_reg_file_p(rc_path))))) {
        None
    } else {
        let rc_raw = sh::read_file_or(rc_path, None);
        if (rc_raw.is_none() || (!(s::trim(rc_raw) == "0"))) {
            None
        } else {
            let body = sh::read_file_or(log_path, None);
            (
                stringp(body) &&
                (
                    (!(al_truthy(&(s::contains(body, "IR-VERIFY FAIL"))))) &&
                    (!(al_truthy(&(s::contains(body, "[FAIL]")))))
                )
            )
        }
    }
}

/// Run deps preflight unless ALIEN_DEPS_DONE is set, returning 0 on success or 1 on fatal missing binaries.
// !caps: (!io !fs-ro !exec)
pub fn xrt_ensure_deps(cfg: Val) -> Val {
    if al_truthy(&(cfg.get("deps-done"))) {
        0
    } else {
        xrt_run_deps(cfg.get("repo"), cfg.get("aug-path"))
    }
}

/// Run the `test` command: deps preflight, Wave 1 + Wave 2 test suites, and summary.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_cmd_test(cfg: Val, jobs: Val) -> Val {
    let drc = xrt_ensure_deps(cfg);
    if (!(drc == 0)) {
        drc
    } else {
        let st = xrt_do_test_body(xrt_new_state(None), cfg, jobs, "", "");
        head(xrt_summary(st))
    }
}

/// Delegate the opt-in web gate without requiring the compiler self-test or proof tools.
// local
// !caps: (!io !fs-ro !exec)
fn xrt_cmd_web(cfg: Val, jobs: Val, opts: Val) -> Val {
    let repo = cfg.get("repo");
    let runner = sh::path_join(repo, "build/alien-run");
    let script = "tests/web/run_web_tests.aln";
    let args = append(
        vec!["--lib-dir", "lib", script, "--jobs", xrt_cap16(jobs).to_string()],
        (if al_truthy(&(opts.get("fast"))) { vec!["--fast"] } else { None }),
        (if al_truthy(&(opts.get("full"))) { vec!["--full"] } else { None })
    );
    if (!(al_truthy(&(sh::file_p(runner))) && al_truthy(&(sh::exec_p(runner))))) {
        print_err("[FAIL] web: build/alien-run not found or not executable");
        1
    } else {
        let r = xrt_exec_in_repo(repo, cfg.get("need-cd"), vec![cons("PATH", cfg.get("script-path"))], cons(runner, args));
        xrt_write_stdout(al_at(r, 1));
        xrt_write_stderr(al_at(r, 2));
        al_at(r, 0)
    }
}

/// Run the `examples` command: deps preflight, all examples (parallel when jobs > 1), and summary.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_cmd_examples(cfg: Val, jobs: Val) -> Val {
    let drc = xrt_ensure_deps(cfg);
    if (!(drc == 0)) {
        drc
    } else {
        let st = xrt_do_examples_body(xrt_new_state(None), cfg, jobs);
        head(xrt_summary(st))
    }
}

/// Run the `verify` command: deps preflight, bench/verify/run_verify, and summary.
// !caps: (!io !fs !exec !try)
pub fn xrt_cmd_verify(cfg: Val) -> Val {
    let drc = xrt_ensure_deps(cfg);
    if (!(drc == 0)) {
        drc
    } else {
        let job = xrt_mk_job(sym("verify-cmd"), "bench/verify/run_verify", "", vec![cfg.get("repo"), cfg.get("need-cd"), cfg.get("script-path"), None]);
        let st = xrt_run_serial_step(xrt_new_state(None), job);
        head(xrt_summary(st))
    }
}

/// Run the `all` command: deps once, test + examples + verify with verified log reuse, and summary.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_cmd_all(cfg: Val, jobs: Val) -> Val {
    let drc = xrt_ensure_deps(cfg);
    if (!(drc == 0)) {
        drc
    } else {
        let vdir = sh::mktemp_dir("alien-vlogs");
        if vdir.is_none() {
            print_err("FATAL: failed to create verify logs temp dir");
            1
        } else {
            let lean_log = sh::path_join(vdir, "alien_lean_selftest.log");
            let irv_log = sh::path_join(vdir, "alien_ir_verify_selftest.log");
            let st1 = xrt_do_test_body(xrt_new_state(None), cfg, jobs, lean_log, irv_log);
            let st2 = xrt_do_examples_body(st1, cfg, jobs);
            let vargs1 = if al_truthy(&(xrt_lean_log_reusable_p(lean_log))) {
                vec!["--lean-selftest-log", lean_log]
            } else {
                None
            };
            let vargs2 = if al_truthy(&(xrt_irv_log_reusable_p(irv_log))) {
                append(vargs1, vec!["--ir-verify-log", irv_log])
            } else {
                vargs1
            };
            let vjob = xrt_mk_job(sym("verify-cmd"), "bench/verify/run_verify", "", vec![cfg.get("repo"), cfg.get("need-cd"), cfg.get("script-path"), vargs2]);
            let st3 = xrt_run_serial_step(st2, vjob);
            sh::rm_rf(vdir);
            head(xrt_summary(st3))
        }
    }
}

/// Run the `fuzz` command: deps preflight, alien-fuzz --self-test --lean-oracle --ir-verify, and summary.
// !caps: (!io !fs !exec !try)
pub fn xrt_cmd_fuzz(cfg: Val, jobs: Val) -> Val {
    let drc = xrt_ensure_deps(cfg);
    if (!(drc == 0)) {
        drc
    } else {
        let wd = (if al_truthy(&(cfg.get("need-cd"))) { cfg.get("repo") } else { None });
        let env_s = vec![cons("PATH", cfg.get("script-path"))];
        let job = xrt_cmd_job("alien-fuzz --self-test --lean-oracle --ir-verify", "", vec![
            "build/alien-fuzz",
            "--self-test",
            "--lean-oracle",
            "--ir-verify",
            "--jobs",
            xrt_cap16(jobs).to_string()
        ], env_s, wd, None);
        let st = xrt_run_serial_step(xrt_new_state(None), job);
        head(xrt_summary(st))
    }
}

/// Scan lines to test whether any line equals exact-str.
pub fn xrt_has_exact_line_p(lines: Val, exact_str: Val) -> Val {
    if lines.is_none() {
        None
    } else if (head(lines) == exact_str) {
        true
    } else {
        xrt_has_exact_line_p(tail(lines), exact_str)
    }
}

/// Scan lines to test whether any line starts with pfx.
pub fn xrt_has_prefix_line_p(lines: Val, pfx: Val) -> Val {
    if lines.is_none() {
        None
    } else if al_truthy(&(s::starts_with(head(lines), pfx))) {
        true
    } else {
        xrt_has_prefix_line_p(tail(lines), pfx)
    }
}

/// Test whether line matches `[PASS] <label> (<digits>s)`.
pub fn xrt_pass_dur_line_p(ln: Val, label: Val) -> Val {
    let pfx = concat("[PASS] ", label, " (");
    if al_truthy(&(s::starts_with(ln, pfx))) {
        if al_truthy(&(s::ends_with(ln, "s)"))) {
            {
                let mid = (&ln[pfx.len()..al_wrap((ln.len() - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                s::digits_p(mid)
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Scan lines to test whether any line matches `[PASS] <label> (<digits>s)`.
pub fn xrt_has_pass_dur_line_p(lines: Val, label: Val) -> Val {
    if lines.is_none() {
        None
    } else if al_truthy(&(xrt_pass_dur_line_p(head(lines), label))) {
        true
    } else {
        xrt_has_pass_dur_line_p(tail(lines), label)
    }
}

/// Test whether line matches `[FAIL] <label> (rc=<positive-int>)`.
pub fn xrt_fail_pos_rc_line_p(ln: Val, label: Val) -> Val {
    let pfx = concat("[FAIL] ", label, " (rc=");
    if al_truthy(&(s::starts_with(ln, pfx))) {
        if al_truthy(&(s::ends_with(ln, ")"))) {
            {
                let mid = (&ln[pfx.len()..al_wrap((ln.len() - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let v = s::parse_pos_int(mid);
                (!v.is_none())
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Scan lines to test whether any line matches `[FAIL] <label> (rc=<positive-int>)`.
pub fn xrt_has_fail_pos_rc_line_p(lines: Val, label: Val) -> Val {
    if lines.is_none() {
        None
    } else if al_truthy(&(xrt_fail_pos_rc_line_p(head(lines), label))) {
        true
    } else {
        xrt_has_fail_pos_rc_line_p(tail(lines), label)
    }
}

/// Return the 0-based line index of exact-str in lines, or -1 if not found.
pub fn xrt_line_index(lines: Val, exact_str: Val, idx: Val) -> Val {
    if lines.is_none() {
        -1
    } else if (head(lines) == exact_str) {
        idx
    } else {
        xrt_line_index(tail(lines), exact_str, al_wrap((idx + 1)))
    }
}

/// Assert condition ok in summary-selftest, printing a [FAIL] line on mismatch and returning updated fail count.
// !caps: !io
pub fn xrt_st_check(ok: Val, desc: Val, fail: Val) -> Val {
    if al_truthy(&(ok)) {
        fail
    } else {
        print(concat("[FAIL] summary-selftest: ", desc));
        al_wrap((fail + 1))
    }
}

/// Run all invalid CLI flag tests against self-exe, verifying exit code 2 and zero arithmetic noise.
// !caps: (!io !exec)
pub fn xrt_st_bad_cli_loop(self_exe: Val, cases: Val, fail: Val) -> Val {
    if cases.is_none() {
        fail
    } else {
        let c = head(cases);
        let desc = head(c);
        let argv = cons(self_exe, tail(c));
        let res = sh::exec_cmd(argv, "");
        let rc = al_at(res, 0);
        let comb = xrt_combine_output(al_at(res, 1), al_at(res, 2));
        let __th_1 = fail;
        let __th_2 = xrt_st_check((rc == 2), concat("'", desc, "' must exit 2 (got ", rc.to_string(), ")"), __th_1);
        let __th_3 = xrt_st_check((
            (!(al_truthy(&(s::contains(comb, "Illegal number"))))) &&
            (!(al_truthy(&(s::contains(comb, "integer expression")))))
        ), concat("no arithmetic noise for '", desc, "'"), __th_2);
        xrt_st_bad_cli_loop(self_exe, tail(cases), __th_3)
    }
}

/// Run summary-selftest Cases 1-3 covering serial clean, skip-aware, and failing step accounting.
// local
// !caps: (!io !fs !exec !try)
fn xrt_st_serial_cases(f: Val) -> Val {
    let s1a = xrt_run_serial_step(xrt_new_state(true), xrt_cmd_job("fake-clean", "", vec!["/bin/sh", "-c", "echo ok"], None, None, None));
    let r1 = xrt_summary(s1a);
    let l1 = s::split_lines(xrt_captured_text(tail(r1)));
    let f0 = xrt_st_check(xrt_has_exact_line_p(l1, "[PASS] fake-clean"), "case1 clean PASS", f);
    let f1 = xrt_st_check(xrt_has_exact_line_p(l1, "all steps passed (0 checks skipped)"), "case1 clean headline", f0);
    let f2 = xrt_st_check((head(r1) == 0), "case1 clean rc", f1);
    let s2a = xrt_run_serial_step(xrt_new_state(true), xrt_cmd_job("fake-ir", "", vec!["/bin/sh", "-c", "echo \"IR-VERIFY PASS (1 ms): elf_vs_gas=SKIPPED(objdump not found)\""], None, None, None));
    let s2b = xrt_run_serial_step(s2a, xrt_cmd_job("fake-skip", "", vec![
        "/bin/sh",
        "-c",
        "echo \"  [SKIP] a check: node not found\"; echo \"  [SKIP] b check: as not found\""
    ], None, None, None));
    let r2 = xrt_summary(s2b);
    let l2 = s::split_lines(xrt_captured_text(tail(r2)));
    let f3 = xrt_st_check(xrt_has_prefix_line_p(l2, "[PASS-WITH-SKIPS] fake-ir (1 skipped: objdump"), "case2 ir skip not PASS", f2);
    let f4 = xrt_st_check((!(al_truthy(&(xrt_has_prefix_line_p(l2, "[PASS] fake-ir"))))), "case2 ir plain PASS absent", f3);
    let f5 = xrt_st_check(xrt_has_prefix_line_p(l2, "[PASS-WITH-SKIPS] fake-skip (2 skipped: as, node"), "case2 count and tools", f4);
    let f6 = xrt_st_check(xrt_has_prefix_line_p(l2, "SKIPPED: 3 skipped check(s) in 2 step(s)"), "case2 SKIPPED list", f5);
    let f7 = xrt_st_check(xrt_has_prefix_line_p(l2, "PASSED-WITH-SKIPS: "), "case2 final headline", f6);
    let f8 = xrt_st_check((!(al_truthy(&(xrt_has_prefix_line_p(l2, "all steps passed"))))), "case2 no plain all-passed", f7);
    let f9 = xrt_st_check((head(r2) == 0), "case2 skip rc must stay 0", f8);
    let s3a = xrt_run_serial_step(xrt_new_state(true), xrt_cmd_job("fake-bad", "", vec!["/bin/sh", "-c", "exit 3"], None, None, None));
    let r3 = xrt_summary(s3a);
    let l3 = s::split_lines(xrt_captured_text(tail(r3)));
    let f10 = xrt_st_check(xrt_has_exact_line_p(l3, "[FAIL] fake-bad (rc=3)"), "case3 fail line", f9);
    xrt_st_check((head(r3) == 1), "case3 fail rc", f10)
}

/// Run summary-selftest Cases 3b-3e covering dup-defs-check on clean, duplicate, multiline-literal, and unterminated trees.
// local
// !caps: (!io !fs)
fn xrt_st_dup_defs_cases(dd_root: Val, dd_tools: Val, dd_src: Val, f: Val) -> Val {
    let _m1 = sh::mkdir_p(dd_tools);
    let _m2 = sh::mkdir_p(dd_src);
    let _w1 = write_file(sh::path_join(dd_tools, "t.aln"), "(def a (x) 1)\n(defun b () 1)\n");
    let _w2 = write_file(sh::path_join(dd_src, "xa_a.aln"), "(def q () 1)\n");
    let _w3 = write_file(sh::path_join(dd_src, "xa_b.aln"), "(def r () 2)\n");
    let _w4 = write_file(sh::path_join(dd_src, "xa_compiler_all.aln"), "(def q () 1)\n(def r () 2)\n");
    let dd1 = xrt_dup_defs_check(dd_root);
    let f12 = xrt_st_check((al_at(dd1, 0) == 0), "case3b dup_defs_check rejected a clean tree", f);
    let _w5 = write_file(sh::path_join(dd_tools, "t.aln"), "(def a (x) 1)\n(defun b () 1)\n(defmacro a (y) 2)\n");
    let dd2 = xrt_dup_defs_check(dd_root);
    let f13 = xrt_st_check((!(al_at(dd2, 0) == 0)), "case3b dup_defs_check missed a def/defmacro repeat in tools/", f12);
    let _w6 = write_file(sh::path_join(dd_tools, "t.aln"), "(def (g a) ((x a)) -> a x)\n(defun-local g (x) x)\n");
    let dd2b = xrt_dup_defs_check(dd_root);
    let f13b = xrt_st_check((!(al_at(dd2b, 0) == 0)), "case3b dup_defs_check missed generic def / defun-local repeat in tools/", f13);
    let _w6b = write_file(sh::path_join(dd_tools, "t.aln"), "(def (g a) ((x a)) -> a x)\n");
    let _w7 = write_file(sh::path_join(dd_src, "xa_b.aln"), "(def r () 2)\n(defun q () 2)\n");
    let dd3 = xrt_dup_defs_check(dd_root);
    let f14a = xrt_st_check((!(al_at(dd3, 0) == 0)), "case3b dup_defs_check missed a cross-module repeat in src/", f13b);
    let _w7b = write_file(sh::path_join(dd_src, "xa_b.aln"), "(def (q a) ((x a)) -> a x)\n");
    let dd3b = xrt_dup_defs_check(dd_root);
    let f14 = xrt_st_check((!(al_at(dd3b, 0) == 0)), "case3b dup_defs_check missed a generic cross-module repeat in src/", f14a);
    let _w7c = write_file(sh::path_join(dd_src, "xa_b.aln"), "(def r () 2)\n");
    let dd_embed = concat(";; payload whose column-0 lines are string bytes\n", "(def xa-c-embed () -> str\n", "  \"(def q () 1)\n", "(defun r () \\\"x\\\")\n", "(def s () \\\"(\\\")\")\n", ";; |bar| in a comment: \"quote\n", "(def xa-c-sym () '|a\n", "(def q () 2)|)\n", "(def xa-c-after () 1)\n");
    let _w7d = write_file(sh::path_join(dd_src, "xa_c.aln"), dd_embed);
    let dd3c = xrt_dup_defs_check(dd_root);
    let f14c = xrt_st_check((al_at(dd3c, 0) == 0), "case3c dup_defs_check counted text inside a multi-line literal", f14);
    let _w7e = write_file(sh::path_join(dd_src, "xa_c.aln"), concat(dd_embed, "(def q () 9)\n"));
    let dd3d = xrt_dup_defs_check(dd_root);
    let f14d = xrt_st_check((if (!(al_at(dd3d, 0) == 0)) { s::contains(al_at(dd3d, 1), "\nq\n") } else { None }), "case3d dup_defs_check missed a repeat after a multi-line literal", f14c);
    let _w7f = write_file(sh::path_join(dd_src, "xa_c.aln"), "(def xa-c-bad () \"never closed\n(def q () 1)\n");
    let dd3e = xrt_dup_defs_check(dd_root);
    let f14e = xrt_st_check(if (!(al_at(dd3e, 0) == 0)) {
        s::contains(al_at(dd3e, 1), "unterminated string")
    } else {
        None
    }, "case3e dup_defs_check accepted a file that ends inside a string literal", f14d);
    let _w7g = write_file(sh::path_join(dd_src, "xa_c.aln"), dd_embed);
    f14e
}

/// Run summary-selftest Cases 4-6b covering parallel wave throttling, ordering, LOG_SAVE_PATH, failures, SIGKILL, and mixed actors.
// local
// !caps: (!io !fs !exec !actors !try)
fn xrt_st_wave_cases(tdir: Val, dd_root: Val, dd_src: Val, f: Val) -> Val {
    let p4_log = sh::path_join(tdir, "p4.log");
    let s4a = xrt_run_wave(xrt_new_state(true), 2, vec![
        xrt_cmd_job("fake-p1", "", vec!["/bin/sh", "-c", "sleep 0.25 2>/dev/null || true; echo ok1"], None, None, None),
        xrt_cmd_job("fake-p2", "", vec![
            "/bin/sh",
            "-c",
            "sleep 0.1 2>/dev/null || true; echo \"IR-VERIFY PASS (1 ms): elf_vs_gas=SKIPPED(objdump not found)\""
        ], None, None, None),
        xrt_cmd_job("fake-p3", "", vec![
            "/bin/sh",
            "-c",
            "echo \"  [SKIP] a check: node not found\"; echo \"  [SKIP] b check: as not found\""
        ], None, None, None),
        xrt_cmd_job("fake-p4", p4_log, vec!["/bin/sh", "-c", "echo saved-line; exit 0"], None, None, None)
    ]);
    let r4 = xrt_summary(s4a);
    let l4 = s::split_lines(xrt_captured_text(tail(r4)));
    let i4a = xrt_line_index(l4, ">>> fake-p1", 0);
    let i4b = xrt_line_index(l4, ">>> fake-p2", 0);
    let i4c = xrt_line_index(l4, ">>> fake-p3", 0);
    let i4d = xrt_line_index(l4, ">>> fake-p4", 0);
    let f15 = xrt_st_check(xrt_has_pass_dur_line_p(l4, "fake-p1"), "case4 wave clean PASS", f);
    let f16 = xrt_st_check(xrt_has_prefix_line_p(l4, "[PASS-WITH-SKIPS] fake-p2 (1 skipped: objdump"), "case4 wave ir skip", f15);
    let f17 = xrt_st_check(xrt_has_prefix_line_p(l4, "[PASS-WITH-SKIPS] fake-p3 (2 skipped: as, node"), "case4 wave two skips", f16);
    let f18 = xrt_st_check(xrt_has_pass_dur_line_p(l4, "fake-p4"), "case4 wave throttled 4th job", f17);
    let f19 = xrt_st_check(xrt_has_prefix_line_p(l4, "SKIPPED: 3 skipped check(s) in 2 step(s)"), "case4 wave SKIPPED list", f18);
    let f20 = xrt_st_check(xrt_has_prefix_line_p(l4, "PASSED-WITH-SKIPS: "), "case4 wave final headline", f19);
    let f21 = xrt_st_check((!(al_truthy(&(xrt_has_prefix_line_p(l4, "all steps passed"))))), "case4 wave no plain all-passed", f20);
    let f22 = xrt_st_check((head(r4) == 0), "case4 wave skip rc must stay 0", f21);
    let f23 = xrt_st_check(((i4a >= 0) && ((i4b > i4a) && ((i4c > i4b) && (i4d > i4c)))), "case4 wave ordering broken", f22);
    let p4_body = sh::read_file_or(p4_log, None);
    let p4_rc = sh::read_file_or(concat(p4_log, ".rc"), None);
    let p4_ok = if stringp(p4_body) {
        if stringp(p4_rc) {
            if al_truthy(&(xrt_has_exact_line_p(s::split_lines(p4_body), "saved-line"))) {
                (s::trim(p4_rc) == "0")
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let f24 = xrt_st_check(p4_ok, "case4 wave LOG_SAVE_PATH not captured", f23);
    let s5a = xrt_run_wave(xrt_new_state(true), 3, vec![
        xrt_cmd_job("fake-ok1", "", vec!["/bin/sh", "-c", "sleep 0.2 2>/dev/null || true; echo ok1"], None, None, None),
        xrt_cmd_job("fake-bad2", "", vec!["/bin/sh", "-c", "sleep 0.05 2>/dev/null || true; echo boom; exit 3"], None, None, None),
        xrt_cmd_job("fake-ok3", "", vec!["/bin/sh", "-c", "echo ok3"], None, None, None)
    ]);
    let r5 = xrt_summary(s5a);
    let l5 = s::split_lines(xrt_captured_text(tail(r5)));
    let i5a = xrt_line_index(l5, ">>> fake-ok1", 0);
    let i5b = xrt_line_index(l5, ">>> fake-bad2", 0);
    let i5c = xrt_line_index(l5, ">>> fake-ok3", 0);
    let f25 = xrt_st_check(xrt_has_pass_dur_line_p(l5, "fake-ok1"), "case5 ok1", f24);
    let f26 = xrt_st_check(xrt_has_exact_line_p(l5, "[FAIL] fake-bad2 (rc=3)"), "case5 bad2", f25);
    let f27 = xrt_st_check(xrt_has_pass_dur_line_p(l5, "fake-ok3"), "case5 ok3", f26);
    let f28 = xrt_st_check(xrt_has_exact_line_p(l5, "FAILED steps:"), "case5 failed headline", f27);
    let f29 = xrt_st_check((head(r5) == 1), "case5 wave fail rc must be 1", f28);
    let f30 = xrt_st_check(((i5a >= 0) && ((i5b > i5a) && (i5c > i5b))), "case5 wave ordering broken", f29);
    let s6a = xrt_run_wave(xrt_new_state(true), 0, vec![
        xrt_cmd_job("fake-killed", "", vec!["/bin/sh", "-c", "kill -9 $$"], None, None, None),
        xrt_cmd_job("fake-ok6", "", vec!["/bin/sh", "-c", "echo ok6"], None, None, None)
    ]);
    let r6 = xrt_summary(s6a);
    let l6 = s::split_lines(xrt_captured_text(tail(r6)));
    let f31 = xrt_st_check(xrt_has_fail_pos_rc_line_p(l6, "fake-killed"), "case6 killed FAIL", f30);
    let f32 = xrt_st_check(xrt_has_pass_dur_line_p(l6, "fake-ok6"), "case6 ok PASS", f31);
    let f33 = xrt_st_check((head(r6) == 1), "case6 SIGKILLed job rc must be 1", f32);
    let _w8 = write_file(sh::path_join(dd_src, "xa_b.aln"), "(def r () 2)\n");
    let s6b = xrt_run_wave(xrt_new_state(true), 2, vec![
        xrt_cmd_job("actor-cmd1", "", vec!["/bin/sh", "-c", "sleep 0.1 2>/dev/null || true; echo a1"], None, None, None),
        xrt_mk_job(sym("dup-defs"), "actor-dup-clean", "", dd_root),
        xrt_cmd_job("actor-cmd2", "", vec!["/bin/sh", "-c", "echo a2"], None, None, None)
    ]);
    let r6b = xrt_summary(s6b);
    let l6b = s::split_lines(xrt_captured_text(tail(r6b)));
    let i6a = xrt_line_index(l6b, ">>> actor-cmd1", 0);
    let i6b = xrt_line_index(l6b, ">>> actor-dup-clean", 0);
    let i6c = xrt_line_index(l6b, ">>> actor-cmd2", 0);
    xrt_st_check(if (head(r6b) == 0) {
        if al_truthy(&(xrt_has_pass_dur_line_p(l6b, "actor-dup-clean"))) {
            ((i6a >= 0) && ((i6b > i6a) && (i6c > i6b)))
        } else {
            None
        }
    } else {
        None
    }, "case6b heterogeneous actor wave", f33)
}

/// Run summary-selftest Cases 7-8 covering invalid CLI flags, empty ALIEN_TEST_JOBS, cap16, and result-list mismatches.
// local
// !caps: (!io !fs !exec !try)
fn xrt_st_cli_and_accounting_cases(self_exe: Val, f: Val) -> Val {
    let bad_cases = vec![
        cons("-j ''", vec!["-j", "", "deps"]),
        cons("--jobs ''", vec!["--jobs", "", "deps"]),
        cons("-j 0", vec!["-j", "0", "deps"]),
        cons("-j0", vec!["-j0", "deps"]),
        cons("-j abc", vec!["-j", "abc", "deps"]),
        cons("-j huge", vec!["-j", "100000000000000000000", "deps"]),
        cons("--jobs=", vec!["--jobs=", "deps"]),
        cons("--jobs 10000", vec!["--jobs", "10000", "deps"]),
        cons("-j missing", vec!["-j"]),
        cons("--jobs missing", vec!["--jobs"]),
        cons("--gc-size abc", vec!["--gc-size", "abc", "deps"]),
        cons("--gc-thresh -1", vec!["--gc-thresh", "-1", "deps"]),
        cons("--gc-size=65536", vec!["--gc-size=65536", "deps"])
    ];
    let f35 = xrt_st_bad_cli_loop(self_exe, bad_cases, f);
    let r7_env = sh::exec_env(vec![cons("ALIEN_TEST_JOBS", "")], vec![self_exe, "deps"], "");
    let f36 = xrt_st_check((al_at(r7_env, 0) == 2), concat("case7 empty ALIEN_TEST_JOBS must exit 2 (got ", (al_at(r7_env, 0)).to_string(), ")"), f35);
    let f37 = xrt_st_check((
        (xrt_cap16(34) == 16) &&
        ((xrt_cap16(3) == 3) && ((xrt_cap16(0) == 1) && (xrt_cap16(-5) == 1)))
    ), "case7 cap16 broken", f36);
    let probe_jobs = vec![xrt_cmd_job("expected", "", None, None, None, None)];
    let probe_results = vec![vec!["wrong", 0, "", "", 0]];
    let probe_state = xrt_new_state(true);
    xrt_st_check((
        (head(xrt_summary(xrt_record_sh_results(probe_state, probe_jobs, None))) == 1) &&
        (
            (head(xrt_summary(xrt_record_sh_results(probe_state, probe_jobs, probe_results))) == 1) &&
            (head(xrt_summary(xrt_record_sh_results(probe_state, None, probe_results))) == 1)
        )
    ), "case8 missing, mismatched, or extra results must fail", f37)
}

/// Comprehensive regression test of serial/parallel accounting, dup_defs, SIGKILL, LOG_SAVE_PATH, and CLI exit 2.
// !caps: (!io !fs !exec !actors !try)
pub fn xrt_cmd_summary_selftest(cfg: Val) -> Val {
    let tdir = sh::mktemp_dir("alien-sst");
    if tdir.is_none() {
        print("[FAIL] summary-selftest: failed to create temp dir");
        1
    } else {
        let self_exe = cfg.get("self-exe");
        let dd_root = sh::path_join(tdir, "dd");
        let dd_tools = sh::path_join(dd_root, "tools");
        let dd_src = sh::path_join(dd_root, "src");
        let f1 = xrt_st_serial_cases(0);
        let f2 = xrt_st_dup_defs_cases(dd_root, dd_tools, dd_src, f1);
        let f3 = xrt_st_wave_cases(tdir, dd_root, dd_src, f2);
        let f4 = xrt_st_cli_and_accounting_cases(self_exe, f3);
        sh::rm_rf(tdir);
        if (f4 == 0) {
            print("[PASS] alien-runner summary-selftest (serial+parallel clean/skip/fail/throttle/SIGKILL/CLI accounting)");
            0
        } else {
            1
        }
    }
}

/// Standalone entrypoint supporting both build/alien-run invocation and native ELF64 compilation.
// !caps: (!io !fs !exec !actors !try)
pub fn xa_cli_main() -> Val {
    let argv = sys_argv();
    let prog = (if argv.is_none() { "alien-runner" } else { head(argv) });
    let args = (if argv.is_none() { None } else { tail(argv) });
    let gc_eq_res = xrt_check_raw_gc_eq(args);
    if (!al_truthy(&(cli::ok_p(gc_eq_res)))) {
        print_err(tail(gc_eq_res));
        print_err(xrt_usage_text(prog));
        2
    } else {
        let parsed = cli::parse_args(args, xrt_cli_specs());
        if (!al_truthy(&(cli::ok_p(parsed)))) {
            print_err(concat("ERROR: ", tail(parsed)));
            print_err(xrt_usage_text(prog));
            2
        } else {
            let opts = tail(parsed);
            if al_truthy(&(opts.get("help"))) {
                print(xrt_usage_text(prog));
                0
            } else {
                let gc_sz_res = xrt_validate_gc_opt("--gc-size", opts.get("gc-size"));
                let gc_th_res = xrt_validate_gc_opt("--gc-thresh", opts.get("gc-thresh"));
                if (!al_truthy(&(cli::ok_p(gc_sz_res)))) {
                    print_err(tail(gc_sz_res));
                    2
                } else if (!al_truthy(&(cli::ok_p(gc_th_res)))) {
                    print_err(tail(gc_th_res));
                    2
                } else {
                    let pos = opts.get("_pos");
                    if (pairp(pos) && (!tail(pos).is_none())) {
                        print_err(concat("ERROR: unexpected extra argument '", head(tail(pos)), "'"));
                        print_err(xrt_usage_text(prog));
                        2
                    } else {
                        let cmd = (if pos.is_none() { "test" } else { head(pos) });
                        if (!al_truthy(&(xrt_valid_cmd_p(cmd)))) {
                            print_err(concat("ERROR: unknown command '", cmd, "'"));
                            print_err(xrt_usage_text(prog));
                            2
                        } else {
                            let cfg = xrt_build_config(prog);
                            let cli_jobs = opts.get("jobs");
                            let jobs_res = (if (!cli_jobs.is_none()) { xrt_validate_jobs(cli_jobs) } else { (if al_truthy(&(cfg.get("has-env-jobs"))) { xrt_validate_jobs(cfg.get("env-jobs")) } else { cli::ok(xrt_detect_jobs_with(cfg.get("has-omp-env"))) }) });
                            if (!al_truthy(&(cli::ok_p(jobs_res)))) {
                                print_err(tail(jobs_res));
                                2
                            } else {
                                let jobs = tail(jobs_res);
                                if (cmd == "web") {
                                    xrt_cmd_web(cfg, jobs, opts)
                                } else if (al_truthy(&(opts.get("fast"))) || al_truthy(&(opts.get("full")))) {
                                    print_err("ERROR: --fast and --full are only supported by web");
                                    2
                                } else if (cmd == "deps") {
                                    xrt_run_deps(cfg.get("repo"), cfg.get("aug-path"))
                                } else if (cmd == "summary-selftest") {
                                    xrt_cmd_summary_selftest(cfg)
                                } else if (cmd == "test") {
                                    xrt_cmd_test(cfg, jobs)
                                } else if (cmd == "examples") {
                                    xrt_cmd_examples(cfg, jobs)
                                } else if (cmd == "verify") {
                                    xrt_cmd_verify(cfg)
                                } else if (cmd == "all") {
                                    xrt_cmd_all(cfg, jobs)
                                } else if (cmd == "fuzz") {
                                    xrt_cmd_fuzz(cfg, jobs)
                                } else {
                                    print_err(xrt_usage_text(prog));
                                    2
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

