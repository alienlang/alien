// [Alien pure view (go) | 73 fns, 0 structs | 0 effectful]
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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
func alMapFold[A any, K comparable, V any](fn func(A, K, V) A, init A, m map[K]V) A {
	acc := init
	for k, v := range m {
		acc = fn(acc, k, v)
	}
	return acc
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

// Table of all 38 zero-copy C-ABI crypto exports: (c-sym fast-rt alien-export nargs).
func xclShimOps() any {
	return []any{
		[]any{
			"alien_aes128_gcm_seal",
			"rt_zc_aes128_gcm_seal_ctx",
			"crypto_cabi/alien-aes128-gcm-seal",
			12,
		},
		[]any{
			"alien_aes128_gcm_open",
			"rt_zc_aes128_gcm_open_ctx",
			"crypto_cabi/alien-aes128-gcm-open",
			12,
		},
		[]any{
			"alien_aes128_gcm_open_noclobb",
			"rt_zc_aes128_gcm_open_noclobb_ctx",
			"crypto_cabi/alien-aes128-gcm-open-noclobb",
			12,
		},
		[]any{
			"alien_aes256_gcm_seal",
			"rt_zc_aes256_gcm_seal_ctx",
			"crypto_cabi/alien-aes256-gcm-seal",
			12,
		},
		[]any{
			"alien_aes256_gcm_open",
			"rt_zc_aes256_gcm_open_ctx",
			"crypto_cabi/alien-aes256-gcm-open",
			12,
		},
		[]any{
			"alien_aes256_gcm_open_noclobb",
			"rt_zc_aes256_gcm_open_noclobb_ctx",
			"crypto_cabi/alien-aes256-gcm-open-noclobb",
			12,
		},
		[]any{
			"alien_chacha20_poly1305_seal",
			"rt_zc_chacha20_poly1305_seal_ctx",
			"crypto_cabi/alien-chacha20-poly1305-seal",
			12,
		},
		[]any{
			"alien_chacha20_poly1305_open",
			"rt_zc_chacha20_poly1305_open_ctx",
			"crypto_cabi/alien-chacha20-poly1305-open",
			12,
		},
		[]any{
			"alien_chacha20_poly1305_open_noclobb",
			"rt_zc_chacha20_poly1305_open_noclobb_ctx",
			"crypto_cabi/alien-chacha20-poly1305-open-noclobb",
			12,
		},
		[]any{"alien_sha256", "rt_zc_sha256_raw", "crypto_cabi/alien-sha256", 4},
		[]any{"alien_hmac_sha256", "rt_zc_hmac_sha256_raw", "crypto_cabi/alien-hmac-sha256", 6},
		[]any{
			"alien_hmac_sha256_trunc",
			"rt_zc_hmac_sha256_trunc_raw",
			"crypto_cabi/alien-hmac-sha256-trunc",
			6,
		},
		[]any{
			"alien_aes128_ecb_block",
			"rt_zc_aes128_ecb_block_raw",
			"crypto_cabi/alien-aes128-ecb-block",
			6,
		},
		[]any{
			"alien_aes256_ecb_block",
			"rt_zc_aes256_ecb_block_raw",
			"crypto_cabi/alien-aes256-ecb-block",
			6,
		},
		[]any{"alien_chacha20_block", "rt_zc_chacha20_block_raw", "crypto_cabi/alien-chacha20-block", 7},
		[]any{
			"alien_chacha20_hp_mask",
			"rt_zc_chacha20_hp_mask_raw",
			"crypto_cabi/alien-chacha20-hp-mask",
			6,
		},
		[]any{"alien_chacha20_xor", "rt_zc_chacha20_xor_raw", "crypto_cabi/alien-chacha20-xor", 9},
		[]any{
			"alien_aes128_ecb_ctx_init",
			"rt_zc_aes128_ecb_ctx_init",
			"crypto_cabi/alien-aes128-ecb-ctx-init",
			3,
		},
		[]any{
			"alien_aes128_ecb_ctx_encrypt_block",
			"rt_zc_aes128_ecb_ctx_encrypt_block",
			"crypto_cabi/alien-aes128-ecb-ctx-encrypt-block",
			5,
		},
		[]any{
			"alien_aes128_ecb_ctx_hp_mask",
			"rt_zc_aes128_ecb_ctx_hp_mask",
			"crypto_cabi/alien-aes128-ecb-ctx-hp-mask",
			5,
		},
		[]any{
			"alien_aes128_ecb_ctx_wipe",
			"rt_zc_aes128_ecb_ctx_wipe",
			"crypto_cabi/alien-aes128-ecb-ctx-wipe",
			1,
		},
		[]any{
			"alien_aes256_ecb_ctx_init",
			"rt_zc_aes256_ecb_ctx_init",
			"crypto_cabi/alien-aes256-ecb-ctx-init",
			3,
		},
		[]any{
			"alien_aes256_ecb_ctx_encrypt_block",
			"rt_zc_aes256_ecb_ctx_encrypt_block",
			"crypto_cabi/alien-aes256-ecb-ctx-encrypt-block",
			5,
		},
		[]any{
			"alien_aes256_ecb_ctx_hp_mask",
			"rt_zc_aes256_ecb_ctx_hp_mask",
			"crypto_cabi/alien-aes256-ecb-ctx-hp-mask",
			5,
		},
		[]any{
			"alien_aes256_ecb_ctx_wipe",
			"rt_zc_aes256_ecb_ctx_wipe",
			"crypto_cabi/alien-aes256-ecb-ctx-wipe",
			1,
		},
		[]any{
			"alien_aes128_gcm_ctx_init",
			"rt_zc_aes128_gcm_ctx_init",
			"crypto_cabi/alien-aes128-gcm-ctx-init",
			3,
		},
		[]any{
			"alien_aes128_gcm_ctx_seal",
			"rt_zc_aes128_gcm_ctx_seal_ctx",
			"crypto_cabi/alien-aes128-gcm-ctx-seal",
			11,
		},
		[]any{
			"alien_aes128_gcm_ctx_open",
			"rt_zc_aes128_gcm_ctx_open_ctx",
			"crypto_cabi/alien-aes128-gcm-ctx-open",
			11,
		},
		[]any{
			"alien_aes128_gcm_ctx_open_noclobb",
			"rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
			"crypto_cabi/alien-aes128-gcm-ctx-open-noclobb",
			11,
		},
		[]any{
			"alien_aes128_gcm_ctx_wipe",
			"rt_zc_aes128_gcm_ctx_wipe",
			"crypto_cabi/alien-aes128-gcm-ctx-wipe",
			1,
		},
		[]any{
			"alien_aes256_gcm_ctx_init",
			"rt_zc_aes256_gcm_ctx_init",
			"crypto_cabi/alien-aes256-gcm-ctx-init",
			3,
		},
		[]any{
			"alien_aes256_gcm_ctx_seal",
			"rt_zc_aes256_gcm_ctx_seal_ctx",
			"crypto_cabi/alien-aes256-gcm-ctx-seal",
			11,
		},
		[]any{
			"alien_aes256_gcm_ctx_open",
			"rt_zc_aes256_gcm_ctx_open_ctx",
			"crypto_cabi/alien-aes256-gcm-ctx-open",
			11,
		},
		[]any{
			"alien_aes256_gcm_ctx_open_noclobb",
			"rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
			"crypto_cabi/alien-aes256-gcm-ctx-open-noclobb",
			11,
		},
		[]any{
			"alien_aes256_gcm_ctx_wipe",
			"rt_zc_aes256_gcm_ctx_wipe",
			"crypto_cabi/alien-aes256-gcm-ctx-wipe",
			1,
		},
		[]any{
			"alien_hkdf_sha256_extract",
			"rt_zc_hkdf_sha256_extract_raw",
			"crypto_cabi/alien-hkdf-sha256-extract",
			6,
		},
		[]any{
			"alien_hkdf_sha256_expand",
			"rt_zc_hkdf_sha256_expand_raw",
			"crypto_cabi/alien-hkdf-sha256-expand",
			6,
		},
		[]any{
			"alien_hkdf_sha256_expand_label",
			"rt_zc_hkdf_sha256_expand_label_raw",
			"crypto_cabi/alien-hkdf-sha256-expand-label",
			8,
		},
	}
}

// Build single-source-of-truth HAMT map `base-c-sym -> op-row` directly from `xcl-shim-ops` (O(1) per lookup, zero duplication).
func xclShimOpsMap() map[any]any {
	return xavListFold(
		func(m map[any]any, row any) map[any]any {
			return alNarrow[map[any]any](alPut(m, alHead(row), row))
		},
		map[any]any{},
		xclShimOps(),
	)
}

// Linear fallback lookup for an entry in `xcl-shim-ops` by base C symbol name.
// local
func xclShimOpFindIn(rows any, base string) any {
	if (rows == nil) {
		return nil
	} else if alEqual(caar(rows), base) {
		return alHead(rows)
	} else {
		return xclShimOpFindIn(alTail(rows), base)
	}
}

// Resolve `base` against precomputed `xcl-shim-ops-map` `smap` (O(1)) or directly from `xcl-shim-ops` (single source of truth).
// local
func xclShimOpLookup(base string, smap any) any {
	if mapp(smap) {
		return alGet(smap, base)
	} else {
		return xclShimOpFindIn(xclShimOps(), base)
	}
}

// True when `v` is an incoming callee-saved register / link-register identity (`k == 7`, `v >= 23`).
func xclCsP(v int64) bool {
	return (((v & 7) == 7) && (v >= 23))
}

// Encode incoming identity for register key `r`.
func xclCsId(r int64) int64 {
	return alWrap((23 + alWrap((8 * r))))
}

// True when `v` is a verdict-tainted scalar (`22` raw or `30` tagged-fixnum).
func xclVerdictP(v int64) bool {
	return ((v == 22) || (v == 30))
}

// True when `v` is a `TCB_HI` pointer (plain `51` or offset-tagged `51 + 64*(off+1)`).
func xclTcbHiP(v int64) bool {
	return ((v & 63) == 51)
}

// Tag `TCB_HI` with exact byte offset `off >= 0`.
func xclTcbHiWithOff(off int64) int64 {
	return alWrap((51 + alWrap((64 * alWrap((off + 1))))))
}

// Extract exact TCB base offset from `TCB_HI(off)`, or -1 if untagged.
func xclTcbHiOff(v int64) int64 {
	if (alTruthy(xclTcbHiP(v)) && (v > 51)) {
		return alWrap((alShr(v, 6) - 1))
	} else {
		return -1
	}
}

// Exact byte offset into TCB for effective address `ea` (`sub == 11` or offset-tagged `TCB_HI`), or -1.
func xclEaTcbOff(ea any) int64 {
	if ((ea == nil) || (!(alAt(ea, 0) == 2))) {
		return -1
	} else {
		d := alAt(ea, 1)
		sub := alAt(ea, 2)
		if (sub == 11) {
			return d
		} else if alTruthy(xclTcbHiP(sub)) {
			bo := xclTcbHiOff(sub)
			if (bo >= 0) {
				return alWrap((bo + d))
			} else {
				return -1
			}
		} else {
			return -1
		}
	}
}

// Canonical 15-slot AArch64 `TC_SAVE_BUF` slot index (`0..14`, `buf_off = 8*slot`) -> exact TCB byte offset, or -1.
func xclA64TcSlotTcb(slot int64) int64 {
	__xar_case_k := slot
	switch __xar_case_k {
	case 0:
		return 208
	case 1:
		return 63392
	case 2:
		return 320
	case 3:
		return 504
	case 4:
		return 344
	case 5:
		return 352
	case 6:
		return 360
	case 7:
		return 376
	case 8:
		return 384
	case 9:
		return 392
	case 10:
		return 65496
	case 11:
		return 200
	case 12:
		return 216
	case 13:
		return 224
	case 14:
		return 70064
	default:
		return -1
	}
}

// Inverse of `xcl-a64-tc-slot-tcb`: exact TCB byte offset -> canonical `TC_SAVE_BUF` slot index `0..14`, or -1.
func xclA64TcbToSlot(tcbOff int64) int64 {
	__xar_case_k := tcbOff
	switch __xar_case_k {
	case 208:
		return 0
	case 63392:
		return 1
	case 320:
		return 2
	case 504:
		return 3
	case 344:
		return 4
	case 352:
		return 5
	case 360:
		return 6
	case 376:
		return 7
	case 384:
		return 8
	case 392:
		return 9
	case 65496:
		return 10
	case 200:
		return 11
	case 216:
		return 12
	case 224:
		return 13
	case 70064:
		return 14
	default:
		return -1
	}
}

// True when `d` is one of the 5 fast-path `TC_SAVE_BUF` byte offsets written unconditionally by `__xa_a64_tramp_entry`.
func xclA64FastSaveOffP(d int64) bool {
	return ((d == 16) || (d == 24) || (d == 80) || (d == 96) || (d == 128))
}

// Callee-saved register keys tracked for identity preservation on shim policy `pol` (excluding `x28=TCB` on `pk >= 7`,
// `x29` caller FP on `pk == 8`, and `x19..x22` GC nil-cleared by `catch-f`/`catch-r`).
func xclShimCsRegs(arch string, pol any) any {
	pk := alAt(pol, 0)
	sub := func() any { if (alLen(pol) > 2) { return alAt(pol, 2) }; return nil }()
	if (pk < 4) {
		return nil
	} else if alEqual(arch, "aarch64") {
		if (pk == 7) {
			return []any{19, 20, 21, 22, 23, 24, 25, 26, 27, 29, 30, 40, 41, 42, 43, 44, 45, 46, 47}
		} else if ((pk == 8) && (alEq(sub, alSym("catch-f")) || alEq(sub, alSym("catch-r")))) {
			return []any{23, 24, 25, 26, 27, 30, 40, 41, 42, 43, 44, 45, 46, 47}
		} else if (pk == 8) {
			return []any{19, 20, 21, 22, 23, 24, 25, 26, 27, 30, 40, 41, 42, 43, 44, 45, 46, 47}
		} else {
			return []any{19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 40, 41, 42, 43, 44, 45, 46, 47}
		}
	} else {
		return []any{3, 5, 12, 13, 14, 15}
	}
}

// Initial `(key . cs-id)` entry bindings for shim policy `pol`.
func xclShimCsInit(arch string, pol any) any {
	return xclMapl(
		func(r any) any {
			return alCons(r, xclCsId(r))
		},
		xclShimCsRegs(arch, pol),
	)
}

// Verify every callee-saved register (and `x30`, plus special pointer identities `x28`/`x29`/`x9` on AArch64
// `pk 7..8` helpers) still holds its exact incoming identity at exit.
func xclShimCsCheck(cx any, i int64, st any) any {
	pol := alGet(cx, "pol")
	pk := alAt(pol, 0)
	bad := xclShimCsBad(st, xclShimCsRegs(alGet(cx, "arch"), pol), nil)
	cx1 := func() any {
		if (bad == nil) {
			return cx
		} else {
			return xclErrK(
				cx,
				i,
				"cs-id",
				alCat("callee-saved/link register not preserved at shim exit: ", stringJoin(
					xclMapl(
						func(k any) any {
							return xclKname(cx, k)
						},
						bad,
					),
					",",
				)),
			)
		}
	}()
	if ((pk == 7) && ((!(xclRv(st, 28) == 11)) || (!(xclRv(st, 9) == 35)))) {
		return xclErrK(cx1, i, "cs-sp", "special pointer register (x28/x9) not preserved at TC helper exit")
	} else if ((pk == 8) && ((!(xclRv(st, 28) == 11)) || (!(xclRv(st, 29) == 59)))) {
		return xclErrK(
			cx1,
			i,
			"cs-sp",
			"special pointer register (x28/x29) not preserved at outlined helper exit",
		)
	} else {
		return cx1
	}
}

// Accumulate register keys in `ks` whose value in `st` does not equal `xcl-cs-id(k)`.
// local
func xclShimCsBad(st any, ks any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else if (xclRv(st, alHead(ks)) == xclCsId(alHead(ks))) {
		return xclShimCsBad(st, alTail(ks), acc)
	} else {
		return xclShimCsBad(st, alTail(ks), alCons(alHead(ks), acc))
	}
}

// Track exact canonical 15-slot `(buf_off, tcb_off)` transfers in `pk == 7` (`__xa_a64_tramp_tc_{save,rest}`):
// `st[88]` holds the exact loaded canonical slot index `0..14` in `x16`; `st[87]` sets bit `s` ONLY when `x16`
// is stored to the matching destination offset (`xcl-a64-tc-slot-tcb(s)` / `8*s`). Swapping any two slots fails.
func xclShimTcHelperTrack(stPre any, stPost any, ins any, sym string) any {
	mem := alAt(ins, 4)
	dsts := alAt(ins, 2)
	zd := func() any { if (alAt(ins, 8) == nil) { return nil }; return alAt(ins, 8) }()
	srcs := alAt(ins, 3)
	ea := func() any { if (mem == nil) { return nil }; return xclEa(stPre, mem) }()
	saveP := alEqual(sym, "__xa_a64_tramp_tc_save")
	restP := alEqual(sym, "__xa_a64_tramp_tc_rest")
	if ((!(ea == nil)) &&
		(alAt(ea, 0) == 2) &&
		(alAt(mem, 4) == 1) &&
		(alAt(mem, 3) == 8) &&
		alEqual(dsts, []any{16})) {
		sub := alAt(ea, 2)
		d := alAt(ea, 1)
		if (alTruthy(saveP) && ((sub == 11) || alTruthy(xclTcbHiP(sub)))) {
			return xclSet(stPost, 88, xclA64TcbToSlot(xclEaTcbOff(ea)))
		} else if (alTruthy(restP) && (sub == 35) && (d >= 0) && (d < 120) && ((d & 7) == 0)) {
			return xclSet(stPost, 88, alShr(d, 3))
		} else {
			return xclSet(stPost, 88, -1)
		}
	} else if ((!(ea == nil)) &&
		(alAt(ea, 0) == 2) &&
		(alAt(mem, 4) == 2) &&
		(alAt(mem, 3) == 8) &&
		alEqual(srcs, []any{16})) {
		sub := alAt(ea, 2)
		d := alAt(ea, 1)
		tag := xclRv(stPre, 88)
		if (alTruthy(saveP) &&
			(sub == 35) &&
			(d >= 0) &&
			(d < 120) &&
			((d & 7) == 0) &&
			(tag == alShr(d, 3))) {
			return xclSet(stPost, 87, (xclRv(stPost, 87) | alWrap(alShl(1, tag))))
		} else if (alTruthy(restP) &&
			((sub == 11) || alTruthy(xclTcbHiP(sub))) &&
			(tag >= 0) &&
			(tag < 15) &&
			(xclEaTcbOff(ea) == xclA64TcSlotTcb(tag))) {
			return xclSet(stPost, 87, (xclRv(stPost, 87) | alWrap(alShl(1, tag))))
		} else {
			return stPost
		}
	} else if (alTruthy(xclIntInP(16, dsts)) || alTruthy(xclIntInP(16, zd))) {
		return xclSet(stPost, 88, -1)
	} else {
		return stPost
	}
}

// Required `st[87]` progress bitmask at `ret` for each AArch64 `pk == 8` outlined trampoline helper subkind.
// Bits 0..14: exact TC slot transfers; 16: x9[128]; 17: TCB[70040]; 18: TCB[344/70016]; 19: TCB[352/70024];
// 20: TCB[360/70048]; 21: TCB[208]; 22: restore-complete; 23: entry-save-complete; 24..26: err/arena/unw cleanup.
func xclShimP8ReqMask(sub any) int64 {
	if alEq(sub, alSym("entry")) {
		return 12522508
	} else if alEq(sub, alSym("exit")) {
		return 5111808
	} else if alEq(sub, alSym("catch-f")) {
		return 120460300
	} else if alEq(sub, alSym("catch-r")) {
		return 123600896
	} else {
		return -1
	}
}

// Clear bitmask `bits` from `m`.
// local
func xclBitClr(m int64, bits int64) int64 {
	return (m & (-1 ^ bits))
}

// Invalidate the active `'tramp-entry` save-buffer token in cell `-3` if `[lo, end)` overlaps `[blo, blo+120)` or `[blo+128, blo+136)`.
func xclShimInvalSbTok(st any, lo int64, end int64) any {
	bv3 := alMapGetOr(alAt(st, 1), -3, -1)
	hit := alAnd(
		(xclK(bv3) == 5),
		func() any {
			return func() any {
				blo := xclSplo(bv3)
				return (((lo < alWrap((blo + 120))) && (end > blo)) ||
					((lo < alWrap((blo + 136))) && (end > alWrap((blo + 128)))))
			}()
		},
	)
	if alTruthy(hit) {
		return []any{alAt(st, 0), alDel(alAt(st, 1), -3)}
	} else {
		return st
	}
}

// Validate a load of width `w` at byte offset `d` from `TC_SAVE_BUF (35)` under `pol`, returning an error string or nil.
func xclShimP8BufLoadErr(st any, pol any, d int64, w int64) any {
	pk := func() any { if (pol == nil) { return 0 }; return alAt(pol, 0) }()
	sub := func() any { if ((!(pol == nil)) && (alLen(pol) > 2)) { return alAt(pol, 2) }; return nil }()
	if (pk == 7) {
		if ((d >= 0) && (alWrap((d + w)) <= 120)) {
			return nil
		} else {
			return "TC save buffer load outside valid range"
		}
	} else if (!(pk == 8)) {
		return "TC save buffer load outside valid range"
	} else if alEq(sub, alSym("entry")) {
		return "TC save buffer load forbidden in outlined entry helper"
	} else if (!(((d >= 0) && (alWrap((d + w)) <= 120)) || ((d >= 128) && (alWrap((d + w)) <= 136)))) {
		return "TC save buffer load outside valid range"
	} else if (alEq(sub, alSym("catch-f")) || (alEq(sub, alSym("exit")) && (!(xclRv(st, 85) == 1)))) {
		fastOk := alOr(
			alAnd((w == 8), func() any { return xclA64FastSaveOffP(d) }),
			func() any {
				return alAnd(
					(w == 16),
					func() any {
						return alAnd(xclA64FastSaveOffP(d), func() any { return xclA64FastSaveOffP(alWrap((d + 8))) })
					},
				)
			},
		)
		if alTruthy(fastOk) {
			return nil
		} else if alEq(sub, alSym("exit")) {
			return "non-fast-slot TC save buffer load without proven buf[128] != 0"
		} else {
			return "TC save buffer load outside fast-path slots in catch_f"
		}
	} else {
		return nil
	}
}

// Validate a `pk == 8` `'entry` store overlapping `[TCB+360..368)` (`TCB_TRAP_IP`): requires exact 8B `x11` (`catch_f`)
// when `buf[128] == 0` (after 4 fast slots) and exact 8B `x12` (`catch_r`) when `buf[128] != 0` (after all 15 slots).
func xclShimP8Tcb360Store(st any, d int64, w int64, v int64) any {
	fl := xclRv(st, 85)
	m := xclRv(st, 87)
	if (!((d == 360) && (w == 8))) {
		return alCons(st, "partial or misaligned store to TCB trap IP [TCB+360]")
	} else if (fl == 3) {
		if (!(v == 155)) {
			return alCons(st, "outlined entry fast path (buf[128]==0) must store incoming x11 (catch_f) to TCB[360]")
		} else if (!((m & 5132) == 5132)) {
			return alCons(st, "outlined entry fast path must save all 4 fast TC slots before storing x11 (catch_f) to TCB[360]")
		} else {
			return alCons(xclSet(st, 87, (m | 1048576)), nil)
		}
	} else if (fl == 1) {
		if (!(v == 219)) {
			return alCons(st, "outlined entry reentrant path (buf[128]!=0) must store incoming x12 (catch_r) to TCB[360]")
		} else if (!((m & 32767) == 32767)) {
			return alCons(st, "outlined entry reentrant path must save all 15 TC slots before storing x12 (catch_r) to TCB[360]")
		} else {
			return alCons(xclSet(st, 87, (m | 1048576)), nil)
		}
	} else {
		return alCons(st, "outlined entry must write buf[128] (0 or !=0) before storing catch handler to TCB[360]")
	}
}

// Validate a `pk == 8` store to `TC_SAVE_BUF (35)`: allowed only in `'entry`, tracking exact `buf[128]` (`st[85]`)
// and clearing overwritten slot bits (so only matching `xcl-shim-p8-track` TCB->buf transfers re-set them).
func xclShimP8BufStore(st any, d int64, w int64, v int64, pubSc bool, sub any) any {
	m0 := xclRv(st, 87)
	fl := xclRv(st, 85)
	if (!(alEq(sub, alSym("entry")))) {
		return alCons(st, "TC save buffer store forbidden outside outlined entry helper")
	} else if ((d == 128) && (w == 8)) {
		if (v == xclPv(0)) {
			return alCons(xclSet(xclSet(st, 85, 3), 87, (xclBitClr(m0, 1048576) | 8454144)), nil)
		} else if ((v == 6) || (v == 14)) {
			m1 := (xclBitClr(m0, 9437184) | 65536)
			m2 := func() any { if ((m1 & 32767) == 32767) { return (m1 | 8388608) }; return m1 }()
			return alCons(xclSet(xclSet(st, 85, 1), 87, m2), nil)
		} else {
			return alCons(xclSet(xclSet(st, 85, 2), 87, xclBitClr(m0, 9502720)), "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag")
		}
	} else if ((d < 136) && (alWrap((d + w)) > 128)) {
		return alCons(st, "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag")
	} else if (!((d >= 0) && (alWrap((d + w)) <= 120))) {
		return alCons(st, "TC save buffer store outside valid range")
	} else if (!(((d == 0) && ((v == 19) || alTruthy(pubSc))) ||
		((d == 48) && (alTruthy(xclGlobalP(v)) || alTruthy(pubSc))) ||
		alTruthy(pubSc))) {
		return alCons(st, "invalid value stored to TC save buffer")
	} else {
		s0 := alShr(d, 3)
		s1 := alShr(alWrap((d + alWrap((w - 1)))), 3)
		smask := alWrap((alWrap(alShl(1, alWrap((s1 + 1)))) - alWrap(alShl(1, s0))))
		clr := func() any { if (fl == 1) { return (smask | 9437184) }; return smask }()
		return alCons(xclSet(st, 87, xclBitClr(m0, clr)), nil)
	}
}

// Map an exact TCB control-store offset to its `pk == 8` progress bit for helper subkind `sub`, or 0.
// local
func xclShimP8TcbBit(sub any, to_2 int64) int64 {
	if (to_2 == 70040) {
		return 131072
	} else if (to_2 == 208) {
		if alEq(sub, alSym("catch-r")) {
			return 0
		} else {
			return 2097152
		}
	} else if alEq(sub, alSym("entry")) {
		if (to_2 == 344) {
			return 262144
		} else if (to_2 == 352) {
			return 524288
		} else {
			return 0
		}
	} else {
		if (to_2 == 70016) {
			return 262144
		} else if (to_2 == 70024) {
			return 524288
		} else if (alEq(sub, alSym("catch-r")) && (to_2 == 70048)) {
			return 1048576
		} else {
			return 0
		}
	}
}

// Track exact `TC_SAVE_BUF` slot transfers and TCB control stores in `pk == 8` (`__xa_a64_tramp_{entry,exit,catch_*}`).
func xclShimP8Track(stPre any, stPost any, ins any, sub any) any {
	mem := alAt(ins, 4)
	dsts := alAt(ins, 2)
	zd := func() any { if (alAt(ins, 8) == nil) { return nil }; return alAt(ins, 8) }()
	srcs := alAt(ins, 3)
	ea := func() any { if (mem == nil) { return nil }; return xclEa(stPre, mem) }()
	entP := alEq(sub, alSym("entry"))
	rstP := (alEq(sub, alSym("exit")) || alEq(sub, alSym("catch-f")))
	if ((!(ea == nil)) &&
		(alAt(ea, 0) == 2) &&
		(alAt(mem, 4) == 1) &&
		(alAt(mem, 3) == 8) &&
		alEqual(dsts, []any{16})) {
		s := alAt(ea, 2)
		d := alAt(ea, 1)
		if (alTruthy(entP) && ((s == 11) || alTruthy(xclTcbHiP(s)))) {
			return xclSet(stPost, 88, xclA64TcbToSlot(xclEaTcbOff(ea)))
		} else if (alTruthy(rstP) && (s == 35) && (d >= 0) && (d < 120) && ((d & 7) == 0)) {
			return xclSet(stPost, 88, alShr(d, 3))
		} else {
			return xclSet(stPost, 88, -1)
		}
	} else if ((!(ea == nil)) && (alAt(ea, 0) == 2) && (alAt(mem, 4) == 2) && (alAt(mem, 3) == 8)) {
		s := alAt(ea, 2)
		d := alAt(ea, 1)
		tag := xclRv(stPre, 88)
		m0 := xclRv(stPost, 87)
		if (alTruthy(entP) &&
			(s == 35) &&
			(d >= 0) &&
			(d < 120) &&
			((d & 7) == 0) &&
			alEqual(srcs, []any{16}) &&
			(tag == alShr(d, 3))) {
			m1 := (m0 | alWrap(alShl(1, tag)))
			return xclSet(
				stPost,
				87,
				func() any { if ((m1 & 32767) == 32767) { return (m1 | 8388608) }; return m1 }(),
			)
		} else if ((s == 11) || alTruthy(xclTcbHiP(s))) {
			to_2 := xclEaTcbOff(ea)
			cb := xclShimP8TcbBit(sub, to_2)
			sb := func() any {
				if (alTruthy(rstP) &&
					alEqual(srcs, []any{16}) &&
					(tag >= 0) &&
					(tag < 15) &&
					(to_2 == xclA64TcSlotTcb(tag))) {
					return alWrap(alShl(1, tag))
				} else {
					return 0
				}
			}()
			m1 := (m0 | (cb | sb))
			m2 := func() any { if (alEq(sub, alSym("exit")) && (xclRv(stPre, 85) == 3) && ((m1 & 2102284) == 2102284)) { return (m1 | 4194304) }; return m1 }()
			if (m2 == m0) {
				return stPost
			} else {
				return xclSet(stPost, 87, m2)
			}
		} else {
			return stPost
		}
	} else if (alTruthy(xclIntInP(16, dsts)) || alTruthy(xclIntInP(16, zd))) {
		return xclSet(stPost, 88, -1)
	} else {
		return stPost
	}
}

// True when decoded instruction map `im[0..n)` contains an allowlisted call with tag `want-ck`.
func xclShimHasCallKindP(im any, i int64, n int64, wantCk any) bool {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		ins := alGet(im, i)
		return ((!(ins == nil)) && (alAt(ins, 1) == 18) && alEq(alAt(ins, 10), wantCk))
	}()) {
		return true
	} else {
		return xclShimHasCallKindP(im, alWrap((i + 1)), n, wantCk)
	}
}

