// [Alien pure view (go) | 154 fns, 0 structs | 19 effectful]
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
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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

// Compare internal label prefixes without allocating slices for every audit or branch.
// local
func xaAcrPStartsWithP(s any, pfx any) any {
	return alAnd(stringp(s), func() any { return stringEqAt(s, 0, pfx) })
}

// Index of the last "/" in nm at or before byte i, or -1 when nm has no module qualifier there.
// local
func xaAcrPLastSlash(nm any, i any) any {
	if (i < 0) {
		return -1
	} else if (alAt(nm, i) == 47) {
		return i
	} else {
		return xaAcrPLastSlash(nm, alWrap((i - 1)))
	}
}

// Base name of a possibly module-qualified AIR function name: the part after its last "/"
// (`acr_net/__acr_rt_tcp_listen` -> `__acr_rt_tcp_listen`).
// local
func xaAcrPBaseName(nm any) any {
	i := xaAcrPLastSlash(nm, alWrap((alLen(nm) - 1)))
	if (i < 0) {
		return nm
	} else {
		return alSub(nm, alWrap((i + 1)), alLen(nm))
	}
}

// Map a hook stub name to its (rt_acr_* routine, capability, exact arity) triple, or nil. Only a base name
// that is exactly `__acr_rt_<hook>` (optionally module-qualified) is a hook: `my__acr_rt_tcp_close` and the
// retired raw-i64 `__acr_rt_epoll_wait_fd` stay ordinary functions. The capability is the one the trusted stubs
// declare (lib/acr_supervisor.aln: !actors, lib/acr_net.aln: !io, or the list ("io" "fs-ro") for the file
// transfer hook, which opens paths) and the arity is the rt_acr_* routine's. Every routine here takes and
// returns tagged vals only.
// local
func xaAcrPHookInfo(nm any) any {
	if (!stringp(nm)) {
		return nil
	} else {
		b := xaAcrPBaseName(nm)
		if alEqual(b, "__acr_rt_link") {
			return []any{"rt_acr_link", "actors", 1}
		} else if alEqual(b, "__acr_rt_unlink") {
			return []any{"rt_acr_unlink", "actors", 1}
		} else if alEqual(b, "__acr_rt_pid_alive") {
			return []any{"rt_acr_pid_alive", "actors", 1}
		} else if alEqual(b, "__acr_rt_trap_exit") {
			return []any{"rt_acr_trap_exit", "actors", 1}
		} else if alEqual(b, "__acr_rt_exit_signal") {
			return []any{"rt_acr_exit_signal", "actors", 2}
		} else if alEqual(b, "__acr_rt_demonitor") {
			return []any{"rt_acr_demonitor", "actors", 1}
		} else if alEqual(b, "__acr_rt_make_ref") {
			return []any{"rt_acr_make_ref", "actors", 0}
		} else if alEqual(b, "__acr_rt_monotonic_ns") {
			return []any{"rt_acr_monotonic_ns", "io", 1}
		} else if alEqual(b, "__acr_rt_tcp_listen") {
			return []any{"rt_acr_tcp_listen", "io", 1}
		} else if alEqual(b, "__acr_rt_tcp_listen_reuseport") {
			return []any{"rt_acr_tcp_listen_reuseport", "io", 1}
		} else if alEqual(b, "__acr_rt_tcp_accept") {
			return []any{"rt_acr_tcp_accept", "io", 2}
		} else if alEqual(b, "__acr_rt_tcp_connect") {
			return []any{"rt_acr_tcp_connect", "io", 3}
		} else if alEqual(b, "__acr_rt_tcp_read") {
			return []any{"rt_acr_tcp_read", "io", 3}
		} else if alEqual(b, "__acr_rt_tcp_write") {
			return []any{"rt_acr_tcp_write", "io", 3}
		} else if alEqual(b, "__acr_rt_tcp_sendfile") {
			return []any{"rt_acr_tcp_sendfile", []any{"io", "fs-ro"}, 3}
		} else if alEqual(b, "__acr_rt_tcp_close") {
			return []any{"rt_acr_tcp_close", "io", 1}
		} else if alEqual(b, "__acr_rt_tcp_owner_cas") {
			return []any{"rt_acr_tcp_owner_cas", "io", 4}
		} else if alEqual(b, "__acr_rt_tcp6_listen") {
			return []any{"rt_acr_tcp6_listen", "io", 1}
		} else if alEqual(b, "__acr_rt_tcp6_listen_reuseport") {
			return []any{"rt_acr_tcp6_listen_reuseport", "io", 1}
		} else if alEqual(b, "__acr_rt_tcp6_connect") {
			return []any{"rt_acr_tcp6_connect", "io", 3}
		} else if alEqual(b, "__acr_rt_udp_bind") {
			return []any{"rt_acr_udp_bind", "io", 2}
		} else if alEqual(b, "__acr_rt_udp_send_to") {
			return []any{"rt_acr_udp_send_to", "io", 5}
		} else if alEqual(b, "__acr_rt_udp_recv_from") {
			return []any{"rt_acr_udp_recv_from", "io", 3}
		} else if alEqual(b, "__acr_rt_udp_recv_batch") {
			return []any{"rt_acr_udp_recv_batch", "io", 4}
		} else if alEqual(b, "__acr_rt_udp_send_batch") {
			return []any{"rt_acr_udp_send_batch", "io", 5}
		} else if alEqual(b, "__acr_rt_udp_set_gro") {
			return []any{"rt_acr_udp_set_gro", "io", 2}
		} else if alEqual(b, "__acr_rt_udp_send_gso") {
			return []any{"rt_acr_udp_send_gso", "io", 6}
		} else if alEqual(b, "__acr_rt_udp_recv_gro") {
			return []any{"rt_acr_udp_recv_gro", "io", 3}
		} else if alEqual(b, "__acr_rt_udp_close") {
			return []any{"rt_acr_udp_close", "io", 1}
		} else if alEqual(b, "__acr_rt_recv_i64_vec") {
			return []any{"rt_acr_recv_i64_vec", "actors", 1}
		} else if alEqual(b, "__acr_rt_recv_f64_vec") {
			return []any{"rt_acr_recv_f64_vec", "actors", 1}
		} else {
			return nil
		}
	}
}

