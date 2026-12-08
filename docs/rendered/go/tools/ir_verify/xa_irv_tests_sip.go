// [Alien pure view (go) | 14 fns, 0 structs | 4 effectful]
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

