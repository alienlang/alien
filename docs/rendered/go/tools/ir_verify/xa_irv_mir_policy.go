// [Alien pure view (go) | 58 fns, 0 structs | 0 effectful]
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
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alValues(xs ...any) []any { return xs }
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}

// Return true when `rt-tbls` carries the 7th-element `--strict-unpriv` policy flag (slot 5 is Wave-10 `mir-nhr`).
func xavRtStrictUnprivP(rtTbls []any) bool {
	return ((xavListLen(rtTbls) >= 7) && (!(nth(6, rtTbls) == nil)))
}

// Construct `rt-tbls` with optional Tier B `--strict-unpriv` capability-free policy enabled (slot 5 = placeholder mir-nhr).
func xavMakeRtTablesOpts(strictUnpriv bool) []any {
	return append(xavMakeRtTables(), []any{map[any]any{}, strictUnpriv})
}

// Build the `xjtbl_* -> exact .data slot span` map from a function's 6th-element jump-table slot manifests.
func xavAmirBuildJspanMap(jtbls any, acc XaiStrIntMap) XaiStrIntMap {
	if (!pairp(jtbls)) {
		return acc
	} else {
		jt := alHead(jtbls)
		if (pairp(jt) && stringp(alHead(jt))) {
			return xavAmirBuildJspanMap(alTail(jtbls), alPut(acc, alHead(jt), xavListLen(alTail(jt))))
		} else {
			return xavAmirBuildJspanMap(alTail(jtbls), acc)
		}
	}
}

// Delete a single register `r`'s exclusive unsigned upper bound from `(ubnds, um)` in O(1).
func xavUbndDelReg(ubnds XaiIntIntMap, um int64, r int64) (XaiIntIntMap, int64) {
	bit := xavBitm(r)
	if ((um & bit) == 0) {
		return ubnds, um
	} else {
		return alDel(ubnds, r), (um & (bit ^ 65535))
	}
}

// Delete every register whose bit is set in `kill` from `ubnds`, stopping as soon as `kill` reaches zero.
// local
func xavUbndDelKillLoop(ubnds XaiIntIntMap, kill int64, r int64) XaiIntIntMap {
	if (kill == 0) {
		return ubnds
	} else if ((kill & 1) == 0) {
		return xavUbndDelKillLoop(ubnds, alShr(kill, 1), alWrap((r + 1)))
	} else {
		return xavUbndDelKillLoop(alDel(ubnds, r), alShr(kill, 1), alWrap((r + 1)))
	}
}

// Clear all unsigned upper bounds in bitmask `mask` from `(ubnds, um)`, skipping in O(1) when disjoint.
func xavUbndDelMask(ubnds XaiIntIntMap, um int64, mask int64) (XaiIntIntMap, int64) {
	kill := (um & mask)
	if (kill == 0) {
		return ubnds, um
	} else {
		return xavUbndDelKillLoop(ubnds, kill, 0), (um & (kill ^ 65535))
	}
}

// Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`) to `min(old, u)`.
func xavUbndTighten(ubnds XaiIntIntMap, um int64, r int64, u int64) (XaiIntIntMap, int64) {
	if ((r < 0) || (r >= 16) || (u <= 0)) {
		return ubnds, um
	} else {
		bit := xavBitm(r)
		if (!((um & bit) == 0)) {
			old := alGet(ubnds, r)
			if (u < old) {
				return alPut(ubnds, r, u), um
			} else {
				return ubnds, um
			}
		} else {
			return alPut(ubnds, r, u), (um | bit)
		}
	}
}

// Compare active unsigned upper bounds for bitmask `m` across two maps without generic HAMT NaN scans.
// local
func xavUbndEqLoop(u1 XaiIntIntMap, u2 XaiIntIntMap, m int64, r int64) bool {
	if (m == 0) {
		return true
	} else if ((m & 1) == 0) {
		return xavUbndEqLoop(u1, u2, alShr(m, 1), alWrap((r + 1)))
	} else if (alGet(u1, r) == alGet(u2, r)) {
		return xavUbndEqLoop(u1, u2, alShr(m, 1), alWrap((r + 1)))
	} else {
		return nil
	}
}

// Fast pointer- and bitmask-first equality for separate `(ubnds, um)` pairs.
func xavUbndEqP(u1 XaiIntIntMap, m1 int64, u2 XaiIntIntMap, m2 int64) bool {
	if (!(m1 == m2)) {
		return nil
	} else if ((m1 == 0) || alEq(u1, u2)) {
		return true
	} else {
		return xavUbndEqLoop(u1, u2, m1, 0)
	}
}

// Update common keys in `acc` (started from `u1` with dropped keys removed) to `max(u1[r], u2[r])`.
// local
func xavUbndMergeCommon(acc XaiIntIntMap, u2 XaiIntIntMap, common int64, r int64) XaiIntIntMap {
	if (common == 0) {
		return acc
	} else if ((common & 1) == 0) {
		return xavUbndMergeCommon(acc, u2, alShr(common, 1), alWrap((r + 1)))
	} else {
		va := alGet(acc, r)
		vb := alGet(u2, r)
		return xavUbndMergeCommon(
			func() any { if (vb > va) { return alPut(acc, r, vb) }; return acc }(),
			u2,
			alShr(common, 1),
			alWrap((r + 1)),
		)
	}
}

// Merge two `(ubnds, um)` pairs at a CFG join (`max` on common registers, drop others), keeping `u1` eq when unchanged.
func xavUbndMerge(u1 XaiIntIntMap, m1 int64, u2 XaiIntIntMap, m2 int64) (XaiIntIntMap, int64) {
	if ((m1 == m2) && alEq(u1, u2)) {
		return u1, m1
	} else {
		common := (m1 & m2)
		if (common == 0) {
			return func() any {
				if (m1 == 0) {
					return u1
				} else if (m2 == 0) {
					return u2
				} else {
					return map[any]any{}
				}
			}(), 0
		} else {
			drop := (m1 & (common ^ 65535))
			u1d := func() any { if (drop == 0) { return u1 }; return xavUbndDelKillLoop(u1, drop, 0) }()
			return xavUbndMergeCommon(u1d, u2, common, 0), common
		}
	}
}

// Compute `1 << sh` for `sh` in `1..31` (logical right shift upper-bound width for `shr-ri`).
// local
func xavUbndPow2(sh int64) int64 {
	return alWrap(alShl(1, sh))
}

// Advance per-GPR exclusive unsigned upper bounds `(ubnds, um)` across one MIR instruction.
// Opcodes verified against `src/xa_ir_asm.aln`: 1=mov-rr, 4=mov-ri, 10=cmp-ri, 13=test-ri (flag-only),
// 24=sub-rr, 27=xor-rr, 31=and-ri, 35=shr-ri (logical), 36=sar-ri (signed, clears), 141=movzx-rb,
// 163=xor-rr32. All other GPR writes clear via fail-closed `xav-gpr-write-superset`.
func xavUbndStepInst(ins []any, ubnds XaiIntIntMap, um int64) (XaiIntIntMap, int64) {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 5, 6, 7, 8, 10, 13, 21, 22, 28, 60:
		return ubnds, um
	case 4:
		d := xavI1(ins)
		imm := xavI2(ins)
		if (alTruthy(fixnump(imm)) && (imm >= 0) && (imm <= 2147483646)) {
			return alPut(ubnds, d, alWrap((imm + 1))), (um | xavBitm(d))
		} else {
			return xavUbndDelReg(ubnds, um, d)
		}
	case 24, 27, 163:
		d := xavI1(ins)
		if alEqual(d, xavI2(ins)) {
			return alPut(ubnds, d, 1), (um | xavBitm(d))
		} else {
			return xavUbndDelReg(ubnds, um, d)
		}
	case 1:
		d := xavI1(ins)
		s := xavI2(ins)
		if (!((um & xavBitm(s)) == 0)) {
			return alPut(ubnds, d, alGet(ubnds, s)), (um | xavBitm(d))
		} else {
			return xavUbndDelReg(ubnds, um, d)
		}
	case 31:
		d := xavI1(ins)
		m := xavI2(ins)
		if (alTruthy(fixnump(m)) && (m >= 0) && (m <= 2147483646)) {
			return alPut(ubnds, d, alWrap((m + 1))), (um | xavBitm(d))
		} else {
			return xavUbndDelReg(ubnds, um, d)
		}
	case 35:
		d := xavI1(ins)
		imm := xavI2(ins)
		k := func() any { if alTruthy(fixnump(imm)) { return (imm & 63) }; return 0 }()
		if ((k >= 33) && (k <= 63)) {
			return alPut(ubnds, d, xavUbndPow2(alWrap((64 - k)))), (um | xavBitm(d))
		} else {
			return xavUbndDelReg(ubnds, um, d)
		}
	case 141:
		d := xavI1(ins)
		return alPut(ubnds, d, 256), (um | xavBitm(d))
	case 9, 59, 53:
		return xavUbndDelMask(ubnds, um, 4039)
	default:
		if (um == 0) {
			return ubnds, 0
		} else {
			return xavUbndDelMask(ubnds, um, xavGprWriteSuperset(ins))
		}
	}
}

// Detect an adjacent `cmp-ri r, K` (`op 10`, `0 <= K < 2^31`) immediately followed by an unsigned conditional
// jump (`op 5|6`, cc in ae/a/b/be/e) ending block `[s, e)` with distinct taken and fallthrough blocks.
// Returns `(values target-blk reg exclusive-ubnd)`, or `(values -1 -1 0)` when no unsigned bound is proved.
func xavUbndBranchEdge(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64) (any, any, any) {
	i0 := alWrap((e - 1))
	if (i0 < alWrap((s + 1))) {
		return -1, -1, 0
	} else {
		ins0 := alAt(imap, i0)
		ins1 := alAt(imap, alWrap((i0 - 1)))
		op0 := alHead(ins0)
		op1 := alHead(ins1)
		if (!((op1 == 10) &&
			((op0 == 5) || (op0 == 6)) &&
			alTruthy(fixnump(xavI1(ins1))) &&
			(xavI1(ins1) >= 0) &&
			(xavI1(ins1) < 16) &&
			alTruthy(fixnump(xavI2(ins1))) &&
			(xavI2(ins1) >= 0) &&
			(xavI2(ins1) <= 2147483646))) {
			return -1, -1, 0
		} else {
			r := xavI1(ins1)
			k := xavI2(ins1)
			cc := xavI1(ins0)
			tk := xavLblKey(xavI2(ins0))
			tblk := func() any { if alHas(l2b, tk) { return alGet(l2b, tk) }; return -1 }()
			if ((tblk < 0) || (tblk == fallBlk)) {
				return -1, -1, 0
			} else if (alEqual(cc, "ae") && (k >= 1)) {
				return fallBlk, r, k
			} else if alEqual(cc, "a") {
				return fallBlk, r, alWrap((k + 1))
			} else if (alEqual(cc, "b") && (k >= 1)) {
				return tblk, r, k
			} else if alEqual(cc, "be") {
				return tblk, r, alWrap((k + 1))
			} else if alEqual(cc, "e") {
				return tblk, r, alWrap((k + 1))
			} else {
				return -1, -1, 0
			}
		}
	}
}

// Apply an unsigned upper-bound refinement `(r < u)` to outgoing edges targeting `tgt-blk`.
func xavUbndMarkEdges(edges XaiEdgeList, tgtBlk int64, r int64, u int64, acc XaiEdgeList) XaiEdgeList {
	if (edges == nil) {
		return reverse(acc)
	} else {
		ed := alHead(edges)
		b := alHead(ed)
		st := alTail(ed)
		if (b == tgtBlk) {
			nub, num := xavUbndTighten(alAt(st, 11), alAt(st, 12), r, u)
			return xavUbndMarkEdges(
				alTail(edges),
				tgtBlk,
				r,
				u,
				alCons(alCons(b, xavAmirMkSt(
					alAt(st, 0),
					alAt(st, 1),
					alAt(st, 2),
					alAt(st, 3),
					alAt(st, 4),
					alAt(st, 5),
					alAt(st, 6),
					alAt(st, 7),
					alAt(st, 8),
					alAt(st, 9),
					alAt(st, 10),
					nub,
					num,
					alAt(st, 13),
				)), acc),
			)
		} else {
			return xavUbndMarkEdges(alTail(edges), tgtBlk, r, u, alCons(ed, acc))
		}
	}
}

// Locate the index of the `(44 dst base idx)` table-load instruction for a jump-table block ending at `e - 1`,
// returning `(values load-idx tlbl)` or `(values -1 nil)`.
func xavAmirJtblLoadSite(imap XaiInstVec, s int64, cur int64, dstReg int64, rem int64) any {
	if ((cur < s) || (rem < 0)) {
		return alValues(-1, nil)
	} else {
		ins := alAt(imap, cur)
		op := alHead(ins)
		if ((op == 44) && (xavI1(ins) == dstReg)) {
			if ((cur > s) && (xavListLen(ins) == 4)) {
				i2 := alAt(imap, alWrap((cur - 1)))
				if ((alHead(i2) == 15) &&
					(xavI1(i2) == xavI2(ins)) &&
					stringp(xavI2(i2)) &&
					alTruthy(xavAmirUserNsP(xavI2(i2), "xjtbl_"))) {
					return alValues(cur, xavI2(i2))
				} else {
					return alValues(-1, nil)
				}
			} else {
				return alValues(-1, nil)
			}
		} else if ((op == 9) || (op == 59) || (op == 53) || (op == 54) || (op == 55)) {
			return alValues(-1, nil)
		} else if (!((xavGprWriteSuperset(ins) & xavBitm(dstReg)) == 0)) {
			return alValues(-1, nil)
		} else {
			return xavAmirJtblLoadSite(imap, s, alWrap((cur - 1)), dstReg, alWrap((rem - 1)))
		}
	}
}