// Map a direct call/tailcall target to the hook triple of a stub that xa-acr-p-fn-name-set approved, or nil
// for an ordinary function (user-fns maps ordinary functions to t and approved stubs to their triple).
// local
func xaAcrPRewriteLinkHook(nm any, userFns any) any {
	if stringp(nm) {
		v := xaSbGetVal(nm, userFns)
		if pairp(v) {
			return v
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Return t iff AIR type ty (a string or symbol) is the tagged `val` representation.
// local
func xaAcrPValTypeP(ty any) any {
	return ((!(ty == nil)) && alEqual(alStr(ty), "val"))
}

// Return t iff every parameter entry in params is AIR type `val` (no raw i64/f64/ptr representation).
// local
func xaAcrPAllValParamsP(params any) any {
	if (params == nil) {
		return true
	} else if (!pairp(params)) {
		return nil
	} else if alTruthy(xaAcrPValTypeP(xaAirVParamType(alHead(params)))) {
		return xaAcrPAllValParamsP(alTail(params))
	} else {
		return nil
	}
}

// Return t iff every call-site operand in ops is a `val` SSA value or a nil/t/symbol/string immediate; raw
// i64/f64 immediates and imm-data words fail, since a hook's rt_acr_* routine reads tagged words only.
// local
func xaAcrPAllValOpsP(ops any, valtbl any) any {
	if (ops == nil) {
		return true
	} else if (!pairp(ops)) {
		return nil
	} else if ((!(alEq(xaAirVOpTag(alHead(ops)), alSym("imm-data")))) &&
		alTruthy(xaAcrPValTypeP(xaAirVOpType(alHead(ops), valtbl)))) {
		return xaAcrPAllValOpsP(alTail(ops), valtbl)
	} else {
		return nil
	}
}

// Return t iff an instruction's destination list is empty or one `val`, the only shapes a val-returning
// rt_acr_* routine can fill.
// local
func xaAcrPValDstsP(dsts any) any {
	return alOr(
		(dsts == nil),
		func() any {
			return alAnd(
				pairp(dsts),
				func() any {
					return alAnd((alTail(dsts) == nil), func() any { return xaAcrPValTypeP(xaAirVDstType(alHead(dsts))) })
				},
			)
		},
	)
}

// Return t iff a function return list rets is exactly one `val`.
// local
func xaAcrPValRetsP(rets any) any {
	return alAnd(
		pairp(rets),
		func() any {
			return alAnd((alTail(rets) == nil), func() any { return xaAcrPValTypeP(alHead(rets)) })
		},
	)
}

// Runtime capabilities required by hook triple hk under a module `--caps` allowlist: TCP/TCP6/UDP hooks
// perform socket I/O and require `net` in addition to the stub's declared `!io` / `!fs-ro` capabilities.
// local
func xaAcrPHookModCaps(hk any) any {
	rt := nth(0, hk)
	sc := nth(1, hk)
	if alEqual(rt, "rt_acr_tcp_sendfile") {
		return []any{"io", "net", "fs-ro"}
	} else if (alTruthy(xaAcrPStartsWithP(rt, "rt_acr_tcp")) || alTruthy(xaAcrPStartsWithP(rt, "rt_acr_udp"))) {
		return []any{"io", "net"}
	} else if pairp(sc) {
		return sc
	} else {
		return []any{sc}
	}
}

// First capability in cs not permitted by `--caps` allowlist allowed, or nil when every capability holds.
// local
func xaAcrPFirstMissingCap(cs any, allowed any) any {
	if (cs == nil) {
		return nil
	} else if (xaCapAllowedP(alHead(cs), allowed) == nil) {
		return alHead(cs)
	} else {
		return xaAcrPFirstMissingCap(alTail(cs), allowed)
	}
}

// Fail closed unless a direct call/tailcall of hook hk passes the module `--caps` allowlist, passes exactly
// hk's arity of `val` operands and (for a call) binds at most one `val` (for a tailcall dsts-ok-p says the
// caller returns one `val`), so the rt_acr_* routine never bypasses `--caps`, reads an unset argument register,
// or returns into the wrong register class.
// local
func xaAcrPCheckHookSite(hk any, tgt any, ops any, dstsOkP any, valtbl any, fnName any, opstr any) any {
	if pairp(alTail(alTail(alTail(hk)))) {
		panic(alCat("Capability error in ", fnName, ": ", tgt, " requires capability ", nth(3, hk)))
	} else if (!(xaListLen(ops) == nth(2, hk))) {
		panic(alCat("acr-pass: hook stub ", tgt, " called with ", alStr(xaListLen(ops)), " argument(s) in ", fnName, " (", opstr, "), expected ", alStr(nth(2, hk))))
	} else if (!(alTruthy(xaAcrPAllValOpsP(ops, valtbl)))) {
		panic(alCat("acr-pass: hook stub ", tgt, " called with a non-val argument in ", fnName, " (", opstr, ")"))
	} else if (!alTruthy(dstsOkP)) {
		panic(alCat("acr-pass: hook stub ", tgt, " result is not a single val in ", fnName, " (", opstr, ")"))
	} else {
		return true
	}
}

// Fold the capability bits of hook capability names cs onto acc (tail-recursive).
// local
func xaAcrPHookCapMaskAcc(cs any, acc any) any {
	if pairp(cs) {
		return xaAcrPHookCapMaskAcc(alTail(cs), (acc | xaAirCapBit(alHead(cs))))
	} else {
		return acc
	}
}

// Capability bitmask of a hook capability field: one capability name, or a list of names that must all hold.
// local
func xaAcrPHookCapMask(c any) any {
	if (c == nil) {
		return 0
	} else if pairp(c) {
		return xaAcrPHookCapMaskAcc(c, 0)
	} else {
		return xaAirCapBit(c)
	}
}

// Append " !<name>" for every remaining hook capability name in cs onto acc (tail-recursive).
// local
func xaAcrPHookCapStrAcc(cs any, acc any) any {
	if pairp(cs) {
		return xaAcrPHookCapStrAcc(alTail(cs), xaCat3(acc, " !", alHead(cs)))
	} else {
		return acc
	}
}

// Display form ("io" or "io !fs-ro") of a hook capability field for diagnostics.
// local
func xaAcrPHookCapStr(c any) any {
	if (c == nil) {
		return ""
	} else if pairp(c) {
		return xaAcrPHookCapStrAcc(alTail(c), alHead(c))
	} else {
		return c
	}
}

// Prefix the hook capability attribute ((cap <c>), or (caps <mask>) for a multi-capability hook) to a
// rewritten call.rt/tailcall.rt attribute list, so the final AIR verification still requires the caller to
// hold every capability the replaced stub call needed.
// local
func xaAcrPHookAttrs(attrs any, hk any) any {
	if pairp(nth(1, hk)) {
		return alCons([]any{"caps", xaAcrPHookCapMask(nth(1, hk))}, attrs)
	} else {
		return alCons([]any{"cap", nth(1, hk)}, attrs)
	}
}

// Strip the internal __xa_b_ builtin-alias prefix when present.
// local
func xaAcrPStripBPfx(nm any) any {
	if (stringp(nm) && (alLen(nm) >= 7) && alEqual(alSub(nm, 0, 7), "__xa_b_")) {
		return alSub(nm, 7, alLen(nm))
	} else {
		return nm
	}
}

// Return t iff rt-name is a stock runtime routine forbidden under the ACR green-actor runtime.
// local
func xaAcrPForbiddenRtP(nm any) any {
	return (alEqual(nm, "rt_b_xa_jit_call") ||
		alEqual(nm, "rt_b_xa_jit_sandbox") ||
		alEqual(nm, "rt_b_xa_jit_sandbox_stats") ||
		alEqual(nm, "rt_b_xa_jit_sandbox_isolated") ||
		alEqual(nm, "rt_b_mmap_file"))
}

// Return t iff lbl is a stock builtin-closure label forbidden under the ACR runtime.
// local
func xaAcrPForbiddenCloP(lbl any) any {
	return (alEqual(lbl, "rt_clo_xa_jit_call") ||
		alEqual(lbl, "rt_clo_xa_jit_sandbox") ||
		alEqual(lbl, "rt_clo_xa_jit_sandbox_stats") ||
		alEqual(lbl, "rt_clo_xa_jit_sandbox_isolated") ||
		alEqual(lbl, "rt_clo_mmap_file"))
}

// Return t iff bare builtin name nm (after stripping __xa_b_) is forbidden under ACR.
// local
func xaAcrPForbiddenBareP(nm any) any {
	return (alEqual(nm, "xa-jit-call") ||
		alEqual(nm, "xa-jit-sandbox") ||
		alEqual(nm, "xa-jit-sandbox-stats") ||
		alEqual(nm, "xa-jit-sandbox-isolated") ||
		alEqual(nm, "mmap-file"))
}

// Return t iff symbol/label nm is a forbidden rt_b_* or rt_clo_* runtime label.
// local
func xaAcrPForbiddenSymP(nm any) any {
	return alAnd(
		xaAcrPStartsWithP(nm, "rt_"),
		func() any {
			return alOr(xaAcrPForbiddenRtP(nm), func() any { return xaAcrPForbiddenCloP(nm) })
		},
	)
}

// Map a stock actor, dirty-I/O or clock (vDSO) call.rt/tailcall.rt target to its rt_acr_* replacement, or nil.
// local
func xaAcrPRewriteActorRt(nm any) any {
	if alEqual(nm, "rt_b_self") {
		return "rt_acr_self"
	} else if alEqual(nm, "rt_b_spawn") {
		return "rt_acr_spawn"
	} else if alEqual(nm, "rt_b_send") {
		return "rt_acr_send"
	} else if alEqual(nm, "rt_b_recv") {
		return "rt_acr_recv"
	} else if alEqual(nm, "rt_b_recv_timeout") {
		return "rt_acr_recv_timeout"
	} else if alEqual(nm, "rt_b_recv_deadline") {
		return "rt_acr_recv_deadline"
	} else if alEqual(nm, "rt_b_recv_mbox_raw") {
		return "rt_acr_recv_mbox_raw"
	} else if alEqual(nm, "rt_b_monitor") {
		return "rt_acr_monitor"
	} else if alEqual(nm, "rt_b_read_file") {
		return "rt_acr_io_read_file"
	} else if alEqual(nm, "rt_b_write_file") {
		return "rt_acr_io_write_file"
	} else if alEqual(nm, "rt_b_append_file") {
		return "rt_acr_io_append_file"
	} else if alEqual(nm, "rt_b_bytes_write_file") {
		return "rt_acr_io_bytes_write_file"
	} else if alEqual(nm, "rt_b_fd_flock") {
		return "rt_acr_io_fd_flock"
	} else if alEqual(nm, "rt_b_fd_fdatasync") {
		return "rt_acr_io_fd_fdatasync"
	} else if alEqual(nm, "rt_b_fd_fsync_dir") {
		return "rt_acr_io_fd_fsync_dir"
	} else if alEqual(nm, "rt_b_sys_stat") {
		return "rt_acr_io_sys_stat"
	} else if alEqual(nm, "rt_b_sys_mkdir") {
		return "rt_acr_io_sys_mkdir"
	} else if alEqual(nm, "rt_b_sys_rename") {
		return "rt_acr_io_sys_rename"
	} else if alEqual(nm, "rt_b_sys_unlink") {
		return "rt_acr_io_sys_unlink"
	} else if alEqual(nm, "rt_b_read_line") {
		return "rt_acr_io_read_line"
	} else if alEqual(nm, "rt_b_sys_exec") {
		return "rt_acr_io_sys_exec"
	} else if alEqual(nm, "rt_b_proc_spawn") {
		return "rt_acr_io_proc_spawn"
	} else if alEqual(nm, "rt_b_proc_write") {
		return "rt_acr_io_proc_write"
	} else if alEqual(nm, "rt_b_proc_read_line") {
		return "rt_acr_io_proc_read_line"
	} else if alEqual(nm, "rt_b_proc_wait") {
		return "rt_acr_io_proc_wait"
	} else if alEqual(nm, "rt_b_sys_lstat") {
		return "rt_acr_io_sys_lstat"
	} else if alEqual(nm, "rt_b_sys_readlink") {
		return "rt_acr_io_sys_readlink"
	} else if alEqual(nm, "rt_b_sys_getcwd") {
		return "rt_acr_io_sys_getcwd"
	} else if alEqual(nm, "rt_b_sys_readdir") {
		return "rt_acr_io_sys_readdir"
	} else if alEqual(nm, "rt_b_unix_listen") {
		return "rt_acr_unix_listen"
	} else if alEqual(nm, "rt_b_unix_connect") {
		return "rt_acr_unix_connect"
	} else if alEqual(nm, "rt_b_unix_accept") {
		return "rt_acr_unix_accept"
	} else if alEqual(nm, "rt_b_unix_read_line") {
		return "rt_acr_unix_read_line"
	} else if alEqual(nm, "rt_b_unix_read_line_bounded") {
		return "rt_acr_unix_read_line_bounded"
	} else if alEqual(nm, "rt_b_unix_write") {
		return "rt_acr_unix_write"
	} else if alEqual(nm, "rt_b_unix_write_bounded") {
		return "rt_acr_unix_write_bounded"
	} else if alEqual(nm, "rt_b_unix_close") {
		return "rt_acr_unix_close"
	} else if alEqual(nm, "rt_b_future") {
		return "rt_acr_future"
	} else if alEqual(nm, "rt_b_force") {
		return "rt_acr_force"
	} else if alEqual(nm, "rt_b_pmap") {
		return "rt_acr_pmap"
	} else if alEqual(nm, "rt_b_pmap_vec") {
		return "rt_acr_pmap_vec"
	} else if alEqual(nm, "rt_b_pfold") {
		return "rt_acr_pfold"
	} else if alEqual(nm, "rt_b_par_run") {
		return "rt_acr_par_run"
	} else if alEqual(nm, "rt_b_node_listen") {
		return "rt_acr_node_listen"
	} else if alEqual(nm, "rt_b_node_connect") {
		return "rt_acr_node_connect"
	} else if alEqual(nm, "rt_b_shm_ring_call") {
		return "rt_acr_io_shm_ring_call"
	} else if alEqual(nm, "rt_b_sys_time_ns") {
		return "rt_acr_sys_time_ns"
	} else {
		return nil
	}
}

// Map a stock actor or dirty-I/O h.clo.new target (bare, __xa_b_*, rt_b_*, or rt_clo_*) to __acr_b_*, or nil.
// local
func xaAcrPRewriteActorClo(nm any) any {
	s := xaAcrPStripBPfx(nm)
	if (alEqual(s, "self") || alEqual(s, "rt_b_self") || alEqual(s, "rt_clo_self")) {
		return "__acr_b_self"
	} else if (alEqual(s, "spawn") || alEqual(s, "rt_b_spawn") || alEqual(s, "rt_clo_spawn")) {
		return "__acr_b_spawn"
	} else if (alEqual(s, "send") || alEqual(s, "rt_b_send") || alEqual(s, "rt_clo_send")) {
		return "__acr_b_send"
	} else if (alEqual(s, "recv") || alEqual(s, "rt_b_recv") || alEqual(s, "rt_clo_recv")) {
		return "__acr_b_recv"
	} else if (alEqual(s, "recv-timeout") ||
		alEqual(s, "recv_timeout") ||
		alEqual(s, "rt_b_recv_timeout") ||
		alEqual(s, "rt_clo_recv_timeout")) {
		return "__acr_b_recv_timeout"
	} else if (alEqual(s, "__xa_recv_mbox_raw") ||
		alEqual(s, "recv-mbox-raw") ||
		alEqual(s, "recv_mbox_raw") ||
		alEqual(s, "rt_b_recv_mbox_raw") ||
		alEqual(s, "rt_clo_recv_mbox_raw")) {
		return "__acr_b_recv_mbox_raw"
	} else if (alEqual(s, "monitor") || alEqual(s, "rt_b_monitor") || alEqual(s, "rt_clo_monitor")) {
		return "__acr_b_monitor"
	} else if (alEqual(s, "read-file") ||
		alEqual(s, "read_file") ||
		alEqual(s, "rt_b_read_file") ||
		alEqual(s, "rt_clo_read_file")) {
		return "__acr_b_read_file"
	} else if (alEqual(s, "write-file") ||
		alEqual(s, "write_file") ||
		alEqual(s, "rt_b_write_file") ||
		alEqual(s, "rt_clo_write_file")) {
		return "__acr_b_write_file"
	} else if (alEqual(s, "append-file") ||
		alEqual(s, "append_file") ||
		alEqual(s, "rt_b_append_file") ||
		alEqual(s, "rt_clo_append_file")) {
		return "__acr_b_append_file"
	} else if (alEqual(s, "bytes-write-file") ||
		alEqual(s, "bytes_write_file") ||
		alEqual(s, "rt_b_bytes_write_file") ||
		alEqual(s, "rt_clo_bytes_write_file")) {
		return "__acr_b_bytes_write_file"
	} else if (alEqual(s, "fd-flock") ||
		alEqual(s, "fd_flock") ||
		alEqual(s, "rt_b_fd_flock") ||
		alEqual(s, "rt_clo_fd_flock")) {
		return "__acr_b_fd_flock"
	} else if (alEqual(s, "fd-fdatasync") ||
		alEqual(s, "fd_fdatasync") ||
		alEqual(s, "rt_b_fd_fdatasync") ||
		alEqual(s, "rt_clo_fd_fdatasync")) {
		return "__acr_b_fd_fdatasync"
	} else if (alEqual(s, "fd-fsync-dir") ||
		alEqual(s, "fd_fsync_dir") ||
		alEqual(s, "rt_b_fd_fsync_dir") ||
		alEqual(s, "rt_clo_fd_fsync_dir")) {
		return "__acr_b_fd_fsync_dir"
	} else if (alEqual(s, "sys-stat") ||
		alEqual(s, "sys_stat") ||
		alEqual(s, "rt_b_sys_stat") ||
		alEqual(s, "rt_clo_sys_stat")) {
		return "__acr_b_sys_stat"
	} else if (alEqual(s, "sys-mkdir") ||
		alEqual(s, "sys_mkdir") ||
		alEqual(s, "rt_b_sys_mkdir") ||
		alEqual(s, "rt_clo_sys_mkdir")) {
		return "__acr_b_sys_mkdir"
	} else if (alEqual(s, "sys-rename") ||
		alEqual(s, "sys_rename") ||
		alEqual(s, "rt_b_sys_rename") ||
		alEqual(s, "rt_clo_sys_rename")) {
		return "__acr_b_sys_rename"
	} else if (alEqual(s, "sys-unlink") ||
		alEqual(s, "sys_unlink") ||
		alEqual(s, "rt_b_sys_unlink") ||
		alEqual(s, "rt_clo_sys_unlink")) {
		return "__acr_b_sys_unlink"
	} else if (alEqual(s, "read-line") ||
		alEqual(s, "read_line") ||
		alEqual(s, "rt_b_read_line") ||
		alEqual(s, "rt_clo_read_line")) {
		return "__acr_b_read_line"
	} else if (alEqual(s, "sys-exec") ||
		alEqual(s, "sys_exec") ||
		alEqual(s, "rt_b_sys_exec") ||
		alEqual(s, "rt_clo_sys_exec")) {
		return "__acr_b_sys_exec"
	} else if (alEqual(s, "proc-spawn") ||
		alEqual(s, "proc_spawn") ||
		alEqual(s, "rt_b_proc_spawn") ||
		alEqual(s, "rt_clo_proc_spawn")) {
		return "__acr_b_proc_spawn"
	} else if (alEqual(s, "proc-write") ||
		alEqual(s, "proc_write") ||
		alEqual(s, "rt_b_proc_write") ||
		alEqual(s, "rt_clo_proc_write")) {
		return "__acr_b_proc_write"
	} else if (alEqual(s, "proc-read-line") ||
		alEqual(s, "proc_read_line") ||
		alEqual(s, "rt_b_proc_read_line") ||
		alEqual(s, "rt_clo_proc_read_line")) {
		return "__acr_b_proc_read_line"
	} else if (alEqual(s, "proc-wait") ||
		alEqual(s, "proc_wait") ||
		alEqual(s, "rt_b_proc_wait") ||
		alEqual(s, "rt_clo_proc_wait")) {
		return "__acr_b_proc_wait"
	} else if (alEqual(s, "sys-lstat") ||
		alEqual(s, "sys_lstat") ||
		alEqual(s, "rt_b_sys_lstat") ||
		alEqual(s, "rt_clo_sys_lstat")) {
		return "__acr_b_sys_lstat"
	} else if (alEqual(s, "sys-readlink") ||
		alEqual(s, "sys_readlink") ||
		alEqual(s, "rt_b_sys_readlink") ||
		alEqual(s, "rt_clo_sys_readlink")) {
		return "__acr_b_sys_readlink"
	} else if (alEqual(s, "sys-getcwd") ||
		alEqual(s, "sys_getcwd") ||
		alEqual(s, "rt_b_sys_getcwd") ||
		alEqual(s, "rt_clo_sys_getcwd")) {
		return "__acr_b_sys_getcwd"
	} else if (alEqual(s, "sys-readdir") ||
		alEqual(s, "sys_readdir") ||
		alEqual(s, "rt_b_sys_readdir") ||
		alEqual(s, "rt_clo_sys_readdir")) {
		return "__acr_b_sys_readdir"
	} else if (alEqual(s, "unix-listen") ||
		alEqual(s, "unix_listen") ||
		alEqual(s, "rt_b_unix_listen") ||
		alEqual(s, "rt_clo_unix_listen")) {
		return "__acr_b_unix_listen"
	} else if (alEqual(s, "unix-connect") ||
		alEqual(s, "unix_connect") ||
		alEqual(s, "rt_b_unix_connect") ||
		alEqual(s, "rt_clo_unix_connect")) {
		return "__acr_b_unix_connect"
	} else if (alEqual(s, "unix-accept") ||
		alEqual(s, "unix_accept") ||
		alEqual(s, "rt_b_unix_accept") ||
		alEqual(s, "rt_clo_unix_accept")) {
		return "__acr_b_unix_accept"
	} else if (alEqual(s, "unix-read-line") ||
		alEqual(s, "unix_read_line") ||
		alEqual(s, "rt_b_unix_read_line") ||
		alEqual(s, "rt_clo_unix_read_line")) {
		return "__acr_b_unix_read_line"
	} else if (alEqual(s, "unix-read-line-bounded") ||
		alEqual(s, "unix_read_line_bounded") ||
		alEqual(s, "rt_b_unix_read_line_bounded") ||
		alEqual(s, "rt_clo_unix_read_line_bounded")) {
		return "__acr_b_unix_read_line_bounded"
	} else if (alEqual(s, "unix-write") ||
		alEqual(s, "unix_write") ||
		alEqual(s, "rt_b_unix_write") ||
		alEqual(s, "rt_clo_unix_write")) {
		return "__acr_b_unix_write"
	} else if (alEqual(s, "unix-write-bounded") ||
		alEqual(s, "unix_write_bounded") ||
		alEqual(s, "rt_b_unix_write_bounded") ||
		alEqual(s, "rt_clo_unix_write_bounded")) {
		return "__acr_b_unix_write_bounded"
	} else if (alEqual(s, "unix-close") ||
		alEqual(s, "unix_close") ||
		alEqual(s, "rt_b_unix_close") ||
		alEqual(s, "rt_clo_unix_close")) {
		return "__acr_b_unix_close"
	} else if (alEqual(s, "future") ||
		alEqual(s, "__xa_future") ||
		alEqual(s, "rt_b_future") ||
		alEqual(s, "rt_clo_future")) {
		return "__acr_b_future"
	} else if (alEqual(s, "force") || alEqual(s, "rt_b_force") || alEqual(s, "rt_clo_force")) {
		return "__acr_b_force"
	} else if (alEqual(s, "pmap") || alEqual(s, "rt_b_pmap") || alEqual(s, "rt_clo_pmap")) {
		return "__acr_b_pmap"
	} else if (alEqual(s, "pmap-vec") ||
		alEqual(s, "pmap_vec") ||
		alEqual(s, "rt_b_pmap_vec") ||
		alEqual(s, "rt_clo_pmap_vec")) {
		return "__acr_b_pmap_vec"
	} else if (alEqual(s, "pfold") || alEqual(s, "rt_b_pfold") || alEqual(s, "rt_clo_pfold")) {
		return "__acr_b_pfold"
	} else if (alEqual(s, "par-run") ||
		alEqual(s, "par_run") ||
		alEqual(s, "__xa_par_run") ||
		alEqual(s, "rt_b_par_run") ||
		alEqual(s, "rt_clo_par_run")) {
		return "__acr_b_par_run"
	} else if (alEqual(s, "node-listen") ||
		alEqual(s, "node_listen") ||
		alEqual(s, "rt_b_node_listen") ||
		alEqual(s, "rt_clo_node_listen")) {
		return "__acr_b_node_listen"
	} else if (alEqual(s, "node-connect") ||
		alEqual(s, "node_connect") ||
		alEqual(s, "rt_b_node_connect") ||
		alEqual(s, "rt_clo_node_connect")) {
		return "__acr_b_node_connect"
	} else if (alEqual(s, "shm-ring-call") ||
		alEqual(s, "shm_ring_call") ||
		alEqual(s, "rt_b_shm_ring_call") ||
		alEqual(s, "rt_clo_shm_ring_call")) {
		return "__acr_b_shm_ring_call"
	} else {
		return nil
	}
}

// Return t iff lbl is a stock actor or dirty-I/O rt_clo_* label replaced by rt_acr_clo_*.
// local
func xaAcrPActorStockCloP(lbl any) any {
	return (alEqual(lbl, "rt_clo_self") ||
		alEqual(lbl, "rt_clo_spawn") ||
		alEqual(lbl, "rt_clo_send") ||
		alEqual(lbl, "rt_clo_recv") ||
		alEqual(lbl, "rt_clo_recv_timeout") ||
		alEqual(lbl, "rt_clo_recv_mbox_raw") ||
		alEqual(lbl, "rt_clo_monitor") ||
		alEqual(lbl, "rt_clo_read_file") ||
		alEqual(lbl, "rt_clo_write_file") ||
		alEqual(lbl, "rt_clo_append_file") ||
		alEqual(lbl, "rt_clo_bytes_write_file") ||
		alEqual(lbl, "rt_clo_sys_stat") ||
		alEqual(lbl, "rt_clo_sys_mkdir") ||
		alEqual(lbl, "rt_clo_sys_rename") ||
		alEqual(lbl, "rt_clo_sys_unlink") ||
		alEqual(lbl, "rt_clo_read_line") ||
		alEqual(lbl, "rt_clo_sys_exec") ||
		alEqual(lbl, "rt_clo_proc_spawn") ||
		alEqual(lbl, "rt_clo_proc_write") ||
		alEqual(lbl, "rt_clo_proc_read_line") ||
		alEqual(lbl, "rt_clo_proc_wait") ||
		alEqual(lbl, "rt_clo_sys_lstat") ||
		alEqual(lbl, "rt_clo_sys_readlink") ||
		alEqual(lbl, "rt_clo_sys_getcwd") ||
		alEqual(lbl, "rt_clo_sys_readdir") ||
		alEqual(lbl, "rt_clo_unix_listen") ||
		alEqual(lbl, "rt_clo_unix_connect") ||
		alEqual(lbl, "rt_clo_unix_accept") ||
		alEqual(lbl, "rt_clo_unix_read_line") ||
		alEqual(lbl, "rt_clo_unix_read_line_bounded") ||
		alEqual(lbl, "rt_clo_unix_write") ||
		alEqual(lbl, "rt_clo_unix_write_bounded") ||
		alEqual(lbl, "rt_clo_unix_close") ||
		alEqual(lbl, "rt_clo_future") ||
		alEqual(lbl, "rt_clo_force") ||
		alEqual(lbl, "rt_clo_pmap") ||
		alEqual(lbl, "rt_clo_pmap_vec") ||
		alEqual(lbl, "rt_clo_pfold") ||
		alEqual(lbl, "rt_clo_par_run") ||
		alEqual(lbl, "rt_clo_node_listen") ||
		alEqual(lbl, "rt_clo_node_connect") ||
		alEqual(lbl, "rt_clo_shm_ring_call"))
}

// Test whether an h.clo.new target name resolves to a forbidden builtin (respecting user shadowing).
// local
func xaAcrPForbiddenHcloP(nm any, userFns any) any {
	if (!stringp(nm)) {
		return nil
	} else {
		prefixedP := xaAcrPStartsWithP(nm, "__xa_b_")
		shadowedP := alAnd((!alTruthy(prefixedP)), func() any { return xaSbHasP(nm, userFns) })
		if alTruthy(xaAcrPForbiddenSymP(nm)) {
			return true
		} else if alTruthy(shadowedP) {
			return nil
		} else {
			subnm := xaAcrPStripBPfx(nm)
			bi := xaBuiltinInfo(subnm)
			return alOr(
				xaAcrPForbiddenBareP(subnm),
				func() any {
					return alAnd(
						(!(bi == nil)),
						func() any {
							return alOr(xaAcrPForbiddenRtP(nth(1, bi)), func() any { return xaAcrPForbiddenCloP(nth(2, bi)) })
						},
					)
				},
			)
		}
	}
}

// Push all elements of vector v onto an explicit iterative scan stack.
// local
func xaAcrPPushVec(v any, i any, n any, stk any) any {
	if (i >= n) {
		return stk
	} else {
		return xaAcrPPushVec(v, alWrap((i + 1)), n, alCons(alAt(v, i), stk))
	}
}

// Iteratively audit arbitrary S-expression data/quotes for forbidden rt_b_* or rt_clo_* symbols.
// local
func xaAcrPAuditSexpStk(stk any, where any) any {
	if (stk == nil) {
		return true
	} else {
		x := alHead(stk)
		rest := alTail(stk)
		if stringp(x) {
			if alTruthy(xaAcrPForbiddenSymP(x)) {
				panic(xaCat4("acr-pass: unsupported runtime reference in ", where, ": ", x))
			} else {
				return xaAcrPAuditSexpStk(rest, where)
			}
		} else if symbolp(x) {
			s := alStr(x)
			if alTruthy(xaAcrPForbiddenSymP(s)) {
				panic(xaCat4("acr-pass: unsupported runtime reference in ", where, ": ", s))
			} else {
				return xaAcrPAuditSexpStk(rest, where)
			}
		} else if pairp(x) {
			return xaAcrPAuditSexpStk(alCons(alHead(x), alCons(alTail(x), rest)), where)
		} else if vecp(x) {
			return xaAcrPAuditSexpStk(xaAcrPPushVec(x, 0, alLen(x), rest), where)
		} else {
			return xaAcrPAuditSexpStk(rest, where)
		}
	}
}

// Audit bclo-refs0 for forbidden closures and drop the 7 stock actor rt_clo_* entries.
// local
func xaAcrPFilterBcloRefs(refs any, acc any) any {
	if (refs == nil) {
		return reverse(acc)
	} else {
		r := alHead(refs)
		if alTruthy(xaAcrPForbiddenSymP(r)) {
			panic(alCat("acr-pass: unsupported builtin closure reference: ", r))
		} else if alTruthy(xaAcrPActorStockCloP(r)) {
			return xaAcrPFilterBcloRefs(alTail(refs), acc)
		} else {
			return xaAcrPFilterBcloRefs(alTail(refs), alCons(r, acc))
		}
	}
}

// Return t iff AIR function fn declares capability cap, or every capability of a cap list (its caps mask,
// which lowering takes from the source effect tags of every non-entry function, holds those bits).
// local
func xaAcrPFnDeclaresCapP(fn any, cap_2 any) any {
	c := xaAirFnCaps(fn)
	b := xaAcrPHookCapMask(cap_2)
	return alAnd(
		numberp(c),
		func() any {
			return alAnd((b > 0), func() any { return xaAirCapAllowedP(b, c) })
		},
	)
}

// Return t iff a function attribute list attrs carries var-results (the function returns a variable number of values).
// local
func xaAcrPVarResultsP(attrs any) any {
	if (attrs == nil) {
		return nil
	} else if (!pairp(attrs)) {
		return nil
	} else if alEqual(alStr(alHead(attrs)), "var-results") {
		return true
	} else {
		return xaAcrPVarResultsP(alTail(attrs))
	}
}

// Fail closed unless hook stub fn (hook triple hk) declares hk's capability, takes exactly hk's arity of
// `val` parameters and returns one `val`. The stock effect checker then has required that capability of
// every direct caller, and a wrong-arity or unboxed f64 stub can no longer hand the rt_acr_* routine an
// unset or wrong-class argument register (or read its result from the wrong register class).
// local
func xaAcrPCheckHookStub(fn any, hk any) any {
	nm := xaAirFnName(fn)
	params := xaAirFnParams(fn)
	if (!(alTruthy(xaAcrPFnDeclaresCapP(fn, nth(1, hk))))) {
		panic(xaCat4("acr-pass: hook stub ", nm, " must declare !", xaAcrPHookCapStr(nth(1, hk))))
	} else if (!(xaListLen(params) == nth(2, hk))) {
		panic(alCat("acr-pass: hook stub ", nm, " takes ", alStr(xaListLen(params)), " parameter(s), expected ", alStr(nth(2, hk))))
	} else if (!alTruthy(xaAcrPAllValParamsP(params))) {
		panic(xaCat3(
	"acr-pass: hook stub ",
	nm,
	" must take only val parameters (no raw i64/f64 representation)",
))
	} else if ((!alTruthy(xaAcrPValRetsP(xaAirFnRets(fn)))) || alTruthy(xaAcrPVarResultsP(xaAirFnAttrs(fn)))) {
		panic(xaCat3("acr-pass: hook stub ", nm, " must return a single val (no raw i64/f64 representation)"))
	} else {
		return true
	}
}

// Build a membership map of all user-defined AIR-L function names in lmod. A function whose base name is a
// supervision/TCP/UDP hook stub maps to its (rt_acr_* routine, capability, arity[, denied-cap]) tuple once
// xa-acr-p-check-hook-stub approves it (a malformed stub fails closed); every other function maps to t.
// local
func xaAcrPFnNameSet(fns any, modCaps any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		fn := alHead(fns)
		nm := xaAirFnName(fn)
		hk := xaAcrPHookInfo(nm)
		if (hk == nil) {
			return xaAcrPFnNameSet(alTail(fns), modCaps, xaSbPut(nm, true, acc))
		} else {
			_ok := xaAcrPCheckHookStub(fn, hk)
			miss := func() any { if (modCaps == nil) { return nil }; return xaAcrPFirstMissingCap(xaAcrPHookModCaps(hk), alTail(modCaps)) }()
			entry := func() any { if (miss == nil) { return hk }; return []any{nth(0, hk), nth(1, hk), nth(2, hk), miss} }()
			return xaAcrPFnNameSet(alTail(fns), modCaps, xaSbPut(nm, entry, acc))
		}
	}
}

// Audit every operand in an instruction or terminator for forbidden rt_b_* / rt_clo_* imm-sym refs.
// local
func xaAcrPAuditOpsStk(stk any, fnName any, opstr any) any {
	if (stk == nil) {
		return true
	} else {
		a := alHead(stk)
		rest := alTail(stk)
		tag := xaAirVOpTag(a)
		if alEq(tag, alSym("imm-sym")) {
			s := alStr(xaAirVOpArg1(a))
			if alTruthy(xaAcrPForbiddenSymP(s)) {
				panic(xaCat3("acr-pass: unsupported runtime symbol in ", fnName, xaCat4(" (", opstr, "): ", s)))
			} else {
				return xaAcrPAuditOpsStk(rest, fnName, opstr)
			}
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAcrPAuditOpsStk(xaAppendFast(xaAirVOpArg2(a), rest), fnName, opstr)
		} else if alEq(tag, alSym("sw-arm")) {
			bref := xaAirVOpArg2(a)
			return xaAcrPAuditOpsStk(
				func() any { if pairp(bref) { return alCons(bref, rest) }; return rest }(),
				fnName,
				opstr,
			)
		} else {
			return xaAcrPAuditOpsStk(rest, fnName, opstr)
		}
	}
}

// True when a call.rt attribute list carries the lowering's (send-move "i64-vec"|"f64-vec") mark, i.e. its
// message is a uniquely owned (`!i64-vec` / `!f64-vec`) packed vector the sender can no longer reach.
// local
func xaAcrPSendMoveAttrP(attrs any) any {
	if (!pairp(attrs)) {
		return nil
	} else if (pairp(alHead(attrs)) &&
		alEqual(alStr(alHead(alHead(attrs))), "send-move") &&
		pairp(alTail(alHead(attrs))) &&
		(alEqual(nth(1, alHead(attrs)), "i64-vec") || alEqual(nth(1, alHead(attrs)), "f64-vec"))) {
		return true
	} else {
		return xaAcrPSendMoveAttrP(alTail(attrs))
	}
}

// Audit and rewrite one AIR-L instruction of a function whose SSA value table is valtbl; returns
// (cons new-inst delta-rewrites).
// local
func xaAcrPRwInst(ins any, fnName any, userFns any, valtbl any) any {
	op := xaAirInstOp(ins)
	opstr := alStr(op)
	args := xaAirInstArgs(ins)
	if alEqual(opstr, "call.rt") {
		tgt := xaAirVCalleeName(args)
		if alTruthy(xaAcrPForbiddenSymP(tgt)) {
			panic(xaCat4("acr-pass: unsupported runtime call in ", fnName, ": ", tgt))
		} else {
			rw := func() any { if (alEqual(tgt, "rt_b_send") && alTruthy(xaAcrPSendMoveAttrP(xaAirInstAttrs(ins)))) { return "rt_acr_send_move" }; return xaAcrPRewriteActorRt(tgt) }()
			xaAcrPAuditOpsStk(
				func() any { if pairp(args) { return alTail(args) }; return nil }(),
				fnName,
				opstr,
			)
			if (rw == nil) {
				return alCons(ins, 0)
			} else {
				return alCons(xaAirMkInst(
					xaAirInstDsts(ins),
					op,
					alCons([]any{alSym("imm-sym"), rw}, alTail(args)),
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				), 1)
			}
		}
	} else if (alEqual(opstr, "call") || alEqual(opstr, "call.u")) {
		tgt := xaAirVCalleeName(args)
		xaAcrPAuditOpsStk(
			func() any { if pairp(args) { return alTail(args) }; return nil }(),
			fnName,
			opstr,
		)
		hk := xaAcrPRewriteLinkHook(tgt, userFns)
		if (hk == nil) {
			return alCons(ins, 0)
		} else {
			_ok := xaAcrPCheckHookSite(
				hk,
				tgt,
				func() any { if pairp(args) { return alTail(args) }; return nil }(),
				xaAcrPValDstsP(xaAirInstDsts(ins)),
				valtbl,
				fnName,
				opstr,
			)
			return alCons(xaAirMkInst(
				xaAirInstDsts(ins),
				"call.rt",
				alCons([]any{alSym("imm-sym"), nth(0, hk)}, alTail(args)),
				xaAirInstFacts(ins),
				xaAirInstSrc(ins),
				xaAcrPHookAttrs(xaAirInstAttrs(ins), hk),
			), 1)
		}
	} else if alEqual(opstr, "h.clo.new") {
		tgt := xaAirVCalleeName(args)
		if alTruthy(xaAcrPForbiddenHcloP(tgt, userFns)) {
			panic(xaCat4("acr-pass: unsupported closure target in ", fnName, ": ", tgt))
		} else if (!(xaAcrPRewriteLinkHook(tgt, userFns) == nil)) {
			panic(xaCat4("acr-pass: hook stub used as a first-class value in ", fnName, ": ", tgt))
		} else {
			prefixedP := xaAcrPStartsWithP(tgt, "__xa_b_")
			shadowedP := alAnd((!alTruthy(prefixedP)), func() any { return xaSbHasP(tgt, userFns) })
			rw := func() any { if alTruthy(shadowedP) { return nil }; return xaAcrPRewriteActorClo(tgt) }()
			xaAcrPAuditOpsStk(
				func() any { if pairp(args) { return alTail(args) }; return nil }(),
				fnName,
				opstr,
			)
			if (rw == nil) {
				return alCons(ins, 0)
			} else {
				return alCons(xaAirMkInst(
					xaAirInstDsts(ins),
					op,
					alCons([]any{alSym("imm-sym"), rw}, alTail(args)),
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				), 1)
			}
		}
	} else if (alEqual(opstr, "l.sym.addr") || alEqual(opstr, "l.sym-addr")) {
		tgt := func() any { if pairp(args) { return alStr(xaAirVOpArg1(alHead(args))) }; return "" }()
		if alTruthy(xaAcrPForbiddenSymP(tgt)) {
			panic(xaCat4("acr-pass: unsupported l.sym.addr target in ", fnName, ": ", tgt))
		} else if (!(xaAcrPRewriteLinkHook(tgt, userFns) == nil)) {
			panic(xaCat4("acr-pass: hook stub used as a first-class value in ", fnName, ": ", tgt))
		} else {
			xaAcrPAuditOpsStk(args, fnName, opstr)
			return alCons(ins, 0)
		}
	} else {
		xaAcrPAuditOpsStk(args, fnName, opstr)
		return alCons(ins, 0)
	}
}

// Audit and rewrite one AIR-L terminator of a function with SSA value table valtbl and return list rets;
// returns (cons new-term delta-rewrites).
// local
func xaAcrPRwTerm(term any, fnName any, userFns any, valtbl any, rets any) any {
	if (term == nil) {
		return alCons(nil, 0)
	} else {
		op := xaAirTermOp(term)
		opstr := alStr(op)
		args := xaAirTermArgs(term)
		if alEqual(opstr, "tailcall.rt") {
			tgt := xaAirVCalleeName(args)
			if alTruthy(xaAcrPForbiddenSymP(tgt)) {
				panic(xaCat4("acr-pass: unsupported runtime tailcall in ", fnName, ": ", tgt))
			} else {
				rw := xaAcrPRewriteActorRt(tgt)
				xaAcrPAuditOpsStk(
					func() any { if pairp(args) { return alTail(args) }; return nil }(),
					fnName,
					opstr,
				)
				if (rw == nil) {
					return alCons(term, 0)
				} else {
					return alCons(xaAirMkTerm(
						op,
						alCons([]any{alSym("imm-sym"), rw}, alTail(args)),
						xaAirTermSrc(term),
						xaAirTermAttrs(term),
					), 1)
				}
			}
		} else if (alEqual(opstr, "tailcall") || alEqual(opstr, "tailcall.u")) {
			tgt := xaAirVCalleeName(args)
			xaAcrPAuditOpsStk(
				func() any { if pairp(args) { return alTail(args) }; return nil }(),
				fnName,
				opstr,
			)
			hk := xaAcrPRewriteLinkHook(tgt, userFns)
			if (hk == nil) {
				return alCons(term, 0)
			} else {
				_ok := xaAcrPCheckHookSite(
					hk,
					tgt,
					func() any { if pairp(args) { return alTail(args) }; return nil }(),
					xaAcrPValRetsP(rets),
					valtbl,
					fnName,
					opstr,
				)
				return alCons(xaAirMkTerm(
					"tailcall.rt",
					alCons([]any{alSym("imm-sym"), nth(0, hk)}, alTail(args)),
					xaAirTermSrc(term),
					xaAcrPHookAttrs(xaAirTermAttrs(term), hk),
				), 1)
			}
		} else {
			xaAcrPAuditOpsStk(args, fnName, opstr)
			return alCons(term, 0)
		}
	}
}

// Rewrite all instructions in a block; returns (cons new-insts-list rewrite-count).
// local
func xaAcrPRwInstsLoop(insts any, i any, n any, fnName any, userFns any, valtbl any, acc any, nRw any) any {
	if (i >= n) {
		return alCons(reverse(acc), nRw)
	} else {
		r := xaAcrPRwInst(xaAirVInstAt(insts, i), fnName, userFns, valtbl)
		return xaAcrPRwInstsLoop(
			insts,
			alWrap((i + 1)),
			n,
			fnName,
			userFns,
			valtbl,
			alCons(alHead(r), acc),
			alWrap((nRw + alTail(r))),
		)
	}
}

// Construct a fresh block-name to block-index map for an AIR-L function.
// local
func xaAcrPBuildBlkidx(blocks any, i any, nb any, acc any) any {
	if (i >= nb) {
		return acc
	} else {
		return xaAcrPBuildBlkidx(
			blocks,
			alWrap((i + 1)),
			nb,
			xaSbPut(xaAirBlkName(xaAirVBlkAt(blocks, i)), i, acc),
		)
	}
}

// Extract deduplicated target block IDs from blk-ref and sw-arm operands.
// local
func xaAcrPCollectSuccArgs(args any, blkidx any, seen any, acc any) any {
	if (args == nil) {
		return alCons(seen, acc)
	} else {
		a := alHead(args)
		tag := xaAirVOpTag(a)
		bname := func() any {
			if alEq(tag, alSym("blk-ref")) {
				return xaAirVOpArg1(a)
			} else if alEq(tag, alSym("sw-arm")) {
				bref := xaAirVOpArg2(a)
				if alEq(xaAirVOpTag(bref), alSym("blk-ref")) {
					return xaAirVOpArg1(bref)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		bhit := func() any { if (bname == nil) { return nil }; return xaSbGet(bname, blkidx) }()
		if ((bhit == nil) || alTruthy(xaSbHasP(alTail(bhit), seen))) {
			return xaAcrPCollectSuccArgs(alTail(args), blkidx, seen, acc)
		} else {
			bid := alTail(bhit)
			return xaAcrPCollectSuccArgs(alTail(args), blkidx, xaSbPut(bid, true, seen), alCons(bid, acc))
		}
	}
}

// Scan block instructions for h.catch.enter and h.case outgoing block edges.
// local
func xaAcrPCollectSuccInsts(insts any, i any, n any, blkidx any, seen any, acc any) any {
	if (i >= n) {
		return alCons(seen, acc)
	} else {
		ins := xaAirVInstAt(insts, i)
		opstr := alStr(xaAirInstOp(ins))
		if (alEqual(opstr, "h.catch.enter") || alEqual(opstr, "h.case")) {
			r := xaAcrPCollectSuccArgs(xaAirInstArgs(ins), blkidx, seen, acc)
			return xaAcrPCollectSuccInsts(insts, alWrap((i + 1)), n, blkidx, alHead(r), alTail(r))
		} else {
			return xaAcrPCollectSuccInsts(insts, alWrap((i + 1)), n, blkidx, seen, acc)
		}
	}
}

// Collect deduplicated successor block IDs for one AIR-L basic block.
// local
func xaAcrPBlkSuccs(blk any, blkidx any) any {
	term := xaAirBlkTerm(blk)
	r0 := func() any { if (term == nil) { return alCons(map[any]any{}, nil) }; return xaAcrPCollectSuccArgs(xaAirTermArgs(term), blkidx, map[any]any{}, nil) }()
	insts := xaAirBlkInsts(blk)
	r1 := xaAcrPCollectSuccInsts(insts, 0, xaAirVNinsts(insts), blkidx, alHead(r0), alTail(r0))
	return reverse(alTail(r1))
}

// Build a map bid -> successor-bid-list for every block in an AIR-L function.
// local
func xaAcrPBuildSuccsMap(blocks any, i any, nb any, blkidx any, acc any) any {
	if (i >= nb) {
		return acc
	} else {
		return xaAcrPBuildSuccsMap(
			blocks,
			alWrap((i + 1)),
			nb,
			blkidx,
			xaSbPut(i, xaAcrPBlkSuccs(xaAirVBlkAt(blocks, i), blkidx), acc),
		)
	}
}

// Explicit-stack 3-color DFS recording every back-edge target in headers, returning (cons state headers).
// local
func xaAcrPFindHeadersDfs(stk any, state any, headers any, succsM any) any {
	if (stk == nil) {
		return alCons(state, headers)
	} else {
		top := alHead(stk)
		u := alHead(top)
		rem := alTail(top)
		if (rem == nil) {
			return xaAcrPFindHeadersDfs(alTail(stk), xaSbPut(u, 2, state), headers, succsM)
		} else {
			v := alHead(rem)
			stk1 := alCons(alCons(u, alTail(rem)), alTail(stk))
			vhit := xaSbGet(v, state)
			if (vhit == nil) {
				vs := xaSbGetVal(v, succsM)
				return xaAcrPFindHeadersDfs(alCons(alCons(v, vs), stk1), xaSbPut(v, 1, state), headers, succsM)
			} else if (alTail(vhit) == 1) {
				return xaAcrPFindHeadersDfs(stk1, state, xaSbPut(v, true, headers), succsM)
			} else {
				return xaAcrPFindHeadersDfs(stk1, state, headers, succsM)
			}
		}
	}
}

// Run header discovery across every block 0..nb-1 so catch-handler/unlinked regions are also covered.
// local
func xaAcrPFindAllHeaders(b any, nb any, state any, headers any, succsM any) any {
	if (b >= nb) {
		return headers
	} else if alTruthy(xaSbHasP(b, state)) {
		return xaAcrPFindAllHeaders(alWrap((b + 1)), nb, state, headers, succsM)
	} else {
		sb := xaSbGetVal(b, succsM)
		r := xaAcrPFindHeadersDfs([]any{alCons(b, sb)}, xaSbPut(b, 1, state), headers, succsM)
		return xaAcrPFindAllHeaders(alWrap((b + 1)), nb, alHead(r), alTail(r), succsM)
	}
}

// Fail closed if a cycle-header block carries any raw ptr-typed block parameter.
// local
func xaAcrPCheckNoPtrParams(params any, fnName any, blkName any) any {
	if (params == nil) {
		return true
	} else {
		pty := alStr(xaAirVParamType(alHead(params)))
		if alEqual(pty, "ptr") {
			panic(xaCat4("acr-pass: cycle header has raw ptr block parameter in ", fnName, " block ", blkName))
		} else {
			return xaAcrPCheckNoPtrParams(alTail(params), fnName, blkName)
		}
	}
}

// Construct the canonical AIR-L rt_acr_poll call instruction (0 dsts, GC safepoint).
// local
func xaAcrPMkPollInst() any {
	return xaAirMkInst(nil, "call.rt", []any{[]any{alSym("imm-sym"), "rt_acr_poll"}}, nil, nil, nil)
}

// Insert poll-inst immediately after any leading l.clo.self instructions in entry block 0.
// local
func xaAcrPInsertAfterCloSelf(insts any, pollInst any, acc any) any {
	if (insts == nil) {
		return reverse(alCons(pollInst, acc))
	} else {
		ins := alHead(insts)
		opstr := alStr(xaAirInstOp(ins))
		if alEqual(opstr, "l.clo.self") {
			return xaAcrPInsertAfterCloSelf(alTail(insts), pollInst, alCons(ins, acc))
		} else {
			return xaRevPrepend(acc, alCons(pollInst, insts))
		}
	}
}

// Audit, rewrite, and optionally insert preemption polls across all blocks of one AIR-L function (SSA value
// table valtbl and return list rets feed the hook call-site checks).
// local
func xaAcrPProcBlks(blocks any, i any, nb any, fnName any, userFns any, valtbl any, rets any, preemptP any, headers any, pollInst any, acc any, nRw any, nPolls any) any {
	if (i >= nb) {
		return []any{xaAirListToVec(reverse(acc)), nRw, nPolls}
	} else {
		blk := xaAirVBlkAt(blocks, i)
		bname := xaAirBlkName(blk)
		bparams := xaAirBlkParams(blk)
		insts := xaAirBlkInsts(blk)
		isHdr := alAnd(preemptP, func() any { return xaSbHasP(i, headers) })
		_ = func() any { if alTruthy(isHdr) { return xaAcrPCheckNoPtrParams(bparams, fnName, bname) }; return true }()
		ir := xaAcrPRwInstsLoop(insts, 0, xaAirVNinsts(insts), fnName, userFns, valtbl, nil, 0)
		insts1 := alHead(ir)
		rwI := alTail(ir)
		tr := xaAcrPRwTerm(xaAirBlkTerm(blk), fnName, userFns, valtbl, rets)
		term1 := alHead(tr)
		rwT := alTail(tr)
		needPoll := alAnd(preemptP, func() any { return alOr((i == 0), func() any { return isHdr }) })
		insts2 := func() any {
			if (!alTruthy(needPoll)) {
				return insts1
			} else if (i == 0) {
				return xaAcrPInsertAfterCloSelf(insts1, pollInst, nil)
			} else {
				return alCons(pollInst, insts1)
			}
		}()
		nblk := xaAirMkBlk(i, bname, bparams, xaAirListToVec(insts2), term1, xaAirBlkAttrs(blk))
		return xaAcrPProcBlks(
			blocks,
			alWrap((i + 1)),
			nb,
			fnName,
			userFns,
			valtbl,
			rets,
			preemptP,
			headers,
			pollInst,
			alCons(nblk, acc),
			alWrap((nRw + alWrap((rwI + rwT)))),
			alWrap((nPolls + func() any { if alTruthy(needPoll) { return 1 }; return 0 }())),
		)
	}
}

// Process one AIR-L function: audit, rewrite actor ops, insert entry/loop polls, and rebuild via xa-air-opt-rebuild-fn.
// Preemption first revokes the writable-versioned fast loops (xa-air-opt-loop-unforce-fn) and the loop-carried
// writable flags (xa-air-pwf-uncarry-fn): a cycle-header poll is a GC safepoint, so no in-place store may rely on an
// ownership proof made before it.
// local
func xaAcrPProcFn(fn0 any, userFns any, preemptP any, pollInst any) any {
	fn := func() any { if alTruthy(preemptP) { return xaAirPwfUncarryFn(xaAirOptLoopUnforceFn(fn0)) }; return fn0 }()
	fname := xaAirFnName(fn)
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	if (nb <= 0) {
		return []any{fn, 0, 0}
	} else {
		headers := func() any {
			if alTruthy(preemptP) {
				blkidx := xaAcrPBuildBlkidx(blocks, 0, nb, map[any]any{})
				succsM := xaAcrPBuildSuccsMap(blocks, 0, nb, blkidx, map[any]any{})
				return xaAcrPFindAllHeaders(0, nb, map[any]any{}, map[any]any{}, succsM)
			} else {
				return map[any]any{}
			}
		}()
		br := xaAcrPProcBlks(
			blocks,
			0,
			nb,
			fname,
			userFns,
			xaAirFnValtbl(fn),
			xaAirFnRets(fn),
			preemptP,
			headers,
			pollInst,
			nil,
			0,
			0,
		)
		nfn := xaAirOptRebuildFn(fn, nth(0, br))
		return []any{nfn, nth(1, br), nth(2, br)}
	}
}

// Process every function in lmod, accumulating rebuilt functions and rewrite/poll counts.
// local
func xaAcrPProcFns(fns any, userFns any, preemptP any, pollInst any, acc any, nFns any, nRw any, nPolls any) any {
	if (fns == nil) {
		return []any{reverse(acc), nFns, nRw, nPolls}
	} else {
		r := xaAcrPProcFn(alHead(fns), userFns, preemptP, pollInst)
		return xaAcrPProcFns(
			alTail(fns),
			userFns,
			preemptP,
			pollInst,
			alCons(nth(0, r), acc),
			alWrap((nFns + 1)),
			alWrap((nRw + nth(1, r))),
			alWrap((nPolls + nth(2, r))),
		)
	}
}

// Minimum function count before an ACR phase pays for the worker pool; smaller modules stay sequential.
func xaAcrPgMinFns() any {
	return 48
}

// Target number of weight-balanced groups per phase: enough to balance the 8 pool threads while staying
// below pmap-vec's 126-task direct dispatch limit (a group-split pass yields at most 2x + 1 groups).
func xaAcrPgNtasks() any {
	return 48
}

// Pair every AIR function with its size weight (2 + instruction count per block) in order: (witems . total).
func xaAcrPgWeighFns(fns any, acc any, tot any) any {
	if (fns == nil) {
		return alCons(reverse(acc), tot)
	} else {
		w := xaAirHfnWeight(alHead(fns))
		return xaAcrPgWeighFns(alTail(fns), alCons(alCons(w, alHead(fns)), acc), alWrap((tot + w)))
	}
}

// Split weighted items into contiguous groups in order: a group closes once it reaches cap, and an item that would
// push a non-empty group past cap opens a new group, so heavy items run alone. Returns the groups in order.
func xaAcrPgGroupLoop(witems any, cap_2 any, cur any, curW any, acc any) any {
	if (witems == nil) {
		return reverse(func() any { if (cur == nil) { return acc }; return alCons(reverse(cur), acc) }())
	} else {
		w := alHead(alHead(witems))
		it := alTail(alHead(witems))
		nw := alWrap((curW + w))
		if ((!(cur == nil)) && (nw > cap_2)) {
			if (w >= cap_2) {
				return xaAcrPgGroupLoop(alTail(witems), cap_2, nil, 0, alCons([]any{it}, alCons(reverse(cur), acc)))
			} else {
				return xaAcrPgGroupLoop(alTail(witems), cap_2, []any{it}, w, alCons(reverse(cur), acc))
			}
		} else if (nw >= cap_2) {
			return xaAcrPgGroupLoop(alTail(witems), cap_2, nil, 0, alCons(reverse(alCons(it, cur)), acc))
		} else {
			return xaAcrPgGroupLoop(alTail(witems), cap_2, alCons(it, cur), nw, acc)
		}
	}
}

// Group cap for a total weight: total / ntasks, at least 1.
func xaAcrPgCap(tot any, ntasks any) any {
	c := alWrap(alDiv(tot, ntasks))
	if (c < 1) {
		return 1
	} else {
		return c
	}
}

// Partition AIR functions into contiguous weight-balanced groups for ordered pmap-vec dispatch.
func xaAcrPgFnGroups(fns any, ntasks any) any {
	wr := xaAcrPgWeighFns(fns, nil, 0)
	return xaAcrPgGroupLoop(alHead(wr), xaAcrPgCap(alTail(wr), ntasks), nil, 0, nil)
}

// True when a function list is large enough for a parallel ACR phase.
func xaAcrPgP(fns any) any {
	return (xaListLen(fns) >= xaAcrPgMinFns())
}

// pmap-vec worker: audit, rewrite and poll one contiguous group of functions; returns (fns n-fns n-rw n-polls).
// local
func xaAcrPProcChunk(task any) any {
	return xaAcrPProcFns(nth(0, task), nth(1, task), nth(2, task), nth(3, task), nil, 0, 0, 0)
}

// Build the proc-chunk task vector (group user-fns preempt-p poll-inst), one task per group in order.
// local
func xaAcrPMkProcTasks(groups any, userFns any, preemptP any, pollInst any, acc any) any {
	if (groups == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAcrPMkProcTasks(
			alTail(groups),
			userFns,
			preemptP,
			pollInst,
			alCons([]any{alHead(groups), userFns, preemptP, pollInst}, acc),
		)
	}
}

// Concatenate proc-chunk results in group order and sum their function, rewrite and poll counts.
// local
func xaAcrPMergeProc(resVec any, i any, n any, accRev any, nFns any, nRw any, nPolls any) any {
	if (i >= n) {
		return []any{reverse(accRev), nFns, nRw, nPolls}
	} else {
		r := alAt(resVec, i)
		return xaAcrPMergeProc(
			resVec,
			alWrap((i + 1)),
			n,
			xaRevPrepend(nth(0, r), accRev),
			alWrap((nFns + nth(1, r))),
			alWrap((nRw + nth(2, r))),
			alWrap((nPolls + nth(3, r))),
		)
	}
}

// xa-acr-p-proc-fns over contiguous weight-balanced groups in parallel: the same functions, counts and first error.
// local
func xaAcrPProcFnsPar(fns any, userFns any, preemptP any, pollInst any) any {
	if (!alTruthy(xaAcrPgP(fns))) {
		return xaAcrPProcFns(fns, userFns, preemptP, pollInst, nil, 0, 0, 0)
	} else {
		tasks := xaAcrPMkProcTasks(xaAcrPgFnGroups(fns, xaAcrPgNtasks()), userFns, preemptP, pollInst, nil)
		resVec := pmapVec(xaAcrPProcChunk, tasks)
		return xaAcrPMergeProc(resVec, 0, alLen(resVec), nil, 0, 0, 0)
	}
}

// pmap-vec worker: verify one contiguous group of AIR functions against the shared module context, returning
// the reversed diagnostic accumulator xa-air-v-verify-funcs-loop builds.
// local
func xaAcrVerifyChunk(task any) any {
	return xaAirVVerifyFuncsLoop(nth(0, task), nth(1, task), nth(2, task), nth(3, task), nth(4, task), nil)
}

// Build the verify-chunk task vector (group mod-attrs fn-map data-map allow-priv-p) in group order.
// local
func xaAcrMkVerifyTasks(groups any, modAttrs any, fnMap any, dataMap any, allowPrivP any, acc any) any {
	if (groups == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAcrMkVerifyTasks(
			alTail(groups),
			modAttrs,
			fnMap,
			dataMap,
			allowPrivP,
			alCons([]any{alHead(groups), modAttrs, fnMap, dataMap, allowPrivP}, acc),
		)
	}
}

// Stack the reversed per-group accumulators onto acc in group order, as the sequential loop would.
// local
func xaAcrVerifyMerge(resVec any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAcrVerifyMerge(resVec, alWrap((i + 1)), n, xaAppendFast(alAt(resVec, i), acc))
	}
}

// Parallel twin of xa-air-verify-mod-opts: the same module-level data, name and entry-alias checks, then every
// function verified in contiguous parallel groups, returning the identical (ok-p errors) result in order.
func xaAcrVerifyModPar(mod any, allowPrivP any) any {
	funcs := xaAirModFuncs(mod)
	if (!alTruthy(xaAcrPgP(funcs))) {
		return xaAirVerifyModOpts(mod, allowPrivP)
	} else {
		modAttrs := xaAirModAttrs(mod)
		ep := func() any { if ((allowPrivP == nil) && alTruthy(xaAirVHasAttrP(modAttrs, "privileged"))) { return []any{alCat("[AIR verify] ", alCat(alStr(xaAirModName(mod)), ": Module declares privileged attr without allow-privileged-p"))} }; return nil }()
		modPrivP := alAnd(allowPrivP, func() any { return xaAirVHasAttrP(modAttrs, "privileged") })
		dmRes := xaAirVBuildDataMapOpts(xaAirModData(mod), map[any]any{}, modPrivP, ep)
		dataMap := alHead(dmRes)
		fmRes := xaAirVBuildFnMap(funcs, map[any]any{}, alTail(dmRes))
		fnMap := alHead(fmRes)
		e1b := xaAirVCheckAllEntryAliases(funcs, fnMap, map[any]any{}, alTail(fmRes))
		tasks := xaAcrMkVerifyTasks(
			xaAcrPgFnGroups(funcs, xaAcrPgNtasks()),
			modAttrs,
			fnMap,
			dataMap,
			allowPrivP,
			nil,
		)
		resVec := pmapVec(xaAcrVerifyChunk, tasks)
		errs := reverse(xaAcrVerifyMerge(resVec, 0, alLen(resVec), e1b))
		return []any{(errs == nil), errs}
	}
}

// Audit lmod/cmod0b/bclo-refs0 for unsupported features, rewrite actor ops/closures, optionally
// insert entry and loop-header rt_acr_poll calls, fix effects, and verify via stock AIR verifier.
// Large modules audit/rewrite and verify in ordered parallel groups (same result and first error).
func xaAcrAuditAndRewriteMod(lmod any, cmod0b any, bcloRefs0 any, preemptP any) any {
	_d0 := xaAcrPAuditSexpStk([]any{xaAirModData(lmod)}, "lmod-data")
	_d1 := func() any { if (cmod0b == nil) { return true }; return xaAcrPAuditSexpStk([]any{xaCmodXcmdata(cmod0b)}, "cmod-data") }()
	_d2 := func() any { if (cmod0b == nil) { return true }; return xaAcrPAuditSexpStk([]any{xaCmodXcmquos(cmod0b)}, "cmod-quotes") }()
	bcloNew := xaAcrPFilterBcloRefs(bcloRefs0, nil)
	fns0 := xaAirModFuncs(lmod)
	modCaps := func() any { if (cmod0b == nil) { return nil }; return xaCmodCaps(cmod0b) }()
	userFns := xaAcrPFnNameSet(fns0, modCaps, map[any]any{})
	pollInst := xaAcrPMkPollInst()
	pr := xaAcrPProcFnsPar(fns0, userFns, preemptP, pollInst)
	fns1 := xaAirLFixEffectsOpts(nth(0, pr), nil)
	lmodNew := xaAirMkMod(xaAirModName(lmod), xaAirModData(lmod), fns1, xaAirModAttrs(lmod))
	ver := xaAcrVerifyModPar(lmodNew, nil)
	if (nth(0, ver) == nil) {
		panic(alCat("acr-pass: AIR verification failed: ", xaBeX64JoinErrs(nth(1, ver))))
	} else {
		return []any{lmodNew, bcloNew, []any{nth(1, pr), nth(2, pr), nth(3, pr)}}
	}
}

// Lower the 8 stage-1 def chunks in order on this thread, as xa-air-m4b-par-vhl-chunk lowers each chunk, raising
// a chunk's lowering error; returns a list of (hfuncs chunk-data data-kinds) in chunk order.
// local
func xaAcrFrLowerChunks(tasks any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		task := alAt(tasks, i)
		st0 := xaAirLMkSt(nth(2, task), map[any]any{}, nil, nth(0, task))
		st0a := xaAirLStSetOpts(st0, nth(4, task), nil, nil, nth(3, task))
		lr := xaAirLLowerDefsLoop(nth(1, task), st0a, nil)
		if alTruthy(xaAirErrP(lr)) {
			panic(alTail(lr))
		} else {
			chunkData := alTail(alTail(lr))
			return xaAcrFrLowerChunks(
				tasks,
				alWrap((i + 1)),
				n,
				alCons([]any{alHead(alTail(lr)), chunkData, xaAirH2lBuildDataKinds(chunkData, map[any]any{})}, acc),
			)
		}
	}
}

// Concatenate every chunk's lowered functions in chunk order.
// local
func xaAcrFrAllHfns(chunks any, accRev any) any {
	if (chunks == nil) {
		return reverse(accRev)
	} else {
		return xaAcrFrAllHfns(alTail(chunks), xaRevPrepend(nth(0, alHead(chunks)), accRev))
	}
}

// Concatenate every chunk's AIR data in chunk order (the stage-1 module data).
// local
func xaAcrFrAllData(chunks any, accRev any) any {
	if (chunks == nil) {
		return reverse(accRev)
	} else {
		return xaAcrFrAllData(alTail(chunks), xaRevPrepend(nth(1, alHead(chunks)), accRev))
	}
}

// Total size weight of one function group.
// local
func xaAcrFrGroupWeight(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		return xaAcrFrGroupWeight(alTail(fns), alWrap((acc + xaAirHfnWeight(alHead(fns)))))
	}
}

// Push (weight . (canonical-index . task)) for every group of one chunk; returns (next-index . acc).
// local
func xaAcrFrPushGroups(groups any, dk any, ctx any, idx any, acc any) any {
	if (groups == nil) {
		return alCons(idx, acc)
	} else {
		return xaAcrFrPushGroups(
			alTail(groups),
			dk,
			ctx,
			alWrap((idx + 1)),
			alCons(alCons(xaAcrFrGroupWeight(alHead(groups), 0), alCons(idx, alCons(alHead(groups), alCons(dk, ctx)))), acc),
		)
	}
}

// Build the weighted fused-pass tasks of all chunks in canonical (chunk, group) order.
// local
func xaAcrFrMkTasks(chunks any, cap_2 any, ctx any, idx any, acc any) any {
	if (chunks == nil) {
		return reverse(acc)
	} else {
		c := alHead(chunks)
		groups := xaAcrPgGroupLoop(alHead(xaAcrPgWeighFns(nth(0, c), nil, 0)), cap_2, nil, 0, nil)
		r := xaAcrFrPushGroups(groups, nth(2, c), ctx, idx, acc)
		return xaAcrFrMkTasks(alTail(chunks), cap_2, ctx, alHead(r), alTail(r))
	}
}

// Name set of the fused pass, built before the functions are optimized: every function name maps to t, or to its
// hook triple when its base name is a hook stub. It equals the xa-acr-p-fn-name-set map of the canonical path
// whenever every stub passes xa-acr-p-check-hook-stub, which xa-acr-fr-check-stubs applies in the pool.
// local
func xaAcrFrNameSet(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		nm := xaAirFnName(alHead(fns))
		hk := xaAcrPHookInfo(nm)
		return xaAcrFrNameSet(
			alTail(fns),
			xaSbPut(nm, func() any { if (hk == nil) { return true }; return hk }(), acc),
		)
	}
}

// Apply xa-acr-p-check-hook-stub to every optimized, not yet rewritten function of a group that user-fns maps to a
// hook triple (the same function form xa-acr-p-fn-name-set checks on the canonical path); raises on a bad stub.
// local
func xaAcrFrCheckStubs(fns any, userFns any) any {
	if (fns == nil) {
		return true
	} else if pairp(xaSbGetVal(xaAirFnName(alHead(fns)), userFns)) {
		_ok := xaAcrPCheckHookStub(alHead(fns), xaSbGetVal(xaAirFnName(alHead(fns)), userFns))
		return xaAcrFrCheckStubs(alTail(fns), userFns)
	} else {
		return xaAcrFrCheckStubs(alTail(fns), userFns)
	}
}

// pmap-vec worker of the fused pass over one group (fns data-kinds user-fns preempt-p poll-inst bclo-tbl): stock
// AIR-H opt -> H2L -> AIR-L opt, the stage-1 JIT/builtin-closure scans of the optimized functions, the hook-stub
// checks, then the ACR audit/rewrite/poll. Returns (rewritten-fns n-fns n-rw n-polls jit-p bclo-refs-in-first-use-order).
// local
func xaAcrFrChunk(task any) any {
	lfns := xaAirParVhlList(nth(0, task), nth(1, task), nil, nil)
	jitP := alOr(
		xaAirRtAnyJitFnP(lfns),
		func() any {
			return xaAirRtAnyJitRefP(xaAirRtShakeScanModFns(lfns, nil))
		},
	)
	br := xaAirRtCollectFnsBclos(lfns, nth(5, task), map[any]any{}, nil)
	_stubs := xaAcrFrCheckStubs(lfns, nth(2, task))
	pr := xaAcrPProcFns(lfns, nth(2, task), nth(3, task), nth(4, task), nil, 0, 0, 0)
	return []any{nth(0, pr), nth(1, pr), nth(2, pr), nth(3, pr), jitP, reverse(alTail(br))}
}

// Strip weights and canonical indices from LPT-sorted tasks: (task-vec . canonical-index-list).
// local
func xaAcrFrUnzip(sorted any, tasksRev any, idxsRev any) any {
	if (sorted == nil) {
		return alCons(xaAirListToVec(reverse(tasksRev)), reverse(idxsRev))
	} else {
		it := alTail(alHead(sorted))
		return xaAcrFrUnzip(alTail(sorted), alCons(alTail(it), tasksRev), alCons(alHead(it), idxsRev))
	}
}

// Index pool results by canonical task index.
// local
func xaAcrFrIndexRes(resVec any, p any, idxs any, m any) any {
	if (idxs == nil) {
		return m
	} else {
		return xaAcrFrIndexRes(
			resVec,
			alWrap((p + 1)),
			alTail(idxs),
			xaSbPut(alHead(idxs), alAt(resVec, p), m),
		)
	}
}

// Add the builtin-closure labels of one group (in first-use order) to the running first-use set.
// local
func xaAcrFrMergeRefs(refs any, seen any, acc any) any {
	if (refs == nil) {
		return alCons(seen, acc)
	} else if alTruthy(xaSbHasP(alHead(refs), seen)) {
		return xaAcrFrMergeRefs(alTail(refs), seen, acc)
	} else {
		return xaAcrFrMergeRefs(alTail(refs), xaSbPut(alHead(refs), true, seen), alCons(alHead(refs), acc))
	}
}

// Fold group results in canonical order: (rewritten-fns n-fns n-rw n-polls jit-p bclo-seen bclo-acc-rev).
// local
func xaAcrFrFold(rm any, i any, n any, accRev any, nFns any, nRw any, nPolls any, jitP any, seen any, bacc any) any {
	if (i >= n) {
		return []any{reverse(accRev), nFns, nRw, nPolls, jitP, seen, bacc}
	} else {
		r := xaSbGetVal(i, rm)
		mr := xaAcrFrMergeRefs(nth(5, r), seen, bacc)
		return xaAcrFrFold(
			rm,
			alWrap((i + 1)),
			n,
			xaRevPrepend(nth(0, r), accRev),
			alWrap((nFns + nth(1, r))),
			alWrap((nRw + nth(2, r))),
			alWrap((nPolls + nth(3, r))),
			alOr(jitP, func() any { return nth(4, r) }),
			alHead(mr),
			alTail(mr),
		)
	}
}

// Fused parallel front half for a parallel-size stage 1 (see the section comment); raises on any error, which
// xa-acr-front answers by replaying the canonical front half.
// local
func xaAcrFrFast(cmod0 any, topFn any, fnLblMap0 any, preemptP any, jitMsg any) any {
	sr := xaAirLScanCmod(cmod0, topFn, nil)
	if alTruthy(xaAirErrP(sr)) {
		panic(alTail(sr))
	} else {
		defs := nth(1, alTail(sr))
		nDefs := xaListLen(defs)
		tasks := xaAirSplitChunksLoop(
			defs,
			0,
			8,
			alDiv(nDefs, 8),
			alMod(nDefs, 8),
			0,
			1000000,
			nth(0, alTail(sr)),
			topFn,
			xaAirLCmodPureCloP(cmod0, true),
			nil,
			nil,
			nil,
		)
		chunks := xaAcrFrLowerChunks(tasks, 0, alLen(tasks), nil)
		hfns := xaAcrFrAllHfns(chunks, nil)
		modData := xaAcrFrAllData(chunks, nil)
		bcloTbl := xaAirRtBcloTable()
		ctx := []any{xaAcrFrNameSet(hfns, map[any]any{}), preemptP, xaAcrPMkPollInst(), bcloTbl}
		cap_2 := xaAcrPgCap(alTail(xaAcrPgWeighFns(hfns, nil, 0)), xaAcrPgNtasks())
		wtasks := xaAcrFrMkTasks(chunks, cap_2, ctx, 0, nil)
		uz := xaAcrFrUnzip(xaAirWsortDesc(wtasks), nil, nil)
		resVec := pmapVec(xaAcrFrChunk, alHead(uz))
		fr := xaAcrFrFold(
			xaAcrFrIndexRes(resVec, 0, alTail(uz), map[any]any{}),
			0,
			alLen(resVec),
			nil,
			0,
			0,
			0,
			nil,
			map[any]any{},
			nil,
		)
		lfns := nth(0, fr)
		fnLblMap := xaAirRegLiftedLamsLoop(lfns, fnLblMap0, 0)
		cmod0b := xaAirEmitLamClos(lfns, fnLblMap, topFn, cmod0)
		dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
		b1 := xaAirRtScanSexpBclos(modData, bcloTbl, nth(5, fr), nth(6, fr))
		if (alTruthy(nth(4, fr)) || alTruthy(xaAirRtAnyJitRefP(alTail(b1)))) {
			panic(jitMsg)
		} else {
			b2 := xaAirRtScanSexpBclos(xaCmodXcmdata(cmod0b), bcloTbl, alHead(b1), alTail(b1))
			b3 := xaAirRtScanSexpBclos(xaCmodXcmquos(cmod0b), bcloTbl, alHead(b2), alTail(b2))
			_d0 := xaAcrPAuditSexpStk([]any{modData}, "lmod-data")
			_d1 := xaAcrPAuditSexpStk([]any{xaCmodXcmdata(cmod0b)}, "cmod-data")
			_d2 := xaAcrPAuditSexpStk([]any{xaCmodXcmquos(cmod0b)}, "cmod-quotes")
			bcloNew := xaAcrPFilterBcloRefs(reverse(alTail(b3)), nil)
			lmod1 := xaAirMkMod("module", modData, xaAirLFixEffectsOpts(lfns, nil), []any{"target-independent"})
			ver := xaAcrVerifyModPar(lmod1, nil)
			if (nth(0, ver) == nil) {
				panic(alCat("acr-pass: AIR verification failed: ", xaBeX64JoinErrs(nth(1, ver))))
			} else {
				return []any{
					topFn,
					fnLblMap,
					cmod0b,
					dataMap,
					lmod1,
					bcloNew,
					[]any{nth(1, fr), nth(2, fr), nth(3, fr)},
				}
			}
		}
	}
}

// Canonical front half from a prepared module: the stock stage-1 body after frontend preparation (parallel
// 8-chunk or sequential lowering exactly as xa-air-m4b-stage1-user), the JIT-host rejection with jit-msg, and
// xa-acr-audit-and-rewrite-mod. Returns (top-fn fn-lbl-map cmod0b data-map lmod1 bclo-refs1 stats).
// local
func xaAcrFrSeq(cmod0 any, topFn any, fnLblMap0 any, parP any, preemptP any, jitMsg any) any {
	resPr := func() any {
		if alTruthy(parP) {
			sr := xaAirLScanCmod(cmod0, topFn, nil)
			if alTruthy(xaAirErrP(sr)) {
				panic(alTail(sr))
			} else {
				fnSigs := nth(0, alTail(sr))
				defs := nth(1, alTail(sr))
				pureClo := xaAirLCmodPureCloP(cmod0, true)
				nDefs := xaListLen(defs)
				nworkers := 8
				qd := alDiv(nDefs, nworkers)
				rd := alMod(nDefs, nworkers)
				tasks := xaAirSplitChunksLoop(
					defs,
					0,
					nworkers,
					qd,
					rd,
					0,
					1000000,
					fnSigs,
					topFn,
					pureClo,
					nil,
					nil,
					nil,
				)
				resVec := pmapVec(xaAirM4bParVhlChunk, tasks)
				mpr := xaAirMergeLowerChunks(resVec, 0, nil, nil)
				lfuncs := alHead(mpr)
				modData := alTail(mpr)
				fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
				cmod0b := xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0)
				dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
				lmod := xaAirMkMod("module", modData, lfuncs, []any{"target-independent"})
				return []any{fnLblMap, cmod0b, dataMap, lmod}
			}
		} else {
			lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
			hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
			hfuncs0 := xaAirModFuncs(hmod)
			modData := xaAirModData(hmod)
			fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
			cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
			dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
			lmod := xaAirOptCompileHmod(nil, hmod)
			return []any{fnLblMap, cmod0b, dataMap, lmod}
		}
	}()
	fnLblMap := nth(0, resPr)
	cmod0b := nth(1, resPr)
	lmod := nth(3, resPr)
	if alTruthy(xaAirRtModUsesJitP(lmod)) {
		panic(jitMsg)
	} else {
		passRes := xaAcrAuditAndRewriteMod(lmod, cmod0b, xaAirRtCollectBcloRefs(lmod, cmod0b), preemptP)
		return []any{topFn, fnLblMap, cmod0b, nth(2, resPr), nth(0, passRes), nth(1, passRes), nth(2, passRes)}
	}
}