// Resolve shim policy (vec pk 0 op-row) using optional precomputed `smap` (`xcl-shim-ops-map`), or nil.
func xclShimPolicyWith(arch string, name string, smap any) any {
	if (alEqual(arch, "aarch64") &&
		(alEqual(name, "__xa_a64_tramp_tc_save") || alEqual(name, "__xa_a64_tramp_tc_rest"))) {
		return []any{7, 0, nil}
	} else if (alEqual(arch, "aarch64") && alEqual(name, "__xa_a64_tramp_entry")) {
		return []any{8, 0, alSym("entry")}
	} else if (alEqual(arch, "aarch64") && alEqual(name, "__xa_a64_tramp_exit")) {
		return []any{8, 0, alSym("exit")}
	} else if (alEqual(arch, "aarch64") && alEqual(name, "__xa_a64_tramp_catch_f")) {
		return []any{8, 0, alSym("catch-f")}
	} else if (alEqual(arch, "aarch64") && alEqual(name, "__xa_a64_tramp_catch_r")) {
		return []any{8, 0, alSym("catch-r")}
	} else if ((alLen(name) > 11) && alEqual(alSub(name, 0, 11), "xa_lf_fast_")) {
		row := xclShimOpLookup(alSub(name, 11, alLen(name)), smap)
		if (row == nil) {
			return nil
		} else {
			return []any{5, 0, row}
		}
	} else if ((alLen(name) > 11) && alEqual(alSub(name, 0, 11), "xa_lf_slow_")) {
		row := xclShimOpLookup(alSub(name, 11, alLen(name)), smap)
		if (row == nil) {
			return nil
		} else {
			return []any{6, 0, row}
		}
	} else {
		row := xclShimOpLookup(name, smap)
		if (row == nil) {
			return nil
		} else {
			return []any{4, 0, row}
		}
	}
}

