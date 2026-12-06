// [Alien pure view (go) | 9 fns, 0 structs | 0 effectful]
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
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

// Build a 6-element MIR dump fixture with explicit jump-table metadata `jtbls`.
// local
func xavPolJtblDump(fname string, ngc int64, insts []any, jtbls []any) []any {
	return []any{
		alSym("xa-air-mir-dump"),
		"v1pol",
		nil,
		nil,
		[]any{[]any{fname, ngc, 80, true, insts, jtbls}},
	}
}

// Build a 5-element MIR dump fixture (no jump-table metadata).
// local
func xavPolDump(fname string, ngc int64, insts []any) []any {
	return []any{alSym("xa-air-mir-dump"), "v1pol", nil, nil, []any{[]any{fname, ngc, 80, true, insts}}}
}

// Positive Phase V1 policy fixtures: every case MUST pass Tier A (and those marked strict MUST pass Tier B too).
// local
func xavPolPosCases() []any {
	return []any{
		[]any{
			"v1-pos-jtbl-cmp-jae",
			true,
			xavPolJtblDump(
				"xfn_v1p1",
				0,
				[]any{
					[]any{0, "xfn_v1p1"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{10, 0, 2},
					[]any{5, "ae", "xjtd_v1p1"},
					[]any{15, 11, "xjtbl_v1p1"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1p1"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, "xjtd_v1p1"},
					[]any{4, 0, 15},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_v1p1", "xjta_v1p1", "xjtd_v1p1"}},
			),
		},
		[]any{
			"v1-pos-jtbl-and-mask",
			true,
			xavPolJtblDump(
				"xfn_v1p2",
				0,
				[]any{
					[]any{0, "xfn_v1p2"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{31, 0, 3},
					[]any{15, 11, "xjtbl_v1p2"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1p2"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, "xjtd_v1p2"},
					[]any{4, 0, 15},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_v1p2", "xjta_v1p2", "xjtd_v1p2", "xjtd_v1p2", "xjtd_v1p2"}},
			),
		},
		[]any{
			"v1-pos-jtbl-shr-63",
			true,
			xavPolJtblDump(
				"xfn_v1p3",
				0,
				[]any{
					[]any{0, "xfn_v1p3"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{35, 0, 63},
					[]any{15, 11, "xjtbl_v1p3"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1p3"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, "xjtd_v1p3"},
					[]any{4, 0, 15},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_v1p3", "xjta_v1p3", "xjtd_v1p3"}},
			),
		},
		[]any{
			"v1-pos-staged-vec-window",
			true,
			xavPolDump(
				"xfn_v1p4",
				2,
				[]any{
					[]any{0, "xfn_v1p4"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 2},
					[]any{12, 4, 16},
					[]any{142, 5, -16, 7},
					[]any{142, 5, -24, 7},
					[]any{4, 7, 2},
					[]any{14, 6, 5, -24},
					[]any{9, "rt_b_vec"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
		},
		[]any{
			"v1-pos-strict-pure-clo",
			true,
			xavPolDump(
				"xfn_v1p5",
				0,
				[]any{
					[]any{0, "xfn_v1p5"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{15, 0, "rt_clo_car"},
					[]any{11, 0, 4},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
		},
		[]any{
			"v1-pos-tierA-ffi",
			nil,
			xavPolDump(
				"xfn_v1p6",
				0,
				[]any{
					[]any{0, "xfn_v1p6"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{4, 7, 0},
					[]any{4, 6, 0},
					[]any{9, "rt_ffi_read_u8"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
		},
	}
}

// Negative Phase V1.1 jump-table bounds fixtures: `(name strict-only-p dump expected-substr)`.
// local
func xavPolNegJtblCases() []any {
	return []any{
		[]any{
			"v1-neg-jtbl-test-ri",
			nil,
			xavPolJtblDump(
				"xfn_v1n1",
				0,
				[]any{
					[]any{0, "xfn_v1n1"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{13, 0, 1},
					[]any{15, 11, "xjtbl_v1n1"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1n1"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, "xjtd_v1n1"},
					[]any{4, 0, 15},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_v1n1", "xjta_v1n1", "xjtd_v1n1"}},
			),
			"not proven in [0, 2)",
		},
		[]any{
			"v1-neg-jtbl-sar-ri",
			nil,
			xavPolJtblDump(
				"xfn_v1n2",
				0,
				[]any{
					[]any{0, "xfn_v1n2"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{36, 0, 63},
					[]any{15, 11, "xjtbl_v1n2"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1n2"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, "xjtd_v1n2"},
					[]any{4, 0, 15},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_v1n2", "xjta_v1n2", "xjtd_v1n2"}},
			),
			"not proven in [0, 2)",
		},
		[]any{
			"v1-neg-jtbl-signed-jge",
			nil,
			xavPolJtblDump(
				"xfn_v1n3",
				0,
				[]any{
					[]any{0, "xfn_v1n3"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{10, 0, 2},
					[]any{5, "ge", "xjtd_v1n3"},
					[]any{15, 11, "xjtbl_v1n3"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1n3"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, "xjtd_v1n3"},
					[]any{4, 0, 15},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_v1n3", "xjta_v1n3", "xjtd_v1n3"}},
			),
			"not proven in [0, 2)",
		},
		[]any{
			"v1-neg-jtbl-oob-span",
			nil,
			xavPolJtblDump(
				"xfn_v1n4",
				0,
				[]any{
					[]any{0, "xfn_v1n4"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{10, 0, 3},
					[]any{5, "ae", "xjtd_v1n4"},
					[]any{15, 11, "xjtbl_v1n4"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1n4"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, "xjtd_v1n4"},
					[]any{4, 0, 15},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_v1n4", "xjta_v1n4", "xjtd_v1n4"}},
			),
			"exceeds table span 2",
		},
		[]any{
			"v1-neg-jtbl-nonadj-cmp",
			nil,
			xavPolJtblDump(
				"xfn_v1n5",
				0,
				[]any{
					[]any{0, "xfn_v1n5"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{10, 0, 2},
					[]any{1, 0, 3},
					[]any{5, "ae", "xjtd_v1n5"},
					[]any{15, 11, "xjtbl_v1n5"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1n5"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, "xjtd_v1n5"},
					[]any{4, 0, 15},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_v1n5", "xjta_v1n5", "xjtd_v1n5"}},
			),
			"not proven in [0, 2)",
		},
		[]any{
			"v1-neg-jtbl-and-too-wide",
			nil,
			xavPolJtblDump(
				"xfn_v1n6",
				0,
				[]any{
					[]any{0, "xfn_v1n6"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{31, 0, 3},
					[]any{15, 11, "xjtbl_v1n6"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1n6"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, "xjtd_v1n6"},
					[]any{4, 0, 15},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_v1n6", "xjta_v1n6", "xjtd_v1n6"}},
			),
			"exceeds table span 2",
		},
		[]any{
			"v1-neg-jtbl-nometa-failclosed",
			nil,
			xavPolDump(
				"xfn_v1n7",
				0,
				[]any{
					[]any{0, "xfn_v1n7"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{4, 0, 0},
					[]any{15, 11, "xjtbl_v1n7"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1n7"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"missing jump-table metadata",
		},
	}
}

// Negative Phase V1.2 call.rt allowlist, --strict-unpriv, and argument provenance fixtures.
// local
func xavPolNegCallCases() []any {
	return []any{
		[]any{
			"v1-neg-call-rt-pal-mprotect",
			nil,
			xavPolDump(
				"xfn_v1n8",
				0,
				[]any{
					[]any{0, "xfn_v1n8"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{4, 7, 0},
					[]any{4, 6, 4096},
					[]any{4, 2, 7},
					[]any{9, "rt_pal_mprotect"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"non-user-callable runtime routine: rt_pal_mprotect",
		},
		[]any{
			"v1-neg-call-rt-gc-run",
			nil,
			xavPolDump(
				"xfn_v1n9",
				0,
				[]any{
					[]any{0, "xfn_v1n9"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{9, "rt_gc_run"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"non-user-callable runtime routine: rt_gc_run",
		},
		[]any{
			"v1-neg-call-rt-acr-reactor",
			nil,
			xavPolDump(
				"xfn_v1n10",
				0,
				[]any{
					[]any{0, "xfn_v1n10"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{9, "rt_acr_reactor_poll"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"non-user-callable runtime routine: rt_acr_reactor_poll",
		},
		[]any{
			"v1-neg-strict-ffi",
			true,
			xavPolDump(
				"xfn_v1n11",
				0,
				[]any{
					[]any{0, "xfn_v1n11"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{4, 7, 0},
					[]any{4, 6, 0},
					[]any{9, "rt_ffi_read_u8"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8",
		},
		[]any{
			"v1-neg-strict-write-file",
			true,
			xavPolDump(
				"xfn_v1n12",
				0,
				[]any{
					[]any{0, "xfn_v1n12"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{4, 7, 7},
					[]any{4, 6, 7},
					[]any{9, "rt_b_write_file"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file",
		},
		[]any{
			"v1-neg-strict-clo-write-file",
			true,
			xavPolDump(
				"xfn_v1n13",
				0,
				[]any{
					[]any{0, "xfn_v1n13"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{15, 0, "rt_clo_write_file"},
					[]any{11, 0, 4},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"forbidden lea-rip of effectful builtin closure under --strict-unpriv: rt_clo_write_file",
		},
		[]any{
			"v1-neg-prov-tc-to-cons",
			nil,
			xavPolDump(
				"xfn_v1n14",
				0,
				[]any{
					[]any{0, "xfn_v1n14"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{70, 7, 0},
					[]any{4, 6, 7},
					[]any{9, "rt_b_cons"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"thread-context pointer passed in rdi to rt_b_cons",
		},
		[]any{
			"v1-neg-prov-frame-to-cons",
			nil,
			xavPolDump(
				"xfn_v1n15",
				1,
				[]any{
					[]any{0, "xfn_v1n15"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 1},
					[]any{12, 4, 8},
					[]any{142, 5, -16, 7},
					[]any{14, 7, 5, -16},
					[]any{4, 6, 7},
					[]any{9, "rt_b_cons"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"frame pointer passed in rdi to rt_b_cons",
		},
		[]any{
			"v1-neg-prov-staged-overrun",
			nil,
			xavPolDump(
				"xfn_v1n16",
				1,
				[]any{
					[]any{0, "xfn_v1n16"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 1},
					[]any{12, 4, 8},
					[]any{142, 5, -16, 7},
					[]any{4, 7, 2},
					[]any{14, 6, 5, -16},
					[]any{9, "rt_b_vec"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"overlaps protected frame header for rt_b_vec",
		},
		[]any{
			"v1-neg-prov-tc-callr",
			nil,
			xavPolDump(
				"xfn_v1n17",
				0,
				[]any{
					[]any{0, "xfn_v1n17"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{70, 11, 0},
					[]any{59, 11},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"forbidden indirect transfer to thread-context pointer in r11",
		},
		[]any{
			"v1-neg-prov-frame-callr",
			nil,
			xavPolDump(
				"xfn_v1n17b",
				0,
				[]any{
					[]any{0, "xfn_v1n17b"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{14, 11, 5, -16},
					[]any{59, 11},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"forbidden indirect transfer to frame pointer in r11",
		},
		[]any{
			"v1-neg-prov-llbl-r10-callclo",
			nil,
			xavPolDump(
				"xfn_v1n18",
				0,
				[]any{
					[]any{0, "xfn_v1n18"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{4, 7, 7},
					[]any{4, 6, 0},
					[]any{4, 2, 0},
					[]any{15, 10, 12},
					[]any{9, "rt_call_clo"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, 12},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"local code label passed in r10 to rt_call_clo",
		},
		[]any{
			"v1-neg-prov-staged-unbounded-cnt",
			nil,
			xavPolDump(
				"xfn_v1n19",
				1,
				[]any{
					[]any{0, "xfn_v1n19"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 1},
					[]any{12, 4, 8},
					[]any{142, 5, -16, 7},
					[]any{4, 7, 2147483647},
					[]any{14, 6, 5, -16},
					[]any{9, "rt_b_vec"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"has no proven upper bound for rt_b_vec",
		},
		[]any{
			"v1-neg-prov-staged-forged-base",
			nil,
			xavPolDump(
				"xfn_v1n20",
				1,
				[]any{
					[]any{0, "xfn_v1n20"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 1},
					[]any{12, 4, 8},
					[]any{142, 5, -16, 7},
					[]any{4, 7, 4},
					[]any{4, 6, 4096},
					[]any{9, "rt_b_vec"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"is not a counted frame pointer for rt_b_vec",
		},
		[]any{
			"v1-neg-call-rt-arena-unwind",
			nil,
			xavPolDump(
				"xfn_v1n21",
				0,
				[]any{
					[]any{0, "xfn_v1n21"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{1, 7, 5},
					[]any{70, 6, 0},
					[]any{9, "rt_arena_unwind_to"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"forbidden standalone call to rt_arena_unwind_to",
		},
		[]any{
			"v1-neg-strict-par-run",
			true,
			xavPolDump(
				"xfn_v1n22",
				0,
				[]any{
					[]any{0, "xfn_v1n22"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{4, 7, 7},
					[]any{9, "rt_b_par_run"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"forbidden effectful runtime routine under --strict-unpriv: rt_b_par_run",
		},
		[]any{
			"v1-neg-strict-cross-unit",
			true,
			xavPolDump(
				"xfn_v1n23",
				0,
				[]any{
					[]any{0, "xfn_v1n23"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{9, "std_xfn:print_line"},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"forbidden cross-unit call/jump under --strict-unpriv: std_xfn:print_line",
		},
		[]any{
			"v1-neg-strict-cross-unit-quad",
			true,
			xavPolDump(
				"xfn_v1n24",
				0,
				[]any{
					[]any{0, "xfn_v1n24"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{47, "xfn_other_unit"},
				},
			),
			"quad-label data word names a non-entry code label or forbidden runtime label: xfn_other_unit",
		},
		[]any{
			"v1-neg-ubnd-post-call",
			nil,
			xavPolJtblDump(
				"xfn_v1n25",
				0,
				[]any{
					[]any{0, "xfn_v1n25"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{4, 0, 0},
					[]any{4, 7, 7},
					[]any{9, "rt_b_car"},
					[]any{15, 11, "xjtbl_v1n25"},
					[]any{44, 11, 11, 0},
					[]any{60, 11},
					[]any{0, "xjta_v1n25"},
					[]any{4, 0, 7},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
					[]any{0, "xjtd_v1n25"},
					[]any{4, 0, 15},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
				[]any{[]any{"xjtbl_v1n25", "xjta_v1n25", "xjtd_v1n25"}},
			),
			"not proven in [0, 2)",
		},
		[]any{
			"v1-neg-escape-xchg-rbp",
			nil,
			xavPolDump(
				"xfn_v1n26",
				0,
				[]any{
					[]any{0, "xfn_v1n26"},
					[]any{18, 5},
					[]any{1, 5, 4},
					[]any{20, 0},
					[]any{73, 7, 0, 5},
					[]any{1, 4, 5},
					[]any{19, 5},
					[]any{21},
				},
			),
			"frame-derived address escapes through a memory store",
		},
	}
}

// Unit checks for 19-lane bit-packed rslots (slots 18, 19, 37, 38, 39, unknown tag overflow, ov-merge)
// and standalone `xav-amir-step-inst` call ubnd clearing.
// local
func xavRunRslotsUbndUnitTests(rtA []any) any {
	a18 := xavRsPut(0, -160, alSym("alloc"))
	a19 := xavRsPut(0, -168, alSym("alloc"))
	f19 := xavRsPut(0, -168, alSym("fx"))
	a37 := xavRsPut(0, -312, alSym("alloc"))
	a38 := xavRsPut(0, -320, alSym("alloc"))
	a39 := xavRsPut(0, -328, alSym("alloc"))
	f39 := xavRsPut(0, -328, alSym("fx"))
	c0 := xavRsPut(0, -16, alSym("custom"))
	c39 := xavRsPut(0, -328, alSym("custom"))
	stPre := xavAmirMkSt(
		-16,
		0,
		3,
		4096,
		0,
		1515543125,
		0,
		nil,
		0,
		0,
		map[any]any{},
		alPut(map[any]any{}, 0, 2),
		1,
	)
	okc, stPost, _errc := xavAmirStepInst(
	[]any{9, "rt_b_car"},
	nil,
	1515543125,
	0,
	0,
	stPre,
	"u_call",
	0,
	0,
	nil,
	map[any]any{},
	rtA,
	map[any]any{},
)
	if (!(alEq(xavRsGet(xavRslotsMerge(a18, 0), -160), true) &&
		alEq(xavRsGet(xavRslotsMerge(a19, 0), -168), true) &&
		alEq(xavRsGet(xavRslotsMerge(a19, f19), -168), true) &&
		alEq(xavRsGet(xavRslotsMerge(a19, a19), -168), alSym("alloc")) &&
		alEq(xavRsGet(xavRslotsMerge(a37, 0), -312), true) &&
		alEq(xavRsGet(xavRslotsMerge(a38, 0), -320), true) &&
		alEq(xavRsGet(xavRslotsMerge(a39, 0), -328), true) &&
		alEq(xavRsGet(xavRslotsMerge(a39, f39), -328), true) &&
		alEq(xavRsGet(xavRslotsMerge(a39, a39), -328), alSym("alloc")))) {
		return alValues(nil, "rslots unit failed: slot 18/19/39 'alloc merge mismatch")
	} else if (!(alEq(xavRsGet(c0, -16), alSym("custom")) &&
		alTruthy(xavAmirRslotsHasGcP(c0, true, true, 1)) &&
		(xavRsGet(xavRslotsMerge(f39, c39), -328) == nil) &&
		(xavRsGet(xavRslotsDropFx(f19), -168) == nil))) {
		return alValues(nil, "rslots unit failed: unknown tag overflow or drop-fx mismatch")
	} else if (!(alTruthy(okc) && (alAt(stPost, 12) == 0) && (alLen(alAt(stPost, 11)) == 0))) {
		return alValues(nil, "ubnd unit failed: standalone xav-amir-step-inst did not clear rax ubnd on call")
	} else {
		return alValues(true, nil)
	}
}

// Run all positive Phase V1 policy checks against Tier A and (where marked) Tier B tables.
// local
func xavRunPolPosLoop(cases []any, rtA []any, rtB []any, cnt int64) (any, any, any) {
	if (cases == nil) {
		return true, cnt, nil
	} else {
		c := alHead(cases)
		nm := nth(0, c)
		alsoB := nth(1, c)
		dump := nth(2, c)
		ok1, m1, _a1, _f1, _i1 := xavVerifyAirFormRt(dump, rtA)
		if (ok1 == nil) {
			return nil, cnt, alCat("V1 policy positive failed (Tier A): ", nm, " -> ", m1)
		} else if alTruthy(alsoB) {
			ok2, m2, _a2, _f2, _i2 := xavVerifyAirFormRt(dump, rtB)
			if (ok2 == nil) {
				return nil, cnt, alCat("V1 policy positive failed (Tier B): ", nm, " -> ", m2)
			} else {
				return xavRunPolPosLoop(alTail(cases), rtA, rtB, alWrap((cnt + 1)))
			}
		} else {
			return xavRunPolPosLoop(alTail(cases), rtA, rtB, alWrap((cnt + 1)))
		}
	}
}

// Run all negative Phase V1 policy checks, verifying every PoC fails with its pinned diagnostic substring.
// local
func xavRunPolNegLoop(cases []any, rtA []any, rtB []any, cnt int64) (any, any, any) {
	if (cases == nil) {
		return true, cnt, nil
	} else {
		c := alHead(cases)
		nm := nth(0, c)
		strictOnly := nth(1, c)
		dump := nth(2, c)
		want := nth(3, c)
		tbls := func() any { if alTruthy(strictOnly) { return rtB }; return rtA }()
		ok, msg, _a, _f, _i := xavVerifyAirFormRt(dump, tbls)
		if alTruthy(ok) {
			return nil, cnt, alCat("V1 policy negative unexpectedly passed: ", nm)
		} else if (!(alTruthy(xavStrContainsP(msg, want)))) {
			return nil, cnt, alCat("V1 policy negative wrong reason: ", nm, " (want \"", want, "\", got \"", msg, "\")")
		} else {
			return xavRunPolNegLoop(alTail(cases), rtA, rtB, alWrap((cnt + 1)))
		}
	}
}

// Execute the complete Phase V1 MIR soundness policy self-test suite (positives + negatives + rslots/ubnd units).
func xavRunV1PolicyTests(rtA []any) (any, any, any, any) {
	rtB := xavMakeRtTablesOpts(true)
	negs := append(xavPolNegJtblCases(), xavPolNegCallCases())
	oku, erru := xavRunRslotsUbndUnitTests(rtA)
	if (oku == nil) {
		return nil, 0, 0, erru
	} else {
		okp, np, errp := xavRunPolPosLoop(xavPolPosCases(), rtA, rtB, 0)
		if (okp == nil) {
			return nil, 0, 0, errp
		} else {
			okn, nn, errn := xavRunPolNegLoop(negs, rtA, rtB, 0)
			if (okn == nil) {
				return nil, np, nn, errn
			} else {
				return true, np, nn, nil
			}
		}
	}
}