// ACR front half shared by the x86-64 and AArch64 pipelines: prepare the user module once (as stock stage 1 does),
// then take the fused parallel fast path for parallel-size programs, replaying the canonical front half on any
// fast-path error; returns (top-fn fn-lbl-map cmod0b data-map lmod1 bclo-refs1 stats).
// !caps: (!jit !io !try)
func xaAcrFront(forms any, o2P any, preemptP any, jitMsg any) any {
	cmod00 := xaAirPrepCmodOpts(forms, "all", true, nil, true, o2P, nil, nil, true)
	cmod0 := func() any { if alTruthy(preemptP) { return xaCmodWithAcrPreempt(cmod00) }; return cmod00 }()
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	sb := xaCmodSandboxP(cmod0)
	parP := ((sb == nil) && (xaCmodCaps(cmod0) == nil) && (nF0 >= 160))
	if (!alTruthy(parP)) {
		return xaAcrFrSeq(cmod0, topFn, fnLblMap0, nil, preemptP, jitMsg)
	} else {
		r := xaTry(
			func() any {
				return xaAcrFrFast(cmod0, topFn, fnLblMap0, preemptP, jitMsg)
			},
		)
		if alEq(alAt(r, 0), alSym("ok")) {
			return alAt(r, 1)
		} else {
			return xaAcrFrSeq(cmod0, topFn, fnLblMap0, true, preemptP, jitMsg)
		}
	}
}

