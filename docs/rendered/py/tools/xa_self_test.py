# [Alien pure view (python) | 53 fns, 0 structs | 24 effectful]
# effects: sys-exec=7, spawn=1
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
    if type(x) is int: return x
    if type(x) is float:
        if x != x or x == float("inf") or x == float("-inf"): raise ValueError("int of a non-finite float")
        return int(x)
    if type(x) is str:
        i, n = 0, len(x)
        while i < n and x[i] in " \t\n\r": i += 1
        j = i + 1 if i < n and x[i] in "+-" else i
        k = j
        while k < n and "0" <= x[k] <= "9": k += 1
        return int(x[i:k]) if k > j else 0
    raise TypeError("int: unsupported operand")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Strict --only parsing: decimal digits only, 1-2 chars, and < total phases (24).
# Check that a CLI argument string consists solely of ASCII decimal digits.
def xat_all_digits(s, idx, n):
    if (idx >= n):
        return True
    elif ((al_at(s, idx) >= 48) and (al_at(s, idx) <= 57)):
        return xat_all_digits(s, al_wrap((idx + 1)), n)
    else:
        return None

# Validate and store `--only N` (strictly 0..23).
def xat_parse_only(cfg, v):
    if ((al_len(v) > 0) and
        (al_len(v) <= 2) and
        al_truthy(xat_all_digits(v, 0, al_len(v))) and
        (al_int(v) < 24)):
        return map_put(cfg, "only", al_int(v))
    else:
        return map_put(cfg, "bad-arg", ("--only expects a phase number 0..23, got '" + xat_trunc(v, 40) + "'"))

# Validate and store `--jobs N` (strictly 1..64).
def xat_parse_jobs(cfg, v):
    if ((al_len(v) > 0) and (al_len(v) <= 2) and al_truthy(xat_all_digits(v, 0, al_len(v)))):
        n = al_int(v)
        if ((n >= 1) and (n <= 64)):
            return map_put(cfg, "jobs", n)
        else:
            return map_put(cfg, "bad-arg", ("--jobs expects an integer 1..64, got '" + xat_trunc(v, 40) + "'"))
    else:
        return map_put(cfg, "bad-arg", ("--jobs expects an integer 1..64, got '" + xat_trunc(v, 40) + "'"))

# Check integer membership in a phase-number list (for duplicate detection and Phase 6 cookie checks).
def xat_int_in_list(x, xs):
    if (xs is None):
        return None
    elif al_num_eq(x, head(xs)):
        return True
    else:
        return xat_int_in_list(x, tail(xs))

# Parse a comma-separated `--phases` list, rejecting out-of-range or duplicate phase numbers.
def xat_parse_phases_loop(s, acc):
    c = string_find(s, ",", 0)
    tok = (s if (c < 0) else al_sub(s, 0, c))
    if (not ((al_len(tok) > 0) and
        (al_len(tok) <= 2) and
        al_truthy(xat_all_digits(tok, 0, al_len(tok))) and
        (al_int(tok) < 24))):
        return cons(("--phases expects comma-separated numbers 0..23, got '" + xat_trunc(s, 40) + "'"), None)
    else:
        p = al_int(tok)
        if al_truthy(xat_int_in_list(p, acc)):
            return cons(("--phases contains duplicate phase " + str(p)), None)
        elif (c < 0):
            return cons(None, reverse(cons(p, acc)))
        else:
            return xat_parse_phases_loop(al_sub(s, al_wrap((c + 1)), al_len(s)), cons(p, acc))

# Parse `--phases LIST` into the config map or record a `bad-arg` usage error.
def xat_parse_phases(cfg, v):
    res = xat_parse_phases_loop(v, None)
    if (not (head(res) is None)):
        return map_put(cfg, "bad-arg", head(res))
    else:
        return map_put(cfg, "phases", tail(res))

# Parse all CLI flags (`--dir`, `--compiler`, `--eval`, `--linker`, `--cli`, `--only`, `--phases`, `--jobs`, `--worker`, etc.).
def xat_parse_args_loop(args, cfg):
    if ((args is None) or al_truthy(cfg.get("bad-arg"))):
        return cfg
    else:
        a = head(args)
        rem = tail(args)
        if (al_truthy(member(
                a,
                [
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
            )) and
            ((rem is None) or
                al_equal(head(rem), "") or
                al_truthy(xat_startswith(head(rem), "--")) or
                al_equal(head(rem), "-h"))):
            return map_put(cfg, "bad-arg", ("missing value for " + a))
        elif (al_equal(a, "--dir") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "dir", head(rem)))
        elif (al_equal(a, "--compiler") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "compiler", head(rem)))
        elif (al_equal(a, "--eval") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "eval", head(rem)))
        elif (al_equal(a, "--linker") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "linker", head(rem)))
        elif (al_equal(a, "--cli") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "cli", head(rem)))
        elif (al_equal(a, "--only") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), xat_parse_only(cfg, head(rem)))
        elif (al_equal(a, "--jobs") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), xat_parse_jobs(cfg, head(rem)))
        elif (al_equal(a, "--phases") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), xat_parse_phases(cfg, head(rem)))
        elif al_equal(a, "--worker"):
            return xat_parse_args_loop(rem, map_put(cfg, "worker", True))
        elif al_equal(a, "--skip-bootstrap"):
            return xat_parse_args_loop(rem, map_put(cfg, "skip-bootstrap", True))
        elif (al_equal(a, "--skip-out") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "skip-out", head(rem)))
        elif (al_equal(a, "--summary-out") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "summary-out", head(rem)))
        elif (al_equal(a, "--work-dir") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), (
                map_put(cfg, "work-dir", head(rem))
                if ((al_len(head(rem)) > 1) and al_num_eq(al_at(head(rem), 0), 47))
                else map_put(cfg, "bad-arg", ("--work-dir expects an absolute path, got '" + xat_trunc(head(rem), 60) + "'"))
            ))
        elif (al_equal(a, "--regress-dir") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "regress-dir", head(rem)))
        elif (al_equal(a, "--help") or al_equal(a, "-h")):
            return xat_parse_args_loop(rem, map_put(cfg, "help", True))
        else:
            return xat_parse_args_loop(rem, map_put(cfg, "bad-arg", ("unknown or incomplete argument '" + xat_trunc(a, 60) + "'")))

