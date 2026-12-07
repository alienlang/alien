// [Alien pure view (rust) | 36 fns, 0 structs | 18 effectful]
// effects: sys-exec=7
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
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Render Alien source to one target, returning the rendered text or empty string on parse error.
// local
fn xar_t15_test_render(src: String, lang: String) -> String {
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        ""
    } else {
        let forms = tail(pres);
        if (lang == "compact-src") {
            xar_st_m_rcmp_src(src, forms, HashMap::new())
        } else if (lang == "compact-ast") {
            xar_st_m_rcmp(forms, "", HashMap::new())
        } else {
            xar_st_m_rs(src, forms, lang, None)
        }
    }
}

/// Render Alien source inside `xa-try` so diagnostic tests can assert fail-closed error messages.
// local
// !caps: !try
fn xar_t15_test_try_render(src: String, lang: String) -> Val {
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        (None, tail(pres))
    } else {
        let forms = tail(pres);
        let tr = xa_try(
            (|| {
                if (lang == "compact") {
                    xar_st_m_rcmp_src(src, forms, HashMap::new())
                } else {
                    xar_st_m_rs(src, forms, lang, None)
                }
            })
        );
        if (vecp(tr) && al_eq(al_at(tr, 0), sym("ok"))) {
            (true, (al_at(tr, 1)).to_string())
        } else {
            (None, (if vecp(tr) { al_at(tr, 1) } else { tr }).to_string())
        }
    }
}

/// Check that every needle substring appears in `hay`.
// local
fn xar_t15_test_has_list(hay: String, needles: Val) -> bool {
    if needles.is_none() {
        true
    } else if al_truthy(&(xar_str_contains_p(hay, head(needles)))) {
        xar_t15_test_has_list(hay, tail(needles))
    } else {
        None
    }
}

/// Confirm that internal Wave-T15 resolution markers never leak into target code.
// local
fn xar_t15_test_no_markers_p(out: String) -> bool {
    if (out.len() > 0) {
        xar_st_m_has_none(out, "__xar_t15_call", "__xar_t15_generic")
    } else {
        None
    }
}

/// Type-check rendered TypeScript with `tsc --noEmit --strict` when installed, else emit `[SKIP]`.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_check_tsc(td: Val, stem: String, ts: String) -> Val {
    let tsc = xar_which_cached("tsc", td);
    if (tsc == "") {
        xar_skip("tsc", concat(stem, " tsc --noEmit --strict"), concat(td, "/x"));
        (true, "SKIPPED")
    } else {
        let tp = xar_path_join(td, concat(stem, "_strict.ts"));
        let _w = write_file(tp, ts);
        let r = sys_exec(vec![tsc, "--noEmit", "--strict", "--target", "ES2022", "--module", "ES2022", tp], "");
        let err = xar_trim(concat(nth(1, r), " ", nth(2, r)));
        xar_safe_unlink(tp);
        if (head(r) == 0) {
            (true, "")
        } else {
            print(concat("  ", stem, " tsc: ", err));
            (None, err)
        }
    }
}

/// Compile and execute a rendered Rust file with an optional prelude and `main` tail under `rustc`.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_run_rust(td: Val, stem: String, hdr: String, rs: String, tail_2: String, want: String) -> bool {
    let rc = xar_which_cached("rustc", td);
    if (rc == "") {
        xar_skip("rustc", concat(stem, " rust run"), concat(td, "/x"));
        true
    } else {
        let src = xar_path_join(td, concat(stem, ".rs"));
        let exe = xar_path_join(td, concat(stem, "_bin"));
        let full = concat((if (hdr.len() > 0) { concat(hdr, "\n") } else { "" }), rs, "\n", tail_2, "\n");
        let _w = write_file(src, full);
        let cr = sys_exec(vec![rc, "--edition=2021", "-o", exe, src], "");
        xar_safe_unlink(src);
        if (!(head(cr) == 0)) {
            print(concat("  ", stem, " rustc: ", xar_trim(nth(2, cr))));
            None
        } else {
            let rr = sys_exec(vec![exe], "");
            xar_safe_unlink(exe);
            ((head(rr) == 0) && (xar_trim(head(tail(rr))) == want))
        }
    }
}

