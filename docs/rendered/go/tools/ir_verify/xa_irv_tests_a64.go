// [Alien pure view (go) | 17 fns, 0 structs | 2 effectful]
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Build a 5-element AArch64 MIR dump fixture (no jump-table metadata).
// local
func xavA64Dump(fname string, insts []any) []any {
	return []any{
		alSym("xa-air-a64-mir-dump"),
		"a64-test",
		nil,
		nil,
		[]any{[]any{fname, 0, 32, true, insts}},
	}
}

// Build a 6-element AArch64 MIR dump fixture with explicit ordered jump-table metadata.
// local
func xavA64JtblDump(fname string, insts []any, jtbls []any) []any {
	return []any{
		alSym("xa-air-a64-mir-dump"),
		"a64-test",
		nil,
		nil,
		[]any{[]any{fname, 0, 32, true, insts, jtbls}},
	}
}

// Positive AArch64 MIR fixtures `(name strict-also-p dump)`.
// local
func xavA64PosCases() []any {
	return []any{
		[]any{
			"a64-pos-frameless-leaf",
			true,
			xavA64Dump(
				"xfn_a64p1",
				[]any{
					[]any{alSym("lbl"), "xfn_a64p1"},
					[]any{alSym("add-i"), 0, 0, 8},
					[]any{alSym("dmb-ish")},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-framed-cs-call",
			true,
			xavA64Dump(
				"xfn_a64p2",
				[]any{
					[]any{alSym("lbl"), "xfn_a64p2"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 32},
					[]any{alSym("stp-off"), 20, 19, 29, -3},
					[]any{alSym("mov-rr"), 19, 0},
					[]any{alSym("mov-rr"), 20, 1},
					[]any{alSym("bl"), "rt_b_cons"},
					[]any{alSym("ldp-off"), 20, 19, 29, -3},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-jtbl-cmp-cs",
			true,
			xavA64JtblDump(
				"xfn_a64p3",
				[]any{
					[]any{alSym("lbl"), "xfn_a64p3"},
					[]any{alSym("cmp-i"), 0, 2},
					[]any{alSym("bcond"), "cs", "xjtd_p3"},
					[]any{alSym("adr-lbl"), 16, "xjtbl_p3"},
					[]any{alSym("ldr-rx"), 16, 16, 0, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_p3"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), "xjtd_p3"},
					[]any{alSym("movz"), 0, 15, 0},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_p3", "xjta_p3", "xjtd_p3"}},
			),
		},
		[]any{
			"a64-pos-jtbl-and-bm",
			true,
			xavA64JtblDump(
				"xfn_a64p4",
				[]any{
					[]any{alSym("lbl"), "xfn_a64p4"},
					[]any{alSym("and-bm"), 1, 0, 0, 1},
					[]any{alSym("adr-lbl"), 16, "xjtbl_p4"},
					[]any{alSym("ldr-rx"), 16, 16, 1, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_p4"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), "xjtd_p4"},
					[]any{alSym("movz"), 0, 15, 0},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_p4", "xjta_p4", "xjtd_p4", "xjtd_p4", "xjtd_p4"}},
			),
		},
		[]any{
			"a64-pos-heap-bump-alloc",
			true,
			xavA64Dump(
				"xfn_a64p5",
				[]any{
					[]any{alSym("lbl"), "xfn_a64p5"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("add-i"), 16, 27, 24},
					[]any{alSym("cmp-r"), 16, 26},
					[]any{alSym("bcond"), "hi", ".Lslow"},
					[]any{alSym("mov-rr"), 0, 27},
					[]any{alSym("mov-rr"), 27, 16},
					[]any{alSym("b"), ".Ldone"},
					[]any{alSym("lbl"), ".Lslow"},
					[]any{alSym("movz"), 0, 24, 0},
					[]any{alSym("bl"), "rt_alloc"},
					[]any{alSym("lbl"), ".Ldone"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-verified-clo-blr",
			true,
			xavA64Dump(
				"xfn_a64p6",
				[]any{
					[]any{alSym("lbl"), "xfn_a64p6"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lslow"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("ldur-x"), 16, 9, 4},
					[]any{alSym("blr"), 16},
					[]any{alSym("b"), ".Ldone"},
					[]any{alSym("lbl"), ".Lslow"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("lbl"), ".Ldone"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-strict-pure-clo",
			true,
			xavA64Dump(
				"xfn_a64p7",
				[]any{
					[]any{alSym("lbl"), "xfn_a64p7"},
					[]any{alSym("adr-lbl-add"), 0, "rt_clo_car", 4},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-tierA-ffi",
			nil,
			xavA64Dump(
				"xfn_a64p8",
				[]any{
					[]any{alSym("lbl"), "xfn_a64p8"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("bl"), "rt_ffi_read_u8"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
	}
}

// Negative AArch64 MIR fixtures group 1: privileged/system ops, standalone brk, x18, and unvalidated br/blr.
// local
func xavA64NegPrivCases() []any {
	return []any{
		[]any{
			"a64-neg-priv-svc",
			nil,
			xavA64Dump(
				"xfn_a64n1",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n1"},
					[]any{alSym("movz"), 8, 93, 0},
					[]any{alSym("svc"), 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden privileged/system instruction: svc",
		},
		[]any{
			"a64-neg-priv-hvc",
			nil,
			xavA64Dump(
				"xfn_a64n2",
				[]any{[]any{alSym("lbl"), "xfn_a64n2"}, []any{alSym("hvc"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: hvc",
		},
		[]any{
			"a64-neg-priv-smc",
			nil,
			xavA64Dump(
				"xfn_a64n3",
				[]any{[]any{alSym("lbl"), "xfn_a64n3"}, []any{alSym("smc"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: smc",
		},
		[]any{
			"a64-neg-priv-msr-tpidr",
			nil,
			xavA64Dump(
				"xfn_a64n4",
				[]any{[]any{alSym("lbl"), "xfn_a64n4"}, []any{alSym("msr-tpidr"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: msr-tpidr",
		},
		[]any{
			"a64-neg-priv-mrs-tpidr",
			nil,
			xavA64Dump(
				"xfn_a64n5",
				[]any{[]any{alSym("lbl"), "xfn_a64n5"}, []any{alSym("mrs-tpidr"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: mrs-tpidr",
		},
		[]any{
			"a64-neg-priv-dc-cvau",
			nil,
			xavA64Dump(
				"xfn_a64n6",
				[]any{[]any{alSym("lbl"), "xfn_a64n6"}, []any{alSym("dc-cvau"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: dc-cvau",
		},
		[]any{
			"a64-neg-standalone-brk",
			nil,
			xavA64Dump(
				"xfn_a64n7",
				[]any{[]any{alSym("lbl"), "xfn_a64n7"}, []any{alSym("brk"), 0}, []any{alSym("ret")}},
			),
			"forbidden standalone brk",
		},
		[]any{
			"a64-neg-write-x18",
			nil,
			xavA64Dump(
				"xfn_a64n8",
				[]any{[]any{alSym("lbl"), "xfn_a64n8"}, []any{alSym("movz"), 18, 1, 0}, []any{alSym("ret")}},
			),
			"forbidden write to platform register x18",
		},
		[]any{
			"a64-neg-unvalidated-br",
			nil,
			xavA64Dump("xfn_a64n9", []any{[]any{alSym("lbl"), "xfn_a64n9"}, []any{alSym("br"), 0}}),
			"unvalidated indirect branch br x0",
		},
		[]any{
			"a64-neg-unvalidated-blr",
			nil,
			xavA64Dump(
				"xfn_a64n10",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n10"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("blr"), 0},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unvalidated indirect call blr x0",
		},
	}
}

// Negative AArch64 MIR fixtures group 2: stack alignment, frame pairing, below-SP writes, x29/x30 & callee-saved.
// local
func xavA64NegFrameCases() []any {
	return []any{
		[]any{
			"a64-neg-unaligned-sp",
			nil,
			xavA64Dump(
				"xfn_a64n11",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n11"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 8},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unaligned stack pointer sp",
		},
		[]any{
			"a64-neg-write-below-sp",
			nil,
			xavA64Dump(
				"xfn_a64n12",
				[]any{[]any{alSym("lbl"), "xfn_a64n12"}, []any{alSym("stur-x"), 0, 31, -8}, []any{alSym("ret")}},
			),
			"write below stack pointer sp",
		},
		[]any{
			"a64-neg-x29-clobber-saved-lr",
			nil,
			xavA64Dump(
				"xfn_a64n13",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n13"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stur-x"), 0, 29, 8},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"overwrites saved x29/x30",
		},
		[]any{
			"a64-neg-x29-below-sp",
			nil,
			xavA64Dump(
				"xfn_a64n14",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n14"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stur-x"), 0, 29, -32},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"write below stack pointer sp",
		},
		[]any{
			"a64-neg-corrupt-x29",
			nil,
			xavA64Dump(
				"xfn_a64n15",
				[]any{[]any{alSym("lbl"), "xfn_a64n15"}, []any{alSym("movz"), 29, 0, 0}, []any{alSym("ret")}},
			),
			"corrupted frame pointer x29",
		},
		[]any{
			"a64-neg-corrupt-x30",
			nil,
			xavA64Dump(
				"xfn_a64n16",
				[]any{[]any{alSym("lbl"), "xfn_a64n16"}, []any{alSym("movz"), 30, 0, 0}, []any{alSym("ret")}},
			),
			"corrupted link register x30",
		},
		[]any{
			"a64-neg-unbalanced-ret",
			nil,
			xavA64Dump(
				"xfn_a64n17",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n17"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("ret")},
				},
			),
			"unbalanced x29/x30 frame",
		},
		[]any{
			"a64-neg-call-unsaved-x30",
			nil,
			xavA64Dump(
				"xfn_a64n18",
				[]any{[]any{alSym("lbl"), "xfn_a64n18"}, []any{alSym("bl"), "rt_b_cons"}, []any{alSym("ret")}},
			),
			"clobbers unsaved link register x30",
		},
		[]any{
			"a64-neg-unrestored-x19",
			nil,
			xavA64Dump(
				"xfn_a64n19",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n19"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("movz"), 19, 42, 0},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register",
		},
	}
}

// Negative AArch64 MIR fixtures group 3: heap/TC integrity (x26/x27/x28), Tier A/B call policy, and branches/jtbls.
// local
func xavA64NegPolicyCases() []any {
	return []any{
		[]any{
			"a64-neg-clobber-x28",
			nil,
			xavA64Dump(
				"xfn_a64n20",
				[]any{[]any{alSym("lbl"), "xfn_a64n20"}, []any{alSym("movz"), 28, 0, 0}, []any{alSym("ret")}},
			),
			"forbidden modification of TC register x28",
		},
		[]any{
			"a64-neg-private-tc-store",
			nil,
			xavA64Dump(
				"xfn_a64n21",
				[]any{[]any{alSym("lbl"), "xfn_a64n21"}, []any{alSym("str-x"), 0, 28, 504}, []any{alSym("ret")}},
			),
			"forbidden write to private TC slot [x28 + 504]",
		},
		[]any{
			"a64-neg-clobber-x26",
			nil,
			xavA64Dump(
				"xfn_a64n22",
				[]any{[]any{alSym("lbl"), "xfn_a64n22"}, []any{alSym("movz"), 26, 0, 0}, []any{alSym("ret")}},
			),
			"forbidden modification of heap-limit register x26",
		},
		[]any{
			"a64-neg-corrupt-x27",
			nil,
			xavA64Dump(
				"xfn_a64n23",
				[]any{[]any{alSym("lbl"), "xfn_a64n23"}, []any{alSym("movz"), 27, 0, 0}, []any{alSym("ret")}},
			),
			"corrupted heap pointer x27",
		},
		[]any{
			"a64-neg-unaligned-x27",
			nil,
			xavA64Dump(
				"xfn_a64n24",
				[]any{[]any{alSym("lbl"), "xfn_a64n24"}, []any{alSym("add-i"), 27, 27, 3}, []any{alSym("ret")}},
			),
			"unaligned or non-positive heap pointer bump on x27",
		},
		[]any{
			"a64-neg-unguarded-x27-mov",
			nil,
			xavA64Dump(
				"xfn_a64n25",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n25"},
					[]any{alSym("add-i"), 16, 27, 24},
					[]any{alSym("mov-rr"), 27, 16},
					[]any{alSym("ret")},
				},
			),
			"corrupted heap pointer x27",
		},
		[]any{
			"a64-neg-call-rt-pal",
			nil,
			xavA64Dump(
				"xfn_a64n26",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n26"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("bl"), "rt_pal_mprotect"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"non-user-callable runtime routine: rt_pal_mprotect",
		},
		[]any{
			"a64-neg-call-rt-gc-run",
			nil,
			xavA64Dump(
				"xfn_a64n27",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n27"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("bl"), "rt_gc_run"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"non-user-callable runtime routine: rt_gc_run",
		},
		[]any{
			"a64-neg-strict-write-file",
			true,
			xavA64Dump(
				"xfn_a64n28",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n28"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("bl"), "rt_b_write_file"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file",
		},
		[]any{
			"a64-neg-strict-ffi",
			true,
			xavA64Dump(
				"xfn_a64n29",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n29"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("bl"), "rt_ffi_read_u8"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8",
		},
		[]any{
			"a64-neg-strict-clo-write",
			true,
			xavA64Dump(
				"xfn_a64n30",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n30"},
					[]any{alSym("adr-lbl-add"), 0, "rt_clo_write_file", 4},
					[]any{alSym("ret")},
				},
			),
			"forbidden adr-lbl of effectful builtin closure under --strict-unpriv: rt_clo_write_file",
		},
		[]any{
			"a64-neg-strict-cross-unit",
			true,
			xavA64Dump(
				"xfn_a64n31",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n31"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("bl"), "xfn_external_unverified"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"forbidden cross-unit call/jump under --strict-unpriv: xfn_external_unverified",
		},
		[]any{
			"a64-neg-undef-local-br",
			nil,
			xavA64Dump(
				"xfn_a64n32",
				[]any{[]any{alSym("lbl"), "xfn_a64n32"}, []any{alSym("b"), ".Lmissing_target"}},
			),
			"branch to undefined local label: .Lmissing_target",
		},
		[]any{
			"a64-neg-jtbl-oob",
			nil,
			xavA64JtblDump(
				"xfn_a64n33",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n33"},
					[]any{alSym("cmp-i"), 0, 3},
					[]any{alSym("bcond"), "cs", "xjtd_n33"},
					[]any{alSym("adr-lbl"), 16, "xjtbl_n33"},
					[]any{alSym("ldr-rx"), 16, 16, 0, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_n33"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), "xjtd_n33"},
					[]any{alSym("movz"), 0, 15, 0},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_n33", "xjta_n33", "xjtd_n33"}},
			),
			"exceeds table span 2",
		},
		[]any{
			"a64-neg-jtbl-signed-ge",
			nil,
			xavA64JtblDump(
				"xfn_a64n34",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n34"},
					[]any{alSym("cmp-i"), 0, 2},
					[]any{alSym("bcond"), "ge", "xjtd_n34"},
					[]any{alSym("adr-lbl"), 16, "xjtbl_n34"},
					[]any{alSym("ldr-rx"), 16, 16, 0, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_n34"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), "xjtd_n34"},
					[]any{alSym("movz"), 0, 15, 0},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_n34", "xjta_n34", "xjtd_n34"}},
			),
			"not proven in [0, 2)",
		},
		[]any{
			"a64-neg-jtbl-nometa",
			nil,
			xavA64Dump(
				"xfn_a64n35",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n35"},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("adr-lbl"), 16, "xjtbl_n35"},
					[]any{alSym("ldr-rx"), 16, 16, 0, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_n35"},
					[]any{alSym("ret")},
				},
			),
			"missing jump-table metadata for xjtbl_n35",
		},
		[]any{
			"a64-neg-fp-copy-clobber-lr",
			nil,
			xavA64Dump(
				"xfn_a64n36",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n36"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("add-i"), 17, 29, 8},
					[]any{alSym("str-x"), 0, 17, 0},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"overwrites saved x29/x30",
		},
		[]any{
			"a64-neg-fp-copy-below-sp",
			nil,
			xavA64Dump(
				"xfn_a64n37",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n37"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("sub-i"), 17, 29, 512},
					[]any{alSym("str-x"), 0, 17, 0},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"write below stack pointer sp",
		},
		[]any{
			"a64-neg-tc-copy-private-store",
			nil,
			xavA64Dump(
				"xfn_a64n38",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n38"},
					[]any{alSym("add-i"), 17, 28, 504},
					[]any{alSym("str-x"), 0, 17, 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden write to private TC slot [x28 + 504]",
		},
		[]any{
			"a64-neg-adr-str-rt-global",
			nil,
			xavA64Dump(
				"xfn_a64n39",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n39"},
					[]any{alSym("adr-str-x"), 0, 17, "rt_sa_main_tc"},
					[]any{alSym("ret")},
				},
			),
			"forbidden adr-str-x to non-global/counter label: rt_sa_main_tc",
		},
	}
}

// Negative AArch64 MIR fixtures group 4: adversarial red-team hardening (C1-C4, H1-H3, M1-M4).
// local
func xavA64NegHardeningCases() []any {
	return []any{
		[]any{
			"a64-neg-c1-stp-pre-x28",
			nil,
			xavA64Dump(
				"xfn_a64c1a",
				[]any{
					[]any{alSym("lbl"), "xfn_a64c1a"},
					[]any{alSym("stp-pre"), 0, 1, 28, 8},
					[]any{alSym("ret")},
				},
			),
			"forbidden stp-pre writeback on non-sp base x28",
		},
		[]any{
			"a64-neg-c1-ldp-post-x28",
			nil,
			xavA64Dump(
				"xfn_a64c1b",
				[]any{
					[]any{alSym("lbl"), "xfn_a64c1b"},
					[]any{alSym("ldp-post"), 0, 1, 28, 2},
					[]any{alSym("ret")},
				},
			),
			"forbidden ldp-post writeback on non-sp base x28",
		},
		[]any{
			"a64-neg-c2-launder-orr-x28",
			nil,
			xavA64Dump(
				"xfn_a64c2a",
				[]any{
					[]any{alSym("lbl"), "xfn_a64c2a"},
					[]any{alSym("orr-r"), 0, 31, 28},
					[]any{alSym("str-x"), 1, 0, 504},
					[]any{alSym("ret")},
				},
			),
			"store through unknown-offset frame/TC pointer x0",
		},
		[]any{
			"a64-neg-c2-launder-add-lsl-x28",
			nil,
			xavA64Dump(
				"xfn_a64c2b",
				[]any{
					[]any{alSym("lbl"), "xfn_a64c2b"},
					[]any{alSym("movz"), 1, 0, 0},
					[]any{alSym("add-r-lsl"), 0, 28, 1, 0},
					[]any{alSym("str-x"), 1, 0, 504},
					[]any{alSym("ret")},
				},
			),
			"store through unknown-offset frame/TC pointer x0",
		},
		[]any{
			"a64-neg-c2-launder-csel-x29",
			nil,
			xavA64Dump(
				"xfn_a64c2c",
				[]any{
					[]any{alSym("lbl"), "xfn_a64c2c"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("csel"), 0, 29, 1, "eq"},
					[]any{alSym("str-x"), 2, 0, 8},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"store through unknown-offset frame/TC pointer x0",
		},
		[]any{
			"a64-neg-c2-launder-fmov-x28",
			nil,
			xavA64Dump(
				"xfn_a64c2d",
				[]any{
					[]any{alSym("lbl"), "xfn_a64c2d"},
					[]any{alSym("fmov-dx"), 0, 28},
					[]any{alSym("fmov-xd"), 1, 0},
					[]any{alSym("str-x"), 2, 1, 504},
					[]any{alSym("ret")},
				},
			),
			"forbidden move of TC/frame/stack pointer into FP/SIMD",
		},
		[]any{
			"a64-neg-c2-escape-x28-mem",
			nil,
			xavA64Dump(
				"xfn_a64c2e",
				[]any{[]any{alSym("lbl"), "xfn_a64c2e"}, []any{alSym("str-x"), 28, 0, 0}, []any{alSym("ret")}},
			),
			"forbidden store escaping TC/frame/stack pointer to memory",
		},
		[]any{
			"a64-neg-c2-tc-base-reload",
			nil,
			xavA64Dump(
				"xfn_a64c2f",
				[]any{
					[]any{alSym("lbl"), "xfn_a64c2f"},
					[]any{alSym("ldr-x"), 0, 28, 0},
					[]any{alSym("str-x"), 1, 0, 504},
					[]any{alSym("ret")},
				},
			),
			"store through unknown-offset frame/TC pointer x0",
		},
		[]any{
			"a64-neg-c3-unframed-sp-alias",
			nil,
			xavA64Dump(
				"xfn_a64c3",
				[]any{
					[]any{alSym("lbl"), "xfn_a64c3"},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("stur-x"), 1, 0, -16},
					[]any{alSym("ret")},
				},
			),
			"write below stack pointer sp",
		},
		[]any{
			"a64-neg-c4-onesided-ptr-merge",
			nil,
			xavA64Dump(
				"xfn_a64c4",
				[]any{
					[]any{alSym("lbl"), "xfn_a64c4"},
					[]any{alSym("cbz"), 1, ".Lc4_b"},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("b"), ".Lc4_m"},
					[]any{alSym("lbl"), ".Lc4_b"},
					[]any{alSym("mov-rr"), 0, 28},
					[]any{alSym("lbl"), ".Lc4_m"},
					[]any{alSym("str-x"), 2, 0, 504},
					[]any{alSym("ret")},
				},
			),
			"store through unknown-offset frame/TC pointer x0",
		},
		[]any{
			"a64-neg-h1-sp-clobber-saved-fp",
			nil,
			xavA64Dump(
				"xfn_a64h1a",
				[]any{
					[]any{alSym("lbl"), "xfn_a64h1a"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("str-x"), 0, 31, 0},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"overwrites saved x29/x30 or caller frame",
		},
		[]any{
			"a64-neg-h1-sp-clobber-cs-save",
			nil,
			xavA64Dump(
				"xfn_a64h1b",
				[]any{
					[]any{alSym("lbl"), "xfn_a64h1b"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stur-x"), 19, 29, -16},
					[]any{alSym("movz"), 19, 99, 0},
					[]any{alSym("str-x"), 0, 31, 0},
					[]any{alSym("ldur-x"), 19, 29, -16},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register",
		},
		[]any{
			"a64-neg-h2-unk-x2-store",
			nil,
			xavA64Dump(
				"xfn_a64h2",
				[]any{
					[]any{alSym("lbl"), "xfn_a64h2"},
					[]any{alSym("orr-r"), 2, 31, 28},
					[]any{alSym("str-x"), 0, 2, 0},
					[]any{alSym("ret")},
				},
			),
			"store through unknown-offset frame/TC pointer x2",
		},
		[]any{
			"a64-neg-h3-flag-sp-escape",
			nil,
			xavA64Dump(
				"xfn_a64h3a",
				[]any{
					[]any{alSym("lbl"), "xfn_a64h3a"},
					[]any{alSym("ldr-x"), 9, 28, 208},
					[]any{alSym("cbz"), 9, ".Lh3a"},
					[]any{alSym("ldr-x"), 29, 9, 8},
					[]any{alSym("mov-rr"), 31, 16},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), ".Lh3a"},
					[]any{alSym("ret")},
				},
			),
			"corrupted frame pointer x29",
		},
		[]any{
			"a64-neg-h3-fake-unwind-tail",
			nil,
			xavA64Dump(
				"xfn_a64h3b",
				[]any{
					[]any{alSym("lbl"), "xfn_a64h3b"},
					[]any{alSym("ldr-x"), 29, 9, 8},
					[]any{alSym("ldr-x"), 16, 9, 16},
					[]any{alSym("mov-rr"), 31, 16},
					[]any{alSym("ldr-x"), 16, 9, 24},
					[]any{alSym("br"), 16},
				},
			),
			"catch unwind tail without verified non-null catch-top in x9",
		},
		[]any{
			"a64-neg-m1-unchecked-x27-bump",
			nil,
			xavA64Dump(
				"xfn_a64m1",
				[]any{[]any{alSym("lbl"), "xfn_a64m1"}, []any{alSym("add-i"), 27, 27, 16}, []any{alSym("ret")}},
			),
			"unchecked heap pointer bump on x27 without x26 limit proof",
		},
		[]any{
			"a64-neg-m3-paciasp",
			nil,
			xavA64Dump(
				"xfn_a64m3a",
				[]any{[]any{alSym("lbl"), "xfn_a64m3a"}, []any{alSym("paciasp")}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: paciasp",
		},
		[]any{
			"a64-neg-m3-autiasp",
			nil,
			xavA64Dump(
				"xfn_a64m3b",
				[]any{[]any{alSym("lbl"), "xfn_a64m3b"}, []any{alSym("autiasp")}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: autiasp",
		},
		[]any{
			"a64-neg-m3-bti",
			nil,
			xavA64Dump(
				"xfn_a64m3c",
				[]any{[]any{alSym("lbl"), "xfn_a64m3c"}, []any{alSym("bti")}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: bti",
		},
		[]any{
			"a64-neg-m3-retaa",
			nil,
			xavA64Dump("xfn_a64m3d", []any{[]any{alSym("lbl"), "xfn_a64m3d"}, []any{alSym("retaa")}}),
			"forbidden privileged/system instruction: retaa",
		},
		[]any{
			"a64-neg-m3-braa",
			nil,
			xavA64Dump("xfn_a64m3e", []any{[]any{alSym("lbl"), "xfn_a64m3e"}, []any{alSym("braa"), 0, 1}}),
			"forbidden privileged/system instruction: braa",
		},
		[]any{
			"a64-neg-m3-dc-zva",
			nil,
			xavA64Dump(
				"xfn_a64m3f",
				[]any{[]any{alSym("lbl"), "xfn_a64m3f"}, []any{alSym("dc-zva"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: dc-zva",
		},
		[]any{
			"a64-neg-m3-dc-civac",
			nil,
			xavA64Dump(
				"xfn_a64m3g",
				[]any{[]any{alSym("lbl"), "xfn_a64m3g"}, []any{alSym("dc-civac"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: dc-civac",
		},
		[]any{
			"a64-neg-m3-mrs-cntvct",
			nil,
			xavA64Dump(
				"xfn_a64m3h",
				[]any{[]any{alSym("lbl"), "xfn_a64m3h"}, []any{alSym("mrs-cntvct"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: mrs-cntvct",
		},
		[]any{
			"a64-neg-m3-sys",
			nil,
			xavA64Dump(
				"xfn_a64m3i",
				[]any{[]any{alSym("lbl"), "xfn_a64m3i"}, []any{alSym("sys"), 0, 0, 0, 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction: sys",
		},
		[]any{
			"a64-neg-m4-and-bm-sp",
			nil,
			xavA64Dump(
				"xfn_a64m4",
				[]any{
					[]any{alSym("lbl"), "xfn_a64m4"},
					[]any{alSym("and-bm"), 31, 0, 0, 3},
					[]any{alSym("ret")},
				},
			),
			"invalid logical bitmask operand (rd=31 writes sp)",
		},
		[]any{
			"a64-neg-tc-wide-stp-spill",
			nil,
			xavA64Dump(
				"xfn_a64tw",
				[]any{
					[]any{alSym("lbl"), "xfn_a64tw"},
					[]any{alSym("stp-q-off"), 0, 1, 28, 16},
					[]any{alSym("ret")},
				},
			),
			"forbidden write to private TC slot [x28 + 256]",
		},
		[]any{
			"a64-neg-clo-self-clobber-and",
			nil,
			xavA64Dump(
				"xfn_a64csc",
				[]any{
					[]any{alSym("lbl"), "xfn_a64csc"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("and-bm"), 0, 0, 0, 2},
					[]any{alSym("cmp-i"), 0, 4},
					[]any{alSym("bcond"), "ne", ".Lbad"},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("blr"), 16},
					[]any{alSym("lbl"), ".Lbad"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unvalidated indirect call blr x16",
		},
	}
}

// Negative AArch64 MIR fixtures group 5: Round-2 adversarial fixes (A-1..A-3, B-H1, B-H2).
// local
func xavA64NegRound2Cases() []any {
	return []any{
		[]any{
			"a64-neg-a1-crec-merge-launder",
			nil,
			xavA64Dump(
				"xfn_a64a1",
				[]any{
					[]any{alSym("lbl"), "xfn_a64a1"},
					[]any{alSym("cbz"), 1, ".La1_b"},
					[]any{alSym("movz"), 17, 8704, 0},
					[]any{alSym("add-r"), 2, 28, 17},
					[]any{alSym("b"), ".La1_m"},
					[]any{alSym("lbl"), ".La1_b"},
					[]any{alSym("movz"), 2, 0, 0},
					[]any{alSym("lbl"), ".La1_m"},
					[]any{alSym("str-x"), 0, 2, 0},
					[]any{alSym("ret")},
				},
			),
			"unverified catch record field store at [x28 + 8704]",
		},
		[]any{
			"a64-neg-a2-adr-str-escape-x28",
			nil,
			xavA64Dump(
				"xfn_a64a2",
				[]any{
					[]any{alSym("lbl"), "xfn_a64a2"},
					[]any{alSym("adr-str-x"), 28, 17, "xglb_leak"},
					[]any{alSym("ret")},
				},
			),
			"forbidden adr-str-x escaping TC/frame/stack pointer",
		},
		[]any{
			"a64-neg-a3-casal-clobber-x28",
			nil,
			xavA64Dump(
				"xfn_a64a3a",
				[]any{[]any{alSym("lbl"), "xfn_a64a3a"}, []any{alSym("casal-x"), 28, 0, 1}, []any{alSym("ret")}},
			),
			"forbidden modification of TC register x28",
		},
		[]any{
			"a64-neg-a3-casal-clobber-x19",
			nil,
			xavA64Dump(
				"xfn_a64a3c",
				[]any{[]any{alSym("lbl"), "xfn_a64a3c"}, []any{alSym("casal-x"), 19, 0, 1}, []any{alSym("ret")}},
			),
			"unrestored callee-saved register",
		},
		[]any{
			"a64-neg-a3-casal-escape-x28",
			nil,
			xavA64Dump(
				"xfn_a64a3b",
				[]any{[]any{alSym("lbl"), "xfn_a64a3b"}, []any{alSym("casal-x"), 0, 28, 1}, []any{alSym("ret")}},
			),
			"forbidden store escaping TC/frame/stack pointer to memory",
		},
		[]any{
			"a64-neg-bh1-stale-hp-pre",
			nil,
			xavA64Dump(
				"xfn_a64bh1",
				[]any{
					[]any{alSym("lbl"), "xfn_a64bh1"},
					[]any{alSym("add-i"), 16, 27, 2048},
					[]any{alSym("cmp-r"), 16, 26},
					[]any{alSym("bcond"), "hi", ".Lbh1_s"},
					[]any{alSym("add-i"), 27, 27, 2048},
					[]any{alSym("cmp-r"), 16, 26},
					[]any{alSym("bcond"), "hi", ".Lbh1_s"},
					[]any{alSym("add-i"), 27, 27, 2048},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), ".Lbh1_s"},
					[]any{alSym("ret")},
				},
			),
			"unchecked heap pointer bump on x27 without x26 limit proof",
		},
		[]any{
			"a64-neg-bh2-clobber-saved-x9",
			nil,
			xavA64Dump(
				"xfn_a64bh2",
				[]any{
					[]any{alSym("lbl"), "xfn_a64bh2"},
					[]any{alSym("ldr-x"), 9, 28, 208},
					[]any{alSym("cbz"), 9, ".Lbh2_z"},
					[]any{alSym("stp-pre"), 9, 30, 31, -2},
					[]any{alSym("str-x"), 0, 31, 0},
					[]any{alSym("ldp-post"), 9, 30, 31, 2},
					[]any{alSym("ldr-x"), 29, 9, 8},
					[]any{alSym("ldr-x"), 16, 9, 16},
					[]any{alSym("mov-rr"), 31, 16},
					[]any{alSym("ldr-x"), 16, 9, 24},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lbh2_z"},
					[]any{alSym("ret")},
				},
			),
			"ldp-post reloads x29/x30 from an unverified stack slot",
		},
	}
}

// Negative AArch64 MIR fixtures group 6 (B4 red-team, part 1): the B4-1 ldp-post x29/x30 reload and B4-3 catch
// record head fixes, then LSE/exclusive/indexed stores, TC span edges, sp arithmetic and frame pairing shapes.
// local
func xavA64NegB4CasesA() []any {
	return []any{
		[]any{
			"a64-neg-b4-ldp-post-x30",
			nil,
			xavA64Dump(
				"xfn_b4n1",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n1"},
					[]any{alSym("stp-pre"), 0, 1, 31, -2},
					[]any{alSym("ldp-post"), 1, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"ldp-post reloads x29/x30 from an unverified stack slot",
		},
		[]any{
			"a64-neg-b4-ldp-post-x29",
			nil,
			xavA64Dump(
				"xfn_b4n2",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n2"},
					[]any{alSym("stp-pre"), 0, 1, 31, -2},
					[]any{alSym("ldp-post"), 29, 2, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"ldp-post reloads x29/x30 from an unverified stack slot",
		},
		[]any{
			"a64-neg-b4-ldp-post-9-30-unverified",
			nil,
			xavA64Dump(
				"xfn_b4n3",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n3"},
					[]any{alSym("stp-pre"), 9, 0, 31, -2},
					[]any{alSym("ldp-post"), 9, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"ldp-post reloads x29/x30 from an unverified stack slot",
		},
		[]any{
			"a64-neg-b4-fps-unframed-clobber-lr",
			true,
			xavA64Dump(
				"xfn_b4r1",
				[]any{
					[]any{alSym("lbl"), "xfn_b4r1"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("str-x"), 0, 31, 8},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"store overwrites saved x29/x30 or caller frame",
		},
		[]any{
			"a64-neg-b4-forge-initial-frame-handler",
			true,
			xavA64Dump(
				"xfn_b4r2",
				[]any{
					[]any{alSym("lbl"), "xfn_b4r2"},
					[]any{alSym("add-i12"), 1, 28, 2},
					[]any{alSym("add-i"), 1, 1, 512},
					[]any{alSym("str-x"), 0, 1, 24},
					[]any{alSym("str-x"), 1, 28, 208},
					[]any{alSym("ldr-x"), 9, 28, 208},
					[]any{alSym("cbz"), 9, ".Lb4r2"},
					[]any{alSym("ldr-x"), 29, 9, 8},
					[]any{alSym("ldr-x"), 16, 9, 16},
					[]any{alSym("mov-rr"), 31, 16},
					[]any{alSym("ldr-x"), 16, 9, 24},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lb4r2"},
					[]any{alSym("ret")},
				},
			),
			"unverified catch record field store at [x28 + 8728]",
		},
		[]any{
			"a64-neg-b4-catch-top-integer",
			true,
			xavA64Dump(
				"xfn_b4r3",
				[]any{
					[]any{alSym("lbl"), "xfn_b4r3"},
					[]any{alSym("movz"), 0, 4660, 0},
					[]any{alSym("str-x"), 0, 28, 208},
					[]any{alSym("ret")},
				},
			),
			"catch top [x28 + 208] set to an unverified catch record",
		},
		[]any{
			"a64-neg-b4-catch-top-str-w-212",
			true,
			xavA64Dump(
				"xfn_b4r6",
				[]any{
					[]any{alSym("lbl"), "xfn_b4r6"},
					[]any{alSym("movz"), 0, 4660, 0},
					[]any{alSym("str-w"), 0, 28, 212},
					[]any{alSym("ret")},
				},
			),
			"forbidden write to private TC slot [x28 + 212]",
		},
		[]any{
			"a64-neg-b4-catch-top-str-b-209",
			true,
			xavA64Dump(
				"xfn_b4r7",
				[]any{
					[]any{alSym("lbl"), "xfn_b4r7"},
					[]any{alSym("movz"), 0, 52, 0},
					[]any{alSym("str-b"), 0, 28, 209},
					[]any{alSym("ret")},
				},
			),
			"forbidden write to private TC slot [x28 + 209]",
		},
		[]any{
			"a64-neg-b4-catch-top-stur-204",
			true,
			xavA64Dump(
				"xfn_b4r8",
				[]any{
					[]any{alSym("lbl"), "xfn_b4r8"},
					[]any{alSym("movz"), 0, 52, 0},
					[]any{alSym("stur-x"), 0, 28, 204},
					[]any{alSym("ret")},
				},
			),
			"forbidden write to private TC slot [x28 + 204]",
		},
		[]any{
			"a64-neg-b4-crec-handler-integer",
			true,
			xavA64Dump(
				"xfn_b4r4",
				[]any{
					[]any{alSym("lbl"), "xfn_b4r4"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("ldr-x"), 9, 28, 208},
					[]any{alSym("add-i"), 10, 9, 32},
					[]any{alSym("movz"), 12, 63392, 0},
					[]any{alSym("add-r"), 11, 28, 12},
					[]any{alSym("cmp-r"), 10, 11},
					[]any{alSym("bcond"), "cs", ".Lb4r4"},
					[]any{alSym("movz"), 0, 4660, 0},
					[]any{alSym("str-x"), 9, 10, 0},
					[]any{alSym("str-x"), 29, 10, 8},
					[]any{alSym("mov-rr"), 12, 31},
					[]any{alSym("str-x"), 12, 10, 16},
					[]any{alSym("str-x"), 0, 10, 24},
					[]any{alSym("str-x"), 10, 28, 208},
					[]any{alSym("lbl"), ".Lb4r4"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unverified catch record field store at offset 24",
		},
		[]any{
			"a64-neg-b4-stp-head-wrong-field",
			true,
			xavA64Dump(
				"xfn_b4r5",
				[]any{
					[]any{alSym("lbl"), "xfn_b4r5"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("add-i12"), 2, 28, 2},
					[]any{alSym("add-i"), 2, 2, 528},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unverified catch record field store at [x28 + 8720]",
		},
		[]any{
			"a64-neg-b4-crec-stp-head-plain",
			true,
			xavA64Dump(
				"xfn_b4n4",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n4"},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("add-i"), 2, 1, 32},
					[]any{alSym("movz"), 12, 63392, 0},
					[]any{alSym("add-r"), 11, 28, 12},
					[]any{alSym("cmp-r"), 2, 11},
					[]any{alSym("bcond"), "cs", ".Lf"},
					[]any{alSym("movz"), 0, 5, 0},
					[]any{alSym("stp-off"), 0, 29, 2, 0},
					[]any{alSym("lbl"), ".Lf"},
					[]any{alSym("ret")},
				},
			),
			"forbidden store escaping TC/frame/stack pointer to memory",
		},
		[]any{
			"a64-neg-b4-crec-stp-head-not-fp",
			true,
			xavA64Dump(
				"xfn_b4n5",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n5"},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("add-i"), 2, 1, 32},
					[]any{alSym("movz"), 12, 63392, 0},
					[]any{alSym("add-r"), 11, 28, 12},
					[]any{alSym("cmp-r"), 2, 11},
					[]any{alSym("bcond"), "cs", ".Lf"},
					[]any{alSym("stp-off"), 1, 29, 2, 1},
					[]any{alSym("lbl"), ".Lf"},
					[]any{alSym("ret")},
				},
			),
			"forbidden store escaping TC/frame/stack pointer to memory",
		},
		[]any{
			"a64-neg-b4-stlxr-x28",
			nil,
			xavA64Dump(
				"xfn_b4n6",
				[]any{[]any{alSym("lbl"), "xfn_b4n6"}, []any{alSym("stlxr-x"), 1, 0, 28}, []any{alSym("ret")}},
			),
			"forbidden indexed/atomic store through frame/stack/TC base x28",
		},
		[]any{
			"a64-neg-b4-ldaddal-sp",
			nil,
			xavA64Dump(
				"xfn_b4n7",
				[]any{[]any{alSym("lbl"), "xfn_b4n7"}, []any{alSym("ldaddal-x"), 0, 1, 31}, []any{alSym("ret")}},
			),
			"forbidden indexed/atomic store through frame/stack/TC base x31",
		},
		[]any{
			"a64-neg-b4-swpal-x29",
			nil,
			xavA64Dump(
				"xfn_b4n8",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n8"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("swpal-x"), 0, 1, 29},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"forbidden indexed/atomic store through frame/stack/TC base x29",
		},
		[]any{
			"a64-neg-b4-str-rx-sp",
			nil,
			xavA64Dump(
				"xfn_b4n9",
				[]any{[]any{alSym("lbl"), "xfn_b4n9"}, []any{alSym("str-rx"), 0, 31, 1, 0}, []any{alSym("ret")}},
			),
			"forbidden indexed/atomic store through frame/stack/TC base x31",
		},
		[]any{
			"a64-neg-b4-stur-neg-tc",
			nil,
			xavA64Dump(
				"xfn_b4n10",
				[]any{[]any{alSym("lbl"), "xfn_b4n10"}, []any{alSym("stur-x"), 0, 28, -8}, []any{alSym("ret")}},
			),
			"forbidden write to private TC slot [x28 + -8]",
		},
		[]any{
			"a64-neg-b4-tc-pair-span",
			nil,
			xavA64Dump(
				"xfn_b4n11",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n11"},
					[]any{alSym("stp-off"), 0, 1, 28, 32},
					[]any{alSym("ret")},
				},
			),
			"forbidden write to private TC slot [x28 + 256]",
		},
		[]any{
			"a64-neg-b4-sp-add-ext-dyn",
			nil,
			xavA64Dump(
				"xfn_b4n12",
				[]any{[]any{alSym("lbl"), "xfn_b4n12"}, []any{alSym("add-ext"), 31, 31, 0}, []any{alSym("ret")}},
			),
			"unknown dynamic sp adjustment",
		},
		[]any{
			"a64-neg-b4-sp-mov-rr",
			nil,
			xavA64Dump(
				"xfn_b4n13",
				[]any{[]any{alSym("lbl"), "xfn_b4n13"}, []any{alSym("mov-rr"), 31, 0}, []any{alSym("ret")}},
			),
			"untracked modification of sp",
		},
		[]any{
			"a64-neg-b4-sp-from-gpr",
			nil,
			xavA64Dump(
				"xfn_b4n14",
				[]any{[]any{alSym("lbl"), "xfn_b4n14"}, []any{alSym("add-i"), 31, 0, 16}, []any{alSym("ret")}},
			),
			"sp set from non-sp base register",
		},
		[]any{
			"a64-neg-b4-sp-unaligned-sub12",
			nil,
			xavA64Dump(
				"xfn_b4n15",
				[]any{[]any{alSym("lbl"), "xfn_b4n15"}, []any{alSym("sub-i"), 31, 31, 24}, []any{alSym("ret")}},
			),
			"unaligned stack pointer sp (-24)",
		},
		[]any{
			"a64-neg-b4-sp-raise-unframed",
			nil,
			xavA64Dump(
				"xfn_b4n16",
				[]any{[]any{alSym("lbl"), "xfn_b4n16"}, []any{alSym("add-i"), 31, 31, 16}, []any{alSym("ret")}},
			),
			"stack pointer sp raised above frame base",
		},
		[]any{
			"a64-neg-b4-stp-pre-positive",
			nil,
			xavA64Dump(
				"xfn_b4n17",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n17"},
					[]any{alSym("stp-pre"), 0, 1, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unbalanced or out-of-frame stp-pre on sp",
		},
		[]any{
			"a64-neg-b4-ldp-post-above-entry",
			nil,
			xavA64Dump(
				"xfn_b4n18",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n18"},
					[]any{alSym("ldp-post"), 0, 1, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unbalanced ldp-post on sp",
		},
		[]any{
			"a64-neg-b4-x30-adr",
			nil,
			xavA64Dump(
				"xfn_b4n19",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n19"},
					[]any{alSym("adr-lbl"), 30, ".Lx"},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"corrupted link register x30",
		},
		[]any{
			"a64-neg-b4-x29-ldp-off",
			nil,
			xavA64Dump(
				"xfn_b4n20",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n20"},
					[]any{alSym("stp-pre"), 0, 1, 31, -2},
					[]any{alSym("ldp-off"), 29, 0, 31, 0},
					[]any{alSym("ldp-post"), 2, 3, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"corrupted frame pointer x29",
		},
		[]any{
			"a64-neg-b4-x25-ldp-post",
			nil,
			xavA64Dump(
				"xfn_b4n21",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n21"},
					[]any{alSym("stp-pre"), 0, 1, 31, -2},
					[]any{alSym("ldp-post"), 25, 0, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register",
		},
		[]any{
			"a64-neg-b4-cs-wrong-slot",
			nil,
			xavA64Dump(
				"xfn_b4n22",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n22"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stur-x"), 19, 29, -16},
					[]any{alSym("movz"), 19, 1, 0},
					[]any{alSym("ldur-x"), 19, 29, -8},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register",
		},
		[]any{
			"a64-neg-b4-blr-frameless",
			nil,
			xavA64Dump(
				"xfn_b4n23",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n23"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("blr"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"call clobbers unsaved link register x30",
		},
		[]any{
			"a64-neg-b4-x18-ldp-off",
			nil,
			xavA64Dump(
				"xfn_b4n24",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n24"},
					[]any{alSym("stp-pre"), 0, 1, 31, -2},
					[]any{alSym("ldp-off"), 18, 0, 31, 0},
					[]any{alSym("ldp-post"), 2, 3, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"forbidden write to platform register x18",
		},
	}
}

// Negative AArch64 MIR fixtures group 7 (B4 red-team, part 2): reserved registers, provenance laundering into FP and
// global stores, call/branch policy, operand shapes, and the B4-2 and-bm0 jump-table bound fix with table edges.
// local
func xavA64NegB4CasesB() []any {
	return []any{
		[]any{
			"a64-neg-b4-x28-ldaddal-rt",
			nil,
			xavA64Dump(
				"xfn_b4n25",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n25"},
					[]any{alSym("ldaddal-x"), 0, 28, 1},
					[]any{alSym("ret")},
				},
			),
			"forbidden modification of TC register x28",
		},
		[]any{
			"a64-neg-b4-x26-csel",
			nil,
			xavA64Dump(
				"xfn_b4n26",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n26"},
					[]any{alSym("csel"), 26, 0, 1, "eq"},
					[]any{alSym("ret")},
				},
			),
			"forbidden modification of heap-limit register x26",
		},
		[]any{
			"a64-neg-b4-x27-bump-12",
			nil,
			xavA64Dump(
				"xfn_b4n27",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n27"},
					[]any{alSym("movz"), 1, 12, 0},
					[]any{alSym("add-r"), 27, 27, 1},
					[]any{alSym("ret")},
				},
			),
			"unchecked heap pointer bump on x27 without x26 limit proof",
		},
		[]any{
			"a64-neg-b4-x27-ld-wrong-tc",
			nil,
			xavA64Dump(
				"xfn_b4n28",
				[]any{[]any{alSym("lbl"), "xfn_b4n28"}, []any{alSym("ldr-x"), 27, 28, 8}, []any{alSym("ret")}},
			),
			"corrupted heap pointer x27",
		},
		[]any{
			"a64-neg-b4-adr-str-code",
			nil,
			xavA64Dump(
				"xfn_b4n29",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n29"},
					[]any{alSym("adr-str-x"), 0, 17, "xfn_b4n29"},
					[]any{alSym("ret")},
				},
			),
			"forbidden adr-str-x to non-global/counter label: xfn_b4n",
		},
		[]any{
			"a64-neg-b4-tc-add-r-unk",
			nil,
			xavA64Dump(
				"xfn_b4n30",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n30"},
					[]any{alSym("add-r"), 0, 28, 1},
					[]any{alSym("str-x"), 2, 0, 504},
					[]any{alSym("ret")},
				},
			),
			"store through unknown-offset frame/TC pointer x0",
		},
		[]any{
			"a64-neg-b4-fmov-sx-x28",
			nil,
			xavA64Dump(
				"xfn_b4n31",
				[]any{[]any{alSym("lbl"), "xfn_b4n31"}, []any{alSym("fmov-sx"), 0, 28}, []any{alSym("ret")}},
			),
			"forbidden move of TC/frame/stack pointer into FP/SIMD register",
		},
		[]any{
			"a64-neg-b4-scvtf-x29",
			nil,
			xavA64Dump(
				"xfn_b4n32",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n32"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("scvtf-dx"), 0, 29},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"forbidden move of TC/frame/stack pointer into FP/SIMD register",
		},
		[]any{
			"a64-neg-b4-vdup-x28",
			nil,
			xavA64Dump(
				"xfn_b4n33",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n33"},
					[]any{alSym("v-dup-gpr"), alSym("d2"), 0, 28},
					[]any{alSym("ret")},
				},
			),
			"forbidden move of TC/frame/stack pointer into FP/SIMD register",
		},
		[]any{
			"a64-neg-b4-bl-data",
			nil,
			xavA64Dump(
				"xfn_b4n34",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n34"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("bl"), "xstr_1"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"forbidden transfer to data/closure label: xstr_1",
		},
		[]any{
			"a64-neg-b4-b-rt-gc",
			nil,
			xavA64Dump("xfn_b4n35", []any{[]any{alSym("lbl"), "xfn_b4n35"}, []any{alSym("b"), "rt_gc_run"}}),
			"non-user-callable runtime routine: rt_gc_run",
		},
		[]any{
			"a64-neg-b4-tail-framed",
			nil,
			xavA64Dump(
				"xfn_b4n36",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n36"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("b"), "xfn_other"},
				},
			),
			"tail branch to xfn_other with unbalanced x29/x30 frame still active",
		},
		[]any{
			"a64-neg-b4-nested-frame",
			nil,
			xavA64Dump(
				"xfn_b4n37",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n37"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("ret")},
				},
			),
			"nested stp-pre x29/x30 while frame is active",
		},
		[]any{
			"a64-neg-b4-cond-fall-off",
			nil,
			xavA64Dump(
				"xfn_b4n38",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n38"},
					[]any{alSym("cbz"), 0, ".Lx"},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("cbz"), 1, ".Lx"},
				},
			),
			"conditional branch falls off end of function",
		},
		[]any{
			"a64-neg-b4-unknown-op",
			nil,
			xavA64Dump(
				"xfn_b4n39",
				[]any{[]any{alSym("lbl"), "xfn_b4n39"}, []any{alSym("frobnicate"), 1, 2}, []any{alSym("ret")}},
			),
			"unknown or disallowed AArch64 opcode: frobnicate",
		},
		[]any{
			"a64-neg-b4-ldp-post-same-reg",
			nil,
			xavA64Dump(
				"xfn_b4n40",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n40"},
					[]any{alSym("stp-pre"), 0, 1, 31, -2},
					[]any{alSym("ldp-post"), 0, 0, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"invalid ldp-post operand",
		},
		[]any{
			"a64-neg-b4-stlxr-status-alias",
			nil,
			xavA64Dump(
				"xfn_b4n41",
				[]any{[]any{alSym("lbl"), "xfn_b4n41"}, []any{alSym("stlxr-x"), 1, 1, 0}, []any{alSym("ret")}},
			),
			"invalid stlxr operand",
		},
		[]any{
			"a64-neg-b4-orr-bm0-sp",
			nil,
			xavA64Dump(
				"xfn_b4n42",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n42"},
					[]any{alSym("orr-bm0"), 31, 0, 0, 3},
					[]any{alSym("ret")},
				},
			),
			"invalid logical bitmask operand (rd=31 writes sp)",
		},
		[]any{
			"a64-neg-b4-cbz-xzr",
			nil,
			xavA64Dump(
				"xfn_b4n43",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n43"},
					[]any{alSym("cbz"), 31, ".Lx"},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"invalid cbz/cbnz operand",
		},
		[]any{
			"a64-neg-b4-no-entry-label",
			nil,
			xavA64Dump("xfn_b4n44", []any{[]any{alSym("lbl"), "xfn_other"}, []any{alSym("ret")}}),
			"AArch64 function must start with (lbl",
		},
		[]any{
			"a64-neg-b4-add-ext-sp-unaligned",
			nil,
			xavA64Dump(
				"xfn_b4n45",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n45"},
					[]any{alSym("movz"), 1, 24, 0},
					[]any{alSym("sub-ext"), 31, 31, 1},
					[]any{alSym("ret")},
				},
			),
			"unaligned or out-of-range sp ext adjustment",
		},
		[]any{
			"a64-neg-b4-stp-pre-out-of-frame",
			nil,
			xavA64Dump(
				"xfn_b4n46",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n46"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("stp-pre"), 0, 1, 31, 0},
					[]any{alSym("ret")},
				},
			),
			"unbalanced or out-of-frame stp-pre on sp",
		},
		[]any{
			"a64-neg-b4-tc-ffi-slot-strict",
			true,
			xavA64Dump(
				"xfn_b4n47",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n47"},
					[]any{alSym("add-i12"), 17, 28, 17},
					[]any{alSym("str-x"), 0, 17, 384},
					[]any{alSym("ret")},
				},
			),
			"forbidden write to private TC slot [x28 + 70016]",
		},
		[]any{
			"a64-neg-b4-x27-ld-ffi-strict",
			true,
			xavA64Dump(
				"xfn_b4n48",
				[]any{
					[]any{alSym("lbl"), "xfn_b4n48"},
					[]any{alSym("add-i12"), 17, 28, 17},
					[]any{alSym("ldr-x"), 27, 17, 384},
					[]any{alSym("ret")},
				},
			),
			"corrupted heap pointer x27",
		},
		[]any{
			"a64-neg-b4-jtbl-and-bm0",
			nil,
			xavA64JtblDump(
				"xfn_b4j1",
				[]any{
					[]any{alSym("lbl"), "xfn_b4j1"},
					[]any{alSym("and-bm0"), 1, 0, 0, 1},
					[]any{alSym("adr-lbl"), 16, "xjtbl_b4j1"},
					[]any{alSym("ldr-rx"), 16, 16, 1, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_b4j1"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), "xjtd_b4j1"},
					[]any{alSym("movz"), 0, 15, 0},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_b4j1", "xjta_b4j1", "xjtd_b4j1", "xjtd_b4j1", "xjtd_b4j1"}},
			),
			"index x1 not proven in [0, 4)",
		},
		[]any{
			"a64-neg-b4-jtbl-hi-span",
			nil,
			xavA64JtblDump(
				"xfn_b4j2",
				[]any{
					[]any{alSym("lbl"), "xfn_b4j2"},
					[]any{alSym("cmp-i"), 0, 3},
					[]any{alSym("bcond"), "hi", "xjtd_b4j2"},
					[]any{alSym("adr-lbl"), 16, "xjtbl_b4j2"},
					[]any{alSym("ldr-rx"), 16, 16, 0, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_b4j2"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), "xjtd_b4j2"},
					[]any{alSym("movz"), 0, 15, 0},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_b4j2", "xjta_b4j2", "xjtd_b4j2", "xjtd_b4j2"}},
			),
			"bound 4 exceeds table span 3",
		},
		[]any{
			"a64-neg-b4-jtbl-idx-is-base",
			nil,
			xavA64JtblDump(
				"xfn_b4j3",
				[]any{
					[]any{alSym("lbl"), "xfn_b4j3"},
					[]any{alSym("and-bm"), 16, 0, 0, 1},
					[]any{alSym("adr-lbl"), 16, "xjtbl_b4j3"},
					[]any{alSym("ldr-rx"), 16, 16, 16, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_b4j3"},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3"}},
			),
			"unvalidated indirect branch br x16",
		},
		[]any{
			"a64-neg-b4-jtbl-unscaled",
			nil,
			xavA64JtblDump(
				"xfn_b4j4",
				[]any{
					[]any{alSym("lbl"), "xfn_b4j4"},
					[]any{alSym("and-bm"), 1, 0, 0, 1},
					[]any{alSym("adr-lbl"), 16, "xjtbl_b4j4"},
					[]any{alSym("ldr-rx"), 16, 16, 1, 0},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_b4j4"},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4"}},
			),
			"unvalidated indirect branch br x16",
		},
		[]any{
			"a64-neg-b4-jtbl-nonlocal-slot",
			nil,
			xavA64JtblDump(
				"xfn_b4j5",
				[]any{
					[]any{alSym("lbl"), "xfn_b4j5"},
					[]any{alSym("and-bm"), 1, 0, 0, 0},
					[]any{alSym("adr-lbl"), 16, "xjtbl_b4j5"},
					[]any{alSym("ldr-rx"), 16, 16, 1, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_b4j5"},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_b4j5", "xjta_b4j5", "xfn_other"}},
			),
			"target xfn_other is not a local label",
		},
		[]any{
			"a64-neg-b4-jtbl-cbz-other-reg",
			nil,
			xavA64JtblDump(
				"xfn_b4j6",
				[]any{
					[]any{alSym("lbl"), "xfn_b4j6"},
					[]any{alSym("cbz"), 1, ".Lb4j6"},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), ".Lb4j6"},
					[]any{alSym("adr-lbl"), 16, "xjtbl_b4j6"},
					[]any{alSym("ldr-rx"), 16, 16, 0, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_b4j6"},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_b4j6", "xjta_b4j6"}},
			),
			"index x0 not proven in [0, 1)",
		},
	}
}

// B4 positive fixtures: the real h.catch.enter record head written as one {previous top, x29} pair (rejected as a
// pointer escape before B4-3) and the verified catch-top spill `stp-pre 9 30` / `ldp-post 9 30` around a call.
// local
func xavA64B4PosCases() []any {
	return []any{
		[]any{
			"a64-pos-b4-catch-enter-pair",
			true,
			xavA64Dump(
				"xfn_b4p1",
				[]any{
					[]any{alSym("lbl"), "xfn_b4p1"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("cbz"), 1, ".Lb4p1i"},
					[]any{alSym("add-i"), 2, 1, 32},
					[]any{alSym("add-i12"), 0, 28, 15},
					[]any{alSym("add-i"), 0, 0, 1952},
					[]any{alSym("cmp-r"), 2, 0},
					[]any{alSym("bcond"), "cs", ".Lb4p1f"},
					[]any{alSym("b"), ".Lb4p1g"},
					[]any{alSym("lbl"), ".Lb4p1i"},
					[]any{alSym("add-i12"), 2, 28, 2},
					[]any{alSym("add-i"), 2, 2, 512},
					[]any{alSym("lbl"), ".Lb4p1g"},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("str-x"), 0, 2, 16},
					[]any{alSym("adr-lbl"), 0, ".Lb4p1h"},
					[]any{alSym("str-x"), 0, 2, 24},
					[]any{alSym("str-x"), 2, 28, 208},
					[]any{alSym("ldr-x"), 16, 28, 208},
					[]any{alSym("ldr-x"), 16, 16, 0},
					[]any{alSym("str-x"), 16, 28, 208},
					[]any{alSym("lbl"), ".Lb4p1h"},
					[]any{alSym("lbl"), ".Lb4p1f"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-b4-catch-top-spill",
			true,
			xavA64Dump(
				"xfn_b4p2",
				[]any{
					[]any{alSym("lbl"), "xfn_b4p2"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("ldr-x"), 9, 28, 208},
					[]any{alSym("cbz"), 9, "rt_unwind_return"},
					[]any{alSym("stp-pre"), 9, 30, 31, -2},
					[]any{alSym("bl"), "rt_b_cons"},
					[]any{alSym("ldp-post"), 9, 30, 31, 2},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
	}
}

// Run all synthetic positive AArch64 fixtures under Tier A (and Tier B where marked).
// local
func xavA64RunPosLoop(cases []any, rtA []any, rtB []any, cnt int64) (bool, int64, *string) {
	if (cases == nil) {
		return true, cnt, nil
	} else {
		c := alHead(cases)
		nm := nth(0, c)
		alsoB := nth(1, c)
		dump := nth(2, c)
		ok1, m1, _, _, _ := xavA64VerifyFormRt(dump, rtA)
		if (ok1 == nil) {
			return nil, cnt, alCat("A64 positive failed (Tier A): ", nm, " -> ", m1)
		} else if alTruthy(alsoB) {
			ok2, m2, _, _, _ := xavA64VerifyFormRt(dump, rtB)
			if (ok2 == nil) {
				return nil, cnt, alCat("A64 positive failed (Tier B): ", nm, " -> ", m2)
			} else {
				return xavA64RunPosLoop(alTail(cases), rtA, rtB, alWrap((cnt + 1)))
			}
		} else {
			return xavA64RunPosLoop(alTail(cases), rtA, rtB, alWrap((cnt + 1)))
		}
	}
}

// Run all synthetic negative AArch64 fixtures and verify every case fails with its expected substring.
// local
func xavA64RunNegLoop(cases []any, rtA []any, rtB []any, cnt int64) (bool, int64, *string) {
	if (cases == nil) {
		return true, cnt, nil
	} else {
		c := alHead(cases)
		nm := nth(0, c)
		strictOnly := nth(1, c)
		dump := nth(2, c)
		want := nth(3, c)
		tbls := func() any { if alTruthy(strictOnly) { return rtB }; return rtA }()
		ok, msg, _, _, _ := xavA64VerifyFormRt(dump, tbls)
		if alTruthy(ok) {
			return nil, cnt, alCat("A64 negative unexpectedly passed: ", nm)
		} else if (!(alTruthy(xavStrContainsP(msg, want)))) {
			return nil, cnt, alCat("A64 negative wrong reason: ", nm, " (want \"", want, "\", got \"", msg, "\")")
		} else {
			return xavA64RunNegLoop(alTail(cases), rtA, rtB, alWrap((cnt + 1)))
		}
	}
}

// Extract the quoted Typed Alien-S module list from `(def xa-os-s-kernel-mod-src () '(...))` in `forms`.
// local
func xavA64FindOsSMod(forms any) any {
	if (!pairp(forms)) {
		return nil
	} else if alTruthy(func() any {
		f := alHead(forms)
		return (pairp(f) &&
			(xavListLen(f) >= 4) &&
			alEqual(xavAirId(nth(0, f)), "def") &&
			alEqual(xavAirId(nth(1, f)), "xa-os-s-kernel-mod-src") &&
			pairp(nth(3, f)) &&
			alEqual(xavAirId(alHead(nth(3, f))), "quote"))
	}()) {
		return nth(1, nth(3, alHead(forms)))
	} else {
		return xavA64FindOsSMod(alTail(forms))
	}
}

// Serialize a list of top-level forms into newline-separated S-expression source text.
// local
func xavA64FormsToSrcLoop(xs []any, acc []any) string {
	if (xs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xavA64FormsToSrcLoop(alTail(xs), alCons("\n", alCons(formatSexp(alHead(xs)), acc)))
	}
}

// Verify real compiled AArch64 MIR dumps of `examples/hello_pure.aln`, `examples/alien_os/os_kernel.aln`
// (Tier B --strict-unpriv), and `tests/alien_s_os_selftest.aln` Layer-0 kernel module (Tier B --strict-unpriv).
// local
// !caps: (!fs !exec !try)
func xavA64RunRealDumps(comp string, td string, rtA []any, rtB []any, verbose any) (bool, int64, int64, []any, *string) {
	osPath := "examples/alien_os/os_kernel.aln"
	sPath := "tests/alien_s_os_selftest.aln"
	hpPath := "examples/hello_pure.aln"
	osBundle := xavPathJoin(td, "a64_os_kernel_bundle.aln")
	sModFile := xavPathJoin(td, "a64_alien_s_os_mod.aln")
	if (!(alTruthy(xavFileExistsP(hpPath)) &&
		alTruthy(xavFileExistsP(osPath)) &&
		alTruthy(xavFileExistsP(sPath)) &&
		alTruthy(xavFileExistsP("lib/exp/json_scan.aln")) &&
		alTruthy(xavFileExistsP("lib/exp/json.aln")))) {
		return nil, 0, 0, nil, "missing real AArch64 self-test source file"
	} else {
		osSrc := bytesConcat(
			[]any{
				readFile("lib/exp/json_scan.aln"),
				"\n",
				readFile("lib/exp/json.aln"),
				"\n",
				readFile(osPath),
			},
		)
		_w1 := writeFile(osBundle, osSrc)
		sParsed := parseLisp(readFile(sPath))
		sMod := xavA64FindOsSMod(sParsed)
		if (!pairp(sMod)) {
			return nil, 0, 0, nil, "could not extract xa-os-s-kernel-mod-src from tests/alien_s_os_selftest.aln"
		} else {
			_w2 := writeFile(sModFile, xavA64FormsToSrcLoop(sMod, nil))
			ok1, m1, _, mf1, mi1 := xavA64VerifyLispRt(comp, hpPath, td, "st_a64_hp", nil, rtA)
			if (ok1 == nil) {
				return nil, 0, 0, nil, alCat("A64 real dump hello_pure -O1 failed: ", m1)
			} else {
				ok2, m2, _, mf2, mi2 := xavA64VerifyLispRt(comp, osBundle, td, "st_a64_os_o1", nil, rtB)
				if (ok2 == nil) {
					return nil, 0, 0, nil, alCat("A64 real dump os_kernel -O1 (--strict-unpriv) failed: ", m2)
				} else {
					ok3, m3, _, mf3, mi3 := xavA64VerifyLispRt(comp, osBundle, td, "st_a64_os_o2", true, rtB)
					if (ok3 == nil) {
						return nil, 0, 0, nil, alCat("A64 real dump os_kernel -O2 (--strict-unpriv) failed: ", m3)
					} else {
						ok4, m4, _, mf4, mi4 := xavA64VerifySLispRt(comp, sModFile, td, "st_a64_s_os", rtB)
						if (ok4 == nil) {
							return nil, 0, 0, nil, alCat("A64 real dump alien_s_os_selftest (--strict-unpriv) failed: ", m4)
						} else {
							totF := alWrap((mf1 + alWrap((mf2 + alWrap((mf3 + mf4))))))
							totI := alWrap((mi1 + alWrap((mi2 + alWrap((mi3 + mi4))))))
							logs := func() any {
								if alTruthy(verbose) {
									return []any{
										alCat("  [OK] A64 hello_pure -O1: fns=", alStr(mf1), " insts=", alStr(mi1)),
										alCat("  [OK] A64 os_kernel -O1 (--strict-unpriv): fns=", alStr(mf2), " insts=", alStr(mi2)),
										alCat("  [OK] A64 os_kernel -O2 (--strict-unpriv): fns=", alStr(mf3), " insts=", alStr(mi3)),
										alCat("  [OK] A64 alien_s_os_selftest (--strict-unpriv): fns=", alStr(mf4), " insts=", alStr(mi4)),
									}
								} else {
									return nil
								}
							}()
							return true, totF, totI, logs, nil
						}
					}
				}
			}
		}
	}
}

// Run the complete AArch64 MIR verifier self-test suite (positives + 136 negatives + real compiled dumps).
// Returns a result vector `#(ok-p n-neg n-pos logs err-or-summary)` for the parallel self-test pool.
// !caps: (!fs !exec !try)
func xavRunA64Selftest(comp string, td string, rtA []any, verbose any) []any {
	rtB := xavMakeRtTablesOpts(true)
	negs := append(
		xavA64NegPrivCases(),
		append(
			xavA64NegFrameCases(),
			append(
				xavA64NegPolicyCases(),
				append(
					xavA64NegHardeningCases(),
					append(xavA64NegRound2Cases(), append(xavA64NegB4CasesA(), xavA64NegB4CasesB())),
				),
			),
		),
	)
	okp, np, errp := xavA64RunPosLoop(append(xavA64PosCases(), xavA64B4PosCases()), rtA, rtB, 0)
	if (okp == nil) {
		return []any{nil, 0, np, nil, errp}
	} else {
		okn, nn, errn := xavA64RunNegLoop(negs, rtA, rtB, 0)
		if (okn == nil) {
			return []any{nil, nn, np, nil, errn}
		} else {
			okr, rf, ri, logs, errr := xavA64RunRealDumps(comp, td, rtA, rtB, verbose)
			if (okr == nil) {
				return []any{nil, nn, np, logs, errr}
			} else {
				return []any{true, nn, np, logs, alCat("a64_fns=", alStr(rf), " a64_insts=", alStr(ri))}
			}
		}
	}
}