// Resolve shim policy (vec pk 0 op-row) for a C-ABI shim or AArch64 TC/outlined trampoline helper, or nil.
func xclShimPolicy(arch string, name string) any {
	return xclShimPolicyWith(arch, name, nil)
}

// List of all C-ABI shim symbol names (plus AArch64 TC and outlined trampoline helpers) for default `--ct-leaf` discovery.
func xclShimKnownNames(arch string) any {
	return xclShimKnownLoop(
		xclShimOps(),
		func() any {
			if alEqual(arch, "aarch64") {
				return []any{
					"__xa_a64_tramp_entry",
					"__xa_a64_tramp_exit",
					"__xa_a64_tramp_catch_f",
					"__xa_a64_tramp_catch_r",
					"__xa_a64_tramp_tc_save",
					"__xa_a64_tramp_tc_rest",
				}
			} else {
				return nil
			}
		}(),
	)
}

// Accumulate `(base xa_lf_fast_<base> xa_lf_slow_<base>)` for every row of `xcl-shim-ops`.
// local
func xclShimKnownLoop(rows any, acc any) any {
	if (rows == nil) {
		return acc
	} else {
		b := caar(rows)
		return xclShimKnownLoop(
			alTail(rows),
			alCons(b, alCons(alCat("xa_lf_fast_", b), alCons(alCat("xa_lf_slow_", b), acc))),
		)
	}
}

// True when `v` is a `GLOBAL` pointer (plain `27` or catch-tagged `27 + 64*(ci+1)`).
func xclGlobalP(v int64) bool {
	return ((v & 63) == 27)
}

// Extract catch-handler instruction index from a catch-tagged `GLOBAL(ci)`, or -1 if untagged.
func xclGlobalCi(v int64) int64 {
	if (alTruthy(xclGlobalP(v)) && (v > 27)) {
		return alWrap((alShr(v, 6) - 1))
	} else {
		return -1
	}
}

// Tag `GLOBAL` with catch-handler instruction index `ci` (`ci >= 0`).
func xclGlobalWithCi(ci int64) int64 {
	return alWrap((27 + alWrap((64 * alWrap((ci + 1))))))
}

// Build a section-scoped reverse map `(addr -> sym-name | 'dup)` over executable symbols in section `want-shndx`
// (or all executable sections when `want-shndx < 0` on linked ELFs). Collisions record `'dup` fail-closed.
func xclAddrSymMapSec(syms any, wantShndx int64) any {
	return alMapFold(func(acc any, nm any, e any) any {
		if (vecp(e) && ((wantShndx < 0) || ((alLen(e) > 3) && (alAt(e, 3) == wantShndx)))) {
			a := alAt(e, 1)
			prev := alGet(acc, a)
			nv := func() any {
				if (prev == nil) {
					return nm
				} else if alEqual(prev, nm) {
					return nm
				} else {
					return alSym("dup")
				}
			}()
			return alPut(acc, a, nv)
		} else {
			return acc
		}
	}, map[any]any{}, syms)
}

// Backwards-compatible wrapper over `xcl-addr-sym-map-sec` without section filtering.
func xclAddrSymMap(syms any) any {
	return xclAddrSymMapSec(syms, -1)
}

// Find section index matching `name` in ELF section header string table with strict bounds checking, or -1.
// local
func xclFindSecNamed(s string, shoff int64, shnum int64, shstrOff int64, i int64, name string) int64 {
	if (i >= shnum) {
		return -1
	} else {
		noff := bytesU32At(s, alWrap((shoff + alWrap((i * 64)))))
		p := alWrap((shstrOff + noff))
		if ((noff >= 0) && (p < alLen(s)) && alEqual(xclCstr(s, p), name)) {
			return i
		} else {
			return xclFindSecNamed(s, shoff, shnum, shstrOff, alWrap((i + 1)), name)
		}
	}
}

// Collect ALL `SHT_RELA` (and fail-closed `SHT_REL`) sections by their `sh_info` target section index, resolving
// each `SHT_RELA` section via its own validated `sh_link` `SHT_SYMTAB` and validating all `sh_entsize == 24` fields.
// Returns `(vec etype sec-map)` where `sec-map[shndx]` is the relocation list, `'bad`, or `'rel-bad`.
func xclElfTextRelas(s string, shoff int64, shnum int64, etype int64) any {
	symIdx := xclFindSymtab(s, shoff, 0, shnum)
	if (symIdx < 0) {
		return []any{etype, map[any]any{}}
	} else {
		ssh := xclShdr(s, shoff, symIdx)
		soff := alAt(ssh, 3)
		ssz := alAt(ssh, 4)
		sent := alAt(ssh, 7)
		if ((soff < 0) ||
			(ssz < 0) ||
			(!(sent == 24)) ||
			(!(alMod(ssz, 24) == 0)) ||
			(alWrap((soff + ssz)) > alLen(s))) {
			return []any{etype, alSym("bad")}
		} else {
			return []any{etype, xclElfSecRelasLoop(s, shoff, shnum, symIdx, 0, map[any]any{})}
		}
	}
}

