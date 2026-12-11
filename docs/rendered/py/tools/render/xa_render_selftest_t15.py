# [Alien pure view (python) | 36 fns, 0 structs | 18 effectful]
# effects: sys-exec=7
from __future__ import annotations
from typing import Annotated, Any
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Render Alien source to one target, returning the rendered text or empty string on parse error.
# local
def xar_t15_test_render(src: str, lang: str) -> str:
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return ""
    else:
        forms = tail(pres)
        if al_equal(lang, "compact-src"):
            return xar_st_m_rcmp_src(src, forms, {})
        elif al_equal(lang, "compact-ast"):
            return xar_st_m_rcmp(forms, "", {})
        else:
            return xar_st_m_rs(src, forms, lang, None)

# Render Alien source inside `xa-try` so diagnostic tests can assert fail-closed error messages.
# local
# !caps: !try
def xar_t15_test_try_render(src: str, lang: str):
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return (None, tail(pres))
    else:
        forms = tail(pres)
        tr = xa_try(
            (lambda : (
                xar_st_m_rcmp_src(src, forms, {})
                if al_equal(lang, "compact")
                else xar_st_m_rs(src, forms, lang, None)
            ))
        )
        if (vecp(tr) and al_eq(al_at(tr, 0), sym("ok"))):
            return (True, str(al_at(tr, 1)))
        else:
            return (None, str((al_at(tr, 1) if vecp(tr) else tr)))

# Check that every needle substring appears in `hay`.
# local
def xar_t15_test_has_list(hay: str, needles) -> bool:
    if (needles is None):
        return True
    elif al_truthy(xar_str_contains_p(hay, head(needles))):
        return xar_t15_test_has_list(hay, tail(needles))
    else:
        return None

# Confirm that internal Wave-T15 resolution markers never leak into target code.
# local
def xar_t15_test_no_markers_p(out: str) -> bool:
    return (xar_st_m_has_none(out, "__xar_t15_call", "__xar_t15_generic") if (al_len(out) > 0) else None)

# Type-check rendered TypeScript with `tsc --noEmit --strict` when installed, else emit `[SKIP]`.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_check_tsc(td, stem: str, ts: str):
    tsc = xar_which_cached("tsc", td)
    if al_equal(tsc, ""):
        xar_skip("tsc", (stem + " tsc --noEmit --strict"), (td + "/x"))
        return (True, "SKIPPED")
    else:
        tp = xar_path_join(td, (stem + "_strict.ts"))
        _w = write_file(tp, ts)
        r = sys_exec([tsc, "--noEmit", "--strict", "--target", "ES2022", "--module", "ES2022", tp], "")
        err = xar_trim((nth(1, r) + " " + nth(2, r)))
        xar_safe_unlink(tp)
        if al_num_eq(head(r), 0):
            return (True, "")
        else:
            print(("  " + stem + " tsc: " + err))
            return (None, err)

# Compile and execute a rendered Rust file with an optional prelude and `main` tail under `rustc`.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_run_rust(td, stem: str, hdr: str, rs: str, tail_2: str, want: str) -> bool:
    rc = xar_which_cached("rustc", td)
    if al_equal(rc, ""):
        xar_skip("rustc", (stem + " rust run"), (td + "/x"))
        return True
    else:
        src = xar_path_join(td, (stem + ".rs"))
        exe = xar_path_join(td, (stem + "_bin"))
        full = (((hdr + "\n") if (al_len(hdr) > 0) else "") + rs + "\n" + tail_2 + "\n")
        _w = write_file(src, full)
        cr = sys_exec([rc, "--edition=2021", "-o", exe, src], "")
        xar_safe_unlink(src)
        if (not al_num_eq(head(cr), 0)):
            print(("  " + stem + " rustc: " + xar_trim(nth(2, cr))))
            return None
        else:
            rr = sys_exec([exe], "")
            xar_safe_unlink(exe)
            return (al_bool(al_num_eq(head(rr), 0)) and al_equal(xar_trim(head(tail(rr))), want))

# Build, vet, and execute a rendered Go view alongside a separate `main` driver file in an offline module.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_run_go(td, tag: str, go_src: str, driver_body: str, want: str) -> bool:
    gob = xar_which_cached("go", (td + "/x"))
    if al_equal(gob, ""):
        xar_skip("go", (tag + " go build+run"), (td + "/x"))
        return True
    else:
        dir = xar_path_join(td, (tag + "_go"))
        _mk = sys_mkdir(dir)
        pkg_line = "package alien\n"
        pos = string_find(go_src, pkg_line, 0)
        view = (
            (al_sub(go_src, 0, pos) + "package main\n" + al_sub(go_src, al_wrap((pos + al_len(pkg_line))), al_len(go_src)))
            if (pos >= 0)
            else go_src
        )
        drv = ("package main\nimport \"fmt\"\nfunc main() {\n" + driver_body + "\n}\n")
        _m = write_file(xar_path_join(dir, "go.mod"), ("module " + tag + "\n\ngo 1.21\n"))
        _v = write_file(xar_path_join(dir, "view.go"), view)
        _d = write_file(xar_path_join(dir, "driver_main.go"), drv)
        sh = "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" vet ./... && \"$1\" build -o run_bin ./... && ./run_bin"
        r = sys_exec(["/bin/sh", "-c", sh, "_", gob, dir], "")
        sys_exec(["/bin/rm", "-rf", "--", dir], "")
        if (al_num_eq(head(r), 0) and al_equal(xar_trim(head(tail(r))), want)):
            return True
        else:
            print(("  " + tag + " go run: rc=" + str(head(r)) + " out=" + xar_trim(head(tail(r))) + " err=" + xar_trim(nth(2, r))))
            return None

# Run optional `swiftc -parse` syntax validation, emitting `[SKIP]` when `swiftc` is absent.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_swift_tool(td, stem: str, code: str) -> bool:
    swb = xar_which_cached("swiftc", td)
    if al_equal(swb, ""):
        xar_skip("swiftc", (stem + " swift syntax check"), (td + "/x"))
        return True
    else:
        p = xar_path_join(td, (stem + ".swift"))
        _w = write_file(p, code)
        r = sys_exec([swb, "-parse", p], "")
        xar_safe_unlink(p)
        return al_bool(al_num_eq(head(r), 0))

# Run optional `kotlinc` syntax validation, emitting `[SKIP]` when `kotlinc` is absent.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_kotlin_tool(td, stem: str, code: str) -> bool:
    ktb = xar_which_cached("kotlinc", td)
    if al_equal(ktb, ""):
        xar_skip("kotlinc", (stem + " kotlin syntax check"), (td + "/x"))
        return True
    else:
        p = xar_path_join(td, (stem + ".kt"))
        jar = xar_path_join(td, (stem + ".jar"))
        _w = write_file(p, code)
        r = sys_exec([ktb, p, "-d", jar], "")
        xar_safe_unlink(p)
        xar_safe_unlink(jar)
        return al_bool(al_num_eq(head(r), 0))