// Return t iff external jump target lbl is a known noreturn error trap or unwind/guard exit.
// local
func xaAcrCfgKnownTrapP(lbl any) any {
	return alAnd(
		stringp(lbl),
		func() any {
			return alOr(
				xaAcrPStartsWithP(lbl, "rt_err_"),
				func() any {
					return alOr(
						xaAcrPStartsWithP(lbl, "rt_prim_oob"),
						func() any {
							return alOr(
								xaAcrPStartsWithP(lbl, "rt_tail_guard"),
								func() any {
									return (alEqual(lbl, "rt_div_zero") ||
										alEqual(lbl, "rt_fatal_str") ||
										alEqual(lbl, "rt_gc_oom") ||
										alEqual(lbl, "rt_sb_stack_err") ||
										alEqual(lbl, "rt_sb_cap_err") ||
										alEqual(lbl, "rt_sandbox_fuel_err") ||
										alEqual(lbl, "rt_b_error") ||
										alEqual(lbl, "rt_unwind_return"))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Update jump-table register tracking state across one non-terminating instruction using a strict
// whitelist matching xa-be-x64-emit-switch-jtbl so no clobber can spoof a jump-table dispatch.
// local
func xaAcrCfgStepJtbl(op any, ins any, jst any) any {
	if (op == 15) {
		r := nth(1, ins)
		lbl := nth(2, ins)
		if (stringp(lbl) && alTruthy(xaAcrPStartsWithP(lbl, "xjtbl_"))) {
			return []any{alSym("lea"), r, lbl}
		} else {
			return nil
		}
	} else if (op == 44) {
		dst := nth(1, ins)
		base := nth(2, ins)
		if (pairp(jst) && alEq(alHead(jst), alSym("lea")) && (nth(1, jst) == dst) && (nth(1, jst) == base)) {
			return []any{alSym("loaded"), dst, nth(2, jst)}
		} else {
			return nil
		}
	} else if ((op == 1) ||
		((op == 2) && (nth(2, ins) == 5)) ||
		(op == 4) ||
		(((op == 163) || (op == 27)) && (nth(1, ins) == nth(2, ins)))) {
		if (pairp(jst) && alEq(alHead(jst), alSym("loaded")) && (!(nth(1, jst) == nth(1, ins)))) {
			return jst
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Exact 10-byte x86-64 GS-mode reduction decrement: sub qword ptr gs:[122880], 1.
func xaAcrInlineDecBytesGs() any {
	return bytesConcat([]any{bytesU32(746801253), bytesByte(37), bytesU32(122880), bytesByte(1)})
}

// Exact 8-byte x86-64 tc-r15 reduction decrement: sub qword ptr [r15 + 122880], 1.
func xaAcrInlineDecBytesR15() any {
	return bytesConcat([]any{bytesByte(73), bytesByte(131), bytesByte(175), bytesU32(122880), bytesByte(1)})
}

// Extract the function's entry label string for globally unique inline-poll local labels, falling back to fname.
// local
func xaAcrFnPollTag(ir any, fname any) any {
	if (pairp(ir) &&
		pairp(alHead(ir)) &&
		(alEqual(alHead(alHead(ir)), 0) || alEq(alHead(alHead(ir)), alSym("lbl"))) &&
		pairp(alTail(alHead(ir))) &&
		stringp(nth(1, alHead(ir)))) {
		return nth(1, alHead(ir))
	} else {
		return fname
	}
}

// Rewrite every (9 "rt_acr_poll") in normalized x86-64 IR into an inline 2-instruction decrement+jcc
// fast path with a cold (call "rt_acr_poll_slow") stub appended at the function tail.
// local
func xaAcrInlinePollX64Loop(xs any, tag any, decB any, idx any, acc any, stubs any, orig any) any {
	if (xs == nil) {
		if (stubs == nil) {
			return orig
		} else {
			return xaAppendFast(reverse(acc), reverse(stubs))
		}
	} else {
		ins := alHead(xs)
		if (pairp(ins) &&
			alEqual(alHead(ins), 9) &&
			pairp(alTail(ins)) &&
			alEqual(nth(1, ins), "rt_acr_poll")) {
			sfx := alCat(tag, alCat("_", alStr(idx)))
			coldLbl := alCat(".Lacr_p_", sfx)
			resLbl := alCat(".Lacr_pr_", sfx)
			acc1 := alCons([]any{0, resLbl}, alCons([]any{5, "le", coldLbl}, alCons([]any{48, decB}, acc)))
			st1 := alCons([]any{7, resLbl}, alCons([]any{9, "rt_acr_poll_slow"}, alCons([]any{0, coldLbl}, stubs)))
			return xaAcrInlinePollX64Loop(alTail(xs), tag, decB, alWrap((idx + 1)), acc1, st1, orig)
		} else {
			return xaAcrInlinePollX64Loop(alTail(xs), tag, decB, idx, alCons(ins, acc), stubs, orig)
		}
	}
}

// Inline preemption fast paths in compiled x86-64 user function IR (GS mode when r15-p is nil, tc-r15 when truthy).
func xaAcrInlinePollX64(ir any, fname any, r15P any) any {
	return xaAcrInlinePollX64Loop(
		ir,
		xaAcrFnPollTag(ir, fname),
		func() any { if alTruthy(r15P) { return xaAcrInlineDecBytesR15() }; return xaAcrInlineDecBytesGs() }(),
		0,
		nil,
		nil,
		ir,
	)
}

// Rewrite every (bl "rt_acr_poll") in AArch64 user IR into an inline TC+122880 decrement+bcond fast path
// using IP0/IP1 scratch regs (x16/x17) with a cold (bl "rt_acr_poll_slow") stub appended at the function tail.
// local
func xaAcrInlinePollA64Loop(xs any, tag any, idx any, acc any, stubs any, orig any) any {
	if (xs == nil) {
		if (stubs == nil) {
			return orig
		} else {
			return xaAppendFast(reverse(acc), reverse(stubs))
		}
	} else {
		ins := alHead(xs)
		if (pairp(ins) &&
			alEq(alHead(ins), alSym("bl")) &&
			pairp(alTail(ins)) &&
			alEqual(nth(1, ins), "rt_acr_poll")) {
			sfx := alCat(tag, alCat("_", alStr(idx)))
			coldLbl := alCat(".Lacr_p_", sfx)
			resLbl := alCat(".Lacr_pr_", sfx)
			acc1 := alCons([]any{alSym("lbl"), resLbl}, alCons([]any{alSym("bcond"), "le", coldLbl}, alCons([]any{alSym("str-x"), 17, 16, 0}, alCons([]any{alSym("subs-i"), 17, 17, 1}, alCons([]any{alSym("ldr-x"), 17, 16, 0}, alCons([]any{alSym("add-i12"), 16, 28, 30}, acc))))))
			st1 := alCons([]any{alSym("b"), resLbl}, alCons([]any{alSym("bl"), "rt_acr_poll_slow"}, alCons([]any{alSym("lbl"), coldLbl}, stubs)))
			return xaAcrInlinePollA64Loop(alTail(xs), tag, alWrap((idx + 1)), acc1, st1, orig)
		} else {
			return xaAcrInlinePollA64Loop(alTail(xs), tag, idx, alCons(ins, acc), stubs, orig)
		}
	}
}

// Inline preemption fast paths in compiled AArch64 user function IR.
func xaAcrInlinePollA64(ir any, fname any) any {
	return xaAcrInlinePollA64Loop(ir, xaAcrFnPollTag(ir, fname), 0, nil, nil, ir)
}

// True iff normalized x86-64 instruction ins is the exact active-mode reduction decrement byte sequence.
// local
func xaAcrCfgInlineDecP(ins any, decB any) any {
	return (pairp(ins) &&
		(alHead(ins) == 48) &&
		pairp(alTail(ins)) &&
		stringp(nth(1, ins)) &&
		alEqual(nth(1, ins), decB))
}

// Pre-scan normalized x86-64 IR for exact cold poll stubs: (0 .L...) (9 "rt_acr_poll_slow") (7|8 resume-lbl).
// Duplicate or malformed label definitions are marked 'bad so no spoofed stub can ever validate a poll site.
// local
func xaAcrCfgScanColdStubs(xs any, addrRefs any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		ins := alHead(xs)
		rest := alTail(xs)
		if (pairp(ins) && (alHead(ins) == 0) && pairp(alTail(ins))) {
			lbl := nth(1, ins)
			if alTruthy(xaSbHasP(lbl, cm)) {
				return xaAcrCfgScanColdStubs(rest, addrRefs, xaSbPut(lbl, alSym("bad"), cm))
			} else if (stringp(lbl) &&
				alTruthy(xaAcrPStartsWithP(lbl, ".L")) &&
				(!(alTruthy(xaSbHasP(lbl, addrRefs)))) &&
				pairp(rest) &&
				pairp(alTail(rest)) &&
				alEqual(alHead(rest), []any{9, "rt_acr_poll_slow"}) &&
				pairp(alHead(alTail(rest))) &&
				(alEqual(alHead(alHead(alTail(rest))), 7) || alEqual(alHead(alHead(alTail(rest))), 8)) &&
				pairp(alTail(alHead(alTail(rest)))) &&
				alTruthy(xaAcrCfgLocalLblP(nth(1, alHead(alTail(rest)))))) {
				return xaAcrCfgScanColdStubs(
					rest,
					addrRefs,
					xaSbPut(lbl, alCons(alSym("ok"), nth(1, alHead(alTail(rest)))), cm),
				)
			} else {
				return xaAcrCfgScanColdStubs(rest, addrRefs, xaSbPut(lbl, alSym("bad"), cm))
			}
		} else {
			return xaAcrCfgScanColdStubs(rest, addrRefs, cm)
		}
	}
}

// Match a verified x86-64 inline poll fast path: exact dec + (5|6 "le" cold) + (0 resume) with matching cold stub.
// Returns resume-lbl on exact match, or nil.
// local
func xaAcrCfgMatchInlinePoll(ins any, rest any, coldMap any, decB any) any {
	if (alTruthy(xaAcrCfgInlineDecP(ins, decB)) && pairp(rest) && pairp(alTail(rest))) {
		jins := alHead(rest)
		lins := alHead(alTail(rest))
		if (pairp(jins) &&
			(alEqual(alHead(jins), 5) || alEqual(alHead(jins), 6)) &&
			pairp(alTail(jins)) &&
			alEqual(nth(1, jins), "le") &&
			pairp(alTail(alTail(jins))) &&
			pairp(lins) &&
			alEqual(alHead(lins), 0) &&
			pairp(alTail(lins))) {
			coldLbl := nth(2, jins)
			resLbl := nth(1, lins)
			st := xaSbGetVal(coldLbl, coldMap)
			if (pairp(st) && alEq(alHead(st), alSym("ok")) && alEqual(alTail(st), resLbl)) {
				return resLbl
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Construct a raw machine basic block record before local-label resolution:
// (list bid icnt poll-p term-kind term-arg fall-p lbls-rev).
// local
func xaAcrCfgMkRaw(bid any, icnt any, pollP any, tkind any, targ any, fallP any, lblsRev any) any {
	return []any{bid, icnt, pollP, tkind, targ, fallP, lblsRev}
}

// Partition normalized x86-64 IR into machine basic blocks, splitting immediately after every
// (call "rt_acr_poll") or verified inline decrement+jcc+cold-stub poll so every poll-free path is exact.
// local
func xaAcrCfgSplit(xs any, bid any, icnt any, jst any, lblsRev any, lblMap any, rawAcc any, coldMap any, decB any) any {
	if (xs == nil) {
		if ((icnt > 0) || (!(lblsRev == nil))) {
			return alCons(reverse(alCons(xaAcrCfgMkRaw(bid, icnt, nil, alSym("none"), nil, nil, lblsRev), rawAcc)), lblMap)
		} else {
			return alCons(reverse(rawAcc), lblMap)
		}
	} else {
		ins := alHead(xs)
		rest := alTail(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return -1 }()
		inRes := func() any { if (op == 48) { return xaAcrCfgMatchInlinePoll(ins, rest, coldMap, decB) }; return nil }()
		if (!(inRes == nil)) {
			blk := xaAcrCfgMkRaw(bid, alWrap((icnt + 2)), true, alSym("poll"), nil, nil, lblsRev)
			nbid := alWrap((bid + 1))
			return xaAcrCfgSplit(
				alTail(alTail(rest)),
				nbid,
				0,
				nil,
				[]any{inRes},
				xaSbPut(inRes, nbid, lblMap),
				alCons(blk, rawAcc),
				coldMap,
				decB,
			)
		} else if (op == 0) {
			lbl := nth(1, ins)
			if (icnt > 0) {
				blk := xaAcrCfgMkRaw(bid, icnt, nil, alSym("fall"), nil, true, lblsRev)
				nbid := alWrap((bid + 1))
				return xaAcrCfgSplit(
					rest,
					nbid,
					0,
					nil,
					[]any{lbl},
					xaSbPut(lbl, nbid, lblMap),
					alCons(blk, rawAcc),
					coldMap,
					decB,
				)
			} else {
				return xaAcrCfgSplit(
					rest,
					bid,
					0,
					nil,
					alCons(lbl, lblsRev),
					xaSbPut(lbl, bid, lblMap),
					rawAcc,
					coldMap,
					decB,
				)
			}
		} else if ((op == 50) || (op == 51) || (op == 191)) {
			return xaAcrCfgSplit(rest, bid, icnt, jst, lblsRev, lblMap, rawAcc, coldMap, decB)
		} else if (op == 9) {
			tgt := nth(1, ins)
			nic := alWrap((icnt + 1))
			if alEqual(tgt, "rt_acr_poll") {
				blk := xaAcrCfgMkRaw(bid, nic, true, alSym("poll"), nil, nil, lblsRev)
				return xaAcrCfgSplit(rest, alWrap((bid + 1)), 0, nil, nil, lblMap, alCons(blk, rawAcc), coldMap, decB)
			} else if alTruthy(xaAcrCfgKnownTrapP(tgt)) {
				hasUd2 := (pairp(rest) && pairp(alHead(rest)) && (alHead(alHead(rest)) == 75))
				rest1 := func() any { if alTruthy(hasUd2) { return alTail(rest) }; return rest }()
				nic1 := func() any { if alTruthy(hasUd2) { return alWrap((nic + 1)) }; return nic }()
				blk := xaAcrCfgMkRaw(bid, nic1, nil, alSym("trap"), tgt, nil, lblsRev)
				return xaAcrCfgSplit(rest1, alWrap((bid + 1)), 0, nil, nil, lblMap, alCons(blk, rawAcc), coldMap, decB)
			} else {
				return xaAcrCfgSplit(rest, bid, nic, nil, lblsRev, lblMap, rawAcc, coldMap, decB)
			}
		} else if ((op == 5) || (op == 6)) {
			blk := xaAcrCfgMkRaw(bid, alWrap((icnt + 1)), nil, alSym("jcc"), nth(2, ins), true, lblsRev)
			return xaAcrCfgSplit(rest, alWrap((bid + 1)), 0, nil, nil, lblMap, alCons(blk, rawAcc), coldMap, decB)
		} else if ((op == 7) || (op == 8)) {
			blk := xaAcrCfgMkRaw(bid, alWrap((icnt + 1)), nil, alSym("jmp"), nth(1, ins), nil, lblsRev)
			return xaAcrCfgSplit(rest, alWrap((bid + 1)), 0, nil, nil, lblMap, alCons(blk, rawAcc), coldMap, decB)
		} else if (op == 21) {
			blk := xaAcrCfgMkRaw(bid, alWrap((icnt + 1)), nil, alSym("ret"), nil, nil, lblsRev)
			return xaAcrCfgSplit(rest, alWrap((bid + 1)), 0, nil, nil, lblMap, alCons(blk, rawAcc), coldMap, decB)
		} else if (op == 60) {
			r := nth(1, ins)
			isJtbl := (pairp(jst) && alEq(alHead(jst), alSym("loaded")) && (nth(1, jst) == r))
			blk := xaAcrCfgMkRaw(
				bid,
				alWrap((icnt + 1)),
				nil,
				func() any { if alTruthy(isJtbl) { return alSym("jtbl") }; return alSym("jmp-r") }(),
				func() any { if alTruthy(isJtbl) { return nth(2, jst) }; return r }(),
				nil,
				lblsRev,
			)
			return xaAcrCfgSplit(rest, alWrap((bid + 1)), 0, nil, nil, lblMap, alCons(blk, rawAcc), coldMap, decB)
		} else {
			return xaAcrCfgSplit(
				rest,
				bid,
				alWrap((icnt + 1)),
				xaAcrCfgStepJtbl(op, ins, jst),
				lblsRev,
				lblMap,
				rawAcc,
				coldMap,
				decB,
			)
		}
	}
}

// True iff any label in lbls starts with pfx.
// local
func xaAcrCfgLblsHasPfxP(lbls any, pfx any) any {
	if (lbls == nil) {
		return nil
	} else if alTruthy(xaAcrPStartsWithP(alHead(lbls), pfx)) {
		return true
	} else {
		return xaAcrCfgLblsHasPfxP(alTail(lbls), pfx)
	}
}

// Collect local block IDs for one switch jump table starting immediately after its jmp-r block:
// contiguous xjta_* trampoline blocks up through the switch's xjtd_* default block.
// local
func xaAcrCfgScanLocalJtbl(rawVec any, i any, nb any, acc any) any {
	if (i >= nb) {
		return reverse(acc)
	} else {
		lbls := nth(6, alAt(rawVec, i))
		if alTruthy(xaAcrCfgLblsHasPfxP(lbls, "xjta_")) {
			return xaAcrCfgScanLocalJtbl(rawVec, alWrap((i + 1)), nb, alCons(i, acc))
		} else if alTruthy(xaAcrCfgLblsHasPfxP(lbls, "xjtd_")) {
			return reverse(alCons(i, acc))
		} else if alTruthy(xaAcrCfgLblsHasPfxP(lbls, ".Lswdr_")) {
			return xaAcrCfgScanLocalJtbl(rawVec, alWrap((i + 1)), nb, acc)
		} else {
			return reverse(acc)
		}
	}
}

// Fallback: collect all block IDs in the function carrying any xjta_* or xjtd_* label.
// local
func xaAcrCfgAllJtblTargets(rawVec any, i any, nb any, acc any) any {
	if (i >= nb) {
		return reverse(acc)
	} else {
		lbls := nth(6, alAt(rawVec, i))
		if (alTruthy(xaAcrCfgLblsHasPfxP(lbls, "xjta_")) || alTruthy(xaAcrCfgLblsHasPfxP(lbls, "xjtd_"))) {
			return xaAcrCfgAllJtblTargets(rawVec, alWrap((i + 1)), nb, alCons(i, acc))
		} else {
			return xaAcrCfgAllJtblTargets(rawVec, alWrap((i + 1)), nb, acc)
		}
	}
}

// Append block ID dst to succs if not already present.
// local
func xaAcrCfgAddSucc(dst any, succs any) any {
	if alTruthy(xaAirVInListP(dst, succs)) {
		return succs
	} else {
		return alCons(dst, succs)
	}
}

// Walk newly prepended cmod .data entries (from cur down to stop-tail) and map each xjtbl_* label
// to its list of target label strings for exact post-RA x86-64 jump-table CFG verification.
func xaAcrExtractJtbls(cur any, stopTail any, tgts any, acc any) any {
	if ((cur == nil) || alEq(cur, stopTail)) {
		return acc
	} else {
		it := alHead(cur)
		op := func() any { if (pairp(it) && numberp(alHead(it))) { return alHead(it) }; return -1 }()
		if ((op == 47) && pairp(alTail(it)) && stringp(nth(1, it))) {
			return xaAcrExtractJtbls(alTail(cur), stopTail, alCons(nth(1, it), tgts), acc)
		} else if ((op == 0) &&
			pairp(alTail(it)) &&
			stringp(nth(1, it)) &&
			alTruthy(xaAcrPStartsWithP(nth(1, it), "xjtbl_"))) {
			return xaAcrExtractJtbls(alTail(cur), stopTail, nil, xaSbPut(nth(1, it), tgts, acc))
		} else {
			return xaAcrExtractJtbls(alTail(cur), stopTail, nil, acc)
		}
	}
}

// Resolve a table's target labels to unique blocks, including repeated default slots and aliases.
// local
func xaAcrCfgResolveJtblTgts(tgts any, lblMap any, fnName any, tlbl any, seen any, acc any) any {
	if (tgts == nil) {
		return reverse(acc)
	} else {
		bid := xaSbGetVal(alHead(tgts), lblMap)
		if (bid == nil) {
			panic(xaCat4("acr-cfg: jump table ", tlbl, " references unknown label in ", fnName))
		} else if alTruthy(xaSbHasP(bid, seen)) {
			return xaAcrCfgResolveJtblTgts(alTail(tgts), lblMap, fnName, tlbl, seen, acc)
		} else {
			return xaAcrCfgResolveJtblTgts(
				alTail(tgts),
				lblMap,
				fnName,
				tlbl,
				xaSbPut(bid, true, seen),
				alCons(bid, acc),
			)
		}
	}
}

// Resolve raw machine blocks into (list icnt-vec succs-vec ext-vec) representing the poll-free CFG.
// local
func xaAcrCfgResolve(rawVec any, i any, nb any, lblMap any, jtblMap any, fnName any, icAcc any, scAcc any, exAcc any) any {
	if (i >= nb) {
		return []any{
			xaAirListToVec(reverse(icAcc)),
			xaAirListToVec(reverse(scAcc)),
			xaAirListToVec(reverse(exAcc)),
		}
	} else {
		rb := alAt(rawVec, i)
		icnt := nth(1, rb)
		pollP := nth(2, rb)
		tkind := nth(3, rb)
		targ := nth(4, rb)
		fallP := nth(5, rb)
		nextBid := alWrap((i + 1))
		s0 := func() any { if ((!alTruthy(pollP)) && alTruthy(fallP) && (nextBid < nb)) { return []any{nextBid} }; return nil }()
		res := func() any {
			if alTruthy(pollP) {
				return alCons(nil, nil)
			} else if (alEq(tkind, alSym("jmp")) || alEq(tkind, alSym("jcc"))) {
				hit := xaSbGet(targ, lblMap)
				if (!(hit == nil)) {
					return alCons(xaAcrCfgAddSucc(alTail(hit), s0), nil)
				} else if alTruthy(xaAcrCfgKnownTrapP(targ)) {
					return alCons(s0, nil)
				} else {
					return alCons(s0, targ)
				}
			} else if alEq(tkind, alSym("jtbl")) {
				jhit := func() any { if (jtblMap == nil) { return nil }; return xaSbGet(targ, jtblMap) }()
				if (!(jhit == nil)) {
					tgts := xaAcrCfgResolveJtblTgts(alTail(jhit), lblMap, fnName, alStr(targ), nil, nil)
					if (tgts == nil) {
						panic(alCat("acr-cfg: empty jump table ", alCat(alStr(targ), alCat(" in ", fnName))))
					} else {
						return alCons(tgts, nil)
					}
				} else if (!(jtblMap == nil)) {
					panic(xaCat4("acr-cfg: jump table ", alStr(targ), " missing from .data metadata in ", fnName))
				} else {
					loc := xaAcrCfgScanLocalJtbl(rawVec, nextBid, nb, nil)
					tgts := func() any { if (!(loc == nil)) { return loc }; return xaAcrCfgAllJtblTargets(rawVec, 0, nb, nil) }()
					if (tgts == nil) {
						panic(alCat("acr-cfg: switch jump table has no local xjta_/xjtd_ targets in ", fnName))
					} else {
						return alCons(tgts, nil)
					}
				}
			} else if alEq(tkind, alSym("jmp-r")) {
				return alCons(nil, alCat("jmp-r:", alStr(targ)))
			} else {
				return alCons(s0, nil)
			}
		}()
		return xaAcrCfgResolve(
			rawVec,
			alWrap((i + 1)),
			nb,
			lblMap,
			jtblMap,
			fnName,
			alCons(icnt, icAcc),
			alCons(alHead(res), scAcc),
			alCons(alTail(res), exAcc),
		)
	}
}

// Mark every target in succs as having at least one incoming CFG edge.
// local
func xaAcrCfgMarkSuccs(succs any, hasIn any) any {
	if (succs == nil) {
		return hasIn
	} else {
		return xaAcrCfgMarkSuccs(alTail(succs), xaSbPut(alHead(succs), true, hasIn))
	}
}

// Build set of blocks with at least one incoming edge (including fallthrough from poll blocks).
// local
func xaAcrCfgCollectIndeg(rawVec any, succsV any, i any, nb any, hasIn any) any {
	if (i >= nb) {
		return hasIn
	} else {
		rb := alAt(rawVec, i)
		pollP := nth(2, rb)
		has1 := xaAcrCfgMarkSuccs(alAt(succsV, i), hasIn)
		has2 := func() any { if (alTruthy(pollP) && (alWrap((i + 1)) < nb)) { return xaSbPut(alWrap((i + 1)), true, has1) }; return has1 }()
		return xaAcrCfgCollectIndeg(rawVec, succsV, alWrap((i + 1)), nb, has2)
	}
}

// True iff lbl is function-local: a number (the encoder resolves numeric labels only inside their own
// function) or a ".L" string. Any other string label is global and can be entered from outside.
// local
func xaAcrCfgLocalLblP(lbl any) any {
	return alOr(numberp(lbl), func() any { return xaAcrPStartsWithP(lbl, ".L") })
}

// True iff a block's labels include a global entry label other than an xjta_/xjtd_ jump-table target, which
// is entered only through a jtbl edge (enforced by xa-acr-cfg-check-jtbl-covered).
// local
func xaAcrCfgLblsGlobalP(lbls any) any {
	if (lbls == nil) {
		return nil
	} else if ((!alTruthy(xaAcrCfgLocalLblP(alHead(lbls)))) &&
		(!(alTruthy(xaAcrPStartsWithP(alHead(lbls), "xjta_")))) &&
		(!(alTruthy(xaAcrPStartsWithP(alHead(lbls), "xjtd_"))))) {
		return true
	} else {
		return xaAcrCfgLblsGlobalP(alTail(lbls))
	}
}

// Add every string operand of one instruction to refs. A string always names a label; a number in a non-label
// op is a register or an immediate that the encoder never resolves as a label.
// local
func xaAcrCfgAddStrOperands(ops any, refs any) any {
	if (ops == nil) {
		return refs
	} else if stringp(alHead(ops)) {
		return xaAcrCfgAddStrOperands(alTail(ops), xaSbPut(alHead(ops), true, refs))
	} else {
		return xaAcrCfgAddStrOperands(alTail(ops), refs)
	}
}

// Collect address-taken labels over every instruction, dead blocks included: the label operand of each non-branch
// label op (call 9, lea/load/store-rip 15-17, quad-label 47) plus any string operand of other non-label ops. A
// catch frame's handler lea makes its landing pad enterable by runtime unwind. Branch targets (ops 5-8) are CFG
// edges, not entries, and label definitions (op 0) are not references.
// local
func xaAcrCfgAddrRefs(xs any, refs any) any {
	if (xs == nil) {
		return refs
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return -1 }()
		if ((op <= 0) || (op == 5) || (op == 6) || (op == 7) || (op == 8)) {
			return xaAcrCfgAddrRefs(alTail(xs), refs)
		} else if ((op == 15) || (op == 16)) {
			return xaAcrCfgAddrRefs(alTail(xs), xaSbPut(nth(2, ins), true, refs))
		} else if ((op == 9) || (op == 17) || (op == 47)) {
			return xaAcrCfgAddrRefs(alTail(xs), xaSbPut(nth(1, ins), true, refs))
		} else {
			return xaAcrCfgAddrRefs(alTail(xs), xaAcrCfgAddStrOperands(alTail(ins), refs))
		}
	}
}

// True iff any label in lbls is in the address-taken label set refs.
// local
func xaAcrCfgLblsInRefsP(lbls any, refs any) any {
	if (lbls == nil) {
		return nil
	} else if alTruthy(xaSbHasP(alHead(lbls), refs)) {
		return true
	} else {
		return xaAcrCfgLblsInRefsP(alTail(lbls), refs)
	}
}

// Collect the poll-free entry roots: block 0, every block with a global entry label, and every block with an
// address-taken label, regardless of incoming edges. An edge from a dead block or a polled path never shields a
// landing pad that runtime unwind enters directly. An unreferenced local label (dead code left behind by -O2
// jump threading) never executes, so its block is not a root.
// local
func xaAcrCfgCollectRoots(rawVec any, i any, nb any, refs any, acc any) any {
	if (i >= nb) {
		return reverse(acc)
	} else {
		lbls := nth(6, alAt(rawVec, i))
		if ((i == 0) || alTruthy(xaAcrCfgLblsGlobalP(lbls)) || alTruthy(xaAcrCfgLblsInRefsP(lbls, refs))) {
			return xaAcrCfgCollectRoots(rawVec, alWrap((i + 1)), nb, refs, alCons(i, acc))
		} else {
			return xaAcrCfgCollectRoots(rawVec, alWrap((i + 1)), nb, refs, acc)
		}
	}
}

// Fail closed if any xjta_/xjtd_ jump-table target block was not claimed by at least one jtbl edge.
// local
func xaAcrCfgCheckJtblCovered(rawVec any, i any, nb any, hasIn any, fnName any) any {
	if (i >= nb) {
		return true
	} else {
		lbls := nth(6, alAt(rawVec, i))
		if ((alTruthy(xaAcrCfgLblsHasPfxP(lbls, "xjta_")) || alTruthy(xaAcrCfgLblsHasPfxP(lbls, "xjtd_"))) &&
			(!(alTruthy(xaSbHasP(i, hasIn))))) {
			panic(xaCat4("acr-cfg: unclaimed jump-table target in ", fnName, " at block ", alStr(i)))
		} else {
			return xaAcrCfgCheckJtblCovered(rawVec, alWrap((i + 1)), nb, hasIn, fnName)
		}
	}
}

// Iterative reachability from root blocks over the poll-free CFG; fail closed on any external tail-jump.
// local
func xaAcrCfgCheckEntryTail(stk any, seen any, succsV any, extV any, fnName any) any {
	if (stk == nil) {
		return true
	} else {
		u := alHead(stk)
		rest := alTail(stk)
		if alTruthy(xaSbHasP(u, seen)) {
			return xaAcrCfgCheckEntryTail(rest, seen, succsV, extV, fnName)
		} else {
			ext := alAt(extV, u)
			if (!(ext == nil)) {
				panic(xaCat4("acr-cfg: unpolled external tail-jump in ", fnName, " -> ", ext))
			} else {
				return xaAcrCfgCheckEntryTail(
					xaAppendFast(alAt(succsV, u), rest),
					xaSbPut(u, true, seen),
					succsV,
					extV,
					fnName,
				)
			}
		}
	}
}

// Reject a poll-free cycle and compute longest paths in one DFS. A node absent from state is
// unvisited, -1 is on the current DFS stack, and a nonnegative entry is its finished path length.
// local
func xaAcrCfgDfsPaths(stk any, state any, mx any, icntV any, succsV any, fnName any, prefix any) any {
	if (stk == nil) {
		return alCons(state, mx)
	} else {
		top := alHead(stk)
		u := alHead(top)
		best := nth(1, top)
		rem := alTail(alTail(top))
		rest := alTail(stk)
		if (rem == nil) {
			du := alWrap((alAt(icntV, u) + best))
			parent := func() any { if (rest == nil) { return nil }; return alHead(rest) }()
			next := func() any { if ((!(parent == nil)) && (du > nth(1, parent))) { return alCons(alCons(alHead(parent), alCons(du, alTail(alTail(parent)))), alTail(rest)) }; return rest }()
			return xaAcrCfgDfsPaths(
				next,
				xaSbPut(u, du, state),
				func() any { if (du > mx) { return du }; return mx }(),
				icntV,
				succsV,
				fnName,
				prefix,
			)
		} else {
			v := alHead(rem)
			dv := xaSbGetVal(v, state)
			if (dv == nil) {
				return xaAcrCfgDfsPaths(
					alCons(alCons(v, alCons(0, alAt(succsV, v))), alCons(alCons(u, alCons(best, alTail(rem))), rest)),
					xaSbPut(v, -1, state),
					mx,
					icntV,
					succsV,
					fnName,
					prefix,
				)
			} else if (dv == -1) {
				panic(xaCat4(prefix, fnName, " at block ", alStr(v)))
			} else {
				return xaAcrCfgDfsPaths(
					alCons(alCons(u, alCons(func() any { if (dv > best) { return dv }; return best }(), alTail(rem))), rest),
					state,
					mx,
					icntV,
					succsV,
					fnName,
					prefix,
				)
			}
		}
	}
}

// Verify every block, not just entry-reachable blocks, and return the longest poll-free path.
func xaAcrCfgAllPaths(b any, nb any, state any, mx any, icntV any, succsV any, fnName any, prefix any) any {
	if (b >= nb) {
		return mx
	} else if alTruthy(xaSbHasP(b, state)) {
		return xaAcrCfgAllPaths(alWrap((b + 1)), nb, state, mx, icntV, succsV, fnName, prefix)
	} else {
		r := xaAcrCfgDfsPaths(
			[]any{alCons(b, alCons(0, alAt(succsV, b)))},
			xaSbPut(b, -1, state),
			mx,
			icntV,
			succsV,
			fnName,
			prefix,
		)
		return xaAcrCfgAllPaths(alWrap((b + 1)), nb, alHead(r), alTail(r), icntV, succsV, fnName, prefix)
	}
}

// Verify post-RA numeric IR from the peepholer, which has already normalized every opcode.
// r15-p selects the sole accepted inline decrement encoding (nil = GS-mode ELF, truthy = tc-r15 Android obj).
// An exact .data jump-table map, when supplied, still controls all indirect-switch edges.
func xaAcrVerifyPostRaCfgNorm(fnName any, insts any, jtblMap any, r15P any) any {
	insts_2 := insts
	if (insts_2 == nil) {
		panic(alCat("acr-cfg: empty IR for ", fnName))
	} else {
		addrRefs := xaAcrCfgAddrRefs(insts_2, map[any]any{})
		coldMap := xaAcrCfgScanColdStubs(insts_2, addrRefs, map[any]any{})
		decB := func() any { if alTruthy(r15P) { return xaAcrInlineDecBytesR15() }; return xaAcrInlineDecBytesGs() }()
		sr := xaAcrCfgSplit(insts_2, 0, 0, nil, nil, map[any]any{}, nil, coldMap, decB)
		rawBlks := alHead(sr)
		lblMap := alTail(sr)
		rawVec := xaAirListToVec(rawBlks)
		nb := alLen(rawVec)
		if (nb <= 0) {
			panic(alCat("acr-cfg: no machine blocks for ", fnName))
		} else {
			rr := xaAcrCfgResolve(rawVec, 0, nb, lblMap, jtblMap, fnName, nil, nil, nil)
			icntV := nth(0, rr)
			succsV := nth(1, rr)
			extV := nth(2, rr)
			hasIn := xaAcrCfgCollectIndeg(rawVec, succsV, 0, nb, map[any]any{})
			_jcov := xaAcrCfgCheckJtblCovered(rawVec, 0, nb, hasIn, fnName)
			roots := xaAcrCfgCollectRoots(rawVec, 0, nb, addrRefs, nil)
			_e := xaAcrCfgCheckEntryTail(roots, map[any]any{}, succsV, extV, fnName)
			mx := xaAcrCfgAllPaths(0, nb, nil, 0, icntV, succsV, fnName, "acr-cfg: poll-free cycle detected in ")
			if (mx > 100000) {
				panic(xaCat4("acr-cfg: straight-line non-poll bound exceeded in ", fnName, " max=", alStr(mx)))
			} else {
				return alCons(true, mx)
			}
		}
	}
}

// Normalize symbolic and mixed-opcode fixtures before using the numeric verifier (defaults to GS mode).
func xaAcrVerifyPostRaCfgOpts(fnName any, irList any, jtblMap any) any {
	return xaAcrVerifyPostRaCfgNorm(fnName, xaNormInsts(irList), jtblMap, nil)
}

// Verify post-RA x86-64 machine CFG of one user function using fallback jump-table target discovery.
func xaAcrVerifyPostRaCfg(fnName any, irList any) any {
	return xaAcrVerifyPostRaCfgOpts(fnName, irList, nil)
}

// Register the 7 __acr_b_* actor closure labels in fn-lbl-map for backend compile-fn selftests.
// local
func xaAcrStAddAcrBclos(fm any) any {
	__th_1 := fm
	__th_2 := xaSbPut("__acr_b_self", []any{"rt_acr_self", "rt_acr_clo_self", 0}, __th_1)
	__th_3 := xaSbPut("__acr_b_spawn", []any{"rt_acr_spawn", "rt_acr_clo_spawn", 2}, __th_2)
	__th_4 := xaSbPut("__acr_b_send", []any{"rt_acr_send", "rt_acr_clo_send", 2}, __th_3)
	__th_5 := xaSbPut("__acr_b_recv", []any{"rt_acr_recv", "rt_acr_clo_recv", 0}, __th_4)
	__th_6 := xaSbPut(
		"__acr_b_recv_timeout",
		[]any{"rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1},
		__th_5,
	)
	__th_7 := xaSbPut(
		"__acr_b_recv_mbox_raw",
		[]any{"rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1},
		__th_6,
	)
	__th_8 := xaSbPut("__acr_b_monitor", []any{"rt_acr_monitor", "rt_acr_clo_monitor", 1}, __th_7)
	__th_9 := xaSbPut("__acr_b_future", []any{"rt_acr_future", "rt_acr_clo_future", 1}, __th_8)
	__th_10 := xaSbPut("__acr_b_force", []any{"rt_acr_force", "rt_acr_clo_force", 1}, __th_9)
	__th_11 := xaSbPut("__acr_b_pmap", []any{"rt_acr_pmap", "rt_acr_clo_pmap", 2}, __th_10)
	__th_12 := xaSbPut("__acr_b_pmap_vec", []any{"rt_acr_pmap_vec", "rt_acr_clo_pmap_vec", 2}, __th_11)
	__th_13 := xaSbPut("__acr_b_pfold", []any{"rt_acr_pfold", "rt_acr_clo_pfold", 4}, __th_12)
	__th_14 := xaSbPut("__acr_b_par_run", []any{"rt_acr_par_run", "rt_acr_clo_par_run", 1}, __th_13)
	__th_15 := xaSbPut(
		"__acr_b_node_listen",
		[]any{"rt_acr_node_listen", "rt_acr_clo_node_listen", 2},
		__th_14,
	)
	return xaSbPut(
		"__acr_b_node_connect",
		[]any{"rt_acr_node_connect", "rt_acr_clo_node_connect", 3},
		__th_15,
	)
}

// Run Stage 1 + xa-acr-audit-and-rewrite-mod on forms and assert that acr-pass fails closed.
// local
// !caps: (!jit !io !try)
func xaAcrStExpectAuditErr(label any, forms any) any {
	s1 := xaAirM4bStage1User(forms, "all", true, nil, nil)
	r := xaTry(
		func() any {
			return xaAcrAuditAndRewriteMod(nth(4, s1), nth(2, s1), nth(6, s1), true)
		},
	)
	if (alEq(alAt(r, 0), alSym("err")) && alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-pass:"))) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-pass reject for ", alCat(label, alCat("): ", formatSexp(r)))))
	}
}

// Assert that xa-try result r is an acr-pass error whose message contains needle, so each hook-stub case is
// rejected for its own reason rather than by an earlier, unrelated check.
// local
func xaAcrStExpectMsg(label any, r any, needle any) any {
	if (alEq(alAt(r, 0), alSym("err")) &&
		alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-pass:")) &&
		(stringFind(alAt(r, 1), needle, 0) >= 0)) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-pass reject containing \"", needle, "\" for ", label, "): ", formatSexp(r)))
	}
}

// Run Stage 1 (o2-p selects -O2) + xa-acr-audit-and-rewrite-mod on forms and assert an acr-pass reject naming
// needle.
// local
// !caps: (!jit !io !try)
func xaAcrStExpectAuditMsg(label any, forms any, o2P any, needle any) any {
	s1 := xaAirM4bStage1User(forms, "all", true, nil, o2P)
	r := xaTry(
		func() any {
			return xaAcrAuditAndRewriteMod(nth(4, s1), nth(2, s1), nth(6, s1), true)
		},
	)
	return xaAcrStExpectMsg(label, r, needle)
}

// Append a synthetic one-block caller fname (val parameter p, return list rets, instructions insts, terminator
// term) to the Stage 1 module of forms and assert that acr-pass rejects its hook call site naming needle.
// local
// !caps: (!jit !io !try)
func xaAcrStExpectSiteMsg(label any, forms any, fname any, rets any, insts any, term any, needle any) any {
	s1 := xaAirM4bStage1User(forms, "all", true, nil, nil)
	lmod := nth(4, s1)
	badFn := xaAirOptRebuildFn(
		xaAirMkFn(fname, []any{[]any{"p", "val", nil}}, rets, 0, 0, nil, nil, nil, nil, nil),
		xaAirListToVec([]any{xaAirMkBlk(0, "entry", []any{[]any{"p", "val", nil}}, xaAirListToVec(insts), term, nil)}),
	)
	mut := xaAirMkMod(
		xaAirModName(lmod),
		xaAirModData(lmod),
		alCons(badFn, xaAirModFuncs(lmod)),
		xaAirModAttrs(lmod),
	)
	r := xaTry(
		func() any {
			return xaAcrAuditAndRewriteMod(mut, nth(2, s1), nth(6, s1), true)
		},
	)
	return xaAcrStExpectMsg(label, r, needle)
}

// Return t iff attribute list attrs carries (cap c), or (caps c) when c is a capability bitmask.
// local
func xaAcrStAttrsCapP(attrs any, c any) any {
	if (attrs == nil) {
		return nil
	} else if (stringp(c) &&
		pairp(alHead(attrs)) &&
		alEqual(alStr(alHead(alHead(attrs))), "cap") &&
		pairp(alTail(alHead(attrs))) &&
		alEqual(alStr(nth(1, alHead(attrs))), c)) {
		return true
	} else if (numberp(c) &&
		pairp(alHead(attrs)) &&
		alEqual(alStr(alHead(alHead(attrs))), "caps") &&
		pairp(alTail(alHead(attrs))) &&
		alEqual(nth(1, alHead(attrs)), c)) {
		return true
	} else {
		return xaAcrStAttrsCapP(alTail(attrs), c)
	}
}

// Count call.rt instructions to rt-name in insts[i..n) that lack (cap c), plus those that carry it, as
// (cons missing present).
// local
func xaAcrStCapInsts(insts any, i any, n any, rtName any, c any, miss any, pres any) any {
	if (i >= n) {
		return alCons(miss, pres)
	} else {
		ins := xaAirVInstAt(insts, i)
		if (alEqual(alStr(xaAirInstOp(ins)), "call.rt") &&
			alEqual(xaAirVCalleeName(xaAirInstArgs(ins)), rtName)) {
			if alTruthy(xaAcrStAttrsCapP(xaAirInstAttrs(ins), c)) {
				return xaAcrStCapInsts(insts, alWrap((i + 1)), n, rtName, c, miss, alWrap((pres + 1)))
			} else {
				return xaAcrStCapInsts(insts, alWrap((i + 1)), n, rtName, c, alWrap((miss + 1)), pres)
			}
		} else {
			return xaAcrStCapInsts(insts, alWrap((i + 1)), n, rtName, c, miss, pres)
		}
	}
}

// Count rewritten hook call.rt/tailcall.rt sites to rt-name across blocks[b..nb) as (cons missing-cap present).
// local
func xaAcrStCapBlks(blks any, b any, nb any, rtName any, c any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := xaAirVBlkAt(blks, b)
		insts := xaAirBlkInsts(blk)
		r := xaAcrStCapInsts(insts, 0, xaAirVNinsts(insts), rtName, c, alHead(acc), alTail(acc))
		tm := xaAirBlkTerm(blk)
		tailP := ((!(tm == nil)) &&
			alEqual(alStr(xaAirTermOp(tm)), "tailcall.rt") &&
			alEqual(xaAirVCalleeName(xaAirTermArgs(tm)), rtName))
		r2 := func() any {
			if (!alTruthy(tailP)) {
				return r
			} else if alTruthy(xaAcrStAttrsCapP(xaAirTermAttrs(tm), c)) {
				return alCons(alHead(r), alWrap((alTail(r) + 1)))
			} else {
				return alCons(alWrap((alHead(r) + 1)), alTail(r))
			}
		}()
		return xaAcrStCapBlks(blks, alWrap((b + 1)), nb, rtName, c, r2)
	}
}

// Assert that every rewritten site of rt-name across fns carries (cap c) and that at least one site exists.
// local
func xaAcrStAssertHookCap(fns any, rtName any, c any, acc any) any {
	if (fns == nil) {
		if ((alHead(acc) == 0) && (alTail(acc) > 0)) {
			return true
		} else {
			panic(alCat("acr-pass-selftest FAILED: hook sites of ", rtName, " missing (cap ", alStr(c), "): ", formatSexp(acc)))
		}
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		return xaAcrStAssertHookCap(
			alTail(fns),
			rtName,
			c,
			xaAcrStCapBlks(blks, 0, xaAirVNblks(blks), rtName, c, acc),
		)
	}
}

// Run xa-acr-verify-post-ra-cfg-norm with explicit TC-addressing mode r15-p and assert acr-cfg fails closed.
// local
// !caps: !try
func xaAcrStExpectCfgErrMode(label any, fnName any, ir any, r15P any) any {
	r := xaTry(
		func() any {
			return xaAcrVerifyPostRaCfgNorm(fnName, xaNormInsts(ir), nil, r15P)
		},
	)
	if (alEq(alAt(r, 0), alSym("err")) && alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-cfg:"))) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-cfg reject for ", alCat(label, alCat("): ", formatSexp(r)))))
	}
}

// Run xa-acr-verify-post-ra-cfg on a mutant IR list and assert that acr-cfg fails closed.
// local
// !caps: !try
func xaAcrStExpectCfgErr(label any, fnName any, ir any) any {
	return xaAcrStExpectCfgErrJt(label, fnName, ir, nil)
}

// Run xa-acr-verify-post-ra-cfg-opts with jump-table map jm on a mutant IR list and assert that acr-cfg fails closed.
// local
// !caps: !try
func xaAcrStExpectCfgErrJt(label any, fnName any, ir any, jm any) any {
	r := xaTry(
		func() any {
			return xaAcrVerifyPostRaCfgOpts(fnName, ir, jm)
		},
	)
	if (alEq(alAt(r, 0), alSym("err")) && alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-cfg:"))) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-cfg reject for ", alCat(label, alCat("): ", formatSexp(r)))))
	}
}

// Collect call.rt/tailcall.rt and h.clo.new target names across one block's instructions.
// local
func xaAcrStScanInsts(insts any, i any, n any, rtM any, cloM any) any {
	if (i >= n) {
		return alCons(rtM, cloM)
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		tgt := xaAirVCalleeName(xaAirInstArgs(ins))
		if alEqual(op, "call.rt") {
			return xaAcrStScanInsts(insts, alWrap((i + 1)), n, xaSbPut(tgt, true, rtM), cloM)
		} else if alEqual(op, "h.clo.new") {
			return xaAcrStScanInsts(insts, alWrap((i + 1)), n, rtM, xaSbPut(tgt, true, cloM))
		} else {
			return xaAcrStScanInsts(insts, alWrap((i + 1)), n, rtM, cloM)
		}
	}
}

// Collect call.rt/tailcall.rt and h.clo.new target names across all blocks of a function.
// local
func xaAcrStScanBlks(blks any, i any, nb any, rtM any, cloM any) any {
	if (i >= nb) {
		return alCons(rtM, cloM)
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		r0 := xaAcrStScanInsts(insts, 0, xaAirVNinsts(insts), rtM, cloM)
		tm := xaAirBlkTerm(blk)
		rt1 := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "tailcall.rt")) { return xaSbPut(xaAirVCalleeName(xaAirTermArgs(tm)), true, alHead(r0)) }; return alHead(r0) }()
		return xaAcrStScanBlks(blks, alWrap((i + 1)), nb, rt1, alTail(r0))
	}
}

// Collect all call.rt/tailcall.rt and h.clo.new target names across an AIR-L module.
// local
func xaAcrStScanMod(fns any, rtM any, cloM any) any {
	if (fns == nil) {
		return alCons(rtM, cloM)
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		r := xaAcrStScanBlks(blks, 0, xaAirVNblks(blks), rtM, cloM)
		return xaAcrStScanMod(alTail(fns), alHead(r), alTail(r))
	}
}

// Compile every AIR-L function via xa-be-x64-compile-fn, apply the production peephole (xa-peephole-o2 when o2-p,
// else the module's tier) and verify its post-RA machine CFG with its exact jump tables, as
// xa-acr-c-compile-user-fns does.
// local
func xaAcrStCompileAndVerify(fns any, fnLblMap any, dataMap any, cmod any, o2P any, cnt any, maxNp any) any {
	if (fns == nil) {
		return alCons(cnt, maxNp)
	} else {
		fn := alHead(fns)
		fname := xaAirFnName(fn)
		oldData := xaCmodXcmdata(cmod)
		cr := xaBeX64CompileFn(fn, fnLblMap, dataMap, cmod, nil)
		if alTruthy(xaAirErrP(cr)) {
			panic(xaCat4("acr-pass-selftest: x64 compile failed for ", fname, ": ", alTail(cr)))
		} else {
			ir0 := nth(0, alTail(cr))
			ncmod := nth(1, alTail(cr))
			ir := func() any { if alTruthy(o2P) { return xaPeepholeO2(ir0) }; return xaPeepholeForMod(ir0, ncmod) }()
			jtblMap := xaAcrExtractJtbls(xaCmodXcmdata(ncmod), oldData, nil, map[any]any{})
			vr := xaAcrVerifyPostRaCfgOpts(fname, ir, jtblMap)
			if ((alHead(vr) == nil) || (alTail(vr) <= 0)) {
				panic(alCat("acr-pass-selftest: bad CFG verifier result for ", fname))
			} else {
				return xaAcrStCompileAndVerify(
					alTail(fns),
					fnLblMap,
					dataMap,
					ncmod,
					o2P,
					alWrap((cnt + 1)),
					func() any { if (alTail(vr) > maxNp) { return alTail(vr) }; return maxNp }(),
				)
			}
		}
	}
}

// Assert that condition cond-p holds, otherwise abort selftest with msg.
// local
func xaAcrStAssert(condP any, msg any) any {
	if alTruthy(condP) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED: ", msg))
	}
}

// Cons n trivial filler definitions (st-fill-<i>) onto acc, so a selftest module reaches the parallel size of the
// fused front half.
// local
func xaAcrStFillForms(i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAcrStFillForms(
			alWrap((i + 1)),
			n,
			alCons([]any{
				alSym("def"),
				alSym(alCat("st-fill-", alStr(i))),
				[]any{alSym("x")},
				[]any{alSym("fx+"), alSym("x"), i},
			}, acc),
		)
	}
}

// Prepare forms as xa-acr-front does, then run the fused fast path (fast-p) or the canonical front half on them.
// local
// !caps: (!jit !io !try)
func xaAcrStFrontRun(forms any, o2P any, fastP any) any {
	cmod0 := xaAirPrepCmodOpts(forms, "all", true, nil, true, o2P, nil, nil, true)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	lm := xaAirBuildFnLblMap(cmod0, topFn)
	if alTruthy(fastP) {
		return xaAcrFrFast(cmod0, topFn, lm, true, "acr-st: jit")
	} else {
		return xaAcrFrSeq(cmod0, topFn, lm, true, true, "acr-st: jit")
	}
}

// Assert that the fused fast path returns exactly the canonical front half (-O1 and -O2) on a parallel-size module
// with a hook stub, and that a malformed stub there fails the fast path and draws the canonical rejection.
// local
// !caps: (!jit !io !try)
func xaAcrStFrontFastPath() any {
	good := xaAcrStFillForms(
		0,
		180,
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_link"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("eq"), alSym("p"), alSym("s")},
				},
			},
			[]any{
				alSym("def"),
				alSym("do-link"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{alSym("__acr_rt_link"), alSym("p")},
			},
		},
	)
	bad := xaAcrStFillForms(
		0,
		180,
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_link"),
				[]any{alSym("p")},
				[]any{alSym("eq"), alSym("p"), alSym("p")},
			},
			[]any{
				alSym("def"),
				alSym("do-link"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{alSym("__acr_rt_link"), alSym("p")},
			},
		},
	)
	fastBad := xaTry(
		func() any {
			return xaAcrStFrontRun(bad, nil, true)
		},
	)
	frontBad := xaTry(
		func() any {
			return xaAcrFront(bad, nil, true, "acr-st: jit")
		},
	)
	xaAcrStAssert(
		alEqual(xaAcrStFrontRun(good, nil, true), xaAcrStFrontRun(good, nil, nil)),
		"fused front half differs from the canonical front half (-O1)",
	)
	xaAcrStAssert(
		alEqual(xaAcrStFrontRun(good, true, true), xaAcrStFrontRun(good, true, nil)),
		"fused front half differs from the canonical front half (-O2)",
	)
	xaAcrStAssert(
		alEq(alAt(fastBad, 0), alSym("err")),
		"fused front half accepted a malformed hook stub",
	)
	return xaAcrStExpectMsg("front-fast-path-bad-stub", frontBad, "must declare !actors")
}

