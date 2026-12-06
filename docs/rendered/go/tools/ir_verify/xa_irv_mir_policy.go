// [Alien pure view (go) | 28 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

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
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alValues(xs ...any) []any { return xs }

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

// Delete every unsigned upper bound key (40 + r) whose register bit is set in `mask`.
func xavUbndDelMaskLoop(fpm XaiFpMap, mask int64, r int64) XaiFpMap {
	if ((r >= 16) || (mask == 0)) {
		return fpm
	} else if ((!((mask & xavBit(r)) == 0)) && alHas(fpm, alWrap((40 + r)))) {
		return xavUbndDelMaskLoop(alDel(fpm, alWrap((40 + r))), mask, alWrap((r + 1)))
	} else {
		return xavUbndDelMaskLoop(fpm, mask, alWrap((r + 1)))
	}
}

// Clear all unsigned upper bounds (fpm keys 40..55), used on catch-handler entry edges.
func xavUbndClearAll(fpm XaiFpMap) XaiFpMap {
	return xavUbndDelMaskLoop(fpm, 65535, 0)
}

// Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`) to `min(old, u)`.
func xavUbndTighten(fpm XaiFpMap, r int64, u int64) XaiFpMap {
	if ((r < 0) || (r >= 16) || (u <= 0)) {
		return fpm
	} else {
		k := alWrap((40 + r))
		if alHas(fpm, k) {
			old := alGet(fpm, k)
			if (u < old) {
				return alPut(fpm, k, u)
			} else {
				return fpm
			}
		} else {
			return alPut(fpm, k, u)
		}
	}
}

// Compute `1 << sh` for `sh` in `1..31` (logical right shift upper-bound width for `shr-ri`).
// local
func xavUbndPow2(sh int64) int64 {
	return alWrap(alShl(1, sh))
}

