# [Alien pure view (python) | 175 fns, 0 structs | 90 effectful]
# effects: sys-exec=1, spawn=1
from __future__ import annotations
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

import exp.str as s

import exp.cli as cli

import exp.sh as sh

import exp.testkit as tk

# List of string tokens (argv, lines, file paths, tool names).
type XrtStrList = list[str]

# Fixed-arity command result triple #(rc stdout stderr).
type XrtCmdRes = tuple[int, str, str]

# Timed job execution result #(rc stdout stderr elapsed-ms).
type XrtJobRes = tuple[int, str, str, int]

# Immutable runner accounting state #(fails-rev skipped-rev skiplines-rev capture-p captured-rev).
type XrtState = tuple[XrtStrList, XrtStrList, XrtStrList, bool, XrtStrList]

# Tagged job specification #(kind label log-save payload).
type XrtJob = tuple[str, str, str, Any]

# Indexed actor-wave work item #(idx job).
type XrtIdxJob = tuple[int, XrtJob]

# Map from string keys to boolean membership flags.
type XrtStrSet = dict[str, bool]

# Map from worker actor PID to boolean live-monitor membership.
type XrtPidSet = dict[Pid, bool]

# Map from worker actor PID to its active indexed job item.
type XrtActiveMap = dict[Pid, XrtIdxJob]

# Map from 0-based submission index to settled timed job result.
type XrtResMap = dict[int, XrtJobRes]

# Immutable runner configuration map.
type XrtCfg = dict[str, Any]

# Convert a dynamic exp.sh ExecRes vector into a statically checked #(rc stdout stderr) tuple.
def xrt_as_cmd_res(r: list[Any]) -> XrtCmdRes:
    return [al_at(r, 0), al_at(r, 1), al_at(r, 2)]

# Write non-empty text to stdout without adding a duplicate trailing newline.
# !caps: !io
def xrt_write_stdout(text: str):
    n = al_len(text)
    if al_num_eq(n, 0):
        return None
    elif al_num_eq(al_at(text, al_wrap((n - 1))), 10):
        return print(al_sub(text, 0, al_wrap((n - 1))))
    else:
        return print(text)

# Write non-empty text to stderr via print-err without adding a duplicate trailing newline.
# !caps: !io
def xrt_write_stderr(text: str):
    n = al_len(text)
    if al_num_eq(n, 0):
        return None
    elif al_num_eq(al_at(text, al_wrap((n - 1))), 10):
        return print_err(al_sub(text, 0, al_wrap((n - 1))))
    else:
        return print_err(text)

# Combine captured stdout and stderr strings without gluing adjacent lines when stdout lacks a trailing LF.
def xrt_combine_output(out: str, err: str) -> str:
    if al_num_eq(al_len(err), 0):
        return out
    elif al_num_eq(al_len(out), 0):
        return err
    elif al_num_eq(al_at(out, al_wrap((al_len(out) - 1))), 10):
        return (out + err)
    else:
        return (out + "\n" + err)

# Check whether a string contains no unsafe control bytes (CR, LF, NUL) or '..' path segments.
def xrt_safe_home_p(home):
    return (
        stringp(home) and
        (
            al_bool((al_len(home) > 0)) and
            (
                al_bool(al_num_eq(al_at(home, 0), 47)) and
                (
                    al_bool((bytes_find_byte(home, 0, 0) < 0)) and
                    (
                        al_bool((bytes_find_byte(home, 0, 10) < 0)) and
                        (
                            al_bool((bytes_find_byte(home, 0, 13) < 0)) and
                            (
                                al_bool((not al_truthy(s.ends_with(home, "/..")))) and
                                al_bool((not al_truthy(s.contains(home, "/../"))))
                            )
                        )
                    )
                )
            )
        )
    )

# Build the augmented PATH including rootless user tool directories.
def xrt_augment_path(home, base_path):
    base = (base_path if stringp(base_path) else "/usr/bin:/bin")
    if (not al_truthy(xrt_safe_home_p(home))):
        return base
    else:
        return s.join_nonempty(
            [
                (home + "/.local/bin"),
                (home + "/.local/lean4/bin"),
                (home + "/.elan/bin"),
                (home + "/.cargo/bin"),
                base
            ],
            ":"
        )

# Test whether dir looks like an Alien repository root containing compiler sources and CLI tool.
# !caps: !fs-ro
def xrt_repo_root_p(dir):
    return (
        (
            (
                sh.file_p(sh.path_join(dir, "tools/xa_cli.aln"))
                if al_truthy(sh.file_p(sh.path_join(dir, "src/xa_ir_asm.aln")))
                else None
            )
            if (al_len(dir) > 0)
            else None
        )
        if stringp(dir)
        else None
    )

# Walk upward from dir (bounded to 16 levels) to locate an enclosing Alien repository root, or nil.
# !caps: !fs-ro
def xrt_walk_up_repo(dir: str | None, depth: int) -> str | None:
    if ((dir is None) or (depth <= 0)):
        return None
    elif al_truthy(xrt_repo_root_p(dir)):
        return dir
    else:
        parent = sh.dirname(dir)
        if al_equal(parent, dir):
            return None
        else:
            return xrt_walk_up_repo(parent, al_wrap((depth - 1)))

# Scan colon-separated absolute PATH directories in order for an executable regular file matching name.
# !caps: !fs-ro
def xrt_which_in_dirs(name: str, dirs: XrtStrList) -> str | None:
    if (dirs is None):
        return None
    else:
        d = head(dirs)
        if (al_num_eq(al_len(d), 0) or (not al_num_eq(al_at(d, 0), 47))):
            return xrt_which_in_dirs(name, tail(dirs))
        else:
            p = sh.path_join(d, name)
            if (al_truthy(sh.file_p(p)) and al_truthy(sh.exec_p(p))):
                return p
            else:
                return xrt_which_in_dirs(name, tail(dirs))

# Locate a bare executable strictly along search-path in PATH precedence order with zero forks.
# !caps: !fs-ro
def xrt_which_in_path(name, search_path) -> str | None:
    if ((not stringp(name)) or
        al_num_eq(al_len(name), 0) or
        al_equal(name, ".") or
        al_equal(name, "..") or
        al_truthy(s.contains(name, "/"))):
        return None
    elif ((not stringp(search_path)) or al_num_eq(al_len(search_path), 0)):
        return None
    else:
        return xrt_which_in_dirs(name, s.split_char(search_path, ":"))

# Resolve the canonical path of the running executable via /proc/self/exe with PATH/slash-safe argv0 fallback.
# !caps: (!fs-ro !exec)
def xrt_self_exe(argv0: str, base_path: str) -> str:
    lnk = sys_readlink("/proc/self/exe")
    if (stringp(lnk) and
        (al_len(lnk) > 1) and
        al_num_eq(al_at(lnk, 0), 47) and
        al_truthy(sh.file_p(lnk))):
        return lnk
    elif ((al_len(argv0) > 0) and al_truthy(s.contains(argv0, "/"))):
        rp = sh.realpath(argv0)
        if (stringp(rp) and al_truthy(sh.file_p(rp))):
            return rp
        else:
            return ""
    elif (al_len(argv0) > 0):
        hit = xrt_which_in_path(argv0, base_path)
        if (not (hit is None)):
            return hit
        else:
            return ""
    else:
        return ""

# Detect the Alien repository root from ALIEN_REPO_ROOT, CWD, ALIEN_SCRIPT_PATH ancestors, executable ancestors, or CWD ancestors.
# !caps: !fs-ro
def xrt_detect_repo_root(env_repo: str | None, cur_dir: str, self_exe: str, env_script: str | None) -> str:
    d_sp = (sh.dirname(env_script) if ((not (env_script is None)) and (al_len(env_script) > 0)) else "")
    d1 = (sh.dirname(self_exe) if (al_len(self_exe) > 0) else "")
    if ((not (env_repo is None)) and (al_len(env_repo) > 0) and al_truthy(xrt_repo_root_p(env_repo))):
        return env_repo
    elif al_truthy(xrt_repo_root_p(cur_dir)):
        return cur_dir
    else:
        from_sp = (xrt_walk_up_repo(d_sp, 16) if (al_len(d_sp) > 0) else None)
        if (not (from_sp is None)):
            return from_sp
        else:
            from_exe = (xrt_walk_up_repo(d1, 16) if (al_len(d1) > 0) else None)
            if (not (from_exe is None)):
                return from_exe
            else:
                up = xrt_walk_up_repo(cur_dir, 16)
                if (not (up is None)):
                    return up
                else:
                    return cur_dir

# Test whether path is a non-symlink regular file with at least one read permission bit via sys-lstat.
# !caps: !fs-ro
def xrt_plain_reg_file_p(path):
    if ((not stringp(path)) or al_num_eq(al_len(path), 0)):
        return None
    else:
        st = sys_lstat(path)
        return (
            al_bool((not (st is None))) and
            (
                al_bool((not al_truthy(nth(3, st)))) and
                (
                    al_bool(al_num_eq((nth(2, st) & 61440), 32768)) and
                    al_bool((not al_num_eq((nth(2, st) & 292), 0)))
                )
            )
        )

# Filter sys-readdir entries (excluding hidden dotfiles) by prefix, suffix, exclusion, and regular-file status.
# !caps: !fs-ro
def xrt_filter_dir_files(abs_dir, rel_dir, entries, pfx, sfx, excl, acc):
    if (entries is None):
        return s.sort_strings(acc)
    else:
        nm = head(entries)
        if ((al_len(nm) > 0) and
            (not al_num_eq(al_at(nm, 0), 46)) and
            (al_num_eq(al_len(pfx), 0) or al_truthy(s.starts_with(nm, pfx))) and
            (al_num_eq(al_len(sfx), 0) or al_truthy(s.ends_with(nm, sfx))) and
            ((excl is None) or (not al_equal(nm, excl))) and
            al_truthy(sh.file_p(sh.path_join(abs_dir, nm)))):
            return xrt_filter_dir_files(abs_dir, rel_dir, tail(entries), pfx, sfx, excl, cons(sh.path_join(rel_dir, nm), acc))
        else:
            return xrt_filter_dir_files(abs_dir, rel_dir, tail(entries), pfx, sfx, excl, acc)

# List sorted repo-relative regular files under rel-dir matching optional prefix, suffix, and exclusion.
# !caps: !fs-ro
def xrt_list_matching_files(repo_root, rel_dir, pfx, sfx, excl):
    abs_dir = sh.path_join(repo_root, rel_dir)
    if (not al_truthy(sh.dir_p(abs_dir))):
        return None
    else:
        return xrt_filter_dir_files(abs_dir, rel_dir, sys_readdir(abs_dir), pfx, sfx, excl, None)

# Parse NUL-delimited /proc/self/environ into a map keeping only keys in want-set (zero forks).
# local
def xrt_parse_proc_env_loop(buf: str, pos: int, n: int, want: XrtStrSet, acc: dict[str, str]) -> dict[str, str]:
    if (pos >= n):
        return acc
    else:
        nul = bytes_find_byte(buf, pos, 0)
        end = (n if (nul < 0) else nul)
        eqp = bytes_find_byte(buf, pos, 61)
        if ((eqp > pos) and (eqp < end)):
            k = al_sub(buf, pos, eqp)
            if (k in want):
                return xrt_parse_proc_env_loop(buf, al_wrap((end + 1)), n, want, map_put(acc, k, al_sub(buf, al_wrap((eqp + 1)), end)))
            else:
                return xrt_parse_proc_env_loop(buf, al_wrap((end + 1)), n, want, acc)
        else:
            return xrt_parse_proc_env_loop(buf, al_wrap((end + 1)), n, want, acc)

# Build a membership map from a list of environment variable names.
# local
def xrt_str_list_to_set(xs: XrtStrList, acc: XrtStrSet) -> XrtStrSet:
    if (xs is None):
        return acc
    else:
        return xrt_str_list_to_set(tail(xs), map_put(acc, head(xs), True))

# Read requested environment variables directly from /proc/self/environ without forking, falling back to exp.sh/getenv-many.
# local
# !caps: (!fs-ro !exec !try)
def xrt_getenv_many(names: XrtStrList) -> dict[str, str]:
    r = xa_try((lambda : read_file("/proc/self/environ")))
    if (vecp(r) and al_eq(al_at(r, 0), sym("ok"))):
        buf = al_at(r, 1)
        return xrt_parse_proc_env_loop(buf, 0, al_len(buf), xrt_str_list_to_set(names, {}), {})
    else:
        return sh.getenv_many(names)

# Load runner environment variables without forking when procfs is available and construct the immutable config map.
# !caps: (!fs-ro !exec !try)
def xrt_build_config(argv0):
    envm = xrt_getenv_many([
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
    ])
    cur = sys_getcwd()
    home = (envm.get("HOME") if ("HOME" in envm) else "")
    base_path = (envm.get("PATH") if ("PATH" in envm) else "/usr/bin:/bin")
    aug_path = xrt_augment_path(home, base_path)
    self_exe = xrt_self_exe(argv0, aug_path)
    env_repo = (envm.get("ALIEN_REPO_ROOT") if ("ALIEN_REPO_ROOT" in envm) else None)
    env_script = (envm.get("ALIEN_SCRIPT_PATH") if ("ALIEN_SCRIPT_PATH" in envm) else None)
    repo = xrt_detect_repo_root(env_repo, cur, self_exe, env_script)
    script_path = s.join_nonempty([sh.path_join(repo, "build"), aug_path], ":")
    cc_val = (envm.get("CC") if ("CC" in envm) else "cc")
    make_val = (envm.get("MAKE") if ("MAKE" in envm) else "make")
    full_a64 = (
        envm.get("FULL_A64_COMPILER")
        if (("FULL_A64_COMPILER" in envm) and (al_len(envm.get("FULL_A64_COMPILER")) > 0))
        else "1"
    )
    deps_done = (al_bool(("ALIEN_DEPS_DONE" in envm)) and al_bool((al_len(envm.get("ALIEN_DEPS_DONE")) > 0)))
    has_env_jobs = al_bool(("ALIEN_TEST_JOBS" in envm))
    env_jobs = (envm.get("ALIEN_TEST_JOBS") if al_truthy(has_env_jobs) else None)
    has_omp_env = (
        (al_bool(("OMP_NUM_THREADS" in envm)) and al_bool((al_len(envm.get("OMP_NUM_THREADS")) > 0))) or
        (al_bool(("OMP_THREAD_LIMIT" in envm)) and al_bool((al_len(envm.get("OMP_THREAD_LIMIT")) > 0)))
    )
    need_cd = al_bool((not al_equal(cur, repo)))
    return {
        "repo": repo,
        "cwd": cur,
        "need-cd": need_cd,
        "self-exe": self_exe,
        "home": home,
        "aug-path": aug_path,
        "script-path": script_path,
        "cc": cc_val,
        "make": make_val,
        "full-a64": full_a64,
        "deps-done": deps_done,
        "has-env-jobs": has_env_jobs,
        "env-jobs": env_jobs,
        "has-omp-env": has_omp_env
    }

# Declare CLI option specs parsed by exp.cli (keeping jobs as string for strict 1..9999 validation).
def xrt_cli_specs():
    return [
        ["jobs", sym("str"), "-j", None, "Max parallel jobs (1..9999; default auto 1..8)"],
        ["gc-size", sym("str"), None, None, "Runtime GC nursery size in bytes (ELF _start flag)"],
        ["gc-thresh", sym("str"), None, None, "Runtime GC threshold in bytes (ELF _start flag)"],
        ["fast", sym("flag"), None, None, "Run the default AlienWeb suite (web only)"],
        ["full", sym("flag"), None, None, "Include long fuzz and DST suites (web only)"]
    ]

# Format the concise usage string plus exp.cli option details.
def xrt_usage_text(prog):
    p = (prog if (stringp(prog) and (al_len(prog) > 0)) else "alien-runner")
    return ("usage: " + p + " [-j N|--jobs N] [deps|test|web|examples|verify|all|fuzz|summary-selftest]\n\n" + cli.format_usage(p, "Native Alien test, examples, and verification runner.", xrt_cli_specs()))

# Scan past leading '0' bytes in an all-digit string, returning the index of the first non-zero digit.
def xrt_skip_zeros(raw, i, n):
    if (i >= n):
        return n
    elif al_num_eq(al_at(raw, i), 48):
        return xrt_skip_zeros(raw, al_wrap((i + 1)), n)
    else:
        return i

# Strictly validate a jobs string (digits only, 1..9999 after stripping leading zeros) without huge-int noise.
def xrt_validate_jobs(raw):
    if ((not stringp(raw)) or (not al_truthy(s.digits_p(raw)))):
        return cli.err(("ERROR: invalid jobs value '" + (raw if stringp(raw) else "") + "' (expected positive integer >= 1)"))
    else:
        n = al_len(raw)
        nz = xrt_skip_zeros(raw, 0, n)
        norm = al_sub(raw, nz, n)
        nl = al_len(norm)
        if (nl > 4):
            return cli.err(("ERROR: invalid jobs value '" + raw + "' (expected positive integer 1..9999)"))
        elif al_num_eq(nl, 0):
            return cli.err(("ERROR: invalid jobs value '" + raw + "' (expected positive integer >= 1)"))
        else:
            v = string_to_number(norm)
            if (v < 1):
                return cli.err(("ERROR: invalid jobs value '" + raw + "' (expected positive integer >= 1)"))
            else:
                return cli.ok(v)

# Strictly validate a --gc-size or --gc-thresh value (unsigned decimal integer 0..4294967296).
def xrt_validate_gc_opt(flag, raw):
    if (raw is None):
        return cli.ok(None)
    elif ((not stringp(raw)) or (not al_truthy(s.digits_p(raw)))):
        return cli.err(("ERROR: invalid value '" + (raw if stringp(raw) else "") + "' for '" + flag + "' (expected integer 0..4294967296)"))
    else:
        n = al_len(raw)
        nz = xrt_skip_zeros(raw, 0, n)
        norm = al_sub(raw, nz, n)
        if al_num_eq(al_len(norm), 0):
            return cli.ok(0)
        elif (al_len(norm) > 10):
            return cli.err(("ERROR: invalid value '" + raw + "' for '" + flag + "' (expected integer 0..4294967296)"))
        else:
            v = string_to_number(norm)
            if (v > 4294967296):
                return cli.err(("ERROR: invalid value '" + raw + "' for '" + flag + "' (expected integer 0..4294967296)"))
            else:
                return cli.ok(v)

# Reject `--gc-size=...` or `--gc-thresh=...` forms before `--` because ELF `_start` only accepts space-separated values.
def xrt_check_raw_gc_eq(args):
    if (args is None):
        return cli.ok(True)
    elif al_equal(head(args), "--"):
        return cli.ok(True)
    elif (al_truthy(s.starts_with(head(args), "--gc-size=")) or
        al_truthy(s.starts_with(head(args), "--gc-thresh="))):
        return cli.err(("ERROR: unsupported syntax '" + head(args) + "' (use space-separated --gc-size N / --gc-thresh N)"))
    else:
        return xrt_check_raw_gc_eq(tail(args))

# Parse comma-separated strictly ascending Linux CPU range tokens (e.g. "0,2-3") into inclusive (lo . hi) pairs, or nil on invalid syntax.
# local
def xrt_parse_cpu_range_list(parts: XrtStrList, prev_hi: int, acc: list[tuple[int, int]]) -> list[tuple[int, int]] | None:
    if (parts is None):
        if (acc is None):
            return None
        else:
            return reverse(acc)
    else:
        seg = s.trim(head(parts))
        dash = s.index_of(seg, "-")
        if al_num_eq(al_len(seg), 0):
            return None
        elif (dash < 0):
            if al_truthy(s.digits_p(seg)):
                v = string_to_number(seg)
                if ((v >= 0) and (v <= 65536) and (v > prev_hi)):
                    return xrt_parse_cpu_range_list(tail(parts), v, cons(cons(v, v), acc))
                else:
                    return None
            else:
                return None
        else:
            lo_s = al_sub(seg, 0, dash)
            hi_s = al_sub(seg, al_wrap((dash + 1)), al_len(seg))
            if ((al_len(lo_s) > 0) and
                (al_len(hi_s) > 0) and
                al_truthy(s.digits_p(lo_s)) and
                al_truthy(s.digits_p(hi_s))):
                lo = string_to_number(lo_s)
                hi = string_to_number(hi_s)
                if ((lo >= 0) and (hi >= lo) and (hi <= 65536) and (lo > prev_hi)):
                    return xrt_parse_cpu_range_list(tail(parts), hi, cons(cons(lo, hi), acc))
                else:
                    return None
            else:
                return None

# Sum the number of CPUs covered by a list of inclusive (lo . hi) ranges.
# local
def xrt_sum_cpu_ranges(rs: list[tuple[int, int]], acc: int) -> int:
    if (rs is None):
        return acc
    else:
        r = head(rs)
        return xrt_sum_cpu_ranges(tail(rs), al_wrap((acc + al_wrap((al_wrap((tail(r) - head(r))) + 1)))))

