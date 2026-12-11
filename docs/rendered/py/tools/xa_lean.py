# [Alien pure view (python) | 15 fns, 0 structs | 7 effectful]
# effects: sys-exec=3
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Count CPUs visible to this process, not the caller's OpenMP thread request. Fall back to serial if unknown.
# local
# !caps: (!fs-ro !exec)
def xal_st_cpus() -> int:
    if (not al_truthy(xal_executable_p("/usr/bin/nproc"))):
        return 1
    else:
        ex = sys_exec(["/bin/sh", "-c", "unset OMP_NUM_THREADS OMP_THREAD_LIMIT; exec /usr/bin/nproc"], "")
        raw = xal_trim_right(nth(1, ex))
        nbytes = al_len(raw)
        if (al_num_eq(head(ex), 0) and
            (nbytes > 0) and
            (nbytes <= 9) and
            al_truthy(xal_all_digits(raw, 0, nbytes))):
            n = al_int(raw)
            if (n > 0):
                return n
            else:
                return 1
        else:
            return 1

# Resolves Lean, selects serial or parallel self-test execution, and prints the summary banner with elapsed time.
# !caps: (!io !fs !exec !actors !try)
def xal_run_self_test_in(opts: dict[str, Any], tmp_dir: str) -> int:
    t0 = sys_time_ns()
    lean_bin = xal_resolve_lean(al_map_get_or(opts, "lean", None))
    cpus = (1 if (lean_bin is None) else xal_st_cpus())
    cap = (16 if (cpus >= 48) else 8)
    njobs = xal_min2(cpus, xal_min2(cap, al_map_get_or(opts, "jobs", 12)))
    threads = xal_min2(3, al_wrap((xal_min2(24, cpus) // njobs)))
    pre_ok = (
        (xal_st_mv_boxing() if al_truthy(xal_st_t18c_lean_erasure()) else None)
        if al_truthy(xal_st_prelude_opaque())
        else None
    )
    res = (
        xal_run_self_test_suites(lean_bin, tmp_dir, njobs, threads)
        if al_truthy(pre_ok)
        else cons(None, 0)
    )
    all_ok = head(res)
    skips = tail(res)
    ms = xal_format_ms((sys_time_ns() - t0))
    print(("SELF-TEST " + ("FAILED" if (not al_truthy(all_ok)) else (("PASSED WITH " + str(skips) + " SKIPPED CHECKS (suite-level; lean not found; not counted as PASS)") if (skips > 0) else "ALL PASSED")) + " in " + ms + " ms"))
    if al_truthy(all_ok):
        return 0
    else:
        return 1

# Creates a private `0700` temp directory via `mktemp -d`, runs the self-test under `xa-try`, and cleans up unconditionally.
# !caps: (!io !fs !exec !actors !try)
def xal_run_self_test(opts):
    ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "umask 077 && exec /usr/bin/mktemp -d \"$1\"",
            "_",
            "/tmp/alien-lean-test.XXXXXXXX"
        ],
        ""
    )
    tmp_dir = xal_trim_right(nth(1, ex))
    if ((not al_num_eq(head(ex), 0)) or al_num_eq(al_len(tmp_dir), 0)):
        return xal_err("could not create private Lean self-test directory")
    else:
        result = xa_try((lambda : xal_run_self_test_in(opts, tmp_dir)))
        cleanup = sys_exec(["/usr/bin/rm", "-rf", "--", tmp_dir], "")
        if (not al_num_eq(head(cleanup), 0)):
            return xal_err("could not remove private Lean self-test directory")
        elif al_eq(al_at(result, 0), sym("ok")):
            return al_at(result, 1)
        else:
            return xal_err(("Lean self-test failed: " + format_sexp(al_at(result, 1))))

# Prints the `alien-lean` CLI usage summary and flags to stdout and returns exit code 0.
# !caps: !io
def xal_print_help():
    print("Alien -> Lean 4 Mechanized Pure AST Extractor")
    print("")
    print("Usage: alien-lean [options]")
    print("  --file <in.aln>      Input pure Alien source file to translate")
    print("  --out <out.lean>     Output Lean 4 file path (default: stdout)")
    print("  --module <Name>      Lean 4 namespace name (default: AlienExtracted)")
    print("  --roots <a,b,...>    Extract only these definitions and their callees (module-qualified names optional)")
    print("  --emit-prelude       Emit standalone shared AlienPrelude.lean module")
    print("  --import-prelude     Import shared AlienPrelude instead of inlining the prelude")
    print("  --lean <path>        Explicit lean4 binary path for --self-test")
    print("  --jobs <N>           Requested Lean workers for --self-test (1..16; capped at 8 on narrower hosts)")
    print("  --stats              Print LEAN stats line")
    print("  --self-test          Extract suite & verify live with Lean 4 kernel (0 sorry)")
    print("  --help, -h           Show this help message")
    return 0

# Default to a wide-host worker request; execution applies the affinity and thread caps.
def xal_default_opts() -> dict[str, Any]:
    return map_put(map_put({}, "module", "AlienExtracted"), "jobs", 12)

# Consumes a required string argument following a CLI flag and resumes argument parsing.
def xal_take_str(flag: str, rest: XalStrlist, opts: dict[str, Any], key: str) -> XalRespair:
    if (rest is None):
        return cons(None, ("missing value for " + flag))
    else:
        return xal_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))

