// [Alien pure view (go) | 8 fns, 0 structs | 2 effectful]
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
	if (!(alEqual(errRet, ""))) {
		return errRet
	} else if (!(alEqual(errCount, ""))) {
		return errCount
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