# Verify Swift and Kotlin delimiter balance, determinism, target needles, clean markers, and optional compilers.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_check_sk(td, stem: str, src: str, sw_needles, kt_needles):
    sw1 = xar_t15_test_render(src, "swift")
    sw2 = xar_t15_test_render(src, "swift")
    kt1 = xar_t15_test_render(src, "kotlin")
    kt2 = xar_t15_test_render(src, "kotlin")
    sw_det = al_equal(sw1, sw2)
    kt_det = al_equal(kt1, kt2)
    sw_bal = xar_st_sk_balanced_p(sw1)
    kt_bal = xar_st_sk_balanced_p(kt1)
    sw_txt = (xar_t15_test_has_list(sw1, sw_needles) if al_truthy(xar_t15_test_no_markers_p(sw1)) else None)
    kt_txt = (xar_t15_test_has_list(kt1, kt_needles) if al_truthy(xar_t15_test_no_markers_p(kt1)) else None)
    sw_tool = xar_t15_test_swift_tool(td, stem, sw1)
    kt_tool = xar_t15_test_kotlin_tool(td, stem, kt1)
    ok = (
        (
            (
                (
                    (
                        ((kt_tool if al_truthy(sw_tool) else None) if al_truthy(kt_txt) else None)
                        if al_truthy(sw_txt)
                        else None
                    )
                    if al_truthy(kt_bal)
                    else None
                )
                if al_truthy(sw_bal)
                else None
            )
            if al_truthy(kt_det)
            else None
        )
        if al_truthy(sw_det)
        else None
    )
    return [
        ok,
        (" sk:" + xar_st_m_flags(
            "sw-d"(sw_det),
            "sw-b"(sw_bal),
            "sw-t"(sw_txt),
            "sw-c"(sw_tool),
            "kt-d"(kt_det),
            "kt-b"(kt_bal),
            "kt-t"(kt_txt),
            "kt-c"(kt_tool)
        ))
    ]

# Verify both source-preserving and AST compact views preserve Wave-T15 forms and re-parse cleanly.
# local
def xar_t15_test_check_compact(src: str, src_needles, ast_needles) -> bool:
    cs = xar_t15_test_render(src, "compact-src")
    ca = xar_t15_test_render(src, "compact-ast")
    ps = xar_parse_lisp(cs)
    pa = xar_parse_lisp(ca)
    return (
        (
            (
                xar_t15_test_has_list(ca, ast_needles)
                if al_truthy(xar_t15_test_has_list(cs, src_needles))
                else None
            )
            if (not (head(pa) is None))
            else None
        )
        if (not (head(ps) is None))
        else None
    )

# Core two-result Convert fixture with three concrete impls (including def-) and return-only resolution contexts.
# local
def xar_t15_test_conv_src() -> str:
    return ("(trait (Convert a b)\n" + "  (convert ((x a)) -> b))\n" + "(impl (Convert i64 str)\n" + "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n" + "(impl (Convert i64 f64)\n" + "  (def convert ((x i64)) -> f64 (if (= x 42) 42.5 1.5)))\n" + "(impl (Convert i64 bool)\n" + "  (def- convert ((x i64)) -> bool (= x 42)))\n" + "(def conv-str ((n i64)) -> str (convert n))\n" + "(def conv-f64 ((n i64)) -> f64 (convert n))\n" + "(def conv-bool ((n i64)) -> bool (convert n))\n" + "(def conv-let ((n i64)) -> str (let (((s str) (convert n))) s))\n" + "(def recv-str ((x str)) -> str x)\n" + "(def conv-arg ((n i64)) -> str (recv-str (convert n)))\n" + "(def conv-lam () -> (fn (i64) str) (lambda ((x i64)) -> str (convert x)))\n" + "(def conv-bind ((n i64)) -> str\n" + "  (bind ((s str) (b bool)) (values (convert n) (convert n))\n" + "    (if b s (str \"no\"))))\n")

# Check multi-parameter Convert rendering idioms and marker erasure across the 7 compiled/interpreted targets.
# local
def xar_t15_test_conv_text_ok(py: str, js: str, ts: str, rs: str, go: str, erl: str, cpp: str) -> bool:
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
                                                        xar_has_all(
                                                            cpp,
                                                            "struct Convert",
                                                            "template <>",
                                                            "Convert<int64_t, std::string>",
                                                            "Convert<int64_t, double>",
                                                            "Convert<int64_t, bool>"
                                                        )
                                                        if al_truthy(xar_has_all(erl, "convert_i64_str", "convert_i64_f64", "convert_i64_bool"))
                                                        else None
                                                    )
                                                    if al_truthy(xar_has_all(go, "type Convert[", "interface"))
                                                    else None
                                                )
                                                if al_truthy(xar_has_all(
                                                    rs,
                                                    "pub trait Convert",
                                                    "impl Convert<String> for i64",
                                                    "impl Convert<f64> for i64",
                                                    "impl Convert<bool> for i64"
                                                ))
                                                else None
                                            )
                                            if al_truthy(xar_has_all(ts, "interface Convert", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool"))
                                            else None
                                        )
                                        if al_truthy(xar_has_all(js, "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool"))
                                        else None
                                    )
                                    if al_truthy(xar_has_all(py, "Protocol", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool"))
                                    else None
                                )
                                if al_truthy(xar_t15_test_no_markers_p(cpp))
                                else None
                            )
                            if al_truthy(xar_t15_test_no_markers_p(erl))
                            else None
                        )
                        if al_truthy(xar_t15_test_no_markers_p(go))
                        else None
                    )
                    if al_truthy(xar_t15_test_no_markers_p(rs))
                    else None
                )
                if al_truthy(xar_t15_test_no_markers_p(ts))
                else None
            )
            if al_truthy(xar_t15_test_no_markers_p(js))
            else None
        )
        if al_truthy(xar_t15_test_no_markers_p(py))
        else None
    )

# Build the Rust main driver exercising all Convert impls and return-only call sites.
# local
def xar_t15_test_conv_rs_tail() -> str:
    return ("fn main() {\n" + "    let b1 = if conv_bool(42) { 1 } else { 0 };\n" + "    let b0 = if conv_bool(7) { 1 } else { 0 };\n" + "    println!(\"{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}\",\n" + "        conv_str(42), conv_str(7), conv_f64(42), conv_f64(7), b1, b0,\n" + "        conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7));\n" + "}\n")

# Build the Go driver body exercising all Convert impls and return-only call sites.
# local
def xar_t15_test_conv_go_body() -> str:
    return ("b2i := func(b bool) int { if b { return 1 }; return 0 }\n" + "fmt.Printf(\"%s|%s|%.1f|%.1f|%d|%d|%s|%s|%s|%s|%s\\n\",\n" + "  convStr(42), convStr(7), convF64(42), convF64(7), b2i(convBool(42)), b2i(convBool(7)),\n" + "  convLet(42), convArg(42), convLam()(42), convBind(42), convBind(7))")