# Parses and bounds-checks the `--jobs` worker count string as an integer in `1..16`.
def xal_parse_jobs_str(s: str):
    n = al_len(s)
    if (al_num_eq(n, 0) or (not al_truthy(xal_all_digits(s, 0, n)))):
        return None
    else:
        v = al_int(s)
        if ((v >= 1) and (v <= 16)):
            return al_wrap((0 + v))
        else:
            return None

# Consumes and validates the `--jobs` flag value, returning exit code 2 on missing or out-of-range values.
def xal_take_jobs(rest: XalStrlist, opts: dict[str, Any]) -> XalRespair:
    if (rest is None):
        return cons(None, cons("missing value for --jobs", 2))
    else:
        v = xal_parse_jobs_str(head(rest))
        if (v is None):
            return cons(None, cons(("invalid --jobs value (expected integer 1..16): " + head(rest)), 2))
        else:
            return xal_parse_args_loop(tail(rest), map_put(opts, "jobs", v))

# Tail-recursively parses `alien-lean` CLI flags into an options map or an error diagnostic.
def xal_parse_args_loop(args: XalStrlist, opts: dict[str, Any]) -> XalRespair:
    if (args is None):
        return cons(True, opts)
    else:
        a = head(args)
        rest = tail(args)
        if (al_equal(a, "--help") or al_equal(a, "-h")):
            return xal_parse_args_loop(rest, map_put(opts, "help", True))
        elif al_equal(a, "--file"):
            return xal_take_str(a, rest, opts, "file")
        elif al_equal(a, "--out"):
            return xal_take_str(a, rest, opts, "out")
        elif al_equal(a, "--module"):
            return xal_take_str(a, rest, opts, "module")
        elif al_equal(a, "--roots"):
            return xal_take_str(a, rest, opts, "roots")
        elif al_equal(a, "--emit-prelude"):
            return xal_parse_args_loop(rest, map_put(opts, "emit-prelude", True))
        elif al_equal(a, "--import-prelude"):
            return xal_parse_args_loop(rest, map_put(opts, "import-prelude", True))
        elif al_equal(a, "--lean"):
            return xal_take_str(a, rest, opts, "lean")
        elif al_equal(a, "--jobs"):
            return xal_take_jobs(rest, opts)
        elif al_equal(a, "--stats"):
            return xal_parse_args_loop(rest, map_put(opts, "stats", True))
        elif al_equal(a, "--self-test"):
            return xal_parse_args_loop(rest, map_put(opts, "self-test", True))
        elif al_equal(a, "--"):
            return cons(True, opts)
        else:
            return cons(None, ("unknown argument: " + a))

# Formats the single-line `LEAN defuns=... pure_ok=... lean_lines=... ms=...` metrics output for `--stats`.
def xal_format_stats(dcnt, pure_ok, lcnt, ms):
    return ("LEAN defuns=" + str(dcnt) + " pure_ok=" + ("t" if al_truthy(pure_ok) else "nil") + " lean_lines=" + str(lcnt) + " ms=" + str(ms))