// Walk all section headers 0..shnum-1, indexing every `SHT_RELA (4)` / `SHT_REL (9)` section by `sh_info` and
// validating each `SHT_RELA`'s own `sh_link` symbol table and `sh_entsize == 24`.
// local
func xclElfSecRelasLoop(s string, shoff int64, shnum int64, symIdx int64, i int64, acc any) any {
	if (i >= shnum) {
		return acc
	} else {
		sh := xclShdr(s, shoff, i)
		sty := alAt(sh, 0)
		roff := alAt(sh, 3)
		rsz := alAt(sh, 4)
		lk := alAt(sh, 5)
		info := alAt(sh, 6)
		rent := alAt(sh, 7)
		if (sty == 9) {
			return xclElfSecRelasLoop(s, shoff, shnum, symIdx, alWrap((i + 1)), alPut(acc, info, alSym("rel-bad")))
		} else if (sty == 4) {
			prev := alGet(acc, info)
			lkOk := ((lk >= 0) && (lk < shnum) && (lk == symIdx))
			lsh := func() any { if alTruthy(lkOk) { return xclShdr(s, shoff, lk) }; return nil }()
			lOk := alAnd(
				lkOk,
				func() any {
					return ((alAt(lsh, 0) == 2) &&
						(alAt(lsh, 7) == 24) &&
						(alAt(lsh, 3) >= 0) &&
						(alAt(lsh, 4) >= 0) &&
						(alMod(alAt(lsh, 4), 24) == 0) &&
						(alWrap((alAt(lsh, 3) + alAt(lsh, 4))) <= alLen(s)))
				},
			)
			rOk := ((rent == 24) &&
				(roff >= 0) &&
				(rsz >= 0) &&
				(alMod(rsz, 24) == 0) &&
				(alWrap((roff + rsz)) <= alLen(s)))
			if (alEq(prev, alSym("bad")) ||
				alEq(prev, alSym("rel-bad")) ||
				(!alTruthy(lOk)) ||
				(!alTruthy(rOk))) {
				return xclElfSecRelasLoop(s, shoff, shnum, symIdx, alWrap((i + 1)), alPut(acc, info, alSym("bad")))
			} else {
				rs := xclElfRelaLoop(
					s,
					roff,
					alWrap(alDiv(rsz, 24)),
					alAt(lsh, 3),
					alWrap(alDiv(alAt(lsh, 4), 24)),
					0,
					nil,
				)
				return xclElfSecRelasLoop(
					s,
					shoff,
					shnum,
					symIdx,
					alWrap((i + 1)),
					alPut(acc, info, func() any { if (prev == nil) { return rs }; return xavAppendFast(prev, rs) }()),
				)
			}
		} else {
			return xclElfSecRelasLoop(s, shoff, shnum, symIdx, alWrap((i + 1)), acc)
		}
	}
}

// Scan every `.rela.text` entry safely using `bytes-u32-at` (`r_type`, `r_sym`) and signed `bytes-i64-at` (`r_addend`).
// local
func xclElfRelaLoop(s string, roff int64, rn int64, soff int64, sn int64, i int64, acc any) any {
	if (i >= rn) {
		return reverse(acc)
	} else {
		e := alWrap((roff + alWrap((i * 24))))
		off := bytesU64At(s, e)
		rt := bytesU32At(s, alWrap((e + 8)))
		si := bytesU32At(s, alWrap((e + 12)))
		addend := bytesI64At(s, alWrap((e + 16)))
		if (!(alTruthy(fixnump(off)) && alTruthy(fixnump(addend)) && (off >= 0) && (si >= 0) && (si < sn))) {
			return xclElfRelaLoop(s, roff, rn, soff, sn, alWrap((i + 1)), alCons([]any{-1, rt, -1, -1, 0, 0}, acc))
		} else {
			se := alWrap((soff + alWrap((si * 24))))
			stType := (alAt(s, alWrap((se + 4))) & 15)
			stShndx := bytesU16At(s, alWrap((se + 6)))
			stVal := bytesU64At(s, alWrap((se + 8)))
			if (!alTruthy(fixnump(stVal))) {
				return xclElfRelaLoop(
					s,
					roff,
					rn,
					soff,
					sn,
					alWrap((i + 1)),
					alCons([]any{off, rt, -1, -1, 0, 0}, acc),
				)
			} else {
				return xclElfRelaLoop(
					s,
					roff,
					rn,
					soff,
					sn,
					alWrap((i + 1)),
					alCons([]any{off, rt, stType, stShndx, stVal, addend}, acc),
				)
			}
		}
	}
}

// Binary search `im[lo..hi]` (strictly sorted by byte offset `ins[11]`) for instruction containing `rel-off`, or -1.
// local
func xclFindInsBsearch(im any, lo int64, hi int64, relOff int64) int64 {
	if (lo > hi) {
		return -1
	} else {
		mid := alShr(alWrap((lo + hi)), 1)
		ins := alGet(im, mid)
		ioff := alAt(ins, 11)
		ilen := alAt(ins, 0)
		if (relOff < ioff) {
			return xclFindInsBsearch(im, lo, alWrap((mid - 1)), relOff)
		} else if (relOff >= alWrap((ioff + ilen))) {
			return xclFindInsBsearch(im, alWrap((mid + 1)), hi, relOff)
		} else {
			return mid
		}
	}
}

// Find the instruction index containing byte offset `rel-off` (`0 <= rel-off < size`) in O(1) exact / O(log N) interior, or -1.
// local
func xclFindInsAtOff(im any, om any, n int64, relOff int64) int64 {
	exact := alGet(om, relOff)
	if alTruthy(fixnump(exact)) {
		return exact
	} else {
		return xclFindInsBsearch(im, 0, alWrap((n - 1)), relOff)
	}
}

// Validate EVERY `SHT_RELA` relocation targeting `sym-shndx` overlapping `[addr, addr + size)` in an `ET_REL` object
// (fail closed on any branch/call relocation, `SHT_REL`, symbol-targeted relocation, or unexpected type) and extract
// intra-function catch leaders for slow shims (`pk == 6`). Returns `(vec catch-map catch-leaders errs)`.
func xclShimCheckRelas(relInfo any, symShndx int64, im any, om any, n int64, addr int64, size int64, arch string, pk int64, asym any) any {
	if ((relInfo == nil) || (!vecp(relInfo))) {
		return []any{map[any]any{}, nil, nil}
	} else {
		etype := alAt(relInfo, 0)
		secMap := alAt(relInfo, 1)
		if (!(etype == 1)) {
			return []any{map[any]any{}, nil, nil}
		} else if alEq(secMap, alSym("bad")) {
			return []any{map[any]any{}, nil, []any{": corrupt relocation/symtab section in ET_REL object"}}
		} else if (symShndx < 0) {
			return []any{map[any]any{}, nil, nil}
		} else {
			relas := alGet(secMap, symShndx)
			if alEq(relas, alSym("bad")) {
				return []any{map[any]any{}, nil, []any{": corrupt SHT_RELA section in ET_REL object"}}
			} else if alEq(relas, alSym("rel-bad")) {
				return []any{
					map[any]any{},
					nil,
					[]any{": unsupported SHT_REL section targeting shim section (fail closed)"},
				}
			} else {
				return xclShimRelaLoop(
					relas,
					symShndx,
					im,
					om,
					n,
					addr,
					alWrap((addr + size)),
					arch,
					pk,
					asym,
					map[any]any{},
					map[any]any{},
					nil,
					nil,
				)
			}
		}
	}
}

// Conservative byte width patched by ELF64 relocation type `rt` on `arch` (used for boundary-overlap detection).
// local
func xclRelaPatchWidth(arch string, rt int64) int64 {
	if (rt == 0) {
		return 0
	} else if alEqual(arch, "aarch64") {
		if ((rt == 258) || (rt == 262) || ((rt >= 273) && (rt <= 313))) {
			return 4
		} else {
			return 8
		}
	} else if ((rt == 14) || (rt == 15)) {
		return 1
	} else if ((rt == 12) || (rt == 13)) {
		return 2
	} else if ((rt == 2) ||
		(rt == 3) ||
		(rt == 4) ||
		(rt == 9) ||
		(rt == 10) ||
		(rt == 11) ||
		(rt == 41) ||
		(rt == 42)) {
		return 4
	} else {
		return 8
	}
}

// True when relocation `(rt, st-ty, st-sh)` at symbol-relative offset `rel-off` patches the exact allowed operand field
// of decoded instruction `ins` (`ioff..ioff+ilen`) without straddling instructions or touching opcodes.
// local
func xclShimRelaFieldOkP(a64 bool, rt int64, stTy int64, stSh int64, textIdx int64, relOff int64, pwid int64, ins any) bool {
	if ((ins == nil) || (!(stTy == 3))) {
		return nil
	} else {
		op := alAt(ins, 1)
		mem := alAt(ins, 4)
		txt := alAt(ins, 6)
		ioff := alAt(ins, 11)
		ilen := alAt(ins, 0)
		return ((relOff >= ioff) &&
			(alWrap((relOff + pwid)) <= alWrap((ioff + ilen))) &&
			alTruthy(func() any {
				if alTruthy(a64) {
					return ((relOff == ioff) &&
						(ilen == 4) &&
						(((rt == 275) && (op == 12) && alEqual(txt, "adrp")) ||
							((rt == 277) && (op == 11) && alEqual(txt, "add"))))
				} else {
					return ((rt == 2) &&
						(pwid == 4) &&
						(relOff == alWrap((alWrap((ioff + ilen)) - 4))) &&
						(!(mem == nil)) &&
						(alAt(mem, 0) == -2) &&
						((op == 12) || (op == 1) || ((op == 0) && alEqual(txt, "mov"))) &&
						((!(stSh == textIdx)) || (op == 12)))
				}
			}()))
	}
}

// Fold `SHT_RELA` records whose patch span `[roff, roff+pwid)` overlaps `[addr, end)`, validating each relocation.
// local
func xclShimRelaLoop(relas any, textIdx int64, im any, om any, n int64, addr int64, end int64, arch string, pk int64, asym any, cm any, lset any, leaders any, errs any) any {
	if (relas == nil) {
		return []any{cm, leaders, reverse(errs)}
	} else {
		r := alHead(relas)
		roff := alAt(r, 0)
		rt := alAt(r, 1)
		stTy := alAt(r, 2)
		stSh := alAt(r, 3)
		stVal := alAt(r, 4)
		addend := alAt(r, 5)
		pwid := xclRelaPatchWidth(arch, rt)
		rend := func() any { if (roff < 0) { return -1 }; return alWrap((roff + pwid)) }()
		if (roff < 0) {
			return xclShimRelaLoop(
				alTail(relas),
				textIdx,
				im,
				om,
				n,
				addr,
				end,
				arch,
				pk,
				asym,
				cm,
				lset,
				leaders,
				alCons(": malformed SHT_RELA entry (out-of-range offset/sym/addend)", errs),
			)
		} else if ((pwid <= 0) || (roff >= end) || (rend <= addr)) {
			return xclShimRelaLoop(
				alTail(relas),
				textIdx,
				im,
				om,
				n,
				addr,
				end,
				arch,
				pk,
				asym,
				cm,
				lset,
				leaders,
				errs,
			)
		} else if ((roff < addr) || (rend > end)) {
			return xclShimRelaLoop(
				alTail(relas),
				textIdx,
				im,
				om,
				n,
				addr,
				end,
				arch,
				pk,
				asym,
				cm,
				lset,
				leaders,
				alCons(alCat(": SHT_RELA patch span [0x", xclHex(roff), "..0x", xclHex(rend), ") partially overlaps audited symbol boundary"), errs),
			)
		} else {
			relOff := alWrap((roff - addr))
			ii := xclFindInsAtOff(im, om, n, relOff)
			ins := func() any { if (ii >= 0) { return alGet(im, ii) }; return nil }()
			op := func() any { if (ins == nil) { return -1 }; return alAt(ins, 1) }()
			a64 := alEqual(arch, "aarch64")
			kindOk := xclShimRelaFieldOkP(a64, rt, stTy, stSh, textIdx, relOff, pwid, ins)
			if (!alTruthy(kindOk)) {
				return xclShimRelaLoop(
					alTail(relas),
					textIdx,
					im,
					om,
					n,
					addr,
					end,
					arch,
					pk,
					asym,
					cm,
					lset,
					leaders,
					alCons(alCat("+0x", xclHex(relOff), ": forbidden or unmodeled SHT_RELA relocation (type ", alStr(rt), ", sym-type ", alStr(stTy), ") on op ", alStr(op)), errs),
				)
			} else if (stSh == textIdx) {
				tgt := func() any { if alTruthy(a64) { return alWrap((stVal + addend)) }; return alWrap((alWrap((stVal + addend)) + 4)) }()
				tnm := func() any { if (asym == nil) { return nil }; return alGet(asym, tgt) }()
				inFn := ((tgt > addr) && (tgt < end))
				ti := func() any { if alTruthy(inFn) { return alGet(om, alWrap((tgt - addr))) }; return nil }()
				if (!((pk == 6) || (pk == 8))) {
					return xclShimRelaLoop(
						alTail(relas),
						textIdx,
						im,
						om,
						n,
						addr,
						end,
						arch,
						pk,
						asym,
						cm,
						lset,
						leaders,
						alCons(alCat("+0x", xclHex(relOff), ": .text relocation forbidden outside slow shim"), errs),
					)
				} else if (alTruthy(inFn) && (!(ti == nil))) {
					seenP := alHas(lset, ti)
					return xclShimRelaLoop(
						alTail(relas),
						textIdx,
						im,
						om,
						n,
						addr,
						end,
						arch,
						pk,
						asym,
						alPut(cm, ii, ti),
						func() any { if alTruthy(seenP) { return lset }; return alPut(lset, ti, true) }(),
						func() any { if alTruthy(seenP) { return leaders }; return alCons(ti, leaders) }(),
						errs,
					)
				} else if alEqual(tnm, "rt_bad_ret") {
					return xclShimRelaLoop(
						alTail(relas),
						textIdx,
						im,
						om,
						n,
						addr,
						end,
						arch,
						pk,
						asym,
						cm,
						lset,
						leaders,
						errs,
					)
				} else {
					return xclShimRelaLoop(
						alTail(relas),
						textIdx,
						im,
						om,
						n,
						addr,
						end,
						arch,
						pk,
						asym,
						cm,
						lset,
						leaders,
						alCons(alCat("+0x", xclHex(relOff), ": unallowlisted .text relocation target 0x", xclHex(tgt)), errs),
					)
				}
			} else {
				return xclShimRelaLoop(
					alTail(relas),
					textIdx,
					im,
					om,
					n,
					addr,
					end,
					arch,
					pk,
					asym,
					cm,
					lset,
					leaders,
					errs,
				)
			}
		}
	}
}

