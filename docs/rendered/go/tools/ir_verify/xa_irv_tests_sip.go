// [Alien pure view (go) | 18 fns, 0 structs | 4 effectful]
// effects: sys-exec=3
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alValues(xs ...any) []any { return xs }

// Two verified user functions with distinct tables, including a two-slot table with distinct local targets.
// local
func xavSipTestDump() []any {
	return []any{
		alSym("xa-air-mir-dump"),
		"binding-test",
		nil,
		nil,
		[]any{
			[]any{
				"xfn_sip_entry",
				0,
				0,
				true,
				[]any{
					[]any{0, "xfn_sip_entry"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{9, "xfn_sip_leaf"},
					[]any{4, 1, 0},
					[]any{15, 10, "xjtbl_sip"},
					[]any{44, 11, 10, 1},
					[]any{60, 11},
					[]any{0, "xjta_sip"},
					[]any{4, 0, 7},
					[]any{7, 50},
					[]any{0, "xjtd_sip"},
					[]any{4, 0, 15},
					[]any{0, 50},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_sip", "xjta_sip", "xjtd_sip"}},
			},
			[]any{
				"xfn_sip_leaf",
				0,
				0,
				true,
				[]any{
					[]any{0, "xfn_sip_leaf"},
					[]any{4, 1, 0},
					[]any{15, 10, "xjtbl_sip_leaf"},
					[]any{44, 11, 10, 1},
					[]any{60, 11},
					[]any{0, "xjta_sip_leaf"},
					[]any{4, 0, 7},
					[]any{21},
				},
				[]any{[]any{"xjtbl_sip_leaf", "xjta_sip_leaf"}},
			},
		},
	}
}

// Change one byte without changing layout, to distinguish content failures from parse failures.
// local
func xavSipTestFlip(s string, i int64) string {
	return alCat(alSub(s, 0, i), bytesByte((alAt(s, i) ^ 1)), alSub(s, alWrap((i + 1)), alLen(s)))
}

// Exercise exact binding even when all files still have valid PT_LOAD headers.
// local
// !caps: (!fs !exec)
func xavSipTestBinding(elf string, dump any, comp string, td string) string {
	text := xavElfBindForm(xavSipTestFlip(elf, 192), dump, comp, td)
	data := xavElfBindForm(xavSipTestFlip(elf, alWrap((alLen(elf) - 8))), dump, comp, td)
	dead := xavElfBindForm(elf, xavSipTestDeadDump(), comp, td)
	firstTable := xavElfBindForm(xavSipTestFlip(elf, alWrap((alLen(elf) - 24))), dump, comp, td)
	if (!(alEqual(text, "ELF text differs from re-encoded MIR"))) {
		return alCat("text mutation: ", text)
	} else if (!(alEqual(data, "ELF jump-table data differs from the MIR manifest"))) {
		return alCat("second table mutation: ", data)
	} else if (!(alEqual(firstTable, "ELF jump-table data differs from the MIR manifest"))) {
		return alCat("first table mutation: ", firstTable)
	} else if (stringFind(dead, "unreachable instruction", 0) < 0) {
		return alCat("unreachable gadget block: ", dead)
	} else if alEqual(xavElfBindBytes(xavSipTestFlip(elf, 128), elf), "") {
		return "accepted a modified PT_LOAD offset"
	} else if alEqual(xavElfBindBytes(alCat(elf, "extra"), elf), "") {
		return "accepted trailing file bytes"
	} else if alEqual(xavElfBindBytes(xavSipTestFlip(elf, 176), elf), "") {
		return "accepted modified padding"
	} else {
		return xavElfBindForm(elf, dump, comp, td)
	}
}

// The caller relies on the callee's checked return ABI. A local frame address must not reach its rax.
// local
func xavSipTestReturnDump() []any {
	return []any{
		alSym("xa-air-mir-dump"),
		"return-test",
		nil,
		nil,
		[]any{
			[]any{
				"xfn_sip_caller",
				0,
				0,
				true,
				[]any{
					[]any{0, "xfn_sip_caller"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{9, "xfn_sip_bad_result"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				nil,
			},
			[]any{
				"xfn_sip_bad_result",
				0,
				0,
				true,
				[]any{
					[]any{0, "xfn_sip_bad_result"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{14, 0, 5, -8},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				nil,
			},
		},
	}
}

// An unrestricted user argument cannot serve as the count of a staged runtime frame window.
// local
func xavSipTestCountDump(bounded bool) []any {
	body := append(
		[]any{
			[]any{0, "xfn_sip_count"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 1},
			[]any{12, 4, 8},
			[]any{142, 5, -16, 7},
		},
		func() any { if alTruthy(bounded) { return []any{[]any{31, 7, 1}} }; return nil }(),
		[]any{[]any{14, 6, 5, -16}, []any{9, "rt_b_vec"}, []any{1, 4, 5}, []any{19, 5}, []any{21}},
	)
	return []any{
		alSym("xa-air-mir-dump"),
		"count-test",
		nil,
		nil,
		[]any{
			[]any{
				"xfn_sip_forward_count",
				0,
				0,
				true,
				[]any{
					[]any{0, "xfn_sip_forward_count"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{9, "xfn_sip_count"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				nil,
			},
			[]any{"xfn_sip_count", 1, 0, true, body, nil},
		},
	}
}

// A block no control path reaches is checked for opcode and label bounds only, so its bytes must never be bound.
// local
func xavSipTestDeadDump() []any {
	return []any{
		alSym("xa-air-mir-dump"),
		"dead-test",
		nil,
		nil,
		[]any{
			[]any{
				"xfn_sip_dead",
				0,
				0,
				true,
				[]any{
					[]any{0, "xfn_sip_dead"},
					[]any{4, 0, 7},
					[]any{21},
					[]any{0, ".Lsip_dead"},
					[]any{4, 0, 4198408},
					[]any{3, 0, 0, 1},
					[]any{4, 11, 4194496},
					[]any{60, 11},
					[]any{71, 208, 0},
					[]any{21},
				},
				nil,
			},
		},
	}
}

// Require a negative to fail at the intended verifier check, not an unrelated shape or encoder error.
// local
func xavSipTestMirErr(dump any, diagnostic string) string {
	ok, msg, _, _, _ := xavVerifyAirFormRt(dump, xavMakeRtTablesOpts(true))
	if ((!alTruthy(ok)) && (stringFind(msg, diagnostic, 0) >= 0)) {
		return ""
	} else {
		return alCat("expected ", diagnostic, ": ", msg)
	}
}

// A checked build must compile the stock code: `-O2 --verify-ir` takes the stock `-O2` inline plan, so a module whose
// private helpers that plan inlines yields the stock ELF byte for byte.
// local
// !caps: (!fs !exec)
func xavSipVerifyIrParity(comp string, td string) string {
	src := xavPathJoin(td, "vir-parity.aln")
	stock := xavPathJoin(td, "vir-parity-o2")
	checked := xavPathJoin(td, "vir-parity-checked")
	_w := writeFile(
		src,
		alCat("(def- sq ((x i64)) -> i64 (* x x))\n", "(def- add3 ((a i64) (b i64) (c i64)) -> i64 (+ a (+ b c)))\n", "(def main () -> i64 (add3 (sq 3) (sq 4) 5))\n"),
	)
	r1 := sysExec(
		[]any{comp, "--call", "xa-compile-air-m4b-elf-o2", "--aln-file-arg", src, "--out-elf", stock},
		"",
	)
	r2 := sysExec(
		[]any{
			comp,
			"--call",
			"xa-compile-air-elf-verified",
			"--aln-file-arg",
			src,
			"--args",
			"(\"all\" t nil t t nil nil nil nil)",
			"--out-elf",
			checked,
			"--",
			"--verify-ir",
		},
		"",
	)
	if (!(alHead(r1) == 0)) {
		return alCat("stock -O2 build: ", nth(2, r1))
	} else if (!(alHead(r2) == 0)) {
		return alCat("--verify-ir -O2 build: ", nth(2, r2))
	} else if (!(alEqual(readFile(stock), readFile(checked)))) {
		return "the --verify-ir -O2 ELF differs from the stock -O2 ELF"
	} else {
		return ""
	}
}

// Each final x86-64 IR case is `(args-tail expected-output-prefix)`: a guarded function passes, while a lost entry
// stack guard, a dangling local label and a compile result without frame facts are rejected.
// local
func xavSipFinalIrCases() []any {
	g := "(70 11 504) (22 4 11) (5 \"be\" \"rt_sb_stack_err\")"
	facts := " (0 0 0 full (nil 0 nil 0))"
	fail := "\"Post-peephole IR check failed in f: "
	return []any{
		[]any{alCat("((0 \"xfn_f\") ", g, " (4 0 7) (21))", facts), "nil"},
		[]any{alCat("((0 \"xfn_f\") (4 0 7) (21))", facts), alCat(fail, "missing entry stack guard")},
		[]any{
			alCat("((0 \"xfn_f\") ", g, " (7 77) (21))", facts),
			alCat(fail, "undefined local numeric label: 77"),
		},
		[]any{
			alCat("((0 \"xfn_f\") ", g, " (4 0 7) (21)) (0 0 0 full)"),
			alCat(fail, "no post-emission frame facts"),
		},
	}
}

// Run the final (post-peephole) x86-64 IR check that checked builds apply to every user function; "" when each case
// prints its expected result.
// local
// !caps: !exec
func xavSipFinalIrLoop(comp string, cases []any) string {
	if (cases == nil) {
		return ""
	} else {
		c := alHead(cases)
		r := sysExec(
			[]any{comp, "--call", "xa-be-x64-final-ir-err", "--args", alCat("(\"f\" ", alHead(c), ")")},
			"",
		)
		out := nth(1, r)
		if ((alHead(r) == 0) && alTruthy(stringEqAt(out, 0, nth(1, c)))) {
			return xavSipFinalIrLoop(comp, alTail(cases))
		} else {
			return alCat("final x86-64 IR check, expected ", nth(1, c), ": ", out, nth(2, r))
		}
	}
}

// Generate the candidate with independent ordered relocations, then test strict MIR and full-image binding.
// !caps: (!fs !exec)
func xavSipSelftest(comp string, td string) string {
	dump := xavSipTestDump()
	fns := nth(4, dump)
	code := alCons([]any{0, "_start"}, append(nth(4, alHead(fns)), nth(4, alHead(alTail(fns)))))
	data := []any{
		[]any{0, "xjtbl_sip"},
		[]any{47, "xjta_sip"},
		[]any{47, "xjtd_sip"},
		[]any{0, "xjtbl_sip_leaf"},
		[]any{47, "xjta_sip_leaf"},
	}
	out := xavPathJoin(td, "elf-bind-fixture")
	errRet := xavSipTestMirErr(xavSipTestReturnDump(), "frame pointer passed in rax to <return>")
	errCount := xavSipTestMirErr(xavSipTestCountDump(nil), "staged-array count in rdi")
	errFinal := xavSipFinalIrLoop(comp, xavSipFinalIrCases())
	errParity := xavSipVerifyIrParity(comp, td)
	if (!(alEqual(errRet, ""))) {
		return errRet
	} else if (!(alEqual(errCount, ""))) {
		return errCount
	} else if (!(alEqual(errFinal, ""))) {
		return errFinal
	} else if (!(alEqual(errParity, ""))) {
		return errParity
	} else {
		okCount, msgCount, _, _, _ := xavVerifyAirFormRt(xavSipTestCountDump(true), xavMakeRtTablesOpts(true))
		if (!alTruthy(okCount)) {
			return alCat("bounded dynamic staged count: ", msgCount)
		} else {
			ok, msg := xavElfEncode(comp, td, code, data, out)
			if alTruthy(ok) {
				return xavSipTestBinding(readFile(out), dump, comp, td)
			} else {
				return msg
			}
		}
	}
}

// Additional positive vector-scratch cases: compiled Wave 311 `rax` buffer reload shape and `ubnd <= 2` half proof.
func xavPolPosVscrExtCases() []any {
	return []any{
		[]any{
			"vscr-pos-fma-ret-reload",
			true,
			xavPolDump(
				"xfn_vscrep1",
				0,
				[]any{
					[]any{0, "xfn_vscrep1"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{12, 4, 64},
					[]any{14, 7, 5, -64},
					[]any{98, 7, 0, 0},
					[]any{98, 7, 16, 0},
					[]any{98, 7, 32, 0},
					[]any{9, "rt_fma_soft_v2f64"},
					[]any{1, 6, 0},
					[]any{97, 0, 6, 0},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
		},
		[]any{
			"vscr-pos-f16w-ubnd2",
			true,
			xavPolDump(
				"xfn_vscrep2",
				0,
				[]any{
					[]any{0, "xfn_vscrep2"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{12, 4, 32},
					[]any{14, 7, 5, -32},
					[]any{98, 7, 0, 0},
					[]any{10, 6, 2},
					[]any{5, "ae", 1},
					[]any{9, "rt_f16_widen_v"},
					[]any{0, 1},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
		},
	}
}

// Additional negative vector-scratch cases: returned `rax` frame provenance (retaddr/saved-rbp/escape), full 48/32B
// input-lane raw & R2-03 `'adr` checks, `'clob` spill overlap, `ubnd <= 3` half bound, and TC `rsi` under `ubnd <= 2`.
func xavPolNegVscrExtCases() []any {
	return []any{
		[]any{
			"vscr-neg-fma-ret-rax-retaddr",
			true,
			xavPolDump(
				"xfn_vscren1",
				0,
				[]any{
					[]any{0, "xfn_vscren1"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{12, 4, 64},
					[]any{14, 7, 5, -64},
					[]any{98, 7, 0, 0},
					[]any{98, 7, 16, 0},
					[]any{98, 7, 32, 0},
					[]any{9, "rt_fma_soft_v2f64"},
					[]any{4, 1, 4702111234474983745},
					[]any{3, 0, 72, 1},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"overlaps protected frame header/retaddr",
		},
		[]any{
			"vscr-neg-fma-ret-rax-savedrbp",
			true,
			xavPolDump(
				"xfn_vscren2",
				0,
				[]any{
					[]any{0, "xfn_vscren2"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{12, 4, 64},
					[]any{14, 7, 5, -64},
					[]any{98, 7, 0, 0},
					[]any{98, 7, 16, 0},
					[]any{98, 7, 32, 0},
					[]any{9, "rt_fma_soft_v2f64"},
					[]any{4, 1, 4702111234474983745},
					[]any{3, 0, 64, 1},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"overlaps protected frame header/retaddr",
		},
		[]any{
			"vscr-neg-fma-ret-rax-escape",
			true,
			xavPolDump(
				"xfn_vscren3",
				0,
				[]any{
					[]any{0, "xfn_vscren3"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{12, 4, 64},
					[]any{14, 7, 5, -64},
					[]any{98, 7, 0, 0},
					[]any{98, 7, 16, 0},
					[]any{98, 7, 32, 0},
					[]any{9, "rt_fma_soft_v2f64"},
					[]any{3, 5, -24, 0},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"frame-derived address",
		},
		[]any{
			"vscr-neg-f16w-ret-rax-retaddr",
			true,
			xavPolDump(
				"xfn_vscren4",
				0,
				[]any{
					[]any{0, "xfn_vscren4"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{12, 4, 64},
					[]any{14, 7, 5, -32},
					[]any{98, 7, 0, 0},
					[]any{163, 6, 6},
					[]any{9, "rt_f16_widen_v"},
					[]any{4, 1, 4702111234474983745},
					[]any{3, 0, 40, 1},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"overlaps protected frame header/retaddr",
		},
		[]any{
			"vscr-neg-fma-uninit-input",
			true,
			xavPolDump(
				"xfn_vscren5",
				0,
				[]any{
					[]any{0, "xfn_vscren5"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{12, 4, 64},
					[]any{14, 7, 5, -64},
					[]any{98, 7, 0, 0},
					[]any{9, "rt_fma_soft_v2f64"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"vector scratch footprint [rbp-64..-16) is not pre-initialized raw scratch for rt_fma_soft_v2f64",
		},
		[]any{
			"vscr-neg-narrow-uninit-input",
			true,
			xavPolDump(
				"xfn_vscren6",
				0,
				[]any{
					[]any{0, "xfn_vscren6"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{12, 4, 48},
					[]any{14, 7, 5, -48},
					[]any{98, 7, 0, 0},
					[]any{9, "rt_f16_narrow_v"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"vector scratch footprint [rbp-48..-16) is not pre-initialized raw scratch for rt_f16_narrow_v",
		},
		[]any{
			"vscr-neg-fma-heap-ptr-input",
			true,
			xavPolDump(
				"xfn_vscren7h",
				1,
				[]any{
					[]any{0, "xfn_vscren7h"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 1},
					[]any{20, 7},
					[]any{12, 4, 96},
					[]any{4, 7, 7},
					[]any{4, 6, 7},
					[]any{9, "rt_b_cons"},
					[]any{14, 7, 5, -80},
					[]any{98, 7, 0, 0},
					[]any{98, 7, 16, 0},
					[]any{98, 7, 32, 0},
					[]any{3, 5, -48, 0},
					[]any{9, "rt_fma_soft_v2f64"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"vector scratch footprint [rbp-80..-32) is not pre-initialized raw scratch for rt_fma_soft_v2f64",
		},
		[]any{
			"vscr-neg-fma-adr-input",
			true,
			xavPolDump(
				"xfn_vscren7",
				1,
				[]any{
					[]any{0, "xfn_vscren7"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 1},
					[]any{20, 7},
					[]any{12, 4, 96},
					[]any{4, 7, 7},
					[]any{4, 6, 7},
					[]any{9, "rt_b_cons"},
					[]any{31, 0, -8},
					[]any{14, 7, 5, -80},
					[]any{98, 7, 0, 0},
					[]any{98, 7, 16, 0},
					[]any{98, 7, 32, 0},
					[]any{3, 5, -48, 0},
					[]any{9, "rt_fma_soft_v2f64"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"reads an address spill into unmarked raw output for rt_fma_soft_v2f64",
		},
		[]any{
			"vscr-neg-f16w-adr-input",
			true,
			xavPolDump(
				"xfn_vscren8",
				1,
				[]any{
					[]any{0, "xfn_vscren8"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 1},
					[]any{20, 7},
					[]any{12, 4, 64},
					[]any{4, 7, 7},
					[]any{4, 6, 7},
					[]any{9, "rt_b_cons"},
					[]any{31, 0, -8},
					[]any{14, 7, 5, -48},
					[]any{98, 7, 0, 0},
					[]any{3, 5, -40, 0},
					[]any{4, 6, 1},
					[]any{9, "rt_f16_widen_v"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"reads an address spill into unmarked raw output for rt_f16_widen_v",
		},
		[]any{
			"vscr-neg-fma-clob-overlap",
			true,
			xavPolFnsDump(
				[]any{
					[]any{
						"xfn_vscren9a",
						0,
						80,
						true,
						[]any{
							[]any{0, "xfn_vscren9a"},
							[]any{18, 5},
							[]any{1, 5, 4},
							[]any{20, 0},
							[]any{12, 4, 64},
							[]any{9, "xfn_vscren9b"},
							[]any{14, 7, 5, -64},
							[]any{98, 7, 0, 0},
							[]any{98, 7, 16, 0},
							[]any{98, 7, 32, 0},
							[]any{3, 5, -24, 6},
							[]any{9, "rt_fma_soft_v2f64"},
							[]any{4, 0, 7},
							[]any{1, 4, 5},
							[]any{19, 5},
							[]any{21},
						},
					},
					[]any{
						"xfn_vscren9b",
						0,
						80,
						true,
						[]any{[]any{0, "xfn_vscren9b"}, []any{70, 6, 0}, []any{4, 0, 7}, []any{21}},
					},
				},
			),
			"overlaps call-clobbered spill slot for rt_fma_soft_v2f64",
		},
		[]any{
			"vscr-neg-f16w-half-ubnd3",
			true,
			xavPolDump(
				"xfn_vscren10",
				0,
				[]any{
					[]any{0, "xfn_vscren10"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{12, 4, 32},
					[]any{14, 7, 5, -32},
					[]any{98, 7, 0, 0},
					[]any{10, 6, 3},
					[]any{5, "ae", 1},
					[]any{9, "rt_f16_widen_v"},
					[]any{0, 1},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"rt_f16_widen_v half selector in rsi is not proven in {0, 1}",
		},
		[]any{
			"vscr-neg-f16w-half-tc-ubnd2",
			true,
			xavPolDump(
				"xfn_vscren11",
				0,
				[]any{
					[]any{0, "xfn_vscren11"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{12, 4, 32},
					[]any{14, 7, 5, -32},
					[]any{98, 7, 0, 0},
					[]any{70, 6, 0},
					[]any{10, 6, 2},
					[]any{5, "ae", 1},
					[]any{9, "rt_f16_widen_v"},
					[]any{0, 1},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"thread-context pointer passed in rsi to rt_f16_widen_v",
		},
	}
}

// Direct unit checks for vector-scratch CFI memory taint (`cfm`), helper arity/use-mask, and unframed end overlap.
func xavRunVscrUnitTests() any {
	stCfi := xavAmirStCfi(
		xavAmirMkSt(
			-72,
			0,
			3,
			4096,
			0,
			1515543125,
			0,
			nil,
			0,
			0,
			alPut(map[any]any{}, 7, -72),
			map[any]any{},
			0,
			0,
		),
		0,
		0,
		nil,
	)
	stUnf := xavAmirMkSt(
		-64,
		0,
		0,
		4096,
		0,
		1515543125,
		0,
		nil,
		0,
		0,
		alPut(map[any]any{}, 7, -16),
		map[any]any{},
		0,
		0,
	)
	unfErr := xavAmirVecScratchErr(stUnf, 48, "rt_fma_soft_v2f64", "u_vscr", 0)
	_, _, m1, _ := xavAmirCfiWords(
	[]any{9, "rt_fma_soft_v2f64"},
	nil,
	stCfi,
	0,
	0,
	1515543125,
	map[any]any{},
	map[any]any{},
)
	if (((xavCfmGet(m1, -72) & 1) == 0) || ((xavCfmGet(m1, -64) & 1) == 0)) {
		return alValues(nil, "vscr unit failed: xav-amir-cfi-words did not taint [buf, buf+16) in cfm")
	} else if (!((xavAmirRtArity("rt_fma_soft_v2f64") == 1) &&
		(xavAmirRtArity("rt_fma_soft_v4f32") == 1) &&
		(xavAmirRtArity("rt_f16_narrow_v") == 1) &&
		(xavAmirRtArity("rt_f16_widen_v") == 2) &&
		(xavAmirRtUseMask("rt_fma_soft_v2f64") == 128) &&
		(xavAmirRtUseMask("rt_f16_widen_v") == 192))) {
		return alValues(nil, "vscr unit failed: vector scratch helper arity/use-mask mismatch")
	} else if (!(alTruthy(xavStrContainsP(unfErr, "unframed vector scratch buffer overlaps saved rbp/caller frame")))) {
		return alValues(nil, alCat("vscr unit failed: unframed end overlap check missed: ", unfErr))
	} else {
		return alValues(true, nil)
	}
}

// Negatives (R159) on catch-handler lanes: x1..x7 are dead at a handler (whatever this function, the thrower or the
// unwinder left there) and x10 holds the live outer record after rt_unwind_return; only the verified multi-value
// receive (entry marker == x29 and entry count > lane, the marker and count unchanged since entry, the lane untouched
// and the other csel source plain) revives a lane.
// local
func xavA64NegR159Cases() []any {
	un := "store through unknown-offset frame/TC pointer x"
	es := "forbidden store escaping TC/frame/stack pointer to memory"
	return []any{
		[]any{
			"a64-neg-r159-lane-x1-link",
			true,
			xavA64W6CatchFn(
				"xfn_r15901",
				[]any{[]any{alSym("ldr-x"), 1, 29, 0}, []any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 4096, 0}, []any{alSym("str-x"), 0, 1, 8}},
			),
			alCat("xfn_r15901@38: ", un, "1"),
		},
		[]any{
			"a64-neg-r159-lane-x3-trap",
			true,
			xavA64W6CatchFn(
				"xfn_r15902",
				[]any{[]any{alSym("ldr-x"), 3, 29, 0}, []any{alSym("cbz"), 4, "rt_prim_oob"}},
				[]any{[]any{alSym("movz"), 0, 4096, 0}, []any{alSym("str-x"), 0, 3, 8}},
			),
			alCat("xfn_r15902@38: ", un, "3"),
		},
		[]any{
			"a64-neg-r159-lane-x7-tc",
			true,
			xavA64W6CatchFn(
				"xfn_r15903",
				[]any{[]any{alSym("mov-rr"), 7, 28}, []any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 7, 496}},
			),
			alCat("xfn_r15903@38: ", un, "7"),
		},
		[]any{
			"a64-neg-r159-lane-x1-outer-record",
			true,
			xavA64W6CatchFn(
				"xfn_r15904",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 1, 24}},
			),
			alCat("xfn_r15904@37: ", un, "1"),
		},
		[]any{
			"a64-neg-r159-lane-x2-popped-record",
			true,
			xavA64W6CatchFn(
				"xfn_r15905",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 2, 24}},
			),
			alCat("xfn_r15905@37: ", un, "2"),
		},
		[]any{
			"a64-neg-r159-x10-prev-link",
			true,
			xavA64W6CatchFn(
				"xfn_r15906",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 10, 24}},
			),
			alCat("xfn_r15906@37: ", un, "10"),
		},
		[]any{
			"a64-neg-r159-lane-clean-pre-throw",
			true,
			xavA64W6CatchFn(
				"xfn_r15907",
				[]any{[]any{alSym("movz"), 3, 5, 0}, []any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 3, 0}},
			),
			alCat("xfn_r15907@38: ", un, "3"),
		},
		[]any{
			"a64-neg-r159-lane-stored",
			true,
			xavA64W6CatchFn(
				"xfn_r15908",
				[]any{[]any{alSym("movz"), 5, 7, 0}, []any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("str-x"), 5, 0, 0}},
			),
			alCat("xfn_r15908@37: ", es),
		},
		[]any{
			"a64-neg-r159-recv-marker-stored",
			true,
			xavA64W6CatchFn(
				"xfn_r15909",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				xavA64R159Recv(
					[]any{
						[]any{alSym("str-x"), 29, 28, 224},
						[]any{alSym("movz"), 17, 8, 0},
						[]any{alSym("str-x"), 17, 28, 216},
					},
					[]any{
						[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
						[]any{alSym("csel"), 1, 1, 16, "gt"},
						[]any{alSym("str-x"), 31, 28, 224},
						[]any{alSym("str-x"), 1, 0, 0},
					},
				),
			),
			alCat("xfn_r15909@45: ", es),
		},
		[]any{
			"a64-neg-r159-recv-nzcv0",
			true,
			xavA64W6CatchFn(
				"xfn_r15910",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				xavA64R159Recv(
					nil,
					[]any{
						[]any{alSym("ccmp-i"), 17, 1, 0, "eq"},
						[]any{alSym("csel"), 1, 1, 16, "gt"},
						[]any{alSym("str-x"), 31, 28, 224},
						[]any{alSym("str-x"), 1, 0, 0},
					},
				),
			),
			alCat("xfn_r15910@42: ", es),
		},
		[]any{
			"a64-neg-r159-recv-lane-above-count",
			true,
			xavA64W6CatchFn(
				"xfn_r15911",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				xavA64R159Recv(
					nil,
					[]any{
						[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
						[]any{alSym("csel"), 2, 2, 16, "gt"},
						[]any{alSym("str-x"), 31, 28, 224},
						[]any{alSym("str-x"), 2, 0, 0},
					},
				),
			),
			alCat("xfn_r15911@42: ", es),
		},
		[]any{
			"a64-neg-r159-recv-flags-clobbered",
			true,
			xavA64W6CatchFn(
				"xfn_r15912",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				xavA64R159Recv(
					nil,
					[]any{
						[]any{alSym("cmp-i"), 0, 0},
						[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
						[]any{alSym("csel"), 1, 1, 16, "gt"},
						[]any{alSym("str-x"), 31, 28, 224},
						[]any{alSym("str-x"), 1, 0, 0},
					},
				),
			),
			alCat("xfn_r15912@43: ", es),
		},
		[]any{
			"a64-neg-r159-recv-flags-subs",
			true,
			xavA64W6CatchFn(
				"xfn_r15932",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				xavA64R159Recv(
					nil,
					[]any{
						[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
						[]any{alSym("subs-i"), 12, 12, 0},
						[]any{alSym("csel"), 1, 1, 16, "gt"},
						[]any{alSym("str-x"), 31, 28, 224},
						[]any{alSym("str-x"), 1, 0, 0},
					},
				),
			),
			alCat("xfn_r15932@43: ", es),
		},
		[]any{
			"a64-neg-r159-recv-count-forged",
			true,
			xavA64W6CatchFn(
				"xfn_r15913",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{
					[]any{alSym("ldr-x"), 16, 28, 224},
					[]any{alSym("movz"), 17, 8, 0},
					[]any{alSym("cmp-r"), 16, 29},
					[]any{alSym("movz"), 16, 7, 0},
					[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
					[]any{alSym("csel"), 1, 1, 16, "gt"},
					[]any{alSym("str-x"), 31, 28, 224},
					[]any{alSym("str-x"), 1, 0, 0},
				},
			),
			alCat("xfn_r15913@43: ", es),
		},
		[]any{
			"a64-neg-r159-recv-marker-forged",
			true,
			xavA64W6CatchFn(
				"xfn_r15914",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{
					[]any{alSym("ldr-x"), 16, 28, 216},
					[]any{alSym("ldr-x"), 17, 28, 216},
					[]any{alSym("cmp-r"), 16, 29},
					[]any{alSym("movz"), 16, 7, 0},
					[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
					[]any{alSym("csel"), 1, 1, 16, "gt"},
					[]any{alSym("str-x"), 31, 28, 224},
					[]any{alSym("str-x"), 1, 0, 0},
				},
			),
			alCat("xfn_r15914@43: ", es),
		},
		[]any{
			"a64-neg-r159-recv-count-unchecked-marker",
			true,
			xavA64W6CatchFn(
				"xfn_r15915",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{
					[]any{alSym("ldr-x"), 17, 28, 216},
					[]any{alSym("movz"), 16, 7, 0},
					[]any{alSym("cmp-i"), 17, 1},
					[]any{alSym("csel"), 1, 1, 16, "gt"},
					[]any{alSym("str-x"), 31, 28, 224},
					[]any{alSym("str-x"), 1, 0, 0},
				},
			),
			alCat("xfn_r15915@41: ", es),
		},
		[]any{
			"a64-neg-r159-recv-marker-mismatch-edge",
			true,
			xavA64W6CatchFn(
				"xfn_r15916",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{
					[]any{alSym("ldr-x"), 16, 28, 224},
					[]any{alSym("cmp-r"), 16, 29},
					[]any{alSym("bcond"), "eq", ".Lk"},
					[]any{alSym("ldr-x"), 17, 28, 216},
					[]any{alSym("movz"), 16, 7, 0},
					[]any{alSym("cmp-i"), 17, 1},
					[]any{alSym("csel"), 1, 1, 16, "gt"},
					[]any{alSym("str-x"), 1, 0, 0},
					[]any{alSym("lbl"), ".Lk"},
					[]any{alSym("str-x"), 31, 28, 224},
				},
			),
			alCat("xfn_r15916@43: ", es),
		},
		[]any{
			"a64-neg-r159-recv-mkok-other-flags",
			true,
			xavA64W6CatchFn(
				"xfn_r15933",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{
					[]any{alSym("cmp-i"), 0, 0},
					[]any{alSym("bcond"), "ne", ".Lk"},
					[]any{alSym("ldr-x"), 17, 28, 216},
					[]any{alSym("movz"), 16, 7, 0},
					[]any{alSym("cmp-i"), 17, 1},
					[]any{alSym("csel"), 1, 1, 16, "gt"},
					[]any{alSym("str-x"), 1, 0, 0},
					[]any{alSym("lbl"), ".Lk"},
					[]any{alSym("str-x"), 31, 28, 224},
				},
			),
			alCat("xfn_r15933@42: ", es),
		},
		[]any{
			"a64-neg-r159-recv-lane-overwritten",
			true,
			xavA64W6CatchFn(
				"xfn_r15917",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				xavA64R159Recv(
					[]any{[]any{alSym("add-i"), 1, 29, 0}},
					[]any{
						[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
						[]any{alSym("csel"), 1, 1, 16, "gt"},
						[]any{alSym("str-x"), 31, 28, 224},
						[]any{alSym("str-x"), 1, 0, 0},
					},
				),
			),
			alCat("xfn_r15917@43: ", es),
		},
		[]any{
			"a64-neg-r159-recv-else-pointer",
			true,
			xavA64W6CatchFn(
				"xfn_r15918",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				xavA64R159Recv(
					nil,
					[]any{
						[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
						[]any{alSym("csel"), 1, 1, 29, "gt"},
						[]any{alSym("str-x"), 31, 28, 224},
						[]any{alSym("str-x"), 1, 0, 0},
					},
				),
			),
			alCat("xfn_r15918@42: ", es),
		},
	}
}

// Negatives (R159) on deliveries and trap edges: x0 handed to rt_unwind_return (branch, call or conditional branch) and
// x0..x7 at an inline catch unwind tail may not be frame, stack, TC or catch pointers, a trap edge carries this
// function's own x0 (an address, the handler label the catch-enter sequence leaves there, or a forged closure word),
// static addresses in x8..x27 and the FP/SIMD registers stay tainted across the unwind, and a dead lane is no closure.
// local
func xavA64NegR159CasesB() []any {
	un := "store through unknown-offset frame/TC pointer x"
	sa := "forbidden store through static code/data label address x"
	dv := "catch-return value x0 is a frame/stack/TC pointer"
	cc := "closure dispatcher rt_call_clo called with an unverified closure value in x0"
	return []any{
		[]any{
			"a64-neg-r159-deliver-b",
			true,
			xavA64Dump(
				"xfn_r15919",
				[]any{
					[]any{alSym("lbl"), "xfn_r15919"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("add-i"), 0, 31, 0},
					[]any{alSym("b"), "rt_unwind_return"},
				},
			),
			alCat("xfn_r15919@4: ", dv),
		},
		[]any{
			"a64-neg-r159-deliver-bl",
			true,
			xavA64Dump(
				"xfn_r15920",
				[]any{
					[]any{alSym("lbl"), "xfn_r15920"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("mov-rr"), 0, 28},
					[]any{alSym("bl"), "rt_unwind_return"},
					[]any{alSym("brk"), 0},
				},
			),
			alCat("xfn_r15920@4: ", dv),
		},
		[]any{
			"a64-neg-r159-deliver-cbz",
			true,
			xavA64Dump(
				"xfn_r15921",
				[]any{
					[]any{alSym("lbl"), "xfn_r15921"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("add-i"), 0, 29, 0},
					[]any{alSym("cbz"), 4, "rt_unwind_return"},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			alCat("xfn_r15921@4: ", dv),
		},
		[]any{
			"a64-neg-r159-deliver-tail-lane",
			true,
			xavA64Dump(
				"xfn_r15922",
				[]any{
					[]any{alSym("lbl"), "xfn_r15922"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("movz"), 0, 1, 0},
					[]any{alSym("add-i"), 3, 29, 0},
					[]any{alSym("ldr-x"), 9, 28, 208},
					[]any{alSym("cbz"), 9, "rt_unwind_return"},
					[]any{alSym("movz"), 16, 2, 0},
					[]any{alSym("str-x"), 16, 28, 216},
					[]any{alSym("ldr-x"), 16, 9, 8},
					[]any{alSym("str-x"), 16, 28, 224},
					[]any{alSym("ldr-x"), 16, 9, 0},
					[]any{alSym("str-x"), 16, 28, 208},
					[]any{alSym("ldp-off"), 29, 16, 9, 1},
					[]any{alSym("mov-rr"), 31, 16},
					[]any{alSym("ldr-x"), 16, 9, 24},
					[]any{alSym("br"), 16},
				},
			),
			"xfn_r15922@13: catch unwind tail delivers a frame/stack/TC pointer in x3",
		},
		[]any{
			"a64-neg-r159-trap-call-x0-label",
			true,
			xavA64W6CatchFn(
				"xfn_r15934",
				[]any{[]any{alSym("adr-lbl"), 0, ".Lj"}, []any{alSym("bl"), "rt_unwind_return"}},
				[]any{[]any{alSym("movz"), 1, 0, 0}, []any{alSym("str-x"), 1, 0, 0}},
			),
			alCat("xfn_r15934@38: ", sa, "0"),
		},
		[]any{
			"a64-neg-r159-trap-x0-frame",
			true,
			xavA64W6CatchFn(
				"xfn_r15923",
				[]any{
					[]any{alSym("add-i"), 0, 29, 0},
					[]any{alSym("cbz"), 4, "rt_prim_oob"},
					[]any{alSym("movz"), 0, 0, 0},
				},
				[]any{[]any{alSym("movz"), 1, 0, 0}, []any{alSym("str-x"), 1, 0, 8}},
			),
			alCat("xfn_r15923@39: ", un, "0"),
		},
		[]any{
			"a64-neg-r159-trap-x0-handler-label",
			true,
			xavA64W6CatchFn(
				"xfn_r15924",
				[]any{[]any{alSym("cbz"), 4, "rt_prim_oob"}},
				[]any{[]any{alSym("movz"), 1, 0, 0}, []any{alSym("str-x"), 1, 0, 0}},
			),
			alCat("xfn_r15924@37: ", sa, "0"),
		},
		[]any{
			"a64-neg-r159-sa-x11-call",
			true,
			xavA64W6CatchFn(
				"xfn_r15925",
				[]any{[]any{alSym("adr-lbl"), 11, ".Lj"}, []any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 11, 0}},
			),
			alCat("xfn_r15925@38: ", sa, "11"),
		},
		[]any{
			"a64-neg-r159-sa-x17-trap",
			true,
			xavA64W6CatchFn(
				"xfn_r15926",
				[]any{[]any{alSym("adr-lbl"), 17, ".Lj"}, []any{alSym("cbz"), 4, "rt_prim_oob"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 17, 0}},
			),
			alCat("xfn_r15926@38: ", sa, "17"),
		},
		[]any{
			"a64-neg-r159-sa-x10-trap",
			true,
			xavA64W6CatchFn(
				"xfn_r15927",
				[]any{[]any{alSym("adr-lbl"), 10, ".Lj"}, []any{alSym("b"), "rt_prim_oob"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 10, 0}},
			),
			alCat("xfn_r15927@38: ", sa, "10"),
		},
		[]any{
			"a64-neg-r159-sa-x8-call",
			true,
			xavA64W6CatchFn(
				"xfn_r15928",
				[]any{[]any{alSym("adr-lbl"), 8, ".Lj"}, []any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 8, 0}},
			),
			alCat("xfn_r15928@38: ", sa, "8"),
		},
		[]any{
			"a64-neg-r159-sa-d0-call",
			true,
			xavA64W6CatchFn(
				"xfn_r15929",
				[]any{
					[]any{alSym("adr-lbl"), 11, ".Lj"},
					[]any{alSym("fmov-dx"), 0, 11},
					[]any{alSym("bl"), "rt_b_car"},
				},
				[]any{
					[]any{alSym("fmov-xd"), 12, 0},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("str-x"), 0, 12, 0},
				},
			),
			alCat("xfn_r15929@40: ", sa, "12"),
		},
		[]any{
			"a64-neg-r159-lane-forged-closure",
			true,
			xavA64W6CatchFn(
				"xfn_r15930",
				[]any{
					[]any{alSym("movz"), 3, 4, 0},
					[]any{alSym("movk"), 3, 4096, 1},
					[]any{alSym("bl"), "rt_b_car"},
				},
				[]any{
					[]any{alSym("mov-rr"), 0, 3},
					[]any{alSym("movz"), 1, 0, 0},
					[]any{alSym("bl"), "rt_call_clo"},
				},
			),
			alCat("xfn_r15930@40: ", cc),
		},
		[]any{
			"a64-neg-r159-trap-x0-forged-closure",
			true,
			xavA64W6CatchFn(
				"xfn_r15931",
				[]any{
					[]any{alSym("movz"), 0, 4, 0},
					[]any{alSym("movk"), 0, 4096, 1},
					[]any{alSym("cbz"), 4, "rt_prim_oob"},
					[]any{alSym("movz"), 0, 0, 0},
				},
				[]any{[]any{alSym("movz"), 1, 0, 0}, []any{alSym("bl"), "rt_call_clo"}},
			),
			alCat("xfn_r15931@40: ", cc),
		},
	}
}

// The compiled multi-value receive head (load the count and the marker, compare the marker with x29, load the tagged nil)
// after `pre`, followed by the lane selects `lanes`.
// local
func xavA64R159Recv(pre []any, lanes []any) []any {
	return append(
		pre,
		append(
			[]any{
				[]any{alSym("ldp-off"), 17, 16, 28, 27},
				[]any{alSym("cmp-r"), 16, 29},
				[]any{alSym("movz"), 16, 7, 0},
			},
			lanes,
		),
	)
}

// Positives (R159): compiled multi-value receives revive the lanes they check (the cascade with skipped lanes and a
// csel into another register, the branching form for nine or more values) as plain values a handler may also dispatch
// as closures, pre-throw pointers in lanes and x10 stay harmless when the receive replaces them, and checked deliveries
// (nil to rt_unwind_return, clean mv tail lanes) pass.
// local
func xavA64R159PosCases() []any {
	return []any{
		[]any{
			"a64-pos-r159-recv-skipped-lanes",
			true,
			xavA64W6CatchFn(
				"xfn_r159p1",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{
					[]any{alSym("ldp-off"), 17, 16, 28, 27},
					[]any{alSym("cmp-r"), 16, 29},
					[]any{alSym("movz"), 16, 7, 0},
					[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
					[]any{alSym("ccmp-i"), 17, 2, 4, "gt"},
					[]any{alSym("ccmp-i"), 17, 3, 4, "gt"},
					[]any{alSym("csel"), 3, 3, 16, "gt"},
					[]any{alSym("ccmp-i"), 17, 4, 4, "gt"},
					[]any{alSym("ccmp-i"), 17, 5, 4, "gt"},
					[]any{alSym("ccmp-i"), 17, 6, 4, "gt"},
					[]any{alSym("ccmp-i"), 17, 7, 4, "gt"},
					[]any{alSym("csel"), 20, 7, 16, "gt"},
					[]any{alSym("str-x"), 31, 28, 224},
					[]any{alSym("stp-off"), 3, 20, 0, 0},
				},
			),
		},
		[]any{
			"a64-pos-r159-recv-branching",
			true,
			xavA64W6CatchFn(
				"xfn_r159p2",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{
					[]any{alSym("ldr-x"), 16, 28, 224},
					[]any{alSym("cmp-r"), 16, 29},
					[]any{alSym("bcond"), "ne", ".Lsng"},
					[]any{alSym("ldr-x"), 17, 28, 216},
					[]any{alSym("stur-x"), 17, 29, -64},
					[]any{alSym("movz"), 16, 7, 0},
					[]any{alSym("cmp-i"), 17, 1},
					[]any{alSym("csel"), 1, 1, 16, "gt"},
					[]any{alSym("cmp-i"), 17, 2},
					[]any{alSym("csel"), 2, 2, 16, "gt"},
					[]any{alSym("stp-off"), 1, 2, 0, 0},
					[]any{alSym("b"), ".Ldn"},
					[]any{alSym("lbl"), ".Lsng"},
					[]any{alSym("movz"), 3, 7, 0},
					[]any{alSym("stp-off"), 3, 3, 0, 0},
					[]any{alSym("lbl"), ".Ldn"},
					[]any{alSym("str-x"), 31, 28, 224},
				},
			),
		},
		[]any{
			"a64-pos-r159-recv-replaces-ptrs",
			true,
			xavA64W6CatchFn(
				"xfn_r159p3",
				[]any{
					[]any{alSym("ldr-x"), 3, 29, 0},
					[]any{alSym("add-i"), 10, 29, 0},
					[]any{alSym("bl"), "rt_b_car"},
				},
				[]any{
					[]any{alSym("ldp-off"), 17, 16, 28, 27},
					[]any{alSym("cmp-r"), 16, 29},
					[]any{alSym("movz"), 16, 7, 0},
					[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
					[]any{alSym("csel"), 1, 1, 16, "gt"},
					[]any{alSym("ccmp-i"), 17, 2, 4, "gt"},
					[]any{alSym("csel"), 2, 2, 16, "gt"},
					[]any{alSym("str-x"), 31, 28, 224},
					[]any{alSym("mov-rr"), 3, 0},
					[]any{alSym("stp-off"), 1, 2, 3, 0},
				},
			),
		},
		[]any{
			"a64-pos-r159-deliver-nil",
			true,
			xavA64Dump(
				"xfn_r159p4",
				[]any{
					[]any{alSym("lbl"), "xfn_r159p4"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("str-x"), 31, 28, 224},
					[]any{alSym("b"), "rt_unwind_return"},
				},
			),
		},
		[]any{
			"a64-pos-r159-deliver-tail",
			true,
			xavA64Dump(
				"xfn_r159p5",
				[]any{
					[]any{alSym("lbl"), "xfn_r159p5"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("movz"), 0, 1, 0},
					[]any{alSym("movz"), 1, 2, 0},
					[]any{alSym("ldr-x"), 9, 28, 208},
					[]any{alSym("cbz"), 9, "rt_unwind_return"},
					[]any{alSym("movz"), 16, 2, 0},
					[]any{alSym("str-x"), 16, 28, 216},
					[]any{alSym("ldr-x"), 16, 9, 8},
					[]any{alSym("str-x"), 16, 28, 224},
					[]any{alSym("ldr-x"), 16, 9, 0},
					[]any{alSym("str-x"), 16, 28, 208},
					[]any{alSym("ldp-off"), 29, 16, 9, 1},
					[]any{alSym("mov-rr"), 31, 16},
					[]any{alSym("ldr-x"), 16, 9, 24},
					[]any{alSym("br"), 16},
				},
			),
		},
		[]any{
			"a64-pos-r159-recv-closure",
			true,
			xavA64W6CatchFn(
				"xfn_r159p7",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				xavA64R159Recv(
					nil,
					[]any{
						[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
						[]any{alSym("csel"), 1, 1, 16, "gt"},
						[]any{alSym("str-x"), 31, 28, 224},
						[]any{alSym("mov-rr"), 0, 1},
						[]any{alSym("movz"), 1, 0, 0},
						[]any{alSym("bl"), "rt_call_clo"},
					},
				),
			),
		},
		[]any{
			"a64-pos-r159-sa-overwritten",
			true,
			xavA64W6CatchFn(
				"xfn_r159p6",
				[]any{[]any{alSym("adr-lbl"), 11, ".Lj"}, []any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 11, 0, 0}, []any{alSym("str-x"), 0, 31, 0}},
			),
		},
	}
}