/// Build, vet, and execute a rendered Go view alongside a separate `main` driver file in an offline module.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_run_go(td: Val, tag: String, go_src: String, driver_body: String, want: String) -> bool {
    let gob = xar_which_cached("go", concat(td, "/x"));
    if (gob == "") {
        xar_skip("go", concat(tag, " go build+run"), concat(td, "/x"));
        true
    } else {
        let dir = xar_path_join(td, concat(tag, "_go"));
        let _mk = sys_mkdir(dir);
        let pkg_line = "package alien\n";
        let pos = string_find(go_src, pkg_line, 0);
        let view = if (pos >= 0) {
            concat((&go_src[0..pos] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "package main\n", (&go_src[al_wrap((pos + pkg_line.len()))..go_src.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            go_src
        };
        let drv = concat("package main\nimport \"fmt\"\nfunc main() {\n", driver_body, "\n}\n");
        let _m = write_file(xar_path_join(dir, "go.mod"), concat("module ", tag, "\n\ngo 1.21\n"));
        let _v = write_file(xar_path_join(dir, "view.go"), view);
        let _d = write_file(xar_path_join(dir, "driver_main.go"), drv);
        let sh = "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" vet ./... && \"$1\" build -o run_bin ./... && ./run_bin";
        let r = sys_exec(vec!["/bin/sh", "-c", sh, "_", gob, dir], "");
        sys_exec(vec!["/bin/rm", "-rf", "--", dir], "");
        if ((head(r) == 0) && (xar_trim(head(tail(r))) == want)) {
            true
        } else {
            print(concat("  ", tag, " go run: rc=", head(r).to_string(), " out=", xar_trim(head(tail(r))), " err=", xar_trim(nth(2, r))));
            None
        }
    }
}

/// Run optional `swiftc -parse` syntax validation, emitting `[SKIP]` when `swiftc` is absent.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_swift_tool(td: Val, stem: String, code: String) -> bool {
    let swb = xar_which_cached("swiftc", td);
    if (swb == "") {
        xar_skip("swiftc", concat(stem, " swift syntax check"), concat(td, "/x"));
        true
    } else {
        let p = xar_path_join(td, concat(stem, ".swift"));
        let _w = write_file(p, code);
        let r = sys_exec(vec![swb, "-parse", p], "");
        xar_safe_unlink(p);
        (head(r) == 0)
    }
}

/// Run optional `kotlinc` syntax validation, emitting `[SKIP]` when `kotlinc` is absent.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_kotlin_tool(td: Val, stem: String, code: String) -> bool {
    let ktb = xar_which_cached("kotlinc", td);
    if (ktb == "") {
        xar_skip("kotlinc", concat(stem, " kotlin syntax check"), concat(td, "/x"));
        true
    } else {
        let p = xar_path_join(td, concat(stem, ".kt"));
        let jar = xar_path_join(td, concat(stem, ".jar"));
        let _w = write_file(p, code);
        let r = sys_exec(vec![ktb, p, "-d", jar], "");
        xar_safe_unlink(p);
        xar_safe_unlink(jar);
        (head(r) == 0)
    }
}

/// Verify Swift and Kotlin delimiter balance, determinism, target needles, clean markers, and optional compilers.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_check_sk(td: Val, stem: String, src: String, sw_needles: Val, kt_needles: Val) -> Val {
    let sw1 = xar_t15_test_render(src, "swift");
    let sw2 = xar_t15_test_render(src, "swift");
    let kt1 = xar_t15_test_render(src, "kotlin");
    let kt2 = xar_t15_test_render(src, "kotlin");
    let sw_det = (sw1 == sw2);
    let kt_det = (kt1 == kt2);
    let sw_bal = xar_st_sk_balanced_p(sw1);
    let kt_bal = xar_st_sk_balanced_p(kt1);
    let sw_txt = if al_truthy(&(xar_t15_test_no_markers_p(sw1))) {
        xar_t15_test_has_list(sw1, sw_needles)
    } else {
        None
    };
    let kt_txt = if al_truthy(&(xar_t15_test_no_markers_p(kt1))) {
        xar_t15_test_has_list(kt1, kt_needles)
    } else {
        None
    };
    let sw_tool = xar_t15_test_swift_tool(td, stem, sw1);
    let kt_tool = xar_t15_test_kotlin_tool(td, stem, kt1);
    let ok = if al_truthy(&(sw_det)) {
        if al_truthy(&(kt_det)) {
            if al_truthy(&(sw_bal)) {
                if al_truthy(&(kt_bal)) {
                    if al_truthy(&(sw_txt)) {
                        (if al_truthy(&(kt_txt)) { (if al_truthy(&(sw_tool)) { kt_tool } else { None }) } else { None })
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    vec![
        ok,
        concat(" sk:", xar_st_m_flags(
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
}

/// Verify both source-preserving and AST compact views preserve Wave-T15 forms and re-parse cleanly.
// local
fn xar_t15_test_check_compact(src: String, src_needles: Val, ast_needles: Val) -> bool {
    let cs = xar_t15_test_render(src, "compact-src");
    let ca = xar_t15_test_render(src, "compact-ast");
    let ps = xar_parse_lisp(cs);
    let pa = xar_parse_lisp(ca);
    if (!head(ps).is_none()) {
        if (!head(pa).is_none()) {
            if al_truthy(&(xar_t15_test_has_list(cs, src_needles))) {
                xar_t15_test_has_list(ca, ast_needles)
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

/// Core two-result Convert fixture with three concrete impls (including def-) and return-only resolution contexts.
// local
fn xar_t15_test_conv_src() -> String {
    concat("(trait (Convert a b)\n", "  (convert ((x a)) -> b))\n", "(impl (Convert i64 str)\n", "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n", "(impl (Convert i64 f64)\n", "  (def convert ((x i64)) -> f64 (if (= x 42) 42.5 1.5)))\n", "(impl (Convert i64 bool)\n", "  (def- convert ((x i64)) -> bool (= x 42)))\n", "(def conv-str ((n i64)) -> str (convert n))\n", "(def conv-f64 ((n i64)) -> f64 (convert n))\n", "(def conv-bool ((n i64)) -> bool (convert n))\n", "(def conv-let ((n i64)) -> str (let (((s str) (convert n))) s))\n", "(def recv-str ((x str)) -> str x)\n", "(def conv-arg ((n i64)) -> str (recv-str (convert n)))\n", "(def conv-lam () -> (fn (i64) str) (lambda ((x i64)) -> str (convert x)))\n", "(def conv-bind ((n i64)) -> str\n", "  (bind ((s str) (b bool)) (values (convert n) (convert n))\n", "    (if b s (str \"no\"))))\n")
}

/// Check multi-parameter Convert rendering idioms and marker erasure across the 7 compiled/interpreted targets.
// local
fn xar_t15_test_conv_text_ok(py: String, js: String, ts: String, rs: String, go: String, erl: String, cpp: String) -> bool {
    if al_truthy(&(xar_t15_test_no_markers_p(py))) {
        if al_truthy(&(xar_t15_test_no_markers_p(js))) {
            if al_truthy(&(xar_t15_test_no_markers_p(ts))) {
                if al_truthy(&(xar_t15_test_no_markers_p(rs))) {
                    if al_truthy(&(xar_t15_test_no_markers_p(go))) {
                        if al_truthy(&(xar_t15_test_no_markers_p(erl))) {
                            if al_truthy(&(xar_t15_test_no_markers_p(cpp))) {
                                if al_truthy(&(xar_has_all(py, "Protocol", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool"))) {
                                    if al_truthy(&(xar_has_all(js, "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool"))) {
                                        if al_truthy(&(xar_has_all(ts, "interface Convert", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool"))) {
                                            if al_truthy(&(xar_has_all(
                                                    rs,
                                                    "pub trait Convert",
                                                    "impl Convert<String> for i64",
                                                    "impl Convert<f64> for i64",
                                                    "impl Convert<bool> for i64"
                                                ))) {
                                                if al_truthy(&(xar_has_all(go, "type Convert[", "interface"))) {
                                                    if al_truthy(&(xar_has_all(erl, "convert_i64_str", "convert_i64_f64", "convert_i64_bool"))) {
                                                        xar_has_all(
                                                            cpp,
                                                            "struct Convert",
                                                            "template <>",
                                                            "Convert<int64_t, std::string>",
                                                            "Convert<int64_t, double>",
                                                            "Convert<int64_t, bool>"
                                                        )
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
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

/// Build the Rust main driver exercising all Convert impls and return-only call sites.
// local
fn xar_t15_test_conv_rs_tail() -> String {
    concat("fn main() {\n", "    let b1 = if conv_bool(42) { 1 } else { 0 };\n", "    let b0 = if conv_bool(7) { 1 } else { 0 };\n", "    println!(\"{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}\",\n", "        conv_str(42), conv_str(7), conv_f64(42), conv_f64(7), b1, b0,\n", "        conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7));\n", "}\n")
}

/// Build the Go driver body exercising all Convert impls and return-only call sites.
// local
fn xar_t15_test_conv_go_body() -> String {
    concat("b2i := func(b bool) int { if b { return 1 }; return 0 }\n", "fmt.Printf(\"%s|%s|%.1f|%.1f|%d|%d|%s|%s|%s|%s|%s\\n\",\n", "  convStr(42), convStr(7), convF64(42), convF64(7), b2i(convBool(42)), b2i(convBool(7)),\n", "  convLet(42), convArg(42), convLam()(42), convBind(42), convBind(7))")
}

/// Build the C++20 main driver exercising all Convert impls and return-only call sites.
// local
fn xar_t15_test_conv_cpp_tail() -> String {
    concat("#include <iostream>\n", "int main() {\n", "  std::cout << conv_str(42) << \"|\" << conv_str(7) << \"|\" << conv_f64(42) << \"|\" << conv_f64(7)\n", "            << \"|\" << (conv_bool(42) ? 1 : 0) << \"|\" << (conv_bool(7) ? 1 : 0)\n", "            << \"|\" << conv_let(42) << \"|\" << conv_arg(42) << \"|\" << conv_lam()(42)\n", "            << \"|\" << conv_bind(42) << \"|\" << conv_bind(7) << \"\\n\";\n", "  return 0;\n", "}\n")
}

/// Self-test: two-result Convert (i64 -> str, f64, bool) across all 10 targets with live execution.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_conv_run(td: Val) -> bool {
    let src = xar_t15_test_conv_src();
    let want = "42|other|42.5|1.5|1|0|42|42|42|42|no";
    let py = xar_t15_test_render(src, "py");
    let js = xar_t15_test_render(src, "js");
    let ts = xar_t15_test_render(src, "ts");
    let rs = xar_t15_test_render(src, "rust");
    let go = xar_t15_test_render(src, "go");
    let erl = xar_t15_test_render(src, "erl");
    let cpp = xar_t15_test_render(src, "cpp");
    let py_drv = "print('|'.join([conv_str(42), conv_str(7), str(conv_f64(42)), str(conv_f64(7)), str(1 if conv_bool(42) else 0), str(1 if conv_bool(7) else 0), conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7)]))";
    let js_drv = "console.log([convStr(42n), convStr(7n), String(convF64(42n)), String(convF64(7n)), convBool(42n)?'1':'0', convBool(7n)?'1':'0', convLet(42n), convArg(42n), convLam()(42n), convBind(42n), convBind(7n)].join('|'));";
    let erl_expr = "{alien_mod:conv_str(42), alien_mod:conv_str(7), alien_mod:conv_f64(42), alien_mod:conv_f64(7), alien_mod:conv_bool(42), alien_mod:conv_bool(7), alien_mod:conv_let(42), alien_mod:conv_arg(42), (alien_mod:conv_lam())(42), alien_mod:conv_bind(42), alien_mod:conv_bind(7)}";
    let ok_py = xar_st_run_py(td, "t15-conv-py", py, py_drv, want);
    let ok_js = xar_st_run_js(td, "t15-conv-js", js, js_drv, want);
    let ok_ts = xar_st_run_ts(td, "t15_conv_ts", ts, js_drv, want);
    let ok_rs = xar_t15_test_run_rust(td, "t15_conv_rs", "", rs, xar_t15_test_conv_rs_tail(), want);
    let ok_go = xar_t15_test_run_go(td, "t15conv", go, xar_t15_test_conv_go_body(), want);
    let ok_erl = xar_st_run_erl(
        td,
        "t15-conv-erl",
        erl,
        erl_expr,
        "{\"42\",\"other\",42.5,1.5,true,false,\"42\",\"42\",\"42\",\"42\",\"no\"}"
    );
    let ok_cpp = xar_st_run_cpp_one(td, "t15_conv_cpp", cpp, xar_t15_test_conv_cpp_tail(), want);
    let txt = xar_t15_test_conv_text_ok(py, js, ts, rs, go, erl, cpp);
    let sk = xar_t15_test_check_sk(td, "t15_conv", src, vec!["protocol Convert", "associatedtype", "Convert_i64_str"], vec!["interface Convert", "ConvertI64Str"]);
    let cmp = xar_t15_test_check_compact(src, vec![
        "(trait (Convert a b)",
        "(impl (Convert i64 str)",
        "(impl (Convert i64 f64)",
        "(impl (Convert i64 bool)",
        "(def- convert"
    ], vec![
        "(trait (convert a b)",
        "(impl (convert i64 str)",
        "(impl (convert i64 f64)",
        "(impl (convert i64 bool)"
    ]);
    let (ok_tsc, tsc_err) = xar_t15_test_check_tsc(td, "t15_conv", ts);
    let ok = if al_truthy(&(ok_py)) {
        if al_truthy(&(ok_js)) {
            if al_truthy(&(ok_ts)) {
                if al_truthy(&(ok_tsc)) {
                    if al_truthy(&(ok_rs)) {
                        if al_truthy(&(ok_go)) {
                            if al_truthy(&(ok_erl)) {
                                if al_truthy(&(ok_cpp)) {
                                    (if al_truthy(&(txt)) { (if al_truthy(&(al_at(sk, 0))) { cmp } else { None }) } else { None })
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    xar_st_report(
        "t15-two-result-convert",
        ok,
        if al_truthy(&(ok)) {
            "two-result Convert (i64->str/f64/bool, return/let/arg/lambda/bind) across all 10 targets + live py/js/ts/rust/go/erl/cpp ok"
        } else {
            concat(xar_st_m_flags(
                "py"(ok_py),
                "js"(ok_js),
                "ts"(ok_ts),
                "rs"(ok_rs),
                "go"(ok_go),
                "erl"(ok_erl),
                "cpp"(ok_cpp),
                "txt"(txt),
                "cmp"(cmp)
            ), " tsc=", xar_okstr(ok_tsc, tsc_err), al_at(sk, 1))
        }
    )
}

/// Associated-type Seq/Elem fixture with two concrete impls, :where projection, and equality constraint.
// local
fn xar_t15_test_seq_src() -> String {
    concat("(trait (Seq c)\n", "  (:type Elem)\n", "  (seq-head ((xs c) (d Elem)) -> Elem)\n", "  (seq-len ((xs c)) -> i64))\n", "(impl (Seq str)\n", "  (:type Elem i64)\n", "  (def seq-head ((xs str) (d i64)) -> i64 (if (equal xs \"\") d (int (len xs))))\n", "  (def seq-len ((xs str)) -> i64 (int (len xs))))\n", "(impl (Seq i64)\n", "  (:type Elem str)\n", "  (def seq-head ((xs i64) (d str)) -> str (if (= xs 0) d (str \"nz\")))\n", "  (def seq-len ((xs i64)) -> i64 xs))\n", "(def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c)\n", "  (seq-head xs d))\n", "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64\n", "  (+ (seq-head xs 0) (seq-len xs)))\n", "(def use-str-head () -> i64 (seq-head \"abc\" 9))\n", "(def use-empty-head () -> i64 (seq-head \"\" 9))\n", "(def use-i64-head () -> str (seq-head 5 (str \"z\")))\n", "(def use-first-or () -> i64 (first-or \"abcd\" 0))\n", "(def use-sum-seq () -> i64 (sum-seq \"abc\"))\n")
}

/// Check associated-type Seq/Elem rendering idioms and marker erasure across the 7 core code targets.
// local
fn xar_t15_test_seq_text_ok(py: String, js: String, ts: String, rs: String, go: String, erl: String, cpp: String) -> bool {
    if al_truthy(&(xar_t15_test_no_markers_p(py))) {
        if al_truthy(&(xar_t15_test_no_markers_p(js))) {
            if al_truthy(&(xar_t15_test_no_markers_p(ts))) {
                if al_truthy(&(xar_t15_test_no_markers_p(rs))) {
                    if al_truthy(&(xar_t15_test_no_markers_p(go))) {
                        if al_truthy(&(xar_t15_test_no_markers_p(erl))) {
                            if al_truthy(&(xar_t15_test_no_markers_p(cpp))) {
                                if al_truthy(&(xar_has_all(py, "Seq", "Elem", "Seq_str", "Seq_i64"))) {
                                    if al_truthy(&(xar_has_all(js, "Seq_str", "Seq_i64"))) {
                                        if al_truthy(&(xar_has_all(ts, "interface Seq", "Seq_str", "Seq_i64"))) {
                                            if al_truthy(&(xar_has_all(
                                                    rs,
                                                    "pub trait Seq",
                                                    "type Elem;",
                                                    "type Elem = i64;",
                                                    "type Elem = String;",
                                                    "<C as Seq>::Elem"
                                                ))) {
                                                if al_truthy(&(xar_has_all(go, "type Seq[", "interface"))) {
                                                    if al_truthy(&(xar_has_all(erl, "seq_head_str", "seq_head_i64", "Elem"))) {
                                                        xar_has_all(cpp, "struct Seq", "using Elem = int64_t;", "using Elem = std::string;")
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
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

/// Self-test: associated types Seq/Elem and :where constraints across all 10 targets with live execution.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_seq_run(td: Val) -> bool {
    let src = xar_t15_test_seq_src();
    let want = "3|9|nz|4|6";
    let py = xar_t15_test_render(src, "py");
    let js = xar_t15_test_render(src, "js");
    let ts = xar_t15_test_render(src, "ts");
    let rs = xar_t15_test_render(src, "rust");
    let go = xar_t15_test_render(src, "go");
    let erl = xar_t15_test_render(src, "erl");
    let cpp = xar_t15_test_render(src, "cpp");
    let py_drv = "print('|'.join([str(use_str_head()), str(use_empty_head()), use_i64_head(), str(use_first_or()), str(use_sum_seq())]))";
    let js_drv = "console.log([String(useStrHead()), String(useEmptyHead()), useI64Head(), String(useFirstOr()), String(useSumSeq())].join('|'));";
    let rs_tail = "fn main() { println!(\"{}|{}|{}|{}|{}\", use_str_head(), use_empty_head(), use_i64_head(), use_first_or(), use_sum_seq()); }";
    let go_body = "fmt.Printf(\"%d|%d|%s|%d|%d\\n\", useStrHead(), useEmptyHead(), useI64Head(), useFirstOr(), useSumSeq())";
    let cpp_tail = "#include <iostream>\nint main() { std::cout << use_str_head() << \"|\" << use_empty_head() << \"|\" << use_i64_head() << \"|\" << use_first_or() << \"|\" << use_sum_seq() << \"\\n\"; return 0; }";
    let erl_expr = "{alien_mod:use_str_head(), alien_mod:use_empty_head(), alien_mod:use_i64_head(), alien_mod:use_first_or(), alien_mod:use_sum_seq()}";
    let ok_py = xar_st_run_py(td, "t15-seq-py", py, py_drv, want);
    let ok_js = xar_st_run_js(td, "t15-seq-js", js, js_drv, want);
    let ok_ts = xar_st_run_ts(td, "t15_seq_ts", ts, js_drv, want);
    let ok_rs = xar_t15_test_run_rust(td, "t15_seq_rs", "", rs, rs_tail, want);
    let ok_go = xar_t15_test_run_go(td, "t15seq", go, go_body, want);
    let ok_erl = xar_st_run_erl(td, "t15-seq-erl", erl, erl_expr, "{3,9,\"nz\",4,6}");
    let ok_cpp = xar_st_run_cpp_one(td, "t15_seq_cpp", cpp, cpp_tail, want);
    let txt = xar_t15_test_seq_text_ok(py, js, ts, rs, go, erl, cpp);
    let sk = xar_t15_test_check_sk(td, "t15_seq", src, vec!["protocol Seq", "associatedtype Elem", "Seq_str"], vec!["interface Seq", "SeqStr"]);
    let cmp = xar_t15_test_check_compact(src, vec![
        "(trait (Seq c)",
        "(:type Elem)",
        "(:type Elem i64)",
        "(:type Elem str)",
        ":where (Seq c)",
        "(= (Elem c) i64)",
        "(Elem c)"
    ], vec![
        "(trait (seq c)",
        "(:type elem)",
        "(:type elem i64)",
        "(:type elem str)",
        ":where (seq c)",
        "(= (elem c) i64)"
    ]);
    let (ok_tsc, tsc_err) = xar_t15_test_check_tsc(td, "t15_seq", ts);
    let ok = if al_truthy(&(ok_py)) {
        if al_truthy(&(ok_js)) {
            if al_truthy(&(ok_ts)) {
                if al_truthy(&(ok_tsc)) {
                    if al_truthy(&(ok_rs)) {
                        if al_truthy(&(ok_go)) {
                            if al_truthy(&(ok_erl)) {
                                if al_truthy(&(ok_cpp)) {
                                    (if al_truthy(&(txt)) { (if al_truthy(&(al_at(sk, 0))) { cmp } else { None }) } else { None })
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    xar_st_report(
        "t15-assoc-seq-where",
        ok,
        if al_truthy(&(ok)) {
            "associated Seq/Elem + :where + equality constraint across all 10 targets + live py/js/ts/rust/go/erl/cpp ok"
        } else {
            concat(xar_st_m_flags(
                "py"(ok_py),
                "js"(ok_js),
                "ts"(ok_ts),
                "rs"(ok_rs),
                "go"(ok_go),
                "erl"(ok_erl),
                "cpp"(ok_cpp),
                "txt"(txt),
                "cmp"(cmp)
            ), " tsc=", xar_okstr(ok_tsc, tsc_err), al_at(sk, 1))
        }
    )
}

/// Parameterized multi-parameter impl and constructor expected-type fixture kept separate for attribution.
// local
fn xar_t15_test_param_src() -> String {
    concat("(trait (Show a)\n", "  (shw ((v a)) -> str))\n", "(impl (Show i64)\n", "  (def shw ((v i64)) -> str (if (= v 1) (str \"1\") (str \"n\"))))\n", "(impl (Show str)\n", "  (def shw ((v str)) -> str v))\n", "(trait (Convert a b)\n", "  (convert ((x a)) -> b))\n", "(impl (Convert i64 str)\n", "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n", "(impl (Convert i64 bool)\n", "  (def- convert ((x i64)) -> bool (= x 42)))\n", "(impl ((a Show) (b Show)) (Convert (pair a b) str)\n", "  (def convert ((x (pair a b))) -> str (cat (shw (car x)) (cat \",\" (shw (cdr x))))))\n", "(def (to-str a :where (Convert a str)) ((x a)) -> str (convert x))\n", "(def (to-bool a :where (Convert a bool)) ((x a)) -> bool (convert x))\n", "(def (to-pair a b :where (Convert a b)) ((x a)) -> (pair a b) (cons x (convert x)))\n", "(def conv-ctor () -> (pair i64 bool) (cons 1 (convert 42)))\n", "(def use-pair-bool () -> (pair i64 bool) (to-pair 42))\n", "(def use-to-str () -> str (to-str 42))\n", "(def use-to-bool () -> bool (to-bool 42))\n")
}

/// Self-test: parameterized (Convert (pair a b) str), :where generic, and cons expected-type across 10 targets.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_param_run(td: Val) -> bool {
    let src = xar_t15_test_param_src();
    let py = xar_t15_test_render(src, "py");
    let js = xar_t15_test_render(src, "js");
    let ts = xar_t15_test_render(src, "ts");
    let rs = xar_t15_test_render(src, "rust");
    let go = xar_t15_test_render(src, "go");
    let erl = xar_t15_test_render(src, "erl");
    let cpp = xar_t15_test_render(src, "cpp");
    let no_m = if al_truthy(&(xar_t15_test_no_markers_p(py))) {
        if al_truthy(&(xar_t15_test_no_markers_p(js))) {
            if al_truthy(&(xar_t15_test_no_markers_p(ts))) {
                if al_truthy(&(xar_t15_test_no_markers_p(rs))) {
                    if al_truthy(&(xar_t15_test_no_markers_p(go))) {
                        if al_truthy(&(xar_t15_test_no_markers_p(erl))) {
                            xar_t15_test_no_markers_p(cpp)
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let ok_py = xar_st_run_py(td, "t15-param-py", py, "print(use_to_str())", "42");
    let ok_js = xar_st_run_js(td, "t15-param-js", js, "console.log(useToStr());", "42");
    let ok_ts = xar_st_run_ts(td, "t15_param_ts", ts, "console.log(useToStr());", "42");
    let ok_erl_live = xar_st_run_erl(
        td,
        "t15-param-erl",
        erl,
        "{alien_mod:use_to_str(),alien_mod:use_to_bool(),alien_mod:use_pair_bool()}",
        "{\"42\",true,[42|true]}"
    );
    let ok_rs = xar_t15_test_run_rust(td, "t15_param_rs", "", rs, "fn main() { println!(\"{}|{}\", use_to_str(), <(i64, String) as Convert<String>>::convert((1, String::from(\"b\")))); }\n", "42|1,b");
    let sk = xar_t15_test_check_sk(td, "t15_param", src, vec!["protocol Convert", "Convert_i64_str"], vec!["interface Convert", "ConvertI64Str"]);
    let cmp = xar_t15_test_check_compact(src, vec![
        "(impl ((a Show) (b Show)) (Convert (pair a b) str)",
        ":where (Convert a str)",
        "(cons 1 (convert 42))"
    ], vec!["(impl ((a show) (b show)) (convert (pair a b) str)", ":where (convert a str)"]);
    xar_st_m_with_val(
        td,
        (go_ok(go_err, "t15_param.go", go, "go"))(
            erl_ok(erl_err, "alien_mod.erl", erl, "erl"),
            cpp_ok(cpp_err, "t15_param.cpp", cpp, "cpp")
        ),
        {
            let ok = if al_truthy(&(no_m)) {
                if al_truthy(&(ok_py)) {
                    if al_truthy(&(ok_js)) {
                        if al_truthy(&(ok_ts)) {
                            if al_truthy(&(ok_rs)) {
                                if al_truthy(&(ok_erl_live)) {
                                    if al_truthy(&(go_ok)) {
                                        if al_truthy(&(erl_ok)) {
                                            if al_truthy(&(cpp_ok)) {
                                                (if al_truthy(&(al_at(sk, 0))) { cmp } else { None })
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            };
            xar_st_report(
                "t15-param-impl-ctor",
                ok,
                if al_truthy(&(ok)) {
                    "parameterized Convert (pair a b) str, :where generic, and cons want across all 10 targets + live py/js/ts/rust/erl ok"
                } else {
                    concat(xar_st_m_flags(
                        "nom"(no_m),
                        "py"(ok_py),
                        "js"(ok_js),
                        "ts"(ok_ts),
                        "rs"(ok_rs),
                        "erl-live"(ok_erl_live),
                        "cmp"(cmp)
                    ), " ", xar_st_m_okstrs("go"(go_ok, go_err), "erl"(erl_ok, erl_err), "cpp"(cpp_ok, cpp_err)), al_at(sk, 1))
                }
            )
        }
    )
}

/// Full typed structural record fixture exercising unsorted keys, optional absent, present nil, open numeric key, and !record.
// local
fn xar_t15_test_rec_src() -> String {
    concat("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n", "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n", "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n", "(def read-host ((c Cfg)) -> str (get c ':host))\n", "(def read-opt-timeout ((c Cfg)) -> (? i64) (get c ':timeout))\n", "(def read-opt-note ((c Cfg)) -> (? str) (get c ':note))\n", "(def read-timeout-or ((c Cfg)) -> i64 (get-or c ':timeout 5000))\n", "(def read-tls-or ((c Cfg)) -> (? bool) (get-or c ':tls t))\n", "(def read-note-or ((c Cfg)) -> (? str) (get-or c ':note \"fb\"))\n", "(def open-host ((m (record (:host str) &open))) -> str (get m ':host))\n", "(def (row-host r) ((m (record (:host str) &open r))) -> str (get m ':host))\n", "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n", "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n", "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n", "(def uniq-host ((c (!record (:host str) (:port i64)))) -> str (get c ':host))\n", "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n")
}

/// Go and C++20 live-executable record fixture using universal map returns compatible with heterogeneous AlMap/map[any]any.
// local
fn xar_t15_test_rec_native_src() -> String {
    concat("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n", "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n", "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n", "(def read-host ((c Cfg)) -> any (get c ':host))\n", "(def opt-timeout-nil-p ((c Cfg)) -> i64 (if (null (get c ':timeout)) 1 0))\n", "(def opt-note-nil-p ((c Cfg)) -> i64 (if (null (get c ':note)) 1 0))\n", "(def read-timeout-or ((c Cfg)) -> any (get-or c ':timeout 5000))\n", "(def tls-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':tls t)) 1 0))\n", "(def note-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':note \"fb\")) 1 0))\n", "(def open-host ((m (record (:host str) &open))) -> any (get m ':host))\n", "(def (row-host r) ((m (record (:host str) &open r))) -> any (get m ':host))\n", "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n", "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n", "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n", "(def uniq-host ((c (!record (:host str) (:port i64)))) -> any (get c ':host))\n", "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n")
}

/// Rust live-executable record signature fixture checking closed, open, row-polymorphic, and !record types.
// local
fn xar_t15_test_rec_rs_src() -> String {
    concat("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n", "(def keep-cfg ((c Cfg)) -> Cfg c)\n", "(def keep-open ((m (record (:host str) &open))) -> (record (:host str) &open) m)\n", "(def (keep-row r) ((m (record (:host str) &open r))) -> (record (:host str) &open r) m)\n", "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n")
}

/// Check canonical record type spellings and annotations across the 7 core code targets.
// local
fn xar_t15_test_rec_text_ok(py: String, js: String, ts: String, rs: String, go: String, erl: String, cpp: String) -> bool {
    if al_truthy(&(xar_t15_test_no_markers_p(py))) {
        if al_truthy(&(xar_t15_test_no_markers_p(js))) {
            if al_truthy(&(xar_t15_test_no_markers_p(ts))) {
                if al_truthy(&(xar_t15_test_no_markers_p(rs))) {
                    if al_truthy(&(xar_t15_test_no_markers_p(go))) {
                        if al_truthy(&(xar_t15_test_no_markers_p(erl))) {
                            if al_truthy(&(xar_t15_test_no_markers_p(cpp))) {
                                if al_truthy(&(xar_has_all(
                                        py,
                                        "Annotated[dict[_AlSym, Any], \"record :host",
                                        ":timeout",
                                        "Annotated[dict[Any, Any], \"record :host",
                                        "open",
                                        "@unique"
                                    ))) {
                                    if al_truthy(&(xar_has_all(js, "Map<symbol, *>", "@unique"))) {
                                        if al_truthy(&(xar_has_all(
                                                ts,
                                                "AlRecord<{ \":host\": string; \":note\"?: string | null; \":port\": bigint; \":timeout\"?: bigint | null; \":tls\": boolean | null }>",
                                                "ReadonlyMap<unknown, unknown>",
                                                "/** @unique */"
                                            ))) {
                                            if al_truthy(&(xar_has_all(rs, "HashMap<Val, Val> /* record {:host: String", "/* record {:host: String} open */"))) {
                                                if al_truthy(&(xar_has_all(go, "map[any]any /* record {:host string", "/* record {:host string} open */"))) {
                                                    if al_truthy(&(xar_has_all(erl, "#{':host' := string()", "':timeout' => integer()", "_ => term()"))) {
                                                        xar_has_all(cpp, "AlMap /* record {:host: std::string", "/* record {:host: std::string} open */")
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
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

/// Build the Rust driver exercising closed, open (with numeric key), row-polymorphic, and unique records.
// local
fn xar_t15_test_rec_rs_tail() -> String {
    concat("fn main() {\n", "    let mut c = HashMap::new();\n", "    c.insert(Val::Sym(\":host\"), Val::Str(\"127.0.0.1\"));\n", "    c.insert(Val::Sym(\":port\"), Val::Int(8080));\n", "    c.insert(Val::Sym(\":tls\"), Val::Nil);\n", "    let mut o = HashMap::new();\n", "    o.insert(Val::Sym(\":host\"), Val::Str(\"srv\"));\n", "    o.insert(Val::Int(99), Val::Str(\"extra\"));\n", "    let mut u = HashMap::new();\n", "    u.insert(Val::Sym(\":host\"), Val::Str(\"u\"));\n", "    u.insert(Val::Sym(\":port\"), Val::Int(9000));\n", "    let c2 = keep_cfg(c);\n", "    let o2 = keep_open(o.clone());\n", "    let r2 = keep_row(o);\n", "    let u2 = keep_uniq(u);\n", "    println!(\"{}|{}|{}|{}\", c2.len(), o2.len(), r2.len(), u2.len());\n", "}\n")
}

/// Build the C++20 main driver verifying optional absent, present nil, get-or presence, open numeric key, and !record.
// local
fn xar_t15_test_rec_cpp_tail() -> String {
    concat("#include <iostream>\n", "int main() {\n", "  auto a = mk_absent();\n", "  auto b = mk_present();\n", "  auto o = mk_open();\n", "  auto u = keep_uniq(mk_uniq());\n", "  std::cout << static_cast<std::string>(read_host(a))\n", "            << \"|\" << opt_timeout_nil_p(a) << \"|\" << opt_note_nil_p(b)\n", "            << \"|\" << static_cast<int64_t>(read_timeout_or(a))\n", "            << \"|\" << static_cast<int64_t>(read_timeout_or(b))\n", "            << \"|\" << tls_or_nil_p(a) << \"|\" << note_or_nil_p(b)\n", "            << \"|\" << static_cast<std::string>(open_host(o))\n", "            << \"|\" << static_cast<std::string>(row_host(o))\n", "            << \"|\" << static_cast<std::string>(read_open_num(o))\n", "            << \"|\" << static_cast<std::string>(uniq_host(u)) << \"\\n\";\n", "  return 0;\n", "}\n")
}

/// Run the Python, JS, TS (Node + optional strict tsc), and Erlang live record checks.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_rec_dyn(td: Val, py: String, js: String, ts: String, erl: String) -> Val {
    let py_drv = concat("a = mk_absent(); b = mk_present(); o = mk_open(); u = keep_uniq(mk_uniq())\n", "print('|'.join([read_host(a), str(read_opt_timeout(a) is None), str(read_opt_note(b) is None), ", "str(read_timeout_or(a)), str(read_timeout_or(b)), str(read_tls_or(a) is None), str(read_note_or(b) is None), ", "open_host(o), row_host(o), str(read_open_num(o)), uniq_host(u)]))");
    let js_drv = concat("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n", "console.log([readHost(a), String(readOptTimeout(a) == null), String(readOptNote(b) === null), ", "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), ", "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));");
    let ts_drv = concat("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n", "console.log([readHost(a), String(readOptTimeout(a) === null), String(readOptNote(b) === null), ", "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), ", "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));");
    let erl_expr = concat("begin A = alien_mod:mk_absent(), B = alien_mod:mk_present(), O = alien_mod:mk_open(), U = alien_mod:keep_uniq(alien_mod:mk_uniq()), ", "{alien_mod:read_host(A), alien_mod:read_opt_timeout(A), alien_mod:read_opt_note(B), ", "alien_mod:read_timeout_or(A), alien_mod:read_timeout_or(B), alien_mod:read_tls_or(A), alien_mod:read_note_or(B), ", "alien_mod:open_host(O), alien_mod:row_host(O), alien_mod:read_open_num(O), alien_mod:uniq_host(U)} end");
    let ok_py = xar_st_run_py(
        td,
        "t15-rec-py",
        py,
        py_drv,
        "127.0.0.1|True|True|5000|250|True|True|srv|srv|extra|u"
    );
    let ok_js = xar_st_run_js(
        td,
        "t15-rec-js",
        js,
        js_drv,
        "127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u"
    );
    let ok_ts = xar_st_run_ts(
        td,
        "t15_rec_ts",
        ts,
        ts_drv,
        "127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u"
    );
    let ok_erl = xar_st_run_erl(
        td,
        "t15-rec-erl",
        erl,
        erl_expr,
        "{\"127.0.0.1\",nil,nil,5000,250,nil,nil,\"srv\",\"srv\",\"extra\",\"u\"}"
    );
    let (ok_tsc, tsc_err) = xar_t15_test_check_tsc(td, "t15_rec", ts);
    vec![
        if al_truthy(&(ok_py)) {
            if al_truthy(&(ok_js)) {
                (if al_truthy(&(ok_ts)) { (if al_truthy(&(ok_tsc)) { ok_erl } else { None }) } else { None })
            } else {
                None
            }
        } else {
            None
        },
        concat(xar_st_m_flags("py"(ok_py), "js"(ok_js), "ts"(ok_ts), "erl"(ok_erl)), " tsc=", xar_okstr(ok_tsc, tsc_err))
    ]
}

/// Self-test: structural records (optional absent, present nil, get-or presence, open numeric key, !record) across 10 targets.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_rec_run(td: Val) -> bool {
    let src = xar_t15_test_rec_src();
    let nsrc = xar_t15_test_rec_native_src();
    let rsrc = xar_t15_test_rec_rs_src();
    let py = xar_t15_test_render(src, "py");
    let js = xar_t15_test_render(src, "js");
    let ts = xar_t15_test_render(src, "ts");
    let rs = xar_t15_test_render(src, "rust");
    let go = xar_t15_test_render(src, "go");
    let erl = xar_t15_test_render(src, "erl");
    let cpp = xar_t15_test_render(src, "cpp");
    let go_nat = xar_t15_test_render(nsrc, "go");
    let cpp_nat = xar_t15_test_render(nsrc, "cpp");
    let rs_nat = xar_t15_test_render(rsrc, "rust");
    let rs_hdr = "use std::collections::HashMap;\n#[derive(Clone, Debug, PartialEq, Eq, Hash)]\npub enum Val { Sym(&'static str), Int(i64), Str(&'static str), Nil }\n";
    let go_body = concat("a := mkAbsent(); b := mkPresent(); o := mkOpen(); u := keepUniq(mkUniq())\n", "fmt.Printf(\"%v|%d|%d|%v|%v|%d|%d|%v|%v|%v|%v\\n\", ", "readHost(a), optTimeoutNilP(a), optNoteNilP(b), readTimeoutOr(a), readTimeoutOr(b), ", "tlsOrNilP(a), noteOrNilP(b), openHost(o), rowHost(o), readOpenNum(o), uniqHost(u))");
    let dyn_ = xar_t15_test_rec_dyn(td, py, js, ts, erl);
    let ok_go = xar_t15_test_run_go(td, "t15rec", go_nat, go_body, "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u");
    let ok_cpp = xar_st_run_cpp_one(
        td,
        "t15_rec_cpp",
        cpp_nat,
        xar_t15_test_rec_cpp_tail(),
        "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u"
    );
    let ok_rs = xar_t15_test_run_rust(td, "t15_rec_rs", rs_hdr, rs_nat, xar_t15_test_rec_rs_tail(), "3|2|2|2");
    let txt = xar_t15_test_rec_text_ok(py, js, ts, rs, go, erl, cpp);
    let sk = xar_t15_test_check_sk(td, "t15_rec", src, vec!["[AnyHashable: Any] /* record", "open", "inout"], vec!["Map<Any, Any?> /* record", "open"]);
    let cmp = xar_t15_test_check_compact(src, vec![
        "(record (:port i64) (:host str)",
        "(:timeout :opt i64)",
        "(:note :opt (? str))",
        "&open",
        "(!record (:host str) (:port i64))",
        "(get-or c ':timeout 5000)"
    ], vec![
        "(record",
        "(:port i64)",
        "(:host str)",
        "(:timeout :opt i64)",
        "&open",
        "(!record (:host str) (:port i64))"
    ]);
    let ok = if al_truthy(&(al_at(dyn_, 0))) {
        if al_truthy(&(ok_go)) {
            if al_truthy(&(ok_cpp)) {
                if al_truthy(&(ok_rs)) {
                    (if al_truthy(&(txt)) { (if al_truthy(&(al_at(sk, 0))) { cmp } else { None }) } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    xar_st_report(
        "t15-records",
        ok,
        if al_truthy(&(ok)) {
            "records (optional absent/present nil, get-or presence, open numeric key, &open r, !record) across all 10 targets + live py/js/ts/erl/go/cpp/rust ok"
        } else {
            concat(al_at(dyn_, 1), xar_st_m_flags("go"(ok_go), "cpp"(ok_cpp), "rs"(ok_rs), "txt"(txt), "cmp"(cmp)), al_at(sk, 1))
        }
    )
}

/// Assert that rendering `src` fails closed with an error containing `needle` for every language in `langs`.
// local
// !caps: !try
fn xar_t15_test_diag_raises_all(src: String, langs: Val, needle: String) -> bool {
    if langs.is_none() {
        true
    } else {
        let (ok, msg) = xar_t15_test_try_render(src, head(langs));
        if ((!al_truthy(&(ok))) && al_truthy(&(xar_str_contains_p(msg, needle)))) {
            xar_t15_test_diag_raises_all(src, tail(langs), needle)
        } else {
            None
        }
    }
}

/// Self-test: fail-closed erasure collision, return-only ambiguity, and duplicate record key diagnostics.
// local
// !caps: (!io !try)
fn xar_t15_test_diag_run() -> bool {
    let col_lbl_src = concat("(struct foo-bar (x i64))\n", "(struct foo_bar (x i64))\n", "(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert foo-bar str) (def convert ((x foo-bar)) -> str (str \"a\")))\n", "(impl (Convert foo_bar str) (def convert ((x foo_bar)) -> str (str \"b\")))\n");
    let col_nat_src = concat("(type AliasI64 i64)\n", "(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"a\")))\n", "(impl (Convert AliasI64 str) (def convert ((x AliasI64)) -> str (str \"b\")))\n");
    let ambig_src = concat("(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"42\")))\n", "(impl (Convert i64 f64) (def convert ((x i64)) -> f64 42.5))\n", "(def ambig () (convert 42))\n");
    let dup_rec_src = "(def bad-rec ((r (record (:host str) (:host i64)))) -> i64 0)\n";
    let all9 = vec!["py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin"];
    let ok_col_lbl = xar_t15_test_diag_raises_all(col_lbl_src, vec!["py", "js", "ts", "go", "erl", "swift", "kotlin"], "collide after erasure in ");
    let ok_col_nat = xar_t15_test_diag_raises_all(col_nat_src, vec!["rust", "cpp"], "collide after erasure in ");
    let ok_ambig = xar_t15_test_diag_raises_all(ambig_src, all9, "needs an explicit witness in ");
    let ok_ambig_cmp = {
        let (ok, _o) = xar_t15_test_try_render(ambig_src, "compact");
        ok
    };
    let ok_dup = xar_t15_test_diag_raises_all(dup_rec_src, all9, "duplicate record key");
    let row_src = "(def (f r) ((x r) (c (record (:host str) &open r))) -> str (get c ':host))";
    let ok_row = xar_t15_test_diag_raises_all(row_src, all9, "also occurs as a value type");
    let helpers = concat("(trait (Dual a b) (m-fast ((x a)) -> b) (m_fast ((x a)) -> b))\n", "(impl (Dual i64 str) (def m-fast ((x i64)) -> str \"dash\") (def m_fast ((x i64)) -> str \"under\"))\n");
    let ok_helpers = xar_t15_test_diag_raises_all(helpers, vec!["py"], "collide after erasure in ");
    let alias_src = concat("(type ResultText str)\n(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 ResultText) (def convert ((x i64)) -> ResultText \"ok\"))\n", "(def use-alias () -> ResultText (convert 1))\n");
    let ok_alias = {
        let (pass, _out) = xar_t15_test_try_render(alias_src, "ts");
        pass
    };
    let ok = if al_truthy(&(ok_col_lbl)) {
        if al_truthy(&(ok_col_nat)) {
            if al_truthy(&(ok_ambig)) {
                if al_truthy(&(ok_ambig_cmp)) {
                    if al_truthy(&(ok_dup)) {
                        if al_truthy(&(ok_row)) {
                            (if al_truthy(&(ok_helpers)) { ok_alias } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    xar_st_report(
        "t15-diagnostics",
        ok,
        if al_truthy(&(ok)) {
            "erasure collision (label + native alias), return-only ambiguity (9 targets, compact kept), and duplicate record key fail closed"
        } else {
            concat("diag:", xar_st_m_flags(
                "col-lbl"(ok_col_lbl),
                "col-nat"(ok_col_nat),
                "ambig"(ok_ambig),
                "ambig-cmp"(ok_ambig_cmp),
                "dup"(ok_dup)
            ))
        }
    )
}

/// Render both record-call fixtures on every target so row and refinement metadata reach their type printers.
// local
// !caps: !io
fn xar_t15_test_record_calls() -> bool {
    let port_src = concat("(type Port (i64 port (>= port 1)))\n", "(def f ((c (record (:port Port)))) -> i64 1)\n", "(def use-port () -> i64 (f (map ':port 80)))\n", "(def make-cfg () -> (record (:port Port)) (map ':port 80))\n");
    let row_src = concat("(def (with-host r) ((cfg (record (:host str) &open r)) (h str))\n", "  -> (record (:host str) &open r) (put cfg ':host h))\n", "(def use-host () (get (with-host (map ':host \"a\" ':port 1) \"b\") ':port))\n");
    let langs = vec!["py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin", "compact-ast"];
    let check = (|src| {
        xar_all_p(
            langs,
            (|lang| {
                xar_t15_test_no_markers_p(xar_t15_test_render(src, lang))
            })
        )
    });
    if al_truthy(&(xar_st_report(
            "t15-record-refinement-call",
            check(port_src),
            "refinement binder shares its alias name"
        ))) {
        xar_st_report(
            "t15-record-row-call",
            check(row_src),
            "row-polymorphic record call across all 10 targets"
        )
    } else {
        None
    }
}

/// Check that C++ aliases and flattened witness names get an explicit collision diagnostic.
// local
// !caps: (!io !try)
fn xar_t15_test_cpp_collisions() -> bool {
    let alias_src = concat("(trait (Conv a b) (conv ((p a)) -> b))\n", "(impl (Conv i64 int) (def conv ((p i64)) -> int 1))\n", "(impl (Conv i64 i64) (def conv ((p i64)) -> i64 2))\n");
    let label_src = concat("(struct x (v i64)) (struct x_y (v i64)) (struct y_z (v i64)) (struct z (v i64))\n", "(trait (C a b) (cc ((p a) (q b)) -> i64))\n", "(impl (C x y_z) (def cc ((p x) (q y_z)) -> i64 1))\n", "(impl (C x_y z) (def cc ((p x_y) (q z)) -> i64 2))\n", "(def main () (list (cc (x 1) (y_z 2)) (cc (x_y 1) (z 2))))\n");
    let needle = "collide after erasure in cpp";
    let alias_ok = xar_t15_test_diag_raises_all(alias_src, vec!["cpp"], needle);
    let label_ok = xar_t15_test_diag_raises_all(label_src, vec!["cpp"], needle);
    xar_st_report(
        "t15-cpp-collisions",
        (if al_truthy(&(alias_ok)) { label_ok } else { None }),
        xar_st_m_flags("int-alias"(alias_ok), "witness-label"(label_ok))
    )
}

/// Compile and execute a C++ constraint using a module-qualified associated type and method.
// local
// !caps: (!io !fs !exec)
fn xar_t15_test_cpp_qualified_projection(td: Val) -> bool {
    let src = concat("(module sq (export Seq hd Elem)\n", "  (trait (Seq c) (:type Elem) (hd ((xs c)) -> Elem))\n", "  (impl (Seq i64) (:type Elem i64) (def hd ((xs i64)) -> i64 3)))\n", "(import sq)\n", "(def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/hd xs))\n", "(import sq :as s)\n", "(def (from-alias c :where (s/Seq c) (= (s/Elem c) i64)) ((xs c)) -> i64 (s/hd xs))\n");
    let code = xar_t15_test_render(src, "cpp");
    let text_ok = xar_has_all(code, "std::same_as<typename sq::Seq<C>::Elem, int64_t>", "return sq::Seq<C>::hd(xs);");
    let run_ok = xar_st_run_cpp_one(
        td,
        "t15_cpp_qualified_projection",
        code,
        "#include <iostream>\nint main() { std::cout << g(int64_t{1}) << '|' << from_alias(int64_t{2}) << '\\n'; }",
        "3|3"
    );
    xar_st_report(
        "t15-cpp-qualified-projection",
        (if al_truthy(&(text_ok)) { run_ok } else { None }),
        xar_st_m_flags("text"(text_ok), "cpp"(run_ok))
    )
}

/// Run Wave-T15 renderer self-tests, including the merge-review regressions.
// !caps: (!io !fs !exec !try)
pub fn xar_t15_test_run(td: Val) -> bool {
    let ok1 = xar_t15_test_conv_run(td);
    let ok2 = xar_t15_test_seq_run(td);
    let ok3 = xar_t15_test_param_run(td);
    let ok4 = xar_t15_test_rec_run(td);
    let ok5 = xar_t15_test_diag_run();
    let ok6 = xar_t15_test_record_calls();
    let ok7 = xar_t15_test_cpp_collisions();
    let ok8 = xar_t15_test_cpp_qualified_projection(td);
    if al_truthy(&(ok1)) {
        if al_truthy(&(ok2)) {
            if al_truthy(&(ok3)) {
                if al_truthy(&(ok4)) {
                    if al_truthy(&(ok5)) {
                        (if al_truthy(&(ok6)) { (if al_truthy(&(ok7)) { ok8 } else { None }) } else { None })
                    } else {
                        None
                    }
                } else {
                    None
                }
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