# Count CPUs in the intersection of two sorted disjoint inclusive (lo . hi) range lists in O(|a| + |b|).
# local
def xrt_intersect_cpu_ranges(a: list[tuple[int, int]], b: list[tuple[int, int]], acc: int) -> int:
    if ((a is None) or (b is None)):
        return acc
    else:
        ra = head(a)
        rb = head(b)
        alo = head(ra)
        ahi = tail(ra)
        blo = head(rb)
        bhi = tail(rb)
        lo = (alo if (alo > blo) else blo)
        hi = (ahi if (ahi < bhi) else bhi)
        add = (al_wrap((al_wrap((hi - lo)) + 1)) if (lo <= hi) else 0)
        if (ahi <= bhi):
            return xrt_intersect_cpu_ranges(tail(a), b, al_wrap((acc + add)))
        else:
            return xrt_intersect_cpu_ranges(a, tail(b), al_wrap((acc + add)))

# Extract the trimmed Cpus_allowed_list value from /proc/self/status text, or nil.
# local
def xrt_extract_cpus_allowed(txt: str) -> str | None:
    key = "\nCpus_allowed_list:"
    klen = al_len(key)
    p0 = (
        18
        if al_truthy(s.starts_with(txt, "Cpus_allowed_list:"))
        else (lambda hit: (-1 if (hit < 0) else al_wrap((hit + klen))))(string_find(txt, key, 0))
    )
    if (p0 < 0):
        return None
    else:
        nl = bytes_find_byte(txt, p0, 10)
        end = (al_len(txt) if (nl < 0) else nl)
        val = s.trim(al_sub(txt, p0, end))
        if (al_len(val) > 0):
            return val
        else:
            return None

# Count effective affinity-allowed online CPUs via /proc/self/status Cpus_allowed_list intersected with sysfs online, or -1 if unavailable.
# local
# !caps: (!fs-ro !try)
def xrt_detect_affinity_cpus() -> int:
    rs = xa_try((lambda : read_file("/proc/self/status")))
    if (not (vecp(rs) and al_eq(al_at(rs, 0), sym("ok")))):
        return -1
    else:
        allowed_s = xrt_extract_cpus_allowed(al_at(rs, 1))
        if (allowed_s is None):
            return -1
        else:
            allowed = xrt_parse_cpu_range_list(s.split_char(allowed_s, ","), -1, None)
            if (allowed is None):
                return -1
            else:
                ro = xa_try((lambda : read_file("/sys/devices/system/cpu/online")))
                online = (
                    (
                        lambda ot:
                            (xrt_parse_cpu_range_list(s.split_char(ot, ","), -1, None) if (al_len(ot) > 0) else None)
                    )(s.trim(al_at(ro, 1)))
                    if (vecp(ro) and al_eq(al_at(ro, 0), sym("ok")))
                    else None
                )
                if (not (online is None)):
                    return xrt_intersect_cpu_ranges(allowed, online, 0)
                else:
                    return xrt_sum_cpu_ranges(allowed, 0)

# Auto-detect default parallel job count honoring process CPU affinity (taskset/cpuset) and OMP_* env vars, clamped to 1..8.
# local
# !caps: (!fs-ro !exec !try)
def xrt_detect_jobs_with(has_omp_env: bool) -> int:
    fast_n = (-1 if al_truthy(has_omp_env) else xrt_detect_affinity_cpus())
    n = (fast_n if (fast_n > 0) else sh.nproc())
    if (n < 1):
        return 4
    elif (n > 8):
        return 8
    else:
        return n

# Auto-detect default parallel job count honoring process CPU affinity (falling back to exp.sh/nproc), clamped to 1..8.
# !caps: (!fs-ro !exec !try)
def xrt_detect_jobs():
    return xrt_detect_jobs_with(None)

# Clamp a parallel worker count to the 1..16 range accepted by Alien tool --jobs flags.
def xrt_cap16(n):
    if (n > 16):
        return 16
    elif (n < 1):
        return 1
    else:
        return n

# Recognize a supported subcommand before probing the toolchain.
def xrt_valid_cmd_p(cmd):
    return (
        al_equal(cmd, "deps") or
        (
            al_equal(cmd, "test") or
            (
                al_equal(cmd, "web") or
                (
                    al_equal(cmd, "examples") or
                    (
                        al_equal(cmd, "verify") or
                        (al_equal(cmd, "all") or (al_equal(cmd, "fuzz") or al_equal(cmd, "summary-selftest")))
                    )
                )
            )
        )
    )

# System-path optional tools probed strictly via exp.sh/sys-which.
def xrt_sys_tools():
    return ["as", "ld", "objdump", "ldd", "python3", "node", "gcc"]

# PATH/user-dir optional tools probed via exp.sh/which (with specialized probes for lean and qemu-aarch64).
def xrt_path_tools():
    return ["rustc", "cargo", "lean", "make", "timeout", "qemu-aarch64", "go", "erlc", "erl"]

# Required native binaries under build/ that must exist and be executable for any gate to run.
def xrt_required_bins():
    return [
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

# Probe an optional tool along aug-path in PATH order (checking qemu-aarch64-static fallback for qemu-aarch64).
# !caps: !fs-ro
def xrt_probe_path_tool(name: str, aug_path: str) -> str | None:
    hit = xrt_which_in_path(name, aug_path)
    if (not (hit is None)):
        return hit
    elif al_equal(name, "qemu-aarch64"):
        return xrt_which_in_path("qemu-aarch64-static", aug_path)
    else:
        return None

# Probe and print status lines for system-path optional host tools.
# !caps: (!io !fs-ro !exec)
def xrt_deps_sys_loop(tools):
    if (tools is None):
        return None
    else:
        tname = head(tools)
        hit = sh.sys_which(tname)
        if stringp(hit):
            print(("  found    " + tname + ": " + hit))
        else:
            print(("  MISSING  " + tname + " (dependent checks will [SKIP]; checked /usr/bin, /bin, /usr/local/bin, ~/.local/bin)"))
        return xrt_deps_sys_loop(tail(tools))

# Probe and print status lines for PATH/user-dir optional host tools in PATH precedence order.
# !caps: (!io !fs-ro)
def xrt_deps_path_loop(tools, aug_path):
    if (tools is None):
        return None
    else:
        tname = head(tools)
        hit = xrt_probe_path_tool(tname, aug_path)
        if stringp(hit):
            print(("  found    " + tname + ": " + hit))
        else:
            print(("  MISSING  " + tname + " (dependent checks will [SKIP])"))
        return xrt_deps_path_loop(tail(tools), aug_path)

# Check that every required build/<bin> artifact exists and is executable, returning missing names.
# !caps: (!io !fs-ro)
def xrt_deps_bins_loop(repo_root, bins, missing_rev):
    if (bins is None):
        return reverse(missing_rev)
    else:
        b = head(bins)
        p = sh.path_join(repo_root, ("build/" + b))
        if (al_truthy(sh.file_p(p)) and al_truthy(sh.exec_p(p))):
            return xrt_deps_bins_loop(repo_root, tail(bins), missing_rev)
        else:
            print(("  MISSING  build/" + b + " (REQUIRED: build it first, see Makefile)"))
            return xrt_deps_bins_loop(repo_root, tail(bins), cons(b, missing_rev))

# Run the full dependency preflight; fail closed (exit 1) if any required build/ binary is missing.
# !caps: (!io !fs-ro !exec)
def xrt_run_deps(repo_root, aug_path):
    print("--- dependency preflight (kernel-only core; everything below is OPTIONAL) ---")
    xrt_deps_sys_loop(xrt_sys_tools())
    xrt_deps_path_loop(xrt_path_tools(), aug_path)
    missing = xrt_deps_bins_loop(repo_root, xrt_required_bins(), None)
    print("--- end preflight ---")
    if (missing is None):
        return 0
    else:
        print_err(("FATAL: required build artifacts missing: " + string_join(missing, " ") + " (not optional tools; nothing was verified)"))
        return 1

# Construct a fresh immutable runner state #(fails-rev skipped-rev skiplines-rev capture-p captured-rev).
def xrt_new_state(capture_p: bool) -> XrtState:
    return [None, None, None, capture_p, None]

# Emit one line either directly to stdout (normal mode) or into the state capture buffer (selftest mode).
# !caps: !io
def xrt_emit_line(st: XrtState, line: str) -> XrtState:
    if al_truthy(al_at(st, 3)):
        return [al_at(st, 0), al_at(st, 1), al_at(st, 2), True, cons(line, al_at(st, 4))]
    else:
        print(line)
        return st

# Emit captured multi-line step output directly to stdout or append its lines to the state capture buffer.
def xrt_emit_output_lines(lines: XrtStrList, cap_rev: XrtStrList) -> XrtStrList:
    if (lines is None):
        return cap_rev
    else:
        return xrt_emit_output_lines(tail(lines), cons(head(lines), cap_rev))

# Emit a step's combined output string to stdout or into the selftest capture buffer without extra blank lines.
# !caps: !io
def xrt_emit_output(st: XrtState, text: str) -> XrtState:
    if al_num_eq(al_len(text), 0):
        return st
    elif al_truthy(al_at(st, 3)):
        return [
            al_at(st, 0),
            al_at(st, 1),
            al_at(st, 2),
            True,
            xrt_emit_output_lines(s.split_lines(text), al_at(st, 4))
        ]
    else:
        xrt_write_stdout(text)
        return st

# Return the full newline-joined text captured in a selftest state.
def xrt_captured_text(st: XrtState) -> str:
    return string_join(reverse(al_at(st, 4)), "\n")

# Prepend formatted "  (<label>) <skip-line>" entries onto skiplines-rev in submission order.
def xrt_append_skiplines(label: str, skips: XrtStrList, skiplines_rev: XrtStrList) -> XrtStrList:
    if (skips is None):
        return skiplines_rev
    else:
        return xrt_append_skiplines(label, tail(skips), cons(("  (" + label + ") " + head(skips)), skiplines_rev))

# Test whether path is a symbolic link without following it via sys-lstat (zero forks).
# !caps: !fs-ro
def xrt_symlink_p(path) -> bool:
    if ((not stringp(path)) or al_num_eq(al_len(path), 0)):
        return None
    else:
        st = sys_lstat(path)
        return (al_bool((not (st is None))) and al_bool(al_num_eq((nth(2, st) & 61440), 40960)))

# Save step output and exit code sidecar (<path> and <path>.rc) safely, refusing symlinks and catching I/O errors.
# !caps: (!io !fs !try)
def xrt_save_log(log_save: str, text: str, rc: int):
    if (al_len(log_save) > 0):
        rc_path = (log_save + ".rc")
        if (al_truthy(xrt_symlink_p(log_save)) or al_truthy(xrt_symlink_p(rc_path))):
            print_err(("WARNING: refusing to write log through symlink: " + log_save))
            return None
        else:
            tr = xa_try((lambda : (write_file(log_save, text), write_file(rc_path, (str(rc) + "\n")), True)[-1]))
            if al_eq(al_at(tr, 0), sym("ok")):
                return None
            else:
                print_err(("WARNING: failed to save log " + log_save + ": " + str(al_at(tr, 1))))
                return None
    else:
        return None

# Emit a step's header, output, and [PASS]/[PASS-WITH-SKIPS]/[FAIL] verdict, updating runner state.
# !caps: (!io !fs !try)
def xrt_record_step(st: XrtState, label: str, combined: str, rc: int, dur_str: str, log_save: str) -> XrtState:
    _sv = xrt_save_log(log_save, combined, rc)
    st1 = xrt_emit_line(st, (">>> " + label))
    st2 = xrt_emit_output(st1, combined)
    skips = (
        tk.skip_scan(combined)
        if ((string_find(combined, "[SKIP]", 0) >= 0) or
            (string_find(combined, "elf_vs_gas=SKIPPED(", 0) >= 0))
        else None
    )
    nsk = al_len(skips)
    dur_sfx = ((" (" + dur_str + ")") if (al_len(dur_str) > 0) else "")
    if (not al_num_eq(rc, 0)):
        st3 = xrt_emit_line(st2, ("[FAIL] " + label + " (rc=" + str(rc) + ")"))
        return [cons(label, al_at(st3, 0)), al_at(st3, 1), al_at(st3, 2), al_at(st3, 3), al_at(st3, 4)]
    elif (nsk > 0):
        tools = tk.skip_tools(skips)
        tools_disp = (tools if (al_len(tools) > 0) else "see [SKIP] lines")
        tools_sum = (tools if (al_len(tools) > 0) else "unspecified")
        verdict = ("[PASS-WITH-SKIPS] " + label + " (" + str(nsk) + " skipped: " + tools_disp + "; skipped checks are NOT verified)" + dur_sfx)
        step_rec = ("  " + label + ": " + str(nsk) + " skipped (" + tools_sum + ")")
        st3 = xrt_emit_line(st2, verdict)
        return [
            al_at(st3, 0),
            cons(step_rec, al_at(st3, 1)),
            xrt_append_skiplines(label, skips, al_at(st3, 2)),
            al_at(st3, 3),
            al_at(st3, 4)
        ]
    else:
        return xrt_emit_line(st2, ("[PASS] " + label + dur_sfx))

# Emit every string in xs sequentially through xrt-emit-line.
# !caps: !io
def xrt_emit_list(st: XrtState, xs: XrtStrList) -> XrtState:
    if (xs is None):
        return st
    else:
        return xrt_emit_list(xrt_emit_line(st, head(xs)), tail(xs))

# Emit failure labels prefixed with two spaces through xrt-emit-line.
# !caps: !io
def xrt_emit_fails(st: XrtState, xs: XrtStrList) -> XrtState:
    if (xs is None):
        return st
    else:
        return xrt_emit_fails(xrt_emit_line(st, ("  " + head(xs))), tail(xs))

# Print the honest final runner summary and return (cons rc final-state); skips never yield plain all-passed.
# !caps: !io
def xrt_summary(st: XrtState) -> tuple[int, XrtState]:
    fails = reverse(al_at(st, 0))
    skipped = reverse(al_at(st, 1))
    skiplines = reverse(al_at(st, 2))
    nsteps = al_len(skipped)
    nskips = al_len(skiplines)
    st1 = xrt_emit_line(st, "=== alien-runner summary ===")
    st2 = (
        (
            lambda sa:
                (lambda sb: xrt_emit_list(sb, skiplines))(xrt_emit_list(sa, skipped))
        )(xrt_emit_line(st1, ("SKIPPED: " + str(nskips) + " skipped check(s) in " + str(nsteps) + " step(s) (optional tools missing; NOT verified):")))
        if (nsteps > 0)
        else st1
    )
    if (not (fails is None)):
        st3 = xrt_emit_line(st2, "FAILED steps:")
        st4 = xrt_emit_fails(st3, fails)
        return cons(1, st4)
    elif (nsteps > 0):
        st3 = xrt_emit_line(st2, ("PASSED-WITH-SKIPS: all executed steps passed, but " + str(nskips) + " check(s) were skipped (see SKIPPED list above); this is NOT a full pass"))
        return cons(0, st3)
    else:
        st3 = xrt_emit_line(st2, "all steps passed (0 checks skipped)")
        return cons(0, st3)

# Whitelist of intentionally allowed duplicate top-level definitions (currently empty).
def xrt_dup_defs_allow():
    return None

# Test whether byte c is ASCII horizontal/vertical whitespace (space, tab, VT, FF, CR).
def xrt_hws_byte_p(c):
    return (
        al_bool(al_num_eq(c, 32)) or
        (
            al_bool(al_num_eq(c, 9)) or
            (al_bool(al_num_eq(c, 11)) or (al_bool(al_num_eq(c, 12)) or al_bool(al_num_eq(c, 13))))
        )
    )

# Test whether byte c belongs to [a-z0-9-] for matching def-* definition form keywords.
def xrt_def_dash_byte_p(c):
    return (
        (al_bool((c >= 97)) and al_bool((c <= 122))) or
        ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 45)))
    )

# Verify every byte in kw[i..n) is in [a-z0-9-].
def xrt_all_def_dash_p(kw, i, n):
    if (i >= n):
        return True
    elif al_truthy(xrt_def_dash_byte_p(al_at(kw, i))):
        return xrt_all_def_dash_p(kw, al_wrap((i + 1)), n)
    else:
        return None