# Splits a `--roots` value at commas, dropping empty segments.
# local
def xal_split_commas(s: str, i: int, start: int, acc: list[str]) -> list[str]:
    if al_num_eq(i, al_len(s)):
        return reverse((cons(al_sub(s, start, i), acc) if (i > start) else acc))
    elif al_num_eq(al_at(s, i), 44):
        return xal_split_commas(s, al_wrap((i + 1)), al_wrap((i + 1)), (cons(al_sub(s, start, i), acc) if (i > start) else acc))
    else:
        return xal_split_commas(s, al_wrap((i + 1)), start, acc)

# Parses for `--roots` slicing: the f64 check runs now, the non-UTF-8 check after pruning (xal-roots-prune).
# local
def xal_parse_lisp_for_roots(src: str) -> XalRespair:
    r = try_parse_lisp(src)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return cons(None, ("parse error: " + str(al_at(r, 1))))
    elif al_truthy(xal_has_f64_p([al_at(r, 1)])):
        return cons(
            None,
            "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)"
        )
    else:
        return cons(True, al_at(r, 1))

# Reads an Alien source file, extracts it to Lean 4, writes to `--out` or stdout, and optionally prints stats.
# !caps: (!io !fs)
def xal_run_extract_file(opts: dict[str, Any]) -> int:
    in_path = al_map_get_or(opts, "file", None)
    if (in_path is None):
        return xal_err("missing --file <in.aln> (or pass --self-test / --help)")
    elif (not al_truthy(xal_regular_file_p(in_path))):
        return xal_err(("input file not found: " + in_path))
    else:
        t0 = sys_time_ns()
        roots_s = al_map_get_or(opts, "roots", None)
        roots = (None if (roots_s is None) else xal_split_commas(roots_s, 0, 0, None))
        src = read_file(in_path)
        pres = (cons(None, "--roots needs at least one name") if ((not (roots_s is None)) and (roots is None)) else (xal_parse_lisp_guarded(src) if (roots is None) else xal_parse_lisp_for_roots(src)))
        if (head(pres) is None):
            return xal_err(("parse error in " + in_path + ": " + tail(pres)))
        else:
            mod_name = al_map_get_or(opts, "module", "AlienExtracted")
            out_path = al_map_get_or(opts, "out", None)
            want_stats = al_map_get_or(opts, "stats", None)
            ok, res, dcnt, lcnt = xal_translate_program_roots(
    xal_t18c_lean_erase_forms(tail(pres), None),
    mod_name,
    (sym("open") if al_truthy(opts.get("import-prelude")) else None),
    roots
)
            if (ok is None):
                return xal_err(res)
            else:
                ms = xal_ms_since(t0)
                st_line = xal_format_stats(dcnt, True, lcnt, ms)
                if (not (out_path is None)):
                    write_file(out_path, res)
                    if al_truthy(want_stats):
                        print(st_line)
                else:
                    xal_write_stdout(res)
                    if al_truthy(want_stats):
                        xal_write_stderr((st_line + "\n"))
                return 0

# Emits the standalone shared AlienPrelude.lean module to `--out` or stdout.
# local
# !caps: (!io !fs)
def xal_run_emit_prelude(opts: dict[str, Any]) -> int:
    out_path = al_map_get_or(opts, "out", None)
    res = xal_emit_prelude_standalone()
    if (not (out_path is None)):
        write_file(out_path, res)
    else:
        xal_write_stdout(res)
    return 0

# Exported `alien-lean` CLI entrypoint dispatching `--help`, `--self-test`, `--emit-prelude`, and single-file Lean 4 extraction.
# !caps: (!io !fs !exec !actors !try)
def xa_cli_main():
    argv = sys_argv()
    args = (None if (argv is None) else tail(argv))
    if (args is None):
        return xal_err("no arguments given (use --help for usage)")
    else:
        pres = xal_parse_args_loop(args, xal_default_opts())
        if (head(pres) is None):
            if pairp(tail(pres)):
                return xal_err_code(head(tail(pres)), tail(tail(pres)))
            else:
                return xal_err(tail(pres))
        else:
            opts = tail(pres)
            if al_truthy(opts.get("help")):
                return xal_print_help()
            elif al_truthy(opts.get("self-test")):
                return xal_run_self_test(opts)
            elif al_truthy(opts.get("emit-prelude")):
                return xal_run_emit_prelude(opts)
            else:
                return xal_run_extract_file(opts)