# Build the C++20 main driver exercising all Convert impls and return-only call sites.
# local
def xar_t15_test_conv_cpp_tail() -> str:
    return ("#include <iostream>\n" + "int main() {\n" + "  std::cout << conv_str(42) << \"|\" << conv_str(7) << \"|\" << conv_f64(42) << \"|\" << conv_f64(7)\n" + "            << \"|\" << (conv_bool(42) ? 1 : 0) << \"|\" << (conv_bool(7) ? 1 : 0)\n" + "            << \"|\" << conv_let(42) << \"|\" << conv_arg(42) << \"|\" << conv_lam()(42)\n" + "            << \"|\" << conv_bind(42) << \"|\" << conv_bind(7) << \"\\n\";\n" + "  return 0;\n" + "}\n")

# Self-test: two-result Convert (i64 -> str, f64, bool) across all 10 targets with live execution.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_conv_run(td) -> bool:
    src = xar_t15_test_conv_src()
    want = "42|other|42.5|1.5|1|0|42|42|42|42|no"
    py = xar_t15_test_render(src, "py")
    js = xar_t15_test_render(src, "js")
    ts = xar_t15_test_render(src, "ts")
    rs = xar_t15_test_render(src, "rust")
    go = xar_t15_test_render(src, "go")
    erl = xar_t15_test_render(src, "erl")
    cpp = xar_t15_test_render(src, "cpp")
    py_drv = "print('|'.join([conv_str(42), conv_str(7), str(conv_f64(42)), str(conv_f64(7)), str(1 if conv_bool(42) else 0), str(1 if conv_bool(7) else 0), conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7)]))"
    js_drv = "console.log([convStr(42n), convStr(7n), String(convF64(42n)), String(convF64(7n)), convBool(42n)?'1':'0', convBool(7n)?'1':'0', convLet(42n), convArg(42n), convLam()(42n), convBind(42n), convBind(7n)].join('|'));"
    erl_expr = "{alien_mod:conv_str(42), alien_mod:conv_str(7), alien_mod:conv_f64(42), alien_mod:conv_f64(7), alien_mod:conv_bool(42), alien_mod:conv_bool(7), alien_mod:conv_let(42), alien_mod:conv_arg(42), (alien_mod:conv_lam())(42), alien_mod:conv_bind(42), alien_mod:conv_bind(7)}"
    ok_py = xar_st_run_py(td, "t15-conv-py", py, py_drv, want)
    ok_js = xar_st_run_js(td, "t15-conv-js", js, js_drv, want)
    ok_ts = xar_st_run_ts(td, "t15_conv_ts", ts, js_drv, want)
    ok_rs = xar_t15_test_run_rust(td, "t15_conv_rs", "", rs, xar_t15_test_conv_rs_tail(), want)
    ok_go = xar_t15_test_run_go(td, "t15conv", go, xar_t15_test_conv_go_body(), want)
    ok_erl = xar_st_run_erl(
        td,
        "t15-conv-erl",
        erl,
        erl_expr,
        "{\"42\",\"other\",42.5,1.5,true,false,\"42\",\"42\",\"42\",\"42\",\"no\"}"
    )
    ok_cpp = xar_st_run_cpp_one(td, "t15_conv_cpp", cpp, xar_t15_test_conv_cpp_tail(), want)
    txt = xar_t15_test_conv_text_ok(py, js, ts, rs, go, erl, cpp)
    sk = xar_t15_test_check_sk(td, "t15_conv", src, ["protocol Convert", "associatedtype", "Convert_i64_str"], ["interface Convert", "ConvertI64Str"])
    cmp = xar_t15_test_check_compact(src, [
        "(trait (Convert a b)",
        "(impl (Convert i64 str)",
        "(impl (Convert i64 f64)",
        "(impl (Convert i64 bool)",
        "(def- convert"
    ], [
        "(trait (convert a b)",
        "(impl (convert i64 str)",
        "(impl (convert i64 f64)",
        "(impl (convert i64 bool)"
    ])
    ok_tsc, tsc_err = xar_t15_test_check_tsc(td, "t15_conv", ts)
    ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    ((cmp if al_truthy(al_at(sk, 0)) else None) if al_truthy(txt) else None)
                                    if al_truthy(ok_cpp)
                                    else None
                                )
                                if al_truthy(ok_erl)
                                else None
                            )
                            if al_truthy(ok_go)
                            else None
                        )
                        if al_truthy(ok_rs)
                        else None
                    )
                    if al_truthy(ok_tsc)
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
    return xar_st_report(
        "t15-two-result-convert",
        ok,
        (
            "two-result Convert (i64->str/f64/bool, return/let/arg/lambda/bind) across all 10 targets + live py/js/ts/rust/go/erl/cpp ok"
            if al_truthy(ok)
            else (xar_st_m_flags(
                "py"(ok_py),
                "js"(ok_js),
                "ts"(ok_ts),
                "rs"(ok_rs),
                "go"(ok_go),
                "erl"(ok_erl),
                "cpp"(ok_cpp),
                "txt"(txt),
                "cmp"(cmp)
            ) + " tsc=" + xar_okstr(ok_tsc, tsc_err) + al_at(sk, 1))
        )
    )

# Associated-type Seq/Elem fixture with two concrete impls, :where projection, and equality constraint.
# local
def xar_t15_test_seq_src() -> str:
    return ("(trait (Seq c)\n" + "  (:type Elem)\n" + "  (seq-head ((xs c) (d Elem)) -> Elem)\n" + "  (seq-len ((xs c)) -> i64))\n" + "(impl (Seq str)\n" + "  (:type Elem i64)\n" + "  (def seq-head ((xs str) (d i64)) -> i64 (if (equal xs \"\") d (int (len xs))))\n" + "  (def seq-len ((xs str)) -> i64 (int (len xs))))\n" + "(impl (Seq i64)\n" + "  (:type Elem str)\n" + "  (def seq-head ((xs i64) (d str)) -> str (if (= xs 0) d (str \"nz\")))\n" + "  (def seq-len ((xs i64)) -> i64 xs))\n" + "(def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c)\n" + "  (seq-head xs d))\n" + "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64\n" + "  (+ (seq-head xs 0) (seq-len xs)))\n" + "(def use-str-head () -> i64 (seq-head \"abc\" 9))\n" + "(def use-empty-head () -> i64 (seq-head \"\" 9))\n" + "(def use-i64-head () -> str (seq-head 5 (str \"z\")))\n" + "(def use-first-or () -> i64 (first-or \"abcd\" 0))\n" + "(def use-sum-seq () -> i64 (sum-seq \"abc\"))\n")