# Parse CLI arguments into a config map and reject mutually exclusive `--only` + `--phases`.
def xat_parse_args(args):
    cfg = xat_parse_args_loop(args, xat_default_cfg())
    if (not (cfg.get("bad-arg") is None)):
        return cfg
    elif ((cfg.get("only") >= 0) and (not (cfg.get("phases") is None))):
        return map_put(cfg, "bad-arg", "--only and --phases cannot be combined")
    elif ((not (cfg.get("skip-bootstrap") is None)) and al_num_eq(cfg.get("only"), 2)):
        return map_put(cfg, "bad-arg", "--skip-bootstrap cannot be combined with --only 2")
    else:
        return cfg

# Create a private 0700 run directory under the requested parent or the system temp root.
# !caps: !exec
def xat_mktemp_dir(parent):
    ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            ("PATH=/usr/bin:/bin; umask 077; d=$1; " + "if [ -n \"$d\" ]; then mkdir -p \"$d\" || exit 1; else d=${TMPDIR:-/tmp}; fi; " + "case $d in /*) ;; *) d=$PWD/$d ;; esac; mktemp -d \"$d/xa_self_test.XXXXXXXX\""),
            "sh",
            parent
        ],
        ""
    )
    rc = nth(0, ex)
    td = xat_rstrip_nl(nth(1, ex))
    if (al_num_eq(rc, 0) and (al_len(td) > 0) and al_num_eq(al_at(td, 0), 47)):
        return cons(True, td)
    else:
        return cons(None, ("Could not create private temp dir: " + xat_trim(nth(2, ex))))