// Check that no stock actor rt_clo_* label remains in bclo-refs.
// local
func xaAcrStNoStockActorBclos(refs any) any {
	if (refs == nil) {
		return true
	} else if alTruthy(xaAcrPActorStockCloP(alHead(refs))) {
		return nil
	} else {
		return xaAcrStNoStockActorBclos(alTail(refs))
	}
}

// Check feature gating, hook rewrites and forbidden runtime references in audit order.
// local
// !caps: (!jit !io !try)
func xaAcrStAuditCases() any {
	xaAcrStExpectAuditErr(
		"mmap-file",
		[]any{
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!fs-ro")},
				[]any{alSym("mmap-file"), "/tmp/x"},
			},
		},
	)
	xaAcrStExpectAuditErr(
		"xa-jit-call",
		[]any{
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!jit"), alSym("!io"), alSym("!try")},
				[]any{
					alSym("xa-jit-call"),
					[]any{alSym("quote"), []any{[]any{alSym("def"), alSym("g"), nil, 1}}},
					[]any{alSym("quote"), alSym("g")},
					nil,
				},
			},
		},
	)
	xaAcrStExpectAuditErr(
		"hclo-mmap-file",
		[]any{
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!fs-ro"), alSym("!dyn")},
				[]any{alSym("let"), []any{[]any{alSym("g"), alSym("mmap-file")}}, alSym("g")},
			},
		},
	)
	{
		nlForms := []any{
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!net"), alSym("!actors")},
				[]any{alSym("node-listen"), 1, 9000},
			},
		}
		nlS1 := xaAirM4bStage1User(nlForms, "all", true, nil, nil)
		nlR := xaTry(
			func() any {
				return xaAcrAuditAndRewriteMod(nth(4, nlS1), nth(2, nlS1), nth(6, nlS1), true)
			},
		)
		xaAcrStAssert(alEq(alAt(nlR, 0), alSym("ok")), "node-listen should be accepted by acr-pass now")
	}
	xaAcrStExpectAuditMsg(
		"hook-stub-no-cap",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_link"),
				[]any{alSym("p")},
				[]any{alSym("eq"), alSym("p"), alSym("p")},
			},
			[]any{alSym("def"), alSym("f"), []any{alSym("p")}, []any{alSym("__acr_rt_link"), alSym("p")}},
		},
		nil,
		"must declare !actors",
	)
	xaAcrStExpectAuditMsg(
		"hook-stub-first-class",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_trap_exit"),
				[]any{alSym("flag")},
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("if"), alSym("flag"), true, nil},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!actors"), alSym("!dyn")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("g"), alSym("__acr_rt_trap_exit")}},
					[]any{alSym("funcall"), alSym("g"), true},
				},
			},
		},
		nil,
		"first-class value",
	)
	xaAcrStExpectAuditMsg(
		"hook-stub-wrong-arity",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_exit_signal"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("eq"), alSym("p"), alSym("s")},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{alSym("__acr_rt_exit_signal"), alSym("p")},
			},
		},
		nil,
		"takes 1 parameter(s), expected 2",
	)
	xaAcrStExpectAuditMsg(
		"hook-stub-extra-arity",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_tcp_close"),
				[]any{alSym("fd"), alSym("x")},
				alSym("!io"),
				[]any{
					alSym("let"),
					[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
					[]any{
						alSym("if"),
						[]any{alSym("fx="), alSym("_t"), 0},
						nil,
						[]any{alSym("eq"), alSym("fd"), alSym("x")},
					},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				[]any{alSym("fd")},
				alSym("!io"),
				[]any{alSym("__acr_rt_tcp_close"), alSym("fd"), alSym("fd")},
			},
		},
		nil,
		"takes 2 parameter(s), expected 1",
	)
	xaAcrStExpectAuditMsg(
		"hook-stub-f64-o1",
		[]any{
			[]any{
				alSym("def-"),
				alSym("__acr_rt_trap_exit"),
				[]any{[]any{alSym("x"), alSym("f64")}},
				alSym("->"),
				alSym("f64"),
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("+"), alSym("x"), 1.0},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!actors")},
				[]any{alSym("list"), "got", []any{alSym("__acr_rt_trap_exit"), 3.14}},
			},
		},
		nil,
		"hook stub __acr_rt_trap_exit",
	)
	xaAcrStExpectAuditMsg(
		"hook-stub-f64-o2",
		[]any{
			[]any{
				alSym("def-"),
				alSym("__acr_rt_trap_exit"),
				[]any{[]any{alSym("x"), alSym("f64")}},
				alSym("->"),
				alSym("f64"),
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("+"), alSym("x"), 1.0},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				nil,
				[]any{alSym("!actors")},
				[]any{alSym("list"), "got", []any{alSym("__acr_rt_trap_exit"), 3.14}},
			},
		},
		true,
		"hook stub __acr_rt_trap_exit",
	)
	{
		linkForms := []any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_link"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), []any{alSym("self")}}},
					[]any{alSym("eq"), alSym("p"), alSym("s")},
				},
			},
			[]any{
				alSym("def"),
				alSym("do-link"),
				[]any{alSym("p")},
				[]any{alSym("!actors")},
				[]any{alSym("__acr_rt_link"), alSym("p")},
			},
		}
		xaAcrStExpectSiteMsg(
			"hook-site-tailcall-arity",
			linkForms,
			"bad_site_arity",
			[]any{"val"},
			nil,
			xaAirMkTerm(
				"tailcall",
				[]any{
					[]any{alSym("imm-sym"), "__acr_rt_link"},
					[]any{alSym("var"), "p"},
					[]any{alSym("var"), "p"},
				},
				nil,
				nil,
			),
			"called with 2 argument(s)",
		)
		xaAcrStExpectSiteMsg(
			"hook-site-call-arity",
			linkForms,
			"bad_site_call0",
			[]any{"val"},
			[]any{
				xaAirMkInst(
					[]any{[]any{"r", "val"}},
					"call",
					[]any{[]any{alSym("imm-sym"), "__acr_rt_link"}},
					nil,
					nil,
					nil,
				),
			},
			xaAirMkTerm("ret", []any{[]any{alSym("var"), "r"}}, nil, nil),
			"called with 0 argument(s)",
		)
		xaAcrStExpectSiteMsg(
			"hook-site-raw-i64-arg",
			linkForms,
			"bad_site_i64",
			[]any{"val"},
			nil,
			xaAirMkTerm(
				"tailcall.u",
				[]any{[]any{alSym("imm-sym"), "__acr_rt_link"}, []any{alSym("imm-i"), 5}},
				nil,
				nil,
			),
			"non-val argument",
		)
		xaAcrStExpectSiteMsg(
			"hook-site-f64-dst",
			linkForms,
			"bad_site_f64",
			[]any{"val"},
			[]any{
				xaAirMkInst(
					[]any{[]any{"r", "f64"}},
					"call.u",
					[]any{[]any{alSym("imm-sym"), "__acr_rt_link"}, []any{alSym("var"), "p"}},
					nil,
					nil,
					nil,
				),
			},
			xaAirMkTerm("ret", []any{[]any{alSym("var"), "p"}}, nil, nil),
			"result is not a single val",
		)
		xaAcrStExpectSiteMsg(
			"hook-site-f64-tail",
			linkForms,
			"bad_site_f64_tail",
			[]any{"f64"},
			nil,
			xaAirMkTerm(
				"tailcall",
				[]any{[]any{alSym("imm-sym"), "__acr_rt_link"}, []any{alSym("var"), "p"}},
				nil,
				nil,
			),
			"result is not a single val",
		)
	}
	{
		sH := xaAirM4bStage1User(
			[]any{
				[]any{
					alSym("def"),
					alSym("evil__acr_rt_exit_signal"),
					[]any{alSym("p"), alSym("r")},
					alSym("!io"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
						[]any{alSym("if"), []any{alSym("fx="), alSym("_t"), 0}, alSym("r"), alSym("p")},
					},
				},
				[]any{
					alSym("def"),
					alSym("pure-kill"),
					[]any{alSym("p")},
					alSym("!io"),
					[]any{alSym("evil__acr_rt_exit_signal"), alSym("p"), []any{alSym("quote"), alSym("kill")}},
				},
				[]any{
					alSym("def"),
					alSym("__acr_rt_epoll_wait_fd"),
					[]any{alSym("fd"), alSym("ev"), alSym("tmo")},
					alSym("!io"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
						[]any{alSym("if"), []any{alSym("fx="), alSym("_t"), 0}, nil, alSym("fd")},
					},
				},
				[]any{
					alSym("def"),
					alSym("raw-wait"),
					[]any{alSym("fd")},
					alSym("!io"),
					[]any{alSym("__acr_rt_epoll_wait_fd"), alSym("fd"), 1, 0},
				},
				[]any{
					alSym("def"),
					alSym("__acr_rt_unlink"),
					[]any{alSym("p")},
					[]any{alSym("!actors")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("s"), []any{alSym("self")}}},
						[]any{alSym("eq"), alSym("p"), alSym("s")},
					},
				},
				[]any{
					alSym("def"),
					alSym("do-unlink"),
					[]any{alSym("p")},
					[]any{alSym("!actors")},
					[]any{alSym("__acr_rt_unlink"), alSym("p")},
				},
			},
			"all",
			true,
			nil,
			nil,
		)
		hR := xaAcrAuditAndRewriteMod(nth(4, sH), nth(2, sH), nth(6, sH), nil)
		hFns := xaAirModFuncs(nth(0, hR))
		hRt := alHead(xaAcrStScanMod(hFns, map[any]any{}, map[any]any{}))
		sA := xaAirM4bStage1User(
			[]any{
				[]any{
					alSym("def"),
					alSym("__acr_rt_exit_signal"),
					[]any{alSym("p"), alSym("r")},
					[]any{alSym("!actors")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("s"), []any{alSym("self")}}},
						[]any{alSym("if"), []any{alSym("eq"), alSym("p"), alSym("s")}, alSym("r"), true},
					},
				},
				[]any{
					alSym("def"),
					alSym("do-exit"),
					[]any{alSym("p"), alSym("r")},
					[]any{alSym("!actors")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("x"), []any{alSym("__acr_rt_exit_signal"), alSym("p"), alSym("r")}}},
						[]any{alSym("if"), alSym("x"), 1, 0},
					},
				},
				[]any{
					alSym("def"),
					alSym("__acr_rt_udp_send_to"),
					[]any{alSym("fd"), alSym("host"), alSym("port"), alSym("data"), alSym("tmo")},
					alSym("!io"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
						[]any{
							alSym("if"),
							[]any{alSym("fx="), alSym("_t"), 0},
							nil,
							[]any{alSym("list"), alSym("fd"), alSym("host"), alSym("port"), alSym("data"), alSym("tmo")},
						},
					},
				},
				[]any{
					alSym("def"),
					alSym("do-udp"),
					[]any{alSym("fd")},
					alSym("!io"),
					[]any{alSym("__acr_rt_udp_send_to"), alSym("fd"), "127.0.0.1", 9, "x", 0},
				},
			},
			"all",
			true,
			nil,
			true,
		)
		aR := xaAcrAuditAndRewriteMod(nth(4, sA), nth(2, sA), nth(6, sA), true)
		aFns := xaAirModFuncs(nth(0, aR))
		aRt := alHead(xaAcrStScanMod(aFns, map[any]any{}, map[any]any{}))
		xaAcrStAssert(
			(!(alTruthy(xaSbHasP("rt_acr_exit_signal", hRt)))),
			"suffix-named function rewritten to a hook",
		)
		xaAcrStAssert(
			(!(alTruthy(xaSbHasP("rt_acr_epoll_wait_fd", hRt)))),
			"raw-i64 epoll name rewritten to a hook",
		)
		xaAcrStAssert(xaSbHasP("rt_acr_unlink", hRt), "missing rt_acr_unlink hook rewrite")
		xaAcrStAssert(
			xaSbHasP("rt_acr_exit_signal", aRt),
			"missing rt_acr_exit_signal hook rewrite (-O2)",
		)
		xaAcrStAssert(
			xaSbHasP("rt_acr_udp_send_to", aRt),
			"missing rt_acr_udp_send_to hook rewrite (-O2)",
		)
		xaAcrStAssertHookCap(hFns, "rt_acr_unlink", "actors", alCons(0, 0))
		xaAcrStAssertHookCap(aFns, "rt_acr_exit_signal", "actors", alCons(0, 0))
		xaAcrStAssertHookCap(aFns, "rt_acr_udp_send_to", "io", alCons(0, 0))
	}
	xaAcrStExpectAuditMsg(
		"hook-stub-sendfile-io-only",
		[]any{
			[]any{
				alSym("def"),
				alSym("__acr_rt_tcp_sendfile"),
				[]any{alSym("fd"), alSym("spec"), alSym("tmo")},
				alSym("!io"),
				[]any{
					alSym("let"),
					[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
					[]any{alSym("if"), []any{alSym("fx="), alSym("_t"), 0}, nil, alSym("fd")},
				},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				[]any{alSym("fd")},
				alSym("!io"),
				[]any{alSym("__acr_rt_tcp_sendfile"), alSym("fd"), "x", 0},
			},
		},
		nil,
		"must declare !io !fs-ro",
	)
	{
		sF := xaAirM4bStage1User(
			[]any{
				[]any{
					alSym("def"),
					alSym("__acr_rt_tcp_sendfile"),
					[]any{alSym("fd"), alSym("spec"), alSym("tmo")},
					[]any{alSym("!io"), alSym("!fs-ro")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("_t"), []any{alSym("sys-time-ns")}}},
						[]any{alSym("if"), []any{alSym("fx="), alSym("_t"), 0}, nil, alSym("fd")},
					},
				},
				[]any{
					alSym("def"),
					alSym("do-sendfile"),
					[]any{alSym("fd")},
					[]any{alSym("!io"), alSym("!fs-ro")},
					[]any{alSym("__acr_rt_tcp_sendfile"), alSym("fd"), "x", 0},
				},
			},
			"all",
			true,
			nil,
			nil,
		)
		fR := xaAcrAuditAndRewriteMod(nth(4, sF), nth(2, sF), nth(6, sF), true)
		fFns := xaAirModFuncs(nth(0, fR))
		xaAcrStAssertHookCap(fFns, "rt_acr_tcp_sendfile", 3, alCons(0, 0))
	}
	sOk := xaAirM4bStage1User(
		[]any{[]any{alSym("def"), alSym("id"), []any{alSym("x")}, alSym("x")}},
		"all",
		true,
		nil,
		nil,
	)
	rBclo := xaTry(
		func() any {
			return xaAcrAuditAndRewriteMod(nth(4, sOk), nth(2, sOk), []any{"rt_clo_mmap_file"}, true)
		},
	)
	badLmod := xaAirMkMod(
		"m",
		[]any{[]any{"d0", "sym", "rt_b_mmap_file"}},
		xaAirModFuncs(nth(4, sOk)),
		xaAirModAttrs(nth(4, sOk)),
	)
	rData := xaTry(
		func() any {
			return xaAcrAuditAndRewriteMod(badLmod, nth(2, sOk), nil, true)
		},
	)
	xaAcrStAssert(alEq(alAt(rBclo, 0), alSym("err")), "bclo-refs0 rt_clo_mmap_file not rejected")
	return xaAcrStAssert(alEq(alAt(rData, 0), alSym("err")), "lmod-data rt_b_mmap_file not rejected")
}

