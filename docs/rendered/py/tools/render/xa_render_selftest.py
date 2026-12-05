# [Alien pure view (python) | 229 fns, 0 structs | 121 effectful]
# effects: sys-exec=64, spawn=1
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default
    if not isinstance(v, list): raise TypeError("vec-get-or: expected vec")
    if type(i) is not int: raise TypeError("index must be an integer")
    k = i + len(v) if i < 0 else i
    return v[k] if 0 <= k < len(v) else d
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Assert that none of `needles` appear in pre-bound haystack `h`.
# macro
def xar_st_m_has_none_in(h, *needles):
    if (needles is None):
        return [sym("not"), None]
    elif (tail(needles) is None):
        return [sym("not"), [sym("xar-str-contains-p"), h, head(needles)]]
    else:
        return [sym("and"), [sym("not"), [sym("xar-str-contains-p"), h, head(needles)]], [sym("xar-st-m-has-none-in"), h, *tail(needles)]]

# Evaluate `hay` once and assert that none of the listed substrings appear in it.
# macro
def xar_st_m_has_none(hay, *needles):
    if (needles is None):
        return [sym("progn"), hay, [sym("not"), None]]
    else:
        return [sym("let"), [[sym("h#"), hay]], [sym("xar-st-m-has-none-in"), sym("h#"), *needles]]

# Evaluate `hay` once and check `(:has s1 ...)` and `(:no s1 ...)` substring assertions.
# macro
def xar_st_m_chk(hay, *clauses):
    go = (lambda self, h, cls, acc: (
        reverse(acc)
        if (cls is None)
        else (
            lambda cl:
                (
                    lambda chk:
                        self(self, h, tail(cls), cons(chk, acc))
                )((
                        [sym("xar-st-m-has-none-in"), h, *tail(cl)]
                        if al_eq(head(cl), sym(":no"))
                        else [sym("xar-has-all-in"), h, *tail(cl)]
                    ))
        )(head(cls))
    ))
    if (clauses is None):
        return [sym("progn"), hay, [sym("not"), None]]
    else:
        return [sym("let"), [[sym("h#"), hay]], [sym("and"), *(go(go, sym("h#"), clauses, None))]]

# Render `forms` to one or more targets `(var lang [ann])`, binding each output string in a flat `let`.
# macro
def xar_st_m_render(forms, specs, *body):
    bforms = ([None] if (body is None) else body)
    go = (lambda self, f, sp, acc: (
        reverse(acc)
        if (sp is None)
        else (
            lambda it:
                (
                    lambda v:
                        (
                            lambda lg:
                                (
                                    lambda an:
                                        self(self, f, tail(sp), cons([v, [sym("xar-st-m-r"), f, lg, an]], acc))
                                )((None if (tail(tail(it)) is None) else head(tail(tail(it)))))
                        )(head(tail(it)))
                )(head(it))
        )(head(sp))
    ))
    return [sym("let"), [[sym("fs#"), forms]], [sym("let"), go(go, sym("fs#"), specs, None), *bforms]]

# Render `forms` with original `src` to one or more targets, binding each output string in a flat `let`.
# macro
def xar_st_m_render_src(src, forms, specs, *body):
    bforms = ([None] if (body is None) else body)
    go = (lambda self, s, f, sp, acc: (
        reverse(acc)
        if (sp is None)
        else (
            lambda it:
                (
                    lambda v:
                        (
                            lambda lg:
                                (
                                    lambda an:
                                        (
                                            lambda rhs:
                                                self(self, s, f, tail(sp), cons([v, rhs], acc))
                                        )(([sym("xar-st-m-rgo"), s, f, an] if al_eq(lg, sym(":go")) else ([sym("xar-st-m-rcmp-src"), s, f, ([sym("map")] if (an is None) else an)] if al_eq(lg, sym(":cmp-src")) else ([sym("xar-st-m-rcmp"), f, ("" if (an is None) else an), [sym("map")]] if al_eq(lg, sym(":cmp")) else [sym("xar-st-m-rs"), s, f, lg, an]))))
                                )((None if (tail(tail(it)) is None) else head(tail(tail(it)))))
                        )(head(tail(it)))
                )(head(it))
        )(head(sp))
    ))
    return [sym("let"), [[sym("src#"), src], [sym("fs#"), forms]], [sym("let"), go(go, sym("src#"), sym("fs#"), specs, None), *bforms]]

# Validate one or more `(ok-var err-var fname content kind)` specs in `td` with automatic unlink.
# macro
def xar_st_m_with_val(td, specs, *body):
    bforms = ([None] if (body is None) else body)
    go = (lambda self, tdv, sp: (
        [sym("progn"), *bforms]
        if (sp is None)
        else (
            lambda it:
                (
                    lambda okv:
                        (
                            lambda errv:
                                (
                                    lambda fn:
                                        (
                                            lambda cnt:
                                                (
                                                    lambda knd:
                                                        [sym("bind"), [okv, errv], [sym("xar-st-m-val"), tdv, fn, cnt, knd], self(self, tdv, tail(sp))]
                                                )(head(tail(tail(tail(tail(it))))))
                                        )(head(tail(tail(tail(it)))))
                                )(head(tail(tail(it))))
                        )(head(tail(it)))
                )(head(it))
        )(head(sp))
    ))
    return [sym("let"), [[sym("td#"), td]], go(go, sym("td#"), specs)]

# Format boolean diagnostic flags `((label expr) ...)` into `" k1=<t|nil> k2=<t|nil>..."`.
# macro
def xar_st_m_flags(*pairs):
    go = (lambda self, ps, acc: (
        reverse(acc)
        if (ps is None)
        else (
            lambda p:
                self(self, tail(ps), cons([sym("xar-st-m-tf"), head(tail(p))], cons((" " + head(p) + "="), acc)))
        )(head(ps))
    ))
    return [sym("cat"), *(go(go, pairs, None))]

# Format validator result triples `((label ok err) ...)` using `xar-okstr`.
# macro
def xar_st_m_okstrs(*triples):
    go = (lambda self, ts, first, acc: (
        reverse(acc)
        if (ts is None)
        else (
            lambda it:
                (
                    lambda lbl:
                        self(self, tail(ts), None, cons([sym("xar-okstr"), head(tail(it)), head(tail(tail(it)))], cons(lbl, acc)))
                )(((head(it) + "=") if al_truthy(first) else (" " + head(it) + "=")))
        )(head(ts))
    ))
    return [sym("cat"), *(go(go, triples, True, None))]

# Return `"t"` for truthy and `"nil"` for nil in self-test diagnostic strings.
# local
def xar_st_m_tf(b):
    if al_truthy(b):
        return "t"
    else:
        return "nil"

# Render `forms` to `lang` and return only the rendered output string.
# local
def xar_st_m_r(forms, lang, ann):
    out, _d, _s, _i, _l = xar_render_program(forms, lang, ann)
    return out

# Render `forms` with original `src` to `lang` and return only the rendered output string.
# local
def xar_st_m_rs(src, forms, lang, ann):
    out, _d, _s, _i, _l = xar_render_program_src(src, forms, lang, ann)
    return out

# Render `forms` with original `src` to Go and return only the rendered output string.
# local
def xar_st_m_rgo(src, forms, ann):
    out, _d, _s, _i, _l = xar_render_go_program_src(src, forms, ann)
    return out

# Render `forms` with original `src` to Compact Alien and return only the rendered output string.
# local
def xar_st_m_rcmp_src(src, forms, docmap):
    out, _d, _s, _i, _l = xar_render_compact_src(src, forms, docmap)
    return out

# Render `forms` from AST to Compact Alien and return only the rendered output string.
# local
def xar_st_m_rcmp(forms, pfx, docmap):
    out, _d, _s, _i, _l = xar_render_compact(forms, pfx, docmap)
    return out

# Write `content` to `td/fname`, validate with `kind`, unlink temp files, and return `(values ok err)`.
# local
# !caps: (!io !fs !exec)
def xar_st_m_val(td, fname, content, kind):
    p = xar_path_join(td, fname)
    write_file(p, content)
    ok, err = (xar_validate_py(p) if al_equal(kind, "py") else (xar_validate_js(p) if al_equal(kind, "js") else (xar_validate_ts(p) if al_equal(kind, "ts") else (xar_validate_rust(p, td) if al_equal(kind, "rust") else (xar_validate_go(p) if al_equal(kind, "go") else (xar_validate_erl(p, td) if al_equal(kind, "erl") else xar_validate_cpp(p)))))))
    xar_safe_unlink(p)
    if (al_equal(kind, "erl") and (al_len(fname) > 4)):
        xar_safe_unlink(xar_path_join(td, (al_sub(fname, 0, al_wrap((al_len(fname) - 4))) + ".beam")))
    return (ok, err)

# Print a `[PASS]` or `[FAIL]` self-test status line with optional detail text and return the boolean
# outcome.
# !caps: !io
def xar_st_report(name, ok, detail):
    print((("[PASS] " if al_truthy(ok) else "[FAIL] ") + name + ("" if al_num_eq(al_len(detail), 0) else (" -- " + detail))))
    return ok

# ---- Optional-tool preflight (python3/node are OPTIONAL; missing => explicit [SKIP]) ----
# sys-exec resolves bare names only in /usr/bin:/bin:/usr/local/bin: probe those dirs in that
# exact order (preferring Python >= 3.10 for PEP 634 match/case checks) plus validated
# $HOME/.local/bin and exec by absolute path. Skips are appended to <td>/skips.log.
# !caps: !fs-ro
def xar_exec_file_p(p):
    st = sys_stat(p)
    return (
        al_bool((not (st is None))) and
        (al_bool((not al_truthy(nth(3, st)))) and al_bool((not al_num_eq((nth(2, st) & 73), 0))))
    )

# Check that a system directory/binary (e.g. /usr/local/bin/python3) is not world-writable and
# (if group-writable) is owned by root or current user's group.
# !caps: !exec
def xar_trusted_sys_path_p(p):
    sh_cmd = "chk() { m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; [ \"$4\" = root ] || [ -O \"$1\" ] || return 1;; esac; return 0; }; d=$(dirname -- \"$1\"); [ -f \"$1\" ] && [ -x \"$1\" ] && chk \"$d\" && chk \"$1\""
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", p], "")
    return al_bool(al_num_eq(head(ex), 0))

# Probe a list of standard binary directories for an executable regular file matching the requested
# tool name.
# !caps: !fs-ro
def xar_which_loop(name, dirs):
    if (dirs is None):
        return ""
    else:
        p = (head(dirs) + "/" + name)
        if al_truthy(xar_exec_file_p(p)):
            return p
        else:
            return xar_which_loop(name, tail(dirs))

# Safely locate an executable in `$HOME/.local/bin` only if both directory and binary pass ownership
# and non-world-writable checks.
# !caps: !exec
def xar_which_local(name):
    sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac"
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", name], "")
    if al_num_eq(head(ex), 0):
        return head(tail(ex))
    else:
        return ""

# Probe a candidate Python binary to ensure its version is >= 3.10 as required by rendered Python code.
# !caps: !exec
def xar_py310_ok_p(p):
    ex = sys_exec([p, "-c", "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)"], "")
    return al_bool(al_num_eq(head(ex), 0))

# Scan candidate Python paths with executable and optional `/usr/local/` trust checks, preferring the first >= 3.10 interpreter while keeping an older fallback.
# !caps: (!fs-ro !exec)
def xar_which_py_loop(cands, first_any, check_trust):
    if (cands is None):
        return (None, first_any)
    else:
        p = head(cands)
        if ((al_len(p) > 0) and
            al_truthy(xar_exec_file_p(p)) and
            ((not al_truthy(check_trust)) or
                (not al_truthy(string_eq_at(p, 0, "/usr/local/"))) or
                al_truthy(xar_trusted_sys_path_p(p)))):
            if al_truthy(xar_py310_ok_p(p)):
                return (True, p)
            else:
                return xar_which_py_loop(tail(cands), (p if al_equal(first_any, "") else first_any), check_trust)
        else:
            return xar_which_py_loop(tail(cands), first_any, check_trust)

# Resolve the best available `python3` binary across trusted system paths first, then user-owned `~/.local/bin` versioned candidates.
# !caps: (!fs-ro !exec)
def xar_which_py():
    ok0, p0 = xar_which_py_loop(["/usr/bin/python3", "/bin/python3", "/usr/local/bin/python3"], "", True)
    if al_truthy(ok0):
        return p0
    else:
        loc_cands = [
            xar_which_local("python3"),
            xar_which_local("python3.12"),
            xar_which_local("python3.11"),
            xar_which_local("python3.10")
        ]
        _ok1, p1 = xar_which_py_loop(loc_cands, p0, None)
        return p1

# Resolve an optional host tool (`python3`/`node`) to its absolute path across standard bin dirs and
# validated `$HOME/.local/bin`.
# !caps: (!fs-ro !exec)
def xar_which(name):
    if al_equal(name, "python3"):
        return xar_which_py()
    else:
        p = xar_which_loop(name, ["/usr/bin", "/bin", "/usr/local/bin"])
        if al_equal(p, ""):
            return xar_which_local(name)
        else:
            return p

# Verify that a cached tool path from the self-test temp directory still points to a trusted system or owned `~/.local/bin` executable.
# !caps: (!fs-ro !exec)
def xar_trusted_cached_tool_p(name, p):
    if al_equal(p, ""):
        return True
    elif (al_equal(p, ("/usr/bin/" + name)) or al_equal(p, ("/bin/" + name))):
        return xar_exec_file_p(p)
    elif al_equal(p, ("/usr/local/bin/" + name)):
        return (xar_trusted_sys_path_p(p) if al_truthy(xar_exec_file_p(p)) else None)
    elif al_equal(name, "python3"):
        return (
            al_equal(p, xar_which_local("python3")) or
            (
                al_equal(p, xar_which_local("python3.12")) or
                (al_equal(p, xar_which_local("python3.11")) or al_equal(p, xar_which_local("python3.10")))
            )
        )
    else:
        return al_equal(p, xar_which_local(name))

# Confirm that a self-test cache directory is a non-symlink, user-owned `0700` directory before trusting cached tool paths inside it.
# !caps: !exec
def xar_cache_dir_safe_p(td):
    sh_cmd = "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -O \"$1\" ] && [ \"$(stat -c '%a' -- \"$1\" 2>/dev/null)\" = 700 ]"
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", td], "")
    return al_bool(al_num_eq(head(ex), 0))

# Atomically write a resolved tool path (`chmod 600` + rename) into `td` so parallel self-test workers skip redundant tool discovery.
# !caps: !exec
def xar_write_tool_cache(td, name, p):
    sh_cmd = "t=$(mktemp \"$1/.tmp.tool.XXXXXX\") || exit 1; printf '%s' \"$3\" > \"$t\" && chmod 600 -- \"$t\" && mv -f -- \"$t\" \"$1/tool_$2.path\" || { rm -f -- \"$t\"; exit 1; }"
    return sys_exec(["/bin/sh", "-c", sh_cmd, "_", td, name, p], "")

# Read-only cached lookup inside self-test temp dir (written atomically by xar-preflight-td before
# spawning workers). Strictly validates both td ownership/mode and the cached executable against
# the trusted system/$HOME/.local/bin allowlist; refuses any untrusted path.
# !caps: (!fs !exec)
def xar_which_cached(name, ref_path):
    td = xar_td_of(ref_path)
    cf = ("" if al_equal(td, "") else (td + "/tool_" + name + ".path"))
    if ((al_len(cf) > 0) and (not (sys_stat(cf) is None)) and al_truthy(xar_cache_dir_safe_p(td))):
        p = read_file(cf)
        if al_truthy(xar_trusted_cached_tool_p(name, p)):
            return p
        else:
            return xar_which(name)
    else:
        return xar_which(name)

# Extract the `xa_render_st_*` self-test temporary directory prefix from a test file path for skip
# logging.
def xar_td_of(path):
    pos = string_find(path, "xa_render_st_", 0)
    if (pos < 0):
        return ""
    else:
        sl = string_find(path, "/", pos)
        if (sl < 0):
            return path
        else:
            return al_sub(path, 0, sl)

# Extract the enclosing self-test temp directory (including per-case `c_<idx>` subdirectories) from a path so `[SKIP]` notices log to the right `skips.log`.
def xar_skip_td_of(path):
    pos = string_find(path, "xa_render_st_", 0)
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

# Emit an explicit `[SKIP]` line for a missing optional tool and record it in the self-test
# `skips.log`.
# !caps: (!io !fs)
def xar_skip(tool, label, ref_path):
    td = xar_skip_td_of(ref_path)
    print(("[SKIP] " + label + ": " + tool + " not found"))
    if al_equal(td, ""):
        None
    else:
        lp = (td + "/skips.log")
        old = ("" if (sys_stat(lp) is None) else read_file(lp))
        write_file(lp, (old + tool + "|" + label + "\n"))
    return None

# Count newline characters in a string (used to tally recorded `[SKIP]` entries in `skips.log`).
def xar_count_nl(s, idx, acc):
    if (idx >= al_len(s)):
        return acc
    else:
        return xar_count_nl(s, al_wrap((idx + 1)), (al_wrap((acc + 1)) if al_num_eq(al_at(s, idx), 10) else acc))

# Read `skips.log` from the self-test temp directory and return the total number of skipped
# optional-tool checks.
# !caps: !fs
def xar_skip_count(td):
    lp = (td + "/skips.log")
    if (sys_stat(lp) is None):
        return 0
    else:
        return xar_count_nl(read_file(lp), 0, 0)

# "t" / "nil" / "skip" for report details
def xar_okstr(ok, err):
    if al_equal(err, "SKIPPED"):
        return "skip"
    elif al_truthy(ok):
        return "t"
    else:
        return "nil"

# Run dependency preflight for optional `python3`/`node`/`gofmt`/`erlc`/`rustc`/`g++`/`go` tools, print availability, and cache resolved paths in `td` for parallel workers.
# !caps: (!io !fs !exec)
def xar_preflight_td(td):
    print("--- dependency preflight (python3/node/gofmt/erlc/rustc/g++/go are optional; checks needing them [SKIP] when missing) ---")
    py = xar_which("python3")
    nd = xar_which("node")
    gf = xar_which("gofmt")
    el = xar_which("erlc")
    rs = xar_which("rustc")
    gp = xar_which("g++")
    go = xar_which("go")
    xar_write_tool_cache(td, "go", go)
    xar_write_tool_cache(td, "python3", py)
    xar_write_tool_cache(td, "node", nd)
    xar_write_tool_cache(td, "gofmt", gf)
    xar_write_tool_cache(td, "erlc", el)
    xar_write_tool_cache(td, "rustc", rs)
    xar_write_tool_cache(td, "g++", gp)
    print(("  python3: " + ("MISSING" if al_equal(py, "") else py)))
    print(("  node: " + ("MISSING" if al_equal(nd, "") else nd)))
    print(("  gofmt: " + ("MISSING" if al_equal(gf, "") else gf)))
    print(("  erlc: " + ("MISSING" if al_equal(el, "") else el)))
    print(("  rustc: " + ("MISSING" if al_equal(rs, "") else rs)))
    print(("  g++: " + ("MISSING" if al_equal(gp, "") else gp)))
    print(("  go: " + ("MISSING" if al_equal(go, "") else go)))
    return print("--- end preflight ---")

# Print the startup dependency preflight banner reporting whether optional host validator tools
# were found.
# !caps: (!io !fs-ro !exec)
def xar_preflight():
    print("--- dependency preflight (python3/node/gofmt/erlc/g++ are optional; checks needing them [SKIP] when missing) ---")
    py = xar_which("python3")
    nd = xar_which("node")
    gf = xar_which("gofmt")
    el = xar_which("erlc")
    gp = xar_which("g++")
    print(("  python3: " + ("MISSING" if al_equal(py, "") else py)))
    print(("  node: " + ("MISSING" if al_equal(nd, "") else nd)))
    print(("  gofmt: " + ("MISSING" if al_equal(gf, "") else gf)))
    print(("  erlc: " + ("MISSING" if al_equal(el, "") else el)))
    print(("  g++: " + ("MISSING" if al_equal(gp, "") else gp)))
    return print("--- end preflight ---")

# Syntax-check a rendered Python file via `python3 -c 'import ast...'`, returning `(values t
# "SKIPPED")` if `python3` is absent.
# !caps: (!io !fs !exec)
def xar_validate_py(path):
    py = xar_which_cached("python3", path)
    if al_equal(py, ""):
        xar_skip("python3", ("python syntax check " + path), path)
        return (True, "SKIPPED")
    else:
        res = sys_exec([py, "-c", "import ast, sys; ast.parse(open(sys.argv[1]).read())", path], "")
        return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Syntax-check a rendered JS file via `node --check`, returning `(values t "SKIPPED")` if `node` is
# absent.
# !caps: (!io !fs !exec)
def xar_validate_js(path):
    node = xar_which_cached("node", path)
    if al_equal(node, ""):
        xar_skip("node", ("javascript syntax check " + path), path)
        return (True, "SKIPPED")
    else:
        res = sys_exec([node, "--check", path], "")
        return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Validate rendered TypeScript via Node `stripTypeScriptTypes` plus ESM `--check`, returning
# `(values t "SKIPPED")` if `node` or `stripTypeScriptTypes` is unavailable.
# !caps: (!io !fs !exec)
def xar_validate_ts(path):
    node = xar_which_cached("node", path)
    if al_equal(node, ""):
        xar_skip("node", ("typescript syntax check " + path), path)
        return (True, "SKIPPED")
    else:
        js_cmd = ("const fs=require('fs'), m=require('module'), cp=require('child_process');" + "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}" + "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});" + "const r=cp.spawnSync(process.execPath,['--input-type=module','--check'],{input:out,encoding:'utf8'});" + "if(r.status!==0){process.stderr.write(r.stderr||'esm check failed');process.exit(r.status||1);}")
        res = sys_exec([node, "-e", js_cmd, path], "")
        if (al_num_eq(head(res), 0) and al_equal(nth(1, res), "NO_STRIP_TS")):
            xar_skip("node(stripTypeScriptTypes)", ("typescript syntax check " + path), path)
            return (True, "SKIPPED")
        else:
            return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Validate self-contained rendered Rust via `rustc --edition=2021 --crate-type=lib --emit=metadata`,
# returning `(values t "SKIPPED")` if `rustc` is absent.
# !caps: (!io !fs !exec)
def xar_validate_rust(path, td):
    rs = xar_which_cached("rustc", path)
    if al_equal(rs, ""):
        xar_skip("rustc", ("rust syntax check " + path), path)
        return (True, "SKIPPED")
    else:
        rmeta = xar_path_join(td, "check.rmeta")
        res = sys_exec([rs, "--edition=2021", "--crate-type=lib", "--emit=metadata", "-o", rmeta, path], "")
        xar_safe_unlink(rmeta)
        return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Validate rendered Go output syntax via `gofmt -e`, reporting an explicit `[SKIP]` when `gofmt` is absent.
# !caps: (!io !fs !exec)
def xar_validate_go(path):
    gf = xar_which_cached("gofmt", path)
    if al_equal(gf, ""):
        xar_skip("gofmt", "go syntax check", path)
        return (True, "SKIPPED")
    else:
        res = sys_exec([gf, "-e", path], "")
        return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Validate rendered Erlang output by compiling with `erlc` into a temp directory, reporting an explicit `[SKIP]` when `erlc` is absent.
# !caps: (!io !fs !exec)
def xar_validate_erl(path, td):
    erlc = xar_which_cached("erlc", path)
    if al_equal(erlc, ""):
        xar_skip("erlc", "erlang erlc check", path)
        return (True, "SKIPPED")
    else:
        res = sys_exec([erlc, "-o", td, path], "")
        return (al_bool(al_num_eq(head(res), 0)), (nth(1, res) + nth(2, res)))

# Validate rendered C++20 output via `g++ -std=c++20 -Wall -Wextra -Werror -fsyntax-only`, reporting an explicit `[SKIP]` when `g++` is absent.
# !caps: (!io !fs !exec)
def xar_validate_cpp(path):
    gpp = xar_which_cached("g++", path)
    if al_equal(gpp, ""):
        xar_skip("g++", "c++20 syntax check", path)
        return (True, "SKIPPED")
    else:
        res = sys_exec([gpp, "-std=c++20", "-Wall", "-Wextra", "-Werror", "-fsyntax-only", path], "")
        return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Compile a rendered C++20 program with `tool` (`g++` or `clang++`) under `-std=c++20 -Wall -Wextra -Werror` and execute it, expecting exit 0 and `want-out`.
# !caps: (!io !fs !exec)
def xar_compile_run_cpp(tool, path, td, want_out):
    bin = xar_which_cached(tool, path)
    if al_equal(bin, ""):
        xar_skip(tool, ("c++20 compile+run (" + tool + ")"), path)
        return (True, "SKIPPED")
    else:
        exe = xar_path_join(td, ("run_" + tool))
        cres = sys_exec([bin, "-std=c++20", "-Wall", "-Wextra", "-Werror", path, "-o", exe], "")
        if (not al_num_eq(head(cres), 0)):
            xar_safe_unlink(exe)
            return (None, (tool + " compile: " + nth(2, cres)))
        else:
            rres = sys_exec([exe], "")
            xar_safe_unlink(exe)
            if (al_num_eq(head(rres), 0) and al_equal(nth(1, rres), want_out)):
                return (True, "")
            else:
                return (None, (tool + " run rc=" + str(head(rres)) + " out=" + nth(1, rres) + " err=" + nth(2, rres)))

# Synthetic Alien program exercising exports, structs, shadowing `let*`, `mv-let`, `case`, `cond`,
# `match`, f64, vectors, and quotes.
def xar_st_synthetic_src():
    return ("(export calc-pt)\n" + "(defstruct pt x y)\n" + "(defstruct box tag inner)\n" + "(defun-local helper-inc (x)\n" + "  (let* ((x (fx+ x 1))\n" + "         (y (fx* x 2))\n" + "         (x (fx+ y 3)))\n" + "    x))\n" + "(defun match-stmt-demo (bx)\n" + "  (match bx\n" + "    ((box 'ok (pt px py)) (fx+ px py))\n" + "    (_ 0)))\n" + "(defun calc-pt (a b s m v)\n" + "  (let ((pt1 (make-pt a b))\n" + "        (a (fx+ a 10)))\n" + "    (mv-let (q r) (values (fx+ a b) (mod a 3))\n" + "      (let* ((fn (lambda (k) (fx+ k q)))\n" + "             (sub (slice s 0 2))\n" + "             (ch (char-code-at sub 0))\n" + "             (mv1 (map-put (make-map) 'k r))\n" + "             (has (map-has mv1 'k))\n" + "             (got (map-get mv1 'k))\n" + "             (v0 (vec-ref v 0))\n" + "             (fv (f64+ (f64 1) (f64 \"2.5\")))\n" + "             (c1 (case got ((0 1) 'low) (2 'two) (else 'other)))\n" + "             (c2 (cond ((null has) (error \"missing\")) ((fx> ch 0) (funcall fn r)) (t 0)))\n" + "             (m1 (match (make-box 'ok pt1)\n" + "                   ((box 'ok (pt px py)) (fx+ px py))\n" + "                   (_ (error \"bad box\")))))\n" + "        (let ((e1 (+ 1 (let ((z 2)) (if (fx= z 2) (fx+ m1 c2) (error \"never\"))))))\n" + "          (values e1 v0 fv c1 (helper-inc 4) #(1 2 3) '(a 1 \"x\")))))))\n")

# Strip trailing ASCII whitespace and newlines from a string.
def xar_trim_ws_end(s, i):
    if (i <= 0):
        return ""
    else:
        cc = al_at(s, al_wrap((i - 1)))
        if (al_num_eq(cc, 10) or al_num_eq(cc, 13) or al_num_eq(cc, 32) or al_num_eq(cc, 9)):
            return xar_trim_ws_end(s, al_wrap((i - 1)))
        else:
            return al_sub(s, 0, i)

# Convenience wrapper trimming trailing whitespace from a string (e.g. `sys-exec` stdout).
def xar_trim(s):
    return xar_trim_ws_end(s, al_len(s))

# Create a scratch `/tmp/xa_render_st_XXXXXX` directory via `mktemp -d` for self-test syntax and
# execution checks.
# !caps: !exec
def xar_make_temp_dir():
    res = sys_exec(["mktemp", "-d", "/tmp/xa_render_st_XXXXXX"], "")
    if al_num_eq(head(res), 0):
        raw = nth(1, res)
        td = xar_trim_ws_end(raw, al_len(raw))
        if (al_len(td) > 0):
            return td
        else:
            return None
    else:
        return None

# Remove `skips.log` and the self-test temporary directory once all checks complete.
# !caps: (!fs-rw !exec)
def xar_rm_temp_dir(td):
    if (not (td is None)):
        return sys_exec(["/bin/rm", "-rf", "--", td], "")
    else:
        return None

# Self-test rendering the synthetic all-features program to py/js/ts/rust and validating Python/JS
# syntax and idioms.
# !caps: (!io !fs !exec)
def xar_st_synthetic(td):
    return xar_with_parsed(
        "synthetic-all-features",
        forms,
        xar_st_synthetic_src(),
        xar_st_m_render(forms, (py_out("py", True))(js_out("js", True), ts_out("ts"), rs_out("rust")), xar_with_py_js_check(
            td,
            "syn",
            py_out,
            js_out,
            py_ok,
            py_err,
            js_ok,
            js_err,
            (
                lambda has_pure:
                    (
                        lambda has_idioms:
                            (
                                lambda ok:
                                    xar_st_report("synthetic-all-features", ok, (
                                        "py ast.parse=0, js node--check=0, ts/rust idioms ok"
                                        if al_truthy(ok)
                                        else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + xar_st_m_flags("pure"(has_pure), "idioms"(has_idioms)) + " py_err=" + py_err + " js_err=" + js_err)
                                    ))
                            )((
                                    ((has_idioms if al_truthy(has_pure) else None) if al_truthy(js_ok) else None)
                                    if al_truthy(py_ok)
                                    else None
                                ))
                    )((
                            (
                                (
                                    xar_str_contains_p(rs_out, "pub struct ")
                                    if al_truthy(xar_str_contains_p(ts_out, "export interface "))
                                    else None
                                )
                                if al_truthy(xar_str_contains_p(js_out, "function "))
                                else None
                            )
                            if al_truthy(xar_has_all(py_out, "@dataclass(frozen=True)", "match "))
                            else None
                        ))
            )((
                    xar_has_all(js_out, "pure view (js)", "0 effectful")
                    if al_truthy(xar_has_all(py_out, "pure view (python)", "0 effectful"))
                    else None
                ))
        ))
    )

# Self-test verifying pure-by-default banners, static capability comments/tags (`!io`, `!fs-ro`,
# `!dyn`, `!exec`), and absence of legacy `!pure`/`!IMPURE` markers.
# !caps: (!io !fs !exec)
def xar_st_effects_pure_by_default(td):
    src = ("(def pure-add ((x i64) (y i64)) -> i64 (+ x y))\n" + "(def log-msg ((s str)) -> i64 !io (print s) 0)\n" + "(def read-and-log ((p str)) -> i64 (!io !fs-ro) (print (read-file p)) 0)\n" + "(def apply-dyn ((f (fn (i64) i64)) (x i64)) -> i64 !dyn (funcall f x))\n" + "(def run-cmd ((cmd str)) -> i64 !exec (car (sys-exec (list cmd) \"\")))\n")
    return xar_with_parsed(
        "effects-pure-by-default",
        forms,
        src,
        (
            lambda py_out, _d1, _s1, ef1, _l1:
                xar_st_m_render(forms, js_out("js")(ts_out("ts"), rs_out("rust")), (
                    lambda cmp_out, _d5, _s5, ef5, _l5:
                        xar_with_py_js_check(
                            td,
                            "eff",
                            py_out,
                            js_out,
                            py_ok,
                            py_err,
                            js_ok,
                            js_err,
                            (
                                lambda re_cmp:
                                    (
                                        lambda no_legacy:
                                            (
                                                lambda has_banner:
                                                    (
                                                        lambda has_caps:
                                                            (
                                                                lambda ok:
                                                                    xar_st_report("effects-pure-by-default", ok, (
                                                                        "py ast.parse=0, js node--check=0, pure-by-default & !io/!fs-ro/!dyn/!exec ok"
                                                                        if al_truthy(ok)
                                                                        else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + xar_st_m_flags("leg"(no_legacy), "bnr"(has_banner), "caps"(has_caps)) + " py_err=" + py_err + " js_err=" + js_err)
                                                                    ))
                                                            )((
                                                                    (
                                                                        ((has_caps if al_truthy(has_banner) else None) if al_truthy(no_legacy) else None)
                                                                        if al_truthy(js_ok)
                                                                        else None
                                                                    )
                                                                    if al_truthy(py_ok)
                                                                    else None
                                                                ))
                                                    )((
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            xar_has_all(cmp_out, "-> i64 !io", "-> i64 (!io !fs-ro)", "-> i64 !dyn")
                                                                            if (not (head(re_cmp) is None))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xar_has_all(rs_out, "// !caps: !dyn\n", "// !caps: (!io !fs-ro)\n"))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xar_str_contains_p(ts_out, "@caps !dyn"))
                                                                    else None
                                                                )
                                                                if al_truthy(xar_has_all(js_out, "@caps !io", "@caps (!io !fs-ro)", "@caps !dyn"))
                                                                else None
                                                            )
                                                            if al_truthy(xar_has_all(
                                                                py_out,
                                                                "# !caps: !io\n",
                                                                "# !caps: (!io !fs-ro)\n",
                                                                "# !caps: !dyn\n",
                                                                "# !caps: !exec\n"
                                                            ))
                                                            else None
                                                        ))
                                            )((
                                                    (
                                                        (
                                                            xar_str_contains_p(js_out, "[Alien pure view (js) | 5 fns, 0 structs | 4 effectful]")
                                                            if al_truthy(xar_has_all(
                                                                py_out,
                                                                "[Alien pure view (python) | 5 fns, 0 structs | 4 effectful]",
                                                                "effects: sys-exec=1"
                                                            ))
                                                            else None
                                                        )
                                                        if al_num_eq(ef5, 4)
                                                        else None
                                                    )
                                                    if al_num_eq(ef1, 4)
                                                    else None
                                                ))
                                    )((
                                            al_bool((not al_truthy(xar_str_contains_p(py_out, "!IMPURE")))) and
                                            (
                                                al_bool((not al_truthy(xar_str_contains_p(js_out, "!IMPURE")))) and
                                                (
                                                    al_bool((not al_truthy(xar_str_contains_p(py_out, "!pure")))) and
                                                    al_bool((not al_truthy(xar_str_contains_p(js_out, "@pure"))))
                                                )
                                            )
                                        ))
                            )(xar_parse_lisp(cmp_out))
                        )
                )(*(xar_render_program(forms, "compact", None))))
        )(*(xar_render_program(forms, "py", None)))
    )

# Stress self-test rendering `bench/mini_alien.aln` (when present) to Python and JS and
# syntax-checking both.
# !caps: (!io !fs !exec)
def xar_st_mini_alien(td):
    if (not al_truthy(xar_regular_file_p("bench/mini_alien.aln"))):
        return xar_st_report("stress-mini-alien", True, "skipped (bench/mini_alien.aln not in cwd)")
    else:
        t0 = sys_time_ns()
        return xar_with_parsed(
            "stress-mini-alien",
            forms,
            read_file("bench/mini_alien.aln"),
            (
                lambda py_out, df, _st, _imp, pyl:
                    (
                        lambda js_out, _df2, _st2, _imp2, jsl:
                            (
                                lambda dt_ms:
                                    xar_with_py_js_check(
                                        td,
                                        "mini",
                                        py_out,
                                        js_out,
                                        py_ok,
                                        py_err,
                                        js_ok,
                                        js_err,
                                        (
                                            lambda ok:
                                                xar_st_report("stress-mini-alien", ok, (
                                                    ("defuns=" + str(df) + " py_lines=" + str(pyl) + " js_lines=" + str(jsl) + " render_ms=" + dt_ms)
                                                    if al_truthy(ok)
                                                    else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + " py_err=" + py_err + " js_err=" + js_err)
                                                ))
                                        )((js_ok if al_truthy(py_ok) else None))
                                    )
                            )(xar_format_ms((sys_time_ns() - t0)))
                    )(*(xar_render_program(forms, "js", None)))
            )(*(xar_render_program(forms, "py", None)))
        )

# Self-test checking gradual type hints, PEP 484 / JSDoc / TS / Rust signatures, typed containers,
# and short alias ops across all 4 target languages.
# !caps: (!io !fs !exec)
def xar_st_typed_hints(td):
    src = ("(defstruct point (x i64) (y i64))\n" + "(defstruct box (val f64))\n" + "(defstruct legacy-pt (x y))\n" + "(defstruct node (tag sym) val (next any))\n" + "(struct pair-box (a i64) (b str))\n" + "(defun add-pts ((a point) (b point)) -> point\n" + "  (let (((x i64) (fx+ (point-x a) (point-x b)))\n" + "        ((y i64) (fx+ (point-y a) (point-y b))))\n" + "    (make-point x y)))\n" + "(defun-local stats-fn ((xs (list i64)) (m (map str i64)) (fv f64-vec) n (f (fn (i64) i64))) -> (values i64 str)\n" + "  (let* (((k i64) (funcall f (vec-ref xs 0)))\n" + "         (v (f64-vec-ref fv 0)))\n" + "    (values (fx+ k (map-get m \"a\")) (number-to-string n))))\n" + "(def short-ops ((s str) (xs (list i64)) (v f64)) -> (values i64 str)\n" + "  (bind (k c) (values (len xs) (byte s 0))\n" + "    (let* ((m0 (map))\n" + "           (m1 (map \"a\" k \"b\" c))\n" + "           (m2 (put m1 \"c\" (int v)))\n" + "           (m3 (del m2 \"b\"))\n" + "           (ok (has m3 \"a\"))\n" + "           (g (get m3 \"a\"))\n" + "           (s1 (cat (sub s 0 1) (str g)))\n" + "           (x0 (at xs 0))\n" + "           (sy (sym s1)))\n" + "      (values (if ok (+ x0 g) 0) (str sy)))))\n" + "(def- local-inc ((x i64)) -> i64 (+ x 1))\n")
    return xar_with_parsed(
        "typed-hints-all-langs",
        forms,
        src,
        xar_st_m_render(forms, py_out("py")(js_out("js"), ts_out("ts"), rs_out("rust")), xar_with_py_js_check(
            td,
            "ty",
            py_out,
            js_out,
            py_ok,
            py_err,
            js_ok,
            js_err,
            (
                lambda py_chk:
                    (
                        lambda js_chk:
                            (
                                lambda ts_chk:
                                    (
                                        lambda rs_chk:
                                            (
                                                lambda ok:
                                                    xar_st_report("typed-hints-all-langs", ok, (
                                                        "py ast.parse=0 + PEP484, js node--check=0 + JSDoc, ts/rust typed ok"
                                                        if al_truthy(ok)
                                                        else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + xar_st_m_flags("py_chk"(py_chk), "js_chk"(js_chk), "ts_chk"(ts_chk), "rs_chk"(rs_chk)) + " py_err=" + py_err + " js_err=" + js_err)
                                                    ))
                                            )((
                                                    (
                                                        (
                                                            ((rs_chk if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None)
                                                            if al_truthy(py_chk)
                                                            else None
                                                        )
                                                        if al_truthy(js_ok)
                                                        else None
                                                    )
                                                    if al_truthy(py_ok)
                                                    else None
                                                ))
                                    )(xar_has_all(
                                            rs_out,
                                            "pub fn add_pts(a: Point, b: Point) -> Point",
                                            "pub x: i64,",
                                            "pub val: f64,",
                                            "HashMap<String, i64>",
                                            "Vec<f64>",
                                            "pub struct PairBox",
                                            "pub fn short_ops(s: String, xs: Vec<i64>, v: f64) -> (i64, String)",
                                            "HashMap::new()",
                                            "HashMap::from([(\"a\", k), (\"b\", c)])",
                                            "al_at(s, 0)",
                                            "(v as i64)",
                                            "g.to_string()"
                                        ))
                            )(xar_has_all(
                                    ts_out,
                                    "export function addPts(a: Point, b: Point): Point",
                                    "readonly x: bigint;",
                                    "readonly val: number;",
                                    "ReadonlyMap<string, bigint>",
                                    "Float64Array",
                                    "export interface PairBox",
                                    "export function shortOps(s: string, xs: readonly bigint[], v: number): [bigint, string]",
                                    "new Map()",
                                    "al_len(xs)"
                                ))
                    )(xar_has_all(
                            js_out,
                            "@param {Point}",
                            "@returns {Point}",
                            "new Map([[\"a\", k], [\"b\", c]])",
                            "al_at(s, 0n)",
                            "al_int(v)"
                        ))
            )(xar_has_all(
                    py_out,
                    "def add_pts(a: Point, b: Point) -> Point:",
                    "x: int",
                    "val: float",
                    "list[int]",
                    "dict[str, int]",
                    "list[float]",
                    "tuple[int, str]",
                    "y: object",
                    "class PairBox:",
                    "def short_ops(s: str, xs: list[int], v: float) -> tuple[int, str]:",
                    "al_at(s, 0)",
                    "al_int(v)",
                    "map_del(m2, \"b\")",
                    "def local_inc(x: int) -> int:"
                ))
        ))
    )

# Self-test verifying source-preserving compact rewriting: canonical renames, preserved
# comments/quotes, shadowing safety, size shrink, and re-parse parity.
# !caps: !io
def xar_st_compact():
    src = ("; keep-this-comment!\n" + "(defstruct pt (x i64) (y i64))\n" + "(defun-local helper ((n i64)) -> i64 (fx+ n 1))\n" + "(defun process ((s str) (i i64) (v vec) (fv f64-vec)) -> i64\n" + "  (mv-let (a b) (values (string-length s) (vec-ref v 0))\n" + "    (let* ((m0 (make-map))\n" + "           (m1 (map-put m0 \"k\" (number-to-string a)))\n" + "           (g (map-get m1 \"k\"))\n" + "           (c (char-code-at s i))\n" + "           (msg (string-append g \"\\n\\\"ok\\\"\"))\n" + "           (q '(defun string-append map-get))\n" + "           (fv-ok (fx+ (f64-vec-len fv) (f64->int (f64-vec-ref fv 0))))\n" + "           (sh1 (let ((str \"x\")) (number-to-string 5)))\n" + "           (sh2 (let ((sub (lambda (x) x))) (sub 1)))\n" + "           (sh3 (let ((string-length (lambda (x) x)) (sub 1))\n" + "                  (fx+ (string-length sub) (len msg)))))\n" + "      (fx+ (helper b) (fx+ c (fx+ (string-length (car q)) (fx+ fv-ok (fx+ (string-length sh1) (fx+ sh2 sh3)))))))))\n")
    return xar_with_parsed(
        "compact-rerender-roundtrip",
        forms,
        src,
        (
            lambda cmp_out:
                (
                    lambda has_renames:
                        (
                            lambda has_comment:
                                (
                                    lambda has_quote:
                                        (
                                            lambda has_f64vec:
                                                (
                                                    lambda has_shadow:
                                                        (
                                                            lambda has_types:
                                                                (
                                                                    lambda shrank_ok:
                                                                        (
                                                                            lambda reparsed_std:
                                                                                (
                                                                                    lambda reparsed_fast:
                                                                                        (
                                                                                            lambda parse_ok:
                                                                                                (
                                                                                                    lambda ok:
                                                                                                        xar_st_report("compact-rerender-roundtrip", ok, (
                                                                                                            "renames, comments, f64-vec, quote-safety, shadowing, shrink, and parse-lisp ok"
                                                                                                            if al_truthy(ok)
                                                                                                            else ("renames=" + xar_st_m_tf(has_renames) + xar_st_m_flags("comment"(has_comment), "quote"(has_quote), "f64vec"(has_f64vec), "shadow"(has_shadow), "types"(has_types), "shrink"(shrank_ok), "parse"(parse_ok)))
                                                                                                        ))
                                                                                                )((
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        ((parse_ok if al_truthy(shrank_ok) else None) if al_truthy(has_types) else None)
                                                                                                                        if al_truthy(has_shadow)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(has_f64vec)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(has_quote)
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(has_comment)
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(has_renames)
                                                                                                        else None
                                                                                                    ))
                                                                                        )((
                                                                                                al_bool((not (head(reparsed_fast) is None))) and
                                                                                                (
                                                                                                    al_bool(al_num_eq(xar_proper_list_len(reparsed_std), 3)) and
                                                                                                    al_bool(al_num_eq(xar_proper_list_len(tail(reparsed_fast)), 3))
                                                                                                )
                                                                                            ))
                                                                                )(xar_parse_lisp(cmp_out))
                                                                        )(xa_std_parse_lisp(cmp_out))
                                                                )((
                                                                        al_bool((al_len(cmp_out) < al_len(src))) and
                                                                        al_bool(al_num_eq(xar_count_lines(cmp_out), xar_count_lines(src)))
                                                                    ))
                                                        )(xar_str_contains_p(cmp_out, "((s str) (i i64) (v vec) (fv f64-vec)) -> i64"))
                                                )(xar_has_all(cmp_out, "(number-to-string 5)", "(sub 1)", "(string-length sub)"))
                                        )(xar_has_all(cmp_out, "(f64-vec-len fv)", "(f64-vec-ref fv 0)"))
                                )(xar_str_contains_p(cmp_out, "'(defun string-append map-get)"))
                        )(xar_str_contains_p(cmp_out, "; keep-this-comment!"))
                )(xar_has_all(
                        cmp_out,
                        "(def ",
                        "(def- ",
                        "(struct ",
                        "(bind ",
                        "(map)",
                        "(cat ",
                        "(get ",
                        "(number-to-string a)",
                        "(vec-ref v 0)",
                        "(char-code-at s i)"
                    ))
        )(xar_st_m_rcmp_src(src, forms, {}))
    )

# Self-test checking `(requires ...)` / `(ensures ...)` contract emission plus `i64-vec`, `f64-vec`,
# and `xa-jit-sandbox` rendering across all 5 targets.
# !caps: (!io !fs !exec)
def xar_st_contracts(td):
    src = ("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n" + "  (requires (<= lo hi))\n" + "  (ensures (and (>= result lo) (<= result hi)))\n" + "  (if (< x lo) lo (if (> x hi) hi x)))\n" + "(def vec-op-demo ((xs i64-vec) (fv f64-vec) (g f64-vec)) -> i64\n" + "  (requires (> (vec-len xs) 0))\n" + "  (ensures (>= result 0))\n" + "  (let* ((v1 (i64-vec-make 3 1))\n" + "         (v2 (i64-vec-from-list '(1 2 3)))\n" + "         (v3 (i64-vec-set v1 0 9))\n" + "         (s1 (i64-vec-sum v3))\n" + "         (fv2 (f64-vec-set fv 0 (f64 1)))\n" + "         (fsum (f64-vec-sum (f64-vec-scale (f64-vec-mul (f64-vec-add fv2 g) fv) (f64 2))))\n" + "         (jb (xa-jit-sandbox '((def id (z) z)) \"id\" '(1))))\n" + "    (if (and (i64-vecp v2) (f64-vecp fv)) (+ (i64-vec-len xs) (+ (i64-vec-ref v2 0) (+ s1 (int fsum)))) jb)))\n")
    return xar_with_parsed(
        "contracts-and-wave1",
        forms,
        src,
        xar_st_m_render(forms, py_out("py")(js_out("js"), ts_out("ts"), rs_out("rust")), (
            lambda cmp_out:
                xar_with_py_js_check(
                    td,
                    "ctr",
                    py_out,
                    js_out,
                    py_ok,
                    py_err,
                    js_ok,
                    js_err,
                    (
                        lambda py_chk:
                            (
                                lambda js_chk:
                                    (
                                        lambda ts_chk:
                                            (
                                                lambda rs_chk:
                                                    (
                                                        lambda cmp_chk:
                                                            (
                                                                lambda ok:
                                                                    xar_st_report("contracts-and-wave1", ok, (
                                                                        "py/js/ts/rust/compact contracts + i64-vec/f64-vec/sandbox ok"
                                                                        if al_truthy(ok)
                                                                        else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + xar_st_m_flags("py_chk"(py_chk), "js_chk"(js_chk), "ts_chk"(ts_chk), "rs_chk"(rs_chk), "cmp_chk"(cmp_chk)) + " py_err=" + py_err + " js_err=" + js_err)
                                                                    ))
                                                            )((
                                                                    (
                                                                        (
                                                                            (
                                                                                ((cmp_chk if al_truthy(rs_chk) else None) if al_truthy(ts_chk) else None)
                                                                                if al_truthy(js_chk)
                                                                                else None
                                                                            )
                                                                            if al_truthy(py_chk)
                                                                            else None
                                                                        )
                                                                        if al_truthy(js_ok)
                                                                        else None
                                                                    )
                                                                    if al_truthy(py_ok)
                                                                    else None
                                                                ))
                                                    )(xar_has_all(
                                                            cmp_out,
                                                            "(requires (<= lo hi))",
                                                            "(requires (> (vec-len xs) 0))",
                                                            "(f64-vec-set ",
                                                            "(f64-vecp fv)",
                                                            "(ensures (>= result 0))"
                                                        ))
                                            )(xar_has_all(
                                                    rs_out,
                                                    "debug_assert!((lo <= hi));",
                                                    "debug_assert!(((result >= lo) && (result <= hi)));",
                                                    "xs: Vec<i64>",
                                                    "f64_vec_set(",
                                                    "let result ="
                                                ))
                                    )(xar_has_all(
                                            ts_out,
                                            "@requires (lo <= hi)",
                                            "@ensures ((result >= lo) && (result <= hi))",
                                            "f64VecSet(",
                                            "xs: bigint[]"
                                        ))
                            )(xar_has_all(
                                    js_out,
                                    "@requires (lo <= hi)",
                                    "@ensures ((result >= lo) && (result <= hi))",
                                    "f64VecSet(",
                                    "(fv instanceof Float64Array)",
                                    "@param {bigint[]} xs"
                                ))
                    )(xar_has_all(
                            py_out,
                            "assert (lo <= hi), \"requires\"",
                            "assert ((result >= lo) and (result <= hi)), \"ensures\"",
                            "return result",
                            "xs: list[int]",
                            "f64_vec_set(",
                            "isinstance(fv, list)",
                            "sum("
                        ))
                )
        )(xar_st_m_rcmp_src(src, forms, {})))
    )

# Self-test checking `(data ...)` ADTs, recursive Rust `Box<T>`, `t`/`else` match defaults,
# `(decreases ...)` comments, and mmap/Unix-socket I/O accounting.
# !caps: (!io !fs !exec)
def xar_st_adt_and_decreases(td):
    src = ("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n" + "(def eval-expr ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit n) n)\n" + "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n" + "(def sample-expr () -> Expr\n" + "  (Add (Lit 2) (Lit 3)))\n" + "(def is-lit ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit _) 1)\n" + "    (t 0)))\n" + "(def is-lit-expr ((e Expr)) -> i64\n" + "  (+ 0 (match e\n" + "         ((Lit _) 1)\n" + "         (t 0))))\n" + "(def is-add ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Add _ _) 1)\n" + "    (else 0)))\n" + "(def bool-t ((b bool)) -> i64\n" + "  (match b\n" + "    (t 1)\n" + "    (else 0)))\n" + "(def sum-to ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (>= result 0))\n" + "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n" + "(def wave1-demo ((p str) (a f64) (x f64-vec) (y f64-vec)) -> i64\n" + "  (let* ((raw (mmap-file p))\n" + "         (ax (f64-vec-axpy a x y))\n" + "         (st (xa-jit-sandbox-stats))\n" + "         (srv (unix-listen \"/tmp/s\"))\n" + "         (cli (unix-connect \"/tmp/s\"))\n" + "         (acc (unix-accept srv))\n" + "         (ln (unix-read-line acc))\n" + "         (wr (unix-write cli \"ok\")))\n" + "    (unix-close acc)\n" + "    (unix-close cli)\n" + "    (unix-close srv)\n" + "    (+ (len raw) (+ (f64-vec-len ax) (+ (len st) (+ (len ln) wr))))))\n")
    return xar_with_parsed(
        "adt-and-decreases",
        forms,
        src,
        xar_st_m_render(forms, py_out("py")(js_out("js"), ts_out("ts"), rs_out("rust")), (
            lambda cmp_out:
                xar_with_py_js_check(
                    td,
                    "adt",
                    py_out,
                    js_out,
                    py_ok,
                    py_err,
                    js_ok,
                    js_err,
                    (
                        lambda py_chk:
                            (
                                lambda js_chk:
                                    (
                                        lambda ts_chk:
                                            (
                                                lambda rs_chk:
                                                    (
                                                        lambda cmp_fast:
                                                            (
                                                                lambda cmp_chk:
                                                                    (
                                                                        lambda ok:
                                                                            xar_st_report("adt-and-decreases", ok, (
                                                                                "py ast.parse=0, js node--check=0, ts/rust/compact data + decreases + wave1 ok"
                                                                                if al_truthy(ok)
                                                                                else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + xar_st_m_flags("py_chk"(py_chk), "js_chk"(js_chk), "ts_chk"(ts_chk), "rs_chk"(rs_chk), "cmp_chk"(cmp_chk)) + " py_err=" + py_err + " js_err=" + js_err)
                                                                            ))
                                                                    )((
                                                                            (
                                                                                (
                                                                                    (
                                                                                        ((cmp_chk if al_truthy(rs_chk) else None) if al_truthy(ts_chk) else None)
                                                                                        if al_truthy(js_chk)
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(py_chk)
                                                                                    else None
                                                                                )
                                                                                if al_truthy(js_ok)
                                                                                else None
                                                                            )
                                                                            if al_truthy(py_ok)
                                                                            else None
                                                                        ))
                                                            )((
                                                                    xar_has_all(cmp_out, "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(decreases n)")
                                                                    if (not (head(cmp_fast) is None))
                                                                    else None
                                                                ))
                                                    )(xar_parse_lisp(cmp_out))
                                            )(xar_has_all(
                                                    rs_out,
                                                    "#[derive(Debug, Clone, PartialEq)]",
                                                    "pub enum Expr",
                                                    "Lit(i64),",
                                                    "Add(Box<Expr>, Box<Expr>),",
                                                    "Expr::Add(Box::new(Expr::Lit(2)), Box::new(Expr::Lit(3)))",
                                                    "_ => {",
                                                    "true => {",
                                                    "// decreases: n"
                                                ))
                                    )(xar_has_all(
                                            ts_out,
                                            "export type Expr = ",
                                            "export function Lit(",
                                            "export function Add(",
                                            "} else {",
                                            "(__xar_m === true)",
                                            "// decreases: n"
                                        ))
                            )(xar_has_all(
                                    js_out,
                                    "@typedef",
                                    "function Lit(n)",
                                    "function Add(a, b)",
                                    "} else {",
                                    "(__xar_m === true)",
                                    "// decreases: n",
                                    "mmapFile(",
                                    "f64VecAxpy("
                                ))
                    )(xar_has_all(
                            py_out,
                            "@dataclass(frozen=True)",
                            "class Lit:",
                            "class Add:",
                            "Expr = Lit | Add",
                            "case _:",
                            "case True:",
                            "(1 if isinstance(",
                            "# decreases: n",
                            "assert (n >= 0), \"requires\"",
                            "assert (result >= 0), \"ensures\"",
                            "mmap_file(",
                            "f64_vec_axpy(",
                            "xa_jit_sandbox_stats(",
                            "unix_listen(",
                            "effects: xa-jit-call=1, io=9"
                        ))
                )
        )(xar_st_m_rcmp_src(src, forms, {})))
    )

# Self-test checking 0-field ADT constructors, original-case PascalCase preservation, collision-free
# JS/TS `_tag`, comment `*/`/newline sanitization, and `_xa_m0` hygiene.
# !caps: (!io !fs !exec)
def xar_st_security_fixes(td):
    src = ("(data Opt (None) (Some (val i64)))\n" + "(data TagNode (Leaf (tag sym)) (EmptyVal))\n" + "(def opt-or ((o Opt) (d i64)) -> i64\n" + "  (match o (None d) ((Some v) v)))\n" + "(def mk-none () -> Opt None)\n" + "(def mk-empty-tag () -> TagNode EmptyVal)\n" + "(def match-tag ((n TagNode)) -> sym\n" + "  (match n (EmptyVal 'empty) ((Leaf v) v)))\n" + "(def cmt-safe ((s str) (n i64)) -> i64\n" + "  (requires (equal s \"*/ alert(1) /*\"))\n" + "  (decreases \"a\\nb\")\n" + "  n)\n" + "(def py-sym-match ((_g0 i64) (x any)) -> i64\n" + "  (match x ('ok _g0) (_ 0)))\n")
    return xar_with_parsed(
        "security-fixes",
        forms,
        src,
        xar_st_m_render_src(src, forms, py_out("py")(js_out("js"), ts_out("ts"), rs_out("rust")), xar_with_py_js_check(
            td,
            "sec",
            py_out,
            js_out,
            py_ok,
            py_err,
            js_ok,
            js_err,
            (
                lambda san_nl:
                    (
                        lambda py_chk:
                            (
                                lambda js_chk:
                                    (
                                        lambda ts_chk:
                                            (
                                                lambda rs_chk:
                                                    (
                                                        lambda ok:
                                                            xar_st_report("security-fixes", ok, (
                                                                "0-field ADT, CamelCase TagNode/EmptyVal, JS/TS _tag, comment sanitize, py _xa_m0 ok"
                                                                if al_truthy(ok)
                                                                else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + xar_st_m_flags("py_chk"(py_chk), "js_chk"(js_chk), "ts_chk"(ts_chk), "rs_chk"(rs_chk)) + " py_err=" + py_err + " js_err=" + js_err)
                                                            ))
                                                    )((
                                                            (
                                                                (
                                                                    ((rs_chk if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None)
                                                                    if al_truthy(py_chk)
                                                                    else None
                                                                )
                                                                if al_truthy(js_ok)
                                                                else None
                                                            )
                                                            if al_truthy(py_ok)
                                                            else None
                                                        ))
                                            )(xar_has_all(
                                                    rs_out,
                                                    "Opt::None",
                                                    "pub enum TagNode",
                                                    "TagNode::EmptyVal =>",
                                                    "// decreases: \"a\\nb\""
                                                ))
                                    )(xar_st_m_chk(ts_out, _has(
                                            "return None();",
                                            "export type TagNode =",
                                            "return EmptyVal();",
                                            "{ _tag: \"Leaf\"; tag:",
                                            "_tag === \"EmptyVal\"",
                                            "// decreases: \"a\\nb\"",
                                            "* / alert(1)"
                                        ), _no("*/ alert(1)")))
                            )(xar_st_m_chk(js_out, _has(
                                    "return None();",
                                    "=== \"None\"",
                                    "_tag: \"Leaf\", tag",
                                    "return EmptyVal();",
                                    "_tag === \"EmptyVal\"",
                                    "// decreases: \"a\\nb\"",
                                    "* / alert(1)"
                                ), _no("*/ alert(1)")))
                    )((
                            xar_has_all(
                                py_out,
                                "return None_()",
                                "case None_():",
                                "class EmptyVal:",
                                "TagNode = Leaf | EmptyVal",
                                "return EmptyVal()",
                                "case EmptyVal():",
                                "_xa_m0",
                                "# decreases: \"a\\nb\""
                            )
                            if al_truthy(san_nl)
                            else None
                        ))
            )(al_equal(xar_sanitize_comment("a\nb*/c", True), "a b* /c"))
        ))
    )

# Self-test covering generic ADTs/structs, parameter/return refinements, `:when` guards,
# `with-arena`, `par-let`, `recv-match`, typed arrays, and `(module ...)`.
# !caps: (!io !fs !exec)
def xar_st_sprint234(td):
    src = ("(data (Option a) (None) (Some (val a)))\n" + "(data (Result a e) (Ok (val a)) (Err (err e)))\n" + "(struct (Box a) (val a))\n" + "(data Msg (Ping (n i64)))\n" + "(def mk-opt ((x i64 (> x 0))) -> (Option i64)\n" + "  (Some x))\n" + "(def unwrap-pos ((o (Option i64))) -> (i64 (>= result 0)) (!io !fs-ro)\n" + "  (match o\n" + "    ((Some v) :when (> v 0) v)\n" + "    ((Some v) 0)\n" + "    (None 0)))\n" + "(def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n" + "  (funcall f x))\n" + "(def vec-work ((a !f32-vec) (b i32-vec) (c u8-vec)) -> f64\n" + "  (with-arena\n" + "    (let (((tmp !f32-vec) (f32-vec-make 4 (f64 \"1.0\"))))\n" + "      (let ((d (f32-vec-dot a tmp))\n" + "            (s1 (i32-vec-sum b))\n" + "            (idx (u8-vec-find c 65 0)))\n" + "        (if (>= idx 0) (+ d (f64 s1)) d)))))\n" + "(def check-res ((r (Result i64 str))) -> i64\n" + "  (match r\n" + "    ((Ok v) :when (> v 10) v)\n" + "    ((Ok v) (unwrap-pos (Some v)))\n" + "    ((Err _) -1)))\n" + "(def guard-fall ((x i64)) -> i64\n" + "  (match x\n" + "    (n :when (> n 5) n)\n" + "    (_ 0)))\n" + "(def wait-msg () -> i64\n" + "  (recv-match\n" + "    ((Ping v) :when (> v 0) v)\n" + "    ((:after 50) 0)))\n" + "(def par-demo ((xs (list i64)) (f (fn (i64) i64))) -> i64\n" + "  (par-let (((a i64) (force (future 10)))\n" + "            (b (if (futurep (future 1)) 1 0)))\n" + "    (let ((ys (pmap-vec f xs)))\n" + "      (+ (+ a b) (pfold (lambda (x) x) (lambda (acc v) (+ acc v)) 0 ys)))))\n" + "(module Geo\n" + "  (export norm2)\n" + "  (import Extra :only (helper) :as ex)\n" + "  (def norm2 ((x i64)) -> i64\n" + "    (+ (ex/helper x) 1)))\n")
    return xar_with_parsed(
        "sprint234",
        forms,
        src,
        xar_st_m_render_src(src, forms, py_out("py")(js_out("js"), ts_out("ts"), rs_out("rust"), cmp_src(_cmp_src, None)), (
            lambda cmp_ast:
                xar_with_py_js_check(
                    td,
                    "sp234",
                    py_out,
                    js_out,
                    py_ok,
                    py_err,
                    js_ok,
                    js_err,
                    (
                        lambda re_src:
                            (
                                lambda re_ast:
                                    (
                                        lambda py_chk:
                                            (
                                                lambda js_chk:
                                                    (
                                                        lambda ts_chk:
                                                            (
                                                                lambda rs_chk:
                                                                    (
                                                                        lambda cmp_chk:
                                                                            (
                                                                                lambda ok:
                                                                                    xar_st_report("sprint234", ok, (
                                                                                        "py ast.parse=0, js node--check=0, generics/caps/refinements/vecs/when/arena/recv/module ok"
                                                                                        if al_truthy(ok)
                                                                                        else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + xar_st_m_flags("py_chk"(py_chk), "js_chk"(js_chk), "ts_chk"(ts_chk), "rs_chk"(rs_chk), "cmp_chk"(cmp_chk)) + " py_err=" + py_err + " js_err=" + js_err)
                                                                                    ))
                                                                            )((
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                ((cmp_chk if al_truthy(rs_chk) else None) if al_truthy(ts_chk) else None)
                                                                                                if al_truthy(js_chk)
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(py_chk)
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(js_ok)
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(py_ok)
                                                                                    else None
                                                                                ))
                                                                    )((
                                                                            (
                                                                                (
                                                                                    xar_has_all(
                                                                                        cmp_ast,
                                                                                        "!f32-vec",
                                                                                        "(!io !fs-ro)",
                                                                                        "-> i64 !dyn",
                                                                                        ":when",
                                                                                        "(with-arena",
                                                                                        "(par-let",
                                                                                        "(pmap-vec",
                                                                                        "(pfold",
                                                                                        "(recv-match",
                                                                                        "(module geo"
                                                                                    )
                                                                                    if al_truthy(xar_has_all(
                                                                                        cmp_src,
                                                                                        "(Option a)",
                                                                                        "!f32-vec",
                                                                                        "(!io !fs-ro)",
                                                                                        "-> i64 !dyn",
                                                                                        "(x i64 (> x 0))",
                                                                                        "-> (i64 (>= result 0))",
                                                                                        ":when",
                                                                                        "(with-arena",
                                                                                        "(par-let",
                                                                                        "(recv-match",
                                                                                        "(module Geo"
                                                                                    ))
                                                                                    else None
                                                                                )
                                                                                if (not (head(re_ast) is None))
                                                                                else None
                                                                            )
                                                                            if (not (head(re_src) is None))
                                                                            else None
                                                                        ))
                                                            )(xar_has_all(
                                                                    rs_out,
                                                                    "pub enum Option<A>",
                                                                    "pub struct Box<A>",
                                                                    "Option<i64>",
                                                                    "Result<i64, String>",
                                                                    "// !caps: !dyn",
                                                                    "if (v > 0) =>",
                                                                    "pub mod geo",
                                                                    "ex::helper",
                                                                    "// par-let",
                                                                    "pmap_vec",
                                                                    "Vec<f32>"
                                                                ))
                                                    )(xar_has_all(
                                                            ts_out,
                                                            "type Option<A> =",
                                                            "type Result<A, E> =",
                                                            "interface Box<A>",
                                                            "Option<bigint>",
                                                            "Result<bigint, string>",
                                                            "@caps !dyn",
                                                            "namespace geo",
                                                            "ex.helper",
                                                            "// par-let",
                                                            "pmapVec",
                                                            "Float32Array"
                                                        ))
                                            )(xar_st_m_chk(js_out, _has(
                                                    "f32VecDot",
                                                    "@caps (!io !fs-ro)",
                                                    "@caps !dyn",
                                                    "with-arena",
                                                    "// par-let",
                                                    "pmapVec",
                                                    "pfold",
                                                    "recv-match",
                                                    "ex.helper",
                                                    "&&"
                                                ), _no("@pure")))
                                    )(xar_st_m_chk(py_out, _has(
                                            "Generic[A]",
                                            "Option[int]",
                                            "Result[int, str]",
                                            "f32_vec_dot",
                                            "if (v > 0):",
                                            "if (n > 5):",
                                            "# with-arena",
                                            "# par-let",
                                            "pmap_vec",
                                            "pfold",
                                            "futurep",
                                            "force(future(10))",
                                            "# recv-match",
                                            "pure view (python)",
                                            "2 effectful",
                                            "# !caps: (!io !fs-ro)",
                                            "# !caps: !dyn",
                                            "ex.helper",
                                            "!unique"
                                        ), _no("!pure")))
                            )(xar_parse_lisp(cmp_ast))
                    )(xar_parse_lisp(cmp_src))
                )
        )(xar_st_m_r(forms, "compact", None)))
    )

# Alien fixture program exercising injective mangling, floored `/`/`mod`, parallel `let`, Alien
# truthiness, `eq`/`equal`, negative `at`, `fx` wrap, and BigInt literals.
def xar_st_fid_src():
    return ("(def foo-bar (x) (+ x 1))\n" + "(def foo_bar (x) (+ x 1000))\n" + "(def a? (x) x)\n" + "(def a-p (x) x)\n" + "(def class (x) x)\n" + "(def class_ (x) x)\n" + "(def calls () (list (foo-bar 1) (foo_bar 1) (a? 1) (a-p 1) (class 1) (class_ 1)))\n" + "(def divs (a b) (list (/ a b) (mod a b) (fx/ a b) (fxmod a b)))\n" + "(def lets () (let ((x 1) (y 2)) (let ((x y) (y x)) (list x y))))\n" + "(def lets2 () (let ((x 1)) (let* ((f (lambda () x)) (x 2)) (list (f) x))))\n" + "(def truthy (x) (if x 'yes 'no))\n" + "(def andor (a b) (list (and a b) (or a b) (not a) (or (f a) 0) (and (= a 1) 42) (if (and (< a 1) (g b)) 1 2)))\n" + "(def idx (v) (list (at v -1) (at v 0) (vec-ref v -2) (vec-ref v 1)))\n" + "(def fxs (a) (list (fx+ a 1) (fx* a a) (fxshl a 3) (fx- a)))\n" + "(def eqs (a b) (list (equal a b) (eq a b) (= a b)))\n" + "(def big () 100000000000000000000)\n")

# Self-test verifying semantics-preserving rendering of injective mangling, floored division/modulo,
# parallel `let`, truthiness, equality, indexing, 61-bit wrap, and BigInts.
# !caps: (!io !fs !exec)
def xar_st_fidelity(td):
    return xar_with_parsed(
        "render-fidelity",
        forms,
        xar_st_fid_src(),
        xar_st_m_render(forms, py("py")(js("js"), ts("ts"), rs("rust")), xar_with_py_js_check(
            td,
            "fid",
            py,
            js,
            py_ok,
            py_err,
            js_ok,
            js_err,
            (
                lambda m_py:
                    (
                        lambda m_js:
                            (
                                lambda m_rs:
                                    (
                                        lambda d_py:
                                            (
                                                lambda d_js:
                                                    (
                                                        lambda d_ts:
                                                            (
                                                                lambda d_rs:
                                                                    (
                                                                        lambda l_rs:
                                                                            (
                                                                                lambda l_py:
                                                                                    (
                                                                                        lambda t_py:
                                                                                            (
                                                                                                lambda t_js:
                                                                                                    (
                                                                                                        lambda t_ts:
                                                                                                            (
                                                                                                                lambda e_js:
                                                                                                                    (
                                                                                                                        lambda e_py:
                                                                                                                            (
                                                                                                                                lambda i_all:
                                                                                                                                    (
                                                                                                                                        lambda w_all:
                                                                                                                                            (
                                                                                                                                                lambda b_all:
                                                                                                                                                    (
                                                                                                                                                        lambda ok:
                                                                                                                                                            xar_st_report("render-fidelity", ok, (
                                                                                                                                                                "injective names, floored div/mod, parallel let, truthiness, equality, negative at, fx wrap, bigint ok"
                                                                                                                                                                if al_truthy(ok)
                                                                                                                                                                else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + " mangle=" + xar_st_m_tf(m_py) + xar_st_m_tf(m_js) + xar_st_m_tf(m_rs) + " div=" + xar_st_m_tf(d_py) + xar_st_m_tf(d_js) + xar_st_m_tf(d_ts) + xar_st_m_tf(d_rs) + " let=" + xar_st_m_tf(l_rs) + xar_st_m_tf(l_py) + " truthy=" + xar_st_m_tf(t_py) + xar_st_m_tf(t_js) + xar_st_m_tf(t_ts) + " eq=" + xar_st_m_tf(e_js) + xar_st_m_tf(e_py) + xar_st_m_flags("at"(i_all), "wrap"(w_all), "big"(b_all)) + " py_err=" + py_err + " js_err=" + js_err)
                                                                                                                                                            ))
                                                                                                                                                    )((
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            (
                                                                                                                                                                                (
                                                                                                                                                                                    (
                                                                                                                                                                                        (
                                                                                                                                                                                            (
                                                                                                                                                                                                (
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        ((b_all if al_truthy(w_all) else None) if al_truthy(i_all) else None)
                                                                                                                                                                                                                        if al_truthy(e_py)
                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                    if al_truthy(e_js)
                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                )
                                                                                                                                                                                                                if al_truthy(t_ts)
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            )
                                                                                                                                                                                                            if al_truthy(t_js)
                                                                                                                                                                                                            else None
                                                                                                                                                                                                        )
                                                                                                                                                                                                        if al_truthy(t_py)
                                                                                                                                                                                                        else None
                                                                                                                                                                                                    )
                                                                                                                                                                                                    if al_truthy(l_py)
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(l_rs)
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(d_rs)
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(d_ts)
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if al_truthy(d_js)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(d_py)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(m_rs)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(m_js)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(m_py)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(js_ok)
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(py_ok)
                                                                                                                                                            else None
                                                                                                                                                        ))
                                                                                                                                            )((
                                                                                                                                                    (
                                                                                                                                                        xar_str_contains_p(rs, "100000000000000000000i128")
                                                                                                                                                        if al_truthy(xar_str_contains_p(py, "return 100000000000000000000"))
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(xar_str_contains_p(js, "100000000000000000000n"))
                                                                                                                                                    else None
                                                                                                                                                ))
                                                                                                                                    )((
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    xar_str_contains_p(ts, "al_wrap((-a))")
                                                                                                                                                    if al_truthy(xar_str_contains_p(rs, "al_wrap((a << 3))"))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(xar_str_contains_p(js, "al_wrap((a * a))"))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(xar_has_all(py, "al_wrap((a + 1))", "def al_wrap(x)"))
                                                                                                                                            else None
                                                                                                                                        ))
                                                                                                                            )((
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            (
                                                                                                                                                xar_str_contains_p(py, "v[1]")
                                                                                                                                                if al_truthy(xar_str_contains_p(js, "al_vec_ref(v, 1n)"))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(xar_str_contains_p(rs, "al_vec_ref(v, -2)"))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_truthy(xar_str_contains_p(js, "al_at(v, -1n)"))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(xar_str_contains_p(py, "al_at(v, -1)"))
                                                                                                                                    else None
                                                                                                                                ))
                                                                                                                    )(xar_has_all(py, "al_eq(a, b)", "def al_eq(a, b)"))
                                                                                                            )(xar_has_all(js, "al_equal(a, b)", "al_eq(a, b)", "function al_equal(a, b)"))
                                                                                                    )(xar_str_contains_p(ts, "al_truthy(x)"))
                                                                                            )(xar_st_m_chk(js, _has("if (al_truthy(x))", "const al_truthy ="), _no("if (x)")))
                                                                                    )(xar_st_m_chk(py, _has(
                                                                                            "if al_truthy(x):",
                                                                                            "def al_truthy(x)",
                                                                                            "al_truthy(a)",
                                                                                            "al_or(",
                                                                                            "((a < 1) and al_truthy(g(b)))"
                                                                                        ), _no("if x:")))
                                                                            )(xar_has_all(py, "x_2 = y", "y_2 = x", "x_2 = 2"))
                                                                    )(xar_has_all(rs, "let x_2 = y;", "let y_2 = x;"))
                                                            )(xar_st_m_chk(rs, _has(
                                                                    "al_div(a, b)",
                                                                    "al_mod(a, b)",
                                                                    "fn al_div(a: i64, b: i64)",
                                                                    "(if (a == 1) { 42 } else { None })"
                                                                ), _no("(a / b)")))
                                                    )(xar_has_all(ts, "al_div(a, b)", "function al_mod(a: any, b: any)"))
                                            )(xar_st_m_chk(js, _has("al_div(a, b)", "al_mod(a, b)", "function al_div(a, b)", "function al_mod(a, b)"), _no("(a / b)", "(a % b)")))
                                    )(xar_has_all(py, "al_div(a, b)", "def al_div(a, b):", "(a % b)", "al_wrap((a // b))"))
                            )(xar_has_all(rs, "fn foo_bar(x", "fn foo_bar_2(x", "fn a_p_2(x"))
                    )(xar_has_all(js, "function fooBar(x)", "function foo_bar(x)", "function aP(x)", "function aP_2(x)"))
            )(xar_has_all(
                    py,
                    "def foo_bar(x)",
                    "def foo_bar_2(x)",
                    "foo_bar_2(1)",
                    "def a_p_2(x)",
                    "def class__2(x)"
                ))
        ))
    )

# Assert that typed builtins (`string-length`, `vec-ref`, `number-to-string`, etc.) are never
# rewritten to non-equivalent polymorphic aliases.
def xar_st_cf_kept(o):
    return xar_has_all(
        o,
        "(number-to-string a)",
        "(symbol-to-string a)",
        "(string-length s)",
        "(vec-ref a 0)",
        "(char-code-at s 0)",
        "(map-put a b 1)",
        "(vec-set a 0 1)",
        "(string-to-number s)",
        "(f64->str a)",
        "(f64->int a)",
        "(string-to-symbol s)",
        "(map-len a)",
        "(vec-len a)"
    )

# Assert that provably identical aliases (`string-append`->`cat`, `substring`->`sub`,
# `map-get`/`has`/`del`) still canonicalize.
def xar_st_cf_safe(o):
    return xar_has_all(o, "(cat s s)", "(sub s 0 1)", "(get a b)", "(has a b)", "(del a b)")

# Self-test confirming both source and AST compact rewriters preserve typed builtins, canonicalize
# exact aliases, and respect pattern-bound shadowing.
# !caps: !io
def xar_st_compact_fidelity():
    src = ("(def f (a b s)\n" + "  (list (number-to-string a) (symbol-to-string a) (string-length s) (vec-ref a 0)\n" + "        (char-code-at s 0) (map-put a b 1) (vec-set a 0 1) (string-to-number s)\n" + "        (f64->str a) (f64->int a) (string-to-symbol s) (map-len a) (vec-len a)\n" + "        (string-append s s) (substring s 0 1) (map-get a b) (map-has a b) (map-del a b)))\n" + "(def g (e) (match e ((or (Some sub) (Other sub)) (substring \"ab\" 0 1))))\n")
    return xar_with_parsed(
        "compact-fidelity",
        forms,
        src,
        xar_st_m_render_src(src, forms, out(_cmp_src)(out2(_cmp)), (
            lambda ok:
                xar_st_report("compact-fidelity", ok, (
                    "typed builtins are never rewritten to polymorphic ops; provably identical aliases still canonicalize"
                    if al_truthy(ok)
                    else ("src-rewriter=" + out + " ast-rewriter=" + out2)
                ))
        )((
                (
                    (
                        (
                            (
                                xar_str_contains_p(out2, "(substring \"ab\" 0 1)")
                                if al_truthy(xar_str_contains_p(out, "(substring \"ab\" 0 1)"))
                                else None
                            )
                            if al_truthy(xar_st_cf_safe(out2))
                            else None
                        )
                        if al_truthy(xar_st_cf_safe(out))
                        else None
                    )
                    if al_truthy(xar_st_cf_kept(out2))
                    else None
                )
                if al_truthy(xar_st_cf_kept(out))
                else None
            )))
    )

# Self-test verifying inline module flattening/scoping in Py/JS, TS namespaces, Rust `pub mod`, and
# generic-arity vs refinement return-type disambiguation.
# !caps: (!io !fs !exec)
def xar_st_mod_scope_and_refinements(td):
    src = ("(struct Point (x i64) (y i64))\n" + "(struct (Box a) (val a))\n" + "(data (Option a) (None) (Some (val a)))\n" + "(def use-list-ref ((xs (list i64))) -> (list (not (null result))) xs)\n" + "(def use-point-ref ((x i64)) -> (Point (> (point-x result) 0)) (make-point x 1))\n" + "(def use-box-opt ((x i64)) -> (Box (Option i64)) (make-box (Some x)))\n" + "(def use-box-ref ((x i64)) -> ((Box i64) (> (box-val result) 0)) (make-box x))\n" + "(module Alpha\n" + "  (export helper Tag MakeTag EmptyTag)\n" + "  (struct Tag (v i64))\n" + "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n" + "  (def helper ((x i64)) -> i64 (+ x 1))\n" + "  (def use-tag ((tv TagAdt)) -> (Tag (> (tag-v result) 0))\n" + "    (match tv ((MakeTag n) (make-tag n)) (EmptyTag (make-tag 1)))))\n" + "(module Beta\n" + "  (export helper Tag MakeTag EmptyTag)\n" + "  (struct Tag (v i64))\n" + "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n" + "  (def helper ((x i64)) -> i64 (+ x 10))\n" + "  (def use-beta ((x i64)) -> i64 (helper x)))\n" + "(module foo-bar (export k) (def k () -> i64 1))\n" + "(module foo_bar (export k) (def k () -> i64 2))\n" + "(import Alpha :as al)\n" + "(import Beta :only (helper))\n" + "(import ExtMod :only (extfn))\n" + "(def test-mods () -> i64 (+ (+ (al/helper 5) (helper 5)) (extfn 1)))\n")
    return xar_with_parsed(
        "mod-scope-and-refinements",
        forms,
        src,
        xar_st_m_render_src(src, forms, py_out("py")(js_out("js"), ts_out("ts"), rs_out("rust")), (
            lambda cmp_ast:
                xar_with_py_js_check(
                    td,
                    "r3m2h1",
                    py_out,
                    js_out,
                    py_ok,
                    py_err,
                    js_ok,
                    js_err,
                    (
                        lambda py_chk:
                            (
                                lambda js_chk:
                                    (
                                        lambda ts_rs_cmp_chk:
                                            (
                                                lambda ok:
                                                    xar_st_report("mod-scope-and-refinements", ok, (
                                                        "inline module scoping (py/js) & generic-arity refinements ok"
                                                        if al_truthy(ok)
                                                        else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + xar_st_m_flags("py_chk"(py_chk), "js_chk"(js_chk), "trc"(ts_rs_cmp_chk)) + " py_err=" + py_err + " js_err=" + js_err)
                                                    ))
                                            )((
                                                    (
                                                        ((ts_rs_cmp_chk if al_truthy(js_chk) else None) if al_truthy(py_chk) else None)
                                                        if al_truthy(js_ok)
                                                        else None
                                                    )
                                                    if al_truthy(py_ok)
                                                    else None
                                                ))
                                    )((
                                            (
                                                xar_has_all(
                                                    cmp_ast,
                                                    "-> (box (option i64))",
                                                    "-> (point (> (point-x result) 0))",
                                                    "-> (list (not (null result)))"
                                                )
                                                if al_truthy(xar_has_all(
                                                    rs_out,
                                                    "Box<Option<i64>>",
                                                    "pub mod foo_bar",
                                                    "pub mod foo_bar_2",
                                                    "use crate::alpha as al;",
                                                    "debug_assert!((point_x(result) > 0));"
                                                ))
                                                else None
                                            )
                                            if al_truthy(xar_has_all(ts_out, "Box<Option<bigint>>", "@ensures (pointX(result) > 0n)", "import al = alpha;"))
                                            else None
                                        ))
                            )(xar_st_m_chk(js_out, _has(
                                    "@returns {Box<Option<bigint>>}",
                                    "@ensures (pointX(result) > 0n)",
                                    "@ensures (!(result === null))",
                                    "function alpha__helper(",
                                    "function beta__helper(",
                                    "class Alpha__Tag",
                                    "class Beta__Tag",
                                    "alpha__helper(5n)",
                                    "beta__helper(5n)",
                                    "// import extmod (extfn)"
                                ), _no("// import alpha", "// import beta")))
                    )(xar_st_m_chk(py_out, _has(
                            "def use_box_opt(x: int) -> Box[Option[int]]:",
                            "def use_box_ref(x: int) -> Box[int]:",
                            "def use_point_ref(x: int) -> Point:",
                            "assert (point_x(result) > 0), \"ensures\"",
                            "assert (not (result is None)), \"ensures\"",
                            "assert (box_val(result) > 0), \"ensures\"",
                            "def alpha__helper(",
                            "def beta__helper(",
                            "class Alpha__Tag:",
                            "class Beta__Tag:",
                            "class Alpha__MakeTag:",
                            "class Beta__MakeTag:",
                            "alpha__helper(5)",
                            "beta__helper(5)",
                            "return beta__helper(x)",
                            "from extmod import extfn"
                        ), _no("import alpha", "from beta import")))
                )
        )(xar_st_m_r(forms, "compact", None)))
    )

# Review fix: byte-string semantics for len/at/byte/sub and `case` with a nil key.
# Alien fixture program exercising finite/subnormal/signed-zero f64 literals, quoted floats, float
# match patterns, and non-literal symbol tokens.
def xar_st_float_src():
    return ("(def area ((r f64)) -> f64 (f64* 3.14159 (f64* r r)))\n" + "(def lits () (list 1.5 -0.0 1e22 5e-324 0.1 100000.0 '(2.5 a) #(1.5 2)))\n" + "(def odd () (list 'a.b '1e 'e5 '1. '.5 '1.2.3 '1/2 '0x1f))\n" + "(def pick ((x f64)) (match x (1.5 'half) (_ 'other)))\n" + "(def plain () (list 1.5 1e22 5e-324 0.1 100000.0 0.25))\n")

# f64 literals render as host float literals in every language, quoted floats stay floats, tokens that are not
# literals (a.b 1e e5 1. .5 1.2.3 1/2 0x1f) stay symbols; python3 / node execution checks SKIP when the tool is missing.
# !caps: (!io !fs !exec)
def xar_st_float_literals(td):
    return xar_with_parsed(
        "float-literals",
        forms,
        xar_st_float_src(),
        xar_st_m_render(forms, py("py")(js("js"), ts("ts"), rs("rust")), xar_st_float_check(td, py, js, ts, rs))
    )

# Syntax-check and optionally execute rendered Python and JS float-literal output, asserting exact
# literal rendering and non-literal symbol preservation.
# !caps: (!io !fs !exec)
def xar_st_float_check(td, py, js, ts, rs):
    pyp = xar_path_join(td, "fl.py")
    jsp = xar_path_join(td, "fl.js")
    write_file(pyp, py)
    write_file(jsp, js)
    py_ok, py_err = xar_validate_py(pyp)
    js_ok, js_err = xar_validate_js(jsp)
    pyb = xar_which_cached("python3", td)
    nodeb = xar_which_cached("node", td)
    pr = (
        (xar_skip("python3", "float-literals python execution", pyp), [0, "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]", ""])[-1]
        if al_equal(pyb, "")
        else sys_exec([pyb, "-"], (py + "\nprint(plain())\n"))
    )
    jr = (
        (xar_skip("node", "float-literals node execution", jsp), [0, "1.5,1e+22,5e-324,0.1,100000,0.25", ""])[-1]
        if al_equal(nodeb, "")
        else sys_exec([nodeb, "-"], (js + "\nconsole.log(plain().join(\",\"));\n"))
    )
    txt_ok = (
        (
            (
                xar_has_all(
                    rs,
                    "(3.14159 * (r * r))",
                    "vec![1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,",
                    "1.5 =>"
                )
                if al_truthy(xar_has_all(ts, "(3.14159 * (r * r))", "-0.0"))
                else None
            )
            if al_truthy(xar_has_all(
                js,
                "(3.14159 * (r * r))",
                "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,",
                "(__xar_m === 1.5)"
            ))
            else None
        )
        if al_truthy(xar_has_all(
            py,
            "(3.14159 * (r * r))",
            "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0, [2.5, sym(\"a\")], [1.5, 2]]",
            "al_equal(__xar_m, 1.5)",
            "sym(\"a.b\"), sym(\"1e\"), sym(\"e5\"), sym(\"1.\"), sym(\".5\"), sym(\"1.2.3\"), sym(\"1/2\"), sym(\"0x1f\")"
        ))
        else None
    )
    run_ok = (
        al_bool(al_num_eq(head(pr), 0)) and
        (
            al_equal(xar_trim(head(tail(pr))), "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]") and
            (
                al_bool(al_num_eq(head(jr), 0)) and
                al_equal(xar_trim(head(tail(jr))), "1.5,1e+22,5e-324,0.1,100000,0.25")
            )
        )
    )
    ok = (
        ((run_ok if al_truthy(txt_ok) else None) if al_truthy(js_ok) else None)
        if al_truthy(py_ok)
        else None
    )
    xar_safe_unlink(pyp)
    xar_safe_unlink(jsp)
    return xar_st_report("float-literals", ok, (
        "f64 literals render as py/js/ts/rust float literals (quoted + match patterns too); non-literal tokens stay symbols"
        if al_truthy(ok)
        else ("txt=" + xar_st_m_tf(txt_ok) + " run=" + xar_st_m_tf(run_ok) + " py_err=" + py_err + " js_err=" + js_err + " py=" + xar_trim(head(tail(pr))) + " js=" + xar_trim(head(tail(jr))) + "\n" + py)
    ))

# JS/TS integers are BigInt: exact beyond 2^53, floored `/` and `mod` on negatives, integer index use, 61-bit fx wrap,
# and mixing an integer with an f64 is an error as in Alien.  Executes the rendered JS with node (SKIP when absent).
# !caps: (!io !fs !exec)
def xar_st_js_ints(td):
    src = ("(def fact (n) (if (<= n 1) 1 (* n (fact (- n 1)))))\n" + "(def main () (list (fact 25) (+ 9007199254740993 1) (/ -7 2) (mod -7 2) (/ 7 -2) (mod 7 -2)" + " (vec-ref #(10 20 30) (- 3 2)) (at \"abc\" (+ 1 0)) (len \"héllo\") (+ 9007199254740993 1 -5)" + " (int \"12abc\") (int 3.7) (fx+ 1152921504606846975 1) (fxshl 1 62)" + " (if (= 9007199254740993 (+ 9007199254740992 1)) 1 0) (str (* 99999999999 99999999999))" + " (int \" 5\") (int \"\\t5\") (int \"\\n5\") (int \" +5x\") (int \"- 5\") (int \"1e3\")" + " (case 7 (1 \"one\") (2 \"two\") (t \"other\")) (case 2 (1 \"one\") (2 \"two\") (t \"other\"))))\n" + "(def bad () (+ 1 1.5))\n" + "(def idx ((i i64)) (vec-ref #(10 20 30) i))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("js-integers", None, tail(pres))
    else:
        forms = tail(pres)
        return xar_st_m_render(forms, js("js")(ts("ts")), (
            lambda nodeb:
                (
                    lambda want:
                        (
                            lambda jr:
                                (
                                    lambda ok:
                                        xar_st_report("js-integers", ok, (
                                            "js/ts integers are exact BigInt (fact 25, 2^53+1, floored negative div/mod, index use, fx wrap); int+f64 throws"
                                            if al_truthy(ok)
                                            else ("js=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)))
                                        ))
                                )((
                                        (
                                            (
                                                xar_str_contains_p(ts, "bigint")
                                                if al_truthy(xar_has_all(js, "9007199254740993n", "integer model: every Alien integer is a BigInt"))
                                                else None
                                            )
                                            if al_equal(xar_trim(head(tail(jr))), want)
                                            else None
                                        )
                                        if al_num_eq(head(jr), 0)
                                        else None
                                    ))
                        )((
                                (xar_skip("node", "js-integers execution", (td + "/x")), [0, want, ""])[-1]
                                if al_equal(nodeb, "")
                                else sys_exec(
                                    [nodeb, "-"],
                                    (js + "\nlet e = \"none\"; try { bad(); } catch (x) { e = x.constructor.name; }\n" + "console.log(main().map(String).join(\",\"), e, String(idx(2n)));\n")
                                )
                            ))
                )("15511210043330985984000000,9007199254740994,-4,1,-4,-1,20,98,6,9007199254740989,12,3,-1152921504606846976,0,1,9999999999800000000001,5,5,5,5,0,1,other,two TypeError 30")
        )(xar_which_cached("node", td)))

# Self-test verifying UTF-8 byte-string semantics for `len`/`at`/`byte`/`sub` under Python/Node and
# confirming a `nil` `case` key never matches.
# !caps: (!io !fs !exec)
def xar_st_bytes_case(td):
    src = ("(def main () (let ((s \"héllo\")) (list (len s) (at s 1) (byte s 1) (len (sub s 0 3)))))\n" + "(def cs (x) (case x ((1 2) 1) (nil 0) (else 9)))\n" + "(def cm (x) (case x (nil 0) (else 3)))\n")
    return xar_with_parsed(
        "bytes-and-nil-case",
        forms,
        src,
        xar_st_m_render(forms, py("py")(js("js"), rs("rust")), (
            lambda pyb:
                (
                    lambda nodeb:
                        (
                            lambda pr:
                                (
                                    lambda jr:
                                        (
                                            lambda ok:
                                                xar_st_report("bytes-and-nil-case", ok, (
                                                    "py/js len/at/byte/sub use UTF-8 byte semantics; rust marks sub approximate; nil case key never matches"
                                                    if al_truthy(ok)
                                                    else ("py=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)))
                                                ))
                                        )((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    xar_st_m_chk(rs, _has("approximate: byte-string sub"), _no("None =>"))
                                                                    if (not al_truthy(xar_str_contains_p(js, "case null")))
                                                                    else None
                                                                )
                                                                if (not al_truthy(xar_str_contains_p(py, "case None")))
                                                                else None
                                                            )
                                                            if al_equal(xar_trim(head(tail(jr))), "6,195,195,3 9 3 1 1 9")
                                                            else None
                                                        )
                                                        if al_num_eq(head(jr), 0)
                                                        else None
                                                    )
                                                    if al_equal(xar_trim(head(tail(pr))), "[6, 195, 195, 3] 9 3 1 1 9")
                                                    else None
                                                )
                                                if al_num_eq(head(pr), 0)
                                                else None
                                            ))
                                )((
                                        (xar_skip("node", "bytes-and-nil-case javascript execution", (td + "/x")), [0, "6,195,195,3 9 3 1 1 9", ""])[-1]
                                        if al_equal(nodeb, "")
                                        else sys_exec(
                                            [nodeb, "-"],
                                            (js + "\nconsole.log(main().join(\",\"), String(cs(null)), String(cm(null)), String(cs(1n)), String(cs(2n)), String(cs(5n)));\n")
                                        )
                                    ))
                        )((
                                (xar_skip("python3", "bytes-and-nil-case python execution", (td + "/x")), [0, "[6, 195, 195, 3] 9 3 1 1 9", ""])[-1]
                                if al_equal(pyb, "")
                                else sys_exec([pyb, "-"], (py + "\nprint(main(), cs(None), cm(None), cs(1), cs(2), cs(5))\n"))
                            ))
                )(xar_which_cached("node", td))
        )(xar_which_cached("python3", td)))
    )

# Self-test verifying that `let`/`par-let` bindings never capture outer top-level or imported module
# defs and deduplicate across all 4 targets.
# !caps: (!io !fs !exec)
def xar_st_shadowing(td):
    src = ("(def g () 10)\n" + "(def- h () 5)\n" + "(def f () (par-let ((g 20) (y (+ (g) 1))) (+ g y)))\n" + "(def f1 () (let ((x (h))) (let ((h 20)) (+ x h))))\n" + "(def f2 (x) (let ((x 20) (y (+ x 1))) y))\n" + "(def f3 (g) (+ g 1))\n" + "(def f4 (par-let) (+ 1 (par-let ((x 2)) x)))\n" + "(module ShMod\n" + "  (export mg mf)\n" + "  (def mg () 10)\n" + "  (def mf () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y))))\n" + "(import ShMod)\n" + "(def mf-imp () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y)))\n")
    return xar_with_parsed(
        "shadowing-dedup",
        forms,
        src,
        xar_st_m_render_src(src, forms, py_out("py")(js_out("js"), ts_out("ts"), rs_out("rust")), xar_with_py_js_check(
            td,
            "shad",
            py_out,
            js_out,
            py_ok,
            py_err,
            js_ok,
            js_err,
            (
                lambda py_chk:
                    (
                        lambda js_chk:
                            (
                                lambda ts_chk:
                                    (
                                        lambda rs_chk:
                                            (
                                                lambda ok:
                                                    xar_st_report("shadowing-dedup", ok, (
                                                        "top-level/module def shadowing & Rust let dedup ok"
                                                        if al_truthy(ok)
                                                        else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + xar_st_m_flags("py_chk"(py_chk), "js_chk"(js_chk), "ts_chk"(ts_chk), "rs_chk"(rs_chk)) + " py_err=" + py_err + " js_err=" + js_err)
                                                    ))
                                            )((
                                                    (
                                                        (
                                                            ((rs_chk if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None)
                                                            if al_truthy(py_chk)
                                                            else None
                                                        )
                                                        if al_truthy(js_ok)
                                                        else None
                                                    )
                                                    if al_truthy(py_ok)
                                                    else None
                                                ))
                                    )(xar_st_m_chk(rs_out, _has(
                                            "let g_2 = 20;",
                                            "let y = (g() + 1);",
                                            "(g_2 + y)",
                                            "let h_2 = 20;",
                                            "let x_2 = 20;",
                                            "let y = (x + 1);",
                                            "pub fn f3(g: Val)",
                                            "let mg_2 = 20;"
                                        ), _no("par_let(x(", "let mg = 20;")))
                            )(xar_st_m_chk(ts_out, _has(
                                    "const g_2 = 20n;",
                                    "const y = (g() + 1n);",
                                    "const h_2 = 20n;",
                                    "const x_2 = 20n;",
                                    "function f3(g: unknown)",
                                    "const mg_2 = 20n;"
                                ), _no("parLet(x(", "const mg = 20n;")))
                    )(xar_st_m_chk(js_out, _has(
                            "const g_2 = 20n;",
                            "const y = (g() + 1n);",
                            "return (g_2 + y);",
                            "const h_2 = 20n;",
                            "const x_2 = 20n;",
                            "function f3(g)",
                            "const mg_2 = 20n;"
                        ), _no("parLet(x(")))
            )(xar_st_m_chk(py_out, _has(
                    "g_2 = 20",
                    "y = (g() + 1)",
                    "return (g_2 + y)",
                    "h_2 = 20",
                    "x_2 = 20",
                    "def f3(g):",
                    "def mf_imp():",
                    "mg_2 = 20"
                ), _no("par_let(x(")))
        ))
    )

# Self-test checking `->>` thread-last desugaring order in Python execution, hygienic `__th_1` temps
# in JS/Rust, compact preservation, and bad-step rejection.
# !caps: (!io !fs !exec)
def xar_st_thread_last(td):
    src = ("(def inc (x) (+ x 1))\n" + "(def g (a b) (+ a b))\n" + "(def h (a b) (- a b))\n" + "(def demo () (->> 5 inc (- 20) inc))\n" + "(def ord () !io (->> (progn (print 1) 10) (g (progn (print 2) 5)) (h (progn (print 3) 100))))\n" + "(print (demo))\n" + "(print (ord))\n")
    return xar_with_parsed(
        "thread-last-render",
        forms,
        src,
        xar_st_m_render_src(src, forms, py_out("py")(js_out("js"), rs_out("rust")), (
            lambda cmp_out:
                (
                    lambda py_p:
                        (
                            lambda _w:
                                (
                                    lambda pyb:
                                        (
                                            lambda pr:
                                                (
                                                    lambda _u:
                                                        (
                                                            lambda py_ok:
                                                                (
                                                                    lambda js_chk:
                                                                        (
                                                                            lambda rs_chk:
                                                                                (
                                                                                    lambda cmp_chk:
                                                                                        (
                                                                                            lambda bad_chk:
                                                                                                (
                                                                                                    lambda ok:
                                                                                                        xar_st_report("thread-last-render", ok, (
                                                                                                            "py=15,1,2,3,85 js/rs/compact/bad-step ok"
                                                                                                            if al_truthy(ok)
                                                                                                            else ("py=" + xar_trim(nth(1, pr)) + xar_st_m_flags("js"(js_chk), "rs"(rs_chk), "cmp"(cmp_chk), "bad"(bad_chk)))
                                                                                                        ))
                                                                                                )((
                                                                                                        (
                                                                                                            ((bad_chk if al_truthy(cmp_chk) else None) if al_truthy(rs_chk) else None)
                                                                                                            if al_truthy(js_chk)
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(py_ok)
                                                                                                        else None
                                                                                                    ))
                                                                                        )((
                                                                                                al_bool((not al_truthy(xar_thread_step_ok_p(42)))) and
                                                                                                (
                                                                                                    al_bool((not al_truthy(xar_thread_step_ok_p(True)))) and
                                                                                                    (
                                                                                                        al_bool((not al_truthy(xar_thread_step_ok_p([True, 1])))) and
                                                                                                        (
                                                                                                            al_bool((not al_truthy(xar_thread_step_ok_p([None, 2])))) and
                                                                                                            (
                                                                                                                al_bool((not al_truthy(xar_thread_step_ok_p([42, 2])))) and
                                                                                                                al_bool((not al_truthy(xar_thread_step_ok_p([sym("let"), [[sym("x"), 1]], sym("x")]))))
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            ))
                                                                                )(xar_str_contains_p(cmp_out, "(->> 5 inc (- 20) inc)"))
                                                                        )(xar_has_all(rs_out, "__th_1", "inc("))
                                                                )(xar_has_all(js_out, "__th_1", "inc("))
                                                        )((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(nth(1, pr)), "15\n1\n2\n3\n85")))
                                                )(xar_safe_unlink(py_p))
                                        )((
                                                (xar_skip("python3", "thread-last-render python execution", (td + "/x")), [0, "15\n1\n2\n3\n85", ""])[-1]
                                                if al_equal(pyb, "")
                                                else sys_exec([pyb, py_p], "")
                                            ))
                                )(xar_which_cached("python3", td))
                        )(write_file(py_p, py_out))
                )(xar_path_join(td, "th.py"))
        )(xar_compact_src_rewrite(src, forms)))
    )

# ---- Reader parity: the renderer reads source with the compiler's own reader (vector literals only re-shaped to the
# renderer's (__xa_vec_lit ...) convention) and keeps its raw-text scanners (decl-case scan, compact rewrite) in step
# with |...| tokens. tests/reader_corpus.aln is rendered to every target and syntax-checked where python3/node exist.
# Corpus of tricky reader edge cases (`|...|` escaped symbols, dotted pairs, floats, strings,
# comments, and malformed inputs) for reader-parity testing.
def xar_rc_snippets():
    return [
        "(def f (x) (+ x 1) '|;| (+ x 1000))",
        "(def zz () '|nil)|) (def y () 1)",
        "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
        "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "(a",
        "\"abc",
        "(a |b)",
        ")",
        "#(a . b)",
        "'",
        "(a '(",
        "|"
    ]

# Check that two parsed ASTs are structurally equal and format identically via `format-program`.
def xar_rc_same(a, b):
    return (al_equal(a, b) and al_equal(format_program(a), format_program(b)))

# Verify that `xar-parse-lisp` accepts/rejects an input identically to builtin `parse-lisp` and
# yields the exact adapted AST.
# !caps: !try
def xar_rc_check(txt):
    b = xa_try((lambda : parse_lisp(txt)))
    m = xar_parse_lisp(txt)
    if al_eq(al_at(b, 0), sym("ok")):
        if (head(m) is None):
            return "tool rejects input the compiler accepts"
        elif al_truthy(xar_rc_same(xar_vl(al_at(b, 1)), tail(m))):
            return None
        else:
            return "AST differs from the compiler's reader"
    elif al_truthy(head(m)):
        return "tool accepts input the compiler rejects"
    else:
        return None

# Run `xar-rc-check` across every snippet in the reader-parity test list, returning the first
# mismatch or nil.
# !caps: !try
def xar_rc_check_all(items, i):
    if (items is None):
        return None
    else:
        e = xar_rc_check(head(items))
        if (e is None):
            return xar_rc_check_all(tail(items), al_wrap((i + 1)))
        else:
            return ("snippet " + str(i) + ": " + e)

# Locate `tests/reader_corpus.aln` relative to either the repo root or a subdirectory.
# !caps: !fs-ro
def xar_rc_corpus_path():
    if (not (sys_stat("tests/reader_corpus.aln") is None)):
        return "tests/reader_corpus.aln"
    elif (not (sys_stat("../tests/reader_corpus.aln") is None)):
        return "../tests/reader_corpus.aln"
    else:
        return None

# names defined by "def NAME(" lines of a python rendering
def xar_rc_py_def_names(py: str, i: int, n: int, acc: XarStrlist) -> XarStrlist:
    p = string_find(py, "\ndef ", i)
    if (p < 0):
        return reverse(acc)
    else:
        q = string_find(py, "(", al_wrap((p + 5)))
        if (q < 0):
            return reverse(acc)
        else:
            return xar_rc_py_def_names(py, q, n, cons(al_sub(py, al_wrap((p + 5)), q), acc))

# Return true when all rendered Python `def` names in a list are pairwise distinct.
def xar_rc_distinct_p(names: XarStrlist, seen: XarStrset) -> bool:
    if (names is None):
        return True
    elif (head(names) in seen):
        return None
    else:
        return xar_rc_distinct_p(tail(names), map_put(seen, head(names), True))

# Self-test checking reader parity on snippets and `tests/reader_corpus.aln`, distinct mangling of
# `|a b|`/`a_b`/`|a-b|`/`|a;b|`, and compact AST roundtrip.
# !caps: (!io !fs !exec !try)
def xar_st_reader_parity(td):
    e1 = xar_rc_check_all(xar_rc_snippets(), 0)
    cp = xar_rc_corpus_path()
    src = (None if (cp is None) else read_file(cp))
    e2 = (None if (src is None) else xar_rc_check(src))
    pres = (cons(True, None) if (src is None) else xar_parse_lisp(src))
    forms = tail(pres)
    clash_src = "(def |a b| (x) x)\n(def a_b (x) (|a b| x))\n(def |a-b| (x) (a_b x))\n(def |a;b| (x) x)\n(def main () (list (|a b| 1) (a_b 2) (|a-b| 3) (|a;b| 4)))\n"
    cres = xar_parse_lisp(clash_src)
    if (cp is None):
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
    else:
        print((("[PASS] " if (e2 is None) else "[FAIL] ") + "reader-corpus " + cp + ("" if (e2 is None) else (": " + e2))))
    ok1 = al_bool((e1 is None))
    ok2 = al_bool((e2 is None))
    print((("[PASS] " if al_truthy(ok1) else "[FAIL] ") + "reader-snippets" + ("" if al_truthy(ok1) else (": " + e1))))
    cpy = xar_st_m_r(tail(cres), "py", None)
    names = xar_rc_py_def_names(("\n" + cpy), 0, al_len(cpy), None)
    ok3 = (xar_rc_distinct_p(names, {}) if al_num_eq(al_len(names), 5) else None)
    print((("[PASS] " if al_truthy(ok3) else "[FAIL] ") + "mangled-names-distinct (|a b| a_b |a-b| |a;b|): " + format_sexp(names)))
    if (src is None):
        return (ok3 if al_truthy(ok1) else None)
    else:
        return xar_st_m_render(forms, py("py")(js("js"), ts("ts"), rs("rust")), (
            lambda cmp:
                (
                    lambda cmp_ast:
                        (
                            lambda ok4:
                                (
                                    lambda pyp:
                                        (
                                            lambda jsp:
                                                (write_file(pyp, py), write_file(jsp, js), (
                                                    lambda py_ok, py_err:
                                                        (
                                                            lambda js_ok, js_err:
                                                                (
                                                                    lambda all:
                                                                        (xar_safe_unlink(pyp), xar_safe_unlink(jsp), xar_st_report("reader-render-corpus", all, (
                                                                            "corpus rendered to py/js/ts/rust, compact rewrite re-reads to the same AST, code after |;| |\"| kept"
                                                                            if al_truthy(all)
                                                                            else ("compact=" + xar_st_m_tf(ok4) + " py_err=" + py_err + " js_err=" + js_err + "\n" + py)
                                                                        )))[-1]
                                                                )((
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        xar_str_contains_p(ts, "(x + 1000n)")
                                                                                                        if al_truthy(xar_str_contains_p(rs, "(x + 1000)"))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xar_str_contains_p(js, "(x + 1000n)"))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xar_has_all(py, "sym(\";\")", "sym(\"a b\")", "(x + 1000)"))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(js_ok)
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(py_ok)
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(ok4)
                                                                                    else None
                                                                                )
                                                                                if al_truthy(ok3)
                                                                                else None
                                                                            )
                                                                            if al_truthy(ok2)
                                                                            else None
                                                                        )
                                                                        if al_truthy(ok1)
                                                                        else None
                                                                    ))
                                                        )(*(xar_validate_js(jsp)))
                                                )(*(xar_validate_py(pyp))))[-1]
                                        )(xar_path_join(td, "rc.js"))
                                )(xar_path_join(td, "rc.py"))
                        )((xar_rc_same(tail(cmp_ast), forms) if al_truthy(head(cmp_ast)) else None))
                )(xar_parse_lisp(cmp))
        )(xar_compact_src_rewrite(src, forms)))

# Fix round 3: `/` in binder names, user defs shadowing builtins/helpers, +-inf literals, non-UTF-8 string bytes.
# Helper rendering an Alien snippet to Python, JS, and Rust for the round-3 regression checks.
# !caps: !io
def xar_st_render_py(src: str):
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return cons(None, tail(pres))
    else:
        return xar_st_m_render(tail(pres), py("py")(js("js"), rs("rust")), cons(True, [py, js, rs]))

# Execute rendered Python code plus a driver tail under `python3` (skipping cleanly when absent) and
# compare stdout against expected output.
# !caps: (!io !fs !exec)
def xar_st_run_py(td, label, py, tail_2, want):
    pyb = xar_which_cached("python3", td)
    if al_equal(pyb, ""):
        xar_skip("python3", label, (td + "/x"))
        return True
    else:
        r = sys_exec([pyb, "-"], (py + "\n" + tail_2 + "\n"))
        return (al_bool(al_num_eq(head(r), 0)) and al_equal(xar_trim(head(tail(r))), want))

# Self-test verifying `/` inside binder names, user defs shadowing builtins/helpers, `+-inf`
# literals, and non-UTF-8 byte escaping across Py/JS/Rust.
# !caps: (!io !fs !exec)
def xar_st_fix3(td):
    r1 = xar_st_render_py(("(def a/b (x) (+ x 1))\n(def a_div_b (x) 100)\n" + "(def main () (let ((c/d 5)) (list (a/b c/d) ((lambda (e/f) (+ e/f 1)) 2) (a_div_b 3))))\n"))
    r2 = xar_st_render_py(("(def sym (x) 42)\n(def len (x) 7)\n(def list (x) 8)\n(def max (a b) 9)\n(def cons (a b) 10)\n" + "(def q () 'a)\n" + "(def main () (+ (sym 1) (+ (len 2) (+ (max 1 2) (+ (list 3) (let ((head 3) (tail 4)) (+ head tail)))))))\n"))
    r3 = xar_st_render_py("(def main () (+ 1e999 (+ -1e999 '(1e999)))) (def two () (list 1e999 -1e999 '(1e999 2.5))) (def minf (x) (match x (1e999 1) (-1e999 -1) (_ 0)))\n")
    r4 = xar_st_render_py(("(def main () (len \"a" + bytes_byte(255) + "b" + bytes_byte(128) + "\"))\n(def u () \"caf" + bytes_byte(195) + bytes_byte(169) + "\")\n"))
    ok1 = (
        (
            (
                (
                    (
                        xar_st_run_py(td, "slash-binders python execution", head(tail(r1)), "print(main())", "[6, 3, 100]")
                        if (not al_truthy(xar_str_contains_p(nth(3, r1), "a::b")))
                        else None
                    )
                    if (not al_truthy(xar_str_contains_p(nth(2, r1), "a.b")))
                    else None
                )
                if (not al_truthy(xar_str_contains_p(head(tail(r1)), "c.d")))
                else None
            )
            if (not al_truthy(xar_str_contains_p(head(tail(r1)), "a.b")))
            else None
        )
        if al_truthy(head(r1))
        else None
    )
    ok2 = (
        (
            (
                (
                    (
                        (
                            (
                                xar_st_run_py(td, "shadowed-builtins python execution", head(tail(r2)), "sym = lambda s: s\nprint(main())", "73")
                                if (not al_truthy(xar_str_contains_p(head(tail(r2)), "al_len")))
                                else None
                            )
                            if al_truthy(xar_str_contains_p(nth(3, r2), "len_2(2)"))
                            else None
                        )
                        if al_truthy(xar_str_contains_p(nth(2, r2), "len_2(2n)"))
                        else None
                    )
                    if al_truthy(xar_str_contains_p(head(tail(r2)), "return sym(\"a\")"))
                    else None
                )
                if (not al_truthy(xar_str_contains_p(head(tail(r2)), "string_to_symbol")))
                else None
            )
            if al_truthy(xar_str_contains_p(head(tail(r2)), "sym_2(1)"))
            else None
        )
        if al_truthy(head(r2))
        else None
    )
    ok3 = (
        (
            (
                (
                    (
                        (
                            (
                                xar_st_run_py(td, "inf-literals python execution", head(tail(r3)), "print(two(), [minf(float('inf')), minf(-float('inf')), minf(42)])", "[inf, -inf, [inf, 2.5]] [1, -1, 0]")
                                if (not al_truthy(xar_str_contains_p(nth(3, r3), "inf =>")))
                                else None
                            )
                            if (not al_truthy(xar_str_contains_p(head(tail(r3)), "case inf:")))
                            else None
                        )
                        if al_truthy(xar_str_contains_p(nth(3, r3), "f64::NEG_INFINITY"))
                        else None
                    )
                    if al_truthy(xar_str_contains_p(nth(3, r3), "f64::INFINITY"))
                    else None
                )
                if al_truthy(xar_str_contains_p(nth(2, r3), "Infinity"))
                else None
            )
            if al_truthy(xar_str_contains_p(head(tail(r3)), "float('inf')"))
            else None
        )
        if al_truthy(head(r3))
        else None
    )
    ok4 = (
        (
            (
                (
                    (
                        (
                            xar_st_run_py(td, "non-utf8-bytes python execution", head(tail(r4)), "print(main())", "4")
                            if al_truthy(xar_str_contains_p(nth(3, r4), "\\u{FFFD}"))
                            else None
                        )
                        if al_truthy(xar_str_contains_p(nth(2, r4), "\\udcff"))
                        else None
                    )
                    if al_truthy(xar_str_contains_p(head(tail(r4)), ("caf" + bytes_byte(195) + bytes_byte(169))))
                    else None
                )
                if al_truthy(xar_str_contains_p(head(tail(r4)), "\\udc80"))
                else None
            )
            if al_truthy(xar_str_contains_p(head(tail(r4)), "\\udcff"))
            else None
        )
        if al_truthy(head(r4))
        else None
    )
    ok = (((ok4 if al_truthy(ok3) else None) if al_truthy(ok2) else None) if al_truthy(ok1) else None)
    return xar_st_report("fix3-slash-shadow-inf-bytes", ok, (
        "slash binders, builtin shadowing, inf literals, non-UTF-8 bytes"
        if al_truthy(ok)
        else ("slash=" + xar_st_m_tf(ok1) + xar_st_m_flags("shadow"(ok2), "inf"(ok3), "bytes"(ok4)))
    ))

# Symbol `case` keys, a `t`/`else` default that is not the last clause, and the JS `int` helper on VT / FF / NUL.
# The rendered code is executed under python3 / node and compared with what Alien itself returns.
# !caps: (!io !fs !exec)
def xar_st_sym_case(td):
    src = ("(def c9 (x) (case x (t \"all\") (1 \"one\")))\n" + "(def c8 (x) (case x (else \"all\") (1 \"one\")))\n" + "(def c7 (x) (case x (1 \"one\") (else \"dflt\") (2 \"two\")))\n" + "(def cs (x) (case x (a 1) (b 2) (else 3)))\n" + "(def cl (x) (case x ((a b) 1) ((c) 2) (otherwise 4) (else 3)))\n" + "(def main () (list (c9 1) (c9 5) (c8 1) (c7 1) (c7 2) (cs 'b) (cs 'z) (cl 'b) (cl 'c) (cl 'otherwise) (cl 'q) (cs 'a) (cl 'a)))\n" + "(def ints () (list (int \"" + bytes_byte(11) + "12\") (int \"" + bytes_byte(12) + "12\") (int \"" + bytes_byte(0) + "12\") " + "(int \"12" + bytes_byte(0) + "5\") (int \" " + bytes_byte(11) + "-3\") (int \" \t-7x\") (int \"+5\") (int \"\")))\n")
    want = "all,all,all,one,dflt,2,3,1,2,4,3,1,1"
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("symbol-case-keys", None, tail(pres))
    else:
        forms = tail(pres)
        return xar_st_m_render(forms, py("py")(js("js"), ts("ts"), rs("rust")), (
            lambda pyb:
                (
                    lambda nodeb:
                        (
                            lambda pr:
                                (
                                    lambda jr:
                                        (
                                            lambda ok:
                                                xar_st_report("symbol-case-keys", ok, (
                                                    "symbol case keys (single and list) and a non-last t/else default behave as in Alien under python3/node; js int skips only space/tab/CR/LF (VT, FF, leading NUL give 0; embedded NUL stops the number)"
                                                    if al_truthy(ok)
                                                    else ("py=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)))
                                                ))
                                        )((
                                                (
                                                    (
                                                        (
                                                            (
                                                                xar_st_m_chk(rs, _has("== sym(\"a\")"), _no("const sym"))
                                                                if al_truthy(xar_has_all(ts, "const sym = (s: string): symbol => Symbol.for(s)", "case sym(\"a\"):"))
                                                                else None
                                                            )
                                                            if al_equal(xar_trim(head(tail(jr))), (want + " 0,0,0,12,0,-7,5,0"))
                                                            else None
                                                        )
                                                        if al_num_eq(head(jr), 0)
                                                        else None
                                                    )
                                                    if al_equal(xar_trim(head(tail(pr))), want)
                                                    else None
                                                )
                                                if al_num_eq(head(pr), 0)
                                                else None
                                            ))
                                )((
                                        (xar_skip("node", "symbol-case-keys javascript execution", (td + "/x")), [0, (want + " 0,0,0,12,0,-7,5,0"), ""])[-1]
                                        if al_equal(nodeb, "")
                                        else sys_exec(
                                            [nodeb, "-"],
                                            (js + "\nconsole.log(main().map(String).join(\",\"), ints().map(String).join(\",\"));\n")
                                        )
                                    ))
                        )((
                                (xar_skip("python3", "symbol-case-keys python execution", (td + "/x")), [0, want, ""])[-1]
                                if al_equal(pyb, "")
                                else sys_exec([pyb, "-"], (py + "\nprint(\",\".join(map(str, main())))\n"))
                            ))
                )(xar_which_cached("node", td))
        )(xar_which_cached("python3", td)))

# Self-test verifying `;;` docblock preservation, escaping, indentation, `--annotate` interplay, and banner/header filtering across py/js/ts/rust.
# !caps: (!io !fs !exec)
def xar_st_docblocks(td):
    src = (";;; FILE-HEADER-MUST-NOT-ATTACH\n" + ";;; Second file header line\n" + "\n" + ";;; ========\n" + ";; --------\n" + ";; Core math module.\r\n" + "(module doc.math\n" + "  (export Box make-box Val ok-p add-safe)\n" + "  ;; Tagged value ADT.\n" + "  (data Val (Empty) (Num (v i64))) ;; TRAILING-MUST-NOT-ATTACH\n" + "  (struct Box (x i64))\n" + "\n" + "  ;; Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n" + "  ;;\n" + "  ;;   - preserves extra leading space\n" + "  (def add-safe ((x i64) (y i64)) -> i64\n" + "    (+ x y)))\n" + "\n" + "(import doc.math :as dm)\n" + "\n" + ";; Private helper after elided inline import.\n" + "(def- helper-double ((n i64)) -> i64\n" + "  (dm/add-safe n n))\n" + "\n" + ";;; ========\n" + ";;; SECTION-BANNER-MUST-NOT-ATTACH\n" + ";;; ========\n" + "(def no-doc-after-divider ((n i64)) -> i64 n)\n" + "\n" + ";; Pipe-escaped function docblock.\n" + "(def |pipe-fn| ((x i64)) -> i64 x)\n" + "\n" + ";; Macro docblock.\n" + "(defmacro id-mac (x) x)\n")
    return xar_with_parsed(
        "docblocks",
        forms,
        src,
        xar_st_m_render_src(src, forms, py_out("py")(
            js_out("js"),
            ts_out("ts"),
            rs_out("rust"),
            go_out("go"),
            erl_out("erl"),
            py_ann("py", True),
            js_ann("js", True),
            rs_ann("rust", True)
        ), xar_with_py_js_check(
            td,
            "doc",
            py_out,
            js_out,
            py_ok,
            py_err,
            js_ok,
            js_err,
            xar_with_py_js_check(
                td,
                "docann",
                py_ann,
                js_ann,
                pya_ok,
                pya_err,
                jsa_ok,
                jsa_err,
                (
                    lambda py_chk:
                        (
                            lambda js_chk:
                                (
                                    lambda ts_chk:
                                        (
                                            lambda rs_chk:
                                                (
                                                    lambda go_chk:
                                                        (
                                                            lambda erl_chk:
                                                                (
                                                                    lambda ok:
                                                                        xar_st_report("docblocks", ok, (
                                                                            "docblocks preserved in py/js/ts/rust/go/erl (nested module indent, */ escape, |pipe-fn|, --annotate, banners/dividers/trailing skipped)"
                                                                            if al_truthy(ok)
                                                                            else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err), "pya_ok"(pya_ok, pya_err), "jsa_ok"(jsa_ok, jsa_err)) + xar_st_m_flags("py_chk"(py_chk), "js_chk"(js_chk), "ts_chk"(ts_chk), "rs_chk"(rs_chk), "go_chk"(go_chk), "erl_chk"(erl_chk)) + " py_err=" + py_err + " js_err=" + js_err)
                                                                        ))
                                                                )((
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                ((erl_chk if al_truthy(go_chk) else None) if al_truthy(rs_chk) else None)
                                                                                                if al_truthy(ts_chk)
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(js_chk)
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(py_chk)
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(jsa_ok)
                                                                                    else None
                                                                                )
                                                                                if al_truthy(pya_ok)
                                                                                else None
                                                                            )
                                                                            if al_truthy(js_ok)
                                                                            else None
                                                                        )
                                                                        if al_truthy(py_ok)
                                                                        else None
                                                                    ))
                                                        )(xar_st_m_chk(erl_out, _has(
                                                                "%% Core math module.\n% module doc.math",
                                                                "%% Pipe-escaped function docblock.\n% -spec pipe_fn(",
                                                                "%% Private helper after elided inline import.\n% local\n"
                                                            ), _no("FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH")))
                                                )(xar_st_m_chk(go_out, _has(
                                                        "// Core math module.\n// module doc.math",
                                                        "// Pipe-escaped function docblock.\nfunc pipeFn",
                                                        "// Private helper after elided inline import.\n// local\nfunc helperDouble"
                                                    ), _no("FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH")))
                                        )((
                                                (
                                                    xar_st_m_has_none(rs_out, "FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH", "========")
                                                    if al_truthy(xar_has_all(rs_ann, "// Alien: ", "/// Private helper after elided inline import."))
                                                    else None
                                                )
                                                if al_truthy(xar_has_all(
                                                    rs_out,
                                                    "/// Core math module.\npub mod doc {",
                                                    "        /// Tagged value ADT.\n",
                                                    "        /// Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n        ///\n        ///   - preserves extra leading space\n        pub fn add_safe",
                                                    "/// Private helper after elided inline import.\n// local\nfn helper_double",
                                                    "/// Macro docblock.\n"
                                                ))
                                                else None
                                            ))
                                )(xar_st_m_chk(ts_out, _has(
                                        "/** Core math module. */\nexport namespace doc.math",
                                        "  /** Tagged value ADT. */\n",
                                        "  /**\n   * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n   *\n   *   - preserves extra leading space\n   */\n",
                                        "/** Private helper after elided inline import. */\n"
                                    ), _no(
                                        "*/ alert(1)",
                                        "FILE-HEADER-MUST-NOT-ATTACH",
                                        "SECTION-BANNER-MUST-NOT-ATTACH",
                                        "TRAILING-MUST-NOT-ATTACH"
                                    )))
                        )((
                                (
                                    xar_st_m_has_none(js_out, "*/ alert(1)", "FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH", "========")
                                    if al_truthy(xar_has_all(js_ann, "// Alien: ", "/** Private helper after elided inline import. */"))
                                    else None
                                )
                                if al_truthy(xar_has_all(
                                    js_out,
                                    "/** Core math module. */\n// module doc.math",
                                    "/** Tagged value ADT. */\n",
                                    "/**\n * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n *\n *   - preserves extra leading space\n */\n",
                                    "/** Private helper after elided inline import. */\n// local\n",
                                    "/** Macro docblock. */\n"
                                ))
                                else None
                            ))
                )((
                        (
                            xar_st_m_has_none(py_out, "FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH", "========", "--------", "\r")
                            if al_truthy(xar_has_all(py_ann, "# Alien: ", "# Private helper after elided inline import."))
                            else None
                        )
                        if al_truthy(xar_has_all(
                            py_out,
                            "# Core math module.\n# module doc.math",
                            "# Tagged value ADT.\n",
                            "# Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n#\n#   - preserves extra leading space\n",
                            "# Private helper after elided inline import.\n# local\ndef helper_double",
                            "# Pipe-escaped function docblock.\n",
                            "# Macro docblock.\n"
                        ))
                        else None
                    ))
            )
        ))
    )

# Write one rendered Go test program to a temporary `.go` file, syntax-check it via `gofmt`, and unlink it.
# !caps: (!io !fs !exec)
def xar_st_go_check_one(td, stem, src_go):
    return xar_st_m_with_val(td, (ok(err, (stem + ".go"), src_go, "go"))(), (ok, err))

# Self-test verifying the Go renderer across `go`/`golang` aliases, ADTs, generics, injective mangling, docblocks, actors, contracts, and `gofmt`.
# !caps: (!io !fs !exec)
def xar_st_go(td):
    norm_ok = (
        al_equal(xar_norm_lang("go"), "go") and
        (al_equal(xar_norm_lang("golang"), "go") and al_equal(xar_norm_lang("GoLang"), "go"))
    )
    rich_src = (";;; ============================================================================\n" + ";;; Section 1: Should NOT attach as docblock\n" + ";;; ============================================================================\n" + "(def no-banner-doc ((x i64)) -> i64 x)\n\n" + ";; Detached comment before blank line.\n\n" + "(def detached-doc ((x i64)) -> i64 x)\n\n" + ";; Core ADT module.\n" + "(module adt.core\n" + "  ;; Generic option sum type.\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  (data (Result ok err) (Ok (val ok)) (Err (msg err)))\n" + "  ;; Boxed value struct.\n" + "  (struct (Box a) (val a))\n" + "  ;; Unwraps positive option values.\n" + "  ;; Falls back when None or non-positive.\n" + "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n" + "    (decreases fb)\n" + "    (match opt\n" + "      (None fb)\n" + "      ((Some v) :when (> v 0) v)\n" + "      ((Some _) fb)))\n" + "  ;; Pure macro inside module.\n" + "  (defmacro when-ok (c &rest body)\n" + "    `(if ,c (progn ,@body) nil)))\n\n" + "(import adt.core :as adt)\n\n" + ";; Injective mangling + Go keywords + literals + actors.\n" + "(def foo-bar ((type i64) (func i64) (range i64) (select i64)) -> i64\n" + "  (+ type func range select))\n" + "(def foo_bar ((chan i64) (defer i64) (go i64) (map map)) -> any !actors\n" + "  (let* ((big 1000000000000000000000000000000)\n" + "         (inf 1e999)\n" + "         (ninf -1e999)\n" + "         (nan (f64/ (f64 0) (f64 0)))\n" + "         (raw \"a\\nb\\t\\\"" + bytes_byte(255) + bytes_byte(128) + "caf" + bytes_byte(195) + bytes_byte(169) + "\")\n" + "         (opt (adt/Some (adt/box-val (adt/make-box 42))))\n" + "         (res (adt/unwrap-pos opt 0))\n" + "         (fut (par-let ((a (force (future 10))) (b 20)) (+ a b)))\n" + "         (rm (recv-match\n" + "               ((or 'ping 'pong) 1)\n" + "               ((:after 100) 0))))\n" + "    (with-arena\n" + "      (catch-return\n" + "        (if (> res 0)\n" + "          (return-val (list big inf ninf nan raw fut rm chan defer go (get map 'k)))\n" + "          (foo-bar 1 2 3 4))))))\n" + "(def punct-arg (|-|) (+ |-| 1))\n")
    pres1 = xar_parse_lisp(xar_st_synthetic_src())
    pres2 = xar_parse_lisp(rich_src)
    if ((head(pres1) is None) or (head(pres2) is None)):
        return xar_st_report("go-renderer", None, "failed to parse go self-test sources")
    else:
        go_syn = xar_st_m_r(tail(pres1), "go", True)
        return xar_st_m_render_src(rich_src, tail(pres2), go_rich("go")(go_rich_ann("go", True)), (
            lambda ok1, err1:
                (
                    lambda ok2, err2:
                        (
                            lambda ok3, err3:
                                (
                                    lambda syn_chk:
                                        (
                                            lambda rich_chk:
                                                (
                                                    lambda doc_chk:
                                                        (
                                                            lambda ok:
                                                                xar_st_report("go-renderer", ok, (
                                                                    ("gofmt=" + xar_okstr(ok1, err1) + "/" + xar_okstr(ok2, err2) + "/" + xar_okstr(ok3, err3) + ", go/golang norm, ADT/generics, injective mangling, docblocks & --annotate ok")
                                                                    if al_truthy(ok)
                                                                    else ("norm=" + xar_st_m_tf(norm_ok) + " ok1=" + xar_okstr(ok1, err1) + " ok2=" + xar_okstr(ok2, err2) + " ok3=" + xar_okstr(ok3, err3) + xar_st_m_flags("syn"(syn_chk), "rich"(rich_chk), "doc"(doc_chk)) + " e1=" + err1 + " e2=" + err2 + " e3=" + err3)
                                                                ))
                                                        )((
                                                                (
                                                                    (
                                                                        (
                                                                            ((doc_chk if al_truthy(rich_chk) else None) if al_truthy(syn_chk) else None)
                                                                            if al_truthy(ok3)
                                                                            else None
                                                                        )
                                                                        if al_truthy(ok2)
                                                                        else None
                                                                    )
                                                                    if al_truthy(ok1)
                                                                    else None
                                                                )
                                                                if al_truthy(norm_ok)
                                                                else None
                                                            ))
                                                )((
                                                        xar_has_all(
                                                            go_rich_ann,
                                                            "// Alien: ",
                                                            "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar"
                                                        )
                                                        if al_truthy(xar_st_m_chk(go_rich, _has(
                                                            "// Core ADT module.\n// module adt.core\n",
                                                            "// Generic option sum type.\ntype AdtCore__Option",
                                                            "// Boxed value struct.\ntype AdtCore__Box",
                                                            "// Unwraps positive option values.\n// Falls back when None or non-positive.\nfunc adt_core__unwrapPos",
                                                            "// Pure macro inside module.\n// macro\nfunc adt_core__whenOk",
                                                            "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar"
                                                        ), _no("Should NOT attach", "Detached comment")))
                                                        else None
                                                    ))
                                        )(xar_st_m_chk(go_rich, _has(
                                                "type AdtCore__Option[A any] interface",
                                                "type AdtCore__None[A any] struct{}",
                                                "type AdtCore__Some[A any] struct",
                                                "type AdtCore__Result[Ok any, Err any] interface",
                                                "\tVal Ok\n",
                                                "\tMsg Err\n",
                                                "type AdtCore__Box[A any] struct",
                                                "func adt_core__whenOk(c any, body ...any)",
                                                "func fooBar(",
                                                "func foo_bar(",
                                                "type_ int64",
                                                "func_ int64",
                                                "range_ int64",
                                                "select_ int64",
                                                "alBigInt(\"1000000000000000000000000000000\")",
                                                "alInf(1)",
                                                "alInf(-1)",
                                                "\\xff\\x80",
                                                "alAssert(",
                                                "// decreases: ",
                                                "// !caps: !actors",
                                                "alFuture(",
                                                "alRecvTimeout(",
                                                "alCatchReturn(",
                                                "alQuasiquote(",
                                                "_, ok := __xar_m.(AdtCore__None[int64])",
                                                "_, ok := __xar_m.(AdtCore__Some[int64])",
                                                "if r := recover(); r != nil"
                                            ), _no("alIsStruct", "func punctArg(_ ", "import \"")))
                                )(xar_has_all(
                                        go_syn,
                                        "// [Alien pure view (go)",
                                        "package alien",
                                        "// Alien: ",
                                        "type Pt struct",
                                        "func makePt(",
                                        "switch ",
                                        "alSym(",
                                        "alWrap("
                                    ))
                        )(*(xar_st_go_check_one(td, "go_rich_ann", go_rich_ann)))
                )(*(xar_st_go_check_one(td, "go_rich", go_rich)))
        )(*(xar_st_go_check_one(td, "go_syn", go_syn))))

# Self-test verifying the Erlang renderer across `-module`/`-export`, records, ADTs, shadowing, actors, injective mangling, docblocks, and `erlc`.
# !caps: (!io !fs !exec)
def xar_st_erl(td):
    src = (";;; ============================================================================\n" + ";;; Section 1: Erlang self-test\n" + ";;; ============================================================================\n" + "\n" + ";; Detached comment followed by blank line must NOT attach.\n" + "\n" + ";; Option ADT for testing tagged tuples.\n" + "(data (Option a) (None) (Some (val a)))\n" + ";; Point record.\n" + "(defstruct pt x y)\n" + ";; Helper with shadowed let* bindings.\n" + "(def- helper-inc ((x i64))\n" + "  (let* ((x (fx+ x 1))\n" + "         (y (fx* x 2))\n" + "         (x (fx+ y 3)))\n" + "    x))\n" + ";; Actor demo with spawn, send, recv-match, and timeout.\n" + "(def actor-demo ((opt (Option i64))) !actors\n" + "  (let* ((me (self))\n" + "         (_p (spawn helper-inc (list 5)))\n" + "         (_s (send me (Some 42)))\n" + "         (v (match opt\n" + "              (None 0)\n" + "              ((Some n) :when (> n 0) n)\n" + "              ((Some _) 0)))\n" + "         (r (recv-match\n" + "              ((Some m) :when (> m 0) m)\n" + "              ((:after 100) nil))))\n" + "    (if (and r (> v 0))\n" + "      (+ r v 1000000000000000000000000000000)\n" + "      (list (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") #(1 2) (map 'k 1)))))\n" + "(def foo-bar (x) x)\n" + "(def foo_bar (x) (+ x 1))\n" + "(def case (after) (if after 1 2))\n" + "(def guard-truthy (v) (match v (x :when x 1) (x :when (and x (> x 0)) 2) (_ 0)))\n" + "(def under-arg (__) (+ __ 1))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("erlang-renderer", None, tail(pres))
    else:
        forms = tail(pres)
        out, df, st, ef, _lines = xar_render_program_src(src, forms, "erl", None)
        out_ann = xar_st_m_rs(src, forms, "erl", True)
        out_nodoc = xar_st_m_r(forms, "erl", None)
        ep = xar_path_join(td, "alien_mod.erl")
        write_file(ep, out)
        erlc_ok, erlc_err = xar_validate_erl(ep, td)
        xar_safe_unlink(ep)
        xar_safe_unlink(xar_path_join(td, "alien_mod.beam"))
        ok_hdr = xar_has_all(
            out,
            "% [Alien pure view (erlang) | 7 fns, 2 structs | 1 effectful]",
            "-module(alien_mod).",
            "-export([actor_demo/1, foo_bar/1, foo_bar_2/1, case_/1, guard_truthy/1, under_arg/1])."
        )
        ok_no_priv = al_bool((not al_truthy(xar_str_contains_p(out, "helper_inc/1"))))
        ok_structs = xar_has_all(
            out,
            "-record(pt, {x, y}).",
            "%% -type option(A) :: {none} | {some, A}.",
            "make_pt(X, Y) -> #pt{x = X, y = Y}."
        )
        ok_shadow = xar_has_all(out, "X_1 = al_wrap((X + 1))", "X_2 = al_wrap((Y + 3))")
        ok_actors = xar_has_all(
            out,
            "self()",
            "spawn(fun() -> helper_inc(5) end)",
            "(Me ! {some, 42})",
            "receive",
            "{some, M} when (M > 0) -> M",
            "after 100 ->"
        )
        ok_exprs = xar_st_m_chk(out, _has(
            "case ",
            "true -> ",
            "false -> ",
            "1000000000000000000000000000000",
            "al_vec([1, 2])",
            "#{k => 1}",
            "al_wrap(",
            "al_truthy(",
            "case_(After) ->",
            "when ((X =/= nil) andalso (X =/= false)) -> 1",
            "when (((X_1 =/= nil) andalso (X_1 =/= false)) andalso (X_1 > 0)) -> 2",
            "under_arg(_V) ->"
        ), _no("when al_truthy(", "when (al_truthy(", "under_arg(_)"))
        ok_no_unused_helpers = al_bool((not al_truthy(xar_str_contains_p(out, "al_div("))))
        ok_docs = (
            (
                xar_st_m_chk(out_nodoc, _has("-module(alien_mod)."), _no("%% Actor demo with spawn"))
                if al_truthy(xar_has_all(out_ann, "% Alien: (def actor-demo", "%% Actor demo with spawn"))
                else None
            )
            if al_truthy(xar_st_m_chk(out, _has(
                "%% Option ADT for testing tagged tuples.\n%% -type option(A)",
                "%% Point record.\n-record(pt, {x, y}).",
                "%% Helper with shadowed let* bindings.\n% local\n",
                "%% Actor demo with spawn, send, recv-match, and timeout.\n% !caps: !actors"
            ), _no("Detached comment", "Section 1: Erlang self-test")))
            else None
        )
        ok_counts = (al_bool(al_num_eq(df, 7)) and (al_bool(al_num_eq(st, 2)) and al_bool(al_num_eq(ef, 1))))
        ok = (
            (
                (
                    (
                        (
                            (
                                (
                                    ((ok_counts if al_truthy(ok_docs) else None) if al_truthy(ok_no_unused_helpers) else None)
                                    if al_truthy(ok_exprs)
                                    else None
                                )
                                if al_truthy(ok_actors)
                                else None
                            )
                            if al_truthy(ok_shadow)
                            else None
                        )
                        if al_truthy(ok_structs)
                        else None
                    )
                    if al_truthy(ok_no_priv)
                    else None
                )
                if al_truthy(ok_hdr)
                else None
            )
            if al_truthy(erlc_ok)
            else None
        )
        return xar_st_report("erlang-renderer", ok, (
            ("erlc=" + xar_okstr(erlc_ok, erlc_err) + " header/export/records/ADTs/shadowing/actors/mangling/docblocks+annotate ok")
            if al_truthy(ok)
            else ("erlc=" + xar_okstr(erlc_ok, erlc_err) + " err=" + xar_trim(erlc_err) + " hdr=" + str(ok_hdr) + " nopriv=" + str(ok_no_priv) + " structs=" + str(ok_structs) + " shadow=" + str(ok_shadow) + " actors=" + str(ok_actors) + " exprs=" + str(ok_exprs) + " unused=" + str(ok_no_unused_helpers) + " docs=" + str(ok_docs) + " counts=" + str(ok_counts))
        ))

# Verify that both AST-level and source-preserving compact renderers keep `map-get-or` un-renamed when `get-or` is shadowed.
def xar_st_compact_shadow_kept_p(src: str) -> bool:
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return None
    else:
        forms = tail(pres)
        cmp, _a, _b, _c, _d = xar_render_compact(forms, "", None)
        cs = xar_st_m_rcmp_src(src, forms, None)
        return (
            xar_str_contains_p(cs, "(map-get-or m")
            if al_truthy(xar_str_contains_p(cmp, "(map-get-or m"))
            else None
        )

# Self-test verifying parameterized containers (`pvec`/`!vec`/`!map`/`pair`), `@unique` annotations,
# container/index guards for `map-get-or`/`get-or`/`vec-get-or`/`pvec-get-or`/`list-head-or`/`try-parse-lisp`,
# and compact shadow protection across all 7 targets (py, js, ts, rust, go, erl, compact).
# !caps: (!io !fs !exec)
def xar_st_containers_and_helpers(td):
    src = ("(struct Bag (pv (pvec i64)) (uv (!vec str)) (um (!map str i64)) (pr (pair str i64)) (nested (pvec (vec i64))))\n" + "(def lookup ((m (!map str i64)) (v (!vec i64)) (p (pvec i64)) (xs (list i64))) -> (pair str i64)\n" + "  (let* (((u (!vec i64)) v)\n" + "         (a (map-get-or m \"a\" 99))\n" + "         (b (get-or m \"nilk\" 99))\n" + "         (c (map-get-or m \"missing\" 7))\n" + "         (d (vec-get-or u -1 -1))\n" + "         (e (vec-get-or u 9 -5))\n" + "         (f (pvec-get-or p 0 -2))\n" + "         (g (pvec-get-or p -9 -3))\n" + "         (h (list-head-or xs 11))\n" + "         (k (list-head-or nil 13)))\n" + "    (list a b c d e f g h k)))\n" + "(def parse-demo ((s str)) (try-parse-lisp s))\n" + "(def run-demo ()\n" + "  (lookup (map \"a\" 1 \"nilk\" nil) #(10 20) #(30 40) '(5 6)))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("containers-and-helpers", None, tail(pres))
    else:
        forms = tail(pres)
        return xar_st_m_render(forms, py("py")(js("js"), ts("ts"), rs("rust"), go_out("go"), erl_out("erl")), (
            lambda cmp, _a7, _b7, _c7, _d7:
                xar_st_m_with_val(td, (go_fmt_ok(go_fmt_err, "ct_helpers.go", go_out, "go"))(erlc_ok(erlc_err, "alien_mod.erl", erl_out, "erl")), (
                    lambda pyb:
                        (
                            lambda nodeb:
                                (
                                    lambda py_want:
                                        (
                                            lambda js_want:
                                                (
                                                    lambda py_drv:
                                                        (
                                                            lambda js_drv:
                                                                (
                                                                    lambda pr:
                                                                        (
                                                                            lambda jr:
                                                                                (
                                                                                    lambda py_ok:
                                                                                        (
                                                                                            lambda js_ok:
                                                                                                (
                                                                                                    lambda ts_ok:
                                                                                                        (
                                                                                                            lambda rs_ok:
                                                                                                                (
                                                                                                                    lambda go_ok:
                                                                                                                        (
                                                                                                                            lambda erl_ok:
                                                                                                                                (
                                                                                                                                    lambda cmp_re:
                                                                                                                                        (
                                                                                                                                            lambda sh_ok:
                                                                                                                                                (
                                                                                                                                                    lambda cmp_ok:
                                                                                                                                                        (
                                                                                                                                                            lambda ok:
                                                                                                                                                                xar_st_report("containers-and-helpers", ok, (
                                                                                                                                                                    "pvec/!vec/!map types, @unique comments, py/js/go/erl container+index guards, gofmt+erlc, compact shadow guards ok"
                                                                                                                                                                    if al_truthy(ok)
                                                                                                                                                                    else ("py=" + str(py_ok) + ":" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js=" + str(js_ok) + ":" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)) + " ts=" + str(ts_ok) + " rs=" + str(rs_ok) + " go=" + str(go_ok) + ":" + go_fmt_err + " erl=" + str(erl_ok) + ":" + erlc_err + " cmp=" + str(cmp_ok) + " sh=" + str(sh_ok))
                                                                                                                                                                ))
                                                                                                                                                        )((
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            ((cmp_ok if al_truthy(erl_ok) else None) if al_truthy(go_ok) else None)
                                                                                                                                                                            if al_truthy(rs_ok)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(ts_ok)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(js_ok)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(py_ok)
                                                                                                                                                                else None
                                                                                                                                                            ))
                                                                                                                                                )((
                                                                                                                                                        (
                                                                                                                                                            sh_ok
                                                                                                                                                            if al_truthy(xar_has_all(
                                                                                                                                                                cmp,
                                                                                                                                                                "(pvec i64)",
                                                                                                                                                                "(!vec i64)",
                                                                                                                                                                "(!map str i64)",
                                                                                                                                                                "(get-or m",
                                                                                                                                                                "(vec-get-or u",
                                                                                                                                                                "(pvec-get-or p",
                                                                                                                                                                "(list-head-or xs",
                                                                                                                                                                "(try-parse-lisp s)"
                                                                                                                                                            ))
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if (not (head(cmp_re) is None))
                                                                                                                                                        else None
                                                                                                                                                    ))
                                                                                                                                        )((
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        xar_st_compact_shadow_kept_p("(import ext :only (get-or))\n(def f (m) (map-get-or m \"a\" 1))\n")
                                                                                                                                                        if al_truthy(xar_st_compact_shadow_kept_p("(struct get (or i64))\n(def f (m) (map-get-or m \"a\" 1))\n"))
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(xar_st_compact_shadow_kept_p("(data D (get-or (x i64)))\n(def f (m) (map-get-or m \"a\" 1))\n"))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(xar_st_compact_shadow_kept_p("(defmacro get-or (m k d) 0)\n(def f (m) (map-get-or m \"a\" 1))\n"))
                                                                                                                                                else None
                                                                                                                                            ))
                                                                                                                                )(xar_parse_lisp(cmp))
                                                                                                                        )((
                                                                                                                                xar_has_all(
                                                                                                                                    erl_out,
                                                                                                                                    "list(integer())",
                                                                                                                                    "#{string() => integer()}",
                                                                                                                                    "al_map_get_or(",
                                                                                                                                    "al_vec_get_or(",
                                                                                                                                    "al_list_head_or(",
                                                                                                                                    "al_try_parse_lisp(S)"
                                                                                                                                )
                                                                                                                                if al_truthy(erlc_ok)
                                                                                                                                else None
                                                                                                                            ))
                                                                                                                )((
                                                                                                                        xar_has_all(
                                                                                                                            go_out,
                                                                                                                            "Pv []int64",
                                                                                                                            "Uv []string",
                                                                                                                            "Um map[string]int64",
                                                                                                                            "Nested [][]int64",
                                                                                                                            "alMapGetOr(",
                                                                                                                            "alVecGetOr(",
                                                                                                                            "alListHeadOr(",
                                                                                                                            "tryParseLisp(s)"
                                                                                                                        )
                                                                                                                        if al_truthy(go_fmt_ok)
                                                                                                                        else None
                                                                                                                    ))
                                                                                                        )(xar_has_all(
                                                                                                                rs,
                                                                                                                "pv: Vec<i64>",
                                                                                                                "uv: Vec<String>",
                                                                                                                "um: HashMap<String, i64>",
                                                                                                                "pr: (String, i64)",
                                                                                                                "let u: Vec<i64> = v; // !unique",
                                                                                                                "try_parse_lisp(s)"
                                                                                                            ))
                                                                                                )(xar_has_all(
                                                                                                        ts,
                                                                                                        "pv: readonly bigint[]",
                                                                                                        "uv: readonly string[]",
                                                                                                        "um: ReadonlyMap<string, bigint>",
                                                                                                        "pr: [string, bigint]",
                                                                                                        "nested: readonly (readonly bigint[])[]",
                                                                                                        "const u: readonly bigint[] = v; // !unique",
                                                                                                        "al_map_get_or",
                                                                                                        "al_vec_get_or",
                                                                                                        "al_list_head_or"
                                                                                                    ))
                                                                                        )((
                                                                                                (
                                                                                                    xar_str_contains_p(js, "tryParseLisp(s)")
                                                                                                    if al_equal(xar_trim(head(tail(jr))), js_want)
                                                                                                    else None
                                                                                                )
                                                                                                if al_num_eq(head(jr), 0)
                                                                                                else None
                                                                                            ))
                                                                                )((
                                                                                        (
                                                                                            xar_has_all(
                                                                                                py,
                                                                                                "pv: list[int]",
                                                                                                "uv: list[str]",
                                                                                                "um: dict[str, int]",
                                                                                                "pr: tuple[str, int]",
                                                                                                "u: list[int] = v  # !unique",
                                                                                                "try_parse_lisp(s)"
                                                                                            )
                                                                                            if al_equal(xar_trim(head(tail(pr))), py_want)
                                                                                            else None
                                                                                        )
                                                                                        if al_num_eq(head(pr), 0)
                                                                                        else None
                                                                                    ))
                                                                        )((
                                                                                (xar_skip("node", "containers-and-helpers node", (td + "/x")), [0, js_want, ""])[-1]
                                                                                if al_equal(nodeb, "")
                                                                                else sys_exec([nodeb, "-"], js_drv)
                                                                            ))
                                                                )((
                                                                        (xar_skip("python3", "containers-and-helpers python", (td + "/x")), [0, py_want, ""])[-1]
                                                                        if al_equal(pyb, "")
                                                                        else sys_exec([pyb, "-"], py_drv)
                                                                    ))
                                                        )((js + "\nfunction _chk(fn) { try { fn(); return 'bad'; } catch (e) { return e instanceof TypeError ? 'ok' : 'bad:' + e; } }\n" + "console.log(runDemo().map(String).join(',')" + " + '|' + _chk(() => al_vec_get_or([10n, 20n], 5.5, -1n))" + " + '|' + _chk(() => al_vec_get_or([10n, 20n], true, -1n))" + " + '|' + _chk(() => al_vec_get_or('hello', 0n, -1n))" + " + '|' + _chk(() => al_map_get_or([0n, 20n], 0n, 99n))" + " + '|' + _chk(() => al_list_head_or('abc', -1n))" + " + '|' + _chk(() => al_list_head_or(42n, -1n)));\n"))
                                                )((py + "\ndef _chk(fn):\n" + "    try:\n" + "        fn()\n" + "        return 'bad'\n" + "    except TypeError:\n" + "        return 'ok'\n" + "print(\",\".join(map(str, run_demo()))" + " + '|' + _chk(lambda: al_vec_get_or([10,20], 5.5, -1))" + " + '|' + _chk(lambda: al_vec_get_or([10,20], True, -1))" + " + '|' + _chk(lambda: al_vec_get_or('hello', 0, -1))" + " + '|' + _chk(lambda: al_map_get_or([0, 20], 0, 99))" + " + '|' + _chk(lambda: al_list_head_or('abc', -1))" + " + '|' + _chk(lambda: al_list_head_or(42, -1)))\n"))
                                        )("1,null,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok")
                                )("1,None,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok")
                        )(xar_which_cached("node", td))
                )(xar_which_cached("python3", td)))
        )(*(xar_render_compact(forms, "", None))))

# R4-10: match or-patterns with bindings (py/js/ts/rust + expr + guarded), nested cons-patterns, Rust non-ADT fallback.
# !caps: (!io !fs !exec)
def xar_st_r4_10_match(td):
    src = ("(data E (A (x i64) (y i64)) (B (y i64) (x i64)))\n" + "(def f ((e E)) -> i64 (match e ((or (A x y) (B y x)) (- x y))))\n" + "(def fg ((e E)) -> i64 (match e ((or (A x y) (B y x)) :when (> x y) (- x y)) (_ 0)))\n" + "(def fexpr ((e E)) -> i64 (+ 1 (match e ((or (A x y) (B y x)) (- x y)))))\n" + "(def g (xs) (match xs ((cons a (cons b rest)) (list a b rest)) ((cons a nil) (list a)) (nil 'empty) (_ 'other)))\n" + "(def g2 (xs) (match xs ((cons a (list b c)) (list a b c)) (_ 'nope)))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("r4-10-match-or-cons-rust", None, tail(pres))
    else:
        forms = tail(pres)
        return xar_st_m_render(forms, py("py")(js("js"), ts("ts"), rs("rust")), xar_with_py_js_check(
            td,
            "r410",
            py,
            js,
            py_ok,
            py_err,
            js_ok,
            js_err,
            (
                lambda pyb:
                    (
                        lambda nodeb:
                            (
                                lambda py_want:
                                    (
                                        lambda pr:
                                            (
                                                lambda js_want:
                                                    (
                                                        lambda jr:
                                                            (
                                                                lambda py_run:
                                                                    (
                                                                        lambda js_run:
                                                                            (
                                                                                lambda rs_ok:
                                                                                    (
                                                                                        lambda ts_ok:
                                                                                            (
                                                                                                lambda py_txt:
                                                                                                    (
                                                                                                        lambda ok:
                                                                                                            xar_st_report("r4-10-match-or-cons-rust", ok, (
                                                                                                                "or-pattern bindings (py/js/ts/rust + guarded + expr), flattened cons patterns, Rust non-ADT fallback ok"
                                                                                                                if al_truthy(ok)
                                                                                                                else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + " py_run=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js_run=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)) + xar_st_m_flags("rs"(rs_ok), "ts"(ts_ok), "py_txt"(py_txt)))
                                                                                                            ))
                                                                                                    )((
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        ((py_txt if al_truthy(ts_ok) else None) if al_truthy(rs_ok) else None)
                                                                                                                        if al_truthy(js_run)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(py_run)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(js_ok)
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(py_ok)
                                                                                                            else None
                                                                                                        ))
                                                                                            )(xar_st_m_chk(py, _has("case A(x, y) | B(y, x):", "case [a, b, *rest]:"), _no("*[")))
                                                                                    )(xar_has_all(ts, "const x = __xar_m.x;", "const y = __xar_m.y;"))
                                                                            )(xar_st_m_chk(rs, _has("E::A(x, y) | E::B(y, x) =>", "is_pair(__xar_m)", ".is_none()"), _no("y_2", "x_2", "===", "null")))
                                                                    )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want)))
                                                            )((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want)))
                                                    )((
                                                            (xar_skip("node", "r4-10 node execution", (td + "/x")), [0, js_want, ""])[-1]
                                                            if al_equal(nodeb, "")
                                                            else sys_exec(
                                                                [nodeb, "-"],
                                                                (js + "\nconsole.log([f(A(10n, 3n)), f(B(3n, 10n)), fg(A(10n, 3n)), fg(B(10n, 3n)), " + "fexpr(A(10n, 3n)), fexpr(B(3n, 10n))].map(String).join(\",\"));\n")
                                                            )
                                                        ))
                                            )("7,7,7,0,8,8")
                                    )((
                                            (xar_skip("python3", "r4-10 python execution", (td + "/x")), [0, py_want, ""])[-1]
                                            if al_equal(pyb, "")
                                            else sys_exec(
                                                [pyb, "-"],
                                                (py + "\nprint(f(A(10, 3)), f(B(3, 10)), fg(A(10, 3)), fg(B(10, 3)), " + "fexpr(A(10, 3)), fexpr(B(3, 10)), " + "g([1, 2, 3, 4]), g([9]), g(None), g(42), g2([10, 20, 30]), g2([10]))\n")
                                            )
                                        ))
                            )("7 7 7 0 8 8 [1, 2, [3, 4]] [9] empty other [10, 20, 30] nope")
                    )(xar_which_cached("node", td))
            )(xar_which_cached("python3", td))
        ))

# Tests whether rendering a parsed program in `lang` fails closed (raises) instead of producing output.
# !caps: !try
def xar_st_render_raises_p(forms, lang):
    r = xa_try((lambda : (lambda out: out)(xar_st_m_r(forms, lang, None))))
    return al_bool((not al_eq(al_at(r, 0), sym("ok"))))

# Tests whether rendering fails closed for every language in a list.
# !caps: !try
def xar_st_render_raises_all_p(forms, langs):
    if (langs is None):
        return True
    elif al_truthy(xar_st_render_raises_p(forms, head(langs))):
        return xar_st_render_raises_all_p(forms, tail(langs))
    else:
        return None

# Neon-audit #5: nested `else` binds and a top-level `else` head stays the catch-all (live py/node values match the
# compiler); asymmetric or-patterns and binding ors a target cannot express faithfully fail closed.
# !caps: (!io !fs !exec !try)
def xar_st_else_or_patterns(td):
    src = ("(data Wrapper (WrapElse (item any)))\n" + "(data Pair2 (P2 (a any) (b any)))\n" + "(def f ()\n" + "  (let ((else 1))\n" + "    (list (match (WrapElse 99) ((WrapElse else) else))\n" + "          (match (P2 3 4) ((P2 _ else) else))\n" + "          (match 7 (else else))\n" + "          (match (P2 5 6) ((or (P2 else 0) (P2 else 6)) else) (_ 0))\n" + "          (match (WrapElse 8) ((WrapElse else) :when (> else 5) else) (_ 0)))))\n" + "(def g (a b) (match (P2 a b) ((or (P2 x _) (P2 _ x)) :when (>= x 1) x) (_ 0)))\n")
    nogo_src = ("(data Wrapper (WrapElse (item any)))\n" + "(def f () (let ((else 1)) (list (match (WrapElse 99) ((WrapElse else) else)) (match 7 (else else)))))\n")
    asym_src = "(data Color Red Blue)\n(def f () (let ((else 1)) (match (Blue) ((or Red else) else))))\n"
    pres = xar_parse_lisp(src)
    gres = xar_parse_lisp(nogo_src)
    ares = xar_parse_lisp(asym_src)
    if ((head(pres) is None) or (head(gres) is None) or (head(ares) is None)):
        return xar_st_report("else-or-pattern-semantics", None, "self-test source parse error")
    else:
        forms = tail(pres)
        gforms = tail(gres)
        aforms = tail(ares)
        return xar_st_m_render(forms, py("py")(js("js")), xar_st_m_render(gforms, rs("rust")(er("erl"), go("go")), xar_with_py_js_check(
            td,
            "elsepat",
            py,
            js,
            py_ok,
            py_err,
            js_ok,
            js_err,
            (
                lambda pyb:
                    (
                        lambda nodeb:
                            (
                                lambda py_want:
                                    (
                                        lambda pr:
                                            (
                                                lambda js_want:
                                                    (
                                                        lambda jr:
                                                            (
                                                                lambda py_run:
                                                                    (
                                                                        lambda js_run:
                                                                            (
                                                                                lambda rs_ok:
                                                                                    (
                                                                                        lambda er_ok:
                                                                                            (
                                                                                                lambda go_ok:
                                                                                                    (
                                                                                                        lambda rej_asym:
                                                                                                            (
                                                                                                                lambda rej_guard:
                                                                                                                    (
                                                                                                                        lambda ok:
                                                                                                                            xar_st_report("else-or-pattern-semantics", ok, (
                                                                                                                                "nested else binds and top-level else stays the catch-all (py/js live, rust/erl/go text); asymmetric or and unfaithful guarded rust/erl binding ors fail closed"
                                                                                                                                if al_truthy(ok)
                                                                                                                                else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + " py_run=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js_run=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)) + xar_st_m_flags("rs"(rs_ok), "erl"(er_ok), "go"(go_ok), "rej_asym"(rej_asym), "rej_guard"(rej_guard)))
                                                                                                                            ))
                                                                                                                    )((
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            (
                                                                                                                                                ((rej_guard if al_truthy(rej_asym) else None) if al_truthy(go_ok) else None)
                                                                                                                                                if al_truthy(er_ok)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(rs_ok)
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_truthy(js_run)
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(py_run)
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_truthy(js_ok)
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(py_ok)
                                                                                                                            else None
                                                                                                                        ))
                                                                                                            )(xar_st_render_raises_all_p(forms, ["rust", "erl"]))
                                                                                                    )(xar_st_render_raises_all_p(aforms, ["py", "js", "ts", "rust", "go", "erl"]))
                                                                                            )(xar_has_all(go, "if __xar_v, ok := __xar_m.(", "else__2 := __xar_v.Item", "return else__2"))
                                                                                    )(al_bool((not al_truthy(xar_str_contains_p(er, "{wrapelse, _} -> Else")))))
                                                                            )(al_bool((not al_truthy(xar_str_contains_p(rs, "WrapElse(_)")))))
                                                                    )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want)))
                                                            )((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want)))
                                                    )((
                                                            (xar_skip("node", "else-pattern node execution", (td + "/x")), [0, js_want, ""])[-1]
                                                            if al_equal(nodeb, "")
                                                            else sys_exec(
                                                                [nodeb, "-"],
                                                                (js + "\nconsole.log([f().map(String).join(\",\"), g(0n, 5n), g(3n, 0n), g(0n, 0n)].map(String).join(\" \"));\n")
                                                            )
                                                        ))
                                            )("99,4,1,5,8 0 3 0")
                                    )((
                                            (xar_skip("python3", "else-pattern python execution", (td + "/x")), [0, py_want, ""])[-1]
                                            if al_equal(pyb, "")
                                            else sys_exec([pyb, "-"], (py + "\nprint(f(), g(0, 5), g(3, 0), g(0, 0))\n"))
                                        ))
                            )("[99, 4, 1, 5, 8] 0 3 0")
                    )(xar_which_cached("node", td))
            )(xar_which_cached("python3", td))
        )))

# R4-11: live py + node execution parity for nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63.
# !caps: (!io !fs !exec)
def xar_st_r4_11_sem(td):
    src = ("(def f ()\n" + "  (list (eq t 1) (equal 1 1.0)\n" + "        (null (= 1 2)) (eq (= 1 2) nil) (eq (= 1 2) 0)\n" + "        (/ 5.0 2.0) (/ -5.0 2.0) (/ -7 2)\n" + "        (fxshl 1 64) (fxshl 1 -1) (fxshr -8 64) (fxshr 8 -1)\n" + "        (+ (+) 1) (* (*) 5)\n" + "        (not t) (not nil)\n" + "        (int \"12abc\") (int \"abc\") (int -3.7)\n" + "        (equal (list 1 2) (list 1.0 2.0)) (equal (list (= 1 2)) (list nil))\n" + "        (case (= 1 2) ((nil) 1) (0 3) (else 9))\n" + "        (case (= 1 1) (1 10) (else 20))\n" + "        (case 1.0 (1 10) (else 30))))\n" + "(def cstmt (x) (case x ((nil) 1) (0 3) (1 10) (else 9)))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("r4-11-sem-parity", None, tail(pres))
    else:
        forms = tail(pres)
        return xar_st_m_render(forms, py("py")(js("js"), ts("ts")), xar_with_py_js_check(
            td,
            "r411",
            py,
            js,
            py_ok,
            py_err,
            js_ok,
            js_err,
            (
                lambda pyb:
                    (
                        lambda nodeb:
                            (
                                lambda py_want:
                                    (
                                        lambda pr:
                                            (
                                                lambda js_want:
                                                    (
                                                        lambda jr:
                                                            (
                                                                lambda py_run:
                                                                    (
                                                                        lambda js_run:
                                                                            (
                                                                                lambda ts_ok:
                                                                                    (
                                                                                        lambda ok:
                                                                                            xar_st_report("r4-11-sem-parity", ok, (
                                                                                                "py/js/ts nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63 match Alien"
                                                                                                if al_truthy(ok)
                                                                                                else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + " py=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)) + " ts=" + xar_st_m_tf(ts_ok))
                                                                                            ))
                                                                                    )((
                                                                                            (
                                                                                                ((ts_ok if al_truthy(js_run) else None) if al_truthy(py_run) else None)
                                                                                                if al_truthy(js_ok)
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(py_ok)
                                                                                            else None
                                                                                        ))
                                                                            )(xar_has_all(ts, "0n", "1n", "al_bool", "al_eq", "al_equal", "& 63n"))
                                                                    )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want)))
                                                            )((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want)))
                                                    )((
                                                            (xar_skip("node", "r4-11 node execution", (td + "/x")), [0, js_want, ""])[-1]
                                                            if al_equal(nodeb, "")
                                                            else sys_exec(
                                                                [nodeb, "-"],
                                                                (js + "\nconsole.log(f().map(String).join(\",\"), [cstmt(null), cstmt(0n), cstmt(true), cstmt(1.0)].map(String).join(\",\"));\n")
                                                            )
                                                        ))
                                            )("null,null,true,true,null,2.5,-2.5,-4,1,0,-8,0,1,5,null,true,12,0,-3,null,true,1,20,30 1,3,9,9")
                                    )((
                                            (xar_skip("python3", "r4-11 python execution", (td + "/x")), [0, py_want, ""])[-1]
                                            if al_equal(pyb, "")
                                            else sys_exec([pyb, "-"], (py + "\nprint(f(), [cstmt(None), cstmt(0), cstmt(True), cstmt(1.0)])\n"))
                                        ))
                            )("[None, None, True, True, None, 2.5, -2.5, -4, 1, 0, -8, 0, 1, 5, None, True, 12, 0, -3, None, True, 1, 20, 30] [1, 3, 9, 9]")
                    )(xar_which_cached("node", td))
            )(xar_which_cached("python3", td))
        ))

# Rev-FixR5R4Tools H5, M1, M3, M4, L1, L2: live Python + Node parity for numeric match patterns,
# dict-key al_equal, shadowed-builtin expr-mode :when guards, IEEE 754 f64 div-by-zero, *rest -> None, and strict `=`.
# !caps: (!io !fs !exec)
def xar_st_rev_parity(td):
    src = ("(data E (A (x any) (y any)) (B (y any) (x any)))\n" + "(def mnum (x) (match x (1 'one) (0 'zero) (1.0 'fone) ('1 'qone) (_ 'other)))\n" + "(def mcons (xs)\n" + "  (match xs\n" + "    ((cons a (cons b rest)) :when (null rest) (list 'two a b))\n" + "    ((cons a (cons b rest)) (list a b rest))\n" + "    (nil 'empty)\n" + "    (_ 'other)))\n" + "(def mcons-tail (xs) (match xs ((cons a rest) (list a (null rest) rest)) (_ 'other)))\n" + "(def mguard-shadow (e)\n" + "  (+ 10 (match e\n" + "          ((or (A not _) (B _ not)) :when (not 1) 5)\n" + "          (_ 0))))\n" + "(def sem-extra ()\n" + "  (list\n" + "    (mnum t) (mnum 1.0) (mnum 1) (mnum nil) (mnum 0)\n" + "    (equal (map 1 10) (map t 10))\n" + "    (equal (map 1 10) (map 1.0 10))\n" + "    (equal (map 1 10) (map 1 10))\n" + "    (mguard-shadow (A (lambda (z) 0) 99))\n" + "    (mguard-shadow (B 99 (lambda (z) 0)))\n" + "    (mguard-shadow (A (lambda (z) nil) 99))\n" + "    (= 1 1.0) (= t 1) (= 1 1) (= 1.5 1.5)\n" + "    (if (= 1 1.0) 1 0) (if (= t 1) 1 0)\n" + "    (/ 1.0 0.0) (/ -1.0 0.0) (/ 1.0 -0.0) (/ -1.0 -0.0) (f64= (/ 0.0 0.0) (/ 0.0 0.0))))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("rev-h5-m1-m3-m4-l1-l2", None, tail(pres))
    else:
        forms = tail(pres)
        return xar_st_m_render(forms, py("py")(js("js")), xar_with_py_js_check(
            td,
            "revp",
            py,
            js,
            py_ok,
            py_err,
            js_ok,
            js_err,
            (
                lambda pyb:
                    (
                        lambda nodeb:
                            (
                                lambda py_want:
                                    (
                                        lambda pr:
                                            (
                                                lambda js_want:
                                                    (
                                                        lambda jr:
                                                            (
                                                                lambda py_run:
                                                                    (
                                                                        lambda js_run:
                                                                            (
                                                                                lambda py_txt:
                                                                                    (
                                                                                        lambda ok:
                                                                                            xar_st_report("rev-h5-m1-m3-m4-l1-l2", ok, (
                                                                                                "H5 numeric match, M1 dict-key al_equal, M3 shadowed expr guard, M4 IEEE f64/0, L1 *rest->None, L2 strict = ok"
                                                                                                if al_truthy(ok)
                                                                                                else (xar_st_m_okstrs("py_ok"(py_ok, py_err), "js_ok"(js_ok, js_err)) + " py=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)) + " txt=" + xar_st_m_tf(py_txt))
                                                                                            ))
                                                                                    )((
                                                                                            (
                                                                                                ((py_txt if al_truthy(js_run) else None) if al_truthy(py_run) else None)
                                                                                                if al_truthy(js_ok)
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(py_ok)
                                                                                            else None
                                                                                        ))
                                                                            )(xar_st_m_chk(py, _has("al_num_eq(", "rest = rest or None"), _no("case 1:")))
                                                                    )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want)))
                                                            )((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want)))
                                                    )((
                                                            (xar_skip("node", "rev-parity node execution", (td + "/x")), [0, js_want, ""])[-1]
                                                            if al_equal(nodeb, "")
                                                            else sys_exec([nodeb, "-"], (js + "\nconsole.log(semExtra().map(String).join(\",\"));\n"))
                                                        ))
                                            )("Symbol(other),Symbol(fone),Symbol(one),Symbol(other),Symbol(zero),null,null,true,15,15,10,null,null,true,true,0,0,Infinity,-Infinity,-Infinity,Infinity,null")
                                    )((
                                            (xar_skip("python3", "rev-parity python execution", (td + "/x")), [0, py_want, ""])[-1]
                                            if al_equal(pyb, "")
                                            else sys_exec(
                                                [pyb, "-"],
                                                (py + "\nprint(sem_extra(), mcons([1, 2]), mcons([1, 2, 3]), mcons_tail([9]))\n")
                                            )
                                        ))
                            )("[other, fone, one, other, zero, None, None, True, 15, 15, 10, None, None, True, True, 0, 0, inf, -inf, -inf, inf, None] [two, 1, 2] [1, 2, [3]] [9, True, None]")
                    )(xar_which_cached("node", td))
            )(xar_which_cached("python3", td))
        ))

# Sol-5: compact mode must track quasiquote/unquote nesting depth and decode pipe-escaped binders like |cat|.
# !caps: !io
def xar_st_sol_5_compact():
    src = ("(def q () `(defun foo () (string-append \"a\" \"b\")))\n" + "(def q2 (x) `(defun foo () ,(string-append x \"b\") `(inner ,(string-append \"c\" \"d\") ,,(string-append x \"e\"))))\n" + "(def q3 () (quasiquote (defun bar () (string-append \"x\" \"y\"))))\n" + "(def s (|cat|) (string-append \"a\" \"b\"))\n" + "(def s2 () (let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n" + "(def s3 () (let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n" + "(def ok-act () (string-append \"a\" \"b\"))\n")
    return xar_with_parsed(
        "sol-5-compact-qq-bar",
        forms,
        src,
        xar_st_m_render_src(src, forms, out_src(_cmp_src)(out_ast(_cmp)), (
            lambda src_ok:
                (
                    lambda ast_ok:
                        (
                            lambda ok:
                                xar_st_report("sol-5-compact-qq-bar", ok, (
                                    "compact source & AST rewriters preserve quasiquote depth and decode |cat|/|\\c\\aT|/|CAT| binders"
                                    if al_truthy(ok)
                                    else ("src_ok=" + xar_st_m_tf(src_ok) + " ast_ok=" + xar_st_m_tf(ast_ok) + "\nSRC:\n" + out_src + "\nAST:\n" + out_ast)
                                ))
                        )((ast_ok if al_truthy(src_ok) else None))
                )(xar_st_m_chk(out_ast, _has(
                        "(quasiquote (defun foo nil (string-append \"a\" \"b\")))",
                        "(unquote (cat x \"b\"))",
                        "(unquote (string-append \"c\" \"d\"))",
                        "(unquote (cat x \"e\"))",
                        "(def s (cat) (string-append \"a\" \"b\"))",
                        "(let ((cat (lambda (a b) 77))) (string-append \"a\" \"b\"))",
                        "(def ok-act ()\n  (cat \"a\" \"b\"))"
                    ), _no("(quasiquote (def foo")))
        )(xar_st_m_chk(out_src, _has(
                "`(defun foo () (string-append \"a\" \"b\"))",
                ",(cat x \"b\")",
                "`(inner ,(string-append \"c\" \"d\") ,,(cat x \"e\"))",
                "(quasiquote (defun bar () (string-append \"x\" \"y\")))",
                "(def s (|cat|) (string-append \"a\" \"b\"))",
                "(let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\"))",
                "(let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\"))",
                "(def ok-act () (cat \"a\" \"b\"))"
            ), _no("`(def foo"))))
    )

# Regression helper for Wave 2 adversarial findings (H1-H3, M4-M8): nested-module Erlang types,
# colliding type params with Python `compile()`, `_`/arity-mismatch/built-in Erlang types, `!a` unique params, multiline `(fn () R)`, and Rust `Box<dyn Fn>`.
# !caps: (!io !fs !exec)
def xar_st_wave2_edge_checks(td):
    src = ("(struct (ColBox a-b a_b) (x a-b) (y a_b))\n" + "(type (ColAlias a-b a_b) (pair a-b a_b))\n" + "(def (collide a-b a_b) ((x a-b) (y a_b)) -> (pair a-b a_b) (cons x y))\n" + "(def (take-uniq a) ((x !a)) -> !a x)\n" + "(def higher ((f (fn ((fn (i64) i64)) i64))) -> i64 (f (lambda (n) n)))\n" + "(type LongThunk (fn () (map str (map str (map str (map str (pair i64 str)))))))\n" + "(module Outer (module Inner (type DeepAlias i64)))\n" + "(type (UnderTp _) i64)\n" + "(type (UnderUse _) _)\n" + "(type (ExtraList a b) (list a b))\n" + "(type (ExtraPair a b c) (pair a b c))\n" + "(type (ExtraStruct a b) (struct a b))\n" + "(type (BadHead a) ((i64 a) i64))\n" + "(type (ImpFn a b) (fn (a . b) i64))\n" + "(module ValOnly (export foo) (def foo ((x i64)) -> i64 x))\n" + "(import ValOnly)\n" + "(type foo i64)\n" + "(type bar foo)\n" + "(type node i64)\n" + "(type (list a) a)\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return (None, tail(pres))
    else:
        forms = tail(pres)
        return xar_st_m_render_src(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), go_out(_go), erl_out("erl"), cmp_ast(_cmp)), (
            lambda pyp:
                (
                    lambda jsp:
                        (
                            lambda gp:
                                (
                                    lambda ep:
                                        (write_file(pyp, py), write_file(jsp, js), write_file(gp, go_out), write_file(ep, erl_out), (
                                            lambda js_ok, js_err:
                                                (
                                                    lambda go_ok, go_err:
                                                        (
                                                            lambda erlc_ok, erlc_err:
                                                                (
                                                                    lambda pyb:
                                                                        (
                                                                            lambda pyc_res:
                                                                                (
                                                                                    lambda py_ok:
                                                                                        (
                                                                                            lambda py_err:
                                                                                                (xar_safe_unlink(pyp), xar_safe_unlink(jsp), xar_safe_unlink(gp), xar_safe_unlink(ep), xar_safe_unlink(xar_path_join(td, "alien_mod.beam")), (
                                                                                                    lambda h2_ok:
                                                                                                        (
                                                                                                            lambda m4_ok:
                                                                                                                (
                                                                                                                    lambda m6_ok:
                                                                                                                        (
                                                                                                                            lambda m8_ok:
                                                                                                                                (
                                                                                                                                    lambda erl_ok:
                                                                                                                                        (
                                                                                                                                            lambda ok:
                                                                                                                                                (ok, (
                                                                                                                                                    ""
                                                                                                                                                    if al_truthy(ok)
                                                                                                                                                    else ("edge[py=" + xar_okstr(py_ok, py_err) + " js=" + xar_okstr(js_ok, js_err) + " go=" + xar_okstr(go_ok, go_err) + " erlc=" + xar_okstr(erlc_ok, erlc_err) + xar_st_m_flags("h2"(h2_ok), "m4"(m4_ok), "m6"(m6_ok), "m8"(m8_ok), "erl"(erl_ok)) + "]")
                                                                                                                                                ))
                                                                                                                                        )((
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                ((m8_ok if al_truthy(m6_ok) else None) if al_truthy(m4_ok) else None)
                                                                                                                                                                if al_truthy(h2_ok)
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(erl_ok)
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(go_ok)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(js_ok)
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(py_ok)
                                                                                                                                                else None
                                                                                                                                            ))
                                                                                                                                )((
                                                                                                                                        (
                                                                                                                                            xar_st_m_chk(erl_out, _has(
                                                                                                                                                "inner__deepalias/0",
                                                                                                                                                "-type inner__deepalias() :: integer().",
                                                                                                                                                "-type undertp(_V) :: integer().",
                                                                                                                                                "-type underuse(_V) :: _V.",
                                                                                                                                                "-type extralist(A, _B) :: list(A).",
                                                                                                                                                "-type extrapair(A, B, _C) :: {A, B}.",
                                                                                                                                                "-type extrastruct(_A, _B) :: any().",
                                                                                                                                                "-type badhead(_A) :: any().",
                                                                                                                                                "-type impfn(_A, _B) :: fun(() -> integer()).",
                                                                                                                                                "-type foo() :: integer().",
                                                                                                                                                "-type bar() :: foo().",
                                                                                                                                                "%% -type node() :: integer().",
                                                                                                                                                "%% -type list(A) :: A."
                                                                                                                                            ), _no("valonly__foo()", "node/0", "list/1"))
                                                                                                                                            if (not al_truthy(xar_str_contains_p(erlc_err, "local redefinition of built-in type")))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_truthy(erlc_ok)
                                                                                                                                        else None
                                                                                                                                    ))
                                                                                                                        )(xar_str_contains_p(rs, "pub fn higher(f: impl Fn(Box<dyn Fn(i64) -> i64>) -> i64) -> i64"))
                                                                                                                )(xar_st_m_chk(cmp_ast, _has("(fn ()"), _no("(fn nil")))
                                                                                                        )((
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                xar_str_contains_p(erl_out, "-spec take_uniq(A) -> A.")
                                                                                                                                if al_truthy(xar_str_contains_p(go_out, "func takeUniq[A any](x A) A"))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(xar_str_contains_p(rs, "pub fn take_uniq<A>(x: A) -> A"))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(xar_str_contains_p(ts, "export function takeUniq<A>(x: A): A"))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xar_str_contains_p(js, "@template A @param {A} x @unique x: !a, -> !a @returns {A}"))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xar_str_contains_p(py, "def take_uniq[A](x: A) -> A:"))
                                                                                                                else None
                                                                                                            ))
                                                                                                )((
                                                                                                        (
                                                                                                            (
                                                                                                                xar_has_all(
                                                                                                                    go_out,
                                                                                                                    "type ColAlias[AB any, AB2 any] = struct{ Head AB; Tail AB2 }",
                                                                                                                    "func collide[AB any, AB2 any](x AB, y AB2) struct{ Head AB; Tail AB2 }"
                                                                                                                )
                                                                                                                if al_truthy(xar_has_all(
                                                                                                                    rs,
                                                                                                                    "pub type ColAlias<AB, AB2> = (AB, AB2);",
                                                                                                                    "pub fn collide<AB, AB2>(x: AB, y: AB2) -> (AB, AB2)"
                                                                                                                ))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xar_has_all(
                                                                                                                ts,
                                                                                                                "export type ColAlias<AB, AB2> = [AB, AB2];",
                                                                                                                "export function collide<AB, AB2>(x: AB, y: AB2): [AB, AB2]"
                                                                                                            ))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xar_has_all(
                                                                                                            py,
                                                                                                            "AB = TypeVar(\"AB\")",
                                                                                                            "AB2 = TypeVar(\"AB2\")",
                                                                                                            "class ColBox(Generic[AB, AB2]):",
                                                                                                            "type ColAlias[AB, AB2] = tuple[AB, AB2]",
                                                                                                            "def collide[AB, AB2](x: AB, y: AB2) -> tuple[AB, AB2]:"
                                                                                                        ))
                                                                                                        else None
                                                                                                    )))[-1]
                                                                                        )(nth(2, pyc_res))
                                                                                )(al_bool(al_num_eq(head(pyc_res), 0)))
                                                                        )((
                                                                                (xar_skip("python3", "wave2-edge python compile", (td + "/x")), [0, "", ""])[-1]
                                                                                if al_equal(pyb, "")
                                                                                else sys_exec([pyb, "-c", "import sys; compile(open(sys.argv[1]).read(), sys.argv[1], 'exec')", pyp], "")
                                                                            ))
                                                                )(xar_which_cached("python3", td))
                                                        )(*(xar_validate_erl(ep, td)))
                                                )(*(xar_validate_go(gp)))
                                        )(*(xar_validate_js(jsp))))[-1]
                                )(xar_path_join(td, "alien_mod.erl"))
                        )(xar_path_join(td, "w2_edge.go"))
                )(xar_path_join(td, "w2_edge.js"))
        )(xar_path_join(td, "w2_edge.py")))

# Wave 2 typing parity: explicit fn type params, type aliases (concrete/generic/module-scoped/phantom),
# and checked `(fn () R)` / `(fn (A B) R)` across all 7 targets with live python3, node, gofmt, and erlc.
# !caps: (!io !fs !exec)
def xar_st_wave2_typing(td):
    src = (";; Integer score alias.\n" + "(type Score i64)\n" + ";; String-to-i64 environment map.\n" + "(type Env (map str i64))\n" + "(type (Table v) (map str v))\n" + "(type Thunk (fn () i64))\n" + "(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n" + "(type (Phantom v) i64)\n" + ";; Swap the two elements of a pair.\n" + "(def (swap a b) ((p (pair a b))) -> (pair b a)\n" + "  (cons (cdr p) (car p)))\n" + "(def- (id t) ((x t)) -> t\n" + "  (let (((y t) x)) y))\n" + "(defun (apply-fn a b) ((f (fn (a) b)) (x a)) -> b\n" + "  (f x))\n" + "(defun-local (const-fn a b) ((x a) (y b)) -> a\n" + "  x)\n" + "(def run-thunk ((f (fn () i64))) -> Score\n" + "  (f))\n" + "(def combine2 ((f (fn (i64 str) bool)) (n i64) (s str)) -> bool\n" + "  (f n s))\n" + "(def (map-head a b) ((xs (list a)) (f (fn (a) b))) -> (list b)\n" + "  (list (f (car xs))))\n" + "(def lookup-score ((e Env) (k str)) -> Score\n" + "  (map-get-or e k 0))\n" + "(def pvec-erl-ops ((p (pvec i64))) -> i64\n" + "  (if (pvecp p) (+ (pvec-len p) (pvec-ref p 0)) 0))\n" + "(module PolyMod\n" + "  (export mswap mid BoxTable)\n" + "  (type (BoxTable v) (map str v))\n" + "  ;; Module-scoped generic swap.\n" + "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n" + "    (cons (cdr p) (car p)))\n" + "  (def (mid a) ((x a)) -> a x))\n" + "(def use-mod ()\n" + "  (list (apply-fn (lambda (n) (+ n 1)) 41)\n" + "        (const-fn 7 \"ok\")\n" + "        (run-thunk (lambda () 99))\n" + "        (id 5)\n" + "        (PolyMod/mid 20)))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("wave2-typing-all-langs", None, tail(pres))
    else:
        forms = tail(pres)
        return xar_st_m_render_src(src, forms, py("py")(
            js("js"),
            ts("ts"),
            rs("rust"),
            go_out(_go),
            erl_out("erl"),
            cmp_src(_cmp_src),
            cmp_ast(_cmp)
        ), xar_with_py_js_check(
            td,
            "w2ty",
            py,
            js,
            py_syn_ok,
            py_syn_err,
            js_syn_ok,
            js_syn_err,
            xar_st_m_with_val(td, (go_fmt_ok(go_fmt_err, "w2_typing.go", go_out, "go"))(erlc_ok(erlc_err, "alien_mod.erl", erl_out, "erl")), (
                lambda pyb:
                    (
                        lambda nodeb:
                            (
                                lambda py_want:
                                    (
                                        lambda js_want:
                                            (
                                                lambda pr:
                                                    (
                                                        lambda jr:
                                                            (
                                                                lambda py_run:
                                                                    (
                                                                        lambda js_run:
                                                                            (
                                                                                lambda py_chk:
                                                                                    (
                                                                                        lambda js_chk:
                                                                                            (
                                                                                                lambda ts_chk:
                                                                                                    (
                                                                                                        lambda rs_chk:
                                                                                                            (
                                                                                                                lambda go_chk:
                                                                                                                    (
                                                                                                                        lambda erl_chk:
                                                                                                                            (
                                                                                                                                lambda cmp_src_ok:
                                                                                                                                    (
                                                                                                                                        lambda cmp_ast_ok:
                                                                                                                                            (
                                                                                                                                                lambda ok:
                                                                                                                                                    (
                                                                                                                                                        lambda edge_ok, edge_err:
                                                                                                                                                            (
                                                                                                                                                                lambda all_ok:
                                                                                                                                                                    xar_st_report("wave2-typing-all-langs", all_ok, (
                                                                                                                                                                        "fn type params, type aliases (concrete/generic/module/phantom/nested/edge), (fn () R)/(fn (A B) R) across py/js/ts/rust/go/erl/compact + python3/node/gofmt/erlc ok"
                                                                                                                                                                        if al_truthy(all_ok)
                                                                                                                                                                        else (xar_st_m_okstrs("py_syn"(py_syn_ok, py_syn_err), "js_syn"(js_syn_ok, js_syn_err), "gofmt"(go_fmt_ok, go_fmt_err), "erlc"(erlc_ok, erlc_err)) + " py_run=" + ("t" if al_truthy(py_run) else ("nil:" + xar_trim(head(tail(pr))) + "|" + xar_trim(nth(2, pr)))) + " js_run=" + ("t" if al_truthy(js_run) else ("nil:" + xar_trim(head(tail(jr))) + "|" + xar_trim(nth(2, jr)))) + xar_st_m_flags("py"(py_chk), "js"(js_chk), "ts"(ts_chk), "rs"(rs_chk), "go"(go_chk), "erl"(erl_chk), "cmp_src"(cmp_src_ok), "cmp_ast"(cmp_ast_ok)) + " " + edge_err)
                                                                                                                                                                    ))
                                                                                                                                                            )((edge_ok if al_truthy(ok) else None))
                                                                                                                                                    )(*(xar_st_wave2_edge_checks(td)))
                                                                                                                                            )((
                                                                                                                                                    (
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            (
                                                                                                                                                                                (
                                                                                                                                                                                    (
                                                                                                                                                                                        (
                                                                                                                                                                                            ((cmp_ast_ok if al_truthy(cmp_src_ok) else None) if al_truthy(erl_chk) else None)
                                                                                                                                                                                            if al_truthy(go_chk)
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(rs_chk)
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if al_truthy(ts_chk)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(js_chk)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(py_chk)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(js_run)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(py_run)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(erlc_ok)
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(go_fmt_ok)
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(js_syn_ok)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(py_syn_ok)
                                                                                                                                                    else None
                                                                                                                                                ))
                                                                                                                                    )((
                                                                                                                                            xar_st_m_chk(cmp_ast, _has(
                                                                                                                                                "(type score i64)",
                                                                                                                                                "(type env (map str i64))",
                                                                                                                                                "(type (table v) (map str v))",
                                                                                                                                                "(type thunk (fn () i64))",
                                                                                                                                                "(def (swap a b)",
                                                                                                                                                "(def- (id t)",
                                                                                                                                                "(def (apply-fn a b)",
                                                                                                                                                "(def- (const-fn a b)"
                                                                                                                                            ), _no("(fn nil ", "(defun ", "(defun-local "))
                                                                                                                                            if (not (head(xar_parse_lisp(cmp_ast)) is None))
                                                                                                                                            else None
                                                                                                                                        ))
                                                                                                                            )((
                                                                                                                                    xar_st_m_chk(cmp_src, _has(
                                                                                                                                        "(type Score i64)",
                                                                                                                                        "(type Env (map str i64))",
                                                                                                                                        "(type (Table v) (map str v))",
                                                                                                                                        "(type Thunk (fn () i64))",
                                                                                                                                        "(def (swap a b) ((p (pair a b))) -> (pair b a)",
                                                                                                                                        "(def- (id t) ((x t)) -> t",
                                                                                                                                        "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b",
                                                                                                                                        "(def- (const-fn a b) ((x a) (y b)) -> a"
                                                                                                                                    ), _no("(defun ", "(defun-local "))
                                                                                                                                    if (not (head(xar_parse_lisp(cmp_src)) is None))
                                                                                                                                    else None
                                                                                                                                ))
                                                                                                                    )(xar_has_all(
                                                                                                                            erl_out,
                                                                                                                            "-export_type([score/0, env/0, table/1, thunk/0, mapper/2, phantom/1, polymod__boxtable/1]).",
                                                                                                                            "-type score() :: integer().",
                                                                                                                            "-type env() :: #{string() => integer()}.",
                                                                                                                            "-type table(V) :: #{string() => V}.",
                                                                                                                            "-type thunk() :: fun(() -> integer()).",
                                                                                                                            "-type mapper(A, B) :: fun((list(A), fun((A) -> B)) -> list(B)).",
                                                                                                                            "-type phantom(_V) :: integer().",
                                                                                                                            "-type polymod__boxtable(V) :: #{string() => V}.",
                                                                                                                            "-spec swap({A, B}) -> {B, A}.",
                                                                                                                            "-spec id(T) -> T.",
                                                                                                                            "-spec run_thunk(fun(() -> integer())) -> score().",
                                                                                                                            "-spec combine2(fun((integer(), string()) -> boolean()), integer(), string()) -> boolean().",
                                                                                                                            "polymod__mswap/1",
                                                                                                                            "-spec polymod__mswap({A, B}) -> {B, A}.",
                                                                                                                            "al_vecp(P)",
                                                                                                                            "al_len(P)",
                                                                                                                            "al_at(P, 0)"
                                                                                                                        ))
                                                                                                            )(xar_has_all(
                                                                                                                    go_out,
                                                                                                                    "type Score = int64",
                                                                                                                    "type Env = map[string]int64",
                                                                                                                    "type Table[V any] = map[string]V",
                                                                                                                    "type Thunk = func() int64",
                                                                                                                    "type Mapper[A any, B any] = func([]A, func(A) B) []B",
                                                                                                                    "func swap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }",
                                                                                                                    "func id[T any](x T) T",
                                                                                                                    "func runThunk(f func() int64) Score",
                                                                                                                    "func combine2(f func(int64, string) bool, n int64, s string) bool",
                                                                                                                    "type Polymod__BoxTable[V any] = map[string]V",
                                                                                                                    "func polymod__mswap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }"
                                                                                                                ))
                                                                                                    )(xar_has_all(
                                                                                                            rs,
                                                                                                            "pub type Score = i64;",
                                                                                                            "pub type Env = HashMap<String, i64>;",
                                                                                                            "pub type Table<V> = HashMap<String, V>;",
                                                                                                            "pub type Thunk = Box<dyn Fn() -> i64>;",
                                                                                                            "pub type Mapper<A, B> = Box<dyn Fn(Vec<A>, Box<dyn Fn(A) -> B>) -> Vec<B>>;",
                                                                                                            "pub fn swap<A, B>(p: (A, B)) -> (B, A)",
                                                                                                            "fn id<T>(x: T) -> T",
                                                                                                            "let y: T = x;",
                                                                                                            "pub fn run_thunk(f: impl Fn() -> i64) -> Score",
                                                                                                            "pub fn combine2(f: impl Fn(i64, String) -> bool, n: i64, s: String) -> bool",
                                                                                                            "pub mod polymod",
                                                                                                            "pub type BoxTable<V> = HashMap<String, V>;",
                                                                                                            "pub fn mswap<A, B>(p: (A, B)) -> (B, A)"
                                                                                                        ))
                                                                                            )(xar_has_all(
                                                                                                    ts,
                                                                                                    "export type Score = bigint;",
                                                                                                    "export type Env = ReadonlyMap<string, bigint>;",
                                                                                                    "export type Table<V> = ReadonlyMap<string, V>;",
                                                                                                    "export type Thunk = (() => bigint);",
                                                                                                    "export type Mapper<A, B> = ((a0: readonly A[], a1: ((a0: A) => B)) => readonly B[]);",
                                                                                                    "export function swap<A, B>(p: [A, B]): [B, A]",
                                                                                                    "function id<T>(x: T): T",
                                                                                                    "const y: T = x;",
                                                                                                    "export function runThunk(f: (() => bigint)): Score",
                                                                                                    "export function combine2(f: ((a0: bigint, a1: string) => boolean), n: bigint, s: string): boolean",
                                                                                                    "export namespace polymod",
                                                                                                    "export type BoxTable<V> = ReadonlyMap<string, V>;",
                                                                                                    "export function mswap<A, B>(p: [A, B]): [B, A]"
                                                                                                ))
                                                                                    )(xar_has_all(
                                                                                            js,
                                                                                            "/** @typedef {bigint} Score */",
                                                                                            "/** @typedef {ReadonlyMap<string, bigint>} Env */",
                                                                                            "/** @template V @typedef {ReadonlyMap<string, V>} Table */",
                                                                                            "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction swap(p)",
                                                                                            "/** @template T @param {T} x @returns {T} */\nfunction id(x)",
                                                                                            "/** @template V @typedef {ReadonlyMap<string, V>} Polymod__BoxTable */",
                                                                                            "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction polymod__mswap(p)"
                                                                                        ))
                                                                            )(xar_has_all(
                                                                                    py,
                                                                                    "# Integer score alias.\ntype Score = int",
                                                                                    "# String-to-i64 environment map.\ntype Env = dict[str, int]",
                                                                                    "type Table[V] = dict[str, V]",
                                                                                    "type Thunk = Callable[[], int]",
                                                                                    "type Mapper[A, B] = Callable[[list[A], Callable[[A], B]], list[B]]",
                                                                                    "# Swap the two elements of a pair.\ndef swap[A, B](p: tuple[A, B]) -> tuple[B, A]:",
                                                                                    "def id[T](x: T) -> T:",
                                                                                    "y: T = x",
                                                                                    "def apply_fn[A, B](f: Callable[[A], B], x: A) -> B:",
                                                                                    "def run_thunk(f: Callable[[], int]) -> Score:",
                                                                                    "def combine2(f: Callable[[int, str], bool], n: int, s: str) -> bool:",
                                                                                    "type Polymod__BoxTable[V] = dict[str, V]",
                                                                                    "def polymod__mswap[A, B](p: tuple[A, B]) -> tuple[B, A]:",
                                                                                    "polymod__mid("
                                                                                ))
                                                                    )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want)))
                                                            )((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want)))
                                                    )((
                                                            (xar_skip("node", "wave2-typing node", (td + "/x")), [0, js_want, ""])[-1]
                                                            if al_equal(nodeb, "")
                                                            else sys_exec([nodeb, "-"], (js + "\nconsole.log(useMod().map(String).join(','));\n"))
                                                        ))
                                            )((
                                                    (xar_skip("python3", "wave2-typing python", (td + "/x")), [0, py_want, ""])[-1]
                                                    if al_equal(pyb, "")
                                                    else sys_exec([pyb, "-"], (py + "\nprint(use_mod())\n"))
                                                ))
                                    )("42,7,99,5,20")
                            )("[42, 7, 99, 5, 20]")
                    )(xar_which_cached("node", td))
            )(xar_which_cached("python3", td)))
        ))

# Sol-1 + Rev-H1: CLI compact stdout must preserve EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair.
# !caps: (!io !fs !exec !try)
def xar_st_sol_1_shebang_eof(td):
    self_r = xa_try((lambda : sys_readlink("/proc/self/exe")))
    self_exe = (
        al_at(self_r, 1)
        if (al_eq(al_at(self_r, 0), sym("ok")) and
            stringp(al_at(self_r, 1)) and
            (al_len(al_at(self_r, 1)) > 0))
        else head(sys_argv())
    )
    f_sb = xar_path_join(td, "shebang.aln")
    f_out = xar_path_join(td, "out.bin")
    f_cmp = xar_path_join(td, "cmp.bin")
    u_dir = xar_path_join(td, "u")
    _w = write_file(f_sb, "#!")
    _mu = sys_mkdir(u_dir)
    r_pipe = sys_exec([self_exe, "--lang", "compact", "--file", f_sb], "")
    r_file = sys_exec(
        ["/bin/sh", "-c", "\"$1\" --lang compact --file \"$2\" > \"$3\"", "_", self_exe, f_sb, f_out],
        ""
    )
    file_bytes = (read_file(f_out) if al_num_eq(head(r_file), 0) else "")
    r_cmp = sys_exec(
        [
            "/bin/sh",
            "-c",
            "(\"$1\" --lang compact --file \"$2\"; printf 'AFTER\\n') > \"$3\"",
            "_",
            self_exe,
            f_sb,
            f_cmp
        ],
        ""
    )
    cmp_bytes = (read_file(f_cmp) if al_num_eq(head(r_cmp), 0) else "")
    r_unlk = sys_exec(
        [
            "/bin/sh",
            "-c",
            "exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" --lang compact --file \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
            "_",
            self_exe,
            f_sb,
            u_dir
        ],
        ""
    )
    u_entries = sys_readdir(u_dir)
    r_sock = sys_exec(
        [
            "/bin/sh",
            "-c",
            "if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],\"--lang\",\"compact\",\"--file\",sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
            "_",
            self_exe,
            f_sb
        ],
        ""
    )
    ok = (
        al_bool(al_num_eq(head(r_pipe), 0)) and
        (
            al_equal(head(tail(r_pipe)), "#!") and
            (
                al_bool(al_num_eq(head(r_file), 0)) and
                (
                    al_equal(file_bytes, "#!") and
                    (
                        al_bool(al_num_eq(head(r_cmp), 0)) and
                        (
                            al_equal(cmp_bytes, "#!AFTER\n") and
                            (
                                al_bool(al_num_eq(head(r_unlk), 0)) and
                                (
                                    al_equal(head(tail(r_unlk)), "#!") and
                                    (al_bool((u_entries is None)) and al_bool(al_num_eq(head(r_sock), 0)))
                                )
                            )
                        )
                    )
                )
            )
        )
    )
    return xar_st_report("sol-1-shebang-eof-stdout", ok, (
        "compact CLI stdout preserves exact EOF-only #! bytes (23 21) on pipe, file, compound redirect, unlinked fd, and socketpair"
        if al_truthy(ok)
        else ("pipe=" + format_sexp(head(tail(r_pipe))) + " file=" + format_sexp(file_bytes) + " cmp=" + format_sexp(cmp_bytes) + " unlk=" + format_sexp(head(tail(r_unlk))) + " u-ent=" + format_sexp(u_entries) + " sock-rc=" + str(head(r_sock)))
    ))

# Regression check for N-23 (`defmacro` in Py/JS/TS/Rust), N-24 (TS hoisted ES `import` outside
# `export namespace` with docblock preservation & dedup), and N-25 (Rust typed `let`/`let*` of `fn`).
# !caps: (!io !fs !exec !try)
def xar_st_neon_n23_n24_n25(td):
    src_mac = (";; Top-level addition macro.\n" + "(defmacro add-mac (a b) `(+ ,a ,b))\n" + ";; Module with macros.\n" + "(module m_mac\n" + "  (import result)\n" + "  (export try-it when-mac)\n" + "  ;; Captures thunk error.\n" + "  (defmacro try-it (thunk) `(from-try (xa-try ,thunk)))\n" + "  ;; Conditional sequence macro.\n" + "  (defmacro when-mac (c &rest body)\n" + "    (cond\n" + "      ((null body) `(if ,c nil nil))\n" + "      (t `(if ,c (progn ,@body) nil)))))\n")
    src_mac_rs = (";; Typed top-level macro.\n" + "(defmacro id-num ((x i64)) -> i64 x)\n" + "(module m_typed\n" + "  ;; Typed module macro.\n" + "  (defmacro inc-num ((x i64)) -> i64 (+ x 1)))\n")
    src_ts = (";; First module doc.\n" + "(module mod_a\n" + "  (import result)\n" + "  (import exp.str :as s)\n" + "  (import exp.path :only (join))\n" + "  ;; Child doc after imports.\n" + "  (def fa ((x str)) -> str (join (s/trim x) \"a\")))\n" + ";; Second module doc.\n" + "(module mod_b\n" + "  (import exp.str :as s)\n" + "  (module inner_b\n" + "    (import exp.json :as j)\n" + "    (def fb ((x str)) -> str (j/encode (s/trim x)))))\n")
    src_rs_let = ("(def fa ((g (fn (i64) i64))) -> (fn (i64) i64)\n" + "  (let (((h (fn (i64) i64)) g)) h))\n" + "(def fb ((g (fn (i64) i64))) -> (fn (i64) i64)\n" + "  (let* (((h (fn (i64) i64)) g) ((k (fn (i64) i64)) h)) k))\n" + "(def fc () -> i64\n" + "  (let (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) (funcall h 41)))\n" + "(def fc-ret () -> (fn (i64) i64)\n" + "  (let* (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) h))\n" + "(def fc-cap ((a i64)) -> i64\n" + "  (par-let (((h (fn (i64) i64)) (lambda (x) (+ x a)))) (funcall h 41)))\n" + "(type F1 (fn (i64) i64))\n" + "(def fc-ho ((cb F1)) -> i64\n" + "  (let (((h (fn ((fn (i64) i64) i64) i64)) (lambda (g x) (funcall g x))))\n" + "    (funcall h cb 41)))\n" + "(def fd1 ((xs (vec (fn (i64) i64)))) -> (vec (fn (i64) i64))\n" + "  (let (((ys (vec (fn (i64) i64))) xs)) ys))\n" + "(def fd2 ((xs (list (fn (i64) i64)))) -> (list (fn (i64) i64))\n" + "  (let* (((ys (list (fn (i64) i64))) xs)) ys))\n" + "(def fd3 ((p (pair (fn (i64) i64) i64))) -> (pair (fn (i64) i64) i64)\n" + "  (let* (((q (pair (fn (i64) i64) i64)) p)) q))\n")
    p_mac = xar_parse_lisp(src_mac)
    p_mrs = xar_parse_lisp(src_mac_rs)
    p_ts = xar_parse_lisp(src_ts)
    p_let = xar_parse_lisp(src_rs_let)
    if ((head(p_mac) is None) or
        (head(p_mrs) is None) or
        (head(p_ts) is None) or
        (head(p_let) is None)):
        return xar_st_report("neon-n23-n24-n25", None, "parse failure in regression test sources")
    else:
        return xar_st_m_render_src(src_mac, tail(p_mac), m_py("py")(m_js("js"), m_ts("ts"), m_rs("rust")), (
            lambda mrs_out:
                (
                    lambda ts_out:
                        (
                            lambda let_rs:
                                xar_with_py_js_check(
                                    td,
                                    "n23m",
                                    m_py,
                                    m_js,
                                    py_ok,
                                    py_err,
                                    js_ok,
                                    js_err,
                                    xar_st_m_with_val(td, (mts_ok(mts_err, "n23_mac.ts", m_ts, "ts"))(
                                        ts_ok(ts_err, "n24_hoist.ts", ts_out, "ts"),
                                        mrs_ok(mrs_err, "n23_typed_mac.rs", mrs_out, "rust"),
                                        lrs_ok(lrs_err, "n25_let_fn.rs", let_rs, "rust")
                                    ), (
                                        lambda n23_chk:
                                            (
                                                lambda imp_s_pos:
                                                    (
                                                        lambda imp_s_dup:
                                                            (
                                                                lambda ns_a_pos:
                                                                    (
                                                                        lambda imp_j_pos:
                                                                            (
                                                                                lambda ns_b_pos:
                                                                                    (
                                                                                        lambda n24_chk:
                                                                                            (
                                                                                                lambda n25_chk:
                                                                                                    (
                                                                                                        lambda ok:
                                                                                                            xar_st_report("neon-n23-n24-n25", ok, (
                                                                                                                "N-23 defmacro (Py/JS/TS/Rust), N-24 TS hoisted imports + dedup + docs, N-25 Rust let/let* fn bindings"
                                                                                                                if al_truthy(ok)
                                                                                                                else (xar_st_m_okstrs("py"(py_ok, py_err), "js"(js_ok, js_err), "mts"(mts_ok, mts_err), "ts"(ts_ok, ts_err), "mrs"(mrs_ok, mrs_err), "lrs"(lrs_ok, lrs_err)) + xar_st_m_flags("n23"(n23_chk), "n24"(n24_chk), "n25"(n25_chk)) + " errs=" + py_err + "|" + js_err + "|" + mts_err + "|" + ts_err + "|" + mrs_err + "|" + lrs_err)
                                                                                                            ))
                                                                                                    )((
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                ((n25_chk if al_truthy(n24_chk) else None) if al_truthy(n23_chk) else None)
                                                                                                                                if al_truthy(lrs_ok)
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(mrs_ok)
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(ts_ok)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(mts_ok)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(js_ok)
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(py_ok)
                                                                                                            else None
                                                                                                        ))
                                                                                            )(xar_st_m_chk(let_rs, _has(
                                                                                                    "let h = g;",
                                                                                                    "let k = h;",
                                                                                                    "let h = (|x: i64| -> i64 {",
                                                                                                    "let ys: Vec<Box<dyn Fn(i64) -> i64>> = xs;",
                                                                                                    "let q: (Box<dyn Fn(i64) -> i64>, i64) = p;"
                                                                                                ), _no("let h: impl Fn", "let k: impl Fn")))
                                                                                    )((
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    xar_st_m_chk(ts_out, _has(
                                                                                                                        "import * as result from \"./result\";",
                                                                                                                        "import { join } from \"./exp/path\";",
                                                                                                                        "  /** Child doc after imports. */\n  export function fa("
                                                                                                                    ), _no("  import "))
                                                                                                                    if (imp_j_pos < ns_b_pos)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if (ns_b_pos >= 0)
                                                                                                                else None
                                                                                                            )
                                                                                                            if (imp_j_pos >= 0)
                                                                                                            else None
                                                                                                        )
                                                                                                        if (imp_s_pos < ns_a_pos)
                                                                                                        else None
                                                                                                    )
                                                                                                    if (ns_a_pos >= 0)
                                                                                                    else None
                                                                                                )
                                                                                                if (imp_s_dup < 0)
                                                                                                else None
                                                                                            )
                                                                                            if (imp_s_pos >= 0)
                                                                                            else None
                                                                                        ))
                                                                            )(string_find(ts_out, "/** Second module doc. */\nexport namespace mod_b", 0))
                                                                    )(string_find(ts_out, "import * as j from \"./exp/json\";", 0))
                                                            )(string_find(ts_out, "/** First module doc. */\nexport namespace mod_a", 0))
                                                    )((
                                                            -1
                                                            if (imp_s_pos < 0)
                                                            else string_find(ts_out, "import * as s from \"./exp/str\";", al_wrap((imp_s_pos + 1)))
                                                        ))
                                            )(string_find(ts_out, "import * as s from \"./exp/str\";", 0))
                                    )((
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    xar_has_all(
                                                                        m_rs,
                                                                        "/// Top-level addition macro.\n// macro\npub fn add_mac(a: Val, b: Val) -> Val",
                                                                        "    /// Captures thunk error.\n    // macro\n    pub fn try_it(thunk: Val) -> Val",
                                                                        "    // macro\n    pub fn when_mac(c: Val, body: Val) -> Val"
                                                                    )
                                                                    if al_truthy(xar_has_all(
                                                                        m_ts,
                                                                        "import * as result from \"./result\";",
                                                                        "// macro\nexport function addMac(a: unknown, b: unknown): unknown",
                                                                        "  // macro\n  export function whenMac(c: unknown, ...body: readonly unknown[]): unknown"
                                                                    ))
                                                                    else None
                                                                )
                                                                if al_truthy(xar_has_all(
                                                                    m_js,
                                                                    "/** Top-level addition macro. */\n// macro\nfunction addMac(a, b)",
                                                                    "// macro\nfunction m_mac__whenMac(c, ...body)"
                                                                ))
                                                                else None
                                                            )
                                                            if al_truthy(xar_has_all(
                                                                m_py,
                                                                "# Top-level addition macro.\n# macro\ndef add_mac(a, b):",
                                                                "# macro\ndef m_mac__try_it(thunk):",
                                                                "# macro\ndef m_mac__when_mac(c, *body):"
                                                            ))
                                                            else None
                                                        )
                                                        if (not al_truthy(xar_str_contains_p(m_rs, "defmacro(")))
                                                        else None
                                                    )
                                                    if (not al_truthy(xar_str_contains_p(m_ts, "defmacro(")))
                                                    else None
                                                )
                                                if (not al_truthy(xar_str_contains_p(m_js, "defmacro(")))
                                                else None
                                            )
                                            if (not al_truthy(xar_str_contains_p(m_py, "defmacro(")))
                                            else None
                                        )))
                                )
                        )(xar_st_m_rs(src_rs_let, tail(p_let), "rust", None))
                )(xar_st_m_rs(src_ts, tail(p_ts), "ts", None))
        )(xar_st_m_rs(src_mac_rs, tail(p_mrs), "rust", None)))

# Wave-T7 typing & effect parity: `(values ...)`, typed `bind`/`mv-let`, `(? T)` + narrowing,
# typed `lambda`, effect-polymorphic `(def (f a b !e) ... !e)`, 3-arg `(fn ... eff)`, `(future T)`/bare `future`,
# and `(tuple ...)` across all 7 targets with live python3, node, TS, gofmt, and erlc checks.
# !caps: (!io !fs !exec)
def xar_st_t7_types_all_langs(td):
    src = ("(data (Option a) None (Some (val a)))\n" + "(type MaybeInt (? i64))\n" + "(type MaybeFn (? (fn (i64) i64)))\n" + "(type Triple (tuple i64 str bool))\n" + "(type Single (tuple i64))\n" + "(type IntFut (future i64))\n" + "(type AnyFut future)\n" + "(type PureThunk (fn () i64 ()))\n" + "(type IoCb (fn (i64) str !io))\n" + "(type RetOne (values i64))\n" + "(type RetTwo (values i64 str))\n" + "(type (EffAlias a !e) (fn (a) a !e))\n" + "(type LongFnEmptyEff (fn (VeryLongTypeNameOne VeryLongTypeNameTwo VeryLongTypeNameThree) VeryLongReturnTypeName ()))\n" + "(def !reset ((b i64)) -> i64 (+ b 1))\n" + "(def keep-bang-call ((!buf i64)) -> i64\n" + "  (!reset !buf)\n" + "  !buf)\n" + "(def single-val ((n i64)) -> (values i64)\n" + "  (values n))\n" + "(def empty-vals () -> (values)\n" + "  (values))\n" + "(def use-single-bind ((n i64)) -> i64\n" + "  (+ 1 (bind ((a i64)) (single-val n) a)))\n" + "(def maybe-inc ((x (? i64)) (xs (list (? i64)))) -> (? i64)\n" + "  (if (null x) nil (+ x 1)))\n" + "(def pair-vals ((n i64)) -> (values i64 str)\n" + "  (values (+ n 1) \"ok\"))\n" + "(def use-typed-bind ((n i64)) -> i64\n" + "  (bind ((a i64) (b str)) (pair-vals n)\n" + "    (mv-let ((c i64) d) (values a (len b))\n" + "      (+ c d))))\n" + "(def use-typed-lambda ((n i64)) -> i64\n" + "  (let ((add (lambda ((x i64) y) -> i64 (+ x y)))\n" + "        (inc (lambda ((z i64)) (+ z 1))))\n" + "    (funcall add (funcall inc n) 10)))\n" + "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n" + "  (match o\n" + "    (None None)\n" + "    ((Some v) (Some (funcall f v)))))\n" + "(def (with-io-eff a !e) ((f (fn (a) a (!io !e))) (x a)) -> a (!io !e)\n" + "  (funcall f x))\n" + "(def run-pure-cb ((f (fn () i64 ()))) -> i64 (!pure)\n" + "  (funcall f))\n" + "(def mk-triple () -> (tuple i64 str bool)\n" + "  #(1 \"hi\" t))\n" + "(def mk-single ((n i64)) -> (tuple i64)\n" + "  #(n))\n" + "(def fut-pass ((ft (future i64)) (raw future)) -> (future i64)\n" + "  (if (null raw) ft ft))\n" + "(def t7-demo () -> i64\n" + "  (let* ((a (use-typed-bind 10))\n" + "         (b (use-typed-lambda 5))\n" + "         (c (maybe-inc 3 nil))\n" + "         (d (run-pure-cb (lambda () -> i64 7)))\n" + "         (e (use-single-bind 2))\n" + "         (f (keep-bang-call 4)))\n" + "    (+ (+ (+ a b) (+ c d)) (+ e f))))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("t7-types-all-langs", None, tail(pres))
    else:
        forms = tail(pres)
        return xar_st_m_render_src(src, forms, py("py")(
            js("js"),
            ts("ts"),
            rs("rust"),
            go_out(_go),
            erl_out("erl"),
            cmp_src(_cmp_src),
            cmp_ast(_cmp)
        ), xar_with_py_js_check(
            td,
            "t7ty",
            py,
            js,
            py_syn_ok,
            py_syn_err,
            js_syn_ok,
            js_syn_err,
            xar_st_m_with_val(td, (ts_ok(ts_err, "t7_typing.ts", ts, "ts"))(
                go_ok(go_err, "t7_typing.go", go_out, "go"),
                erl_ok(erl_err, "alien_mod.erl", erl_out, "erl")
            ), (
                lambda pyb:
                    (
                        lambda nodeb:
                            (
                                lambda py_want:
                                    (
                                        lambda js_want:
                                            (
                                                lambda pr:
                                                    (
                                                        lambda jr:
                                                            (
                                                                lambda py_any_src:
                                                                    (
                                                                        lambda py_any_p:
                                                                            (
                                                                                lambda py_any_ok:
                                                                                    (
                                                                                        lambda py_run:
                                                                                            (
                                                                                                lambda js_run:
                                                                                                    (
                                                                                                        lambda py_chk:
                                                                                                            (
                                                                                                                lambda js_chk:
                                                                                                                    (
                                                                                                                        lambda ts_chk:
                                                                                                                            (
                                                                                                                                lambda rs_chk:
                                                                                                                                    (
                                                                                                                                        lambda go_chk:
                                                                                                                                            (
                                                                                                                                                lambda erl_chk:
                                                                                                                                                    (
                                                                                                                                                        lambda cmp_ok:
                                                                                                                                                            (
                                                                                                                                                                lambda ok:
                                                                                                                                                                    xar_st_report("t7-types-all-langs", ok, (
                                                                                                                                                                        "all 7 targets + py/js run=47 + TS/gofmt/erlc + compact ok"
                                                                                                                                                                        if al_truthy(ok)
                                                                                                                                                                        else (xar_st_m_okstrs("py-syn"(py_syn_ok, py_syn_err), "js-syn"(js_syn_ok, js_syn_err), "ts"(ts_ok, ts_err), "go"(go_ok, go_err), "erl"(erl_ok, erl_err)) + " py-run=" + ("t" if al_truthy(py_run) else ("nil(" + head(tail(pr)) + "|" + nth(2, pr) + ")")) + " js-run=" + ("t" if al_truthy(js_run) else ("nil(" + head(tail(jr)) + "|" + nth(2, jr) + ")")) + xar_st_m_flags("py"(py_chk), "js"(js_chk), "ts-c"(ts_chk), "rs"(rs_chk), "go-c"(go_chk), "erl-c"(erl_chk), "cmp"(cmp_ok)))
                                                                                                                                                                    ))
                                                                                                                                                            )((
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            (
                                                                                                                                                                                (
                                                                                                                                                                                    (
                                                                                                                                                                                        (
                                                                                                                                                                                            (
                                                                                                                                                                                                (
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (
                                                                                                                                                                                                            ((cmp_ok if al_truthy(erl_chk) else None) if al_truthy(go_chk) else None)
                                                                                                                                                                                                            if al_truthy(rs_chk)
                                                                                                                                                                                                            else None
                                                                                                                                                                                                        )
                                                                                                                                                                                                        if al_truthy(ts_chk)
                                                                                                                                                                                                        else None
                                                                                                                                                                                                    )
                                                                                                                                                                                                    if al_truthy(js_chk)
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(py_chk)
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(js_run)
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(py_run)
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if al_truthy(erl_ok)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(go_ok)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(ts_ok)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(js_syn_ok)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(py_syn_ok)
                                                                                                                                                                    else None
                                                                                                                                                                ))
                                                                                                                                                    )((
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        xar_has_all(
                                                                                                                                                                            cmp_ast,
                                                                                                                                                                            "(? i64)",
                                                                                                                                                                            "(tuple i64 str bool)",
                                                                                                                                                                            "(future i64)",
                                                                                                                                                                            "(fn () i64 ())",
                                                                                                                                                                            "(fn (a) b !e)",
                                                                                                                                                                            "(def (option-map a b !e)",
                                                                                                                                                                            "(lambda ((x i64) y) -> i64",
                                                                                                                                                                            "(bind ((a i64) (b str))"
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(xar_has_all(
                                                                                                                                                                            cmp_src,
                                                                                                                                                                            "(? i64)",
                                                                                                                                                                            "(tuple i64 str bool)",
                                                                                                                                                                            "(future i64)",
                                                                                                                                                                            "(fn () i64 ())",
                                                                                                                                                                            "(fn (a) b !e)",
                                                                                                                                                                            "(def (option-map a b !e)",
                                                                                                                                                                            "(lambda ((x i64) y) -> i64",
                                                                                                                                                                            "(bind ((a i64) (b str))"
                                                                                                                                                                        ))
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if (not al_truthy(xar_str_contains_p(cmp_ast, "verylongreturntypename\n      nil")))
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if (not (head(xar_parse_lisp(cmp_ast)) is None))
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if (not (head(xar_parse_lisp(cmp_src)) is None))
                                                                                                                                                            else None
                                                                                                                                                        ))
                                                                                                                                            )(xar_st_m_chk(erl_out, _has(
                                                                                                                                                    "-type effalias(A) :: fun((A) -> A).",
                                                                                                                                                    "-type maybeint() :: integer() | nil.",
                                                                                                                                                    "-type triple() :: {integer(), string(), boolean()}.",
                                                                                                                                                    "-type single() :: {integer()}.",
                                                                                                                                                    "-type intfut() :: any().",
                                                                                                                                                    "-type anyfut() :: any().",
                                                                                                                                                    "-type purethunk() :: fun(() -> integer()).",
                                                                                                                                                    "-type iocb() :: fun((integer()) -> string()).",
                                                                                                                                                    "-type retone() :: integer().",
                                                                                                                                                    "-type rettwo() :: {integer(), string()}.",
                                                                                                                                                    "% -spec maybe_inc(integer() | nil, list(integer() | nil)) -> integer() | nil.",
                                                                                                                                                    "% -spec pair_vals(integer()) -> {integer(), string()}.",
                                                                                                                                                    "{values, A, B} = pair_vals(N)",
                                                                                                                                                    "Add = fun(X, Y) -> (X + Y) end",
                                                                                                                                                    "% !caps: !e\n% -spec option_map(option(A), fun((A) -> B)) -> option(B).",
                                                                                                                                                    "% !caps: (!io !e)\n% -spec with_io_eff(fun((A) -> A), A) -> A."
                                                                                                                                                ), _no("effalias(A,")))
                                                                                                                                    )(xar_st_m_chk(go_out, _has(
                                                                                                                                            "type MaybeInt = *int64",
                                                                                                                                            "type Triple = []any",
                                                                                                                                            "type Single = []any",
                                                                                                                                            "type IntFut = any",
                                                                                                                                            "type AnyFut = any",
                                                                                                                                            "type PureThunk = func() int64",
                                                                                                                                            "type IoCb = func(int64) string",
                                                                                                                                            "type RetOne = int64",
                                                                                                                                            "func emptyVals() any {",
                                                                                                                                            "func maybeInc(x *int64, xs []*int64) *int64",
                                                                                                                                            "func pairVals(n int64) (int64, string)",
                                                                                                                                            "a, b := pairVals(n)",
                                                                                                                                            "c, d := a, alLen(b)",
                                                                                                                                            "add := func(x int64, y any) int64 {",
                                                                                                                                            "// !caps: !e\nfunc optionMap[A any, B any](o Option[A], f func(A) B) Option[B]",
                                                                                                                                            "// !caps: (!io !e)\nfunc withIoEff[A any](f func(A) A, x A) A"
                                                                                                                                        ), _no("optionMap[A any, B any,")))
                                                                                                                            )(xar_st_m_chk(rs, _has(
                                                                                                                                    "pub type MaybeInt = Option<i64>;",
                                                                                                                                    "pub type Triple = (i64, String, bool);",
                                                                                                                                    "pub type Single = (i64,);",
                                                                                                                                    "pub type IntFut = Future<i64>;",
                                                                                                                                    "pub type AnyFut = Future<Value>;",
                                                                                                                                    "pub type PureThunk = Box<dyn Fn() -> i64>;",
                                                                                                                                    "pub type IoCb = Box<dyn Fn(i64) -> String>;",
                                                                                                                                    "pub type RetOne = i64;",
                                                                                                                                    "pub type RetTwo = (i64, String);",
                                                                                                                                    "let (a, b): (i64, String) = pair_vals(n);",
                                                                                                                                    "let (c, d): (i64, _) = (a, b.len());",
                                                                                                                                    "let add = (|x: i64, y| -> i64 {",
                                                                                                                                    "let inc = (|z: i64| {",
                                                                                                                                    "// !caps: !e\npub fn option_map<A, B>(o: Option<A>, f: impl Fn(A) -> B) -> Option<B>",
                                                                                                                                    "// !caps: (!io !e)\npub fn with_io_eff<A>(f: impl Fn(A) -> A, x: A) -> A"
                                                                                                                                ), _no("option_map<A, B,")))
                                                                                                                    )(xar_st_m_chk(ts, _has(
                                                                                                                            "export type MaybeInt = bigint | null;",
                                                                                                                            "export type MaybeFn = ((a0: bigint) => bigint) | null;",
                                                                                                                            "export type Triple = [bigint, string, boolean];",
                                                                                                                            "export type Single = [bigint];",
                                                                                                                            "export type IntFut = Promise<bigint>;",
                                                                                                                            "export type AnyFut = Promise<any>;",
                                                                                                                            "export type PureThunk = (() => bigint);",
                                                                                                                            "export type IoCb = ((a0: bigint) => string);",
                                                                                                                            "export type RetOne = bigint;",
                                                                                                                            "export type RetTwo = [bigint, string];",
                                                                                                                            "export function singleVal(n: bigint): bigint {\n  return n;",
                                                                                                                            "const a: bigint = singleVal(n);",
                                                                                                                            "export function maybeInc(x: bigint | null, xs: readonly (bigint | null)[]): bigint | null",
                                                                                                                            "const [a, b]: [bigint, string] = pairVals(n);",
                                                                                                                            "const [c, d]: [bigint, unknown] = [a, al_len(b)];",
                                                                                                                            "const add = ((x: bigint, y: any): bigint => {",
                                                                                                                            "const inc = ((z: bigint) => {",
                                                                                                                            "/** @caps !e */\nexport function optionMap<A, B>(o: Option<A>, f: ((a0: A) => B)): Option<B>",
                                                                                                                            "/** @caps (!io !e) */\nexport function withIoEff<A>(f: ((a0: A) => A), x: A): A"
                                                                                                                        ), _no("optionMap<A, B,")))
                                                                                                            )(xar_st_m_chk(js, _has(
                                                                                                                    "@typedef {(bigint | null)} MaybeInt",
                                                                                                                    "@typedef {[bigint, string, boolean]} Triple",
                                                                                                                    "@typedef {Promise<bigint>} IntFut",
                                                                                                                    "@typedef {Promise<any>} AnyFut",
                                                                                                                    "const [a, b] = pairVals(n);",
                                                                                                                    "const [c, d] = [a, al_len(b)];",
                                                                                                                    "const a = singleVal(n);",
                                                                                                                    "const add = ((x, y) => {",
                                                                                                                    "@template A, B",
                                                                                                                    "@caps !e",
                                                                                                                    "function optionMap(o, f)"
                                                                                                                ), _no("@template A, B,", "@caps (!reset !buf)")))
                                                                                                    )(xar_st_m_chk(py, _has(
                                                                                                            "| 2 effectful]",
                                                                                                            "_bangreset(_bangbuf)",
                                                                                                            "type MaybeInt = int | None",
                                                                                                            "type Triple = tuple[int, str, bool]",
                                                                                                            "type Single = tuple[int]",
                                                                                                            "type IntFut = Future[int]",
                                                                                                            "type AnyFut = Future[Any]",
                                                                                                            "type PureThunk = Callable[[], int]",
                                                                                                            "type IoCb = Callable[[int], str]",
                                                                                                            "type RetOne = int",
                                                                                                            "type RetTwo = tuple[int, str]",
                                                                                                            "def maybe_inc(x: int | None, xs: list[int | None]) -> int | None:",
                                                                                                            "a, b = pair_vals(n)",
                                                                                                            "c, d = (a, al_len(b))",
                                                                                                            "add = (lambda x, y: (x + y))",
                                                                                                            "inc = (lambda z: (z + 1))",
                                                                                                            "# !caps: !e\ndef option_map[A, B](o: Option[A], f: Callable[[A], B]) -> Option[B]:",
                                                                                                            "# !caps: (!io !e)\ndef with_io_eff[A](f: Callable[[A], A], x: A) -> A:",
                                                                                                            "def fut_pass(ft: Future[int], raw: Future[Any]) -> Future[int]:"
                                                                                                        ), _no("def option_map[A, B,", "# !caps: (!reset !buf)")))
                                                                                            )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want)))
                                                                                    )((
                                                                                            (al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want))
                                                                                            if al_truthy(py_any_ok)
                                                                                            else None
                                                                                        ))
                                                                            )((
                                                                                    True
                                                                                    if ((head(py_any_p) is None) or al_equal(pyb, ""))
                                                                                    else (
                                                                                        lambda pya:
                                                                                            (
                                                                                                lambda rr:
                                                                                                    (al_bool(al_num_eq(head(rr), 0)) and al_equal(xar_trim(head(tail(rr))), "(1,)"))
                                                                                            )(sys_exec([pyb, "-"], (pya + "\nprint(any_tup((1,), 2))\n")))
                                                                                    )(xar_st_m_rs(py_any_src, tail(py_any_p), "py", None))
                                                                                ))
                                                                    )(xar_parse_lisp(py_any_src))
                                                            )("(def any-tup ((x tuple) (y (? any))) -> (? any) (if (null y) nil x))\n")
                                                    )((
                                                            (xar_skip("node", "t7-types node", (td + "/x")), [0, js_want, ""])[-1]
                                                            if al_equal(nodeb, "")
                                                            else sys_exec([nodeb, "-"], (js + "\nconsole.log(String(t7Demo()));\n"))
                                                        ))
                                            )((
                                                    (xar_skip("python3", "t7-types python", (td + "/x")), [0, py_want, ""])[-1]
                                                    if al_equal(pyb, "")
                                                    else sys_exec([pyb, "-"], (py + "\nprint(t7_demo())\n"))
                                                ))
                                    )("47")
                            )("47")
                    )(xar_which_cached("node", td))
            )(xar_which_cached("python3", td)))
        ))

# Compute the longest single line length in a rendered output string for readability checks.
def xar_st_max_line_len_loop(s: str, i: int, n: int, mx: int) -> int:
    if (i >= n):
        return mx
    else:
        nl = string_find(s, "\n", i)
        end = (n if (nl < 0) else nl)
        ln = al_wrap((end - i))
        mx2 = (ln if (ln > mx) else mx)
        return xar_st_max_line_len_loop(s, al_wrap((end + 1)), n, mx2)

# Verify multi-line formatting across Go, JS, TS, Python, Rust, and Erlang avoids giant single-line match/guard/list/and chains.
# !caps: (!io !fs !exec)
def xar_st_readable_multiline(td):
    src = ("(data (Option a) (None) (Some (val a)))\n" + "(data Req (JitReq (reply-pid pid) (reply-port i64) (code list) (fn-name str) (payload map)) (Bye))\n" + "(def unwrap-pos ((opt (Option i64)) (fallback i64 (>= fallback 0))) -> (i64 (>= result 0))\n" + "  (match opt\n" + "    (None fallback)\n" + "    ((Some v) :when (> v 0) v)\n" + "    ((Some _) fallback)))\n" + "(def handle-req ((r Req)) -> i64\n" + "  (match r\n" + "    ((JitReq reply-pid reply-port code fn-name payload) :when (and (>= reply-port 1024) (<= reply-port 65535))\n" + "     reply-port)\n" + "    (Bye 0)))\n" + "(def big-struct (a b c d e f g h)\n" + "  (list 'summary (list 'alpha a 'beta b 'gamma c 'delta d) (list 'epsilon e 'zeta f 'eta g 'theta h)))\n" + "(def long-and (a b c d e f)\n" + "  (and (numberp a) (> a 0) (numberp b) (> b 0) (numberp c) (> c 0) (numberp d) (> d 0) (numberp e) (numberp f)))\n" + "(def bad-subpat ((opt (Option any))) -> i64\n" + "  (match opt ((Some (cons 1)) 5) (_ 0)))\n" + "(def long-py-guard ((opt (Option i64)) (a i64) (b i64) (c i64) (d i64)) -> i64\n" + "  (match opt ((Some v) :when (and (> v 0) (> a 0) (> b 0) (> c 0) (> d 0) (< v 100) (< a 100) (< b 100) (< c 100)) v) (_ -1)))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("readable-multiline", None, tail(pres))
    else:
        forms = tail(pres)
        return xar_st_m_render_src(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), go("go"), er("erl")), xar_with_py_js_check(
            td,
            "ml",
            py,
            js,
            py_ok,
            py_err,
            js_ok,
            js_err,
            (
                lambda go_ok, go_err:
                    xar_st_m_with_val(td, (er_ok(er_err, "alien_mod.erl", er, "erl"))(), (
                        lambda mx_py:
                            (
                                lambda mx_js:
                                    (
                                        lambda mx_ts:
                                            (
                                                lambda mx_rs:
                                                    (
                                                        lambda mx_go:
                                                            (
                                                                lambda mx_er:
                                                                    (
                                                                        lambda go_clean:
                                                                            (
                                                                                lambda js_clean:
                                                                                    (
                                                                                        lambda py_clean:
                                                                                            (
                                                                                                lambda lens_ok:
                                                                                                    (
                                                                                                        lambda ok:
                                                                                                            xar_st_report("readable-multiline", ok, ("py=" + str(mx_py) + " js=" + str(mx_js) + " ts=" + str(mx_ts) + " rs=" + str(mx_rs) + " go=" + str(mx_go) + " erl=" + str(mx_er) + " syn=" + xar_okstr(py_ok, py_err) + "/" + xar_okstr(js_ok, js_err) + "/" + xar_okstr(go_ok, go_err) + "/" + xar_okstr(er_ok, er_err) + " clean=" + xar_st_m_tf(go_clean) + "/" + xar_st_m_tf(js_clean) + "/" + xar_st_m_tf(py_clean)))
                                                                                                    )((
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            ((lens_ok if al_truthy(py_clean) else None) if al_truthy(js_clean) else None)
                                                                                                                            if al_truthy(go_clean)
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(er_ok)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(go_ok)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(js_ok)
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(py_ok)
                                                                                                            else None
                                                                                                        ))
                                                                                            )((
                                                                                                    al_bool((mx_py <= 125)) and
                                                                                                    (al_bool((mx_rs <= 125)) and (al_bool((mx_go <= 105)) and al_bool((mx_er <= 175))))
                                                                                                ))
                                                                                    )((
                                                                                            al_equal(xar_wrap_py_cond("(a) and\n(b)"), "(\n    (a) and\n    (b)\n)")
                                                                                            if al_truthy(xar_str_contains_p(py, "\n            (a > 0) and\n"))
                                                                                            else None
                                                                                        ))
                                                                            )(xar_st_m_chk(js, _has("const replyPid = __xar_m.replyPid;"), _no("&& ((replyPid")))
                                                                    )(xar_st_m_chk(go, _has(
                                                                            "if __xar_v, ok := __xar_m.(Some[int64]); ok",
                                                                            "if __xar_v, ok := __xar_m.(JitReq); ok",
                                                                            "if _, ok := __xar_m.(Some[any]); ok {\n\t\tif false {"
                                                                        ), _no("func() bool { _, ok :=", "&& func(")))
                                                            )(xar_st_max_line_len_loop(er, 0, al_len(er), 0))
                                                    )(xar_st_max_line_len_loop(go, 0, al_len(go), 0))
                                            )(xar_st_max_line_len_loop(rs, 0, al_len(rs), 0))
                                    )(xar_st_max_line_len_loop(ts, 0, al_len(ts), 0))
                            )(xar_st_max_line_len_loop(js, 0, al_len(js), 0))
                    )(xar_st_max_line_len_loop(py, 0, al_len(py), 0)))
            )(*(xar_st_go_check_one(td, "ml", go)))
        ))

# Verify improper `case` key lists raise a clean error (never uncaught `Expected pair`) across all 6
# non-compact targets.
# !caps: !try
def xar_st_r17_improper_case_ok(forms, langs):
    if (langs is None):
        return True
    else:
        lg = head(langs)
        tr = xa_try((lambda : xar_render_program(forms, lg, None)))
        if (vecp(tr) and
            al_eq(al_at(tr, 0), sym("err")) and
            al_truthy(xar_str_contains_p(str(al_at(tr, 1)), "proper list"))):
            return xar_st_r17_improper_case_ok(forms, tail(langs))
        else:
            return None

# Validate an Erlang rendered string by writing it to `alien_mod.erl`, running `erlc`, and cleaning up.
# !caps: (!io !fs !exec)
def xar_st_check_erl_str(td, src_erl):
    return xar_st_m_with_val(td, (ok(err, "alien_mod.erl", src_erl, "erl"))(), (ok, err))

# Check R1..R9 renderer regressions across Py/JS/TS/Rust/Go/Erlang with live tool validation.
# !caps: (!io !fs !exec !try)
def xar_st_neon_r1_r9(td):
    s_r1 = "(def main () (let ((x 1)) x) (let ((x 2)) x))\n"
    s_r2 = "(defmacro m-qq (x) ``(+ ,,x 1))\n(defmacro m-bad-th () `(->>))\n(def main () 42)\n"
    s_r2_rs = "(newtype Score i64)\n(def main () 42)\n"
    s_r3 = ("(module adt.core\n" + "  (export Option None Some unwrap-or)\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  (def unwrap-or ((o (Option i64)) (d i64)) -> i64 (match o (None d) ((Some v) v))))\n" + "(import adt.core :as adt)\n" + "(def main () (adt/unwrap-or (adt/Some 7) 0))\n")
    s_r456 = ("(struct ri22b (p i64) (q i64))\n" + "(struct Pair2 (a-1 i64) (a1 i64))\n" + "(def f (x y) (match (list x y) ((list a b) :when (eq a (not b)) 1) (_ 0)))\n" + "(def main () (let ((p (make-pair2 10 20))) (list (f t nil) (ri22b-p (make-ri22b 42 7)) (pair2-a-1 p) (pair2-a1 p))))\n")
    s_r7 = "(def f (x) (match x (_ 2) (\"a\" 1)))\n(def main () (f \"a\"))\n"
    s_r8 = "(def main () (let ((v (f64-vec-from-list (list 1.5 2.5)))) (list (f64-vec-len v) (f64-vec-ref v 1))))\n"
    s_r9 = ("(def sum-all (a &rest xs) (cons a xs))\n" + "(defmacro m-var (&rest xs) `(list ,@xs))\n" + "(def main () (list (sum-all 1 2 3) (m-var 4 5 6)))\n")
    p1 = xar_parse_lisp(s_r1)
    p2 = xar_parse_lisp(s_r2)
    p2r = xar_parse_lisp(s_r2_rs)
    p3 = xar_parse_lisp(s_r3)
    p456 = xar_parse_lisp(s_r456)
    p7 = xar_parse_lisp(s_r7)
    p8 = xar_parse_lisp(s_r8)
    p9 = xar_parse_lisp(s_r9)
    if ((head(p1) is None) or
        (head(p2) is None) or
        (head(p2r) is None) or
        (head(p3) is None) or
        (head(p456) is None) or
        (head(p7) is None) or
        (head(p8) is None) or
        (head(p9) is None)):
        return (None, "parse error in r1-r9 fixtures")
    else:
        return xar_st_m_render(tail(p1), r1_js("js")(r1_ts("ts"), r1_go("go")), (
            lambda r2_erl:
                (
                    lambda r2_rs:
                        (
                            lambda r2_go:
                                (
                                    lambda r3_ts:
                                        (
                                            lambda r456_erl:
                                                (
                                                    lambda r7_py:
                                                        xar_st_m_render(tail(p8), r8_py("py")(r8_js("js"), r8_go("go"), r8_erl("erl")), xar_st_m_render(tail(p9), r9_py("py")(r9_go("go"), r9_erl("erl")), (
                                                            lambda f_r1js:
                                                                (
                                                                    lambda f_r1ts:
                                                                        (
                                                                            lambda f_r1go:
                                                                                (
                                                                                    lambda f_r3ts:
                                                                                        (write_file(f_r1js, r1_js), write_file(f_r1ts, r1_ts), write_file(f_r1go, r1_go), write_file(f_r3ts, r3_ts), (
                                                                                            lambda ok1j, e1j:
                                                                                                (
                                                                                                    lambda ok1t, e1t:
                                                                                                        (
                                                                                                            lambda ok1g, e1g:
                                                                                                                (
                                                                                                                    lambda ok2e, e2e:
                                                                                                                        (
                                                                                                                            lambda ok3t, e3t:
                                                                                                                                (
                                                                                                                                    lambda ok456, e456:
                                                                                                                                        (
                                                                                                                                            lambda ok8e, e8e:
                                                                                                                                                (
                                                                                                                                                    lambda ok9e, e9e:
                                                                                                                                                        (xar_safe_unlink(f_r1js), xar_safe_unlink(f_r1ts), xar_safe_unlink(f_r1go), xar_safe_unlink(f_r3ts), (
                                                                                                                                                            lambda ok7:
                                                                                                                                                                (
                                                                                                                                                                    lambda ok8p:
                                                                                                                                                                        (
                                                                                                                                                                            lambda nodeb:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda jr8:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda ok8j:
                                                                                                                                                                                                (
                                                                                                                                                                                                    lambda txt_ok:
                                                                                                                                                                                                        (
                                                                                                                                                                                                            lambda all_ok:
                                                                                                                                                                                                                (all_ok, (
                                                                                                                                                                                                                    ""
                                                                                                                                                                                                                    if al_truthy(all_ok)
                                                                                                                                                                                                                    else ("r1-r9[1j=" + xar_okstr(ok1j, e1j) + " 1t=" + xar_okstr(ok1t, e1t) + " 1g=" + xar_okstr(ok1g, e1g) + " 2e=" + xar_okstr(ok2e, e2e) + " 3t=" + xar_okstr(ok3t, e3t) + " 456=" + xar_okstr(ok456, e456) + " 8e=" + xar_okstr(ok8e, e8e) + " 9e=" + xar_okstr(ok9e, e9e) + xar_st_m_flags("7"(ok7), "8p"(ok8p), "8j"(ok8j), "txt"(txt_ok)) + "]")
                                                                                                                                                                                                                ))
                                                                                                                                                                                                        )((
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                ((txt_ok if al_truthy(ok8j) else None) if al_truthy(ok8p) else None)
                                                                                                                                                                                                                                                if al_truthy(ok7)
                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                            if al_truthy(ok9e)
                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                        if al_truthy(ok8e)
                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                    if al_truthy(ok456)
                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                if al_truthy(ok3t)
                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                            if al_truthy(ok2e)
                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                        if al_truthy(ok1g)
                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                    if al_truthy(ok1t)
                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                )
                                                                                                                                                                                                                if al_truthy(ok1j)
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            ))
                                                                                                                                                                                                )((
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    xar_has_all(r9_erl, "sum_all(1, [2, 3])", "m_var([4, 5, 6])")
                                                                                                                                                                                                                                    if al_truthy(xar_has_all(r9_go, "func sumAll(a any, xs ...any) any", "func mVar(xs ...any) any"))
                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                if al_truthy(xar_has_all(r9_py, "def sum_all(a, *xs):", "def m_var(*xs):"))
                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                            if al_truthy(xar_str_contains_p(r8_go, "alVecFromList("))
                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                        if al_truthy(xar_st_m_chk(r456_erl, _has("make_pair2(A1, A1_1)"), _no("ri22b_p(X)")))
                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                    if al_truthy(xar_st_m_chk(r3_ts, _has("adt.core.unwrapOr(adt.core.Some(7n), 0n)"), _no("import adt = adt.core;")))
                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                )
                                                                                                                                                                                                                if al_truthy(xar_str_contains_p(r2_go, "alList(alSym(\"unquote\"), alUnquote(x))"))
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            )
                                                                                                                                                                                                            if al_truthy(xar_str_contains_p(r2_erl, "[quasiquote, ['+', [unquote, X], 1]]"))
                                                                                                                                                                                                            else None
                                                                                                                                                                                                        )
                                                                                                                                                                                                        if al_truthy(xar_str_contains_p(r2_rs, "pub fn al_toplevel()"))
                                                                                                                                                                                                        else None
                                                                                                                                                                                                    ))
                                                                                                                                                                                        )((al_bool(al_num_eq(head(jr8), 0)) and al_equal(xar_trim(head(tail(jr8))), "2,2.5")))
                                                                                                                                                                                )((
                                                                                                                                                                                        (xar_skip("node", "r8 f64-vec js", (td + "/x")), [0, "2,2.5", ""])[-1]
                                                                                                                                                                                        if al_equal(nodeb, "")
                                                                                                                                                                                        else sys_exec([nodeb, "-"], (r8_js + "\nconsole.log(main().map(String).join(','));\n"))
                                                                                                                                                                                    ))
                                                                                                                                                                        )(xar_which_cached("node", td))
                                                                                                                                                                )(xar_st_run_py(td, "r8 f64-vec py", r8_py, "print(main())", "[2, 2.5]"))
                                                                                                                                                        )(xar_st_run_py(td, "r7 wildcard", r7_py, "print(main())", "2")))[-1]
                                                                                                                                                )(*(xar_st_check_erl_str(td, r9_erl)))
                                                                                                                                        )(*(xar_st_check_erl_str(td, r8_erl)))
                                                                                                                                )(*(xar_st_check_erl_str(td, r456_erl)))
                                                                                                                        )(*(xar_validate_ts(f_r3ts)))
                                                                                                                )(*(xar_st_check_erl_str(td, r2_erl)))
                                                                                                        )(*(xar_validate_go(f_r1go)))
                                                                                                )(*(xar_validate_ts(f_r1ts)))
                                                                                        )(*(xar_validate_js(f_r1js))))[-1]
                                                                                )(xar_path_join(td, "r3.ts"))
                                                                        )(xar_path_join(td, "r1.go"))
                                                                )(xar_path_join(td, "r1.ts"))
                                                        )(xar_path_join(td, "r1.js"))))
                                                )(xar_st_m_r(tail(p7), "py", None))
                                        )(xar_st_m_rs(s_r456, tail(p456), "erl", None))
                                )(xar_st_m_rs(s_r3, tail(p3), "ts", None))
                        )(xar_st_m_r(tail(p2), "go", None))
                )(xar_st_m_r(tail(p2r), "rust", None))
        )(xar_st_m_r(tail(p2), "erl", None)))

# Compile and execute an Erlang rendered module via `erlc` + `erl -noshell`, checking output equals
# `want` (reporting `[SKIP]` when `erlc` or `erl` is absent).
# !caps: (!io !fs !exec)
def xar_st_run_erl(td, label, src_erl, eval_expr, want):
    erlc = xar_which_cached("erlc", td)
    erl = xar_which("erl")
    if al_equal(erlc, ""):
        xar_skip("erlc", label, (td + "/x"))
        return True
    elif al_equal(erl, ""):
        xar_skip("erl", label, (td + "/x"))
        return True
    else:
        ep = xar_path_join(td, "alien_mod.erl")
        write_file(ep, src_erl)
        cr = sys_exec([erlc, "-o", td, ep], "")
        xar_safe_unlink(ep)
        if (not al_num_eq(head(cr), 0)):
            xar_safe_unlink(xar_path_join(td, "alien_mod.beam"))
            return None
        else:
            rr = sys_exec(
                [erl, "-noshell", "-pa", td, "-eval", ("io:format(\"~p~n\", [" + eval_expr + "]), halt(0).")],
                ""
            )
            xar_safe_unlink(xar_path_join(td, "alien_mod.beam"))
            return (al_bool(al_num_eq(head(rr), 0)) and al_equal(xar_trim(head(tail(rr))), want))

# Build a repeated ASCII string of length `n` for testing >255-byte Erlang atom truncation.
def xar_st_repeat_a(n, acc):
    if (n <= 0):
        return bytes_concat(acc)
    else:
        return xar_st_repeat_a(al_wrap((n - 1)), cons("a", acc))

# Check R10..R17 renderer regressions across Py/JS/TS/Go/Erlang/compact with live tool validation.
# !caps: (!io !fs !exec !try)
def xar_st_neon_r10_r17(td):
    long_nm = xar_st_repeat_a(300, None)
    huge_int = "179769313486231580793728971405303415079934132710037826936173778980444968292764750946649017977587207096330286416692887910946555547851940402630657488671505820681908902000708383676273854845817711531764475730270069855571366959622842914819860834936475292719074168444365510704342711559699508093042880177904174497792"
    s_r10 = ("(def " + long_nm + " (x) x)\n" + "(def main () (list (f64 " + huge_int + ") (f64 -" + huge_int + ") (" + long_nm + " 1)))\n")
    s_r11 = "(data Box (Va (v i64)) (Vb (v i64)))\n(def unwrap ((b Box)) -> i64 (match b ((or (Va x) (Vb x)) (+ x 1))))\n"
    s_r12_py = (";; doc" + bytes_byte(0) + "nul\n(def main () 42)\n")
    s_r12_erl = (";; bad " + bytes_byte(255) + bytes_byte(254) + bytes_byte(0) + "\n(def main () 42)\n")
    s_r13 = "(data (GBox a) (GBox (v a)))\n(def unwrap ((g (GBox i64))) -> i64 (match g ((GBox x) x)))\n(def main () (unwrap (GBox 9)))\n"
    s_r14 = "(def id-any ((x any)) -> any x)\n(def id-pid ((p pid)) -> pid p)\n(def main () (list (f64/ 1.0 0.0) (id-any 7)))\n"
    s_r15 = "(def f (x) (match x ('(1 2) \"list\") ('#(3 4) \"vec\") (_ \"miss\")))\n(def main () (list (f '(1 2)) (f '#(3 4)) (f '(1 3))))\n"
    s_r16 = "(def mk (t) (cons 1 t))\n(def main () (list (fxshl 1 64) (fxshr 16 66) (match (mk nil) ((list a) a) (_ -1))))\n"
    s_r17_cmp = "(defun f (x) (string-append x \"!\"))\n"
    s_r17_bad = "(def main () (case 1 ((1 . 2) 3)))\n"
    p10 = xar_parse_lisp(s_r10)
    p11 = xar_parse_lisp(s_r11)
    p12p = xar_parse_lisp(s_r12_py)
    p12e = xar_parse_lisp(s_r12_erl)
    p13 = xar_parse_lisp(s_r13)
    p14 = xar_parse_lisp(s_r14)
    p15 = xar_parse_lisp(s_r15)
    p16 = xar_parse_lisp(s_r16)
    p17c = xar_parse_lisp(s_r17_cmp)
    p17b = xar_parse_lisp(s_r17_bad)
    if ((head(p10) is None) or
        (head(p11) is None) or
        (head(p12p) is None) or
        (head(p12e) is None) or
        (head(p13) is None) or
        (head(p14) is None) or
        (head(p15) is None) or
        (head(p16) is None) or
        (head(p17c) is None) or
        (head(p17b) is None)):
        return (None, "parse error in r10-r17 fixtures")
    else:
        r10_erl = xar_st_m_r(tail(p10), "erl", None)
        r11_go = xar_st_m_rgo(s_r11, tail(p11), None)
        r12_py = xar_st_m_rs(s_r12_py, tail(p12p), "py", None)
        r12_erl = xar_st_m_rs(s_r12_erl, tail(p12e), "erl", None)
        return xar_st_m_render_src(s_r13, tail(p13), r13_py("py")(r13_go(_go)), (
            lambda r14_py:
                (
                    lambda r15_js:
                        xar_st_m_render(tail(p16), r16_go("go")(r16_erl("erl")), (
                            lambda r17_out:
                                (
                                    lambda f11:
                                        (
                                            lambda f12p:
                                                (
                                                    lambda f13g:
                                                        (
                                                            lambda f16g:
                                                                (write_file(f11, r11_go), write_file(f12p, r12_py), write_file(f13g, r13_go), write_file(f16g, r16_go), (
                                                                    lambda ok10, e10:
                                                                        (
                                                                            lambda ok11, e11:
                                                                                (
                                                                                    lambda ok12p, e12p:
                                                                                        (
                                                                                            lambda ok12e, e12e:
                                                                                                (
                                                                                                    lambda ok13g, e13g:
                                                                                                        (
                                                                                                            lambda ok16g, e16g:
                                                                                                                (
                                                                                                                    lambda ok16e, e16e:
                                                                                                                        (xar_safe_unlink(f11), xar_safe_unlink(f12p), xar_safe_unlink(f13g), xar_safe_unlink(f16g), (
                                                                                                                            lambda ok10r:
                                                                                                                                (
                                                                                                                                    lambda ok13p:
                                                                                                                                        (
                                                                                                                                            lambda ok14p:
                                                                                                                                                (
                                                                                                                                                    lambda nodeb:
                                                                                                                                                        (
                                                                                                                                                            lambda jr15:
                                                                                                                                                                (
                                                                                                                                                                    lambda ok15j:
                                                                                                                                                                        (
                                                                                                                                                                            lambda ok17b:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda txt_ok:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda all_ok:
                                                                                                                                                                                                (all_ok, (
                                                                                                                                                                                                    ""
                                                                                                                                                                                                    if al_truthy(all_ok)
                                                                                                                                                                                                    else ("r10-r17[10=" + xar_okstr(ok10, e10) + " 10r=" + xar_st_m_tf(ok10r) + " 11=" + xar_okstr(ok11, e11) + " 12p=" + xar_okstr(ok12p, e12p) + " 12e=" + xar_okstr(ok12e, e12e) + " 13g=" + xar_okstr(ok13g, e13g) + " 16g=" + xar_okstr(ok16g, e16g) + " 16e=" + xar_okstr(ok16e, e16e) + xar_st_m_flags("13p"(ok13p), "14p"(ok14p), "15j"(ok15j), "17b"(ok17b), "txt"(txt_ok)) + "]")
                                                                                                                                                                                                ))
                                                                                                                                                                                        )((
                                                                                                                                                                                                (
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    ((txt_ok if al_truthy(ok17b) else None) if al_truthy(ok15j) else None)
                                                                                                                                                                                                                                    if al_truthy(ok14p)
                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                if al_truthy(ok13p)
                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                            if al_truthy(ok16e)
                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                        if al_truthy(ok16g)
                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                    if al_truthy(ok13g)
                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                )
                                                                                                                                                                                                                if al_truthy(ok12e)
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            )
                                                                                                                                                                                                            if al_truthy(ok12p)
                                                                                                                                                                                                            else None
                                                                                                                                                                                                        )
                                                                                                                                                                                                        if al_truthy(ok11)
                                                                                                                                                                                                        else None
                                                                                                                                                                                                    )
                                                                                                                                                                                                    if al_truthy(ok10r)
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(ok10)
                                                                                                                                                                                                else None
                                                                                                                                                                                            ))
                                                                                                                                                                                )((
                                                                                                                                                                                        (
                                                                                                                                                                                            (
                                                                                                                                                                                                (
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        xar_has_all(r17_out, "; Alien: (defun f (x)", "(def f (x) (cat x \"!\"))")
                                                                                                                                                                                                                        if al_truthy(xar_has_all(r16_erl, "(64 band 63)", "al_cons(1, T)"))
                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                    if al_truthy(xar_str_contains_p(r16_go, "alShl(1, 64)"))
                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                )
                                                                                                                                                                                                                if al_truthy(xar_str_contains_p(r15_js, "al_equal("))
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            )
                                                                                                                                                                                                            if al_truthy(xar_has_all(r14_py, "from __future__ import annotations", "al_div(1.0, 0.0)"))
                                                                                                                                                                                                            else None
                                                                                                                                                                                                        )
                                                                                                                                                                                                        if al_truthy(xar_st_m_chk(r13_go, _has("GBox[int64]{V: 9}"), _no("type GBox[A any] interface")))
                                                                                                                                                                                                        else None
                                                                                                                                                                                                    )
                                                                                                                                                                                                    if (not al_truthy(xar_str_contains_p(r13_py, "GBox = GBox[A]")))
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if (bytes_find_byte(r12_py, 0, 0) < 0)
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(xar_has_all(
                                                                                                                                                                                                r11_go,
                                                                                                                                                                                                "if __xar_v, ok := __xar_m.(Va); ok",
                                                                                                                                                                                                "if __xar_v, ok := __xar_m.(Vb); ok",
                                                                                                                                                                                                "x := __xar_v.V"
                                                                                                                                                                                            ))
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(xar_has_all(r10_erl, "al_f64(", "error:badarg ->", "_h"))
                                                                                                                                                                                        else None
                                                                                                                                                                                    ))
                                                                                                                                                                        )(xar_st_r17_improper_case_ok(tail(p17b), ["py", "js", "ts", "rust", "go", "erl"]))
                                                                                                                                                                )((al_bool(al_num_eq(head(jr15), 0)) and al_equal(xar_trim(head(tail(jr15))), "list,vec,miss")))
                                                                                                                                                        )((
                                                                                                                                                                (xar_skip("node", "r15 js quote match", (td + "/x")), [0, "list,vec,miss", ""])[-1]
                                                                                                                                                                if al_equal(nodeb, "")
                                                                                                                                                                else sys_exec([nodeb, "-"], (r15_js + "\nconsole.log(main().join(','));\n"))
                                                                                                                                                            ))
                                                                                                                                                )(xar_which_cached("node", td))
                                                                                                                                        )(xar_st_run_py(td, "r14 py f64div", r14_py, "print(main())", "[inf, 7]"))
                                                                                                                                )(xar_st_run_py(td, "r13 py gbox", r13_py, "print(main())", "9"))
                                                                                                                        )(xar_st_run_erl(td, "r10 erl huge f64", r10_erl, "alien_mod:main()", "[al_inf,al_neg_inf,1]")))[-1]
                                                                                                                )(*(xar_st_check_erl_str(td, r16_erl)))
                                                                                                        )(*(xar_validate_go(f16g)))
                                                                                                )(*(xar_validate_go(f13g)))
                                                                                        )(*(xar_st_check_erl_str(td, r12_erl)))
                                                                                )(*(xar_validate_py(f12p)))
                                                                        )(*(xar_validate_go(f11)))
                                                                )(*(xar_st_check_erl_str(td, r10_erl))))[-1]
                                                        )(xar_path_join(td, "r16.go"))
                                                )(xar_path_join(td, "r13.go"))
                                        )(xar_path_join(td, "r12.py"))
                                )(xar_path_join(td, "r11.go"))
                        )(xar_st_m_rcmp_src(s_r17_cmp, tail(p17c), map_put({}, "annotate", True))))
                )(xar_st_m_r(tail(p15), "js", None))
        )(xar_st_m_r(tail(p14), "py", None)))

# Regression suite covering all 17 renderer audit findings (R1 through R17) across Py/JS/TS/Rust/Go/Erlang/compact.
# !caps: (!io !fs !exec !try)
def xar_st_neon_r1_r17(td):
    ok1, err1 = xar_st_neon_r1_r9(td)
    ok2, err2 = xar_st_neon_r10_r17(td)
    ok = (ok2 if al_truthy(ok1) else None)
    return xar_st_report("neon-r1-r17", ok, (
        "R1-R17 block scoping, qq/macros/rust-top, TS ns-alias, Erl guards/structs/atoms/f64/cons, Py wild/f64/ann, f64-vec, &rest, Go or-binds/GBox, NUL/UTF-8, JS quote-match, shift mask, compact --annotate & case error ok"
        if al_truthy(ok)
        else (err1 + " " + err2)
    ))

# Repeat a single-byte string `ch` `n` times for constructing long/non-UTF-8 Erlang atom fixtures.
def xar_st_repeat_byte(ch, n, acc):
    if (n <= 0):
        return bytes_concat(acc)
    else:
        return xar_st_repeat_byte(ch, al_wrap((n - 1)), cons(ch, acc))

# Verify adversarial review findings H1..H6 (bound `t`, TS tags/imports, multi-variant ADTs, Erlang
# struct raw-field helpers and non-UTF-8 atom cap, Rust `||` -> `_wild`).
# !caps: (!io !fs !exec !try)
def xar_st_neon_adv_h1_h6(td):
    s_h1 = ("(def f1 (t) (if t 1 2))\n" + "(def f2 (t) (list (and t 99) (or t 99) (not t)))\n" + "(def f3 (t) (cond (nil 1) (t 2)))\n" + "(def f4 (t) (match t (x :when t 1) (_ 0)))\n" + "(def main () (list (f1 nil) (f1 0) (f1 5) (f2 nil) (f2 0) (f2 5) (f3 nil) (f3 5) (f4 nil) (f4 5)))\n")
    s_h2a = ("(module a.b (export Option None Some) (data (Option u) (None) (Some (val u))))\n" + "(import a.b :as a)\n" + "(def use-opt ((o (a/Option i64))) -> i64 (match o (a/None 0) ((a/Some v) v)))\n" + "(def main () (list (use-opt (a/Some 7)) (use-opt (a/None))))\n")
    s_h2b = "(module a.b (export f) (def f () 1))\n(import ext.pkg :as a)\n(def main () (+ (a.b/f) (a/g)))\n"
    s_h2c = "(module m1 (import ext.foo :as s) (def f () (s/a)))\n(module m2 (import ext.bar :as s) (def g () (s/b)))\n"
    s_h3 = ("(data (GBox a) (GBox (v a)) (GEmpty))\n" + "(data Box (Box (v i64)) (Empty))\n" + "(def ug ((g (GBox i64))) -> i64 (match g ((GBox x) x) (GEmpty 0)))\n" + "(def ub ((b Box)) -> i64 (match b ((Box x) x) (Empty 0)))\n" + "(def main () (list (list (ug (GBox 9)) (ug (GEmpty))) (list (ub (Box 9)) (ub (Empty)))))\n")
    long_s = xar_st_repeat_byte("a", 260, None)
    s_h4 = ("(struct Pair3 (a-1 i64) (a1 i64) (a_1 i64))\n" + "(struct " + long_s + "rec (" + long_s + "fld i64))\n" + "(def main () (let ((v (make-pair3 1 2 3)) (w (make-" + long_s + "rec 7)))" + " (list (pair3-a-1 v) (pair3-a1 v) (pair3-a_1 v) (" + long_s + "rec-" + long_s + "fld w))))\n")
    s_h5 = ("(def main () '|" + xar_st_repeat_byte(bytes_byte(255), 130, None) + "|)\n")
    s_h6 = "(def || (x) (+ x 4))\n(def main () (|| 0))\n"
    ph1 = xar_parse_lisp(s_h1)
    ph2a = xar_parse_lisp(s_h2a)
    ph2b = xar_parse_lisp(s_h2b)
    ph2c = xar_parse_lisp(s_h2c)
    ph3 = xar_parse_lisp(s_h3)
    ph4 = xar_parse_lisp(s_h4)
    ph5 = xar_parse_lisp(s_h5)
    ph6 = xar_parse_lisp(s_h6)
    if ((head(ph1) is None) or
        (head(ph2a) is None) or
        (head(ph2b) is None) or
        (head(ph2c) is None) or
        (head(ph3) is None) or
        (head(ph4) is None) or
        (head(ph5) is None) or
        (head(ph6) is None)):
        return (None, "parse error in adv h1-h6")
    else:
        return xar_st_m_render(tail(ph1), h1_py("py")(h1_js("js"), h1_go("go"), h1_erl("erl")), (
            lambda h2a_ts:
                (
                    lambda h2b_ts:
                        (
                            lambda h2c_ts:
                                xar_st_m_render_src(s_h3, tail(ph3), h3_py("py")(h3_go(_go)), (
                                    lambda h4_erl:
                                        (
                                            lambda h5_erl:
                                                (
                                                    lambda h6_rs:
                                                        (
                                                            lambda f_h1j:
                                                                (
                                                                    lambda f_h2a:
                                                                        (
                                                                            lambda f_h2b:
                                                                                (
                                                                                    lambda f_h2c:
                                                                                        (
                                                                                            lambda f_h3g:
                                                                                                (write_file(f_h1j, h1_js), write_file(f_h2a, h2a_ts), write_file(f_h2b, h2b_ts), write_file(f_h2c, h2c_ts), write_file(f_h3g, h3_go), (
                                                                                                    lambda ok1j, e1j:
                                                                                                        (
                                                                                                            lambda ok1e, e1e:
                                                                                                                (
                                                                                                                    lambda ok2a, e2a:
                                                                                                                        (
                                                                                                                            lambda ok2b, e2b:
                                                                                                                                (
                                                                                                                                    lambda ok2c, e2c:
                                                                                                                                        (
                                                                                                                                            lambda ok3g, e3g:
                                                                                                                                                (
                                                                                                                                                    lambda ok4e, e4e:
                                                                                                                                                        (
                                                                                                                                                            lambda ok5e, e5e:
                                                                                                                                                                (xar_safe_unlink(f_h1j), xar_safe_unlink(f_h2a), xar_safe_unlink(f_h2b), xar_safe_unlink(f_h2c), xar_safe_unlink(f_h3g), (
                                                                                                                                                                    lambda ok1p:
                                                                                                                                                                        (
                                                                                                                                                                            lambda ok3p:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda txt_ok:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda all_ok:
                                                                                                                                                                                                (all_ok, (
                                                                                                                                                                                                    ""
                                                                                                                                                                                                    if al_truthy(all_ok)
                                                                                                                                                                                                    else ("h1-h6[1j=" + xar_okstr(ok1j, e1j) + " 1e=" + xar_okstr(ok1e, e1e) + " 2a=" + xar_okstr(ok2a, e2a) + " 2b=" + xar_okstr(ok2b, e2b) + " 2c=" + xar_okstr(ok2c, e2c) + " 3g=" + xar_okstr(ok3g, e3g) + " 4e=" + xar_okstr(ok4e, e4e) + " 5e=" + xar_okstr(ok5e, e5e) + xar_st_m_flags("1p"(ok1p), "3p"(ok3p), "txt"(txt_ok)) + "]")
                                                                                                                                                                                                ))
                                                                                                                                                                                        )((
                                                                                                                                                                                                (
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            ((txt_ok if al_truthy(ok3p) else None) if al_truthy(ok1p) else None)
                                                                                                                                                                                                                            if al_truthy(ok5e)
                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                        if al_truthy(ok4e)
                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                    if al_truthy(ok3g)
                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                )
                                                                                                                                                                                                                if al_truthy(ok2c)
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            )
                                                                                                                                                                                                            if al_truthy(ok2b)
                                                                                                                                                                                                            else None
                                                                                                                                                                                                        )
                                                                                                                                                                                                        if al_truthy(ok2a)
                                                                                                                                                                                                        else None
                                                                                                                                                                                                    )
                                                                                                                                                                                                    if al_truthy(ok1e)
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(ok1j)
                                                                                                                                                                                                else None
                                                                                                                                                                                            ))
                                                                                                                                                                                )((
                                                                                                                                                                                        (
                                                                                                                                                                                            (
                                                                                                                                                                                                (
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (
                                                                                                                                                                                                                xar_st_m_chk(h6_rs, _has("pub fn _wild(", "_wild(0)"), _no("pub fn _("))
                                                                                                                                                                                                                if al_truthy(xar_has_all(h4_erl, "pair3_a_1(#pair3{a_1 = Val})", "pair3_a_1_2(#pair3{a_1_2 = Val})"))
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            )
                                                                                                                                                                                                            if al_truthy(xar_has_all(
                                                                                                                                                                                                                h3_go,
                                                                                                                                                                                                                "type GBoxVariant[A any] struct",
                                                                                                                                                                                                                "GBoxVariant[int64]{V: 9}",
                                                                                                                                                                                                                "GEmpty[int64]{}",
                                                                                                                                                                                                                "type BoxVariant struct",
                                                                                                                                                                                                                "BoxVariant{V: 9}"
                                                                                                                                                                                                            ))
                                                                                                                                                                                                            else None
                                                                                                                                                                                                        )
                                                                                                                                                                                                        if al_truthy(xar_has_all(
                                                                                                                                                                                                            h2c_ts,
                                                                                                                                                                                                            "import * as s from \"./ext/foo\";",
                                                                                                                                                                                                            "import * as s_2 from \"./ext/bar\";",
                                                                                                                                                                                                            "s_2.b()"
                                                                                                                                                                                                        ))
                                                                                                                                                                                                        else None
                                                                                                                                                                                                    )
                                                                                                                                                                                                    if al_truthy(xar_has_all(h2b_ts, "import * as a_2 from \"./ext/pkg\";", "a_2.g()"))
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(xar_st_m_chk(h2a_ts, _has("tag === \"None\"", "tag === \"Some\""), _no("tag === \"a.b.")))
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(xar_has_all(h1_erl, "al_truthy(T)", "when ((T =/= nil) andalso (T =/= false))"))
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(xar_has_all(h1_go, "alTruthy(t)", "alAnd(t,", "alOr(t,"))
                                                                                                                                                                                        else None
                                                                                                                                                                                    ))
                                                                                                                                                                        )(xar_st_run_py(td, "h3 multi-variant py", h3_py, "print(main())", "[[9, 0], [9, 0]]"))
                                                                                                                                                                )(xar_st_run_py(td, "h1 bound t py", h1_py, "print(main())", "[2, 1, 1, [None, 99, True], [99, 0, None], [99, 5, None], None, 2, 0, 1]")))[-1]
                                                                                                                                                        )(*(xar_st_check_erl_str(td, h5_erl)))
                                                                                                                                                )(*(xar_st_check_erl_str(td, h4_erl)))
                                                                                                                                        )(*(xar_validate_go(f_h3g)))
                                                                                                                                )(*(xar_validate_ts(f_h2c)))
                                                                                                                        )(*(xar_validate_ts(f_h2b)))
                                                                                                                )(*(xar_validate_ts(f_h2a)))
                                                                                                        )(*(xar_st_check_erl_str(td, h1_erl)))
                                                                                                )(*(xar_validate_js(f_h1j))))[-1]
                                                                                        )(xar_path_join(td, "h3.go"))
                                                                                )(xar_path_join(td, "h2c.ts"))
                                                                        )(xar_path_join(td, "h2b.ts"))
                                                                )(xar_path_join(td, "h2a.ts"))
                                                        )(xar_path_join(td, "h1.js"))
                                                )(xar_st_m_r(tail(ph6), "rust", None))
                                        )(xar_st_m_r(tail(ph5), "erl", None))
                                )(xar_st_m_r(tail(ph4), "erl", None)))
                        )(xar_st_m_rs(s_h2c, tail(ph2c), "ts", None))
                )(xar_st_m_rs(s_h2b, tail(ph2b), "ts", None))
        )(xar_st_m_rs(s_h2a, tail(ph2a), "ts", None)))

# Verify adversarial review findings M1..M4 and L1..L2 (top/mod JS/TS let blocks, Python int f64/,
# Go negative/63 shift helpers, Go typed guard IIFE, Go vec-sum, Python param-only annotations).
# !caps: (!io !fs !exec !try)
def xar_st_neon_adv_m1_l2(td):
    s_m1 = "(let ((a 1)) a)\n(let ((a 2)) a)\n(module foo (let ((a 1)) a) (let ((a 2)) a))\n(def main () 0)\n"
    s_m2 = "(def main () (list (f64/ 7 2) (f64/ 1 0) (f64/ -1 0) (f64/ 0 0)))\n"
    s_m3 = "(def main () (list (fxshl 1 -1) (fxshl 1 63) (fxshl 1 64) (fxshr -16 -62)))\n"
    s_m4 = "(data Box (Va (v i64)) (Vb (v i64)))\n(def unwrap ((b Box)) -> i64 (match b ((or (Va x) (Vb x)) :when (> x 0) (+ x 1)) (_ 0)))\n"
    s_l1 = "(def main () (list (f64-vec-sum (f64-vec-from-list (list 1.5 2.5))) (i64-vec-sum (i64-vec-from-list (list 3 4)))))\n"
    s_l2 = "(def f ((x Foo)) x)\n(def main () (f 7))\n"
    pm1 = xar_parse_lisp(s_m1)
    pm2 = xar_parse_lisp(s_m2)
    pm3 = xar_parse_lisp(s_m3)
    pm4 = xar_parse_lisp(s_m4)
    pl1 = xar_parse_lisp(s_l1)
    pl2 = xar_parse_lisp(s_l2)
    if ((head(pm1) is None) or
        (head(pm2) is None) or
        (head(pm3) is None) or
        (head(pm4) is None) or
        (head(pl1) is None) or
        (head(pl2) is None)):
        return (None, "parse error in adv m1-l2")
    else:
        return xar_st_m_render(tail(pm1), m1_js("js")(m1_ts("ts")), (
            lambda m2_py:
                (
                    lambda m3_go:
                        (
                            lambda m4_go:
                                (
                                    lambda l1_go:
                                        (
                                            lambda l2_py:
                                                xar_st_m_with_val(td, (ok1j(e1j, "m1.js", m1_js, "js"))(
                                                    ok1t(e1t, "m1.ts", m1_ts, "ts"),
                                                    ok3g(e3g, "m3.go", m3_go, "go"),
                                                    ok4g(e4g, "m4.go", m4_go, "go"),
                                                    okl1(el1, "l1.go", l1_go, "go")
                                                ), (
                                                    lambda okm2:
                                                        (
                                                            lambda okl2:
                                                                (
                                                                    lambda txt_ok:
                                                                        (
                                                                            lambda all_ok:
                                                                                (all_ok, (
                                                                                    ""
                                                                                    if al_truthy(all_ok)
                                                                                    else ("m1-l2[1j=" + xar_okstr(ok1j, e1j) + " 1t=" + xar_okstr(ok1t, e1t) + " 3g=" + xar_okstr(ok3g, e3g) + " 4g=" + xar_okstr(ok4g, e4g) + " l1=" + xar_okstr(okl1, el1) + xar_st_m_flags("m2"(okm2), "l2"(okl2), "txt"(txt_ok)) + "]")
                                                                                ))
                                                                        )((
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                ((txt_ok if al_truthy(okl2) else None) if al_truthy(okm2) else None)
                                                                                                if al_truthy(okl1)
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(ok4g)
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(ok3g)
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(ok1t)
                                                                                    else None
                                                                                )
                                                                                if al_truthy(ok1j)
                                                                                else None
                                                                            ))
                                                                )((
                                                                        (
                                                                            (
                                                                                xar_str_contains_p(l2_py, "from __future__ import annotations")
                                                                                if al_truthy(xar_str_contains_p(l1_go, "alVecSum("))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xar_has_all(
                                                                                m4_go,
                                                                                "func() bool { x := __xar_m.(Va).V; _ = x; return (x > 0) }()",
                                                                                "func() bool { x := __xar_m.(Vb).V; _ = x; return (x > 0) }()"
                                                                            ))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xar_has_all(m3_go, "alShl(1, -1)", "alShl(1, 63)", "alShr(-16, -62)"))
                                                                        else None
                                                                    ))
                                                        )(xar_st_run_py(td, "l2 py param ann", l2_py, "print(main())", "7"))
                                                )(xar_st_run_py(td, "m2 py int f64/", m2_py, "r = main(); print(r[0], r[1], r[2], r[3] != r[3])", "3.5 inf -inf True")))
                                        )(xar_st_m_r(tail(pl2), "py", None))
                                )(xar_st_m_r(tail(pl1), "go", None))
                        )(xar_st_m_rgo(s_m4, tail(pm4), None))
                )(xar_st_m_r(tail(pm3), "go", None))
        )(xar_st_m_r(tail(pm2), "py", None)))

# Verify extra review regressions: TS overlapping `:only` & inline-vs-external alias collision,
# Go `ret-typed` 2-arg `if` + return-position generic ADT, and Python top-level annotated `let`.
# !caps: (!io !fs !exec !try)
def xar_st_neon_adv_extra(td):
    s_ts_only = ("(module m1 (import exp.path :only (join dir)) (def f () (join (dir \"a\") \"b\")))\n" + "(module m2 (import exp.path :only (join base)) (def g () (join (base \"a\") \"c\")))\n" + "(import exp.path :only (join))\n" + "(def main () (join \"x\" \"y\"))\n")
    s_ts_inex = ("(module a.b (export f) (def f () 1))\n" + "(import a.b :as s)\n" + "(module m1 (import ext.foo :as s) (def g () (s/h)))\n" + "(def main () (+ (s/f) (m1/g)))\n")
    s_go_ret = ("(data (GBox a) (GBox (v a)) (GEmpty))\n" + "(def pos-only ((x i64)) -> i64 (if (> x 0) x))\n" + "(def mk ((n i64)) -> (GBox i64) (if (> n 0) (GBox n) (GEmpty)))\n" + "(def mk-bare ((n i64)) -> (GBox i64) (if (> n 0) (GBox n) GEmpty))\n")
    s_py_let = "(let (((x Foo) 7)) x)\n"
    pt1 = xar_parse_lisp(s_ts_only)
    pt2 = xar_parse_lisp(s_ts_inex)
    pg = xar_parse_lisp(s_go_ret)
    pp = xar_parse_lisp(s_py_let)
    if ((head(pt1) is None) or (head(pt2) is None) or (head(pg) is None) or (head(pp) is None)):
        return (None, "parse error in adv extra")
    else:
        t1_ts = xar_st_m_rs(s_ts_only, tail(pt1), "ts", None)
        t2_ts = xar_st_m_rs(s_ts_inex, tail(pt2), "ts", None)
        g_go = xar_st_m_rs(s_go_ret, tail(pg), "go", None)
        p_py = xar_st_m_rs(s_py_let, tail(pp), "py", None)
        f_t1 = xar_path_join(td, "ex_t1.ts")
        f_t2 = xar_path_join(td, "ex_t2.ts")
        f_go = xar_path_join(td, "ex_go.go")
        write_file(f_t1, t1_ts)
        write_file(f_t2, t2_ts)
        write_file(f_go, g_go)
        okt1, et1 = xar_validate_ts(f_t1)
        okt2, et2 = xar_validate_ts(f_t2)
        okg, eg = xar_validate_go(f_go)
        xar_safe_unlink(f_t1)
        xar_safe_unlink(f_t2)
        xar_safe_unlink(f_go)
        okp = xar_st_run_py(td, "py top annotated let", p_py, "print(x)", "7")
        txt_ok = (
            (
                (
                    xar_str_contains_p(p_py, "from __future__ import annotations")
                    if al_truthy(xar_st_m_chk(g_go, _has("panic(\"non-exhaustive\")", "return GBoxVariant[int64]{V: n}", "return GEmpty[int64]{}"), _no("return nil")))
                    else None
                )
                if al_truthy(xar_has_all(t2_ts, "import s = a.b;", "import * as s_2 from \"./ext/foo\";", "s_2.h()", "s.f()"))
                else None
            )
            if al_truthy(xar_st_m_chk(t1_ts, _has("import { join, dir } from \"./exp/path\";", "import { base } from \"./exp/path\";"), _no("import { join } from")))
            else None
        )
        all_ok = (
            (
                ((txt_ok if al_truthy(okp) else None) if al_truthy(okg) else None)
                if al_truthy(okt2)
                else None
            )
            if al_truthy(okt1)
            else None
        )
        return (all_ok, (
            ""
            if al_truthy(all_ok)
            else ("extra[t1=" + xar_okstr(okt1, et1) + " t2=" + xar_okstr(okt2, et2) + " go=" + xar_okstr(okg, eg) + xar_st_m_flags("py"(okp), "txt"(txt_ok)) + "]")
        ))

# Regression suite covering all adversarial review findings (H1-H6, M1-M4, L1-L2, plus rebase/extra fixes).
# !caps: (!io !fs !exec !try)
def xar_st_neon_adv_12(td):
    ok1, err1 = xar_st_neon_adv_h1_h6(td)
    ok2, err2 = xar_st_neon_adv_m1_l2(td)
    ok3, err3 = xar_st_neon_adv_extra(td)
    ok = ((ok3 if al_truthy(ok2) else None) if al_truthy(ok1) else None)
    return xar_st_report("neon-adv-12", ok, (
        "H1-H6/M1-M4/L1-L2 + TS :only/inline-alias + Go ret-typed if/ADT + Py top-let annotations ok"
        if al_truthy(ok)
        else (err1 + " " + err2 + " " + err3)
    ))

# Render one self-test source across all seven targets, returning the views in
# py/js/ts/rust/go/erl/compact order so one case can assert on every target at once.
def xar_st_render_all7(src, forms):
    return xar_st_m_render_src(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), go("go"), er("erl"), cp(_cmp_src, None)), [py, js, ts, rs, go, er, cp])

# Live-validate the rendered views of one self-test source with python3, node, Node TS stripping,
# rustc, gofmt and erlc, skipping only the Rust check for sources using unmodelled Rust helpers.
# !caps: (!io !fs !exec !try)
def xar_st_validate_all7(td, tag, rv, rust_live):
    f_py = xar_path_join(td, (tag + ".py"))
    f_js = xar_path_join(td, (tag + ".js"))
    f_ts = xar_path_join(td, (tag + ".ts"))
    f_rs = xar_path_join(td, (tag + ".rs"))
    f_go = xar_path_join(td, (tag + ".go"))
    write_file(f_py, al_at(rv, 0))
    write_file(f_js, al_at(rv, 1))
    write_file(f_ts, al_at(rv, 2))
    write_file(f_rs, al_at(rv, 3))
    write_file(f_go, al_at(rv, 4))
    okp, ep = xar_validate_py(f_py)
    okj, ej = xar_validate_js(f_js)
    okt, et = xar_validate_ts(f_ts)
    okr, er = (xar_validate_rust(f_rs, td) if al_truthy(rust_live) else (True, "SKIPPED-BY-CASE"))
    okg, eg = xar_validate_go(f_go)
    oke, ee = xar_st_check_erl_str(td, al_at(rv, 5))
    xar_safe_unlink(f_py)
    xar_safe_unlink(f_js)
    xar_safe_unlink(f_ts)
    xar_safe_unlink(f_rs)
    xar_safe_unlink(f_go)
    return ((
        (
            (((oke if al_truthy(okg) else None) if al_truthy(okr) else None) if al_truthy(okt) else None)
            if al_truthy(okj)
            else None
        )
        if al_truthy(okp)
        else None
    ), (tag + ": py=" + xar_okstr(okp, ep) + " js=" + xar_okstr(okj, ej) + " ts=" + xar_okstr(okt, et) + " rs=" + xar_okstr(okr, er) + " go=" + xar_okstr(okg, eg) + " erl=" + xar_okstr(oke, ee)))

# Assert that the rendered views of the bar-escaped slash struct/ADT reproducer name the right
# struct record, enum and variants on every target (AdvRev-B R1 regression).
def xar_st_w8_slash_adt_ok(rv):
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            xar_has_all(
                                                al_at(rv, 6),
                                                "(struct |S/a| (x i64))",
                                                "(data |D/a| (|V/a| (y i64)) (|W/a| (z i64)))",
                                                "(|make-S/a| 10)"
                                            )
                                            if (not al_truthy(xar_str_contains_p(al_at(rv, 5), "{a, Y}")))
                                            else None
                                        )
                                        if (not al_truthy(xar_str_contains_p(al_at(rv, 5), "#s__a{")))
                                        else None
                                    )
                                    if al_truthy(xar_has_all(
                                        al_at(rv, 5),
                                        "-record(s_div_a, {x})",
                                        "#s_div_a{x = X}",
                                        "{v_div_a, Y}",
                                        "{w_div_a, Z}",
                                        "make_s_div_a(10)"
                                    ))
                                    else None
                                )
                                if al_truthy(xar_has_all(al_at(rv, 4), "type SDivA struct", "type VDivA struct", "type WDivA struct"))
                                else None
                            )
                            if (not al_truthy(xar_str_contains_p(al_at(rv, 3), "SDivA(x)")))
                            else None
                        )
                        if (not al_truthy(xar_str_contains_p(al_at(rv, 3), "VDivDDivA")))
                        else None
                    )
                    if al_truthy(xar_has_all(
                        al_at(rv, 3),
                        "pub struct SDivA",
                        "pub enum DDivA",
                        "pub fn make_s_div_a",
                        "SDivA { x }",
                        "DDivA::VDivA(y)",
                        "DDivA::WDivA(z)"
                    ))
                    else None
                )
                if al_truthy(xar_has_all(al_at(rv, 2), "export interface SDivA", "export type DDivA =", "tag: \"WDivA\""))
                else None
            )
            if al_truthy(xar_has_all(al_at(rv, 1), "class SDivA", "tag: \"VDivA\"", "tag: \"WDivA\""))
            else None
        )
        if al_truthy(xar_has_all(al_at(rv, 0), "class SDivA:", "class VDivA:", "class WDivA:", "DDivA = VDivA | WDivA"))
        else None
    )

# Assert that top-level slash names coexisting with a same-named `(module m ...)` resolve to the
# top-level entity while genuine module members keep their module qualification (AdvRev-B R1b).
def xar_st_w8_slash_mod_ok(rv, rva):
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        al_bool((not al_truthy(xar_str_contains_p(al_at(rva, 5), "m__s_x"))))
                                        if al_truthy(xar_has_all(
                                            al_at(rva, 5),
                                            "m_div_s_x(#m_div_s{x = Val}) -> Val.",
                                            "m_div_s_x(make_m_div_s(6))",
                                            "m__foo()"
                                        ))
                                        else None
                                    )
                                    if (not al_truthy(xar_str_contains_p(al_at(rva, 3), "m::s_x")))
                                    else None
                                )
                                if al_truthy(xar_has_all(al_at(rva, 3), "m_div_s_x(make_m_div_s(6))", "m::foo()"))
                                else None
                            )
                            if (not al_truthy(xar_str_contains_p(al_at(rva, 0), "m__s_x")))
                            else None
                        )
                        if al_truthy(xar_has_all(al_at(rva, 0), "m_div_s_p(make_m_div_s(5))", "m_div_s_x(make_m_div_s(6))", "m__foo()"))
                        else None
                    )
                    if al_truthy(xar_has_all(al_at(rv, 5), "-record(m_div_s, {x})", "#m_div_s{x = X}", "{m_div_v, Y}", "m__foo()"))
                    else None
                )
                if (not al_truthy(xar_str_contains_p(al_at(rv, 3), "MDivMDivD")))
                else None
            )
            if al_truthy(xar_has_all(al_at(rv, 3), "pub struct MDivS", "MDivD::MDivV", "m::foo()"))
            else None
        )
        if al_truthy(xar_has_all(al_at(rv, 0), "class M__MyStruct:", "class MDivS:", "m__foo()"))
        else None
    )

# Rust `make-<struct>` constructors are synthesized rather than declared, so they must pass through the same
# injective mangling as source names: two structs differing only in `-` vs `_`, and a user `make_x` def beside
# `(struct x ...)`, must render as distinct `pub fn`s that `rustc` accepts (W8-Rev-BugTools-Merge R3).
# !caps: (!io !fs !exec !try)
def xar_st_w8_ctor_mangle(td):
    s4 = ("(struct a-b (x i64))\n" + "(struct a_b (y i64))\n" + "(def main () -> i64 42)\n")
    s5 = ("(struct point (x i64))\n" + "(def make_point () -> i64 1)\n" + "(def main () -> i64 (make_point))\n")
    p4 = xar_parse_lisp(s4)
    p5 = xar_parse_lisp(s5)
    if ((head(p4) is None) or (head(p5) is None)):
        return [None, "parse error in w8 ctor-mangle case"]
    else:
        r4 = xar_st_m_rs(s4, tail(p4), "rust", None)
        r5 = xar_st_m_rs(s5, tail(p5), "rust", None)
        f4 = xar_path_join(td, "w8_ctor4.rs")
        f5 = xar_path_join(td, "w8_ctor5.rs")
        write_file(f4, r4)
        write_file(f5, r5)
        ok4, e4 = xar_validate_rust(f4, td)
        ok5, e5 = xar_validate_rust(f5, td)
        xar_safe_unlink(f4)
        xar_safe_unlink(f5)
        names_ok = (
            xar_has_all(r5, "pub fn make_point_2(x: i64) -> Point", "pub fn make_point() -> i64")
            if al_truthy(xar_has_all(r4, "pub fn make_a_b(x: i64) -> AB", "pub fn make_a_b_2(y: i64) -> AB2"))
            else None
        )
        ok = ((names_ok if al_truthy(ok5) else None) if al_truthy(ok4) else None)
        return [
            ok,
            (xar_st_m_okstrs("ctor-dash-underscore"(ok4, e4), "ctor-vs-userdef"(ok5, e5)) + " distinct_names=" + xar_st_m_tf(names_ok))
        ]

# Verify bar-escaped slash type/struct names across all 7 targets plus module-qualified types and compact `|->|` return types.
# !caps: (!io !fs !exec !try)
def xar_st_w8_bug_render(td):
    s1 = "(type |T/a| (? i64))\n(struct |S/a| (x i64))\n(def main () -> i64 42)\n"
    s1m = ("(module m\n" + "  (export MyStruct)\n" + "  (struct MyStruct (v i64)))\n" + "(import m)\n" + "(type |m/a| (? i64))\n" + "(def take-s ((s m/MyStruct)) -> i64 1)\n" + "(def main () -> i64 42)\n")
    s2 = ("(type (map-get a) (list a))\n" + "(def f ((x (map-get i64))) |->| (map-get i64) x)\n" + "(def g () -> (fn ((map-get i64)) (map-get i64))\n" + "  (lambda ((x (map-get i64))) |->| (map-get i64) x))\n" + "(def main () -> i64 (car (f (list 42))))\n")
    s3 = ("(struct |S/a| (x i64))\n" + "(data |D/a| (|V/a| (y i64)) (|W/a| (z i64)))\n" + "(def f ((s |S/a|) (d |D/a|)) -> i64\n" + "  (+ (match s ((|S/a| x) x))\n" + "     (match d ((|V/a| y) y) ((|W/a| z) z))))\n" + "(def main () -> i64 (f (|make-S/a| 10) (|W/a| 20)))\n")
    s3m = ("(module m\n" + "  (export MyStruct foo)\n" + "  (struct MyStruct (v i64))\n" + "  (def foo () -> i64 7))\n" + "(import m)\n" + "(struct |m/s| (x i64))\n" + "(data |m/D| (|m/V| (y i64)))\n" + "(def use-m ((s |m/s|) (d |m/D|)) -> i64\n" + "  (+ (match s ((|m/s| x) x)) (match d ((|m/V| y) y)) (m/foo)))\n" + "(def main () -> i64 (use-m (|make-m/s| 1) (|m/V| 3)))\n")
    s3a = ("(struct |m/s| (x i64))\n" + "(module m\n" + "  (export foo)\n" + "  (def foo () -> i64 7))\n" + "(import m)\n" + "(def g () -> i64 (if (|m/s-p| (|make-m/s| 5)) (|m/s-x| (|make-m/s| 6)) (m/foo)))\n" + "(def main () -> i64 (g))\n")
    p1 = xar_parse_lisp(s1)
    p1m = xar_parse_lisp(s1m)
    p2 = xar_parse_lisp(s2)
    p3 = xar_parse_lisp(s3)
    p3m = xar_parse_lisp(s3m)
    p3a = xar_parse_lisp(s3a)
    if ((head(p1) is None) or
        (head(p1m) is None) or
        (head(p2) is None) or
        (head(p3) is None) or
        (head(p3m) is None) or
        (head(p3a) is None)):
        return xar_st_report("w8-bug-render", None, "parse error in w8-bug-render self-test")
    else:
        return xar_st_m_render_src(s1, tail(p1), r1_py("py")(r1_js("js"), r1_ts("ts"), r1_rs("rust"), r1_go("go"), r1_er("erl")), xar_st_m_render_src(s1m, tail(p1m), r1m_py("py")(r1m_ts("ts"), r1m_rs("rust"), r1m_go("go")), (
            lambda r2_cmp:
                (
                    lambda f_py, f_js, f_ts, f_rs, f_go, fm_ts, fm_rs, fm_go:
                        (write_file(f_py, r1_py), write_file(f_js, r1_js), write_file(f_ts, r1_ts), write_file(f_rs, r1_rs), write_file(f_go, r1_go), write_file(fm_ts, r1m_ts), write_file(fm_rs, r1m_rs), write_file(fm_go, r1m_go), (
                            lambda okp, ep:
                                (
                                    lambda okj, ej:
                                        (
                                            lambda okt, et:
                                                (
                                                    lambda okr, er:
                                                        (
                                                            lambda okg, eg:
                                                                (
                                                                    lambda oke, ee:
                                                                        (
                                                                            lambda okmt, emt:
                                                                                (
                                                                                    lambda okmr, emr:
                                                                                        (
                                                                                            lambda okmg, emg:
                                                                                                (xar_safe_unlink(f_py), xar_safe_unlink(f_js), xar_safe_unlink(f_ts), xar_safe_unlink(f_rs), xar_safe_unlink(f_go), xar_safe_unlink(fm_ts), xar_safe_unlink(fm_rs), xar_safe_unlink(fm_go), (
                                                                                                    lambda rv3:
                                                                                                        (
                                                                                                            lambda rv3m:
                                                                                                                (
                                                                                                                    lambda rv3a:
                                                                                                                        (
                                                                                                                            lambda ok3, e3:
                                                                                                                                (
                                                                                                                                    lambda ok3m, e3m:
                                                                                                                                        (
                                                                                                                                            lambda ok3a, e3a:
                                                                                                                                                (
                                                                                                                                                    lambda t1_ok:
                                                                                                                                                        (
                                                                                                                                                            lambda tm_ok:
                                                                                                                                                                (
                                                                                                                                                                    lambda c2_ok:
                                                                                                                                                                        (
                                                                                                                                                                            lambda sa_ok:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda sm_ok:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda cm:
                                                                                                                                                                                                (
                                                                                                                                                                                                    lambda cm_ok:
                                                                                                                                                                                                        (
                                                                                                                                                                                                            lambda all_ok:
                                                                                                                                                                                                                xar_st_report("w8-bug-render", all_ok, (
                                                                                                                                                                                                                    "bar-escaped slash types, slash struct/ADT match patterns, slash-vs-module names across all 7 targets, compact |->| def/lambda and injectively mangled synthesized Rust make-* constructors ok"
                                                                                                                                                                                                                    if al_truthy(all_ok)
                                                                                                                                                                                                                    else (xar_st_m_okstrs("py"(okp, ep), "js"(okj, ej), "ts"(okt, et), "rs"(okr, er), "go"(okg, eg), "erl"(oke, ee), "mts"(okmt, emt), "mrs"(okmr, emr), "mgo"(okmg, emg)) + xar_st_m_flags("t1"(t1_ok), "tm"(tm_ok), "c2"(c2_ok)) + " [" + e3 + "] [" + e3m + "] [" + e3a + "]" + xar_st_m_flags("sa"(sa_ok), "sm"(sm_ok)) + " [" + al_at(cm, 1) + "]")
                                                                                                                                                                                                                ))
                                                                                                                                                                                                        )((
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        ((cm_ok if al_truthy(sm_ok) else None) if al_truthy(sa_ok) else None)
                                                                                                                                                                                                                                                                        if al_truthy(ok3a)
                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                    if al_truthy(ok3m)
                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                if al_truthy(ok3)
                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                            if al_truthy(c2_ok)
                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                        if al_truthy(tm_ok)
                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                    if al_truthy(t1_ok)
                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                if al_truthy(okmg)
                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                            if al_truthy(okmr)
                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                        if al_truthy(okmt)
                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                    if al_truthy(oke)
                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                if al_truthy(okg)
                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                            if al_truthy(okr)
                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                        if al_truthy(okt)
                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                    if al_truthy(okj)
                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                )
                                                                                                                                                                                                                if al_truthy(okp)
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            ))
                                                                                                                                                                                                )(al_at(cm, 0))
                                                                                                                                                                                        )(xar_st_w8_ctor_mangle(td))
                                                                                                                                                                                )(xar_st_w8_slash_mod_ok(rv3m, rv3a))
                                                                                                                                                                        )(xar_st_w8_slash_adt_ok(rv3))
                                                                                                                                                                )(xar_st_m_chk(r2_cmp, _has(
                                                                                                                                                                        "(def f ((x (map-get i64))) |->| (map-get i64) x)",
                                                                                                                                                                        "(lambda ((x (map-get i64))) |->| (map-get i64) x)"
                                                                                                                                                                    ), _no("(get i64)")))
                                                                                                                                                        )((
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        xar_has_all(r1m_go, "type MDivA =", "M__MyStruct")
                                                                                                                                                                        if al_truthy(xar_has_all(r1m_rs, "pub type MDivA =", "m::MyStruct"))
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(xar_has_all(r1m_ts, "export type MDivA =", "m.MyStruct"))
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(xar_has_all(r1m_py, "type MDivA =", "M__MyStruct"))
                                                                                                                                                                else None
                                                                                                                                                            ))
                                                                                                                                                )((
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            al_bool((not al_truthy(xar_str_contains_p(r1_py, "t.TDivA")))) and
                                                                                                                                                                            (
                                                                                                                                                                                al_bool((not al_truthy(xar_str_contains_p(r1_rs, "t::TDivA")))) and
                                                                                                                                                                                al_bool((not al_truthy(xar_str_contains_p(r1_go, "t.TDivA"))))
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(xar_has_all(r1_go, "type TDivA =", "type SDivA struct"))
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(xar_has_all(r1_rs, "pub type TDivA =", "pub struct SDivA"))
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(xar_has_all(r1_ts, "export type TDivA =", "export interface SDivA"))
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(xar_has_all(r1_js, "TDivA", "class SDivA"))
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(xar_has_all(r1_py, "type TDivA =", "class SDivA:"))
                                                                                                                                                        else None
                                                                                                                                                    ))
                                                                                                                                        )(*(xar_st_validate_all7(td, "w8_s3a", rv3a, None)))
                                                                                                                                )(*(xar_st_validate_all7(td, "w8_s3m", rv3m, True)))
                                                                                                                        )(*(xar_st_validate_all7(td, "w8_s3", rv3, True)))
                                                                                                                )(xar_st_render_all7(s3a, tail(p3a)))
                                                                                                        )(xar_st_render_all7(s3m, tail(p3m)))
                                                                                                )(xar_st_render_all7(s3, tail(p3))))[-1]
                                                                                        )(*(xar_validate_go(fm_go)))
                                                                                )(*(xar_validate_rust(fm_rs, td)))
                                                                        )(*(xar_validate_ts(fm_ts)))
                                                                )(*(xar_st_check_erl_str(td, r1_er)))
                                                        )(*(xar_validate_go(f_go)))
                                                )(*(xar_validate_rust(f_rs, td)))
                                        )(*(xar_validate_ts(f_ts)))
                                )(*(xar_validate_js(f_js)))
                        )(*(xar_validate_py(f_py))))[-1]
                )(xar_path_join(td, "w8_r1.py"), xar_path_join(td, "w8_r1.js"), xar_path_join(td, "w8_r1.ts"), xar_path_join(td, "w8_r1.rs"), xar_path_join(td, "w8_r1.go"), xar_path_join(td, "w8_r1m.ts"), xar_path_join(td, "w8_r1m.rs"), xar_path_join(td, "w8_r1m.go"))
        )(xar_st_m_rcmp_src(s2, tail(p2), None))))

# Alien source exercising every Wave-T9A typing form: closed unions `(or T1 T2 ...)` (bare, nested,
# generic, and inside `list`/`fn`/`pid`), typed actor handles `(pid M)`, and typed plus untyped
# `&rest` variadics.
def xar_st_t9a_src():
    return ("(type IntOrStr (or i64 str))\n" + "(type IntWorker (pid i64))\n" + "(type (OrFirst a) (or a i64))\n" + "(type (PidOf a) (pid a))\n" + "(type UnionList (list (or i64 str)))\n" + "(type UnionFn (fn ((or i64 str)) (or i64 str)))\n" + "(type SymOrStr (or sym str))\n" + "(def t9a-tag ((x (or i64 str))) -> str\n" + "  (if (stringp x) \"str\" \"int\"))\n" + "(def t9a-echo-pid ((p (pid i64))) -> (pid i64) p)\n" + "(def t9a-pid-ok ((p (pid (or i64 str)))) -> bool\n" + "  (pidp p))\n" + "(def t9a-union-len ((xs (list (or i64 str)))) -> i64\n" + "  (len xs))\n" + "(def t9a-count-rest ((a i64) &rest (xs (list i64))) -> i64\n" + "  (+ a (len xs)))\n" + "(def t9a-str-rest (&rest (ss (list str))) -> i64\n" + "  (len ss))\n" + "(def t9a-plain-rest ((a i64) &rest xs) -> i64\n" + "  (+ a (len xs)))\n" + "(def (t9a-first-or a) ((x (or a i64))) -> (or a i64) x)\n" + "(def t9a-demo () -> i64\n" + "  (+ (+ (t9a-count-rest 1 2 3 4) (t9a-str-rest \"a\" \"b\"))\n" + "     (+ (+ (t9a-union-len (list 1 \"x\" 2)) (len (t9a-tag 7)))\n" + "        (t9a-plain-rest 5 7 8))))\n")

# Fully typed Wave-T9A source whose Rust view is self-contained, so `rustc` can type-check the
# rendered `AlienVal` union, `Pid<M>` handle, and `Vec<T>` variadic signatures for real.
def xar_st_t9a_rs_src():
    return ("(type IntOrStr (or i64 str))\n" + "(type IntWorker (pid i64))\n" + "(type (PidOf a) (pid a))\n" + "(type (OrFirst a) (or a i64))\n" + "(type Nested (or i64 (or str bool)))\n" + "(def t9a-rs-pid ((p (pid i64))) -> (pid i64) p)\n" + "(def t9a-rs-union ((x (or i64 str))) -> (or i64 str) x)\n" + "(def t9a-rs-rest ((a i64) &rest (xs (list i64))) -> i64 a)\n" + "(def t9a-rs-call () -> i64 (+ (t9a-rs-rest 1 2 3 4) (t9a-rs-rest 5)))\n")

# Host-view shim supplying the ambient `Pid<M>` handle and `AlienVal` closed-union value the Rust
# view is written against (the Rust target is a view over the host's value type, as `Val` already is).
def xar_st_t9a_rs_shim():
    return ("use core::marker::PhantomData;\n" + "#[derive(Debug, Clone, Copy, PartialEq, Eq)]\n" + "pub struct Pid<M>(pub i64, pub PhantomData<M>);\n" + "#[derive(Debug, Clone, PartialEq)]\n" + "pub struct AlienVal<T>(pub i64, pub PhantomData<T>);\n")

# Python/JavaScript definitions for the Alien predicates the Wave-T9A source narrows unions with, so
# the rendered views run end to end under python3 and node.
def xar_st_t9a_py_tail():
    return ("def stringp(x): return isinstance(x, str)\n" + "def pidp(x): return isinstance(x, int)\n" + "print(t9a_demo())\n")

# Node tail defining the same narrowing predicates before invoking the rendered demo.
def xar_st_t9a_js_tail():
    return ("const stringp = (x) => typeof x === \"string\";\n" + "const pidp = (x) => typeof x === \"bigint\";\n" + "console.log(String(t9aDemo()));\n")

# Assert the Python view renders unions as PEP 604 alternatives, typed actors as `Pid[M]`, and typed
# `&rest` as a per-element `*xs: T` variadic (never the old `_rest` placeholder parameter).
def xar_st_t9a_py_ok(py):
    return xar_st_m_chk(py, _has(
        "type IntOrStr = int | str",
        "type IntWorker = Pid[int]",
        "type OrFirst[A] = A | int",
        "type PidOf[A] = Pid[A]",
        "type UnionList = list[int | str]",
        "type SymOrStr = str",
        "def t9a_tag(x: int | str) -> str:",
        "def t9a_echo_pid(p: Pid[int]) -> Pid[int]:",
        "def t9a_pid_ok(p: Pid[int | str]) -> bool:",
        "def t9a_count_rest(a: int, *xs: int) -> int:",
        "def t9a_str_rest(*ss: str) -> int:",
        "def t9a_plain_rest(a: int, *xs) -> int:",
        "def t9a_first_or[A](x: A | int) -> A | int:"
    ), _no(", _rest", "Or["))

# Assert the JSDoc view spells unions as parenthesized alternatives, typed actors as `Pid<M>`, and
# variadics with the native `...xs` rest form.
def xar_st_t9a_js_ok(js):
    return xar_st_m_chk(js, _has(
        "@typedef {(bigint | string)} IntOrStr",
        "@typedef {Pid<bigint>} IntWorker",
        "@typedef {Pid<A>} PidOf",
        "@param {(bigint | string)} x",
        "@param {Pid<bigint>} p",
        "function t9aCountRest(a, ...xs)",
        "@param {...bigint} xs",
        "function t9aStrRest(...ss)",
        "function t9aPlainRest(a, ...xs)"
    ), _no(", _rest"))

# Assert the TypeScript view renders unions as `T1 | T2` (parenthesized inside array element
# position), typed actors as `Pid<M>`, and typed `&rest` as `...xs: readonly T[]`.
def xar_st_t9a_ts_ok(ts):
    return xar_st_m_chk(ts, _has(
        "export type IntOrStr = bigint | string;",
        "export type IntWorker = Pid<bigint>;",
        "export type OrFirst<A> = A | bigint;",
        "export type PidOf<A> = Pid<A>;",
        "export type UnionList = readonly (bigint | string)[];",
        "export type UnionFn = ((a0: bigint | string) => bigint | string);",
        "export type SymOrStr = string;",
        "export function t9aTag(x: bigint | string): string {",
        "export function t9aPidOk(p: Pid<bigint | string>): boolean {",
        "export function t9aCountRest(a: bigint, ...xs: readonly bigint[]): bigint {",
        "export function t9aStrRest(...ss: readonly string[]): bigint {",
        "export function t9aPlainRest(a: bigint, ...xs: readonly unknown[]): bigint {"
    ), _no(", _rest"))

# Assert the Rust view renders unions as a commented `AlienVal`, typed actors as `Pid<M>`, and typed
# `&rest` as an owned `Vec<T>` tail.
def xar_st_t9a_rs_ok(rs):
    return xar_has_all(
        rs,
        "pub type IntOrStr = AlienVal<(i64, String)>;",
        "pub type IntWorker = Pid<i64>;",
        "pub type OrFirst<A> = AlienVal<(A, i64)>;",
        "pub type PidOf<A> = Pid<A>;",
        "pub type UnionList = Vec<AlienVal<(i64, String)>>;",
        "pub type SymOrStr = AlienVal<(Symbol, String)>;",
        "pub fn t9a_pid_ok(p: Pid<AlienVal<(i64, String)>>) -> bool {",
        "pub fn t9a_count_rest(a: i64, xs: Vec<i64>) -> i64 {",
        "pub fn t9a_str_rest(ss: Vec<String>) -> i64 {"
    )

# Assert the Go view documents unions in an `any` comment, instantiates the generic `AlPid[M]`
# handle, and emits native `xs ...T` variadics.
def xar_st_t9a_go_ok(go_out):
    return xar_st_m_chk(go_out, _has(
        "type AlPid[M any] any",
        "type IntOrStr = any /* int64 | string */",
        "type IntWorker = AlPid[int64]",
        "type OrFirst[A any] = any /* A | int64 */",
        "type PidOf[A any] = AlPid[A]",
        "type UnionList = []any /* int64 | string */",
        "type SymOrStr = any /* AlSym | string */",
        "func t9aPidOk(p AlPid[any /* int64 | string */]) bool {",
        "func t9aCountRest(a int64, xs ...int64) int64 {",
        "func t9aStrRest(ss ...string) int64 {",
        "func t9aPlainRest(a int64, xs ...any) int64 {"
    ), _no("type AlPid any"))

# Assert the Erlang view emits real `-type` attributes for unions, erases the message type of
# `(pid M)` to `pid()`, and packs a variadic tail into the single list argument its arity declares.
def xar_st_t9a_erl_ok(erl_out):
    return xar_st_m_chk(erl_out, _has(
        "-type intorstr() :: integer() | string().",
        "-type intworker() :: pid().",
        "-type orfirst(A) :: A | integer().",
        "-type pidof(_A) :: pid().",
        "-type unionlist() :: list(integer() | string()).",
        "-type unionfn() :: fun((integer() | string()) -> integer() | string()).",
        "-type symorstr() :: atom() | string().",
        "t9a_count_rest/2",
        "t9a_str_rest/1",
        "% -spec t9a_count_rest(integer(), list(integer())) -> integer().",
        "% -spec t9a_echo_pid(pid()) -> pid().",
        "t9a_count_rest(1, [2, 3, 4])",
        "t9a_str_rest([\"a\", \"b\"])",
        "t9a_plain_rest(5, [7, 8])"
    ), _no("pid(integer())", "%% -type intorstr"))

# Extra Alien source pinning the two Wave-T9A spellings the shared fixture never reaches in the
# C++20 view: the untyped `pid` handle (`AlPid<>`) and a nested union, which flattens into one
# comment because C++ block comments do not nest.
def xar_st_t9a_cpp_extra_src():
    return ("(type AnyWorker pid)\n" + "(type Nested (or i64 (or str bool)))\n" + "(def t9a-cpp-any-pid ((p pid)) -> pid p)\n" + "(def t9a-cpp-nested ((x (or i64 (or str bool)))) -> (or i64 (or str bool)) x)\n")

# Assert the C++20 view spells closed unions as an `AlVal` value plus an alternatives comment,
# typed actors as the generic `AlPid<M>` handle, and a typed `&rest` tail as one
# `const std::vector<T>&` parameter the call site fills with a braced list.
def xar_st_t9a_cpp_ok(cpp_out, cpp_x):
    return (
        xar_has_all(
            cpp_x,
            "using AnyWorker = AlPid<>;",
            "using Nested = AlVal /* int64_t | std::string | bool */;",
            "[[nodiscard]] AlPid<> t9a_cpp_any_pid(AlPid<> p) {"
        )
        if al_truthy(xar_st_m_chk(cpp_out, _has(
            "template <typename M = void>\nstruct AlPid {",
            "using IntOrStr = AlVal /* int64_t | std::string */;",
            "using IntWorker = AlPid<int64_t>;",
            "template <typename A = AlVal>\nusing OrFirst = AlVal /* A | int64_t */;",
            "template <typename A = AlVal>\nusing PidOf = AlPid<A>;",
            "using UnionList = std::vector<AlVal /* int64_t | std::string */>;",
            "using UnionFn = std::function<AlVal /* int64_t | std::string */(AlVal /* int64_t | std::string */)>;",
            "using SymOrStr = AlVal /* AlSym | std::string */;",
            "[[nodiscard]] std::string t9a_tag(AlVal /* int64_t | std::string */ x) {",
            "[[nodiscard]] AlPid<int64_t> t9a_echo_pid(AlPid<int64_t> p) {",
            "[[nodiscard]] bool t9a_pid_ok(AlPid<AlVal /* int64_t | std::string */> p) {",
            "al_is_pid(p)",
            "[[nodiscard]] int64_t t9a_count_rest(int64_t a, const std::vector<int64_t>& xs) {",
            "[[nodiscard]] int64_t t9a_str_rest(const std::vector<std::string>& ss) {",
            "[[nodiscard]] int64_t t9a_plain_rest(int64_t a, const std::vector<AlVal>& xs) {",
            "t9a_count_rest(int64_t{1}, {int64_t{2}, int64_t{3}, int64_t{4}})",
            "t9a_str_rest({\"a\", \"b\"})",
            "t9a_plain_rest(int64_t{5}, {int64_t{7}, int64_t{8}})"
        ), _no("Or<", ", _rest", "using AlPid = int64_t;")))
        else None
    )

# Assert both compact rewriters round-trip every Wave-T9A form verbatim and still re-read as Alien.
def xar_st_t9a_cmp_ok(cmp_src, cmp_ast):
    return (
        (
            (
                xar_has_all(
                    cmp_ast,
                    "(type intorstr (or i64 str))",
                    "(type intworker (pid i64))",
                    "(type (orfirst a) (or a i64))",
                    "&rest (xs (list i64))",
                    "(def t9a-str-rest (&rest (ss (list str))) -> i64",
                    "(def t9a-plain-rest ((a i64) &rest xs) -> i64"
                )
                if al_truthy(xar_has_all(
                    cmp_src,
                    "(type IntOrStr (or i64 str))",
                    "(type IntWorker (pid i64))",
                    "(type (OrFirst a) (or a i64))",
                    "(def t9a-pid-ok ((p (pid (or i64 str)))) -> bool",
                    "&rest (xs (list i64))",
                    "(def t9a-str-rest (&rest (ss (list str))) -> i64",
                    "(def t9a-plain-rest ((a i64) &rest xs) -> i64"
                ))
                else None
            )
            if (not (head(xar_parse_lisp(cmp_ast)) is None))
            else None
        )
        if (not (head(xar_parse_lisp(cmp_src)) is None))
        else None
    )

# Wave-T9A typing parity: closed unions `(or T1 T2 ...)`, typed actor handles `(pid M)`, and typed
# `&rest (xs (list T))` variadics rendered idiomatically across all 7 targets, with live python3 and
# node runs (`19`), Node TS stripping, `rustc`, `gofmt`, `erlc`, and compact round-trip checks.
# !caps: (!io !fs !exec)
def xar_st_t9a_types_all_langs(td):
    src = xar_st_t9a_src()
    rs_src = xar_st_t9a_rs_src()
    cx_src = xar_st_t9a_cpp_extra_src()
    pres = xar_parse_lisp(src)
    rs_pres = xar_parse_lisp(rs_src)
    cx_pres = xar_parse_lisp(cx_src)
    if ((head(pres) is None) or (head(rs_pres) is None) or (head(cx_pres) is None)):
        return xar_st_report("t9a-types-all-langs", None, "parse error in t9a-types-all-langs fixtures")
    else:
        forms = tail(pres)
        rs_forms = tail(rs_pres)
        cx_forms = tail(cx_pres)
        return xar_st_m_render_src(src, forms, py("py")(
            js("js"),
            ts("ts"),
            rs("rust"),
            go_out(_go),
            erl_out("erl"),
            cmp_src(_cmp_src),
            cmp_ast(_cmp)
        ), (
            lambda rs_live:
                (
                    lambda cpp_out:
                        (
                            lambda cpp_x:
                                xar_with_py_js_check(
                                    td,
                                    "t9aty",
                                    py,
                                    js,
                                    py_syn_ok,
                                    py_syn_err,
                                    js_syn_ok,
                                    js_syn_err,
                                    xar_st_m_with_val(td, (ts_ok(ts_err, "t9a_typing.ts", ts, "ts"))(
                                        go_ok(go_err, "t9a_typing.go", go_out, "go"),
                                        rs_ok(rs_err, "t9a_typing.rs", (xar_st_t9a_rs_shim() + rs_live), "rust"),
                                        erl_ok(erl_err, "alien_mod.erl", erl_out, "erl"),
                                        cpp_ok(cpp_err, "t9a_cpp.cpp", cpp_out, "cpp"),
                                        cppx_ok(cppx_err, "t9a_cpp_x.cpp", cpp_x, "cpp")
                                    ), (
                                        lambda nodeb:
                                            (
                                                lambda jr:
                                                    (
                                                        lambda py_run:
                                                            (
                                                                lambda js_run:
                                                                    (
                                                                        lambda py_chk:
                                                                            (
                                                                                lambda js_chk:
                                                                                    (
                                                                                        lambda ts_chk:
                                                                                            (
                                                                                                lambda rs_chk:
                                                                                                    (
                                                                                                        lambda go_chk:
                                                                                                            (
                                                                                                                lambda erl_chk:
                                                                                                                    (
                                                                                                                        lambda cmp_ok:
                                                                                                                            (
                                                                                                                                lambda cpp_chk:
                                                                                                                                    (
                                                                                                                                        lambda ok:
                                                                                                                                            xar_st_report("t9a-types-all-langs", ok, (
                                                                                                                                                "closed unions, typed (pid M) actors and typed &rest across all 8 targets + py/js run=19 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact ok"
                                                                                                                                                if al_truthy(ok)
                                                                                                                                                else (xar_st_m_okstrs("py-syn"(py_syn_ok, py_syn_err), "js-syn"(js_syn_ok, js_syn_err), "ts"(ts_ok, ts_err), "go"(go_ok, go_err), "rs"(rs_ok, rs_err), "erl"(erl_ok, erl_err), "cpp"(cpp_ok, cpp_err), "cppx"(cppx_ok, cppx_err)) + " py-run=" + xar_st_m_tf(py_run) + " js-run=" + ("t" if al_truthy(js_run) else ("nil(" + head(tail(jr)) + "|" + nth(2, jr) + ")")) + xar_st_m_flags("py"(py_chk), "js"(js_chk), "ts-c"(ts_chk), "rs-c"(rs_chk), "go-c"(go_chk), "erl-c"(erl_chk), "cpp-c"(cpp_chk), "cmp"(cmp_ok)))
                                                                                                                                            ))
                                                                                                                                    )((
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            (
                                                                                                                                                                                (
                                                                                                                                                                                    (
                                                                                                                                                                                        (
                                                                                                                                                                                            (
                                                                                                                                                                                                (
                                                                                                                                                                                                    ((cmp_ok if al_truthy(cpp_chk) else None) if al_truthy(erl_chk) else None)
                                                                                                                                                                                                    if al_truthy(go_chk)
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(rs_chk)
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(ts_chk)
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(js_chk)
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if al_truthy(py_chk)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(js_run)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(py_run)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(cppx_ok)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(cpp_ok)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(erl_ok)
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(rs_ok)
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(go_ok)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(ts_ok)
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(js_syn_ok)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(py_syn_ok)
                                                                                                                                            else None
                                                                                                                                        ))
                                                                                                                            )(xar_st_t9a_cpp_ok(cpp_out, cpp_x))
                                                                                                                    )(xar_st_t9a_cmp_ok(cmp_src, cmp_ast))
                                                                                                            )(xar_st_t9a_erl_ok(erl_out))
                                                                                                    )(xar_st_t9a_go_ok(go_out))
                                                                                            )((
                                                                                                    xar_has_all(
                                                                                                        rs_live,
                                                                                                        "pub type Nested = AlienVal<(i64, String, bool)>;",
                                                                                                        "pub fn t9a_rs_union(x: AlienVal<(i64, String)>) -> AlienVal<(i64, String)> {",
                                                                                                        "pub fn t9a_rs_pid(p: Pid<i64>) -> Pid<i64> {",
                                                                                                        "pub fn t9a_rs_rest(a: i64, xs: Vec<i64>) -> i64 {",
                                                                                                        "(t9a_rs_rest(1, vec![2, 3, 4]) + t9a_rs_rest(5, vec![]))"
                                                                                                    )
                                                                                                    if al_truthy(xar_st_t9a_rs_ok(rs))
                                                                                                    else None
                                                                                                ))
                                                                                    )(xar_st_t9a_ts_ok(ts))
                                                                            )(xar_st_t9a_js_ok(js))
                                                                    )(xar_st_t9a_py_ok(py))
                                                            )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), "19")))
                                                    )(xar_st_run_py(td, "t9a-types python", py, xar_st_t9a_py_tail(), "19"))
                                            )((
                                                    (xar_skip("node", "t9a-types node", (td + "/x")), [0, "19", ""])[-1]
                                                    if al_equal(nodeb, "")
                                                    else sys_exec([nodeb, "-"], (js + "\n" + xar_st_t9a_js_tail()))
                                                ))
                                    )(xar_which_cached("node", td)))
                                )
                        )(xar_st_m_rs(cx_src, cx_forms, "cpp", None))
                )(xar_st_m_rs(src, forms, "cpp", None))
        )(xar_st_m_rs(rs_src, rs_forms, "rust", None)))

# Write one rendered C++20 test program to a temporary `.cpp` file, syntax-check via `g++ -std=c++20 -fsyntax-only`, and unlink it.
# !caps: (!io !fs !exec)
def xar_st_cpp_check_one(td, stem, src_cpp):
    return xar_st_m_with_val(td, (ok(err, (stem + ".cpp"), src_cpp, "cpp"))(), (ok, err))

# Self-test verifying the C++20 renderer across `cpp`/`c++`/`cxx` aliases, namespaces, structs, `std::variant` ADTs,
# `std::optional`, `std::get_if` matching, infix/bitwise ops, `sexp(...)` GPU AST literals, docblocks, and `g++ -std=c++20`.
# !caps: (!io !fs !exec)
def xar_st_cpp(td):
    norm_ok = (
        al_equal(xar_norm_lang("cpp"), "cpp") and
        (
            al_equal(xar_norm_lang("c++"), "cpp") and
            (al_equal(xar_norm_lang("cxx"), "cpp") and al_equal(xar_norm_lang("C++"), "cpp"))
        )
    )
    rich_src = (";;; ============================================================================\n" + ";;; Section 1: Banner comment should NOT attach as docblock\n" + ";;; ============================================================================\n" + "(def no-banner-doc ((x i64)) -> i64 x)\n\n" + ";; Detached comment before blank line.\n\n" + "(def detached-doc ((x i64)) -> i64 x)\n\n" + ";; Core GPU and ADT module.\n" + "(module adt.core\n" + "  ;; Generic option sum type.\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  ;; Recursive integer list.\n" + "  (data IntList (Nil) (Cons (head i64) (tail IntList)))\n" + "  ;; Shape ADT via deftype.\n" + "  (deftype Shape (Circle (r f64)) (Rect (w f64) (h f64)))\n" + "  ;; Boxed value struct.\n" + "  (struct (Box a) (val a))\n" + "  ;; Self-recursive node struct.\n" + "  (defstruct Node (id i64) (next Node))\n" + "  ;; Unwraps positive option values.\n" + "  ;; Falls back when None or non-positive.\n" + "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n" + "    (decreases fb)\n" + "    (match opt\n" + "      (None fb)\n" + "      ((Some v) :when (> v 0) v)\n" + "      ((Some _) fb)))\n" + "  ;; Optional lookup returning (? i64).\n" + "  (def safe-div ((a i64) (b i64)) -> (? i64)\n" + "    (if (= b 0) nil (/ a b)))\n" + "  ;; Bitwise and arithmetic helper.\n" + "  (def bit-mix ((a i64) (b i64)) -> i64\n" + "    (let* ((lo (fxand a 255))\n" + "           (hi (fxshl (fxor b 1) 4))\n" + "           (sh (fxshr hi 2))\n" + "           (xr (fxxor lo sh)))\n" + "      (+ (mod xr 97) (- a b))))\n" + "  ;; Computes grid dimensions as typed vector.\n" + "  (def launch-grid ((n i64) (bs i64)) -> (list i64)\n" + "    (list (/ (+ n (- bs 1)) bs) 1 1))\n" + "  ;; Pure macro inside module.\n" + "  (defmacro when-ok (c &rest body)\n" + "    `(if ,c (progn ,@body) nil)))\n\n" + "(import adt.core :as adt)\n\n" + ";; Mutual recursion forward-declaration test.\n" + "(def is-even ((n i64)) -> bool (if (= n 0) t (is-odd (- n 1))))\n" + "(def is-odd ((n i64)) -> bool (if (= n 0) nil (is-even (- n 1))))\n\n" + ";; Keyword mangling + effects + lambda + quoted GPU kernel AST.\n" + "(def foo-bar ((class i64) (template i64) (operator i64) (and i64)) -> i64 !io\n" + "  (let ((f (lambda (x) (+ x 1))))\n" + "    (progn\n" + "      (print (str (funcall f class)))\n" + "      (+ class template operator and))))\n" + "(def foo_bar (x) x)\n" + "(def gpu-kernel-ast () -> any\n" + "  '(def-kernel axpy\n" + "     ((alpha f32) (x (slice f32 global)) (out (slice f32 global mut)) (n i32))\n" + "     (:block (32 1 1))\n" + "     (let ((idx i64 (tid-x)))\n" + "       (if (< idx (cast i64 n))\n" + "         (put! out idx (* alpha (at x idx)))))))\n" + ";; Global entrypoint renamed safely away from C++ int ::main.\n" + "(def main () -> i64\n" + "  (let* (((opt (adt/Option i64)) (adt/Some (adt/box-val (adt/make-box 42))))\n" + "         ((v i64) (adt/unwrap-pos opt 0))\n" + "         (d (adt/safe-div v 2))\n" + "         (raw \"a\\nb\\t\\\"" + bytes_byte(255) + bytes_byte(128) + "ok\")\n" + "         (ast (gpu-kernel-ast)))\n" + "    (if (and (is-even 4) (!= v 0) (not (null d)) (not (null raw)) (not (null ast)))\n" + "      (+ v (adt/bit-mix 10 3))\n" + "      0)))\n")
    pres1 = xar_parse_lisp(xar_st_synthetic_src())
    pres2 = xar_parse_lisp(rich_src)
    if ((head(pres1) is None) or (head(pres2) is None)):
        return xar_st_report("cpp-renderer", None, "failed to parse cpp self-test sources")
    else:
        cpp_syn = xar_st_m_r(tail(pres1), "cpp", True)
        return xar_st_m_render_src(rich_src, tail(pres2), cpp_rich("cpp")(cpp_rich_ann("cpp", True)), (
            lambda ok1, err1:
                (
                    lambda ok2, err2:
                        (
                            lambda ok3, err3:
                                (
                                    lambda syn_chk:
                                        (
                                            lambda rich_chk:
                                                (
                                                    lambda doc_chk:
                                                        (
                                                            lambda ann_chk:
                                                                (
                                                                    lambda all_ok:
                                                                        xar_st_report("cpp-renderer", all_ok, (
                                                                            ("g++ -std=c++20=" + xar_st_m_tf(ok1) + "/" + xar_st_m_tf(ok2) + "/" + xar_st_m_tf(ok3) + ", cpp/c++/cxx norm, namespace/variant/optional/get_if/sexp/docblocks ok")
                                                                            if al_truthy(all_ok)
                                                                            else ("norm=" + xar_st_m_tf(norm_ok) + xar_st_m_flags("ok1"(ok1), "ok2"(ok2), "ok3"(ok3), "syn"(syn_chk), "rich"(rich_chk), "doc"(doc_chk), "ann"(ann_chk)) + " e1=" + err1 + " e2=" + err2 + " e3=" + err3)
                                                                        ))
                                                                )((
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        ((ann_chk if al_truthy(doc_chk) else None) if al_truthy(rich_chk) else None)
                                                                                        if al_truthy(syn_chk)
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(ok3)
                                                                                    else None
                                                                                )
                                                                                if al_truthy(ok2)
                                                                                else None
                                                                            )
                                                                            if al_truthy(ok1)
                                                                            else None
                                                                        )
                                                                        if al_truthy(norm_ok)
                                                                        else None
                                                                    ))
                                                        )(xar_str_contains_p(cpp_rich_ann, "// Alien: "))
                                                )(xar_has_all(
                                                        cpp_rich,
                                                        "/// Core GPU and ADT module.\nnamespace adt::core {",
                                                        "/// Generic option sum type.\ntemplate <typename A = AlVal>\nstruct None",
                                                        "/// Boxed value struct.\ntemplate <typename A = AlVal>\nstruct Box",
                                                        "/// Unwraps positive option values.\n/// Falls back when None or non-positive.\n[[nodiscard]] int64_t unwrap_pos("
                                                    ))
                                        )(xar_st_m_chk(cpp_rich, _has(
                                                "namespace adt::core {",
                                                "}  // namespace adt::core",
                                                "template <typename A = AlVal>\nstruct None {};",
                                                "template <typename A = AlVal>\nstruct Some {",
                                                "using Option = std::variant<None<A>, Some<A>>;",
                                                "using IntList = std::variant<Nil, Cons>;",
                                                "AlBox<IntList> tail;",
                                                "using Shape = std::variant<Circle, Rect>;",
                                                "AlBox<Node> next;",
                                                "std::optional<int64_t> safe_div(",
                                                "return std::nullopt;",
                                                "std::vector<int64_t> launch_grid(",
                                                "std::get_if<None<int64_t>>(&",
                                                "std::get_if<Some<int64_t>>(&",
                                                "// effects: !io",
                                                "[[nodiscard]] bool is_odd(int64_t n);",
                                                "class_",
                                                "template_",
                                                "operator_",
                                                "and_",
                                                "foo_bar(",
                                                "foo_bar_2(",
                                                "sexp(",
                                                "al_sym(\"def-kernel\")",
                                                "[=](auto x)",
                                                "int64_t main_()",
                                                "\\377\\200",
                                                "const auto ",
                                                "const int64_t "
                                            ), _no("/// Section 1:", "/// Detached comment")))
                                )(xar_has_all(
                                        cpp_syn,
                                        "// [Alien pure view (cpp)",
                                        "#include <cstdint>",
                                        "#include <variant>",
                                        "#include <optional>",
                                        "// Alien: ",
                                        "struct Pt {",
                                        "make_pt(",
                                        "switch (al_int(",
                                        "al_sym("
                                    ))
                        )(*(xar_st_cpp_check_one(td, "cpp_rich_ann", cpp_rich_ann)))
                )(*(xar_st_cpp_check_one(td, "cpp_rich", cpp_rich)))
        )(*(xar_st_cpp_check_one(td, "cpp_syn", cpp_syn))))

# Alien source pinning the Wave-T9A renderer fixes: a type alias on a `&rest` binder (H14), narrowed
# closed-union and nullable returns (H15), `&rest` lambdas packed at their call sites (H16), and
# `(or T nil)` / `(or nil T)` canonicalized to the nullable wrapper (H17).
def xar_st_t9a_fix_src():
    return ("(type T9afIds (list i64))\n" + "(type T9afNullI (or i64 nil))\n" + "(type T9afScalar (or i64 str))\n" + "(def t9af-head-alias ((a i64) &rest (xs T9afIds)) -> i64 (fx+ a (len xs)))\n" + "(def t9af-or-nil ((x (or i64 nil))) -> i64 (if (null x) 0 x))\n" + "(def t9af-nil-or ((x (or nil str))) -> i64 (if (null x) 0 (string-length x)))\n" + "(def t9af-alias-nil ((x T9afNullI)) -> i64 (if (null x) 7 x))\n" + "(def t9af-narrow ((x (or i64 str))) -> i64 (if (stringp x) (string-length x) x))\n" + "(def t9af-alias-narrow ((x T9afScalar)) -> i64 (if (numberp x) x 0))\n" + "(def t9af-opt-union ((x (? (or i64 str)))) -> i64\n" + "  (cond ((null x) -1) ((stringp x) (string-length x)) (t x)))\n" + "(def t9af-lam ((n i64)) -> i64\n" + "  (let ((f (lambda ((a i64) &rest (zs (list i64))) -> i64 (fx+ a (len zs)))))\n" + "    (fx+ (funcall f n 1 2 3)\n" + "         (funcall (lambda ((a i64) &rest (ws (list i64))) -> i64 (fx+ a (len ws))) n 4 5))))\n" + "(def t9af-demo () -> i64\n" + "  (let* ((v1 (t9af-head-alias 1 2 3))\n" + "         (v2 (t9af-or-nil 4))\n" + "         (v3 (t9af-nil-or \"ab\"))\n" + "         (v4 (t9af-alias-nil 7))\n" + "         (v5 (t9af-narrow 9))\n" + "         (v6 (t9af-alias-narrow 5))\n" + "         (v7 (t9af-opt-union 8))\n" + "         (v8 (t9af-opt-union nil))\n" + "         (v9 (t9af-lam 1)))\n" + "    (fx+ v1 (fx+ v2 (fx+ v3 (fx+ v4 (fx+ v5 (fx+ v6 (fx+ v7 (fx+ v8 v9))))))))))\n")

# Self-contained Wave-T9A fix source whose Rust view type-checks under `rustc` on its own: aliased
# and plain `&rest` tails, nullable unions in both member orders, and packed `&rest` lambda calls.
def xar_st_t9a_fix_rs_src():
    return ("(type T9afRsIds (list i64))\n" + "(def t9af-rs-rest ((a i64) &rest (xs T9afRsIds)) -> i64 a)\n" + "(def t9af-rs-null ((x (or i64 nil))) -> (or nil i64) x)\n" + "(def t9af-rs-lam ((n i64)) -> i64\n" + "  (let ((f (lambda ((a i64) &rest (zs (list i64))) -> i64 a)))\n" + "    (fx+ (funcall f n 1 2 3) (t9af-rs-rest n 4 5))))\n")

# Wave-T9A closed-union regression source (`tests/regress/t9a_or_basic_ok.aln`) whose C++20 view must
# pass `g++ -std=c++20 -fsyntax-only` with zero errors now that narrowed union returns convert.
def xar_st_t9a_fix_or_src():
    return ("(type Scalar (or i64 str))\n" + "(def wrap-i ((n i64)) -> (or i64 str) n)\n" + "(def wrap-s ((s str)) -> (or i64 str) s)\n" + "(def size ((x (or i64 str))) -> i64\n" + "  (if (stringp x) (string-length x) x))\n" + "(def nested ((x (or i64 (or str (or i64 sym))))) -> i64\n" + "  (cond ((stringp x) 1) ((symbolp x) 2) (t x)))\n" + "(def nullable ((x (? (or i64 str)))) -> i64\n" + "  (cond ((null x) -1) ((stringp x) (string-length x)) (t x)))\n" + "(def via-alias ((x Scalar)) -> i64\n" + "  (if (numberp x) x 0))\n" + "(def pick ((n i64)) -> (or i64 str)\n" + "  (cond ((> n 0) n) ((equal n 0) \"zero\") (t -1)))\n")

# Python tail defining the narrowing predicates the fix fixture uses before printing the demo total.
def xar_st_t9a_fix_py_tail():
    return ("def stringp(x): return isinstance(x, str)\n" + "def numberp(x): return isinstance(x, int) and not isinstance(x, bool)\n" + "print(t9af_demo())\n")

# Node tail defining the same predicates over the BigInt integer model before printing the total.
def xar_st_t9a_fix_js_tail():
    return ("const stringp = (x) => typeof x === \"string\";\n" + "const numberp = (x) => typeof x === \"bigint\";\n" + "console.log(String(t9afDemo()));\n")

# Assert the Python view unwraps an aliased `&rest` element type and spells both nil-union orders
# with `| None` instead of the dynamic `Any` fallback.
def xar_st_t9a_fix_py_ok(py):
    return xar_st_m_chk(py, _has(
        "type T9afIds = list[int]",
        "type T9afNullI = int | None",
        "def t9af_head_alias(a: int, *xs: int) -> int:",
        "def t9af_or_nil(x: int | None) -> int:",
        "def t9af_nil_or(x: str | None) -> int:",
        "def t9af_opt_union(x: int | str | None) -> int:"
    ), _no("T9afIds]", "*xs: T9afIds", "| Any"))

# Assert the JSDoc view documents the aliased variadic per element and both nil-union orders as
# `| null`, never the dynamic `*` / `unknown` fallback.
def xar_st_t9a_fix_js_ok(js):
    return xar_st_m_chk(js, _has(
        "@typedef {(bigint | null)} T9afNullI",
        "@param {bigint} a @param {...bigint} xs",
        "@param {(bigint | null)} x",
        "@param {(string | null)} x",
        "@param {((bigint | string) | null)} x"
    ), _no("...T9afIds"))

# Assert the TypeScript view spells the aliased variadic as `...xs: readonly bigint[]` and the
# nil unions as `T | null`.
def xar_st_t9a_fix_ts_ok(ts):
    return xar_st_m_chk(ts, _has(
        "export type T9afNullI = bigint | null;",
        "export function t9afHeadAlias(a: bigint, ...xs: readonly bigint[]): bigint {",
        "export function t9afOrNil(x: bigint | null): bigint {",
        "export function t9afNilOr(x: string | null): bigint {"
    ), _no("readonly T9afIds[]"))

# Assert the Rust view owns the aliased `&rest` tail as `Vec<i64>`, renders both nil-union orders as
# `Option<T>`, and packs every variadic call (top level, let-bound lambda, inline lambda).
def xar_st_t9a_fix_rs_ok(rs, rs_live):
    return (
        xar_has_all(
            rs_live,
            "pub fn t9af_rs_rest(a: i64, xs: Vec<i64>) -> i64 {",
            "pub fn t9af_rs_null(x: Option<i64>) -> Option<i64> {",
            "t9af_rs_rest(n, vec![4, 5])"
        )
        if al_truthy(xar_st_m_chk(rs, _has(
            "pub type T9afIds = Vec<i64>;",
            "pub type T9afNullI = Option<i64>;",
            "pub fn t9af_head_alias(a: i64, xs: Vec<i64>) -> i64 {",
            "pub fn t9af_or_nil(x: Option<i64>) -> i64 {",
            "pub fn t9af_nil_or(x: Option<String>) -> i64 {",
            "f(n, vec![1, 2, 3])",
            "})(n, vec![4, 5])"
        ), _no("Vec<T9afIds>")))
        else None
    )

# Assert the Go view keeps the aliased `&rest` tail as a native `...int64` variadic and renders both
# nil-union orders as pointer nullables.
def xar_st_t9a_fix_go_ok(go_out):
    return xar_st_m_chk(go_out, _has(
        "type T9afIds = []int64",
        "type T9afNullI = *int64",
        "func t9afHeadAlias(a int64, xs ...int64) int64 {",
        "func t9afOrNil(x *int64) int64 {",
        "func t9afNilOr(x *string) int64 {"
    ), _no("...T9afIds"))

# Assert the Erlang view declares the nil unions through its `nil` alternative and packs every
# `&rest` lambda call into the single list argument the rendered `fun` takes.
def xar_st_t9a_fix_erl_ok(erl_out):
    return xar_has_all(
        erl_out,
        "-type t9afnulli() :: integer() | nil.",
        "t9af_head_alias(1, [2, 3])",
        "F(N, [1, 2, 3])",
        "end)(N, [4, 5])"
    )

# Assert the C++20 view unwraps the aliased `&rest` element type, spells both nil-union orders as
# `std::optional<T>`, narrows every dynamic return through `al_narrow`, and packs `&rest` lambdas.
def xar_st_t9a_fix_cpp_ok(cpp_out):
    return xar_st_m_chk(cpp_out, _has(
        "using T9afIds = std::vector<int64_t>;",
        "using T9afNullI = std::optional<int64_t>;",
        "template <typename R, typename T> inline R al_narrow(T&& x) {",
        "[[nodiscard]] int64_t t9af_head_alias(int64_t a, const std::vector<int64_t>& xs) {",
        "[[nodiscard]] int64_t t9af_or_nil(std::optional<int64_t> x) {",
        "[[nodiscard]] int64_t t9af_nil_or(std::optional<std::string> x) {",
        "return al_narrow<int64_t>(x);",
        "f(n, {int64_t{1}, int64_t{2}, int64_t{3}})",
        "})(n, {int64_t{4}, int64_t{5}})"
    ), _no("std::vector<T9afIds>"))

# Wave-T9A fix regressions (H14 aliased `&rest` element types, H15 narrowed union and nullable
# returns in C++20, H16 packed `&rest` lambda call sites, H17 `(or T nil)` nullable canonicalization)
# across all 8 targets, with live python3, node, TypeScript, gofmt, erlc, rustc and g++ -std=c++20.
# !caps: (!io !fs !exec)
def xar_st_t9a_fixes(td):
    src = xar_st_t9a_fix_src()
    rs_src = xar_st_t9a_fix_rs_src()
    or_src = xar_st_t9a_fix_or_src()
    pres = xar_parse_lisp(src)
    rs_pres = xar_parse_lisp(rs_src)
    or_pres = xar_parse_lisp(or_src)
    if ((head(pres) is None) or (head(rs_pres) is None) or (head(or_pres) is None)):
        return xar_st_report("t9a-fixes", None, "parse error in t9a-fixes fixtures")
    else:
        forms = tail(pres)
        rs_forms = tail(rs_pres)
        or_forms = tail(or_pres)
        return xar_st_m_render_src(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), go_out(_go), erl_out("erl"), cpp_out("cpp")), (
            lambda rs_live:
                (
                    lambda or_cpp:
                        (
                            lambda cmp_src:
                                xar_with_py_js_check(
                                    td,
                                    "t9afix",
                                    py,
                                    js,
                                    py_syn_ok,
                                    py_syn_err,
                                    js_syn_ok,
                                    js_syn_err,
                                    xar_st_m_with_val(td, (ts_ok(ts_err, "t9a_fix.ts", ts, "ts"))(
                                        go_ok(go_err, "t9a_fix.go", go_out, "go"),
                                        rs_ok(rs_err, "t9a_fix.rs", rs_live, "rust"),
                                        erl_ok(erl_err, "alien_mod.erl", erl_out, "erl"),
                                        cpp_ok(cpp_err, "t9a_fix_cpp.cpp", cpp_out, "cpp"),
                                        orc_ok(orc_err, "t9a_fix_or.cpp", or_cpp, "cpp")
                                    ), (
                                        lambda nodeb:
                                            (
                                                lambda jr:
                                                    (
                                                        lambda py_run:
                                                            (
                                                                lambda js_run:
                                                                    (
                                                                        lambda py_chk:
                                                                            (
                                                                                lambda js_chk:
                                                                                    (
                                                                                        lambda ts_chk:
                                                                                            (
                                                                                                lambda rs_chk:
                                                                                                    (
                                                                                                        lambda go_chk:
                                                                                                            (
                                                                                                                lambda erl_chk:
                                                                                                                    (
                                                                                                                        lambda cpp_chk:
                                                                                                                            (
                                                                                                                                lambda cmp_chk:
                                                                                                                                    (
                                                                                                                                        lambda ok:
                                                                                                                                            xar_st_report("t9a-fixes", ok, (
                                                                                                                                                "H14 aliased &rest elements, H15 narrowed union/nullable returns, H16 packed &rest lambdas, H17 (or T nil) nullables across all 8 targets + py/js run=44 + TS/gofmt/rustc/erlc/g++ -std=c++20 (t9a_or_basic_ok too)"
                                                                                                                                                if al_truthy(ok)
                                                                                                                                                else (xar_st_m_okstrs("py-syn"(py_syn_ok, py_syn_err), "js-syn"(js_syn_ok, js_syn_err), "ts"(ts_ok, ts_err), "go"(go_ok, go_err), "rs"(rs_ok, rs_err), "erl"(erl_ok, erl_err), "cpp"(cpp_ok, cpp_err), "or-cpp"(orc_ok, orc_err)) + " py-run=" + xar_st_m_tf(py_run) + " js-run=" + ("t" if al_truthy(js_run) else ("nil(" + head(tail(jr)) + "|" + nth(2, jr) + ")")) + xar_st_m_flags("py"(py_chk), "js"(js_chk), "ts-c"(ts_chk), "rs-c"(rs_chk), "go-c"(go_chk), "erl-c"(erl_chk), "cpp-c"(cpp_chk), "cmp"(cmp_chk)))
                                                                                                                                            ))
                                                                                                                                    )((
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            (
                                                                                                                                                                                (
                                                                                                                                                                                    (
                                                                                                                                                                                        (
                                                                                                                                                                                            (
                                                                                                                                                                                                (
                                                                                                                                                                                                    ((cmp_chk if al_truthy(cpp_chk) else None) if al_truthy(erl_chk) else None)
                                                                                                                                                                                                    if al_truthy(go_chk)
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(rs_chk)
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(ts_chk)
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(js_chk)
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if al_truthy(py_chk)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(js_run)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(py_run)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(orc_ok)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(cpp_ok)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(erl_ok)
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(rs_ok)
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(go_ok)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(ts_ok)
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(js_syn_ok)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(py_syn_ok)
                                                                                                                                            else None
                                                                                                                                        ))
                                                                                                                            )(xar_has_all(cmp_src, "(type T9afNullI (or i64 nil))", "((a i64) &rest (xs T9afIds))"))
                                                                                                                    )(xar_st_t9a_fix_cpp_ok(cpp_out))
                                                                                                            )(xar_st_t9a_fix_erl_ok(erl_out))
                                                                                                    )(xar_st_t9a_fix_go_ok(go_out))
                                                                                            )(xar_st_t9a_fix_rs_ok(rs, rs_live))
                                                                                    )(xar_st_t9a_fix_ts_ok(ts))
                                                                            )(xar_st_t9a_fix_js_ok(js))
                                                                    )(xar_st_t9a_fix_py_ok(py))
                                                            )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), "44")))
                                                    )(xar_st_run_py(td, "t9a-fixes python", py, xar_st_t9a_fix_py_tail(), "44"))
                                            )((
                                                    (xar_skip("node", "t9a-fixes node", (td + "/x")), [0, "44", ""])[-1]
                                                    if al_equal(nodeb, "")
                                                    else sys_exec([nodeb, "-"], (js + "\n" + xar_st_t9a_fix_js_tail()))
                                                ))
                                    )(xar_which_cached("node", td)))
                                )
                        )(xar_st_m_rcmp_src(src, forms, {}))
                )(xar_st_m_rs(or_src, or_forms, "cpp", None))
        )(xar_st_m_rs(rs_src, rs_forms, "rust", None)))

# Build a `depth`-deep nested `(pt-x (pt-x ... p))` Alien expression to verify O(N) rendering (C-C7 regression guard).
def xar_st_cpp_nest_acc(depth, inner):
    if (depth <= 0):
        return inner
    else:
        return xar_st_cpp_nest_acc(al_wrap((depth - 1)), ("(pt-x " + inner + ")"))

# Self-test compiling and executing C++20 regression programs under both `g++ -std=c++20 -Wall -Wextra -Werror` and `clang++ -std=c++20 -Wall -Wextra -Werror` covering C-C1..C-C7, C-H1..C-H9, and C-M1..C-M4.
# !caps: (!io !fs !exec)
def xar_st_cpp_regress(td):
    bidi_rlo = (bytes_byte(226) + bytes_byte(128) + bytes_byte(174))
    nul_str = ("a" + bytes_byte(0) + "b")
    reg_src = (";; Trailing backslash comment should not splice the next line \\\n" + ";; Trailing backslash with spaces \\   \n" + "(def after-bs-doc ((x i64)) -> i64 (+ x 1))\n\n" + ";; C-C6: Forward references to def, defmacro, struct, data, type, and inferred multi-return.\n" + "(def call-fwd ((p LatePair)) -> i64\n" + "  (bind (a b) (late-mv (latepair-x p))\n" + "    (+ a b (late-mac 3))))\n" + "(type LateInt i64)\n" + "(struct LatePair (x LateInt) (y LateInt))\n" + "(def late-mv (n) (if (> n 0) (values n (+ n 1)) (values 0 0)))\n" + "(defmacro late-mac (v) (+ v 10))\n\n" + ";; C-C3 & C-H6: Generic ADT whose type params match variant names + nested generic ADT match.\n" + "(data (Result ok err) (Ok (val ok)) (Err (err err)))\n" + "(data (Option a) (None) (Some (val a)))\n" + "(def (result-unwrap-or ok err) ((r (Result ok err)) (d ok)) -> ok\n" + "  (match r ((Ok v) v) ((Err _) d)))\n" + "(def nested-gen-match ((o (Option (Result i64 str)))) -> i64\n" + "  (match o (None -1) ((Some r) (match r ((Ok n) n) ((Err _) -2)))))\n\n" + ";; C-C1: Guarded or-pattern with 4 bindings (>120 bytes, must not truncate with ...).\n" + "(struct Quad (alpha-field i64) (beta-field i64) (gamma-field i64) (delta-field i64))\n" + "(def guarded-or-long ((q Quad)) -> i64\n" + "  (match q\n" + "    ((or (Quad alpha-field beta-field gamma-field delta-field)\n" + "         (Quad delta-field gamma-field beta-field alpha-field))\n" + "     :when (> (+ alpha-field beta-field gamma-field delta-field) 10)\n" + "     (+ alpha-field beta-field gamma-field delta-field))\n" + "    (_ 0)))\n\n" + ";; C-C4 & C-C5: Top-level init lambda uses [] and escaping closure captures by value [=].\n" + "(defvar top-val (let ((a 20)) (+ a 22)))\n" + "(def make-adder ((k i64)) -> (fn (i64) i64)\n" + "  (lambda ((x i64)) -> i64 (+ x k)))\n" + "(def use-future ((k i64)) (force (future (+ k 5))))\n" + "(+ 1 2)\n\n" + ";; C-H1 & C-H2 + MEDIUM-3: 64-bit literals, floored div/mod, 61-bit fixnum wrap, masked shifts.\n" + "(def arith-check () -> i64\n" + "  (let* ((big (+ 2000000000 2000000000))\n" + "         (sh (fxshl 1 40))\n" + "         (d1 (/ -7 2))\n" + "         (m1 (mod -7 2))\n" + "         (d2 (/ 7 -2))\n" + "         (m2 (mod 7 -2))\n" + "         (ms1 (fxshl 1 65))\n" + "         (ms2 (fxshr -16 66))\n" + "         (ms3 (fxshl 1 62))\n" + "         (ms4 (fxshl 1 -1))\n" + "         (ms5 (fxshl 1 60))\n" + "         (ms6 (fxshr -16 -62))\n" + "         (wrap-add (fx+ 1152921504606846975 1))\n" + "         (wrap-neg (fx- -1152921504606846976))\n" + "         (wrap-div (fx/ -1152921504606846976 -1))\n" + "         (plain-neg (- -1152921504606846976)))\n" + "    (if (and (= big 4000000000) (= sh 1099511627776)\n" + "             (= d1 -4) (= m1 1) (= d2 -4) (= m2 -1)\n" + "             (= ms1 2) (= ms2 -4) (= ms3 0) (= ms4 0)\n" + "             (= ms5 -1152921504606846976) (= ms6 -4)\n" + "             (= wrap-add -1152921504606846976)\n" + "             (= wrap-neg -1152921504606846976)\n" + "             (= wrap-div -1152921504606846976)\n" + "             (= plain-neg 1152921504606846976))\n" + "      1 0)))\n\n" + ";; C-H3: Integer switch on static i64 and dynamic AlVal (non-int must NOT hit case 0).\n" + "(def case-i64 ((k i64)) -> i64\n" + "  (case k (0 100) (2 200) (else 300)))\n" + "(def case-dyn (k) -> i64\n" + "  (case k (0 100) (2 200) (else 300)))\n\n" + ";; C-H4: Empty string and empty map are truthy; only nil/false are falsy.\n" + "(def truthy-check () -> i64\n" + "  (if (and (not (null \"\")) (not (null (map))) (not (null 0))\n" + "           (null nil) (= (if \"\" 1 0) 1) (= (if (map) 1 0) 1))\n" + "    1 0))\n\n" + ";; C-H5: Recursive struct (AlBox + ->), recursive ADT, and forward sibling struct.\n" + "(struct Chain (id i64) (next Chain))\n" + "(data IList (INil) (ICons (hd i64) (tl IList)))\n" + "(struct Outer (in Inner))\n" + "(struct Inner (v i64))\n" + "(def sum-ilist ((xs IList)) -> i64\n" + "  (match xs (INil 0) ((ICons h tl) (+ h (sum-ilist tl)))))\n" + "(def chain-second ((c Chain)) -> i64 (chain-id (chain-next c)))\n" + "(def outer-val ((o Outer)) -> i64 (inner-v (outer-in o)))\n\n" + ";; C-H7: Keyword symbols in expressions and match arms.\n" + "(def kw-check ((k sym)) -> i64\n" + "  (match k (:code 10) (:ok 20) (_ 0)))\n" + "(def kw-val () -> sym :code)\n\n" + ";; C-H8: Slash defs, C macros, qualified preds, shadowed top-level dedup.\n" + "(module submod\n" + "  (data Leaf (MkLeaf (x i64)))\n" + "  (def val () -> i64 5))\n" + "(def |submod/extra| () -> i64 9)\n" + "(def macro-names ((errno i64) (NULL i64) (EOF i64) (stdin i64) (SIZE_MAX i64)) -> i64\n" + "  (+ errno NULL EOF stdin SIZE_MAX))\n" + "(def check-sub-pred (x) -> bool (submod/mkleaf-p x))\n" + "(def dup-fn () -> i64 1)\n" + "(def dup-fn () -> i64 2)\n\n" + ";; C-H9 & C-M1..C-M4: Empty data, 1-var bind, mutable nil/bind/match, (or) bool, al_eq match, NUL/??/bidi, single-eval cmp.\n" + "(data Empty)\n" + "(def nil-ens () -> (? i64) (ensures (null result)) nil)\n" + "(def noreturn-check ((b bool)) -> i64 !io\n" + "  (if b (return-val 1) (if nil (error \"boom\") 42)))\n" + "(def mut-checks () -> i64\n" + "  (let ((x nil) (calls 0))\n" + "    (setq x 7)\n" + "    (bind (b1) 35\n" + "      (setq b1 (+ b1 1))\n" + "      (let* ((mres (let ((orig 10))\n" + "                     (match orig (v (setq orig 99) (setq v (+ v 1)) v))))\n" + "             (or-res (if (or) 1 2))\n" + "             (eq-res (match \"hi\" (0 1) (\"hi\" 2) (_ 3)))\n" + "             (cmp-ok (< 0 (progn (setq calls (+ calls 1)) 5) 10))\n" + "             (nul-s \"" + nul_str + "\")\n" + "             (tri-s \"??=??/\")\n" + "             (bidi-s \"x" + bidi_rlo + "y\"))\n" + "        (if (and (= x 7) (= b1 36) (= mres 11) (= or-res 2) (= eq-res 2)\n" + "                 cmp-ok (= calls 1) (= (len nul-s) 3) (= (byte nul-s 2) 98)\n" + "                 (= (len tri-s) 6) (> (len bidi-s) 2))\n" + "          1 0)))))\n\n" + ";; Opus audit HIGH-1..2 & MEDIUM-1..4 regressions.\n" + ";; HIGH-1: equal/eq with nil and strings must not trigger -Wnonnull or SEGV in string_view(nullptr).\n" + "(def nil-eq-check ((s str)) -> i64\n" + "  (if (and (equal nil nil) (not (equal s nil)) (not (equal nil s))\n" + "           (eq nil nil) (not (eq s nil)) (not (eq nil s)))\n" + "    1 0))\n" + ";; HIGH-2: ternary with dynamic AlVal vs int64_t must not be ambiguous.\n" + "(def dyn-id (x) x)\n" + "(def tern-alval ((n i64)) -> i64\n" + "  (let* ((y (dyn-id n))\n" + "         (z (if (= y 0) 7 y)))\n" + "    z))\n" + ";; MEDIUM-1: module calling later top-level helper + top-level struct referencing later module type.\n" + "(module mod-top-fwd\n" + "  (def call-late ((x i64)) -> i64 (late-top-helper x)))\n" + "(def pre-mod-fn ((x i64)) -> i64 (+ x 1))\n" + "(module mod-mid-ty\n" + "  (struct MidInner (v i64))\n" + "  (def mk-mid ((x i64)) -> MidInner (make-midinner x)))\n" + "(struct UsesMid (in mod-mid-ty/MidInner))\n" + "(def late-top-helper ((x i64)) -> i64 (+ x 100))\n" + "(def read-uses-mid ((u UsesMid)) -> i64 (mod-mid-ty/midinner-v (usesmid-in u)))\n" + ";; MEDIUM-2: 1-var bind from tuple/multi-value extracts std::get<0>.\n" + "(def two-vals () (values 1 2))\n" + "(def bind-one-mv () -> i64\n" + "  (bind (a) (two-vals)\n" + "    (bind (b) (values 10 20)\n" + "      (+ a b))))\n" + ";; MEDIUM-4: concrete & generic recursive binary trees with recursive first field + 1-field nested variant.\n" + "(data T2 (L2) (N2 (l T2) (v i64) (r T2)))\n" + "(def build2 ((n i64)) -> T2\n" + "  (if (<= n 0) (L2) (N2 (build2 (- n 1)) n (L2))))\n" + "(def sum2 ((t T2)) -> i64\n" + "  (match t ((L2) 0) ((N2 l v r) (+ (sum2 l) v (sum2 r)))))\n" + "(data (Tree a) (TLeaf) (TBranch (l (Tree a)) (v a) (r (Tree a))))\n" + "(def build-tree ((n i64)) -> (Tree i64)\n" + "  (if (<= n 0) (TLeaf) (TBranch (build-tree (- n 1)) n (TLeaf))))\n" + "(def (sum-tree a) ((t (Tree a))) -> i64\n" + "  (match t ((TLeaf) 0) ((TBranch l v r) (+ (sum-tree l) (int v) (sum-tree r)))))\n" + "(data Expr (Lit (n i64)) (Neg (inner Expr)))\n" + "(def eval-expr ((e Expr)) -> i64\n" + "  (match e ((Lit n) n) ((Neg inner) (- (eval-expr inner)))))\n" + "(def double-neg () -> i64 (eval-expr (Neg (Neg (Lit 42)))))\n" + ";; R12 AlVal multi-value mixed if + len on AlVal holding std::string.\n" + "(def mv-mixed-if ((c bool)) -> i64\n" + "  (bind (a) (if c (values 10 20) 30) a))\n" + "(def mv-mixed-if-str ((c bool)) -> i64\n" + "  (bind (a) (if c (values \"hello\" 20) \"yo\") (len a)))\n" + "(def mv-mixed-if-het ((c bool)) -> i64\n" + "  (bind (a) (if c (values (dyn-id \"hello\") 20) \"yo\") (len a)))\n" + "(def len-alval-str ((s str)) -> i64\n" + "  (let ((z (dyn-id s))) (len z)))\n" + "(def ret-mv-single () -> i64 (values 77 88))\n" + "(def packed-tup () -> (tuple i64 i64) (vec 7 8))\n" + "(def hide-val (x) x)\n" + "(def check-tup-not-int () -> bool (eq (hide-val (packed-tup)) 7))\n")
    driver_cpp = ("\n#include <cstdio>\n" + "int main() {\n" + "  int ok = 1;\n" + "  ok &= (after_bs_doc(41) == 42);\n" + "  ok &= (call_fwd(make_latepair(5, 0)) == 24);\n" + "  ok &= (result_unwrap_or(Result<int64_t, std::string>(Ok<int64_t, std::string>{42}), int64_t{0}) == 42);\n" + "  ok &= (nested_gen_match(Option<Result<int64_t, std::string>>(Some<Result<int64_t, std::string>>{Ok<int64_t, std::string>{77}})) == 77);\n" + "  ok &= (guarded_or_long(make_quad(1, 2, 3, 5)) == 11);\n" + "  ok &= (guarded_or_long(make_quad(1, 1, 1, 1)) == 0);\n" + "  ok &= (al_int(top_val) == 42);\n" + "  auto add30 = make_adder(30);\n" + "  ok &= (add30(12) == 42);\n" + "  ok &= (al_int(use_future(37)) == 42);\n" + "  ok &= (arith_check() == 1);\n" + "  ok &= (case_i64(0) == 100 && case_i64(2) == 200 && case_i64(9) == 300);\n" + "  ok &= (case_dyn(int64_t{2}) == 200 && case_dyn(AlVal(int64_t{2})) == 200 && case_dyn(AlVal(\"hi\")) == 300 && case_dyn(AlVal(nullptr)) == 300);\n" + "  ok &= (truthy_check() == 1);\n" + "  ok &= (chain_second(make_chain(10, make_chain(20, nullptr))) == 20);\n" + "  ok &= (sum_ilist(ICons{10, ICons{32, INil{}}}) == 42);\n" + "  ok &= (outer_val(make_outer(make_inner(88))) == 88);\n" + "  ok &= (kw_check(kw_val()) == 10 && kw_check(al_sym(\":ok\")) == 20);\n" + "  ok &= (submod_div_extra() == 9 && submod::val() == 5);\n" + "  ok &= (macro_names(1, 2, 3, 4, 5) == 15);\n" + "  ok &= (check_sub_pred(submod::MkLeaf{3}) && !check_sub_pred(int64_t{3}));\n" + "  ok &= (dup_fn() == 2);\n" + "  Empty e_val{}; (void)e_val;\n" + "  ok &= (!nil_ens().has_value());\n" + "  ok &= (mut_checks() == 1);\n" + "  ok &= (nil_eq_check(\"hi\") == 1);\n" + "  ok &= (tern_alval(0) == 7 && tern_alval(5) == 5);\n" + "  ok &= (mod_top_fwd::call_late(5) == 105 && pre_mod_fn(41) == 42 && read_uses_mid(make_usesmid(mod_mid_ty::mk_mid(33))) == 33);\n" + "  ok &= (bind_one_mv() == 11);\n" + "  ok &= (sum2(build2(4)) == 10 && sum_tree(build_tree(4)) == 10 && double_neg() == 42);\n" + "  ok &= (mv_mixed_if(true) == 10 && mv_mixed_if(false) == 30);\n" + "  ok &= (mv_mixed_if_str(true) == 5 && mv_mixed_if_str(false) == 2);\n" + "  ok &= (mv_mixed_if_het(true) == 5 && mv_mixed_if_het(false) == 2);\n" + "  ok &= (len_alval_str(\"hello!\") == 6 && len_alval_str(std::string(\"a\\0b\", 3)) == 3 && len_alval_str(\"\") == 0);\n" + "  ok &= (ret_mv_single() == 77);\n" + "  ok &= (!check_tup_not_int());\n" + "  std::printf(ok ? \"CPP20_REGRESS_OK\\n\" : \"CPP20_REGRESS_FAIL\\n\");\n" + "  return ok ? 0 : 1;\n" + "}\n")
    dos_src = ("(struct Pt (x Pt))\n(def deep ((p Pt)) " + xar_st_cpp_nest_acc(24, "p") + ")\n")
    pres_reg = xar_parse_lisp(reg_src)
    pres_dos = xar_parse_lisp(dos_src)
    if ((head(pres_reg) is None) or (head(pres_dos) is None)):
        return xar_st_report("cpp-regress", None, "failed to parse cpp-regress sources")
    else:
        t0 = sys_time_ns()
        dos_ok = (
            lambda dos_cpp:
                (
                    lambda ms:
                        (xar_str_contains_p(dos_cpp, "p.x->x->x") if (ms < 250) else None)
                )(xar_ms_since(t0))
        )(xar_st_m_r(tail(pres_dos), "cpp", None))
        reg_res = (lambda cpp_code: cpp_code)(xar_st_m_rs(reg_src, tail(pres_reg), "cpp", True))
        txt_ok = xar_st_m_chk(reg_res, _has(
            "OkT",
            "ErrT",
            "AlBox<Chain>",
            "AlBox<IList>",
            "std::monostate",
            "[[noreturn]]",
            "std::string(\"a\\000b\", 3)",
            "?\\?=",
            "\\342\\200\\256",
            "xar_init_",
            "[]() -> int",
            "// effects: !io"
        ), _no("... return", "__xar_", "__v"))
        cp = xar_path_join(td, "cpp_regress.cpp")
        write_file(cp, (reg_res + driver_cpp))
        g_ok, g_err = xar_compile_run_cpp("g++", cp, td, "CPP20_REGRESS_OK\n")
        c_ok, c_err = xar_compile_run_cpp("clang++", cp, td, "CPP20_REGRESS_OK\n")
        xar_safe_unlink(cp)
        all_ok = (
            ((c_ok if al_truthy(g_ok) else None) if al_truthy(txt_ok) else None)
            if al_truthy(dos_ok)
            else None
        )
        return xar_st_report("cpp-regress", all_ok, (
            ("g++(-Werror)=" + xar_okstr(g_ok, g_err) + " clang++(-Werror)=" + xar_okstr(c_ok, c_err) + ", C-C1..C-C7/C-H1..C-H9/C-M1..C-M4 exec & depth-24 O(N) ok")
            if al_truthy(all_ok)
            else ("dos=" + xar_st_m_tf(dos_ok) + " txt=" + xar_st_m_tf(txt_ok) + " g++=" + xar_okstr(g_ok, g_err) + " clang++=" + xar_okstr(c_ok, c_err) + " ge=" + g_err + " ce=" + c_err)
        ))

# Alien source exercising every Wave-T9B typing form: effect-parameterized `struct`/`data`/`type`
# declarations and their `!io` applications, plus all six length-indexed vector annotations.
def xar_st_t9b_src():
    return ("(struct (Router !e) (id i64))\n" + "(struct (Route v w !e) (k v) (val w))\n" + "(data (Res a !e) (Ok (v a)) (Err (m str)))\n" + "(type RouterIo (Router !io))\n" + "(type RouterPure (Router ()))\n" + "(type RouteIo (Route str i64 !io))\n" + "(type RouteFs (Route str i64 (!io !fs)))\n" + "(type ResIo (Res i64 !io))\n" + "(type Cells (f64-vec 4))\n" + "(type Tags (vec str 3))\n" + "(type Mask (u8-vec 8))\n" + "(type Counts (i64-vec 5))\n" + "(type Mixf (f32-vec 6))\n" + "(type Idx (i32-vec 7))\n" + "(type Grid (vec (vec i64 2) 3))\n" + "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n" + "(def t9b-router-id ((r (Router !io))) -> i64 (Router-id r))\n" + "(def t9b-route-key ((r (Route str i64 !io))) -> str (Route-k r))\n" + "(def t9b-board-cells ((b Board)) -> (f64-vec 4) (Board-cells b))\n" + "(def t9b-tag-count ((ts (vec str 3))) -> i64 (len ts))\n" + "(def t9b-cells-len ((cs (f64-vec 4))) -> i64 (len cs))\n" + "(def t9b-mask-len ((m (u8-vec 8))) -> i64 (len m))\n" + "(def t9b-grid-rows ((g (vec (vec i64 2) 3))) -> i64 (len g))\n" + "(def t9b-demo () -> i64\n" + "  (+ (+ (t9b-tag-count (vec \"a\" \"b\" \"c\")) (t9b-cells-len (vec 1.0 2.0 3.0 4.0)))\n" + "     (t9b-mask-len (vec 1 2 3 4 5 6 7 8))))\n")

# Type-only Wave-T9B source whose Rust view is self-contained, so `rustc` type-checks the erased
# effect parameters and the `[T; N]` length-indexed arrays for real.
def xar_st_t9b_rs_src():
    return ("(struct (Router !e) (id i64))\n" + "(struct (Route v w !e) (k v) (val w))\n" + "(data (Res a !e) (Ok (v a)) (Err (m str)))\n" + "(type RouterIo (Router !io))\n" + "(type RouterPure (Router ()))\n" + "(type RouteIo (Route str i64 !io))\n" + "(type RouteFs (Route str i64 (!io !fs)))\n" + "(type ResIo (Res i64 !io))\n" + "(type Cells (f64-vec 4))\n" + "(type Mask (u8-vec 8))\n" + "(type Counts (i64-vec 5))\n" + "(type Mixf (f32-vec 6))\n" + "(type Idx (i32-vec 7))\n" + "(type Tags (vec str 3))\n" + "(type Grid (vec (vec i64 2) 3))\n" + "(def t9b-rs-cells ((c (f64-vec 4))) -> (f64-vec 4) c)\n" + "(def t9b-rs-mask ((m (u8-vec 8))) -> (u8-vec 8) m)\n" + "(def t9b-rs-counts ((c (i64-vec 5))) -> (i64-vec 5) c)\n" + "(def t9b-rs-mix ((m (f32-vec 6))) -> (f32-vec 6) m)\n" + "(def t9b-rs-idx ((i (i32-vec 7))) -> (i32-vec 7) i)\n" + "(def t9b-rs-tags ((ts (vec str 3))) -> (vec str 3) ts)\n" + "(def t9b-rs-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3) g)\n" + "(def t9b-rs-router ((r (Router !io))) -> (Router !io) r)\n" + "(def t9b-rs-route ((r (Route str i64 !io))) -> (Route str i64 !io) r)\n" + "(def t9b-rs-res ((r (Res i64 !io))) -> (Res i64 !io) r)\n")

# Python tail invoking the rendered demo so the length-indexed view runs end to end under python3.
def xar_st_t9b_py_tail():
    return "print(t9b_demo())\n"

# Node tail invoking the rendered demo so the JSDoc view runs end to end under node.
def xar_st_t9b_js_tail():
    return "console.log(String(t9bDemo()));\n"

# Assert the Python view erases `!e`/`!io` from class and alias type parameters and spells every
# length-indexed vector as an imported `Annotated[list[T], N]`.
def xar_st_t9b_py_ok(py):
    return xar_st_m_chk(py, _has(
        "from typing import Annotated",
        "class Route(Generic[V, W]):",
        "type RouterIo = Router",
        "type RouterPure = Router",
        "type RouteIo = Route[str, int]",
        "type RouteFs = Route[str, int]",
        "type ResIo = Res[int]",
        "type Cells = Annotated[list[float], 4]",
        "type Tags = Annotated[list[str], 3]",
        "type Mask = Annotated[list[int], 8]",
        "type Counts = Annotated[list[int], 5]",
        "type Mixf = Annotated[list[float], 6]",
        "type Idx = Annotated[list[int], 7]",
        "type Grid = Annotated[list[Annotated[list[int], 2]], 3]",
        "    cells: Annotated[list[float], 4]",
        "    tags: Annotated[list[str], 3]",
        "def t9b_router_id(r: Router) -> int:",
        "def t9b_route_key(r: Route[str, int]) -> str:",
        "def t9b_board_cells(b: Board) -> Annotated[list[float], 4]:",
        "def t9b_grid_rows(g: Annotated[list[Annotated[list[int], 2]], 3]) -> int:"
    ), _no("Io]", "class Router(Generic"))

# Assert the JSDoc view drops effect arguments from `@typedef` applications and spells a
# length-indexed `(vec T N)` as `Array<T>` (JSDoc types carry no comments) with typed arrays intact.
def xar_st_t9b_js_ok(js):
    return xar_st_m_chk(js, _has(
        "/** @typedef {Router} RouterIo */",
        "/** @typedef {Route<string, bigint>} RouteIo */",
        "/** @typedef {Res<bigint>} ResIo */",
        "/** @typedef {Float64Array} Cells */",
        "/** @typedef {Array<string>} Tags */",
        "/** @typedef {Uint8Array} Mask */",
        "/** @typedef {bigint[]} Counts */",
        "/** @typedef {Float32Array} Mixf */",
        "/** @typedef {Int32Array} Idx */",
        "/** @typedef {Array<Array<bigint>>} Grid */",
        "@param {Router} r",
        "@param {Route<string, bigint>} r"
    ), _no("<Io>", "Io>"))

# Assert the TypeScript view erases effect arguments and carries every vector length in a
# `/* len=N */` comment, parenthesizing a commented element before the array suffix.
def xar_st_t9b_ts_ok(ts):
    return xar_st_m_chk(ts, _has(
        "export interface Route<V, W> {",
        "export type RouterIo = Router;",
        "export type RouterPure = Router;",
        "export type RouteIo = Route<string, bigint>;",
        "export type RouteFs = Route<string, bigint>;",
        "export type ResIo = Res<bigint>;",
        "export type Cells = Float64Array /* len=4 */;",
        "export type Tags = readonly string[] /* len=3 */;",
        "export type Mask = Uint8Array /* len=8 */;",
        "export type Counts = bigint[] /* len=5 */;",
        "export type Mixf = Float32Array /* len=6 */;",
        "export type Idx = Int32Array /* len=7 */;",
        "export type Grid = readonly (readonly bigint[] /* len=2 */)[] /* len=3 */;",
        "  readonly cells: Float64Array /* len=4 */;",
        "  readonly tags: readonly string[] /* len=3 */;",
        "export function t9bRouterId(r: Router): bigint {",
        "export function t9bTagCount(ts: readonly string[] /* len=3 */): bigint {"
    ), _no("<Io>"))

# Assert the Rust view erases effect parameters from struct and alias generics and lowers every
# length-indexed vector to a native fixed-size array `[T; N]`.
def xar_st_t9b_rs_ok(rs, rs_live):
    return (
        xar_has_all(
            rs_live,
            "pub type RouterPure = Router;",
            "pub type RouteFs = Route<String, i64>;",
            "pub type Mask = [u8; 8];",
            "pub type Counts = [i64; 5];",
            "pub type Mixf = [f32; 6];",
            "pub type Idx = [i32; 7];",
            "pub fn t9b_rs_cells(c: [f64; 4]) -> [f64; 4] {",
            "pub fn t9b_rs_mask(m: [u8; 8]) -> [u8; 8] {",
            "pub fn t9b_rs_grid(g: [[i64; 2]; 3]) -> [[i64; 2]; 3] {",
            "pub fn t9b_rs_router(r: Router) -> Router {",
            "pub fn t9b_rs_route(r: Route<String, i64>) -> Route<String, i64> {",
            "pub fn t9b_rs_res(r: Res<i64>) -> Res<i64> {"
        )
        if al_truthy(xar_st_m_chk(rs, _has(
            "pub struct Route<V, W> {",
            "pub type RouterIo = Router;",
            "pub type RouteIo = Route<String, i64>;",
            "pub type ResIo = Res<i64>;",
            "pub type Cells = [f64; 4];",
            "pub type Tags = [String; 3];",
            "pub type Grid = [[i64; 2]; 3];",
            "    pub cells: [f64; 4],"
        ), _no("<Io>")))
        else None
    )

# Assert the Go view erases effect arguments from instantiations and documents each slice length in
# a `/* len=N */` comment, keeping a nested length with its own `[]`.
def xar_st_t9b_go_ok(go_out):
    return xar_st_m_chk(go_out, _has(
        "type Route[V any, W any] struct {",
        "type RouterIo = Router",
        "type RouterPure = Router",
        "type RouteIo = Route[string, int64]",
        "type RouteFs = Route[string, int64]",
        "type ResIo = Res[int64]",
        "type Cells = []float64 /* len=4 */",
        "type Tags = []string /* len=3 */",
        "type Mask = []uint8 /* len=8 */",
        "type Counts = []int64 /* len=5 */",
        "type Mixf = []float32 /* len=6 */",
        "type Idx = []int32 /* len=7 */",
        "type Grid = [] /* len=3 */ []int64 /* len=2 */",
        "\tCells []float64 /* len=4 */",
        "func t9bRouterId(r Router) int64 {",
        "func t9bCellsLen(cs []float64 /* len=4 */) int64 {"
    ), _no("[Io]"))

# Assert the Erlang view erases the effect argument of a record-backed type and emits real `-type`
# attributes for the length-indexed vectors, whose lists carry no length.
def xar_st_t9b_erl_ok(erl_out):
    return xar_st_m_chk(erl_out, _has(
        "-export_type([cells/0, tags/0, mask/0, counts/0, mixf/0, idx/0, grid/0]).",
        "-type cells() :: list(float()).",
        "-type tags() :: list(string()).",
        "-type mask() :: list(integer()).",
        "-type counts() :: list(integer()).",
        "-type mixf() :: list(float()).",
        "-type idx() :: list(integer()).",
        "-type grid() :: list(list(integer())).",
        "%% -type routerio() :: router().",
        "%% -type routerpure() :: router().",
        "%% -type routeio() :: route(string(), integer()).",
        "%% -type routefs() :: route(string(), integer()).",
        "%% -type resio() :: res(integer()).",
        "% -spec t9b_router_id(router()) -> integer().",
        "% -spec t9b_cells_len(list(float())) -> integer()."
    ), _no("router(io())", "f64_vec(", "%% -type cells"))

# Assert the C++20 view erases effect arguments from alias templates and documents each
# `std::vector` length in a non-nesting `/* len=N */` comment.
def xar_st_t9b_cpp_ok(cpp_out):
    return xar_st_m_chk(cpp_out, _has(
        "using RouterIo = Router;",
        "using RouterPure = Router;",
        "using RouteIo = Route<std::string, int64_t>;",
        "using RouteFs = Route<std::string, int64_t>;",
        "using ResIo = Res<int64_t>;",
        "using Cells = std::vector<double> /* len=4 */;",
        "using Tags = std::vector<std::string> /* len=3 */;",
        "using Mask = std::vector<uint8_t> /* len=8 */;",
        "using Counts = std::vector<int64_t> /* len=5 */;",
        "using Mixf = std::vector<float> /* len=6 */;",
        "using Idx = std::vector<int32_t> /* len=7 */;",
        "using Grid = std::vector<std::vector<int64_t> /* len=2 */> /* len=3 */;",
        "  std::vector<double> /* len=4 */ cells;",
        "[[nodiscard]] int64_t t9b_router_id(Router r) {"
    ), _no("Router<"))

# Assert both compact rewriters round-trip every Wave-T9B form verbatim (effect parameters and
# vector lengths preserved) and still re-read as Alien.
def xar_st_t9b_cmp_ok(cmp_src, cmp_ast):
    return (
        (
            (
                xar_has_all(
                    cmp_ast,
                    "(struct (router !e) (id i64))",
                    "(struct (route v w !e) (k v) (val w))",
                    "(type routerio (router !io))",
                    "(type routerpure (router nil))",
                    "(type routeio (route str i64 !io))",
                    "(type routefs (route str i64 (!io !fs)))",
                    "(type cells (f64-vec 4))",
                    "(type grid (vec (vec i64 2) 3))",
                    "(def t9b-tag-count ((ts (vec str 3))) -> i64"
                )
                if al_truthy(xar_has_all(
                    cmp_src,
                    "(struct (Router !e) (id i64))",
                    "(struct (Route v w !e) (k v) (val w))",
                    "(data (Res a !e) (Ok (v a)) (Err (m str)))",
                    "(type RouterIo (Router !io))",
                    "(type RouterPure (Router ()))",
                    "(type RouteIo (Route str i64 !io))",
                    "(type RouteFs (Route str i64 (!io !fs)))",
                    "(type Cells (f64-vec 4))",
                    "(type Grid (vec (vec i64 2) 3))",
                    "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))",
                    "(def t9b-tag-count ((ts (vec str 3))) -> i64"
                ))
                else None
            )
            if (not (head(xar_parse_lisp(cmp_ast)) is None))
            else None
        )
        if (not (head(xar_parse_lisp(cmp_src)) is None))
        else None
    )

# Wave-T9B external-constructor fixture: `ExtRouter` and `ExtBox` are imported, so the renderer cannot resolve
# their headers and must still erase a declared `!e`, a concrete capability `!io`, `!pure`, and `()` across
# functions AND `struct`/`data`/`type` declarations (including single-field structs), while keeping `!Node`
# uniqueness arguments, real value type parameters, and Python's `Annotated` import for generic `(vec a 4)`.
def xar_st_t9b_ext_src():
    return ("(struct (ExtBox1 !e) (r (ExtRouter !e)))\n" + "(data (ExtWrap !e) (MkW (r (ExtRouter !e))))\n" + "(type (ExtAlias !e) (ExtRouter !e))\n" + "(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))\n" + "(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))\n" + "(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))\n" + "(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))\n" + "(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)\n" + "(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)\n" + "(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)\n")

# Render the external-constructor fixture into one target view, so the erasure assertions cover all 8 targets
# with no external toolchain and therefore no optional-tool skips.
def xar_st_t9b_ext_view(src, forms, lang):
    if al_equal(lang, "go"):
        o = xar_st_m_rgo(src, forms, None)
        return o
    elif al_equal(lang, "compact"):
        o = xar_st_m_rcmp_src(src, forms, {})
        return o
    else:
        o = xar_st_m_rs(src, forms, lang, None)
        return o

# Assert that an imported or external type constructor erases its effect argument on every target (across functions,
# single-field structs, data variants, and type aliases), and that generic `(vec a 4)` imports `Annotated` in Python.
def xar_st_t9b_ext_ok():
    src = xar_st_t9b_ext_src()
    pres = xar_parse_lisp(src)
    poly_src = "(def (t9b-poly-vec a) ((v (vec a 4))) -> i64 (len v))\n"
    poly_pres = xar_parse_lisp(poly_src)
    if ((head(pres) is None) or (head(poly_pres) is None)):
        return None
    else:
        forms = tail(pres)
        py = xar_st_t9b_ext_view(src, forms, "py")
        py_poly = xar_st_t9b_ext_view(poly_src, tail(poly_pres), "py")
        js = xar_st_t9b_ext_view(src, forms, "js")
        ts = xar_st_t9b_ext_view(src, forms, "ts")
        rs = xar_st_t9b_ext_view(src, forms, "rust")
        go_out = xar_st_t9b_ext_view(src, forms, "go")
        erl_out = xar_st_t9b_ext_view(src, forms, "erl")
        cpp_out = xar_st_t9b_ext_view(src, forms, "cpp")
        cmp = xar_st_t9b_ext_view(src, forms, "compact")
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    xar_has_all(
                                                                        cmp,
                                                                        "(struct (ExtBox1 !e) (r (ExtRouter !e)))",
                                                                        "(data (ExtWrap !e) (MkW (r (ExtRouter !e))))",
                                                                        "(type (ExtAlias !e) (ExtRouter !e))",
                                                                        "(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))",
                                                                        "(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))",
                                                                        "(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))",
                                                                        "(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))",
                                                                        "(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)",
                                                                        "(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)",
                                                                        "(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)"
                                                                    )
                                                                    if al_truthy(xar_has_all(
                                                                        cpp_out,
                                                                        "struct ExtBox1 {\n  Extrouter r;\n};",
                                                                        "[[nodiscard]] inline ExtBox1 make_extbox1(Extrouter r) {",
                                                                        "using ExtAlias = Extrouter;",
                                                                        "[[nodiscard]] int64_t t9b_ext_var(Extrouter r) {",
                                                                        "[[nodiscard]] int64_t t9b_ext_io(Extrouter r) {",
                                                                        "[[nodiscard]] int64_t t9b_ext_pure(Extrouter r) {",
                                                                        "[[nodiscard]] int64_t t9b_ext_empty(Extrouter r) {",
                                                                        "[[nodiscard]] Extrouter t9b_ext_ret(Extrouter r) {",
                                                                        "[[nodiscard]] Extbox<A> t9b_ext_val(Extbox<A> r) {",
                                                                        "[[nodiscard]] int64_t t9b_ext_uniq([[maybe_unused]] Extrouter<Node> r) {"
                                                                    ))
                                                                    else None
                                                                )
                                                                if al_truthy(xar_has_all(
                                                                    erl_out,
                                                                    "make_extbox1(R) -> #extbox1{r = R}.",
                                                                    "%% -type extwrap() :: {mkw, extrouter()}.",
                                                                    "%% -type extalias() :: extrouter().",
                                                                    "% -spec t9b_ext_var(extrouter()) -> integer().",
                                                                    "% -spec t9b_ext_io(extrouter()) -> integer().",
                                                                    "% -spec t9b_ext_pure(extrouter()) -> integer().",
                                                                    "% -spec t9b_ext_empty(extrouter()) -> integer().",
                                                                    "% -spec t9b_ext_ret(extrouter()) -> extrouter().",
                                                                    "% -spec t9b_ext_val(extbox(A)) -> extbox(A).",
                                                                    "% -spec t9b_ext_uniq(extrouter(node())) -> integer()."
                                                                ))
                                                                else None
                                                            )
                                                            if al_truthy(xar_has_all(
                                                                go_out,
                                                                "type ExtBox1 struct {\n\tR Extrouter\n}",
                                                                "func makeExtbox1(r Extrouter) ExtBox1 {",
                                                                "type ExtAlias = Extrouter",
                                                                "func t9bExtVar(r Extrouter) int64 {",
                                                                "func t9bExtIo(r Extrouter) int64 {",
                                                                "func t9bExtPure(r Extrouter) int64 {",
                                                                "func t9bExtEmpty(r Extrouter) int64 {",
                                                                "func t9bExtRet(r Extrouter) Extrouter {",
                                                                "func t9bExtVal[A any](r Extbox[A]) Extbox[A] {",
                                                                "func t9bExtUniq(r Extrouter[Node]) int64 {"
                                                            ))
                                                            else None
                                                        )
                                                        if al_truthy(xar_has_all(
                                                            rs,
                                                            "pub struct ExtBox1 {\n    pub r: Extrouter,\n}",
                                                            "pub fn make_extbox1(r: Extrouter) -> ExtBox1 {",
                                                            "pub enum ExtWrap {\n    MkW(Extrouter),\n}",
                                                            "pub type ExtAlias = Extrouter;",
                                                            "pub fn t9b_ext_var(r: Extrouter) -> i64 {",
                                                            "pub fn t9b_ext_io(r: Extrouter) -> i64 {",
                                                            "pub fn t9b_ext_pure(r: Extrouter) -> i64 {",
                                                            "pub fn t9b_ext_empty(r: Extrouter) -> i64 {",
                                                            "pub fn t9b_ext_ret(r: Extrouter) -> Extrouter {",
                                                            "pub fn t9b_ext_val<A>(r: Extbox<A>) -> Extbox<A> {",
                                                            "pub fn t9b_ext_uniq(r: Extrouter<Node>) -> i64 {"
                                                        ))
                                                        else None
                                                    )
                                                    if al_truthy(xar_has_all(
                                                        ts,
                                                        "export interface ExtBox1 {\n  readonly r: Extrouter;\n}",
                                                        "export type ExtWrap = { tag: \"MkW\"; r: Extrouter };",
                                                        "export type ExtAlias = Extrouter;",
                                                        "export function t9bExtVar(r: Extrouter): bigint {",
                                                        "export function t9bExtIo(r: Extrouter): bigint {",
                                                        "export function t9bExtPure(r: Extrouter): bigint {",
                                                        "export function t9bExtEmpty(r: Extrouter): bigint {",
                                                        "export function t9bExtRet(r: Extrouter): Extrouter {",
                                                        "export function t9bExtVal<A>(r: Extbox<A>): Extbox<A> {",
                                                        "export function t9bExtUniq(r: Extrouter<Node>): bigint {"
                                                    ))
                                                    else None
                                                )
                                                if al_truthy(xar_has_all(
                                                    js,
                                                    "/** @typedef {{ tag: \"MkW\", r: Extrouter }} ExtWrap */",
                                                    "/** @typedef {Extrouter} ExtAlias */",
                                                    "/** @param {Extrouter} r @caps !e @returns {bigint} */",
                                                    "/** @param {Extrouter} r @caps !io @returns {bigint} */",
                                                    "/** @param {Extrouter} r @returns {bigint} */",
                                                    "/** @param {Extrouter} r @caps !e @returns {Extrouter} */",
                                                    "/** @template A @param {Extbox<A>} r @caps !e @returns {Extbox<A>} */",
                                                    "/** @param {Extrouter<Node>} r @caps !e @returns {bigint} */"
                                                ))
                                                else None
                                            )
                                            if al_truthy(xar_has_all(
                                                py,
                                                "class ExtBox1:\n    r: Extrouter",
                                                "type ExtAlias = Extrouter",
                                                "def t9b_ext_var(r: Extrouter) -> int:",
                                                "def t9b_ext_io(r: Extrouter) -> int:",
                                                "def t9b_ext_pure(r: Extrouter) -> int:",
                                                "def t9b_ext_empty(r: Extrouter) -> int:",
                                                "def t9b_ext_ret(r: Extrouter) -> Extrouter:",
                                                "def t9b_ext_val[A](r: Extbox[A]) -> Extbox[A]:",
                                                "def t9b_ext_uniq(r: Extrouter[Node]) -> int:"
                                            ))
                                            else None
                                        )
                                        if al_truthy(xar_has_all(
                                            py_poly,
                                            "from typing import Annotated",
                                            "def t9b_poly_vec[A](v: Annotated[list[A], 4]) -> int:"
                                        ))
                                        else None
                                    )
                                    if al_truthy(xar_st_m_has_none(cpp_out, "Extrouter<E>", "Extrouter<AlVal>", "typename A, typename E"))
                                    else None
                                )
                                if al_truthy(xar_st_m_has_none(erl_out, "extrouter(e())", "extrouter(any())"))
                                else None
                            )
                            if al_truthy(xar_st_m_has_none(go_out, "Extrouter[E]", "Extrouter[any]", "[A any, E any]"))
                            else None
                        )
                        if al_truthy(xar_st_m_has_none(rs, "Extrouter<E>", "Extrouter<Val>", "<A, E>"))
                        else None
                    )
                    if al_truthy(xar_st_m_has_none(ts, "Extrouter<E>", "Extrouter<unknown>", "<A, E>"))
                    else None
                )
                if al_truthy(xar_st_m_has_none(js, "Extrouter<E>", "Extrouter<unknown>", "Extbox<A, E>"))
                else None
            )
            if al_truthy(xar_st_m_has_none(py, "Extrouter[E]", "Extrouter[Any]", "Extbox[A, E]"))
            else None
        )

# Wave-T9B typing parity: effect-parameterized `struct`/`data`/`type` (`!e` erased in every target
# type parameter list, preserved in compact), imported or external constructors (`(ExtRouter !e)`),
# and length-indexed vectors `(vec T N)` / `(f64-vec N)` .. `(u8-vec N)` rendered idiomatically across
# all 8 targets, with live python3 and node runs (`15`), Node TS stripping, `rustc`, `gofmt`, `erlc`
# and `g++ -std=c++20` checks.
# !caps: (!io !fs !exec)
def xar_st_t9b_types_all_langs(td):
    src = xar_st_t9b_src()
    rs_src = xar_st_t9b_rs_src()
    pres = xar_parse_lisp(src)
    rs_pres = xar_parse_lisp(rs_src)
    if ((head(pres) is None) or (head(rs_pres) is None)):
        return xar_st_report("t9b-types-all-langs", None, "parse error in t9b-types-all-langs fixtures")
    else:
        forms = tail(pres)
        rs_forms = tail(rs_pres)
        return xar_st_m_render_src(src, forms, py("py")(
            js("js"),
            ts("ts"),
            rs("rust"),
            go_out(_go),
            erl_out("erl"),
            cmp_src(_cmp_src),
            cmp_ast(_cmp)
        ), (
            lambda rs_live:
                (
                    lambda cpp_out:
                        xar_with_py_js_check(
                            td,
                            "t9bty",
                            py,
                            js,
                            py_syn_ok,
                            py_syn_err,
                            js_syn_ok,
                            js_syn_err,
                            xar_st_m_with_val(td, (ts_ok(ts_err, "t9b_typing.ts", ts, "ts"))(
                                go_ok(go_err, "t9b_typing.go", go_out, "go"),
                                rs_ok(rs_err, "t9b_typing.rs", rs_live, "rust"),
                                erl_ok(erl_err, "alien_mod.erl", erl_out, "erl"),
                                cpp_ok(cpp_err, "t9b_cpp.cpp", cpp_out, "cpp")
                            ), (
                                lambda nodeb:
                                    (
                                        lambda jr:
                                            (
                                                lambda py_run:
                                                    (
                                                        lambda js_run:
                                                            (
                                                                lambda py_chk:
                                                                    (
                                                                        lambda js_chk:
                                                                            (
                                                                                lambda ts_chk:
                                                                                    (
                                                                                        lambda rs_chk:
                                                                                            (
                                                                                                lambda go_chk:
                                                                                                    (
                                                                                                        lambda erl_chk:
                                                                                                            (
                                                                                                                lambda cpp_chk:
                                                                                                                    (
                                                                                                                        lambda cmp_ok:
                                                                                                                            (
                                                                                                                                lambda ext_ok:
                                                                                                                                    (
                                                                                                                                        lambda ok:
                                                                                                                                            xar_st_report("t9b-types-all-langs", ok, (
                                                                                                                                                "effect-parameterized struct/data/type (declared and imported) and length-indexed vectors across all 8 targets + py/js run=15 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact ok"
                                                                                                                                                if al_truthy(ok)
                                                                                                                                                else (xar_st_m_okstrs("py-syn"(py_syn_ok, py_syn_err), "js-syn"(js_syn_ok, js_syn_err), "ts"(ts_ok, ts_err), "go"(go_ok, go_err), "rs"(rs_ok, rs_err), "erl"(erl_ok, erl_err), "cpp"(cpp_ok, cpp_err)) + " py-run=" + xar_st_m_tf(py_run) + " js-run=" + ("t" if al_truthy(js_run) else ("nil(" + head(tail(jr)) + "|" + nth(2, jr) + ")")) + xar_st_m_flags("py"(py_chk), "js"(js_chk), "ts-c"(ts_chk), "rs-c"(rs_chk), "go-c"(go_chk), "erl-c"(erl_chk), "cpp-c"(cpp_chk), "ext"(ext_ok), "cmp"(cmp_ok)))
                                                                                                                                            ))
                                                                                                                                    )((
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            (
                                                                                                                                                                                (
                                                                                                                                                                                    (
                                                                                                                                                                                        (
                                                                                                                                                                                            (
                                                                                                                                                                                                (
                                                                                                                                                                                                    ((ext_ok if al_truthy(cmp_ok) else None) if al_truthy(cpp_chk) else None)
                                                                                                                                                                                                    if al_truthy(erl_chk)
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(go_chk)
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(rs_chk)
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(ts_chk)
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if al_truthy(js_chk)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(py_chk)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(js_run)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(py_run)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(cpp_ok)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(erl_ok)
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(rs_ok)
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(go_ok)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(ts_ok)
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(js_syn_ok)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(py_syn_ok)
                                                                                                                                            else None
                                                                                                                                        ))
                                                                                                                            )(xar_st_t9b_ext_ok())
                                                                                                                    )(xar_st_t9b_cmp_ok(cmp_src, cmp_ast))
                                                                                                            )(xar_st_t9b_cpp_ok(cpp_out))
                                                                                                    )(xar_st_t9b_erl_ok(erl_out))
                                                                                            )(xar_st_t9b_go_ok(go_out))
                                                                                    )(xar_st_t9b_rs_ok(rs, rs_live))
                                                                            )(xar_st_t9b_ts_ok(ts))
                                                                    )(xar_st_t9b_js_ok(js))
                                                            )(xar_st_t9b_py_ok(py))
                                                    )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), "15")))
                                            )(xar_st_run_py(td, "t9b-types python", py, xar_st_t9b_py_tail(), "15"))
                                    )((
                                            (xar_skip("node", "t9b-types node", (td + "/x")), [0, "15", ""])[-1]
                                            if al_equal(nodeb, "")
                                            else sys_exec([nodeb, "-"], (js + "\n" + xar_st_t9b_js_tail()))
                                        ))
                            )(xar_which_cached("node", td)))
                        )
                )(xar_st_m_rs(src, forms, "cpp", None))
        )(xar_st_m_rs(rs_src, rs_forms, "rust", None)))

# Alien source exercising every Wave-T9C trait form: trait declarations with method headers, impls
# for several concrete types, and constrained generic headers (single, multiple and effect-variable).
def xar_st_t9c_src():
    return ("(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "\n" + "(trait (Eq a)\n" + "  (same ((x a) (y a)) -> bool))\n" + "\n" + "(trait (Show a)\n" + "  (show ((x a)) -> str))\n" + "\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n" + "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n" + "\n" + "(impl (Ord str)\n" + "  (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1))\n" + "  (def eqv ((x str) (y str)) -> bool (equal x y)))\n" + "\n" + "(impl (Eq i64)\n" + "  (def same ((x i64) (y i64)) -> bool (fx= x y)))\n" + "\n" + "(impl (Show i64)\n" + "  (def show ((x i64)) -> str (str x)))\n" + "\n" + "(def (max-of (a Ord)) ((x a) (y a)) -> a\n" + "  (if (fx> (cmp x y) 0) x y))\n" + "\n" + "(def (rank (a Eq Ord)) ((x a) (y a)) -> i64\n" + "  (cmp x y))\n" + "\n" + "(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e\n" + "  (cmp x y))\n" + "\n" + "(def main () -> i64 (fx+ (max-of 3 9) (rank 1 2)))\n")

# Python tail running the monomorphic forwarders of both `Ord` impls end to end.
def xar_st_t9c_py_tail():
    return "print(str(main()) + \":\" + str(cmp(\"a\", \"b\")))\n"

# Node tail running the monomorphic forwarders of both `Ord` impls end to end.
def xar_st_t9c_js_tail():
    return "console.log(String(main()) + \":\" + String(cmp(\"a\", \"b\")));\n"

# Assert the Python view renders traits as `Protocol` classes, impls as static-method bundles and a
# constrained header as a PEP 695 bound, with a type dispatch across the two `Ord` impls.
def xar_st_t9c_py_ok(py):
    return xar_st_m_chk(py, _has(
        "from typing import Protocol",
        "class Ord[A](Protocol):",
        "    def cmp(self, x: A, y: A) -> int: ...",
        "    def eqv(self, x: A, y: A) -> bool: ...",
        "class Show[A](Protocol):",
        "def ord_i64_cmp(x: int, y: int) -> int:",
        "class Ord_i64:",
        "    cmp = staticmethod(ord_i64_cmp)",
        "class Ord_str:",
        "    cmp = staticmethod(ord_str_cmp)",
        "def cmp(x, y):",
        "    if isinstance(x, int) and not isinstance(x, bool):",
        "        return ord_i64_cmp(x, y)",
        "    return ord_str_cmp(x, y)",
        "def max_of[A: Ord](x: A, y: A) -> A:",
        "# requires: A: Eq + Ord",
        "def rank[A](x: A, y: A) -> int:",
        "def tagged[A: Ord, B: Show](x: A, y: A, tag: B) -> int:"
    ), _no("trait(", "impl("))

# Assert the JavaScript view renders a trait as a JSDoc typedef, an impl as a frozen dictionary and
# a bare trait-method call as a `typeof` dispatch.
def xar_st_t9c_js_ok(js):
    return xar_st_m_chk(js, _has(
        " * @typedef {Object} Ord",
        " * @property {(x: A, y: A) => bigint} cmp",
        " * @property {(x: A) => string} show",
        "const Ord_i64 = Object.freeze({ cmp: ordI64Cmp, eqv: ordI64Eqv });",
        "const Ord_str = Object.freeze({ cmp: ordStrCmp, eqv: ordStrEqv });",
        "function cmp(x, y) {",
        "  if (typeof x === \"bigint\") {",
        "    return ordI64Cmp(x, y);",
        "@requires A: Ord",
        "const show = showI64Show;"
    ), _no("trait("))

# Assert the TypeScript view renders a trait as an exported interface, an impl as a typed dictionary
# and constrained headers as `extends` bounds (intersection for several constraints).
def xar_st_t9c_ts_ok(ts):
    return xar_st_m_chk(ts, _has(
        "export interface Ord<A = unknown> {",
        "  cmp(x: A, y: A): bigint;",
        "  eqv(x: A, y: A): boolean;",
        "export interface Show<A = unknown> {",
        "  show(x: A): string;",
        "const Ord_i64: Ord<bigint> = { cmp: ordI64Cmp, eqv: ordI64Eqv };",
        "const Ord_str: Ord<string> = { cmp: ordStrCmp, eqv: ordStrEqv };",
        "export function maxOf<A extends Ord>(x: A, y: A): A {",
        "export function rank<A extends Eq & Ord>(x: A, y: A): bigint {",
        "export function tagged<A extends Ord, B extends Show>(x: A, y: A, tag: B): bigint {"
    ), _no("impl("))

# Assert the Rust view renders a real `trait`, real `impl` blocks and trait-bounded generics whose
# method calls resolve through the bound.
def xar_st_t9c_rs_ok(rs):
    return xar_st_m_chk(rs, _has(
        "pub trait Ord {",
        "    fn cmp(x: Self, y: Self) -> i64;",
        "    fn eqv(x: Self, y: Self) -> bool;",
        "pub trait Show {",
        "    fn show(x: Self) -> String;",
        "impl Ord for i64 {",
        "    fn cmp(x: i64, y: i64) -> i64 {",
        "impl Ord for String {",
        "impl Eq for i64 {",
        "pub fn max_of<A: Ord + Clone>(x: A, y: A) -> A {",
        "    if (A::cmp(x.clone(), y.clone()) > 0) {",
        "pub fn rank<A: Eq + Ord + Clone>(x: A, y: A) -> i64 {",
        "pub fn tagged<A: Ord + Clone, B: Show + Clone>(x: A, y: A, tag: B) -> i64 {"
    ), _no("pub fn al_toplevel", "pub fn cmp(x: i64"))

# Assert the Go view renders a trait as a constraint interface, an impl as a dictionary type with a
# conformance check, and constrained generics as bounded type parameters.
def xar_st_t9c_go_ok(go):
    return xar_st_m_chk(go, _has(
        "type Ord[A any] interface {",
        "\tcmp(x A, y A) int64",
        "\teqv(x A, y A) bool",
        "type Show[A any] interface {",
        "type OrdI64 struct{}",
        "func (OrdI64) cmp(x int64, y int64) int64 {",
        "\treturn ordI64Cmp(x, y)",
        "var _ Ord[int64] = OrdI64{}",
        "var _ Ord[string] = OrdStr{}",
        "// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)\nfunc maxOf[A any](x A, y A) A {",
        "func rank[A any](x A, y A) int64 {",
        "func tagged[A any, B any](x A, y A, tag B) int64 {",
        "func show(x any) string {"
    ), _no("func init() {\n\ttrait"))

# Assert the Erlang view documents the trait as callbacks, emits per-impl functions, dispatches a
# multi-impl method with guards and forwards a single-impl one directly.
def xar_st_t9c_erl_ok(erl):
    return xar_st_m_chk(erl, _has(
        "% -callback cmp(A, A) -> integer().",
        "% -callback show(A) -> string().",
        "ord_i64_cmp(X, Y) ->",
        "ord_str_cmp(X, Y) ->",
        "cmp(X, Y) when is_integer(X) ->",
        "    ord_i64_cmp(X, Y);",
        "    ord_str_cmp(X, Y).",
        "show(X) ->",
        "% requires: A: Ord",
        "% requires: A: Eq + Ord"
    ), _no("al_toplevel"))

# Assert the C++20 view renders a trait as a concept over the impls' overload set, hoists the impl
# prototypes above it and spells constrained generics as terse or `requires` template headers.
def xar_st_t9c_cpp_ok(cpp):
    return xar_st_m_chk(cpp, _has(
        "#include <concepts>",
        "concept Ord = requires(A cmp_x, A cmp_y, A eqv_x, A eqv_y) {",
        "  { cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
        "  { eqv(eqv_x, eqv_y) } -> std::convertible_to<bool>;",
        "concept Show = requires(A show_x) {",
        "[[nodiscard]] int64_t cmp(int64_t x, int64_t y);",
        "[[nodiscard]] int64_t cmp(int64_t x, int64_t y) {",
        "template <Ord A>",
        "requires (Eq<A> && Ord<A>)",
        "[[nodiscard]] int64_t rank(A x, A y) {"
    ), _no("xar_init_"))

# Assert both compact paths round-trip the trait, impl and constrained generic headers unchanged,
# the source-backed path keeping the declaration casing and the AST path the parsed lowercase names.
def xar_st_t9c_cmp_ok(cmp_src, cmp_ast):
    return (
        xar_has_all(
            cmp_ast,
            "(trait (ord a) (cmp ((x a) (y a)) -> i64)",
            "(impl (ord i64)",
            "(def cmp ((x i64) (y i64)) -> i64",
            "(def (max-of (a ord)) ((x a) (y a)) -> a",
            "(def (rank (a eq ord)) ((x a) (y a)) -> i64",
            "(def (tagged (a ord) (b show) !e)"
        )
        if al_truthy(xar_has_all(
            cmp_src,
            "(trait (Ord a)",
            "  (cmp ((x a) (y a)) -> i64)",
            "(impl (Ord i64)",
            "(impl (Ord str)",
            "(def (max-of (a Ord)) ((x a) (y a)) -> a",
            "(def (rank (a Eq Ord)) ((x a) (y a)) -> i64",
            "(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e"
        ))
        else None
    )

# Alien source for the Wave-T9C edge battery: a method-free trait, an empty impl, a trait method
# whose bare name an ordinary function already owns, an impl declared before its trait, and a
# single-impl method reached by a bare call.
def xar_st_t9c_edge_src():
    return ("(trait (Empty a))\n" + "(impl (Empty i64))\n" + "(impl (Late i64)\n" + "  (def tick ((x i64)) -> i64 (fx+ x 1)))\n" + "(trait (Late a)\n" + "  (tick ((x a)) -> i64))\n" + "(def cmp ((a i64) (b i64)) -> i64 (fx- a b))\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64))\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(trait (Show a)\n" + "  (show ((x a)) -> str))\n" + "(impl (Show i64)\n" + "  (def show ((x i64)) -> str (str x)))\n" + "(def main () -> i64 (fx+ (cmp 5 2) (tick 1)))\n")

# Assert the edge battery renders a method-free trait as a satisfiable concept, keeps an ordinary
# function that owns a trait method's name as the only holder of that name, and still reaches a
# single-impl method from a bare call.
def xar_st_t9c_edge_ok(py, rs, go_out, cpp):
    return (
        (
            (
                xar_st_m_chk(go_out, _has("type Empty[A any] interface {", "var _ Empty[int64] = EmptyI64{}", "func tick(x any) int64 {"), _no("func cmp(x int64, y int64) int64 {"))
                if al_truthy(xar_st_m_chk(py, _has(
                    "class Empty[A](Protocol):",
                    "    pass",
                    "class Empty_i64:",
                    "def cmp(a: int, b: int) -> int:",
                    "tick = late_i64_tick"
                ), _no("cmp = ord_i64_cmp")))
                else None
            )
            if al_truthy(xar_st_m_chk(rs, _has(
                "pub trait Empty {",
                "pub fn cmp(a: i64, b: i64) -> i64 {",
                "impl Ord for i64 {",
                "pub fn tick<A: Late>(x: A) -> i64 {",
                "    A::tick(x)"
            ), _no("pub fn cmp(x: i64, y: i64)")))
            else None
        )
        if al_truthy(xar_has_all(
            cpp,
            "concept Empty = true;",
            "[[nodiscard]] int64_t ord_cmp(int64_t x, int64_t y);",
            "{ ord_cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
            "[[nodiscard]] int64_t cmp(int64_t a, int64_t b) {",
            "[[nodiscard]] int64_t tick(int64_t x) {"
        ))
        else None
    )

# Render and live-validate the Wave-T9C edge battery, the shapes a trait with no methods, a name
# already owned by an ordinary function, and an impl preceding its trait would otherwise break.
# !caps: (!io !fs !exec)
def xar_st_t9c_edge_check(td):
    src = xar_st_t9c_edge_src()
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return [None, "parse error in t9c edge battery"]
    else:
        forms = tail(pres)
        return xar_st_m_render_src(src, forms, py("py")(rs("rust"), go_out(_go), cpp("cpp")), xar_st_m_with_val(td, (rs_ok(rs_err, "t9c_edge.rs", rs, "rust"))(
            go_ok(go_err, "t9c_edge.go", go_out, "go"),
            cpp_ok(cpp_err, "t9c_edge_cpp.cpp", cpp, "cpp")
        ), (
            lambda txt_ok:
                (
                    lambda ok:
                        [
                            ok,
                            (xar_st_m_okstrs("edge-rs"(rs_ok, rs_err), "edge-go"(go_ok, go_err), "edge-cpp"(cpp_ok, cpp_err)) + " edge-txt=" + xar_st_m_tf(txt_ok))
                        ]
                )((
                        ((txt_ok if al_truthy(cpp_ok) else None) if al_truthy(go_ok) else None)
                        if al_truthy(rs_ok)
                        else None
                    ))
        )(xar_st_t9c_edge_ok(py, rs, go_out, cpp))))

# Wave-T9C trait parity: lightweight traits, impls for several concrete types and constrained
# generic headers rendered idiomatically across all 8 targets, with live python3 and node runs
# (`8:1`), Node TS stripping, `rustc`, `gofmt`, `erlc` and `g++ -std=c++20` checks.
# !caps: (!io !fs !exec)
def xar_st_t9c_traits_all_langs(td):
    src = xar_st_t9c_src()
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("t9c-traits-all-langs", None, "parse error in t9c-traits-all-langs fixture")
    else:
        forms = tail(pres)
        return xar_st_m_render_src(src, forms, py("py")(
            js("js"),
            ts("ts"),
            rs("rust"),
            go_out(_go),
            erl_out("erl"),
            cmp_src(_cmp_src),
            cmp_ast(_cmp),
            cpp_out("cpp")
        ), xar_with_py_js_check(
            td,
            "t9ctr",
            py,
            js,
            py_syn_ok,
            py_syn_err,
            js_syn_ok,
            js_syn_err,
            xar_st_m_with_val(td, (ts_ok(ts_err, "t9c_traits.ts", ts, "ts"))(
                go_ok(go_err, "t9c_traits.go", go_out, "go"),
                rs_ok(rs_err, "t9c_traits.rs", rs, "rust"),
                erl_ok(erl_err, "alien_mod.erl", erl_out, "erl"),
                cpp_ok(cpp_err, "t9c_cpp.cpp", cpp_out, "cpp")
            ), (
                lambda nodeb:
                    (
                        lambda jr:
                            (
                                lambda py_run:
                                    (
                                        lambda js_run:
                                            (
                                                lambda py_chk:
                                                    (
                                                        lambda js_chk:
                                                            (
                                                                lambda ts_chk:
                                                                    (
                                                                        lambda rs_chk:
                                                                            (
                                                                                lambda go_chk:
                                                                                    (
                                                                                        lambda erl_chk:
                                                                                            (
                                                                                                lambda cpp_chk:
                                                                                                    (
                                                                                                        lambda cmp_ok:
                                                                                                            (
                                                                                                                lambda edge:
                                                                                                                    (
                                                                                                                        lambda edge_ok:
                                                                                                                            (
                                                                                                                                lambda ok:
                                                                                                                                    xar_st_report("t9c-traits-all-langs", ok, (
                                                                                                                                        "lightweight traits, impls and constrained generics across all 8 targets + py/js run=8:1 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact + edge battery ok"
                                                                                                                                        if al_truthy(ok)
                                                                                                                                        else (xar_st_m_okstrs("py-syn"(py_syn_ok, py_syn_err), "js-syn"(js_syn_ok, js_syn_err), "ts"(ts_ok, ts_err), "go"(go_ok, go_err), "rs"(rs_ok, rs_err), "erl"(erl_ok, erl_err), "cpp"(cpp_ok, cpp_err)) + xar_st_m_flags("py-run"(py_run), "js-run"(js_run), "py"(py_chk), "js"(js_chk), "ts-c"(ts_chk), "rs-c"(rs_chk), "go-c"(go_chk), "erl-c"(erl_chk), "cpp-c"(cpp_chk), "cmp"(cmp_ok)) + " " + al_at(edge, 1))
                                                                                                                                    ))
                                                                                                                            )((
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            (
                                                                                                                                                                                (
                                                                                                                                                                                    (
                                                                                                                                                                                        (
                                                                                                                                                                                            ((edge_ok if al_truthy(cmp_ok) else None) if al_truthy(cpp_chk) else None)
                                                                                                                                                                                            if al_truthy(erl_chk)
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(go_chk)
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if al_truthy(rs_chk)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(ts_chk)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(js_chk)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(py_chk)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(js_run)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(py_run)
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(cpp_ok)
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(erl_ok)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(rs_ok)
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(go_ok)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(ts_ok)
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_truthy(js_syn_ok)
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(py_syn_ok)
                                                                                                                                    else None
                                                                                                                                ))
                                                                                                                    )(al_at(edge, 0))
                                                                                                            )(xar_st_t9c_edge_check(td))
                                                                                                    )(xar_st_t9c_cmp_ok(cmp_src, cmp_ast))
                                                                                            )(xar_st_t9c_cpp_ok(cpp_out))
                                                                                    )(xar_st_t9c_erl_ok(erl_out))
                                                                            )(xar_st_t9c_go_ok(go_out))
                                                                    )(xar_st_t9c_rs_ok(rs))
                                                            )(xar_st_t9c_ts_ok(ts))
                                                    )(xar_st_t9c_js_ok(js))
                                            )(xar_st_t9c_py_ok(py))
                                    )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), "8:1")))
                            )(xar_st_run_py(td, "t9c-traits python", py, xar_st_t9c_py_tail(), "8:1"))
                    )((
                            (xar_skip("node", "t9c-traits node", (td + "/x")), [0, "8:1", ""])[-1]
                            if al_equal(nodeb, "")
                            else sys_exec([nodeb, "-"], (js + "\n" + xar_st_t9c_js_tail()))
                        ))
            )(xar_which_cached("node", td)))
        ))

# Alien fixture for W10-Render gap (a): multi-type-param same-trait calls, non-zero dispatch index,
# local let aliasing and shadowing, local method shadowing, concrete args, and 3-param + `!e`.
def xar_st_w10_a_src():
    return ("(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "(trait (Tag a) (tag-it ((k i64) (v a)) -> i64))\n" + "(trait (Size a) (size ((x a)) -> i64))\n" + "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if (equal x y) 0 1)))\n" + "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1)))\n" + "(impl (Tag i64) (def tag-it ((k i64) (v i64)) -> i64 (fx+ k v)))\n" + "(impl (Tag bool) (def tag-it ((k i64) (v bool)) -> i64 (if (equal v t) k 0)))\n" + "(impl (Size i64) (def size ((x i64)) -> i64 x))\n" + "(data OptI64 (OptNone) (OptSome (v i64)))\n" + "(def (both (a Ord) (b Ord)) ((x a) (y b)) -> i64\n" + "  (let ((z y))\n" + "    (fx+ (cmp x x) (fx+ (cmp y y) (fx+ (cmp z y) (cmp 5 2))))))\n" + "(def (both-tag (a Tag) (b Tag)) ((x a) (y b)) -> i64\n" + "  (fx+ (tag-it 1 x) (tag-it 2 y)))\n" + "(def (shadow-var (a Ord) (b Ord)) ((x a) (y b)) -> i64\n" + "  (let ((x y)) (cmp x x)))\n" + "(def (shadow-method (a Ord)) ((x a)) -> i64\n" + "  (let ((cmp (lambda ((u i64)) -> i64 (fx+ u 1)))) (cmp 5)))\n" + "(def (concrete-let (a Ord)) ((x a)) -> i64\n" + "  (let ((k 5) (s \"a\")) (fx+ (cmp x x) (fx+ (cmp k 2) (fx+ (cmp (fx+ 1 2) 3) (cmp s \"b\"))))))\n" + "(def (shadow-bind-match (a Size)) ((x a) (o OptI64)) -> i64\n" + "  (fx+ (size x) (fx+ (bind (x y) (values 5 6) (fx+ (size x) y)) (match o ((OptSome x) (size x)) (OptNone 0)))))\n" + "(def (three-eff (a Ord) (b Ord) (c Ord) !e) ((x a) (y b) (z c)) -> i64 !e\n" + "  (fx+ (cmp x x) (fx+ (cmp y y) (cmp z z))))\n" + "(def main () -> i64\n" + "  (fx+ (both 10 t) (fx+ (both-tag 5 t) (fx+ (shadow-var 1 t) (fx+ (shadow-method 2) (fx+ (concrete-let 3) (fx+ (shadow-bind-match 4 (OptSome 7)) (three-eff 1 t 2))))))))\n")

# Alien fixture for W10-Render gap (b1): impl for an undeclared trait must never invent `impl Ghost`.
def xar_st_w10_b1_src():
    return ("(impl (Ghost i64) (def boo ((x i64)) -> i64 (fx+ x 1)))\n" + "(def main () -> i64 (boo 5))\n")

# Alien fixture for W10-Render gap (b2): function-typed trait params (including Self-referencing fn
# types and repeated calls through a constrained generic) across Rust, C++20, Go, TS, Py, and Erl.
def xar_st_w10_b2_src():
    return ("(trait (Fold a)\n" + "  (fold1 ((x a) (f (fn (a i64) i64))) -> i64)\n" + "  (fold2 ((x a) (g (fn (i64) i64))) -> i64))\n" + "(impl (Fold i64)\n" + "  (def fold1 ((x i64) (f (fn (i64 i64) i64))) -> i64 (f x 1))\n" + "  (def fold2 ((x i64) (g (fn (i64) i64))) -> i64 (g x)))\n" + "(def (run-fold (a Fold)) ((x a) (f (fn (a i64) i64)) (g (fn (i64) i64))) -> i64\n" + "  (fx+ (fold1 x f) (fx+ (fold1 x f) (fold2 x g))))\n" + "(def main () -> i64\n" + "  (run-fold 5 (lambda ((a i64) (b i64)) -> i64 (fx+ a b)) (lambda ((n i64)) -> i64 (fx* n 2))))\n")

# Alien fixture for W10-Render gap (c1): multi-method trait with different impl parameter names,
# polymorphic `-> a` return, and zero-arg method across C++20, Go, TS, Py, and Erl.
def xar_st_w10_c1_src():
    return ("(trait (Pick a)\n" + "  (choose ((a1 a) (a2 a)) -> a)\n" + "  (tag ((k i64) (v a)) -> i64)\n" + "  (zero () -> i64))\n" + "(impl (Pick i64)\n" + "  (def choose ((x i64) (y i64)) -> i64 (if (fx> x y) x y))\n" + "  (def tag ((k i64) (n i64)) -> i64 (fx+ k n))\n" + "  (def zero () -> i64 0))\n" + "(impl (Pick str)\n" + "  (def choose ((s1 str) (s2 str)) -> str s1)\n" + "  (def tag ((k i64) (s str)) -> i64 (fx+ k (len s)))\n" + "  (def zero () -> i64 1))\n" + "(def main () -> i64 (fx+ (choose 3 7) (fx+ (tag 1 \"hi\") (zero))))\n")

# Alien fixture for W10-Render gap (c2): length-indexed vectors `(vec i64 4)`, `(f64-vec 4)`,
# `(f64-vec 8)`, and `i64` (with `(vec i64 4)` declared before `(f64-vec 4)`) plus constrained
# generic with `!e` and sized-vector parameters.
def xar_st_w10_c2_src():
    return ("(trait (Score a)\n" + "  (score ((x a)) -> i64)\n" + "  (pair-up ((x a) (v (f64-vec 4))) -> (vec a 2)))\n" + "(impl (Score (vec i64 4))\n" + "  (def score ((x (vec i64 4))) -> i64 (fx+ (at x 0) 100))\n" + "  (def pair-up ((x (vec i64 4)) (v (f64-vec 4))) -> (vec (vec i64 4) 2) (vec x x)))\n" + "(impl (Score (f64-vec 4))\n" + "  (def score ((x (f64-vec 4))) -> i64 (int (f64-vec-ref x 0)))\n" + "  (def pair-up ((x (f64-vec 4)) (v (f64-vec 4))) -> (vec (f64-vec 4) 2) (vec x v)))\n" + "(impl (Score (f64-vec 8))\n" + "  (def score ((x (f64-vec 8))) -> i64 (fx+ (int (f64-vec-ref x 0)) 10))\n" + "  (def pair-up ((x (f64-vec 8)) (v (f64-vec 4))) -> (vec (f64-vec 8) 2) (vec x x)))\n" + "(impl (Score i64)\n" + "  (def score ((x i64)) -> i64 (fx+ x 1000))\n" + "  (def pair-up ((x i64) (v (f64-vec 4))) -> (vec i64 2) (vec x x)))\n" + "(def (combo (a Score) !e) ((x a) (ws (f64-vec 4)) (xs (vec a 3))) -> i64 !e\n" + "  (fx+ (score x) (int (f64-vec-ref ws 0))))\n" + "(def main () -> i64\n" + "  (let ((v4 (f64-vec-from-list (list 1.0 2.0 3.0 4.0)))\n" + "        (v8 (f64-vec-from-list (list 2.0 0.0 0.0 0.0 0.0 0.0 0.0 0.0)))\n" + "        ((vi (vec i64 4)) (vec 3 4 5 6)))\n" + "    (fx+ (score v4) (fx+ (score v8) (fx+ (score vi) (score 4))))))\n")

# Alien fixture for W10-Render gap (c3): inline module containing a trait, impl, and constrained def.
def xar_st_w10_c3_src():
    return ("(module m\n" + "  (export Ord cmp use-cmp)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "  (def (use-cmp (a Ord)) ((x a) (y a)) -> i64 (cmp x y)))\n" + "(def main () -> i64 (m/use-cmp 5 3))\n")

# Validate W10-Render gap (a) and (b1)/(b2) in Rust plus cross-backend checks on (b1)/(b2).
# !caps: (!io !fs !exec)
def xar_st_w10_ab_check(td):
    sa = xar_st_w10_a_src()
    sb1 = xar_st_w10_b1_src()
    sb2 = xar_st_w10_b2_src()
    pa = xar_parse_lisp(sa)
    pb1 = xar_parse_lisp(sb1)
    pb2 = xar_parse_lisp(sb2)
    if ((head(pa) is None) or (head(pb1) is None) or (head(pb2) is None)):
        return [None, "parse error in w10 ab fixtures"]
    else:
        rsa = xar_st_m_rs(sa, tail(pa), "rust", None)
        return xar_st_m_render_src(sb1, tail(pb1), rsb1("rust")(gob1(_go), tsb1("ts"), pyb1("py")), xar_st_m_render_src(sb2, tail(pb2), rsb2("rust")(cppb2("cpp")), xar_st_m_with_val(td, (oka(ea, "w10_a.rs", rsa, "rust"))(
            okb1(eb1, "w10_b1.rs", rsb1, "rust"),
            okb2(eb2, "w10_b2.rs", rsb2, "rust"),
            okcb2(ecb2, "w10_b2_cpp.cpp", cppb2, "cpp"),
            okgb1(egb1, "w10_b1.go", gob1, "go"),
            oktb1(etb1, "w10_b1.ts", tsb1, "ts")
        ), (
            lambda a_txt:
                (
                    lambda b1_txt:
                        (
                            lambda b2_txt:
                                (
                                    lambda ok:
                                        [
                                            ok,
                                            (xar_st_m_okstrs("a-rs"(oka, ea), "b1-rs"(okb1, eb1), "b2-rs"(okb2, eb2), "b2-cpp"(okcb2, ecb2), "b1-go"(okgb1, egb1), "b1-ts"(oktb1, etb1)) + xar_st_m_flags("a-txt"(a_txt), "b1-txt"(b1_txt), "b2-txt"(b2_txt)))
                                        ]
                                )((
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            ((b2_txt if al_truthy(b1_txt) else None) if al_truthy(a_txt) else None)
                                                            if al_truthy(oktb1)
                                                            else None
                                                        )
                                                        if al_truthy(okgb1)
                                                        else None
                                                    )
                                                    if al_truthy(okcb2)
                                                    else None
                                                )
                                                if al_truthy(okb2)
                                                else None
                                            )
                                            if al_truthy(okb1)
                                            else None
                                        )
                                        if al_truthy(oka)
                                        else None
                                    ))
                        )((
                                xar_str_contains_p(cppb2, "std::type_identity_t<std::function<int64_t(A, int64_t)>>")
                                if al_truthy(xar_st_m_chk(rsb2, _has(
                                    "fn fold1(x: Self, f: impl Fn(Self, i64) -> i64) -> i64 where Self: Sized;",
                                    "fn fold2(x: Self, g: impl Fn(i64) -> i64) -> i64;",
                                    "A::fold1(x.clone(), &f)",
                                    "A::fold2(x.clone(), &g)"
                                ), _no("f.clone()")))
                                else None
                            ))
                )((
                        (
                            al_bool((not al_truthy(xar_str_contains_p(gob1, "var _ Ghost")))) and
                            (
                                al_bool((not al_truthy(xar_str_contains_p(tsb1, ": Ghost<")))) and
                                al_bool((not al_truthy(xar_str_contains_p(pyb1, "from typing import Protocol"))))
                            )
                        )
                        if al_truthy(xar_st_m_chk(rsb1, _has("pub fn ghost_i64_boo"), _no("impl Ghost", "as Ghost")))
                        else None
                    ))
        )(xar_has_all(
                rsa,
                "A::cmp(x.clone(), x.clone())",
                "B::cmp(y.clone(), y.clone())",
                "B::cmp(z.clone(), y.clone())",
                "cmp(5, 2)",
                "A::tag_it(1, x.clone())",
                "B::tag_it(2, y.clone())",
                "B::cmp(x_2.clone(), x_2.clone())",
                "cmp(5)",
                "cmp(k, 2)",
                "cmp(al_wrap((1 + 2)), 3)",
                "cmp(s.to_string(), \"b\".to_string())",
                "A::size(x.clone())",
                "size(x_2)",
                "C::cmp(z.clone(), z.clone())"
            )))))

# Validate W10-Render gap (c) across C++20, Go, TS, Py, JS, and Erlang including live 1120 runs.
# !caps: (!io !fs !exec)
def xar_st_w10_c_check(td):
    sc1 = xar_st_w10_c1_src()
    sc2 = xar_st_w10_c2_src()
    sc3 = xar_st_w10_c3_src()
    pc1 = xar_parse_lisp(sc1)
    pc2 = xar_parse_lisp(sc2)
    pc3 = xar_parse_lisp(sc3)
    if ((head(pc1) is None) or (head(pc2) is None) or (head(pc3) is None)):
        return [None, "parse error in w10 c fixtures"]
    else:
        return xar_st_m_render_src(sc1, tail(pc1), c1_cpp("cpp")(c1_go(_go)), xar_st_m_render_src(sc2, tail(pc2), c2_cpp("cpp")(c2_go(_go), c2_ts("ts"), c2_py("py"), c2_js("js"), c2_erl("erl")), xar_st_m_render_src(sc3, tail(pc3), c3_erl("erl")(c3_go(_go)), (
            lambda fg1, fg2, fg3, ft2, fe2:
                (write_file(fg1, c1_go), write_file(fg2, c2_go), write_file(fg3, c3_go), write_file(ft2, c2_ts), write_file(fe2, c2_erl), (
                    lambda okc1, ec1:
                        (
                            lambda okc2, ec2:
                                (
                                    lambda okg1, eg1:
                                        (
                                            lambda okg2, eg2:
                                                (
                                                    lambda okg3, eg3:
                                                        (
                                                            lambda okt2, et2:
                                                                (
                                                                    lambda oke2, ee2:
                                                                        (xar_safe_unlink(fe2), xar_safe_unlink(xar_path_join(td, "alien_mod.beam")), write_file(fe2, c3_erl), (
                                                                            lambda oke3, ee3:
                                                                                (xar_safe_unlink(fg1), xar_safe_unlink(fg2), xar_safe_unlink(fg3), xar_safe_unlink(ft2), xar_safe_unlink(fe2), xar_safe_unlink(xar_path_join(td, "alien_mod.beam")), (
                                                                                    lambda nodeb:
                                                                                        (
                                                                                            lambda jr:
                                                                                                (
                                                                                                    lambda py_run:
                                                                                                        (
                                                                                                            lambda js_run:
                                                                                                                (
                                                                                                                    lambda c1_txt:
                                                                                                                        (
                                                                                                                            lambda c2_txt:
                                                                                                                                (
                                                                                                                                    lambda c3_txt:
                                                                                                                                        (
                                                                                                                                            lambda ok:
                                                                                                                                                [
                                                                                                                                                    ok,
                                                                                                                                                    (xar_st_m_okstrs("c1-cpp"(okc1, ec1), "c2-cpp"(okc2, ec2), "g"(okg1, eg1)) + "/" + xar_okstr(okg2, eg2) + "/" + xar_okstr(okg3, eg3) + " ts=" + xar_okstr(okt2, et2) + " erl=" + xar_okstr(oke2, ee2) + "/" + xar_okstr(oke3, ee3) + xar_st_m_flags("py-run"(py_run), "js-run"(js_run), "txt"(c1_txt)) + "/" + xar_st_m_tf(c2_txt) + "/" + xar_st_m_tf(c3_txt))
                                                                                                                                                ]
                                                                                                                                        )((
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            (
                                                                                                                                                                                (
                                                                                                                                                                                    ((c3_txt if al_truthy(c2_txt) else None) if al_truthy(c1_txt) else None)
                                                                                                                                                                                    if al_truthy(js_run)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(py_run)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(oke3)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(oke2)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(okt2)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(okg3)
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(okg2)
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(okg1)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(okc2)
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(okc1)
                                                                                                                                                else None
                                                                                                                                            ))
                                                                                                                                )((
                                                                                                                                        xar_str_contains_p(c3_go, "return m__ordI64Cmp(x, y)")
                                                                                                                                        if al_truthy(xar_str_contains_p(c3_erl, "m__cmp(X, Y)."))
                                                                                                                                        else None
                                                                                                                                    ))
                                                                                                                        )((
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        xar_str_contains_p(c2_cpp, "score_f64_vec_8_score")
                                                                                                                                        if al_truthy(xar_has_all(
                                                                                                                                            c2_erl,
                                                                                                                                            "element(1, X) =:= al_vec",
                                                                                                                                            "length(element(2, X)) =:= 4",
                                                                                                                                            "length(element(2, X)) =:= 8",
                                                                                                                                            "is_float(hd(element(2, X)))"
                                                                                                                                        ))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(xar_has_all(
                                                                                                                                        c2_go,
                                                                                                                                        "len(x.([]float64 /* len=4 */)) == 4",
                                                                                                                                        "len(x.([]float64 /* len=8 */)) == 8",
                                                                                                                                        "func pairUp(x any, v any) any {"
                                                                                                                                    ))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_truthy(xar_has_all(
                                                                                                                                    c2_ts,
                                                                                                                                    "x instanceof Float64Array && x.length === 4",
                                                                                                                                    "x instanceof Float64Array && x.length === 8",
                                                                                                                                    "Array.isArray(x) && x.length === 4"
                                                                                                                                ))
                                                                                                                                else None
                                                                                                                            ))
                                                                                                                )((
                                                                                                                        xar_str_contains_p(c1_cpp, "pick_str_zero()")
                                                                                                                        if al_truthy(xar_st_m_chk(c1_go, _has(
                                                                                                                            "func choose(x any, y any) any {",
                                                                                                                            "return pickStrChoose(x.(string), y.(string))",
                                                                                                                            "return pickStrTag(k.(int64), n.(string))"
                                                                                                                        ), _no("s1.(string)")))
                                                                                                                        else None
                                                                                                                    ))
                                                                                                        )((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), "1120")))
                                                                                                )(xar_st_run_py(td, "w10-c2 python", c2_py, "print(main())\n", "1120"))
                                                                                        )((
                                                                                                (xar_skip("node", "w10-c2 node", (td + "/x")), [0, "1120", ""])[-1]
                                                                                                if al_equal(nodeb, "")
                                                                                                else sys_exec([nodeb, "-"], (c2_js + "\nconsole.log(String(main()));\n"))
                                                                                            ))
                                                                                )(xar_which_cached("node", td)))[-1]
                                                                        )(*(xar_validate_erl(fe2, td))))[-1]
                                                                )(*(xar_validate_erl(fe2, td)))
                                                        )(*(xar_validate_ts(ft2)))
                                                )(*(xar_validate_go(fg3)))
                                        )(*(xar_validate_go(fg2)))
                                )(*(xar_validate_go(fg1)))
                        )(*(xar_st_cpp_check_one(td, "w10_c2_cpp", c2_cpp)))
                )(*(xar_st_cpp_check_one(td, "w10_c1_cpp", c1_cpp))))[-1]
        )(xar_path_join(td, "w10_c1.go"), xar_path_join(td, "w10_c2.go"), xar_path_join(td, "w10_c3.go"), xar_path_join(td, "w10_c2.ts"), xar_path_join(td, "alien_mod.erl")))))

# Self-test case 44: W10-Render gaps (a) Rust multi-type-param same-trait qualification, (b) no
# invented Rust impls for undeclared traits and `(fn ...)` trait params, and (c) multi-method,
# effect + trait, sized-vector dispatch, and module-scoped trait fixes across all backends.
# !caps: (!io !fs !exec)
def xar_st_w10_render_gaps(td):
    ab = xar_st_w10_ab_check(td)
    cc = xar_st_w10_c_check(td)
    ok = (al_at(cc, 0) if al_truthy(al_at(ab, 0)) else None)
    return xar_st_report("w10-render-gaps", ok, (
        "Rust multi-tp same-trait + undeclared-trait + fn-param + C++20/Go/TS/Py/Erl multi-method/eff/sized-vec/module ok (py/js run=1120)"
        if al_truthy(ok)
        else (al_at(ab, 1) + " " + al_at(cc, 1))
    ))

# Execute rendered JavaScript plus a driver tail under `node` (skipping cleanly when absent) and
# compare trimmed stdout against `want`.
# !caps: (!io !fs !exec)
def xar_st_run_js(td, label, js, tail_2, want):
    nodeb = xar_which_cached("node", td)
    if al_equal(nodeb, ""):
        xar_skip("node", label, (td + "/x"))
        return True
    else:
        r = sys_exec([nodeb, "-"], (js + "\n" + tail_2 + "\n"))
        return (al_bool(al_num_eq(head(r), 0)) and al_equal(xar_trim(head(tail(r))), want))

# Strip TypeScript annotations via Node `stripTypeScriptTypes` and execute under ESM Node,
# comparing trimmed stdout against `want` (skipping cleanly when unavailable).
# !caps: (!io !fs !exec)
def xar_st_run_ts(td, label, ts, tail_2, want):
    nodeb = xar_which_cached("node", td)
    if al_equal(nodeb, ""):
        xar_skip("node", label, (td + "/x"))
        return True
    else:
        tp = xar_path_join(td, ("run_" + label + ".ts"))
        _w = write_file(tp, (ts + "\n" + tail_2 + "\n"))
        js_cmd = ("const fs=require('fs'), m=require('module'), cp=require('child_process');" + "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}" + "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});" + "const r=cp.spawnSync(process.execPath,['--input-type=module'],{input:out,encoding:'utf8'});" + "if(r.status!==0){process.stderr.write(r.stderr||'ts exec failed');process.exit(r.status||1);}" + "process.stdout.write(r.stdout||'');")
        r = sys_exec([nodeb, "-e", js_cmd, tp], "")
        xar_safe_unlink(tp)
        if (al_num_eq(head(r), 0) and al_equal(nth(1, r), "NO_STRIP_TS")):
            xar_skip("node(stripTypeScriptTypes)", label, (td + "/x"))
            return True
        else:
            return (al_bool(al_num_eq(head(r), 0)) and al_equal(xar_trim(head(tail(r))), want))

# Compile and execute a rendered C++20 program plus a `main()` driver under `g++ -std=c++20 -Werror`.
# !caps: (!io !fs !exec)
def xar_st_run_cpp_one(td, stem, cpp, tail_2, want):
    cp = xar_path_join(td, (stem + ".cpp"))
    write_file(cp, (cpp + "\n" + tail_2 + "\n"))
    ok, _err = xar_compile_run_cpp("g++", cp, td, (want + "\n"))
    xar_safe_unlink(cp)
    return ok

# Render one multi-impl trait fixture to py/js/ts/erl/cpp and execute all 5 targets, asserting exact
# Alien parity on every target.
# !caps: (!io !fs !exec)
def xar_st_t10_run5(td, stem, src, py_tail, js_tail, ts_tail, cpp_tail, py_want, js_want, erl_want, cpp_want):
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return [None, (stem + ":parse-err")]
    else:
        forms = tail(pres)
        return xar_st_m_render_src(src, forms, py("py")(js("js"), ts("ts"), erl("erl"), cpp("cpp")), (
            lambda ok_py:
                (
                    lambda ok_js:
                        (
                            lambda ok_ts:
                                (
                                    lambda ok_erl:
                                        (
                                            lambda ok_cpp:
                                                (
                                                    lambda ok:
                                                        [
                                                            ok,
                                                            (stem + "=" + ("P" if al_truthy(ok_py) else "p") + ("J" if al_truthy(ok_js) else "j") + ("T" if al_truthy(ok_ts) else "t") + ("E" if al_truthy(ok_erl) else "e") + ("C" if al_truthy(ok_cpp) else "c"))
                                                        ]
                                                )((
                                                        (
                                                            ((ok_cpp if al_truthy(ok_erl) else None) if al_truthy(ok_ts) else None)
                                                            if al_truthy(ok_js)
                                                            else None
                                                        )
                                                        if al_truthy(ok_py)
                                                        else None
                                                    ))
                                        )(xar_st_run_cpp_one(td, (stem + "_cpp"), cpp, cpp_tail, cpp_want))
                                )(xar_st_run_erl(td, (stem + "-erl"), erl, "alien_mod:main()", erl_want))
                        )(xar_st_run_ts(td, (stem + "-ts"), ts, ts_tail, js_want))
                )(xar_st_run_js(td, (stem + "-js"), js, js_tail, js_want))
        )(xar_st_run_py(td, (stem + "-py"), py, py_tail, py_want)))

# Self-test case 45: M4 multi-impl trait dispatch parity across Python, JS, TS, Erlang, and C++20
# covering `sym`+`bool`, multi-`struct` (`Point`+`Box`), multi-ADT (`Color`+`Shape`+`i64`), `bool`+`str`,
# module-scoped ADT (`geo/Color`+`i64`, M-C), and fail-closed TS dispatch on identical-field structs (M-D).
# !caps: (!io !fs !exec)
def xar_st_t10_multi_impl_traits(td):
    s_sb = ("(trait (Rank a) (rank ((x a)) -> i64))\n" + "(impl (Rank sym) (def rank ((x sym)) -> i64 (len (str x))))\n" + "(impl (Rank bool) (def rank ((x bool)) -> i64 (if x 1 0)))\n" + "(def main () -> (list i64)\n" + "  (let (((f bool) nil))\n" + "    (list (rank 'abc) (rank 'z) (rank t) (rank f) (rank (equal 1 2)))))\n")
    s_st = ("(struct Point (px i64) (py i64))\n" + "(struct Box (w i64) (h i64))\n" + "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (- (+ (Point-px x) (Point-py x)) (+ (Point-px y) (Point-py y)))))\n" + "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (* (Box-w x) (Box-h x)) (* (Box-w y) (Box-h y)))))\n" + "(def main () -> (list i64)\n" + "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (b1 (make-Box 2 3)) (b2 (make-Box 1 1)))\n" + "    (list (cmp p1 p2) (cmp p2 p1) (cmp b1 b2) (cmp b2 b2))))\n")
    s_adt = ("(data Color (Red (shade i64)) (Blue (shade i64)))\n" + "(data Shape Zero (Circle (r i64)) (Square (s i64)))\n" + "(trait (Rank a) (rank ((x a)) -> i64))\n" + "(impl (Rank Color) (def rank ((x Color)) -> i64 (match x ((Red s) s) ((Blue s) (+ 100 s)))))\n" + "(impl (Rank Shape) (def rank ((x Shape)) -> i64 (match x (Zero 0) ((Circle r) (* 3 r)) ((Square s) (* s s)))))\n" + "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n" + "(def (twice (a Rank)) ((x a)) -> i64 (* 2 (rank x)))\n" + "(def main () -> (list i64)\n" + "  (list (rank (Red 3)) (rank (Blue 3)) (rank (Zero)) (rank (Circle 4)) (rank (Square 5)) (rank 7) (twice (Red 4)) (twice (Blue 4))))\n")
    s_bs = ("(trait (Show a) (sh ((x a)) -> str))\n" + "(impl (Show bool) (def sh ((x bool)) -> str (if x \"TRUE\" \"FALSE\")))\n" + "(impl (Show str) (def sh ((x str)) -> str (cat \"S:\" x)))\n" + "(def (wrap (a Show)) ((x a)) -> str (sh x))\n" + "(def main () -> (list str)\n" + "  (let (((f bool) nil))\n" + "    (list (sh t) (sh f) (sh (equal 1 2)) (sh \"abc\") (wrap t) (wrap f) (wrap \"hi\"))))\n")
    s_mod = ("(module geo\n" + "  (export Color Red Blue)\n" + "  (data Color (Red (shade i64)) (Blue (shade i64))))\n" + "(trait (Rank a) (rank ((x a)) -> i64))\n" + "(impl (Rank geo/Color) (def rank ((x geo/Color)) -> i64 (match x ((geo/Red s) s) ((geo/Blue s) (+ 100 s)))))\n" + "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n" + "(def main () -> (list i64) (list (rank (geo/Red 5)) (rank (geo/Blue -3)) (rank 7)))\n")
    s_dup = ("(struct Point (x i64) (y i64))\n" + "(struct Vec2 (x i64) (y i64))\n" + "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (+ (- (Point-x x) (Point-x y)) (- (Point-y x) (Point-y y)))))\n" + "(impl (Ord Vec2) (def cmp ((x Vec2) (y Vec2)) -> i64 (- (* (Vec2-x x) (Vec2-y x)) (* (Vec2-x y) (Vec2-y y)))))\n" + "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" + "(def main () -> (list i64)\n" + "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (v1 (make-Vec2 2 3)) (v2 (make-Vec2 1 1)))\n" + "    (list (cmp p1 p2) (cmp v1 v2) (cmp 10 3))))\n")
    cpp_vec_i64 = ("#include <iostream>\n" + "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }")
    cpp_vec_str = cpp_vec_i64
    r1 = xar_st_t10_run5(td, "t10_sb", s_sb, "print(main())", "console.log(main().map(String).join(','));", "console.log(main().map(String).join(','));", cpp_vec_i64, "[3, 1, 1, 0, 0]", "3,1,1,0,0", "[3,1,1,0,0]", "3,1,1,0,0")
    r2 = xar_st_t10_run5(td, "t10_st", s_st, "make_point = Point\nmake_box = Box\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nbox_w = lambda b: b.w\nbox_h = lambda b: b.h\nprint(main())", "const makePoint=(px,py)=>new Point(px,py), makeBox=(w,h)=>new Box(w,h), pointPx=p=>p.px, pointPy=p=>p.py, boxW=b=>b.w, boxH=b=>b.h; console.log(main().map(String).join(','));", "const makePoint=(px:bigint,py:bigint):Point=>({px,py}), makeBox=(w:bigint,h:bigint):Box=>({w,h}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py, boxW=(b:Box)=>b.w, boxH=(b:Box)=>b.h; console.log(main().map(String).join(','));", cpp_vec_i64, "[-7, 7, 5, 0]", "-7,7,5,0", "[-7,7,5,0]", "-7,7,5,0")
    r3 = xar_st_t10_run5(td, "t10_adt", s_adt, "print(main())", "console.log(main().map(String).join(','));", "console.log(main().map(String).join(','));", cpp_vec_i64, "[3, 103, 0, 12, 25, 1007, 8, 208]", "3,103,0,12,25,1007,8,208", "[3,103,0,12,25,1007,8,208]", "3,103,0,12,25,1007,8,208")
    r4 = xar_st_t10_run5(td, "t10_bs", s_bs, "print(main())", "console.log(main().join(','));", "console.log(main().join(','));", cpp_vec_str, "['TRUE', 'FALSE', 'FALSE', 'S:abc', 'TRUE', 'FALSE', 'S:hi']", "TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi", "[\"TRUE\",\"FALSE\",\"FALSE\",\"S:abc\",\"TRUE\",\"FALSE\",\"S:hi\"]", "TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi")
    r5 = xar_st_t10_run5(td, "t10_mod", s_mod, "print(main())", "console.log(main().map(String).join(','));", "console.log(main().map(String).join(','));", cpp_vec_i64, "[5, 97, 1007]", "5,97,1007", "[5,97,1007]", "5,97,1007")
    p_dup = xar_parse_lisp(s_dup)
    r6 = (
        [None, "t10_dup:parse-err"]
        if (head(p_dup) is None)
        else (
            lambda fs:
                xar_st_m_render_src(s_dup, fs, py("py")(js("js"), ts("ts"), erl("erl"), cpp("cpp")), (
                    lambda ok_py:
                        (
                            lambda ok_js:
                                (
                                    lambda ok_ts_txt:
                                        (
                                            lambda ok_ts_run:
                                                (
                                                    lambda ok_erl:
                                                        (
                                                            lambda ok_cpp:
                                                                (
                                                                    lambda ok6:
                                                                        [
                                                                            ok6,
                                                                            ("t10_dup=" + ("P" if al_truthy(ok_py) else "p") + ("J" if al_truthy(ok_js) else "j") + ("T" if (al_truthy(ok_ts_txt) and al_truthy(ok_ts_run)) else "t") + ("E" if al_truthy(ok_erl) else "e") + ("C" if al_truthy(ok_cpp) else "c"))
                                                                        ]
                                                                )((
                                                                        (
                                                                            (
                                                                                ((ok_cpp if al_truthy(ok_erl) else None) if al_truthy(ok_ts_run) else None)
                                                                                if al_truthy(ok_ts_txt)
                                                                                else None
                                                                            )
                                                                            if al_truthy(ok_js)
                                                                            else None
                                                                        )
                                                                        if al_truthy(ok_py)
                                                                        else None
                                                                    ))
                                                        )(xar_st_run_cpp_one(td, "t10_dup_cpp", cpp, cpp_vec_i64, "-7,5,7"))
                                                )(xar_st_run_erl(td, "t10_dup-erl", erl, "alien_mod:main()", "[-7,5,7]"))
                                        )(xar_st_run_ts(td, "t10_dup-ts", ts, ("const makePoint=(x:bigint,y:bigint):Point=>({x,y}), makeVec2=(x:bigint,y:bigint):Vec2=>({x,y}), pointX=(p:Point)=>p.x, pointY=(p:Point)=>p.y, vec2X=(v:Vec2)=>v.x, vec2Y=(v:Vec2)=>v.y;\n" + "let e1='', e2='';\n" + "try { cmp(makePoint(1n,2n), makePoint(5n,5n)); } catch (e: any) { e1 = e.message; }\n" + "try { cmp(makeVec2(2n,3n), makeVec2(1n,1n)); } catch (e: any) { e2 = e.message; }\n" + "console.log(String(cmp(10n,3n)) + '|' + String(e1.includes('ambiguous')) + '|' + String(e2.includes('ambiguous')));\n"), "7|true|true"))
                                )(xar_st_m_chk(ts, _has("ambiguous TypeScript struct dispatch for cmp: Point, Vec2"), _no("export const cmp =")))
                        )(xar_st_run_js(td, "t10_dup-js", js, "const makePoint=(x,y)=>new Point(x,y), makeVec2=(x,y)=>new Vec2(x,y), pointX=p=>p.x, pointY=p=>p.y, vec2X=v=>v.x, vec2Y=v=>v.y; console.log(main().map(String).join(','));", "-7,5,7"))
                )(xar_st_run_py(td, "t10_dup-py", py, "make_point = Point\nmake_vec2 = Vec2\npoint_x = lambda p: p.x\npoint_y = lambda p: p.y\nvec2_x = lambda v: v.x\nvec2_y = lambda v: v.y\nprint(main())", "[-7, 5, 7]")))
        )(tail(p_dup))
    )
    ok = (
        (
            (
                ((al_at(r6, 0) if al_truthy(al_at(r5, 0)) else None) if al_truthy(al_at(r4, 0)) else None)
                if al_truthy(al_at(r3, 0))
                else None
            )
            if al_truthy(al_at(r2, 0))
            else None
        )
        if al_truthy(al_at(r1, 0))
        else None
    )
    ok_t10 = xar_st_report("t10-multi-impl-traits", ok, (
        "sym+bool, struct+struct, multi-ADT+i64, bool+str, module-ADT, and TS identical-field fail-closed dispatch verified across Py/JS/TS/Erl/C++20"
        if al_truthy(ok)
        else (al_at(r1, 1) + " " + al_at(r2, 1) + " " + al_at(r3, 1) + " " + al_at(r4, 1) + " " + al_at(r5, 1) + " " + al_at(r6, 1))
    ))
    ok_mod = xar_st_t9c_mod_traits(td)
    return (ok_mod if al_truthy(ok_t10) else None)

# Validate and execute a rendered Go program with `go build` (printing `goCheck(7, 2)`), reporting `[SKIP]` if `go` is absent.
# !caps: (!io !fs !exec)
def xar_st_run_go_ex(td, tag: str, src: str, tail_2: str, want: str):
    gob = xar_which_cached("go", (td + "/x"))
    if al_equal(gob, ""):
        xar_skip("go", (tag + " go build"), (td + "/x"))
        return True
    else:
        pkg_line = "package alien\n"
        pos = string_find(src, pkg_line, 0)
        main_hdr = "package main\nimport \"fmt\"\nfunc main() { fmt.Println(goCheck(7, 2)) }\n"
        full0 = (
            (al_sub(src, 0, pos) + main_hdr + al_sub(src, al_wrap((pos + al_len(pkg_line))), al_len(src)))
            if (pos >= 0)
            else src
        )
        full = ((full0 + "\n" + tail_2 + "\n") if (al_len(tail_2) > 0) else full0)
        gp = xar_path_join(td, (tag + "_main.go"))
        bin = xar_path_join(td, (tag + "_bin"))
        write_file(gp, full)
        bres = sys_exec([gob, "build", "-o", bin, gp], "")
        xar_safe_unlink(gp)
        if (not al_num_eq(head(bres), 0)):
            xar_safe_unlink(bin)
            return None
        else:
            rres = sys_exec([bin], "")
            xar_safe_unlink(bin)
            return (al_bool(al_num_eq(head(rres), 0)) and al_equal(xar_trim(head(tail(rres))), want))

# Validate and execute a rendered Go program without extra helper shims.
# !caps: (!io !fs !exec)
def xar_st_run_go(td, tag: str, src: str, want: str):
    return xar_st_run_go_ex(td, tag, src, "", want)

# Verify same-named struct impls across modules (`m/Pt` and `n/Pt` implementing `a/Show`) across
# Python, JS, TS, Erlang, and Go with live execution and zero impl-record label collisions.
# !caps: (!io !fs !exec)
def xar_st_t9c_same_struct(td):
    s_same_st = ("(module a\n" + "  (export Show show)\n" + "  (trait (Show a) (show ((x a)) -> i64)))\n" + "(module m\n" + "  (import a)\n" + "  (export Pt mk)\n" + "  (struct Pt (x i64))\n" + "  (def mk ((x i64)) -> Pt (make-pt x))\n" + "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n" + "(module n\n" + "  (import a)\n" + "  (export Pt mk)\n" + "  (struct Pt (u i64) (v i64))\n" + "  (def mk ((y i64)) -> Pt (make-pt y y))\n" + "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n" + "(import a)\n" + "(import m :as mm)\n" + "(import n :as nn)\n" + "(def main () -> (list i64) (list (show (mm/mk 3)) (show (nn/mk 4))))\n")
    s_go_st = ("(module a\n" + "  (export Show show)\n" + "  (trait (Show a) (show ((x a)) -> i64)))\n" + "(module m\n" + "  (import a)\n" + "  (export Pt mk)\n" + "  (struct Pt (x i64))\n" + "  (def mk ((x i64)) -> Pt (make-pt x))\n" + "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n" + "(module n\n" + "  (import a)\n" + "  (export Pt mk)\n" + "  (struct Pt (u i64) (v i64))\n" + "  (def mk ((y i64)) -> Pt (make-pt y y))\n" + "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n" + "(import a)\n" + "(import m :as mm)\n" + "(import n :as nn)\n" + "(def go-check ((a i64) (b i64)) -> i64 (+ (* 1000 (show (mm/mk a))) (show (nn/mk b))))\n")
    p_st = xar_parse_lisp(s_same_st)
    p_go = xar_parse_lisp(s_go_st)
    if ((head(p_st) is None) or (head(p_go) is None)):
        return [None, "same_struct=parse-err"]
    else:
        return xar_st_m_render_src(s_same_st, tail(p_st), py("py")(js("js"), ts("ts"), erl("erl")), (
            lambda go_src, _a, _b, _c, _d:
                (
                    lambda fg:
                        (write_file(fg, go_src), (
                            lambda ok_gf, _e_gf:
                                (xar_safe_unlink(fg), (
                                    lambda ok_py_txt:
                                        (
                                            lambda ok_py_run:
                                                (
                                                    lambda ok_js_txt:
                                                        (
                                                            lambda ok_js_run:
                                                                (
                                                                    lambda ok_ts_run:
                                                                        (
                                                                            lambda ok_erl_run:
                                                                                (
                                                                                    lambda ok_go_txt:
                                                                                        (
                                                                                            lambda ok_go_run:
                                                                                                (
                                                                                                    lambda ok:
                                                                                                        [
                                                                                                            ok,
                                                                                                            ("same_struct=" + ("P" if (al_truthy(ok_py_txt) and al_truthy(ok_py_run)) else "p") + ("J" if (al_truthy(ok_js_txt) and al_truthy(ok_js_run)) else "j") + ("T" if al_truthy(ok_ts_run) else "t") + ("E" if al_truthy(ok_erl_run) else "e") + ("G" if (al_truthy(ok_gf) and al_truthy(ok_go_txt) and al_truthy(ok_go_run)) else "g"))
                                                                                                        ]
                                                                                                )((
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            ((ok_go_run if al_truthy(ok_go_txt) else None) if al_truthy(ok_gf) else None)
                                                                                                                            if al_truthy(ok_erl_run)
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(ok_ts_run)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(ok_js_run)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(ok_js_txt)
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(ok_py_run)
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(ok_py_txt)
                                                                                                        else None
                                                                                                    ))
                                                                                        )(xar_st_run_go_ex(td, "t9c_st_go", go_src, "func m__ptX(p M__Pt) int64 { return p.X }\nfunc n__ptU(p N__Pt) int64 { return p.U }\nfunc n__ptV(p N__Pt) int64 { return p.V }", "1007104"))
                                                                                )(xar_has_all(go_src, "type A__ShowMPt struct{}", "type A__ShowNPt struct{}"))
                                                                        )(xar_st_run_erl(td, "t9c_st_erl", erl, "alien_mod:main()", "[1003,108]"))
                                                                )(xar_st_run_ts(td, "t9c_st_ts", ts, "const makePt=(a:bigint,b?:bigint):any=>b===undefined?{x:a}:{u:a,v:b}, ptX=(p:any)=>p.x, ptU=(p:any)=>p.u, ptV=(p:any)=>p.v; console.log(main().map(String).join(','));", "1003,108"))
                                                        )(xar_st_run_js(td, "t9c_st_js", js, "const m__makePt=x=>new M__Pt(x), n__makePt=(u,v)=>new N__Pt(u,v), m__ptX=p=>p.x, n__ptU=p=>p.u, n__ptV=p=>p.v; console.log(main().map(String).join(','));", "1003,108"))
                                                )(xar_has_all(js, "const A__Show_m_pt =", "const A__Show_n_pt ="))
                                        )(xar_st_run_py(td, "t9c_st_py", py, "m__make_pt = M__Pt\nn__make_pt = N__Pt\nm__pt_x = lambda p: p.x\nn__pt_u = lambda p: p.u\nn__pt_v = lambda p: p.v\nprint(main())", "[1003, 108]"))
                                )(xar_has_all(py, "class A__Show_m_pt:", "class A__Show_n_pt:")))[-1]
                        )(*(xar_validate_go(fg))))[-1]
                )(xar_path_join(td, "t9c_same_struct.go"))
        )(*(xar_render_go_program_src(s_go_st, tail(p_go), None))))

# Self-test case 46: module-scoped traits, same-name traits across modules, cross-module caller impls
# through constrained generics (C++20 prototype hoisting), and same-named struct impls across modules
# across all 7 targets (Python, JS, TS, Rust, Go, C++20, and Erlang) with live execution checks.
# !caps: (!io !fs !exec)
def xar_st_t9c_mod_traits(td):
    s_exp = ("(module m\n" + "  (export Ord)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" + "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n" + "(import m)\n" + "(def main () -> (list i64) (list (cmp 7 2) (m/cmp 2 7) (cmp \"abc\" \"z\")))\n")
    s_same = ("(module m\n" + "  (export Ord cmp)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n" + "(module n\n" + "  (export Ord cmp)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n" + "(import m :as mm)\n" + "(import n :as nn)\n" + "(def main () -> (list i64) (list (mm/cmp 7 2) (nn/cmp 7 2)))\n")
    s_cross = ("(module m\n" + "  (export Ord cmp)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n" + "(import m :only (Ord cmp))\n" + "(struct Box (w i64))\n" + "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n" + "(def main () -> (list i64) (list (cmp 9 4) (m/cmp 1 3) (cmp (make-box 7) (make-box 2))))\n")
    s_caller_gen = ("(module m\n" + "  (export Ord twice)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" + "  (def (twice (a Ord)) ((x a) (y a)) -> i64 (+ (cmp x y) (cmp x y))))\n" + "(import m)\n" + "(struct Box (w i64))\n" + "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n" + "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n" + "(def main () -> (list i64) (list (twice 5 2) (twice \"abcd\" \"z\") (twice (make-box 7) (make-box 2))))\n")
    s_go = ("(module m\n" + "  (export Ord)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" + "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n" + "(module n\n" + "  (export Ord cmp)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n" + "(import m)\n" + "(import n :as nn)\n" + "(def go-check ((a i64) (b i64)) -> i64 (+ (* 100 (cmp a b)) (+ (* 10 (m/cmp b a)) (+ (cmp \"abc\" \"z\") (nn/cmp a b)))))\n")
    cpp_vec_i64 = ("#include <iostream>\n" + "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }")
    r1 = xar_st_t10_run5(td, "t9c_mod_exp", s_exp, "print(main())", "console.log(main().map(String).join(','));", "console.log(main().map(String).join(','));", cpp_vec_i64, "[5, -5, 2]", "5,-5,2", "[5,-5,2]", "5,-5,2")
    r2 = xar_st_t10_run5(td, "t9c_mod_same", s_same, "print(main())", "console.log(main().map(String).join(','));", "console.log(main().map(String).join(','));", cpp_vec_i64, "[5, 9]", "5,9", "[5,9]", "5,9")
    r3 = xar_st_t10_run5(td, "t9c_mod_cross", s_cross, "make_box = Box\nbox_w = lambda b: b.w\nprint(main())", "const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));", "const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));", cpp_vec_i64, "[5, -2, 5]", "5,-2,5", "[5,-2,5]", "5,-2,5")
    r4 = xar_st_t10_run5(td, "t9c_mod_caller_gen", s_caller_gen, "make_box = Box\nbox_w = lambda b: b.w\nprint(main())", "const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));", "const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));", cpp_vec_i64, "[6, 6, 10]", "6,6,10", "[6,6,10]", "6,6,10")
    r5 = xar_st_t9c_same_struct(td)
    p_same = xar_parse_lisp(s_same)
    p_cross = xar_parse_lisp(s_cross)
    p_go = xar_parse_lisp(s_go)
    if ((head(p_same) is None) or (head(p_cross) is None) or (head(p_go) is None)):
        return xar_st_report("t9c-mod-traits", None, "parse error in t9c-mod-traits fixtures")
    else:
        rs_same, _a1, _b1, _c1, _d1 = xar_render_program_src(s_same, tail(p_same), "rust", None)
        rs_cross, _a2, _b2, _c2, _d2 = xar_render_program_src(s_cross, tail(p_cross), "rust", None)
        go_src, _a3, _b3, _c3, _d3 = xar_render_go_program_src(s_go, tail(p_go), None)
        fr = xar_path_join(td, "t9c_mod_same.rs")
        fg = xar_path_join(td, "t9c_mod_traits.go")
        write_file(fr, rs_same)
        write_file(fg, go_src)
        ok_rs, e_rs = xar_validate_rust(fr, td)
        ok_gf, e_gf = xar_validate_go(fg)
        xar_safe_unlink(fr)
        xar_safe_unlink(fg)
        ok_go_run = xar_st_run_go(td, "t9c_mod_go", go_src, "461")
        ok_rs_txt = xar_has_all(rs_cross, "use crate::m::{Ord, cmp};", "impl crate::m::Ord for Box {")
        ok_go_txt = xar_has_all(
            go_src,
            "type M__Ord[A any] interface {",
            "type N__Ord[A any] interface {",
            "type M__OrdI64 struct{}",
            "type N__OrdI64 struct{}",
            "func m__cmp(",
            "func n__cmp("
        )
        ok = (
            (
                (
                    (
                        (
                            (
                                (
                                    ((ok_go_txt if al_truthy(ok_rs_txt) else None) if al_truthy(ok_go_run) else None)
                                    if al_truthy(ok_gf)
                                    else None
                                )
                                if al_truthy(ok_rs)
                                else None
                            )
                            if al_truthy(al_at(r5, 0))
                            else None
                        )
                        if al_truthy(al_at(r4, 0))
                        else None
                    )
                    if al_truthy(al_at(r3, 0))
                    else None
                )
                if al_truthy(al_at(r2, 0))
                else None
            )
            if al_truthy(al_at(r1, 0))
            else None
        )
        return xar_st_report("t9c-mod-traits", ok, (
            "module-scoped traits (export, same-name m/n, cross-module impl, caller-side generic C++20, same-named struct impls) verified live across Py/JS/TS/Erl/C++20 + rustc + gofmt + go build"
            if al_truthy(ok)
            else (al_at(r1, 1) + " " + al_at(r2, 1) + " " + al_at(r3, 1) + " " + al_at(r4, 1) + " " + al_at(r5, 1) + " rs=" + xar_okstr(ok_rs, e_rs) + " gofmt=" + xar_okstr(ok_gf, e_gf) + " go-run=" + ("t" if al_truthy(ok_go_run) else "nil") + " rs-txt=" + ("t" if al_truthy(ok_rs_txt) else "nil") + " go-txt=" + ("t" if al_truthy(ok_go_txt) else "nil"))
        ))

# Executable Wave-T11 fixture: `int`/`number`/`num` signatures, single, multiple and 3-deep
# supertraits, defaults inherited and overridden (one written with `defun`, one returning the type
# variable from no argument), and parameterized impls over `(list a)`, nested lists and `(pair a b)`.
def xar_st_t11_run_src():
    return ("(struct Point (px i64) (py i64))\n" + "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" + "(trait (Show a) (shw ((x a)) -> str))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (lt ((x a) (y a)) -> bool)\n" + "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" + "(trait (Pretty a) :super ((Eq a) (Show a))\n" + "  (def pretty ((x a)) -> str (cat \"<\" (shw x) \">\"))\n" + "  (defun twice ((x a)) -> str (cat (shw x) (shw x))))\n" + "(trait (Top a) :super (Pretty a)\n" + "  (def top ((x a)) -> str (cat (pretty x) (twice x))))\n" + "(trait (Zero a)\n" + "  (zero () -> a)\n" + "  (def dup-zero () -> a (zero)))\n" + "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" + "(impl (Eq Point) (def eqv ((x Point) (y Point)) -> bool (and (= (Point-px x) (Point-px y)) (= (Point-py x) (Point-py y)))))\n" + "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (and (= (len x) (len y)) (eqv (list-head-or x 0) (list-head-or y 0)))))\n" + "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n" + "(impl (Show i64) (def shw ((x i64)) -> str (str x)))\n" + "(impl (Show Point) (def shw ((x Point)) -> str (cat \"P\" (str (Point-px x)))))\n" + "(impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> str (cat \"L\" (str (len x)))))\n" + "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" + "(impl (Ord Point)\n" + "  (def lt ((x Point) (y Point)) -> bool (< (Point-px x) (Point-px y)))\n" + "  (def le ((x Point) (y Point)) -> bool (<= (Point-py x) (Point-py y))))\n" + "(impl (Pretty i64))\n" + "(impl (Pretty Point) (def pretty ((x Point)) -> str (cat \"[\" (shw x) \"]\")))\n" + "(impl (Top i64))\n" + "(trait (Tag a) (tag ((x a)) -> str))\n" + "(impl (Tag num) (def tag ((x num)) -> str \"num\"))\n" + "(impl (Tag f64) (def tag ((x f64)) -> str \"f64\"))\n" + "(impl (Tag int) (def tag ((x int)) -> str \"int\"))\n" + "(impl (Zero i64) (def zero () -> i64 0))\n" + "(def (le3 (a Ord)) ((x a) (y a) (z a)) -> bool (and (le x y) (le y z)))\n" + "(def bump ((n int)) -> int (+ n 1))\n" + "(def keep ((k number)) -> number k)\n" + "(def add-num ((a num) (b num)) -> num (+ a b))\n" + "(def sq ((n int)) -> int (* n n))\n" + "(def b2i ((b bool)) -> i64 (if b 1 0))\n" + "(def main () -> (list i64)\n" + "  (let* ((p1 (make-Point 5 1)) (p2 (make-Point 1 2)) (p3 (make-Point 1 9)) (p4 (make-Point 5 2))\n" + "         ((l12 (list i64)) (list 1 2)) ((l15 (list i64)) (list 1 5)) ((l22 (list i64)) (list 2 2))\n" + "         ((n1 (list (list i64))) (list (list 1 2) (list 3))) ((n2 (list (list i64))) (list (list 9 9) (list 4))))\n" + "    (list (b2i (le 1 2)) (b2i (le 2 1)) (b2i (le 2 2)) (b2i (le p1 p2)) (b2i (le p3 p4))\n" + "          (b2i (le3 1 2 3)) (b2i (eqv l12 l15)) (b2i (eqv l12 l22)) (bump 41) (keep 7) (b2i (eqv n1 n2)) (dup-zero) (add-num 30 12))))\n" + "(def strs () -> (list str)\n" + "  (let (((l3 (list i64)) (list 1 2 3)))\n" + "    (list (pretty 7) (pretty (make-Point 3 4)) (twice 7) (twice (make-Point 3 4)) (shw l3) (top 5) (tag 42) (tag 3.5) (str (sq 3037000500)))))\n")

# Typed Wave-T11 fixture whose Rust, Go and C++20 views are complete programs: every rendered
# signature (defaults, parameterized impls, `int`, `num`, `number`) is called, and `big` / `bad`
# must fail loudly (int overflow, int mixed with f64) instead of answering wrongly.
def xar_st_t11_typed_src():
    return ("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" + "(trait (Show a) (shw ((x a)) -> i64))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (lt ((x a) (y a)) -> bool)\n" + "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" + "(trait (Pretty a) :super ((Eq a) (Show a))\n" + "  (def pretty ((x a)) -> i64 (+ 1 (shw x)))\n" + "  (defun twice ((x a)) -> i64 (* 2 (shw x))))\n" + "(trait (Top a) :super (Pretty a)\n" + "  (def top ((x a)) -> i64 (+ (shw x) (pretty x))))\n" + "(trait (Zero a)\n" + "  (zero () -> a)\n" + "  (def unit () -> a)\n" + "  (def dup-zero () -> a (zero)))\n" + "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" + "(impl (Show i64) (def shw ((x i64)) -> i64 x))\n" + "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" + "(impl (Pretty i64) (def twice ((x i64)) -> i64 (* 3 x)))\n" + "(impl (Top i64))\n" + "(impl (Zero i64) (def zero () -> i64 0) (def unit () -> i64 1))\n" + "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (= (len x) (len y))))\n" + "(impl ((a Ord)) (Ord (list a)) (def lt ((x (list a)) (y (list a))) -> bool (< (len x) (len y))))\n" + "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n" + "(def (ge (a Ord)) ((x a) (y a)) -> bool (le y x))\n" + "(def sq ((n int)) -> int (* n n))\n" + "(def bump ((n int)) -> int (+ n 1))\n" + "(def add-num ((a num) (b number)) -> num (+ a b))\n" + "(def keep ((k number)) -> number k)\n" + "(def b2i ((b bool)) -> i64 (if b 1 0))\n" + "(def drive ((l1 (list i64)) (l2 (list i64)) (l3 (list i64)) (l4 (list i64))) -> i64\n" + "  (+ (b2i (le 1 2)) (* 10 (b2i (le 2 1))) (* 100 (b2i (eqv l1 l2))) (* 1000 (b2i (le l3 l4)))\n" + "     (pretty 7) (twice 7) (top 7) (b2i (ge 2 1)) (dup-zero) (unit)))\n" + "(def dint () -> int (bump (sq 1000)))\n" + "(def dnum () -> num (add-num (keep 30) 12))\n" + "(def big () -> int (sq (sq (sq 3037000500))))\n" + "(def bad () -> num (add-num 1 2.5))\n")

# Module-scoped Wave-T11 fixture: a top-level defaulting trait implemented inside one module, and a
# defaulting trait declared, implemented and called inside another.
def xar_st_t11_mod_src():
    return ("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (lt ((x a) (y a)) -> bool)\n" + "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" + "(module m1\n" + "  (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" + "  (impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" + "  (def run1 () -> bool (le 1 2)))\n" + "(module m2\n" + "  (trait (Area a)\n" + "    (area ((x a)) -> i64)\n" + "    (def dbl-area ((x a)) -> i64 (* 2 (area x))))\n" + "  (impl (Area i64) (def area ((x i64)) -> i64 (* x x)))\n" + "  (def run2 () -> i64 (dbl-area 3)))\n" + "(def main () -> i64 (if (m1/run1) (m2/run2) 0))\n")

# Name-collision Wave-T11 fixture: user declarations already named like every synthesized name
# (`AlienInt`, `AlienNum`, `AlInt`, `OrdDefaults`, `Ord_i64`, `ord-default-le`).
def xar_st_t11_col_src():
    return ("(struct AlienInt (v i64))\n" + "(struct AlienNum (v i64))\n" + "(struct AlInt (v i64))\n" + "(struct OrdDefaults (v i64))\n" + "(struct Ord_i64 (v i64))\n" + "(def ord-default-le ((x i64) (y i64)) -> bool (= x y))\n" + "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (lt ((x a) (y a)) -> bool)\n" + "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" + "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" + "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" + "(trait (Tag a) (def tag ((x a)) -> str (str \"AlienSelfTy fn foo<T>(x)\")))\n" + "(impl (Tag i64))\n" + "(impl ((a Tag)) (Tag (list a)) (def tag ((x (list a))) -> str (str \"fn bar<U>(y)\")))\n" + "(trait (Fmt a) (fmt ((x a)) -> i64))\n" + "(impl (Fmt int) (def fmt ((x int)) -> i64 1))\n" + "(impl (Fmt i64) (def fmt ((x i64)) -> i64 2))\n" + "(def bump ((n int)) -> int (+ n 1))\n" + "(def fmt1 () -> i64 (fmt (bump 0)))\n" + "(def keep ((k num)) -> num k)\n" + "(def main () -> i64 (if (le 1 2) (if (ord-default-le 5 5) 2 1) 0))\n")

# Rust driver for the typed fixture: a `main` printing every result and catching the two expected
# panics (the view defines `al_truthy` itself).
def xar_st_t11_rs_tail():
    return ("fn main() {\n" + "    println!(\"{}|{}|{}\", drive(vec![1, 2], vec![3, 4], vec![1, 2], vec![5, 6, 7]), dint(), dnum());\n" + "    std::panic::set_hook(Box::new(|_| {}));\n" + "    println!(\"{}|{}\", if std::panic::catch_unwind(|| big()).is_err() { \"overflow\" } else { \"wrapped\" },\n" + "             if std::panic::catch_unwind(|| bad()).is_err() { \"mixed\" } else { \"silent\" });\n" + "}\n")

# C++20 driver for the typed fixture, catching the two expected exceptions.
def xar_st_t11_cpp_tail():
    return ("#include <iostream>\n" + "int main() {\n" + "  std::cout << drive({1, 2}, {3, 4}, {1, 2}, {5, 6, 7}) << \"|\" << dint() << \"|\" << dnum().iv << \"\\n\";\n" + "  const char* a = \"wrapped\"; const char* b = \"silent\";\n" + "  try { (void)big(); } catch (const std::overflow_error&) { a = \"overflow\"; }\n" + "  try { (void)bad(); } catch (const std::domain_error&) { b = \"mixed\"; }\n" + "  std::cout << a << \"|\" << b << \"\\n\";\n" + "  return 0;\n" + "}\n")

# Compile a rendered Rust program plus `tail` into a binary with `rustc` and compare its stdout with
# `want` (reporting `[SKIP]` when `rustc` is absent).
# !caps: (!io !fs !exec)
def xar_st_run_rust(td, stem, rs, tail_2, want):
    rc = xar_which_cached("rustc", td)
    if al_equal(rc, ""):
        xar_skip("rustc", (stem + " rust run"), (td + "/x"))
        return True
    else:
        src = xar_path_join(td, (stem + ".rs"))
        exe = xar_path_join(td, (stem + "_bin"))
        _w = write_file(src, (rs + "\n" + tail_2))
        cr = sys_exec([rc, "--edition=2021", "-o", exe, src], "")
        xar_safe_unlink(src)
        if (not al_num_eq(head(cr), 0)):
            print(("  " + stem + " rustc: " + xar_trim(nth(2, cr))))
            return None
        else:
            rr = sys_exec([exe], "")
            xar_safe_unlink(exe)
            return (al_bool(al_num_eq(head(rr), 0)) and al_equal(xar_trim(head(tail(rr))), want))

# Type-check a rendered Go file as a real module with `go build` and `go vet` (offline, local
# toolchain), reporting `[SKIP]` when `go` is absent.
# !caps: (!io !fs !exec)
def xar_st_go_build(td, stem, go_src):
    gob = xar_which_cached("go", td)
    if al_equal(gob, ""):
        xar_skip("go", (stem + " go build"), (td + "/x"))
        return True
    else:
        dir = xar_path_join(td, (stem + "_go"))
        _m = sys_mkdir(dir)
        _a = write_file(xar_path_join(dir, "go.mod"), ("module " + stem + "\n\ngo 1.21\n"))
        _b = write_file(xar_path_join(dir, "view.go"), go_src)
        sh = "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" build ./... && \"$1\" vet ./..."
        r = sys_exec(["/bin/sh", "-c", sh, "_", gob, dir], "")
        sys_exec(["/bin/rm", "-rf", "--", dir], "")
        if al_num_eq(head(r), 0):
            return True
        else:
            print(("  " + stem + " go build/vet: " + xar_trim((nth(1, r) + nth(2, r)))))
            return None

# Assert the Python view: `Protocol` supertrait bases, concrete default methods, inherited-default
# stubs, a monomorphized return-only default, PEP 695 constrained impl classes, checked `num` math.
def xar_st_t11_py_ok(py):
    return xar_st_m_chk(py, _has(
        "class Ord[A](Eq[A], Protocol):",
        "    def le(self, x: A, y: A) -> bool:\n        return ord_default_le(x, y)",
        "class Pretty[A](Eq[A], Show[A], Protocol):",
        "class Top[A](Pretty[A], Protocol):",
        "    def twice(self, x: A) -> str:\n        return pretty_default_twice(x)",
        "def ord_i64_le(x: int, y: int) -> bool:\n    return ord_default_le(x, y)",
        "def zero_i64_dup_zero() -> int:\n    return zero()",
        "def ord_default_le[A: Ord](x: A, y: A) -> bool:",
        "class Eq_list_a[A: Eq]:",
        "class Eq_pair_a_b[A: Eq, B: Eq]:",
        "def bump(n: int) -> int:",
        "def keep(k: int | float) -> int | float:",
        "    return al_num_add(a, b)",
        "raise TypeError(\"Alien num arithmetic: cannot mix int and f64\")"
    ), _no(":super", ":alien"))

# Assert the JavaScript view: JSDoc `@see` supertrait links, frozen defaults companions and stubs.
def xar_st_t11_js_ok(js):
    return xar_st_m_chk(js, _has(
        " * @see Eq supertrait: every Ord impl also implements Eq<A>",
        " * @see Show supertrait: every Pretty impl also implements Show<A>",
        "const OrdDefaults = Object.freeze({ le: ordDefaultLe });",
        "const PrettyDefaults = Object.freeze({ pretty: prettyDefaultPretty, twice: prettyDefaultTwice });",
        "function ordI64Le(x, y) {\n  return ordDefaultLe(x, y);",
        "@template A @type {Eq<readonly A[]>} */",
        "/** @param {(bigint | number)} k @returns {(bigint | number)} */"
    ), _no(":super", ":alien"))

# Assert the TypeScript view: `extends` interfaces, impl objects that also expose their supertrait
# methods through lazy getters (plain and in generic factories), defaults companions, exact types.
def xar_st_t11_ts_ok(ts):
    return xar_st_m_chk(ts, _has(
        "export interface Ord<A = unknown> extends Eq<A> {",
        "export interface Pretty<A = unknown> extends Eq<A>, Show<A> {",
        "export interface Top<A = unknown> extends Pretty<A> {",
        "export const OrdDefaults = { le: ordDefaultLe } as const;",
        "const Ord_i64: Ord<bigint> = { get eqv() { return Eq_i64.eqv; }, lt: ordI64Lt, le: ordI64Le };",
        "const Pretty_i64: Pretty<bigint> = { get eqv() { return Eq_i64.eqv; }, get shw() { return Show_i64.shw; }, ",
        "const Top_i64: Top<bigint> = { get pretty() { return Pretty_i64.pretty; }, ",
        "const Eq_list_a = <A extends Eq>(): Eq<readonly A[]> => ({ eqv: eqListAEqv });",
        "export function bump(n: bigint): bigint {",
        "export function keep(k: (bigint | number)): (bigint | number) {"
    ), _no(":super", ":alien"))

# Assert the Rust typed view: checked `int` / `num` preamble stating the i128 limit, transitive
# supertrait calls through `Self::`, a concrete forwarder for a non-dispatching method, and
# `impl<...>` blocks that never strip a method's own generics or touch string literals.
def xar_st_t11_rs_ok(rs):
    return xar_st_m_chk(rs, _has(
        "// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and",
        "pub type AlienInt = i128;",
        "pub enum AlienNum {\n    Int(AlienInt),\n    F64(f64),\n}",
        "    a.into().checked_mul(b.into()).expect(\"Alien int overflow: exceeds the Rust view's i128 range\")",
        "pub trait Ord: Eq {",
        "pub trait Pretty: Eq + Show {",
        "pub trait Top: Pretty {",
        "    fn top(x: Self) -> i64 where Self: Sized + Clone {\n        (Self::shw(x.clone()) + Self::pretty(x.clone()))",
        "impl Pretty for i64 {\n    fn twice(x: i64) -> i64 {",
        "impl<A: Eq + Clone> Eq for Vec<A> {\n    fn eqv(x: Vec<A>, y: Vec<A>) -> bool {",
        "impl<A: Eq + Clone, B: Eq + Clone> Eq for (A, B) {",
        "pub fn dup_zero() -> i64 {\n    <i64 as Zero>::dup_zero()",
        "    fn unit() -> Self;",
        "pub fn sq(n: AlienInt) -> AlienInt {\n    al_int_mul(n, n)",
        "pub fn add_num(a: AlienNum, b: AlienNum) -> AlienNum {\n    al_num_add(a, b)",
        "    add_num(keep(al_num_from(30)), al_num_from(12))"
    ), _no("AlienSelfTy", "default_", "bigint("))

# Assert the Go typed view: checked 64-bit `AlInt`, embedded supertrait interfaces, the embeddable
# defaults struct, impl structs embedding supertrait impls (with type arguments) and defaults,
# `any` forwarders and unconstrained generics with a requires note.
def xar_st_t11_go_ok(go):
    return xar_st_m_chk(go, _has(
        "type AlInt = int64",
        "func alIntMul(a, b AlInt) AlInt {",
        "func sq(n AlInt) AlInt {\n\treturn alIntMul(n, n)",
        "func addNum(a any, b any) any {\n\treturn alNumAdd(a, b)",
        "type Ord[A any] interface {\n\tEq[A]\n\tlt(x A, y A) bool\n\tle(x A, y A) bool\n}",
        "type Top[A any] interface {\n\tPretty[A]\n",
        "type OrdDefaults[A any] struct{}",
        "func (OrdDefaults[A]) le(x A, y A) bool {\n\treturn ordDefaultLe(x, y)",
        "type OrdI64 struct {\n\tEqI64\n\tOrdDefaults[int64]\n}",
        "type TopI64 struct {\n\tPrettyI64\n\tTopDefaults[int64]\n}",
        "type OrdListA[A any] struct {\n\tEqListA[A]\n\tOrdDefaults[[]A]\n}",
        "func (ZeroI64) dupZero() int64 {",
        "func ordDefaultLe[A any](x A, y A) bool {",
        "func ge[A any](x A, y A) bool {"
    ), _no("math/big", "*big.Int", "func (OrdI64) le("))

# Assert the Erlang view: supertrait and optional-callback notes, stub forwarding, `number()` specs.
def xar_st_t11_erl_ok(erl):
    return xar_st_m_chk(erl, _has(
        "% Supertraits: Eq (every Ord impl also implements each).",
        "% Supertraits: Eq, Show (every Pretty impl also implements each).",
        "% -optional_callbacks([le/2]).",
        "% Defaults: an impl omitting a method falls back to ord_default_le/2.",
        "ord_i64_le(X, Y) ->\n    ord_default_le(X, Y).",
        "% -spec keep(number()) -> number().",
        "al_num_add(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}})."
    ), _no(":super", ":alien"))

# Assert the C++20 typed view: the checked `AlInt` preamble, supertrait-conjoined concepts, and
# parameterized impl overloads declared unconstrained above the concept that must see them.
def xar_st_t11_cpp_ok(cpp):
    return (
        al_bool((string_find(cpp, "[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);", 0) < string_find(cpp, "concept Eq = ", 0)))
        if al_truthy(xar_st_m_chk(cpp, _has(
            "using AlInt = int64_t;",
            "throw std::overflow_error(\"Alien int overflow: exceeds the C++20 view's 64-bit range\");",
            "throw std::domain_error(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\");",
            "[[nodiscard]] AlInt sq(AlInt n) {\n  return al_int_mul(n, n);",
            "concept Ord = Eq<A> && requires(A lt_x, A lt_y, A le_x, A le_y) {",
            "concept Top = Pretty<A> && requires(A top_x) {",
            "template <typename A = AlVal>\n[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);\n",
            "// requires: Eq<A> (checked by Alien; these overloads are declared unconstrained above the concept so it can see them)",
            "[[nodiscard]] bool le(int64_t x, int64_t y) {\n  return ord_default_le(x, y);",
            "[[nodiscard]] int64_t dup_zero() {\n  return zero();",
            "[[nodiscard]] int64_t unit();"
        ), _no(":super")))
        else None
    )

# Assert both compact paths keep `:super`, `defun` defaults and parameterized impl headers verbatim.
def xar_st_t11_cmp_ok(cmp_src, cmp_ast):
    return (
        xar_has_all(
            cmp_ast,
            "(trait (ord a) :super (eq a)",
            "(trait (pretty a) :super ((eq a) (show a))",
            "(impl ((a eq)) (eq (list a))",
            "(def bump ((n int)) -> int"
        )
        if al_truthy(xar_has_all(
            cmp_src,
            "(trait (Ord a) :super (Eq a)",
            "(trait (Pretty a) :super ((Eq a) (Show a))",
            "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))",
            "twice ((x a)) -> str (cat (shw x) (shw x))))",
            "(impl ((a Eq)) (Eq (list a))",
            "(impl ((a Eq) (b Eq)) (Eq (pair a b))",
            "(def keep ((k number)) -> number k)"
        ))
        else None
    )

# Render one source to a target, returning only the output text.
# local
def xar_st_t11_r(src, lang: str):
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return ""
    else:
        return xar_st_m_rs(src, tail(pres), lang, None)

# Run the executable fixture on Python, JavaScript, TypeScript, Erlang and C++20 (C++20's 64-bit
# view must throw on the exact 2^63-scale square that the other targets print).
# !caps: (!io !fs !exec)
def xar_st_t11_run_check(td):
    src = xar_st_t11_run_src()
    want = "1,0,1,1,0,1,1,0,42,7,0,0,42|<7>,[P3],77,P3P3,L3,<5>55,int,f64,9223372037000250000"
    py = xar_st_t11_r(src, "py")
    js = xar_st_t11_r(src, "js")
    ts = xar_st_t11_r(src, "ts")
    erl = xar_st_t11_r(src, "erl")
    cpp = xar_st_t11_r(src, "cpp")
    ok_py = xar_st_run_py(td, "t11v2-py", py, "make_point = Point\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nprint(','.join(map(str, main())) + '|' + ','.join(strs()))", want)
    ok_js = xar_st_run_js(td, "t11v2-js", js, "const makePoint=(px,py)=>new Point(px,py), pointPx=p=>p.px, pointPy=p=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));", want)
    ok_ts = xar_st_run_ts(td, "t11v2-ts", ts, "const makePoint=(px:bigint,py:bigint):Point=>({px,py}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));", want)
    ok_erl1 = xar_st_run_erl(td, "t11v2-erl1", erl, "alien_mod:main()", "[1,0,1,1,0,1,1,0,42,7,0,0,42]")
    ok_erl2 = xar_st_run_erl(td, "t11v2-erl2", erl, "alien_mod:strs()", "[\"<7>\",\"[P3]\",\"77\",\"P3P3\",\"L3\",\"<5>55\",\"int\",\"f64\",\"9223372037000250000\"]")
    ok_cpp = xar_st_run_cpp_one(td, "t11v2_run", cpp, ("#include <iostream>\n" + "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"|\"; try { (void)strs(); std::cout << \"wrapped\"; } catch (const std::overflow_error&) { std::cout << \"overflow\"; } std::cout << \"\\n\"; return 0; }"), "1,0,1,1,0,1,1,0,42,7,0,0,42|overflow")
    txt = (
        (
            (xar_st_t11_erl_ok(erl) if al_truthy(xar_st_t11_ts_ok(ts)) else None)
            if al_truthy(xar_st_t11_js_ok(js))
            else None
        )
        if al_truthy(xar_st_t11_py_ok(py))
        else None
    )
    ok = (
        (
            (
                (
                    ((txt if al_truthy(ok_cpp) else None) if al_truthy(ok_erl2) else None)
                    if al_truthy(ok_erl1)
                    else None
                )
                if al_truthy(ok_ts)
                else None
            )
            if al_truthy(ok_js)
            else None
        )
        if al_truthy(ok_py)
        else None
    )
    return [
        ok,
        ("run:" + xar_st_m_flags("py"(ok_py), "js"(ok_js), "ts"(ok_ts), "erl"((ok_erl2 if al_truthy(ok_erl1) else None)), "cpp"(ok_cpp), "txt"(txt)))
    ]

# Compile and run the typed fixture's Rust and C++20 views (every signature called; overflow and
# mixed arithmetic caught) and `go build` + `go vet` its Go view.
# !caps: (!io !fs !exec)
def xar_st_t11_typed_check(td):
    src = xar_st_t11_typed_src()
    want = "1147|1000001|42\noverflow|mixed"
    rs = xar_st_t11_r(src, "rust")
    go = xar_st_t11_r(src, "go")
    cpp = xar_st_t11_r(src, "cpp")
    ok_rs = xar_st_run_rust(td, "t11v2_typed", rs, xar_st_t11_rs_tail(), want)
    ok_go = xar_st_go_build(td, "t11v2typed", go)
    ok_cpp = xar_st_run_cpp_one(td, "t11v2_typed_cpp", cpp, xar_st_t11_cpp_tail(), want)
    txt = (
        (xar_st_t11_cpp_ok(cpp) if al_truthy(xar_st_t11_go_ok(go)) else None)
        if al_truthy(xar_st_t11_rs_ok(rs))
        else None
    )
    ok = (
        ((txt if al_truthy(ok_cpp) else None) if al_truthy(ok_go) else None)
        if al_truthy(ok_rs)
        else None
    )
    return [
        ok,
        (" typed:" + xar_st_m_flags("rs"(ok_rs), "go"(ok_go), "cpp"(ok_cpp), "rs-c"(xar_st_t11_rs_ok(rs)), "go-c"(xar_st_t11_go_ok(go)), "cpp-c"(xar_st_t11_cpp_ok(cpp))))
    ]

# Run the module-scoped fixture on Python, JavaScript, Erlang and C++20 (`18`), `go build` its Go
# view, and check that the TypeScript view homes the shared default beside the module's impls.
# !caps: (!io !fs !exec)
def xar_st_t11_mod_check(td):
    src = xar_st_t11_mod_src()
    py = xar_st_t11_r(src, "py")
    js = xar_st_t11_r(src, "js")
    ts = xar_st_t11_r(src, "ts")
    erl = xar_st_t11_r(src, "erl")
    cpp = xar_st_t11_r(src, "cpp")
    go = xar_st_t11_r(src, "go")
    ok_py = xar_st_run_py(td, "t11v2-mod-py", py, "print(main())", "18")
    ok_js = xar_st_run_js(td, "t11v2-mod-js", js, "console.log(String(main()));", "18")
    ok_erl = xar_st_run_erl(td, "t11v2-mod-erl", erl, "alien_mod:main()", "18")
    ok_cpp = xar_st_run_cpp_one(td, "t11v2_mod_cpp", cpp, "#include <iostream>\nint main() { std::cout << main_() << \"\\n\"; return 0; }", "18")
    ok_go = xar_st_go_build(td, "t11v2mod", go)
    ok_ts = xar_st_m_chk(ts, _has(
        "export namespace m1 {",
        "    return ordDefaultLe(x, y);",
        "  function ordDefaultLe<A extends Ord>(x: A, y: A): boolean {",
        "export namespace m2 {",
        "  export const AreaDefaults = { dblArea: areaDefaultDblArea } as const;"
    ), _no("m1.ordDefaultLe"))
    ok = (
        (
            (
                ((ok_ts if al_truthy(ok_go) else None) if al_truthy(ok_cpp) else None)
                if al_truthy(ok_erl)
                else None
            )
            if al_truthy(ok_js)
            else None
        )
        if al_truthy(ok_py)
        else None
    )
    return [
        ok,
        (" mod:" + xar_st_m_flags("py"(ok_py), "js"(ok_js), "erl"(ok_erl), "cpp"(ok_cpp), "go"(ok_go), "ts-c"(ok_ts)))
    ]

# Check that every synthesized name steps around the user's declarations in all 7 targets (fresh
# `AlienInt2`, `AlInt2`, `OrdDefaults2`, `Ord_i642`, `ord-default-le2`), running or compiling each
# view, that `--annotate` shows user source only, and that names merely mentioned in a string or
# comment emit no alias, helper or import.
# !caps: (!io !fs !exec)
def xar_st_t11_col_check(td):
    src = xar_st_t11_col_src()
    forms = tail(xar_parse_lisp(src))
    py = xar_st_t11_r(src, "py")
    js = xar_st_t11_r(src, "js")
    ts = xar_st_t11_r(src, "ts")
    erl = xar_st_t11_r(src, "erl")
    cpp = xar_st_t11_r(src, "cpp")
    go = xar_st_t11_r(src, "go")
    rs = xar_st_t11_r(src, "rust")
    py_ann = xar_st_m_rs(src, forms, "py", True)
    ok_py = xar_st_run_py(td, "t11v2-col-py", py, "print(str(main()) + ' ' + str(fmt1()))", "2 1")
    ok_js = xar_st_run_js(td, "t11v2-col-js", js, "console.log(String(main()) + ' ' + String(fmt1()));", "2 1")
    ok_ts = xar_st_run_ts(td, "t11v2-col-ts", ts, "console.log(String(main()) + ' ' + String(fmt1()));", "2 1")
    ok_erl = xar_st_run_erl(td, "t11v2-col-erl", erl, "{alien_mod:main(), alien_mod:fmt1()}", "{2,1}")
    ok_cpp = xar_st_run_cpp_one(td, "t11v2_col_cpp", cpp, "#include <iostream>\nint main() { std::cout << main_() << \" \" << fmt1() << \"\\n\"; return 0; }", "2 1")
    ok_go = xar_st_go_build(td, "t11v2col", go)
    ok_rs = (lambda ok, _e: ok)(*(xar_st_m_val(td, "t11v2_col.rs", rs, "rust")))
    txt = (
        (
            (
                (
                    (
                        xar_has_all(erl, "ord_default_le2(X, Y) ->", "ord_default_le(X, Y) ->")
                        if al_truthy(xar_has_all(
                            py,
                            "class Ord_i642:",
                            "def ord_default_le2[A: Ord](x: A, y: A) -> bool:",
                            "def ord_default_le(x: int, y: int) -> bool:"
                        ))
                        else None
                    )
                    if al_truthy(xar_has_all(
                        ts,
                        "export const OrdDefaults2 = { le: ordDefaultLe2 } as const;",
                        "const Ord_i642: Ord<bigint> = {"
                    ))
                    else None
                )
                if al_truthy(xar_has_all(cpp, "using AlInt2 = int64_t;", "struct AlInt {"))
                else None
            )
            if al_truthy(xar_has_all(
                go,
                "type AlInt2 = int64",
                "type OrdDefaults2[A any] struct{}",
                "func bump(n AlInt2) AlInt2 {"
            ))
            else None
        )
        if al_truthy(xar_has_all(
            rs,
            "pub type AlienInt2 = i128;",
            "pub enum AlienNum2 {",
            "pub struct AlienInt {",
            "        (\"AlienSelfTy fn foo<T>(x)\").to_string()",
            "        (\"fn bar<U>(y)\").to_string()",
            "impl Fmt for AlienInt2 {"
        ))
        else None
    )
    m1src = (";; *big.Int AlienInt AlienNum AlInt\n" + "(def s () -> str \"*big.Int AlienInt AlienNum AlInt al_int_add( alIntAdd( al_num_add(\")\n")
    m1 = (
        (
            (
                xar_st_m_has_none(xar_st_t11_r(m1src, "py"), "def al_num_add")
                if al_truthy(xar_st_m_has_none(xar_st_t11_r(m1src, "go"), "type AlInt", "math/big", "func alIntAdd"))
                else None
            )
            if al_truthy(xar_st_m_has_none(xar_st_t11_r(m1src, "cpp"), "using AlInt", "inline AlInt al_int_add"))
            else None
        )
        if al_truthy(xar_st_m_has_none(xar_st_t11_r(m1src, "rust"), "pub type AlienInt", "pub enum AlienNum", "pub fn al_int_add"))
        else None
    )
    ann = xar_st_m_chk(py_ann, _has(
        "# Alien: (def bump ((n int)) -> int (+ n 1))",
        "# Alien: (impl (ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))"
    ), _no("Alien: (def- ", ":alien", "al-int"))
    ok = (
        (
            (
                (
                    (
                        (
                            (((m1 if al_truthy(ann) else None) if al_truthy(txt) else None) if al_truthy(ok_rs) else None)
                            if al_truthy(ok_go)
                            else None
                        )
                        if al_truthy(ok_cpp)
                        else None
                    )
                    if al_truthy(ok_erl)
                    else None
                )
                if al_truthy(ok_ts)
                else None
            )
            if al_truthy(ok_js)
            else None
        )
        if al_truthy(ok_py)
        else None
    )
    return [
        ok,
        (" col:" + xar_st_m_flags("py"(ok_py), "js"(ok_js), "ts"(ok_ts), "erl"(ok_erl), "cpp"(ok_cpp), "go"(ok_go), "rs"(ok_rs), "txt"(txt), "ann"(ann), "ast-only"(m1)))
    ]

# Self-test case 46 (check 50): Wave-T11 exact numerics (`int`, `num`, `number`), `:super`
# supertraits (single, multiple, 3-deep), default trait methods inherited and overridden (`def` and
# `defun`), and parameterized impls (list, nested list, pair) across all 8 targets. Executable
# views run to identical values under python3, node, Node TS stripping, erl and g++ -std=c++20;
# the typed Rust view is compiled and run with every signature called, the Go views pass `go build`
# and `go vet`, int overflow and int/f64 mixing fail loudly, module-scoped traits and name collisions
# are rendered correctly, and both compact paths round-trip.
# !caps: (!io !fs !exec)
def xar_st_t11_int_num_traits_v2(td):
    r1 = xar_st_t11_run_check(td)
    r2 = xar_st_t11_typed_check(td)
    r3 = xar_st_t11_mod_check(td)
    r4 = xar_st_t11_col_check(td)
    src = xar_st_t11_run_src()
    forms = tail(xar_parse_lisp(src))
    cmp_ok = xar_st_m_render_src(src, forms, cmp_src(_cmp_src)(cmp_ast(_cmp)), xar_st_t11_cmp_ok(cmp_src, cmp_ast))
    ok = (
        (
            ((cmp_ok if al_truthy(al_at(r4, 0)) else None) if al_truthy(al_at(r3, 0)) else None)
            if al_truthy(al_at(r2, 0))
            else None
        )
        if al_truthy(al_at(r1, 0))
        else None
    )
    return xar_st_report("t11-int-num-traits-v2", ok, (
        "int/num/number, :super (single, multiple, 3-deep), def+defun defaults inherited/overridden, list/nested/pair parameterized impls: py/js/ts/erl/c++20 run=1,0,1,1,0,1,1,0,42,7,0,0,42|..., rust+c++20 typed run=1147|1000001|42 with overflow|mixed caught, go build+vet, modules, name collisions, annotate and compact ok"
        if al_truthy(ok)
        else (al_at(r1, 1) + al_at(r2, 1) + al_at(r3, 1) + al_at(r4, 1) + " cmp=" + ("t" if al_truthy(cmp_ok) else "nil"))
    ))

# Wave-T11 review fixture [Tools-C1]: two modules each declaring a same-name defaulting trait
# (`Ord`, whose `le` default returns a different constant) and a same-labelled impl target
# (`Point`, whose `Shape` impls carry different method sets), the two shapes a trait table keyed by
# bare trait name bound to the wrong module.
def xar_st_t11_fix_scope_src():
    return ("(module ma\n" + "  (struct Point (px i64))\n" + "  (trait (Ord a)\n" + "    (cmp ((x a) (y a)) -> i64)\n" + "    (def le ((x a) (y a)) -> i64 111))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n" + "  (trait (Shape a)\n" + "    (area ((x a)) -> i64)\n" + "    (def dbl ((x a)) -> i64 (* 2 (area x))))\n" + "  (impl (Shape Point) (def area ((x Point)) -> i64 7))\n" + "  (def run () -> i64 (le 1 2)))\n" + "(module mb\n" + "  (struct Point (px i64))\n" + "  (trait (Ord a)\n" + "    (cmp ((x a) (y a)) -> i64)\n" + "    (def le ((x a) (y a)) -> i64 999))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n" + "  (trait (Shape a)\n" + "    (area ((x a)) -> i64)\n" + "    (def dbl ((x a)) -> i64 (* 3 (area x)))\n" + "    (def trip ((x a)) -> i64 (* 30 (area x))))\n" + "  (impl (Shape Point) (def area ((x Point)) -> i64 5))\n" + "  (def run () -> i64 (le 1 2)))\n" + "(def main () -> i64 (ma/run))\n" + "(def main2 () -> i64 (mb/run))\n")

# Assert every code target binds each module's impl to that module's own default and leaves `ma`'s
# same-labelled `Point` impl without `mb`'s extra `trip` method.
# local
def xar_st_t11_fix_scope_text(py, js, ts, go, rs, erl, cpp) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            xar_st_m_chk(cpp, _has(
                                "namespace ma {",
                                "namespace mb {",
                                "[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{111};",
                                "[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{999};",
                                "[[nodiscard]] int64_t shape_default_trip(A x);"
                            ), _no("}  // namespace ma\n\nnamespace mb {\n\n[[nodiscard]] int64_t trip(Point x);\n[[nodiscard]] int64_t quad("))
                            if al_truthy(xar_st_m_chk(erl, _has(
                                "ma__ord_default_le(X, Y) ->\n    111.",
                                "mb__ord_default_le(X, Y) ->\n    999.",
                                "ma__ord_i64_le(X, Y) ->\n    ma__ord_default_le(X, Y).",
                                "mb__ord_i64_le(X, Y) ->\n    mb__ord_default_le(X, Y)."
                            ), _no("ma__shape_default_trip", "ma__shape_point_trip")))
                            else None
                        )
                        if al_truthy(xar_st_m_chk(rs, _has(
                            "pub mod ma {",
                            "pub mod mb {",
                            "        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            111",
                            "        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            999",
                            "            (2 * Self::area(x.clone()))",
                            "            (3 * Self::area(x.clone()))"
                        ), _no("ma::ord_default_le")))
                        else None
                    )
                    if al_truthy(xar_st_m_chk(go, _has(
                        "func ma__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 111",
                        "func mb__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 999",
                        "func (Ma__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn ma__ordDefaultLe(x, y)",
                        "func (Mb__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn mb__ordDefaultLe(x, y)",
                        "\tMa__ShapeDefaults[Ma__Point]",
                        "\tMb__ShapeDefaults[Mb__Point]"
                    ), _no("func (Ma__ShapeDefaults[A]) trip(", "ma__shapeDefaultTrip")))
                    else None
                )
                if al_truthy(xar_st_m_chk(ts, _has(
                    "export namespace ma {",
                    "export namespace mb {",
                    "  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 111n;",
                    "  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 999n;",
                    "  export const ShapeDefaults = { dbl: shapeDefaultDbl } as const;",
                    "  export const ShapeDefaults = { dbl: shapeDefaultDbl, trip: shapeDefaultTrip } as const;"
                ), _no("ma.ordDefaultLe", "mb.ordDefaultLe")))
                else None
            )
            if al_truthy(xar_st_m_chk(js, _has(
                "function ma__ordDefaultLe(x, y) {\n  return 111n;",
                "function mb__ordDefaultLe(x, y) {\n  return 999n;",
                "const Ma__ShapeDefaults = Object.freeze({ dbl: ma__shapeDefaultDbl });",
                "const Mb__ShapeDefaults = Object.freeze({ dbl: mb__shapeDefaultDbl, trip: mb__shapeDefaultTrip });"
            ), _no("ma__shapeDefaultTrip", "ma__shapePointTrip")))
            else None
        )
        if al_truthy(xar_st_m_chk(py, _has(
            "def ma__ord_default_le[A: Ma__Ord](x: A, y: A) -> int:\n    return 111",
            "def mb__ord_default_le[A: Mb__Ord](x: A, y: A) -> int:\n    return 999",
            "def ma__ord_i64_le(x: int, y: int) -> int:\n    return ma__ord_default_le(x, y)",
            "def mb__ord_i64_le(x: int, y: int) -> int:\n    return mb__ord_default_le(x, y)"
        ), _no("ma__shape_default_trip", "ma__shape_point_trip", "ma__ord_default_le2")))
        else None
    )

# Self-test case 47 (check 50): Wave-T11 adversarial review finding Tools-C1. Two modules declaring
# same-name traits and same-labelled impl targets must bind each module to its own default and its
# own method set across all 7 code targets; Python, JavaScript, Erlang and C++20 run `111,999` and
# the Go and Rust views build.
# !caps: (!io !fs !exec)
def xar_st_t11_fix_mod_trait_scope(td):
    src = xar_st_t11_fix_scope_src()
    py = xar_st_t11_r(src, "py")
    js = xar_st_t11_r(src, "js")
    ts = xar_st_t11_r(src, "ts")
    go = xar_st_t11_r(src, "go")
    rs = xar_st_t11_r(src, "rust")
    erl = xar_st_t11_r(src, "erl")
    cpp = xar_st_t11_r(src, "cpp")
    ok_py = xar_st_run_py(td, "t11fix-scope-py", py, "print(str(main()) + ',' + str(main2()))", "111,999")
    ok_js = xar_st_run_js(td, "t11fix-scope-js", js, "console.log(String(main()) + ',' + String(main2()));", "111,999")
    ok_erl = xar_st_run_erl(td, "t11fix-scope-erl", erl, "{alien_mod:main(), alien_mod:main2()}", "{111,999}")
    ok_cpp = xar_st_run_cpp_one(td, "t11fix_scope_cpp", cpp, "#include <iostream>\nint main() { std::cout << main_() << \",\" << main2() << \"\\n\"; return 0; }", "111,999")
    ok_go = xar_st_go_build(td, "t11fixscope", go)
    ok_rs = (lambda ok, _e: ok)(*(xar_st_m_val(td, "t11fix_scope.rs", rs, "rust")))
    txt = xar_st_t11_fix_scope_text(py, js, ts, go, rs, erl, cpp)
    ok = (
        (
            (
                (
                    ((txt if al_truthy(ok_rs) else None) if al_truthy(ok_go) else None)
                    if al_truthy(ok_cpp)
                    else None
                )
                if al_truthy(ok_erl)
                else None
            )
            if al_truthy(ok_js)
            else None
        )
        if al_truthy(ok_py)
        else None
    )
    return xar_st_report("t11-fix-mod-trait-scope", ok, (
        "same-name module traits and same-labelled impl targets bind per module across py/js/ts/go/rust/erl/c++20: py/js/erl/c++20 run=111,999, go build+vet, rustc ok"
        if al_truthy(ok)
        else ("scope:" + xar_st_m_flags("py"(ok_py), "js"(ok_js), "erl"(ok_erl), "cpp"(ok_cpp), "go"(ok_go), "rs"(ok_rs), "txt"(txt)))
    ))

# Wave-T11 review fixture [Tools-H6]: a trait default method whose body is an `(or ...)` over
# non-boolean-headed calls, plus a parameterized impl body doing the same, the shapes whose Go view
# returned the `any`-typed `alOr` thunk from a `bool` function and whose Rust view called `al_or`
# with no helper defined.
def xar_st_t11_fix_or_src():
    return ("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def le ((x a) (y a)) -> bool (or (eqv x y) (< (cmp x y) 0))))\n" + "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" + "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" + "(def same ((p i64) (q i64)) -> bool (= p q))\n" + "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (or (same 7 7) (same 1 2))))\n" + "(def b2i ((b bool)) -> i64 (if b 1 0))\n" + "(def drive () -> i64 (+ (b2i (le 1 2)) (* 10 (b2i (le 2 2))) (* 100 (b2i (le 3 2)))))\n")

# Self-test case 48 (check 51): Wave-T11 adversarial review finding Tools-H6. A trait default and a
# parameterized impl whose bodies are `(or ...)` over non-boolean-headed calls must compile on every
# target: Go returns a native `bool` (never the `any`-typed `alOr` thunk) and the Rust preamble
# defines the `al_or` its default-method and parameterized-impl bodies call.
# !caps: (!io !fs !exec)
def xar_st_t11_fix_or_defaults(td):
    src = xar_st_t11_fix_or_src()
    py = xar_st_t11_r(src, "py")
    js = xar_st_t11_r(src, "js")
    ts = xar_st_t11_r(src, "ts")
    go = xar_st_t11_r(src, "go")
    rs = xar_st_t11_r(src, "rust")
    erl = xar_st_t11_r(src, "erl")
    cpp = xar_st_t11_r(src, "cpp")
    ok_py = xar_st_run_py(td, "t11fix-or-py", py, "print(drive())", "11")
    ok_js = xar_st_run_js(td, "t11fix-or-js", js, "console.log(String(drive()));", "11")
    ok_ts = xar_st_run_ts(td, "t11fix-or-ts", ts, "console.log(String(drive()));", "11")
    ok_erl = xar_st_run_erl(td, "t11fix-or-erl", erl, "alien_mod:drive()", "11")
    ok_cpp = xar_st_run_cpp_one(td, "t11fix_or_cpp", cpp, "#include <iostream>\nint main() { std::cout << drive() << \"\\n\"; return 0; }", "11")
    ok_go = xar_st_go_build(td, "t11fixor", go)
    ok_rs = xar_st_run_rust(td, "t11fix_or", rs, "fn main() { println!(\"{}\", drive()); }\n", "11")
    txt = (
        (
            (
                (
                    (
                        (
                            xar_st_m_chk(cpp, _has("[[nodiscard]] bool ord_default_le(A x, A y) {\n  return (al_truthy(eqv(x, y)) || (cmp(x, y) < int64_t{0}));"), _no(":alien"))
                            if al_truthy(xar_st_m_chk(erl, _has("ord_default_le(X, Y) ->\n    case eqv(X, Y) of"), _no(":alien")))
                            else None
                        )
                        if al_truthy(xar_st_m_chk(ts, _has(
                            "const al_or = (a: any, b: any) => (al_truthy(a) ? a : b());",
                            "  return al_or(same(7n, 7n), () => same(1n, 2n));"
                        ), _no(":alien")))
                        else None
                    )
                    if al_truthy(xar_st_m_chk(js, _has(
                        "const al_or = (a, b) => (al_truthy(a) ? a : b());",
                        "  return al_or(same(7n, 7n), () => same(1n, 2n));"
                    ), _no(":alien")))
                    else None
                )
                if al_truthy(xar_st_m_chk(py, _has(
                    "def al_or(a, b): return a if al_truthy(a) else b()",
                    "    return al_or(eqv(x, y), lambda: al_bool((cmp(x, y) < 0)))",
                    "    return al_or(same(7, 7), lambda: same(1, 2))"
                ), _no(":alien")))
                else None
            )
            if al_truthy(xar_st_m_chk(rs, _has(
                "fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } }",
                "pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; }",
                "        al_or(Self::eqv(x.clone(), y.clone()), || (Self::cmp(x.clone(), y.clone()) < 0))",
                "        al_or(same(7, 7), || same(1, 2))"
            ), _no("pub fn al_or")))
            else None
        )
        if al_truthy(xar_st_m_chk(go, _has(
            "func ordDefaultLe[A any](x A, y A) bool {\n\treturn (alTruthy(eqv(x, y)) || (cmp(x, y) < 0))",
            "func eqListAEqv[A any](x []A, y []A) bool {\n\treturn (alTruthy(same(7, 7)) || alTruthy(same(1, 2)))"
        ), _no("alOr(", "alAnd(")))
        else None
    )
    ok = (
        (
            (
                (
                    (
                        ((txt if al_truthy(ok_rs) else None) if al_truthy(ok_go) else None)
                        if al_truthy(ok_cpp)
                        else None
                    )
                    if al_truthy(ok_erl)
                    else None
                )
                if al_truthy(ok_ts)
                else None
            )
            if al_truthy(ok_js)
            else None
        )
        if al_truthy(ok_py)
        else None
    )
    return xar_st_report("t11-fix-or-defaults", ok, (
        "trait default and parameterized impl bodies using (or ...) compile and run on all 7 targets: py/js/ts/erl/c++20/rust run=11, go build+vet with native bool ||, rust preamble defines al_or"
        if al_truthy(ok)
        else ("or:" + xar_st_m_flags("py"(ok_py), "js"(ok_js), "ts"(ok_ts), "erl"(ok_erl), "cpp"(ok_cpp), "go"(ok_go), "rs"(ok_rs), "txt"(txt)))
    ))

# Dispatch one numbered self-test case (1..48) in an isolated temp directory for `--st-case` worker subprocesses.
# !caps: (!io !fs !exec !try)
def xar_st_run_one(idx, td):
    __xar_case_k = idx
    if al_equal(__xar_case_k, 1):
        return xar_st_synthetic(td)
    elif al_equal(__xar_case_k, 2):
        return xar_st_effects_pure_by_default(td)
    elif al_equal(__xar_case_k, 3):
        return xar_st_mini_alien(td)
    elif al_equal(__xar_case_k, 4):
        return xar_st_typed_hints(td)
    elif al_equal(__xar_case_k, 5):
        return xar_st_compact()
    elif al_equal(__xar_case_k, 6):
        return xar_st_contracts(td)
    elif al_equal(__xar_case_k, 7):
        return xar_st_adt_and_decreases(td)
    elif al_equal(__xar_case_k, 8):
        return xar_st_security_fixes(td)
    elif al_equal(__xar_case_k, 9):
        return xar_st_sprint234(td)
    elif al_equal(__xar_case_k, 10):
        return xar_st_fidelity(td)
    elif al_equal(__xar_case_k, 11):
        return xar_st_compact_fidelity()
    elif al_equal(__xar_case_k, 12):
        return xar_st_mod_scope_and_refinements(td)
    elif al_equal(__xar_case_k, 13):
        return xar_st_bytes_case(td)
    elif al_equal(__xar_case_k, 14):
        return xar_st_shadowing(td)
    elif al_equal(__xar_case_k, 15):
        return xar_st_float_literals(td)
    elif al_equal(__xar_case_k, 16):
        return xar_st_reader_parity(td)
    elif al_equal(__xar_case_k, 17):
        return xar_st_fix3(td)
    elif al_equal(__xar_case_k, 18):
        return xar_st_thread_last(td)
    elif al_equal(__xar_case_k, 19):
        return xar_st_js_ints(td)
    elif al_equal(__xar_case_k, 20):
        return xar_st_sym_case(td)
    elif al_equal(__xar_case_k, 21):
        return xar_st_docblocks(td)
    elif al_equal(__xar_case_k, 22):
        return xar_st_go(td)
    elif al_equal(__xar_case_k, 23):
        return xar_st_erl(td)
    elif al_equal(__xar_case_k, 24):
        return xar_st_r4_10_match(td)
    elif al_equal(__xar_case_k, 25):
        return xar_st_r4_11_sem(td)
    elif al_equal(__xar_case_k, 26):
        return xar_st_rev_parity(td)
    elif al_equal(__xar_case_k, 27):
        return xar_st_sol_5_compact()
    elif al_equal(__xar_case_k, 28):
        return xar_st_containers_and_helpers(td)
    elif al_equal(__xar_case_k, 29):
        return xar_st_wave2_typing(td)
    elif al_equal(__xar_case_k, 30):
        return xar_st_sol_1_shebang_eof(td)
    elif al_equal(__xar_case_k, 31):
        return xar_st_neon_n23_n24_n25(td)
    elif al_equal(__xar_case_k, 32):
        return xar_st_else_or_patterns(td)
    elif al_equal(__xar_case_k, 33):
        return xar_st_t7_types_all_langs(td)
    elif al_equal(__xar_case_k, 34):
        return xar_st_readable_multiline(td)
    elif al_equal(__xar_case_k, 35):
        return xar_st_neon_r1_r17(td)
    elif al_equal(__xar_case_k, 36):
        return xar_st_neon_adv_12(td)
    elif al_equal(__xar_case_k, 37):
        return xar_st_w8_bug_render(td)
    elif al_equal(__xar_case_k, 38):
        return xar_st_cpp(td)
    elif al_equal(__xar_case_k, 39):
        return xar_st_t9a_types_all_langs(td)
    elif al_equal(__xar_case_k, 40):
        return xar_st_t9a_fixes(td)
    elif al_equal(__xar_case_k, 41):
        return xar_st_cpp_regress(td)
    elif al_equal(__xar_case_k, 42):
        return xar_st_t9b_types_all_langs(td)
    elif al_equal(__xar_case_k, 43):
        return xar_st_t9c_traits_all_langs(td)
    elif al_equal(__xar_case_k, 44):
        return xar_st_w10_render_gaps(td)
    elif al_equal(__xar_case_k, 45):
        return xar_st_t10_multi_impl_traits(td)
    elif al_equal(__xar_case_k, 46):
        return xar_st_t11_int_num_traits_v2(td)
    elif al_equal(__xar_case_k, 47):
        return xar_st_t11_fix_mod_trait_scope(td)
    elif al_equal(__xar_case_k, 48):
        return xar_st_t11_fix_or_defaults(td)
    else:
        return None

# Actor worker loop that executes assigned self-test case indices in isolated `--st-case` subprocesses and reports exit status and output to the coordinator.
# !caps: (!actors !fs !exec !try)
def xar_st_worker(parent, self_exe, td):
    idx = recv()
    if (idx is None):
        return None
    else:
        subd = (td + "/c_" + str(idx))
        _mk = sys_mkdir(subd)
        tr = xa_try((lambda : sys_exec([self_exe, "--st-case", str(idx), subd], "")))
        res = (
            al_at(tr, 1)
            if (vecp(tr) and al_eq(al_at(tr, 0), sym("ok")))
            else [-1, "", ("self-test worker exception: " + str(al_at(tr, 1)))]
        )
        send(parent, [sym("ok"), self(), idx, head(res), head(tail(res)), nth(2, res)])
        return xar_st_worker(parent, self_exe, td)

# Spawn and monitor `n` actor workers for parallel execution of renderer self-test cases.
# !caps: (!actors !fs !exec !try)
def xar_st_spawn_workers(parent, self_exe, td, n, acc):
    if (n <= 0):
        return acc
    else:
        pid = spawn(xar_st_worker, [parent, self_exe, td])
        monitor(pid)
        return xar_st_spawn_workers(parent, self_exe, td, al_wrap((n - 1)), cons(pid, acc))

# Send each newly spawned self-test worker its initial job (or `nil` to shut down surplus workers) and track active assignments.
# !caps: !actors
def xar_st_dispatch_init(pids, jobs, pend, active):
    if (pids is None):
        return (jobs, pend, active)
    elif (jobs is None):
        send(head(pids), None)
        return xar_st_dispatch_init(tail(pids), None, pend, active)
    else:
        send(head(pids), head(jobs))
        return xar_st_dispatch_init(tail(pids), tail(jobs), al_wrap((pend + 1)), map_put(active, head(pids), head(jobs)))

# Coordinate the parallel self-test worker pool: collect results, feed remaining jobs to idle workers, and synthesize crash failures on worker `'down` messages.
# !caps: !actors
def xar_st_pool_loop(rem, pend, alive, rmap, active):
    if ((pend <= 0) and (alive <= 0)):
        return rmap
    else:
        msg = recv()
        if (pairp(msg) and al_eq(head(msg), sym("down"))):
            wpid = nth(1, msg)
            cur = active.get(wpid)
            nalive = al_wrap((alive - 1))
            if (cur is None):
                return xar_st_pool_loop(rem, pend, nalive, rmap, active)
            else:
                return xar_st_pool_loop(rem, al_wrap((pend - 1)), nalive, map_put(rmap, cur, [sym("ok"), None, cur, -1, "", ("[FAIL] self-test case " + str(cur) + " crashed")]), map_del(active, wpid))
        elif (vecp(msg) and al_num_eq(al_len(msg), 6) and al_eq(al_at(msg, 0), sym("ok"))):
            wpid = al_at(msg, 1)
            idx = al_at(msg, 2)
            nmap = map_put(rmap, idx, msg)
            nact = (map_del(active, wpid) if (wpid in active) else active)
            if (rem is None):
                send(wpid, None)
                return xar_st_pool_loop(None, al_wrap((pend - 1)), alive, nmap, nact)
            else:
                send(wpid, head(rem))
                return xar_st_pool_loop(tail(rem), pend, alive, nmap, map_put(nact, wpid, head(rem)))
        else:
            return xar_st_pool_loop(rem, pend, alive, rmap, active)

# Trim a single trailing newline from captured subprocess output so `print` does not emit extra blank lines.
def xar_strip_nl1(s: str) -> str:
    n = al_len(s)
    if ((n > 0) and al_num_eq(al_at(s, al_wrap((n - 1))), 10)):
        return al_sub(s, 0, al_wrap((n - 1)))
    else:
        return s

# Print buffered worker outputs in deterministic case order (1..n), tally per-case `[SKIP]` counts, and compute overall pass/fail status.
# !caps: (!io !fs)
def xar_st_collect(i, n, td, rmap, all_ok, nskip):
    if (i > n):
        return (all_ok, nskip)
    else:
        m = rmap.get(i)
        subd = (td + "/c_" + str(i))
        skp = xar_skip_count(subd)
        if (m is None):
            print(("[FAIL] self-test case " + str(i) + " missing result"))
            return xar_st_collect(al_wrap((i + 1)), n, td, rmap, None, al_wrap((nskip + skp)))
        else:
            rc = al_at(m, 3)
            out = al_at(m, 4)
            err = al_at(m, 5)
            if (al_len(out) > 0):
                print(xar_strip_nl1(out))
            if (al_len(err) > 0):
                print(xar_strip_nl1(err))
            if ((not al_num_eq(rc, 0)) and al_num_eq(al_len(out), 0) and al_num_eq(al_len(err), 0)):
                print(("[FAIL] self-test case " + str(i) + " exited rc=" + str(rc)))
            return xar_st_collect(al_wrap((i + 1)), n, td, rmap, (al_bool(al_num_eq(rc, 0)) if al_truthy(all_ok) else None), al_wrap((nskip + skp)))

# Orchestrate all 48 built-in `--self-test` cases (51 reported checks), report optional-tool skip counts and elapsed
# time, clean up the temp dir, and return exit code 0 or 1.
# !caps: (!io !fs !exec !actors !try)
def xar_run_self_test():
    td = xar_make_temp_dir()
    if (td is None):
        xar_preflight()
        xar_st_report("mktemp-dir", None, "failed to create private temp dir")
        return 1
    else:
        _pf = xar_preflight_td(td)
        t0 = sys_time_ns()
        argv0 = head(sys_argv())
        self_exe = (argv0 if (stringp(argv0) and (string_find(argv0, "/", 0) >= 0)) else "/proc/self/exe")
        order = [
            15,
            46,
            45,
            41,
            40,
            42,
            43,
            44,
            38,
            39,
            37,
            35,
            36,
            48,
            47,
            32,
            33,
            34,
            6,
            10,
            12,
            16,
            21,
            22,
            28,
            29,
            30,
            31,
            3,
            2,
            20,
            14,
            8,
            9,
            4,
            19,
            1,
            7,
            13,
            17,
            18,
            23,
            24,
            25,
            26,
            27,
            5,
            11
        ]
        pids = xar_st_spawn_workers(self(), self_exe, td, 6, None)
        rem, pend, active = xar_st_dispatch_init(pids, order, 0, {})
        rmap = xar_st_pool_loop(rem, pend, 6, {}, active)
        all_ok, nskip = xar_st_collect(1, 48, td, rmap, True, 0)
        ms = xar_format_ms((sys_time_ns() - t0))
        print(("SUMMARY: " + ("all checks PASS" if al_truthy(all_ok) else "FAIL present") + "; SKIP=" + str(nskip) + " optional-tool checks skipped (not counted as PASS)"))
        xar_rm_temp_dir(td)
        print(("SELF-TEST " + ("ALL PASSED" if al_truthy(all_ok) else "FAILED") + " in " + ms + " ms"))
        if al_truthy(all_ok):
            return 0
        else:
            return 1