# Run the native phase subset and mark Linux-only or otherwise unported coverage separately.
# !caps: (!io !fs !exec)
def xat_darwin_phase(n, cfg, td):
    phase = str(n)
    label = ("Phase " + phase + ": Linux ELF/kernel or unported fixtures")
    append_file(xat_path_join(td, "skips.log"), ("Darwin|" + label + "\n"))
    if (not al_truthy(xat_int_in_list(n, [1, 6, 7, 8, 9, 17, 18, 19, 21]))):
        return sym("xat-skipped")
    else:
        root = xat_sl_root(cfg.get("dir"))
        cwd = sys_getcwd()
        r = sys_exec(
            [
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
        )
        if al_equal(head(tail(r)), ""):
            None
        else:
            print(xat_rstrip_nl(head(tail(r))))
        if al_num_eq(head(r), 0):
            return None
        else:
            return ("Darwin Phase " + phase + " failed (rc=" + str(head(r)) + "): " + nth(2, r))

# Dispatch phase index 0..23, using the native Mach-O subset instead of executing Linux ELF fixtures on Darwin.
# !caps: (!io !fs !net !exec !actors !try)
def xat_run_phase_n(n, cfg, td, pexp):
    if al_num_eq(n, 0):
        return (xat_run_phase0(cfg), pexp)
    elif al_truthy(cfg.get("darwin")):
        return (xat_darwin_phase(n, cfg, td), pexp)
    elif al_num_eq(n, 1):
        return xat_run_phase1(cfg, td)
    elif al_num_eq(n, 2):
        return (xat_run_phase2(cfg, td), pexp)
    elif al_num_eq(n, 3):
        if al_equal(pexp, ""):
            return ((xat_skip("Phase 1 parity result", "Phase 3 (depends on a passing Phase 1)", td), sym("xat-skipped"))[-1], pexp)
        else:
            return (xat_run_phase3(cfg, td, pexp), pexp)
    elif al_num_eq(n, 4):
        return (xat_run_phase4(cfg, td), pexp)
    elif al_num_eq(n, 5):
        return (xat_run_phase5(cfg, td), pexp)
    elif al_num_eq(n, 6):
        return (xat_run_phase6(cfg, td), pexp)
    elif al_num_eq(n, 7):
        return (xat_run_phase7(cfg, td), pexp)
    elif al_num_eq(n, 8):
        return (xat_run_phase8(cfg, td), pexp)
    elif al_num_eq(n, 9):
        return (xat_run_phase9(cfg, td), pexp)
    elif al_num_eq(n, 10):
        return (xat_run_phase10(cfg, td), pexp)
    elif al_num_eq(n, 11):
        return (xat_run_phase11(cfg, td), pexp)
    elif al_num_eq(n, 12):
        return (xat_run_phase12(cfg, td), pexp)
    elif al_num_eq(n, 13):
        return (xat_run_phase13(cfg, td), pexp)
    elif al_num_eq(n, 14):
        return (xat_run_phase14(cfg, td), pexp)
    elif al_num_eq(n, 15):
        return (xat_run_phase15(cfg, td), pexp)
    elif al_num_eq(n, 16):
        return (xat_run_phase16(cfg, td), pexp)
    elif al_num_eq(n, 17):
        return (xat_run_phase17(cfg, td), pexp)
    elif al_num_eq(n, 18):
        return (xat_run_phase18(cfg, td), pexp)
    elif al_num_eq(n, 19):
        return (xat_run_phase19(cfg, td), pexp)
    elif al_num_eq(n, 20):
        return (xat_run_phase20(cfg, td), pexp)
    elif al_num_eq(n, 21):
        return (xat_run_phase21(cfg, td), pexp)
    elif al_num_eq(n, 22):
        return (xat_run_sec_toolchain(cfg, td), pexp)
    else:
        return (xat_run_regress(cfg, td), pexp)

# Return the total number of self-test phases (24: Phases 0..23).
def xat_total_phases():
    return 24

# Return the ordered list of all phase numbers `0..23`.
def xat_all_phase_nums():
    return [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23]

# Ensure phase 1 produces its parity data before phase 3 when both are requested.
def xat_order_phase_deps(phases, defer_3):
    if (phases is None):
        return None
    elif al_num_eq(head(phases), 1):
        if al_truthy(defer_3):
            return cons(1, cons(3, tail(phases)))
        else:
            return phases
    elif (al_num_eq(head(phases), 3) and al_truthy(xat_int_in_list(1, tail(phases)))):
        return xat_order_phase_deps(tail(phases), True)
    else:
        return cons(head(phases), xat_order_phase_deps(tail(phases), defer_3))

# Determine the phase list to run from `--only`, `--phases`, or all 24 phases by default.
def xat_selected_phases(cfg):
    if (cfg.get("only") >= 0):
        return [cfg.get("only")]
    elif (not (cfg.get("phases") is None)):
        return xat_order_phase_deps(cfg.get("phases"), None)
    else:
        return xat_all_phase_nums()

# Pretty-print each `tool|label` record from `skips.log` in the final test summary (tool "=": a forwarded child skip,
# printed verbatim).
# !caps: (!io)
def xat_print_skips_loop(s, idx, n):
    if (idx >= n):
        return None
    else:
        nl = string_find(s, "\n", idx)
        end = (n if (nl < 0) else nl)
        line = al_sub(s, idx, end)
        bar = string_find(line, "|", 0)
        if (bar < 0):
            None
        else:
            tool = al_sub(line, 0, bar)
            label = al_sub(line, al_wrap((bar + 1)), al_len(line))
            print(("  [SKIP] " + label + (" on Darwin" if al_equal(tool, "Darwin") else ("" if al_equal(tool, "=") else (": " + tool + " not found")))))
        return xat_print_skips_loop(s, al_wrap((end + 1)), n)

# Runs selected phases sequentially, threading Phase 1 parity output into Phase 3.
# A phase that returns the symbol xat-skipped (never a list/string, which are failure values) executed nothing: it counts as SKIPPED, never as passed.
# A passing phase during which skips.log grew counts as passed-with-skips.
# Returns (list npass fail-list nphase-with-skips nphase-skipped).
# Count the total number of `[SKIP]` entries logged so far in a temp directory.
# !caps: !fs
def xat_skip_count(td):
    sk = xat_read_skips(td)
    return xat_count_lines_loop(sk, 0, al_len(sk), 0)

# Execute a selected list of phases sequentially, threading Phase 1 parity output into Phase 3 and tracking skips/failures.
# !caps: (!io !fs !net !exec !actors !try)
def xat_run_phase_list(phases, cfg, td, pexp, npass, fails, nws, nps):
    if (phases is None):
        return [npass, reverse(fails), nws, nps]
    else:
        n = head(phases)
        sk0 = xat_skip_count(td)
        e, pe2 = (
    (xat_skip("=", "Phase 2: omitted via --skip-bootstrap", td), (sym("xat-skipped"), pexp))[-1]
    if (al_num_eq(n, 2) and (not (cfg.get("skip-bootstrap") is None)))
    else xat_run_phase_n(n, cfg, td, pexp)
)
        pexp2 = (pe2 if al_num_eq(n, 1) else pexp)
        if (e is None):
            return xat_run_phase_list(tail(phases), cfg, td, pexp2, al_wrap((npass + 1)), fails, (al_wrap((nws + 1)) if (xat_skip_count(td) > sk0) else nws), nps)
        elif al_eq(e, sym("xat-skipped")):
            print(("  [SKIP] Phase " + str(n) + " executed nothing"))
            return xat_run_phase_list(tail(phases), cfg, td, pexp2, npass, fails, nws, al_wrap((nps + 1)))
        else:
            print(("  [FAIL] " + e))
            return xat_run_phase_list(tail(phases), cfg, td, pexp2, npass, cons(e, fails), nws, nps)

# Print each accumulated failure message under the final `Failed phases:` summary.
# !caps: !io
def xat_print_fails(fails):
    if (fails is None):
        return None
    else:
        print(("  [FAIL] " + head(fails)))
        return xat_print_fails(tail(fails))

# Replace newlines with spaces so multi-line failure diagnostics fit one line per entry in worker summary files.
def xat_flatten_str_loop(s, idx, n, acc):
    if (idx >= n):
        return string_join(reverse(acc), " ")
    else:
        nl = string_find(s, "\n", idx)
        if (nl < 0):
            return string_join(reverse(cons(al_sub(s, idx, n), acc)), " ")
        else:
            return xat_flatten_str_loop(s, al_wrap((nl + 1)), n, cons(al_sub(s, idx, nl), acc))

# Remove CR bytes before flattening a failure string for single-line summary serialization.
def xat_strip_cr_loop(s, idx, n, acc):
    if (idx >= n):
        return string_join(reverse(acc), "")
    else:
        cr = string_find(s, "\r", idx)
        if (cr < 0):
            return string_join(reverse(cons(al_sub(s, idx, n), acc)), "")
        else:
            return xat_strip_cr_loop(s, al_wrap((cr + 1)), n, cons(al_sub(s, idx, cr), acc))

# Normalize a failure message to a single non-empty trimmed line for worker summary handoff.
def xat_flatten_fail(s):
    s2 = xat_strip_cr_loop(s, 0, al_len(s), None)
    flat = xat_trim(xat_flatten_str_loop(s2, 0, al_len(s2), None))
    if al_equal(flat, ""):
        return "(empty failure)"
    else:
        return flat

# Flatten every failure string in a list for writing to `--summary-out`.
def xat_map_flatten_fails(fails, acc):
    if (fails is None):
        return reverse(acc)
    else:
        return xat_map_flatten_fails(tail(fails), cons(xat_flatten_fail(head(fails)), acc))

# Persist a parallel phase worker's skips and pass/skip/fail summary to `--skip-out` and `--summary-out`.
# !caps: !fs
def xat_write_worker_outs(cfg, skips, npass, nws, nps, fails):
    skip_out = cfg.get("skip-out")
    sum_out = cfg.get("summary-out")
    if ((not (skip_out is None)) and (not al_equal(skip_out, ""))):
        write_file(skip_out, skips)
    if ((not (sum_out is None)) and (not al_equal(sum_out, ""))):
        hdr = [str(npass), str(nws), str(nps)]
        lines = xat_append_list(hdr, xat_map_flatten_fails(fails, None))
        return write_file(sum_out, (string_join(lines, "\n") + "\n"))
    else:
        return None

# Write worker outputs or print the top-level summary banner, clean up the temp dir, and return exit code 0 or 1.
# !caps: (!io !fs !exec)
def xat_cleanup_and_finish_cfg(cfg, td, t0, res):
    skips = xat_read_skips(td)
    nskip = xat_count_lines_loop(skips, 0, al_len(skips), 0)
    npass = head(res)
    fails = head(tail(res))
    nws = nth(2, res)
    nps = nth(3, res)
    nfail = xat_list_len(fails)
    tot_ms = xat_ms_since(t0)
    worker_p = al_bool((not (cfg.get("worker") is None)))
    xat_write_worker_outs(cfg, skips, npass, nws, nps, fails)
    if (not al_truthy(worker_p)):
        print(("=== SUMMARY: PASS=" + str(al_wrap((npass - nws))) + " PASS-WITH-SKIPS=" + str(nws) + " SKIPPED-PHASES=" + str(nps) + " FAIL=" + str(nfail) + " SKIP=" + str(nskip) + " (phases fully passed / phases passed with some sub-checks skipped / phases that executed nothing / phases failed / optional-tool checks skipped) ==="))
        if (nskip > 0):
            print("Skipped checks (NOT counted as PASS):")
            xat_print_skips_loop(skips, 0, al_len(skips))
        if (nfail > 0):
            print("Failed phases:")
            xat_print_fails(fails)
    xat_dm_kill_leftovers(td)
    sys_exec(["/bin/rm", "-rf", "--", td], "")
    if al_num_eq(al_wrap((npass + nfail)), 0):
        if (not al_truthy(worker_p)):
            print(
                (
                    "FAILED: zero phases executed; every selected phase was skipped (nothing was verified)"
                    if (nps > 0)
                    else "FAILED: zero phases executed (nothing was verified)"
                )
            )
        return 1
    elif al_num_eq(nfail, 0):
        if (not al_truthy(worker_p)):
            if ((nskip > 0) or (nps > 0)):
                print(("PASSED WITH " + str(nskip) + " SKIPPED CHECKS: " + str(al_wrap((npass - nws))) + " phases fully passed, " + str(nws) + " passed with skipped sub-checks, " + str(nps) + " phases skipped entirely (see [SKIP] lines; skipped checks are NOT verified) (" + str(tot_ms) + " ms total)"))
            else:
                print(("ALL " + str(npass) + " PURE-LISP ZERO-PYTHON VERIFICATION PHASES PASSED (" + str(tot_ms) + " ms total, 0 optional-tool checks SKIPPED)!"))
        return 0
    else:
        if (not al_truthy(worker_p)):
            print(("FAILED: " + str(nfail) + " phase(s) after " + str(tot_ms) + " ms"))
        return 1

# Convenience wrapper around `xat-cleanup-and-finish-cfg` using default configuration.
# !caps: (!io !fs !exec)
def xat_cleanup_and_finish(td, t0, res):
    return xat_cleanup_and_finish_cfg(xat_default_cfg(), td, t0, res)

# Assemble the shared path flags forwarded to every parallel `--worker` child process.
def xat_build_worker_base_args(cfg):
    base = [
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
    ]
    return base

# Canonical indices 0..21 correspond to Phases 0..22 display order:
# 0, 1+3, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22.
# Phase 23 (Regress) work units are scheduled in the SAME unified worker pool right behind them!
# Dispatch queue is ordered LPT (longest-processing-time-first) to minimize tail latency.
def xat_lpt_phase_buckets():
    return [
        [sym("phase"), 5, "6"],
        [sym("phase"), 16, "17"],
        [sym("phase"), 17, "18"],
        [sym("phase"), 20, "21"],
        [sym("phase"), 2, "2"],
        [sym("phase"), 21, "22"],
        [sym("phase"), 14, "15"],
        [sym("phase"), 12, "13"],
        [sym("phase"), 4, "5"],
        [sym("phase"), 10, "11"],
        [sym("phase"), 11, "12"],
        [sym("phase"), 8, "9"],
        [sym("phase"), 18, "19"],
        [sym("phase"), 9, "10"],
        [sym("phase"), 13, "14"],
        [sym("phase"), 0, "0"],
        [sym("phase"), 15, "16"],
        [sym("phase"), 19, "20"],
        [sym("phase"), 3, "4"],
        [sym("phase"), 1, "1,3"],
        [sym("phase"), 6, "7"],
        [sym("phase"), 7, "8"]
    ]

# Filter Phase 2 bucket out of LPT list when --skip-bootstrap is set.
def xat_filter_lpt_buckets(buckets, skip_boot):
    if (buckets is None):
        return None
    elif (al_truthy(skip_boot) and al_equal(al_at(head(buckets), 2), "2")):
        return xat_filter_lpt_buckets(tail(buckets), skip_boot)
    else:
        return cons(head(buckets), xat_filter_lpt_buckets(tail(buckets), skip_boot))

# Return the canonical ordered list of all 22 self-test phase specs (`"0"` through `"22"`, with `"1,3"` paired) for ordered output aggregation.
def xat_canonical_specs_22():
    return [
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

# Unified worker actor: handles both Phase 0..22 subprocess buckets and Phase 23 regress units
# in the same pool of `jobs` workers so zero cores sit idle on the tail!
# !caps: (!actors !fs !net !exec !try)
def xat_unified_worker(parent, wid, self_exe, base_args, comp, eval_bin, qemu, td, dm, dm_tried):
    job = recv()
    if (job is None):
        xat_dm_stop(dm)
        return None
    elif al_eq(al_at(job, 0), sym("phase")):
        idx = al_at(job, 1)
        spec = al_at(job, 2)
        skip_p = (td + "/w_" + str(idx) + ".skips")
        sum_p = (td + "/w_" + str(idx) + ".sum")
        w_args = [
            "--phases",
            spec,
            "--jobs",
            "1",
            "--worker",
            "--work-dir",
            (td + "/c_" + str(idx)),
            "--skip-out",
            skip_p,
            "--summary-out",
            sum_p
        ]
        argv = cons(self_exe, xat_append_list(base_args, w_args))
        tr = xa_try((lambda : sys_exec(argv, "")))
        res = (
            al_at(tr, 1)
            if (vecp(tr) and al_eq(al_at(tr, 0), sym("ok")))
            else [-1, "", ("phase worker exception: " + str(al_at(tr, 1)))]
        )
        send(parent, [sym("ph-ok"), self(), idx, spec, head(res), head(tail(res)), nth(2, res)])
        return xat_unified_worker(parent, wid, self_exe, base_args, comp, eval_bin, qemu, td, dm, dm_tried)
    else:
        need_dm = ((xat_rg_unit_needs_dm_p(job) if (not al_truthy(dm_tried)) else None) if (dm is None) else None)
        dm2 = (xat_dm_start(comp, td, ("u" + str(wid))) if al_truthy(need_dm) else dm)
        tried2 = (True if al_truthy(need_dm) else dm_tried)
        name = al_at(job, 3)
        tr = xa_try((lambda : xat_rg_exec_unit(dm2, comp, eval_bin, qemu, td, job)))
        ok_p = (vecp(tr) and al_eq(al_at(tr, 0), sym("ok")))
        pairs = (
            head(al_at(tr, 1))
            if al_truthy(ok_p)
            else xat_rg_unit_fail_pairs(job, ("regress " + name + ": worker exception: " + str(al_at(tr, 1))))
        )
        dm3 = (
            dm2
            if (al_truthy(ok_p) and al_truthy(tail(al_at(tr, 1))))
            else ((xat_dm_stop(dm2) if (not al_truthy(ok_p)) else None), None)[-1]
        )
        send(parent, [sym("rg-ok"), self(), name, pairs])
        return xat_unified_worker(parent, wid, self_exe, base_args, comp, eval_bin, qemu, td, dm3, tried2)

# Spawn and monitor `n` unified pool workers that run both self-test phase buckets and regression units.
# !caps: (!actors !fs !net !exec !try)
def xat_unified_spawn_workers(parent, self_exe, base_args, comp, eval_bin, qemu, td, n, acc):
    if (n <= 0):
        return acc
    else:
        pid = spawn(xat_unified_worker, [parent, n, self_exe, base_args, comp, eval_bin, qemu, td, None, None])
        monitor(pid)
        return xat_unified_spawn_workers(parent, self_exe, base_args, comp, eval_bin, qemu, td, al_wrap((n - 1)), cons(pid, acc))

# Synthesize an rc=-1 failure message tuple for a phase bucket whose worker actor died.
def xat_phase_crash_msg(job, reason):
    return [
        sym("ph-ok"),
        None,
        al_at(job, 1),
        al_at(job, 2),
        -1,
        "",
        ("phase worker crashed (" + str(reason) + ")")
    ]

# Synthesize crash failures for all remaining queued phase and regression jobs when every unified-pool worker dies.
def xat_unified_fail_queued(rem_jobs, reason, ph_map, rg_map):
    if (rem_jobs is None):
        return (ph_map, rg_map)
    else:
        job = head(rem_jobs)
        if al_eq(al_at(job, 0), sym("phase")):
            return xat_unified_fail_queued(tail(rem_jobs), reason, map_put(ph_map, al_at(job, 1), xat_phase_crash_msg(job, reason)), rg_map)
        else:
            name = al_at(job, 3)
            msg = ("regress " + name + ": not run (all pool workers crashed: " + str(reason) + ")")
            return xat_unified_fail_queued(tail(rem_jobs), reason, ph_map, xat_rg_store_pairs(rg_map, name, xat_rg_unit_fail_pairs(job, msg)))

# Workers are monitored: a worker that dies without replying yields a (down pid reason)
# message, its active job is recorded as failed, and the loop waits until both pending == 0
# and alive == 0 so every worker finishes xat-dm-stop before parent cleans up td.
# !caps: !actors
def xat_unified_pool_loop(rem_jobs, pending, alive, ph_map, rg_map, active):
    if ((pending <= 0) and (alive <= 0)):
        return (ph_map, rg_map)
    else:
        msg = recv()
        if (pairp(msg) and al_eq(head(msg), sym("down"))):
            wpid = nth(1, msg)
            reason = nth(2, msg)
            cur = active.get(wpid)
            nalive = al_wrap((alive - 1))
            if (cur is None):
                return xat_unified_pool_loop(rem_jobs, pending, nalive, ph_map, rg_map, active)
            else:
                nactive = map_del(active, wpid)
                npend = al_wrap((pending - 1))
                if al_eq(al_at(cur, 0), sym("phase")):
                    nph = map_put(ph_map, al_at(cur, 1), xat_phase_crash_msg(cur, reason))
                    if ((npend <= 0) and pairp(rem_jobs)):
                        fph, frg = xat_unified_fail_queued(rem_jobs, reason, nph, rg_map)
                        return xat_unified_pool_loop(None, 0, nalive, fph, frg, nactive)
                    else:
                        return xat_unified_pool_loop(rem_jobs, npend, nalive, nph, rg_map, nactive)
                else:
                    name = al_at(cur, 3)
                    cmsg = ("regress " + name + ": worker crashed (" + str(reason) + ")")
                    nrg = xat_rg_store_pairs(rg_map, name, xat_rg_unit_fail_pairs(cur, cmsg))
                    if ((npend <= 0) and pairp(rem_jobs)):
                        fph, frg = xat_unified_fail_queued(rem_jobs, reason, ph_map, nrg)
                        return xat_unified_pool_loop(None, 0, nalive, fph, frg, nactive)
                    else:
                        return xat_unified_pool_loop(rem_jobs, npend, nalive, ph_map, nrg, nactive)
        elif (vecp(msg) and al_num_eq(al_len(msg), 7) and al_eq(al_at(msg, 0), sym("ph-ok"))):
            wpid = al_at(msg, 1)
            nph = map_put(ph_map, al_at(msg, 2), msg)
            nactive = (map_del(active, wpid) if (wpid in active) else active)
            if (rem_jobs is None):
                send(wpid, None)
                return xat_unified_pool_loop(None, al_wrap((pending - 1)), alive, nph, rg_map, nactive)
            else:
                send(wpid, head(rem_jobs))
                return xat_unified_pool_loop(tail(rem_jobs), pending, alive, nph, rg_map, map_put(nactive, wpid, head(rem_jobs)))
        elif (vecp(msg) and al_num_eq(al_len(msg), 4) and al_eq(al_at(msg, 0), sym("rg-ok"))):
            wpid = al_at(msg, 1)
            name = al_at(msg, 2)
            nrg = xat_rg_store_pairs(rg_map, name, al_at(msg, 3))
            if (rem_jobs is None):
                send(wpid, None)
                return xat_unified_pool_loop(None, al_wrap((pending - 1)), alive, ph_map, nrg, map_del(active, wpid))
            else:
                send(wpid, head(rem_jobs))
                return xat_unified_pool_loop(tail(rem_jobs), pending, alive, ph_map, nrg, map_put(active, wpid, head(rem_jobs)))
        else:
            return xat_unified_pool_loop(rem_jobs, pending, alive, ph_map, rg_map, active)

# Strip a single trailing newline before re-printing captured worker stdout/stderr.
def xat_strip_one_nl(s):
    n = al_len(s)
    if ((n > 0) and al_num_eq(al_at(s, al_wrap((n - 1))), 10)):
        return al_sub(s, 0, al_wrap((n - 1)))
    else:
        return s

# Merge a child worker's `.skips` file into the parent coordinator's `skips.log`.
# !caps: !fs
def xat_append_skip_file(parent_td, skip_p):
    if al_truthy(xat_stat_exists(skip_p)):
        s = read_file(skip_p)
        if al_equal(s, ""):
            return None
        else:
            lp = (parent_td + "/skips.log")
            old = (read_file(lp) if al_truthy(xat_stat_exists(lp)) else "")
            return write_file(lp, (old + s))
    else:
        return None

# Split text on LF bytes into a list of line strings.
def xat_split_lines_loop(s, idx, n, acc):
    if (idx >= n):
        return reverse(acc)
    else:
        nl = string_find(s, "\n", idx)
        if (nl < 0):
            return reverse(cons(al_sub(s, idx, n), acc))
        else:
            return xat_split_lines_loop(s, al_wrap((nl + 1)), n, cons(al_sub(s, idx, nl), acc))

# Validate a 1..9 digit unsigned decimal counter parsed from a worker summary file.
def xat_valid_uint_p(s):
    return ((xat_all_digits(s, 0, al_len(s)) if (al_len(s) <= 9) else None) if (al_len(s) > 0) else None)

# Drop empty lines from parsed worker summary failure lists.
def xat_filter_nonempty(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        if al_equal(x, ""):
            return xat_filter_nonempty(tail(xs), acc)
        else:
            return xat_filter_nonempty(tail(xs), cons(x, acc))

# Parse a worker's `.sum` file into `(npass nws nps fail-lines)`, or nil if missing/corrupt.
# !caps: !fs
def xat_parse_summary_file(sum_p):
    if (not al_truthy(xat_stat_exists(sum_p))):
        return None
    else:
        raw = read_file(sum_p)
        lines = xat_split_lines_loop(raw, 0, al_len(raw), None)
        if (xat_list_len(lines) < 3):
            return None
        else:
            l0 = nth(0, lines)
            l1 = nth(1, lines)
            l2 = nth(2, lines)
            rest = tail(tail(tail(lines)))
            if (al_truthy(xat_valid_uint_p(l0)) and
                al_truthy(xat_valid_uint_p(l1)) and
                al_truthy(xat_valid_uint_p(l2))):
                return [al_int(l0), al_int(l1), al_int(l2), xat_filter_nonempty(rest, None)]
            else:
                return None

# Replay worker logs in canonical 0..23 order (honoring skip-boot for bucket 2), merge skip logs, and sum pass/skip/fail counts.
# !caps: (!io !fs)
def xat_aggregate_buckets_sb(idx, specs, td, res_map, skip_boot, npass, fails_rev, nws, nps):
    if (pairp(specs) and al_truthy(skip_boot) and al_equal(head(specs), "2")):
        print("  [SKIP] Phase 2 omitted via --skip-bootstrap")
        xat_skip("=", "Phase 2: omitted via --skip-bootstrap", td)
        return xat_aggregate_buckets_sb(al_wrap((idx + 1)), tail(specs), td, res_map, skip_boot, npass, fails_rev, nws, al_wrap((nps + 1)))
    elif (specs is None):
        return [npass, reverse(fails_rev), nws, nps]
    else:
        one = xat_aggregate_buckets(idx, [head(specs)], td, res_map, npass, fails_rev, nws, nps)
        return xat_aggregate_buckets_sb(al_wrap((idx + 1)), tail(specs), td, res_map, skip_boot, head(one), reverse(head(tail(one))), nth(2, one), nth(3, one))

# Replay worker logs in canonical 0..23 order, merge skip logs, and sum pass/skip/fail counts across all buckets.
# !caps: (!io !fs)
def xat_aggregate_buckets(idx, specs, td, res_map, npass, fails_rev, nws, nps):
    if (specs is None):
        return [npass, reverse(fails_rev), nws, nps]
    else:
        spec = head(specs)
        msg = res_map.get(idx)
        if (msg is None):
            syn = ("Phase bucket " + spec + " failed unexpectedly (rc=-1)")
            print(("  [FAIL] " + syn))
            return xat_aggregate_buckets(al_wrap((idx + 1)), tail(specs), td, res_map, npass, cons(syn, fails_rev), nws, nps)
        else:
            rc = al_at(msg, 4)
            out = al_at(msg, 5)
            err = al_at(msg, 6)
            skip_p = (td + "/w_" + str(idx) + ".skips")
            sum_p = (td + "/w_" + str(idx) + ".sum")
            _po = (None if al_equal(out, "") else print(xat_strip_one_nl(out)))
            _pe = (None if al_equal(err, "") else print(xat_strip_one_nl(err)))
            _as = xat_append_skip_file(td, skip_p)
            parsed = xat_parse_summary_file(sum_p)
            if (parsed is None):
                syn = ("Phase bucket " + spec + " failed unexpectedly (rc=" + str(rc) + ")")
                print(("  [FAIL] " + syn))
                return xat_aggregate_buckets(al_wrap((idx + 1)), tail(specs), td, res_map, npass, cons(syn, fails_rev), nws, nps)
            else:
                c_npass = nth(0, parsed)
                c_nws = nth(1, parsed)
                c_nps = nth(2, parsed)
                c_fails = nth(3, parsed)
                zero_run = (
                    al_bool(al_num_eq(c_npass, 0)) and
                    (al_bool(al_num_eq(c_nps, 0)) and al_bool((c_fails is None)))
                )
                syn_needed = (
                    zero_run
                    if al_truthy(zero_run)
                    else (al_bool((not al_num_eq(rc, 0))) and al_bool((c_fails is None)))
                )
                syn = (
                    (
                        ("Phase bucket " + spec + " executed zero phases (rc=" + str(rc) + ")")
                        if al_truthy(zero_run)
                        else ("Phase bucket " + spec + " failed unexpectedly (rc=" + str(rc) + ")")
                    )
                    if al_truthy(syn_needed)
                    else ""
                )
                _psyn = (print(("  [FAIL] " + syn)) if al_truthy(syn_needed) else None)
                nfails = (cons(syn, fails_rev) if al_truthy(syn_needed) else xat_rev_prepend(c_fails, fails_rev))
                return xat_aggregate_buckets(al_wrap((idx + 1)), tail(specs), td, res_map, al_wrap((npass + c_npass)), nfails, al_wrap((nws + c_nws)), al_wrap((nps + c_nps)))

# Orchestrate parallel LPT-scheduled execution of all 23 phase buckets across child worker processes.
# !caps: (!io !fs !net !exec !actors !try)
def xat_run_parallel_phases(cfg, td):
    t0_rg = sys_time_ns()
    argv0 = head(sys_argv())
    self_exe = (argv0 if (stringp(argv0) and (string_find(argv0, "/", 0) >= 0)) else "/proc/self/exe")
    base_args = xat_build_worker_base_args(cfg)
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    jobs = cfg.get("jobs")
    prep = xat_rg_prepare(cfg, td)
    rg_ok = al_eq(al_at(prep, 0), sym("ok"))
    rg_units = (al_at(prep, 2) if al_truthy(rg_ok) else None)
    rg_qemu = (al_at(prep, 3) if al_truthy(rg_ok) else "")
    skip_boot = al_bool((not (cfg.get("skip-bootstrap") is None)))
    all_jobs = xat_append_list(xat_filter_lpt_buckets(xat_lpt_phase_buckets(), skip_boot), rg_units)
    nj = xat_list_len(all_jobs)
    nw = (jobs if (jobs < nj) else nj)
    pids = xat_unified_spawn_workers(self(), self_exe, base_args, comp, eval_bin, rg_qemu, td, nw, None)
    rem, pend, active = xat_rg_dispatch_init(pids, all_jobs, 0, {})
    ph_map, rg_map = xat_unified_pool_loop(rem, pend, nw, {}, {}, active)
    base_res = xat_aggregate_buckets_sb(0, xat_canonical_specs_22(), td, ph_map, skip_boot, 0, None, 0, 0)
    npass0 = head(base_res)
    fails0 = head(tail(base_res))
    nws0 = nth(2, base_res)
    nps0 = nth(3, base_res)
    sk0 = xat_skip_count(td)
    rg_err = (xat_rg_aggregate(prep, rg_map, td, t0_rg) if al_truthy(rg_ok) else al_at(prep, 1))
    if (rg_err is None):
        return [al_wrap((npass0 + 1)), fails0, (al_wrap((nws0 + 1)) if (xat_skip_count(td) > sk0) else nws0), nps0]
    else:
        print(("  [FAIL] " + rg_err))
        return [npass0, xat_append_list(fails0, [rg_err]), nws0, nps0]

# Return the CLI usage and environment help text for `alien-test`.
def xat_usage_line():
    return "usage: alien-test [--dir D] [--compiler P] [--eval P] [--linker P] [--cli P] [--regress-dir D] [--only N(0..23)] [--phases LIST] [--jobs N(1..64)] [--skip-bootstrap] [--work-dir ABS] [--help|-h]\n  --work-dir is a parent for per-run scratch; existing contents are preserved.\n  defaults: --dir/--regress-dir/tool paths resolve next to this executable (build/ -> repo root) when they exist, else relative to CWD.\n  phase 6 (actors/TCP) needs ALIEN_NODE_COOKIE (16..256 bytes) in the environment; make/alien-runner set it, e.g. ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') alien-test"

# Print the banner/preflight, create the scratch workspace, run phases (parallel or sequential), and finish.
# !caps: (!io !fs !net !exec !actors !try)
def xat_main_run(t0, cfg):
    worker_p = al_bool((not (cfg.get("worker") is None)))
    if (not al_truthy(worker_p)):
        print(("=== Alien Pure-Lisp Zero-Python Self-Test Suite (compiler=" + cfg.get("compiler") + ") ==="))
        xat_preflight()
    if (not (cfg.get("bad-arg") is None)):
        print(("usage error: " + cfg.get("bad-arg")))
        print(xat_usage_line())
        return 2
    else:
        td_res = xat_mktemp_dir(cfg.get("work-dir"))
        if (head(td_res) is None):
            print(("[FAIL] " + tail(td_res)))
            return 1
        else:
            td = tail(td_res)
            if ((cfg.get("only") < 0) and
                (cfg.get("phases") is None) and
                (not al_truthy(worker_p)) and
                (not al_truthy(cfg.get("darwin"))) and
                (cfg.get("jobs") > 1)):
                return xat_cleanup_and_finish_cfg(cfg, td, t0, xat_run_parallel_phases(cfg, td))
            else:
                return xat_cleanup_and_finish_cfg(cfg, td, t0, xat_run_phase_list(xat_selected_phases(cfg), cfg, td, "", 0, None, 0, 0))

# Recursive macro helper chaining sequential phase calls and short-circuiting to cleanup on first error.
# macro
def xat_run_phases_step(td, t0, *steps):
    if (steps is None):
        return [sym("xat-cleanup-and-finish"), td, t0, None]
    else:
        st = head(steps)
        if (pairp(st) and al_eq(head(st), sym("bind"))):
            return [sym("bind"), nth(1, st), nth(2, st), [sym("if"), [sym("not"), [sym("null"), head(nth(1, st))]], [sym("xat-cleanup-and-finish"), td, t0, head(nth(1, st))], [sym("xat-run-phases-step"), td, t0, *tail(steps)]]]
        else:
            return [sym("let"), [[sym("err#"), st]], [sym("if"), [sym("not"), [sym("null"), sym("err#")]], [sym("xat-cleanup-and-finish"), td, t0, sym("err#")], [sym("xat-run-phases-step"), td, t0, *tail(steps)]]]

# Macro wrapper sequencing phase steps with shared `td`/`t0` and early exit on failure.
# macro
def xat_run_phases(td, t0, *steps):
    return [sym("let"), [[sym("td#"), td], [sym("t0#"), t0]], [sym("xat-run-phases-step"), sym("td#"), sym("t0#"), *steps]]

# Find the executable directory via Linux procfs, else argv/PATH and bounded BSD readlink resolution.
# !caps: (!io !exec)
def xat_self_dir():
    ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            ("xat_path=$PATH; PATH=/usr/bin:/bin; p=$(readlink \"/proc/$PPID/exe\" 2>/dev/null); xat_proc=$p; " + "if [ -z \"$p\" ]; then p=$1; case $p in */*) ;; *) p=$(PATH=$xat_path command -v \"$p\") || exit 1 ;; esac; fi; case $p in /*) ;; *) p=$PWD/$p ;; esac; " + "i=0; while [ -L \"$p\" ]; do [ \"$i\" -lt 40 ] || exit 1; q=$(readlink \"$p\") || exit 1; case $q in /*) p=$q ;; *) p=${p%/*}/$q ;; esac; i=$((i+1)); done; " + "[ -n \"$xat_proc\" ] || { [ -f \"$p\" ] && [ -x \"$p\" ] || exit 1; }; CDPATH= cd -P \"${p%/*}/.\" && pwd -P"),
            "_",
            head(sys_argv())
        ],
        ""
    )
    out = xat_rstrip_nl(nth(1, ex))
    if (al_num_eq(nth(0, ex), 0) and (al_len(out) > 0) and al_num_eq(al_at(out, 0), 47)):
        return out
    else:
        return ""

# <base>/<n>, or "" when base is unknown.
def xat_join_or_empty(base, n):
    if al_equal(base, ""):
        return ""
    else:
        return xat_path_join(base, n)

# Replace a still-default relative path by its executable-relative twin when that exists.
# kind: "tool" => <selfdir>/<basename>, "root" => <dirname selfdir>/<default>.
# !caps: (!fs-ro)
def xat_resolve_default(cfg, key, dflt, cand):
    if (al_equal(cfg.get(key), dflt) and (not al_equal(cand, "")) and al_truthy(xat_stat_exists(cand))):
        return map_put(cfg, key, cand)
    else:
        return cfg

# Resolve default tool and repo paths relative to the running executable when located inside an Alien checkout.
# !caps: (!io !fs-ro !exec)
def xat_resolve_defaults(cfg):
    sd = xat_self_dir()
    root0 = ("" if al_equal(sd, "") else xat_dirname(sd))
    root = (
        root0
        if ((not al_equal(root0, "")) and
            al_truthy(xat_stat_exists(xat_path_join(root0, "src/xa_ir_asm.aln"))) and
            al_truthy(xat_stat_exists(xat_path_join(root0, "tests/regress/README"))))
        else ""
    )
    c = xat_resolve_default(cfg, "compiler", "build/alien-compiler", xat_join_or_empty(sd, "alien-compiler"))
    c_2 = xat_resolve_default(c, "eval", "build/alien-eval", xat_join_or_empty(sd, "alien-eval"))
    c_3 = xat_resolve_default(c_2, "linker", "build/alien-link", xat_join_or_empty(sd, "alien-link"))
    c_4 = xat_resolve_default(c_3, "cli", "build/alien", xat_join_or_empty(sd, "alien"))
    c_5 = xat_resolve_default(c_4, "dir", "src", xat_join_or_empty(root, "src"))
    c_6 = xat_resolve_default(c_5, "regress-dir", "tests/regress", xat_join_or_empty(root, "tests/regress"))
    return c_6

# Phase 6 needs a 16..256 byte ALIEN_NODE_COOKIE: fail with a clear hint instead of a LispError.
# !caps: !exec
def xat_cookie_ok():
    return al_bool(al_num_eq(head(sys_exec(["/bin/sh", "-c", "n=${#ALIEN_NODE_COOKIE}; [ \"$n\" -ge 16 ] && [ \"$n\" -le 256 ]"], "")), 0))

# Check whether Phase 6 (which requires `ALIEN_NODE_COOKIE`) is included in the selected phases.
def xat_selected_has_6(cfg):
    return xat_int_in_list(6, xat_selected_phases(cfg))

# Exported standalone `alien-test` CLI entrypoint parsing args, checking `ALIEN_NODE_COOKIE`, and launching the suite.
# !caps: (!io !fs !net !exec !actors !try)
def xa_cli_main():
    t0 = sys_time_ns()
    cfg0 = xat_parse_args(tail(sys_argv()))
    cfg = (
        map_put(xat_resolve_defaults(cfg0), "darwin", al_equal(head(tail(sys_exec(["uname", "-sm"], ""))), "Darwin arm64\n"))
        if (cfg0.get("bad-arg") is None)
        else cfg0
    )
    if (not (cfg.get("bad-arg") is None)):
        print(("usage error: " + cfg.get("bad-arg")))
        print(xat_usage_line())
        return 2
    elif (not (cfg.get("help") is None)):
        print(xat_usage_line())
        return 0
    elif ((not al_truthy(cfg.get("darwin"))) and
        (cfg.get("worker") is None) and
        al_truthy(xat_selected_has_6(cfg)) and
        (not al_truthy(xat_cookie_ok()))):
        print("[FAIL] Phase 6 (actors/TCP) requires ALIEN_NODE_COOKIE (16..256 bytes) in the environment; it is unset or the wrong length.")
        print("  Example: ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') build/alien-test ...   (make and build/alien-runner set this automatically; or skip with --phases excluding 6)")
        return 2
    else:
        return xat_main_run(t0, cfg)