// Arity (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}) of a fast or slow C-ABI crypto shim policy `pol`, or 0.
func xclShimNargs(pol any) int64 {
	pk := alAt(pol, 0)
	if (((pk == 5) || (pk == 6)) && (alLen(pol) > 2) && (!(alAt(pol, 2) == nil))) {
		return nth(3, alAt(pol, 2))
	} else {
		return 0
	}
}

// True when an incoming stack-arg read over `[lo, end)` is inside the exact caller stack-arg window for `pol`.
func xclShimStackArgOkP(arch string, pol any, lo int64, end int64) bool {
	na := xclShimNargs(pol)
	if alEqual(arch, "aarch64") {
		return ((na > 8) &&
			(lo >= 0) &&
			(end <= alWrap((8 * alWrap((na - 8))))) &&
			((lo & 7) == 0) &&
			((alWrap((end - lo)) == 8) || (alWrap((end - lo)) == 16)))
	} else {
		return ((na > 6) &&
			(lo >= 8) &&
			(end <= alWrap((8 + alWrap((8 * alWrap((na - 6))))))) &&
			((lo & 7) == 0) &&
			(alWrap((end - lo)) == 8))
	}
}

// Check whether an external branch (`op` in 3..5) to symbol `tnm` is exact-allowlisted for `pol`.
// Returns -2 (allowed external transfer checking balanced sp + zero secrets), -3 (noreturn trap), or -1 (reject).
func xclShimExtBranchKind(pol any, op int64, tnm any) int64 {
	pk := alAt(pol, 0)
	row := func() any { if (alLen(pol) > 2) { return alAt(pol, 2) }; return nil }()
	if ((tnm == nil) || (!stringp(tnm)) || (pk < 4)) {
		return -1
	} else if ((pk == 4) &&
		((op == 3) || (op == 4)) &&
		(!(row == nil)) &&
		alEqual(tnm, alCat("xa_lf_slow_", nth(0, row)))) {
		return -2
	} else if ((pk == 5) && (op == 5) && (!(row == nil)) && (nth(3, row) <= 6) && alEqual(tnm, nth(1, row))) {
		return -2
	} else if (((pk == 6) || (pk == 8)) && alEqual(tnm, "rt_err_catch_depth")) {
		return -3
	} else {
		return -1
	}
}

// Check whether a direct `call`/`bl` to symbol `tnm` is exact-allowlisted for `pol`, returning its summary tag or nil.
// Distinguishes AEAD `*_open` exports (`'export-open`), integer unboxing (`'ffi-unbox`), and AArch64 outlined helpers.
func xclShimCallKind(arch string, pol any, tnm any) any {
	pk := alAt(pol, 0)
	row := func() any { if (alLen(pol) > 2) { return alAt(pol, 2) }; return nil }()
	if ((tnm == nil) || (!stringp(tnm))) {
		return nil
	} else if ((pk == 5) && (!(row == nil)) && (nth(3, row) > 6) && alEqual(tnm, nth(1, row))) {
		return alSym("rt-zc")
	} else if ((pk == 8) && alEqual(arch, "aarch64")) {
		sub := func() any { if (alLen(pol) > 2) { return alAt(pol, 2) }; return nil }()
		if alEq(sub, alSym("entry")) {
			return nil
		} else if (alEqual(tnm, "__xa_a64_tramp_tc_rest") &&
			(alEq(sub, alSym("exit")) || alEq(sub, alSym("catch-r")))) {
			return alSym("tc-rest")
		} else if ((alEqual(tnm, "rt_ffi_set_last_err_val") || alEqual(tnm, "rt_ffi_set_last_err_val_h")) &&
			(alEq(sub, alSym("catch-f")) || alEq(sub, alSym("catch-r")))) {
			return alSym("cleanup-err")
		} else if (alEqual(tnm, "rt_arena_unwind_to_depth") &&
			(alEq(sub, alSym("catch-f")) || alEq(sub, alSym("catch-r")))) {
			return alSym("cleanup-arena")
		} else if alEqual(tnm, "rt_ffi_cleanup_unwind") {
			return alSym("cleanup-unw")
		} else if (alEqual(tnm, "rt_lib_exit_maybe_trim") && alEq(sub, alSym("exit"))) {
			return alSym("cleanup-trim")
		} else {
			return nil
		}
	} else if (!(pk == 6)) {
		return nil
	} else if (alEqual(tnm, "rt_lib_enter") || alEqual(tnm, "rt_lib_attach_tc")) {
		return alSym("tc-init")
	} else if (alEqual(arch, "aarch64") && alEqual(tnm, "__xa_a64_tramp_tc_save")) {
		return alSym("tc-save")
	} else if (alEqual(arch, "aarch64") && alEqual(tnm, "__xa_a64_tramp_tc_rest")) {
		return alSym("tc-rest")
	} else if (alEqual(arch, "aarch64") && alEqual(tnm, "__xa_a64_tramp_entry")) {
		return alSym("tramp-entry")
	} else if (alEqual(arch, "aarch64") && alEqual(tnm, "__xa_a64_tramp_exit")) {
		return alSym("tramp-exit")
	} else if (alEqual(arch, "aarch64") && alEqual(tnm, "__xa_a64_tramp_catch_f")) {
		return alSym("tramp-catch-f")
	} else if (alEqual(arch, "aarch64") && alEqual(tnm, "__xa_a64_tramp_catch_r")) {
		return alSym("tramp-catch-r")
	} else if (alEqual(tnm, "rt_ffi_u64_to_val") || alEqual(tnm, "rt_ffi_i64_to_val")) {
		return alSym("ffi-box")
	} else if alEqual(tnm, "rt_ffi_val_to_i64") {
		return alSym("ffi-unbox")
	} else if ((!(row == nil)) && alEqual(tnm, nth(2, row))) {
		if (alTruthy(xavStrEndsWithP(tnm, "-open")) || alTruthy(xavStrEndsWithP(tnm, "-open-noclobb"))) {
			return alSym("export-open")
		} else {
			return alSym("export")
		}
	} else if (alEqual(tnm, "rt_ffi_set_last_err_val") || alEqual(tnm, "rt_ffi_set_last_err_val_h")) {
		return alSym("cleanup-err")
	} else if alEqual(tnm, "rt_arena_unwind_to_depth") {
		return alSym("cleanup-arena")
	} else if alEqual(tnm, "rt_ffi_cleanup_unwind") {
		return alSym("cleanup-unw")
	} else {
		return nil
	}
}

// Fast integer membership in short register-key list `xs` (zero generic `equal` dispatch).
func xclIntInP(x int64, xs any) bool {
	if (xs == nil) {
		return nil
	} else if (alHead(xs) == x) {
		return true
	} else {
		return xclIntInP(x, alTail(xs))
	}
}

// True when any element of `xs` equals `a` or `b`.
// local
func xclIntIn2P(a int64, b int64, xs any) bool {
	if (xs == nil) {
		return nil
	} else if ((alHead(xs) == a) || (alHead(xs) == b)) {
		return true
	} else {
		return xclIntIn2P(a, b, alTail(xs))
	}
}

// Check TC-free register discipline on `pk in {4, 5}`: forbid ALL reads, writes, or memory references of
// `r15` (x86-64) or `x28`/`x18` (AArch64) with zero temporary list allocation.
func xclShimTcRegErr(arch string, pk int64, ins any) any {
	if (!((pk == 4) || (pk == 5))) {
		return nil
	} else {
		mem := alAt(ins, 4)
		ds := alAt(ins, 2)
		ss := alAt(ins, 3)
		if alEqual(arch, "aarch64") {
			if (alTruthy(xclIntIn2P(28, 18, ds)) ||
				alTruthy(xclIntIn2P(28, 18, ss)) ||
				((!(mem == nil)) &&
					((alAt(mem, 0) == 28) || (alAt(mem, 0) == 18) || (alAt(mem, 1) == 28) || (alAt(mem, 1) == 18)))) {
				return "TC-free shim must not read or write x28/x18"
			} else {
				return nil
			}
		} else if (alTruthy(xclIntInP(15, ds)) ||
			alTruthy(xclIntInP(15, ss)) ||
			((!(mem == nil)) && ((alAt(mem, 0) == 15) || (alAt(mem, 1) == 15)))) {
			return "TC-free shim must not read or write r15"
		} else {
			return nil
		}
	}
}

// Check register-preservation write-set contract on `pk == 7` (`x16/x17/flags`) and `pk == 8` `'entry`
// (`x9..x12/x16/x17/flags`, matching caller `'tramp-entry` clobber summary) with zero list allocation.
func xclShimTcHelperErr(pol any, ins any) any {
	pk := alAt(pol, 0)
	sub := func() any { if (alLen(pol) > 2) { return alAt(pol, 2) }; return nil }()
	ds := alAt(ins, 2)
	zd := func() any { if (alAt(ins, 8) == nil) { return nil }; return alAt(ins, 8) }()
	if (pk == 7) {
		if (alTruthy(xclShimDstsP7Ok(ds)) && alTruthy(xclShimDstsP7Ok(zd))) {
			return nil
		} else {
			return "TC save/restore helper must only write x16/x17/flags"
		}
	} else if ((pk == 8) && alEq(sub, alSym("entry"))) {
		if (alTruthy(xclShimDstsP8eOk(ds)) && alTruthy(xclShimDstsP8eOk(zd))) {
			return nil
		} else {
			return "outlined tramp entry helper must only write x9..x12/x16/x17/flags"
		}
	} else {
		return nil
	}
}

// True when every destination key in `ds` is in `{16, 17, 80}`.
// local
func xclShimDstsP7Ok(ds any) bool {
	if (ds == nil) {
		return true
	} else if alTruthy(func() any {
		k := alHead(ds)
		return ((k == 16) || (k == 17) || (k == 80))
	}()) {
		return xclShimDstsP7Ok(alTail(ds))
	} else {
		return nil
	}
}

// True when every destination key in `ds` is in `{9, 10, 11, 12, 16, 17, 80}`.
// local
func xclShimDstsP8eOk(ds any) bool {
	if (ds == nil) {
		return true
	} else if alTruthy(func() any {
		k := alHead(ds)
		return (((k >= 9) && (k <= 12)) || (k == 16) || (k == 17) || (k == 80))
	}()) {
		return xclShimDstsP8eOk(alTail(ds))
	} else {
		return nil
	}
}