# Check associated-type Seq/Elem rendering idioms and marker erasure across the 7 core code targets.
# local
def xar_t15_test_seq_text_ok(py: str, js: str, ts: str, rs: str, go: str, erl: str, cpp: str) -> bool:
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
                                                        xar_has_all(cpp, "struct Seq", "using Elem = int64_t;", "using Elem = std::string;")
                                                        if al_truthy(xar_has_all(erl, "seq_head_str", "seq_head_i64", "Elem"))
                                                        else None
                                                    )
                                                    if al_truthy(xar_has_all(go, "type Seq[", "interface"))
                                                    else None
                                                )
                                                if al_truthy(xar_has_all(
                                                    rs,
                                                    "pub trait Seq",
                                                    "type Elem;",
                                                    "type Elem = i64;",
                                                    "type Elem = String;",
                                                    "<C as Seq>::Elem"
                                                ))
                                                else None
                                            )
                                            if al_truthy(xar_has_all(ts, "interface Seq", "Seq_str", "Seq_i64"))
                                            else None
                                        )
                                        if al_truthy(xar_has_all(js, "Seq_str", "Seq_i64"))
                                        else None
                                    )
                                    if al_truthy(xar_has_all(py, "Seq", "Elem", "Seq_str", "Seq_i64"))
                                    else None
                                )
                                if al_truthy(xar_t15_test_no_markers_p(cpp))
                                else None
                            )
                            if al_truthy(xar_t15_test_no_markers_p(erl))
                            else None
                        )
                        if al_truthy(xar_t15_test_no_markers_p(go))
                        else None
                    )
                    if al_truthy(xar_t15_test_no_markers_p(rs))
                    else None
                )
                if al_truthy(xar_t15_test_no_markers_p(ts))
                else None
            )
            if al_truthy(xar_t15_test_no_markers_p(js))
            else None
        )
        if al_truthy(xar_t15_test_no_markers_p(py))
        else None
    )

# Self-test: associated types Seq/Elem and :where constraints across all 10 targets with live execution.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_seq_run(td) -> bool:
    src = xar_t15_test_seq_src()
    want = "3|9|nz|4|6"
    py = xar_t15_test_render(src, "py")
    js = xar_t15_test_render(src, "js")
    ts = xar_t15_test_render(src, "ts")
    rs = xar_t15_test_render(src, "rust")
    go = xar_t15_test_render(src, "go")
    erl = xar_t15_test_render(src, "erl")
    cpp = xar_t15_test_render(src, "cpp")
    py_drv = "print('|'.join([str(use_str_head()), str(use_empty_head()), use_i64_head(), str(use_first_or()), str(use_sum_seq())]))"
    js_drv = "console.log([String(useStrHead()), String(useEmptyHead()), useI64Head(), String(useFirstOr()), String(useSumSeq())].join('|'));"
    rs_tail = "fn main() { println!(\"{}|{}|{}|{}|{}\", use_str_head(), use_empty_head(), use_i64_head(), use_first_or(), use_sum_seq()); }"
    go_body = "fmt.Printf(\"%d|%d|%s|%d|%d\\n\", useStrHead(), useEmptyHead(), useI64Head(), useFirstOr(), useSumSeq())"
    cpp_tail = "#include <iostream>\nint main() { std::cout << use_str_head() << \"|\" << use_empty_head() << \"|\" << use_i64_head() << \"|\" << use_first_or() << \"|\" << use_sum_seq() << \"\\n\"; return 0; }"
    erl_expr = "{alien_mod:use_str_head(), alien_mod:use_empty_head(), alien_mod:use_i64_head(), alien_mod:use_first_or(), alien_mod:use_sum_seq()}"
    ok_py = xar_st_run_py(td, "t15-seq-py", py, py_drv, want)
    ok_js = xar_st_run_js(td, "t15-seq-js", js, js_drv, want)
    ok_ts = xar_st_run_ts(td, "t15_seq_ts", ts, js_drv, want)
    ok_rs = xar_t15_test_run_rust(td, "t15_seq_rs", "", rs, rs_tail, want)
    ok_go = xar_t15_test_run_go(td, "t15seq", go, go_body, want)
    ok_erl = xar_st_run_erl(td, "t15-seq-erl", erl, erl_expr, "{3,9,\"nz\",4,6}")
    ok_cpp = xar_st_run_cpp_one(td, "t15_seq_cpp", cpp, cpp_tail, want)
    txt = xar_t15_test_seq_text_ok(py, js, ts, rs, go, erl, cpp)
    sk = xar_t15_test_check_sk(td, "t15_seq", src, ["protocol Seq", "associatedtype Elem", "Seq_str"], ["interface Seq", "SeqStr"])
    cmp = xar_t15_test_check_compact(src, [
        "(trait (Seq c)",
        "(:type Elem)",
        "(:type Elem i64)",
        "(:type Elem str)",
        ":where (Seq c)",
        "(= (Elem c) i64)",
        "(Elem c)"
    ], [
        "(trait (seq c)",
        "(:type elem)",
        "(:type elem i64)",
        "(:type elem str)",
        ":where (seq c)",
        "(= (elem c) i64)"
    ])
    ok_tsc, tsc_err = xar_t15_test_check_tsc(td, "t15_seq", ts)
    ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    ((cmp if al_truthy(al_at(sk, 0)) else None) if al_truthy(txt) else None)
                                    if al_truthy(ok_cpp)
                                    else None
                                )
                                if al_truthy(ok_erl)
                                else None
                            )
                            if al_truthy(ok_go)
                            else None
                        )
                        if al_truthy(ok_rs)
                        else None
                    )
                    if al_truthy(ok_tsc)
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
    return xar_st_report(
        "t15-assoc-seq-where",
        ok,
        (
            "associated Seq/Elem + :where + equality constraint across all 10 targets + live py/js/ts/rust/go/erl/cpp ok"
            if al_truthy(ok)
            else (xar_st_m_flags(
                "py"(ok_py),
                "js"(ok_js),
                "ts"(ok_ts),
                "rs"(ok_rs),
                "go"(ok_go),
                "erl"(ok_erl),
                "cpp"(ok_cpp),
                "txt"(txt),
                "cmp"(cmp)
            ) + " tsc=" + xar_okstr(ok_tsc, tsc_err) + al_at(sk, 1))
        )
    )

# Parameterized multi-parameter impl and constructor expected-type fixture kept separate for attribution.
# local
def xar_t15_test_param_src() -> str:
    return ("(trait (Show a)\n" + "  (shw ((v a)) -> str))\n" + "(impl (Show i64)\n" + "  (def shw ((v i64)) -> str (if (= v 1) (str \"1\") (str \"n\"))))\n" + "(impl (Show str)\n" + "  (def shw ((v str)) -> str v))\n" + "(trait (Convert a b)\n" + "  (convert ((x a)) -> b))\n" + "(impl (Convert i64 str)\n" + "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n" + "(impl (Convert i64 bool)\n" + "  (def- convert ((x i64)) -> bool (= x 42)))\n" + "(impl ((a Show) (b Show)) (Convert (pair a b) str)\n" + "  (def convert ((x (pair a b))) -> str (cat (shw (car x)) (cat \",\" (shw (cdr x))))))\n" + "(def (to-str a :where (Convert a str)) ((x a)) -> str (convert x))\n" + "(def (to-bool a :where (Convert a bool)) ((x a)) -> bool (convert x))\n" + "(def (to-pair a b :where (Convert a b)) ((x a)) -> (pair a b) (cons x (convert x)))\n" + "(def conv-ctor () -> (pair i64 bool) (cons 1 (convert 42)))\n" + "(def use-pair-bool () -> (pair i64 bool) (to-pair 42))\n" + "(def use-to-str () -> str (to-str 42))\n" + "(def use-to-bool () -> bool (to-bool 42))\n")

