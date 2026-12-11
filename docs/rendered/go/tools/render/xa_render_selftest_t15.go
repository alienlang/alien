// [Alien pure view (go) | 36 fns, 0 structs | 18 effectful]
// effects: sys-exec=7
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Render Alien source to one target, returning the rendered text or empty string on parse error.
// local
func xarT15TestRender(src string, lang string) string {
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return ""
	} else {
		forms := alTail(pres)
		if alEqual(lang, "compact-src") {
			return xarStMRcmpSrc(src, forms, map[any]any{})
		} else if alEqual(lang, "compact-ast") {
			return xarStMRcmp(forms, "", map[any]any{})
		} else {
			return xarStMRs(src, forms, lang, nil)
		}
	}
}

// Render Alien source inside `xa-try` so diagnostic tests can assert fail-closed error messages.
// local
// !caps: !try
func xarT15TestTryRender(src string, lang string) (any, any) {
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return nil, alTail(pres)
	} else {
		forms := alTail(pres)
		tr := xaTry(
			func() any {
				if alEqual(lang, "compact") {
					return xarStMRcmpSrc(src, forms, map[any]any{})
				} else {
					return xarStMRs(src, forms, lang, nil)
				}
			},
		)
		if (vecp(tr) && alEq(alAt(tr, 0), alSym("ok"))) {
			return true, alStr(alAt(tr, 1))
		} else {
			return nil, alStr(func() any { if vecp(tr) { return alAt(tr, 1) }; return tr }())
		}
	}
}

// Check that every needle substring appears in `hay`.
// local
func xarT15TestHasList(hay string, needles any) bool {
	if (needles == nil) {
		return true
	} else if alTruthy(xarStrContainsP(hay, alHead(needles))) {
		return xarT15TestHasList(hay, alTail(needles))
	} else {
		return nil
	}
}

// Confirm that internal Wave-T15 resolution markers never leak into target code.
// local
func xarT15TestNoMarkersP(out string) bool {
	return ((alLen(out) > 0) && alTruthy(xarStMHasNone(out, "__xar_t15_call", "__xar_t15_generic")))
}

// Type-check rendered TypeScript with `tsc --noEmit --strict` when installed, else emit `[SKIP]`.
// local
// !caps: (!io !fs !exec)
func xarT15TestCheckTsc(td any, stem string, ts string) (any, any) {
	tsc := xarWhichCached("tsc", td)
	if alEqual(tsc, "") {
		xarSkip("tsc", alCat(stem, " tsc --noEmit --strict"), alCat(td, "/x"))
		return true, "SKIPPED"
	} else {
		tp := xarPathJoin(td, alCat(stem, "_strict.ts"))
		_w := writeFile(tp, ts)
		r := sysExec([]any{tsc, "--noEmit", "--strict", "--target", "ES2022", "--module", "ES2022", tp}, "")
		err := xarTrim(alCat(nth(1, r), " ", nth(2, r)))
		xarSafeUnlink(tp)
		if (alHead(r) == 0) {
			return true, ""
		} else {
			print(alCat("  ", stem, " tsc: ", err))
			return nil, err
		}
	}
}

// Compile and execute a rendered Rust file with an optional prelude and `main` tail under `rustc`.
// local
// !caps: (!io !fs !exec)
func xarT15TestRunRust(td any, stem string, hdr string, rs string, tail string, want string) bool {
	rc := xarWhichCached("rustc", td)
	if alEqual(rc, "") {
		xarSkip("rustc", alCat(stem, " rust run"), alCat(td, "/x"))
		return true
	} else {
		src := xarPathJoin(td, alCat(stem, ".rs"))
		exe := xarPathJoin(td, alCat(stem, "_bin"))
		full := alCat(func() any { if (alLen(hdr) > 0) { return alCat(hdr, "\n") }; return "" }(), rs, "\n", tail, "\n")
		_w := writeFile(src, full)
		cr := sysExec([]any{rc, "--edition=2021", "-o", exe, src}, "")
		xarSafeUnlink(src)
		if (!(alHead(cr) == 0)) {
			print(alCat("  ", stem, " rustc: ", xarTrim(nth(2, cr))))
			return nil
		} else {
			rr := sysExec([]any{exe}, "")
			xarSafeUnlink(exe)
			return ((alHead(rr) == 0) && alEqual(xarTrim(alHead(alTail(rr))), want))
		}
	}
}

// Build, vet, and execute a rendered Go view alongside a separate `main` driver file in an offline module.
// local
// !caps: (!io !fs !exec)
func xarT15TestRunGo(td any, tag string, goSrc string, driverBody string, want string) bool {
	gob := xarWhichCached("go", alCat(td, "/x"))
	if alEqual(gob, "") {
		xarSkip("go", alCat(tag, " go build+run"), alCat(td, "/x"))
		return true
	} else {
		dir := xarPathJoin(td, alCat(tag, "_go"))
		_mk := sysMkdir(dir)
		pkgLine := "package alien\n"
		pos := stringFind(goSrc, pkgLine, 0)
		view := func() any { if (pos >= 0) { return alCat(alSub(goSrc, 0, pos), "package main\n", alSub(goSrc, alWrap((pos + alLen(pkgLine))), alLen(goSrc))) }; return goSrc }()
		drv := alCat("package main\nimport \"fmt\"\nfunc main() {\n", driverBody, "\n}\n")
		_m := writeFile(xarPathJoin(dir, "go.mod"), alCat("module ", tag, "\n\ngo 1.21\n"))
		_v := writeFile(xarPathJoin(dir, "view.go"), view)
		_d := writeFile(xarPathJoin(dir, "driver_main.go"), drv)
		sh := "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" vet ./... && \"$1\" build -o run_bin ./... && ./run_bin"
		r := sysExec([]any{"/bin/sh", "-c", sh, "_", gob, dir}, "")
		sysExec([]any{"/bin/rm", "-rf", "--", dir}, "")
		if ((alHead(r) == 0) && alEqual(xarTrim(alHead(alTail(r))), want)) {
			return true
		} else {
			print(alCat("  ", tag, " go run: rc=", alStr(alHead(r)), " out=", xarTrim(alHead(alTail(r))), " err=", xarTrim(nth(2, r))))
			return nil
		}
	}
}

// Run optional `swiftc -parse` syntax validation, emitting `[SKIP]` when `swiftc` is absent.
// local
// !caps: (!io !fs !exec)
func xarT15TestSwiftTool(td any, stem string, code string) bool {
	swb := xarWhichCached("swiftc", td)
	if alEqual(swb, "") {
		xarSkip("swiftc", alCat(stem, " swift syntax check"), alCat(td, "/x"))
		return true
	} else {
		p := xarPathJoin(td, alCat(stem, ".swift"))
		_w := writeFile(p, code)
		r := sysExec([]any{swb, "-parse", p}, "")
		xarSafeUnlink(p)
		return (alHead(r) == 0)
	}
}