// Check whether falling off the end of symbol `sym` at `addr + size` is allowed (only `alien_<op>` -> `xa_lf_fast_<op>`).
func xclShimFallthroughOkP(cx any) bool {
	pol := alGet(cx, "pol")
	pk := alAt(pol, 0)
	row := func() any { if (alLen(pol) > 2) { return alAt(pol, 2) }; return nil }()
	asym := alGet(cx, "asym")
	return ((pk == 4) &&
		(!(row == nil)) &&
		((asym == nil) ||
			alEqual(alGet(asym, alWrap((alGet(cx, "addr") + alGet(cx, "size")))), alCat("xa_lf_fast_", nth(0, row)))))
}

// Apply a caller-saved register clobber set (setting each key to `15` = UNDEF/clobbered) after an allowlisted call.
// local
func xclShimClobber(st any, ks any) any {
	if (ks == nil) {
		return st
	} else {
		return xclShimClobber(xclSet(st, alHead(ks), 15), alTail(ks))
	}
}

// Check that none of `ks` hold a secret (`2`), clobbered (`15`), or (unless allowed) verdict (`22`/`30`) before a call.
// local
func xclShimArgBadP(st any, ks any, allowVd bool) bool {
	if (ks == nil) {
		return nil
	} else if alTruthy(func() any {
		v := xclRv(st, alHead(ks))
		return alOr(
			(v == 2),
			func() any {
				return alOr(
					(v == 15),
					func() any {
						return alAnd((!alTruthy(allowVd)), func() any { return xclVerdictP(v) })
					},
				)
			},
		)
	}()) {
		return true
	} else {
		return xclShimArgBadP(st, alTail(ks), allowVd)
	}
}

// All caller-saved GPRs + vector registers + flags for SysV x86-64 or AAPCS64.
// local
func xclShimCallClob(a64 bool) any {
	if alTruthy(a64) {
		return xavAppendFast(
			[]any{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 30, 80},
			xavAppendFast(xclRange(32, 40, nil), xclRange(48, 64, nil)),
		)
	} else {
		return xavAppendFast([]any{0, 1, 2, 6, 7, 8, 9, 10, 11, 80}, xclRange(16, 80, nil))
	}
}

// Invalidate all frame cells (`c >= 0`) strictly below `sp-off` across a call (no red zone survives a call;
// when `sp-ok` is false, drop all frame cells `c >= 0`). Preserves negative metadata cells `-1..-3` unless `-3` is below SP.
// local
func xclShimKillBelowSp(st any, spOk bool, spOff int64) any {
	cm := alAt(st, 1)
	cm1 := func() any {
		if (alLen(cm) == 0) {
			return cm
		} else {
			return alMapFold(func(acc any, c int64, v int64) any {
				if ((c >= 0) && ((!alTruthy(spOk)) || (xclCoff(c) < spOff))) {
					return alDel(acc, c)
				} else if ((c == -3) && ((!alTruthy(spOk)) || ((xclK(v) == 5) && (xclSplo(v) < spOff)))) {
					return alDel(acc, -3)
				} else {
					return acc
				}
			}, cm, cm)
		}
	}()
	return []any{alAt(st, 0), cm1}
}

// Exact argument register keys read by a C-ABI export (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}).
// local
func xclShimExportArgRegs(a64 bool, pol any) any {
	na := xclShimNargs(pol)
	if (na == 1) {
		if alTruthy(a64) {
			return []any{0}
		} else {
			return []any{7}
		}
	} else if (na == 3) {
		if alTruthy(a64) {
			return []any{0, 1, 2}
		} else {
			return []any{7, 6, 2}
		}
	} else if (na == 4) {
		if alTruthy(a64) {
			return []any{0, 1, 2, 3}
		} else {
			return []any{7, 6, 2, 1}
		}
	} else if (na == 5) {
		if alTruthy(a64) {
			return []any{0, 1, 2, 3, 4}
		} else {
			return []any{7, 6, 2, 1, 8}
		}
	} else if (na == 6) {
		if alTruthy(a64) {
			return []any{0, 1, 2, 3, 4, 5}
		} else {
			return []any{7, 6, 2, 1, 8, 9}
		}
	} else if (na == 7) {
		if alTruthy(a64) {
			return []any{0, 1, 2, 3, 4, 5, 6}
		} else {
			return []any{7, 6, 2, 1, 8, 9}
		}
	} else {
		if alTruthy(a64) {
			return []any{0, 1, 2, 3, 4, 5, 6, 7}
		} else {
			return []any{7, 6, 2, 1, 8, 9}
		}
	}
}

// Mark ONLY the 5 fast-path slots `{16, 24, 80, 96, 128}` of `TC_SAVE_BUF` `[lo, lo+136)` public `1` and record
// the entry-called save-buffer base token in cell `-3` (leaving the 96 unwritten bytes absent/secret fail-closed).
// local
func xclShimTrampEntrySt(st any, lo int64, fpv int64, sp int64, ciF int64, ciR int64) any {
	st0 := xavListFold(
		func(acc any, off int64) any {
			a := alWrap((lo + off))
			return xclCstore(acc, xclCkey(a), xclCkey(alWrap((a + 7))), a, alWrap((a + 8)), 1, true)
		},
		st,
		[]any{16, 24, 80, 96, 128},
	)
	st1 := xclCput(xclCput(xclCput(st0, -1, fpv), -2, sp), -3, xclSpv(lo, lo))
	return xclSet(xclSet(st1, 86, ciF), 88, ciR)
}

// True when `[lo, lo+120)` and `[lo+128, lo+136)` (excluding caller's `ret_off` at `[lo+120, lo+128)`) match the
// active `'tramp-entry` token in cell `-3`, have all 5 fast-path slots public, and hold no secret/clobbered/verdict cells.
// local
func xclShimTrampExitOk(st any, lo int64) bool {
	return ((alMapGetOr(alAt(st, 1), -3, -1) == xclSpv(lo, lo)) &&
		alTruthy(xavListAllP(
			func(off int64) bool {
				cj := xclCjoinRange(st, xclCkey(alWrap((lo + off))), xclCkey(alWrap((lo + alWrap((off + 7))))), 1)
				return ((!(cj == 2)) && (!(cj == 15)) && (!alTruthy(xclVerdictP(cj))))
			},
			[]any{16, 24, 80, 96, 128},
		)) &&
		alTruthy(alMapFold(func(ok bool, c int64, v int64) bool {
			return (alTruthy(ok) &&
				alTruthy(func() any {
					if (((c >= xclCkey(lo)) && (c <= xclCkey(alWrap((lo + 119))))) ||
						((c >= xclCkey(alWrap((lo + 128)))) && (c <= xclCkey(alWrap((lo + 135)))))) {
						return ((!(v == 2)) && (!(v == 15)) && (!alTruthy(xclVerdictP(v))))
					} else {
						return true
					}
				}()))
		}, true, alAt(st, 1))))
}