# Self-test: parameterized (Convert (pair a b) str), :where generic, and cons expected-type across 10 targets.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_param_run(td) -> bool:
    src = xar_t15_test_param_src()
    py = xar_t15_test_render(src, "py")
    js = xar_t15_test_render(src, "js")
    ts = xar_t15_test_render(src, "ts")
    rs = xar_t15_test_render(src, "rust")
    go = xar_t15_test_render(src, "go")
    erl = xar_t15_test_render(src, "erl")
    cpp = xar_t15_test_render(src, "cpp")
    no_m = (
        (
            (
                (
                    (
                        (xar_t15_test_no_markers_p(cpp) if al_truthy(xar_t15_test_no_markers_p(erl)) else None)
                        if al_truthy(xar_t15_test_no_markers_p(go))
                        else None
                    )
                    if al_truthy(xar_t15_test_no_markers_p(rs))
                    else None
                )
                if al_truthy(xar_t15_test_no_markers_p(ts))
                else None
            )
            if al_truthy(xar_t15_test_no_markers_p(js))
            else None
        )
        if al_truthy(xar_t15_test_no_markers_p(py))
        else None
    )
    ok_py = xar_st_run_py(td, "t15-param-py", py, "print(use_to_str())", "42")
    ok_js = xar_st_run_js(td, "t15-param-js", js, "console.log(useToStr());", "42")
    ok_ts = xar_st_run_ts(td, "t15_param_ts", ts, "console.log(useToStr());", "42")
    ok_erl_live = xar_st_run_erl(
        td,
        "t15-param-erl",
        erl,
        "{alien_mod:use_to_str(),alien_mod:use_to_bool(),alien_mod:use_pair_bool()}",
        "{\"42\",true,[42|true]}"
    )
    ok_rs = xar_t15_test_run_rust(td, "t15_param_rs", "", rs, "fn main() { println!(\"{}|{}\", use_to_str(), <(i64, String) as Convert<String>>::convert((1, String::from(\"b\")))); }\n", "42|1,b")
    sk = xar_t15_test_check_sk(td, "t15_param", src, ["protocol Convert", "Convert_i64_str"], ["interface Convert", "ConvertI64Str"])
    cmp = xar_t15_test_check_compact(src, [
        "(impl ((a Show) (b Show)) (Convert (pair a b) str)",
        ":where (Convert a str)",
        "(cons 1 (convert 42))"
    ], ["(impl ((a show) (b show)) (convert (pair a b) str)", ":where (convert a str)"])
    return xar_st_m_with_val(
        td,
        (go_ok(go_err, "t15_param.go", go, "go"))(
            erl_ok(erl_err, "alien_mod.erl", erl, "erl"),
            cpp_ok(cpp_err, "t15_param.cpp", cpp, "cpp")
        ),
        (
            lambda ok:
                xar_st_report(
                    "t15-param-impl-ctor",
                    ok,
                    (
                        "parameterized Convert (pair a b) str, :where generic, and cons want across all 10 targets + live py/js/ts/rust/erl ok"
                        if al_truthy(ok)
                        else (xar_st_m_flags(
                            "nom"(no_m),
                            "py"(ok_py),
                            "js"(ok_js),
                            "ts"(ok_ts),
                            "rs"(ok_rs),
                            "erl-live"(ok_erl_live),
                            "cmp"(cmp)
                        ) + " " + xar_st_m_okstrs("go"(go_ok, go_err), "erl"(erl_ok, erl_err), "cpp"(cpp_ok, cpp_err)) + al_at(sk, 1))
                    )
                )
        )((
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            ((cmp if al_truthy(al_at(sk, 0)) else None) if al_truthy(cpp_ok) else None)
                                            if al_truthy(erl_ok)
                                            else None
                                        )
                                        if al_truthy(go_ok)
                                        else None
                                    )
                                    if al_truthy(ok_erl_live)
                                    else None
                                )
                                if al_truthy(ok_rs)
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
                if al_truthy(no_m)
                else None
            ))
    )

# Full typed structural record fixture exercising unsorted keys, optional absent, present nil, open numeric key, and !record.
# local
def xar_t15_test_rec_src() -> str:
    return ("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n" + "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n" + "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n" + "(def read-host ((c Cfg)) -> str (get c ':host))\n" + "(def read-opt-timeout ((c Cfg)) -> (? i64) (get c ':timeout))\n" + "(def read-opt-note ((c Cfg)) -> (? str) (get c ':note))\n" + "(def read-timeout-or ((c Cfg)) -> i64 (get-or c ':timeout 5000))\n" + "(def read-tls-or ((c Cfg)) -> (? bool) (get-or c ':tls t))\n" + "(def read-note-or ((c Cfg)) -> (? str) (get-or c ':note \"fb\"))\n" + "(def open-host ((m (record (:host str) &open))) -> str (get m ':host))\n" + "(def (row-host r) ((m (record (:host str) &open r))) -> str (get m ':host))\n" + "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n" + "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n" + "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n" + "(def uniq-host ((c (!record (:host str) (:port i64)))) -> str (get c ':host))\n" + "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n")

# Go and C++20 live-executable record fixture using universal map returns compatible with heterogeneous AlMap/map[any]any.
# local
def xar_t15_test_rec_native_src() -> str:
    return ("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n" + "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n" + "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n" + "(def read-host ((c Cfg)) -> any (get c ':host))\n" + "(def opt-timeout-nil-p ((c Cfg)) -> i64 (if (null (get c ':timeout)) 1 0))\n" + "(def opt-note-nil-p ((c Cfg)) -> i64 (if (null (get c ':note)) 1 0))\n" + "(def read-timeout-or ((c Cfg)) -> any (get-or c ':timeout 5000))\n" + "(def tls-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':tls t)) 1 0))\n" + "(def note-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':note \"fb\")) 1 0))\n" + "(def open-host ((m (record (:host str) &open))) -> any (get m ':host))\n" + "(def (row-host r) ((m (record (:host str) &open r))) -> any (get m ':host))\n" + "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n" + "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n" + "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n" + "(def uniq-host ((c (!record (:host str) (:port i64)))) -> any (get c ':host))\n" + "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n")

