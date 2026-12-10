% [Alien pure view (erlang) | 36 fns, 0 structs | 18 effectful]
% effects: sys-exec=7
-module(alien_mod).
-export([xar_t15_test_run/1]).

%% Render Alien source to one target, returning the rendered text or empty string on parse error.
% local
% -spec xar_t15_test_render(string(), string()) -> string().
xar_t15_test_render(Src, Lang) ->
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> "";
        false ->
            Forms = al_cdr(Pres),
            case (Lang =:= "compact-src") of
                true -> xar_st_m_rcmp_src(Src, Forms, #{});
                false -> case (Lang =:= "compact-ast") of
                    true -> xar_st_m_rcmp(Forms, "", #{});
                    false -> xar_st_m_rs(Src, Forms, Lang, nil)
                end
            end
    end.

%% Render Alien source inside `xa-try` so diagnostic tests can assert fail-closed error messages.
% local
% !caps: !try
% -spec xar_t15_test_try_render(string(), string()) -> any().
xar_t15_test_try_render(Src, Lang) ->
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> {values, nil, al_cdr(Pres)};
        false ->
            Forms = al_cdr(Pres),
            Tr = al_try(fun() -> case (Lang =:= "compact") of
        true -> xar_st_m_rcmp_src(Src, Forms, #{});
        false -> xar_st_m_rs(Src, Forms, Lang, nil)
    end end),
            case ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso (al_at(Tr, 0) =:= ok)) of
                true -> {values, true, al_str(al_at(Tr, 1))};
                false ->
                    {values, nil, al_str(case (is_tuple(Tr) andalso element(1, Tr) =:= al_vec) of
    true -> al_at(Tr, 1);
    false -> Tr
end)}
            end
    end.

%% Check that every needle substring appears in `hay`.
% local
% -spec xar_t15_test_has_list(string(), any()) -> boolean().
xar_t15_test_has_list(Hay, Needles) ->
    case (Needles =:= nil orelse Needles =:= []) of
        true -> true;
        false -> case al_truthy(xar_str_contains_p(Hay, al_car(Needles))) of
            true -> xar_t15_test_has_list(Hay, al_cdr(Needles));
            false -> nil
        end
    end.

%% Confirm that internal Wave-T15 resolution markers never leak into target code.
% local
% -spec xar_t15_test_no_markers_p(string()) -> boolean().
xar_t15_test_no_markers_p(Out) ->
    case (al_len(Out) > 0) of
        true ->
            xar_st_m_has_none(Out, "__xar_t15_call", "__xar_t15_generic");
        false -> nil
    end.

%% Type-check rendered TypeScript with `tsc --noEmit --strict` when installed, else emit `[SKIP]`.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_check_tsc(any(), string(), string()) -> any().
xar_t15_test_check_tsc(Td, Stem, Ts) ->
    Tsc = xar_which_cached("tsc", Td),
    case (Tsc =:= "") of
        true ->
            xar_skip("tsc", (Stem ++ " tsc --noEmit --strict"), (Td ++ "/x")),
            {values, true, "SKIPPED"};
        false ->
            Tp = xar_path_join(Td, (Stem ++ "_strict.ts")),
            _W = write_file(Tp, Ts),
            R = sys_exec([Tsc, "--noEmit", "--strict", "--target", "ES2022", "--module", "ES2022", Tp], ""),
            Err = xar_trim((al_nth(1, R) ++ " " ++ al_nth(2, R))),
            xar_safe_unlink(Tp),
            case (al_car(R) =:= 0) of
                true -> {values, true, ""};
                false ->
                    print(("  " ++ Stem ++ " tsc: " ++ Err)),
                    {values, nil, Err}
            end
    end.

%% Compile and execute a rendered Rust file with an optional prelude and `main` tail under `rustc`.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_run_rust(any(), string(), string(), string(), string(), string()) -> boolean().
xar_t15_test_run_rust(Td, Stem, Hdr, Rs, Tail, Want) ->
    Rc = xar_which_cached("rustc", Td),
    case (Rc =:= "") of
        true ->
            xar_skip("rustc", (Stem ++ " rust run"), (Td ++ "/x")),
            true;
        false ->
            Src = xar_path_join(Td, (Stem ++ ".rs")),
            Exe = xar_path_join(Td, (Stem ++ "_bin")),
            Full = (case (al_len(Hdr) > 0) of
    true -> (Hdr ++ "\n");
    false -> ""
end ++ Rs ++ "\n" ++ Tail ++ "\n"),
            _W = write_file(Src, Full),
            Cr = sys_exec([Rc, "--edition=2021", "-o", Exe, Src], ""),
            xar_safe_unlink(Src),
            case (not (al_car(Cr) =:= 0)) of
                true ->
                    print(("  " ++ Stem ++ " rustc: " ++ xar_trim(al_nth(2, Cr)))),
                    nil;
                false ->
                    Rr = sys_exec([Exe], ""),
                    xar_safe_unlink(Exe),
                    ((al_car(Rr) =:= 0) andalso (xar_trim(al_car(al_cdr(Rr))) =:= Want))
            end
    end.

%% Build, vet, and execute a rendered Go view alongside a separate `main` driver file in an offline module.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_run_go(any(), string(), string(), string(), string()) -> boolean().
xar_t15_test_run_go(Td, Tag, GoSrc, DriverBody, Want) ->
    Gob = xar_which_cached("go", (Td ++ "/x")),
    case (Gob =:= "") of
        true ->
            xar_skip("go", (Tag ++ " go build+run"), (Td ++ "/x")),
            true;
        false ->
            Dir = xar_path_join(Td, (Tag ++ "_go")),
            _Mk = sys_mkdir(Dir),
            PkgLine = "package alien\n",
            Pos = string_find(GoSrc, PkgLine, 0),
            View = case (Pos >= 0) of
                true -> (al_sub(GoSrc, 0, Pos) ++ "package main\n" ++ al_sub(GoSrc, al_wrap((Pos + al_len(PkgLine))), al_len(GoSrc)));
                false -> GoSrc
            end,
            Drv = ("package main\nimport \"fmt\"\nfunc main() {\n" ++ DriverBody ++ "\n}\n"),
            _M = write_file(xar_path_join(Dir, "go.mod"), ("module " ++ Tag ++ "\n\ngo 1.21\n")),
            _V = write_file(xar_path_join(Dir, "view.go"), View),
            _D = write_file(xar_path_join(Dir, "driver_main.go"), Drv),
            Sh = "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" vet ./... && \"$1\" build -o run_bin ./... && ./run_bin",
            R = sys_exec(["/bin/sh", "-c", Sh, "_", Gob, Dir], ""),
            sys_exec(["/bin/rm", "-rf", "--", Dir], ""),
            case ((al_car(R) =:= 0) andalso (xar_trim(al_car(al_cdr(R))) =:= Want)) of
                true -> true;
                false ->
                    print(("  " ++ Tag ++ " go run: rc=" ++ al_str(al_car(R)) ++ " out=" ++ xar_trim(al_car(al_cdr(R))) ++ " err=" ++ xar_trim(al_nth(2, R)))),
                    nil
            end
    end.

%% Run optional `swiftc -parse` syntax validation, emitting `[SKIP]` when `swiftc` is absent.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_swift_tool(any(), string(), string()) -> boolean().
xar_t15_test_swift_tool(Td, Stem, Code) ->
    Swb = xar_which_cached("swiftc", Td),
    case (Swb =:= "") of
        true ->
            xar_skip("swiftc", (Stem ++ " swift syntax check"), (Td ++ "/x")),
            true;
        false ->
            P = xar_path_join(Td, (Stem ++ ".swift")),
            _W = write_file(P, Code),
            R = sys_exec([Swb, "-parse", P], ""),
            xar_safe_unlink(P),
            (al_car(R) =:= 0)
    end.

%% Run optional `kotlinc` syntax validation, emitting `[SKIP]` when `kotlinc` is absent.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_kotlin_tool(any(), string(), string()) -> boolean().
xar_t15_test_kotlin_tool(Td, Stem, Code) ->
    Ktb = xar_which_cached("kotlinc", Td),
    case (Ktb =:= "") of
        true ->
            xar_skip("kotlinc", (Stem ++ " kotlin syntax check"), (Td ++ "/x")),
            true;
        false ->
            P = xar_path_join(Td, (Stem ++ ".kt")),
            Jar = xar_path_join(Td, (Stem ++ ".jar")),
            _W = write_file(P, Code),
            R = sys_exec([Ktb, P, "-d", Jar], ""),
            xar_safe_unlink(P),
            xar_safe_unlink(Jar),
            (al_car(R) =:= 0)
    end.

%% Verify Swift and Kotlin delimiter balance, determinism, target needles, clean markers, and optional compilers.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_check_sk(any(), string(), string(), any(), any()) -> any().
xar_t15_test_check_sk(Td, Stem, Src, SwNeedles, KtNeedles) ->
    Sw1 = xar_t15_test_render(Src, "swift"),
    Sw2 = xar_t15_test_render(Src, "swift"),
    Kt1 = xar_t15_test_render(Src, "kotlin"),
    Kt2 = xar_t15_test_render(Src, "kotlin"),
    SwDet = (Sw1 =:= Sw2),
    KtDet = (Kt1 =:= Kt2),
    SwBal = xar_st_sk_balanced_p(Sw1),
    KtBal = xar_st_sk_balanced_p(Kt1),
    SwTxt = case al_truthy(xar_t15_test_no_markers_p(Sw1)) of
        true ->
            xar_t15_test_has_list(Sw1, SwNeedles);
        false -> nil
    end,
    KtTxt = case al_truthy(xar_t15_test_no_markers_p(Kt1)) of
        true ->
            xar_t15_test_has_list(Kt1, KtNeedles);
        false -> nil
    end,
    SwTool = xar_t15_test_swift_tool(Td, Stem, Sw1),
    KtTool = xar_t15_test_kotlin_tool(Td, Stem, Kt1),
    Ok = case al_truthy(SwDet) of
        true ->
            case al_truthy(KtDet) of
                true ->
                    case al_truthy(SwBal) of
                        true ->
                            case al_truthy(KtBal) of
                                true ->
                                    case al_truthy(SwTxt) of
                                        true ->
                                            case al_truthy(KtTxt) of
                                                true ->
                                                    case al_truthy(SwTool) of true -> KtTool; false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    al_vec([
        Ok,
        (" sk:" ++ xar_st_m_flags(
            ("sw-d")(SwDet),
            ("sw-b")(SwBal),
            ("sw-t")(SwTxt),
            ("sw-c")(SwTool),
            ("kt-d")(KtDet),
            ("kt-b")(KtBal),
            ("kt-t")(KtTxt),
            ("kt-c")(KtTool)
        ))
    ]).

%% Verify both source-preserving and AST compact views preserve Wave-T15 forms and re-parse cleanly.
% local
% -spec xar_t15_test_check_compact(string(), any(), any()) -> boolean().
xar_t15_test_check_compact(Src, SrcNeedles, AstNeedles) ->
    Cs = xar_t15_test_render(Src, "compact-src"),
    Ca = xar_t15_test_render(Src, "compact-ast"),
    Ps = xar_parse_lisp(Cs),
    Pa = xar_parse_lisp(Ca),
    case (not al_null(al_car(Ps))) of
        true ->
            case (not al_null(al_car(Pa))) of
                true ->
                    case al_truthy(xar_t15_test_has_list(Cs, SrcNeedles)) of
                        true ->
                            xar_t15_test_has_list(Ca, AstNeedles);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Core two-result Convert fixture with three concrete impls (including def-) and return-only resolution contexts.
% local
% -spec xar_t15_test_conv_src() -> string().
xar_t15_test_conv_src() ->
    ("(trait (Convert a b)\n" ++ "  (convert ((x a)) -> b))\n" ++ "(impl (Convert i64 str)\n" ++ "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n" ++ "(impl (Convert i64 f64)\n" ++ "  (def convert ((x i64)) -> f64 (if (= x 42) 42.5 1.5)))\n" ++ "(impl (Convert i64 bool)\n" ++ "  (def- convert ((x i64)) -> bool (= x 42)))\n" ++ "(def conv-str ((n i64)) -> str (convert n))\n" ++ "(def conv-f64 ((n i64)) -> f64 (convert n))\n" ++ "(def conv-bool ((n i64)) -> bool (convert n))\n" ++ "(def conv-let ((n i64)) -> str (let (((s str) (convert n))) s))\n" ++ "(def recv-str ((x str)) -> str x)\n" ++ "(def conv-arg ((n i64)) -> str (recv-str (convert n)))\n" ++ "(def conv-lam () -> (fn (i64) str) (lambda ((x i64)) -> str (convert x)))\n" ++ "(def conv-bind ((n i64)) -> str\n" ++ "  (bind ((s str) (b bool)) (values (convert n) (convert n))\n" ++ "    (if b s (str \"no\"))))\n").

%% Check multi-parameter Convert rendering idioms and marker erasure across the 7 compiled/interpreted targets.
% local
% -spec xar_t15_test_conv_text_ok(string(), string(), string(), string(), string(), string(), string()) -> boolean().
xar_t15_test_conv_text_ok(Py, Js, Ts, Rs, Go, Erl, Cpp) ->
    case al_truthy(xar_t15_test_no_markers_p(Py)) of
        true ->
            case al_truthy(xar_t15_test_no_markers_p(Js)) of
                true ->
                    case al_truthy(xar_t15_test_no_markers_p(Ts)) of
                        true ->
                            case al_truthy(xar_t15_test_no_markers_p(Rs)) of
                                true ->
                                    case al_truthy(xar_t15_test_no_markers_p(Go)) of
                                        true ->
                                            case al_truthy(xar_t15_test_no_markers_p(Erl)) of
                                                true ->
                                                    case al_truthy(xar_t15_test_no_markers_p(Cpp)) of
                                                        true ->
                                                            case al_truthy(xar_has_all(Py, "Protocol", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool")) of
                                                                true ->
                                                                    case al_truthy(xar_has_all(Js, "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool")) of
                                                                        true ->
                                                                            case al_truthy(xar_has_all(Ts, "interface Convert", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool")) of
                                                                                true ->
                                                                                    case al_truthy(xar_has_all(
                                                                                        Rs,
                                                                                        "pub trait Convert",
                                                                                        "impl Convert<String> for i64",
                                                                                        "impl Convert<f64> for i64",
                                                                                        "impl Convert<bool> for i64"
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xar_has_all(Go, "type Convert[", "interface")) of
                                                                                                true ->
                                                                                                    case al_truthy(xar_has_all(Erl, "convert_i64_str", "convert_i64_f64", "convert_i64_bool")) of
                                                                                                        true ->
                                                                                                            xar_has_all(
                                                                                                                Cpp,
                                                                                                                "struct Convert",
                                                                                                                "template <>",
                                                                                                                "Convert<int64_t, std::string>",
                                                                                                                "Convert<int64_t, double>",
                                                                                                                "Convert<int64_t, bool>"
                                                                                                            );
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Build the Rust main driver exercising all Convert impls and return-only call sites.
% local
% -spec xar_t15_test_conv_rs_tail() -> string().
xar_t15_test_conv_rs_tail() ->
    ("fn main() {\n" ++ "    let b1 = if conv_bool(42) { 1 } else { 0 };\n" ++ "    let b0 = if conv_bool(7) { 1 } else { 0 };\n" ++ "    println!(\"{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}\",\n" ++ "        conv_str(42), conv_str(7), conv_f64(42), conv_f64(7), b1, b0,\n" ++ "        conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7));\n" ++ "}\n").

%% Build the Go driver body exercising all Convert impls and return-only call sites.
% local
% -spec xar_t15_test_conv_go_body() -> string().
xar_t15_test_conv_go_body() ->
    ("b2i := func(b bool) int { if b { return 1 }; return 0 }\n" ++ "fmt.Printf(\"%s|%s|%.1f|%.1f|%d|%d|%s|%s|%s|%s|%s\\n\",\n" ++ "  convStr(42), convStr(7), convF64(42), convF64(7), b2i(convBool(42)), b2i(convBool(7)),\n" ++ "  convLet(42), convArg(42), convLam()(42), convBind(42), convBind(7))").

%% Build the C++20 main driver exercising all Convert impls and return-only call sites.
% local
% -spec xar_t15_test_conv_cpp_tail() -> string().
xar_t15_test_conv_cpp_tail() ->
    ("#include <iostream>\n" ++ "int main() {\n" ++ "  std::cout << conv_str(42) << \"|\" << conv_str(7) << \"|\" << conv_f64(42) << \"|\" << conv_f64(7)\n" ++ "            << \"|\" << (conv_bool(42) ? 1 : 0) << \"|\" << (conv_bool(7) ? 1 : 0)\n" ++ "            << \"|\" << conv_let(42) << \"|\" << conv_arg(42) << \"|\" << conv_lam()(42)\n" ++ "            << \"|\" << conv_bind(42) << \"|\" << conv_bind(7) << \"\\n\";\n" ++ "  return 0;\n" ++ "}\n").

%% Self-test: two-result Convert (i64 -> str, f64, bool) across all 10 targets with live execution.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_conv_run(any()) -> boolean().
xar_t15_test_conv_run(Td) ->
    Src = xar_t15_test_conv_src(),
    Want = "42|other|42.5|1.5|1|0|42|42|42|42|no",
    Py = xar_t15_test_render(Src, "py"),
    Js = xar_t15_test_render(Src, "js"),
    Ts = xar_t15_test_render(Src, "ts"),
    Rs = xar_t15_test_render(Src, "rust"),
    Go = xar_t15_test_render(Src, "go"),
    Erl = xar_t15_test_render(Src, "erl"),
    Cpp = xar_t15_test_render(Src, "cpp"),
    PyDrv = "print('|'.join([conv_str(42), conv_str(7), str(conv_f64(42)), str(conv_f64(7)), str(1 if conv_bool(42) else 0), str(1 if conv_bool(7) else 0), conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7)]))",
    JsDrv = "console.log([convStr(42n), convStr(7n), String(convF64(42n)), String(convF64(7n)), convBool(42n)?'1':'0', convBool(7n)?'1':'0', convLet(42n), convArg(42n), convLam()(42n), convBind(42n), convBind(7n)].join('|'));",
    ErlExpr = "{alien_mod:conv_str(42), alien_mod:conv_str(7), alien_mod:conv_f64(42), alien_mod:conv_f64(7), alien_mod:conv_bool(42), alien_mod:conv_bool(7), alien_mod:conv_let(42), alien_mod:conv_arg(42), (alien_mod:conv_lam())(42), alien_mod:conv_bind(42), alien_mod:conv_bind(7)}",
    OkPy = xar_st_run_py(Td, "t15-conv-py", Py, PyDrv, Want),
    OkJs = xar_st_run_js(Td, "t15-conv-js", Js, JsDrv, Want),
    OkTs = xar_st_run_ts(Td, "t15_conv_ts", Ts, JsDrv, Want),
    OkRs = xar_t15_test_run_rust(Td, "t15_conv_rs", "", Rs, xar_t15_test_conv_rs_tail(), Want),
    OkGo = xar_t15_test_run_go(Td, "t15conv", Go, xar_t15_test_conv_go_body(), Want),
    OkErl = xar_st_run_erl(
        Td,
        "t15-conv-erl",
        Erl,
        ErlExpr,
        "{\"42\",\"other\",42.5,1.5,true,false,\"42\",\"42\",\"42\",\"42\",\"no\"}"
    ),
    OkCpp = xar_st_run_cpp_one(Td, "t15_conv_cpp", Cpp, xar_t15_test_conv_cpp_tail(), Want),
    Txt = xar_t15_test_conv_text_ok(Py, Js, Ts, Rs, Go, Erl, Cpp),
    Sk = xar_t15_test_check_sk(
        Td,
        "t15_conv",
        Src,
        ["protocol Convert", "associatedtype", "Convert_i64_str"],
        ["interface Convert", "ConvertI64Str"]
    ),
    Cmp = xar_t15_test_check_compact(
        Src,
        [
            "(trait (Convert a b)",
            "(impl (Convert i64 str)",
            "(impl (Convert i64 f64)",
            "(impl (Convert i64 bool)",
            "(def- convert"
        ],
        [
            "(trait (convert a b)",
            "(impl (convert i64 str)",
            "(impl (convert i64 f64)",
            "(impl (convert i64 bool)"
        ]
    ),
    {values, OkTsc, TscErr} = xar_t15_test_check_tsc(Td, "t15_conv", Ts),
    Ok = case al_truthy(OkPy) of
        true ->
            case al_truthy(OkJs) of
                true ->
                    case al_truthy(OkTs) of
                        true ->
                            case al_truthy(OkTsc) of
                                true ->
                                    case al_truthy(OkRs) of
                                        true ->
                                            case al_truthy(OkGo) of
                                                true ->
                                                    case al_truthy(OkErl) of
                                                        true ->
                                                            case al_truthy(OkCpp) of
                                                                true ->
                                                                    case al_truthy(Txt) of
                                                                        true ->
                                                                            case al_truthy(al_at(Sk, 0)) of true -> Cmp; false -> nil end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    xar_st_report(
        "t15-two-result-convert",
        Ok,
        case al_truthy(Ok) of
            true -> "two-result Convert (i64->str/f64/bool, return/let/arg/lambda/bind) across all 10 targets + live py/js/ts/rust/go/erl/cpp ok";
            false ->
                (xar_st_m_flags(
            ("py")(OkPy),
            ("js")(OkJs),
            ("ts")(OkTs),
            ("rs")(OkRs),
            ("go")(OkGo),
            ("erl")(OkErl),
            ("cpp")(OkCpp),
            ("txt")(Txt),
            ("cmp")(Cmp)
        ) ++ " tsc=" ++ xar_okstr(OkTsc, TscErr) ++ al_at(Sk, 1))
        end
    ).

%% Associated-type Seq/Elem fixture with two concrete impls, :where projection, and equality constraint.
% local
% -spec xar_t15_test_seq_src() -> string().
xar_t15_test_seq_src() ->
    ("(trait (Seq c)\n" ++ "  (:type Elem)\n" ++ "  (seq-head ((xs c) (d Elem)) -> Elem)\n" ++ "  (seq-len ((xs c)) -> i64))\n" ++ "(impl (Seq str)\n" ++ "  (:type Elem i64)\n" ++ "  (def seq-head ((xs str) (d i64)) -> i64 (if (equal xs \"\") d (int (len xs))))\n" ++ "  (def seq-len ((xs str)) -> i64 (int (len xs))))\n" ++ "(impl (Seq i64)\n" ++ "  (:type Elem str)\n" ++ "  (def seq-head ((xs i64) (d str)) -> str (if (= xs 0) d (str \"nz\")))\n" ++ "  (def seq-len ((xs i64)) -> i64 xs))\n" ++ "(def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c)\n" ++ "  (seq-head xs d))\n" ++ "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64\n" ++ "  (+ (seq-head xs 0) (seq-len xs)))\n" ++ "(def use-str-head () -> i64 (seq-head \"abc\" 9))\n" ++ "(def use-empty-head () -> i64 (seq-head \"\" 9))\n" ++ "(def use-i64-head () -> str (seq-head 5 (str \"z\")))\n" ++ "(def use-first-or () -> i64 (first-or \"abcd\" 0))\n" ++ "(def use-sum-seq () -> i64 (sum-seq \"abc\"))\n").

%% Check associated-type Seq/Elem rendering idioms and marker erasure across the 7 core code targets.
% local
% -spec xar_t15_test_seq_text_ok(string(), string(), string(), string(), string(), string(), string()) -> boolean().
xar_t15_test_seq_text_ok(Py, Js, Ts, Rs, Go, Erl, Cpp) ->
    case al_truthy(xar_t15_test_no_markers_p(Py)) of
        true ->
            case al_truthy(xar_t15_test_no_markers_p(Js)) of
                true ->
                    case al_truthy(xar_t15_test_no_markers_p(Ts)) of
                        true ->
                            case al_truthy(xar_t15_test_no_markers_p(Rs)) of
                                true ->
                                    case al_truthy(xar_t15_test_no_markers_p(Go)) of
                                        true ->
                                            case al_truthy(xar_t15_test_no_markers_p(Erl)) of
                                                true ->
                                                    case al_truthy(xar_t15_test_no_markers_p(Cpp)) of
                                                        true ->
                                                            case al_truthy(xar_has_all(Py, "Seq", "Elem", "Seq_str", "Seq_i64")) of
                                                                true ->
                                                                    case al_truthy(xar_has_all(Js, "Seq_str", "Seq_i64")) of
                                                                        true ->
                                                                            case al_truthy(xar_has_all(Ts, "interface Seq", "Seq_str", "Seq_i64")) of
                                                                                true ->
                                                                                    case al_truthy(xar_has_all(
                                                                                        Rs,
                                                                                        "pub trait Seq",
                                                                                        "type Elem;",
                                                                                        "type Elem = i64;",
                                                                                        "type Elem = String;",
                                                                                        "<C as Seq>::Elem"
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xar_has_all(Go, "type Seq[", "interface")) of
                                                                                                true ->
                                                                                                    case al_truthy(xar_has_all(Erl, "seq_head_str", "seq_head_i64", "Elem")) of
                                                                                                        true ->
                                                                                                            xar_has_all(Cpp, "struct Seq", "using Elem = int64_t;", "using Elem = std::string;");
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Self-test: associated types Seq/Elem and :where constraints across all 10 targets with live execution.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_seq_run(any()) -> boolean().
xar_t15_test_seq_run(Td) ->
    Src = xar_t15_test_seq_src(),
    Want = "3|9|nz|4|6",
    Py = xar_t15_test_render(Src, "py"),
    Js = xar_t15_test_render(Src, "js"),
    Ts = xar_t15_test_render(Src, "ts"),
    Rs = xar_t15_test_render(Src, "rust"),
    Go = xar_t15_test_render(Src, "go"),
    Erl = xar_t15_test_render(Src, "erl"),
    Cpp = xar_t15_test_render(Src, "cpp"),
    PyDrv = "print('|'.join([str(use_str_head()), str(use_empty_head()), use_i64_head(), str(use_first_or()), str(use_sum_seq())]))",
    JsDrv = "console.log([String(useStrHead()), String(useEmptyHead()), useI64Head(), String(useFirstOr()), String(useSumSeq())].join('|'));",
    RsTail = "fn main() { println!(\"{}|{}|{}|{}|{}\", use_str_head(), use_empty_head(), use_i64_head(), use_first_or(), use_sum_seq()); }",
    GoBody = "fmt.Printf(\"%d|%d|%s|%d|%d\\n\", useStrHead(), useEmptyHead(), useI64Head(), useFirstOr(), useSumSeq())",
    CppTail = "#include <iostream>\nint main() { std::cout << use_str_head() << \"|\" << use_empty_head() << \"|\" << use_i64_head() << \"|\" << use_first_or() << \"|\" << use_sum_seq() << \"\\n\"; return 0; }",
    ErlExpr = "{alien_mod:use_str_head(), alien_mod:use_empty_head(), alien_mod:use_i64_head(), alien_mod:use_first_or(), alien_mod:use_sum_seq()}",
    OkPy = xar_st_run_py(Td, "t15-seq-py", Py, PyDrv, Want),
    OkJs = xar_st_run_js(Td, "t15-seq-js", Js, JsDrv, Want),
    OkTs = xar_st_run_ts(Td, "t15_seq_ts", Ts, JsDrv, Want),
    OkRs = xar_t15_test_run_rust(Td, "t15_seq_rs", "", Rs, RsTail, Want),
    OkGo = xar_t15_test_run_go(Td, "t15seq", Go, GoBody, Want),
    OkErl = xar_st_run_erl(Td, "t15-seq-erl", Erl, ErlExpr, "{3,9,\"nz\",4,6}"),
    OkCpp = xar_st_run_cpp_one(Td, "t15_seq_cpp", Cpp, CppTail, Want),
    Txt = xar_t15_test_seq_text_ok(Py, Js, Ts, Rs, Go, Erl, Cpp),
    Sk = xar_t15_test_check_sk(
        Td,
        "t15_seq",
        Src,
        ["protocol Seq", "associatedtype Elem", "Seq_str"],
        ["interface Seq", "SeqStr"]
    ),
    Cmp = xar_t15_test_check_compact(
        Src,
        [
            "(trait (Seq c)",
            "(:type Elem)",
            "(:type Elem i64)",
            "(:type Elem str)",
            ":where (Seq c)",
            "(= (Elem c) i64)",
            "(Elem c)"
        ],
        [
            "(trait (seq c)",
            "(:type elem)",
            "(:type elem i64)",
            "(:type elem str)",
            ":where (seq c)",
            "(= (elem c) i64)"
        ]
    ),
    {values, OkTsc, TscErr} = xar_t15_test_check_tsc(Td, "t15_seq", Ts),
    Ok = case al_truthy(OkPy) of
        true ->
            case al_truthy(OkJs) of
                true ->
                    case al_truthy(OkTs) of
                        true ->
                            case al_truthy(OkTsc) of
                                true ->
                                    case al_truthy(OkRs) of
                                        true ->
                                            case al_truthy(OkGo) of
                                                true ->
                                                    case al_truthy(OkErl) of
                                                        true ->
                                                            case al_truthy(OkCpp) of
                                                                true ->
                                                                    case al_truthy(Txt) of
                                                                        true ->
                                                                            case al_truthy(al_at(Sk, 0)) of true -> Cmp; false -> nil end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    xar_st_report(
        "t15-assoc-seq-where",
        Ok,
        case al_truthy(Ok) of
            true -> "associated Seq/Elem + :where + equality constraint across all 10 targets + live py/js/ts/rust/go/erl/cpp ok";
            false ->
                (xar_st_m_flags(
            ("py")(OkPy),
            ("js")(OkJs),
            ("ts")(OkTs),
            ("rs")(OkRs),
            ("go")(OkGo),
            ("erl")(OkErl),
            ("cpp")(OkCpp),
            ("txt")(Txt),
            ("cmp")(Cmp)
        ) ++ " tsc=" ++ xar_okstr(OkTsc, TscErr) ++ al_at(Sk, 1))
        end
    ).

%% Parameterized multi-parameter impl and constructor expected-type fixture kept separate for attribution.
% local
% -spec xar_t15_test_param_src() -> string().
xar_t15_test_param_src() ->
    ("(trait (Show a)\n" ++ "  (shw ((v a)) -> str))\n" ++ "(impl (Show i64)\n" ++ "  (def shw ((v i64)) -> str (if (= v 1) (str \"1\") (str \"n\"))))\n" ++ "(impl (Show str)\n" ++ "  (def shw ((v str)) -> str v))\n" ++ "(trait (Convert a b)\n" ++ "  (convert ((x a)) -> b))\n" ++ "(impl (Convert i64 str)\n" ++ "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n" ++ "(impl (Convert i64 bool)\n" ++ "  (def- convert ((x i64)) -> bool (= x 42)))\n" ++ "(impl ((a Show) (b Show)) (Convert (pair a b) str)\n" ++ "  (def convert ((x (pair a b))) -> str (cat (shw (car x)) (cat \",\" (shw (cdr x))))))\n" ++ "(def (to-str a :where (Convert a str)) ((x a)) -> str (convert x))\n" ++ "(def (to-bool a :where (Convert a bool)) ((x a)) -> bool (convert x))\n" ++ "(def (to-pair a b :where (Convert a b)) ((x a)) -> (pair a b) (cons x (convert x)))\n" ++ "(def conv-ctor () -> (pair i64 bool) (cons 1 (convert 42)))\n" ++ "(def use-pair-bool () -> (pair i64 bool) (to-pair 42))\n" ++ "(def use-to-str () -> str (to-str 42))\n" ++ "(def use-to-bool () -> bool (to-bool 42))\n").

%% Self-test: parameterized (Convert (pair a b) str), :where generic, and cons expected-type across 10 targets.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_param_run(any()) -> boolean().
xar_t15_test_param_run(Td) ->
    Src = xar_t15_test_param_src(),
    Py = xar_t15_test_render(Src, "py"),
    Js = xar_t15_test_render(Src, "js"),
    Ts = xar_t15_test_render(Src, "ts"),
    Rs = xar_t15_test_render(Src, "rust"),
    Go = xar_t15_test_render(Src, "go"),
    Erl = xar_t15_test_render(Src, "erl"),
    Cpp = xar_t15_test_render(Src, "cpp"),
    NoM = case al_truthy(xar_t15_test_no_markers_p(Py)) of
        true ->
            case al_truthy(xar_t15_test_no_markers_p(Js)) of
                true ->
                    case al_truthy(xar_t15_test_no_markers_p(Ts)) of
                        true ->
                            case al_truthy(xar_t15_test_no_markers_p(Rs)) of
                                true ->
                                    case al_truthy(xar_t15_test_no_markers_p(Go)) of
                                        true ->
                                            case al_truthy(xar_t15_test_no_markers_p(Erl)) of
                                                true ->
                                                    xar_t15_test_no_markers_p(Cpp);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    OkPy = xar_st_run_py(Td, "t15-param-py", Py, "print(use_to_str())", "42"),
    OkJs = xar_st_run_js(Td, "t15-param-js", Js, "console.log(useToStr());", "42"),
    OkTs = xar_st_run_ts(Td, "t15_param_ts", Ts, "console.log(useToStr());", "42"),
    OkErlLive = xar_st_run_erl(
        Td,
        "t15-param-erl",
        Erl,
        "{alien_mod:use_to_str(),alien_mod:use_to_bool(),alien_mod:use_pair_bool()}",
        "{\"42\",true,[42|true]}"
    ),
    OkRs = xar_t15_test_run_rust(
        Td,
        "t15_param_rs",
        "",
        Rs,
        "fn main() { println!(\"{}|{}\", use_to_str(), <(i64, String) as Convert<String>>::convert((1, String::from(\"b\")))); }\n",
        "42|1,b"
    ),
    Sk = xar_t15_test_check_sk(
        Td,
        "t15_param",
        Src,
        ["protocol Convert", "Convert_i64_str"],
        ["interface Convert", "ConvertI64Str"]
    ),
    Cmp = xar_t15_test_check_compact(
        Src,
        [
            "(impl ((a Show) (b Show)) (Convert (pair a b) str)",
            ":where (Convert a str)",
            "(cons 1 (convert 42))"
        ],
        ["(impl ((a show) (b show)) (convert (pair a b) str)", ":where (convert a str)"]
    ),
    xar_st_m_with_val(
        Td,
        (go_ok('go-err', "t15_param.go", Go, "go"))(erl_ok('erl-err', "alien_mod.erl", Erl, "erl"), cpp_ok('cpp-err', "t15_param.cpp", Cpp, "cpp")),
        begin
            Ok = case al_truthy(NoM) of
                true ->
                    case al_truthy(OkPy) of
                        true ->
                            case al_truthy(OkJs) of
                                true ->
                                    case al_truthy(OkTs) of
                                        true ->
                                            case al_truthy(OkRs) of
                                                true ->
                                                    case al_truthy(OkErlLive) of
                                                        true ->
                                                            case al_truthy('go-ok') of
                                                                true ->
                                                                    case al_truthy('erl-ok') of
                                                                        true ->
                                                                            case al_truthy('cpp-ok') of
                                                                                true ->
                                                                                    case al_truthy(al_at(Sk, 0)) of true -> Cmp; false -> nil end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xar_st_report(
                "t15-param-impl-ctor",
                Ok,
                case al_truthy(Ok) of
                    true -> "parameterized Convert (pair a b) str, :where generic, and cons want across all 10 targets + live py/js/ts/rust/erl ok";
                    false ->
                        (xar_st_m_flags(
                    ("nom")(NoM),
                    ("py")(OkPy),
                    ("js")(OkJs),
                    ("ts")(OkTs),
                    ("rs")(OkRs),
                    ("erl-live")(OkErlLive),
                    ("cmp")(Cmp)
                ) ++ " " ++ xar_st_m_okstrs(
                    ("go")('go-ok', 'go-err'),
                    ("erl")('erl-ok', 'erl-err'),
                    ("cpp")('cpp-ok', 'cpp-err')
                ) ++ al_at(Sk, 1))
                end
            )
        end
    ).

%% Full typed structural record fixture exercising unsorted keys, optional absent, present nil, open numeric key, and !record.
% local
% -spec xar_t15_test_rec_src() -> string().
xar_t15_test_rec_src() ->
    ("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n" ++ "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n" ++ "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n" ++ "(def read-host ((c Cfg)) -> str (get c ':host))\n" ++ "(def read-opt-timeout ((c Cfg)) -> (? i64) (get c ':timeout))\n" ++ "(def read-opt-note ((c Cfg)) -> (? str) (get c ':note))\n" ++ "(def read-timeout-or ((c Cfg)) -> i64 (get-or c ':timeout 5000))\n" ++ "(def read-tls-or ((c Cfg)) -> (? bool) (get-or c ':tls t))\n" ++ "(def read-note-or ((c Cfg)) -> (? str) (get-or c ':note \"fb\"))\n" ++ "(def open-host ((m (record (:host str) &open))) -> str (get m ':host))\n" ++ "(def (row-host r) ((m (record (:host str) &open r))) -> str (get m ':host))\n" ++ "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n" ++ "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n" ++ "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n" ++ "(def uniq-host ((c (!record (:host str) (:port i64)))) -> str (get c ':host))\n" ++ "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n").

%% Go and C++20 live-executable record fixture using universal map returns compatible with heterogeneous AlMap/map[any]any.
% local
% -spec xar_t15_test_rec_native_src() -> string().
xar_t15_test_rec_native_src() ->
    ("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n" ++ "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n" ++ "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n" ++ "(def read-host ((c Cfg)) -> any (get c ':host))\n" ++ "(def opt-timeout-nil-p ((c Cfg)) -> i64 (if (null (get c ':timeout)) 1 0))\n" ++ "(def opt-note-nil-p ((c Cfg)) -> i64 (if (null (get c ':note)) 1 0))\n" ++ "(def read-timeout-or ((c Cfg)) -> any (get-or c ':timeout 5000))\n" ++ "(def tls-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':tls t)) 1 0))\n" ++ "(def note-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':note \"fb\")) 1 0))\n" ++ "(def open-host ((m (record (:host str) &open))) -> any (get m ':host))\n" ++ "(def (row-host r) ((m (record (:host str) &open r))) -> any (get m ':host))\n" ++ "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n" ++ "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n" ++ "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n" ++ "(def uniq-host ((c (!record (:host str) (:port i64)))) -> any (get c ':host))\n" ++ "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n").

%% Rust live-executable record signature fixture checking closed, open, row-polymorphic, and !record types.
% local
% -spec xar_t15_test_rec_rs_src() -> string().
xar_t15_test_rec_rs_src() ->
    ("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n" ++ "(def keep-cfg ((c Cfg)) -> Cfg c)\n" ++ "(def keep-open ((m (record (:host str) &open))) -> (record (:host str) &open) m)\n" ++ "(def (keep-row r) ((m (record (:host str) &open r))) -> (record (:host str) &open r) m)\n" ++ "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n").

%% Check canonical record type spellings and annotations across the 7 core code targets.
% local
% -spec xar_t15_test_rec_text_ok(string(), string(), string(), string(), string(), string(), string()) -> boolean().
xar_t15_test_rec_text_ok(Py, Js, Ts, Rs, Go, Erl, Cpp) ->
    case al_truthy(xar_t15_test_no_markers_p(Py)) of
        true ->
            case al_truthy(xar_t15_test_no_markers_p(Js)) of
                true ->
                    case al_truthy(xar_t15_test_no_markers_p(Ts)) of
                        true ->
                            case al_truthy(xar_t15_test_no_markers_p(Rs)) of
                                true ->
                                    case al_truthy(xar_t15_test_no_markers_p(Go)) of
                                        true ->
                                            case al_truthy(xar_t15_test_no_markers_p(Erl)) of
                                                true ->
                                                    case al_truthy(xar_t15_test_no_markers_p(Cpp)) of
                                                        true ->
                                                            case al_truthy(xar_has_all(
                                                                Py,
                                                                "Annotated[dict[_AlSym, Any], \"record :host",
                                                                ":timeout",
                                                                "Annotated[dict[Any, Any], \"record :host",
                                                                "open",
                                                                "@unique"
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xar_has_all(Js, "Map<symbol, *>", "@unique")) of
                                                                        true ->
                                                                            case al_truthy(xar_has_all(
                                                                                Ts,
                                                                                "AlRecord<{ \":host\": string; \":note\"?: string | null; \":port\": bigint; \":timeout\"?: bigint | null; \":tls\": boolean | null }>",
                                                                                "ReadonlyMap<unknown, unknown>",
                                                                                "/** @unique */"
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xar_has_all(Rs, "HashMap<Val, Val> /* record {:host: String", "/* record {:host: String} open */")) of
                                                                                        true ->
                                                                                            case al_truthy(xar_has_all(Go, "map[any]any /* record {:host string", "/* record {:host string} open */")) of
                                                                                                true ->
                                                                                                    case al_truthy(xar_has_all(Erl, "#{':host' := string()", "':timeout' => integer()", "_ => term()")) of
                                                                                                        true ->
                                                                                                            xar_has_all(Cpp, "AlMap /* record {:host: std::string", "/* record {:host: std::string} open */");
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Build the Rust driver exercising closed, open (with numeric key), row-polymorphic, and unique records.
% local
% -spec xar_t15_test_rec_rs_tail() -> string().
xar_t15_test_rec_rs_tail() ->
    ("fn main() {\n" ++ "    let mut c = HashMap::new();\n" ++ "    c.insert(Val::Sym(\":host\"), Val::Str(\"127.0.0.1\"));\n" ++ "    c.insert(Val::Sym(\":port\"), Val::Int(8080));\n" ++ "    c.insert(Val::Sym(\":tls\"), Val::Nil);\n" ++ "    let mut o = HashMap::new();\n" ++ "    o.insert(Val::Sym(\":host\"), Val::Str(\"srv\"));\n" ++ "    o.insert(Val::Int(99), Val::Str(\"extra\"));\n" ++ "    let mut u = HashMap::new();\n" ++ "    u.insert(Val::Sym(\":host\"), Val::Str(\"u\"));\n" ++ "    u.insert(Val::Sym(\":port\"), Val::Int(9000));\n" ++ "    let c2 = keep_cfg(c);\n" ++ "    let o2 = keep_open(o.clone());\n" ++ "    let r2 = keep_row(o);\n" ++ "    let u2 = keep_uniq(u);\n" ++ "    println!(\"{}|{}|{}|{}\", c2.len(), o2.len(), r2.len(), u2.len());\n" ++ "}\n").

%% Build the C++20 main driver verifying optional absent, present nil, get-or presence, open numeric key, and !record.
% local
% -spec xar_t15_test_rec_cpp_tail() -> string().
xar_t15_test_rec_cpp_tail() ->
    ("#include <iostream>\n" ++ "int main() {\n" ++ "  auto a = mk_absent();\n" ++ "  auto b = mk_present();\n" ++ "  auto o = mk_open();\n" ++ "  auto u = keep_uniq(mk_uniq());\n" ++ "  std::cout << static_cast<std::string>(read_host(a))\n" ++ "            << \"|\" << opt_timeout_nil_p(a) << \"|\" << opt_note_nil_p(b)\n" ++ "            << \"|\" << static_cast<int64_t>(read_timeout_or(a))\n" ++ "            << \"|\" << static_cast<int64_t>(read_timeout_or(b))\n" ++ "            << \"|\" << tls_or_nil_p(a) << \"|\" << note_or_nil_p(b)\n" ++ "            << \"|\" << static_cast<std::string>(open_host(o))\n" ++ "            << \"|\" << static_cast<std::string>(row_host(o))\n" ++ "            << \"|\" << static_cast<std::string>(read_open_num(o))\n" ++ "            << \"|\" << static_cast<std::string>(uniq_host(u)) << \"\\n\";\n" ++ "  return 0;\n" ++ "}\n").

%% Run the Python, JS, TS (Node + optional strict tsc), and Erlang live record checks.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_rec_dyn(any(), string(), string(), string(), string()) -> any().
xar_t15_test_rec_dyn(Td, Py, Js, Ts, Erl) ->
    PyDrv = ("a = mk_absent(); b = mk_present(); o = mk_open(); u = keep_uniq(mk_uniq())\n" ++ "print('|'.join([read_host(a), str(read_opt_timeout(a) is None), str(read_opt_note(b) is None), " ++ "str(read_timeout_or(a)), str(read_timeout_or(b)), str(read_tls_or(a) is None), str(read_note_or(b) is None), " ++ "open_host(o), row_host(o), str(read_open_num(o)), uniq_host(u)]))"),
    JsDrv = ("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n" ++ "console.log([readHost(a), String(readOptTimeout(a) == null), String(readOptNote(b) === null), " ++ "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), " ++ "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));"),
    TsDrv = ("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n" ++ "console.log([readHost(a), String(readOptTimeout(a) === null), String(readOptNote(b) === null), " ++ "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), " ++ "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));"),
    ErlExpr = ("begin A = alien_mod:mk_absent(), B = alien_mod:mk_present(), O = alien_mod:mk_open(), U = alien_mod:keep_uniq(alien_mod:mk_uniq()), " ++ "{alien_mod:read_host(A), alien_mod:read_opt_timeout(A), alien_mod:read_opt_note(B), " ++ "alien_mod:read_timeout_or(A), alien_mod:read_timeout_or(B), alien_mod:read_tls_or(A), alien_mod:read_note_or(B), " ++ "alien_mod:open_host(O), alien_mod:row_host(O), alien_mod:read_open_num(O), alien_mod:uniq_host(U)} end"),
    OkPy = xar_st_run_py(Td, "t15-rec-py", Py, PyDrv, "127.0.0.1|True|True|5000|250|True|True|srv|srv|extra|u"),
    OkJs = xar_st_run_js(Td, "t15-rec-js", Js, JsDrv, "127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u"),
    OkTs = xar_st_run_ts(Td, "t15_rec_ts", Ts, TsDrv, "127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u"),
    OkErl = xar_st_run_erl(
        Td,
        "t15-rec-erl",
        Erl,
        ErlExpr,
        "{\"127.0.0.1\",nil,nil,5000,250,nil,nil,\"srv\",\"srv\",\"extra\",\"u\"}"
    ),
    {values, OkTsc, TscErr} = xar_t15_test_check_tsc(Td, "t15_rec", Ts),
    al_vec([
        case al_truthy(OkPy) of
            true ->
                case al_truthy(OkJs) of
                    true ->
                        case al_truthy(OkTs) of
                            true ->
                                case al_truthy(OkTsc) of true -> OkErl; false -> nil end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end,
        (xar_st_m_flags(("py")(OkPy), ("js")(OkJs), ("ts")(OkTs), ("erl")(OkErl)) ++ " tsc=" ++ xar_okstr(OkTsc, TscErr))
    ]).

%% Self-test: structural records (optional absent, present nil, get-or presence, open numeric key, !record) across 10 targets.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_rec_run(any()) -> boolean().
xar_t15_test_rec_run(Td) ->
    Src = xar_t15_test_rec_src(),
    Nsrc = xar_t15_test_rec_native_src(),
    Rsrc = xar_t15_test_rec_rs_src(),
    Py = xar_t15_test_render(Src, "py"),
    Js = xar_t15_test_render(Src, "js"),
    Ts = xar_t15_test_render(Src, "ts"),
    Rs = xar_t15_test_render(Src, "rust"),
    Go = xar_t15_test_render(Src, "go"),
    Erl = xar_t15_test_render(Src, "erl"),
    Cpp = xar_t15_test_render(Src, "cpp"),
    GoNat = xar_t15_test_render(Nsrc, "go"),
    CppNat = xar_t15_test_render(Nsrc, "cpp"),
    RsNat = xar_t15_test_render(Rsrc, "rust"),
    RsHdr = "use std::collections::HashMap;\n#[derive(Clone, Debug, PartialEq, Eq, Hash)]\npub enum Val { Sym(&'static str), Int(i64), Str(&'static str), Nil }\n",
    GoBody = ("a := mkAbsent(); b := mkPresent(); o := mkOpen(); u := keepUniq(mkUniq())\n" ++ "fmt.Printf(\"%v|%d|%d|%v|%v|%d|%d|%v|%v|%v|%v\\n\", " ++ "readHost(a), optTimeoutNilP(a), optNoteNilP(b), readTimeoutOr(a), readTimeoutOr(b), " ++ "tlsOrNilP(a), noteOrNilP(b), openHost(o), rowHost(o), readOpenNum(o), uniqHost(u))"),
    Dyn = xar_t15_test_rec_dyn(Td, Py, Js, Ts, Erl),
    OkGo = xar_t15_test_run_go(Td, "t15rec", GoNat, GoBody, "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u"),
    OkCpp = xar_st_run_cpp_one(
        Td,
        "t15_rec_cpp",
        CppNat,
        xar_t15_test_rec_cpp_tail(),
        "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u"
    ),
    OkRs = xar_t15_test_run_rust(Td, "t15_rec_rs", RsHdr, RsNat, xar_t15_test_rec_rs_tail(), "3|2|2|2"),
    Txt = xar_t15_test_rec_text_ok(Py, Js, Ts, Rs, Go, Erl, Cpp),
    Sk = xar_t15_test_check_sk(
        Td,
        "t15_rec",
        Src,
        ["[AnyHashable: Any] /* record", "open", "inout"],
        ["Map<Any, Any?> /* record", "open"]
    ),
    Cmp = xar_t15_test_check_compact(
        Src,
        [
            "(record (:port i64) (:host str)",
            "(:timeout :opt i64)",
            "(:note :opt (? str))",
            "&open",
            "(!record (:host str) (:port i64))",
            "(get-or c ':timeout 5000)"
        ],
        [
            "(record",
            "(:port i64)",
            "(:host str)",
            "(:timeout :opt i64)",
            "&open",
            "(!record (:host str) (:port i64))"
        ]
    ),
    Ok = case al_truthy(al_at(Dyn, 0)) of
        true ->
            case al_truthy(OkGo) of
                true ->
                    case al_truthy(OkCpp) of
                        true ->
                            case al_truthy(OkRs) of
                                true ->
                                    case al_truthy(Txt) of
                                        true ->
                                            case al_truthy(al_at(Sk, 0)) of true -> Cmp; false -> nil end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    xar_st_report(
        "t15-records",
        Ok,
        case al_truthy(Ok) of
            true -> "records (optional absent/present nil, get-or presence, open numeric key, &open r, !record) across all 10 targets + live py/js/ts/erl/go/cpp/rust ok";
            false -> (al_at(Dyn, 1) ++ xar_st_m_flags(("go")(OkGo), ("cpp")(OkCpp), ("rs")(OkRs), ("txt")(Txt), ("cmp")(Cmp)) ++ al_at(Sk, 1))
        end
    ).

%% Assert that rendering `src` fails closed with an error containing `needle` for every language in `langs`.
% local
% !caps: !try
% -spec xar_t15_test_diag_raises_all(string(), any(), string()) -> boolean().
xar_t15_test_diag_raises_all(Src, Langs, Needle) ->
    case (Langs =:= nil orelse Langs =:= []) of
        true -> true;
        false ->
            {values, Ok, Msg} = xar_t15_test_try_render(Src, al_car(Langs)),
            case ((not al_truthy(Ok)) andalso al_truthy(xar_str_contains_p(Msg, Needle))) of
                true -> xar_t15_test_diag_raises_all(Src, al_cdr(Langs), Needle);
                false -> nil
            end
    end.

%% Self-test: fail-closed erasure collision, return-only ambiguity, and duplicate record key diagnostics.
% local
% !caps: (!io !try)
% -spec xar_t15_test_diag_run() -> boolean().
xar_t15_test_diag_run() ->
    ColLblSrc = ("(struct foo-bar (x i64))\n" ++ "(struct foo_bar (x i64))\n" ++ "(trait (Convert a b) (convert ((x a)) -> b))\n" ++ "(impl (Convert foo-bar str) (def convert ((x foo-bar)) -> str (str \"a\")))\n" ++ "(impl (Convert foo_bar str) (def convert ((x foo_bar)) -> str (str \"b\")))\n"),
    ColNatSrc = ("(type AliasI64 i64)\n" ++ "(trait (Convert a b) (convert ((x a)) -> b))\n" ++ "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"a\")))\n" ++ "(impl (Convert AliasI64 str) (def convert ((x AliasI64)) -> str (str \"b\")))\n"),
    AmbigSrc = ("(trait (Convert a b) (convert ((x a)) -> b))\n" ++ "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"42\")))\n" ++ "(impl (Convert i64 f64) (def convert ((x i64)) -> f64 42.5))\n" ++ "(def ambig () (convert 42))\n"),
    DupRecSrc = "(def bad-rec ((r (record (:host str) (:host i64)))) -> i64 0)\n",
    All9 = ["py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin"],
    OkColLbl = xar_t15_test_diag_raises_all(
        ColLblSrc,
        ["py", "js", "ts", "go", "erl", "swift", "kotlin"],
        "collide after erasure in "
    ),
    OkColNat = xar_t15_test_diag_raises_all(ColNatSrc, ["rust", "cpp"], "collide after erasure in "),
    OkAmbig = xar_t15_test_diag_raises_all(AmbigSrc, All9, "needs an explicit witness in "),
    OkAmbigCmp = begin
        {values, Ok, _O} = xar_t15_test_try_render(AmbigSrc, "compact"),
        Ok
    end,
    OkDup = xar_t15_test_diag_raises_all(DupRecSrc, All9, "duplicate record key"),
    RowSrc = "(def (f r) ((x r) (c (record (:host str) &open r))) -> str (get c ':host))",
    OkRow = xar_t15_test_diag_raises_all(RowSrc, All9, "also occurs as a value type"),
    Helpers = ("(trait (Dual a b) (m-fast ((x a)) -> b) (m_fast ((x a)) -> b))\n" ++ "(impl (Dual i64 str) (def m-fast ((x i64)) -> str \"dash\") (def m_fast ((x i64)) -> str \"under\"))\n"),
    OkHelpers = xar_t15_test_diag_raises_all(Helpers, ["py"], "collide after erasure in "),
    AliasSrc = ("(type ResultText str)\n(trait (Convert a b) (convert ((x a)) -> b))\n" ++ "(impl (Convert i64 ResultText) (def convert ((x i64)) -> ResultText \"ok\"))\n" ++ "(def use-alias () -> ResultText (convert 1))\n"),
    OkAlias = begin
        {values, Pass, _Out} = xar_t15_test_try_render(AliasSrc, "ts"),
        Pass
    end,
    Ok_1 = case al_truthy(OkColLbl) of
        true ->
            case al_truthy(OkColNat) of
                true ->
                    case al_truthy(OkAmbig) of
                        true ->
                            case al_truthy(OkAmbigCmp) of
                                true ->
                                    case al_truthy(OkDup) of
                                        true ->
                                            case al_truthy(OkRow) of
                                                true ->
                                                    case al_truthy(OkHelpers) of true -> OkAlias; false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    xar_st_report(
        "t15-diagnostics",
        Ok_1,
        case al_truthy(Ok_1) of
            true -> "erasure collision (label + native alias), return-only ambiguity (9 targets, compact kept), and duplicate record key fail closed";
            false ->
                ("diag:" ++ xar_st_m_flags(
            ("col-lbl")(OkColLbl),
            ("col-nat")(OkColNat),
            ("ambig")(OkAmbig),
            ("ambig-cmp")(OkAmbigCmp),
            ("dup")(OkDup)
        ))
        end
    ).

%% Render both record-call fixtures on every target so row and refinement metadata reach their type printers.
% local
% !caps: !io
% -spec xar_t15_test_record_calls() -> boolean().
xar_t15_test_record_calls() ->
    PortSrc = ("(type Port (i64 port (>= port 1)))\n" ++ "(def f ((c (record (:port Port)))) -> i64 1)\n" ++ "(def use-port () -> i64 (f (map ':port 80)))\n" ++ "(def make-cfg () -> (record (:port Port)) (map ':port 80))\n"),
    RowSrc = ("(def (with-host r) ((cfg (record (:host str) &open r)) (h str))\n" ++ "  -> (record (:host str) &open r) (put cfg ':host h))\n" ++ "(def use-host () (get (with-host (map ':host \"a\" ':port 1) \"b\") ':port))\n"),
    Langs = ["py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin", "compact-ast"],
    Check = fun(Src) -> xar_all_p(Langs, fun(Lang) -> xar_t15_test_no_markers_p(xar_t15_test_render(Src, Lang)) end) end,
    case al_truthy(xar_st_report(
        "t15-record-refinement-call",
        Check(PortSrc),
        "refinement binder shares its alias name"
    )) of
        true ->
            xar_st_report(
                "t15-record-row-call",
                Check(RowSrc),
                "row-polymorphic record call across all 10 targets"
            );
        false -> nil
    end.

%% Check that C++ aliases and flattened witness names get an explicit collision diagnostic.
% local
% !caps: (!io !try)
% -spec xar_t15_test_cpp_collisions() -> boolean().
xar_t15_test_cpp_collisions() ->
    AliasSrc = ("(trait (Conv a b) (conv ((p a)) -> b))\n" ++ "(impl (Conv i64 int) (def conv ((p i64)) -> int 1))\n" ++ "(impl (Conv i64 i64) (def conv ((p i64)) -> i64 2))\n"),
    LabelSrc = ("(struct x (v i64)) (struct x_y (v i64)) (struct y_z (v i64)) (struct z (v i64))\n" ++ "(trait (C a b) (cc ((p a) (q b)) -> i64))\n" ++ "(impl (C x y_z) (def cc ((p x) (q y_z)) -> i64 1))\n" ++ "(impl (C x_y z) (def cc ((p x_y) (q z)) -> i64 2))\n" ++ "(def main () (list (cc (x 1) (y_z 2)) (cc (x_y 1) (z 2))))\n"),
    Needle = "collide after erasure in cpp",
    AliasOk = xar_t15_test_diag_raises_all(AliasSrc, ["cpp"], Needle),
    LabelOk = xar_t15_test_diag_raises_all(LabelSrc, ["cpp"], Needle),
    xar_st_report(
        "t15-cpp-collisions",
        case al_truthy(AliasOk) of true -> LabelOk; false -> nil end,
        xar_st_m_flags(("int-alias")(AliasOk), ("witness-label")(LabelOk))
    ).

%% Compile and execute a C++ constraint using a module-qualified associated type and method.
% local
% !caps: (!io !fs !exec)
% -spec xar_t15_test_cpp_qualified_projection(any()) -> boolean().
xar_t15_test_cpp_qualified_projection(Td) ->
    Src = ("(module sq (export Seq hd Elem)\n" ++ "  (trait (Seq c) (:type Elem) (hd ((xs c)) -> Elem))\n" ++ "  (impl (Seq i64) (:type Elem i64) (def hd ((xs i64)) -> i64 3)))\n" ++ "(import sq)\n" ++ "(def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/hd xs))\n" ++ "(import sq :as s)\n" ++ "(def (from-alias c :where (s/Seq c) (= (s/Elem c) i64)) ((xs c)) -> i64 (s/hd xs))\n"),
    Code = xar_t15_test_render(Src, "cpp"),
    TextOk = xar_has_all(Code, "std::same_as<typename sq::Seq<C>::Elem, int64_t>", "return sq::Seq<C>::hd(xs);"),
    RunOk = xar_st_run_cpp_one(
        Td,
        "t15_cpp_qualified_projection",
        Code,
        "#include <iostream>\nint main() { std::cout << g(int64_t{1}) << '|' << from_alias(int64_t{2}) << '\\n'; }",
        "3|3"
    ),
    xar_st_report(
        "t15-cpp-qualified-projection",
        case al_truthy(TextOk) of true -> RunOk; false -> nil end,
        xar_st_m_flags(("text")(TextOk), ("cpp")(RunOk))
    ).

%% Run Wave-T15 renderer self-tests, including the merge-review regressions.
% !caps: (!io !fs !exec !try)
% -spec xar_t15_test_run(any()) -> boolean().
xar_t15_test_run(Td) ->
    Ok1 = xar_t15_test_conv_run(Td),
    Ok2 = xar_t15_test_seq_run(Td),
    Ok3 = xar_t15_test_param_run(Td),
    Ok4 = xar_t15_test_rec_run(Td),
    Ok5 = xar_t15_test_diag_run(),
    Ok6 = xar_t15_test_record_calls(),
    Ok7 = xar_t15_test_cpp_collisions(),
    Ok8 = xar_t15_test_cpp_qualified_projection(Td),
    case al_truthy(Ok1) of
        true ->
            case al_truthy(Ok2) of
                true ->
                    case al_truthy(Ok3) of
                        true ->
                            case al_truthy(Ok4) of
                                true ->
                                    case al_truthy(Ok5) of
                                        true ->
                                            case al_truthy(Ok6) of
                                                true ->
                                                    case al_truthy(Ok7) of true -> Ok8; false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