# Test whether a column-0 form head matches def|defun|defun-local|defmacro|defvar|defconst|defstruct|defn|def-[a-z0-9-]*.
def xrt_def_keyword_p(kw):
    return (
        True
        if al_equal(kw, "def")
        else (
            True
            if al_equal(kw, "defun")
            else (
                True
                if al_equal(kw, "defun-local")
                else (
                    True
                    if al_equal(kw, "defmacro")
                    else (
                        True
                        if al_equal(kw, "defvar")
                        else (
                            True
                            if al_equal(kw, "defconst")
                            else (
                                True
                                if al_equal(kw, "defstruct")
                                else (
                                    True
                                    if al_equal(kw, "defn")
                                    else (
                                        (xrt_all_def_dash_p(kw, 4, al_len(kw)) if al_truthy(s.starts_with(kw, "def-")) else None)
                                        if (al_len(kw) >= 4)
                                        else None
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Test whether byte c terminates the defined name token in dup_defs_check (whitespace or []()).
def xrt_name_delim_p(c):
    return al_or(
        xrt_hws_byte_p(c),
        lambda: (
            al_bool(al_num_eq(c, 10)) or
            (
                al_bool(al_num_eq(c, 40)) or
                (al_bool(al_num_eq(c, 41)) or (al_bool(al_num_eq(c, 91)) or al_bool(al_num_eq(c, 93))))
            )
        )
    )

# Scan forward over non-whitespace bytes to find the end of a column-0 form keyword.
def xrt_scan_kw_end(ln, i, n):
    if ((i < n) and
        (not al_truthy(xrt_hws_byte_p(al_at(ln, i)))) and
        (not al_num_eq(al_at(ln, i), 40)) and
        (not al_num_eq(al_at(ln, i), 41)) and
        (not al_num_eq(al_at(ln, i), 91)) and
        (not al_num_eq(al_at(ln, i), 93))):
        return xrt_scan_kw_end(ln, al_wrap((i + 1)), n)
    else:
        return i

# Scan forward past horizontal whitespace bytes.
def xrt_skip_hws(ln, i, n):
    if ((i < n) and al_truthy(xrt_hws_byte_p(al_at(ln, i)))):
        return xrt_skip_hws(ln, al_wrap((i + 1)), n)
    else:
        return i

# Scan forward over name token bytes (anything except whitespace, '[', ']', '(', ')').
def xrt_scan_name_end(ln, i, n):
    if ((i < n) and (not al_truthy(xrt_name_delim_p(al_at(ln, i))))):
        return xrt_scan_name_end(ln, al_wrap((i + 1)), n)
    else:
        return i

# Extract the top-level defined symbol name from a column-0 source line (plain or generic header), or return nil if not a definition.
def xrt_extract_def_name(ln: str) -> str | None:
    n = al_len(ln)
    if ((n < 5) or (not al_num_eq(al_at(ln, 0), 40))):
        return None
    else:
        kw_end = xrt_scan_kw_end(ln, 1, n)
        kw = al_sub(ln, 1, kw_end)
        if ((not al_truthy(xrt_def_keyword_p(kw))) or
            (kw_end >= n) or
            (not al_truthy(xrt_hws_byte_p(al_at(ln, kw_end))))):
            return None
        else:
            nm0 = xrt_skip_hws(ln, kw_end, n)
            nm_start = (
                xrt_skip_hws(ln, al_wrap((nm0 + 1)), n)
                if ((nm0 < n) and al_num_eq(al_at(ln, nm0), 40))
                else nm0
            )
            nm_end = xrt_scan_name_end(ln, nm_start, n)
            if (nm_end > nm_start):
                return al_sub(ln, nm_start, nm_end)
            else:
                return None

# Test whether byte c ends a bare atom for the builtin reader (xa-std-is-delim: tab, LF, CR, space, `"`, `'`, `(`,
# `)`, `,`, `;`, backtick), so the duplicate-definition scanner opens literals exactly where parse-lisp does.
def xrt_reader_delim_p(c: int) -> bool:
    return (
        al_bool(al_num_eq(c, 9)) or
        (
            al_bool(al_num_eq(c, 10)) or
            (
                al_bool(al_num_eq(c, 13)) or
                (
                    al_bool(al_num_eq(c, 32)) or
                    (
                        al_bool(al_num_eq(c, 34)) or
                        (
                            al_bool(al_num_eq(c, 39)) or
                            (
                                al_bool(al_num_eq(c, 40)) or
                                (
                                    al_bool(al_num_eq(c, 41)) or
                                    (al_bool(al_num_eq(c, 44)) or (al_bool(al_num_eq(c, 59)) or al_bool(al_num_eq(c, 96))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Test whether ln[i] exists and is byte b.
def xrt_byte_at_p(ln: str, i: int, n: int, b: int) -> bool:
    return (al_bool((i < n)) and al_bool(al_num_eq(al_at(ln, i), b)))

# Advance the reader's lexical state over ln[i..n): 0 = code, 34 = inside a "string", 124 = inside a |symbol| (both
# span lines; a backslash escapes one byte). `at-tok` marks a token start, the only place `|` opens a symbol.
def xrt_lex_line_state(ln: str, i: int, n: int, st: int, at_tok: bool) -> int:
    if (i >= n):
        return st
    else:
        c = al_at(ln, i)
        if (not al_num_eq(st, 0)):
            if al_num_eq(c, 92):
                return xrt_lex_line_state(ln, al_wrap((i + 2)), n, st, None)
            elif al_num_eq(c, st):
                return xrt_lex_line_state(ln, al_wrap((i + 1)), n, 0, True)
            else:
                return xrt_lex_line_state(ln, al_wrap((i + 1)), n, st, None)
        elif (not al_truthy(at_tok)):
            if al_truthy(xrt_reader_delim_p(c)):
                return xrt_lex_line_state(ln, i, n, 0, True)
            else:
                return xrt_lex_line_state(ln, al_wrap((i + 1)), n, 0, None)
        elif al_num_eq(c, 59):
            return 0
        elif (al_num_eq(c, 34) or al_num_eq(c, 124)):
            return xrt_lex_line_state(ln, al_wrap((i + 1)), n, c, None)
        elif ((al_num_eq(c, 44) and al_truthy(xrt_byte_at_p(ln, al_wrap((i + 1)), n, 64))) or
            (al_num_eq(c, 35) and al_truthy(xrt_byte_at_p(ln, al_wrap((i + 1)), n, 40)))):
            return xrt_lex_line_state(ln, al_wrap((i + 2)), n, 0, True)
        elif al_truthy(xrt_reader_delim_p(c)):
            return xrt_lex_line_state(ln, al_wrap((i + 1)), n, 0, True)
        else:
            return xrt_lex_line_state(ln, al_wrap((i + 1)), n, 0, None)

# Return the lexical state after one whole line, skipping the byte walk when no byte can change it.
def xrt_line_end_state(ln: str, st: int) -> int:
    if al_num_eq(st, 0):
        if ((bytes_find_byte(ln, 0, 34) < 0) and (bytes_find_byte(ln, 0, 124) < 0)):
            return 0
        else:
            return xrt_lex_line_state(ln, 0, al_len(ln), 0, True)
    elif ((bytes_find_byte(ln, 0, st) < 0) and (bytes_find_byte(ln, 0, 92) < 0)):
        return st
    else:
        return xrt_lex_line_state(ln, 0, al_len(ln), st, None)

# Collect column-0 definition names from lines that start outside every multi-line string or |symbol| literal
# (embedded source payloads hold column-0 `(defun ...` text), returning (values names state-at-EOF).
def xrt_collect_def_names_lines(lines: XrtStrList, st: int, acc: XrtStrList) -> tuple[XrtStrList, int]:
    if (lines is None):
        return (acc, st)
    else:
        ln = head(lines)
        nm = (xrt_extract_def_name(ln) if al_num_eq(st, 0) else None)
        return xrt_collect_def_names_lines(tail(lines), xrt_line_end_state(ln, st), (acc if (nm is None) else cons(nm, acc)))

# Drop a line-0 `#!` shebang, which the builtin reader skips as a comment.
def xrt_drop_shebang(lines: XrtStrList) -> XrtStrList:
    if ((not (lines is None)) and al_truthy(s.starts_with(head(lines), "#!"))):
        return tail(lines)
    else:
        return lines

# Collect column-0 definition names across repo-relative files via pure read-file, returning (values names bad)
# where bad lists the files that end inside a string or |symbol| literal (their line states cannot be trusted).
# !caps: !fs-ro
def xrt_collect_def_names_files(root_dir: str, rel_files: XrtStrList, acc: XrtStrList, bad: XrtStrList) -> tuple[XrtStrList, XrtStrList]:
    if (rel_files is None):
        return (acc, bad)
    else:
        rel = head(rel_files)
        full = sh.path_join(root_dir, rel)
        src = (read_file(full) if al_truthy(sh.file_p(full)) else "")
        acc2, st = xrt_collect_def_names_lines(xrt_drop_shebang(s.split_lines(src)), 0, acc)
        return xrt_collect_def_names_files(root_dir, tail(rel_files), acc2, (bad if al_num_eq(st, 0) else cons(rel, bad)))

# Format the failure for files whose source ends inside a string or |symbol| literal.
def xrt_unterminated_msg(files: XrtStrList) -> str:
    return ("unterminated string or |symbol| literal (duplicate-definition scan cannot trust its line state) in:\n" + string_join(reverse(files), "\n") + "\n")

# Scan a sorted list of strings and return sorted unique names that appear at least twice (excluding whitelist).
def xrt_find_sorted_dups(xs: XrtStrList, prev: str | None, prev_dup: bool, allow: XrtStrList, acc: XrtStrList) -> XrtStrList:
    if (xs is None):
        return reverse(acc)
    else:
        cur = head(xs)
        if ((not (prev is None)) and al_equal(cur, prev)):
            if (al_truthy(prev_dup) or (not (member(cur, allow) is None))):
                return xrt_find_sorted_dups(tail(xs), cur, True, allow, acc)
            else:
                return xrt_find_sorted_dups(tail(xs), cur, True, allow, cons(cur, acc))
        else:
            return xrt_find_sorted_dups(tail(xs), cur, None, allow, acc)

# Compute sorted unique duplicate definition names from an unsorted list of extracted names.
def xrt_dup_names_only(names: XrtStrList) -> XrtStrList:
    return xrt_find_sorted_dups(s.sort_strings(names), None, None, xrt_dup_defs_allow(), None)

# Check each tools/*.aln file individually for duplicate top-level definitions and unterminated literals.
# !caps: !fs-ro
def xrt_dup_defs_tools_loop(root_dir: str, files: XrtStrList, out_rev: XrtStrList, fail_p: bool) -> tuple[bool, XrtStrList]:
    if (files is None):
        return (fail_p, out_rev)
    else:
        rel = head(files)
        names, bad = xrt_collect_def_names_files(root_dir, [rel], None, None)
        dups = xrt_dup_names_only(names)
        out1 = (out_rev if (bad is None) else cons(xrt_unterminated_msg(bad), out_rev))
        out2 = (
            out1
            if (dups is None)
            else cons(("duplicate top-level definition in " + rel + ":\n" + string_join(dups, "\n") + "\n"), out1)
        )
        return xrt_dup_defs_tools_loop(root_dir, tail(files), out2, (
            fail_p
            if al_truthy(fail_p)
            else (al_bool((not (bad is None))) or al_bool((not (dups is None))))
        ))

# Check tools/*.aln (per file) and src/xa_*.aln (across modules, excluding xa_compiler_all.aln) for duplicate defs.
# !caps: !fs-ro
def xrt_dup_defs_check(root_dir: str) -> XrtCmdRes:
    tool_files = xrt_list_matching_files(root_dir, "tools", "", ".aln", None)
    src_files = xrt_list_matching_files(root_dir, "src", "xa_", ".aln", "xa_compiler_all.aln")
    fail1, out1 = xrt_dup_defs_tools_loop(root_dir, tool_files, None, None)
    src_names, src_bad = xrt_collect_def_names_files(root_dir, src_files, None, None)
    src_dups = xrt_dup_names_only(src_names)
    out1b = (out1 if (src_bad is None) else cons(xrt_unterminated_msg(src_bad), out1))
    fail2 = (
        fail1
        if al_truthy(fail1)
        else (al_bool((not (src_bad is None))) or al_bool((not (src_dups is None))))
    )
    out2 = (
        out1b
        if (src_dups is None)
        else cons(
            ("duplicate top-level definition across src/xa_*.aln:\n" + string_join(src_dups, "\n") + "\n"),
            out1b
        )
    )
    return [(1 if al_truthy(fail2) else 0), bytes_concat(reverse(out2)), ""]

# Scan one line of tools/bootstrap/stage0_vm.c for every `reg_builtin(vm, "<nonempty>"` registration.
def xrt_scan_vm_builtins_line(ln, pos, n, have):
    hit = string_find(ln, "reg_builtin(vm,", pos)
    if (hit < 0):
        return have
    else:
        p1 = xrt_skip_hws(ln, al_wrap((hit + 15)), n)
        if ((p1 < n) and al_num_eq(al_at(ln, p1), 34)):
            q2 = bytes_find_byte(ln, al_wrap((p1 + 1)), 34)
            if (q2 < 0):
                return have
            elif (q2 > al_wrap((p1 + 1))):
                nm = al_sub(ln, al_wrap((p1 + 1)), q2)
                return xrt_scan_vm_builtins_line(ln, al_wrap((q2 + 1)), n, map_put(have, nm, True))
            else:
                return xrt_scan_vm_builtins_line(ln, al_wrap((q2 + 1)), n, have)
        else:
            return xrt_scan_vm_builtins_line(ln, al_wrap((hit + 15)), n, have)

# Scan tools/bootstrap/stage0_vm.c line-by-line for every `reg_builtin(vm, "<name>"` registration and return a HAMT set.
def xrt_scan_vm_builtins_lines(lines, have):
    if (lines is None):
        return have
    else:
        ln = head(lines)
        return xrt_scan_vm_builtins_lines(tail(lines), xrt_scan_vm_builtins_line(ln, 0, al_len(ln), have))

# Find the byte offset of the first unquoted ';' comment character on a Lisp line, or n if absent.
def xrt_lisp_comment_cut(ln, i, n, in_str, esc):
    if (i >= n):
        return n
    else:
        c = al_at(ln, i)
        if al_truthy(in_str):
            if al_truthy(esc):
                return xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, True, None)
            elif al_num_eq(c, 92):
                return xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, True, True)
            elif al_num_eq(c, 34):
                return xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, None, None)
            else:
                return xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, True, None)
        elif al_num_eq(c, 34):
            return xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, True, None)
        elif al_num_eq(c, 59):
            return i
        else:
            return xrt_lisp_comment_cut(ln, al_wrap((i + 1)), n, None, None)

# Extract every double-quoted string literal on a comment-stripped line, deduplicating via seen map.
def xrt_extract_quoted_loop(ln: str, pos: int, n: int, seen: XrtStrSet, acc_rev: XrtStrList) -> tuple[XrtStrSet, XrtStrList]:
    q1 = bytes_find_byte(ln, pos, 34)
    if ((q1 < 0) or (al_wrap((q1 + 1)) >= n)):
        return (seen, acc_rev)
    else:
        q2 = bytes_find_byte(ln, al_wrap((q1 + 1)), 34)
        if (q2 < 0):
            return (seen, acc_rev)
        else:
            nm = al_sub(ln, al_wrap((q1 + 1)), q2)
            if ((al_len(nm) > 0) and (not (nm in seen))):
                return xrt_extract_quoted_loop(ln, al_wrap((q2 + 1)), n, map_put(seen, nm, True), cons(nm, acc_rev))
            else:
                return xrt_extract_quoted_loop(ln, al_wrap((q2 + 1)), n, seen, acc_rev)

# Parse xat-stage0-vm-names and xat-stage0-native-only-names from tools/xa_self_test.aln lines.
def xrt_parse_stage0_lists(lines: XrtStrList, sec: int, seen_v: XrtStrSet, vmn_rev: XrtStrList, seen_n: XrtStrSet, nat_rev: XrtStrList) -> tuple[XrtStrList, XrtStrList]:
    if (lines is None):
        return (reverse(vmn_rev), reverse(nat_rev))
    else:
        ln = head(lines)
        sec2 = (1 if al_truthy(s.contains(ln, "(def xat-stage0-vm-names")) else (2 if al_truthy(s.contains(ln, "(def xat-stage0-native-only-names")) else (0 if al_truthy(s.contains(ln, "(def xat-stage0-builtins-map")) else sec)))
        if (al_num_eq(sec2, 1) or al_num_eq(sec2, 2)):
            n = al_len(ln)
            cut = xrt_lisp_comment_cut(ln, 0, n, None, None)
            clean = (al_sub(ln, 0, cut) if (cut < n) else ln)
            if al_num_eq(sec2, 1):
                sv2, vr2 = xrt_extract_quoted_loop(clean, 0, al_len(clean), seen_v, vmn_rev)
                return xrt_parse_stage0_lists(tail(lines), sec2, sv2, vr2, seen_n, nat_rev)
            else:
                sn2, nr2 = xrt_extract_quoted_loop(clean, 0, al_len(clean), seen_n, nat_rev)
                return xrt_parse_stage0_lists(tail(lines), sec2, seen_v, vmn_rev, sn2, nr2)
        else:
            return xrt_parse_stage0_lists(tail(lines), sec2, seen_v, vmn_rev, seen_n, nat_rev)

# Partition names into those missing from have (want-present = nil) or unexpectedly present (want-present = t).
def xrt_filter_have(names: XrtStrList, have: XrtStrSet, want_present: bool, acc: XrtStrList) -> XrtStrList:
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        in_h = al_bool((nm in have))
        if al_truthy((in_h if al_truthy(want_present) else al_bool((not al_truthy(in_h))))):
            return xrt_filter_have(tail(names), have, want_present, cons(nm, acc))
        else:
            return xrt_filter_have(tail(names), have, want_present, acc)

# Pure Alien port of stage0_map_check: verify xat-stage0-vm-names vs tools/bootstrap/stage0_vm.c builtins.
# !caps: !fs-ro
def xrt_stage0_map_check(repo_root: str) -> XrtCmdRes:
    vm_path = sh.path_join(repo_root, "tools/bootstrap/stage0_vm.c")
    st_path = sh.path_join(repo_root, "tools/self_test/xa_st_core.aln")
    if (not al_truthy(sh.file_p(vm_path))):
        return [1, "", ("missing " + vm_path + "\n")]
    elif (not al_truthy(sh.file_p(st_path))):
        return [1, "", ("missing " + st_path + "\n")]
    else:
        vm_src = read_file(vm_path)
        have = xrt_scan_vm_builtins_lines(s.split_lines(vm_src), {})
        st_src = read_file(st_path)
        vmn, nat = xrt_parse_stage0_lists(s.split_lines(st_src), 0, {}, None, {}, None)
        miss = xrt_filter_have(vmn, have, None, None)
        both = xrt_filter_have(nat, have, True, None)
        m1 = (
            None
            if (miss is None)
            else [("names in xat-stage0-vm-names missing from stage0_vm.c: " + string_join(miss, " "))]
        )
        m2 = (
            m1
            if (both is None)
            else append(
                m1,
                [("names in xat-stage0-native-only-names that stage0_vm.c provides (move them): " + string_join(both, " "))]
            )
        )
        m3 = (
            append(m2, ["could not parse the stage0 name lists"])
            if ((vmn is None) or (nat is None))
            else m2
        )
        if (m3 is None):
            return [0, "", ""]
        else:
            return [1, (string_join(m3, "\n") + "\n"), ""]

# Resolve an executable command token (slash path or strict PATH-order lookup along search-path).
# !caps: !fs-ro
def xrt_resolve_bin_in_path(bin, search_path: str) -> str | None:
    if ((not stringp(bin)) or al_num_eq(al_len(bin), 0)):
        return None
    elif al_truthy(s.contains(bin, "/")):
        if (al_truthy(sh.file_p(bin)) and al_truthy(sh.exec_p(bin))):
            return bin
        else:
            return None
    else:
        return xrt_which_in_path(bin, search_path)

# Compile tools/bootstrap/stage0_vm.c with CC into a private temp dir and run --self-test ([SKIP] if CC absent).
# !caps: (!fs !exec)
def xrt_stage0_vm_selftest(repo_root: str, cc_cmd, aug_path: str) -> XrtCmdRes:
    parts0 = s.split_ws((cc_cmd if stringp(cc_cmd) else ""))
    parts = (["cc"] if (parts0 is None) else parts0)
    cc_bin = head(parts)
    resolved = xrt_resolve_bin_in_path(cc_bin, aug_path)
    if (resolved is None):
        return [0, ("[SKIP] stage0_vm --self-test: " + cc_bin + " not found\n"), ""]
    else:
        s0d = sh.mktemp_dir("alien-s0vm")
        if (s0d is None):
            return [1, "", "stage0_vm_selftest: failed to create temp dir\n"]
        else:
            out_bin = sh.path_join(s0d, "stage0_vm")
            src_c = sh.path_join(repo_root, "tools/bootstrap/stage0_vm.c")
            envp = [cons("PATH", aug_path)]
            compile_argv = append(
                cons(resolved, tail(parts)),
                ["-O2", "-std=c11", "-Wall", "-Wextra", "-o", out_bin, src_c, "-lm"]
            )
            cr = xrt_as_cmd_res(sh.exec_env(envp, compile_argv, ""))
            if (not al_num_eq(al_at(cr, 0), 0)):
                sh.rm_rf(s0d)
                return cr
            else:
                rr = xrt_as_cmd_res(sh.exec_env(envp, [out_bin, "--self-test"], ""))
                sh.rm_rf(s0d)
                return [
                    al_at(rr, 0),
                    xrt_combine_output(xrt_combine_output(al_at(cr, 1), al_at(cr, 2)), al_at(rr, 1)),
                    al_at(rr, 2)
                ]

# Canonical ordered list of the 101 compiler modules matching Makefile COMPILER_MODULES.
def xrt_compiler_modules():
    return [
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

# Populate stub compiler module files under temp-dir/src for assemble atomicity verification.
# !caps: !fs
def xrt_write_stub_modules(dir, mods):
    if (mods is None):
        return None
    else:
        m = head(mods)
        write_file(sh.path_join(dir, m), (";; " + m + "\n"))
        return xrt_write_stub_modules(dir, tail(mods))

# Compare two regular files byte-for-byte without nesting xa-try (caller provides error boundary).
# !caps: !fs-ro
def xrt_files_eq_raw(p1, p2):
    return (
        (al_equal(read_file(p1), read_file(p2)) if al_truthy(sh.file_p(p2)) else None)
        if al_truthy(sh.file_p(p1))
        else None
    )

# Run optional Makefile assemble stale-rebuild, failure-preservation, and SIGTERM interruption checks.
# !caps: (!fs !exec)
def xrt_assemble_make_checks(repo_root: str, d: str, out: str, expected: str, last: str, make_parts: XrtStrList, make_resolved: str, to_resolved: str, aug_path: str) -> XrtCmdRes:
    envp = [cons("PATH", aug_path), cons("MAKEFLAGS", None), cons("MFLAGS", None), cons("MAKELEVEL", None)]
    mk_argv = append(cons(make_resolved, tail(make_parts)), ["--no-print-directory", "-s", "-C", d, "assemble"])
    cp_ok = sh.cp_file(sh.path_join(repo_root, "Makefile"), sh.path_join(d, "Makefile"))
    if (not al_truthy(cp_ok)):
        return [1, "", "assemble-atomicity: failed to copy Makefile\n"]
    else:
        r1 = xrt_as_cmd_res(sh.exec_env(envp, mk_argv, ""))
        if (not al_num_eq(al_at(r1, 0), 0)):
            return r1
        elif (not al_truthy(xrt_files_eq_raw(out, expected))):
            return [1, "", "assemble-atomicity: make assemble output mismatch\n"]
        else:
            write_file(out, "stale\n")
            r2 = xrt_as_cmd_res(sh.exec_env(envp, mk_argv, ""))
            if (not al_num_eq(al_at(r2, 0), 0)):
                return r2
            elif (not al_truthy(xrt_files_eq_raw(out, expected))):
                return [1, "", "assemble-atomicity: make assemble failed to rebuild stale output\n"]
            else:
                last_bak = sh.path_join(d, "last-module")
                if (not (al_truthy(sys_rename(last, last_bak)) and al_truthy(sys_mkdir(last)))):
                    return [1, "", "assemble-atomicity: failed to replace last module with directory\n"]
                else:
                    r3 = xrt_as_cmd_res(sh.exec_env(envp, mk_argv, ""))
                    if al_num_eq(al_at(r3, 0), 0):
                        return [1, "", "make assemble unexpectedly succeeded on directory module\n"]
                    elif (not al_truthy(xrt_files_eq_raw(out, expected))):
                        return [1, "", "assemble-atomicity: make assemble clobbered output on error\n"]
                    else:
                        sh.rm_rf(last)
                        sig_sh = ("set -eu; d=\"$1\"; last=\"$2\"; out=\"$3\"; exp=\"$4\"; to_bin=\"$5\"; shift 5; " + "writer=\"\"; cleanup_sig() { [ -z \"$writer\" ] || { kill -TERM \"$writer\" 2>/dev/null || true; wait \"$writer\" 2>/dev/null || true; }; rm -f -- \"$last\"; }; " + "trap 'cleanup_sig' EXIT; trap 'cleanup_sig; trap - EXIT; exit 1' HUP INT TERM; " + "mkfifo \"$last\"; " + "\"$to_bin\" 10s \"$@\" > \"$d/interruption\" 2>&1 & writer=$!; " + "while :; do set -- \"$d/src\"/.xa_compiler_all.*; [ ! -s \"$1\" ] || break; " + "if ! kill -0 \"$writer\" 2>/dev/null; then cat \"$d/interruption\"; exit 1; fi; " + "sleep 0.05 2>/dev/null || sleep 1; done; " + "kill -TERM \"$writer\"; if wait \"$writer\" 2>/dev/null; then exit 1; fi; writer=\"\"; " + "rm -f -- \"$last\"; cmp \"$out\" \"$exp\"")
                        sig_argv = append(["/bin/sh", "-c", sig_sh, "_", d, last, out, expected, to_resolved], mk_argv)
                        r4 = xrt_as_cmd_res(sh.exec_env(envp, sig_argv, ""))
                        sys_rename(last_bak, last)
                        return r4

# Return the final element of a non-empty list, or nil if empty.
# local
def xrt_last_item(xs):
    if (xs is None):
        return None
    elif (tail(xs) is None):
        return head(xs)
    else:
        return xrt_last_item(tail(xs))

# Port of assemble_atomicity_check: test build/alien --assemble atomicity + optional make assemble checks.
# !caps: (!fs !exec)
def xrt_assemble_atomicity_check(repo_root: str, make_cmd, aug_path: str) -> XrtCmdRes:
    d = sh.mktemp_dir("alien-asm")
    if (d is None):
        return [1, "", "assemble-atomicity: failed to create temp dir\n"]
    else:
        src_dir = sh.path_join(d, "src")
        alien_bin = sh.path_join(repo_root, "build/alien")
        out = sh.path_join(d, "src/xa_compiler_all.aln")
        expected = sh.path_join(d, "expected")
        mods = xrt_compiler_modules()
        last_mod = xrt_last_item(mods)
        last = sh.path_join(d, last_mod)
        last_bak = sh.path_join(d, "last-module")
        old_link = sh.path_join(d, "old")
        if (not al_truthy(sys_mkdir(src_dir))):
            sh.rm_rf(d)
            return [1, "", "assemble-atomicity: failed to create src dir\n"]
        else:
            xrt_write_stub_modules(d, mods)
            r0 = xrt_as_cmd_res(sh.exec_cmd([alien_bin, "--assemble", src_dir], ""))
            if (not al_num_eq(al_at(r0, 0), 0)):
                sh.rm_rf(d)
                return r0
            elif (not al_truthy(sh.file_p(out))):
                sh.rm_rf(d)
                return [1, "", "assemble-atomicity: build/alien --assemble produced no output\n"]
            else:
                write_file(expected, read_file(out))
                if (not (al_truthy(sys_rename(last, last_bak)) and al_truthy(sys_mkdir(last)))):
                    sh.rm_rf(d)
                    return [1, "", "assemble-atomicity: failed to stage directory module\n"]
                else:
                    r1 = xrt_as_cmd_res(sh.exec_cmd([alien_bin, "--assemble", src_dir], ""))
                    if al_num_eq(al_at(r1, 0), 0):
                        sh.rm_rf(d)
                        return [1, "", "build/alien --assemble unexpectedly succeeded on directory module\n"]
                    elif (not al_truthy(xrt_files_eq_raw(out, expected))):
                        sh.rm_rf(d)
                        return [1, "", "assemble-atomicity: build/alien --assemble clobbered output on error\n"]
                    else:
                        sh.rm_rf(last)
                        if (not al_truthy(sys_rename(last_bak, last))):
                            sh.rm_rf(d)
                            return [1, "", "assemble-atomicity: failed to restore last module\n"]
                        else:
                            write_file(out, "previous\n")
                            hl_ok = sh.hardlink(out, old_link)
                            r2 = (
                                xrt_as_cmd_res(sh.exec_cmd([alien_bin, "--assemble", src_dir], ""))
                                if al_truthy(hl_ok)
                                else [1, "", "assemble-atomicity: hardlink failed\n"]
                            )
                            if (not al_num_eq(al_at(r2, 0), 0)):
                                sh.rm_rf(d)
                                return r2
                            elif ((not al_truthy(sh.file_p(old_link))) or (not al_equal(read_file(old_link), "previous\n"))):
                                sh.rm_rf(d)
                                return [1, "", "assemble-atomicity: build/alien --assemble overwrote hardlink in place\n"]
                            elif (not al_truthy(xrt_files_eq_raw(out, expected))):
                                sh.rm_rf(d)
                                return [1, "", "assemble-atomicity: hardlink replacement output mismatch\n"]
                            else:
                                mp0 = s.split_ws((make_cmd if stringp(make_cmd) else ""))
                                mp = (["make"] if (mp0 is None) else mp0)
                                mbin = head(mp)
                                mres = xrt_resolve_bin_in_path(mbin, aug_path)
                                tres = xrt_which_in_path("timeout", aug_path)
                                if ((not (mres is None)) and (not (tres is None))):
                                    rm = xrt_assemble_make_checks(repo_root, d, out, expected, last, mp, mres, tres, aug_path)
                                    sh.rm_rf(d)
                                    return rm
                                else:
                                    sk = ((
                                        ("[SKIP] assemble-atomicity (make assemble checks): " + mbin + " not found\n")
                                        if (mres is None)
                                        else ""
                                    ) + (
                                        "[SKIP] assemble-atomicity (make assemble checks): timeout not found\n"
                                        if (tres is None)
                                        else ""
                                    ))
                                    sh.rm_rf(d)
                                    return [0, sk, ""]

# Build argv invoking a ported executable Alien script through build/alien-run.
def xrt_aln_script(repo_root, aln_rel, extra_args):
    return cons(sh.path_join(repo_root, "build/alien-run"), cons(aln_rel, extra_args))

# Build argv invoking one of the kept POSIX shell scripts through /bin/sh.
def xrt_sh_script(sh_rel, extra_args):
    return cons("/bin/sh", cons(sh_rel, extra_args))

# Execute argv inside repo-root with env-pairs, skipping the cd shell wrapper when already in repo-root.
# !caps: !exec
def xrt_exec_in_repo(repo_root: str, need_cd: bool, env_pairs, argv: XrtStrList) -> XrtCmdRes:
    return xrt_as_cmd_res((
        sh.exec_in_dir(repo_root, env_pairs, argv, "")
        if al_truthy(need_cd)
        else sh.exec_env(env_pairs, argv, "")
    ))

# Run bench/verify/run_verify.aln --summary-selftest directly via build/alien-run (zero bash dependency).
# !caps: (!fs-ro !exec)
def xrt_verify_summary_selftest(repo_root: str, need_cd: bool, script_path: str) -> XrtCmdRes:
    aln_abs = sh.path_join(repo_root, "bench/verify/run_verify.aln")
    envp = [cons("PATH", script_path)]
    if (not al_truthy(sh.file_p(aln_abs))):
        return [1, "", "[FAIL] bench/verify/run_verify.aln: file not found\n"]
    else:
        return xrt_exec_in_repo(repo_root, need_cd, envp, xrt_aln_script(repo_root, "bench/verify/run_verify.aln", ["--summary-selftest"]))

# Run bench/verify/run_verify.aln directly via build/alien-run (zero bash dependency; fails closed if missing).
# !caps: (!fs-ro !exec)
def xrt_run_verify_cmd(repo_root: str, need_cd: bool, script_path: str, extra_args: XrtStrList) -> XrtCmdRes:
    aln_abs = sh.path_join(repo_root, "bench/verify/run_verify.aln")
    envp = [cons("PATH", script_path)]
    if (not al_truthy(sh.file_p(aln_abs))):
        return [1, "", "[FAIL] bench/verify/run_verify.aln: file not found\n"]
    else:
        return xrt_exec_in_repo(repo_root, need_cd, envp, xrt_aln_script(repo_root, "bench/verify/run_verify.aln", extra_args))

# Run a raw-socket TCP wire/auth check script for a given target inside a private temp dir ([SKIP] if python3 missing).
# !caps: (!fs-ro !exec)
def xrt_tcp_check(repo_root: str, need_cd: bool, script_path: str, kind: str, be: str) -> XrtCmdRes:
    is_wire = al_equal(kind, "wire")
    label_base = ("tcp-wire-and-mailbox-cap" if al_truthy(is_wire) else "tcp-handshake-negative-auth")
    sh_rel = ("tests/act_tcp_check.sh" if al_truthy(is_wire) else "tests/act_auth_check.sh")
    pfx = ("acttcp" if al_truthy(is_wire) else "actauth")
    if ((not al_equal(be, "aarch64")) and (xrt_which_in_path("python3", script_path) is None)):
        return [0, ("[SKIP] " + label_base + " (" + be + "): python3 not found\n"), ""]
    else:
        td = sh.mktemp_dir(pfx)
        if (td is None):
            return [1, "", (label_base + ": failed to create temp dir\n")]
        else:
            res = xrt_exec_in_repo(repo_root, need_cd, [cons("PATH", script_path), cons("TARGET", be)], xrt_sh_script(sh_rel, [td]))
            sh.rm_rf(td)
            return res

# Run a script inside a private temp dir passed as its final argument, removing the temp dir afterward.
# !caps: (!fs-ro !exec)
def xrt_temp_cmd(repo_root: str, need_cd: bool, pfx: str, argv_prefix: XrtStrList, env_pairs) -> XrtCmdRes:
    td = sh.mktemp_dir(pfx)
    if (td is None):
        return [1, "", (pfx + ": failed to create temp dir\n")]
    else:
        res = xrt_exec_in_repo(repo_root, need_cd, env_pairs, append(argv_prefix, [td]))
        sh.rm_rf(td)
        return res

# Run the ELF showcase after delaying the compiler beyond the old fixed startup wait.
# !caps: (!fs !exec !try)
def xrt_run_remote_jit_elf(repo_root: str, need_cd: bool, script_path: str, bin: str, work: str) -> XrtCmdRes:
    ck = sh.rand_hex(24)
    env = [cons("PATH", script_path), cons("ALIEN_NODE_COOKIE", ck)]
    sleep_bin = sh.sys_which("sleep")
    if (sleep_bin is None):
        r = xrt_exec_in_repo(repo_root, need_cd, env, [bin, "--call", "demo", "--args", "(\"build/alien-compiler\")"])
        return [al_at(r, 0), ("[SKIP] delayed remote JIT startup: sleep not found\n" + al_at(r, 1)), al_at(r, 2)]
    else:
        comp = sh.path_join(work, "remote_jit_delayed_compiler")
        wrapper = ("#!/bin/sh\n" + sleep_bin + " 1 || exit $?\nexec build/alien-compiler \"$@\"\n")
        if al_truthy(sh.write_atomic(comp, wrapper, 448)):
            return xrt_exec_in_repo(repo_root, need_cd, env, [bin, "--call", "demo", "--args", format_sexp([comp])])
        else:
            return [1, "", "remote_jit_tcp: failed to stage delayed compiler\n"]

# Check that a server launch failure reports the child exit and leaves no staged files behind.
# !caps: (!fs-ro !exec)
def xrt_ex_remote_jit_cleanup(repo_root: str, need_cd: bool, script_path: str, bin: str) -> XrtCmdRes:
    td = sh.mktemp_dir("rjitfail")
    if (td is None):
        return [1, "", "remote_jit_tcp cleanup: failed to create temp dir"]
    else:
        env = [
            cons("PATH", script_path),
            cons("TMPDIR", td),
            cons("ALIEN_NODE_BIND", "127.0.0.1"),
            cons("ALIEN_NODE_COOKIE", sh.rand_hex(24))
        ]
        r = xrt_exec_in_repo(repo_root, need_cd, env, [bin, "--call", "demo", "--args", format_sexp([sh.path_join(td, "missing-compiler")])])
        left = sys_readdir(td)
        cleaned = sh.rm_rf(td)
        if (not (al_num_eq(al_at(r, 0), 1) and
            al_truthy(s.contains(al_at(r, 2), "Remote JIT server exited (rc=127):")))):
            return [1, al_at(r, 1), ("remote_jit_tcp cleanup: expected the server's launch failure: " + al_at(r, 2))]
        elif al_truthy(left):
            return [1, "", ("remote_jit_tcp cleanup: staging directory leaked: " + format_sexp(left))]
        elif (cleaned is None):
            return [1, "", "remote_jit_tcp cleanup: failed to remove test temp dir"]
        else:
            return [0, "", ""]

# Compile examples/remote_jit_tcp.aln into the runner's private work directory and run it against a delayed
# build/alien-compiler JIT server, requiring the exact shipped-AST reply.
# !caps: (!fs !exec !try)
def xrt_ex_remote_jit(repo_root: str, need_cd: bool, script_path: str, work: str) -> XrtCmdRes:
    want = "(remote-jit-ok #<pid:1.1> (shipped-ast 2000000000000000000000000000000 4))"
    bin = sh.path_join(work, "ex_remote_jit")
    env0 = [cons("PATH", script_path)]
    r1 = xrt_exec_in_repo(repo_root, need_cd, env0, ["build/alien", "--file", "examples/remote_jit_tcp.aln", "--out-elf", bin])
    if (not al_num_eq(al_at(r1, 0), 0)):
        return r1
    else:
        r2 = xrt_run_remote_jit_elf(repo_root, need_cd, script_path, bin, work)
        out2 = s.rstrip_nl(al_at(r2, 1))
        base_out = xrt_combine_output(al_at(r1, 1), (out2 + "\n"))
        base_err = xrt_combine_output(al_at(r1, 2), al_at(r2, 2))
        if (not al_num_eq(al_at(r2, 0), 0)):
            return [al_at(r2, 0), xrt_combine_output(al_at(r1, 1), al_at(r2, 1)), base_err]
        elif (not al_truthy(s.ends_with(out2, want))):
            return [
                1,
                xrt_combine_output(al_at(r1, 1), ("FAIL: remote_jit_tcp unexpected output: " + out2 + "\n")),
                base_err
            ]
        else:
            r3 = xrt_ex_remote_jit_cleanup(repo_root, need_cd, script_path, bin)
            return [
                al_at(r3, 0),
                xrt_combine_output(base_out, al_at(r3, 1)),
                xrt_combine_output(base_err, al_at(r3, 2))
            ]

# Compile and run the loopback exchange in both a native binary and two evaluator processes.
# !caps: (!fs-ro !exec)
def xrt_ex_tcp_actors(repo_root: str, need_cd: bool, script_path: str, work: str) -> XrtCmdRes:
    bin = sh.path_join(work, "ex_tcp_actors")
    env0 = [cons("PATH", script_path)]
    r1 = xrt_exec_in_repo(repo_root, need_cd, env0, ["build/alien", "--file", "examples/tcp_actors.aln", "--out-elf", bin])
    if (not al_num_eq(al_at(r1, 0), 0)):
        return r1
    else:
        env = cons(cons("ALIEN_NODE_BIND", "127.0.0.1"), cons(cons("ALIEN_NODE_COOKIE", sh.rand_hex(24)), env0))
        r2 = xrt_exec_in_repo(repo_root, need_cd, env, [bin, "--call", "demo"])
        if (not al_num_eq(al_at(r2, 0), 0)):
            return r2
        else:
            r3 = xrt_exec_in_repo(repo_root, need_cd, env, [
                "build/alien-eval",
                "--eval-file",
                "examples/tcp_actors.aln",
                "--call",
                "demo-with-server",
                "--args",
                "((\"build/alien-eval\" \"--eval-file\" \"examples/tcp_actors.aln\"))"
            ])
            want = "(tcp-actors-ok 2000000000000000000000000000000 4)"
            if (not al_num_eq(al_at(r3, 0), 0)):
                return r3
            elif (not (al_equal(s.rstrip_nl(al_at(r2, 1)), want) and al_equal(s.rstrip_nl(al_at(r3, 1)), want))):
                return [
                    1,
                    xrt_combine_output(al_at(r2, 1), al_at(r3, 1)),
                    "TCP actor exchange returned an unexpected result"
                ]
            else:
                return [0, xrt_combine_output(al_at(r1, 1), al_at(r2, 1)), xrt_combine_output(al_at(r1, 2), al_at(r2, 2))]

# Construct a tagged job spec vector #(kind label log-save payload).
def xrt_mk_job(kind: str, label: str, log_save: str, payload) -> XrtJob:
    return [kind, label, log_save, payload]

# Construct a plain external command job spec #(cmd label log-save #(argv env-pairs cwd timeout-secs)).
def xrt_cmd_job(label: str, log_save: str, argv: XrtStrList, env_pairs, cwd, timeout_secs) -> XrtJob:
    return xrt_mk_job(sym("cmd"), label, log_save, [argv, env_pairs, cwd, timeout_secs])

# Return the first n elements of xs in order.
# local
def xrt_take_n(xs, n: int, acc):
    if ((xs is None) or (n <= 0)):
        return reverse(acc)
    else:
        return xrt_take_n(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))

# Drop the first n elements of xs and return the remaining tail.
# local
def xrt_drop_n(xs, n: int):
    if ((xs is None) or (n <= 0)):
        return xs
    else:
        return xrt_drop_n(tail(xs), al_wrap((n - 1)))

# Run build/alien-fmt --check in bounded argv batches so large shard counts never overflow sys-exec argv limits.
# local
# !caps: !exec
def xrt_fmt_check_batched(files, envp, dir, out_acc: str, err_acc: str, rc_acc: int) -> XrtCmdRes:
    if (files is None):
        return [rc_acc, out_acc, err_acc]
    else:
        batch = xrt_take_n(files, 100, None)
        rest = xrt_drop_n(files, 100)
        argv = cons("build/alien-fmt", cons("--check", batch))
        r = xrt_as_cmd_res((sh.exec_env(envp, argv, "") if (dir is None) else sh.exec_in_dir(dir, envp, argv, "")))
        rc2 = (al_at(r, 0) if (not al_num_eq(al_at(r, 0), 0)) else rc_acc)
        return xrt_fmt_check_batched(rest, envp, dir, xrt_combine_output(out_acc, al_at(r, 1)), xrt_combine_output(err_acc, al_at(r, 2)), rc2)

# Execute one tagged job; the caller owns the outer error boundary for reporting unhandled failures.
# !caps: (!io !fs !exec !try)
def xrt_exec_job(job: XrtJob) -> XrtJobRes:
    kind = al_at(job, 0)
    pay = al_at(job, 3)
    t0 = sys_time_ns()
    res = ((
        lambda argv, envp, dir, tsecs:
            xrt_as_cmd_res((sh.exec_env(envp, argv, "") if ((dir is None) and (tsecs is None)) else (sh.exec_timeout(tsecs, envp, argv, "") if (dir is None) else (sh.exec_in_dir(dir, envp, argv, "") if (tsecs is None) else (
                lambda sh_argv:
                    sh.exec_timeout(tsecs, envp, sh_argv, "")
            )(cons(
                    "/bin/sh",
                    cons(
                        "-c",
                        cons(
                            "CDPATH=; d=\"$1\"; case \"$d\" in -) d=\"./-\";; esac; cd -- \"$d\" && shift && exec -- \"$@\"",
                            cons("_", cons(dir, argv))
                        )
                    )
                ))))))
    )(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3)) if al_eq(kind, sym("cmd")) else (xrt_temp_cmd(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3), al_at(pay, 4)) if al_eq(kind, sym("temp-cmd")) else (xrt_dup_defs_check(pay) if al_eq(kind, sym("dup-defs")) else (xrt_stage0_map_check(pay) if al_eq(kind, sym("stage0-map")) else (xrt_stage0_vm_selftest(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2)) if al_eq(kind, sym("stage0-vm")) else (xrt_assemble_atomicity_check(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2)) if al_eq(kind, sym("assemble-atomicity")) else (xrt_fmt_check_batched(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), "", "", 0) if al_eq(kind, sym("fmt-check")) else (xrt_verify_summary_selftest(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2)) if al_eq(kind, sym("verify-selftest")) else (xrt_run_verify_cmd(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3)) if al_eq(kind, sym("verify-cmd")) else (xrt_tcp_check(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3), al_at(pay, 4)) if al_eq(kind, sym("tcp-check")) else (xrt_ex_remote_jit(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3)) if al_eq(kind, sym("ex-remote-jit")) else (xrt_ex_tcp_actors(al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3)) if al_eq(kind, sym("ex-tcp-actors")) else [1, "", ("alien-runner: unknown job kind: " + str(kind))]))))))))))))
    t1 = sys_time_ns()
    ms = (al_div((t1 - t0), 1000000) if (t1 > t0) else 0)
    return [al_at(res, 0), al_at(res, 1), al_at(res, 2), ms]

# Execute one job spec guarded by a single-depth xa-try boundary, returning #(rc out err elapsed-ms).
# !caps: (!io !fs !exec !try)
def xrt_exec_job_safe(job: XrtJob) -> XrtJobRes:
    t0 = sys_time_ns()
    tr = xa_try((lambda : xrt_exec_job(job)))
    if al_eq(al_at(tr, 0), sym("ok")):
        return al_at(tr, 1)
    else:
        t1 = sys_time_ns()
        ms = (al_div((t1 - t0), 1000000) if (t1 > t0) else 0)
        return [1, "", ("alien-runner: unhandled step error: " + str(al_at(tr, 1)) + "\n"), ms]

# Run one job serially and record its output and verdict in runner state (no duration suffix on serial runs).
# !caps: (!io !fs !exec !try)
def xrt_run_serial_step(st: XrtState, job: XrtJob) -> XrtState:
    res = xrt_exec_job_safe(job)
    comb = xrt_combine_output(al_at(res, 1), al_at(res, 2))
    return xrt_record_step(st, al_at(job, 1), comb, al_at(res, 0), "", al_at(job, 2))

# Run a list of jobs serially in order, threading runner state.
# !caps: (!io !fs !exec !try)
def xrt_run_serial_list(st: XrtState, jobs: list[XrtJob]) -> XrtState:
    if (jobs is None):
        return st
    else:
        return xrt_run_serial_list(xrt_run_serial_step(st, head(jobs)), tail(jobs))

# Test whether every job in jobs has kind 'cmd so the wave can delegate directly to exp.sh/run-parallel.
def xrt_all_cmd_jobs_p(jobs: list[XrtJob]) -> bool:
    if (jobs is None):
        return True
    elif al_eq(al_at(head(jobs), 0), sym("cmd")):
        return xrt_all_cmd_jobs_p(tail(jobs))
    else:
        return None

# Convert a list of 'cmd jobs into exp.sh/run-parallel 5-element spec vectors #(id argv env-pairs cwd timeout-secs).
def xrt_jobs_to_sh_specs(jobs: list[XrtJob], acc):
    if (jobs is None):
        return reverse(acc)
    else:
        j = head(jobs)
        pay = al_at(j, 3)
        return xrt_jobs_to_sh_specs(tail(jobs), cons([al_at(j, 1), al_at(pay, 0), al_at(pay, 1), al_at(pay, 2), al_at(pay, 3)], acc))

# Replay ordered subprocess results; missing or mismatched records must never turn into a passing wave.
# !caps: (!io !fs !try)
def xrt_record_sh_results(st: XrtState, jobs: list[XrtJob], results) -> XrtState:
    if (jobs is None):
        if (results is None):
            return st
        else:
            return xrt_record_step(st, "unexpected extra wave result", "", 1, "", "")
    else:
        j = head(jobs)
        label = al_at(j, 1)
        r = head(results)
        st2 = (xrt_record_step(st, label, "[FAIL] wave job produced no result\n", 1, "", al_at(j, 2)) if (results is None) else (xrt_record_step(st, label, "[FAIL] wave result does not match its job\n", 1, "", al_at(j, 2)) if (not al_equal(al_at(r, 0), label)) else (
            lambda comb, sec_str:
                xrt_record_step(st, label, comb, al_at(r, 1), sec_str, al_at(j, 2))
        )(xrt_combine_output(al_at(r, 2), al_at(r, 3)), (str(al_div(al_at(r, 4), 1000)) + "s"))))
        return xrt_record_sh_results(st2, tail(jobs), tail(results))

# OS-thread worker actor loop executing heterogeneous wave jobs until receiving a nil shutdown sentinel.
# !caps: (!io !fs !exec !actors !try)
def xrt_wave_worker_loop(parent: Pid):
    msg = recv()
    if (msg is None):
        return None
    else:
        idx = al_at(msg, 0)
        job = al_at(msg, 1)
        res = xrt_exec_job_safe(job)
        send(parent, [sym("xrt-done"), self(), idx, res])
        return xrt_wave_worker_loop(parent)

# Tag each job with its 0-based submission index, returning (values total indexed-items).
def xrt_index_jobs(jobs: list[XrtJob], idx: int, acc: list[XrtIdxJob]) -> tuple[int, list[XrtIdxJob]]:
    if (jobs is None):
        return (idx, reverse(acc))
    else:
        return xrt_index_jobs(tail(jobs), al_wrap((idx + 1)), cons([idx, head(jobs)], acc))

# Spawn and monitor nw bounded OS-thread worker actors reporting back to parent.
# !caps: (!io !fs !exec !actors !try)
def xrt_spawn_workers(parent: Pid, nw: int, acc: list[Pid]) -> list[Pid]:
    if (nw <= 0):
        return acc
    else:
        pid = spawn(xrt_wave_worker_loop, [parent])
        monitor(pid)
        return xrt_spawn_workers(parent, al_wrap((nw - 1)), cons(pid, acc))

# Build a HAMT membership set tracking monitored worker PIDs whose DOWN notices have not yet been drained.
def xrt_init_live(pids: list[Pid], acc: XrtPidSet) -> XrtPidSet:
    if (pids is None):
        return acc
    else:
        return xrt_init_live(tail(pids), map_put(acc, head(pids), True))

# Dispatch one initial job to each worker actor and return (values rem-jobs pending active-map).
# !caps: !actors
def xrt_dispatch_init(pids: list[Pid], items: list[XrtIdxJob], pending: int, active: XrtActiveMap) -> tuple[list[XrtIdxJob], int, XrtActiveMap]:
    if ((pids is None) or (items is None)):
        return (items, pending, active)
    else:
        wpid = head(pids)
        item = head(items)
        send(wpid, item)
        return xrt_dispatch_init(tail(pids), tail(items), al_wrap((pending + 1)), map_put(active, wpid, item))

# Synthesize failure results for queued items if every monitored worker crashes unexpectedly.
def xrt_fail_remaining(rem_items: list[XrtIdxJob], reason, results: XrtResMap) -> XrtResMap:
    if (rem_items is None):
        return results
    else:
        item = head(rem_items)
        idx = al_at(item, 0)
        err_res = [1, "", ("[FAIL] wave job wrapper died without reporting a result: " + str(reason) + "\n"), 0]
        return xrt_fail_remaining(tail(rem_items), reason, map_put(results, idx, err_res))

# Coordinator loop collecting OS-thread worker results and monitor DOWN notices while feeding queued jobs.
# !caps: !actors
def xrt_wave_coord_loop(rem_items: list[XrtIdxJob], pending: int, results: XrtResMap, active: XrtActiveMap, live: XrtPidSet) -> tuple[XrtResMap, XrtPidSet]:
    if (pending <= 0):
        return (results, live)
    else:
        ev = (
            lambda __xar_m:
                (
                    (lambda wpid, idx, res: [sym("done"), wpid, idx, res])(__xar_m[1], __xar_m[2], __xar_m[3])
                    if ((isinstance(__xar_m, list) and len(__xar_m) == 4 and al_equal(__xar_m[0], sym("xrt-done")) and True and True and True) and (lambda wpid, idx, res: (wpid in live))(__xar_m[1], __xar_m[2], __xar_m[3]))
                    else (
                        (lambda wpid, reason: [sym("down"), wpid, reason])(head(tail(__xar_m)), head(tail(tail(__xar_m))))
                        if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda wpid, reason: (wpid in live))(head(tail(__xar_m)), head(tail(tail(__xar_m)))))
                        else None
                    )
                )
        )(recv())
        if al_eq(al_at(ev, 0), sym("done")):
            wpid = al_at(ev, 1)
            idx = al_at(ev, 2)
            res = al_at(ev, 3)
            results1 = map_put(results, idx, res)
            active1 = (map_del(active, wpid) if (wpid in active) else active)
            if (rem_items is None):
                send(wpid, None)
                return xrt_wave_coord_loop(None, al_wrap((pending - 1)), results1, active1, live)
            else:
                nxt = head(rem_items)
                send(wpid, nxt)
                return xrt_wave_coord_loop(tail(rem_items), pending, results1, map_put(active1, wpid, nxt), live)
        else:
            wpid = al_at(ev, 1)
            reason = al_at(ev, 2)
            live1 = map_del(live, wpid)
            if (not (wpid in active)):
                return xrt_wave_coord_loop(rem_items, pending, results, active, live1)
            else:
                item = active.get(wpid)
                idx = al_at(item, 0)
                err_res = [1, "", ("[FAIL] wave job wrapper died without reporting a result: " + str(reason) + "\n"), 0]
                results1 = map_put(results, idx, err_res)
                active1 = map_del(active, wpid)
                pending1 = al_wrap((pending - 1))
                if ((pending1 <= 0) and pairp(rem_items)):
                    return (xrt_fail_remaining(rem_items, reason, results1), live1)
                else:
                    return xrt_wave_coord_loop(rem_items, pending1, results1, active1, live1)

# Drain remaining worker monitor DOWN notices so none leak into subsequent wave calls.
# !caps: !actors
def xrt_drain_downs(live: XrtPidSet):
    if (al_len(live) <= 0):
        return None
    else:
        wpid = (
            lambda __xar_m:
                (
                    (lambda p: p)(head(tail(__xar_m)))
                    if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: (p in live))(head(tail(__xar_m))))
                    else None
                )
        )(recv())
        return xrt_drain_downs(map_del(live, wpid))