// Run optional `kotlinc` syntax validation, emitting `[SKIP]` when `kotlinc` is absent.
// local
// !caps: (!io !fs !exec)
func xarT15TestKotlinTool(td any, stem string, code string) bool {
	ktb := xarWhichCached("kotlinc", td)
	if alEqual(ktb, "") {
		xarSkip("kotlinc", alCat(stem, " kotlin syntax check"), alCat(td, "/x"))
		return true
	} else {
		p := xarPathJoin(td, alCat(stem, ".kt"))
		jar := xarPathJoin(td, alCat(stem, ".jar"))
		_w := writeFile(p, code)
		r := sysExec([]any{ktb, p, "-d", jar}, "")
		xarSafeUnlink(p)
		xarSafeUnlink(jar)
		return (alHead(r) == 0)
	}
}

// Verify Swift and Kotlin delimiter balance, determinism, target needles, clean markers, and optional compilers.
// local
// !caps: (!io !fs !exec)
func xarT15TestCheckSk(td any, stem string, src string, swNeedles any, ktNeedles any) any {
	sw1 := xarT15TestRender(src, "swift")
	sw2 := xarT15TestRender(src, "swift")
	kt1 := xarT15TestRender(src, "kotlin")
	kt2 := xarT15TestRender(src, "kotlin")
	swDet := alEqual(sw1, sw2)
	ktDet := alEqual(kt1, kt2)
	swBal := xarStSkBalancedP(sw1)
	ktBal := xarStSkBalancedP(kt1)
	swTxt := alAnd(xarT15TestNoMarkersP(sw1), func() any { return xarT15TestHasList(sw1, swNeedles) })
	ktTxt := alAnd(xarT15TestNoMarkersP(kt1), func() any { return xarT15TestHasList(kt1, ktNeedles) })
	swTool := xarT15TestSwiftTool(td, stem, sw1)
	ktTool := xarT15TestKotlinTool(td, stem, kt1)
	ok := alAnd(
		swDet,
		func() any {
			return alAnd(
				ktDet,
				func() any {
					return alAnd(
						swBal,
						func() any {
							return alAnd(
								ktBal,
								func() any {
									return alAnd(
										swTxt,
										func() any {
											return alAnd(ktTxt, func() any { return alAnd(swTool, func() any { return ktTool }) })
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	return []any{
		ok,
		alCat(" sk:", xarStMFlags(
			"sw-d"(swDet),
			"sw-b"(swBal),
			"sw-t"(swTxt),
			"sw-c"(swTool),
			"kt-d"(ktDet),
			"kt-b"(ktBal),
			"kt-t"(ktTxt),
			"kt-c"(ktTool),
		)),
	}
}

// Verify both source-preserving and AST compact views preserve Wave-T15 forms and re-parse cleanly.
// local
func xarT15TestCheckCompact(src string, srcNeedles any, astNeedles any) bool {
	cs := xarT15TestRender(src, "compact-src")
	ca := xarT15TestRender(src, "compact-ast")
	ps := xarParseLisp(cs)
	pa := xarParseLisp(ca)
	return ((!(alHead(ps) == nil)) &&
		(!(alHead(pa) == nil)) &&
		alTruthy(xarT15TestHasList(cs, srcNeedles)) &&
		alTruthy(xarT15TestHasList(ca, astNeedles)))
}

// Core two-result Convert fixture with three concrete impls (including def-) and return-only resolution contexts.
// local
func xarT15TestConvSrc() string {
	return alCat("(trait (Convert a b)\n", "  (convert ((x a)) -> b))\n", "(impl (Convert i64 str)\n", "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n", "(impl (Convert i64 f64)\n", "  (def convert ((x i64)) -> f64 (if (= x 42) 42.5 1.5)))\n", "(impl (Convert i64 bool)\n", "  (def- convert ((x i64)) -> bool (= x 42)))\n", "(def conv-str ((n i64)) -> str (convert n))\n", "(def conv-f64 ((n i64)) -> f64 (convert n))\n", "(def conv-bool ((n i64)) -> bool (convert n))\n", "(def conv-let ((n i64)) -> str (let (((s str) (convert n))) s))\n", "(def recv-str ((x str)) -> str x)\n", "(def conv-arg ((n i64)) -> str (recv-str (convert n)))\n", "(def conv-lam () -> (fn (i64) str) (lambda ((x i64)) -> str (convert x)))\n", "(def conv-bind ((n i64)) -> str\n", "  (bind ((s str) (b bool)) (values (convert n) (convert n))\n", "    (if b s (str \"no\"))))\n")
}

// Check multi-parameter Convert rendering idioms and marker erasure across the 7 compiled/interpreted targets.
// local
func xarT15TestConvTextOk(py string, js string, ts string, rs string, go_ string, erl string, cpp string) bool {
	return (alTruthy(xarT15TestNoMarkersP(py)) &&
		alTruthy(xarT15TestNoMarkersP(js)) &&
		alTruthy(xarT15TestNoMarkersP(ts)) &&
		alTruthy(xarT15TestNoMarkersP(rs)) &&
		alTruthy(xarT15TestNoMarkersP(go_)) &&
		alTruthy(xarT15TestNoMarkersP(erl)) &&
		alTruthy(xarT15TestNoMarkersP(cpp)) &&
		alTruthy(xarHasAll(py, "Protocol", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool")) &&
		alTruthy(xarHasAll(js, "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool")) &&
		alTruthy(xarHasAll(ts, "interface Convert", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool")) &&
		alTruthy(xarHasAll(
			rs,
			"pub trait Convert",
			"impl Convert<String> for i64",
			"impl Convert<f64> for i64",
			"impl Convert<bool> for i64",
		)) &&
		alTruthy(xarHasAll(go_, "type Convert[", "interface")) &&
		alTruthy(xarHasAll(erl, "convert_i64_str", "convert_i64_f64", "convert_i64_bool")) &&
		alTruthy(xarHasAll(
			cpp,
			"struct Convert",
			"template <>",
			"Convert<int64_t, std::string>",
			"Convert<int64_t, double>",
			"Convert<int64_t, bool>",
		)))
}

// Build the Rust main driver exercising all Convert impls and return-only call sites.
// local
func xarT15TestConvRsTail() string {
	return alCat("fn main() {\n", "    let b1 = if conv_bool(42) { 1 } else { 0 };\n", "    let b0 = if conv_bool(7) { 1 } else { 0 };\n", "    println!(\"{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}\",\n", "        conv_str(42), conv_str(7), conv_f64(42), conv_f64(7), b1, b0,\n", "        conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7));\n", "}\n")
}

// Build the Go driver body exercising all Convert impls and return-only call sites.
// local
func xarT15TestConvGoBody() string {
	return alCat("b2i := func(b bool) int { if b { return 1 }; return 0 }\n", "fmt.Printf(\"%s|%s|%.1f|%.1f|%d|%d|%s|%s|%s|%s|%s\\n\",\n", "  convStr(42), convStr(7), convF64(42), convF64(7), b2i(convBool(42)), b2i(convBool(7)),\n", "  convLet(42), convArg(42), convLam()(42), convBind(42), convBind(7))")
}

// Build the C++20 main driver exercising all Convert impls and return-only call sites.
// local
func xarT15TestConvCppTail() string {
	return alCat("#include <iostream>\n", "int main() {\n", "  std::cout << conv_str(42) << \"|\" << conv_str(7) << \"|\" << conv_f64(42) << \"|\" << conv_f64(7)\n", "            << \"|\" << (conv_bool(42) ? 1 : 0) << \"|\" << (conv_bool(7) ? 1 : 0)\n", "            << \"|\" << conv_let(42) << \"|\" << conv_arg(42) << \"|\" << conv_lam()(42)\n", "            << \"|\" << conv_bind(42) << \"|\" << conv_bind(7) << \"\\n\";\n", "  return 0;\n", "}\n")
}

// Self-test: two-result Convert (i64 -> str, f64, bool) across all 10 targets with live execution.
// local
// !caps: (!io !fs !exec)
func xarT15TestConvRun(td any) bool {
	src := xarT15TestConvSrc()
	want := "42|other|42.5|1.5|1|0|42|42|42|42|no"
	py := xarT15TestRender(src, "py")
	js := xarT15TestRender(src, "js")
	ts := xarT15TestRender(src, "ts")
	rs := xarT15TestRender(src, "rust")
	go_ := xarT15TestRender(src, "go")
	erl := xarT15TestRender(src, "erl")
	cpp := xarT15TestRender(src, "cpp")
	pyDrv := "print('|'.join([conv_str(42), conv_str(7), str(conv_f64(42)), str(conv_f64(7)), str(1 if conv_bool(42) else 0), str(1 if conv_bool(7) else 0), conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7)]))"
	jsDrv := "console.log([convStr(42n), convStr(7n), String(convF64(42n)), String(convF64(7n)), convBool(42n)?'1':'0', convBool(7n)?'1':'0', convLet(42n), convArg(42n), convLam()(42n), convBind(42n), convBind(7n)].join('|'));"
	erlExpr := "{alien_mod:conv_str(42), alien_mod:conv_str(7), alien_mod:conv_f64(42), alien_mod:conv_f64(7), alien_mod:conv_bool(42), alien_mod:conv_bool(7), alien_mod:conv_let(42), alien_mod:conv_arg(42), (alien_mod:conv_lam())(42), alien_mod:conv_bind(42), alien_mod:conv_bind(7)}"
	okPy := xarStRunPy(td, "t15-conv-py", py, pyDrv, want)
	okJs := xarStRunJs(td, "t15-conv-js", js, jsDrv, want)
	okTs := xarStRunTs(td, "t15_conv_ts", ts, jsDrv, want)
	okRs := xarT15TestRunRust(td, "t15_conv_rs", "", rs, xarT15TestConvRsTail(), want)
	okGo := xarT15TestRunGo(td, "t15conv", go_, xarT15TestConvGoBody(), want)
	okErl := xarStRunErl(
		td,
		"t15-conv-erl",
		erl,
		erlExpr,
		"{\"42\",\"other\",42.5,1.5,true,false,\"42\",\"42\",\"42\",\"42\",\"no\"}",
	)
	okCpp := xarStRunCppOne(td, "t15_conv_cpp", cpp, xarT15TestConvCppTail(), want)
	txt := xarT15TestConvTextOk(py, js, ts, rs, go_, erl, cpp)
	sk := xarT15TestCheckSk(
		td,
		"t15_conv",
		src,
		[]any{"protocol Convert", "associatedtype", "Convert_i64_str"},
		[]any{"interface Convert", "ConvertI64Str"},
	)
	cmp := xarT15TestCheckCompact(
		src,
		[]any{
			"(trait (Convert a b)",
			"(impl (Convert i64 str)",
			"(impl (Convert i64 f64)",
			"(impl (Convert i64 bool)",
			"(def- convert",
		},
		[]any{
			"(trait (convert a b)",
			"(impl (convert i64 str)",
			"(impl (convert i64 f64)",
			"(impl (convert i64 bool)",
		},
	)
	okTsc, tscErr := xarT15TestCheckTsc(td, "t15_conv", ts)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okTs,
						func() any {
							return alAnd(
								okTsc,
								func() any {
									return alAnd(
										okRs,
										func() any {
											return alAnd(
												okGo,
												func() any {
													return alAnd(
														okErl,
														func() any {
															return alAnd(
																okCpp,
																func() any {
																	return alAnd(txt, func() any { return alAnd(alAt(sk, 0), func() any { return cmp }) })
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	return xarStReport(
		"t15-two-result-convert",
		ok,
		func() any {
			if alTruthy(ok) {
				return "two-result Convert (i64->str/f64/bool, return/let/arg/lambda/bind) across all 10 targets + live py/js/ts/rust/go/erl/cpp ok"
			} else {
				return alCat(xarStMFlags(
					"py"(okPy),
					"js"(okJs),
					"ts"(okTs),
					"rs"(okRs),
					"go"(okGo),
					"erl"(okErl),
					"cpp"(okCpp),
					"txt"(txt),
					"cmp"(cmp),
				), " tsc=", xarOkstr(okTsc, tscErr), alAt(sk, 1))
			}
		}(),
	)
}

// Associated-type Seq/Elem fixture with two concrete impls, :where projection, and equality constraint.
// local
func xarT15TestSeqSrc() string {
	return alCat("(trait (Seq c)\n", "  (:type Elem)\n", "  (seq-head ((xs c) (d Elem)) -> Elem)\n", "  (seq-len ((xs c)) -> i64))\n", "(impl (Seq str)\n", "  (:type Elem i64)\n", "  (def seq-head ((xs str) (d i64)) -> i64 (if (equal xs \"\") d (int (len xs))))\n", "  (def seq-len ((xs str)) -> i64 (int (len xs))))\n", "(impl (Seq i64)\n", "  (:type Elem str)\n", "  (def seq-head ((xs i64) (d str)) -> str (if (= xs 0) d (str \"nz\")))\n", "  (def seq-len ((xs i64)) -> i64 xs))\n", "(def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c)\n", "  (seq-head xs d))\n", "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64\n", "  (+ (seq-head xs 0) (seq-len xs)))\n", "(def use-str-head () -> i64 (seq-head \"abc\" 9))\n", "(def use-empty-head () -> i64 (seq-head \"\" 9))\n", "(def use-i64-head () -> str (seq-head 5 (str \"z\")))\n", "(def use-first-or () -> i64 (first-or \"abcd\" 0))\n", "(def use-sum-seq () -> i64 (sum-seq \"abc\"))\n")
}

// Check associated-type Seq/Elem rendering idioms and marker erasure across the 7 core code targets.
// local
func xarT15TestSeqTextOk(py string, js string, ts string, rs string, go_ string, erl string, cpp string) bool {
	return (alTruthy(xarT15TestNoMarkersP(py)) &&
		alTruthy(xarT15TestNoMarkersP(js)) &&
		alTruthy(xarT15TestNoMarkersP(ts)) &&
		alTruthy(xarT15TestNoMarkersP(rs)) &&
		alTruthy(xarT15TestNoMarkersP(go_)) &&
		alTruthy(xarT15TestNoMarkersP(erl)) &&
		alTruthy(xarT15TestNoMarkersP(cpp)) &&
		alTruthy(xarHasAll(py, "Seq", "Elem", "Seq_str", "Seq_i64")) &&
		alTruthy(xarHasAll(js, "Seq_str", "Seq_i64")) &&
		alTruthy(xarHasAll(ts, "interface Seq", "Seq_str", "Seq_i64")) &&
		alTruthy(xarHasAll(
			rs,
			"pub trait Seq",
			"type Elem;",
			"type Elem = i64;",
			"type Elem = String;",
			"<C as Seq>::Elem",
		)) &&
		alTruthy(xarHasAll(go_, "type Seq[", "interface")) &&
		alTruthy(xarHasAll(erl, "seq_head_str", "seq_head_i64", "Elem")) &&
		alTruthy(xarHasAll(cpp, "struct Seq", "using Elem = int64_t;", "using Elem = std::string;")))
}

// Self-test: associated types Seq/Elem and :where constraints across all 10 targets with live execution.
// local
// !caps: (!io !fs !exec)
func xarT15TestSeqRun(td any) bool {
	src := xarT15TestSeqSrc()
	want := "3|9|nz|4|6"
	py := xarT15TestRender(src, "py")
	js := xarT15TestRender(src, "js")
	ts := xarT15TestRender(src, "ts")
	rs := xarT15TestRender(src, "rust")
	go_ := xarT15TestRender(src, "go")
	erl := xarT15TestRender(src, "erl")
	cpp := xarT15TestRender(src, "cpp")
	pyDrv := "print('|'.join([str(use_str_head()), str(use_empty_head()), use_i64_head(), str(use_first_or()), str(use_sum_seq())]))"
	jsDrv := "console.log([String(useStrHead()), String(useEmptyHead()), useI64Head(), String(useFirstOr()), String(useSumSeq())].join('|'));"
	rsTail := "fn main() { println!(\"{}|{}|{}|{}|{}\", use_str_head(), use_empty_head(), use_i64_head(), use_first_or(), use_sum_seq()); }"
	goBody := "fmt.Printf(\"%d|%d|%s|%d|%d\\n\", useStrHead(), useEmptyHead(), useI64Head(), useFirstOr(), useSumSeq())"
	cppTail := "#include <iostream>\nint main() { std::cout << use_str_head() << \"|\" << use_empty_head() << \"|\" << use_i64_head() << \"|\" << use_first_or() << \"|\" << use_sum_seq() << \"\\n\"; return 0; }"
	erlExpr := "{alien_mod:use_str_head(), alien_mod:use_empty_head(), alien_mod:use_i64_head(), alien_mod:use_first_or(), alien_mod:use_sum_seq()}"
	okPy := xarStRunPy(td, "t15-seq-py", py, pyDrv, want)
	okJs := xarStRunJs(td, "t15-seq-js", js, jsDrv, want)
	okTs := xarStRunTs(td, "t15_seq_ts", ts, jsDrv, want)
	okRs := xarT15TestRunRust(td, "t15_seq_rs", "", rs, rsTail, want)
	okGo := xarT15TestRunGo(td, "t15seq", go_, goBody, want)
	okErl := xarStRunErl(td, "t15-seq-erl", erl, erlExpr, "{3,9,\"nz\",4,6}")
	okCpp := xarStRunCppOne(td, "t15_seq_cpp", cpp, cppTail, want)
	txt := xarT15TestSeqTextOk(py, js, ts, rs, go_, erl, cpp)
	sk := xarT15TestCheckSk(
		td,
		"t15_seq",
		src,
		[]any{"protocol Seq", "associatedtype Elem", "Seq_str"},
		[]any{"interface Seq", "SeqStr"},
	)
	cmp := xarT15TestCheckCompact(
		src,
		[]any{
			"(trait (Seq c)",
			"(:type Elem)",
			"(:type Elem i64)",
			"(:type Elem str)",
			":where (Seq c)",
			"(= (Elem c) i64)",
			"(Elem c)",
		},
		[]any{
			"(trait (seq c)",
			"(:type elem)",
			"(:type elem i64)",
			"(:type elem str)",
			":where (seq c)",
			"(= (elem c) i64)",
		},
	)
	okTsc, tscErr := xarT15TestCheckTsc(td, "t15_seq", ts)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okTs,
						func() any {
							return alAnd(
								okTsc,
								func() any {
									return alAnd(
										okRs,
										func() any {
											return alAnd(
												okGo,
												func() any {
													return alAnd(
														okErl,
														func() any {
															return alAnd(
																okCpp,
																func() any {
																	return alAnd(txt, func() any { return alAnd(alAt(sk, 0), func() any { return cmp }) })
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	return xarStReport(
		"t15-assoc-seq-where",
		ok,
		func() any {
			if alTruthy(ok) {
				return "associated Seq/Elem + :where + equality constraint across all 10 targets + live py/js/ts/rust/go/erl/cpp ok"
			} else {
				return alCat(xarStMFlags(
					"py"(okPy),
					"js"(okJs),
					"ts"(okTs),
					"rs"(okRs),
					"go"(okGo),
					"erl"(okErl),
					"cpp"(okCpp),
					"txt"(txt),
					"cmp"(cmp),
				), " tsc=", xarOkstr(okTsc, tscErr), alAt(sk, 1))
			}
		}(),
	)
}

// Parameterized multi-parameter impl and constructor expected-type fixture kept separate for attribution.
// local
func xarT15TestParamSrc() string {
	return alCat("(trait (Show a)\n", "  (shw ((v a)) -> str))\n", "(impl (Show i64)\n", "  (def shw ((v i64)) -> str (if (= v 1) (str \"1\") (str \"n\"))))\n", "(impl (Show str)\n", "  (def shw ((v str)) -> str v))\n", "(trait (Convert a b)\n", "  (convert ((x a)) -> b))\n", "(impl (Convert i64 str)\n", "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n", "(impl (Convert i64 bool)\n", "  (def- convert ((x i64)) -> bool (= x 42)))\n", "(impl ((a Show) (b Show)) (Convert (pair a b) str)\n", "  (def convert ((x (pair a b))) -> str (cat (shw (car x)) (cat \",\" (shw (cdr x))))))\n", "(def (to-str a :where (Convert a str)) ((x a)) -> str (convert x))\n", "(def (to-bool a :where (Convert a bool)) ((x a)) -> bool (convert x))\n", "(def (to-pair a b :where (Convert a b)) ((x a)) -> (pair a b) (cons x (convert x)))\n", "(def conv-ctor () -> (pair i64 bool) (cons 1 (convert 42)))\n", "(def use-pair-bool () -> (pair i64 bool) (to-pair 42))\n", "(def use-to-str () -> str (to-str 42))\n", "(def use-to-bool () -> bool (to-bool 42))\n")
}

// Self-test: parameterized (Convert (pair a b) str), :where generic, and cons expected-type across 10 targets.
// local
// !caps: (!io !fs !exec)
func xarT15TestParamRun(td any) bool {
	src := xarT15TestParamSrc()
	py := xarT15TestRender(src, "py")
	js := xarT15TestRender(src, "js")
	ts := xarT15TestRender(src, "ts")
	rs := xarT15TestRender(src, "rust")
	go_ := xarT15TestRender(src, "go")
	erl := xarT15TestRender(src, "erl")
	cpp := xarT15TestRender(src, "cpp")
	noM := alAnd(
		xarT15TestNoMarkersP(py),
		func() any {
			return alAnd(
				xarT15TestNoMarkersP(js),
				func() any {
					return alAnd(
						xarT15TestNoMarkersP(ts),
						func() any {
							return alAnd(
								xarT15TestNoMarkersP(rs),
								func() any {
									return alAnd(
										xarT15TestNoMarkersP(go_),
										func() any {
											return alAnd(xarT15TestNoMarkersP(erl), func() any { return xarT15TestNoMarkersP(cpp) })
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	okPy := xarStRunPy(td, "t15-param-py", py, "print(use_to_str())", "42")
	okJs := xarStRunJs(td, "t15-param-js", js, "console.log(useToStr());", "42")
	okTs := xarStRunTs(td, "t15_param_ts", ts, "console.log(useToStr());", "42")
	okErlLive := xarStRunErl(
		td,
		"t15-param-erl",
		erl,
		"{alien_mod:use_to_str(),alien_mod:use_to_bool(),alien_mod:use_pair_bool()}",
		"{\"42\",true,[42|true]}",
	)
	okRs := xarT15TestRunRust(
		td,
		"t15_param_rs",
		"",
		rs,
		"fn main() { println!(\"{}|{}\", use_to_str(), <(i64, String) as Convert<String>>::convert((1, String::from(\"b\")))); }\n",
		"42|1,b",
	)
	sk := xarT15TestCheckSk(
		td,
		"t15_param",
		src,
		[]any{"protocol Convert", "Convert_i64_str"},
		[]any{"interface Convert", "ConvertI64Str"},
	)
	cmp := xarT15TestCheckCompact(
		src,
		[]any{
			"(impl ((a Show) (b Show)) (Convert (pair a b) str)",
			":where (Convert a str)",
			"(cons 1 (convert 42))",
		},
		[]any{"(impl ((a show) (b show)) (convert (pair a b) str)", ":where (convert a str)"},
	)
	return xarStMWithVal(
		td,
		(goOk(goErr, "t15_param.go", go_, "go"))(
			erlOk(erlErr, "alien_mod.erl", erl, "erl"),
			cppOk(cppErr, "t15_param.cpp", cpp, "cpp"),
		),
		func() any {
			ok := alAnd(
				noM,
				func() any {
					return alAnd(
						okPy,
						func() any {
							return alAnd(
								okJs,
								func() any {
									return alAnd(
										okTs,
										func() any {
											return alAnd(
												okRs,
												func() any {
													return alAnd(
														okErlLive,
														func() any {
															return alAnd(
																goOk,
																func() any {
																	return alAnd(
																		erlOk,
																		func() any {
																			return alAnd(cppOk, func() any { return alAnd(alAt(sk, 0), func() any { return cmp }) })
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
			return xarStReport(
				"t15-param-impl-ctor",
				ok,
				func() any {
					if alTruthy(ok) {
						return "parameterized Convert (pair a b) str, :where generic, and cons want across all 10 targets + live py/js/ts/rust/erl ok"
					} else {
						return alCat(xarStMFlags(
							"nom"(noM),
							"py"(okPy),
							"js"(okJs),
							"ts"(okTs),
							"rs"(okRs),
							"erl-live"(okErlLive),
							"cmp"(cmp),
						), " ", xarStMOkstrs("go"(goOk, goErr), "erl"(erlOk, erlErr), "cpp"(cppOk, cppErr)), alAt(sk, 1))
					}
				}(),
			)
		}(),
	)
}

// Full typed structural record fixture exercising unsorted keys, optional absent, present nil, open numeric key, and !record.
// local
func xarT15TestRecSrc() string {
	return alCat("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n", "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n", "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n", "(def read-host ((c Cfg)) -> str (get c ':host))\n", "(def read-opt-timeout ((c Cfg)) -> (? i64) (get c ':timeout))\n", "(def read-opt-note ((c Cfg)) -> (? str) (get c ':note))\n", "(def read-timeout-or ((c Cfg)) -> i64 (get-or c ':timeout 5000))\n", "(def read-tls-or ((c Cfg)) -> (? bool) (get-or c ':tls t))\n", "(def read-note-or ((c Cfg)) -> (? str) (get-or c ':note \"fb\"))\n", "(def open-host ((m (record (:host str) &open))) -> str (get m ':host))\n", "(def (row-host r) ((m (record (:host str) &open r))) -> str (get m ':host))\n", "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n", "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n", "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n", "(def uniq-host ((c (!record (:host str) (:port i64)))) -> str (get c ':host))\n", "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n")
}

// Go and C++20 live-executable record fixture using universal map returns compatible with heterogeneous AlMap/map[any]any.
// local
func xarT15TestRecNativeSrc() string {
	return alCat("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n", "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n", "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n", "(def read-host ((c Cfg)) -> any (get c ':host))\n", "(def opt-timeout-nil-p ((c Cfg)) -> i64 (if (null (get c ':timeout)) 1 0))\n", "(def opt-note-nil-p ((c Cfg)) -> i64 (if (null (get c ':note)) 1 0))\n", "(def read-timeout-or ((c Cfg)) -> any (get-or c ':timeout 5000))\n", "(def tls-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':tls t)) 1 0))\n", "(def note-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':note \"fb\")) 1 0))\n", "(def open-host ((m (record (:host str) &open))) -> any (get m ':host))\n", "(def (row-host r) ((m (record (:host str) &open r))) -> any (get m ':host))\n", "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n", "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n", "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n", "(def uniq-host ((c (!record (:host str) (:port i64)))) -> any (get c ':host))\n", "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n")
}

// Rust live-executable record signature fixture checking closed, open, row-polymorphic, and !record types.
// local
func xarT15TestRecRsSrc() string {
	return alCat("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n", "(def keep-cfg ((c Cfg)) -> Cfg c)\n", "(def keep-open ((m (record (:host str) &open))) -> (record (:host str) &open) m)\n", "(def (keep-row r) ((m (record (:host str) &open r))) -> (record (:host str) &open r) m)\n", "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n")
}

// Check canonical record type spellings and annotations across the 7 core code targets.
// local
func xarT15TestRecTextOk(py string, js string, ts string, rs string, go_ string, erl string, cpp string) bool {
	return (alTruthy(xarT15TestNoMarkersP(py)) &&
		alTruthy(xarT15TestNoMarkersP(js)) &&
		alTruthy(xarT15TestNoMarkersP(ts)) &&
		alTruthy(xarT15TestNoMarkersP(rs)) &&
		alTruthy(xarT15TestNoMarkersP(go_)) &&
		alTruthy(xarT15TestNoMarkersP(erl)) &&
		alTruthy(xarT15TestNoMarkersP(cpp)) &&
		alTruthy(xarHasAll(
			py,
			"Annotated[dict[_AlSym, Any], \"record :host",
			":timeout",
			"Annotated[dict[Any, Any], \"record :host",
			"open",
			"@unique",
		)) &&
		alTruthy(xarHasAll(js, "Map<symbol, *>", "@unique")) &&
		alTruthy(xarHasAll(
			ts,
			"AlRecord<{ \":host\": string; \":note\"?: string | null; \":port\": bigint; \":timeout\"?: bigint | null; \":tls\": boolean | null }>",
			"ReadonlyMap<unknown, unknown>",
			"/** @unique */",
		)) &&
		alTruthy(xarHasAll(rs, "HashMap<Val, Val> /* record {:host: String", "/* record {:host: String} open */")) &&
		alTruthy(xarHasAll(go_, "map[any]any /* record {:host string", "/* record {:host string} open */")) &&
		alTruthy(xarHasAll(erl, "#{':host' := string()", "':timeout' => integer()", "_ => term()")) &&
		alTruthy(xarHasAll(cpp, "AlMap /* record {:host: std::string", "/* record {:host: std::string} open */")))
}

// Build the Rust driver exercising closed, open (with numeric key), row-polymorphic, and unique records.
// local
func xarT15TestRecRsTail() string {
	return alCat("fn main() {\n", "    let mut c = HashMap::new();\n", "    c.insert(Val::Sym(\":host\"), Val::Str(\"127.0.0.1\"));\n", "    c.insert(Val::Sym(\":port\"), Val::Int(8080));\n", "    c.insert(Val::Sym(\":tls\"), Val::Nil);\n", "    let mut o = HashMap::new();\n", "    o.insert(Val::Sym(\":host\"), Val::Str(\"srv\"));\n", "    o.insert(Val::Int(99), Val::Str(\"extra\"));\n", "    let mut u = HashMap::new();\n", "    u.insert(Val::Sym(\":host\"), Val::Str(\"u\"));\n", "    u.insert(Val::Sym(\":port\"), Val::Int(9000));\n", "    let c2 = keep_cfg(c);\n", "    let o2 = keep_open(o.clone());\n", "    let r2 = keep_row(o);\n", "    let u2 = keep_uniq(u);\n", "    println!(\"{}|{}|{}|{}\", c2.len(), o2.len(), r2.len(), u2.len());\n", "}\n")
}

// Build the C++20 main driver verifying optional absent, present nil, get-or presence, open numeric key, and !record.
// local
func xarT15TestRecCppTail() string {
	return alCat("#include <iostream>\n", "int main() {\n", "  auto a = mk_absent();\n", "  auto b = mk_present();\n", "  auto o = mk_open();\n", "  auto u = keep_uniq(mk_uniq());\n", "  std::cout << static_cast<std::string>(read_host(a))\n", "            << \"|\" << opt_timeout_nil_p(a) << \"|\" << opt_note_nil_p(b)\n", "            << \"|\" << static_cast<int64_t>(read_timeout_or(a))\n", "            << \"|\" << static_cast<int64_t>(read_timeout_or(b))\n", "            << \"|\" << tls_or_nil_p(a) << \"|\" << note_or_nil_p(b)\n", "            << \"|\" << static_cast<std::string>(open_host(o))\n", "            << \"|\" << static_cast<std::string>(row_host(o))\n", "            << \"|\" << static_cast<std::string>(read_open_num(o))\n", "            << \"|\" << static_cast<std::string>(uniq_host(u)) << \"\\n\";\n", "  return 0;\n", "}\n")
}

// Run the Python, JS, TS (Node + optional strict tsc), and Erlang live record checks.
// local
// !caps: (!io !fs !exec)
func xarT15TestRecDyn(td any, py string, js string, ts string, erl string) any {
	pyDrv := alCat("a = mk_absent(); b = mk_present(); o = mk_open(); u = keep_uniq(mk_uniq())\n", "print('|'.join([read_host(a), str(read_opt_timeout(a) is None), str(read_opt_note(b) is None), ", "str(read_timeout_or(a)), str(read_timeout_or(b)), str(read_tls_or(a) is None), str(read_note_or(b) is None), ", "open_host(o), row_host(o), str(read_open_num(o)), uniq_host(u)]))")
	jsDrv := alCat("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n", "console.log([readHost(a), String(readOptTimeout(a) == null), String(readOptNote(b) === null), ", "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), ", "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));")
	tsDrv := alCat("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n", "console.log([readHost(a), String(readOptTimeout(a) === null), String(readOptNote(b) === null), ", "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), ", "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));")
	erlExpr := alCat("begin A = alien_mod:mk_absent(), B = alien_mod:mk_present(), O = alien_mod:mk_open(), U = alien_mod:keep_uniq(alien_mod:mk_uniq()), ", "{alien_mod:read_host(A), alien_mod:read_opt_timeout(A), alien_mod:read_opt_note(B), ", "alien_mod:read_timeout_or(A), alien_mod:read_timeout_or(B), alien_mod:read_tls_or(A), alien_mod:read_note_or(B), ", "alien_mod:open_host(O), alien_mod:row_host(O), alien_mod:read_open_num(O), alien_mod:uniq_host(U)} end")
	okPy := xarStRunPy(
		td,
		"t15-rec-py",
		py,
		pyDrv,
		"127.0.0.1|True|True|5000|250|True|True|srv|srv|extra|u",
	)
	okJs := xarStRunJs(
		td,
		"t15-rec-js",
		js,
		jsDrv,
		"127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u",
	)
	okTs := xarStRunTs(
		td,
		"t15_rec_ts",
		ts,
		tsDrv,
		"127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u",
	)
	okErl := xarStRunErl(
		td,
		"t15-rec-erl",
		erl,
		erlExpr,
		"{\"127.0.0.1\",nil,nil,5000,250,nil,nil,\"srv\",\"srv\",\"extra\",\"u\"}",
	)
	okTsc, tscErr := xarT15TestCheckTsc(td, "t15_rec", ts)
	return []any{
		alAnd(
			okPy,
			func() any {
				return alAnd(
					okJs,
					func() any {
						return alAnd(okTs, func() any { return alAnd(okTsc, func() any { return okErl }) })
					},
				)
			},
		),
		alCat(xarStMFlags("py"(okPy), "js"(okJs), "ts"(okTs), "erl"(okErl)), " tsc=", xarOkstr(okTsc, tscErr)),
	}
}

// Self-test: structural records (optional absent, present nil, get-or presence, open numeric key, !record) across 10 targets.
// local
// !caps: (!io !fs !exec)
func xarT15TestRecRun(td any) bool {
	src := xarT15TestRecSrc()
	nsrc := xarT15TestRecNativeSrc()
	rsrc := xarT15TestRecRsSrc()
	py := xarT15TestRender(src, "py")
	js := xarT15TestRender(src, "js")
	ts := xarT15TestRender(src, "ts")
	rs := xarT15TestRender(src, "rust")
	go_ := xarT15TestRender(src, "go")
	erl := xarT15TestRender(src, "erl")
	cpp := xarT15TestRender(src, "cpp")
	goNat := xarT15TestRender(nsrc, "go")
	cppNat := xarT15TestRender(nsrc, "cpp")
	rsNat := xarT15TestRender(rsrc, "rust")
	rsHdr := "use std::collections::HashMap;\n#[derive(Clone, Debug, PartialEq, Eq, Hash)]\npub enum Val { Sym(&'static str), Int(i64), Str(&'static str), Nil }\n"
	goBody := alCat("a := mkAbsent(); b := mkPresent(); o := mkOpen(); u := keepUniq(mkUniq())\n", "fmt.Printf(\"%v|%d|%d|%v|%v|%d|%d|%v|%v|%v|%v\\n\", ", "readHost(a), optTimeoutNilP(a), optNoteNilP(b), readTimeoutOr(a), readTimeoutOr(b), ", "tlsOrNilP(a), noteOrNilP(b), openHost(o), rowHost(o), readOpenNum(o), uniqHost(u))")
	dyn := xarT15TestRecDyn(td, py, js, ts, erl)
	okGo := xarT15TestRunGo(td, "t15rec", goNat, goBody, "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u")
	okCpp := xarStRunCppOne(
		td,
		"t15_rec_cpp",
		cppNat,
		xarT15TestRecCppTail(),
		"127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u",
	)
	okRs := xarT15TestRunRust(td, "t15_rec_rs", rsHdr, rsNat, xarT15TestRecRsTail(), "3|2|2|2")
	txt := xarT15TestRecTextOk(py, js, ts, rs, go_, erl, cpp)
	sk := xarT15TestCheckSk(
		td,
		"t15_rec",
		src,
		[]any{"[AnyHashable: Any] /* record", "open", "inout"},
		[]any{"Map<Any, Any?> /* record", "open"},
	)
	cmp := xarT15TestCheckCompact(
		src,
		[]any{
			"(record (:port i64) (:host str)",
			"(:timeout :opt i64)",
			"(:note :opt (? str))",
			"&open",
			"(!record (:host str) (:port i64))",
			"(get-or c ':timeout 5000)",
		},
		[]any{
			"(record",
			"(:port i64)",
			"(:host str)",
			"(:timeout :opt i64)",
			"&open",
			"(!record (:host str) (:port i64))",
		},
	)
	ok := alAnd(
		alAt(dyn, 0),
		func() any {
			return alAnd(
				okGo,
				func() any {
					return alAnd(
						okCpp,
						func() any {
							return alAnd(
								okRs,
								func() any {
									return alAnd(txt, func() any { return alAnd(alAt(sk, 0), func() any { return cmp }) })
								},
							)
						},
					)
				},
			)
		},
	)
	return xarStReport(
		"t15-records",
		ok,
		func() any { if alTruthy(ok) { return "records (optional absent/present nil, get-or presence, open numeric key, &open r, !record) across all 10 targets + live py/js/ts/erl/go/cpp/rust ok" }; return alCat(alAt(dyn, 1), xarStMFlags("go"(okGo), "cpp"(okCpp), "rs"(okRs), "txt"(txt), "cmp"(cmp)), alAt(sk, 1)) }(),
	)
}

// Assert that rendering `src` fails closed with an error containing `needle` for every language in `langs`.
// local
// !caps: !try
func xarT15TestDiagRaisesAll(src string, langs any, needle string) bool {
	if (langs == nil) {
		return true
	} else {
		ok, msg := xarT15TestTryRender(src, alHead(langs))
		if ((!alTruthy(ok)) && alTruthy(xarStrContainsP(msg, needle))) {
			return xarT15TestDiagRaisesAll(src, alTail(langs), needle)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Self-test: fail-closed erasure collision, return-only ambiguity, and duplicate record key diagnostics.
// local
// !caps: (!io !try)
func xarT15TestDiagRun() bool {
	colLblSrc := alCat("(struct foo-bar (x i64))\n", "(struct foo_bar (x i64))\n", "(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert foo-bar str) (def convert ((x foo-bar)) -> str (str \"a\")))\n", "(impl (Convert foo_bar str) (def convert ((x foo_bar)) -> str (str \"b\")))\n")
	colNatSrc := alCat("(type AliasI64 i64)\n", "(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"a\")))\n", "(impl (Convert AliasI64 str) (def convert ((x AliasI64)) -> str (str \"b\")))\n")
	ambigSrc := alCat("(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"42\")))\n", "(impl (Convert i64 f64) (def convert ((x i64)) -> f64 42.5))\n", "(def ambig () (convert 42))\n")
	dupRecSrc := "(def bad-rec ((r (record (:host str) (:host i64)))) -> i64 0)\n"
	all9 := []any{"py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin"}
	okColLbl := xarT15TestDiagRaisesAll(
		colLblSrc,
		[]any{"py", "js", "ts", "go", "erl", "swift", "kotlin"},
		"collide after erasure in ",
	)
	okColNat := xarT15TestDiagRaisesAll(colNatSrc, []any{"rust", "cpp"}, "collide after erasure in ")
	okAmbig := xarT15TestDiagRaisesAll(ambigSrc, all9, "needs an explicit witness in ")
	okAmbigCmp := func() any {
		ok, _ := xarT15TestTryRender(ambigSrc, "compact")
		return ok
	}()
	okDup := xarT15TestDiagRaisesAll(dupRecSrc, all9, "duplicate record key")
	rowSrc := "(def (f r) ((x r) (c (record (:host str) &open r))) -> str (get c ':host))"
	okRow := xarT15TestDiagRaisesAll(rowSrc, all9, "also occurs as a value type")
	helpers := alCat("(trait (Dual a b) (m-fast ((x a)) -> b) (m_fast ((x a)) -> b))\n", "(impl (Dual i64 str) (def m-fast ((x i64)) -> str \"dash\") (def m_fast ((x i64)) -> str \"under\"))\n")
	okHelpers := xarT15TestDiagRaisesAll(helpers, []any{"py"}, "collide after erasure in ")
	aliasSrc := alCat("(type ResultText str)\n(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 ResultText) (def convert ((x i64)) -> ResultText \"ok\"))\n", "(def use-alias () -> ResultText (convert 1))\n")
	okAlias := func() any {
		pass, _ := xarT15TestTryRender(aliasSrc, "ts")
		return pass
	}()
	ok := alAnd(
		okColLbl,
		func() any {
			return alAnd(
				okColNat,
				func() any {
					return alAnd(
						okAmbig,
						func() any {
							return alAnd(
								okAmbigCmp,
								func() any {
									return alAnd(
										okDup,
										func() any {
											return alAnd(okRow, func() any { return alAnd(okHelpers, func() any { return okAlias }) })
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	return xarStReport(
		"t15-diagnostics",
		ok,
		func() any {
			if alTruthy(ok) {
				return "erasure collision (label + native alias), return-only ambiguity (9 targets, compact kept), and duplicate record key fail closed"
			} else {
				return alCat("diag:", xarStMFlags(
					"col-lbl"(okColLbl),
					"col-nat"(okColNat),
					"ambig"(okAmbig),
					"ambig-cmp"(okAmbigCmp),
					"dup"(okDup),
				))
			}
		}(),
	)
}

// Render both record-call fixtures on every target so row and refinement metadata reach their type printers.
// local
// !caps: !io
func xarT15TestRecordCalls() bool {
	portSrc := alCat("(type Port (i64 port (>= port 1)))\n", "(def f ((c (record (:port Port)))) -> i64 1)\n", "(def use-port () -> i64 (f (map ':port 80)))\n", "(def make-cfg () -> (record (:port Port)) (map ':port 80))\n")
	rowSrc := alCat("(def (with-host r) ((cfg (record (:host str) &open r)) (h str))\n", "  -> (record (:host str) &open r) (put cfg ':host h))\n", "(def use-host () (get (with-host (map ':host \"a\" ':port 1) \"b\") ':port))\n")
	langs := []any{"py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin", "compact-ast"}
	check := func(src any) any {
		return xarAllP(
			langs,
			func(lang any) any {
				return xarT15TestNoMarkersP(xarT15TestRender(src, lang))
			},
		)
	}
	return (alTruthy(xarStReport(
			"t15-record-refinement-call",
			check(portSrc),
			"refinement binder shares its alias name",
		)) &&
		alTruthy(xarStReport(
			"t15-record-row-call",
			check(rowSrc),
			"row-polymorphic record call across all 10 targets",
		)))
}

// Check that C++ aliases and flattened witness names get an explicit collision diagnostic.
// local
// !caps: (!io !try)
func xarT15TestCppCollisions() bool {
	aliasSrc := alCat("(trait (Conv a b) (conv ((p a)) -> b))\n", "(impl (Conv i64 int) (def conv ((p i64)) -> int 1))\n", "(impl (Conv i64 i64) (def conv ((p i64)) -> i64 2))\n")
	labelSrc := alCat("(struct x (v i64)) (struct x_y (v i64)) (struct y_z (v i64)) (struct z (v i64))\n", "(trait (C a b) (cc ((p a) (q b)) -> i64))\n", "(impl (C x y_z) (def cc ((p x) (q y_z)) -> i64 1))\n", "(impl (C x_y z) (def cc ((p x_y) (q z)) -> i64 2))\n", "(def main () (list (cc (x 1) (y_z 2)) (cc (x_y 1) (z 2))))\n")
	needle := "collide after erasure in cpp"
	aliasOk := xarT15TestDiagRaisesAll(aliasSrc, []any{"cpp"}, needle)
	labelOk := xarT15TestDiagRaisesAll(labelSrc, []any{"cpp"}, needle)
	return xarStReport(
		"t15-cpp-collisions",
		alAnd(aliasOk, func() any { return labelOk }),
		xarStMFlags("int-alias"(aliasOk), "witness-label"(labelOk)),
	)
}

// Compile and execute a C++ constraint using a module-qualified associated type and method.
// local
// !caps: (!io !fs !exec)
func xarT15TestCppQualifiedProjection(td any) bool {
	src := alCat("(module sq (export Seq hd Elem)\n", "  (trait (Seq c) (:type Elem) (hd ((xs c)) -> Elem))\n", "  (impl (Seq i64) (:type Elem i64) (def hd ((xs i64)) -> i64 3)))\n", "(import sq)\n", "(def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/hd xs))\n", "(import sq :as s)\n", "(def (from-alias c :where (s/Seq c) (= (s/Elem c) i64)) ((xs c)) -> i64 (s/hd xs))\n")
	code := xarT15TestRender(src, "cpp")
	textOk := xarHasAll(
		code,
		"std::same_as<typename sq::Seq<C>::Elem, int64_t>",
		"return sq::Seq<C>::hd(xs);",
	)
	runOk := xarStRunCppOne(
		td,
		"t15_cpp_qualified_projection",
		code,
		"#include <iostream>\nint main() { std::cout << g(int64_t{1}) << '|' << from_alias(int64_t{2}) << '\\n'; }",
		"3|3",
	)
	return xarStReport(
		"t15-cpp-qualified-projection",
		alAnd(textOk, func() any { return runOk }),
		xarStMFlags("text"(textOk), "cpp"(runOk)),
	)
}

// Run Wave-T15 renderer self-tests, including the merge-review regressions.
// !caps: (!io !fs !exec !try)
func xarT15TestRun(td any) bool {
	ok1 := xarT15TestConvRun(td)
	ok2 := xarT15TestSeqRun(td)
	ok3 := xarT15TestParamRun(td)
	ok4 := xarT15TestRecRun(td)
	ok5 := xarT15TestDiagRun()
	ok6 := xarT15TestRecordCalls()
	ok7 := xarT15TestCppCollisions()
	ok8 := xarT15TestCppQualifiedProjection(td)
	return (alTruthy(ok1) &&
		alTruthy(ok2) &&
		alTruthy(ok3) &&
		alTruthy(ok4) &&
		alTruthy(ok5) &&
		alTruthy(ok6) &&
		alTruthy(ok7) &&
		alTruthy(ok8))
}