# Rust live-executable record signature fixture checking closed, open, row-polymorphic, and !record types.
# local
def xar_t15_test_rec_rs_src() -> str:
    return ("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n" + "(def keep-cfg ((c Cfg)) -> Cfg c)\n" + "(def keep-open ((m (record (:host str) &open))) -> (record (:host str) &open) m)\n" + "(def (keep-row r) ((m (record (:host str) &open r))) -> (record (:host str) &open r) m)\n" + "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n")

# Check canonical record type spellings and annotations across the 7 core code targets.
# local
def xar_t15_test_rec_text_ok(py: str, js: str, ts: str, rs: str, go: str, erl: str, cpp: str) -> bool:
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
                                                        xar_has_all(cpp, "AlMap /* record {:host: std::string", "/* record {:host: std::string} open */")
                                                        if al_truthy(xar_has_all(erl, "#{':host' := string()", "':timeout' => integer()", "_ => term()"))
                                                        else None
                                                    )
                                                    if al_truthy(xar_has_all(go, "map[any]any /* record {:host string", "/* record {:host string} open */"))
                                                    else None
                                                )
                                                if al_truthy(xar_has_all(rs, "HashMap<Val, Val> /* record {:host: String", "/* record {:host: String} open */"))
                                                else None
                                            )
                                            if al_truthy(xar_has_all(
                                                ts,
                                                "AlRecord<{ \":host\": string; \":note\"?: string | null; \":port\": bigint; \":timeout\"?: bigint | null; \":tls\": boolean | null }>",
                                                "ReadonlyMap<unknown, unknown>",
                                                "/** @unique */"
                                            ))
                                            else None
                                        )
                                        if al_truthy(xar_has_all(js, "Map<symbol, *>", "@unique"))
                                        else None
                                    )
                                    if al_truthy(xar_has_all(
                                        py,
                                        "Annotated[dict[_AlSym, Any], \"record :host",
                                        ":timeout",
                                        "Annotated[dict[Any, Any], \"record :host",
                                        "open",
                                        "@unique"
                                    ))
                                    else None
                                )
                                if al_truthy(xar_t15_test_no_markers_p(cpp))
                                else None
                            )
                            if al_truthy(xar_t15_test_no_markers_p(erl))
                            else None
                        )
                        if al_truthy(xar_t15_test_no_markers_p(go))
                        else None
                    )
                    if al_truthy(xar_t15_test_no_markers_p(rs))
                    else None
                )
                if al_truthy(xar_t15_test_no_markers_p(ts))
                else None
            )
            if al_truthy(xar_t15_test_no_markers_p(js))
            else None
        )
        if al_truthy(xar_t15_test_no_markers_p(py))
        else None
    )

# Build the Rust driver exercising closed, open (with numeric key), row-polymorphic, and unique records.
# local
def xar_t15_test_rec_rs_tail() -> str:
    return ("fn main() {\n" + "    let mut c = HashMap::new();\n" + "    c.insert(Val::Sym(\":host\"), Val::Str(\"127.0.0.1\"));\n" + "    c.insert(Val::Sym(\":port\"), Val::Int(8080));\n" + "    c.insert(Val::Sym(\":tls\"), Val::Nil);\n" + "    let mut o = HashMap::new();\n" + "    o.insert(Val::Sym(\":host\"), Val::Str(\"srv\"));\n" + "    o.insert(Val::Int(99), Val::Str(\"extra\"));\n" + "    let mut u = HashMap::new();\n" + "    u.insert(Val::Sym(\":host\"), Val::Str(\"u\"));\n" + "    u.insert(Val::Sym(\":port\"), Val::Int(9000));\n" + "    let c2 = keep_cfg(c);\n" + "    let o2 = keep_open(o.clone());\n" + "    let r2 = keep_row(o);\n" + "    let u2 = keep_uniq(u);\n" + "    println!(\"{}|{}|{}|{}\", c2.len(), o2.len(), r2.len(), u2.len());\n" + "}\n")

# Build the C++20 main driver verifying optional absent, present nil, get-or presence, open numeric key, and !record.
# local
def xar_t15_test_rec_cpp_tail() -> str:
    return ("#include <iostream>\n" + "int main() {\n" + "  auto a = mk_absent();\n" + "  auto b = mk_present();\n" + "  auto o = mk_open();\n" + "  auto u = keep_uniq(mk_uniq());\n" + "  std::cout << static_cast<std::string>(read_host(a))\n" + "            << \"|\" << opt_timeout_nil_p(a) << \"|\" << opt_note_nil_p(b)\n" + "            << \"|\" << static_cast<int64_t>(read_timeout_or(a))\n" + "            << \"|\" << static_cast<int64_t>(read_timeout_or(b))\n" + "            << \"|\" << tls_or_nil_p(a) << \"|\" << note_or_nil_p(b)\n" + "            << \"|\" << static_cast<std::string>(open_host(o))\n" + "            << \"|\" << static_cast<std::string>(row_host(o))\n" + "            << \"|\" << static_cast<std::string>(read_open_num(o))\n" + "            << \"|\" << static_cast<std::string>(uniq_host(u)) << \"\\n\";\n" + "  return 0;\n" + "}\n")

# Run the Python, JS, TS (Node + optional strict tsc), and Erlang live record checks.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_rec_dyn(td, py: str, js: str, ts: str, erl: str):
    py_drv = ("a = mk_absent(); b = mk_present(); o = mk_open(); u = keep_uniq(mk_uniq())\n" + "print('|'.join([read_host(a), str(read_opt_timeout(a) is None), str(read_opt_note(b) is None), " + "str(read_timeout_or(a)), str(read_timeout_or(b)), str(read_tls_or(a) is None), str(read_note_or(b) is None), " + "open_host(o), row_host(o), str(read_open_num(o)), uniq_host(u)]))")
    js_drv = ("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n" + "console.log([readHost(a), String(readOptTimeout(a) == null), String(readOptNote(b) === null), " + "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), " + "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));")
    ts_drv = ("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n" + "console.log([readHost(a), String(readOptTimeout(a) === null), String(readOptNote(b) === null), " + "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), " + "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));")
    erl_expr = ("begin A = alien_mod:mk_absent(), B = alien_mod:mk_present(), O = alien_mod:mk_open(), U = alien_mod:keep_uniq(alien_mod:mk_uniq()), " + "{alien_mod:read_host(A), alien_mod:read_opt_timeout(A), alien_mod:read_opt_note(B), " + "alien_mod:read_timeout_or(A), alien_mod:read_timeout_or(B), alien_mod:read_tls_or(A), alien_mod:read_note_or(B), " + "alien_mod:open_host(O), alien_mod:row_host(O), alien_mod:read_open_num(O), alien_mod:uniq_host(U)} end")
    ok_py = xar_st_run_py(
        td,
        "t15-rec-py",
        py,
        py_drv,
        "127.0.0.1|True|True|5000|250|True|True|srv|srv|extra|u"
    )
    ok_js = xar_st_run_js(
        td,
        "t15-rec-js",
        js,
        js_drv,
        "127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u"
    )
    ok_ts = xar_st_run_ts(
        td,
        "t15_rec_ts",
        ts,
        ts_drv,
        "127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u"
    )
    ok_erl = xar_st_run_erl(
        td,
        "t15-rec-erl",
        erl,
        erl_expr,
        "{\"127.0.0.1\",nil,nil,5000,250,nil,nil,\"srv\",\"srv\",\"extra\",\"u\"}"
    )
    ok_tsc, tsc_err = xar_t15_test_check_tsc(td, "t15_rec", ts)
    return [
        (
            (
                ((ok_erl if al_truthy(ok_tsc) else None) if al_truthy(ok_ts) else None)
                if al_truthy(ok_js)
                else None
            )
            if al_truthy(ok_py)
            else None
        ),
        (xar_st_m_flags("py"(ok_py), "js"(ok_js), "ts"(ok_ts), "erl"(ok_erl)) + " tsc=" + xar_okstr(ok_tsc, tsc_err))
    ]