// Advance per-GPR exclusive unsigned upper bounds (`fpm` keys `40..55`) across one MIR instruction.
// Opcodes verified against `src/xa_ir_asm.aln`: 1=mov-rr, 4=mov-ri, 10=cmp-ri, 13=test-ri (flag-only),
// 24=sub-rr, 27=xor-rr, 31=and-ri, 35=shr-ri (logical), 36=sar-ri (signed, clears), 141=movzx-rb,
// 163=xor-rr32. All other GPR writes clear via fail-closed `xav-gpr-write-superset`.
func xavUbndStepInst(ins []any, fpm XaiFpMap) XaiFpMap {
	op := alHead(ins)
	if ((op == 0) ||
		(op == 5) ||
		(op == 6) ||
		(op == 7) ||
		(op == 8) ||
		(op == 10) ||
		(op == 13) ||
		(op == 22) ||
		(op == 28) ||
		(op == 21) ||
		(op == 60)) {
		return fpm
	} else if (op == 4) {
		d := nth(1, ins)
		imm := nth(2, ins)
		if (numberp(imm) && (imm >= 0) && (imm <= 2147483646)) {
			return alPut(fpm, alWrap((40 + d)), alWrap((imm + 1)))
		} else {
			return xavUbndDelMaskLoop(fpm, xavBit(d), 0)
		}
	} else if (((op == 24) || (op == 27) || (op == 163)) && alEqual(nth(1, ins), nth(2, ins))) {
		return alPut(fpm, alWrap((40 + nth(1, ins))), 1)
	} else if (op == 1) {
		d := nth(1, ins)
		s := nth(2, ins)
		if alHas(fpm, alWrap((40 + s))) {
			return alPut(fpm, alWrap((40 + d)), alGet(fpm, alWrap((40 + s))))
		} else {
			return xavUbndDelMaskLoop(fpm, xavBit(d), 0)
		}
	} else if (op == 31) {
		d := nth(1, ins)
		m := nth(2, ins)
		if (numberp(m) && (m >= 0) && (m <= 2147483646)) {
			return alPut(fpm, alWrap((40 + d)), alWrap((m + 1)))
		} else {
			return xavUbndDelMaskLoop(fpm, xavBit(d), 0)
		}
	} else if (op == 35) {
		d := nth(1, ins)
		k := func() any { if numberp(nth(2, ins)) { return (nth(2, ins) & 63) }; return 0 }()
		if ((k >= 33) && (k <= 63)) {
			return alPut(fpm, alWrap((40 + d)), xavUbndPow2(alWrap((64 - k))))
		} else {
			return xavUbndDelMaskLoop(fpm, xavBit(d), 0)
		}
	} else if (op == 141) {
		return alPut(fpm, alWrap((40 + nth(1, ins))), 256)
	} else if ((op == 9) || (op == 59)) {
		return xavUbndDelMaskLoop(fpm, 4039, 0)
	} else if (op == 53) {
		return xavUbndDelMaskLoop(fpm, 4039, 0)
	} else {
		return xavUbndDelMaskLoop(fpm, xavGprWriteSuperset(ins), 0)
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
			numberp(nth(1, ins1)) &&
			(nth(1, ins1) >= 0) &&
			(nth(1, ins1) < 16) &&
			numberp(nth(2, ins1)) &&
			(nth(2, ins1) >= 0) &&
			(nth(2, ins1) <= 2147483646))) {
			return -1, -1, 0
		} else {
			r := nth(1, ins1)
			k := nth(2, ins1)
			cc := nth(1, ins0)
			tk := xavLblKey(nth(2, ins0))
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
			nfpm := xavUbndTighten(nth(10, st), r, u)
			return xavUbndMarkEdges(
				alTail(edges),
				tgtBlk,
				r,
				u,
				alCons(alCons(b, xavAmirMkSt(
					nth(0, st),
					nth(1, st),
					nth(2, st),
					nth(3, st),
					nth(4, st),
					nth(5, st),
					nth(6, st),
					nth(7, st),
					nth(8, st),
					nth(9, st),
					nfpm,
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
		if ((op == 44) && (nth(1, ins) == dstReg)) {
			if ((cur > s) && (xavListLen(ins) == 4)) {
				i2 := alAt(imap, alWrap((cur - 1)))
				if ((alHead(i2) == 15) &&
					(nth(1, i2) == nth(2, ins)) &&
					stringp(nth(2, i2)) &&
					alTruthy(xavAmirUserNsP(nth(2, i2), "xjtbl_"))) {
					return alValues(cur, nth(2, i2))
				} else {
					return alValues(-1, nil)
				}
			} else {
				return alValues(-1, nil)
			}
		} else if ((op == 9) || (op == 59) || (op == 53) || (op == 54) || (op == 55)) {
			return alValues(-1, nil)
		} else if (!((xavGprWriteSuperset(ins) & xavBit(dstReg)) == 0)) {
			return alValues(-1, nil)
		} else {
			return xavAmirJtblLoadSite(imap, s, alWrap((cur - 1)), dstReg, alWrap((rem - 1)))
		}
	}
}

// Verify pre-step at a jump-table `(44 dst base idx)` load that `0 <= unsigned(idx) < span` holds in `st`.
func xavAmirJtblBoundsErr(ins []any, st []any, tlbl string, span int64, fnName string, idx int64) string {
	ireg := nth(3, ins)
	fpm := nth(10, st)
	k := alWrap((40 + ireg))
	if (span <= 0) {
		return alCat(fnName, "@", alStr(idx), ": jump-table dispatch ", tlbl, " has non-positive span")
	} else if (!(alHas(fpm, k))) {
		return alCat(fnName, "@", alStr(idx), ": jump-table dispatch ", tlbl, " index ", xavRegName(ireg), " not proven in [0, ", alStr(span), ")")
	} else if (alGet(fpm, k) > span) {
		return alCat(fnName, "@", alStr(idx), ": jump-table dispatch ", tlbl, " index ", xavRegName(ireg), " bound ", alStr(alGet(fpm, k)), " exceeds table span ", alStr(span))
	} else {
		return ""
	}
}

// Non-prefix runtime lowering/ABI helpers explicitly emitted by AIR/x86-64 lowering for unprivileged user MIR.
// local
func xavAmirRtCoreAllowP(lbl string) bool {
	return xavAmirStrInP(
		lbl,
		[]any{
			"rt_alloc",
			"rt_alloc_slow",
			"rt_alloc_clo",
			"rt_call_clo",
			"rt_call_clo_vec",
			"rt_tail_guard",
			"rt_tail_guard_chk",
			"rt_unwind_return",
			"rt_bad_ret",
			"rt_arena_enter",
			"rt_arena_exit",
			"rt_arena_exit_mv",
			"rt_arena_unwind_to",
			"rt_arena_unwind_to_depth",
			"rt_gc_oom",
			"rt_div_zero",
			"rt_fx_ovf",
			"rt_type_err",
			"rt_error",
			"rt_fatal_str",
			"rt_sandbox_fuel_err",
			"rt_sandbox_tick",
			"rt_sb_cap_err",
			"rt_sb_stack_err",
			"rt_add2",
			"rt_add2_fold",
			"rt_sub2",
			"rt_sub2_fold",
			"rt_mul2",
			"rt_mul2_fold",
			"rt_div2",
			"rt_mod2",
			"rt_neg",
			"rt_cmp",
			"rt_cmp_i",
			"rt_equal_bool",
			"rt_big_cmp_abs",
			"rt_f64_both",
			"rt_f64_box",
			"rt_f64_box_slow",
			"rt_f64_to_str_raw",
			"rt_f64_unbox",
			"rt_i64_to_val",
			"rt_u64_to_val",
			"rt_val_to_i64",
			"rt_val_to_raw_i64",
			"rt_cstr_to_num",
			"rt_el_core",
			"rt_ryu_ent_mv",
			"rt_crc32c_hw",
			"rt_sha256_blocks_shani",
			"rt_rem_slot",
			"rt_slice_chk",
			"rt_map_get_str_range",
			"rt_str_append2",
			"rt_str_range_eq",
			"rt_str_range_to_str",
			"rt_str_range_to_sym",
			"rt_vref_f64s",
			"rt_vref_i64s",
			"rt_w1d_in_nursery",
			"rt_w1d_vec_writable",
			"rt_w1d_strbuf_writable",
		},
	)
}

// Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR
// (excludes scheduler/slab/uring/reactor/ctx/tc/desc internals).
// local
func xavAmirRtAcrAllowP(lbl string) bool {
	return (alTruthy(xavStrStartsWithP(lbl, "rt_acr_io_")) ||
		alTruthy(xavStrStartsWithP(lbl, "rt_acr_tcp")) ||
		alTruthy(xavStrStartsWithP(lbl, "rt_acr_udp_")) ||
		alTruthy(xavStrStartsWithP(lbl, "rt_acr_unix_")) ||
		alTruthy(xavStrStartsWithP(lbl, "rt_acr_node_")) ||
		alTruthy(xavStrStartsWithP(lbl, "rt_acr_recv")) ||
		alTruthy(xavAmirStrInP(
			lbl,
			[]any{
				"rt_acr_poll",
				"rt_acr_spawn",
				"rt_acr_send",
				"rt_acr_send_move",
				"rt_acr_self",
				"rt_acr_link",
				"rt_acr_unlink",
				"rt_acr_monitor",
				"rt_acr_demonitor",
				"rt_acr_trap_exit",
				"rt_acr_exit_signal",
				"rt_acr_pid_alive",
				"rt_acr_future",
				"rt_acr_force",
				"rt_acr_pmap",
				"rt_acr_pmap_vec",
				"rt_acr_pfold",
				"rt_acr_par_run",
				"rt_acr_monotonic_ns",
				"rt_acr_epoll_wait_fd",
			},
		)))
}

// Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
// Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
// `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
// `rt_clone_thread`, `rt_jit_invoke_tramp`, and any uncatalogued runtime symbol.
func xavAmirRtCallableP(lbl any) bool {
	if (!stringp(lbl)) {
		return nil
	} else if (!(alTruthy(xavStrStartsWithP(lbl, "rt_")))) {
		return true
	} else if alTruthy(xavAmirInternalUnwindP(lbl)) {
		return nil
	} else if alTruthy(xavAmirRtDataLblP(lbl)) {
		return nil
	} else if alTruthy(xavTrapLabelP(lbl)) {
		return true
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_b_")) {
		return true
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_err_")) {
		return true
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_prim_")) {
		return true
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_fbip_")) {
		return true
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_ffi_")) {
		return true
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_acr_")) {
		return xavAmirRtAcrAllowP(lbl)
	} else {
		return xavAmirRtCoreAllowP(lbl)
	}
}

// True when a `rt_b_*` or `rt_clo_*` suffix names an effectful builtin (IO/FS/Net/Exec/Actors/JIT/FFI).
// local
func xavAmirEffectfulBuiltinSuffixP(suf string) bool {
	return (alTruthy(xavStrStartsWithP(suf, "sys_")) ||
		alTruthy(xavStrStartsWithP(suf, "tcp_")) ||
		alTruthy(xavStrStartsWithP(suf, "tcp6_")) ||
		alTruthy(xavStrStartsWithP(suf, "udp_")) ||
		alTruthy(xavStrStartsWithP(suf, "unix_")) ||
		alTruthy(xavStrStartsWithP(suf, "node_")) ||
		alTruthy(xavStrStartsWithP(suf, "proc_")) ||
		alTruthy(xavStrStartsWithP(suf, "fd_")) ||
		alTruthy(xavStrStartsWithP(suf, "shm_")) ||
		alTruthy(xavStrStartsWithP(suf, "uring_")) ||
		alTruthy(xavStrStartsWithP(suf, "ffi_")) ||
		alTruthy(xavStrStartsWithP(suf, "xa_jit_")) ||
		alTruthy(xavStrStartsWithP(suf, "print")) ||
		alTruthy(xavStrStartsWithP(suf, "read_")) ||
		alTruthy(xavStrStartsWithP(suf, "write_")) ||
		alTruthy(xavStrStartsWithP(suf, "append_file")) ||
		alTruthy(xavStrStartsWithP(suf, "bytes_write_file")) ||
		alTruthy(xavStrStartsWithP(suf, "mmap_")) ||
		alTruthy(xavStrStartsWithP(suf, "spawn")) ||
		alTruthy(xavStrStartsWithP(suf, "send")) ||
		alTruthy(xavStrStartsWithP(suf, "recv")) ||
		alTruthy(xavStrStartsWithP(suf, "monitor")) ||
		alTruthy(xavStrStartsWithP(suf, "demonitor")) ||
		alTruthy(xavStrStartsWithP(suf, "link")) ||
		alTruthy(xavStrStartsWithP(suf, "unlink")) ||
		alTruthy(xavStrStartsWithP(suf, "trap_exit")) ||
		alTruthy(xavStrStartsWithP(suf, "exit_signal")) ||
		alTruthy(xavStrStartsWithP(suf, "pid_alive")) ||
		alTruthy(xavStrStartsWithP(suf, "self")) ||
		alTruthy(xavStrStartsWithP(suf, "sleep")) ||
		alTruthy(xavStrStartsWithP(suf, "monotonic_")) ||
		alTruthy(xavStrStartsWithP(suf, "wall_")) ||
		alTruthy(xavStrStartsWithP(suf, "cli_args")) ||
		alTruthy(xavStrStartsWithP(suf, "getenv")) ||
		alTruthy(xavStrStartsWithP(suf, "future")) ||
		alTruthy(xavStrStartsWithP(suf, "force")) ||
		alTruthy(xavStrStartsWithP(suf, "par_run")) ||
		alTruthy(xavStrStartsWithP(suf, "pmap")) ||
		alTruthy(xavStrStartsWithP(suf, "pfold")) ||
		alTruthy(xavStrStartsWithP(suf, "xa_try")) ||
		alTruthy(xavStrStartsWithP(suf, "eval")) ||
		alTruthy(xavStrStartsWithP(suf, "load")) ||
		alTruthy(xavStrStartsWithP(suf, "exit")))
}

// Tier B (`--strict-unpriv`): true when `lbl` is permitted in capability-free pure unprivileged MIR.
// Rejects all `rt_ffi_*`, `rt_fbip_ffi_*`, `rt_acr_*`, and effectful `rt_b_*` entrypoints.
func xavAmirRtStrictUnprivP(lbl any) bool {
	if (!alTruthy(xavAmirRtCallableP(lbl))) {
		return nil
	} else if (!stringp(lbl)) {
		return nil
	} else if (!(alTruthy(xavStrStartsWithP(lbl, "rt_")))) {
		return true
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_ffi_")) {
		return nil
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_fbip_ffi_")) {
		return nil
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_acr_")) {
		return nil
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_b_")) {
		return (!(alTruthy(xavAmirEffectfulBuiltinSuffixP(alSub(lbl, 5, alLen(lbl))))))
	} else {
		return true
	}
}

// Tier B (`--strict-unpriv`): true when static builtin closure `lbl` (`rt_clo_*`) is pure and may be materialized.
func xavAmirCloStrictUnprivP(lbl any) bool {
	if (!stringp(lbl)) {
		return true
	} else if alTruthy(xavStrStartsWithP(lbl, "rt_acr_clo_")) {
		return nil
	} else if (!(alTruthy(xavStrStartsWithP(lbl, "rt_clo_")))) {
		return true
	} else {
		return (!(alTruthy(xavAmirEffectfulBuiltinSuffixP(alSub(lbl, 7, alLen(lbl))))))
	}
}

// Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
func xavAmirRtVariadicP(lbl string) bool {
	return xavAmirStrInP(
		lbl,
		[]any{
			"rt_b_append",
			"rt_b_apply",
			"rt_b_add",
			"rt_b_error",
			"rt_b_funcall",
			"rt_b_fx_sub_v",
			"rt_b_list",
			"rt_b_mul",
			"rt_b_map_new",
			"rt_b_print",
			"rt_b_print_err",
			"rt_b_string_append",
			"rt_b_sub",
			"rt_b_vec",
			"rt_b_xa_jit_sandbox",
			"rt_b_xa_jit_sandbox_stats",
			"rt_b_xa_jit_sandbox_isolated",
		},
	)
}

// Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
// unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
// MUST be a tracked frame pointer at an aligned offset inside the counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)`
// whose entire non-wrapping footprint `[off .. off + 8*N)` stays strictly below `-8`.
// local
func xavAmirStagedWindowErr(st []any, cntReg int64, baseReg int64, tgt string, fnName string, idx int64) string {
	fpm := nth(10, st)
	flags := nth(2, st)
	framed := xavFlagP(flags, 1)
	hasPushi := xavFlagP(flags, 2)
	nslots := nth(1, st)
	be := alMapGetOr(fpm, baseReg, nil)
	ck := alWrap((40 + cntReg))
	if (!(alHas(fpm, ck))) {
		return alCat(fnName, "@", alStr(idx), ": staged-array count in ", xavRegName(cntReg), " has no proven upper bound for ", tgt)
	} else {
		maxCnt := alWrap((alGet(fpm, ck) - 1))
		if (maxCnt <= 0) {
			return ""
		} else if ((be == nil) || (!alTruthy(framed)) || (!alTruthy(hasPushi)) || (!numberp(be))) {
			return alCat(fnName, "@", alStr(idx), ": staged-array base in ", xavRegName(baseReg), " is not a counted frame pointer for ", tgt)
		} else {
			rbpOff := alWrap((be + 8))
			gcLo := alWrap((-8 * alWrap((nslots + 1))))
			if ((rbpOff < gcLo) || (rbpOff >= -8) || (!((rbpOff & 7) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": staged-array base [rbp", alStr(rbpOff), "] outside counted GC window for ", tgt)
			} else if (alWrap((rbpOff + alWrap((8 * maxCnt)))) > -8) {
				return alCat(fnName, "@", alStr(idx), ": staged-array footprint [rbp", alStr(rbpOff), " + ", alStr(alWrap((8 * maxCnt))), ") overlaps protected frame header for ", tgt)
			} else {
				return ""
			}
		}
	}
}

// Check one SysV/closure argument register `r` at a call/jmp to `tgt` (or indirect when `tgt` is nil).
// local
func xavAmirCheckArgReg(r int64, st []any, tgt any, allowFrameR int64, allowElblR int64, allowTcR int64, fnName string, idx int64) string {
	fpm := nth(10, st)
	bit := xavBit(r)
	tstr := func() any { if (tgt == nil) { return "<indirect>" }; return alStr(tgt) }()
	if ((!(r == allowTcR)) && alHas(fpm, alWrap((r + 16)))) {
		return alCat(fnName, "@", alStr(idx), ": thread-context pointer passed in ", xavRegName(r), " to ", tstr)
	} else if (!((alMapGetOr(fpm, 36, 0) & bit) == 0)) {
		return alCat(fnName, "@", alStr(idx), ": local code label passed in ", xavRegName(r), " to ", tstr)
	} else if ((!(r == allowElblR)) && (!((alMapGetOr(fpm, 37, 0) & bit) == 0))) {
		return alCat(fnName, "@", alStr(idx), ": rip-relative label address passed in ", xavRegName(r), " to ", tstr)
	} else if ((!(r == allowFrameR)) && alHas(fpm, r)) {
		return alCat(fnName, "@", alStr(idx), ": frame pointer passed in ", xavRegName(r), " to ", tstr)
	} else {
		return ""
	}
}

// Check a list of argument registers for provenance leaks at a call/jmp site.
// local
func xavAmirCheckArgRegs(regs XaiIntList, st []any, tgt any, allowFrameR int64, allowElblR int64, allowTcR int64, fnName string, idx int64) string {
	if (regs == nil) {
		return ""
	} else {
		e := xavAmirCheckArgReg(alHead(regs), st, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx)
		if (!(alEqual(e, ""))) {
			return e
		} else {
			return xavAmirCheckArgRegs(alTail(regs), st, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx)
		}
	}
}

// Map fixed arity `n` (0..6) to the x86-64 System V GPR argument registers read by the callee.
// local
func xavAmirArityRegs(n int64) XaiIntList {
	__xar_case_k := n
	switch __xar_case_k {
	case 0:
		return nil
	case 1:
		return []any{7}
	case 2:
		return []any{7, 6}
	case 3:
		return []any{7, 6, 2}
	case 4:
		return []any{7, 6, 2, 1}
	case 5:
		return []any{7, 6, 2, 1, 8}
	default:
		return []any{7, 6, 2, 1, 8, 9}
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
			alEqual(nm, "rt_b_bytes_crc32c")) {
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
			alEqual(nm, "rt_b_bytes_scan_atom")) {
			return 2
		} else if (alEqual(nm, "rt_b_bytes_patch_u32") ||
			alEqual(nm, "rt_b_bytes_write_file") ||
			alEqual(nm, "rt_b_bytes_find_byte")) {
			return 3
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
			alEqual(nm, "rt_b_f32_vec_from_list") ||
			alEqual(nm, "rt_b_f32_vec_len") ||
			alEqual(nm, "rt_b_f32_vec_sum")) {
			return 1
		} else if (alEqual(nm, "rt_b_f64_vec_axpy") ||
			alEqual(nm, "rt_b_f64_vec_set") ||
			alEqual(nm, "rt_b_f32_vec_set")) {
			return 3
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

// Exact fixed arity for `rt_b_*` helpers (high char buckets 'l'..'x', mirroring `xa-be-x64-rt-fixed-arity-b-hi`).
// local
func xavAmirRtArityBHi(nm string, c5 int64) int64 {
	__xar_case_k := c5
	switch __xar_case_k {
	case 108:
		if (alEqual(nm, "rt_b_len") || alEqual(nm, "rt_b_length")) {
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
		} else if alEqual(nm, "rt_b_map_put") {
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
			alEqual(nm, "rt_b_sys_random_bytes") ||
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
			alEqual(nm, "rt_b_self") ||
			alEqual(nm, "rt_b_strbuf_new")) {
			return 0
		} else if alEqual(nm, "rt_b_sys_fd_write_bytes") {
			return 4
		} else if (alEqual(nm, "rt_b_substring") ||
			alEqual(nm, "rt_b_string_eq_at") ||
			alEqual(nm, "rt_b_string_find") ||
			alEqual(nm, "rt_b_slice") ||
			alEqual(nm, "rt_b_shm_ring_call") ||
			alEqual(nm, "rt_b_sys_fd_read_ptr") ||
			alEqual(nm, "rt_b_sys_fd_read_exact_ptr") ||
			alEqual(nm, "rt_b_sys_fd_write_ptr")) {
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
			alEqual(nm, "rt_b_strbuf_len") ||
			alEqual(nm, "rt_b_strbuf_to_str")) {
			return 1
		} else {
			return -1
		}
	case 117:
		if (alEqual(nm, "rt_b_unix_read_line_bounded") ||
			alEqual(nm, "rt_b_unix_write_bounded") ||
			alEqual(nm, "rt_b_u8_vec_set") ||
			alEqual(nm, "rt_b_u8_vec_find")) {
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
		} else {
			return -1
		}
	case 118:
		if alEqual(nm, "rt_b_vec_ref") {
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

// Return the SysV argument registers read by an `rt_*` target (using exact arity tables to avoid
// false positives on dead scratch registers left by `h.catch.enter` or prior operations).
// local
func xavAmirRtCheckRegs(tgt any) XaiIntList {
	if (!stringp(tgt)) {
		return []any{7, 6, 2, 1, 8, 9}
	} else if alTruthy(xavTrapLabelP(tgt)) {
		return nil
	} else if alEqual(tgt, "rt_tail_guard") {
		return []any{7, 6, 2, 1, 8, 9, 10, 0, 11}
	} else if (alEqual(tgt, "rt_call_clo") || alEqual(tgt, "rt_call_clo_vec")) {
		return []any{7, 6, 2, 10}
	} else if alTruthy(xavAmirRtVariadicP(tgt)) {
		return []any{7, 6}
	} else if alEqual(tgt, "rt_arena_unwind_to") {
		return []any{7, 6}
	} else if alEqual(tgt, "rt_alloc_clo") {
		return []any{7, 6, 2, 1}
	} else if ((alLen(tgt) >= 6) && alTruthy(xavStrStartsWithP(tgt, "rt_b_"))) {
		c5 := alAt(tgt, 5)
		ar := func() any { if (c5 < 108) { return xavAmirRtArityBLo(tgt, c5) }; return xavAmirRtArityBHi(tgt, c5) }()
		if (ar >= 0) {
			return xavAmirArityRegs(ar)
		} else {
			return []any{7, 6, 2, 1, 8, 9}
		}
	} else if (alEqual(tgt, "rt_arena_enter") ||
		alEqual(tgt, "rt_arena_exit_mv") ||
		alEqual(tgt, "rt_sandbox_tick") ||
		alEqual(tgt, "rt_acr_poll") ||
		alEqual(tgt, "rt_acr_self") ||
		alEqual(tgt, "rt_freeze_const_globals") ||
		alEqual(tgt, "rt_gc_entry")) {
		return nil
	} else if (alEqual(tgt, "rt_alloc") ||
		alEqual(tgt, "rt_alloc_slow") ||
		alEqual(tgt, "rt_arena_exit") ||
		alEqual(tgt, "rt_tail_guard_chk") ||
		alEqual(tgt, "rt_unwind_return") ||
		alEqual(tgt, "rt_bad_ret") ||
		alEqual(tgt, "rt_w1d_in_nursery") ||
		alEqual(tgt, "rt_w1d_vec_writable") ||
		alEqual(tgt, "rt_w1d_strbuf_writable") ||
		alEqual(tgt, "rt_f64_box") ||
		alEqual(tgt, "rt_f64_box_slow") ||
		alEqual(tgt, "rt_f64_unbox") ||
		alEqual(tgt, "rt_f64_to_str_raw") ||
		alEqual(tgt, "rt_i64_to_val") ||
		alEqual(tgt, "rt_u64_to_val") ||
		alEqual(tgt, "rt_val_to_i64") ||
		alEqual(tgt, "rt_val_to_raw_i64") ||
		alEqual(tgt, "rt_neg") ||
		alEqual(tgt, "rt_fbip_reverse") ||
		alEqual(tgt, "rt_ffi_alloc_buf")) {
		return []any{7}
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
		alEqual(tgt, "rt_ffi_free_buf")) {
		return []any{7, 6}
	} else if (alEqual(tgt, "rt_fbip_map_put") ||
		alEqual(tgt, "rt_fbip_vec_set") ||
		alEqual(tgt, "rt_slice_chk") ||
		alEqual(tgt, "rt_str_range_to_str") ||
		alEqual(tgt, "rt_str_range_to_sym") ||
		alEqual(tgt, "rt_sha256_blocks_shani") ||
		alEqual(tgt, "rt_crc32c_hw")) {
		return []any{7, 6, 2}
	} else if (alEqual(tgt, "rt_map_get_str_range") || alEqual(tgt, "rt_str_range_eq")) {
		return []any{7, 6, 2, 1}
	} else {
		return []any{7, 6, 2, 1, 8, 9}
	}
}

// Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer or TC-pointer targets
// (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
// local
func xavAmirCheckIndTgt(treg int64, st []any, fnName string, idx int64) string {
	fpm := nth(10, st)
	if alHas(fpm, alWrap((treg + 16))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden indirect transfer to thread-context pointer in ", xavRegName(treg))
	} else if alHas(fpm, treg) {
		return alCat(fnName, "@", alStr(idx), ": forbidden indirect transfer to frame pointer in ", xavRegName(treg))
	} else {
		return ""
	}
}

// Intra-procedural argument provenance check for direct `rt_*` calls/jumps and indirect `call-r`/`jmp-r`.
// Enforces TC, local-code-label, exact-label, and frame-pointer rules (with audited exceptions for
// `rt_arena_unwind_to`, `rt_alloc_clo`, `rt_tail_guard`, `rt_call_clo`, and variadic staged arrays).
func xavAmirCallProvErr(op int64, tgt any, st []any, fnName string, idx int64) string {
	if ((op == 59) || (op == 60)) {
		if numberp(tgt) {
			return xavAmirCheckIndTgt(tgt, st, fnName, idx)
		} else {
			return ""
		}
	} else if ((!stringp(tgt)) || (!(alTruthy(xavStrStartsWithP(tgt, "rt_"))))) {
		return ""
	} else if alTruthy(xavTrapLabelP(tgt)) {
		return ""
	} else if alEqual(tgt, "rt_arena_unwind_to") {
		return alCat(fnName, "@", alStr(idx), ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block")
	} else if alEqual(tgt, "rt_alloc_clo") {
		return xavAmirCheckArgRegs([]any{7, 6, 2, 1}, st, tgt, -1, 7, -1, fnName, idx)
	} else if alEqual(tgt, "rt_tail_guard") {
		return xavAmirCheckArgRegs([]any{7, 6, 2, 1, 8, 9, 10, 0, 11}, st, tgt, -1, 11, -1, fnName, idx)
	} else if alEqual(tgt, "rt_call_clo") {
		we := xavAmirStagedWindowErr(st, 6, 2, tgt, fnName, idx)
		if (!(alEqual(we, ""))) {
			return we
		} else {
			return xavAmirCheckArgRegs([]any{7, 6, 2, 10}, st, tgt, 2, -1, -1, fnName, idx)
		}
	} else if alTruthy(xavAmirRtVariadicP(tgt)) {
		we := xavAmirStagedWindowErr(st, 7, 6, tgt, fnName, idx)
		if (!(alEqual(we, ""))) {
			return we
		} else {
			return xavAmirCheckArgRegs([]any{7, 6}, st, tgt, 6, -1, -1, fnName, idx)
		}
	} else {
		return xavAmirCheckArgRegs(xavAmirRtCheckRegs(tgt), st, tgt, -1, -1, -1, fnName, idx)
	}
}