# Replay indexed actor-pool results 0..total-1 in deterministic submission order into runner state.
# !caps: (!io !fs !try)
def xrt_record_actor_results(st: XrtState, jobs: list[XrtJob], idx: int, results: XrtResMap) -> XrtState:
    if (jobs is None):
        return st
    else:
        j = head(jobs)
        raw = (results.get(idx) if (idx in results) else None)
        r = (raw if (not (raw is None)) else [1, "", "[FAIL] wave job produced no result\n", 0])
        comb = xrt_combine_output(al_at(r, 1), al_at(r, 2))
        sec_str = (str(al_div(al_at(r, 3), 1000)) + "s")
        st2 = xrt_record_step(st, al_at(j, 1), comb, al_at(r, 0), sec_str, al_at(j, 2))
        return xrt_record_actor_results(st2, tail(jobs), al_wrap((idx + 1)), results)

# Clamp a wave worker count to 1..64 so high -j values are not artificially capped to 16 on Wave 1.
def xrt_clamp_wave_jobs(n) -> int:
    if (not numberp(n)):
        return 1
    elif (n < 1):
        return 1
    elif (n > 64):
        return 64
    else:
        return n

# Identify known multi-second Wave 1 and example jobs so LPT scheduling dispatches them first to minimize straggler tails.
# local
def xrt_heavy_job_p(label: str) -> bool:
    return (
        al_equal(label, "air-m6-selfhost") or
        (
            al_equal(label, "air-m4b-selftest") or
            (
                al_equal(label, "air-m5b-selftest") or
                (
                    al_equal(label, "alien-fmt --check") or
                    (
                        al_equal(label, "alien-ir-verify --self-test") or
                        (
                            al_equal(label, "cli-flag-handling") or
                            (
                                al_equal(label, "air-m3-selftest") or
                                (
                                    al_equal(label, "air-m4b-jit-selftest") or
                                    (
                                        al_equal(label, "air-m6-features") or
                                        (
                                            al_equal(label, "alien-s-selftest") or
                                            (
                                                al_equal(label, "alien-s-num-selftest") or
                                                (
                                                    al_equal(label, "sync-doc-links --check") or
                                                    (
                                                        al_equal(label, "stage0_vm --self-test") or
                                                        (
                                                            al_equal(label, "alien-opt --self-test") or
                                                            (
                                                                al_equal(label, "alien-render --self-test") or
                                                                (
                                                                    al_equal(label, "alien-verify --self-test") or
                                                                    (
                                                                        al_equal(label, "example: remote_jit_tcp.aln") or
                                                                        (al_equal(label, "example: macros_demo.aln") or al_equal(label, "example: tcp_actors.aln"))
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

# Partition indexed wave items into heavy-first LPT dispatch order while keeping original 0-based indices for deterministic replay.
# local
def xrt_prioritize_items(items: list[XrtIdxJob], heavy: list[XrtIdxJob], light: list[XrtIdxJob]) -> list[XrtIdxJob]:
    if (items is None):
        return append(reverse(heavy), reverse(light))
    else:
        it = head(items)
        lbl = al_at(al_at(it, 1), 1)
        if al_truthy(xrt_heavy_job_p(lbl)):
            return xrt_prioritize_items(tail(items), cons(it, heavy), light)
        else:
            return xrt_prioritize_items(tail(items), heavy, cons(it, light))

# Execute a wave of jobs using the monitored OS-thread actor pool with LPT dispatch and deterministic submission-order replay.
# !caps: (!io !fs !exec !actors !try)
def xrt_run_wave_actors(st: XrtState, max_jobs, jobs: list[XrtJob]) -> XrtState:
    if (jobs is None):
        return st
    else:
        mj = xrt_clamp_wave_jobs(max_jobs)
        total, items = xrt_index_jobs(jobs, 0, None)
        dispatch_items = xrt_prioritize_items(items, None, None)
        nw = (mj if (mj < total) else total)
        pids = xrt_spawn_workers(self(), nw, None)
        live0 = xrt_init_live(pids, {})
        rem, pend, active = xrt_dispatch_init(pids, dispatch_items, 0, {})
        res_map, live_rem = xrt_wave_coord_loop(rem, pend, {}, active, live0)
        _drain = xrt_drain_downs(live_rem)
        return xrt_record_actor_results(st, jobs, 0, res_map)

# Execute a wave of jobs with bounded concurrency (delegating pure-cmd waves to exp.sh/run-parallel).
# !caps: (!io !fs !exec !actors !try)
def xrt_run_wave(st: XrtState, max_jobs, jobs: list[XrtJob]) -> XrtState:
    if (jobs is None):
        return st
    elif al_truthy(xrt_all_cmd_jobs_p(jobs)):
        mj = xrt_cap16((max_jobs if numberp(max_jobs) else 1))
        specs = xrt_jobs_to_sh_specs(jobs, None)
        results = sh.run_parallel(mj, specs)
        return xrt_record_sh_results(st, jobs, results)
    else:
        return xrt_run_wave_actors(st, max_jobs, jobs)

# Collect xa_*.aln files from tool shard subdirectories under tools/ (excluding cli, scripts, bootstrap, ci).
# local
# !caps: !fs-ro
def xrt_tool_shard_files_loop(repo_root, tools_abs, entries, acc):
    if (entries is None):
        return acc
    else:
        e = head(entries)
        if (al_equal(e, ".") or
            al_equal(e, "..") or
            al_truthy(s.starts_with(e, ".")) or
            al_equal(e, "cli") or
            al_equal(e, "scripts") or
            al_equal(e, "bootstrap") or
            al_equal(e, "ci")):
            return xrt_tool_shard_files_loop(repo_root, tools_abs, tail(entries), acc)
        else:
            sub_abs = sh.path_join(tools_abs, e)
            if al_truthy(sh.dir_p(sub_abs)):
                rel_dir = ("tools/" + e)
                return xrt_tool_shard_files_loop(repo_root, tools_abs, tail(entries), append(acc, xrt_list_matching_files(repo_root, rel_dir, "xa_", ".aln", None)))
            else:
                return xrt_tool_shard_files_loop(repo_root, tools_abs, tail(entries), acc)

# Discover all xa_*.aln tool shard files across tools/<subdir>/ (excluding tools/cli/).
# local
# !caps: !fs-ro
def xrt_tool_shard_files(repo_root):
    tools_abs = sh.path_join(repo_root, "tools")
    if (not al_truthy(sh.dir_p(tools_abs))):
        return None
    else:
        return xrt_tool_shard_files_loop(repo_root, tools_abs, s.sort_strings(sys_readdir(tools_abs)), None)

# Static benchmark source paths checked by alien-fmt --check.
# local
def xrt_fmt_check_bench_files():
    return [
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

# Static test source paths checked by alien-fmt --check.
# local
def xrt_fmt_check_test_files():
    return [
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
        ["p12-typefacts", "tests/compiler/p12_typefacts_debug_compat_test.aln", "run", None],
        ["p12-scalar-fp-los", "tests/compiler/p12_scalar_fp_los_test.aln", "run", None],
        ["p12-compile-speed-inliner", "tests/compiler/p12_compile_speed_inliner_test.aln", "run", None],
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

# Collect all source files checked by alien-fmt --check (excluding the generated src/xa_compiler_all.aln).
# !caps: !fs-ro
def xrt_fmt_check_files(repo_root):
    src_fs = xrt_list_matching_files(repo_root, "src", "xa_", ".aln", "xa_compiler_all.aln")
    tool_fs = xrt_list_matching_files(repo_root, "tools", "xa_", ".aln", None)
    tool_shard_fs = xrt_tool_shard_files(repo_root)
    lib_fs = xrt_list_matching_files(repo_root, "lib", "", ".aln", None)
    exp_fs = xrt_list_matching_files(repo_root, "lib/exp", "", ".aln", None)
    ml_fs = xrt_list_matching_files(repo_root, "lib/exp/ml", "", ".aln", None)
    ex_fs = xrt_list_matching_files(repo_root, "examples", "", ".aln", None)
    bench_fs = xrt_fmt_check_bench_files()
    script_fs = xrt_list_matching_files(repo_root, "tools/scripts", "", ".aln", None)
    test_fs = xrt_fmt_check_test_files()
    return append(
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

# Adds the experimental compression gates to the regular test wave.
def xrt_compression_jobs(cfg):
    repo = cfg.get("repo")
    wd = (repo if al_truthy(cfg.get("need-cd")) else None)
    env = [cons("PATH", cfg.get("script-path"))]
    return [
        xrt_cmd_job("exp-zstd-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["zstd"]), env, wd, None),
        xrt_cmd_job("exp-lz4-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["lz4"]), env, wd, None)
    ]

# Adds P10-MT1/P11-MT1 multi-target ML and P12-C3 wasm32 optimization checks.
def xrt_mt_ml_jobs(cfg):
    repo = cfg.get("repo")
    wd = (repo if al_truthy(cfg.get("need-cd")) else None)
    env = [cons("PATH", cfg.get("script-path"))]
    return [
        xrt_cmd_job("p10-mt-apple-android-ml", "", xrt_aln_script(repo, "tests/multi_target/p10_mt_apple_android_ml_test.aln", None), env, wd, 300),
        xrt_cmd_job("p11-mt-gpu-fp16-wasm", "", xrt_aln_script(repo, "tests/multi_target/p11_mt_gpu_fp16_wasm_test.aln", None), env, wd, 300),
        xrt_cmd_job("p12-wasm32-opt-w2", "", xrt_aln_script(repo, "tests/multi_target/p12_wasm32_opt_w2_test.aln", None), env, wd, 120)
    ]

# Build Wave 1 core, actor, TLS, Alien-S, and AIR selftest jobs in deterministic order.
# local
def xrt_wave1_core_jobs(repo, need_cd, wd, self_exe, script_path, env_s, env_m5b):
    return [
        xrt_cmd_job("alien-runner summary-selftest", "", [self_exe, "summary-selftest"], [cons("PATH", script_path), cons("ALIEN_TEST_JOBS", None)], wd, None),
        xrt_mk_job(sym("verify-selftest"), "run_verify --summary-selftest", "", [repo, need_cd, script_path]),
        xrt_mk_job(sym("dup-defs"), "no-duplicate-toplevel-defs", "", repo),
        xrt_cmd_job("cli-flag-handling", "", xrt_aln_script(repo, "tests/t2_cli_flags.aln", None), env_s, wd, None),
        xrt_mk_job(sym("tcp-check"), "tcp-wire-and-mailbox-cap", "", [repo, need_cd, script_path, "wire", "x86-64"]),
        xrt_mk_job(sym("tcp-check"), "tcp-wire-and-mailbox-cap (aarch64)", "", [repo, need_cd, script_path, "wire", "aarch64"]),
        xrt_mk_job(sym("tcp-check"), "tcp-handshake-negative-auth", "", [repo, need_cd, script_path, "auth", "x86-64"]),
        xrt_mk_job(sym("tcp-check"), "tcp-handshake-negative-auth (aarch64)", "", [repo, need_cd, script_path, "auth", "aarch64"]),
        xrt_mk_job(sym("temp-cmd"), "actor-oom-isolation", "", [
            repo,
            need_cd,
            "actoom",
            xrt_aln_script(repo, "tests/act2_oom_check.aln", None),
            [cons("PATH", script_path), cons("TARGET", "x86-64")]
        ]),
        xrt_mk_job(sym("temp-cmd"), "actor-oom-isolation (aarch64)", "", [
            repo,
            need_cd,
            "actoom",
            xrt_aln_script(repo, "tests/act2_oom_check.aln", None),
            [cons("PATH", script_path), cons("TARGET", "aarch64")]
        ]),
        xrt_mk_job(sym("temp-cmd"), "tls-layout-sandbox", "", [repo, need_cd, "tlschk", xrt_aln_script(repo, "tests/rt3_tls_check.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "dwarf-debuginfo (-g)", "", [repo, need_cd, "dwarf", xrt_aln_script(repo, "tests/dwarf_debuginfo_test.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "alien-s-selftest", "", [repo, need_cd, "alien-s", xrt_aln_script(repo, "tests/run_alien_s_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "alien-s-s2-mmio-test", "", [
            repo,
            need_cd,
            "alien-s-mmio",
            xrt_aln_script(repo, "tests/run_alien_s_s2_mmio_test.aln", None),
            env_s
        ]),
        xrt_cmd_job("alien-s-num-selftest", "", xrt_aln_script(repo, "tests/run_alien_s_num_selftest.aln", ["--use-compiler", "build/alien-compiler"]), env_s, wd, None),
        xrt_mk_job(sym("temp-cmd"), "air-selftest", "", [repo, need_cd, "air-st", xrt_aln_script(repo, "tests/run_air_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m1-selftest", "", [repo, need_cd, "air-m1", xrt_aln_script(repo, "tests/run_air_m1_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m2-selftest", "", [repo, need_cd, "air-m2", xrt_aln_script(repo, "tests/run_air_m2_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m3-selftest", "", [repo, need_cd, "air-m3", xrt_aln_script(repo, "tests/run_air_m3_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m4b-selftest", "", [repo, need_cd, "air-m4b", xrt_aln_script(repo, "tests/run_air_m4b_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m4b-jit-selftest", "", [
            repo,
            need_cd,
            "air-m4b-jit",
            xrt_aln_script(repo, "tests/run_air_m4b_jit_selftest.aln", None),
            env_s
        ]),
        xrt_mk_job(sym("temp-cmd"), "air-m5a-selftest", "", [repo, need_cd, "air-m5a", xrt_aln_script(repo, "tests/run_air_m5a_selftest.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m5b-selftest", "", [repo, need_cd, "air-m5b", xrt_aln_script(repo, "tests/run_air_m5b_selftest.aln", None), env_m5b]),
        xrt_mk_job(sym("temp-cmd"), "air-m6-features", "", [repo, need_cd, "air-m6f", xrt_aln_script(repo, "tests/air_m6_features_test.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "air-m6-selfhost", "", [repo, need_cd, "air-m6s", xrt_aln_script(repo, "tests/air_m6_selfhost.aln", None), env_s]),
        xrt_mk_job(sym("temp-cmd"), "p10-autovec-v3", "", [
            repo,
            need_cd,
            "p10-autovec-v3",
            xrt_aln_script(repo, "tests/compiler/p10_autovec_v3_test.aln", None),
            env_s
        ]),
        xrt_mk_job(sym("temp-cmd"), "p10-phi-clo-sroa", "", [
            repo,
            need_cd,
            "p10pcs",
            xrt_aln_script(repo, "tests/compiler/p10_phi_clo_sroa_test.aln", None),
            env_s
        ]),
        xrt_mk_job(sym("temp-cmd"), "p11-ipa-ret-sroa", "", [
            repo,
            need_cd,
            "p11ipa",
            xrt_aln_script(repo, "tests/compiler/p11_ipa_ret_sroa_test.aln", None),
            env_s
        ]),
        xrt_mk_job(sym("temp-cmd"), "p11-autovec-v4-wasm-simd", "", [
            repo,
            need_cd,
            "p11-autovec-v4",
            xrt_aln_script(repo, "tests/compiler/p11_autovec_v4_wasm_simd_test.aln", None),
            env_s
        ]),
        xrt_mk_job(sym("temp-cmd"), "p11-ra-loop-opt", "", [
            repo,
            need_cd,
            "p11rlo",
            xrt_aln_script(repo, "tests/compiler/p11_ra_loop_opt_test.aln", None),
            env_s
        ])
    ]

# Build Wave 1 exp-* jobs (first half) to stay under the 150-LOC function cap.
# local
def xrt_wave1_exp_jobs_a(repo, env_s, wd):
    return [
        xrt_cmd_job("exp-pkg-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["pkg"]), env_s, wd, None),
        xrt_cmd_job("exp-fs-safe-test", "", xrt_aln_script(repo, "tests/run_exp_fs_safe_test.aln", None), env_s, wd, None),
        xrt_cmd_job("exp-script-pure-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["pure"]), env_s, wd, None),
        xrt_cmd_job("exp-script-os-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["os"]), env_s, wd, None),
        xrt_cmd_job("exp-lib-fastpaths-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["fastpaths"]), env_s, wd, None),
        xrt_cmd_job("exp-lsp-e2e-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["lsp"]), env_s, wd, None),
        xrt_cmd_job("exp-prop-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["prop"]), env_s, wd, None),
        xrt_cmd_job("exp-regex-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["regex"]), env_s, wd, None),
        xrt_cmd_job("exp-deflate-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["deflate"]), env_s, wd, None),
        xrt_cmd_job("exp-bzip2-xz-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["bzip2xz"]), env_s, wd, None),
        xrt_cmd_job("exp-crypto-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["crypto"]), env_s, wd, None),
        xrt_cmd_job("exp-webauth-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["webauth"]), env_s, wd, None),
        xrt_cmd_job("exp-wasm-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["wasm"]), env_s, wd, None),
        xrt_cmd_job("exp-archive-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["archive"]), env_s, wd, None),
        xrt_cmd_job("exp-sql-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["sql"]), env_s, wd, None),
        xrt_cmd_job("exp-toml-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["toml"]), env_s, wd, None),
        xrt_cmd_job("exp-graph-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["graph"]), env_s, wd, None),
        xrt_cmd_job("exp-diff-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["diff"]), env_s, wd, None),
        xrt_cmd_job("exp-datetime-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["datetime"]), env_s, wd, None),
        xrt_cmd_job("exp-markdown-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["markdown"]), env_s, wd, None),
        xrt_cmd_job("exp-semver-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["semver"]), env_s, wd, None),
        xrt_cmd_job("exp-http1-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["http1"]), env_s, wd, None),
        xrt_cmd_job("exp-csv-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["csv"]), env_s, wd, None),
        xrt_cmd_job("exp-template-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["template"]), env_s, wd, None),
        xrt_cmd_job("exp-glob-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["glob"]), env_s, wd, None),
        xrt_cmd_job("exp-cbor-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["cbor"]), env_s, wd, None),
        xrt_cmd_job("exp-msgpack-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["msgpack"]), env_s, wd, None),
        xrt_cmd_job("exp-xml-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["xml"]), env_s, wd, None),
        xrt_cmd_job("exp-cidr-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["cidr"]), env_s, wd, None),
        xrt_cmd_job("exp-jsonpath-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["jsonpath"]), env_s, wd, None),
        xrt_cmd_job("exp-yaml-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["yaml"]), env_s, wd, None),
        xrt_cmd_job("exp-uri-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["uri"]), env_s, wd, None),
        xrt_cmd_job("exp-protobuf-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["protobuf"]), env_s, wd, None),
        xrt_cmd_job("exp-dns-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["dns"]), env_s, wd, None),
        xrt_cmd_job("exp-graphql-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["graphql"]), env_s, wd, None),
        xrt_cmd_job("exp-asn1-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["asn1"]), env_s, wd, None),
        xrt_cmd_job("exp-sketch-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["sketch"]), env_s, wd, None),
        xrt_cmd_job("exp-mime-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["mime"]), env_s, wd, None),
        xrt_cmd_job("exp-cron-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["cron"]), env_s, wd, None),
        xrt_cmd_job("exp-unicode-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["unicode"]), env_s, wd, None),
        xrt_cmd_job("exp-thrift-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["thrift"]), env_s, wd, None),
        xrt_cmd_job("exp-snappy-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["snappy"]), env_s, wd, None),
        xrt_cmd_job("exp-parquet-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["parquet"]), env_s, wd, None),
        xrt_cmd_job("exp-image-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["png", "jpeg", "image"]), env_s, wd, None),
        xrt_cmd_job("exp-sqlite-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["sqlite"]), env_s, wd, None),
        xrt_cmd_job("exp-git-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["git"]), env_s, wd, None),
        xrt_cmd_job("exp-flatbuffers-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["flatbuffers"]), env_s, wd, None),
        xrt_cmd_job("exp-cheb-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["cheb"]), env_s, wd, None)
    ]

# Build Wave 1 exp-* jobs (second half) to stay under the 150-LOC function cap.
# local
def xrt_wave1_exp_jobs_b(repo, env_s, wd):
    return [
        xrt_cmd_job("exp-vib-rotor-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["vib_rotor"]), env_s, wd, None),
        xrt_cmd_job("exp-heat-transfer-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["heat_transfer"]), env_s, wd, None),
        xrt_cmd_job("exp-echem-battery-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["echem_battery"]), env_s, wd, None),
        xrt_cmd_job("exp-sph-xpbd-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["sph_xpbd"]), env_s, wd, None),
        xrt_cmd_job("exp-color-cie-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["color_cie"]), env_s, wd, None),
        xrt_cmd_job("exp-plasma-mhd-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["plasma_mhd"]), env_s, wd, None),
        xrt_cmd_job("exp-astro-ephem-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["astro_ephem"]), env_s, wd, None),
        xrt_cmd_job("exp-rf-network-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["rf_network"]), env_s, wd, None),
        xrt_cmd_job("exp-power-grid-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["power_grid"]), env_s, wd, None),
        xrt_cmd_job("exp-sharm-optics-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["sharm_optics"]), env_s, wd, None),
        xrt_cmd_job("exp-mvg-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["mvg"]), env_s, wd, None),
        xrt_cmd_job("exp-mplan-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["mplan"]), env_s, wd, None),
        xrt_cmd_job("exp-manifold-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["manifold"]), env_s, wd, None),
        xrt_cmd_job("exp-bvp-colloc-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["bvp_colloc"]), env_s, wd, None),
        xrt_cmd_job("exp-specfn-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["specfn"]), env_s, wd, None),
        xrt_cmd_job("exp-quad-nd-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["quad_nd"]), env_s, wd, None),
        xrt_cmd_job("exp-interp-rbf-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["interp_rbf"]), env_s, wd, None),
        xrt_cmd_job("exp-tsa-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["tsa"]), env_s, wd, None),
        xrt_cmd_job("exp-sat-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["sat"]), env_s, wd, None),
        xrt_cmd_job("exp-nfilt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["nfilt"]), env_s, wd, None),
        xrt_cmd_job("exp-ssm-kalman-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["ssm"]), env_s, wd, None),
        xrt_cmd_job("exp-sysid-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["sysid"]), env_s, wd, None),
        xrt_cmd_job("exp-ecc-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["ecc"]), env_s, wd, None),
        xrt_cmd_job("exp-geodesy-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["geodesy"]), env_s, wd, None),
        xrt_cmd_job("exp-gopt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["gopt"]), env_s, wd, None),
        xrt_cmd_job("exp-prox-opt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["prox_opt"]), env_s, wd, None),
        xrt_cmd_job("exp-survival-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["survival"]), env_s, wd, None),
        xrt_cmd_job("exp-econ-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["econ"]), env_s, wd, None),
        xrt_cmd_job("exp-milp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["milp"]), env_s, wd, None),
        xrt_cmd_job("exp-dist-copula-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["dist_copula"]), env_s, wd, None),
        xrt_cmd_job("exp-ntheory-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["ntheory"]), env_s, wd, None),
        xrt_cmd_job("exp-stats-trees-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["stats", "trees"]), env_s, wd, None),
        xrt_cmd_job("exp-sig-stats-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["sig_stats"]), env_s, wd, None),
        xrt_cmd_job("exp-graph-analytics-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["graph_comm"]), env_s, wd, None),
        xrt_cmd_job("exp-cfd-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["cfd"]), env_s, wd, None),
        xrt_cmd_job("exp-fvm-euler-aero-vlm-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["fvm_euler", "aero_vlm"]), env_s, wd, None),
        xrt_cmd_job("exp-fdtd-acoust-room-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["fdtd", "acoust_room"]), env_s, wd, None),
        xrt_cmd_job("exp-combopt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["combopt"]), env_s, wd, None),
        xrt_cmd_job("exp-arrow-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["arrow"]), env_s, wd, None),
        xrt_cmd_job("exp-pdf-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["pdf"]), env_s, wd, None),
        xrt_cmd_job("exp-fft-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["fft", "tomo_radon"]), env_s, wd, None),
        xrt_cmd_job("exp-gp-bo-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["gp_bo"]), env_s, wd, None),
        xrt_cmd_job("exp-spectral-pde-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["spectral_pde"]), env_s, wd, None),
        xrt_cmd_job("exp-fmm-levelset-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["fmm_levelset"]), env_s, wd, None),
        xrt_cmd_job("exp-tensor-decomp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["tensor_decomp"]), env_s, wd, None),
        xrt_cmd_job("exp-linalg-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["linalg"]), env_s, wd, None),
        xrt_cmd_job("exp-autodiff-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["autodiff"]), env_s, wd, None),
        xrt_cmd_job("exp-geom3d-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["geom3d"]), env_s, wd, None),
        xrt_cmd_job("exp-delaunay-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["delaunay"]), env_s, wd, None),
        xrt_cmd_job("exp-hull3d-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["hull3d"]), env_s, wd, None),
        xrt_cmd_job("exp-poly2d-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["poly2d"]), env_s, wd, None),
        xrt_cmd_job("exp-struct-frame-seis-ray-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["struct_frame", "seis_ray"]), env_s, wd, None),
        xrt_cmd_job("exp-pcloud-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["pcloud"]), env_s, wd, None),
        xrt_cmd_job("exp-orbital-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["orbital"]), env_s, wd, None),
        xrt_cmd_job("exp-pgm-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["pgm"]), env_s, wd, None),
        xrt_cmd_job("exp-spatial-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["spatial"]), env_s, wd, None),
        xrt_cmd_job("exp-nbody-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["nbody"]), env_s, wd, None),
        xrt_cmd_job("exp-md-thermo-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["md_thermo"]), env_s, wd, None),
        xrt_cmd_job("exp-chem-kinetics-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["chem_kinetics"]), env_s, wd, None),
        xrt_cmd_job("exp-cone-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["cone"]), env_s, wd, None),
        xrt_cmd_job("exp-sdp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["sdp"]), env_s, wd, None),
        xrt_cmd_job("exp-ann-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["ann"]), env_s, wd, None),
        xrt_cmd_job("exp-ddg-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["ddg"]), env_s, wd, None),
        xrt_cmd_job("exp-binfmt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["binfmt"]), env_s, wd, None),
        xrt_cmd_job("exp-bpe-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["bpe"]), env_s, wd, None),
        xrt_cmd_job("exp-audio-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["audio"]), env_s, wd, None),
        xrt_cmd_job("exp-ot-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["ot"]), env_s, wd, None),
        xrt_cmd_job("exp-tsdb-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["tsdb"]), env_s, wd, None),
        xrt_cmd_job("exp-cp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["cp"]), env_s, wd, None),
        xrt_cmd_job("exp-smt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["smt"]), env_s, wd, None),
        xrt_cmd_job("exp-timeseries-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["timeseries"]), env_s, wd, None),
        xrt_cmd_job("exp-search-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["search"]), env_s, wd, None),
        xrt_cmd_job("exp-geo-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["geo"]), env_s, wd, None),
        xrt_cmd_job("exp-xlsx-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["xlsx"]), env_s, wd, None),
        xrt_cmd_job("exp-raster-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["raster"]), env_s, wd, None),
        xrt_cmd_job("exp-physics2d-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["physics2d"]), env_s, wd, None),
        xrt_cmd_job("exp-physics3d-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["physics3d"]), env_s, wd, None),
        xrt_cmd_job("exp-robo-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["robo"]), env_s, wd, None),
        xrt_cmd_job("exp-x509-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["x509"]), env_s, wd, None),
        xrt_cmd_job("exp-gif-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["gif"]), env_s, wd, None),
        xrt_cmd_job("exp-automata-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["automata"]), env_s, wd, None),
        xrt_cmd_job("exp-bio-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["bio"]), env_s, wd, None),
        xrt_cmd_job("exp-raft-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["raft"]), env_s, wd, None),
        xrt_cmd_job("exp-cryptoproto-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["cryptoproto"]), env_s, wd, None),
        xrt_cmd_job("exp-eccqr-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["eccqr"]), env_s, wd, None),
        xrt_cmd_job("exp-ropecrdt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["ropecrdt"]), env_s, wd, None),
        xrt_cmd_job("exp-http2-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["http2"]), env_s, wd, None),
        xrt_cmd_job("exp-peg-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["peg"]), env_s, wd, None),
        xrt_cmd_job("exp-scicomp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["scicomp"]), env_s, wd, None),
        xrt_cmd_job("exp-sparse-direct-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["sparse_direct"]), env_s, wd, None),
        xrt_cmd_job("exp-multigrid-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["multigrid"]), env_s, wd, None),
        xrt_cmd_job("exp-stiff-dae-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["stiff_dae"]), env_s, wd, None),
        xrt_cmd_job("exp-nlp-opt-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["nlp_opt"]), env_s, wd, None),
        xrt_cmd_job("exp-fem-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["fem", "fem2d", "bem_hmatrix"]), env_s, wd, None),
        xrt_cmd_job("exp-raytrace-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["raytrace"]), env_s, wd, None),
        xrt_cmd_job("exp-vision-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["vision"]), env_s, wd, None),
        xrt_cmd_job("exp-pathfind-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["pathfind"]), env_s, wd, None),
        xrt_cmd_job("exp-cas-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["cas"]), env_s, wd, None),
        xrt_cmd_job("exp-cas-groebner-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["cas_groebner"]), env_s, wd, None),
        xrt_cmd_job("exp-dsp-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["dsp"]), env_s, wd, None),
        xrt_cmd_job("exp-spice-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["spice"]), env_s, wd, None),
        xrt_cmd_job("exp-hydro-pipe-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["hydro_pipe"]), env_s, wd, None),
        xrt_cmd_job("exp-prob-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["prob"]), env_s, wd, None),
        xrt_cmd_job("exp-bayes-nuts-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["bayes_nuts"]), env_s, wd, None),
        xrt_cmd_job("exp-quant-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["quant"]), env_s, wd, None),
        xrt_cmd_job("exp-html5-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["html5"]), env_s, wd, None),
        xrt_cmd_job("exp-jsonschema-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["jsonschema"]), env_s, wd, None),
        xrt_cmd_job("exp-datalog-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["datalog"]), env_s, wd, None),
        xrt_cmd_job("exp-slam-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["slam"]), env_s, wd, None),
        xrt_cmd_job("exp-control-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["control"]), env_s, wd, None),
        xrt_cmd_job("exp-wavelet-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["wavelet"]), env_s, wd, None),
        xrt_cmd_job("exp-stoch-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["stoch"]), env_s, wd, None),
        xrt_cmd_job("exp-quantum-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["quantum"]), env_s, wd, None),
        xrt_cmd_job("exp-netflow-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["netflow"]), env_s, wd, None),
        xrt_cmd_job("exp-textidx-test", "", xrt_aln_script(repo, "tests/run_exp_pkg_test.aln", ["textidx"]), env_s, wd, None)
    ]

# Build Wave 1 jobs for the exp-* package, scripting, and library suites in deterministic order.
# local
def xrt_wave1_exp_jobs(repo, env_s, wd):
    return append(xrt_wave1_exp_jobs_a(repo, env_s, wd), xrt_wave1_exp_jobs_b(repo, env_s, wd))

# Build Wave 1 tool self-test, stage0, formatting, and doc-link check jobs in deterministic order.
# local
def xrt_wave1_tool_jobs(cfg, repo, need_cd, wd, aug_path, script_path, env_s, irv_log, fmt_files):
    return [
        xrt_cmd_job("alien-run --self-test", "", ["build/alien-run", "--self-test"], env_s, wd, None),
        xrt_cmd_job("alien-air-eval --self-test", "", ["build/alien-air-eval", "--self-test"], env_s, wd, None),
        xrt_cmd_job("tooling-harness-check", "", xrt_aln_script(repo, "tests/tooling_harness_check.aln", None), env_s, wd, None),
        xrt_mk_job(sym("temp-cmd"), "node-auth-negative", "", [
            repo,
            need_cd,
            "nodeauth",
            xrt_sh_script("tests/node_auth_check.sh", None),
            [cons("PATH", script_path), cons("TARGET", "x86-64")]
        ]),
        xrt_mk_job(sym("temp-cmd"), "node-auth-negative (aarch64)", "", [
            repo,
            need_cd,
            "nodeauth",
            xrt_sh_script("tests/node_auth_check.sh", None),
            [cons("PATH", script_path), cons("TARGET", "aarch64")]
        ]),
        xrt_mk_job(sym("assemble-atomicity"), "assemble-atomicity", "", [repo, cfg.get("make"), aug_path]),
        xrt_mk_job(sym("stage0-map"), "stage0-map-vs-vm", "", repo),
        xrt_mk_job(sym("stage0-vm"), "stage0_vm --self-test", "", [repo, cfg.get("cc"), aug_path]),
        xrt_cmd_job("alien-opt --self-test", "", ["build/alien-opt", "--self-test"], env_s, wd, None),
        xrt_cmd_job("alien-render --self-test", "", ["build/alien-render", "--self-test"], env_s, wd, None),
        xrt_cmd_job("alien --reader-self-test", "", ["build/alien", "--reader-self-test"], env_s, wd, None),
        xrt_cmd_job("alien-ir-verify --self-test", irv_log, ["build/alien-ir-verify", "--self-test"], env_s, wd, None),
        xrt_cmd_job("alien-verify --self-test", "", ["build/alien-verify", "--self-test"], env_s, wd, None),
        xrt_cmd_job("alien-fmt --self-test", "", ["build/alien-fmt", "--self-test"], env_s, wd, None),
        xrt_mk_job(sym("fmt-check"), "alien-fmt --check", "", [fmt_files, env_s, wd]),
        xrt_cmd_job("sync-doc-links --check", "", xrt_aln_script(repo, "tools/scripts/sync-doc-links.aln", ["--check"]), env_s, wd, None),
        xrt_cmd_job("update-bench-docs --check", "", xrt_aln_script(repo, "tools/scripts/update-bench-docs.aln", ["--check"]), env_s, wd, None)
    ]

# Build the complete Wave 1 fast-check job list with exact parity plus Wave 1/2 scripting suites.
# !caps: !fs-ro
def xrt_wave1_jobs(cfg, irv_log):
    repo = cfg.get("repo")
    need_cd = cfg.get("need-cd")
    wd = (repo if al_truthy(need_cd) else None)
    self_exe = cfg.get("self-exe")
    aug_path = cfg.get("aug-path")
    script_path = cfg.get("script-path")
    env_s = [cons("PATH", script_path)]
    env_m5b = [cons("PATH", script_path), cons("FULL_A64_COMPILER", cfg.get("full-a64"))]
    fmt_files = xrt_fmt_check_files(repo)
    return append(
        xrt_wave1_core_jobs(repo, need_cd, wd, self_exe, script_path, env_s, env_m5b),
        append(
            xrt_wave1_exp_jobs(repo, env_s, wd),
            xrt_wave1_tool_jobs(cfg, repo, need_cd, wd, aug_path, script_path, env_s, irv_log, fmt_files)
        )
    )

# Build the Wave 2 heavy suite job list (alien-test, alien-lean, alien-fuzz) with per-suite sub-job counts and a fresh cookie.
# !caps: !fs-ro
def xrt_wave2_jobs(cfg, test_config, test_jobs, lean_jobs, fuzz_jobs, lean_log):
    repo = cfg.get("repo")
    wd = (repo if al_truthy(cfg.get("need-cd")) else None)
    script_path = cfg.get("script-path")
    tj_str = str(xrt_cap16(test_jobs))
    lj_str = str(xrt_cap16(lean_jobs))
    fj_str = str(xrt_cap16(fuzz_jobs))
    env_s = [cons("PATH", script_path)]
    env_test = [
        cons("PATH", script_path),
        cons("XDG_CONFIG_HOME", test_config),
        cons("ALIEN_XAO_KEY_FILE", ""),
        cons("ALIEN_NODE_COOKIE", sh.rand_hex(24))
    ]
    return [
        xrt_cmd_job("alien-test", "", [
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
        xrt_cmd_job("alien-lean --self-test", lean_log, ["build/alien-lean", "--self-test", "--jobs", lj_str], env_s, wd, None),
        xrt_cmd_job("alien-fuzz --self-test --ir-verify", "", ["build/alien-fuzz", "--self-test", "--ir-verify", "--jobs", fj_str], env_s, wd, None)
    ]

# Select native Mach-O tests only on the host for which the compiler and tools are built as Mach-O.
# local
# !caps: !exec
def xrt_darwin_arm64_p() -> bool:
    r = sys_exec(["/usr/bin/uname", "-sm"], "")
    return (al_bool(al_num_eq(head(r), 0)) and al_equal(head(tail(r)), "Darwin arm64\n"))

# Run the native phases plus host-independent source hygiene instead of executing Linux ELF test drivers.
# local
# !caps: (!io !fs !exec !try)
def xrt_darwin_test_body(st: XrtState, cfg) -> XrtState:
    repo = cfg.get("repo")
    wd = (repo if al_truthy(cfg.get("need-cd")) else None)
    envp = [cons("PATH", cfg.get("script-path"))]
    return xrt_run_serial_list(st, [
        xrt_cmd_job("alien-test (native Mach-O phases)", "", ["build/alien-test"], envp, wd, None),
        xrt_mk_job(sym("fmt-check"), "alien-fmt --check", "", [xrt_fmt_check_files(repo), envp, wd]),
        xrt_cmd_job("sync-doc-links --check", "", xrt_aln_script(repo, "tools/scripts/sync-doc-links.aln", ["--check"]), envp, wd, None),
        xrt_cmd_job("update-bench-docs --check", "", xrt_aln_script(repo, "tools/scripts/update-bench-docs.aln", ["--check"]), envp, wd, None)
    ])

# Run Wave 1 and Wave 2 test suites with CPU partitioning (3-way Wave 2 concurrency when jobs >= 6), returning updated runner state.
# !caps: (!io !fs !exec !actors !try)
def xrt_do_linux_test_body(st, cfg, jobs, lean_log, irv_log):
    test_config = sh.mktemp_dir("alien-tcfg")
    if (test_config is None):
        return xrt_record_step(st, "test-config", "failed to create temp XDG_CONFIG_HOME dir\n", 1, "", "")
    else:
        w1 = append(xrt_wave1_jobs(cfg, irv_log), append(xrt_compression_jobs(cfg), xrt_mt_ml_jobs(cfg)))
        st1 = (xrt_run_wave(st, jobs, w1) if (jobs > 1) else xrt_run_serial_list(st, w1))
        st2 = ((
            lambda q:
                (
                    lambda lj:
                        (
                            lambda fj:
                                (
                                    lambda r:
                                        (
                                            lambda tj:
                                                xrt_run_wave(st1, 3, xrt_wave2_jobs(cfg, test_config, tj, lj, fj, lean_log))
                                        )((2 if (r < 2) else r))
                                )((jobs - (lj + fj)))
                        )(lj)
                )((2 if (q < 2) else q))
        )(al_div(jobs, 4)) if (jobs >= 6) else ((
            lambda sj:
                xrt_run_wave(st1, 2, xrt_wave2_jobs(cfg, test_config, sj, sj, sj, lean_log))
        )(al_div(jobs, 2)) if (jobs >= 4) else (xrt_run_wave(st1, 1, xrt_wave2_jobs(cfg, test_config, jobs, jobs, jobs, lean_log)) if (jobs >= 2) else xrt_run_serial_list(st1, xrt_wave2_jobs(cfg, test_config, 1, 1, 1, lean_log)))))
        sh.rm_rf(test_config)
        return st2

# Use the native phase dispatcher on Darwin and retain the full Linux suite elsewhere.
# !caps: (!io !fs !exec !actors !try)
def xrt_do_test_body(st, cfg, jobs, lean_log, irv_log):
    if al_truthy(xrt_darwin_arm64_p()):
        return xrt_darwin_test_body(st, cfg)
    else:
        return xrt_do_linux_test_body(st, cfg, jobs, lean_log, irv_log)

# Build and execute the six showcase jobs inside a caller-owned private run directory, parallelizing when jobs > 1.
# !caps: (!io !fs !exec !actors !try)
def xrt_run_examples_work(st, cfg, work, jobs):
    repo = cfg.get("repo")
    need_cd = cfg.get("need-cd")
    wd = (repo if al_truthy(need_cd) else None)
    script_path = cfg.get("script-path")
    env_s = [cons("PATH", script_path)]
    ex_jobs = [
        xrt_cmd_job("example: hello_pure.aln", "", ["build/alien", "--strict-types", "--file", "examples/hello_pure.aln", "--run", "demo"], env_s, wd, None),
        xrt_cmd_job("example: macros_demo.aln", "", ["build/alien", "--lib-dir", "lib", "--file", "examples/macros_demo.aln", "--run", "demo"], env_s, wd, None),
        xrt_cmd_job("example: traits_demo.aln", "", [
            "build/alien",
            "--strict-types",
            "--caps",
            "none",
            "--file",
            "examples/traits_demo.aln",
            "--run",
            "main"
        ], env_s, wd, None),
        xrt_cmd_job("example: multicore_actors.aln", "", ["build/alien", "--strict-types", "--file", "examples/multicore_actors.aln", "--run", "demo"], env_s, wd, None),
        xrt_mk_job(sym("ex-remote-jit"), "example: remote_jit_tcp.aln", "", [repo, need_cd, script_path, work]),
        xrt_mk_job(sym("ex-tcp-actors"), "example: tcp_actors.aln", "", [repo, need_cd, script_path, work])
    ]
    if (jobs > 1):
        return xrt_run_wave(st, jobs, ex_jobs)
    else:
        return xrt_run_serial_list(st, ex_jobs)

# Clean example binaries on both passing and failing steps, keeping concurrent runs independent.
# !caps: (!io !fs !exec !actors !try)
def xrt_do_examples_body(st, cfg, jobs):
    work = sh.mktemp_dir("alien-examples")
    if (work is None):
        return xrt_record_step(st, "examples workspace", "failed to create temp dir", 1, "", "")
    else:
        out = xrt_run_examples_work(st, cfg, work, jobs)
        if al_truthy(sh.rm_rf(work)):
            return out
        else:
            return xrt_record_step(out, "examples workspace", ("could not clean " + work), 1, "", "")

# Validate that a string is a decimal number matching ^[0-9]+(\.[0-9]+)?$.
def xrt_dec_num_str_p(txt):
    dot = s.index_of(txt, ".")
    if (dot < 0):
        return s.digits_p(txt)
    else:
        return (
            s.digits_p(al_sub(txt, al_wrap((dot + 1)), al_len(txt)))
            if al_truthy(s.digits_p(al_sub(txt, 0, dot)))
            else None
        )

# Match anchored `^SELF-TEST ALL PASSED in [0-9]+(\.[0-9]+)? ms$` in an alien-lean log.
def xrt_lean_all_passed_line_p(ln):
    pfx = "SELF-TEST ALL PASSED in "
    sfx = " ms"
    return (
        (
            (
                lambda start:
                    (
                        lambda end:
                            (xrt_dec_num_str_p(al_sub(ln, start, end)) if (end > start) else None)
                    )(al_wrap((al_len(ln) - al_len(sfx))))
            )(al_len(pfx))
            if al_truthy(s.ends_with(ln, sfx))
            else None
        )
        if al_truthy(s.starts_with(ln, pfx))
        else None
    )

# Scan lines to check whether any line satisfies xrt-lean-all-passed-line-p.
def xrt_any_lean_all_passed_p(lines):
    if (lines is None):
        return None
    elif al_truthy(xrt_lean_all_passed_line_p(head(lines))):
        return True
    else:
        return xrt_any_lean_all_passed_p(tail(lines))

# Verify that a saved alien-lean log represents a complete, skip-free, passing run eligible for reuse in `all`.
# !caps: (!fs-ro !try)
def xrt_lean_log_reusable_p(log_path):
    rc_path = (log_path + ".rc")
    if (not (al_truthy(xrt_plain_reg_file_p(log_path)) and al_truthy(xrt_plain_reg_file_p(rc_path)))):
        return None
    else:
        rc_raw = sh.read_file_or(rc_path, None)
        if ((rc_raw is None) or (not al_equal(s.trim(rc_raw), "0"))):
            return None
        else:
            body = sh.read_file_or(log_path, None)
            return (
                (
                    (
                        al_bool((not al_truthy(s.contains(body, "[SKIP]")))) and
                        (
                            al_bool((not al_truthy(s.contains(body, "[FAIL]")))) and
                            (
                                al_bool((not al_truthy(s.contains(body, "SELF-TEST FAILED")))) and
                                al_bool((not al_truthy(s.contains(body, "SKIPPED CHECKS"))))
                            )
                        )
                    )
                    if al_truthy(xrt_any_lean_all_passed_p(s.split_lines(body)))
                    else None
                )
                if stringp(body)
                else None
            )

# Verify that a saved alien-ir-verify log represents a clean passing run eligible for reuse in `all`.
# !caps: (!fs-ro !try)
def xrt_irv_log_reusable_p(log_path):
    rc_path = (log_path + ".rc")
    if (not (al_truthy(xrt_plain_reg_file_p(log_path)) and al_truthy(xrt_plain_reg_file_p(rc_path)))):
        return None
    else:
        rc_raw = sh.read_file_or(rc_path, None)
        if ((rc_raw is None) or (not al_equal(s.trim(rc_raw), "0"))):
            return None
        else:
            body = sh.read_file_or(log_path, None)
            return (
                stringp(body) and
                (
                    al_bool((not al_truthy(s.contains(body, "IR-VERIFY FAIL")))) and
                    al_bool((not al_truthy(s.contains(body, "[FAIL]"))))
                )
            )

# Run deps preflight unless ALIEN_DEPS_DONE is set, returning 0 on success or 1 on fatal missing binaries.
# !caps: (!io !fs-ro !exec)
def xrt_ensure_deps(cfg):
    if al_truthy(cfg.get("deps-done")):
        return 0
    else:
        return xrt_run_deps(cfg.get("repo"), cfg.get("aug-path"))

# Run the `test` command: deps preflight, Wave 1 + Wave 2 test suites, and summary.
# !caps: (!io !fs !exec !actors !try)
def xrt_cmd_test(cfg, jobs):
    drc = xrt_ensure_deps(cfg)
    if (not al_num_eq(drc, 0)):
        return drc
    else:
        st = xrt_do_test_body(xrt_new_state(None), cfg, jobs, "", "")
        return head(xrt_summary(st))

# Delegate the opt-in web gate without requiring the compiler self-test or proof tools.
# local
# !caps: (!io !fs-ro !exec)
def xrt_cmd_web(cfg, jobs, opts):
    repo = cfg.get("repo")
    runner = sh.path_join(repo, "build/alien-run")
    script = "tests/web/run_web_tests.aln"
    args = append(
        ["--lib-dir", "lib", script, "--jobs", str(xrt_cap16(jobs))],
        (["--fast"] if al_truthy(opts.get("fast")) else None),
        (["--full"] if al_truthy(opts.get("full")) else None)
    )
    if (not (al_truthy(sh.file_p(runner)) and al_truthy(sh.exec_p(runner)))):
        print_err("[FAIL] web: build/alien-run not found or not executable")
        return 1
    else:
        r = xrt_exec_in_repo(repo, cfg.get("need-cd"), [cons("PATH", cfg.get("script-path"))], cons(runner, args))
        xrt_write_stdout(al_at(r, 1))
        xrt_write_stderr(al_at(r, 2))
        return al_at(r, 0)

# Run the `examples` command: deps preflight, all examples (parallel when jobs > 1), and summary.
# !caps: (!io !fs !exec !actors !try)
def xrt_cmd_examples(cfg, jobs):
    drc = xrt_ensure_deps(cfg)
    if (not al_num_eq(drc, 0)):
        return drc
    else:
        st = xrt_do_examples_body(xrt_new_state(None), cfg, jobs)
        return head(xrt_summary(st))

# Run the `verify` command: deps preflight, bench/verify/run_verify, and summary.
# !caps: (!io !fs !exec !try)
def xrt_cmd_verify(cfg):
    drc = xrt_ensure_deps(cfg)
    if (not al_num_eq(drc, 0)):
        return drc
    else:
        job = xrt_mk_job(sym("verify-cmd"), "bench/verify/run_verify", "", [cfg.get("repo"), cfg.get("need-cd"), cfg.get("script-path"), None])
        st = xrt_run_serial_step(xrt_new_state(None), job)
        return head(xrt_summary(st))

# Run the `all` command: deps once, test + examples + verify with verified log reuse, and summary.
# !caps: (!io !fs !exec !actors !try)
def xrt_cmd_all(cfg, jobs):
    drc = xrt_ensure_deps(cfg)
    if (not al_num_eq(drc, 0)):
        return drc
    else:
        vdir = sh.mktemp_dir("alien-vlogs")
        if (vdir is None):
            print_err("FATAL: failed to create verify logs temp dir")
            return 1
        else:
            lean_log = sh.path_join(vdir, "alien_lean_selftest.log")
            irv_log = sh.path_join(vdir, "alien_ir_verify_selftest.log")
            st1 = xrt_do_test_body(xrt_new_state(None), cfg, jobs, lean_log, irv_log)
            st2 = xrt_do_examples_body(st1, cfg, jobs)
            vargs1 = (["--lean-selftest-log", lean_log] if al_truthy(xrt_lean_log_reusable_p(lean_log)) else None)
            vargs2 = (
                append(vargs1, ["--ir-verify-log", irv_log])
                if al_truthy(xrt_irv_log_reusable_p(irv_log))
                else vargs1
            )
            vjob = xrt_mk_job(sym("verify-cmd"), "bench/verify/run_verify", "", [cfg.get("repo"), cfg.get("need-cd"), cfg.get("script-path"), vargs2])
            st3 = xrt_run_serial_step(st2, vjob)
            sh.rm_rf(vdir)
            return head(xrt_summary(st3))

# Run the `fuzz` command: deps preflight, alien-fuzz --self-test --lean-oracle --ir-verify, and summary.
# !caps: (!io !fs !exec !try)
def xrt_cmd_fuzz(cfg, jobs):
    drc = xrt_ensure_deps(cfg)
    if (not al_num_eq(drc, 0)):
        return drc
    else:
        wd = (cfg.get("repo") if al_truthy(cfg.get("need-cd")) else None)
        env_s = [cons("PATH", cfg.get("script-path"))]
        job = xrt_cmd_job("alien-fuzz --self-test --lean-oracle --ir-verify", "", ["build/alien-fuzz", "--self-test", "--lean-oracle", "--ir-verify", "--jobs", str(xrt_cap16(jobs))], env_s, wd, None)
        st = xrt_run_serial_step(xrt_new_state(None), job)
        return head(xrt_summary(st))

# Scan lines to test whether any line equals exact-str.
def xrt_has_exact_line_p(lines, exact_str):
    if (lines is None):
        return None
    elif al_equal(head(lines), exact_str):
        return True
    else:
        return xrt_has_exact_line_p(tail(lines), exact_str)

# Scan lines to test whether any line starts with pfx.
def xrt_has_prefix_line_p(lines, pfx):
    if (lines is None):
        return None
    elif al_truthy(s.starts_with(head(lines), pfx)):
        return True
    else:
        return xrt_has_prefix_line_p(tail(lines), pfx)

# Test whether line matches `[PASS] <label> (<digits>s)`.
def xrt_pass_dur_line_p(ln, label):
    pfx = ("[PASS] " + label + " (")
    return (
        (
            (lambda mid: s.digits_p(mid))(al_sub(ln, al_len(pfx), al_wrap((al_len(ln) - 2))))
            if al_truthy(s.ends_with(ln, "s)"))
            else None
        )
        if al_truthy(s.starts_with(ln, pfx))
        else None
    )

# Scan lines to test whether any line matches `[PASS] <label> (<digits>s)`.
def xrt_has_pass_dur_line_p(lines, label):
    if (lines is None):
        return None
    elif al_truthy(xrt_pass_dur_line_p(head(lines), label)):
        return True
    else:
        return xrt_has_pass_dur_line_p(tail(lines), label)

# Test whether line matches `[FAIL] <label> (rc=<positive-int>)`.
def xrt_fail_pos_rc_line_p(ln, label):
    pfx = ("[FAIL] " + label + " (rc=")
    return (
        (
            (
                lambda mid:
                    (lambda v: al_bool((not (v is None))))(s.parse_pos_int(mid))
            )(al_sub(ln, al_len(pfx), al_wrap((al_len(ln) - 1))))
            if al_truthy(s.ends_with(ln, ")"))
            else None
        )
        if al_truthy(s.starts_with(ln, pfx))
        else None
    )

# Scan lines to test whether any line matches `[FAIL] <label> (rc=<positive-int>)`.
def xrt_has_fail_pos_rc_line_p(lines, label):
    if (lines is None):
        return None
    elif al_truthy(xrt_fail_pos_rc_line_p(head(lines), label)):
        return True
    else:
        return xrt_has_fail_pos_rc_line_p(tail(lines), label)

# Return the 0-based line index of exact-str in lines, or -1 if not found.
def xrt_line_index(lines, exact_str, idx):
    if (lines is None):
        return -1
    elif al_equal(head(lines), exact_str):
        return idx
    else:
        return xrt_line_index(tail(lines), exact_str, al_wrap((idx + 1)))

# Assert condition ok in summary-selftest, printing a [FAIL] line on mismatch and returning updated fail count.
# !caps: !io
def xrt_st_check(ok, desc, fail):
    if al_truthy(ok):
        return fail
    else:
        print(("[FAIL] summary-selftest: " + desc))
        return al_wrap((fail + 1))

# Run all invalid CLI flag tests against self-exe, verifying exit code 2 and zero arithmetic noise.
# !caps: (!io !exec)
def xrt_st_bad_cli_loop(self_exe, cases, fail):
    if (cases is None):
        return fail
    else:
        c = head(cases)
        desc = head(c)
        argv = cons(self_exe, tail(c))
        res = sh.exec_cmd(argv, "")
        rc = al_at(res, 0)
        comb = xrt_combine_output(al_at(res, 1), al_at(res, 2))
        __th_1 = fail
        __th_2 = xrt_st_check(al_bool(al_num_eq(rc, 2)), ("'" + desc + "' must exit 2 (got " + str(rc) + ")"), __th_1)
        __th_3 = xrt_st_check((
            al_bool((not al_truthy(s.contains(comb, "Illegal number")))) and
            al_bool((not al_truthy(s.contains(comb, "integer expression"))))
        ), ("no arithmetic noise for '" + desc + "'"), __th_2)
        return xrt_st_bad_cli_loop(self_exe, tail(cases), __th_3)

# Run summary-selftest Cases 1-3 covering serial clean, skip-aware, and failing step accounting.
# local
# !caps: (!io !fs !exec !try)
def xrt_st_serial_cases(f):
    s1a = xrt_run_serial_step(xrt_new_state(True), xrt_cmd_job("fake-clean", "", ["/bin/sh", "-c", "echo ok"], None, None, None))
    r1 = xrt_summary(s1a)
    l1 = s.split_lines(xrt_captured_text(tail(r1)))
    f0 = xrt_st_check(xrt_has_exact_line_p(l1, "[PASS] fake-clean"), "case1 clean PASS", f)
    f1 = xrt_st_check(xrt_has_exact_line_p(l1, "all steps passed (0 checks skipped)"), "case1 clean headline", f0)
    f2 = xrt_st_check(al_bool(al_num_eq(head(r1), 0)), "case1 clean rc", f1)
    s2a = xrt_run_serial_step(xrt_new_state(True), xrt_cmd_job("fake-ir", "", ["/bin/sh", "-c", "echo \"IR-VERIFY PASS (1 ms): elf_vs_gas=SKIPPED(objdump not found)\""], None, None, None))
    s2b = xrt_run_serial_step(s2a, xrt_cmd_job("fake-skip", "", [
        "/bin/sh",
        "-c",
        "echo \"  [SKIP] a check: node not found\"; echo \"  [SKIP] b check: as not found\""
    ], None, None, None))
    r2 = xrt_summary(s2b)
    l2 = s.split_lines(xrt_captured_text(tail(r2)))
    f3 = xrt_st_check(xrt_has_prefix_line_p(l2, "[PASS-WITH-SKIPS] fake-ir (1 skipped: objdump"), "case2 ir skip not PASS", f2)
    f4 = xrt_st_check(al_bool((not al_truthy(xrt_has_prefix_line_p(l2, "[PASS] fake-ir")))), "case2 ir plain PASS absent", f3)
    f5 = xrt_st_check(xrt_has_prefix_line_p(l2, "[PASS-WITH-SKIPS] fake-skip (2 skipped: as, node"), "case2 count and tools", f4)
    f6 = xrt_st_check(xrt_has_prefix_line_p(l2, "SKIPPED: 3 skipped check(s) in 2 step(s)"), "case2 SKIPPED list", f5)
    f7 = xrt_st_check(xrt_has_prefix_line_p(l2, "PASSED-WITH-SKIPS: "), "case2 final headline", f6)
    f8 = xrt_st_check(al_bool((not al_truthy(xrt_has_prefix_line_p(l2, "all steps passed")))), "case2 no plain all-passed", f7)
    f9 = xrt_st_check(al_bool(al_num_eq(head(r2), 0)), "case2 skip rc must stay 0", f8)
    s3a = xrt_run_serial_step(xrt_new_state(True), xrt_cmd_job("fake-bad", "", ["/bin/sh", "-c", "exit 3"], None, None, None))
    r3 = xrt_summary(s3a)
    l3 = s.split_lines(xrt_captured_text(tail(r3)))
    f10 = xrt_st_check(xrt_has_exact_line_p(l3, "[FAIL] fake-bad (rc=3)"), "case3 fail line", f9)
    return xrt_st_check(al_bool(al_num_eq(head(r3), 1)), "case3 fail rc", f10)

# Run summary-selftest Cases 3b-3e covering dup-defs-check on clean, duplicate, multiline-literal, and unterminated trees.
# local
# !caps: (!io !fs)
def xrt_st_dup_defs_cases(dd_root, dd_tools, dd_src, f):
    _m1 = sh.mkdir_p(dd_tools)
    _m2 = sh.mkdir_p(dd_src)
    _w1 = write_file(sh.path_join(dd_tools, "t.aln"), "(def a (x) 1)\n(defun b () 1)\n")
    _w2 = write_file(sh.path_join(dd_src, "xa_a.aln"), "(def q () 1)\n")
    _w3 = write_file(sh.path_join(dd_src, "xa_b.aln"), "(def r () 2)\n")
    _w4 = write_file(sh.path_join(dd_src, "xa_compiler_all.aln"), "(def q () 1)\n(def r () 2)\n")
    dd1 = xrt_dup_defs_check(dd_root)
    f12 = xrt_st_check(al_bool(al_num_eq(al_at(dd1, 0), 0)), "case3b dup_defs_check rejected a clean tree", f)
    _w5 = write_file(sh.path_join(dd_tools, "t.aln"), "(def a (x) 1)\n(defun b () 1)\n(defmacro a (y) 2)\n")
    dd2 = xrt_dup_defs_check(dd_root)
    f13 = xrt_st_check(al_bool((not al_num_eq(al_at(dd2, 0), 0))), "case3b dup_defs_check missed a def/defmacro repeat in tools/", f12)
    _w6 = write_file(sh.path_join(dd_tools, "t.aln"), "(def (g a) ((x a)) -> a x)\n(defun-local g (x) x)\n")
    dd2b = xrt_dup_defs_check(dd_root)
    f13b = xrt_st_check(al_bool((not al_num_eq(al_at(dd2b, 0), 0))), "case3b dup_defs_check missed generic def / defun-local repeat in tools/", f13)
    _w6b = write_file(sh.path_join(dd_tools, "t.aln"), "(def (g a) ((x a)) -> a x)\n")
    _w7 = write_file(sh.path_join(dd_src, "xa_b.aln"), "(def r () 2)\n(defun q () 2)\n")
    dd3 = xrt_dup_defs_check(dd_root)
    f14a = xrt_st_check(al_bool((not al_num_eq(al_at(dd3, 0), 0))), "case3b dup_defs_check missed a cross-module repeat in src/", f13b)
    _w7b = write_file(sh.path_join(dd_src, "xa_b.aln"), "(def (q a) ((x a)) -> a x)\n")
    dd3b = xrt_dup_defs_check(dd_root)
    f14 = xrt_st_check(al_bool((not al_num_eq(al_at(dd3b, 0), 0))), "case3b dup_defs_check missed a generic cross-module repeat in src/", f14a)
    _w7c = write_file(sh.path_join(dd_src, "xa_b.aln"), "(def r () 2)\n")
    dd_embed = (";; payload whose column-0 lines are string bytes\n" + "(def xa-c-embed () -> str\n" + "  \"(def q () 1)\n" + "(defun r () \\\"x\\\")\n" + "(def s () \\\"(\\\")\")\n" + ";; |bar| in a comment: \"quote\n" + "(def xa-c-sym () '|a\n" + "(def q () 2)|)\n" + "(def xa-c-after () 1)\n")
    _w7d = write_file(sh.path_join(dd_src, "xa_c.aln"), dd_embed)
    dd3c = xrt_dup_defs_check(dd_root)
    f14c = xrt_st_check(al_bool(al_num_eq(al_at(dd3c, 0), 0)), "case3c dup_defs_check counted text inside a multi-line literal", f14)
    _w7e = write_file(sh.path_join(dd_src, "xa_c.aln"), (dd_embed + "(def q () 9)\n"))
    dd3d = xrt_dup_defs_check(dd_root)
    f14d = xrt_st_check((s.contains(al_at(dd3d, 1), "\nq\n") if (not al_num_eq(al_at(dd3d, 0), 0)) else None), "case3d dup_defs_check missed a repeat after a multi-line literal", f14c)
    _w7f = write_file(sh.path_join(dd_src, "xa_c.aln"), "(def xa-c-bad () \"never closed\n(def q () 1)\n")
    dd3e = xrt_dup_defs_check(dd_root)
    f14e = xrt_st_check((
        s.contains(al_at(dd3e, 1), "unterminated string")
        if (not al_num_eq(al_at(dd3e, 0), 0))
        else None
    ), "case3e dup_defs_check accepted a file that ends inside a string literal", f14d)
    _w7g = write_file(sh.path_join(dd_src, "xa_c.aln"), dd_embed)
    return f14e

# Run summary-selftest Cases 4-6b covering parallel wave throttling, ordering, LOG_SAVE_PATH, failures, SIGKILL, and mixed actors.
# local
# !caps: (!io !fs !exec !actors !try)
def xrt_st_wave_cases(tdir, dd_root, dd_src, f):
    p4_log = sh.path_join(tdir, "p4.log")
    s4a = xrt_run_wave(xrt_new_state(True), 2, [
        xrt_cmd_job("fake-p1", "", ["/bin/sh", "-c", "sleep 0.25 2>/dev/null || true; echo ok1"], None, None, None),
        xrt_cmd_job("fake-p2", "", [
            "/bin/sh",
            "-c",
            "sleep 0.1 2>/dev/null || true; echo \"IR-VERIFY PASS (1 ms): elf_vs_gas=SKIPPED(objdump not found)\""
        ], None, None, None),
        xrt_cmd_job("fake-p3", "", [
            "/bin/sh",
            "-c",
            "echo \"  [SKIP] a check: node not found\"; echo \"  [SKIP] b check: as not found\""
        ], None, None, None),
        xrt_cmd_job("fake-p4", p4_log, ["/bin/sh", "-c", "echo saved-line; exit 0"], None, None, None)
    ])
    r4 = xrt_summary(s4a)
    l4 = s.split_lines(xrt_captured_text(tail(r4)))
    i4a = xrt_line_index(l4, ">>> fake-p1", 0)
    i4b = xrt_line_index(l4, ">>> fake-p2", 0)
    i4c = xrt_line_index(l4, ">>> fake-p3", 0)
    i4d = xrt_line_index(l4, ">>> fake-p4", 0)
    f15 = xrt_st_check(xrt_has_pass_dur_line_p(l4, "fake-p1"), "case4 wave clean PASS", f)
    f16 = xrt_st_check(xrt_has_prefix_line_p(l4, "[PASS-WITH-SKIPS] fake-p2 (1 skipped: objdump"), "case4 wave ir skip", f15)
    f17 = xrt_st_check(xrt_has_prefix_line_p(l4, "[PASS-WITH-SKIPS] fake-p3 (2 skipped: as, node"), "case4 wave two skips", f16)
    f18 = xrt_st_check(xrt_has_pass_dur_line_p(l4, "fake-p4"), "case4 wave throttled 4th job", f17)
    f19 = xrt_st_check(xrt_has_prefix_line_p(l4, "SKIPPED: 3 skipped check(s) in 2 step(s)"), "case4 wave SKIPPED list", f18)
    f20 = xrt_st_check(xrt_has_prefix_line_p(l4, "PASSED-WITH-SKIPS: "), "case4 wave final headline", f19)
    f21 = xrt_st_check(al_bool((not al_truthy(xrt_has_prefix_line_p(l4, "all steps passed")))), "case4 wave no plain all-passed", f20)
    f22 = xrt_st_check(al_bool(al_num_eq(head(r4), 0)), "case4 wave skip rc must stay 0", f21)
    f23 = xrt_st_check((
        al_bool((i4a >= 0)) and
        (al_bool((i4b > i4a)) and (al_bool((i4c > i4b)) and al_bool((i4d > i4c))))
    ), "case4 wave ordering broken", f22)
    p4_body = sh.read_file_or(p4_log, None)
    p4_rc = sh.read_file_or((p4_log + ".rc"), None)
    p4_ok = (
        (
            (
                al_equal(s.trim(p4_rc), "0")
                if al_truthy(xrt_has_exact_line_p(s.split_lines(p4_body), "saved-line"))
                else None
            )
            if stringp(p4_rc)
            else None
        )
        if stringp(p4_body)
        else None
    )
    f24 = xrt_st_check(p4_ok, "case4 wave LOG_SAVE_PATH not captured", f23)
    s5a = xrt_run_wave(xrt_new_state(True), 3, [
        xrt_cmd_job("fake-ok1", "", ["/bin/sh", "-c", "sleep 0.2 2>/dev/null || true; echo ok1"], None, None, None),
        xrt_cmd_job("fake-bad2", "", ["/bin/sh", "-c", "sleep 0.05 2>/dev/null || true; echo boom; exit 3"], None, None, None),
        xrt_cmd_job("fake-ok3", "", ["/bin/sh", "-c", "echo ok3"], None, None, None)
    ])
    r5 = xrt_summary(s5a)
    l5 = s.split_lines(xrt_captured_text(tail(r5)))
    i5a = xrt_line_index(l5, ">>> fake-ok1", 0)
    i5b = xrt_line_index(l5, ">>> fake-bad2", 0)
    i5c = xrt_line_index(l5, ">>> fake-ok3", 0)
    f25 = xrt_st_check(xrt_has_pass_dur_line_p(l5, "fake-ok1"), "case5 ok1", f24)
    f26 = xrt_st_check(xrt_has_exact_line_p(l5, "[FAIL] fake-bad2 (rc=3)"), "case5 bad2", f25)
    f27 = xrt_st_check(xrt_has_pass_dur_line_p(l5, "fake-ok3"), "case5 ok3", f26)
    f28 = xrt_st_check(xrt_has_exact_line_p(l5, "FAILED steps:"), "case5 failed headline", f27)
    f29 = xrt_st_check(al_bool(al_num_eq(head(r5), 1)), "case5 wave fail rc must be 1", f28)
    f30 = xrt_st_check((al_bool((i5a >= 0)) and (al_bool((i5b > i5a)) and al_bool((i5c > i5b)))), "case5 wave ordering broken", f29)
    s6a = xrt_run_wave(xrt_new_state(True), 0, [
        xrt_cmd_job("fake-killed", "", ["/bin/sh", "-c", "kill -9 $$"], None, None, None),
        xrt_cmd_job("fake-ok6", "", ["/bin/sh", "-c", "echo ok6"], None, None, None)
    ])
    r6 = xrt_summary(s6a)
    l6 = s.split_lines(xrt_captured_text(tail(r6)))
    f31 = xrt_st_check(xrt_has_fail_pos_rc_line_p(l6, "fake-killed"), "case6 killed FAIL", f30)
    f32 = xrt_st_check(xrt_has_pass_dur_line_p(l6, "fake-ok6"), "case6 ok PASS", f31)
    f33 = xrt_st_check(al_bool(al_num_eq(head(r6), 1)), "case6 SIGKILLed job rc must be 1", f32)
    _w8 = write_file(sh.path_join(dd_src, "xa_b.aln"), "(def r () 2)\n")
    s6b = xrt_run_wave(xrt_new_state(True), 2, [
        xrt_cmd_job("actor-cmd1", "", ["/bin/sh", "-c", "sleep 0.1 2>/dev/null || true; echo a1"], None, None, None),
        xrt_mk_job(sym("dup-defs"), "actor-dup-clean", "", dd_root),
        xrt_cmd_job("actor-cmd2", "", ["/bin/sh", "-c", "echo a2"], None, None, None)
    ])
    r6b = xrt_summary(s6b)
    l6b = s.split_lines(xrt_captured_text(tail(r6b)))
    i6a = xrt_line_index(l6b, ">>> actor-cmd1", 0)
    i6b = xrt_line_index(l6b, ">>> actor-dup-clean", 0)
    i6c = xrt_line_index(l6b, ">>> actor-cmd2", 0)
    return xrt_st_check((
        (
            (al_bool((i6a >= 0)) and (al_bool((i6b > i6a)) and al_bool((i6c > i6b))))
            if al_truthy(xrt_has_pass_dur_line_p(l6b, "actor-dup-clean"))
            else None
        )
        if al_num_eq(head(r6b), 0)
        else None
    ), "case6b heterogeneous actor wave", f33)

# Run summary-selftest Cases 7-8 covering invalid CLI flags, empty ALIEN_TEST_JOBS, cap16, and result-list mismatches.
# local
# !caps: (!io !fs !exec !try)
def xrt_st_cli_and_accounting_cases(self_exe, f):
    bad_cases = [
        cons("-j ''", ["-j", "", "deps"]),
        cons("--jobs ''", ["--jobs", "", "deps"]),
        cons("-j 0", ["-j", "0", "deps"]),
        cons("-j0", ["-j0", "deps"]),
        cons("-j abc", ["-j", "abc", "deps"]),
        cons("-j huge", ["-j", "100000000000000000000", "deps"]),
        cons("--jobs=", ["--jobs=", "deps"]),
        cons("--jobs 10000", ["--jobs", "10000", "deps"]),
        cons("-j missing", ["-j"]),
        cons("--jobs missing", ["--jobs"]),
        cons("--gc-size abc", ["--gc-size", "abc", "deps"]),
        cons("--gc-thresh -1", ["--gc-thresh", "-1", "deps"]),
        cons("--gc-size=65536", ["--gc-size=65536", "deps"])
    ]
    f35 = xrt_st_bad_cli_loop(self_exe, bad_cases, f)
    r7_env = sh.exec_env([cons("ALIEN_TEST_JOBS", "")], [self_exe, "deps"], "")
    f36 = xrt_st_check(al_bool(al_num_eq(al_at(r7_env, 0), 2)), ("case7 empty ALIEN_TEST_JOBS must exit 2 (got " + str(al_at(r7_env, 0)) + ")"), f35)
    f37 = xrt_st_check((
        al_bool(al_num_eq(xrt_cap16(34), 16)) and
        (
            al_bool(al_num_eq(xrt_cap16(3), 3)) and
            (al_bool(al_num_eq(xrt_cap16(0), 1)) and al_bool(al_num_eq(xrt_cap16(-5), 1)))
        )
    ), "case7 cap16 broken", f36)
    probe_jobs = [xrt_cmd_job("expected", "", None, None, None, None)]
    probe_results = [["wrong", 0, "", "", 0]]
    probe_state = xrt_new_state(True)
    return xrt_st_check((
        al_bool(al_num_eq(head(xrt_summary(xrt_record_sh_results(probe_state, probe_jobs, None))), 1)) and
        (
            al_bool(al_num_eq(head(xrt_summary(xrt_record_sh_results(probe_state, probe_jobs, probe_results))), 1)) and
            al_bool(al_num_eq(head(xrt_summary(xrt_record_sh_results(probe_state, None, probe_results))), 1))
        )
    ), "case8 missing, mismatched, or extra results must fail", f37)

# Comprehensive regression test of serial/parallel accounting, dup_defs, SIGKILL, LOG_SAVE_PATH, and CLI exit 2.
# !caps: (!io !fs !exec !actors !try)
def xrt_cmd_summary_selftest(cfg):
    tdir = sh.mktemp_dir("alien-sst")
    if (tdir is None):
        print("[FAIL] summary-selftest: failed to create temp dir")
        return 1
    else:
        self_exe = cfg.get("self-exe")
        dd_root = sh.path_join(tdir, "dd")
        dd_tools = sh.path_join(dd_root, "tools")
        dd_src = sh.path_join(dd_root, "src")
        f1 = xrt_st_serial_cases(0)
        f2 = xrt_st_dup_defs_cases(dd_root, dd_tools, dd_src, f1)
        f3 = xrt_st_wave_cases(tdir, dd_root, dd_src, f2)
        f4 = xrt_st_cli_and_accounting_cases(self_exe, f3)
        sh.rm_rf(tdir)
        if al_num_eq(f4, 0):
            print("[PASS] alien-runner summary-selftest (serial+parallel clean/skip/fail/throttle/SIGKILL/CLI accounting)")
            return 0
        else:
            return 1

# Standalone entrypoint supporting both build/alien-run invocation and native ELF64 compilation.
# !caps: (!io !fs !exec !actors !try)
def xa_cli_main():
    argv = sys_argv()
    prog = ("alien-runner" if (argv is None) else head(argv))
    args = (None if (argv is None) else tail(argv))
    gc_eq_res = xrt_check_raw_gc_eq(args)
    if (not al_truthy(cli.ok_p(gc_eq_res))):
        print_err(tail(gc_eq_res))
        print_err(xrt_usage_text(prog))
        return 2
    else:
        parsed = cli.parse_args(args, xrt_cli_specs())
        if (not al_truthy(cli.ok_p(parsed))):
            print_err(("ERROR: " + tail(parsed)))
            print_err(xrt_usage_text(prog))
            return 2
        else:
            opts = tail(parsed)
            if al_truthy(opts.get("help")):
                print(xrt_usage_text(prog))
                return 0
            else:
                gc_sz_res = xrt_validate_gc_opt("--gc-size", opts.get("gc-size"))
                gc_th_res = xrt_validate_gc_opt("--gc-thresh", opts.get("gc-thresh"))
                if (not al_truthy(cli.ok_p(gc_sz_res))):
                    print_err(tail(gc_sz_res))
                    return 2
                elif (not al_truthy(cli.ok_p(gc_th_res))):
                    print_err(tail(gc_th_res))
                    return 2
                else:
                    pos = opts.get("_pos")
                    if (pairp(pos) and (not (tail(pos) is None))):
                        print_err(("ERROR: unexpected extra argument '" + head(tail(pos)) + "'"))
                        print_err(xrt_usage_text(prog))
                        return 2
                    else:
                        cmd = ("test" if (pos is None) else head(pos))
                        if (not al_truthy(xrt_valid_cmd_p(cmd))):
                            print_err(("ERROR: unknown command '" + cmd + "'"))
                            print_err(xrt_usage_text(prog))
                            return 2
                        else:
                            cfg = xrt_build_config(prog)
                            cli_jobs = opts.get("jobs")
                            jobs_res = (xrt_validate_jobs(cli_jobs) if (not (cli_jobs is None)) else (xrt_validate_jobs(cfg.get("env-jobs")) if al_truthy(cfg.get("has-env-jobs")) else cli.ok(xrt_detect_jobs_with(cfg.get("has-omp-env")))))
                            if (not al_truthy(cli.ok_p(jobs_res))):
                                print_err(tail(jobs_res))
                                return 2
                            else:
                                jobs = tail(jobs_res)
                                if al_equal(cmd, "web"):
                                    return xrt_cmd_web(cfg, jobs, opts)
                                elif (al_truthy(opts.get("fast")) or al_truthy(opts.get("full"))):
                                    print_err("ERROR: --fast and --full are only supported by web")
                                    return 2
                                elif al_equal(cmd, "deps"):
                                    return xrt_run_deps(cfg.get("repo"), cfg.get("aug-path"))
                                elif al_equal(cmd, "summary-selftest"):
                                    return xrt_cmd_summary_selftest(cfg)
                                elif al_equal(cmd, "test"):
                                    return xrt_cmd_test(cfg, jobs)
                                elif al_equal(cmd, "examples"):
                                    return xrt_cmd_examples(cfg, jobs)
                                elif al_equal(cmd, "verify"):
                                    return xrt_cmd_verify(cfg)
                                elif al_equal(cmd, "all"):
                                    return xrt_cmd_all(cfg, jobs)
                                elif al_equal(cmd, "fuzz"):
                                    return xrt_cmd_fuzz(cfg, jobs)
                                else:
                                    print_err(xrt_usage_text(prog))
                                    return 2