# Self-test: structural records (optional absent, present nil, get-or presence, open numeric key, !record) across 10 targets.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_rec_run(td) -> bool:
    src = xar_t15_test_rec_src()
    nsrc = xar_t15_test_rec_native_src()
    rsrc = xar_t15_test_rec_rs_src()
    py = xar_t15_test_render(src, "py")
    js = xar_t15_test_render(src, "js")
    ts = xar_t15_test_render(src, "ts")
    rs = xar_t15_test_render(src, "rust")
    go = xar_t15_test_render(src, "go")
    erl = xar_t15_test_render(src, "erl")
    cpp = xar_t15_test_render(src, "cpp")
    go_nat = xar_t15_test_render(nsrc, "go")
    cpp_nat = xar_t15_test_render(nsrc, "cpp")
    rs_nat = xar_t15_test_render(rsrc, "rust")
    rs_hdr = "use std::collections::HashMap;\n#[derive(Clone, Debug, PartialEq, Eq, Hash)]\npub enum Val { Sym(&'static str), Int(i64), Str(&'static str), Nil }\n"
    go_body = ("a := mkAbsent(); b := mkPresent(); o := mkOpen(); u := keepUniq(mkUniq())\n" + "fmt.Printf(\"%v|%d|%d|%v|%v|%d|%d|%v|%v|%v|%v\\n\", " + "readHost(a), optTimeoutNilP(a), optNoteNilP(b), readTimeoutOr(a), readTimeoutOr(b), " + "tlsOrNilP(a), noteOrNilP(b), openHost(o), rowHost(o), readOpenNum(o), uniqHost(u))")
    dyn = xar_t15_test_rec_dyn(td, py, js, ts, erl)
    ok_go = xar_t15_test_run_go(td, "t15rec", go_nat, go_body, "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u")
    ok_cpp = xar_st_run_cpp_one(
        td,
        "t15_rec_cpp",
        cpp_nat,
        xar_t15_test_rec_cpp_tail(),
        "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u"
    )
    ok_rs = xar_t15_test_run_rust(td, "t15_rec_rs", rs_hdr, rs_nat, xar_t15_test_rec_rs_tail(), "3|2|2|2")
    txt = xar_t15_test_rec_text_ok(py, js, ts, rs, go, erl, cpp)
    sk = xar_t15_test_check_sk(td, "t15_rec", src, ["[AnyHashable: Any] /* record", "open", "inout"], ["Map<Any, Any?> /* record", "open"])
    cmp = xar_t15_test_check_compact(src, [
        "(record (:port i64) (:host str)",
        "(:timeout :opt i64)",
        "(:note :opt (? str))",
        "&open",
        "(!record (:host str) (:port i64))",
        "(get-or c ':timeout 5000)"
    ], [
        "(record",
        "(:port i64)",
        "(:host str)",
        "(:timeout :opt i64)",
        "&open",
        "(!record (:host str) (:port i64))"
    ])
    ok = (
        (
            (
                (
                    ((cmp if al_truthy(al_at(sk, 0)) else None) if al_truthy(txt) else None)
                    if al_truthy(ok_rs)
                    else None
                )
                if al_truthy(ok_cpp)
                else None
            )
            if al_truthy(ok_go)
            else None
        )
        if al_truthy(al_at(dyn, 0))
        else None
    )
    return xar_st_report(
        "t15-records",
        ok,
        (
            "records (optional absent/present nil, get-or presence, open numeric key, &open r, !record) across all 10 targets + live py/js/ts/erl/go/cpp/rust ok"
            if al_truthy(ok)
            else (al_at(dyn, 1) + xar_st_m_flags("go"(ok_go), "cpp"(ok_cpp), "rs"(ok_rs), "txt"(txt), "cmp"(cmp)) + al_at(sk, 1))
        )
    )

# Assert that rendering `src` fails closed with an error containing `needle` for every language in `langs`.
# local
# !caps: !try
def xar_t15_test_diag_raises_all(src: str, langs, needle: str) -> bool:
    if (langs is None):
        return True
    else:
        ok, msg = xar_t15_test_try_render(src, head(langs))
        if ((not al_truthy(ok)) and al_truthy(xar_str_contains_p(msg, needle))):
            return xar_t15_test_diag_raises_all(src, tail(langs), needle)
        else:
            return None