// Verify pre-step at a jump-table `(44 dst base idx)` load that `0 <= unsigned(idx) < span` holds in `st`.
func xavAmirJtblBoundsErr(ins []any, st XaiAmirSt, tlbl string, span int64, fnName string, idx int64) string {
	ireg := xavI3(ins)
	ubnds := alAt(st, 11)
	um := alAt(st, 12)
	if (span <= 0) {
		return alCat(fnName, "@", alStr(idx), ": jump-table dispatch ", tlbl, " has non-positive span")
	} else if ((um & xavBitm(ireg)) == 0) {
		return alCat(fnName, "@", alStr(idx), ": jump-table dispatch ", tlbl, " index ", xavRegName(ireg), " not proven in [0, ", alStr(span), ")")
	} else if (alGet(ubnds, ireg) > span) {
		return alCat(fnName, "@", alStr(idx), ": jump-table dispatch ", tlbl, " index ", xavRegName(ireg), " bound ", alStr(alGet(ubnds, ireg)), " exceeds table span ", alStr(span))
	} else {
		return ""
	}
}

// Non-prefix runtime lowering/ABI helpers explicitly emitted by AIR/x86-64 lowering for unprivileged user MIR.
// Dispatches on byte 3 after confirming the "rt_" prefix for O(1) lookup with zero list allocation. Excludes the
// raw-pointer runtime-internal helpers (rt_call_clo_vec, rt_big_cmp_abs, rt_cstr_to_num, rt_crc32c_hw, rt_el_core,
// rt_ryu_ent_mv, rt_sha256_blocks_shani, rt_vref_f64s, rt_vref_i64s) and rt_error, which user MIR never calls.
// local
func xavAmirRtCoreAllowP(lbl string) bool {
	if (alLen(lbl) < 6) {
		return nil
	} else {
		__xar_case_k := alAt(lbl, 3)
		switch __xar_case_k {
		case 97:
			return (alEqual(lbl, "rt_alloc") ||
				alEqual(lbl, "rt_alloc_slow") ||
				alEqual(lbl, "rt_alloc_clo") ||
				alEqual(lbl, "rt_arena_enter") ||
				alEqual(lbl, "rt_arena_exit") ||
				alEqual(lbl, "rt_arena_exit_mv") ||
				alEqual(lbl, "rt_arena_unwind_to") ||
				alEqual(lbl, "rt_arena_unwind_to_depth") ||
				alEqual(lbl, "rt_add2") ||
				alEqual(lbl, "rt_add2_fold"))
		case 98:
			return alEqual(lbl, "rt_bad_ret")
		case 99:
			return (alEqual(lbl, "rt_call_clo") || alEqual(lbl, "rt_cmp") || alEqual(lbl, "rt_cmp_i"))
		case 100:
			return (alEqual(lbl, "rt_div_zero") || alEqual(lbl, "rt_div2"))
		case 101:
			return alEqual(lbl, "rt_equal_bool")
		case 102:
			return (alEqual(lbl, "rt_fx_ovf") ||
				alEqual(lbl, "rt_fatal_str") ||
				alEqual(lbl, "rt_f64_both") ||
				alEqual(lbl, "rt_f64_box") ||
				alEqual(lbl, "rt_f64_box_slow") ||
				alEqual(lbl, "rt_f64_to_str_raw") ||
				alEqual(lbl, "rt_f64_unbox"))
		case 103:
			return alEqual(lbl, "rt_gc_oom")
		case 105:
			return alEqual(lbl, "rt_i64_to_val")
		case 109:
			return (alEqual(lbl, "rt_mul2") ||
				alEqual(lbl, "rt_mul2_fold") ||
				alEqual(lbl, "rt_mod2") ||
				alEqual(lbl, "rt_map_get_str_range"))
		case 110:
			return alEqual(lbl, "rt_neg")
		case 114:
			return alEqual(lbl, "rt_rem_slot")
		case 115:
			return (alEqual(lbl, "rt_sandbox_fuel_err") ||
				alEqual(lbl, "rt_sandbox_tick") ||
				alEqual(lbl, "rt_sb_cap_err") ||
				alEqual(lbl, "rt_sb_stack_err") ||
				alEqual(lbl, "rt_sub2") ||
				alEqual(lbl, "rt_sub2_fold") ||
				alEqual(lbl, "rt_slice_chk") ||
				alEqual(lbl, "rt_str_append2") ||
				alEqual(lbl, "rt_str_range_eq") ||
				alEqual(lbl, "rt_str_range_to_str") ||
				alEqual(lbl, "rt_str_range_to_sym"))
		case 116:
			return (alEqual(lbl, "rt_tail_guard") ||
				alEqual(lbl, "rt_tail_guard_chk") ||
				alEqual(lbl, "rt_type_err"))
		case 117:
			return (alEqual(lbl, "rt_unwind_return") || alEqual(lbl, "rt_u64_to_val"))
		case 118:
			return (alEqual(lbl, "rt_val_to_i64") || alEqual(lbl, "rt_val_to_raw_i64"))
		case 119:
			return (alEqual(lbl, "rt_w1d_in_nursery") ||
				alEqual(lbl, "rt_w1d_vec_writable") ||
				alEqual(lbl, "rt_w1d_strbuf_writable"))
		default:
			return nil
		}
	}
}

// Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR: the exact audited
// node/recv/tcp names (excluding the internal raw-pointer TCP, node frame, mailbox, scheduler, slab, uring,
// reactor, ctx, tc and desc helpers such as rt_acr_tcp_read_core or rt_acr_recv_mbox_impl).
// local
func xavAmirRtAcrAllowP(lbl string) bool {
	if (alLen(lbl) < 10) {
		return nil
	} else {
		__xar_case_k := alAt(lbl, 7)
		switch __xar_case_k {
		case 100:
			return alEqual(lbl, "rt_acr_demonitor")
		case 101:
			return (alEqual(lbl, "rt_acr_exit_signal") || alEqual(lbl, "rt_acr_epoll_wait_fd"))
		case 102:
			return (alEqual(lbl, "rt_acr_future") || alEqual(lbl, "rt_acr_force"))
		case 105:
			return stringEqAt(lbl, 0, "rt_acr_io_")
		case 108:
			return alEqual(lbl, "rt_acr_link")
		case 109:
			return (alEqual(lbl, "rt_acr_monitor") || alEqual(lbl, "rt_acr_monotonic_ns"))
		case 110:
			return (alEqual(lbl, "rt_acr_node_connect") || alEqual(lbl, "rt_acr_node_listen"))
		case 112:
			return (alEqual(lbl, "rt_acr_poll") ||
				alEqual(lbl, "rt_acr_pid_alive") ||
				alEqual(lbl, "rt_acr_pmap") ||
				alEqual(lbl, "rt_acr_pmap_vec") ||
				alEqual(lbl, "rt_acr_pfold") ||
				alEqual(lbl, "rt_acr_par_run"))
		case 114:
			return (alEqual(lbl, "rt_acr_recv") ||
				alEqual(lbl, "rt_acr_recv_timeout") ||
				alEqual(lbl, "rt_acr_recv_mbox_raw") ||
				alEqual(lbl, "rt_acr_recv_f64_vec") ||
				alEqual(lbl, "rt_acr_recv_i64_vec"))
		case 115:
			return (alEqual(lbl, "rt_acr_spawn") ||
				alEqual(lbl, "rt_acr_send") ||
				alEqual(lbl, "rt_acr_send_move") ||
				alEqual(lbl, "rt_acr_self"))
		case 116:
			return (alEqual(lbl, "rt_acr_trap_exit") || alTruthy(xavAmirRtAcrTcpAllowP(lbl)))
		case 117:
			return (alTruthy(stringEqAt(lbl, 0, "rt_acr_udp_")) ||
				alTruthy(stringEqAt(lbl, 0, "rt_acr_unix_")) ||
				alEqual(lbl, "rt_acr_unlink"))
		default:
			return nil
		}
	}
}

// Exact public ACR TCP entrypoints (IPv4 and IPv6) emitted by `src/xa_acr_pass.aln`.
// local
func xavAmirRtAcrTcpAllowP(lbl string) bool {
	return (alEqual(lbl, "rt_acr_tcp_accept") ||
		alEqual(lbl, "rt_acr_tcp_close") ||
		alEqual(lbl, "rt_acr_tcp_connect") ||
		alEqual(lbl, "rt_acr_tcp_listen") ||
		alEqual(lbl, "rt_acr_tcp_listen_reuseport") ||
		alEqual(lbl, "rt_acr_tcp_owner_cas") ||
		alEqual(lbl, "rt_acr_tcp_read") ||
		alEqual(lbl, "rt_acr_tcp_sendfile") ||
		alEqual(lbl, "rt_acr_tcp_write") ||
		alEqual(lbl, "rt_acr_tcp6_connect") ||
		alEqual(lbl, "rt_acr_tcp6_listen") ||
		alEqual(lbl, "rt_acr_tcp6_listen_reuseport"))
}

// Tier A FFI allowlist: the exact `rt_ffi_*` entrypoints the compiler emits for user MIR (src/xa_comp_mac.aln,
// src/xa_air_lower*.aln, src/xa_be_x64*.aln), dispatched in O(1) on byte 7, so a new internal FFI helper (`*_raw`,
// `*_slow`, cleanup, trap or sandbox-cap routines) is never user-callable by accident.
// local
func xavAmirRtFfiAllowP(lbl string) bool {
	if (alLen(lbl) < 9) {
		return nil
	} else {
		__xar_case_k := alAt(lbl, 7)
		switch __xar_case_k {
		case 97:
			return alEqual(lbl, "rt_ffi_alloc_buf")
		case 98:
			return (alEqual(lbl, "rt_ffi_bool_to_val") || alEqual(lbl, "rt_ffi_box_f64"))
		case 99:
			return (alEqual(lbl, "rt_ffi_cleanup_pop_one") ||
				alEqual(lbl, "rt_ffi_cleanup_unwind") ||
				alEqual(lbl, "rt_ffi_clear_last_err") ||
				alEqual(lbl, "rt_ffi_copy_at") ||
				alEqual(lbl, "rt_ffi_cstr_to_val"))
		case 102:
			return (alEqual(lbl, "rt_ffi_f64_dot_norm_ptr") ||
				alEqual(lbl, "rt_ffi_f64_dot_ptr") ||
				alEqual(lbl, "rt_ffi_find_json_special") ||
				alEqual(lbl, "rt_ffi_free_buf"))
		case 105:
			return alEqual(lbl, "rt_ffi_i64_to_val")
		case 109:
			return (alEqual(lbl, "rt_ffi_memcpy") || alEqual(lbl, "rt_ffi_memeq") || alEqual(lbl, "rt_ffi_memset"))
		case 110:
			return alEqual(lbl, "rt_ffi_null_ptr")
		case 112:
			return (alEqual(lbl, "rt_ffi_parse_f64_to") ||
				alEqual(lbl, "rt_ffi_parse_i64_to") ||
				alEqual(lbl, "rt_ffi_ptr_add") ||
				alEqual(lbl, "rt_ffi_ptr_null_p"))
		case 114:
			return (alEqual(lbl, "rt_ffi_read_bytes") ||
				alEqual(lbl, "rt_ffi_read_cstr") ||
				alEqual(lbl, "rt_ffi_read_f64") ||
				alEqual(lbl, "rt_ffi_read_f64_vec") ||
				alEqual(lbl, "rt_ffi_read_f64_vec_into") ||
				alEqual(lbl, "rt_ffi_read_i32") ||
				alEqual(lbl, "rt_ffi_read_i64") ||
				alEqual(lbl, "rt_ffi_read_i64_fx") ||
				alEqual(lbl, "rt_ffi_read_i64_vec") ||
				alEqual(lbl, "rt_ffi_read_leb128_to") ||
				alEqual(lbl, "rt_ffi_read_str") ||
				alEqual(lbl, "rt_ffi_read_u32") ||
				alEqual(lbl, "rt_ffi_read_u8") ||
				alEqual(lbl, "rt_ffi_read_zigzag_array") ||
				alEqual(lbl, "rt_ffi_read_zigzag_to"))
		case 115:
			return (alEqual(lbl, "rt_ffi_scan_copy_json_str") ||
				alEqual(lbl, "rt_ffi_secret_alloc") ||
				alEqual(lbl, "rt_ffi_set_last_err") ||
				alEqual(lbl, "rt_ffi_set_last_err_val") ||
				alEqual(lbl, "rt_ffi_skip_json_ws") ||
				alEqual(lbl, "rt_ffi_span_eq") ||
				alEqual(lbl, "rt_ffi_state_get") ||
				alEqual(lbl, "rt_ffi_state_set"))
		case 117:
			return alEqual(lbl, "rt_ffi_u64_to_val")
		case 118:
			return (alEqual(lbl, "rt_ffi_val_to_bool") ||
				alEqual(lbl, "rt_ffi_val_to_cstr_buf") ||
				alEqual(lbl, "rt_ffi_val_to_f32") ||
				alEqual(lbl, "rt_ffi_val_to_f64") ||
				alEqual(lbl, "rt_ffi_val_to_i32") ||
				alEqual(lbl, "rt_ffi_val_to_i64") ||
				alEqual(lbl, "rt_ffi_val_to_u32") ||
				alEqual(lbl, "rt_ffi_val_to_u64"))
		case 119:
			return (alEqual(lbl, "rt_ffi_write_bytes") ||
				alEqual(lbl, "rt_ffi_write_f64") ||
				alEqual(lbl, "rt_ffi_write_f64_vec") ||
				alEqual(lbl, "rt_ffi_write_i32") ||
				alEqual(lbl, "rt_ffi_write_i64") ||
				alEqual(lbl, "rt_ffi_write_i64_vec") ||
				alEqual(lbl, "rt_ffi_write_leb128") ||
				alEqual(lbl, "rt_ffi_write_u8") ||
				alEqual(lbl, "rt_ffi_write_zigzag") ||
				alEqual(lbl, "rt_ffi_write_zigzag_array") ||
				alEqual(lbl, "rt_ffi_write_zigzag_from"))
		case 122:
			return alEqual(lbl, "rt_ffi_zeroize")
		default:
			return nil
		}
	}
}

