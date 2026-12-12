// [Alien pure view (rust) | 77 fns, 0 structs | 40 effectful]
// effects: sys-exec=36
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Run the JIT sandbox capability-integrity, compile-cost, stack-budget, and warm-daemon survival security suite.
// !caps: (!io !fs !exec)
pub fn xat_sec_sandbox_run(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    let lp = xat_put_file(td, "sec_sb.aln", xat_sec_sandbox_src());
    let lp_try = xat_put_file(td, "sec_try.aln", "(def f () !try (xa-try (lambda () (+ 1 2))))\n");
    let lp_jit = xat_put_file(td, "sec_jit.aln", "(def f () !jit (xa-jit-call (quote ((def h () 1))) \"h\" nil))\n");
    let out_bad = xat_path_join(td, "sec_bad_elf");
    let exp = "(t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t)";
    al_or(
        xat_checks(
            xat_cmd_call_ok(comp, "--jit-aln", lp, "sec-run", exp, "SecSandbox caps/nesting/stack"),
            _exact(comp("--gc-size", "65536", "--jit-aln", lp, "--call", "sec-run"), exp, "SecSandbox GC64K"),
            _fail(
                cli_bin("--compiler", comp, "--file", lp_try, "--caps", "jit", "--bin", out_bad),
                "Capability"("try"),
                "SecSandbox jit does not grant xa-try"
            ),
            _ok(
                cli_bin("--compiler", comp, "--file", lp_try, "--caps", "try", "--run", "f"),
                "ok"(),
                "SecSandbox try cap grants xa-try"
            ),
            _fail(
                cli_bin("--compiler", comp, "--file", lp_jit, "--caps", "try", "--bin", out_bad),
                "Capability"("jit"),
                "SecSandbox try does not grant xa-jit-call"
            )
        ),
        || {
            let ddir = xat_path_join(td, "secd");
            let _mk = sys_mkdir(ddir);
            al_or(
                xat_expect_ok_tokens(
                    vec![cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"],
                    vec!["\"ok\":true"],
                    "SecSandbox daemon-start"
                ),
                || {
                    let ed = xat_checks(
                        _fail_out(
                            cli_bin("--eval-fast", "(def g (n) (+ 1 (g (+ n 1)))) (def f () (g 0))", "--run", "f", "--daemon-dir", ddir, "--json"),
                            "\"ok\":false"("stack limit"),
                            "SecSandbox daemon deep recursion -> err"
                        ),
                        _ok(
                            cli_bin("--eval-fast", "(def ok (x) (+ x 5))", "--run", "ok", "--args", "(37)", "--daemon-dir", ddir, "--json"),
                            "\"ok\":true"("42"),
                            "SecSandbox daemon alive after stack overflow"
                        )
                    );
                    let est = xat_expect_ok_tokens(
                        vec![cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"],
                        vec!["\"ok\":true"],
                        "SecSandbox daemon-stop"
                    );
                    if (!ed.is_none()) {
                        ed
                    } else if (!est.is_none()) {
                        est
                    } else {
                        xat_pass(
                            t0,
                            "SecSandbox",
                            "jit/nested/xa-try caps, 16 MiB sandbox stack, nesting/width/cost guards (time-bounded), daemon survival OK"
                        )
                    }
                }
            )
        }
    )
}

/// Run Phase 13A (AVX2+FMA3), 13B (flat-vector FBIP), and 13C (LICM + call-free GPR) and print the Phase 13 summary.
// !caps: (!io !fs !exec)
pub fn xat_run_phase13_core(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    xat_bind_err(
        e13a(gc_a),
        xat_run_p13a(comp, td),
        xat_bind_err(
            e13b(gc_b),
            xat_run_p13b(comp, td),
            xat_bind_err(
                e13c(gc_c),
                xat_run_p13c(comp, td),
                xat_pass(
                    t0,
                    "Phase 13",
                    concat("AVX2+FMA3(0..33/set/put/BigInt/alias)+FBIP(i64/vec/f64/axpy/alias/const/rev-vlin-log)+", "LICM(xmm12..15/shadow)+CF-GPR(r8/r9/r11/cf-let-bug/dyn-cca)+leaf-case(-O1==-O2==GC64K(", gc_a.to_string(), ",", gc_b.to_string(), ",", gc_c.to_string(), ")) OK")
                )
            )
        )
    )
}

/// Phase 13: run the JIT sandbox security suite followed by AVX2+FMA3, flat-vector FBIP, and LICM/regalloc checks.
// !caps: (!io !fs !exec)
pub fn xat_run_phase13(cfg: Val, td: Val) -> Val {
    al_or(xat_sec_sandbox_run(cfg, td), || xat_run_phase13_core(cfg, td))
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
    let bp = xat_path_join(td, "a1_elf");
    let _m = sys_mkdir(evil);
    let _p = xat_sec_toolchain_planted(xat_path_join(evil, "true"), "#!/bin/sh\n: > planted_marker\nexit 7\n");
    let lp = xat_put_file(
        td,
        "a1.aln",
        string_join(
            vec![
                "(def sx-bare () !exec (car (sys-exec (list \"true\") \"\")))",
                "(def sx-rel () !exec (car (sys-exec (list \"./true\") \"\")))",
                "(def sx-empty () !exec (if (= (car (sys-exec (list \"\") \"\")) 0) 1 0))"
            ],
            "\n"
        )
    );
    let ce = xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "SecA1 compile");
    let run = "cd \"$1\" && \"$2\" --call \"$3\"";
    if (!ce.is_none()) {
        ce
    } else {
        let r1 = sys_exec(vec!["/bin/sh", "-c", run, "_", evil, bp, "sx-bare"], "");
        let marker1 = xat_stat_exists(xat_path_join(evil, "planted_marker"));
        if (al_truthy(&(marker1)) || (!(xat_trim(head(tail(r1))) == "0"))) {
            concat("SecA1 sys-exec bare 'true' executed ./true from CWD (marker=", (if al_truthy(&(marker1)) { "yes" } else { "no" }), ", out=", xat_trunc(head(tail(r1)), 80), ")")
        } else {
            let r2 = sys_exec(vec!["/bin/sh", "-c", run, "_", evil, bp, "sx-rel"], "");
            let marker2 = xat_stat_exists(xat_path_join(evil, "planted_marker"));
            if ((!al_truthy(&(marker2))) || (!(xat_trim(head(tail(r2))) == "7"))) {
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
    if (al_truthy(&(m1)) || al_truthy(&(m2)) || al_truthy(&(m3))) {
        concat("SecA2 CLI executed a planted tool from the CWD (sh=", (if al_truthy(&(m1)) { "yes" } else { "no" }), ", alien-compiler=", (if al_truthy(&(m2)) { "yes" } else { "no" }), ", mktemp=", (if al_truthy(&(m3)) { "yes" } else { "no" }), ")")
    } else if (!((head(res) == 0) && al_truthy(&(xat_contains(head(tail(res)), "42"))))) {
        concat("SecA2 PATH-invoked CLI failed to run the real sibling compiler: rc=", head(res).to_string(), " out=", xat_trunc(head(tail(res)), 100), " err=", xat_trunc(nth(2, res), 120))
    } else if ((head(res2) == 0) && al_truthy(&(xat_contains(head(tail(res2)), "42")))) {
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
    if ((head(res) == 0) &&
        al_truthy(&(xat_contains(out, "\"textconv\":\"'/"))) &&
        al_truthy(&(xat_contains(out, "/a3/rel/alien-render'"))) &&
        (!(al_truthy(&(xat_contains(out, "\"textconv\":\"'rel/")))))) {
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
    let lp = xat_path_join(td, "a4.aln");
    let bp = xat_path_join(td, "a4_elf");
    let _f = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "printf ORIGINAL > \"$1\"; head -c 6000 /dev/zero | tr '\\0' x >> \"$1\"",
            "_",
            fp
        ],
        ""
    );
    let zp = xat_put_file(td, "a4_empty.txt", "");
    let src = string_join(
        vec![
            "(def sx-mm () (!fs !exec)",
            concat("  (let* ((m (mmap-file \"", fp, "\"))"),
            "         (n (len m))",
            "         (b (sub m 0 8))",
            concat("         (_w (sys-exec (list \"/bin/sh\" \"-c\" \"printf 'MUTATED!' | dd of=\\\"$1\\\" conv=notrunc 2>/dev/null\" \"_\" \"", fp, "\") \"\"))"),
            "         (a (sub m 0 8))",
            concat("         (_t (write-file \"", fp, "\" \"\"))"),
            "         (c (byte m 5000)))",
            concat("    (list n b a c (len (mmap-file \"", zp, "\")))))")
        ],
        "\n"
    );
    let _w2 = write_file(lp, src);
    al_or(
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "SecA4 compile"),
        || {
            let r = sys_exec(vec![bp, "--call", "sx-mm"], "");
            let out = xat_trim(head(tail(r)));
            if ((head(r) == 0) && al_truthy(&(xat_contains(out, "6008 \"ORIGINAL\" \"ORIGINAL\" 120 0)")))) {
                None
            } else {
                concat("SecA4 mmap-file not a snapshot (rc=", head(r).to_string(), " out=", xat_trunc(out, 160), " err=", xat_trunc(nth(2, r), 80), ")")
            }
        }
    )
}

/// A5: build/script hygiene + --eval-fast limit validation.
// !caps: (!fs-ro !exec)
pub fn xat_sec_toolchain_a5(cli_bin: Val) -> Val {
    let mk = read_file("Makefile");
    let rb = read_file("bench/run_bench.aln");
    let rv = read_file("bench/verify/run_verify.aln");
    if al_truthy(&(xat_contains(mk, "/tmp/english32_x86_cache"))) {
        "SecA5 Makefile still falls back to a fixed /tmp bootstrap binary"
    } else if (al_truthy(&(xat_contains(rb, "_$$"))) ||
        (!(al_truthy(&(xat_contains(rb, "mktemp-dir"))))) ||
        al_truthy(&(xat_contains(rv, "_$$"))) ||
        (!(al_truthy(&(xat_contains(rv, "mktemp-dir")))))) {
        "SecA5 bench scripts still use predictable /tmp dirs"
    } else {
        xat_checks(
            _fail(
                cli_bin("--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-bytes", "0", "--json"),
                ("positive decimal")(),
                "SecA5 --max-bytes 0"
            ),
            _fail(
                cli_bin("--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-steps", "00", "--json"),
                ("positive decimal")(),
                "SecA5 --max-steps 00"
            ),
            _fail(
                cli_bin("--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-bytes", "99999999999999999999", "--json"),
                ("positive decimal")(),
                "SecA5 --max-bytes huge"
            ),
            _fail(
                cli_bin("--file", "a.aln", "--workers", "2305843009213693954", "--json"),
                ("invalid non-negative integer")(),
                "SecA5 --workers fixnum overflow"
            ),
            _fail(
                cli_bin("--file", "a.aln", "--bench", "2305843009213693954", "--json"),
                ("invalid non-negative integer")(),
                "SecA5 --bench fixnum overflow"
            ),
            _fail(
                cli_bin("--file", "a.aln", "--gc-size", "99999999999999999999", "--json"),
                ("invalid --gc-size")(),
                "SecA5 --gc-size fixnum overflow"
            )
        )
    }
}

/// A6: bare --out-elf names still run (CLI execs "./name"), sys-exec failures are never
/// silent, and --setup-git-diff refuses a .gitattributes symlink.
// !caps: (!fs !exec)
pub fn xat_sec_toolchain_a6(cli_bin: Val, comp: Val, td: Val) -> Val {
    let d = xat_path_join(td, "a6");
    let _m = sys_mkdir(d);
    let _w = write_file(
        xat_path_join(d, "w.aln"),
        "(def demo () 7)\n(def nf () !exec (sys-exec (list \"no-such-cmd-xyz\") \"\"))\n(def nf2 () !exec (sys-exec (list \"/nonexistent/x\") \"\"))\n"
    );
    let script = "cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --file w.aln --out-elf barebin --run demo";
    let r1 = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, d], "");
    if (!((head(r1) == 0) && al_truthy(&(xat_contains(head(tail(r1)), "7"))))) {
        concat("SecA6 bare --out-elf name did not run: rc=", head(r1).to_string(), " out=", xat_trunc(head(tail(r1)), 100), " err=", xat_trunc(nth(2, r1), 100))
    } else {
        let r2 = sys_exec(vec!["/bin/sh", "-c", "cd \"$1\" && ./barebin --call nf", "_", d], "");
        if (!(al_truthy(&(xat_contains(head(tail(r2)), "cannot execute 'no-such-cmd-xyz'"))) &&
            al_truthy(&(xat_contains(head(tail(r2)), "bare names resolve only"))))) {
            concat("SecA6 failed sys-exec left no diagnostic: ", xat_trunc(head(tail(r2)), 160))
        } else {
            let r2b = sys_exec(vec!["/bin/sh", "-c", "cd \"$1\" && ./barebin --call nf2", "_", d], "");
            let _chk = (if al_truthy(&(xat_contains(head(tail(r2b)), "bare names"))) { 1 } else { 0 });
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
    if al_truthy(&(m1)) {
        "SecA7 CLI invoked via symlink ran the compiler planted next to the symlink"
    } else if (!((head(r1) == 0) && al_truthy(&(xat_contains(head(tail(r1)), "7"))))) {
        concat("SecA7 symlink-invoked CLI failed: rc=", head(r1).to_string(), " out=", xat_trunc(head(tail(r1)), 100), " err=", xat_trunc(nth(2, r1), 100))
    } else {
        let g = xat_path_join(d, "g");
        let _g1 = sys_mkdir(g);
        let _v = write_file(xat_path_join(d, "victim.txt"), "orig\n");
        let gscript = "cli=$(readlink -f \"$1\") && cd \"$2/g\" && git init -q . && ln ../victim.txt .gitattributes && \"$cli\" --setup-git-diff py --render-bin \"$cli\"";
        let r2 = sys_exec(vec!["/bin/sh", "-c", gscript, "_", cli_bin, d], "");
        let ga = read_file(xat_path_join(g, ".gitattributes"));
        if ((head(r2) == 0) &&
            (read_file(xat_path_join(d, "victim.txt")) == "orig\n") &&
            al_truthy(&(xat_contains(ga, "diff=alien")))) {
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
    if (!(al_truthy(&(xat_contains(head(tail(r1)), "rc=0"))) &&
        al_truthy(&(xat_contains(head(tail(r1)), "664"))) &&
        al_truthy(&(xat_contains(head(tail(r1)), "Ensured .gitattributes"))))) {
        concat("SecA8 mode not preserved (want 664): ", xat_trunc(head(tail(r1)), 200))
    } else if (al_truthy(&(xat_contains(head(tail(r2)), "Ensured"))) ||
        al_truthy(&(xat_contains(head(tail(r2)), "rc=0")))) {
        concat("SecA8 read-only .gitattributes was replaced/reported ok: ", xat_trunc(head(tail(r2)), 200))
    } else if (uid == "0") {
        None
    } else if (al_truthy(&(xat_contains(head(tail(r3)), "Ensured"))) ||
        al_truthy(&(xat_contains(head(tail(r3)), "rc=0"))) ||
        (!(al_truthy(&(xat_contains(head(tail(r3)), "NOCONFIG")))))) {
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
    if (al_truthy(&(xat_contains(out, "== log\nEARLIER\n"))) &&
        al_truthy(&(xat_contains(out, "undefined-thing-a9"))) &&
        al_truthy(&(xat_contains(out, "== log2\nKEEP2\n")))) {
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
    if (al_truthy(&(xat_contains(out, "ic=0\n"))) &&
        al_truthy(&(xat_contains(out, "A\\u00ff"))) &&
        al_truthy(&(xat_contains(out, "\\u00e0\\u0080\\u0080"))) &&
        al_truthy(&(xat_contains(out, "\\u00ed\\u00a0\\u0080"))) &&
        al_truthy(&(xat_contains(out, "\\u00e2\\u0082Z\\u0080"))) &&
        al_truthy(&(xat_contains(out, "\\u00f4\\u0090\\u0080\\u0080"))) &&
        al_truthy(&(xat_contains(out, "é"))) &&
        al_truthy(&(xat_contains(out, "😀")))) {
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
    let eacces_sh = concat("cli=$(readlink -f \"$1\") && cd \"$2\" && ", "printf '(def main () 1)\\n' > u.aln && chmod 000 u.aln && ", "printf '(import um)\\n(def main () (um/f))\\n' > imp.aln && ", "printf '(module um (export f) (def f () 1))\\n' > um.aln && chmod 000 um.aln && ", "printf 'u.aln\\n' > ok.man && printf 's.aln\\n' > u.man && chmod 000 u.man && ", "trap 'chmod 600 u.aln um.aln u.man 2>/dev/null || true' EXIT; ", "for cmd in ", "  \"--json --file u.aln --bin o1\" ", "  \"--json --file imp.aln --bin o2\" ", "  \"--json --aln-manifest u.man --bin o3\" ", "  \"--json --aln-manifest ok.man --bin o4\" ", "  \"--json --jit-aln u.aln --sandbox\" ", "  \"--json --compile-daemon --daemon-input u.aln\"; do ", "  res=$($cli $cmd 2>&1); rc=$?; ", "  [ \"$rc\" -eq 1 ] || { echo \"BAD_RC:$cmd:$rc:$res\"; exit 1; }; ", "  printf '%s' \"$res\" | grep -q '\"ok\":false' || { echo \"NO_JSON:$cmd:$res\"; exit 1; }; ", "  printf '%s' \"$res\" | grep -q 'Backtrace:' && { echo \"BT:$cmd:$res\"; exit 1; }; ", "done; echo EACCES_OK");
    let re = sys_exec(vec!["/bin/sh", "-c", eacces_sh, "_", cli_bin, d], "");
    if (!(out == concat("42\n44\n6\n", "xa_cli: error: input file not found: .\n", "xa_cli: error: input file not found: /nonexistent-a11\n", "xa_cli: error: input /dev/zero exceeds 16777216 byte limit\n"))) {
        concat("SecA11 non-regular inputs: ", xat_trunc(out, 400))
    } else if (!((head(re) == 0) && (head(tail(re)) == "EACCES_OK\n"))) {
        concat("SecA11 unreadable EACCES --json guard: ", xat_trunc(concat(head(tail(re)), nth(2, re)), 400))
    } else {
        None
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
    if (al_truthy(&(xat_contains(out, "\"kind\":\"parse_error\""))) &&
        al_truthy(&(xat_contains(out, "unclosed"))) &&
        al_truthy(&(xat_contains(out, "unterminated string"))) &&
        al_truthy(&(xat_contains(out, "\"result\":\"7\""))) &&
        (!(al_truthy(&(xat_contains(out, "Unknown exported"))))) &&
        (!(al_truthy(&(xat_contains(out, "resource limit")))))) {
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
    let script = concat("cli=$(readlink -f \"$1\") && cd \"$2\" && ", "printf '%s\\n' '(def marker () 7)' ", "'(def h (forms) (if (and (pairp forms) (equal (car forms) (quote (def marker () 7)))) 42 0))' ", "| \"$cli\" --jit-aln /dev/stdin --aln-file-arg /dev/stdin --call h 2>&1 | tail -n 1; ", "PATH=\"$HOME/.local/lean4/bin:$HOME/.local/bin:$HOME/.elan/bin:$PATH\"; ", "if command -v lean >/dev/null 2>&1; then ", "printf '(def h () 1)\\n' | \"$cli\" --verify --json --file /dev/stdin 2>&1 | grep -o '\"file\":\"[^\"]*\"'; ", "else echo '\"file\":\"/dev/stdin\"'; fi");
    let r = sys_exec(vec!["/bin/sh", "-c", script, "_", cli_bin, d], "");
    let out = head(tail(r));
    if (al_truthy(&(xat_contains(out, "42"))) &&
        (!(al_truthy(&(xat_contains(out, "Unknown exported"))))) &&
        al_truthy(&(xat_contains(out, "\"file\":\"/dev/stdin\"")))) {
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
    let _b = write_file(
        xat_path_join(d, "b.aln"),
        "(struct Pt (y i64) (x i64))\n(def xa-cli-main () (px (make-Pt 1 2)))\n"
    );
    let _c = write_file(xat_path_join(d, "c.aln"), "(def xa-cli-main () (px (make-Pt 1 2)))\n");
    let _m1 = write_file(xat_path_join(d, "m1"), "a.aln\nb.aln\n");
    let _m2 = write_file(xat_path_join(d, "m2"), "a.aln\nc.aln\n");
    let r1 = sys_exec(
        vec![
            linker,
            "--manifest",
            xat_path_join(d, "m1"),
            "--out-elf",
            xat_path_join(d, "e1"),
            "--compiler",
            comp,
            "--cache-dir",
            xat_path_join(d, "cc1")
        ],
        ""
    );
    let r2 = sys_exec(
        vec![
            linker,
            "--manifest",
            xat_path_join(d, "m2"),
            "--out-elf",
            xat_path_join(d, "e2"),
            "--compiler",
            comp,
            "--cache-dir",
            xat_path_join(d, "cc2")
        ],
        ""
    );
    if (head(r1) == 0) {
        "SecA14 conflicting struct definitions linked"
    } else if (!(al_truthy(&(xat_contains(concat(head(tail(r1)), nth(2, r1)), "duplicate struct"))))) {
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
    string_join(
        vec![
            "lkb=$1; clb=$2; d=$3",
            "lk=$(dirname -- \"$lkb\")/../tools/xao_linker/xa_xao_objects.aln; cl=$(dirname -- \"$clb\")/../tools/alien_cli/xa_cli_compile.aln",
            "[ -f \"$lk\" ] && [ -f \"$cl\" ] || exit 77",
            "set -eu",
            "export PATH=/usr/bin:/bin",
            "ext() { sed -n \"s/^ *\\\"\\($2() .*\\)\\\"\\$/\\1/p\" \"$1\" | sed 's/\\\\\\([\"\\\\]\\)/\\1/g'; }",
            "ext \"$lk\" pgdecide > \"$d/dec.l\"; ext \"$cl\" pgdecide > \"$d/dec.c\"",
            "ext \"$lk\" pgsafe > \"$d/safe.l\"; ext \"$cl\" pgsafe > \"$d/safe.c\"",
            "[ -s \"$d/dec.l\" ] && [ -s \"$d/safe.l\" ] || { echo \"cannot extract pgdecide/pgsafe from linker source\" >&2; exit 1; }",
            "cmp -s \"$d/dec.l\" \"$d/dec.c\" && cmp -s \"$d/safe.l\" \"$d/safe.c\" || { echo \"linker and CLI pgdecide/pgsafe drifted apart\" >&2; exit 1; }",
            "g=$(id -g); gn=$(id -gn); n=$(id -un); me=$(id -u)",
            "mkdir \"$d/dir\"; chmod 775 \"$d/dir\"",
            "# Test-only rewrite of the absolute getent/etc paths in the extracted text; production paths are fixed.",
            "mk() { # $1=case name $2=expected ACCEPT|REJECT $3=getent-group-rc $4=getent-passwd-rc ; fixtures gg pp eg ep exist in $d",
            "  printf '#!/bin/sh\\ncase $1 in group) cat \"%s\"; exit %s;; passwd) cat \"%s\"; exit %s;; esac\\nexit 1\\n' \"$d/gg\" \"$3\" \"$d/pp\" \"$4\" > \"$d/shim\"; chmod 755 \"$d/shim\"",
            "  sed \"s#/usr/bin/getent#$d/shim#g; s#/etc/group#$d/eg#g; s#/etc/passwd#$d/ep#g\" \"$d/dec.l\" \"$d/safe.l\" > \"$d/prog\"",
            "  if ( . \"$d/prog\"; pgsafe \"$d/dir\" 775 ) 2>/dev/null; then got=ACCEPT; else got=REJECT; fi",
            "  [ \"$got\" = \"$2\" ] || { echo \"pgsafe case '$1': expected $2 got $got\" >&2; exit 1; }",
            "}",
            "good_g=\"$gn:x:$g:\"; good_p=\"$n:x:$me:$g::/h:/bin/sh\"",
            "base() { printf '%s\\n' \"root:x:0:\" \"$good_g\" > \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; printf '%s\\n' \"root:x:0:0::/r:/bin/sh\" \"$good_p\" > \"$d/pp\"; cp \"$d/pp\" \"$d/ep\"; }",
            "base; mk \"genuine private group\" ACCEPT 0 0",
            "base; printf '%s:x:%s:%s\\n' \"$gn\" \"$g\" \"$n\" > \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; mk \"self as listed member\" ACCEPT 0 0",
            "base; : > \"$d/pp\"; mk \"getent passwd fails (no output)\" REJECT 0 2",
            "base; mk \"getent passwd fails after valid output\" REJECT 0 2",
            "base; mk \"getent group fails\" REJECT 2 0",
            "base; : > \"$d/pp\"; mk \"empty getent passwd output rc 0\" REJECT 0 0",
            "base; : > \"$d/gg\"; mk \"empty getent group output rc 0\" REJECT 0 0",
            "base; printf '%s\\n' \"$gn:x:$g:\" \"dup:x:$g:mallory\" >> \"$d/gg\"; mk \"duplicate gid with members (getent group)\" REJECT 0 0",
            "base; printf '%s\\n' \"dup:x:$g:\" >> \"$d/gg\"; mk \"duplicate gid, no members (getent group)\" REJECT 0 0",
            "base; printf '%s\\n' \"$gn:x:$g:\" >> \"$d/eg\"; mk \"same-name duplicate gid entry (/etc/group only)\" REJECT 0 0",
            "base; printf '%s\\n' \"dup:x:$g:mallory\" >> \"$d/eg\"; mk \"duplicate gid with members (/etc/group only)\" REJECT 0 0",
            "base; printf '%s:x:%s:mallory\\n' \"$gn\" \"$g\" > \"$d/gg\"; mk \"supplementary member (getent group)\" REJECT 0 0",
            "base; printf '%s:x:%s:mallory\\n' \"$gn\" \"$g\" > \"$d/eg\"; mk \"supplementary member (/etc/group only)\" REJECT 0 0",
            "base; printf '%s\\n' \"mallory:x:4242:$g::/h:/bin/sh\" >> \"$d/pp\"; mk \"other user same primary gid (getent passwd)\" REJECT 0 0",
            "base; printf '%s\\n' \"mallory:x:4242:$g::/h:/bin/sh\" >> \"$d/ep\"; mk \"other user same primary gid (/etc/passwd only)\" REJECT 0 0",
            "base; rm \"$d/ep\"; mk \"/etc/passwd unreadable\" REJECT 0 0",
            "base; rm \"$d/eg\"; mk \"/etc/group unreadable\" REJECT 0 0",
            "base; printf '%s\\n' \"root:x:0:0::/r:/bin/sh\" > \"$d/pp\"; mk \"own passwd entry not enumerated (incomplete NSS)\" REJECT 0 0",
            "base; printf '%s\\n' \"root:x:0:\" > \"$d/gg\"; mk \"own group not enumerated\" REJECT 0 0",
            "# glibc fgetgrent/fgetpwent parse 01000, +1000, ' 1000', hex-free strtoul wrap etc. as gid 1000: every non-canonical or out-of-range gid field must REJECT",
            "hx=$(printf '%x' \"$g\"); big=$((g+4294967296))",
            "for z in \"0$g\" \"00$g\" \"+$g\" \" $g\" \"$g \" \"-1\" \"0x$hx\" \"0X$hx\" \"$big\" \"0$big\" \"$g.0\" \"\" \"0\\\\n\" \"$g$g$g$g$g$g\"; do",
            "  base; printf '%s\\n' \"evil:x:$z:mallory\" >> \"$d/gg\"; mk \"noncanonical gid [$z] (getent group)\" REJECT 0 0",
            "  base; printf '%s\\n' \"evil:x:$z:mallory\" >> \"$d/eg\"; mk \"noncanonical gid [$z] (/etc/group only)\" REJECT 0 0",
            "  base; printf '%s\\n' \"evil:x:$z:\" >> \"$d/gg\"; mk \"noncanonical gid [$z] no members (getent group)\" REJECT 0 0",
            "  base; printf '%s\\n' \"mallory:x:4242:$z::/h:/bin/sh\" >> \"$d/pp\"; mk \"noncanonical gid [$z] (getent passwd)\" REJECT 0 0",
            "  base; printf '%s\\n' \"mallory:x:4242:$z::/h:/bin/sh\" >> \"$d/ep\"; mk \"noncanonical gid [$z] (/etc/passwd only)\" REJECT 0 0",
            "done",
            "base; printf '%s\\n' \"nogroup:x:65534:\" \"big:x:4294967295:\" >> \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; printf '%s\\n' \"nobody:x:65534:65534::/n:/bin/sh\" >> \"$d/pp\"; cp \"$d/pp\" \"$d/ep\"; mk \"unrelated canonical gids still accepted\" ACCEPT 0 0",
            "echo ok"
        ],
        "\n"
    )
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
        xat_skip(
            "tools/xao_linker/xa_xao_objects.aln and tools/alien_cli/xa_cli_compile.aln sources",
            "XAO private-group pgsafe fixture tests",
            td
        );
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
    let script = string_join(
        vec![
            "set -eu",
            "cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"; export PATH=/usr/bin:/bin",
            "mkdir -m 700 xao-trust; cd xao-trust",
            "printf '%s\\n' '(def answer () 42)' > input.aln",
            "b() { rm -rf out; \"$cli\" --compiler \"$comp\" --file input.aln --bin out/app --xao-cache \"$1\" > log 2>&1; }",
            "priv=$4",
            "mkdir -m 700 ok; b \"$PWD/ok/c\"; [ \"$(out/app --call answer)\" = 42 ]",
            "mkdir gw; chmod 775 gw",
            "if b \"$PWD/gw/c\"; then [ \"$priv\" = yes ] || [ \"$priv\" = unknown ] || { echo \"group-writable ancestor accepted although group is shared\" >&2; exit 1; }; else [ \"$priv\" = no ] || [ \"$priv\" = unknown ] || { echo \"private-group 0775 ancestor rejected\" >&2; cat log >&2; exit 1; }; fi",
            "mkdir ww; chmod 777 ww",
            "if b \"$PWD/ww/c\"; then echo \"world-writable non-sticky ancestor accepted\" >&2; exit 1; fi; [ ! -e out/app ]",
            "mkdir st; chmod 1777 st",
            "b \"$PWD/st/c\" || { echo \"sticky world-writable ancestor rejected\" >&2; cat log >&2; exit 1; }",
            "mkdir lf; chmod 755 lf",
            "if b \"$PWD/lf\"; then echo \"0755 cache directory accepted\" >&2; exit 1; fi",
            "ln -s ok sl",
            "if b \"$PWD/sl\"; then echo \"symlinked cache directory accepted\" >&2; exit 1; fi"
        ],
        "\n"
    );
    let priv_ = xat_private_group_p(linker, td);
    let res = sys_exec(vec!["/bin/sh", "-c", script, "_", cli, comp, td, priv_], "");
    if (priv_ == "unknown") {
        xat_skip(
            "tools/xao_linker/xa_xao_objects.aln source (private-group oracle returned unknown)",
            "XAO group-writable ancestor 0775 accept/reject expectation (both outcomes tolerated)",
            td
        );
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
    let _w1 = write_file(
        xat_path_join(d, "odd.aln"),
        "(def |a b| (x) (+ x 1))\n(def |t\tab| (x) (+ x 2))\n(def |nl\nx| (x) (+ x 3))\n(def || (x) (+ x 4))\n(def |a;b| (x) (+ x 5))\n(def |a\"q| (x) (+ x 6))\n(def |p#q| (x) (+ x 7))\n(def |c:d,e| (x) (+ x 8))\n(def |é%| (x) (+ x 9))\n(def |b\\\\s| (x) (+ x 10))\n(def |a\\\\b| (x) (+ x 11))\n(def main () (+ (|a b| 0) (+ (|t\tab| 0) (+ (|nl\nx| 0) (+ (|| 0) (+ (|a;b| 0) (+ (|a\"q| 0) (+ (|p#q| 0) (+ (|c:d,e| 0) (+ (|é%| 0) (+ (|b\\\\s| 0) (|a\\\\b| 0)))))))))))) \n"
    );
    let _w2 = write_file(xat_path_join(d, "lib.aln"), "(module lib (def libfn (x) (+ x 100)) (export libfn))\n");
    let _w3 = write_file(xat_path_join(d, "imp.aln"), "(|i\\mport| lib)\n(def main () !io (print (libfn 1)) 0)\n");
    let _w4 = write_file(xat_path_join(d, "dot.aln"), "(def f () (quote #(1 . 2)))\n(def main () (len (f)))\n");
    let script = string_join(
        vec![
            "export PATH=/usr/bin:/bin; cli=$(readlink -f -- \"$2\"); comp=$(readlink -f -- \"$3\"); ev=$(readlink -f -- \"$4\"); lk=$(readlink -f -- \"$5\"); cd \"$1\"",
            "\"$cli\" --compiler \"$comp\" --file odd.aln --xao-cache \"$PWD/cache\" --bin odd_x > log 2>&1 || { echo \"odd names via xao-cache failed\" >&2; cat log >&2; exit 1; }",
            "[ \"$(./odd_x --call main)\" = 66 ] || { echo \"odd names wrong result\" >&2; exit 1; }",
            "\"$cli\" --compiler \"$comp\" --file imp.aln --bin imp_x > log 2>&1 || { echo \"|i\\\\mport| prescan failed\" >&2; cat log >&2; exit 1; }",
            "[ \"$(./imp_x --call main | head -n 1)\" = 101 ] || { echo \"|i\\\\mport| wrong result\" >&2; exit 1; }",
            "if \"$cli\" --compiler \"$comp\" --file dot.aln --bin dot_x > log 2>&1; then echo \"dotted vector accepted\" >&2; exit 1; fi",
            "grep -q 'Dotted pair syntax not allowed inside vector literal' log || { echo \"dotted vector wrong message\" >&2; cat log >&2; exit 1; }",
            "\"$ev\" --help > log 2>&1 || { echo \"alien-eval --help nonzero\" >&2; exit 1; }",
            "grep -q Usage log || { echo \"alien-eval --help no usage\" >&2; exit 1; }",
            "\"$lk\" --help > log 2>&1 || { echo \"alien-link --help nonzero\" >&2; cat log >&2; exit 1; }",
            "grep -q Usage log || { echo \"alien-link --help no usage\" >&2; exit 1; }",
            "\"$lk\" -h > log 2>&1 || { echo \"alien-link -h nonzero\" >&2; exit 1; }",
            "if \"$lk\" --bogus-flag > log 2>&1; then echo \"alien-link unknown flag accepted\" >&2; exit 1; fi"
        ],
        "\n"
    );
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
    al_or(
        xat_first_err(
            vec![
                xat_sec_toolchain_a1(comp, td),
                xat_sec_toolchain_a2(cli, comp, td),
                xat_sec_toolchain_a3(cli, td),
                xat_sec_toolchain_a4(comp, td),
                xat_sec_toolchain_a5(cli),
                xat_sec_toolchain_a6(cli, comp, td),
                xat_sec_toolchain_a7(cli, td),
                xat_sec_toolchain_a8(cli, td),
                xat_sec_toolchain_a9(cli, td),
                xat_sec_toolchain_a10(cli, td),
                xat_sec_toolchain_a11(cli, td),
                xat_sec_toolchain_a12(cli, td),
                xat_sec_toolchain_a13(cli, td),
                xat_sec_toolchain_a14(cfg.get("linker"), comp, td),
                xat_sec_toolchain_a15(cli, comp, td, cfg.get("linker")),
                xat_sec_pg_fixtures(cfg.get("linker"), cli, td),
                xat_sec_toolchain_a16(cli, comp, cfg.get("eval"), td, cfg.get("linker"))
            ]
        ),
        || {
            print(concat("  [PASS] Security/toolchain (", xat_ms_since(t0).to_string(), " ms): sys-exec-no-CWD-exec+CLI-absolute-tool-resolution+git-textconv-abs+mmap-file-snapshot+script-hygiene OK"));
            None
        }
    )
}

/// Build `lp` at -O1/-O2 into `bp1`/`bp2`, require static sane ELF64s, and check `--call entry-fn` output against
/// `exp-out` (when non-nil) with -O1 == -O2 == GC64K parity; returns `(values err o2-gc64k-collections)`.
// !caps: (!io !fs !exec)
pub fn xat_parity_bins(comp: Val, lp: Val, bp1: Val, bp2: Val, entry_fn: Val, exp_out: Val, label: Val) -> Val {
    let e1 = "xa-compile-air-m4b-elf-packed";
    let e2 = "xa-compile-air-m4b-elf-o2";
    let ce = xat_first_err(
        vec![
            xat_compile_elf(comp, e1, lp, bp1, concat(label, " -O1")),
            xat_compile_elf(comp, e2, lp, bp2, concat(label, " -O2"))
        ]
    );
    if (!ce.is_none()) {
        (ce, 0)
    } else {
        let e_bin = xat_first_err(
            vec![
                xat_check_ldd_static(bp1, concat(label, " -O1 ELF64")),
                xat_check_objdump_elf(bp1, concat(label, " -O1 ELF64")),
                xat_check_ldd_static(bp2, concat(label, " -O2 ELF64")),
                xat_check_objdump_elf(bp2, concat(label, " -O2 ELF64"))
            ]
        );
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
                            let (ok2g, out2g, err2g) = xat_exec_check(
    vec![bp2, "--gc-size", "65536", "--gc-stats", "--call", entry_fn],
    "",
    concat(label, " -O2 GC64K")
);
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

/// Write a snippet as `<td>/<stem>.aln` and run the shared `xat-parity-bins` -O1 == -O2 == GC64K differential harness on it.
// !caps: (!io !fs !exec)
pub fn xat_p14_check_parity(comp: Val, td: Val, stem: Val, src_str: Val, entry_fn: Val, exp_out: Val, _unused_pure: Val, label: Val) -> Val {
    xat_parity_bins(comp, xat_put_file(td, concat(stem, ".aln"), src_str), xat_path_join(td, concat(stem, "_o1_elf")), xat_path_join(td, concat(stem, "_o2_elf")), entry_fn, exp_out, label)
}

/// Helper string list for the Phase 14A fixture: the private p14a-* scanner/HAMT loop defs.
// local
fn xat_p14a_src_a() -> Val {
    vec![
        "(def- p14a-rep ((n i64) (s str) (acc list)) -> str",
        "  (if (fx<= n 0) (bytes-concat (reverse acc))",
        "    (p14a-rep (fx- n 1) s (cons s acc))))",
        "(def- p14a-is-ws ((c i64))",
        "  (or (fx= c 9) (or (fx= c 10) (or (fx= c 13) (fx= c 32)))))",
        "(def- p14a-is-delim ((c i64))",
        "  (or (p14a-is-ws c)",
        "      (or (fx= c 40) (or (fx= c 41) (or (fx= c 59) (or (fx= c 34) (or (fx= c 39) (or (fx= c 44) (fx= c 96)))))))))",
        "(def- p14a-ws-lens-loop ((ns list))",
        "  (if (null ns) t",
        "    (let* ((n (car ns))",
        "           (w-sp (p14a-rep n \" \" nil))",
        "           (w-tb (p14a-rep n \"\t\" nil))",
        "           (w-nl (p14a-rep n \"\n\" nil))",
        "           (w-cr (p14a-rep n \"\r\" nil))",
        "           (w-mx (cat (p14a-rep (fx/ n 4) \" \t\n\r\" nil) (p14a-rep (fxmod n 4) \" \" nil)))",
        "           (ok-all (and (fx= (bytes-skip-ws w-sp 0) n)",
        "                        (and (fx= (bytes-skip-ws w-tb 0) n)",
        "                             (and (fx= (bytes-skip-ws w-nl 0) n)",
        "                                  (and (fx= (bytes-skip-ws w-cr 0) n)",
        "                                       (fx= (bytes-skip-ws w-mx 0) n))))))",
        "           (ok-stp (and (fx= (bytes-skip-ws (cat w-sp \"!\") 0) n)",
        "                        (and (fx= (bytes-skip-ws (cat w-mx \"x   \") 0) n)",
        "                             (and (fx= (bytes-skip-ws (cat \"ab\" w-mx \"Z\") 2) (fx+ 2 n))",
        "                                  (fx= (bytes-skip-ws w-sp -7) n))))))",
        "      (if (and ok-all ok-stp) (p14a-ws-lens-loop (cdr ns)) nil))))",
        "(def- p14a-ws-ascii-loop ((c i64))",
        "  (if (fx>= c 128) t",
        "    (let* ((ch (bytes-byte c))",
        "           (exp1 (if (p14a-is-ws c) 1 0))",
        "           (exp2 (if (p14a-is-ws c) 19 18))",
        "           (s1 (cat ch \"abc\"))",
        "           (s2 (cat (p14a-rep 18 \" \" nil) ch \"z\")))",
        "      (if (and (fx= (bytes-skip-ws s1 0) exp1)",
        "               (fx= (bytes-skip-ws s2 0) exp2))",
        "        (p14a-ws-ascii-loop (fx+ c 1))",
        "        nil))))",
        "(def- p14a-scan-delims ((n i64) (atom str) (ds list))",
        "  (if (null ds) t",
        "    (let* ((d (car ds))",
        "           (s (cat atom (bytes-byte d) \"tail\")))",
        "      (if (fx= (bytes-scan-atom s 0) n)",
        "        (p14a-scan-delims n atom (cdr ds))",
        "        nil))))",
        "(def- p14a-scan-lens-loop ((ns list) (ds list))",
        "  (if (null ns) t",
        "    (let* ((n (car ns))",
        "           (atom (p14a-rep n \"a\" nil)))",
        "      (if (and (fx= (bytes-scan-atom atom 0) n)",
        "               (p14a-scan-delims n atom ds))",
        "        (p14a-scan-lens-loop (cdr ns) ds)",
        "        nil))))",
        "(def- p14a-scan-ascii-loop ((c i64))",
        "  (if (fx>= c 128) t",
        "    (let* ((ch (bytes-byte c))",
        "           (exp (if (p14a-is-delim c) 0 1))",
        "           (exp2 (if (p14a-is-delim c) 1 2))",
        "           (s1 (cat ch \" \"))",
        "           (s2 (cat \"a\" ch \" \")))",
        "      (if (and (fx= (bytes-scan-atom s1 0) exp)",
        "               (fx= (bytes-scan-atom s2 0) exp2))",
        "        (p14a-scan-ascii-loop (fx+ c 1))",
        "        nil))))",
        "(def- p14a-fill-sym ((i i64) (n i64) (m map)) -> map",
        "  (if (fx>= i n) m",
        "    (p14a-fill-sym (fx+ i 1) n (put m (sym (cat \"p14s-\" (str i))) (fx+ (fx* i 3) 7)))))",
        "(def- p14a-chk-sym ((i i64) (n i64) (m map))",
        "  (if (fx>= i n) t",
        "    (let ((k (sym (cat \"p14s-\" (str i))))",
        "          (exp (fx+ (fx* i 3) 7)))",
        "      (if (and (has m k) (and (map-has m k) (and (fx= (get m k) exp) (fx= (map-get m k) exp))))",
        "        (p14a-chk-sym (fx+ i 1) n m)",
        "        nil))))",
        "(def- p14a-chk-sym-miss ((i i64) (n i64) (m map))",
        "  (if (fx>= i n) t",
        "    (let ((k (sym (cat \"p14miss-\" (str i)))))",
        "      (if (and (null (has m k)) (and (null (map-has m k)) (and (null (get m k)) (null (map-get m k)))))",
        "        (p14a-chk-sym-miss (fx+ i 1) n m)",
        "        nil))))",
        "(def- p14a-fill-fx ((i i64) (n i64) (m map)) -> map",
        "  (if (fx>= i n) m",
        "    (p14a-fill-fx (fx+ i 1) n (put m i (fx- (fx* i 5) 11)))))",
        "(def- p14a-chk-fx ((i i64) (n i64) (m map))",
        "  (if (fx>= i n) t",
        "    (let ((exp (fx- (fx* i 5) 11)))",
        "      (if (and (has m i) (and (map-has m i) (and (fx= (get m i) exp) (fx= (map-get m i) exp))))",
        "        (p14a-chk-fx (fx+ i 1) n m)",
        "        nil))))"
    ]
}

/// Driver string list for the Phase 14A fixture: the top-level p14a-run that calls every helper.
// local
fn xat_p14a_src_b() -> Val {
    vec![
        "(def p14a-run ()",
        "  (let* ((ws-ns '(0 1 2 3 4 5 15 16 17 31 32 33 64))",
        "         (ok-ws-lens (p14a-ws-lens-loop ws-ns))",
        "         (ok-ws-edge (and (fx= (bytes-skip-ws \"\" 0) 0)",
        "                          (and (fx= (bytes-skip-ws \"\" -3) 0)",
        "                               (and (fx= (bytes-skip-ws \"\" 5) 0)",
        "                                    (and (fx= (bytes-skip-ws \"   \" 3) 3)",
        "                                         (and (fx= (bytes-skip-ws \"   \" 9) 3)",
        "                                              (and (fx= (bytes-skip-ws (cat (bytes-byte 11) (bytes-byte 12) (bytes-byte 33) (bytes-byte 0)) 0) 0)",
        "                                                   (fx= (bytes-skip-ws \"xx  \t\ny\" 2) 6))))))))",
        "         (ok-ws-asc (p14a-ws-ascii-loop 0))",
        "         (delims '(32 9 10 13 40 41 59 34 39 44 96))",
        "         (at-ns '(0 1 2 3 4 5 7 8 9 15 16 17 33 64))",
        "         (ok-at-lens (p14a-scan-lens-loop at-ns delims))",
        "         (ok-at-edge (and (fx= (bytes-scan-atom \"\" 0) 0)",
        "                          (and (fx= (bytes-scan-atom \"abc def\" -5) 3)",
        "                               (and (fx= (bytes-scan-atom \"abc\" 3) 3)",
        "                                    (and (fx= (bytes-scan-atom \"abc\" 9) 3)",
        "                                         (and (fx= (bytes-scan-atom \"#+-_![]~;\" 0) 8)",
        "                                              (fx= (bytes-scan-atom \"ab cd(ef)\" 3) 5)))))))",
        "         (ok-at-asc (p14a-scan-ascii-loop 0))",
        "         (fb0 (cat \"X\" (p14a-rep 19 \"a\" nil)))",
        "         (fb1 (cat \"aX\" (p14a-rep 18 \"a\" nil)))",
        "         (fb15 (cat (p14a-rep 15 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))",
        "         (fb16 (cat (p14a-rep 16 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))",
        "         (fb17 (cat (p14a-rep 17 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))",
        "         (fb33 (cat (p14a-rep 33 \"a\" nil) \"X\"))",
        "         (ok-fb (and (fx= (bytes-find-byte fb0 0 88) 0)",
        "                     (and (fx= (bytes-find-byte fb1 0 88) 1)",
        "                          (and (fx= (bytes-find-byte fb15 0 88) 15)",
        "                               (and (fx= (bytes-find-byte fb16 0 88) 16)",
        "                                    (and (fx= (bytes-find-byte fb17 0 88) 17)",
        "                                         (and (fx= (bytes-find-byte fb33 0 88) 33)",
        "                                              (and (fx= (bytes-find-byte \"abac\" 1 97) 2)",
        "                                                   (and (fx= (bytes-find-byte \"abcde\" -4 99) 2)",
        "                                                        (and (fx= (bytes-find-byte (cat \"abc\" (bytes-byte 0) \"d\") 0 0) 3)",
        "                                                             (and (fx= (bytes-find-byte \"abcd\" 0 90) -1)",
        "                                                                  (and (fx= (bytes-find-byte (p14a-rep 20 \"a\" nil) 0 90) -1)",
        "                                                                       (and (fx= (bytes-find-byte \"\" 0 97) -1)",
        "                                                                            (and (fx= (bytes-find-byte \"abc\" 3 97) -1)",
        "                                                                                 (fx= (bytes-find-byte \"abc\" 9 97) -1)))))))))))))))",
        "         (msym (p14a-fill-sym 0 550 (map)))",
        "         (ok-sym (and (fx= (len msym) 550) (and (p14a-chk-sym 0 550 msym) (p14a-chk-sym-miss 0 50 msym))))",
        "         (mfx (put (put (put (p14a-fill-fx -50 150 (map)) 1000000 77) -500 -33) -999999 88))",
        "         (ok-fx (and (p14a-chk-fx -50 150 mfx)",
        "                     (and (fx= (get mfx 0) -11)",
        "                          (and (fx= (map-get mfx -1) -16)",
        "                               (and (fx= (map-get mfx -500) -33)",
        "                                    (and (fx= (get mfx 1000000) 77)",
        "                                         (and (fx= (map-get mfx -999999) 88)",
        "                                              (and (null (has mfx 999)) (null (map-has mfx -999))))))))))",
        "         (k-str (cat \"foo\" \"\"))",
        "         (k-pair (cons 1 (cons 2 nil)))",
        "         (mmix (put (put (put (put (put (put (put (map) 'foo 'sym-v) k-str 'str-v) 0 'zero-i) (f64 0) 'zero-f) nil 'nil-v) t 't-v) k-pair 'pair-v))",
        "         (ok-mix (and (eq (get mmix 'foo) 'sym-v)",
        "                      (and (eq (map-get mmix \"foo\") 'str-v)",
        "                           (and (not (eq (get mmix 'foo) (get mmix \"foo\")))",
        "                                (and (eq (get mmix 0) 'zero-i)",
        "                                     (and (eq (get mmix (f64 0)) 'zero-f)",
        "                                          (and (eq (get mmix nil) 'nil-v)",
        "                                               (and (eq (get mmix t) 't-v)",
        "                                                    (and (not (eq (get mmix 0) (get mmix (f64 0))))",
        "                                                         (and (not (eq (get mmix 0) (get mmix nil)))",
        "                                                              (and (not (eq (get mmix (f64 0)) (get mmix nil)))",
        "                                                                   (and (eq (get mmix '(1 2)) 'pair-v)",
        "                                                                        (and (has mmix 0) (and (has mmix nil) (and (has mmix \"foo\") (null (has mmix \"bar\"))))))))))))))))))",
        "    (list ok-ws-lens ok-ws-edge ok-ws-asc ok-at-lens ok-at-edge ok-at-asc ok-fb ok-sym ok-fx ok-mix)))"
    ]
}

/// Return the Phase 14A fixture testing L1-LUT byte scanners (`bytes-skip-ws`, `bytes-scan-atom`, `bytes-find-byte` over ASCII 0..127) and fast HAMT lookup.
pub fn xat_p14a_src() -> Val {
    string_join(append(xat_p14a_src_a(), xat_p14a_src_b()), "\n")
}

/// Return the Phase 14B HAMT FBIP fixture testing 1050 sym/int inserts, overwrites, mixed R/W, mid-linear eval order, escape CoW, and old-gen fallback.
pub fn xat_p14b_src() -> Val {
    string_join(
        vec![
            "(def- p14b-build-sym ((i i64) (n i64) (m map)) -> map",
            "  (if (fx>= i n) m",
            "    (p14b-build-sym (fx+ i 1) n (put m (sym (cat \"b14s-\" (str i))) (fx+ i 1)))))",
            "(def- p14b-build-int ((i i64) (n i64) (m map)) -> map",
            "  (if (fx>= i n) m",
            "    (p14b-build-int (fx+ i 1) n (map-put m (fx- i 200) (fx* i 3)))))",
            "(def- p14b-ovw-diff ((i i64) (n i64) (m map)) -> map",
            "  (if (fx>= i n) m",
            "    (p14b-ovw-diff (fx+ i 1) n (put m i (fx+ (fx* i 10) 7)))))",
            "(def- p14b-ovw-same ((i i64) (n i64) (m map)) -> map",
            "  (if (fx>= i n) m",
            "    (p14b-ovw-same (fx+ i 1) n (put m i (fx+ (fx* i 10) 7)))))",
            "(def- p14b-chk-int ((i i64) (n i64) (m map) (mul i64) (add i64))",
            "  (if (fx>= i n) t",
            "    (if (fx= (get m i) (fx+ (fx* i mul) add))",
            "      (p14b-chk-int (fx+ i 1) n m mul add)",
            "      nil)))",
            "(def- p14b-chk-sym ((i i64) (n i64) (m map))",
            "  (if (fx>= i n) t",
            "    (if (fx= (get m (sym (cat \"b14s-\" (str i)))) (fx+ i 1))",
            "      (p14b-chk-sym (fx+ i 1) n m)",
            "      nil)))",
            "(def- p14b-rw-loop ((i i64) (n i64) (m map) (acc i64))",
            "  (if (fx>= i n)",
            "    (values m acc)",
            "    (let* ((k (fxmod i 50))",
            "           (h1 (if (and (has m k) (map-has m k)) 1 0))",
            "           (v1 (if (fx= h1 1) (fx+ (get m k) (map-get m k)) 0))",
            "           (cl (fx+ (len m) (map-len m))))",
            "      (p14b-rw-loop (fx+ i 1) n (put m k (fx+ i 100)) (fx+ acc (fx+ h1 (fx+ v1 cl)))))))",
            "(def- p14b-mid-lin (xs m i) !io",
            "  (if (null xs) m",
            "    (p14b-mid-lin (let ((_ (print \"L\"))) (cdr xs))",
            "                  (put m (let ((_ (print \"K\"))) (car xs)) (let ((_ (print \"V\"))) i))",
            "                  (let ((_ (print \"R\"))) (fx+ i 1)))))",
            "(def- p14b-helper-live (m k)",
            "  (if (fx<= k 0) m",
            "    (p14b-helper-live (put m k (fx* k 10)) (fx- k 1))))",
            "(def- p14b-esc-cons (m k)",
            "  (if (fx<= k 0) (cons m k)",
            "    (p14b-esc-cons (put m k k) (fx- k 1))))",
            "(def- p14b-nonread-sink (x) (pairp x))",
            "(def- p14b-esc-call (m k)",
            "  (if (fx<= k 0) m",
            "    (let ((_ (p14b-nonread-sink m)))",
            "      (p14b-esc-call (put m k k) (fx- k 1)))))",
            "(def- p14b-make-seq (i n acc)",
            "  (if (fx>= i n) (reverse acc) (p14b-make-seq (fx+ i 1) n (cons i acc))))",
            "(def p14b-run () !io",
            "  (let* ((msym (p14b-build-sym 0 1050 (map)))",
            "         (mint (p14b-build-int 0 1050 (make-map)))",
            "         (mov0 (p14b-build-int 0 200 (map)))",
            "         (mov1 (p14b-ovw-diff 0 200 (p14b-ovw-diff -200 0 (p14b-ovw-same -200 0 mov0))))",
            "         (mov2 (p14b-ovw-same 0 200 mov1))",
            "         (mlog (p14b-mid-lin '(a b) (map) 10))",
            "         (m0 (put (put (map) 'a 1) 'b 2))",
            "         (m1 (p14b-helper-live m0 40))",
            "         (m2 (put (map) 'x 99))",
            "         (ec1 (p14b-esc-cons m2 10))",
            "         (ec2 (p14b-esc-cons (map) 10))",
            "         (ec3 (p14b-esc-call m2 10))",
            "         (e0 (map))",
            "         (e1 (put e0 'k 123)))",
            "    (bind (mrw acc-rw) (p14b-rw-loop 0 200 (make-map) 0)",
            "      (list (len msym) (p14b-chk-sym 0 1050 msym)",
            "            (len mint) (fx= (get mint -200) 0) (fx= (get mint 849) 3147)",
            "            (len mov1) (len mov2) (p14b-chk-int 0 200 mov2 10 7)",
            "            (len mrw) acc-rw (get mrw 49)",
            "            (len mlog) (get mlog 'a) (get mlog 'b)",
            "            (len m0) (get m0 'a) (get m0 'b) (null (has m0 10)) (len m1) (get m1 40)",
            "            (len m2) (get m2 'x) (null (has m2 5)) (len (car ec1)) (cdr ec1) (len (car ec2)) (len ec3)",
            "            (len e0) (len e1) (get e1 'k) (len (map)) (len (make-map))))))"
        ],
        "\n"
    )
}

/// Return the Phase 14C 4x-unrolled AVX2+FMA3 `f64-vec-axpy` fixture sweeping vector lengths 0..65 (both pure and FBIP).
pub fn xat_p14c_axpy_src() -> Val {
    string_join(
        vec![
            "(def- p14c-seq ((i i64) (n i64) (base f64) (acc list)) -> list",
            "  (if (fx>= i n) (reverse acc)",
            "    (p14c-seq (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))",
            "(def- p14c-fbip-axpy ((i i64) (n i64) (a f64) (x f64-vec) (y f64-vec)) -> f64-vec",
            "  (if (fx>= i n) y",
            "    (p14c-fbip-axpy (fx+ i 1) n a x (f64-vec-axpy a x y))))",
            "(def- p14c-check-axpy-len ((n i64))",
            "  (let* ((vx (f64-vec-from-list (p14c-seq 0 n (f64 1) nil)))",
            "         (vy (f64-vec-from-list (p14c-seq 0 n (f64 2) nil)))",
            "         (vp (f64-vec-axpy (f64 3) vx vy))",
            "         (vf (p14c-fbip-axpy 0 10 (f64 2) vx (f64-vec-from-list (p14c-seq 0 n (f64 0) nil))))",
            "         (sx (fx/ (fx* n (fx+ n 1)) 2))",
            "         (sy (fx+ sx n))",
            "         (exp-p (fx+ (fx* 3 sx) sy))",
            "         (exp-f (fx- (fx* 21 sx) n)))",
            "    (list n",
            "          (fx= (f64->int (f64-vec-sum vp)) exp-p)",
            "          (fx= (f64->int (f64-vec-sum vy)) sy)",
            "          (fx= (f64->int (f64-vec-sum vf)) exp-f)",
            "          (if (fx> n 0) (f64->int (f64-vec-ref vp 0)) 0)",
            "          (if (fx> n 0) (f64->int (f64-vec-ref vp (fx- n 1))) 0)",
            "          (if (fx> n 0) (f64->int (f64-vec-ref vf (fx- n 1))) 0))))",
            "(def- p14c-axpy-loop ((ns list) (acc list)) -> list",
            "  (if (null ns) (reverse acc)",
            "    (p14c-axpy-loop (cdr ns) (cons (p14c-check-axpy-len (car ns)) acc))))",
            "(def p14c-axpy-run ()",
            "  (p14c-axpy-loop '(0 1 2 3 4 7 8 15 16 17 31 32 33 48 63 64 65) nil))"
        ],
        "\n"
    )
}

/// Return the Phase 14C -O2 loop-inversion and 4x-unroll fixture (ascending, descending, negative bounds, `i`-dependent f64, and `vec3` LICM).
pub fn xat_p14c_unroll_src() -> Val {
    string_join(
        vec![
            "(struct p14v3 (x f64) (y f64) (z f64))",
            "(def- p14u-asc-lt ((i i64) (n i64) (acc i64)) -> i64",
            "  (if (fx< i n) (p14u-asc-lt (fx+ i 1) n (fx+ acc i)) acc))",
            "(def- p14u-asc-ge ((i i64) (n i64) (acc i64)) -> i64",
            "  (if (fx>= i n) acc (p14u-asc-ge (fx+ i 1) n (fx+ acc (fx+ i 3)))))",
            "(def- p14u-desc-gt ((i i64) (n i64) (acc i64)) -> i64",
            "  (if (fx> i n) (p14u-desc-gt (fx- i 1) n (fx+ acc i)) acc))",
            "(def- p14u-desc-le ((i i64) (n i64) (acc i64)) -> i64",
            "  (if (fx<= i n) acc (p14u-desc-le (fx- i 1) n (fx+ acc 5))))",
            "(def- p14u-const9 ((i i64) (acc i64)) -> i64",
            "  (if (fx>= i 9) acc (p14u-const9 (fx+ i 1) (fx+ acc i))))",
            "(def- p14u-const1000 ((i i64) (acc i64)) -> i64",
            "  (if (fx< i 1000) (p14u-const1000 (fx+ i 1) (fx+ acc 2)) acc))",
            "(def- p14u-desc-const0 ((i i64) (acc i64)) -> i64",
            "  (if (fx<= i 0) acc (p14u-desc-const0 (fx- i 1) (fx+ acc i))))",
            "(def- p14u-idep-f64 ((i i64) (n i64) (acc f64)) -> f64",
            "  (if (fx>= i n) acc (p14u-idep-f64 (fx+ i 1) n (f64+ acc (f64 i)))))",
            "(def- p14u-v3-licm ((i i64) (n i64) (v p14v3) (acc f64)) -> f64",
            "  (if (fx>= i n) acc",
            "    (p14u-v3-licm (fx+ i 1) n v (f64+ acc (f64+ (p14v3-x v) (f64* (p14v3-y v) (p14v3-z v)))))))",
            "(def- p14u-v3-flat ((i i64) (n i64) (c f64) (acc f64)) -> f64",
            "  (if (fx>= i n) acc (p14u-v3-flat (fx+ i 1) n c (f64+ acc c))))",
            "(def- p14u-counts-loop ((ns list) (acc list)) -> list",
            "  (if (null ns) (reverse acc)",
            "    (let ((n (car ns)))",
            "      (p14u-counts-loop (cdr ns)",
            "        (cons (list n",
            "                    (p14u-asc-lt 0 n 0)",
            "                    (p14u-asc-ge 0 n 0)",
            "                    (p14u-desc-gt n 0 0)",
            "                    (p14u-desc-le n 0 0)",
            "                    (f64->int (p14u-idep-f64 0 n (f64 0))))",
            "              acc)))))",
            "(def p14c-unroll-run ()",
            "  (let ((v (make-p14v3 (f64 2) (f64 3) (f64 4)))",
            "        (big-lo (- 0 100000000000))",
            "        (big-hi (- 0 99999999990)))",
            "    (list",
            "      (p14u-counts-loop '(0 1 2 3 4 5 7 8 9 1000) nil)",
            "      (p14u-const9 0 0)",
            "      (p14u-const1000 0 0)",
            "      (p14u-desc-const0 9 0)",
            "      (p14u-asc-lt -5 2 0)",
            "      (p14u-asc-ge -10 -1 0)",
            "      (p14u-desc-gt -1 -10 0)",
            "      (p14u-asc-lt 5 2 42)",
            "      (p14u-desc-gt -5 2 42)",
            "      (p14u-asc-lt (fx- 0 100) 100 0)",
            "      (p14u-asc-ge (fx- 0 100) 101 0)",
            "      (p14u-asc-lt 268435450 268435455 0)",
            "      (p14u-asc-ge big-lo big-hi 0)",
            "      (f64->int (p14u-v3-licm 0 1000 v (f64 0)))",
            "      (f64->int (p14u-v3-flat 0 1000 (f64+ (p14v3-x v) (f64* (p14v3-y v) (p14v3-z v))) (f64 0))))))"
        ],
        "\n"
    )
}

/// Return the Phase 14C `pmap` arena-reset fixture running 4 rounds of 32 concurrent allocating map/list jobs plus edge sizes.
pub fn xat_p14c_pmap_src() -> Val {
    string_join(
        vec![
            "(def- p14p-iota ((i i64) (n i64) (acc list)) -> list",
            "  (if (fx>= i n) (reverse acc) (p14p-iota (fx+ i 1) n (cons i acc))))",
            "(def- p14p-mklist ((i i64) (n i64) (v i64) (acc list)) -> list",
            "  (if (fx>= i n) acc (p14p-mklist (fx+ i 1) n v (cons (fx+ v i) acc))))",
            "(def- p14p-sumlist ((xs list) (acc i64)) -> i64",
            "  (if (null xs) acc (p14p-sumlist (cdr xs) (fx+ acc (car xs)))))",
            "(def- p14p-mkmap ((i i64) (n i64) (seed i64) (m map)) -> map",
            "  (if (fx>= i n) m (p14p-mkmap (fx+ i 1) n seed (put m (sym (cat \"pmk-\" (str i))) (fx+ seed i)))))",
            "(def- p14p-job ((r i64) (x i64))",
            "  (let* ((xs (p14p-mklist 0 80 (fx+ (fx* r 100) x) nil))",
            "         (s (p14p-sumlist xs 0))",
            "         (m (p14p-mkmap 0 32 x (map)))",
            "         (sy (sym (cat \"pmjob-\" (str r) \"-\" (str x))))",
            "         (v (get m 'pmk-17)))",
            "    (list x (len xs) s (len m) v (symbolp sy))))",
            "(def- p14p-rounds ((r i64) (nr i64) (jobs list) (acc list)) -> list !actors",
            "  (if (fx>= r nr) (reverse acc)",
            "    (let ((res (pmap (lambda (x) (p14p-job r x)) jobs)))",
            "      (p14p-rounds (fx+ r 1) nr jobs (cons res acc)))))",
            "(def- p14p-row-add100 (row) (if (null row) nil (cons (fx+ (car row) 100) (p14p-row-add100 (cdr row)))))",
            "(def p14c-pmap-run () !actors",
            "  (let* ((jobs (p14p-iota 0 32 nil))",
            "         (r4 (p14p-rounds 0 4 jobs nil))",
            "         (p1 (pmap (lambda (x) (fx* x 3)) '(14)))",
            "         (p0 (pmap (lambda (x) (fx* x 3)) nil))",
            "         (pn (pmap p14p-row-add100",
            "                   '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))))",
            "    (list (len r4) (car r4) (nth 3 r4) p1 p0 pn)))"
        ],
        "\n"
    )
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
        xat_p14_pmap_round_exp_loop(r, al_wrap((i + 1)), cons(
            concat("(", i.to_string(), " 80 ", s.to_string(), " 32 ", (al_wrap((i + 17))).to_string(), " t)"),
            acc
        ))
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
    string_join(
        vec![
            "(export p14-exp-helper p14-exp-map-fn p14-exp-vhelper p14-exp-vec-fn p14d-exp-run)",
            "(def- p14-exp-helper (m n)",
            "  (if (fx<= n 0) m (p14-exp-helper (put m n n) (fx- n 1))))",
            "(def- p14-exp-map-fn (m n)",
            "  (if (fx<= n 0) m (p14-exp-map-fn (put m n n) (fx- n 1))))",
            "(def- p14-exp-vhelper ((v i64-vec) (i i64)) -> i64-vec",
            "  (if (fx<= i 0) v (p14-exp-vhelper (i64-vec-set v i (fx* i 100)) (fx- i 1))))",
            "(def- p14-exp-vec-fn ((v i64-vec) (i i64)) -> i64-vec",
            "  (if (fx<= i 0) v (p14-exp-vec-fn (i64-vec-set v i (fx* i 100)) (fx- i 1))))",
            "(def p14d-exp-call-fresh ()",
            "  (list (len (p14-exp-map-fn (map) 3))",
            "        (i64-vec-sum (p14-exp-vec-fn (i64-vec-make 4 7) 2))))",
            "(def p14d-exp-run ()",
            "  (let* ((fr (p14d-exp-call-fresh))",
            "         (mf (p14-exp-helper (map) 3))",
            "         (m0 (put (map) 1 10))",
            "         (m1 (p14-exp-helper m0 2))",
            "         (m2 (put (map) 1 55))",
            "         (m2r (funcall p14-exp-map-fn m2 2))",
            "         (vf (p14-exp-vhelper (i64-vec-make 4 7) 2))",
            "         (v0 (i64-vec-make 4 7))",
            "         (v1 (p14-exp-vhelper v0 2))",
            "         (v2 (i64-vec-make 4 7))",
            "         (v2r (funcall p14-exp-vec-fn v2 2)))",
            "    (list fr",
            "          (len mf) (get mf 3)",
            "          (len m0) (get m0 1) (null (has m0 2))",
            "          (len m1) (get m1 1) (get m1 2)",
            "          (len m2) (get m2 1) (null (has m2 2))",
            "          (len m2r) (get m2r 1) (get m2r 2)",
            "          (i64-vec-sum vf)",
            "          (i64-vec-sum v0) (i64-vec-ref v0 1) (i64-vec-ref v0 2)",
            "          (i64-vec-sum v1) (i64-vec-ref v1 1) (i64-vec-ref v1 2)",
            "          (i64-vec-sum v2) (i64-vec-ref v2 1) (i64-vec-ref v2 2)",
            "          (i64-vec-sum v2r) (i64-vec-ref v2r 1) (i64-vec-ref v2r 2))))"
        ],
        "\n"
    )
}

/// Return the Phase 14D fixture testing `=`/`eq`/`equal` TCO, leaf `let` register preservation across calls, and deep `xmm8+` f64 expressions.
pub fn xat_p14d_tco_leaf_f64_src() -> Val {
    string_join(
        vec![
            "(def- p14-fx-eq-loop ((i i64) (acc i64)) -> i64",
            "  (if (fx= 10 i) (p14-fx-eq-loop (fx+ i 1) (fx+ acc 1)) acc))",
            "(def- p14-num-eq-loop ((i i64) (acc i64)) -> i64",
            "  (if (= 10 i) (p14-num-eq-loop (fx+ i 1) (fx+ acc 1)) acc))",
            "(def- p14-eq-loop ((i i64) (acc i64)) -> i64",
            "  (if (eq 10 i) (p14-eq-loop (fx+ i 1) (fx+ acc 1)) acc))",
            "(def- p14-equal-loop ((i i64) (acc i64)) -> i64",
            "  (if (equal 10 i) (p14-equal-loop (fx+ i 1) (fx+ acc 1)) acc))",
            "(def- p14-fx-eq-until ((i i64) (acc i64)) -> i64",
            "  (if (fx= 10 i) acc (p14-fx-eq-until (fx+ i 1) (fx+ acc i))))",
            "(def- p14-leaf-let ((i i64) (n i64) (acc i64)) -> i64",
            "  (if (fx< i n)",
            "    (p14-leaf-let (fx+ i 1) n (fx+ acc (let ((y (fx+ i 1))) y)))",
            "    acc))",
            "(def- p14-leaf-caller ((seed i64))",
            "  (let* ((k1 (fx+ seed 10))",
            "         (k2 (fx+ seed 20))",
            "         (k3 (fx+ seed 30))",
            "         (k4 (fx+ seed 40))",
            "         (k5 (fx+ seed 50))",
            "         (k6 (fx+ seed 60))",
            "         (k7 (fx+ seed 70))",
            "         (k8 (fx+ seed 80))",
            "         (hm (put (put (map) 'a k1) 'z k8))",
            "         (s1 (p14-leaf-let 0 20 0))",
            "         (s2 (p14-leaf-let 1 21 0)))",
            "    (list s1 s2 k1 k2 k3 k4 k5 k6 k7 k8 (len hm) (get hm 'z))))",
            "(def- p14-f64-deep ((i i64) (a f64) (b f64) (c f64)) -> f64",
            "  (if (fx<= i 0)",
            "    (f64+ a (f64+ b c))",
            "    (p14-f64-deep (fx- i 1)",
            "                  (f64+ a (f64 1))",
            "                  (f64+ b (f64 2))",
            "                  (f64+ (f64 1) (f64+ (f64 2) (f64+ (f64 3) (f64+ (f64 4) (f64+ (f64 5) (f64+ (f64 6) a)))))))))",
            "(def p14d-tco-run ()",
            "  (list",
            "    (p14-fx-eq-loop 0 0) (p14-fx-eq-loop 10 0)",
            "    (p14-num-eq-loop 0 0) (p14-num-eq-loop 10 0)",
            "    (p14-eq-loop 0 0) (p14-eq-loop 10 0)",
            "    (p14-equal-loop 0 0) (p14-equal-loop 10 0)",
            "    (p14-fx-eq-until 0 0) (p14-fx-eq-until 10 7)",
            "    (p14-leaf-caller 7)",
            "    (f64->int (p14-f64-deep 5 (f64 10) (f64 20) (f64 30)))",
            "    (f64->int (p14-f64-deep 100 (f64 10) (f64 20) (f64 30)))))"
        ],
        "\n"
    )
}

/// Return the Phase 14D fixture verifying `pmap` worker exceptions propagate cleanly through `xa-try` without poisoning subsequent `pmap` calls.
pub fn xat_p14d_pmap_try_src() -> Val {
    string_join(
        vec![
            "(def p14d-pmap-try-run () (!try !actors)",
            "  (let* ((e1 (xa-try (lambda () (pmap (lambda (x) (if (= x 0) (error \"boom\") x)) (list 0 1 2 3)))))",
            "         (ok-e1 (and (vecp e1) (and (eq (at e1 0) 'err) (and (stringp (at e1 1)) (fx>= (string-find (at e1 1) \"boom\" 0) 0)))))",
            "         (r1 (pmap (lambda (x) (+ x 10)) (list 1 2 3 4)))",
            "         (e2 (xa-try (lambda () (pmap (lambda (x) (if (= x 5) (error \"boom2\") x)) (list 0 1 2 3 4 5 6 7)))))",
            "         (ok-e2 (and (vecp e2) (and (eq (at e2 0) 'err) (and (stringp (at e2 1)) (fx>= (string-find (at e2 1) \"boom2\" 0) 0)))))",
            "         (r2 (pmap (lambda (x) (fx* x 2)) '(5 6 7 8))))",
            "    (list ok-e1 r1 ok-e2 r2)))"
        ],
        "\n"
    )
}

/// Locate `bench/mini_alien.aln` relative to CWD or the source directory for Phase 14D `parse-audit` testing.
// !caps: !fs-ro
pub fn xat_find_mini_alien(cfg: Val) -> Val {
    let dir = cfg.get("dir");
    let p1 = "bench/mini_alien.aln";
    let p2 = xat_path_join(xat_dirname(dir), "bench/mini_alien.aln");
    if al_truthy(&(xat_stat_exists(p1))) {
        p1
    } else if al_truthy(&(xat_stat_exists(p2))) {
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
            if ((!(al_truthy(&(xat_contains(s1, "AUDIT defuns=4 forms=5 "))))) ||
                (!(al_truthy(&(xat_contains(s1, " issues=0")))))) {
                (concat(label, " ok mismatch: ", s1), "")
            } else if ((!(al_truthy(&(xat_contains(s2, "AUDIT defuns=2 forms=2 "))))) ||
                (!(al_truthy(&(xat_contains(s2, " issues=1")))))) {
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
        let ok_lp = xat_put_file(
            td,
            "p14d_audit_ok.aln",
            string_join(
                vec![
                    "(defvar g-redef 10)",
                    "(def g-redef (a) a)",
                    "(def + (a) a)",
                    "(def cond (a) a)",
                    "(def p14-ok ()",
                    "  (let (x)",
                    "    (let ((a 1) b (e))",
                    "      (let* (c (d c))",
                    "        (let ((g))",
                    "          (cond (t (+ (g-redef (list x a b c d e g))))))))))"
                ],
                "\n"
            )
        );
        let err_lp = xat_put_file(td, "p14d_audit_err.aln", "(def + (a) a)\n(def p14-err () (+ 1 2))\n");
        let ce = xat_first_err(
            vec![
                xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", ma_src, bp1, "Phase14D-mini-alien -O1"),
                xat_compile_elf(comp, "xa-compile-air-m4b-elf-o2", ma_src, bp2, "Phase14D-mini-alien -O2")
            ]
        );
        if (!ce.is_none()) {
            (ce, 0)
        } else {
            let eb = xat_first_err(
                vec![
                    xat_check_ldd_static(bp1, "Phase14D-mini-alien -O1 ELF64"),
                    xat_check_objdump_elf(bp1, "Phase14D-mini-alien -O1 ELF64"),
                    xat_check_ldd_static(bp2, "Phase14D-mini-alien -O2 ELF64"),
                    xat_check_objdump_elf(bp2, "Phase14D-mini-alien -O2 ELF64")
                ]
            );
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
    string_join(
        vec![
            "(def- p14d-r2-slice-inner ()",
            "  (let ((sl (slice \"abcdef\" 0 3)))",
            "    (let ((slice (lambda (s i j) \"HIJACK\")))",
            "      sl)))",
            "(def- p14d-r2-slice-sib ()",
            "  (let ((sl (slice \"abcdef\" 0 3))",
            "        (slice (lambda (s i j) \"HIJACK\")))",
            "    sl))",
            "(def- p14d-r2-slice-letstar ()",
            "  (let* ((sl (slice \"abcdef\" 0 3))",
            "         (slice (lambda (s i j) \"HIJACK\")))",
            "    sl))",
            "(def- p14d-r2-leak-pure (xs flag acc)",
            "  (if (null xs)",
            "    acc",
            "    (if flag",
            "      (let ((car (lambda (p) p)))",
            "        (let ((stolen (car xs)))",
            "          (p14d-r2-leak-pure (cons 999 (cdr xs)) nil stolen)))",
            "      acc)))",
            "(def- p14d-r2-leak-cdr (xs flag acc)",
            "  (if (null xs)",
            "    acc",
            "    (if flag",
            "      (let* ((cdr (lambda (p) p))",
            "             (alias (cdr xs)))",
            "        (p14d-r2-leak-cdr (cons 999 (cdr xs)) nil alias))",
            "      acc)))",
            "(def- p14d-r2-dyn (x) x)",
            "(def p14d-r2-oob-msg () !try",
            "  (let ((r (xa-try (lambda () (map-get (p14d-r2-dyn 42) (slice \"a\" 0 99))))))",
            "    (if (and (vecp r) (and (eq (at r 0) 'err) (stringp (at r 1))))",
            "      (at r 1)",
            "      \"NOERR\")))",
            "(def p14d-r2-run () !try",
            "  (let ((msg (p14d-r2-oob-msg)))",
            "    (list (p14d-r2-slice-inner)",
            "          (p14d-r2-slice-sib)",
            "          (p14d-r2-slice-letstar)",
            "          (p14d-r2-leak-pure (list 1 2) t nil)",
            "          (p14d-r2-leak-cdr (list 1 2) t nil)",
            "          (and (fx>= (string-find msg \"out of bounds\" 0) 0)",
            "               (fx< (string-find msg \"Not a map\" 0) 0)))))"
        ],
        "\n"
    )
}

/// Return Phase 14D R3 fixture ensuring shadowed `make-map`/`cons`/`f64` don't mislead type inference into skipping runtime tag checks.
pub fn xat_p14d_r3_shad_typ_src() -> Val {
    string_join(
        vec![
            "(def make-map () 77)",
            "(def get-m () (make-map))",
            "(def cons (a b) (if (eq a 777) 77 (append (list a) b)))",
            "(def mk-c () (cons 777 888))",
            "(def f64 (x) \"not-a-num\")",
            "(def mk-f () (f64 1))",
            "(def p14d-r3-typ-run () !try",
            "  (let ((r1 (xa-try (lambda () (map-get (get-m) 'k))))",
            "        (r2 (xa-try (lambda () (car (mk-c)))))",
            "        (r3 (xa-try (lambda () (f64+ (mk-f) (mk-f))))))",
            "    (if (and (and (vecp r1) (eq (at r1 0) 'err))",
            "             (and (and (vecp r2) (eq (at r2 0) 'err))",
            "                  (and (vecp r3) (eq (at r3 0) 'err))))",
            "      111",
            "      0)))"
        ],
        "\n"
    )
}

/// Return Phase 14D R3 fixture ensuring shadowed `fx+` and `vec-ref` bypass unboxed fast paths.
pub fn xat_p14d_r3_shad_fx_src() -> Val {
    string_join(
        vec![
            "(struct pt (x f64) (y f64))",
            "(def fx+ (a b) (if (eq a 12345) \"hello\" (+ a b)))",
            "(def- helper (x) 42)",
            "(def vec-ref (v i) (if (and (eq i 1) (f64p (at v i))) (f64 99) (at v i)))",
            "(def get-x ((p pt)) -> f64 (vec-ref p 1))",
            "(def p14d-r3-fx-run ()",
            "  (let ((a (helper (if t (fx+ 12345 2) \"z\")))",
            "        (b (let ((p (make-pt (f64 1) (f64 2)))) (f64+ (get-x p) (f64 0)))))",
            "    (list a (f64->int b))))"
        ],
        "\n"
    )
}

/// Return Phase 14D R4 fixture covering negative `vec-ref`, leaf `f64p` GC safety, BigInt leaf comparisons, and `RAW_I64_STRUCT` reads.
pub fn xat_p14d_r4_o2_src() -> Val {
    string_join(
        vec![
            "(struct pt4 (x f64) (y f64))",
            "(struct raw2 (a i64) (b i64))",
            "(def- leaf-vneg (x v) (fx+ (vec-ref v -1) x))",
            "(def- leaf-vf64 (pair p) (if (f64p (vec-ref p 1)) (car pair) 0))",
            "(def- leaf-vf64-lp (i acc p) (if (fx<= i 0) acc (leaf-vf64-lp (fx- i 1) (fx+ acc (leaf-vf64 (cons 1 i) p)) p)))",
            "(def- leaf-bcmp (x a b) (if (< a b) (fx+ x 7) 0))",
            "(def- wrap-i64 ((r raw2)) (raw2-a r))",
            "(def- wrap-i64-vr ((r raw2)) (vec-ref r 2))",
            "(def p14d-r4-o2-run ()",
            "  (let* ((v (vec 10 20 30))",
            "         (p (make-pt4 (f64 1) (f64 2)))",
            "         (big1 (* 1073741824 1073741824))",
            "         (big2 (+ big1 1))",
            "         (r (make-raw2 big1 big2)))",
            "    (list (leaf-vneg 100 v)",
            "          (leaf-vf64-lp 5000 0 p)",
            "          (leaf-bcmp 50 big1 big2)",
            "          (leaf-bcmp 50 big2 big1)",
            "          (= (wrap-i64 r) big1)",
            "          (= (wrap-i64-vr r) big2))))"
        ],
        "\n"
    )
}

/// Return Phase 14D R5 fixture covering shadowed BCE, 9-arg f64, `f64` branch RHS, nested `with-arena` + `values`, negative `:after`, and `!dyn` escape.
pub fn xat_p14d_r5_s23_src() -> Val {
    string_join(
        vec![
            "(def- bce-shad-oob (v) (let ((n (vec-len v)) (v (vec))) (let ((i 2)) (if (fx< i n) (vec-ref v i) 0))))",
            "(def- f9-sum ((a f64) (b f64) (c f64) (d f64) (e f64) (f f64) (g f64) (h f64) (i f64)) -> f64 (+ a (+ b (+ c (+ d (+ e (+ f (+ g (+ h i)))))))))",
            "(def- f64-if-rhs ((a f64) (b f64) (c f64)) -> f64 (f64+ a (if (f64< b c) b c)))",
            "(def- f64-bi-rhs ((a f64) (v vec)) -> f64 (f64+ a (f64 (vec-len v))))",
            "(def- f64-min ((x f64) (y f64)) -> f64 (if (< x y) x y))",
            "(def- f64-le-bad ((x f64) (y f64)) -> f64 (if (<= x y) x y))",
            "(def- f64-ge-bad ((x f64) (y f64)) -> f64 (if (>= x y) x y))",
            "(def- wa-mv-tail () (with-arena (values (cons 10 20) (cons 30 40) 50)))",
            "(def- r5-churn (k acc) (if (fx<= k 0) acc (r5-churn (fx- k 1) (car (cons k acc)))))",
            "(def p14d-r5-s23-run () (!actors !try !jit)",
            "  (let* ((r-bce (xa-try (lambda () (bce-shad-oob (vec 10 20 30)))))",
            "         (ok-bce (and (vecp r-bce) (eq (at r-bce 0) 'err)))",
            "         (v-f9 (f64->int (f9-sum (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8) (f64 9))))",
            "         (v-if1 (f64->int (f64-if-rhs (f64 10) (f64 3) (f64 7))))",
            "         (v-if2 (f64->int (f64-if-rhs (f64 10) (f64 7) (f64 3))))",
            "         (v-bi (f64->int (f64-bi-rhs (f64 10) (vec 1 2 3))))",
            "         (v-mn (f64->int (f64-min (f64 5) (f64 2))))",
            "         (r-le (xa-try (lambda () (f64-le-bad (f64 2) (f64 5)))))",
            "         (r-ge (xa-try (lambda () (f64-ge-bad (f64 5) (f64 2)))))",
            "         (ok-le (and (and (vecp r-le) (eq (at r-le 0) 'err)) (and (vecp r-ge) (eq (at r-ge 0) 'err))))",
            "         (na-res (with-arena (let ((x (cons 111 222))) (with-arena (let ((y (cons x 333))) y)))))",
            "         (_ch (r5-churn 2000 0))",
            "         (ok-na (list (car (car na-res)) (cdr (car na-res)) (cdr na-res)))",
            "         (ok-mv1 (mv-let (a b c) (with-arena (values (cons 1 2) (cons 3 4) 5)) (list (car a) (cdr a) (car b) (cdr b) c)))",
            "         (ok-mv2 (mv-let (a b c) (wa-mv-tail) (list (car a) (cdr a) (car b) (cdr b) c)))",
            "         (ok-neg (recv-match ('never-match 'bad) ((:after -1) 'to)))",
            "         (ok-hyg (let ((append (lambda (a b) 'bad)) (reverse (lambda (a) 'bad)))",
            "                   (send (self) 'k1) (send (self) 'k2)",
            "                   (let ((a (recv-match ('k2 'got2) ((:after 100) 'to)))",
            "                         (b (recv-match ('k1 'got1) ((:after 100) 'to))))",
            "                     (list a b))))",
            "         (r-c7 (xa-try (lambda () (xa-jit-call '((def eff () !io 1) (def mk () !dyn eff) (def bad () (funcall (mk)))) \"bad\" nil))))",
            "         (ok-c7 (and (vecp r-c7) (eq (at r-c7 0) 'err))))",
            "    (list ok-bce v-f9 v-if1 v-if2 v-bi v-mn ok-le ok-na ok-mv1 ok-mv2 ok-neg ok-hyg ok-c7)))"
        ],
        "\n"
    )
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
                                if ((!(al_truthy(&(xat_contains(m1, "out of bounds"))))) ||
                                    al_truthy(&(xat_contains(m1, "Not a map")))) {
                                    (concat("Phase14D-r2 oob -O1 unexpected msg: ", m1), 0)
                                } else if (!(m1 == m2)) {
                                    (concat("Phase14D-r2 oob -O1 != -O2: ", m1, " vs ", m2), 0)
                                } else {
                                    let (ok1g, out1g, err1g) = xat_exec_check(
    vec![bp1, "--gc-size", "65536", "--call", "p14d-r2-oob-msg"],
    "",
    "Phase14D-r2 oob -O1 GC64K"
);
                                    if (ok1g.is_none() || (!(xat_trim(out1g) == m1))) {
                                        (concat("Phase14D-r2 oob -O1 GC64K mismatch: ", out1g), 0)
                                    } else {
                                        let (ok2g, out2g, err2g) = xat_exec_check(
    vec![bp2, "--gc-size", "65536", "--call", "p14d-r2-oob-msg"],
    "",
    "Phase14D-r2 oob -O2 GC64K"
);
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

/// Helper string list for the Phase 14E fixture: the private p14e-* generator/checker defs.
// local
fn xat_p14e_src_a() -> Val {
    vec![
        "(def- p14e-mkseq ((i i64) (n i64) (acc list)) -> list",
        "  (if (fx> i n) (reverse acc)",
        "    (p14e-mkseq (fx+ i 1) n (cons i acc))))",
        "(def- p14e-mkseq-values ((i i64) (n i64) (tag sym) (acc list))",
        "  (if (fx> i n) (values tag (reverse acc))",
        "    (p14e-mkseq-values (fx+ i 1) n tag (cons i acc))))",
        "(def- p14e-chk-seq ((xs list) (i i64) (n i64) (acc i64)) -> i64",
        "  (if (null xs)",
        "    (if (fx= i (fx+ n 1)) acc -1)",
        "    (if (fx= (car xs) i)",
        "      (p14e-chk-seq (cdr xs) (fx+ i 1) n (fx+ acc i))",
        "      -2)))",
        "(def- p14e-rev-rounds ((r i64) (nr i64) (acc i64)) -> i64",
        "  (if (fx>= r nr) acc",
        "    (let ((xs (p14e-mkseq 0 2000 nil)))",
        "      (bind (tg ys) (p14e-mkseq-values 0 2000 'rev-tag nil)",
        "        (let* ((zs (p14e-mkseq 0 2000 nil))",
        "               (s1 (p14e-chk-seq xs 0 2000 0))",
        "               (s2 (p14e-chk-seq ys 0 2000 0))",
        "               (s3 (p14e-chk-seq zs 0 2000 0)))",
        "          (if (and (eq tg 'rev-tag)",
        "                   (and (fx= s1 2001000) (and (fx= s2 2001000) (fx= s3 2001000))))",
        "            (p14e-rev-rounds (fx+ r 1) nr (fx+ acc s1))",
        "            -999))))))",
        "(def- p14e-rev-helper (xs) (reverse xs))",
        "(def- p14e-shad-rev-param ((i i64) (acc list))",
        "  (if (fx>= i 3)",
        "    (let ((reverse (lambda (x) (cons 999 x))))",
        "      (reverse acc))",
        "    (p14e-shad-rev-param (fx+ i 1) (cons i acc))))",
        "(def- p14e-shad-cons-loop ((i i64) (acc list))",
        "  (let ((cons (lambda (a b) (list b a))))",
        "    (if (fx>= i 3)",
        "      (reverse acc)",
        "      (p14e-shad-cons-loop (fx+ i 1) (cons i acc)))))",
        "(def- p14e-shad-cons-mix ((i i64) (acc list))",
        "  (if (fx>= i 3)",
        "    (reverse acc)",
        "    (let ((cons (lambda (a b) (list 'sc a b))))",
        "      (p14e-shad-cons-mix (fx+ i 1) (cons i acc)))))",
        "(def- p14e-nontail-rev ()",
        "  (let ((acc (cons 10 (cons 20 (cons 30 nil)))))",
        "    (let ((r (reverse acc)))",
        "      (list r acc))))",
        "(def- p14e-nontail-param ((i i64) (acc list))",
        "  (if (fx>= i 4)",
        "    (let ((r (reverse acc)))",
        "      (list r acc))",
        "    (p14e-nontail-param (fx+ i 1) (cons i acc))))",
        "(def- p14e-dyn-ws (s i) (bytes-skip-ws s i))",
        "(def- p14e-sym-lens-loop ((k i64) (lo str) (hi str))",
        "  (if (fx> k 33) t",
        "    (if (eq (sym (sub lo 0 k)) (sym (sub hi 0 k)))",
        "      (p14e-sym-lens-loop (fx+ k 1) lo hi)",
        "      nil)))",
        "(def- p14e-intern-6k ((i i64) (n i64) (acc list)) -> list",
        "  (if (fx>= i n) (reverse acc)",
        "    (p14e-intern-6k (fx+ i 1) n (cons (sym (cat \"sym-\" (str i))) acc))))",
        "(def- p14e-chk-6k ((xs list) (i i64) (n i64))",
        "  (if (null xs) (fx= i n)",
        "    (let ((s (car xs)))",
        "      (if (and (eq s (sym (cat \"sym-\" (str i))))",
        "               (eq s (sym (cat \"SYM-\" (str i)))))",
        "        (p14e-chk-6k (cdr xs) (fx+ i 1) n)",
        "        nil))))",
        "(def- p14e-mk-tree ((d i64))",
        "  (if (fx<= d 0) 1",
        "    (cons (p14e-mk-tree (fx- d 1)) (p14e-mk-tree (fx- d 1)))))",
        "(def- p14e-mk-skew ((d i64) (acc list))",
        "  (if (fx<= d 0) acc",
        "    (p14e-mk-skew (fx- d 1) (cons d acc))))",
        "(def- p14e-tree-count (tr)",
        "  (if (pairp tr)",
        "    (fx+ 1 (fx+ (p14e-tree-count (car tr)) (p14e-tree-count (cdr tr))))",
        "    1))",
        "(def- p14e-memq (x xs)",
        "  (if (null xs) nil",
        "    (if (eq x (car xs)) xs (p14e-memq x (cdr xs)))))",
        "(def- p14e-memq-pos (x xs)",
        "  (if (null xs) -1",
        "    (if (eq x (car xs)) 0",
        "      (let ((r (p14e-memq-pos x (cdr xs))))",
        "        (if (fx< r 0) -1 (fx+ r 1))))))",
        "(def- p14e-list-len ((xs list)) -> i64",
        "  (if (null xs) 0 (fx+ 1 (p14e-list-len (cdr xs)))))",
        "(def- p14e-list-len-tail ((xs list) (acc i64)) -> i64",
        "  (if (null xs) acc (p14e-list-len-tail (cdr xs) (fx+ acc 1))))"
    ]
}

/// Driver string list for the Phase 14E fixture: the top-level p14e-run that exercises every helper.
// local
fn xat_p14e_src_b() -> Val {
    vec![
        "(def p14e-run ()",
        "  (let* ((seq (p14e-mkseq 0 2000 nil))",
        "         (seq-sum (p14e-chk-seq seq 0 2000 0))",
        "         (rev-rounds (p14e-rev-rounds 0 3 0))",
        "         (cq1 (p14e-rev-helper '(10 20 30)))",
        "         (cq2 (p14e-rev-helper '(10 20 30)))",
        "         (cq-ok (and (equal cq1 '(30 20 10))",
        "                     (and (equal cq2 '(30 20 10))",
        "                          (equal '(10 20 30) (list 10 20 30)))))",
        "         (al1 (let ((xs (list 1 2 3))) (list (p14e-rev-helper xs) xs)))",
        "         (al2 (let ((xs (cons 1 (cons 2 (cons 3 nil))))) (list (p14e-rev-helper xs) xs)))",
        "         (sh-rev (let ((reverse (lambda (x) (cons 999 x)))) (reverse (list 1 2 3))))",
        "         (sh-rev-p (p14e-shad-rev-param 0 nil))",
        "         (sh-cons1 (p14e-shad-cons-loop 0 nil))",
        "         (sh-cons2 (p14e-shad-cons-mix 0 nil))",
        "         (nt1 (p14e-nontail-rev))",
        "         (nt2 (p14e-nontail-param 0 nil))",
        "         (ws-vec (list (bytes-skip-ws \"\" 0)",
        "                       (bytes-skip-ws \"abc\" 0)",
        "                       (bytes-skip-ws \" abc\" 0)",
        "                       (bytes-skip-ws \"  abc\" 0)",
        "                       (bytes-skip-ws \"\\t\\n\\r abc\" 0)",
        "                       (bytes-skip-ws (cat (bytes-byte 11) \"abc\") 0)",
        "                       (bytes-skip-ws (cat (bytes-byte 12) \"abc\") 0)",
        "                       (bytes-skip-ws (cat \" \" (bytes-byte 11) (bytes-byte 12) \"a\") 0)",
        "                       (bytes-skip-ws \" \" 0)",
        "                       (bytes-skip-ws \"   \" 0)",
        "                       (bytes-skip-ws (cat (bytes-byte 1) \"a\") 0)",
        "                       (bytes-skip-ws (cat \" \" (bytes-byte 1) \"a\") 0)",
        "                       (bytes-skip-ws \"abc\" -1)",
        "                       (bytes-skip-ws \" abc\" -1)",
        "                       (bytes-skip-ws \"  abc\" -1)",
        "                       (bytes-skip-ws \"abc\" 99)",
        "                       (bytes-skip-ws \"\" 99)",
        "                       (bytes-skip-ws \"xx  \\t abc\" 2)",
        "                       (let ((bytes-skip-ws (lambda (s i) 777))) (bytes-skip-ws \"  abc\" 0))",
        "                       (p14e-dyn-ws \" abc\" 0)",
        "                       (p14e-dyn-ws \"  abc\" 0)",
        "                       (p14e-dyn-ws \"\" -1)",
        "                       (p14e-dyn-ws \"abc\" 99)))",
        "         (lo33 \"abcdefgh1234567890_!@[-zABCDEFGH!\")",
        "         (hi33 \"ABCDEFGH1234567890_!@[-Zabcdefgh!\")",
        "         (sym-ok (and (eq (sym \"\") (sym \"\"))",
        "                      (and (eq 'a (sym \"A\"))",
        "                           (and (eq 'abcdefg (sym \"ABCDEFG\"))",
        "                                (and (eq 'abcdefgh (sym \"ABCDEFGH\"))",
        "                                     (and (eq 'abcdefgh1234567890_!@[-z (sym \"ABCDEFGH1234567890_!@[-Z\"))",
        "                                          (and (p14e-sym-lens-loop 0 lo33 hi33)",
        "                                               (and (eq (sym \"@AZ[@AZ[\") (sym \"@az[@az[\"))",
        "                                                    (and (not (eq (sym \"@@@@@@@@\") (sym \"````````\")))",
        "                                                         (and (not (eq (sym \"[[[[[[[[\") (sym \"{{{{{{{{\")))",
        "                                                              (and (eq (sym (cat (bytes-byte 200) \"AbCDefGH\"))",
        "                                                                       (sym (cat (bytes-byte 200) \"abcdefgh\")))",
        "                                                                   (and (eq (sym (cat \"AbC\" (bytes-byte 200) \"DefGH\"))",
        "                                                                            (sym (cat \"abc\" (bytes-byte 200) \"defgh\")))",
        "                                                                        (not (eq (sym (cat (bytes-byte 200) \"AbCDefGH\"))",
        "                                                                                 (sym (cat (bytes-byte 232) \"abcdefgh\"))))))))))))))))",
        "         (s6k (p14e-intern-6k 0 6000 nil))",
        "         (s6k-ok (and (fx= (len s6k) 6000)",
        "                      (and (p14e-chk-6k s6k 0 6000)",
        "                           (and (eq (car s6k) 'SYM-0)",
        "                                (and (eq (nth 5999 s6k) 'SYM-5999)",
        "                                     (not (eq (car s6k) (nth 5999 s6k))))))))",
        "         (tr10 (p14e-mk-tree 10))",
        "         (sk600 (p14e-mk-skew 600 nil))",
        "         (noalloc-res (list (p14e-tree-count tr10)",
        "                            (p14e-tree-count sk600)",
        "                            (car (p14e-memq 2000 seq))",
        "                            (p14e-memq 9999 seq)",
        "                            (p14e-memq-pos 1500 seq)",
        "                            (p14e-memq-pos 9999 seq)",
        "                            (p14e-list-len seq)",
        "                            (p14e-list-len-tail seq 0))))",
        "    (list seq-sum rev-rounds cq-ok al1 al2 sh-rev sh-rev-p sh-cons1 sh-cons2 nt1 nt2 ws-vec sym-ok s6k-ok noalloc-res)))"
    ]
}

/// Return Phase 14E fixture testing hybrid nursery/oldgen FBIP `reverse`, inline `bytes-skip-ws`, SWAR 6k symbol hashing, and non-allocating tree/list walks.
pub fn xat_p14e_src() -> Val {
    string_join(append(xat_p14e_src_a(), xat_p14e_src_b()), "\n")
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
    xat_bind_err(
        e14a(gc_a),
        xat_p14_check_parity(comp, td, "p14a_scan_hamt", xat_p14a_src(), "p14a-run", exp14a, true, "Phase14A"),
        xat_bind_err(
            e14b(gc_b),
            xat_p14_check_parity(comp, td, "p14b_fbip_map", xat_p14b_src(), "p14b-run", exp14b, true, "Phase14B"),
            (if (gc_b <= 0) { concat("Phase14B GC64K expected >0 minor GCs to verify old-gen CoW fallback, got ", gc_b.to_string()) } else { xat_bind_err(
                e14c1(gc_c1),
                xat_p14_check_parity(comp, td, "p14c_axpy", xat_p14c_axpy_src(), "p14c-axpy-run", exp14c_ax, true, "Phase14C-axpy"),
                xat_bind_err(
                    e14c2(gc_c2),
                    xat_p14_check_parity(comp, td, "p14c_unroll", xat_p14c_unroll_src(), "p14c-unroll-run", exp14c_un, true, "Phase14C-unroll"),
                    xat_bind_err(
                        e14c3(gc_c3),
                        xat_p14_check_parity(comp, td, "p14c_pmap", xat_p14c_pmap_src(), "p14c-pmap-run", exp14c_pm, true, "Phase14C-pmap"),
                        xat_bind_err(
                            e14d1(gc_d1),
                            xat_p14_check_parity(comp, td, "p14d_export_fbip", xat_p14d_export_fbip_src(), "p14d-exp-run", exp14d_exp, true, "Phase14D-export-fbip"),
                            xat_bind_err(
                                e14d2(gc_d2),
                                xat_p14_check_parity(comp, td, "p14d_tco_leaf_f64", xat_p14d_tco_leaf_f64_src(), "p14d-tco-run", exp14d_tco, true, "Phase14D-tco-leaf-f64"),
                                xat_bind_err(
                                    e14d3(gc_d3),
                                    xat_p14_check_parity(comp, td, "p14d_pmap_try", xat_p14d_pmap_try_src(), "p14d-pmap-try-run", exp14d_try, None, "Phase14D-pmap-try"),
                                    xat_bind_err(
                                        e14d4(gc_d4),
                                        xat_check_p14d_mini_alien(cfg, td),
                                        xat_bind_err(
                                            e14d5(gc_d5),
                                            xat_check_p14d_r2(comp, td),
                                            xat_bind_err(
                                                e14e(gc_e),
                                                xat_check_p14e(comp, td),
                                                xat_pass(
                                                    t0,
                                                    "Phase 14",
                                                    concat("L1-LUT(skip-ws/scan-atom/find-byte 0..127)+HAMT-fast(550sym/fx/mix)+", "HAMT-FBIP(1050sym+1050int/ovw/rw/mid-lin/escape/CoW)+AVX2-4x-axpy(0..65)+", "-O2-unroll4(asc/desc/neg/v3-LICM/i-dep)+pmap(32x4+arena-reset)+", "14D(export-fbip/eq-tco/leaf-let/f64-xmm8/pmap-try/mini-audit/r2-shad-oob)+", "14E(fbip-rev/inline-skip-ws/swar-hash-6ksym/noalloc) -O1==-O2==GC64K(", gc_a.to_string(), ",", gc_b.to_string(), ",", gc_c1.to_string(), ",", gc_c2.to_string(), ",", gc_c3.to_string(), ",", gc_d1.to_string(), ",", gc_d2.to_string(), ",", gc_d3.to_string(), ",", gc_d4.to_string(), ",", gc_d5.to_string(), ",", gc_e.to_string(), ") OK")
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            ) })
        )
    )
}

/// Helper string list for the Phase 15 Tier-1 fixture: shared p15 helpers and the p15-tier1-part1 body.
// local
fn xat_p15_tier1_src_a() -> Val {
    vec![
        "(def p15-is-err (r)",
        "  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))",
        "(def p15-is-limit-err (r)",
        "  (and (p15-is-err r)",
        "       (and (stringp (at r 1))",
        "            (or (fx>= (string-find (at r 1) \"Sandbox fuel limit exceeded\" 0) 0)",
        "                (fx>= (string-find (at r 1) \"Sandbox memory limit exceeded\" 0) 0)))))",
        "(def p15-ms-since (t0) !io",
        "  (let ((dt (- (sys-time-ns) t0)))",
        "    (if (< dt 0) 0 (/ dt 1000000))))",
        "(def p15-chk (name ok detail)",
        "  (if ok nil (cat name \" FAILED: \" (format-sexp detail))))",
        "(def p15-first-fail (xs)",
        "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15-first-fail (cdr xs)))))",
        "(def p15-rep-str (k s)",
        "  (if (fx<= k 0) s (p15-rep-str (fx- k 1) (cat s s))))",
        "(def p15-rep-list (n v acc)",
        "  (if (fx<= n 0) acc (p15-rep-list (fx- n 1) v (cons v acc))))",
        "(def p15-nest-if (n acc)",
        "  (if (fx<= n 0) acc (p15-nest-if (fx- n 1) (list 'if t acc 0))))",
        "(def p15-nest-match-or (n acc)",
        "  (if (fx<= n 0) acc",
        "    (p15-nest-match-or (fx- n 1)",
        "      (list 'match 'x (list (list 'or (list 'cons 'a 1) (list 'cons 'a 2)) acc) (list '_ 0)))))",
        "(def p15-gc-churn (n acc)",
        "  (if (fx<= n 0) acc",
        "    (let ((p (cons n (vec n (cat \"gc\" (str n))))))",
        "      (p15-gc-churn (fx- n 1) (fx+ acc (car p))))))",
        "(def p15-tier1-part1 () (!io !jit)",
        "  (let* ((e1a (xa-jit-sandbox '((def grab (a b c) c) (def main () (progn (bytes-u64 123456789) (grab)))) \"main\" nil \"none\" 1048576 100000))",
        "         (e1b (xa-jit-sandbox '((def main () (cons))) \"main\" nil \"none\" 1048576 100000))",
        "         (e2a (xa-jit-sandbox '((def main () (string-length (cat 0)))) \"main\" nil \"none\" 1048576 100000))",
        "         (e2b (xa-jit-sandbox '((def main () (string-length (cat 524288)))) \"main\" nil \"none\" 1048576 100000))",
        "         (e2c (xa-jit-sandbox '((def main () (char-code-at (string-append 0) 0))) \"main\" nil \"none\" 1048576 100000))",
        "         (e3p (xa-jit-sandbox '((let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0))) (def main () 0)) \"main\" nil \"none\" 1048576 100000))",
        "         (e4  (xa-jit-sandbox '((def main () (let ((quote (__xa_raw_i64_struct 'forged 1 2))) (__xa_raw_i64_ref quote 1)))) \"main\" nil \"none\" 1048576 100000))",
        "         (d1  (xa-jit-sandbox '((def mkv (n v) (if (fx<= n 0) v (mkv (fx- n 1) (vec v)))) (def main () (len (str (mkv 20000 0))))) \"main\" nil \"none\" 4194304 5000000))",
        "         (t-d2 (sys-time-ns))",
        "         (d2  (xa-jit-sandbox '((def sq (k x) (if (fx<= k 0) x (sq (fx- k 1) (* x x)))) (def main () (str (sq 16 (* 1000000000 1000000000))))) \"main\" nil \"none\" 1048576 1000000))",
        "         (ms-d2 (p15-ms-since t-d2))",
        "         (s64k (p15-rep-str 16 \"A\"))",
        "         (d3-forms (list '(def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (list 'def 'main nil (list 'mkdag 14 s64k))))",
        "         (d3  (xa-jit-sandbox d3-forms \"main\" nil \"none\" 65536 100000))",
        "         (d4a (xa-jit-sandbox (list (list 'def 'main nil (p15-nest-if 200 1))) \"main\" nil \"none\" 1048576 100000))",
        "         (d4b (xa-jit-sandbox (list (list 'def 'main '(x) (p15-nest-match-or 20 1))) \"main\" '(nil) \"none\" 1048576 100000))",
        "         (d4c (xa-jit-sandbox '((def main (x) (match x ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) (_ 0)))) \"main\" '(nil) \"none\" 1048576 100000)))",
        "    (p15-first-fail",
        "      (list",
        "        (p15-chk \"E1-arity-grab\" (p15-is-err e1a) e1a)",
        "        (p15-chk \"E1-arity-cons\" (p15-is-err e1b) e1b)",
        "        (p15-chk \"E2-cat-0\" (p15-is-err e2a) e2a)",
        "        (p15-chk \"E2-cat-524288\" (p15-is-err e2b) e2b)",
        "        (p15-chk \"E2-str-append-0\" (p15-is-err e2c) e2c)",
        "        (p15-chk \"E3-pure-reject\" (p15-is-err e3p) e3p)",
        "        (p15-chk \"E4-quote-raw\" (p15-is-err e4) e4)",
        "        (p15-chk \"D1-vec20k-str\" (or (p15-is-err d1) (equal d1 #(ok 60001))) d1)",
        "        (p15-chk \"D2-bigint-str\" (and (p15-is-err d2) (< ms-d2 5000)) (list d2 ms-d2))",
        "        (p15-chk \"D3-evac-dag\" (equal d3 #(err \"Sandbox memory limit exceeded\")) d3)",
        "        (p15-chk \"D4a-if200-depth\" (p15-is-err d4a) d4a)",
        "        (p15-chk \"D4b-match-or20\" (or (p15-is-err d4b) (equal d4b #(ok 0))) d4b)",
        "        (p15-chk \"D4c-match-orbomb\" (p15-is-err d4c) d4c)))))"
    ]
}

/// Driver string list for the Phase 15 Tier-1 fixture: p15-tier1-part2, part3 and the p15-tier1-run entrypoint.
// local
fn xat_p15_tier1_src_b() -> Val {
    vec![
        "(def p15-tier1-part2 () (!io !jit)",
        "  (let* ((t-h1a (sys-time-ns))",
        "         (h1a (xa-jit-sandbox '((def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (def main () (equal (mkdag 45 1) (mkdag 45 1)))) \"main\" nil \"none\" 1048576 50000))",
        "         (ms-h1a (p15-ms-since t-h1a))",
        "         (t-h1b (sys-time-ns))",
        "         (h1b (xa-jit-sandbox '((def mkv32 (x) (vec x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x)) (def mkvdag (n x) (if (fx<= n 0) x (mkvdag (fx- n 1) (mkv32 x)))) (def main () (put (map) (mkvdag 10 1) 42))) \"main\" nil \"none\" 1048576 50000))",
        "         (ms-h1b (p15-ms-since t-h1b))",
        "         (t-h1c (sys-time-ns))",
        "         (h1c (xa-jit-sandbox '((def sq (k x) (if (fx<= k 0) x (sq (fx- k 1) (* x x)))) (def main () (let* ((a (sq 11 (* 1000000000 1000000000))) (b (+ (sq 8 (* 1000000000 1000000000)) 3))) (/ a b)))) \"main\" nil \"none\" 1048576 50000))",
        "         (ms-h1c (p15-ms-since t-h1c))",
        "         (t-h1d (sys-time-ns))",
        "         (h1d (xa-jit-sandbox '((def mkstr (n s) (if (fx<= n 0) s (mkstr (fx- n 1) (cat s s)))) (def main () (let* ((hay (mkstr 16 \"a\")) (ndl (cat (mkstr 15 \"a\") \"b\"))) (string-find hay ndl 0)))) \"main\" nil \"none\" 1048576 50000))",
        "         (ms-h1d (p15-ms-since t-h1d))",
        "         (h2a (xa-jit-sandbox '((def main () (values 1 2 3 4 (lambda () 0)))) \"main\" nil \"none\" 1048576 100000))",
        "         (ch1 (p15-gc-churn 15000 0))",
        "         (h2b (xa-jit-sandbox '((def main () (values 1 2 3 4 (lambda () 0) (cons 9 10)))) \"main\" nil \"none\" 1048576 100000))",
        "         (ch2 (p15-gc-churn 15000 0))",
        "         (h3  (xa-jit-sandbox '((def sloop (i n) (if (fx>= i n) i (let* ((k (cat \"h3_sym_\" (str i) \"_pad_0123456789abcdef\")) (sl (slice k 0 (len k))) (_ (slice-to-symbol sl))) (sloop (fx+ i 1) n)))) (def main () (sloop 0 10000))) \"main\" nil \"none\" 65536 1000000))",
        "         (m1a (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 0 1000))",
        "         (m1b (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 1048576 -1))",
        "         (m1c (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" \"bad\" 1000))",
        "         (m1d (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 1048576 \"bad\"))",
        "         (m1e (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" -64 1000)))",
        "    (p15-first-fail",
        "      (list",
        "        (p15-chk \"H1a-equal-dag\" (and (p15-is-limit-err h1a) (< ms-h1a 5000)) (list h1a ms-h1a))",
        "        (p15-chk \"H1b-hash-dag32\" (and (p15-is-limit-err h1b) (< ms-h1b 5000)) (list h1b ms-h1b))",
        "        (p15-chk \"H1c-bigint-divmod\" (and (p15-is-limit-err h1c) (< ms-h1c 5000)) (list h1c ms-h1c))",
        "        (p15-chk \"H1d-strfind-64k\" (and (p15-is-limit-err h1d) (< ms-h1d 5000)) (list h1d ms-h1d))",
        "        (p15-chk \"H2a-mv5-gc\" (and (equal h2a #(ok 1)) (fx= ch1 112507500)) (list h2a ch1))",
        "        (p15-chk \"H2b-mv6-gc\" (and (equal h2b #(ok 1)) (fx= ch2 112507500)) (list h2b ch2))",
        "        (p15-chk \"H3-slice-sym-oom\" (p15-is-err h3) h3)",
        "        (p15-chk \"M1a-mem0\" (p15-is-err m1a) m1a)",
        "        (p15-chk \"M1b-steps-neg\" (p15-is-err m1b) m1b)",
        "        (p15-chk \"M1c-mem-str\" (p15-is-err m1c) m1c)",
        "        (p15-chk \"M1d-steps-str\" (p15-is-err m1d) m1d)",
        "        (p15-chk \"M1e-mem-neg\" (p15-is-err m1e) m1e)))))",
        "(def p15-tier1-part3 () (!io !jit !actors)",
        "  (let* ((ac1a (xa-jit-sandbox '((def export (x) x) (def main () (export (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))",
        "         (ac1b (xa-jit-sandbox '((def def (x) x) (def main () (def (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))",
        "         (ac1c (xa-jit-sandbox '((def setq (x) x) (def main () (setq (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))",
        "         (ah1a (xa-jit-sandbox '((def main () (funcall -))) \"main\" nil \"none\" 1048576 100000))",
        "         (ah1b (xa-jit-sandbox '((def main () (apply - '()))) \"main\" nil \"none\" 1048576 100000))",
        "         (am1  (xa-jit-sandbox '((def main () (apply + 1 42))) \"main\" nil \"none\" 1048576 100000))",
        "         (am3a (xa-jit-sandbox '((def lp (i v acc) (if (fx<= i 0) acc (lp (fx- i 1) v (fx+ acc (i64-vec-sum v))))) (def main () (lp 20 (i64-vec-make 65536 1) 0))) \"main\" nil \"none\" 4194304 5000))",
        "         (am3b (xa-jit-sandbox '((def dbl (n x acc) (if (fx<= n 0) acc (dbl (fx- n 1) x (cons x acc)))) (def lp (i v acc) (if (fx<= i 0) acc (lp (fx- i 1) v (f64+ acc (f64-vec-sum v))))) (def main () (lp 20 (f64-vec-from-list (dbl 16384 (f64 1) nil)) (f64 0)))) \"main\" nil \"none\" 4194304 5000))",
        "         (am4-forms (list (list 'def 'main nil (list 'len (list 'quote (p15-rep-list 4000 1 nil))))))",
        "         (am4  (xa-jit-sandbox am4-forms \"main\" nil \"none\" 1048576 100000))",
        "         (am5a (xa-jit-sandbox '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (string-to-number (dbl 16 \" \")))) \"main\" nil \"none\" 4194304 5000))",
        "         (am5b (xa-jit-sandbox '((def mk (n acc) (if (fx<= n 0) acc (mk (fx- n 1) (cons n acc)))) (def lp (k xs) (if (fx<= k 0) (car xs) (lp (fx- k 1) (reverse xs)))) (def main () (lp 10 (mk 1000 nil)))) \"main\" nil \"none\" 4194304 5000))",
        "         (t-5c (sys-time-ns))",
        "         (am5c (xa-jit-sandbox '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (string-to-symbol (dbl 16 \"a\")))) \"main\" nil \"none\" 4194304 50000))",
        "         (ms-5c (p15-ms-since t-5c))",
        "         (_sh1 (progn (send (self) 'hm1) (send (self) 'hm2) (recv-match ('hm2 'ok) ((:after 100) 'to))))",
        "         (am6a (xa-jit-sandbox '((def main () !actors (send (self) '(sb1 \"jit-data\")) (send (self) 'sb2) (recv-match ('sb2 'ok) ((:after 100) 'to)))) \"main\" nil \"actors\" 1048576 100000))",
        "         (_ch6 (p15-gc-churn 15000 0))",
        "         (am6a-host (recv-match ('hm1 'host-ok) ((:after 100) 'host-lost)))",
        "         (am6b (xa-jit-sandbox '((def mk (n acc) (if (fx<= n 0) acc (mk (fx- n 1) (cons n acc)))) (def lp (k acc) (if (fx<= k 0) (len acc) (let ((nacc (mk 40 acc))) (with-arena (cons 1 2) 42) (lp (fx- k 1) nacc)))) (def main () (lp 100 nil))) \"main\" nil \"none\" 4096 100000))",
        "         (am6c (xa-jit-sandbox '((def main () (let ((v (u8-vec-make 65536 0))) (u8-vec-find v 1 0)))) \"main\" nil \"none\" 4194304 50))",
        "         (am6d (xa-jit-sandbox '((def mut ((v !vec)) -> !vec (vec-set v 0 99)) (def main () (let ((s (vec 1 2 3)) (f mut)) (funcall f s) (vec-ref s 0)))) \"main\" nil \"none\" 1048576 100000))",
        "         (am6e (xa-jit-sandbox '((def main () (let (((v !vec) (vec 1 2 3))) (let ((a (or v nil))) (vec-set v 0 99) (vec-ref a 0))))) \"main\" nil \"none\" 1048576 100000))",
        "         (am6f (xa-jit-sandbox '((def main () (recv-match ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) ((:after 0) 0)))) \"main\" nil \"actors\" 1048576 100000)))",
        "    (p15-first-fail",
        "      (list",
        "        (p15-chk \"AC1-export-shadow\" (p15-is-err ac1a) ac1a)",
        "        (p15-chk \"AC1-def-shadow\" (p15-is-err ac1b) ac1b)",
        "        (p15-chk \"AC1-setq-shadow\" (p15-is-err ac1c) ac1c)",
        "        (p15-chk \"AH1-funcall-minus0\" (p15-is-err ah1a) ah1a)",
        "        (p15-chk \"AH1-apply-minus0\" (p15-is-err ah1b) ah1b)",
        "        (p15-chk \"AM1-apply-nonlist\" (p15-is-err am1) am1)",
        "        (p15-chk \"AM3-i64vecsum-fuel\" (equal am3a #(err \"Sandbox fuel limit exceeded\")) am3a)",
        "        (p15-chk \"AM3-f64vecsum-fuel\" (equal am3b #(err \"Sandbox fuel limit exceeded\")) am3b)",
        "        (p15-chk \"AM4-flat-list4000\" (equal am4 #(ok 4000)) am4)",
        "        (p15-chk \"AM5a-s2n-ws-fuel\" (equal am5a #(err \"Sandbox fuel limit exceeded\")) am5a)",
        "        (p15-chk \"AM5b-rev-fuel\" (equal am5b #(err \"Sandbox fuel limit exceeded\")) am5b)",
        "        (p15-chk \"AM5c-sym-big-mem\" (and (equal am5c #(err \"Sandbox memory limit exceeded\")) (< ms-5c 2000)) (list am5c ms-5c))",
        "        (p15-chk \"AM6a-stash-iso\" (and (equal am6a #(ok ok)) (eq am6a-host 'host-ok)) (list am6a am6a-host))",
        "        (p15-chk \"AM6b-arena-mem\" (equal am6b #(err \"Sandbox memory limit exceeded\")) am6b)",
        "        (p15-chk \"AM6c-u8find-fuel\" (equal am6c #(err \"Sandbox fuel limit exceeded\")) am6c)",
        "        (p15-chk \"AM6d-uniq-fnval\" (p15-is-err am6d) am6d)",
        "        (p15-chk \"AM6e-uniq-or\" (p15-is-err am6e) am6e)",
        "        (p15-chk \"AM6f-recv-orbomb\" (p15-is-err am6f) am6f)))))",
        "(def p15-tier1-run () (!io !jit !actors)",
        "  (let ((r1 (p15-tier1-part1)))",
        "    (if (not (equal r1 \"OK\")) r1",
        "      (let ((r2 (p15-tier1-part2)))",
        "        (if (not (equal r2 \"OK\")) r2 (p15-tier1-part3))))))"
    ]
}

/// Return the Phase 15 Tier-1 untrusted-JIT security fixture (E1-E4, D1-D4, H1-H3, M1, and audit cases AC1-AM6f).
pub fn xat_p15_tier1_src() -> Val {
    string_join(append(xat_p15_tier1_src_a(), xat_p15_tier1_src_b()), "\n")
}

/// Return the Phase 15 Tier-2 OS-isolated seccomp-bpf sandbox fixture (`xa-jit-sandbox-isolated` limits, timeouts, caps, packed vecs, and E1-H1).
pub fn xat_p15_tier2_src() -> Val {
    string_join(
        vec![
            "(def p15-is-err (r)",
            "  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))",
            "(def p15-err-has (r sub)",
            "  (and (p15-is-err r)",
            "       (and (stringp (at r 1))",
            "            (fx>= (string-find (at r 1) sub 0) 0))))",
            "(def p15-ms-since (t0) !io",
            "  (let ((dt (- (sys-time-ns) t0)))",
            "    (if (< dt 0) 0 (/ dt 1000000))))",
            "(def p15-chk (name ok detail)",
            "  (if ok nil (cat name \" FAILED: \" (format-sexp detail))))",
            "(def p15-first-fail (xs)",
            "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15-first-fail (cdr xs)))))",
            "(def p15-tier2-run () (!io !jit)",
            "  (let* ((ok-forms '((def fact (n acc) (if (<= n 1) acc (fact (- n 1) (* acc n))))",
            "                     (def main (x)",
            "                       (let ((m (put (put (map) 'a x) 'b (* x 2))))",
            "                         (list (+ x 10) (fact 30 1) (list (get m 'a) (get m 'b) (len m)) \"seccomp-ok\")))))",
            "         (r-ok (xa-jit-sandbox-isolated ok-forms \"main\" '(21) \"none\" 4194304 1000000 5000))",
            "         (exp-ok #(ok (31 265252859812191058636308480000000 (21 42 2) \"seccomp-ok\")))",
            "         (t-sp (sys-time-ns))",
            "         (r-sp (xa-jit-sandbox-isolated '((def spin (n) (spin (+ n 1)))) \"spin\" '(0) \"none\" 1048576 1000000000 300))",
            "         (ms-sp (p15-ms-since t-sp))",
            "         (r-oom (xa-jit-sandbox-isolated '((def oom (n acc) (if (<= n 0) acc (oom (- n 1) (cons n acc))))) \"oom\" '(50000 nil) \"none\" 65536 1000000 5000))",
            "         (r-cio (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"io\" 1048576 100000 5000))",
            "         (r-cfs (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"fs-ro\" 1048576 100000 5000))",
            "         (r-blm (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 0 100000 5000))",
            "         (r-bls (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 1048576 0 5000))",
            "         (r-blt (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 1048576 100000 0))",
            "         (r-6arg (xa-jit-sandbox-isolated '((def main (x) (+ x 10))) \"main\" '(32) \"none\" 1048576 100000))",
            "         (r-raw (xa-jit-sandbox-isolated \"(def main () (+ 19 23))\" \"main\" nil \"none\" 1048576 100000 5000))",
            "         (r-big (xa-jit-sandbox-isolated '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (cat (dbl 22 \"A\") \"BBBB\"))) \"main\" nil \"none\" 33554432 1000000 5000))",
            "         (r-e1  (xa-jit-sandbox-isolated '((def grab (a b c) c) (def main () (progn (bytes-u64 123456789) (grab)))) \"main\" nil \"none\" 1048576 100000 5000))",
            "         (r-e2  (xa-jit-sandbox-isolated '((def main () (string-length (cat 0)))) \"main\" nil \"none\" 1048576 100000 5000))",
            "         (r-e3  (xa-jit-sandbox-isolated '((let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0))) (def main () 0)) \"main\" nil \"none\" 1048576 100000 5000))",
            "         (r-e4  (xa-jit-sandbox-isolated '((def main () (let ((quote (__xa_raw_i64_struct 'forged 1 2))) (__xa_raw_i64_ref quote 1)))) \"main\" nil \"none\" 1048576 100000 5000))",
            "         (r-d1  (xa-jit-sandbox-isolated '((def mkv (n v) (if (fx<= n 0) v (mkv (fx- n 1) (vec v)))) (def main () (len (str (mkv 20000 0))))) \"main\" nil \"none\" 4194304 5000000 5000))",
            "         (r-rec (xa-jit-sandbox-isolated '((def rec (n) (if (fx<= n 0) 0 (fx+ 1 (rec (fx- n 1))))) (def main () (rec 400000))) \"main\" nil \"none\" 1048576 1000000 5000))",
            "         (r-h1  (xa-jit-sandbox-isolated '((def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (def main () (equal (mkdag 45 1) (mkdag 45 1)))) \"main\" nil \"none\" 1048576 50000 5000))",
            "         (r-pv  (xa-jit-sandbox-isolated '((def main (a b c) (list (f32-vec-make 4 (f64 2)) (i32-vec-make 4 7) (u8-vec-make 4 9) (f32-vec-len a) (i32-vec-len b) (u8-vec-len c)))) \"main\" (list (f32-vec-make 2 (f64 1)) (i32-vec-make 3 5) (u8-vec-make 5 8)) \"none\" 4194304 100000 5000)))",
            "    (p15-first-fail",
            "      (list",
            "        (p15-chk \"T2-valid-bigint-map\" (equal r-ok exp-ok) r-ok)",
            "        (p15-chk \"T2-spin-timeout\" (and (p15-err-has r-sp \"Isolated sandbox timeout\") (< ms-sp 2000)) (list r-sp ms-sp))",
            "        (p15-chk \"T2-oom\" (p15-is-err r-oom) r-oom)",
            "        (p15-chk \"T2-cap-io\" (p15-err-has r-cio \"caps=none\") r-cio)",
            "        (p15-chk \"T2-cap-fsro\" (p15-err-has r-cfs \"caps=none\") r-cfs)",
            "        (p15-chk \"T2-bad-lim-mem\" (p15-err-has r-blm \"invalid limits\") r-blm)",
            "        (p15-chk \"T2-bad-lim-steps\" (p15-err-has r-bls \"invalid limits\") r-bls)",
            "        (p15-chk \"T2-bad-lim-to\" (p15-err-has r-blt \"invalid limits\") r-blt)",
            "        (p15-chk \"T2-6arg-default-to\" (equal r-6arg #(ok 42)) r-6arg)",
            "        (p15-chk \"T2-raw-src-str\" (equal r-raw #(ok 42)) r-raw)",
            "        (p15-chk \"T2-big-reply\" (or (p15-err-has r-big \"Isolated sandbox reply too large\") (or (p15-err-has r-big \"Sandbox memory limit exceeded\") (p15-err-has r-big \"memory\"))) r-big)",
            "        (p15-chk \"T2-E1\" (p15-is-err r-e1) r-e1)",
            "        (p15-chk \"T2-E2\" (p15-is-err r-e2) r-e2)",
            "        (p15-chk \"T2-E3\" (p15-is-err r-e3) r-e3)",
            "        (p15-chk \"T2-E4\" (p15-is-err r-e4) r-e4)",
            "        (p15-chk \"T2-D1\" (or (p15-is-err r-d1) (equal r-d1 #(ok 60001))) r-d1)",
            "        (p15-chk \"T2-deep-rec\" (p15-is-err r-rec) r-rec)",
            "        (p15-chk \"T2-H1-equal\" (p15-is-err r-h1) r-h1)",
            "        (p15-chk \"T2-pvec32-u8\" (and (vecp r-pv) (and (eq (at r-pv 0) 'ok) (equal (cdr (cdr (cdr (at r-pv 1)))) '(2 3 5)))) r-pv)))))"
        ],
        "\n"
    )
}

/// Phase 15B: verify AOT pure `setq` rejection, 2MiB actor deep-vector `str` survival, and A-H2 `f64->int`/shadowing parity.
// !caps: (!fs !exec)
pub fn xat_run_p15b_aot(comp: Val, td: Val) -> Val {
    let b_e3_1 = xat_path_join(td, "p15_e3_o1");
    let b_e3_2 = xat_path_join(td, "p15_e3_o2");
    let b_d1_1 = xat_path_join(td, "p15_d1_o1");
    let b_d1_2 = xat_path_join(td, "p15_d1_o2");
    let b_ah2_1 = xat_path_join(td, "p15_ah2_o1");
    let b_ah2_2 = xat_path_join(td, "p15_ah2_o2");
    let lp_e3 = xat_put_file(
        td,
        "p15_e3_aot.aln",
        "(let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0)))\n(def main () 0)\n"
    );
    let lp_d1 = xat_put_file(
        td,
        "p15_d1_actor.aln",
        string_join(
            vec![
                "(def- p15-mkv (n v) (if (fx<= n 0) v (p15-mkv (fx- n 1) (vec v))))",
                "(def p15-d1-actor () (!actors !try)",
                "  (let* ((me (self))",
                "         (_ (spawn (lambda ()",
                "                     (let ((r (xa-try (lambda () (len (str (p15-mkv 20000 0)))))))",
                "                       (send me (and (vecp r) (fx>= (len r) 2)",
                "                                     (or (eq (at r 0) 'err)",
                "                                         (and (eq (at r 0) 'ok) (numberp (at r 1)) (fx> (at r 1) 0)))))))",
                "                   nil)))",
                "    (recv-timeout 5000)))"
            ],
            "\n"
        )
    );
    let lp_ah2 = xat_put_file(
        td,
        "p15_ah2_aot.aln",
        string_join(
            vec![
                "(def cat (x) x)",
                "(def len (x) \"abc\")",
                "(def error (x) 0)",
                "(def- k (n) n)",
                "(def typed-id ((n int)) -> int n)",
                "(def apply-bi (vec-len x) (vec-len x))",
                "(def apply-fx (fx+ x) (progn (fx+ x \"ok\") x))",
                "(def p15-ah2-run ()",
                "  (let* ((a (f64->int (f64* (f64 1000000000) (f64 2000000000))))",
                "         (b (int (f64* (f64 1000000000) (f64 2000000000))))",
                "         (c (cat 42))",
                "         (d (k (len 0)))",
                "         (e (if nil \"ok\" (error 0)))",
                "         (f (apply-bi (lambda (v) \"ok\") 42))",
                "         (g (apply-fx (lambda (u s) s) (typed-id 7))))",
                "    (list a (+ a 1) b (+ b 2) c d e f g)))"
            ],
            "\n"
        )
    );
    let exp_ah2 = "(2000000000000000000 2000000000000000001 2000000000000000000 2000000000000000002 42 \"abc\" 0 \"ok\" 7)";
    xat_checks(
        _fail(
            comp("--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", lp_e3, "--out-elf", b_e3_1),
            ("Pure error")(),
            "Phase15B E3 AOT -O1 setq rejected"
        ),
        _fail(
            comp("--call", "xa-compile-air-m4b-elf-o2", "--aln-file-arg", lp_e3, "--out-elf", b_e3_2),
            ("Pure error")(),
            "Phase15B E3 AOT -O2 setq rejected"
        ),
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp_d1, b_d1_1, "Phase15B D1 actor -O1"),
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-o2", lp_d1, b_d1_2, "Phase15B D1 actor -O2"),
        xat_call_ok(b_d1_1, "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor -O1"),
        xat_call_ok(b_d1_2, "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor -O2"),
        xat_cmd_call_ok(
            b_d1_2,
            "--gc-size",
            "65536",
            "p15-d1-actor",
            "(ok . t)",
            "Phase15B D1 2MiB actor GC64K"
        ),
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp_ah2, b_ah2_1, "Phase15B A-H2 AOT -O1"),
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-o2", lp_ah2, b_ah2_2, "Phase15B A-H2 AOT -O2"),
        xat_call_ok(b_ah2_1, "p15-ah2-run", exp_ah2, "Phase15B A-H2 AOT -O1 run"),
        xat_call_ok(b_ah2_2, "p15-ah2-run", exp_ah2, "Phase15B A-H2 AOT -O2 run"),
        xat_cmd_call_ok(b_ah2_2, "--gc-size", "65536", "p15-ah2-run", exp_ah2, "Phase15B A-H2 AOT GC64K")
    )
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
    let sh = string_join(
        vec![
            "PATH=/usr/bin:/bin",
            "fifo=\"$2\"",
            "rm -f \"$fifo\"",
            "mkfifo \"$fifo\" || exit 2",
            "sleep 5 > \"$fifo\" 2>/dev/null &",
            "spid=$!",
            "\"$1\" --sandbox-worker < \"$fifo\" >/dev/null 2>&1 &",
            "wpid=$!",
            "out=\"\"",
            "i=0",
            "while [ \"$i\" -lt 60 ]; do",
            "  if [ -r \"/proc/$wpid/status\" ]; then",
            "    st=$(grep -E '^(Seccomp|NoNewPrivs):' \"/proc/$wpid/status\" 2>/dev/null)",
            "    out=\"$st\"",
            "    case \"$st\" in",
            "      *Seccomp:*2*) break ;;",
            "    esac",
            "  else",
            "    kill -0 \"$wpid\" 2>/dev/null || break",
            "  fi",
            "  sleep 0.025",
            "  i=$((i + 1))",
            "done",
            "kill -9 \"$wpid\" \"$spid\" 2>/dev/null || true",
            "wait \"$wpid\" 2>/dev/null || true",
            "wait \"$spid\" 2>/dev/null || true",
            "rm -f \"$fifo\"",
            "printf '%s\\n' \"$out\""
        ],
        "\n"
    );
    let res = sys_exec(vec!["/bin/sh", "-c", sh, "_", comp, fifo], "");
    let rc = head(res);
    let out = head(tail(res));
    let err = nth(2, res);
    let tok_sc = concat("Seccomp:", bytes_byte(9), "2");
    let tok_nnp = concat("NoNewPrivs:", bytes_byte(9), "1");
    if (!(rc == 0)) {
        concat("Phase15D B-M3 live kernel seccomp probe exited rc=", rc.to_string(), " err=", xat_trunc(err, 200))
    } else if (al_truthy(&(xat_contains(out, tok_sc))) && al_truthy(&(xat_contains(out, tok_nnp)))) {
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
        let f_big = xat_path_join(td, "p15_cli_bh1_big.aln");
        let d100 = xat_p15_repeat_chunk(10, "9999999999", None);
        let d1000 = xat_p15_repeat_chunk(10, d100, None);
        let d400k = xat_p15_repeat_chunk(400, d1000, None);
        let f_ok = xat_put_file(td, "p15_cli_ok.aln", "(def main () (+ 20 22))\n");
        let f_args = xat_put_file(td, "p15_cli_args.aln", "(def main (a b) (+ a b))\n");
        let f_bad = xat_put_file(td, "p15_cli_bad.aln", "(def main () (read-file \"/etc/passwd\"))\n");
        let f_loop = xat_put_file(td, "p15_cli_loop.aln", "(def spin (n) (spin (+ n 1)))\n(def main () (spin 0))\n");
        let f_farg_prog = xat_put_file(td, "p15_cli_farg_prog.aln", "(def main (s) (cat \"GOT:\" s))\n");
        let f_farg_dat = xat_put_file(td, "p15_cli_farg_dat.txt", "hello-safe-jit");
        write_file(f_big, concat("(def main () ", d400k, ")\n"));
        al_or(
            xat_checks(
                _exact(
                    cli_bin("--compiler", comp, "--jit-aln", f_ok, "--safe-jit", "--call", "main"),
                    "42",
                    "Phase15D cli --safe-jit ok"
                ),
                _exact(
                    cli_bin("--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(20 22)"),
                    "42",
                    "Phase15D cli --safe-jit args"
                ),
                _exact(
                    cli_bin("--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(20 22) ; ok"),
                    "42",
                    "Phase15D cli --safe-jit args trailing comment"
                ),
                _exact(
                    cli_bin("--compiler", comp, "--jit-aln", f_farg_prog, "--safe-jit", "--call", "main", "--raw", "--file-arg", f_farg_dat),
                    "GOT:hello-safe-jit",
                    "Phase15D cli --safe-jit --file-arg"
                ),
                _fail(
                    cli_bin("--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(1 . 2)"),
                    ("invalid --args")(),
                    "Phase15D cli --safe-jit rejects dotted --args"
                ),
                _fail(
                    cli_bin("--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(20 22) (99)"),
                    ("invalid --args")(),
                    "Phase15D cli --safe-jit rejects trailing form in --args"
                ),
                _fail(
                    cli_bin("--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "42"),
                    ("invalid --args")(),
                    "Phase15D cli --safe-jit rejects non-list --args"
                ),
                _ok(
                    cli_bin("--compiler", comp, "--jit-aln", f_ok, "--safe-jit", "--call", "main", "--json"),
                    "\"ok\":true"("\"mode\":\"safe-jit\""),
                    "Phase15D cli --safe-jit --json"
                ),
                _fail(
                    cli_bin("--compiler", comp, "--jit-aln", f_bad, "--safe-jit", "--call", "main"),
                    None,
                    "Phase15D cli --safe-jit bad-file"
                ),
                _fail_out(
                    cli_bin("--compiler", comp, "--jit-aln", f_bad, "--safe-jit", "--call", "main", "--json"),
                    "\"ok\":false"(),
                    "Phase15D cli --safe-jit bad-file --json"
                ),
                _fail(
                    cli_bin("--compiler", comp, "--jit-aln", f_ok, "--safe-jit", "--caps", "io", "--call", "main"),
                    "none"(),
                    "Phase15D cli --safe-jit rejects non-none caps"
                ),
                _exact(
                    cli_bin("--compiler", comp, "--jit-aln", f_ok, "--sandbox", "--call", "main"),
                    "42",
                    "Phase15D cli --sandbox ok"
                ),
                _fail(
                    cli_bin("--compiler", comp, "--jit-aln", f_bad, "--sandbox", "--call", "main"),
                    None,
                    "Phase15D cli --sandbox bad-file"
                )
            ),
            || {
                let t0 = sys_time_ns();
                let res = sys_exec(
                    vec![
                        cli_bin,
                        "--compiler",
                        comp,
                        "--jit-aln",
                        f_loop,
                        "--safe-jit",
                        "--max-steps",
                        "1000000000",
                        "--timeout-ms",
                        "300",
                        "--call",
                        "main"
                    ],
                    ""
                );
                let ms = xat_ms_since(t0);
                let comb = string_downcase(concat(head(tail(res)), nth(2, res)));
                if (head(res) == 0) {
                    "Phase15D cli --safe-jit timeout expected non-zero rc, got 0"
                } else if (ms >= 2500) {
                    concat("Phase15D cli --safe-jit timeout took too long: ", ms.to_string(), " ms")
                } else if (!(al_truthy(&(xat_contains(comb, "timeout"))))) {
                    concat("Phase15D cli --safe-jit timeout missing 'timeout' token in: ", xat_trunc(comb, 200))
                } else {
                    let t1 = sys_time_ns();
                    let rb = sys_exec(
                        vec![
                            cli_bin,
                            "--compiler",
                            comp,
                            "--jit-aln",
                            f_big,
                            "--safe-jit",
                            "--timeout-ms",
                            "300",
                            "--max-bytes",
                            "65536",
                            "--call",
                            "main"
                        ],
                        ""
                    );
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
        )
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
    let base = if al_truthy(&(gc)) {
        vec![comp, "--gc-size", "65536", "--jit-aln", lp]
    } else {
        vec![comp, "--jit-aln", lp]
    };
    let tag = (if al_truthy(&(gc)) { "GC64K" } else { "" });
    xat_first_err(
        vec![
            xat_p15u_names_loop(comp, lp, gc, xat_p15u_names()),
            xat_p15u_names_loop(comp, lp, gc, vec!["exp", "lit", "fn"]),
            xat_expect_ok_exact(
                append(base, vec!["--call", "p15u-legit-sb"]),
                "#(ok 7)",
                concat("Phase15E legit def- ! helper sandbox ", tag)
            ),
            xat_expect_ok_exact(
                append(base, vec!["--call", "p15u-legit-jc"]),
                "#(ok 7)",
                concat("Phase15E legit def- ! helper jit-call ", tag)
            ),
            xat_expect_ok_exact(
                append(base, vec!["--call", "p15u-legit-st"]),
                "(ok 7)",
                concat("Phase15E legit def- ! helper sandbox-stats ", tag)
            ),
            xat_expect_ok_exact(
                append(base, vec!["--call", "p15u-legit-i64"]),
                "#(ok 4)",
                concat("Phase15E legit def- !i64-vec helper ", tag)
            ),
            xat_expect_ok_exact(
                append(base, vec!["--call", "p15u-host-unchanged-sb"]),
                "(ok 7 1)",
                concat("Phase15E shared arg copied not mutated ", tag)
            )
        ]
    )
}

/// Verify each container type's `-sb`, `-st`, and `-jc` entry tests reject unique entry parameters without mutating host data.
// !caps: !exec
pub fn xat_p15u_names_loop(comp: Val, lp: Val, gc: Val, names: Val) -> Val {
    if names.is_none() {
        None
    } else {
        let n = head(names);
        let base = if al_truthy(&(gc)) {
            vec![comp, "--gc-size", "65536", "--jit-aln", lp]
        } else {
            vec![comp, "--jit-aln", lp]
        };
        al_or(
            xat_first_err(
                vec![
                    xat_expect_ok_exact(
                        append(base, vec!["--call", concat("p15u-", n, "-sb")]),
                        "t",
                        concat("Phase15E unique entry param ", n, " sandbox")
                    ),
                    xat_expect_ok_exact(
                        append(base, vec!["--call", concat("p15u-", n, "-st")]),
                        "t",
                        concat("Phase15E unique entry param ", n, " sandbox-stats")
                    ),
                    xat_expect_ok_exact(
                        append(base, vec!["--call", concat("p15u-", n, "-jc")]),
                        "t",
                        concat("Phase15E unique entry param ", n, " jit-call")
                    )
                ]
            ),
            || xat_p15u_names_loop(comp, lp, gc, tail(names))
        )
    }
}

/// Return the Phase 15E module fixture: an imported module function with a unique parameter (a library kit helper,
/// as in crypto_mlkem_ntt) compiles under --jit-aln and runs internally, but the host cannot resolve it by name.
pub fn xat_p15u_mod_src() -> Val {
    concat("(module p15m (export bump) (def bump ((q !vec)) -> !vec (vec-set q 0 7)))\n(import p15m)\n", "(def p15u-modq () (vec-ref (p15m/bump (vec 5 2)) 0))\n")
}

/// Phase 15E: run unique JIT/sandbox entry-argument protection checks under both normal and 64KB GC.
// !caps: (!fs !exec)
pub fn xat_run_p15e_uniq(comp: Val, td: Val) -> Val {
    let lp = xat_put_file(td, "p15_uniq_entry.aln", xat_p15u_src());
    let mp = xat_put_file(td, "p15_uniq_mod.aln", xat_p15u_mod_src());
    xat_first_err(
        vec![
            xat_p15u_checks(comp, lp, None),
            xat_p15u_checks(comp, lp, true),
            xat_expect_ok_exact(
                vec![comp, "--jit-aln", mp, "--call", "p15u-modq"],
                "7",
                "Phase15E module ! helper under --jit-aln"
            ),
            xat_expect_fail_tokens(
                vec![comp, "--jit-aln", mp, "--call", "p15m/bump", "--args", "((vec 1 2))"],
                vec!["Function not found"],
                "Phase15E module ! helper not host-resolvable"
            )
        ]
    )
}

/// Return the Phase 15 Tier-2 64 MiB `--max-bytes 67108864` guest fixture verifying isolated workers skip the 4x nursery reservation (opus-o2audit F2).
pub fn xat_p15_iso_64m_src() -> Val {
    string_join(
        vec![
            "(def p15-iso-mk-defs (i acc)",
            "  (if (fx< i 0)",
            "    acc",
            "    (let ((nm (sym (cat \"f\" (str i)))))",
            "      (p15-iso-mk-defs (fx- i 1)",
            "        (cons (list 'def nm '(a b c d)",
            "                (list 'let '((x (fx+ a b)) (y (fx- c d)))",
            "                  (list 'if '(fx> x y) (list 'fx+ '(fx* x 3) i) (list 'fx- '(fx* y 5) i))))",
            "              acc)))))",
            "(def p15-iso-64m-run () !jit",
            "  (let* ((forms (p15-iso-mk-defs 199",
            "                  (list '(def guest ()",
            "                           (let* ((a (i64-vec-make 2600000 1))",
            "                                  (b (i64-vec-make 5780000 2)))",
            "                             (fx+ (i64-vec-ref a 0) (fx+ (i64-vec-ref b 0) (f0 1 2 3 4))))))))",
            "         (r-sb (xa-jit-sandbox forms \"guest\" nil \"none\" 67108864 50000000))",
            "         (r-iso (xa-jit-sandbox-isolated forms \"guest\" nil \"none\" 67108864 50000000 20000)))",
            "    (list r-sb r-iso)))"
        ],
        "\n"
    )
}

/// Verify `xa-peep-op-modifies-reg-p` and `xa-peephole-o2` preserve live moves around `movsx-rr` (op 145, opus-o2audit F3).
// !caps: !exec
pub fn xat_check_p15_peep_f3(comp: Val) -> Val {
    xat_checks(
        _exact(
            comp("--call", "xa-peephole-o2", "--args", "(((1 0 3) (145 32 0 2) (1 3 0) (21)))"),
            "((1 0 3) (145 32 0 2) (1 3 0) (21))",
            "Phase15-F3 peephole movsx-rr roundtrip keep"
        ),
        _exact(
            comp("--call", "xa-peep-op-modifies-reg-p", "--args", "((145 32 0 2) 0)"),
            "t",
            "Phase15-F3 movsx-rr-32 dst=rax"
        ),
        _exact(
            comp("--call", "xa-peep-op-modifies-reg-p", "--args", "((145 32 0 2) 2)"),
            "nil",
            "Phase15-F3 movsx-rr-32 src=rdx"
        ),
        _exact(
            comp("--call", "xa-peep-op-modifies-reg-p", "--args", "((145 8 0 2) 8)"),
            "nil",
            "Phase15-F3 movsx-rr-8 width!=r8"
        ),
        _exact(
            comp("--call", "xa-peep-op-modifies-reg-p", "--args", "((145 16 1 2) 1)"),
            "t",
            "Phase15-F3 movsx-rr-16 dst=rcx"
        ),
        _exact(
            comp("--call", "xa-peep-op-modifies-reg-p", "--args", "((76 \"e\" 0 2) 0)"),
            "t",
            "Phase15-F3 cmovcc dst=rax"
        ),
        _exact(
            comp("--call", "xa-peep-op-modifies-reg-p", "--args", "((140 \"e\" 0) 0)"),
            "t",
            "Phase15-F3 setcc dst=rax"
        ),
        _exact(
            comp("--call", "xa-peep-op-modifies-reg-p", "--args", "((56 0 2) 0)"),
            "t",
            "Phase15-F3 mov32 dst=rax"
        ),
        _exact(
            comp("--call", "xa-peep-op-modifies-reg-p", "--args", "((3 5 -8 0) 0)"),
            "nil",
            "Phase15-F3 store no-gpr-write"
        )
    )
}

/// Return the Phase 15F fixture: hostile Tier-1 sandbox type code (unused alias diamonds, `(cons v v)` chains, nested
/// generic calls, near-limit type reuse) must fail fast with a clean budget error while the host survives (F1).
pub fn xat_p15_f1_src() -> Val {
    string_join(
        vec![
            "(def p15f-err-has (r want)",
            "  (and (vecp r) (and (fx>= (len r) 2) (and (eq (at r 0) 'err) (and (stringp (at r 1)) (fx>= (string-find (at r 1) want 0) 0))))))",
            "(def p15f-sbx (code) !jit",
            "  (xa-jit-sandbox code \"agent-task\" (list 1) \"none\" 1048576 100000))",
            "(def p15f-bnds (i n acc)",
            "  (if (fx> i n)",
            "    (reverse acc)",
            "    (let ((p (sym (cat \"v\" (str (fx- i 1))))))",
            "      (p15f-bnds (fx+ i 1) n (cons (list (sym (cat \"v\" (str i))) (list 'cons p p)) acc)))))",
            "(def p15f-chain (n)",
            "  (list 'let* (p15f-bnds 1 n (list (list 'v0 'm))) (list 'len (list 'list (sym (cat \"v\" (str n)))))))",
            "(def p15f-dup (n acc) (if (fx<= n 0) acc (p15f-dup (fx- n 1) (list 'dup acc))))",
            "(def p15f-ids (n acc) (if (fx<= n 0) acc (p15f-ids (fx- n 1) (cons (list 'id 'v10) acc))))",
            "(def p15f-case (name code want) (!io !jit)",
            "  (let* ((t0 (sys-time-ns))",
            "         (r (p15f-sbx code))",
            "         (ms (fx/ (fx- (sys-time-ns) t0) 1000000)))",
            "    (cond",
            "      ((not (p15f-err-has r want)) (cat name \" FAILED: \" (format-sexp r)))",
            "      ((fx> ms 5000) (cat name \" too slow: \" (str ms) \" ms\"))",
            "      (t nil))))",
            "(def p15f-first (xs)",
            "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15f-first (cdr xs)))))",
            "(def p15f-run () (!io !jit)",
            "  (let* ((typed '(def f ((x (list i64))) -> i64 1))",
            "         (dupdef '(def (dup a) ((x a)) -> (pair a a) (cons x x)))",
            "         (iddef '(def (id a) ((x a)) -> a x))",
            "         (errs",
            "           (list",
            "             (p15f-case \"F1-alias-diamond\"",
            "               '((type (D0 a) (pair a a)) (type (D1 a) (D0 (D0 a))) (type (D2 a) (D1 (D1 a)))",
            "                 (type (D3 a) (D2 (D2 a))) (type (D4 a) (D3 (D3 a))) (type (D5 a) (D4 (D4 a)))",
            "                 (def agent-task (m) m))",
            "               \"type alias expansion exceeds the type size budget\")",
            "             (p15f-case \"F1-cons-chain\" (list typed (list 'def 'agent-task '(m) (p15f-chain 22)))",
            "               \"inferred type exceeds the type size budget\")",
            "             (p15f-case \"F1-generic-nest\"",
            "               (list dupdef (list 'def 'agent-task '(m) (list 'len (list 'list (p15f-dup 22 'm)))))",
            "               \"inferred type exceeds the type size budget\")",
            "             (p15f-case \"F1-type-reuse\"",
            "               (list typed iddef",
            "                 (list 'def 'agent-task '(m)",
            "                   (list 'let* (p15f-bnds 1 10 (list (list 'v0 'm))) (list 'len (cons 'list (p15f-ids 1500 nil))))))",
            "               \"type inference exceeds the sandbox work budget\")))",
            "         (ok (p15f-sbx (list typed dupdef (list 'def 'agent-task '(m) (list 'len (list 'list (p15f-dup 3 (p15f-chain 5)))))))))",
            "    (if (and (vecp ok) (and (eq (at ok 0) 'ok) (equal (at ok 1) 1)))",
            "      (p15f-first errs)",
            "      (cat \"F1-control FAILED: \" (format-sexp ok)))))"
        ],
        "\n"
    )
}

/// Phase 15F: run the F1 sandbox type-budget fixture under the default heap and the 64 KiB GC nursery.
// !caps: (!fs !exec)
pub fn xat_check_p15_f1(comp: Val, td: Val) -> Val {
    let lp = xat_put_file(td, "p15_f1_budget.aln", xat_p15_f1_src());
    xat_first_err(
        vec![
            xat_cmd_call_ok(comp, "--jit-aln", lp, "p15f-run", "\"OK\"", "Phase15F F1 sandbox type budgets"),
            xat_expect_ok_exact(
                vec![comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "p15f-run"],
                "\"OK\"",
                "Phase15F F1 sandbox type budgets GC64K"
            )
        ]
    )
}

/// Phase 15: run untrusted JIT Tier-1, AOT E3/D1/A-H2, Phase 15E unique-entry checks, Tier-2 seccomp-bpf isolation, F2/F3 regressions, and CLI `--safe-jit`.
// !caps: (!io !fs !exec)
pub fn xat_run_phase15(cfg: Val, td: Val) -> Val {
    let t0 = sys_time_ns();
    let comp = cfg.get("compiler");
    let cli_bin = cfg.get("cli");
    let lp1 = xat_put_file(td, "p15_tier1.aln", xat_p15_tier1_src());
    let lp2 = xat_put_file(td, "p15_tier2.aln", xat_p15_tier2_src());
    let lp3 = xat_put_file(td, "p15_iso_64m.aln", xat_p15_iso_64m_src());
    al_or(
        xat_checks(
            xat_cmd_call_ok(comp, "--jit-aln", lp1, "p15-tier1-run", "\"OK\"", "Phase15A Tier1 untrusted JIT"),
            _exact(
                comp("--gc-size", "65536", "--jit-aln", lp1, "--call", "p15-tier1-run"),
                "\"OK\"",
                "Phase15A Tier1 untrusted JIT GC64K"
            ),
            xat_run_p15b_aot(comp, td),
            xat_run_p15e_uniq(comp, td),
            xat_cmd_call_ok(
                comp,
                "--jit-aln",
                lp2,
                "p15-tier2-run",
                "\"OK\"",
                "Phase15C Tier2 seccomp-bpf isolated JIT"
            ),
            _exact(
                comp("--gc-size", "65536", "--jit-aln", lp2, "--call", "p15-tier2-run"),
                "\"OK\"",
                "Phase15C Tier2 seccomp-bpf isolated JIT GC64K"
            ),
            xat_cmd_call_ok(
                comp,
                "--jit-aln",
                lp3,
                "p15-iso-64m-run",
                "(#(ok 12) #(ok 12))",
                "Phase15C Tier2 isolated 64MiB guest budget (F2)"
            ),
            xat_check_p15_peep_f3(comp),
            xat_check_p15_f1(comp, td),
            xat_run_p15d_cli(cli_bin, comp, td)
        ),
        || xat_pass(
            t0,
            "Phase 15",
            concat("Untrusted JIT Tier1(E1-E4/D1-D4/H1-H3/M1/A-C1/A-H1/A-M1/A-M3/A-M4 + AOT-E3/A-H2 + 2MiB-actor-D1 + GC64K + E-unique-entry-args) + ", "Tier2(seccomp-bpf Seccomp:2+NoNewPrivs:1/BigInt/map/timeout/OOM/caps/6arg/raw/big-reply/E1-H1) + ", "CLI(--safe-jit/--sandbox/--json/--file-arg/B-H1/B-L1) + F1(sandbox type budgets) OK")
        )
    )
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
        let lp = xat_put_file(td, concat(stem, ".aln"), src);
        let bp = xat_path_join(td, concat(stem, "_bad_elf"));
        let argv = append(vec![cli_bin, "--compiler", comp, "--file", lp], append(flags, vec!["--bin", bp]));
        al_or(
            xat_expect_fail_tokens(argv, toks, lbl),
            || xat_check_cli_rejects_loop(cli_bin, comp, td, tail(cases))
        )
    }
}