# Self-test: fail-closed erasure collision, return-only ambiguity, and duplicate record key diagnostics.
# local
# !caps: (!io !try)
def xar_t15_test_diag_run() -> bool:
    col_lbl_src = ("(struct foo-bar (x i64))\n" + "(struct foo_bar (x i64))\n" + "(trait (Convert a b) (convert ((x a)) -> b))\n" + "(impl (Convert foo-bar str) (def convert ((x foo-bar)) -> str (str \"a\")))\n" + "(impl (Convert foo_bar str) (def convert ((x foo_bar)) -> str (str \"b\")))\n")
    col_nat_src = ("(type AliasI64 i64)\n" + "(trait (Convert a b) (convert ((x a)) -> b))\n" + "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"a\")))\n" + "(impl (Convert AliasI64 str) (def convert ((x AliasI64)) -> str (str \"b\")))\n")
    ambig_src = ("(trait (Convert a b) (convert ((x a)) -> b))\n" + "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"42\")))\n" + "(impl (Convert i64 f64) (def convert ((x i64)) -> f64 42.5))\n" + "(def ambig () (convert 42))\n")
    dup_rec_src = "(def bad-rec ((r (record (:host str) (:host i64)))) -> i64 0)\n"
    all9 = ["py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin"]
    ok_col_lbl = xar_t15_test_diag_raises_all(col_lbl_src, ["py", "js", "ts", "go", "erl", "swift", "kotlin"], "collide after erasure in ")
    ok_col_nat = xar_t15_test_diag_raises_all(col_nat_src, ["rust", "cpp"], "collide after erasure in ")
    ok_ambig = xar_t15_test_diag_raises_all(ambig_src, all9, "needs an explicit witness in ")
    ok_ambig_cmp = (lambda ok, _o: ok)(*(xar_t15_test_try_render(ambig_src, "compact")))
    ok_dup = xar_t15_test_diag_raises_all(dup_rec_src, all9, "duplicate record key")
    row_src = "(def (f r) ((x r) (c (record (:host str) &open r))) -> str (get c ':host))"
    ok_row = xar_t15_test_diag_raises_all(row_src, all9, "also occurs as a value type")
    helpers = ("(trait (Dual a b) (m-fast ((x a)) -> b) (m_fast ((x a)) -> b))\n" + "(impl (Dual i64 str) (def m-fast ((x i64)) -> str \"dash\") (def m_fast ((x i64)) -> str \"under\"))\n")
    ok_helpers = xar_t15_test_diag_raises_all(helpers, ["py"], "collide after erasure in ")
    alias_src = ("(type ResultText str)\n(trait (Convert a b) (convert ((x a)) -> b))\n" + "(impl (Convert i64 ResultText) (def convert ((x i64)) -> ResultText \"ok\"))\n" + "(def use-alias () -> ResultText (convert 1))\n")
    ok_alias = (lambda pass_, _out: pass_)(*(xar_t15_test_try_render(alias_src, "ts")))
    ok = (
        (
            (
                (
                    (
                        ((ok_alias if al_truthy(ok_helpers) else None) if al_truthy(ok_row) else None)
                        if al_truthy(ok_dup)
                        else None
                    )
                    if al_truthy(ok_ambig_cmp)
                    else None
                )
                if al_truthy(ok_ambig)
                else None
            )
            if al_truthy(ok_col_nat)
            else None
        )
        if al_truthy(ok_col_lbl)
        else None
    )
    return xar_st_report(
        "t15-diagnostics",
        ok,
        (
            "erasure collision (label + native alias), return-only ambiguity (9 targets, compact kept), and duplicate record key fail closed"
            if al_truthy(ok)
            else ("diag:" + xar_st_m_flags(
                "col-lbl"(ok_col_lbl),
                "col-nat"(ok_col_nat),
                "ambig"(ok_ambig),
                "ambig-cmp"(ok_ambig_cmp),
                "dup"(ok_dup)
            ))
        )
    )

# Render both record-call fixtures on every target so row and refinement metadata reach their type printers.
# local
# !caps: !io
def xar_t15_test_record_calls() -> bool:
    port_src = ("(type Port (i64 port (>= port 1)))\n" + "(def f ((c (record (:port Port)))) -> i64 1)\n" + "(def use-port () -> i64 (f (map ':port 80)))\n" + "(def make-cfg () -> (record (:port Port)) (map ':port 80))\n")
    row_src = ("(def (with-host r) ((cfg (record (:host str) &open r)) (h str))\n" + "  -> (record (:host str) &open r) (put cfg ':host h))\n" + "(def use-host () (get (with-host (map ':host \"a\" ':port 1) \"b\") ':port))\n")
    langs = ["py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin", "compact-ast"]
    check = (lambda src: xar_all_p(langs, (lambda lang: xar_t15_test_no_markers_p(xar_t15_test_render(src, lang)))))
    return (
        xar_st_report(
            "t15-record-row-call",
            check(row_src),
            "row-polymorphic record call across all 10 targets"
        )
        if al_truthy(xar_st_report(
            "t15-record-refinement-call",
            check(port_src),
            "refinement binder shares its alias name"
        ))
        else None
    )

# Check that C++ aliases and flattened witness names get an explicit collision diagnostic.
# local
# !caps: (!io !try)
def xar_t15_test_cpp_collisions() -> bool:
    alias_src = ("(trait (Conv a b) (conv ((p a)) -> b))\n" + "(impl (Conv i64 int) (def conv ((p i64)) -> int 1))\n" + "(impl (Conv i64 i64) (def conv ((p i64)) -> i64 2))\n")
    label_src = ("(struct x (v i64)) (struct x_y (v i64)) (struct y_z (v i64)) (struct z (v i64))\n" + "(trait (C a b) (cc ((p a) (q b)) -> i64))\n" + "(impl (C x y_z) (def cc ((p x) (q y_z)) -> i64 1))\n" + "(impl (C x_y z) (def cc ((p x_y) (q z)) -> i64 2))\n" + "(def main () (list (cc (x 1) (y_z 2)) (cc (x_y 1) (z 2))))\n")
    needle = "collide after erasure in cpp"
    alias_ok = xar_t15_test_diag_raises_all(alias_src, ["cpp"], needle)
    label_ok = xar_t15_test_diag_raises_all(label_src, ["cpp"], needle)
    return xar_st_report(
        "t15-cpp-collisions",
        (label_ok if al_truthy(alias_ok) else None),
        xar_st_m_flags("int-alias"(alias_ok), "witness-label"(label_ok))
    )

# Compile and execute a C++ constraint using a module-qualified associated type and method.
# local
# !caps: (!io !fs !exec)
def xar_t15_test_cpp_qualified_projection(td) -> bool:
    src = ("(module sq (export Seq hd Elem)\n" + "  (trait (Seq c) (:type Elem) (hd ((xs c)) -> Elem))\n" + "  (impl (Seq i64) (:type Elem i64) (def hd ((xs i64)) -> i64 3)))\n" + "(import sq)\n" + "(def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/hd xs))\n" + "(import sq :as s)\n" + "(def (from-alias c :where (s/Seq c) (= (s/Elem c) i64)) ((xs c)) -> i64 (s/hd xs))\n")
    code = xar_t15_test_render(src, "cpp")
    text_ok = xar_has_all(code, "std::same_as<typename sq::Seq<C>::Elem, int64_t>", "return sq::Seq<C>::hd(xs);")
    run_ok = xar_st_run_cpp_one(
        td,
        "t15_cpp_qualified_projection",
        code,
        "#include <iostream>\nint main() { std::cout << g(int64_t{1}) << '|' << from_alias(int64_t{2}) << '\\n'; }",
        "3|3"
    )
    return xar_st_report(
        "t15-cpp-qualified-projection",
        (run_ok if al_truthy(text_ok) else None),
        xar_st_m_flags("text"(text_ok), "cpp"(run_ok))
    )

# Run Wave-T15 renderer self-tests, including the merge-review regressions.
# !caps: (!io !fs !exec !try)
def xar_t15_test_run(td) -> bool:
    ok1 = xar_t15_test_conv_run(td)
    ok2 = xar_t15_test_seq_run(td)
    ok3 = xar_t15_test_param_run(td)
    ok4 = xar_t15_test_rec_run(td)
    ok5 = xar_t15_test_diag_run()
    ok6 = xar_t15_test_record_calls()
    ok7 = xar_t15_test_cpp_collisions()
    ok8 = xar_t15_test_cpp_qualified_projection(td)
    return (
        (
            (
                (
                    (((ok8 if al_truthy(ok7) else None) if al_truthy(ok6) else None) if al_truthy(ok5) else None)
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
    )