// Tier A fast path for an `rt_*` string already cleared by `internal-unwind-p` and `rt-data-lbl-p`.
// local
func xavAmirRtCallableFastP(lbl string) bool {
	if alTruthy(stringEqAt(lbl, 0, "rt_b_")) {
		return true
	} else if alTruthy(xavTrapLabelP(lbl)) {
		return true
	} else if alTruthy(stringEqAt(lbl, 0, "rt_err_")) {
		return true
	} else if alTruthy(stringEqAt(lbl, 0, "rt_prim_")) {
		return true
	} else if alTruthy(stringEqAt(lbl, 0, "rt_fbip_")) {
		return true
	} else if alTruthy(stringEqAt(lbl, 0, "rt_ffi_")) {
		return xavAmirRtFfiAllowP(lbl)
	} else if alTruthy(stringEqAt(lbl, 0, "rt_acr_")) {
		return xavAmirRtAcrAllowP(lbl)
	} else {
		return xavAmirRtCoreAllowP(lbl)
	}
}

// Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
// Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
// `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
// `rt_clone_thread`, `rt_jit_invoke_tramp`, raw internal FFI/ACR/crypto helpers, and any uncatalogued symbol.
func xavAmirRtCallableP(lbl any) bool {
	if (!stringp(lbl)) {
		return nil
	} else if (!(alTruthy(stringEqAt(lbl, 0, "rt_")))) {
		return true
	} else if alTruthy(xavAmirInternalUnwindP(lbl)) {
		return nil
	} else if alTruthy(xavAmirRtDataLblP(lbl)) {
		return nil
	} else {
		return xavAmirRtCallableFastP(lbl)
	}
}

// True when a `rt_b_*` or `rt_clo_*` suffix names an effectful builtin (IO/FS/Net/Exec/Actors/JIT/FFI).
// Dispatches on the first byte of `suf` so pure builtins reject in 1-4 prefix checks.
// local
func xavAmirEffectfulBuiltinSuffixP(suf string) bool {
	if (alLen(suf) == 0) {
		return nil
	} else {
		__xar_case_k := alAt(suf, 0)
		switch __xar_case_k {
		case 97:
			return stringEqAt(suf, 0, "append_file")
		case 98:
			return stringEqAt(suf, 0, "bytes_write_file")
		case 99:
			return stringEqAt(suf, 0, "cli_args")
		case 100:
			return stringEqAt(suf, 0, "demonitor")
		case 101:
			return (alTruthy(stringEqAt(suf, 0, "exit_signal")) ||
				alTruthy(stringEqAt(suf, 0, "eval")) ||
				alTruthy(stringEqAt(suf, 0, "exit")))
		case 102:
			return (alTruthy(stringEqAt(suf, 0, "fd_")) ||
				alTruthy(stringEqAt(suf, 0, "ffi_")) ||
				alTruthy(stringEqAt(suf, 0, "future")) ||
				alTruthy(stringEqAt(suf, 0, "force")))
		case 103:
			return stringEqAt(suf, 0, "getenv")
		case 108:
			return (alTruthy(stringEqAt(suf, 0, "link")) || alTruthy(stringEqAt(suf, 0, "load")))
		case 109:
			return (alTruthy(stringEqAt(suf, 0, "mmap_")) ||
				alTruthy(stringEqAt(suf, 0, "monitor")) ||
				alTruthy(stringEqAt(suf, 0, "monotonic_")))
		case 110:
			return stringEqAt(suf, 0, "node_")
		case 112:
			return (alTruthy(stringEqAt(suf, 0, "proc_")) ||
				alTruthy(stringEqAt(suf, 0, "print")) ||
				alTruthy(stringEqAt(suf, 0, "pid_alive")) ||
				alTruthy(stringEqAt(suf, 0, "par_run")) ||
				alTruthy(stringEqAt(suf, 0, "pmap")) ||
				alTruthy(stringEqAt(suf, 0, "pfold")))
		case 114:
			return (alTruthy(stringEqAt(suf, 0, "read_")) || alTruthy(stringEqAt(suf, 0, "recv")))
		case 115:
			return (alTruthy(stringEqAt(suf, 0, "sys_")) ||
				alTruthy(stringEqAt(suf, 0, "shm_")) ||
				alTruthy(stringEqAt(suf, 0, "spawn")) ||
				alTruthy(stringEqAt(suf, 0, "send")) ||
				alTruthy(stringEqAt(suf, 0, "self")) ||
				alTruthy(stringEqAt(suf, 0, "sleep")))
		case 116:
			return (alTruthy(stringEqAt(suf, 0, "tcp_")) ||
				alTruthy(stringEqAt(suf, 0, "tcp6_")) ||
				alTruthy(stringEqAt(suf, 0, "trap_exit")))
		case 117:
			return (alTruthy(stringEqAt(suf, 0, "udp_")) ||
				alTruthy(stringEqAt(suf, 0, "unix_")) ||
				alTruthy(stringEqAt(suf, 0, "uring_")) ||
				alTruthy(stringEqAt(suf, 0, "unlink")))
		case 119:
			return (alTruthy(stringEqAt(suf, 0, "write_")) || alTruthy(stringEqAt(suf, 0, "wall_")))
		case 120:
			return (alTruthy(stringEqAt(suf, 0, "xa_jit_")) || alTruthy(stringEqAt(suf, 0, "xa_try")))
		default:
			return nil
		}
	}
}

// Tier B fast path for an `rt_*` string already cleared by Tier A (`xav-amir-rt-callable-fast-p`).
// local
func xavAmirRtStrictUnprivFastP(lbl string) bool {
	if alTruthy(stringEqAt(lbl, 0, "rt_b_")) {
		return (!(alTruthy(xavAmirEffectfulBuiltinSuffixP(alSub(lbl, 5, alLen(lbl))))))
	} else if alTruthy(stringEqAt(lbl, 0, "rt_ffi_")) {
		return nil
	} else if alTruthy(stringEqAt(lbl, 0, "rt_fbip_ffi_")) {
		return nil
	} else if alTruthy(stringEqAt(lbl, 0, "rt_acr_")) {
		return nil
	} else {
		return true
	}
}

// Tier B (`--strict-unpriv`): true when `lbl` is permitted in capability-free pure unprivileged MIR.
// Rejects all `rt_ffi_*`, `rt_fbip_ffi_*`, `rt_acr_*`, and effectful `rt_b_*` entrypoints.
func xavAmirRtStrictUnprivP(lbl any) bool {
	if (!alTruthy(xavAmirRtCallableP(lbl))) {
		return nil
	} else if (!stringp(lbl)) {
		return nil
	} else if (!(alTruthy(stringEqAt(lbl, 0, "rt_")))) {
		return true
	} else {
		return xavAmirRtStrictUnprivFastP(lbl)
	}
}

// Tier B (`--strict-unpriv`): true when static builtin closure `lbl` (`rt_clo_*`) is pure and may be materialized.
func xavAmirCloStrictUnprivP(lbl any) bool {
	if (!stringp(lbl)) {
		return true
	} else if alTruthy(stringEqAt(lbl, 0, "rt_acr_clo_")) {
		return nil
	} else if (!(alTruthy(stringEqAt(lbl, 0, "rt_clo_")))) {
		return true
	} else {
		return (!(alTruthy(xavAmirEffectfulBuiltinSuffixP(alSub(lbl, 7, alLen(lbl))))))
	}
}

// Tier B (`--strict-unpriv`): true when `lbl` names an unverified cross-unit symbol: a label outside `rt_*` and
// outside this dump's function entries that carries an XAO object prefix, a cross-unit `xfn_`/`xfn:` entry, or a
// bare exported closure `xclo:<name>` whose `xfn:<name>` this dump does not define.
func xavAmirStrictCrossUnitLblP(lbl any, fnEntries XaiStrSet) bool {
	if (!stringp(lbl)) {
		return nil
	} else if alTruthy(stringEqAt(lbl, 0, "rt_")) {
		return nil
	} else if alHas(fnEntries, lbl) {
		return nil
	} else if (xavAmirObjpfxLen(lbl) > 0) {
		return true
	} else if (alTruthy(stringEqAt(lbl, 0, "xfn_")) || alTruthy(stringEqAt(lbl, 0, "xfn:"))) {
		return true
	} else if alTruthy(stringEqAt(lbl, 0, "xclo:")) {
		return (!(alHas(fnEntries, alCat("xfn:", alSub(lbl, 5, alLen(lbl))))))
	} else {
		return nil
	}
}

// Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
func xavAmirRtVariadicP(lbl string) bool {
	return xavRtVariadicNameP(lbl)
}

// True when any 8-byte aligned frame slot in `[lo, hi)` is tagged raw, uninitialized, or a dead call-clobbered spill.
// local
func xavAmirStagedSlotsBadP(rslots XaiRslotsMap, lo int64, hi int64) bool {
	if (lo >= hi) {
		return nil
	} else if alTruthy(func() any {
		v := xavRsGet(rslots, lo)
		return ((!(v == nil)) && (!(alEq(v, alSym("nfx")))) && (!(alEq(v, alSym("fx")))))
	}()) {
		return true
	} else {
		return xavAmirStagedSlotsBadP(rslots, alWrap((lo + 8)), hi)
	}
}

// Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
// unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
// MUST be a tracked frame pointer at an aligned offset inside both the allocated stack `[rsp+8 .. -8)` and the
// counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)` whose entire footprint `[off .. off + 8*N)` holds
// initialized tagged values and stays strictly below `-8`.
// local
func xavAmirStagedWindowErr(st XaiAmirSt, cntReg int64, baseReg int64, tgt string, fnName string, idx int64) string {
	fpm := alAt(st, 10)
	ubnds := alAt(st, 11)
	um := alAt(st, 12)
	flags := alAt(st, 2)
	framed := xavFlagPm(flags, 1)
	hasPushi := xavFlagPm(flags, 2)
	nslots := alAt(st, 1)
	be := func() any { if (alLen(fpm) == 0) { return nil }; return alMapGetOr(fpm, baseReg, nil) }()
	if ((um & xavBitm(cntReg)) == 0) {
		return alCat(fnName, "@", alStr(idx), ": staged-array count in ", xavRegName(cntReg), " has no proven upper bound for ", tgt)
	} else {
		maxCnt := alWrap((alGet(ubnds, cntReg) - 1))
		if (maxCnt <= 0) {
			return ""
		} else if ((be == nil) || (!alTruthy(framed)) || (!alTruthy(hasPushi)) || (!numberp(be))) {
			return alCat(fnName, "@", alStr(idx), ": staged-array base in ", xavRegName(baseReg), " is not a counted frame pointer for ", tgt)
		} else {
			rbpOff := alWrap((be + 8))
			gcLo := alWrap((-8 * alWrap((nslots + 1))))
			endOff := alWrap((rbpOff + alWrap((8 * maxCnt))))
			if (rbpOff < alWrap((alAt(st, 0) + 8))) {
				return alCat(fnName, "@", alStr(idx), ": staged-array base [rbp", alStr(rbpOff), "] below allocated stack rsp for ", tgt)
			} else if ((rbpOff < gcLo) || (rbpOff >= -8) || (!((rbpOff & 7) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": staged-array base [rbp", alStr(rbpOff), "] outside counted GC window for ", tgt)
			} else if (endOff > -8) {
				return alCat(fnName, "@", alStr(idx), ": staged-array footprint [rbp", alStr(rbpOff), " + ", alStr(alWrap((8 * maxCnt))), ") overlaps protected frame header for ", tgt)
			} else if alTruthy(xavAmirStagedSlotsBadP(alAt(st, 6), rbpOff, endOff)) {
				return alCat(fnName, "@", alStr(idx), ": staged-array footprint [rbp", alStr(rbpOff), "..", alStr(endOff), ") contains raw/uninit slot for ", tgt)
			} else {
				return ""
			}
		}
	}
}

// Check one SysV/closure argument register `r` at a call/jmp to `tgt` (or indirect when `tgt` is nil).
// local
func xavAmirCheckArgReg(r int64, fpm XaiFpMap, dm int64, tgt any, allowFrameR int64, allowElblR int64, allowTcR int64, fnName string, idx int64) string {
	bit := xavBitm(r)
	if ((!(r == allowTcR)) && alHas(fpm, alWrap((r + 16)))) {
		return alCat(fnName, "@", alStr(idx), ": thread-context pointer passed in ", xavRegName(r), " to ", func() any { if (tgt == nil) { return "<indirect>" }; return alStr(tgt) }())
	} else if (!((alMapGetOr(fpm, 36, 0) & bit) == 0)) {
		return alCat(fnName, "@", alStr(idx), ": local code label passed in ", xavRegName(r), " to ", func() any { if (tgt == nil) { return "<indirect>" }; return alStr(tgt) }())
	} else if ((!(r == allowElblR)) && (!((alMapGetOr(fpm, 37, 0) & bit) == 0))) {
		return alCat(fnName, "@", alStr(idx), ": rip-relative label address passed in ", xavRegName(r), " to ", func() any { if (tgt == nil) { return "<indirect>" }; return alStr(tgt) }())
	} else if ((!(r == allowFrameR)) && alHas(fpm, r)) {
		return alCat(fnName, "@", alStr(idx), ": frame pointer passed in ", xavRegName(r), " to ", func() any { if (tgt == nil) { return "<indirect>" }; return alStr(tgt) }())
	} else if ((!((dm & bit) == 0)) && alTruthy(xavAmirClobArgCheckedP(tgt, r))) {
		return alCat(fnName, "@", alStr(idx), ": call-clobbered register passed in ", xavRegName(r), " to ", alStr(tgt))
	} else {
		return ""
	}
}

// True when a call-clobbered dead register (state slot 13) in `r` must be rejected at a transfer to `tgt`: every
// direct target but an indirect one (`nil`, whose arity is unknown), the published multi-value return registers
// (checked through the slot-13 publication bad flag instead), r10 of rt_call_clo (an output there) and the
// forwarded argument registers of rt_tail_guard (checked against the tail callee, xav-amir-tg-clob-err).
// local
func xavAmirClobArgCheckedP(tgt any, r int64) bool {
	if (tgt == nil) {
		return nil
	} else if alEqual(tgt, "<mv-return>") {
		return nil
	} else if alEqual(tgt, "rt_call_clo") {
		return (!(r == 10))
	} else if alEqual(tgt, "rt_tail_guard") {
		return (r == 11)
	} else {
		return true
	}
}

// Check every GPR set in `mask` (ascending register order) at a transfer to `tgt` with xav-amir-check-arg-reg.
func xavAmirCheckMaskRegs(mask int64, r int64, fpm XaiFpMap, dm int64, tgt any, allowFrameR int64, allowElblR int64, allowTcR int64, fnName string, idx int64) string {
	if ((mask == 0) || (r >= 16)) {
		return ""
	} else if ((mask & 1) == 0) {
		return xavAmirCheckMaskRegs(
			alShr(mask, 1),
			alWrap((r + 1)),
			fpm,
			dm,
			tgt,
			allowFrameR,
			allowElblR,
			allowTcR,
			fnName,
			idx,
		)
	} else {
		e := xavAmirCheckArgReg(r, fpm, dm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx)
		if (!(alEqual(e, ""))) {
			return e
		} else {
			return xavAmirCheckMaskRegs(
				alShr(mask, 1),
				alWrap((r + 1)),
				fpm,
				dm,
				tgt,
				allowFrameR,
				allowElblR,
				allowTcR,
				fnName,
				idx,
			)
		}
	}
}

// Check the first `n` SysV GPR argument registers (`rdi, rsi, rdx, rcx, r8, r9`) in exact order with zero list allocation.
// local
func xavAmirCheckSysvN(n int64, fpm XaiFpMap, dm int64, tgt any, allowFrameR int64, allowElblR int64, allowTcR int64, fnName string, idx int64) string {
	if (n <= 0) {
		return ""
	} else {
		e1 := xavAmirCheckArgReg(7, fpm, dm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx)
		if ((!(alEqual(e1, ""))) || (n <= 1)) {
			return e1
		} else {
			e2 := xavAmirCheckArgReg(6, fpm, dm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx)
			if ((!(alEqual(e2, ""))) || (n <= 2)) {
				return e2
			} else {
				e3 := xavAmirCheckArgReg(2, fpm, dm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx)
				if ((!(alEqual(e3, ""))) || (n <= 3)) {
					return e3
				} else {
					e4 := xavAmirCheckArgReg(1, fpm, dm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx)
					if ((!(alEqual(e4, ""))) || (n <= 4)) {
						return e4
					} else {
						e5 := xavAmirCheckArgReg(8, fpm, dm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx)
						if ((!(alEqual(e5, ""))) || (n <= 5)) {
							return e5
						} else {
							return xavAmirCheckArgReg(9, fpm, dm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx)
						}
					}
				}
			}
		}
	}
}

// Check closure-call argument registers `(7, 6, 2, 10)` in exact order with zero list allocation.
// local
func xavAmirCheckCloRegs(fpm XaiFpMap, dm int64, tgt any, allowFrameR int64, fnName string, idx int64) string {
	e := xavAmirCheckSysvN(3, fpm, dm, tgt, allowFrameR, -1, -1, fnName, idx)
	if (!(alEqual(e, ""))) {
		return e
	} else {
		return xavAmirCheckArgReg(10, fpm, dm, tgt, allowFrameR, -1, -1, fnName, idx)
	}
}

// Check `rt_tail_guard` argument registers `(7, 6, 2, 1, 8, 9, 10, 0, 11)` in exact order with zero list allocation.
// local
func xavAmirCheckTgRegs(fpm XaiFpMap, dm int64, tgt any, fnName string, idx int64) string {
	e := xavAmirCheckSysvN(6, fpm, dm, tgt, -1, 11, -1, fnName, idx)
	if (!(alEqual(e, ""))) {
		return e
	} else {
		e7 := xavAmirCheckArgReg(10, fpm, dm, tgt, -1, 11, -1, fnName, idx)
		if (!(alEqual(e7, ""))) {
			return e7
		} else {
			e8 := xavAmirCheckArgReg(0, fpm, dm, tgt, -1, 11, -1, fnName, idx)
			if (!(alEqual(e8, ""))) {
				return e8
			} else {
				return xavAmirCheckArgReg(11, fpm, dm, tgt, -1, 11, -1, fnName, idx)
			}
		}
	}
}

// Exact fixed arity for `rt_b_*` helpers (low char buckets 'a'..'i', mirroring `xa-be-x64-rt-fixed-arity-b-lo`).
// local
func xavAmirRtArityBLo(nm string, c5 int64) int64 {
	__xar_case_k := c5
	switch __xar_case_k {
	case 97:
		if alEqual(nm, "rt_b_assoc") {
			return 2
		} else if alEqual(nm, "rt_b_append_file") {
			return 2
		} else if alEqual(nm, "rt_b_at") {
			return 2
		} else {
			return -1
		}
	case 98:
		if (alEqual(nm, "rt_b_bytes_byte") ||
			alEqual(nm, "rt_b_bytes_u32") ||
			alEqual(nm, "rt_b_bytes_u64") ||
			alEqual(nm, "rt_b_bytes_concat") ||
			alEqual(nm, "rt_b_bits_to_f64") ||
			alEqual(nm, "rt_b_bytes_ascii_upcase") ||
			alEqual(nm, "rt_b_bytes_ascii_downcase") ||
			alEqual(nm, "rt_b_bytes_keccak_f1600") ||
			alEqual(nm, "rt_b_bytes_sha512") ||
			alEqual(nm, "rt_b_bytes_sha384")) {
			return 1
		} else if (alEqual(nm, "rt_b_bytes_u32_at") ||
			alEqual(nm, "rt_b_bytes_u64_at") ||
			alEqual(nm, "rt_b_bytes_i64_at") ||
			alEqual(nm, "rt_b_bytes_u16_at") ||
			alEqual(nm, "rt_b_bytes_u56_at") ||
			alEqual(nm, "rt_b_bytes_u16be_at") ||
			alEqual(nm, "rt_b_bytes_u32be_at") ||
			alEqual(nm, "rt_b_bytes_f64_at") ||
			alEqual(nm, "rt_b_bytes_f32_at") ||
			alEqual(nm, "rt_b_bytes_f64be_at") ||
			alEqual(nm, "rt_b_bytes_skip_ws") ||
			alEqual(nm, "rt_b_bytes_find_non_ascii") ||
			alEqual(nm, "rt_b_bytes_scan_atom") ||
			alEqual(nm, "rt_b_bytes_aes128_ecb_block")) {
			return 2
		} else if (alEqual(nm, "rt_b_bytes_patch_u32") ||
			alEqual(nm, "rt_b_bytes_write_file") ||
			alEqual(nm, "rt_b_bytes_find_byte") ||
			alEqual(nm, "rt_b_bytes_find_json_special") ||
			alEqual(nm, "rt_b_bytes_skip_json_ws") ||
			alEqual(nm, "rt_b_bytes_from_tvec") ||
			alEqual(nm, "rt_b_bytes_to_i64_vec") ||
			alEqual(nm, "rt_b_bytes_to_f64_vec") ||
			alEqual(nm, "rt_b_bytes_to_i32_vec") ||
			alEqual(nm, "rt_b_bytes_to_f32_vec") ||
			alEqual(nm, "rt_b_bytes_crc32c") ||
			alEqual(nm, "rt_b_bytes_keccak_absorb")) {
			return 3
		} else if (alEqual(nm, "rt_b_bytes_find_byte_in") ||
			alEqual(nm, "rt_b_bytes_xxh32") ||
			alEqual(nm, "rt_b_bytes_xxh64") ||
			alEqual(nm, "rt_b_bytes_xxh64_low") ||
			alEqual(nm, "rt_b_bytes_aes128_gcm_seal") ||
			alEqual(nm, "rt_b_bytes_aes128_gcm_open") ||
			alEqual(nm, "rt_b_bytes_aes256_gcm_seal") ||
			alEqual(nm, "rt_b_bytes_aes256_gcm_open") ||
			alEqual(nm, "rt_b_bytes_chacha20_poly1305_seal") ||
			alEqual(nm, "rt_b_bytes_chacha20_poly1305_open") ||
			alEqual(nm, "rt_b_bytes_keccak_sponge")) {
			return 4
		} else {
			return -1
		}
	case 99:
		if alEqual(nm, "rt_b_cons") {
			return 2
		} else if alEqual(nm, "rt_b_char_code_at") {
			return 2
		} else if alEqual(nm, "rt_b_cli_args") {
			return 0
		} else if (alEqual(nm, "rt_b_car") ||
			alEqual(nm, "rt_b_cdr") ||
			alEqual(nm, "rt_b_cadr") ||
			alEqual(nm, "rt_b_cddr") ||
			alEqual(nm, "rt_b_caar") ||
			alEqual(nm, "rt_b_cdar") ||
			alEqual(nm, "rt_b_char_code")) {
			return 1
		} else if (alEqual(nm, "rt_b_crc32c_str") || alEqual(nm, "rt_b_crc32c_u8_vec")) {
			return 4
		} else {
			return -1
		}
	case 101:
		if (alEqual(nm, "rt_b_eq") || alEqual(nm, "rt_b_equal") || alEqual(nm, "rt_b_elt")) {
			return 2
		} else {
			return -1
		}
	case 102:
		if (alEqual(nm, "rt_b_functionp") ||
			alEqual(nm, "rt_b_futurep") ||
			alEqual(nm, "rt_b_fixnump") ||
			alEqual(nm, "rt_b_f64p") ||
			alEqual(nm, "rt_b_f64_vecp") ||
			alEqual(nm, "rt_b_f32_vecp") ||
			alEqual(nm, "rt_b_f64") ||
			alEqual(nm, "rt_b_f64_to_int") ||
			alEqual(nm, "rt_b_f64_to_str") ||
			alEqual(nm, "rt_b_f64_sqrt") ||
			alEqual(nm, "rt_b_format_sexp") ||
			alEqual(nm, "rt_b_format_program") ||
			alEqual(nm, "rt_b_force") ||
			alEqual(nm, "rt_b_future") ||
			alEqual(nm, "rt_b_f64_vec_from_list") ||
			alEqual(nm, "rt_b_f64_vec_len") ||
			alEqual(nm, "rt_b_f64_vec_sum") ||
			alEqual(nm, "rt_b_f64_vec_sum_u") ||
			alEqual(nm, "rt_b_f32_vec_from_list") ||
			alEqual(nm, "rt_b_f32_vec_len") ||
			alEqual(nm, "rt_b_f32_vec_sum") ||
			alEqual(nm, "rt_b_f64_to_bits")) {
			return 1
		} else if (alEqual(nm, "rt_b_f64_vec_axpy") ||
			alEqual(nm, "rt_b_f64_vec_set") ||
			alEqual(nm, "rt_b_f32_vec_set") ||
			alEqual(nm, "rt_b_f64_beam_sort") ||
			alEqual(nm, "rt_b_f64_vec_dot_sel") ||
			alEqual(nm, "rt_b_f64_vec_mul_add1")) {
			return 3
		} else if alTruthy(xavStrStartsWithP(nm, "rt_b_fd_")) {
			return xavAmirRtArityFd(nm)
		} else if (alEqual(nm, "rt_b_f64_beam_reset") || alEqual(nm, "rt_b_f64_vec_mask_dot")) {
			return 4
		} else if (alEqual(nm, "rt_b_f64_vec_filter_sel") ||
			alEqual(nm, "rt_b_f64_vec_scatter_add") ||
			alEqual(nm, "rt_b_f32_vec_dot_at")) {
			return 5
		} else if (alEqual(nm, "rt_b_f64_beam_merge") ||
			alEqual(nm, "rt_b_f64_vec_mask_filter") ||
			alEqual(nm, "rt_b_f64_vec_scatter_add2") ||
			alEqual(nm, "rt_b_f32_beam_search") ||
			alEqual(nm, "rt_b_f32_beam_step") ||
			alEqual(nm, "rt_b_f32_vec_dot_batch") ||
			alEqual(nm, "rt_b_f32_vec_dot_rows") ||
			alEqual(nm, "rt_b_f32_vec_rng_select")) {
			return 6
		} else if (alTruthy(xavStrStartsWithP(nm, "rt_b_fx")) ||
			alTruthy(xavStrStartsWithP(nm, "rt_b_f64_")) ||
			alTruthy(xavStrStartsWithP(nm, "rt_b_f32_"))) {
			return 2
		} else {
			return -1
		}
	case 103:
		if (alEqual(nm, "rt_b_gt") || alEqual(nm, "rt_b_ge") || alEqual(nm, "rt_b_get")) {
			return 2
		} else {
			return -1
		}
	case 104:
		if (alEqual(nm, "rt_b_hmac_sha256") || alEqual(nm, "rt_b_has")) {
			return 2
		} else {
			return -1
		}
	case 105:
		if (alEqual(nm, "rt_b_int") ||
			alEqual(nm, "rt_b_i64_vecp") ||
			alEqual(nm, "rt_b_i32_vecp") ||
			alEqual(nm, "rt_b_i64_vec_from_list") ||
			alEqual(nm, "rt_b_i64_vec_len") ||
			alEqual(nm, "rt_b_i64_vec_sum") ||
			alEqual(nm, "rt_b_i32_vec_from_list") ||
			alEqual(nm, "rt_b_i32_vec_len") ||
			alEqual(nm, "rt_b_i32_vec_sum")) {
			return 1
		} else if (alEqual(nm, "rt_b_i64_vec_set") || alEqual(nm, "rt_b_i32_vec_set")) {
			return 3
		} else if (alEqual(nm, "rt_b_i32_vec_filter_sel") ||
			alEqual(nm, "rt_b_i32_vec_hist") ||
			alEqual(nm, "rt_b_i64_vec_radix_part8") ||
			alEqual(nm, "rt_b_i64_vec_hash_sum") ||
			alEqual(nm, "rt_b_i64_vec_ntt")) {
			return 4
		} else if (alEqual(nm, "rt_b_i32_vec_mask_range") || alEqual(nm, "rt_b_i32_vec_filter_range")) {
			return 5
		} else if alEqual(nm, "rt_b_i32_vec_pack_cond") {
			return 6
		} else if (alTruthy(xavStrStartsWithP(nm, "rt_b_i64_vec_")) ||
			alTruthy(xavStrStartsWithP(nm, "rt_b_i32_vec_"))) {
			return 2
		} else {
			return -1
		}
	default:
		return -1
	}
}

// Exact SysV GPR arity (or -1) of the `rt_b_fd_*` file-descriptor and mmap helpers (`src/xa_air_rt_w1_fd.aln`,
// `src/xa_air_rt_w1_uring.aln`), so a call reads exactly its argument registers rather than all six.
// local
func xavAmirRtArityFd(nm string) int64 {
	if (alEqual(nm, "rt_b_fd_close") ||
		alEqual(nm, "rt_b_fd_size") ||
		alEqual(nm, "rt_b_fd_fdatasync") ||
		alEqual(nm, "rt_b_fd_fsync_dir") ||
		alEqual(nm, "rt_b_fd_munmap") ||
		alEqual(nm, "rt_b_fd_mmap_len")) {
		return 1
	} else if (alEqual(nm, "rt_b_fd_write_append") ||
		alEqual(nm, "rt_b_fd_ftruncate") ||
		alEqual(nm, "rt_b_fd_flock") ||
		alEqual(nm, "rt_b_fd_mmap_read_i64")) {
		return 2
	} else if (alEqual(nm, "rt_b_fd_open") ||
		alEqual(nm, "rt_b_fd_pread") ||
		alEqual(nm, "rt_b_fd_pwrite") ||
		alEqual(nm, "rt_b_fd_pread_u8") ||
		alEqual(nm, "rt_b_fd_fallocate") ||
		alEqual(nm, "rt_b_fd_fallocate_keep_size") ||
		alEqual(nm, "rt_b_fd_mmap_ro") ||
		alEqual(nm, "rt_b_fd_mmap_read_u8") ||
		alEqual(nm, "rt_b_fd_mmap_read_i64_vec") ||
		alEqual(nm, "rt_b_fd_mmap_read_f64_vec") ||
		alEqual(nm, "rt_b_fd_mmap_read_i32_vec") ||
		alEqual(nm, "rt_b_fd_mmap_read_f32_vec")) {
		return 3
	} else if alEqual(nm, "rt_b_fd_pwrite_u8") {
		return 5
	} else {
		return -1
	}
}

// Exact fixed arity for `rt_b_*` helpers (high char buckets 'l'..'x', mirroring `xa-be-x64-rt-fixed-arity-b-hi`).
// local
func xavAmirRtArityBHi(nm string, c5 int64) int64 {
	__xar_case_k := c5
	switch __xar_case_k {
	case 108:
		if (alEqual(nm, "rt_b_len") || alEqual(nm, "rt_b_length") || alEqual(nm, "rt_b_list_to_vec")) {
			return 1
		} else if (alEqual(nm, "rt_b_lt") || alEqual(nm, "rt_b_le")) {
			return 2
		} else {
			return -1
		}
	case 109:
		if alEqual(nm, "rt_b_make_map") {
			return 0
		} else if alEqual(nm, "rt_b_monotonic_ns") {
			return 0
		} else if (alEqual(nm, "rt_b_map_put") || alEqual(nm, "rt_b_map_fold")) {
			return 3
		} else if (alEqual(nm, "rt_b_mapp") ||
			alEqual(nm, "rt_b_map_len") ||
			alEqual(nm, "rt_b_map_keys") ||
			alEqual(nm, "rt_b_map_from_pairs") ||
			alEqual(nm, "rt_b_mmap_file") ||
			alEqual(nm, "rt_b_monitor")) {
			return 1
		} else if (alEqual(nm, "rt_b_map_get") ||
			alEqual(nm, "rt_b_map_has") ||
			alEqual(nm, "rt_b_map_del") ||
			alEqual(nm, "rt_b_map_get_raw") ||
			alEqual(nm, "rt_b_map_has_raw") ||
			alEqual(nm, "rt_b_map_get_sym_raw") ||
			alEqual(nm, "rt_b_map_has_sym_raw") ||
			alEqual(nm, "rt_b_map_merge") ||
			alEqual(nm, "rt_b_member") ||
			alEqual(nm, "rt_b_make_pid")) {
			return 2
		} else {
			return -1
		}
	case 110:
		if alEqual(nm, "rt_b_nth") {
			return 2
		} else if (alEqual(nm, "rt_b_null") ||
			alEqual(nm, "rt_b_not") ||
			alEqual(nm, "rt_b_numberp") ||
			alEqual(nm, "rt_b_number_to_string")) {
			return 1
		} else if (alEqual(nm, "rt_b_num_eq") || alEqual(nm, "rt_b_node_listen")) {
			return 2
		} else if alEqual(nm, "rt_b_node_connect") {
			return 3
		} else {
			return -1
		}
	case 112:
		if alEqual(nm, "rt_b_pvec_new") {
			return 0
		} else if alEqual(nm, "rt_b_put") {
			return 3
		} else if alEqual(nm, "rt_b_pfold") {
			return 4
		} else if (alEqual(nm, "rt_b_pairp") ||
			alEqual(nm, "rt_b_pidp") ||
			alEqual(nm, "rt_b_parse_lisp") ||
			alEqual(nm, "rt_b_par_run") ||
			alEqual(nm, "rt_b_proc_spawn") ||
			alEqual(nm, "rt_b_proc_read_line") ||
			alEqual(nm, "rt_b_proc_wait") ||
			alEqual(nm, "rt_b_pvecp") ||
			alEqual(nm, "rt_b_pvec_len")) {
			return 1
		} else if (alEqual(nm, "rt_b_pmap") ||
			alEqual(nm, "rt_b_pmap_vec") ||
			alEqual(nm, "rt_b_proc_write") ||
			alEqual(nm, "rt_b_pvec_ref") ||
			alEqual(nm, "rt_b_pvec_push")) {
			return 2
		} else {
			return -1
		}
	case 114:
		if (alEqual(nm, "rt_b_read_line") ||
			alEqual(nm, "rt_b_recv") ||
			alEqual(nm, "rt_b_recv_stash_take")) {
			return 0
		} else if (alEqual(nm, "rt_b_reverse") ||
			alEqual(nm, "rt_b_read_file") ||
			alEqual(nm, "rt_b_recv_timeout") ||
			alEqual(nm, "rt_b_recv_deadline") ||
			alEqual(nm, "rt_b_recv_mbox_raw") ||
			alEqual(nm, "rt_b_recv_stash_put")) {
			return 1
		} else {
			return -1
		}
	case 115:
		if (alEqual(nm, "rt_b_sys_argv") ||
			alEqual(nm, "rt_b_sys_time_ns") ||
			alEqual(nm, "rt_b_sys_getcwd") ||
			alEqual(nm, "rt_b_self")) {
			return 0
		} else if alEqual(nm, "rt_b_sys_fd_write_bytes") {
			return 4
		} else if alEqual(nm, "rt_b_strbuf_push_slice") {
			return 4
		} else if (alEqual(nm, "rt_b_substring") ||
			alEqual(nm, "rt_b_string_eq_at") ||
			alEqual(nm, "rt_b_string_find") ||
			alEqual(nm, "rt_b_slice") ||
			alEqual(nm, "rt_b_shm_ring_call") ||
			alEqual(nm, "rt_b_sys_fd_read_ptr") ||
			alEqual(nm, "rt_b_sys_fd_read_exact_ptr") ||
			alEqual(nm, "rt_b_sys_fd_write_ptr") ||
			alEqual(nm, "rt_b_strbuf_push_backref")) {
			return 3
		} else if (alEqual(nm, "rt_b_string_ref") ||
			alEqual(nm, "rt_b_string_join") ||
			alEqual(nm, "rt_b_spawn") ||
			alEqual(nm, "rt_b_send") ||
			alEqual(nm, "rt_b_sys_rename") ||
			alEqual(nm, "rt_b_sys_exec") ||
			alEqual(nm, "rt_b_sys_fd_read_bytes") ||
			alEqual(nm, "rt_b_slice_ref") ||
			alEqual(nm, "rt_b_slice_eq") ||
			alTruthy(xavStrStartsWithP(nm, "rt_b_strbuf_push_"))) {
			return 2
		} else if (alEqual(nm, "rt_b_symbolp") ||
			alEqual(nm, "rt_b_stringp") ||
			alEqual(nm, "rt_b_slicep") ||
			alEqual(nm, "rt_b_strbufp") ||
			alEqual(nm, "rt_b_string_length") ||
			alEqual(nm, "rt_b_slice_len") ||
			alEqual(nm, "rt_b_str") ||
			alEqual(nm, "rt_b_sym") ||
			alEqual(nm, "rt_b_string_downcase") ||
			alEqual(nm, "rt_b_string_to_symbol") ||
			alEqual(nm, "rt_b_symbol_to_string") ||
			alEqual(nm, "rt_b_string_to_number") ||
			alEqual(nm, "rt_b_sha256") ||
			alEqual(nm, "rt_b_sys_stat") ||
			alEqual(nm, "rt_b_sys_lstat") ||
			alEqual(nm, "rt_b_sys_readlink") ||
			alEqual(nm, "rt_b_sys_mkdir") ||
			alEqual(nm, "rt_b_sys_unlink") ||
			alEqual(nm, "rt_b_sys_readdir") ||
			alEqual(nm, "rt_b_slice_to_string") ||
			alEqual(nm, "rt_b_slice_to_symbol") ||
			alEqual(nm, "rt_b_shm_ring_attach") ||
			alEqual(nm, "rt_b_shm_ring_close") ||
			alEqual(nm, "rt_b_strbuf_new") ||
			alEqual(nm, "rt_b_sys_random_bytes") ||
			alEqual(nm, "rt_b_strbuf_len") ||
			alEqual(nm, "rt_b_strbuf_to_str") ||
			alEqual(nm, "rt_b_strbuf_clear")) {
			return 1
		} else {
			return -1
		}
	case 117:
		if alEqual(nm, "rt_b_uring_probe") {
			return 0
		} else if (alEqual(nm, "rt_b_uring_open") || alEqual(nm, "rt_b_uring_close")) {
			return 1
		} else if (alEqual(nm, "rt_b_uring_batch_pwrite_sync") || alEqual(nm, "rt_b_uring_ring_pread_u8")) {
			return 4
		} else if alEqual(nm, "rt_b_uring_ring_pwrite_sync") {
			return 5
		} else if (alEqual(nm, "rt_b_unix_read_line_bounded") ||
			alEqual(nm, "rt_b_unix_write_bounded") ||
			alEqual(nm, "rt_b_u8_vec_set") ||
			alEqual(nm, "rt_b_u8_vec_find") ||
			alEqual(nm, "rt_b_u8_vec_copy_str") ||
			alEqual(nm, "rt_b_uring_batch_pread_u8")) {
			return 3
		} else if (alEqual(nm, "rt_b_unix_write") ||
			alEqual(nm, "rt_b_u8_vec_make") ||
			alEqual(nm, "rt_b_u8_vec_ref")) {
			return 2
		} else if (alEqual(nm, "rt_b_unix_listen") ||
			alEqual(nm, "rt_b_unix_accept") ||
			alEqual(nm, "rt_b_unix_connect") ||
			alEqual(nm, "rt_b_unix_read_line") ||
			alEqual(nm, "rt_b_unix_close") ||
			alEqual(nm, "rt_b_u8_vecp") ||
			alEqual(nm, "rt_b_u8_vec_from_list") ||
			alEqual(nm, "rt_b_u8_vec_len") ||
			alEqual(nm, "rt_b_u8_vec_sum")) {
			return 1
		} else if (alEqual(nm, "rt_b_u8_vec_adc_rows") || alEqual(nm, "rt_b_u8_vec_hamming_rows")) {
			return 6
		} else {
			return -1
		}
	case 118:
		if (alEqual(nm, "rt_b_vec_ref") || alEqual(nm, "rt_b_vec_make")) {
			return 2
		} else if alEqual(nm, "rt_b_vec_set") {
			return 3
		} else if (alEqual(nm, "rt_b_vecp") || alEqual(nm, "rt_b_vec_len")) {
			return 1
		} else {
			return -1
		}
	case 119:
		if alEqual(nm, "rt_b_write_stdout") {
			return 1
		} else if (alEqual(nm, "rt_b_write_file") || alEqual(nm, "rt_b_write_elf_raw")) {
			return 2
		} else {
			return -1
		}
	case 120:
		if alEqual(nm, "rt_b_xa_try") {
			return 1
		} else if alEqual(nm, "rt_b_xa_jit_call") {
			return 3
		} else {
			return -1
		}
	default:
		return -1
	}
}

// Exact SysV GPR arity (`0..6`, or `-1` if unknown) for Tier A `rt_ffi_*` helpers (matches `src/xa_air_rt_pal_ffi.aln`
// and `src/xa_comp_mac.aln`; `rt_ffi_box_f64` takes its `f64` argument in `xmm0`, so its GPR arity is 0).
// local
func xavAmirRtArityFfi(nm string) int64 {
	if (alLen(nm) < 9) {
		return -1
	} else {
		__xar_case_k := alAt(nm, 7)
		switch __xar_case_k {
		case 97:
			if alEqual(nm, "rt_ffi_alloc_buf") {
				return 1
			} else {
				return -1
			}
		case 98:
			if alEqual(nm, "rt_ffi_box_f64") {
				return 0
			} else if (alEqual(nm, "rt_ffi_bool_to_val") || alEqual(nm, "rt_ffi_bmi2_probe")) {
				return 1
			} else {
				return -1
			}
		case 99:
			if (alEqual(nm, "rt_ffi_cleanup_pop_one") || alEqual(nm, "rt_ffi_clear_last_err")) {
				return 0
			} else if (alEqual(nm, "rt_ffi_cleanup_unwind") || alEqual(nm, "rt_ffi_cstr_to_val")) {
				return 1
			} else if alEqual(nm, "rt_ffi_copy_at") {
				return 5
			} else {
				return -1
			}
		case 102:
			if alEqual(nm, "rt_ffi_free_buf") {
				return 2
			} else if (alEqual(nm, "rt_ffi_f64_dot_norm_ptr") ||
				alEqual(nm, "rt_ffi_f64_dot_ptr") ||
				alEqual(nm, "rt_ffi_find_json_special")) {
				return 3
			} else {
				return -1
			}
		case 105:
			if alEqual(nm, "rt_ffi_i64_to_val") {
				return 1
			} else {
				return -1
			}
		case 108:
			if (alEqual(nm, "rt_ffi_leb128_dec_bmi2") || alEqual(nm, "rt_ffi_leb128_enc_bmi2")) {
				return 5
			} else {
				return -1
			}
		case 109:
			if (alEqual(nm, "rt_ffi_memcpy") || alEqual(nm, "rt_ffi_memset")) {
				return 3
			} else if alEqual(nm, "rt_ffi_memeq") {
				return 5
			} else {
				return -1
			}
		case 110:
			if alEqual(nm, "rt_ffi_null_ptr") {
				return 0
			} else {
				return -1
			}
		case 112:
			if alEqual(nm, "rt_ffi_ptr_null_p") {
				return 1
			} else if alEqual(nm, "rt_ffi_ptr_add") {
				return 2
			} else if (alEqual(nm, "rt_ffi_parse_f64_to") || alEqual(nm, "rt_ffi_parse_i64_to")) {
				return 5
			} else {
				return -1
			}
		case 114:
			if (alEqual(nm, "rt_ffi_read_bytes") ||
				alEqual(nm, "rt_ffi_read_cstr") ||
				alEqual(nm, "rt_ffi_read_f64") ||
				alEqual(nm, "rt_ffi_read_f64_vec") ||
				alEqual(nm, "rt_ffi_read_i32") ||
				alEqual(nm, "rt_ffi_read_i64") ||
				alEqual(nm, "rt_ffi_read_i64_fx") ||
				alEqual(nm, "rt_ffi_read_i64_vec") ||
				alEqual(nm, "rt_ffi_read_str") ||
				alEqual(nm, "rt_ffi_read_u32") ||
				alEqual(nm, "rt_ffi_read_u8")) {
				return 2
			} else if alEqual(nm, "rt_ffi_read_f64_vec_into") {
				return 3
			} else if (alEqual(nm, "rt_ffi_read_leb128_to") ||
				alEqual(nm, "rt_ffi_read_zigzag_array") ||
				alEqual(nm, "rt_ffi_read_zigzag_to")) {
				return 5
			} else {
				return -1
			}
		case 115:
			if alEqual(nm, "rt_ffi_state_get") {
				return 0
			} else if (alEqual(nm, "rt_ffi_secret_alloc") ||
				alEqual(nm, "rt_ffi_set_last_err_val") ||
				alEqual(nm, "rt_ffi_state_set")) {
				return 1
			} else if alEqual(nm, "rt_ffi_set_last_err") {
				return 2
			} else if (alEqual(nm, "rt_ffi_skip_json_ws") || alEqual(nm, "rt_ffi_span_eq")) {
				return 3
			} else if alEqual(nm, "rt_ffi_scan_copy_json_str") {
				return 6
			} else {
				return -1
			}
		case 117:
			if alEqual(nm, "rt_ffi_u64_to_val") {
				return 1
			} else {
				return -1
			}
		case 118:
			if (alEqual(nm, "rt_ffi_val_to_bool") ||
				alEqual(nm, "rt_ffi_val_to_cstr_buf") ||
				alEqual(nm, "rt_ffi_val_to_f32") ||
				alEqual(nm, "rt_ffi_val_to_f64") ||
				alEqual(nm, "rt_ffi_val_to_i32") ||
				alEqual(nm, "rt_ffi_val_to_i64") ||
				alEqual(nm, "rt_ffi_val_to_u32") ||
				alEqual(nm, "rt_ffi_val_to_u64")) {
				return 1
			} else {
				return -1
			}
		case 119:
			if (alEqual(nm, "rt_ffi_write_bytes") ||
				alEqual(nm, "rt_ffi_write_f64") ||
				alEqual(nm, "rt_ffi_write_f64_vec") ||
				alEqual(nm, "rt_ffi_write_i32") ||
				alEqual(nm, "rt_ffi_write_i64") ||
				alEqual(nm, "rt_ffi_write_i64_vec") ||
				alEqual(nm, "rt_ffi_write_u8")) {
				return 3
			} else if (alEqual(nm, "rt_ffi_write_leb128") || alEqual(nm, "rt_ffi_write_zigzag")) {
				return 4
			} else if (alEqual(nm, "rt_ffi_write_zigzag_array") || alEqual(nm, "rt_ffi_write_zigzag_from")) {
				return 5
			} else {
				return -1
			}
		case 122:
			if alEqual(nm, "rt_ffi_zeroize") {
				return 2
			} else {
				return -1
			}
		default:
			return -1
		}
	}
}

// Exact SysV GPR arity (`0..5`, or `-1` if unknown) for Tier A `rt_acr_*` helpers.
// local
func xavAmirRtArityAcr(nm string) int64 {
	if (alLen(nm) < 9) {
		return -1
	} else if alTruthy(stringEqAt(nm, 7, "io_")) {
		if (alEqual(nm, "rt_acr_io_read_line") || alEqual(nm, "rt_acr_io_sys_getcwd")) {
			return 0
		} else if (alEqual(nm, "rt_acr_io_proc_read_line") ||
			alEqual(nm, "rt_acr_io_proc_spawn") ||
			alEqual(nm, "rt_acr_io_proc_wait") ||
			alEqual(nm, "rt_acr_io_read_file") ||
			alEqual(nm, "rt_acr_io_sys_lstat") ||
			alEqual(nm, "rt_acr_io_sys_mkdir") ||
			alEqual(nm, "rt_acr_io_sys_readdir") ||
			alEqual(nm, "rt_acr_io_sys_readlink") ||
			alEqual(nm, "rt_acr_io_sys_stat") ||
			alEqual(nm, "rt_acr_io_sys_unlink")) {
			return 1
		} else if (alEqual(nm, "rt_acr_io_append_file") ||
			alEqual(nm, "rt_acr_io_proc_write") ||
			alEqual(nm, "rt_acr_io_sys_exec") ||
			alEqual(nm, "rt_acr_io_sys_rename") ||
			alEqual(nm, "rt_acr_io_write_file")) {
			return 2
		} else if (alEqual(nm, "rt_acr_io_bytes_write_file") || alEqual(nm, "rt_acr_io_shm_ring_call")) {
			return 3
		} else {
			return -1
		}
	} else if alTruthy(stringEqAt(nm, 7, "tcp")) {
		if (alEqual(nm, "rt_acr_tcp_close") ||
			alEqual(nm, "rt_acr_tcp_listen") ||
			alEqual(nm, "rt_acr_tcp_listen_reuseport") ||
			alEqual(nm, "rt_acr_tcp6_listen") ||
			alEqual(nm, "rt_acr_tcp6_listen_reuseport")) {
			return 1
		} else if alEqual(nm, "rt_acr_tcp_accept") {
			return 2
		} else if (alEqual(nm, "rt_acr_tcp_connect") ||
			alEqual(nm, "rt_acr_tcp6_connect") ||
			alEqual(nm, "rt_acr_tcp_read") ||
			alEqual(nm, "rt_acr_tcp_sendfile") ||
			alEqual(nm, "rt_acr_tcp_write")) {
			return 3
		} else if alEqual(nm, "rt_acr_tcp_owner_cas") {
			return 4
		} else {
			return -1
		}
	} else if alTruthy(stringEqAt(nm, 7, "udp_")) {
		if alEqual(nm, "rt_acr_udp_close") {
			return 1
		} else if (alEqual(nm, "rt_acr_udp_bind") || alEqual(nm, "rt_acr_udp_set_gro")) {
			return 2
		} else if (alEqual(nm, "rt_acr_udp_recv_from") || alEqual(nm, "rt_acr_udp_recv_gro")) {
			return 3
		} else if (alEqual(nm, "rt_acr_udp_recv_batch") || alEqual(nm, "rt_acr_udp_gro_split")) {
			return 4
		} else if (alEqual(nm, "rt_acr_udp_send_batch") || alEqual(nm, "rt_acr_udp_send_to")) {
			return 5
		} else if alEqual(nm, "rt_acr_udp_send_gso") {
			return 6
		} else {
			return -1
		}
	} else if alTruthy(stringEqAt(nm, 7, "unix_")) {
		if (alEqual(nm, "rt_acr_unix_accept") ||
			alEqual(nm, "rt_acr_unix_close") ||
			alEqual(nm, "rt_acr_unix_connect") ||
			alEqual(nm, "rt_acr_unix_listen") ||
			alEqual(nm, "rt_acr_unix_read_line")) {
			return 1
		} else if alEqual(nm, "rt_acr_unix_write") {
			return 2
		} else if (alEqual(nm, "rt_acr_unix_read_line_bounded") || alEqual(nm, "rt_acr_unix_write_bounded")) {
			return 3
		} else {
			return -1
		}
	} else if (alEqual(nm, "rt_acr_poll") || alEqual(nm, "rt_acr_recv") || alEqual(nm, "rt_acr_self")) {
		return 0
	} else if (alEqual(nm, "rt_acr_demonitor") ||
		alEqual(nm, "rt_acr_force") ||
		alEqual(nm, "rt_acr_future") ||
		alEqual(nm, "rt_acr_link") ||
		alEqual(nm, "rt_acr_monitor") ||
		alEqual(nm, "rt_acr_monotonic_ns") ||
		alEqual(nm, "rt_acr_par_run") ||
		alEqual(nm, "rt_acr_pid_alive") ||
		alEqual(nm, "rt_acr_recv_f64_vec") ||
		alEqual(nm, "rt_acr_recv_i64_vec") ||
		alEqual(nm, "rt_acr_recv_mbox_raw") ||
		alEqual(nm, "rt_acr_recv_timeout") ||
		alEqual(nm, "rt_acr_trap_exit") ||
		alEqual(nm, "rt_acr_unlink")) {
		return 1
	} else if (alEqual(nm, "rt_acr_exit_signal") ||
		alEqual(nm, "rt_acr_node_listen") ||
		alEqual(nm, "rt_acr_pmap") ||
		alEqual(nm, "rt_acr_pmap_vec") ||
		alEqual(nm, "rt_acr_send") ||
		alEqual(nm, "rt_acr_send_move") ||
		alEqual(nm, "rt_acr_spawn")) {
		return 2
	} else if (alEqual(nm, "rt_acr_epoll_wait_fd") || alEqual(nm, "rt_acr_node_connect")) {
		return 3
	} else if alEqual(nm, "rt_acr_pfold") {
		return 4
	} else {
		return -1
	}
}

// Return the fixed SysV argument count (`0..6`) for an `rt_*` target (using exact arity tables to avoid
// false positives on dead scratch registers left by `h.catch.enter` or prior operations).
// local
func xavAmirRtArity(tgt string) int64 {
	if alTruthy(xavTrapLabelP(tgt)) {
		return 0
	} else if ((alLen(tgt) >= 6) && alTruthy(stringEqAt(tgt, 0, "rt_b_"))) {
		c5 := alAt(tgt, 5)
		ar := func() any { if (c5 < 108) { return xavAmirRtArityBLo(tgt, c5) }; return xavAmirRtArityBHi(tgt, c5) }()
		if (ar >= 0) {
			return ar
		} else {
			return 6
		}
	} else if ((alLen(tgt) >= 9) && alTruthy(stringEqAt(tgt, 0, "rt_ffi_"))) {
		ar := xavAmirRtArityFfi(tgt)
		if (ar >= 0) {
			return ar
		} else {
			return 6
		}
	} else if ((alLen(tgt) >= 9) && alTruthy(stringEqAt(tgt, 0, "rt_acr_"))) {
		ar := xavAmirRtArityAcr(tgt)
		if (ar >= 0) {
			return ar
		} else {
			return 6
		}
	} else if ((alLen(tgt) >= 9) && alTruthy(stringEqAt(tgt, 0, "rt_fbip_"))) {
		if ((alLen(tgt) >= 13) && alTruthy(stringEqAt(tgt, 8, "ffi_"))) {
			ar := xavAmirRtArityFfi(alCat("rt_", alSub(tgt, 8, alLen(tgt))))
			if (ar >= 0) {
				return ar
			} else {
				return 6
			}
		} else {
			bn := alCat("rt_b_", alSub(tgt, 8, alLen(tgt)))
			c5 := alAt(bn, 5)
			ar := func() any { if (c5 < 108) { return xavAmirRtArityBLo(bn, c5) }; return xavAmirRtArityBHi(bn, c5) }()
			if (ar >= 0) {
				return ar
			} else {
				return 6
			}
		}
	} else if (alEqual(tgt, "rt_arena_enter") ||
		alEqual(tgt, "rt_arena_exit_mv") ||
		alEqual(tgt, "rt_f64_box") ||
		alEqual(tgt, "rt_f64_box_slow") ||
		alEqual(tgt, "rt_f64_to_str_raw") ||
		alEqual(tgt, "rt_sandbox_tick") ||
		alEqual(tgt, "rt_freeze_const_globals") ||
		alEqual(tgt, "rt_gc_entry") ||
		alEqual(tgt, "rt_prim_oob") ||
		alEqual(tgt, "rt_prim_oob_val")) {
		return 0
	} else if (alEqual(tgt, "rt_alloc") ||
		alEqual(tgt, "rt_alloc_slow") ||
		alEqual(tgt, "rt_arena_exit") ||
		alEqual(tgt, "rt_unwind_return") ||
		alEqual(tgt, "rt_bad_ret") ||
		alEqual(tgt, "rt_fatal_str") ||
		alEqual(tgt, "rt_w1d_in_nursery") ||
		alEqual(tgt, "rt_w1d_vec_writable") ||
		alEqual(tgt, "rt_w1d_strbuf_writable") ||
		alEqual(tgt, "rt_f64_unbox") ||
		alEqual(tgt, "rt_i64_to_val") ||
		alEqual(tgt, "rt_u64_to_val") ||
		alEqual(tgt, "rt_val_to_i64") ||
		alEqual(tgt, "rt_val_to_raw_i64") ||
		alEqual(tgt, "rt_neg") ||
		alEqual(tgt, "rt_fbip_reverse") ||
		alEqual(tgt, "rt_sb_longjmp") ||
		alEqual(tgt, "rt_aead_hw_probe") ||
		alEqual(tgt, "rt_aead_aes128_ecb_hw") ||
		alEqual(tgt, "rt_aead_aes128_gcm_hw") ||
		alEqual(tgt, "rt_aead_aes256_gcm_hw") ||
		alEqual(tgt, "rt_aead_chacha20_avx2")) {
		return 1
	} else if (alEqual(tgt, "rt_add2") ||
		alEqual(tgt, "rt_add2_fold") ||
		alEqual(tgt, "rt_sub2") ||
		alEqual(tgt, "rt_sub2_fold") ||
		alEqual(tgt, "rt_mul2") ||
		alEqual(tgt, "rt_mul2_fold") ||
		alEqual(tgt, "rt_div2") ||
		alEqual(tgt, "rt_mod2") ||
		alEqual(tgt, "rt_cmp") ||
		alEqual(tgt, "rt_cmp_i") ||
		alEqual(tgt, "rt_equal_bool") ||
		alEqual(tgt, "rt_str_append2") ||
		alEqual(tgt, "rt_rem_slot") ||
		alEqual(tgt, "rt_f64_both") ||
		alEqual(tgt, "rt_arena_unwind_to_depth") ||
		alEqual(tgt, "rt_cstr_to_num") ||
		alEqual(tgt, "rt_vref_f64s") ||
		alEqual(tgt, "rt_vref_i64s") ||
		alEqual(tgt, "rt_fbip_f64_beam_pop")) {
		return 2
	} else if (alEqual(tgt, "rt_slice_chk") ||
		alEqual(tgt, "rt_str_range_to_str") ||
		alEqual(tgt, "rt_str_range_to_sym") ||
		alEqual(tgt, "rt_crc32c_hw") ||
		alEqual(tgt, "rt_sha256_blocks_shani")) {
		return 3
	} else if (alEqual(tgt, "rt_map_get_str_range") ||
		alEqual(tgt, "rt_str_range_eq") ||
		alEqual(tgt, "rt_clone_thread")) {
		return 4
	} else {
		return 6
	}
}

// Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer, TC-pointer or call-clobbered dead targets
// (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
// local
func xavAmirCheckIndTgt(treg int64, fpm XaiFpMap, dm int64, fnName string, idx int64) string {
	if ((alLen(fpm) == 0) && (dm == 0)) {
		return ""
	} else if alHas(fpm, alWrap((treg + 16))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden indirect transfer to thread-context pointer in ", xavRegName(treg))
	} else if alHas(fpm, treg) {
		return alCat(fnName, "@", alStr(idx), ": forbidden indirect transfer to frame pointer in ", xavRegName(treg))
	} else if (!((dm & xavBitm(treg)) == 0)) {
		return alCat(fnName, "@", alStr(idx), ": forbidden indirect transfer to call-clobbered register ", xavRegName(treg))
	} else {
		return ""
	}
}

// Proven `count - 1` bound of the staged-array count register `r` is positive (the base register may be read),
// from the separate unsigned upper bounds `(ubnds, um)` of `st`.
// local
func xavAmirStagedCntPosP(st XaiAmirSt, r int64) bool {
	return ((!((alAt(st, 12) & xavBitm(r)) == 0)) && (alGet(alAt(st, 11), r) > 1))
}

// Live-on-entry GPR mask of a direct user callee `tgt` from the inter-procedural `fn-amasks` table (rt-tbls slot 7):
// a function of the dump has its computed mask, any other callee (another unit, never verified here) every GPR but
// rsp/rbp/r12/r13 (53199, fail closed).
// local
func xavAmirUserCalleeMask(tgt any, rtTbls []any) int64 {
	amap := func() any { if (xavListLen(rtTbls) >= 8) { return nth(7, rtTbls) }; return nil }()
	if ((!(amap == nil)) && alHas(amap, tgt)) {
		return alNarrow[int64](alGet(amap, tgt))
	} else {
		return 53199
	}
}

// Intra-procedural argument provenance check for direct `rt_*` calls/jumps, direct user calls/tail-jumps (against the
// callee's live-on-entry mask) and indirect `call-r`/`jmp-r`. Enforces TC, local-code-label, exact-label,
// frame-pointer and call-clobbered-dead rules (with audited exceptions for `rt_alloc_clo`, `rt_tail_guard`,
// `rt_call_clo` and variadic staged arrays, rt_b_error included: a trap label is exempt only after those).
func xavAmirCallProvErr(op int64, tgt any, st XaiAmirSt, rtTbls []any, fnName string, idx int64) string {
	fpm := alAt(st, 10)
	dm := xavCdDead(alAt(st, 13))
	clean := ((alLen(fpm) == 0) && (dm == 0))
	if ((op == 59) || (op == 60)) {
		if alTruthy(clean) {
			return ""
		} else if (!numberp(tgt)) {
			return xavAmirCheckSysvN(6, fpm, dm, nil, -1, -1, -1, fnName, idx)
		} else {
			te := xavAmirCheckIndTgt(tgt, fpm, dm, fnName, idx)
			if (!(alEqual(te, ""))) {
				return te
			} else {
				return xavAmirCheckSysvN(6, fpm, dm, nil, -1, tgt, -1, fnName, idx)
			}
		}
	} else if (!stringp(tgt)) {
		return ""
	} else if (!(alTruthy(stringEqAt(tgt, 0, "rt_")))) {
		if alTruthy(clean) {
			return ""
		} else {
			return xavAmirCheckMaskRegs(
				xavAmirUserCalleeMask(tgt, rtTbls),
				0,
				fpm,
				dm,
				tgt,
				-1,
				-1,
				-1,
				fnName,
				idx,
			)
		}
	} else if alEqual(tgt, "rt_arena_unwind_to") {
		return alCat(fnName, "@", alStr(idx), ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block")
	} else if alEqual(tgt, "rt_call_clo") {
		we := xavAmirStagedWindowErr(st, 6, 2, tgt, fnName, idx)
		if (!(alEqual(we, ""))) {
			return we
		} else if alTruthy(clean) {
			return ""
		} else {
			return xavAmirCheckCloRegs(
				fpm,
				dm,
				tgt,
				func() any { if alTruthy(xavAmirStagedCntPosP(st, 6)) { return 2 }; return -1 }(),
				fnName,
				idx,
			)
		}
	} else if alTruthy(xavRtVariadicNameP(tgt)) {
		we := xavAmirStagedWindowErr(st, 7, 6, tgt, fnName, idx)
		if (!(alEqual(we, ""))) {
			return we
		} else if alTruthy(clean) {
			return ""
		} else {
			return xavAmirCheckSysvN(
				2,
				fpm,
				dm,
				tgt,
				func() any { if alTruthy(xavAmirStagedCntPosP(st, 7)) { return 6 }; return -1 }(),
				-1,
				-1,
				fnName,
				idx,
			)
		}
	} else if alTruthy(xavTrapLabelP(tgt)) {
		return ""
	} else if alTruthy(clean) {
		return ""
	} else if alEqual(tgt, "rt_alloc_clo") {
		return xavAmirCheckSysvN(4, fpm, dm, tgt, -1, 7, -1, fnName, idx)
	} else if alEqual(tgt, "rt_tail_guard") {
		return xavAmirCheckTgRegs(fpm, dm, tgt, fnName, idx)
	} else if alEqual(tgt, "rt_tail_guard_chk") {
		e0 := xavAmirCheckArgReg(0, fpm, dm, tgt, -1, -1, -1, fnName, idx)
		if (!(alEqual(e0, ""))) {
			return e0
		} else {
			return xavAmirCheckArgReg(11, fpm, dm, tgt, -1, -1, -1, fnName, idx)
		}
	} else if alEqual(tgt, "rt_call_clo_vec") {
		return xavAmirCheckCloRegs(fpm, dm, tgt, -1, fnName, idx)
	} else {
		return xavAmirCheckSysvN(xavAmirRtArity(tgt), fpm, dm, tgt, -1, -1, -1, fnName, idx)
	}
}

// Check return registers at `ret` (`op 21`) so a callee cannot launder TC, frame, code-label or dead call-clobbered
// provenance back to its caller in `rax` (non-`$f64`) or in the multi-value registers published in state slot 13.
func xavAmirRetProvErr(st XaiAmirSt, fnName string, idx int64) string {
	fpm := alAt(st, 10)
	cd := alAt(st, 13)
	dm := xavCdDead(cd)
	if ((alLen(fpm) == 0) && (cd == 0)) {
		return ""
	} else {
		mvraw := xavCdMv(cd)
		mvk := (mvraw & 7)
		e0 := func() any { if alTruthy(xavStrEndsWithP(fnName, "$f64")) { return "" }; return xavAmirCheckArgReg(0, fpm, dm, "<return>", -1, -1, -1, fnName, idx) }()
		if (!(alEqual(e0, ""))) {
			return e0
		} else if (!((mvraw & 8) == 0)) {
			return alCat(fnName, "@", alStr(idx), ": call-clobbered register returned via published MV return")
		} else if (mvk < 2) {
			return ""
		} else {
			return xavAmirCheckMaskRegs(xavAmirMvNeedMask(mvk), 0, fpm, dm, "<mv-return>", -1, -1, -1, fnName, idx)
		}
	}
}

// GPR mask of the extra multi-value return registers a published count `k` makes the caller read: rdx for 2, rdx/rcx
// for 3, rdx/rcx/r8 for 4 or more (the remaining values live in the GC-scanned mv-roots).
func xavAmirMvNeedMask(k int64) int64 {
	if (k >= 4) {
		return 262
	} else if (k == 3) {
		return 6
	} else if (k == 2) {
		return 4
	} else {
		return 0
	}
}

// Call-clobbered dead-register mask (state slot 13) after one non-call instruction: overwriting a register clears its
// bit, a computation from a dead register propagates it, and a reload from a `'clob` frame spill sets it.
// local
func xavAmirClobDeadMask(ins []any, prevIns any, c0 int64, spill bool, rsp int64, framed bool, rslots XaiRslotsMap, fpm XaiFpMap, rmask int64, wmask int64) int64 {
	op := alHead(ins)
	notw := ((wmask ^ 65535) & 65535)
	if ((op == 2) && (!alTruthy(spill))) {
		return (c0 & notw)
	} else if (op == 2) {
		be := func() any { if alTruthy(framed) { return xavFpBaseEa(xavI2(ins), rsp, framed, fpm) }; return nil }()
		roff := func() any { if numberp(be) { return alWrap((alWrap((be + xavI3(ins))) + 8)) }; return 1 }()
		clobLd := (((roff & 7) == 0) && alEq(xavRsGet(rslots, roff), alSym("clob")))
		if alTruthy(clobLd) {
			return ((c0 & notw) | xavBitm(xavI1(ins)))
		} else {
			return (c0 & notw)
		}
	} else if (c0 == 0) {
		return 0
	} else if ((op == 9) || (op == 59) || (wmask == 0)) {
		return c0
	} else if ((op == 4) ||
		(op == 15) ||
		(op == 16) ||
		(op == 70) ||
		(op == 80) ||
		(op == 93) ||
		alTruthy(xavAmirSetccZextP(ins, prevIns)) ||
		(((op == 24) || (op == 27) || (op == 163)) && alEqual(xavI1(ins), xavI2(ins)))) {
		return (c0 & notw)
	} else if (op == 1) {
		if ((c0 & xavBitm(xavI2(ins))) == 0) {
			return (c0 & notw)
		} else {
			return ((c0 & notw) | xavBitm(xavI1(ins)))
		}
	} else if (op == 76) {
		if ((c0 & (xavBitm(xavI2(ins)) | xavBitm(xavI3(ins)))) == 0) {
			return c0
		} else {
			return (c0 | xavBitm(xavI2(ins)))
		}
	} else if (!((rmask & c0) == 0)) {
		return ((c0 & notw) | wmask)
	} else {
		return (c0 & notw)
	}
}

// Multi-value publication word (state slot 13, `count | 8*bad`) after one non-call instruction: `(71 216 r)` and
// `(150 216 imm)` set the count (from r's proven bound, else 4), `(71 224 r)` with r the caller's post-return rsp
// publishes it (bad when a needed register is dead, xav-amir-mv-need-mask), a later dead write into a needed register
// marks it bad, and `syscall` or `(150 224 0)` withdraws it.
// local
func xavAmirMvPubWord(ins []any, mv0 int64, c1 int64, rsp int64, framed bool, fpm XaiFpMap, ubnds XaiIntIntMap, um int64, wmask int64) int64 {
	op := alHead(ins)
	mv0k := (mv0 & 7)
	mv0bad := (mv0 & 8)
	pubP := ((op == 71) &&
		alEqual(xavI1(ins), 224) &&
		alEqual(xavFpBaseEa(xavI2(ins), rsp, framed, fpm), 8))
	chkK := func() any { if alTruthy(pubP) { return func() any { if (mv0k >= 2) { return mv0k }; return 4 }() }; return mv0k }()
	need := xavAmirMvNeedMask(chkK)
	badNow := func() any {
		if ((need > 0) &&
			((alTruthy(pubP) && (!((c1 & need) == 0))) || ((mv0k > 1) && (!((c1 & (wmask & need)) == 0))))) {
			return 8
		} else {
			return 0
		}
	}()
	if ((op == 71) && alEqual(xavI1(ins), 216)) {
		r := xavI2(ins)
		ub := func() any { if (alTruthy(fixnump(r)) && (r >= 0) && (r < 16) && (!((um & xavBitm(r)) == 0))) { return alGet(ubnds, r) }; return 0 }()
		return (func() any {
			if (ub <= 0) {
				return 4
			} else if (alWrap((ub - 1)) > 4) {
				return 4
			} else {
				return alWrap((ub - 1))
			}
		}() | mv0bad)
	} else if ((op == 150) && alEqual(xavI1(ins), 216)) {
		iv := xavI2(ins)
		return (func() any {
			if (!alTruthy(fixnump(iv))) {
				return 4
			} else if (iv <= 1) {
				return 0
			} else if (iv > 4) {
				return 4
			} else {
				return iv
			}
		}() | mv0bad)
	} else if alTruthy(pubP) {
		return (chkK | (mv0bad | badNow))
	} else if ((op == 53) || ((op == 150) && alEqual(xavI1(ins), 224) && alEqual(xavI2(ins), 0))) {
		return 0
	} else {
		return (mv0k | (mv0bad | badNow))
	}
}

// True when `ins` spills a call-clobbered dead register (mask `c0`) into an aligned frame slot at or below rbp-16,
// the store xav-amir-update-vkind tags `'clob` in rslots (and xav-amir-clob-dead-err allows).
func xavAmirClobSpillP(ins []any, c0 int64, rsp int64, framed bool, fpm XaiFpMap) bool {
	return ((alHead(ins) == 3) &&
		alTruthy(framed) &&
		(!(c0 == 0)) &&
		(!((c0 & xavBitm(xavI3(ins))) == 0)) &&
		alTruthy(func() any {
			be := xavFpBaseEa(xavI1(ins), rsp, framed, fpm)
			return alAnd(
				numberp(be),
				func() any {
					return func() any {
						roff := alWrap((alWrap((be + xavI2(ins))) + 8))
						return (((roff & 7) == 0) && (roff <= -16))
					}()
				},
			)
		}()))
}

// Advance the packed slot-13 word `cd` (xav-amir-mk-st: dead GPR mask, multi-value publication word, sticky
// `'clob`-spill bit) across one non-call instruction, returning `cd` itself when nothing changed (the common case).
func xavAmirClobDeadStep(ins []any, prevIns any, rsp int64, framed bool, rslots XaiRslotsMap, fpm XaiFpMap, cd int64, ubnds XaiIntIntMap, um int64, rmask int64, wmask int64) int64 {
	op := alHead(ins)
	if ((cd == 0) && (!((op == 71) || (op == 150)))) {
		return cd
	} else {
		c0 := xavCdDead(cd)
		spill := (!((cd & 1048576) == 0))
		c1 := func() any { if ((c0 == 0) && (!(alTruthy(spill) && (op == 2)))) { return 0 }; return xavAmirClobDeadMask(ins, prevIns, c0, spill, rsp, framed, rslots, fpm, rmask, wmask) }()
		mv0 := xavCdMv(cd)
		mv1 := func() any { if ((mv0 == 0) && (!((op == 71) || (op == 150)))) { return 0 }; return xavAmirMvPubWord(ins, mv0, c1, rsp, framed, fpm, ubnds, um, wmask) }()
		sp1 := func() any { if (alTruthy(spill) || ((!(c0 == 0)) && alTruthy(xavAmirClobSpillP(ins, c0, rsp, framed, fpm)))) { return 1048576 }; return 0 }()
		if ((c1 == c0) && (mv1 == mv0) && (sp1 == (cd & 1048576))) {
			return cd
		} else {
			return xavCdPack(c1, mv1, sp1)
		}
	}
}

// True when some 8-byte frame slot from `slot` (8-aligned) below the rbp-relative end `hi` is a `'clob` spill.
// local
func xavAmirClobSlotsP(rslots XaiRslotsMap, slot int64, hi int64) bool {
	if (slot >= hi) {
		return nil
	} else if alEq(xavRsGet(rslots, slot), alSym("clob")) {
		return true
	} else {
		return xavAmirClobSlotsP(rslots, alWrap((slot + 8)), hi)
	}
}

// True when some 8-byte frame slot overlapping the rbp-relative byte range `[roff, roff + w)` is a `'clob` spill.
// local
func xavAmirClobRangeP(rslots XaiRslotsMap, roff int64, w int64) bool {
	return xavAmirClobSlotsP(rslots, (roff & -8), alWrap((roff + w)))
}

// While some frame slot may hold a `'clob` spill (state slot 13 bit 20), only an aligned qword `mov` may touch it: a
// reload (`2`, which marks its destination dead) or a full overwrite (`3`, `142`). A partial, vector, atomic, SIB, `pop`
// or `rep movs` access, or a load through a frame address of unknown offset, could rebuild the dead value unmarked.
func xavAmirClobSlotErr(ins []any, mkind int64, base int64, disp int64, width int64, rsp int64, framed bool, fpm XaiFpMap, rslots XaiRslotsMap) string {
	op := alHead(ins)
	if (!alTruthy(framed)) {
		return ""
	} else if ((mkind == 6) || (mkind == 7)) {
		if ((xavFpBaseEa(base, rsp, framed, fpm) == nil) &&
			(xavFpBaseEa(
				func() any { if (mkind == 6) { return xavI3(ins) }; return xavI2(ins) }(),
				rsp,
				framed,
				fpm,
			) == nil)) {
			return ""
		} else {
			return "SIB access through a frame address while a call-clobbered spill is live"
		}
	} else if ((op == 54) || (op == 55)) {
		if ((xavFpBaseEa(6, rsp, framed, fpm) == nil) && (xavFpBaseEa(7, rsp, framed, fpm) == nil)) {
			return ""
		} else {
			return "rep movs over the frame while a call-clobbered spill is live"
		}
	} else if (op == 19) {
		if alTruthy(xavAmirClobRangeP(rslots, alWrap((rsp + 8)), 8)) {
			return "pop of a call-clobbered spill slot"
		} else {
			return ""
		}
	} else if ((mkind >= 1) && (mkind <= 5)) {
		be := xavFpBaseEa(base, rsp, framed, fpm)
		if alEq(be, alSym("raw")) {
			return "frame access of unknown offset while a call-clobbered spill is live"
		} else if (!numberp(be)) {
			return ""
		} else {
			roff := alWrap((alWrap((be + disp)) + 8))
			if (!(alTruthy(xavAmirClobRangeP(rslots, roff, width)))) {
				return ""
			} else if (((op == 2) || (op == 3) || (op == 142)) && (width == 8) && ((roff & 7) == 0)) {
				return ""
			} else {
				return "partial, vector or atomic access to a call-clobbered spill slot"
			}
		}
	} else {
		return ""
	}
}

// Reject a dangerous use of a call-clobbered dead register (mask `c0`, state slot 13): a memory access through it, an escape
// store (an aligned qword frame spill is allowed and tracked as `'clob`), an indirect branch, `rep movs` or `syscall`.
func xavAmirClobDeadErr(ins []any, mkind int64, base int64, rsp int64, framed bool, fpm XaiFpMap, c0 int64) string {
	if (c0 == 0) {
		return ""
	} else {
		op := alHead(ins)
		esc := xavAmirEscapeSrc(ins)
		frameSpillP := alAnd(
			(op == 3),
			func() any {
				return alAnd(
					framed,
					func() any {
						return func() any {
							be := xavFpBaseEa(xavI1(ins), rsp, framed, fpm)
							return alAnd(
								numberp(be),
								func() any {
									return func() any {
										roff := alWrap((alWrap((be + xavI2(ins))) + 8))
										return (((roff & 7) == 0) && (roff <= -16))
									}()
								},
							)
						}()
					},
				)
			},
		)
		if ((mkind >= 1) && (mkind <= 5) && (!((c0 & xavBitm(base)) == 0))) {
			return alCat("memory access through call-clobbered register ", xavRegName(base))
		} else if ((mkind == 6) && ((!((c0 & xavBitm(xavI2(ins))) == 0)) || (!((c0 & xavBitm(xavI3(ins))) == 0)))) {
			return "SIB load through call-clobbered register"
		} else if ((mkind == 7) && ((!((c0 & xavBitm(xavI1(ins))) == 0)) || (!((c0 & xavBitm(xavI2(ins))) == 0)))) {
			return "SIB store through call-clobbered register"
		} else if ((esc >= 0) && (!alTruthy(frameSpillP)) && (!((c0 & xavBitm(esc)) == 0))) {
			return alCat("call-clobbered register ", xavRegName(esc), " escapes register file")
		} else if (((op == 54) || (op == 55)) && (!((c0 & 194) == 0))) {
			return "rep movs through call-clobbered rcx/rsi/rdi"
		} else if ((op == 53) && (!((c0 & 1989) == 0))) {
			return "call-clobbered register passed to syscall"
		} else {
			return ""
		}
	}
}

// Check a rt_tail_guard transfer at `idx` of `imap`: every register its guarded tail callee may read on entry (the
// callee's live-on-entry mask when the same-block `lea-rip r11` names a user function, rax/rdi/rsi for the rt_b_apply
// and rt_b_funcall dispatchers, otherwise rax/r10 plus the closure arity proven by a `(2 r clo 12) (10 r K)` check, all
// six SysV arguments when unproven) must not be a call-clobbered dead register (r11 itself is checked as an argument).
func xavAmirTgClobErr(st XaiAmirSt, imap XaiInstVec, rtTbls []any, fnName string, idx int64) string {
	c0 := xavCdDead(alAt(st, 13))
	if (c0 == 0) {
		return ""
	} else {
		tgLbl := xavAmirTgTarget(imap, alWrap((idx - 1)), 12)
		m := func() any {
			if (alEqual(tgLbl, "rt_b_apply") || alEqual(tgLbl, "rt_b_funcall")) {
				return 193
			} else if (stringp(tgLbl) && (!(alTruthy(stringEqAt(tgLbl, 0, "rt_"))))) {
				return (1 | xavAmirUserCalleeMask(tgLbl, rtTbls))
			} else {
				return (1025 | xavAmirCloArityMask(imap, alWrap((idx - 1)), 11))
			}
		}()
		bad := (c0 & (m & 63487))
		if (bad == 0) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": call-clobbered register ", xavRegName(xavFirstBitLoop(bad, 0)), " forwarded through rt_tail_guard to ", func() any { if stringp(tgLbl) { return tgLbl }; return "<dynamic>" }())
		}
	}
}