// Execute an allowlisted direct `call`/`bl` (`op == 18`) inside a fast or slow shim: returns `(cons st1 errs)`.
// Invalidates caller stack cells below call-site SP, sets clobbered caller-saved regs to `15` (UNDEF), preserves
// secret verdict taint (`30`->`22`) across `'export-open`/`'ffi-unbox`, enforces exact args & `st[87]` progress.
func xclShimStepCall(st any, ins any, cx any) any {
	arch := alGet(cx, "arch")
	a64 := alEqual(arch, "aarch64")
	pol := alGet(cx, "pol")
	pk := alAt(pol, 0)
	ck := alAt(ins, 10)
	clob := xclShimCallClob(a64)
	spK := func() any { if alTruthy(a64) { return 31 }; return 4 }()
	sp := xclRv(st, spK)
	spOff := func() any { if (xclK(sp) == 5) { return xclSplo(sp) }; return 1 }()
	spOk := ((xclK(sp) == 5) &&
		(spOff == xclSphi(sp)) &&
		(spOff <= 0) &&
		((spOff & 15) == func() any { if alTruthy(a64) { return 0 }; return 8 }()))
	cs := xclSecCells(st)
	vecKs := xclSecKeys(st, alAt(alGet(cx, "av"), 2), nil)
	gprKs := xclSecKeys(
		st,
		xclRange(0, func() any { if alTruthy(a64) { return 31 }; return 16 }(), []any{80}),
		nil,
	)
	e0 := func() any {
		if (!alTruthy(spOk)) {
			return []any{"call with untracked, positive, or misaligned stack pointer"}
		} else if (!(cs == nil)) {
			return []any{"secret left on stack across shim call"}
		} else if (!(vecKs == nil)) {
			return []any{"secret left in vector register across shim call"}
		} else if (!(gprKs == nil)) {
			return []any{"secret left in GPR/flags across shim call"}
		} else {
			return nil
		}
	}()
	stK := xclShimKillBelowSp(st, spOk, spOff)
	if alEq(ck, alSym("rt-zc")) {
		argk := func() any { if alTruthy(a64) { return 0 }; return 7 }()
		av := xclRv(st, argk)
		lo := func() any { if (xclK(av) == 5) { return xclSplo(av) }; return 1 }()
		csz := alWrap((8 * xclShimNargs(pol)))
		ctxOk := alAnd(
			(csz > 0),
			func() any {
				return alAnd(
					(xclK(av) == 5),
					func() any {
						return alAnd(
							(xclSplo(av) == xclSphi(av)),
							func() any {
								return alAnd(
									spOk,
									func() any {
										return ((lo >= spOff) &&
											(alWrap((lo + csz)) <= 0) &&
											((lo & 3) == 0) &&
											(xclK(xclCjoinRange(stK, xclCkey(lo), xclCkey(alWrap((lo + alWrap((csz - 1))))), 1)) == 1))
									},
								)
							},
						)
					},
				)
			},
		)
		e1 := func() any { if alTruthy(ctxOk) { return e0 }; return alCons(alCat("untracked, out-of-frame, frame-aliasing, or uninitialized/secret ", alStr(csz), "B ctx passed to rt_zc_*"), e0) }()
		rv := func() any {
			if ((alLen(pol) > 2) &&
				(!(alAt(pol, 2) == nil)) &&
				(alTruthy(xavStrEndsWithP(nth(2, alAt(pol, 2)), "-open")) ||
					alTruthy(xavStrEndsWithP(nth(2, alAt(pol, 2)), "-open-noclobb")))) {
				return 22
			} else {
				return 1
			}
		}()
		st1 := xclSet(xclSet(xclShimClobber(stK, clob), 0, rv), 87, 1)
		return alCons(xclSet(st1, 81, -1), e1)
	} else if alEq(ck, alSym("tc-init")) {
		st0 := xclSet(xclSet(xclShimClobber(stK, clob), 0, 11), 87, 1)
		st1 := func() any { if alTruthy(a64) { return st0 }; return xclSet(xclSet(st0, 2, 43), 85, 1) }()
		return alCons(xclSet(st1, 81, -1), e0)
	} else if (alEq(ck, alSym("tc-save")) || alEq(ck, alSym("tc-rest"))) {
		sv := xclRv(st, 9)
		sub := func() any { if (alLen(pol) > 2) { return alAt(pol, 2) }; return nil }()
		isP8Buf := ((pk == 8) &&
			alEq(ck, alSym("tc-rest")) &&
			(sv == 35) &&
			(alEq(sub, alSym("exit")) || alEq(sub, alSym("catch-r"))))
		p8ReentOk := ((!alTruthy(isP8Buf)) || (!(alEq(sub, alSym("exit")))) || (xclRv(st, 85) == 1))
		lo := func() any { if (xclK(sv) == 5) { return xclSplo(sv) }; return 1 }()
		bufOk := alAnd(
			(xclRv(st, 28) == 11),
			func() any {
				return alOr(
					isP8Buf,
					func() any {
						return alAnd(
							(xclK(sv) == 5),
							func() any {
								return alAnd(
									(xclSplo(sv) == xclSphi(sv)),
									func() any {
										return alAnd(
											spOk,
											func() any {
												return ((lo >= spOff) && (alWrap((lo + 120)) <= 0) && ((lo & 7) == 0))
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
		restOk := alOr(
			alEq(ck, alSym("tc-save")),
			func() any {
				return alOr(
					isP8Buf,
					func() any {
						return alAnd(
							bufOk,
							func() any {
								return func() any {
									cj := xclCjoinRange(stK, xclCkey(lo), xclCkey(alWrap((lo + 119))), 1)
									return ((!(cj == 2)) && (!(cj == 15)))
								}()
							},
						)
					},
				)
			},
		)
		e1 := func() any {
			if (!alTruthy(bufOk)) {
				return alCons("invalid x28 (must be TCB) or out-of-frame/unaligned x9 save buffer", e0)
			} else if (!alTruthy(p8ReentOk)) {
				return alCons("__xa_a64_tramp_tc_rest called in __xa_a64_tramp_exit without proven buf[128] != 0", e0)
			} else if (!alTruthy(restOk)) {
				return alCons("uninitialized or secret save buffer passed to __xa_a64_tramp_tc_rest", e0)
			} else {
				return e0
			}
		}()
		st0 := func() any {
			if (alEq(ck, alSym("tc-save")) && alTruthy(bufOk) && (!alTruthy(isP8Buf))) {
				return xclShimInvalSbTok(
					xclCstore(stK, xclCkey(lo), xclCkey(alWrap((lo + 119))), lo, alWrap((lo + 120)), 1, true),
					lo,
					alWrap((lo + 120)),
				)
			} else {
				return stK
			}
		}()
		st0b := func() any { if (alTruthy(isP8Buf) && alTruthy(p8ReentOk)) { return xclSet(st0, 87, (xclRv(st0, 87) | 4194304)) }; return st0 }()
		st1 := xclShimClobber(st0b, []any{16, 17, 30, 80})
		return alCons(xclSet(st1, 81, -1), e1)
	} else if alEq(ck, alSym("tramp-entry")) {
		sv := xclRv(st, 9)
		fpv := xclRv(st, 29)
		v11 := xclRv(st, 11)
		v12 := xclRv(st, 12)
		ciF := xclGlobalCi(v11)
		ciR := xclGlobalCi(v12)
		lo := func() any { if (xclK(sv) == 5) { return xclSplo(sv) }; return 1 }()
		ok := alAnd(
			(xclRv(st, 28) == 11),
			func() any {
				return alAnd(
					(xclK(fpv) == 5),
					func() any {
						return alAnd(
							(xclK(sv) == 5),
							func() any {
								return alAnd(
									(xclSplo(sv) == xclSphi(sv)),
									func() any {
										return alAnd(
											spOk,
											func() any {
												return ((lo >= spOff) && (alWrap((lo + 136)) <= 0) && ((lo & 7) == 0) && (ciF >= 0) && (ciR >= 0))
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
		e1 := func() any { if alTruthy(ok) { return e0 }; return alCons("invalid TCB/save-buf/catch-target args to __xa_a64_tramp_entry", e0) }()
		st2 := func() any { if alTruthy(ok) { return xclShimTrampEntrySt(stK, lo, fpv, sp, ciF, ciR) }; return stK }()
		return alCons(xclSet(xclShimClobber(st2, []any{9, 10, 11, 12, 16, 17, 30, 80}), 81, -1), e1)
	} else if (alEq(ck, alSym("tramp-exit")) ||
		alEq(ck, alSym("tramp-catch-f")) ||
		alEq(ck, alSym("tramp-catch-r"))) {
		sv := xclRv(st, 9)
		lo := func() any { if (xclK(sv) == 5) { return xclSplo(sv) }; return 1 }()
		bufOk := alAnd(
			(xclRv(st, 28) == 11),
			func() any {
				return alAnd(
					(xclK(sv) == 5),
					func() any {
						return alAnd(
							(xclSplo(sv) == xclSphi(sv)),
							func() any {
								return alAnd(
									spOk,
									func() any {
										return alAnd(
											(lo >= spOff),
											func() any {
												return alAnd(
													(alWrap((lo + 136)) <= 0),
													func() any {
														return alAnd(((lo & 7) == 0), func() any { return xclShimTrampExitOk(stK, lo) })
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
		argBad := alAnd(
			(!(alEq(ck, alSym("tramp-exit")))),
			func() any {
				return xclShimArgBadP(st, []any{0}, nil)
			},
		)
		e1 := func() any {
			if (!alTruthy(bufOk)) {
				return alCons("invalid TCB or uninitialized/corrupted save buffer passed to __xa_a64_tramp_exit/catch", e0)
			} else if alTruthy(argBad) {
				return alCons("secret verdict or clobbered arg passed to __xa_a64_tramp_catch", e0)
			} else {
				return e0
			}
		}()
		clob2 := func() any { if alEq(ck, alSym("tramp-exit")) { return clob }; return xavAppendFast([]any{19, 20, 21, 22}, clob) }()
		return alCons(xclSet(xclShimClobber(stK, clob2), 81, -1), e1)
	} else if alEq(ck, alSym("ffi-unbox")) {
		argk := func() any { if alTruthy(a64) { return 0 }; return 7 }()
		av := xclRv(st, argk)
		e1 := func() any { if (av == 15) { return alCons("call-clobbered value passed to rt_ffi_val_to_i64", e0) }; return e0 }()
		rv := func() any { if (alTruthy(xclVerdictP(av)) || (av == 2)) { return 22 }; return 1 }()
		return alCons(xclSet(xclSet(xclShimClobber(stK, clob), 0, rv), 81, -1), e1)
	} else if (alEq(ck, alSym("export-open")) || alEq(ck, alSym("export"))) {
		e1 := func() any { if alTruthy(xclShimArgBadP(st, xclShimExportArgRegs(a64, pol), nil)) { return alCons("secret verdict or clobbered arg passed to crypto export call", e0) }; return e0 }()
		rv := func() any { if alEq(ck, alSym("export-open")) { return 30 }; return 1 }()
		return alCons(xclSet(xclSet(xclShimClobber(stK, clob), 0, rv), 81, -1), e1)
	} else if alEq(ck, alSym("ffi-box")) {
		e1 := func() any { if alTruthy(xclShimArgBadP(st, func() any { if alTruthy(a64) { return []any{0} }; return []any{7} }(), nil)) { return alCons("secret verdict or clobbered arg passed to public call", e0) }; return e0 }()
		return alCons(xclSet(xclSet(xclShimClobber(stK, clob), 0, 1), 81, -1), e1)
	} else if (alEq(ck, alSym("cleanup-err")) ||
		alEq(ck, alSym("cleanup-arena")) ||
		alEq(ck, alSym("cleanup-unw")) ||
		alEq(ck, alSym("cleanup-trim"))) {
		aks := func() any {
			if alEq(ck, alSym("cleanup-trim")) {
				return nil
			} else if alEq(ck, alSym("cleanup-arena")) {
				if alTruthy(a64) {
					return []any{0, 1}
				} else {
					return []any{7, 6}
				}
			} else {
				if alTruthy(a64) {
					return []any{0}
				} else {
					return []any{7}
				}
			}
		}()
		e1 := func() any { if alTruthy(xclShimArgBadP(st, aks, nil)) { return alCons("secret verdict or clobbered arg passed to cleanup call", e0) }; return e0 }()
		bit := func() any {
			if alEq(ck, alSym("cleanup-err")) {
				return 16777216
			} else if alEq(ck, alSym("cleanup-arena")) {
				return 33554432
			} else if alEq(ck, alSym("cleanup-unw")) {
				return 67108864
			} else {
				return 0
			}
		}()
		st1 := xclShimClobber(stK, clob)
		st2 := func() any { if ((pk == 8) && (bit > 0)) { return xclSet(st1, 87, (xclRv(st1, 87) | bit)) }; return st1 }()
		return alCons(xclSet(st2, 81, -1), e1)
	} else {
		return alCons(stK, alCons("unallowlisted call target in shim", e0))
	}
}

// Propagate post-call throwing state to active slow-shim catch handler(s) in `st[86]` (and `st[88]` for A64 outlined entry).
func xclShimPropCatch(cx any, i int64, ins any, stPost any) any {
	pol := alGet(cx, "pol")
	pk := alAt(pol, 0)
	ck := alAt(ins, 10)
	ci := xclRv(stPost, 86)
	ci2 := xclRv(stPost, 88)
	if (!((pk == 6) &&
		alTruthy(func() any {
			__xar_case_k := ck
			switch __xar_case_k {
			case alSym("ffi-box"), alSym("ffi-unbox"), alSym("export"), alSym("export-open"), alSym("cleanup-err"), alSym("cleanup-arena"), alSym("cleanup-unw"):
				return true
			default:
				return nil
			}
		}()) &&
		(ci >= 0))) {
		return cx
	} else {
		a64 := alEqual(alGet(cx, "arch"), "aarch64")
		tfp := alMapGetOr(alAt(stPost, 1), -1, 1)
		tsp := alMapGetOr(alAt(stPost, 1), -2, 1)
		if (!((xclK(tfp) == 5) && (xclK(tsp) == 5))) {
			return xclErr(cx, i, "throwing call with untracked TCB_TRAP_FP/SP for catch handler")
		} else {
			st0 := xclSet(xclSet(stPost, 0, 1), 81, -1)
			st1 := func() any { if alTruthy(a64) { return st0 }; return xclSet(xclSet(st0, 5, tfp), 4, tsp) }()
			cx1 := xclProp(cx, ci, st1)
			if (alTruthy(a64) && (ci2 >= 0) && (!(ci2 == ci))) {
				return xclProp(cx1, ci2, st1)
			} else {
				return cx1
			}
		}
	}
}

// Verify the exact 3-instruction linear `arch_prctl(ARCH_SET_GS, old_gs)` syscall sequence at index `i`:
// `mov $0x9e, %eax; mov $0x1001, %edi; syscall` with `rsi == OLD_GS (43)` and zero secrets.
// local
func xclShimStepSyscall(st any, i int64, cx any) any {
	im := alGet(cx, "ins")
	lead := alGet(cx, "lead")
	i1 := func() any { if (i >= 1) { return alGet(im, alWrap((i - 1))) }; return nil }()
	i2 := func() any { if (i >= 2) { return alGet(im, alWrap((i - 2))) }; return nil }()
	seqOk := ((!(i1 == nil)) &&
		(!(i2 == nil)) &&
		(!(alHas(lead, i))) &&
		(!(alHas(lead, alWrap((i - 1))))) &&
		(alAt(i2, 1) == 2) &&
		alEqual(alAt(i2, 2), []any{0}) &&
		(alAt(i2, 9) == 158) &&
		(alAt(i1, 1) == 2) &&
		alEqual(alAt(i1, 2), []any{7}) &&
		(alAt(i1, 9) == 4097) &&
		(xclRv(st, 6) == 43))
	cs := xclSecCells(st)
	vs := xclSecKeys(st, alAt(alGet(cx, "av"), 2), nil)
	gs := xclSecKeys(st, xclRange(0, 16, []any{80}), nil)
	st1 := xclSet(
		xclShimClobber(st, []any{0, 1, 11, 80}),
		85,
		func() any { if alTruthy(seqOk) { return 0 }; return 2 }(),
	)
	if (!alTruthy(seqOk)) {
		return alCons(st1, []any{"syscall must be exact linear arch_prctl(ARCH_SET_GS, old_gs)"})
	} else if ((!(cs == nil)) || (!(vs == nil)) || (!(gs == nil))) {
		return alCons(st1, []any{"secret live across arch_prctl syscall"})
	} else {
		return alCons(xclSet(st1, 81, -1), nil)
	}
}

// Execute a validated `%gs:[disp32]` load or store (`op == 20`) inside a slow trampoline (`pk == 6`).
// local
func xclShimStepGs(st any, ins any, av any) any {
	mem := alAt(ins, 4)
	dir := alAt(mem, 4)
	disp := alAt(mem, 2)
	ss := alAt(ins, 3)
	if (!(xclRv(st, 85) == 1)) {
		return alCons(st, []any{"%gs: access when %gs.base is not proven to be TCB"})
	} else if (dir == 1) {
		lv := func() any {
			if (disp == 0) {
				return 11
			} else if (disp == 208) {
				return 19
			} else if (disp == 344) {
				return alMapGetOr(alAt(st, 1), -1, 1)
			} else if (disp == 352) {
				return alMapGetOr(alAt(st, 1), -2, 1)
			} else if (disp == 360) {
				return 27
			} else if (disp == 70032) {
				return 43
			} else {
				return 1
			}
		}()
		return xclFinish(st, vecSet(ins, 4, nil), lv, av, nil)
	} else {
		sv := func() any { if (ss == nil) { return xclPv(alAt(ins, 9)) }; return xclJkeys(st, ss, -1) }()
		r := xclStoreEx(st, []any{2, disp, 11}, 8, sv, xclRv(st, 4), 6)
		return alCons(alHead(r), func() any { if (alTail(r) == nil) { return nil }; return []any{alTail(r)} }())
	}
}

// Execute shim-only ops `19..24` (`push imm8`, `%gs:` mov, `wrgsbase`/`syscall`/`lock xadd`, AArch64 `stp-pre`/`ldp-post`,
// `ldaxr`/`stlxr`, `ldar`/`ldarb`). Fails closed whenever `pk` does not admit the opcode.
func xclShimStepOp(st any, ins any, i int64, cx any) any {
	op := alAt(ins, 1)
	pol := alGet(cx, "pol")
	pk := alAt(pol, 0)
	av := alGet(cx, "av")
	arch := alGet(cx, "arch")
	txt := alAt(ins, 6)
	if (op == 19) {
		if (!(pk == 6)) {
			return alCons(st, []any{"push imm8 is only permitted in slow trampolines"})
		} else {
			sp := xclRv(st, 4)
			if (!((xclK(sp) == 5) && (xclSplo(sp) == xclSphi(sp)))) {
				return alCons(st, []any{"push imm8 with untracked stack pointer"})
			} else {
				o := alWrap((xclSplo(sp) - 8))
				return xclFinish(
					xclSet(st, 4, xclSpv(o, o)),
					[]any{0, 0, nil, nil, []any{4, -1, 0, 8, 2, 1}, -1, "", nil, nil, 0, nil, 0},
					xclPv(alAt(ins, 9)),
					av,
					nil,
				)
			}
		}
	} else if (op == 20) {
		if (!(pk == 6)) {
			return alCons(st, []any{"TC-free shim must not access %gs:"})
		} else {
			return xclShimStepGs(st, ins, av)
		}
	} else if (op == 21) {
		if (!(pk == 6)) {
			return alCons(st, []any{"TC-free shim must not execute wrgsbase/syscall/lock"})
		} else if alEqual(txt, "syscall") {
			return xclShimStepSyscall(st, i, cx)
		} else if alEqual(txt, "wrgsbase") {
			sv := xclRv(st, alHead(alAt(ins, 3)))
			if (!(sv == 43)) {
				return alCons(xclSet(st, 85, 2), []any{"wrgsbase requires OLD_GS provenance from rt_lib_enter"})
			} else {
				return alCons(xclSet(st, 85, 0), nil)
			}
		} else if alEqual(txt, "rdgsbase") {
			if (!(xclRv(st, 85) == 0)) {
				return alCons(st, []any{"rdgsbase forbidden while Alien TCB is active or mixed on %gs.base (cannot forge OLD_GS)"})
			} else {
				return xclFinish(st, vecSet(ins, 4, nil), 43, av, nil)
			}
		} else if alEqual(txt, "lock xadd") {
			mem := alAt(ins, 4)
			ea := xclEa(st, mem)
			sv := xclRv(st, alHead(alAt(ins, 3)))
			okM := alAnd(
				(alAt(ea, 0) == 2),
				func() any {
					return alAnd(xclGlobalP(alAt(ea, 2)), func() any { return (alAt(ea, 1) == 0) })
				},
			)
			okV := ((!alTruthy(xclVerdictP(sv))) &&
				(!(sv == 15)) &&
				((xclK(sv) == 1) || (sv == 6) || (sv == 14) || (sv == 38)))
			if (!alTruthy(okM)) {
				return alCons(st, []any{"lock xadd must target a public GLOBAL address"})
			} else if (!alTruthy(okV)) {
				return alCons(st, []any{"lock xadd operand must be a public scalar"})
			} else {
				return xclFinish(st, vecSet(ins, 4, nil), 1, av, nil)
			}
		} else {
			return alCons(st, []any{alCat("unmodeled op 21: ", txt)})
		}
	} else if (op == 22) {
		if (!((pk == 5) || (pk == 6) || (pk == 8))) {
			return alCons(st, []any{"writeback stp/ldp is only permitted in shims"})
		} else {
			return xclShimStepA64Pair(st, ins, pol, arch)
		}
	} else if (op == 23) {
		if (!((pk == 6) || (pk == 8))) {
			return alCons(st, []any{"ldaxr/stlxr is only permitted in slow trampolines"})
		} else {
			rn := alHead(alAt(ins, 3))
			bv := xclRv(st, rn)
			sv := func() any { if pairp(alTail(alAt(ins, 3))) { return xclRv(st, alHead(alTail(alAt(ins, 3)))) }; return 1 }()
			okV := ((!alTruthy(xclVerdictP(sv))) &&
				(!(sv == 15)) &&
				((xclK(sv) == 1) || (sv == 6) || (sv == 14) || (sv == 38)))
			if (!alTruthy(xclGlobalP(bv))) {
				return alCons(st, []any{"ldaxr/stlxr must target a public GLOBAL address"})
			} else if (!alTruthy(okV)) {
				return alCons(st, []any{"stlxr operand must be a public scalar"})
			} else {
				return xclFinish(st, vecSet(ins, 4, nil), 1, av, nil)
			}
		}
	} else if (op == 24) {
		if (pk < 4) {
			return alCons(st, []any{"ldar/ldarb is only permitted in shims"})
		} else {
			fe := xclA64FrameErr(st, ins, av)
			ml := xclMloadEx(st, ins, nil, pol, arch)
			lv := alHead(ml)
			err := alOr(fe, func() any { return alTail(ml) })
			e0 := func() any { if (err == nil) { return nil }; return []any{err} }()
			return xclFinish(
				st,
				vecSet(ins, 4, nil),
				func() any { if (lv == -1) { return 1 }; return lv }(),
				av,
				e0,
			)
		}
	} else {
		return alCons(st, []any{alCat("unmodeled shim op ", alStr(op))})
	}
}

// Execute AArch64 64-bit GPR `stp-pre` (dir=2) or `ldp-post` (dir=1) using exact raw `(vec rt rt2)` in `ins[10]`,
// enforcing 16-byte SP alignment, exact `xzr` (`31`) slot mapping, and frame / caller-stack-arg bounds.
// local
func xclShimStepA64Pair(st any, ins any, pol any, arch string) any {
	mem := alAt(ins, 4)
	dir := alAt(mem, 4)
	imm := alAt(ins, 9)
	pair := alAt(ins, 10)
	pk := alAt(pol, 0)
	sp := xclRv(st, 31)
	if (!(vecp(pair) && (alAt(mem, 0) == 31) && (xclK(sp) == 5) && (xclSplo(sp) == xclSphi(sp)))) {
		return alCons(st, []any{"writeback stp/ldp with non-sp or untracked stack pointer"})
	} else {
		cur := xclSplo(sp)
		nlo := alWrap((cur + imm))
		rt := alAt(pair, 0)
		rt2 := alAt(pair, 1)
		if (!(((cur & 15) == 0) && ((nlo & 15) == 0) && (nlo <= 0))) {
			return alCons(st, []any{"writeback stp/ldp violates 16-byte SP alignment or entry_sp bound"})
		} else if (dir == 2) {
			if (imm >= 0) {
				return alCons(st, []any{"stp-pre must decrement sp"})
			} else {
				st1 := xclSet(st, 31, xclSpv(nlo, nlo))
				v0 := func() any { if (rt == 31) { return xclPv(0) }; return xclRv(st1, rt) }()
				v1 := func() any { if (rt2 == 31) { return xclPv(0) }; return xclRv(st1, rt2) }()
				r0 := xclStorePol(st1, []any{0, nlo, nlo}, 8, v0, xclSpv(nlo, nlo), pol)
				r1 := xclStorePol(
					alHead(r0),
					[]any{0, alWrap((nlo + 8)), alWrap((nlo + 8))},
					8,
					v1,
					xclSpv(nlo, nlo),
					pol,
				)
				e0 := func() any { if (alTail(r0) == nil) { return nil }; return []any{alTail(r0)} }()
				e1 := func() any { if (alTail(r1) == nil) { return e0 }; return alCons(alTail(r1), e0) }()
				return alCons(alHead(r1), e1)
			}
		} else {
			rdOk := alAnd(
				(imm > 0),
				func() any {
					return alOr(
						(alWrap((cur + 16)) <= 0),
						func() any {
							return xclShimStackArgOkP(arch, pol, cur, alWrap((cur + 16)))
						},
					)
				},
			)
			if (!alTruthy(rdOk)) {
				return alCons(st, []any{"ldp-post reads outside frame/stack-arg window or has non-positive imm"})
			} else {
				inArg := (alWrap((cur + 16)) > 0)
				v0a := func() any { if alTruthy(inArg) { return 1 }; return xclLoadEx(st, []any{0, cur, cur}, 8, nil, pk) }()
				v1a := func() any { if alTruthy(inArg) { return 1 }; return xclLoadEx(st, []any{0, alWrap((cur + 8)), alWrap((cur + 8))}, 8, nil, pk) }()
				v0 := func() any { if ((v0a == 6) && (!(pk == 6))) { return 1 }; return v0a }()
				v1 := func() any { if ((v1a == 6) && (!(pk == 6))) { return 1 }; return v1a }()
				st1 := func() any { if (rt == 31) { return st }; return xclSet(st, rt, v0) }()
				st2 := func() any { if (rt2 == 31) { return st1 }; return xclSet(st1, rt2, v1) }()
				return alCons(xclSet(xclSet(st2, 31, xclSpv(nlo, nlo)), 81, -1), nil)
			}
		}
	}
}

// Decode x86-64 `%gs:`-prefixed 64-bit `[disp32]` `mov` / `movq` (`89`, `8b`, `c7`) as shim op `20`, or fail closed.
// Rejects `0x66`/`0xF0`/`0xF2`/`0xF3` prefixes, non-REX.W partial-width forms, and any register base/index.
func xclX86GsDec(code string, p0 int64, q int64, end int64, pf int64, rex int64, b int64) any {
	if (!(pf == 8)) {
		return xclBad(alWrap((alWrap((q - p0)) + 1)), "forbidden extra prefix with %gs:")
	} else if ((rex & 8) == 0) {
		return xclBad(alWrap((alWrap((q - p0)) + 1)), "non-64-bit %gs: mov (REX.W required)")
	} else if (!((b == 137) || (b == 139) || (b == 199))) {
		return xclBad(alWrap((alWrap((q - p0)) + 1)), "unmodeled %gs:-prefixed instruction")
	} else {
		mr := xclModrm(code, alWrap((q + 1)), end, rex)
		if ((mr == nil) || (alAt(mr, 1) == 3)) {
			return xclBad(0, "truncated or register %gs: mov")
		} else {
			isz := func() any { if (b == 199) { return 4 }; return 0 }()
			ip := alWrap((alWrap((q + 1)) + alAt(mr, 0)))
			n := alWrap((alWrap((ip - p0)) + isz))
			gk := alAt(mr, 2)
			m := alAt(mr, 4)
			if (alWrap((ip + isz)) > end) {
				return xclBad(0, "truncated")
			} else if (!((alAt(m, 0) == -1) && (alAt(m, 1) == -1))) {
				return xclBad(n, "%gs: mov must use absolute [disp32] addressing")
			} else if ((b == 199) && (!((gk & 7) == 0))) {
				return xclBad(n, "unmodeled %gs: C7")
			} else if (b == 139) {
				return xclIns(n, 20, []any{gk}, nil, xclMemw(m, 8, 1), -1, "mov %gs:,r")
			} else if (b == 137) {
				return xclIns(n, 20, nil, []any{gk}, xclMemw(m, 8, 2), -1, "mov r,%gs:")
			} else {
				return vecSet(xclIns(n, 20, nil, nil, xclMemw(m, 8, 2), -1, "movq imm,%gs:"), 9, xclS32(code, ip))
			}
		}
	}
}

// Decode x86-64 64-bit `lock xadd` (`f0 REX.W 0f c1 /r`) as shim op `21`, or fail closed.
func xclX86LockDec(code string, p0 int64, q int64, end int64, pf int64, rex int64) any {
	if (!(pf == 16)) {
		return xclBad(alWrap((alWrap((q - p0)) + 1)), "forbidden extra prefix with lock")
	} else if ((rex & 8) == 0) {
		return xclBad(alWrap((alWrap((q - p0)) + 1)), "non-64-bit lock xadd (REX.W required)")
	} else if ((alWrap((q + 1)) >= end) ||
		(!(alAt(code, q) == 15)) ||
		(!(alAt(code, alWrap((q + 1))) == 193))) {
		return xclBad(alWrap((alWrap((q - p0)) + 1)), "unmodeled lock-prefixed instruction")
	} else {
		mr := xclModrm(code, alWrap((q + 2)), end, rex)
		if ((mr == nil) || (alAt(mr, 1) == 3)) {
			return xclBad(0, "truncated or register lock xadd")
		} else {
			n := alWrap((alWrap((q - p0)) + alWrap((2 + alAt(mr, 0)))))
			gk := alAt(mr, 2)
			m := alAt(mr, 4)
			return xclIns(n, 21, []any{gk, 80}, alCons(gk, xclMregs(m)), xclMemw(m, 8, 0), -1, "lock xadd")
		}
	}
}

