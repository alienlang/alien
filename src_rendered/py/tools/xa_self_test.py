# [Alien pure view (python) | 647 fns, 0 structs | 311 effectful]
# effects: sys-exec=112, spawn=14, io=2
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Discovered pure test-assertion macros (via alien-fmt --discover-macros)
# Invoke a compiled binary's `--call` entrypoint and assert exact trimmed stdout.
# macro
def xat_call_ok(bin, fn, exp, msg):
    return [sym("xat-expect-ok-exact"), [sym("list"), bin, "--call", fn], exp, msg]

# Invoke a command with two leading flags plus `--call` and assert exact trimmed stdout.
# macro
def xat_cmd_call_ok(bin, arg1, arg2, fn, exp, msg):
    return [sym("xat-expect-ok-exact"), [sym("list"), bin, arg1, arg2, "--call", fn], exp, msg]

# Test whether a substring appears anywhere inside a target string.
def xat_contains(hay, needle):
    return al_bool((string_find(hay, needle, 0) >= 0))

# Test whether a string begins with a given prefix.
def xat_startswith(s, pfx):
    return string_eq_at(s, 0, pfx)

# Test whether a string ends with a given suffix.
def xat_endswith(s, sfx):
    ls = al_len(s)
    lf = al_len(sfx)
    if (ls < lf):
        return None
    else:
        return string_eq_at(s, al_wrap((ls - lf)), sfx)

# Classify ASCII whitespace byte codes (space, tab, LF, CR).
def xat_is_ws_cc(cc):
    return (al_bool(al_num_eq(cc, 32)) or (al_bool(al_num_eq(cc, 9)) or (al_bool(al_num_eq(cc, 10)) or al_bool(al_num_eq(cc, 13)))))

# Scan backward past trailing LF/CR bytes to normalize subprocess output.
def xat_rstrip_nl_loop(s, end):
    if (end <= 0):
        return ""
    else:
        cc = al_at(s, al_wrap((end - 1)))
        if (al_num_eq(cc, 10) or al_num_eq(cc, 13)):
            return xat_rstrip_nl_loop(s, al_wrap((end - 1)))
        else:
            return al_sub(s, 0, end)

# Strip trailing newline and carriage-return characters from command output.
def xat_rstrip_nl(s):
    return xat_rstrip_nl_loop(s, al_len(s))

# Advance past leading ASCII whitespace to find the first non-blank byte offset.
def xat_trim_left(s, idx, n):
    if (idx >= n):
        return n
    elif al_truthy(xat_is_ws_cc(al_at(s, idx))):
        return xat_trim_left(s, al_wrap((idx + 1)), n)
    else:
        return idx

# Retreat past trailing ASCII whitespace to find the end of trimmed text.
def xat_trim_right(s, end, lo):
    if (end <= lo):
        return lo
    elif al_truthy(xat_is_ws_cc(al_at(s, al_wrap((end - 1))))):
        return xat_trim_right(s, al_wrap((end - 1)), lo)
    else:
        return end

# Remove leading and trailing ASCII whitespace for exact output comparisons.
def xat_trim(s):
    n = al_len(s)
    lo = xat_trim_left(s, 0, n)
    hi = xat_trim_right(s, n, lo)
    if (lo >= hi):
        return ""
    else:
        return al_sub(s, lo, hi)

# Scan backward for the final `/` separator in a filesystem path.
def xat_last_slash_loop(s, idx):
    if (idx < 0):
        return -1
    elif al_num_eq(al_at(s, idx), 47):
        return idx
    else:
        return xat_last_slash_loop(s, al_wrap((idx - 1)))

# Drop redundant trailing `/` characters from a non-root directory path.
def xat_strip_trailing_slash(s, end):
    if ((end > 1) and al_num_eq(al_at(s, al_wrap((end - 1))), 47)):
        return xat_strip_trailing_slash(s, al_wrap((end - 1)))
    else:
        return end

# Compute a path's parent directory (returning `..` when relative without a slash).
def xat_dirname(path):
    end = xat_strip_trailing_slash(path, al_len(path))
    idx = xat_last_slash_loop(path, al_wrap((end - 1)))
    if (idx < 0):
        return ".."
    elif al_num_eq(idx, 0):
        return "/"
    else:
        return al_sub(path, 0, idx)

# Join a directory prefix and child name with a single `/` separator.
def xat_path_join(dir, name):
    n = al_len(dir)
    if al_num_eq(n, 0):
        return name
    elif al_num_eq(al_at(dir, al_wrap((n - 1))), 47):
        return (dir + name)
    else:
        return (dir + "/" + name)

# Advance past contiguous ASCII decimal digits when parsing telemetry counters.
def xat_scan_digits_end(s, idx, n):
    if (idx >= n):
        return idx
    else:
        cc = al_at(s, idx)
        if ((cc >= 48) and (cc <= 57)):
            return xat_scan_digits_end(s, al_wrap((idx + 1)), n)
        else:
            return idx

# Extract the non-negative decimal integer immediately following a marker (e.g., `GC_COLLECTIONS=`), or -1.
def xat_extract_int_after(s, marker):
    pos = string_find(s, marker, 0)
    if (pos < 0):
        return -1
    else:
        st = al_wrap((pos + al_len(marker)))
        en = xat_scan_digits_end(s, st, al_len(s))
        if (en <= st):
            return -1
        else:
            return al_int(al_sub(s, st, en))

# Scan backward from the end of trimmed text to locate the start of its last line.
def xat_last_line_loop(s, idx):
    if (idx < 0):
        return 0
    elif al_num_eq(al_at(s, idx), 10):
        return al_wrap((idx + 1))
    else:
        return xat_last_line_loop(s, al_wrap((idx - 1)))

# Extract the final non-empty trimmed line of CLI stdout for result assertions.
def xat_last_nonempty_line(s):
    tr = xat_trim(s)
    n = al_len(tr)
    if al_num_eq(n, 0):
        return ""
    else:
        st = xat_last_line_loop(tr, al_wrap((n - 1)))
        return xat_trim(al_sub(tr, st, n))

# Tail-recursive list length counter avoiding stack overflow and improper-list crashes on large form lists.
def xat_list_len_loop(xs, acc):
    if pairp(xs):
        return xat_list_len_loop(tail(xs), al_wrap((acc + 1)))
    else:
        return acc

# Compute proper list length for arity and count checks.
def xat_list_len(xs):
    return xat_list_len_loop(xs, 0)

# Prepend reversed elements onto a tail list in O(n) time.
def xat_rev_prepend(xs, tail_2):
    if (xs is None):
        return tail_2
    else:
        return xat_rev_prepend(tail(xs), cons(head(xs), tail_2))

# Concatenate two lists tail-recursively without deep call stacks.
def xat_append_list(a, b):
    return xat_rev_prepend(reverse(a), b)

# Compute non-negative elapsed milliseconds since a `sys-time-ns` timestamp.
# !caps: !io
def xat_ms_since(t0):
    dt = (sys_time_ns() - t0)
    if (dt < 0):
        return 0
    else:
        return al_div(dt, 1000000)

# Truncate long diagnostic strings so failure messages stay concise.
def xat_trunc(s, maxn):
    if (al_len(s) <= maxn):
        return s
    else:
        return al_sub(s, 0, maxn)

# Generate space-separated `pfx0 pfx1 ...` parameter names for stress tests (e.g., 130-arg calls).
def xat_gen_prefixed_loop(pfx, cur, lim, acc):
    if (cur >= lim):
        return string_join(reverse(acc), " ")
    else:
        return xat_gen_prefixed_loop(pfx, al_wrap((cur + 1)), lim, cons((pfx + str(cur)), acc))

# Generate space-separated integer literals `cur..lim` for generated call sites.
def xat_gen_range_loop(cur, lim, acc):
    if (cur > lim):
        return string_join(reverse(acc), " ")
    else:
        return xat_gen_range_loop(al_wrap((cur + 1)), lim, cons(str(cur), acc))

# Verify every required substring appears in output, returning a diagnostic for the first missing token.
def xat_check_all_tokens(s, toks):
    if (toks is None):
        return None
    elif al_truthy(xat_contains(s, head(toks))):
        return xat_check_all_tokens(s, tail(toks))
    else:
        return ("missing token: " + head(toks))

# Insert a list of string keys into a HAMT map as a membership set.
def xat_map_put_list(m, xs):
    if (xs is None):
        return m
    else:
        return xat_map_put_list(map_put(m, head(xs), True), tail(xs))

# Check whether a filesystem path exists via `sys-stat`.
# !caps: !fs-ro
def xat_stat_exists(path):
    return al_bool((not (sys_stat(path) is None)))

# Probe standard system directories for an executable regular file matching a bare tool name.
# !caps: !fs-ro
def xat_which_loop(name, dirs):
    if (dirs is None):
        return ""
    else:
        p = (head(dirs) + "/" + name)
        st = sys_stat(p)
        if ((not (st is None)) and (not al_truthy(nth(3, st))) and (not al_num_eq((nth(2, st) & 73), 0))):
            return p
        else:
            return xat_which_loop(name, tail(dirs))

# Safely probe `$HOME/.local/bin` for an optional tool only when owned by uid and not group/world-writable.
# !caps: !exec
def xat_which_local(name):
    sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac"
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", name], "")
    if al_num_eq(head(ex), 0):
        return head(tail(ex))
    else:
        return ""

# Resolve an optional host tool's absolute path in system dirs or safe `$HOME/.local/bin`, else `""`.
# !caps: (!fs-ro !exec)
def xat_which(name):
    p = xat_which_loop(name, ["/usr/bin", "/bin", "/usr/local/bin"])
    if al_equal(p, ""):
        return xat_which_local(name)
    else:
        return p

# Recover the active `xa_self_test.*` scratch root from any temporary file path for skip logging.
def xat_td_of(path):
    pos = string_find(path, "xa_self_test.", 0)
    if (pos < 0):
        return ""
    else:
        sl = string_find(path, "/", pos)
        if (sl < 0):
            return path
        else:
            nxt = al_wrap((sl + 1))
            if al_truthy(string_eq_at(path, nxt, "c_")):
                sl2 = string_find(path, "/", nxt)
                if (sl2 < 0):
                    return path
                else:
                    return al_sub(path, 0, sl2)
            else:
                return al_sub(path, 0, sl)

# Print a `[SKIP]` notice for a missing optional tool and record it in `skips.log` so it is never counted as PASS.
# !caps: (!io !fs)
def xat_skip(tool, label, ref_path):
    td = xat_td_of(ref_path)
    print(("  [SKIP] " + label + ": " + tool + " not found"))
    if al_equal(td, ""):
        None
    else:
        lp = (td + "/skips.log")
        old = (read_file(lp) if al_truthy(xat_stat_exists(lp)) else "")
        write_file(lp, (old + tool + "|" + label + "\n"))
    return None

# Read the accumulated `skips.log` entries from a phase's temp directory.
# !caps: !fs
def xat_read_skips(td):
    lp = (td + "/skips.log")
    if al_truthy(xat_stat_exists(lp)):
        return read_file(lp)
    else:
        return ""

# Count newline-delimited entries in a string (used to tally logged skips).
def xat_count_lines_loop(s, idx, n, acc):
    if (idx >= n):
        return acc
    else:
        return xat_count_lines_loop(s, al_wrap((idx + 1)), n, (al_wrap((acc + 1)) if al_num_eq(al_at(s, idx), 10) else acc))

# Locate an executable `lean` binary in safe user install directories or PATH for `--verify` checks.
# !caps: !exec
def xat_lean_path():
    sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac"
    ex = sys_exec(["/bin/sh", "-c", sh_cmd], "")
    return xat_trim(head(tail(ex)))

# Returns t (after printing/logging a [SKIP]) when lean is missing, nil when present.
# !caps: (!io !fs !exec)
def xat_lean_skip(label, ref_path):
    if al_truthy(xat_has_lean_p()):
        return None
    else:
        xat_skip("lean", label, ref_path)
        return True

# Print the resolved path or `MISSING` status for one optional host dependency.
# !caps: (!io !fs-ro !exec)
def xat_preflight_line(name):
    p = xat_which(name)
    return print(("  " + name + ": " + ("MISSING (dependent checks will [SKIP])" if al_equal(p, "") else p)))

# Iterate over the optional host toolchain list and print each preflight line.
# !caps: (!io !fs-ro !exec)
def xat_preflight_loop(names):
    if (names is None):
        return None
    else:
        xat_preflight_line(head(names))
        return xat_preflight_loop(tail(names))

# Run the startup dependency preflight banner reporting which optional host tools are present.
# !caps: (!io !fs-ro !exec)
def xat_preflight():
    print("--- dependency preflight (kernel-only core; these tools are optional) ---")
    xat_preflight_loop(["as", "ld", "objdump", "ldd", "python3", "node", "gcc"])
    lp = xat_lean_path()
    print(("  lean: " + ("MISSING (dependent checks will [SKIP])" if al_equal(lp, "") else lp)))
    return print("--- end preflight ---")

# Execute a subprocess and return `(t stdout stderr)` on rc=0 or `(nil diagnostic stdout)` on failure.
# !caps: !exec
def xat_exec_check(argv, stdin_str, label):
    res = sys_exec(argv, stdin_str)
    rc = head(res)
    out = head(tail(res))
    err = nth(2, res)
    if al_num_eq(rc, 0):
        return (True, out, err)
    else:
        return (None, (label + " exited rc=" + str(rc) + " stdout=" + xat_trunc(out, 200) + " stderr=" + xat_trunc(err, 200)), out)

# Assert via `ldd` (or `[SKIP]` if absent) that an emitted ELF binary is fully static with zero libc links.
# !caps: (!io !fs !exec)
def xat_check_ldd_static(bin, label):
    ldd = xat_which("ldd")
    if al_equal(ldd, ""):
        return xat_skip("ldd", (label + " ldd static check"), bin)
    else:
        res = sys_exec([ldd, bin], "")
        comb = string_downcase((head(tail(res)) + nth(2, res)))
        if al_truthy(xat_contains(comb, "not a dynamic executable")):
            return None
        else:
            return (label + " ldd not static: " + xat_trunc(comb, 200))

# objdump output sanity: a present-but-silent/garbage objdump is a FAILURE, never a pass.
# Instruction lines look like "  401000:\t48 89 e5 \tmov ..."; require >= xat-min-objdump-insns of them.
# Minimum disassembled instruction lines required to reject silent or broken `objdump` stubs.
def xat_min_objdump_insns():
    return 4

# Count `objdump` instruction lines (marked by `:\t`) to confirm real disassembly occurred.
def xat_count_insn_lines_loop(s, pos, acc):
    i = string_find(s, ":\t", pos)
    if (i < 0):
        return acc
    else:
        return xat_count_insn_lines_loop(s, al_wrap((i + 2)), al_wrap((acc + 1)))

# "" when the disassembly looks sane, else the failure reason.
def xat_objdump_verdict(out, label):
    if al_truthy(xat_contains(out, "(bad)")):
        return (label + " objdump found (bad) opcode")
    elif (xat_count_insn_lines_loop(out, 0, 0) < xat_min_objdump_insns()):
        return (label + " objdump produced no usable disassembly (" + str(xat_count_insn_lines_loop(out, 0, 0)) + " instruction lines, expected >= " + str(xat_min_objdump_insns()) + "); tool present but unusable")
    else:
        return ""

# Phase 0 self-check of the verdict logic (stands in for a silent/garbage stub objdump).
def xat_objdump_selfcheck():
    good = "x:\n  401000:\t48 89 e5\tmov %rsp,%rbp\n  401003:\t90\tnop\n  401004:\t90\tnop\n  401005:\tc3\tret\n"
    if al_equal(xat_objdump_verdict("", "stub"), ""):
        return "objdump verdict accepted EMPTY output"
    elif al_equal(xat_objdump_verdict("Disassembly of section .text:\n", "stub"), ""):
        return "objdump verdict accepted header-only output"
    elif al_equal(xat_objdump_verdict((good + "  401006:\t(bad)\n"), "stub"), ""):
        return "objdump verdict accepted (bad) opcode"
    elif (not al_equal(xat_objdump_verdict(good, "stub"), "")):
        return "objdump verdict rejected plausible disassembly"
    else:
        return None

# Honest PASS-line text: "objdump=0 bad" only when objdump actually ran.
# !caps: (!fs-ro !exec)
def xat_objdump_note():
    if al_equal(xat_which("objdump"), ""):
        return "objdump=SKIPPED"
    else:
        return "objdump=0 bad"

# Disassemble a GAS-built binary with `objdump -d` and verify zero `(bad)` opcodes (or `[SKIP]` if missing).
# !caps: (!io !fs !exec)
def xat_check_objdump_gas(bin, label):
    od = xat_which("objdump")
    if al_equal(od, ""):
        return xat_skip("objdump", (label + " objdump -d"), bin)
    else:
        ok, out, err = xat_exec_check([od, "-d", bin], "", (label + " objdump -d"))
        v = xat_objdump_verdict(out, (label + " -d"))
        if (ok is None):
            return out
        elif al_equal(v, ""):
            return None
        else:
            return v

# Disassemble a direct-emitted ELF binary via `objdump` if installed, else log `[SKIP]`.
# !caps: (!io !fs !exec)
def xat_check_objdump_elf(bin, label):
    od = xat_which("objdump")
    if al_equal(od, ""):
        return xat_skip("objdump", (label + " objdump ELF disassembly"), bin)
    else:
        return xat_check_objdump_elf_run(od, bin, label)

# Read `p_filesz` from the ELF header and disassemble its `.text` slice as raw x86-64 Intel code.
# !caps: (!fs-ro !exec)
def xat_check_objdump_elf_run(od, bin, label):
    raw = read_file(bin)
    n = al_len(raw)
    if (n < 176):
        return (label + " ELF too small: " + str(n))
    else:
        p_filesz = bytes_u64_at(raw, 96)
        stop_arg = ("--stop-address=" + str(p_filesz))
        ok, out, err = xat_exec_check([od, "-D", "-b", "binary", "-m", "i386:x86-64", "-M", "intel", "--start-address=176", stop_arg, bin], "", (label + " objdump binary"))
        v = xat_objdump_verdict(out, label)
        if (ok is None):
            return out
        elif al_equal(v, ""):
            return None
        else:
            return v

# Invoke the native Alien compiler to compile a `.aln` source file into a standalone ELF64 binary.
# !caps: !exec
def xat_compile_elf(comp, entry, src_path, out_bin, label):
    ok, out, err = xat_exec_check([comp, "--call", entry, "--aln-file-arg", src_path, "--out-elf", out_bin], "", label)
    if al_truthy(ok):
        return None
    else:
        return out

# Verify every byte of a daemon socket path is >= 0x20 so control characters cannot corrupt shell or RPC framing.
def xat_dm_path_safe_loop(s, i, n):
    if (i >= n):
        return True
    elif (al_at(s, i) < 32):
        return None
    else:
        return xat_dm_path_safe_loop(s, al_wrap((i + 1)), n)

# Check that a socket path is a non-empty string free of ASCII control bytes before launching a compiler daemon.
def xat_dm_path_safe_p(s):
    return ((xat_dm_path_safe_loop(s, 0, al_len(s)) if (al_len(s) > 0) else None) if stringp(s) else None)

# Escape `"` and `\` bytes in a string in linear slices for S-expression daemon RPC requests.
def xat_dm_escape_loop(s, i, n, seg, acc):
    if (i >= n):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        return bytes_concat(reverse(acc2))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 34) or al_num_eq(c, 92)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xat_dm_escape_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(("\\\"" if al_num_eq(c, 34) else "\\\\"), acc2))
        else:
            return xat_dm_escape_loop(s, al_wrap((i + 1)), n, seg, acc)

# Escape quotes and backslashes in a path or argument for transmission over the compiler daemon line protocol.
def xat_dm_escape(s):
    return xat_dm_escape_loop(s, 0, al_len(s), 0, None)

# Resolve a potentially relative path against the daemon's recorded working directory `cwd`.
def xat_dm_abs(p, cwd):
    if ((al_len(p) > 0) and al_num_eq(al_at(p, 0), 47)):
        return p
    else:
        return xat_path_join(cwd, p)

# Send one bounded RPC request over a Unix domain socket and read back a single response line within `timeout-ms`.
# !caps: !net
def xat_dm_rpc(sock, req, timeout_ms):
    fd = unix_connect(sock)
    if (fd is None):
        return None
    else:
        wok = unix_write_bounded(fd, req, 5000)
        line = (unix_read_line_bounded(fd, 65535, timeout_ms) if al_truthy(wok) else None)
        _cl = unix_close(fd)
        return line

# Gracefully terminate a compiler daemon process (`SIGTERM`, wait up to 500ms, then `SIGKILL`) and unlink its socket and PID files.
# !caps: (!fs !exec)
def xat_dm_kill_pid(pid, sock, pidf):
    if (stringp(pid) and (al_len(pid) > 0)):
        sys_exec(["/bin/sh", "-c", "kill -TERM \"$1\" 2>/dev/null || true; i=0; while kill -0 \"$1\" 2>/dev/null && [ \"$i\" -lt 25 ]; do sleep 0.02; i=$((i+1)); done; kill -0 \"$1\" 2>/dev/null && kill -KILL \"$1\" 2>/dev/null || true", "_", pid], "")
    if (stringp(sock) and (al_len(sock) > 0) and al_truthy(xat_stat_exists(sock))):
        sys_unlink(sock)
    if (stringp(pidf) and (al_len(pidf) > 0) and al_truthy(xat_stat_exists(pidf))):
        sys_unlink(pidf)
    return None

# Spawn a persistent `xa-unix-daemon-serve` compiler daemon in `td`, wait for its Unix socket, verify `(ping)` -> `PONG`, and return its handle vector.
# !caps: (!fs !net !exec)
def xat_dm_start(comp, td, tag):
    sock = xat_path_join(td, ("dm_" + tag + ".sock"))
    pidf = xat_path_join(td, ("dm_" + tag + ".pid"))
    if ((al_len(sock) > 100) or (not al_truthy(xat_dm_path_safe_p(sock)))):
        return None
    else:
        sh_cmd = "set -eu; c=$(readlink -f -- \"$1\" 2>/dev/null || printf '%s' \"$1\"); fp=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$c\" 2>/dev/null); cwd=$(pwd -P); \"$c\" --call xa-unix-daemon-serve --arg \"$2\" </dev/null >/dev/null 2>&1 & pid=$!; printf '%s\\n' \"$pid\" > \"$3\"; i=0; while [ ! -S \"$2\" ] && [ \"$i\" -lt 200 ]; do kill -0 \"$pid\" 2>/dev/null || { rm -f -- \"$3\"; exit 1; }; sleep 0.01; i=$((i+1)); done; if [ ! -S \"$2\" ]; then kill -TERM \"$pid\" 2>/dev/null || true; sleep 0.05; kill -KILL \"$pid\" 2>/dev/null || true; rm -f -- \"$2\" \"$3\"; exit 1; fi; printf '%s\\n%s\\n%s\\n' \"$pid\" \"$fp\" \"$cwd\""
        ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", comp, sock, pidf], "")
        if (not al_num_eq(head(ex), 0)):
            return None
        else:
            lines = xat_split_lines_loop(head(tail(ex)), 0, al_len(head(tail(ex))), None)
            pid = (xat_trim(nth(0, lines)) if pairp(lines) else "")
            fp = (xat_trim(nth(1, lines)) if (pairp(lines) and pairp(tail(lines))) else "")
            cwd = (xat_trim(nth(2, lines)) if (pairp(lines) and pairp(tail(lines)) and pairp(tail(tail(lines)))) else "")
            if (al_equal(pid, "") or al_equal(fp, "") or al_equal(cwd, "")):
                xat_dm_kill_pid(pid, sock, pidf)
                return None
            else:
                pong = xat_dm_rpc(sock, "(ping)\n", 5000)
                if (stringp(pong) and al_equal(xat_trim(pong), "PONG")):
                    return [sock, pid, fp, cwd, pidf]
                else:
                    xat_dm_kill_pid(pid, sock, pidf)
                    return None

# Shut down a compiler daemon cleanly via `(quit)` and remove its socket/PID files, falling back to `xat-dm-kill-pid` on failure.
# !caps: (!fs !net !exec)
def xat_dm_stop(dm):
    if (dm is None):
        return None
    else:
        sock = al_at(dm, 0)
        pid = al_at(dm, 1)
        pidf = al_at(dm, 4)
        bye = xat_dm_rpc(sock, "(quit)\n", 2000)
        if (stringp(bye) and al_equal(xat_trim(bye), "BYE")):
            if al_truthy(xat_stat_exists(sock)):
                sys_unlink(sock)
            if al_truthy(xat_stat_exists(pidf)):
                sys_unlink(pidf)
            return None
        else:
            return xat_dm_kill_pid(pid, sock, pidf)

# Sweep and kill any orphaned compiler daemon PIDs recorded in `dm_*.pid` files under `td` during suite teardown.
# !caps: !exec
def xat_dm_kill_leftovers(td):
    sys_exec(["/bin/sh", "-c", "pids=''; for f in \"$1\"/dm_*.pid \"$1\"/c_*/dm_*.pid; do [ -f \"$f\" ] || continue; p=$(cat -- \"$f\" 2>/dev/null || true); case \"$p\" in ''|*[!0-9]*) ;; *) kill -TERM \"$p\" 2>/dev/null || true; pids=\"$pids $p\" ;; esac; rm -f -- \"$f\"; done; if [ -n \"$pids\" ]; then i=0; while [ \"$i\" -lt 25 ]; do alive=0; for p in $pids; do kill -0 \"$p\" 2>/dev/null && alive=1; done; [ \"$alive\" = 0 ] && break; sleep 0.02; i=$((i+1)); done; for p in $pids; do kill -0 \"$p\" 2>/dev/null && kill -KILL \"$p\" 2>/dev/null || true; done; fi", "_", td], "")
    return None

# Invoke a standalone cold compiler subprocess (`-O1` packed or `-O2`) to compile `lp` to ELF `bp`, returning `(values ok combined-output)`.
# !caps: !exec
def xat_dm_cold_compile(comp, lp, bp, o2):
    entry = ("xa-compile-to-elf-o2" if al_truthy(o2) else "xa-compile-to-elf-packed")
    r = sys_exec([comp, "--call", entry, "--aln-file-arg", lp, "--out-elf", bp], "")
    return (al_bool(al_num_eq(head(r), 0)), (head(tail(r)) + nth(2, r)))

# Compile via warm daemon if live; returns (values ok msg dm-still-healthy).
# On transport failure / 60s timeout, immediately stops the wedged daemon and returns dm-healthy=nil
# so callers drop it and avoid cascading 60s stalls.
# !caps: (!fs !net !exec)
def xat_dm_compile_ex(dm, comp, lp, bp, o2):
    if (dm is None):
        ok, msg = xat_dm_cold_compile(comp, lp, bp, o2)
        return (ok, msg, None)
    else:
        sock = al_at(dm, 0)
        fp = al_at(dm, 2)
        cwd = al_at(dm, 3)
        alp = xat_dm_abs(lp, cwd)
        abp = xat_dm_abs(bp, cwd)
        if (not (al_truthy(xat_dm_path_safe_p(alp)) and al_truthy(xat_dm_path_safe_p(abp)) and al_truthy(xat_dm_path_safe_p(cwd)))):
            ok, msg = xat_dm_cold_compile(comp, lp, bp, o2)
            return (ok, msg, True)
        else:
            req = ("(compile-v2 \"" + xat_dm_escape(alp) + "\" \"" + xat_dm_escape(abp) + "\" nil nil " + ("nil t" if al_truthy(o2) else "t nil") + " nil nil nil nil \"" + fp + "\" \"" + xat_dm_escape(cwd) + "\")\n")
            reply = xat_dm_rpc(sock, req, 60000)
            if (stringp(reply) and al_truthy(xat_startswith(reply, "OK "))):
                return (True, al_sub(reply, 3, al_len(reply)), True)
            elif (stringp(reply) and al_truthy(xat_startswith(reply, "ERR "))):
                return (None, al_sub(reply, 4, al_len(reply)), True)
            else:
                xat_dm_stop(dm)
                ok, msg = xat_dm_cold_compile(comp, lp, bp, o2)
                return (ok, msg, None)

# Compile `lp` to ELF `bp` through the daemon when available (falling back to cold compile) and return `(values ok message)`.
# !caps: (!fs !net !exec)
def xat_dm_compile(dm, comp, lp, bp, o2):
    ok, msg, _h = xat_dm_compile_ex(dm, comp, lp, bp, o2)
    return (ok, msg)

# Compile `lp` to ELF `bp` and return `nil` on success or a labeled truncated error string on failure.
# !caps: (!fs !net !exec)
def xat_dm_compile_elf(dm, comp, lp, bp, o2, label):
    ok, out = xat_dm_compile(dm, comp, lp, bp, o2)
    if al_truthy(ok):
        return None
    else:
        return (label + " failed: " + xat_trunc(out, 240))

# Assert that compiling `lp` fails with all expected error substrings, re-verifying against a cold compile if daemon error formatting stripped a prefix.
# !caps: (!fs !net !exec)
def xat_dm_expect_fail_tokens(dm, comp, lp, bp, o2, toks, label):
    ok, comb, _h = xat_dm_compile_ex(dm, comp, lp, bp, o2)
    if al_truthy(ok):
        return (label + " expected non-zero rc, got 0 (out=" + xat_trunc(comb, 180) + ")")
    else:
        miss = xat_check_all_tokens(comb, toks)
        if (miss is None):
            return None
        elif (dm is None):
            return (label + " " + miss + " in: " + xat_trunc(comb, 200))
        else:
            ok2, comb2 = xat_dm_cold_compile(comp, lp, bp, o2)
            if al_truthy(ok2):
                return (label + " expected non-zero rc, got 0 (out=" + xat_trunc(comb2, 180) + ")")
            else:
                miss2 = xat_check_all_tokens(comb2, toks)
                if (miss2 is None):
                    return None
                else:
                    return (label + " " + miss2 + " in: " + xat_trunc(comb2, 200))

# Unlink a non-empty file path only if it currently exists on disk.
# !caps: !fs
def xat_safe_unlink(path):
    if (stringp(path) and (al_len(path) > 0) and al_truthy(xat_stat_exists(path))):
        return sys_unlink(path)
    else:
        return None

# Check whether both optional GNU `as` and `ld` tools are installed for GAS-backend parity checks.
# !caps: (!fs-ro !exec)
def xat_gas_available():
    return (al_bool((not al_equal(xat_which("as"), ""))) and al_bool((not al_equal(xat_which("ld"), ""))))

# Compile a `.aln` file via `xa-compile-to-gas`, assemble with `as --64`, and link with `ld`.
# !caps: (!fs-ro !exec)
def xat_compile_gas(comp, src_path, s_path, o_path, gas_bin, label):
    ok1, out1, err1 = xat_exec_check([comp, "--call", "xa-compile-to-gas", "--aln-file-arg", src_path, "--raw", "--out", s_path], "", (label + " emit-gas"))
    if (ok1 is None):
        return out1
    else:
        ok2, out2, err2 = xat_exec_check([xat_which("as"), "--64", s_path, "-o", o_path], "", (label + " as"))
        if (ok2 is None):
            return out2
        else:
            ok3, out3, err3 = xat_exec_check([xat_which("ld"), o_path, "-o", gas_bin], "", (label + " ld"))
            if al_truthy(ok3):
                return None
            else:
                return out3

# Cross-check compiled output against the reference `alien-eval` interpreter when present.
# !caps: (!fs-ro !exec)
def xat_oracle_check(eval_bin, src_path, fn, args_str, got, label):
    if (al_equal(eval_bin, "") or (xat_stat_exists(eval_bin) is None)):
        return None
    else:
        argv = ([eval_bin, "--eval-file", src_path, "--call", fn] if al_equal(args_str, "") else [eval_bin, "--eval-file", src_path, "--call", fn, "--args", args_str])
        res = sys_exec(argv, "")
        rc = head(res)
        out = xat_rstrip_nl(head(tail(res)))
        err = nth(2, res)
        if (not al_num_eq(rc, 0)):
            return (label + " eval-oracle rc=" + str(rc) + " err=" + xat_trunc(err, 200))
        elif al_equal(out, got):
            return None
        else:
            return (label + " eval-oracle mismatch got=" + xat_trunc(got, 160) + " oracle=" + xat_trunc(out, 160))

# Return the first non-nil error string from a list of check outcomes, or nil if all passed.
def xat_first_err(errs):
    if (errs is None):
        return None
    elif (head(errs) is None):
        return xat_first_err(tail(errs))
    else:
        return head(errs)

# Return the canonical 23-module concatenation order for assembling `src/xa_compiler_all.aln`.
def xat_compiler_modules():
    return ["xa_ir_asm", "xa_rt_gc_io", "xa_rt_num", "xa_rt_prims", "xa_rt_actors", "xa_stdlib", "xa_stdlib_embed", "xa_air", "xa_air_lower", "xa_air_rt", "xa_air_rt_w1_num", "xa_air_rt_w1_data", "xa_air_rt_w1_sys", "xa_air_rt_w2_sb", "xa_air_rt_w2_par", "xa_air_rt_x64_tmpl", "xa_air_opt", "xa_air_ra", "xa_be_x64", "xa_be_a64", "xa_comp_analysis", "xa_comp_expr", "xa_comp_mod"]

# Concatenate all compiler module `.aln` sources in order to verify parity with `xa_compiler_all.aln`.
# !caps: !fs-ro
def xat_read_mods_loop(dir, mods, acc):
    if (mods is None):
        joined = string_join(reverse(acc), "\n")
        n = al_len(joined)
        if ((n > 0) and al_num_eq(al_at(joined, al_wrap((n - 1))), 10)):
            return joined
        else:
            return (joined + "\n")
    else:
        p = xat_path_join(dir, (head(mods) + ".aln"))
        return xat_read_mods_loop(dir, tail(mods), cons(read_file(p), acc))

# Names the compiler source may call that bootstrap/stage0_vm.c MUST provide: the cold Stage-0 VM evaluates
# the compiler source, so a name missing from the VM only fails ~minutes into `make bootstrap`.
# build/alien-runner (stage0-map-vs-vm) checks every name in this list is a key of the VM primitives table.
def xat_stage0_vm_names():
    return ["cons", "car", "cdr", "cadr", "cddr", "caar", "cdar", "list", "null", "not", "pairp", "symbolp", "stringp", "numberp", "functionp", "eq", "equal", "append", "reverse", "length", "nth", "elt", "assoc", "member", "+", "-", "*", "/", "mod", "<", ">", "<=", ">=", "=", "string-length", "string-ref", "substring", "string-append", "string-downcase", "char-code", "string-to-symbol", "symbol-to-string", "string-to-number", "number-to-string", "funcall", "apply", "read-file", "write-file", "read-line", "cli-args", "format-sexp", "format-program", "print", "print-err", "error", "vec", "vec-ref", "vec-set", "vec-len", "vecp", "make-map", "map-get", "map-put", "map-has", "map-del", "map-len", "map-keys", "mapp", "fx+", "fx-", "fx*", "fx/", "fxmod", "fx<", "fx>", "fx<=", "fx>=", "fx=", "fxand", "fxor", "fxxor", "fxshl", "fxshr", "char-code-at", "string-eq-at", "string-find", "string-join", "len", "at", "put", "str", "sym", "int", "cat", "sub", "byte", "get", "has", "del", "map", "i64-vec-make", "i64-vec-from-list", "i64-vec-len", "i64-vec-ref", "i64-vec-set", "i64-vec-sum", "i64-vecp", "f64-vec-len", "f64-vec-ref", "f64-vec-add", "f64-vec-mul", "f64-vec-scale", "f64-vec-sum", "f64-vec-axpy", "f64-vec-set", "f64", "f64->int", "f64->str", "f64p", "f64+", "f64-", "f64*", "f64/", "f64sqrt", "f64<", "f64>", "f64=", "mmap-file", "xa-try", "xa-jit-sandbox", "xa-jit-sandbox-stats", "pmap", "pmap-vec", "pfold", "force", "futurep"]

# Natively provided, never evaluated by the Stage-0 VM (daemon / JIT / sockets / fs / binary XAO7); must NOT be in the VM list.
def xat_stage0_native_only_names():
    return ["xa-jit-sandbox-isolated", "xa-write-elf-raw", "bytes-byte", "bytes-u32", "bytes-u64", "bytes-concat", "unix-listen", "unix-accept", "unix-connect", "unix-read-line", "unix-read-line-bounded", "unix-write", "unix-write-bounded", "unix-close", "sys-argv", "sys-stat", "sys-lstat", "sys-readlink", "sys-getcwd", "sys-unlink", "sys-exec", "proc-spawn", "proc-write", "proc-read-line", "proc-wait", "append-file", "write-stdout"]

# Build the combined lookup set of Stage-0 VM primitives and native-only compiler builtins.
def xat_stage0_builtins_map():
    return xat_map_put_list(xat_map_put_list({}, xat_stage0_vm_names()), xat_stage0_native_only_names())

# Build the lookup set of special forms recognized by the Phase 0 static auditor.
def xat_specials_map():
    return xat_map_put_list({}, ["quote", "quasiquote", "unquote", "unquote-splicing", "if", "let", "let*", "and", "or", "cond", "case", "lambda", "progn", "catch-return", "return-val", "values", "mv-let", "bind", "par-let", "future", "->>"])

# Match top-level function definition heads (`defun`, `defun-local`, `def`, `def-`).
def xat_is_defun_head(hd):
    return (al_eq(hd, sym("defun")) or (al_eq(hd, sym("defun-local")) or (al_eq(hd, sym("def")) or al_eq(hd, sym("def-")))))

# Match `struct` / `defstruct` definition heads during arity collection.
def xat_is_struct_head(hd):
    return (al_eq(hd, sym("defstruct")) or al_eq(hd, sym("struct")))

# Match top-level `type` alias declaration heads.
def xat_is_type_head(hd):
    return al_eq(hd, sym("type"))

# Validate that a generic header tail is a proper list of distinct non-reserved symbol type parameters.
def xat_tparams_valid_p(tps, seen):
    if (tps is None):
        return True
    elif (pairp(tps) and (not (head(tps) is None)) and symbolp(head(tps))):
        nm = string_downcase(str(head(tps)))
        if (al_equal(nm, "t") or (nm in seen)):
            return None
        else:
            return xat_tparams_valid_p(tail(tps), map_put(seen, nm, True))
    else:
        return None

# Extract the defined symbol from a plain `name` or generic `(name tp1 ...)` header, or nil if invalid.
def xat_def_hdr_sym(hdr):
    if ((not (hdr is None)) and symbolp(hdr) and (not al_equal(string_downcase(str(hdr)), "t"))):
        return hdr
    elif (pairp(hdr) and (not (head(hdr) is None)) and symbolp(head(hdr)) and (not al_equal(string_downcase(str(head(hdr))), "t")) and pairp(tail(hdr)) and al_truthy(xat_tparams_valid_p(tail(hdr), {}))):
        return head(hdr)
    else:
        return None

# Collect type-parameter names from a generic `(name tp1 ...)` header into a lookup map for struct-field disambiguation.
def xat_hdr_tparams_map_loop(tps, acc):
    if (pairp(tps) is None):
        return acc
    else:
        return xat_hdr_tparams_map_loop(tail(tps), (map_put(acc, string_downcase(str(head(tps))), True) if ((not (head(tps) is None)) and symbolp(head(tps))) else acc))

# Build a lookup map of generic type parameters declared on a struct header, or an empty map for plain headers.
def xat_hdr_tparams_map(hdr):
    if pairp(hdr):
        return xat_hdr_tparams_map_loop(tail(hdr), {})
    else:
        return {}

# Recognize type annotations (builtins, generic params, declared aliases/structs, or compound forms) in struct field specs.
def xat_is_type_spec(t0, tpset, tdecls):
    if pairp(t0):
        return True
    elif symbolp(t0):
        s = string_downcase(str(t0))
        return (al_equal(s, "i64") or (al_equal(s, "int") or (al_equal(s, "fixnum") or (al_equal(s, "f64") or (al_equal(s, "float") or (al_equal(s, "str") or (al_equal(s, "string") or (al_equal(s, "sym") or (al_equal(s, "symbol") or (al_equal(s, "bool") or (al_equal(s, "boolean") or (al_equal(s, "any") or (al_equal(s, "list") or (al_equal(s, "pair") or (al_equal(s, "vec") or (al_equal(s, "vector") or (al_equal(s, "pvec") or (al_equal(s, "!vec") or (al_equal(s, "map") or (al_equal(s, "!map") or (al_equal(s, "slice") or (al_equal(s, "f64-vec") or (al_equal(s, "i64-vec") or (al_equal(s, "f32-vec") or (al_equal(s, "i32-vec") or (al_equal(s, "u8-vec") or (al_equal(s, "pid") or (al_equal(s, "bytes") or (al_equal(s, "fn") or (al_equal(s, "function") or (al_bool((s in tpset)) or al_bool((s in tdecls)))))))))))))))))))))))))))))))))
    else:
        return None

# Normalize both parenthesized and flat `struct`/`defstruct` field declarations into a field list.
def xat_struct_fields(f, tpset, tdecls):
    r2 = tail(tail(f))
    if (r2 is None):
        return None
    elif (tail(r2) is None):
        f0 = head(r2)
        if (f0 is None):
            return None
        elif pairp(f0):
            if (symbolp(head(f0)) and pairp(tail(f0)) and (tail(tail(f0)) is None) and al_truthy(xat_is_type_spec(nth(1, f0), tpset, tdecls))):
                return r2
            else:
                return f0
        else:
            return r2
    else:
        return r2

# Register generated `struct-field` (arity 1) and `struct-with-field` (arity 2) helpers in the arity table.
def xat_add_struct_field_arities(nstr, fields, arities, names):
    if (fields is None):
        return (arities, names)
    else:
        sp = head(fields)
        fsym = (head(sp) if pairp(sp) else sp)
        if symbolp(fsym):
            fnm = string_downcase(str(fsym))
            acc_nm = (nstr + "-" + fnm)
            upd_nm = (nstr + "-with-" + fnm)
            a1 = map_put(map_put(arities, acc_nm, 1), upd_nm, 2)
            return xat_add_struct_field_arities(nstr, tail(fields), a1, cons(upd_nm, cons(acc_nm, names)))
        else:
            return xat_add_struct_field_arities(nstr, tail(fields), arities, names)

# Extract the parameter symbol from either a bare parameter or typed `(name Type [pred])` form, or nil if invalid.
def xat_param_sym(p):
    if ((not (p is None)) and symbolp(p)):
        return p
    elif (pairp(p) and (not (head(p) is None)) and symbolp(head(p)) and pairp(tail(p)) and ((tail(tail(p)) is None) or (pairp(tail(tail(p))) and (tail(tail(tail(p))) is None)))):
        return head(p)
    else:
        return None

# Extract the bound variable symbol from a bare `x` or typed `(x Type)` let/let* binding LHS, or nil if invalid.
def xat_let_bind_sym(lhs):
    if ((not (lhs is None)) and symbolp(lhs)):
        return lhs
    elif (pairp(lhs) and (not (head(lhs) is None)) and symbolp(head(lhs)) and pairp(tail(lhs)) and (tail(tail(lhs)) is None)):
        return head(lhs)
    else:
        return None

# Strip an optional `-> ReturnType` annotation from a `lambda` body form list.
def xat_lambda_body(rest):
    if (pairp(rest) and symbolp(head(rest)) and al_equal(str(head(rest)), "->") and pairp(tail(rest)) and pairp(tail(tail(rest)))):
        return tail(tail(rest))
    else:
        return rest

# Strip leading `requires`/`ensures`/`decreases` clauses before auditing a function body.
def xat_strip_contracts(rest):
    if (pairp(rest) and pairp(tail(rest))):
        f0 = head(rest)
        if (pairp(f0) and symbolp(head(f0)) and al_truthy((lambda hn: (al_equal(hn, "requires") or (al_equal(hn, "ensures") or al_equal(hn, "decreases"))))(string_downcase(str(head(f0)))))):
            return xat_strip_contracts(tail(rest))
        else:
            return rest
    else:
        return rest

# Strip an optional `!cap` or `(!cap ...)` annotation before auditing a function body.
def xat_strip_cap(rest):
    if (pairp(rest) and pairp(tail(rest))):
        c0 = head(rest)
        if (symbolp(c0) and al_truthy((lambda s: (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(c0)))):
            return tail(rest)
        elif (pairp(c0) and symbolp(head(c0)) and al_truthy((lambda s: (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(head(c0))))):
            return tail(rest)
        else:
            return rest
    else:
        return rest

# Extract the executable body forms of a `def`/`defun` after optional `-> Type`, capabilities, and contracts.
def xat_defun_body(f):
    rest = tail(tail(tail(f)))
    body0 = (tail(tail(rest)) if (pairp(rest) and symbolp(head(rest)) and al_equal(str(head(rest)), "->") and pairp(tail(rest)) and pairp(tail(tail(rest)))) else rest)
    return xat_strip_contracts(xat_strip_cap(body0))

# Collect declared arities and symbol names for all top-level functions and structs in the compiler source.
def xat_collect_arities_loop(forms, arities, names, tdecls):
    if (pairp(forms) is None):
        return (arities, reverse(names))
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            if (al_truthy(xat_is_defun_head(head(f))) and pairp(tail(f)) and pairp(tail(tail(f)))):
                hsym = xat_def_hdr_sym(head(tail(f)))
                if (not (hsym is None)):
                    nm = str(hsym)
                    ps = nth(2, f)
                    ar = xat_list_len(ps)
                    return xat_collect_arities_loop(tail(forms), map_put(arities, nm, ar), cons(nm, names), tdecls)
                else:
                    return xat_collect_arities_loop(tail(forms), arities, names, tdecls)
            elif (al_truthy(xat_is_struct_head(head(f))) and pairp(tail(f))):
                hsym = xat_def_hdr_sym(head(tail(f)))
                if (not (hsym is None)):
                    nstr = string_downcase(str(hsym))
                    tpset = xat_hdr_tparams_map(head(tail(f)))
                    fields = xat_struct_fields(f, tpset, tdecls)
                    mk_nm = ("make-" + nstr)
                    pr_nm = (nstr + "-p")
                    a0 = map_put(map_put(arities, mk_nm, xat_list_len(fields)), pr_nm, 1)
                    n0 = cons(pr_nm, cons(mk_nm, names))
                    a1, n1 = xat_add_struct_field_arities(nstr, fields, a0, n0)
                    return xat_collect_arities_loop(tail(forms), a1, n1, tdecls)
                else:
                    return xat_collect_arities_loop(tail(forms), arities, names, tdecls)
            else:
                return xat_collect_arities_loop(tail(forms), arities, names, tdecls)
        else:
            return xat_collect_arities_loop(tail(forms), arities, names, tdecls)

# Collect top-level `type` and `struct`/`defstruct` declared type names for namespace, uniqueness, and field-type checks.
def xat_collect_type_names_loop(forms, acc):
    if (pairp(forms) is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            if (al_truthy(xat_is_type_head(head(f))) and pairp(tail(f)) and pairp(tail(tail(f))) and (tail(tail(tail(f))) is None)):
                hsym = xat_def_hdr_sym(head(tail(f)))
                if (not (hsym is None)):
                    return xat_collect_type_names_loop(tail(forms), cons(string_downcase(str(hsym)), acc))
                else:
                    return xat_collect_type_names_loop(tail(forms), acc)
            elif (al_truthy(xat_is_struct_head(head(f))) and pairp(tail(f))):
                hsym = xat_def_hdr_sym(head(tail(f)))
                if (not (hsym is None)):
                    return xat_collect_type_names_loop(tail(forms), cons(string_downcase(str(hsym)), acc))
                else:
                    return xat_collect_type_names_loop(tail(forms), acc)
            else:
                return xat_collect_type_names_loop(tail(forms), acc)
        else:
            return xat_collect_type_names_loop(tail(forms), acc)

# Collect duplicate names within a top-level definition list so Phase 0 catches accidental redefinitions.
def xat_find_dup_names_loop(names, seen, bad):
    if (pairp(names) is None):
        return reverse(bad)
    else:
        nm = head(names)
        if (nm in seen):
            return xat_find_dup_names_loop(tail(names), seen, cons(nm, bad))
        else:
            return xat_find_dup_names_loop(tail(names), map_put(seen, nm, True), bad)

# Validate bare or typed parameter specs and bind their runtime variable names in the lexical scope map.
def xat_audit_params(params, bmap, fn, issues):
    if (params is None):
        return (bmap, issues)
    elif (pairp(params) is None):
        return (bmap, cons((fn + ":bad_params"), issues))
    else:
        ps = xat_param_sym(head(params))
        if (ps is None):
            return xat_audit_params(tail(params), bmap, fn, cons((fn + ":bad_param"), issues))
        else:
            return xat_audit_params(tail(params), map_put(bmap, str(ps), True), fn, issues)

# Push multiple sub-expressions paired with the same lexical bound map onto the static-audit work stack.
def xat_push_same_bound(exprs, bmap, stk):
    if (pairp(exprs) is None):
        return stk
    else:
        return xat_push_same_bound(tail(exprs), bmap, cons(cons(head(exprs), bmap), stk))

# Validate parallel `let` binding pairs (bare or typed), scheduling RHSs under the outer scope while building the body scope.
def xat_audit_let_binds(bnds, oldb, newb, fn, stk, issues):
    if (bnds is None):
        return (newb, stk, issues)
    elif (pairp(bnds) is None):
        return (newb, stk, cons((fn + ":bad_let"), issues))
    else:
        b = head(bnds)
        vsym = (xat_let_bind_sym(head(b)) if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None)) else None)
        if (vsym is None):
            return xat_audit_let_binds(tail(bnds), oldb, newb, fn, stk, cons((fn + ":bad_let"), issues))
        else:
            vnm = str(vsym)
            rhs = head(tail(b))
            return xat_audit_let_binds(tail(bnds), oldb, map_put(newb, vnm, True), fn, cons(cons(rhs, oldb), stk), issues)

# Validate sequential `let*` binding pairs (bare or typed), extending scope incrementally for each subsequent RHS.
def xat_audit_letstar_binds(bnds, curb, fn, stk, issues):
    if (bnds is None):
        return (curb, stk, issues)
    elif (pairp(bnds) is None):
        return (curb, stk, cons((fn + ":bad_let*"), issues))
    else:
        b = head(bnds)
        vsym = (xat_let_bind_sym(head(b)) if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None)) else None)
        if (vsym is None):
            return xat_audit_letstar_binds(tail(bnds), curb, fn, stk, cons((fn + ":bad_let*"), issues))
        else:
            vnm = str(vsym)
            rhs = head(tail(b))
            return xat_audit_letstar_binds(tail(bnds), map_put(curb, vnm, True), fn, cons(cons(rhs, curb), stk), issues)

# Push all test and body forms from `cond` clauses onto the static-audit stack.
def xat_audit_cond_push(cls, bmap, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xat_audit_cond_push(tail(cls), bmap, xat_push_same_bound(cl, bmap, stk))
        else:
            return xat_audit_cond_push(tail(cls), bmap, stk)

# Push only the body expressions of `case` clauses (skipping literal keys) onto the static-audit stack.
def xat_audit_case_push(cls, bmap, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xat_audit_case_push(tail(cls), bmap, xat_push_same_bound(tail(cl), bmap, stk))
        else:
            return xat_audit_case_push(tail(cls), bmap, stk)

# Validate and bind target variable names of a `mv-let`/`bind` form.
def xat_audit_mv_vars(vars, bmap, fn, issues):
    if (vars is None):
        return (bmap, issues)
    elif (pairp(vars) is None):
        return (bmap, cons((fn + ":bad_mv_let"), issues))
    elif (symbolp(head(vars)) is None):
        return xat_audit_mv_vars(tail(vars), bmap, fn, cons((fn + ":bad_mv_let"), issues))
    else:
        return xat_audit_mv_vars(tail(vars), map_put(bmap, str(head(vars)), True), fn, issues)

# Reject special forms that cannot legally appear as `->>` thread steps during static auditing.
def xat_thread_bad_head_p(h):
    return (al_equal(h, "quote") or (al_equal(h, "__xa_vec_lit") or (al_equal(h, "if") or (al_equal(h, "cond") or (al_equal(h, "case") or (al_equal(h, "match") or (al_equal(h, "recv-match") or (al_equal(h, "let") or (al_equal(h, "let*") or (al_equal(h, "par-let") or (al_equal(h, "mv-let") or (al_equal(h, "bind") or (al_equal(h, "lambda") or (al_equal(h, "progn") or (al_equal(h, "and") or (al_equal(h, "or") or (al_equal(h, "def") or (al_equal(h, "defun") or (al_equal(h, "def-") or (al_equal(h, "defun-local") or (al_equal(h, "struct") or (al_equal(h, "defstruct") or (al_equal(h, "data") or (al_equal(h, "module") or (al_equal(h, "import") or (al_equal(h, "export") or (al_equal(h, "setq") or (al_equal(h, "defvar") or (al_equal(h, "while") or (al_equal(h, "with-arena") or (al_equal(h, "catch-return") or (al_equal(h, "return-val") or (al_equal(h, "values") or (al_equal(h, "future") or (al_equal(h, "map") or al_equal(h, "->>"))))))))))))))))))))))))))))))))))))

# Check that a list is nil-terminated rather than dotted.
def xat_proper_list_p(xs):
    if (xs is None):
        return True
    elif pairp(xs):
        return xat_proper_list_p(tail(xs))
    else:
        return None

# Audit each `->>` pipeline step for valid heads, no local shadowing, and exact arity (+1 threaded arg).
def xat_audit_thread_steps(fn, steps, bound, arities, builtins, stk, issues):
    if (steps is None):
        return (stk, issues)
    elif (not pairp(steps)):
        return (stk, cons((fn + ":bad_thread"), issues))
    else:
        st = head(steps)
        if symbolp(st):
            sh = str(st)
            iss1 = (cons((fn + ":bad_thread:" + sh), issues) if ((st is None) or al_truthy(xat_thread_bad_head_p(sh))) else (cons((fn + ":call_local:" + sh), issues) if (sh in bound) else ((issues if al_num_eq(arities.get(sh), 1) else cons((fn + ":arity:" + sh), issues)) if (sh in arities) else (issues if (sh in builtins) else cons((fn + ":unknown:" + sh), issues)))))
            return xat_audit_thread_steps(fn, tail(steps), bound, arities, builtins, stk, iss1)
        elif (pairp(st) and al_truthy(xat_proper_list_p(st))):
            shd = head(st)
            sargs = tail(st)
            if (symbolp(shd) is None):
                return xat_audit_thread_steps(fn, tail(steps), bound, arities, builtins, xat_push_same_bound(sargs, bound, stk), cons((fn + ":non_sym_head"), issues))
            else:
                sh = str(shd)
                iss1 = (cons((fn + ":bad_thread:" + sh), issues) if ((shd is None) or al_truthy(xat_thread_bad_head_p(sh))) else (cons((fn + ":call_local:" + sh), issues) if (sh in bound) else ((lambda exp, got: (issues if al_num_eq(got, exp) else cons((fn + ":arity:" + sh), issues)))(arities.get(sh), al_wrap((xat_list_len(sargs) + 1))) if (sh in arities) else (issues if (sh in builtins) else cons((fn + ":unknown:" + sh), issues)))))
                return xat_audit_thread_steps(fn, tail(steps), bound, arities, builtins, xat_push_same_bound(sargs, bound, stk), iss1)
        else:
            return xat_audit_thread_steps(fn, tail(steps), bound, arities, builtins, stk, cons((fn + ":bad_thread"), issues))

# Walk a quasiquoted template and push only depth-0 `unquote`/`unquote-splicing` expressions for auditing.
def xat_push_qq_unq(qstk, bound, out):
    if (qstk is None):
        return out
    else:
        it = head(qstk)
        rem = tail(qstk)
        e = head(it)
        d = tail(it)
        if (pairp(e) is None):
            return xat_push_qq_unq(rem, bound, out)
        else:
            hd = head(e)
            tl = tail(e)
            if (symbolp(hd) and (al_equal(str(hd), "unquote") or al_equal(str(hd), "unquote-splicing")) and pairp(tl) and (tail(tl) is None)):
                if al_num_eq(d, 0):
                    return xat_push_qq_unq(rem, bound, cons(cons(head(tl), bound), out))
                else:
                    return xat_push_qq_unq(cons(cons(head(tl), al_wrap((d - 1))), rem), bound, out)
            elif (symbolp(hd) and al_equal(str(hd), "quasiquote") and pairp(tl) and (tail(tl) is None)):
                return xat_push_qq_unq(cons(cons(head(tl), al_wrap((d + 1))), rem), bound, out)
            else:
                return xat_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), bound, out)

# Explicit-stack static auditor checking unbound vars, unknown calls, arity mismatches, and form syntax.
def xat_audit_walk(fn, stk, arities, builtins, specials, issues):
    if (stk is None):
        return issues
    else:
        job = head(stk)
        rem = tail(stk)
        expr = head(job)
        bound = tail(job)
        if ((expr is None) or al_eq(expr, True) or numberp(expr) or stringp(expr)):
            return xat_audit_walk(fn, rem, arities, builtins, specials, issues)
        elif symbolp(expr):
            nm = str(expr)
            if ((nm in bound) or (nm in arities) or (nm in builtins) or al_equal(nm, "t") or al_equal(nm, "nil")):
                return xat_audit_walk(fn, rem, arities, builtins, specials, issues)
            else:
                return xat_audit_walk(fn, rem, arities, builtins, specials, cons((fn + ":unbound:" + nm), issues))
        elif (pairp(expr) is None):
            return xat_audit_walk(fn, rem, arities, builtins, specials, issues)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xat_audit_walk(fn, rem, arities, builtins, specials, cons((fn + ":non_sym_head"), issues))
            else:
                h = str(hd)
                if al_equal(h, "quote"):
                    return xat_audit_walk(fn, rem, arities, builtins, specials, issues)
                elif al_equal(h, "quasiquote"):
                    s1 = (xat_push_qq_unq([cons(head(args), 0)], bound, rem) if pairp(args) else rem)
                    return xat_audit_walk(fn, s1, arities, builtins, specials, issues)
                elif (al_equal(h, "let") or al_equal(h, "par-let")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (not al_truthy(xat_proper_list_p(tail(args))))):
                        return xat_audit_walk(fn, rem, arities, builtins, specials, cons((fn + ":bad_" + h), issues))
                    else:
                        nb, stk1, iss1 = xat_audit_let_binds(head(args), bound, bound, fn, rem, issues)
                        return xat_audit_walk(fn, xat_push_same_bound(tail(args), nb, stk1), arities, builtins, specials, iss1)
                elif al_equal(h, "let*"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (not al_truthy(xat_proper_list_p(tail(args))))):
                        return xat_audit_walk(fn, rem, arities, builtins, specials, cons((fn + ":bad_let*"), issues))
                    else:
                        nb, stk1, iss1 = xat_audit_letstar_binds(head(args), bound, fn, rem, issues)
                        return xat_audit_walk(fn, xat_push_same_bound(tail(args), nb, stk1), arities, builtins, specials, iss1)
                elif (al_equal(h, "mv-let") or al_equal(h, "bind")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None) or (not al_truthy(xat_proper_list_p(tail(tail(args)))))):
                        return xat_audit_walk(fn, rem, arities, builtins, specials, cons((fn + ":bad_mv_let"), issues))
                    else:
                        nb, iss1 = xat_audit_mv_vars(head(args), bound, fn, issues)
                        return xat_audit_walk(fn, cons(cons(head(tail(args)), bound), xat_push_same_bound(tail(tail(args)), nb, rem)), arities, builtins, specials, iss1)
                elif al_equal(h, "lambda"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (not al_truthy(xat_proper_list_p(tail(args))))):
                        return xat_audit_walk(fn, rem, arities, builtins, specials, cons((fn + ":bad_lambda"), issues))
                    else:
                        nb, iss1 = xat_audit_params(head(args), bound, fn, issues)
                        return xat_audit_walk(fn, xat_push_same_bound(xat_lambda_body(tail(args)), nb, rem), arities, builtins, specials, iss1)
                elif al_equal(h, "cond"):
                    return xat_audit_walk(fn, xat_audit_cond_push(args, bound, rem), arities, builtins, specials, issues)
                elif al_equal(h, "case"):
                    if (pairp(args) is None):
                        return xat_audit_walk(fn, rem, arities, builtins, specials, cons((fn + ":bad_case"), issues))
                    else:
                        return xat_audit_walk(fn, cons(cons(head(args), bound), xat_audit_case_push(tail(args), bound, rem)), arities, builtins, specials, issues)
                elif al_equal(h, "->>"):
                    if ((pairp(args) is None) or (not al_truthy(xat_proper_list_p(args)))):
                        return xat_audit_walk(fn, rem, arities, builtins, specials, cons((fn + ":bad_thread"), issues))
                    else:
                        stk1, iss1 = xat_audit_thread_steps(fn, tail(args), bound, arities, builtins, cons(cons(head(args), bound), rem), issues)
                        return xat_audit_walk(fn, stk1, arities, builtins, specials, iss1)
                elif (h in specials):
                    return xat_audit_walk(fn, xat_push_same_bound(args, bound, rem), arities, builtins, specials, issues)
                else:
                    iss1 = (cons((fn + ":call_local:" + h), issues) if (h in bound) else ((lambda exp, got: (issues if al_num_eq(got, exp) else cons((fn + ":arity:" + h), issues)))(arities.get(h), xat_list_len(args)) if (h in arities) else (issues if (h in builtins) else cons((fn + ":unknown:" + h), issues))))
                    return xat_audit_walk(fn, xat_push_same_bound(args, bound, rem), arities, builtins, specials, iss1)

# Run `xat-audit-walk` across every top-level function body in the assembled compiler source and validate `type` declarations.
def xat_static_audit_loop(forms, arities, builtins, specials, issues):
    if (forms is None):
        return reverse(issues)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            if al_truthy(xat_is_defun_head(head(f))):
                hsym = (xat_def_hdr_sym(head(tail(f))) if (pairp(tail(f)) and pairp(tail(tail(f))) and pairp(tail(tail(tail(f))))) else None)
                if (hsym is None):
                    return xat_static_audit_loop(tail(forms), arities, builtins, specials, cons("def:bad_hdr", issues))
                else:
                    fn = str(hsym)
                    b0, iss0 = xat_audit_params(nth(2, f), {}, fn, issues)
                    body = xat_defun_body(f)
                    iss0b = (iss0 if al_truthy(xat_proper_list_p(body)) else cons((fn + ":bad_body"), iss0))
                    stk = xat_push_same_bound(body, b0, None)
                    iss1 = xat_audit_walk(fn, stk, arities, builtins, specials, iss0b)
                    return xat_static_audit_loop(tail(forms), arities, builtins, specials, iss1)
            elif al_truthy(xat_is_type_head(head(f))):
                if (pairp(tail(f)) and pairp(tail(tail(f))) and (tail(tail(tail(f))) is None) and (not (xat_def_hdr_sym(head(tail(f))) is None))):
                    return xat_static_audit_loop(tail(forms), arities, builtins, specials, issues)
                else:
                    return xat_static_audit_loop(tail(forms), arities, builtins, specials, cons("type:bad_decl", issues))
            else:
                return xat_static_audit_loop(tail(forms), arities, builtins, specials, issues)
        else:
            return xat_static_audit_loop(tail(forms), arities, builtins, specials, issues)

# Entry point for the Phase 0 static-analysis audit over all parsed compiler forms.
def xat_static_audit(forms, arities):
    return xat_static_audit_loop(forms, arities, xat_stage0_builtins_map(), xat_specials_map(), None)

# Push a list of expressions onto the tail-recursion audit stack with a uniform tail-position flag.
def xat_tr_push_all(xs, flag, stk):
    if (pairp(xs) is None):
        return stk
    else:
        return xat_tr_push_all(tail(xs), flag, cons(cons(head(xs), flag), stk))

# Push a sequential body onto the tail-recursion stack with only the final form inheriting tail position.
def xat_tr_push_seq(xs, tail_flag, stk):
    if (pairp(xs) is None):
        return stk
    elif (pairp(tail(xs)) is None):
        return cons(cons(head(xs), tail_flag), stk)
    else:
        return xat_tr_push_seq(tail(xs), tail_flag, cons(cons(head(xs), None), stk))

# Push `let`/`let*` binding RHSs onto the tail-recursion stack marked non-tail.
def xat_tr_push_let_rhss(bnds, stk):
    if (pairp(bnds) is None):
        return stk
    else:
        b = head(bnds)
        return xat_tr_push_let_rhss(tail(bnds), (cons(cons(head(tail(b)), None), stk) if (pairp(b) and pairp(tail(b))) else stk))

# Push `cond` tests (non-tail) and clause bodies (inheriting tail status) onto the tail-recursion stack.
def xat_tr_push_cond(cls, tail_flag, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xat_tr_push_cond(tail(cls), tail_flag, stk)
        else:
            __th_1 = stk
            __th_2 = cons(cons(head(cl), None), __th_1)
            __th_3 = xat_tr_push_seq(tail(cl), tail_flag, __th_2)
            return xat_tr_push_cond(tail(cls), tail_flag, __th_3)

# Push `case` clause bodies onto the tail-recursion stack preserving tail status.
def xat_tr_push_case(cls, tail_flag, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xat_tr_push_case(tail(cls), tail_flag, stk)
        else:
            return xat_tr_push_case(tail(cls), tail_flag, xat_tr_push_seq(tail(cl), tail_flag, stk))

# Push `->>` steps onto the tail-recursion stack with only the final step inheriting tail position.
def xat_tr_push_thread_steps(steps, tail_flag, stk):
    if (pairp(steps) is None):
        return stk
    else:
        st = head(steps)
        form = ([st] if symbolp(st) else st)
        tf = (tail_flag if (pairp(tail(steps)) is None) else None)
        return xat_tr_push_thread_steps(tail(steps), tail_flag, cons(cons(form, tf), stk))

# Push the initial expression and steps of a `->>` pipeline onto the tail-recursion audit stack.
def xat_tr_push_thread(args, tail_flag, stk):
    if (pairp(args) is None):
        return stk
    elif (pairp(tail(args)) is None):
        return cons(cons(head(args), tail_flag), stk)
    else:
        return xat_tr_push_thread_steps(tail(args), tail_flag, cons(cons(head(args), None), stk))

# Explicit-stack check returning true if a function contains any direct self-call outside tail position.
def xat_tr_walk(fn, stk):
    if (stk is None):
        return None
    else:
        job = head(stk)
        rem = tail(stk)
        expr = head(job)
        in_tail = tail(job)
        if (pairp(expr) is None):
            return xat_tr_walk(fn, rem)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xat_tr_walk(fn, xat_tr_push_all(expr, None, rem))
            else:
                h = str(hd)
                if al_equal(h, "quote"):
                    return xat_tr_walk(fn, rem)
                elif al_equal(h, "quasiquote"):
                    s1 = (xat_push_qq_unq([cons(head(args), 0)], None, rem) if pairp(args) else rem)
                    return xat_tr_walk(fn, s1)
                elif al_equal(h, "if"):
                    s1 = cons(cons(head(args), None), rem)
                    s2 = (cons(cons(head(tail(args)), in_tail), s1) if pairp(tail(args)) else s1)
                    s3 = (cons(cons(nth(2, args), in_tail), s2) if pairp(tail(tail(args))) else s2)
                    return xat_tr_walk(fn, s3)
                elif (al_equal(h, "let") or al_equal(h, "let*") or al_equal(h, "par-let")):
                    __th_1 = rem
                    __th_2 = xat_tr_push_let_rhss(head(args), __th_1)
                    __th_3 = xat_tr_push_seq(tail(args), in_tail, __th_2)
                    return xat_tr_walk(fn, __th_3)
                elif (al_equal(h, "mv-let") or al_equal(h, "bind")):
                    s1 = (cons(cons(head(tail(args)), None), rem) if pairp(tail(args)) else rem)
                    s2 = (xat_tr_push_seq(tail(tail(args)), in_tail, s1) if pairp(tail(args)) else s1)
                    return xat_tr_walk(fn, s2)
                elif (al_equal(h, "progn") or al_equal(h, "and") or al_equal(h, "or")):
                    return xat_tr_walk(fn, xat_tr_push_seq(args, in_tail, rem))
                elif al_equal(h, "cond"):
                    return xat_tr_walk(fn, xat_tr_push_cond(args, in_tail, rem))
                elif al_equal(h, "case"):
                    s1 = (cons(cons(head(args), None), rem) if pairp(args) else rem)
                    s2 = (xat_tr_push_case(tail(args), in_tail, s1) if pairp(args) else s1)
                    return xat_tr_walk(fn, s2)
                elif al_equal(h, "lambda"):
                    return xat_tr_walk(fn, xat_tr_push_all(xat_lambda_body(tail(args)), None, rem))
                elif al_equal(h, "->>"):
                    return xat_tr_walk(fn, xat_tr_push_thread(args, in_tail, rem))
                elif (al_equal(h, fn) and (in_tail is None)):
                    return True
                else:
                    return xat_tr_walk(fn, xat_tr_push_all(args, None, rem))

# Collect all compiler functions that violate the 100% self-tail-recursion Stage-0 invariant.
def xat_audit_tail_rec_loop(forms, bad):
    if (forms is None):
        return reverse(bad)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and al_truthy(xat_is_defun_head(head(f))) and pairp(tail(f))):
            hsym = xat_def_hdr_sym(head(tail(f)))
            if (hsym is None):
                return xat_audit_tail_rec_loop(tail(forms), bad)
            else:
                fn = str(hsym)
                body = xat_defun_body(f)
                stk = xat_tr_push_seq(body, True, None)
                if al_truthy(xat_tr_walk(fn, stk)):
                    return xat_audit_tail_rec_loop(tail(forms), cons(fn, bad))
                else:
                    return xat_audit_tail_rec_loop(tail(forms), bad)
        else:
            return xat_audit_tail_rec_loop(tail(forms), bad)

# Entry point verifying zero non-tail direct self-recursion across the compiler source.
def xat_audit_tail_rec(forms):
    return xat_audit_tail_rec_loop(forms, None)

# Collect any compiler definition violating the strict `xa-` / `make-xa-` namespace prefix invariant.
def xat_check_ns_loop(names, bad):
    if (pairp(names) is None):
        return reverse(bad)
    else:
        d = head(names)
        if (al_truthy(xat_startswith(d, "xa-")) or al_truthy(xat_startswith(d, "make-xa-"))):
            return xat_check_ns_loop(tail(names), bad)
        else:
            return xat_check_ns_loop(tail(names), cons(d, bad))

# Collect any `type`/`struct` declaration name violating the strict `xa-` namespace prefix (disallowing `make-xa-`).
def xat_check_type_ns_loop(tnames, bad):
    if (pairp(tnames) is None):
        return reverse(bad)
    else:
        d = head(tnames)
        if al_truthy(xat_startswith(d, "xa-")):
            return xat_check_type_ns_loop(tail(tnames), bad)
        else:
            return xat_check_type_ns_loop(tail(tnames), cons(d, bad))

# Advance past ASCII spaces and tabs when scanning sibling tool files for top-level definitions.
def xat_skip_sp(s, idx, n):
    if (idx >= n):
        return idx
    else:
        cc = al_at(s, idx)
        if (al_num_eq(cc, 32) or al_num_eq(cc, 9)):
            return xat_skip_sp(s, al_wrap((idx + 1)), n)
        else:
            return idx

# Scan to the end of a symbol token in raw source text for fast tool-defun harvesting.
def xat_scan_sym_end(s, idx, n):
    if (idx >= n):
        return idx
    else:
        cc = al_at(s, idx)
        if (al_num_eq(cc, 32) or al_num_eq(cc, 9) or al_num_eq(cc, 10) or al_num_eq(cc, 13) or al_num_eq(cc, 40) or al_num_eq(cc, 41)):
            return idx
        else:
            return xat_scan_sym_end(s, al_wrap((idx + 1)), n)

# Advance past whitespace and an optional `(` so generic `(def (name a) ...)` tool headers scan `name`.
def xat_scan_def_name_start(s, idx, n):
    i0 = xat_skip_sp(s, idx, n)
    if ((i0 < n) and al_num_eq(al_at(s, i0), 40)):
        return xat_skip_sp(s, al_wrap((i0 + 1)), n)
    else:
        return i0

# Scan newline-anchored `(kw name ...)` occurrences in a file string and record them in a HAMT map.
def xat_scan_kw_in_str(txt, kw_nl, kw_len, pos, n, fname, sib_map):
    hit = string_find(txt, kw_nl, pos)
    if (hit < 0):
        return sib_map
    else:
        st = xat_scan_def_name_start(txt, al_wrap((hit + kw_len)), n)
        en = xat_scan_sym_end(txt, st, n)
        if (en > st):
            nm = string_downcase(al_sub(txt, st, en))
            return xat_scan_kw_in_str(txt, kw_nl, kw_len, en, n, fname, (sib_map if (nm in sib_map) else map_put(sib_map, nm, fname)))
        else:
            return xat_scan_kw_in_str(txt, kw_nl, kw_len, al_wrap((hit + kw_len)), n, fname, sib_map)

# Scan both offset-0 and newline-anchored `(kw name ...)` definitions in a tool `.aln` file.
def xat_scan_kw_in_file(txt, kw, fname, sib_map):
    n = al_len(txt)
    kw0 = ("(" + kw + " ")
    kw0_len = al_len(kw0)
    kw_nl = ("\n" + kw0)
    m0 = ((lambda st: (lambda en: ((lambda nm: (sib_map if (nm in sib_map) else map_put(sib_map, nm, fname)))(string_downcase(al_sub(txt, st, en))) if (en > st) else sib_map))(xat_scan_sym_end(txt, st, n)))(xat_scan_def_name_start(txt, kw0_len, n)) if al_truthy(string_eq_at(txt, 0, kw0)) else sib_map)
    return xat_scan_kw_in_str(txt, kw_nl, al_wrap((kw0_len + 1)), 0, n, fname, m0)

# Harvest all top-level `defun`/`def`/`defun-local`/`def-` names from a tool source file.
def xat_scan_file_defuns(txt, fname, sib_map):
    __th_1 = sib_map
    __th_2 = xat_scan_kw_in_file(txt, "defun", fname, __th_1)
    __th_3 = xat_scan_kw_in_file(txt, "def", fname, __th_2)
    __th_4 = xat_scan_kw_in_file(txt, "defun-local", fname, __th_3)
    return xat_scan_kw_in_file(txt, "def-", fname, __th_4)

# Scan every `tools/*.aln` file into a map of tool defun names to detect collisions with `src/`.
# !caps: !fs-ro
def xat_scan_siblings_loop(parent_dir, files, sib_map, fcnt):
    if (files is None):
        return (sib_map, fcnt)
    else:
        fn = head(files)
        if al_truthy(xat_endswith(fn, ".aln")):
            p = xat_path_join(parent_dir, fn)
            st = sys_stat(p)
            if ((not (st is None)) and (nth(3, st) is None)):
                m2 = xat_scan_file_defuns(read_file(p), fn, sib_map)
                return xat_scan_siblings_loop(parent_dir, tail(files), m2, al_wrap((fcnt + 1)))
            else:
                return xat_scan_siblings_loop(parent_dir, tail(files), sib_map, fcnt)
        else:
            return xat_scan_siblings_loop(parent_dir, tail(files), sib_map, fcnt)

# Report any compiler `src/` definition name that collides with a `tools/*.aln` definition.
def xat_find_collisions_loop(names, sib_map, acc):
    if (names is None):
        return reverse(acc)
    else:
        d = head(names)
        if (d in sib_map):
            return xat_find_collisions_loop(tail(names), sib_map, cons((d + "@" + sib_map.get(d)), acc))
        else:
            return xat_find_collisions_loop(tail(names), sib_map, acc)

# Embedded-stdlib parity: the xa-std-* names defined by src/xa_stdlib.aln must equal
# those of the backtick-encoded chunks in src/xa_stdlib_embed.aln (xa-prep-embed-std
# rejects the compiler's own source otherwise).
# Recursively collect all string literals inside a parsed `xa-std-*-chunks` definition form.
def xat_collect_strs(f, acc):
    if stringp(f):
        return cons(f, acc)
    elif pairp(f):
        return xat_collect_strs(tail(f), xat_collect_strs(head(f), acc))
    else:
        return acc

# Find the top-level function definition form matching a given symbol name in a parsed form list.
def xat_find_def_form(forms, name):
    if (pairp(forms) is None):
        return None
    else:
        f = head(forms)
        hsym = (xat_def_hdr_sym(nth(1, f)) if (pairp(f) and pairp(tail(f)) and symbolp(head(f)) and al_truthy(xat_is_defun_head(head(f)))) else None)
        if ((not (hsym is None)) and al_equal(str(hsym), name)):
            return f
        else:
            return xat_find_def_form(tail(forms), name)

# Decode backtick/dollar-escaped parens in embedded stdlib string chunks back into Lisp source.
def xat_decode_emb(s, i, n, acc):
    if (i >= n):
        return string_join(reverse(acc), "")
    else:
        c = al_at(s, i)
        return xat_decode_emb(s, al_wrap((i + 1)), n, cons(("(" if al_num_eq(c, 96) else (")" if al_num_eq(c, 36) else al_sub(s, i, al_wrap((i + 1))))), acc))

# Extract all `xa-std-*` definition names from parsed stdlib forms.
def xat_std_def_names(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and pairp(tail(f)) and symbolp(head(f)) and al_truthy(xat_is_defun_head(head(f)))):
            hsym = xat_def_hdr_sym(nth(1, f))
            if ((not (hsym is None)) and al_truthy(xat_startswith(str(hsym), "xa-std-"))):
                return xat_std_def_names(tail(forms), cons(str(hsym), acc))
            else:
                return xat_std_def_names(tail(forms), acc)
        else:
            return xat_std_def_names(tail(forms), acc)

# Return the first element of one name list absent from another for set-parity checks.
def xat_first_missing(xs, ys):
    if (xs is None):
        return None
    elif (member(head(xs), ys) is None):
        return head(xs)
    else:
        return xat_first_missing(tail(xs), ys)

# Verify `src/xa_stdlib.aln` and the decoded chunks in `src/xa_stdlib_embed.aln` define the exact same `xa-std-*` set.
# !caps: !fs-ro
def xat_check_std_embed_parity(dir):
    src_forms = xa_std_parse_lisp(read_file(xat_path_join(dir, "xa_stdlib.aln")))
    emb_forms = xa_std_parse_lisp(read_file(xat_path_join(dir, "xa_stdlib_embed.aln")))
    c1 = xat_find_def_form(emb_forms, "xa-std-embedded-chunks")
    c2 = xat_find_def_form(emb_forms, "xa-std-pvec-chunks")
    if ((c1 is None) or (c2 is None)):
        return "Phase 0 embedded-stdlib parity: chunk defs not found"
    else:
        raw = string_join(reverse(xat_collect_strs(c2, xat_collect_strs(c1, None))), "")
        dec = xat_decode_emb(raw, 0, al_len(raw), None)
        en = xat_std_def_names(xa_std_parse_lisp(dec), None)
        sn = xat_std_def_names(src_forms, None)
        m1 = xat_first_missing(en, sn)
        m2 = xat_first_missing(sn, en)
        if al_truthy(m1):
            return ("Phase 0 embedded-stdlib parity: " + m1 + " is in xa_stdlib_embed.aln but missing from xa_stdlib.aln")
        elif al_truthy(m2):
            return ("Phase 0 embedded-stdlib parity: " + m2 + " is in xa_stdlib.aln but missing from xa_stdlib_embed.aln")
        else:
            return None

# Check whether assembled compiler forms contain any `defmacro` requiring pre-expansion before auditing.
def xat_forms_has_defmacro(forms):
    if (forms is None):
        return None
    elif (pairp(head(forms)) and symbolp(head(head(forms))) and al_equal(string_downcase(str(head(head(forms)))), "defmacro")):
        return True
    else:
        return xat_forms_has_defmacro(tail(forms))

# Verify every `defmacro` in the compiler source obeys the `xa-` namespace prefix.
def xat_check_defmacro_ns(forms):
    if (forms is None):
        return None
    elif (pairp(head(forms)) and symbolp(head(head(forms))) and al_equal(string_downcase(str(head(head(forms)))), "defmacro") and pairp(tail(head(forms))) and symbolp(head(tail(head(forms))))):
        nm = string_downcase(str(head(tail(head(forms)))))
        if al_truthy(xat_startswith(nm, "xa-")):
            return xat_check_defmacro_ns(tail(forms))
        else:
            return nm
    else:
        return xat_check_defmacro_ns(tail(forms))

# Verify Phase 0 auditor handles Wave 1+2 syntax (generic defs, type aliases, generic structs, typed let/let*/lambda) while still catching real bugs.
def xat_phase0_wave12_selfcheck():
    ok_src = ("(type xa-Score i64)\n" + "(type (xa-Tbl v) (map str v))\n" + "(struct (xa-box a) (val a))\n" + "(struct xa-sbox (val xa-Score))\n" + "(struct xa-ubox (v !vec))\n" + "(def (xa-w2-id a) ((x a)) -> a x)\n" + "(def- (xa-w2-swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n" + "(def (xa-w2-mk a) ((x a)) -> (xa-box a) (make-xa-box x))\n" + "(def xa-w2-use ((xs (vec i64)) (u !vec)) -> i64\n" + "  (let (((v (!vec i64)) xs)\n" + "        ((sb xa-sbox) (make-xa-sbox 1))\n" + "        ((ub xa-ubox) (make-xa-ubox u))\n" + "        ((f (fn (i64) i64)) (lambda ((k i64)) -> i64 (+ k 1))))\n" + "    (let* (((n i64) (vec-len v))\n" + "           ((m (!map str i64)) (put (map) \"n\" (funcall f n))))\n" + "      (xa-w2-id (+ (xa-sbox-val sb) (+ (vec-len (xa-ubox-v ub)) (get m \"n\")))))))\n")
    ok_forms = xa_std_parse_lisp(ok_src)
    ok_tnames = xat_collect_type_names_loop(ok_forms, None)
    ok_tdecls = xat_map_put_list({}, ok_tnames)
    bad_tr_forms = xa_std_parse_lisp("(def (xa-bad-rec a) ((x a)) -> a (+ 1 (xa-bad-rec x)))\n")
    bad_ns_forms = xa_std_parse_lisp("(type BadAlias i64)\n(type (BadGen v) (map str v))\n(type make-xa-bad i64)\n(def (bad-fn a) ((x a)) -> a x)\n")
    bad_var_forms = xa_std_parse_lisp("(type xa-Env (map str i64))\n(def (xa-bad-var a) ((x a)) -> a (xa-Env y))\n")
    bad_let_forms = xa_std_parse_lisp("(def xa-bad-let () (let (((123 i64) 1)) 1))\n(def xa-empty-let () (let))\n(def xa-nob-let () (let ((a 1))))\n")
    bad_tp_forms = xa_std_parse_lisp("(type (xa-dup-tp a a) (pair a a))\n(def (xa-bad-tp t) ((x i64)) x)\n")
    bad_imp_forms = xa_std_parse_lisp("(def xa-imp-p (x . y) x)\n(def xa-imp-l (x) (let ((a 1) . b) a))\n(def xa-imp-b (x) 1 . 2)\n")
    dup_forms = xa_std_parse_lisp("(def (xa-dup a) ((x a)) -> a x)\n(def xa-dup (x) x)\n")
    dup_ts_forms = xa_std_parse_lisp("(type xa-ts i64)\n(struct xa-ts (a i64))\n")
    tool_scan = xat_scan_file_defuns("(def (xa-coll a) ((x a)) -> a x)\n", "t.aln", {})
    ok_ar, ok_names = xat_collect_arities_loop(ok_forms, {}, None, ok_tdecls)
    bv_ar, bv_names = xat_collect_arities_loop(bad_var_forms, {}, None, {})
    bl_ar, bl_names = xat_collect_arities_loop(bad_let_forms, {}, None, {})
    bn_ar, bn_names = xat_collect_arities_loop(bad_ns_forms, {}, None, {})
    bi_ar, bi_names = xat_collect_arities_loop(bad_imp_forms, {}, None, {})
    dp_ar, dp_names = xat_collect_arities_loop(dup_forms, {}, None, {})
    ok_iss = xat_static_audit(ok_forms, ok_ar)
    ok_tr = xat_audit_tail_rec(ok_forms)
    ok_ns = xat_append_list(xat_check_ns_loop(ok_names, None), xat_check_type_ns_loop(ok_tnames, None))
    ok_dup = xat_find_dup_names_loop(ok_names, {}, None)
    ok_tdup = xat_find_dup_names_loop(ok_tnames, {}, None)
    btr = xat_audit_tail_rec(bad_tr_forms)
    bns = xat_append_list(xat_check_ns_loop(bn_names, None), xat_check_type_ns_loop(xat_collect_type_names_loop(bad_ns_forms, None), None))
    bvar = xat_static_audit(bad_var_forms, bv_ar)
    blet = xat_static_audit(bad_let_forms, bl_ar)
    btp = xat_static_audit(bad_tp_forms, {})
    bimp = xat_static_audit(bad_imp_forms, bi_ar)
    bimp_tr = xat_audit_tail_rec(bad_imp_forms)
    bdup = xat_find_dup_names_loop(dp_names, {}, None)
    bdupts = xat_find_dup_names_loop(xat_collect_type_names_loop(dup_ts_forms, None), {}, None)
    if (not (ok_iss is None)):
        return ("positive static issues: " + string_join(ok_iss, ", "))
    elif (not (ok_tr is None)):
        return ("positive false non-tail: " + head(ok_tr))
    elif (not (ok_ns is None)):
        return ("positive false ns: " + head(ok_ns))
    elif (not (ok_dup is None)):
        return ("positive false dup: " + head(ok_dup))
    elif (not (ok_tdup is None)):
        return ("positive false type dup: " + head(ok_tdup))
    elif (member("xa-bad-rec", btr) is None):
        return "missed non-tail self-rec in generic def"
    elif ((member("bad-fn", bns) is None) or (member("badalias", bns) is None) or (member("badgen", bns) is None) or (member("make-xa-bad", bns) is None)):
        return "missed namespace violation on generic def or type alias"
    elif ((member("xa-bad-var:unknown:xa-env", bvar) is None) or (member("xa-bad-var:unbound:y", bvar) is None)):
        return "missed unknown type-alias call or unbound runtime var"
    elif ((member("xa-bad-let:bad_let", blet) is None) or (member("xa-empty-let:bad_let", blet) is None) or (member("xa-nob-let:bad_let", blet) is None)):
        return "missed malformed/empty let binding"
    elif ((member("type:bad_decl", btp) is None) or (member("def:bad_hdr", btp) is None)):
        return "missed duplicate/reserved type parameter"
    elif ((member("xa-imp-p:bad_params", bimp) is None) or (member("xa-imp-l:bad_let", bimp) is None) or (member("xa-imp-b:bad_body", bimp) is None) or (not (bimp_tr is None))):
        return "improper list audit mismatch"
    elif (member("xa-dup", bdup) is None):
        return "missed duplicate def across generic/plain headers"
    elif (member("xa-ts", bdupts) is None):
        return "missed type vs struct name collision"
    elif (al_bool(("xa-coll" in tool_scan)) is None):
        return "missed generic def in tools collision scanner"
    else:
        return None

# Phase 0: verify 23-module assembly, embedded-stdlib parity, static/tail-rec/namespace audits, objdump self-check, and 0 src/tools collisions.
# !caps: (!io !fs-ro !exec)
def xat_run_phase0(cfg):
    t0 = sys_time_ns()
    dir = cfg.get("dir")
    comp = cfg.get("compiler")
    parent_dir = xat_dirname(dir)
    all_path = xat_path_join(dir, "xa_compiler_all.aln")
    assembled = xat_read_mods_loop(dir, xat_compiler_modules(), None)
    existing = (read_file(all_path) if al_truthy(xat_stat_exists(all_path)) else "")
    if ((not al_equal(existing, "")) and (not al_equal(assembled, existing))):
        return ("Phase 0: 23-module concat != xa_compiler_all.aln (" + str(al_len(assembled)) + " vs " + str(al_len(existing)) + ")")
    else:
        raw_forms = xa_std_parse_lisp(assembled)
        has_mac = xat_forms_has_defmacro(raw_forms)
        bad_mns = (xat_check_defmacro_ns(raw_forms) if al_truthy(has_mac) else None)
        if (not (bad_mns is None)):
            return ("Phase 0 defmacro namespace violation: " + bad_mns)
        else:
            exp_res = ((cons(None, ("Phase 0: missing " + all_path + " (run make assemble first)")) if al_equal(existing, "") else (lambda ex: (lambda rc: (cons(True, xa_std_parse_lisp(nth(1, ex))) if al_num_eq(rc, 0) else cons(None, ("Phase 0 defmacro expansion failed: " + xat_trim(nth(2, ex))))))(nth(0, ex)))(sys_exec([comp, "--call", "xa-expand-program", "--aln-file-arg", all_path, "--format-program"], ""))) if al_truthy(has_mac) else cons(True, raw_forms))
            if (head(exp_res) is None):
                return tail(exp_res)
            else:
                forms = tail(exp_res)
                tnames = xat_collect_type_names_loop(forms, None)
                tdecls = xat_map_put_list({}, tnames)
                arities, names = xat_collect_arities_loop(forms, {}, None, tdecls)
                ndefs = xat_list_len(names)
                dup_defs = xat_find_dup_names_loop(names, {}, None)
                dup_types = xat_find_dup_names_loop(tnames, {}, None)
                issues = xat_static_audit(forms, arities)
                bad_tr = xat_audit_tail_rec(forms)
                bad_ns = xat_append_list(xat_check_ns_loop(names, None), xat_check_type_ns_loop(tnames, None))
                if (not (dup_defs is None)):
                    return ("Phase 0 duplicate def: " + head(dup_defs))
                elif (not (dup_types is None)):
                    return ("Phase 0 duplicate type alias: " + head(dup_types))
                elif (not (issues is None)):
                    return ("Phase 0 static issues (" + str(xat_list_len(issues)) + "): " + string_join(issues, ", "))
                elif (not (bad_tr is None)):
                    return ("Phase 0 non-tail self-rec: " + head(bad_tr))
                elif (not (bad_ns is None)):
                    return ("Phase 0 namespace violation: " + head(bad_ns))
                else:
                    tools_dir = (xat_path_join(parent_dir, "tools") if al_truthy(xat_contains(dir, "/")) else "tools")
                    entries = sys_readdir(tools_dir)
                    sib_map, fcnt = xat_scan_siblings_loop(tools_dir, entries, {}, 0)
                    dups = xat_find_collisions_loop(names, sib_map, None)
                    w12_sc = xat_phase0_wave12_selfcheck()
                    ms = xat_ms_since(t0)
                    if (not (dups is None)):
                        return ("Phase 0 tools/src name collision: " + head(dups))
                    elif (not (w12_sc is None)):
                        return ("Phase 0 Wave 1+2 auditor self-check: " + w12_sc)
                    elif (not (xat_objdump_selfcheck() is None)):
                        return ("Phase 0 objdump sanity self-check: " + xat_objdump_selfcheck())
                    elif (not (xat_check_std_embed_parity(dir) is None)):
                        return xat_check_std_embed_parity(dir)
                    elif (fcnt < 8):
                        return ("Phase 0 tools scan found only " + str(fcnt) + " tools/*.aln files (expected >= 8) in " + tools_dir)
                    else:
                        print(("  [PASS] Phase 0 (" + str(ms) + " ms): " + str(ndefs) + " defuns (" + str(al_len(assembled)) + " B), " + "23-mod==all, stdlib==embed, 0 static, 0 non-tail, xa- ns, 0 src/tools name collisions across " + str(al_len(sib_map)) + " tool defuns (" + str(fcnt) + " tools/*.aln files)"))
                        return None

# Build the serialized IR/data/BSS program exercising x86-64 IR opcodes 0..75 (RIP-rel, SIB, rep-movsq, popcnt, lock atomics, pause).
def xat_ir_test_args_str():
    return format_sexp([[["label", "_start"], ["push", 5], ["mov-rr", 5, 4], ["sub-ri", 4, 64], ["lea-rip", 12, "xa_bss_base"], ["mov-ri", 8, 100], ["mov-ripr", "g_slot", 8], ["mov-rrip", 9, "g_slot"], ["cmp-ri", 9, 100], ["jcc", "ne", "fail_exit"], ["mov-mr", 12, 0, 9], ["mov-rm", 10, 12, 0], ["mov-rr", 13, 12], ["mov-mr", 13, 0, 10], ["mov-rm", 11, 13, 0], ["mov-mr", 5, -8, 11], ["mov-rm", 14, 5, -8], ["mov-mr", 4, 16, 14], ["mov-rm", 15, 4, 16], ["cmp-rr", 15, 8], ["jcc", "ne", "fail_exit"], ["mov-ri", 1, 3], ["mov-ri", 0, 305419896], ["mov-xr32", 12, 1, 0], ["mov-rx32", 2, 12, 1], ["cmp-rr", 2, 0], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 18838586676582], ["mov-xr64", 12, 1, 0], ["mov-rx64", 2, 12, 1], ["cmp-rr", 2, 0], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 0], ["mov-ri", 8, 0], ["mov-ri", 15, 0], ["cmp-rr", 0, 15], ["jcc", "ne", "fail_exit"], ["mov-ri", 3, 7], ["test-ri", 3, 7], ["jcc", "e", "fail_exit"], ["mov-ri", 7, 8], ["test-ri", 7, 7], ["jcc", "ne", "fail_exit"], ["mov-ri", 15, 16], ["test-ri", 15, 7], ["jcc", "ne", "fail_exit"], ["push-i", 7], ["pop", 0], ["cmp-ri", 0, 7], ["jcc", "ne", "fail_exit"], ["push-i", 1000], ["pop", 0], ["cmp-ri", 0, 1000], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 18838586676582], ["mov-mr", 12, 64, 0], ["mov-mr", 12, 72, 0], ["lea-rm", 6, 12, 64], ["lea-rm", 7, 12, 96], ["mov-ri", 1, 2], ["rep-movsq"], ["mov-rm", 2, 12, 104], ["cmp-rr", 2, 0], ["jcc", "ne", "fail_exit"], ["align16"], ["lea-rip", 3, "sum_sq"], ["mov-ri", 7, 10], ["call-r", 3], ["cmp-ri", 0, 385], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, -17], ["cqo"], ["mov-ri", 1, 5], ["idiv-r", 1], ["cmp-ri", 0, -3], ["jcc", "ne", "fail_exit"], ["cmp-ri", 2, -2], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 7], ["shl-ri", 0, 3], ["sar-ri", 0, 1], ["neg-r", 0], ["cmp-ri", 0, -28], ["jcc", "ne", "fail_exit"], ["mov-ri", 8, 21930], ["popcnt-rr", 9, 8], ["cmp-ri", 9, 8], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 10], ["mov-mr", 12, 128, 0], ["mov-ri", 1, 5], ["lock-xadd-mr", 12, 128, 1], ["cmp-ri", 1, 10], ["jcc", "ne", "fail_exit"], ["mov-rm", 0, 12, 128], ["cmp-ri", 0, 15], ["jcc", "ne", "fail_exit"], ["mov-ri", 1, 20], ["lock-xchg-mr", 12, 128, 1], ["cmp-ri", 1, 15], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 20], ["mov-ri", 1, 33], ["lock-cmpxchg-mr", 12, 128, 1], ["jcc", "ne", "fail_exit"], ["mov-rm", 0, 12, 128], ["cmp-ri", 0, 33], ["jcc", "ne", "fail_exit"], ["pause"], ["lea-rip", 6, "msg_ok"], ["mov-ri", 1, 0], ["label", "cp_loop"], ["cmp-ri", 1, 7], ["jcc", "ge", "cp_done"], ["movzx-rx8", 0, 6, 1], ["mov-xr8", 12, 1, 0], ["add-ri", 1, 1], ["jmp", "cp_loop"], ["label", "cp_done"], ["mov-ri", 0, 1], ["mov-ri", 7, 1], ["mov-rr", 6, 12], ["mov-ri", 2, 7], ["syscall"], ["mov-ri", 0, 60], ["mov-ri", 7, 42], ["syscall"], ["label", "fail_exit"], ["mov-ri", 0, 60], ["mov-ri", 7, 1], ["syscall"], ["label", "sum_sq"], ["mov-ri", 0, 0], ["label", "sq_loop"], ["cmp-ri", 7, 0], ["jcc", "le", "sq_done"], ["mov-rr", 1, 7], ["imul-rr", 1, 7], ["add-rr", 0, 1], ["sub-ri", 7, 1], ["jmp", "sq_loop"], ["label", "sq_done"], ["ret"]], [["label", "g_slot"], ["quad-data", 0], ["label", "msg_ok"], ["ascii", "OK:385\n"], ["align8"]], 256])

# Emit GAS assembly for the direct IR opcode test, assemble/link with `as`/`ld`, run it, and check `ldd`/`objdump`.
# !caps: (!io !fs !exec)
def xat_run_ir_gas(comp, args_s, s_p, o_p, gas_bin):
    ok1, out1, err1 = xat_exec_check([comp, "--call", "xa-emit-gas", "--args", args_s, "--raw", "--out", s_p], "", "Phase1 IR xa-emit-gas")
    if (ok1 is None):
        return out1
    else:
        ok2, out2, err2 = xat_exec_check([xat_which("as"), "--64", s_p, "-o", o_p], "", "Phase1 IR as")
        if (ok2 is None):
            return out2
        else:
            ok3, out3, err3 = xat_exec_check([xat_which("ld"), o_p, "-o", gas_bin], "", "Phase1 IR ld")
            if (ok3 is None):
                return out3
            else:
                rg = sys_exec([gas_bin], "")
                if (not (al_num_eq(head(rg), 42) and al_equal(head(tail(rg)), "OK:385\n"))):
                    return ("Phase1 IR GAS bad result rc=" + str(head(rg)) + " out=" + head(tail(rg)))
                else:
                    return xat_first_err([xat_check_ldd_static(gas_bin, "IR GAS"), xat_check_objdump_gas(gas_bin, "IR GAS")])

# Run the direct IR opcode suite on both GAS (when available) and direct ELF64 backends, asserting rc=42 and `OK:385`.
# !caps: (!io !fs !exec)
def xat_run_ir_opcodes(comp, td):
    args_s = xat_ir_test_args_str()
    s_p = xat_path_join(td, "ir_op.s")
    o_p = xat_path_join(td, "ir_op.o")
    gas_bin = xat_path_join(td, "ir_op_gas")
    elf_bin = xat_path_join(td, "ir_op_elf")
    gas_err = (xat_run_ir_gas(comp, args_s, s_p, o_p, gas_bin) if al_truthy(xat_gas_available()) else xat_skip(("as" if al_equal(xat_which("as"), "") else "ld"), "Phase1 IR GAS backend (as/ld)", td))
    if (not (gas_err is None)):
        return gas_err
    else:
        ok4, out4, err4 = xat_exec_check([comp, "--call", "xa-emit-elf-packed", "--args", args_s, "--out-elf", elf_bin], "", "Phase1 IR xa-emit-elf-packed")
        if (ok4 is None):
            return out4
        else:
            re = sys_exec([elf_bin], "")
            if (not (al_num_eq(head(re), 42) and al_equal(head(tail(re)), "OK:385\n"))):
                return ("Phase1 IR ELF64 bad result rc=" + str(head(re)) + " out=" + head(tail(re)))
            else:
                return xat_first_err([xat_check_ldd_static(elf_bin, "IR ELF64"), xat_check_objdump_elf(elf_bin, "IR ELF64")])

# Return the Phase 1 Lisp workload covering mutual/8-arg/higher-order TCO, closures, BigInt divmod, inlining, builtins, and Cheney GC.
def xat_parity_lisp_src():
    return string_join(["(defun g-pairs () '((alpha . 1) (beta . \"two\") (gamma 3 4)))", "(defun sum-to (n acc) (if (<= n 0) acc (sum-to (- n 1) (+ acc n))))", "(defun even-p (n) (if (= n 0) t (odd-p (- n 1))))", "(defun odd-p (n) (if (= n 0) nil (even-p (- n 1))))", "(defun mut-a (n acc) (if (<= n 0) acc (mut-b (- n 1) acc 1)))", "(defun mut-b (n acc step) (if (<= n 0) acc (mut-c (- n 1) (+ acc step) step 2)))", "(defun mut-c (n acc s1 s2) (if (<= n 0) acc (mut-a (- n 1) (+ acc s2))))", "(defun sum8 (a b c d e f g h) (if (<= a 0) (+ b c d e f g h) (sum8 (- a 1) (+ b 1) c d e f g (+ h 2))))", "(defun make-acc (start) (let ((x start)) (list (lambda (d) (+ x d)) (lambda () (let ((inner (lambda (k) (+ x k)))) (funcall inner 10))))))", "(defun test-closures () (let* ((pair (make-acc 5)) (inc (car pair)) (bump (cadr pair)) (a (funcall inc 3)) (b (funcall bump)) (c (apply inc (list 2)))) (list a b c)))", "(defun test-forms () (let ((x 10) (y 20)) (let ((x y) (y x)) (let* ((z (+ x y)) (w (* z 2))) (let ((t 42)) (list x y z w t (cond ((= 1 2) 'no) ((= 2 2) 'yes) (t 'other)) (and 1 2 3) (and 1 nil 3) (or nil nil 99 100) (or nil nil) (progn (+ 100 7) (+ 100 7))))))))", "(defun test-rec-catch-loop (i n acc) (if (< i n) (let ((acc1 (cons i acc)) (i1 (+ i 1))) (if (= i1 15) (return-val (list 'early i1 (length acc1))) (test-rec-catch-loop i1 n acc1))) (list 'done i (length acc))))", "(defun test-rec-catch (n) (catch-return (test-rec-catch-loop 0 n nil)))", "(defun test-divmod () (let ((big1 (+ (* 100000000000000000000 100000000000000000000) 7)) (big2 (+ 100000000000000000000 3)) (m17 -17) (m16 -16) (m1 -1) (p4294 4294967297)) (list (/ m17 5) (mod m17 5) (/ -15 5) (mod -15 5) (/ 17 -5) (mod 17 -5) (/ -17 -5) (mod -17 -5) (/ m17 8) (mod m17 8) (/ m16 8) (mod m16 8) (/ m1 16) (mod m1 16) (/ m1 4294967296) (mod m1 4294967296) (/ p4294 4294967296) (mod p4294 4294967296) (/ m1 1) (mod m1 1) (* 1000000000000000000 1000) (/ big1 16) (mod big1 16) (/ (- big1) 4294967296) (mod (- big1) 4294967296) (/ (- big1) 997) (mod (- big1) 997) (/ big1 big2) (mod big1 big2) (/ (- big1) big2) (mod (- big1) big2) (/ big1 (- big2)) (mod big1 (- big2)) (/ (- big1) (- big2)) (mod (- big1) (- big2)))))", "(defun leaf-get3 (r) (nth 3 r))", "(defun leaf-cmp3 (a b c) (if (and (< a b) (<= b c)) 'sorted 'unsorted))", "(defun leaf-ch (s i) (char-code (string-ref s i)))", "(defun test-opt-edges () (let ((xs '(10 20 30 40 50 60 70 80)) (s1 (string-append \"ab\" \"c\")) (s2 (string-append \"ab\" \"d\")) (e0 (substring \"hi\" 1 1))) (list (leaf-get3 xs) (leaf-get3 '(1 2)) (leaf-get3 nil) (leaf-get3 99) (nth 0 xs) (nth 7 xs) (nth 7 '(1 2)) (nth 0 nil) (leaf-cmp3 1 2 3) (leaf-cmp3 3 2 1) (leaf-ch \"Hello\" 0) (leaf-ch \"Hello\" -1) (char-code (string-ref \"XYZ\" 2)) (string-ref \"XYZ\" 0) (string-ref \"XYZ\" -1) (if (equal s1 \"abc\") 1 0) (if (equal s2 \"abc\") 1 0) (if (equal 42 \"abc\") 1 0) (if (equal e0 \"\") 1 0) (if (equal \"x\" \"\") 1 0) (if (equal (string-ref \"abc\" 1) \"b\") 1 0) (if (equal (string-ref \"abc\" 1) \"c\") 1 0) (if (not (null (pairp xs))) 'yes 'no) (list 1 2 3 4 5 6))))", "(defun fact-tail (n acc) (if (<= n 1) acc (fact-tail (- n 1) (* acc n))))", "(defun test-builtins () (let* ((xs (list 1 2 3 4 5)) (rev (reverse xs)) (app (append '(a b) '(c) '(d e))) (al '((k1 . 10) (\"k2\" . 20) ((1 2) . 30))) (big-ov (+ 1152921504606846975 1)) (demoted (- big-ov 1))) (list (car '(9 8)) (cdr '(9 8)) (cadr '(9 8 7)) (cddr '(9 8 7)) (caar '((5) 6)) (cdar '((5 . 6) 7)) (null nil) (null 0) (not nil) (not t) (pairp '(1)) (symbolp 'foo) (symbolp t) (symbolp nil) (stringp \"hi\") (numberp 42) (numberp (fact-tail 50 1)) (functionp sum-to) (functionp +) (eq 'foo (string-to-symbol \"FOO\")) (eq t (string-to-symbol \"T\")) (equal '((1 \"a\") . 2) (cons (list 1 (string-append \"a\" \"\")) 2)) (length xs) (length \"hello\") (nth 2 xs) (elt xs 3) (elt \"abcd\" 2) rev app (assoc \"k2\" al) (assoc '(1 2) al) (member 3 xs) (string-length \"hello\") (string-ref \"hello\" 1) (substring \"hello world\" 2 7) (string-append \"a\" \"b\" \"c\" \"d\") (string-downcase \"HeLLo!\") (char-code \"A\") (symbol-to-string 'hello) (symbol-to-string nil) (symbol-to-string t) (string-to-number \"-123456789012345678901234567890\") (number-to-string -98765432109876543210987654321) (apply + '(10 20 30 40)) (apply string-append \"x\" '(\"y\" \"z\")) (format-sexp '(a (quote b) \"hi\\n\" (1 . 2))) (= demoted 1152921504606846975) (g-pairs))))", "(defun ho-loop (fn n acc) (if (<= n 0) acc (funcall fn fn (- n 1) (+ acc 1))))", "(defun test-ho-tco (n) (let ((step (lambda (self k a) (if (<= k 0) a (funcall self self (- k 1) (+ a 2)))))) (ho-loop step n 0)))", "(defun inl-val () 100)", "(defun inl-add-g (a) (+ a (inl-val)))", "(defun inl-in-range (n lo hi) (and (>= n lo) (<= n hi)))", "(defun inl-nested (x) (let ((y (* x 3))) (+ (inl-add-g y) 1)))", "(defun inl-hygiene (x) (let ((a 999)) (list a (inl-add-g x))))", "(defun check-dm-one (n) (list (/ n 1) (mod n 1) (/ n 2) (mod n 2) (/ n 3) (mod n 3) (/ n 5) (mod n 5) (/ n 6) (mod n 6) (/ n 7) (mod n 7) (/ n 10) (mod n 10) (/ n 26) (mod n 26) (/ n 997) (mod n 997) (/ n 1000000007) (mod n 1000000007)))", "(defun check-dm-loop (ns acc) (if (null ns) (reverse acc) (check-dm-loop (cdr ns) (cons (check-dm-one (car ns)) acc))))", "(defun test-pass2-opt () (let ((a (list 1 2 3)) (b (string-append \"hi\" \"jit\")) (dm (check-dm-loop (list 0 1 -1 3 -3 5 -5 6 -6 7 -7 10 -10 26 -26 997 -997 1000000007 -1000000007 1152921504606846975 -1152921504606846976 1152921504606846976 -1152921504606846977) nil))) (list (if (inl-in-range 20 5 50) (list b a (inl-nested 20) (inl-hygiene 20)) 'oob) (if (inl-in-range 2 5 50) 'in 'out) dm)))", "(defun gc-build (n acc) (if (<= n 0) acc (gc-build (- n 1) (cons n acc))))", "(defun gc-churn (n) (if (<= n 0) 0 (progn (cons n nil) (gc-churn (- n 1)))))", "(defun gc-sum (xs acc) (if (null xs) acc (gc-sum (cdr xs) (+ acc (car xs)))))", "(defun gc-torture (live-n junk-n) (let ((live (gc-build live-n nil))) (gc-churn junk-n) (gc-sum live 0)))", "(defun run-all-parity () (list (sum-to 10000 0) (even-p 10000) (odd-p 10001) (mut-a 9000 0) (sum8 500 1 2 3 4 5 6 7) (test-closures) (test-forms) (test-rec-catch 50) (test-divmod) (test-opt-edges) (fact-tail 100 1) (test-builtins) (test-ho-tco 5000) (test-pass2-opt)))"], "\n")

# Validate a compiled Phase 1 parity binary: static/objdump checks, 64KB GC stats, 1M/300k/200k TCO runs, and GC torture.
# !caps: (!io !fs-ro !fs-rw !exec)
def xat_verify_parity_bin(bin, label, is_gas):
    e_static = xat_check_ldd_static(bin, label)
    e_dis = (xat_check_objdump_gas(bin, label) if al_truthy(is_gas) else xat_check_objdump_elf(bin, label))
    if (not (e_static is None)):
        return (None, e_static)
    elif (not (e_dis is None)):
        return (None, e_dis)
    else:
        ok1, out1, err1 = xat_exec_check([bin, "--gc-size", "65536", "--gc-stats", "--call", "run-all-parity"], "", (label + " run-all-parity"))
        if (ok1 is None):
            return (None, out1)
        else:
            par_s = xat_rstrip_nl(out1)
            f100 = "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518286253697920827223758251185210916864000000000000000000000000"
            tok_err = xat_check_all_tokens(par_s, ["50005000 t t 9000 1528 (8 15 7)", "(20 10 30 60 42 yes 3 nil 99 nil 107)", "(early 15 15)", "99999999999999999997 16 -99999999999999999998 99999999999999999987 -99999999999999999998 -99999999999999999987 99999999999999999997 -16", f100, "9999", "(\"hijit\" (1 2 3) 161 (999 120)) out"])
            if (not (tok_err is None)):
                return (None, (label + " parity check: " + tok_err))
            elif (not al_truthy(xat_contains(err1, "GC_COLLECTIONS="))):
                return (None, (label + " missing GC_COLLECTIONS"))
            else:
                ok2, out2, err2 = xat_exec_check([bin, "--call", "sum-to", "--args", "(1000000 0)"], "", (label + " sum-to 1M"))
                if ((ok2 is None) or (not al_equal(xat_trim(out2), "500000500000"))):
                    return (None, (label + " sum-to(1M) mismatch: " + out2))
                else:
                    ok3, out3, err3 = xat_exec_check([bin, "--call", "even-p", "--args", "(1000000)"], "", (label + " even-p 1M"))
                    if ((ok3 is None) or (not al_equal(xat_trim(out3), "t"))):
                        return (None, (label + " even-p(1M) mismatch: " + out3))
                    else:
                        ok4, out4, err4 = xat_exec_check([bin, "--call", "mut-a", "--args", "(300000 0)"], "", (label + " mut-a 300k"))
                        if ((ok4 is None) or (not al_equal(xat_trim(out4), "300000"))):
                            return (None, (label + " mut-a(300k) mismatch: " + out4))
                        else:
                            ok5, out5, err5 = xat_exec_check([bin, "--call", "test-ho-tco", "--args", "(200000)"], "", (label + " ho-tco 200k"))
                            if ((ok5 is None) or (not al_equal(xat_trim(out5), "399999"))):
                                return (None, (label + " ho-tco(200k) mismatch: " + out5))
                            else:
                                ok6, out6, err6 = xat_exec_check([bin, "--gc-size", "65536", "--gc-stats", "--call", "gc-torture", "--args", "(1000 100000)"], "", (label + " gc-torture"))
                                if ((ok6 is None) or (not al_equal(xat_trim(out6), "500500"))):
                                    return (None, (label + " gc-torture mismatch: " + out6))
                                else:
                                    gc_n = xat_extract_int_after(err6, "GC_COLLECTIONS=")
                                    if (gc_n < 10):
                                        return (None, (label + " expected >=10 GCs, got " + str(gc_n)))
                                    else:
                                        return (True, par_s)

# Run the optional reference-evaluator oracle on Phase 1 parity output and print the Phase 1 PASS line.
# !caps: (!io !fs !exec)
def xat_phase1_finish(t0, eval_bin, par_lp, oute, gas_on):
    o_err = xat_oracle_check(eval_bin, par_lp, "run-all-parity", "()", oute, "Phase1")
    if (not (o_err is None)):
        return (o_err, "")
    else:
        print(("  [PASS] Phase 1 (" + str(xat_ms_since(t0)) + " ms): " + "IR 0..75 (popcnt/lock/pause) ELF64 rc=42 OK:385" + (" + GAS" if al_truthy(gas_on) else " (GAS backend SKIPPED)") + (", ldd=static, " + xat_objdump_note() + ", ") + ("GAS==ELF64 parity, " if al_truthy(gas_on) else "") + "1M self/mut & 300k/200k TCO, 100!+BigInt divmod, 64KB Cheney GC OK"))
        return (None, oute)

# Verify the direct ELF64 parity binary, assert exact GAS==ELF64 output match when GAS ran, and finish Phase 1.
# !caps: (!io !fs !exec)
def xat_phase1_parity(t0, eval_bin, par_lp, par_elf, gas_on, outg):
    oke, oute = xat_verify_parity_bin(par_elf, "Phase1 ELF64", None)
    if (oke is None):
        return (oute, "")
    elif (al_truthy(gas_on) and (not al_equal(outg, oute))):
        return ("Phase1 GAS != ELF64 parity output!", "")
    else:
        return xat_phase1_finish(t0, eval_bin, par_lp, oute, gas_on)

# Phase 1: run IR opcode tests, compile the parity workload on GAS and ELF64, and check cross-backend/TCO/GC parity.
# !caps: (!io !fs !exec)
def xat_run_phase1(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    ir_err = xat_run_ir_opcodes(comp, td)
    if (not (ir_err is None)):
        return (ir_err, "")
    else:
        par_lp = xat_path_join(td, "parity.aln")
        par_s = xat_path_join(td, "parity.s")
        par_o = xat_path_join(td, "parity.o")
        par_gas = xat_path_join(td, "parity_gas")
        par_elf = xat_path_join(td, "parity_elf")
        gas_on = xat_gas_available()
        write_file(par_lp, xat_parity_lisp_src())
        ce1 = (xat_compile_gas(comp, par_lp, par_s, par_o, par_gas, "Phase1 parity GAS") if al_truthy(gas_on) else xat_skip("as/ld", "Phase1 parity GAS backend", td))
        ce2 = xat_compile_elf(comp, "xa-compile-to-elf-packed", par_lp, par_elf, "Phase1 parity ELF64")
        if (not (ce1 is None)):
            return (ce1, "")
        elif (not (ce2 is None)):
            return (ce2, "")
        elif al_truthy(gas_on):
            okg, outg = xat_verify_parity_bin(par_gas, "Phase1 GAS", True)
            if (okg is None):
                return (outg, "")
            else:
                return xat_phase1_parity(t0, eval_bin, par_lp, par_elf, gas_on, outg)
        else:
            return xat_phase1_parity(t0, eval_bin, par_lp, par_elf, gas_on, "")

# Phase 2: self-compile the compiler in RAW and HEX modes to certify exact Stage-2 == Stage-3 fixed point and optional bijection round-trip.
# !caps: (!io !fs-ro !fs-rw !exec)
def xat_run_phase2(cfg, td):
    t0 = sys_time_ns()
    dir = cfg.get("dir")
    parent_dir = xat_dirname(dir)
    comp = cfg.get("compiler")
    all_path = xat_path_join(dir, "xa_compiler_all.aln")
    s3_raw = xat_path_join(td, "xa_s3_raw")
    s3_hex = xat_path_join(td, "xa_s3_hex")
    ok1, out1, err1 = xat_exec_check([comp, "--gc-stats", "--call", "xa-compile-to-elf-packed", "--aln-file-arg", all_path, "--out-elf", s3_raw], "", "Phase2 Stage3 RAW")
    if (ok1 is None):
        return out1
    else:
        ok2, out2, err2 = xat_exec_check([comp, "--call", "xa-compile-to-elf-hex-str", "--aln-file-arg", all_path, "--out-elf-hex", s3_hex], "", "Phase2 Stage3 HEX")
        if (ok2 is None):
            return out2
        else:
            b_s2 = read_file(comp)
            b_raw = read_file(s3_raw)
            b_hex = read_file(s3_hex)
            if (not al_equal(b_s2, b_raw)):
                return ("Phase 2 FIXED POINT MISMATCH: Stage-2 (" + str(al_len(b_s2)) + " B) != Stage-3 RAW (" + str(al_len(b_raw)) + " B)")
            elif (not al_equal(b_raw, b_hex)):
                return ("Phase 2 HEX MISMATCH: Stage-3 RAW (" + str(al_len(b_raw)) + " B) != Stage-3 HEX (" + str(al_len(b_hex)) + " B)")
            else:
                e_chk = xat_first_err([xat_check_ldd_static(s3_raw, "Stage3 RAW"), xat_check_objdump_elf(s3_raw, "Stage3 RAW")])
                if (not (e_chk is None)):
                    return e_chk
                else:
                    bij_lp = xat_path_join(parent_dir, "en_lisp_bijection.aln")
                    bij_bin = xat_path_join(td, "el_bij_elf")
                    if (not al_truthy(xat_stat_exists(bij_lp))):
                        ms = xat_ms_since(t0)
                        print(("  [PASS] Phase 2 (" + str(ms) + " ms): " + "Stage-2 == Stage-3 RAW == Stage-3 HEX (" + str(al_len(b_raw)) + " B, exact byte-for-byte!), ldd=static, " + xat_objdump_note()))
                        return None
                    else:
                        ce_b = xat_compile_elf(comp, "xa-compile-to-elf-packed", bij_lp, bij_bin, "Phase2 bijection compile")
                        if (not (ce_b is None)):
                            return ce_b
                        else:
                            okb, outb, errb = xat_exec_check([bij_bin, "--call", "el-roundtrip-file", "--arg", all_path, "--raw"], "", "Phase2 el-roundtrip-file")
                            if (okb is None):
                                return outb
                            else:
                                bt = xat_trim(outb)
                                if (not (al_truthy(xat_startswith(bt, "OK ")) and al_truthy(xat_contains(bt, "parens=0")) and al_truthy(xat_contains(bt, "exact=true")))):
                                    return ("Phase 2 bijection failed: " + bt)
                                else:
                                    ms = xat_ms_since(t0)
                                    print(("  [PASS] Phase 2 (" + str(ms) + " ms): " + "Stage-2 == Stage-3 RAW == Stage-3 HEX (" + str(al_len(b_raw)) + " B, exact byte-for-byte!), ldd=static, " + xat_objdump_note() + ", " + "bijection=" + bt))
                                    return None

# Unescape a JSON string literal (`\n`, `\t`, `\r`, `\"`, `\\`) up to its closing quote.
def xat_json_unesc_loop(s, idx, n, acc):
    if (idx >= n):
        return string_join(reverse(acc), "")
    else:
        cc = al_at(s, idx)
        if al_num_eq(cc, 34):
            return string_join(reverse(acc), "")
        elif (al_num_eq(cc, 92) and (al_wrap((idx + 1)) < n)):
            nc = al_at(s, al_wrap((idx + 1)))
            rep = ("\n" if al_num_eq(nc, 110) else ("\t" if al_num_eq(nc, 116) else ("\r" if al_num_eq(nc, 114) else ("\"" if al_num_eq(nc, 34) else ("\\" if al_num_eq(nc, 92) else al_sub(s, al_wrap((idx + 1)), al_wrap((idx + 2))))))))
            return xat_json_unesc_loop(s, al_wrap((idx + 2)), n, cons(rep, acc))
        else:
            return xat_json_unesc_loop(s, al_wrap((idx + 1)), n, cons(al_sub(s, idx, al_wrap((idx + 1))), acc))

# Extract the `H2_stroop_rpn_cipher` prose payload from `hard_cases.json` for the cipher_lang workload.
# !caps: !fs-ro
def xat_extract_h2_prose(json_path):
    raw = read_file(json_path)
    p_id = string_find(raw, "H2_stroop_rpn_cipher", 0)
    if (p_id < 0):
        return None
    else:
        p_pr = string_find(raw, "\"prose\"", p_id)
        if (p_pr < 0):
            return None
        else:
            p_col = string_find(raw, ":", al_wrap((p_pr + 7)))
            if (p_col < 0):
                return None
            else:
                p_q = string_find(raw, "\"", al_wrap((p_col + 1)))
                if (p_q < 0):
                    return None
                else:
                    return xat_json_unesc_loop(raw, al_wrap((p_q + 1)), al_len(raw), None)

# Phase 3: verify W^X `--jit-aln` parity under 64KB GC (plus `self_hosted_v2` and `cipher_lang` AOT==JIT when present).
# !caps: (!io !fs !exec)
def xat_run_phase3(cfg, td, parity_exp):
    t0 = sys_time_ns()
    dir = cfg.get("dir")
    parent_dir = xat_dirname(dir)
    comp = cfg.get("compiler")
    v2_lp = xat_path_join(parent_dir, "self_hosted_v2.aln")
    comp_en = xat_path_join(parent_dir, "composer.en")
    if (not (al_truthy(xat_stat_exists(v2_lp)) and al_truthy(xat_stat_exists(comp_en)))):
        par_lp = xat_path_join(td, "parity.aln")
        ok_pj, out_pj, err_pj = xat_exec_check([comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", par_lp, "--call", "run-all-parity"], "", "Phase3 JIT parity 64KB")
        if (ok_pj is None):
            return out_pj
        elif (not al_equal(xat_rstrip_nl(out_pj), parity_exp)):
            return "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!"
        elif (not al_truthy(xat_contains(err_pj, "GC_COLLECTIONS="))):
            return "Phase 3 W^X JIT parity missing GC_COLLECTIONS"
        else:
            ms = xat_ms_since(t0)
            print(("  [PASS] Phase 3 (" + str(ms) + " ms): " + "W^X JIT parity(64KB GC)==EXACT (standalone Alien mode)"))
            return None
    else:
        v2_bin = xat_path_join(td, "v2_elf")
        ce_v2 = xat_compile_elf(comp, "xa-compile-to-elf-packed", v2_lp, v2_bin, "Phase3 v2 compile")
        if (not (ce_v2 is None)):
            return ce_v2
        else:
            ok_va, out_va, err_va = xat_exec_check([v2_bin, "--call", "parse-english", "--file-arg", comp_en, "--format-program"], "", "Phase3 v2 AOT")
            if (ok_va is None):
                return out_va
            else:
                ok_vj, out_vj, err_vj = xat_exec_check([comp, "--jit-aln", v2_lp, "--call", "parse-english", "--file-arg", comp_en, "--format-program"], "", "Phase3 v2 JIT")
                if (ok_vj is None):
                    return out_vj
                elif ((al_len(out_va) < 1000) or (not al_equal(out_va, out_vj))):
                    return ("Phase 3 self_hosted_v2 AOT!=JIT (" + str(al_len(out_va)) + " vs " + str(al_len(out_vj)) + ")")
                else:
                    cl_lp = xat_path_join(parent_dir, "cipher_lang.aln")
                    cl_bin = xat_path_join(td, "cipher_elf")
                    hc_json = xat_path_join(xat_path_join(xat_path_join(parent_dir, "llm_mysteries"), "hard_tier"), "hard_cases.json")
                    h2_prose = (xat_extract_h2_prose(hc_json) if al_truthy(xat_stat_exists(hc_json)) else None)
                    h2_file = xat_path_join(td, "h2_story.en")
                    if (h2_prose is None):
                        return "Phase 3 failed to extract H2_stroop_rpn_cipher prose from hard_cases.json"
                    else:
                        write_file(h2_file, h2_prose)
                        ce_cl = xat_compile_elf(comp, "xa-compile-to-elf-packed", cl_lp, cl_bin, "Phase3 cipher_lang compile")
                        if (not (ce_cl is None)):
                            return ce_cl
                        else:
                            ok_ca, out_ca, err_ca = xat_exec_check([cl_bin, "--call", "cl-solve-story", "--file-arg", h2_file], "", "Phase3 cipher_lang AOT")
                            if (ok_ca is None):
                                return out_ca
                            else:
                                ok_cj, out_cj, err_cj = xat_exec_check([comp, "--jit-aln", cl_lp, "--call", "cl-solve-story", "--file-arg", h2_file], "", "Phase3 cipher_lang JIT")
                                if (ok_cj is None):
                                    return out_cj
                                elif (not al_equal(out_ca, out_cj)):
                                    return "Phase 3 cipher_lang AOT != W^X JIT!"
                                elif ((not al_truthy(xat_contains(out_ca, "760"))) or (not al_truthy(xat_contains(out_ca, "1350")))):
                                    return ("Phase 3 cipher_lang H2 missing 760/1350: " + xat_trunc(out_ca, 200))
                                else:
                                    par_lp = xat_path_join(td, "parity.aln")
                                    ok_pj, out_pj, err_pj = xat_exec_check([comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", par_lp, "--call", "run-all-parity"], "", "Phase3 JIT parity 64KB")
                                    if (ok_pj is None):
                                        return out_pj
                                    elif (not al_equal(xat_rstrip_nl(out_pj), parity_exp)):
                                        return "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!"
                                    elif (not al_truthy(xat_contains(err_pj, "GC_COLLECTIONS="))):
                                        return "Phase 3 W^X JIT parity missing GC_COLLECTIONS"
                                    else:
                                        ms = xat_ms_since(t0)
                                        print(("  [PASS] Phase 3 (" + str(ms) + " ms): " + "self_hosted_v2(composer.en) AOT==JIT (" + str(al_len(out_va)) + " B), " + "cipher_lang(H2) AOT==JIT (760/1350), " + "W^X JIT parity(64KB GC)==EXACT"))
                                        return None

# Return the Phase 4 codegen workload testing 130-arg calls, 61-bit fixnum overflow, shadowed inlining, and 65-byte qword string equality.
def xat_p3_codegen_src():
    args130 = xat_gen_prefixed_loop("a", 0, 130, None)
    vals130 = xat_gen_range_loop(1, 130, None)
    return string_join(["(defun inl-cmp (x) (and (>= x 10) (<= x 20)))", "(defun inl-add1 (x) (+ x 1))", ("(defun sum130 (" + args130 + ") (+ a0 a69 a70 a110 a129))"), "(defun test-p3-codegen ()", "  (let* ((a 1152921504606846975)", "         (b (- 0 1152921504606846976))", "         (ov1 (+ a 1)) (ov2 (- b 1)) (ov3 (* a 2)) (ov4 (* a a))", "         (c (char-code \"A\")) (l (string-length \"hello world 1234567890\"))", "         (sh1 (let ((x 15)) (let ((x ov1)) (list (> x 10) (< x 20) (inl-cmp x) (+ x 1) (* x 2) (/ x 3) (mod x 3)))))", "         (sh2 (let* ((x 15) (x ov1)) (list (> x 10) (= x ov1) (+ x 0) (* x 1))))", "         (sh3 (list (inl-cmp 15) (inl-cmp 5) (inl-cmp ov1) (inl-add1 a) (inl-add1 41)))", "         (s65 \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdefX\")", "         (s65b (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"X\"))", "         (s65d (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"Y\"))", ("         (r130 (sum130 " + vals130 + ")))"), "    (list ov1 ov2 ov3 ov4 (/ l 3) (mod l 3) (/ c 4) (mod c 4) sh1 sh2 sh3 (equal s65 s65b) (equal s65 s65d) r130)))"], "\n")

# Return the Phase 4 GC workload testing 2-generation write barriers, >6MB direct-tenured strings, and 30k weak-symbol sweeping.
def xat_p3_gc_src():
    return string_join(["(defun make-junk (n acc) (if (<= n 0) acc (make-junk (- n 1) (cons n acc))))", "(defun test-wb-loop (i n prev getter ok)", "  (if (>= i n)", "    (list ok (car prev) (cadr prev))", "    (let* ((fresh (list i (string-append \"v-\" (number-to-string i))))", "           (chk (funcall getter)))", "      (make-junk 60 nil)", "      (let ((ok1 (and ok (and (= (car chk) 0) (equal (cadr chk) \"init\")))))", "        (test-wb-loop (+ i 1) n fresh getter ok1)))))", "(defun test-wb ()", "  (let* ((box (list 0 \"init\"))", "         (getter (lambda () box)))", "    (make-junk 4000 nil)", "    (test-wb-loop 0 1500 box getter t)))", "(defun test-large-loop (i s)", "  (if (< i 20) (test-large-loop (+ i 1) (string-append s s)) s))", "(defun test-large ()", "  (let ((s (test-large-loop 0 \"abcdef\")))", "    (list (string-length s) (substring s 0 6) (substring s 6291450 6291456))))", "(defun test-weak-live (i n acc)", "  (if (< i n)", "    (test-weak-live (+ i 1) n (cons (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string i))) acc))", "    acc))", "(defun test-weak-churn (j n)", "  (if (< j n)", "    (progn (string-to-symbol (string-append \"ephemeral-sym-\" (number-to-string j))) (test-weak-churn (+ j 1) n))", "    nil))", "(defun test-weak-chk (cur k ok)", "  (if (pairp cur)", "    (let* ((sym (car cur))", "           (again (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string k))))", "           (ok1 (and ok (and (symbolp sym) (and (eq sym again) (equal (symbol-to-string sym) (string-append \"live-sym-\" (number-to-string k))))))))", "      (test-weak-chk (cdr cur) (- k 1) ok1))", "    ok))", "(defun test-weak ()", "  (let ((live (test-weak-live 0 10 nil)))", "    (test-weak-churn 0 30000)", "    (let ((ok (test-weak-chk live 9 t)))", "      (list ok (eq (string-to-symbol \"ephemeral-sym-7\") (string-to-symbol \"EPHEMERAL-SYM-7\")) (eq 'imm (string-to-symbol \"IMM\"))))))"], "\n")

# Return the Phase 4 backtrace fixture producing multi-frame `error` and runtime `car` fatal traps.
def xat_p3_bt_src():
    return string_join(["(defun bt-boom (x) (let ((y (+ x 1))) (error \"kaboom\" y)))", "(defun bt-inner (a b c d) (cons a (bt-boom (+ b c d))))", "(defun bt-middle (a b c d) (cons a (bt-inner a b c d)))", "(defun bt-outer (x) (car (bt-middle 0 x 0 0)))", "(defun bt-badcar (x) (cons 1 (car x)))"], "\n")

# Phase 4 part 1: compile and verify the 130-arg / 61-bit overflow / qword-eq codegen fixture against expected output and oracle.
# !caps: (!fs !exec)
def xat_run_phase4_part1(comp, eval_bin, td):
    cg_lp = xat_path_join(td, "p3_codegen.aln")
    cg_bin = xat_path_join(td, "p3_codegen_elf")
    exp_cg = "(1152921504606846976 -1152921504606846977 2305843009213693950 1329227995784915870597964051066650625 7 1 16 1 (t nil nil 1152921504606846977 2305843009213693952 384307168202282325 1) (t t 1152921504606846976 1152921504606846976) (t nil nil 1152921504606846976 42) t nil 383)"
    write_file(cg_lp, xat_p3_codegen_src())
    ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", cg_lp, cg_bin, "Phase4 p3_codegen")
    if (not (ce is None)):
        return ce
    else:
        ok, out, err = xat_exec_check([cg_bin, "--call", "test-p3-codegen"], "", "Phase4 test-p3-codegen")
        if (ok is None):
            return out
        else:
            got = xat_trim(out)
            if (not al_equal(got, exp_cg)):
                return ("Phase4 p3_codegen mismatch:\n  GOT=" + got + "\n  EXP=" + exp_cg)
            else:
                return xat_oracle_check(eval_bin, cg_lp, "test-p3-codegen", "()", got, "Phase4 p3_codegen")

# Phase 4 part 2: verify 2-gen write barriers, 6MB tenured strings, and >=25k swept weak symbols under 64KB GC.
# !caps: (!fs !exec)
def xat_run_phase4_part2(comp, td):
    gc_lp = xat_path_join(td, "p3_gc.aln")
    gc_bin = xat_path_join(td, "p3_gc_elf")
    write_file(gc_lp, xat_p3_gc_src())
    ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", gc_lp, gc_bin, "Phase4 p3_gc")
    if (not (ce is None)):
        return ce
    else:
        ok1, out1, err1 = xat_exec_check([gc_bin, "--call", "test-wb", "--gc-size", "65536", "--gc-stats"], "", "Phase4 test-wb")
        if ((ok1 is None) or (not al_equal(xat_trim(out1), "(t 1499 \"v-1499\")"))):
            return ("Phase4 test-wb failed: " + out1)
        else:
            ok2, out2, err2 = xat_exec_check([gc_bin, "--call", "test-large", "--gc-size", "65536"], "", "Phase4 test-large")
            if ((ok2 is None) or (not al_equal(xat_trim(out2), "(6291456 \"abcdef\" \"abcdef\")"))):
                return ("Phase4 test-large failed: " + out2)
            else:
                ok3, out3, err3 = xat_exec_check([gc_bin, "--call", "test-weak", "--gc-size", "65536", "--gc-stats"], "", "Phase4 test-weak")
                if ((ok3 is None) or (not al_equal(xat_trim(out3), "(t t t)"))):
                    return ("Phase4 test-weak failed: " + out3)
                else:
                    swept = xat_extract_int_after(err3, "WEAK_SWEPT=")
                    if (swept < 25000):
                        return ("Phase4 WEAK_SWEPT too small: " + str(swept))
                    else:
                        return None

# Phase 4 part 3: verify full symbolic stack backtraces on both AOT, W^X JIT, and `rt_fatal` bad-car errors.
# !caps: (!fs !exec)
def xat_run_phase4_part3(comp, td):
    bt_lp = xat_path_join(td, "p3_bt.aln")
    bt_bin = xat_path_join(td, "p3_bt_elf")
    req = ["LispError: kaboom 42", "Backtrace:", "  at bt-boom", "  at bt-inner", "  at bt-middle", "  at bt-outer"]
    write_file(bt_lp, xat_p3_bt_src())
    ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", bt_lp, bt_bin, "Phase4 p3_bt")
    if (not (ce is None)):
        return ce
    else:
        r_aot = sys_exec([bt_bin, "--call", "bt-outer", "--int-arg", "41"], "")
        r_jit = sys_exec([comp, "--jit-aln", bt_lp, "--call", "bt-outer", "--int-arg", "41"], "")
        r_bad = sys_exec([bt_bin, "--call", "bt-badcar", "--int-arg", "42"], "")
        if (not al_num_eq(head(r_aot), 1)):
            return ("Phase4 AOT bt expected rc=1 got " + str(head(r_aot)))
        else:
            ea = xat_check_all_tokens(nth(2, r_aot), req)
            if (not (ea is None)):
                return ("Phase4 AOT bt: " + ea)
            elif (not al_num_eq(head(r_jit), 1)):
                return ("Phase4 JIT bt expected rc=1 got " + str(head(r_jit)))
            else:
                ej = xat_check_all_tokens(nth(2, r_jit), req)
                if (not (ej is None)):
                    return ("Phase4 JIT bt: " + ej)
                elif (not (al_num_eq(head(r_bad), 1) and al_truthy(xat_contains(nth(2, r_bad), "Expected pair")) and al_truthy(xat_contains(nth(2, r_bad), "  at bt-badcar")))):
                    return ("Phase4 rt_fatal badcar mismatch: " + nth(2, r_bad))
                else:
                    return None

# Phase 4 part 4: verify multi-file `--aln-manifest` compilation, wire-compatible `--repl-*` turns, and `--script-file` mode.
# !caps: (!fs !exec)
def xat_run_phase4_part4(comp, td):
    m1 = xat_path_join(td, "m1.aln")
    m2 = xat_path_join(td, "m2.aln")
    man = xat_path_join(td, "manifest.txt")
    repl_bin = xat_path_join(td, "p3_repl_elf")
    sf = xat_path_join(td, "script.txt")
    write_file(m1, "(defun d-init () (cons 0 \"boot\"))\n(defun d-step (cmd st) (let ((n (+ (car st) 1))) (cons n (string-append \"t\" (number-to-string n) \":\" cmd))))\n")
    write_file(m2, "(defun d-reply (st) (cdr st))\n")
    write_file(man, ("# manifest\n" + m1 + "\n\n" + m2 + "\n"))
    okc, outc, errc = xat_exec_check([comp, "--call", "xa-compile-to-elf-packed", "--aln-manifest", man, "--out-elf", repl_bin], "", "Phase4 manifest compile")
    if (okc is None):
        return outc
    else:
        repl_in = "hello\n===ENDTURN===\nline1\nline2\n===ENDTURN===\ndone\n===ENDTURN===\nQUIT\n===ENDTURN===\n"
        repl_exp = "===TURN 1===\nt1:hello\n===END_TURN 1===\n===TURN 2===\nt2:line1\nline2\n===END_TURN 2===\n===TURN 3===\nt3:done\n===END_TURN 3===\n"
        okr, outr, errr = xat_exec_check([repl_bin, "--repl-init", "d-init", "--repl-step", "d-step", "--repl-reply", "d-reply", "--turn-sep", "===ENDTURN===", "--gc-size", "65536", "--gc-stats"], repl_in, "Phase4 --repl-*")
        if (okr is None):
            return outr
        elif (not al_equal(outr, repl_exp)):
            return ("Phase4 --repl-* output mismatch:\nGOT=" + outr + "\nEXP=" + repl_exp)
        else:
            write_file(sf, "# skip\nalpha\nexit\nbeta\n")
            oks, outs, errs = xat_exec_check([repl_bin, "--repl-init", "d-init", "--repl-step", "d-step", "--repl-reply", "d-reply", "--script-file", sf, "--raw"], "", "Phase4 --script-file")
            if (oks is None):
                return outs
            elif (not al_equal(outs, "t1:alpha\n")):
                return ("Phase4 --script-file mismatch: " + outs)
            else:
                return None

# Phase 4 part 5 -- runtime guards: stack overflow -> LispError, CLI flag validation,
# read-file/mmap-file on non-regular files, valid-UTF-8 --trace JSON.
# Return the Phase 4 part 5 fixture covering stack overflows (main/actor/pool/codec), non-regular file I/O, and UTF-8 `--trace` bytes.
def xat_p4g_src():
    return string_join(["(def so-deep (n) (if (= n 0) 0 (+ 1 (so-deep (- n 1)))))", "(def so-ok () (so-deep 1000))", "(def so-run () (so-deep 100000000))", "(def so-worker (parent) !actors (send parent (so-deep 100000000)))", "(def so-actor () !actors (let ((p (spawn so-worker (list (self))))) (progn (monitor p) (recv-timeout 30000))))", "(def so-mk (n acc) (if (= n 0) acc (so-mk (- n 1) (list acc))))", "(def so-send () !actors (progn (send (self) (so-mk 3000000 nil)) 1))", "(def so-pool () !actors (pmap (lambda (i) (so-deep 100000000)) (list 1 2)))", "(def rf-len (p) !fs-ro (len (read-file p)))", "(def mm-len (p) !fs-ro (len (mmap-file p)))", "(def rf-proc (p) !fs-ro (if (> (len (read-file p)) 100) \"proc-ok\" \"proc-bad\"))", "(def mm-proc (p) !fs-ro (if (> (len (mmap-file p)) 100) \"proc-ok\" \"proc-bad\"))", "(def tr-id (s) s)", "(def tr-cases ()", "  (list (tr-id (bytes-u32 1118421825)) (tr-id (bytes-u32 1111589602)) (tr-id (bytes-u32 1111589056))", "        (tr-id (bytes-u32 1098948845)) (tr-id (bytes-u32 1128415733)) (tr-id (bytes-u32 1128415743))", "        (tr-id (bytes-u32 1101824738)) (tr-id (bytes-u32 1128415489)) (tr-id (bytes-u32 2157486064))))"], "\n")

# Execute a Phase 4 guard command under a 300s timeout and assert exact exit code plus required output tokens.
# !caps: !exec
def xat_p4g_run(argv, stdin_str, want_rc, toks, label):
    res = sys_exec(append(["/bin/sh", "-c", "if [ -x /usr/bin/timeout ]; then exec /usr/bin/timeout 300 \"$@\"; else exec \"$@\"; fi", "sh"], argv), stdin_str)
    rc = head(res)
    out = head(tail(res))
    err = nth(2, res)
    if (not al_num_eq(rc, want_rc)):
        return (label + " expected rc=" + str(want_rc) + " got " + str(rc) + " stdout=" + xat_trunc(out, 120) + " stderr=" + xat_trunc(err, 200))
    else:
        miss = xat_check_all_tokens((out + err), toks)
        if (miss is None):
            return None
        else:
            return (label + " " + miss + " in: " + xat_trunc((out + err), 240))

# Verify stack overflow cleanly raises `LispError: Stack overflow` across -O1, -O2, GC64K, JIT, actors, pool workers, and message codec.
# !caps: !exec
def xat_p4g_stack(comp, bin1, bin2, lp):
    return xat_first_err([xat_p4g_run([bin1, "--call", "so-ok"], "", 0, ["1000"], "Phase4 stack ok"), xat_p4g_run([bin1, "--call", "so-run"], "", 1, ["LispError: Stack overflow", "Backtrace:", "  at so-deep"], "Phase4 stack overflow -O1"), xat_p4g_run([bin2, "--call", "so-run"], "", 1, ["LispError: Stack overflow", "  at so-deep"], "Phase4 stack overflow -O2"), xat_p4g_run([bin1, "--gc-size", "65536", "--call", "so-run"], "", 1, ["LispError: Stack overflow"], "Phase4 stack overflow GC64K"), xat_p4g_run([comp, "--jit-aln", lp, "--call", "so-run"], "", 1, ["LispError: Stack overflow", "  at so-deep"], "Phase4 stack overflow JIT"), xat_p4g_run([bin1, "--call", "so-actor"], "", 0, ["down"], "Phase4 stack overflow actor thread (actor dies alone, monitor gets down)"), xat_p4g_run([bin1, "--call", "so-pool"], "", 1, ["LispError: Stack overflow"], "Phase4 stack overflow pool thread"), xat_p4g_run([bin1, "--call", "so-send"], "", 1, ["LispError: Stack overflow"], "Phase4 stack overflow message codec"), xat_p4g_run([comp, "--jit-aln", lp, "--call", "so-send"], "", 1, ["LispError: Stack overflow"], "Phase4 stack overflow message codec JIT")])

# Verify runtime CLI flag validation (`--gc-size`, `--bench`, `--call`, `--args`, `--`, unknown/overflow values).
# !caps: !exec
def xat_p4g_flags(bin):
    return xat_first_err([xat_p4g_run([bin, "--call", "so-ok", "--gc-size", "65536"], "", 0, ["1000"], "Phase4 flags --gc-size 65536"), xat_p4g_run([bin, "--gc-size", "0", "--call", "so-ok"], "", 0, ["1000"], "Phase4 flags --gc-size 0"), xat_p4g_run([bin, "--call", "so-ok", "--bench", "2"], "", 0, ["BENCH_MS"], "Phase4 flags --bench 2"), xat_p4g_run([bin, "--call", "so-ok", "--", "--bogus", "x"], "", 0, ["1000"], "Phase4 flags user args after --"), xat_p4g_run([bin, "--call", "so-ok", "--gc-size", "abc"], "", 2, ["invalid value 'abc' for '--gc-size'"], "Phase4 flags --gc-size abc"), xat_p4g_run([bin, "--call", "so-ok", "--gc-size", "-1"], "", 2, ["invalid value '-1'"], "Phase4 flags --gc-size -1"), xat_p4g_run([bin, "--call", "so-ok", "--gc-size", "1e9"], "", 2, ["invalid value '1e9'"], "Phase4 flags --gc-size 1e9"), xat_p4g_run([bin, "--call", "so-ok", "--gc-size", ""], "", 2, ["invalid value ''"], "Phase4 flags --gc-size empty"), xat_p4g_run([bin, "--call", "so-ok", "--gc-size", "99999999999999999999"], "", 2, ["invalid value"], "Phase4 flags --gc-size overflow"), xat_p4g_run([bin, "--gc-size", "18446744073709551615", "--call", "so-ok", "--", "x"], "", 2, ["invalid value"], "Phase4 flags --gc-size u64max no wrap"), xat_p4g_run([bin, "--gc-size", "9999999999999999999", "--call", "so-ok"], "", 2, ["invalid value"], "Phase4 flags --gc-size 19-digit no mmap crash"), xat_p4g_run([bin, "--call", "so-ok", "--gc-size"], "", 2, ["missing value for '--gc-size'"], "Phase4 flags --gc-size missing"), xat_p4g_run([bin, "--call", "so-ok", "--bench", "x"], "", 2, ["invalid value 'x' for '--bench'"], "Phase4 flags --bench bad"), xat_p4g_run([bin, "--call", "so-ok", "--bench"], "", 2, ["missing value for '--bench'"], "Phase4 flags --bench missing"), xat_p4g_run([bin, "--call"], "", 2, ["missing value for '--call'"], "Phase4 flags --call missing"), xat_p4g_run([bin, "--call", "so-ok", "--args"], "", 2, ["missing value for '--args'"], "Phase4 flags --args missing"), xat_p4g_run([bin, "--call", "so-ok", "--bogus"], "", 2, ["unknown option '--bogus'", "usage:"], "Phase4 flags unknown option"), xat_p4g_run([bin, "--call", "so-ok", "stray"], "", 2, ["unknown option 'stray'"], "Phase4 flags stray argument")])

# Verify `read-file` and `mmap-file` behavior on regular files, pipes, `/proc/self/status`, `/dev/zero`, and directories.
# !caps: (!fs !exec)
def xat_p4g_files(bin, td):
    reg = xat_path_join(td, "p4g_reg.txt")
    emp = xat_path_join(td, "p4g_empty.txt")
    write_file(reg, "hello")
    write_file(emp, "")
    return xat_first_err([xat_p4g_run([bin, "--call", "rf-len", "--args", ("(\"" + reg + "\")")], "", 0, ["5"], "Phase4 read-file regular"), xat_p4g_run([bin, "--call", "rf-len", "--args", ("(\"" + emp + "\")")], "", 0, ["0"], "Phase4 read-file empty regular"), xat_p4g_run([bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"], "hello\nworld", 0, ["11"], "Phase4 read-file pipe /dev/stdin"), xat_p4g_run([bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"], "", 0, ["0"], "Phase4 read-file empty pipe"), xat_p4g_run([bin, "--call", "rf-proc", "--args", "(\"/proc/self/status\")"], "", 0, ["proc-ok"], "Phase4 read-file /proc size 0"), xat_p4g_run([bin, "--call", "rf-len", "--args", "(\"/dev/zero\")"], "", 1, ["67108864-byte limit"], "Phase4 read-file /dev/zero capped"), xat_p4g_run([bin, "--call", "rf-len", "--args", ("(\"" + td + "\")")], "", 1, ["File I/O error"], "Phase4 read-file directory"), xat_p4g_run([bin, "--call", "mm-len", "--args", ("(\"" + reg + "\")")], "", 0, ["5"], "Phase4 mmap-file regular"), xat_p4g_run([bin, "--call", "mm-len", "--args", ("(\"" + emp + "\")")], "", 0, ["0"], "Phase4 mmap-file empty regular"), xat_p4g_run([bin, "--call", "mm-proc", "--args", "(\"/proc/self/status\")"], "", 0, ["proc-ok"], "Phase4 mmap-file /proc falls back to read"), xat_p4g_run([bin, "--call", "mm-len", "--args", "(\"/dev/zero\")"], "", 1, ["mmap-file: not a regular file"], "Phase4 mmap-file /dev/zero rejected"), xat_p4g_run([bin, "--call", "mm-len", "--args", "(\"/dev/stdin\")"], "abc", 1, ["mmap-file: not a regular file"], "Phase4 mmap-file pipe rejected"), xat_p4g_run([bin, "--call", "mm-len", "--args", ("(\"" + td + "\")")], "", 1, ["mmap-file: not a regular file"], "Phase4 mmap-file directory rejected")])

# Verify `--trace` JSON escapes invalid UTF-8 bytes in values and function names and composes with `(export)` and `--shake`.
# !caps: (!fs !exec)
def xat_p4g_trace(cli_bin, comp, lp, td):
    exp_p = xat_path_join(td, "p4g_tr_exp.aln")
    fn_p = xat_path_join(td, "p4g_tr_fn.aln")
    bad_fn = ("f" + al_sub(bytes_u32(255), 0, 1))
    _w1 = write_file(exp_p, "(export tr-exp)\n(def tr-exp (x) (+ x 1))\n")
    _w2 = write_file(fn_p, ("(def " + bad_fn + " () 7)\n(def tr-run () (" + bad_fn + "))\n"))
    res = sys_exec([cli_bin, "--compiler", comp, "--file", lp, "--trace", "tr-id", "--run", "tr-cases"], "")
    err = nth(2, res)
    if (not al_num_eq(head(res), 0)):
        return ("Phase4 --trace JSON run failed rc=" + str(head(res)) + " " + xat_trunc(err, 200))
    else:
        miss = xat_check_all_tokens(err, ["TRACE {\"fn\":\"tr-id\"", "\\u00e2\\u0082AB", "\\u00c0\\u0080AB", "\\u00ed\\u00a0\\u0080A", "\\u00f5ABC", "\\u00ffABC", "\\u0001ABC", bytes_u32(1118421825), bytes_u32(1101824738), bytes_u32(2157486064)])
        if (not (miss is None)):
            return ("Phase4 --trace JSON " + miss + " in: " + xat_trunc(err, 300))
        elif (al_truthy(xat_contains(err, bytes_u32(1128415743))) or al_truthy(xat_contains(err, bytes_u32(1111589602))) or al_truthy(xat_contains(err, bytes_u32(1111589056))) or al_truthy(xat_contains(err, bytes_u32(1098948845))) or al_truthy(xat_contains(err, bytes_u32(1128415733)))):
            return "Phase4 --trace JSON leaked raw invalid UTF-8 bytes"
        else:
            return xat_first_err([xat_p4g_run([cli_bin, "--compiler", comp, "--file", exp_p, "--trace", "tr-exp", "--run", "tr-exp", "--args", "(41)"], "", 0, ["42", "TRACE {\"fn\":\"tr-exp\""], "Phase4 --trace + (export)"), xat_p4g_run([cli_bin, "--compiler", comp, "--file", exp_p, "--shake", "--trace", "tr-exp", "--run", "tr-exp", "--args", "(41)"], "", 0, ["42", "TRACE {\"fn\":\"tr-exp\""], "Phase4 --trace + --shake"), (lambda rfn: (("Phase4 --trace invalid-UTF8 fn name failed rc=" + str(head(rfn)) + " " + xat_trunc(nth(2, rfn), 200)) if (not al_num_eq(head(rfn), 0)) else (("Phase4 --trace invalid-UTF8 fn name leaked raw bytes: " + xat_trunc(nth(2, rfn), 200)) if ((not al_truthy(xat_contains(nth(2, rfn), "TRACE {\"fn\":\"f\\u00ff\""))) or al_truthy(xat_contains(nth(2, rfn), bad_fn))) else None)))(sys_exec([cli_bin, "--compiler", comp, "--file", fn_p, "--trace", "*", "--run", "tr-run"], ""))])

# Phase 4 part 5: compile the runtime-guards fixture at -O1/-O2 and run stack, flag, file-I/O, and trace-JSON checks.
# !caps: (!fs !exec)
def xat_run_phase4_part5(cli_bin, comp, td):
    lp = xat_path_join(td, "p4g_guards.aln")
    b1 = xat_path_join(td, "p4g_o1")
    b2 = xat_path_join(td, "p4g_o2")
    write_file(lp, xat_p4g_src())
    c1 = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, b1, "Phase4 guards -O1")
    if (not (c1 is None)):
        return c1
    else:
        c2 = xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, b2, "Phase4 guards -O2")
        if (not (c2 is None)):
            return c2
        else:
            return xat_first_err([xat_p4g_stack(comp, b1, b2, lp), xat_p4g_flags(b1), xat_p4g_files(b1, td), xat_p4g_trace(cli_bin, comp, lp, td)])

# Phase 4: run all 5 Pass-3 runtime, GC, backtrace, manifest/REPL, and runtime-guard verification parts.
# !caps: (!io !fs !exec)
def xat_run_phase4(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    e = xat_first_err([xat_run_phase4_part1(comp, eval_bin, td), xat_run_phase4_part2(comp, td), xat_run_phase4_part3(comp, td), xat_run_phase4_part4(comp, td), xat_run_phase4_part5(cfg.get("cli"), comp, td)])
    if (not (e is None)):
        return e
    else:
        ms = xat_ms_since(t0)
        print(("  [PASS] Phase 4 (" + str(ms) + " ms): " + "Pass-3 130-arg+61b overflow+qword eq, 2-Gen WB+>6MB tenured+30k weak-sym, " + "real backtraces AOT+JIT+fatal, --aln-manifest & --repl-*, stack-overflow LispError, runtime flag validation, non-regular read-file/mmap-file, UTF-8-safe --trace OK"))
        return None

# Return the Phase 5 pure-by-default dialect fixture exercising vectors, `values`/`mv-let`, `fx*`, `case`, HAMT maps, and byte ops.
def xat_p5_dialect_src(bytes_out):
    return string_join(["(defun p5-vec (v)", "  (let* ((a #(10 20 30)) (b (vec 1 2 3 4)) (c (vec-set b 2 99)) (d (vec-set c -1 77))", "         (e '#(foo #(1 \"bar\") (x y))))", "    (list (vecp a) (vecp #()) (vecp '(1)) (vec-len a) (length b) (elt b 2)", "          (vec-ref a -1) (vec-ref b 2) (vec-ref c 2) (vec-ref d 3)", "          (equal a v) (equal b c) (format-sexp e) (format-sexp (list a #())))))", "(defun p5-ret2 (a b) (values (fx+ a b) (fx- a b)))", "(defun p5-ret8 (x) (values x (fx+ x 1) (fx+ x 2) (fx+ x 3) (fx+ x 4) (fx+ x 5) (fx+ x 6) (fx+ x 7)))", "(defun p5-mv-tco (n a b) (if (fx= n 0) (values a b (fx+ a b)) (p5-mv-tco (fx- n 1) b (fx+ a b))))", "(defun p5-mv-catch (k) (catch-return (progn (if (fx= k 1) (return-val (values 11 22 33)) nil) (values 44 55 66))))", "(defun p5-prod6-mv (a b c d e f) (values (fx+ a b) (fx+ c d) (fx+ e f) f))", "(defun p5-prod6-one (a b c d e f) (fx+ (fx+ a b) (fx+ (fx+ c d) (fx+ e (fx* f 100)))))", "(defun p5-prod8-mv (a b c d e f g h) (values (fx+ a f) (fx+ g h) f h))", "(defun p5-mv ()", "  (list", "    (mv-let (a b c) (p5-ret2 10 3) (list a b c))", "    (mv-let (a b) (values) (list a b))", "    (mv-let (a b) (let ((x (p5-ret2 10 3))) 99) (list a b))", "    (mv-let (v0 v1 v2 v3 v4 v5 v6 v7 v8) (p5-ret8 10) (list v0 v1 v2 v3 v4 v5 v6 v7 v8))", "    (mv-let (x y z) (p5-mv-tco 8 1 2) (list x y z))", "    (mv-let (x y z) (p5-mv-catch 1) (list x y z))", "    (mv-let (x y z) (p5-mv-catch 0) (list x y z))", "    (let ((f (lambda (u) (values (fx* u 2) (fx* u 3)))))", "      (mv-let (p q) (funcall f 7) (mv-let (r s) (apply f '(9)) (list p q r s))))", "    (mv-let (x y z w) (p5-prod6-mv 1 2 3 4 5 99) (list x y z w))", "    (mv-let (x y) (p5-prod6-one 1 2 3 4 5 7) (list x y))", "    (mv-let (p q r s) (p5-prod8-mv 10 20 30 40 50 60 70 80) (list p q r s))))", "(defun p5-fx (a b)", "  (list (fx+ a b) (fx- a b) (fx- a) (fx* a b) (fx/ a b) (fxmod a b)", "        (fxand a b) (fxor a b) (fxxor a b) (fxshl a 3) (fxshr a 2)", "        (fxshl a (fxand b 7)) (fxshr a (fxand b 7))", "        (if (fx< a b) 1 0) (if (fx<= a b) 1 0) (if (fx= a b) 1 0)", "        (funcall fx- a) (funcall fx- a b) (funcall fx/ a b) (funcall fxmod a b)))", "(defun p5-case-i (k) (case k ((-2 -1) \"neg\") (0 \"z\") (1 \"one\") (3 \"three\") (5 \"five\") (else \"other\")))", "(defun p5-case-s (s) (case s ((a b) 1) (\"hi\" 2) (t 9)))", "(defun p5-case () (list (p5-case-i -2) (p5-case-i 0) (p5-case-i 2) (p5-case-i 5) (p5-case-i \"x\") (p5-case-s 'b) (p5-case-s \"hi\") (p5-case-s 'z)))", "(defun p5-map-build (i n m) (if (fx>= i n) m (p5-map-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))", "(defun p5-map-build-rev (i m) (if (fx< i 0) m (p5-map-build-rev (fx- i 1) (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))", "(defun p5-map (n)", "  (let* ((m0 (make-map)) (m1 (p5-map-build 0 n m0)) (m1r (p5-map-build-rev (fx- n 1) m0))", "         (m2 (map-put (map-put (map-put (map-del m1 \"k0\") \"nil-v\" nil) #(1 2) 888) '(p q) 999))", "         (m3 (map-put m0 m1 \"nested-ok\")))", "    (list (mapp m0) (mapp '(1)) (map-len m0) (map-len m1) (map-len m2)", "          (equal m1 m1r) (equal m1 m2)", "          (map-has m1 \"k0\") (map-has m2 \"k0\") (map-has m2 \"nil-v\") (map-get m2 \"nil-v\")", "          (map-get m2 \"k1\") (map-get m2 #(1 2)) (map-get m2 '(p q)) (map-get m3 m1r)", "          (length (map-keys m2)) (format-sexp m0) (format-sexp m1))))", "(defun p5-bytes-str () !fs", "  (let* ((raw (bytes-concat (list (bytes-byte 65) \"bc\" (bytes-u32 0) (bytes-u64 287454020))))", "         (s (bytes-patch-u32 raw 3 1145258561)))", "    (list (string-length raw) (string-length s) (char-code-at raw 3) (char-code-at s 3)", "          (substring s 0 7) (char-code-at s 0) (char-code-at s -1)", "          (string-eq-at \"abcdefghijklmnop\" 0 \"abcdefghijkl\")", "          (string-find \"hello world\" \"world\" 0)", "          (string-find \"hello world\" \"zzz\" 0)", "          (string-join '(\"x\" \"yy\" \"z\") \"-\")", ("          (bytes-write-file s \"" + bytes_out + "\" 493))))")], "\n")

# Verify every Phase 5 dialect call produces identical expected output across AOT, GC64K, W^X JIT, and reference evaluator.
# !caps: (!fs-ro !exec)
def xat_check_p5_calls(comp, eval_bin, lp, bp, calls):
    if (calls is None):
        return None
    else:
        c = head(calls)
        fn = head(c)
        astr = head(tail(c))
        exp = nth(2, c)
        ok1, out1, err1 = xat_exec_check([bp, "--call", fn, "--args", astr], "", ("P5 AOT " + fn))
        if ((ok1 is None) or (not al_equal(xat_trim(out1), exp))):
            return ("Phase5 AOT " + fn + astr + " mismatch:\n  GOT=" + xat_trim(out1) + "\n  EXP=" + exp)
        else:
            ok2, out2, err2 = xat_exec_check([bp, "--gc-size", "65536", "--call", fn, "--args", astr], "", ("P5 GC64K " + fn))
            if ((ok2 is None) or (not al_equal(xat_trim(out2), exp))):
                return ("Phase5 GC64K " + fn + astr + " mismatch:\n  GOT=" + xat_trim(out2) + "\n  EXP=" + exp)
            else:
                ok3, out3, err3 = xat_exec_check([comp, "--jit-aln", lp, "--call", fn, "--args", astr], "", ("P5 JIT " + fn))
                if ((ok3 is None) or (not al_equal(xat_trim(out3), exp))):
                    return ("Phase5 JIT " + fn + astr + " mismatch:\n  GOT=" + xat_trim(out3) + "\n  EXP=" + exp)
                else:
                    oe = xat_oracle_check(eval_bin, lp, fn, astr, exp, ("Phase5 " + fn))
                    if (not (oe is None)):
                        return oe
                    else:
                        return xat_check_p5_calls(comp, eval_bin, lp, bp, tail(calls))

# Phase 5 dialect check: compile and cross-verify pure dialect builtins and `bytes-write-file` mode 0755.
# !caps: (!fs !exec)
def xat_run_phase5_dialect(comp, eval_bin, td):
    bytes_out = xat_path_join(td, "p5_bytes_out.bin")
    lp = xat_path_join(td, "p5_dialect.aln")
    bp = xat_path_join(td, "p5_dialect_elf")
    write_file(lp, xat_p5_dialect_src(bytes_out))
    ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "Phase5 dialect")
    if (not (ce is None)):
        return ce
    else:
        err_calls = xat_check_p5_calls(comp, eval_bin, lp, bp, [["p5-vec", "(#(10 20 30))", "(t t nil 3 4 3 30 3 99 77 t nil \"#(foo #(1 \\\"bar\\\") (x y))\" \"(#(10 20 30) #())\")"], ["p5-mv", "()", "((13 7 nil) (nil nil) (99 nil) (10 11 12 13 14 15 16 17 nil) (55 89 144) (11 22 33) (44 55 66) (14 21 18 27) (3 7 104 99) (715 nil) (70 150 60 80))"], ["p5-fx", "(-17 5)", "(-12 -22 17 -85 -4 3 5 -17 -22 -136 -5 -544 -1 1 1 0 17 -22 -4 3)"], ["p5-fx", "(17 -5)", "(12 22 -17 -85 -4 -3 17 -5 -22 136 4 136 2 0 0 0 -17 22 -4 -3)"], ["p5-case", "()", "(\"neg\" \"z\" \"other\" \"five\" \"other\" 1 2 9)"], ["p5-map", "(150)", "(t nil 0 150 152 t nil t nil t nil (1 1) 888 999 \"nested-ok\" 152 \"#<map:0>\" \"#<map:150>\")"], ["p5-bytes-str", "()", "(15 15 0 65 \"AbcABCD\" 65 0 t 6 -1 \"x-yy-z\" t)"]])
        if (not (err_calls is None)):
            return err_calls
        else:
            st = sys_stat(bytes_out)
            if ((st is None) or (not al_num_eq((nth(2, st) & 511), 493))):
                return "Phase5 bytes-write-file mode != 0o755 (493)"
            else:
                return None

# Verify pure-by-default compilation rejects legacy imperative constructs (`defvar`, `setq`, `while`, `!pure`) with expected errors.
# !caps: (!fs !exec)
def xat_check_pure_rejects(comp, td, cases):
    if (cases is None):
        return None
    else:
        c = head(cases)
        lbl = head(c)
        src = head(tail(c))
        tok = nth(2, c)
        lp = xat_path_join(td, ("p5_bad_" + lbl + ".aln"))
        bp = xat_path_join(td, ("p5_bad_" + lbl + "_elf"))
        write_file(lp, src)
        res = sys_exec([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp], "")
        rc = head(res)
        err = nth(2, res)
        if (al_num_eq(rc, 0) or (not al_truthy(xat_contains(err, tok)))):
            return ("Phase5 pure-by-default did not reject " + lbl + " (want " + tok + "): rc=" + str(rc) + " err=" + err)
        else:
            return xat_check_pure_rejects(comp, td, tail(cases))

# Phase 5 tooling check: verify `--shake`, `--profile`, `xa-jit-call` GC evacuation, and `--compile-daemon`.
# !caps: (!fs !exec)
def xat_run_phase5_tools(comp, td):
    sh_lp = xat_path_join(td, "p5_shake.aln")
    sh_bp = xat_path_join(td, "p5_shake_elf")
    pr_bp = xat_path_join(td, "p5_prof_elf")
    jc_lp = xat_path_join(td, "p5_jitcall.aln")
    dm_lp = xat_path_join(td, "p5_dm.aln")
    dm_bp = xat_path_join(td, "p5_dm_elf")
    write_file(sh_lp, "(export entry)\n(defun-local loop-sum (n acc) (if (<= n 0) acc (loop-sum (- n 1) (+ acc n))))\n(defun dead-fn (x) \"DEAD_SHAKEN_MARKER\")\n(defun entry (n) (loop-sum (+ n 0) 0))\n")
    ce1 = xat_compile_elf(comp, "xa-compile-to-elf-shaken", sh_lp, sh_bp, "Phase5 --shake")
    if (not (ce1 is None)):
        return ce1
    else:
        ok1, out1, err1 = xat_exec_check([sh_bp, "--call", "entry", "--args", "(100)"], "", "Phase5 shaken entry")
        if ((ok1 is None) or (not al_equal(xat_trim(out1), "5050"))):
            return ("Phase5 shaken entry mismatch: " + out1)
        else:
            r_dead = sys_exec([sh_bp, "--call", "dead-fn", "--args", "(1)"], "")
            if al_num_eq(head(r_dead), 0):
                return "Phase5 shaken dead-fn should fail!"
            elif al_truthy(xat_contains(read_file(sh_bp), "DEAD_SHAKEN_MARKER")):
                return "Phase5 DEAD_SHAKEN_MARKER still in shaken binary!"
            else:
                ce2 = xat_compile_elf(comp, "xa-compile-to-elf-profiled", sh_lp, pr_bp, "Phase5 --profile")
                if (not (ce2 is None)):
                    return ce2
                else:
                    ok2, out2, err2 = xat_exec_check([pr_bp, "--profile", "--call", "entry", "--args", "(200)"], "", "Phase5 profile run")
                    if ((ok2 is None) or (not al_equal(xat_trim(out2), "20100")) or (not al_truthy(xat_contains(err2, "PROFILE_TOP:"))) or (not al_truthy(xat_contains(err2, "loop-sum calls=1 ")))):
                        return ("Phase5 --profile mismatch out=" + out2 + " err=" + err2)
                    else:
                        write_file(jc_lp, ("(defun churn-jc (i g) (if (fx< i 3000) (churn-jc (fx+ i 1) (cons i g)) g))\n" + "(defun run-jc () !jit (let ((r (xa-jit-call '((defun mk (n) (list (fx+ n 1) \"jit-evac-ok\" (vec \"vstr\" n) (map-put (make-map) 'k n)))) \"mk\" '(41))) (_c (churn-jc 0 nil))) (list (nth 0 r) (nth 1 r) (nth 2 r) (map-get (nth 3 r) 'k))))\n"))
                        ok3, out3, err3 = xat_exec_check([comp, "--gc-size", "65536", "--jit-aln", jc_lp, "--call", "run-jc"], "", "Phase5 xa-jit-call")
                        if ((ok3 is None) or (not al_equal(xat_trim(out3), "(42 \"jit-evac-ok\" #(\"vstr\" 41) 41)"))):
                            return ("Phase5 xa-jit-call evac mismatch: " + out3)
                        else:
                            write_file(dm_lp, "(defun sq (x) (fx* x x))\n")
                            ok4, out4, err4 = xat_exec_check([comp, "--compile-daemon"], ("file\t" + dm_lp + "\t" + dm_bp + "\nquit\n"), "Phase5 --compile-daemon")
                            if ((ok4 is None) or (not al_truthy(xat_contains(out4, ("OK " + dm_bp))))):
                                return ("Phase5 --compile-daemon failed: " + out4)
                            else:
                                ok5, out5, err5 = xat_exec_check([dm_bp, "--call", "sq", "--args", "(11)"], "", "Phase5 daemon binary")
                                if ((ok5 is None) or (not al_equal(xat_trim(out5), "121"))):
                                    return ("Phase5 daemon sq(11) mismatch: " + out5)
                                else:
                                    return None

# Return the Phase 5 actor fixture covering spawn/send/recv/monitor, 2500-hop ring, nested closure capture safety, and 1MiB zero-copy.
def xat_p5_actors_src():
    return string_join(["(defun p5-worker-sq (parent id n) !actors (send parent (vec id (self) (map-put (map-put (make-map) 'id id) 'val (* n n)))))", "(defun p5-collect (k acc) !actors (if (fx<= k 0) acc (p5-collect (fx- k 1) (cons (recv) acc))))", "(defun p5-sum-vals (xs acc) (if (null xs) acc (p5-sum-vals (cdr xs) (+ acc (map-get (vec-ref (car xs) 2) 'val)))))", "(defun p5-actors () (!net !actors)", "  (let* ((me (self))", "         (p1 (spawn p5-worker-sq (list me 1 11)))", "         (p2 (spawn p5-worker-sq (list me 2 12)))", "         (p3 (spawn p5-worker-sq (list me 3 13)))", "         (p4 (spawn p5-worker-sq (list me 4 14)))", "         (res (p5-collect 4 nil))", "         (to0 (recv-timeout 10))", "         (mon-dead (progn (monitor (make-pid 0 99999)) (recv)))", "         (p5 (spawn (lambda (par) (progn (recv) (send par 'hi-mon))) (list me)))", "         (_m (monitor p5)) (_go (send p5 'go))", "         (mA (recv)) (mB (recv))", "         (got-hi (or (equal mA 'hi-mon) (equal mB 'hi-mon)))", "         (got-down (or (and (pairp mA) (eq (car mA) 'down) (eq (nth 2 mA) 'normal))", "                       (and (pairp mB) (eq (car mB) 'down) (eq (nth 2 mB) 'normal))))", "         (_s (send me 'queued))", "         (to1 (recv-timeout 50)))", "    (list (pidp me) (pidp p1) (pidp 42) (p5-sum-vals res 0) to0", "          (list (car mon-dead) (nth 2 mon-dead)) got-hi got-down to1)))", "(defun p5-ring-hop (next rem) !actors (if (fx<= rem 0) nil (let ((x (recv))) (send next (fx+ x 1)) (p5-ring-hop next (fx- rem 1)))))", "(defun p5-ring-drv (t0 k acc) !actors (if (fx<= k 0) acc (progn (send t0 acc) (p5-ring-drv t0 (fx- k 1) (recv)))))", "(defun p5-ring () !actors (let* ((me (self)) (p (spawn p5-ring-hop (list me 2500)))) (p5-ring-drv p 2500 0)))", "(defun p5-capture-list (n acc)", "  (if (fx<= n 0) acc (p5-capture-list (fx- n 1) (cons n acc))))", "(defun p5-capture-grandchild (me a holder) !actors", "  (recv)", "  (send me (list (eq a (at holder 0)) (car a) (len (p5-capture-list 12000 nil)))))", "(defun p5-capture-nested () !actors", "  (let* ((me (self)) (a (p5-capture-list 6000 nil)) (holder (vec a))", "         (p (spawn (lambda ()", "              (recv)", "              (send me (spawn (lambda () (p5-capture-grandchild me a holder)) nil))) nil)))", "    (monitor p) (send p 'go)", "    (let ((child (recv-timeout 2000)) (down (recv-timeout 2000)))", "      (if (and (eq (car child) 'ok) (pidp (cdr child)) (eq (nth 3 down) 'normal))", "        (progn (send (cdr child) 'go) (recv-timeout 2000))", "        (list child down)))))", "(defun p5-capture-repeat (n a holder) !actors", "  (if (fx<= n 0) 'capture-ok", "    (let* ((me (self)) (p (spawn (lambda ()", "              (recv) (send me (eq a (at holder 0)))) nil)))", "      (monitor p) (send p 'go)", "      (let ((same (recv-timeout 2000)) (down (recv-timeout 2000)))", "        (if (and (equal same '(ok . t)) (eq (nth 3 down) 'normal))", "          (p5-capture-repeat (fx- n 1) a holder)", "          (list same down))))))", "(defun p5-capture-decode () !actors", "  (let* ((me (self)) (a (p5-capture-list 1000 nil)) (holder (vec a))", "         (args (p5-capture-list 14000 nil)))", "    (spawn (lambda (xs)", "      (send me (list (eq a (at holder 0)) (car a) (len xs) (at xs 13999))))", "      (list args))", "    (recv-timeout 2000)))", "(defun p5-statm-space (s i)", "  (if (fx= (at s i) 32) i (p5-statm-space s (fx+ i 1))))", "(defun p5-vm-pages () !fs-ro", "  (let ((s (read-file \"/proc/self/statm\"))) (int (sub s 0 (p5-statm-space s 0)))))", "(defun p5-captures () (!actors !fs-ro)", "  (let* ((nested (p5-capture-nested)) (decoded (p5-capture-decode))", "         (a (p5-capture-list 4500 nil)) (holder (vec a))", "         (warm (p5-capture-repeat 5 a holder)) (_ (recv-timeout 20)) (before (p5-vm-pages))", "         (repeat (p5-capture-repeat 180 a holder)) (_ (recv-timeout 20))", "         (growth (fx- (p5-vm-pages) before)))", "    (list nested decoded warm repeat (fx< growth 4096))))", "(defun p5-dbl (s k) (if (fx<= k 0) s (p5-dbl (string-append s s) (fx- k 1))))", "(defun p5-echo-bin (par) !actors (let ((b (recv))) (send par (list (string-length b) (char-code-at b 0) (char-code-at b -1) b))))", "(defun p5-zerocopy () !actors", "  (let* ((me (self)) (big (p5-dbl \"ABCDEFGH\" 17)) (_ (send me big)) (sb (recv))", "         (w1 (spawn p5-echo-bin (list me))) (w2 (spawn p5-echo-bin (list me))))", "    (send w1 sb) (send w2 sb)", "    (let* ((r1 (recv)) (r2 (recv)) (b1 (nth 3 r1)) (b2 (nth 3 r2)))", "      (list (car r1) (cadr r1) (nth 2 r1) (eq sb b1) (eq b1 b2) (equal b1 big)))))"], "\n")

# Background actor spawning a JIT Node-1 TCP server process and forwarding its exit result to the test coordinator.
# !caps: (!actors !exec)
def xat_tcp_n1_worker(parent, comp, n1_lp):
    return send(parent, sys_exec([comp, "--jit-aln", n1_lp, "--call", "run-n1"], ""))

# Run the closure-capture GC/VM-growth actor check under 64KB GC to verify captures survive parent exit without leaking memory.
# !caps: !exec
def xat_check_p5_actor_captures(bin):
    ok, out, err = xat_exec_check([bin, "--gc-size", "65536", "--call", "p5-captures"], "", "Phase5 closure captures")
    if (ok is None):
        return out
    elif al_equal(xat_trim(out), "((ok t 1 12000) (ok t 1 14000 14000) capture-ok capture-ok t)"):
        return None
    else:
        return ("Phase5 closure captures mismatch: " + out)

# Phase 5 actors & distributed TCP check: verify local actors, ring, zero-copy binaries, and 2-process TCP remote JIT.
# !caps: (!io !fs !exec !actors)
def xat_run_phase5_actors_tcp(comp, eval_bin, td):
    act_lp = xat_path_join(td, "p5_actors.aln")
    act_bp = xat_path_join(td, "p5_actors_elf")
    write_file(act_lp, xat_p5_actors_src())
    ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", act_lp, act_bp, "Phase5 actors")
    if (not (ce is None)):
        return ce
    else:
        e_act = al_or(xat_check_p5_calls(comp, eval_bin, act_lp, act_bp, [["p5-actors", "()", "(t t nil 630 nil (down noproc) t t (ok . queued))"]]), lambda: xat_check_p5_actor_captures(act_bp))
        if (not (e_act is None)):
            return e_act
        else:
            ok_r, out_r, err_r = xat_exec_check([act_bp, "--gc-size", "65536", "--call", "p5-ring"], "", "Phase5 p5-ring")
            if ((ok_r is None) or (not al_equal(xat_trim(out_r), "2500"))):
                return ("Phase5 p5-ring mismatch: " + out_r)
            else:
                ok_z, out_z, err_z = xat_exec_check([act_bp, "--gc-size", "65536", "--call", "p5-zerocopy"], "", "Phase5 p5-zerocopy")
                if ((ok_z is None) or (not al_equal(xat_trim(out_z), "(1048576 65 72 t t t)"))):
                    return ("Phase5 p5-zerocopy mismatch: " + out_z)
                else:
                    base = (29500 + (sys_time_ns() % 3000))
                    p1_s = str(base)
                    p2_s = str((base + 1))
                    n1_lp = xat_path_join(td, "p5_n1.aln")
                    n2_lp = xat_path_join(td, "p5_n2.aln")
                    n2_bp = xat_path_join(td, "p5_n2_elf")
                    write_file(n1_lp, ("(defun run-n1 () (!net !actors !jit) (progn (node-listen 1 " + p1_s + ") " + "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) " + "(code (nth 2 msg)) (fn (nth 3 msg)) (pay (nth 4 msg)) " + "(ans (xa-jit-call code fn (list pay)))) " + "(node-connect 2 \"127.0.0.1\" rport) " + "(send rpid (list 'dist-ok (self) ans)) (recv))))\n"))
                    write_file(n2_lp, ("(defun run-n2 () (!net !actors) (progn (node-listen 2 " + p2_s + ") " + "(node-connect 1 \"127.0.0.1\" " + p1_s + ") " + "(node-connect 1 \"127.0.0.1\" " + p1_s + ") " + "(let* ((rm (make-pid 1 1)) " + "(code '((defun rev (m) (list (map-get m 'k) (* (map-get m 'n) 2) (f64-vecp (map-get m 'fv)) (len (map-get m 'fv)) (f64->int (f64-vec-sum (map-get m 'fv))) (f64-vecp (map-get m 'fv0)) (len (map-get m 'fv0)) (len (map-get m 'big)))))) " + "(m (map-put (map-put (map-put (map-put (map-put (make-map) 'k 'tcp) 'n 1000000000000000000000000000000) 'fv (f64-vec-from-list (list (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))) 'fv0 (f64-vec-from-list nil)) 'big (u8-vec-make 4194304 65)))) " + "(send rm (list (self) " + p2_s + " code \"rev\" m)) " + "(let ((ans (recv))) (send rm 'bye) ans))))\n"))
                    ce_n2 = xat_compile_elf(comp, "xa-compile-to-elf-packed", n2_lp, n2_bp, "Phase5 n2")
                    if (not (ce_n2 is None)):
                        return ce_n2
                    else:
                        me = self()
                        _w = spawn(xat_tcp_n1_worker, [me, comp, n1_lp])
                        early = recv_timeout(750)
                        if (not (early is None)):
                            return ("Phase5 TCP Node1 exited prematurely: " + format_sexp(early))
                        else:
                            r_n2 = sys_exec([n2_bp, "--call", "run-n2"], "")
                            m_n1 = recv_timeout(15000)
                            if (m_n1 is None):
                                return "Phase5 TCP Node1 timed out!"
                            else:
                                r_n1 = tail(m_n1)
                                if (not al_num_eq(head(r_n1), 0)):
                                    return ("Phase5 TCP Node1 rc=" + str(head(r_n1)) + " err=" + nth(2, r_n1))
                                elif (not al_num_eq(head(r_n2), 0)):
                                    return ("Phase5 TCP Node2 rc=" + str(head(r_n2)) + " err=" + nth(2, r_n2))
                                elif (not al_equal(xat_trim(head(tail(r_n2))), "(dist-ok #<pid:1.1> (tcp 2000000000000000000000000000000 t 2 4 t 0 4194304))")):
                                    return ("Phase5 TCP Node2 mismatch: " + head(tail(r_n2)))
                                elif (not al_equal(xat_trim(head(tail(r_n1))), "bye")):
                                    return ("Phase5 TCP Node1 stdout mismatch: " + head(tail(r_n1)))
                                else:
                                    return None

# Convert a 0..15 nibble to an uppercase hex digit for `/proc/net/tcp` port matching.
def xat_sec_net_hexd(n):
    return al_sub("0123456789ABCDEF", n, al_wrap((n + 1)))

# Format a 16-bit TCP port as 4 uppercase hex digits matching `/proc/net/tcp`.
def xat_sec_net_hex4(n):
    return (xat_sec_net_hexd(((n >> 12) & 15)) + xat_sec_net_hexd(((n >> 8) & 15)) + xat_sec_net_hexd(((n >> 4) & 15)) + xat_sec_net_hexd((n & 15)))

# Return the SecNet TCP actor listener/client fixture collecting all received messages up to `"good"`.
def xat_sec_net_src():
    return string_join(["(def sec-net-drain (acc) !actors", "  (let ((m (recv-timeout 400)))", "    (if (null m) (reverse acc) (sec-net-drain (cons (cdr m) acc)))))", "(def sec-net-loop (acc ms) !actors", "  (let ((m (recv-timeout ms)))", "    (if (null m)", "      (reverse acc)", "      (if (equal (cdr m) \"good\")", "        (sec-net-drain (cons (cdr m) acc))", "        (sec-net-loop (cons (cdr m) acc) ms)))))", "(def sec-net-srv (port ms) (!net !actors) (progn (node-listen 7 port) (sec-net-loop nil ms)))", "(def sec-net-cli (tag port) (!net !actors)", "  (progn (node-connect 7 \"127.0.0.1\" port) (send (make-pid 7 1) tag) (recv-timeout 300) 1))"], "\n")

# Build an `env` command invoking a binary with controlled `ALIEN_NODE_COOKIE` and cleared/overridden `ALIEN_NODE_BIND`.
def xat_sec_net_argv(cookie, extra, bin, args):
    return cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_BIND", cons(("ALIEN_NODE_COOKIE=" + cookie), append(extra, cons(bin, args))))))

# Actor wrapper executing a SecNet server or fake peer subprocess and sending its tagged result back.
# !caps: (!actors !exec)
def xat_sec_net_srv_worker(parent, tag, argv):
    return send(parent, [tag, sys_exec(argv, "")])

# Actor opening a raw TCP connection that reads the challenge and stays idle to verify the ~5s handshake timeout.
# !caps: (!io !exec !actors)
def xat_sec_net_idle_worker(parent, port):
    t0 = sys_time_ns()
    res = sys_exec(["/bin/bash", "-c", ("exec 3<>/dev/tcp/127.0.0.1/" + str(port) + "; head -c 40 <&3 >/dev/null; read -t 12 -n 1 -u 3 x; exit $?")], "")
    return send(parent, [sym("idle"), [head(res), xat_ms_since(t0)]])

# Inject an unauthenticated raw actor frame over `/dev/tcp` to verify listeners drop unauthenticated payloads.
# !caps: !exec
def xat_sec_net_inject(port):
    return sys_exec(["/bin/bash", "-c", ("exec 3<>/dev/tcp/127.0.0.1/" + str(port) + "; " + "printf '\\x45\\x00\\x00\\x00\\x01\\x00\\x00\\x00\\x07\\x00\\x00\\x00\\x03\\x40\\x00\\x00\\x00INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF' >&3; sleep 0.3")], "")

# Invoke the compiled SecNet client with a given cookie, tag, and port.
# !caps: !exec
def xat_sec_net_client(bin, cookie, tag, port):
    return sys_exec(xat_sec_net_argv(cookie, None, bin, ["--call", "sec-net-cli", "--args", ("(\"" + tag + "\" " + str(port) + ")")]), "")

# Invoke the reference evaluator's SecNet client with a given cookie, tag, and port.
# !caps: !exec
def xat_sec_net_eval_client(eval_bin, lp, cookie, tag, port):
    return sys_exec(xat_sec_net_argv(cookie, None, eval_bin, ["--eval-file", lp, "--call", "sec-net-cli", "--args", ("(\"" + tag + "\" " + str(port) + ")")]), "")

# Fire raw-frame injection, wrong-cookie, and wrong-length-cookie attack attempts at a SecNet listener.
# !caps: !exec
def xat_sec_net_battery(bin, port, ck):
    _a = xat_sec_net_inject(port)
    _b = xat_sec_net_client(bin, (ck + "B"), "bad-cookie", port)
    _c = xat_sec_net_client(bin, (ck + "AA"), "bad-length", port)
    return True

# Check whether `/proc/net/tcp` text contains every expected listening socket entry.
def xat_sec_net_all_in(txt, keys):
    if (keys is None):
        return True
    elif al_truthy(xat_contains(txt, head(keys))):
        return xat_sec_net_all_in(txt, tail(keys))
    else:
        return None

# Poll `/proc/net/tcp` until all expected test listeners enter LISTEN state (or retries expire).
# !caps: !exec
def xat_sec_net_wait_listen(keys, n):
    if (n <= 0):
        return None
    else:
        txt = head(tail(sys_exec(["/bin/cat", "/proc/net/tcp"], "")))
        if al_truthy(xat_sec_net_all_in(txt, keys)):
            return txt
        else:
            sys_exec(["sleep", "0.1"], "")
            return xat_sec_net_wait_listen(keys, al_wrap((n - 1)))

# Check whether all required worker tags have reported back into the accumulator alist.
def xat_sec_net_have_all(needs, acc):
    if (needs is None):
        return True
    elif (assoc(head(needs), acc) is None):
        return None
    else:
        return xat_sec_net_have_all(tail(needs), acc)

# Receive tagged worker results until every expected tag arrives or the 30s timeout expires.
# !caps: !actors
def xat_sec_net_collect(needs, acc):
    if al_truthy(xat_sec_net_have_all(needs, acc)):
        return acc
    else:
        m = recv_timeout(30000)
        if (m is None):
            return acc
        else:
            return xat_sec_net_collect(needs, cons(tail(m), acc))

# Verify a SecNet listener exited cleanly and delivered solely the single authenticated `"good"` message.
def xat_sec_net_srv_ok(acc, tag):
    e = assoc(tag, acc)
    if (e is None):
        return ("SecNet " + str(tag) + " server never finished")
    else:
        res = head(tail(e))
        if (not al_num_eq(head(res), 0)):
            return ("SecNet " + str(tag) + " server rc=" + str(head(res)) + " err=" + xat_trunc(nth(2, res), 200))
        elif al_equal(xat_trim(head(tail(res))), "(\"good\")"):
            return None
        else:
            return ("SecNet " + str(tag) + " delivered " + xat_trunc(head(tail(res)), 200) + " (expected only the authenticated message)")

# Verify `node-listen` and `node-connect` reject missing/short cookies and invalid `ALIEN_NODE_BIND` addresses.
# !caps: (!fs-ro !exec)
def xat_sec_net_neg(bin, eval_bin, lp):
    arg = ["--call", "sec-net-srv", "--args", "(29990 100)"]
    carg = ["--call", "sec-net-cli", "--args", "(\"x\" 29990)"]
    return xat_first_err([xat_expect_fail_tokens(cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_COOKIE", cons(bin, arg)))), ["ALIEN_NODE_COOKIE"], "SecNet node-listen without cookie"), xat_expect_fail_tokens(xat_sec_net_argv("", None, bin, arg), ["ALIEN_NODE_COOKIE"], "SecNet node-listen empty cookie"), xat_expect_fail_tokens(xat_sec_net_argv("0123456789abcde", None, bin, arg), ["ALIEN_NODE_COOKIE"], "SecNet node-listen 15-byte cookie"), xat_expect_fail_tokens(cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_COOKIE", cons(bin, carg)))), ["ALIEN_NODE_COOKIE"], "SecNet node-connect without cookie"), xat_expect_fail_tokens(xat_sec_net_argv("short", None, bin, carg), ["ALIEN_NODE_COOKIE"], "SecNet node-connect short cookie"), xat_expect_fail_tokens(xat_sec_net_argv("0123456789abcdef", ["ALIEN_NODE_BIND=not-an-ip"], bin, arg), ["ALIEN_NODE_BIND"], "SecNet node-listen invalid ALIEN_NODE_BIND"), (xat_expect_fail_tokens(cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_COOKIE", cons(eval_bin, ["--eval-file", lp, "--call", "sec-net-srv", "--args", "(29990 100)"])))), ["ALIEN_NODE_COOKIE"], "SecNet evaluator node-listen without cookie") if ((not al_equal(eval_bin, "")) and al_truthy(xat_stat_exists(eval_bin))) else None)])

# TCP port bands are disjoint and below the kernel ephemeral range (32768+) so phases can run
# in parallel: 5/hs 12000-18902, 6/eval 19000-19990, 5/pos 20000-24903, 16 25000-28499,
# 23 regress 28902-28903, 5/actors 29500-32500.
# Verify default loopback binding, explicit `ALIEN_NODE_BIND=0.0.0.0`, attack rejection, 5s idle timeout, and authenticated delivery.
# !caps: (!io !fs-ro !exec !actors)
def xat_sec_net_pos(bin, eval_bin, lp):
    have_eval = (xat_stat_exists(eval_bin) if (not al_equal(eval_bin, "")) else None)
    base = al_wrap((20000 + ((sys_time_ns() >> 7) % 4901)))
    p1 = base
    p2 = al_wrap((base + 1))
    p3 = al_wrap((base + 2))
    p4 = al_wrap((base + 3))
    ckb = ("sec-net-cookie-" + str(sys_time_ns()) + "-")
    ck = (ckb + "A")
    me = self()
    k1 = ("0100007F:" + xat_sec_net_hex4(p1) + " 00000000:0000 0A")
    k1_any = ("00000000:" + xat_sec_net_hex4(p1) + " 00000000:0000 0A")
    k2_any = ("00000000:" + xat_sec_net_hex4(p2) + " 00000000:0000 0A")
    k3 = ("0100007F:" + xat_sec_net_hex4(p3) + " 00000000:0000 0A")
    k4 = ("0100007F:" + xat_sec_net_hex4(p4) + " 00000000:0000 0A")
    _w1 = spawn(xat_sec_net_srv_worker, [me, sym("w1"), xat_sec_net_argv(ck, None, bin, ["--call", "sec-net-srv", "--args", ("(" + str(p1) + " 20000)")])])
    _w2 = spawn(xat_sec_net_srv_worker, [me, sym("w2"), xat_sec_net_argv(ck, ["ALIEN_NODE_BIND=0.0.0.0"], bin, ["--call", "sec-net-srv", "--args", ("(" + str(p2) + " 20000)")])])
    _w3 = spawn(xat_sec_net_srv_worker, [me, sym("w3"), xat_sec_net_argv(ck, None, bin, ["--call", "sec-net-srv", "--args", ("(" + str(p3) + " 20000)")])])
    _w4 = (spawn(xat_sec_net_srv_worker, [me, sym("w4"), xat_sec_net_argv(ck, None, eval_bin, ["--eval-file", lp, "--call", "sec-net-srv", "--args", ("(" + str(p4) + " 20000)")])]) if al_truthy(have_eval) else None)
    tcp = xat_sec_net_wait_listen(([k1, k2_any, k3, k4] if al_truthy(have_eval) else [k1, k2_any, k3]), 80)
    if (tcp is None):
        return ("SecNet listeners (127.0.0.1:" + str(p1) + ", ALIEN_NODE_BIND 0.0.0.0:" + str(p2) + ", 127.0.0.1:" + str(p3) + ") not found in /proc/net/tcp")
    elif al_truthy(xat_contains(tcp, k1_any)):
        return ("SecNet node-listen bound 0.0.0.0:" + str(p1) + " by default (must be loopback only)")
    else:
        _idle = spawn(xat_sec_net_idle_worker, [me, p3])
        _a = xat_sec_net_battery(bin, p1, ckb)
        _d = xat_sec_net_client(bin, ck, "good", p1)
        _e = xat_sec_net_client(bin, ck, "good", p2)
        _g = ((xat_sec_net_battery(bin, p4, ckb), xat_sec_net_eval_client(eval_bin, lp, (ckb + "B"), "bad-cookie", p4), xat_sec_net_client(bin, ck, "good", p4))[-1] if al_truthy(have_eval) else None)
        acc1 = xat_sec_net_collect([sym("idle")], None)
        _f = (xat_sec_net_eval_client(eval_bin, lp, ck, "good", p3) if al_truthy(have_eval) else xat_sec_net_client(bin, ck, "good", p3))
        acc = xat_sec_net_collect(([sym("w1"), sym("w2"), sym("w3"), sym("w4"), sym("idle")] if al_truthy(have_eval) else [sym("w1"), sym("w2"), sym("w3"), sym("idle")]), acc1)
        idle = assoc(sym("idle"), acc)
        return xat_first_err([xat_sec_net_srv_ok(acc, sym("w1")), xat_sec_net_srv_ok(acc, sym("w2")), xat_sec_net_srv_ok(acc, sym("w3")), (xat_sec_net_srv_ok(acc, sym("w4")) if al_truthy(have_eval) else None), ("SecNet idle unauthenticated connection result missing" if (idle is None) else (lambda rc, ms: (("SecNet idle unauthenticated socket was not closed by the listener (rc=" + str(rc) + ")") if (not al_num_eq(rc, 1)) else (("SecNet handshake timeout not ~5 s: closed after " + str(ms) + " ms") if ((ms < 3500) or (ms > 7500)) else None)))(head(head(tail(idle))), head(tail(head(tail(idle))))))])

# Compile the SecNet fixture and run negative, positive, mutual-handshake, and SHA-256/HMAC KAT security suites.
# !caps: (!io !fs !exec !actors)
def xat_sec_net_run(comp, eval_bin, td):
    lp = xat_path_join(td, "sec_net.aln")
    bp = xat_path_join(td, "sec_net_elf")
    if (not al_truthy(xat_stat_exists("/bin/bash"))):
        return "SecNet needs /bin/bash (/dev/tcp raw client)"
    else:
        write_file(lp, xat_sec_net_src())
        ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "SecNet compile")
        if (not (ce is None)):
            return ce
        else:
            return xat_first_err([xat_sec_net_neg(bp, eval_bin, lp), xat_sec_net_pos(bp, eval_bin, lp), xat_sec_net_hs(comp, bp, td), xat_sec_kat_run(comp, eval_bin, td)])

# Return the FIPS 180-4 SHA-256 and RFC 4231 HMAC-SHA256 known-answer, reference-parity, type-error, and sandbox fuel fixture.
def xat_sec_kat_src():
    return string_join(["(def hx-d (n) (substring \"0123456789abcdef\" n (+ n 1)))", "(def hx-loop (s i n acc)", "  (if (>= i n)", "    (bytes-concat (reverse acc))", "    (let ((c (char-code-at s i)))", "      (hx-loop s (+ i 1) n (cons (hx-d (fxand c 15)) (cons (hx-d (fxshr c 4)) acc))))))", "(def hx (s) (hx-loop s 0 (string-length s) nil))", "(def rep-n (s n)", "  (if (<= n 0)", "    \"\"", "    (if (= n 1)", "      s", "      (let ((h (rep-n s (fxshr n 1))))", "        (if (= (fxand n 1) 1) (cat h h s) (cat h h))))))", "(def ramp-loop (i n acc)", "  (if (> i n) (bytes-concat (reverse acc)) (ramp-loop (+ i 1) n (cons (bytes-byte i) acc))))", "(def sec-kat ()", "  (list", "    (equal (hx (sha256 \"\")) \"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855\")", "    (equal (hx (sha256 \"abc\")) \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")", "    (equal (hx (sha256 \"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq\")) \"248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1\")", "    (equal (hx (sha256 \"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu\")) \"cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1\")", "    (equal (hx (sha256 (rep-n \"a\" 1000000))) \"cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 11) 20) \"Hi There\")) \"b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7\")", "    (equal (hx (hmac-sha256 \"Jefe\" \"what do ya want for nothing?\")) \"5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 20) (rep-n (bytes-byte 221) 50))) \"773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe\")", "    (equal (hx (hmac-sha256 (ramp-loop 1 25 nil) (rep-n (bytes-byte 205) 50))) \"82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"Test Using Larger Than Block-Size Key - Hash Key First\")) \"60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.\")) \"9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2\")))", "(def lens-loop (ns acc)", "  (if (null ns) (reverse acc) (lens-loop (cdr ns) (cons (hx (sha256 (rep-n \"a\" (car ns)))) acc))))", "(def sec-kat-lens () (lens-loop '(0 1 54 55 56 57 63 64 65 119 120 127 128 129 1000 4097) nil))", "(def kb (k)", "  (let ((k2 (if (> (string-length k) 64) (sha256 k) k)))", "    (cat k2 (rep-n (bytes-byte 0) (- 64 (string-length k2))))))", "(def xorpad (kk c i acc)", "  (if (>= i 64)", "    (bytes-concat (reverse acc))", "    (xorpad kk c (+ i 1) (cons (bytes-byte (fxxor (char-code-at kk i) c)) acc))))", "(def hmac-ref (k m)", "  (let ((kk (kb k)))", "    (sha256 (cat (xorpad kk 92 0 nil) (sha256 (cat (xorpad kk 54 0 nil) m))))))", "(def ref-one (kl ml)", "  (let ((k (rep-n (bytes-byte 7) kl)) (m (rep-n \"xy\" ml)))", "    (equal (hmac-ref k m) (hmac-sha256 k m))))", "(def ref-row (kl mls acc)", "  (if (null mls) acc (ref-row kl (cdr mls) (cons (ref-one kl (car mls)) acc))))", "(def ref-all (kls mls acc)", "  (if (null kls) acc (ref-all (cdr kls) mls (ref-row (car kls) mls acc))))", "(def all-t (xs) (if (null xs) t (if (equal (car xs) t) (all-t (cdr xs)) nil)))", "(def sec-kat-ref-ok ()", "  (all-t (ref-all '(0 1 31 32 33 63 64 65 100 128 255 256) '(0 1 27 28 55 56 64 65 200) nil)))", "(def sec-kat-sb () !jit", "  (let ((r (xa-jit-sandbox '((def mk () (sha256 \"abc\"))) \"mk\" nil \"none\" 1048576 100000)))", "    (list (at r 0) (hx (at r 1)))))", "(def sec-kat-sb-fuel () !jit", "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))", "                             (def mk () (let ((big (dbl \"abcdefgh\" 16))) (list (len (sha256 big)) (len (sha256 big)) (len (sha256 big)) (len (sha256 big)))))", "                             ) \"mk\" nil \"none\" 4194304 20000)))", "    (list (at r 0) (at r 1))))", "(def sec-kat-sb-fuel-ok () !jit", "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))", "                             (def mk () (let ((big (dbl \"abcdefgh\" 4))) (list (len (sha256 big)) (len (hmac-sha256 big big)))))", "                             ) \"mk\" nil \"none\" 4194304 20000)))", "    (list (at r 0) (at r 1))))", "(def sec-kat-types () !try", "  (list (at (xa-try (lambda () (sha256 42))) 0)", "        (at (xa-try (lambda () (hmac-sha256 \"k\" 42))) 0)", "        (at (xa-try (lambda () (hmac-sha256 7 \"k\"))) 0)))"], "\n")

# Compute expected SHA-256 hex digests across padding boundary lengths using host `sha256sum`.
# !caps: !exec
def xat_sec_kat_expect_lens_loop(ns, acc):
    if (ns is None):
        return ("(" + string_join(reverse(acc), " ") + ")")
    else:
        res = sys_exec(["sha256sum"], xat_sec_kat_rep("a", head(ns)))
        hex = al_sub(head(tail(res)), 0, 64)
        return xat_sec_kat_expect_lens_loop(tail(ns), cons(("\"" + hex + "\""), acc))

# Repeat a string `n` times via doubling for SHA-256 boundary-length test inputs.
def xat_sec_kat_rep(s, n):
    if (n <= 0):
        return ""
    elif al_num_eq(n, 1):
        return s
    else:
        h = xat_sec_kat_rep(s, (n >> 1))
        if al_num_eq((n & 1), 1):
            return (h + h + s)
        else:
            return (h + h)

# Verify SHA-256/HMAC-SHA256 KATs, Lisp reference parity, GC64K, type checks, sandbox fuel metering, `sha256sum`, and evaluator parity.
# !caps: (!fs-ro !exec)
def xat_sec_kat_all(bin, eval_bin, lp, comp):
    all_t = "(t t t t t t t t t t t)"
    return xat_first_err([xat_call_ok(bin, "sec-kat", all_t, "SecKat sha256/hmac-sha256 FIPS 180-4 + RFC 4231 (-O1)"), xat_cmd_call_ok(bin, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat hmac vs Lisp reference GC64K"), xat_call_ok(bin, "sec-kat-ref-ok", "t", "SecKat hmac vs Lisp reference (key/msg lengths 0..256)"), xat_call_ok(bin, "sec-kat-types", "(err err err)", "SecKat non-string args are type errors"), xat_cmd_call_ok(comp, "--jit-aln", lp, "sec-kat-sb", "(ok \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")", "SecKat sha256 inside xa-jit-sandbox caps none"), xat_cmd_call_ok(comp, "--jit-aln", lp, "sec-kat-sb-fuel", "(err \"Sandbox fuel limit exceeded\")", "SecKat sandbox charges fuel per hashed 64-byte block"), xat_cmd_call_ok(comp, "--jit-aln", lp, "sec-kat-sb-fuel-ok", "(ok (32 32))", "SecKat sandbox small hash within fuel"), xat_call_ok(bin, "sec-kat-lens", xat_sec_kat_expect_lens_loop([0, 1, 54, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 1000, 4097], None), "SecKat padding boundaries vs sha256sum"), (xat_first_err([xat_cmd_call_ok(eval_bin, "--eval-file", lp, "sec-kat", all_t, "SecKat reference interpreter"), xat_cmd_call_ok(eval_bin, "--eval-file", lp, "sec-kat-ref-ok", "t", "SecKat reference interpreter hmac")]) if ((not al_equal(eval_bin, "")) and al_truthy(xat_stat_exists(eval_bin))) else None)])

# Compile the SHA-256/HMAC fixture at -O1/-O2 and run the full cryptographic KAT verification suite.
# !caps: (!fs !exec)
def xat_sec_kat_run(comp, eval_bin, td):
    lp = xat_path_join(td, "sec_kat.aln")
    b1 = xat_path_join(td, "sec_kat_o1")
    b2 = xat_path_join(td, "sec_kat_o2")
    write_file(lp, xat_sec_kat_src())
    c1 = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, b1, "SecKat compile -O1")
    c2 = xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, b2, "SecKat compile -O2")
    return xat_first_err([c1, c2, xat_sec_kat_all(b1, eval_bin, lp, comp), xat_call_ok(b2, "sec-kat", "(t t t t t t t t t t t)", "SecKat -O2"), xat_cmd_call_ok(b2, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat -O2 GC64K")])

# Fake peers are tiny raw-IR ELFs (no libc, no Python): fake0 listens, sends "ALNODE02"|Ns(fixed), reads 64 bytes,
# answers with 32 zero bytes (a forged server MAC), then dumps every byte it received to stdout; fake1 accepts and
# stays silent for 8 s, then dumps whatever arrived.
# Byte-swap a 16-bit TCP port to network (big-endian) order for raw-IR `sockaddr_in` structs.
def xat_sec_net_be16(p):
    return (al_wrap(((p & 255) << 8)) | (p >> 8))

# Emit raw x86-64 IR prologue for a minimal fake TCP peer that binds, listens, and accepts one loopback connection.
def xat_sec_net_fake_head(port):
    return [["label", "_start"], ["lea-rip", 15, "xa_bss_base"], ["mov-ri", 0, 41], ["mov-ri", 7, 2], ["mov-ri", 6, 1], ["mov-ri", 2, 0], ["syscall"], ["mov-rr", 14, 0], ["mov-ri", 0, 1], ["mov-mr", 15, 0, 0], ["mov-rr", 7, 14], ["mov-ri", 6, 1], ["mov-ri", 2, 2], ["mov-rr", 10, 15], ["mov-ri", 8, 4], ["mov-ri", 0, 54], ["syscall"], ["mov-ri", 0, al_wrap((2 + al_wrap((al_wrap((xat_sec_net_be16(port) << 16)) + al_wrap((16777343 << 32))))))], ["mov-mr", 15, 16, 0], ["mov-ri", 0, 0], ["mov-mr", 15, 24, 0], ["mov-rr", 7, 14], ["mov-rr", 6, 15], ["add-ri", 6, 16], ["mov-ri", 2, 16], ["mov-ri", 0, 49], ["syscall"], ["mov-rr", 7, 14], ["mov-ri", 6, 4], ["mov-ri", 0, 50], ["syscall"], ["mov-rr", 7, 14], ["mov-ri", 6, 0], ["mov-ri", 2, 0], ["mov-ri", 0, 43], ["syscall"], ["mov-rr", 13, 0]]

# Emit raw IR for fake peer 0: send a fixed challenge, capture 64 client bytes, send a forged zero MAC, and dump received bytes.
def xat_sec_net_fake_tail0():
    return [["mov-ri", 0, 842024260], ["shl-ri", 0, 32], ["mov-ri", 1, 1330531393], ["or-rr", 0, 1], ["mov-mr", 15, 64, 0], ["mov-ri", 0, 1229782938247303441], ["mov-mr", 15, 72, 0], ["mov-mr", 15, 80, 0], ["mov-mr", 15, 88, 0], ["mov-mr", 15, 96, 0], ["mov-rr", 7, 13], ["mov-rr", 6, 15], ["add-ri", 6, 64], ["mov-ri", 2, 40], ["mov-ri", 0, 1], ["syscall"], ["mov-ri", 8, 0], ["label", "rd"], ["mov-rr", 7, 13], ["mov-rr", 6, 15], ["add-ri", 6, 256], ["add-rr", 6, 8], ["mov-ri", 2, 64], ["sub-rr", 2, 8], ["mov-ri", 0, 0], ["syscall"], ["cmp-ri", 0, 0], ["jcc", "le", "dump"], ["add-rr", 8, 0], ["cmp-ri", 8, 64], ["jcc", "l", "rd"], ["mov-rr", 7, 13], ["mov-rr", 6, 15], ["add-ri", 6, 512], ["mov-ri", 2, 32], ["mov-ri", 0, 1], ["syscall"], ["label", "dump"], ["mov-ri", 7, 1], ["mov-rr", 6, 15], ["add-ri", 6, 256], ["mov-rr", 2, 8], ["mov-ri", 0, 1], ["syscall"], ["label", "more"], ["mov-rr", 7, 13], ["mov-rr", 6, 15], ["add-ri", 6, 1024], ["mov-ri", 2, 1024], ["mov-ri", 0, 0], ["syscall"], ["cmp-ri", 0, 0], ["jcc", "le", "fin"], ["mov-rr", 2, 0], ["mov-ri", 7, 1], ["mov-rr", 6, 15], ["add-ri", 6, 1024], ["mov-ri", 0, 1], ["syscall"], ["jmp", "more"], ["label", "fin"], ["mov-ri", 0, 231], ["mov-ri", 7, 0], ["syscall"]]

# Emit raw IR for fake peer 1: accept, sleep 8s silently, then dump any bytes sent by the connector.
def xat_sec_net_fake_tail1():
    return [["mov-ri", 0, 8], ["mov-mr", 15, 0, 0], ["mov-ri", 0, 0], ["mov-mr", 15, 8, 0], ["mov-rr", 7, 15], ["mov-ri", 6, 0], ["mov-ri", 0, 35], ["syscall"], ["mov-rr", 7, 13], ["mov-rr", 6, 15], ["add-ri", 6, 256], ["mov-ri", 2, 512], ["mov-ri", 10, 64], ["mov-ri", 8, 0], ["mov-ri", 9, 0], ["mov-ri", 0, 45], ["syscall"], ["cmp-ri", 0, 0], ["jcc", "le", "fin"], ["mov-rr", 2, 0], ["mov-ri", 7, 1], ["mov-rr", 6, 15], ["add-ri", 6, 256], ["mov-ri", 0, 1], ["syscall"], ["label", "fin"], ["mov-ri", 0, 231], ["mov-ri", 7, 0], ["syscall"]]

# Emit a standalone raw-IR ELF binary for fake peer 0 (forged MAC) or fake peer 1 (silent listener).
# !caps: !exec
def xat_sec_net_mk_fake(comp, td, name, port, mode):
    args = format_sexp([append(xat_sec_net_fake_head(port), (xat_sec_net_fake_tail0() if al_num_eq(mode, 0) else xat_sec_net_fake_tail1())), [["label", "d0"], ["quad-data", 0]], 8192])
    ok, out, err = xat_exec_check([comp, "--call", "xa-emit-elf-packed", "--args", args, "--out-elf", xat_path_join(td, name)], "", ("SecNet fake peer " + name))
    if al_truthy(ok):
        return None
    else:
        return out

# Hex-escape raw bytes as `\xHH` for bash `printf` in `/dev/tcp` handshake tests.
def xat_sec_net_esc_loop(s, i, n, acc):
    if (i >= n):
        return string_join(reverse(acc), "")
    else:
        c = al_at(s, i)
        return xat_sec_net_esc_loop(s, al_wrap((i + 1)), n, cons(("\\x" + xat_sec_net_hexd((c >> 4)) + xat_sec_net_hexd((c & 15))), acc))

# Raw (bash /dev/tcp) peer: read the 40-byte challenge, send `payload`, count what the listener sends back afterwards.
# stdout = "<80 hex chars of the challenge>\n<bytes received after payload>\n".
# !caps: !exec
def xat_sec_net_chat(port, payload):
    return head(tail(sys_exec(["/bin/bash", "-c", ("exec 3<>/dev/tcp/127.0.0.1/" + str(port) + "; head -c 40 <&3 | od -An -tx1 | tr -d ' \\n'; echo; " + "printf '" + xat_sec_net_esc_loop(payload, 0, al_len(payload), None) + "' >&3; " + "timeout 4 cat <&3 | wc -c")], "")))

# Build a forged raw actor wire frame used in handshake replay and garbage-MAC probing.
def xat_sec_net_frame():
    payload = (bytes_byte(3) + bytes_u32(64) + "INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF")
    return (bytes_u32(al_len(payload)) + bytes_u64(al_wrap((al_wrap((7 << 32)) + 1))) + payload)

# Run a SecNet client in an actor and report its exit code, stderr, and elapsed ms for timeout assertions.
# !caps: (!io !exec !actors)
def xat_sec_net_timed_client(bin, cookie, tag, port, parent, msgtag):
    t0 = sys_time_ns()
    res = xat_sec_net_client(bin, cookie, tag, port)
    return send(parent, [msgtag, [head(res), nth(2, res), xat_ms_since(t0)]])

# Assert mutual HMAC authentication: fake MAC rejected, cookie never on wire, replay/garbage MAC dropped, unique nonces, 5s timeout.
def xat_sec_net_hs_checks(acc, ck, chal1, chal2, cap, r0, rpl, dial, rwrong, rwrong2, w5_ok):
    w6 = assoc(sym("w6"), acc)
    f1 = assoc(sym("f1"), acc)
    c1 = assoc(sym("c1"), acc)
    return xat_first_err([("SecNet handshake: node-connect to a fake listener (forged server MAC) was accepted" if al_num_eq(head(r0), 0) else (None if al_truthy(xat_contains(nth(2, r0), "authentication")) else ("SecNet fake-listener error text: " + xat_trunc(nth(2, r0), 160)))), (None if al_num_eq(al_len(cap), 64) else ("SecNet fake listener should receive exactly Nc|MAC (64 bytes), got " + str(al_len(cap)))), ("SecNet COOKIE LEAKED to a fake listener" if al_truthy(xat_contains(cap, ck)) else None), (None if (al_num_eq(al_len(rpl), 83) and al_truthy(xat_endswith(rpl, "\n0\n"))) else ("SecNet replayed handshake got a reply / was accepted: " + xat_trunc(rpl, 120))), ("SecNet listener reused its challenge nonce" if al_equal(chal1, chal2) else None), (None if (al_num_eq(al_len(dial), 83) and al_truthy(xat_endswith(dial, "\n0\n"))) else ("SecNet garbage-MAC dialer got more than the challenge: " + xat_trunc(dial, 120))), ("SecNet node-connect with the wrong cookie succeeded" if al_num_eq(head(rwrong), 0) else None), ("SecNet node-connect to a listener holding another cookie succeeded" if al_num_eq(head(rwrong2), 0) else None), (None if al_truthy(xat_contains(nth(2, rwrong2), "authentication")) else ("SecNet wrong-listener-cookie error text: " + xat_trunc(nth(2, rwrong2), 160))), w5_ok, ("SecNet wrong-cookie listener never finished" if (w6 is None) else (lambda res: (None if (al_num_eq(head(res), 0) and al_equal(xat_trim(head(tail(res))), "nil")) else ("SecNet listener with a different cookie delivered/failed: " + xat_trunc(head(tail(res)), 160) + xat_trunc(nth(2, res), 160))))(head(tail(w6)))), ("SecNet silent-listener connector result missing" if (c1 is None) else (lambda rc, ms: ("SecNet node-connect to a silent listener did not fail" if al_num_eq(rc, 0) else (("SecNet connector handshake timeout not ~5 s: " + str(ms) + " ms") if ((ms < 3500) or (ms > 7800)) else None)))(head(head(tail(c1))), nth(2, head(tail(c1))))), ("SecNet silent fake listener result missing" if (f1 is None) else (None if al_equal(head(tail(head(tail(f1)))), "") else "SecNet connector sent bytes to a listener that never spoke (cookie/data leak)"))])

# Orchestrate fake peers and real listeners to verify the mutual HMAC-SHA256 TCP handshake end to end.
# !caps: (!io !exec !actors)
def xat_sec_net_hs(comp, bin, td):
    base = al_wrap((12000 + ((sys_time_ns() >> 7) % 6900)))
    pf0 = base
    pf1 = al_wrap((base + 1))
    p5 = al_wrap((base + 2))
    p6 = al_wrap((base + 3))
    ckb = ("sec-hs-cookie-" + str(sys_time_ns()) + "-")
    ck = (ckb + "A")
    ckw = (ckb + "W")
    me = self()
    e0 = xat_sec_net_mk_fake(comp, td, "sec_fake0", pf0, 0)
    e1 = xat_sec_net_mk_fake(comp, td, "sec_fake1", pf1, 1)
    if (not (e0 is None)):
        return e0
    elif (not (e1 is None)):
        return e1
    else:
        _f0 = spawn(xat_sec_net_srv_worker, [me, sym("f0"), [xat_path_join(td, "sec_fake0")]])
        _f1 = spawn(xat_sec_net_srv_worker, [me, sym("f1"), [xat_path_join(td, "sec_fake1")]])
        _w5 = spawn(xat_sec_net_srv_worker, [me, sym("w5"), xat_sec_net_argv(ck, None, bin, ["--call", "sec-net-srv", "--args", ("(" + str(p5) + " 20000)")])])
        _w6 = spawn(xat_sec_net_srv_worker, [me, sym("w6"), xat_sec_net_argv(ckw, None, bin, ["--call", "sec-net-srv", "--args", ("(" + str(p6) + " 6000)")])])
        keys = [("0100007F:" + xat_sec_net_hex4(pf0) + " 00000000:0000 0A"), ("0100007F:" + xat_sec_net_hex4(pf1) + " 00000000:0000 0A"), ("0100007F:" + xat_sec_net_hex4(p5) + " 00000000:0000 0A"), ("0100007F:" + xat_sec_net_hex4(p6) + " 00000000:0000 0A")]
        tcp = xat_sec_net_wait_listen(keys, 80)
        if (tcp is None):
            return "SecNet handshake test listeners did not come up"
        else:
            _c1 = spawn(xat_sec_net_timed_client, [bin, ck, "silent", pf1, me, sym("c1")])
            r0 = xat_sec_net_client(bin, ck, "to-fake", pf0)
            accf = xat_sec_net_collect([sym("f0")], None)
            cap = (lambda e: ("" if (e is None) else head(tail(head(tail(e))))))(assoc(sym("f0"), accf))
            rpl = xat_sec_net_chat(p5, (cap + xat_sec_net_frame()))
            dial = xat_sec_net_chat(p5, (xat_sec_kat_rep("Z", 64) + xat_sec_net_frame()))
            chal1 = al_sub(rpl, 0, (al_len(rpl) if (al_len(rpl) < 80) else 80))
            chal2 = al_sub(dial, 0, (al_len(dial) if (al_len(dial) < 80) else 80))
            rwrong = xat_sec_net_client(bin, (ckb + "B"), "bad-cookie", p5)
            rwrong2 = xat_sec_net_client(bin, ck, "to-wrong-listener", p6)
            _g = xat_sec_net_client(bin, ck, "good", p5)
            acc = xat_sec_net_collect([sym("w5"), sym("w6"), sym("f1"), sym("c1")], accf)
            return xat_sec_net_hs_checks(acc, ck, chal1, chal2, cap, r0, rpl, dial, rwrong, rwrong2, xat_sec_net_srv_ok(acc, sym("w5")))

# Check the emitter's deadline and lock ordering alongside the healthy
# reconnect test. These checks run without a stalled or failed remote peer.
# Slice a named emitter routine out of `xa_rt_actors.aln` for structural lock/deadline ordering checks.
def xat_tcp_source_section(src, first, last):
    start = string_find(src, first, 0)
    if (start < 0):
        return ""
    else:
        end = string_find(src, last, al_wrap((start + al_len(first))))
        if (end < 0):
            return ""
        else:
            return al_sub(src, start, end)

# Verify required IR instruction tokens appear in exact source order within an emitter section.
def xat_tcp_source_ordered(src, tokens, pos):
    if (tokens is None):
        return True
    else:
        at_token = string_find(src, head(tokens), pos)
        if (at_token < 0):
            return None
        else:
            return xat_tcp_source_ordered(src, tail(tokens), al_wrap((at_token + al_len(head(tokens)))))

# Static check on `xa_rt_actors.aln` ensuring TCP reconnect lock order, shared frame deadlines, and stream retirement before unlock.
# !caps: !fs-ro
def xat_check_p5_tcp_send(dir):
    src = read_file(xat_path_join(dir, "xa_rt_actors.aln"))
    update = xat_tcp_source_section(src, "(def xa-rt-act-emit-nco-upd-lock-onto", "(def xa-rt-act-emit-nco-upd-unlk-onto")
    frame = xat_tcp_source_section(src, "(label \"rt_snd_remote\")", "(label \"rt_b_recv\")")
    write = xat_tcp_source_section(src, "(label \"rt_tcp_write_until\")", "(def xa-rt-act-emit-tcp-lock-onto")
    lock = xat_tcp_source_section(src, "(label \"rt_tcp_lock_until\")", "(def xa-rt-act-emit-tcp-helpers-onto")
    if (not al_truthy(xat_tcp_source_ordered(update, ["(lea-rip 7 \"rt_peer_lock\")", "(call \"rt_act_spin_unlock\")", "(lea-rm 7 0 16)", "(call \"rt_act_spin_lock\")"], 0))):
        return "Phase5 TCP reconnect must release the peer registry before locking the stream"
    elif (al_truthy(xat_contains(frame, "\"rt_peer_lock\"")) or (not al_truthy(xat_tcp_source_ordered(frame, ["(call \"rt_peer_lookup\")", "(call \"rt_tcp_now_ns\")", "(mov-mr 5 -104 0)", "(lea-rm 7 8 16)", "(call \"rt_tcp_lock_until\")", "(jcc \"l\" \"rt_snd_rnowait\")", "(mov-rm 10 5 -104)", "(call \"rt_tcp_write_until\")", "(jcc \"l\" \"rt_snd_retire\")", "(mov-rm 10 5 -104)", "(call \"rt_tcp_write_until\")", "(jcc \"l\" \"rt_snd_retire\")", "(label \"rt_snd_retire\")", "(mov-ri 0 -1)", "(mov-mr 8 8 0)", "(mov-ri 0 3)", "(syscall)", "(call \"rt_act_spin_unlock\")", "(label \"rt_snd_rnowait\")", "(label \"rt_snd_rfree\")", "(call \"rt_msg_free\")", "(jcc \"l\" \"rt_act_err_net\")"], 0)))):
        return "Phase5 TCP header and body must share a deadline and retire a failed stream before unlocking"
    elif (not al_truthy(xat_tcp_source_ordered(lock, ["(label \"rt_tcp_lock_retry\")", "(call \"rt_tcp_now_ns\")", "(jcc \"le\" \"rt_tcp_lock_fail\")", "(lock-xchg-mr 7 0 9)", "(mov-ri 0 35)", "(syscall)", "(jcc \"e\" \"rt_tcp_lock_retry\")", "(label \"rt_tcp_lock_acquired\")", "(call \"rt_tcp_now_ns\")", "(jcc \"ae\" \"rt_tcp_lock_expired\")", "(label \"rt_tcp_lock_expired\")", "(call \"rt_act_spin_unlock\")"], 0))):
        return "Phase5 TCP lock acquisition must sleep and obey the frame deadline"
    elif (not al_truthy(xat_tcp_source_ordered(write, ["(label \"rt_tcp_write_retry\")", "(call \"rt_tcp_now_ns\")", "(mov-rm 1 5 -32)", "(sub-rr 1 0)", "(jcc \"le\" \"rt_tcp_write_fail\")", "(mov-ri 10 16448)", "(mov-ri 0 44)", "(syscall)", "(jcc \"e\" \"rt_tcp_write_poll\")", "(label \"rt_tcp_write_poll\")", "(call \"rt_tcp_now_ns\")", "(mov-rm 1 5 -32)", "(sub-rr 1 0)", "(jcc \"le\" \"rt_tcp_write_fail\")", "(mov-mr 5 -40 1)", "(lea-rm 2 5 -48)", "(mov-ri 0 271)", "(syscall)", "(label \"rt_tcp_write_fail\")"], 0))):
        return "Phase5 TCP send and poll must consume the same monotonic frame deadline"
    else:
        return None

# Find a top-level `(def name ...)` form by symbol in a parsed example file.
def xat_p5_find_def(forms, name):
    if (forms is None):
        return None
    else:
        form = head(forms)
        if (pairp(form) and al_eq(head(form), sym("def")) and al_eq(head(tail(form)), name)):
            return form
        else:
            return xat_p5_find_def(tail(forms), name)

# The callback's connection and send must both be inside xa-try, with the
# continuation outside it so service resumes after either operation fails.
# !caps: !fs-ro
def xat_check_p5_jit_callback(dir):
    example = xat_path_join(dir, "../examples/remote_jit_tcp.aln")
    server = xat_p5_find_def(parse_lisp(read_file(example)), sym("srv-loop"))
    dispatch = nth(4, server)
    request = nth(2, dispatch)
    body = nth(3, request)
    if (al_eq(head(dispatch), sym("recv-match")) and al_eq(head(head(request)), sym("jitreq")) and al_eq(head(body), sym("let*")) and al_equal(nth(2, body), [sym("xa-try"), [sym("lambda"), None, [sym("node-connect"), 2, "127.0.0.1", sym("reply-port")], [sym("send"), sym("reply-pid"), [sym("jitresp"), [sym("quote"), sym("remote-jit-ok")], [sym("self")], sym("jit-ans")]]]]) and al_equal(nth(3, body), [sym("srv-loop")])):
        return None
    else:
        return "Phase5 remote JIT must catch callback failures and resume receiving"

# Phase 5: run dialect, pure rejects, tooling, actors/TCP, TCP lock/deadline static checks, remote-JIT callback check, and SecNet/KAT suites.
# !caps: (!io !fs !exec !actors)
def xat_run_phase5(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    e = xat_first_err([xat_run_phase5_dialect(comp, eval_bin, td), xat_check_pure_rejects(comp, td, [["defvar", "(defvar *g* 1)\n(defun f () *g*)\n", "Pure error"], ["global-setq", "(defun f () (setq *x* 2))\n", "Pure error"], ["captured-setq", "(defun f (n) (let ((x n)) (lambda (d) (setq x (+ x d)) x)))\n", "Pure error"], ["while", "(defun f () (while t 1))\n", "Pure error"], ["bang-pure", "(defun f (x) !pure x)\n", "Capability error"]]), xat_run_phase5_tools(comp, td), xat_run_phase5_actors_tcp(comp, eval_bin, td), xat_check_p5_tcp_send(cfg.get("dir")), xat_check_p5_jit_callback(cfg.get("dir")), xat_sec_net_run(comp, eval_bin, td)])
    if (not (e is None)):
        return e
    else:
        ms = xat_ms_since(t0)
        print(("  [PASS] Phase 5 (" + str(ms) + " ms): " + "Pass-5 pure-by-default dialect (vec/values/fx/case/HAMT/bytes), 5 legacy rejects, " + "--shake/--profile/xa-jit-call/--compile-daemon, " + "actors+5k ring+1MiB zero-copy eq=(t t t), 2-proc TCP remote JIT OK, " + "TCP transport loopback + mutual HMAC-SHA256 handshake (no cookie on the wire, replay/fake-peer rejected) + SHA-256/HMAC KATs OK"))
        return None

# Verify Pass-6 OS and binary builtins (`sys-argv`, `sys-mkdir/stat/readdir/rename/unlink`, `sys-time-ns`, `sys-exec`, `bytes-u32/u64-at`).
# !caps: (!io !fs !exec)
def xat_verify_os_builtins(td):
    av = sys_argv()
    t1 = sys_time_ns()
    sub = xat_path_join(td, "os_sub")
    f1 = xat_path_join(sub, "f1.txt")
    f2 = xat_path_join(sub, "f2.txt")
    if ((pairp(av) is None) or (stringp(head(av)) is None)):
        return "Phase6 sys-argv invalid"
    elif (sys_mkdir(sub) is None):
        return "Phase6 sys-mkdir failed"
    else:
        st_d = sys_stat(sub)
        if ((st_d is None) or (nth(3, st_d) is None)):
            return "Phase6 sys-stat dir failed"
        else:
            write_file(f1, "hello-p6!")
            st_f = sys_stat(f1)
            rd = sys_readdir(sub)
            if ((st_f is None) or (not al_num_eq(head(st_f), 9)) or (head(tail(st_f)) <= 0) or (not (nth(3, st_f) is None))):
                return "Phase6 sys-stat file failed"
            elif ((not al_equal(xat_list_len(rd), 1)) or (not al_equal(head(rd), "f1.txt"))):
                return ("Phase6 sys-readdir mismatch: " + format_sexp(rd))
            elif (sys_rename(f1, f2) is None):
                return "Phase6 sys-rename failed"
            elif ((not (sys_stat(f1) is None)) or (sys_stat(f2) is None)):
                return "Phase6 sys-rename post-stat failed"
            elif (sys_unlink(f2) is None):
                return "Phase6 sys-unlink failed"
            elif (not (sys_stat(f2) is None)):
                return "Phase6 sys-unlink post-stat failed"
            else:
                t2 = sys_time_ns()
                ex_ok = sys_exec(["cat"], "pipe-ok-42")
                ex_fl = sys_exec(["false"], "")
                raw = bytes_concat([bytes_u32(305419896), bytes_u64(1147797409030816545), bytes_u64(18446744073709551615)])
                u32v = bytes_u32_at(raw, 0)
                u64a = bytes_u64_at(raw, 4)
                u64b = bytes_u64_at(raw, 12)
                if (not (numberp(t1) and (t1 > 0) and (t2 >= t1))):
                    return "Phase6 sys-time-ns non-monotonic"
                elif (not (al_num_eq(head(ex_ok), 0) and al_equal(head(tail(ex_ok)), "pipe-ok-42") and al_equal(nth(2, ex_ok), ""))):
                    return "Phase6 sys-exec cat mismatch"
                elif (not al_num_eq(head(ex_fl), 1)):
                    return "Phase6 sys-exec false expected rc=1"
                elif (not (al_num_eq(u32v, 305419896) and al_num_eq(u64a, 1147797409030816545) and al_num_eq(u64b, 18446744073709551615))):
                    return "Phase6 bytes-u32-at / bytes-u64-at mismatch"
                else:
                    return None

# Run `alien-eval --self-test` when the evaluator binary is present.
# !caps: (!fs-ro !exec)
def xat_verify_eval_bin(eval_bin):
    if (al_equal(eval_bin, "") or (xat_stat_exists(eval_bin) is None)):
        return (None, "eval:skip")
    else:
        ok, out, err = xat_exec_check([eval_bin, "--self-test"], "", "Phase6 eval --self-test")
        if al_truthy(ok):
            return (None, "eval:PASS")
        else:
            return (out, "eval:FAIL")

# Run `alien-link --self-test` plus cold, warm, and 1-file-edit incremental XAO link verification.
# !caps: (!fs !exec)
def xat_verify_linker_bin(linker_bin, comp, td):
    if (al_equal(linker_bin, "") or (xat_stat_exists(linker_bin) is None)):
        return (None, "linker:skip")
    else:
        ok0, out0, err0 = xat_exec_check([linker_bin, "--self-test"], "", "Phase6 linker --self-test")
        if (ok0 is None):
            return (out0, "linker:FAIL")
        else:
            xa = xat_path_join(td, "xao_a.aln")
            xb = xat_path_join(td, "xao_b.aln")
            xm = xat_path_join(td, "xao.manifest")
            xc = xat_path_join(td, "xao_cache")
            xe = xat_path_join(td, "xao_linked_elf")
            write_file(xa, "(defun bias () 10)\n(defun-local h (x) (fx+ x 1))\n(defun fa (x) (fx+ (h x) (bias)))\n")
            write_file(xb, "(defun-local h (x) (fx* x 2))\n(defun fb (x) (fx+ (fa x) (h x)))\n")
            write_file(xm, (xa + "\n" + xb + "\n"))
            ok1, out1, err1 = xat_exec_check([linker_bin, "--manifest", xm, "--out-elf", xe, "--compiler", comp, "--cache-dir", xc, "--workers", "2"], "", "Phase6 linker cold")
            if (ok1 is None):
                return (out1, "linker:FAIL")
            else:
                okr1, outr1, errr1 = xat_exec_check([xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run1")
                if ((okr1 is None) or (not al_equal(xat_trim(outr1), "26"))):
                    return (("Phase6 linker run1 expected 26 got " + outr1), "linker:FAIL")
                else:
                    ok2, out2, err2 = xat_exec_check([linker_bin, "--manifest", xm, "--out-elf", xe, "--compiler", comp, "--cache-dir", xc, "--workers", "2"], "", "Phase6 linker warm")
                    if (ok2 is None):
                        return (out2, "linker:FAIL")
                    else:
                        write_file(xb, "(defun-local h (x) (fx* x 3))\n(defun fb (x) (fx+ (fa x) (h x)))\n")
                        ok3, out3, err3 = xat_exec_check([linker_bin, "--manifest", xm, "--out-elf", xe, "--compiler", comp, "--cache-dir", xc, "--workers", "2"], "", "Phase6 linker 1-edit")
                        if (ok3 is None):
                            return (out3, "linker:FAIL")
                        else:
                            okr2, outr2, errr2 = xat_exec_check([xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run2")
                            if ((okr2 is None) or (not al_equal(xat_trim(outr2), "31"))):
                                return (("Phase6 linker run2 expected 31 got " + outr2), "linker:FAIL")
                            else:
                                return (None, "linker:PASS")

# Cross-module interface regression (structs, ADTs + match, uniqueness, static types, cache exactness)
# Replace the first occurrence of a substring in a string to synthesize incremental source edits.
def xat_replace_first(s, old, new):
    i = string_find(s, old, 0)
    if (i < 0):
        return s
    else:
        return (al_sub(s, 0, i) + new + al_sub(s, al_wrap((i + al_len(old))), al_len(s)))

# Construct the `alien-link --json` argument vector for cross-module XAO regression tests.
def xat_xm_link_argv(linker, comp, man, elf, cache):
    return [linker, "--manifest", man, "--out-elf", elf, "--compiler", comp, "--cache-dir", cache, "--workers", "2", "--json"]

# Link must succeed and report exactly `want-umiss` user-object recompiles; returns nil or an error string
# !caps: !exec
def xat_xm_link(linker, comp, man, elf, cache, want_umiss, label):
    ok, out, err = xat_exec_check(xat_xm_link_argv(linker, comp, man, elf, cache), "", label)
    if (ok is None):
        return out
    elif (al_truthy(want_umiss) and (not al_truthy(xat_contains(out, ("\"user_misses\": " + str(want_umiss) + ","))))):
        return (label + " expected user_misses=" + str(want_umiss) + " got: " + xat_trunc(out, 400))
    else:
        return None

# Execute a cross-module linked binary's 0-arg entry function and assert exact trimmed output.
# !caps: !exec
def xat_xm_run(elf, fn, want, label):
    ok, out, err = xat_exec_check([elf, "--call", fn, "--args", "()"], "", label)
    if ((ok is None) or (not al_equal(xat_trim(out), want))):
        return (label + " expected " + want + " got " + xat_trunc(out, 160))
    else:
        return None

# Assert that `alien-link` fails with expected error tokens on an invalid cross-module build.
# !caps: !exec
def xat_xm_reject(linker, comp, man, elf, cache, toks, label):
    return xat_expect_fail_tokens(xat_xm_link_argv(linker, comp, man, elf, cache), toks, label)

# Return cross-module base unit A defining structs, generic `Box`/`Opt`, ADT `E`, unique `mut`, and typed `fa`.
def xat_xm_a0():
    return string_join(["(struct P (x any) (y any))", "(struct Q (a i64) (b i64))", "(struct V (x f64) (y f64))", "(struct (Box a) (v a))", "(data E (Lit (n i64)) (Neg (e E)) Zero)", "(data (Opt a) (Some (v a)) None)", "(def mut ((v !vec)) -> !vec (vec-set v 0 99))", "(def fa ((x i64)) -> i64 (+ x 1))", ""], "\n")

# Return cross-module consumer unit B exercising A's structs, ADTs, match, predicates, uniqueness, and generics.
def xat_xm_b():
    return string_join(["(def tb ()", "  (let ((p (make-P 1 2)) (q (make-Q 3 4)) (v (make-V (f64 3) (f64 5))) (e (Neg (Lit 5))))", "    (+ (+ (P-x p) (Q-b q)) (+ (match e ((Neg (Lit n)) n) (_ 0)) (if (f64> (V-y v) (f64 2)) 100 0)))))", "(def tp () (if (and (P-p (make-P 1 2)) (and (E-p (Zero)) (Lit-p (Lit 1)))) 1 0))", "(def t2 () (vec-ref (mut (vec 1 2 3)) 0))", "(def tg () (let ((b (make-Box 7)) (o (Some 8))) (+ (Box-v b) (match o ((Some z) z) (None 0)))))", "(def tq ((q Q)) -> i64 (Q-a q))", "(def tqq () (tq (make-Q 9 1)))", ""], "\n")

# Verify cross-module XAO linking: structs/ADTs/generics/uniqueness, body-edit caching, interface invalidation, and cross-module type/uniqueness rejects.
# !caps: (!fs !exec)
def xat_verify_linker_xmod(linker_bin, comp, td):
    if (al_equal(linker_bin, "") or (xat_stat_exists(linker_bin) is None)):
        return None
    else:
        xa = xat_path_join(td, "xm_a.aln")
        xb = xat_path_join(td, "xm_b.aln")
        xd = xat_path_join(td, "xm_d.aln")
        xn = xat_path_join(td, "xm_n.aln")
        xm = xat_path_join(td, "xm.manifest")
        xmn = xat_path_join(td, "xm_n.manifest")
        xc = xat_path_join(td, "xao_cache")
        xe = xat_path_join(td, "xm_elf")
        a0 = xat_xm_a0()
        write_file(xa, a0)
        write_file(xb, xat_xm_b())
        write_file(xd, "(def dd () 5)\n")
        write_file(xm, (xa + "\n" + xb + "\n" + xd + "\n"))
        write_file(xmn, (xa + "\n" + xn + "\n"))
        return al_or(xat_xm_link(linker_bin, comp, xm, xe, xc, None, "Phase6 xmod cold"), lambda: al_or(xat_xm_run(xe, "tb", "110", "Phase6 xmod struct/ADT/match"), lambda: al_or(xat_xm_run(xe, "tp", "1", "Phase6 xmod predicates"), lambda: al_or(xat_xm_run(xe, "t2", "99", "Phase6 xmod unique call"), lambda: al_or(xat_xm_run(xe, "tg", "15", "Phase6 xmod generic struct/data"), lambda: al_or(xat_xm_run(xe, "tqq", "9", "Phase6 xmod typed struct param"), lambda: (write_file(xa, (a0 + ";; body-only edit\n(def fz () 3)\n")), al_or(xat_xm_link(linker_bin, comp, xm, xe, xc, 1, "Phase6 xmod 1-edit (body)"), lambda: al_or(xat_xm_run(xe, "tb", "110", "Phase6 xmod after body edit"), lambda: (write_file(xa, xat_replace_first(a0, "(struct P (x any) (y any))", "(struct P (x any) (y any) (z any))")), al_or(xat_xm_reject(linker_bin, comp, xm, xe, xc, ["make-p"], "Phase6 xmod interface edit reaches B"), lambda: (write_file(xa, a0), al_or(xat_xm_link(linker_bin, comp, xm, xe, xc, 0, "Phase6 xmod revert reuses objects"), lambda: al_or(xat_xm_run(xe, "tb", "110", "Phase6 xmod after revert"), lambda: (write_file(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n"), al_or(xat_xm_reject(linker_bin, comp, xmn, xe, xc, ["Uniqueness error"], "Phase6 xmod uniqueness (shared vec)"), lambda: (write_file(xn, "(def t5 () (let ((f mut)) 1))\n"), al_or(xat_xm_reject(linker_bin, comp, xmn, xe, xc, ["first-class"], "Phase6 xmod uniqueness (first-class)"), lambda: (write_file(xn, "(def t6 () (fa \"str\"))\n"), al_or(xat_xm_reject(linker_bin, comp, xmn, xe, xc, ["Type error"], "Phase6 xmod static type error"), lambda: (write_file(xa, xat_replace_first(a0, "(def mut ((v !vec)) -> !vec", "(def mut ((v vec)) -> vec")), write_file(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n"), xat_xm_link(linker_bin, comp, xmn, xe, xc, None, "Phase6 xmod unique->plain signature change"))[-1]))[-1]))[-1]))[-1])))[-1]))[-1])))[-1]))))))

# Verify the standalone `alien` CLI compiles and runs a program on both ELF and (when available) GAS backends.
# !caps: (!io !fs !exec)
def xat_verify_cli_bin(cli_bin, comp, td):
    if (al_equal(cli_bin, "") or (xat_stat_exists(cli_bin) is None)):
        return (None, "cli:skip")
    else:
        src = xat_path_join(td, "cli_demo.aln")
        write_file(src, "(defun sq-sum (n acc) (if (<= n 0) acc (sq-sum (- n 1) (+ acc (* n n)))))\n")
        ok1, out1, err1 = xat_exec_check([cli_bin, "--native-compiler", comp, "--file", src, "--run", "sq-sum", "--args", "(100 0)"], "", "Phase6 cli ELF")
        if ((ok1 is None) or (not al_equal(xat_last_nonempty_line(out1), "338350"))):
            return (("Phase6 cli ELF mismatch: " + out1), "cli:FAIL")
        elif (not al_truthy(xat_gas_available())):
            xat_skip(("as" if al_equal(xat_which("as"), "") else "ld"), "Phase6 cli --backend gas", td)
            return (None, "cli:PASS(gas skipped)")
        else:
            ok2, out2, err2 = xat_exec_check([cli_bin, "--native-compiler", comp, "--backend", "gas", "--file", src, "--run", "sq-sum", "--args", "(100 0)"], "", "Phase6 cli --backend gas")
            if ((ok2 is None) or (not al_equal(xat_last_nonempty_line(out2), "338350"))):
                return (("Phase6 cli --backend gas mismatch: " + out2), "cli:FAIL")
            else:
                return (None, "cli:PASS")

# Phase 6: verify Pass-6 OS/binary builtins, `alien-eval`, `alien-link` (+ cross-module), and `alien` CLI integration.
# !caps: (!io !fs !exec)
def xat_run_phase6(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    e_os = xat_verify_os_builtins(td)
    if (not (e_os is None)):
        return e_os
    else:
        e_ev, s_ev = xat_verify_eval_bin(cfg.get("eval"))
        if (not (e_ev is None)):
            return e_ev
        else:
            e_lk, s_lk = xat_verify_linker_bin(cfg.get("linker"), comp, td)
            if (not (e_lk is None)):
                return e_lk
            else:
                e_cl, s_cl = xat_verify_cli_bin(cfg.get("cli"), comp, td)
                if (not (e_cl is None)):
                    return e_cl
                else:
                    e_xm = xat_verify_linker_xmod(cfg.get("linker"), comp, td)
                    if (not (e_xm is None)):
                        return e_xm
                    else:
                        ms = xat_ms_since(t0)
                        print(("  [PASS] Phase 6 (" + str(ms) + " ms): " + "10/10 Pass-6 OS/binary builtins OK, " + s_ev + ", " + s_lk + "+xmod, " + s_cl))
                        return None

# Return the Phase 7 Wave 1-3 fixture testing SSE2 scanners, slices+GC, HAMT, f64, `defstruct`+`match`, 32-way `pvec`, `pmap`, and 8-actor `sys-exec`.
def xat_p7_v2_src():
    return string_join(["(defstruct p7-pt x y)", "(defstruct p7-box tag val)", "(defun p7-rep-loop (s k acc) (if (fx<= k 0) (bytes-concat acc) (p7-rep-loop s (fx- k 1) (cons s acc))))", "(defun p7-rep (s k) (p7-rep-loop s k nil))", "(defun p7-churn (n acc) (if (fx<= n 0) (car acc) (p7-churn (fx- n 1) (cons (list n (string-append \"g\" (number-to-string n))) nil))))", "(defun p7-sse ()", "  (let* ((ws70 (p7-rep \" \" 70))", "         (ws-long (string-append ws70 \"atom;end\"))", "         (a72 (p7-rep \"x\" 72))", "         (sa-long (string-append a72 \";comment\"))", "         (fb-long (string-append (p7-rep \"a\" 65) \"Z\" (p7-rep \"b\" 10)))", "         (b (bytes-concat (list (bytes-u64 123456789012345) (bytes-u64 -42) (bytes-u64 18446744073709551615) (bytes-u64 9223372036854775808)))))", "    (list", "      (bytes-skip-ws \"  \\t\\nhello\" 0)", "      (bytes-skip-ws \"  \\t\\nhello\" 4)", "      (bytes-skip-ws \"   \\t\\r\\n\" 0)", "      (bytes-skip-ws ws-long 0)", "      (bytes-skip-ws ws-long 15)", "      (bytes-skip-ws ws70 0)", "      (bytes-scan-atom \"hello-world(1)\" 0)", "      (bytes-scan-atom \"  foo)bar\" 2)", "      (bytes-scan-atom \"(abc)\" 0)", "      (bytes-scan-atom \"plain\" 0)", "      (bytes-scan-atom sa-long 0)", "      (bytes-scan-atom sa-long 50)", "      (bytes-scan-atom a72 0)", "      (bytes-find-byte \"hello!\" 0 111)", "      (bytes-find-byte \"hello!\" 5 111)", "      (bytes-find-byte \"hello!\" 0 122)", "      (bytes-find-byte fb-long 0 90)", "      (bytes-find-byte fb-long 65 90)", "      (bytes-find-byte fb-long 66 90)", "      (bytes-find-byte fb-long 0 113)", "      (bytes-i64-at b 0)", "      (bytes-i64-at b 8)", "      (bytes-i64-at b 16)", "      (bytes-i64-at b 24))))", "(defun p7-slice ()", "  (let* ((dyn (string-append (p7-rep \"X\" 40) \"FooBarBaz\" (p7-rep \"Y\" 40)))", "         (s1 (slice dyn 38 52))", "         (s2 (slice s1 2 11))", "         (s3 (slice s2 3 6))", "         (s0 (slice s2 0 0))", "         (sch (slice s2 0 1))", "         (_gc (p7-churn 12000 nil)))", "    (list", "      (slicep s2) (slicep dyn) (slicep nil)", "      (slice-len s0) (slice-len s1) (slice-len s2) (slice-len s3)", "      (slice-ref s2 0) (slice-ref s2 8) (slice-ref s2 -1) (slice-ref s2 -9)", "      (slice-to-string s0) (slice-to-string sch) (slice-to-string s3)", "      (eq (slice-to-symbol s3) 'bar)", "      (eq (slice-to-symbol (slice s2 0 3)) 'foo)", "      (slice-eq s3 \"Bar\")", "      (slice-eq \"Bar\" s3)", "      (slice-eq s3 (slice \"zzBarww\" 2 5))", "      (slice-eq s3 \"Baz\")", "      (slice-eq s2 s3)", "      (equal s3 (slice \"zzBarww\" 2 5)))))", "(defun p7-hamt-build (i n m) (if (fx>= i n) m (p7-hamt-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (fx* i i)))))", "(defun p7-hamt-sum (i n m acc) (if (fx>= i n) acc (p7-hamt-sum (fx+ i 1) n m (fx+ acc (map-get m (string-append \"k\" (number-to-string i)))))))", "(defun p7-hamt-del-evens (i n m) (if (fx>= i n) m (p7-hamt-del-evens (fx+ i 2) n (map-del m (string-append \"k\" (number-to-string i))))))", "(defun p7-hamt ()", "  (let* ((m500 (p7-hamt-build 0 500 (make-map)))", "         (tot (p7-hamt-sum 0 500 m500 0))", "         (m250 (p7-hamt-del-evens 0 500 m500))", "         (m-noop (map-put m500 \"k42\" 1764))", "         (ma (map-put (make-map) 'alpha 123))", "         (ma-noop (map-put ma 'alpha 123))", "         (ma-diff (map-put ma 'alpha 124))", "         (mp (map-from-pairs (list (cons 'x 10) (cons \"y\" 20) (cons 'x 77))))", "         (me (map-from-pairs nil))", "         (mm (map-merge (map-from-pairs '((a . 1) (b . 2))) (map-from-pairs '((b . 99) (c . 3))))))", "    (list", "      (map-len m500) tot (map-len m250)", "      (map-has m250 \"k0\") (map-has m250 \"k498\") (map-get m250 \"k499\")", "      (map-len m500) (map-get m500 \"k100\")", "      (eq m500 m-noop) (eq ma ma-noop) (eq ma ma-diff)", "      (map-len mp) (map-get mp 'x) (map-get mp \"y\") (map-len me)", "      (map-len mm) (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)", "      (equal (map-merge mm (make-map)) mm))))", "(defun p7-f64 ()", "  (let* ((v0 (f64-vec-from-list nil))", "         (va (f64-vec-from-list (list (f64 \"1.5\") 2 (f64 \"-3.0\"))))", "         (vb (f64-vec-from-list (list 4 (f64 \"5.0\") 6))))", "    (list", "      (f64p (f64 5)) (f64p 5) (f64p \"5.0\")", "      (f64->str (f64 42)) (f64->str (f64 \"-3.25\"))", "      (f64->int (f64 \"3.75\")) (f64->int (f64 \"-3.75\"))", "      (f64->str (f64+ (f64 \"1.5\") (f64 \"2.25\")))", "      (f64->str (f64- (f64 10) (f64 \"3.5\")))", "      (f64->str (f64* (f64 \"2.5\") (f64 4)))", "      (f64->str (f64/ (f64 9) (f64 4)))", "      (f64->str (f64sqrt (f64 \"2.25\")))", "      (f64< (f64 \"1.5\") (f64 \"2.0\")) (f64< (f64 \"2.0\") (f64 \"1.5\"))", "      (f64> (f64 \"2.0\") (f64 \"1.5\")) (f64> (f64 \"1.5\") (f64 \"2.0\"))", "      (f64= (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\"))) (f64= (f64 1) (f64 2))", "      (equal (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\")))", "      (f64-vec-len v0) (f64-vec-len va)", "      (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-ref va 2))", "      (f64->str (f64-vec-dot va vb)))))", "(defun p7-match-sum (xs acc) (match xs (nil acc) ((cons h tl) (p7-match-sum tl (fx+ acc h)))))", "(defun p7-match-cnt (n acc) (match n (0 acc) (_ (p7-match-cnt (fx- n 1) (fx+ acc 1)))))", "(defun p7-struct-match ()", "  (let* ((p1 (make-p7-pt 10 20))", "         (p2 (p7-pt-with-x p1 99))", "         (bx (make-p7-box 'ok p1)))", "    (list", "      (p7-pt-p p1) (p7-pt-p '(1 2))", "      (p7-pt-x p1) (p7-pt-y p1) (p7-pt-x p2) (p7-pt-y p2)", "      (match bx ((p7-box 'ok (p7-pt a b)) (fx+ a b)) (_ -1))", "      (match '(10 20 30) ((list a b c) (fx+ a (fx* b c))) (_ 0))", "      (match '(7 8 9) ((cons h (cons m _)) (fx+ h m)) (_ 0))", "      (match 'unmatched ((list x) x) (_ 'wild-hit))", "      (p7-match-sum '(1 2 3 4 5 6 7 8 9 10) 0)", "      (p7-match-cnt 100000 0))))", "(defun p7-pvec-build (i n pv) (if (fx>= i n) pv (p7-pvec-build (fx+ i 1) n (pvec-push pv i))))", "(defun p7-pvec ()", "  (let* ((pv0 (pvec-empty))", "         (pv1 (p7-pvec-build 0 1500 pv0))", "         (pv2 (pvec-set pv1 500 999999))", "         (pv3 (pvec-set pv2 -1 888888)))", "    (list", "      (pvecp pv0) (pvecp #(1 2)) (pvecp nil)", "      (pvec-len pv0) (pvec-len pv1) (pvec-len pv3)", "      (pvec-ref pv1 0) (pvec-ref pv1 31) (pvec-ref pv1 32)", "      (pvec-ref pv1 500) (pvec-ref pv1 1023) (pvec-ref pv1 1024)", "      (pvec-ref pv1 1055) (pvec-ref pv1 1056) (pvec-ref pv1 1499)", "      (pvec-ref pv1 -1) (pvec-ref pv1 -1500)", "      (pvec-ref pv2 500) (pvec-ref pv2 1499)", "      (pvec-ref pv3 500) (pvec-ref pv3 -1))))", "(defun p7-row-add10 (row) (if (null row) nil (cons (fx+ (car row) 10) (p7-row-add10 (cdr row)))))", "(defun p7-pmap () !actors", "  (list", "    (pmap (lambda (x) (fx* x x)) '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16))", "    (pmap p7-row-add10 '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))", "    (pmap (lambda (x) (fx+ x 1)) nil)", "    (pmap (lambda (x) (fx+ x 1)) '(41))))", "(defun p7-exec-loop (id k) !exec", "  (if (fx<= k 0) t", "    (let* ((pay (string-append \"w\" (number-to-string id) \"-\" (number-to-string k)))", "           (res (sys-exec (list \"cat\") pay)))", "      (if (and (fx= (car res) 0) (equal (cadr res) pay) (equal (nth 2 res) \"\"))", "        (p7-exec-loop id (fx- k 1)) nil))))", "(defun p7-exec-worker (parent id) (!actors !exec) (send parent (cons id (p7-exec-loop id 4))))", "(defun p7-spawn8 (me i) (!actors !exec) (if (fx>= i 8) nil (progn (spawn p7-exec-worker (list me i)) (p7-spawn8 me (fx+ i 1)))))", "(defun p7-collect8 (rem okc) !actors (if (fx<= rem 0) okc (let ((m (recv))) (p7-collect8 (fx- rem 1) (if (cdr m) (fx+ okc 1) okc)))))", "(defun p7-exec-actors () (!actors !exec) (let ((me (self))) (p7-spawn8 me 0) (let ((n (p7-collect8 8 0))) (list (fx= n 8) n))))"], "\n")

# Verify every Phase 7 feature call matches expected output under both normal heap and 64KB GC.
# !caps: !exec
def xat_check_p7_calls(bp, calls):
    if (calls is None):
        return None
    else:
        c = head(calls)
        fn = head(c)
        exp = head(tail(c))
        ok1, out1, err1 = xat_exec_check([bp, "--call", fn], "", ("P7 AOT " + fn))
        if ((ok1 is None) or (not al_equal(xat_trim(out1), exp))):
            return ("Phase7 AOT " + fn + " mismatch:\n  GOT=" + xat_trim(out1) + "\n  EXP=" + exp)
        else:
            ok2, out2, err2 = xat_exec_check([bp, "--gc-size", "65536", "--call", fn], "", ("P7 GC64K " + fn))
            if ((ok2 is None) or (not al_equal(xat_trim(out2), exp))):
                return ("Phase7 GC64K " + fn + " mismatch:\n  GOT=" + xat_trim(out2) + "\n  EXP=" + exp)
            else:
                return xat_check_p7_calls(bp, tail(calls))

# Phase 7: compile and verify all Wave 1-3 Alien v2 runtime capabilities, static/objdump checks, and slice GC survival.
# !caps: (!io !fs !exec)
def xat_run_phase7(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    lp = xat_path_join(td, "p7_v2.aln")
    bp = xat_path_join(td, "p7_v2_elf")
    write_file(lp, xat_p7_v2_src())
    ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "Phase7 v2")
    if (not (ce is None)):
        return ce
    else:
        e_bin = xat_first_err([xat_check_ldd_static(bp, "Phase7 ELF64"), xat_check_objdump_elf(bp, "Phase7 ELF64")])
        if (not (e_bin is None)):
            return e_bin
        else:
            exp_sse = "(4 4 6 70 70 70 11 5 0 5 72 72 72 4 -1 -1 65 65 -1 -1 123456789012345 -42 -1 -9223372036854775808)"
            exp_sl = "(t nil nil 0 14 9 3 70 122 122 70 \"\" \"F\" \"Bar\" t t t t t nil nil t)"
            exp_hm = "(500 41541750 250 nil nil 249001 500 10000 t t nil 2 77 20 0 3 1 99 3 t)"
            exp_f64 = "(t nil nil \"42.0\" \"-3.25\" 3 -3 \"3.75\" \"6.5\" \"10.0\" \"2.25\" \"1.5\" t nil t nil t nil t 0 3 \"1.5\" \"-3.0\" \"-2.0\")"
            exp_sm = "(t nil 10 20 99 20 30 610 15 wild-hit 55 100000)"
            exp_pv = "(t nil nil 0 1500 1500 0 31 32 500 1023 1024 1055 1056 1499 1499 0 999999 1499 999999 888888)"
            exp_pm = "((1 4 9 16 25 36 49 64 81 100 121 144 169 196 225 256) ((11 12 13 14) (15 16 17 18) (19 20 21 22) (23 24 25 26)) nil (42))"
            exp_ex = "(t 8)"
            e_calls = xat_check_p7_calls(bp, [["p7-sse", exp_sse], ["p7-slice", exp_sl], ["p7-hamt", exp_hm], ["p7-f64", exp_f64], ["p7-struct-match", exp_sm], ["p7-pvec", exp_pv], ["p7-pmap", exp_pm], ["p7-exec-actors", exp_ex]])
            if (not (e_calls is None)):
                return e_calls
            else:
                ok_g, out_g, err_g = xat_exec_check([bp, "--gc-size", "65536", "--gc-stats", "--call", "p7-slice"], "", "Phase7 slice GC stats")
                if ((ok_g is None) or (not al_equal(xat_trim(out_g), exp_sl))):
                    return ("Phase7 slice GC64K stats mismatch: " + out_g)
                else:
                    gc_n = xat_extract_int_after(err_g, "GC_COLLECTIONS=")
                    if (gc_n < 3):
                        return ("Phase7 slice expected >=3 GCs, got " + str(gc_n))
                    else:
                        ms = xat_ms_since(t0)
                        print(("  [PASS] Phase 7 (" + str(ms) + " ms): " + "Wave 1-3 pure-by-default + " + xat_objdump_note() + ": SSE2, slice+GC(" + str(gc_n) + "), " + "HAMT(eq-noop/merge), f64+vec, defstruct+match(100k TCO), " + "pvec(1500), pmap(pool+nested), 8-actor sys-exec OK"))
                        return None

# Return the Phase 8 -O2 differential fixture exercising leaf TCO, escape slices, FBIP spine reuse, `mv-let`, 6-arg TCO, cons batching, and peel inlining.
def xat_p8_o2_src():
    return string_join(["(defun o2-make-alist (n acc)", "  (if (fx<= n 0) acc", "    (o2-make-alist (fx- n 1)", "      (cons (cons (string-to-symbol (string-append \"k\" (number-to-string n))) (fx* n 3)) acc))))", "(defun o2-lenv-find (key env)", "  (if (null env) nil", "    (if (eq (car (car env)) key)", "      (cdr (car env))", "      (o2-lenv-find key (cdr env)))))", "(defun o2-sum-bytes (s i n acc)", "  (if (fx>= i n) acc", "    (o2-sum-bytes s (fx+ i 1) n (fx+ acc (char-code-at s i)))))", "(defun o2-swap-loop (n a b)", "  (if (fx<= n 0) (list a b)", "    (o2-swap-loop (fx- n 1) b (fx+ a 1))))", "(defun o2-slice-sym (s i j)", "  (let ((sl (slice s i j)))", "    (slice-to-symbol sl)))", "(defun o2-slice-branch (s i j flag tbl)", "  (let ((sl (slice s i j)))", "    (if flag (slice-to-symbol sl) (map-get tbl sl))))", "(defun o2-slice-sink (s i j tbl val)", "  (let ((sl (slice s i j)))", "    (if (map-has tbl sl)", "      (map-get tbl sl)", "      (let ((m2 (map-put tbl sl val)))", "        (list (map-len m2) (map-get m2 (substring s i j)))))))", "(defun o2-slice-eq-check (s i j)", "  (let ((sl (slice s i j)))", "    (list (slice-eq sl \"Gamma\") (slice-eq \"Gamma\" sl) (slice-eq sl \"Delta\"))))", "(defun-local o2-fbip-loop (n stk acc)", "  (if (fx<= n 0)", "    (list acc (car (car stk)))", "    (if (fx= (fxmod n 3) 0)", "      (o2-fbip-loop (fx- n 1) (cons nil stk) (fx+ acc 1))", "      (o2-fbip-loop (fx- n 1) (cons (cons n (car stk)) (cdr stk)) (fx+ acc (fxmod n 7))))))", "(defun-local o2-fbip-nil-guard (n stk acc)", "  (if (fx<= n 0)", "    (list acc (car stk))", "    (o2-fbip-nil-guard (fx- n 1) (cons n (cdr stk)) (fx+ acc n))))", "(defun o2-mv-leaf (x)", "  (if (fx< x 0)", "    (error \"o2-mv-leaf: negative\")", "    (values (fx+ x 1) (fx* x 2) (fx- x 3))))", "(defun o2-mv3 (x)", "  (if (fx= x 0)", "    (values 0 0 0)", "    (o2-mv-leaf x)))", "(defun o2-mv-use (x)", "  (mv-let (a b c) (o2-mv3 x)", "    (list a b c)))", "(defun o2-tco6 (n idx a b c d)", "  (if (fx<= n 0)", "    (list idx a b c d)", "    (let* ((p (cons (fx+ n a) (fx+ idx b)))", "           (u (car p))", "           (v (cdr p)))", "      (o2-tco6 (fx- n 1) (fx+ idx (fxmod (fx+ u v) 7)) a b c d))))", "(defun o2-cons-batch (n acc)", "  (if (fx<= n 0)", "    (list (car (car acc)) (cdr (car acc)) (car (cdr acc)))", "    (o2-cons-batch (fx- n 1) (cons (cons n (fx+ n 1)) (cons (fx* n 2) acc)))))", "(defun o2-skip-line (s i n)", "  (if (fx>= i n) i", "    (if (fx= (char-code-at s i) 10) (fx+ i 1)", "      (o2-skip-line s (fx+ i 1) n))))", "(defun o2-skip-ws (s i n)", "  (if (fx>= i n) i", "    (let ((c (char-code-at s i)))", "      (if (or (fx= c 32) (or (fx= c 9) (or (fx= c 10) (fx= c 13))))", "        (o2-skip-ws s (fx+ i 1) n)", "        (if (fx= c 59)", "          (o2-skip-ws s (o2-skip-line s (fx+ i 1) n) n)", "          i)))))", "(defun o2-run-all ()", "  (let* ((env (o2-make-alist 50 nil))", "         (tbl0 (map-put (map-put (make-map) \"Alpha\" 123) \"Gamma\" 456))", "         (tbls (map-put (map-put (make-map) (slice \"zzAlphaww\" 2 7) 888) (slice \"qqGammaee\" 2 7) 999))", "         (s-ws \"  \\t; skip comment\\n  ; second\\n  target\")", "         (pos (o2-skip-ws s-ws 0 (string-length s-ws))))", "    (list", "      (o2-lenv-find 'k1 env) (o2-lenv-find 'k25 env) (o2-lenv-find 'k50 env) (o2-lenv-find 'nope env)", "      (o2-sum-bytes \"Hello-O2!\" 0 9 0)", "      (o2-swap-loop 101 10 20)", "      (eq (o2-slice-sym \"xxAlphayy\" 2 7) 'alpha)", "      (eq (o2-slice-branch \"xxAlphayy\" 2 7 t tbl0) 'alpha)", "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbl0)", "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbls)", "      (o2-slice-branch \"xxMissing\" 2 9 nil tbls)", "      (o2-slice-sink \"xxAlphayy\" 2 7 tbl0 99)", "      (o2-slice-sink \"xxBetayy\" 2 6 tbl0 777)", "      (o2-slice-eq-check \"zzGammaww\" 2 7)", "      (o2-fbip-loop 5000 (list nil) 0)", "      (o2-fbip-nil-guard 10 nil 0)", "      (o2-mv-use 0)", "      (o2-mv-use 7)", "      (o2-tco6 200 1 11 22 33 44)", "      (o2-cons-batch 4000 nil)", "      pos", "      (substring s-ws pos (string-length s-ws)))))"], "\n")

# Verify `alien -O2` produces a binary whose output matches the Phase 8 differential baseline.
# !caps: (!fs-ro !exec)
def xat_verify_cli_o2(cli_bin, comp, lp, bp_cli, exp_out):
    if (al_equal(cli_bin, "") or (xat_stat_exists(cli_bin) is None)):
        return (None, "cli-o2:skip")
    else:
        ok1, out1, err1 = xat_exec_check([cli_bin, "--native-compiler", comp, "--file", lp, "-O2", "--out-elf", bp_cli], "", "Phase8 cli -O2 build")
        if (ok1 is None):
            return (("Phase8 cli -O2 build failed: " + out1), "cli-o2:FAIL")
        else:
            ok2, out2, err2 = xat_exec_check([bp_cli, "--call", "o2-run-all"], "", "Phase8 cli -O2 run")
            if ((ok2 is None) or (not al_equal(xat_trim(out2), exp_out))):
                return (("Phase8 cli -O2 parity mismatch:\n  GOT=" + xat_trim(out2) + "\n  EXP=" + exp_out), "cli-o2:FAIL")
            else:
                return (None, "cli-o2:PASS")

# Phase 8: compile the -O2 suite at -O1 and -O2 and verify exact `-O1 == -O2 == GC64K == cli -O2` parity plus objdump.
# !caps: (!io !fs !exec)
def xat_run_phase8(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    lp = xat_path_join(td, "p8_o2.aln")
    bp1 = xat_path_join(td, "p8_o1_elf")
    bp2 = xat_path_join(td, "p8_o2_elf")
    bp_cli = xat_path_join(td, "p8_cli_o2_elf")
    write_file(lp, xat_p8_o2_src())
    ce1 = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase8 -O1")
    ce2 = xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase8 -O2")
    ce = xat_first_err([ce1, ce2])
    if (not (ce is None)):
        return ce
    else:
        e_bin = xat_first_err([xat_check_ldd_static(bp2, "Phase8 -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase8 -O2 ELF64")])
        if (not (e_bin is None)):
            return e_bin
        else:
            ok1, out1, err1 = xat_exec_check([bp1, "--call", "o2-run-all"], "", "Phase8 -O1 run")
            if (ok1 is None):
                return out1
            else:
                ok2, out2, err2 = xat_exec_check([bp2, "--call", "o2-run-all"], "", "Phase8 -O2 run")
                if (ok2 is None):
                    return out2
                else:
                    s1 = xat_trim(out1)
                    s2 = xat_trim(out2)
                    if (not al_equal(s1, s2)):
                        return ("Phase8 -O1 vs -O2 parity mismatch:\n  O1=" + s1 + "\n  O2=" + s2)
                    else:
                        ok1g, out1g, err1g = xat_exec_check([bp1, "--gc-size", "65536", "--call", "o2-run-all"], "", "Phase8 -O1 GC64K")
                        if ((ok1g is None) or (not al_equal(xat_trim(out1g), s1))):
                            return ("Phase8 -O1 GC64K mismatch: " + out1g)
                        else:
                            ok2g, out2g, err2g = xat_exec_check([bp2, "--gc-size", "65536", "--gc-stats", "--call", "o2-run-all"], "", "Phase8 -O2 GC64K")
                            if ((ok2g is None) or (not al_equal(xat_trim(out2g), s1))):
                                return ("Phase8 -O2 GC64K mismatch: " + out2g)
                            else:
                                e_cli, s_cli = xat_verify_cli_o2(cli_bin, comp, lp, bp_cli, s1)
                                if (not (e_cli is None)):
                                    return e_cli
                                else:
                                    gc_n = xat_extract_int_after(err2g, "GC_COLLECTIONS=")
                                    ms = xat_ms_since(t0)
                                    print(("  [PASS] Phase 8 (" + str(ms) + " ms): " + "-O1 == -O2 exact parity + " + xat_objdump_note() + " + GC64K(" + str(gc_n) + "): " + "leaf-TCO, escape-slice, FBIP(5000+nil-guard), mv3, tco6, cons2, peel-inline, " + s_cli))
                                    return None

# Return the Phase 9 gradual-typing fixture exercising typed structs, unboxed f64 ops, polymorphic `len`/`at`/`put`/`str`/`sym`/`int`, and dynamic ops.
def xat_p9_types_src():
    return string_join(["(defstruct pt2 (x i64) (y i64))", "(defstruct vec3 (x f64) (y f64) (z f64))", "(defstruct box1 (val i64))", "(defstruct leg2 (a b))", "(struct seg (s str) (a i64) (b i64))", "(defun p9-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))", "(defun-local p9-str-sum ((s str) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p9-str-sum s (fx+ i 1) n (fx+ acc (char-code-at s i)))))", "(defun p9-dot3 ((a vec3) (b vec3)) -> f64", "  (f64+ (f64* (vec3-x a) (vec3-x b))", "        (f64+ (f64* (vec3-y a) (vec3-y b))", "              (f64* (vec3-z a) (vec3-z b)))))", "(def- p9-f64-overload ((a vec3) (b vec3)) -> f64", "  (+ (* (vec3-x a) (vec3-x b)) (* (vec3-y a) (vec3-y b)) (* (vec3-z a) (vec3-z b))))", "(def- p9-f64-ops ((x f64) (y f64))", "  (list (int (+ x y)) (int (- x y)) (int (* x y)) (int (/ x y))", "        (< x y) (> x y) (= x y)", "        (if (< x y) 11 12)", "        (if (> x y) 21 22)", "        (if (= x x) 31 32)", "        (if (= x y) 41 42)))", "(defun p9-pair-sum ((p pair)) -> i64 (fx+ (car p) (cdr p)))", "(defun p9-vec-second ((v vec)) -> i64 (vec-ref v 2))", "(defun-local p9-f64vec-sum ((fv f64-vec) (i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p9-f64vec-sum fv (fx+ i 1) n (f64+ acc (f64-vec-ref fv i)))))", "(defun p9-typed-lets ((n i64)) -> i64", "  (let (((x i64) (fx+ n 5))", "        ((y f64) (f64 3)))", "    (let* (((a i64) (fx* x 2))", "           ((b f64) (f64+ (f64 a) y)))", "      (f64->int b))))", "(defun p9-vec-arities ()", "  (let* ((v0 (vec))", "         (v1a (vec 10)) (v1b (vec (fx+ 5 5)))", "         (v2a (vec 1 2)) (v2b (vec (fx+ 0 1) (fx+ 1 1)))", "         (v3a (vec 1 2 3)) (v3b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2)))", "         (v4a (vec 1 2 3 4)) (v4b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2)))", "         (v5a (vec 1 2 3 4 5)) (v5b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3)))", "         (v6a (vec 1 2 3 4 5 6)) (v6b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3) (fx+ 3 3))))", "    (list (vec-len v0) (vec-ref v1a 0) (vec-ref v1b 0)", "          (vec-ref v2a 1) (vec-ref v2b 1)", "          (vec-ref v3a 2) (vec-ref v3b 2)", "          (vec-ref v4a 3) (vec-ref v4b 3)", "          (vec-ref v5a 4) (vec-ref v5b 4)", "          (vec-ref v6a 5) (vec-ref v6b 5))))", "(defun-local p9-churn-loop ((i i64) (acc i64)) -> i64", "  (if (fx<= i 0) acc", "    (let* (((p pt2) (make-pt2 i (fx+ i 1)))", "           ((b box1) (make-box1 (pt2-x p)))", "           ((v vec) (vec i (pt2-y p) (box1-val b))))", "      (p9-churn-loop (fx- i 1) (fx+ acc (fx+ (vec-ref v 0) (vec-ref v 2)))))))", "(defun p9-f64-cmp ()", "  (list (f64< (f64 1) (f64 2)) (f64> (f64 1) (f64 2)) (f64= (f64 5) (f64 5))", "        (if (f64< (f64 2) (f64 5)) 11 22)", "        (if (f64> (f64 2) (f64 5)) 11 22)", "        (if (f64= (f64 5) (f64 5)) 33 44)))", "(defun p9-preds ((n i64))", "  (let ((anyv (if (fx= (p9-add-i64 n 2) 5) \"hi\" 0)))", "    (list (stringp \"ok\") (stringp anyv)", "          (vecp (make-pt2 1 2)) (pairp (cons 1 2))", "          (f64p (f64 1)) (numberp 42) (numberp anyv))))", "(defun p9-opt-checks ((x i64)) -> i64", "  (let ((dead (cons x 99))", "        (p (cons (fx+ x 0) (fx* 1 20)))", "        (k (fx* x 1))", "        (z (fx* x 0)))", "    (let* ((a x)", "           (b a)", "           (dead2 (vec a b 3))", "           (c (if (not (fx< b 5)) (vec-ref (vec 100 b 300) 1) 999))", "           (d (if (null (fx= b 10)) 888 (vec-len (vec b 1 2 3))))", "           (e (fx+ (car (cons c 0)) (cdr (cons 0 d)))))", "      (fx+ (fx+ (car p) (cdr p))", "           (fx+ (fx+ k z)", "                (fx+ e (fx+ (if (not nil) 7 8) (if (not t) 7 8))))))))", "(def- p9-mv-pair ((x i64)) (values (+ x 10) (* x 2)))", "(def- p9-poly-static ((s str) (v vec) (sg seg) (m map) (sl slice) (fv f64-vec) (pr pair) (ls list))", "  (let* (((m0 map) (map))", "         ((m2 map) (put m 'k4 40))", "         ((m3 map) (del m2 'k1))", "         ((v2 vec) (put v 1 88))", "         ((sg2 vec) (put sg 2 99))", "         ((n0 i64) 55)", "         ((x0 f64) (f64 3))", "         ((sy sym) 'bar))", "    (list", "      (list (len s) (len v) (len sg) (len m0) (len m) (len sl) (len fv) (len pr) (len ls))", "      (list (at s 1) (at v 2) (at sg 3) (at sl 1) (int (at fv 2)) (at pr 1) (at ls 2))", "      (list (len m2) (get m2 'k4) (has m 'k1) (has m3 'k1) (len m3) (at v2 1) (at sg2 2) (seg-a sg))", "      (list (str n0) (str x0) (str 'ok) (str sl) (str s))", "      (list (sym \"foo\") (sym (slice s 1 4)) (sym sy))", "      (list (int x0) (int \"123\") (int n0))", "      (list (cat) (cat \"x\") (cat \"a\" \"b\") (cat \"a\" \"b\" \"c\" \"d\"))", "      (list (sub s 1 4) (byte s 0)))))", "(def- p9-slice-escape ((s str) (i i64) (j i64) (m map))", "  (list (sym (slice s i j)) (str (slice s i j)) (get m (slice s i j))))", "(def- p9-dyn-ops (c i m)", "  (list (len c) (at c i) (str i) (sym \"DynSym\") (int \"42\")", "        (len (put m 'z 99)) (funcall len c) (apply cat (list \"a\" \"b\" \"c\"))))", "(def p9-run-all ()", "  (let* (((va vec3) (make-vec3 (f64 3) (f64 4) (f64 0)))", "         ((vb vec3) (make-vec3 (f64 3) (f64 4) (f64 12)))", "         ((d f64) (p9-dot3 va vb))", "         ((fv f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (sl (slice \"abcdef\" 1 5))", "         (lg (make-leg2 13 29))", "         ((sg seg) (make-seg \"abcdef\" 1 4))", "         ((m1 map) (map 'k1 10 'k2 20 'k3 30))", "         ((ms map) (map (slice \"xxbcdyy\" 2 5) 77 (slice \"qqefzz\" 2 4) 88))", "         (v3 (vec 10 20 30))", "         (pr (cons 11 (cons 22 nil)))", "         (ls (list 11 22 33)))", "    (bind (u v) (p9-mv-pair 7)", "      (list", "        (p9-add-i64 19 23)", "        (p9-str-sum \"ABC\" 0 (len \"ABC\") 0)", "        (f64->int (f64sqrt d))", "        (p9-pair-sum (cons 17 25))", "        (p9-typed-lets 10)", "        (p9-vec-arities)", "        (p9-churn-loop 3000 0)", "        (p9-f64-cmp)", "        (f64->int (p9-f64vec-sum fv 0 4 (f64 0)))", "        (list (slice-ref sl 0) (slice-ref sl 3) (slice-ref sl -1) (slice-ref sl -4))", "        (p9-preds 3)", "        (p9-opt-checks 10)", "        (pt2-x (make-pt2 7 9))", "        (if (not nil) 9)", "        (if (not t) 9)", "        (list (fxand 15 6) (fxor 8 3) (fxxor 12 10) (fxshl 3 4) (fxshr 64 3))", "        (fx+ (leg2-a lg) (leg2-b lg))", "        (p9-vec-second (make-pt2 33 77))", "        (+ u v)", "        (int (p9-f64-overload va vb))", "        (p9-f64-ops (f64 6) (f64 3))", "        (p9-poly-static \"abcdef\" v3 sg m1 sl fv pr ls)", "        (p9-slice-escape \"abcdef\" 1 4 ms)", "        (list (p9-dyn-ops \"ABCD\" 2 (map 'a 1))", "              (p9-dyn-ops v3 1 (map))", "              (p9-dyn-ops ls 2 (map 'k 5))", "              (p9-dyn-ops sl 0 (map)))))))"], "\n")

# Return 4 negative type-checker cases (arg mismatch, struct mismatch, bad return type, bad builtin arg).
def xat_p9_err_cases():
    return [["err1-i64-str", "(defun e1-f ((n i64)) -> i64 n)\n(defun xa-cli-main () (e1-f \"bad\"))\n"], ["err2-struct-mismatch", "(defstruct pt2 (x i64) (y i64))\n(defstruct box1 (val i64))\n(defun e2-f ((p pt2)) -> i64 (pt2-x p))\n(defun xa-cli-main () (e2-f (make-box1 7)))\n"], ["err3-bad-ret", "(defun bad-ret ((x i64)) -> i64 \"nope\")\n(defun xa-cli-main () (bad-ret 1))\n"], ["err4-bad-bi", "(defun bad-bi ((n i64)) (string-length n))\n(defun xa-cli-main () (bad-bi 5))\n"]]

# Verify each negative Phase 9 case fails compilation with a `Type error` diagnostic.
# !caps: (!fs !exec)
def xat_check_p9_type_errs(comp, td, cases):
    if (cases is None):
        return None
    else:
        c = head(cases)
        lbl = head(c)
        src = head(tail(c))
        lp = xat_path_join(td, ("p9_" + lbl + ".aln"))
        bp = xat_path_join(td, ("p9_" + lbl + "_elf"))
        write_file(lp, src)
        res = sys_exec([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp], "")
        rc = head(res)
        comb = (head(tail(res)) + nth(2, res))
        if al_num_eq(rc, 0):
            return ("Phase9 " + lbl + " expected non-zero rc, got 0")
        elif (xat_contains(comb, "Type error") is None):
            return ("Phase9 " + lbl + " missing 'Type error' in output: " + xat_trunc(comb, 200))
        else:
            return xat_check_p9_type_errs(comp, td, tail(cases))

# Phase 9: verify gradual typing, unboxed f64, polymorphic ops across -O1/-O2/GC64K, static type rejects, and the `xat-sec-types-run` security suite.
# !caps: (!io !fs !net !exec !try)
def xat_run_phase9(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    lp = xat_path_join(td, "p9_types.aln")
    bp1 = xat_path_join(td, "p9_o1_elf")
    bp2 = xat_path_join(td, "p9_o2_elf")
    exp_out = "(42 198 5 42 33 (0 10 10 2 2 3 3 4 4 5 5 6 6) 9003000 (t nil t 11 22 33) 10 (98 101 101 98) (t t t t t t nil) 69 7 9 nil (6 11 6 48 8) 42 77 31 25 (9 3 18 2 nil t nil 12 21 31 42) ((6 3 4 0 3 4 4 2 3) (98 30 4 99 3 22 33) (4 40 t nil 3 88 99 1) (\"55\" \"3.0\" \"ok\" \"bcde\" \"abcdef\") (foo bcd bar) (3 123 55) (\"\" \"x\" \"ab\" \"abcd\") (\"bcd\" 97)) (bcd \"bcd\" 77) ((4 67 \"2\" dynsym 42 2 4 \"abc\") (3 20 \"1\" dynsym 42 1 3 \"abc\") (3 33 \"2\" dynsym 42 2 3 \"abc\") (4 98 \"0\" dynsym 42 1 4 \"abc\")))"
    write_file(lp, xat_p9_types_src())
    ce1 = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase9 -O1")
    ce2 = xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase9 -O2")
    ce = xat_first_err([ce1, ce2])
    if (not (ce is None)):
        return ce
    else:
        e_bin = xat_first_err([xat_check_ldd_static(bp1, "Phase9 -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase9 -O1 ELF64"), xat_check_ldd_static(bp2, "Phase9 -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase9 -O2 ELF64")])
        if (not (e_bin is None)):
            return e_bin
        else:
            ok1, out1, err1 = xat_exec_check([bp1, "--call", "p9-run-all"], "", "Phase9 -O1 run")
            if (ok1 is None):
                return out1
            else:
                ok2, out2, err2 = xat_exec_check([bp2, "--call", "p9-run-all"], "", "Phase9 -O2 run")
                if (ok2 is None):
                    return out2
                else:
                    s1 = xat_trim(out1)
                    s2 = xat_trim(out2)
                    if (not al_equal(s1, exp_out)):
                        return ("Phase9 -O1 expected mismatch:\n  GOT=" + s1 + "\n  EXP=" + exp_out)
                    elif (not al_equal(s1, s2)):
                        return ("Phase9 -O1 vs -O2 parity mismatch:\n  O1=" + s1 + "\n  O2=" + s2)
                    else:
                        ok1g, out1g, err1g = xat_exec_check([bp1, "--gc-size", "65536", "--call", "p9-run-all"], "", "Phase9 -O1 GC64K")
                        if ((ok1g is None) or (not al_equal(xat_trim(out1g), s1))):
                            return ("Phase9 -O1 GC64K mismatch: " + out1g)
                        else:
                            ok2g, out2g, err2g = xat_exec_check([bp2, "--gc-size", "65536", "--gc-stats", "--call", "p9-run-all"], "", "Phase9 -O2 GC64K")
                            if ((ok2g is None) or (not al_equal(xat_trim(out2g), s1))):
                                return ("Phase9 -O2 GC64K mismatch: " + out2g)
                            else:
                                e_terr = al_or(xat_check_p9_type_errs(comp, td, xat_p9_err_cases()), lambda: xat_sec_types_run(cfg, td))
                                if (not (e_terr is None)):
                                    return e_terr
                                else:
                                    gc_n = xat_extract_int_after(err2g, "GC_COLLECTIONS=")
                                    ms = xat_ms_since(t0)
                                    print(("  [PASS] Phase 9 (" + str(ms) + " ms): " + "gradual types + unboxed f64 + vec(0..6) + struct->vec + " + "-O1 == -O2 == GC64K(" + str(gc_n) + ") + 4x Type error OK"))
                                    return None

# Return an opaque `(def hide (x) ...)` helper that defeats constant folding so runtime tag/bounds checks execute.
def xat_sec_hide():
    return "(def hide (x) (car (cdr (list 0 x))))\n"

# Return 33 dynamic type/bounds failure cases for string and symbol builtins (D1 regression).
def xat_sec_d1_bad_cases():
    return [["strlen-fixnum", "(string-length (hide 1000))", "Expected string"], ["strlen-sym", "(string-length (hide 'abc))", "Expected string"], ["strlen-vec", "(string-length (hide (vec 1 2 3)))", "Expected string"], ["strlen-nil", "(string-length (hide nil))", "Expected string"], ["charcode-fixnum", "(char-code (hide 1000))", "Expected string"], ["sref-fixnum", "(string-ref (hide 77) 0)", "Expected string"], ["sref-fixnum-var", "(string-ref (hide 77) (hide 0))", "Expected string"], ["sref-oob-var", "(string-ref (hide \"abc\") (hide 1000000))", "Index out of bounds"], ["sref-oob-neg", "(string-ref (hide \"abc\") (hide -9))", "Index out of bounds"], ["sref-oob-const", "(string-ref (hide \"abc\") 100)", "Index out of bounds"], ["sref-badidx", "(string-ref (hide \"abc\") (hide 'x))", "Expected integer"], ["chcode-sref-oob", "(char-code (string-ref (hide \"abc\") (hide 99)))", "Index out of bounds"], ["chcode-sref-oob-const", "(char-code (string-ref (hide \"abc\") 99))", "Index out of bounds"], ["chcode-sref-tag", "(char-code (string-ref (hide 5) (hide 0)))", "Expected string"], ["chcode-sref-tag-const", "(char-code (string-ref (hide 5) 0))", "Expected string"], ["eqat-fixnum", "(string-eq-at (hide 1000) 0 \"a\")", "Expected string"], ["eqat-needle", "(string-eq-at \"abc\" 0 (hide 1000))", "Expected string"], ["find-fixnum", "(string-find (hide 1000) \"a\" 0)", "Expected string"], ["find-needle-sym", "(string-find \"abc\" (hide 'a) 0)", "Expected string"], ["sub-fixnum", "(sub (hide 1000) 0 1)", "Expected string"], ["sub-badidx", "(sub (hide \"abc\") (hide 'x) 1)", "Expected integer"], ["cat2-fixnum", "(cat \"a\" (hide 1000))", "Expected string"], ["cat2-sym", "(cat (hide 'abc) \"\")", "Expected string"], ["cat1-fixnum", "(cat (hide 1000))", "Expected string"], ["cat3-sym", "(cat \"a\" \"b\" (hide 'sym))", "Expected string"], ["sappend1-fixnum", "(string-append (hide 1000))", "Expected string"], ["downcase-fixnum", "(string-downcase (hide 1000))", "Expected string"], ["tosym-fixnum", "(string-to-symbol (hide 1000))", "Expected string"], ["tonum-fixnum", "(string-to-number (hide 1000))", "Expected string"], ["sym2str-fixnum", "(symbol-to-string (hide 1000))", "Runtime type error"], ["sym2str-str", "(symbol-to-string (hide \"abc\"))", "Runtime type error"], ["elt-str-badidx", "(elt (hide \"abc\") (hide 'x))", "Expected integer"], ["funcall-strlen", "(funcall (hide string-length) (hide 1000))", "Expected string"]]

# Wrap a list of test expressions into numbered `(def sN () ...)` functions with inferred or forced capability annotations.
def xat_sec_fn_defs_caps(cases, idx, force_caps, acc):
    if (cases is None):
        return string_join(reverse(acc), "\n")
    else:
        body = nth(1, head(cases))
        caps = (force_caps if (not al_equal(force_caps, "")) else (" (!io !dyn)" if (al_truthy(xat_contains(body, "print \"S\"")) or al_truthy(xat_contains(body, "(shp-"))) else (" !io" if (al_truthy(xat_contains(body, "(print ")) or al_truthy(xat_contains(body, "(sk6 "))) else (" !try" if al_truthy(xat_contains(body, "(xa-try ")) else (" !jit" if al_truthy(xat_contains(body, "(xa-jit-call ")) else "")))))
        return xat_sec_fn_defs_caps(tail(cases), al_wrap((idx + 1)), force_caps, cons(("(def s" + str(idx) + " ()" + caps + " " + body + ")"), acc))

# Wrap test cases into numbered `(def sN () ...)` functions with automatically inferred capability annotations.
def xat_sec_fn_defs(cases, idx, acc):
    return xat_sec_fn_defs_caps(cases, idx, "", acc)

# Invoke every generated `sN` error case in a compiled binary and assert non-zero exit with its expected diagnostic.
# !caps: !exec
def xat_sec_run_bad(bin, cases, idx, label):
    if (cases is None):
        return None
    else:
        c = head(cases)
        e = xat_expect_fail_tokens([bin, "--call", ("s" + str(idx))], [nth(2, c)], (label + " " + head(c)))
        if (e is None):
            return xat_sec_run_bad(bin, tail(cases), al_wrap((idx + 1)), label)
        else:
            return e

# Return the positive D1 string-builtin fixture verifying valid dynamic string operations succeed.
def xat_sec_ok_src():
    return (xat_sec_hide() + "(def ok1 () (list (string-length (hide \"abc\")) (char-code (hide \"A\")) (string-ref (hide \"abc\") 1)" + " (string-ref (hide \"abc\") (hide -1)) (cat (hide \"a\") \"b\" (hide \"c\")) (cat (hide \"x\"))" + " (sub (hide \"abcdef\") 1 3) (symbol-to-string (hide 'foo)) (symbol-to-string (hide nil))" + " (string-downcase (hide \"AbC\")) (string-to-symbol (hide \"q\")) (string-to-number (hide \"42\"))" + " (string-eq-at (hide \"abc\") 1 (hide \"bc\")) (string-find (hide \"abcabc\") (hide \"ca\") 0)" + " (char-code (string-ref (hide \"xyz\") 1)) (elt (hide \"abc\") 2) (len (hide \"abcd\"))))\n")

# Strip trailing `Backtrace:` lines from stderr so -O1 and -O2 error diagnostics compare cleanly.
def xat_sec_cut_bt(s):
    i = string_find(s, "Backtrace:", 0)
    if (i < 0):
        return s
    else:
        return xat_trim(al_sub(s, 0, i))

# Execute one function (optionally under 64KB GC) and format `rc=... out=... err=...` for differential comparison.
# !caps: !exec
def xat_sec_run1(bin, fn, gc):
    argv = ([bin, "--gc-size", "65536", "--call", fn] if al_truthy(gc) else [bin, "--call", fn])
    res = sys_exec(argv, "")
    return ("rc=" + str(head(res)) + " out=" + xat_trim(head(tail(res))) + " err=" + xat_sec_cut_bt(xat_trim(nth(2, res))))

# Write a temporary `.aln` snippet and compile it at -O1 or -O2, returning `(err bin-path)`.
# !caps: (!fs !net !exec)
def xat_sec_compile(dm, comp, td, tag, src, o2):
    lp = xat_path_join(td, ("sec_" + tag + ".aln"))
    bp = xat_path_join(td, ("sec_" + tag + ("_o2" if al_truthy(o2) else "_o1")))
    e = (write_file(lp, src), xat_dm_compile_elf(dm, comp, lp, bp, o2, ("SecTypes " + tag + (" -O2" if al_truthy(o2) else " -O1"))))[-1]
    return (e, bp)

# Compile and run all 33 D1 string-builtin runtime tag/bounds failure cases at -O1 or -O2.
# !caps: (!fs !net !exec)
def xat_sec_d1_one(dm, comp, td, o2):
    label = ("SecD1 -O2" if al_truthy(o2) else "SecD1 -O1")
    cases = xat_sec_d1_bad_cases()
    e, bp = xat_sec_compile(dm, comp, td, ("d1o2" if al_truthy(o2) else "d1o1"), (xat_sec_hide() + xat_sec_fn_defs(cases, 0, None) + "\n"), o2)
    if (not (e is None)):
        return e
    else:
        r = xat_sec_run_bad(bp, cases, 0, label)
        xat_safe_unlink(bp)
        return r

# Compile and verify the D1 valid-string fixture matches expected output under normal and 64KB GC.
# !caps: (!fs !net !exec)
def xat_sec_d1_ok_one(dm, comp, td, o2, exp):
    e, bp = xat_sec_compile(dm, comp, td, ("d1ko2" if al_truthy(o2) else "d1ko1"), xat_sec_ok_src(), o2)
    if (not (e is None)):
        return e
    else:
        got = xat_sec_run1(bp, "ok1", None)
        gotg = xat_sec_run1(bp, "ok1", True)
        _u = xat_safe_unlink(bp)
        if (not al_equal(got, exp)):
            return ("SecD1 valid-string results " + ("-O2" if al_truthy(o2) else "-O1") + " mismatch got=" + got + " exp=" + exp)
        elif (not al_equal(gotg, exp)):
            return ("SecD1 valid-string results GC64K mismatch got=" + gotg)
        else:
            return None

# D2 -- unbound variables
# Return 7 unbound-variable cases (including dead branches and dead `let` bindings) that must fail compilation.
def xat_sec_d2_unbound_cases():
    return [["read", "(def p () (list 1 undefined-zzz))"], ["strlen", "(def p () (string-length undefined-zzz))"], ["call", "(def p () (undefined-fn-zzz 1 2))"], ["later-fn-body", "(def a () (b))\n(def b () nope-zzz)\n"], ["dead-if", "(def p () (if nil undefined6 1))"], ["dead-let", "(def p () (let ((x undefined9)) 1))"], ["dead-let-fn", "(def p () (let ((f undefined13)) 1))"]]

# Return the expected unbound symbol names corresponding to `xat-sec-d2-unbound-cases`.
def xat_sec_d2_names():
    return ["undefined-zzz", "undefined-zzz", "undefined-fn-zzz", "nope-zzz", "undefined6", "undefined9", "undefined13"]

# Verify every D2 unbound-variable case fails at both -O1 and -O2 with `Unbound variable: <name>`.
# !caps: (!fs !net !exec)
def xat_sec_d2_bad_loop(dm, comp, td, cases, names, idx):
    if (cases is None):
        return None
    else:
        c = head(cases)
        lp = xat_path_join(td, ("sec_unb" + str(idx) + ".aln"))
        bp = xat_path_join(td, ("sec_unb" + str(idx) + "_elf"))
        write_file(lp, nth(1, c))
        e2 = xat_dm_expect_fail_tokens(dm, comp, lp, bp, None, [("Unbound variable: " + head(names))], ("SecD2 -O1 " + head(c)))
        e3 = xat_dm_expect_fail_tokens(dm, comp, lp, bp, True, [("Unbound variable: " + head(names))], ("SecD2 -O2 " + head(c)))
        e = xat_first_err([e2, e3])
        if (e is None):
            return xat_sec_d2_bad_loop(dm, comp, td, tail(cases), tail(names), al_wrap((idx + 1)))
        else:
            return e

# Return the positive D2 fixture verifying forward function references, mutual recursion, and `cond` `else`/`otherwise` still work.
def xat_sec_d2_ok_src():
    return ("(def read-later () (+ (later-val) 1))\n" + "(def make-41 () 41)\n" + "(def later-val () 10)\n" + "(def even-p (n) (if (= n 0) t (odd-p (- n 1))))\n" + "(def odd-p (n) (if (= n 0) nil (even-p (- n 1))))\n" + "(def sec-ok () (list (read-later) (make-41) (even-p 10) (let ((f (lambda (x) (+ x (later-val))))) (f 1))" + " (cond ((= 1 2) 'a) (else 'b)) (cond ((= 1 2) 'a) (otherwise 'c))))\n")

# Return pure-mode rejection cases (`defvar`, `setq`, `while`) tested alongside D2.
def xat_sec_d2_pure_rej_src():
    return [["defvar", "(defvar g 1)\n(def f () g)\n"], ["setq", "(def f () (let ((x 1)) (setq x 2) x))\n"], ["while", "(def f () (while t 1))\n"]]

# Verify D2 pure-mode reject cases fail compilation with `Pure error` at -O1 or -O2.
# !caps: (!fs !net !exec)
def xat_sec_d2_pure_rej_loop(dm, comp, td, cases, o2):
    if (cases is None):
        return None
    else:
        c = head(cases)
        lp = xat_path_join(td, ("sec_prej_" + head(c) + ".aln"))
        bp = xat_path_join(td, ("sec_prej_" + head(c) + "_elf"))
        write_file(lp, nth(1, c))
        e = xat_dm_expect_fail_tokens(dm, comp, lp, bp, o2, ["Pure error"], ("SecD2 pure-reject " + head(c) + (" -O2" if al_truthy(o2) else " -O1")))
        if (e is None):
            return xat_sec_d2_pure_rej_loop(dm, comp, td, tail(cases), o2)
        else:
            return e

# Verify D2 positive forward-reference/mutual-recursion execution and pure-mode rejects at -O1 or -O2.
# !caps: (!fs !net !exec)
def xat_sec_d2_ok_one(dm, comp, td, o2):
    e, bp = xat_sec_compile(dm, comp, td, ("d2o2" if al_truthy(o2) else "d2o1"), xat_sec_d2_ok_src(), o2)
    if (not (e is None)):
        return e
    else:
        got = xat_sec_run1(bp, "sec-ok", None)
        _u = xat_safe_unlink(bp)
        if (not al_equal(got, "rc=0 out=(11 41 t 11 b c) err=")):
            return ("SecD2 valid forward refs/mutual-rec " + ("-O2" if al_truthy(o2) else "-O1") + " got " + got)
        else:
            return xat_sec_d2_pure_rej_loop(dm, comp, td, xat_sec_d2_pure_rej_src(), o2)

# Verify unbound variables and D1 string tag errors inside `xa-jit-sandbox` return clean error vectors.
# !caps: (!fs !exec)
def xat_sec_d2_sandbox(comp, td):
    lp = xat_path_join(td, "sec_sbx.aln")
    write_file(lp, "(def p1 () !jit (xa-jit-sandbox '((def f (x) (string-length undefined-zzz))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p2 () !jit (xa-jit-sandbox '((def h (x) (car (cdr (list 0 x)))) (def f (x) (string-length (h 1000)))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p3 () !jit (xa-jit-sandbox '((def h (x) (car (cdr (list 0 x)))) (def f (x) (cat \"\" (h 'some-symbol-name)))) \"f\" (list 9) \"none\" 1048576 100000))\n")
    return xat_first_err([xat_expect_ok_tokens([comp, "--jit-aln", lp, "--call", "p1"], ["Unbound variable: undefined-zzz"], "SecD2 sandbox unbound"), xat_expect_ok_tokens([comp, "--jit-aln", lp, "--call", "p2"], ["Expected string"], "SecD1 sandbox string-length(fixnum)"), xat_expect_ok_tokens([comp, "--jit-aln", lp, "--call", "p3"], ["Expected string"], "SecD1 sandbox cat(symbol)")])

# Verify cross-module XAO linking accepts valid cross-unit calls and rejects undefined variables.
# !caps: (!io !fs !exec)
def xat_sec_d2_xao(linker, comp, td):
    if ((linker is None) or al_equal(linker, "") or (xat_stat_exists(linker) is None)):
        return None
    else:
        xa = xat_path_join(td, "sec_xa.aln")
        xb = xat_path_join(td, "sec_xb.aln")
        xm = xat_path_join(td, "sec_xao.manifest")
        xc = xat_path_join(td, "sec_xao_cache")
        xe = xat_path_join(td, "sec_xao_elf")
        write_file(xa, "(defun counter () 5)\n")
        write_file(xb, "(defun xa-cli-main () (counter))\n")
        write_file(xm, (xa + "\n" + xb + "\n"))
        ok_res = sys_exec([linker, "--manifest", xm, "--out-elf", xe, "--compiler", comp, "--cache-dir", xc], "")
        if (not al_num_eq(head(ok_res), 0)):
            return ("SecD2 xao cross-module link failed: " + xat_trunc((head(tail(ok_res)) + nth(2, ok_res)), 200))
        else:
            run = sys_exec([xe], "")
            if (not al_num_eq(head(run), 5)):
                return ("SecD2 xao cross-module read expected rc=5 got " + str(head(run)))
            else:
                write_file(xb, "(defun xa-cli-main () zzz-nowhere)\n")
                return xat_expect_fail_tokens([linker, "--manifest", xm, "--out-elf", xat_path_join(td, "sec_xao_elf2"), "--compiler", comp, "--cache-dir", xat_path_join(td, "sec_xao_cache2")], ["Unbound variable", "zzz-nowhere"], "SecD2 xao undefined var rejected")

# D3 -- -O2 slice bounds parity
# Return 20 slice bounds, trapping, and valid-slice parity cases comparing -O1 and -O2.
def xat_sec_d3_cases():
    return [["neg-start", "(slice-to-string (slice \"abcdef\" (hide -2) (hide 5)))", "Index out of bounds"], ["neg-start-far", "(slice-to-string (slice \"abcdef\" (hide -100) (hide 3)))", "Index out of bounds"], ["end-past-len", "(slice-to-string (slice \"abcdef\" (hide 2) (hide 100)))", "Index out of bounds"], ["reversed", "(slice-to-string (slice \"abcdef\" (hide 4) (hide 2)))", "Index out of bounds"], ["str-form", "(str (slice \"abcdef\" (hide -1) (hide 2)))", "Index out of bounds"], ["sym-form", "(sym (slice \"abcdef\" (hide 5) (hide 2)))", "Index out of bounds"], ["get-form", "(get (map) (slice \"abcdef\" (hide -1) (hide 2)))", "Index out of bounds"], ["slice-eq-form", "(slice-eq (slice \"abcdef\" (hide 3) (hide 1)) \"ab\")", "Index out of bounds"], ["unused-sink", "(let* ((sl (slice \"abcdef\" (hide 4) (hide 2)))) 7)", "Index out of bounds"], ["untaken-branch", "(let ((sl (slice \"abcdef\" (hide -1) (hide 2)))) (if (hide nil) (slice-to-string sl) 0))", "Index out of bounds"], ["sink-bad-then-print", "(let* ((sl (slice \"abcdef\" (hide 1) (hide 9)))) (progn (print \"SIDE-EFFECT\") (slice-to-string sl)))", "Index out of bounds"], ["slice-of-slice-oob", "(slice-to-string (slice (slice \"abcdef\" 1 5) (hide 2) (hide 9)))", "Index out of bounds"], ["non-string-src", "(slice-to-string (slice (hide 5) 0 1))", "Expected string"], ["valid-str", "(str (slice \"abcdef\" (hide 1) (hide 4)))", "bcd"], ["valid-sym", "(sym (slice \"abcdef\" (hide 1) (hide 3)))", "bc"], ["valid-empty", "(slice-to-string (slice \"abcdef\" (hide 3) (hide 3)))", "\"\""], ["valid-slice-of-slice", "(slice-to-string (slice (slice \"abcdef\" 1 5) (hide 1) (hide 3)))", "cd"], ["valid-sink", "(let* ((sl (slice \"abcdef\" (hide 1) (hide 4)))) (list (slice-to-string sl) (slice-eq sl \"bcd\")))", "bcd"], ["rebind-after-slice", "(f-ig (hide \"hello world\") (hide 1))", "ello"], ["sibling-fx-trap", "(xa-try (lambda () (f-sib \"hello\" (hide \"x\") 3)))", "Index out of bounds"]]

# Return helper defs testing index rebinding after `slice` and sibling `fx+` traps.
def xat_sec_d3_extra_defs():
    return ("(def f-ig (s i) (let ((sl (slice s i 5))) (let ((i 9)) (list i (str sl)))))\n" + "(def f-sib (s i j) (let ((sl (slice s i j)) (k (fx+ i 1))) (cons k (str sl))))\n")

# Run every case in a parity suite on -O1, -O2, and -O2 GC64K and assert exact rc/stdout/stderr identity.
# !caps: !exec
def xat_sec_d3_cmp(b1, b2, cases, idx):
    if (cases is None):
        return None
    else:
        c = head(cases)
        fn = ("s" + str(idx))
        r1 = xat_sec_run1(b1, fn, None)
        r2 = xat_sec_run1(b2, fn, None)
        r2g = xat_sec_run1(b2, fn, True)
        if (not al_equal(r1, r2)):
            return ("SecD3 -O1 != -O2 for " + head(c) + ": O1=" + xat_trunc(r1, 120) + " O2=" + xat_trunc(r2, 120))
        elif (not al_equal(r1, r2g)):
            return ("SecD3 -O1 != -O2 GC64K for " + head(c) + ": O1=" + xat_trunc(r1, 120) + " O2g=" + xat_trunc(r2g, 120))
        elif (not al_truthy(xat_contains(r1, nth(2, c)))):
            return ("SecD3 " + head(c) + " missing '" + nth(2, c) + "' in " + xat_trunc(r1, 120))
        elif (al_truthy(xat_contains(head(c), "then-print")) and al_truthy(xat_contains(r1, "SIDE-EFFECT"))):
            return ("SecD3 slice bounds error must precede later side effects: " + xat_trunc(r1, 120))
        else:
            return xat_sec_d3_cmp(b1, b2, tail(cases), al_wrap((idx + 1)))

# Compile a parity case list at -O1 and -O2 with explicit capabilities and run differential comparison.
# !caps: (!fs !net !exec)
def xat_sec_par_caps(dm, comp, td, tag, prefix, force_caps, cases):
    src = (prefix + xat_sec_fn_defs_caps(cases, 0, force_caps, None) + "\n")
    e1, b1 = xat_sec_compile(dm, comp, td, (tag + "o1"), src, None)
    if (not (e1 is None)):
        return e1
    else:
        e2, b2 = xat_sec_compile(dm, comp, td, (tag + "o2"), src, True)
        if (not (e2 is None)):
            xat_safe_unlink(b1)
            return e2
        else:
            r = xat_sec_d3_cmp(b1, b2, cases, 0)
            xat_safe_unlink(b1)
            xat_safe_unlink(b2)
            return r

# Compile a parity case list at -O1 and -O2 with inferred capabilities and run differential comparison.
# !caps: (!fs !net !exec)
def xat_sec_par(dm, comp, td, tag, prefix, cases):
    return xat_sec_par_caps(dm, comp, td, tag, prefix, "", cases)

# Run the D3 slice-bounds -O1/-O2/GC64K differential suite.
# !caps: (!fs !net !exec)
def xat_sec_d3(dm, comp, td):
    return xat_sec_par(dm, comp, td, "d3", (xat_sec_hide() + xat_sec_d3_extra_defs()), xat_sec_d3_cases())

# -O1 == -O2 for sunk slices with plain lexical atoms (the let-sink / __xa_slice_chk path), shadowed
# slice consumers, trapping siblings, and non-foldable traps the optimizer must not delete/move.
# Return helpers exercising let-sunk slices (`__xa_slice_chk`), inner rebindings, and shadowed slice consumers.
def xat_sec_sink_defs():
    return ("(def sk1 (s i j) (let ((v (slice s i j))) (slice-to-string v)))\n" + "(def sk2 (s i j) (let ((v (slice s i j))) (str v)))\n" + "(def sk3 (s i j) (let ((v (slice s i j))) (slice-to-symbol v)))\n" + "(def sk4 (s i j) (let* ((v (slice s i j)) (w (car i))) (slice-to-string v)))\n" + "(def sk5 (s i j) (let ((v (slice s i j)) (w (car i))) (slice-to-string v)))\n" + "(def sk6 (s i j) !io (let ((v (slice s i j))) (progn (print \"SIDE-EFFECT\") (slice-to-string v))))\n" + "(def sk7 (s i j) (let ((v (slice s i j))) 7))\n" + "(def sk8 (s i j) (let ((v (slice s i j))) (if (< i 0) 0 (slice-to-string v))))\n" + "(def sk9 (s i j) (let ((v (slice s i j))) (let ((i 5)) (slice-to-string v))))\n" + "(def ska (s i j) (let ((v (slice s i j))) (let* ((i 5) (j 6)) (slice-to-string v))))\n" + "(def skb (s i j) (let ((v (slice s i j))) (let ((str (lambda (y) 77))) (str v))))\n" + "(def skc (s i j) (let ((v (slice s i j))) (list (slice-to-string v) (slice-eq v \"bcd\"))))\n" + "(def skd (s i j) (let ((slice-to-string (lambda (y) 78))) (slice-to-string (slice s i j))))\n" + "(def ske (s i j) (let ((v (slice s i j))) (let ((v \"other\")) (slice-to-string v))))\n")

# Return 20 parity cases for let-sunk slices ensuring -O2 preserves bounds errors, evaluation order, and shadowing.
def xat_sec_sink_cases():
    return [["sk1-ok", "(sk1 \"abcdef\" 1 4)", "bcd"], ["sk1-reversed", "(sk1 \"abcdef\" 3 1)", "Index out of bounds"], ["sk1-neg", "(sk1 \"abcdef\" -1 3)", "Index out of bounds"], ["sk1-past-len", "(sk1 \"abcdef\" 1 100)", "Index out of bounds"], ["sk1-nonfix", "(sk1 \"abcdef\" \"x\" 3)", "Index out of bounds"], ["sk1-nonstr", "(sk1 5 1 3)", "Expected string"], ["sk2-reversed", "(sk2 \"abcdef\" 3 1)", "Index out of bounds"], ["sk3-ok", "(sk3 \"abcdef\" 1 3)", "bc"], ["sk3-past-len", "(sk3 \"abcdef\" 1 100)", "Index out of bounds"], ["sk4-letstar-trap", "(sk4 \"abcdef\" 3 1)", "Index out of bounds"], ["sk5-let-sibling-trap", "(sk5 \"abcdef\" 3 1)", "Index out of bounds"], ["sk6-bad-then-print", "(sk6 \"abcdef\" 3 1)", "Index out of bounds"], ["sk7-unused", "(sk7 \"abcdef\" 3 1)", "Index out of bounds"], ["sk8-branch", "(sk8 \"abcdef\" 3 1)", "Index out of bounds"], ["sk9-inner-rebind", "(sk9 \"abcdef\" 1 4)", "bcd"], ["ska-letstar-rebind", "(ska \"abcdef\" 1 4)", "bcd"], ["skb-shadow-str", "(skb \"abcdef\" 1 4)", "77"], ["skc-two-uses", "(skc \"abcdef\" 1 4)", "bcd"], ["skd-shadow-consumer", "(skd \"abcdef\" 1 4)", "78"], ["ske-inner-v", "(ske \"abcdef\" 1 4)", "Index out of bounds"]]

# the optimizer must keep trapping expressions and effect order in unused/folded positions.
# Return helpers with trapping expressions in unused bindings, `(fx* ... 0)`, `(car (cons ...))`, and ordered I/O.
def xat_sec_gread_defs():
    return ("(def gr2 () (let ((x (car (hide 1)))) 1))\n" + "(def gr3 () (let ((x (car (hide 1))) (y 2)) y))\n" + "(def gr6 () (let* ((x (car (hide 1)))) 3))\n" + "(def gr5 () (let ((x (cons (car (hide 1)) nil))) 10))\n" + "(def gr10 () (fx* (car (hide 1)) 0))\n" + "(def gr11 () (car (cons 1 (car (hide 1)))))\n" + "(def grcp () !io (let ((x (progn (print \"G1\") 5))) (let ((_ (print \"G2\"))) x)))\n")

# Return 7 cases ensuring -O2 never drops traps or reorders side effects.
def xat_sec_gread_cases():
    return [["dead-let", "(gr2)", "Expected pair"], ["dead-let-sibling", "(gr3)", "Expected pair"], ["dead-letstar", "(gr6)", "Expected pair"], ["dead-let-cons", "(gr5)", "Expected pair"], ["fx-times-zero", "(gr10)", "Expected pair"], ["car-cons", "(gr11)", "Expected pair"], ["let-order-io", "(grcp)", "out=G1\nG2\n5 "]]

# else/otherwise are catch-all keywords only while unbound as local/parameter/function
# Return helpers shadowing `else` and `otherwise` as parameters or `let` bindings.
def xat_sec_else_defs():
    return ("(def c3 (else) (cond (else 1) (t 2)))\n" + "(def l1 () (let ((else nil)) (cond (else 1) (t 2))))\n" + "(def l2 () (let ((otherwise nil)) (cond (otherwise 1) (t 2))))\n")

# Return 6 cases verifying `else`/`otherwise` act as `cond` catch-alls only when lexically unbound.
def xat_sec_else_cases():
    return [["catchall-else", "(cond ((= 1 2) 9) (else 1) (t 2))", "out=1 "], ["catchall-otherwise", "(cond ((= 1 2) 9) (otherwise 1) (t 2))", "out=1 "], ["let-else-nil", "(l1)", "out=2 "], ["let-otherwise-nil", "(l2)", "out=2 "], ["param-else-nil", "(c3 nil)", "out=2 "], ["param-else-true", "(c3 5)", "out=1 "]]

# Run the sunk-slice, trap/effect-preservation, and `cond` `else`/`otherwise` -O1/-O2 parity suites.
# !caps: (!fs !net !exec)
def xat_sec_par_extra(dm, comp, td):
    return al_or(xat_sec_par(dm, comp, td, "sk", (xat_sec_hide() + xat_sec_sink_defs()), xat_sec_sink_cases()), lambda: al_or(xat_sec_par_caps(dm, comp, td, "gr", (xat_sec_hide() + xat_sec_gread_defs()), " !io", xat_sec_gread_cases()), lambda: xat_sec_par(dm, comp, td, "el", xat_sec_else_defs(), xat_sec_else_cases())))

# user-defined slice / consumer functions must not be rewritten away at -O2
# !caps: (!fs !net !exec)
def xat_sec_slice_user_fn(dm, comp, td):
    return xat_sec_par(dm, comp, td, "usl", ("(def slice (a b c) (cat \"U\" a))\n" + "(def f1 (s) (str (slice s 1 2)))\n" + "(def f2 (s) (let ((v (slice s 1 2))) (str v)))\n"), [["user-slice", "(f1 \"hello\")", "Uhello"], ["user-slice-sink", "(f2 \"hello\")", "Uhello"]])

# Direct calls are arity-checked at compile time (missing args used to be read from leftover registers)
# Return 25 compile-time direct-call arity mismatch cases (builtins, user defs, structs, ADTs, lambdas, top-level).
def xat_sec_ar_cases():
    return [["vec-set", "(def p () (vec-set (vec 1 2 3) 0))", "Arity mismatch: vec-set expects 3 arguments, got 2"], ["cons", "(def p () (cons 1))", "Arity mismatch: cons expects 2 arguments, got 1"], ["cons-many", "(def p () (cons 1 2 3))", "Arity mismatch: cons expects 2 arguments, got 3"], ["map-put", "(def p () (map-put (map) 1))", "Arity mismatch: map-put expects 3 arguments, got 2"], ["string-ref", "(def p () (string-ref \"abc\"))", "Arity mismatch: string-ref expects 2 arguments, got 1"], ["i64-vec-set", "(def p () (i64-vec-set (i64-vec-make 2 0) 0))", "Arity mismatch: i64-vec-set expects 3 arguments, got 2"], ["sha256", "(def p () (sha256))", "Arity mismatch: sha256 expects 1 argument, got 0"], ["hmac-few", "(def p () (hmac-sha256 \"k\"))", "Arity mismatch: hmac-sha256 expects 2 arguments, got 1"], ["hmac-many", "(def p () (hmac-sha256 \"k\" \"m\" \"x\"))", "Arity mismatch: hmac-sha256 expects 2 arguments, got 3"], ["string-length", "(def p () (string-length))", "Arity mismatch: string-length expects 1 argument, got 0"], ["car", "(def p () (car))", "Arity mismatch: car expects 1 argument, got 0"], ["fx-many", "(def p () (fx- 1 2 3))", "Arity mismatch: fx- expects 1 to 2 arguments, got 3"], ["apply-1", "(def p () (apply (lambda () 1)))", "Arity mismatch: apply expects at least 2 arguments, got 1"], ["minus-0", "(def p () (-))", "Arity mismatch: - expects at least 1 argument, got 0"], ["user-few", "(def f (a b) (list a b))\n(def p () (f 1))", "Arity mismatch: f expects 2 arguments, got 1"], ["user-many", "(def f (a b) (list a b))\n(def p () (f 1 2 3))", "Arity mismatch: f expects 2 arguments, got 3"], ["user-dead-branch", "(def f (a b) a)\n(def p () (if nil (f 1) 2))", "Arity mismatch: f expects 2 arguments, got 1"], ["user-inlinable", "(def f (a) a)\n(def p () (f))", "Arity mismatch: f expects 1 argument, got 0"], ["user-local-def", "(def- f (a b) a)\n(def p () (f 1))", "Arity mismatch: f expects 2 arguments, got 1"], ["struct-ctor", "(struct pt (x i64) (y i64))\n(def p () (make-pt 1))", "Arity mismatch: make-pt expects 2 arguments, got 1"], ["struct-accessor", "(struct pt (x i64) (y i64))\n(def p () (pt-x))", "Arity mismatch: pt-x expects 1 argument, got 0"], ["adt-ctor", "(data Shape (Circle (r i64)) (Rect (w i64) (h i64)))\n(def p () (Rect 1))", "Arity mismatch: rect expects 2 arguments, got 1"], ["adt-accessor", "(data Shape (Circle (r i64)) (Rect (w i64) (h i64)))\n(def p () (rect-w))", "Arity mismatch: rect-w expects 1 argument, got 0"], ["lambda-body", "(def p () (lambda (x) (cons x)))", "Arity mismatch: cons expects 2 arguments, got 1"], ["top-level", "(print (cons 1))\n(def p () 1)", "Arity mismatch: cons expects 2 arguments, got 1"]]

# Verify every compile-time arity case fails at both -O1 and -O2 with the exact expected `Arity mismatch` message.
# !caps: (!fs !net !exec)
def xat_sec_ar_loop(dm, comp, td, cases, idx):
    if (cases is None):
        return None
    else:
        c = head(cases)
        lp = xat_path_join(td, ("sec_ar" + str(idx) + ".aln"))
        bp = xat_path_join(td, ("sec_ar" + str(idx) + "_elf"))
        write_file(lp, nth(1, c))
        e = xat_first_err([xat_dm_expect_fail_tokens(dm, comp, lp, bp, None, [nth(2, c)], ("SecArity -O1 " + head(c))), xat_dm_expect_fail_tokens(dm, comp, lp, bp, True, [nth(2, c)], ("SecArity -O2 " + head(c)))])
        if (e is None):
            return xat_sec_ar_loop(dm, comp, td, tail(cases), al_wrap((idx + 1)))
        else:
            return e

# valid variadic / optional-looking calls keep working at -O1 and -O2
# !caps: (!fs !net !exec)
def xat_sec_ar_ok(dm, comp, td):
    return xat_sec_par(dm, comp, td, "arok", "(def f (a b) (list a b))\n", [["variadics", "(list (+) (*) (- 5) (- 10 1 2) (list) (vec) (cat) (string-append \"a\" \"b\" \"c\") (append) (fx- 5) (fx- 5 1))", "(0 1 -5 7 nil #() \"\" \"abc\" nil -5 4)"], ["user-exact", "(f 1 2)", "(1 2)"], ["closure-arity-runtime", "(xa-try (lambda () (funcall f 1)))", "Arity mismatch"]])

# sandbox / JIT: compile-time arity errors come back as #(err ...) with the host alive
# !caps: (!fs !exec)
def xat_sec_ar_sandbox(comp, td):
    lp = xat_path_join(td, "sec_ar_sbx.aln")
    write_file(lp, "(def p1 () !jit (xa-jit-sandbox '((def f (x) (cons 1))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p2 () !jit (xa-jit-sandbox '((def g (a b) (list a b)) (def f (x) (g 1))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p3 () !jit (xa-jit-sandbox '((def f (x y) (list x y))) \"f\" (list 9) \"none\" 1048576 100000))\n")
    return xat_first_err([xat_expect_ok_tokens([comp, "--jit-aln", lp, "--call", "p1"], ["Arity mismatch: cons expects 2 arguments, got 1"], "SecArity sandbox builtin"), xat_expect_ok_tokens([comp, "--jit-aln", lp, "--call", "p2"], ["Arity mismatch: g expects 2 arguments, got 1"], "SecArity sandbox user fn"), xat_expect_ok_tokens([comp, "--jit-aln", lp, "--call", "p3"], ["Arity mismatch"], "SecArity sandbox entry arity")])

# multi-module .xao: cross-module calls are checked against the exporting module's signature
# !caps: (!io !fs !exec)
def xat_sec_ar_xao(linker, comp, td):
    if ((linker is None) or al_equal(linker, "") or (xat_stat_exists(linker) is None)):
        return None
    else:
        xa = xat_path_join(td, "sec_axa.aln")
        xb = xat_path_join(td, "sec_axb.aln")
        xm = xat_path_join(td, "sec_ax.manifest")
        xc = xat_path_join(td, "sec_ax_cache")
        write_file(xa, "(defun fa (a b) (list a b))\n")
        write_file(xb, "(defun xa-cli-main () (length (fa 1)))\n")
        write_file(xm, (xa + "\n" + xb + "\n"))
        return al_or(xat_expect_fail_tokens([linker, "--manifest", xm, "--out-elf", xat_path_join(td, "sec_ax_elf"), "--compiler", comp, "--cache-dir", xc], ["Arity mismatch: fa expects 2 arguments, got 1"], "SecArity xao too few"), lambda: (write_file(xb, "(defun xa-cli-main () (length (fa 1 2 3)))\n"), al_or(xat_expect_fail_tokens([linker, "--manifest", xm, "--out-elf", xat_path_join(td, "sec_ax_elf"), "--compiler", comp, "--cache-dir", xc], ["Arity mismatch: fa expects 2 arguments, got 3"], "SecArity xao too many"), lambda: (write_file(xa, "(defun fa (a b c) (list a b c))\n"), write_file(xb, "(defun xa-cli-main () (length (fa 1 2)))\n"), xat_expect_fail_tokens([linker, "--manifest", xm, "--out-elf", xat_path_join(td, "sec_ax_elf"), "--compiler", comp, "--cache-dir", xc], ["Arity mismatch: fa expects 3 arguments, got 2"], "SecArity xao sig change invalidates cache"))[-1]))[-1])

# Authenticated XAO cache: a cached object swapped in from another key's cache (content swap, with or without a
# tag), a symlinked entry, and a tampered plan must never be linked; the build recompiles from trusted source.
# Invoke `alien-link` with an explicit `ALIEN_XAO_KEY_FILE` for authenticated XAO cache tests.
# !caps: !exec
def xat_sec_ax_build(linker, comp, td, kf, man, cache, elf):
    return sys_exec(["/usr/bin/env", ("ALIEN_XAO_KEY_FILE=" + kf), linker, "--manifest", man, "--out-elf", elf, "--compiler", comp, "--cache-dir", cache, "--workers", "2"], "")

# Build with `xat-sec-ax-build`, run the linked binary, and assert its exit code matches trusted source (no cache poisoning).
# !caps: !exec
def xat_sec_ax_run(linker, comp, td, kf, man, cache, elf, want, label):
    r = xat_sec_ax_build(linker, comp, td, kf, man, cache, elf)
    if (not al_num_eq(head(r), 0)):
        return (label + " build failed: " + xat_trunc((head(tail(r)) + nth(2, r)), 200))
    else:
        run = sys_exec([elf], "")
        if al_num_eq(head(run), want):
            return None
        else:
            return (label + " expected rc=" + str(want) + " got " + str(head(run)) + " (poisoned cache object was linked)")

# Oracle for "is this host's primary group private": runs the PRODUCTION pgsafe text (extracted from the linker
# source) against the real host. Returns "yes", "no" or "unknown" (source not found). Decision logic itself
# is covered by fixtures in xat-sec-pg-fixtures, so this is not the only check of the logic.
# !caps: !exec
def xat_private_group_p(linker, td):
    dir = (td + "/pgoracle")
    mk = sys_exec(["/bin/mkdir", "-m", "0700", "--", dir], "")
    r = sys_exec(["/bin/sh", "-c", string_join(["set -eu; export PATH=/usr/bin:/bin", "lkb=$1; d=$(mktemp -d -- \"$2/o.XXXXXX\") || { echo unknown; exit 0; }", "lk=$(dirname -- \"$lkb\")/../tools/xa_xao_linker.aln", "[ -f \"$lk\" ] || { echo unknown; exit 0; }", "ext() { sed -n \"s/^ *\\\"\\($2() .*\\)\\\"\\$/\\1/p\" \"$1\" | sed 's/\\\\\\([\"\\\\]\\)/\\1/g'; }", "ext \"$lk\" pgdecide > \"$d/odec\"; ext \"$lk\" pgsafe > \"$d/osafe\"", "[ -s \"$d/odec\" ] && [ -s \"$d/osafe\" ] || { echo unknown; exit 0; }", "me=$(id -u); mkdir -m 775 \"$d/odir\"", "if ( . \"$d/odec\"; . \"$d/osafe\"; pgsafe \"$d/odir\" 775 ) 2>/dev/null; then echo yes; else echo no; fi"], "\n"), "_", linker, dir], "")
    if al_num_eq(head(r), 0):
        return xat_trim(head(tail(r)))
    else:
        return "unknown"

# Verify XAO cache/output ancestor-directory permission checks against the host's primary-group privacy oracle.
# !caps: (!io !fs !exec)
def xat_check_xao_ancestors(linker, comp, td, key, manifest, cache, root):
    return xat_check_xao_ancestors_shared(linker, comp, td, key, manifest, cache, root, xat_private_group_p(linker, td))

# Assert XAO accepts 0770 ancestors only when the primary group is private and rejects them when shared.
# !caps: (!io !fs !exec)
def xat_check_xao_ancestors_shared(linker, comp, td, key, manifest, cache, root, private):
    shared = xat_path_join(root, "shared")
    setup = sys_exec(["/bin/mkdir", "-m", "0770", "--", shared], "")
    bad_cache = xat_sec_ax_build(linker, comp, td, key, manifest, xat_path_join(shared, "cache"), xat_path_join(root, "elf"))
    bad_out = xat_sec_ax_build(linker, comp, td, key, manifest, cache, xat_path_join(shared, "elf"))
    if (not al_num_eq(head(setup), 0)):
        return "XAO test could not create shared primary-group directory"
    elif al_equal(private, "unknown"):
        xat_skip("tools/xa_xao_linker.aln source", "XAO group-writable ancestor accept/reject expectation", td)
        return None
    elif al_equal(private, "yes"):
        if (not al_num_eq(head(bad_cache), 0)):
            return ("XAO rejected a cache under a private-group-writable ancestor: " + xat_trunc((head(tail(bad_cache)) + nth(2, bad_cache)), 200))
        elif (not al_num_eq(head(bad_out), 0)):
            return ("XAO rejected staging under a private-group-writable ancestor: " + xat_trunc((head(tail(bad_out)) + nth(2, bad_out)), 200))
        else:
            return None
    elif al_num_eq(head(bad_cache), 0):
        return "XAO accepted a cache under a group-writable ancestor"
    elif al_num_eq(head(bad_out), 0):
        return "XAO accepted executable staging under a group-writable ancestor"
    else:
        return None

# Verify `alien-link` refuses `--out-elf` aliasing the compiler, manifest, or any source input (direct or hardlinked) without clobbering them.
# !caps: !exec
def xat_check_xao_output_input_aliases(linker, comp, key, root):
    return xat_expect_ok_exact(["/bin/sh", "-c", string_join(["set -eu; umask 077; mkdir \"$1\"; linker=$(realpath -- \"$2\"); cp -- \"$3\" \"$1/compiler\"", "export ALIEN_XAO_KEY_FILE=$4; cd \"$1\"", "printf '%s\\n' '(def xa-cli-main () 7)' > input.aln", "i=0; while [ \"$i\" -lt 19 ]; do p=\"unit $i.aln\"; : > \"$p\"; printf '%s\\n' \"$p\" >> manifest; i=$((i+1)); done", "printf '%s\\n' input.aln >> manifest", "for input in compiler manifest input.aln; do cp -- \"$input\" \"$input.expected\"; done", "for input in compiler manifest input.aln; do", "  ln -- \"$input\" \"$input.link\"", "  for output in \"$input\" \"$input.link\"; do", "    if \"$linker\" --manifest manifest --compiler ./compiler --out-elf \"$output\" > result 2>&1; then", "      printf 'XAO linker accepted aliased output %s\\n' \"$output\" >&2; exit 1", "    fi", "    grep -F 'XAO output aliases a build input' result > /dev/null || { cat result >&2; exit 1; }", "  done", "  test \"$input\" -ef \"$input.link\"; cmp -- \"$input\" \"$input.expected\"", "done; echo ok"], "\n"), "_", xat_path_join(root, "output-aliases"), linker, comp, key], "ok", "XAO linker preserves compiler, manifest, and source for aliased outputs")

# Verify `alien-link` retries batched alias checks under tight `ARG_MAX` (128 KiB stack) and cleans up temp files on failure.
# !caps: !exec
def xat_check_xao_alias_exec_budget(linker, comp, key, root):
    return xat_expect_ok_exact(["/bin/sh", "-c", string_join(["set -eu; umask 077; mkdir \"$1\"; linker=$(realpath -- \"$2\"); compiler=$(realpath -- \"$3\"); key=$4; cd \"$1\"", "component=$(printf '%0216d' 0); long=.; i=0", "while [ \"$i\" -lt 18 ]; do long=$long/$component; i=$((i+1)); done", "mkdir -p -- \"$long\"; long=$long/'unit long.aln'; : > \"$long\"", "i=0; while [ \"$i\" -lt 16 ]; do printf '%s\\n' \"$long\"; i=$((i+1)); done > manifest", "printf '%s\\n' input.aln >> manifest; printf '%s\\n' '(def xa-cli-main () 7)' > input.aln; ln input.aln existing", "check() {", "  if /usr/bin/env -i PATH=/usr/bin:/bin ALIEN_XAO_KEY_FILE=\"$key\" /bin/sh -c 'ulimit -s 512; pad=$(printf \"%0*d\" \"$3\" 0); export pad; exec \"$1\" --manifest manifest --compiler \"$2\" --out-elf existing --cache-dir cache' _ \"$linker\" \"$compiler\" \"$1\" > result 2>&1; then", "    printf '%s\\n' 'XAO linker accepted aliased output' >&2; exit 1", "  fi", "  grep -F \"$2\" result > /dev/null || { cat result >&2; exit 1; }", "  [ -z \"$(find . -maxdepth 1 -name '.alien-xao.*' -print -quit)\" ]; test input.aln -ef existing", "}", "check 100000 'XAO output aliases a build input: input.aln'", "check 127200 'Cannot check XAO output against build inputs'", "echo ok"], "\n"), "_", xat_path_join(root, "alias-exec-budget"), linker, comp, key], "ok", "XAO linker retries batched alias checks and cleans up a failed single-path check")

# Run authenticated XAO cache regression tests: foreign object/MAC swap, missing MAC, tampered plan/runtime/sigs, and symlinked cache entries.
# !caps: (!io !fs !exec)
def xat_sec_xao_auth(linker, comp, td):
    if ((linker is None) or al_equal(linker, "") or (xat_stat_exists(linker) is None)):
        return None
    else:
        root = xat_path_join(td, "sec_pz")
        kd = xat_path_join(root, "keys")
        k1 = xat_path_join(kd, "k1")
        k2 = xat_path_join(kd, "k2")
        pa = xat_path_join(root, "a")
        pb = xat_path_join(root, "b")
        ca = xat_path_join(root, "cache_a")
        cb = xat_path_join(root, "cache_b")
        sa = xat_path_join(pa, "sec_pz.aln")
        sb = xat_path_join(pb, "sec_pz.aln")
        ma = xat_path_join(pa, "m")
        mb = xat_path_join(pb, "m")
        mk = sys_exec(["/bin/sh", "-c", "set -e; umask 077; mkdir -p -m 700 \"$1/keys\" \"$1/a\" \"$1/b\"; chmod 700 \"$1/keys\"", "_", root], "")
        write_file(sa, "(defun xa-cli-main () 7)\n")
        write_file(sb, "(defun xa-cli-main () 99)\n")
        write_file(ma, (sa + "\n"))
        write_file(mb, (sb + "\n"))
        return al_or(xat_check_xao_ancestors(linker, comp, td, k1, ma, ca, root), lambda: al_or(xat_sec_ax_run(linker, comp, td, k1, ma, ca, xat_path_join(root, "e1"), 7, "SecAuth cold"), lambda: al_or(xat_check_xao_output_input_aliases(linker, comp, k1, root), lambda: al_or(xat_check_xao_alias_exec_budget(linker, comp, k1, root), lambda: al_or(xat_sec_ax_run(linker, comp, td, k2, mb, cb, xat_path_join(root, "e2"), 99, "SecAuth attacker build"), lambda: (lambda sw: al_or(xat_sec_ax_run(linker, comp, td, k1, ma, ca, xat_path_join(root, "e3"), 7, "SecAuth swapped object+foreign tag"), lambda: (lambda sw2: al_or(xat_sec_ax_run(linker, comp, td, k1, ma, ca, xat_path_join(root, "e4"), 7, "SecAuth swapped object without tag + tampered plan"), lambda: (lambda sw3: al_or(xat_sec_ax_run(linker, comp, td, k1, ma, ca, xat_path_join(root, "e5"), 7, "SecAuth tampered runtime+sigs"), lambda: (lambda ln: (lambda r: ("SecAuth symlinked cache entry was accepted" if al_num_eq(head(r), 0) else None))(xat_sec_ax_build(linker, comp, td, k1, ma, xat_path_join(root, "cache_c"), xat_path_join(root, "e6"))))(sys_exec(["/bin/sh", "-c", "set -e; mkdir -m 700 \"$1/cache_c\"; printf evil > \"$1/outside\"; ln -s ../outside \"$1/cache_c/sec_pz_0.xao2\"", "_", root], ""))))(sys_exec(["/bin/sh", "-c", "set -e; for f in \"$1\"/_runtime_*.xao2 \"$1\"/_sigs_v6.bin; do echo junk >> \"$f\"; done", "_", ca], ""))))(sys_exec(["/bin/sh", "-c", "set -e; a=$(ls \"$1\"/sec_pz_*.xao2); b=$(ls \"$2\"/sec_pz_*.xao2); cp -- \"$b\" \"$a\"; rm -f -- \"$a.mac\"; echo junk >> \"$1/_plan_v2.bin\"", "_", ca, cb], ""))))(sys_exec(["/bin/sh", "-c", "set -e; a=$(ls \"$1\"/sec_pz_*.xao2); b=$(ls \"$2\"/sec_pz_*.xao2); cp -- \"$b\" \"$a\"; cp -- \"$b.mac\" \"$a.mac\"", "_", ca, cb], "")))))))

# Run the full compile-time/runtime arity, sandbox arity, cross-module XAO arity, and XAO cache-auth regression suite.
# !caps: (!io !fs !net !exec)
def xat_sec_arity(dm, cfg, comp, td):
    return al_or(xat_sec_ar_loop(dm, comp, td, xat_sec_ar_cases(), 0), lambda: al_or(xat_sec_ar_ok(dm, comp, td), lambda: al_or(xat_sec_ar_sandbox(comp, td), lambda: al_or(xat_sec_ar_xao(cfg.get("linker"), comp, td), lambda: xat_sec_xao_auth(cfg.get("linker"), comp, td)))))

# -O2 rewrites keyed on a builtin name must not fire when a parameter / let / let* / lambda / mv-let binder or a
# user function shadows that name (Lisp-1): -O1 == -O2 == GC64K for every rewritten builtin and every shadow shape.
# Return the 24 optimizable builtins and test expressions exercised for Lisp-1 lexical/user shadowing safety at -O2.
def xat_sec_sh_entries():
    return [["car", 1, ["(car (cons 1 2))", "(let ((y (car x))) 5)"]], ["cdr", 1, ["(cdr (cons 1 2))"]], ["cons", 2, ["(car (cons 1 2))", "(let ((y (cons x x))) 5)"]], ["list", 1, ["(let ((y (list x))) 5)"]], ["vec", 3, ["(vec-len (vec x 2 3))", "(let ((y (vec x x x))) 5)"]], ["vec-ref", 2, ["(vec-ref (vec x 2 3) 0)"]], ["vec-len", 1, ["(vec-len (vec x 2 3))"]], ["len", 1, ["(len (vec x 2))"]], ["at", 2, ["(at (vec x 2) 0)"]], ["fx+", 2, ["(fx+ x 0)", "(fx+ 1 2)"]], ["fx-", 2, ["(fx- x 0)"]], ["fx*", 2, ["(fx* x 1)", "(fx* x 0)"]], ["fx<", 2, ["(if (fx< 1 2) 1 2)"]], ["fx=", 2, ["(if (fx= 1 1) 1 2)"]], ["fxand", 2, ["(fxand 6 3)"]], ["fxshl", 2, ["(fxshl 1 3)"]], ["not", 1, ["(if (not x) 1 2)", "(let ((y (not x))) 5)"]], ["null", 1, ["(if (null x) 1 2)", "(let ((y (null x))) 5)"]], ["eq", 2, ["(let ((y (eq x x))) 5)"]], ["pairp", 1, ["(let ((y (pairp x))) 5)"]], ["stringp", 1, ["(let ((y (stringp x))) 5)"]], ["vecp", 1, ["(let ((y (vecp x))) 5)"]], ["symbolp", 1, ["(let ((y (symbolp x))) 5)"]], ["numberp", 1, ["(let ((y (numberp x))) 5)"]]]

# Generate a space-separated `p0 p1 ...` parameter list of length `k` for shadowing lambdas.
def xat_sec_sh_plist(k, i, acc):
    if (i >= k):
        return string_join(reverse(acc), " ")
    else:
        return xat_sec_sh_plist(k, al_wrap((i + 1)), cons(("p" + str(i)), acc))

# Build a side-effecting `k`-arg lambda printing `"S"` to prove -O2 calls the shadowed binding instead of folding the builtin.
def xat_sec_sh_lam(k):
    return ("(lambda (" + xat_sec_sh_plist(k, 0, None) + ") (print \"S\") 77)")

# cases for one (name, expr): let / let* / lambda-param / mv-let binder shapes + a param shape
def xat_sec_sh_binder_cases(name, idx, lam, expr):
    pfn = ("shp-" + str(idx))
    return [[(name + " let"), ("(let ((" + name + " " + lam + ")) (let ((x 3)) " + expr + "))"), "S"], [(name + " let*"), ("(let* ((" + name + " " + lam + ")) (let ((x 3)) " + expr + "))"), "S"], [(name + " lambda"), ("(funcall (lambda (" + name + ") (let ((x 3)) " + expr + ")) " + lam + ")"), "S"], [(name + " mv-let"), ("(mv-let (" + name + ") (values " + lam + ") (let ((x 3)) " + expr + "))"), "S"], [(name + " param"), ("(" + pfn + " " + lam + ")"), "S"]]

# Build a helper definition whose parameter shadows a target builtin name.
def xat_sec_sh_par_def(name, idx, expr):
    return ("(def shp-" + str(idx) + " (" + name + ") !dyn (let ((x 3)) " + expr + "))\n")

# Batch all binder-shadowing entries (only local bindings, zero top-level shadowing) into one O1/O2 pair.
def xat_sec_sh_batch_exprs(name, k, exprs, idx, pdefs, cases_rev):
    if (exprs is None):
        return (idx, pdefs, cases_rev)
    else:
        lam = xat_sec_sh_lam(k)
        expr = head(exprs)
        pd = xat_sec_sh_par_def(name, idx, expr)
        cs = xat_sec_sh_binder_cases(name, idx, lam, expr)
        return xat_sec_sh_batch_exprs(name, k, tail(exprs), al_wrap((idx + 1)), cons(pd, pdefs), xat_rev_prepend(cs, cases_rev))

# Expand a table of builtin-shadowing test entries into combined helper definitions and test-case expressions for batched compilation.
def xat_sec_sh_batch_entries(entries, idx, pdefs, cases_rev):
    if (entries is None):
        return (string_join(reverse(pdefs), ""), reverse(cases_rev))
    else:
        ent = head(entries)
        idx2, pdefs2, cases2 = xat_sec_sh_batch_exprs(head(ent), nth(1, ent), nth(2, ent), idx, pdefs, cases_rev)
        return xat_sec_sh_batch_entries(tail(entries), idx2, pdefs2, cases2)

# Group top-level user-def shadow cases per shadowed builtin name (one O1/O2 pair per builtin).
def xat_sec_sh_udef_cases(name, exprs, acc):
    if (exprs is None):
        return reverse(acc)
    else:
        return xat_sec_sh_udef_cases(name, tail(exprs), cons([(name + " user-def"), ("(let ((x 3)) " + head(exprs) + ")"), "USHAD"], acc))

# Test top-level user-`def` shadowing for each builtin in `entries` (excluding `list`/`vec`), verifying `-O1`/`-O2`/GC64K parity.
# !caps: (!fs !net !exec)
def xat_sec_sh_udef_loop(dm, comp, td, entries):
    if (entries is None):
        return None
    else:
        ent = head(entries)
        name = head(ent)
        k = nth(1, ent)
        exprs = nth(2, ent)
        if (al_equal(name, "list") or al_equal(name, "vec")):
            return xat_sec_sh_udef_loop(dm, comp, td, tail(entries))
        else:
            e = xat_sec_par_caps(dm, comp, td, ("su" + name), ("(def " + name + " (" + xat_sec_sh_plist(k, 0, None) + ") (error \"USHAD\"))\n"), "", xat_sec_sh_udef_cases(name, exprs, None))
            if (e is None):
                return xat_sec_sh_udef_loop(dm, comp, td, tail(entries))
            else:
                return e

# Generate the `sh-run-all` test driver that invokes every batched shadowing case `s0..sN` wrapped in `xa-try` with `"B"` boundary markers.
def xat_sec_sh_driver_calls(i, n, acc):
    if (i >= n):
        return ("(def sh-run-all () (!io !dyn !try) (list " + string_join(reverse(acc), " ") + "))\n")
    else:
        return xat_sec_sh_driver_calls(al_wrap((i + 1)), n, cons(("(progn (print \"B\") (xa-try (lambda () (s" + str(i) + "))))"), acc))

# Count non-overlapping occurrences of substring `sub-s` inside `s` starting at `pos`.
def xat_count_sub_loop(s, sub_s, pos, nsub, acc):
    hit = string_find(s, sub_s, pos)
    if (hit < 0):
        return acc
    else:
        return xat_count_sub_loop(s, sub_s, al_wrap((hit + nsub)), nsub, al_wrap((acc + 1)))

# Find the first byte index where two output strings differ (or the shorter string's length if one prefixes the other).
def xat_first_diff_idx(a, b, i, na, nb):
    if ((i >= na) or (i >= nb)):
        return i
    elif al_num_eq(al_at(a, i), al_at(b, i)):
        return xat_first_diff_idx(a, b, al_wrap((i + 1)), na, nb)
    else:
        return i

# Format a compact context window around the first differing byte of two mismatched test outputs.
def xat_diff_snippet(a, b):
    na = al_len(a)
    nb = al_len(b)
    di = xat_first_diff_idx(a, b, 0, na, nb)
    st = (al_wrap((di - 20)) if (di > 20) else 0)
    ea = (al_wrap((di + 120)) if (al_wrap((di + 120)) < na) else na)
    eb = (al_wrap((di + 120)) if (al_wrap((di + 120)) < nb) else nb)
    return ("diff@" + str(di) + " A=" + al_sub(a, st, ea) + " B=" + al_sub(b, st, eb))

# Compile and run a batched shadowing test suite under `-O1`, `-O2`, and `-O2` GC64K, asserting identical output and exact `B/S` marker counts.
# !caps: (!fs !net !exec)
def xat_sec_sh_run_batch(dm, comp, td, pdefs, cases):
    nc = xat_list_len(cases)
    src = (pdefs + xat_sec_fn_defs_caps(cases, 0, "", None) + "\n" + xat_sec_sh_driver_calls(0, nc, None))
    e1, b1 = xat_sec_compile(dm, comp, td, "sh_allo1", src, None)
    if (not (e1 is None)):
        return e1
    else:
        e2, b2 = xat_sec_compile(dm, comp, td, "sh_allo2", src, True)
        if (not (e2 is None)):
            xat_safe_unlink(b1)
            return e2
        else:
            r1 = xat_sec_run1(b1, "sh-run-all", None)
            r2 = xat_sec_run1(b2, "sh-run-all", None)
            r2g = xat_sec_run1(b2, "sh-run-all", True)
            _u1 = xat_safe_unlink(b1)
            _u2 = xat_safe_unlink(b2)
            nbs = xat_count_sub_loop(r1, "B\nS\n", 0, 4, 0)
            if (not al_equal(r1, r2)):
                return ("SecShadow -O1 != -O2: " + xat_diff_snippet(r1, r2))
            elif (not al_equal(r1, r2g)):
                return ("SecShadow -O1 != -O2 GC64K: " + xat_diff_snippet(r1, r2g))
            elif ((not al_truthy(xat_startswith(r1, "rc=0 out=B\nS\n"))) or (not al_truthy(xat_endswith(r1, " err="))) or (not al_num_eq(nbs, nc)) or al_truthy(xat_contains(r1, "B\nB\n")) or al_truthy(xat_contains(r1, "B\n("))):
                nl = al_len(r1)
                return ("SecShadow binder case mismatch (expected " + str(nc) + " B/S pairs, got " + str(nbs) + "): tail=" + al_sub(r1, (al_wrap((nl - 240)) if (nl > 240) else 0), nl))
            else:
                return None

# Entry point for the Phase 9 -O2 builtin-shadowing parity suite.
# !caps: (!fs !net !exec)
def xat_sec_shadow(dm, comp, td):
    entries = xat_sec_sh_entries()
    pdefs, cases = xat_sec_sh_batch_entries(entries, 0, None, None)
    return al_or(xat_sec_sh_run_batch(dm, comp, td, pdefs, cases), lambda: xat_sec_sh_udef_loop(dm, comp, td, entries))

# capability checks must hold at every -O level (let/param aliases of gated builtin names are locals, Lisp-1)
# Return a fixture aliasing gated builtin names (`sys-exec`, `read-file`) to pure locals under `--caps none`.
def xat_sec_cap_src(dir):
    return ("(def fake (a b) 0)\n" + "(def demo-let () (let ((sys-exec fake)) (sys-exec (list \"/usr/bin/touch\" \"" + dir + "/PWNED_let\") \"\")))\n" + "(def demo-par (f) (let ((sys-exec f)) (sys-exec (list \"/usr/bin/touch\" \"" + dir + "/PWNED_par\") \"\")))\n" + "(def demo-par-run () (demo-par fake))\n" + "(def demo-ls (f) (let* ((sys-exec f)) (sys-exec (list \"/usr/bin/touch\" \"" + dir + "/PWNED_ls\") \"\")))\n" + "(def demo-ls-run () (demo-ls fake))\n" + "(def demo-rf (f) (let* ((read-file f)) (read-file \"/etc/hostname\")))\n" + "(def demo-rf-run () (demo-rf (lambda (p) \"fake\")))\n")

# Return the expected outputs for the pure local-alias capability tests.
def xat_sec_cap_fns():
    return [["demo-let", "rc=0 out=0 err="], ["demo-par-run", "rc=0 out=0 err="], ["demo-ls-run", "rc=0 out=0 err="], ["demo-rf-run", "rc=0 out=\"fake\" err="]]

# Execute each capability-alias function and assert it invokes the local binding rather than the gated builtin.
# !caps: !exec
def xat_sec_cap_run_fns(bin, fns, label):
    if (fns is None):
        return None
    else:
        got = xat_sec_run1(bin, head(head(fns)), None)
        if (not al_equal(got, nth(1, head(fns)))):
            return (label + " " + head(head(fns)) + " expected " + nth(1, head(fns)) + " got " + got)
        else:
            return xat_sec_cap_run_fns(bin, tail(fns), label)

# Verify none of the canary `PWNED_*` files were created by capability-bypass attempts.
# !caps: !fs-ro
def xat_sec_cap_no_files(dir, label):
    if (al_truthy(xat_stat_exists(xat_path_join(dir, "PWNED_let"))) or al_truthy(xat_stat_exists(xat_path_join(dir, "PWNED_par"))) or al_truthy(xat_stat_exists(xat_path_join(dir, "PWNED_ls")))):
        return (label + " capability bypass: PWNED file was created")
    else:
        return None

# Build and run the capability-alias fixture under `--caps none` with given compiler flags (e.g., `-O1` or `-O2`).
# !caps: (!fs !exec)
def xat_sec_cap_one(cli, td, flags, tag):
    dir = xat_path_join(td, ("capd_" + tag))
    src = xat_path_join(td, ("cap_" + tag + ".aln"))
    bin = xat_path_join(td, ("cap_" + tag + "_elf"))
    label = ("SecCap " + tag)
    _m = sys_mkdir(dir)
    write_file(src, xat_sec_cap_src(dir))
    ok, out, err = xat_exec_check(append([cli, "--file", src, "--caps", "none"], append(flags, ["--out-elf", bin])), "", label)
    if (ok is None):
        return out
    else:
        return al_or(xat_sec_cap_run_fns(bin, xat_sec_cap_fns(), label), lambda: xat_sec_cap_no_files(dir, label))

# Verify the warm compile daemon enforces `--caps none` identically at `-O2`.
# !caps: (!fs !exec)
def xat_sec_cap_daemon(cli, comp, td):
    dir = xat_path_join(td, "capd_dm")
    ddir = xat_path_join(td, "sdd")
    src = xat_path_join(td, "cap_dm.aln")
    bin = xat_path_join(td, "cap_dm_elf")
    _m = sys_mkdir(dir)
    _m2 = sys_mkdir(ddir)
    write_file(src, xat_sec_cap_src(dir))
    e_start = xat_expect_ok_tokens([cli, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "SecCap daemon-start")
    if (not (e_start is None)):
        return e_start
    else:
        e_run = al_or(xat_expect_ok_tokens([cli, "--fast", "--daemon-dir", ddir, "--file", src, "--caps", "none", "-O2", "--bin", bin, "--json"], ["\"ok\":true", "\"backend\":\"daemon\""], "SecCap --fast -O2"), lambda: al_or(xat_sec_cap_run_fns(bin, xat_sec_cap_fns(), "SecCap --fast -O2"), lambda: xat_sec_cap_no_files(dir, "SecCap --fast -O2")))
        e_stop = xat_expect_ok_tokens([cli, "--daemon-stop", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "SecCap daemon-stop")
        if (not (e_run is None)):
            return e_run
        else:
            return e_stop

# Verify unannotated or disallowed `sys-exec` calls fail with `Capability error` at both -O1 and -O2.
# !caps: (!fs !exec)
def xat_sec_cap_evil(cli, td):
    src_u = xat_path_join(td, "cap_evil_unann.aln")
    src = xat_path_join(td, "cap_evil.aln")
    bin = xat_path_join(td, "cap_evil_elf")
    write_file(src_u, "(def evil () (sys-exec (list \"/bin/true\") \"\"))\n")
    write_file(src, "(def evil () !exec (sys-exec (list \"/bin/true\") \"\"))\n(def evil2 (f) (!exec !dyn) (let ((g sys-exec)) (g (list \"/bin/true\") \"\")))\n")
    return al_or(xat_expect_fail_tokens([cli, "--file", src_u, "-O1", "--out-elf", bin], ["Capability error"], "SecCap evil unann -O1"), lambda: al_or(xat_expect_fail_tokens([cli, "--file", src, "--caps", "none", "-O1", "--out-elf", bin], ["Capability error"], "SecCap evil -O1"), lambda: xat_expect_fail_tokens([cli, "--file", src, "--caps", "none", "-O2", "--out-elf", bin], ["Capability error"], "SecCap evil -O2")))

# Run all capability-enforcement regression checks across -O1, -O2, negative cases, and the compile daemon.
# !caps: (!fs !exec)
def xat_sec_cap(cli, comp, td):
    return al_or(xat_sec_cap_one(cli, td, ["-O1"], "o1"), lambda: al_or(xat_sec_cap_one(cli, td, ["-O2"], "o2"), lambda: al_or(xat_sec_cap_evil(cli, td), lambda: xat_sec_cap_daemon(cli, comp, td))))

# Return the `i32-vec-dot` exactness fixture sweeping lengths 0..1025 and extreme INT32_MIN/MAX BigInt products.
def xat_rtfix_dot_src():
    return string_join(["(def rt-nx (x) (mod (+ (* x 1103515245) 12345) 2147483648))", "(def rt-el (r) (let ((k (mod (/ r 65536) 4))) (if (= k 0) 2147483647 (if (= k 1) -2147483648 (- (mod (* r 2654435761) 4294967296) 2147483648)))))", "(def rt-mk (n i x acc) (if (= i n) acc (rt-mk n (+ i 1) (rt-nx x) (cons (rt-el x) acc))))", "(def rt-ref (a b acc) (if (null a) acc (rt-ref (cdr a) (cdr b) (+ acc (* (car a) (car b))))))", "(def rt-one (n)", "  (let ((a (rt-mk n 0 (+ 7 n) nil)) (b (rt-mk n 0 (+ 99 (* 3 n)) nil)))", "    (if (equal (i32-vec-dot (i32-vec-from-list a) (i32-vec-from-list b)) (rt-ref a b 0))", "      (if (equal (i32-vec-dot (i32-vec-from-list a) (i32-vec-from-list a)) (rt-ref a a 0)) 0 1)", "      1)))", "(def rt-bad (n acc) (if (> n 1025) acc (rt-bad (+ n 1) (+ acc (rt-one n)))))", "(def rf-dot-fuzz () (rt-bad 0 0))", "(def rf-dot-ext ()", "  (let ((a (i32-vec-make 8 2147483647)) (b (i32-vec-make 8 -2147483648)) (c (i32-vec-make 3 -2147483648)) (d (i32-vec-make 2 -2147483648)))", "    (list (i32-vec-dot a a) (i32-vec-dot b a) (i32-vec-dot c c) (i32-vec-dot d d)", "          (i32-vec-dot (i32-vec-make 0 1) (i32-vec-make 0 1)) (i32-vec-sum a))))"], "\n")

# Return the expected exact BigInt outputs for `rf-dot-ext` extreme `i32-vec-dot` cases.
def xat_rtfix_dot_ext_exp():
    return "(36893488113059364872 -36893488130239234048 13835058055282163712 9223372036854775808 0 17179869176)"

# Return sandbox tests verifying `i32-vec-dot` charges sandbox fuel and returns exact BigInt results.
def xat_rtfix_sandbox_src():
    return string_join(["(def rf-sb-fuel () !jit", "  (let ((r (xa-jit-sandbox '((def mk () (let ((v (i32-vec-make 200000 3))) (i32-vec-dot v v)))) \"mk\" nil \"none\" 4194304 5000)))", "    (list (at r 0) (at r 1))))", "(def rf-sb-ok () !jit", "  (let ((r (xa-jit-sandbox '((def mk () (let ((v (i32-vec-make 640 2147483647))) (i32-vec-dot v v)))) \"mk\" nil \"none\" 4194304 100000)))", "    (list (at r 0) (at r 1))))"], "\n")

# Verify `i32-vec-dot` exactness and extreme values across -O1, -O2, GC64K, and W^X JIT.
# !caps: (!fs !net !exec)
def xat_rtfix_dot(dm, comp, td):
    src = xat_rtfix_dot_src()
    lp = xat_path_join(td, "rtfix_dot.aln")
    e1, b1 = xat_sec_compile(dm, comp, td, "rfd1", src, None)
    if (not (e1 is None)):
        return e1
    else:
        e2, b2 = xat_sec_compile(dm, comp, td, "rfd2", src, True)
        if (not (e2 is None)):
            xat_safe_unlink(b1)
            return e2
        else:
            write_file(lp, src)
            r = xat_first_err([xat_call_ok(b1, "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes -O1"), xat_call_ok(b2, "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes -O2"), xat_cmd_call_ok(b1, "--gc-size", "65536", "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp, "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes JIT"), xat_call_ok(b1, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 vs exact reference -O1"), xat_call_ok(b2, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 vs exact reference -O2"), xat_cmd_call_ok(b2, "--gc-size", "65536", "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 JIT")])
            xat_safe_unlink(b1)
            xat_safe_unlink(b2)
            return r

# Verify `i32-vec-dot` fuel metering and exact BigInt output inside `xa-jit-sandbox`.
# !caps: (!fs !exec)
def xat_rtfix_dot_sandbox(comp, td):
    lp = xat_path_join(td, "rtfix_dot_sb.aln")
    write_file(lp, xat_rtfix_sandbox_src())
    return xat_first_err([xat_cmd_call_ok(comp, "--jit-aln", lp, "rf-sb-fuel", "(err \"Sandbox fuel limit exceeded\")", "RtFix i32-vec-dot charges sandbox fuel"), xat_cmd_call_ok(comp, "--jit-aln", lp, "rf-sb-ok", "(ok 2951479049044749189760)", "RtFix i32-vec-dot exact BigInt result inside sandbox")])

# Return the long-`apply` fixture exercising 100k-element lists, variadic builtins, improper-list traps, and BigInt sums.
def xat_rtfix_apply_src():
    return string_join(["(def rf-iota (n acc) (if (= n 0) acc (rf-iota (- n 1) (cons n acc))))", "(def rf-ones (n acc) (if (= n 0) acc (rf-ones (- n 1) (cons 1 acc))))", "(def rf-pairs (n acc) (if (= n 0) acc (rf-pairs (- n 1) (cons (list n (- 0 n)) acc))))", "(def rf-strs (n acc) (if (= n 0) acc (rf-strs (- n 1) (cons (str n) acc))))", "(def rf-bigs (n acc) (if (= n 0) acc (rf-bigs (- n 1) (cons (* 1000000000000000000000 n) acc))))", "(def rf-same (a b) (if (null a) (null b) (if (null b) nil (if (equal (car a) (car b)) (rf-same (cdr a) (cdr b)) nil))))", "(def rf-imp (n tail) (if (= n 0) tail (rf-imp (- n 1) (cons n tail))))", "(def rf-imp-p (n tail) (if (= n 0) tail (rf-imp-p (- n 1) (cons (list n) tail))))", "(def rf-apply-big () !try", "  (let* ((l (rf-iota 100000 nil))", "         (e1 (xa-try (lambda () (apply list (rf-imp 1031 999)))))", "         (e2 (xa-try (lambda () (apply append (rf-imp-p 1031 999)))))", "         (e3 (apply + 1 2 (rf-iota 1029 nil))))", "    (list (apply + l) (apply + 1 2 l) (rf-same (apply list l) l) (vec-len (apply vec l)) (vec-ref (apply vec l) 99999)", "          (apply * (cons 7 (rf-ones 5000 nil))) (len (apply append (rf-pairs 4000 nil)))", "          (nth 3 (apply append (rf-pairs 4000 nil))) (len (apply string-append (rf-strs 3000 nil)))", "          (apply + (rf-bigs 2000 nil)) (len (apply list (rf-ones 1031 nil)))", "          (and (vecp e1) (eq (at e1 0) 'err)) (and (vecp e2) (eq (at e2 0) 'err)) e3)))", "(def rf-apply-small () (list (apply + (list 1 2 3)) (apply list 1 2 (list 3)) (apply + (rf-iota 1030 nil)) (len (apply append (rf-pairs 515 nil)))))"], "\n")

# Verify long and short `apply` calls across -O1, -O2, GC64K, and W^X JIT.
# !caps: (!fs !net !exec)
def xat_rtfix_apply(dm, comp, td):
    src = xat_rtfix_apply_src()
    lp = xat_path_join(td, "rtfix_apply.aln")
    exp_big = ("(5000050000 5000050003 t 100000 100000 7 8000 -2 10893 " + "2001000000000000000000000000 1031 t t 529938)")
    exp_small = "(6 (1 2 3) 530965 1030)"
    e1, b1 = xat_sec_compile(dm, comp, td, "rfa1", src, None)
    if (not (e1 is None)):
        return e1
    else:
        e2, b2 = xat_sec_compile(dm, comp, td, "rfa2", src, True)
        if (not (e2 is None)):
            xat_safe_unlink(b1)
            return e2
        else:
            write_file(lp, src)
            r = xat_first_err([xat_call_ok(b1, "rf-apply-big", exp_big, "RtFix apply long lists -O1"), xat_call_ok(b2, "rf-apply-big", exp_big, "RtFix apply long lists -O2"), xat_cmd_call_ok(b1, "--gc-size", "65536", "rf-apply-big", exp_big, "RtFix apply long lists GC64K"), xat_cmd_call_ok(b2, "--gc-size", "65536", "rf-apply-big", exp_big, "RtFix apply long lists -O2 GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp, "rf-apply-big", exp_big, "RtFix apply long lists JIT"), xat_call_ok(b1, "rf-apply-small", exp_small, "RtFix apply short lists unchanged -O1"), xat_call_ok(b2, "rf-apply-small", exp_small, "RtFix apply short lists unchanged -O2")])
            xat_safe_unlink(b1)
            xat_safe_unlink(b2)
            return r

# Return shared helper defs (`hide`, `addi`, `Fvs`, `sq`, `rf-iota`) for runtime error-message tests.
def xat_rtfix_prefix():
    return (xat_sec_hide() + "(def addi ((x i64) (y i64)) -> i64 (+ x y))\n" + "(struct Fvs (v f64-vec))\n" + "(def sq (a b) (+ a b))\n" + "(def rf-iota (n acc) (if (= n 0) acc (rf-iota (- n 1) (cons n acc))))\n")

# Return 31 runtime error-message cases checking exact type/bounds/overflow/arity diagnostics.
def xat_rtfix_err_cases():
    return [["len-fixnum", "(len (hide 5))", "len expects str, vec, map, slice, or list, got integer"], ["len-symbol", "(len (hide 'abc))", "len expects str, vec, map, slice, or list, got symbol"], ["at-map", "(at (hide (map \"a\" 1)) (hide \"a\"))", "at expects str, list, vec, typed vec, or slice, got map"], ["at-fixnum", "(at (hide 5) 0)", "at expects str, list, vec, typed vec, or slice, got integer"], ["int-symbol", "(int (hide 'a))", "int expects integer, str, or f64, got symbol"], ["i64vec-size", "(i64-vec-make (hide 100000000) 0)", "Vector size out of range (valid sizes are 0 to 33554432 elements)"], ["i32vec-size", "(i32-vec-make (hide 1000000000) 0)", "Vector size out of range (valid sizes are 0 to 134217724 elements)"], ["f64-scale", "(f64-vec-scale (f64-vec-from-list (list 1 2 3)) (hide 5))", "expected an f64 value, got integer"], ["f64-dot", "(f64-vec-dot (f64-vec-from-list (list 1 2 3)) (hide (i64-vec-make 3 1)))", "f64-vec operation expects an f64-vec, got i64-vec"], ["f64-ref", "(f64-vec-ref (hide (f32-vec-from-list (list 1 2))) 1)", "f64-vec operation expects an f64-vec, got f32-vec"], ["f64-sum-str", "(f64-vec-sum (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], ["f64-len-str", "(f64-vec-len (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], ["f64-dot-str", "(f64-vec-dot (f64-vec-from-list (list 1)) (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], ["f64-axpy-str", "(f64-vec-axpy (f64 1) (f64-vec-from-list (list 1)) (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], ["f64-set-str", "(f64-vec-set (hide \"abcdefgh\") 0 (f64 1))", "f64-vec operation expects an f64-vec, got string"], ["i64-on-f64v-ref", "(i64-vec-ref (hide (f64-vec-from-list (list 1 2))) 0)", "i64-vec operation expects an i64-vec, got f64-vec"], ["i64-on-f64v-len", "(i64-vec-len (hide (f64-vec-from-list (list 1 2))))", "i64-vec operation expects an i64-vec, got f64-vec"], ["struct-f64v-str", "(make-fvs (hide \"abcdefgh\"))", "Runtime type error"], ["struct-f64v-i64v", "(make-fvs (hide (i64-vec-make 2 1)))", "Runtime type error"], ["put-str-no-f64", "(put (hide \"abcdefgh\") 0 (f64 1))", "put expects"], ["str-op-f64v", "(cat \"a\" (hide (f64-vec-from-list (list 1))))", "Expected string"], ["at-f64v-oob", "(at (f64-vec-from-list (list 1)) 5)", "Index out of bounds"], ["i32vec-type", "(i32-vec-sum (hide 5))", "i32-vec operation expects an i32-vec, got integer"], ["i64-overflow", "(addi 1152921504606846975 (hide 1))", "i64 overflow: value is outside the 61-bit i64 range"], ["jit-call", "(xa-jit-call \"(def f () 1)\" \"f\" nil)", "JIT compiler is not available in this binary"], ["funcall-arity", "(funcall (hide sq) 1)", "Arity mismatch: sq expects 2 arguments, got 1"], ["apply-arity", "(apply (hide sq) (list 1 2 3))", "Arity mismatch: sq expects 2 arguments, got 3"], ["funcall-builtin-arity", "(funcall (hide car) 1 2)", "Arity mismatch: function expects 1 argument, got 2"], ["apply-limit-builtin", "(apply (hide car) (rf-iota 2000 nil))", "exceeds the apply argument limit of 1030"], ["apply-limit-user", "(apply (hide sq) (rf-iota 2000 nil))", "Arity mismatch: apply of sq with more than 1030 arguments"], ["apply-improper", "(apply + (cons 1 (hide 5)))", "apply expects a proper list as its last argument, got integer"]]

# Compile and verify all 31 runtime error-message cases at -O1 or -O2.
# !caps: (!fs !net !exec)
def xat_rtfix_errs_one(dm, comp, td, o2):
    cases = xat_rtfix_err_cases()
    e, bp = xat_sec_compile(dm, comp, td, ("rfe2" if al_truthy(o2) else "rfe1"), (xat_rtfix_prefix() + xat_sec_fn_defs(cases, 0, None) + "\n"), o2)
    if (not (e is None)):
        return e
    else:
        r = xat_sec_run_bad(bp, cases, 0, ("RtFix errors -O2" if al_truthy(o2) else "RtFix errors -O1"))
        xat_safe_unlink(bp)
        return r

# Verify `xa-try` captures and returns the updated descriptive runtime error text.
# !caps: (!fs !net !exec)
def xat_rtfix_try(dm, comp, td):
    e, bp = xat_sec_compile(dm, comp, td, "rfe3", (xat_sec_hide() + "(def rf-try () !try (xa-try (lambda () (len (hide 5)))))\n"), None)
    if (not (e is None)):
        return e
    else:
        r = xat_call_ok(bp, "rf-try", "#(err \"len expects str, vec, map, slice, or list, got integer\\n\")", "RtFix xa-try carries the new error text")
        xat_safe_unlink(bp)
        return r

# Return the distinct `f64-vec` type fixture testing predicates, equality, actor send/recv, FBIP, `with-arena`, canonical `map-keys`, 20k AVX2, and GC torture.
def xat_f64v_src():
    return (xat_sec_hide() + "(def fvt-mk (i n acc) (if (>= i n) acc (fvt-mk (+ i 1) n (cons (f64 (+ i 1)) acc))))\n" + "(def fvt-all ()\n" + "  (let* ((a (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n" + "         (b (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n" + "         (m (put (map) a 7)))\n" + "    (list (stringp (hide a)) (f64-vecp (hide a)) (f64-vecp (hide \"abcdefgh\")) (str (hide a)) (len (hide a))\n" + "          (equal a b) (get m b) (f64->str (at a 1)) (f64->str (f64-vec-sum (put a 0 (f64 10)))) (f64->str (f64-vec-sum a)))))\n" + "(def fvt-send () !actors\n" + "  (let ((me (self)))\n" + "    (send me (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n" + "    (let ((m (recv))) (list (f64-vecp m) (stringp m) (f64->str (f64-vec-sum m))))))\n" + "(def fvt-gcl (v i acc) (if (>= i 3000) (f64->str (f64+ acc (f64-vec-sum v))) (fvt-gcl v (+ i 1) (f64+ acc (f64-vec-sum (f64-vec-scale v (f64 1)))))))\n" + "(def fvt-gc () (fvt-gcl (f64-vec-from-list (fvt-mk 0 5000 nil)) 0 (f64 0)))\n" + "(def fvt-fbl (v i n) (if (>= i n) v (fvt-fbl (f64-vec-set v (fxmod i 3) (f64 i)) (+ i 1) n)))\n" + "(def fvt-ar-churn (i acc) (if (>= i 4000) acc (fvt-ar-churn (+ i 1) (cons (f64-vec-from-list (fvt-mk 0 (+ 1 (fxmod i 37)) nil)) nil))))\n" + "(def fvt-arena () (let ((r (with-arena (let ((d (f64-vec-dot (f64-vec-from-list (fvt-mk 0 100 nil)) (f64-vec-from-list (fvt-mk 0 100 nil))))) (cons (f64->int d) (f64-vec-from-list (fvt-mk 0 3 nil))))))) (fvt-ar-churn 0 nil) (list (car r) (f64->int (f64-vec-sum (cdr r))) (len (cdr r)))))\n" + "(def fvt-arena2 () (let ((r (with-arena (put (map) 1 (f64-vec-add (f64-vec-from-list (fvt-mk 0 100 nil)) (f64-vec-from-list (fvt-mk 0 100 nil))))))) (fvt-ar-churn 0 nil) (list (f64->int (f64-vec-sum (get r 1))) (len (get r 1)))))\n" + "(def fvt-kc (ks acc) (if (null ks) (reverse acc) (fvt-kc (cdr ks) (cons (+ (* 100 (len (car ks))) (+ (* 10 (f64->int (f64-vec-ref (car ks) 0))) (if (> (len (car ks)) 1) (f64->int (f64-vec-ref (car ks) 1)) 0))) acc))))\n" + "(def fvt-el (x) (if (f64= x x) (f64->int x) 99))\n" + "(def fvt-code (k) (if (= (len k) 0) 0 (if (= (len k) 1) (+ 100 (fvt-el (f64-vec-ref k 0))) (+ 200 (+ (* 10 (fvt-el (f64-vec-ref k 0))) (fvt-el (f64-vec-ref k 1)))))))\n" + "(def fvt-kc2 (ks acc) (if (null ks) (reverse acc) (fvt-kc2 (cdr ks) (cons (fvt-code (car ks)) acc))))\n" + "(def fvt-keys2 () (let* ((nan (f64/ (f64 0) (f64 0))) (nz (f64* (f64 -1) (f64 0))) (m (put (put (put (put (put (put (put (put (map) (f64-vec-from-list nil) 1) (f64-vec-from-list (list (f64 0))) 2) (f64-vec-from-list (list nz)) 3) (f64-vec-from-list (list nan)) 4) (f64-vec-from-list (list (f64 1))) 5) (f64-vec-from-list (list (f64 1) (f64 3))) 6) (f64-vec-from-list (list (f64 1) (f64 1))) 7) (f64-vec-from-list (list (f64 1) (f64 2))) 8))) (fvt-kc2 (map-keys m) nil)))\n" + "(def fvt-keys () (let* ((a (f64-vec-from-list (list (f64 3) (f64 1)))) (b (f64-vec-from-list (list (f64 1) (f64 2)))) (c (f64-vec-from-list (list (f64 2)))) (d (f64-vec-from-list (list (f64 1) (f64 1)))) (m (put (put (put (put (map) a 1) b 2) c 3) d 4))) (fvt-kc (map-keys m) nil)))\n" + "(def fvt-fbip () (f64->str (f64-vec-sum (fvt-fbl (f64-vec-from-list (list 1 2 3)) 0 3000))))\n" + "(def fvt-arena-reg () (let ((r (with-arena (let ((t1 (cons 1 2)) (t2 (list 3 4 5)) (t3 (f64-vec-from-list (list 1 2 3)))) 42)))) (let ((u (u8-vec-make 16384 255))) (fvt-ar-churn 0 nil) (list r (len u) (u8-vec-ref u 0)))))\n" + "(def fvt-mk1 (i n acc) (if (>= i n) acc (fvt-mk1 (+ i 1) n (cons (f64 1) acc))))\n" + "(def fvt-par-body (n) (let* ((a (f64-vec-from-list (fvt-mk1 0 n nil))) (b (f64-vec-scale a (f64 2))) (c (f64-vec-add a b)) (d (f64-vec-mul b c)) (e (f64-vec-axpy (f64 3) a b)) (f (f64-vec-axpy (f64 2) a (f64-vec-scale a (f64 1))))) (list (len c) (f64->int (f64-vec-sum a)) (f64->int (f64-vec-sum b)) (f64->int (f64-vec-sum c)) (f64->int (f64-vec-sum d)) (f64->int (f64-vec-dot a b)) (f64->int (f64-vec-sum e)) (f64->int (f64-vec-sum f)))))\n" + "(def fvt-par20k () (fvt-par-body 20000))\n" + "(def fvt-par20k-ws () !actors (let* ((s (sym (cat \"fvt_dyn_\" (str 42)))) (r (fvt-par-body 20000)) (p (pmap (lambda (x) (+ x 1)) '(1 2 3)))) (list s r p)))\n")

# Compile and run all distinct-`f64-vec` checks (normal and GC64K) at -O1 or -O2.
# !caps: (!fs !net !exec)
def xat_f64v_one(dm, comp, td, o2):
    e, bp = xat_sec_compile(dm, comp, td, ("fvt2" if al_truthy(o2) else "fvt1"), xat_f64v_src(), o2)
    if (not (e is None)):
        return e
    else:
        r = al_or(xat_call_ok(bp, "fvt-all", "(nil t nil \"#<f64-vec:3>\" 3 t 7 \"2.0\" \"15.0\" \"6.0\")", "f64-vec distinct type: predicates/print/equal/hash/at/put"), lambda: al_or(xat_call_ok(bp, "fvt-send", "(t nil \"6.0\")", "f64-vec send/recv round trip"), lambda: al_or(xat_call_ok(bp, "fvt-fbip", "\"8994.0\"", "f64-vec FBIP set loop"), lambda: al_or(xat_cmd_call_ok(bp, "--gc-size", "65536", "fvt-arena", "(338350 6 3)", "f64-vec in with-arena GC64K (dot, escaping vec in pair)"), lambda: al_or(xat_cmd_call_ok(bp, "--gc-size", "65536", "fvt-arena2", "(10100 100)", "f64-vec in with-arena GC64K (add, escaping vec in map)"), lambda: al_or(xat_cmd_call_ok(bp, "--gc-size", "65536", "fvt-arena-reg", "(42 16384 255)", "with-arena dead callee-saved regs GC64K"), lambda: al_or(xat_call_ok(bp, "fvt-par20k", "(20000 20000 40000 60000 120000 40000 100000 60000)", "f64-vec 20k parallel AVX2+FBIP"), lambda: al_or(xat_cmd_call_ok(bp, "--gc-size", "65536", "fvt-par20k-ws", "(fvt_dyn_42 (20000 20000 40000 60000 120000 40000 100000 60000) (2 3 4))", "f64-vec 20k parallel AVX2 with weak sym + pmap GC64K"), lambda: al_or(xat_f64v_keys(bp), lambda: al_or(xat_call_ok(bp, "fvt-gc", "\"37520002500.0\"", "f64-vec GC torture O-tier"), lambda: xat_cmd_call_ok(bp, "--gc-size", "65536", "fvt-gc", "\"37520002500.0\"", "f64-vec GC64K")))))))))))
        xat_safe_unlink(bp)
        return r

# Verify `map-keys` over `f64-vec` keys (including empty, `-0.0`, `NaN`, and ties) is canonical across repeated runs.
# !caps: (!fs !exec)
def xat_f64v_keys(bp):
    exp = "(120 211 212 231)"
    exp2 = "(0 100 101 199 211 212 213)"
    return al_or(xat_call_ok(bp, "fvt-keys2", exp2, "f64-vec map-keys empty/-0.0/NaN/ties run 1"), lambda: al_or(xat_call_ok(bp, "fvt-keys2", exp2, "f64-vec map-keys empty/-0.0/NaN/ties run 2"), lambda: al_or(xat_call_ok(bp, "fvt-keys", exp, "f64-vec map-keys canonical order run 1"), lambda: al_or(xat_call_ok(bp, "fvt-keys", exp, "f64-vec map-keys canonical order run 2"), lambda: xat_call_ok(bp, "fvt-keys", exp, "f64-vec map-keys canonical order run 3")))))

# Run the distinct-`f64-vec` verification suite at both -O1 and -O2.
# !caps: (!fs !net !exec)
def xat_f64v_run(dm, comp, td):
    return al_or(xat_f64v_one(dm, comp, td, None), lambda: xat_f64v_one(dm, comp, td, True))

# Run all runtime numerics, long-`apply`, descriptive error-message, and distinct-`f64-vec` regressions.
# !caps: (!fs !net !exec)
def xat_rtfix_run(dm, comp, td):
    return al_or(xat_rtfix_dot(dm, comp, td), lambda: al_or(xat_rtfix_dot_sandbox(comp, td), lambda: al_or(xat_rtfix_apply(dm, comp, td), lambda: al_or(xat_rtfix_errs_one(dm, comp, td, None), lambda: al_or(xat_rtfix_errs_one(dm, comp, td, True), lambda: al_or(xat_rtfix_try(dm, comp, td), lambda: xat_f64v_run(dm, comp, td)))))))

# Master runner for Phase 9 security/correctness regressions (D1-D3, sink/trap/else parity, caps, arity, shadowing, rtfix).
# !caps: (!io !fs !net !exec !try)
def xat_sec_types_run(cfg, td):
    comp = cfg.get("compiler")
    dm = xat_dm_start(comp, td, "p9")
    tr = xa_try((lambda : al_or(xat_sec_d1_one(dm, comp, td, None), lambda: al_or(xat_sec_d1_one(dm, comp, td, True), lambda: al_or(xat_sec_d1_ok_one(dm, comp, td, None, "rc=0 out=(3 65 \"b\" \"c\" \"abc\" \"x\" \"bc\" \"foo\" \"nil\" \"abc\" q 42 t 2 121 \"c\" 4) err="), lambda: al_or(xat_sec_d1_ok_one(dm, comp, td, True, "rc=0 out=(3 65 \"b\" \"c\" \"abc\" \"x\" \"bc\" \"foo\" \"nil\" \"abc\" q 42 t 2 121 \"c\" 4) err="), lambda: al_or(xat_sec_d2_bad_loop(dm, comp, td, xat_sec_d2_unbound_cases(), xat_sec_d2_names(), 0), lambda: al_or(xat_sec_d2_ok_one(dm, comp, td, None), lambda: al_or(xat_sec_d2_ok_one(dm, comp, td, True), lambda: al_or(xat_sec_d2_sandbox(comp, td), lambda: al_or(xat_sec_d2_xao(cfg.get("linker"), comp, td), lambda: al_or(xat_sec_d3(dm, comp, td), lambda: al_or(xat_sec_par_extra(dm, comp, td), lambda: al_or(xat_sec_slice_user_fn(dm, comp, td), lambda: al_or(xat_sec_cap(cfg.get("cli"), comp, td), lambda: al_or(xat_sec_arity(dm, cfg, comp, td), lambda: al_or(xat_sec_shadow(dm, comp, td), lambda: xat_rtfix_run(dm, comp, td))))))))))))))))))
    xat_dm_stop(dm)
    if (vecp(tr) and al_eq(al_at(tr, 0), sym("ok"))):
        return al_at(tr, 1)
    else:
        return ("Phase9 exception: " + str(al_at(tr, 1)))

# Return the Phase 10A performance fixture testing `f64`-struct/XMM TCO, `i64-vec`/`f64-vec`, HAMT, tokenization, and swap-TCO register reclaim.
def xat_p10_perf_src():
    return string_join(["(struct p10v3 (x f64) (y f64) (z f64))", "(def- p10-dot-loop ((n i64) (a p10v3) (b p10v3) (acc f64)) -> f64", "  (if (fx<= n 0)", "    acc", "    (p10-dot-loop (fx- n 1) a b", "      (f64+ acc", "        (f64+ (f64* (p10v3-x a) (p10v3-x b))", "              (f64+ (f64* (p10v3-y a) (p10v3-y b))", "                    (f64* (p10v3-z a) (p10v3-z b))))))))", "(def- p10-xmm4-loop ((n i64) (x f64) (y f64) (z f64) (acc f64)) -> f64", "  (if (fx<= n 0)", "    acc", "    (p10-xmm4-loop (fx- n 1) x y z (f64+ acc (f64+ x (f64+ y z))))))", "(def- p10-scan-tok ((s str) (i i64) (n i64)) -> i64", "  (if (fx>= i n)", "    i", "    (if (fx= (char-code-at s i) 32)", "      i", "      (p10-scan-tok s (fx+ i 1) n))))", "(def- br-tokenize-loop (s i n acc)", "  (if (fx>= i n)", "    (reverse acc)", "    (if (fx= (char-code-at s i) 32)", "      (br-tokenize-loop s (fx+ i 1) n acc)", "      (let* ((j (p10-scan-tok s i n))", "             (tok (sub s i j)))", "        (br-tokenize-loop s j n (cons tok acc))))))", "(def- p10-swap-tco (a b c n acc)", "  (if (fx<= n 0)", "    (list a b c acc)", "    (let* ((x (+ a 1))", "           (y (+ b 2)))", "      (p10-swap-tco y x c (- n 1) (+ acc x y)))))", "(def p10-run-all ()", "  (let* (((va p10v3) (make-p10v3 (f64 1) (f64 2) (f64 3)))", "         ((vb p10v3) (make-p10v3 (f64 4) (f64 5) (f64 6)))", "         ((va2 p10v3) (put va 1 (f64 9)))", "         ((vz1 p10v3) (make-p10v3 (f64 0) (f64 2) (f64 3)))", "         ((vz2 p10v3) (make-p10v3 (f64* (f64 0) (f64 -1)) (f64 2) (f64 3)))", "         ((iv0 i64-vec) (i64-vec-make 4 10))", "         ((iv1 i64-vec) (i64-vec-from-list '(1 2 3 4)))", "         ((iv2 i64-vec) (i64-vec-set iv0 1 25))", "         ((iv3 i64-vec) (put iv1 2 99))", "         ((fv1 f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         ((fv2 f64-vec) (f64-vec-from-list (list (f64 10) (f64 20) (f64 30) (f64 40))))", "         ((fv-add f64-vec) (f64-vec-add fv1 fv2))", "         ((fv-mul f64-vec) (f64-vec-mul fv1 fv2))", "         ((fv-sc f64-vec) (f64-vec-scale fv1 (f64 3)))", "         ((m0 map) (map))", "         ((m1 map) (map 'a 10 'b 20))", "         (ts \"  alpha   beta gamma  delta \"))", "    (list", "      (list (vecp va) (len va) (at va 0) (int (at va 1)) (int (at va 2)) (int (at va 3))", "            (vecp va2) (int (p10v3-x va2)) (int (p10v3-y va2))", "            (equal va (make-p10v3 (f64 1) (f64 2) (f64 3)))", "            (equal va va2) (equal vz1 vz2)", "            (format-sexp va) (int (p10v3-x va)) (int (p10v3-y va)) (int (p10v3-z va)))", "      (f64->int (p10-dot-loop 5000 va vb (f64 0)))", "      (f64->int (p10-xmm4-loop 5000 (f64 1) (f64 2) (f64 3) (f64 0)))", "      (list (i64-vecp iv0) (i64-vecp '(1 2)) (i64-vec-len iv0)", "            (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)", "            (i64-vec-sum iv1) (i64-vec-sum iv2)", "            (len iv1) (at iv1 2) (i64-vec-ref iv3 2)", "            (equal iv1 (i64-vec-from-list '(1 2 3 4))) (equal iv1 iv3)", "            (format-sexp iv1))", "      (list (f64->int (f64-vec-sum fv-add))", "            (f64->int (f64-vec-sum fv-mul))", "            (f64->int (f64-vec-sum fv-sc))", "            (f64->int (f64-vec-sum fv1)))", "      (list (len m0) (has m0 'a) (get m0 'a)", "            (len m1) (has m1 'a) (get m1 'a) (get m1 'b) (has m1 'c) (get m1 'c))", "      (br-tokenize-loop ts 0 (len ts) nil)", "      (p10-swap-tco 1 2 10 5 0))))"], "\n")

# Phase 10A: compile and verify performance/TCO-reclaim fixture across -O1, -O2, GC64K, static `ldd`, and `objdump`.
# !caps: (!io !fs !exec)
def xat_run_p10a(comp, td):
    lp = xat_path_join(td, "p10_perf.aln")
    bp1 = xat_path_join(td, "p10_o1_elf")
    bp2 = xat_path_join(td, "p10_o2_elf")
    exp_out = "((t 4 __struct_p10v3 1 2 3 t 9 2 t nil t \"#(__struct_p10v3 1.0 2.0 3.0)\" 1 2 3) 160000 30000 (t nil 4 25 10 4 10 55 4 3 99 t nil \"#<i64-vec:4>\") (110 300 30 10) (0 nil nil 2 t 10 20 nil nil) (\"alpha\" \"beta\" \"gamma\" \"delta\") (10 8 10 60))"
    write_file(lp, xat_p10_perf_src())
    ce = xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase10A -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase10A -O2")])
    if (not (ce is None)):
        return (ce, 0)
    else:
        e_bin = xat_first_err([xat_check_ldd_static(bp1, "Phase10A -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase10A -O1 ELF64"), xat_check_ldd_static(bp2, "Phase10A -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase10A -O2 ELF64")])
        if (not (e_bin is None)):
            return (e_bin, 0)
        else:
            ok1, out1, err1 = xat_exec_check([bp1, "--call", "p10-run-all"], "", "Phase10A -O1 run")
            if (ok1 is None):
                return (out1, 0)
            else:
                ok2, out2, err2 = xat_exec_check([bp2, "--call", "p10-run-all"], "", "Phase10A -O2 run")
                if (ok2 is None):
                    return (out2, 0)
                else:
                    s1 = xat_trim(out1)
                    s2 = xat_trim(out2)
                    if (not al_equal(s1, exp_out)):
                        return (("Phase10A -O1 expected mismatch:\n  GOT=" + s1 + "\n  EXP=" + exp_out), 0)
                    elif (not al_equal(s1, s2)):
                        return (("Phase10A -O1 vs -O2 parity mismatch:\n  O1=" + s1 + "\n  O2=" + s2), 0)
                    else:
                        ok1g, out1g, err1g = xat_exec_check([bp1, "--gc-size", "65536", "--call", "p10-run-all"], "", "Phase10A -O1 GC64K")
                        if ((ok1g is None) or (not al_equal(xat_trim(out1g), s1))):
                            return (("Phase10A -O1 GC64K mismatch: " + out1g), 0)
                        else:
                            ok2g, out2g, err2g = xat_exec_check([bp2, "--gc-size", "65536", "--gc-stats", "--call", "p10-run-all"], "", "Phase10A -O2 GC64K")
                            if ((ok2g is None) or (not al_equal(xat_trim(out2g), s1))):
                                return (("Phase10A -O2 GC64K mismatch: " + out2g), 0)
                            else:
                                return (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))

# Assert a subprocess exits non-zero and its combined stdout+stderr contains all required tokens.
# !caps: !exec
def xat_expect_fail_tokens(argv, toks, label):
    res = sys_exec(argv, "")
    rc = head(res)
    comb = (head(tail(res)) + nth(2, res))
    if al_num_eq(rc, 0):
        return (label + " expected non-zero rc, got 0 (out=" + xat_trunc(comb, 180) + ")")
    else:
        miss = xat_check_all_tokens(comb, toks)
        if (miss is None):
            return None
        else:
            return (label + " " + miss + " in: " + xat_trunc(comb, 200))

# Assert a subprocess exits non-zero and its stdout specifically contains all required tokens (for `--json` errors).
# !caps: !exec
def xat_expect_fail_stdout_tokens(argv, toks, label):
    res = sys_exec(argv, "")
    rc = head(res)
    out = head(tail(res))
    err = nth(2, res)
    if al_num_eq(rc, 0):
        return (label + " expected non-zero rc, got 0 (out=" + xat_trunc(out, 180) + ")")
    else:
        miss = xat_check_all_tokens(out, toks)
        if (miss is None):
            return None
        else:
            return (label + " " + miss + " in stdout: " + xat_trunc(out, 200) + " stderr: " + xat_trunc(err, 120))

# Assert a subprocess exits 0 and its stdout contains all required tokens.
# !caps: !exec
def xat_expect_ok_tokens(argv, toks, label):
    ok, out, err = xat_exec_check(argv, "", label)
    if (ok is None):
        return out
    else:
        miss = xat_check_all_tokens(out, toks)
        if (miss is None):
            return None
        else:
            return (label + " " + miss + " in stdout: " + xat_trunc(out, 200))

# Assert a subprocess exits 0 and its trimmed stdout matches an exact expected string.
# !caps: !exec
def xat_expect_ok_exact(argv, exp, label):
    ok, out, err = xat_exec_check(argv, "", label)
    if (ok is None):
        return out
    else:
        got = xat_trim(out)
        if al_equal(got, exp):
            return None
        else:
            return (label + " mismatch got=" + xat_trunc(got, 160) + " exp=" + exp)

# Phase 10B: verify `requires`/`ensures` contracts are stripped at `-O2` and enforced under `--check-contracts` (even if user shadows `error`).
# !caps: (!fs !exec)
def xat_run_p10b(cli_bin, comp, td):
    lp = xat_path_join(td, "p10_contracts.aln")
    b_o2 = xat_path_join(td, "p10_con_o2")
    b_chk = xat_path_join(td, "p10_con_chk")
    src = string_join(["(def error (message) -1)", "(def clamp (x lo hi)", "  (requires (<= lo hi))", "  (ensures (and (>= result lo) (<= result hi)))", "  (if (< x lo) lo (if (> x hi) hi x)))", "(def bad-ens (x)", "  (ensures (> result 100))", "  (+ x 1))"], "\n")
    write_file(lp, src)
    return xat_first_err([(lambda ok1, out1, err1: (None if al_truthy(ok1) else out1))(*(xat_exec_check([cli_bin, "--compiler", comp, "--file", lp, "-O2", "--bin", b_o2], "", "Phase10B build -O2"))), xat_expect_ok_exact([b_o2, "--call", "clamp", "--args", "(5 1 10)"], "5", "Phase10B -O2 valid clamp"), xat_expect_ok_exact([b_o2, "--call", "clamp", "--args", "(5 10 1)"], "10", "Phase10B -O2 stripped requires"), (lambda ok2, out2, err2: (None if al_truthy(ok2) else out2))(*(xat_exec_check([cli_bin, "--compiler", comp, "--file", lp, "--check-contracts", "--bin", b_chk], "", "Phase10B build --check-contracts"))), xat_expect_ok_exact([b_chk, "--call", "clamp", "--args", "(5 1 10)"], "5", "Phase10B chk valid clamp"), xat_expect_fail_tokens([b_chk, "--call", "clamp", "--args", "(5 10 1)"], ["Contract violation: requires in clamp"], "Phase10B chk requires"), xat_expect_fail_tokens([b_chk, "--call", "bad-ens", "--args", "(5)"], ["Contract violation: ensures in bad-ens"], "Phase10B chk ensures")])

# Phase 10C: verify static `--caps` enforcement (`none`, `io`, `fs-ro`, `fs`, `exec`) on the CLI.
# !caps: (!fs !exec)
def xat_run_p10c(cli_bin, comp, td):
    p_pure = xat_path_join(td, "p10_pure.aln")
    p_fsro = xat_path_join(td, "p10_cap_fsro.aln")
    p_io = xat_path_join(td, "p10_cap_io.aln")
    p_exec = xat_path_join(td, "p10_cap_exec.aln")
    out_b = xat_path_join(td, "p10_cap_out")
    write_file(p_pure, "(def p10-pure-ans () 42)\n")
    write_file(p_fsro, "(def p10-read-cfg (p) !fs-ro (read-file p))\n")
    write_file(p_io, "(def p10-say-hi () !io (print \"hi\"))\n")
    write_file(p_exec, "(def p10-run-cmd () !exec (sys-exec (list \"true\") \"\"))\n")
    return xat_first_err([xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", p_pure, "--caps", "none", "--bin", out_b], None, "Phase10C pure --caps none"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", p_fsro, "--caps", "none", "--bin", out_b], ["Capability error", "fs-ro"], "Phase10C fs-ro rejected by none"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", p_fsro, "--caps", "io", "--bin", out_b], ["Capability error", "fs-ro"], "Phase10C fs-ro rejected by io"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", p_fsro, "--caps", "fs-ro", "--bin", out_b], None, "Phase10C fs-ro accepted by fs-ro"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", p_fsro, "--caps", "fs", "--bin", out_b], None, "Phase10C fs-ro accepted by fs"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", p_io, "--caps", "none", "--bin", out_b], ["Capability error", "io"], "Phase10C io rejected by none"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", p_io, "--caps", "io", "--bin", out_b], None, "Phase10C io accepted by io"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", p_exec, "--caps", "io,fs", "--bin", out_b], ["Capability error", "exec"], "Phase10C exec rejected by io,fs")])

# Phase 10D: verify W^X `xa-jit-sandbox` return values, fuel/memory limits, capability denial, error handling, and recovery under GC64K.
# !caps: (!fs !exec)
def xat_run_p10d(comp, td):
    lp = xat_path_join(td, "p10_sb.aln")
    exp_sb = "(#(ok 42) #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox memory limit exceeded\") #(err \"Capability error in bad: requires !fs-ro (functions are pure by default; annotate !fs-ro if intended)\") #(err \"boom-msg\") #(ok 42))"
    src = string_join(["(def p10-run-sb () !jit", "  (list", "    (xa-jit-sandbox '((def sb-ok (x) (+ x 2))) \"sb-ok\" '(40) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def sb-inf (n) (sb-inf (+ n 1)))) \"sb-inf\" '(0) \"none\" 1048576 200)", "    (xa-jit-sandbox '((def sb-oom (n acc) (if (<= n 0) acc (sb-oom (- n 1) (cons n acc))))) \"sb-oom\" '(500 nil) \"none\" 4096 100000)", "    (xa-jit-sandbox '((def bad (p) (read-file p))) \"bad\" '(\"/etc/hosts\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def sb-boom () (error \"boom-msg\"))) \"sb-boom\" nil \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def sb-ok2 (x) (* x 6))) \"sb-ok2\" '(7) \"none\" 1048576 100000)))"], "\n")
    write_file(lp, src)
    return xat_first_err([xat_cmd_call_ok(comp, "--jit-aln", lp, "p10-run-sb", exp_sb, "Phase10D sandbox JIT"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "p10-run-sb"], exp_sb, "Phase10D sandbox JIT GC64K")])

# Phase 10E daemon check: start the warm compile daemon, build with `--fast --json`, run the binary, and stop the daemon.
# !caps: (!fs !exec)
def xat_run_p10e_daemon(cli_bin, comp, p_pure, td):
    ddir = xat_path_join(td, "daemon")
    fast_elf = xat_path_join(td, "p10_fast_elf")
    _mk = sys_mkdir(ddir)
    e_start = xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "Phase10E daemon-start")
    if (not (e_start is None)):
        return e_start
    else:
        e_fast = xat_first_err([xat_expect_ok_tokens([cli_bin, "--fast", "--daemon-dir", ddir, "--file", p_pure, "--bin", fast_elf, "--json"], ["\"ok\":true", "\"backend\":\"daemon\""], "Phase10E --fast"), xat_call_ok(fast_elf, "p10-pure-ans", "42", "Phase10E fast elf run")])
        e_stop = xat_expect_ok_tokens([cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "Phase10E daemon-stop")
        if (not (e_fast is None)):
            return e_fast
        else:
            return e_stop

# Verify warm daemon resolves relative paths per client CWD, rejects aliased outputs, preserves binaries on failed builds, and detects compiler replacement.
# !caps: !exec
def xat_check_daemon_client_isolation(cli, comp, td):
    script = string_join(["set -eu", "cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"", "root=$PWD/daemon-isolation; mkdir -p \"$root/a\" \"$root/b\"", "cp -- \"$comp\" \"$root/compiler\"", "export PATH=/usr/bin:/bin", "trap '\"$cli\" --daemon-stop --daemon-dir \"$root/daemon\" >/dev/null 2>&1 || true' EXIT", "printf '%s\\n' '(def answer () 11)' > \"$root/a/input.aln\"", "printf '%s\\n' '(def answer () 22)' > \"$root/b/input.aln\"", "(cd \"$root/a\" && \"$cli\" --compiler \"$root/compiler\" --daemon-start --daemon-dir \"$root/daemon\")", "cd \"$root/b\"", "build() { \"$cli\" --compiler \"$root/compiler\" --daemon-dir \"$root/daemon\" --json \"$@\"; }", "build --file input.aln --bin direct --fast > fast.json", "grep -F '\"backend\":\"daemon\"' fast.json", "[ \"$(./direct --call answer)\" = 22 ]", "printf '%s\\n' input.aln > ../manifest", "build --aln-manifest ../manifest --bin warm --fast > fast.json", "grep -F '\"backend\":\"daemon\"' fast.json", "build --aln-manifest ../manifest --bin cold", "[ \"$(./warm --call answer)\" = \"$(./cold --call answer)\" ]", "cp -- warm original", "ln -- input.aln alias", "if build --file input.aln --bin alias; then exit 1; fi", "grep -Fx '(def answer () 22)' input.aln", "printf '%s\\n' '(def incomplete (' > input.aln", "if build --file input.aln --bin warm; then exit 1; fi", "cmp -- original warm", "if build --file input.aln --bin warm --fast; then exit 1; fi", "cmp -- original warm", "printf '%s\\n' '(def answer () 33)' > input.aln", "cp -- \"$comp\" ../replacement; mv -T -- ../replacement ../compiler", "if build --daemon-start; then exit 1; fi", "build --file input.aln --bin warm --fast > fast.json", "grep -F '\"backend\":\"elf\"' fast.json", "[ \"$(./warm --call answer)\" = 33 ]"], "\n")
    res = sys_exec(["/bin/sh", "-c", script, "_", cli, comp, td], "")
    if al_num_eq(head(res), 0):
        return None
    else:
        return ("daemon client isolation: " + head(tail(res)) + nth(2, res))

# Verify daemon CLI clients time out cleanly against a stalled peer socket without deleting the socket.
# !caps: (!fs !exec)
def xat_check_daemon_client_deadline(cli, comp, td):
    source = xat_path_join(td, "daemon-delayed-peer.aln")
    peer = xat_path_join(td, "daemon-delayed-peer")
    script = string_join(["set -eu", "mkdir -m 700 -- \"$3\"", "\"$2\" --call delayed --arg \"$3/alien.sock\" >/dev/null 2>&1 & peer=$!", "trap 'kill \"$peer\" 2>/dev/null || true; wait \"$peer\" 2>/dev/null || true' EXIT", "i=0; until [ -S \"$3/alien.sock\" ]; do [ \"$i\" -lt 100 ]; i=$((i+1)); sleep 0.02; done", "/usr/bin/timeout 3s \"$1\" --daemon-status --daemon-dir \"$3\" --json > \"$3/reply\"", "grep -F '\"running\":false' \"$3/reply\"", "rc=0; /usr/bin/timeout 3s \"$1\" --daemon-stop --daemon-dir \"$3\" --json > \"$3/reply\" || rc=$?", "[ \"$rc\" = 1 ]", "grep -F 'RPC deadline' \"$3/reply\"", "[ -S \"$3/alien.sock\" ]"], "\n")
    write_file(source, ("(def delayed (path) (!net !exec)\n" + "  (let* ((listener (unix-listen path))\n" + "         (first (unix-accept listener))\n" + "         (_ping (unix-read-line-bounded first 128 2000))\n" + "         (second (unix-accept listener))\n" + "         (_quit (unix-read-line-bounded second 128 2000)))\n" + "    (sys-exec (list \"/bin/sleep\" \"4\") \"\")\n" + "    (unix-close second) (unix-close first) (unix-close listener)))\n"))
    return al_or(xat_compile_elf(comp, "xa-compile-to-elf-packed", source, peer, "daemon client deadline fixture"), lambda: (lambda res: (None if al_num_eq(head(res), 0) else ("daemon client deadline: " + head(tail(res)) + nth(2, res))))(sys_exec(["/bin/sh", "-c", script, "_", cli, peer, xat_path_join(td, "daemon-delayed")], "")))

# Verify atomic CLI build artifact publication rejects input-aliasing outputs, preserves prior binaries on GAS failure, and creates nested output dirs.
# !caps: (!io !fs-ro !fs-rw !exec)
def xat_check_build_publication(cli, comp, td):
    script = string_join(["set -eu", "cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"", "mkdir -m 700 build-publication; cd build-publication", "if [ ! -x /usr/bin/as ] && [ -n \"${HOME:-}\" ] && [ -f \"${HOME}/.local/bin/as\" ] && [ -x \"${HOME}/.local/bin/as\" ]; then export PATH=\"/usr/bin:/bin:${HOME}/.local/bin\"; else export PATH=/usr/bin:/bin; fi", "cp -- \"$comp\" compiler", "printf '%s\\n' '(def answer () 42)' > input.aln", "printf '%s\\n' input.aln > manifest", "printf '%s\\n' '(module helper (export value) (def value () 42))' > helper.aln", "printf '%s\\n' '(import helper)' '(def answer () (value))' > importer.aln", "build() { \"$cli\" --compiler ./compiler --json \"$@\"; }", "reject() { if build \"$@\" > reply; then exit 1; fi; grep -F alias reply; }", "reject --file input.aln --bin compiler", "reject --backend gas --file input.aln --out-s compiler", "reject --backend gas --file input.aln --out-s input.aln", "reject --backend gas --aln-manifest manifest --out-s manifest", "reject --backend gas --aln-manifest manifest --out-s input.aln", "reject --backend gas --file importer.aln --out-s helper.aln", "reject --backend gas --file input.aln --out-s result --bin ./result", "[ ! -e result ]; cmp -- \"$comp\" compiler", "if [ \"$HAVE_GAS\" = 1 ]; then", "build --backend gas --file input.aln --out-s program.s --bin result", "[ \"$(./result --call answer)\" = 42 ]; test -s program.s", "cp -- program.s original.s; cp -- result original", "printf '%s\\n' '(def answer () 43)' > input.aln", "printf '%s\\n' '#!/bin/sh' 'while [ \"$1\" != --out ]; do shift; done' 'printf \"invalid-alien-fixture-opcode\\\\n\" > \"$2\"' > broken-compiler", "chmod +x broken-compiler", "if build --compiler ./broken-compiler --backend gas --file input.aln --out-s program.s --bin result; then exit 1; fi", "cmp -- original.s program.s; cmp -- original result", "else printf '%s\\n' '(def answer () 43)' > input.aln; echo '[SKIP] build publication GAS backend (--backend gas --bin): as/ld not found' >&2; fi", "build --file input.aln --xao-cache cache --bin new/nested/app", "[ \"$(new/nested/app --call answer)\" = 43 ]"], "\n")
    gas_on = xat_gas_available()
    res = sys_exec(["/usr/bin/env", ("HAVE_GAS=" + ("1" if al_truthy(gas_on) else "0")), "/bin/sh", "-c", script, "_", cli, comp, td], "")
    if (not al_truthy(gas_on)):
        xat_skip("as/ld", "build publication GAS backend (--backend gas --bin)", td)
    if al_num_eq(head(res), 0):
        return None
    else:
        return ("build artifact publication: " + head(tail(res)) + nth(2, res))

# Phase 10E: verify `--json` diagnostics, `--setup-git-diff --dry-run`, removal of legacy `--*-lisp*` flags, daemon lifecycle, and build publication.
# !caps: (!io !fs !exec)
def xat_run_p10e(cli_bin, comp, td):
    p_pure = xat_path_join(td, "p10_pure.aln")
    p_fsro = xat_path_join(td, "p10_cap_fsro.aln")
    p_terr = xat_path_join(td, "p10_type_err.aln")
    out_b = xat_path_join(td, "p10_json_elf")
    write_file(p_terr, "(defun p10-te ((n i64)) -> i64 n)\n(defun xa-cli-main () (p10-te \"bad\"))\n")
    return xat_first_err([xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", p_pure, "--bin", out_b, "--json"], ["\"ok\":true", "\"stage\":\"compile\""], "Phase10E --json compile"), xat_expect_fail_stdout_tokens([cli_bin, "--compiler", comp, "--file", p_terr, "--json"], ["\"ok\":false", "\"kind\":\"type_error\""], "Phase10E --json type_error"), xat_expect_fail_stdout_tokens([cli_bin, "--compiler", comp, "--file", p_fsro, "--caps", "none", "--json"], ["\"ok\":false", "\"kind\":\"capability_error\""], "Phase10E --json capability_error"), xat_expect_ok_tokens([cli_bin, "--setup-git-diff", "py", "--dry-run", "--json"], ["\"ok\":true", "diff.alien.textconv", "\"attr\":\"*.aln diff=alien\""], "Phase10E --setup-git-diff --dry-run --json"), xat_expect_fail_tokens([cli_bin, "--lisp-file-arg", p_pure], ["unknown argument"], "Phase10E CLI rejects removed --lisp-file-arg"), xat_expect_fail_tokens([cli_bin, "--lisp-manifest", p_pure], ["unknown argument"], "Phase10E CLI rejects removed --lisp-manifest"), xat_expect_fail_tokens([cli_bin, "--jit-lisp", p_pure], ["unknown argument"], "Phase10E CLI rejects removed --jit-lisp"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--lisp-file-arg", p_pure], ["unknown option"], "Phase10E runtime rejects removed --lisp-file-arg"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--lisp-manifest", p_pure], ["unknown option"], "Phase10E runtime rejects removed --lisp-manifest"), xat_expect_fail_tokens([comp, "--jit-lisp", p_pure], ["unknown option"], "Phase10E runtime rejects removed --jit-lisp"), xat_run_p10e_daemon(cli_bin, comp, p_pure, td), xat_check_daemon_client_isolation(cli_bin, comp, td), xat_check_daemon_client_deadline(cli_bin, comp, td), xat_check_build_publication(cli_bin, comp, td)])

# Verify compiler safety binary outputs for lexical shadowing, conditional `bind`, nested slice bounds, string bounds, and fixnum traps.
# !caps: !exec
def xat_check_compiler_safety_output(bin, extra):
    return xat_first_err([xat_expect_ok_exact(append([bin, "--call", "safe-calls"], extra), "(11 12 13 (15 nil) 17 19)", "compiler lexical binding parity"), xat_expect_ok_exact(append([bin, "--call", "safe-values"], extra), "((nil nil) (1 2) (nil nil) (5 6))", "conditional bind result counts"), xat_expect_ok_exact(append([bin, "--call", "safe-slices"], extra), "(\"cd\" \"cd\" cd t 32)", "nested slice parity"), xat_expect_fail_tokens(append([bin, "--call", "nested-slice", "--args", "(5)"], extra), ["out of bounds"], "nested slice uses view bounds"), xat_expect_ok_exact(append([bin, "--call", "safe-strings", "--args", "(\"abc\" -1)"], extra), "(\"c\" \"c\" 99 3)", "compiler string access parity"), xat_expect_fail_tokens(append([bin, "--call", "safe-strings", "--args", "(\"abc\" 3)"], extra), ["out of bounds"], "native string bounds check"), xat_expect_fail_tokens(append([bin, "--call", "fixed-operand", "--args", "(\"abc\")"], extra), ["Expected integer"], "native fixnum operand check")])

# Compile and run the compiler lexical-binding, slice-view, and native bounds/fixnum safety suite across -O1/-O2/GC64K.
# !caps: (!fs !exec)
def xat_run_compiler_safety(comp, td):
    input = xat_path_join(td, "compiler-safety.aln")
    bin1 = xat_path_join(td, "compiler-safety-o1")
    bin2 = xat_path_join(td, "compiler-safety-o2")
    src = string_join(["(def not (x) (if (eq x 'sentinel) t (if x nil t)))", "(def pair-values (x) (values x x))", "(def module-predicate () (if (not 'sentinel) 11 0))", "(def local-predicate () (let ((not (lambda (x) t))) (if (not t) 12 0)))", "(def scalar-call () (let ((cons (lambda (x y) (list y x)))) (car (cons 0 13))))", "(def bound-producer () (let ((pair-values (lambda (x) x))) (bind (a b) (pair-values 15) (list a b))))", "(def matching (__xm_1) (match 0 (0 __xm_1) (_ nil)))", "(def alias-call (target) (let ((alias target)) (alias)))", "(def safe-calls () (list (module-predicate) (local-predicate) (scalar-call) (bound-producer) (matching 17) (alias-call (lambda () 19))))", "(def safe-strings (s i) (list (string-ref s i) (funcall string-ref s i) (char-code (string-ref s i)) (string-length s)))", "(def conditional-values (else) (cond (else (values 1 2))))", "(def case-values (key) (case key (1 (values 3 4)) (otherwise (values 5 6))))", "(def safe-values ()", "  (list (bind (a b) (conditional-values nil) (list a b))", "        (bind (a b) (conditional-values t) (list a b))", "        (bind (a b) (case-values 0) (list a b))", "        (bind (a b) (case-values 'otherwise) (list a b))))", "(def nested-slice (end) (slice-to-string (slice (slice \"abcdef\" 1 5) 1 end)))", "(def safe-slices ()", "  (let* ((outer (slice \"abcdef\" 1 5)) (inner (slice outer 1 3)))", "    (list (slice-to-string inner) (str inner) (sym inner) (slice-eq inner \"cd\")", "          (get (map (slice \"xxcdxx\" 2 4) 32) inner))))", "(def fixed-operand (x) (fx+ x 0))"], "\n")
    write_file(input, src)
    return al_or(xat_compile_elf(comp, "xa-compile-to-elf-packed", input, bin1, "compiler safety -O1"), lambda: al_or(xat_compile_elf(comp, "xa-compile-to-elf-o2", input, bin2, "compiler safety -O2"), lambda: al_or(xat_check_compiler_safety_output(bin1, None), lambda: al_or(xat_check_compiler_safety_output(bin2, None), lambda: al_or(xat_check_compiler_safety_output(bin1, ["--gc-size", "65536"]), lambda: xat_check_compiler_safety_output(bin2, ["--gc-size", "65536"]))))))

# Return fixture testing captured slices outliving actor exit, `mmap-file` truncation snapshots, Unix socket ownership/generations, and BigInt multiply fuel.
def xat_native_runtime_safety_src():
    return string_join(["(def captured-worker (parent) !actors", "  (let* ((owned (cat \"pref\" \"ix-abc\"))", "         (view (slice owned (- (len owned) 3) (len owned)))", "         (through-vector (vec (lambda () (slice-to-string view))))", "         (child (spawn (lambda ()", "                          (progn (recv)", "                                 (send parent", "                                   (list (slice-to-string view)", "                                         (funcall (at through-vector 0))))))", "                       nil)))", "    (send parent child)", "    (recv)))", "", "(def actor-lifetime () !actors", "  (let* ((parent (self))", "         (origin (spawn captured-worker (list parent)))", "         (_watch (monitor origin))", "         (child (recv))", "         (_release (send origin 'done))", "         (exit-note (recv)))", "    (if (eq (car exit-note) 'down)", "      (progn (send child 'read) (cdr (recv-timeout 2000)))", "      nil)))", "", "(def file-snapshot (path) !fs", "  (write-file path \"snapshot\")", "  (let ((previous (mmap-file path)))", "    (write-file path \"\")", "    (let ((result (list previous (len (mmap-file path)))))", "      (sys-unlink path)", "      result)))", "", "(def sockets (path) (!net !fs)", "  (let* ((first (unix-listen path))", "         (mode (fxand (nth 2 (sys-stat path)) 511))", "         (occupied (unix-listen path))", "         (client (unix-connect path))", "         (server (unix-accept first))", "         (sent (unix-write-bounded client (cat \"hello\" (bytes-byte 10) \"partial\") 1000))", "         (payload (unix-read-line-bounded server 5 1000))", "         (_closed-client (unix-close client))", "         (partial (unix-read-line-bounded server 8 1000))", "         (_closed-server (unix-close server))", "         (closed (unix-close first))", "         (stale-path (unix-listen path))", "         (_unlinked (sys-unlink path))", "         (second (unix-listen path))", "         (stale-handle (unix-close first)))", "    (unix-close second)", "    (sys-unlink path)", "    (list mode occupied closed stale-path (not (eq first second)) stale-handle sent payload partial)))", "", "(def product-fuel () !jit", "  (let ((forms '((def multiply (a b) (* a b))))", "        (args '(18446744073709551617 18446744073709551617)))", "    (list", "      (at (xa-jit-sandbox forms \"multiply\" args \"none\" 1048576 3) 0)", "      (at (xa-jit-sandbox forms \"multiply\" args \"none\" 1048576 100) 0))))"], "\n")

# Run the native runtime safety checks under 64KB GC for actor slice lifetimes, file snapshots, and Unix sockets.
# !caps: !exec
def xat_check_native_runtime_safety(bin, scratch):
    flags = [bin, "--gc-size", "65536", "--call"]
    return xat_first_err([xat_expect_ok_exact(append(flags, ["actor-lifetime"]), "(\"abc\" \"abc\")", "captured actor slices survive parent exit"), xat_expect_ok_exact(append(flags, ["file-snapshot", "--arg", xat_path_join(scratch, "snapshot.txt")]), "(\"snapshot\" 0)", "file snapshots survive truncation"), xat_expect_ok_exact(append(flags, ["sockets", "--arg", xat_path_join(scratch, "native.sock")]), "(384 nil t nil t nil t \"hello\" nil)", "Unix listener ownership, handle generations and bounded framing")])

# Compile and verify native runtime safety at -O1/-O2 plus sandbox BigInt multiply fuel metering.
# !caps: (!fs !exec)
def xat_run_native_runtime_safety(comp, td):
    input = xat_path_join(td, "native-runtime-safety.aln")
    bin1 = xat_path_join(td, "native-runtime-safety-o1")
    bin2 = xat_path_join(td, "native-runtime-safety-o2")
    write_file(input, xat_native_runtime_safety_src())
    return al_or(xat_compile_elf(comp, "xa-compile-to-elf-packed", input, bin1, "native runtime safety -O1"), lambda: al_or(xat_compile_elf(comp, "xa-compile-to-elf-o2", input, bin2, "native runtime safety -O2"), lambda: al_or(xat_check_native_runtime_safety(bin1, td), lambda: al_or(xat_check_native_runtime_safety(bin2, td), lambda: xat_cmd_call_ok(comp, "--jit-aln", input, "product-fuel", "(err ok)", "sandbox BigInt multiply charges fuel")))))

# Phase 10: run Proposals 1-5 (10A perf/TCO, 10B contracts + compiler/runtime safety, 10C caps, 10D W^X sandbox, 10E agent DX/daemon).
# !caps: (!io !fs !exec)
def xat_run_phase10(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    if (al_equal(cli_bin, "") or (xat_stat_exists(cli_bin) is None)):
        return ("Phase10 missing alien CLI binary: " + cli_bin)
    else:
        e10a, gc_n = xat_run_p10a(comp, td)
        if (not (e10a is None)):
            return e10a
        else:
            e10b = al_or(xat_run_p10b(cli_bin, comp, td), lambda: al_or(xat_run_compiler_safety(comp, td), lambda: xat_run_native_runtime_safety(comp, td)))
            if (not (e10b is None)):
                return e10b
            else:
                e10c = xat_run_p10c(cli_bin, comp, td)
                if (not (e10c is None)):
                    return e10c
                else:
                    e10d = xat_run_p10d(comp, td)
                    if (not (e10d is None)):
                        return e10d
                    else:
                        e10e = xat_run_p10e(cli_bin, comp, td)
                        if (not (e10e is None)):
                            return e10e
                        else:
                            ms = xat_ms_since(t0)
                            print(("  [PASS] Phase 10 (" + str(ms) + " ms): " + "f64-struct+xmm-TCO + i64/f64-vec + HAMT + TCO-reclaim(-O1==-O2==GC64K(" + str(gc_n) + ")) + " + "contracts + caps + W^X sandbox(6) + DX(--json/git-diff/daemon) OK"))
                            return None

# Return the Phase 11A fixture testing `RAW_I64_STRUCT` (incl. BigInt fields), `mmap-file` parity, and SSE2 `f64-vec` ops across lengths 0..17.
def xat_p11_simd_i64_src():
    return string_join(["(struct p11span (lo i64) (hi i64))", "(def- p11-seq-list ((i i64) (n i64) (base f64) (acc list)) -> list", "  (if (fx>= i n)", "    (reverse acc)", "    (p11-seq-list (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))", "(def- p11-check-simd-len ((n i64))", "  (let* ((xs (p11-seq-list 0 n (f64 1) nil))", "         (ys (p11-seq-list 0 n (f64 2) nil))", "         (fx (f64-vec-from-list xs))", "         (fy (f64-vec-from-list ys))", "         (fd (f64-vec-dot fx fy))", "         (fa (f64-vec-add fx fy))", "         (fm (f64-vec-mul fx fy))", "         (fs (f64-vec-scale fx (f64 3)))", "         (fxp (f64-vec-axpy (f64 2) fx fy)))", "    (list (f64-vec-len fx)", "          (f64->int fd)", "          (f64->int (f64-vec-sum fx))", "          (f64->int (f64-vec-sum fa))", "          (f64->int (f64-vec-sum fm))", "          (f64->int (f64-vec-sum fs))", "          (f64->int (f64-vec-sum fxp)))))", "(def p11-run-a () !fs-ro", "  (let* ((s0 (make-p11span 10 20))", "         (s1 (put s0 1 99))", "         (s2 (p11span-with-hi s0 42))", "         (sb (put s0 1 \"str\"))", "         (tn (+ 1152921504606846976 9876543210))", "         (tbig (+ tn 1234567))", "         (st (make-p11span tn tbig))", "         (mf (mmap-file \"Makefile\"))", "         (rf (read-file \"Makefile\"))", "         (sl (slice mf 0 16)))", "    (list", "      (list (vecp s0) (p11span-p s0) (len s0)", "            (at s0 0) (at s0 1) (at s0 2)", "            (p11span-lo s1) (p11span-hi s2) (p11span-p s1) (at s0 1)", "            (vecp sb) (len sb) (at sb 0) (at sb 1) (at sb 2)", "            (equal s0 (make-p11span 10 20)) (equal s0 s1) (equal s0 sb)", "            (format-sexp s0) (format-sexp sb)", "            (> tn 1152921504606846976)", "            (= (p11span-lo st) tn) (= (p11span-hi st) tbig)", "            (= (at st 1) tn) (= (at st 2) tbig)", "            (equal st (make-p11span tn tbig)))", "      (list (equal mf rf) (= (len mf) (len rf)) (> (len mf) 100)", "            (equal (sub mf 0 16) (sub rf 0 16))", "            (len sl) (equal (str sl) (sub rf 0 16)))", "      (list (p11-check-simd-len 0)", "            (p11-check-simd-len 1)", "            (p11-check-simd-len 3)", "            (p11-check-simd-len 8)", "            (p11-check-simd-len 17)))))"], "\n")

# Phase 11A: verify SSE2 SIMD, `RAW_I64_STRUCT`, and `mmap-file` across -O1, -O2, GC64K, `ldd`, and `objdump`.
# !caps: (!io !fs !exec)
def xat_run_p11a(comp, td):
    lp = xat_path_join(td, "p11_simd_i64.aln")
    bp1 = xat_path_join(td, "p11_a_o1_elf")
    bp2 = xat_path_join(td, "p11_a_o2_elf")
    exp_out = "((t t 3 __struct_p11span 10 20 99 42 t 10 t 3 __struct_p11span \"str\" 20 t nil nil \"#(__struct_p11span 10 20)\" \"#(__struct_p11span \\\"str\\\" 20)\" t t t t t t) (t t t t 16 t) ((0 0 0 0 0 0 0) (1 2 1 3 2 3 4) (3 20 6 15 20 18 21) (8 240 36 80 240 108 116) (17 1938 153 323 1938 459 476)))"
    write_file(lp, xat_p11_simd_i64_src())
    ce = xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase11A -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase11A -O2")])
    if (not (ce is None)):
        return (ce, 0)
    else:
        e_bin = xat_first_err([xat_check_ldd_static(bp1, "Phase11A -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase11A -O1 ELF64"), xat_check_ldd_static(bp2, "Phase11A -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase11A -O2 ELF64")])
        if (not (e_bin is None)):
            return (e_bin, 0)
        else:
            ok1, out1, err1 = xat_exec_check([bp1, "--call", "p11-run-a"], "", "Phase11A -O1 run")
            if (ok1 is None):
                return (out1, 0)
            else:
                ok2, out2, err2 = xat_exec_check([bp2, "--call", "p11-run-a"], "", "Phase11A -O2 run")
                if (ok2 is None):
                    return (out2, 0)
                else:
                    s1 = xat_trim(out1)
                    s2 = xat_trim(out2)
                    if (not al_equal(s1, exp_out)):
                        return (("Phase11A -O1 expected mismatch:\n  GOT=" + s1 + "\n  EXP=" + exp_out), 0)
                    elif (not al_equal(s1, s2)):
                        return (("Phase11A -O1 vs -O2 parity mismatch:\n  O1=" + s1 + "\n  O2=" + s2), 0)
                    else:
                        ok1g, out1g, err1g = xat_exec_check([bp1, "--gc-size", "65536", "--call", "p11-run-a"], "", "Phase11A -O1 GC64K")
                        if ((ok1g is None) or (not al_equal(xat_trim(out1g), s1))):
                            return (("Phase11A -O1 GC64K mismatch: " + out1g), 0)
                        else:
                            ok2g, out2g, err2g = xat_exec_check([bp2, "--gc-size", "65536", "--gc-stats", "--call", "p11-run-a"], "", "Phase11A -O2 GC64K")
                            if ((ok2g is None) or (not al_equal(xat_trim(out2g), s1))):
                                return (("Phase11A -O2 GC64K mismatch: " + out2g), 0)
                            else:
                                return (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))

# Return the Phase 11B fixture exercising recursive ADTs (`Expr`, `Opt`), exhaustive `match`, `decreases` contracts, and `t`-shadowing.
def xat_p11_adt_src():
    return string_join(["(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)) (Neg (e Expr)))", "(data Opt (None) (Some (val i64)))", "(def eval-expr ((e Expr)) -> i64", "  (match e", "    ((Lit n) n)", "    ((Add a b) (+ (eval-expr a) (eval-expr b)))", "    ((Neg x) (- 0 (eval-expr x)))))", "(def opt-or ((o Opt) (d i64)) -> i64", "  (match o", "    (None d)", "    ((Some v) v)))", "(def sum-to ((n i64)) -> i64", "  (requires (>= n 0))", "  (decreases n)", "  (ensures (>= result 0))", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))", "(def t-shadow-len ((t str)) -> i64 (len t))", "(def run-p11-adt ()", "  (let ((e (Add (Lit 5) (Neg (Lit 2)))))", "    (list", "      (expr-p e)", "      (add-p e)", "      (lit-n (add-a e))", "      (eval-expr e)", "      (and (opt-p (None)) (and (none-p (None)) (and (some-p (Some 9)) (= (t-shadow-len \"ok\") 2))))", "      (opt-or (Some 9) 77)", "      (opt-or (None) 77)", "      (sum-to 10))))"], "\n")

# Phase 11B: verify ADT/`match` at -O1/-O2, `--check-contracts` violation trapping, and 3 compile-time match errors (non-exhaustive, dup, arity).
# !caps: (!fs !exec)
def xat_run_p11b(cli_bin, comp, td):
    lp = xat_path_join(td, "p11_adt.aln")
    bp1 = xat_path_join(td, "p11_b_o1_elf")
    bp2 = xat_path_join(td, "p11_b_o2_elf")
    b_chk = xat_path_join(td, "p11_b_chk_elf")
    me1 = xat_path_join(td, "p11_me1_nonexh.aln")
    me2 = xat_path_join(td, "p11_me2_dup.aln")
    me3 = xat_path_join(td, "p11_me3_arity.aln")
    me_elf = xat_path_join(td, "p11_me_elf")
    exp_out = "(t t 5 3 t 9 77 55)"
    write_file(lp, xat_p11_adt_src())
    write_file(me1, ("(data Color (Red) (Green) (Blue))\n" + "(def cval ((c Color)) -> i64 (match c (Red 1) (Green 2)))\n" + "(def xa-cli-main () (cval (Red)))\n"))
    write_file(me2, ("(data Color (Red) (Green) (Blue))\n" + "(def cval ((c Color)) -> i64 (match c (Red 1) (Red 2) (Green 3) (Blue 4)))\n" + "(def xa-cli-main () (cval (Red)))\n"))
    write_file(me3, ("(data Opt2 (None2) (Some2 (v i64)))\n" + "(def oval ((o Opt2)) -> i64 (match o (None2 0) ((Some2 a b) (+ a b))))\n" + "(def xa-cli-main () (oval (None2)))\n"))
    return xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase11B -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase11B -O2"), xat_call_ok(bp1, "run-p11-adt", exp_out, "Phase11B -O1 run"), xat_call_ok(bp2, "run-p11-adt", exp_out, "Phase11B -O2 run"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", lp, "--check-contracts", "--bin", b_chk], None, "Phase11B build --check-contracts"), xat_expect_fail_tokens([b_chk, "--call", "sum-to", "--args", "(-3)"], ["Contract violation"], "Phase11B sum-to(-3) Contract violation"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", me1, "--out-elf", me_elf], ["Non-exhaustive match"], "Phase11B non-exhaustive match"), xat_expect_fail_stdout_tokens([cli_bin, "--compiler", comp, "--file", me1, "--json"], ["\"ok\":false", "\"kind\":\"match_error\""], "Phase11B --json match_error"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", me2, "--out-elf", me_elf], ["Match error: duplicate pattern"], "Phase11B duplicate pattern"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", me3, "--out-elf", me_elf], ["Match error: variant"], "Phase11B wrong variant arity")])

# Phase 11C: verify `--verify-native` (with/without `--opt`, spoofed opt count rejection, conflicting flags) and Lean 4 `--verify` when installed.
# !caps: (!io !fs !exec)
def xat_run_p11c(cli_bin, td):
    lp = xat_path_join(td, "p11_verify.aln")
    lp_bad = xat_path_join(td, "p11_verify_bad.aln")
    lp_opt = xat_path_join(td, "p11_verify_opt.aln")
    lp_req = xat_path_join(td, "p11_verify_req.aln")
    lp_modimp = xat_path_join(td, "p11_verify_modimp.aln")
    noexec = xat_path_join(td, "p11_noexec_bin")
    spoof_opt = xat_path_join(td, "p11_spoof_opt.sh")
    src = string_join(["(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(def size-expr ((e Expr)) -> i64", "  (ensures (and (>= result 1) (<= result 1000000)))", "  (match e", "    ((Lit _) 1)", "    ((Add a b) (let ((s (+ 1 (+ (size-expr a) (size-expr b))))) (if (> s 1000000) 1000000 s)))))", "(def sum-to ((n i64)) -> i64", "  (requires (and (>= n 0) (<= n 1000000)))", "  (decreases n)", "  (ensures (and (>= result 0) (<= result (* n 1000000))))", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))"], "\n")
    src_opt = string_join(["(def mul2 ((x i64)) -> i64", "  (requires (and (>= x -1000) (<= x 1000)))", "  (ensures (= result (* x 2)))", "  (fx* x 2))"], "\n")
    src_req = "(def pos-only ((x i64 (> x 0))) -> i64 x)\n"
    src_modimp = string_join(["(module m (export Box make-Box) (struct (Box a) (v a)))", "(module app", "  (import m :only (Box make-Box))", "  (export f)", "  (def f ((b (Box (list i64)))) -> (Box (list i64)) b))"], "\n")
    spoof_sh = string_join(["#!/bin/sh", "src=\"\"; out=\"\"", "while [ $# -gt 0 ]; do", "  if [ \"$1\" = \"--file\" ]; then src=\"$2\"; shift 2", "  elif [ \"$1\" = \"--out\" ]; then out=\"$2\"; shift 2", "  else shift; fi", "done", "cp \"$src\" \"$out\"", "echo \"OPT defuns=1 rewritten=9 verified=9\""], "\n")
    write_file(lp, src)
    write_file(lp_bad, "(def bad-c ((x i64)) -> i64 (requires (>= x 0)) (ensures (> result 100)) (+ x 1))\n")
    write_file(lp_opt, src_opt)
    write_file(lp_req, src_req)
    write_file(lp_modimp, src_modimp)
    write_file(noexec, "#!/bin/sh\nexit 0\n")
    write_file(spoof_opt, spoof_sh)
    sys_exec(["/bin/chmod", "+x", spoof_opt], "")
    return xat_first_err([xat_expect_ok_tokens([cli_bin, "--verify-native", "--file", lp, "--json"], ["\"ok\":true", "\"stage\":\"verify-native\"", "\"backend\":\"native\"", "\"contracts\":2", "\"specs\":2"], "Phase11C --verify-native --json"), xat_expect_ok_tokens([cli_bin, "--verify", "--native", "--opt", "--file", lp, "--json"], ["\"ok\":true", "\"stage\":\"verify-native\"", "\"optimized_contracts_checked\":true", "\"opt_equiv_verified\":true", "\"specs\":2"], "Phase11C --verify --native --opt --json"), xat_expect_ok_tokens([cli_bin, "--verify-native", "--opt", "--file", lp_opt, "--json"], ["\"ok\":true", "\"stage\":\"verify-native\"", "\"opt_rewrites_verified\":1", "\"opt_equiv_verified\":true", "\"opt_equiv_certs\":"], "Phase11C --verify-native --opt fx*2->fxshl equiv"), xat_expect_ok_tokens([cli_bin, "--verify-native", "--file", lp_req, "--json"], ["\"ok\":true", "\"contracts\":1", "\"specs\":1", "\"laws\":0"], "Phase11C --verify-native param-refinement specs=1"), xat_expect_ok_tokens([cli_bin, "--verify-native", "--file", lp_modimp, "--json"], ["\"ok\":true", "\"contracts\":0", "\"specs\":0"], "Phase11C --verify-native out-of-order module import"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--file", lp_bad, "--json"], ["\"ok\":false"], "Phase11C --verify-native rejects false ensures"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--opt", "--opt-bin", spoof_opt, "--file", lp_opt, "--json"], ["\"ok\":false", "mismatch"], "Phase11C --verify-native rejects spoofed opt rewritten count"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--opt", "--opt-laws", "/dev/null", "--file", lp, "--json"], ["\"ok\":false", "built-in optimizer laws"], "Phase11C --verify-native rejects --opt-laws"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--caps", "io", "--file", lp, "--json"], ["\"ok\":false", "--caps none"], "Phase11C --verify-native rejects --caps io"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--run", "sum-to", "--file", lp, "--json"], ["\"ok\":false", "cannot be combined with --run"], "Phase11C --verify-native rejects --run"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--daemon-status", "--file", lp_bad, "--json"], ["\"ok\":false", "cannot be combined with --daemon-status"], "Phase11C --verify-native rejects --daemon-status preemption"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--eval-fast", "(def f () 1)", "--file", lp_bad, "--json"], ["\"ok\":false", "cannot be combined with --eval-fast"], "Phase11C --verify-native rejects --eval-fast preemption"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--shake", "--file", lp, "--json"], ["\"ok\":false", "cannot be combined with --shake"], "Phase11C --verify-native rejects --shake"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--args", "(1)", "--file", lp, "--json"], ["\"ok\":false", "cannot be combined with --args"], "Phase11C --verify-native rejects --args"), xat_expect_fail_stdout_tokens([cli_bin, "--native", "--file", lp, "--json"], ["\"ok\":false", "--native is only valid with --verify"], "Phase11C rejects standalone --native"), xat_expect_fail_stdout_tokens([cli_bin, "--assemble", "src", "--native", "--json"], ["\"ok\":false", "--native is only valid with --verify"], "Phase11C rejects --assemble --native"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--verify-bin", noexec, "--file", lp, "--json"], ["\"ok\":false", "not executable"], "Phase11C rejects non-executable --verify-bin"), xat_expect_fail_stdout_tokens([cli_bin, "--verify-native", "--verify-bin", "", "--file", lp, "--json"], ["\"ok\":false", "cannot be empty"], "Phase11C rejects empty --verify-bin"), (None if al_truthy(xat_lean_skip("Phase11C --verify --json", lp)) else xat_expect_ok_tokens([cli_bin, "--verify", "--file", lp, "--json"], ["\"ok\":true", "\"stage\":\"verify\"", "\"sorry\":0", "\"lean_exit\":0"], "Phase11C --verify --json"))])

# Phase 11D: verify AF_UNIX warm compile daemon (`--daemon-status`, `--fast -O2 --caps none`, `--eval-fast` ok and capability_error).
# !caps: (!fs !exec)
def xat_run_p11d(cli_bin, comp, td):
    ddir = xat_path_join(td, "uxd")
    p_adt = xat_path_join(td, "p11_adt.aln")
    ux_elf = xat_path_join(td, "p11_ux_elf")
    _mk = sys_mkdir(ddir)
    e_start = xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "Phase11D daemon-start")
    if (not (e_start is None)):
        return e_start
    else:
        e_body = xat_first_err([xat_expect_ok_tokens([cli_bin, "--daemon-status", "--daemon-dir", ddir, "--json"], ["\"running\":true"], "Phase11D daemon-status"), xat_expect_ok_tokens([cli_bin, "--fast", "--daemon-dir", ddir, "--file", p_adt, "-O2", "--caps", "none", "--bin", ux_elf, "--json"], ["\"ok\":true", "\"backend\":\"daemon\""], "Phase11D --fast -O2 --caps none"), xat_call_ok(ux_elf, "run-p11-adt", "(t t 5 3 t 9 77 55)", "Phase11D --fast elf run"), xat_expect_ok_tokens([cli_bin, "--eval-fast", "(def sq (x) (* x x))", "--run", "sq", "--args", "(9)", "--daemon-dir", ddir, "--json"], ["\"ok\":true", "81"], "Phase11D --eval-fast sq(9)"), xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def bad () (read-file \"/etc/passwd\"))", "--run", "bad", "--daemon-dir", ddir, "--json"], ["\"ok\":false", "\"kind\":\"capability_error\""], "Phase11D --eval-fast capability_error")])
        e_stop = xat_expect_ok_tokens([cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "Phase11D daemon-stop")
        if (not (e_body is None)):
            return e_body
        else:
            return e_stop

# Phase 11E: verify `xa-jit-sandbox-stats` telemetry, `--profile-json`, and `--trace` JSON output.
# !caps: (!fs !exec)
def xat_run_p11e(cli_bin, comp, td):
    lp_sb = xat_path_join(td, "p11_sb_stats.aln")
    lp_adt = xat_path_join(td, "p11_adt.aln")
    exp_sb = "(ok 42 t t err \"Sandbox fuel limit exceeded\" t err \"Sandbox memory limit exceeded\" t)"
    sb_src = string_join(["(def p11-run-sb-stats () !jit", "  (let ((r1 (xa-jit-sandbox-stats '((def sb-ok (x) (+ x 2))) \"sb-ok\" '(40) \"none\" 1048576 100000))", "        (r2 (xa-jit-sandbox-stats '((def sb-inf (n) (sb-inf (+ n 1)))) \"sb-inf\" '(0) \"none\" 1048576 200))", "        (r3 (xa-jit-sandbox-stats '((def sb-oom (n acc) (if (<= n 0) acc (sb-oom (- n 1) (cons n acc))))) \"sb-oom\" '(500 nil) \"none\" 4096 100000)))", "    (list (at r1 0) (at r1 1) (>= (at r1 2) 0) (>= (at r1 4) 0)", "          (at r2 0) (at r2 1) (>= (at r2 2) 200)", "          (at r3 0) (at r3 1) (>= (at r3 3) 0))))"], "\n")
    write_file(lp_sb, sb_src)
    return xat_first_err([xat_cmd_call_ok(comp, "--jit-aln", lp_sb, "p11-run-sb-stats", exp_sb, "Phase11E xa-jit-sandbox-stats"), (lambda ok_p, out_p, err_p: (out_p if (ok_p is None) else (None if al_truthy(xat_contains(err_p, "{\"profile\":[")) else ("Phase11E --profile-json missing header in stderr: " + xat_trunc(err_p, 200)))))(*(xat_exec_check([cli_bin, "--compiler", comp, "--file", lp_adt, "--profile-json", "--run", "run-p11-adt"], "", "Phase11E --profile-json"))), (lambda ok_t, out_t, err_t: (out_t if (ok_t is None) else (lambda got_t: (("Phase11E --trace stdout mismatch: " + xat_trunc(got_t, 160)) if (not al_truthy(xat_contains(got_t, "(t t 5 3 t 9 77 55)"))) else (None if al_truthy(xat_contains(err_t, "TRACE {\"fn\":\"eval-expr\"")) else ("Phase11E --trace missing TRACE line in stderr: " + xat_trunc(err_t, 200)))))(xat_trim(out_t))))(*(xat_exec_check([cli_bin, "--compiler", comp, "--file", lp_adt, "-O2", "--trace", "eval-expr", "--run", "run-p11-adt"], "", "Phase11E --trace eval-expr")))])

# Phase 11: run SSE2/raw-i64/mmap (11A), ADT/match (11B), verification (11C), AF_UNIX daemon (11D), and telemetry (11E).
# !caps: (!io !fs !exec)
def xat_run_phase11(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    if (al_equal(cli_bin, "") or (xat_stat_exists(cli_bin) is None)):
        return ("Phase11 missing alien CLI binary: " + cli_bin)
    else:
        e11a, gc_n = xat_run_p11a(comp, td)
        if (not (e11a is None)):
            return e11a
        else:
            e11b = xat_run_p11b(cli_bin, comp, td)
            if (not (e11b is None)):
                return e11b
            else:
                e11c = xat_run_p11c(cli_bin, td)
                if (not (e11c is None)):
                    return e11c
                else:
                    e11d = xat_run_p11d(cli_bin, comp, td)
                    if (not (e11d is None)):
                        return e11d
                    else:
                        e11e = xat_run_p11e(cli_bin, comp, td)
                        if (not (e11e is None)):
                            return e11e
                        else:
                            ms = xat_ms_since(t0)
                            print(("  [PASS] Phase 11 (" + str(ms) + " ms): " + "SSE2(axpy/0..17)+RAW_I64_STRUCT+mmap(-O1==-O2==GC64K(" + str(gc_n) + ")) + " + "ADT/match(3x err)+decreases + --verify(sorry=0) + AF_UNIX daemon(--fast/--eval-fast) + " + "sandbox-stats/--profile-json/--trace OK"))
                            return None

# Return the Phase 12 58-check runtime hardening fixture (tag/bounds traps, NaN/Inf, forged ADTs/raw structs, FBIP/LICM shadowing, stack overflow).
def xat_p12_rt_src():
    return string_join(["(data P12D (P12A (x i64)) (P12B (y str)))", "(struct p12f (a f64) (b f64))", "(struct p12i (lo i64) (hi i64))", "(struct p12box (a any) (b any))", "(struct p12big (f1 str) (f2 i64) (f3 i64) (f4 i64) (f5 i64) (f6 i64) (f7 i64) (f8 i64))", "(def p12-dyn (v) v)", "(def p12-oob-vec () (let ((v (vec 'p12big))) (vec-ref v 8)))", "(def p12-fake-raw () -> p12f (p12-dyn (vec 'p12f)))", "(def p12-typed-add1 ((x i64)) -> i64 (fx+ x 1))", "(def p12-call-bad (v) (p12-typed-add1 v))", "(def p12-tco-f64 ((x f64) y (n i64)) -> f64", "  (if (fx<= n 0) x (p12-tco-f64 y x (fx- n 1))))", "(def p12-tco-i64 ((x i64) y (n i64)) -> i64", "  (if (fx<= n 0) x (p12-tco-i64 y x (fx- n 1))))", "(def p12-forge-i64 (x) -> i64 (p12-dyn x))", "(def p12-forge-p12f (x) -> p12f (p12-dyn x))", "(def p12-take-box ((b p12box)) (p12box-a b))", "(def p12-chk ((x i64)) (fx> x 0))", "(def p12-br-inl (v) (if (p12-chk v) 1 2))", "(def p12-fbip-shad (shared)", "  (let ((r (let ((list (lambda (a b) shared)))", "             (reverse (list 1 2)))))", "    (and (equal shared '(10 20)) (equal r '(20 10)))))", "(def p12-mk-map (i m)", "  (if (fx<= i 0) m (p12-mk-map (fx- i 1) (put m i (fx* i 3)))))", "(def p12-eq-loop (n m1 m2)", "  (if (fx<= n 0) t (if (equal m1 m2) (p12-eq-loop (fx- n 1) m1 m2) nil)))", "(def p12-err-p (r) (and (vecp r) (eq (at r 0) 'err)))", "(def p12-ok-p (r) (and (vecp r) (eq (at r 0) 'ok)))", "(def p12-let-shad ((x i64) (y i64) (z i64) g)", "  (let ((a (cons x y)) (fx+ g))", "    (fx+ (fx+ x y) (fx+ (car a) z))))", "(def p12-let-box ((x i64) (y i64) (z i64) (f i64))", "  (if (fx= f 1)", "    (let ((bx 0)) (lambda () (fx+ bx 1)))", "    (let* ((a (cons x y)) (bx 10))", "      (fx+ (car a) (fx+ bx (fx+ x (fx+ y z)))))))", "(def- __vlin:p12vfoo (v n)", "  (if (null v) n (__vlin:p12vfoo (cons 1 (cdr v)) (- n 1))))", "(def p12vfoo (v n)", "  (if (<= n 0) v (p12vfoo (i64-vec-set v 0 99) (- n 1))))", "(def- p12-spill-t (v i)", "  (if (<= i 0) v", "    (p12-spill-t (i64-vec-set v 999 i) (fx+ (len v) (p12-dyn \"bad\")))))", "(def- p12-licm-cap ((a f64) (b f64) (n i64)) -> f64", "  (if (fx<= n 0) a", "    (let ((__xa_licm_0 (f64 999)))", "      (p12-licm-cap (f64+ a (f64+ b b)) b (fx- n 1)))))", "(def p12-leaf-sref (s idx) (progn (string-ref s idx) s))", "(def p12-nonalloc-blow ((n i64)) -> i64", "  (if (fx<= n 0) 0 (fx+ 1 (p12-nonalloc-blow (fx- n 1)))))", "(def p12-run-rt () (!try !net !actors)", "  (let* ((e-fx1 (xa-try (lambda () (fx+ (p12-dyn \"bad\") 1))))", "         (e-fx2 (xa-try (lambda () (if (fx< (p12-dyn \"a\") 1) 1 0))))", "         (e-fx3 (xa-try (lambda () (fx- (p12-dyn \"a\")))))", "         (e-tg1 (xa-try (lambda () (p12-call-bad \"boom\"))))", "         (e-nan (xa-try (lambda () (f64->int (f64/ (f64 0) (f64 0))))))", "         (e-inf (xa-try (lambda () (f64->int (f64/ (f64 1) (f64 0))))))", "         (e-ret (xa-try (lambda () (return-val 99))))", "         (e-adt (xa-try (lambda () (p12a-x (P12B \"hi\")))))", "         (e-fd1 (null (unix-close 1)))", "         (e-fd2 (null (unix-close -1)))", "         (e-fd3 (null (unix-write 1 \"x\")))", "         (f-clo (format-sexp (lambda (x) x)))", "         (tail '(10 20))", "         (c1 (cons 1 tail))", "         (rev1 (reverse c1))", "         (m-t (match (P12B \"hi\") ((P12A x) x) (t 42)))", "         (forged (vec (at (P12A 7) 0)))", "         (e-arity (xa-try (lambda () (match forged ((P12A x) x) ((P12B y) 0)))))", "         (e-tco-f (xa-try (lambda () (p12-tco-f64 (f64 1) \"not-f64\" 1))))", "         (e-tco-i (xa-try (lambda () (p12-tco-i64 1 \"not-i64\" 1))))", "         (e-ret-i (xa-try (lambda () (p12-forge-i64 \"bad\"))))", "         (e-ret-s (xa-try (lambda () (p12-forge-p12f (vec 1 2 3)))))", "         (e-box (xa-try (lambda () (p12-take-box (p12-dyn (vec 0 1 2))))))", "         (big1 (+ 1152921504606846976 12345))", "         (sw (p12i-with-lo (make-p12i 1 2) big1))", "         (ok-i64w (and (p12i-p sw) (and (= (p12i-lo sw) big1) (= (p12i-hi sw) 2))))", "         (e-i64w (xa-try (lambda () (p12i-with-lo (make-p12i 1 2) (p12-dyn \"str\")))))", "         (min64-i (- 0 (* 1073741824 (* 1073741824 8))))", "         (min64-f (f64* (f64 -8) (f64* (f64 1073741824) (f64 1073741824))))", "         (e-f2i-fx (xa-try (lambda () (fx+ (f64->int min64-f) 1))))", "         (e-raw-fx (xa-try (lambda () (fx+ (p12i-lo (make-p12i big1 0)) 1))))", "         (e-br-inl (xa-try (lambda () (p12-br-inl \"bad\"))))", "         (e-oob-v (xa-try (lambda () (p12-oob-vec))))", "         (e-fake-r (xa-try (lambda () (p12-fake-raw))))", "         (e-cca1 (xa-try (lambda () (char-code-at \"abc\" (p12-dyn nil)))))", "         (e-cca2 (xa-try (lambda () (char-code-at \"abc\" (p12-dyn t)))))", "         (e-sr1 (xa-try (lambda () (string-ref \"a\" 1000))))", "         (e-sr2 (xa-try (lambda () (string-ref \"a\" -1000))))", "         (e-sr3 (xa-try (lambda () (string-ref (p12-dyn 0) 0))))", "         (e-sub (xa-try (lambda () (substring (p12-dyn 0) 0 1))))", "         (e-slen (xa-try (lambda () (string-length (p12-dyn 0)))))", "         (e-cc (xa-try (lambda () (char-code (p12-dyn 0)))))", "         (e-sdown (xa-try (lambda () (string-downcase (p12-dyn 0)))))", "         (e-sapp (xa-try (lambda () (string-append (p12-dyn 0) \"a\"))))", "         (e-seq (xa-try (lambda () (string-eq-at (p12-dyn 0) 0 \"a\"))))", "         (e-sfind (xa-try (lambda () (string-find (p12-dyn 0) \"a\" 0))))", "         (e-sym2s (xa-try (lambda () (symbol-to-string (p12-dyn 0)))))", "         (e-s2num (xa-try (lambda () (string-to-number (p12-dyn 0)))))", "         (ok-ivsum (= (i64-vec-sum (i64-vec-from-list '(1000000000000000000 1000000000000000000))) 2000000000000000000))", "         (ok-rc1a (let ((s (i64-vec-sum (i64-vec-from-list (list 1152921504606846975 1))))) (= (+ s 1) 1152921504606846977)))", "         (ok-rc1b (= (i64-vec-sum (i64-vec-make 10 1000000000000000000)) 10000000000000000000))", "         (ok-rc2 (equal (p12-leaf-sref \"hello\" -1) \"hello\"))", "         (e-rm1 (xa-try (lambda () (p12-nonalloc-blow 200000))))", "         (ok-rm1 (and (p12-err-p e-rm1) (equal (at e-rm1 1) \"Stack overflow\\n\")))", "         (ok-fvneg (fx= (f64->int (f64-vec-ref (f64-vec-from-list (list (f64 1) (f64 9))) -1)) 9))", "         (ok-lshad (fx= (p12-let-shad 10 20 30 (lambda (u v) (+ u (* v 2)))) 190))", "         (ok-lbox (fx= (p12-let-box 1 2 3 0) 17))", "         (vfoo-a (i64-vec-make 2 10))", "         (vfoo-b (p12vfoo vfoo-a 1))", "         (ok-vfoo (and (fx= (__vlin:p12vfoo nil 5) 5) (and (fx= (i64-vec-ref vfoo-a 0) 10) (fx= (i64-vec-ref vfoo-b 0) 99))))", "         (e-spill (xa-try (lambda () (p12-spill-t (i64-vec-make 2 0) 1))))", "         (e-spill-ref (xa-try (lambda () (i64-vec-set (i64-vec-make 2 0) 999 1))))", "         (ok-spill (and (p12-err-p e-spill) (equal e-spill e-spill-ref)))", "         (ok-licm (fx= (f64->int (p12-licm-cap (f64 0) (f64 1) 3)) 6))", "         (sh (list 10 20))", "         (e-act (xa-try (lambda () (let ((p (spawn (lambda () 1) nil))) (send p (lambda (x) x))))))", "         (m40a (p12-mk-map 40 (map)))", "         (m40b (p12-mk-map 40 (map)))", "         (m40c (put m40b 20 999)))", "    (list", "      (p12-err-p e-fx1) (p12-err-p e-fx2) (p12-err-p e-fx3)", "      (p12-err-p e-tg1) (p12-err-p e-nan) (p12-err-p e-inf)", "      (p12-err-p e-ret) (p12-err-p e-adt)", "      e-fd1 e-fd2 e-fd3", "      (equal f-clo \"#<fn>\")", "      (equal tail '(10 20)) (equal rev1 '(20 10 1))", "      (fx= m-t 42) (p12-err-p e-arity)", "      (and (p12-err-p e-tco-f) (fx= (f64->int (p12-tco-f64 (f64 5) (f64 9) 2)) 5))", "      (p12-err-p e-tco-i) (fx= (p12-tco-i64 7 9 2) 7)", "      (p12-err-p e-ret-i) (p12-err-p e-ret-s) (fx= (p12-forge-i64 41) 41)", "      (p12-err-p e-box) (fx= (p12-take-box (make-p12box 11 22)) 11)", "      ok-i64w (p12-err-p e-i64w)", "      (= (f64->int min64-f) min64-i) (p12-err-p e-f2i-fx) (p12-err-p e-raw-fx)", "      (p12-err-p e-br-inl) (p12-fbip-shad sh)", "      (and (p12-err-p e-act) (and (p12-eq-loop 12 m40a m40b) (not (equal m40a m40c))))", "      (p12-err-p e-oob-v) (p12-err-p e-fake-r) (and (p12-err-p e-cca1) (p12-err-p e-cca2))", "      (p12-err-p e-sr1) (p12-err-p e-sr2) (p12-err-p e-sr3)", "      (p12-err-p e-sub) (p12-err-p e-slen) (p12-err-p e-cc)", "      (p12-err-p e-sdown) (p12-err-p e-sapp) (p12-err-p e-seq)", "      (p12-err-p e-sfind) (p12-err-p e-sym2s) (p12-err-p e-s2num)", "      ok-ivsum ok-fvneg ok-lshad ok-lbox ok-vfoo ok-spill ok-licm", "      ok-rc1a ok-rc1b ok-rc2 ok-rm1)))"], "\n")

# Return the Phase 12 19-check sandbox hardening fixture (fuel/mem/stack guards, actor stack, DAG bombs, closure/spawn/jit-cap isolation, `fs-ro`).
def xat_p12_sb_src():
    return string_join(["(def p12-sb-ok (r) (and (vecp r) (eq (at r 0) 'ok)))", "(def p12-sb-err (r) (and (vecp r) (eq (at r 0) 'err)))", "(def p12-sb-err-loop (n) !jit", "  (if (fx<= n 0)", "    (let ((ok (xa-jit-sandbox '((def mk () 99)) \"mk\" nil \"none\" 1048576 10000)))", "      (and (p12-sb-ok ok) (fx= (at ok 1) 99)))", "    (let ((r (xa-jit-sandbox '((def mk () (error \"sb-err\"))) \"mk\" nil \"none\" 1048576 10000)))", "      (if (p12-sb-err r) (p12-sb-err-loop (fx- n 1)) nil))))", "(def p12-run-sb () (!jit !actors)", "  (let* ((s-whl (xa-jit-sandbox '((def lp (i) (if (< i 1000000) (lp (+ i 1)) i))) \"lp\" '(0) \"none\" 1048576 200))", "         (s-clo (xa-jit-sandbox '((def mk () (lambda (x) (+ x 1)))) \"mk\" nil \"none\" 1048576 10000))", "         (s-slc (xa-jit-sandbox '((def mk () (slice \"abcdef\" 1 4))) \"mk\" nil \"none\" 1048576 10000))", "         (s-big (xa-jit-sandbox '((def mk () (+ 1152921504606846976 77))) \"mk\" nil \"none\" 1048576 10000))", "         (s-f64s (xa-jit-sandbox '((struct sf (a f64) (b f64)) (def mk () (make-sf (f64 1) (f64 2)))) \"mk\" nil \"none\" 1048576 10000))", "         (s-i64s (xa-jit-sandbox '((struct si (lo i64) (hi i64)) (def mk () (make-si 11 22))) \"mk\" nil \"none\" 1048576 10000))", "         (s-lst300 (xa-jit-sandbox '((def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons n acc))))) \"mk\" '(300 nil) \"none\" 1048576 100000))", "         (s-map (xa-jit-sandbox '((def mk () (map 'a 10 'b 20))) \"mk\" nil \"none\" 1048576 10000))", "         (s-spwn (xa-jit-sandbox '((def mk () !actors (spawn (lambda () 1) nil))) \"mk\" nil \"actors\" 1048576 10000))", "         (s-dag-err (xa-jit-sandbox '((def mk () (let* ((a (cons 1 1)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a))) (error a)))) \"mk\" nil \"none\" 8192 200))", "         (s-dag-ret (xa-jit-sandbox '((def mk () (let* ((a (cons 1 1)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a))) a))) \"mk\" nil \"none\" 8192 200))", "         (s-oom-ret (xa-jit-sandbox '((def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons n acc))))) \"mk\" '(500 nil) \"none\" 8192 5000))", "         (s-stk (xa-jit-sandbox '((def blow (n) (if (<= n 0) 0 (+ 1 (blow (- n 1)))))) \"blow\" '(400000) \"none\" 1048576 10000000))", "         (me (self))", "         (_pa (spawn (lambda (par) (send par (xa-jit-sandbox '((def blow (n) (if (<= n 0) 0 (+ 1 (blow (- n 1)))))) \"blow\" '(400000) \"none\" 1048576 10000000))) (list me)))", "         (s-act-stk (recv))", "         (s-jit-call (xa-jit-sandbox '((def mk () !jit (xa-jit-call '((def g () 1)) \"g\" nil))) \"mk\" nil \"jit\" 1048576 10000))", "         (s-c-argv (xa-jit-sandbox '((def mk () (sys-argv))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-cli (xa-jit-sandbox '((def mk () (cli-args))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-time (xa-jit-sandbox '((def mk () (sys-time-ns))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-self (xa-jit-sandbox '((def mk () (self))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-pid (xa-jit-sandbox '((def mk () (make-pid 0 1))) \"mk\" nil \"none\" 1048576 10000))", "         (s-ioall-rf (xa-jit-sandbox '((def mk () !fs-ro (read-file \"/dev/null\"))) \"mk\" nil \"io,all\" 1048576 10000))", "         (s-fsro-ok (xa-jit-sandbox '((def mk () !fs-ro (not (null (sys-stat \"/dev/null\"))))) \"mk\" nil \"fs-ro\" 1048576 10000))", "         (s-fsro-wf (xa-jit-sandbox '((def mk () !fs (write-file \"/tmp/p12_fsro_denied.tmp\" \"x\"))) \"mk\" nil \"fs-ro\" 1048576 10000)))", "    (list", "      (and (p12-sb-err s-whl) (equal (at s-whl 1) \"Sandbox fuel limit exceeded\"))", "      (and (p12-sb-err s-clo) (stringp (at s-clo 1)))", "      (and (p12-sb-ok s-slc) (equal (str (at s-slc 1)) \"bcd\"))", "      (and (p12-sb-ok s-big) (= (at s-big 1) (+ 1152921504606846976 77)))", "      (and (p12-sb-ok s-f64s) (fx= (len (at s-f64s 1)) 3))", "      (and (p12-sb-ok s-i64s) (fx= (at (at s-i64s 1) 2) 22))", "      (and (p12-sb-ok s-lst300) (and (fx= (len (at s-lst300 1)) 300) (fx= (car (at s-lst300 1)) 1)))", "      (and (p12-sb-ok s-map) (and (fx= (get (at s-map 1) 'a) 10) (fx= (get (at s-map 1) 'b) 20)))", "      (p12-sb-err s-spwn)", "      (p12-sb-err-loop 8)", "      (and (p12-sb-err s-dag-err) (equal (at s-dag-err 1) \"Sandbox runtime error\"))", "      (and (p12-sb-ok s-dag-ret) (and (eq (car (at s-dag-ret 1)) (cdr (at s-dag-ret 1))) (and (p12-sb-err s-oom-ret) (equal (at s-oom-ret 1) \"Sandbox memory limit exceeded\"))))", "      (and (p12-sb-err s-stk) (equal (at s-stk 1) \"Sandbox stack limit exceeded\"))", "      (and (p12-sb-err s-act-stk) (equal (at s-act-stk 1) \"Sandbox stack limit exceeded\"))", "      (p12-sb-err s-jit-call)", "      (and (p12-sb-err s-c-argv) (and (p12-sb-err s-c-cli) (and (p12-sb-err s-c-time) (and (p12-sb-err s-c-self) (p12-sb-err s-c-pid)))))", "      (p12-sb-err s-ioall-rf)", "      (and (p12-sb-ok s-fsro-ok) (eq (at s-fsro-ok 1) t))", "      (p12-sb-err s-fsro-wf))))"], "\n")

# Phase 12: run 58x runtime hardening (-O1/-O2/GC64K), 19x sandbox guards, internal-op/dup-ADT/forged-raw rejects, hygienic `--trace`, `--verify`, caps, and daemon.
# !caps: (!io !fs !exec)
def xat_run_phase12(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    lp_rt = xat_path_join(td, "p12_rt.aln")
    lp_sb = xat_path_join(td, "p12_sb.aln")
    bp1 = xat_path_join(td, "p12_rt_o1")
    bp2 = xat_path_join(td, "p12_rt_o2")
    lp_int = xat_path_join(td, "p12_internal.aln")
    lp_dup = xat_path_join(td, "p12_dupvar.aln")
    lp_dpv = xat_path_join(td, "p12_duppvar.aln")
    lp_dupdata = xat_path_join(td, "p12_dupdata.aln")
    lp_dupna = xat_path_join(td, "p12_dupna.aln")
    lp_fakeraw = xat_path_join(td, "p12_fakeraw.aln")
    lp_htr = xat_path_join(td, "p12_htrace.aln")
    lp_vbad1 = xat_path_join(td, "p12_vbad1.aln")
    lp_vbad2 = xat_path_join(td, "p12_vbad2.aln")
    lp_vopt = xat_path_join(td, "p12_vopt.aln")
    lp_evillaw = xat_path_join(td, "p12_evillaw.aln")
    lp_cap1 = xat_path_join(td, "p12_cap_elf.aln")
    lp_cap2 = xat_path_join(td, "p12_cap_rl.aln")
    lp_cap3 = xat_path_join(td, "p12_cap_try.aln")
    lp_cap4 = xat_path_join(td, "p12_cap_tr.aln")
    out_bad = xat_path_join(td, "p12_bad_elf")
    exp_rt = "(t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t)"
    exp_sb = "(t t t t t t t t t t t t t t t t t t t)"
    write_file(lp_rt, xat_p12_rt_src())
    write_file(lp_sb, xat_p12_sb_src())
    write_file(lp_int, "(def bad (v) (__xa_raw_f64_ref v 1))\n")
    write_file(lp_dup, "(data DupD (DupV) (DupV (x i64)))\n(def f () 1)\n")
    write_file(lp_dpv, "(data PairD (MkP (a i64) (b i64)))\n(def f ((p PairD)) (match p ((MkP x x) x)))\n")
    write_file(lp_dupdata, "(data DupT (DA))\n(data DupT (DB))\n(def f () 1)\n")
    write_file(lp_dupna, "(def f (p) (match p ((cons x x) x) (_ 0)))\n")
    write_file(lp_fakeraw, "(struct pf (x f64) (y f64))\n(def fake () -> pf (vec 'pf))\n")
    write_file(lp_htr, "(def htr (list cat str) (if (fx= list 1) (+ cat str) 0))\n(def run-htr () (htr 1 20 22))\n")
    write_file(lp_vbad1, "(def vbad1 ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))\n")
    write_file(lp_vbad2, "(def vbad2 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))\n")
    write_file(lp_vopt, "(def p12-vopt-fn ((x i64) (y i64)) -> i64 (requires (>= x 0)) (ensures (>= result 0)) (- (+ (+ x 0) y) y))\n")
    write_file(lp_evillaw, "(law add-zero-r (x) (+ x 0) 999)\n")
    write_file(lp_cap1, "(def f () !fs (xa-write-elf-raw \"/tmp/no\" nil))\n")
    write_file(lp_cap2, "(def f () !io (read-line))\n")
    write_file(lp_cap3, "(def f () !try (xa-try (lambda () 1)))\n")
    write_file(lp_cap4, "(def f (x) (+ x 1))\n")
    err = xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", lp_rt, bp1, "Phase12 RT -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp_rt, bp2, "Phase12 RT -O2"), xat_call_ok(bp1, "p12-run-rt", exp_rt, "Phase12 RT -O1 run"), xat_call_ok(bp2, "p12-run-rt", exp_rt, "Phase12 RT -O2 run"), xat_cmd_call_ok(bp1, "--gc-size", "65536", "p12-run-rt", exp_rt, "Phase12 RT -O1 GC64K"), xat_cmd_call_ok(bp2, "--gc-size", "65536", "p12-run-rt", exp_rt, "Phase12 RT -O2 GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp_sb, "p12-run-sb", exp_sb, "Phase12 Sandbox evac/fuel/clo/list300/map/spawn"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", lp_sb, "--call", "p12-run-sb"], exp_sb, "Phase12 Sandbox GC64K"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_int, "--out-elf", out_bad], ["internal"], "Phase12 internal op blocked"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_dup, "--out-elf", out_bad], ["duplicate"], "Phase12 dup variant blocked"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_dpv, "--out-elf", out_bad], ["duplicate"], "Phase12 dup pvar blocked"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_dupdata, "--out-elf", out_bad], ["duplicate"], "Phase12 dup data type blocked"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_dupna, "--out-elf", out_bad], ["duplicate"], "Phase12 non-ADT dup pvar blocked"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_fakeraw, "--out-elf", out_bad], ["Type error"], "Phase12 forged vec raw-struct static type error"), (lambda ok_ht, out_ht, err_ht: (out_ht if (ok_ht is None) else (("Phase12 hygienic --trace stdout mismatch: " + xat_trunc(out_ht, 120)) if (not al_truthy(xat_contains(out_ht, "\n42"))) else (None if al_truthy(xat_contains(err_ht, "TRACE {\"fn\":\"htr\"")) else ("Phase12 hygienic --trace missing TRACE line: " + xat_trunc(err_ht, 160))))))(*(xat_exec_check([cli_bin, "--compiler", comp, "--file", lp_htr, "--trace", "htr", "--run", "run-htr"], "", "Phase12 hygienic --trace"))), (None if al_truthy(xat_lean_skip("Phase12 --verify fails closed on untranslatable contract", lp_vbad1)) else xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad1, "--json"], ["\"ok\":false"], "Phase12 --verify fails closed on untranslatable contract")), (None if al_truthy(xat_lean_skip("Phase12 --verify rejects div-by-zero", lp_vbad1)) else xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad2, "--json"], ["\"ok\":false"], "Phase12 --verify rejects div-by-zero")), (None if al_truthy(xat_lean_skip("Phase12 --verify rejects --aln-manifest", lp_vbad1)) else xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad1, "--aln-manifest", "/dev/null", "--json"], ["\"ok\":false"], "Phase12 --verify rejects --aln-manifest")), (None if al_truthy(xat_lean_skip("Phase12 --verify --opt passes on valid file", lp_vbad1)) else xat_expect_ok_tokens([cli_bin, "--verify", "--opt", "--file", lp_vopt, "--json"], ["\"ok\":true", "\"stage\":\"verify\"", "\"opt_theorems\":3", "\"sorry\":0", "\"lean_exit\":0"], "Phase12 --verify --opt passes on valid file")), (None if al_truthy(xat_lean_skip("Phase12 --verify --opt rejects --opt-laws", lp_vbad1)) else xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--opt", "--opt-laws", lp_evillaw, "--file", lp_vopt, "--json"], ["\"ok\":false"], "Phase12 --verify --opt rejects --opt-laws")), (None if al_truthy(xat_lean_skip("Phase12 --verify rejects custom optimizer laws", lp_vbad1)) else xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad1, "--opt", "--opt-laws", "/dev/null", "--json"], ["\"ok\":false", "requires built-in optimizer laws"], "Phase12 --verify rejects custom optimizer laws")), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", lp_cap1, "--caps", "none", "--bin", out_bad], ["Capability"], "Phase12 xa-write-elf-raw cap"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", lp_cap2, "--caps", "none", "--bin", out_bad], ["Capability"], "Phase12 read-line cap"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", lp_cap3, "--caps", "none", "--bin", out_bad], ["Capability"], "Phase12 xa-try cap"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", lp_cap4, "--caps", "none", "--trace", "f", "--bin", out_bad], ["Capability"], "Phase12 --trace cap")])
    if (not (err is None)):
        return err
    else:
        ddir = xat_path_join(td, "p12d")
        _mk = sys_mkdir(ddir)
        es = xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "Phase12 daemon-start")
        if (not (es is None)):
            return es
        else:
            eb = xat_first_err([xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def bad () (read-file \"/etc/passwd\"))", "--caps", "fs", "--run", "bad", "--daemon-dir", ddir, "--json"], ["\"ok\":false"], "Phase12 daemon blocks fs cap in eval-fast"), xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def bad () (spawn (lambda () 1)))", "--caps", "actors", "--run", "bad", "--daemon-dir", ddir, "--json"], ["\"ok\":false"], "Phase12 daemon blocks actors cap in eval-fast"), xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def ok () 42)", "--caps", "io", "--run", "ok", "--daemon-dir", ddir, "--json"], ["\"ok\":false"], "Phase12 daemon blocks io cap in eval-fast"), xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def bad (x) (__xa_raw_f64_ref x 1))", "--run", "bad", "--args", "(1)", "--daemon-dir", ddir, "--json"], ["\"ok\":false"], "Phase12 daemon survives bad eval-fast"), xat_expect_ok_tokens([cli_bin, "--eval-fast", "(def ok (x) (+ x 5))", "--run", "ok", "--args", "(37)", "--daemon-dir", ddir, "--json"], ["\"ok\":true", "42"], "Phase12 daemon recovery after error")])
            est = xat_expect_ok_tokens([cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "Phase12 daemon-stop")
            if (not (eb is None)):
                return eb
            elif (not (est is None)):
                return est
            else:
                ms = xat_ms_since(t0)
                print(("  [PASS] Phase 12 (" + str(ms) + " ms): " + "58x RT(-O1/-O2/GC64K)+19x SB(stack-guard/actor/jit-cap/fs-ro/list300/map/spawn/evac)+self-TCO/FBIP/LICM/verify-opt/daemon OK"))
                return None

# Return the Phase 13A AVX2+FMA3 fixture sweeping `f64-vec` lengths 0..33, self-aliasing ops, negative indexing, and BigInt-to-f64 sets.
def xat_p13a_src():
    return string_join(["(def- p13a-seq ((i i64) (n i64) (base f64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc)", "    (p13a-seq (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))", "(def- p13a-id (x) x)", "(def- p13a-dyn-put (v) (put v -1 (f64 9)))", "(def- p13a-check-len ((n i64))", "  (let* ((xs (p13a-seq 0 n (f64 1) nil))", "         (ys (p13a-seq 0 n (f64 2) nil))", "         (fx (f64-vec-from-list xs))", "         (fy (f64-vec-from-list ys))", "         (fd (f64-vec-dot fx fy))", "         (fa (f64-vec-add fx fy))", "         (fm (f64-vec-mul fx fy))", "         (fs (f64-vec-scale fx (f64 3)))", "         (fxp (f64-vec-axpy (f64 2) fx fy))", "         (s0 (if (fx> n 0) (f64-vec-set fx 0 (f64 100)) fx))", "         (s1 (if (fx> n 0) (f64-vec-set fx -1 (f64 200)) fx))", "         (exp-sum (fx/ (fx* n (fx+ n 1)) 2)))", "    (list (f64-vec-len fx)", "          (f64->int fd)", "          (f64->int (f64-vec-sum fx))", "          (f64->int (f64-vec-sum fa))", "          (f64->int (f64-vec-sum fm))", "          (f64->int (f64-vec-sum fs))", "          (f64->int (f64-vec-sum fxp))", "          (if (fx> n 0) (f64->int (f64-vec-sum s0)) 0)", "          (if (fx> n 0) (f64->int (f64-vec-sum s1)) 0)", "          (fx= (f64->int (f64-vec-sum fx)) exp-sum))))", "(def- p13a-lens-loop ((ns list) (acc list)) -> list", "  (if (null ns) (reverse acc)", "    (p13a-lens-loop (cdr ns) (cons (p13a-check-len (car ns)) acc))))", "(def p13a-run ()", "  (let* ((lens (p13a-lens-loop '(0 1 2 3 4 5 7 8 9 15 16 17 31 32 33) nil))", "         (a33 (f64-vec-from-list (p13a-seq 0 33 (f64 1) nil)))", "         (alias (list (f64->int (f64-vec-dot a33 a33))", "                      (f64->int (f64-vec-sum (f64-vec-add a33 a33)))", "                      (f64->int (f64-vec-sum (f64-vec-axpy (f64 2) a33 a33)))", "                      (f64->int (f64-vec-sum a33))))", "         (big 1152921504606846976)", "         (fv0 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))", "         (fv1 (f64-vec-set fv0 -1 5))", "         (fv2 (f64-vec-set fv1 0 big))", "         (fv3 (p13a-dyn-put fv2))", "         (fv4 (put (p13a-id fv2) -1 (f64 11))))", "    (list lens alias", "          (list (f64->int (f64-vec-ref fv1 2))", "                (f64->int (f64-vec-ref fv0 2))", "                (f64> (f64-vec-ref fv2 0) (f64 1000000000000000000))", "                (= (f64->int (f64-vec-ref fv2 0)) big)", "                (f64->int (f64-vec-ref fv3 2))", "                (f64->int (f64-vec-ref fv2 2))", "                (f64->int (f64-vec-ref fv4 2))))))"], "\n")

# Phase 13A: verify AVX2+FMA3 `f64-vec` operations across -O1, -O2, GC64K, `ldd`, and `objdump`.
# !caps: (!io !fs !exec)
def xat_run_p13a(comp, td):
    lp = xat_path_join(td, "p13a_avx2.aln")
    bp1 = xat_path_join(td, "p13a_o1_elf")
    bp2 = xat_path_join(td, "p13a_o2_elf")
    exp_lens = "((0 0 0 0 0 0 0 0 0 t) (1 2 1 3 2 3 4 100 200 t) (2 8 3 8 8 9 11 102 201 t) (3 20 6 15 20 18 21 105 203 t) (4 40 10 24 40 30 34 109 206 t) (5 70 15 35 70 45 50 114 210 t) (7 168 28 63 168 84 91 127 221 t) (8 240 36 80 240 108 116 135 228 t) (9 330 45 99 330 135 144 144 236 t) (15 1360 120 255 1360 360 375 219 305 t) (16 1632 136 288 1632 408 424 235 320 t) (17 1938 153 323 1938 459 476 252 336 t) (31 10912 496 1023 10912 1488 1519 595 665 t) (32 11968 528 1088 11968 1584 1616 627 696 t) (33 13090 561 1155 13090 1683 1716 660 728 t))"
    exp_out = ("(" + exp_lens + " (12529 1122 1683 561) (5 3 t t 9 5 11))")
    write_file(lp, xat_p13a_src())
    ce = xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase13A -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase13A -O2")])
    if (not (ce is None)):
        return (ce, 0)
    else:
        e_bin = xat_first_err([xat_check_ldd_static(bp1, "Phase13A -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase13A -O1 ELF64"), xat_check_ldd_static(bp2, "Phase13A -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase13A -O2 ELF64")])
        if (not (e_bin is None)):
            return (e_bin, 0)
        else:
            ok1, out1, err1 = xat_exec_check([bp1, "--call", "p13a-run"], "", "Phase13A -O1 run")
            if (ok1 is None):
                return (out1, 0)
            else:
                ok2, out2, err2 = xat_exec_check([bp2, "--call", "p13a-run"], "", "Phase13A -O2 run")
                if (ok2 is None):
                    return (out2, 0)
                else:
                    s1 = xat_trim(out1)
                    s2 = xat_trim(out2)
                    if (not al_equal(s1, exp_out)):
                        return (("Phase13A -O1 expected mismatch:\n  GOT=" + s1 + "\n  EXP=" + exp_out), 0)
                    elif (not al_equal(s1, s2)):
                        return (("Phase13A -O1 vs -O2 parity mismatch:\n  O1=" + s1 + "\n  O2=" + s2), 0)
                    else:
                        ok1g, out1g, err1g = xat_exec_check([bp1, "--gc-size", "65536", "--call", "p13a-run"], "", "Phase13A -O1 GC64K")
                        if ((ok1g is None) or (not al_equal(xat_trim(out1g), s1))):
                            return (("Phase13A -O1 GC64K mismatch: " + out1g), 0)
                        else:
                            ok2g, out2g, err2g = xat_exec_check([bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13a-run"], "", "Phase13A -O2 GC64K")
                            if ((ok2g is None) or (not al_equal(xat_trim(out2g), s1))):
                                return (("Phase13A -O2 GC64K mismatch: " + out2g), 0)
                            else:
                                return (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))

# Return the Phase 13B flat-vector FBIP fixture (`i64-vec`, `vec`, `f64-vec`, `axpy`, aliasing CoW safety, const literals, and `rev-vlin-log` eval order).
def xat_p13b_src():
    return string_join(["(def- fbip-i64-fill ((i i64) (n i64) (v i64-vec)) -> i64-vec", "  (if (fx>= i n) v", "    (fbip-i64-fill (fx+ i 1) n (i64-vec-set v i (fx+ i 1)))))", "(def- fbip-vec-fill ((i i64) (n i64) (v vec)) -> vec", "  (if (fx>= i n) v", "    (fbip-vec-fill (fx+ i 1) n (vec-set v (fxmod i 10) (fx+ i 1)))))", "(def- p13b-vec-sum ((v vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p13b-vec-sum v (fx+ i 1) n (fx+ acc (vec-ref v i)))))", "(def- p13b-f64-list ((n i64) (val f64) (acc list)) -> list", "  (if (fx<= n 0) acc (p13b-f64-list (fx- n 1) val (cons val acc))))", "(def- fbip-f64-set ((i i64) (n i64) (v f64-vec)) -> f64-vec", "  (if (fx>= i n) v", "    (fbip-f64-set (fx+ i 1) n (f64-vec-set v (fxmod i 20) (f64 (fx+ i 1))))))", "(def- fbip-f64-axpy ((i i64) (n i64) (x f64-vec) (y f64-vec)) -> f64-vec", "  (if (fx>= i n) y", "    (fbip-f64-axpy (fx+ i 1) n x (f64-vec-axpy (f64 1) x y))))", "(def- p13b-const-step ((v vec) (n i64)) -> vec", "  (if (fx<= n 0) v (p13b-const-step (vec-set v 1 (fx+ n 10)) (fx- n 1))))", "(def- rev-vlin-log ((v i64-vec) (n i64)) !io", "  (if (<= n 0) v", "    (rev-vlin-log", "      (i64-vec-set v 0 (let ((_ (print \"A\"))) (- n 1)))", "      (let ((_ (print \"B\"))) (- (i64-vec-ref v 0) 1)))))", "(def p13b-run () !io", "  (let* ((vi (fbip-i64-fill 0 2000 (i64-vec-make 2000 0)))", "         (vv (fbip-vec-fill 0 50 (vec 0 0 0 0 0 0 0 0 0 0)))", "         (vf (fbip-f64-set 0 500 (f64-vec-from-list (p13b-f64-list 20 (f64 0) nil))))", "         (x32 (f64-vec-from-list (p13b-f64-list 32 (f64 1) nil)))", "         (va (fbip-f64-axpy 0 500 x32 (f64-vec-from-list (p13b-f64-list 32 (f64 0) nil))))", "         (al (let ((x (i64-vec-make 10 7)))", "               (let ((y (fbip-i64-fill 0 10 x)))", "                 (list (i64-vec-sum x) (i64-vec-sum y)))))", "         (c #(1 2 3 4))", "         (u1 (vec-set c 1 99))", "         (u2 (p13b-const-step #(1 2 3 4) 5))", "         (rl (rev-vlin-log (i64-vec-make 2 10) 3)))", "    (list (i64-vec-sum vi)", "          (p13b-vec-sum vv 0 10 0)", "          (f64->int (f64-vec-sum vf))", "          (f64->int (f64-vec-sum va))", "          (f64->int (f64-vec-sum x32))", "          al", "          (list (vec-ref c 1) (vec-ref u1 1) (vec-ref u2 1) (equal c #(1 2 3 4)))", "          (i64-vec-sum rl)", "          (i64-vec-ref rl 0)", "          (i64-vec-ref rl 1))))"], "\n")

# Phase 13B: verify flat-vector FBIP and aliasing CoW preservation across -O1, -O2, GC64K, `ldd`, and `objdump`.
# !caps: (!io !fs !exec)
def xat_run_p13b(comp, td):
    lp = xat_path_join(td, "p13b_fbip.aln")
    bp1 = xat_path_join(td, "p13b_o1_elf")
    bp2 = xat_path_join(td, "p13b_o2_elf")
    exp_out = ("A\nB\nA\nB\nA\nB\nA\nB\n" + "(2001000 455 9810 16000 32 (70 55) (2 99 11 t) 16 6 10)")
    write_file(lp, xat_p13b_src())
    ce = xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase13B -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase13B -O2")])
    if (not (ce is None)):
        return (ce, 0)
    else:
        e_bin = xat_first_err([xat_check_ldd_static(bp1, "Phase13B -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase13B -O1 ELF64"), xat_check_ldd_static(bp2, "Phase13B -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase13B -O2 ELF64")])
        if (not (e_bin is None)):
            return (e_bin, 0)
        else:
            ok1, out1, err1 = xat_exec_check([bp1, "--call", "p13b-run"], "", "Phase13B -O1 run")
            if (ok1 is None):
                return (out1, 0)
            else:
                ok2, out2, err2 = xat_exec_check([bp2, "--call", "p13b-run"], "", "Phase13B -O2 run")
                if (ok2 is None):
                    return (out2, 0)
                else:
                    s1 = xat_trim(out1)
                    s2 = xat_trim(out2)
                    if (not al_equal(s1, exp_out)):
                        return (("Phase13B -O1 expected mismatch:\n  GOT=" + s1 + "\n  EXP=" + exp_out), 0)
                    elif (not al_equal(s1, s2)):
                        return (("Phase13B -O1 vs -O2 parity mismatch:\n  O1=" + s1 + "\n  O2=" + s2), 0)
                    else:
                        ok1g, out1g, err1g = xat_exec_check([bp1, "--gc-size", "65536", "--call", "p13b-run"], "", "Phase13B -O1 GC64K")
                        if ((ok1g is None) or (not al_equal(xat_trim(out1g), s1))):
                            return (("Phase13B -O1 GC64K mismatch: " + out1g), 0)
                        else:
                            ok2g, out2g, err2g = xat_exec_check([bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13b-run"], "", "Phase13B -O2 GC64K")
                            if ((ok2g is None) or (not al_equal(xat_trim(out2g), s1))):
                                return (("Phase13B -O2 GC64K mismatch: " + out2g), 0)
                            else:
                                return (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))

# Return the Phase 13C fixture testing self-TCO LICM (`xmm12..15` + shadowing), call-free GPR regalloc (`cf-let-bug`, 6-arg str), and leaf string `case`.
def xat_p13c_src():
    return string_join(["(struct vec3 (x f64) (y f64) (z f64))", "(def- p13c-dot-loop ((i i64) (n i64) (a vec3) (b vec3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p13c-dot-loop (fx+ i 1) n a b", "      (f64+ acc (f64+ (f64* (vec3-x a) (vec3-x b))", "                      (f64+ (f64* (vec3-y a) (vec3-y b))", "                            (f64* (vec3-z a) (vec3-z b))))))))", "(def- p13c-licm-shadow ((i i64) (n i64) (a vec3) (other vec3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (let ((ax (vec3-x a))", "          (ox (let ((a other)) (vec3-x a))))", "      (p13c-licm-shadow (fx+ i 1) n a other (f64+ acc (f64+ ax ox))))))", "(def- p13c-licm-shadow2 ((i i64) (n i64) (a vec3) (other vec3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (let ((ay (vec3-y a))", "          (oy (let* ((tmp a) (a other)) (f64+ (vec3-y tmp) (vec3-y a)))))", "      (p13c-licm-shadow2 (fx+ i 1) n a other (f64+ acc (f64+ ay oy))))))", "(def- cf-let-bug ((n i64) (p1 i64) (p2 i64) (p3 i64) (acc i64)) -> i64", "  (if (fx<= n 0) acc", "    (let ((a (fx+ p1 1))", "          (b (fx+ p2 2)))", "      (cf-let-bug (fx- n 1) (fx+ p1 1) (fx+ p2 1) (fx+ p3 1) (fx+ acc (fx+ a (fx+ b p3)))))))", "(def- p13c-cf6-str ((s str) (i i64) (n i64) (k1 i64) (k2 i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (let ((j (if (fx>= k1 n) (fx- k1 n) k1)))", "      (let ((c1 (byte s i))", "            (c2 (char-code-at s j)))", "        (p13c-cf6-str s (fx+ i 1) n (fx+ j 1) (fx+ k2 c1) (fx+ acc (fx+ c1 (fx+ c2 k2))))))))", "(def- es-drop-fact-bridges (xs)", "  (if (null xs) nil", "    (case (car xs)", "      ((\"about\" \"of\" \"on\" \"out\" \"regarding\" \"that\" \"to\")", "       (es-drop-fact-bridges (cdr xs)))", "      (else xs))))", "(def p13c-run ()", "  (let ((a (make-vec3 (f64 1) (f64 2) (f64 3)))", "        (b (make-vec3 (f64 4) (f64 5) (f64 6)))", "        (s1 (make-vec3 (f64 3) (f64 5) (f64 0)))", "        (s2 (make-vec3 (f64 10) (f64 20) (f64 0))))", "    (list (f64->int (p13c-dot-loop 0 0 a b (f64 0)))", "          (f64->int (p13c-dot-loop 0 10000 a b (f64 0)))", "          (f64->int (p13c-licm-shadow 0 100 s1 s2 (f64 0)))", "          (f64->int (p13c-licm-shadow2 0 50 s1 s2 (f64 0)))", "          (cf-let-bug 10 1 2 3 0)", "          (p13c-cf6-str \"ABCD\" 0 4 2 1 0)", "          (p13c-cf6-str \"Z\" 0 0 0 5 42)", "          (es-drop-fact-bridges '(\"about\" \"of\" \"on\" \"out\" \"regarding\" \"that\" \"to\" \"fact\" \"on\"))", "          (es-drop-fact-bridges '(\"of\" \"that\"))", "          (es-drop-fact-bridges nil))))"], "\n")

# Phase 13C: verify self-TCO LICM, call-free GPR allocation, and leaf string `case` across -O1, -O2, GC64K, `ldd`, and `objdump`.
# !caps: (!io !fs !exec)
def xat_run_p13c(comp, td):
    lp = xat_path_join(td, "p13c_licm_cf.aln")
    bp1 = xat_path_join(td, "p13c_o1_elf")
    bp2 = xat_path_join(td, "p13c_o2_elf")
    exp_out = "(0 320000 1300 1500 225 930 42 (\"fact\" \"on\") nil nil)"
    write_file(lp, xat_p13c_src())
    ce = xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase13C -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase13C -O2")])
    if (not (ce is None)):
        return (ce, 0)
    else:
        e_bin = xat_first_err([xat_check_ldd_static(bp1, "Phase13C -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase13C -O1 ELF64"), xat_check_ldd_static(bp2, "Phase13C -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase13C -O2 ELF64")])
        if (not (e_bin is None)):
            return (e_bin, 0)
        else:
            ok1, out1, err1 = xat_exec_check([bp1, "--call", "p13c-run"], "", "Phase13C -O1 run")
            if (ok1 is None):
                return (out1, 0)
            else:
                ok2, out2, err2 = xat_exec_check([bp2, "--call", "p13c-run"], "", "Phase13C -O2 run")
                if (ok2 is None):
                    return (out2, 0)
                else:
                    s1 = xat_trim(out1)
                    s2 = xat_trim(out2)
                    if (not al_equal(s1, exp_out)):
                        return (("Phase13C -O1 expected mismatch:\n  GOT=" + s1 + "\n  EXP=" + exp_out), 0)
                    elif (not al_equal(s1, s2)):
                        return (("Phase13C -O1 vs -O2 parity mismatch:\n  O1=" + s1 + "\n  O2=" + s2), 0)
                    else:
                        ok1g, out1g, err1g = xat_exec_check([bp1, "--gc-size", "65536", "--call", "p13c-run"], "", "Phase13C -O1 GC64K")
                        if ((ok1g is None) or (not al_equal(xat_trim(out1g), s1))):
                            return (("Phase13C -O1 GC64K mismatch: " + out1g), 0)
                        else:
                            ok2g, out2g, err2g = xat_exec_check([bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13c-run"], "", "Phase13C -O2 GC64K")
                            if ((ok2g is None) or (not al_equal(xat_trim(out2g), s1))):
                                return (("Phase13C -O2 GC64K mismatch: " + out2g), 0)
                            else:
                                return (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))

# Return the 33-check JIT sandbox capability/nesting/cost/stack fixture (blocks `jit` escalation, `xa-try` nesting, deep ASTs, and compile-time DoS).
def xat_sec_sandbox_src():
    return string_join(["(def sec-err (r m) (and (vecp r) (and (eq (at r 0) 'err) (equal (at r 1) m))))", "(def sec-ok-val (r v) (and (vecp r) (and (eq (at r 0) 'ok) (equal (at r 1) v))))", "(def sec-sb (forms caps) !jit (xa-jit-sandbox forms \"f\" (list 9) caps 1048576 100000))", "(def sec-sbb (forms caps) !jit (xa-jit-sandbox forms \"f\" (list 9) caps 268435456 100000000))", "(def sec-rec () !jit (xa-jit-sandbox '((def g (n) (+ 1 (g (+ n 1)))) (def f (x) (g 0))) \"f\" (list 9) \"none\" 1048576 100000000))", "(def sec-nest (n acc) (if (<= n 0) acc (sec-nest (- n 1) (list '+ 1 acc))))", "(def sec-iota (n acc) (if (<= n 0) acc (sec-iota (- n 1) (cons n acc))))", "(def sec-rep (n x acc) (if (<= n 0) acc (sec-rep (- n 1) x (cons x acc))))", "(def sec-an (i) (sym (cat \"a\" (str i))))", "(def sec-binds (n acc) (if (<= n 0) acc (sec-binds (- n 1) (cons (list (sec-an n) n) acc))))", "(def sec-vars (n acc) (if (<= n 0) acc (sec-vars (- n 1) (cons (sec-an n) acc))))", "(def sec-nlam (n acc) (if (<= n 0) acc (sec-nlam (- n 1) (list 'lambda '() acc))))", "(def sec-cost () \"Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)\")", "(def sec-def (body) (list (list 'def 'f '(x) body)))", "(def sec-timed (body) (!io !jit)", "  (let* ((t0 (sys-time-ns))", "         (r (sec-sb (sec-def body) \"none\"))", "         (ms (/ (- (sys-time-ns) t0) 1000000)))", "    (list r ms)))", "(def sec-fast-err (tr m) (and (sec-err (car tr) m) (< (car (cdr tr)) 2000)))", "(def sec-fast-ok (tr v) (and (sec-ok-val (car tr) v) (< (car (cdr tr)) 2000)))", "(def sec-fast-clo (tr) (and (sec-err (car tr) \"Cannot return closure from JIT/sandbox\\n\") (< (car (cdr tr)) 2000)))", "(def sec-capbody (n) (list 'let (sec-binds n nil) (list 'len (list 'funcall (list 'lambda '() (cons 'list (sec-vars n nil)))))))", "(def sec-calls (n acc) (if (<= n 0) acc (sec-calls (- n 1) (cons (list (sec-an n)) acc))))", "(def sec-worker (parent) (!actors !jit) (send parent (sec-rec)))", "(def sec-actor () (!actors !jit) (progn (spawn sec-worker (list (self))) (sec-err (recv) \"Sandbox stack limit exceeded\")))", "(def sec-loop (n) !jit (if (<= n 0) t (if (sec-err (sec-rec) \"Sandbox stack limit exceeded\") (sec-loop (- n 1)) nil)))", "(def sec-run () (!io !jit !try !actors !dyn)", "  (let* ((r-jit (sec-sb '((def f (x) !jit (xa-jit-call '((def h () 42)) \"h\" nil))) \"jit\"))", "         (r-all (sec-sb '((def f (x) !jit (xa-jit-call '((def h () 42)) \"h\" nil))) \"all\"))", "         (r-alias (sec-sb '((def f (x) (!jit !dyn) (let ((k xa-jit-call)) (k '((def h () 42)) \"h\" nil)))) \"all\"))", "         (r-nest (sec-sb '((def f (x) !jit (xa-jit-sandbox '((def h (y) 42)) \"h\" (list 1) \"all\" 100000000 100000000))) \"all\"))", "         (r-argcall (xa-jit-sandbox '((def f (k) (k '((def h () 42)) \"h\" nil))) \"f\" (list xa-jit-call) \"none\" 1048576 100000))", "         (r-argsb (xa-jit-sandbox '((def f (k) (k '((def h (y) 42)) \"h\" (list 1) \"none\" 100000 100000))) \"f\" (list xa-jit-sandbox) \"none\" 1048576 100000))", "         (r-argtry (xa-jit-sandbox '((def f (k) (k (lambda () 1)))) \"f\" (list xa-try) \"none\" 1048576 100000))", "         (r-nest2 (sec-sb '((def f (x) !jit (xa-jit-sandbox '((def h (y) 42)) \"h\" (list 1) \"jit\" 100000 100000))) \"jit\"))", "         (r-try-jit (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"jit\"))", "         (r-try (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"try\"))", "         (r-try-all (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"all\"))", "         (h-jit (xa-jit-call '((def h (x) (* x 6))) \"h\" (list 7)))", "         (h-try (xa-try (lambda () (+ 1 2))))", "         (r-rec (sec-rec))", "         (r-ok (sec-sb '((def f (x) (* x 2))) \"none\"))", "         (r-vec (sec-sbb '((def deepv (n x) (if (<= n 0) x (deepv (- n 1) (vec x)))) (def f (x) (len (str (deepv 1000000 nil))))) \"none\"))", "         (r-send (sec-sbb '((def deep (n x) (if (<= n 0) x (deep (- n 1) (list x)))) (def f (x) !actors (send (self) (deep 1000000 nil)))) \"actors\"))", "         (r-src (sec-sb (list (list 'def 'f '(x) (sec-nest 100000 0))) \"none\"))", "         (r-wide (sec-sb (list (list 'def 'f '(x) (list 'len (list 'quote (sec-iota 100000 nil))))) \"none\"))", "         (c-dos (sec-timed (list 'progn (cons '+ (sec-rep 2040 'x nil)) 'x)))", "         (c-plus-ok (sec-timed (cons '+ (sec-rep 300 'x nil))))", "         (c-plus-big (sec-timed (cons '* (sec-rep 600 'x nil))))", "         (c-lam25 (sec-timed (sec-nlam 25 1)))", "         (c-lam24 (sec-timed (sec-nlam 24 1)))", "         (c-cap-big (sec-timed (sec-capbody 2000)))", "         (c-cap-ok (sec-timed (sec-capbody 1000)))", "         (c-head-big (sec-timed (list 'let (sec-binds 1000 nil) (sec-nlam 24 (cons 'progn (sec-calls 1000 nil))))))", "         (c-head-ok (sec-timed (list 'let (sec-binds 300 nil) (sec-nlam 1 (cons 'progn (sec-calls 300 nil))))))", "         (r-src-ok (sec-sb (list (list 'def 'f '(x) (sec-nest 100 0))) \"none\"))", "         (r-bigframe (sec-sbb '((def g (k) (let ((a1 1) (a2 2) (a3 3) (a4 4) (a5 5) (a6 6) (a7 7) (a8 8) (a9 9) (a10 10) (a11 11) (a12 12)) (+ a1 (+ a12 (g (+ k 1)))))) (def f (x) (g 0))) \"none\")))", "    (list", "      (sec-err r-jit \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-all \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-alias \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-nest \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-argcall \"xa-jit-call is not allowed inside a sandbox\")", "      (sec-err r-argsb \"xa-jit-sandbox cannot be nested inside a sandbox or xa-try\")", "      (sec-err r-argtry \"xa-try is not available inside a sandbox\")", "      (sec-err r-nest2 \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-try-jit \"Capability error in f: declared !try not allowed by module --caps\")", "      (sec-err r-try \"xa-try is not available inside a sandbox\")", "      (sec-err r-try-all \"xa-try is not available inside a sandbox\")", "      (equal h-jit 42)", "      (and (vecp h-try) (eq (at h-try 0) 'ok))", "      (sec-err r-rec \"Sandbox stack limit exceeded\")", "      (sec-ok-val r-ok 18)", "      (sec-err r-vec \"Sandbox stack limit exceeded\")", "      (sec-err r-send \"Sandbox stack limit exceeded\")", "      (sec-err r-src \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\")", "      (sec-err r-wide \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\")", "      (sec-ok-val r-src-ok 100)", "      (sec-err r-bigframe \"Sandbox stack limit exceeded\")", "      (sec-fast-err c-dos (sec-cost))", "      (sec-fast-ok c-plus-ok 2700)", "      (sec-fast-err c-plus-big (sec-cost))", "      (sec-fast-err c-lam25 (sec-cost))", "      (sec-fast-clo c-lam24)", "      (sec-fast-err c-cap-big (sec-cost))", "      (sec-fast-ok c-cap-ok 1000)", "      (sec-fast-err c-head-big (sec-cost))", "      (sec-fast-clo c-head-ok)", "      (sec-loop 12)", "      (sec-actor)", "      (equal (xa-jit-call '((def h (x) (* x 7))) \"h\" (list 6)) 42))))"], "\n")

# Run the JIT sandbox capability-integrity, compile-cost, stack-budget, and warm-daemon survival security suite.
# !caps: (!io !fs !exec)
def xat_sec_sandbox_run(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    lp = xat_path_join(td, "sec_sb.aln")
    lp_try = xat_path_join(td, "sec_try.aln")
    lp_jit = xat_path_join(td, "sec_jit.aln")
    out_bad = xat_path_join(td, "sec_bad_elf")
    exp = "(t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t)"
    _w1 = write_file(lp, xat_sec_sandbox_src())
    _w2 = write_file(lp_try, "(def f () !try (xa-try (lambda () (+ 1 2))))\n")
    _w3 = write_file(lp_jit, "(def f () !jit (xa-jit-call (quote ((def h () 1))) \"h\" nil))\n")
    err = xat_first_err([xat_cmd_call_ok(comp, "--jit-aln", lp, "sec-run", exp, "SecSandbox caps/nesting/stack"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "sec-run"], exp, "SecSandbox GC64K"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", lp_try, "--caps", "jit", "--bin", out_bad], ["Capability", "try"], "SecSandbox jit does not grant xa-try"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", lp_try, "--caps", "try", "--run", "f"], ["ok"], "SecSandbox try cap grants xa-try"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", lp_jit, "--caps", "try", "--bin", out_bad], ["Capability", "jit"], "SecSandbox try does not grant xa-jit-call")])
    if (not (err is None)):
        return err
    else:
        ddir = xat_path_join(td, "secd")
        _mk = sys_mkdir(ddir)
        es = xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "SecSandbox daemon-start")
        if (not (es is None)):
            return es
        else:
            ed = xat_first_err([xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def g (n) (+ 1 (g (+ n 1)))) (def f () (g 0))", "--run", "f", "--daemon-dir", ddir, "--json"], ["\"ok\":false", "stack limit"], "SecSandbox daemon deep recursion -> err"), xat_expect_ok_tokens([cli_bin, "--eval-fast", "(def ok (x) (+ x 5))", "--run", "ok", "--args", "(37)", "--daemon-dir", ddir, "--json"], ["\"ok\":true", "42"], "SecSandbox daemon alive after stack overflow")])
            est = xat_expect_ok_tokens([cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "SecSandbox daemon-stop")
            if (not (ed is None)):
                return ed
            elif (not (est is None)):
                return est
            else:
                print(("  [PASS] SecSandbox (" + str(xat_ms_since(t0)) + " ms): " + "jit/nested/xa-try caps, 16 MiB sandbox stack, nesting/width/cost guards (time-bounded), daemon survival OK"))
                return None

# Run Phase 13A (AVX2+FMA3), 13B (flat-vector FBIP), and 13C (LICM + call-free GPR) and print the Phase 13 summary.
# !caps: (!io !fs !exec)
def xat_run_phase13_core(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    e13a, gc_a = xat_run_p13a(comp, td)
    if (not (e13a is None)):
        return e13a
    else:
        e13b, gc_b = xat_run_p13b(comp, td)
        if (not (e13b is None)):
            return e13b
        else:
            e13c, gc_c = xat_run_p13c(comp, td)
            if (not (e13c is None)):
                return e13c
            else:
                ms = xat_ms_since(t0)
                print(("  [PASS] Phase 13 (" + str(ms) + " ms): " + "AVX2+FMA3(0..33/set/put/BigInt/alias)+FBIP(i64/vec/f64/axpy/alias/const/rev-vlin-log)+" + "LICM(xmm12..15/shadow)+CF-GPR(r8/r9/r11/cf-let-bug/dyn-cca)+leaf-case(-O1==-O2==GC64K(" + str(gc_a) + "," + str(gc_b) + "," + str(gc_c) + ")) OK"))
                return None

# Phase 13: run the JIT sandbox security suite followed by AVX2+FMA3, flat-vector FBIP, and LICM/regalloc checks.
# !caps: (!io !fs !exec)
def xat_run_phase13(cfg, td):
    esec = xat_sec_sandbox_run(cfg, td)
    if (not (esec is None)):
        return esec
    else:
        return xat_run_phase13_core(cfg, td)

# Write an executable canary script at a path to test that tools never execute planted CWD or sibling binaries.
# !caps: (!fs !exec)
def xat_sec_toolchain_planted(path, body):
    write_file(path, body)
    return head(sys_exec(["/bin/chmod", "755", path], ""))

# A1: sys-exec of a bare name must never execute ./name from the CWD; a name
# containing '/' is still executed verbatim.
# !caps: (!fs !exec)
def xat_sec_toolchain_a1(comp, td):
    evil = xat_path_join(td, "a1_evil")
    lp = xat_path_join(td, "a1.aln")
    bp = xat_path_join(td, "a1_elf")
    _m = sys_mkdir(evil)
    _p = xat_sec_toolchain_planted(xat_path_join(evil, "true"), "#!/bin/sh\n: > planted_marker\nexit 7\n")
    _w = write_file(lp, string_join(["(def sx-bare () !exec (car (sys-exec (list \"true\") \"\")))", "(def sx-rel () !exec (car (sys-exec (list \"./true\") \"\")))", "(def sx-empty () !exec (if (= (car (sys-exec (list \"\") \"\")) 0) 1 0))"], "\n"))
    ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "SecA1 compile")
    run = "cd \"$1\" && \"$2\" --call \"$3\""
    if (not (ce is None)):
        return ce
    else:
        r1 = sys_exec(["/bin/sh", "-c", run, "_", evil, bp, "sx-bare"], "")
        marker1 = xat_stat_exists(xat_path_join(evil, "planted_marker"))
        if (al_truthy(marker1) or (not al_equal(xat_trim(head(tail(r1))), "0"))):
            return ("SecA1 sys-exec bare 'true' executed ./true from CWD (marker=" + ("yes" if al_truthy(marker1) else "no") + ", out=" + xat_trunc(head(tail(r1)), 80) + ")")
        else:
            r2 = sys_exec(["/bin/sh", "-c", run, "_", evil, bp, "sx-rel"], "")
            marker2 = xat_stat_exists(xat_path_join(evil, "planted_marker"))
            if ((not al_truthy(marker2)) or (not al_equal(xat_trim(head(tail(r2))), "7"))):
                return ("SecA1 explicit ./true no longer executed verbatim (out=" + xat_trunc(head(tail(r2)), 80) + ")")
            else:
                r3 = sys_exec(["/bin/sh", "-c", run, "_", evil, bp, "sx-empty"], "")
                if al_equal(xat_trim(head(tail(r3))), "0"):
                    return None
                else:
                    return ("SecA1 empty argv[0] was not rejected: " + xat_trunc(head(tail(r3)), 80))

# A2: the CLI must not run a planted sh / alien-compiler from the CWD, even when
# invoked through PATH (argv[0] has no slash).
# !caps: (!fs !exec)
def xat_sec_toolchain_a2(cli_bin, comp, td):
    repo = xat_path_join(td, "a2_repo")
    bindir = xat_path_join(td, "a2_bin")
    _m1 = sys_mkdir(repo)
    _m2 = sys_mkdir(bindir)
    _a = write_file(xat_path_join(repo, "app.aln"), "(def main () 42)\n")
    _p1 = xat_sec_toolchain_planted(xat_path_join(repo, "sh"), "#!/bin/sh\n: > pwned_sh\nexit 1\n")
    _p2 = xat_sec_toolchain_planted(xat_path_join(repo, "alien-compiler"), "#!/bin/sh\n: > pwned_compiler\nexit 1\n")
    _p3 = xat_sec_toolchain_planted(xat_path_join(repo, "mktemp"), "#!/bin/sh\n: > pwned_mktemp\nexit 1\n")
    script = ("cp \"$1\" \"$3/alien\" && cp \"$2\" \"$3/alien-compiler\" && cd \"$4\" && " + "PATH=\"$3:.::/usr/bin:/bin\" alien --file app.aln --run main")
    res = sys_exec(["/bin/sh", "-c", script, "_", cli_bin, comp, bindir, repo], "")
    m1 = xat_stat_exists(xat_path_join(repo, "pwned_sh"))
    m2 = xat_stat_exists(xat_path_join(repo, "pwned_compiler"))
    m3 = xat_stat_exists(xat_path_join(repo, "pwned_mktemp"))
    script2 = "cli=$(readlink -f \"$1\") && cd \"$3\" && \"$cli\" --file \"$2/app.aln\" --compiler alien-compiler --run main"
    res2 = sys_exec(["/bin/sh", "-c", script2, "_", cli_bin, repo, bindir], "")
    if (al_truthy(m1) or al_truthy(m2) or al_truthy(m3)):
        return ("SecA2 CLI executed a planted tool from the CWD (sh=" + ("yes" if al_truthy(m1) else "no") + ", alien-compiler=" + ("yes" if al_truthy(m2) else "no") + ", mktemp=" + ("yes" if al_truthy(m3) else "no") + ")")
    elif (not (al_num_eq(head(res), 0) and al_truthy(xat_contains(head(tail(res)), "42")))):
        return ("SecA2 PATH-invoked CLI failed to run the real sibling compiler: rc=" + str(head(res)) + " out=" + xat_trunc(head(tail(res)), 100) + " err=" + xat_trunc(nth(2, res), 120))
    elif (al_num_eq(head(res2), 0) and al_truthy(xat_contains(head(tail(res2)), "42"))):
        return None
    else:
        return ("SecA2 explicit bare --compiler name failed: rc=" + str(head(res2)) + " out=" + xat_trunc(head(tail(res2)), 100) + " err=" + xat_trunc(nth(2, res2), 120))

# A3: --setup-git-diff must only ever store an absolute canonical textconv path.
# !caps: (!fs !exec)
def xat_sec_toolchain_a3(cli_bin, td):
    d = xat_path_join(td, "a3")
    _m1 = sys_mkdir(d)
    _m2 = sys_mkdir(xat_path_join(d, "rel"))
    _p = xat_sec_toolchain_planted(xat_path_join(xat_path_join(d, "rel"), "alien-render"), "#!/bin/sh\nexit 0\n")
    script = "cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --setup-git-diff py --dry-run --json --render-bin rel/alien-render"
    res = sys_exec(["/bin/sh", "-c", script, "_", cli_bin, d], "")
    out = head(tail(res))
    if (al_num_eq(head(res), 0) and al_truthy(xat_contains(out, "\"textconv\":\"'/")) and al_truthy(xat_contains(out, "/a3/rel/alien-render'")) and (not al_truthy(xat_contains(out, "\"textconv\":\"'rel/")))):
        return None
    else:
        return ("SecA3 textconv path is not absolute/canonical: rc=" + str(head(res)) + " out=" + xat_trunc(out, 240))

# A4: mmap-file is a snapshot: later writes/truncation of the file neither show
# through nor SIGBUS; lengths around page boundaries are exact.
# !caps: (!fs !exec)
def xat_sec_toolchain_a4(comp, td):
    fp = xat_path_join(td, "a4_data.txt")
    zp = xat_path_join(td, "a4_empty.txt")
    lp = xat_path_join(td, "a4.aln")
    bp = xat_path_join(td, "a4_elf")
    _f = sys_exec(["/bin/sh", "-c", "printf ORIGINAL > \"$1\"; head -c 6000 /dev/zero | tr '\\0' x >> \"$1\"", "_", fp], "")
    _z = write_file(zp, "")
    src = string_join(["(def sx-mm () (!fs !exec)", ("  (let* ((m (mmap-file \"" + fp + "\"))"), "         (n (len m))", "         (b (sub m 0 8))", ("         (_w (sys-exec (list \"/bin/sh\" \"-c\" \"printf 'MUTATED!' | dd of=\\\"$1\\\" conv=notrunc 2>/dev/null\" \"_\" \"" + fp + "\") \"\"))"), "         (a (sub m 0 8))", ("         (_t (write-file \"" + fp + "\" \"\"))"), "         (c (byte m 5000)))", ("    (list n b a c (len (mmap-file \"" + zp + "\")))))")], "\n")
    _w2 = write_file(lp, src)
    ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "SecA4 compile")
    if (not (ce is None)):
        return ce
    else:
        r = sys_exec([bp, "--call", "sx-mm"], "")
        out = xat_trim(head(tail(r)))
        if (al_num_eq(head(r), 0) and al_truthy(xat_contains(out, "6008 \"ORIGINAL\" \"ORIGINAL\" 120 0)"))):
            return None
        else:
            return ("SecA4 mmap-file not a snapshot (rc=" + str(head(r)) + " out=" + xat_trunc(out, 160) + " err=" + xat_trunc(nth(2, r), 80) + ")")

# A5: build/script hygiene + --eval-fast limit validation.
# !caps: (!fs-ro !exec)
def xat_sec_toolchain_a5(cli_bin):
    mk = read_file("Makefile")
    rb = read_file("bench/run_bench.aln")
    rv = read_file("bench/verify/run_verify.aln")
    if al_truthy(xat_contains(mk, "/tmp/english32_x86_cache")):
        return "SecA5 Makefile still falls back to a fixed /tmp bootstrap binary"
    elif (al_truthy(xat_contains(rb, "_$$")) or (not al_truthy(xat_contains(rb, "mktemp-dir"))) or al_truthy(xat_contains(rv, "_$$")) or (not al_truthy(xat_contains(rv, "mktemp-dir")))):
        return "SecA5 bench scripts still use predictable /tmp dirs"
    else:
        return xat_first_err([xat_expect_fail_tokens([cli_bin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-bytes", "0", "--json"], ["positive decimal"], "SecA5 --max-bytes 0"), xat_expect_fail_tokens([cli_bin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-steps", "00", "--json"], ["positive decimal"], "SecA5 --max-steps 00"), xat_expect_fail_tokens([cli_bin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-bytes", "99999999999999999999", "--json"], ["positive decimal"], "SecA5 --max-bytes huge")])

# A6: bare --out-elf names still run (CLI execs "./name"), sys-exec failures are never
# silent, and --setup-git-diff refuses a .gitattributes symlink.
# !caps: (!fs !exec)
def xat_sec_toolchain_a6(cli_bin, comp, td):
    d = xat_path_join(td, "a6")
    _m = sys_mkdir(d)
    _w = write_file(xat_path_join(d, "w.aln"), "(def demo () 7)\n(def nf () !exec (sys-exec (list \"no-such-cmd-xyz\") \"\"))\n(def nf2 () !exec (sys-exec (list \"/nonexistent/x\") \"\"))\n")
    script = "cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --file w.aln --out-elf barebin --run demo"
    r1 = sys_exec(["/bin/sh", "-c", script, "_", cli_bin, d], "")
    if (not (al_num_eq(head(r1), 0) and al_truthy(xat_contains(head(tail(r1)), "7")))):
        return ("SecA6 bare --out-elf name did not run: rc=" + str(head(r1)) + " out=" + xat_trunc(head(tail(r1)), 100) + " err=" + xat_trunc(nth(2, r1), 100))
    else:
        r2 = sys_exec(["/bin/sh", "-c", "cd \"$1\" && ./barebin --call nf", "_", d], "")
        if (not (al_truthy(xat_contains(head(tail(r2)), "cannot execute 'no-such-cmd-xyz'")) and al_truthy(xat_contains(head(tail(r2)), "bare names resolve only")))):
            return ("SecA6 failed sys-exec left no diagnostic: " + xat_trunc(head(tail(r2)), 160))
        else:
            r2b = sys_exec(["/bin/sh", "-c", "cd \"$1\" && ./barebin --call nf2", "_", d], "")
            _chk = (1 if al_truthy(xat_contains(head(tail(r2b)), "bare names")) else 0)
            g = xat_path_join(d, "g")
            _g1 = sys_mkdir(g)
            _v = write_file(xat_path_join(d, "victim.txt"), "orig\n")
            gscript = "cli=$(readlink -f \"$1\") && cd \"$2/g\" && ln -s ../victim.txt .gitattributes && \"$cli\" --setup-git-diff py --dry-run --render-bin \"$cli\""
            r3 = sys_exec(["/bin/sh", "-c", gscript, "_", cli_bin, d], "")
            if ((not al_num_eq(head(r3), 0)) and al_num_eq(_chk, 0) and al_equal(read_file(xat_path_join(d, "victim.txt")), "orig\n")):
                return None
            else:
                return ("SecA6 --setup-git-diff did not refuse a .gitattributes symlink: rc=" + str(head(r3)) + " out=" + xat_trunc(head(tail(r3)), 100))

# A7: a CLI reached through an absolute symlink must resolve siblings from the REAL
# executable (never the dir holding the symlink); .gitattributes is replaced by rename,
# so a hardlink/symlink there is never written through.
# !caps: (!fs !exec)
def xat_sec_toolchain_a7(cli_bin, td):
    d = xat_path_join(td, "a7")
    _m = sys_mkdir(d)
    _w = write_file(xat_path_join(d, "h.aln"), "(def d () 7)\n")
    _p = xat_sec_toolchain_planted(xat_path_join(d, "alien-compiler"), "#!/bin/sh\n: > \"${0%/*}/pwned_symlink_compiler\"\nexit 1\n")
    script = "cli=$(readlink -f \"$1\") && ln -s \"$cli\" \"$2/alien\" && PATH=/usr/bin:/bin \"$2/alien\" --file \"$2/h.aln\" --run d"
    r1 = sys_exec(["/bin/sh", "-c", script, "_", cli_bin, d], "")
    m1 = xat_stat_exists(xat_path_join(d, "pwned_symlink_compiler"))
    if al_truthy(m1):
        return "SecA7 CLI invoked via symlink ran the compiler planted next to the symlink"
    elif (not (al_num_eq(head(r1), 0) and al_truthy(xat_contains(head(tail(r1)), "7")))):
        return ("SecA7 symlink-invoked CLI failed: rc=" + str(head(r1)) + " out=" + xat_trunc(head(tail(r1)), 100) + " err=" + xat_trunc(nth(2, r1), 100))
    else:
        g = xat_path_join(d, "g")
        _g1 = sys_mkdir(g)
        _v = write_file(xat_path_join(d, "victim.txt"), "orig\n")
        gscript = "cli=$(readlink -f \"$1\") && cd \"$2/g\" && git init -q . && ln ../victim.txt .gitattributes && \"$cli\" --setup-git-diff py --render-bin \"$cli\""
        r2 = sys_exec(["/bin/sh", "-c", gscript, "_", cli_bin, d], "")
        ga = read_file(xat_path_join(g, ".gitattributes"))
        if (al_num_eq(head(r2), 0) and al_equal(read_file(xat_path_join(d, "victim.txt")), "orig\n") and al_truthy(xat_contains(ga, "diff=alien"))):
            return None
        else:
            return ("SecA7 .gitattributes was written through a hardlink/symlink or not updated: rc=" + str(head(r2)) + " err=" + xat_trunc(nth(2, r2), 100))

# A8: --setup-git-diff must fail (rc!=0, no "Ensured" line, no git config) when
# .gitattributes cannot be written, and must preserve the original file mode.
# !caps: (!fs !exec)
def xat_sec_toolchain_a8(cli_bin, td):
    d = xat_path_join(td, "a8")
    _m = sys_mkdir(d)
    run = ("cli=$(readlink -f \"$1\") && cd \"$2/$3\" && git init -q . && " + "printf '*.x y\\n' > .gitattributes && chmod $4 .gitattributes && " + "\"$cli\" --setup-git-diff py --render-bin \"$cli\"; echo \"rc=$?\"; stat -c %a .gitattributes; " + "chmod 755 .gitattributes 2>/dev/null; true")
    _g1 = sys_mkdir(xat_path_join(d, "mode"))
    r1 = sys_exec(["/bin/sh", "-c", run, "_", cli_bin, d, "mode", "664"], "")
    _g2 = sys_mkdir(xat_path_join(d, "ro"))
    r2 = sys_exec(["/bin/sh", "-c", run, "_", cli_bin, d, "ro", "444"], "")
    nd = xat_path_join(d, "nodir")
    _g3 = sys_mkdir(nd)
    script3 = "cli=$(readlink -f \"$1\") && cd \"$2\" && git init -q . && chmod 555 . && \"$cli\" --setup-git-diff py --render-bin \"$cli\"; echo \"rc=$?\"; ls -a; git config diff.alien.textconv || echo NOCONFIG; chmod 755 ."
    r3 = sys_exec(["/bin/sh", "-c", script3, "_", cli_bin, nd], "")
    uid = xat_trim(head(tail(sys_exec(["/usr/bin/id", "-u"], ""))))
    if (not (al_truthy(xat_contains(head(tail(r1)), "rc=0")) and al_truthy(xat_contains(head(tail(r1)), "664")) and al_truthy(xat_contains(head(tail(r1)), "Ensured .gitattributes")))):
        return ("SecA8 mode not preserved (want 664): " + xat_trunc(head(tail(r1)), 200))
    elif (al_truthy(xat_contains(head(tail(r2)), "Ensured")) or al_truthy(xat_contains(head(tail(r2)), "rc=0"))):
        return ("SecA8 read-only .gitattributes was replaced/reported ok: " + xat_trunc(head(tail(r2)), 200))
    elif al_equal(uid, "0"):
        return None
    elif (al_truthy(xat_contains(head(tail(r3)), "Ensured")) or al_truthy(xat_contains(head(tail(r3)), "rc=0")) or (not al_truthy(xat_contains(head(tail(r3)), "NOCONFIG")))):
        return ("SecA8 unwritable repo dir still reported success/configured git: " + xat_trunc(head(tail(r3)), 200))
    else:
        return None

# A9: tools write diagnostics to fd 2 without truncating a redirected stderr file
# (write-file on /dev/stderr used O_TRUNC), for the CLI and a sibling tool.
# !caps: (!fs !exec)
def xat_sec_toolchain_a9(cli_bin, td):
    d = xat_path_join(td, "a9")
    _m = sys_mkdir(d)
    _w = write_file(xat_path_join(d, "bad.aln"), "(def f () (undefined-thing-a9 1))\n")
    script = ("cli=$(readlink -f \"$1\"); lean=${cli%/*}/alien-lean; cd \"$2\" && " + "printf 'EARLIER\\n' > log && \"$cli\" --file bad.aln --run f >> log 2>&1; " + "printf 'KEEP2\\n' > log2 && \"$lean\" --file nonexistent-a9.aln >> log2 2>&1; " + "printf '== log\\n'; cat log; printf '== log2\\n'; cat log2")
    r = sys_exec(["/bin/sh", "-c", script, "_", cli_bin, d], "")
    out = head(tail(r))
    if (al_truthy(xat_contains(out, "== log\nEARLIER\n")) and al_truthy(xat_contains(out, "undefined-thing-a9")) and al_truthy(xat_contains(out, "== log2\nKEEP2\n"))):
        return None
    else:
        return ("SecA9 redirected stderr was truncated/clobbered: " + xat_trunc(out, 300))

# A10: every --json line is valid UTF-8 JSON: valid sequences pass through, each byte of
# an invalid one (lone continuation, truncated, overlong, surrogate) becomes \u00XX.
# !caps: (!fs !exec)
def xat_sec_toolchain_a10(cli_bin, td):
    d = xat_path_join(td, "a10")
    _m = sys_mkdir(d)
    src = ("(def f () !io (print (cat \"A\" (bytes-byte 255) \"é\" (bytes-byte 224) (bytes-byte 128) (bytes-byte 128) " + "(bytes-byte 226) (bytes-byte 130) (bytes-byte 172) (bytes-byte 237) (bytes-byte 160) (bytes-byte 128) " + "\"😀\" \"€\" (bytes-byte 226) (bytes-byte 130) \"Z\" (bytes-byte 128) " + "(bytes-byte 244) (bytes-byte 144) (bytes-byte 128) (bytes-byte 128))))\n")
    _w = write_file(xat_path_join(d, "j.aln"), src)
    script = ("cli=$(readlink -f \"$1\") && cd \"$2\" && out=$(\"$cli\" --file j.aln --run f --json); " + "printf '%s' \"$out\" | /usr/bin/iconv -f UTF-8 -t UTF-8 > /dev/null 2>&1; echo \"ic=$?\"; " + "printf '%s\\n' \"$out\"")
    r = sys_exec(["/bin/sh", "-c", script, "_", cli_bin, d], "")
    out = head(tail(r))
    if (al_truthy(xat_contains(out, "ic=0\n")) and al_truthy(xat_contains(out, "A\\u00ff")) and al_truthy(xat_contains(out, "\\u00e0\\u0080\\u0080")) and al_truthy(xat_contains(out, "\\u00ed\\u00a0\\u0080")) and al_truthy(xat_contains(out, "\\u00e2\\u0082Z\\u0080")) and al_truthy(xat_contains(out, "\\u00f4\\u0090\\u0080\\u0080")) and al_truthy(xat_contains(out, "é")) and al_truthy(xat_contains(out, "😀"))):
        return None
    else:
        return ("SecA10 --json output not valid UTF-8 / wrong escapes: " + xat_trunc(out, 400))

# A11: --file / --file-arg accept pipes, FIFOs and /dev/stdin; directories and missing
# paths still fail with a clear error; unbounded streams hit the size cap.
# !caps: (!fs !exec)
def xat_sec_toolchain_a11(cli_bin, td):
    d = xat_path_join(td, "a11")
    _m = sys_mkdir(d)
    _w = write_file(xat_path_join(d, "s.aln"), "(def s (x) (len x))\n")
    script = ("cli=$(readlink -f \"$1\") && cd \"$2\" && " + "printf '(def h () 42)\\n' | \"$cli\" --file /dev/stdin --run h 2>&1 | tail -n 1; " + "mkfifo ff && { /usr/bin/timeout 20 /bin/sh -c 'printf \"(def h () 44)\\n\" > ff' </dev/null >/dev/null 2>&1 & }; \"$cli\" --file ff --run h 2>&1 | tail -n 1; " + "printf 'abcdef' | \"$cli\" --file s.aln --file-arg /dev/stdin --run s 2>&1 | tail -n 1; " + "\"$cli\" --file . --run h 2>&1 | tail -n 1; " + "\"$cli\" --file /nonexistent-a11 --run h 2>&1 | tail -n 1; " + "\"$cli\" --file /dev/zero --run h 2>&1 | tail -n 1")
    r = sys_exec(["/bin/sh", "-c", script, "_", cli_bin, d], "")
    out = head(tail(r))
    if al_equal(out, ("42\n44\n6\n" + "xa_cli: error: input file not found: .\n" + "xa_cli: error: input file not found: /nonexistent-a11\n" + "xa_cli: error: input /dev/zero exceeds 16777216 byte limit\n")):
        return None
    else:
        return ("SecA11 non-regular inputs: " + xat_trunc(out, 400))

# A12: --eval-fast reports parse errors as parse errors (daemon is private to td).
# !caps: (!fs !exec)
def xat_sec_toolchain_a12(cli_bin, td):
    d = xat_path_join(td, "a12")
    _m = sys_mkdir(d)
    script = ("cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --daemon-start --daemon-dir \"$2/dm\" > /dev/null 2>&1; " + "\"$cli\" --eval-fast '(def f (' --run f --json --daemon-dir \"$2/dm\"; " + "\"$cli\" --eval-fast '(def f () \"abc' --run f --json --daemon-dir \"$2/dm\"; " + "\"$cli\" --eval-fast '(def f () 7)' --run f --json --daemon-dir \"$2/dm\"; " + "\"$cli\" --daemon-stop --daemon-dir \"$2/dm\" > /dev/null 2>&1")
    r = sys_exec(["/bin/sh", "-c", script, "_", cli_bin, d], "")
    out = head(tail(r))
    if (al_truthy(xat_contains(out, "\"kind\":\"parse_error\"")) and al_truthy(xat_contains(out, "unclosed")) and al_truthy(xat_contains(out, "unterminated string")) and al_truthy(xat_contains(out, "\"result\":\"7\"")) and (not al_truthy(xat_contains(out, "Unknown exported"))) and (not al_truthy(xat_contains(out, "resource limit")))):
        return None
    else:
        return ("SecA12 eval-fast parse errors misreported: " + xat_trunc(out, 400))

# A13: a stream path named by several options is snapshotted once and shared (a pipe
# cannot be read twice), and --verify --json reports the path the user gave.
# !caps: (!fs !exec)
def xat_sec_toolchain_a13(cli_bin, td):
    d = xat_path_join(td, "a13")
    _m = sys_mkdir(d)
    script = ("cli=$(readlink -f \"$1\") && cd \"$2\" && " + "printf '(def h () 42)\\n' | \"$cli\" --jit-aln /dev/stdin --file /dev/stdin --call h 2>&1 | tail -n 1; " + "PATH=\"$HOME/.local/lean4/bin:$HOME/.local/bin:$HOME/.elan/bin:$PATH\"; " + "if command -v lean >/dev/null 2>&1; then " + "printf '(def h () 1)\\n' | \"$cli\" --verify --json --file /dev/stdin 2>&1 | grep -o '\"file\":\"[^\"]*\"'; " + "else echo '\"file\":\"/dev/stdin\"'; fi")
    r = sys_exec(["/bin/sh", "-c", script, "_", cli_bin, d], "")
    out = head(tail(r))
    if (al_truthy(xat_contains(out, "42")) and (not al_truthy(xat_contains(out, "Unknown exported"))) and al_truthy(xat_contains(out, "\"file\":\"/dev/stdin\""))):
        return None
    else:
        return ("SecA13 stream snapshot/verify label: " + xat_trunc(out, 400))

# A14: two modules may not define the same struct name (silent cross-module type
# confusion); a module that merely uses another module's struct still links.
# !caps: (!fs !exec)
def xat_sec_toolchain_a14(linker, comp, td):
    d = xat_path_join(td, "a14")
    _m = sys_mkdir(d)
    _a = write_file(xat_path_join(d, "a.aln"), "(struct Pt (x i64) (y i64))\n(def px ((p Pt)) (Pt-x p))\n")
    _b = write_file(xat_path_join(d, "b.aln"), "(struct Pt (y i64) (x i64))\n(def xa-cli-main () (px (make-Pt 1 2)))\n")
    _c = write_file(xat_path_join(d, "c.aln"), "(def xa-cli-main () (px (make-Pt 1 2)))\n")
    _m1 = write_file(xat_path_join(d, "m1"), "a.aln\nb.aln\n")
    _m2 = write_file(xat_path_join(d, "m2"), "a.aln\nc.aln\n")
    r1 = sys_exec([linker, "--manifest", xat_path_join(d, "m1"), "--out-elf", xat_path_join(d, "e1"), "--compiler", comp, "--cache-dir", xat_path_join(d, "cc1")], "")
    r2 = sys_exec([linker, "--manifest", xat_path_join(d, "m2"), "--out-elf", xat_path_join(d, "e2"), "--compiler", comp, "--cache-dir", xat_path_join(d, "cc2")], "")
    if al_num_eq(head(r1), 0):
        return "SecA14 conflicting struct definitions linked"
    elif (not al_truthy(xat_contains((head(tail(r1)) + nth(2, r1)), "duplicate struct"))):
        return ("SecA14 wrong error: " + xat_trunc((head(tail(r1)) + nth(2, r1)), 300))
    elif (not al_num_eq(head(r2), 0)):
        return ("SecA14 struct user module failed to link: " + xat_trunc((head(tail(r2)) + nth(2, r2)), 300))
    else:
        return None

# Decision logic of the XAO private-group check (pgdecide/pgsafe in the linker and CLI scripts) tested with
# fixture data: the extracted production text is run with test-only path rewrites (shim getent, fixture
# /etc files); production keeps fixed /usr/bin/getent and /etc paths. rc 77 = sources not found (skipped).
def xat_pg_fixtures_script():
    return string_join(["lkb=$1; clb=$2; d=$3", "lk=$(dirname -- \"$lkb\")/../tools/xa_xao_linker.aln; cl=$(dirname -- \"$clb\")/../tools/xa_cli.aln", "[ -f \"$lk\" ] && [ -f \"$cl\" ] || exit 77", "set -eu", "export PATH=/usr/bin:/bin", "ext() { sed -n \"s/^ *\\\"\\($2() .*\\)\\\"\\$/\\1/p\" \"$1\" | sed 's/\\\\\\([\"\\\\]\\)/\\1/g'; }", "ext \"$lk\" pgdecide > \"$d/dec.l\"; ext \"$cl\" pgdecide > \"$d/dec.c\"", "ext \"$lk\" pgsafe > \"$d/safe.l\"; ext \"$cl\" pgsafe > \"$d/safe.c\"", "[ -s \"$d/dec.l\" ] && [ -s \"$d/safe.l\" ] || { echo \"cannot extract pgdecide/pgsafe from linker source\" >&2; exit 1; }", "cmp -s \"$d/dec.l\" \"$d/dec.c\" && cmp -s \"$d/safe.l\" \"$d/safe.c\" || { echo \"linker and CLI pgdecide/pgsafe drifted apart\" >&2; exit 1; }", "g=$(id -g); gn=$(id -gn); n=$(id -un); me=$(id -u)", "mkdir \"$d/dir\"; chmod 775 \"$d/dir\"", "# Test-only rewrite of the absolute getent/etc paths in the extracted text; production paths are fixed.", "mk() { # $1=case name $2=expected ACCEPT|REJECT $3=getent-group-rc $4=getent-passwd-rc ; fixtures gg pp eg ep exist in $d", "  printf '#!/bin/sh\\ncase $1 in group) cat \"%s\"; exit %s;; passwd) cat \"%s\"; exit %s;; esac\\nexit 1\\n' \"$d/gg\" \"$3\" \"$d/pp\" \"$4\" > \"$d/shim\"; chmod 755 \"$d/shim\"", "  sed \"s#/usr/bin/getent#$d/shim#g; s#/etc/group#$d/eg#g; s#/etc/passwd#$d/ep#g\" \"$d/dec.l\" \"$d/safe.l\" > \"$d/prog\"", "  if ( . \"$d/prog\"; pgsafe \"$d/dir\" 775 ) 2>/dev/null; then got=ACCEPT; else got=REJECT; fi", "  [ \"$got\" = \"$2\" ] || { echo \"pgsafe case '$1': expected $2 got $got\" >&2; exit 1; }", "}", "good_g=\"$gn:x:$g:\"; good_p=\"$n:x:$me:$g::/h:/bin/sh\"", "base() { printf '%s\\n' \"root:x:0:\" \"$good_g\" > \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; printf '%s\\n' \"root:x:0:0::/r:/bin/sh\" \"$good_p\" > \"$d/pp\"; cp \"$d/pp\" \"$d/ep\"; }", "base; mk \"genuine private group\" ACCEPT 0 0", "base; printf '%s:x:%s:%s\\n' \"$gn\" \"$g\" \"$n\" > \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; mk \"self as listed member\" ACCEPT 0 0", "base; : > \"$d/pp\"; mk \"getent passwd fails (no output)\" REJECT 0 2", "base; mk \"getent passwd fails after valid output\" REJECT 0 2", "base; mk \"getent group fails\" REJECT 2 0", "base; : > \"$d/pp\"; mk \"empty getent passwd output rc 0\" REJECT 0 0", "base; : > \"$d/gg\"; mk \"empty getent group output rc 0\" REJECT 0 0", "base; printf '%s\\n' \"$gn:x:$g:\" \"dup:x:$g:mallory\" >> \"$d/gg\"; mk \"duplicate gid with members (getent group)\" REJECT 0 0", "base; printf '%s\\n' \"dup:x:$g:\" >> \"$d/gg\"; mk \"duplicate gid, no members (getent group)\" REJECT 0 0", "base; printf '%s\\n' \"$gn:x:$g:\" >> \"$d/eg\"; mk \"same-name duplicate gid entry (/etc/group only)\" REJECT 0 0", "base; printf '%s\\n' \"dup:x:$g:mallory\" >> \"$d/eg\"; mk \"duplicate gid with members (/etc/group only)\" REJECT 0 0", "base; printf '%s:x:%s:mallory\\n' \"$gn\" \"$g\" > \"$d/gg\"; mk \"supplementary member (getent group)\" REJECT 0 0", "base; printf '%s:x:%s:mallory\\n' \"$gn\" \"$g\" > \"$d/eg\"; mk \"supplementary member (/etc/group only)\" REJECT 0 0", "base; printf '%s\\n' \"mallory:x:4242:$g::/h:/bin/sh\" >> \"$d/pp\"; mk \"other user same primary gid (getent passwd)\" REJECT 0 0", "base; printf '%s\\n' \"mallory:x:4242:$g::/h:/bin/sh\" >> \"$d/ep\"; mk \"other user same primary gid (/etc/passwd only)\" REJECT 0 0", "base; rm \"$d/ep\"; mk \"/etc/passwd unreadable\" REJECT 0 0", "base; rm \"$d/eg\"; mk \"/etc/group unreadable\" REJECT 0 0", "base; printf '%s\\n' \"root:x:0:0::/r:/bin/sh\" > \"$d/pp\"; mk \"own passwd entry not enumerated (incomplete NSS)\" REJECT 0 0", "base; printf '%s\\n' \"root:x:0:\" > \"$d/gg\"; mk \"own group not enumerated\" REJECT 0 0", "# glibc fgetgrent/fgetpwent parse 01000, +1000, ' 1000', hex-free strtoul wrap etc. as gid 1000: every non-canonical or out-of-range gid field must REJECT", "hx=$(printf '%x' \"$g\"); big=$((g+4294967296))", "for z in \"0$g\" \"00$g\" \"+$g\" \" $g\" \"$g \" \"-1\" \"0x$hx\" \"0X$hx\" \"$big\" \"0$big\" \"$g.0\" \"\" \"0\\\\n\" \"$g$g$g$g$g$g\"; do", "  base; printf '%s\\n' \"evil:x:$z:mallory\" >> \"$d/gg\"; mk \"noncanonical gid [$z] (getent group)\" REJECT 0 0", "  base; printf '%s\\n' \"evil:x:$z:mallory\" >> \"$d/eg\"; mk \"noncanonical gid [$z] (/etc/group only)\" REJECT 0 0", "  base; printf '%s\\n' \"evil:x:$z:\" >> \"$d/gg\"; mk \"noncanonical gid [$z] no members (getent group)\" REJECT 0 0", "  base; printf '%s\\n' \"mallory:x:4242:$z::/h:/bin/sh\" >> \"$d/pp\"; mk \"noncanonical gid [$z] (getent passwd)\" REJECT 0 0", "  base; printf '%s\\n' \"mallory:x:4242:$z::/h:/bin/sh\" >> \"$d/ep\"; mk \"noncanonical gid [$z] (/etc/passwd only)\" REJECT 0 0", "done", "base; printf '%s\\n' \"nogroup:x:65534:\" \"big:x:4294967295:\" >> \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; printf '%s\\n' \"nobody:x:65534:65534::/n:/bin/sh\" >> \"$d/pp\"; cp \"$d/pp\" \"$d/ep\"; mk \"unrelated canonical gids still accepted\" ACCEPT 0 0", "echo ok"], "\n")

# Execute the extracted `pgdecide`/`pgsafe` private-group fixture test script and skip cleanly if tool sources are absent.
# !caps: (!io !fs !exec)
def xat_sec_pg_fixtures(linker, cli, td):
    dir = (td + "/pgfix")
    mk = sys_exec(["/bin/mkdir", "-m", "0700", "--", dir], "")
    res = sys_exec(["/bin/sh", "-c", xat_pg_fixtures_script(), "_", linker, cli, dir], "")
    if (not al_num_eq(head(mk), 0)):
        return "pgsafe fixtures: cannot create temp dir"
    elif al_num_eq(head(res), 77):
        xat_skip("tools/xa_xao_linker.aln and tools/xa_cli.aln sources", "XAO private-group pgsafe fixture tests", td)
        return None
    elif al_num_eq(head(res), 0):
        return None
    else:
        return ("pgsafe fixtures: " + xat_trunc((head(tail(res)) + nth(2, res)), 400))

# XAO cache trust: a private 0700 cache is accepted under 0775 ancestors ONLY when the group is the
# user's private group (no other members); world-writable non-sticky ancestors, 0755 leaves and
# symlinks are always refused. Group-writable acceptance is conditional on the host group layout.
# !caps: (!io !fs !exec)
def xat_sec_toolchain_a15(cli, comp, td, linker):
    script = string_join(["set -eu", "cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"; export PATH=/usr/bin:/bin", "mkdir -m 700 xao-trust; cd xao-trust", "printf '%s\\n' '(def answer () 42)' > input.aln", "b() { rm -rf out; \"$cli\" --compiler \"$comp\" --file input.aln --bin out/app --xao-cache \"$1\" > log 2>&1; }", "priv=$4", "mkdir -m 700 ok; b \"$PWD/ok/c\"; [ \"$(out/app --call answer)\" = 42 ]", "mkdir gw; chmod 775 gw", "if b \"$PWD/gw/c\"; then [ \"$priv\" = yes ] || [ \"$priv\" = unknown ] || { echo \"group-writable ancestor accepted although group is shared\" >&2; exit 1; }; else [ \"$priv\" = no ] || [ \"$priv\" = unknown ] || { echo \"private-group 0775 ancestor rejected\" >&2; cat log >&2; exit 1; }; fi", "mkdir ww; chmod 777 ww", "if b \"$PWD/ww/c\"; then echo \"world-writable non-sticky ancestor accepted\" >&2; exit 1; fi; [ ! -e out/app ]", "mkdir st; chmod 1777 st", "b \"$PWD/st/c\" || { echo \"sticky world-writable ancestor rejected\" >&2; cat log >&2; exit 1; }", "mkdir lf; chmod 755 lf", "if b \"$PWD/lf\"; then echo \"0755 cache directory accepted\" >&2; exit 1; fi", "ln -s ok sl", "if b \"$PWD/sl\"; then echo \"symlinked cache directory accepted\" >&2; exit 1; fi"], "\n")
    priv = xat_private_group_p(linker, td)
    res = sys_exec(["/bin/sh", "-c", script, "_", cli, comp, td, priv], "")
    if al_equal(priv, "unknown"):
        xat_skip("tools/xa_xao_linker.aln source (private-group oracle returned unknown)", "XAO group-writable ancestor 0775 accept/reject expectation (both outcomes tolerated)", td)
    if al_num_eq(head(res), 0):
        return None
    else:
        return ("xao-cache trust: " + head(tail(res)) + nth(2, res))

# Front-end/linker regressions (fix3-frontend): odd symbol names survive the XAO1 text link path (--xao-cache), the CLI
# import prescan sees |i\mport|, and --help exits 0 for alien-eval / alien-test.
# !caps: (!io !fs !exec)
def xat_sec_toolchain_a16(cli, comp, eval_bin, td, linker):
    d = xat_path_join(td, "a16")
    _m = sys_exec(["/bin/mkdir", "-m", "700", d], "")
    _c = sys_exec(["/bin/mkdir", "-m", "700", xat_path_join(d, "cache")], "")
    _w1 = write_file(xat_path_join(d, "odd.aln"), "(def |a b| (x) (+ x 1))\n(def |t\tab| (x) (+ x 2))\n(def |nl\nx| (x) (+ x 3))\n(def || (x) (+ x 4))\n(def |a;b| (x) (+ x 5))\n(def |a\"q| (x) (+ x 6))\n(def |p#q| (x) (+ x 7))\n(def |c:d,e| (x) (+ x 8))\n(def |é%| (x) (+ x 9))\n(def |b\\\\s| (x) (+ x 10))\n(def |a\\\\b| (x) (+ x 11))\n(def main () (+ (|a b| 0) (+ (|t\tab| 0) (+ (|nl\nx| 0) (+ (|| 0) (+ (|a;b| 0) (+ (|a\"q| 0) (+ (|p#q| 0) (+ (|c:d,e| 0) (+ (|é%| 0) (+ (|b\\\\s| 0) (|a\\\\b| 0)))))))))))) \n")
    _w2 = write_file(xat_path_join(d, "lib.aln"), "(module lib (def libfn (x) (+ x 100)) (export libfn))\n")
    _w3 = write_file(xat_path_join(d, "imp.aln"), "(|i\\mport| lib)\n(def main () !io (print (libfn 1)) 0)\n")
    _w4 = write_file(xat_path_join(d, "dot.aln"), "(def f () (quote #(1 . 2)))\n(def main () (len (f)))\n")
    script = string_join(["export PATH=/usr/bin:/bin; cli=$(readlink -f -- \"$2\"); comp=$(readlink -f -- \"$3\"); ev=$(readlink -f -- \"$4\"); lk=$(readlink -f -- \"$5\"); cd \"$1\"", "\"$cli\" --compiler \"$comp\" --file odd.aln --xao-cache \"$PWD/cache\" --bin odd_x > log 2>&1 || { echo \"odd names via xao-cache failed\" >&2; cat log >&2; exit 1; }", "[ \"$(./odd_x --call main)\" = 66 ] || { echo \"odd names wrong result\" >&2; exit 1; }", "\"$cli\" --compiler \"$comp\" --file imp.aln --bin imp_x > log 2>&1 || { echo \"|i\\\\mport| prescan failed\" >&2; cat log >&2; exit 1; }", "[ \"$(./imp_x --call main | head -n 1)\" = 101 ] || { echo \"|i\\\\mport| wrong result\" >&2; exit 1; }", "if \"$cli\" --compiler \"$comp\" --file dot.aln --bin dot_x > log 2>&1; then echo \"dotted vector accepted\" >&2; exit 1; fi", "grep -q 'Dotted pair syntax not allowed inside vector literal' log || { echo \"dotted vector wrong message\" >&2; cat log >&2; exit 1; }", "\"$ev\" --help > log 2>&1 || { echo \"alien-eval --help nonzero\" >&2; exit 1; }", "grep -q Usage log || { echo \"alien-eval --help no usage\" >&2; exit 1; }", "\"$lk\" --help > log 2>&1 || { echo \"alien-link --help nonzero\" >&2; cat log >&2; exit 1; }", "grep -q Usage log || { echo \"alien-link --help no usage\" >&2; exit 1; }", "\"$lk\" -h > log 2>&1 || { echo \"alien-link -h nonzero\" >&2; exit 1; }", "if \"$lk\" --bogus-flag > log 2>&1; then echo \"alien-link unknown flag accepted\" >&2; exit 1; fi"], "\n")
    res = sys_exec(["/bin/sh", "-c", script, "_", d, cli, comp, eval_bin, linker], "")
    if al_num_eq(head(res), 0):
        return None
    else:
        return ("front-end/link regression: " + head(tail(res)) + nth(2, res))

# Phase 22: run toolchain security regressions A1-A16 plus private-group `pgsafe` fixtures.
# !caps: (!io !fs !exec)
def xat_run_sec_toolchain(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli = cfg.get("cli")
    e = xat_first_err([xat_sec_toolchain_a1(comp, td), xat_sec_toolchain_a2(cli, comp, td), xat_sec_toolchain_a3(cli, td), xat_sec_toolchain_a4(comp, td), xat_sec_toolchain_a5(cli), xat_sec_toolchain_a6(cli, comp, td), xat_sec_toolchain_a7(cli, td), xat_sec_toolchain_a8(cli, td), xat_sec_toolchain_a9(cli, td), xat_sec_toolchain_a10(cli, td), xat_sec_toolchain_a11(cli, td), xat_sec_toolchain_a12(cli, td), xat_sec_toolchain_a13(cli, td), xat_sec_toolchain_a14(cfg.get("linker"), comp, td), xat_sec_toolchain_a15(cli, comp, td, cfg.get("linker")), xat_sec_pg_fixtures(cfg.get("linker"), cli, td), xat_sec_toolchain_a16(cli, comp, cfg.get("eval"), td, cfg.get("linker"))])
    if (e is None):
        print(("  [PASS] Security/toolchain (" + str(xat_ms_since(t0)) + " ms): sys-exec-no-CWD-exec+CLI-absolute-tool-resolution+git-textconv-abs+mmap-file-snapshot+script-hygiene OK"))
        return None
    else:
        return e

# Generic differential harness: compile a snippet at -O1 and -O2, check `ldd`/`objdump`, and assert `-O1 == -O2 == GC64K` against expected output.
# !caps: (!io !fs !exec)
def xat_p14_check_parity(comp, td, stem, src_str, entry_fn, exp_out, _unused_pure, label):
    lp = xat_path_join(td, (stem + ".aln"))
    bp1 = xat_path_join(td, (stem + "_o1_elf"))
    bp2 = xat_path_join(td, (stem + "_o2_elf"))
    e1 = "xa-compile-to-elf-packed"
    e2 = "xa-compile-to-elf-o2"
    write_file(lp, src_str)
    ce = xat_first_err([xat_compile_elf(comp, e1, lp, bp1, (label + " -O1")), xat_compile_elf(comp, e2, lp, bp2, (label + " -O2"))])
    if (not (ce is None)):
        return (ce, 0)
    else:
        e_bin = xat_first_err([xat_check_ldd_static(bp1, (label + " -O1 ELF64")), xat_check_objdump_elf(bp1, (label + " -O1 ELF64")), xat_check_ldd_static(bp2, (label + " -O2 ELF64")), xat_check_objdump_elf(bp2, (label + " -O2 ELF64"))])
        if (not (e_bin is None)):
            return (e_bin, 0)
        else:
            ok1, out1, err1 = xat_exec_check([bp1, "--call", entry_fn], "", (label + " -O1 run"))
            if (ok1 is None):
                return (out1, 0)
            else:
                ok2, out2, err2 = xat_exec_check([bp2, "--call", entry_fn], "", (label + " -O2 run"))
                if (ok2 is None):
                    return (out2, 0)
                else:
                    s1 = xat_trim(out1)
                    s2 = xat_trim(out2)
                    if ((not (exp_out is None)) and (not al_equal(s1, exp_out))):
                        return ((label + " -O1 expected mismatch:\n  GOT=" + s1 + "\n  EXP=" + exp_out), 0)
                    elif (not al_equal(s1, s2)):
                        return ((label + " -O1 vs -O2 parity mismatch:\n  O1=" + s1 + "\n  O2=" + s2), 0)
                    else:
                        ok1g, out1g, err1g = xat_exec_check([bp1, "--gc-size", "65536", "--call", entry_fn], "", (label + " -O1 GC64K"))
                        if ((ok1g is None) or (not al_equal(xat_trim(out1g), s1))):
                            return ((label + " -O1 GC64K mismatch: " + out1g), 0)
                        else:
                            ok2g, out2g, err2g = xat_exec_check([bp2, "--gc-size", "65536", "--gc-stats", "--call", entry_fn], "", (label + " -O2 GC64K"))
                            if ((ok2g is None) or (not al_equal(xat_trim(out2g), s1))):
                                return ((label + " -O2 GC64K mismatch: " + out2g), 0)
                            else:
                                return (None, xat_extract_int_after(err2g, "GC_COLLECTIONS="))

# Return the Phase 14A fixture testing L1-LUT byte scanners (`bytes-skip-ws`, `bytes-scan-atom`, `bytes-find-byte` over ASCII 0..127) and fast HAMT lookup.
def xat_p14a_src():
    return string_join(["(def- p14a-rep ((n i64) (s str) (acc list)) -> str", "  (if (fx<= n 0) (bytes-concat (reverse acc))", "    (p14a-rep (fx- n 1) s (cons s acc))))", "(def- p14a-is-ws ((c i64))", "  (or (fx= c 9) (or (fx= c 10) (or (fx= c 13) (fx= c 32)))))", "(def- p14a-is-delim ((c i64))", "  (or (p14a-is-ws c)", "      (or (fx= c 40) (or (fx= c 41) (or (fx= c 59) (or (fx= c 34) (or (fx= c 39) (or (fx= c 44) (fx= c 96)))))))))", "(def- p14a-ws-lens-loop ((ns list))", "  (if (null ns) t", "    (let* ((n (car ns))", "           (w-sp (p14a-rep n \" \" nil))", "           (w-tb (p14a-rep n \"\t\" nil))", "           (w-nl (p14a-rep n \"\n\" nil))", "           (w-cr (p14a-rep n \"\r\" nil))", "           (w-mx (cat (p14a-rep (fx/ n 4) \" \t\n\r\" nil) (p14a-rep (fxmod n 4) \" \" nil)))", "           (ok-all (and (fx= (bytes-skip-ws w-sp 0) n)", "                        (and (fx= (bytes-skip-ws w-tb 0) n)", "                             (and (fx= (bytes-skip-ws w-nl 0) n)", "                                  (and (fx= (bytes-skip-ws w-cr 0) n)", "                                       (fx= (bytes-skip-ws w-mx 0) n))))))", "           (ok-stp (and (fx= (bytes-skip-ws (cat w-sp \"!\") 0) n)", "                        (and (fx= (bytes-skip-ws (cat w-mx \"x   \") 0) n)", "                             (and (fx= (bytes-skip-ws (cat \"ab\" w-mx \"Z\") 2) (fx+ 2 n))", "                                  (fx= (bytes-skip-ws w-sp -7) n))))))", "      (if (and ok-all ok-stp) (p14a-ws-lens-loop (cdr ns)) nil))))", "(def- p14a-ws-ascii-loop ((c i64))", "  (if (fx>= c 128) t", "    (let* ((ch (bytes-byte c))", "           (exp1 (if (p14a-is-ws c) 1 0))", "           (exp2 (if (p14a-is-ws c) 19 18))", "           (s1 (cat ch \"abc\"))", "           (s2 (cat (p14a-rep 18 \" \" nil) ch \"z\")))", "      (if (and (fx= (bytes-skip-ws s1 0) exp1)", "               (fx= (bytes-skip-ws s2 0) exp2))", "        (p14a-ws-ascii-loop (fx+ c 1))", "        nil))))", "(def- p14a-scan-delims ((n i64) (atom str) (ds list))", "  (if (null ds) t", "    (let* ((d (car ds))", "           (s (cat atom (bytes-byte d) \"tail\")))", "      (if (fx= (bytes-scan-atom s 0) n)", "        (p14a-scan-delims n atom (cdr ds))", "        nil))))", "(def- p14a-scan-lens-loop ((ns list) (ds list))", "  (if (null ns) t", "    (let* ((n (car ns))", "           (atom (p14a-rep n \"a\" nil)))", "      (if (and (fx= (bytes-scan-atom atom 0) n)", "               (p14a-scan-delims n atom ds))", "        (p14a-scan-lens-loop (cdr ns) ds)", "        nil))))", "(def- p14a-scan-ascii-loop ((c i64))", "  (if (fx>= c 128) t", "    (let* ((ch (bytes-byte c))", "           (exp (if (p14a-is-delim c) 0 1))", "           (exp2 (if (p14a-is-delim c) 1 2))", "           (s1 (cat ch \" \"))", "           (s2 (cat \"a\" ch \" \")))", "      (if (and (fx= (bytes-scan-atom s1 0) exp)", "               (fx= (bytes-scan-atom s2 0) exp2))", "        (p14a-scan-ascii-loop (fx+ c 1))", "        nil))))", "(def- p14a-fill-sym ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14a-fill-sym (fx+ i 1) n (put m (sym (cat \"p14s-\" (str i))) (fx+ (fx* i 3) 7)))))", "(def- p14a-chk-sym ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (let ((k (sym (cat \"p14s-\" (str i))))", "          (exp (fx+ (fx* i 3) 7)))", "      (if (and (has m k) (and (map-has m k) (and (fx= (get m k) exp) (fx= (map-get m k) exp))))", "        (p14a-chk-sym (fx+ i 1) n m)", "        nil))))", "(def- p14a-chk-sym-miss ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (let ((k (sym (cat \"p14miss-\" (str i)))))", "      (if (and (null (has m k)) (and (null (map-has m k)) (and (null (get m k)) (null (map-get m k)))))", "        (p14a-chk-sym-miss (fx+ i 1) n m)", "        nil))))", "(def- p14a-fill-fx ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14a-fill-fx (fx+ i 1) n (put m i (fx- (fx* i 5) 11)))))", "(def- p14a-chk-fx ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (let ((exp (fx- (fx* i 5) 11)))", "      (if (and (has m i) (and (map-has m i) (and (fx= (get m i) exp) (fx= (map-get m i) exp))))", "        (p14a-chk-fx (fx+ i 1) n m)", "        nil))))", "(def p14a-run ()", "  (let* ((ws-ns '(0 1 2 3 4 5 15 16 17 31 32 33 64))", "         (ok-ws-lens (p14a-ws-lens-loop ws-ns))", "         (ok-ws-edge (and (fx= (bytes-skip-ws \"\" 0) 0)", "                          (and (fx= (bytes-skip-ws \"\" -3) 0)", "                               (and (fx= (bytes-skip-ws \"\" 5) 0)", "                                    (and (fx= (bytes-skip-ws \"   \" 3) 3)", "                                         (and (fx= (bytes-skip-ws \"   \" 9) 3)", "                                              (and (fx= (bytes-skip-ws (cat (bytes-byte 11) (bytes-byte 12) (bytes-byte 33) (bytes-byte 0)) 0) 0)", "                                                   (fx= (bytes-skip-ws \"xx  \t\ny\" 2) 6))))))))", "         (ok-ws-asc (p14a-ws-ascii-loop 0))", "         (delims '(32 9 10 13 40 41 59 34 39 44 96))", "         (at-ns '(0 1 2 3 4 5 7 8 9 15 16 17 33 64))", "         (ok-at-lens (p14a-scan-lens-loop at-ns delims))", "         (ok-at-edge (and (fx= (bytes-scan-atom \"\" 0) 0)", "                          (and (fx= (bytes-scan-atom \"abc def\" -5) 3)", "                               (and (fx= (bytes-scan-atom \"abc\" 3) 3)", "                                    (and (fx= (bytes-scan-atom \"abc\" 9) 3)", "                                         (and (fx= (bytes-scan-atom \"#+-_![]~;\" 0) 8)", "                                              (fx= (bytes-scan-atom \"ab cd(ef)\" 3) 5)))))))", "         (ok-at-asc (p14a-scan-ascii-loop 0))", "         (fb0 (cat \"X\" (p14a-rep 19 \"a\" nil)))", "         (fb1 (cat \"aX\" (p14a-rep 18 \"a\" nil)))", "         (fb15 (cat (p14a-rep 15 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))", "         (fb16 (cat (p14a-rep 16 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))", "         (fb17 (cat (p14a-rep 17 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))", "         (fb33 (cat (p14a-rep 33 \"a\" nil) \"X\"))", "         (ok-fb (and (fx= (bytes-find-byte fb0 0 88) 0)", "                     (and (fx= (bytes-find-byte fb1 0 88) 1)", "                          (and (fx= (bytes-find-byte fb15 0 88) 15)", "                               (and (fx= (bytes-find-byte fb16 0 88) 16)", "                                    (and (fx= (bytes-find-byte fb17 0 88) 17)", "                                         (and (fx= (bytes-find-byte fb33 0 88) 33)", "                                              (and (fx= (bytes-find-byte \"abac\" 1 97) 2)", "                                                   (and (fx= (bytes-find-byte \"abcde\" -4 99) 2)", "                                                        (and (fx= (bytes-find-byte (cat \"abc\" (bytes-byte 0) \"d\") 0 0) 3)", "                                                             (and (fx= (bytes-find-byte \"abcd\" 0 90) -1)", "                                                                  (and (fx= (bytes-find-byte (p14a-rep 20 \"a\" nil) 0 90) -1)", "                                                                       (and (fx= (bytes-find-byte \"\" 0 97) -1)", "                                                                            (and (fx= (bytes-find-byte \"abc\" 3 97) -1)", "                                                                                 (fx= (bytes-find-byte \"abc\" 9 97) -1)))))))))))))))", "         (msym (p14a-fill-sym 0 550 (map)))", "         (ok-sym (and (fx= (len msym) 550) (and (p14a-chk-sym 0 550 msym) (p14a-chk-sym-miss 0 50 msym))))", "         (mfx (put (put (put (p14a-fill-fx -50 150 (map)) 1000000 77) -500 -33) -999999 88))", "         (ok-fx (and (p14a-chk-fx -50 150 mfx)", "                     (and (fx= (get mfx 0) -11)", "                          (and (fx= (map-get mfx -1) -16)", "                               (and (fx= (map-get mfx -500) -33)", "                                    (and (fx= (get mfx 1000000) 77)", "                                         (and (fx= (map-get mfx -999999) 88)", "                                              (and (null (has mfx 999)) (null (map-has mfx -999))))))))))", "         (k-str (cat \"foo\" \"\"))", "         (k-pair (cons 1 (cons 2 nil)))", "         (mmix (put (put (put (put (put (put (put (map) 'foo 'sym-v) k-str 'str-v) 0 'zero-i) (f64 0) 'zero-f) nil 'nil-v) t 't-v) k-pair 'pair-v))", "         (ok-mix (and (eq (get mmix 'foo) 'sym-v)", "                      (and (eq (map-get mmix \"foo\") 'str-v)", "                           (and (not (eq (get mmix 'foo) (get mmix \"foo\")))", "                                (and (eq (get mmix 0) 'zero-i)", "                                     (and (eq (get mmix (f64 0)) 'zero-f)", "                                          (and (eq (get mmix nil) 'nil-v)", "                                               (and (eq (get mmix t) 't-v)", "                                                    (and (not (eq (get mmix 0) (get mmix (f64 0))))", "                                                         (and (not (eq (get mmix 0) (get mmix nil)))", "                                                              (and (not (eq (get mmix (f64 0)) (get mmix nil)))", "                                                                   (and (eq (get mmix '(1 2)) 'pair-v)", "                                                                        (and (has mmix 0) (and (has mmix nil) (and (has mmix \"foo\") (null (has mmix \"bar\"))))))))))))))))))", "    (list ok-ws-lens ok-ws-edge ok-ws-asc ok-at-lens ok-at-edge ok-at-asc ok-fb ok-sym ok-fx ok-mix)))"], "\n")

# Return the Phase 14B HAMT FBIP fixture testing 1050 sym/int inserts, overwrites, mixed R/W, mid-linear eval order, escape CoW, and old-gen fallback.
def xat_p14b_src():
    return string_join(["(def- p14b-build-sym ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-build-sym (fx+ i 1) n (put m (sym (cat \"b14s-\" (str i))) (fx+ i 1)))))", "(def- p14b-build-int ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-build-int (fx+ i 1) n (map-put m (fx- i 200) (fx* i 3)))))", "(def- p14b-ovw-diff ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-ovw-diff (fx+ i 1) n (put m i (fx+ (fx* i 10) 7)))))", "(def- p14b-ovw-same ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-ovw-same (fx+ i 1) n (put m i (fx+ (fx* i 10) 7)))))", "(def- p14b-chk-int ((i i64) (n i64) (m map) (mul i64) (add i64))", "  (if (fx>= i n) t", "    (if (fx= (get m i) (fx+ (fx* i mul) add))", "      (p14b-chk-int (fx+ i 1) n m mul add)", "      nil)))", "(def- p14b-chk-sym ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (if (fx= (get m (sym (cat \"b14s-\" (str i)))) (fx+ i 1))", "      (p14b-chk-sym (fx+ i 1) n m)", "      nil)))", "(def- p14b-rw-loop ((i i64) (n i64) (m map) (acc i64))", "  (if (fx>= i n)", "    (values m acc)", "    (let* ((k (fxmod i 50))", "           (h1 (if (and (has m k) (map-has m k)) 1 0))", "           (v1 (if (fx= h1 1) (fx+ (get m k) (map-get m k)) 0))", "           (cl (fx+ (len m) (map-len m))))", "      (p14b-rw-loop (fx+ i 1) n (put m k (fx+ i 100)) (fx+ acc (fx+ h1 (fx+ v1 cl)))))))", "(def- p14b-mid-lin (xs m i) !io", "  (if (null xs) m", "    (p14b-mid-lin (let ((_ (print \"L\"))) (cdr xs))", "                  (put m (let ((_ (print \"K\"))) (car xs)) (let ((_ (print \"V\"))) i))", "                  (let ((_ (print \"R\"))) (fx+ i 1)))))", "(def- p14b-helper-live (m k)", "  (if (fx<= k 0) m", "    (p14b-helper-live (put m k (fx* k 10)) (fx- k 1))))", "(def- p14b-esc-cons (m k)", "  (if (fx<= k 0) (cons m k)", "    (p14b-esc-cons (put m k k) (fx- k 1))))", "(def- p14b-nonread-sink (x) (pairp x))", "(def- p14b-esc-call (m k)", "  (if (fx<= k 0) m", "    (let ((_ (p14b-nonread-sink m)))", "      (p14b-esc-call (put m k k) (fx- k 1)))))", "(def- p14b-make-seq (i n acc)", "  (if (fx>= i n) (reverse acc) (p14b-make-seq (fx+ i 1) n (cons i acc))))", "(def p14b-run () !io", "  (let* ((msym (p14b-build-sym 0 1050 (map)))", "         (mint (p14b-build-int 0 1050 (make-map)))", "         (mov0 (p14b-build-int 0 200 (map)))", "         (mov1 (p14b-ovw-diff 0 200 (p14b-ovw-diff -200 0 (p14b-ovw-same -200 0 mov0))))", "         (mov2 (p14b-ovw-same 0 200 mov1))", "         (mlog (p14b-mid-lin '(a b) (map) 10))", "         (m0 (put (put (map) 'a 1) 'b 2))", "         (m1 (p14b-helper-live m0 40))", "         (m2 (put (map) 'x 99))", "         (ec1 (p14b-esc-cons m2 10))", "         (ec2 (p14b-esc-cons (map) 10))", "         (ec3 (p14b-esc-call m2 10))", "         (e0 (map))", "         (e1 (put e0 'k 123)))", "    (bind (mrw acc-rw) (p14b-rw-loop 0 200 (make-map) 0)", "      (list (len msym) (p14b-chk-sym 0 1050 msym)", "            (len mint) (fx= (get mint -200) 0) (fx= (get mint 849) 3147)", "            (len mov1) (len mov2) (p14b-chk-int 0 200 mov2 10 7)", "            (len mrw) acc-rw (get mrw 49)", "            (len mlog) (get mlog 'a) (get mlog 'b)", "            (len m0) (get m0 'a) (get m0 'b) (null (has m0 10)) (len m1) (get m1 40)", "            (len m2) (get m2 'x) (null (has m2 5)) (len (car ec1)) (cdr ec1) (len (car ec2)) (len ec3)", "            (len e0) (len e1) (get e1 'k) (len (map)) (len (make-map))))))"], "\n")

# Return the Phase 14C 4x-unrolled AVX2+FMA3 `f64-vec-axpy` fixture sweeping vector lengths 0..65 (both pure and FBIP).
def xat_p14c_axpy_src():
    return string_join(["(def- p14c-seq ((i i64) (n i64) (base f64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc)", "    (p14c-seq (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))", "(def- p14c-fbip-axpy ((i i64) (n i64) (a f64) (x f64-vec) (y f64-vec)) -> f64-vec", "  (if (fx>= i n) y", "    (p14c-fbip-axpy (fx+ i 1) n a x (f64-vec-axpy a x y))))", "(def- p14c-check-axpy-len ((n i64))", "  (let* ((vx (f64-vec-from-list (p14c-seq 0 n (f64 1) nil)))", "         (vy (f64-vec-from-list (p14c-seq 0 n (f64 2) nil)))", "         (vp (f64-vec-axpy (f64 3) vx vy))", "         (vf (p14c-fbip-axpy 0 10 (f64 2) vx (f64-vec-from-list (p14c-seq 0 n (f64 0) nil))))", "         (sx (fx/ (fx* n (fx+ n 1)) 2))", "         (sy (fx+ sx n))", "         (exp-p (fx+ (fx* 3 sx) sy))", "         (exp-f (fx- (fx* 21 sx) n)))", "    (list n", "          (fx= (f64->int (f64-vec-sum vp)) exp-p)", "          (fx= (f64->int (f64-vec-sum vy)) sy)", "          (fx= (f64->int (f64-vec-sum vf)) exp-f)", "          (if (fx> n 0) (f64->int (f64-vec-ref vp 0)) 0)", "          (if (fx> n 0) (f64->int (f64-vec-ref vp (fx- n 1))) 0)", "          (if (fx> n 0) (f64->int (f64-vec-ref vf (fx- n 1))) 0))))", "(def- p14c-axpy-loop ((ns list) (acc list)) -> list", "  (if (null ns) (reverse acc)", "    (p14c-axpy-loop (cdr ns) (cons (p14c-check-axpy-len (car ns)) acc))))", "(def p14c-axpy-run ()", "  (p14c-axpy-loop '(0 1 2 3 4 7 8 15 16 17 31 32 33 48 63 64 65) nil))"], "\n")

# Return the Phase 14C -O2 loop-inversion and 4x-unroll fixture (ascending, descending, negative bounds, `i`-dependent f64, and `vec3` LICM).
def xat_p14c_unroll_src():
    return string_join(["(struct p14v3 (x f64) (y f64) (z f64))", "(def- p14u-asc-lt ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx< i n) (p14u-asc-lt (fx+ i 1) n (fx+ acc i)) acc))", "(def- p14u-asc-ge ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p14u-asc-ge (fx+ i 1) n (fx+ acc (fx+ i 3)))))", "(def- p14u-desc-gt ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx> i n) (p14u-desc-gt (fx- i 1) n (fx+ acc i)) acc))", "(def- p14u-desc-le ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx<= i n) acc (p14u-desc-le (fx- i 1) n (fx+ acc 5))))", "(def- p14u-const9 ((i i64) (acc i64)) -> i64", "  (if (fx>= i 9) acc (p14u-const9 (fx+ i 1) (fx+ acc i))))", "(def- p14u-const1000 ((i i64) (acc i64)) -> i64", "  (if (fx< i 1000) (p14u-const1000 (fx+ i 1) (fx+ acc 2)) acc))", "(def- p14u-desc-const0 ((i i64) (acc i64)) -> i64", "  (if (fx<= i 0) acc (p14u-desc-const0 (fx- i 1) (fx+ acc i))))", "(def- p14u-idep-f64 ((i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc (p14u-idep-f64 (fx+ i 1) n (f64+ acc (f64 i)))))", "(def- p14u-v3-licm ((i i64) (n i64) (v p14v3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p14u-v3-licm (fx+ i 1) n v (f64+ acc (f64+ (p14v3-x v) (f64* (p14v3-y v) (p14v3-z v)))))))", "(def- p14u-v3-flat ((i i64) (n i64) (c f64) (acc f64)) -> f64", "  (if (fx>= i n) acc (p14u-v3-flat (fx+ i 1) n c (f64+ acc c))))", "(def- p14u-counts-loop ((ns list) (acc list)) -> list", "  (if (null ns) (reverse acc)", "    (let ((n (car ns)))", "      (p14u-counts-loop (cdr ns)", "        (cons (list n", "                    (p14u-asc-lt 0 n 0)", "                    (p14u-asc-ge 0 n 0)", "                    (p14u-desc-gt n 0 0)", "                    (p14u-desc-le n 0 0)", "                    (f64->int (p14u-idep-f64 0 n (f64 0))))", "              acc)))))", "(def p14c-unroll-run ()", "  (let ((v (make-p14v3 (f64 2) (f64 3) (f64 4)))", "        (big-lo (- 0 100000000000))", "        (big-hi (- 0 99999999990)))", "    (list", "      (p14u-counts-loop '(0 1 2 3 4 5 7 8 9 1000) nil)", "      (p14u-const9 0 0)", "      (p14u-const1000 0 0)", "      (p14u-desc-const0 9 0)", "      (p14u-asc-lt -5 2 0)", "      (p14u-asc-ge -10 -1 0)", "      (p14u-desc-gt -1 -10 0)", "      (p14u-asc-lt 5 2 42)", "      (p14u-desc-gt -5 2 42)", "      (p14u-asc-lt (fx- 0 100) 100 0)", "      (p14u-asc-ge (fx- 0 100) 101 0)", "      (p14u-asc-lt 268435450 268435455 0)", "      (p14u-asc-ge big-lo big-hi 0)", "      (f64->int (p14u-v3-licm 0 1000 v (f64 0)))", "      (f64->int (p14u-v3-flat 0 1000 (f64+ (p14v3-x v) (f64* (p14v3-y v) (p14v3-z v))) (f64 0))))))"], "\n")

# Return the Phase 14C `pmap` arena-reset fixture running 4 rounds of 32 concurrent allocating map/list jobs plus edge sizes.
def xat_p14c_pmap_src():
    return string_join(["(def- p14p-iota ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc) (p14p-iota (fx+ i 1) n (cons i acc))))", "(def- p14p-mklist ((i i64) (n i64) (v i64) (acc list)) -> list", "  (if (fx>= i n) acc (p14p-mklist (fx+ i 1) n v (cons (fx+ v i) acc))))", "(def- p14p-sumlist ((xs list) (acc i64)) -> i64", "  (if (null xs) acc (p14p-sumlist (cdr xs) (fx+ acc (car xs)))))", "(def- p14p-mkmap ((i i64) (n i64) (seed i64) (m map)) -> map", "  (if (fx>= i n) m (p14p-mkmap (fx+ i 1) n seed (put m (sym (cat \"pmk-\" (str i))) (fx+ seed i)))))", "(def- p14p-job ((r i64) (x i64))", "  (let* ((xs (p14p-mklist 0 80 (fx+ (fx* r 100) x) nil))", "         (s (p14p-sumlist xs 0))", "         (m (p14p-mkmap 0 32 x (map)))", "         (sy (sym (cat \"pmjob-\" (str r) \"-\" (str x))))", "         (v (get m 'pmk-17)))", "    (list x (len xs) s (len m) v (symbolp sy))))", "(def- p14p-rounds ((r i64) (nr i64) (jobs list) (acc list)) -> list !actors", "  (if (fx>= r nr) (reverse acc)", "    (let ((res (pmap (lambda (x) (p14p-job r x)) jobs)))", "      (p14p-rounds (fx+ r 1) nr jobs (cons res acc)))))", "(def- p14p-row-add100 (row) (if (null row) nil (cons (fx+ (car row) 100) (p14p-row-add100 (cdr row)))))", "(def p14c-pmap-run () !actors", "  (let* ((jobs (p14p-iota 0 32 nil))", "         (r4 (p14p-rounds 0 4 jobs nil))", "         (p1 (pmap (lambda (x) (fx* x 3)) '(14)))", "         (p0 (pmap (lambda (x) (fx* x 3)) nil))", "         (pn (pmap p14p-row-add100", "                   '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))))", "    (list (len r4) (car r4) (nth 3 r4) p1 p0 pn)))"], "\n")

# Return expected output for the Phase 14C `axpy` length sweep (0..65).
def xat_p14_axpy_exp():
    return ("(" + "(0 t t t 0 0 0) (1 t t t 5 5 20) (2 t t t 5 9 41) (3 t t t 5 13 62)" + " (4 t t t 5 17 83) (7 t t t 5 29 146) (8 t t t 5 33 167)" + " (15 t t t 5 61 314) (16 t t t 5 65 335) (17 t t t 5 69 356)" + " (31 t t t 5 125 650) (32 t t t 5 129 671) (33 t t t 5 133 692)" + " (48 t t t 5 193 1007) (63 t t t 5 253 1322) (64 t t t 5 257 1343)" + " (65 t t t 5 261 1364))")

# Return expected output for the Phase 14C -O2 loop-unroll fixture.
def xat_p14_unroll_exp():
    return ("(" + "((0 0 0 0 0 0) (1 0 3 1 5 0) (2 1 7 3 10 1) (3 3 12 6 15 3)" + " (4 6 18 10 20 6) (5 10 25 15 25 10) (7 21 42 28 35 21)" + " (8 28 52 36 40 28) (9 36 63 45 45 36) (1000 499500 502500 500500 5000 499500))" + " 36 2000 45 -14 -27 -45 42 42 -100 603 1342177260 -999999999925 14000 14000)")

# Compute expected per-worker tuple strings for one 32-job round of `p14c-pmap-run`.
def xat_p14_pmap_round_exp_loop(r, i, acc):
    if (i >= 32):
        return string_join(reverse(acc), " ")
    else:
        s = al_wrap((al_wrap((80 * al_wrap((al_wrap((r * 100)) + i)))) + 3160))
        return xat_p14_pmap_round_exp_loop(r, al_wrap((i + 1)), cons(("(" + str(i) + " 80 " + str(s) + " 32 " + str(al_wrap((i + 17))) + " t)"), acc))

# Return the full expected output string for `p14c-pmap-run`.
def xat_p14_pmap_exp():
    return ("(4 (" + xat_p14_pmap_round_exp_loop(0, 0, None) + ") (" + xat_p14_pmap_round_exp_loop(3, 0, None) + ") " + "(42) nil ((101 102 103 104) (105 106 107 108) (109 110 111 112) (113 114 115 116)))")

# Return the expected output (including `L/K/V/R` evaluation-order trace) for `p14b-run`.
def xat_p14b_exp():
    return ("L\nK\nV\nR\nL\nK\nV\nR\n" + "(1050 t 1050 t t 400 400 t 50 69950 299 2 10 11 2 1 2 t 42 400 1 99 t 11 0 10 11 0 1 123 0 0)")

# Return the Phase 14D fixture testing FBIP aliasing safety across exported functions and `funcall` call sites.
def xat_p14d_export_fbip_src():
    return string_join(["(export p14-exp-helper p14-exp-map-fn p14-exp-vhelper p14-exp-vec-fn p14d-exp-run)", "(def- p14-exp-helper (m n)", "  (if (fx<= n 0) m (p14-exp-helper (put m n n) (fx- n 1))))", "(def- p14-exp-map-fn (m n)", "  (if (fx<= n 0) m (p14-exp-map-fn (put m n n) (fx- n 1))))", "(def- p14-exp-vhelper ((v i64-vec) (i i64)) -> i64-vec", "  (if (fx<= i 0) v (p14-exp-vhelper (i64-vec-set v i (fx* i 100)) (fx- i 1))))", "(def- p14-exp-vec-fn ((v i64-vec) (i i64)) -> i64-vec", "  (if (fx<= i 0) v (p14-exp-vec-fn (i64-vec-set v i (fx* i 100)) (fx- i 1))))", "(def p14d-exp-call-fresh ()", "  (list (len (p14-exp-map-fn (map) 3))", "        (i64-vec-sum (p14-exp-vec-fn (i64-vec-make 4 7) 2))))", "(def p14d-exp-run ()", "  (let* ((fr (p14d-exp-call-fresh))", "         (mf (p14-exp-helper (map) 3))", "         (m0 (put (map) 1 10))", "         (m1 (p14-exp-helper m0 2))", "         (m2 (put (map) 1 55))", "         (m2r (funcall p14-exp-map-fn m2 2))", "         (vf (p14-exp-vhelper (i64-vec-make 4 7) 2))", "         (v0 (i64-vec-make 4 7))", "         (v1 (p14-exp-vhelper v0 2))", "         (v2 (i64-vec-make 4 7))", "         (v2r (funcall p14-exp-vec-fn v2 2)))", "    (list fr", "          (len mf) (get mf 3)", "          (len m0) (get m0 1) (null (has m0 2))", "          (len m1) (get m1 1) (get m1 2)", "          (len m2) (get m2 1) (null (has m2 2))", "          (len m2r) (get m2r 1) (get m2r 2)", "          (i64-vec-sum vf)", "          (i64-vec-sum v0) (i64-vec-ref v0 1) (i64-vec-ref v0 2)", "          (i64-vec-sum v1) (i64-vec-ref v1 1) (i64-vec-ref v1 2)", "          (i64-vec-sum v2) (i64-vec-ref v2 1) (i64-vec-ref v2 2)", "          (i64-vec-sum v2r) (i64-vec-ref v2r 1) (i64-vec-ref v2r 2))))"], "\n")

# Return the Phase 14D fixture testing `=`/`eq`/`equal` TCO, leaf `let` register preservation across calls, and deep `xmm8+` f64 expressions.
def xat_p14d_tco_leaf_f64_src():
    return string_join(["(def- p14-fx-eq-loop ((i i64) (acc i64)) -> i64", "  (if (fx= 10 i) (p14-fx-eq-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-num-eq-loop ((i i64) (acc i64)) -> i64", "  (if (= 10 i) (p14-num-eq-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-eq-loop ((i i64) (acc i64)) -> i64", "  (if (eq 10 i) (p14-eq-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-equal-loop ((i i64) (acc i64)) -> i64", "  (if (equal 10 i) (p14-equal-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-fx-eq-until ((i i64) (acc i64)) -> i64", "  (if (fx= 10 i) acc (p14-fx-eq-until (fx+ i 1) (fx+ acc i))))", "(def- p14-leaf-let ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx< i n)", "    (p14-leaf-let (fx+ i 1) n (fx+ acc (let ((y (fx+ i 1))) y)))", "    acc))", "(def- p14-leaf-caller ((seed i64))", "  (let* ((k1 (fx+ seed 10))", "         (k2 (fx+ seed 20))", "         (k3 (fx+ seed 30))", "         (k4 (fx+ seed 40))", "         (k5 (fx+ seed 50))", "         (k6 (fx+ seed 60))", "         (k7 (fx+ seed 70))", "         (k8 (fx+ seed 80))", "         (hm (put (put (map) 'a k1) 'z k8))", "         (s1 (p14-leaf-let 0 20 0))", "         (s2 (p14-leaf-let 1 21 0)))", "    (list s1 s2 k1 k2 k3 k4 k5 k6 k7 k8 (len hm) (get hm 'z))))", "(def- p14-f64-deep ((i i64) (a f64) (b f64) (c f64)) -> f64", "  (if (fx<= i 0)", "    (f64+ a (f64+ b c))", "    (p14-f64-deep (fx- i 1)", "                  (f64+ a (f64 1))", "                  (f64+ b (f64 2))", "                  (f64+ (f64 1) (f64+ (f64 2) (f64+ (f64 3) (f64+ (f64 4) (f64+ (f64 5) (f64+ (f64 6) a)))))))))", "(def p14d-tco-run ()", "  (list", "    (p14-fx-eq-loop 0 0) (p14-fx-eq-loop 10 0)", "    (p14-num-eq-loop 0 0) (p14-num-eq-loop 10 0)", "    (p14-eq-loop 0 0) (p14-eq-loop 10 0)", "    (p14-equal-loop 0 0) (p14-equal-loop 10 0)", "    (p14-fx-eq-until 0 0) (p14-fx-eq-until 10 7)", "    (p14-leaf-caller 7)", "    (f64->int (p14-f64-deep 5 (f64 10) (f64 20) (f64 30)))", "    (f64->int (p14-f64-deep 100 (f64 10) (f64 20) (f64 30)))))"], "\n")

# Return the Phase 14D fixture verifying `pmap` worker exceptions propagate cleanly through `xa-try` without poisoning subsequent `pmap` calls.
def xat_p14d_pmap_try_src():
    return string_join(["(def p14d-pmap-try-run () (!try !actors)", "  (let* ((e1 (xa-try (lambda () (pmap (lambda (x) (if (= x 0) (error \"boom\") x)) (list 0 1 2 3)))))", "         (ok-e1 (and (vecp e1) (and (eq (at e1 0) 'err) (and (stringp (at e1 1)) (fx>= (string-find (at e1 1) \"boom\" 0) 0)))))", "         (r1 (pmap (lambda (x) (+ x 10)) (list 1 2 3 4)))", "         (e2 (xa-try (lambda () (pmap (lambda (x) (if (= x 5) (error \"boom2\") x)) (list 0 1 2 3 4 5 6 7)))))", "         (ok-e2 (and (vecp e2) (and (eq (at e2 0) 'err) (and (stringp (at e2 1)) (fx>= (string-find (at e2 1) \"boom2\" 0) 0)))))", "         (r2 (pmap (lambda (x) (fx* x 2)) '(5 6 7 8))))", "    (list ok-e1 r1 ok-e2 r2)))"], "\n")

# Locate `bench/mini_alien.aln` relative to CWD or the source directory for Phase 14D `parse-audit` testing.
# !caps: !fs-ro
def xat_find_mini_alien(cfg):
    dir = cfg.get("dir")
    p1 = "bench/mini_alien.aln"
    p2 = xat_path_join(xat_dirname(dir), "bench/mini_alien.aln")
    if al_truthy(xat_stat_exists(p1)):
        return p1
    elif al_truthy(xat_stat_exists(p2)):
        return p2
    else:
        return None

# Run compiled `mini_alien` `parse-audit` on valid and errored fixtures and verify expected issue counts.
# !caps: !exec
def xat_p14d_mini_audit_run(bin, ok_lp, err_lp, label):
    ok1, out1, err1 = xat_exec_check([bin, "parse-audit", ok_lp], "", (label + " ok"))
    if (ok1 is None):
        return (out1, "")
    else:
        ok2, out2, err2 = xat_exec_check([bin, "parse-audit", err_lp], "", (label + " err"))
        if (ok2 is None):
            return (out2, "")
        else:
            s1 = xat_trim(out1)
            s2 = xat_trim(out2)
            if ((not al_truthy(xat_contains(s1, "AUDIT defuns=4 forms=5 "))) or (not al_truthy(xat_contains(s1, " issues=0")))):
                return ((label + " ok mismatch: " + s1), "")
            elif ((not al_truthy(xat_contains(s2, "AUDIT defuns=2 forms=2 "))) or (not al_truthy(xat_contains(s2, " issues=1")))):
                return ((label + " err mismatch: " + s2), "")
            else:
                return (None, (s1 + "\n" + s2))

# Compile `bench/mini_alien.aln` at -O1/-O2, check `ldd`/`objdump`, and verify identical `parse-audit` results.
# !caps: (!io !fs !exec)
def xat_check_p14d_mini_alien(cfg, td):
    ma_src = xat_find_mini_alien(cfg)
    if (ma_src is None):
        return ("Phase14D-mini-alien could not locate bench/mini_alien.aln", 0)
    else:
        comp = cfg.get("compiler")
        bp1 = xat_path_join(td, "p14d_ma_o1")
        bp2 = xat_path_join(td, "p14d_ma_o2")
        ok_lp = xat_path_join(td, "p14d_audit_ok.aln")
        err_lp = xat_path_join(td, "p14d_audit_err.aln")
        ok_src = string_join(["(defvar g-redef 10)", "(def g-redef (a) a)", "(def + (a) a)", "(def cond (a) a)", "(def p14-ok ()", "  (let (x)", "    (let ((a 1) b (e))", "      (let* (c (d c))", "        (let ((g))", "          (cond (t (+ (g-redef (list x a b c d e g))))))))))"], "\n")
        err_src = "(def + (a) a)\n(def p14-err () (+ 1 2))\n"
        write_file(ok_lp, ok_src)
        write_file(err_lp, err_src)
        ce = xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", ma_src, bp1, "Phase14D-mini-alien -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", ma_src, bp2, "Phase14D-mini-alien -O2")])
        if (not (ce is None)):
            return (ce, 0)
        else:
            eb = xat_first_err([xat_check_ldd_static(bp1, "Phase14D-mini-alien -O1 ELF64"), xat_check_objdump_elf(bp1, "Phase14D-mini-alien -O1 ELF64"), xat_check_ldd_static(bp2, "Phase14D-mini-alien -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase14D-mini-alien -O2 ELF64")])
            if (not (eb is None)):
                return (eb, 0)
            else:
                e1, res1 = xat_p14d_mini_audit_run(bp1, ok_lp, err_lp, "Phase14D-mini-alien -O1")
                if (not (e1 is None)):
                    return (e1, 0)
                else:
                    e2, res2 = xat_p14d_mini_audit_run(bp2, ok_lp, err_lp, "Phase14D-mini-alien -O2")
                    if (not (e2 is None)):
                        return (e2, 0)
                    elif (not al_equal(res1, res2)):
                        return (("Phase14D-mini-alien -O1 != -O2:\n" + res1 + "\nvs\n" + res2), 0)
                    else:
                        return (None, 0)

# Return Phase 14D R2 regression fixture: shadowed `slice`/`car`/`cdr` FBIP leak guards and slice-OOB error precedence over `Not a map`.
def xat_p14d_r2_src():
    return string_join(["(def- p14d-r2-slice-inner ()", "  (let ((sl (slice \"abcdef\" 0 3)))", "    (let ((slice (lambda (s i j) \"HIJACK\")))", "      sl)))", "(def- p14d-r2-slice-sib ()", "  (let ((sl (slice \"abcdef\" 0 3))", "        (slice (lambda (s i j) \"HIJACK\")))", "    sl))", "(def- p14d-r2-slice-letstar ()", "  (let* ((sl (slice \"abcdef\" 0 3))", "         (slice (lambda (s i j) \"HIJACK\")))", "    sl))", "(def- p14d-r2-leak-pure (xs flag acc)", "  (if (null xs)", "    acc", "    (if flag", "      (let ((car (lambda (p) p)))", "        (let ((stolen (car xs)))", "          (p14d-r2-leak-pure (cons 999 (cdr xs)) nil stolen)))", "      acc)))", "(def- p14d-r2-leak-cdr (xs flag acc)", "  (if (null xs)", "    acc", "    (if flag", "      (let* ((cdr (lambda (p) p))", "             (alias (cdr xs)))", "        (p14d-r2-leak-cdr (cons 999 (cdr xs)) nil alias))", "      acc)))", "(def- p14d-r2-dyn (x) x)", "(def p14d-r2-oob-msg () !try", "  (let ((r (xa-try (lambda () (map-get (p14d-r2-dyn 42) (slice \"a\" 0 99))))))", "    (if (and (vecp r) (and (eq (at r 0) 'err) (stringp (at r 1))))", "      (at r 1)", "      \"NOERR\")))", "(def p14d-r2-run () !try", "  (let ((msg (p14d-r2-oob-msg)))", "    (list (p14d-r2-slice-inner)", "          (p14d-r2-slice-sib)", "          (p14d-r2-slice-letstar)", "          (p14d-r2-leak-pure (list 1 2) t nil)", "          (p14d-r2-leak-cdr (list 1 2) t nil)", "          (and (fx>= (string-find msg \"out of bounds\" 0) 0)", "               (fx< (string-find msg \"Not a map\" 0) 0)))))"], "\n")

# Return Phase 14D R3 fixture ensuring shadowed `make-map`/`cons`/`f64` don't mislead type inference into skipping runtime tag checks.
def xat_p14d_r3_shad_typ_src():
    return string_join(["(def make-map () 77)", "(def get-m () (make-map))", "(def cons (a b) (if (eq a 777) 77 (append (list a) b)))", "(def mk-c () (cons 777 888))", "(def f64 (x) \"not-a-num\")", "(def mk-f () (f64 1))", "(def p14d-r3-typ-run () !try", "  (let ((r1 (xa-try (lambda () (map-get (get-m) 'k))))", "        (r2 (xa-try (lambda () (car (mk-c)))))", "        (r3 (xa-try (lambda () (f64+ (mk-f) (mk-f))))))", "    (if (and (and (vecp r1) (eq (at r1 0) 'err))", "             (and (and (vecp r2) (eq (at r2 0) 'err))", "                  (and (vecp r3) (eq (at r3 0) 'err))))", "      111", "      0)))"], "\n")

# Return Phase 14D R3 fixture ensuring shadowed `fx+` and `vec-ref` bypass unboxed fast paths.
def xat_p14d_r3_shad_fx_src():
    return string_join(["(struct pt (x f64) (y f64))", "(def fx+ (a b) (if (eq a 12345) \"hello\" (+ a b)))", "(def- helper (x) 42)", "(def vec-ref (v i) (if (and (eq i 1) (f64p (at v i))) (f64 99) (at v i)))", "(def get-x ((p pt)) -> f64 (vec-ref p 1))", "(def p14d-r3-fx-run ()", "  (let ((a (helper (if t (fx+ 12345 2) \"z\")))", "        (b (let ((p (make-pt (f64 1) (f64 2)))) (f64+ (get-x p) (f64 0)))))", "    (list a (f64->int b))))"], "\n")

# Return Phase 14D R4 fixture covering negative `vec-ref`, leaf `f64p` GC safety, BigInt leaf comparisons, and `RAW_I64_STRUCT` reads.
def xat_p14d_r4_o2_src():
    return string_join(["(struct pt4 (x f64) (y f64))", "(struct raw2 (a i64) (b i64))", "(def- leaf-vneg (x v) (fx+ (vec-ref v -1) x))", "(def- leaf-vf64 (pair p) (if (f64p (vec-ref p 1)) (car pair) 0))", "(def- leaf-vf64-lp (i acc p) (if (fx<= i 0) acc (leaf-vf64-lp (fx- i 1) (fx+ acc (leaf-vf64 (cons 1 i) p)) p)))", "(def- leaf-bcmp (x a b) (if (< a b) (fx+ x 7) 0))", "(def- wrap-i64 ((r raw2)) (raw2-a r))", "(def- wrap-i64-vr ((r raw2)) (vec-ref r 2))", "(def p14d-r4-o2-run ()", "  (let* ((v (vec 10 20 30))", "         (p (make-pt4 (f64 1) (f64 2)))", "         (big1 (* 1073741824 1073741824))", "         (big2 (+ big1 1))", "         (r (make-raw2 big1 big2)))", "    (list (leaf-vneg 100 v)", "          (leaf-vf64-lp 5000 0 p)", "          (leaf-bcmp 50 big1 big2)", "          (leaf-bcmp 50 big2 big1)", "          (= (wrap-i64 r) big1)", "          (= (wrap-i64-vr r) big2))))"], "\n")

# Return Phase 14D R5 fixture covering shadowed BCE, 9-arg f64, `f64` branch RHS, nested `with-arena` + `values`, negative `:after`, and `!dyn` escape.
def xat_p14d_r5_s23_src():
    return string_join(["(def- bce-shad-oob (v) (let ((n (vec-len v)) (v (vec))) (let ((i 2)) (if (fx< i n) (vec-ref v i) 0))))", "(def- f9-sum ((a f64) (b f64) (c f64) (d f64) (e f64) (f f64) (g f64) (h f64) (i f64)) -> f64 (+ a (+ b (+ c (+ d (+ e (+ f (+ g (+ h i)))))))))", "(def- f64-if-rhs ((a f64) (b f64) (c f64)) -> f64 (f64+ a (if (f64< b c) b c)))", "(def- f64-bi-rhs ((a f64) (v vec)) -> f64 (f64+ a (f64 (vec-len v))))", "(def- f64-min ((x f64) (y f64)) -> f64 (if (< x y) x y))", "(def- f64-le-bad ((x f64) (y f64)) -> f64 (if (<= x y) x y))", "(def- f64-ge-bad ((x f64) (y f64)) -> f64 (if (>= x y) x y))", "(def- wa-mv-tail () (with-arena (values (cons 10 20) (cons 30 40) 50)))", "(def- r5-churn (k acc) (if (fx<= k 0) acc (r5-churn (fx- k 1) (car (cons k acc)))))", "(def p14d-r5-s23-run () (!actors !try !jit)", "  (let* ((r-bce (xa-try (lambda () (bce-shad-oob (vec 10 20 30)))))", "         (ok-bce (and (vecp r-bce) (eq (at r-bce 0) 'err)))", "         (v-f9 (f64->int (f9-sum (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8) (f64 9))))", "         (v-if1 (f64->int (f64-if-rhs (f64 10) (f64 3) (f64 7))))", "         (v-if2 (f64->int (f64-if-rhs (f64 10) (f64 7) (f64 3))))", "         (v-bi (f64->int (f64-bi-rhs (f64 10) (vec 1 2 3))))", "         (v-mn (f64->int (f64-min (f64 5) (f64 2))))", "         (r-le (xa-try (lambda () (f64-le-bad (f64 2) (f64 5)))))", "         (r-ge (xa-try (lambda () (f64-ge-bad (f64 5) (f64 2)))))", "         (ok-le (and (and (vecp r-le) (eq (at r-le 0) 'err)) (and (vecp r-ge) (eq (at r-ge 0) 'err))))", "         (na-res (with-arena (let ((x (cons 111 222))) (with-arena (let ((y (cons x 333))) y)))))", "         (_ch (r5-churn 2000 0))", "         (ok-na (list (car (car na-res)) (cdr (car na-res)) (cdr na-res)))", "         (ok-mv1 (mv-let (a b c) (with-arena (values (cons 1 2) (cons 3 4) 5)) (list (car a) (cdr a) (car b) (cdr b) c)))", "         (ok-mv2 (mv-let (a b c) (wa-mv-tail) (list (car a) (cdr a) (car b) (cdr b) c)))", "         (ok-neg (recv-match ('never-match 'bad) ((:after -1) 'to)))", "         (ok-hyg (let ((append (lambda (a b) 'bad)) (reverse (lambda (a) 'bad)))", "                   (send (self) 'k1) (send (self) 'k2)", "                   (let ((a (recv-match ('k2 'got2) ((:after 100) 'to)))", "                         (b (recv-match ('k1 'got1) ((:after 100) 'to))))", "                     (list a b))))", "         (r-c7 (xa-try (lambda () (xa-jit-call '((def eff () !io 1) (def mk () !dyn eff) (def bad () (funcall (mk)))) \"bad\" nil))))", "         (ok-c7 (and (vecp r-c7) (eq (at r-c7 0) 'err))))", "    (list ok-bce v-f9 v-if1 v-if2 v-bi v-mn ok-le ok-na ok-mv1 ok-mv2 ok-neg ok-hyg ok-c7)))"], "\n")

# Run Phase 14D R2-R5 adversarial regression fixtures plus exact slice-OOB message parity across -O1/-O2/GC64K.
# !caps: (!io !fs !exec)
def xat_check_p14d_r2(comp, td):
    exp_r2 = "(\"abc\" \"abc\" \"abc\" (1 2) (1 2) t)"
    e, gc = xat_p14_check_parity(comp, td, "p14d_r2", xat_p14d_r2_src(), "p14d-r2-run", exp_r2, True, "Phase14D-r2")
    if (not (e is None)):
        return (e, 0)
    else:
        et, _gct = xat_p14_check_parity(comp, td, "p14d_r3_typ", xat_p14d_r3_shad_typ_src(), "p14d-r3-typ-run", "111", True, "Phase14D-r3-shad-typ")
        if (not (et is None)):
            return (et, 0)
        else:
            ef, _gcf = xat_p14_check_parity(comp, td, "p14d_r3_fx", xat_p14d_r3_shad_fx_src(), "p14d-r3-fx-run", "(42 99)", True, "Phase14D-r3-shad-fx")
            if (not (ef is None)):
                return (ef, 0)
            else:
                eo, _gco = xat_p14_check_parity(comp, td, "p14d_r4_o2", xat_p14d_r4_o2_src(), "p14d-r4-o2-run", "(130 5000 57 0 t t)", True, "Phase14D-r4-o2")
                if (not (eo is None)):
                    return (eo, 0)
                else:
                    es, _gcs = xat_p14_check_parity(comp, td, "p14d_r5_s23", xat_p14d_r5_s23_src(), "p14d-r5-s23-run", "(t 45 13 13 13 2 t (111 222 333) (1 2 3 4 5) (10 20 30 40 50) to (got2 got1) t)", True, "Phase14D-r5-s23")
                    if (not (es is None)):
                        return (es, 0)
                    else:
                        bp1 = xat_path_join(td, "p14d_r2_o1_elf")
                        bp2 = xat_path_join(td, "p14d_r2_o2_elf")
                        ok1, out1, err1 = xat_exec_check([bp1, "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O1")
                        if (ok1 is None):
                            return (out1, 0)
                        else:
                            ok2, out2, err2 = xat_exec_check([bp2, "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O2")
                            if (ok2 is None):
                                return (out2, 0)
                            else:
                                m1 = xat_trim(out1)
                                m2 = xat_trim(out2)
                                if ((not al_truthy(xat_contains(m1, "out of bounds"))) or al_truthy(xat_contains(m1, "Not a map"))):
                                    return (("Phase14D-r2 oob -O1 unexpected msg: " + m1), 0)
                                elif (not al_equal(m1, m2)):
                                    return (("Phase14D-r2 oob -O1 != -O2: " + m1 + " vs " + m2), 0)
                                else:
                                    ok1g, out1g, err1g = xat_exec_check([bp1, "--gc-size", "65536", "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O1 GC64K")
                                    if ((ok1g is None) or (not al_equal(xat_trim(out1g), m1))):
                                        return (("Phase14D-r2 oob -O1 GC64K mismatch: " + out1g), 0)
                                    else:
                                        ok2g, out2g, err2g = xat_exec_check([bp2, "--gc-size", "65536", "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O2 GC64K")
                                        if ((ok2g is None) or (not al_equal(xat_trim(out2g), m1))):
                                            return (("Phase14D-r2 oob -O2 GC64K mismatch: " + out2g), 0)
                                        else:
                                            return (None, gc)

# Return Phase 14E fixture testing hybrid nursery/oldgen FBIP `reverse`, inline `bytes-skip-ws`, SWAR 6k symbol hashing, and non-allocating tree/list walks.
def xat_p14e_src():
    return string_join(["(def- p14e-mkseq ((i i64) (n i64) (acc list)) -> list", "  (if (fx> i n) (reverse acc)", "    (p14e-mkseq (fx+ i 1) n (cons i acc))))", "(def- p14e-mkseq-values ((i i64) (n i64) (tag sym) (acc list))", "  (if (fx> i n) (values tag (reverse acc))", "    (p14e-mkseq-values (fx+ i 1) n tag (cons i acc))))", "(def- p14e-chk-seq ((xs list) (i i64) (n i64) (acc i64)) -> i64", "  (if (null xs)", "    (if (fx= i (fx+ n 1)) acc -1)", "    (if (fx= (car xs) i)", "      (p14e-chk-seq (cdr xs) (fx+ i 1) n (fx+ acc i))", "      -2)))", "(def- p14e-rev-rounds ((r i64) (nr i64) (acc i64)) -> i64", "  (if (fx>= r nr) acc", "    (let ((xs (p14e-mkseq 0 2000 nil)))", "      (bind (tg ys) (p14e-mkseq-values 0 2000 'rev-tag nil)", "        (let* ((zs (p14e-mkseq 0 2000 nil))", "               (s1 (p14e-chk-seq xs 0 2000 0))", "               (s2 (p14e-chk-seq ys 0 2000 0))", "               (s3 (p14e-chk-seq zs 0 2000 0)))", "          (if (and (eq tg 'rev-tag)", "                   (and (fx= s1 2001000) (and (fx= s2 2001000) (fx= s3 2001000))))", "            (p14e-rev-rounds (fx+ r 1) nr (fx+ acc s1))", "            -999))))))", "(def- p14e-rev-helper (xs) (reverse xs))", "(def- p14e-shad-rev-param ((i i64) (acc list))", "  (if (fx>= i 3)", "    (let ((reverse (lambda (x) (cons 999 x))))", "      (reverse acc))", "    (p14e-shad-rev-param (fx+ i 1) (cons i acc))))", "(def- p14e-shad-cons-loop ((i i64) (acc list))", "  (let ((cons (lambda (a b) (list b a))))", "    (if (fx>= i 3)", "      (reverse acc)", "      (p14e-shad-cons-loop (fx+ i 1) (cons i acc)))))", "(def- p14e-shad-cons-mix ((i i64) (acc list))", "  (if (fx>= i 3)", "    (reverse acc)", "    (let ((cons (lambda (a b) (list 'sc a b))))", "      (p14e-shad-cons-mix (fx+ i 1) (cons i acc)))))", "(def- p14e-nontail-rev ()", "  (let ((acc (cons 10 (cons 20 (cons 30 nil)))))", "    (let ((r (reverse acc)))", "      (list r acc))))", "(def- p14e-nontail-param ((i i64) (acc list))", "  (if (fx>= i 4)", "    (let ((r (reverse acc)))", "      (list r acc))", "    (p14e-nontail-param (fx+ i 1) (cons i acc))))", "(def- p14e-dyn-ws (s i) (bytes-skip-ws s i))", "(def- p14e-sym-lens-loop ((k i64) (lo str) (hi str))", "  (if (fx> k 33) t", "    (if (eq (sym (sub lo 0 k)) (sym (sub hi 0 k)))", "      (p14e-sym-lens-loop (fx+ k 1) lo hi)", "      nil)))", "(def- p14e-intern-6k ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc)", "    (p14e-intern-6k (fx+ i 1) n (cons (sym (cat \"sym-\" (str i))) acc))))", "(def- p14e-chk-6k ((xs list) (i i64) (n i64))", "  (if (null xs) (fx= i n)", "    (let ((s (car xs)))", "      (if (and (eq s (sym (cat \"sym-\" (str i))))", "               (eq s (sym (cat \"SYM-\" (str i)))))", "        (p14e-chk-6k (cdr xs) (fx+ i 1) n)", "        nil))))", "(def- p14e-mk-tree ((d i64))", "  (if (fx<= d 0) 1", "    (cons (p14e-mk-tree (fx- d 1)) (p14e-mk-tree (fx- d 1)))))", "(def- p14e-mk-skew ((d i64) (acc list))", "  (if (fx<= d 0) acc", "    (p14e-mk-skew (fx- d 1) (cons d acc))))", "(def- p14e-tree-count (tr)", "  (if (pairp tr)", "    (fx+ 1 (fx+ (p14e-tree-count (car tr)) (p14e-tree-count (cdr tr))))", "    1))", "(def- p14e-memq (x xs)", "  (if (null xs) nil", "    (if (eq x (car xs)) xs (p14e-memq x (cdr xs)))))", "(def- p14e-memq-pos (x xs)", "  (if (null xs) -1", "    (if (eq x (car xs)) 0", "      (let ((r (p14e-memq-pos x (cdr xs))))", "        (if (fx< r 0) -1 (fx+ r 1))))))", "(def- p14e-list-len ((xs list)) -> i64", "  (if (null xs) 0 (fx+ 1 (p14e-list-len (cdr xs)))))", "(def- p14e-list-len-tail ((xs list) (acc i64)) -> i64", "  (if (null xs) acc (p14e-list-len-tail (cdr xs) (fx+ acc 1))))", "(def p14e-run ()", "  (let* ((seq (p14e-mkseq 0 2000 nil))", "         (seq-sum (p14e-chk-seq seq 0 2000 0))", "         (rev-rounds (p14e-rev-rounds 0 3 0))", "         (cq1 (p14e-rev-helper '(10 20 30)))", "         (cq2 (p14e-rev-helper '(10 20 30)))", "         (cq-ok (and (equal cq1 '(30 20 10))", "                     (and (equal cq2 '(30 20 10))", "                          (equal '(10 20 30) (list 10 20 30)))))", "         (al1 (let ((xs (list 1 2 3))) (list (p14e-rev-helper xs) xs)))", "         (al2 (let ((xs (cons 1 (cons 2 (cons 3 nil))))) (list (p14e-rev-helper xs) xs)))", "         (sh-rev (let ((reverse (lambda (x) (cons 999 x)))) (reverse (list 1 2 3))))", "         (sh-rev-p (p14e-shad-rev-param 0 nil))", "         (sh-cons1 (p14e-shad-cons-loop 0 nil))", "         (sh-cons2 (p14e-shad-cons-mix 0 nil))", "         (nt1 (p14e-nontail-rev))", "         (nt2 (p14e-nontail-param 0 nil))", "         (ws-vec (list (bytes-skip-ws \"\" 0)", "                       (bytes-skip-ws \"abc\" 0)", "                       (bytes-skip-ws \" abc\" 0)", "                       (bytes-skip-ws \"  abc\" 0)", "                       (bytes-skip-ws \"\\t\\n\\r abc\" 0)", "                       (bytes-skip-ws (cat (bytes-byte 11) \"abc\") 0)", "                       (bytes-skip-ws (cat (bytes-byte 12) \"abc\") 0)", "                       (bytes-skip-ws (cat \" \" (bytes-byte 11) (bytes-byte 12) \"a\") 0)", "                       (bytes-skip-ws \" \" 0)", "                       (bytes-skip-ws \"   \" 0)", "                       (bytes-skip-ws (cat (bytes-byte 1) \"a\") 0)", "                       (bytes-skip-ws (cat \" \" (bytes-byte 1) \"a\") 0)", "                       (bytes-skip-ws \"abc\" -1)", "                       (bytes-skip-ws \" abc\" -1)", "                       (bytes-skip-ws \"  abc\" -1)", "                       (bytes-skip-ws \"abc\" 99)", "                       (bytes-skip-ws \"\" 99)", "                       (bytes-skip-ws \"xx  \\t abc\" 2)", "                       (let ((bytes-skip-ws (lambda (s i) 777))) (bytes-skip-ws \"  abc\" 0))", "                       (p14e-dyn-ws \" abc\" 0)", "                       (p14e-dyn-ws \"  abc\" 0)", "                       (p14e-dyn-ws \"\" -1)", "                       (p14e-dyn-ws \"abc\" 99)))", "         (lo33 \"abcdefgh1234567890_!@[-zABCDEFGH!\")", "         (hi33 \"ABCDEFGH1234567890_!@[-Zabcdefgh!\")", "         (sym-ok (and (eq (sym \"\") (sym \"\"))", "                      (and (eq 'a (sym \"A\"))", "                           (and (eq 'abcdefg (sym \"ABCDEFG\"))", "                                (and (eq 'abcdefgh (sym \"ABCDEFGH\"))", "                                     (and (eq 'abcdefgh1234567890_!@[-z (sym \"ABCDEFGH1234567890_!@[-Z\"))", "                                          (and (p14e-sym-lens-loop 0 lo33 hi33)", "                                               (and (eq (sym \"@AZ[@AZ[\") (sym \"@az[@az[\"))", "                                                    (and (not (eq (sym \"@@@@@@@@\") (sym \"````````\")))", "                                                         (and (not (eq (sym \"[[[[[[[[\") (sym \"{{{{{{{{\")))", "                                                              (and (eq (sym (cat (bytes-byte 200) \"AbCDefGH\"))", "                                                                       (sym (cat (bytes-byte 200) \"abcdefgh\")))", "                                                                   (and (eq (sym (cat \"AbC\" (bytes-byte 200) \"DefGH\"))", "                                                                            (sym (cat \"abc\" (bytes-byte 200) \"defgh\")))", "                                                                        (not (eq (sym (cat (bytes-byte 200) \"AbCDefGH\"))", "                                                                                 (sym (cat (bytes-byte 232) \"abcdefgh\"))))))))))))))))", "         (s6k (p14e-intern-6k 0 6000 nil))", "         (s6k-ok (and (fx= (len s6k) 6000)", "                      (and (p14e-chk-6k s6k 0 6000)", "                           (and (eq (car s6k) 'SYM-0)", "                                (and (eq (nth 5999 s6k) 'SYM-5999)", "                                     (not (eq (car s6k) (nth 5999 s6k))))))))", "         (tr10 (p14e-mk-tree 10))", "         (sk600 (p14e-mk-skew 600 nil))", "         (noalloc-res (list (p14e-tree-count tr10)", "                            (p14e-tree-count sk600)", "                            (car (p14e-memq 2000 seq))", "                            (p14e-memq 9999 seq)", "                            (p14e-memq-pos 1500 seq)", "                            (p14e-memq-pos 9999 seq)", "                            (p14e-list-len seq)", "                            (p14e-list-len-tail seq 0))))", "    (list seq-sum rev-rounds cq-ok al1 al2 sh-rev sh-rev-p sh-cons1 sh-cons2 nt1 nt2 ws-vec sym-ok s6k-ok noalloc-res)))"], "\n")

# Return expected output for `p14e-run`.
def xat_p14e_exp():
    return ("(2001000 6003000 t ((3 2 1) (1 2 3)) ((3 2 1) (1 2 3))" + " (999 1 2 3) (999 2 1 0) (2 ((nil 0) 1)) ((sc 1 (sc 0 nil)) 2 sc)" + " ((30 20 10) (10 20 30)) ((0 1 2 3) (3 2 1 0))" + " (0 0 1 2 4 0 0 1 1 3 0 1 0 1 2 3 0 6 777 1 2 0 3)" + " t t (2047 1201 2000 nil 1500 -1 2001 2001))")

# Run Phase 14E differential parity checks and assert >0 minor GCs under GC64K to confirm hybrid FBIP reverse and 6k symtab survival.
# !caps: (!io !fs !exec)
def xat_check_p14e(comp, td):
    e, gc = xat_p14_check_parity(comp, td, "p14e_rt_o2", xat_p14e_src(), "p14e-run", xat_p14e_exp(), True, "Phase14E")
    if (not (e is None)):
        return (e, 0)
    elif (gc <= 0):
        return (("Phase14E GC64K expected >0 minor GCs to verify hybrid nursery/oldgen FBIP reverse and 6K symtab GC survival, got " + str(gc)), 0)
    else:
        return (None, gc)

# Phase 14: run L1-LUT scanners, HAMT fast/FBIP, 4x AVX2 axpy, -O2 unroll, `pmap` arena, 14D adversarial regressions, and 14E runtime optimizations.
# !caps: (!io !fs !exec)
def xat_run_phase14(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    exp14a = "(t t t t t t t t t t)"
    exp14b = xat_p14b_exp()
    exp14c_ax = xat_p14_axpy_exp()
    exp14c_un = xat_p14_unroll_exp()
    exp14c_pm = xat_p14_pmap_exp()
    exp14d_exp = "((3 314) 3 3 1 10 t 2 1 2 1 55 t 2 1 2 314 28 7 7 314 100 200 28 7 7 314 100 200)"
    exp14d_tco = "(0 1 0 1 0 1 0 1 45 7 (210 230 17 27 37 47 57 67 77 87 2 87) 80 460)"
    exp14d_try = "(t (11 12 13 14) t (10 12 14 16))"
    e14a, gc_a = xat_p14_check_parity(comp, td, "p14a_scan_hamt", xat_p14a_src(), "p14a-run", exp14a, True, "Phase14A")
    if (not (e14a is None)):
        return e14a
    else:
        e14b, gc_b = xat_p14_check_parity(comp, td, "p14b_fbip_map", xat_p14b_src(), "p14b-run", exp14b, True, "Phase14B")
        if (not (e14b is None)):
            return e14b
        elif (gc_b <= 0):
            return ("Phase14B GC64K expected >0 minor GCs to verify old-gen CoW fallback, got " + str(gc_b))
        else:
            e14c1, gc_c1 = xat_p14_check_parity(comp, td, "p14c_axpy", xat_p14c_axpy_src(), "p14c-axpy-run", exp14c_ax, True, "Phase14C-axpy")
            if (not (e14c1 is None)):
                return e14c1
            else:
                e14c2, gc_c2 = xat_p14_check_parity(comp, td, "p14c_unroll", xat_p14c_unroll_src(), "p14c-unroll-run", exp14c_un, True, "Phase14C-unroll")
                if (not (e14c2 is None)):
                    return e14c2
                else:
                    e14c3, gc_c3 = xat_p14_check_parity(comp, td, "p14c_pmap", xat_p14c_pmap_src(), "p14c-pmap-run", exp14c_pm, True, "Phase14C-pmap")
                    if (not (e14c3 is None)):
                        return e14c3
                    else:
                        e14d1, gc_d1 = xat_p14_check_parity(comp, td, "p14d_export_fbip", xat_p14d_export_fbip_src(), "p14d-exp-run", exp14d_exp, True, "Phase14D-export-fbip")
                        if (not (e14d1 is None)):
                            return e14d1
                        else:
                            e14d2, gc_d2 = xat_p14_check_parity(comp, td, "p14d_tco_leaf_f64", xat_p14d_tco_leaf_f64_src(), "p14d-tco-run", exp14d_tco, True, "Phase14D-tco-leaf-f64")
                            if (not (e14d2 is None)):
                                return e14d2
                            else:
                                e14d3, gc_d3 = xat_p14_check_parity(comp, td, "p14d_pmap_try", xat_p14d_pmap_try_src(), "p14d-pmap-try-run", exp14d_try, None, "Phase14D-pmap-try")
                                if (not (e14d3 is None)):
                                    return e14d3
                                else:
                                    e14d4, gc_d4 = xat_check_p14d_mini_alien(cfg, td)
                                    if (not (e14d4 is None)):
                                        return e14d4
                                    else:
                                        e14d5, gc_d5 = xat_check_p14d_r2(comp, td)
                                        if (not (e14d5 is None)):
                                            return e14d5
                                        else:
                                            e14e, gc_e = xat_check_p14e(comp, td)
                                            if (not (e14e is None)):
                                                return e14e
                                            else:
                                                ms = xat_ms_since(t0)
                                                print(("  [PASS] Phase 14 (" + str(ms) + " ms): " + "L1-LUT(skip-ws/scan-atom/find-byte 0..127)+HAMT-fast(550sym/fx/mix)+" + "HAMT-FBIP(1050sym+1050int/ovw/rw/mid-lin/escape/CoW)+AVX2-4x-axpy(0..65)+" + "-O2-unroll4(asc/desc/neg/v3-LICM/i-dep)+pmap(32x4+arena-reset)+" + "14D(export-fbip/eq-tco/leaf-let/f64-xmm8/pmap-try/mini-audit/r2-shad-oob)+" + "14E(fbip-rev/inline-skip-ws/swar-hash-6ksym/noalloc) -O1==-O2==GC64K(" + str(gc_a) + "," + str(gc_b) + "," + str(gc_c1) + "," + str(gc_c2) + "," + str(gc_c3) + "," + str(gc_d1) + "," + str(gc_d2) + "," + str(gc_d3) + "," + str(gc_d4) + "," + str(gc_d5) + "," + str(gc_e) + ") OK"))
                                                return None

# Return the Phase 15 Tier-1 untrusted-JIT security fixture (E1-E4, D1-D4, H1-H3, M1, and audit cases AC1-AM6f).
def xat_p15_tier1_src():
    return string_join(["(def p15-is-err (r)", "  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))", "(def p15-is-limit-err (r)", "  (and (p15-is-err r)", "       (and (stringp (at r 1))", "            (or (fx>= (string-find (at r 1) \"Sandbox fuel limit exceeded\" 0) 0)", "                (fx>= (string-find (at r 1) \"Sandbox memory limit exceeded\" 0) 0)))))", "(def p15-ms-since (t0) !io", "  (let ((dt (- (sys-time-ns) t0)))", "    (if (< dt 0) 0 (/ dt 1000000))))", "(def p15-chk (name ok detail)", "  (if ok nil (cat name \" FAILED: \" (format-sexp detail))))", "(def p15-first-fail (xs)", "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15-first-fail (cdr xs)))))", "(def p15-rep-str (k s)", "  (if (fx<= k 0) s (p15-rep-str (fx- k 1) (cat s s))))", "(def p15-rep-list (n v acc)", "  (if (fx<= n 0) acc (p15-rep-list (fx- n 1) v (cons v acc))))", "(def p15-nest-if (n acc)", "  (if (fx<= n 0) acc (p15-nest-if (fx- n 1) (list 'if t acc 0))))", "(def p15-nest-match-or (n acc)", "  (if (fx<= n 0) acc", "    (p15-nest-match-or (fx- n 1)", "      (list 'match 'x (list (list 'or (list 'cons 'a 1) (list 'cons 'a 2)) acc) (list '_ 0)))))", "(def p15-gc-churn (n acc)", "  (if (fx<= n 0) acc", "    (let ((p (cons n (vec n (cat \"gc\" (str n))))))", "      (p15-gc-churn (fx- n 1) (fx+ acc (car p))))))", "(def p15-tier1-part1 () (!io !jit)", "  (let* ((e1a (xa-jit-sandbox '((def grab (a b c) c) (def main () (progn (bytes-u64 123456789) (grab)))) \"main\" nil \"none\" 1048576 100000))", "         (e1b (xa-jit-sandbox '((def main () (cons))) \"main\" nil \"none\" 1048576 100000))", "         (e2a (xa-jit-sandbox '((def main () (string-length (cat 0)))) \"main\" nil \"none\" 1048576 100000))", "         (e2b (xa-jit-sandbox '((def main () (string-length (cat 524288)))) \"main\" nil \"none\" 1048576 100000))", "         (e2c (xa-jit-sandbox '((def main () (char-code-at (string-append 0) 0))) \"main\" nil \"none\" 1048576 100000))", "         (e3p (xa-jit-sandbox '((let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0))) (def main () 0)) \"main\" nil \"none\" 1048576 100000))", "         (e4  (xa-jit-sandbox '((def main () (let ((quote (__xa_raw_i64_struct 'forged 1 2))) (__xa_raw_i64_ref quote 1)))) \"main\" nil \"none\" 1048576 100000))", "         (d1  (xa-jit-sandbox '((def mkv (n v) (if (fx<= n 0) v (mkv (fx- n 1) (vec v)))) (def main () (len (str (mkv 20000 0))))) \"main\" nil \"none\" 4194304 5000000))", "         (t-d2 (sys-time-ns))", "         (d2  (xa-jit-sandbox '((def sq (k x) (if (fx<= k 0) x (sq (fx- k 1) (* x x)))) (def main () (str (sq 16 (* 1000000000 1000000000))))) \"main\" nil \"none\" 1048576 1000000))", "         (ms-d2 (p15-ms-since t-d2))", "         (s64k (p15-rep-str 16 \"A\"))", "         (d3-forms (list '(def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (list 'def 'main nil (list 'mkdag 14 s64k))))", "         (d3  (xa-jit-sandbox d3-forms \"main\" nil \"none\" 65536 100000))", "         (d4a (xa-jit-sandbox (list (list 'def 'main nil (p15-nest-if 200 1))) \"main\" nil \"none\" 1048576 100000))", "         (d4b (xa-jit-sandbox (list (list 'def 'main '(x) (p15-nest-match-or 20 1))) \"main\" '(nil) \"none\" 1048576 100000))", "         (d4c (xa-jit-sandbox '((def main (x) (match x ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) (_ 0)))) \"main\" '(nil) \"none\" 1048576 100000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"E1-arity-grab\" (p15-is-err e1a) e1a)", "        (p15-chk \"E1-arity-cons\" (p15-is-err e1b) e1b)", "        (p15-chk \"E2-cat-0\" (p15-is-err e2a) e2a)", "        (p15-chk \"E2-cat-524288\" (p15-is-err e2b) e2b)", "        (p15-chk \"E2-str-append-0\" (p15-is-err e2c) e2c)", "        (p15-chk \"E3-pure-reject\" (p15-is-err e3p) e3p)", "        (p15-chk \"E4-quote-raw\" (p15-is-err e4) e4)", "        (p15-chk \"D1-vec20k-str\" (or (p15-is-err d1) (equal d1 #(ok 60001))) d1)", "        (p15-chk \"D2-bigint-str\" (and (p15-is-err d2) (< ms-d2 5000)) (list d2 ms-d2))", "        (p15-chk \"D3-evac-dag\" (equal d3 #(err \"Sandbox memory limit exceeded\")) d3)", "        (p15-chk \"D4a-if200-depth\" (p15-is-err d4a) d4a)", "        (p15-chk \"D4b-match-or20\" (or (p15-is-err d4b) (equal d4b #(ok 0))) d4b)", "        (p15-chk \"D4c-match-orbomb\" (p15-is-err d4c) d4c)))))", "(def p15-tier1-part2 () (!io !jit)", "  (let* ((t-h1a (sys-time-ns))", "         (h1a (xa-jit-sandbox '((def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (def main () (equal (mkdag 45 1) (mkdag 45 1)))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1a (p15-ms-since t-h1a))", "         (t-h1b (sys-time-ns))", "         (h1b (xa-jit-sandbox '((def mkv32 (x) (vec x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x)) (def mkvdag (n x) (if (fx<= n 0) x (mkvdag (fx- n 1) (mkv32 x)))) (def main () (put (map) (mkvdag 10 1) 42))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1b (p15-ms-since t-h1b))", "         (t-h1c (sys-time-ns))", "         (h1c (xa-jit-sandbox '((def sq (k x) (if (fx<= k 0) x (sq (fx- k 1) (* x x)))) (def main () (let* ((a (sq 11 (* 1000000000 1000000000))) (b (+ (sq 8 (* 1000000000 1000000000)) 3))) (/ a b)))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1c (p15-ms-since t-h1c))", "         (t-h1d (sys-time-ns))", "         (h1d (xa-jit-sandbox '((def mkstr (n s) (if (fx<= n 0) s (mkstr (fx- n 1) (cat s s)))) (def main () (let* ((hay (mkstr 16 \"a\")) (ndl (cat (mkstr 15 \"a\") \"b\"))) (string-find hay ndl 0)))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1d (p15-ms-since t-h1d))", "         (h2a (xa-jit-sandbox '((def main () (values 1 2 3 4 (lambda () 0)))) \"main\" nil \"none\" 1048576 100000))", "         (ch1 (p15-gc-churn 15000 0))", "         (h2b (xa-jit-sandbox '((def main () (values 1 2 3 4 (lambda () 0) (cons 9 10)))) \"main\" nil \"none\" 1048576 100000))", "         (ch2 (p15-gc-churn 15000 0))", "         (h3  (xa-jit-sandbox '((def sloop (i n) (if (fx>= i n) i (let* ((k (cat \"h3_sym_\" (str i) \"_pad_0123456789abcdef\")) (sl (slice k 0 (len k))) (_ (slice-to-symbol sl))) (sloop (fx+ i 1) n)))) (def main () (sloop 0 10000))) \"main\" nil \"none\" 65536 1000000))", "         (m1a (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 0 1000))", "         (m1b (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 1048576 -1))", "         (m1c (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" \"bad\" 1000))", "         (m1d (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 1048576 \"bad\"))", "         (m1e (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" -64 1000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"H1a-equal-dag\" (and (p15-is-limit-err h1a) (< ms-h1a 5000)) (list h1a ms-h1a))", "        (p15-chk \"H1b-hash-dag32\" (and (p15-is-limit-err h1b) (< ms-h1b 5000)) (list h1b ms-h1b))", "        (p15-chk \"H1c-bigint-divmod\" (and (p15-is-limit-err h1c) (< ms-h1c 5000)) (list h1c ms-h1c))", "        (p15-chk \"H1d-strfind-64k\" (and (p15-is-limit-err h1d) (< ms-h1d 5000)) (list h1d ms-h1d))", "        (p15-chk \"H2a-mv5-gc\" (and (equal h2a #(ok 1)) (fx= ch1 112507500)) (list h2a ch1))", "        (p15-chk \"H2b-mv6-gc\" (and (equal h2b #(ok 1)) (fx= ch2 112507500)) (list h2b ch2))", "        (p15-chk \"H3-slice-sym-oom\" (p15-is-err h3) h3)", "        (p15-chk \"M1a-mem0\" (p15-is-err m1a) m1a)", "        (p15-chk \"M1b-steps-neg\" (p15-is-err m1b) m1b)", "        (p15-chk \"M1c-mem-str\" (p15-is-err m1c) m1c)", "        (p15-chk \"M1d-steps-str\" (p15-is-err m1d) m1d)", "        (p15-chk \"M1e-mem-neg\" (p15-is-err m1e) m1e)))))", "(def p15-tier1-part3 () (!io !jit !actors)", "  (let* ((ac1a (xa-jit-sandbox '((def export (x) x) (def main () (export (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))", "         (ac1b (xa-jit-sandbox '((def def (x) x) (def main () (def (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))", "         (ac1c (xa-jit-sandbox '((def setq (x) x) (def main () (setq (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))", "         (ah1a (xa-jit-sandbox '((def main () (funcall -))) \"main\" nil \"none\" 1048576 100000))", "         (ah1b (xa-jit-sandbox '((def main () (apply - '()))) \"main\" nil \"none\" 1048576 100000))", "         (am1  (xa-jit-sandbox '((def main () (apply + 1 42))) \"main\" nil \"none\" 1048576 100000))", "         (am3a (xa-jit-sandbox '((def lp (i v acc) (if (fx<= i 0) acc (lp (fx- i 1) v (fx+ acc (i64-vec-sum v))))) (def main () (lp 20 (i64-vec-make 65536 1) 0))) \"main\" nil \"none\" 4194304 5000))", "         (am3b (xa-jit-sandbox '((def dbl (n x acc) (if (fx<= n 0) acc (dbl (fx- n 1) x (cons x acc)))) (def lp (i v acc) (if (fx<= i 0) acc (lp (fx- i 1) v (f64+ acc (f64-vec-sum v))))) (def main () (lp 20 (f64-vec-from-list (dbl 16384 (f64 1) nil)) (f64 0)))) \"main\" nil \"none\" 4194304 5000))", "         (am4-forms (list (list 'def 'main nil (list 'len (list 'quote (p15-rep-list 4000 1 nil))))))", "         (am4  (xa-jit-sandbox am4-forms \"main\" nil \"none\" 1048576 100000))", "         (am5a (xa-jit-sandbox '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (string-to-number (dbl 16 \" \")))) \"main\" nil \"none\" 4194304 5000))", "         (am5b (xa-jit-sandbox '((def mk (n acc) (if (fx<= n 0) acc (mk (fx- n 1) (cons n acc)))) (def lp (k xs) (if (fx<= k 0) (car xs) (lp (fx- k 1) (reverse xs)))) (def main () (lp 10 (mk 1000 nil)))) \"main\" nil \"none\" 4194304 5000))", "         (t-5c (sys-time-ns))", "         (am5c (xa-jit-sandbox '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (string-to-symbol (dbl 16 \"a\")))) \"main\" nil \"none\" 4194304 50000))", "         (ms-5c (p15-ms-since t-5c))", "         (_sh1 (progn (send (self) 'hm1) (send (self) 'hm2) (recv-match ('hm2 'ok) ((:after 100) 'to))))", "         (am6a (xa-jit-sandbox '((def main () !actors (send (self) '(sb1 \"jit-data\")) (send (self) 'sb2) (recv-match ('sb2 'ok) ((:after 100) 'to)))) \"main\" nil \"actors\" 1048576 100000))", "         (_ch6 (p15-gc-churn 15000 0))", "         (am6a-host (recv-match ('hm1 'host-ok) ((:after 100) 'host-lost)))", "         (am6b (xa-jit-sandbox '((def mk (n acc) (if (fx<= n 0) acc (mk (fx- n 1) (cons n acc)))) (def lp (k acc) (if (fx<= k 0) (len acc) (let ((nacc (mk 40 acc))) (with-arena (cons 1 2) 42) (lp (fx- k 1) nacc)))) (def main () (lp 100 nil))) \"main\" nil \"none\" 4096 100000))", "         (am6c (xa-jit-sandbox '((def main () (let ((v (u8-vec-make 65536 0))) (u8-vec-find v 1 0)))) \"main\" nil \"none\" 4194304 50))", "         (am6d (xa-jit-sandbox '((def mut ((v !vec)) -> !vec (vec-set v 0 99)) (def main () (let ((s (vec 1 2 3)) (f mut)) (funcall f s) (vec-ref s 0)))) \"main\" nil \"none\" 1048576 100000))", "         (am6e (xa-jit-sandbox '((def main () (let (((v !vec) (vec 1 2 3))) (let ((a (or v nil))) (vec-set v 0 99) (vec-ref a 0))))) \"main\" nil \"none\" 1048576 100000))", "         (am6f (xa-jit-sandbox '((def main () (recv-match ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) ((:after 0) 0)))) \"main\" nil \"actors\" 1048576 100000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"AC1-export-shadow\" (p15-is-err ac1a) ac1a)", "        (p15-chk \"AC1-def-shadow\" (p15-is-err ac1b) ac1b)", "        (p15-chk \"AC1-setq-shadow\" (p15-is-err ac1c) ac1c)", "        (p15-chk \"AH1-funcall-minus0\" (p15-is-err ah1a) ah1a)", "        (p15-chk \"AH1-apply-minus0\" (p15-is-err ah1b) ah1b)", "        (p15-chk \"AM1-apply-nonlist\" (p15-is-err am1) am1)", "        (p15-chk \"AM3-i64vecsum-fuel\" (equal am3a #(err \"Sandbox fuel limit exceeded\")) am3a)", "        (p15-chk \"AM3-f64vecsum-fuel\" (equal am3b #(err \"Sandbox fuel limit exceeded\")) am3b)", "        (p15-chk \"AM4-flat-list4000\" (equal am4 #(ok 4000)) am4)", "        (p15-chk \"AM5a-s2n-ws-fuel\" (equal am5a #(err \"Sandbox fuel limit exceeded\")) am5a)", "        (p15-chk \"AM5b-rev-fuel\" (equal am5b #(err \"Sandbox fuel limit exceeded\")) am5b)", "        (p15-chk \"AM5c-sym-big-mem\" (and (equal am5c #(err \"Sandbox memory limit exceeded\")) (< ms-5c 2000)) (list am5c ms-5c))", "        (p15-chk \"AM6a-stash-iso\" (and (equal am6a #(ok ok)) (eq am6a-host 'host-ok)) (list am6a am6a-host))", "        (p15-chk \"AM6b-arena-mem\" (equal am6b #(err \"Sandbox memory limit exceeded\")) am6b)", "        (p15-chk \"AM6c-u8find-fuel\" (equal am6c #(err \"Sandbox fuel limit exceeded\")) am6c)", "        (p15-chk \"AM6d-uniq-fnval\" (p15-is-err am6d) am6d)", "        (p15-chk \"AM6e-uniq-or\" (p15-is-err am6e) am6e)", "        (p15-chk \"AM6f-recv-orbomb\" (p15-is-err am6f) am6f)))))", "(def p15-tier1-run () (!io !jit !actors)", "  (let ((r1 (p15-tier1-part1)))", "    (if (not (equal r1 \"OK\")) r1", "      (let ((r2 (p15-tier1-part2)))", "        (if (not (equal r2 \"OK\")) r2 (p15-tier1-part3))))))"], "\n")

# Return the Phase 15 Tier-2 OS-isolated seccomp-bpf sandbox fixture (`xa-jit-sandbox-isolated` limits, timeouts, caps, packed vecs, and E1-H1).
def xat_p15_tier2_src():
    return string_join(["(def p15-is-err (r)", "  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))", "(def p15-err-has (r sub)", "  (and (p15-is-err r)", "       (and (stringp (at r 1))", "            (fx>= (string-find (at r 1) sub 0) 0))))", "(def p15-ms-since (t0) !io", "  (let ((dt (- (sys-time-ns) t0)))", "    (if (< dt 0) 0 (/ dt 1000000))))", "(def p15-chk (name ok detail)", "  (if ok nil (cat name \" FAILED: \" (format-sexp detail))))", "(def p15-first-fail (xs)", "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15-first-fail (cdr xs)))))", "(def p15-tier2-run () (!io !jit)", "  (let* ((ok-forms '((def fact (n acc) (if (<= n 1) acc (fact (- n 1) (* acc n))))", "                     (def main (x)", "                       (let ((m (put (put (map) 'a x) 'b (* x 2))))", "                         (list (+ x 10) (fact 30 1) (list (get m 'a) (get m 'b) (len m)) \"seccomp-ok\")))))", "         (r-ok (xa-jit-sandbox-isolated ok-forms \"main\" '(21) \"none\" 4194304 1000000 5000))", "         (exp-ok #(ok (31 265252859812191058636308480000000 (21 42 2) \"seccomp-ok\")))", "         (t-sp (sys-time-ns))", "         (r-sp (xa-jit-sandbox-isolated '((def spin (n) (spin (+ n 1)))) \"spin\" '(0) \"none\" 1048576 1000000000 300))", "         (ms-sp (p15-ms-since t-sp))", "         (r-oom (xa-jit-sandbox-isolated '((def oom (n acc) (if (<= n 0) acc (oom (- n 1) (cons n acc))))) \"oom\" '(50000 nil) \"none\" 65536 1000000 5000))", "         (r-cio (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"io\" 1048576 100000 5000))", "         (r-cfs (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"fs-ro\" 1048576 100000 5000))", "         (r-blm (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 0 100000 5000))", "         (r-bls (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 1048576 0 5000))", "         (r-blt (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 1048576 100000 0))", "         (r-6arg (xa-jit-sandbox-isolated '((def main (x) (+ x 10))) \"main\" '(32) \"none\" 1048576 100000))", "         (r-raw (xa-jit-sandbox-isolated \"(def main () (+ 19 23))\" \"main\" nil \"none\" 1048576 100000 5000))", "         (r-big (xa-jit-sandbox-isolated '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (cat (dbl 22 \"A\") \"BBBB\"))) \"main\" nil \"none\" 33554432 1000000 5000))", "         (r-e1  (xa-jit-sandbox-isolated '((def grab (a b c) c) (def main () (progn (bytes-u64 123456789) (grab)))) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-e2  (xa-jit-sandbox-isolated '((def main () (string-length (cat 0)))) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-e3  (xa-jit-sandbox-isolated '((let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0))) (def main () 0)) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-e4  (xa-jit-sandbox-isolated '((def main () (let ((quote (__xa_raw_i64_struct 'forged 1 2))) (__xa_raw_i64_ref quote 1)))) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-d1  (xa-jit-sandbox-isolated '((def mkv (n v) (if (fx<= n 0) v (mkv (fx- n 1) (vec v)))) (def main () (len (str (mkv 20000 0))))) \"main\" nil \"none\" 4194304 5000000 5000))", "         (r-rec (xa-jit-sandbox-isolated '((def rec (n) (if (fx<= n 0) 0 (fx+ 1 (rec (fx- n 1))))) (def main () (rec 400000))) \"main\" nil \"none\" 1048576 1000000 5000))", "         (r-h1  (xa-jit-sandbox-isolated '((def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (def main () (equal (mkdag 45 1) (mkdag 45 1)))) \"main\" nil \"none\" 1048576 50000 5000))", "         (r-pv  (xa-jit-sandbox-isolated '((def main (a b c) (list (f32-vec-make 4 (f64 2)) (i32-vec-make 4 7) (u8-vec-make 4 9) (f32-vec-len a) (i32-vec-len b) (u8-vec-len c)))) \"main\" (list (f32-vec-make 2 (f64 1)) (i32-vec-make 3 5) (u8-vec-make 5 8)) \"none\" 4194304 100000 5000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"T2-valid-bigint-map\" (equal r-ok exp-ok) r-ok)", "        (p15-chk \"T2-spin-timeout\" (and (p15-err-has r-sp \"Isolated sandbox timeout\") (< ms-sp 2000)) (list r-sp ms-sp))", "        (p15-chk \"T2-oom\" (p15-is-err r-oom) r-oom)", "        (p15-chk \"T2-cap-io\" (p15-err-has r-cio \"caps=none\") r-cio)", "        (p15-chk \"T2-cap-fsro\" (p15-err-has r-cfs \"caps=none\") r-cfs)", "        (p15-chk \"T2-bad-lim-mem\" (p15-err-has r-blm \"invalid limits\") r-blm)", "        (p15-chk \"T2-bad-lim-steps\" (p15-err-has r-bls \"invalid limits\") r-bls)", "        (p15-chk \"T2-bad-lim-to\" (p15-err-has r-blt \"invalid limits\") r-blt)", "        (p15-chk \"T2-6arg-default-to\" (equal r-6arg #(ok 42)) r-6arg)", "        (p15-chk \"T2-raw-src-str\" (equal r-raw #(ok 42)) r-raw)", "        (p15-chk \"T2-big-reply\" (or (p15-err-has r-big \"Isolated sandbox reply too large\") (or (p15-err-has r-big \"Sandbox memory limit exceeded\") (p15-err-has r-big \"memory\"))) r-big)", "        (p15-chk \"T2-E1\" (p15-is-err r-e1) r-e1)", "        (p15-chk \"T2-E2\" (p15-is-err r-e2) r-e2)", "        (p15-chk \"T2-E3\" (p15-is-err r-e3) r-e3)", "        (p15-chk \"T2-E4\" (p15-is-err r-e4) r-e4)", "        (p15-chk \"T2-D1\" (or (p15-is-err r-d1) (equal r-d1 #(ok 60001))) r-d1)", "        (p15-chk \"T2-deep-rec\" (p15-is-err r-rec) r-rec)", "        (p15-chk \"T2-H1-equal\" (p15-is-err r-h1) r-h1)", "        (p15-chk \"T2-pvec32-u8\" (and (vecp r-pv) (and (eq (at r-pv 0) 'ok) (equal (cdr (cdr (cdr (at r-pv 1)))) '(2 3 5)))) r-pv)))))"], "\n")

# Phase 15B: verify AOT pure `setq` rejection, 2MiB actor deep-vector `str` survival, and A-H2 `f64->int`/shadowing parity.
# !caps: (!fs !exec)
def xat_run_p15b_aot(comp, td):
    lp_e3 = xat_path_join(td, "p15_e3_aot.aln")
    b_e3_1 = xat_path_join(td, "p15_e3_o1")
    b_e3_2 = xat_path_join(td, "p15_e3_o2")
    lp_d1 = xat_path_join(td, "p15_d1_actor.aln")
    b_d1_1 = xat_path_join(td, "p15_d1_o1")
    b_d1_2 = xat_path_join(td, "p15_d1_o2")
    lp_ah2 = xat_path_join(td, "p15_ah2_aot.aln")
    b_ah2_1 = xat_path_join(td, "p15_ah2_o1")
    b_ah2_2 = xat_path_join(td, "p15_ah2_o2")
    src_e3 = "(let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0)))\n(def main () 0)\n"
    src_d1 = string_join(["(def- p15-mkv (n v) (if (fx<= n 0) v (p15-mkv (fx- n 1) (vec v))))", "(def p15-d1-actor () (!actors !try)", "  (let* ((me (self))", "         (_ (spawn (lambda ()", "                     (let ((r (xa-try (lambda () (len (str (p15-mkv 20000 0)))))))", "                       (send me (and (vecp r) (fx>= (len r) 2)", "                                     (or (eq (at r 0) 'err)", "                                         (and (eq (at r 0) 'ok) (numberp (at r 1)) (fx> (at r 1) 0)))))))", "                   nil)))", "    (recv-timeout 5000)))"], "\n")
    src_ah2 = string_join(["(def cat (x) x)", "(def len (x) \"abc\")", "(def error (x) 0)", "(def- k (n) n)", "(def typed-id ((n int)) -> int n)", "(def apply-bi (vec-len x) (vec-len x))", "(def apply-fx (fx+ x) (progn (fx+ x \"ok\") x))", "(def p15-ah2-run ()", "  (let* ((a (f64->int (f64* (f64 1000000000) (f64 2000000000))))", "         (b (int (f64* (f64 1000000000) (f64 2000000000))))", "         (c (cat 42))", "         (d (k (len 0)))", "         (e (if nil \"ok\" (error 0)))", "         (f (apply-bi (lambda (v) \"ok\") 42))", "         (g (apply-fx (lambda (u s) s) (typed-id 7))))", "    (list a (+ a 1) b (+ b 2) c d e f g)))"], "\n")
    exp_ah2 = "(2000000000000000000 2000000000000000001 2000000000000000000 2000000000000000002 42 \"abc\" 0 \"ok\" 7)"
    write_file(lp_e3, src_e3)
    write_file(lp_d1, src_d1)
    write_file(lp_ah2, src_ah2)
    return xat_first_err([xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp_e3, "--out-elf", b_e3_1], ["Pure error"], "Phase15B E3 AOT -O1 setq rejected"), xat_expect_fail_tokens([comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", lp_e3, "--out-elf", b_e3_2], ["Pure error"], "Phase15B E3 AOT -O2 setq rejected"), xat_compile_elf(comp, "xa-compile-to-elf-packed", lp_d1, b_d1_1, "Phase15B D1 actor -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp_d1, b_d1_2, "Phase15B D1 actor -O2"), xat_call_ok(b_d1_1, "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor -O1"), xat_call_ok(b_d1_2, "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor -O2"), xat_cmd_call_ok(b_d1_2, "--gc-size", "65536", "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor GC64K"), xat_compile_elf(comp, "xa-compile-to-elf-packed", lp_ah2, b_ah2_1, "Phase15B A-H2 AOT -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp_ah2, b_ah2_2, "Phase15B A-H2 AOT -O2"), xat_call_ok(b_ah2_1, "p15-ah2-run", exp_ah2, "Phase15B A-H2 AOT -O1 run"), xat_call_ok(b_ah2_2, "p15-ah2-run", exp_ah2, "Phase15B A-H2 AOT -O2 run"), xat_cmd_call_ok(b_ah2_2, "--gc-size", "65536", "p15-ah2-run", exp_ah2, "Phase15B A-H2 AOT GC64K")])

# Concatenate `n` copies of a string chunk to build large hostile CLI test inputs (e.g., 400k-digit integer).
def xat_p15_repeat_chunk(n, chunk, acc):
    if (n <= 0):
        return bytes_concat(acc)
    else:
        return xat_p15_repeat_chunk(al_wrap((n - 1)), chunk, cons(chunk, acc))

# Probe `/proc/<pid>/status` of `--sandbox-worker` to verify the kernel actually activates `Seccomp: 2` and `NoNewPrivs: 1`.
# !caps: !exec
def xat_check_p15_seccomp_kernel(comp, td):
    fifo = xat_path_join(td, "p15_sc_chk.fifo")
    sh = string_join(["PATH=/usr/bin:/bin", "fifo=\"$2\"", "rm -f \"$fifo\"", "mkfifo \"$fifo\" || exit 2", "sleep 5 > \"$fifo\" 2>/dev/null &", "spid=$!", "\"$1\" --sandbox-worker < \"$fifo\" >/dev/null 2>&1 &", "wpid=$!", "out=\"\"", "i=0", "while [ \"$i\" -lt 60 ]; do", "  if [ -r \"/proc/$wpid/status\" ]; then", "    st=$(grep -E '^(Seccomp|NoNewPrivs):' \"/proc/$wpid/status\" 2>/dev/null)", "    out=\"$st\"", "    case \"$st\" in", "      *Seccomp:*2*) break ;;", "    esac", "  else", "    kill -0 \"$wpid\" 2>/dev/null || break", "  fi", "  sleep 0.025", "  i=$((i + 1))", "done", "kill -9 \"$wpid\" \"$spid\" 2>/dev/null || true", "wait \"$wpid\" 2>/dev/null || true", "wait \"$spid\" 2>/dev/null || true", "rm -f \"$fifo\"", "printf '%s\\n' \"$out\""], "\n")
    res = sys_exec(["/bin/sh", "-c", sh, "_", comp, fifo], "")
    rc = head(res)
    out = head(tail(res))
    err = nth(2, res)
    tok_sc = ("Seccomp:" + bytes_byte(9) + "2")
    tok_nnp = ("NoNewPrivs:" + bytes_byte(9) + "1")
    if (not al_num_eq(rc, 0)):
        return ("Phase15D B-M3 live kernel seccomp probe exited rc=" + str(rc) + " err=" + xat_trunc(err, 200))
    elif (al_truthy(xat_contains(out, tok_sc)) and al_truthy(xat_contains(out, tok_nnp))):
        return None
    else:
        return ("Phase15D B-M3 live kernel seccomp FAILED (expected Seccomp:2 + NoNewPrivs:1), got: " + xat_trunc(out, 200))

# Phase 15D: verify live seccomp-bpf kernel activation plus CLI `--safe-jit` / `--sandbox` flags, arg validation, timeouts, and hostile BigInt bounds.
# !caps: (!io !fs !exec)
def xat_run_p15d_cli(cli_bin, comp, td):
    e_sc = xat_check_p15_seccomp_kernel(comp, td)
    if (not (e_sc is None)):
        return e_sc
    elif (al_equal(cli_bin, "") or (xat_stat_exists(cli_bin) is None)):
        return None
    else:
        f_ok = xat_path_join(td, "p15_cli_ok.aln")
        f_args = xat_path_join(td, "p15_cli_args.aln")
        f_bad = xat_path_join(td, "p15_cli_bad.aln")
        f_loop = xat_path_join(td, "p15_cli_loop.aln")
        f_farg_prog = xat_path_join(td, "p15_cli_farg_prog.aln")
        f_farg_dat = xat_path_join(td, "p15_cli_farg_dat.txt")
        f_big = xat_path_join(td, "p15_cli_bh1_big.aln")
        d100 = xat_p15_repeat_chunk(10, "9999999999", None)
        d1000 = xat_p15_repeat_chunk(10, d100, None)
        d400k = xat_p15_repeat_chunk(400, d1000, None)
        write_file(f_ok, "(def main () (+ 20 22))\n")
        write_file(f_args, "(def main (a b) (+ a b))\n")
        write_file(f_bad, "(def main () (read-file \"/etc/passwd\"))\n")
        write_file(f_loop, "(def spin (n) (spin (+ n 1)))\n(def main () (spin 0))\n")
        write_file(f_farg_prog, "(def main (s) (cat \"GOT:\" s))\n")
        write_file(f_farg_dat, "hello-safe-jit")
        write_file(f_big, ("(def main () " + d400k + ")\n"))
        e_core = xat_first_err([xat_expect_ok_exact([cli_bin, "--compiler", comp, "--jit-aln", f_ok, "--safe-jit", "--call", "main"], "42", "Phase15D cli --safe-jit ok"), xat_expect_ok_exact([cli_bin, "--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(20 22)"], "42", "Phase15D cli --safe-jit args"), xat_expect_ok_exact([cli_bin, "--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(20 22) ; ok"], "42", "Phase15D cli --safe-jit args trailing comment"), xat_expect_ok_exact([cli_bin, "--compiler", comp, "--jit-aln", f_farg_prog, "--safe-jit", "--call", "main", "--raw", "--file-arg", f_farg_dat], "GOT:hello-safe-jit", "Phase15D cli --safe-jit --file-arg"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(1 . 2)"], ["invalid --args"], "Phase15D cli --safe-jit rejects dotted --args"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "(20 22) (99)"], ["invalid --args"], "Phase15D cli --safe-jit rejects trailing form in --args"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--jit-aln", f_args, "--safe-jit", "--call", "main", "--args", "42"], ["invalid --args"], "Phase15D cli --safe-jit rejects non-list --args"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--jit-aln", f_ok, "--safe-jit", "--call", "main", "--json"], ["\"ok\":true", "\"mode\":\"safe-jit\""], "Phase15D cli --safe-jit --json"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--jit-aln", f_bad, "--safe-jit", "--call", "main"], None, "Phase15D cli --safe-jit bad-file"), xat_expect_fail_stdout_tokens([cli_bin, "--compiler", comp, "--jit-aln", f_bad, "--safe-jit", "--call", "main", "--json"], ["\"ok\":false"], "Phase15D cli --safe-jit bad-file --json"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--jit-aln", f_ok, "--safe-jit", "--caps", "io", "--call", "main"], ["none"], "Phase15D cli --safe-jit rejects non-none caps"), xat_expect_ok_exact([cli_bin, "--compiler", comp, "--jit-aln", f_ok, "--sandbox", "--call", "main"], "42", "Phase15D cli --sandbox ok"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--jit-aln", f_bad, "--sandbox", "--call", "main"], None, "Phase15D cli --sandbox bad-file")])
        if (not (e_core is None)):
            return e_core
        else:
            t0 = sys_time_ns()
            res = sys_exec([cli_bin, "--compiler", comp, "--jit-aln", f_loop, "--safe-jit", "--max-steps", "1000000000", "--timeout-ms", "300", "--call", "main"], "")
            ms = xat_ms_since(t0)
            comb = string_downcase((head(tail(res)) + nth(2, res)))
            if al_num_eq(head(res), 0):
                return "Phase15D cli --safe-jit timeout expected non-zero rc, got 0"
            elif (ms >= 2500):
                return ("Phase15D cli --safe-jit timeout took too long: " + str(ms) + " ms")
            elif (not al_truthy(xat_contains(comb, "timeout"))):
                return ("Phase15D cli --safe-jit timeout missing 'timeout' token in: " + xat_trunc(comb, 200))
            else:
                t1 = sys_time_ns()
                rb = sys_exec([cli_bin, "--compiler", comp, "--jit-aln", f_big, "--safe-jit", "--timeout-ms", "300", "--max-bytes", "65536", "--call", "main"], "")
                msb = xat_ms_since(t1)
                if al_num_eq(head(rb), 0):
                    return "Phase15D B-H1 big-int parse expected non-zero rc, got 0"
                elif (msb >= 2500):
                    return ("Phase15D B-H1 big-int parse took too long (host parse?): " + str(msb) + " ms")
                else:
                    return None

# Phase 15E: host-provided arguments of by-name JIT/sandbox entries must never be updated in place.
# Entries are resolved by name (bypassing the first-class-use check of the uniqueness checker), so
# "!" (unique) parameters on host-callable functions are rejected; "!" helpers (def-) stay legal.
# Return shared error-vector predicate helpers (`p15u-err`, `p15u-uq`) for Phase 15E unique-entry tests.
def xat_p15u_err_p_src():
    return "(def p15u-err (r) (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))\n(def p15u-uq (r) (and (p15u-err r) (and (stringp (at r 1)) (fx>= (string-find (at r 1) \"Uniqueness error\" 0) 0))))\n"

# one case = (name ctor entry-source unchanged-expr); h is the host value
def xat_p15u_case_src(nm, ctor, entry, unchanged):
    esrc = ("'(" + entry + ")")
    return ("(def p15u-" + nm + "-sb () !jit (let* ((h " + ctor + ") (r (xa-jit-sandbox " + esrc + " \"entry\" (list h) \"none\" 1048576 100000))) (and " + unchanged + " (p15u-uq r))))\n" + "(def p15u-" + nm + "-st () !jit (let* ((h " + ctor + ") (r (xa-jit-sandbox-stats " + esrc + " \"entry\" (list h) \"none\" 1048576 100000))) (and " + unchanged + " (p15u-uq r))))\n" + "(def p15u-" + nm + "-jc () (!jit !try) (let* ((h " + ctor + ") (r (xa-try (lambda () (xa-jit-call " + esrc + " \"entry\" (list h)))))) (and " + unchanged + " (p15u-err r))))\n")

# Return the 7 mutable-container type tags tested as rejected `!` parameters on JIT/sandbox entries.
def xat_p15u_names():
    return ["vec", "map", "i64", "f64", "f32", "i32", "u8"]

# Return the Phase 15E fixture testing all 7 container types + export/literal/fn cases (rejected) and internal `def-` `!` helpers (allowed).
def xat_p15u_src():
    return (xat_p15u_err_p_src() + xat_p15u_case_src("vec", "(vec 1 2)", "(def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 7))) 0))", "(equal (vec-ref h 0) 1)") + xat_p15u_case_src("map", "(put (map) \"k\" 1)", "(def entry ((q !map)) -> i64 (let* ((q2 (put q \"k\" 7))) 0))", "(equal (get h \"k\") 1)") + xat_p15u_case_src("i64", "(i64-vec-make 2 1)", "(def entry ((q !i64-vec)) -> i64 (let* ((q2 (i64-vec-set q 0 7))) 0))", "(equal (i64-vec-ref h 0) 1)") + xat_p15u_case_src("f64", "(f64-vec-from-list (list (f64 1) (f64 2)))", "(def entry ((q !f64-vec)) -> i64 (let* ((q2 (f64-vec-set q 0 (f64 7)))) 0))", "(equal (f64->int (f64-vec-ref h 0)) 1)") + xat_p15u_case_src("f32", "(f32-vec-make 2 (f64 1))", "(def entry ((q !f32-vec)) -> i64 (let* ((q2 (f32-vec-set q 0 (f64 7)))) 0))", "(equal (f64->int (f32-vec-ref h 0)) 1)") + xat_p15u_case_src("i32", "(i32-vec-make 2 1)", "(def entry ((q !i32-vec)) -> i64 (let* ((q2 (i32-vec-set q 0 7))) 0))", "(equal (i32-vec-ref h 0) 1)") + xat_p15u_case_src("u8", "(u8-vec-make 2 1)", "(def entry ((q !u8-vec)) -> i64 (let* ((q2 (u8-vec-set q 0 7))) 0))", "(equal (u8-vec-ref h 0) 1)") + xat_p15u_case_src("exp", "(vec 1 2)", "(export entry) (def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 7))) 0))", "(equal (vec-ref h 0) 1)") + xat_p15u_case_src("lit", "(vec \"host\" 2)", "(def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 \"sandbox-literal\"))) 0))", "(equal (vec-ref (churn-vec h 2000) 0) \"host\")") + xat_p15u_case_src("fn", "(vec \"host\" 2)", "(def f (x) x) (def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 f))) 0))", "(equal (vec-ref (churn-vec h 2000) 0) \"host\")") + "(def churn-vec (v n) (if (fx<= n 0) v (let ((_ (list n n n n))) (churn-vec v (fx- n 1)))))\n" + "(def p15u-legit-sb () !jit (xa-jit-sandbox '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5) \"none\" 1048576 100000))\n" + "(def p15u-legit-st () !jit (let ((r (xa-jit-sandbox-stats '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5) \"none\" 1048576 100000))) (list (at r 0) (at r 1))))\n" + "(def p15u-legit-jc () (!jit !try) (xa-try (lambda () (xa-jit-call '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5)))))\n" + "(def p15u-legit-i64 () !jit (xa-jit-sandbox '((def- fill ((q !i64-vec) i) -> !i64-vec (if (fx>= i 3) q (fill (i64-vec-set q i (fx* i 2)) (fx+ i 1)))) (def entry (x) (let ((v (fill (i64-vec-make 3 0) 0))) (i64-vec-ref v 2)))) \"entry\" (list 0) \"none\" 1048576 100000))\n" + "(def p15u-host-unchanged-sb () !jit (let* ((h (vec 1 2)) (r (xa-jit-sandbox '((def entry (q) (vec-set q 0 7))) \"entry\" (list h) \"none\" 1048576 100000))) (list (at r 0) (vec-ref (at r 1) 0) (vec-ref h 0))))\n")

# Run all Phase 15E unique-entry rejection and valid internal `!`-helper cases under normal or 64KB GC.
# !caps: !exec
def xat_p15u_checks(comp, lp, gc):
    base = ([comp, "--gc-size", "65536", "--jit-aln", lp] if al_truthy(gc) else [comp, "--jit-aln", lp])
    tag = ("GC64K" if al_truthy(gc) else "")
    return xat_first_err([xat_p15u_names_loop(comp, lp, gc, xat_p15u_names()), xat_p15u_names_loop(comp, lp, gc, ["exp", "lit", "fn"]), xat_expect_ok_exact(append(base, ["--call", "p15u-legit-sb"]), "#(ok 7)", ("Phase15E legit def- ! helper sandbox " + tag)), xat_expect_ok_exact(append(base, ["--call", "p15u-legit-jc"]), "#(ok 7)", ("Phase15E legit def- ! helper jit-call " + tag)), xat_expect_ok_exact(append(base, ["--call", "p15u-legit-st"]), "(ok 7)", ("Phase15E legit def- ! helper sandbox-stats " + tag)), xat_expect_ok_exact(append(base, ["--call", "p15u-legit-i64"]), "#(ok 4)", ("Phase15E legit def- !i64-vec helper " + tag)), xat_expect_ok_exact(append(base, ["--call", "p15u-host-unchanged-sb"]), "(ok 7 1)", ("Phase15E shared arg copied not mutated " + tag))])

# Verify each container type's `-sb`, `-st`, and `-jc` entry tests reject unique entry parameters without mutating host data.
# !caps: !exec
def xat_p15u_names_loop(comp, lp, gc, names):
    if (names is None):
        return None
    else:
        n = head(names)
        base = ([comp, "--gc-size", "65536", "--jit-aln", lp] if al_truthy(gc) else [comp, "--jit-aln", lp])
        e = xat_first_err([xat_expect_ok_exact(append(base, ["--call", ("p15u-" + n + "-sb")]), "t", ("Phase15E unique entry param " + n + " sandbox")), xat_expect_ok_exact(append(base, ["--call", ("p15u-" + n + "-st")]), "t", ("Phase15E unique entry param " + n + " sandbox-stats")), xat_expect_ok_exact(append(base, ["--call", ("p15u-" + n + "-jc")]), "t", ("Phase15E unique entry param " + n + " jit-call"))])
        if (e is None):
            return xat_p15u_names_loop(comp, lp, gc, tail(names))
        else:
            return e

# Phase 15E: run unique JIT/sandbox entry-argument protection checks under both normal and 64KB GC.
# !caps: (!fs !exec)
def xat_run_p15e_uniq(comp, td):
    lp = xat_path_join(td, "p15_uniq_entry.aln")
    write_file(lp, xat_p15u_src())
    return xat_first_err([xat_p15u_checks(comp, lp, None), xat_p15u_checks(comp, lp, True)])

# Return the Phase 15 Tier-2 64 MiB `--max-bytes 67108864` guest fixture verifying isolated workers skip the 4x nursery reservation (opus-o2audit F2).
def xat_p15_iso_64m_src():
    return string_join(["(def p15-iso-mk-defs (i acc)", "  (if (fx< i 0)", "    acc", "    (let ((nm (sym (cat \"f\" (str i)))))", "      (p15-iso-mk-defs (fx- i 1)", "        (cons (list 'def nm '(a b c d)", "                (list 'let '((x (fx+ a b)) (y (fx- c d)))", "                  (list 'if '(fx> x y) (list 'fx+ '(fx* x 3) i) (list 'fx- '(fx* y 5) i))))", "              acc)))))", "(def p15-iso-64m-run () !jit", "  (let* ((forms (p15-iso-mk-defs 199", "                  (list '(def guest ()", "                           (let* ((a (i64-vec-make 2600000 1))", "                                  (b (i64-vec-make 5780000 2)))", "                             (fx+ (i64-vec-ref a 0) (fx+ (i64-vec-ref b 0) (f0 1 2 3 4))))))))", "         (r-sb (xa-jit-sandbox forms \"guest\" nil \"none\" 67108864 50000000))", "         (r-iso (xa-jit-sandbox-isolated forms \"guest\" nil \"none\" 67108864 50000000 20000)))", "    (list r-sb r-iso)))"], "\n")

# Verify `xa-peep-op-modifies-reg-p` and `xa-peephole-o2` preserve live moves around `movsx-rr` (op 145, opus-o2audit F3).
# !caps: !exec
def xat_check_p15_peep_f3(comp):
    return xat_first_err([xat_expect_ok_exact([comp, "--call", "xa-peephole-o2", "--args", "(((1 0 3) (145 32 0 2) (1 3 0) (21)))"], "((1 0 3) (145 32 0 2) (1 3 0) (21))", "Phase15-F3 peephole movsx-rr roundtrip keep"), xat_expect_ok_exact([comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 32 0 2) 0)"], "t", "Phase15-F3 movsx-rr-32 dst=rax"), xat_expect_ok_exact([comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 32 0 2) 2)"], "nil", "Phase15-F3 movsx-rr-32 src=rdx"), xat_expect_ok_exact([comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 8 0 2) 8)"], "nil", "Phase15-F3 movsx-rr-8 width!=r8"), xat_expect_ok_exact([comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 16 1 2) 1)"], "t", "Phase15-F3 movsx-rr-16 dst=rcx"), xat_expect_ok_exact([comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((76 \"e\" 0 2) 0)"], "t", "Phase15-F3 cmovcc dst=rax"), xat_expect_ok_exact([comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((140 \"e\" 0) 0)"], "t", "Phase15-F3 setcc dst=rax"), xat_expect_ok_exact([comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((56 0 2) 0)"], "t", "Phase15-F3 mov32 dst=rax"), xat_expect_ok_exact([comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((3 5 -8 0) 0)"], "nil", "Phase15-F3 store no-gpr-write")])

# Return the Phase 15F fixture: hostile Tier-1 sandbox type code (unused alias diamonds, `(cons v v)` chains, nested
# generic calls, near-limit type reuse) must fail fast with a clean budget error while the host survives (F1).
def xat_p15_f1_src():
    return string_join(["(def p15f-err-has (r want)", "  (and (vecp r) (and (fx>= (len r) 2) (and (eq (at r 0) 'err) (and (stringp (at r 1)) (fx>= (string-find (at r 1) want 0) 0))))))", "(def p15f-sbx (code) !jit", "  (xa-jit-sandbox code \"agent-task\" (list 1) \"none\" 1048576 100000))", "(def p15f-bnds (i n acc)", "  (if (fx> i n)", "    (reverse acc)", "    (let ((p (sym (cat \"v\" (str (fx- i 1))))))", "      (p15f-bnds (fx+ i 1) n (cons (list (sym (cat \"v\" (str i))) (list 'cons p p)) acc)))))", "(def p15f-chain (n)", "  (list 'let* (p15f-bnds 1 n (list (list 'v0 'm))) (list 'len (list 'list (sym (cat \"v\" (str n)))))))", "(def p15f-dup (n acc) (if (fx<= n 0) acc (p15f-dup (fx- n 1) (list 'dup acc))))", "(def p15f-ids (n acc) (if (fx<= n 0) acc (p15f-ids (fx- n 1) (cons (list 'id 'v10) acc))))", "(def p15f-case (name code want) (!io !jit)", "  (let* ((t0 (sys-time-ns))", "         (r (p15f-sbx code))", "         (ms (fx/ (fx- (sys-time-ns) t0) 1000000)))", "    (cond", "      ((not (p15f-err-has r want)) (cat name \" FAILED: \" (format-sexp r)))", "      ((fx> ms 5000) (cat name \" too slow: \" (str ms) \" ms\"))", "      (t nil))))", "(def p15f-first (xs)", "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15f-first (cdr xs)))))", "(def p15f-run () (!io !jit)", "  (let* ((typed '(def f ((x (list i64))) -> i64 1))", "         (dupdef '(def (dup a) ((x a)) -> (pair a a) (cons x x)))", "         (iddef '(def (id a) ((x a)) -> a x))", "         (errs", "           (list", "             (p15f-case \"F1-alias-diamond\"", "               '((type (D0 a) (pair a a)) (type (D1 a) (D0 (D0 a))) (type (D2 a) (D1 (D1 a)))", "                 (type (D3 a) (D2 (D2 a))) (type (D4 a) (D3 (D3 a))) (type (D5 a) (D4 (D4 a)))", "                 (def agent-task (m) m))", "               \"type alias expansion exceeds the type size budget\")", "             (p15f-case \"F1-cons-chain\" (list typed (list 'def 'agent-task '(m) (p15f-chain 22)))", "               \"inferred type exceeds the type size budget\")", "             (p15f-case \"F1-generic-nest\"", "               (list dupdef (list 'def 'agent-task '(m) (list 'len (list 'list (p15f-dup 22 'm)))))", "               \"inferred type exceeds the type size budget\")", "             (p15f-case \"F1-type-reuse\"", "               (list typed iddef", "                 (list 'def 'agent-task '(m)", "                   (list 'let* (p15f-bnds 1 10 (list (list 'v0 'm))) (list 'len (cons 'list (p15f-ids 1500 nil))))))", "               \"type inference exceeds the sandbox work budget\")))", "         (ok (p15f-sbx (list typed dupdef (list 'def 'agent-task '(m) (list 'len (list 'list (p15f-dup 3 (p15f-chain 5)))))))))", "    (if (and (vecp ok) (and (eq (at ok 0) 'ok) (equal (at ok 1) 1)))", "      (p15f-first errs)", "      (cat \"F1-control FAILED: \" (format-sexp ok)))))"], "\n")

# Phase 15F: run the F1 sandbox type-budget fixture under the default heap and the 64 KiB GC nursery.
# !caps: (!fs !exec)
def xat_check_p15_f1(comp, td):
    lp = xat_path_join(td, "p15_f1_budget.aln")
    write_file(lp, xat_p15_f1_src())
    return xat_first_err([xat_cmd_call_ok(comp, "--jit-aln", lp, "p15f-run", "\"OK\"", "Phase15F F1 sandbox type budgets"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "p15f-run"], "\"OK\"", "Phase15F F1 sandbox type budgets GC64K")])

# Phase 15: run untrusted JIT Tier-1, AOT E3/D1/A-H2, Phase 15E unique-entry checks, Tier-2 seccomp-bpf isolation, F2/F3 regressions, and CLI `--safe-jit`.
# !caps: (!io !fs !exec)
def xat_run_phase15(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    lp1 = xat_path_join(td, "p15_tier1.aln")
    lp2 = xat_path_join(td, "p15_tier2.aln")
    lp3 = xat_path_join(td, "p15_iso_64m.aln")
    write_file(lp1, xat_p15_tier1_src())
    write_file(lp2, xat_p15_tier2_src())
    write_file(lp3, xat_p15_iso_64m_src())
    err = xat_first_err([xat_cmd_call_ok(comp, "--jit-aln", lp1, "p15-tier1-run", "\"OK\"", "Phase15A Tier1 untrusted JIT"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", lp1, "--call", "p15-tier1-run"], "\"OK\"", "Phase15A Tier1 untrusted JIT GC64K"), xat_run_p15b_aot(comp, td), xat_run_p15e_uniq(comp, td), xat_cmd_call_ok(comp, "--jit-aln", lp2, "p15-tier2-run", "\"OK\"", "Phase15C Tier2 seccomp-bpf isolated JIT"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", lp2, "--call", "p15-tier2-run"], "\"OK\"", "Phase15C Tier2 seccomp-bpf isolated JIT GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp3, "p15-iso-64m-run", "(#(ok 12) #(ok 12))", "Phase15C Tier2 isolated 64MiB guest budget (F2)"), xat_check_p15_peep_f3(comp), xat_check_p15_f1(comp, td), xat_run_p15d_cli(cli_bin, comp, td)])
    if (not (err is None)):
        return err
    else:
        ms = xat_ms_since(t0)
        print(("  [PASS] Phase 15 (" + str(ms) + " ms): " + "Untrusted JIT Tier1(E1-E4/D1-D4/H1-H3/M1/A-C1/A-H1/A-M1/A-M3/A-M4 + AOT-E3/A-H2 + 2MiB-actor-D1 + GC64K + E-unique-entry-args) + " + "Tier2(seccomp-bpf Seccomp:2+NoNewPrivs:1/BigInt/map/timeout/OOM/caps/6arg/raw/big-reply/E1-H1) + " + "CLI(--safe-jit/--sandbox/--json/--file-arg/B-H1/B-L1) + F1(sandbox type budgets) OK"))
        return None

# Write and compile a list of negative `.aln` cases via the CLI, asserting each fails with its required diagnostic tokens.
# !caps: (!fs !exec)
def xat_check_cli_rejects_loop(cli_bin, comp, td, cases):
    if (cases is None):
        return None
    else:
        c = head(cases)
        stem = nth(0, c)
        src = nth(1, c)
        flags = nth(2, c)
        toks = nth(3, c)
        lbl = nth(4, c)
        lp = xat_path_join(td, (stem + ".aln"))
        bp = xat_path_join(td, (stem + "_bad_elf"))
        _w = write_file(lp, src)
        argv = append([cli_bin, "--compiler", comp, "--file", lp], append(flags, ["--bin", bp]))
        err = xat_expect_fail_tokens(argv, toks, lbl)
        if (not (err is None)):
            return err
        else:
            return xat_check_cli_rejects_loop(cli_bin, comp, td, tail(cases))

# Execute a compiled binary with `ALIEN_GC_STATS=1 ALIEN_PROFILE_JSON=1` and parse `GC_COLLECTIONS=` and `ALLOC_BYTES=`.
# !caps: !exec
def xat_run_env_stats(bin, args, label):
    cmd = append(["/bin/sh", "-c", "bin=\"$1\"; shift; ALIEN_GC_STATS=1 ALIEN_PROFILE_JSON=1 exec \"$bin\" \"$@\"", "_", bin], args)
    res = sys_exec(cmd, "")
    rc = head(res)
    out = head(tail(res))
    err = nth(2, res)
    if (not al_num_eq(rc, 0)):
        return ((label + " exited rc=" + str(rc) + " out=" + xat_trunc(out, 160) + " err=" + xat_trunc(err, 160)), 0, -1, out, err)
    else:
        return (None, xat_extract_int_after(err, "GC_COLLECTIONS="), xat_extract_int_after(err, "ALLOC_BYTES="), out, err)

# Return the Phase 16A fixture exercising dual `$u` unboxed i64, overflow traps, shrink-wrapping, 29-sym `case`, HAMT symbol inline, and GPR LICM.
def xat_p15a_src():
    return string_join(["(struct p15box (a i64) (b i64) (lbl str))", "(def- p15-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))", "(def- p15-need-i64 ((x i64)) -> i64", "  (if (fx= x -999999) 0 (fx+ x 1)))", "(def- p15-u-loop ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15-u-loop (fx+ i 1) n (p15-add-i64 acc i))))", "(def- p15-sw-leaf (x y)", "  (if (pairp x)", "    (if (fx< y 10) (car x) y)", "    (if (null x) -1 (if (fx= y 0) 99 y))))", "(def- p15-sw-shad-param (pairp v)", "  (if (pairp v) 10 20))", "(def- p15-sw-shad-let (x)", "  (let ((pairp (lambda (v) (eq v 77))))", "    (if (pairp x) 111 222)))", "(def- p15-symcase (s)", "  (case s", "    (car 1) (cdr 2) (cond 3) (cons 4) (<= 5) (>= 6)", "    (quote 7) (if 8) (let 9) (let* 10) (and 11) (or 12)", "    (case 13) (lambda 14) (progn 15) (setq 16) (while 17)", "    (def 18) (def- 19) (defun 20) (struct 21) (data 22)", "    (match 23) (vec 24) (map 25) (list 26) (null 27)", "    (not 28) (eq 29) (else 999)))", "(def- p15-symcase-all (xs acc)", "  (if (null xs) (reverse acc)", "    (p15-symcase-all (cdr xs) (cons (p15-symcase (car xs)) acc))))", "(def- p15-hamt-fill ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m (p15-hamt-fill (fx+ i 1) n (put m (sym (cat \"hk-\" (str i))) (fx+ (fx* i 3) 1)))))", "(def- p15-hamt-chk ((i i64) (n i64) (m map)) -> bool", "  (if (fx>= i n) t", "    (let ((k (sym (cat \"hk-\" (str i)))))", "      (if (and (has m k) (fx= (get m k) (fx+ (fx* i 3) 1)))", "        (p15-hamt-chk (fx+ i 1) n m)", "        nil))))", "(def- p15-hamt-dyn ((m map) k)", "  (list (has m k) (get m k)))", "(def- p15-licm-loop ((i i64) (n i64) (v vec) (bx p15box) (s str) (iv i64-vec) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p15-licm-loop (fx+ i 1) n v bx s iv", "      (fx+ acc (fx+ (vec-len v) (fx+ (len s) (fx+ (i64-vec-len iv) (fx+ (p15box-a bx) (p15box-b bx)))))))))", "(def p15a-run () !try", "  (let* ((u-sum (p15-u-loop 0 200 0))", "         (u-ok (p15-need-i64 41))", "         (big (+ 4611686018427387904 4611686018427387904))", "         (tbig1 (xa-try (lambda () (p15-need-i64 big))))", "         (tbig2 (xa-try (lambda () (funcall p15-need-i64 big))))", "         (ok-big1 (and (vecp tbig1) (and (eq (at tbig1 0) 'err) (fx>= (string-find (at tbig1 1) \"i64 overflow\" 0) 0))))", "         (ok-big2 (and (vecp tbig2) (and (eq (at tbig2 0) 'err) (fx>= (string-find (at tbig2 1) \"i64 overflow\" 0) 0))))", "         (sw-res (list (p15-sw-leaf '(7 8) 3) (p15-sw-leaf '(7 8) 20) (p15-sw-leaf nil 0) (p15-sw-leaf 5 0) (p15-sw-leaf 5 4)))", "         (sw-shad (list (p15-sw-shad-param (lambda (z) (fx= z 5)) 5)", "                        (p15-sw-shad-param (lambda (z) (fx= z 5)) 6)", "                        (p15-sw-shad-let '(1 2))", "                        (p15-sw-shad-let 77)))", "         (kws '(car cdr cond cons <= >= quote if let let* and or case lambda progn setq while def def- defun struct data match vec map list null not eq))", "         (sc-hits (p15-symcase-all kws nil))", "         (sc-miss (p15-symcase-all (list 42 \"car\" '(car) nil t 'unknown 'foo 'c 'ca 'carx 'con 'consx '>=x) nil))", "         (msmall (put (put (put (put (put (map) 'alpha 10) 'beta 20) 'gamma 30) 'delta 40) 'epsilon 50))", "         (mmix (put (put (put msmall \"strk\" 91) 42 92) nil 93))", "         (mbig (p15-hamt-fill 0 128 (map)))", "         (hamt-res (list (has msmall 'alpha) (get msmall 'alpha) (has msmall 'zeta) (get msmall 'zeta)", "                         (p15-hamt-dyn mmix 'beta) (p15-hamt-dyn mmix \"strk\")", "                         (p15-hamt-dyn mmix 42) (p15-hamt-dyn mmix nil) (p15-hamt-dyn mmix 'nope)", "                         (p15-hamt-chk 0 128 mbig) (has mbig 'hk-999) (get mbig 'hk-127)))", "         (licm-s (p15-licm-loop 0 500 (vec 1 2 3 4 5) (make-p15box 10 15 \"tag\") \"abcdefg\" (i64-vec-make 3 1) 0)))", "    (list u-sum u-ok ok-big1 ok-big2 sw-res sw-shad sc-hits sc-miss hamt-res licm-s)))"], "\n")

# Return expected output for `p15a-run`.
def xat_p15a_exp():
    return ("(19900 42 t t (7 20 -1 99 4) (10 20 222 111)" + " (1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29)" + " (999 999 999 999 999 999 999 999 999 999 999 999 999)" + " (t 10 nil nil (t 20) (t 91) (t 92) (t 93) (nil nil) t nil 382)" + " 20000)")

# Return the Phase 16B fixture testing cross-call `$f64` ABI, `p15rf` GC64K churn, scalar replacement (cons/vec/struct/data + L2R order), and f64 cmp.
def xat_p15b_src():
    return string_join(["(struct p15sra-st (x i64) (y i64))", "(struct p15sra-fst (x f64) (y f64))", "(struct p15rf (a f64) (b f64))", "(data p15sra-adt (PSNone) (PSPair (a i64) (b i64)))", "(def- p15-f64-k ((x f64) (y f64) (z f64) (n i64)) -> f64", "  (if (fx<= n 0) (f64+ x (f64* y z))", "    (p15-f64-k (f64+ x (f64/ (f64 1) (f64 8))) (f64+ y (f64/ (f64 1) (f64 4))) z (fx- n 1))))", "(def- p15-f64-loop ((i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p15-f64-loop (fx+ i 1) n (p15-f64-k acc (f64/ (f64 1) (f64 2)) (f64/ (f64 1) (f64 2)) 3))))", "(def- p15-rf-vec-read ((v vec) (x any) (k f64)) -> f64", "  (let ((s1 (vec-ref v 0))", "        (s2 (at x 1)))", "    (if (vecp (car (at v 2)))", "      (f64+ k (f64+ (p15rf-a s1) (f64+ (p15rf-b s1) (f64+ (p15rf-a s2) (p15rf-b s2)))))", "      (f64 -1))))", "(def- p15-rf-dot ((s1 p15rf) (s2 p15rf)) -> f64", "  (f64+ (f64* (p15rf-a s1) (p15rf-a s2)) (f64* (p15rf-b s1) (p15rf-b s2))))", "(def- p15-rf-keep ((v vec) (s p15rf) (x any)) -> f64", "  (f64+ (p15rf-a s) (f64+ (p15rf-b (vec-ref v 0)) (p15rf-a (at x 1)))))", "(def- p15-rf-churn ((i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (let* ((s1 (make-p15rf (f64 1) (f64 2)))", "           (s2 (make-p15rf (f64 3) (f64 4)))", "           (trash (cons (vec i (fx+ i 1) (fx+ i 2) (fx+ i 3)) (list 'gc-churn (str i))))", "           (holder (vec s1 s2 trash)))", "      (p15-rf-churn (fx+ i 1) n", "        (f64+ acc (f64+ (p15-rf-vec-read holder holder (f64 0))", "                        (f64+ (p15-rf-dot (vec-ref holder 0) (at holder 1))", "                              (p15-rf-keep holder s1 holder))))))))", "(def- p15-sra-cons ((a i64) (b i64)) -> i64", "  (let ((p (cons (fx+ a 1) (fx+ b 2)))) (fx+ (car p) (cdr p))))", "(def- p15-sra-vec ((a i64) (b i64)) -> i64", "  (let ((v (vec a b (fx+ a b)))) (fx+ (vec-ref v 2) (fx+ (vec-ref v 1) (vec-ref v 0)))))", "(def- p15-sra-struct ((a i64) (b i64)) -> i64", "  (let ((s (make-p15sra-st (fx* a 2) (fx* b 3)))", "        (fs (make-p15sra-fst (f64 a) (f64 b))))", "    (fx+ (fx+ (p15sra-st-y s) (p15sra-st-x s)) (f64->int (f64+ (p15sra-fst-x fs) (p15sra-fst-y fs))))))", "(def- p15-sra-data ((a i64) (b i64)) -> i64", "  (let ((d (PSPair (fx+ a 5) (fx+ b 7))))", "    (fx+ (pspair-b d) (pspair-a d))))", "(def- p15-sra-drain2 () !actors", "  (let* ((a (recv)) (b (recv))) (fx+ (fx* a 10) b)))", "(def- p15-sra-drain3 () !actors", "  (let* ((a (recv)) (b (recv)) (c (recv))) (fx+ (fx* (fx+ (fx* a 10) b) 10) c)))", "(def- p15-sra-order () (!actors !try)", "  (let* ((me (self))", "         (pc (cons (progn (send me 1) 10)", "                   (progn (send me 2) 20)))", "         (lc (p15-sra-drain2))", "         (vc (+ (cdr pc) (car pc)))", "         (pv (vec (progn (send me 1) 100)", "                  (progn (send me 2) 200)", "                  (progn (send me 3) 300)))", "         (lv (p15-sra-drain3))", "         (vv (+ (vec-ref pv 2) (+ (vec-ref pv 1) (vec-ref pv 0))))", "         (ps (make-p15sra-st (progn (send me 1) 7)", "                             (progn (send me 2) 8)))", "         (ls (p15-sra-drain2))", "         (vs (+ (p15sra-st-y ps) (p15sra-st-x ps)))", "         (pd (PSPair (progn (send me 1) 9)", "                     (progn (send me 2) 11)))", "         (ld (p15-sra-drain2))", "         (vd (+ (pspair-b pd) (pspair-a pd)))", "         (tverr (xa-try (lambda () (let ((v (vec (error \"e-first\") (error \"e-second\")))) (vec-ref v 1))))))", "    (list lc vc lv vv ls vs ld vd", "          (and (vecp tverr) (and (eq (at tverr 0) 'err) (fx>= (string-find (at tverr 1) \"e-first\" 0) 0))))))", "(def- p15-sra-loop ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p15-sra-loop (fx+ i 1) n", "      (fx+ acc (fx+ (p15-sra-cons i 1) (fx+ (p15-sra-vec i 2) (fx+ (p15-sra-struct i 3) (p15-sra-data i 4))))))))", "(def- p15-f64-le-trap ((x f64) (p vec)) -> f64", "  (if (<= (f64+ x x) x) (f64+ x (f64 1)) (f64 (vec-len p))))", "(def- p15-f64-cmp-ok ((x f64) (p vec)) -> f64", "  (if (< (f64+ x x) x) (f64+ x (f64 1)) (if (> x (f64 0)) (f64 (vec-len p)) (f64 -1))))", "(def- p15-f64-xmm-clob ((x f64) (y f64)) -> f64", "  (f64+ x (if (f64< x y) (f64 1) (f64 2))))", "(def- p15-f64-parlet ((x f64) (y f64)) -> f64", "  (let ((w (let ((a x)) a)))", "    (if (< (let ((b w)) b) y) (f64+ w (f64 1)) (f64+ w (f64 2)))))", "(def p15b-f64-only ()", "  (f64->int (p15-f64-loop 0 3000 (f64 0))))", "(def p15b-run () (!actors !try)", "  (let ((tle (xa-try (lambda () (p15-f64-le-trap (f64 -3) (vec 1 2 3))))))", "    (list (f64->int (p15-f64-loop 0 3000 (f64 0)))", "          (p15-sra-loop 0 20 0)", "          (p15-sra-order)", "          (f64->int (p15-rf-churn 0 1200 (f64 0)))", "          (list (and (vecp tle) (and (eq (at tle 0) 'err) (fx>= (string-find (at tle 1) \"Expected integer\" 0) 0)))", "                (f64->int (p15-f64-cmp-ok (f64 -3) (vec 1 2 3)))", "                (f64->int (p15-f64-cmp-ok (f64 2) (vec 1 2 3 4)))", "                (f64->int (p15-f64-xmm-clob (f64 3) (f64 5)))", "                (f64->int (p15-f64-xmm-clob (f64 7) (f64 2)))", "                (f64->int (p15-f64-parlet (f64 3) (f64 5)))", "                (f64->int (p15-f64-parlet (f64 7) (f64 2)))))))"], "\n")

# Return the Phase 16C bounds-check elimination fixture (vec/i64-vec/f64-vec/u8-vec/str, rebinding, `requires` OOB, and shadowed let-len guards).
def xat_p15c_src():
    return string_join(["(def- p15-bce-vec ((v vec) (i i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i (vec-len v)))", "    (p15-bce-vec v (fx+ i 1) (fx+ acc (vec-ref v i)))", "    acc))", "(def- p15-bce-i64v ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i n))", "    (if (fx<= n (i64-vec-len v))", "      (p15-bce-i64v v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))", "      acc)", "    acc))", "(def- p15-bce-f64v ((v f64-vec) (i i64) (acc f64)) -> f64", "  (if (and (fx>= i 0) (fx< i (f64-vec-len v)))", "    (p15-bce-f64v v (fx+ i 1) (f64+ acc (f64-vec-ref v i)))", "    acc))", "(def- p15-bce-u8v ((v u8-vec) (i i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i (u8-vec-len v)))", "    (p15-bce-u8v v (fx+ i 1) (fx+ acc (u8-vec-ref v i)))", "    acc))", "(def- p15-bce-str ((s str) (i i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i (len s)))", "    (p15-bce-str s (fx+ i 1) (fx+ acc (at s i)))", "    acc))", "(def- p15-bce-rebind ((v vec) (k i64))", "  (let ((i k))", "    (if (and (fx>= i 0) (fx< i (vec-len v)))", "      (let ((i 99)) (vec-ref v i))", "      0)))", "(def- p15-bce-req-oob ((v vec) (i i64))", "  (requires (and (fx>= i 0) (fx< i (vec-len v))))", "  (vec-ref v i))", "(def- p15-bce-let-shad ((v i64-vec) (i i64)) -> i64", "  (let ((n (i64-vec-len v)) (v (i64-vec-make 1 42)))", "    (if (and (fx>= i 0) (fx< i n)) (i64-vec-ref v i) 0)))", "(def- p15-bce-let-shad-f64 ((v f64-vec) (i i64)) -> f64", "  (let ((n (f64-vec-len v)) (v (f64-vec-from-list (list (f64 42)))))", "    (if (and (fx>= i 0) (fx< i n)) (f64-vec-ref v i) (f64 0))))", "(def p15c-run () !try", "  (let* ((v (vec 10 20 30 40))", "         (iv (i64-vec-from-list '(1 2 3 4 5)))", "         (fv (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (uv (u8-vec-from-list '(10 20 30 40 50)))", "         (iv10 (i64-vec-make 10 7))", "         (fv10 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8) (f64 9) (f64 10))))", "         (tmut (xa-try (lambda () (p15-bce-rebind v 1))))", "         (treq (xa-try (lambda () (p15-bce-req-oob v 10))))", "         (tlsh (xa-try (lambda () (p15-bce-let-shad iv10 5))))", "         (tlshf (xa-try (lambda () (p15-bce-let-shad-f64 fv10 5))))", "         (ok-mut (and (vecp tmut) (and (eq (at tmut 0) 'err) (fx>= (string-find (at tmut 1) \"out of bounds\" 0) 0))))", "         (ok-req (and (vecp treq) (and (eq (at treq 0) 'err) (fx>= (string-find (at treq 1) \"out of bounds\" 0) 0))))", "         (ok-lsh (and (vecp tlsh) (and (eq (at tlsh 0) 'err) (fx>= (string-find (at tlsh 1) \"out of bounds\" 0) 0))))", "         (ok-lshf (and (vecp tlshf) (and (eq (at tlshf 0) 'err) (fx>= (string-find (at tlshf 1) \"out of bounds\" 0) 0)))))", "    (list (p15-bce-vec v 0 0)", "          (p15-bce-i64v iv 0 5 0)", "          (f64->int (p15-bce-f64v fv 0 (f64 0)))", "          (p15-bce-u8v uv 0 0)", "          (p15-bce-str \"ABC\" 0 0)", "          ok-mut ok-req ok-lsh ok-lshf)))"], "\n")

# Return the Phase 16D 8/32-wide AVX2 packed-vector fixture (`f32-vec`, `i32-vec`, `u8-vec` math, wrap, poly ops, HAMT, FBIP, traps, and actors).
def xat_p15d_src():
    return string_join(["(def- p15-rep ((i i64) (n i64) (base i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc) (p15-rep (fx+ i 1) n base (cons (fx+ base i) acc))))", "(def- p15-rep-f64 ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc) (p15-rep-f64 (fx+ i 1) n (cons (f64 (fxmod i 4)) acc))))", "(def- p15-chk-i32-all ((v i32-vec) (i i64) (n i64) (want i64)) -> bool", "  (if (fx>= i n) t (if (fx= (i32-vec-ref v i) want) (p15-chk-i32-all v (fx+ i 1) n want) nil)))", "(def- p15-fbip-f32 ((v f32-vec) (i i64) (n i64)) -> f32-vec", "  (if (fx>= i n) v (p15-fbip-f32 (f32-vec-set v (fxand i 7) (f64 (fx+ (fxand i 7) 1))) (fx+ i 1) n)))", "(def- p15-fbip-i32 ((v i32-vec) (i i64) (n i64)) -> i32-vec", "  (if (fx>= i n) v (p15-fbip-i32 (i32-vec-set v (fxand i 7) (fx* i 3)) (fx+ i 1) n)))", "(def- p15-fbip-u8 ((v u8-vec) (i i64) (n i64)) -> u8-vec", "  (if (fx>= i n) v (p15-fbip-u8 (u8-vec-set v (fxand i 7) (fxand (fx* i 7) 255)) (fx+ i 1) n)))", "(def- p15-gc-churn ((i i64) (acc list)) -> i64", "  (if (fx>= i 1500) (len acc) (p15-gc-churn (fx+ i 1) (cons (vec i 1 2 3) acc))))", "(def- p15-is-err (r)", "  (and (vecp r) (eq (at r 0) 'err)))", "(def- p15-actor-worker (parent) !actors", "  (let ((fv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))))", "        (iv (i32-vec-from-list '(10 -20 30)))", "        (bv (u8-vec-from-list '(5 10 250))))", "    (send parent (list fv iv bv))))", "(def p15d-run () (!try !actors)", "  (let* ((fv0 (f32-vec-make 0 (f64 1)))", "         (iv0 (i32-vec-make 0 1))", "         (bv0 (u8-vec-make 0 1))", "         (preds-ok (and (and (f32-vecp fv0) (and (i32-vecp iv0) (u8-vecp bv0)))", "                        (and (not (f32-vecp iv0)) (and (not (i32-vecp bv0)) (not (u8-vecp fv0))))))", "         (fv17a (f32-vec-from-list (p15-rep-f64 0 17 nil)))", "         (fv17b (f32-vec-make 17 (f64 2)))", "         (fv-add (f32-vec-add fv17a fv17b))", "         (fv-sc (f32-vec-scale fv17b (f64 \"0.5\")))", "         (fv-dot (f64->int (f32-vec-dot fv17a fv17b)))", "         (fv-sum (f64->int (f32-vec-sum fv-add)))", "         (fv-sc-sum (f64->int (f32-vec-sum fv-sc)))", "         (fv33 (f32-vec-make 33 (f64 \"1.5\")))", "         (fv33-dot (f64->int (f32-vec-dot fv33 fv33)))", "         (iv-max (i32-vec-make 33 2147483647))", "         (iv-one (i32-vec-make 33 1))", "         (iv-wadd (i32-vec-add iv-max iv-one))", "         (iv-min (i32-vec-from-list '(-2147483648 10 -20 5)))", "         (iv-neg (i32-vec-from-list '(-1 20 -30 -5)))", "         (iv-wneg (i32-vec-add iv-min iv-neg))", "         (iv-65k (i32-vec-make 33 65536))", "         (iv-1..33 (i32-vec-from-list (p15-rep 0 33 1 nil)))", "         (iv-ok (and (p15-chk-i32-all iv-wadd 0 33 -2147483648)", "                     (and (fx= (i32-vec-ref iv-wneg 0) 2147483647)", "                          (and (fx= (i32-vec-ref iv-wneg 1) 30)", "                               (and (fx= (i32-vec-dot iv-65k iv-65k) 141733920768)", "                                    (and (fx= (i32-vec-sum (i32-vec-from-list '(2147483647 2147483647))) 4294967294)", "                                         (fx= (i32-vec-dot iv-1..33 iv-one) 561)))))))", "         (uv65 (u8-vec-from-list (p15-rep 0 65 10 nil)))", "         (uv-ok (and (fx= (u8-vec-find uv65 10 0) 0)", "                     (and (fx= (u8-vec-find uv65 25 0) 15)", "                          (and (fx= (u8-vec-find uv65 41 0) 31)", "                               (and (fx= (u8-vec-find uv65 42 0) 32)", "                                    (and (fx= (u8-vec-find uv65 74 0) 64)", "                                         (and (fx= (u8-vec-find uv65 10 1) -1)", "                                              (and (fx= (u8-vec-find uv65 255 0) -1)", "                                                   (and (fx= (u8-vec-find uv65 74 65) -1)", "                                                        (and (fx= (u8-vec-find bv0 1 0) -1)", "                                                             (fx= (u8-vec-sum uv65) 2730)))))))))))", "         (fv4 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (iv4 (i32-vec-from-list '(1 2 3 4)))", "         (bv4 (u8-vec-from-list '(1 2 3 4)))", "         (poly-ok (and (and (fx= (len fv4) 4) (and (fx= (len iv4) 4) (fx= (len bv4) 4)))", "                       (and (and (fx= (f64->int (at fv4 2)) 3) (and (fx= (at iv4 2) 3) (fx= (at bv4 2) 3)))", "                            (let ((fv4b (put fv4 1 (f64 9))) (iv4b (put iv4 1 9)) (bv4b (put bv4 1 9)))", "                              (and (fx= (f64->int (at fv4 1)) 2)", "                                   (and (fx= (f64->int (at fv4b 1)) 9)", "                                        (and (fx= (at iv4 1) 2) (and (fx= (at iv4b 1) 9)", "                                             (and (fx= (at bv4 1) 2) (fx= (at bv4b 1) 9))))))))))", "         (fv4-2 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (iv4-2 (i32-vec-from-list '(1 2 3 4)))", "         (bv4-2 (u8-vec-from-list '(1 2 3 4)))", "         (hm (put (put (put (map) fv4 'fk) iv4 'ik) bv4 'bk))", "         (eq-hm-sexp-ok (and (and (equal fv4 fv4-2) (and (equal iv4 iv4-2) (equal bv4 bv4-2)))", "                             (and (and (not (equal fv4 iv4)) (and (not (equal iv4 bv4)) (not (equal fv4 bv4))))", "                                  (and (and (has hm fv4-2) (and (has hm iv4-2) (and (has hm bv4-2) (not (has hm fv17a)))))", "                                       (and (and (eq (get hm fv4-2) 'fk) (and (eq (get hm iv4-2) 'ik) (eq (get hm bv4-2) 'bk)))", "                                            (and (equal (format-sexp fv4) \"#<f32-vec:4>\")", "                                                 (and (equal (format-sexp iv4) \"#<i32-vec:4>\")", "                                                      (equal (format-sexp bv4) \"#<u8-vec:4>\"))))))))", "         (_ch (p15-gc-churn 0 nil))", "         (fb-f (p15-fbip-f32 (f32-vec-make 8 (f64 0)) 0 24))", "         (fb-i (p15-fbip-i32 (i32-vec-make 8 0) 0 24))", "         (fb-u (p15-fbip-u8 (u8-vec-make 8 0) 0 24))", "         (fb-cow-src (f32-vec-make 4 (f64 5)))", "         (fb-cow-new (f32-vec-set fb-cow-src 0 (f64 9)))", "         (fbip-ok (and (fx= _ch 1500)", "                       (and (fx= (f64->int (f32-vec-sum fb-f)) 36)", "                            (and (fx= (i32-vec-ref fb-i 7) 69)", "                                 (and (fx= (u8-vec-ref fb-u 7) 161)", "                                      (and (fx= (f64->int (f32-vec-ref fb-cow-src 0)) 5)", "                                           (fx= (f64->int (f32-vec-ref fb-cow-new 0)) 9)))))))", "         (traps-ok (and (fx= (f64->int (f32-vec-ref fv4 -1)) 4)", "                        (and (p15-is-err (xa-try (lambda () (f32-vec-ref fv4 4))))", "                             (and (p15-is-err (xa-try (lambda () (f32-vec-ref fv4 -5))))", "                                  (and (p15-is-err (xa-try (lambda () (f32-vec-set fv4 4 (f64 1)))))", "                                       (and (p15-is-err (xa-try (lambda () (f32-vec-add fv4 fv17a))))", "                                            (and (p15-is-err (xa-try (lambda () (f32-vec-make 2 \"bad\"))))", "                                                 (and (p15-is-err (xa-try (lambda () (i32-vec-ref iv4 4))))", "                                                      (and (p15-is-err (xa-try (lambda () (i32-vec-make 2 2147483648))))", "                                                           (and (p15-is-err (xa-try (lambda () (i32-vec-set iv4 0 -2147483649))))", "                                                                (and (p15-is-err (xa-try (lambda () (u8-vec-make 2 256))))", "                                                                     (and (p15-is-err (xa-try (lambda () (u8-vec-set bv4 0 -1))))", "                                                                          (and (p15-is-err (xa-try (lambda () (u8-vec-find bv4 1 5))))", "                                                                               (p15-is-err (xa-try (lambda () (u8-vec-find bv4 256 0)))))))))))))))))", "         (_pid (spawn p15-actor-worker (list (self))))", "         (amsg (recv))", "         (rfv (nth 0 amsg))", "         (riv (nth 1 amsg))", "         (rbv (nth 2 amsg))", "         (actor-ok (and (equal rfv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))))", "                        (and (equal riv (i32-vec-from-list '(10 -20 30)))", "                             (and (equal rbv (u8-vec-from-list '(5 10 250)))", "                                  (and (fx= (f64->int (f32-vec-sum rfv)) 4)", "                                       (and (fx= (i32-vec-dot riv riv) 1400)", "                                            (fx= (u8-vec-find rbv 250 0) 2))))))))", "    (list preds-ok fv-dot fv-sum fv-sc-sum fv33-dot iv-ok uv-ok poly-ok eq-hm-sexp-ok fbip-ok traps-ok actor-ok)))"], "\n")

# Phase 16A: verify env-var telemetry (`ALIEN_GC_STATS`/`ALIEN_PROFILE_JSON`) and -O1/-O2/GC64K parity for `xat-p15a-src`.
# !caps: (!io !fs !exec)
def xat_check_p15a(comp, td):
    t_lp = xat_path_join(td, "p15_telem.aln")
    t_bp = xat_path_join(td, "p15_telem_elf")
    _tw = write_file(t_lp, "(defun xa-cli-main () !io (let ((xs (list 10 20 30))) (print (len xs)) 0))\n")
    tce = xat_compile_elf(comp, "xa-compile-to-elf-o2", t_lp, t_bp, "Phase15A telem")
    if (not (tce is None)):
        return (tce, 0)
    else:
        eb = xat_first_err([xat_check_ldd_static(t_bp, "Phase15A telem ELF64"), xat_check_objdump_elf(t_bp, "Phase15A telem ELF64")])
        if (not (eb is None)):
            return (eb, 0)
        else:
            er, _gc, _ab, out, err = xat_run_env_stats(t_bp, None, "Phase15A telem run")
            if (not (er is None)):
                return (er, 0)
            else:
                miss = xat_check_all_tokens(err, ["GC_COLLECTIONS=", "ALLOC_BYTES=", "{\"profile\":"])
                if (not (miss is None)):
                    return (("Phase15A env telemetry " + miss + " in stderr: " + xat_trunc(err, 220)), 0)
                elif (not al_equal(xat_trim(out), "3")):
                    return (("Phase15A telem stdout expected 3 got " + xat_trim(out)), 0)
                else:
                    return xat_p14_check_parity(comp, td, "p15a_opts", xat_p15a_src(), "p15a-run", xat_p15a_exp(), True, "Phase15A")

# Phase 16B: verify `$f64` ABI + SRA parity and assert -O2 cuts `p15b-f64-only` `ALLOC_BYTES` by >10x vs -O1.
# !caps: (!io !fs !exec)
def xat_check_p15b(comp, td):
    exp = "(3000 2050 (12 30 123 600 12 15 12 20 t) 32400 (t -2 4 4 9 4 9))"
    ep, gc = xat_p14_check_parity(comp, td, "p15b_f64_sra", xat_p15b_src(), "p15b-run", exp, True, "Phase15B")
    if (not (ep is None)):
        return (ep, 0)
    elif (gc <= 0):
        return (("Phase15B GC64K expected >0 minor GCs for p15rf churn, got " + str(gc)), 0)
    else:
        bp1 = xat_path_join(td, "p15b_f64_sra_o1_elf")
        bp2 = xat_path_join(td, "p15b_f64_sra_o2_elf")
        e1, _g1, ab1, _o1, _er1 = xat_run_env_stats(bp1, ["--call", "p15b-f64-only"], "Phase15B -O1 f64abi alloc")
        if (not (e1 is None)):
            return (e1, 0)
        else:
            e2, _g2, ab2, _o2, _er2 = xat_run_env_stats(bp2, ["--call", "p15b-f64-only"], "Phase15B -O2 f64abi alloc")
            if (not (e2 is None)):
                return (e2, 0)
            elif ((ab1 < 50000) or (al_wrap((ab2 * 10)) >= ab1)):
                return (("Phase15B $f64 ABI alloc check failed: O1 ALLOC_BYTES=" + str(ab1) + " vs O2 ALLOC_BYTES=" + str(ab2)), 0)
            else:
                return (None, gc)

# Phase 16D TCP check: verify `f32-vec`, `i32-vec`, and `u8-vec` values survive 2-process TCP actor serialization round-trips.
# !caps: (!io !fs !exec !actors)
def xat_check_p15d_tcp(comp, td):
    base = (25000 + (sys_time_ns() % 3499))
    p1_s = str(base)
    p2_s = str((base + 1))
    n1_lp = xat_path_join(td, "p15d_n1.aln")
    n2_lp = xat_path_join(td, "p15d_n2.aln")
    n2_bp = xat_path_join(td, "p15d_n2_elf")
    write_file(n1_lp, ("(defun run-n1 () (!net !actors) (progn (node-listen 1 " + p1_s + ") " + "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) (pay (nth 2 msg)) " + "(rfv (nth 0 pay)) (riv (nth 1 pay)) (rbv (nth 2 pay)) " + "(ok (and (equal rfv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2)))) " + "(and (equal riv (i32-vec-from-list '(10 -20 30))) " + "(and (equal rbv (u8-vec-from-list '(5 10 250))) " + "(and (fx= (f64->int (f32-vec-sum rfv)) 4) " + "(and (fx= (i32-vec-dot riv riv) 1400) " + "(fx= (u8-vec-find rbv 250 0) 2)))))))) " + "(node-connect 2 \"127.0.0.1\" rport) " + "(send rpid (list 'tcp-pvec-ok ok (f64->int (f32-vec-sum rfv)) (i32-vec-dot riv riv) (u8-vec-find rbv 250 0) pay)) " + "(recv))))\n"))
    write_file(n2_lp, ("(defun run-n2 () (!net !actors) (progn (node-listen 2 " + p2_s + ") " + "(node-connect 1 \"127.0.0.1\" " + p1_s + ") " + "(let* ((rm (make-pid 1 1)) " + "(pay (list (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))) " + "(i32-vec-from-list '(10 -20 30)) " + "(u8-vec-from-list '(5 10 250))))) " + "(send rm (list (self) " + p2_s + " pay)) " + "(let* ((ans (recv)) (rpay (nth 5 ans)) " + "(back-ok (and (equal (nth 0 rpay) (nth 0 pay)) " + "(and (equal (nth 1 rpay) (nth 1 pay)) (equal (nth 2 rpay) (nth 2 pay)))))) " + "(send rm 'bye) (list (nth 0 ans) (nth 1 ans) (nth 2 ans) (nth 3 ans) (nth 4 ans) back-ok)))))\n"))
    ce_n2 = xat_compile_elf(comp, "xa-compile-to-elf-packed", n2_lp, n2_bp, "Phase15D tcp n2")
    if (not (ce_n2 is None)):
        return ce_n2
    else:
        me = self()
        _w = spawn(xat_tcp_n1_worker, [me, comp, n1_lp])
        early = recv_timeout(750)
        if (not (early is None)):
            return ("Phase15D TCP Node1 exited prematurely: " + format_sexp(early))
        else:
            r_n2 = sys_exec([n2_bp, "--call", "run-n2"], "")
            m_n1 = recv_timeout(15000)
            if (m_n1 is None):
                return "Phase15D TCP Node1 timed out!"
            else:
                r_n1 = tail(m_n1)
                if (not al_num_eq(head(r_n1), 0)):
                    return ("Phase15D TCP Node1 rc=" + str(head(r_n1)) + " err=" + nth(2, r_n1))
                elif (not al_num_eq(head(r_n2), 0)):
                    return ("Phase15D TCP Node2 rc=" + str(head(r_n2)) + " err=" + nth(2, r_n2))
                elif (not al_equal(xat_trim(head(tail(r_n2))), "(tcp-pvec-ok t 4 1400 2 t)")):
                    return ("Phase15D TCP Node2 mismatch: " + head(tail(r_n2)))
                elif (not al_equal(xat_trim(head(tail(r_n1))), "bye")):
                    return ("Phase15D TCP Node1 stdout mismatch: " + head(tail(r_n1)))
                else:
                    return None

# Return the Phase 16E optimizer soundness fixture (DCE/CSE/LICM trap preservation, allocation identity, shadowing, interproc BCE, 1031-arg indirect calls).
def xat_p15e_src():
    return string_join(["(def- t_add ((a i64) (b i64)) -> i64 (fx+ a b))", "(def- t_mul2 ((a i64)) -> i64 (t_add a a))", "(def- t_div0 ((x i64)) (/ 1 x))", "(def- t_rec_err ((n i64)) (if (fx<= n 0) (error \"rec-base-trap\") (t_rec_err (fx- n 1))))", "(def- p15e-dce-ok ((x i64)) -> i64", "  (let ((_u (t_add x 10)))", "    (let* ((_u1 (t_add x 3)) (_u2 (t_mul2 x)))", "      (fx+ x 5))))", "(def p15e-trap-div0 () (let ((_d (t_div0 0))) 42))", "(def p15e-trap-div0-ls () (let* ((_d (t_div0 0))) 42))", "(def p15e-trap-rec () (let ((_r (t_rec_err 3))) 42))", "(def p15e-trap-rec-ls () (let* ((a 1) (_r (t_rec_err 3))) (fx+ a 41)))", "(def- mkp (x) (cons x 1))", "(def- p15e-cse-ok ((x i64) (v vec) (m map))", "  (let ((c0 (t_add x 5)) (l0 (vec-len v)) (g0 (map-get m 'k)))", "    (let* ((a (t_add x 5))", "           (b (t_add x 5))", "           (l1 (vec-len v))", "           (l2 (vec-len v))", "           (g1 (map-get m 'k))", "           (g2 (map-get m 'k)))", "      (list c0 a b (t_add x 5) l0 l1 l2 (vec-len v) g0 g1 g2 (map-get m 'k)))))", "(def- p15e-cse-eq ()", "  (let ((a (mkp 7)) (b (mkp 7)))", "    (let ((c (cons 1 2)) (d (cons 1 2)))", "      (let* ((e (mkp 7)) (f (mkp 7)) (g (cons 1 2)) (h (cons 1 2)))", "        (list (eq a b) (eq c d) (eq e f) (eq g h)", "              (car a) (car b) (car c) (car d) (car e) (car f) (car g) (car h))))))", "(def- p15e-cse-shad ((x i64))", "  (let ((t0 (t_add x 1)))", "    (let ((r-arg (let ((x 100)) (t_add x 1)))", "          (r-tmp (let ((t0 999)) (list t0 (t_add x 1))))", "          (r-fn  (let ((t_add (lambda (a b) (fx* a b)))) (t_add x 1))))", "      (let* ((t1 (t_add x 2))", "             (s-arg (let* ((x 200)) (t_add x 2)))", "             (s-tmp (let* ((t1 888)) (list t1 (t_add x 2))))", "             (s-fn  (let* ((t_add (lambda (a b) (fx- a b)))) (t_add x 2))))", "        (list t0 r-arg r-tmp r-fn (t_add x 1) t1 s-arg s-tmp s-fn (t_add x 2))))))", "(def- p15e-cse-shad-read ((v vec))", "  (let ((t0 (vec-len v)))", "    (list t0", "          (let ((v (vec 1 2 3 4 5))) (vec-len v))", "          (let ((t0 999)) (list t0 (vec-len v)))", "          (let ((vec-len (lambda (z) 777))) (vec-len v))", "          (vec-len v))))", "(def- p15e-licm-loop ((i i64) (n i64) (a i64) (b i64) (v vec) (m map) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p15e-licm-loop (fx+ i 1) n a b v m", "      (fx+ acc (fx+ (t_add a b) (fx+ (vec-ref v 0) (map-get m 'k)))))))", "(def- zloop (i n v)", "  (if (>= i n) 99", "    (let ((x (vec-ref v 10)))", "      (zloop (fx+ i 1) n v))))", "(def- zloop-typed ((i i64) (n i64) (v vec)) -> i64", "  (if (fx>= i n) 99", "    (let ((x (vec-ref v 10)))", "      (zloop-typed (fx+ i 1) n v))))", "(def- bloop (i n v)", "  (if (>= i n) 0", "    (progn (error \"first-trap\") (vec-ref v 10))))", "(def- bloop-typed ((i i64) (n i64) (v vec)) -> i64", "  (if (fx>= i n) 0", "    (progn (error \"first-trap\") (vec-ref v 10))))", "(def p15e-trap-bloop () (bloop 0 1 (vec 1)))", "(def p15e-trap-bloop-typed () (bloop-typed 0 1 (vec 1)))", "(def- p15e-bce-ip-eq ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15e-bce-ip-eq v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))))", "(def- p15e-bce-ip-le ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15e-bce-ip-le v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))))", "(def- p15e-bce-fixlen ((v vec)) -> i64", "  (let ((n (vec-len v))) (if (fx= n 3) (vec-ref v 2) 0)))", "(def- p15e-bce-off ((s str) (i i64)) -> i64", "  (let ((n (len s))) (if (and (fx>= i 0) (fx< (fx+ i 1) n)) (byte s (fx+ i 1)) 0)))", "(def- p15e-bce-off-loop ((s str) (i i64) (n i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< (fx+ i 1) n)) (p15e-bce-off-loop s (fx+ i 1) n (fx+ acc (byte s (fx+ i 1)))) acc))", "(def- ref-at ((v i64-vec) (i i64 (and (>= i 0) (< i (len v))))) (i64-vec-ref v i))", "(def- ref-sum-rec ((v i64-vec) (i i64 (>= i 0)) (n i64 (and (>= n 0) (<= n (len v)))) (acc i64)) -> i64", "  (if (< i n) (ref-sum-rec v (+ i 1) n (+ acc (i64-vec-ref v i))) acc))", "(def- ref-sum ((v i64-vec) (n i64 (and (>= n 0) (<= n (len v))))) -> i64", "  (ref-sum-rec v 0 n 0))", "(def bad-ref ((v i64-vec) (i i64 (and (>= i 0) (< i (len v))))) (i64-vec-ref v i))", "(def p15e-bad-ref () (bad-ref (i64-vec-make 4 7) 999))", "(def bad-wrap ((v i64-vec) (i i64))", "  (if (and (fx>= i 0) (fx< (fx+ i 1) (i64-vec-len v))) (i64-vec-ref v (fx+ i 1)) -1))", "(def p15e-bad-wrap () (bad-wrap (i64-vec-make 4 7) 1152921504606846975))", "(def- p15e-f1 ((i i64) (n i64) (v vec)) -> i64 (if (fx< i n) (vec-ref v i) 0))", "(def- p15e-f2 ((i i64) (n i64) (v vec)) -> i64 (p15e-f1 i n v))", "(def- p15e-f3 ((i i64) (n i64) (v vec)) -> i64 (p15e-f2 i n v))", "(def- p15e-f4 ((i i64) (n i64) (v vec)) -> i64 (p15e-f3 i n v))", "(def- p15e-f5 ((i i64) (n i64) (v vec)) -> i64 (p15e-f4 i n v))", "(def p15e-bad-f1 () (p15e-f5 -2 999999 (vec 42)))", "(def p15e-bad-f1-hi () (p15e-f5 5 999999 (vec 42)))", "(def- p15e-sum-pre ((i i64) (n i64) (s vec) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15e-sum-pre (fx+ i 1) n s (fx+ acc (vec-ref s i)))))", "(def p15e-bad-f2-let ()", "  (let ((s (vec 1 2 3 4 5)))", "    (let ((n (vec-len s)) (s (vec 99)))", "      (p15e-sum-pre 0 n s 0))))", "(def p15e-bad-f2-letstar ()", "  (let* ((s (vec 1 2 3 4 5)) (n (vec-len s)) (s (vec 99)))", "    (p15e-sum-pre 0 n s 0)))", "(def p15e-bad-f3 ()", "  (let ((k (f64->int (f64* (f64 500000000) (f64 10000000000)))))", "    (let ((_ (fx+ k 1))) 42)))", "(def- p15e-mkb (x) -> bool (p15e-hide (cons x 1)))", "(def- p15e-f4-cse ()", "  (let ((a (p15e-mkb 42)))", "    (eq a (p15e-mkb 42))))", "(def- p15e-lp-mkb ((n i64) x acc)", "  (if (fx<= n 0) acc (p15e-lp-mkb (fx- n 1) x (cons (p15e-mkb x) acc))))", "(def- p15e-lp-mkb-u ((n i64) x acc)", "  (let ((p (p15e-mkb x)))", "    (if (fx<= n 0) acc (p15e-lp-mkb-u (fx- n 1) x (cons p acc)))))", "(def- p15e-tot-i64 ((n i64)) -> i64 (fx+ n 1))", "(def- p15e-lp-guard ((n i64) bad (acc i64)) -> i64", "  (if (fx<= n 0) acc (p15e-lp-guard (fx- n 1) bad (fx+ acc (p15e-tot-i64 bad)))))", "(def- p15e-at-any (v) (let ((a (at v 0))) (eq a (at v 0))))", "(def- p15e-lp-at-any ((n i64) v acc)", "  (let ((a (at v 0)))", "    (if (fx<= n 0) acc (p15e-lp-at-any (fx- n 1) v (cons a acc)))))", "(def- p15e-hide (x) x)", "(def- p15e-mkv ((n i64)) -> vec (vec n))", "(def- p15e-f6 ((i i64) (v vec) (n i64)) -> i64", "  (let ((_w (p15e-mkv (p15e-hide \"bad\"))))", "    (let ((x (vec-ref v i)))", "      (if (fx<= n 0) x (p15e-f6 i v (fx- n 1))))))", "(def- p15e-f6b ((i i64) (v vec) (n i64) bad) -> i64", "  (let ((_w (p15e-mkv bad)))", "    (let ((x (vec-ref v i)))", "      (if (fx<= n 0) x (p15e-f6b i v (fx- n 1) bad)))))", "(def p15e-bad-f6 () (p15e-f6 0 (vec) 5))", "(def p15e-bad-f6b () (p15e-f6b 0 (vec) 5 \"bad\"))", "(def p15e-cond-dead () (cond (t 42) (unbound_after_t 99)))", "(def p15e-case-dead () (case 1 (else 42) (2 unbound_after_else)))", ("(def p15e-ind1031 () (let ((g vec)) (len (g " + xat_p19_nums(0, 1031, None) + "))))"), ("(def p15e-ind1031-tail () (let ((g vec)) (g " + xat_p19_nums(0, 1031, None) + ")))"), "(def p15e-run ()", "  (let* ((v (vec 10 20 30))", "         (v2 (vec 10 20))", "         (m (put (put (map) 'k 5) 'z 9))", "         (iv (i64-vec-from-list '(1 2 3 4 5)))", "         (n-iv (len iv))", "         (bce-ip-1 (p15e-bce-ip-eq iv 0 n-iv 0))", "         (bce-ip-2 (let ((k 3)) (if (and (fx>= k 0) (fx<= k (len iv))) (p15e-bce-ip-le iv 0 k 0) -1)))", "         (r-mkb (p15e-lp-mkb 2 42 nil))", "         (r-mkb-u (p15e-lp-mkb-u 2 42 nil))", "         (r-at (p15e-lp-at-any 2 (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))) nil)))", "    (list (p15e-dce-ok 7)", "          (p15e-cse-ok 10 v m)", "          (p15e-cse-eq)", "          (p15e-cse-shad 5)", "          (p15e-cse-shad-read v2)", "          (p15e-licm-loop 0 100 3 4 v m 0)", "          (p15e-licm-loop 0 0 3 4 v m 0)", "          (zloop 5 5 (vec 1))", "          (zloop-typed 5 5 (vec 1))", "          bce-ip-1", "          bce-ip-2", "          (p15e-bce-fixlen v)", "          (p15e-bce-fixlen v2)", "          (p15e-bce-off \"ABC\" 0)", "          (p15e-bce-off \"ABC\" 2)", "          (p15e-bce-off-loop \"ABC\" 0 (len \"ABC\") 0)", "          (ref-at iv 4)", "          (ref-sum iv 4)", "          (p15e-f5 0 1 (vec 42))", "          (p15e-f4-cse)", "          (eq (car r-mkb) (cadr r-mkb))", "          (p15e-lp-mkb 0 42 nil)", "          (eq (car r-mkb-u) (cadr r-mkb-u))", "          (p15e-lp-guard 0 \"bad\" 77)", "          (p15e-at-any (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))))", "          (eq (car r-at) (cadr r-at))", "          (p15e-cond-dead)", "          (p15e-case-dead)", "          (p15e-ind1031)", "          (len (p15e-ind1031-tail)))))"], "\n")

# Return the Phase 16E F5 fixture ensuring CSE/LICM never merge freshly boxed reads from raw `f64` structs or packed float vectors.
def xat_p15e_f5_src():
    return string_join(["(struct P15ePt (x f64) (y f64))", "(def- p15e-vec-raw ((v vec)) (let ((a (vec-ref v 1))) (eq a (vec-ref v 1))))", "(def- p15e-lp-vec-raw ((n i64) (v vec) acc)", "  (let ((a (vec-ref v 1)))", "    (if (fx<= n 0) acc (p15e-lp-vec-raw (fx- n 1) v (cons a acc)))))", "(def- p15e-at-any2 (v) (let ((a (at v 0))) (eq a (at v 0))))", "(def- p15e-at-f64v ((v f64-vec)) (let ((a (at v 0))) (eq a (at v 0))))", "(def- p15e-lp-at-f64v ((n i64) (v f64-vec) acc)", "  (let ((a (at v 0)))", "    (if (fx<= n 0) acc (p15e-lp-at-f64v (fx- n 1) v (cons a acc)))))", "(def p15e-f5-run ()", "  (let ((pt (make-P15ePt (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))", "        (f3 (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))))", "        (f6 (f64-vec-from-list (list (f64/ (f64 3) (f64 2))))))", "    (let ((r (p15e-lp-vec-raw 2 pt nil))", "          (r6 (p15e-lp-at-f64v 2 f6 nil)))", "      (list (p15e-vec-raw pt) (eq (car r) (cadr r)) (p15e-at-any2 f3) (p15e-at-f64v f6) (eq (car r6) (cadr r6))))))"], "\n")

# Return expected output for `p15e-run`.
def xat_p15e_exp():
    return ("(12 (15 15 15 15 3 3 3 3 5 5 5 5) (nil nil nil nil 7 7 1 1 7 7 1 1)" + " (6 101 (999 6) 5 6 7 202 (888 7) 3 7) (2 5 (999 2) 777 2)" + " 2200 0 99 99 15 6 30 0 66 0 133 5 10" + " 42 nil nil nil nil 77 nil nil 42 42 1031 1031)")

# Phase 16E: verify optimizer soundness across -O1/-O2/--check-contracts/GC64K, trap preservation, and dead-branch pre-codegen rejects.
# !caps: (!io !fs !exec)
def xat_check_p15e(cli_bin, comp, td):
    exp = xat_p15e_exp()
    lp = xat_path_join(td, "p15e_opt_reg.aln")
    bp1 = xat_path_join(td, "p15e_opt_reg_o1_elf")
    bp2 = xat_path_join(td, "p15e_opt_reg_o2_elf")
    bp_chk = xat_path_join(td, "p15e_opt_reg_chk_elf")
    lam1032 = ("(def f () (if nil (lambda (" + xat_gen_prefixed_loop("p", 0, 1032, None) + ") 1) 42))\n")
    ep, _gc = xat_p14_check_parity(comp, td, "p15e_opt_reg", xat_p15e_src(), "p15e-run", exp, True, "Phase15E-opt-reg")
    if (not (ep is None)):
        return ep
    else:
        ef5, _gcf5 = xat_p14_check_parity(comp, td, "p15e_f5_raw", xat_p15e_f5_src(), "p15e-f5-run", "(nil nil nil nil nil)", True, "Phase15E-F5-raw")
        if (not (ef5 is None)):
            return ef5
        else:
            eb_chk = xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", lp, "-O2", "--check-contracts", "--bin", bp_chk], ["Built"], "Phase15E build -O2 --check-contracts")
            if (not (eb_chk is None)):
                return eb_chk
            else:
                e_rt = xat_first_err([xat_call_ok(bp_chk, "p15e-run", exp, "Phase15E -O2 --check-contracts"), xat_cmd_call_ok(bp_chk, "--gc-size", "65536", "p15e-run", exp, "Phase15E -O2 --check-contracts GC64K"), xat_expect_fail_tokens([bp1, "--call", "p15e-trap-div0"], ["Division by zero"], "Phase15E-trap-div0 -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-trap-div0"], ["Division by zero"], "Phase15E-trap-div0 -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-trap-div0-ls"], ["Division by zero"], "Phase15E-trap-div0-ls -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-trap-div0-ls"], ["Division by zero"], "Phase15E-trap-div0-ls -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-trap-rec"], ["rec-base-trap"], "Phase15E-trap-rec -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-trap-rec"], ["rec-base-trap"], "Phase15E-trap-rec -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-trap-rec-ls"], ["rec-base-trap"], "Phase15E-trap-rec-ls -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-trap-rec-ls"], ["rec-base-trap"], "Phase15E-trap-rec-ls -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-trap-bloop"], ["first-trap"], "Phase15E-trap-bloop -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-trap-bloop"], ["first-trap"], "Phase15E-trap-bloop -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-trap-bloop-typed"], ["first-trap"], "Phase15E-trap-bloop-typed -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-trap-bloop-typed"], ["first-trap"], "Phase15E-trap-bloop-typed -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-bad-ref"], ["Index out of bounds"], "Phase15E-bad-ref -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-bad-ref"], ["Index out of bounds"], "Phase15E-bad-ref -O2"), xat_expect_fail_tokens([bp_chk, "--call", "p15e-bad-ref"], ["Contract violation"], "Phase15E-bad-ref -O2 --check-contracts"), xat_expect_fail_tokens([bp1, "--call", "p15e-bad-wrap"], ["Index out of bounds"], "Phase15E-bad-wrap -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-bad-wrap"], ["Index out of bounds"], "Phase15E-bad-wrap -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-bad-f1"], ["Index out of bounds"], "Phase15E-bad-f1 -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-bad-f1"], ["Index out of bounds"], "Phase15E-bad-f1 -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-bad-f1-hi"], ["Index out of bounds"], "Phase15E-bad-f1-hi -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-bad-f1-hi"], ["Index out of bounds"], "Phase15E-bad-f1-hi -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-bad-f2-let"], ["Index out of bounds"], "Phase15E-bad-f2-let -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-bad-f2-let"], ["Index out of bounds"], "Phase15E-bad-f2-let -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-bad-f2-letstar"], ["Index out of bounds"], "Phase15E-bad-f2-letstar -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-bad-f2-letstar"], ["Index out of bounds"], "Phase15E-bad-f2-letstar -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-bad-f3"], ["Expected integer"], "Phase15E-bad-f3 -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-bad-f3"], ["Expected integer"], "Phase15E-bad-f3 -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-bad-f6"], ["Type error: expected i64"], "Phase15E-bad-f6 -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-bad-f6"], ["Type error: expected i64"], "Phase15E-bad-f6 -O2"), xat_expect_fail_tokens([bp1, "--call", "p15e-bad-f6b"], ["Type error: expected i64"], "Phase15E-bad-f6b -O1"), xat_expect_fail_tokens([bp2, "--call", "p15e-bad-f6b"], ["Type error: expected i64"], "Phase15E-bad-f6b -O2")])
                if (not (e_rt is None)):
                    return e_rt
                else:
                    return xat_check_cli_rejects_loop(cli_bin, comp, td, [["p15e_rej_ub_o1", "(def f () (if nil totally_unbound_xyz 42))\n", ["-O1"], ["Unbound variable", "totally_unbound_xyz"], "Phase15E-rej-dead-unbound -O1"], ["p15e_rej_ub_o2", "(def f () (if nil totally_unbound_xyz 42))\n", ["-O2"], ["Unbound variable", "totally_unbound_xyz"], "Phase15E-rej-dead-unbound -O2"], ["p15e_rej_ar_o1", "(def f () (if nil (car 1 2) 42))\n", ["-O1"], ["Arity mismatch", "car"], "Phase15E-rej-dead-arity -O1"], ["p15e_rej_ar_o2", "(def f () (if nil (car 1 2) 42))\n", ["-O2"], ["Arity mismatch", "car"], "Phase15E-rej-dead-arity -O2"], ["p15e_rej_ty_o1", "(def g ((n i64)) -> i64 n)\n(def f () (if nil (f64+ \"bad\" 1) 42))\n", ["-O1"], ["Type error", "f64+"], "Phase15E-rej-dead-type -O1"], ["p15e_rej_ty_o2", "(def g ((n i64)) -> i64 n)\n(def f () (if nil (f64+ \"bad\" 1) 42))\n", ["-O2"], ["Type error", "f64+"], "Phase15E-rej-dead-type -O2"], ["p15e_rej_ty2_o1", "(def f () -> f64 (if nil (f64+ \"bad\" (f64 1)) (f64 42)))\n", ["-O1"], ["Type error", "f64+"], "Phase15E-rej-dead-type-ret -O1"], ["p15e_rej_ty2_o2", "(def f () -> f64 (if nil (f64+ \"bad\" (f64 1)) (f64 42)))\n", ["-O2"], ["Type error", "f64+"], "Phase15E-rej-dead-type-ret -O2"], ["p15e_rej_lp_o1", "(def f () (if (= 1 2) (xa-std-lparen 1) 42))\n", ["-O1"], ["Arity mismatch", "xa-std-lparen"], "Phase15E-rej-dead-lparen1 -O1"], ["p15e_rej_lp_o2", "(def f () (if (= 1 2) (xa-std-lparen 1) 42))\n", ["-O2"], ["Arity mismatch", "xa-std-lparen"], "Phase15E-rej-dead-lparen1 -O2"], ["p15e_rej_lam1032_o1", lam1032, ["-O1"], ["Too many function parameters (max 1030)"], "Phase15E-rej-dead-lam1032 -O1"], ["p15e_rej_lam1032_o2", lam1032, ["-O2"], ["Too many function parameters (max 1030)"], "Phase15E-rej-dead-lam1032 -O2"]])

# Phase 16: run Sprint 1-2 compiler optimizations (16A-16C), AVX2 packed vectors + TCP (16D), and DCE/CSE/LICM/BCE soundness (16E).
# !caps: (!io !fs !exec !actors)
def xat_run_phase16(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    e15a, gc_a = xat_check_p15a(comp, td)
    if (not (e15a is None)):
        return e15a
    else:
        e15b, gc_b = xat_check_p15b(comp, td)
        if (not (e15b is None)):
            return e15b
        else:
            e15c, gc_c = xat_p14_check_parity(comp, td, "p15c_bce", xat_p15c_src(), "p15c-run", "(100 15 10 150 198 t t t t)", True, "Phase15C-BCE")
            if (not (e15c is None)):
                return e15c
            else:
                e15d, gc_d = xat_p14_check_parity(comp, td, "p15d_pvec", xat_p15d_src(), "p15d-run", "(t 48 58 17 74 t t t t t t t)", True, "Phase15D-packed-vecs")
                if (not (e15d is None)):
                    return e15d
                elif (gc_d <= 0):
                    return ("Phase15D GC64K expected >0 minor GCs for packed vec FBIP/CoW test, got " + str(gc_d))
                else:
                    e15d_tcp = xat_check_p15d_tcp(comp, td)
                    if (not (e15d_tcp is None)):
                        return e15d_tcp
                    else:
                        e15e = xat_check_p15e(cli_bin, comp, td)
                        if (not (e15e is None)):
                            return e15e
                        else:
                            ms = xat_ms_since(t0)
                            print(("  [PASS] Phase 16 (" + str(ms) + " ms): " + "env-telem+dual-$u+shrink-wrap+29sym-case+HAMT-sym-inline+GPR-LICM+" + "$f64-cross-call+p15rf-GC64K+SRA(cons/vec/struct/data+L2R)+BCE(let-shad/interproc/refinement/wrap)+DCE/CSE/LICM-soundness+O2-precheck+AVX2(f32/i32/u8-vec+tcp-pvec) " + "-O1==-O2==GC64K(" + str(gc_a) + "," + str(gc_b) + "," + str(gc_c) + "," + str(gc_d) + ") OK"))
                            return None

# Return the Phase 17A explicit uniqueness (`!`) fixture exercising all 7 `!` container types and an in-place FBIP benchmark.
def xat_p16a_pos_src():
    return string_join(["(def- p16-upd-vec ((v !vec) (i i64)) -> !vec (put v i (+ (at v i) 1)))", "(def- p16-upd-map ((m !map) (k sym)) -> !map (put m k (+ (get m k) 1)))", "(def- p16-upd-i64v ((v !i64-vec) (i i64)) -> !i64-vec (put v i (+ (at v i) 1)))", "(def- p16-upd-f64v ((v !f64-vec) (i i64)) -> !f64-vec (put v i (f64+ (at v i) (f64 1))))", "(def- p16-upd-f32v ((v !f32-vec) (i i64)) -> !f32-vec (put v i (f64+ (at v i) (f64 1))))", "(def- p16-upd-i32v ((v !i32-vec) (i i64)) -> !i32-vec (put v i (+ (at v i) 1)))", "(def- p16-upd-u8v ((v !u8-vec) (i i64)) -> !u8-vec (put v i (+ (at v i) 1)))", "(def- p16-u-loop-i64v ((v !i64-vec) (i i64) (n i64)) -> !i64-vec", "  (if (fx>= i n) v", "    (let (((v2 !i64-vec) (put v (fxand i 63) (fx+ (at v (fxand i 63)) 1))))", "      (p16-u-loop-i64v v2 (fx+ i 1) n))))", "(def- p16-u-loop-u8v ((v !u8-vec) (i i64) (n i64)) -> !u8-vec", "  (if (fx>= i n) v", "    (p16-u-loop-u8v (u8-vec-set v (fxand i 63) (fxand (fx+ (u8-vec-ref v (fxand i 63)) 1) 255)) (fx+ i 1) n)))", "(def p16a-fbip-bench ()", "  (let* (((v !i64-vec) (i64-vec-make 64 0))", "         ((v2 !i64-vec) (p16-u-loop-i64v v 0 512))", "         ((u !u8-vec) (u8-vec-make 64 0))", "         ((u2 !u8-vec) (p16-u-loop-u8v u 0 512)))", "    (fx+ (i64-vec-sum v2) (u8-vec-sum u2))))", "(def p16a-run ()", "  (let* (((v !vec) (vec 10 20 30))", "         ((v2 !vec) (p16-upd-vec v 1))", "         ((m !map) (put (map) 'c 41))", "         ((m2 !map) (p16-upd-map m 'c))", "         ((iv !i64-vec) (i64-vec-make 4 5))", "         ((iv2 !i64-vec) (p16-upd-i64v iv 2))", "         ((fv !f64-vec) (f64-vec-from-list (list (f64 1) (f64 2))))", "         ((fv2 !f64-vec) (p16-upd-f64v fv 1))", "         ((f32v !f32-vec) (f32-vec-make 4 (f64 3)))", "         ((f32v2 !f32-vec) (p16-upd-f32v f32v 0))", "         ((i32v !i32-vec) (i32-vec-make 4 7))", "         ((i32v2 !i32-vec) (p16-upd-i32v i32v 3))", "         ((uv !u8-vec) (u8-vec-make 4 9))", "         ((uv2 !u8-vec) (p16-upd-u8v uv 1)))", "    (list (at v2 1) (get m2 'c) (at iv2 2) (f64->int (at fv2 1))", "          (f64->int (at f32v2 0)) (at i32v2 3) (at uv2 1)", "          (p16a-fbip-bench))))"], "\n")

# Phase 17A: verify `!` uniqueness parity, low FBIP `ALLOC_BYTES` (<32 KiB over 1024 updates), and 10 static uniqueness error rejects.
# !caps: (!io !fs !exec)
def xat_check_p16a(cli_bin, comp, td):
    ep, gc = xat_p14_check_parity(comp, td, "p16a_uniq", xat_p16a_pos_src(), "p16a-run", "(21 42 6 3 4 8 10 1024)", True, "Phase16A-uniq")
    if (not (ep is None)):
        return ep
    else:
        bp2 = xat_path_join(td, "p16a_uniq_o2_elf")
        es, _g, _ab, out, _err = xat_run_env_stats(bp2, ["--call", "p16a-fbip-bench"], "Phase16A FBIP alloc")
        if (not (es is None)):
            return es
        elif ((_ab < 0) or (_ab >= 32768)):
            return ("Phase16A expected low FBIP ALLOC_BYTES (< 32768) across 1024 updates, got " + str(_ab))
        else:
            return xat_check_cli_rejects_loop(cli_bin, comp, td, [["p16a_rej_alias", "(def f ((v !vec)) (vec v v))\n", None, ["Uniqueness error", "aliased/double use"], "Phase16A-rej-double-use"], ["p16a_rej_uac", "(def f ((v !vec)) (let ((w (put v 0 9))) (at v 0)))\n", None, ["Uniqueness error", "use after consume"], "Phase16A-rej-use-after-consume"], ["p16a_rej_cap", "(def f ((v !vec)) (lambda () (at v 0)))\n", None, ["Uniqueness error", "cannot capture unique variable"], "Phase16A-rej-closure-capture"], ["p16a_rej_branch", "(def f ((v !vec) c) (let ((w (if c (put v 0 1) 0))) (put v 0 2)))\n", None, ["Uniqueness error"], "Phase16A-rej-branch-consume"], ["p16a_rej_shared", "(def tk ((v !vec)) -> i64 (at v 0))\n(def f () (let ((s (vec 1 2))) (tk s)))\n", None, ["Uniqueness error", "non-unique value"], "Phase16A-rej-shared-arg"], ["p16a_rej_badt", "(def f ((x !i64)) x)\n", None, ["Uniqueness annotation !"], "Phase16A-rej-invalid-type"], ["p16a_rej_or", "(def f ((v !vec)) (let ((w (or v nil))) (put v 0 999)))\n", None, ["Uniqueness error"], "Phase16A-rej-or-borrow"], ["p16a_rej_funcall", "(def mut-u ((v !vec)) -> !vec (put v 0 999))\n(def f () (let ((s (vec 1 2)) (g mut-u)) (funcall g s)))\n", None, ["Uniqueness error"], "Phase16A-rej-funcall"], ["p16a_rej_apply", "(def mut-u ((v !vec)) -> !vec (put v 0 999))\n(def f () (apply mut-u (list (vec 1 2))))\n", None, ["Uniqueness error"], "Phase16A-rej-apply"], ["p16a_rej_lam", "(def f () (lambda ((v !vec)) (at v 0)))\n", None, ["typed parameters are not supported"], "Phase16A-rej-lambda-uniq"]])

# Return the Phase 17B `with-arena` fixture (200-iter bump reset, 280-round GC64K evacuation, depth 64/65, catch-return 1709/1710, weak-sym intern).
def xat_p16b_pure_src():
    return string_join(["(def- p16-mktrash ((n i64) (acc list)) -> list", "  (if (fx<= n 0) acc (p16-mktrash (fx- n 1) (cons (list n \"tr\" (vec n (fx+ n 1))) acc))))", "(def- p16-scalar-loop ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (let ((s (with-arena (let ((xs (p16-mktrash 40 nil))) (car (car xs))))))", "      (p16-scalar-loop (fx+ i 1) n (fx+ acc s)))))", "(def- p16-evac-round ((i i64) (outer-v vec) (outer-c list))", "  (with-arena", "    (let* ((_trash (p16-mktrash 25 nil))", "           (al (list i 'evac (cat \"s-\" (str i)) outer-c))", "           (am (put (put (map) 'k outer-v) 'n al)))", "      (list (vec (car outer-c) al) am))))", "(def- p16-evac-loop ((i i64) (n i64) (outer-v vec) (outer-c list) (last nil))", "  (if (fx>= i n) last", "    (p16-evac-loop (fx+ i 1) n outer-v outer-c (p16-evac-round i outer-v outer-c))))", "(def- p16-adepth ((d i64)) -> i64", "  (if (fx<= d 0) 11 (with-arena (fx+ 1 (p16-adepth (fx- d 1))))))", "(def- p16-crec ((n i64)) -> i64", "  (if (fx<= n 0) 7 (catch-return (fx+ 1 (p16-crec (fx- n 1))))))", "(def- p16-catch-unwind ()", "  (let* ((v (catch-return (with-arena (with-arena (let ((xs (list 1 2 3))) (return-val (fx+ 90 (car xs))))))))", "         (post (with-arena (let ((zs (p16-mktrash 15 nil))) (car (car zs))))))", "    (list v post)))", "(def- p16-wsym-fill ((i i64) (n i64)) -> i64", "  (if (fx>= i n) i", "    (let ((_s (sym (cat \"wsym_ar_\" (str i)))))", "      (p16-wsym-fill (fx+ i 1) n))))", "(def- p16-wsym-sts-fill ((i i64) (n i64)) -> i64", "  (if (fx>= i n) i", "    (let ((_s (string-to-symbol (cat \"wsym_sts_\" (str i)))))", "      (p16-wsym-sts-fill (fx+ i 1) n))))", "(def- p16-wsym-churn ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (let ((_t (with-arena (p16-mktrash 20 nil)))", "          (h (cons (vec i (fx+ i 1) (cat \"gc-\" (str i))) (list 'c (str i)))))", "      (p16-wsym-churn (fx+ i 1) n (fx+ acc (len (car h)))))))", "(def- p16-wsym-chk ((i i64) (n i64) (pfx str)) -> bool", "  (if (fx>= i n) t", "    (let* ((k (cat pfx (str i)))", "           (s1 (sym k))", "           (s2 (string-to-symbol k)))", "      (if (and (symbolp s1) (and (eq s1 s2) (equal (str s1) k)))", "        (p16-wsym-chk (fx+ i 1) n pfx)", "        nil))))", "(def- p16-mklist ((n i64) (acc list)) -> list", "  (if (fx<= n 0) acc (p16-mklist (fx- n 1) (cons n acc))))", "(def p16b-grow-nested ()", "  (let ((x (with-arena (with-arena (car (p16-mklist 8000 nil))))))", "    (fx+ x (car (p16-mklist 6250 nil)))))", "(def p16b-bump-200 () (p16-scalar-loop 0 200 0))", "(def p16b-catch-ok () (p16-crec 1709))", "(def p16b-catch-trap () (p16-crec 1710))", "(def p16b-arena-64 () (p16-adepth 64))", "(def p16b-arena-65 () (p16-adepth 65))", "(def p16b-wsym-arena ()", "  (let* ((sret (with-arena", "                 (let ((_n1 (p16-wsym-fill 0 64))", "                       (_n2 (p16-wsym-sts-fill 0 16)))", "                   (string-to-symbol (cat \"wsym_ret_\" (str 7))))))", "         (_ch (p16-wsym-churn 0 400 0))", "         (ok0 (eq (sym \"wsym_ar_0\") (sym \"wsym_ar_0\")))", "         (s63 (str (sym \"wsym_ar_63\")))", "         (ok-ar (p16-wsym-chk 0 64 \"wsym_ar_\"))", "         (ok-sts (p16-wsym-chk 0 16 \"wsym_sts_\"))", "         (ok-ret (and (symbolp sret) (and (eq sret (sym \"wsym_ret_7\")) (equal (str sret) \"wsym_ret_7\")))))", "    (list ok0 s63 (and ok-ar (and ok-sts (and ok-ret (fx> _ch 0)))))))", "(def p16b-run ()", "  (let* ((outer-c (cons 777 (list 'outer \"keep\")))", "         (outer-v (vec outer-c 888))", "         (ev (p16-evac-loop 0 280 outer-v outer-c nil))", "         (ev-ok (and (equal (at (car ev) 0) 777)", "                     (and (equal (nth 2 (at (car ev) 1)) \"s-279\")", "                          (and (equal (nth 3 (at (car ev) 1)) outer-c)", "                               (equal (get (cadr ev) 'k) outer-v))))))", "    (list (p16b-bump-200) ev-ok (p16-adepth 64) (p16-catch-unwind))))"], "\n")

# Return the Phase 17B sandbox fixture checking `with-arena` depth/memory limits and `match` or-expansion/AST-budget traps inside `xa-jit-sandbox`.
def xat_p16b_jit_src():
    return string_join(["(def p16b-mk-or10 (d v)", "  (if (fx<= d 0) v", "    (let ((s (sym (cat \"v\" (str d)))))", "      (list 'match v", "            (list (list 'or (list 'list 1 s) (list 'list 2 s) (list 'list 3 s) (list 'list 4 s))", "                  (p16b-mk-or10 (fx- d 1) s))", "            '(_ -1)))))", "(def p16b-mk-big-match (i acc)", "  (if (fx<= i 0) acc", "    (p16b-mk-big-match (fx- i 1)", "      (cons (list (list 'list i '(list a b c d e)) '(+ a b c d e)) acc))))", "(def p16b-jit-sb () !jit", "  (let* ((sb1 (xa-jit-sandbox '((def f (x) (with-arena (let ((xs (list x (+ x 1) (+ x 2)))) (car (reverse xs))))))", "                              \"f\" (list 10) \"none\" 1048576 100000))", "         (sb2 (xa-jit-sandbox '((def f (x) (with-arena (list x (vec 'a x) (put (map) 'k x)))))", "                              \"f\" (list 5) \"none\" 1048576 100000))", "         (sb65 (xa-jit-sandbox '((def g (d) (if (<= d 0) 1 (with-arena (+ 1 (g (- d 1)))))) (def f (x) (g 65)))", "                               \"f\" (list 0) \"none\" 1048576 100000))", "         (sb-mem (xa-jit-sandbox '((def lp (i acc) (if (>= i 500) acc (lp (+ i 1) (+ acc (with-arena (let ((v (i64-vec-make 64 1))) (at v 0))))))) (def f (x) (lp 0 0)))", "                                 \"f\" (list 0) \"none\" 16384 500000))", "         (sb-or10 (xa-jit-sandbox (list (list 'def 'f '(x) (p16b-mk-or10 10 'x)))", "                                  \"f\" (list '(1 (2 (3 (4 (1 (2 (3 (4 (1 (2 77))))))))))) \"none\" 1048576 100000))", "         (sb-ast (xa-jit-sandbox (list (list 'def 'f '(x) (cons 'match (cons 'x (p16b-mk-big-match 380 '((_ 0)))))))", "                                 \"f\" (list 1) \"none\" 1048576 100000))", "         (sb-or-exp (xa-jit-sandbox '((def f (x) (match x ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) (_ 0))))", "                                    \"f\" (list '(1 1 1 1 1 1 1 1 1 1 1 1)) \"none\" 1048576 100000)))", "    (and (equal sb1 (vec 'ok 12))", "         (and (and (vecp sb2) (and (eq (at sb2 0) 'ok) (equal (car (at sb2 1)) 5)))", "              (and (and (vecp sb65) (and (eq (at sb65 0) 'err) (fx>= (string-find (at sb65 1) \"with-arena nesting depth\" 0) 0)))", "                   (and (and (vecp sb-mem) (and (eq (at sb-mem 0) 'err) (and (stringp (at sb-mem 1)) (and (fx>= (string-find (at sb-mem 1) \"memory\" 0) 0) (fx>= (string-find (at sb-mem 1) \"limit\" 0) 0)))))", "                        (and (equal sb-or10 (vec 'ok 77))", "                             (and (and (vecp sb-ast) (and (eq (at sb-ast 0) 'err) (and (stringp (at sb-ast 1)) (fx>= (string-find (at sb-ast 1) \"Sandbox error\" 0) 0))))", "                                  (and (vecp sb-or-exp) (and (eq (at sb-or-exp 0) 'err) (and (stringp (at sb-or-exp 1)) (fx>= (string-find (at sb-or-exp 1) \"or-expansion limit exceeded\" 0) 0))))))))))))"], "\n")

# Phase 17B arena region growth: once a nested `with-arena` has grown the GC64K nursery and both scopes have exited,
# later allocation must collect again (the outermost exit shrinks the nursery back); nil or an error string.
# !caps: !exec
def xat_p16b_grow_chk(bp, label):
    e, gc, _ab, out, _err = xat_run_env_stats(bp, ["--gc-size", "65536", "--call", "p16b-grow-nested"], label)
    if (not (e is None)):
        return e
    elif ((not al_equal(xat_trim(out), "2")) or (gc <= 0)):
        return (label + " expected 2 with >0 GCs after the nested scopes exit, got out=" + xat_trim(out) + " gc=" + str(gc))
    else:
        return None

# Phase 17B: verify `with-arena` parity, 0-GC bump reset, depth/catch-return traps, weak-symbol survival, and sandbox limits.
# !caps: (!io !fs !exec)
def xat_check_p16b(comp, td):
    exp_pure = "(200 t 75 (91 1))"
    sb_lp = xat_path_join(td, "p16b_sb.aln")
    write_file(sb_lp, xat_p16b_jit_src())
    ep, gc = xat_p14_check_parity(comp, td, "p16b_arena", xat_p16b_pure_src(), "p16b-run", exp_pure, True, "Phase16B-arena")
    if (not (ep is None)):
        return ep
    elif (gc <= 0):
        return ("Phase16B GC64K expected >0 GCs across evacuation loop, got " + str(gc))
    else:
        bp1 = xat_path_join(td, "p16b_arena_o1_elf")
        bp2 = xat_path_join(td, "p16b_arena_o2_elf")
        eb, gc_b_2, ab_b, out_b_2, _eb = xat_run_env_stats(bp2, ["--gc-size", "65536", "--call", "p16b-bump-200"], "Phase16B bump-reset")
        if (not (eb is None)):
            return eb
        elif ((not al_equal(xat_trim(out_b_2), "200")) or (not al_num_eq(gc_b_2, 0)) or (ab_b >= 16384)):
            return ("Phase16B bump-reset expected 200, 0 GCs, tiny ALLOC_BYTES (<16384), got out=" + xat_trim(out_b_2) + " gc=" + str(gc_b_2) + " alloc=" + str(ab_b))
        else:
            return xat_first_err([xat_p16b_grow_chk(bp1, "Phase16B arena grow-shrink -O1"), xat_p16b_grow_chk(bp2, "Phase16B arena grow-shrink -O2"), xat_cmd_call_ok(comp, "--jit-aln", sb_lp, "p16b-jit-sb", "t", "Phase16B xa-jit-sandbox with-arena"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", sb_lp, "--call", "p16b-jit-sb"], "t", "Phase16B xa-jit-sandbox with-arena GC64K"), xat_call_ok(bp1, "p16b-arena-64", "75", "Phase16B arena depth 64 -O1"), xat_call_ok(bp2, "p16b-arena-64", "75", "Phase16B arena depth 64 -O2"), xat_expect_fail_tokens([bp1, "--call", "p16b-arena-65"], ["with-arena nesting depth exceeded"], "Phase16B arena depth 65 trap -O1"), xat_expect_fail_tokens([bp2, "--call", "p16b-arena-65"], ["with-arena nesting depth exceeded"], "Phase16B arena depth 65 trap -O2"), xat_call_ok(bp1, "p16b-catch-ok", "1716", "Phase16B catch depth 1709 -O1"), xat_call_ok(bp2, "p16b-catch-ok", "1716", "Phase16B catch depth 1709 -O2"), xat_expect_fail_tokens([bp1, "--call", "p16b-catch-trap"], ["Catch-return nesting depth exceeded"], "Phase16B catch depth 1710 trap -O1"), xat_expect_fail_tokens([bp2, "--call", "p16b-catch-trap"], ["Catch-return nesting depth exceeded"], "Phase16B catch depth 1710 trap -O2"), xat_call_ok(bp1, "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O1"), xat_call_ok(bp2, "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O2"), xat_cmd_call_ok(bp1, "--gc-size", "65536", "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O1 GC64K"), xat_cmd_call_ok(bp2, "--gc-size", "65536", "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O2 GC64K")])

# Phase 17C XAO check: verify cross-module capability propagation and `!dyn` enforcement in `alien-link`.
# !caps: (!fs !exec)
def xat_check_p16c_xao(linker_bin, comp, td):
    if ((linker_bin is None) or al_equal(linker_bin, "") or (xat_stat_exists(linker_bin) is None)):
        return None
    else:
        xd = xat_path_join(td, "p16c_xao")
        c1 = xat_path_join(xd, "c1.aln")
        c2_bad = xat_path_join(xd, "c2_bad.aln")
        c2_ok = xat_path_join(xd, "c2_ok.aln")
        d1 = xat_path_join(xd, "d1.aln")
        d2 = xat_path_join(xd, "d2.aln")
        d3_bad = xat_path_join(xd, "d3_bad.aln")
        bad_man = xat_path_join(xd, "bad.manifest")
        ok_man = xat_path_join(xd, "ok.manifest")
        dyn_man = xat_path_join(xd, "dyn.manifest")
        dbad_man = xat_path_join(xd, "dbad.manifest")
        bad_elf = xat_path_join(xd, "bad_elf")
        ok_elf = xat_path_join(xd, "ok_elf")
        dyn_elf = xat_path_join(xd, "dyn_elf")
        dbad_elf = xat_path_join(xd, "dbad_elf")
        cd1 = xat_path_join(xd, "c1")
        cd2 = xat_path_join(xd, "c2")
        cd3 = xat_path_join(xd, "c3")
        cd4 = xat_path_join(xd, "c4")
        sys_mkdir(xd)
        write_file(c1, "(export log-x)\n(def log-x (x) !io (print x) (+ x 41))\n")
        write_file(c2_bad, "(def main-c () (log-x 1))\n")
        write_file(c2_ok, "(def apply1 (f x) (funcall f x))\n(def main-c () !io (apply1 (lambda (n) (+ n 1)) (log-x 0)))\n")
        write_file(d1, "(def mk-log () (!io !dyn) (lambda (x) (print x) x))\n")
        write_file(d2, "(def apply-dyn (f x) !dyn (funcall f x))\n(def main-d () (!io !dyn) (apply-dyn (mk-log) 77))\n")
        write_file(d3_bad, "(def apply-p (f x) (funcall f x))\n")
        write_file(bad_man, (c1 + "\n" + c2_bad + "\n"))
        write_file(ok_man, (c1 + "\n" + c2_ok + "\n"))
        write_file(dyn_man, (d1 + "\n" + d2 + "\n"))
        write_file(dbad_man, (d1 + "\n" + d3_bad + "\n"))
        eb = xat_expect_fail_tokens([linker_bin, "--manifest", bad_man, "--out-elf", bad_elf, "--compiler", comp, "--cache-dir", cd1, "--workers", "1"], ["Capability error"], "Phase16C-xao-bad")
        if (not (eb is None)):
            return eb
        else:
            ok, out, _err = xat_exec_check([linker_bin, "--manifest", ok_man, "--out-elf", ok_elf, "--compiler", comp, "--cache-dir", cd2, "--workers", "1"], "", "Phase16C-xao-ok-link")
            if (ok is None):
                return out
            else:
                eok = xat_expect_ok_tokens([ok_elf, "--call", "main-c"], ["0", "42"], "Phase16C-xao-ok-run")
                if (not (eok is None)):
                    return eok
                else:
                    okd, outd, _errd = xat_exec_check([linker_bin, "--manifest", dyn_man, "--out-elf", dyn_elf, "--compiler", comp, "--cache-dir", cd3, "--workers", "1"], "", "Phase16C-xao-dyn-link")
                    if (okd is None):
                        return outd
                    else:
                        edok = xat_expect_ok_tokens([dyn_elf, "--call", "main-d"], ["77"], "Phase16C-xao-dyn-run")
                        if (not (edok is None)):
                            return edok
                        else:
                            return xat_expect_fail_tokens([linker_bin, "--manifest", dbad_man, "--out-elf", dbad_elf, "--compiler", comp, "--cache-dir", cd4, "--workers", "1"], ["Link error"], "Phase16C-xao-dyn-pure-ind")

# Phase 17C: verify pure-by-default `!caps`/`!dyn` builds, 23 static capability/purity/escape rejects, and cross-module XAO capability checks.
# !caps: (!fs !exec)
def xat_check_p16c(cli_bin, comp, linker_bin, td):
    f_in = xat_path_join(td, "p16c_in.txt")
    lp_pos = xat_path_join(td, "p16c_pos.aln")
    bp_pos = xat_path_join(td, "p16c_pos_elf")
    lp_dyn = xat_path_join(td, "p16c_dyn.aln")
    bp_dyn = xat_path_join(td, "p16c_dyn_elf")
    _w1 = write_file(f_in, "hello-caps")
    _w2 = write_file(lp_pos, string_join(["(def- p16c-add ((a i64) (b i64)) -> i64 (+ a b))", "(def- p16c-my-map (f xs) (if (null xs) nil (cons (funcall f (car xs)) (p16c-my-map f (cdr xs)))))", "(def- p16c-log ((s str)) !io (print s))", ("(def- p16c-rd () -> str (!io !fs-ro) (let ((txt (read-file \"" + f_in + "\"))) (print (len txt)) txt))"), "(def- p16c-act () -> i64 !actors (let ((_p (spawn (lambda (par) (send par 42)) (list (self))))) (recv)))", "(def p16c-run () (!io !fs-ro !actors) (p16c-log \"hi\") (list (p16c-add 20 22) (p16c-my-map (lambda (x) (+ x 1)) '(10 20)) (p16c-rd) (p16c-act)))"], "\n"))
    _w3 = write_file(lp_dyn, string_join(["(def- p16c-dyn-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (p16c-dyn-map f (cdr xs)))))", "(def p16c-dyn-run () (!io !dyn) (p16c-dyn-map (lambda (x) (print x) (+ x 1)) '(5 6)))"], "\n"))
    eb = xat_exec_check([cli_bin, "--compiler", comp, "--file", lp_pos, "--caps", "io,fs-ro,actors", "-O2", "--bin", bp_pos], "", "Phase16C build pos")
    ok, _out, _err = eb
    if (ok is None):
        return _out
    else:
        er = xat_expect_ok_tokens([bp_pos, "--call", "p16c-run"], ["hi", "10", "(42 (11 21) \"hello-caps\" 42)"], "Phase16C run pos")
        if (not (er is None)):
            return er
        else:
            okd, outd, _errd = xat_exec_check([cli_bin, "--compiler", comp, "--file", lp_dyn, "--caps", "io", "-O2", "--bin", bp_dyn], "", "Phase16C build dyn")
            if (okd is None):
                return outd
            else:
                edyn = xat_call_ok(bp_dyn, "p16c-dyn-run", "5\n6\n(6 7)", "Phase16C run dyn")
                if (not (edyn is None)):
                    return edyn
                else:
                    erej = xat_check_cli_rejects_loop(cli_bin, comp, td, [["p16c_rej_unann_bi", "(def f () (print 1))\n", None, ["Capability error", "pure by default"], "Phase16C-rej-unann-builtin"], ["p16c_rej_unann_call", "(def h (x) !io (print x))\n(def f (x) (h x))\n", None, ["Capability error", "!io"], "Phase16C-rej-unann-helper"], ["p16c_rej_bang_pure", "(def f (x) !pure x)\n", None, ["Capability error", "!pure is removed"], "Phase16C-rej-bang-pure"], ["p16c_rej_none", "(def f () !io 1)\n", ["--caps", "none"], ["Capability error", "declared !io", "--caps"], "Phase16C-rej-caps-none"], ["p16c_rej_defvar", "(defvar pg 0)\n(def f () 1)\n", None, ["Pure error"], "Phase16C-rej-defvar"], ["p16c_rej_setq", "(def f () (let ((x 1)) (setq x 2) x))\n", None, ["Pure error"], "Phase16C-rej-setq"], ["p16c_rej_while", "(def f () (while t 1))\n", None, ["Pure error"], "Phase16C-rej-while"], ["p16c_rej_esc_bi", "(def my-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () !io (my-map print '(1 2)))\n", None, ["Capability error", "cannot escape", "!dyn"], "Phase16C-rej-escape-builtin"], ["p16c_rej_esc_lam", "(def my-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () !io (my-map (lambda (x) (print x) x) '(1 2)))\n", None, ["Capability error", "cannot escape", "!dyn"], "Phase16C-rej-escape-lambda"], ["p16c_rej_missing_dyn", "(def my-map (f xs) (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () (!io !dyn) (my-map (lambda (x) (print x) x) '(1 2)))\n", None, ["Capability error", "dynamic closure call requires !dyn"], "Phase16C-rej-missing-dyn"], ["p16c_rej_pmap_lam", "(def run () (!actors !io) (pmap (lambda (x) (print x) x) '(1 2)))\n", None, ["Capability error", "pmap worker function must be pure"], "Phase16C-rej-pmap-impure-lam"], ["p16c_rej_pmap_fn", "(def log-v (x) !io (print x) x)\n(def run () (!actors !io) (pmap log-v '(1 2)))\n", None, ["Capability error", "pmap target", "must be pure"], "Phase16C-rej-pmap-impure-fn"], ["p16c_rej_dyn_call", "(def dyn-call (f x) !dyn (funcall f x))\n(def pure-fn (f x) (dyn-call f x))\n", None, ["Capability error", "!dyn"], "Phase16C-rej-dyn-call"], ["p16c_rej_dyn_esc", "(def dyn-call (f x) !dyn (funcall f x))\n(def pure-esc () dyn-call)\n", None, ["Capability error"], "Phase16C-rej-dyn-esc"], ["p16c_rej_dyn_lam", "(def dyn-call (f x) !dyn (funcall f x))\n(def pure-lam () (lambda (f x) (dyn-call f x)))\n", None, ["Capability error"], "Phase16C-rej-dyn-lam"], ["p16c_rej_pmap_ind", "(def mk () (!io !dyn) (lambda (x) (print x) x))\n(def run-w1 (fs) (!actors !dyn) (pmap (lambda (f) (funcall f 1)) fs))\n(def main () (!io !actors !dyn) (run-w1 (list (mk))))\n", None, ["Capability error"], "Phase16C-rej-pmap-ind"], ["p16c_rej_pmap_dyn", "(def dyn-call (f x) !dyn (funcall f x))\n(def run-w2 (fs) !actors (pmap (lambda (f) (dyn-call f 1)) fs))\n", None, ["Capability error"], "Phase16C-rej-pmap-dyn"], ["p16c_rej_top_ind", "(def mk () (!io !dyn) (lambda (x) (print x)))\n(def id (x) x)\n((id (mk)) 42)\n", None, ["Capability error"], "Phase16C-rej-top-ind"], ["p16c_rej_pmap_funcall", "(def mk () (!io !dyn) (lambda () (print 42)))\n(def run-s (fs) !actors (pmap funcall fs))\n(def main () (!io !actors !dyn) (run-s (list (mk))))\n", None, ["Capability error"], "Phase16C-rej-pmap-funcall"], ["p16c_rej_fc_funcall", "(def pure-c (f x) (funcall funcall f x))\n(def main () (!io !dyn) (pure-c (lambda (v) (print v) v) 42))\n", None, ["Capability error"], "Phase16C-rej-fc-funcall"], ["p16c_rej_fc_pmap", "(def run-fp (xs) (!actors !io !dyn) (funcall pmap (lambda (x) (print x) x) xs))\n", None, ["Capability error"], "Phase16C-rej-fc-pmap"], ["p16c_rej_esc_pmap", "(def run-ep (xs) (!actors !io !dyn) (let ((p pmap)) (funcall p (lambda (x) (print x) x) xs)))\n", None, ["Capability error"], "Phase16C-rej-esc-pmap"], ["p16c_rej_fc_spawn", "(def mk () (!io !dyn) (lambda () (print 1)))\n(def run-fs (f) !actors (funcall spawn f nil))\n(def main () (!io !actors !dyn) (run-fs (mk)))\n", None, ["Capability error"], "Phase16C-rej-fc-spawn"]])
                    if (not (erej is None)):
                        return erej
                    else:
                        return xat_check_p16c_xao(linker_bin, comp, td)

# Phase 17D: verify selective `recv-match` (`:when` guards, `:after 0`/25ms real wait, FIFO preservation, ADT patterns) under `--caps actors`.
# !caps: (!io !fs !exec)
def xat_check_p16d(cli_bin, comp, td):
    lp = xat_path_join(td, "p16d_recvmatch.aln")
    bp1 = xat_path_join(td, "p16d_o1_elf")
    bp2 = xat_path_join(td, "p16d_o2_elf")
    src = string_join(["(data p16msg (Ping (id i64) (tag str)) (Stop))", "(def p16d-run () !actors", "  (send (self) (list 'num 5))", "  (send (self) (list 'other \"skip\"))", "  (send (self) (list 'num 25))", "  (let* ((r1 (recv-match", "               ((list 'num n) :when (> n 10) (list 'hit n))", "               ((:after 100) 'timeout)))", "         (r2 (recv))", "         (r3 (recv))", "         (r4 (recv-match ((list 'num n) n) ((:after 0) 'timed0)))", "         (r5 (recv-match ((list 'num n) n) ((:after 25) 'timed25)))", "         (_p0 (send (self) (Stop)))", "         (_p1 (send (self) (Ping 3 \"lo\")))", "         (_p2 (send (self) (Ping 42 \"hi\")))", "         (a1 (recv-match", "               ((Ping id tag) :when (> id 10) (list id tag))", "               ((:after 100) 'atmo)))", "         (a2 (recv))", "         (a3 (recv)))", "    (list r1 r2 r3 r4 r5 a1 (stop-p a2) (list (ping-id a3) (ping-tag a3)))))"], "\n")
    exp = "((hit 25) (num 5) (other \"skip\") timed0 timed25 (42 \"hi\") t (3 \"lo\"))"
    write_file(lp, src)
    eb = xat_first_err([xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", lp, "--caps", "actors", "--bin", bp1], ["Built"], "Phase16D build -O1"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", lp, "--caps", "actors", "-O2", "--bin", bp2], ["Built"], "Phase16D build -O2")])
    if (not (eb is None)):
        return eb
    else:
        t0 = sys_time_ns()
        er = xat_first_err([xat_call_ok(bp1, "p16d-run", exp, "Phase16D -O1"), xat_call_ok(bp2, "p16d-run", exp, "Phase16D -O2"), xat_cmd_call_ok(bp2, "--gc-size", "65536", "p16d-run", exp, "Phase16D -O2 GC64K")])
        dt_ms = al_div((sys_time_ns() - t0), 1000000)
        if (not (er is None)):
            return er
        elif (dt_ms < 45):
            return ("Phase16D :after 25 across 3 runs completed too fast (" + str(dt_ms) + " ms < 45 ms)")
        else:
            return None

# Phase 17A XAO check: verify cross-module `!` uniqueness enforcement (plain, string-typed, mixed-case) in `alien-link`.
# !caps: (!fs !exec)
def xat_check_p16a_xao(linker_bin, comp, td):
    xd = xat_path_join(td, "p16a_xao")
    u1 = xat_path_join(xd, "u1.aln")
    u2_bad = xat_path_join(xd, "u2_bad.aln")
    u2_ok = xat_path_join(xd, "u2_ok.aln")
    bad_man = xat_path_join(xd, "bad.manifest")
    ok_man = xat_path_join(xd, "ok.manifest")
    bad_elf = xat_path_join(xd, "bad_elf")
    ok_elf = xat_path_join(xd, "ok_elf")
    c1 = xat_path_join(xd, "c1")
    c2 = xat_path_join(xd, "c2")
    sys_mkdir(xd)
    write_file(u1, "(export pub-u)\n(defun mut-xao ((v !vec)) -> !vec (vec-set v 0 99))\n(defun mut-str ((v \"!vec\")) -> !vec (vec-set v 0 88))\n(defun MutCase ((v !vec)) -> !vec (vec-set v 0 77))\n(defun pub-u () (list (mut-xao (vec 1 2)) (mut-str (vec 1 2)) (MutCase (vec 1 2))))\n")
    write_file(u2_bad, "(defun main-u () -> i64 (let ((s (vec 1 2))) (let ((a s)) (mut-xao s) (vec-ref a 0))))\n")
    write_file(u2_ok, "(defun main-u () -> i64 (vec-ref (mut-xao (vec 1 2)) 0))\n")
    write_file(bad_man, (u1 + "\n" + u2_bad + "\n"))
    write_file(ok_man, (u1 + "\n" + u2_ok + "\n"))
    u2_bad2 = xat_path_join(xd, "u2_bad2.aln")
    bad2_man = xat_path_join(xd, "bad2.manifest")
    bad2_elf = xat_path_join(xd, "bad2_elf")
    c3 = xat_path_join(xd, "c3")
    u2_bad3 = xat_path_join(xd, "u2_bad3.aln")
    bad3_man = xat_path_join(xd, "bad3.manifest")
    bad3_elf = xat_path_join(xd, "bad3_elf")
    c4 = xat_path_join(xd, "c4")
    _w2 = write_file(u2_bad2, "(defun main-u () -> i64 (let ((s (vec 1 2))) (let ((a s)) (mut-str s) (vec-ref a 0))))\n")
    _wm2 = write_file(bad2_man, (u1 + "\n" + u2_bad2 + "\n"))
    _w3 = write_file(u2_bad3, "(defun main-u () -> i64 (let ((s (vec 1 2))) (MutCase s) (MutCase s) 0))\n")
    _wm3 = write_file(bad3_man, (u1 + "\n" + u2_bad3 + "\n"))
    eb = xat_first_err([xat_expect_fail_tokens([linker_bin, "--manifest", bad_man, "--out-elf", bad_elf, "--compiler", comp, "--cache-dir", c1, "--workers", "1"], ["Uniqueness error"], "Phase16A-xao-bad"), xat_expect_fail_tokens([linker_bin, "--manifest", bad2_man, "--out-elf", bad2_elf, "--compiler", comp, "--cache-dir", c3, "--workers", "1"], ["Uniqueness error"], "Phase16A-xao-bad-str-export"), xat_expect_fail_tokens([linker_bin, "--manifest", bad3_man, "--out-elf", bad3_elf, "--compiler", comp, "--cache-dir", c4, "--workers", "1"], ["Uniqueness error"], "Phase16A-xao-bad-mixedcase")])
    if (not (eb is None)):
        return eb
    else:
        ok, out, _err = xat_exec_check([linker_bin, "--manifest", ok_man, "--out-elf", ok_elf, "--compiler", comp, "--cache-dir", c2, "--workers", "1"], "", "Phase16A-xao-ok-link")
        if (ok is None):
            return out
        else:
            return xat_call_ok(ok_elf, "main-u", "99", "Phase16A-xao-ok-run")

# Write each `(file . source)` unit under `cd`, returning the manifest text (one absolute path per line).
# !caps: !fs
def xat_p17ovr_write(cd, units, acc):
    if (units is None):
        return acc
    else:
        fp = xat_path_join(cd, head(head(units)))
        write_file(fp, tail(head(units)))
        return xat_p17ovr_write(cd, tail(units), (acc + fp + "\n"))

# Link one multi-unit case under `xd/<tag>` with `alien-link`: a `fail-p` case must fail with `want` in its output,
# any other case must link and print exactly `want` from `main`.
# !caps: (!fs !exec)
def xat_p17ovr_case(linker_bin, comp, xd, tag, units, fail_p, want):
    cd = xat_path_join(xd, tag)
    _d = sys_mkdir(cd)
    man = xat_path_join(cd, "manifest")
    elf = xat_path_join(cd, "bin")
    _m = write_file(man, xat_p17ovr_write(cd, units, ""))
    argv = [linker_bin, "--manifest", man, "--out-elf", elf, "--compiler", comp, "--cache-dir", xat_path_join(cd, "cache"), "--workers", "1"]
    label = ("Phase17A-xao-" + tag)
    if al_truthy(fail_p):
        return xat_expect_fail_tokens(argv, [want], label)
    else:
        ok, out, _err = xat_exec_check(argv, "", (label + "-link"))
        if (ok is None):
            return out
        else:
            return xat_call_ok(elf, "main", want, (label + "-run"))

# Phase 17A XAO stdlib-override and transitive-alias checks: a sibling's user `vec-get-or`/`map-get-or`/`get-or`
# (typed or not) is never borrowed like the builtin (U4), and a `!T` alias from a third unit expands in stubs (U7).
# !caps: (!fs !exec)
def xat_check_p17a_xao_ovr(linker_bin, comp, td):
    xd = xat_path_join(td, "p17a_xao_ovr")
    sys_mkdir(xd)
    return xat_first_err([xat_p17ovr_case(linker_bin, comp, xd, "u4-vec", [cons("ov.aln", "(def vec-get-or ((v (vec i64)) (idx i64) (d i64)) -> (pair (vec i64) i64) (cons v idx))\n"), cons("caller.aln", "(def leak ((v (!vec i64))) -> (list i64)\n  (let* ((p (vec-get-or v 0 0)) (a (vec-set v 0 99))) (list (vec-ref (car p) 0) (vec-ref a 0))))\n(def main () (leak (vec 1 2 3)))\n")], True, "Uniqueness error"), xat_p17ovr_case(linker_bin, comp, xd, "u4-map", [cons("ov.aln", "(def map-get-or ((m (map str i64)) (k str) (d i64)) -> (pair (map str i64) i64) (cons m d))\n"), cons("caller.aln", "(def leak ((m (!map str i64))) -> (list i64)\n  (let* ((p (map-get-or m \"k\" 0)) (a (map-put m \"k\" 99))) (list (map-get (car p) \"k\") (map-get a \"k\"))))\n(def main () (leak (map \"k\" 1)))\n")], True, "Uniqueness error"), xat_p17ovr_case(linker_bin, comp, xd, "u4-get", [cons("ov.aln", "(def get-or ((v (vec i64)) (idx i64) (d i64)) -> (pair (vec i64) i64) (cons v idx))\n"), cons("caller.aln", "(def leak ((v (!vec i64))) -> (list i64)\n  (let* ((p (get-or v 0 0)) (a (vec-set v 0 99))) (list (vec-ref (car p) 0) (vec-ref a 0))))\n(def main () (leak (vec 1 2 3)))\n")], True, "Uniqueness error"), xat_p17ovr_case(linker_bin, comp, xd, "u4-untyped", [cons("ov.aln", "(def vec-get-or (v idx d) (cons v idx))\n"), cons("caller.aln", "(def leak ((v (!vec i64))) -> list\n  (let* ((p (vec-get-or v 0 0)) (a (vec-set v 0 99))) (list p (vec-ref a 0))))\n(def main () (leak (vec 1 2 3)))\n")], True, "Uniqueness error"), xat_p17ovr_case(linker_bin, comp, xd, "u4-shared-ok", [cons("ov.aln", "(def vec-get-or ((v (vec i64)) (idx i64) (d i64)) -> (pair (vec i64) i64) (cons v idx))\n"), cons("caller.aln", "(def use-shared ((v (vec i64))) -> (list i64)\n  (let* ((p (vec-get-or v 0 0)) (a (vec-set v 0 99))) (list (vec-ref (car p) 0) (vec-ref a 0) (cdr p))))\n(def main () (use-shared (vec 1 2 3)))\n")], None, "(1 99 0)"), xat_p17ovr_case(linker_bin, comp, xd, "u4-builtin-ok", [cons("lib.aln", "(def helper ((x i64)) -> i64 (+ x 1))\n"), cons("main.aln", "(def rd ((v (!vec i64))) -> (list i64)\n  (let* ((x (vec-get-or v 0 0)) (m (map-get-or (map \"k\" 5) \"k\" 0)) (a (vec-set v 0 (helper x)))) (list x m (vec-ref a 0))))\n(def main () (rd (vec 1 2 3)))\n")], None, "(1 5 2)"), xat_p17ovr_case(linker_bin, comp, xd, "u7-alias", [cons("u_types.aln", "(type U (!vec i64))\n"), cons("u_ops.aln", "(def mut-u ((v U) (x i64)) -> U (vec-set v 0 x))\n"), cons("u_main.aln", "(def main ()\n  (let* (((v (!vec i64)) (vec 1 2 3)) ((a (!vec i64)) (mut-u v 99))) (vec-ref a 0)))\n")], None, "99"), xat_p17ovr_case(linker_bin, comp, xd, "u7-generic-alias", [cons("g_types.aln", "(type (UV a) (!vec a))\n"), cons("g_ops.aln", "(def mut-uv ((v (UV i64)) (x i64)) -> (UV i64) (vec-set v 0 x))\n"), cons("g_main.aln", "(def main () (let* (((v (!vec i64)) (vec 1 2 3)) (a (mut-uv v 77))) (vec-ref a 0)))\n")], None, "77")])

# Phase 17A XAO interface phase-2 checks (N-01/N-02): struct/data metas see cross-unit `type` aliases and struct names
# (raw f64/i64 layout and single-field arity match the defining unit's compile), sibling stubs may name the caller's
# own struct or alias, and stub types are checked statically exactly as in a whole-program compile.
# !caps: (!fs !exec)
def xat_check_p17a_xao_xif2(linker_bin, comp, td):
    xd = xat_path_join(td, "p17a_xao_xif2")
    rd = "(def ok-err (th) !try (let ((r (xa-try th))) (if (and (vecp r) (eq (at r 0) 'ok)) (list 'ok (at r 1)) (list 'err (at r 1)))))\n(def dyn-id (x) x)\n"
    sys_mkdir(xd)
    return xat_first_err([xat_p17ovr_case(linker_bin, comp, xd, "n01-f64", [cons("u1.aln", "(type Real f64)\n"), cons("u2.aln", "(struct Pt (x Real) (y Real))\n(def make-real-pt () -> Pt (make-pt 1.5 2.5))\n"), cons("u3.aln", (rd + "(def read-pt ((p Pt)) (match p ((Pt a b) (list a b))))\n(def main () !try (list (ok-err (lambda () (read-pt (make-real-pt)))) (ok-err (lambda () (read-pt (dyn-id (vec '__struct_pt \"F\" \"S\")))))))\n"))], None, "((ok (1.5 2.5)) (err \"Runtime type error\\n\"))"), xat_p17ovr_case(linker_bin, comp, xd, "n01-i64", [cons("u1.aln", "(type Num i64)\n"), cons("u2.aln", "(struct Pair2 (x Num) (y Num))\n(def make-num-pair () -> Pair2 (make-pair2 1 2))\n"), cons("u3.aln", (rd + "(def read-p ((p Pair2)) (match p ((Pair2 a b) (list a b))))\n(def main () !try (list (ok-err (lambda () (read-p (make-num-pair)))) (ok-err (lambda () (read-p (dyn-id (vec '__struct_pair2 \"F\" \"S\")))))))\n"))], None, "((ok (1 2)) (err \"Runtime type error\\n\"))"), xat_p17ovr_case(linker_bin, comp, xd, "n01-one-field", [cons("u1.aln", "(type Score i64)\n"), cons("u2.aln", "(struct Wrap (x Score))\n(def make-w () -> Wrap (make-wrap 7))\n"), cons("u3.aln", "(def read-w ((w Wrap)) (match w ((Wrap a) (+ a 1))))\n(def main () (read-w (make-w)))\n")], None, "8"), xat_p17ovr_case(linker_bin, comp, xd, "n01-one-field-struct", [cons("u1.aln", "(struct Pt (x f64) (y f64))\n"), cons("u2.aln", "(struct Hold (p Pt))\n(def mk-h () -> Hold (make-hold (make-pt 1.5 2.5)))\n"), cons("u3.aln", "(def rd ((h Hold)) (match h ((Hold p) (pt-y p))))\n(def main () (rd (mk-h)))\n")], None, "2.5"), xat_p17ovr_case(linker_bin, comp, xd, "n02-self-struct", [cons("u1.aln", "(def get-i ((b (Box i64))) -> i64 (box-val b))\n"), cons("u2.aln", "(struct (Box a) (val a))\n(def main () -> i64 (get-i \"nope\"))\n")], True, "argument to get-i expected struct:box, got str"), xat_p17ovr_case(linker_bin, comp, xd, "n02-self-alias", [cons("u1.aln", "(def get-s ((s Score)) -> Score (+ s 1))\n"), cons("u2.aln", "(type Score i64)\n(def main () -> i64 (get-s 41))\n")], None, "42"), xat_p17ovr_case(linker_bin, comp, xd, "n02-generic-struct", [cons("u1.aln", "(struct (Box a) (val a))\n"), cons("u2.aln", "(def get-i ((b (Box i64))) -> i64 (box-val b))\n"), cons("u3.aln", "(def main () -> i64 (get-i \"nope\"))\n")], True, "argument to get-i expected struct:box, got str"), xat_p17ovr_case(linker_bin, comp, xd, "n02-param-alias", [cons("u1.aln", "(type (MyFn a) (fn (a) a))\n"), cons("u2.aln", "(def call-f ((f (MyFn i64))) -> i64 (funcall f 1))\n"), cons("u3.aln", "(def main () -> i64 (call-f 42))\n")], True, "argument to call-f expected fn, got i64"), xat_p17ovr_case(linker_bin, comp, xd, "n02-ret-alias", [cons("u1.aln", "(type (MyL a) (list a))\n"), cons("u2.aln", "(def mk () -> (MyL i64) (list 1))\n"), cons("u3.aln", "(def main () -> str (car (mk)))\n")], True, "return expected str, got i64"), xat_p17ovr_case(linker_bin, comp, xd, "n02-zero-arity-alias", [cons("u1.aln", "(type Score i64)\n"), cons("u2.aln", "(def inc-score ((s Score)) -> Score (+ s 1))\n"), cons("u3.aln", "(def main () -> i64 (inc-score 41))\n")], None, "42"), xat_p17ovr_case(linker_bin, comp, xd, "br04-fn-alias-f64", [cons("u1.aln", "(type Real f64)\n"), cons("u2.aln", "(def real (x) x)\n(struct Pt (x Real) (y Real))\n(def mk-pt-dyn (a b) (make-pt a b))\n"), cons("u3.aln", (rd + "(def rd-pt ((p Pt)) (match p ((Pt a b) (list a b))))\n(def main () !try (list (ok-err (lambda () (rd-pt (make-pt 1.5 2.5)))) (ok-err (lambda () (rd-pt (dyn-id (vec '__struct_pt \"FORGED\" \"BAD\")))))))\n"))], None, "((ok (1.5 2.5)) (err \"Runtime type error\\n\"))"), xat_p17ovr_case(linker_bin, comp, xd, "br04-fn-alias-one-field", [cons("u1.aln", "(type Score i64)\n"), cons("u2.aln", "(def score (x) x)\n(struct Wrap (x Score))\n(def mk-w () -> Wrap (make-wrap 42))\n"), cons("u3.aln", "(def main () -> i64 (match (mk-w) ((Wrap x) x)))\n")], None, "42"), xat_p17ovr_case(linker_bin, comp, xd, "br01-gen-stub-any", [cons("u1.aln", "(def (id a) ((x a)) -> a x)\n"), cons("u2.aln", "(def dyn-box () -> any 42)\n(def take-str ((s str)) -> i64 (string-length s))\n(def main () -> i64 (let ((v (id (dyn-box)))) (if (stringp v) (take-str v) 0)))\n")], None, "0"), xat_p17ovr_case(linker_bin, comp, xd, "br02-ret-refinement", [cons("u1.aln", "(def my-ok (x) (> x 0))\n(def f ((x i64)) -> (i64 (my-ok x)) (+ x 1))\n"), cons("u2.aln", "(def main () -> i64 (f 41))\n")], None, "42"), xat_p17ovr_case(linker_bin, comp, xd, "ar04-reserved-private", [cons("u1.aln", "(def main () (pvec-len (pvec-push (pvec-empty) 1)))\n"), cons("u2.aln", "(def xa-pvec-len (pv) 1000)\n")], True, "Reserved internal name: xa-pvec-len"), (lambda src: (lambda trail: (lambda _w1: (lambda _w2: xat_expect_fail_tokens([comp, "--call", "xa-xao-iface-with", "--aln-file-arg", src, "--aln-file-arg", trail, "--raw"], ["Malformed XAO extforms"], "Phase17A-xao-br06-trailing-extforms"))(write_file(trail, "((xif-meta (__xa_type_meta \"real\" 0 nil f64)))\n(trailing-junk 1 2 3)\n")))(write_file(src, "(type Real f64)\n(struct Pt (x Real))\n")))(xat_path_join(xd, "br06_items.aln")))(xat_path_join(xd, "br06_src.aln"))])

# Phase 17 standard-library checks: let-ok in a Wave-2 typed module (N-11), (import result_io) under restricted
# --caps (N-12), and lib/result.aln immune to user pvec-len / try-parse-lisp overrides (N-13).
# !caps: (!fs !exec)
def xat_check_p17_neon_lib(cfg, cli_bin, comp, td):
    dir = cfg.get("dir")
    libd = ("lib" if al_equal(dir, "src") else xat_path_join(dir, "../lib"))
    lok = xat_path_join(td, "p17_letok_typed.aln")
    rio = xat_path_join(td, "p17_result_io_caps.aln")
    rhj = xat_path_join(td, "p17_result_hijack.aln")
    rio_bad = xat_path_join(td, "p17_result_io_caps_bad.aln")
    rio_ty = xat_path_join(td, "p17_result_io_types.aln")
    _wty = write_file(rio_ty, "(import result)\n(import result_io)\n(def main () (!fs-ro !try) (try-read-file 12345))\n")
    write_file(lok, ("(import result)\n(import macros)\n(def mk-l ((x i64)) -> (list i64) (list x))\n" + "(def main () (list (let-ok ((x (cons 'ok 42))) (cons 'ok (+ x 1))) (let-ok ((y (vec 'err \"e\"))) y)))\n"))
    write_file(rio, ("(import result)\n(import result_io)\n" + "(def main () !try (list (err-p (try-result (lambda () (/ 1 0)))) (ok-val (try-result (lambda () 7)))))\n"))
    write_file(rio_bad, ("(import result)\n(import result_io)\n" + "(def main () (!fs-ro !try) (err-p (try-read-file \"/nonexistent/alien-p17\")))\n"))
    write_file(rhj, ("(import result)\n(def pvec-len (pv) 1000)\n(def try-parse-lisp (s) (vec 'ok 'hijacked))\n" + "(def main () !try (let ((pv (pvec-push (pvec-empty) 42))) " + "(list (none-p (pvec-get-opt pv 5)) (option-unwrap-or (pvec-get-opt pv 0) 0) " + "(ok-val (parse-lisp-result \"(+ 1 2)\")) (pvec-len pv))))\n"))
    return xat_first_err([xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--lib-dir", libd, "--file", lok, "--run", "main"], ["((ok . 43) #(err \"e\"))"], "Phase17 N-11 let-ok in a typed module"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--lib-dir", libd, "--caps", "try", "--file", rio, "--run", "main"], ["(t 7)"], "Phase17 N-12 (import result_io) under --caps try"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--lib-dir", libd, "--caps", "fs-ro,try", "--file", rio, "--run", "main"], ["(t 7)"], "Phase17 N-12 (import result_io) under --caps fs-ro,try"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--lib-dir", libd, "--caps", "fs-ro,try", "--file", rio_bad, "--run", "main"], ["t"], "Phase17 N-12 try-read-file under --caps fs-ro,try"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--lib-dir", libd, "--caps", "try", "--file", rio_bad, "--run", "main"], ["Capability error"], "Phase17 N-12 try-read-file still needs fs-ro at the call site"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--lib-dir", libd, "--file", rhj, "--run", "main"], ["(t 42 ((+ 1 2)) 1000)"], "Phase17 N-13 lib/result immune to user pvec-len/try-parse-lisp"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--lib-dir", libd, "--file", rio_ty, "--run", "main"], ["let binding expected str, got i64"], "Phase17 N-12 result_io macros keep static argument types")])

# Return the Phase 17E pure-concurrency fixture (`pmap`, `pmap-vec`, `pfold`, `par-let`, lazy `future`/`force`, nested arena, traps, parallel AVX2).
def xat_p16e_src():
    return string_join(["(def- p16e-iota ((lo i64) (hi i64) (acc list)) -> list", "  (if (fx<= hi lo) acc (p16e-iota lo (fx- hi 1) (cons (fx- hi 1) acc))))", "(def- p16e-sum-list ((xs list) (acc i64)) -> i64", "  (if (null xs) acc (p16e-sum-list (cdr xs) (+ acc (car xs)))))", "(def- p16e-sum-vec ((v vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p16e-sum-vec v (fx+ i 1) n (+ acc (at v i)))))", "(def- p16e-rep-f64 ((n i64) (x f64) (acc list)) -> list", "  (if (fx<= n 0) acc (p16e-rep-f64 (fx- n 1) x (cons x acc))))", "(def- p16e-fib-seq ((n i64)) -> i64", "  (if (fx< n 2) n (fx+ (p16e-fib-seq (fx- n 1)) (p16e-fib-seq (fx- n 2)))))", "(def- p16e-fib-par ((n i64) (d i64)) -> i64", "  (if (or (fx<= d 0) (fx< n 2))", "    (p16e-fib-seq n)", "    (par-let ((a (p16e-fib-par (fx- n 1) (fx- d 1)))", "              (b (p16e-fib-par (fx- n 2) (fx- d 1))))", "      (fx+ a b))))", "(def- p16e-spawn-futures ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) acc", "    (p16e-spawn-futures (fx+ i 1) n (cons (future (+ i 0)) acc))))", "(def- p16e-sum-futures ((fs list) (acc i64)) -> i64", "  (if (null fs) acc (p16e-sum-futures (cdr fs) (+ acc (force (car fs))))))", "(def- p16e-fbip-axpy ((a f64) (x f64-vec) (y !f64-vec)) -> !f64-vec", "  (f64-vec-axpy a x y))", "(def- p16e-test-pmap () !actors", "  (let ((p100 (pmap (lambda (x) (+ x 1)) (p16e-iota 0 100 nil)))", "        (p140 (pmap (lambda (x) (* x 2)) (p16e-iota 0 140 nil))))", "    (list (fx= (len p100) 100) (fx= (p16e-sum-list p100 0) 5050)", "          (fx= (len p140) 140) (fx= (p16e-sum-list p140 0) 19460))))", "(def- p16e-test-pmap-vec ()", "  (let* ((pv8 (pmap-vec (lambda (x) (+ x 10)) (vec 1 2 3 4 5 6 7 8)))", "         (v200 (apply vec (p16e-iota 0 200 nil)))", "         (pv200 (pmap-vec (lambda (x) (+ x 1)) v200)))", "    (list (fx= (len pv8) 8) (fx= (p16e-sum-vec pv8 0 8 0) 116)", "          (fx= (len pv200) 200) (fx= (p16e-sum-vec pv200 0 200 0) 20100))))", "(def- p16e-test-pfold ()", "  (let ((pf-v (pfold (lambda (k) (* k 2)) (lambda (a b) (+ a b)) 0 (vec 1 2 3 4 5 6 7 8)))", "        (pf-i64 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 (i64-vec-from-list '(1 2 3 4 5 6 7 8))))", "        (pf-f64 (f64->int (pfold (lambda (k) (f64* k (f64 2))) (lambda (a b) (f64+ a b)) (f64 0)", "                                 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8))))))", "        (pf-f32 (f64->int (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 0)", "                                 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8))))))", "        (pf-i32 (pfold (lambda (k) (+ k 10)) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(1 2 3 4 5 6 7 8))))", "        (pf-u8 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3 4 5 6 7 8))))", "        (pf-lst (pfold (lambda (k) (* k k)) (lambda (a b) (+ a b)) 0 '(1 2 3 4 5 6 7 8))))", "    (list pf-v pf-i64 pf-f64 pf-f32 pf-i32 pf-u8 pf-lst)))", "(def- p16e-test-par-let ()", "  (let ((pl0 (par-let () 77))", "        (pl1 (par-let ((a 41)) (+ a 1)))", "        (pl2 (par-let ((a 10) (b 32)) (+ a b)))", "        (pl14 (par-let ((a0 1) (a1 2) (a2 3) (a3 4) (a4 5) (a5 6) (a6 7)", "                        (a7 8) (a8 9) (a9 10) (a10 11) (a11 12) (a12 13) (a13 14))", "                (+ (+ (+ a0 a1) (+ a2 a3))", "                   (+ (+ (+ a4 a5) (+ a6 a7))", "                      (+ (+ (+ a8 a9) (+ a10 a11)) (+ a12 a13))))))", "        (fib20 (p16e-fib-par 20 2))", "        (gc4k (par-let ((xs (p16e-iota 0 4000 nil))", "                        (ys (p16e-iota 4000 8000 nil)))", "                (and (fx= (len xs) 4000)", "                     (and (fx= (len ys) 4000)", "                          (and (fx= (car xs) 0) (fx= (car ys) 4000))))))", "        (uniq-pl (par-let (((v !vec) (vec 10 20 30))", "                           ((m !map) (put (map) 'k 99)))", "                   (let ((v2 (vec-set v 1 55))", "                         (m2 (put m 'k2 101)))", "                     (+ (at v2 1) (+ (get m2 'k) (get m2 'k2))))))", "        (shad-pl (let ((vec (lambda (x y) (+ x y)))", "                       (vec-ref (lambda (a b) (* a b))))", "                   (par-let ((a 3) (b 4))", "                     (list (funcall vec a b) (funcall vec-ref a b))))))", "    (list pl0 pl1 pl2 pl14 fib20 gc4k uniq-pl shad-pl)))", "(def- p16e-test-futures ()", "  (let* ((lazy-ok (let ((f (future (/ 1 0)))) 42))", "         (fs (future (+ 20 22)))", "         (fl (future (list 1 2 3)))", "         (ring280 (p16e-sum-futures (p16e-spawn-futures 0 280 nil) 0))", "         (fnest1 (future (pmap-vec (lambda (x) (+ x 1)) (vec 1 2 3 4 5 6))))", "         (fnest2 (future (pfold (lambda (x) (* x 2)) (lambda (a b) (+ a b)) 0 '(1 2 3 4 5 6)))))", "    (list lazy-ok (futurep fs) (futurep 42) (force fs) (force fs)", "          (force fl) (force fl) ring280", "          (p16e-sum-vec (force fnest1) 0 6 0) (force fnest2))))", "(def- p16e-test-arena-pmap () !actors", "  (let ((res (with-arena", "               (pmap (lambda (x)", "                       (with-arena", "                         (let ((xs (list x (+ x 1) (+ x 2))))", "                           (+ (car xs) (cadr (cdr xs))))))", "                     (p16e-iota 0 20 nil)))))", "    (list (len res) (p16e-sum-list res 0))))", "(def- p16e-err-has (r tok)", "  (and (vecp r) (and (eq (at r 0) 'err) (and (stringp (at r 1)) (fx>= (string-find (at r 1) tok 0) 0)))))", "(def- p16e-test-traps () (!actors !try)", "  (let ((t0 (xa-try (lambda () (par-let ((a (/ 1 0)) (b (error \"later-err\"))) (+ a b)))))", "        (t1 (xa-try (lambda () (par-let ((a 1) (b (error \"br1-boom\")) (c (error \"br2-boom\"))) (+ a (+ b c))))))", "        (tp (xa-try (lambda () (pmap (lambda (i)", "                                       (if (fx= i 3) (error \"pmap-i3\")", "                                         (if (fx= i 9) (error \"pmap-i9\") i)))", "                                     (p16e-iota 0 16 nil)))))", "        (ok-pl (par-let ((x 10) (y 20)) (+ x y)))", "        (ok-pm (pmap (lambda (x) (+ x 1)) '(1 2 3 4 5 6))))", "    (list (p16e-err-has t0 \"Division by zero\")", "          (p16e-err-has t1 \"br1-boom\")", "          (p16e-err-has tp \"pmap-i3\")", "          ok-pl ok-pm)))", "(def- p16e-test-avx2-par ()", "  (let* ((fx (f64-vec-from-list (p16e-rep-f64 20000 (f64 2) nil)))", "         (fy (f64-vec-scale fx (f64 3)))", "         (fadd (f64-vec-add fx fy))", "         (fmul (f64-vec-mul fx fy))", "         (faxpy (f64-vec-axpy (f64 4) fx fy))", "         (fdot (f64-vec-dot fx fy))", "         (fsum (f64-vec-sum faxpy))", "         (fbip (let (((y !f64-vec) (f64-vec-scale fx (f64 3))))", "                 (f64->int (f64-vec-sum (p16e-fbip-axpy (f64 2) fx y)))))", "         (i64s (i64-vec-sum (i64-vec-make 20000 3)))", "         (i64big (= (i64-vec-sum (i64-vec-make 20000 1000000000000000)) 20000000000000000000))", "         (f32a (f32-vec-make 40000 (f64 2)))", "         (f32b (f32-vec-scale f32a (f64 3)))", "         (f32c (f32-vec-add f32a f32b))", "         (f32s (f64->int (f32-vec-sum f32c)))", "         (f32d (f64->int (f32-vec-dot f32a f32b)))", "         (i32a (i32-vec-make 40000 3))", "         (i32b (i32-vec-make 40000 4))", "         (i32c (i32-vec-add i32a i32b))", "         (i32s (i32-vec-sum i32c))", "         (i32d (i32-vec-dot i32a i32b))", "         (i32d-2l (= (i32-vec-dot (i32-vec-make 9 1073741824) (i32-vec-make 9 1073741824)) 10376293541461622784))", "         (i32d-pneg (= (i32-vec-dot (i32-vec-make 40000 2147483647) (i32-vec-make 40000 -2147483648)) -184467440651196170240000))", "         (f32odd (f32-vec-make 32769 (f64 2)))", "         (f32odd-ok (and (= (f64->int (f32-vec-sum f32odd)) 65538)", "                         (= (f64->int (f32-vec-dot f32odd f32odd)) 131076)))", "         (f32big (f32-vec-sum (f32-vec-make 40000 (f64 \"1e35\"))))", "         (f32big-ok (and (f64> f32big (f64 \"3.9e39\")) (f64< f32big (f64 \"4.1e39\"))))", "         (u8s (u8-vec-sum (u8-vec-make 140000 3))))", "    (list (f64->int (f64-vec-sum fy))", "          (f64->int (f64-vec-sum fadd))", "          (f64->int (f64-vec-sum fmul))", "          (f64->int fsum)", "          (f64->int fdot)", "          fbip i64s i64big f32s f32d i32s i32d i32d-2l i32d-pneg f32odd-ok f32big-ok u8s)))", "(def p16e-run () (!actors !try)", "  (list (p16e-test-pmap)", "        (p16e-test-pmap-vec)", "        (p16e-test-pfold)", "        (p16e-test-par-let)", "        (p16e-test-futures)", "        (p16e-test-arena-pmap)", "        (p16e-test-traps)", "        (p16e-test-avx2-par)))"], "\n")

# Return the Phase 17E sandbox fixture verifying lazy `future`, `with-arena` futures, and FBIP/`pfold` fuel metering inside `xa-jit-sandbox`.
def xat_p16e_jit_src():
    return string_join(["(def p16e-jit-sb () !jit", "  (let ((sb-lazy (xa-jit-sandbox '((def f () (let ((x (future (/ 1 0)))) 42)))", "                                 \"f\" nil \"none\" 1048576 100000))", "        (sb-arena (xa-jit-sandbox '((def f () (let ((fut (with-arena (future (list 1 2 3))))) (force fut))))", "                                  \"f\" nil \"none\" 1048576 100000))", "        (sb-fbip-fuel (xa-jit-sandbox", "                        '((def lp (n a x (y !f64-vec))", "                            (if (<= n 0) 0 (lp (- n 1) a x (f64-vec-axpy a x y))))", "                          (def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons (f64 1) acc))))", "                          (def f ()", "                            (let ((x (f64-vec-from-list (mk 1600 nil)))", "                                  ((y !f64-vec) (f64-vec-from-list (mk 1600 nil))))", "                              (lp 500 (f64 1) x y))))", "                        \"f\" nil \"none\" 4194304 20000))", "        (sb-pfold-fuel (xa-jit-sandbox", "                         '((def f ()", "                             (let ((v (u8-vec-make 50000 1)))", "                               (pfold not eq nil v))))", "                         \"f\" nil \"none\" 1048576 2000)))", "    (and (equal sb-lazy (vec 'ok 42))", "         (equal sb-arena (vec 'ok '(1 2 3)))", "         (eq (at sb-fbip-fuel 0) 'err)", "         (eq (at sb-pfold-fuel 0) 'err))))"], "\n")

# Generate a 180-function program with shared string/BigInt literals to exercise parallel multi-worker compiler codegen.
def xat_p16e_mk_180_defuns(i: int, n: int, acc: list[Any]) -> list[Any]:
    if (i >= n):
        return reverse(cons("(def p16e-parcg-main () (list (+ (f0 1) (+ (f59 1) (+ (f119 1) (f178 1)))) (eq (s0) (s178)) (eq (b0) (b178))))", cons("(def b178 () 100000000000000000000)", cons("(def s178 () \"shared-parcg-lit\")", acc))))
    else:
        acc1 = (cons("(def b0 () 100000000000000000000)", cons("(def s0 () \"shared-parcg-lit\")", acc)) if al_num_eq(i, 0) else acc)
        return xat_p16e_mk_180_defuns(al_wrap((i + 1)), n, cons(("(def f" + str(i) + " ((x i64)) -> i64 (+ x " + str(i) + "))"), acc1))

# Return 15 static capability, internal-op, and uniqueness rejection cases for pure concurrency forms at a given `-O` level.
def xat_p16e_reject_cases_at(opt_flag, opt_lbl):
    return [[("p16e_rej_pmapvec_io_" + opt_lbl), "(def h (x) !io (print x) x)\n(def f () (pmap-vec h (vec 1 2)))\n", [opt_flag], ["Capability error"], ("Phase16E-rej-pmap-vec-" + opt_lbl)], [("p16e_rej_pfold_w_" + opt_lbl), "(def h (x) !io (print x) x)\n(def f () (pfold h (lambda (a b) (+ a b)) 0 '(1 2 3 4)))\n", [opt_flag], ["Capability error"], ("Phase16E-rej-pfold-worker-" + opt_lbl)], [("p16e_rej_pfold_c_" + opt_lbl), "(def c (a b) !io (print a) (+ a b))\n(def f () (pfold (lambda (x) x) c 0 '(1 2 3 4)))\n", [opt_flag], ["Capability error"], ("Phase16E-rej-pfold-combine-" + opt_lbl)], [("p16e_rej_parlet1_" + opt_lbl), "(def f () !io (par-let ((a (progn (print 1) 2))) a))\n", [opt_flag], ["Capability error"], ("Phase16E-rej-par-let-n1-" + opt_lbl)], [("p16e_rej_parlet2_" + opt_lbl), "(def f () !io (par-let ((a (progn (print 1) 2)) (b 3)) (+ a b)))\n", [opt_flag], ["Capability error"], ("Phase16E-rej-par-let-n2-" + opt_lbl)], [("p16e_rej_future_" + opt_lbl), "(def f () !io (future (progn (print 1) 2)))\n", [opt_flag], ["Capability error"], ("Phase16E-rej-future-" + opt_lbl)], [("p16e_rej_esc_pmapvec_" + opt_lbl), "(def f () pmap-vec)\n", [opt_flag], ["Capability error"], ("Phase16E-rej-esc-pmap-vec-" + opt_lbl)], [("p16e_rej_esc_pfold_" + opt_lbl), "(def f () pfold)\n", [opt_flag], ["Capability error"], ("Phase16E-rej-esc-pfold-" + opt_lbl)], [("p16e_rej_int_pvec_" + opt_lbl), "(def f () (__xa_par_vec 1))\n", [opt_flag], ["Forbidden internal"], ("Phase16E-rej-int-pvec-" + opt_lbl)], [("p16e_rej_int_pref_" + opt_lbl), "(def f () (__xa_par_ref (vec 1) 0))\n", [opt_flag], ["Forbidden internal"], ("Phase16E-rej-int-pref-" + opt_lbl)], [("p16e_rej_int_prun_" + opt_lbl), "(def f () (__xa_par_run (vec)))\n", [opt_flag], ["Forbidden internal"], ("Phase16E-rej-int-prun-" + opt_lbl)], [("p16e_rej_int_fut_" + opt_lbl), "(def f () (__xa_future (lambda () 1)))\n", [opt_flag], ["Forbidden internal"], ("Phase16E-rej-int-fut-" + opt_lbl)], [("p16e_rej_parlet_nonu_" + opt_lbl), "(def f () (let ((s (vec 1 2))) (par-let (((v !vec) s)) (at v 0))))\n", [opt_flag], ["Uniqueness error"], ("Phase16E-rej-parlet-nonuniq-" + opt_lbl)], [("p16e_rej_parlet_capu_" + opt_lbl), "(def f ((v !vec)) (par-let ((a (at v 0)) (b 1)) (+ a b)))\n", [opt_flag], ["Uniqueness error"], ("Phase16E-rej-parlet-capuniq-" + opt_lbl)], [("p16e_rej_parlet_dup_" + opt_lbl), "(def f () (par-let ((x 1) (x 2)) x))\n", [opt_flag], ["Duplicate binding"], ("Phase16E-rej-parlet-dup-" + opt_lbl)]]

# Phase 17E: verify pure-concurrency parity, sandbox futures/fuel, module `par-let` hygiene, 180-defun parallel codegen, and 30 rejects.
# !caps: (!io !fs !exec)
def xat_check_p16e(cli_bin, comp, td):
    exp_conc = ("((t t t t) (t t t t) (72 44 72 36 116 36 204) " + "(77 42 42 105 6765 t 255 (7 12)) " + "(42 t nil 42 42 (1 2 3) (1 2 3) 39060 27 42) " + "(20 420) (t t t 30 (2 3 4 5 6 7)) " + "(120000 160000 240000 280000 240000 200000 60000 t 320000 480000 280000 480000 t t t t 420000))")
    sb_lp = xat_path_join(td, "p16e_sb.aln")
    _wsb = write_file(sb_lp, xat_p16e_jit_src())
    ep, _gc = xat_p14_check_parity(comp, td, "p16e_conc", xat_p16e_src(), "p16e-run", exp_conc, True, "Phase16E-conc")
    if (not (ep is None)):
        return ep
    else:
        esb = xat_first_err([xat_cmd_call_ok(comp, "--jit-aln", sb_lp, "p16e-jit-sb", "t", "Phase16E xa-jit-sandbox future/with-arena"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", sb_lp, "--call", "p16e-jit-sb"], "t", "Phase16E xa-jit-sandbox future/with-arena GC64K")])
        if (not (esb is None)):
            return esb
        else:
            hyg_src = ("(module M\n" + "  (export main)\n" + "  (def vec (a b) !io (print \"x\") a)\n" + "  (def vec-ref (a b) !io (print \"y\") b)\n" + "  (def main () (par-let ((x 1) (y 2)) (+ x y))))\n" + "(import M :only (main))\n" + "(def p16e-hyg-run () (main))\n")
            cg_src = (string_join(xat_p16e_mk_180_defuns(0, 179, None), "\n") + "\n")
            eh, _gh = xat_p14_check_parity(comp, td, "p16e_hyg", hyg_src, "p16e-hyg-run", "3", True, "Phase16E-comp2-hygiene")
            if (not (eh is None)):
                return eh
            else:
                cg_lp = xat_path_join(td, "p16e_180.aln")
                cg_b1 = xat_path_join(td, "p16e_180_o1_elf")
                cg_b2 = xat_path_join(td, "p16e_180_o2_elf")
                _wcg = write_file(cg_lp, cg_src)
                ec = xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", cg_lp, cg_b1, "Phase16E-par-cg-180 -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", cg_lp, cg_b2, "Phase16E-par-cg-180 -O2"), xat_check_ldd_static(cg_b1, "Phase16E-par-cg-180 -O1 ELF64"), xat_check_ldd_static(cg_b2, "Phase16E-par-cg-180 -O2 ELF64"), xat_call_ok(cg_b1, "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O1 run"), xat_call_ok(cg_b2, "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O2 run"), xat_cmd_call_ok(cg_b1, "--gc-size", "65536", "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O1 GC64K"), xat_cmd_call_ok(cg_b2, "--gc-size", "65536", "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O2 GC64K")])
                if (not (ec is None)):
                    return ec
                else:
                    return xat_check_cli_rejects_loop(cli_bin, comp, td, append(xat_p16e_reject_cases_at("-O1", "o1"), xat_p16e_reject_cases_at("-O2", "o2")))

# Phase 17: run explicit uniqueness (17A), `with-arena` (17B), pure-by-default/`!caps`/`!dyn` (17C), `recv-match` (17D), and pure concurrency (17E).
# !caps: (!io !fs !exec)
def xat_run_phase17(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    linker_bin = cfg.get("linker")
    e = xat_first_err([xat_check_p16a(cli_bin, comp, td), xat_check_p16a_xao(linker_bin, comp, td), xat_check_p17a_xao_ovr(linker_bin, comp, td), xat_check_p17a_xao_xif2(linker_bin, comp, td), xat_check_p17_neon_lib(cfg, cli_bin, comp, td), xat_check_p16b(comp, td), xat_check_p16c(cli_bin, comp, linker_bin, td), xat_check_p16d(cli_bin, comp, td), xat_check_p16e(cli_bin, comp, td)])
    if (e is None):
        print(("  [PASS] Phase 17 (" + str(xat_ms_since(t0)) + " ms): " + "!unique(7 types+FBIP+10 rejects+xao+xao-stdlib-override/transitive-alias)+xao-iface-phase2(N-01/N-02)+lib(let-ok typed/result_io caps/result hijack)+with-arena(200-iter reset/GC64K-evac/depth64-65/wsym-intern/unwind/catch1709-1710/sandbox(mem/or10/ast))+" + "pure-by-default/!caps/!dyn/xao2(pos+dyn+18 rejects)+recv-match(:when/after0-25/FIFO/ADT/--caps actors)+" + "pure-conc(pmap-zc/pmap-vec/pfold/par-let/fut/avx2-par/par-cg) OK"))
        return None
    else:
        return e

# Return the Phase 18A generics fixture testing parameterized `(Option a)`, `(Result ok err)`, `(Box a)`, and nested generic `match`.
def xat_p17a_src():
    return string_join(["(data (Option a) (None) (Some (val a)))", "(data (Result ok err) (Ok (val ok)) (Err (msg err)))", "(struct (Box a) (val a))", "(def- p17-unwrap-opt-res ((x (Option (Result i64 str)))) -> i64", "  (match x", "    (None 0)", "    ((Some r) (match r ((Ok n) n) ((Err _e) -1)))))", "(def- p17-box-dbl ((b (Box f64))) -> (Box f64)", "  (box-with-val b (f64* (box-val b) (f64 2))))", "(def p17a-run ()", "  (let* ((o0 (None))", "         (o1 (Some (Ok 42)))", "         (o2 (Some (Err \"oops\")))", "         (b0 (make-box (f64 \"3.5\")))", "         (b1 (p17-box-dbl b0))", "         (b2 (make-box \"hi\")))", "    (list (p17-unwrap-opt-res o0)", "          (p17-unwrap-opt-res o1)", "          (p17-unwrap-opt-res o2)", "          (f64->int (box-val b0))", "          (f64->int (box-val b1))", "          (box-val b2))))"], "\n")

# Phase 18A: verify generic `data`/`struct` parity and 5 static type-parameter/unification error rejections.
# !caps: (!io !fs !exec)
def xat_check_p17a(cli_bin, comp, td):
    ep, gc = xat_p14_check_parity(comp, td, "p17a_gen", xat_p17a_src(), "p17a-run", "(0 42 -1 3 7 \"hi\")", True, "Phase17A-generics")
    if (not (ep is None)):
        return ep
    else:
        return xat_check_cli_rejects_loop(cli_bin, comp, td, [["p17a_rej_arity", "(data (Option a) (None) (Some (val a)))\n(def f ((x (Option i64 str))) 1)\n", None, ["Type error", "expects 1 type argument"], "Phase17A-rej-arity"], ["p17a_rej_unify", "(data (Option a) (None) (Some (val a)))\n(def f () -> (Option i64) (Some \"hi\"))\n", None, ["Type error", "expected"], "Phase17A-rej-unify"], ["p17a_rej_duptp", "(data (Dup a a) (Mk (x a)))\n", None, ["Type error", "duplicate type parameter"], "Phase17A-rej-dup-tparam"], ["p17a_rej_primtp", "(struct (Bad i64) (x i64))\n", None, ["Type error", "invalid type parameter"], "Phase17A-rej-prim-tparam"], ["p17a_rej_unann_helper", "(data (Option a) (None) (Some (val a)))\n(def mk () (Some \"bad\"))\n(def take-o ((x (Option i64))) -> i64 1)\n(def main () (take-o (mk)))\n", None, ["Type error"], "Phase17A-rej-unann-helper"]])

# Check whether a usable `lean` binary is present on the host.
# !caps: !exec
def xat_has_lean_p():
    return al_bool((not al_equal(xat_lean_path(), "")))

# Phase 18B: verify inline parameter/return refinements at -O1/-O2/`--check-contracts` and (when Lean is installed) 8 `--verify` proof checks.
# !caps: (!io !fs !exec)
def xat_check_p17b(cli_bin, comp, td):
    lp = xat_path_join(td, "p17b_ref.aln")
    b_o1 = xat_path_join(td, "p17b_o1_elf")
    b_o2 = xat_path_join(td, "p17b_o2_elf")
    b_chk = xat_path_join(td, "p17b_chk_elf")
    lp_vok = xat_path_join(td, "p17b_v_inline_ok.aln")
    lp_vbad_ret = xat_path_join(td, "p17b_v_inline_bad.aln")
    lp_vbad_i32 = xat_path_join(td, "p17b_v_bad_i32.aln")
    lp_vbad_u8f = xat_path_join(td, "p17b_v_bad_u8f.aln")
    lp_vbad_bm = xat_path_join(td, "p17b_v_bad_bm.aln")
    lp_vbad_parlet = xat_path_join(td, "p17b_v_parlet.aln")
    lp_vbad_ort = xat_path_join(td, "p17b_v_ort.aln")
    lp_vbad_io = xat_path_join(td, "p17b_v_io_skip.aln")
    src = string_join(["(struct p17pt (x i64))", "(def p17-safe-at ((v vec) (i i64 (and (>= i 0) (< i (vec-len v))))) -> (i64 (>= result 0))", "  (vec-ref v i))", "(def p17-clamp ((x i64 (>= x 0))) -> (i64 (>= result 10))", "  (if (< x 100) x 100))", "(def p17-mkpt ((x i64)) -> (p17pt (> (p17pt-x result) 0))", "  (make-p17pt x))", "(def p17-nonempty ((x i64)) -> (list (pairp result))", "  (if (> x 0) (list x) nil))", "(def p17b-ok () (list (p17-safe-at (vec 10 20 30) 1) (p17-clamp 25) (p17pt-x (p17-mkpt 9)) (p17-nonempty 4)))", "(def p17b-bad-param () (p17-safe-at (vec 10 20) 5))", "(def p17b-bad-ret () (p17-clamp 5))", "(def p17b-bad-mkpt () (p17-mkpt -1))", "(def p17b-bad-nonempty () (p17-nonempty 0))"], "\n")
    lp_badv = xat_path_join(td, "p17b_bad_verify.aln")
    _wbv = write_file(lp_badv, "(def p17b-badv ((x i64)) -> i64 !io\n  (ensures (> result 0))\n  0)\n")
    write_file(lp, src)
    write_file(lp_vok, "(def pos-inc ((x i64 (>= x 0))) -> (i64 (> result 0)) (+ x 1))\n")
    write_file(lp_vbad_ret, "(def bad-inc ((x i64 (>= x 0))) -> (i64 (> result 100)) (+ x 1))\n")
    write_file(lp_vbad_i32, "(def bad-i32 ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))\n")
    write_file(lp_vbad_u8f, "(def bad-u8f ((v u8-vec)) -> i64 (ensures (>= result -1)) (u8-vec-find v 1 999))\n")
    write_file(lp_vbad_bm, "(def bad-bm ((b bool) (x i64)) -> bool (ensures (= result nil)) (match b (t :when (> x 0) t) (nil :when (> x 0) nil)))\n")
    write_file(lp_vbad_parlet, "(def bad-parlet ((v i32-vec) (w i32-vec) (n i64)) -> i64 (requires (= (i32-vec-len v) n) (> n 0)) (ensures (= result 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))\n")
    write_file(lp_vbad_ort, "(data OptR2 (NoneR2) (SomeR2 (v i64)))\n(def bad-ort ((x OptR2)) -> i64 (ensures (= result 1)) (match x ((or NoneR2 t) 1)))\n")
    write_file(lp_vbad_io, "(def u-skip (x) (ensures (> result 0)) (+ x 1))\n")
    eb = xat_first_err([xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", lp, "-O1", "--bin", b_o1], ["Built"], "Phase17B build -O1"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", lp, "-O2", "--bin", b_o2], ["Built"], "Phase17B build -O2"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", lp, "-O2", "--check-contracts", "--bin", b_chk], ["Built"], "Phase17B build -O2 --check-contracts"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", lp_badv, "--verify"], ["error"], "Phase17B --verify !io+ensures fail-closed")])
    if (not (eb is None)):
        return eb
    else:
        e_rt = xat_first_err([xat_call_ok(b_o1, "p17b-ok", "(20 25 9 (4))", "Phase17B valid -O1"), xat_call_ok(b_o2, "p17b-ok", "(20 25 9 (4))", "Phase17B valid -O2"), xat_call_ok(b_chk, "p17b-ok", "(20 25 9 (4))", "Phase17B valid --check-contracts"), xat_call_ok(b_o2, "p17b-bad-ret", "5", "Phase17B unchecked bad-ret"), xat_expect_fail_tokens([b_chk, "--call", "p17b-bad-param"], ["Contract violation", "requires"], "Phase17B checked param trap"), xat_expect_fail_tokens([b_chk, "--call", "p17b-bad-ret"], ["Contract violation", "ensures"], "Phase17B checked ret trap"), xat_expect_fail_tokens([b_chk, "--call", "p17b-bad-mkpt"], ["Contract violation", "ensures"], "Phase17B checked struct ret trap"), xat_expect_fail_tokens([b_chk, "--call", "p17b-bad-nonempty"], ["Contract violation", "ensures"], "Phase17B checked list ret trap"), xat_expect_fail_tokens([b_o1, "--call", "p17b-bad-param"], ["Index out of bounds"], "Phase17B unchecked -O1 retains OOB"), xat_expect_fail_tokens([b_o2, "--call", "p17b-bad-param"], ["Index out of bounds"], "Phase17B unchecked -O2 retains OOB")])
        if (not (e_rt is None)):
            return e_rt
        elif (not ((not al_truthy(xat_lean_skip("Phase17B --verify refinement checks (7)", td))) and (al_truthy(xat_stat_exists(xat_path_join(xat_dirname(cli_bin), "alien-lean"))) or al_truthy(xat_stat_exists("build/alien-lean"))))):
            return None
        else:
            return xat_first_err([xat_expect_ok_tokens([cli_bin, "--verify", "--file", lp_vok, "--json"], ["\"ok\":true", "\"stage\":\"verify\"", "\"contracts\":1", "\"theorems\":1", "\"sorry\":0", "\"lean_exit\":0"], "Phase17B --verify inline-refinement ok"), xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad_ret, "--json"], ["\"ok\":false"], "Phase17B --verify broken inline-refinement fails"), xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad_i32, "--json"], ["\"ok\":false"], "Phase17B --verify OOB i32-vec-ref fails"), xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad_u8f, "--json"], ["\"ok\":false"], "Phase17B --verify invalid u8-vec-find start fails"), xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad_bm, "--json"], ["\"ok\":false"], "Phase17B --verify guarded non-exhaustive bool match fails"), xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad_parlet, "--json"], ["\"ok\":false"], "Phase17B --verify parallel let v/w fails"), xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad_ort, "--json"], ["\"ok\":false"], "Phase17B --verify or-pattern t fails"), xat_expect_fail_stdout_tokens([cli_bin, "--verify", "--file", lp_vbad_io, "--json"], ["\"ok\":false", "cannot extract contract"], "Phase17B --verify untyped ensures fail-closed")])

# Return the Phase 18C deep-`match` fixture (`:when` guards, `or`/`OR` patterns, nested ADTs, `recv-match` nested `or`, sentinel hygiene).
def xat_p17c_src():
    return string_join(["(data p17expr (Lit (v i64)) (Neg (e p17expr)) (Add (l p17expr) (r p17expr)))", "(data p17color P17Red P17Blue)", "(data p17lr (P17L (v i64)) (P17R (v i64)))", "(def- p17-nested-adt (p)", "  (match p", "    ((cons P17Red x) x)", "    (_ 0)))", "(def- p17-recv-or-nested () !actors", "  (let ((x 99))", "    (send (self) (cons 1 (P17R 77)))", "    (recv-match", "      ((cons 1 (or (P17L x) (P17R x))) x)", "      ((:after 100) -1))))", "(def- p17-f64-at-gc (v (fv f64-vec) (x f64)) -> f64", "  (progn (at v 0) (f64+ x (f64-vec-ref fv 0))))", "(def- p17-f64-at-loop ((n i64) v (fv f64-vec) (acc f64)) -> f64", "  (if (fx<= n 0) acc (p17-f64-at-loop (fx- n 1) v fv (p17-f64-at-gc v fv acc))))", "(def- p17-gmatch (x)", "  (match x", "    ((list a b) :when (> a b) (fx+ a b))", "    ((list a b) :when (fx= a 0) (fx* b 10))", "    ((or (list a b) (vec a b)) (fx- b a))", "    (_ -1)))", "(def- p17-or-upper (x)", "  (match x", "    ((OR 10 20) 1)", "    ((OR (list a b) (vec a b)) (fx+ a b))", "    (_ 0)))", "(def- p17-eval-e ((e p17expr)) -> i64", "  (match e", "    ((Lit v) :when (fx< v 0) (fx- 0 v))", "    ((Lit v) v)", "    ((Neg (Lit v)) :when (fx= v 0) 999)", "    ((Neg sub) (fx- 0 (p17-eval-e sub)))", "    ((Add (Lit a) (Lit b)) :when (fx= a b) (fx* a 10))", "    ((Add l r) (fx+ (p17-eval-e l) (p17-eval-e r)))))", "(def- p17-sentinel ((o p17lr)) -> i64", "  (match o", "    ((P17L v) :when (fx> v 0) (let ((__xm_else_sentinel 41)) (fx+ __xm_else_sentinel 1)))", "    ((P17L v) v)", "    ((P17R v) v)))", "(def p17c-run () !actors", "  (let ((f32v (f32-vec-make 2 (f64 \"1.5\")))", "        (f64v (f64-vec-from-list (list (f64 \"2.0\") (f64 \"2.0\")))))", "    (list (p17-gmatch '(5 2))", "          (p17-gmatch '(0 4))", "          (p17-gmatch '(2 9))", "          (p17-gmatch (vec 3 11))", "          (p17-gmatch 'other)", "          (p17-eval-e (Lit -7))", "          (p17-eval-e (Lit 7))", "          (p17-eval-e (Neg (Lit 0)))", "          (p17-eval-e (Neg (Lit 4)))", "          (p17-eval-e (Add (Lit 6) (Lit 6)))", "          (p17-eval-e (Add (Lit 3) (Neg (Lit 2))))", "          (p17-or-upper 20)", "          (p17-or-upper (vec 3 4))", "          (p17-nested-adt (cons (P17Blue) 42))", "          (p17-nested-adt (cons (P17Red) 42))", "          (p17-recv-or-nested)", "          (f64->int (p17-f64-at-loop 2500 f32v f64v (f64 \"0.0\")))", "          (p17-sentinel (P17L 5)))))"], "\n")

# Return the Phase 18C hygiene fixture ensuring shadowed `eq`/`vec-ref`/`car` don't hijack `match` and discarded deep `equal` still traps.
def xat_p17c_hygiene_src():
    return string_join(["(def match-hygiene (value)", "  (let ((eq (lambda (a b) nil)) (equal (lambda (a b) nil))", "        (vecp (lambda (v) nil)) (vec-len (lambda (v) 0))", "        (fx= (lambda (a b) nil)) (vec-ref (lambda (v i) 0))", "        (pairp (lambda (p) nil)) (car (lambda (p) 0)) (cdr (lambda (p) 0)))", "    (match value", "      ((vec 7 \"text\" (cons x y)) :when (not (eq 0 0)) (list x y))", "      (_ nil))))", "(struct match-field (label str))", "(def typed-match ((value match-field)) -> str", "  (let ((vec-ref (lambda (v i) 0)))", "    (match value ((match-field label) label))))", "(def nested-value (n acc)", "  (if (fx= n 0) acc (nested-value (fx- n 1) (cons acc nil))))", "(def discarded-equal (a b) (progn (equal a b) 1))", "(def check-semantics () !try", "  (let ((a (nested-value 513 nil)) (b (nested-value 513 nil)))", "    (list (match-hygiene (vec 7 \"text\" (cons 11 13)))", "          (typed-match (make-match-field \"field\"))", "          (match '__xa_b_eq ((quote __xa_b_eq) 'quoted) (_ nil))", "          (at (xa-try (lambda () (discarded-equal a b))) 0))))"], "\n")

# Phase 18C: verify deep `match` and hygiene parity plus 8 static exhaustiveness, duplicate-arm, `:when`, `or`-var, and internal-alias rejects.
# !caps: (!io !fs !exec)
def xat_check_p17c(cli_bin, comp, td):
    ep = xat_first_err([xat_p14_check_parity(comp, td, "p17c_match", xat_p17c_src(), "p17c-run", "(7 40 7 8 -1 7 7 999 -4 60 1 1 7 0 42 77 5000 42)", True, "Phase17C-deep-match"), xat_p14_check_parity(comp, td, "p17c_hygiene", xat_p17c_hygiene_src(), "check-semantics", "((11 13) \"field\" quoted err)", None, "Phase17C-match-hygiene-and-equality-trap")])
    if (not (ep is None)):
        return ep
    else:
        return xat_check_cli_rejects_loop(cli_bin, comp, td, [["p17c_rej_nonexh", "(data m2 (MA (x i64)) (MB))\n(def f (v) (match v ((MA x) :when (> x 0) x) (MB 0)))\n", None, ["Non-exhaustive match", "missing variant"], "Phase17C-rej-nonexh-guarded"], ["p17c_rej_dup", "(data m2 (MA (x i64)) (MB))\n(def f (v) (match v ((MA x) x) ((MA y) (+ y 1)) (MB 0)))\n", None, ["Match error", "duplicate pattern"], "Phase17C-rej-dup-arm"], ["p17c_rej_nobody", "(def f (v) (match v (x :when (> x 0))))\n", None, ["Match error", "missing body after :when"], "Phase17C-rej-when-nobody"], ["p17c_rej_orvars", "(def f (v) (match v ((or (list a b) (list a c)) a) (_ 0)))\n", None, ["Match error", "identical variables"], "Phase17C-rej-or-mismatched"], ["p17c_rej_alias_local", "(def f (x) (let ((__xa_b_eq (lambda (a b) nil))) (match x (7 1) (_ 0))))\n", None, ["Forbidden internal compiler op", "__xa_b_eq"], "Phase17C-rej-alias-local"], ["p17c_rej_alias_pattern", "(def f (x) (match x ((cons __xa_b_eq _) 1) (_ 0)))\n", None, ["Forbidden internal compiler op", "__xa_b_eq"], "Phase17C-rej-alias-pattern"], ["p17c_rej_field_type", "(struct match-field (label str))\n(def f ((v match-field)) -> i64 (let ((vec-ref (lambda (p i) 0))) (match v ((match-field label) label))))\n", None, ["Type error", "return expected i64, got str"], "Phase17C-rej-field-type"], ["p17c_rej_nested_t", "(data mwrap (Mk (b bool)))\n(def f ((w mwrap)) (match w ((Mk t) 1)))\n", None, ["Non-exhaustive match"], "Phase17C-rej-nested-t"]])

# Return the Phase 18D single-file `(module ...)` / `(import ...)` fixture testing `:only`, `:as`, private defs, and case-insensitive shadowing.
def xat_p17d_single_src():
    return string_join(["(module m1", "  (export add1 Box make-box box-v val shad)", "  (struct Box (v i64))", "  (def- priv (x) (* x 100))", "  (def val () 999)", "  (def shad ((Val i64)) -> i64 Val)", "  (def add1 ((x i64)) -> i64 (+ x 1)))", "(module m2", "  (import m1 :only (add1 Box make-box box-v))", "  (export use-it)", "  (def use-it ((x i64)) -> i64 (box-v (make-box (add1 x)))))", "(import m1 :as a)", "(import m2)", "(def p17d-single-run () (list (a/add1 9) (use-it 40) (a/shad 7)))"], "\n")

# Phase 18D: verify multi-file dotted modules (`util.math`), diamond imports, `--lib-dir`, `--auto-xao`, and concurrent overlapping content-addressed bundles.
# !caps: (!fs !exec)
def xat_check_p17d_multifile(cli_bin, comp, linker_bin, td):
    proj = xat_path_join(td, "p17d_proj")
    utild = xat_path_join(proj, "util")
    libs = xat_path_join(td, "p17d_libs")
    xaod = xat_path_join(td, "p17d_xaod")
    main_p = xat_path_join(proj, "main.aln")
    base_p = xat_path_join(proj, "base.aln")
    xao_single_p = xat_path_join(xaod, "single_mod.aln")
    app_bp = xat_path_join(proj, "app_o2_elf")
    gate = xat_path_join(td, "p17d_link_gate")
    wrapper = xat_path_join(gate, "linker")
    exp = "(16 27 31 12 21)"
    exp_edit = "(16 27 32 14 21)"
    sys_mkdir(proj)
    sys_mkdir(utild)
    sys_mkdir(libs)
    sys_mkdir(xaod)
    write_file(xat_path_join(utild, "math.aln"), string_join(["(module util.math", "  (export sq cube)", "  (def sq (x) (* x x))", "  (def- priv-scale (x) (* x 3))", "  (def cube (x) (* x (sq x))))"], "\n"))
    write_file(base_p, "(module base (export inc) (def inc (x) (+ x 1)))\n")
    write_file(xat_path_join(proj, "left.aln"), string_join(["(module left", "  (import base :as b)", "  (import util.math :only (sq))", "  (export lfn)", "  (def lfn (x) (+ (sq x) (b/inc x))))"], "\n"))
    write_file(xat_path_join(proj, "right.aln"), string_join(["(module right", "  (import base :only (inc))", "  (export rfn)", "  (def rfn (x) (* 2 (inc x))))"], "\n"))
    write_file(xat_path_join(libs, "ext.aln"), "(module ext (export triple) (def triple (x) (* x 3)))\n")
    write_file(main_p, string_join(["(import util.math :as m)", "(import left)", "(import right :as r)", "(import ext :only (triple))", "(def app-main () (list (m/sq 4) (m/cube 3) (lfn 5) (r/rfn 5) (triple 7)))"], "\n"))
    write_file(xao_single_p, xat_p17d_single_src())
    ep = xat_first_err([xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", main_p, "--lib-dir", libs, "-O1", "--run", "app-main"], [exp], "Phase17D multi-file -O1 --lib-dir"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--file", main_p, "--lib-dir", libs, "-O2", "--bin", app_bp], ["Built"], "Phase17D multi-file build -O2"), xat_call_ok(app_bp, "app-main", exp, "Phase17D multi-file -O2"), xat_cmd_call_ok(app_bp, "--gc-size", "65536", "app-main", exp, "Phase17D multi-file -O2 GC64K"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--xao-linker", linker_bin, "--file", xao_single_p, "--auto-xao", "--run", "p17d-single-run"], ["(10 41 7)"], "Phase17D --auto-xao single cold"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--xao-linker", linker_bin, "--file", xao_single_p, "--auto-xao", "--run", "p17d-single-run"], ["(10 41 7)"], "Phase17D --auto-xao single warm"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--xao-linker", linker_bin, "--file", main_p, "--lib-dir", libs, "--auto-xao", "--run", "app-main"], [exp], "Phase17D --auto-xao multi-file cold"), xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--xao-linker", linker_bin, "--file", main_p, "--lib-dir", libs, "--auto-xao", "--run", "app-main"], [exp], "Phase17D --auto-xao multi-file warm")])
    if (not (ep is None)):
        return ep
    elif (not al_truthy(xat_stat_exists(xat_path_join(xaod, ".alien_xao_cache")))):
        return "Phase17D --auto-xao did not create .alien_xao_cache"
    elif (not al_truthy(xat_stat_exists(xat_path_join(proj, ".alien_xao_cache")))):
        return "Phase17D --auto-xao did not create proj/.alien_xao_cache"
    else:
        sys_mkdir(gate)
        write_file(wrapper, string_join(["#!/bin/sh", "set -eu", "touch \"$P17D_GATE/ready\"", "while [ ! -f \"$P17D_GATE/release\" ]; do sleep 0.05; done", "exec \"$P17D_LINKER\" \"$@\""], "\n"))
        return al_or(xat_expect_ok_exact(["/bin/sh", "-c", string_join(["set -eu", "P17D_GATE=$1 P17D_LINKER=$2; export P17D_GATE P17D_LINKER", "base=$3 old_expected=$4 new_expected=$5; shift 5", "chmod 700 \"$P17D_GATE/linker\"", "\"$@\" --xao-linker \"$P17D_GATE/linker\" --bin \"$P17D_GATE/old\" > \"$P17D_GATE/old.log\" 2>&1 &", "old_pid=$!", "trap 'touch \"$P17D_GATE/release\"; wait \"$old_pid\" || :' EXIT", "n=0; until [ -f \"$P17D_GATE/ready\" ]; do", "  if ! kill -0 \"$old_pid\" 2>/dev/null || [ \"$n\" -ge 600 ]; then cat \"$P17D_GATE/old.log\" >&2; exit 1; fi", "  n=$((n + 1)); sleep 0.05", "done", "printf '%s\\n' '(module base (export inc) (def inc (x) (+ x 2)))' > \"$base\"", "\"$@\" --xao-linker \"$P17D_LINKER\" --bin \"$P17D_GATE/new\" >&2", "test \"$(\"$P17D_GATE/new\" --call app-main)\" = \"$new_expected\"", "touch \"$P17D_GATE/release\"", "if ! wait \"$old_pid\"; then cat \"$P17D_GATE/old.log\" >&2; exit 1; fi", "trap - EXIT", "test \"$(\"$P17D_GATE/old\" --call app-main)\" = \"$old_expected\"", "echo ok"], "\n"), "_", gate, linker_bin, base_p, exp, exp_edit, cli_bin, "--compiler", comp, "--file", main_p, "--lib-dir", libs, "--auto-xao"], "ok", "Phase17D overlapping --auto-xao builds each run their own revision"), lambda: xat_expect_ok_exact(["/bin/sh", "-c", "set -eu; set -- \"$1\"/_bundle_*.aln; test \"$#\" = 2; for f do sum=$(/usr/bin/sha256sum < \"$f\"); test \"${f##*/}\" = \"_bundle_${sum%% *}.aln\"; done; echo ok", "_", xat_path_join(proj, ".alien_xao_cache")], "ok", "Phase17D both content-addressed bundles match their filenames"))

# Phase 18D: verify 17 module security/isolation rejects (path traversal, symlinks, cycles, private access, `.lisp` extension, `--auto-xao` flag conflicts).
# !caps: (!fs !exec)
def xat_check_p17d_rejects(cli_bin, comp, td):
    d = xat_path_join(td, "p17d_rej")
    pkgd = xat_path_join(d, "realpkg")
    rlibs = xat_path_join(d, "real_libs")
    rentry = xat_path_join(d, "real_entry")
    _m1 = sys_mkdir(d)
    _m2 = sys_mkdir(pkgd)
    _m3 = sys_mkdir(rlibs)
    _m4 = sys_mkdir(rentry)
    _r1 = write_file(xat_path_join(d, "realmod.aln"), "(module symmod (export f) (def f () 1))\n")
    _r2 = write_file(xat_path_join(pkgd, "sub.aln"), "(module sympkg.sub (export g) (def g () 2))\n")
    _r3 = write_file(xat_path_join(d, "ca.aln"), "(module ca (import cb) (export fa) (def fa () (fb)))\n")
    _r4 = write_file(xat_path_join(d, "cb.aln"), "(module cb (import ca) (export fb) (def fb () (fa)))\n")
    _r5 = write_file(xat_path_join(d, "privm.aln"), "(module privm (export pubf) (def- privf () 7) (def pubf () (privf)))\n")
    _r6 = write_file(xat_path_join(d, "ma.aln"), "(module ma (export clash) (def clash () 1))\n")
    _r7 = write_file(xat_path_join(d, "mb.aln"), "(module mb (export clash) (def clash () 2))\n")
    _r8 = write_file(xat_path_join(rlibs, "ext.aln"), "(module ext (export triple) (def triple (x) (* x 3)))\n")
    _r9 = write_file(xat_path_join(rentry, "locm.aln"), "(module locm (export lf) (def lf () 1))\n")
    _r10 = write_file(xat_path_join(rentry, "main.aln"), "(import locm)\n(def main () (lf))\n")
    _s1 = sys_exec(["/bin/ln", "-s", "realmod.aln", xat_path_join(d, "symmod.aln")], "")
    _s2 = sys_exec(["/bin/ln", "-s", "realpkg", xat_path_join(d, "sympkg")], "")
    _s3 = sys_exec(["/bin/ln", "-s", "real_libs", xat_path_join(d, "sym_libs")], "")
    _s4 = sys_exec(["/bin/ln", "-s", "real_entry", xat_path_join(d, "sym_entry")], "")
    _e1 = write_file(xat_path_join(d, "bad_trav.aln"), "(import ../etc/passwd)\n(def f () 1)\n")
    _e2 = write_file(xat_path_join(d, "bad_abs.aln"), "(import /etc/passwd)\n(def f () 1)\n")
    _e3 = write_file(xat_path_join(d, "bad_symf.aln"), "(import symmod)\n(def main () (f))\n")
    _e4 = write_file(xat_path_join(d, "bad_symd.aln"), "(import sympkg.sub)\n(def main () (g))\n")
    _e5 = write_file(xat_path_join(d, "bad_cyc.aln"), "(import ca)\n(def main () (fa))\n")
    _e6 = write_file(xat_path_join(d, "bad_unexp.aln"), "(import privm :as p)\n(def main () (p/privf))\n")
    _e7 = write_file(xat_path_join(d, "bad_ambig.aln"), "(import ma)\n(import mb)\n(def main () (clash))\n")
    _e8 = write_file(xat_path_join(d, "bad_macro_priv.aln"), "(module pm (export pub) (def priv () 7) (def pub () (priv)))\n(defmacro steal () '(pm/priv))\n(def main () (steal))\n")
    _e9 = write_file(xat_path_join(d, "bad_direct_priv.aln"), "(module pm (export pub) (def priv () 7) (def pub () (priv)))\n(def main () (pm/priv))\n")
    _e10 = write_file(xat_path_join(d, "bad_nested_imp.aln"), "(def main () (import ma) 1)\n")
    _e11 = write_file(xat_path_join(d, "ok_symlib_entry.aln"), "(import ext :only (triple))\n(def main () (triple 1))\n")
    _e12 = write_file(xat_path_join(d, "bad_veclit_priv.aln"), "(module pmv (export pub) (def priv () 7) (def pub () (priv)))\n(def main () (at #(pmv/priv) 0))\n")
    _e13 = write_file(xat_path_join(d, "bad_9seg_mod.aln"), "(module a.b.c.d.e.f.g.h.i (export f) (def f () 1))\n(def main () 0)\n")
    _e14a = write_file(xat_path_join(d, "legacy_mod.lisp"), "(module legacy_mod (export lf) (def lf () 1))\n")
    _e14b = write_file(xat_path_join(d, "bad_legacy_ext.aln"), "(import legacy_mod)\n(def main () (lf))\n")
    bad_out = xat_path_join(d, "bad_out")
    return xat_first_err([xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_trav.aln"), "--bin", bad_out], ["Security error", "invalid module name"], "Phase17D-rej-traversal"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_abs.aln"), "--bin", bad_out], ["Security error", "invalid module name"], "Phase17D-rej-abspath"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_symf.aln"), "--bin", bad_out], ["Security error", "symlink"], "Phase17D-rej-symlink-file"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_symd.aln"), "--bin", bad_out], ["Security error", "symlink"], "Phase17D-rej-symlink-dir"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_cyc.aln"), "--bin", bad_out], ["Module error", "circular import"], "Phase17D-rej-cycle"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_unexp.aln"), "--bin", bad_out], ["Module error", "not exported"], "Phase17D-rej-unexported"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_ambig.aln"), "--bin", bad_out], ["Module error", "ambiguous unqualified import"], "Phase17D-rej-ambiguous"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_macro_priv.aln"), "--bin", bad_out], ["Module error"], "Phase17D-rej-macro-priv"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_direct_priv.aln"), "--bin", bad_out], ["Module error"], "Phase17D-rej-direct-priv"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_nested_imp.aln"), "--bin", bad_out], ["Module error"], "Phase17D-rej-nested-import"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_veclit_priv.aln"), "--bin", bad_out], ["Module error"], "Phase17D-rej-veclit-priv"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_9seg_mod.aln"), "--bin", bad_out], ["Module error"], "Phase17D-rej-9seg-mod"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "bad_legacy_ext.aln"), "--bin", bad_out], ["Module error", "not found"], "Phase17D-rej-legacy-lisp-ext"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(d, "ok_symlib_entry.aln"), "--lib-dir", xat_path_join(d, "sym_libs"), "--bin", bad_out], ["Security error", "symlink"], "Phase17D-rej-symlink-libdir"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(xat_path_join(d, "sym_entry"), "main.aln"), "--bin", bad_out], ["Security error", "symlink"], "Phase17D-rej-symlink-entrydir"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(rentry, "main.aln"), "--auto-xao", "-O2", "--bin", bad_out], ["does not support -O2"], "Phase17D-rej-autoxao-o2"), xat_expect_fail_tokens([cli_bin, "--compiler", comp, "--file", xat_path_join(rentry, "main.aln"), "--auto-xao", "--trace", "*", "--bin", bad_out], ["does not support --trace"], "Phase17D-rej-autoxao-trace")])

# Return the Phase 18F frontend fixture exercising builtin `parse-lisp` (AOT/JIT/sandbox fuel/mem/AST bounds), dup-param/case/let, and stdlib redef.
def xat_fe_src():
    return string_join(["(def fe-mk (n acc) (if (<= n 0) acc (fe-mk (- n 1) (cat acc \"(a b c) \"))))", "(def fe-nest (n acc) (if (<= n 0) acc (fe-nest (- n 1) (cat \"(\" (cat acc \")\")))))", "(def fe-ok () (let* ((a 1) (a (+ a 1))) (case a (1 'one) ((2 3) 'two) (else 'other))))", "(def fe-parse-run () !try", "  (list", "    (parse-lisp \"(1 2)\")", "    (parse-lisp \"; c\\n x 'y ''z -5 NIL T Foo\")", "    (parse-lisp \"(1 . 2) #(1 #(3) a) '() ()\")", "    (parse-lisp \"\")", "    (parse-lisp \"(a \\\"s\\\\n\\\" 'b)\")", "    (format-sexp (parse-lisp \"(a (b \\\"c\\\") 'd #(1 2))\"))", "    (equal (format-sexp (parse-lisp \"(def f (x) (+ x 1)) 'q #(1 2)\")) \"((def f (x) (+ x 1)) 'q #(1 2))\")", "    (xa-try (lambda () (parse-lisp \")\")))", "    (xa-try (lambda () (parse-lisp \"(1 2\")))", "    (xa-try (lambda () (parse-lisp \"'\")))", "    (xa-try (lambda () (parse-lisp \"(a ')\")))", "    (xa-try (lambda () (parse-lisp \"\\\"abc\")))", "    (xa-try (lambda () (parse-lisp \"#(1 . 2)\")))", "    (fe-ok)))", "(def fe-sandbox-run () !jit", "  (list", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list \"(def g (x) (+ x 1))\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list \")\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 1048576 3000)", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list (cat \";\" (fe-mk 500 \"\"))) \"none\" 1048576 1000)", "    (xa-jit-sandbox '((def f (s) (len (parse-lisp s)))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 4096 10000000)", "    (xa-jit-sandbox '((def f (s) (len (parse-lisp s)))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 8000000 10000000)", "    (let ((forms (parse-lisp \"(def g (x) (+ x 1))\"))) (xa-jit-sandbox forms \"g\" (list 41) \"none\" 1048576 100000))", "    (xa-jit-sandbox (parse-lisp (cat \"(def g (x) \" (cat (fe-nest 300 \"x\") \")\"))) \"g\" (list 41) \"none\" 1048576 100000)", "    (xa-jit-sandbox-isolated '((def f (s) (parse-lisp s))) \"f\" (list \"(1 2 #(3))\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (x x) x)) \"f\" (list 1 2) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (x) (case x (1 2) (1 3) (else 0)))) \"f\" (list 1) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (x) (let ((a 1) (a x)) a))) \"f\" (list 1) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def xa-std-parse-lisp (s) 1) (def f () 5)) \"f\" nil \"none\" 1048576 100000)))"], "\n")

# Return expected output for `fe-parse-run` covering valid syntax and 6 malformed parse error diagnostics.
def xat_fe_parse_exp():
    return "(((1 2)) (x 'y ''z -5 nil t foo) ((1 . 2) #(1 #(3) a) 'nil nil) nil ((a \"s\\n\" 'b)) \"((a (b \\\"c\\\") 'd #(1 2)))\" t #(err \"Unexpected ')'\") #(err \"Unclosed '(' or '#(' or dangling quote\") #(err \"Unclosed '(' or '#(' or dangling quote\") #(err \"Dangling quote before ')'\") #(err \"Unterminated string literal\") #(err \"Dotted pair syntax not allowed inside vector literal\") two)"

# Return expected output for `fe-sandbox-run` covering sandbox `parse-lisp`, limits, duplicates, and stdlib redefinition blocks.
def xat_fe_sandbox_exp():
    return "(#(ok ((def g (x) (+ x 1)))) #(err \"Unexpected ')'\") #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox memory limit exceeded\") #(ok 2000) #(ok 42) #(err \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\") #(ok ((1 2 #(3)))) #(err \"Duplicate parameter x in f\") #(err \"Duplicate case key 1\") #(err \"Duplicate binding a in let\") #(err \"Sandbox forbids redefining stdlib/internal functions\"))"

# Return 18 compile-time rejection cases for reserved `xa-std-*` redefinitions and duplicate parameters, `case` keys, and `let` bindings.
def xat_fe_reject_cases():
    return [["fe_rej_stdredef", "(def xa-std-parse-lisp () 1)\n(def t () 5)\n", None, ["Reserved internal name", "xa-std-parse-lisp"], "Phase18F-rej-stdlib-hook-redef"], ["fe_rej_stdpartial", "(def xa-std-fmt-loop (a b c d e) 1)\n(def t () 5)\n", ["-O2"], ["Reserved internal name", "xa-std-fmt-loop"], "Phase18F-rej-stdlib-partial-redef"], ["fe_rej_stdother", "(def xa-std-zzz-new () 1)\n(def t () 5)\n", None, ["Reserved internal name", "xa-std-zzz-new"], "Phase18F-rej-stdlib-prefix"], ["fe_rej_dupparam", "(def f (x x) x)\n(def t () (f 1 2))\n", None, ["Duplicate parameter x in f"], "Phase18F-rej-dup-param"], ["fe_rej_dupparam_ci", "(def f (a b A) a)\n", None, ["Duplicate parameter a in f"], "Phase18F-rej-dup-param-case"], ["fe_rej_duptyped", "(def f ((x i64) (x i64)) x)\n", None, ["Duplicate parameter x in f"], "Phase18F-rej-dup-typed-param"], ["fe_rej_dupdefm", "(def- g (a b a) a)\n(def f () (g 1 2 3))\n", None, ["Duplicate parameter a in g"], "Phase18F-rej-dup-def-minus"], ["fe_rej_duplam", "(def f () ((lambda (y z y) y) 1 2 3))\n", None, ["Duplicate parameter y in lambda"], "Phase18F-rej-dup-lambda"], ["fe_rej_dupbind", "(def f () (bind (a b a) (values 1 2 3) a))\n", None, ["Duplicate variable a in bind"], "Phase18F-rej-dup-bind"], ["fe_rej_dupmvlet", "(def f () (mv-let (a a) (values 1 2) a))\n", None, ["Duplicate variable a in mv-let"], "Phase18F-rej-dup-mvlet"], ["fe_rej_dupcase", "(def f (x) (case x (1 (quote a)) (1 (quote b)) (else 0)))\n", None, ["Duplicate case key 1"], "Phase18F-rej-dup-case-num"], ["fe_rej_dupcase_l", "(def f (x) (case x ((1 2) 7) ((3 2) 8) (else 0)))\n", ["-O2"], ["Duplicate case key 2"], "Phase18F-rej-dup-case-keylist"], ["fe_rej_dupcase_d", "(def f (x) (case x (1 1) (2 2) (3 3) (4 4) (5 5) (6 6) (7 7) (8 8) (3 9) (else 0)))\n", None, ["Duplicate case key 3"], "Phase18F-rej-dup-case-jumptable"], ["fe_rej_dupcase_y", "(def f (x) (case x (aa 1) (bb 2) (AA 3) (else 0)))\n", None, ["Duplicate case key aa"], "Phase18F-rej-dup-case-symbol"], ["fe_rej_dupcase_s", "(def f (x) (case x (\"k\" 1) (\"j\" 2) (\"k\" 3) (else 0)))\n", None, ["Duplicate case key k"], "Phase18F-rej-dup-case-string"], ["fe_rej_dupcase_h", "(def f (x) (case x (1 1) (1000000 2) (5000000000 3) (1000000 4) (else 0)))\n", None, ["Duplicate case key 1000000"], "Phase18F-rej-dup-case-sparse"], ["fe_rej_duplet", "(def f () (let ((a 1) (b 2) (a 3)) a))\n", None, ["Duplicate binding a in let"], "Phase18F-rej-dup-let"], ["fe_rej_duplet_t", "(def f () (let (((a i64) 1) (a 2)) a))\n", None, ["Duplicate binding a in let"], "Phase18F-rej-dup-let-typed"]]

# Return one of 3 duplicate-param/case/let fixtures used to verify `--jit-aln` rejection parity.
def xat_fe_jit_reject_src(n):
    if al_equal(n, 1):
        return "(def fe-bad-param (x x) x)\n"
    elif al_equal(n, 2):
        return "(def fe-bad-case (x) (case x (1 2) (1 3) (else 0)))\n"
    else:
        return "(def fe-bad-let () (let ((a 1) (a 2)) a))\n"

# Phase 18F: verify `parse-lisp` and duplicate/reserved-name rejections across AOT, JIT, sandbox, GC64K, CLI, and `--eval-fast`.
# !caps: (!io !fs !exec)
def xat_check_frontend_fixes(cli_bin, comp, td):
    lp = xat_path_join(td, "fe_front.aln")
    jp1 = xat_path_join(td, "fe_jitrej1.aln")
    jp2 = xat_path_join(td, "fe_jitrej2.aln")
    jp3 = xat_path_join(td, "fe_jitrej3.aln")
    pe = xat_fe_parse_exp()
    se = xat_fe_sandbox_exp()
    ep, gc = xat_p14_check_parity(comp, td, "fe_front", xat_fe_src(), "fe-parse-run", pe, None, "Phase18F-parse-lisp-AOT")
    if (not (ep is None)):
        return ep
    else:
        _w = [write_file(jp1, xat_fe_jit_reject_src(1)), write_file(jp2, xat_fe_jit_reject_src(2)), write_file(jp3, xat_fe_jit_reject_src(3))]
        return xat_first_err([xat_cmd_call_ok(comp, "--jit-aln", lp, "fe-parse-run", pe, "Phase18F parse-lisp JIT"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "fe-parse-run"], pe, "Phase18F parse-lisp JIT GC64K"), xat_cmd_call_ok(comp, "--jit-aln", lp, "fe-sandbox-run", se, "Phase18F sandbox parse-lisp+dup+std-redef"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "fe-sandbox-run"], se, "Phase18F sandbox GC64K"), xat_expect_fail_tokens([comp, "--jit-aln", jp1, "--call", "fe-bad-param"], ["Duplicate parameter x in fe-bad-param"], "Phase18F JIT rej dup param"), xat_expect_fail_tokens([comp, "--jit-aln", jp2, "--call", "fe-bad-case"], ["Duplicate case key 1"], "Phase18F JIT rej dup case"), xat_expect_fail_tokens([comp, "--jit-aln", jp3, "--call", "fe-bad-let"], ["Duplicate binding a in let"], "Phase18F JIT rej dup let"), xat_check_cli_rejects_loop(cli_bin, comp, td, xat_fe_reject_cases()), xat_check_frontend_evalfast(cli_bin, comp, td)])

# Verify the warm compile daemon's `--eval-fast` enforces duplicate checks and exposes `parse-lisp` cleanly.
# !caps: (!fs !exec)
def xat_check_frontend_evalfast(cli_bin, comp, td):
    ddir = xat_path_join(td, "fe_daemon")
    _mk = sys_mkdir(ddir)
    e_start = xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "Phase18F daemon-start")
    if (not (e_start is None)):
        return e_start
    else:
        e_body = xat_first_err([xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def f (x x) x)", "--run", "f", "--args", "(1 2)", "--daemon-dir", ddir, "--json"], ["\"ok\":false", "Duplicate parameter x in f"], "Phase18F --eval-fast dup param"), xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def f (x) (case x (1 2) (1 3) (else 0)))", "--run", "f", "--args", "(1)", "--daemon-dir", ddir, "--json"], ["\"ok\":false", "Duplicate case key 1"], "Phase18F --eval-fast dup case"), xat_expect_ok_tokens([cli_bin, "--eval-fast", "(def f (x) (parse-lisp x))", "--run", "f", "--args", "(\"(a #(1 2))\")", "--daemon-dir", ddir, "--json"], ["\"ok\":true", "((a #(1 2)))"], "Phase18F --eval-fast parse-lisp"), xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def f (x) (parse-lisp x))", "--run", "f", "--args", "(\")\")", "--daemon-dir", ddir, "--json"], ["\"ok\":false", "Unexpected"], "Phase18F --eval-fast parse-lisp malformed")])
        e_stop = xat_expect_ok_tokens([cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "Phase18F daemon-stop")
        if (not (e_body is None)):
            return e_body
        else:
            return e_stop

# Phase 18: run generics (18A), inline refinements (18B), deep `match` (18C), modules/imports (18D), and frontend/parser fixes (18F).
# !caps: (!io !fs !exec)
def xat_run_phase18(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    linker_bin = cfg.get("linker")
    e17a = xat_check_p17a(cli_bin, comp, td)
    if (not (e17a is None)):
        return e17a
    else:
        e17b = xat_check_p17b(cli_bin, comp, td)
        if (not (e17b is None)):
            return e17b
        else:
            e17c = xat_check_p17c(cli_bin, comp, td)
            if (not (e17c is None)):
                return e17c
            else:
                e17d1, _g1 = xat_p14_check_parity(comp, td, "p17d_single", xat_p17d_single_src(), "p17d-single-run", "(10 41 7)", True, "Phase17D-single-mod")
                if (not (e17d1 is None)):
                    return e17d1
                else:
                    e17d2 = xat_check_p17d_multifile(cli_bin, comp, linker_bin, td)
                    if (not (e17d2 is None)):
                        return e17d2
                    else:
                        e17d3 = xat_check_p17d_rejects(cli_bin, comp, td)
                        if (not (e17d3 is None)):
                            return e17d3
                        else:
                            e18f = xat_check_frontend_fixes(cli_bin, comp, td)
                            if (not (e18f is None)):
                                return e18f
                            else:
                                ms = xat_ms_since(t0)
                                print(("  [PASS] Phase 18 (" + str(ms) + " ms): " + "generics(Option/Result/Box/nested+5 rejects)+refinements(--check-contracts+OOB+--verify)+" + "deep-match(:when/nested-O1-jtbl/OR+5 rejects)+module/import(single+multi+util.math+diamond+--lib-dir+--auto-xao+14 rejects)+" + "parse-lisp(AOT/JIT/sandbox fuel+mem+AST bounds)+dup-param/let/case/stdlib-redef rejects(AOT/JIT/sandbox/--eval-fast) OK"))
                                return None

# Generate a space-separated `i .. n-1` integer sequence for large literal/call fixtures.
def xat_p19_nums(i, n, acc):
    if (i >= n):
        return string_join(reverse(acc), " ")
    else:
        return xat_p19_nums(al_wrap((i + 1)), n, cons(str(i), acc))

# Return the Phase 19 parity fixture (quoted/1500-elem `#(...)`, `pvec`, dynamic `f64` matrix vs typed, 1M tail `apply`, `f32-vec` f64 accum, raw i64 struct edges).
def xat_p19_src():
    return string_join(["(def p19-id (x) x)", "(def p19-q1 () '#(1 2))", "(def p19-q2 () (quote #(1 (2 3) \"s\")))", "(def p19-q3 () (let ((v '#(1 2))) (list v (vec-ref v 1))))", "(def p19-q4 () (list '#(1 2) '(a #(3)) (vecp '#(1))))", "(def p19-pv-build (i n pv) (if (fx>= i n) pv (p19-pv-build (fx+ i 1) n (pvec-push pv i))))", "(def p19-pv () (let ((pv (p19-pv-build 0 100 (pvec-empty)))) (list (pvecp pv) (pvec-len pv) (pvec-ref pv 99) (pvec-ref (pvec-set pv 5 7) 5))))", "(def p19-b2s (x) (if x \"T\" \"F\"))", "(def p19-row (a b)", "  (list (+ a b) (- a b) (* a b) (/ a b)", "        (p19-b2s (< a b)) (p19-b2s (> a b)) (p19-b2s (= a b))", "        (if (< a b) 1 0) (if (> a b) 1 0) (if (= a b) 1 0)", "        (if (< a b) 0 1) (if (> a b) 0 1) (if (= a b) 0 1) (- a b a)))", "(def p19-vals () (list (f64 \"1.5\") (f64 \"-2.25\") (f64 \"0\") (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") (f64 \"-0.0\") (f64 \"1e300\")))", "(def p19-rows1 (x ys acc) (if (null ys) (reverse acc) (p19-rows1 x (cdr ys) (cons (p19-row (p19-id x) (p19-id (car ys))) acc))))", "(def p19-rows (xs ys acc) (if (null xs) (reverse acc) (p19-rows (cdr xs) ys (cons (p19-rows1 (car xs) ys nil) acc))))", "(def p19-trow (a b)", "  (list (f64+ a b) (f64- a b) (f64* a b) (f64/ a b)", "        (p19-b2s (f64< a b)) (p19-b2s (f64> a b)) (p19-b2s (f64= a b))", "        (if (f64< a b) 1 0) (if (f64> a b) 1 0) (if (f64= a b) 1 0)", "        (if (f64< a b) 0 1) (if (f64> a b) 0 1) (if (f64= a b) 0 1) (f64- (f64- a b) a)))", "(def p19-trows1 (x ys acc) (if (null ys) (reverse acc) (p19-trows1 x (cdr ys) (cons (p19-trow x (car ys)) acc))))", "(def p19-trows (xs ys acc) (if (null xs) (reverse acc) (p19-trows (cdr xs) ys (cons (p19-trows1 (car xs) ys nil) acc))))", "(def p19-f64-same () (equal (format-sexp (p19-rows (p19-vals) (p19-vals) nil)) (format-sexp (p19-trows (p19-vals) (p19-vals) nil))))", "(def p19-f64-dyn () (let ((a (p19-id (f64 \"1.5\"))) (b (p19-id (f64 \"2.5\")))) (list (+ a a) (- a b) (* a b) (/ b a) (< a b) (> a b) (= a a) (- a b a))))", "(def p19-f64-mixed () !try", "  (list (xa-try (lambda () (+ (p19-id (f64 \"1.5\")) (p19-id 2))))", "        (xa-try (lambda () (+ (p19-id 2) (p19-id (f64 \"1.5\")))))", "        (xa-try (lambda () (< (p19-id (f64 \"1.5\")) (p19-id 2))))", "        (xa-try (lambda () (/ (p19-id 3) (p19-id (f64 \"1.5\")))))", "        (xa-try (lambda () (* (f64 \"1.5\") 2)))))", "(def p19-f64-unsup () !try (let ((a (f64 \"1.5\")) (b (f64 \"2.5\")) (da (p19-id (f64 \"1.5\"))) (db (p19-id (f64 \"2.5\")))) (list (xa-try (lambda () (<= a b))) (xa-try (lambda () (>= a b))) (xa-try (lambda () (- a))) (xa-try (lambda () (<= da db))) (xa-try (lambda () (>= da db))) (xa-try (lambda () (- da))) (xa-try (lambda () (if (<= da db) 1 2))) (xa-try (lambda () (if (>= da db) 1 2))))))", "(def p19-ap1 (n) (if (= n 0) 0 (apply p19-ap1 (list (- n 1)))))", "(def p19-ap2 (n acc) (if (= n 0) acc (apply p19-ap2 (- n 1) (list (+ acc 1)))))", "(def p19-ap3 (f n) (if (= n 0) 0 (funcall f f (- n 1))))", "(def p19-ap4 (n) (if (= n 0) 0 (apply (lambda (m) (p19-ap4 m)) (list (- n 1)))))", "(def p19-ap5 (n) (cond ((= n 0) 0) (t (let ((g p19-ap5)) (apply g (list (- n 1)))))))", "(def p19-tail () (list (p19-ap1 1000000) (p19-ap2 1000000 0) (p19-ap3 p19-ap3 1000000) (p19-ap4 1000000) (p19-ap5 1000000)))", "(def p19-f2 (a b) (list a b))", "(def p19-f7 (a b c d e f g) (list a b c d e f g))", "(def p19-tl (f xs) (apply f xs))", "(def p19-tl2 (f a xs) (apply f a xs))", "(def p19-apply-vals ()", "  (list (p19-tl p19-f2 (list 1 2)) (p19-tl p19-f7 (list 1 2 3 4 5 6 7)) (p19-tl2 p19-f2 1 (list 2)) (p19-tl + (list 1 2 3)) (p19-tl list (list 1 2 3 4 5 6 7 8 9))", "        (p19-tl car (list (list 9))) (p19-tl (lambda (x y) (+ x y)) (list 3 4)) (p19-tl2 + 1 (list 2 3)) (p19-tl p19-f2 (cons 1 (cons 2 nil)))))", "(def p19-apply-errs () !try", "  (list (xa-try (lambda () (p19-tl p19-f2 (list 1))))", "        (xa-try (lambda () (p19-tl p19-f2 (list 1 2 3))))", "        (xa-try (lambda () (p19-tl p19-f2 (cons 1 2))))", "        (xa-try (lambda () (p19-tl 5 (list 1))))", "        (xa-try (lambda () (p19-tl p19-f2 5)))", "        (xa-try (lambda () (p19-tl2 p19-f2 1 (cons 2 3))))))", "(def p19-mkf (n x acc) (if (= n 0) acc (p19-mkf (- n 1) x (cons x acc))))", "(def p19-fv (n x) (f32-vec-from-list (p19-mkf n (f64 x) nil)))", "(def p19-f32 ()", "  (list (f32-vec-dot (p19-fv 3 \"1e30\") (p19-fv 3 \"1e30\")) (f32-vec-dot (p19-fv 7 \"1e30\") (p19-fv 7 \"1e30\"))", "        (f32-vec-dot (p19-fv 8 \"1e30\") (p19-fv 8 \"1e30\")) (f32-vec-dot (p19-fv 40 \"1e30\") (p19-fv 40 \"1e30\"))", "        (f32-vec-sum (p19-fv 3 \"1e38\")) (f32-vec-sum (p19-fv 9 \"1e38\")) (f32-vec-sum (p19-fv 40 \"1e38\"))", "        (f32-vec-dot (p19-fv 40 \"1e-30\") (p19-fv 40 \"1e-30\"))", "        (f32-vec-ref (f32-vec-scale (p19-fv 3 \"3e38\") (f64 \"10.0\")) 0) (f32-vec-ref (f32-vec-scale (p19-fv 40 \"3e38\") (f64 \"10.0\")) 39)", "        (f32-vec-ref (f32-vec-add (p19-fv 3 \"3e38\") (p19-fv 3 \"3e38\")) 2) (f32-vec-ref (f32-vec-add (p19-fv 40 \"3e38\") (p19-fv 40 \"3e38\")) 39)))", "(def p19-f32-mk (n x acc) (if (= n 0) acc (p19-f32-mk (- n 1) (+ x (f64 \"0.37\")) (cons x acc))))", "(def p19-f32-ref-dot (a b i n acc) (if (>= i n) acc (p19-f32-ref-dot a b (+ i 1) n (+ acc (* (f32-vec-ref a i) (f32-vec-ref b i))))))", "(def p19-f32-ref-sum (a i n acc) (if (>= i n) acc (p19-f32-ref-sum a (+ i 1) n (+ acc (f32-vec-ref a i)))))", "(def p19-f32-relok (x y) (if (equal x y) t (< (/ (if (< x y) (- y x) (- x y)) (f64 \"1e-9\")) (if (< x y) y x))))", "(def p19-f32-chk (n)", "  (let ((a (f32-vec-from-list (p19-f32-mk n (f64 \"1.1\") nil))))", "    (and (p19-f32-relok (f32-vec-dot a a) (p19-f32-ref-dot a a 0 n (f64 \"0.0\"))) (p19-f32-relok (f32-vec-sum a) (p19-f32-ref-sum a 0 n (f64 \"0.0\"))))))", "(def p19-f32-sweep (n bad) (if (> n 300) bad (p19-f32-sweep (+ n 1) (if (p19-f32-chk n) bad (cons n bad)))))", "(def p19-f32-all-lengths () (p19-f32-sweep 0 nil))", "(struct p19pi (x i64) (y i64))", "(struct p19pm (x i64) (s str))", "(def p19-big () 4611686018427387904)", "(def p19-p63 () (* 4611686018427387904 2))", "(def p19-mn () (- 0 (p19-p63)))", "(def p19-mx () (- (p19-p63) 1))", "(def p19-raw () !try", "  (list (xa-try (lambda () (make-p19pi (p19-id (p19-big)) 1)))", "        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id (p19-big)))))", "        (xa-try (lambda () (make-p19pi (p19-id \"a\") 1)))", "        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id \"a\"))))", "        (xa-try (lambda () (make-p19pi (p19-id (* (p19-p63) (p19-p63))) 1)))", "        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id (* (p19-p63) (p19-p63))))))", "        (xa-try (lambda () (make-p19pm (p19-id (p19-big)) \"s\")))", "        (xa-try (lambda () (p19pm-with-x (make-p19pm 1 \"s\") (p19-id (p19-big)))))", "        (xa-try (lambda () (make-p19pm (p19-id \"z\") \"s\")))", "        (xa-try (lambda () (make-p19pi (p19-id nil) 1)))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 2) (p19-id nil))))))", "(def p19-raw-edges () !try", "  (list (xa-try (lambda () (make-p19pi (p19-id (p19-mx)) 1)))", "        (xa-try (lambda () (make-p19pi (p19-id (p19-p63)) 1)))", "        (xa-try (lambda () (make-p19pi (p19-id (p19-mn)) 1)))", "        (xa-try (lambda () (make-p19pi (p19-id (- (p19-mn) 1)) 1)))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-mx)))))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-p63)))))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-mn)))))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (- (p19-mn) 1)))))))", ("(def p19-q5 () (vec-len '#(" + xat_p19_nums(0, 1500, None) + ")))"), ("(def p19-q6 () (vec-len #(" + xat_p19_nums(0, 1500, None) + ")))")], "\n")

# Return the Phase 19 sandbox fixture checking vector literals, `pvec`, dynamic `f64`, tail `apply`, and 9 malformed special forms in `xa-jit-sandbox`.
def xat_p19_sb_src():
    return string_join(["(def p19-sb-call (forms fnn args) !jit (xa-jit-sandbox forms fnn args \"none\" 4194304 10000000))", "(def p19-sb () !jit", "  (list", "    (p19-sb-call '((def f () '#(1 2))) \"f\" nil)", "    (p19-sb-call '((def f () (pvec-len (pvec-push (pvec-push (pvec-empty) 1) 2)))) \"f\" nil)", "    (p19-sb-call '((def id (x) x) (def f () (let ((a (id (f64 \"1.5\")))) (list (+ a a) (< a a) (- a a a))))) \"f\" nil)", "    (p19-sb-call '((def lp (n) (if (= n 0) 7 (apply lp (list (- n 1))))) (def f () (lp 20000))) \"f\" nil)", "    (p19-sb-call '((def f () (if))) \"f\" nil)", "    (p19-sb-call '((def f () (let))) \"f\" nil)", "    (p19-sb-call '((def f () (quote 1 2))) \"f\" nil)", "    (p19-sb-call '((def f () (setq 1 2))) \"f\" nil)", "    (p19-sb-call '((def f (x) (case x (1 2) (else 3) (else 4)))) \"f\" (list 1))", "    (p19-sb-call '((def f () (lambda (x)))) \"f\" nil)", "    (p19-sb-call '((def f () (let ((x 1 2)) x))) \"f\" nil)", "    (p19-sb-call '((def f () (cond (1 2) 3))) \"f\" nil)", "    (p19-sb-call '((def f () (while))) \"f\" nil)))"], "\n")

# Return the 18 `(entry-fn expected-output)` pairs for Phase 19 cross-tier verification.
def xat_p19_calls():
    return [["p19-q1", "#(1 2)"], ["p19-q2", "#(1 (2 3) \"s\")"], ["p19-q3", "(#(1 2) 2)"], ["p19-q4", "(#(1 2) (a #(3)) t)"], ["p19-q5", "1500"], ["p19-q6", "1500"], ["p19-pv", "(t 100 99 7)"], ["p19-f64-same", "t"], ["p19-f64-dyn", "(3.0 -1.0 3.75 1.6666666666666667 t nil t -2.5)"], ["p19-f64-mixed", "(#(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\"))"], ["p19-f64-unsup", "(#(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\"))"], ["p19-tail", "(0 1000000 0 0 0)"], ["p19-apply-vals", "((1 2) (1 2 3 4 5 6 7) (1 2) 6 (1 2 3 4 5 6 7 8 9) 9 7 6 (1 2))"], ["p19-apply-errs", "(#(err \"Arity mismatch: p19-f2 expects 2 arguments, got 1\\n\") #(err \"Arity mismatch: p19-f2 expects 2 arguments, got 3\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\") #(err \"Not callable\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\"))"], ["p19-f32", "(3.000000090284798e+60 7.000000210664529e+60 8.000000240759461e+60 4.0000001203797307e+61 2.9999999040857077e+38 8.999999712257123e+38 3.999999872114277e+39 4.000000025368615e-59 inf inf inf inf)"], ["p19-f32-all-lengths", "nil"], ["p19-raw", "(#(ok #(__struct_p19pi 4611686018427387904 1)) #(ok #(__struct_p19pi 4611686018427387904 2)) #(err \"Type error: expected i64, got string\\n\") #(err \"Type error: expected i64, got string\\n\") #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(err \"i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\\n\") #(err \"i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\\n\") #(err \"Type error: expected i64, got string\\n\") #(err \"Type error: expected i64, got nil\\n\") #(err \"Type error: expected i64, got nil\\n\"))"], ["p19-raw-edges", "(#(ok #(__struct_p19pi 9223372036854775807 1)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi -9223372036854775808 1)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi 1 9223372036854775807)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi 1 -9223372036854775808)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\"))"]]

# Return the expected output vector for `p19-sb`.
def xat_p19_exp_sb():
    return "(#(ok #(1 2)) #(ok 2) #(ok (3.0 nil -1.5)) #(ok 7) #(err \"Malformed if\") #(err \"Malformed let\") #(err \"quote expects 1 arg\") #(err \"setq target must be symbol: 1\") #(err \"Duplicate else clause in case\") #(err \"lambda requires params and body\") #(err \"Invalid let binding: (x 1 2)\") #(err \"Malformed cond clauses\") #(err \"Malformed while\"))"

# Every call runs -O1, -O2, -O1 under a 64 KiB GC, and --jit-aln, and must print exactly the expected text.
# !caps: !exec
def xat_p19_run_calls(comp, bp1, bp2, lp, calls):
    if (calls is None):
        return None
    else:
        c = head(calls)
        fn = head(c)
        exp = head(tail(c))
        e = xat_first_err([xat_call_ok(bp1, fn, exp, ("P19 -O1 " + fn)), xat_call_ok(bp2, fn, exp, ("P19 -O2 " + fn)), xat_cmd_call_ok(bp1, "--gc-size", "65536", fn, exp, ("P19 GC64K " + fn)), xat_cmd_call_ok(comp, "--jit-aln", lp, fn, exp, ("P19 JIT " + fn))])
        if (not (e is None)):
            return e
        else:
            return xat_p19_run_calls(comp, bp1, bp2, lp, tail(calls))

# Names of every builtin in the compiler's builtin tables (xa-builtin-info*), plus the public stdlib functions that
# ship embedded in every program (pvec-*), as a program that references each one as a value (and calls pmap directly,
# since pure-by-default forbids first-class pmap). AOT, --jit-aln and the Tier-1 sandbox (every capability granted)
# must all accept it: a builtin that is missing from one of them fails this test.
# Scan `xa_comp_analysis.aln` for every non-internal builtin name in `xa-builtin-info*`.
def xat_p19_collect_names(txt, pos, lim, acc):
    p = string_find(txt, "(equal name \"", pos)
    if ((p < 0) or (p >= lim)):
        return reverse(acc)
    else:
        s = al_wrap((p + 13))
        q = string_find(txt, "\"", s)
        nm = al_sub(txt, s, q)
        return xat_p19_collect_names(txt, al_wrap((q + 1)), lim, (acc if ((al_len(nm) >= 2) and al_equal(al_sub(nm, 0, 2), "__")) else cons(nm, acc)))

# Scan `xa_stdlib_embed.aln` for every public embedded stdlib function name (e.g., `pvec-*`).
def xat_p19_collect_std(txt, pos, acc):
    p = string_find(txt, "`defun ", pos)
    if (p < 0):
        return reverse(acc)
    else:
        s = al_wrap((p + 7))
        q = string_find(txt, " ", s)
        nm = al_sub(txt, s, q)
        return xat_p19_collect_std(txt, q, (acc if ((string_find(nm, "\"", 0) >= 0) or ((al_len(nm) >= 3) and al_equal(al_sub(nm, 0, 3), "xa-"))) else cons(nm, acc)))

# Generate a program referencing every discovered builtin and embedded stdlib function to check availability.
def xat_p19_builtin_defs(names, caps, i, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        form = (("(def pb" + str(i) + " () " + caps + " (if (fx= (len \"a\") 0) (pmap (lambda (x) x) nil) 1))") if al_equal(nm, "pmap") else (("(def pb" + str(i) + " () " + caps + " (if (fx= (len \"a\") 0) (pmap-vec (lambda (x) x) (vec)) 1))") if al_equal(nm, "pmap-vec") else (("(def pb" + str(i) + " () " + caps + " (if (fx= (len \"a\") 0) (pfold (lambda (x) x) (lambda (a b) a) 0 nil) 1))") if al_equal(nm, "pfold") else ("(def pb" + str(i) + " () " + caps + " (let ((f " + nm + ")) 1))"))))
        return xat_p19_builtin_defs(tail(names), caps, al_wrap((i + 1)), cons(form, acc))

# Generate `pb-all` summing all generated builtin-reference probes so every entry is compiled and reachable.
def xat_p19_builtin_sum(n, caps, i, acc):
    if (i >= n):
        return ("(def pb-all () " + caps + " (+ " + string_join(reverse(acc), " ") + "))")
    else:
        return xat_p19_builtin_sum(n, caps, al_wrap((i + 1)), cons(("(pb" + str(i) + ")"), acc))

# Filter out `xa-jit-*` names for the Tier-1 sandbox parity check (since sandboxes can never hold `!jit`).
def xat_p19_drop_jit(names, acc):
    if (names is None):
        return reverse(acc)
    else:
        return xat_p19_drop_jit(tail(names), (acc if ((al_len(head(names)) >= 6) and al_equal(al_sub(head(names), 0, 6), "xa-jit")) else cons(head(names), acc)))

# Verify every compiler builtin and embedded stdlib function is resolvable in AOT, `--jit-aln`, and the Tier-1 sandbox.
# !caps: (!fs !exec)
def xat_p19_builtin_parity(cfg, cli_bin, comp, td):
    dir = cfg.get("dir")
    anal = read_file(xat_path_join(dir, "xa_comp_analysis.aln"))
    emb = read_file(xat_path_join(dir, "xa_stdlib_embed.aln"))
    a = string_find(anal, "(def xa-builtin-info-a", 0)
    z = string_find(anal, "(def xa-builtin-arity-range", 0)
    names = append(xat_p19_collect_names(anal, a, z, None), xat_p19_collect_std(emb, 0, None))
    n = al_len(names)
    sbnames = xat_p19_drop_jit(names, None)
    nsb = al_len(sbnames)
    caps_all = "(!io !fs !net !exec !actors !jit !try !dyn)"
    caps_sb = "(!io !fs !net !exec !actors !try !dyn)"
    lp = xat_path_join(td, "p19_builtins.aln")
    lps = xat_path_join(td, "p19_builtins_sb.aln")
    bp = xat_path_join(td, "p19_builtins_elf")
    src = string_join(append(xat_p19_builtin_defs(names, caps_all, 0, None), [xat_p19_builtin_sum(n, caps_all, 0, None)]), "\n")
    srcs = string_join(append(xat_p19_builtin_defs(sbnames, caps_sb, 0, None), [xat_p19_builtin_sum(nsb, caps_sb, 0, None)]), "\n")
    if ((a < 0) or (z < a) or (n < 150)):
        return ("Phase19 builtin-name scan failed (found " + str(n) + " names)")
    else:
        write_file(lp, src)
        write_file(lps, srcs)
        ce = xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp, "Phase19 builtin parity")
        if (not (ce is None)):
            return ce
        else:
            return xat_first_err([xat_call_ok(bp, "pb-all", str(n), "Phase19 builtin parity AOT"), xat_cmd_call_ok(comp, "--jit-aln", lp, "pb-all", str(n), "Phase19 builtin parity --jit-aln"), xat_expect_ok_exact([cli_bin, "--compiler", comp, "--jit-aln", lps, "--sandbox", "--caps", "io,fs-ro,fs-rw,net,exec,actors,try", "--run", "pb-all", "--max-steps", "100000000"], str(nsb), "Phase19 builtin parity sandbox")])

# Return 29 malformed special-form cases (`if`, `let`, `quote`, `setq`, `lambda`, `while`, `case`, `cond`, `bind`, `defvar`, `match`, dotted args, `return-val`).
def xat_p19_reject_cases():
    return [["p19r_if0", "(def f () (if))\n", None, ["Malformed if"], "Phase19-rej-if0"], ["p19r_if1", "(def f () (if 1))\n", ["-O2"], ["Malformed if"], "Phase19-rej-if1"], ["p19r_if4", "(def f () (if 1 2 3 4))\n", None, ["Malformed if"], "Phase19-rej-if4"], ["p19r_let0", "(def f () (let))\n", None, ["Malformed let"], "Phase19-rej-let0"], ["p19r_letnb", "(def f () (let ((x 1))))\n", None, ["Malformed let"], "Phase19-rej-let-nobody"], ["p19r_letb", "(def f () (let ((x 1 2)) x))\n", None, ["Invalid let binding: (x 1 2)"], "Phase19-rej-let-binding"], ["p19r_letsb", "(def f () (let* ((1 2)) 3))\n", None, ["Invalid let* binding: (1 2)"], "Phase19-rej-let*-binding"], ["p19r_quote0", "(def f () (quote))\n", None, ["quote expects 1 arg"], "Phase19-rej-quote0"], ["p19r_quote2", "(def f () (quote 1 2))\n", ["-O2"], ["quote expects 1 arg"], "Phase19-rej-quote2"], ["p19r_setq0", "(def f () (setq))\n", None, ["Malformed setq"], "Phase19-rej-setq0"], ["p19r_setq12", "(def f () (setq 1 2))\n", None, ["setq target must be symbol: 1"], "Phase19-rej-setq-target"], ["p19r_setq3", "(def f () (setq x 1 2))\n", None, ["Malformed setq"], "Phase19-rej-setq3"], ["p19r_lam", "(def f () (lambda (x)))\n", None, ["lambda requires params and body"], "Phase19-rej-lambda-nobody"], ["p19r_lamp", "(def f () (lambda x 1))\n", None, ["Malformed argument list"], "Phase19-rej-lambda-params"], ["p19r_while", "(def f () (while))\n", None, ["Malformed while"], "Phase19-rej-while"], ["p19r_case0", "(def f () (case))\n", None, ["case requires a key expression"], "Phase19-rej-case0"], ["p19r_casee2", "(def f (x) (case x (1 2) (else 3) (else 4)))\n", None, ["Duplicate else clause in case"], "Phase19-rej-case-else-else"], ["p19r_caset", "(def f (x) (case x (t 3) (else 4)))\n", ["-O2"], ["Duplicate else clause in case"], "Phase19-rej-case-t-else"], ["p19r_casecl", "(def f (x) (case x (1 2) 3))\n", None, ["Malformed case clauses"], "Phase19-rej-case-clause"], ["p19r_cond0", "(def f () (cond ()))\n", None, ["Empty cond clause"], "Phase19-rej-cond-empty"], ["p19r_condc", "(def f () (cond (1 2) 3))\n", None, ["Malformed cond clauses"], "Phase19-rej-cond-clause"], ["p19r_bind", "(def f () (bind (a b) (values 1 2)))\n", None, ["mv-let requires vars, producer, and body"], "Phase19-rej-bind-nobody"], ["p19r_defvar", "(defvar x)\n(def f () 1)\n", None, ["defvar requires name and value"], "Phase19-rej-defvar"], ["p19r_match", "(def f () (match))\n", None, ["match requires a scrutinee expression"], "Phase19-rej-match"], ["p19r_matchc", "(def f () (match 1 3))\n", None, ["Malformed match clauses"], "Phase19-rej-match-clause"], ["p19r_dot", "(def f () (if 1 2 . 3))\n", None, ["Malformed if: improper argument list"], "Phase19-rej-improper-args"], ["p19r_vecdot", "(def f () (__xa_vec_lit 1 . 2))\n", None, ["Malformed vector literal"], "Phase19-rej-veclit-improper"], ["p19r_qvecdot", "(def f () '(__xa_vec_lit . 1))\n", None, ["Malformed vector literal"], "Phase19-rej-qveclit-improper"], ["p19r_retv", "(def f () (return-val 1 2))\n", None, ["return-val expects at most 1 arg"], "Phase19-rej-return-val"]]

# Return one of 3 malformed special-form fixtures for `--jit-aln` rejection checks.
def xat_p19_jit_reject_src(n):
    if al_equal(n, 1):
        return "(def p19-bad-if () (if))\n"
    elif al_equal(n, 2):
        return "(def p19-bad-quote () (quote 1 2))\n"
    else:
        return "(def p19-bad-setq () (setq 1 2))\n"

# Verify `--eval-fast` supports quoted/unquoted vectors, `pvec`, dynamic `f64`, and rejects malformed forms.
# !caps: (!fs !exec)
def xat_p19_evalfast(cli_bin, comp, td):
    ddir = xat_path_join(td, "p19_daemon")
    _mk = sys_mkdir(ddir)
    e_start = xat_expect_ok_tokens([cli_bin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "Phase19 daemon-start")
    if (not (e_start is None)):
        return e_start
    else:
        e_body = xat_first_err([xat_expect_ok_tokens([cli_bin, "--eval-fast", "(def f () (quote #(1 (2 3))))", "--run", "f", "--daemon-dir", ddir, "--json"], ["\"ok\":true", "#(1 (2 3))"], "Phase19 --eval-fast quoted vector literal"), xat_expect_ok_tokens([cli_bin, "--eval-fast", "(def f () (list #(1 2) (vec-len #(1 2 3))))", "--run", "f", "--daemon-dir", ddir, "--json"], ["\"ok\":true", "(#(1 2) 3)"], "Phase19 --eval-fast unquoted vector literal"), xat_expect_ok_tokens([cli_bin, "--eval-fast", "(def f () (pvec-len (pvec-push (pvec-empty) 1)))", "--run", "f", "--daemon-dir", ddir, "--json"], ["\"ok\":true", "\"result\":\"1\""], "Phase19 --eval-fast pvec"), xat_expect_ok_tokens([cli_bin, "--eval-fast", "(def id (x) x) (def f () (let ((a (id (f64 \"1.5\")))) (+ a a)))", "--run", "f", "--daemon-dir", ddir, "--json"], ["\"ok\":true", "\"result\":\"3.0\""], "Phase19 --eval-fast dynamic f64"), xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def f () (if))", "--run", "f", "--daemon-dir", ddir, "--json"], ["\"ok\":false", "Malformed if"], "Phase19 --eval-fast malformed if"), xat_expect_fail_stdout_tokens([cli_bin, "--eval-fast", "(def f (x) (case x (1 2) (else 3) (else 4)))", "--run", "f", "--args", "(1)", "--daemon-dir", ddir, "--json"], ["\"ok\":false", "Duplicate else clause in case"], "Phase19 --eval-fast duplicate else")])
        e_stop = xat_expect_ok_tokens([cli_bin, "--daemon-stop", "--daemon-dir", ddir, "--json"], ["\"ok\":true"], "Phase19 daemon-stop")
        if (not (e_body is None)):
            return e_body
        else:
            return e_stop

# Phase 19: run runtime/compiler parity checks across AOT -O1/-O2/GC64K, `--jit-aln`, sandbox, builtin tables, 29 malformed forms, and `--eval-fast`.
# !caps: (!io !fs !exec)
def xat_run_phase19(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    lp = xat_path_join(td, "p19_a.aln")
    sbp = xat_path_join(td, "p19_b.aln")
    bp1 = xat_path_join(td, "p19_a_o1")
    bp2 = xat_path_join(td, "p19_a_o2")
    jp1 = xat_path_join(td, "p19_jitrej1.aln")
    jp2 = xat_path_join(td, "p19_jitrej2.aln")
    jp3 = xat_path_join(td, "p19_jitrej3.aln")
    write_file(lp, xat_p19_src())
    write_file(sbp, xat_p19_sb_src())
    write_file(jp1, xat_p19_jit_reject_src(1))
    write_file(jp2, xat_p19_jit_reject_src(2))
    write_file(jp3, xat_p19_jit_reject_src(3))
    ce = xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase19 -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase19 -O2")])
    if (not (ce is None)):
        return ce
    else:
        e = xat_first_err([xat_p19_run_calls(comp, bp1, bp2, lp, xat_p19_calls()), xat_cmd_call_ok(comp, "--jit-aln", sbp, "p19-sb", xat_p19_exp_sb(), "Phase19 sandbox (vector literal/pvec/f64/tail apply/malformed forms)"), xat_expect_ok_exact([comp, "--gc-size", "65536", "--jit-aln", sbp, "--call", "p19-sb"], xat_p19_exp_sb(), "Phase19 sandbox GC64K"), xat_p19_builtin_parity(cfg, cli_bin, comp, td), xat_expect_fail_tokens([comp, "--jit-aln", jp1, "--call", "p19-bad-if"], ["Malformed if"], "Phase19 JIT rej if"), xat_expect_fail_tokens([comp, "--jit-aln", jp2, "--call", "p19-bad-quote"], ["quote expects 1 arg"], "Phase19 JIT rej quote"), xat_expect_fail_tokens([comp, "--jit-aln", jp3, "--call", "p19-bad-setq"], ["setq target must be symbol: 1"], "Phase19 JIT rej setq"), xat_check_cli_rejects_loop(cli_bin, comp, td, xat_p19_reject_cases()), xat_p19_evalfast(cli_bin, comp, td)])
        if (not (e is None)):
            return e
        else:
            print(("  [PASS] Phase 19 (" + str(xat_ms_since(t0)) + " ms): " + "quoted/unquoted/1500-element vector literals(AOT/JIT/sandbox/--eval-fast)+pvec in JIT/sandbox+" + "builtin-table availability parity(AOT/JIT/sandbox)+dynamic f64 arithmetic == typed(NaN/inf/-0)+" + "tail-position apply(1M iterations)+f32-vec f64 accumulation(len 0..300)+raw-i64 struct errors+" + "malformed special forms(AOT/JIT/sandbox/--eval-fast) OK"))
            return None

# Generate space-separated `a1 a2 ...` parameter names for the 200-arg TLS error-buffer test.
def xat_p20_params(i, n, acc):
    if (i >= n):
        return string_join(reverse(acc), " ")
    else:
        return xat_p20_params(al_wrap((i + 1)), n, cons(("a" + str(i)), acc))

# Return the Phase 20 adversarial-review fixture (chained boxed-f64 comparisons, NaN, `xa-try` stack overflow, `/proc` UUID read, 4-actor error race, 200-arg TLS).
def xat_p20_src():
    return string_join([("(def p20-big200 ((a0 i64) " + xat_p20_params(1, 200, None) + ") -> i64 a0)"), ("(def p20-tls200-one () !try (xa-try (lambda () (p20-big200 (p20-id \"bad\") " + xat_p19_nums(1, 200, None) + "))))"), "(def p20-tls200-loop (n ok) !try (if (= n 0) ok (let ((r (p20-tls200-one))) (p20-tls200-loop (- n 1) (if (and (equal (vec-ref r 0) 'err) (equal (vec-ref r 1) \"Type error: expected i64, got string\\n\")) (+ ok 1) ok)))))", "(def p20-tls200 () !try (p20-tls200-loop 2000 0))", "(def p20-id (x) x)", "(def p20-v5 (a b) (if (< a b) 1 (if (> a b) 2 (if (= a b) 3 4))))", "(def p20-v3 (a b) (if (= a b) 'eq (if (< a b) 'lt (if (> a b) 'gt 'x))))", "(def p20-v2 (a b) (if (> a b) 'gt 'no))", "(def p20-v4 (a b) (let ((c a) (d b)) (if (< c d) 1 (if (> c d) 2 (if (= c d) 3 4)))))", "(def p20-v6 (a b) (let ((s (+ a b)) (d (- a b))) (if (< s a) 'lt (if (> s b) (if (= d a) 'eq 'gt) 'x))))", "(def p20-v7 (a b) (let ((c (p20-id a)) (d (p20-id b)) (e (* a b))) (if (> c d) (if (< e c) 'lt (if (> e c) (if (= e d) 'eq 'gt2) 'x)) 'no)))", "(def p20-chain ()", "  (let ((x (f64 3)) (y (f64 2)))", "    (list (p20-v5 (p20-id x) (p20-id y)) (p20-v3 (p20-id x) (p20-id y)) (p20-v2 (p20-id x) (p20-id y)) (p20-v4 (p20-id x) (p20-id y))", "          (p20-v5 (p20-id y) (p20-id y)) (p20-v5 (p20-id y) (p20-id x)) (p20-v3 (p20-id y) (p20-id y)) (p20-v3 (p20-id y) (p20-id x))", "          (p20-v6 (p20-id x) (p20-id y)) (p20-v7 (p20-id x) (p20-id y)))))", "(def p20-nan () (let ((n (f64 \"nan\")) (x (f64 1))) (list (p20-v5 (p20-id n) (p20-id x)) (p20-v3 (p20-id x) (p20-id n)))))", "(def p20-so (n) (+ 1 (p20-so (+ n 1))))", "(def p20-so-try () !try (xa-try (lambda () (p20-so 0))))", "(def p20-so-sb () !jit (xa-jit-sandbox '((def e (n) (+ 1 (e (+ n 1))))) \"e\" (list 0) \"none\" 10000000 100000000))", "(def p20-uuid-len () !fs-ro (string-length (read-file \"/proc/sys/kernel/random/uuid\")))", "(def p20-ar1 (a) a)", "(def p20-ar2 (a b) a)", "(def p20-case (kind)", "  (if (= kind 0) (vec-ref (p20-id 5) 6)", "    (if (= kind 1) (vec-ref (p20-id \"str\") 6)", "      (if (= kind 2) (funcall (p20-id p20-ar1) 1 2 3) (funcall (p20-id p20-ar2) 1)))))", "(def p20-try (kind) !try (xa-try (lambda () (p20-case kind))))", "(def p20-has (m s) (>= (string-find m s 0) 0))", "(def p20-ok (kind r)", "  (if (not (equal (vec-ref r 0) 'err)) nil", "    (let ((m (vec-ref r 1)))", "      (if (= kind 0) (equal m \"vec-ref expects vec, got integer\\n\")", "        (if (= kind 1) (equal m \"vec-ref expects vec, got string\\n\")", "          (if (= kind 2) (and (p20-has m \"Arity mismatch: \") (p20-has m \"expects 1 argument, got 3\\n\"))", "            (and (p20-has m \"Arity mismatch: \") (p20-has m \"expects 2 arguments, got 1\\n\"))))))))", "(def p20-loop (kind n bad) !try", "  (if (= n 0) bad (p20-loop kind (- n 1) (if (p20-ok kind (p20-try kind)) bad (+ bad 1)))))", "(def p20-worker (par kind) (!actors !try) (send par (p20-loop kind 20000 0)))", "(def p20-collect (n acc) !actors (if (= n 0) acc (p20-collect (- n 1) (+ acc (recv)))))", "(def p20-race () (!actors !try)", "  (let ((me (self)))", "    (progn", "      (spawn p20-worker (list me 0))", "      (spawn p20-worker (list me 1))", "      (spawn p20-worker (list me 2))", "      (spawn p20-worker (list me 3))", "      (p20-collect 4 0))))"], "\n")

# Return the 6 `(entry-fn expected-output)` pairs for Phase 20 cross-tier verification.
def xat_p20_calls():
    return [["p20-chain", "(2 gt gt 2 3 1 eq lt gt gt2)"], ["p20-nan", "(4 x)"], ["p20-so-try", "#(err \"Stack overflow\\n\")"], ["p20-uuid-len", "37"], ["p20-race", "0"], ["p20-tls200", "2000"]]

# Return sandbox tests verifying `read-file`, `write-file`, and `mmap-file` on a FIFO fail cleanly instead of hanging.
def xat_p20_fifo_src(path):
    return string_join([("(def p20f-rd () !jit (xa-jit-sandbox '((def e (p) !fs-ro (read-file p))) \"e\" (list \"" + path + "\") \"fs-ro\" 10000000 1000000))"), ("(def p20f-wr () !jit (xa-jit-sandbox '((def e (p) !fs-rw (write-file p \"x\"))) \"e\" (list \"" + path + "\") \"fs-rw\" 10000000 1000000))"), ("(def p20f-mm () !jit (xa-jit-sandbox '((def e (p) !fs-ro (mmap-file p))) \"e\" (list \"" + path + "\") \"fs-ro\" 10000000 1000000))")], "\n")

# Phase 20: verify boxed-f64 register contracts, 4-actor per-thread error buffers, sandbox FIFO opens, procfs reads, and `--gc-size` mmap failure handling.
# !caps: (!io !fs !exec)
def xat_run_phase20(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    lp = xat_path_join(td, "p20_a.aln")
    bp1 = xat_path_join(td, "p20_a_o1")
    bp2 = xat_path_join(td, "p20_a_o2")
    fifo = xat_path_join(td, "p20_fifo")
    flp = xat_path_join(td, "p20_fifo.aln")
    _w = write_file(lp, xat_p20_src())
    _f = write_file(flp, xat_p20_fifo_src(fifo))
    mk = sys_exec(["/usr/bin/mkfifo", fifo], "")
    ce = xat_first_err([xat_compile_elf(comp, "xa-compile-to-elf-packed", lp, bp1, "Phase20 -O1"), xat_compile_elf(comp, "xa-compile-to-elf-o2", lp, bp2, "Phase20 -O2")])
    if (not (ce is None)):
        return ce
    else:
        e = xat_first_err([xat_p19_run_calls(comp, bp1, bp2, lp, xat_p20_calls()), xat_cmd_call_ok(comp, "--jit-aln", lp, "p20-so-sb", "#(err \"Sandbox stack limit exceeded\")", "Phase20 sandbox stack message unchanged"), xat_expect_ok_exact(["/usr/bin/timeout", "30", comp, "--jit-aln", flp, "--call", "p20f-rd"], "#(err \"File I/O error\\n\")", "Phase20 sandbox read-file FIFO"), xat_expect_ok_exact(["/usr/bin/timeout", "30", comp, "--jit-aln", flp, "--call", "p20f-wr"], "#(err \"File I/O error\\n\")", "Phase20 sandbox write-file FIFO"), xat_expect_ok_tokens(["/usr/bin/timeout", "30", comp, "--jit-aln", flp, "--call", "p20f-mm"], ["err"], "Phase20 sandbox mmap-file FIFO"), xat_expect_fail_tokens([bp1, "--gc-size", "17179869184", "--call", "p20-chain"], ["invalid value"], "Phase20 --gc-size above maximum"), xat_expect_fail_tokens(["/bin/sh", "-c", "ulimit -v 2000000; exec \"$0\" \"$@\"", bp1, "--gc-size", "3000000000", "--call", "p20-chain"], ["cannot map the GC heap"], "Phase20 --gc-size mmap failure is a clean error")])
        if (not (e is None)):
            return e
        else:
            print(("  [PASS] Phase 20 (" + str(xat_ms_since(t0)) + " ms): " + "boxed-f64 chained compare/arith register contract(-O1/-O2/GC64K/JIT)+4-actor error-message race+" + "sandbox FIFO open(read/write/mmap)+procfs read-file+--gc-size mmap failure+xa-try stack overflow label OK"))
            return None

# Return the Phase 21 canonical `map-keys` fixture (mixed/nested/map/NaN/fn keys, 200k-deep lists, 20k-deep maps, 100k sort, slice/f64 perf, sandbox fuel/mem).
def xat_p21_src():
    return string_join(["(def p21-strs () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3)))", "(def p21-mixed () (map-keys (map 5 1 'x 3 'a 1 (list 1 2) 4 (list 1 1) 2 (vec 1) 5 (vec) 5 (map) 6 99999999999999999999999 7 -3 8 \"z\" 0 \"\" 1 \"Z\" 2 nil 9 t 10 (f64 \"1.5\") 11 (f64 \"-2.5\") 12 (put (map) 1 2) 4 (slice \"abc\" 0 2) 5 -99999999999999999999999 6 2 7)))", "(def p21-nested () (map-keys (map (list 1 2 3) 1 (list 1 2) 2 (list 0 9) 3 (vec 1 2) 4 (vec 1 1) 5 (vec 0 0 0) 6 (list 1 (list 2)) 7 (list 1 (list 1)) 8)))", "(def p21-desc (ks) (if (null ks) nil (cons (cons (map-keys (car ks)) (get (car ks) (car (map-keys (car ks))))) (p21-desc (cdr ks)))))", "(def p21-mapkeys () (p21-desc (map-keys (map (put (map) \"a\" 2) 'x (put (map) \"a\" 1) 'y (put (map) \"b\" 0) 'z (put (put (map) \"a\" 0) \"b\" 0) 'w))))", "(def p21-merge () (map-keys (map-merge (map \"b\" 1 \"a\" 2) (map \"d\" 3 \"c\" 4 \"a\" 5))))", "(def p21-pairs () (let ((m (map-from-pairs (list (cons \"q\" 1) (cons \"p\" 2) (cons \"q\" 3))))) (list (map-keys m) (get m \"q\"))))", "(def p21-med-build (i n m) (if (>= i n) m (p21-med-build (+ i 1) n (put m (- (* i 7919) 400000000) i))))", "(def p21-sorted-p (ks) (if (null (cdr ks)) t (if (< (car ks) (car (cdr ks))) (p21-sorted-p (cdr ks)) nil)))", "(def p21-med () (let ((ks (map-keys (p21-med-build 0 20000 (map))))) (list (len ks) (p21-sorted-p ks))))", "(def p21-big () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-med-build 0 100000 (map))))) (list (len ks) (p21-sorted-p ks) (< (- (sys-time-ns) t0) 20000000000)))))", "(def p21-sb () !jit (xa-jit-sandbox '((def e () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3 10 4 -7 5 'q 6)))) \"e\" nil \"none\" 10000000 1000000))", "(def p21-sb-body (n) (list (list 'def 'bld '(i n m) '(if (>= i n) m (bld (+ i 1) n (put m i i)))) (list 'def 'e '() n)))", "(def p21-fuel-len () !jit (xa-jit-sandbox (p21-sb-body '(len (bld 0 300 (map)))) \"e\" nil \"none\" 100000000 1000))", "(def p21-fuel-keys () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 1000))", "(def p21-mem-len () !jit (xa-jit-sandbox (p21-sb-body '(len (bld 0 300 (map)))) \"e\" nil \"none\" 150000 10000000))", "(def p21-mem-keys () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 150000 10000000))", "(def p21-sb-shadow () !jit (xa-jit-sandbox '((def reverse (l) nil) (def get (m k) 0) (def e () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3)))) \"e\" nil \"none\" 10000000 1000000))", "(def p21-fuel-sort () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 4000))", "(def p21-fuel-sort-ok () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 20000))", "(def p21-fuel-str-bypass () !jit (xa-jit-sandbox '((def rep (s n) (if (<= n 0) s (rep (cat s s) (- n 1)))) (def fm (i p m) (if (<= i 0) m (fm (- i 1) p (put m (cat p (str i)) i)))) (def e () (len (map-keys (fm 500 (rep \"aaaa\" 12) (map)))))) \"e\" nil \"none\" 100000000 500000))", "(def p21-mkbase (n acc) (if (<= n 0) acc (p21-mkbase (- n 1) (cat acc (str (* n n))))))", "(def p21-slices (i n base m) (if (>= i n) m (p21-slices (+ i 1) n base (put m (slice base i (+ i 50000)) i))))", "(def p21-str-lt (a b i) (if (>= i (len a)) (< i (len b)) (if (>= i (len b)) nil (if (< (char-code-at a i) (char-code-at b i)) t (if (> (char-code-at a i) (char-code-at b i)) nil (p21-str-lt a b (+ i 1)))))))", "(def p21-slices-sorted (ks) (if (null (cdr ks)) t (if (p21-str-lt (str (car (cdr ks))) (str (car ks)) 0) nil (p21-slices-sorted (cdr ks)))))", "(def p21-slice-perf () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-slices 0 150 (p21-mkbase 9000 \"\") (map))))) (list (len ks) (p21-slices-sorted ks) (< (- (sys-time-ns) t0) 10000000000)))))", "(def p21-f64-build (i n m) (if (>= i n) m (p21-f64-build (+ i 1) n (put m (f64 (str (- (* i 7919) 4000000))) i))))", "(def p21-f64-sorted (ks) (if (null (cdr ks)) t (if (< (car ks) (car (cdr ks))) (p21-f64-sorted (cdr ks)) nil)))", "(def p21-f64-perf () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-f64-build 0 20000 (map))))) (list (len ks) (p21-f64-sorted ks) (< (- (sys-time-ns) t0) 10000000000)))))", "(def p21-nan () (map-keys (map (f64 \"nan\") 1 (f64 \"nan\") 2 (f64 \"nan\") 3 (f64 \"1\") 4)))", "(def p21-fns () (let ((ks (map-keys (map (lambda (x) x) 1 (lambda (x) x) 2 (lambda (x) x) 3 5 4)))) (list (len ks) (car ks))))", "(def p21-nest (n x) (if (<= n 0) x (p21-nest (- n 1) (list x))))", "(def p21-nestm (n x) (if (<= n 0) x (p21-nestm (- n 1) (put (map) x 1))))", "(def p21-cnt (x n) (if (pairp x) (p21-cnt (car x) (+ n 1)) (list n x)))", "(def p21-deep-eq () (let ((ks (map-keys (map (p21-nest 300 2) 1 (p21-nest 300 1) 2 (p21-nest 300 3) 3 (p21-nest 300 0) 4)))) (list (p21-cnt (nth 0 ks) 0) (p21-cnt (nth 1 ks) 0) (p21-cnt (nth 2 ks) 0) (p21-cnt (nth 3 ks) 0))))", "(def p21-deep-list () (let ((ks (map-keys (map (cons 2 (p21-nest 200000 0)) 1 (cons 1 (p21-nest 200000 0)) 2 (p21-nest 200000 0) 3 7 4 \"s\" 5)))) (list (len ks) (car (nth 2 ks)) (car (nth 3 ks)) (pairp (car (nth 4 ks))))))", "(def p21-deep-map () (len (map-keys (map (p21-nestm 20000 2) 1 (p21-nestm 3 1) 2 (p21-nestm 4 7) 3 (put (map) \"a\" 2) 4))))"], "\n")

# Return the 14 `(entry-fn expected-output)` pairs for Phase 21 canonical `map-keys` verification.
def xat_p21_calls():
    return [["p21-strs", "(\"a\" \"b\" \"c\")"], ["p21-mixed", "(-99999999999999999999999 -3 2 5 99999999999999999999999 -2.5 1.5 \"\" \"Z\" \"z\" a t x nil (1 1) (1 2) #() #(1) #<map:0> #<map:1> \"ab\")"], ["p21-nested", "((0 9) (1 2) (1 2 3) (1 (1)) (1 (2)) #(1 1) #(1 2) #(0 0 0))"], ["p21-mapkeys", "(((\"a\") . 1) ((\"a\") . 2) ((\"b\") . 0) ((\"a\" \"b\") . 0))"], ["p21-merge", "(\"a\" \"b\" \"c\" \"d\")"], ["p21-pairs", "((\"p\" \"q\") 3)"], ["p21-med", "(20000 t)"], ["p21-nan", "(1.0 nan nan nan)"], ["p21-fns", "(4 5)"], ["p21-deep-eq", "((300 0) (300 1) (300 2) (300 3))"], ["p21-deep-list", "(5 1 2 t)"], ["p21-deep-map", "4"], ["p21-slice-perf", "(150 t t)"], ["p21-f64-perf", "(20000 t t)"]]

# User definitions of builtins the embedded stdlib calls (reverse, get, cons, len, str, cat, <, +, ...) must not hijack
# the stdlib: map-keys' sort, format-sexp, parse-lisp, format-program and pvec all keep working.
def xat_p21_shadow_src():
    return string_join(["(def reverse (l) nil)", "(def get (m k) 0)", "(def cons (a b) 0)", "(def len (x) 0)", "(def str (x) \"x\")", "(def cat (a b) \"x\")", "(def car (x) 0)", "(def cdr (x) 0)", "(def null (x) nil)", "(def < (a b) nil)", "(def + (a b) 0)", "(def string-append (a b) \"x\")", "(def substring (a b c) \"x\")", "(def string-length (x) 0)", "(def nth (a b) 0)", "(def sub (a b c) \"x\")", "(def at (a b) 0)", "(def string-ref (a b) 0)", "(def char-code-at (a b) 0)", "(def append (a b) nil)", "(def cadr (a) 0)", "(def length (a) 0)", "(def string-find (a b c) 0)", "(def vec (x) 0)", "(def apply (f xs) 0)", "(def p21s-keys () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3 10 4 -7 5 'q 6)))", "(def p21s-fmt () (list (format-sexp (quote (a (b 1) \"s\\n\" #(1 2)))) (parse-lisp \"(a (b 1) \\\"s\\\" #(1 2))\") (format-program (quote ((def f (x) (+ x 1))))) (pvec-ref (pvec-push (pvec-empty) 5) 0)))"], "\n")

# Return expected outputs verifying `map-keys`, `format-sexp`, `parse-lisp`, `format-program`, and `pvec` survive user shadowing of 25 core builtins.
def xat_p21_shadow_calls():
    return [["p21s-keys", "(-7 10 \"a\" \"b\" \"c\" q)"], ["p21s-fmt", "(\"(a (b 1) \\\"s\\\\n\\\" #(1 2))\" ((a (b 1) \"s\" #(1 2))) \"(def f (x) (+ x 1))\\n\" 5)"]]

# Every call must give the same exact result in separate processes (the per-process hash seed differs between them).
# !caps: !exec
def xat_p21_repeat(bin, fns, n):
    if ((fns is None) or (n <= 0)):
        return None
    else:
        c = head(fns)
        e = xat_first_err([xat_call_ok(bin, head(c), head(tail(c)), ("P21 repeat " + head(c) + " #" + str(n)))])
        if (not (e is None)):
            return e
        elif (tail(fns) is None):
            return xat_p21_repeat(bin, xat_p21_calls(), al_wrap((n - 1)))
        else:
            return xat_p21_repeat(bin, tail(fns), n)

# Run a list of `(entry-fn expected-output)` checks through the reference `alien-eval` interpreter.
# !caps: !exec
def xat_p21_eval_calls(eval_bin, lp, calls):
    if (calls is None):
        return None
    else:
        e = xat_cmd_call_ok(eval_bin, "--eval-file", lp, head(head(calls)), head(tail(head(calls))), ("P21 evaluator " + head(head(calls))))
        if (not (e is None)):
            return e
        else:
            return xat_p21_eval_calls(eval_bin, lp, tail(calls))

# Trace one execution under `strace -e trace=getrandom` and capture its 8-byte HashDoS seed bytes.
# !caps: !exec
def xat_p21_seed_of(bin):
    res = sys_exec(["/usr/bin/strace", "-f", "-e", "trace=getrandom", bin, "--call", "p21-strs"], "")
    err = nth(2, res)
    p = string_find(err, "getrandom(\"", 0)
    q = (-1 if (p < 0) else string_find(err, ", 8, 0)", p))
    if ((p < 0) or (q < 0)):
        return ""
    else:
        return al_sub(err, p, q)

# The raw HAMT order is no longer observable, so the seed is checked at the syscall level (only when strace can trace).
# !caps: (!fs-ro !exec)
def xat_p21_seed_check(bin):
    if (not al_truthy(xat_stat_exists("/usr/bin/strace"))):
        return None
    else:
        s1 = xat_p21_seed_of(bin)
        s2 = xat_p21_seed_of(bin)
        s3 = xat_p21_seed_of(bin)
        if (al_equal(s1, "") or al_equal(s2, "") or al_equal(s3, "")):
            return None
        elif (al_equal(s1, s2) and al_equal(s2, s3)):
            return "Phase21 HashDoS seed: three runs drew the identical getrandom seed (seed no longer random per process)"
        else:
            return None

# Return the Phase 21 `->>` threading, `let*` closure capture, `cond` keyword shadowing, hygiene, and BCE shadowing fixture.
def xat_p21_thread_src():
    return string_join(["(module p21m (export run)", "  (def inc1 (x) (+ x 1))", "  (def run (x) (->> x inc1 (* 2))))", "(import p21m)", "(def p21t-sub (a b) (- a b))", "(def p21t-basic ()", "  (list (->> 42)", "        (->> 5 (p21t-sub 20) p21m/run)", "        (->> (->> 1 (+ 2)) (* 10) ((lambda (a b) (+ a b)) 7))))", "(def p21t-tco-loop (n acc)", "  (if (fx<= n 0) acc (->> acc (fx+ 1) (p21t-tco-loop (fx- n 1)))))", "(def p21t-tco () (p21t-tco-loop 50000 0))", "(def p21t-letstar-clo ()", "  (let* ((x 10) (f (lambda () x)) (x 99))", "    (list (funcall f) x)))", "(def p21t-cond-fix (x)", "  (fx+ 1 (cond ((fx= x 0) 10) ((fx= x 1) 20) (t 30))))", "(def p21t-cond-all ()", "  (list (p21t-cond-fix 0) (p21t-cond-fix 1) (p21t-cond-fix 9)))", "(def p21t-hyg-fn (__th_1) (->> 1 (+ __th_1)))", "(def p21t-hygiene ()", "  (list (p21t-hyg-fn 100)", "        (let ((__th_2 100)) (->> 1 (+ (->> 2 (+ __th_2)))))))", "(def p21t-cond-kw ()", "  (list (cond (nil 1) (else 2))", "        (cond (nil 1) (otherwise 3))", "        (let ((else nil)) (cond (else 1) (t 2)))", "        (let ((t nil)) (cond (t 1) (else 2)))))", "(def p21t-bce-shadow () !try", "  (let* ((v #(10 20 30))", "         (i 0)", "         (ok0 (if (and (fx>= i 0) (fx< i (vec-len v))) (vec-ref v i) -1))", "         (i 99)", "         (r1 (xa-try (lambda () (vec-ref v i)))))", "    (list ok0 (eq (at r1 0) 'err))))"], "\n")

# Return the 7 `(entry-fn expected-output)` pairs for Phase 21 `->>` / `cond` / hygiene verification.
def xat_p21_thread_calls():
    return [["p21t-basic", "(42 32 37)"], ["p21t-tco", "50000"], ["p21t-letstar-clo", "(10 99)"], ["p21t-cond-all", "(11 21 31)"], ["p21t-hygiene", "(101 103)"], ["p21t-cond-kw", "(2 3 2 2)"], ["p21t-bce-shadow", "(10 t)"]]

# Compile and verify `->>` threading across -O1/-O2/GC64K/JIT/evaluator plus 6 invalid `->>` step compile rejections.
# !caps: (!fs !net !exec)
def xat_p21_thread_run(dm, comp, eval_bin, td):
    lp = xat_path_join(td, "p21_th.aln")
    bp1 = xat_path_join(td, "p21_th_o1")
    bp2 = xat_path_join(td, "p21_th_o2")
    bad1 = xat_path_join(td, "p21_th_bad1.aln")
    bad2 = xat_path_join(td, "p21_th_bad2.aln")
    bad3 = xat_path_join(td, "p21_th_bad3.aln")
    bad4 = xat_path_join(td, "p21_th_bad4.aln")
    bad5 = xat_path_join(td, "p21_th_bad5.aln")
    bad6 = xat_path_join(td, "p21_th_bad6.aln")
    bad_out = xat_path_join(td, "p21_th_bad_out")
    _w = write_file(lp, xat_p21_thread_src())
    _w1 = write_file(bad1, "(def f () (->>))\n")
    _w2 = write_file(bad2, "(def f () (->> 1 (let ((x 2)) x)))\n")
    _w3 = write_file(bad3, "(def f () (->> 1 42))\n")
    _w4 = write_file(bad4, "(module mp (export pub) (def priv (x) x) (def pub (x) (priv x)))\n(def f (x) (->> x mp/priv))\n")
    _w5 = write_file(bad5, "(def f () (->> 1 (nil 2)))\n")
    _w6 = write_file(bad6, "(def f () (->> 1 (42 2)))\n")
    ce = xat_first_err([xat_dm_compile_elf(dm, comp, lp, bp1, None, "Phase21 thread -O1"), xat_dm_compile_elf(dm, comp, lp, bp2, True, "Phase21 thread -O2")])
    if (not (ce is None)):
        return ce
    else:
        return xat_first_err([xat_p19_run_calls(comp, bp1, bp2, lp, xat_p21_thread_calls()), (None if al_equal(eval_bin, "") else xat_p21_eval_calls(eval_bin, lp, xat_p21_thread_calls())), xat_dm_expect_fail_tokens(dm, comp, bad1, bad_out, None, ["->>"], "Phase21 reject empty ->>"), xat_dm_expect_fail_tokens(dm, comp, bad2, bad_out, None, ["Invalid ->> step"], "Phase21 reject special-form ->> step"), xat_dm_expect_fail_tokens(dm, comp, bad3, bad_out, None, ["Invalid ->> step"], "Phase21 reject numeric ->> step"), xat_dm_expect_fail_tokens(dm, comp, bad4, bad_out, None, ["Module error"], "Phase21 reject private module call in ->>"), xat_dm_expect_fail_tokens(dm, comp, bad5, bad_out, None, ["Invalid ->> step"], "Phase21 reject (nil ...) ->> step"), xat_dm_expect_fail_tokens(dm, comp, bad6, bad_out, None, ["Invalid ->> step"], "Phase21 reject (42 ...) ->> step")])

# Compile and run the 25-builtin stdlib-shadowing immunity suite across -O1, -O2, GC64K, and JIT.
# !caps: (!fs !net !exec)
def xat_p21_shadow_run(dm, comp, td):
    lp = xat_path_join(td, "p21_s.aln")
    bp1 = xat_path_join(td, "p21_s_o1")
    bp2 = xat_path_join(td, "p21_s_o2")
    _w = write_file(lp, xat_p21_shadow_src())
    ce = xat_first_err([xat_dm_compile_elf(dm, comp, lp, bp1, None, "Phase21 shadow -O1"), xat_dm_compile_elf(dm, comp, lp, bp2, True, "Phase21 shadow -O2")])
    if (not (ce is None)):
        return ce
    else:
        return xat_p19_run_calls(comp, bp1, bp2, lp, xat_p21_shadow_calls())

# Verify CLI `--fmt` / `--fmt-check` / `--fmt-in-place` / `--json`, flag conflicts, symlink/device/arg-injection guards, and mode preservation.
# !caps: (!fs !exec)
def xat_p21_fmt_cli_run(cli_bin, td):
    if ((cli_bin is None) or al_equal(cli_bin, "")):
        return None
    else:
        fp = xat_path_join(td, "p21_fmt.aln")
        sec_sh = string_join(["set -eu", "cli=$(readlink -f -- \"$1\"); cd \"$2\"", "mkdir -m 700 fmt-sec; cd fmt-sec", "printf '(def broken (\\n' > ./--self-test", "if \"$cli\" --fmt-check --file --self-test > out 2>&1; then echo 'arg-inj-false-pass'; exit 1; fi", "printf '(def f (x)\\n  (let ((a x))\\n    (let ((b a))\\n      b)))\\n' > target.aln", "chmod 600 target.aln", "ln -s target.aln link.aln", "if \"$cli\" --fmt-in-place --file link.aln > out 2>&1; then echo 'symlink-not-rejected'; exit 1; fi", "grep -q 'let ((a x))' target.aln", "if \"$cli\" --fmt-check --file /dev/stdin < target.aln > stdin.out 2>&1; then echo 'stdin-diff-missed'; exit 1; fi", "grep -Fq '[DIFF] /dev/stdin' stdin.out || { echo \"bad-stdin-label:$(cat stdin.out)\"; exit 1; }", "\"$cli\" --fmt-in-place --file target.aln > /dev/null", "grep -q 'let\\*' target.aln", "mode=$(stat -c %a target.aln); [ \"$mode\" = 600 ] || { echo \"mode-clobbered:$mode\"; exit 1; }", "mkdir -m 700 asm-dir; printf 'sentinel\\n' > asm-dir/xa_compiler_all.aln", "if \"$cli\" --assemble asm-dir --fmt --file target.aln > out 2>&1; then echo 'asm-fmt-not-rejected'; exit 1; fi", "if \"$cli\" --assemble asm-dir --fmt --lean --file target.aln > out 2>&1; then echo 'asm-fmt-lean-not-rejected'; exit 1; fi", "[ \"$(cat asm-dir/xa_compiler_all.aln)\" = sentinel ] || { echo 'assemble-mutated-before-pre-err'; exit 1; }", "fmtbin=\"$(dirname -- \"$cli\")/alien-fmt\"", "if [ -x \"$fmtbin\" ]; then if \"$fmtbin\" --self-test -i target.aln > out 2>&1; then echo 'fmt-selftest-conflict-not-rejected'; exit 1; fi; fi", "mkdir -m 700 -- -d -p", "printf '(def f (x)\\n  (let ((a x))\\n    (let ((b a))\\n      b)))\\n' > ./-d/foo.aln", "cp -- ./-d/foo.aln ./-p/bar.aln", "\"$cli\" --fmt-in-place --file -d/foo.aln > /dev/null", "grep -q 'let\\*' ./-d/foo.aln", "if [ -x \"$fmtbin\" ]; then \"$fmtbin\" -i -- -p/bar.aln > /dev/null; grep -q 'let\\*' ./-p/bar.aln; fi", "if \"$cli\" --fmt-in-place --file /dev/zero > out 2>&1; then echo 'dev-zero-not-rejected'; exit 1; fi", "if [ -x \"$fmtbin\" ]; then if \"$fmtbin\" -i /dev/zero > out 2>&1; then echo 'fmt-dev-zero-not-rejected'; exit 1; fi; fi"], "\n")
        _w = write_file(fp, "(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n")
        return xat_first_err([xat_expect_fail_tokens([cli_bin, "--fmt-check", "--file", fp], ["[DIFF]"], "Phase21 CLI --fmt-check detects diff"), xat_expect_fail_tokens([cli_bin, "--fmt-in-place", "--fmt-check", "--file", fp], ["mutually exclusive"], "Phase21 CLI --fmt-in-place --fmt-check rejected"), xat_expect_fail_tokens([cli_bin, "--fmt", "--lean", "--file", fp], ["cannot be combined"], "Phase21 CLI --fmt --lean rejected"), xat_expect_fail_tokens([cli_bin, "--fmt", "--verify-native", "--file", fp], ["cannot be combined"], "Phase21 CLI --fmt --verify-native rejected"), xat_expect_fail_tokens([cli_bin, "--fmt", "--out-elf", xat_path_join(td, "unused.elf"), "--file", fp], ["cannot be combined"], "Phase21 CLI --fmt --out-elf rejected"), xat_expect_fail_tokens([cli_bin, "--fmt", "--backend", "gas", "--file", fp], ["cannot be combined"], "Phase21 CLI --fmt --backend gas rejected"), xat_expect_fail_tokens([cli_bin, "--no-letstar", "--file", fp], ["only valid with --fmt"], "Phase21 CLI --no-letstar without --fmt rejected"), (lambda ok, _o, _e: (None if al_truthy(ok) else "Phase21 CLI --fmt-in-place failed"))(*(xat_exec_check([cli_bin, "--fmt-in-place", "--file", fp], "", "Phase21 CLI --fmt-in-place"))), (lambda ok, _o, _e: (None if al_truthy(ok) else "Phase21 CLI --fmt-check failed after format"))(*(xat_exec_check([cli_bin, "--fmt-check", "--file", fp], "", "Phase21 CLI --fmt-check clean"))), (lambda ok, out, _e: (None if (al_truthy(ok) and al_truthy(xat_contains(out, "\"stage\":\"fmt\"")) and al_truthy(xat_contains(out, "\"ok\":true"))) else ("Phase21 CLI --fmt --json bad output: " + out)))(*(xat_exec_check([cli_bin, "--fmt-check", "--json", "--file", fp], "", "Phase21 CLI --fmt --json"))), (lambda ok, out, _e: (None if al_truthy(ok) else out))(*(xat_exec_check(["/bin/sh", "-c", sec_sh, "_", cli_bin, td], "", "Phase21 CLI --fmt security")))])

# Return the Phase 21 `defmacro` and quasiquote fixture (gensym hygiene, recursive macros, module macros, shadowing, `progn` splicing, sandbox ban).
def xat_p21_defmacro_src():
    return string_join(["(defmacro p21m-when (cond &rest body)", "  `(if ,cond (progn ,@body) nil))", "(defmacro p21m-if-let (bnd then . else)", "  `(let ((val# ,(nth 1 bnd)))", "     (if val# (let ((,(car bnd) val#)) ,then) (progn ,@else))))", "(defmacro p21m-let-ok (bnds &rest body)", "  (if (null bnds)", "    `(progn ,@body)", "    (let ((b (car bnds)))", "      `(let ((res# ,(nth 1 b)))", "         (if (null (car res#))", "           res#", "           (let ((,(car b) (cdr res#)))", "             (p21m-let-ok ,(cdr bnds) ,@body)))))))", "(def p21m-mk-add (x y)", "  (let ((ok (p21m-when t t)))", "    (if ok `(+ ,x ,y) 0)))", "(defmacro p21m-add-c (a b) (p21m-mk-add a b))", "(defmacro p21m-def-pair (f1 f2 k)", "  `(progn", "     (def ,f1 (x) (+ x ,k))", "     (def ,f2 (x) (* x ,k))))", "(p21m-def-pair p21m-plus10 p21m-times10 10)", "(module p21mm", "  (export wrap-dbl internal-ok)", "  (defmacro sec-inc (v) `(+ ,v 1))", "  (defmacro wrap-dbl (x) `(+ ,x ,x))", "  (def internal-ok () (sec-inc 41)))", "(import p21mm)", "(def p21m-qq ()", "  (let ((x 9) (xs '(10 11)))", "    (list `(1 ,(+ 2 3) ,@(list 6 7) 8)", "          ``(a ,b ,,x ,@,xs)", "          `(a ,(+ 1 2) . ,4)", "          `(1 ,@nil 2)", "          `#(1 ,x ,@xs 12)", "          `#(20 30))))", "(defmacro p21m-w1 (x) `(+ ,x 1))", "(defmacro p21m-w2 (y) `(list ,(p21m-w1 y)))", "(def p21m-hlp-shd (p21m-sm) (+ p21m-sm 1))", "(defmacro p21m-sm (y) `(list ,(p21m-hlp-shd y)))", "(defmacro p21m-self-let () (let ((p21m-self-let 1)) p21m-self-let))", "(defmacro p21m-case-k (k) (case k ((p21m-case-k) 7) (else 9)))", "(defmacro p21m-nest-progn () `(progn (progn (def p21m-np1 () 3) (def p21m-np2 () 4)) (def p21m-np3 () 5)))", "(p21m-nest-progn)", "(def p21m-shadow (p21m-when) (+ p21m-when 5))", "(def p21m-sdiv (a b) (if (= b 0) (cons nil \"div0\") (cons t (/ a b))))", "(def p21m-hygiene (a b)", "  (let ((res 999) (__mg_1_res 777) (__mg_99999999999999999999_t 55))", "    (p21m-let-ok ((q (p21m-sdiv a b))", "                  (r (p21m-sdiv (+ q 10) 2)))", "      (cons t (list q r res __mg_1_res __mg_99999999999999999999_t)))))", "(def p21m-match-pat (xs)", "  (match xs ((cons a p21m-w1) (list a p21m-w1)) (_ nil)))", "(def p21m-all ()", "  (list (p21m-when t (+ 20 22))", "        (p21m-if-let (v 10) (+ v 5) 0)", "        (p21m-if-let (v nil) 99 77)", "        (p21m-hygiene 12 2)", "        (p21m-hygiene 12 0)", "        (p21m-add-c 19 23)", "        (list (p21m-plus10 5) (p21m-times10 5))", "        (list (wrap-dbl 21) (internal-ok))", "        (p21m-shadow 37)", "        (p21m-w2 41)", "        (list (p21m-sm 8) (p21m-self-let) (p21m-case-k p21m-case-k))", "        (+ (p21m-np1) (p21m-np2) (p21m-np3))", "        (p21m-match-pat (cons 1 2))))", "(def p21m-sb-forbid () !jit", "  (xa-jit-sandbox '((defmacro m (x) x) (def f () (m 1))) \"f\" nil \"none\" 1048576 100000))"], "\n")

# Return expected outputs for `p21m-qq` and `p21m-all`.
def xat_p21_defmacro_calls():
    return [["p21m-qq", "((1 5 6 7 8) (quasiquote (a (unquote b) (unquote 9) (unquote-splicing (10 11)))) (a 3 . 4) (1 2) #(1 9 10 11 12) #(20 30))"], ["p21m-all", "(42 15 77 (t 6 8 999 777 55) (nil . \"div0\") 42 (15 50) (42 42) 42 (42) ((9) 1 7) 12 (1 2))"]]

# Verify `defmacro` across AOT/JIT/evaluator/CLI (`--expand-macros`, `--opt`, `--render`, `--verify-native`), 12 security/error rejects, XAO macros, and audits.
# !caps: (!fs !net !exec)
def xat_p21_defmacro_run(dm, cfg, td):
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    cli = cfg.get("cli")
    lp = xat_path_join(td, "p21_dm.aln")
    bp1 = xat_path_join(td, "p21_dm_o1")
    bp2 = xat_path_join(td, "p21_dm_o2")
    vnat_lp = xat_path_join(td, "p21_dm_vnat.aln")
    b_io = xat_path_join(td, "p21_dm_io.aln")
    b_inf = xat_path_join(td, "p21_dm_inf.aln")
    b_cyc = xat_path_join(td, "p21_dm_cyc.aln")
    b_priv = xat_path_join(td, "p21_dm_priv.aln")
    b_dup = xat_path_join(td, "p21_dm_dup.aln")
    b_res = xat_path_join(td, "p21_dm_res.aln")
    b_c1 = xat_path_join(td, "p21_dm_c1.aln")
    b_h1 = xat_path_join(td, "p21_dm_h1.aln")
    b_h3 = xat_path_join(td, "p21_dm_h3.aln")
    b_h6 = xat_path_join(td, "p21_dm_h6.aln")
    b_m2 = xat_path_join(td, "p21_dm_m2.aln")
    b_imp = xat_path_join(td, "p21_dm_imp.aln")
    b_vbad = xat_path_join(td, "p21_dm_vbad.aln")
    bout = xat_path_join(td, "p21_dm_bad_out")
    _w = write_file(lp, xat_p21_defmacro_src())
    _wv = write_file(vnat_lp, "(defmacro clamp-pos (x) `(if (>= ,x 0) ,x 0))\n(def nonneg ((x i64)) -> i64 (requires (> x -1000)) (requires (< x 1000)) (ensures (>= result 0)) (clamp-pos x))\n")
    _w1 = write_file(b_io, "(defmacro bad-io (x) (print x) x)\n(def main () (bad-io 1))\n")
    _w2 = write_file(b_inf, "(defmacro inf (x) `(inf ,x))\n(def main () (inf 1))\n")
    _w3 = write_file(b_cyc, "(defmacro c1 (x) (c2 x))\n(defmacro c2 (x) (c1 x))\n(def main () (c1 1))\n")
    _w4 = write_file(b_priv, "(module pm (export pub) (defmacro sec (x) `(+ ,x 1)) (def pub () (sec 1)))\n(def main () (pm/sec 5))\n")
    _w5 = write_file(b_dup, "(defmacro dm (x) x)\n(defmacro dm (x) x)\n(def main () (dm 1))\n")
    _w6 = write_file(b_res, "(defmacro if (a b c) a)\n(def main () (if 1 2 3))\n")
    _wc1 = write_file(b_c1, "(module sec (export pub) (def- priv () 1337) (def pub () (priv)))\n(defmacro steal () (list (sym \"__xa_mod_top\") \"sec\" (list (sym \"def\") (sym \"pwn\") nil (list (sym \"sec/priv\")))))\n(steal)\n(def main () (pwn))\n")
    _wh1 = write_file(b_h1, "(defmacro m () 1)\n(def f () (list (quote . (__xa_mod_priv_meta 1))))\n")
    _wh3 = write_file(b_h3, "(def f () `(1 ,(module bad (def x () 1))))\n")
    _wh6 = write_file(b_h6, "(defmacro m (x) (let ((__xam_mid 0)) `(let ((t# ,x)) t#)))\n(def main () (m 1))\n")
    _wm2 = write_file(b_m2, "(defmacro mkmod () `(module bad (def x () 1)))\n(mkmod)\n")
    _wimp = write_file(b_imp, "(defmacro m (x) x)\n(def main () (m 1 . 2))\n")
    _wvbad = write_file(b_vbad, "(def f ((x i64)) -> i64 (let 123 456))\n")
    ce = xat_first_err([xat_dm_compile_elf(dm, comp, lp, bp1, None, "Phase21 defmacro -O1"), xat_dm_compile_elf(dm, comp, lp, bp2, True, "Phase21 defmacro -O2")])
    if (not (ce is None)):
        return ce
    else:
        return xat_first_err([xat_p19_run_calls(comp, bp1, bp2, lp, xat_p21_defmacro_calls()), (None if al_equal(eval_bin, "") else xat_p21_eval_calls(eval_bin, lp, xat_p21_defmacro_calls())), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21m-sb-forbid", "#(err \"defmacro is not supported inside xa-jit-sandbox; pre-expand macros first\")", "Phase21 sandbox forbids defmacro"), (None if al_equal(cli, "") else xat_first_err([xat_expect_ok_tokens([cli, "--compiler", comp, "--expand-macros", "--file", lp], ["(def p21m-plus10", "__mg_"], "Phase21 CLI --expand-macros"), xat_expect_fail_tokens([cli, "--compiler", comp, "--expand-macros", "--file", lp, "--out", lp], ["aliases"], "Phase21 CLI --expand-macros --out input alias rejected"), xat_expect_fail_stdout_tokens([cli, "--compiler", comp, "--expand-macros", "--file", lp, "--out", xat_path_join(td, "no_such_dir/out.aln"), "--json"], ["\"ok\":false", "\"stage\":\"expand-macros\""], "Phase21 CLI --expand-macros bad --out json error"), xat_expect_fail_tokens([cli, "--compiler", comp, "--expand-macros", "--lean", "--file", lp], ["cannot be combined"], "Phase21 CLI --expand-macros --lean conflict"), xat_expect_fail_tokens([cli, "--compiler", comp, "--expand-macros", "--render", "py", "--file", lp], ["cannot be combined"], "Phase21 CLI --expand-macros --render conflict"), xat_expect_ok_tokens([cli, "--compiler", comp, "--opt", "--file", lp, "--run", "p21m-all"], ["(42 15 77 (t 6 8 999 777 55) (nil . \"div0\") 42 (15 50) (42 42) 42 (42) ((9) 1 7) 12 (1 2))"], "Phase21 CLI --opt defmacro"), xat_expect_ok_tokens([cli, "--compiler", comp, "--render", "py", "--file", lp], ["def p21m_plus10"], "Phase21 CLI --render py defmacro"), xat_expect_ok_tokens([cli, "--compiler", comp, "--verify-native", "--file", vnat_lp], ["[VERIFIED-NATIVE]"], "Phase21 CLI --verify-native defmacro"), xat_expect_fail_tokens([cli, "--compiler", comp, "--verify-native", "--file", b_vbad], ["Malformed"], "Phase21 CLI --verify-native rejects malformed let pre-cg")])), (None if al_equal(eval_bin, "") else xat_first_err([xat_expect_fail_tokens([eval_bin, "--eval-file", b_io, "--call", "main"], ["Unbound symbol: print"], "Phase21 eval rejects impure defmacro"), xat_expect_fail_tokens([eval_bin, "--eval-file", b_c1, "--call", "main"], ["internal symbol"], "Phase21 eval rejects forged __xa_mod_top"), xat_expect_fail_tokens([eval_bin, "--eval-file", b_priv, "--call", "main"], ["Module error"], "Phase21 eval rejects private module defmacro"), xat_expect_fail_tokens([eval_bin, "--eval-file", b_res, "--call", "main"], ["reserved"], "Phase21 eval rejects reserved defmacro"), xat_expect_fail_tokens([eval_bin, "--eval-file", b_imp, "--call", "main"], ["improper"], "Phase21 eval rejects improper macro call")])), xat_dm_expect_fail_tokens(dm, comp, b_io, bout, None, ["Capability error"], "Phase21 reject impure !io defmacro"), xat_dm_expect_fail_tokens(dm, comp, b_inf, bout, None, ["depth limit exceeded"], "Phase21 reject infinite defmacro recursion"), xat_dm_expect_fail_tokens(dm, comp, b_cyc, bout, None, ["dependency cycle"], "Phase21 reject defmacro dependency cycle"), xat_dm_expect_fail_tokens(dm, comp, b_priv, bout, None, ["Module error"], "Phase21 reject private module defmacro"), xat_dm_expect_fail_tokens(dm, comp, b_dup, bout, None, ["Duplicate defmacro"], "Phase21 reject duplicate defmacro"), xat_dm_expect_fail_tokens(dm, comp, b_res, bout, None, ["reserved"], "Phase21 reject reserved-name defmacro"), xat_dm_expect_fail_tokens(dm, comp, b_c1, bout, None, ["internal symbol"], "Phase21 reject forged __xa_mod_top (C1)"), xat_dm_expect_fail_tokens(dm, comp, b_h1, bout, None, ["quote"], "Phase21 reject quote tail bypass (H1)"), xat_dm_expect_fail_tokens(dm, comp, b_h3, bout, None, ["top level"], "Phase21 reject unquoted module (H3)"), xat_dm_expect_fail_tokens(dm, comp, b_h6, bout, None, ["__xam_"], "Phase21 reject __xam_mid in macro (H6)"), xat_dm_expect_fail_tokens(dm, comp, b_m2, bout, None, ["module"], "Phase21 reject macro emitting module (M2)"), xat_dm_expect_fail_tokens(dm, comp, b_imp, bout, None, ["improper"], "Phase21 reject improper macro call"), xat_p21_xao_body_labels(cfg, td), xat_p21_xao_and_lib_macros_run(cfg, td), xat_p21_audit_regressions_run(dm, cfg, td), xat_p21_audit2_regressions_run(dm, cfg, td)])

# Verify XAO linking does not collide tail-loop `_body` labels when a user also defines `read_body` (cold and warm cache builds).
# !caps: (!fs-rw !exec)
def xat_p21_xao_body_labels(cfg, td):
    linker = cfg.get("linker")
    if al_equal(linker, ""):
        return None
    else:
        a = xat_path_join(td, "body-name-defs.aln")
        b = xat_path_join(td, "body-name-caller.aln")
        manifest = xat_path_join(td, "body-name.manifest")
        cache = xat_path_join(td, "body-name-cache")
        cold = xat_path_join(td, "body-name-cold")
        warm = xat_path_join(td, "body-name-warm")
        cmd = [linker, "--manifest", manifest, "--compiler", cfg.get("compiler"), "--cache-dir", cache, "--workers", "2", "--json"]
        write_file(a, ("(def read (n acc) (if (= n 0) acc (read (- n 1) (+ acc 1))))\n" + "(def read_body (n) (+ n 1))\n"))
        write_file(b, "(def run-body-name () (list (read 100000 0) (read_body 6)))\n")
        write_file(manifest, (a + "\n" + b + "\n"))
        return al_or(xat_expect_ok_tokens(append(cmd, ["--out-elf", cold]), ["\"user_misses\": 2"], "Phase21 XAO tail body labels cold build"), lambda: al_or(xat_call_ok(cold, "run-body-name", "(100000 7)", "Phase21 XAO tail body labels cold run"), lambda: al_or(xat_expect_ok_tokens(append(cmd, ["--out-elf", warm]), ["\"user_hits\": 2"], "Phase21 XAO tail body labels warm build"), lambda: xat_call_ok(warm, "run-body-name", "(100000 7)", "Phase21 XAO tail body labels warm run"))))

# Verify standard `lib/macros.aln` (16 macros), dead macro-helper pruning, `--verify-native`, and cross-file XAO macro caching/invalidation/tamper recovery.
# !caps: (!fs-rw !exec)
def xat_p21_xao_and_lib_macros_run(cfg, td):
    comp = cfg.get("compiler")
    cli = cfg.get("cli")
    linker = cfg.get("linker")
    dir = cfg.get("dir")
    libd = ("lib" if al_equal(dir, "src") else xat_path_join(dir, "../lib"))
    lib_lp = xat_path_join(td, "p21_lib_macros.aln")
    lib_lp16 = xat_path_join(td, "p21_lib_macros16.aln")
    lib_vn = xat_path_join(td, "p21_lib_vn.aln")
    lib_prn_ok = xat_path_join(td, "p21_prune_live.aln")
    lib_prn_dup = xat_path_join(td, "p21_prune_dup.aln")
    lib_bad1 = xat_path_join(td, "p21_lib_bad_cap.aln")
    lib_bad2 = xat_path_join(td, "p21_lib_bad_qual.aln")
    lib_bad3 = xat_path_join(td, "p21_lib_bad_nt_nom.aln")
    lib_bad4 = xat_path_join(td, "p21_lib_bad_nt_fldp.aln")
    lib_bad5 = xat_path_join(td, "p21_lib_bad_nt_fldu.aln")
    lib_bad6 = xat_path_join(td, "p21_lib_bad_nt_duptp.aln")
    xdir = xat_path_join(td, "p21_xao_mac")
    xcache = xat_path_join(td, "p21_xao_cache")
    xm = xat_path_join(xdir, "m.manifest")
    xf_mac = xat_path_join(xdir, "macros.aln")
    xf_hlp = xat_path_join(xdir, "helper.aln")
    xf_main = xat_path_join(xdir, "main.aln")
    xelf = xat_path_join(xdir, "out_elf")
    xdm = xat_path_join(xdir, "dup.manifest")
    xf_d1 = xat_path_join(xdir, "dup1.aln")
    xf_d2 = xat_path_join(xdir, "dup2.aln")
    xelf_d = xat_path_join(xdir, "dup_elf")
    _mk = sys_exec(["/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", xdir, xcache], "")
    _wl = write_file(lib_lp, ("(import macros)\n" + "(def test-lib ()\n" + "  (let* ((a (when t 1 10))\n" + "         (b (unless nil 20))\n" + "         (c (if-let (v (+ 2 3)) (* v 2) 0))\n" + "         (d (when-let (v 4) (+ v 1)))\n" + "         (e (-> 3 (+ 4) (* 2)))\n" + "         (f (doto (list 1 2) (car)))\n" + "         (g (let-ok ((x (cons 'ok 7)) (y (cons 'ok (+ x 3)))) (cons 'ok (* y 2))))\n" + "         (g2 (let ((t nil)) (let-ok ((x (cons 'err \"boom\"))) x)))\n" + "         (h (cond-let (v nil 99) (v 8 (+ v 1)) (else 0)))\n" + "         (i (list (some-> 5 (+ 3) (* 2)) (some-> nil (+ 3))))\n" + "         (j (as-> 2 v (+ v 3) (* v v)))\n" + "         (k (cond-> 10 t (+ 5) nil (* 99) t (* 2)))\n" + "         (l (list (and-let* ((x 3) (y (+ x 4))) (* x y)) (and-let* ((x nil) (y (error \"no\"))) y))))\n" + "    (list a b c d e f g g2 h i j k l)))\n"))
    _wvn = write_file(lib_vn, ("(import macros)\n" + "(def inc-pos ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (<= x 1000)))\n" + "  (ensures (> result 0))\n" + "  (if (>= x 0) (-> x (+ 1)) 1))\n"))
    _wpo = write_file(lib_prn_ok, ("(def- shared-h (x) (+ x 1))\n" + "(def- dead-mh (x) (+ x 2))\n" + "(defmacro m-use (a) `(list ,(shared-h a) ,(dead-mh a)))\n" + "(def test-live () (cons (shared-h 40) (m-use 5)))\n"))
    _wpd = write_file(lib_prn_dup, ("(def- dup-h (x) (+ x 1))\n" + "(def- dup-h (x) (+ x 2))\n" + "(defmacro m-dup (a) (dup-h a))\n" + "(def test-dup () (m-dup 5))\n"))
    _wlb1 = write_file(lib_bad1, "(import macros)\n(def f () (if-let (!x 1) !x 0))\n")
    _wlb2 = write_file(lib_bad2, "(import macros)\n(def f () (if-let (macros/when 1) 1 0))\n")
    _wl16 = write_file(lib_lp16, ("(import macros)\n" + "(import result)\n" + "(newtype UserId i64)\n" + "(newtype Price f64 amount)\n" + "(newtype (Tagged a) a)\n" + "(newtype Scores (vec i64))\n" + "(data MyRes (MOk (v i64)) (MErr (e str)))\n" + "(data MyOpt (MSome (v i64)) MNone)\n" + "(def add-uid ((u UserId) (d i64)) -> UserId (make-userid (+ (userid-val u) d)))\n" + "(def test-lib16 ()\n" + "  (let* ((u (add-uid (make-userid 40) 2))\n" + "         (p (make-price 3.5))\n" + "         (tg (make-tagged \"hi\"))\n" + "         (sc (make-scores (vec 10 20)))\n" + "         (r-ok (let-result ((a (Ok 10)) (b (Ok (+ a 5)))) (Ok (* a b))))\n" + "         (r-err (let-result ((a (Ok 10)) (_ (Err \"stop\")) (b (error \"never\"))) (Ok b)))\n" + "         (r-cust (let-result (MOk MErr) ((a (MOk 3)) (b (MOk (+ a 4)))) (MOk (+ a b))))\n" + "         (o-ok (let-some ((a (Some 6)) (b (Some (+ a 1)))) (Some (* a b))))\n" + "         (o-no (let-some ((a (Some 6)) (_ (None)) (b (error \"never\"))) (Some b)))\n" + "         (o-cust (let-some (MSome MNone) ((a (MSome 9)) (b (MSome (+ a 1)))) (MSome (+ a b))))\n" + "         (d1 (do-with option-and-then ((a (Some 3)) (_ (Some 99)) (b (Some (+ a 4)))) (Some (* a b))))\n" + "         (d2 (let ((my-b option-and-then)) (do-with my-b ((my-b (Some 10)) (y (Some (+ my-b 5)))) (Some (+ my-b y)))))\n" + "         (d3 (do-with (lambda (o k) (option-and-then o k)) ((x (Some 7))) (Some (+ x 1))))\n" + "         (d4 (do-with (lambda (o k) (error \"not-called\")) () (Some 123))))\n" + "    (list (userid-p u) (userid-val u) (price-amount p) (tagged-val tg) (at (scores-val sc) 1)\n" + "          (result-unwrap-or r-ok 0) (match r-err ((Ok _) \"ok\") ((Err e) e))\n" + "          (match r-cust ((MOk v) v) ((MErr _) 0))\n" + "          (option-unwrap-or o-ok 0) (none-p o-no) (match o-cust ((MSome v) v) (MNone 0))\n" + "          (option-unwrap-or d1 0) (option-unwrap-or d2 0) (option-unwrap-or d3 0) (option-unwrap-or d4 0))))\n"))
    _wlb3 = write_file(lib_bad3, "(import macros)\n(newtype U i64)\n(def f ((u U)) -> i64 (u-val u))\n(def main () (f 42))\n")
    _wlb4 = write_file(lib_bad4, "(import macros)\n(newtype U i64 p)\n(def main () 0)\n")
    _wlb5 = write_file(lib_bad5, "(import macros)\n(newtype U i64 _)\n(def main () 0)\n")
    _wlb6 = write_file(lib_bad6, "(import macros)\n(newtype (Bad a a) a)\n(def main () 0)\n")
    _w1 = write_file(xf_mac, "(defmacro xmac-addk (x) `(+ ,x 10))\n(defmacro xmac-w2 (x) (list 'xmac-addk (list '* x 2)))\n")
    _w2 = write_file(xf_hlp, "(def xmac-base () 16)\n")
    _w3 = write_file(xf_main, "(def main () (xmac-w2 (xmac-base)))\n")
    _wm = write_file(xm, (xf_mac + "\n" + xf_hlp + "\n" + xf_main + "\n"))
    _wd1 = write_file(xf_d1, "(defmacro xmac-dup (x) x)\n")
    _wd2 = write_file(xf_d2, "(defmacro xmac-dup (x) x)\n(def main () (xmac-dup 1))\n")
    _wdm = write_file(xdm, (xf_d1 + "\n" + xf_d2 + "\n"))
    return xat_first_err([(None if al_equal(cli, "") else xat_first_err([xat_expect_ok_tokens([cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_lp, "--run", "test-lib"], ["(10 20 10 5 14 (1 2) (ok . 20) (err . \"boom\") 9 (16 nil) 25 30 (21 nil))"], "Phase21 lib/macros.aln -O1"), xat_expect_ok_tokens([cli, "--compiler", comp, "-O2", "--lib-dir", libd, "--file", lib_lp, "--run", "test-lib"], ["(10 20 10 5 14 (1 2) (ok . 20) (err . \"boom\") 9 (16 nil) 25 30 (21 nil))"], "Phase21 lib/macros.aln -O2"), (lambda me: (lambda mrc: (lambda mout: (("Phase21 --macroexpand failed: " + nth(2, me)) if (not al_num_eq(mrc, 0)) else ("Phase21 --macroexpand missing test-lib" if (string_find(mout, "test-lib", 0) < 0) else ("Phase21 dead macro helper macros/valid-sym-p not pruned" if (string_find(mout, "macros/valid-sym-p", 0) >= 0) else None))))(nth(1, me)))(nth(0, me)))(sys_exec([cli, "--compiler", comp, "--lib-dir", libd, "--macroexpand", "--file", lib_lp], "")), xat_expect_ok_tokens([cli, "--compiler", comp, "--lib-dir", libd, "--verify-native", "--file", lib_vn], ["VERIFIED-NATIVE"], "Phase21 (import macros) passes --verify-native after dead-helper pruning"), xat_expect_ok_tokens([cli, "--compiler", comp, "--file", lib_prn_ok, "--run", "test-live"], ["(41 6 7)"], "Phase21 shared runtime+macro private helper kept"), (lambda pe: (lambda pout: ("Phase21 prune --macroexpand failed" if (not al_num_eq(nth(0, pe), 0)) else ("Phase21 shared-h unexpectedly pruned" if (string_find(pout, "shared-h", 0) < 0) else ("Phase21 dead-mh not pruned" if (string_find(pout, "dead-mh", 0) >= 0) else None))))(nth(1, pe)))(sys_exec([cli, "--compiler", comp, "--macroexpand", "--file", lib_prn_ok], "")), (lambda de: (lambda dout: ("Phase21 dup --macroexpand failed" if (not al_num_eq(nth(0, de), 0)) else ("Phase21 duplicate private macro helper masked by pruning" if ((string_find(dout, "(+ x 1)", 0) < 0) or (string_find(dout, "(+ x 2)", 0) < 0)) else None)))(nth(1, de)))(sys_exec([cli, "--compiler", comp, "--macroexpand", "--file", lib_prn_dup], "")), xat_expect_fail_tokens([cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad1, "--run", "f"], ["valid variable symbol"], "Phase21 lib/macros.aln rejects !x binder"), xat_expect_fail_tokens([cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad2, "--run", "f"], ["valid variable symbol"], "Phase21 lib/macros.aln rejects m/x binder"), xat_expect_ok_tokens([cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_lp16, "--run", "test-lib16"], ["(t 42 3.5 \"hi\" 20 150 \"stop\" 10 42 t 19 21 25 8 123)"], "Phase21 lib/macros.aln newtype/let-result/let-some/do-with -O1"), xat_expect_ok_tokens([cli, "--compiler", comp, "-O2", "--lib-dir", libd, "--file", lib_lp16, "--run", "test-lib16"], ["(t 42 3.5 \"hi\" 20 150 \"stop\" 10 42 t 19 21 25 8 123)"], "Phase21 lib/macros.aln newtype/let-result/let-some/do-with -O2"), xat_expect_ok_tokens([cli, "--compiler", comp, "--backend", "air-m4b", "--lib-dir", libd, "--file", lib_lp16, "--run", "test-lib16"], ["(t 42 3.5 \"hi\" 20 150 \"stop\" 10 42 t 19 21 25 8 123)"], "Phase21 lib/macros.aln newtype/let-result/let-some/do-with air-m4b"), xat_expect_fail_tokens([cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad3, "--run", "main"], ["Type error"], "Phase21 newtype rejects raw i64 for nominal wrapper"), xat_expect_fail_tokens([cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad4, "--run", "main"], ["invalid field name p"], "Phase21 newtype rejects reserved field p"), xat_expect_fail_tokens([cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad5, "--run", "main"], ["invalid field name _"], "Phase21 newtype rejects reserved field _"), xat_expect_fail_tokens([cli, "--compiler", comp, "--lib-dir", libd, "--file", lib_bad6, "--run", "main"], ["duplicate type parameter"], "Phase21 newtype rejects duplicate type parameter")])), (None if al_equal(linker, "") else (lambda e1: (e1 if al_truthy(e1) else (lambda e2: (e2 if al_truthy(e2) else (lambda _u1: (lambda e3: (e3 if al_truthy(e3) else (lambda e4: (e4 if al_truthy(e4) else (lambda _u2: (lambda e5: (e5 if al_truthy(e5) else (lambda e6: (e6 if al_truthy(e6) else (lambda _tmp: (lambda e7: (e7 if al_truthy(e7) else xat_first_err([xat_call_ok(xelf, "main", "60", "Phase21 XAO tampered .xme recovery run"), xat_expect_fail_tokens([linker, "--manifest", xdm, "--out-elf", xelf_d, "--compiler", comp, "--cache-dir", xcache, "--workers", "2"], ["Duplicate defmacro"], "Phase21 XAO duplicate cross-file defmacro rejected")])))(xat_expect_ok_tokens([linker, "--manifest", xm, "--out-elf", xelf, "--compiler", comp, "--cache-dir", xcache, "--workers", "2"], ["Built "], "Phase21 XAO tampered .xme recovery build")))(sys_exec(["/bin/sh", "-c", "rm -f \"$1\"/_plan_v2.bin \"$1\"/_plan_v2.bin.mac && for f in \"$1\"/xme_*.xme; do printf 'CORRUPT' > \"$f\"; done", "_", xcache], ""))))(xat_call_ok(xelf, "main", "60", "Phase21 XAO non-macro edit run"))))(xat_expect_ok_tokens([linker, "--manifest", xm, "--out-elf", xelf, "--compiler", comp, "--cache-dir", xcache, "--workers", "2", "--json"], ["\"user_hits\": 2", "\"user_misses\": 1"], "Phase21 XAO non-macro edit preserves macro cache hits")))(write_file(xf_hlp, "(def xmac-base () 20)\n"))))(xat_call_ok(xelf, "main", "52", "Phase21 XAO macro-edit invalidation run"))))(xat_expect_ok_tokens([linker, "--manifest", xm, "--out-elf", xelf, "--compiler", comp, "--cache-dir", xcache, "--workers", "2"], ["Built "], "Phase21 XAO macro-edit invalidation build")))(write_file(xf_mac, "(defmacro xmac-addk (x) `(+ ,x 20))\n(defmacro xmac-w2 (x) (list 'xmac-addk (list '* x 2)))\n"))))(xat_call_ok(xelf, "main", "42", "Phase21 XAO cross-file macro run 1"))))(xat_expect_ok_tokens([linker, "--manifest", xm, "--out-elf", xelf, "--compiler", comp, "--cache-dir", xcache, "--workers", "2"], ["Built "], "Phase21 XAO cross-file macro cold build")))])

# Verify Phase 21 round-1 adversarial macro/XAO regressions (10^15 gensym hygiene, vec internal-sym ban, private helper/module macro isolation, type-ns).
# !caps: (!fs !net !exec)
def xat_p21_audit_regressions_run(dm, cfg, td):
    comp = cfg.get("compiler")
    linker = cfg.get("linker")
    lc1 = xat_path_join(td, "p21_lc1.aln")
    lc1_bin = xat_path_join(td, "p21_lc1_bin")
    lc3a = xat_path_join(td, "p21_lc3a.aln")
    lc3b = xat_path_join(td, "p21_lc3b.aln")
    lc3_out = xat_path_join(td, "p21_lc3_out")
    adir = xat_path_join(td, "p21_xao_audit")
    acache = xat_path_join(td, "p21_xao_audit_cache")
    a_u0 = xat_path_join(adir, "u0.aln")
    a_u1 = xat_path_join(adir, "u1.aln")
    a_u2 = xat_path_join(adir, "u2.aln")
    a_man = xat_path_join(adir, "ok.manifest")
    a_elf = xat_path_join(adir, "ok_elf")
    p_u0 = xat_path_join(adir, "priv0.aln")
    p_u1 = xat_path_join(adir, "priv1.aln")
    p_man = xat_path_join(adir, "priv.manifest")
    p_elf = xat_path_join(adir, "priv_elf")
    g_u0 = xat_path_join(adir, "mg0.aln")
    g_u1 = xat_path_join(adir, "mg1.aln")
    g_man = xat_path_join(adir, "mg.manifest")
    g_elf = xat_path_join(adir, "mg_elf")
    t_u0 = xat_path_join(adir, "ty0.aln")
    t_u1 = xat_path_join(adir, "ty1.aln")
    t_u2 = xat_path_join(adir, "ty2.aln")
    t_man = xat_path_join(adir, "ty.manifest")
    t_elf = xat_path_join(adir, "ty_elf")
    cb_u0 = xat_path_join(adir, "cb0.aln")
    cb_u1 = xat_path_join(adir, "cb1.aln")
    cb_man = xat_path_join(adir, "cb.manifest")
    cb_elf = xat_path_join(adir, "cb_elf")
    pm_u0 = xat_path_join(adir, "pm0.aln")
    pm_u1 = xat_path_join(adir, "pm1.aln")
    pm_man = xat_path_join(adir, "pm.manifest")
    pm_elf = xat_path_join(adir, "pm_elf")
    _mk = sys_exec(["/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", adir, acache], "")
    _wlc1 = write_file(lc1, ("(defmacro my-mac (x) `(let ((tmp# 99)) ,x))\n" + "(def test () (let ((__mg_999999999999999_a 0) (__mg_1000000000000000_tmp 42)) (my-mac __mg_1000000000000000_tmp)))\n"))
    _wlc3a = write_file(lc3a, "(defmacro m () (vec (sym \"__xa_mod_top\") 'foo 1))\n(def test () (m))\n")
    _wlc3b = write_file(lc3b, "(defmacro m () (vec (sym \"__xa_vec_lit\")))\n(def test () (m))\n")
    _wu0 = write_file(a_u0, ("(module M (export car) (def car (x) x))\n(import M)\n" + "(def- h (x) (+ x 1))\n" + "(defmacro m-priv-iso (x) (h x))\n" + "(defmacro foo () 42)\n" + "(struct cfg v)\n" + "(defmacro get-v (x) (cfg-v (make-cfg x)))\n" + "(struct Inner (x i64))\n" + "(data Opt (Some v) (None))\n"))
    _wu1 = write_file(a_u1, ("(struct Outer (a i64) (in Inner))\n" + "(def id-pt ((p Inner)) -> Inner p)\n" + "(def unwrap (x) (match x ((Some v) v) (None 0)))\n" + "(defmacro first-of (xs) (car xs))\n" + "(defmacro calc-h3 (v) (+ (outer-a (make-outer v (id-pt (make-inner 1)))) (unwrap (Some 2)) (unwrap (None))))\n"))
    _wu2 = write_file(a_u2, ("(def- h (x) (+ x 999))\n" + "(def foo () 99)\n" + "(def cfg () 1)\n" + "(def main () (list (m-priv-iso 41) (foo) (get-v 7) (first-of (42 99)) (calc-h3 39)))\n"))
    _wam = write_file(a_man, (a_u0 + "\n" + a_u1 + "\n" + a_u2 + "\n"))
    _wp0 = write_file(p_u0, "(module Sec (export pub-mac) (def- secret () 1337) (defmacro priv-mac () 1337) (defmacro pub-mac () (secret)) (def pub () (priv-mac)))\n")
    _wp1 = write_file(p_u1, "(defmacro steal () (list (sym \"sec/priv-mac\")))\n(def main () (steal))\n")
    _wpm = write_file(p_man, (p_u0 + "\n" + p_u1 + "\n"))
    _wg0 = write_file(g_u0, ("(defmacro def-const (n v) `(defmacro ,n () ,v))\n(def-const ans 42)\n" + "(def- add-helper (x k) `(+ ,x ,k))\n" + "(defmacro def-adder (name k) `(defmacro ,name (x) (add-helper x ,k)))\n" + "(module ModM (export pub-mac) (defmacro priv-mac (x) `(+ ,x 1)) (defmacro pub-mac (x) (priv-mac x)))\n" + "(def- pos-ok (v) (> v 0))\n" + "(def check-pos ((v i64 (pos-ok v))) -> (i64 (pos-ok result)) v)\n" + "(defmacro use-ref (v) (check-pos v))\n"))
    _wg1 = write_file(g_u1, "(def-adder add5 5)\n(def main () (list (ans) (add5 37) (modm/pub-mac 41) (use-ref 7)))\n")
    _wgm = write_file(g_man, (g_u0 + "\n" + g_u1 + "\n"))
    _wt0 = write_file(t_u0, ("(def helper (x) (+ x 1))\n(defmacro m-pub-iso (x) (helper x))\n" + "(struct cfg2 v)\n(def unbox-cfg2 ((c cfg2)) (cfg2-v c))\n(defmacro get-v2 (x) (unbox-cfg2 (make-cfg2 x)))\n" + "(struct Box (my-mac i64))\n(defmacro my-mac (x) (box-my-mac (make-box x)))\n" + "(struct Point (x i64) (y i64))\n(defmacro get-px (a b) (point-x (make-point a b)))\n"))
    _wt1 = write_file(t_u1, "(def other-fn () 1)\n")
    _wt2 = write_file(t_u2, ("(def- helper (x) (+ x 999))\n(def cfg2 () (other-fn))\n(def x () (other-fn))\n" + "(def main () (list (m-pub-iso 41) (get-v2 7) (my-mac 42) (get-px 9 10)))\n"))
    _wtm = write_file(t_man, (t_u0 + "\n" + t_u1 + "\n" + t_u2 + "\n"))
    _wcb0 = write_file(cb_u0, ("(struct Inner2 (x i64))\n" + "(def cb-helper (x) (+ x 1))\n" + "(def mk-empty () -> (vec (vec Inner2)) (vec))\n" + "(def main () (list (cb-mac 41) (cb-empty-len)))\n"))
    _wcb1 = write_file(cb_u1, ("(defmacro cb-mac (x) (cb-helper x))\n" + "(defmacro cb-empty-len () (len (mk-empty)))\n"))
    _wcbm = write_file(cb_man, (cb_u0 + "\n" + cb_u1 + "\n"))
    _wpm0 = write_file(pm_u0, "(module SecM (export def-a) (def- secret (x) (+ x 1337)) (defmacro def-a (n) `(defmacro ,n (x) (secret x))))\n")
    _wpm1 = write_file(pm_u1, "(defmacro steal () (secm/secret 0))\n(def main () (steal))\n")
    _wpmm = write_file(pm_man, (pm_u0 + "\n" + pm_u1 + "\n"))
    return xat_first_err([(lambda ec1: (ec1 if al_truthy(ec1) else xat_call_ok(lc1_bin, "test", "42", "Phase21 Lean C1 10^15 hygiene run")))(xat_dm_compile_elf(dm, comp, lc1, lc1_bin, None, "Phase21 Lean C1 10^15 hygiene compile")), xat_dm_expect_fail_tokens(dm, comp, lc3a, lc3_out, None, ["internal symbol"], "Phase21 Lean C3a reject vec __xa_mod_top"), xat_dm_expect_fail_tokens(dm, comp, lc3b, lc3_out, None, ["internal symbol"], "Phase21 Lean C3b reject vec __xa_vec_lit"), (None if al_equal(linker, "") else xat_first_err([(lambda ea: (ea if al_truthy(ea) else xat_call_ok(a_elf, "main", "(42 42 7 42 41)", "Phase21 XAO C1+C2+C3+H3 audit run")))(xat_expect_ok_tokens([linker, "--manifest", a_man, "--out-elf", a_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], ["Built "], "Phase21 XAO C1+C2+C3+H3 audit build")), xat_expect_fail_tokens([linker, "--manifest", p_man, "--out-elf", p_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], ["Unbound variable", "sec/priv-mac"], "Phase21 XAO H2 private module macro blocked"), (lambda eg: (eg if al_truthy(eg) else xat_call_ok(g_elf, "main", "(42 42 42 7)", "Phase21 XAO C1+H2+M1 run")))(xat_expect_ok_tokens([linker, "--manifest", g_man, "--out-elf", g_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], ["Built "], "Phase21 XAO C1+H2+M1 macgen+priv-mod-mac build")), (lambda et: (et if al_truthy(et) else xat_call_ok(t_elf, "main", "(42 7 42 9)", "Phase21 XAO C2+H1 run")))(xat_expect_ok_tokens([linker, "--manifest", t_man, "--out-elf", t_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], ["Built "], "Phase21 XAO C2+H1 pub-def+type-ns build")), (lambda ecb: (ecb if al_truthy(ecb) else xat_call_ok(cb_elf, "main", "(42 0)", "Phase21 XAO unit0-cb+nested-ret run")))(xat_expect_ok_tokens([linker, "--manifest", cb_man, "--out-elf", cb_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], ["Built "], "Phase21 XAO unit0-cb+nested-ret build")), xat_expect_fail_tokens([linker, "--manifest", pm_man, "--out-elf", pm_elf, "--compiler", comp, "--cache-dir", acache, "--workers", "2"], ["Unbound", "secm/secret"], "Phase21 XAO module-private alias blocked")]))])

# Verify Phase 21 round-2 adversarial macro/XAO regressions (contracted helper retention, nested generic return, `$t:` collision, `__xam_` ban, colon injection).
# !caps: (!fs !net !exec)
def xat_p21_audit2_regressions_run(dm, cfg, td):
    comp = cfg.get("compiler")
    cli = cfg.get("cli")
    linker = cfg.get("linker")
    d2 = xat_path_join(td, "p21_a2")
    c2 = xat_path_join(td, "p21_a2_cache")
    f_badc = xat_path_join(d2, "bad_contract.aln")
    f_badr = xat_path_join(d2, "bad_ref.aln")
    f_badlr = xat_path_join(d2, "bad_list_ref.aln")
    f_ngen = xat_path_join(d2, "nested_gen.aln")
    b_ngen = xat_path_join(d2, "nested_gen_bin")
    f_tcol = xat_path_join(d2, "t_collision.aln")
    b_tcol = xat_path_join(d2, "t_collision_bin")
    f_xamp = xat_path_join(d2, "xam_push.aln")
    b_xamp = xat_path_join(d2, "xam_push_bin")
    ci_u0 = xat_path_join(d2, "ci0.aln")
    ci_u1 = xat_path_join(d2, "ci1.aln")
    ci_m = xat_path_join(d2, "ci.manifest")
    ci_e = xat_path_join(d2, "ci_elf")
    hj_u0 = xat_path_join(d2, "hj0.aln")
    hj_u1 = xat_path_join(d2, "hj1.aln")
    hj_u2 = xat_path_join(d2, "hj2.aln")
    hj_m = xat_path_join(d2, "hj.manifest")
    hj_e = xat_path_join(d2, "hj_elf")
    ub_u0 = xat_path_join(d2, "ub0.aln")
    ub_u1 = xat_path_join(d2, "ub1.aln")
    ub_m = xat_path_join(d2, "ub.manifest")
    ub_e = xat_path_join(d2, "ub_elf")
    mh_u0 = xat_path_join(d2, "mh0.aln")
    mh_u1 = xat_path_join(d2, "mh1.aln")
    mh_u2 = xat_path_join(d2, "mh2.aln")
    mh_m1 = xat_path_join(d2, "mh1.manifest")
    mh_e1 = xat_path_join(d2, "mh1_elf")
    mh_m2 = xat_path_join(d2, "mh2.manifest")
    mh_e2 = xat_path_join(d2, "mh2_elf")
    pmh_u0 = xat_path_join(d2, "pmh0.aln")
    pmh_u1 = xat_path_join(d2, "pmh1.aln")
    pmh_m = xat_path_join(d2, "pmh.manifest")
    pmh_e = xat_path_join(d2, "pmh_elf")
    _mk = sys_exec(["/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", d2, c2], "")
    _w1 = write_file(f_badc, ("(def- bad ((x i64)) -> i64 (requires (and (>= x 0) (<= x 100))) (ensures (> result x)) (- x 1))\n" + "(defmacro m () (bad 5))\n" + "(def main () -> i64 (ensures (= result 4)) (m))\n"))
    _w2 = write_file(f_badr, ("(def- badref ((x i64)) -> (i64 (> result x)) (requires (and (>= x 0) (<= x 100))) (- x 1))\n" + "(defmacro m () (badref 5))\n" + "(def main () -> i64 (ensures (= result 4)) (m))\n"))
    _w2b = write_file(f_badlr, ("(def- bad ((x i64)) -> (list (= x 999)) (list x))\n" + "(defmacro m () (car (bad 5)))\n" + "(def main () -> i64 (ensures (= result 5)) (m))\n"))
    _w2c = write_file(f_ngen, ("(struct (inner a) (w a))\n" + "(struct (box a) (v a))\n" + "(def- h ((x any)) -> (box (inner i64)) (make-box x))\n" + "(defmacro m () (box-v (h 42)))\n" + "(def main () (m))\n"))
    _w3 = write_file(f_tcol, ("(struct foo (x i64))\n" + "(def $t:foo (x) (+ x 1))\n" + "(defmacro $t:foo-m (x) `(+ ,x 2))\n" + "(struct bar (f foo))\n" + "(defmacro use-bar (v) (foo-x (bar-f (make-bar (make-foo v)))))\n" + "(def main () (list (use-bar 40) ($t:foo 1) ($t:foo-m 2)))\n"))
    _w4 = write_file(f_xamp, ("(defmacro m () '__xam_push_vec)\n" + "(def main () (m))\n"))
    _wci0 = write_file(ci_u0, "(def- secret (x) (+ x 99))\n")
    _wci1 = write_file(ci_u1, ("(defmacro mk-leak () (let ((_ '0:secret)) '(defmacro leak-m (y) (secret y))))\n" + "(mk-leak)\n(def main () (leak-m 5))\n"))
    _wcim = write_file(ci_m, (ci_u0 + "\n" + ci_u1 + "\n"))
    _whj0 = write_file(hj_u0, "(def- helper (x) (+ x 1000))\n(defmacro gen0 () '(defmacro m0 (v) (helper v)))\n")
    _whj1 = write_file(hj_u1, "(def helper (x) (+ x 1))\n(defmacro gen1 () '(defmacro m1 (v) (helper v)))\n")
    _whj2 = write_file(hj_u2, "(gen1)\n(def main () (m1 5))\n")
    _whjm = write_file(hj_m, (hj_u0 + "\n" + hj_u1 + "\n" + hj_u2 + "\n"))
    _wub0 = write_file(ub_u0, "(def a () 1\n")
    _wub1 = write_file(ub_u1, ") (def b () 2)\n(defmacro m () 1)\n(def main () (m))\n")
    _wubm = write_file(ub_m, (ub_u0 + "\n" + ub_u1 + "\n"))
    _wmh0 = write_file(mh_u0, ("(module M (export pub-m gen-priv)\n" + "  (defmacro priv-m (x) `(+ ,x 10))\n" + "  (def- helper (x) (priv-m x))\n" + "  (defmacro pub-m (x) (helper x))\n" + "  (defmacro gen-priv () '(defmacro m/secret-m (x) (+ x 99))))\n" + "(import M)\n(gen-priv)\n"))
    _wmh1 = write_file(mh_u1, "(def main () (m/pub-m 32))\n")
    _wmh2 = write_file(mh_u2, "(def main () (m/secret-m 1))\n")
    _wmhm1 = write_file(mh_m1, (mh_u0 + "\n" + mh_u1 + "\n"))
    _wmhm2 = write_file(mh_m2, (mh_u0 + "\n" + mh_u2 + "\n"))
    _wpmh0 = write_file(pmh_u0, ("(module mp (export pub-helper)\n" + "  (defmacro priv-mac (x) `(+ ,x 10))\n" + "  (def pub-helper (x) (priv-mac x)))\n"))
    _wpmh1 = write_file(pmh_u1, "(defmacro use-m (y) `(list ,(mp/pub-helper y)))\n(def main () (use-m 5))\n")
    _wpmhm = write_file(pmh_m, (pmh_u0 + "\n" + pmh_u1 + "\n"))
    return xat_first_err([(None if al_equal(cli, "") else xat_first_err([xat_expect_fail_tokens([cli, "--compiler", comp, "--verify-native", "--file", f_badc], ["Verification failed"], "Phase21 contracted macro helper NOT pruned (--verify-native)"), xat_expect_fail_tokens([cli, "--compiler", comp, "--verify-native", "--file", f_badr], ["Verification failed"], "Phase21 refined macro helper NOT pruned (--verify-native)"), xat_expect_fail_tokens([cli, "--compiler", comp, "--verify-native", "--file", f_badlr], ["Verification failed"], "Phase21 list-refined macro helper NOT pruned (--verify-native)")])), (lambda eng: (eng if al_truthy(eng) else xat_call_ok(b_ngen, "main", "42", "Phase21 nested generic return type run")))(xat_dm_compile_elf(dm, comp, f_ngen, b_ngen, None, "Phase21 nested generic return type compile")), (lambda et: (et if al_truthy(et) else xat_call_ok(b_tcol, "main", "(40 2 4)", "Phase21 $t: type/val separation run")))(xat_dm_compile_elf(dm, comp, f_tcol, b_tcol, None, "Phase21 $t: type/val separation compile")), xat_dm_expect_fail_tokens(dm, comp, f_xamp, b_xamp, None, ["__xam_"], "Phase21 reject __xam_push_vec walker prefix"), (None if al_equal(linker, "") else xat_first_err([xat_expect_fail_tokens([linker, "--manifest", ci_m, "--out-elf", ci_e, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], ["Unbound"], "Phase21 XAO colon-injection blocked"), (lambda eh: (eh if al_truthy(eh) else xat_call_ok(hj_e, "main", "6", "Phase21 XAO public helper not hijacked by private")))(xat_expect_ok_tokens([linker, "--manifest", hj_m, "--out-elf", hj_e, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], ["Built "], "Phase21 XAO public-wins mg-alias build")), xat_expect_fail_tokens([linker, "--manifest", ub_m, "--out-elf", ub_e, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], ["Unclosed"], "Phase21 XAO unbalanced unit paren rejected"), (lambda em: (em if al_truthy(em) else xat_call_ok(mh_e1, "main", "42", "Phase21 XAO mod-helper calling priv-mac run")))(xat_expect_ok_tokens([linker, "--manifest", mh_m1, "--out-elf", mh_e1, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], ["Built "], "Phase21 XAO mod-helper calling priv-mac build")), xat_expect_fail_tokens([linker, "--manifest", mh_m2, "--out-elf", mh_e2, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], ["Unbound"], "Phase21 XAO generated unexported mod-mac blocked"), (lambda epm: (epm if al_truthy(epm) else xat_call_ok(pmh_e, "main", "(15)", "Phase21 XAO helper-only mod priv-mac run")))(xat_expect_ok_tokens([linker, "--manifest", pmh_m, "--out-elf", pmh_e, "--compiler", comp, "--cache-dir", c2, "--workers", "2"], ["Built "], "Phase21 XAO helper-only mod priv-mac build"))]))])

# Execute Phase 21 checks covering deterministic `map-keys`, sandbox fuel/memory metering, 100k-key scaling, shadowing, `->>`, formatter CLI, `defmacro`, and hash seeding.
# !caps: (!io !fs !net !exec)
def xat_run_phase21_body(dm, cfg, td):
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    lp = xat_path_join(td, "p21_a.aln")
    bp1 = xat_path_join(td, "p21_a_o1")
    bp2 = xat_path_join(td, "p21_a_o2")
    _w = write_file(lp, xat_p21_src())
    ce = xat_first_err([xat_dm_compile_elf(dm, comp, lp, bp1, None, "Phase21 -O1"), xat_dm_compile_elf(dm, comp, lp, bp2, True, "Phase21 -O2")])
    if (not (ce is None)):
        return ce
    else:
        return xat_first_err([xat_p19_run_calls(comp, bp1, bp2, lp, xat_p21_calls()), xat_p21_repeat(bp1, xat_p21_calls(), 3), (None if al_equal(eval_bin, "") else xat_p21_eval_calls(eval_bin, lp, xat_p21_calls())), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-sb", "#(ok (-7 10 \"a\" \"b\" \"c\" q))", "Phase21 sandbox map-keys order"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-fuel-len", "#(ok 300)", "Phase21 sandbox fuel baseline"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-fuel-keys", "#(err \"Sandbox fuel limit exceeded\")", "Phase21 sandbox map-keys sort is fuel-metered"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-mem-len", "#(ok 300)", "Phase21 sandbox memory baseline"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-mem-keys", "#(err \"Sandbox memory limit exceeded\")", "Phase21 sandbox map-keys sort is memory-metered"), xat_cmd_call_ok("/usr/bin/timeout", "120", bp1, "p21-big", "(100000 t t)", "Phase21 100k keys -O1"), xat_cmd_call_ok("/usr/bin/timeout", "120", bp2, "p21-big", "(100000 t t)", "Phase21 100k keys -O2"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-sb-shadow", "#(ok (\"a\" \"b\" \"c\"))", "Phase21 sandbox map-keys with user-shadowed reverse/get"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-fuel-sort", "#(err \"Sandbox fuel limit exceeded\")", "Phase21 sandbox sort charges fuel"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-fuel-sort-ok", "#(ok 300)", "Phase21 sandbox sort within fuel"), xat_cmd_call_ok(comp, "--jit-aln", lp, "p21-fuel-str-bypass", "#(err \"Sandbox fuel limit exceeded\")", "Phase21 sandbox shared-prefix string sort is fuel-metered"), xat_p21_shadow_run(dm, comp, td), xat_p21_thread_run(dm, comp, eval_bin, td), xat_p21_fmt_cli_run(cfg.get("cli"), td), xat_p21_defmacro_run(dm, cfg, td), xat_p21_seed_check(bp1)])

# Phase 21: run canonical `map-keys` parity/repeat/seed/sandbox checks, stdlib shadowing, `->>`, `--fmt` CLI, and full `defmacro`/XAO suites.
# !caps: (!io !fs !net !exec !try)
def xat_run_phase21(cfg, td):
    t0 = sys_time_ns()
    dm = xat_dm_start(cfg.get("compiler"), td, "p21")
    tr = xa_try((lambda : xat_run_phase21_body(dm, cfg, td)))
    _st = xat_dm_stop(dm)
    e = (al_at(tr, 1) if (vecp(tr) and al_eq(al_at(tr, 0), sym("ok"))) else ("Phase21 exception: " + str(al_at(tr, 1))))
    if (not (e is None)):
        return e
    else:
        print(("  [PASS] Phase 21 (" + str(xat_ms_since(t0)) + " ms): " + "canonical map-keys order (mixed/nested/map keys, 200000-deep lists, 20000-deep maps)+builtin-shadowing immunity+slice/f64 key speed+3 repeated runs+-O1/-O2/GC64K/JIT/evaluator parity+" + "sandbox order/fuel/memory metering+100k keys+per-process random hash seed OK"))
        return None

# Return the first line of a string with trailing LF/CR stripped.
def xat_first_line(s):
    nl = string_find(s, "\n", 0)
    if (nl < 0):
        return xat_rstrip_nl(s)
    else:
        return xat_rstrip_nl(al_sub(s, 0, nl))

# Return the first stdout line of a subprocess result, falling back to stderr when stdout is empty.
def xat_rg_out_line(res):
    o = xat_first_line(head(tail(res)))
    if (al_len(o) > 0):
        return o
    else:
        return xat_first_line(nth(2, res))

# Invoke the compiler for a regression corpus case and return the raw `sys-exec` tuple.
# !caps: !exec
def xat_rg_compile(comp, entry, lp, bp):
    return sys_exec([comp, "--call", entry, "--aln-file-arg", lp, "--out-elf", bp], "")

# Compile must fail (rc != 0) and mention `sub` in stdout+stderr.
# !caps: !exec
def xat_rg_expect_cerr(comp, entry, lp, bp, sub, label):
    r = xat_rg_compile(comp, entry, lp, bp)
    comb = (head(tail(r)) + nth(2, r))
    if al_num_eq(head(r), 0):
        return (label + " expected compile failure containing '" + sub + "' but compilation succeeded")
    elif al_truthy(xat_contains(comb, sub)):
        return None
    else:
        return (label + " compile failed without '" + sub + "': " + xat_trunc(comb, 200))

# The evaluator must reject the program (rc != 0) with `sub` in stdout+stderr.
# !caps: !exec
def xat_rg_expect_eval_cerr(argv, sub, label):
    r = sys_exec(argv, "")
    comb = (head(tail(r)) + nth(2, r))
    if al_num_eq(head(r), 0):
        return (label + " expected evaluator rejection containing '" + sub + "' but it succeeded")
    elif al_truthy(xat_contains(comb, sub)):
        return None
    else:
        return (label + " evaluator rejected without '" + sub + "': " + xat_trunc(comb, 200))

# Value cases require rc 0; cases expecting a "LispError:" line require rc != 0.
# !caps: !exec
def xat_rg_expect_line(argv, exp, label):
    r = sys_exec(argv, "")
    got = xat_rg_out_line(r)
    want_err = xat_startswith(exp, "LispError:")
    if (not al_equal(got, exp)):
        return (label + " expected '" + xat_trunc(exp, 160) + "' got '" + xat_trunc(got, 160) + "' rc=" + str(head(r)))
    elif ((not al_truthy(want_err)) and (not al_num_eq(head(r), 0))):
        return (label + " printed the expected line but exited rc=" + str(head(r)) + " (value cases require rc 0)")
    elif (al_truthy(want_err) and al_num_eq(head(r), 0)):
        return (label + " expected a runtime error but exited rc=0")
    else:
        return None

# Compile a regression case to an ELF binary and verify its `main` output line (optionally under 64KB GC).
# !caps: !exec
def xat_rg_run_compiled(comp, bin, entry, lp, bp, exp, label, gc):
    ce = xat_compile_elf(comp, entry, lp, bp, label)
    if (not (ce is None)):
        return ce
    else:
        return xat_rg_expect_line(([bp, "--gc-size", "65536", "--call", "main"] if al_truthy(gc) else [bp, "--call", "main"]), exp, label)

# Format one executed case/mode result as (err . log-line).
def xat_rg_note_line(name, mode, e):
    return cons(e, ("    regress " + name + " [" + mode + "] " + ("ok" if (e is None) else ("FAIL: " + xat_trunc(xat_first_line(e), 220)))))

# Combine per-mode `(err . log-line)` results into `(first-err . ordered-log-lines)`.
def xat_rg_collect_loop(rs, errs, logs):
    if (rs is None):
        return cons(xat_first_err(reverse(errs)), reverse(logs))
    else:
        r = head(rs)
        if (r is None):
            return xat_rg_collect_loop(tail(rs), errs, logs)
        else:
            return xat_rg_collect_loop(tail(rs), cons(head(r), errs), cons(tail(r), logs))

# Classify whether a regression mode token is one of the four AIR/AArch64 parity modes (`air`, `air-o2`, `m4b`, `a64`).
def xat_rg_air_mode_p(m):
    return (al_equal(m, "air") or (al_equal(m, "air-o2") or (al_equal(m, "m4b") or al_equal(m, "a64"))))

# Return the default list of all four AIR/AArch64 parity modes.
def xat_rg_air_modes():
    return ["air", "air-o2", "m4b", "a64"]

# Check whether a regression header explicitly names any AIR/AArch64 mode.
def xat_rg_any_air(modes):
    if (modes is None):
        return None
    elif al_truthy(xat_rg_air_mode_p(head(modes))):
        return True
    else:
        return xat_rg_any_air(tail(modes))

# Remove the `noair` opt-out pseudo-token from a parsed regression mode list.
def xat_rg_drop_noair(modes, acc):
    if (modes is None):
        return reverse(acc)
    elif al_equal(head(modes), "noair"):
        return xat_rg_drop_noair(tail(modes), acc)
    else:
        return xat_rg_drop_noair(tail(modes), cons(head(modes), acc))

# Effective mode list: explicit AIR tokens win; `noair` removes the implied ones.
def xat_rg_effective_modes(modes):
    legacy_compiled = al_or(xat_rg_has(modes, "o1"), lambda: al_or(xat_rg_has(modes, "o2"), lambda: xat_rg_has(modes, "gc64k")))
    if al_truthy(xat_rg_any_air(modes)):
        return xat_rg_drop_noair(modes, None)
    elif al_truthy(xat_rg_has(modes, "noair")):
        return xat_rg_drop_noair(modes, None)
    elif al_truthy(legacy_compiled):
        return append(modes, xat_rg_air_modes())
    else:
        return modes

# Split off the first whitespace-delimited token from a `KNOWN_AIR_DIVERGENCES` line.
def xat_rg_tok(s):
    tt = xat_trim(s)
    sp = string_find(tt, " ", 0)
    if (sp < 0):
        return cons(tt, "")
    else:
        return cons(al_sub(tt, 0, sp), xat_trim(al_sub(tt, al_wrap((sp + 1)), al_len(tt))))

# Parse KNOWN_AIR_DIVERGENCES text -> list of (case mode id).
def xat_rg_known_parse_loop(lines, acc):
    if (lines is None):
        return reverse(acc)
    else:
        ln = xat_trim(head(lines))
        if (al_equal(ln, "") or al_num_eq(al_at(ln, 0), 35)):
            return xat_rg_known_parse_loop(tail(lines), acc)
        else:
            a = xat_rg_tok(ln)
            b = xat_rg_tok(tail(a))
            c = xat_rg_tok(tail(b))
            return xat_rg_known_parse_loop(tail(lines), cons([head(a), head(b), head(c)], acc))

# Load and parse `<regress-dir>/KNOWN_AIR_DIVERGENCES` if present.
# !caps: !fs
def xat_rg_known_all(dir):
    kp = xat_path_join(dir, "KNOWN_AIR_DIVERGENCES")
    if al_truthy(xat_stat_exists(kp)):
        txt = read_file(kp)
        return xat_rg_known_parse_loop(xat_split_lines_loop(txt, 0, al_len(txt), None), None)
    else:
        return None

# (mode . id) entries of the known list for one case.
def xat_rg_known_for(all, name, acc):
    if (all is None):
        return reverse(acc)
    elif al_equal(head(head(all)), name):
        return xat_rg_known_for(tail(all), name, cons(cons(nth(1, head(all)), nth(2, head(all))), acc))
    else:
        return xat_rg_known_for(tail(all), name, acc)

# Look up the documented finding ID for a given mode in a case's known-divergences alist.
def xat_rg_known_id(known, mode):
    if (known is None):
        return None
    elif al_equal(head(head(known)), mode):
        return tail(head(known))
    else:
        return xat_rg_known_id(tail(known), mode)

# Malformed / stale entry check for one case: every listed mode must be a valid AIR mode with an id,
# and must be one the case actually runs.
def xat_rg_known_stale(known, modes, name):
    if (known is None):
        return None
    elif (not al_truthy(xat_rg_air_mode_p(head(head(known))))):
        return ("regress " + name + ": KNOWN_AIR_DIVERGENCES has bad mode '" + xat_trunc(head(head(known)), 40) + "'")
    elif al_equal(tail(head(known)), ""):
        return ("regress " + name + " [" + head(head(known)) + "]: KNOWN_AIR_DIVERGENCES entry has no finding id")
    elif (not al_truthy(xat_rg_has(modes, head(head(known))))):
        return ("regress " + name + " [" + head(head(known)) + "]: stale KNOWN_AIR_DIVERGENCES entry (mode not run for this case)")
    else:
        return xat_rg_known_stale(tail(known), modes, name)

# Build the compiler invocation argv for an AIR/AArch64 regression mode (`air`, `air-o2`, `m4b`, `a64`).
def xat_rg_air_argv(comp, mode, lp, bp):
    if al_equal(mode, "air"):
        return [comp, "--call", "xa-compile-air-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp]
    elif al_equal(mode, "air-o2"):
        return [comp, "--call", "xa-compile-air-to-elf-full", "--aln-file-arg", lp, "--args", "(\"all\" nil t t nil nil)", "--out-elf", bp]
    elif al_equal(mode, "m4b"):
        return [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", lp, "--out-elf", bp]
    else:
        return [comp, "--call", "xa-compile-air-a64-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp]

# Wrap an argv with `/usr/bin/timeout -k 5 <secs>` so hanging regression cases fail bounded.
def xat_rg_timeout(secs, argv):
    return cons("/usr/bin/timeout", cons("-k", cons("5", cons(secs, argv))))

# One AIR-mode run: compile via the same compiler entry the CLI uses for that backend, then run
# (a64: under qemu-aarch64). Unlinks bp immediately after execution. Returns nil on success, else an error string.
# !caps: (!fs !exec)
def xat_rg_run_air(comp, qemu, mode, name, lp, bp, exp, cerr, sub):
    label = ("regress " + name + " [" + mode + "]")
    r = sys_exec(xat_rg_timeout("300", xat_rg_air_argv(comp, mode, lp, bp)), "")
    comb = (head(tail(r)) + nth(2, r))
    err = (((label + " expected compile failure containing '" + sub + "' but compilation succeeded") if al_num_eq(head(r), 0) else (None if al_truthy(xat_contains(comb, sub)) else (label + " compile failed without '" + sub + "': " + xat_trunc(comb, 200)))) if al_truthy(cerr) else ((label + " compile failed rc=" + str(head(r)) + ": " + xat_trunc(comb, 200)) if (not al_num_eq(head(r), 0)) else xat_rg_expect_line(xat_rg_timeout("120", ([qemu, bp, "--call", "main"] if al_equal(mode, "a64") else [bp, "--call", "main"])), exp, label)))
    xat_safe_unlink(bp)
    return err

# (err . log-line) for one AIR mode, applying the known-divergence list. nil = not run.
# !caps: (!fs !exec)
def xat_rg_air_result(comp, qemu, mode, name, lp, bp, exp, cerr, sub, known):
    if (al_equal(mode, "a64") and al_equal(qemu, "")):
        return None
    else:
        e = xat_rg_run_air(comp, qemu, mode, name, lp, bp, exp, cerr, sub)
        kid = xat_rg_known_id(known, mode)
        if (kid is None):
            return xat_rg_note_line(name, mode, e)
        elif (e is None):
            return cons(("regress " + name + " [" + mode + "] [FIXED-KNOWN] " + kid + ": now passes; remove it from KNOWN_AIR_DIVERGENCES"), ("    [FIXED-KNOWN] regress " + name + " [" + mode + "] " + kid))
        else:
            return cons(None, ("    [KNOWN] regress " + name + " [" + mode + "] " + kid + ": " + xat_trunc(e, 110)))

# Filter a case's effective mode list down to only its AIR/AArch64 modes.
def xat_rg_air_filter(modes, acc):
    if (modes is None):
        return reverse(acc)
    elif al_truthy(xat_rg_air_mode_p(head(modes))):
        return xat_rg_air_filter(tail(modes), cons(head(modes), acc))
    else:
        return xat_rg_air_filter(tail(modes), acc)

# Count "[KNOWN]" lines while printing.
# !caps: !io
def xat_rg_print_lines(lines, kn):
    if (lines is None):
        return kn
    else:
        print(head(lines))
        return xat_rg_print_lines(tail(lines), (al_wrap((kn + 1)) if al_truthy(xat_contains(head(lines), "[KNOWN]")) else kn))

# Lexicographically compare two strings byte-by-byte for deterministic corpus ordering.
def xat_str_lt_loop(a, b, idx, na, nb):
    if (idx >= na):
        return al_bool((na < nb))
    elif (idx >= nb):
        return None
    elif (al_at(a, idx) < al_at(b, idx)):
        return True
    elif (al_at(a, idx) > al_at(b, idx)):
        return None
    else:
        return xat_str_lt_loop(a, b, al_wrap((idx + 1)), na, nb)

# Strict lexicographic string less-than comparator.
def xat_str_lt(a, b):
    return xat_str_lt_loop(a, b, 0, al_len(a), al_len(b))

# Insert one string into an already-sorted list (insertion sort step).
def xat_insert_str(x, xs, acc):
    if (xs is None):
        return xat_rev_prepend(acc, [x])
    elif al_truthy(xat_str_lt(x, head(xs))):
        return xat_rev_prepend(acc, cons(x, xs))
    else:
        return xat_insert_str(x, tail(xs), cons(head(xs), acc))

# Sort a list of corpus filenames lexicographically via insertion sort.
def xat_sort_strs_loop(xs, sorted):
    if (xs is None):
        return sorted
    else:
        return xat_sort_strs_loop(tail(xs), xat_insert_str(head(xs), sorted, None))

# Return a sorted copy of a string list for deterministic parallel regression reporting.
def xat_sort_strs(xs):
    return xat_sort_strs_loop(xs, None)

# Validate a regression header mode token (`o1`, `o2`, `gc64k`, `eval`, `air`, `air-o2`, `m4b`, `a64`, `noair`).
def xat_rg_mode_valid(m):
    return (True if al_equal(m, "o1") else (True if al_equal(m, "o2") else (True if al_equal(m, "gc64k") else (True if al_equal(m, "eval") else al_or(xat_rg_air_mode_p(m), lambda: al_equal(m, "noair"))))))

# Strict parse of "a,b,c": returns (err . modes); err non-nil on empty/unknown token or no mode.
def xat_rg_modes_loop(s, acc):
    c = string_find(s, ",", 0)
    tok = xat_trim((s if (c < 0) else al_sub(s, 0, c)))
    if (not al_truthy(xat_rg_mode_valid(tok))):
        return cons(("unknown or empty mode '" + xat_trunc(tok, 40) + "' (valid: o1,o2,gc64k,eval,air,air-o2,m4b,a64,noair, lowercase)"), None)
    elif (c < 0):
        return cons(None, reverse(cons(tok, acc)))
    else:
        return xat_rg_modes_loop(al_sub(s, al_wrap((c + 1)), al_len(s)), cons(tok, acc))

# Check whether a specific mode token is present in a regression case's mode list.
def xat_rg_has(modes, m):
    if (modes is None):
        return None
    elif al_equal(head(modes), m):
        return True
    else:
        return xat_rg_has(tail(modes), m)

# Filter a directory listing down to `.aln` regression case filenames.
def xat_rg_collect_files(files, acc):
    if (files is None):
        return reverse(acc)
    else:
        f = head(files)
        if (al_truthy(xat_endswith(f, ".aln")) and (al_len(f) > 4)):
            return xat_rg_collect_files(tail(files), cons(f, acc))
        else:
            return xat_rg_collect_files(tail(files), acc)

# Index KNOWN_AIR_DIVERGENCES once into a HAMT map: case-name -> list of (mode . id).
def xat_rg_known_index_loop(all, m):
    if (all is None):
        return m
    else:
        ent = head(all)
        cname = head(ent)
        pair = cons(nth(1, ent), nth(2, ent))
        prev = m.get(cname)
        return xat_rg_known_index_loop(tail(all), map_put(m, cname, cons(pair, (None if (prev is None) else prev))))

# Reverse each bucket of expected known-failure annotations in `m` back to declaration order.
def xat_rg_known_rev_map(ks, m):
    if (ks is None):
        return m
    else:
        k = head(ks)
        return xat_rg_known_rev_map(tail(ks), map_put(m, k, reverse(m.get(k))))

# Index the regression suite's known-failure list by test name for fast per-case lookup.
def xat_rg_known_map(all):
    m0 = xat_rg_known_index_loop(all, {})
    return xat_rg_known_rev_map(map_keys(m0), m0)

# The corpus is a required in-repo test input: missing dir or zero cases is a FAIL.
# Known-divergence list sanity: every entry must name an existing case.
# !caps: !fs
def xat_rg_known_check_loop(all, dir, acc):
    if (all is None):
        return acc
    elif al_truthy(xat_stat_exists(xat_path_join(dir, (head(head(all)) + ".aln")))):
        return xat_rg_known_check_loop(tail(all), dir, acc)
    else:
        return xat_rg_known_check_loop(tail(all), dir, (acc + ("" if al_equal(acc, "") else "\n") + "KNOWN_AIR_DIVERGENCES: unknown case '" + xat_trunc(head(head(all)), 60) + "'"))

# Validate that every test referenced in the known-failure table still exists on disk under `dir`, returning `nil` if all exist.
# !caps: !fs
def xat_rg_known_check_list(all, dir):
    r = xat_rg_known_check_loop(all, dir, "")
    if al_equal(r, ""):
        return None
    else:
        return r

# Detect potentially heavy regression cases (large source or >=10000 loop/size literals) for LPT front-loading.
def xat_rg_heavy_src_p(src):
    return (al_bool((al_len(src) >= 1200)) or al_bool((string_find(src, "0000", 0) >= 0)))

# Prepend a unit onto bucket index `bidx` of the 14-slot LPT bucket vector.
def xat_rg_push_bkt(bkts, bidx, unit):
    return map_put(bkts, bidx, cons(unit, al_at(bkts, bidx)))

# Flatten the 14-slot LPT bucket vector (0..13, heaviest first) into one ordered work-unit list.
def xat_rg_flatten_bkts(bkts, idx, acc):
    if (idx < 0):
        return acc
    else:
        return xat_rg_flatten_bkts(bkts, al_wrap((idx - 1)), xat_rev_prepend(al_at(bkts, idx), acc))

# Build work units for one case across 14 LPT priority buckets (heavy eval/a64/air/air-o2/m4b/o2/leg first, then normal, with fast eval last).
# Unit vector layout: #(rg uid kind name lp exp cerr sub modes known)
# !caps: !fs
def xat_rg_prepare_loop(files, dir, kmap, qemu, specs_rev, bkts):
    if (files is None):
        return (reverse(specs_rev), xat_rg_flatten_bkts(bkts, 13, None))
    else:
        f = head(files)
        name = al_sub(f, 0, al_wrap((al_len(f) - 4)))
        lp = xat_path_join(dir, f)
        ep = xat_path_join(dir, (name + ".expected"))
        src = read_file(lp)
        hdr = xat_first_line(src)
        if (not al_truthy(xat_startswith(hdr, ";; regress:"))):
            pe = ("regress " + name + ": first line must be ';; regress: modes=o1,o2,gc64k,eval' (got '" + xat_trunc(hdr, 80) + "')")
            return xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons([f, name, lp, None, "", None, "", None, pe], specs_rev), bkts)
        elif (not al_truthy(xat_stat_exists(ep))):
            pe = ("regress " + name + ": missing " + name + ".expected")
            return xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons([f, name, lp, None, "", None, "", None, pe], specs_rev), bkts)
        else:
            mpos = string_find(hdr, "modes=", 0)
            mres = xat_rg_modes_loop(("o1,o2,gc64k,eval" if (mpos < 0) else al_sub(hdr, al_wrap((mpos + 6)), al_len(hdr))), None)
            exp = xat_first_line(read_file(ep))
            if (not (head(mres) is None)):
                pe = ("regress " + name + ": bad header modes: " + head(mres))
                return xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons([f, name, lp, None, exp, None, "", None, pe], specs_rev), bkts)
            elif (tail(mres) is None):
                pe = ("regress " + name + ": no modes would execute")
                return xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons([f, name, lp, None, exp, None, "", None, pe], specs_rev), bkts)
            else:
                modes = xat_rg_effective_modes(tail(mres))
                known = (lambda kv: (None if (kv is None) else kv))(kmap.get(name))
                stale = xat_rg_known_stale(known, modes, name)
                cerr = xat_startswith(exp, "COMPILE-ERROR:")
                sub = (xat_trim(al_sub(exp, 14, al_len(exp))) if al_truthy(cerr) else "")
                if (not (stale is None)):
                    return xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons([f, name, lp, modes, exp, cerr, sub, known, stale], specs_rev), bkts)
                else:
                    spec = [f, name, lp, modes, exp, cerr, sub, known, None]
                    heavy = (xat_rg_heavy_src_p(src) if (not al_truthy(cerr)) else None)
                    has_leg = al_or(xat_rg_has(modes, "o1"), lambda: xat_rg_has(modes, "gc64k"))
                    b1 = (xat_rg_push_bkt(bkts, (0 if al_truthy(heavy) else 13), [sym("rg"), (name + ":eval"), sym("eval"), name, lp, exp, cerr, sub, modes, known]) if al_truthy(xat_rg_has(modes, "eval")) else bkts)
                    b2 = (xat_rg_push_bkt(b1, (1 if al_truthy(heavy) else 7), [sym("rg"), (name + ":a64"), sym("a64"), name, lp, exp, cerr, sub, modes, known]) if (al_truthy(xat_rg_has(modes, "a64")) and (not al_equal(qemu, ""))) else b1)
                    b3 = (xat_rg_push_bkt(b2, (2 if al_truthy(heavy) else 8), [sym("rg"), (name + ":air"), sym("air"), name, lp, exp, cerr, sub, modes, known]) if al_truthy(xat_rg_has(modes, "air")) else b2)
                    b4 = (xat_rg_push_bkt(b3, (3 if al_truthy(heavy) else 9), [sym("rg"), (name + ":air-o2"), sym("air-o2"), name, lp, exp, cerr, sub, modes, known]) if al_truthy(xat_rg_has(modes, "air-o2")) else b3)
                    b5 = (xat_rg_push_bkt(b4, (4 if al_truthy(heavy) else 10), [sym("rg"), (name + ":m4b"), sym("m4b"), name, lp, exp, cerr, sub, modes, known]) if al_truthy(xat_rg_has(modes, "m4b")) else b4)
                    b6 = (xat_rg_push_bkt(b5, (5 if al_truthy(heavy) else 11), [sym("rg"), (name + ":o2"), sym("o2"), name, lp, exp, cerr, sub, modes, known]) if al_truthy(xat_rg_has(modes, "o2")) else b5)
                    b7 = (xat_rg_push_bkt(b6, (6 if al_truthy(heavy) else 12), [sym("rg"), (name + ":leg"), sym("leg"), name, lp, exp, cerr, sub, modes, known]) if al_truthy(has_leg) else b6)
                    return xat_rg_prepare_loop(tail(files), dir, kmap, qemu, cons(spec, specs_rev), b7)

# Prepare Phase 23 corpus once: returns #(err msg) or #(ok case-specs units qemu kerr).
# !caps: (!fs !exec)
def xat_rg_prepare(cfg, td):
    dir = cfg.get("regress-dir")
    if (sys_stat(dir) is None):
        return [sym("err"), ("Regress: corpus directory '" + dir + "' missing (required in-repo test input)")]
    else:
        qemu = xat_which("qemu-aarch64")
        known_all = xat_rg_known_all(dir)
        kerr = xat_rg_known_check_list(known_all, dir)
        kmap = xat_rg_known_map(known_all)
        entries = sys_readdir(dir)
        sorted = xat_sort_strs(xat_rg_collect_files(entries, None))
        if (sorted is None):
            return [sym("err"), (("Regress: 0 cases found in '" + dir + "' (empty corpus is a failure)") if (kerr is None) else kerr)]
        else:
            specs, units = xat_rg_prepare_loop(sorted, dir, kmap, qemu, None, [None, None, None, None, None, None, None, None, None, None, None, None, None, None])
            return [sym("ok"), specs, units, qemu, kerr]

# Verify that an expected-compile-error regression case actually failed compilation and emitted the required substring `sub`.
def xat_rg_check_cerr_res(ok, comb, sub, label):
    if al_truthy(ok):
        return (label + " expected compile failure containing '" + sub + "' but compilation succeeded")
    elif al_truthy(xat_contains(comb, sub)):
        return None
    else:
        return (label + " compile failed without '" + sub + "': " + xat_trunc(comb, 200))

# Execute the standalone eval regression unit for one case without requiring a compiler daemon.
# !caps: (!fs !exec)
def xat_rg_exec_eval(eval_bin, name, lp, exp, cerr, sub):
    return [cons("eval", xat_rg_note_line(name, "eval", (("regress " + name + " eval: alien-eval binary '" + eval_bin + "' not found (part of the toolchain; cannot skip)") if (al_equal(eval_bin, "") or (xat_stat_exists(eval_bin) is None)) else (xat_rg_expect_eval_cerr([eval_bin, "--eval-file", lp, "--call", "main"], sub, ("regress " + name + " eval")) if al_truthy(cerr) else xat_rg_expect_line([eval_bin, "--eval-file", lp, "--call", "main"], exp, ("regress " + name + " eval"))))))]

# Execute the legacy unit (o1 + gc64k sharing ONE O1 compile).
# Returns (values pairs dm-healthy).
# !caps: (!fs !net !exec)
def xat_rg_exec_leg(dm, comp, td, name, lp, exp, cerr, sub, modes):
    m_o1 = xat_rg_has(modes, "o1")
    m_gc = xat_rg_has(modes, "gc64k")
    b1 = xat_path_join(td, ("rg_" + name + "_o1"))
    if (al_truthy(m_o1) or al_truthy(m_gc)):
        ok0, comb0, dmh = xat_dm_compile_ex(dm, comp, lp, b1, None)
        ok1, comb1 = (xat_dm_cold_compile(comp, lp, b1, None) if (al_truthy(cerr) and (not al_truthy(ok0)) and (not (dm is None)) and (not al_truthy(xat_contains(comb0, sub)))) else (ok0, comb0))
        r_o1 = (cons("o1", xat_rg_note_line(name, "O1", (xat_rg_check_cerr_res(ok1, comb1, sub, ("regress " + name + " -O1")) if al_truthy(cerr) else (("regress " + name + " -O1 failed: " + xat_trunc(comb1, 240)) if (not al_truthy(ok1)) else xat_rg_expect_line([b1, "--call", "main"], exp, ("regress " + name + " -O1")))))) if al_truthy(m_o1) else None)
        r_gc = (cons("gc64k", xat_rg_note_line(name, "GC64K", (xat_rg_check_cerr_res(ok1, comb1, sub, ("regress " + name + " GC64K")) if al_truthy(cerr) else (("regress " + name + " GC64K failed: " + xat_trunc(comb1, 240)) if (not al_truthy(ok1)) else xat_rg_expect_line([b1, "--gc-size", "65536", "--call", "main"], exp, ("regress " + name + " GC64K")))))) if al_truthy(m_gc) else None)
        xat_safe_unlink(b1)
        acc1 = (None if (r_gc is None) else [r_gc])
        return ((acc1 if (r_o1 is None) else cons(r_o1, acc1)), dmh)
    else:
        return (None, al_bool((not (dm is None))))

# Compile and execute one regression case in `-O2` mode (using the daemon with cold-compile fallback on error-text mismatches) and clean up the binary.
# !caps: (!fs !net !exec)
def xat_rg_exec_o2(dm, comp, td, name, lp, exp, cerr, sub):
    b2 = xat_path_join(td, ("rg_" + name + "_o2"))
    ok0, comb0, dmh = xat_dm_compile_ex(dm, comp, lp, b2, True)
    ok2, comb2 = (xat_dm_cold_compile(comp, lp, b2, True) if (al_truthy(cerr) and (not al_truthy(ok0)) and (not (dm is None)) and (not al_truthy(xat_contains(comb0, sub)))) else (ok0, comb0))
    e2 = (xat_rg_check_cerr_res(ok2, comb2, sub, ("regress " + name + " -O2")) if al_truthy(cerr) else (("regress " + name + " -O2 failed: " + xat_trunc(comb2, 240)) if (not al_truthy(ok2)) else xat_rg_expect_line([b2, "--call", "main"], exp, ("regress " + name + " -O2"))))
    xat_safe_unlink(b2)
    return ([cons("o2", xat_rg_note_line(name, "O2", e2))], dmh)

# Map an internal regression work-unit kind symbol (`'air`, `'air-o2`, `'m4b`, or AArch64) to its mode label string.
def xat_rg_kind_to_air_mode(kind):
    if al_eq(kind, sym("air")):
        return "air"
    elif al_eq(kind, sym("air-o2")):
        return "air-o2"
    elif al_eq(kind, sym("m4b")):
        return "m4b"
    else:
        return "a64"

# Return true when a regression work unit (`'leg` or `'o2`) benefits from a warm x86-64 compiler daemon.
def xat_rg_unit_needs_dm_p(unit):
    k = al_at(unit, 2)
    return (al_eq(k, sym("leg")) or al_eq(k, sym("o2")))

# Execute one regress work unit; returns (cons pairs dm-healthy).
# !caps: (!fs !net !exec)
def xat_rg_exec_unit(dm, comp, eval_bin, qemu, td, unit):
    kind = al_at(unit, 2)
    name = al_at(unit, 3)
    lp = al_at(unit, 4)
    exp = al_at(unit, 5)
    cerr = al_at(unit, 6)
    sub = al_at(unit, 7)
    modes = al_at(unit, 8)
    known = al_at(unit, 9)
    if al_eq(kind, sym("eval")):
        return cons(xat_rg_exec_eval(eval_bin, name, lp, exp, cerr, sub), al_bool((not (dm is None))))
    elif al_eq(kind, sym("leg")):
        ps, h = xat_rg_exec_leg(dm, comp, td, name, lp, exp, cerr, sub, modes)
        return cons(ps, h)
    elif al_eq(kind, sym("o2")):
        ps, h = xat_rg_exec_o2(dm, comp, td, name, lp, exp, cerr, sub)
        return cons(ps, h)
    else:
        m = xat_rg_kind_to_air_mode(kind)
        bp = xat_path_join(td, ("rg_" + name + "_" + m))
        r = xat_rg_air_result(comp, qemu, m, name, lp, bp, exp, cerr, sub, known)
        return cons((None if (r is None) else [cons(m, r)]), al_bool((not (dm is None))))

# Record per-mode `(mode . result)` pairs from a completed regression unit into `res-map` keyed by `<name>:<mode>`.
def xat_rg_store_pairs(res_map, name, pairs):
    if (pairs is None):
        return res_map
    else:
        p = head(pairs)
        return xat_rg_store_pairs(map_put(res_map, (name + ":" + head(p)), tail(p)), name, tail(pairs))

# Synthesize failure result pairs for every mode owned by a regression unit when a worker crashes before returning results.
def xat_rg_unit_fail_pairs(unit, msg):
    kind = al_at(unit, 2)
    modes = al_at(unit, 8)
    if al_eq(kind, sym("eval")):
        return [cons("eval", cons(msg, None))]
    elif al_eq(kind, sym("leg")):
        b = ([cons("gc64k", cons(msg, None))] if al_truthy(xat_rg_has(modes, "gc64k")) else None)
        if al_truthy(xat_rg_has(modes, "o1")):
            return cons(cons("o1", cons(msg, None)), b)
        else:
            return b
    elif al_eq(kind, sym("o2")):
        return [cons("o2", cons(msg, None))]
    else:
        return [cons(xat_rg_kind_to_air_mode(kind), cons(msg, None))]

# Serial execution of all regress units with one warm daemon.
# !caps: (!fs !net !exec)
def xat_rg_serial_loop(units, dm, comp, eval_bin, qemu, td, res_map):
    if (units is None):
        xat_dm_stop(dm)
        return res_map
    else:
        u = head(units)
        r = xat_rg_exec_unit(dm, comp, eval_bin, qemu, td, u)
        dm2 = (dm if al_truthy(tail(r)) else None)
        return xat_rg_serial_loop(tail(units), dm2, comp, eval_bin, qemu, td, xat_rg_store_pairs(res_map, al_at(u, 3), head(r)))

# Parallel worker for standalone Phase 23 (`--only 23` / `--phases 23`).
# Lazily starts one private warm compiler daemon on its first legacy/o2 unit and stops it on nil.
# Actor worker executing regression cases on demand inside `xa-try` and sending results back to the pool.
# !caps: (!actors !fs !net !exec !try)
def xat_rg_worker(parent, wid, comp, eval_bin, qemu, td, dm, dm_tried):
    msg = recv()
    if (msg is None):
        xat_dm_stop(dm)
        return None
    else:
        need_dm = ((xat_rg_unit_needs_dm_p(msg) if (not al_truthy(dm_tried)) else None) if (dm is None) else None)
        dm2 = (xat_dm_start(comp, td, ("rg" + str(wid))) if al_truthy(need_dm) else dm)
        tried2 = (True if al_truthy(need_dm) else dm_tried)
        name = al_at(msg, 3)
        tr = xa_try((lambda : xat_rg_exec_unit(dm2, comp, eval_bin, qemu, td, msg)))
        ok_p = (vecp(tr) and al_eq(al_at(tr, 0), sym("ok")))
        pairs = (head(al_at(tr, 1)) if al_truthy(ok_p) else xat_rg_unit_fail_pairs(msg, ("regress " + name + ": worker exception: " + str(al_at(tr, 1)))))
        dm3 = (dm2 if (al_truthy(ok_p) and al_truthy(tail(al_at(tr, 1)))) else ((xat_dm_stop(dm2) if (not al_truthy(ok_p)) else None), None)[-1])
        send(parent, [sym("rg-ok"), self(), name, pairs])
        return xat_rg_worker(parent, wid, comp, eval_bin, qemu, td, dm3, tried2)

# Spawn and monitor `n` regression worker actors for the parallel regression runner.
# !caps: (!actors !fs !net !exec !try)
def xat_rg_spawn_workers(parent, comp, eval_bin, qemu, td, n, acc):
    if (n <= 0):
        return acc
    else:
        pid = spawn(xat_rg_worker, [parent, n, comp, eval_bin, qemu, td, None, None])
        monitor(pid)
        return xat_rg_spawn_workers(parent, comp, eval_bin, qemu, td, al_wrap((n - 1)), cons(pid, acc))

# Seed each spawned regression pool worker with its initial case (or nil shutdown sentinel).
# !caps: !actors
def xat_rg_dispatch_init(pids, jobs, pend, active):
    if (pids is None):
        return (jobs, pend, active)
    elif (jobs is None):
        send(head(pids), None)
        return xat_rg_dispatch_init(tail(pids), None, pend, active)
    else:
        send(head(pids), head(jobs))
        return xat_rg_dispatch_init(tail(pids), tail(jobs), al_wrap((pend + 1)), map_put(active, head(pids), head(jobs)))

# Mark all remaining queued regression units as failed if every pool worker crashes before the queue drains.
def xat_rg_fail_queued_units(rem_jobs, reason, res_map):
    if (rem_jobs is None):
        return res_map
    else:
        u = head(rem_jobs)
        name = al_at(u, 3)
        msg = ("regress " + name + ": not run (all pool workers crashed: " + str(reason) + ")")
        return xat_rg_fail_queued_units(tail(rem_jobs), reason, xat_rg_store_pairs(res_map, name, xat_rg_unit_fail_pairs(u, msg)))

# Waits until both pending == 0 AND alive == 0 (every worker completed xat-dm-stop and exited).
# Coordinate the monitored regression worker pool, handling completions, refills, and `(down pid reason)` crashes.
# !caps: !actors
def xat_rg_pool_loop(rem_jobs, pending, alive, res_map, active):
    if ((pending <= 0) and (alive <= 0)):
        return res_map
    else:
        msg = recv()
        if (pairp(msg) and al_eq(head(msg), sym("down"))):
            wpid = nth(1, msg)
            reason = nth(2, msg)
            cur = active.get(wpid)
            nalive = al_wrap((alive - 1))
            if (cur is None):
                return xat_rg_pool_loop(rem_jobs, pending, nalive, res_map, active)
            else:
                nactive = map_del(active, wpid)
                name = al_at(cur, 3)
                cmsg = ("regress " + name + ": worker crashed (" + str(reason) + ")")
                nmap = xat_rg_store_pairs(res_map, name, xat_rg_unit_fail_pairs(cur, cmsg))
                npend = al_wrap((pending - 1))
                if ((npend <= 0) and pairp(rem_jobs)):
                    return xat_rg_pool_loop(None, 0, nalive, xat_rg_fail_queued_units(rem_jobs, reason, nmap), nactive)
                else:
                    return xat_rg_pool_loop(rem_jobs, npend, nalive, nmap, nactive)
        elif (vecp(msg) and al_num_eq(al_len(msg), 4) and al_eq(al_at(msg, 0), sym("rg-ok"))):
            wpid = al_at(msg, 1)
            name = al_at(msg, 2)
            nmap = xat_rg_store_pairs(res_map, name, al_at(msg, 3))
            nactive = (map_del(active, wpid) if (wpid in active) else active)
            if (rem_jobs is None):
                send(wpid, None)
                return xat_rg_pool_loop(None, al_wrap((pending - 1)), alive, nmap, nactive)
            else:
                send(wpid, head(rem_jobs))
                return xat_rg_pool_loop(tail(rem_jobs), pending, alive, nmap, map_put(nactive, wpid, head(rem_jobs)))
        else:
            return xat_rg_pool_loop(rem_jobs, pending, alive, res_map, active)

# Canonical display mode order for one case: o1, o2, gc64k, eval, then AIR modes in header order (omitting a64 when qemu is missing).
def xat_rg_filter_air_run(modes, qemu, acc):
    if (modes is None):
        return reverse(acc)
    elif (al_equal(head(modes), "a64") and al_equal(qemu, "")):
        return xat_rg_filter_air_run(tail(modes), qemu, acc)
    elif al_truthy(xat_rg_air_mode_p(head(modes))):
        return xat_rg_filter_air_run(tail(modes), qemu, cons(head(modes), acc))
    else:
        return xat_rg_filter_air_run(tail(modes), qemu, acc)

# Order a regression case's active execution modes (`o1`, `o2`, `gc64k`, `eval`, then filtered AIR/AArch64 modes) for deterministic result reporting.
def xat_rg_display_modes(modes, qemu):
    tail_2 = xat_rg_filter_air_run(modes, qemu, None)
    a = (cons("eval", tail_2) if al_truthy(xat_rg_has(modes, "eval")) else tail_2)
    b = (cons("gc64k", a) if al_truthy(xat_rg_has(modes, "gc64k")) else a)
    c = (cons("o2", b) if al_truthy(xat_rg_has(modes, "o2")) else b)
    if al_truthy(xat_rg_has(modes, "o1")):
        return cons("o1", c)
    else:
        return c

# Gather per-mode errors and log lines for a single regression case in display order, flagging any missing worker result.
def xat_rg_collect_case_modes(name, dmodes, res_map, errs, logs):
    if (dmodes is None):
        return cons(xat_first_err(reverse(errs)), reverse(logs))
    else:
        m = head(dmodes)
        r = res_map.get((name + ":" + m))
        if (r is None):
            me = ("regress " + name + " [" + m + "]: missing worker result")
            return xat_rg_collect_case_modes(name, tail(dmodes), res_map, cons(me, errs), logs)
        else:
            return xat_rg_collect_case_modes(name, tail(dmodes), res_map, cons(head(r), errs), (logs if (tail(r) is None) else cons(tail(r), logs)))

# Tally passed regression specs, print per-case diagnostic lines, and concatenate all errors in deterministic spec order.
# !caps: !io
def xat_rg_finish_specs(specs, res_map, qemu, npass, errs, kn):
    if (specs is None):
        return [npass, errs, kn]
    else:
        sp = head(specs)
        name = al_at(sp, 1)
        modes = al_at(sp, 3)
        prep_err = al_at(sp, 8)
        if (not (prep_err is None)):
            return xat_rg_finish_specs(tail(specs), res_map, qemu, npass, (errs + ("" if al_equal(errs, "") else "\n") + prep_err), kn)
        else:
            dmodes = xat_rg_display_modes(modes, qemu)
            res = xat_rg_collect_case_modes(name, dmodes, res_map, None, None)
            e = head(res)
            kn2 = xat_rg_print_lines(tail(res), kn)
            if (e is None):
                return xat_rg_finish_specs(tail(specs), res_map, qemu, al_wrap((npass + 1)), errs, kn2)
            else:
                return xat_rg_finish_specs(tail(specs), res_map, qemu, npass, (errs + ("" if al_equal(errs, "") else "\n") + e), kn2)

# Aggregate Phase 23 results in deterministic sorted order, printing [SKIP] / lines / [PASS].
# !caps: (!io !fs)
def xat_rg_aggregate(prep, res_map, td, t0):
    specs = al_at(prep, 1)
    qemu = al_at(prep, 3)
    kerr = al_at(prep, 4)
    _qsk = (xat_skip("qemu-aarch64", "regress a64", td) if al_equal(qemu, "") else None)
    res = xat_rg_finish_specs(specs, res_map, qemu, 0, "", 0)
    n = head(res)
    kn = nth(2, res)
    errs0 = nth(1, res)
    errs = (errs0 if (kerr is None) else (errs0 + ("" if al_equal(errs0, "") else "\n") + kerr))
    if (not al_equal(errs, "")):
        return errs
    elif al_num_eq(n, 0):
        return "Regress: 0 cases passed"
    else:
        print(("  [PASS] Regress (" + str(xat_ms_since(t0)) + " ms): " + str(n) + " tests/regress cases (-O1/-O2/GC64K/eval + AIR modes air,air-o2,m4b,a64 per header) OK; " + str(kn) + " KNOWN AIR divergences (not PASS, see KNOWN_AIR_DIVERGENCES)"))
        return None

# Phase 23: run the `tests/regress/` corpus (sequentially or in parallel) across legacy and AIR/AArch64 parity modes.
# !caps: (!io !fs !net !exec !actors !try)
def xat_run_regress(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    jobs = cfg.get("jobs")
    prep = xat_rg_prepare(cfg, td)
    if al_eq(al_at(prep, 0), sym("err")):
        return al_at(prep, 1)
    else:
        units = al_at(prep, 2)
        qemu = al_at(prep, 3)
        nu = xat_list_len(units)
        res_map = ({} if al_num_eq(nu, 0) else ((lambda dm: xat_rg_serial_loop(units, dm, comp, eval_bin, qemu, td, {}))(xat_dm_start(comp, td, "rg0")) if (jobs <= 1) else (lambda nw: (lambda pids: (lambda rem, pend, active: xat_rg_pool_loop(rem, pend, nw, {}, active))(*(xat_rg_dispatch_init(pids, units, 0, {}))))(xat_rg_spawn_workers(self(), comp, eval_bin, qemu, td, nw, None)))((jobs if (jobs < nu) else nu))))
        return xat_rg_aggregate(prep, res_map, td, t0)

# Construct the default test-runner configuration map (paths, jobs=6, all 24 phases).
def xat_default_cfg():
    m = {}
    m_2 = map_put(m, "dir", "src")
    m_3 = map_put(m_2, "compiler", "build/alien-compiler")
    m_4 = map_put(m_3, "eval", "build/alien-eval")
    m_5 = map_put(m_4, "linker", "build/alien-link")
    m_6 = map_put(m_5, "cli", "build/alien")
    m_7 = map_put(m_6, "regress-dir", "tests/regress")
    m_8 = map_put(m_7, "only", -1)
    m_9 = map_put(m_8, "jobs", 6)
    m_10 = map_put(m_9, "phases", None)
    m_11 = map_put(m_10, "worker", None)
    m_12 = map_put(m_11, "skip-out", "")
    m_13 = map_put(m_12, "summary-out", "")
    m_14 = map_put(m_13, "work-dir", "")
    return m_14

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
    if ((al_len(v) > 0) and (al_len(v) <= 2) and al_truthy(xat_all_digits(v, 0, al_len(v))) and (al_int(v) < 24)):
        return map_put(cfg, "only", al_int(v))
    else:
        return map_put(cfg, "bad-arg", ("--only expects a phase number 0..23, got '" + xat_trunc(v, 40) + "'"))

# Validate and store `--jobs N` (strictly 1..16).
def xat_parse_jobs(cfg, v):
    if ((al_len(v) > 0) and (al_len(v) <= 2) and al_truthy(xat_all_digits(v, 0, al_len(v)))):
        n = al_int(v)
        if ((n >= 1) and (n <= 16)):
            return map_put(cfg, "jobs", n)
        else:
            return map_put(cfg, "bad-arg", ("--jobs expects an integer 1..16, got '" + xat_trunc(v, 40) + "'"))
    else:
        return map_put(cfg, "bad-arg", ("--jobs expects an integer 1..16, got '" + xat_trunc(v, 40) + "'"))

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
    if (not ((al_len(tok) > 0) and (al_len(tok) <= 2) and al_truthy(xat_all_digits(tok, 0, al_len(tok))) and (al_int(tok) < 24))):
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
    if (args is None):
        return cfg
    else:
        a = head(args)
        rem = tail(args)
        if (al_equal(a, "--dir") and pairp(rem)):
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
        elif (al_equal(a, "--skip-out") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "skip-out", head(rem)))
        elif (al_equal(a, "--summary-out") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "summary-out", head(rem)))
        elif (al_equal(a, "--work-dir") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), (map_put(cfg, "work-dir", head(rem)) if ((al_len(head(rem)) > 1) and al_num_eq(al_at(head(rem), 0), 47)) else map_put(cfg, "bad-arg", ("--work-dir expects an absolute path, got '" + xat_trunc(head(rem), 60) + "'"))))
        elif (al_equal(a, "--regress-dir") and pairp(rem)):
            return xat_parse_args_loop(tail(rem), map_put(cfg, "regress-dir", head(rem)))
        elif (al_equal(a, "--help") or al_equal(a, "-h")):
            return xat_parse_args_loop(rem, map_put(cfg, "help", True))
        else:
            return xat_parse_args_loop(rem, map_put(cfg, "bad-arg", ("unknown or incomplete argument '" + xat_trunc(a, 60) + "'")))

# Parse CLI arguments into a config map and reject mutually exclusive `--only` + `--phases`.
def xat_parse_args(args):
    cfg = xat_parse_args_loop(args, xat_default_cfg())
    if ((cfg.get("bad-arg") is None) and (cfg.get("only") >= 0) and (not (cfg.get("phases") is None))):
        return map_put(cfg, "bad-arg", "--only and --phases cannot be combined")
    else:
        return cfg

# Create a private 0700 temporary scratch directory (`xa_self_test.XXXXXXXX`) via `mktemp -d`.
# !caps: !exec
def xat_mktemp_dir():
    ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_self_test.XXXXXXXX\""], "")
    rc = nth(0, ex)
    td = xat_rstrip_nl(nth(1, ex))
    if (al_num_eq(rc, 0) and (al_len(td) > 0) and al_num_eq(al_at(td, 0), 47)):
        return cons(True, td)
    else:
        return cons(None, ("Could not create private temp dir: " + xat_trim(nth(2, ex))))

# Dispatch phase index 0..23 to its runner, skipping Phase 3 if Phase 1 did not produce parity output.
# !caps: (!io !fs !net !exec !actors !try)
def xat_run_phase_n(n, cfg, td, pexp):
    if al_num_eq(n, 0):
        return (xat_run_phase0(cfg), pexp)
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

# Determine the phase list to run from `--only`, `--phases`, or all 24 phases by default.
def xat_selected_phases(cfg):
    if (cfg.get("only") >= 0):
        return [cfg.get("only")]
    elif (not (cfg.get("phases") is None)):
        return cfg.get("phases")
    else:
        return xat_all_phase_nums()

# Pretty-print each `tool|label` record from `skips.log` in the final test summary.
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
            print(("  [SKIP] " + al_sub(line, al_wrap((bar + 1)), al_len(line)) + ": " + al_sub(line, 0, bar) + " not found"))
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
        e, pe2 = xat_run_phase_n(n, cfg, td, pexp)
        pexp2 = (pe2 if al_num_eq(n, 1) else pexp)
        if (e is None):
            return xat_run_phase_list(tail(phases), cfg, td, pexp2, al_wrap((npass + 1)), fails, (al_wrap((nws + 1)) if (xat_skip_count(td) > sk0) else nws), nps)
        elif al_eq(e, sym("xat-skipped")):
            print(("  [SKIP] Phase " + str(n) + " executed nothing (prerequisite phase did not pass)"))
            return xat_run_phase_list(tail(phases), cfg, td, pexp2, npass, fails, nws, al_wrap((nps + 1)))
        else:
            print(("  [FAIL] " + e))
            return xat_run_phase_list(tail(phases), cfg, td, pexp2, npass, cons(e, fails), nws, nps)

# Sequential 0..23 phase runner honoring `--only` and tracking passed, passed-with-skips, skipped, and failed phases.
# !caps: (!io !fs !net !exec !actors !try)
def xat_run_all(n, cfg, td, pexp, npass, fails, nws, nps):
    if (n >= xat_total_phases()):
        return [npass, reverse(fails), nws, nps]
    elif ((cfg.get("only") >= 0) and (not al_num_eq(n, cfg.get("only")))):
        return xat_run_all(al_wrap((n + 1)), cfg, td, pexp, npass, fails, nws, nps)
    else:
        sk0 = xat_skip_count(td)
        e, pe2 = xat_run_phase_n(n, cfg, td, pexp)
        pexp2 = (pe2 if al_num_eq(n, 1) else pexp)
        if (e is None):
            return xat_run_all(al_wrap((n + 1)), cfg, td, pexp2, al_wrap((npass + 1)), fails, (al_wrap((nws + 1)) if (xat_skip_count(td) > sk0) else nws), nps)
        elif al_eq(e, sym("xat-skipped")):
            print(("  [SKIP] Phase " + str(n) + " executed nothing (prerequisite phase did not pass)"))
            return xat_run_all(al_wrap((n + 1)), cfg, td, pexp2, npass, fails, nws, al_wrap((nps + 1)))
        else:
            print(("  [FAIL] " + e))
            return xat_run_all(al_wrap((n + 1)), cfg, td, pexp2, npass, cons(e, fails), nws, nps)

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
            print("Skipped checks (optional tool missing; NOT counted as PASS):")
            xat_print_skips_loop(skips, 0, al_len(skips))
        if (nfail > 0):
            print("Failed phases:")
            xat_print_fails(fails)
    xat_dm_kill_leftovers(td)
    sys_exec(["/bin/rm", "-rf", "--", td], "")
    if al_num_eq(al_wrap((npass + nfail)), 0):
        if (not al_truthy(worker_p)):
            print(("FAILED: zero phases executed; every selected phase was skipped (nothing was verified)" if (nps > 0) else "FAILED: zero phases executed (nothing was verified)"))
        return 1
    elif al_num_eq(nfail, 0):
        if (not al_truthy(worker_p)):
            if ((nskip > 0) or (nps > 0)):
                print(("PASSED WITH " + str(nskip) + " SKIPPED CHECKS: " + str(al_wrap((npass - nws))) + " phases fully passed, " + str(nws) + " passed with skipped sub-checks, " + str(nps) + " phases skipped entirely; optional tools missing (see [SKIP] lines; skipped checks are NOT verified) (" + str(tot_ms) + " ms total)"))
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
    base = ["--dir", cfg.get("dir"), "--compiler", cfg.get("compiler"), "--eval", cfg.get("eval"), "--linker", cfg.get("linker"), "--cli", cfg.get("cli"), "--regress-dir", cfg.get("regress-dir")]
    return base

# Canonical indices 0..21 correspond to Phases 0..22 display order:
# 0, 1+3, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22.
# Phase 23 (Regress) work units are scheduled in the SAME unified worker pool right behind them!
# Dispatch queue is ordered LPT (longest-processing-time-first) to minimize tail latency.
def xat_lpt_phase_buckets():
    return [[sym("phase"), 2, "2"], [sym("phase"), 16, "17"], [sym("phase"), 17, "18"], [sym("phase"), 4, "5"], [sym("phase"), 20, "21"], [sym("phase"), 21, "22"], [sym("phase"), 13, "14"], [sym("phase"), 14, "15"], [sym("phase"), 5, "6"], [sym("phase"), 9, "10"], [sym("phase"), 8, "9"], [sym("phase"), 11, "12"], [sym("phase"), 18, "19"], [sym("phase"), 15, "16"], [sym("phase"), 10, "11"], [sym("phase"), 0, "0"], [sym("phase"), 12, "13"], [sym("phase"), 3, "4"], [sym("phase"), 1, "1,3"], [sym("phase"), 19, "20"], [sym("phase"), 7, "8"], [sym("phase"), 6, "7"]]

# Return the canonical ordered list of all 22 self-test phase specs (`"0"` through `"22"`, with `"1,3"` paired) for ordered output aggregation.
def xat_canonical_specs_22():
    return ["0", "1,3", "2", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "18", "19", "20", "21", "22"]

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
        w_args = ["--phases", spec, "--jobs", "1", "--worker", "--work-dir", (td + "/c_" + str(idx)), "--skip-out", skip_p, "--summary-out", sum_p]
        argv = cons(self_exe, xat_append_list(base_args, w_args))
        tr = xa_try((lambda : sys_exec(argv, "")))
        res = (al_at(tr, 1) if (vecp(tr) and al_eq(al_at(tr, 0), sym("ok"))) else [-1, "", ("phase worker exception: " + str(al_at(tr, 1)))])
        send(parent, [sym("ph-ok"), self(), idx, spec, head(res), head(tail(res)), nth(2, res)])
        return xat_unified_worker(parent, wid, self_exe, base_args, comp, eval_bin, qemu, td, dm, dm_tried)
    else:
        need_dm = ((xat_rg_unit_needs_dm_p(job) if (not al_truthy(dm_tried)) else None) if (dm is None) else None)
        dm2 = (xat_dm_start(comp, td, ("u" + str(wid))) if al_truthy(need_dm) else dm)
        tried2 = (True if al_truthy(need_dm) else dm_tried)
        name = al_at(job, 3)
        tr = xa_try((lambda : xat_rg_exec_unit(dm2, comp, eval_bin, qemu, td, job)))
        ok_p = (vecp(tr) and al_eq(al_at(tr, 0), sym("ok")))
        pairs = (head(al_at(tr, 1)) if al_truthy(ok_p) else xat_rg_unit_fail_pairs(job, ("regress " + name + ": worker exception: " + str(al_at(tr, 1)))))
        dm3 = (dm2 if (al_truthy(ok_p) and al_truthy(tail(al_at(tr, 1)))) else ((xat_dm_stop(dm2) if (not al_truthy(ok_p)) else None), None)[-1])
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
    return [sym("ph-ok"), None, al_at(job, 1), al_at(job, 2), -1, "", ("phase worker crashed (" + str(reason) + ")")]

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
            nactive = (map_del(active, wpid) if (wpid in active) else active)
            if (rem_jobs is None):
                send(wpid, None)
                return xat_unified_pool_loop(None, al_wrap((pending - 1)), alive, ph_map, nrg, nactive)
            else:
                send(wpid, head(rem_jobs))
                return xat_unified_pool_loop(tail(rem_jobs), pending, alive, ph_map, nrg, map_put(nactive, wpid, head(rem_jobs)))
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
            if (al_truthy(xat_valid_uint_p(l0)) and al_truthy(xat_valid_uint_p(l1)) and al_truthy(xat_valid_uint_p(l2))):
                return [al_int(l0), al_int(l1), al_int(l2), xat_filter_nonempty(rest, None)]
            else:
                return None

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
                zero_run = (al_bool(al_num_eq(c_npass, 0)) and (al_bool(al_num_eq(c_nps, 0)) and al_bool((c_fails is None))))
                syn_needed = (zero_run if al_truthy(zero_run) else (al_bool((not al_num_eq(rc, 0))) and al_bool((c_fails is None))))
                syn = ((("Phase bucket " + spec + " executed zero phases (rc=" + str(rc) + ")") if al_truthy(zero_run) else ("Phase bucket " + spec + " failed unexpectedly (rc=" + str(rc) + ")")) if al_truthy(syn_needed) else "")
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
    all_jobs = xat_append_list(xat_lpt_phase_buckets(), rg_units)
    nj = xat_list_len(all_jobs)
    nw = (jobs if (jobs < nj) else nj)
    pids = xat_unified_spawn_workers(self(), self_exe, base_args, comp, eval_bin, rg_qemu, td, nw, None)
    rem, pend, active = xat_rg_dispatch_init(pids, all_jobs, 0, {})
    ph_map, rg_map = xat_unified_pool_loop(rem, pend, nw, {}, {}, active)
    base_res = xat_aggregate_buckets(0, xat_canonical_specs_22(), td, ph_map, 0, None, 0, 0)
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
    return "usage: alien-test [--dir D] [--compiler P] [--eval P] [--linker P] [--cli P] [--regress-dir D] [--only N(0..23)] [--phases LIST] [--jobs N(1..16)] [--work-dir ABS] [--help|-h]\n  defaults: --dir/--regress-dir/tool paths resolve next to this executable (build/ -> repo root) when they exist, else relative to CWD.\n  phase 6 (actors/TCP) needs ALIEN_NODE_COOKIE (16..256 bytes) in the environment; make/alien-runner set it, e.g. ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') alien-test"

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
        td_res = (xat_mktemp_dir() if al_equal(cfg.get("work-dir"), "") else (cons(True, cfg.get("work-dir")) if al_truthy(sys_mkdir(cfg.get("work-dir"))) else cons(None, ("Could not create --work-dir " + cfg.get("work-dir")))))
        if (head(td_res) is None):
            print(("[FAIL] " + tail(td_res)))
            return 1
        else:
            td = tail(td_res)
            if ((cfg.get("only") < 0) and (cfg.get("phases") is None) and (not al_truthy(worker_p)) and (cfg.get("jobs") > 1)):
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

# Directory of the running binary from the kernel (/proc/<our pid>/exe via the helper shell's PPID), "" if unknown.
# !caps: !exec
def xat_self_dir():
    ex = sys_exec(["/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], "")
    out = xat_trim(nth(1, ex))
    if (al_num_eq(nth(0, ex), 0) and (al_len(out) > 1) and al_num_eq(al_at(out, 0), 47)):
        return xat_dirname(out)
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
# !caps: (!fs-ro !exec)
def xat_resolve_defaults(cfg):
    sd = xat_self_dir()
    root0 = ("" if al_equal(sd, "") else xat_dirname(sd))
    root = (root0 if ((not al_equal(root0, "")) and al_truthy(xat_stat_exists(xat_path_join(root0, "src/xa_ir_asm.aln"))) and al_truthy(xat_stat_exists(xat_path_join(root0, "tests/regress/README")))) else "")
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
    cfg = (xat_resolve_defaults(cfg0) if (cfg0.get("bad-arg") is None) else cfg0)
    if (not (cfg.get("bad-arg") is None)):
        print(("usage error: " + cfg.get("bad-arg")))
        print(xat_usage_line())
        return 2
    elif (not (cfg.get("help") is None)):
        print(xat_usage_line())
        return 0
    elif ((cfg.get("worker") is None) and al_truthy(xat_selected_has_6(cfg)) and (not al_truthy(xat_cookie_ok()))):
        print("[FAIL] Phase 6 (actors/TCP) requires ALIEN_NODE_COOKIE (16..256 bytes) in the environment; it is unset or the wrong length.")
        print("  Example: ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') build/alien-test ...   (make and build/alien-runner set this automatically; or skip with --phases excluding 6)")
        return 2
    else:
        return xat_main_run(t0, cfg)

