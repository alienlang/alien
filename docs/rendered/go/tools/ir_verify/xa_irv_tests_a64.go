// [Alien pure view (go) | 68 fns, 0 structs | 2 effectful]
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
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

// Build a two-function AArch64 MIR dump fixture (a verified sibling entry `xfn_w6sib` for tail-guard / closure targets).
// local
func xavA64Dump2(fname string, insts []any) []any {
	return []any{
		alSym("xa-air-a64-mir-dump"),
		"a64-test",
		nil,
		nil,
		[]any{
			[]any{fname, 0, 32, true, insts},
			[]any{"xfn_w6sib", 0, 32, true, []any{[]any{alSym("lbl"), "xfn_w6sib"}, []any{alSym("ret")}}},
		},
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

// Drive the shared ACR policy through the AArch64 verifier's direct call path.
// local
func xavA64AcrCall(tgt string) []any {
	return xavA64Dump(
		"xfn_a64_acr_policy",
		append(
			[]any{
				[]any{alSym("lbl"), "xfn_a64_acr_policy"},
				[]any{alSym("stp-pre"), 29, 30, 31, -2},
				[]any{alSym("mov-rr"), 29, 31},
			},
			alCons([]any{alSym("bl"), tgt}, []any{
				[]any{alSym("mov-rr"), 31, 29},
				[]any{alSym("ldp-post"), 29, 30, 31, 2},
				[]any{alSym("ret")},
			}),
		),
	)
}

// Check AArch64 label admission only. The shared policy test asserts the arity table separately.
// local
func xavA64AcrPos(specs []struct{ Head string; Tail int64 }, acc []any) []any {
	if (specs == nil) {
		return acc
	} else {
		tgt := alHead(alHead(specs))
		return xavA64AcrPos(
			alTail(specs),
			alCons([]any{alCat("a64-acr-public-", tgt), nil, xavA64AcrCall(tgt)}, acc),
		)
	}
}

// Check that AArch64 cannot call the same internal labels rejected on x86-64.
// local
func xavA64AcrNeg(targets []string, acc []any) []any {
	if (targets == nil) {
		return acc
	} else {
		tgt := alHead(targets)
		return xavA64AcrNeg(
			alTail(targets),
			alCons([]any{
				alCat("a64-acr-internal-", tgt),
				nil,
				xavA64AcrCall(tgt),
				alCat("non-user-callable runtime routine: ", tgt),
			}, acc),
		)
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
		[]any{
			"a64-pos-strict-u64-helpers",
			true,
			xavA64Dump(
				"xfn_a64p9",
				[]any{
					[]any{alSym("lbl"), "xfn_a64p9"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("bl"), "rt_w1d_val_to_low_u64"},
					[]any{alSym("bl"), "rt_w1d_u64_to_val"},
					[]any{alSym("adr-lbl-add"), 0, "rt_clo_u64_add", 4},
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
			true,
			xavA64Dump(
				"xfn_a64n2",
				[]any{[]any{alSym("lbl"), "xfn_a64n2"}, []any{alSym("hvc"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction under --strict-unpriv: hvc",
		},
		[]any{
			"a64-neg-priv-smc",
			true,
			xavA64Dump(
				"xfn_a64n3",
				[]any{[]any{alSym("lbl"), "xfn_a64n3"}, []any{alSym("smc"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction under --strict-unpriv: smc",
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
		[]any{
			"a64-neg-d4a-mrs-disallowed-sysreg",
			nil,
			xavA64Dump(
				"xfn_a64n11",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n11"},
					[]any{alSym("mrs-sysreg"), 0, 16512},
					[]any{alSym("ret")},
				},
			),
			"disallowed mrs-sysreg encoding: 16512",
		},
		[]any{
			"a64-neg-d4a-msr-readonly-sysreg",
			nil,
			xavA64Dump(
				"xfn_a64n12",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n12"},
					[]any{alSym("msr-sysreg"), 0, 22816},
					[]any{alSym("ret")},
				},
			),
			"disallowed msr-sysreg encoding: 22816",
		},
		[]any{
			"a64-neg-d4a-msr-from-x28",
			nil,
			xavA64Dump(
				"xfn_a64n13",
				[]any{
					[]any{alSym("lbl"), "xfn_a64n13"},
					[]any{alSym("msr-sysreg"), 28, 24345},
					[]any{alSym("ret")},
				},
			),
			"forbidden msr-sysreg from x28",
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
			true,
			xavA64Dump(
				"xfn_a64m3g",
				[]any{[]any{alSym("lbl"), "xfn_a64m3g"}, []any{alSym("dc-civac"), 0}, []any{alSym("ret")}},
			),
			"forbidden privileged/system instruction under --strict-unpriv: dc-civac",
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
			"catch record field store outside the verified catch-enter sequence",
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
					[]any{alSym("stur-x"), 0, 29, -8},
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
					[]any{alSym("mov-rr"), 9, 0},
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
					[]any{alSym("b"), "xfn:other"},
				},
			),
			"tail branch to xfn:other with unbalanced x29/x30 frame still active",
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
// pointer escape before B4-3; it returns nil, as a TC address left in x0 is a refused result) and the verified
// catch-top spill `stp-pre 9 30` / `ldp-post 9 30` around a call.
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
					[]any{alSym("movz"), 0, 7, 0},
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

// Build a framed function that runs `pre`, tag-4 guards x0, copies it into x9 and calls its code word with `blr`
// (the W6 closure-provenance fixtures vary only how x0 is produced).
// local
func xavA64W6CloCall(fname string, pre []any) []any {
	return xavA64Dump(
		fname,
		append(
			[]any{
				[]any{alSym("lbl"), fname},
				[]any{alSym("stp-pre"), 29, 30, 31, -2},
				[]any{alSym("mov-rr"), 29, 31},
				[]any{alSym("sub-i"), 31, 31, 32},
			},
			append(
				pre,
				[]any{
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("ldur-x"), 17, 0, 12},
					[]any{alSym("cmp-i"), 17, 1},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("blr"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		),
	)
}

// Build a frameless function that runs `pre`, then tail-calls rt_tail_guard (guard code 1 in x11).
// local
func xavA64W6TailGuard(fname string, pre []any) []any {
	return xavA64Dump2(
		fname,
		append(
			[]any{[]any{alSym("lbl"), fname}},
			append(pre, []any{[]any{alSym("movz"), 11, 1, 0}, []any{alSym("b"), "rt_tail_guard"}}),
		),
	)
}

// Negative W6 fixtures (A7 closure provenance, part 1): forged values reaching the tag-4 guard through constants,
// label addresses, ALU results, merges, FP moves, own stack slots, thread-context words and static data loads.
// local
func xavA64NegW6A7CasesA() []any {
	return []any{
		[]any{
			"a64-neg-w6-a7-data-label-blr",
			true,
			xavA64Dump(
				"xfn_t",
				[]any{
					[]any{alSym("lbl"), "xfn_t"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("adr-lbl-add"), 0, "xstr_7", 4},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("blr"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-movz-movk-blr",
			true,
			xavA64W6CloCall(
				"xfn_w6a2",
				[]any{[]any{alSym("movz"), 0, 4, 0}, []any{alSym("movk"), 0, 4096, 1}},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-data-label-br",
			true,
			xavA64Dump(
				"xfn_w6a3",
				[]any{
					[]any{alSym("lbl"), "xfn_w6a3"},
					[]any{alSym("adr-lbl-add"), 0, "xstr_7", 4},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"unvalidated indirect branch br x16",
		},
		[]any{
			"a64-neg-w6-a7-movz-movk-br",
			true,
			xavA64Dump(
				"xfn_w6a4",
				[]any{
					[]any{alSym("lbl"), "xfn_w6a4"},
					[]any{alSym("movz"), 0, 4, 0},
					[]any{alSym("movk"), 0, 4096, 1},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"unvalidated indirect branch br x16",
		},
		[]any{
			"a64-neg-w6-a7-alu-param",
			true,
			xavA64W6CloCall("xfn_w6a5", []any{[]any{alSym("add-i"), 0, 0, 4}}),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-local-label",
			nil,
			xavA64W6CloCall("xfn_w6a6", []any{[]any{alSym("adr-lbl-add"), 0, ".Lx", 4}}),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-fn-entry",
			true,
			xavA64W6CloCall("xfn_w6a7", []any{[]any{alSym("adr-lbl-add"), 0, "xfn_w6a7", 4}}),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-stack-launder",
			true,
			xavA64W6CloCall(
				"xfn_w6a8",
				[]any{
					[]any{alSym("movz"), 0, 4, 0},
					[]any{alSym("movk"), 0, 4096, 1},
					[]any{alSym("stur-x"), 0, 29, -16},
					[]any{alSym("ldur-x"), 0, 29, -16},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-stack-uninit",
			true,
			xavA64W6CloCall("xfn_w6a9", []any{[]any{alSym("ldur-x"), 0, 29, -16}}),
			"read of unwritten stack bytes",
		},
		[]any{
			"a64-neg-w6-a7-stack-partial",
			true,
			xavA64W6CloCall(
				"xfn_w6a10",
				[]any{
					[]any{alSym("stur-x"), 0, 29, -16},
					[]any{alSym("stur-w"), 1, 29, -12},
					[]any{alSym("ldur-x"), 0, 29, -16},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-stack-released",
			true,
			xavA64W6CloCall(
				"xfn_w6a11",
				[]any{
					[]any{alSym("stp-pre"), 0, 1, 31, -2},
					[]any{alSym("ldp-post"), 2, 3, 31, 2},
					[]any{alSym("ldur-x"), 0, 31, -16},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-tc-extra-arg",
			true,
			xavA64W6CloCall(
				"xfn_w6a12",
				[]any{
					[]any{alSym("movz"), 1, 4, 0},
					[]any{alSym("movk"), 1, 4096, 1},
					[]any{alSym("str-x"), 1, 28, 512},
					[]any{alSym("ldr-x"), 0, 28, 512},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-tc-mv-root",
			true,
			xavA64W6CloCall(
				"xfn_w6a13",
				[]any{
					[]any{alSym("movz"), 1, 4, 0},
					[]any{alSym("movk"), 1, 4096, 1},
					[]any{alSym("str-x"), 1, 28, 240},
					[]any{alSym("ldr-x"), 0, 28, 240},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-tc-partial",
			true,
			xavA64W6CloCall(
				"xfn_w6a14",
				[]any{[]any{alSym("str-w"), 1, 28, 512}, []any{alSym("ldr-x"), 0, 28, 512}},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-merge",
			true,
			xavA64W6CloCall(
				"xfn_w6a15",
				[]any{
					[]any{alSym("cbz"), 1, ".La"},
					[]any{alSym("movz"), 0, 4, 0},
					[]any{alSym("movk"), 0, 4096, 1},
					[]any{alSym("lbl"), ".La"},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-csel",
			true,
			xavA64W6CloCall(
				"xfn_w6a16",
				[]any{
					[]any{alSym("movz"), 2, 4, 0},
					[]any{alSym("movk"), 2, 4096, 1},
					[]any{alSym("csel"), 0, 0, 2, "eq"},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-fmov-launder",
			true,
			xavA64W6CloCall(
				"xfn_w6a17",
				[]any{
					[]any{alSym("movz"), 1, 4, 0},
					[]any{alSym("movk"), 1, 4096, 1},
					[]any{alSym("fmov-dx"), 0, 1},
					[]any{alSym("fmov-xd"), 0, 0},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-static-str-load",
			true,
			xavA64W6CloCall(
				"xfn_w6a18",
				[]any{[]any{alSym("adr-lbl-add"), 1, "xstr_7", 2}, []any{alSym("ldur-x"), 0, 1, 6}},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-static-pool-load",
			true,
			xavA64W6CloCall(
				"xfn_w6a19",
				[]any{
					[]any{alSym("adr-lbl"), 1, "xba_dfk_1"},
					[]any{alSym("add-i"), 1, 1, 0},
					[]any{alSym("ldr-x"), 0, 1, 0},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-partial-load",
			true,
			xavA64W6CloCall("xfn_w6a20", []any{[]any{alSym("ldr-w"), 0, 1, 0}}),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-x27-launder",
			true,
			xavA64W6CloCall(
				"xfn_w6a21",
				[]any{
					[]any{alSym("movz"), 1, 4, 0},
					[]any{alSym("movk"), 1, 4096, 1},
					[]any{alSym("str-x"), 1, 27, 0},
					[]any{alSym("ldr-x"), 0, 27, 0},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-unk-ptr-load",
			true,
			xavA64W6CloCall(
				"xfn_w6a22",
				[]any{[]any{alSym("orr-r"), 2, 31, 28}, []any{alSym("ldr-x"), 0, 2, 512}},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-a7-movz-tag4",
			true,
			xavA64W6CloCall("xfn_w6a23", []any{[]any{alSym("movz"), 0, 4100, 0}}),
			"unvalidated indirect call blr x16",
		},
	}
}

// Negative W6 fixtures (A7 closure provenance, part 2): the closure environment x9 and the runtime sinks that call a
// register-supplied closure or code address (rt_call_clo*, rt_b_funcall / rt_b_apply argv[0], rt_tail_guard x10,
// rt_alloc_clo code pointer).
// local
func xavA64NegW6A7CasesB() []any {
	return []any{
		[]any{
			"a64-neg-w6-a7-x9-env-blr",
			true,
			xavA64Dump(
				"xfn_w6b1",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b1"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("adr-lbl-add"), 9, "xstr_7", 4},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("blr"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"closure call blr x16 without a guarded closure environment in x9",
		},
		[]any{
			"a64-neg-w6-a7-x9-env-br",
			true,
			xavA64Dump(
				"xfn_w6b2",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b2"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("movz"), 9, 4, 0},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"closure tail br x16 without a guarded closure environment in x9",
		},
		[]any{
			"a64-neg-w6-a7-x9-env-clobbered",
			true,
			xavA64Dump(
				"xfn_w6b3",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b3"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("add-i"), 9, 9, 0},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("blr"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"closure call blr x16 without a guarded closure environment in x9",
		},
		[]any{
			"a64-neg-w6-a7-call-clo-forged",
			true,
			xavA64Dump(
				"xfn_w6b4",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b4"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("movz"), 0, 4, 0},
					[]any{alSym("movk"), 0, 4096, 1},
					[]any{alSym("movz"), 1, 0, 0},
					[]any{alSym("bl"), "rt_call_clo"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"closure dispatcher rt_call_clo called with an unverified closure value in x0",
		},
		[]any{
			"a64-neg-w6-a7-call-clo-data-label",
			nil,
			xavA64Dump(
				"xfn_w6b5",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b5"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("adr-lbl-add"), 0, "xstr_7", 4},
					[]any{alSym("bl"), "rt_call_clo"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"closure dispatcher rt_call_clo called with an unverified closure value in x0",
		},
		[]any{
			"a64-neg-w6-a7-funcall-argv-forged",
			true,
			xavA64Dump(
				"xfn_w6b6",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b6"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("movz"), 2, 4, 0},
					[]any{alSym("movk"), 2, 4096, 1},
					[]any{alSym("stur-x"), 2, 29, -16},
					[]any{alSym("movz"), 0, 1, 0},
					[]any{alSym("sub-i"), 1, 29, 16},
					[]any{alSym("bl"), "rt_b_funcall"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"closure dispatcher rt_b_funcall called with an unverified closure value in argv[0]",
		},
		[]any{
			"a64-neg-w6-a7-apply-argv-unknown",
			true,
			xavA64Dump(
				"xfn_w6b7",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b7"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("movz"), 0, 2, 0},
					[]any{alSym("bl"), "rt_b_apply"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"closure dispatcher rt_b_apply called with an unverified closure value in argv[0]",
		},
		[]any{
			"a64-neg-w6-a7-tail-guard-int",
			true,
			xavA64W6TailGuard("xfn_w6b8", []any{[]any{alSym("movz"), 10, 4096, 0}}),
			"rt_tail_guard target x10 is not a verified closure code word or function entry",
		},
		[]any{
			"a64-neg-w6-a7-tail-guard-cond",
			true,
			xavA64Dump(
				"xfn_w6b9",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b9"},
					[]any{alSym("movz"), 10, 4096, 0},
					[]any{alSym("movz"), 11, 1, 0},
					[]any{alSym("cbz"), 0, "rt_tail_guard"},
					[]any{alSym("ret")},
				},
			),
			"rt_tail_guard target x10 is not a verified closure code word or function entry",
		},
		[]any{
			"a64-neg-w6-a7-tail-guard-disp",
			true,
			xavA64W6TailGuard(
				"xfn_w6b10",
				[]any{
					[]any{alSym("adr-lbl"), 10, "rt_call_clo"},
					[]any{alSym("movz"), 0, 4, 0},
					[]any{alSym("movk"), 0, 4096, 1},
				},
			),
			"rt_tail_guard target x10 is not a verified closure code word or function entry",
		},
		[]any{
			"a64-neg-w6-a7-tail-guard-trap",
			nil,
			xavA64W6TailGuard("xfn_w6b11", []any{[]any{alSym("adr-lbl"), 10, "rt_unwind_return"}}),
			"rt_tail_guard target x10 is not a verified closure code word or function entry",
		},
		[]any{
			"a64-neg-w6-a7-tail-guard-self",
			nil,
			xavA64W6TailGuard("xfn_w6b12", []any{[]any{alSym("adr-lbl"), 10, "rt_tail_guard"}}),
			"rt_tail_guard target x10 is not a verified closure code word or function entry",
		},
		[]any{
			"a64-neg-w6-a7-tail-guard-no-env",
			true,
			xavA64W6TailGuard(
				"xfn_w6b13",
				[]any{
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", "rt_err_notfn"},
					[]any{alSym("ldur-x"), 10, 0, 4},
				},
			),
			"rt_tail_guard target x10 is not a verified closure code word or function entry",
		},
		[]any{
			"a64-neg-w6-a7-alloc-clo-int",
			true,
			xavA64Dump(
				"xfn_w6b14",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b14"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("movz"), 1, 1, 0},
					[]any{alSym("movz"), 2, 1, 0},
					[]any{alSym("movz"), 3, 7, 0},
					[]any{alSym("bl"), "rt_alloc_clo"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"rt_alloc_clo code pointer x0 is not a verified function entry",
		},
		[]any{
			"a64-neg-w6-a7-alloc-clo-disp",
			true,
			xavA64Dump(
				"xfn_w6b15",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b15"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("adr-lbl"), 0, "rt_b_funcall"},
					[]any{alSym("bl"), "rt_alloc_clo"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"rt_alloc_clo code pointer x0 is not a verified function entry",
		},
		[]any{
			"a64-neg-w6-a7-alloc-clo-data",
			true,
			xavA64Dump(
				"xfn_w6b16",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b16"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("adr-lbl"), 0, "xstr_7"},
					[]any{alSym("bl"), "rt_alloc_clo"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"rt_alloc_clo code pointer x0 is not a verified function entry",
		},
		[]any{
			"a64-neg-w6-a7-alloc-clo-entry-plus",
			true,
			xavA64Dump2(
				"xfn_w6b17",
				[]any{
					[]any{alSym("lbl"), "xfn_w6b17"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("adr-lbl"), 0, "xfn_w6sib"},
					[]any{alSym("add-i"), 0, 0, 4},
					[]any{alSym("bl"), "rt_alloc_clo"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"rt_alloc_clo code pointer x0 is not a verified function entry",
		},
	}
}

// Negative W6 fixtures (A6): unsaved writes of the callee-saved FP/SIMD registers d8..d15 (scalar, load, NEON lane and
// vector destinations), wrong-slot / partial / overwritten restores, and tail exits with a dirty register.
// local
func xavA64NegW6A6Cases() []any {
	return []any{
		[]any{
			"a64-neg-w6-a6-fmov-dx-d8",
			true,
			xavA64Dump(
				"xfn_t",
				[]any{[]any{alSym("lbl"), "xfn_t"}, []any{alSym("fmov-dx"), 8, 0}, []any{alSym("ret")}},
			),
			"unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-fadd-d8",
			true,
			xavA64Dump(
				"xfn_t",
				[]any{[]any{alSym("lbl"), "xfn_t"}, []any{alSym("fadd-d"), 8, 0, 1}, []any{alSym("ret")}},
			),
			"unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-ldr-q8",
			true,
			xavA64Dump(
				"xfn_t",
				[]any{[]any{alSym("lbl"), "xfn_t"}, []any{alSym("ldr-q"), 8, 0, 0}, []any{alSym("ret")}},
			),
			"unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-movi0-d8",
			true,
			xavA64Dump(
				"xfn_t",
				[]any{[]any{alSym("lbl"), "xfn_t"}, []any{alSym("v-movi0"), 8}, []any{alSym("ret")}},
			),
			"unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-dup-elt-d15",
			true,
			xavA64Dump(
				"xfn_w6c5",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c5"},
					[]any{alSym("v-dup-elt"), alSym("s4"), 15, 0, 1},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register(s) mask=16384",
		},
		[]any{
			"a64-neg-w6-a6-v-add-d9",
			true,
			xavA64Dump(
				"xfn_w6c6",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c6"},
					[]any{alSym("v-add"), alSym("s4"), 9, 0, 1},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register(s) mask=256",
		},
		[]any{
			"a64-neg-w6-a6-scvtf-d12",
			true,
			xavA64Dump(
				"xfn_w6c7",
				[]any{[]any{alSym("lbl"), "xfn_w6c7"}, []any{alSym("scvtf-dx"), 12, 0}, []any{alSym("ret")}},
			),
			"unrestored callee-saved register(s) mask=2048",
		},
		[]any{
			"a64-neg-w6-a6-fmadd-d13",
			true,
			xavA64Dump(
				"xfn_w6c8",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c8"},
					[]any{alSym("fmadd-d"), 13, 0, 1, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register(s) mask=4096",
		},
		[]any{
			"a64-neg-w6-a6-ldp-d-unsaved",
			true,
			xavA64Dump(
				"xfn_w6c9",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c9"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stp-off"), 0, 1, 29, -2},
					[]any{alSym("ldp-d-off"), 10, 11, 29, -2},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register(s) mask=1536",
		},
		[]any{
			"a64-neg-w6-a6-wrong-slot",
			true,
			xavA64Dump(
				"xfn_w6c10",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c10"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stur-d"), 8, 29, -16},
					[]any{alSym("stur-x"), 0, 29, -8},
					[]any{alSym("fmov-dx"), 8, 0},
					[]any{alSym("ldur-d"), 8, 29, -8},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-partial-restore",
			true,
			xavA64Dump(
				"xfn_w6c11",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c11"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stur-d"), 8, 29, -16},
					[]any{alSym("fmov-dx"), 8, 0},
					[]any{alSym("ldur-s"), 8, 29, -16},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-save-overwritten",
			true,
			xavA64Dump(
				"xfn_w6c12",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c12"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stur-d"), 8, 29, -16},
					[]any{alSym("fmov-dx"), 8, 0},
					[]any{alSym("stur-x"), 0, 29, -16},
					[]any{alSym("ldur-d"), 8, 29, -16},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-dirty-save",
			true,
			xavA64Dump(
				"xfn_w6c13",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c13"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("fmov-dx"), 8, 0},
					[]any{alSym("stur-d"), 8, 29, -16},
					[]any{alSym("ldur-d"), 8, 29, -16},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-gpr-restore-keeps-fp",
			true,
			xavA64Dump(
				"xfn_w6c14",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c14"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stur-x"), 19, 29, -16},
					[]any{alSym("movz"), 19, 1, 0},
					[]any{alSym("fmov-dx"), 8, 0},
					[]any{alSym("ldur-x"), 19, 29, -16},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-q-save-clobbered",
			true,
			xavA64Dump(
				"xfn_w6c15",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c15"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 32},
					[]any{alSym("stur-q"), 8, 29, -32},
					[]any{alSym("v-add"), alSym("s4"), 8, 0, 1},
					[]any{alSym("stur-x"), 0, 29, -32},
					[]any{alSym("ldur-q"), 8, 29, -32},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-tail-dirty",
			nil,
			xavA64Dump(
				"xfn_w6c16",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c16"},
					[]any{alSym("fmov-dd"), 8, 0},
					[]any{alSym("b"), "xfn:other"},
				},
			),
			"tail branch to xfn:other with unrestored callee-saved register(s) mask=128",
		},
		[]any{
			"a64-neg-w6-a6-cond-tail-dirty",
			nil,
			xavA64Dump(
				"xfn_w6c17",
				[]any{
					[]any{alSym("lbl"), "xfn_w6c17"},
					[]any{alSym("fsqrt-d"), 14, 0},
					[]any{alSym("cbz"), 0, "xfn:other"},
					[]any{alSym("fmov-dd"), 14, 0},
					[]any{alSym("ret")},
				},
			),
			"conditional tail branch to xfn:other with unrestored callee-saved register(s) mask=8192",
		},
	}
}

// Negative W6 fixtures (A8 fused unwind tail, bonus red team): the fused `ldp-off 29 16 9 1` tail needs a verified
// catch top, runtime cells and code labels are not loadable by `adr-ldr-x`, and nothing may be stored through a static
// label address (jump tables, static closures, code and literals live in the writable image).
// local
func xavA64NegW6BCases() []any {
	return []any{
		[]any{
			"a64-neg-w6-a8-fused-tail-unverified",
			true,
			xavA64Dump(
				"xfn_w6d1",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d1"},
					[]any{alSym("ldp-off"), 29, 16, 9, 1},
					[]any{alSym("mov-rr"), 31, 16},
					[]any{alSym("ldr-x"), 16, 9, 24},
					[]any{alSym("br"), 16},
				},
			),
			"catch unwind tail without verified non-null catch-top in x9",
		},
		[]any{
			"a64-neg-w6-a8-fused-not-tail",
			true,
			xavA64Dump(
				"xfn_w6d2",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d2"},
					[]any{alSym("ldr-x"), 9, 28, 208},
					[]any{alSym("cbz"), 9, "rt_unwind_return"},
					[]any{alSym("ldp-off"), 29, 16, 9, 1},
					[]any{alSym("mov-rr"), 31, 16},
					[]any{alSym("ret")},
				},
			),
			"corrupted frame pointer x29",
		},
		[]any{
			"a64-neg-w6-adr-ldr-main-tc",
			true,
			xavA64Dump(
				"xfn_w6d3",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d3"},
					[]any{alSym("adr-ldr-x"), 0, "rt_sa_main_tc"},
					[]any{alSym("str-x"), 1, 0, 504},
					[]any{alSym("ret")},
				},
			),
			"forbidden adr-ldr-x of runtime cell: rt_sa_main_tc",
		},
		[]any{
			"a64-neg-w6-adr-lbl-main-tc",
			nil,
			xavA64Dump(
				"xfn_w6d4",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d4"},
					[]any{alSym("adr-lbl"), 0, "rt_sa_main_tc"},
					[]any{alSym("ldr-x"), 0, 0, 0},
					[]any{alSym("str-x"), 1, 0, 504},
					[]any{alSym("ret")},
				},
			),
			"forbidden adr-lbl of runtime data or internal label: rt_sa_main_tc",
		},
		[]any{
			"a64-neg-w6-adr-lbl-rt-internal",
			nil,
			xavA64Dump(
				"xfn_w6d5",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d5"},
					[]any{alSym("adr-lbl"), 0, "rt_gc_run"},
					[]any{alSym("ret")},
				},
			),
			"forbidden adr-lbl of runtime data or internal label: rt_gc_run",
		},
		[]any{
			"a64-neg-w6-adr-ldr-jtbl",
			nil,
			xavA64Dump(
				"xfn_w6d6",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d6"},
					[]any{alSym("adr-ldr-x"), 0, "xjtbl_w6"},
					[]any{alSym("ret")},
				},
			),
			"forbidden adr-ldr-x of code or jump-table label: xjtbl_w6",
		},
		[]any{
			"a64-neg-w6-adr-ldr-fn-entry",
			nil,
			xavA64Dump(
				"xfn_w6d7",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d7"},
					[]any{alSym("adr-ldr-x"), 0, "xfn_w6d7"},
					[]any{alSym("ret")},
				},
			),
			"forbidden adr-ldr-x of code or jump-table label: xfn_w6d7",
		},
		[]any{
			"a64-neg-w6-adr-ldr-local",
			nil,
			xavA64Dump(
				"xfn_w6d8",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d8"},
					[]any{alSym("adr-ldr-x"), 0, ".Lx"},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"forbidden adr-ldr-x of code or jump-table label: .Lx",
		},
		[]any{
			"a64-neg-w6-jtbl-overwrite",
			true,
			xavA64JtblDump(
				"xfn_w6d9",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d9"},
					[]any{alSym("adr-lbl"), 1, "xjtbl_w6d9"},
					[]any{alSym("movz"), 2, 4096, 0},
					[]any{alSym("str-x"), 2, 1, 0},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("adr-lbl"), 16, "xjtbl_w6d9"},
					[]any{alSym("ldr-rx"), 16, 16, 0, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), "xjta_w6d9"},
					[]any{alSym("ret")},
				},
				[]any{[]any{"xjtbl_w6d9", "xjta_w6d9"}},
			),
			"forbidden store through static code/data label address x1",
		},
		[]any{
			"a64-neg-w6-static-clo-overwrite",
			true,
			xavA64W6CloCall(
				"xfn_w6d10",
				[]any{
					[]any{alSym("adr-lbl"), 1, "xclo_w6"},
					[]any{alSym("movz"), 2, 4096, 0},
					[]any{alSym("str-x"), 2, 1, 8},
					[]any{alSym("adr-lbl-add"), 0, "xclo_w6", 4},
				},
			),
			"forbidden store through static code/data label address x1",
		},
		[]any{
			"a64-neg-w6-code-overwrite",
			true,
			xavA64Dump(
				"xfn_w6d11",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d11"},
					[]any{alSym("adr-lbl"), 0, "xfn_w6d11"},
					[]any{alSym("str-x"), 1, 0, 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden store through static code/data label address x0",
		},
		[]any{
			"a64-neg-w6-static-derived-store",
			true,
			xavA64Dump(
				"xfn_w6d12",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d12"},
					[]any{alSym("adr-lbl-add"), 1, "xclo_w6", 4},
					[]any{alSym("add-i"), 2, 1, 4},
					[]any{alSym("stp-off"), 3, 4, 2, 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-literal-store",
			true,
			xavA64Dump(
				"xfn_w6d13",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d13"},
					[]any{alSym("adr-lbl-add"), 1, "xstr_7", 2},
					[]any{alSym("str-b"), 0, 1, 14},
					[]any{alSym("ret")},
				},
			),
			"forbidden store through static code/data label address x1",
		},
		[]any{
			"a64-neg-w6-static-atomic",
			true,
			xavA64Dump(
				"xfn_w6d14",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d14"},
					[]any{alSym("adr-lbl"), 2, "xjtbl_w6"},
					[]any{alSym("ldaddal-x"), 0, 1, 2},
					[]any{alSym("ret")},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-static-loaded-base",
			true,
			xavA64Dump(
				"xfn_w6d15",
				[]any{
					[]any{alSym("lbl"), "xfn_w6d15"},
					[]any{alSym("adr-lbl"), 1, "xjtbl_w6"},
					[]any{alSym("ldr-x"), 2, 1, 0},
					[]any{alSym("str-x"), 0, 2, 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden store through static code/data label address x2",
		},
	}
}

// Build a real-shaped catch function: a 144-byte frame saving x19..x25 and d8..d15, the compiler catch-enter sequence
// installing handler `.Lh`, the protected code `mid`, the record pop, and a handler running `hnd` before restoring every
// callee-saved register and joining the epilogue.
// local
func xavA64W6CatchFn(fname string, mid []any, hnd []any) []any {
	return xavA64Dump(
		fname,
		append(
			[]any{[]any{alSym("lbl"), fname}},
			append(
				[]any{
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 144},
					[]any{alSym("stp-off"), 20, 19, 29, -3},
					[]any{alSym("stp-off"), 22, 21, 29, -5},
					[]any{alSym("stp-off"), 24, 23, 29, -7},
					[]any{alSym("stur-x"), 25, 29, -72},
					[]any{alSym("stp-d-off"), 9, 8, 29, -11},
					[]any{alSym("stp-d-off"), 11, 10, 29, -13},
					[]any{alSym("stp-d-off"), 13, 12, 29, -15},
					[]any{alSym("stp-d-off"), 15, 14, 29, -17},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("cbz"), 1, ".Li"},
					[]any{alSym("add-i"), 2, 1, 32},
					[]any{alSym("add-i12"), 0, 28, 15},
					[]any{alSym("add-i"), 0, 0, 1952},
					[]any{alSym("cmp-r"), 2, 0},
					[]any{alSym("bcond"), "cs", ".Lf"},
					[]any{alSym("b"), ".Lg"},
					[]any{alSym("lbl"), ".Li"},
					[]any{alSym("add-i12"), 2, 28, 2},
					[]any{alSym("add-i"), 2, 2, 512},
					[]any{alSym("lbl"), ".Lg"},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("str-x"), 0, 2, 16},
					[]any{alSym("adr-lbl"), 0, ".Lh"},
					[]any{alSym("str-x"), 0, 2, 24},
					[]any{alSym("str-x"), 2, 28, 208},
				},
				append(
					mid,
					append(
						[]any{
							[]any{alSym("ldr-x"), 16, 28, 208},
							[]any{alSym("ldr-x"), 16, 16, 0},
							[]any{alSym("str-x"), 16, 28, 208},
							[]any{alSym("b"), ".Lj"},
							[]any{alSym("lbl"), ".Lh"},
						},
						append(
							hnd,
							[]any{
								[]any{alSym("ldp-off"), 20, 19, 29, -3},
								[]any{alSym("ldp-off"), 22, 21, 29, -5},
								[]any{alSym("ldp-off"), 24, 23, 29, -7},
								[]any{alSym("ldur-x"), 25, 29, -72},
								[]any{alSym("ldp-d-off"), 9, 8, 29, -11},
								[]any{alSym("ldp-d-off"), 11, 10, 29, -13},
								[]any{alSym("ldp-d-off"), 13, 12, 29, -15},
								[]any{alSym("ldp-d-off"), 15, 14, 29, -17},
								[]any{alSym("lbl"), ".Lj"},
								[]any{alSym("mov-rr"), 31, 29},
								[]any{alSym("ldp-post"), 29, 30, 31, 2},
								[]any{alSym("ret")},
								[]any{alSym("lbl"), ".Lf"},
								[]any{alSym("bl"), "rt_err_catch_depth"},
								[]any{alSym("brk"), 0},
							},
						),
					),
				),
			),
		),
	)
}

// Build a small framed function that installs a catch record with handler `.Lh` and then runs `tail-insts`.
// local
func xavA64W6InstallThen(fname string, tailInsts []any) []any {
	return xavA64Dump(
		fname,
		append(
			[]any{[]any{alSym("lbl"), fname}},
			append(
				[]any{
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("add-i"), 2, 1, 32},
					[]any{alSym("add-i12"), 0, 28, 15},
					[]any{alSym("add-i"), 0, 0, 1952},
					[]any{alSym("cmp-r"), 2, 0},
					[]any{alSym("bcond"), "cs", ".Lh"},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("str-x"), 0, 2, 16},
					[]any{alSym("adr-lbl"), 0, ".Lh"},
					[]any{alSym("str-x"), 0, 2, 24},
					[]any{alSym("str-x"), 2, 28, 208},
				},
				append(
					tailInsts,
					[]any{
						[]any{alSym("lbl"), ".Lh"},
						[]any{alSym("mov-rr"), 31, 29},
						[]any{alSym("ldp-post"), 29, 30, 31, 2},
						[]any{alSym("ret")},
					},
				),
			),
		),
	)
}

// Negative W6 fixtures (catch handlers, bonus red team): a handler block entered only by the unwinder is verified with
// the unwind-entry state, record fields change only through the exact catch-enter sequence, an installed record pins
// the frame (no ret, tail exit or inline unwind tail), and every potential throw needs a known handler stack.
// local
func xavA64NegW6CatchCases() []any {
	return []any{
		[]any{
			"a64-neg-w6-handler-x18",
			true,
			xavA64W6CatchFn(
				"xfn_w6e1",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 18, 0, 0}},
			),
			"forbidden write to platform register x18",
		},
		[]any{
			"a64-neg-w6-handler-private-tc",
			true,
			xavA64W6CatchFn(
				"xfn_w6e2",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("str-x"), 0, 28, 504}},
			),
			"forbidden write to private TC slot [x28 + 504]",
		},
		[]any{
			"a64-neg-w6-handler-below-sp",
			true,
			xavA64W6CatchFn(
				"xfn_w6e3",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("stur-x"), 0, 31, -16}},
			),
			"write below stack pointer sp",
		},
		[]any{
			"a64-neg-w6-handler-save-overwritten",
			true,
			xavA64W6CatchFn(
				"xfn_w6e4",
				[]any{[]any{alSym("stur-x"), 0, 29, -16}, []any{alSym("bl"), "rt_b_car"}},
				nil,
			),
			"ret with unrestored callee-saved register(s) mask=1",
		},
		[]any{
			"a64-neg-w6-handler-rewritten",
			true,
			xavA64W6CatchFn(
				"xfn_w6e5",
				[]any{
					[]any{alSym("add-i12"), 3, 28, 2},
					[]any{alSym("add-i"), 3, 3, 512},
					[]any{alSym("adr-lbl"), 0, ".Lj"},
					[]any{alSym("str-x"), 0, 3, 24},
					[]any{alSym("bl"), "rt_b_car"},
				},
				nil,
			),
			"catch record field store outside the verified catch-enter sequence",
		},
		[]any{
			"a64-neg-w6-record-sp-rewritten",
			true,
			xavA64W6CatchFn(
				"xfn_w6e6",
				[]any{
					[]any{alSym("sub-i"), 0, 31, 16},
					[]any{alSym("str-x"), 0, 2, 16},
					[]any{alSym("bl"), "rt_b_car"},
				},
				nil,
			),
			"forbidden store escaping TC/frame/stack pointer to memory",
		},
		[]any{
			"a64-neg-w6-throw-above-record-sp",
			true,
			xavA64W6CatchFn(
				"xfn_w6e7",
				[]any{
					[]any{alSym("add-i"), 31, 31, 16},
					[]any{alSym("bl"), "rt_b_car"},
					[]any{alSym("sub-i"), 31, 31, 16},
				},
				nil,
			),
			"potential throw outside the frame of its installed catch record",
		},
		[]any{
			"a64-neg-w6-handler-stack-unknown",
			true,
			xavA64W6CatchFn(
				"xfn_w6e8",
				[]any{
					[]any{alSym("ldr-x"), 5, 28, 208},
					[]any{alSym("str-x"), 5, 28, 208},
					[]any{alSym("bl"), "rt_b_car"},
				},
				nil,
			),
			"potential throw with an unknown catch handler stack",
		},
		[]any{
			"a64-neg-w6-ret-record-installed",
			true,
			xavA64W6InstallThen(
				"xfn_w6e9",
				[]any{
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"ret with own catch record still installed",
		},
		[]any{
			"a64-neg-w6-tail-record-installed",
			nil,
			xavA64W6InstallThen(
				"xfn_w6e10",
				[]any{
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("b"), "xfn:other"},
				},
			),
			"tail branch to xfn:other with own catch record still installed",
		},
		[]any{
			"a64-neg-w6-unwind-tail-record-installed",
			true,
			xavA64W6InstallThen(
				"xfn_w6e11",
				[]any{
					[]any{alSym("ldr-x"), 9, 28, 208},
					[]any{alSym("cbz"), 9, "rt_unwind_return"},
					[]any{alSym("ldr-x"), 29, 9, 8},
					[]any{alSym("ldr-x"), 16, 9, 16},
					[]any{alSym("mov-rr"), 31, 16},
					[]any{alSym("ldr-x"), 16, 9, 24},
					[]any{alSym("br"), 16},
				},
			),
			"catch unwind tail with own catch record still installed",
		},
		[]any{
			"a64-neg-w6-handler-stack-merge",
			true,
			xavA64W6InstallThen(
				"xfn_w6e12",
				[]any{
					[]any{alSym("cbz"), 3, ".Lm"},
					[]any{alSym("ldr-x"), 16, 28, 208},
					[]any{alSym("ldr-x"), 16, 16, 0},
					[]any{alSym("str-x"), 16, 28, 208},
					[]any{alSym("lbl"), ".Lm"},
					[]any{alSym("nop")},
				},
			),
			"catch handler stack mismatch at CFG merge",
		},
		[]any{
			"a64-neg-w6-catch-enter-reordered",
			true,
			xavA64Dump(
				"xfn_w6e13",
				[]any{
					[]any{alSym("lbl"), "xfn_w6e13"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("add-i"), 2, 1, 32},
					[]any{alSym("add-i12"), 0, 28, 15},
					[]any{alSym("add-i"), 0, 0, 1952},
					[]any{alSym("cmp-r"), 2, 0},
					[]any{alSym("bcond"), "cs", ".Lh"},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("adr-lbl"), 3, ".Lh"},
					[]any{alSym("str-x"), 0, 2, 16},
					[]any{alSym("str-x"), 3, 2, 24},
					[]any{alSym("str-x"), 2, 28, 208},
					[]any{alSym("lbl"), ".Lh"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"catch record field store outside the verified catch-enter sequence",
		},
		[]any{
			"a64-neg-w6-catch-enter-frameless",
			true,
			xavA64Dump(
				"xfn_w6e14",
				[]any{
					[]any{alSym("lbl"), "xfn_w6e14"},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("add-i"), 2, 1, 32},
					[]any{alSym("add-i12"), 0, 28, 15},
					[]any{alSym("add-i"), 0, 0, 1952},
					[]any{alSym("cmp-r"), 2, 0},
					[]any{alSym("bcond"), "cs", ".Lh"},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("str-x"), 0, 2, 16},
					[]any{alSym("adr-lbl"), 0, ".Lh"},
					[]any{alSym("str-x"), 0, 2, 24},
					[]any{alSym("str-x"), 2, 28, 208},
					[]any{alSym("ldr-x"), 16, 28, 208},
					[]any{alSym("ldr-x"), 16, 16, 0},
					[]any{alSym("str-x"), 16, 28, 208},
					[]any{alSym("lbl"), ".Lh"},
					[]any{alSym("ret")},
				},
			),
			"catch record installed outside an active x29 frame",
		},
		[]any{
			"a64-neg-w6-paired-catch-enter-alias",
			true,
			xavA64Dump(
				"xfn_w6e15",
				[]any{
					[]any{alSym("lbl"), "xfn_w6e15"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("add-i"), 2, 1, 32},
					[]any{alSym("add-i12"), 0, 28, 15},
					[]any{alSym("add-i"), 0, 0, 1952},
					[]any{alSym("cmp-r"), 2, 0},
					[]any{alSym("bcond"), "cs", ".Lh"},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("adr-lbl"), 0, ".Lh"},
					[]any{alSym("stp-off"), 0, 0, 2, 2},
					[]any{alSym("str-x"), 2, 28, 208},
					[]any{alSym("lbl"), ".Lh"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"catch record field store outside the verified catch-enter sequence",
		},
	}
}

// Build a framed function (32-byte locals) running `body`; used by the review fixtures.
// local
func xavA64W6Framed(fname string, body []any) []any {
	return xavA64Dump(
		fname,
		append(
			[]any{
				[]any{alSym("lbl"), fname},
				[]any{alSym("stp-pre"), 29, 30, 31, -2},
				[]any{alSym("mov-rr"), 29, 31},
				[]any{alSym("sub-i"), 31, 31, 32},
			},
			append(
				body,
				[]any{
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		),
	)
}

// Negative W6 fixtures (independent review of the W6 hardening): register-offset index operands, static-address taint
// laundered through stack/TC words or FP registers, and catch records re-installed while live or built from a stale top.
// local
func xavA64NegW6ReviewCases() []any {
	return []any{
		[]any{
			"a64-neg-w6-rv-ldr-rx-frame-index",
			true,
			xavA64W6CloCall(
				"xfn_w6f1",
				[]any{
					[]any{alSym("movz"), 2, 4, 0},
					[]any{alSym("movk"), 2, 4096, 1},
					[]any{alSym("stur-x"), 2, 29, -16},
					[]any{alSym("movz"), 1, 65520, 0},
					[]any{alSym("movk"), 1, 65535, 1},
					[]any{alSym("movk"), 1, 65535, 2},
					[]any{alSym("movk"), 1, 65535, 3},
					[]any{alSym("ldr-rx"), 0, 1, 29, 0},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-rv-ldr-rx-tc-index",
			true,
			xavA64W6CloCall(
				"xfn_w6f2",
				[]any{
					[]any{alSym("movz"), 2, 4, 0},
					[]any{alSym("movk"), 2, 4096, 1},
					[]any{alSym("str-x"), 2, 28, 512},
					[]any{alSym("movz"), 1, 512, 0},
					[]any{alSym("ldr-rx"), 0, 1, 28, 0},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-rv-ldr-rx-static-index",
			true,
			xavA64W6CloCall(
				"xfn_w6f3",
				[]any{
					[]any{alSym("adr-lbl-add"), 1, "xstr_7", 2},
					[]any{alSym("movz"), 2, 6, 0},
					[]any{alSym("ldr-rx"), 0, 2, 1, 0},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-rv-str-rx-frame-index",
			true,
			xavA64W6Framed(
				"xfn_w6f4",
				[]any{[]any{alSym("movz"), 1, 40, 0}, []any{alSym("str-rx"), 0, 1, 29, 0}},
			),
			"forbidden indexed store with frame/stack/TC index x29",
		},
		[]any{
			"a64-neg-w6-rv-str-rx-tc-index",
			true,
			xavA64Dump(
				"xfn_w6f5",
				[]any{
					[]any{alSym("lbl"), "xfn_w6f5"},
					[]any{alSym("movz"), 1, 504, 0},
					[]any{alSym("str-rx"), 0, 1, 28, 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden indexed store with frame/stack/TC index x28",
		},
		[]any{
			"a64-neg-w6-rv-str-rx-stack-index",
			true,
			xavA64W6Framed(
				"xfn_w6f6",
				[]any{
					[]any{alSym("mov-rr"), 2, 31},
					[]any{alSym("movz"), 1, 48, 0},
					[]any{alSym("str-rw"), 0, 1, 2, 0},
				},
			),
			"forbidden indexed store with frame/stack/TC index x2",
		},
		[]any{
			"a64-neg-w6-rv-str-rx-static-index",
			true,
			xavA64Dump(
				"xfn_w6f7",
				[]any{
					[]any{alSym("lbl"), "xfn_w6f7"},
					[]any{alSym("adr-lbl"), 1, "xjtbl_w6"},
					[]any{alSym("movz"), 2, 0, 0},
					[]any{alSym("str-rx"), 0, 2, 1, 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden store through static code/data label address x1",
		},
		[]any{
			"a64-neg-w6-rv-sa-stack-spill",
			true,
			xavA64W6Framed(
				"xfn_w6f8",
				[]any{
					[]any{alSym("adr-lbl"), 1, "xjtbl_w6"},
					[]any{alSym("stur-x"), 1, 29, -16},
					[]any{alSym("ldur-x"), 2, 29, -16},
					[]any{alSym("str-x"), 0, 2, 0},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-rv-sa-tc-spill",
			true,
			xavA64Dump(
				"xfn_w6f9",
				[]any{
					[]any{alSym("lbl"), "xfn_w6f9"},
					[]any{alSym("adr-lbl"), 1, "xjtbl_w6"},
					[]any{alSym("str-x"), 1, 28, 512},
					[]any{alSym("ldr-x"), 2, 28, 512},
					[]any{alSym("str-x"), 0, 2, 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-rv-sa-partial-spill",
			true,
			xavA64W6Framed(
				"xfn_w6f10",
				[]any{
					[]any{alSym("adr-lbl"), 1, "xjtbl_w6"},
					[]any{alSym("stur-x"), 1, 29, -16},
					[]any{alSym("stur-w"), 3, 29, -16},
					[]any{alSym("ldur-x"), 2, 29, -16},
					[]any{alSym("str-x"), 0, 2, 0},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-rv-sa-below-sp",
			true,
			xavA64W6Framed(
				"xfn_w6f11",
				[]any{
					[]any{alSym("stp-pre"), 3, 4, 31, -2},
					[]any{alSym("ldp-post"), 3, 4, 31, 2},
					[]any{alSym("ldur-x"), 2, 31, -16},
					[]any{alSym("str-x"), 0, 2, 0},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-rv-sa-fmov",
			true,
			xavA64Dump(
				"xfn_w6f12",
				[]any{
					[]any{alSym("lbl"), "xfn_w6f12"},
					[]any{alSym("adr-lbl"), 1, "xjtbl_w6"},
					[]any{alSym("fmov-dx"), 0, 1},
					[]any{alSym("fmov-xd"), 2, 0},
					[]any{alSym("str-x"), 0, 2, 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-rv-sa-scvtf",
			true,
			xavA64Dump(
				"xfn_w6f13",
				[]any{
					[]any{alSym("lbl"), "xfn_w6f13"},
					[]any{alSym("adr-lbl"), 1, "xclo_w6"},
					[]any{alSym("scvtf-dx"), 0, 1},
					[]any{alSym("fadd-d"), 3, 0, 4},
					[]any{alSym("fcvtzs-xd"), 2, 3},
					[]any{alSym("str-x"), 0, 2, 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-rv-sa-fp-reload",
			true,
			xavA64W6Framed(
				"xfn_w6f14",
				[]any{
					[]any{alSym("adr-lbl"), 1, "xjtbl_w6"},
					[]any{alSym("stur-x"), 1, 29, -16},
					[]any{alSym("ldur-d"), 0, 29, -16},
					[]any{alSym("fmov-xd"), 2, 0},
					[]any{alSym("str-x"), 0, 2, 0},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-rv-sa-fp-spill",
			true,
			xavA64W6Framed(
				"xfn_w6f21",
				[]any{
					[]any{alSym("adr-lbl"), 1, "xjtbl_w6"},
					[]any{alSym("fmov-dx"), 0, 1},
					[]any{alSym("stur-d"), 0, 29, -16},
					[]any{alSym("ldur-x"), 2, 29, -16},
					[]any{alSym("str-x"), 0, 2, 0},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-rv-sa-neon-lane",
			true,
			xavA64Dump(
				"xfn_w6f22",
				[]any{
					[]any{alSym("lbl"), "xfn_w6f22"},
					[]any{alSym("adr-lbl"), 1, "xjtbl_w6"},
					[]any{alSym("v-dup-gpr"), alSym("d2"), 0, 1},
					[]any{alSym("v-umov-d"), 2, 0, 1},
					[]any{alSym("str-x"), 0, 2, 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-w6-rv-sa-spill-static-load",
			true,
			xavA64W6CloCall(
				"xfn_w6f15",
				[]any{
					[]any{alSym("adr-lbl-add"), 1, "xstr_7", 2},
					[]any{alSym("stur-x"), 1, 29, -16},
					[]any{alSym("ldur-x"), 2, 29, -16},
					[]any{alSym("ldur-x"), 0, 2, 6},
				},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-w6-rv-reinstall-initial-frame",
			true,
			xavA64W6Framed(
				"xfn_w6f16",
				[]any{
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("cbz"), 1, ".Li"},
					[]any{alSym("b"), ".Lo"},
					[]any{alSym("lbl"), ".Li"},
					[]any{alSym("add-i12"), 2, 28, 2},
					[]any{alSym("add-i"), 2, 2, 512},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("str-x"), 0, 2, 16},
					[]any{alSym("adr-lbl"), 0, ".Lo"},
					[]any{alSym("str-x"), 0, 2, 24},
					[]any{alSym("str-x"), 2, 28, 208},
					[]any{alSym("ldr-x"), 5, 28, 208},
					[]any{alSym("add-i12"), 3, 28, 2},
					[]any{alSym("add-i"), 3, 3, 512},
					[]any{alSym("stp-off"), 5, 29, 3, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("str-x"), 0, 3, 16},
					[]any{alSym("adr-lbl"), 0, ".Lo"},
					[]any{alSym("str-x"), 0, 3, 24},
					[]any{alSym("str-x"), 3, 28, 208},
					[]any{alSym("lbl"), ".Lo"},
				},
			),
			"TC initial catch frame installed while the catch top may be non-null",
		},
		[]any{
			"a64-neg-w6-rv-reinstall-record",
			true,
			xavA64W6InstallThen(
				"xfn_w6f17",
				[]any{
					[]any{alSym("ldr-x"), 5, 28, 208},
					[]any{alSym("stp-off"), 5, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("str-x"), 0, 2, 16},
					[]any{alSym("adr-lbl"), 0, ".Lh"},
					[]any{alSym("str-x"), 0, 2, 24},
					[]any{alSym("str-x"), 2, 28, 208},
				},
			),
			"forbidden store escaping TC/frame/stack pointer to memory",
		},
		[]any{
			"a64-neg-w6-rv-record-stale-top",
			true,
			xavA64W6InstallThen(
				"xfn_w6f18",
				[]any{
					[]any{alSym("add-i"), 3, 1, 32},
					[]any{alSym("movz"), 12, 63392, 0},
					[]any{alSym("add-r"), 11, 28, 12},
					[]any{alSym("cmp-r"), 3, 11},
					[]any{alSym("bcond"), "cs", "rt_err_catch_depth"},
					[]any{alSym("stp-off"), 1, 29, 3, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("str-x"), 0, 3, 16},
					[]any{alSym("adr-lbl"), 0, ".Lh"},
					[]any{alSym("str-x"), 0, 3, 24},
					[]any{alSym("str-x"), 3, 28, 208},
				},
			),
			"forbidden store escaping TC/frame/stack pointer to memory",
		},
		[]any{
			"a64-neg-w6-rv-record-from-link",
			true,
			xavA64W6Framed(
				"xfn_w6f19",
				[]any{
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("ldr-x"), 4, 1, 0},
					[]any{alSym("add-i"), 2, 4, 32},
					[]any{alSym("movz"), 12, 63392, 0},
					[]any{alSym("add-r"), 11, 28, 12},
					[]any{alSym("cmp-r"), 2, 11},
					[]any{alSym("bcond"), "cs", ".Lo"},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("str-x"), 0, 2, 16},
					[]any{alSym("adr-lbl"), 0, ".Lo"},
					[]any{alSym("str-x"), 0, 2, 24},
					[]any{alSym("str-x"), 2, 28, 208},
					[]any{alSym("lbl"), ".Lo"},
				},
			),
			"forbidden store escaping TC/frame/stack pointer to memory",
		},
		[]any{
			"a64-neg-w6-rv-initial-frame-after-call",
			true,
			xavA64W6Framed(
				"xfn_w6f20",
				[]any{
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("cbz"), 1, ".Li"},
					[]any{alSym("b"), ".Lo"},
					[]any{alSym("lbl"), ".Li"},
					[]any{alSym("bl"), "rt_b_car"},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("add-i12"), 2, 28, 2},
					[]any{alSym("add-i"), 2, 2, 512},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("str-x"), 0, 2, 16},
					[]any{alSym("adr-lbl"), 0, ".Lo"},
					[]any{alSym("str-x"), 0, 2, 24},
					[]any{alSym("str-x"), 2, 28, 208},
					[]any{alSym("lbl"), ".Lo"},
				},
			),
			"TC initial catch frame installed while the catch top may be non-null",
		},
		[]any{
			"a64-neg-w6-rv-unwind-sa-gpr",
			true,
			xavA64W6CatchFn(
				"xfn_w6f21",
				[]any{
					[]any{alSym("adr-lbl"), 19, "xjtbl_w6"},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("mov-rr"), 1, 31},
					[]any{alSym("bl"), "rt_b_error"},
				},
				[]any{[]any{alSym("str-x"), 0, 19, 0}},
			),
			"forbidden store through static code/data label address x19",
		},
		[]any{
			"a64-neg-w6-rv-unwind-sa-fp",
			true,
			xavA64W6CatchFn(
				"xfn_w6f22",
				[]any{
					[]any{alSym("adr-lbl"), 0, "xjtbl_w6"},
					[]any{alSym("fmov-dx"), 8, 0},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("mov-rr"), 1, 31},
					[]any{alSym("bl"), "rt_b_error"},
				},
				[]any{[]any{alSym("fmov-xd"), 1, 8}, []any{alSym("str-x"), 0, 1, 0}},
			),
			"forbidden store through static code/data label address x1",
		},
	}
}

// Positive W6 fixtures: real closure provenance shapes (spill/reload across a call, static closure, csel with nil,
// TC extra argument, verified rt_tail_guard / rt_alloc_clo / rt_b_funcall uses), d8..d15 save/restore, and the
// fused multi-value catch-return unwind tail (A8).
// local
func xavA64W6PosCases() []any {
	return []any{
		[]any{
			"a64-pos-w6-a7-spill-reload",
			true,
			xavA64W6CloCall(
				"xfn_w6p1",
				[]any{
					[]any{alSym("stur-x"), 0, 29, -16},
					[]any{alSym("bl"), "rt_b_cons"},
					[]any{alSym("ldur-x"), 0, 29, -16},
				},
			),
		},
		[]any{
			"a64-pos-w6-a7-static-clo",
			true,
			xavA64W6CloCall("xfn_w6p2", []any{[]any{alSym("adr-lbl-add"), 0, "xclo_w6p2", 4}}),
		},
		[]any{
			"a64-pos-w6-a7-csel-nil",
			true,
			xavA64W6CloCall(
				"xfn_w6p3",
				[]any{[]any{alSym("movz"), 16, 7, 0}, []any{alSym("csel"), 0, 0, 16, "gt"}},
			),
		},
		[]any{
			"a64-pos-w6-a7-tc-extra-arg",
			true,
			xavA64W6CloCall("xfn_w6p4", []any{[]any{alSym("ldr-x"), 0, 28, 512}}),
		},
		[]any{
			"a64-pos-w6-a7-call-result",
			true,
			xavA64W6CloCall("xfn_w6p5", []any{[]any{alSym("bl"), "rt_b_car"}}),
		},
		[]any{
			"a64-pos-w6-a7-tail-guard-entry",
			true,
			xavA64W6TailGuard("xfn_w6p6", []any{[]any{alSym("adr-lbl"), 10, "xfn_w6sib"}}),
		},
		[]any{
			"a64-pos-w6-a7-tail-guard-clo",
			true,
			xavA64W6TailGuard(
				"xfn_w6p7",
				[]any{
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", "rt_err_notfn"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("ldur-x"), 10, 9, 4},
				},
			),
		},
		[]any{
			"a64-pos-w6-a7-alloc-clo",
			true,
			xavA64Dump2(
				"xfn_w6p8",
				[]any{
					[]any{alSym("lbl"), "xfn_w6p8"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("adr-lbl"), 0, "xfn_w6sib"},
					[]any{alSym("movz"), 1, 1, 0},
					[]any{alSym("movz"), 2, 1, 0},
					[]any{alSym("movz"), 3, 7, 0},
					[]any{alSym("bl"), "rt_alloc_clo"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w6-a7-funcall-argv",
			true,
			xavA64Dump(
				"xfn_w6p9",
				[]any{
					[]any{alSym("lbl"), "xfn_w6p9"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stur-x"), 0, 29, -16},
					[]any{alSym("movz"), 0, 1, 0},
					[]any{alSym("sub-i"), 1, 29, 16},
					[]any{alSym("bl"), "rt_b_funcall"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w6-a6-pair-save-restore",
			true,
			xavA64Dump(
				"xfn_w6p10",
				[]any{
					[]any{alSym("lbl"), "xfn_w6p10"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("stp-d-off"), 9, 8, 29, -2},
					[]any{alSym("fmov-dx"), 8, 0},
					[]any{alSym("fadd-d"), 9, 8, 8},
					[]any{alSym("bl"), "rt_b_cons"},
					[]any{alSym("ldp-d-off"), 9, 8, 29, -2},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w6-a6-q-save-restore",
			true,
			xavA64Dump(
				"xfn_w6p11",
				[]any{
					[]any{alSym("lbl"), "xfn_w6p11"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("str-q"), 8, 31, 0},
					[]any{alSym("v-add"), alSym("s4"), 8, 0, 1},
					[]any{alSym("v-dup-elt"), alSym("s4"), 8, 8, 0},
					[]any{alSym("ldr-q"), 8, 31, 0},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w6-rv-literal-spill-across-call",
			true,
			xavA64W6Framed(
				"xfn_w6p15",
				[]any{
					[]any{alSym("adr-lbl-add"), 0, "xstr_7", 2},
					[]any{alSym("stur-x"), 0, 29, -16},
					[]any{alSym("bl"), "rt_b_car"},
					[]any{alSym("ldur-x"), 0, 29, -16},
					[]any{alSym("movz"), 1, 7, 0},
					[]any{alSym("bl"), "rt_b_cons"},
				},
			),
		},
		[]any{
			"a64-pos-w6-rv-ldr-rx-heap",
			true,
			xavA64W6CloCall("xfn_w6p16", []any{[]any{alSym("ldr-rx"), 0, 1, 2, 1}}),
		},
		[]any{
			"a64-pos-w6-rv-static-f64-scvtf",
			true,
			xavA64W6Framed(
				"xfn_w6p18",
				[]any{
					[]any{alSym("adr-lbl-add"), 0, "xba_df64_1", 5},
					[]any{alSym("tst-bm"), 0, 0, 2},
					[]any{alSym("bcond"), "ne", ".Lz"},
					[]any{alSym("sbfm"), 0, 0, 3, 63},
					[]any{alSym("scvtf-dx"), 0, 0},
					[]any{alSym("fmov-dd"), 1, 0},
					[]any{alSym("lbl"), ".Lz"},
				},
			),
		},
		[]any{
			"a64-pos-w6-rv-str-rx-heap",
			true,
			xavA64Dump(
				"xfn_w6p17",
				[]any{[]any{alSym("lbl"), "xfn_w6p17"}, []any{alSym("str-rx"), 3, 1, 2, 1}, []any{alSym("ret")}},
			),
		},
		[]any{
			"a64-pos-w6-catch-fn-call",
			true,
			xavA64W6CatchFn("xfn_w6p13", []any{[]any{alSym("bl"), "rt_b_car"}}, nil),
		},
		[]any{
			"a64-pos-w6-catch-fn-throw",
			true,
			xavA64W6CatchFn(
				"xfn_w6p14",
				[]any{
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("mov-rr"), 1, 31},
					[]any{alSym("bl"), "rt_b_error"},
				},
				nil,
			),
		},
		[]any{
			"a64-pos-w6-a8-fused-mv-catch-ret",
			true,
			xavA64Dump(
				"xfn_w6p12",
				[]any{
					[]any{alSym("lbl"), "xfn_w6p12"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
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
			"a64-pos-w6-catch-enter-paired-5",
			true,
			xavA64Dump(
				"xfn_w6p19",
				[]any{
					[]any{alSym("lbl"), "xfn_w6p19"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 144},
					[]any{alSym("stp-off"), 20, 19, 29, -3},
					[]any{alSym("stp-off"), 22, 21, 29, -5},
					[]any{alSym("stp-off"), 24, 23, 29, -7},
					[]any{alSym("stur-x"), 25, 29, -72},
					[]any{alSym("stp-d-off"), 9, 8, 29, -11},
					[]any{alSym("stp-d-off"), 11, 10, 29, -13},
					[]any{alSym("stp-d-off"), 13, 12, 29, -15},
					[]any{alSym("stp-d-off"), 15, 14, 29, -17},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("cbz"), 1, ".Lz"},
					[]any{alSym("add-i"), 2, 1, 32},
					[]any{alSym("add-i12"), 0, 28, 15},
					[]any{alSym("add-i"), 0, 0, 1952},
					[]any{alSym("cmp-r"), 2, 0},
					[]any{alSym("bcond"), "cs", "rt_err_catch_depth"},
					[]any{alSym("b"), ".Lg"},
					[]any{alSym("lbl"), ".Lz"},
					[]any{alSym("add-i12"), 2, 28, 2},
					[]any{alSym("add-i"), 2, 2, 512},
					[]any{alSym("lbl"), ".Lg"},
					[]any{alSym("stp-off"), 1, 29, 2, 0},
					[]any{alSym("mov-rr"), 0, 31},
					[]any{alSym("adr-lbl"), 16, ".Lh"},
					[]any{alSym("stp-off"), 0, 16, 2, 2},
					[]any{alSym("str-x"), 2, 28, 208},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("bl"), "rt_b_car"},
					[]any{alSym("ldr-x"), 16, 28, 208},
					[]any{alSym("ldr-x"), 16, 16, 0},
					[]any{alSym("str-x"), 16, 28, 208},
					[]any{alSym("b"), ".Ld"},
					[]any{alSym("lbl"), ".Lh"},
					[]any{alSym("ldp-off"), 20, 19, 29, -3},
					[]any{alSym("ldp-off"), 22, 21, 29, -5},
					[]any{alSym("ldp-off"), 24, 23, 29, -7},
					[]any{alSym("ldur-x"), 25, 29, -72},
					[]any{alSym("ldp-d-off"), 9, 8, 29, -11},
					[]any{alSym("ldp-d-off"), 11, 10, 29, -13},
					[]any{alSym("ldp-d-off"), 13, 12, 29, -15},
					[]any{alSym("ldp-d-off"), 15, 14, 29, -17},
					[]any{alSym("lbl"), ".Ld"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-vec-sub-bitwise-ishld",
			true,
			xavA64Dump(
				"xfn_w7p1",
				[]any{
					[]any{alSym("lbl"), "xfn_w7p1"},
					[]any{alSym("v-sub"), alSym("d2"), 0, 1, 2},
					[]any{alSym("v-fsub"), alSym("d2"), 3, 0, 1},
					[]any{alSym("v-fsub"), alSym("s4"), 4, 2, 3},
					[]any{alSym("v-and"), alSym("b16"), 5, 0, 1},
					[]any{alSym("v-eor"), alSym("b16"), 6, 5, 2},
					[]any{alSym("v-eor"), 7, 6, 3},
					[]any{alSym("dmb-ishld")},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-vec-sub-d8-save-restore",
			true,
			xavA64Dump(
				"xfn_w7p2",
				[]any{
					[]any{alSym("lbl"), "xfn_w7p2"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 16},
					[]any{alSym("str-q"), 8, 31, 0},
					[]any{alSym("v-fsub"), alSym("d2"), 8, 0, 1},
					[]any{alSym("v-eor"), 8, 8, 2},
					[]any{alSym("ldr-q"), 8, 31, 0},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
	}
}

// Negative AArch64 MIR fixtures for v-sub/v-fsub/v-and/v-eor operand validation, d8..d15 saves, and fsa-m taint.
// local
func xavA64NegVecCases() []any {
	return []any{
		[]any{
			"a64-neg-v-fsub-bad-arr",
			nil,
			xavA64Dump(
				"xfn_w7n1",
				[]any{
					[]any{alSym("lbl"), "xfn_w7n1"},
					[]any{alSym("v-fsub"), alSym("b16"), 0, 1, 2},
					[]any{alSym("ret")},
				},
			),
			"invalid NEON 3-reg",
		},
		[]any{
			"a64-neg-v-and-bad-arr",
			nil,
			xavA64Dump(
				"xfn_w7n2",
				[]any{
					[]any{alSym("lbl"), "xfn_w7n2"},
					[]any{alSym("v-and"), alSym("s4"), 0, 1, 2},
					[]any{alSym("ret")},
				},
			),
			"invalid NEON 3-reg",
		},
		[]any{
			"a64-neg-v-eor-bad-arr",
			nil,
			xavA64Dump(
				"xfn_w7n3",
				[]any{
					[]any{alSym("lbl"), "xfn_w7n3"},
					[]any{alSym("v-eor"), alSym("d2"), 0, 1, 2},
					[]any{alSym("ret")},
				},
			),
			"invalid NEON v-eor",
		},
		[]any{
			"a64-neg-v-eor-4arg-bad-reg",
			nil,
			xavA64Dump(
				"xfn_w7n4",
				[]any{[]any{alSym("lbl"), "xfn_w7n4"}, []any{alSym("v-eor"), 32, 0, 1}, []any{alSym("ret")}},
			),
			"invalid NEON v-eor",
		},
		[]any{
			"a64-neg-v-sub-bad-reg",
			nil,
			xavA64Dump(
				"xfn_w7n5",
				[]any{
					[]any{alSym("lbl"), "xfn_w7n5"},
					[]any{alSym("v-sub"), alSym("d2"), 32, 0, 1},
					[]any{alSym("ret")},
				},
			),
			"invalid NEON 3-reg",
		},
		[]any{
			"a64-neg-v-fsub-d8-clobber",
			nil,
			xavA64Dump(
				"xfn_w7n6",
				[]any{
					[]any{alSym("lbl"), "xfn_w7n6"},
					[]any{alSym("v-fsub"), alSym("d2"), 8, 0, 1},
					[]any{alSym("ret")},
				},
			),
			"callee-saved",
		},
		[]any{
			"a64-neg-v-sub-d9-clobber",
			nil,
			xavA64Dump(
				"xfn_w7n7",
				[]any{
					[]any{alSym("lbl"), "xfn_w7n7"},
					[]any{alSym("v-sub"), alSym("s4"), 9, 0, 1},
					[]any{alSym("ret")},
				},
			),
			"callee-saved",
		},
		[]any{
			"a64-neg-v-and-d10-clobber",
			nil,
			xavA64Dump(
				"xfn_w7n8",
				[]any{
					[]any{alSym("lbl"), "xfn_w7n8"},
					[]any{alSym("v-and"), alSym("b16"), 10, 0, 1},
					[]any{alSym("ret")},
				},
			),
			"callee-saved",
		},
		[]any{
			"a64-neg-v-eor-5arg-d11-clobber",
			nil,
			xavA64Dump(
				"xfn_w7n9",
				[]any{
					[]any{alSym("lbl"), "xfn_w7n9"},
					[]any{alSym("v-eor"), alSym("b16"), 11, 0, 1},
					[]any{alSym("ret")},
				},
			),
			"callee-saved",
		},
		[]any{
			"a64-neg-v-eor-4arg-d12-clobber",
			nil,
			xavA64Dump(
				"xfn_w7n10",
				[]any{[]any{alSym("lbl"), "xfn_w7n10"}, []any{alSym("v-eor"), 12, 0, 1}, []any{alSym("ret")}},
			),
			"callee-saved",
		},
		[]any{
			"a64-neg-v-eor-4arg-fsa-launder",
			nil,
			xavA64Dump(
				"xfn_w7n11",
				[]any{
					[]any{alSym("lbl"), "xfn_w7n11"},
					[]any{alSym("adr-lbl"), 0, "xglb_secret"},
					[]any{alSym("fmov-dx"), 0, 0},
					[]any{alSym("v-eor"), 1, 0, 2},
					[]any{alSym("fmov-xd"), 3, 1},
					[]any{alSym("str-x"), 4, 3, 0},
					[]any{alSym("ret")},
				},
			),
			"static code/data label",
		},
	}
}

// Negative W7-4 fixtures (W6-A open R3): the sandbox fuel word [x28 + 328] takes only the compiler fuel tick (the
// current fuel minus a positive immediate, stored right after its subs-i and right before its b.lt trap), so guest
// code can neither reset nor raise its own budget nor run it past zero into a signed wraparound.
// local
func xavA64NegW7FuelCases() []any {
	return []any{
		[]any{
			"a64-neg-w7-fuel-const-reset",
			nil,
			xavA64Dump(
				"xfn_w7a1",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a1"},
					[]any{alSym("movz"), 16, 1000, 0},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-increment",
			nil,
			xavA64Dump(
				"xfn_w7a2",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a2"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("add-i"), 16, 16, 1000},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-noop-store",
			nil,
			xavA64Dump(
				"xfn_w7a3",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a3"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-fp-store",
			nil,
			xavA64Dump(
				"xfn_w7a4",
				[]any{[]any{alSym("lbl"), "xfn_w7a4"}, []any{alSym("str-d"), 0, 28, 328}, []any{alSym("ret")}},
			),
			"sandbox fuel [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-two-copies",
			nil,
			xavA64Dump(
				"xfn_w7a5",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a5"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("ldr-x"), 17, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 100},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"},
					[]any{alSym("subs-i"), 17, 17, 1},
					[]any{alSym("str-x"), 17, 28, 328},
					[]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-tc-alias-store",
			nil,
			xavA64Dump(
				"xfn_w7a6",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a6"},
					[]any{alSym("add-i"), 1, 28, 328},
					[]any{alSym("movz"), 16, 1000, 0},
					[]any{alSym("str-x"), 16, 1, 0},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-sub-zero",
			nil,
			xavA64Dump(
				"xfn_w7a7",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a7"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 0},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-stale-across-bl",
			nil,
			xavA64Dump(
				"xfn_w7a8",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a8"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("sub-i"), 31, 31, 32},
					[]any{alSym("stur-x"), 19, 29, -16},
					[]any{alSym("ldr-x"), 19, 28, 328},
					[]any{alSym("subs-i"), 19, 19, 1},
					[]any{alSym("bl"), "rt_b_cons"},
					[]any{alSym("str-x"), 19, 28, 328},
					[]any{alSym("ldur-x"), 19, 29, -16},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-pair-store",
			nil,
			xavA64Dump(
				"xfn_w7a9",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a9"},
					[]any{alSym("stp-off"), 0, 1, 28, 41},
					[]any{alSym("ret")},
				},
			),
			"forbidden write to private TC slot [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-merge-forged",
			nil,
			xavA64Dump(
				"xfn_w7a10",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a10"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("cbz"), 0, ".Lw7f"},
					[]any{alSym("movz"), 16, 9, 0},
					[]any{alSym("lbl"), ".Lw7f"},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-sub-reg",
			nil,
			xavA64Dump(
				"xfn_w7a11",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a11"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("sub-r"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328]",
		},
		[]any{
			"a64-neg-w7-fuel-fd-loop-wrap",
			nil,
			xavA64Dump(
				"xfn_w7a12",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a12"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("lbl"), ".Lw7l"},
					[]any{alSym("subs-i"), 16, 16, 4095},
					[]any{alSym("cbnz"), 0, ".Lw7l"},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328] written",
		},
		[]any{
			"a64-neg-w7-fuel-store-no-trap",
			nil,
			xavA64Dump(
				"xfn_w7a13",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a13"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 4095},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("ret")},
				},
			),
			"not directly followed by the b.lt",
		},
		[]any{
			"a64-neg-w7-fuel-trap-bogus-label",
			nil,
			xavA64Dump(
				"xfn_w7a14",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a14"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", ".Lw7n"},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), ".Lw7n"},
					[]any{alSym("ret")},
				},
			),
			"not directly followed by the b.lt",
		},
		[]any{
			"a64-neg-w7-fuel-sub-not-adjacent",
			nil,
			xavA64Dump(
				"xfn_w7a15",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a15"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"},
					[]any{alSym("ret")},
				},
			),
			"not directly after the subs-i",
		},
		[]any{
			"a64-neg-w7-fuel-sub-no-flags",
			nil,
			xavA64Dump(
				"xfn_w7a16",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a16"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("sub-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"},
					[]any{alSym("ret")},
				},
			),
			"sandbox fuel [x28 + 328] written",
		},
		[]any{
			"a64-neg-w7-fuel-trap-not-lt",
			nil,
			xavA64Dump(
				"xfn_w7a17",
				[]any{
					[]any{alSym("lbl"), "xfn_w7a17"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "le", "rt_sandbox_fuel_err"},
					[]any{alSym("ret")},
				},
			),
			"not directly followed by the b.lt",
		},
	}
}

// Negative W7-4 fixtures (closure environments, the AArch64 X8 port): a function that reads x9 on entry (its closure
// environment, an inter-procedural summary) is never entered by a direct, conditional or rt_tail_guard transfer with a
// forged x9 (since W9-3 such a transfer is refused unless it is the reader's own, keeping its entry x9).
// local
func xavA64NegW7EnvCases() []any {
	return []any{
		[]any{
			"a64-neg-w7-env-direct-tail",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w7e20",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7e20"},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("b"), "xfn_lam_w7e20"},
						},
					},
					[]any{
						"xfn_lam_w7e20",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7e20"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("ldur-x"), 16, 0, 4},
							[]any{alSym("blr"), 16},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w7-env-direct-call",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w7e21",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7e21"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("add-i"), 9, 0, 64},
							[]any{alSym("bl"), "xfn_lam_w7e21"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_lam_w7e21",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7e21"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("ldur-x"), 16, 0, 4},
							[]any{alSym("blr"), 16},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w7-env-cond-tail",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w7e22",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7e22"},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("cbz"), 0, "xfn_lam_w7e22"},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_lam_w7e22",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7e22"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("ldur-x"), 16, 0, 4},
							[]any{alSym("blr"), 16},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w7-env-tailguard-entry",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w7e23",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7e23"},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("adr-lbl"), 10, "xfn_lam_w7e23"},
							[]any{alSym("movz"), 11, 1, 0},
							[]any{alSym("b"), "rt_tail_guard"},
						},
					},
					[]any{
						"xfn_lam_w7e23",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7e23"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("ldur-x"), 16, 0, 4},
							[]any{alSym("blr"), 16},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"rt_tail_guard target x10",
		},
		[]any{
			"a64-neg-w7-env-forward",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w7e24",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7e24"},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("b"), "xfn_w7e24f"},
						},
					},
					[]any{
						"xfn_w7e24f",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn_w7e24f"}, []any{alSym("b"), "xfn_lam_w7e24"}},
					},
					[]any{
						"xfn_lam_w7e24",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7e24"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("ldur-x"), 16, 0, 4},
							[]any{alSym("blr"), 16},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w7-env-spill-reload-read",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w7e25",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7e25"},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("b"), "xfn_lam_w7e25"},
						},
					},
					[]any{
						"xfn_lam_w7e25",
						0,
						48,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7e25"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 32},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w7-env-spill-w-read",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w7e26",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7e26"},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("b"), "xfn_lam_w7e26"},
						},
					},
					[]any{
						"xfn_lam_w7e26",
						0,
						48,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7e26"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 32},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("ldur-w"), 0, 29, -16},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w7-env-spill-alias-read",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w7e27",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7e27"},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("b"), "xfn_lam_w7e27"},
						},
					},
					[]any{
						"xfn_lam_w7e27",
						0,
						48,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7e27"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 32},
							[]any{alSym("sub-i"), 1, 29, 16},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("ldr-x"), 0, 1, 0},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w7-env-spill-tailguard",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w7e28",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7e28"},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("b"), "xfn_w7e28_fwd"},
						},
					},
					[]any{
						"xfn_w7e28_fwd",
						0,
						48,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7e28_fwd"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 32},
							[]any{alSym("adr-lbl"), 10, "xfn_lam_w7e28"},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("movz"), 11, 1, 0},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("b"), "rt_tail_guard"},
						},
					},
					[]any{
						"xfn_lam_w7e28",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7e28"},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
	}
}

// Positive W7-4 fixtures: the compiler fuel tick at an entry, at a loop header, through a copy and through an exact
// TC pointer copy, and closure bodies re-entering themselves with their unmodified entry x9 (Tier A and Tier B).
// local
func xavA64W7FuelPosCases() []any {
	return []any{
		[]any{
			"a64-pos-w7-fuel-entry-tick",
			true,
			xavA64Dump(
				"xfn_w7ap1",
				[]any{
					[]any{alSym("lbl"), "xfn_w7ap1"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w7-fuel-loop-tick",
			true,
			xavA64Dump(
				"xfn_w7ap2",
				[]any{
					[]any{alSym("lbl"), "xfn_w7ap2"},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("lbl"), ".Lw7h"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"},
					[]any{alSym("add-i"), 0, 0, 8},
					[]any{alSym("cmp-i"), 0, 80},
					[]any{alSym("bcond"), "lt", ".Lw7h"},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w7-fuel-copy-tick",
			true,
			xavA64Dump(
				"xfn_w7ap3",
				[]any{
					[]any{alSym("lbl"), "xfn_w7ap3"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("mov-rr"), 17, 16},
					[]any{alSym("subs-i"), 17, 17, 4},
					[]any{alSym("str-x"), 17, 28, 328},
					[]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w7-fuel-tc-alias-tick",
			true,
			xavA64Dump(
				"xfn_w7ap4",
				[]any{
					[]any{alSym("lbl"), "xfn_w7ap4"},
					[]any{alSym("add-i"), 1, 28, 320},
					[]any{alSym("ldr-x"), 16, 1, 8},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 1, 8},
					[]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w7-env-self-tail",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_lam_w7ap5",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7ap5"},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("cbz"), 0, ".Lq"},
							[]any{alSym("b"), "xfn_lam_w7ap5"},
							[]any{alSym("lbl"), ".Lq"},
							[]any{alSym("ret")},
						},
					},
				},
			},
		},
		[]any{
			"a64-pos-w9-env-self-call",
			true,
			xavA64W87Call(
				"xfn_w7ap6",
				[]any{
					[]any{alSym("adr-lbl"), 0, "xfn_lam_w7ap6"},
					[]any{alSym("movz"), 1, 8, 0},
					[]any{alSym("movz"), 2, 1, 0},
					[]any{alSym("movz"), 3, 7, 0},
					[]any{alSym("bl"), "rt_alloc_clo"},
				},
				[]any{
					[]any{
						"xfn_lam_w7ap6",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w7ap6"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("cbz"), 0, ".Lq"},
							[]any{alSym("bl"), "xfn_lam_w7ap6"},
							[]any{alSym("lbl"), ".Lq"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			),
		},
		[]any{
			"a64-pos-w7-env-spill-slowpath",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w7ap7",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7ap7"},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("b"), "xfn_w7ap7_callee"},
						},
					},
					[]any{
						"xfn_w7ap7_callee",
						0,
						48,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w7ap7_callee"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 32},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("movz"), 0, 24, 0},
							[]any{alSym("bl"), "rt_alloc"},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("movz"), 0, 0, 0},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
		},
	}
}

// Negative W8-1 fixtures: a blr / br / rt_tail_guard closure transfer passes the very closure its code word came from
// as the environment x9 (two guarded closures, a swapped or stale environment), a root entrypoint never reads x9, and
// a cold fuel trap stub only calls or branches to rt_sandbox_fuel_err.
// local
func xavA64NegW8Cases() []any {
	return []any{
		[]any{
			"a64-neg-w8-mixed-blr",
			nil,
			xavA64Dump(
				"xfn_w8a1",
				[]any{
					[]any{alSym("lbl"), "xfn_w8a1"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("blr"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"mixed closure code word and environment",
		},
		[]any{
			"a64-neg-w8-mixed-br",
			nil,
			xavA64Dump(
				"xfn_w8a2",
				[]any{
					[]any{alSym("lbl"), "xfn_w8a2"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"mixed closure code word and environment",
		},
		[]any{
			"a64-neg-w8-mixed-tailguard",
			nil,
			xavA64Dump(
				"xfn_w8a3",
				[]any{
					[]any{alSym("lbl"), "xfn_w8a3"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("ldur-x"), 10, 0, 4},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("movz"), 11, 1, 0},
					[]any{alSym("b"), "rt_tail_guard"},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"rt_tail_guard through x10 with the code word of a guarded closure other than the closure environment x9",
		},
		[]any{
			"a64-neg-w8-env-swap-after-load",
			nil,
			xavA64Dump(
				"xfn_w8a4",
				[]any{
					[]any{alSym("lbl"), "xfn_w8a4"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("ldur-x"), 16, 9, 4},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"mixed closure code word and environment",
		},
		[]any{
			"a64-neg-w8-stale-env-copy",
			nil,
			xavA64Dump(
				"xfn_w8a5",
				[]any{
					[]any{alSym("lbl"), "xfn_w8a5"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("mov-rr"), 2, 9},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("ldur-x"), 16, 2, 4},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"mixed closure code word and environment",
		},
		[]any{
			"a64-neg-w8-root-reads-x9",
			nil,
			xavA64Dump(
				"xfn_w8a6",
				[]any{[]any{alSym("lbl"), "xfn_w8a6"}, []any{alSym("ldur-x"), 0, 9, 36}, []any{alSym("ret")}},
			),
			"root entrypoint reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w8-root-forward",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w8a7",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn_w8a7"}, []any{alSym("b"), "xfn_lam_w8a7"}},
					},
					[]any{
						"xfn_lam_w8a7",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_w8a7"},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"xfn_w8a7@1: function xfn_lam_w8a7 reads x9 as its closure environment but is entered directly",
		},
		[]any{
			"a64-neg-w8-root-top-init",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn___air_top_init",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn___air_top_init"},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_w8a8",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w8a8"},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("b"), "xfn___air_top_init"},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"root entrypoint reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w8-fuel-stub-branch-back",
			nil,
			xavA64Dump(
				"xfn_w8a9",
				[]any{
					[]any{alSym("lbl"), "xfn_w8a9"},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("lbl"), ".Lw8h"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", ".Lsbf_w8"},
					[]any{alSym("add-i"), 0, 0, 8},
					[]any{alSym("cmp-i"), 0, 80},
					[]any{alSym("bcond"), "lt", ".Lw8h"},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), ".Lsbf_w8"},
					[]any{alSym("b"), ".Lw8h"},
				},
			),
			"not directly followed by the b.lt",
		},
		[]any{
			"a64-neg-w8-fuel-stub-cond-back",
			nil,
			xavA64Dump(
				"xfn_w8a10",
				[]any{
					[]any{alSym("lbl"), "xfn_w8a10"},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("lbl"), ".Lw8h"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", ".Lsbf_w8"},
					[]any{alSym("add-i"), 0, 0, 8},
					[]any{alSym("cmp-i"), 0, 80},
					[]any{alSym("bcond"), "lt", ".Lw8h"},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), ".Lsbf_w8"},
					[]any{alSym("cbz"), 0, ".Lw8h"},
					[]any{alSym("bl"), "rt_sandbox_fuel_err"},
					[]any{alSym("brk"), 0},
				},
			),
			"not directly followed by the b.lt",
		},
	}
}

// Negative W8-1 review R2 fixtures: a closure body that branches back to its entry with a forged x9, environment
// readers without a verified producer (a dead lambda stub, a reader-only cycle), csel or a CFG join putting another
// guarded closure in x9, and a cold fuel trap stub behind two labels.
// local
func xavA64NegW8r2Cases() []any {
	return []any{
		[]any{
			"a64-neg-w8-self-branch-env",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w8a11",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w8a11"},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("ldur-x"), 16, 0, 4},
							[]any{alSym("br"), 16},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_w8a11f",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w8a11f"},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("cbz"), 0, ".Lq"},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("b"), "xfn_w8a11f"},
							[]any{alSym("lbl"), ".Lq"},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"branch back to the entry of a function that reads x9",
		},
		[]any{
			"a64-neg-w8-dead-lambda-stub",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w8a12",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn_w8a12"}, []any{alSym("ldur-x"), 0, 9, 36}, []any{alSym("ret")}},
					},
					[]any{
						"xfn_lam_w8a12",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn_lam_w8a12"}, []any{alSym("b"), "xfn_w8a12"}},
					},
				},
			},
			"root entrypoint reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w8-mutual-recursion",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w8a13a",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w8a13a"},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("adr-lbl"), 1, "xfn_w8a13b"},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_w8a13b",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w8a13b"},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("adr-lbl"), 1, "xfn_w8a13a"},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"root entrypoint reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w8-csel-env",
			nil,
			xavA64Dump(
				"xfn_w8a14",
				[]any{
					[]any{alSym("lbl"), "xfn_w8a14"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("ldur-x"), 16, 9, 4},
					[]any{alSym("cmp-i"), 2, 0},
					[]any{alSym("csel"), 9, 0, 1, "eq"},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"closure environment",
		},
		[]any{
			"a64-neg-w8-merge-env",
			nil,
			xavA64Dump(
				"xfn_w8a15",
				[]any{
					[]any{alSym("lbl"), "xfn_w8a15"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("cbz"), 2, ".La"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("b"), ".Lb"},
					[]any{alSym("lbl"), ".La"},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("lbl"), ".Lb"},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"mixed closure code word and environment",
		},
		[]any{
			"a64-neg-w8-fuel-stub-label-chain",
			nil,
			xavA64Dump(
				"xfn_w8a16",
				[]any{
					[]any{alSym("lbl"), "xfn_w8a16"},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("lbl"), ".Lw8h"},
					[]any{alSym("ldr-x"), 16, 28, 328},
					[]any{alSym("subs-i"), 16, 16, 1},
					[]any{alSym("str-x"), 16, 28, 328},
					[]any{alSym("bcond"), "lt", ".Lsbf_w8"},
					[]any{alSym("add-i"), 0, 0, 8},
					[]any{alSym("cmp-i"), 0, 80},
					[]any{alSym("bcond"), "lt", ".Lw8h"},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), ".Lsbf_w8"},
					[]any{alSym("lbl"), ".Lsbf2_w8"},
					[]any{alSym("b"), ".Lw8h"},
				},
			),
			"not directly followed by the b.lt",
		},
	}
}

// Positive W8-1 fixtures: closure transfers whose environment x9 is the closure the code word came from (copied
// before the load, loaded through x9 itself, one of two guarded closures, through rt_tail_guard), and a dead closure
// body that reads x9 (no root entrypoint).
// local
func xavA64W8PosCases() []any {
	return []any{
		[]any{
			"a64-pos-w8-copy-then-load",
			true,
			xavA64Dump(
				"xfn_w8ap1",
				[]any{
					[]any{alSym("lbl"), "xfn_w8ap1"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("ldur-x"), 16, 1, 4},
					[]any{alSym("blr"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w8-load-via-x9",
			true,
			xavA64Dump(
				"xfn_w8ap2",
				[]any{
					[]any{alSym("lbl"), "xfn_w8ap2"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("ldur-x"), 16, 9, 4},
					[]any{alSym("br"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w8-tailguard-env",
			true,
			xavA64Dump(
				"xfn_w8ap3",
				[]any{
					[]any{alSym("lbl"), "xfn_w8ap3"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("ldur-x"), 10, 1, 4},
					[]any{alSym("movz"), 11, 1, 0},
					[]any{alSym("b"), "rt_tail_guard"},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w8-dead-lambda-reader",
			true,
			xavA64Dump(
				"xfn_lam_w8ap4",
				[]any{
					[]any{alSym("lbl"), "xfn_lam_w8ap4"},
					[]any{alSym("ldur-x"), 0, 9, 36},
					[]any{alSym("ret")},
				},
			),
		},
	}
}

// Build a W8-7 AArch64 fixture: function `fname` running `pre` (which leaves a closure in x0), then the guarded closure
// call through x0's code word with x0 as the environment x9, plus the extra function entries `more`.
// local
func xavA64W87Call(fname string, pre []any, more []any) []any {
	return []any{
		alSym("xa-air-a64-mir-dump"),
		"a64-test",
		nil,
		nil,
		alCons([]any{
			fname,
			0,
			32,
			true,
			append(
				[]any{
					[]any{alSym("lbl"), fname},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
				},
				append(
					pre,
					[]any{
						[]any{alSym("and-bm"), 17, 0, 0, 2},
						[]any{alSym("cmp-i"), 17, 4},
						[]any{alSym("bcond"), "ne", ".Lx"},
						[]any{alSym("ldur-x"), 17, 0, 12},
						[]any{alSym("cmp-i"), 17, 1},
						[]any{alSym("bcond"), "ne", ".Lx"},
						[]any{alSym("mov-rr"), 9, 0},
						[]any{alSym("ldur-x"), 16, 0, 4},
						[]any{alSym("blr"), 16},
						[]any{alSym("lbl"), ".Lx"},
						[]any{alSym("mov-rr"), 31, 29},
						[]any{alSym("ldp-post"), 29, 30, 31, 2},
						[]any{alSym("ret")},
					},
				),
			),
		}, more),
	}
}

// A one-instruction-body AArch64 closure body `fname` reading its first captured slot `[x9 + 36]`.
// local
func xavA64W87Reader(fname string) []any {
	return []any{
		fname,
		0,
		32,
		true,
		[]any{[]any{alSym("lbl"), fname}, []any{alSym("ldur-x"), 0, 9, 36}, []any{alSym("ret")}},
	}
}

// Negative W8-7 fixtures: a static closure record (40 bytes, no captured slot) never reaches a closure body that reads
// its captured values from x9 (its own code word, rt_call_clo, another function, a direct, rt_tail_guard or back-edge
// transfer, a frame spill), and a same-unit record (or, in Tier B, any record) names a function of the dump.
// local
func xavA64NegW87Cases() []any {
	return []any{
		[]any{
			"a64-neg-w87-sclo-codeword-call",
			nil,
			xavA64W87Call(
				"xfn_w87a1",
				[]any{[]any{alSym("adr-lbl-add"), 0, "xclo_lam_t_8751", 4}},
				[]any{xavA64W87Reader("xfn_lam_8751")},
			),
			"xfn_w87a1: static closure record xclo_lam_t_8751 materialized for xfn_lam_8751, which reads x9",
		},
		[]any{
			"a64-neg-w87-sclo-callclo",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w87a2",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w87a2"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("adr-lbl-add"), 0, "xclo_lam_f4_8752", 4},
							[]any{alSym("movz"), 1, 0, 0},
							[]any{alSym("bl"), "rt_call_clo"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("xfn_lam_8752"),
				},
			},
			"xfn_w87a2: static closure record xclo_lam_f4_8752 materialized for xfn_lam_8752, which reads x9",
		},
		[]any{
			"a64-neg-w87-sclo-pass-value",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w87a3",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w87a3"},
							[]any{alSym("adr-lbl-add"), 0, "xclo_lam_t_8753", 4},
							[]any{alSym("b"), "xfn_w87a3b"},
						},
					},
					nth(0, nth(4, xavA64W87Call("xfn_w87a3b", nil, nil))),
					xavA64W87Reader("xfn_lam_8753"),
				},
			},
			"xfn_w87a3: static closure record xclo_lam_t_8753 materialized for xfn_lam_8753, which reads x9",
		},
		[]any{
			"a64-neg-w87-sclo-direct-env",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w87a4",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w87a4"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("adr-lbl-add"), 0, "xclo_w87a4", 4},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("bl"), "xfn_lam_8754"},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("xfn_lam_8754"),
				},
			},
			"xfn_w87a4@8: function xfn_lam_8754 reads x9 as its closure environment but is entered with a static closure record in x9",
		},
		[]any{
			"a64-neg-w87-sclo-tailguard-entry",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w87a5",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w87a5"},
							[]any{alSym("adr-lbl-add"), 0, "xclo_w87a5", 4},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("adr-lbl"), 10, "xfn_lam_8755"},
							[]any{alSym("movz"), 11, 1, 0},
							[]any{alSym("b"), "rt_tail_guard"},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("xfn_lam_8755"),
				},
			},
			"xfn_w87a5@8: rt_tail_guard target x10 is not a verified closure code word or function entry",
		},
		[]any{
			"a64-neg-w87-sclo-back-edge",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					nth(0, nth(4, xavA64W87Call("xfn_w87a6", nil, nil))),
					[]any{
						"xfn_w87a6p",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w87a6p"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Ly"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("ldur-x"), 16, 0, 4},
							[]any{alSym("blr"), 16},
							[]any{alSym("lbl"), ".Ly"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_lam_8756",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_lam_8756"},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("cbz"), 0, ".Lq"},
							[]any{alSym("adr-lbl-add"), 9, "xclo_w87a6", 4},
							[]any{alSym("and-bm"), 17, 9, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lq"},
							[]any{alSym("b"), "xfn_lam_8756"},
							[]any{alSym("lbl"), ".Lq"},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"xfn_lam_8756@7: branch back to the entry of a function that reads x9 as its closure environment with an x9 that is not a guarded closure (or is a static closure record)",
		},
		[]any{
			"a64-neg-w87-sclo-spill-env",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w87a7",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w87a7"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 16},
							[]any{alSym("adr-lbl-add"), 0, "xclo_w87a7", 4},
							[]any{alSym("stur-x"), 0, 29, -16},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("and-bm"), 17, 9, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("bl"), "xfn_lam_8757"},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("xfn_lam_8757"),
				},
			},
			"xfn_w87a7@10: function xfn_lam_8757 reads x9 as its closure environment but is entered with a static closure record in x9",
		},
		[]any{
			"a64-neg-w87-sclo-undefined",
			nil,
			xavA64W87Call("xfn_w87a8", []any{[]any{alSym("adr-lbl-add"), 0, "xclo_lam_t_8758", 4}}, nil),
			"xfn_w87a8: static closure record xclo_lam_t_8758 of a function this dump does not define",
		},
		[]any{
			"a64-neg-w87-sclo-objpfx-lambda",
			nil,
			xavA64Dump(
				"xfn_w87a9",
				[]any{
					[]any{alSym("lbl"), "xfn_w87a9"},
					[]any{alSym("adr-lbl-add"), 0, "o5a1_xclo_lam_f2_8759", 4},
					[]any{alSym("ret")},
				},
			),
			"xfn_w87a9: static closure record o5a1_xclo_lam_f2_8759 of a function this dump does not define",
		},
		[]any{
			"a64-neg-w87-sclo-toplevel-reader",
			nil,
			xavA64W87Call(
				"xfn_w87a10",
				[]any{[]any{alSym("adr-lbl-add"), 0, "xclo_w87a10r", 4}},
				[]any{
					xavA64W87Reader("xfn_w87a10r"),
					[]any{
						"xfn_w87a10p",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w87a10p"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Ly"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("bl"), "xfn_w87a10r"},
							[]any{alSym("lbl"), ".Ly"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			),
			"xfn_w87a10: static closure record xclo_w87a10r materialized for xfn_w87a10r, which reads x9",
		},
		[]any{
			"a64-neg-w87-sclo-forwarding-reader",
			nil,
			xavA64W87Call(
				"xfn_w87a11",
				[]any{[]any{alSym("adr-lbl-add"), 0, "xclo_lam_t_8760", 4}},
				[]any{
					[]any{
						"xfn_lam_8760",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn_lam_8760"}, []any{alSym("b"), "xfn_lam_8761"}},
					},
					xavA64W87Reader("xfn_lam_8761"),
				},
			),
			"xfn_w87a11: static closure record xclo_lam_t_8760 materialized for xfn_lam_8760, which reads x9",
		},
		[]any{
			"a64-neg-w87-sclo-cross-unit-tier-b",
			true,
			xavA64Dump(
				"xfn_w87a12",
				[]any{
					[]any{alSym("lbl"), "xfn_w87a12"},
					[]any{alSym("adr-lbl-add"), 0, "xclo:w87ext", 4},
					[]any{alSym("ret")},
				},
			),
			"xfn_w87a12: static closure record xclo:w87ext of a function this dump does not define",
		},
		[]any{
			"a64-neg-r85-ext-xfn-colon-reader",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn:r85g1",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn:r85g1"},
							[]any{alSym("adr-lbl"), 11, "xfn:r85e1"},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("xfn:r85e1"),
				},
			},
			"xfn:r85e1: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment",
		},
		[]any{
			"a64-neg-r85-ext-objpfx-reader",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"o5a1_xfn_r85g2",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "o5a1_xfn_r85g2"},
							[]any{alSym("adr-lbl"), 11, "o5a1_xfn_r85e2"},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("o5a1_xfn_r85e2"),
				},
			},
			"o5a1_xfn_r85e2: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment",
		},
		[]any{
			"a64-neg-r85-ext-alien-reader",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_r85g3",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_r85g3"},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("b"), "alien_r85e3"},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("alien_r85e3"),
				},
			},
			"forbidden AArch64 MIR function label outside the user code namespaces: alien_r85e3",
		},
		[]any{
			"a64-neg-r85-cross-unit-xfn-colon-tier-b",
			true,
			xavA64Dump(
				"xfn_r85a4",
				[]any{
					[]any{alSym("lbl"), "xfn_r85a4"},
					[]any{alSym("adr-lbl"), 0, "xfn:r85ext"},
					[]any{alSym("ret")},
				},
			),
			"xfn_r85a4@1: forbidden cross-unit code address under --strict-unpriv: xfn:r85ext",
		},
	}
}

// Negative R85b fixtures (HIGH-1, MED-1, LOW-1): caller-side cross-unit non-exported targets (`b`/`adr-lbl`/
// `rt_tail_guard`), AArch64 function-label namespace checks, non-canonical `<pfx>xclo_lam_*` unit-private records,
// and `adr-ldr-x` namespace-aware rejections.
// local
func xavA64NegR85bCases() []any {
	return []any{
		[]any{
			"a64-neg-r85b-b-plain-evil",
			nil,
			xavA64Dump(
				"xfn_r85b1",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b1"},
					[]any{alSym("movz"), 9, 42, 0},
					[]any{alSym("b"), "evil"},
				},
			),
			"xfn_r85b1@2: forbidden cross-unit call/jump to non-exported label: evil",
		},
		[]any{
			"a64-neg-r85b-b-pfxlam",
			nil,
			xavA64Dump(
				"xfn_r85b2",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b2"},
					[]any{alSym("movz"), 9, 42, 0},
					[]any{alSym("b"), "o5a1_xfn_lam_0"},
				},
			),
			"xfn_r85b2@2: forbidden cross-unit call/jump to non-exported label: o5a1_xfn_lam_0",
		},
		[]any{
			"a64-neg-r85b-b-bare-xfn",
			nil,
			xavA64Dump(
				"xfn_r85b3",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b3"},
					[]any{alSym("movz"), 9, 42, 0},
					[]any{alSym("b"), "xfn_evil"},
				},
			),
			"xfn_r85b3@2: forbidden cross-unit call/jump to non-exported label: xfn_evil",
		},
		[]any{
			"a64-neg-r85b-b-deadlam",
			nil,
			xavA64Dump(
				"xfn_r85b4",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b4"},
					[]any{alSym("movz"), 9, 42, 0},
					[]any{alSym("b"), "xfn_lam_78"},
				},
			),
			"xfn_r85b4@2: forbidden cross-unit call/jump to non-exported label: xfn_lam_78",
		},
		[]any{
			"a64-neg-r85b-tg-plain-evil",
			nil,
			xavA64Dump(
				"xfn_r85b5",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b5"},
					[]any{alSym("adr-lbl"), 10, "evil"},
					[]any{alSym("movz"), 9, 42, 0},
					[]any{alSym("b"), "rt_tail_guard"},
				},
			),
			"xfn_r85b5@3: rt_tail_guard target x10 is not a verified closure code word or function entry",
		},
		[]any{
			"a64-neg-r85b-adr-pfxlam",
			nil,
			xavA64Dump(
				"xfn_r85b6",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b6"},
					[]any{alSym("adr-lbl"), 10, "o5a1_xfn_lam_0"},
					[]any{alSym("movz"), 9, 42, 0},
					[]any{alSym("b"), "rt_tail_guard"},
				},
			),
			"xfn_r85b6@1: forbidden cross-unit adr-lbl of non-exported code label: o5a1_xfn_lam_0",
		},
		[]any{
			"a64-neg-r85b-fn-lbl-plain",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"ground",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "ground"},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("b"), "evil"},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("evil"),
				},
			},
			"forbidden AArch64 MIR function label outside the user code namespaces: ground",
		},
		[]any{
			"a64-neg-r85b-fn-lbl-dash",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"o-5_xfn:g",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "o-5_xfn:g"},
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lx"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("b"), "o-5_xfn:evil"},
							[]any{alSym("lbl"), ".Lx"},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("o-5_xfn:evil"),
				},
			},
			"forbidden AArch64 MIR function label outside the user code namespaces: o-5_xfn:g",
		},
		[]any{
			"a64-neg-r85b-ext-pfx-colon-reader",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"o5a1_xfn:r85g3",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "o5a1_xfn:r85g3"},
							[]any{alSym("adr-lbl"), 11, "o5a1_xfn:r85e3"},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("o5a1_xfn:r85e3"),
				},
			},
			"o5a1_xfn:r85e3: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment",
		},
		[]any{
			"a64-neg-r85b-sclo-pfxlam-noncanon",
			nil,
			xavA64Dump(
				"xfn_r85b10",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b10"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("adr-lbl-add"), 0, "o5a1_xclo_lam_foo", 4},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("ldur-x"), 16, 0, 4},
					[]any{alSym("blr"), 16},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"xfn_r85b10: static closure record o5a1_xclo_lam_foo of a function this dump does not define",
		},
		[]any{
			"a64-neg-r85b-adr-ldr-xfn-colon",
			nil,
			xavA64Dump(
				"xfn_r85b11",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b11"},
					[]any{alSym("adr-ldr-x"), 0, "xfn:foo"},
					[]any{alSym("ret")},
				},
			),
			"xfn_r85b11@1: forbidden adr-ldr-x of code or jump-table label: xfn:foo",
		},
		[]any{
			"a64-neg-r85b-adr-ldr-pfx-xfn",
			nil,
			xavA64Dump(
				"xfn_r85b12",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b12"},
					[]any{alSym("adr-ldr-x"), 0, "o5a1_xfn_foo"},
					[]any{alSym("ret")},
				},
			),
			"xfn_r85b12@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xfn_foo",
		},
		[]any{
			"a64-neg-r85b-adr-ldr-pfx-jtbl",
			nil,
			xavA64Dump(
				"xfn_r85b13",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b13"},
					[]any{alSym("adr-ldr-x"), 0, "o5a1_xjtbl_3"},
					[]any{alSym("ret")},
				},
			),
			"xfn_r85b13@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xjtbl_3",
		},
		[]any{
			"a64-neg-r85b-adr-ldr-alien",
			nil,
			xavA64Dump(
				"xfn_r85b14",
				[]any{
					[]any{alSym("lbl"), "xfn_r85b14"},
					[]any{alSym("adr-ldr-x"), 0, "alien_foo"},
					[]any{alSym("ret")},
				},
			),
			"xfn_r85b14@1: forbidden adr-ldr-x of code or jump-table label: alien_foo",
		},
		[]any{
			"a64-neg-r85c-xaotop-reader",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_r85c1",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_r85c1"},
							[]any{alSym("adr-lbl"), 11, "xfn_xa_top_o9c3_"},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("xfn_xa_top_o9c3_"),
				},
			},
			"xfn_xa_top_o9c3_: root entrypoint reads x9 as its closure environment on entry, but no verified caller in this dump passes it one",
		},
		[]any{
			"a64-neg-r85c-mid-xfn-colon-lbl",
			nil,
			xavA64Dump(
				"xfn:r85cg",
				[]any{
					[]any{alSym("lbl"), "xfn:r85cg"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("lbl"), "xfn:mid"},
					[]any{alSym("ldur-x"), 0, 9, 36},
					[]any{alSym("lbl"), ".Lx"},
					[]any{alSym("ret")},
				},
			),
			"xfn:r85cg@5: forbidden AArch64 label definition outside local code namespaces: xfn:mid",
		},
		[]any{
			"a64-neg-r85d-wp-top-reader",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_r85d1",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_r85d1"},
							[]any{alSym("adr-lbl"), 11, "xfn_r85d1e"},
							[]any{alSym("ret")},
						},
					},
					xavA64W87Reader("xfn_r85d1e"),
				},
			},
			"xfn_r85d1e: top-level function reads x9 as its closure environment on entry; the host enters it through its static closure record",
		},
		[]any{
			"a64-neg-r85d-wp-top-fwd",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_r85d2",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_r85d2"},
							[]any{alSym("adr-lbl"), 11, "xfn_r85d2e"},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_r85d2e",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn_r85d2e"}, []any{alSym("b"), "xfn_lam_85d2"}},
					},
					xavA64W87Reader("xfn_lam_85d2"),
				},
			},
			"xfn_r85d2e@1: function xfn_lam_85d2 reads x9 as its closure environment but is entered directly, not through the code word of its own closure (another closure may hold fewer captured slots)",
		},
	}
}

// Positive W8-7 fixtures: static closure records of functions that never read x9 (called through their code word,
// handed to rt_call_clo), a capturing lambda reached only through its heap closure, and (Tier A only) the exported
// record of another unit.
// local
func xavA64W87PosCases() []any {
	return []any{
		[]any{
			"a64-pos-w87-sclo-codeword-call",
			true,
			xavA64W87Call(
				"xfn_w87ap1",
				[]any{[]any{alSym("adr-lbl-add"), 0, "xclo_lam_t_8771", 4}},
				[]any{
					[]any{
						"xfn_lam_8771",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn_lam_8771"}, []any{alSym("movz"), 0, 7, 0}, []any{alSym("ret")}},
					},
				},
			),
		},
		[]any{
			"a64-pos-w87-sclo-callclo",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_w87ap2",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_w87ap2"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("adr-lbl-add"), 0, "xclo_lam_f4_8772", 4},
							[]any{alSym("movz"), 1, 0, 0},
							[]any{alSym("bl"), "rt_call_clo"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_lam_8772",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn_lam_8772"}, []any{alSym("movz"), 0, 8, 0}, []any{alSym("ret")}},
					},
				},
			},
		},
		[]any{
			"a64-pos-w87-sclo-heap-capturing-sibling",
			true,
			xavA64W87Call(
				"xfn_w87ap3",
				[]any{
					[]any{alSym("adr-lbl"), 0, "xfn_lam_8773"},
					[]any{alSym("movz"), 1, 8, 0},
					[]any{alSym("movz"), 2, 8, 0},
					[]any{alSym("movz"), 3, 7, 0},
					[]any{alSym("bl"), "rt_alloc_clo"},
					[]any{alSym("adr-lbl-add"), 1, "xclo_lam_t_8774", 4},
				},
				[]any{
					xavA64W87Reader("xfn_lam_8773"),
					[]any{
						"xfn_lam_8774",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn_lam_8774"}, []any{alSym("movz"), 0, 7, 0}, []any{alSym("ret")}},
					},
				},
			),
		},
		[]any{
			"a64-pos-w87-sclo-cross-unit-export",
			nil,
			xavA64Dump(
				"xfn_w87ap4",
				[]any{
					[]any{alSym("lbl"), "xfn_w87ap4"},
					[]any{alSym("adr-lbl-add"), 0, "xclo:w87ext", 4},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-r85-sclo-xclo-colon-call",
			true,
			xavA64W87Call(
				"xfn:r85ap5",
				[]any{[]any{alSym("adr-lbl-add"), 0, "xclo:r85h5", 4}},
				[]any{
					[]any{
						"xfn:r85h5",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn:r85h5"}, []any{alSym("movz"), 0, 7, 0}, []any{alSym("ret")}},
					},
				},
			),
		},
	}
}

// W9-3 AArch64 dump: function `fname` allocating a heap closure for `code` with `nenv` captured slots (rt_alloc_clo),
// guarding it into x9 and then running `tail` (the transfer under test, from instruction 12) inside its frame, plus
// the extra function entries `more`.
// local
func xavA64W93Heap(fname string, code string, nenv int64, tail []any, more []any) []any {
	return []any{
		alSym("xa-air-a64-mir-dump"),
		"a64-test",
		nil,
		nil,
		alCons([]any{
			fname,
			0,
			32,
			true,
			append(
				[]any{
					[]any{alSym("lbl"), fname},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("adr-lbl"), 0, code},
					[]any{alSym("movz"), 1, 8, 0},
					[]any{alSym("movz"), 2, nenv, 0},
					[]any{alSym("movz"), 3, 7, 0},
					[]any{alSym("bl"), "rt_alloc_clo"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lw93x"},
					[]any{alSym("mov-rr"), 9, 0},
				},
				append(
					tail,
					[]any{
						[]any{alSym("lbl"), ".Lw93x"},
						[]any{alSym("mov-rr"), 31, 29},
						[]any{alSym("ldp-post"), 29, 30, 31, 2},
						[]any{alSym("ret")},
					},
				),
			),
		}, more),
	}
}

// W9-3 AArch64 function entry `fname` whose body is `insts` after its entry label.
// local
func xavA64W93Fn(fname string, insts []any) []any {
	return []any{fname, 0, 32, true, alCons([]any{alSym("lbl"), fname}, insts)}
}

// W9-3 AArch64 closure body `fname` that copies x9 into x4 (as compiled lambdas do), calls its first captured slot as a
// closure after an arity-`k` guard and dereferences the result: x4 is an argument of that call only when `k` is at
// least 5 (xav-env-a-clo-use).
// local
func xavA64W93CloReader(fname string, k int64) []any {
	return xavA64W93Fn(
		fname,
		[]any{
			[]any{alSym("stp-pre"), 29, 30, 31, -2},
			[]any{alSym("mov-rr"), 29, 31},
			[]any{alSym("mov-rr"), 4, 9},
			[]any{alSym("ldur-x"), 1, 9, 36},
			[]any{alSym("and-bm"), 17, 1, 0, 2},
			[]any{alSym("cmp-i"), 17, 4},
			[]any{alSym("bcond"), "ne", ".Lq"},
			[]any{alSym("ldur-x"), 17, 1, 12},
			[]any{alSym("cmp-i"), 17, k},
			[]any{alSym("bcond"), "ne", ".Lq"},
			[]any{alSym("mov-rr"), 9, 1},
			[]any{alSym("ldur-x"), 16, 1, 4},
			[]any{alSym("blr"), 16},
			[]any{alSym("ldur-x"), 2, 0, 7},
			[]any{alSym("lbl"), ".Lq"},
			[]any{alSym("mov-rr"), 31, 29},
			[]any{alSym("ldp-post"), 29, 30, 31, 2},
			[]any{alSym("ret")},
		},
	)
}

// The closure call through x0's own code word (x9 its closure) that ends most W9-3 capture-count fixtures.
// local
func xavA64W93OwnCall() []any {
	return []any{
		[]any{alSym("ldur-x"), 17, 0, 12},
		[]any{alSym("cmp-i"), 17, 1},
		[]any{alSym("bcond"), "ne", ".Lw93x"},
		[]any{alSym("ldur-x"), 16, 0, 4},
		[]any{alSym("blr"), 16},
	}
}

// Negative W9-3 fixtures (direct entry): a function that reads x9 on entry is entered only through the code word of
// its own closure or by itself with its unmodified entry x9, so another function's guarded heap closure (a direct,
// conditional or rt_tail_guard transfer), a guarded parameter, a static record laundered through a call return or
// the heap, and a branch or call back to its own entry with another closure are refused.
// local
func xavA64NegW93EntryCases() []any {
	rd := "reads x9 as its closure environment but is entered directly, not through the code word of its own closure"
	other := func(nm string) []any {
		return xavA64W93Fn(nm, []any{[]any{alSym("movz"), 0, 7, 0}, []any{alSym("ret")}})
	}
	return []any{
		[]any{
			"a64-neg-w93-heap-other-direct-b",
			nil,
			xavA64W93Heap(
				"xfn_w93a1",
				"xfn_lam_9381o",
				0,
				[]any{
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("b"), "xfn_lam_9381"},
				},
				[]any{other("xfn_lam_9381o"), xavA64W87Reader("xfn_lam_9381")},
			),
			alCat("xfn_w93a1@14: function xfn_lam_9381 ", rd),
		},
		[]any{
			"a64-neg-w93-heap-other-direct-bl",
			nil,
			xavA64W93Heap(
				"xfn_w93a2",
				"xfn_lam_9382o",
				0,
				[]any{[]any{alSym("bl"), "xfn_lam_9382"}},
				[]any{other("xfn_lam_9382o"), xavA64W87Reader("xfn_lam_9382")},
			),
			alCat("xfn_w93a2@12: function xfn_lam_9382 ", rd),
		},
		[]any{
			"a64-neg-w93-heap-other-tailguard-entry",
			nil,
			xavA64W93Heap(
				"xfn_w93a3",
				"xfn_lam_9383o",
				0,
				[]any{
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("adr-lbl"), 10, "xfn_lam_9383"},
					[]any{alSym("movz"), 11, 1, 0},
					[]any{alSym("b"), "rt_tail_guard"},
				},
				[]any{other("xfn_lam_9383o"), xavA64W87Reader("xfn_lam_9383")},
			),
			"xfn_w93a3@16: rt_tail_guard target x10 is the entry of another function that reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-w93-heap-other-cond-branch",
			nil,
			xavA64W93Heap(
				"xfn_w93a4",
				"xfn_lam_9384o",
				0,
				[]any{
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("cbz"), 1, "xfn_lam_9384"},
					[]any{alSym("ret")},
				},
				[]any{other("xfn_lam_9384o"), xavA64W87Reader("xfn_lam_9384")},
			),
			alCat("xfn_w93a4@14: function xfn_lam_9384 ", rd),
		},
		[]any{
			"a64-neg-w93-param-direct-b",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					xavA64W93Fn(
						"xfn_w93a5",
						[]any{
							[]any{alSym("and-bm"), 17, 0, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lq"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("b"), "xfn_lam_9385"},
							[]any{alSym("lbl"), ".Lq"},
							[]any{alSym("ret")},
						},
					),
					xavA64W87Reader("xfn_lam_9385"),
				},
			},
			alCat("xfn_w93a5@5: function xfn_lam_9385 ", rd),
		},
		[]any{
			"a64-neg-w93-launder-call-return",
			nil,
			xavA64W87Call(
				"xfn_w93a6",
				[]any{
					[]any{alSym("bl"), "xfn_w93a6r"},
					[]any{alSym("and-bm"), 17, 0, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lx"},
					[]any{alSym("mov-rr"), 9, 0},
					[]any{alSym("bl"), "xfn_lam_9386"},
				},
				[]any{
					xavA64W93Fn(
						"xfn_w93a6r",
						[]any{[]any{alSym("adr-lbl-add"), 0, "xclo_w93a6r", 4}, []any{alSym("ret")}},
					),
					xavA64W87Reader("xfn_lam_9386"),
				},
			),
			"xfn_w93a6@8: function xfn_lam_9386 reads x9 as its closure environment but is entered with a static closure record in x9 (no captured slots)",
		},
		[]any{
			"a64-neg-w93-launder-heap-store",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					xavA64W93Fn(
						"xfn_w93a7",
						[]any{
							[]any{alSym("adr-lbl-add"), 0, "xclo_w93a7", 4},
							[]any{alSym("stur-x"), 0, 1, 7},
							[]any{alSym("ldur-x"), 2, 1, 7},
							[]any{alSym("and-bm"), 17, 2, 0, 2},
							[]any{alSym("cmp-i"), 17, 4},
							[]any{alSym("bcond"), "ne", ".Lq"},
							[]any{alSym("mov-rr"), 9, 2},
							[]any{alSym("b"), "xfn_lam_9387"},
							[]any{alSym("lbl"), ".Lq"},
							[]any{alSym("ret")},
						},
					),
					xavA64W87Reader("xfn_lam_9387"),
				},
			},
			alCat("xfn_w93a7@8: function xfn_lam_9387 ", rd),
		},
		[]any{
			"a64-neg-w93-back-edge-other-closure",
			nil,
			xavA64Dump(
				"xfn_lam_9388",
				[]any{
					[]any{alSym("lbl"), "xfn_lam_9388"},
					[]any{alSym("ldur-x"), 0, 9, 36},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lq"},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("b"), "xfn_lam_9388"},
					[]any{alSym("lbl"), ".Lq"},
					[]any{alSym("ret")},
				},
			),
			"xfn_lam_9388@6: branch back to the entry of a function that reads x9 as its closure environment with an x9 other than its unmodified entry closure",
		},
		[]any{
			"a64-neg-w93-self-call-other-closure",
			nil,
			xavA64Dump(
				"xfn_lam_9389",
				[]any{
					[]any{alSym("lbl"), "xfn_lam_9389"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("ldur-x"), 0, 9, 36},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lq"},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("bl"), "xfn_lam_9389"},
					[]any{alSym("lbl"), ".Lq"},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"xfn_lam_9389@8: function xfn_lam_9389 reads x9 as its closure environment but is entered again with an x9 other than its unmodified entry closure",
		},
		[]any{
			"a64-neg-w93-self-tailguard-other-closure",
			nil,
			xavA64Dump(
				"xfn_lam_9390",
				[]any{
					[]any{alSym("lbl"), "xfn_lam_9390"},
					[]any{alSym("ldur-x"), 0, 9, 36},
					[]any{alSym("and-bm"), 17, 1, 0, 2},
					[]any{alSym("cmp-i"), 17, 4},
					[]any{alSym("bcond"), "ne", ".Lq"},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("adr-lbl"), 10, "xfn_lam_9390"},
					[]any{alSym("movz"), 11, 1, 0},
					[]any{alSym("b"), "rt_tail_guard"},
					[]any{alSym("lbl"), ".Lq"},
					[]any{alSym("ret")},
				},
			),
			"xfn_lam_9390@8: rt_tail_guard target x10 is not a verified closure code word or function entry",
		},
	}
}

// Negative W9-3 fixtures (capture count, and the fxxor / movk audit of xa_irv_a64.aln): rt_alloc_clo must allocate
// at least the captured slots its closure body reads (a short or zero count, a count that is no constant, an
// unbounded extent, an undefined body, a tail transfer); a movk on a code-address marker is no exact constant (it made
// an `sub-ext sp` move sp by a whole code address while the verifier counted 16 bytes); a register in both unk-m and
// ctop-m stays in the pointer mask (`fxor` is bitwise OR there).
// local
func xavA64NegW93AllocCases() []any {
	wd := ", whose closure environment escapes or is read at an unknown offset"
	return []any{
		[]any{
			"a64-neg-w93-alloc-short",
			nil,
			xavA64W93Heap(
				"xfn_w93a11",
				"xfn_lam_9391",
				1,
				xavA64W93OwnCall(),
				[]any{xavA64W93Fn("xfn_lam_9391", []any{[]any{alSym("ldur-x"), 0, 9, 44}, []any{alSym("ret")}})},
			),
			"xfn_w93a11@7: rt_alloc_clo of xfn_lam_9391 allocates 1 captured slots, but its body reads 2",
		},
		[]any{
			"a64-neg-w93-alloc-zero",
			nil,
			xavA64W93Heap(
				"xfn_w93a12",
				"xfn_lam_9392",
				0,
				xavA64W93OwnCall(),
				[]any{xavA64W87Reader("xfn_lam_9392")},
			),
			"xfn_w93a12@7: rt_alloc_clo of xfn_lam_9392 allocates 0 captured slots, but its body reads 1",
		},
		[]any{
			"a64-neg-w93-alloc-nonconst-nenv",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					xavA64W93Fn(
						"xfn_w93a13",
						[]any{
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("adr-lbl"), 0, "xfn_lam_9393"},
							[]any{alSym("movz"), 1, 8, 0},
							[]any{alSym("mov-rr"), 2, 5},
							[]any{alSym("movz"), 3, 7, 0},
							[]any{alSym("bl"), "rt_alloc_clo"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					),
					xavA64W87Reader("xfn_lam_9393"),
				},
			},
			"xfn_w93a13@7: rt_alloc_clo of xfn_lam_9393 (its body reads 1 captured slots) with no same-block constant nenv in x2",
		},
		[]any{
			"a64-neg-w93-alloc-indexed-env",
			nil,
			xavA64W93Heap(
				"xfn_w93a14",
				"xfn_lam_9394",
				8,
				xavA64W93OwnCall(),
				[]any{
					xavA64W93Fn(
						"xfn_lam_9394",
						[]any{[]any{alSym("movz"), 1, 0, 0}, []any{alSym("ldr-rx"), 0, 9, 1, 1}, []any{alSym("ret")}},
					),
				},
			),
			alCat("xfn_w93a14@7: rt_alloc_clo of xfn_lam_9394", wd),
		},
		[]any{
			"a64-neg-w93-alloc-env-escape",
			nil,
			xavA64W93Heap(
				"xfn_w93a15",
				"xfn_lam_9395",
				8,
				xavA64W93OwnCall(),
				[]any{
					xavA64W93Fn(
						"xfn_lam_9395",
						[]any{[]any{alSym("stur-x"), 9, 1, 7}, []any{alSym("ldur-x"), 0, 9, 36}, []any{alSym("ret")}},
					),
				},
			),
			alCat("xfn_w93a15@7: rt_alloc_clo of xfn_lam_9395", wd),
		},
		[]any{
			"a64-neg-w93-alloc-env-launder-call",
			nil,
			xavA64W93Heap(
				"xfn_w93a16",
				"xfn_lam_9396",
				8,
				xavA64W93OwnCall(),
				[]any{
					xavA64W93Fn(
						"xfn_lam_9396",
						[]any{
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("mov-rr"), 0, 9},
							[]any{alSym("bl"), "xfn_w93a16i"},
							[]any{alSym("ldur-x"), 1, 0, 44},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					),
					xavA64W93Fn("xfn_w93a16i", []any{[]any{alSym("ret")}}),
				},
			),
			alCat("xfn_w93a16@7: rt_alloc_clo of xfn_lam_9396", wd),
		},
		[]any{
			"a64-neg-w93-alloc-derived-offset",
			nil,
			xavA64W93Heap(
				"xfn_w93a17",
				"xfn_lam_9397",
				1,
				xavA64W93OwnCall(),
				[]any{
					xavA64W93Fn(
						"xfn_lam_9397",
						[]any{[]any{alSym("add-i"), 1, 9, 8}, []any{alSym("ldur-x"), 0, 1, 36}, []any{alSym("ret")}},
					),
				},
			),
			"xfn_w93a17@7: rt_alloc_clo of xfn_lam_9397 allocates 1 captured slots, but its body reads 2",
		},
		[]any{
			"a64-neg-w93-alloc-copy-read",
			nil,
			xavA64W93Heap(
				"xfn_w93a18",
				"xfn_lam_9398",
				2,
				xavA64W93OwnCall(),
				[]any{
					xavA64W93Fn(
						"xfn_lam_9398",
						[]any{[]any{alSym("mov-rr"), 1, 9}, []any{alSym("ldur-x"), 0, 1, 52}, []any{alSym("ret")}},
					),
				},
			),
			"xfn_w93a18@7: rt_alloc_clo of xfn_lam_9398 allocates 2 captured slots, but its body reads 3",
		},
		[]any{
			"a64-neg-w93-alloc-loop-pointer",
			nil,
			xavA64W93Heap(
				"xfn_w93a19",
				"xfn_lam_9399",
				8,
				xavA64W93OwnCall(),
				[]any{
					xavA64W93Fn(
						"xfn_lam_9399",
						[]any{
							[]any{alSym("add-i"), 1, 9, 36},
							[]any{alSym("lbl"), ".Lw93l"},
							[]any{alSym("ldur-x"), 0, 1, 0},
							[]any{alSym("add-i"), 1, 1, 8},
							[]any{alSym("cbnz"), 0, ".Lw93l"},
							[]any{alSym("ret")},
						},
					),
				},
			),
			alCat("xfn_w93a19@7: rt_alloc_clo of xfn_lam_9399", wd),
		},
		[]any{
			"a64-neg-w93-alloc-env-closure-arg",
			nil,
			xavA64W93Heap(
				"xfn_w93a25",
				"xfn_lam_9402",
				8,
				xavA64W93OwnCall(),
				[]any{xavA64W93CloReader("xfn_lam_9402", 5)},
			),
			alCat("xfn_w93a25@7: rt_alloc_clo of xfn_lam_9402", wd),
		},
		[]any{
			"a64-neg-w93-alloc-env-self-store",
			nil,
			xavA64W93Heap(
				"xfn_w93a26",
				"xfn_lam_9403",
				1,
				xavA64W93OwnCall(),
				[]any{
					xavA64W93Fn(
						"xfn_lam_9403",
						[]any{
							[]any{alSym("stur-x"), 9, 9, 36},
							[]any{alSym("ldur-x"), 1, 9, 36},
							[]any{alSym("ldur-x"), 0, 1, 44},
							[]any{alSym("ret")},
						},
					),
				},
			),
			alCat("xfn_w93a26@7: rt_alloc_clo of xfn_lam_9403", wd),
		},
		[]any{
			"a64-neg-w93-alloc-arity-short",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					xavA64W93Fn(
						"xfn_w93a27",
						[]any{
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("adr-lbl"), 0, "xfn_lam_9404"},
							[]any{alSym("movz"), 1, 1, 0},
							[]any{alSym("movz"), 2, 0, 0},
							[]any{alSym("movz"), 3, 7, 0},
							[]any{alSym("bl"), "rt_alloc_clo"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					),
					xavA64W93Fn("xfn_lam_9404", []any{[]any{alSym("mov-rr"), 0, 4}, []any{alSym("ret")}}),
				},
			},
			"xfn_w93a27@7: rt_alloc_clo of xfn_lam_9404 declares arity 1 in x1, but its body reads 5 argument registers",
		},
		[]any{
			"a64-neg-w93-alloc-arity-nonconst",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					xavA64W93Fn(
						"xfn_w93a28",
						[]any{
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("adr-lbl"), 0, "xfn_lam_9405"},
							[]any{alSym("mov-rr"), 1, 5},
							[]any{alSym("movz"), 2, 0, 0},
							[]any{alSym("movz"), 3, 7, 0},
							[]any{alSym("bl"), "rt_alloc_clo"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					),
					xavA64W93Fn("xfn_lam_9405", []any{[]any{alSym("add-i"), 0, 0, 8}, []any{alSym("ret")}}),
				},
			},
			"xfn_w93a28@7: rt_alloc_clo of xfn_lam_9405 declares arity <no same-block constant> in x1, but its body reads 1 argument registers",
		},
		[]any{
			"a64-neg-w93-alloc-undefined",
			nil,
			xavA64W93Heap("xfn_w93a20", "xfn_lam_9400", 8, xavA64W93OwnCall(), nil),
			"xfn_w93a20@3: forbidden cross-unit adr-lbl of non-exported code label: xfn_lam_9400",
		},
		[]any{
			"a64-neg-w93-alloc-tail-short",
			nil,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					xavA64W93Fn(
						"xfn_w93a21",
						[]any{
							[]any{alSym("adr-lbl"), 0, "xfn_lam_9401"},
							[]any{alSym("movz"), 1, 8, 0},
							[]any{alSym("movz"), 2, 0, 0},
							[]any{alSym("movz"), 3, 7, 0},
							[]any{alSym("b"), "rt_alloc_clo"},
						},
					),
					xavA64W87Reader("xfn_lam_9401"),
				},
			},
			"xfn_w93a21@5: rt_alloc_clo of xfn_lam_9401 allocates 0 captured slots, but its body reads 1",
		},
		[]any{
			"a64-neg-w93-movk-mark-sp",
			nil,
			xavA64Dump(
				"xfn_w93a22",
				[]any{
					[]any{alSym("lbl"), "xfn_w93a22"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("adr-lbl"), 1, "xfn_w93a22"},
					[]any{alSym("movk"), 1, 16, 0},
					[]any{alSym("sub-ext"), 31, 31, 1},
					[]any{alSym("movz"), 2, 7, 0},
					[]any{alSym("stur-x"), 2, 31, 0},
					[]any{alSym("add-ext"), 31, 31, 1},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			"xfn_w93a22@5: unknown dynamic sp adjustment",
		},
		[]any{
			"a64-neg-w93-ptrmask-overlap-adr-str",
			nil,
			xavA64Dump(
				"xfn_w93a23",
				[]any{
					[]any{alSym("lbl"), "xfn_w93a23"},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("adr-str-x"), 1, 16, "xglb_w93a23"},
					[]any{alSym("ret")},
				},
			),
			"xfn_w93a23@2: forbidden adr-str-x escaping TC/frame/stack pointer to global",
		},
		[]any{
			"a64-neg-w93-ptrmask-overlap-fmov",
			nil,
			xavA64Dump(
				"xfn_w93a24",
				[]any{
					[]any{alSym("lbl"), "xfn_w93a24"},
					[]any{alSym("ldr-x"), 1, 28, 208},
					[]any{alSym("fmov-dx"), 0, 1},
					[]any{alSym("ret")},
				},
			),
			"xfn_w93a24@2: forbidden move of TC/frame/stack pointer into FP/SIMD register",
		},
	}
}

// Positive W9-3 fixtures: rt_alloc_clo covering every captured slot the body reads (exactly, through a derived pointer,
// or none beyond the closure head), a body re-entering itself with its unmodified entry x9 (rt_tail_guard, a branch
// after a copy round trip), and a movk on a tracked constant that stays exact.
// local
func xavA64W93PosCases() []any {
	return []any{
		[]any{
			"a64-pos-w93-alloc-exact",
			true,
			xavA64W93Heap(
				"xfn_w93ap1",
				"xfn_lam_9411",
				3,
				xavA64W93OwnCall(),
				[]any{
					xavA64W93Fn(
						"xfn_lam_9411",
						[]any{
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("ldur-x"), 1, 9, 44},
							[]any{alSym("ldur-x"), 2, 9, 52},
							[]any{alSym("ret")},
						},
					),
				},
			),
		},
		[]any{
			"a64-pos-w93-alloc-head-only",
			true,
			xavA64W93Heap(
				"xfn_w93ap2",
				"xfn_lam_9412",
				0,
				xavA64W93OwnCall(),
				[]any{
					xavA64W93Fn(
						"xfn_lam_9412",
						[]any{[]any{alSym("ldur-x"), 0, 9, 4}, []any{alSym("ldur-x"), 1, 9, 28}, []any{alSym("ret")}},
					),
				},
			),
		},
		[]any{
			"a64-pos-w93-alloc-derived",
			true,
			xavA64W93Heap(
				"xfn_w93ap3",
				"xfn_lam_9413",
				2,
				xavA64W93OwnCall(),
				[]any{
					xavA64W93Fn(
						"xfn_lam_9413",
						[]any{[]any{alSym("add-i"), 1, 9, 8}, []any{alSym("ldur-x"), 0, 1, 36}, []any{alSym("ret")}},
					),
				},
			),
		},
		[]any{
			"a64-pos-w93-self-tailguard",
			true,
			xavA64Dump(
				"xfn_lam_9414",
				[]any{
					[]any{alSym("lbl"), "xfn_lam_9414"},
					[]any{alSym("ldur-x"), 0, 9, 36},
					[]any{alSym("cbz"), 0, ".Lq"},
					[]any{alSym("adr-lbl"), 10, "xfn_lam_9414"},
					[]any{alSym("movz"), 11, 1, 0},
					[]any{alSym("b"), "rt_tail_guard"},
					[]any{alSym("lbl"), ".Lq"},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w93-copy-round-trip-back-edge",
			true,
			xavA64Dump(
				"xfn_lam_9415",
				[]any{
					[]any{alSym("lbl"), "xfn_lam_9415"},
					[]any{alSym("mov-rr"), 1, 9},
					[]any{alSym("ldur-x"), 0, 9, 36},
					[]any{alSym("mov-rr"), 9, 1},
					[]any{alSym("cbz"), 0, ".Lq"},
					[]any{alSym("b"), "xfn_lam_9415"},
					[]any{alSym("lbl"), ".Lq"},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-w93-stale-env-copy-closure-call",
			true,
			xavA64W93Heap(
				"xfn_w93ap7",
				"xfn_lam_9416",
				1,
				xavA64W93OwnCall(),
				[]any{xavA64W93CloReader("xfn_lam_9416", 1)},
			),
		},
		[]any{
			"a64-pos-w93-alloc-arity-exact",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					xavA64W93Fn(
						"xfn_w93ap8",
						[]any{
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("adr-lbl"), 0, "xfn_lam_9417"},
							[]any{alSym("movz"), 1, 2, 0},
							[]any{alSym("movz"), 2, 0, 0},
							[]any{alSym("movz"), 3, 7, 0},
							[]any{alSym("bl"), "rt_alloc_clo"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					),
					xavA64W93Fn("xfn_lam_9417", []any{[]any{alSym("add-r"), 0, 0, 1}, []any{alSym("ret")}}),
				},
			},
		},
		[]any{
			"a64-pos-w93-arity0-funcall-tail",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					xavA64W93Fn(
						"xfn_w93ap9",
						[]any{
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("adr-lbl"), 0, "xfn_lam_9418"},
							[]any{alSym("movz"), 1, 0, 0},
							[]any{alSym("movz"), 2, 1, 0},
							[]any{alSym("movz"), 3, 7, 0},
							[]any{alSym("bl"), "rt_alloc_clo"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					),
					xavA64W93Fn(
						"xfn_lam_9418",
						[]any{[]any{alSym("ldur-x"), 0, 9, 36}, []any{alSym("b"), "xfn_w93ap9f"}},
					),
					xavA64W93Fn(
						"xfn_w93ap9f",
						[]any{
							[]any{alSym("and-bm"), 1, 0, 0, 2},
							[]any{alSym("cmp-i"), 1, 4},
							[]any{alSym("bcond"), "ne", ".Lq"},
							[]any{alSym("ldur-x"), 17, 0, 12},
							[]any{alSym("cbnz"), 17, ".Lq"},
							[]any{alSym("mov-rr"), 9, 0},
							[]any{alSym("ldur-x"), 16, 9, 4},
							[]any{alSym("br"), 16},
							[]any{alSym("lbl"), ".Lq"},
							[]any{alSym("ret")},
						},
					),
				},
			},
		},
		[]any{
			"a64-pos-w93-mv2-return-arity0",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					xavA64W93Fn(
						"xfn_w93ap10",
						[]any{
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("adr-lbl"), 0, "xfn_lam_9419"},
							[]any{alSym("movz"), 1, 0, 0},
							[]any{alSym("movz"), 2, 1, 0},
							[]any{alSym("movz"), 3, 7, 0},
							[]any{alSym("bl"), "rt_alloc_clo"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					),
					xavA64W93Fn(
						"xfn_lam_9419",
						[]any{
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("ldur-x"), 0, 9, 36},
							[]any{alSym("mov-rr"), 1, 0},
							[]any{alSym("movz"), 16, 2, 0},
							[]any{alSym("str-x"), 16, 28, 216},
							[]any{alSym("ldr-x"), 16, 29, 0},
							[]any{alSym("str-x"), 16, 28, 224},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					),
				},
			},
		},
		[]any{
			"a64-pos-w93-movk-const-sp",
			true,
			xavA64Dump(
				"xfn_w93ap6",
				[]any{
					[]any{alSym("lbl"), "xfn_w93ap6"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("movz"), 1, 16, 0},
					[]any{alSym("movk"), 1, 0, 1},
					[]any{alSym("sub-ext"), 31, 31, 1},
					[]any{alSym("movz"), 2, 7, 0},
					[]any{alSym("stur-x"), 2, 31, 0},
					[]any{alSym("add-ext"), 31, 31, 1},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
		},
	}
}

// Positive AArch64 ISR x9 save/reload regression: entry-block save of x9 restored only in epilogue tail is not an
// x9 closure-environment read.
// local
func xavA64IsrX9PosCases() []any {
	return []any{
		[]any{
			"a64-pos-isr-x9-save-reload",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_isr_a64p1a",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64p1a"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("bl"), "xfn_isr_a64p1b"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_isr_a64p1b",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64p1b"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 16},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("movz"), 9, 0, 0},
							[]any{alSym("movz"), 0, 7, 0},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
		},
	}
}

// Negative AArch64 ISR x9 save/reload regressions: mid-body reload, sp-based ldp-off/ldr-w/ldp-post laundering,
// and add-ext sp aliasing must still mark the callee as an x9 closure-environment reader.
// local
func xavA64IsrX9NegCases() []any {
	return []any{
		[]any{
			"a64-neg-isr-x9-mid-reload",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_isr_a64n1a",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64n1a"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("bl"), "xfn_isr_a64n1b"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_isr_a64n1b",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64n1b"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 16},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("ldur-x"), 0, 29, -16},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-isr-x9-sp-ldpoff",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_isr_a64n2a",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64n2a"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("bl"), "xfn_isr_a64n2b"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_isr_a64n2b",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64n2b"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 16},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("ldp-off"), 0, 1, 31, 0},
							[]any{alSym("ldur-x"), 2, 0, 36},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-isr-x9-sp-ldrw",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_isr_a64n3a",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64n3a"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("bl"), "xfn_isr_a64n3b"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_isr_a64n3b",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64n3b"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 16},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("ldr-w"), 0, 31, 0},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-isr-x9-add-ext-sp",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_isr_a64n4a",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64n4a"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("bl"), "xfn_isr_a64n4b"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_isr_a64n4b",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64n4b"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 16},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("movz"), 1, 0, 0},
							[]any{alSym("add-ext"), 0, 31, 1},
							[]any{alSym("ldur-x"), 2, 0, 0},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
		[]any{
			"a64-neg-isr-x9-ldp-post-sp",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_isr_a64n5a",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64n5a"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("movz"), 9, 4096, 0},
							[]any{alSym("bl"), "xfn_isr_a64n5b"},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
					[]any{
						"xfn_isr_a64n5b",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_isr_a64n5b"},
							[]any{alSym("stp-pre"), 29, 30, 31, -2},
							[]any{alSym("mov-rr"), 29, 31},
							[]any{alSym("sub-i"), 31, 31, 16},
							[]any{alSym("stur-x"), 9, 29, -16},
							[]any{alSym("ldp-post"), 0, 1, 31, 2},
							[]any{alSym("ldur-x"), 9, 29, -16},
							[]any{alSym("mov-rr"), 31, 29},
							[]any{alSym("ldp-post"), 29, 30, 31, 2},
							[]any{alSym("ret")},
						},
					},
				},
			},
			"reads x9 as its closure environment",
		},
	}
}

// Frame-link negatives (R141): a load that may read a saved frame link (the own saved x29 through x29, its sp alias, a
// pair, a partial or misaligned word, a caller-frame word, a stale word below sp, the caller's frame record through x29
// of an unframed function or a catch record, a register-offset frame load) is an unknown-offset frame pointer, so the
// store through it into the caller's frame record (its saved x30 included), its escape and its return are refused, an
// FP/SIMD load of it is refused outright, and `ret` may not return a frame, stack or TC pointer in x0.
// local
func xavA64NegFrameLinkCases() []any {
	un := "store through unknown-offset frame/TC pointer x"
	rx := "ret returns a frame/stack/TC pointer in x0"
	fp := "saved frame link escapes into an FP/SIMD register"
	return []any{
		[]any{
			"a64-neg-link-saved-x29-store-x30",
			true,
			xavA64W6Framed(
				"xfn_lnka01",
				[]any{
					[]any{alSym("ldr-x"), 9, 29, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_lnka01@6: ", un, "9"),
		},
		[]any{
			"a64-neg-link-saved-x29-sp-alias",
			true,
			xavA64W6Framed(
				"xfn_lnka02",
				[]any{
					[]any{alSym("ldr-x"), 9, 31, 32},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_lnka02@6: ", un, "9"),
		},
		[]any{
			"a64-neg-link-below-sp-return",
			true,
			xavA64W6Framed("xfn_lnka03", []any{[]any{alSym("ldur-x"), 0, 31, -16}}),
			alCat("xfn_lnka03@7: ", rx),
		},
		[]any{
			"a64-neg-link-caller-frame-word",
			true,
			xavA64W6Framed(
				"xfn_lnka04",
				[]any{
					[]any{alSym("ldr-x"), 9, 29, 16},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_lnka04@6: ", un, "9"),
		},
		[]any{
			"a64-neg-link-unframed-caller-record",
			true,
			xavA64Dump(
				"xfn_lnka05",
				[]any{
					[]any{alSym("lbl"), "xfn_lnka05"},
					[]any{alSym("ldr-x"), 9, 29, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
					[]any{alSym("ret")},
				},
			),
			alCat("xfn_lnka05@3: ", un, "9"),
		},
		[]any{
			"a64-neg-link-ldp-pair",
			true,
			xavA64W6Framed(
				"xfn_lnka06",
				[]any{
					[]any{alSym("ldp-off"), 9, 10, 29, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_lnka06@6: ", un, "9"),
		},
		[]any{
			"a64-neg-link-fp-load-d",
			true,
			xavA64W6Framed(
				"xfn_lnka07",
				[]any{
					[]any{alSym("ldr-d"), 0, 29, 0},
					[]any{alSym("fmov-xd"), 9, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_lnka07@4: ", fp),
		},
		[]any{
			"a64-neg-link-fp-load-q",
			true,
			xavA64W6Framed(
				"xfn_lnka08",
				[]any{
					[]any{alSym("ldr-q"), 0, 29, 0},
					[]any{alSym("fmov-xd"), 9, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_lnka08@4: ", fp),
		},
		[]any{
			"a64-neg-link-partial-w",
			true,
			xavA64W6Framed(
				"xfn_lnka09",
				[]any{
					[]any{alSym("ldr-w"), 9, 29, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_lnka09@6: ", un, "9"),
		},
		[]any{
			"a64-neg-link-two-hop",
			true,
			xavA64W6Framed(
				"xfn_lnka10",
				[]any{
					[]any{alSym("ldr-x"), 9, 29, 0},
					[]any{alSym("ldr-x"), 10, 9, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 10, 8},
				},
			),
			alCat("xfn_lnka10@7: ", un, "10"),
		},
		[]any{
			"a64-neg-link-copy",
			true,
			xavA64W6Framed(
				"xfn_lnka11",
				[]any{
					[]any{alSym("ldr-x"), 9, 29, 0},
					[]any{alSym("mov-rr"), 10, 9},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 10, 8},
				},
			),
			alCat("xfn_lnka11@7: ", un, "10"),
		},
		[]any{
			"a64-neg-link-add",
			true,
			xavA64W6Framed(
				"xfn_lnka12",
				[]any{
					[]any{alSym("ldr-x"), 9, 29, 0},
					[]any{alSym("add-i"), 10, 9, 8},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 10, 0},
				},
			),
			alCat("xfn_lnka12@7: ", un, "10"),
		},
		[]any{
			"a64-neg-link-escape-store",
			true,
			xavA64W6Framed(
				"xfn_lnka13",
				[]any{[]any{alSym("ldr-x"), 9, 29, 0}, []any{alSym("str-x"), 9, 31, 0}},
			),
			"xfn_lnka13@5: forbidden store escaping TC/frame/stack pointer to memory",
		},
		[]any{
			"a64-neg-link-misaligned",
			true,
			xavA64W6Framed(
				"xfn_lnka14",
				[]any{
					[]any{alSym("ldur-x"), 9, 29, 4},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_lnka14@6: ", un, "9"),
		},
		[]any{
			"a64-neg-link-unframed-sp-caller-word",
			true,
			xavA64Dump(
				"xfn_lnka15",
				[]any{
					[]any{alSym("lbl"), "xfn_lnka15"},
					[]any{alSym("ldr-x"), 9, 31, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
					[]any{alSym("ret")},
				},
			),
			alCat("xfn_lnka15@3: ", un, "9"),
		},
		[]any{
			"a64-neg-link-catch-record-x29",
			true,
			xavA64W6Framed(
				"xfn_lnka16",
				[]any{
					[]any{alSym("ldr-x"), 9, 28, 208},
					[]any{alSym("ldr-x"), 10, 9, 8},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 10, 8},
				},
			),
			alCat("xfn_lnka16@7: ", un, "10"),
		},
		[]any{
			"a64-neg-link-reg-offset-return",
			true,
			xavA64W6Framed(
				"xfn_lnka17",
				[]any{[]any{alSym("movz"), 10, 0, 0}, []any{alSym("ldr-rx"), 0, 29, 10, 0}},
			),
			alCat("xfn_lnka17@8: ", rx),
		},
		[]any{
			"a64-neg-ret-saved-x29",
			true,
			xavA64Dump(
				"xfn_lnka18",
				[]any{
					[]any{alSym("lbl"), "xfn_lnka18"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("ldr-x"), 0, 29, 0},
					[]any{alSym("mov-rr"), 31, 29},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			alCat("xfn_lnka18@6: ", rx),
		},
		[]any{
			"a64-neg-ret-x29",
			true,
			xavA64Dump(
				"xfn_lnka19",
				[]any{[]any{alSym("lbl"), "xfn_lnka19"}, []any{alSym("mov-rr"), 0, 29}, []any{alSym("ret")}},
			),
			alCat("xfn_lnka19@2: ", rx),
		},
		[]any{
			"a64-neg-ret-sp",
			true,
			xavA64Dump(
				"xfn_lnka20",
				[]any{[]any{alSym("lbl"), "xfn_lnka20"}, []any{alSym("mov-rr"), 0, 31}, []any{alSym("ret")}},
			),
			alCat("xfn_lnka20@2: ", rx),
		},
		[]any{
			"a64-neg-ret-tc",
			true,
			xavA64Dump(
				"xfn_lnka21",
				[]any{[]any{alSym("lbl"), "xfn_lnka21"}, []any{alSym("mov-rr"), 0, 28}, []any{alSym("ret")}},
			),
			alCat("xfn_lnka21@2: ", rx),
		},
	}
}

// Frame-link positives (R141): the saved x30 and own stack words still load, a heap word still spills, a saved x29 only
// compared with x29 stays harmless, and the compiled multi-value publication of the caller's frame pointer (a load of
// the saved x29 stored as the multi-value marker [x28 + 224]) still verifies.
// local
func xavA64FrameLinkPosCases() []any {
	return []any{
		[]any{
			"a64-pos-link-saved-x30-compare",
			true,
			xavA64W6Framed(
				"xfn_lnkb01",
				[]any{[]any{alSym("ldr-x"), 9, 29, 8}, []any{alSym("cmp-i"), 9, 0}},
			),
		},
		[]any{
			"a64-pos-link-own-slot-reload",
			true,
			xavA64W6Framed(
				"xfn_lnkb02",
				[]any{
					[]any{alSym("movz"), 9, 7, 0},
					[]any{alSym("str-x"), 9, 31, 0},
					[]any{alSym("ldr-x"), 10, 31, 0},
					[]any{alSym("mov-rr"), 0, 10},
				},
			),
		},
		[]any{
			"a64-pos-link-heap-load-spill",
			true,
			xavA64W6Framed(
				"xfn_lnkb03",
				[]any{[]any{alSym("ldr-x"), 9, 0, 0}, []any{alSym("str-x"), 9, 31, 0}},
			),
		},
		[]any{
			"a64-pos-link-saved-x29-compare",
			true,
			xavA64W6Framed(
				"xfn_lnkb04",
				[]any{[]any{alSym("ldr-x"), 9, 29, 0}, []any{alSym("cmp-r"), 9, 29}},
			),
		},
		[]any{
			"a64-pos-link-mv-marker-caller-fp",
			true,
			xavA64W6Framed(
				"xfn_lnkb05",
				[]any{
					[]any{alSym("movz"), 16, 2, 0},
					[]any{alSym("str-x"), 16, 28, 216},
					[]any{alSym("ldr-x"), 16, 29, 0},
					[]any{alSym("str-x"), 16, 28, 224},
				},
			),
		},
	}
}

// TC-link negatives (R141b): the multi-value marker [x28 + 224] holds the caller's frame pointer (any function may
// publish its saved x29 there), so every reload of it, and of any other private TC word, is an unknown-offset pointer
// or refused: an FP/SIMD load whose span leaves the plain-data TC ranges (single, pair, partial, through x28, a TC
// pointer or a register offset, own x29, the TC base, the unwind record), an acquire or exclusive load through a TC
// pointer, a register-offset load with x28, a TC pointer or an unknown-offset pointer as base or index, and GPR loads of
// the xa-try / sandbox unwind record [344, 400) or of spans crossing a plain range's end.
// local
func xavA64NegTcLinkCases() []any {
	un := "store through unknown-offset frame/TC pointer x"
	rx := "ret returns a frame/stack/TC pointer in x0"
	es := "forbidden store escaping TC/frame/stack pointer to memory"
	fp := "private thread-context word escapes into an FP/SIMD register"
	pub := []any{[]any{alSym("ldr-x"), 16, 29, 0}, []any{alSym("str-x"), 16, 28, 224}}
	return []any{
		[]any{
			"a64-neg-tcl-fp-ldr-d-marker",
			true,
			xavA64W6Framed(
				"xfn_tcla01",
				append(
					pub,
					[]any{
						[]any{alSym("ldr-d"), 0, 28, 224},
						[]any{alSym("fmov-xd"), 9, 0},
						[]any{alSym("movz"), 0, 4096, 0},
						[]any{alSym("str-x"), 0, 9, 8},
					},
				),
			),
			alCat("xfn_tcla01@6: ", fp),
		},
		[]any{
			"a64-neg-tcl-fp-ldr-d-marker-ret",
			true,
			xavA64W6Framed(
				"xfn_tcla02",
				append(pub, []any{[]any{alSym("ldr-d"), 0, 28, 224}, []any{alSym("fmov-xd"), 0, 0}}),
			),
			alCat("xfn_tcla02@6: ", fp),
		},
		[]any{
			"a64-neg-tcl-fp-ldp-d-span",
			true,
			xavA64W6Framed(
				"xfn_tcla03",
				append(
					pub,
					[]any{
						[]any{alSym("ldp-d-off"), 0, 1, 28, 27},
						[]any{alSym("fmov-xd"), 9, 1},
						[]any{alSym("movz"), 0, 4096, 0},
						[]any{alSym("str-x"), 0, 9, 8},
					},
				),
			),
			alCat("xfn_tcla03@6: ", fp),
		},
		[]any{
			"a64-neg-tcl-fp-ldur-q-span",
			true,
			xavA64W6Framed(
				"xfn_tcla04",
				append(
					pub,
					[]any{
						[]any{alSym("ldur-q"), 0, 28, 216},
						[]any{alSym("v-umov-d"), 9, 0, 1},
						[]any{alSym("movz"), 0, 4096, 0},
						[]any{alSym("str-x"), 0, 9, 8},
					},
				),
			),
			alCat("xfn_tcla04@6: ", fp),
		},
		[]any{
			"a64-neg-tcl-fp-ldur-s-halves",
			true,
			xavA64W6Framed(
				"xfn_tcla05",
				append(
					pub,
					[]any{
						[]any{alSym("ldur-s"), 0, 28, 224},
						[]any{alSym("ldur-s"), 1, 28, 228},
						[]any{alSym("fmov-xs"), 9, 0},
						[]any{alSym("fmov-xs"), 10, 1},
						[]any{alSym("orr-r-lsl"), 0, 9, 10, 32},
					},
				),
			),
			alCat("xfn_tcla05@6: ", fp),
		},
		[]any{
			"a64-neg-tcl-fp-tc-alias",
			true,
			xavA64W6Framed(
				"xfn_tcla06",
				[]any{
					[]any{alSym("ldr-x"), 16, 29, 0},
					[]any{alSym("add-i"), 11, 28, 224},
					[]any{alSym("str-x"), 16, 11, 0},
					[]any{alSym("ldr-d"), 0, 11, 0},
					[]any{alSym("fmov-xd"), 9, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			"xfn_tcla06@6: forbidden MV count/marker store through non-x28 TC copy [x28 + 224]",
		},
		[]any{
			"a64-neg-tcl-fp-tc-alias-load",
			true,
			xavA64W6Framed(
				"xfn_tcla06b",
				[]any{
					[]any{alSym("ldr-x"), 16, 29, 0},
					[]any{alSym("str-x"), 16, 28, 224},
					[]any{alSym("add-i"), 11, 28, 224},
					[]any{alSym("ldr-d"), 0, 11, 0},
					[]any{alSym("fmov-xd"), 9, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_tcla06b@7: ", fp),
		},
		[]any{
			"a64-neg-tcl-fp-own-x29",
			true,
			xavA64W6Framed(
				"xfn_tcla07",
				[]any{
					[]any{alSym("str-x"), 29, 28, 224},
					[]any{alSym("ldr-d"), 0, 28, 224},
					[]any{alSym("fmov-xd"), 9, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_tcla07@5: ", fp),
		},
		[]any{
			"a64-neg-tcl-fp-tc-base",
			true,
			xavA64W6Framed(
				"xfn_tcla08",
				[]any{
					[]any{alSym("ldr-d"), 0, 28, 0},
					[]any{alSym("fmov-xd"), 9, 0},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("str-x"), 0, 9, 208},
				},
			),
			alCat("xfn_tcla08@4: ", fp),
		},
		[]any{
			"a64-neg-tcl-fp-ldp-q-span",
			true,
			xavA64W6Framed(
				"xfn_tcla09",
				append(
					pub,
					[]any{
						[]any{alSym("ldp-q-off"), 0, 1, 28, 13},
						[]any{alSym("fmov-xd"), 9, 1},
						[]any{alSym("movz"), 0, 4096, 0},
						[]any{alSym("str-x"), 0, 9, 8},
					},
				),
			),
			alCat("xfn_tcla09@6: ", fp),
		},
		[]any{
			"a64-neg-tcl-fp-unwind-record",
			true,
			xavA64W6Framed(
				"xfn_tcla10",
				[]any{
					[]any{alSym("ldr-d"), 0, 28, 344},
					[]any{alSym("fmov-xd"), 9, 0},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_tcla10@4: ", fp),
		},
		[]any{
			"a64-neg-tcl-ldar-marker",
			true,
			xavA64W6Framed(
				"xfn_tclb01",
				append(
					pub,
					[]any{
						[]any{alSym("add-i"), 10, 28, 224},
						[]any{alSym("ldar-x"), 9, 10},
						[]any{alSym("movz"), 0, 4096, 0},
						[]any{alSym("str-x"), 0, 9, 8},
					},
				),
			),
			alCat("xfn_tclb01@9: ", un, "9"),
		},
		[]any{
			"a64-neg-tcl-ldaxr-marker",
			true,
			xavA64W6Framed(
				"xfn_tclb02",
				append(
					pub,
					[]any{
						[]any{alSym("add-i"), 10, 28, 224},
						[]any{alSym("ldaxr-x"), 9, 10},
						[]any{alSym("movz"), 0, 4096, 0},
						[]any{alSym("str-x"), 0, 9, 8},
					},
				),
			),
			alCat("xfn_tclb02@9: ", un, "9"),
		},
		[]any{
			"a64-neg-tcl-ldar-w-halves",
			true,
			xavA64W6Framed(
				"xfn_tclb03",
				append(
					pub,
					[]any{
						[]any{alSym("add-i"), 10, 28, 224},
						[]any{alSym("ldar-w"), 9, 10},
						[]any{alSym("add-i"), 11, 28, 228},
						[]any{alSym("ldar-w"), 12, 11},
						[]any{alSym("orr-r-lsl"), 9, 9, 12, 32},
						[]any{alSym("movz"), 0, 4096, 0},
						[]any{alSym("str-x"), 0, 9, 8},
					},
				),
			),
			alCat("xfn_tclb03@12: ", un, "9"),
		},
		[]any{
			"a64-neg-tcl-ldar-ret",
			true,
			xavA64W6Framed(
				"xfn_tclb04",
				append(pub, []any{[]any{alSym("add-i"), 10, 28, 224}, []any{alSym("ldar-x"), 0, 10}}),
			),
			alCat("xfn_tclb04@10: ", rx),
		},
		[]any{
			"a64-neg-tcl-ldar-tc-base",
			true,
			xavA64W6Framed(
				"xfn_tclb05",
				[]any{
					[]any{alSym("ldar-x"), 9, 28},
					[]any{alSym("movz"), 0, 0, 0},
					[]any{alSym("str-x"), 0, 9, 208},
				},
			),
			alCat("xfn_tclb05@6: ", un, "9"),
		},
		[]any{
			"a64-neg-tcl-ldr-rx-base-ret",
			true,
			xavA64W6Framed(
				"xfn_tclc01",
				append(pub, []any{[]any{alSym("movz"), 10, 224, 0}, []any{alSym("ldr-rx"), 0, 28, 10, 0}}),
			),
			alCat("xfn_tclc01@10: ", rx),
		},
		[]any{
			"a64-neg-tcl-ldr-rx-index-ret",
			true,
			xavA64W6Framed(
				"xfn_tclc02",
				append(pub, []any{[]any{alSym("movz"), 10, 224, 0}, []any{alSym("ldr-rx"), 0, 10, 28, 0}}),
			),
			alCat("xfn_tclc02@10: ", rx),
		},
		[]any{
			"a64-neg-tcl-ldr-rx-heap-launder",
			true,
			xavA64W6Framed(
				"xfn_tclc03",
				append(
					pub,
					[]any{
						[]any{alSym("movz"), 10, 224, 0},
						[]any{alSym("ldr-rx"), 9, 28, 10, 0},
						[]any{alSym("str-x"), 9, 0, 0},
						[]any{alSym("ldr-x"), 11, 0, 0},
						[]any{alSym("movz"), 0, 4096, 0},
						[]any{alSym("str-x"), 0, 11, 8},
					},
				),
			),
			alCat("xfn_tclc03@8: ", es),
		},
		[]any{
			"a64-neg-tcl-ldr-rd-heap-launder",
			true,
			xavA64W6Framed(
				"xfn_tclc04",
				append(
					pub,
					[]any{
						[]any{alSym("movz"), 10, 224, 0},
						[]any{alSym("ldr-rd"), 0, 28, 10, 0},
						[]any{alSym("fmov-xd"), 9, 0},
						[]any{alSym("str-x"), 9, 0, 0},
						[]any{alSym("ldr-x"), 11, 0, 0},
						[]any{alSym("movz"), 0, 4096, 0},
						[]any{alSym("str-x"), 0, 11, 8},
					},
				),
			),
			alCat("xfn_tclc04@7: ", fp),
		},
		[]any{
			"a64-neg-tcl-ldr-rx-tc-alias-ret",
			true,
			xavA64W6Framed(
				"xfn_tclc05",
				append(
					pub,
					[]any{
						[]any{alSym("add-i"), 11, 28, 200},
						[]any{alSym("movz"), 10, 24, 0},
						[]any{alSym("ldr-rx"), 0, 11, 10, 0},
					},
				),
			),
			alCat("xfn_tclc05@11: ", rx),
		},
		[]any{
			"a64-neg-tcl-ldr-rx-unk-index-ret",
			true,
			xavA64W6Framed(
				"xfn_tclc06",
				append(
					pub,
					[]any{
						[]any{alSym("ldr-x"), 12, 28, 224},
						[]any{alSym("movz"), 10, 0, 0},
						[]any{alSym("ldr-rx"), 0, 10, 12, 0},
					},
				),
			),
			alCat("xfn_tclc06@11: ", rx),
		},
		[]any{
			"a64-neg-tcl-unwind-host-x29",
			true,
			xavA64W6Framed(
				"xfn_tcld01",
				[]any{
					[]any{alSym("ldr-x"), 9, 28, 344},
					[]any{alSym("movz"), 0, 4096, 0},
					[]any{alSym("str-x"), 0, 9, 8},
				},
			),
			alCat("xfn_tcld01@6: ", un, "9"),
		},
		[]any{
			"a64-neg-tcl-unwind-host-sp-ret",
			true,
			xavA64W6Framed("xfn_tcld02", []any{[]any{alSym("ldr-x"), 0, 28, 352}}),
			alCat("xfn_tcld02@7: ", rx),
		},
		[]any{
			"a64-neg-tcl-span-crosses-344",
			true,
			xavA64W6Framed(
				"xfn_tcld03",
				[]any{
					[]any{alSym("add-i"), 11, 28, 320},
					[]any{alSym("ldur-x"), 9, 11, 20},
					[]any{alSym("str-x"), 9, 0, 0},
				},
			),
			alCat("xfn_tcld03@6: ", es),
		},
		[]any{
			"a64-neg-tcl-span-crosses-8704",
			true,
			xavA64W6Framed(
				"xfn_tcld04",
				[]any{
					[]any{alSym("add-i"), 11, 28, 4095},
					[]any{alSym("add-i"), 11, 11, 4095},
					[]any{alSym("add-i"), 11, 11, 510},
					[]any{alSym("ldur-x"), 9, 11, 0},
					[]any{alSym("str-x"), 9, 0, 0},
				},
			),
			alCat("xfn_tcld04@8: ", es),
		},
	}
}

// TC-link positives (R141b): plain-data TC words still load into GPR and FP/SIMD registers (single, pair, partial and
// acquire loads, spans ending exactly at a range's end) and spill to the heap, and a GPR reload of the multi-value
// marker may still be compared.
// local
func xavA64TcLinkPosCases() []any {
	return []any{
		[]any{
			"a64-pos-tcl-fp-plain",
			true,
			xavA64W6Framed(
				"xfn_tclp01",
				[]any{
					[]any{alSym("ldr-d"), 0, 28, 232},
					[]any{alSym("ldr-q"), 1, 28, 512},
					[]any{alSym("ldp-d-off"), 2, 3, 28, 29},
					[]any{alSym("ldur-s"), 4, 28, 216},
					[]any{alSym("ldr-d"), 5, 28, 328},
					[]any{alSym("ldp-q-off"), 6, 7, 28, 33},
				},
			),
		},
		[]any{
			"a64-pos-tcl-acquire-plain",
			true,
			xavA64W6Framed(
				"xfn_tclp02",
				[]any{
					[]any{alSym("add-i"), 10, 28, 232},
					[]any{alSym("ldar-x"), 9, 10},
					[]any{alSym("str-x"), 9, 0, 0},
					[]any{alSym("add-i"), 11, 28, 512},
					[]any{alSym("ldaxr-w"), 12, 11},
					[]any{alSym("str-x"), 12, 0, 8},
				},
			),
		},
		[]any{
			"a64-pos-tcl-gpr-plain",
			true,
			xavA64W6Framed(
				"xfn_tclp03",
				[]any{
					[]any{alSym("ldr-x"), 9, 28, 216},
					[]any{alSym("str-x"), 9, 0, 0},
					[]any{alSym("ldr-x"), 10, 28, 336},
					[]any{alSym("str-x"), 10, 0, 8},
					[]any{alSym("ldr-x"), 11, 28, 320},
					[]any{alSym("str-x"), 11, 0, 16},
					[]any{alSym("add-i12"), 13, 28, 15},
					[]any{alSym("ldr-x"), 12, 13, 4056},
					[]any{alSym("str-x"), 12, 0, 24},
				},
			),
		},
		[]any{
			"a64-pos-tcl-span-edges",
			true,
			xavA64W6Framed(
				"xfn_tclp04",
				[]any{
					[]any{alSym("ldr-x"), 9, 28, 256},
					[]any{alSym("str-x"), 9, 0, 0},
					[]any{alSym("ldr-x"), 10, 28, 8696},
					[]any{alSym("str-x"), 10, 0, 8},
					[]any{alSym("ldr-x"), 11, 28, 496},
					[]any{alSym("str-x"), 11, 0, 16},
					[]any{alSym("ldr-x"), 12, 28, 168},
					[]any{alSym("str-x"), 12, 0, 24},
				},
			),
		},
		[]any{
			"a64-pos-tcl-marker-compare",
			true,
			xavA64W6Framed(
				"xfn_tclp05",
				[]any{[]any{alSym("ldr-x"), 16, 28, 224}, []any{alSym("cmp-r"), 16, 29}},
			),
		},
	}
}

// Negatives (R141c): an `adr-lbl` result holds a symbolic code-address marker, never a byte offset, so adding one
// label address to x28, x29, sp or an exact stack pointer and subtracting another (both markers cancel in the verifier,
// not at run time) yields an unknown-offset pointer; and a catch handler starts with x9 (the popped record), x19..x25
// and every x8..x27 that held a frame, TC or catch pointer before the throw as unknown-offset pointers, and x16 (the
// handler address) static-address tainted.
// local
func xavA64NegR141cCases() []any {
	un := "store through unknown-offset frame/TC pointer x"
	rx := "ret returns a frame/stack/TC pointer in x0"
	es := "forbidden store escaping TC/frame/stack pointer to memory"
	pub := []any{[]any{alSym("ldr-x"), 16, 29, 0}, []any{alSym("str-x"), 16, 28, 224}}
	lb := []any{
		[]any{alSym("lbl"), ".L1"},
		[]any{alSym("nop")},
		[]any{alSym("nop")},
		[]any{alSym("lbl"), ".L2"},
		[]any{alSym("adr-lbl"), 11, ".L1"},
		[]any{alSym("adr-lbl"), 12, ".L2"},
	}
	ld := []any{
		[]any{alSym("str-x"), 9, 0, 0},
		[]any{alSym("ldr-x"), 11, 0, 0},
		[]any{alSym("movz"), 0, 4096, 0},
		[]any{alSym("str-x"), 0, 11, 8},
	}
	return []any{
		[]any{
			"a64-neg-r141c-lbl-tc-marker-ret",
			true,
			xavA64W6Framed(
				"xfn_r141c01",
				append(
					pub,
					append(
						lb,
						[]any{
							[]any{alSym("add-r"), 10, 28, 11},
							[]any{alSym("sub-r"), 10, 10, 12},
							[]any{alSym("ldr-x"), 0, 10, 232},
						},
					),
				),
			),
			alCat("xfn_r141c01@17: ", rx),
		},
		[]any{
			"a64-neg-r141c-lbl-tc-marker-launder",
			true,
			xavA64W6Framed(
				"xfn_r141c02",
				append(
					pub,
					append(
						lb,
						append(
							[]any{
								[]any{alSym("add-r"), 10, 28, 11},
								[]any{alSym("sub-r"), 10, 10, 12},
								[]any{alSym("ldr-x"), 9, 10, 232},
							},
							ld,
						),
					),
				),
			),
			alCat("xfn_r141c02@15: ", es),
		},
		[]any{
			"a64-neg-r141c-lbl-tc-marker-fp",
			true,
			xavA64W6Framed(
				"xfn_r141c03",
				append(
					pub,
					append(
						lb,
						[]any{
							[]any{alSym("add-r"), 10, 28, 11},
							[]any{alSym("sub-r"), 10, 10, 12},
							[]any{alSym("ldr-d"), 0, 10, 232},
							[]any{alSym("fmov-xd"), 0, 0},
						},
					),
				),
			),
			"xfn_r141c03@14: saved frame link escapes into an FP/SIMD register",
		},
		[]any{
			"a64-neg-r141c-lbl-x29-link",
			true,
			xavA64W6Framed(
				"xfn_r141c04",
				append(
					lb,
					append(
						[]any{
							[]any{alSym("add-r"), 10, 29, 12},
							[]any{alSym("sub-r"), 10, 10, 11},
							[]any{alSym("ldur-x"), 9, 10, -8},
						},
						ld,
					),
				),
			),
			alCat("xfn_r141c04@13: ", es),
		},
		[]any{
			"a64-neg-r141c-lbl-unwind-record",
			true,
			xavA64W6Framed(
				"xfn_r141c05",
				append(
					lb,
					append(
						[]any{
							[]any{alSym("add-r"), 10, 28, 12},
							[]any{alSym("sub-r"), 10, 10, 11},
							[]any{alSym("ldr-x"), 9, 10, 336},
						},
						ld,
					),
				),
			),
			alCat("xfn_r141c05@13: ", es),
		},
		[]any{
			"a64-neg-r141c-lbl-fn-entry",
			true,
			xavA64Dump2(
				"xfn_r141c06",
				[]any{
					[]any{alSym("lbl"), "xfn_r141c06"},
					[]any{alSym("stp-pre"), 29, 30, 31, -2},
					[]any{alSym("mov-rr"), 29, 31},
					[]any{alSym("ldr-x"), 16, 29, 0},
					[]any{alSym("str-x"), 16, 28, 224},
					[]any{alSym("adr-lbl"), 11, "xfn_w6sib"},
					[]any{alSym("adr-lbl"), 12, "xfn_r141c06"},
					[]any{alSym("add-r"), 10, 28, 11},
					[]any{alSym("sub-r"), 10, 10, 12},
					[]any{alSym("ldr-x"), 0, 10, 232},
					[]any{alSym("ldp-post"), 29, 30, 31, 2},
					[]any{alSym("ret")},
				},
			),
			alCat("xfn_r141c06@11: ", rx),
		},
		[]any{
			"a64-neg-r141c-lbl-sp-ext",
			true,
			xavA64Dump(
				"xfn_r141c07",
				alCons([]any{alSym("lbl"), "xfn_r141c07"}, alCons([]any{alSym("sub-i"), 31, 31, 16}, append(
					lb,
					[]any{
						[]any{alSym("add-ext"), 10, 31, 12},
						[]any{alSym("sub-ext"), 10, 10, 11},
						[]any{alSym("ldr-x"), 0, 10, 8},
						[]any{alSym("add-i"), 31, 31, 16},
						[]any{alSym("ret")},
					},
				))),
			),
			alCat("xfn_r141c07@12: ", rx),
		},
		[]any{
			"a64-neg-r141c-catch-x19-link",
			true,
			xavA64W6CatchFn(
				"xfn_r141c08",
				[]any{[]any{alSym("ldr-x"), 19, 29, 0}, []any{alSym("b"), "rt_prim_oob"}},
				[]any{[]any{alSym("movz"), 0, 4096, 0}, []any{alSym("str-x"), 0, 19, 8}},
			),
			alCat("xfn_r141c08@38: ", un, "19"),
		},
		[]any{
			"a64-neg-r141c-catch-x20-tc",
			true,
			xavA64W6CatchFn(
				"xfn_r141c09",
				[]any{[]any{alSym("mov-rr"), 20, 28}, []any{alSym("b"), "rt_prim_oob"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 20, 496}},
			),
			alCat("xfn_r141c09@38: ", un, "20"),
		},
		[]any{
			"a64-neg-r141c-catch-x19-ret",
			true,
			xavA64W6CatchFn(
				"xfn_r141c10",
				[]any{
					[]any{alSym("ldr-x"), 19, 29, 0},
					[]any{alSym("bl"), "rt_b_car"},
					[]any{alSym("ldur-x"), 19, 29, -16},
				},
				[]any{[]any{alSym("mov-rr"), 0, 19}},
			),
			alCat("xfn_r141c10@50: ", rx),
		},
		[]any{
			"a64-neg-r141c-catch-x9-record",
			true,
			xavA64R141cX9Catch(
				"xfn_r141c11",
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 9, 24}},
			),
			alCat("xfn_r141c11@38: ", un, "9"),
		},
		[]any{
			"a64-neg-r141c-catch-x22-thrower",
			true,
			xavA64W6CatchFn(
				"xfn_r141c16",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 22, 0}},
			),
			alCat("xfn_r141c16@37: ", un, "22"),
		},
		[]any{
			"a64-neg-r141c-catch-x10-scratch",
			true,
			xavA64W6CatchFn(
				"xfn_r141c12",
				[]any{[]any{alSym("ldr-x"), 10, 29, 0}, []any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 4096, 0}, []any{alSym("str-x"), 0, 10, 8}},
			),
			alCat("xfn_r141c12@38: ", un, "10"),
		},
		[]any{
			"a64-neg-r141c-catch-x11-trap",
			true,
			xavA64W6CatchFn(
				"xfn_r141c13",
				[]any{[]any{alSym("add-i"), 11, 29, 0}, []any{alSym("cbz"), 4, "rt_prim_oob"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 11, 8}},
			),
			alCat("xfn_r141c13@38: ", un, "11"),
		},
		[]any{
			"a64-neg-r141c-catch-x21-stack",
			true,
			xavA64W6CatchFn(
				"xfn_r141c14",
				[]any{
					[]any{alSym("add-i"), 21, 31, 0},
					[]any{alSym("bl"), "rt_b_car"},
					[]any{alSym("ldur-x"), 21, 29, -32},
				},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 21, 0}},
			),
			alCat("xfn_r141c14@39: ", un, "21"),
		},
		[]any{
			"a64-neg-r141c-catch-x16-label",
			true,
			xavA64W6CatchFn(
				"xfn_r141c15",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{[]any{alSym("movz"), 0, 0, 0}, []any{alSym("str-x"), 0, 16, 0}},
			),
			"xfn_r141c15@37: forbidden store through static code/data label address x16",
		},
	}
}

// Build `xav-a64-w6-catch-fn` around the protected call `bl rt_b_car` with an x9 write ahead of the prologue, so a
// handler that reads x9 does not make the function an entry reader of a closure environment.
// local
func xavA64R141cX9Catch(fname string, hnd []any) []any {
	is := nth(4, alHead(nth(4, xavA64W6CatchFn(fname, []any{[]any{alSym("bl"), "rt_b_car"}}, hnd))))
	return xavA64Dump(fname, alCons(alHead(is), alCons([]any{alSym("movz"), 9, 0, 0}, alTail(is))))
}

// Positives (R141c): non-negative constants still give exact TC and frame offsets, and a handler may use the delivered
// x0 and rewrite x9 and the callee-saved registers while pre-throw pointers it never reads stay unused.
// local
func xavA64R141cPosCases() []any {
	return []any{
		[]any{
			"a64-pos-r141c-const-offsets",
			true,
			xavA64W6Framed(
				"xfn_r141cp1",
				[]any{
					[]any{alSym("movz"), 11, 232, 0},
					[]any{alSym("add-r"), 10, 28, 11},
					[]any{alSym("ldr-x"), 0, 10, 0},
					[]any{alSym("movz"), 11, 16, 0},
					[]any{alSym("add-r"), 10, 31, 11},
					[]any{alSym("str-x"), 0, 10, 0},
					[]any{alSym("movz"), 11, 8, 0},
					[]any{alSym("sub-r"), 10, 29, 11},
					[]any{alSym("str-x"), 0, 10, 0},
				},
			),
		},
		[]any{
			"a64-pos-r141c-catch-handler",
			true,
			xavA64R141cX9Catch(
				"xfn_r141cp2",
				[]any{
					[]any{alSym("mov-rr"), 3, 0},
					[]any{alSym("movz"), 9, 1, 0},
					[]any{alSym("movz"), 19, 0, 0},
					[]any{alSym("orr-r"), 0, 19, 9},
					[]any{alSym("str-x"), 3, 31, 0},
				},
			),
		},
		[]any{
			"a64-pos-r141c-catch-unused-ptrs",
			true,
			xavA64W6CatchFn(
				"xfn_r141cp3",
				[]any{
					[]any{alSym("ldr-x"), 1, 29, 0},
					[]any{alSym("add-i"), 11, 29, 0},
					[]any{alSym("mov-rr"), 12, 28},
					[]any{alSym("bl"), "rt_b_car"},
				},
				[]any{[]any{alSym("mov-rr"), 3, 0}},
			),
		},
		[]any{
			"a64-pos-r141c-catch-mv-receive",
			true,
			xavA64W6CatchFn(
				"xfn_r141cp4",
				[]any{[]any{alSym("bl"), "rt_b_car"}},
				[]any{
					[]any{alSym("ldp-off"), 17, 16, 28, 27},
					[]any{alSym("cmp-r"), 16, 29},
					[]any{alSym("movz"), 16, 7, 0},
					[]any{alSym("ccmp-i"), 17, 1, 4, "eq"},
					[]any{alSym("csel"), 1, 1, 16, "gt"},
					[]any{alSym("ccmp-i"), 17, 2, 4, "gt"},
					[]any{alSym("csel"), 2, 2, 16, "gt"},
					[]any{alSym("str-x"), 31, 28, 224},
					[]any{alSym("stp-off"), 1, 2, 0, 0},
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
		alTruthy(xavFileExistsP("lib/json_scan.aln")) &&
		alTruthy(xavFileExistsP("lib/json.aln")) &&
		alTruthy(xavFileExistsP("lib/str.aln")) &&
		alTruthy(xavFileExistsP("lib/os_sys.aln")) &&
		alTruthy(xavFileExistsP("lib/os_vfs.aln")))) {
		return nil, 0, 0, nil, "missing real AArch64 self-test source file"
	} else {
		osSrc := bytesConcat(
			[]any{
				readFile("lib/json_scan.aln"),
				"\n",
				readFile("lib/json.aln"),
				"\n",
				readFile("lib/str.aln"),
				"\n",
				readFile("lib/os_sys.aln"),
				"\n",
				readFile("lib/os_vfs.aln"),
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

// AArch64 negative cases refusing the x86-64-only raw-pointer vector scratch helpers (direct `bl` and `adr-lbl`).
// local
func xavA64NegVscrCases() []any {
	return []any{
		[]any{
			"a64-neg-vscr-fma-v2f64",
			true,
			xavA64W6Framed(
				"xfn_a64vscr1",
				[]any{
					[]any{alSym("add-i"), 0, 29, 0},
					[]any{alSym("bl"), "rt_fma_soft_v2f64"},
					[]any{alSym("movz"), 0, 7, 0},
				},
			),
			"x86-64-only scratch helper on AArch64: rt_fma_soft_v2f64",
		},
		[]any{
			"a64-neg-vscr-fma-v4f32",
			true,
			xavA64W6Framed(
				"xfn_a64vscr2",
				[]any{
					[]any{alSym("add-i"), 0, 29, 0},
					[]any{alSym("bl"), "rt_fma_soft_v4f32"},
					[]any{alSym("movz"), 0, 7, 0},
				},
			),
			"x86-64-only scratch helper on AArch64: rt_fma_soft_v4f32",
		},
		[]any{
			"a64-neg-vscr-f16-narrow",
			true,
			xavA64W6Framed(
				"xfn_a64vscr3",
				[]any{
					[]any{alSym("mov-rr"), 0, 28},
					[]any{alSym("bl"), "rt_f16_narrow_v"},
					[]any{alSym("movz"), 0, 7, 0},
				},
			),
			"x86-64-only scratch helper on AArch64: rt_f16_narrow_v",
		},
		[]any{
			"a64-neg-vscr-f16-widen",
			true,
			xavA64W6Framed(
				"xfn_a64vscr4",
				[]any{
					[]any{alSym("add-i"), 0, 29, 0},
					[]any{alSym("movz"), 1, 999, 0},
					[]any{alSym("bl"), "rt_f16_widen_v"},
					[]any{alSym("movz"), 0, 7, 0},
				},
			),
			"x86-64-only scratch helper on AArch64: rt_f16_widen_v",
		},
		[]any{
			"a64-neg-vscr-adr-lbl",
			true,
			xavA64W6Framed(
				"xfn_a64vscr5",
				[]any{[]any{alSym("adr-lbl"), 10, "rt_fma_soft_v2f64"}, []any{alSym("movz"), 0, 7, 0}},
			),
			"forbidden adr-lbl of runtime data or internal label: rt_fma_soft_v2f64",
		},
	}
}

// Synthetic AArch64 CT-verifier SIMD taint cases: secret in vn (pos 3) or vm (pos 4) must taint public vd (pos 2)
// through v-smin/v-smax/v-sub/v-and and trip the cbz sink, and v-fsub must reject a secret operand as an FP sink.
// local
func xavA64CtSimdCases() []any {
	return []any{
		[]any{
			"a64-ct-v-smin-vn",
			"xfn_ct_smin1",
			"secret",
			[]any{
				[]any{alSym("lbl"), "xfn_ct_smin1"},
				[]any{alSym("fmov-dx"), 1, 0},
				[]any{alSym("v-movi0"), 2},
				[]any{alSym("v-movi0"), 3},
				[]any{alSym("v-smin"), alSym("s4"), 3, 1, 2},
				[]any{alSym("fmov-xd"), 2, 3},
				[]any{alSym("cbz"), 2, "L1"},
				[]any{alSym("lbl"), "L1"},
				[]any{alSym("ret")},
			},
		},
		[]any{
			"a64-ct-v-smin-vm",
			"xfn_ct_smin2",
			"secret",
			[]any{
				[]any{alSym("lbl"), "xfn_ct_smin2"},
				[]any{alSym("fmov-dx"), 1, 0},
				[]any{alSym("v-movi0"), 2},
				[]any{alSym("v-movi0"), 3},
				[]any{alSym("v-smin"), alSym("s4"), 3, 2, 1},
				[]any{alSym("fmov-xd"), 2, 3},
				[]any{alSym("cbz"), 2, "L1"},
				[]any{alSym("lbl"), "L1"},
				[]any{alSym("ret")},
			},
		},
		[]any{
			"a64-ct-v-smax-vn",
			"xfn_ct_smax1",
			"secret",
			[]any{
				[]any{alSym("lbl"), "xfn_ct_smax1"},
				[]any{alSym("fmov-dx"), 1, 0},
				[]any{alSym("v-movi0"), 2},
				[]any{alSym("v-movi0"), 3},
				[]any{alSym("v-smax"), alSym("s4"), 3, 1, 2},
				[]any{alSym("fmov-xd"), 2, 3},
				[]any{alSym("cbz"), 2, "L1"},
				[]any{alSym("lbl"), "L1"},
				[]any{alSym("ret")},
			},
		},
		[]any{
			"a64-ct-v-smax-vm",
			"xfn_ct_smax2",
			"secret",
			[]any{
				[]any{alSym("lbl"), "xfn_ct_smax2"},
				[]any{alSym("fmov-dx"), 1, 0},
				[]any{alSym("v-movi0"), 2},
				[]any{alSym("v-movi0"), 3},
				[]any{alSym("v-smax"), alSym("s4"), 3, 2, 1},
				[]any{alSym("fmov-xd"), 2, 3},
				[]any{alSym("cbz"), 2, "L1"},
				[]any{alSym("lbl"), "L1"},
				[]any{alSym("ret")},
			},
		},
		[]any{
			"a64-ct-v-sub-vn",
			"xfn_ct_sub1",
			"secret",
			[]any{
				[]any{alSym("lbl"), "xfn_ct_sub1"},
				[]any{alSym("fmov-dx"), 1, 0},
				[]any{alSym("v-movi0"), 2},
				[]any{alSym("v-movi0"), 3},
				[]any{alSym("v-sub"), alSym("s4"), 3, 1, 2},
				[]any{alSym("fmov-xd"), 2, 3},
				[]any{alSym("cbz"), 2, "L1"},
				[]any{alSym("lbl"), "L1"},
				[]any{alSym("ret")},
			},
		},
		[]any{
			"a64-ct-v-sub-vm",
			"xfn_ct_sub2",
			"secret",
			[]any{
				[]any{alSym("lbl"), "xfn_ct_sub2"},
				[]any{alSym("fmov-dx"), 1, 0},
				[]any{alSym("v-movi0"), 2},
				[]any{alSym("v-movi0"), 3},
				[]any{alSym("v-sub"), alSym("s4"), 3, 2, 1},
				[]any{alSym("fmov-xd"), 2, 3},
				[]any{alSym("cbz"), 2, "L1"},
				[]any{alSym("lbl"), "L1"},
				[]any{alSym("ret")},
			},
		},
		[]any{
			"a64-ct-v-and-vn",
			"xfn_ct_and1",
			"secret",
			[]any{
				[]any{alSym("lbl"), "xfn_ct_and1"},
				[]any{alSym("fmov-dx"), 1, 0},
				[]any{alSym("v-movi0"), 2},
				[]any{alSym("v-movi0"), 3},
				[]any{alSym("v-and"), alSym("b16"), 3, 1, 2},
				[]any{alSym("fmov-xd"), 2, 3},
				[]any{alSym("cbz"), 2, "L1"},
				[]any{alSym("lbl"), "L1"},
				[]any{alSym("ret")},
			},
		},
		[]any{
			"a64-ct-v-and-vm",
			"xfn_ct_and2",
			"secret",
			[]any{
				[]any{alSym("lbl"), "xfn_ct_and2"},
				[]any{alSym("fmov-dx"), 1, 0},
				[]any{alSym("v-movi0"), 2},
				[]any{alSym("v-movi0"), 3},
				[]any{alSym("v-and"), alSym("b16"), 3, 2, 1},
				[]any{alSym("fmov-xd"), 2, 3},
				[]any{alSym("cbz"), 2, "L1"},
				[]any{alSym("lbl"), "L1"},
				[]any{alSym("ret")},
			},
		},
		[]any{
			"a64-ct-v-fsub-fp-sink",
			"xfn_ct_fsub1",
			"floating-point MIR opcode v-fsub",
			[]any{
				[]any{alSym("lbl"), "xfn_ct_fsub1"},
				[]any{alSym("fmov-dx"), 1, 0},
				[]any{alSym("v-movi0"), 2},
				[]any{alSym("v-movi0"), 3},
				[]any{alSym("v-fsub"), alSym("s4"), 3, 1, 2},
				[]any{alSym("ret")},
			},
		},
	}
}

// Run every AArch64 CT SIMD taint case via `xcb-check-mir`, asserting each rejects with its expected violation substring.
// local
func xavA64RunCtSimdLoop(cases []any, rtA []any, cnt int64) (bool, int64, *string) {
	if (cases == nil) {
		return true, cnt, nil
	} else {
		c := alHead(cases)
		nm := nth(0, c)
		lbl := nth(1, c)
		want := nth(2, c)
		insts := nth(3, c)
		mir := []any{[]any{lbl, 0, 0, true, insts}}
		ok, msg, viols := xcbCheckMir(nil, mir, lbl, []any{0}, map[any]any{}, nil, rtA, "a64")
		joined := bytesConcat(
			xavListFold(
				func(acc []any, v any) []any {
					return alCons(alStr(v), alCons(" ", acc))
				},
				nil,
				viols,
			),
		)
		if alTruthy(ok) {
			return nil, cnt, alCat("A64 CT SIMD negative unexpectedly passed: ", nm)
		} else if (!(alTruthy(xavStrContainsP(joined, want)))) {
			return nil, cnt, alCat("A64 CT SIMD wrong reason: ", nm, " (want \"", want, "\", got \"", joined, "\" / ", msg, ")")
		} else {
			return xavA64RunCtSimdLoop(alTail(cases), rtA, alWrap((cnt + 1)))
		}
	}
}

// Positive A64-W2 D4a fixtures: fixed-op TTBR0_EL1, TLBI ASIDE1IS/VAE1IS, DAIFSet/Clr #2, SGI, CNTVCT in non-strict mode.
// local
func xavA64W2D4aPosCases() []any {
	return []any{
		[]any{
			"a64-pos-d4a-ttbr0",
			nil,
			xavA64Dump(
				"xfn_a64w2p1",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2p1"},
					[]any{alSym("mrs-sysreg"), 1, 16640},
					[]any{alSym("msr-sysreg"), 0, 16640},
					[]any{alSym("isb")},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-d4a-tlbi-asid",
			nil,
			xavA64Dump(
				"xfn_a64w2p2",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2p2"},
					[]any{alSym("dsb-ishst")},
					[]any{alSym("tlbi-aside1is"), 0},
					[]any{alSym("dsb-ish")},
					[]any{alSym("isb")},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-d4a-tlbi-va",
			nil,
			xavA64Dump(
				"xfn_a64w2p3",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2p3"},
					[]any{alSym("dsb-ishst")},
					[]any{alSym("tlbi-vae1is"), 0},
					[]any{alSym("dsb-ish")},
					[]any{alSym("isb")},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-d4a-daif-irq",
			nil,
			xavA64Dump(
				"xfn_a64w2p4",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2p4"},
					[]any{alSym("msr-daifset"), 2},
					[]any{alSym("msr-daifclr"), 2},
					[]any{alSym("ret")},
				},
			),
		},
		[]any{
			"a64-pos-d4a-sgi-cntvct",
			nil,
			xavA64Dump(
				"xfn_a64w2p5",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2p5"},
					[]any{alSym("mrs-sysreg"), 0, 24322},
					[]any{alSym("dsb-ishst")},
					[]any{alSym("msr-sysreg"), 1, 18013},
					[]any{alSym("isb")},
					[]any{alSym("ret")},
				},
			),
		},
	}
}

// Negative A64-W2 D4a fixtures: operand/allowlist checks in non-strict mode and strict rejection (reachable + dead).
// local
func xavA64W2D4aNegCases() []any {
	sp := "forbidden privileged/system instruction under --strict-unpriv: "
	return []any{
		[]any{
			"a64-neg-d4a-strict-tlbi-asid",
			true,
			xavA64Dump(
				"xfn_a64w2n1",
				[]any{[]any{alSym("lbl"), "xfn_a64w2n1"}, []any{alSym("tlbi-aside1is"), 0}, []any{alSym("ret")}},
			),
			alCat("xfn_a64w2n1@1: ", sp, "tlbi-aside1is"),
		},
		[]any{
			"a64-neg-d4a-strict-tlbi-va",
			true,
			xavA64Dump(
				"xfn_a64w2n2",
				[]any{[]any{alSym("lbl"), "xfn_a64w2n2"}, []any{alSym("tlbi-vae1is"), 0}, []any{alSym("ret")}},
			),
			alCat("xfn_a64w2n2@1: ", sp, "tlbi-vae1is"),
		},
		[]any{
			"a64-neg-d4a-strict-daifset",
			true,
			xavA64Dump(
				"xfn_a64w2n3",
				[]any{[]any{alSym("lbl"), "xfn_a64w2n3"}, []any{alSym("msr-daifset"), 2}, []any{alSym("ret")}},
			),
			alCat("xfn_a64w2n3@1: ", sp, "msr-daifset"),
		},
		[]any{
			"a64-neg-d4a-strict-daifclr",
			true,
			xavA64Dump(
				"xfn_a64w2n4",
				[]any{[]any{alSym("lbl"), "xfn_a64w2n4"}, []any{alSym("msr-daifclr"), 2}, []any{alSym("ret")}},
			),
			alCat("xfn_a64w2n4@1: ", sp, "msr-daifclr"),
		},
		[]any{
			"a64-neg-d4a-strict-dead-tlbi",
			true,
			xavA64Dump(
				"xfn_a64w2n5",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2n5"},
					[]any{alSym("movz"), 0, 1, 0},
					[]any{alSym("ret")},
					[]any{alSym("tlbi-aside1is"), 0},
				},
			),
			alCat("xfn_a64w2n5@3: ", sp, "tlbi-aside1is"),
		},
		[]any{
			"a64-neg-d4a-strict-dead-daif",
			true,
			xavA64Dump(
				"xfn_a64w2n6",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2n6"},
					[]any{alSym("movz"), 0, 1, 0},
					[]any{alSym("ret")},
					[]any{alSym("msr-daifclr"), 2},
				},
			),
			alCat("xfn_a64w2n6@3: ", sp, "msr-daifclr"),
		},
		[]any{
			"a64-neg-d4a-strict-ttbr0",
			true,
			xavA64Dump(
				"xfn_a64w2n7",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2n7"},
					[]any{alSym("msr-sysreg"), 0, 16640},
					[]any{alSym("ret")},
				},
			),
			alCat("xfn_a64w2n7@1: ", sp, "msr-sysreg"),
		},
		[]any{
			"a64-neg-d4a-tlbi-asid-x28",
			nil,
			xavA64Dump(
				"xfn_a64w2n8",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2n8"},
					[]any{alSym("tlbi-aside1is"), 28},
					[]any{alSym("ret")},
				},
			),
			"forbidden tlbi-aside1is from x28",
		},
		[]any{
			"a64-neg-d4a-tlbi-asid-badreg",
			nil,
			xavA64Dump(
				"xfn_a64w2n9",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2n9"},
					[]any{alSym("tlbi-aside1is"), 31},
					[]any{alSym("ret")},
				},
			),
			"invalid tlbi-aside1is register operand",
		},
		[]any{
			"a64-neg-d4a-tlbi-va-x28",
			nil,
			xavA64Dump(
				"xfn_a64w2n10",
				[]any{[]any{alSym("lbl"), "xfn_a64w2n10"}, []any{alSym("tlbi-vae1is"), 28}, []any{alSym("ret")}},
			),
			"forbidden tlbi-vae1is from x28",
		},
		[]any{
			"a64-neg-d4a-daifset-imm15",
			nil,
			xavA64Dump(
				"xfn_a64w2n11",
				[]any{[]any{alSym("lbl"), "xfn_a64w2n11"}, []any{alSym("msr-daifset"), 15}, []any{alSym("ret")}},
			),
			"disallowed msr-daifset immediate (only #2 IRQ mask allowed): 15",
		},
		[]any{
			"a64-neg-d4a-daifclr-imm0",
			nil,
			xavA64Dump(
				"xfn_a64w2n12",
				[]any{[]any{alSym("lbl"), "xfn_a64w2n12"}, []any{alSym("msr-daifclr"), 0}, []any{alSym("ret")}},
			),
			"disallowed msr-daifclr immediate (only #2 IRQ mask allowed): 0",
		},
		[]any{
			"a64-neg-d4a-daifset-oob",
			nil,
			xavA64Dump(
				"xfn_a64w2n13",
				[]any{[]any{alSym("lbl"), "xfn_a64w2n13"}, []any{alSym("msr-daifset"), 16}, []any{alSym("ret")}},
			),
			"invalid msr-daifset immediate",
		},
		[]any{
			"a64-neg-d4a-ttbr0-x28",
			nil,
			xavA64Dump(
				"xfn_a64w2n14",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2n14"},
					[]any{alSym("msr-sysreg"), 28, 16640},
					[]any{alSym("ret")},
				},
			),
			"forbidden msr-sysreg from x28",
		},
		[]any{
			"a64-neg-d4a-tlbi-asid-tc-derived",
			nil,
			xavA64Dump(
				"xfn_a64w2n15",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2n15"},
					[]any{alSym("mov-rr"), 0, 28},
					[]any{alSym("tlbi-aside1is"), 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden tlbi-aside1is from TC/unknown pointer x0",
		},
		[]any{
			"a64-neg-d4a-tlbi-va-tc-derived",
			nil,
			xavA64Dump(
				"xfn_a64w2n16",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2n16"},
					[]any{alSym("add-i"), 0, 28, 16},
					[]any{alSym("tlbi-vae1is"), 0},
					[]any{alSym("ret")},
				},
			),
			"forbidden tlbi-vae1is from TC/unknown pointer x0",
		},
		[]any{
			"a64-neg-d4a-ttbr0-tc-derived",
			nil,
			xavA64Dump(
				"xfn_a64w2n17",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2n17"},
					[]any{alSym("mov-rr"), 0, 28},
					[]any{alSym("msr-sysreg"), 0, 16640},
					[]any{alSym("ret")},
				},
			),
			"forbidden msr-sysreg from TC/unknown pointer x0",
		},
		[]any{
			"a64-neg-d4a-ttbr0-unk-derived",
			nil,
			xavA64Dump(
				"xfn_a64w2n18",
				[]any{
					[]any{alSym("lbl"), "xfn_a64w2n18"},
					[]any{alSym("add-r"), 0, 28, 1},
					[]any{alSym("msr-sysreg"), 0, 16640},
					[]any{alSym("ret")},
				},
			),
			"forbidden msr-sysreg from TC/unknown pointer x0",
		},
	}
}

// Positive R181b fixtures: valid 32-bit unsigned division `udiv32` accepted under both Tier A and `--strict-unpriv`.
// local
func xavA64R181bPosCases() []any {
	return []any{
		[]any{
			"a64-pos-r181b-udiv32",
			true,
			xavA64Dump(
				"xfn_r181bp1",
				[]any{
					[]any{alSym("lbl"), "xfn_r181bp1"},
					[]any{alSym("movz"), 1, 7, 0},
					[]any{alSym("udiv32"), 0, 0, 1},
					[]any{alSym("ret")},
				},
			),
		},
	}
}

// Negative R181b fixtures: unreachable dead-block D4a privileged ops rejected under `--strict-unpriv` (single and
// multi-function dumps) and `udiv32` operand, reserved-reg, pointer-taint, static-label-taint, and closure-eligibility checks.
// local
func xavA64NegR181bCases() []any {
	sp := "forbidden privileged/system instruction under --strict-unpriv: "
	return []any{
		[]any{
			"a64-neg-r181b-dead-hvc",
			true,
			xavA64Dump(
				"xfn_r181b01",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b01"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("hvc"), 0},
				},
			),
			alCat("xfn_r181b01@3: ", sp, "hvc"),
		},
		[]any{
			"a64-neg-r181b-dead-smc",
			true,
			xavA64Dump(
				"xfn_r181b02",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b02"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("smc"), 0},
				},
			),
			alCat("xfn_r181b02@3: ", sp, "smc"),
		},
		[]any{
			"a64-neg-r181b-dead-wfi",
			true,
			xavA64Dump(
				"xfn_r181b03",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b03"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("wfi")},
				},
			),
			alCat("xfn_r181b03@3: ", sp, "wfi"),
		},
		[]any{
			"a64-neg-r181b-dead-mrs",
			true,
			xavA64Dump(
				"xfn_r181b04",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b04"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("mrs-sysreg"), 0, 24322},
				},
			),
			alCat("xfn_r181b04@3: ", sp, "mrs-sysreg"),
		},
		[]any{
			"a64-neg-r181b-dead-msr",
			true,
			xavA64Dump(
				"xfn_r181b05",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b05"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("msr-sysreg"), 0, 24345},
				},
			),
			alCat("xfn_r181b05@3: ", sp, "msr-sysreg"),
		},
		[]any{
			"a64-neg-r181b-dead-dc-cvac",
			true,
			xavA64Dump(
				"xfn_r181b06",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b06"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("dc-cvac"), 0},
				},
			),
			alCat("xfn_r181b06@3: ", sp, "dc-cvac"),
		},
		[]any{
			"a64-neg-r181b-dead-dc-civac",
			true,
			xavA64Dump(
				"xfn_r181b07",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b07"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("dc-civac"), 0},
				},
			),
			alCat("xfn_r181b07@3: ", sp, "dc-civac"),
		},
		[]any{
			"a64-neg-r181b-dead-dc-ivac",
			true,
			xavA64Dump(
				"xfn_r181b08",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b08"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("dc-ivac"), 0},
				},
			),
			alCat("xfn_r181b08@3: ", sp, "dc-ivac"),
		},
		[]any{
			"a64-neg-r181b-dead-ic-ivau",
			true,
			xavA64Dump(
				"xfn_r181b09",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b09"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("ic-ivau"), 0},
				},
			),
			alCat("xfn_r181b09@3: ", sp, "ic-ivau"),
		},
		[]any{
			"a64-neg-r181b-dead-multifn-hvc",
			true,
			[]any{
				alSym("xa-air-a64-mir-dump"),
				"a64-test",
				nil,
				nil,
				[]any{
					[]any{
						"xfn_r181b10a",
						0,
						32,
						true,
						[]any{[]any{alSym("lbl"), "xfn_r181b10a"}, []any{alSym("movz"), 0, 7, 0}, []any{alSym("ret")}},
					},
					[]any{
						"xfn_r181b10b",
						0,
						32,
						true,
						[]any{
							[]any{alSym("lbl"), "xfn_r181b10b"},
							[]any{alSym("movz"), 0, 7, 0},
							[]any{alSym("ret")},
							[]any{alSym("hvc"), 0},
							[]any{alSym("smc"), 0},
							[]any{alSym("wfi")},
						},
					},
				},
			},
			alCat("xfn_r181b10b@3: ", sp, "hvc"),
		},
		[]any{
			"a64-neg-r181b-udiv32-ptr-taint",
			true,
			xavA64Dump(
				"xfn_r181b11",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b11"},
					[]any{alSym("movz"), 1, 2, 0},
					[]any{alSym("udiv32"), 0, 28, 1},
					[]any{alSym("ret")},
				},
			),
			"xfn_r181b11@3: ret returns a frame/stack/TC pointer in x0",
		},
		[]any{
			"a64-neg-r181b-udiv32-rm-ptr-taint",
			true,
			xavA64Dump(
				"xfn_r181b16",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b16"},
					[]any{alSym("movz"), 1, 2, 0},
					[]any{alSym("udiv32"), 0, 1, 28},
					[]any{alSym("ret")},
				},
			),
			"xfn_r181b16@3: ret returns a frame/stack/TC pointer in x0",
		},
		[]any{
			"a64-neg-r181b-udiv32-sa-taint",
			true,
			xavA64Dump(
				"xfn_r181b12",
				[]any{
					[]any{alSym("lbl"), "xfn_r181b12"},
					[]any{alSym("adr-lbl"), 2, "xglb_u32"},
					[]any{alSym("movz"), 1, 2, 0},
					[]any{alSym("udiv32"), 2, 2, 1},
					[]any{alSym("str-x"), 0, 2, 0},
					[]any{alSym("ret")},
				},
			),
			"xfn_r181b12@4: forbidden store through static code/data label address x2",
		},
		[]any{
			"a64-neg-r181b-udiv32-forged-clo",
			true,
			xavA64W6CloCall(
				"xfn_r181b13",
				[]any{[]any{alSym("movz"), 1, 2, 0}, []any{alSym("udiv32"), 0, 0, 1}},
			),
			"unvalidated indirect call blr x16",
		},
		[]any{
			"a64-neg-r181b-udiv32-bad-reg",
			true,
			xavA64Dump(
				"xfn_r181b14",
				[]any{[]any{alSym("lbl"), "xfn_r181b14"}, []any{alSym("udiv32"), 0, 32, 1}, []any{alSym("ret")}},
			),
			"xfn_r181b14@1: invalid 3-reg operand",
		},
		[]any{
			"a64-neg-r181b-udiv32-x18",
			true,
			xavA64Dump(
				"xfn_r181b15",
				[]any{[]any{alSym("lbl"), "xfn_r181b15"}, []any{alSym("udiv32"), 18, 0, 1}, []any{alSym("ret")}},
			),
			"xfn_r181b15@1: forbidden write to platform register x18",
		},
	}
}

// Run the complete AArch64 MIR verifier self-test suite (positives + negatives + CT SIMD taint + real compiled dumps).
// Returns a result vector `#(ok-p n-neg n-pos logs err-or-summary)` for the parallel self-test pool.
// !caps: (!fs !exec !try)
func xavRunA64Selftest(comp string, td string, rtA []any, verbose any) []any {
	rtB := xavMakeRtTablesOpts(true)
	negs := xavA64AcrNeg(
		xavPolAcrInternal(),
		append(
			xavA64NegPrivCases(),
			append(
				xavA64NegFrameCases(),
				append(
					xavA64NegPolicyCases(),
					append(
						xavA64NegHardeningCases(),
						append(
							xavA64NegRound2Cases(),
							append(
								xavA64NegB4CasesA(),
								append(
									xavA64NegB4CasesB(),
									append(
										xavA64NegW6A7CasesA(),
										append(
											xavA64NegW6A7CasesB(),
											append(
												xavA64NegW6A6Cases(),
												append(
													xavA64NegW6BCases(),
													append(
														xavA64NegW6CatchCases(),
														append(
															xavA64NegW6ReviewCases(),
															append(
																xavA64NegVecCases(),
																append(
																	xavA64NegW7FuelCases(),
																	append(
																		xavA64NegW7EnvCases(),
																		append(
																			xavA64NegW8Cases(),
																			append(
																				xavA64NegW8r2Cases(),
																				append(
																					xavA64NegW87Cases(),
																					append(
																						xavA64NegR85bCases(),
																						append(
																							xavA64NegW93EntryCases(),
																							append(
																								xavA64NegW93AllocCases(),
																								append(
																									xavA64IsrX9NegCases(),
																									append(
																										xavA64NegFrameLinkCases(),
																										append(
																											xavA64NegTcLinkCases(),
																											append(
																												xavA64NegR141cCases(),
																												append(
																													xavA64NegVscrCases(),
																													append(
																														xavA64NegR159Cases(),
																														append(
																															xavA64NegR159CasesB(),
																															append(
																																xavA64NegR159bCases(),
																																append(
																																	xavA64NegR159bCasesB(),
																																	append(
																																		xavA64NegR159cCases(),
																																		append(
																																			xavA64NegR159cCasesB(),
																																			append(
																																				xavA64NegR181bCases(),
																																				append(
																																					xavA64W2D4aNegCases(),
																																					append(
																																						xavA64NegR191StagedCases(),
																																						append(
																																							xavA64NegR191UnwrittenCases(),
																																							append(
																																								xavA64NegR191bCdCases(),
																																								append(
																																									xavA64NegR191cCasesA(),
																																									append(
																																										xavA64NegR191cCasesB(),
																																										append(
																																											xavA64NegR191dCasesA(),
																																											append(
																																												xavA64NegR191dCasesB(),
																																												append(
																																													xavA64NegR191eCasesA(),
																																													append(
																																														xavA64NegR191eCasesB(),
																																														append(
																																															xavA64NegR191fCasesA(),
																																															append(
																																																xavA64NegR191fCasesB(),
																																																append(
																																																	xavA64NegR191gCasesA(),
																																																	append(
																																																		xavA64NegR191gCasesB(),
																																																		append(
																																																			xavA64NegR191hCasesA(),
																																																			append(
																																																				xavA64NegR191hCasesB(),
																																																				append(xavA64NegR191hCasesC(), append(xavA64NegR191iCases(), xavA64NegCspCases())),
																																																			),
																																																		),
																																																	),
																																																),
																																															),
																																														),
																																													),
																																												),
																																											),
																																										),
																																									),
																																								),
																																							),
																																						),
																																					),
																																				),
																																			),
																																		),
																																	),
																																),
																															),
																														),
																													),
																												),
																											),
																										),
																									),
																								),
																							),
																						),
																					),
																				),
																			),
																		),
																	),
																),
															),
														),
													),
												),
											),
										),
									),
								),
							),
						),
					),
				),
			),
		),
	)
	poss := xavA64AcrPos(
		xavPolAcrPublic(),
		append(
			xavA64PosCases(),
			append(
				xavA64B4PosCases(),
				append(
					xavA64W6PosCases(),
					append(
						xavA64W7FuelPosCases(),
						append(
							xavA64W8PosCases(),
							append(
								xavA64W87PosCases(),
								append(
									xavA64W93PosCases(),
									append(
										xavA64IsrX9PosCases(),
										append(
											xavA64FrameLinkPosCases(),
											append(
												xavA64TcLinkPosCases(),
												append(
													xavA64R141cPosCases(),
													append(
														xavA64R159PosCases(),
														append(
															xavA64R159bPosCases(),
															append(
																xavA64R159cPosCases(),
																append(
																	xavA64R181bPosCases(),
																	append(
																		xavA64W2D4aPosCases(),
																		append(
																			xavA64R191PosCases(),
																			append(
																				xavA64R191dPosCases(),
																				append(
																					xavA64R191ePosCases(),
																					append(
																						xavA64R191fPosCases(),
																						append(xavA64R191gPosCases(), append(xavA64R191hPosCases(), xavA64CspPosCases())),
																					),
																				),
																			),
																		),
																	),
																),
															),
														),
													),
												),
											),
										),
									),
								),
							),
						),
					),
				),
			),
		),
	)
	okp, np, errp := xavA64RunPosLoop(poss, xavA64CspLegacyTbls(rtA), xavA64CspLegacyTbls(rtB), 0)
	if (okp == nil) {
		return []any{nil, 0, np, nil, errp}
	} else {
		okn, nn, errn := xavA64RunNegLoop(negs, xavA64CspLegacyTbls(rtA), xavA64CspLegacyTbls(rtB), 0)
		if (okn == nil) {
			return []any{nil, nn, np, nil, errn}
		} else {
			rc := xavA64CspRunReal(comp, td, rtA)
			if stringp(rc) {
				return []any{nil, nn, np, nil, rc}
			} else {
				okct, nct, errct := xavA64RunCtSimdLoop(xavA64CtSimdCases(), rtA, 0)
				if (okct == nil) {
					return []any{nil, nn, np, nil, errct}
				} else {
					okr, rf, ri, logs, errr := xavA64RunRealDumps(comp, td, rtA, rtB, verbose)
					if (okr == nil) {
						return []any{nil, nn, np, logs, errr}
					} else {
						return []any{
							true,
							alWrap((alWrap((nn + nct)) + rc)),
							np,
							logs,
							alCat("a64_fns=", alStr(rf), " a64_insts=", alStr(ri)),
						}
					}
				}
			}
		}
	}
}