// Exercise rewriting, poll insertion and compilation at both optimization levels; retain O1 stats.
// local
// !caps: (!jit !io !try)
func xaAcrStRewriteProgram() any {
	forms := []any{
		[]any{
			alSym("def"),
			alSym("spin-sum"),
			[]any{alSym("n"), alSym("acc")},
			[]any{
				alSym("if"),
				[]any{alSym("fx<="), alSym("n"), 0},
				alSym("acc"),
				[]any{
					alSym("spin-sum"),
					[]any{alSym("fx-"), alSym("n"), 1},
					[]any{alSym("fx+"), alSym("acc"), alSym("n")},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("nested-loop"),
			[]any{alSym("i"), alSym("j"), alSym("acc")},
			[]any{
				alSym("if"),
				[]any{alSym("fx<="), alSym("i"), 0},
				alSym("acc"),
				[]any{
					alSym("if"),
					[]any{alSym("fx<="), alSym("j"), 0},
					[]any{alSym("nested-loop"), []any{alSym("fx-"), alSym("i"), 1}, 5, alSym("acc")},
					[]any{
						alSym("nested-loop"),
						alSym("i"),
						[]any{alSym("fx-"), alSym("j"), 1},
						[]any{alSym("fx+"), alSym("acc"), []any{alSym("fx+"), alSym("i"), alSym("j")}},
					},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("two-switches"),
			[]any{alSym("x"), alSym("y")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("a"),
						[]any{
							alSym("case"),
							alSym("x"),
							[]any{0, 10},
							[]any{1, 20},
							[]any{2, 30},
							[]any{3, 40},
							[]any{4, 50},
							[]any{5, 60},
							[]any{alSym("else"), 99},
						},
					},
					[]any{
						alSym("b"),
						[]any{
							alSym("case"),
							alSym("y"),
							[]any{0, 1},
							[]any{1, 2},
							[]any{2, 3},
							[]any{3, 4},
							[]any{4, 5},
							[]any{5, 6},
							[]any{alSym("else"), 7},
						},
					},
				},
				[]any{alSym("fx+"), alSym("a"), alSym("b")},
			},
		},
		[]any{
			alSym("def"),
			alSym("mixed-switch"),
			[]any{alSym("x"), alSym("y")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("r"),
						[]any{
							alSym("case"),
							alSym("x"),
							[]any{0, []any{alSym("fx+"), alSym("y"), 1}},
							[]any{1, alSym("y")},
							[]any{2, []any{alSym("fx*"), alSym("y"), 2}},
							[]any{3, 7},
							[]any{4, alSym("y")},
							[]any{5, []any{alSym("fx-"), alSym("y"), 3}},
							[]any{alSym("else"), 0},
						},
					},
				},
				[]any{alSym("fx+"), alSym("r"), 1},
			},
		},
		[]any{
			alSym("def"),
			alSym("make-adder"),
			[]any{alSym("k")},
			[]any{alSym("lambda"), []any{alSym("x")}, []any{alSym("fx+"), alSym("x"), alSym("k")}},
		},
		[]any{
			alSym("def"),
			alSym("ping"),
			[]any{alSym("n")},
			[]any{
				alSym("if"),
				[]any{alSym("fx<="), alSym("n"), 0},
				0,
				[]any{alSym("pong"), []any{alSym("fx-"), alSym("n"), 1}},
			},
		},
		[]any{
			alSym("def"),
			alSym("pong"),
			[]any{alSym("n")},
			[]any{
				alSym("if"),
				[]any{alSym("fx<="), alSym("n"), 0},
				1,
				[]any{alSym("ping"), []any{alSym("fx-"), alSym("n"), 1}},
			},
		},
		[]any{
			alSym("def"),
			alSym("try-demo"),
			[]any{alSym("x")},
			[]any{alSym("!try")},
			[]any{
				alSym("xa-try"),
				[]any{
					alSym("lambda"),
					nil,
					[]any{
						alSym("if"),
						[]any{alSym("fx="), alSym("x"), 0},
						[]any{alSym("error"), "boom"},
						[]any{alSym("fx+"), alSym("x"), 1},
					},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("par-demo"),
			[]any{alSym("xs"), alSym("v")},
			[]any{alSym("!actors"), alSym("!dyn")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("f"), []any{alSym("future"), []any{alSym("+"), 1, 2}}},
					[]any{alSym("fv"), []any{alSym("force"), alSym("f")}},
					[]any{
						alSym("pl"),
						[]any{
							alSym("par-let"),
							[]any{
								[]any{alSym("a"), []any{alSym("+"), 10, 20}},
								[]any{alSym("b"), []any{alSym("+"), 30, 40}},
							},
							[]any{alSym("+"), alSym("a"), alSym("b")},
						},
					},
					[]any{
						alSym("m1"),
						[]any{
							alSym("pmap"),
							[]any{alSym("lambda"), []any{alSym("x")}, []any{alSym("+"), alSym("x"), 1}},
							alSym("xs"),
						},
					},
					[]any{
						alSym("m2"),
						[]any{
							alSym("pmap-vec"),
							[]any{alSym("lambda"), []any{alSym("x")}, []any{alSym("+"), alSym("x"), 1}},
							alSym("v"),
						},
					},
					[]any{
						alSym("pf"),
						[]any{
							alSym("pfold"),
							[]any{alSym("lambda"), []any{alSym("x")}, alSym("x")},
							[]any{alSym("lambda"), []any{alSym("a"), alSym("b")}, []any{alSym("+"), alSym("a"), alSym("b")}},
							0,
							alSym("xs"),
						},
					},
					[]any{alSym("pclos"), []any{alSym("list"), alSym("force")}},
				},
				[]any{
					alSym("list"),
					alSym("fv"),
					alSym("pl"),
					alSym("m1"),
					alSym("m2"),
					alSym("pf"),
					alSym("pclos"),
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("actor-demo"),
			[]any{alSym("target")},
			[]any{alSym("!actors"), alSym("!dyn")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("me"), []any{alSym("self")}},
					[]any{
						alSym("child"),
						[]any{
							alSym("spawn"),
							[]any{
								alSym("lambda"),
								[]any{alSym("a"), alSym("b")},
								[]any{alSym("fx+"), alSym("a"), alSym("b")},
							},
							[]any{alSym("list"), 1, 2},
						},
					},
					[]any{alSym("mon"), []any{alSym("monitor"), alSym("child")}},
					[]any{alSym("t1"), []any{alSym("recv-timeout"), 10}},
					[]any{alSym("m1"), []any{alSym("recv")}},
					[]any{
						alSym("m2"),
						[]any{
							alSym("recv-match"),
							[]any{[]any{alSym("list"), []any{alSym("quote"), alSym("ok")}, alSym("v")}, alSym("v")},
							[]any{alSym("after"), 5, []any{alSym("quote"), alSym("to")}},
						},
					},
					[]any{
						alSym("clos"),
						[]any{
							alSym("list"),
							alSym("self"),
							alSym("spawn"),
							alSym("send"),
							alSym("recv"),
							alSym("recv-timeout"),
							alSym("monitor"),
							alSym("car"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("null"), alSym("target")},
					[]any{
						alSym("list"),
						alSym("me"),
						alSym("child"),
						alSym("mon"),
						alSym("t1"),
						alSym("m1"),
						alSym("m2"),
						alSym("clos"),
					},
					[]any{alSym("send"), alSym("target"), alSym("m2")},
				},
			},
		},
	}
	s1 := xaAirM4bStage1User(forms, "all", true, nil, nil)
	fnLblMap := xaAcrStAddAcrBclos(nth(1, s1))
	cmod0b := nth(2, s1)
	dataMap := nth(3, s1)
	lmod0 := nth(4, s1)
	bclo0 := nth(6, s1)
	coopR := xaAcrAuditAndRewriteMod(lmod0, cmod0b, bclo0, nil)
	coopStats := nth(2, coopR)
	preR := xaAcrAuditAndRewriteMod(lmod0, cmod0b, bclo0, true)
	lmodNew := nth(0, preR)
	bcloNew := nth(1, preR)
	stats := nth(2, preR)
	scan := xaAcrStScanMod(xaAirModFuncs(lmodNew), map[any]any{}, map[any]any{})
	rtSeen := alHead(scan)
	cloSeen := alTail(scan)
	xaAcrStAssert((nth(2, coopStats) == 0), "coop mode should insert 0 polls")
	xaAcrStAssert((nth(1, coopStats) > 0), "coop mode should rewrite actor ops")
	xaAcrStAssert((nth(0, stats) > 0), "expected non-zero function count")
	xaAcrStAssert((nth(1, stats) >= 12), "expected actor call + closure rewrites")
	xaAcrStAssert((nth(2, stats) > 0), "expected preemption polls inserted")
	xaAcrStAssert(
		xaAcrStNoStockActorBclos(bcloNew),
		"stock actor rt_clo_* leaked into bclo-refs-new",
	)
	xaAcrStAssert((!(alTruthy(xaSbHasP("rt_b_self", rtSeen)))), "rt_b_self not rewritten")
	xaAcrStAssert((!(alTruthy(xaSbHasP("rt_b_spawn", rtSeen)))), "rt_b_spawn not rewritten")
	xaAcrStAssert((!(alTruthy(xaSbHasP("rt_b_send", rtSeen)))), "rt_b_send not rewritten")
	xaAcrStAssert((!(alTruthy(xaSbHasP("rt_b_recv", rtSeen)))), "rt_b_recv not rewritten")
	xaAcrStAssert(
		(!(alTruthy(xaSbHasP("rt_b_recv_timeout", rtSeen)))),
		"rt_b_recv_timeout not rewritten",
	)
	xaAcrStAssert(
		(!(alTruthy(xaSbHasP("rt_b_recv_mbox_raw", rtSeen)))),
		"rt_b_recv_mbox_raw not rewritten",
	)
	xaAcrStAssert((!(alTruthy(xaSbHasP("rt_b_monitor", rtSeen)))), "rt_b_monitor not rewritten")
	xaAcrStAssert(xaSbHasP("rt_acr_self", rtSeen), "missing rt_acr_self")
	xaAcrStAssert(xaSbHasP("rt_acr_spawn", rtSeen), "missing rt_acr_spawn")
	xaAcrStAssert(xaSbHasP("rt_acr_send", rtSeen), "missing rt_acr_send")
	xaAcrStAssert(xaSbHasP("rt_acr_recv", rtSeen), "missing rt_acr_recv")
	xaAcrStAssert(xaSbHasP("rt_acr_recv_timeout", rtSeen), "missing rt_acr_recv_timeout")
	xaAcrStAssert(xaSbHasP("rt_acr_recv_mbox_raw", rtSeen), "missing rt_acr_recv_mbox_raw")
	xaAcrStAssert(xaSbHasP("rt_acr_monitor", rtSeen), "missing rt_acr_monitor")
	xaAcrStAssert(xaSbHasP("rt_acr_poll", rtSeen), "missing rt_acr_poll")
	xaAcrStAssert(xaSbHasP("__acr_b_self", cloSeen), "missing __acr_b_self")
	xaAcrStAssert(xaSbHasP("__acr_b_spawn", cloSeen), "missing __acr_b_spawn")
	xaAcrStAssert(xaSbHasP("__acr_b_send", cloSeen), "missing __acr_b_send")
	xaAcrStAssert(xaSbHasP("__acr_b_recv", cloSeen), "missing __acr_b_recv")
	xaAcrStAssert(xaSbHasP("__acr_b_recv_timeout", cloSeen), "missing __acr_b_recv_timeout")
	xaAcrStAssert(xaSbHasP("__acr_b_monitor", cloSeen), "missing __acr_b_monitor")
	cv := xaAcrStCompileAndVerify(xaAirModFuncs(lmodNew), fnLblMap, dataMap, cmod0b, nil, 0, 0)
	s1O2 := xaAirM4bStage1User(forms, "all", true, nil, true)
	preO2 := xaAcrAuditAndRewriteMod(nth(4, s1O2), nth(2, s1O2), nth(6, s1O2), true)
	cvO2 := xaAcrStCompileAndVerify(
		xaAirModFuncs(nth(0, preO2)),
		xaAcrStAddAcrBclos(nth(1, s1O2)),
		nth(3, s1O2),
		nth(2, s1O2),
		true,
		0,
		0,
	)
	dtS1 := xaAirM4bStage1User(
		[]any{
			[]any{
				alSym("def"),
				alSym("g"),
				[]any{alSym("b"), alSym("x"), alSym("n")},
				[]any{alSym("list"), alSym("b"), alSym("x"), alSym("n")},
			},
			[]any{
				alSym("def-"),
				alSym("f"),
				[]any{[]any{alSym("b"), alSym("str")}, []any{alSym("m"), alSym("map")}},
				[]any{alSym("g"), alSym("b"), []any{alSym("get"), alSym("m"), 51}, 3},
			},
			[]any{
				alSym("def"),
				alSym("use-f"),
				[]any{alSym("b"), alSym("m")},
				[]any{alSym("f"), alSym("b"), alSym("m")},
			},
		},
		"all",
		true,
		true,
		true,
	)
	dtPre := xaAcrAuditAndRewriteMod(nth(4, dtS1), nth(2, dtS1), nth(6, dtS1), true)
	dtCv := xaAcrStCompileAndVerify(
		xaAirModFuncs(nth(0, dtPre)),
		xaAcrStAddAcrBclos(nth(1, dtS1)),
		nth(3, dtS1),
		nth(2, dtS1),
		true,
		0,
		0,
	)
	xaAcrStAssert((alHead(cvO2) > 0), "-O2 compile-and-verify returned 0 funcs")
	xaAcrStAssert((alHead(dtCv) > 0), "-O2 dead-trampoline program returned 0 funcs")
	return alCons(cv, stats)
}

// Check cycle-header safety, exact path lengths and post-RA CFG acceptance and rejection.
// local
// !caps: !try
func xaAcrStCfgCases() any {
	{
		ptrFn := xaAirOptRebuildFn(
			xaAirMkFn(
				"ptr_hdr_bad",
				[]any{[]any{"p", "ptr", nil}},
				[]any{"val"},
				0,
				0,
				nil,
				nil,
				nil,
				nil,
				nil,
			),
			xaAirListToVec(
				[]any{
					xaAirMkBlk(
						0,
						"entry",
						[]any{[]any{"p", "ptr", nil}},
						[]any{},
						xaAirMkTerm(
							"jump",
							[]any{[]any{alSym("blk-ref"), "hdr", []any{[]any{alSym("var"), "p"}}}},
							nil,
							nil,
						),
						nil,
					),
					xaAirMkBlk(
						1,
						"hdr",
						[]any{[]any{"q", "ptr", nil}},
						[]any{},
						xaAirMkTerm(
							"jump",
							[]any{[]any{alSym("blk-ref"), "hdr", []any{[]any{alSym("var"), "q"}}}},
							nil,
							nil,
						),
						nil,
					),
				},
			),
		)
		ptrMod := xaAirMkMod("ptr_bad", nil, []any{ptrFn}, nil)
		ptrR := xaTry(
			func() any {
				return xaAcrAuditAndRewriteMod(ptrMod, nil, nil, true)
			},
		)
		xaAcrStAssert(
			alEq(alAt(ptrR, 0), alSym("err")),
			"cycle header with raw ptr param was not rejected",
		)
	}
	xaAcrStAssert(
		(xaAcrCfgAllPaths(
			0,
			5,
			nil,
			0,
			[]any{1, 2, 4, 3, 7},
			[]any{[]any{1, 2}, []any{3}, []any{3}, nil, nil},
			"decimal_diamond",
			"acr-cfg: poll-free cycle detected in ",
		) == 8),
		"longest post-RA path did not include the longer arm and shared join",
	)
	xaAcrStExpectCfgErr(
		"poll-free-loop-after-entry",
		"mut_loop",
		[]any{
			[]any{0, "xfn_mut_loop"},
			[]any{18, 5},
			[]any{9, "rt_acr_poll"},
			[]any{0, ".Lhdr"},
			[]any{12, 7, 8},
			[]any{10, 7, 0},
			[]any{5, "ne", ".Lhdr"},
			[]any{19, 5},
			[]any{21},
		},
	)
	xaAcrStExpectCfgErr(
		"poll-free-entry-loop",
		"mut_entry_loop",
		[]any{[]any{0, "xfn_mut_el"}, []any{12, 7, 8}, []any{5, "ne", "xfn_mut_el"}, []any{21}},
	)
	xaAcrStExpectCfgErr(
		"unpolled-ext-tail-jmp",
		"mut_tail",
		[]any{[]any{0, "xfn_mut_tail"}, []any{7, "xfn_other"}},
	)
	xaAcrStExpectCfgErr(
		"unpolled-indirect-jmp-r",
		"mut_ind",
		[]any{[]any{0, "xfn_mut_ind"}, []any{2, 11, 10, 4}, []any{60, 11}},
	)
	xaAcrStExpectCfgErr(
		"spoofed-jtbl-clobbered-reg",
		"mut_spoof",
		[]any{
			[]any{0, "xfn_mut_spoof"},
			[]any{15, 11, "xjtbl_0"},
			[]any{2, 11, 10, 4},
			[]any{60, 11},
			[]any{0, "xjta_0"},
			[]any{21},
		},
	)
	xaAcrStExpectCfgErr(
		"backedge-lands-after-poll",
		"mut_after_poll",
		[]any{
			[]any{0, "xfn_mut_ap"},
			[]any{9, "rt_acr_poll"},
			[]any{0, ".Lafter"},
			[]any{11, 7, 8},
			[]any{7, ".Lafter"},
		},
	)
	xaAcrStExpectCfgErr(
		"address-taken-pad-ext-tail-jmp",
		"mut_pad",
		[]any{
			[]any{0, "xfn_mut_pad"},
			[]any{15, 0, 90000002},
			[]any{9, "rt_acr_poll"},
			[]any{21},
			[]any{0, 90000002},
			[]any{7, "xfn_other"},
		},
	)
	xaAcrStExpectCfgErr(
		"shield-bypass-dead-edge-into-pad",
		"shield_bypass",
		[]any{
			[]any{0, "xfn_shield"},
			[]any{15, 0, 90000002},
			[]any{9, "rt_acr_poll"},
			[]any{21},
			[]any{0, 90000001},
			[]any{7, 90000002},
			[]any{0, 90000002},
			[]any{7, "xfn_other"},
		},
	)
	xaAcrStExpectCfgErr(
		"polled-edge-into-pad",
		"mut_polled_pad",
		[]any{
			[]any{0, "xfn_mut_pp"},
			[]any{15, 0, 90000002},
			[]any{9, "rt_acr_poll"},
			[]any{7, 90000002},
			[]any{0, 90000002},
			[]any{7, "xfn_other"},
		},
	)
	xaAcrStExpectCfgErr(
		"rip-load-addr-taken-pad",
		"mut_rip_pad",
		[]any{
			[]any{0, "xfn_mut_rp"},
			[]any{16, 1, 90000002},
			[]any{9, "rt_acr_poll"},
			[]any{0, 90000002},
			[]any{7, "xfn_other"},
		},
	)
	xaAcrStExpectCfgErr(
		"local-call-target-entry",
		"mut_lcall",
		[]any{
			[]any{0, "xfn_mut_lc"},
			[]any{9, "rt_acr_poll"},
			[]any{9, 90000002},
			[]any{21},
			[]any{0, 90000002},
			[]any{7, "xfn_other"},
		},
	)
	xaAcrStExpectCfgErr(
		"global-entry-after-poll",
		"mut_global",
		[]any{
			[]any{0, "xfn_mut_ge"},
			[]any{9, "rt_acr_poll"},
			[]any{0, "xfn_mut_ge_alt"},
			[]any{7, "xfn_other"},
		},
	)
	{
		deadR := xaAcrVerifyPostRaCfg(
			"dead_tramp",
			[]any{
				[]any{0, "xfn_dead_tramp"},
				[]any{9, "rt_acr_poll"},
				[]any{10, 1, 7},
				[]any{5, "ne", 90000040},
				[]any{7, 90000042},
				[]any{0, 90000039},
				[]any{7, 90000040},
				[]any{0, 90000042},
				[]any{7, "xfn_other"},
				[]any{0, 90000040},
				[]any{9, "rt_b_map_get_raw"},
				[]any{7, 90000042},
			},
		)
		immR := xaAcrVerifyPostRaCfg(
			"dead_tramp_imm",
			[]any{
				[]any{0, "xfn_dead_imm"},
				[]any{9, "rt_acr_poll"},
				[]any{4, 1, 90000042},
				[]any{10, 1, 90000039},
				[]any{5, "ne", 90000040},
				[]any{7, 90000042},
				[]any{0, 90000039},
				[]any{7, 90000040},
				[]any{0, 90000042},
				[]any{7, "xfn_other"},
				[]any{0, 90000040},
				[]any{9, "rt_b_map_get_raw"},
				[]any{7, 90000042},
			},
		)
		xaAcrStAssert(
			alEq(alHead(deadR), true),
			"dead -O2 trampoline label wrongly treated as an entry root",
		)
		xaAcrStAssert(
			alEq(alHead(immR), true),
			"numeric immediate wrongly treated as a label reference",
		)
	}
	jtIr := []any{
		[]any{0, "xfn_jt"},
		[]any{9, "rt_acr_poll"},
		[]any{10, 0, 0},
		[]any{5, "e", "xjta_b_1"},
		[]any{0, ".Ldisp"},
		[]any{15, 11, "xjtbl_7"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "xjta_b_2"},
		[]any{21},
		[]any{4, 0, 1},
		[]any{21},
		[]any{0, "xjta_b_1"},
		[]any{7, ".Ldisp"},
	}
	jtOkIr := []any{
		[]any{0, "xfn_jt_ok"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "xjtbl_8"},
		[]any{44, 11, 11, 0},
		[]any{60, 11},
		[]any{0, "xjta_b_3"},
		[]any{21},
		[]any{4, 0, 1},
		[]any{21},
		[]any{0, "xjta_b_4"},
		[]any{4, 0, 2},
		[]any{21},
	}
	jtOk := xaAcrVerifyPostRaCfgOpts(
		"jt_ok",
		jtOkIr,
		xaSbPut("xjtbl_8", []any{"xjta_b_3", "xjta_b_4"}, map[any]any{}),
	)
	xaAcrStExpectCfgErrJt(
		"jtbl-exact-target-poll-free-cycle",
		"jt_cycle",
		jtIr,
		xaSbPut("xjtbl_7", []any{"xjta_b_2", "xjta_b_1"}, map[any]any{}),
	)
	xaAcrStExpectCfgErrJt(
		"jtbl-nonlocal-target",
		"jt_ext",
		jtOkIr,
		xaSbPut("xjtbl_8", []any{"xjta_b_3", "xfn_other"}, map[any]any{}),
	)
	xaAcrStExpectCfgErrJt(
		"jtbl-missing-table",
		"jt_missing",
		jtOkIr,
		xaSbPut("xjtbl_9", []any{"xjta_b_3"}, map[any]any{}),
	)
	return xaAcrStAssert(alEq(alHead(jtOk), true), "exact jump-table wiring rejected a valid dispatch")
}

// In the load-to-jump window, only the whitelisted non-clobbering moves preserve the exact table edge.
// local
// !caps: !try
func xaAcrStJtblMoveCases() any {
	prefix := []any{
		[]any{0, "xfn_jt_move"},
		[]any{9, "rt_acr_poll"},
		[]any{15, 11, "xjtbl_8"},
		[]any{44, 11, 11, 0},
	}
	suffix := []any{[]any{60, 11}, []any{0, "xjta_b_3"}, []any{21}}
	tables := xaSbPut("xjtbl_8", []any{"xjta_b_3"}, map[any]any{})
	valid := xaAppendFast(
		prefix,
		alCons([]any{1, 0, 3}, alCons([]any{1, 1, 11}, alCons([]any{2, 10, 5, -16}, suffix))),
	)
	clobber := xaAppendFast(prefix, alCons([]any{1, 0, 3}, alCons([]any{1, 11, 3}, suffix)))
	clobberMem := xaAppendFast(prefix, alCons([]any{2, 11, 5, -16}, suffix))
	nonFrame := xaAppendFast(prefix, alCons([]any{2, 0, 11, 0}, suffix))
	xaAcrStAssert(
		alHead(xaAcrVerifyPostRaCfgOpts("jt_move", valid, tables)),
		"unrelated moves invalidated a loaded jump table",
	)
	xaAcrStExpectCfgErrJt("jtbl-loaded-target-clobbered", "jt_move", clobber, tables)
	xaAcrStExpectCfgErrJt("jtbl-restore-clobbers-target", "jt_move", clobberMem, tables)
	return xaAcrStExpectCfgErrJt("jtbl-non-frame-load", "jt_move", nonFrame, tables)
}

// Jump-table dispatch fixture with the instructions `mid` between its table load and `jmp r11` (two copy-free targets
// listed in table xjtbl_jr, plus the bounds-check default).
// local
func xaAcrStJrIr(mid any) any {
	return xaAppendFast(
		[]any{
			[]any{0, "xfn_jr"},
			[]any{9, "rt_acr_poll"},
			[]any{1, 0, 3},
			[]any{10, 0, 2},
			[]any{5, "ae", ".Ljr_def"},
			[]any{15, 11, "xjtbl_jr"},
			[]any{44, 11, 11, 0},
		},
		xaAppendFast(
			mid,
			[]any{
				[]any{60, 11},
				[]any{0, "xjta_b_jr0"},
				[]any{4, 0, 1},
				[]any{21},
				[]any{0, "xjta_b_jr1"},
				[]any{4, 0, 2},
				[]any{21},
				[]any{0, ".Ljr_def"},
				[]any{4, 0, 3},
				[]any{21},
			},
		),
	)
}

// Poll-free cycle fixture: target xjta_b_jr1 of the xjtbl_jr dispatch, with the instructions `mid` between its table
// load and `jmp r11`, jumps straight back to the dispatch.
// local
func xaAcrStJrCycleIr(mid any) any {
	return xaAppendFast(
		[]any{
			[]any{0, "xfn_jrc"},
			[]any{9, "rt_acr_poll"},
			[]any{0, ".Ljr_disp"},
			[]any{15, 11, "xjtbl_jr"},
			[]any{44, 11, 11, 0},
		},
		xaAppendFast(
			mid,
			[]any{
				[]any{60, 11},
				[]any{0, "xjta_b_jr0"},
				[]any{21},
				[]any{0, "xjta_b_jr1"},
				[]any{7, ".Ljr_disp"},
			},
		),
	)
}

// Run the x86-64 verifier on IR with jump-table map jm and assert an acr-cfg reject naming needle.
// local
// !caps: !try
func xaAcrStExpectCfgMsg(label any, ir any, jm any, needle any) any {
	r := xaTry(
		func() any {
			return xaAcrVerifyPostRaCfgOpts(label, ir, jm)
		},
	)
	if (alEq(alAt(r, 0), alSym("err")) &&
		alTruthy(xaAcrPStartsWithP(alAt(r, 1), "acr-cfg:")) &&
		(stringFind(alAt(r, 1), needle, 0) >= 0)) {
		return true
	} else {
		panic(alCat("acr-pass-selftest FAILED (expected acr-cfg reject containing \"", needle, "\" for ", label, "): ", formatSexp(r)))
	}
}

// Compile forms through Stage 1, the ACR rewrite, the x86-64 backend and the production peephole at -O1 and -O2,
// verifying each function's post-RA CFG with its exact jump tables (an unclaimed target aborts the selftest).
// local
// !caps: (!jit !io !try)
func xaAcrStJtPipeline(label any, forms any) any {
	s1 := xaAirM4bStage1User(forms, "all", true, nil, nil)
	r1 := xaAcrAuditAndRewriteMod(nth(4, s1), nth(2, s1), nth(6, s1), true)
	cv1 := xaAcrStCompileAndVerify(
		xaAirModFuncs(nth(0, r1)),
		xaAcrStAddAcrBclos(nth(1, s1)),
		nth(3, s1),
		nth(2, s1),
		nil,
		0,
		0,
	)
	s2 := xaAirM4bStage1User(forms, "all", true, nil, true)
	r2 := xaAcrAuditAndRewriteMod(nth(4, s2), nth(2, s2), nth(6, s2), true)
	cv2 := xaAcrStCompileAndVerify(
		xaAirModFuncs(nth(0, r2)),
		xaAcrStAddAcrBclos(nth(1, s2)),
		nth(3, s2),
		nth(2, s2),
		true,
		0,
		0,
	)
	return xaAcrStAssert(((alHead(cv1) > 0) && (alHead(cv2) > 0)), alCat(label, " compiled 0 funcs"))
}

// Source of `name`, a dense switch on code (keys 20..29, default arm dflt) that runs only when p0 equals k: the
// backend then knows the value its saved temp is restored to before `jmp r11` and constant forwarding rewrites
// that restore into `mov reg, imm`, or `xor reg, reg` for 0.
// local
func xaAcrStJtConstSw(name any, k any, dflt any) any {
	return []any{
		alSym("def"),
		name,
		[]any{[]any{alSym("p0"), alSym("i64")}, []any{alSym("code"), alSym("i64")}},
		alSym("->"),
		alSym("str"),
		[]any{
			alSym("if"),
			[]any{alSym("fx="), alSym("p0"), k},
			[]any{
				alSym("case"),
				alSym("code"),
				[]any{20, "a"},
				[]any{21, "b"},
				[]any{22, "c"},
				[]any{23, "d"},
				[]any{24, "e"},
				[]any{25, "f"},
				[]any{26, "g"},
				[]any{27, "h"},
				[]any{28, "i"},
				[]any{29, "j"},
				[]any{alSym("else"), dflt},
			},
			[]any{alSym("str"), alSym("p0")},
		},
	}
}

// Constant-forwarded temp restores keep the dispatch: `mov reg, imm` and a self-zeroing xor32/xor64 verify, a
// poll-free cycle through either stays caught through the exact table edges, and the same forms writing r11 and a
// non-self xor32 fail closed. The switches whose restore the production peephole forwards from p0 = 999, 0, -42 and
// 268435455 (the largest fixnum whose tagged value fits an i32), and with p0 absent from the arms, verify.
// local
// !caps: (!jit !io !try)
func xaAcrStJtConstRestoreCases(jm any) any {
	xaAcrStAssert(
		alHead(xaAcrVerifyPostRaCfgOpts("jr_mov_imm", xaAcrStJrIr([]any{[]any{4, 0, 42}}), jm)),
		"a mov reg, imm temp restore dropped the jump-table dispatch",
	)
	xaAcrStAssert(
		alHead(xaAcrVerifyPostRaCfgOpts("jr_xor32_self", xaAcrStJrIr([]any{[]any{163, 0, 0}}), jm)),
		"a self-zeroing xor32 temp restore dropped the jump-table dispatch",
	)
	xaAcrStAssert(
		alHead(xaAcrVerifyPostRaCfgOpts("jr_xor64_self", xaAcrStJrIr([]any{[]any{27, 0, 0}}), jm)),
		"a self-zeroing xor64 temp restore dropped the jump-table dispatch",
	)
	xaAcrStExpectCfgMsg(
		"jr_cycle_mov_imm",
		xaAcrStJrCycleIr([]any{[]any{4, 0, 42}}),
		jm,
		"poll-free cycle",
	)
	xaAcrStExpectCfgMsg(
		"jr_cycle_xor32",
		xaAcrStJrCycleIr([]any{[]any{163, 0, 0}}),
		jm,
		"poll-free cycle",
	)
	xaAcrStExpectCfgMsg(
		"jr_mov_imm_r11",
		xaAcrStJrIr([]any{[]any{4, 11, 42}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_xor32_r11",
		xaAcrStJrIr([]any{[]any{163, 11, 11}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_xor64_r11",
		xaAcrStJrIr([]any{[]any{27, 11, 11}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_xor32_mix",
		xaAcrStJrIr([]any{[]any{163, 0, 3}}),
		jm,
		"unclaimed jump-table target",
	)
	return xaAcrStJtPipeline(
		"constant-forwarded restore program",
		[]any{
			xaAcrStJtConstSw(
				alSym("jr-b2"),
				999,
				[]any{alSym("cat"), []any{alSym("str"), alSym("p0")}, []any{alSym("str"), alSym("code")}},
			),
			xaAcrStJtConstSw(
				alSym("jr-b2-zero"),
				0,
				[]any{alSym("cat"), []any{alSym("str"), alSym("p0")}, []any{alSym("str"), alSym("code")}},
			),
			xaAcrStJtConstSw(
				alSym("jr-b2-neg"),
				-42,
				[]any{alSym("cat"), []any{alSym("str"), alSym("p0")}, []any{alSym("str"), alSym("code")}},
			),
			xaAcrStJtConstSw(
				alSym("jr-b2-i32"),
				268435455,
				[]any{alSym("cat"), []any{alSym("str"), alSym("p0")}, []any{alSym("str"), alSym("code")}},
			),
			xaAcrStJtConstSw(alSym("jr-b2-min"), 999, []any{alSym("str"), alSym("code")}),
		},
	)
}

// Complements xa-acr-st-jtbl-move-cases: a poll-free cycle through a target of a dispatch whose temp restore was
// forwarded into a copy is still caught (its edges stay the exact table), any other instruction in the load-to-jump
// window (an ALU op, a lea, a store, a call) drops the dispatch, constant-forwarded restores keep it
// (xa-acr-st-jt-const-restore-cases), and the nested switches of exp.cron err-text, whose restore slot forwarding
// rewrites into a copy (as in exp.protobuf dec-scalar and exp.dwarf_line exec-ext), verify.
// local
// !caps: (!jit !io !try)
func xaAcrStJtRestoreCases() any {
	jm := xaSbPut("xjtbl_jr", []any{"xjta_b_jr0", "xjta_b_jr1"}, map[any]any{})
	xaAcrStExpectCfgMsg("jr_cycle", xaAcrStJrCycleIr([]any{[]any{1, 0, 3}}), jm, "poll-free cycle")
	xaAcrStExpectCfgMsg(
		"jr_xor_mix",
		xaAcrStJrIr([]any{[]any{27, 0, 3}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_lea",
		xaAcrStJrIr([]any{[]any{14, 0, 3, 8}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_store",
		xaAcrStJrIr([]any{[]any{3, 5, -16, 0}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStExpectCfgMsg(
		"jr_call",
		xaAcrStJrIr([]any{[]any{9, "rt_b_cons"}}),
		jm,
		"unclaimed jump-table target",
	)
	xaAcrStJtConstRestoreCases(jm)
	return xaAcrStJtPipeline(
		"nested switch program",
		[]any{
			[]any{
				alSym("def-"),
				alSym("nest-sw"),
				[]any{[]any{alSym("code"), alSym("i64")}},
				alSym("->"),
				alSym("str"),
				[]any{
					alSym("case"),
					alSym("code"),
					[]any{20, "unknown rule part"},
					[]any{21, "duplicate rule part"},
					[]any{22, "malformed rule part"},
					[]any{23, "unsupported rule part"},
					[]any{24, "FREQ is required"},
					[]any{25, "COUNT and UNTIL are mutually exclusive"},
					[]any{26, "BYDAY ordinals need FREQ=MONTHLY or YEARLY"},
					[]any{27, "BYMONTHDAY is not allowed with FREQ=WEEKLY"},
					[]any{28, "BYSETPOS needs another BYxxx part"},
					[]any{29, "BYDAY ordinal outside -5..5 for a monthly scope"},
					[]any{
						alSym("else"),
						[]any{
							alSym("cat"),
							"invalid value for ",
							[]any{
								alSym("case"),
								alSym("code"),
								[]any{0, "FREQ"},
								[]any{1, "INTERVAL (1..10000)"},
								[]any{2, "COUNT (1..100000)"},
								[]any{3, "UNTIL (YYYYMMDDTHHMMSSZ)"},
								[]any{4, "WKST"},
								[]any{5, "BYMONTH"},
								[]any{6, "BYMONTHDAY"},
								[]any{7, "BYDAY"},
								[]any{8, "BYHOUR"},
								[]any{9, "BYMINUTE"},
								[]any{10, "BYSECOND"},
								[]any{alSym("else"), "BYSETPOS"},
							},
						},
					},
				},
			},
			[]any{
				alSym("def"),
				alSym("use-nest-sw"),
				[]any{alSym("c")},
				[]any{alSym("nest-sw"), alSym("c")},
			},
		},
	)
}

// Verify inline 2-instruction x86-64 preemption fast-path acceptance (GS + tc-r15) and fail-closed mutation rejection.
// local
// !caps: !try
func xaAcrStInlinePollCases() any {
	gsB := xaAcrInlineDecBytesGs()
	r15B := xaAcrInlineDecBytesR15()
	badOffB := bytesConcat([]any{bytesU32(746801253), bytesByte(37), bytesU32(122888), bytesByte(1)})
	badImmB := bytesConcat([]any{bytesU32(746801253), bytesByte(37), bytesU32(122880), bytesByte(0)})
	loopSrc := []any{
		[]any{0, "xfn_ip_ok"},
		[]any{9, "rt_acr_poll"},
		[]any{0, ".Lhdr"},
		[]any{9, "rt_acr_poll"},
		[]any{12, 7, 8},
		[]any{10, 7, 0},
		[]any{5, "ne", ".Lhdr"},
		[]any{21},
	}
	gsIr := xaAcrInlinePollX64(loopSrc, "ip_ok", nil)
	r15Ir := xaAcrInlinePollX64(loopSrc, "ip_ok_r15", true)
	gsV := xaAcrVerifyPostRaCfgNorm("ip_ok", gsIr, nil, nil)
	r15V := xaAcrVerifyPostRaCfgNorm("ip_ok_r15", r15Ir, nil, true)
	xaAcrStAssert(alEq(alHead(gsV), true), "valid GS inline poll loop rejected")
	xaAcrStAssert(alEq(alHead(r15V), true), "valid tc-r15 inline poll loop rejected")
	xaAcrStExpectCfgErrMode("inline-r15-loop-in-gs-mode", "ip_r15_gs", r15Ir, nil)
	xaAcrStExpectCfgErrMode("inline-gs-loop-in-r15-mode", "ip_gs_r15", gsIr, true)
	xaAcrStExpectCfgErrMode(
		"inline-r15-tail-in-gs-mode",
		"ip_r15_t_gs",
		[]any{
			[]any{0, "xfn_ip_rg"},
			[]any{48, r15B},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
		nil,
	)
	xaAcrStExpectCfgErrMode(
		"inline-gs-tail-in-r15-mode",
		"ip_gs_t_r15",
		[]any{
			[]any{0, "xfn_ip_gr"},
			[]any{48, gsB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
		true,
	)
	xaAcrStExpectCfgErr(
		"inline-missing-dec",
		"ip_no_dec",
		[]any{
			[]any{0, "xfn_ip_nd"},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-wrong-off",
		"ip_bad_off",
		[]any{
			[]any{0, "xfn_ip_bo"},
			[]any{48, badOffB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-wrong-imm",
		"ip_bad_imm",
		[]any{
			[]any{0, "xfn_ip_bi"},
			[]any{48, badImmB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-wrong-cc",
		"ip_bad_cc",
		[]any{
			[]any{0, "xfn_ip_cc"},
			[]any{48, gsB},
			[]any{5, "l", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-wrong-callee",
		"ip_bad_callee",
		[]any{
			[]any{0, "xfn_ip_cal"},
			[]any{48, gsB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_self"},
			[]any{7, ".Lacr_pr_0"},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-missing-resume-jmp",
		"ip_no_jmp",
		[]any{
			[]any{0, "xfn_ip_nj"},
			[]any{48, gsB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{21},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-wrong-resume-target",
		"ip_bad_res",
		[]any{
			[]any{0, "xfn_ip_br"},
			[]any{48, gsB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_other"},
			[]any{0, ".Lacr_other"},
			[]any{21},
		},
	)
	xaAcrStExpectCfgErr(
		"inline-dup-cold-lbl",
		"ip_dup_cold",
		[]any{
			[]any{0, "xfn_ip_dc"},
			[]any{48, gsB},
			[]any{5, "le", ".Lacr_p_0"},
			[]any{0, ".Lacr_pr_0"},
			[]any{7, "xfn_other"},
			[]any{0, ".Lacr_p_0"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_0"},
			[]any{0, ".Lacr_p_0"},
			[]any{21},
		},
	)
	return xaAcrStExpectCfgErr(
		"inline-loop-bad-cc",
		"ip_loop_cc",
		[]any{
			[]any{0, "xfn_ip_lc"},
			[]any{9, "rt_acr_poll"},
			[]any{0, ".Lhdr"},
			[]any{48, gsB},
			[]any{5, "l", ".Lacr_p_1"},
			[]any{0, ".Lacr_pr_1"},
			[]any{12, 7, 8},
			[]any{5, "ne", ".Lhdr"},
			[]any{21},
			[]any{0, ".Lacr_p_1"},
			[]any{9, "rt_acr_poll_slow"},
			[]any{7, ".Lacr_pr_1"},
		},
	)
}

// Check audit, actor rewrites, polls and post-RA CFG safety in pipeline order.
// !caps: (!jit !io !try)
func xaAcrSelftestPass() any {
	xaAcrStAuditCases()
	r := xaAcrStRewriteProgram()
	cv := alHead(r)
	stats := alTail(r)
	xaAcrStCfgCases()
	xaAcrStJtblMoveCases()
	xaAcrStJtRestoreCases()
	xaAcrStInlinePollCases()
	xaAcrStFrontFastPath()
	return alCat("acr-pass-selftest ok: funcs=", alStr(alHead(cv)), " rewrites=", alStr(nth(1, stats)), " polls=", alStr(nth(2, stats)), " max_nonpoll=", alStr(alTail(cv)))
}

