// [Alien pure view (go) | 130 fns, 23 structs | 79 effectful]
// effects: spawn=5
package acr_reload

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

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
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alVecRef(v any, i int64) any { return alAt(v, i) }
func alVecFromList(xs any) []any {
	if s, ok := xs.([]any); ok {
		out := make([]any, len(s))
		copy(out, s)
		return out
	}
	var out []any
	for p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {
		out = append(out, p.Head)
		xs = p.Tail
	}
	return out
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
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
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
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }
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

// module acr_reload

// export: xaoinfo, xaoinfo-format, xaoinfo-obj-id, xaoinfo-arch, xaoinfo-flags, xaoinfo-text-len, xaoinfo-gdata-len, xaoinfo-cdata-len, xaoinfo-sha256-hex, xaoinfo-byte-len, reload-sha256-hex, reload-validate-xao-bytes, reload-validate-xao-file, reload-build-xao7-bytes, versionspece, versionspec, versionspec-version, versionspec-metadata, versionspec-xao-info, make-version-spec, regmodentry, regmodentry-version, regmodentry-metadata, regmodentry-xao-info, reloadauditentry, reloadauditentry-seq, reloadauditentry-timestamp-ns, reloadauditentry-action, reloadauditentry-from-vsn, reloadauditentry-to-vsn, reloadauditentry-outcome, reloadauditentry-detail, reloadstatus, reloadstatus-version, reloadstatus-suspended, reloadstatus-queued-count, reloadstatus-upgrade-count, reloadstatus-downgrade-count, reloadstatus-rollback-count, reloadstatus-canary-active, reloadstatus-last-error, reloadstatus-shadow-divergences, fleetupgradereport, fleetupgradereport-strategy, fleetupgradereport-target-vsn, fleetupgradereport-upgraded-count, fleetupgradereport-rolled-back-count, fleetupgradereport-completed, fleetupgradereport-committed, fleetupgradereport-error, fleetupgradereport-workers, fleetworkeroutcome, fleetworkeroutcome-version, fleetworkeroutcome-upgrade, fleetworkeroutcome-rollback, fleetworkeroutcome-resume, fleetworkeroutcome-error, modactormsg, modactorpid, reloadregreq, reloadregresp, reloadregpid, reload-registry-start, reload-register-version, reload-load-xao-version, reload-get-version, reload-current-version, reload-history, reload-registry-stop, reloadsrvmsg, reloadsrvreply, reloadsrvpid, srvcall, srvcallreply, srvcallfailed, srvupgrade, srvupgradereply, srvsuspend, srvresume, srvboolreply, srvgetstatus, srvstatusreply, srvstop, srvstopped, reload-server-start, reload-call, reload-call-result, reload-cast, reload-upgrade, reload-downgrade, reload-suspend, reload-suspend-lease, reload-resume, reload-status, reload-server-stop, reload-fleet-start, reload-fleet-upgrade, reload-fleet-stop

// import result as res

// import acr_supervisor as sup

// import acr_otp as otp

// Verified metadata extracted from a real XAO7 (.xao2) or XAO1 (.xao) artifact.
type XaoInfo struct {
	Format AlSym
	ObjId string
	Arch AlSym
	Flags int64
	TextLen int64
	GdataLen int64
	CdataLen int64
	Sha256Hex string
	ByteLen int64
}

func makeXaoinfo(format AlSym, objId string, arch AlSym, flags int64, textLen int64, gdataLen int64, cdataLen int64, sha256Hex string, byteLen int64) XaoInfo {
	return XaoInfo{Format: format, ObjId: objId, Arch: arch, Flags: flags, TextLen: textLen, GdataLen: gdataLen, CdataLen: cdataLen, Sha256Hex: sha256Hex, ByteLen: byteLen}
}

// Convert a 0..15 nibble integer to its lowercase ASCII hex character code.
// local
func hexNibble(n int64) int64 {
	if (n < 10) {
		return alWrap((48 + n))
	} else {
		return alWrap((87 + n))
	}
}

// Tail-recursively encode a binary byte string into lowercase hexadecimal.
// local
func bytesToHexLoop(raw string, pos int64, n int64, acc []string) string {
	if (pos >= n) {
		return bytesConcat(reverse(acc))
	} else {
		b := alAt(raw, pos)
		hi := bytesByte(hexNibble(alShr(b, 4)))
		lo := bytesByte(hexNibble((b & 15)))
		return bytesToHexLoop(raw, alWrap((pos + 1)), n, alCons(lo, alCons(hi, acc)))
	}
}

// Compute the lowercase 64-character SHA-256 hex digest of an arbitrary byte string.
func reloadSha256Hex(raw string) string {
	digest := sha256(raw)
	return bytesToHexLoop(digest, 0, alLen(digest), nil)
}

// Return true when section length v is non-negative and within the 256 MiB XAO cap.
// local
func xaoSecLenOk(v int64) bool {
	return ((v >= 0) && (v <= 268435456))
}

// Advance across one packed BTBL field in an XAO7 binary, returning -1 on bounds error.
// local
func xaoBtblFieldEnd(bin string, pos int64, n int64, clen int64, need int64) int64 {
	p1 := alWrap((pos + 4))
	if (p1 > n) {
		return -1
	} else {
		off := bytesU32At(bin, pos)
		if (off == 4294967295) {
			p2 := alWrap((p1 + 4))
			if (p2 > n) {
				return -1
			} else {
				end := alWrap((p2 + bytesU32At(bin, p1)))
				if (end <= n) {
					return end
				} else {
					return -1
				}
			}
		} else if (alWrap((off + need)) <= clen) {
			return p1
		} else {
			return -1
		}
	}
}

// Validate packed XAO7 BTBL framing and .cdata offset bounds without raising.
// local
func xaoValidateBtbl(bin string, pos int64, n int64, clen int64) bool {
	if (pos == n) {
		return true
	} else if (alWrap((pos + 8)) > n) {
		return nil
	} else {
		clo := bytesU32At(bin, pos)
		name := bytesU32At(bin, alWrap((pos + 4)))
		if ((!(clo == 4294967295)) && (!(name == 4294967295))) {
			return ((alWrap((clo + 16)) <= clen) &&
				(name < clen) &&
				alTruthy(xaoValidateBtbl(bin, alWrap((pos + 8)), n, clen)))
		} else {
			p1 := xaoBtblFieldEnd(bin, pos, n, clen, 16)
			if (p1 < 0) {
				return nil
			} else {
				p2 := xaoBtblFieldEnd(bin, p1, n, clen, 1)
				return ((p2 >= 0) && alTruthy(xaoValidateBtbl(bin, p2, n, clen)))
			}
		}
	}
}

// Check that a CAP_CHECKED capability bitmask uses only defined capability bits.
// local
func xaoCchkMaskOk(v int64) bool {
	return ((v >= 0) && (v <= 131071) && ((v & 66559) == v) && (((v & 65536) == 0) || ((v & 1023) > 0)))
}

// Walk a packed XAO7 CAP_CHECKED section and reject malformed framing or forged masks.
// local
func xaoValidateCchk(bin string, pos int64, end int64) bool {
	if (pos >= end) {
		return (pos == end)
	} else if (alWrap((pos + 4)) > end) {
		return nil
	} else {
		slen := bytesU32At(bin, pos)
		if ((slen > 268435456) || (slen > alWrap((end - alWrap((pos + 4)))))) {
			return nil
		} else {
			vpos := alWrap((alWrap((pos + 4)) + slen))
			npos := alWrap((vpos + 8))
			if (npos > end) {
				return nil
			} else {
				return ((bytesU32At(bin, alWrap((vpos + 4))) == 0) &&
					alTruthy(xaoCchkMaskOk(bytesU32At(bin, vpos))) &&
					alTruthy(xaoValidateCchk(bin, npos, end)))
			}
		}
	}
}

// Sum the 20 XAO7 u32 section lengths at offsets [8..88), returning -1 if any exceeds cap.
// local
func xao7SumSections(raw string, idx int64, acc int64) int64 {
	if (idx >= 20) {
		return acc
	} else {
		v := bytesU32At(raw, alWrap((8 + alWrap((idx * 4)))))
		if (!alTruthy(xaoSecLenOk(v))) {
			return -1
		} else {
			return xao7SumSections(raw, alWrap((idx + 1)), alWrap((acc + v)))
		}
	}
}

// Walk packed [u32 off, u32 len, name] definitions exactly to end. Every offset must lie in
// [0, sec-len] below the linker's 29-bit local-reloc limit, and a data section must be non-empty.
// local
func xao7DefsOk(bin string, pos int64, end int64, secLen int64, data bool) bool {
	if (pos == end) {
		return true
	} else if (alWrap((pos + 8)) > end) {
		return nil
	} else {
		off := bytesU32At(bin, pos)
		slen := bytesU32At(bin, alWrap((pos + 4)))
		return ((off <= secLen) &&
			(off < 536870912) &&
			(!(alTruthy(data) && (secLen == 0))) &&
			(slen <= alWrap((end - alWrap((pos + 8))))) &&
			alTruthy(xao7DefsOk(bin, alWrap((alWrap((pos + 8)) + slen)), end, secLen, data)))
	}
}

// Count the packed [u32 len, bytes] relocation symbol names that exactly fill [pos, end), or -1.
// local
func xao7SymsCount(bin string, pos int64, end int64, n int64) int64 {
	if (pos == end) {
		return n
	} else if (alWrap((pos + 4)) > end) {
		return -1
	} else {
		slen := bytesU32At(bin, pos)
		if (slen > alWrap((end - alWrap((pos + 4))))) {
			return -1
		} else {
			return xao7SymsCount(bin, alWrap((alWrap((pos + 4)) + slen)), end, alWrap((n + 1)))
		}
	}
}

// A relocation target is a symbol-table index or a local code 0x80000000 | sec << 29 | off whose
// offset stays inside that section (lens holds the text, gdata, mdata and cdata lengths).
// local
func xao7TargetOk(target int64, nsyms int64, lens []int64) bool {
	if ((target & 2147483648) == 0) {
		return (target < nsyms)
	} else {
		return ((target & 536870911) <= alAt(lens, (alShr(target, 29) & 3)))
	}
}

// Walk 8-byte [u32 site, u32 target] records. The patched field must fit its section: cdata (mode 0)
// 8 bytes, x86-64 text (mode 1) 4, AArch64 text (mode 2) a word-aligned 4 except kind-3 ABS64 (8).
// local
func xao7RelsOk(bin string, pos int64, end int64, secLen int64, mode int64, nsyms int64, lens []int64) bool {
	if (pos >= end) {
		return (pos == end)
	} else {
		site := bytesU32At(bin, pos)
		a64 := (mode == 2)
		kind := func() any { if alTruthy(a64) { return alShr(site, 29) }; return 0 }()
		off := func() any { if alTruthy(a64) { return (site & 536870911) }; return site }()
		need := func() any { if ((mode == 0) || (kind == 3)) { return 8 }; return 4 }()
		return ((kind <= 3) &&
			((!alTruthy(a64)) || (kind == 3) || ((off & 3) == 0)) &&
			(alWrap((off + need)) <= secLen) &&
			alTruthy(xao7TargetOk(bytesU32At(bin, alWrap((pos + 4))), nsyms, lens)) &&
			alTruthy(xao7RelsOk(bin, alWrap((pos + 8)), end, secLen, mode, nsyms, lens)))
	}
}

// Walk packed exports: a [u32 len, name] function, a 16-byte closure and an 8-byte cstring field
// (local .cdata offset or external name, as in BTBL), then a u32 arity, exactly filling [pos, end).
// local
func xao7ExportsOk(bin string, pos int64, end int64, clen int64) bool {
	if (pos == end) {
		return true
	} else if (alWrap((pos + 4)) > end) {
		return nil
	} else {
		slen := bytesU32At(bin, pos)
		if (slen > alWrap((end - alWrap((pos + 4))))) {
			return nil
		} else {
			p1 := xaoBtblFieldEnd(bin, alWrap((alWrap((pos + 4)) + slen)), end, clen, 16)
			p2 := func() any { if (p1 < 0) { return -1 }; return xaoBtblFieldEnd(bin, p1, end, clen, 8) }()
			return ((p2 >= 0) &&
				(alWrap((p2 + 4)) <= end) &&
				alTruthy(xao7ExportsOk(bin, alWrap((p2 + 4)), end, clen)))
		}
	}
}

// Walk packed [u32 len, name, u64 value] uniqueness or capability entries exactly filling [pos, end).
// local
func xao7U64mapOk(bin string, pos int64, end int64) bool {
	if (pos == end) {
		return true
	} else if (alWrap((pos + 12)) > end) {
		return nil
	} else {
		slen := bytesU32At(bin, pos)
		return ((slen <= alWrap((end - alWrap((pos + 12))))) &&
			alTruthy(xao7U64mapOk(bin, alWrap((alWrap((pos + 12)) + slen)), end)))
	}
}

// Validate the internal framing the linker parses after decoding: definition tables, relocation
// tables (sites and targets), relocation symbols, exports, and the uniqueness/capability tables.
// local
func xao7TablesOk(raw string, pos []int64, lens []int64, isA64 bool) bool {
	nsyms := xao7SymsCount(raw, alAt(pos, 12), alAt(pos, 13), 0)
	return (alTruthy(xao7DefsOk(raw, alAt(pos, 6), alAt(pos, 7), alAt(lens, 0), nil)) &&
		alTruthy(xao7DefsOk(raw, alAt(pos, 7), alAt(pos, 8), alAt(lens, 1), true)) &&
		alTruthy(xao7DefsOk(raw, alAt(pos, 8), alAt(pos, 9), alAt(lens, 2), true)) &&
		alTruthy(xao7DefsOk(raw, alAt(pos, 9), alAt(pos, 10), alAt(lens, 3), true)) &&
		alTruthy(xao7DefsOk(raw, alAt(pos, 14), alAt(pos, 15), alAt(lens, 3), true)) &&
		(nsyms >= 0) &&
		alTruthy(xao7RelsOk(
			raw,
			alAt(pos, 10),
			alAt(pos, 11),
			alAt(lens, 0),
			func() any { if alTruthy(isA64) { return 2 }; return 1 }(),
			nsyms,
			lens,
		)) &&
		alTruthy(xao7RelsOk(raw, alAt(pos, 11), alAt(pos, 12), alAt(lens, 3), 0, nsyms, lens)) &&
		alTruthy(xao7ExportsOk(raw, alAt(pos, 13), alAt(pos, 14), alAt(lens, 3))) &&
		alTruthy(xao7U64mapOk(raw, alAt(pos, 15), alAt(pos, 16))) &&
		alTruthy(xao7U64mapOk(raw, alAt(pos, 16), alAt(pos, 17))) &&
		alTruthy(xao7U64mapOk(raw, alAt(pos, 17), alAt(pos, 18))))
}

// Start offsets of the 20 XAO7 sections (plus the payload end), accumulated from the header lengths.
// local
func xao7Positions(raw string, idx int64, p int64, acc []int64) []int64 {
	if (idx > 20) {
		return alVecFromList(reverse(acc))
	} else {
		return xao7Positions(
			raw,
			alWrap((idx + 1)),
			func() any { if (idx < 20) { return alWrap((p + bytesU32At(raw, alWrap((8 + alWrap((idx * 4))))))) }; return p }(),
			alCons(p, acc),
		)
	}
}

// Validate a binary XAO7 (.xao2) payload against header, alignment, framing, and arch rules.
// local
func validateXao7Bytes(raw string, actualSha string, expectedArch *AlSym) res.Result[XaoInfo, string] {
	n := alLen(raw)
	if (n < 92) {
		return res.err("xao7: truncated header (< 92 bytes)")
	} else {
		flags := bytesU32At(raw, 4)
		isA64 := (!((flags & 16) == 0))
		arch := func() any { if alTruthy(isA64) { return alSym("aarch64") }; return alSym("x86-64") }()
		secSum := xao7SumSections(raw, 0, 0)
		if (!((flags & -32) == 0)) {
			return res.err("xao7: reserved header flag bits set")
		} else if (secSum < 0) {
			return res.err("xao7: section length exceeds 256 MiB cap")
		} else if (!(alWrap((92 + secSum)) == n)) {
			return res.err("xao7: payload length mismatch or truncated")
		} else {
			lId := bytesU32At(raw, 8)
			lIn := bytesU32At(raw, 12)
			lTb := bytesU32At(raw, 16)
			lGb := bytesU32At(raw, 20)
			lMb := bytesU32At(raw, 24)
			lCb := bytesU32At(raw, 28)
			lTr := bytesU32At(raw, 48)
			lCr := bytesU32At(raw, 52)
			uteRaw := bytesU32At(raw, 88)
			hasUte := (!(uteRaw == 4294967295))
			pos := xao7Positions(raw, 0, 92, nil)
			pCc := alAt(pos, 18)
			pBt := alAt(pos, 19)
			if (lId == 0) {
				return res.err("xao7: empty obj_id")
			} else if (!(alEq(((flags & 2) == 0), (lIn == 0)))) {
				return res.err("xao7: init flag does not match init_sym length")
			} else if (alTruthy(isA64) && (!((lTb & 3) == 0))) {
				return res.err("xao7: AArch64 .text length is not 4-byte aligned")
			} else if ((!((lTr & 7) == 0)) || (!((lCr & 7) == 0))) {
				return res.err("xao7: relocation table length not a multiple of 8")
			} else if (alTruthy(hasUte) &&
				((uteRaw < 0) || (uteRaw > lTb) || (alTruthy(isA64) && (!((uteRaw & 3) == 0))))) {
				return res.err("xao7: invalid user_text_end")
			} else if (!(alTruthy(xaoValidateCchk(raw, pCc, pBt)))) {
				return res.err("xao7: malformed cchk capability section")
			} else if (!(alTruthy(xaoValidateBtbl(raw, pBt, n, lCb)))) {
				return res.err("xao7: malformed btbl section")
			} else if (!(alTruthy(xao7TablesOk(raw, pos, alVecFromList([]any{lTb, lGb, lMb, lCb}), isA64)))) {
				return res.err("xao7: malformed definition, relocation, symbol, export or table section")
			} else if ((!(expectedArch == nil)) && (!(alEq(arch, expectedArch)))) {
				return res.err(alCat("xao7: arch mismatch (got ", alStr(arch), ", expected ", alStr(expectedArch), ")"))
			} else {
				return res.ok(
					makeXaoinfo(
						alSym("xao7"),
						alSub(raw, 92, alWrap((92 + lId))),
						arch,
						flags,
						lTb,
						lGb,
						lCb,
						actualSha,
						n,
					),
				)
			}
		}
	}
}

// Return true when every character in s[pos..end) is an ASCII hexadecimal digit.
// local
func hexCharsOk(s string, pos int64, end int64) bool {
	if (pos >= end) {
		return true
	} else {
		c := alAt(s, pos)
		if (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102)) || ((c >= 65) && (c <= 70))) {
			return hexCharsOk(s, alWrap((pos + 1)), end)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Parse a decimal bounded by cap, checking each digit before multiplying.
// local
func parseNonnegDec(s string, pos int64, acc int64, cap_2 int64) int64 {
	if (pos == alLen(s)) {
		return acc
	} else {
		d := alWrap((alAt(s, pos) - 48))
		if ((d < 0) || (d > 9) || (d > cap_2) || (acc > alDiv(alWrap((cap_2 - d)), 10))) {
			return -1
		} else {
			return parseNonnegDec(s, alWrap((pos + 1)), alWrap((alWrap((acc * 10)) + d)), cap_2)
		}
	}
}

// Match the linker's horizontal whitespace when tokenizing directives.
// local
func xaoSpace(c int64) bool {
	return ((c == 32) || (c == 9) || (c == 13))
}

// Walk to the next whitespace/non-whitespace transition within a line.
// local
func xaoTokenEnd(s string, i int64, end int64, space bool) int64 {
	if ((i >= end) || (!(alEq(xaoSpace(alAt(s, i)), space)))) {
		return i
	} else {
		return xaoTokenEnd(s, alWrap((i + 1)), end, space)
	}
}

// Read up to the largest legal directive arity, using an extra token to detect overflow.
// local
func xaoTokens(s string, i int64, end int64, left int64, rev []string) []string {
	start := xaoTokenEnd(s, i, end, true)
	if ((start == end) || (left == 0)) {
		return reverse(rev)
	} else {
		stop := xaoTokenEnd(s, start, end, nil)
		return xaoTokens(s, stop, end, alWrap((left - 1)), alCons(alSub(s, start, stop), rev))
	}
}

// Keep section lengths and definition/relocation bounds for final cross-checks.
type Xao1Bound struct {
	Section string
	Offset int64
	Width int64
	Arch *AlSym
	Reference *string
}

func makeXao1bound(section string, offset int64, width int64, arch *AlSym, reference *string) Xao1Bound {
	return Xao1Bound{Section: section, Offset: offset, Width: width, Arch: arch, Reference: reference}
}

// Accept the same name escapes as the linker without allocating a decoded name.
// local
func xao1NameOk(s string, pos int64) bool {
	if (pos == alLen(s)) {
		return true
	} else if (!(alAt(s, pos) == 92)) {
		return xao1NameOk(s, alWrap((pos + 1)))
	} else if alEqual(s, "\\e") {
		return true
	} else if (alWrap((pos + 1)) >= alLen(s)) {
		return nil
	} else {
		c := alAt(s, alWrap((pos + 1)))
		return (((c == 92) || (c == 115) || (c == 116) || (c == 110) || (c == 114)) &&
			alTruthy(xao1NameOk(s, alWrap((pos + 2)))))
	}
}

// Classify section offsets so definitions and relocations are checked after scanning.
// local
func xao1Bound(tag string, a string, b string) *Xao1Bound {
	if (alEqual(tag, "TEXT_DEF") ||
		alEqual(tag, "GDATA_DEF") ||
		alEqual(tag, "CDATA_DEF") ||
		alEqual(tag, "MDATA_DEF")) {
		if alTruthy(xao1NameOk(a, 0)) {
			return makeXao1bound(
				alCat(alSub(tag, 0, alWrap((alLen(tag) - 3))), "HEX"),
				parseNonnegDec(b, 0, 0, 268435456),
				0,
				nil,
				nil,
			)
		} else {
			panic("non-exhaustive")
		}
	} else if alEqual(tag, "CDATA_REL64") {
		if alTruthy(xao1NameOk(b, 0)) {
			return makeXao1bound("CDATA_HEX", parseNonnegDec(a, 0, 0, 268435456), 8, nil, nil)
		} else {
			panic("non-exhaustive")
		}
	} else if alEqual(tag, "TEXT_REL32") {
		if alTruthy(xao1NameOk(b, 0)) {
			return makeXao1bound("TEXT_HEX", parseNonnegDec(a, 0, 0, 268435456), 4, alSym("x86-64"), nil)
		} else {
			panic("non-exhaustive")
		}
	} else if (alEqual(tag, "TEXT_REL_A64_CALL26") ||
		alEqual(tag, "TEXT_REL_A64_JUMP26") ||
		alEqual(tag, "TEXT_REL_A64_ADR21") ||
		alEqual(tag, "TEXT_REL_A64_ABS64")) {
		off := parseNonnegDec(a, 0, 0, 268435456)
		abs64 := alEqual(tag, "TEXT_REL_A64_ABS64")
		if (alTruthy(xao1NameOk(b, 0)) && (alTruthy(abs64) || ((off & 3) == 0))) {
			return makeXao1bound(
				"TEXT_HEX",
				off,
				func() any { if alTruthy(abs64) { return 8 }; return 4 }(),
				alSym("aarch64"),
				nil,
			)
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Reject unknown directives, bad arities, and invalid numeric metadata arguments.
// local
func xao1MetadataOk(tag string, n int64, a string, b string, args []string) bool {
	if alEqual(tag, "INIT") {
		return (n <= 1)
	} else if alEqual(tag, "BTBL") {
		return ((n == 2) && alTruthy(xao1NameOk(a, 0)) && alTruthy(xao1NameOk(b, 0)))
	} else if alEqual(tag, "EXPORT") {
		return ((n == 4) &&
			alTruthy(xao1NameOk(a, 0)) &&
			alTruthy(xao1NameOk(b, 0)) &&
			alTruthy(xao1NameOk(nth(2, args), 0)) &&
			(parseNonnegDec(nth(3, args), 0, 0, 1000000000000000) >= 0))
	} else if (alEqual(tag, "EFF_ESCAPE") || alEqual(tag, "PURE_IND_CALL")) {
		return ((n == 1) && (alEqual(a, "0") || alEqual(a, "1")))
	} else if (alEqual(tag, "UNIQ_EXPORT") ||
		alEqual(tag, "UNIQ_CHECKED") ||
		alEqual(tag, "CAP_EXPORT") ||
		alEqual(tag, "CAP_CHECKED")) {
		return ((n == 2) &&
			alTruthy(xao1NameOk(a, 0)) &&
			alTruthy(func() any {
				v := parseNonnegDec(b, 0, 0, 1152921504606846975)
				return alAnd(
					(v >= 0),
					func() any {
						return alOr((!(alEqual(tag, "CAP_CHECKED"))), func() any { return xaoCchkMaskOk(v) })
					},
				)
			}()))
	} else {
		return nil
	}
}

// Resolve BTBL/EXPORT cdata fields, using -2 for symbols that will be linked externally.
// local
func xao1RefOffset(name string, sizes map[string]int64) int64 {
	if alTruthy(stringEqAt(name, 0, "@cdata+")) {
		if (alLen(name) == 7) {
			return -1
		} else {
			return parseNonnegDec(name, 7, 0, 268435456)
		}
	} else {
		return alNarrow[int64](alMapGetOr(sizes, alCat("CDATA_DEF:", name), -2))
	}
}

// Key of a directive or definition name that may appear only once, since the linker silently keeps
// the last copy (INIT, flags, any *_DEF symbol, case-folded UNIQ/CAP names); nil when it may repeat.
// local
func xao1OnceKey(tag string, a string) *string {
	if (alEqual(tag, "INIT") || alEqual(tag, "EFF_ESCAPE") || alEqual(tag, "PURE_IND_CALL")) {
		return tag
	} else if (alEqual(tag, "TEXT_DEF") ||
		alEqual(tag, "GDATA_DEF") ||
		alEqual(tag, "CDATA_DEF") ||
		alEqual(tag, "MDATA_DEF")) {
		return alCat("DEF:", a)
	} else if (alEqual(tag, "UNIQ_EXPORT") ||
		alEqual(tag, "UNIQ_CHECKED") ||
		alEqual(tag, "CAP_EXPORT") ||
		alEqual(tag, "CAP_CHECKED")) {
		return alCat(tag, ":", stringDowncase(a))
	} else {
		return nil
	}
}

// Record a once-only key in the scan table.
// local
func xao1Mark(sizes map[string]int64, key *string) map[string]int64 {
	if (key == nil) {
		return sizes
	} else {
		return alNarrow[map[string]int64](alPut(sizes, key, 1))
	}
}

// Check deferred section offset bounds and relocation/architecture consistency.
// local
func xao1BoundsOk(bounds []Xao1Bound, sizes map[string]int64, arch AlSym) bool {
	if (bounds == nil) {
		return true
	} else {
		b := alHead(bounds)
		sec := xao1boundSection(b)
		size := alMapGetOr(sizes, sec, 0)
		ref := xao1boundReference(b)
		off := func() any { if (ref == nil) { return xao1boundOffset(b) }; return xao1RefOffset(ref, sizes) }()
		kind := xao1boundArch(b)
		return (((off == -2) ||
				((off >= 0) &&
					(alWrap((off + xao1boundWidth(b))) <= size) &&
					((size > 0) || alEqual(sec, "TEXT_HEX")))) &&
			((kind == nil) || alEq(kind, arch)) &&
			alTruthy(xao1BoundsOk(alTail(bounds), sizes, arch)))
	}
}

// Compare decoded byte counts to declarations, allowing omitted empty data sections.
// local
func xao1SectionOk(sizes map[string]int64, decl string, hex string) bool {
	return (alMapGetOr(sizes, decl, alMapGetOr(sizes, hex, 0)) == alMapGetOr(sizes, hex, 0))
}

// Scan XAO1 directives through EOF, rejecting any non-whitespace after END.
// local
func scanXao1Lines(raw string, pos int64, id string, arch *AlSym, sizes map[string]int64, bounds []Xao1Bound, done bool, sha string, expected *AlSym) res.Result[XaoInfo, string] {
	n := alLen(raw)
	if (pos >= n) {
		target := func() any { if (arch == nil) { return alSym("x86-64") }; return arch }()
		text := alMapGetOr(sizes, "TEXT_HEX", -1)
		ute := alMapGetOr(sizes, "USER_TEXT_END", 0)
		if (!alTruthy(done)) {
			return res.err("xao1: missing END terminator")
		} else if ((text < 0) ||
			(!(alHas(sizes, "TEXT_LEN"))) ||
			(!(alTruthy(xao1SectionOk(sizes, "TEXT_LEN", "TEXT_HEX")))) ||
			(!(alTruthy(xao1SectionOk(sizes, "GDATA_LEN", "GDATA_HEX")))) ||
			(!(alTruthy(xao1SectionOk(sizes, "MDATA_LEN", "MDATA_HEX")))) ||
			(!(alTruthy(xao1SectionOk(sizes, "CDATA_LEN", "CDATA_HEX"))))) {
			return res.err("xao1: section length mismatch")
		} else if ((ute > text) ||
			(alEq(target, alSym("aarch64")) && ((!((text & 3) == 0)) || (!((ute & 3) == 0))))) {
			return res.err("xao1: invalid text alignment or USER_TEXT_END")
		} else if (!(alTruthy(xao1BoundsOk(bounds, sizes, target)))) {
			return res.err("xao1: invalid section offset")
		} else if ((!(expected == nil)) && (!(alEq(target, expected)))) {
			return res.err("xao1: arch mismatch")
		} else {
			return res.ok(
				makeXaoinfo(
					alSym("xao1"),
					id,
					target,
					0,
					text,
					alMapGetOr(sizes, "GDATA_HEX", 0),
					alMapGetOr(sizes, "CDATA_HEX", 0),
					sha,
					n,
				),
			)
		}
	} else {
		nl := stringFind(raw, "\n", pos)
		end := func() any { if (nl < 0) { return n }; return nl }()
		next := func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }()
		tokens := xaoTokens(raw, pos, end, 6, nil)
		if (tokens == nil) {
			return scanXao1Lines(raw, next, id, arch, sizes, bounds, done, sha, expected)
		} else {
			tag := alHead(tokens)
			args := alTail(tokens)
			argc := alLen(args)
			a := func() any { if (args == nil) { return "" }; return alHead(args) }()
			b := func() any { if (argc < 2) { return "" }; return nth(1, args) }()
			if alTruthy(done) {
				return res.err("xao1: trailing tokens after END")
			} else if (alEqual(tag, "END") && (argc == 0)) {
				return scanXao1Lines(raw, next, id, arch, sizes, bounds, true, sha, expected)
			} else if alEqual(tag, "ARCH") {
				if (alTruthy(arch) || (!(argc == 1))) {
					return res.err("xao1: duplicate or malformed ARCH")
				} else if alEqual(a, "aarch64") {
					return scanXao1Lines(raw, next, id, alSym("aarch64"), sizes, bounds, nil, sha, expected)
				} else if alEqual(a, "x86_64") {
					return scanXao1Lines(raw, next, id, alSym("x86-64"), sizes, bounds, nil, sha, expected)
				} else {
					return res.err("xao1: unknown ARCH (the linker accepts aarch64 or x86_64)")
				}
			} else if (alEqual(tag, "TEXT_LEN") ||
				alEqual(tag, "GDATA_LEN") ||
				alEqual(tag, "CDATA_LEN") ||
				alEqual(tag, "MDATA_LEN") ||
				alEqual(tag, "USER_TEXT_END")) {
				v := parseNonnegDec(a, 0, 0, 268435456)
				if (alHas(sizes, tag) || (!(argc == 1)) || (v < 0)) {
					return res.err(alCat("xao1: duplicate or invalid ", tag))
				} else {
					return scanXao1Lines(raw, next, id, arch, alPut(sizes, tag, v), bounds, nil, sha, expected)
				}
			} else if (alEqual(tag, "TEXT_HEX") ||
				alEqual(tag, "GDATA_HEX") ||
				alEqual(tag, "CDATA_HEX") ||
				alEqual(tag, "MDATA_HEX")) {
				h := alLen(a)
				if (alHas(sizes, tag) ||
					(argc > 1) ||
					(h > 536870912) ||
					(!((h & 1) == 0)) ||
					(!(alTruthy(hexCharsOk(a, 0, h))))) {
					return res.err(alCat("xao1: duplicate or invalid ", tag))
				} else {
					return scanXao1Lines(raw, next, id, arch, alPut(sizes, tag, alShr(h, 1)), bounds, nil, sha, expected)
				}
			} else {
				bound := func() any { if (argc == 2) { return xao1Bound(tag, a, b) }; return nil }()
				once := xao1OnceKey(tag, a)
				if ((!(once == nil)) && alHas(sizes, once)) {
					return res.err(alCat("xao1: duplicate ", tag, " ", a))
				} else if alTruthy(bound) {
					table := func() any { if alEqual(tag, "CDATA_DEF") { return alPut(sizes, alCat("CDATA_DEF:", a), xao1boundOffset(bound)) }; return sizes }()
					return scanXao1Lines(
						raw,
						next,
						id,
						arch,
						xao1Mark(table, once),
						alCons(bound, bounds),
						nil,
						sha,
						expected,
					)
				} else if alTruthy(xao1MetadataOk(tag, argc, a, b, args)) {
					export := alEqual(tag, "EXPORT")
					checked := func() any {
						if (alTruthy(export) || alEqual(tag, "BTBL")) {
							return alCons(makeXao1bound(
								"CDATA_HEX",
								0,
								16,
								nil,
								func() any { if alTruthy(export) { return b }; return a }(),
							), alCons(makeXao1bound(
								"CDATA_HEX",
								0,
								func() any { if alTruthy(export) { return 8 }; return 1 }(),
								nil,
								func() any { if alTruthy(export) { return nth(2, args) }; return b }(),
							), bounds))
						} else {
							return bounds
						}
					}()
					return scanXao1Lines(raw, next, id, arch, xao1Mark(sizes, once), checked, nil, sha, expected)
				} else {
					return res.err(alCat("xao1: unknown or malformed directive ", tag))
				}
			}
		}
	}
}

// Validate an XAO1 manifest without decoding or loading executable sections.
// local
func validateXao1Bytes(raw string, sha string, expectedArch *AlSym) res.Result[XaoInfo, string] {
	nl := stringFind(raw, "\n", 0)
	header := func() any { if (nl < 0) { return nil }; return xaoTokens(raw, 0, nl, 3, nil) }()
	var sizes map[string]int64 = map[any]any{}
	if ((alLen(header) == 2) && alEqual(alHead(header), "XAO1")) {
		return scanXao1Lines(raw, alWrap((nl + 1)), nth(1, header), nil, sizes, nil, nil, sha, expectedArch)
	} else {
		return res.err("xao1: malformed header")
	}
}

// Verify an XAO manifest against a required SHA-256 digest and optional target architecture.
func reloadValidateXaoBytes(raw string, expectedSha256 *string, expectedArch *AlSym) res.Result[XaoInfo, string] {
	if ((expectedSha256 == nil) || (alLen(expectedSha256) == 0)) {
		return res.err("xao: expected sha256 is required")
	} else {
		actualSha := reloadSha256Hex(raw)
		if (!(alEqual(actualSha, expectedSha256))) {
			return res.err("xao: sha256 mismatch")
		} else if alTruthy(stringEqAt(raw, 0, "XAO7")) {
			return validateXao7Bytes(raw, actualSha, expectedArch)
		} else if alTruthy(stringEqAt(raw, 0, "XAO1")) {
			return validateXao1Bytes(raw, actualSha, expectedArch)
		} else {
			return res.err("xao: unrecognized magic (expected XAO7 or XAO1)")
		}
	}
}

// Verify a regular file below the 64 MiB cap. Use a stable path in a trusted directory:
// the ACR filesystem API cannot atomically open, stat and bound a read on one descriptor.
// !caps: (!fs-ro !try)
func reloadValidateXaoFile(path string, expectedSha256 *string, expectedArch *AlSym) res.Result[XaoInfo, string] {
	if ((expectedSha256 == nil) || (alLen(expectedSha256) == 0)) {
		return res.err("xao: expected sha256 is required")
	} else {
		r := xaTry(
			func() *string {
				st := sysStat(path)
				if ((!(st == nil)) &&
					((nth(2, st) & 61440) == 32768) &&
					(alHead(st) > 0) &&
					(alHead(st) <= 67108864)) {
					return readFile(path)
				} else {
					panic("non-exhaustive")
				}
			},
		)
		if (vecp(r) &&
			alEq(alAt(r, 0), alSym("ok")) &&
			stringp(alAt(r, 1)) &&
			(alLen(alAt(r, 1)) <= 67108864)) {
			return reloadValidateXaoBytes(alAt(r, 1), expectedSha256, expectedArch)
		} else {
			return res.err(alCat("xao: expected a readable regular file of 1 to 67108864 bytes: ", path))
		}
	}
}

// Build a minimal valid XAO7 binary object with the given obj-id, arch, and section bytes.
func reloadBuildXao7Bytes(objId string, arch AlSym, textBytes string, gdataBytes string, cdataBytes string) string {
	flags := func() any { if alEq(arch, alSym("aarch64")) { return 16 }; return 0 }()
	return bytesConcat(
		[]any{
			"XAO7",
			bytesU32(flags),
			bytesU32(alLen(objId)),
			bytesU32(0),
			bytesU32(alLen(textBytes)),
			bytesU32(alLen(gdataBytes)),
			bytesU32(0),
			bytesU32(alLen(cdataBytes)),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(0),
			bytesU32(4294967295),
			objId,
			textBytes,
			gdataBytes,
			cdataBytes,
		},
	)
}

// Descriptor for one versioned actor behavior module supporting hot upgrade and rollback.
// The !e parameter publishes the behavior callbacks' capabilities, so the whole reload path
// invokes them through statically checked calls instead of dynamic dispatch.
type VersionSpecE[S any, Q any, R any, K any, X any] struct {
	Version AlSym
	HandleCall func(S, Q) struct{ Head S; Tail R }
	HandleCast func(S, K) S
	CodeChange func(AlSym, S, X) res.Result[S, string]
	RollbackFn *func(AlSym, AlSym, S) S
	HealthCheck *func(S) res.Result[bool, string]
	Metadata map[AlSym]string
	XaoInfo *XaoInfo
}

func makeVersionspece[S any, Q any, R any, K any, X any](version AlSym, handleCall func(S, Q) struct{ Head S; Tail R }, handleCast func(S, K) S, codeChange func(AlSym, S, X) res.Result[S, string], rollbackFn *func(AlSym, AlSym, S) S, healthCheck *func(S) res.Result[bool, string], metadata map[AlSym]string, xaoInfo *XaoInfo) VersionSpecE[S, Q, R, K, X] {
	return VersionSpecE[S, Q, R, K, X]{Version: version, HandleCall: handleCall, HandleCast: handleCast, CodeChange: codeChange, RollbackFn: rollbackFn, HealthCheck: healthCheck, Metadata: metadata, XaoInfo: xaoInfo}
}

// Backwards-compatible 5-parameter spelling of a spec whose callbacks publish no effects:
// only this instantiation pays for dynamic invocation.
type VersionSpec[S any, Q any, R any, K any, X any] = VersionSpecE[S, Q, R, K, X]

// Stable accessor name for the version symbol at any effect instantiation. Reading a field runs no
// callback, so it stays pure like the pre-port struct accessor (a !dyn spec must not demand !dyn here).
// !caps: !e
func versionspecVersion[S any, Q any, R any, K any, X any](spec VersionSpecE[S, Q, R, K, X]) AlSym {
	return versionspeceVersion(spec)
}

// Stable, pure accessor name for the release metadata at any effect instantiation.
// !caps: !e
func versionspecMetadata[S any, Q any, R any, K any, X any](spec VersionSpecE[S, Q, R, K, X]) map[AlSym]string {
	return versionspeceMetadata(spec)
}

// Stable, pure accessor name for the attached artifact record at any effect instantiation.
// !caps: !e
func versionspecXaoInfo[S any, Q any, R any, K any, X any](spec VersionSpecE[S, Q, R, K, X]) *XaoInfo {
	return versionspeceXaoInfo(spec)
}

// Convenience constructor for a VersionSpecE without an attached XAO artifact.
// !caps: !e
func makeVersionSpec[S any, Q any, R any, K any, X any](version AlSym, handleCall func(S, Q) struct{ Head S; Tail R }, handleCast func(S, K) S, codeChange func(AlSym, S, X) res.Result[S, string], rollbackFn *func(AlSym, AlSym, S) S, healthCheck *func(S) res.Result[bool, string], metadata map[AlSym]string) VersionSpecE[S, Q, R, K, X] {
	return makeVersionspece(
		version,
		handleCall,
		handleCast,
		codeChange,
		rollbackFn,
		healthCheck,
		metadata,
		nil,
	)
}

// Structured audit record capturing every registry and lifecycle reload transition.
type ReloadAuditEntry struct {
	Seq int64
	TimestampNs int64
	Action AlSym
	FromVsn *AlSym
	ToVsn AlSym
	Outcome AlSym
	Detail string
}

func makeReloadauditentry(seq int64, timestampNs int64, action AlSym, fromVsn *AlSym, toVsn AlSym, outcome AlSym, detail string) ReloadAuditEntry {
	return ReloadAuditEntry{Seq: seq, TimestampNs: timestampNs, Action: action, FromVsn: fromVsn, ToVsn: toVsn, Outcome: outcome, Detail: detail}
}

// Point-in-time status snapshot returned by reload-status.
type ReloadStatus struct {
	Version AlSym
	Suspended bool
	QueuedCount int64
	UpgradeCount int64
	DowngradeCount int64
	RollbackCount int64
	CanaryActive bool
	LastError string
	ShadowDivergences int64
}

func makeReloadstatus(version AlSym, suspended bool, queuedCount int64, upgradeCount int64, downgradeCount int64, rollbackCount int64, canaryActive bool, lastError string, shadowDivergences int64) ReloadStatus {
	return ReloadStatus{Version: version, Suspended: suspended, QueuedCount: queuedCount, UpgradeCount: upgradeCount, DowngradeCount: downgradeCount, RollbackCount: rollbackCount, CanaryActive: canaryActive, LastError: lastError, ShadowDivergences: shadowDivergences}
}

// Per-worker result in input order, including unconfirmed status/restore/resume.
type FleetWorkerOutcome struct {
	Version *AlSym
	Upgrade AlSym
	Rollback AlSym
	Resume AlSym
	Error string
}

func makeFleetworkeroutcome(version *AlSym, upgrade AlSym, rollback AlSym, resume AlSym, error string) FleetWorkerOutcome {
	return FleetWorkerOutcome{Version: version, Upgrade: upgrade, Rollback: rollback, Resume: resume, Error: error}
}

// Summary returned by reload-fleet-upgrade after a canary or atomic fleet rollout.
type FleetUpgradeReport struct {
	Strategy AlSym
	TargetVsn AlSym
	UpgradedCount int64
	RolledBackCount int64
	Committed bool
	Completed bool
	Error string
	Workers []FleetWorkerOutcome
}

func makeFleetupgradereport(strategy AlSym, targetVsn AlSym, upgradedCount int64, rolledBackCount int64, committed bool, completed bool, error string, workers []FleetWorkerOutcome) FleetUpgradeReport {
	return FleetUpgradeReport{Strategy: strategy, TargetVsn: targetVsn, UpgradedCount: upgradedCount, RolledBackCount: rolledBackCount, Committed: committed, Completed: completed, Error: error, Workers: workers}
}

// Format a caught xa-try error vector into a human-readable error string.
// local
func tryErrStr[A any](r A) string {
	if (vecp(r) && (alLen(r) >= 2)) {
		payload := alVecRef(r, 1)
		if stringp(payload) {
			return payload
		} else {
			return formatSexp(payload)
		}
	} else {
		return "unknown exception"
	}
}

// Correlated replies use a one-shot inbox for each public operation.
type ReloadSrvReply[R any] interface {
	isReloadSrvReply()
}

type SrvCallReply[R any] struct {
	Ref int64
	Val R
}

func (SrvCallReply[R]) isReloadSrvReply() {}

type SrvCallFailed[R any] struct {
	Ref int64
	Reason string
}

func (SrvCallFailed[R]) isReloadSrvReply() {}

type SrvUpgradeReply[R any] struct {
	Ref int64
	Res res.Result[AlSym, string]
}

func (SrvUpgradeReply[R]) isReloadSrvReply() {}

type SrvBoolReply[R any] struct {
	Ref int64
	Ok bool
}

func (SrvBoolReply[R]) isReloadSrvReply() {}

type SrvStatusReply[R any] struct {
	Ref int64
	Status ReloadStatus
}

func (SrvStatusReply[R]) isReloadSrvReply() {}

type SrvRestored[R any] struct {
	Ref int64
	Outcome AlSym
}

func (SrvRestored[R]) isReloadSrvReply() {}

type SrvStopped[R any] struct {
	Ref int64
}

func (SrvStopped[R]) isReloadSrvReply() {}

type SrvRpcDone[R any] struct {
	Proxy AlPid[AlSym]
	Reply *ReloadSrvReply[R]
}

func (SrvRpcDone[R]) isReloadSrvReply() {}

// A worker returns exactly one typed value or a failure before exiting. WorkRefused is produced
// only by the server itself, when an operation could not be forwarded and no user code ran.
type WorkValue[S any, R any] interface {
	isWorkValue()
}

type WorkCall[S any, R any] struct {
	State S
	Reply R
}

func (WorkCall[S, R]) isWorkValue() {}

type WorkState[S any, R any] struct {
	State S
}

func (WorkState[S, R]) isWorkValue() {}

type WorkHealth[S any, R any] struct{}

func (WorkHealth[S, R]) isWorkValue() {}

type WorkRefused[S any, R any] struct {
	Reason string
}

func (WorkRefused[S, R]) isWorkValue() {}

// Mailbox commands carry absolute monotonic deadlines on mutations that can arrive late.
type ReloadSrvMsg[S any, Q any, R any, K any, X any] interface {
	isReloadSrvMsg()
}

type SrvCall[S any, Q any, R any, K any, X any] struct {
	Ref int64
	From AlPid[ReloadSrvReply[R]]
	Req Q
}

func (SrvCall[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvCast[S any, Q any, R any, K any, X any] struct {
	Msg K
}

func (SrvCast[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvUpgrade[S any, Q any, R any, K any, X any] struct {
	Ref int64
	From AlPid[ReloadSrvReply[R]]
	TargetVsn AlSym
	Extra X
	Deadline int64
	CanaryMs int64
	Owner *AlPid[AlSym]
	Downgrade bool
}

func (SrvUpgrade[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvSuspend[S any, Q any, R any, K any, X any] struct {
	Ref int64
	From AlPid[ReloadSrvReply[R]]
	Deadline int64
	Lease int64
	Owner *AlPid[AlSym]
	Hold bool
}

func (SrvSuspend[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvResume[S any, Q any, R any, K any, X any] struct {
	Ref int64
	From AlPid[ReloadSrvReply[R]]
	Owner *AlPid[AlSym]
	Commit bool
}

func (SrvResume[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvRestoreSnapshot[S any, Q any, R any, K any, X any] struct {
	Ref int64
	From AlPid[ReloadSrvReply[R]]
	Owner AlPid[AlSym]
}

func (SrvRestoreSnapshot[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvGetStatus[S any, Q any, R any, K any, X any] struct {
	Ref int64
	From AlPid[ReloadSrvReply[R]]
}

func (SrvGetStatus[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvGetFleetStatus[S any, Q any, R any, K any, X any] struct {
	Ref int64
	From AlPid[ReloadSrvReply[R]]
	Owner AlPid[AlSym]
}

func (SrvGetFleetStatus[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvStop[S any, Q any, R any, K any, X any] struct {
	Ref int64
	From AlPid[ReloadSrvReply[R]]
}

func (SrvStop[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvDrain[S any, Q any, R any, K any, X any] struct{}

func (SrvDrain[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvWorkStarted[S any, Q any, R any, K any, X any] struct {
	Ref int64
	Worker AlPid[AlSym]
}

func (SrvWorkStarted[S, Q, R, K, X]) isReloadSrvMsg() {}

type SrvWorkDone[S any, Q any, R any, K any, X any] struct {
	Ref int64
	Outcome res.Result[WorkValue[S, R], string]
}

func (SrvWorkDone[S, Q, R, K, X]) isReloadSrvMsg() {}

// Typed address for servers carrying the same behavior schema.
type ReloadSrvPid[S any, Q any, R any, K any, X any] = AlPid[ReloadSrvMsg[S, Q, R, K, X]]

// Serializable behavior invocation, executed only inside an isolated worker.
type WorkOp[S any, Q any, K any, X any] interface {
	isWorkOp()
}

type DoCall[S any, Q any, K any, X any] struct {
	State S
	Req Q
}

func (DoCall[S, Q, K, X]) isWorkOp() {}

type DoCast[S any, Q any, K any, X any] struct {
	State S
	Msg K
}

func (DoCast[S, Q, K, X]) isWorkOp() {}

type DoChange[S any, Q any, K any, X any] struct {
	OldVsn AlSym
	State S
	Extra X
}

func (DoChange[S, Q, K, X]) isWorkOp() {}

type DoHealth[S any, Q any, K any, X any] struct {
	State S
}

func (DoHealth[S, Q, K, X]) isWorkOp() {}

type DoRollback[S any, Q any, K any, X any] struct {
	FailedVsn AlSym
	OldVsn AlSym
	LiveState S
}

func (DoRollback[S, Q, K, X]) isWorkOp() {}

// A module actor owns the closures but never executes application code itself.
type ModActorMsg[S any, Q any, R any, K any, X any] interface {
	isModActorMsg()
}

type ModWork[S any, Q any, R any, K any, X any] struct {
	Ref int64
	ReplyTo ReloadSrvPid[S, Q, R, K, X]
	Deadline int64
	Op WorkOp[S, Q, K, X]
}

func (ModWork[S, Q, R, K, X]) isModActorMsg() {}

type ModStop[S any, Q any, R any, K any, X any] struct{}

func (ModStop[S, Q, R, K, X]) isModActorMsg() {}

// Typed address for the dispatch-only module actor.
type ModActorPid[S any, Q any, R any, K any, X any] = AlPid[ModActorMsg[S, Q, R, K, X]]

// Serializable registry entry referencing a stable behavior module actor.
type RegModEntry[S any, Q any, R any, K any, X any] struct {
	Version AlSym
	ModPid ModActorPid[S, Q, R, K, X]
	Metadata map[AlSym]string
	XaoInfo *XaoInfo
}

func makeRegmodentry[S any, Q any, R any, K any, X any](version AlSym, modPid ModActorPid[S, Q, R, K, X], metadata map[AlSym]string, xaoInfo *XaoInfo) RegModEntry[S, Q, R, K, X] {
	return RegModEntry[S, Q, R, K, X]{Version: version, ModPid: modPid, Metadata: metadata, XaoInfo: xaoInfo}
}

// Round up the remaining budget so a positive sub-millisecond budget is not lost.
// local
// !caps: !io
func remainingMs(deadline int64) int64 {
	left := alWrap((deadline - acrMonotonicNs()))
	if (left <= 0) {
		return 0
	} else {
		return alWrap((1 + alDiv(alWrap((left - 1)), 1000000)))
	}
}

// Clamp public budgets before converting to nanoseconds to avoid integer wraparound.
// local
func boundedMs(ms int64, fallback int64) int64 {
	if (ms < 0) {
		return fallback
	} else if (ms > 86400000) {
		return 86400000
	} else {
		return ms
	}
}

// Convert a bounded millisecond budget into an absolute monotonic deadline.
// local
// !caps: !io
func deadlineIn(ms int64) int64 {
	return alWrap((acrMonotonicNs() + alWrap((ms * 1000000))))
}

// Runtime hook for CLOCK_MONOTONIC; the ACR pass replaces this non-inlined stub.
// local
// !caps: !io
func __acr_rt_monotonic_ns(unused int64) int64 {
	return alWrap((sysTimeNs() + unused))
}

// Use the same monotonic clock as ACR timers, not the audit timestamp clock.
// local
// !caps: !io
func acrMonotonicNs() int64 {
	return __acr_rt_monotonic_ns(0)
}

// Interpret an invocation inside the worker's exception boundary. The spec's !e instantiation
// publishes exactly what the behavior callbacks may do, so every call here is statically checked
// and the module composes with programs holding escaping effectful closures.
// local
// !caps: !e
func runWork[S any, Q any, R any, K any, X any](spec VersionSpecE[S, Q, R, K, X], op WorkOp[S, Q, K, X]) res.Result[WorkValue[S, R], string] {
	__xar_m := op
	if __xar_v, ok := __xar_m.(DoCall[S, Q, K, X]); ok {
		st := __xar_v.State
		_ = st
		req := __xar_v.Req
		_ = req
		p := versionspeceHandleCall(spec)(st, req)
		return res.ok(WorkCall{State: alHead(p), Reply: alTail(p)})
	}
	if __xar_v, ok := __xar_m.(DoCast[S, Q, K, X]); ok {
		st := __xar_v.State
		_ = st
		msg := __xar_v.Msg
		_ = msg
		return res.ok(WorkState{State: versionspeceHandleCast(spec)(st, msg)})
	}
	if __xar_v, ok := __xar_m.(DoChange[S, Q, K, X]); ok {
		vsn := __xar_v.OldVsn
		_ = vsn
		st := __xar_v.State
		_ = st
		extra := __xar_v.Extra
		_ = extra
		_ = versionspeceCodeChange(spec)(vsn, st, extra)
		if false {
			return res.ok(WorkState{State: migrated})
		}
		if false {
			return res.err(e)
		}
		panic("non-exhaustive")
	}
	if __xar_v, ok := __xar_m.(DoHealth[S, Q, K, X]); ok {
		st := __xar_v.State
		_ = st
		check := versionspeceHealthCheck(spec)
		if (check == nil) {
			return res.ok(WorkHealth{})
		} else {
			_ = check(st)
			if false {
				if alTruthy(ok) {
					return res.ok(WorkHealth{})
				} else {
					return res.err("health-check returned false")
				}
			}
			if false {
				return res.err(e)
			}
			panic("non-exhaustive")
		}
	}
	if __xar_v, ok := __xar_m.(DoRollback[S, Q, K, X]); ok {
		failed := __xar_v.FailedVsn
		_ = failed
		old := __xar_v.OldVsn
		_ = old
		live := __xar_v.LiveState
		_ = live
		hook := versionspeceRollbackFn(spec)
		if (hook == nil) {
			return res.err("no rollback hook")
		} else {
			return res.ok(WorkState{State: hook(failed, old, live)})
		}
	}
	panic("non-exhaustive")
}

// Run the operation once the server sent 'run, unless its exit was already queued, and report back.
// local
// !caps: (!io !actors !try !e)
func workRun[S any, Q any, R any, K any, X any](spec VersionSpecE[S, Q, R, K, X], op WorkOp[S, Q, K, X], to_2 ReloadSrvPid[S, Q, R, K, X], ref int64, deadline int64) AlSym {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		if (remainingMs(deadline) > 0) {
			tr := xaTry(
				func() any {
					return runWork(spec, op)
				},
			)
			send(
				to_2,
				SrvWorkDone{Ref: ref, Outcome: func() any { if alEq(alAt(tr, 0), alSym("ok")) { return alAt(tr, 1) }; return res.err(tryErrStr(tr)) }()},
			)
		}
		return alSym("done")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("exit")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			if alEqual(p, to_2) {
				return alSym("dead")
			}
		}
		panic("non-exhaustive")
	}
}

// Park until the server has the pid and monitors it; late workers never enter user code. The worker
// links the server before parking, trapping exits only while parked, so a server that is already dead
// (noproc) or dies before sending 'run ends it at once instead of leaving it parked until the deadline;
// once running, the untrapped link kills it with its server.
// local
// !caps: (!io !actors !try !e)
func workLoop[S any, Q any, R any, K any, X any](spec VersionSpecE[S, Q, R, K, X], op WorkOp[S, Q, K, X], to_2 ReloadSrvPid[S, Q, R, K, X], ref int64, deadline int64) AlSym {
	sup.trapExit(true)
	sup.link(to_2)
	__xar_msg := alRecvTimeout(remainingMs(deadline)) // recv-match
	if __xar_msg == nil {
		return alSym("expired")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (__xar_m == alSym("run")) {
			sup.trapExit(nil)
			return workRun(spec, op, to_2, ref, deadline)
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("exit")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			if alEqual(p, to_2) {
				return alSym("dead")
			}
		}
		panic("non-exhaustive")
	}
}

// Spawn one parked worker and announce it, killing it when the announcement raises (a dead server is
// caught by the worker's own link); a failed spawn or send never escapes, since every server of this
// version shares the dispatcher.
// local
// !caps: (!io !actors !try !e)
func modDispatch[S any, Q any, R any, K any, X any](spec VersionSpecE[S, Q, R, K, X], op WorkOp[S, Q, K, X], to_2 ReloadSrvPid[S, Q, R, K, X], ref int64, deadline int64) bool {
	r := xaTry(
		func() bool {
			var worker AlPid[AlSym] = spawn(
				func() any {
					return workLoop(spec, op, to_2, ref, deadline)
				},
				nil,
			)
			if alTruthy(srvSend(to_2, SrvWorkStarted{Ref: ref, Worker: worker})) {
				return true
			} else {
				return sup.exitActor(worker, alSym("kill"))
			}
		},
	)
	return (vecp(r) && alEq(alAt(r, 0), alSym("ok")))
}

// Dispatch without invoking user code or waiting for another server's worker.
// local
// !caps: (!io !actors !try !e)
func modActorLoop[S any, Q any, R any, K any, X any](spec VersionSpecE[S, Q, R, K, X]) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(ModWork); ok {
		ref := __xar_v.Ref
		_ = ref
		to_2 := __xar_v.ReplyTo
		_ = to_2
		deadline := __xar_v.Deadline
		_ = deadline
		op := __xar_v.Op
		_ = op
		if (remainingMs(deadline) > 0) {
			modDispatch(spec, op, to_2, ref, deadline)
		}
		return modActorLoop(spec)
	}
	if _, ok := __xar_msg.(ModStop); ok {
		return alSym("stopped")
	}
	return modActorLoop(spec)
}

// Startup handshake from a newly spawned module actor after trap-exit is armed.
type ModActorReady[S any, Q any, R any, K any, X any] interface {
	isModActorReady()
}

type ModReadyAck[S any, Q any, R any, K any, X any] struct {
	Who ModActorPid[S, Q, R, K, X]
}

func (ModReadyAck[S, Q, R, K, X]) isModActorReady() {}

// Spawn a dispatch-only actor encapsulating a registered version's compiled functions. It traps exits:
// servers link it while they dispatch, and a server killed mid-dispatch must not take the shared
// dispatcher (and with it every other server on the version) down; the exit notices are discarded.
// Waits for ModReadyAck so no server can link and kill the dispatcher before trap-exit is armed.
// local
// !caps: (!io !actors !try !e)
func spawnModActor[S any, Q any, R any, K any, X any](spec VersionSpecE[S, Q, R, K, X]) ModActorPid[S, Q, R, K, X] {
	var caller AlPid[ModActorReady[S, Q, R, K, X]] = self()
	mp := spawn(
		func() any {
			sup.trapExit(true)
			{
				var me ModActorPid[S, Q, R, K, X] = self()
				send(caller, ModReadyAck{Who: me})
			}
			return modActorLoop(spec)
		},
		nil,
	)
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return mp
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(ModReadyAck); ok {
			who := __xar_v.Who
			_ = who
			if alEqual(who, mp) {
				return mp
			}
		}
		panic("non-exhaustive")
	}
}

// Synchronous request protocol for the versioned code registry GenServer.
type ReloadRegReq[S any, Q any, R any, K any, X any] interface {
	isReloadRegReq()
}

type RegRegister[S any, Q any, R any, K any, X any] struct {
	Entry RegModEntry[S, Q, R, K, X]
	Action AlSym
	Detail string
}

func (RegRegister[S, Q, R, K, X]) isReloadRegReq() {}

type RegGetEntry[S any, Q any, R any, K any, X any] struct {
	Vsn AlSym
}

func (RegGetEntry[S, Q, R, K, X]) isReloadRegReq() {}

type RegSetCurrent[S any, Q any, R any, K any, X any] struct {
	Vsn AlSym
	Deadline int64
}

func (RegSetCurrent[S, Q, R, K, X]) isReloadRegReq() {}

type RegCommitFleet[S any, Q any, R any, K any, X any] struct {
	Owner AlPid[AlSym]
	Vsn AlSym
	Deadline int64
}

func (RegCommitFleet[S, Q, R, K, X]) isReloadRegReq() {}

type RegFleetCommitted[S any, Q any, R any, K any, X any] struct {
	Owner AlPid[AlSym]
}

func (RegFleetCommitted[S, Q, R, K, X]) isReloadRegReq() {}

type RegForgetFleet[S any, Q any, R any, K any, X any] struct {
	Owner AlPid[AlSym]
}

func (RegForgetFleet[S, Q, R, K, X]) isReloadRegReq() {}

type RegGetCurrent[S any, Q any, R any, K any, X any] struct{}

func (RegGetCurrent[S, Q, R, K, X]) isReloadRegReq() {}

type RegRecordAudit[S any, Q any, R any, K any, X any] struct {
	Action AlSym
	FromVsn *AlSym
	ToVsn AlSym
	Outcome AlSym
	Detail string
}

func (RegRecordAudit[S, Q, R, K, X]) isReloadRegReq() {}

type RegGetHistory[S any, Q any, R any, K any, X any] struct{}

func (RegGetHistory[S, Q, R, K, X]) isReloadRegReq() {}

type RegShutdownMods[S any, Q any, R any, K any, X any] struct{}

func (RegShutdownMods[S, Q, R, K, X]) isReloadRegReq() {}

// Synchronous reply protocol returned by the versioned code registry GenServer.
type ReloadRegResp[S any, Q any, R any, K any, X any] interface {
	isReloadRegResp()
}

type RegOk[S any, Q any, R any, K any, X any] struct {
	Vsn AlSym
}

func (RegOk[S, Q, R, K, X]) isReloadRegResp() {}

type RegErr[S any, Q any, R any, K any, X any] struct {
	Reason string
}

func (RegErr[S, Q, R, K, X]) isReloadRegResp() {}

type RegEntry[S any, Q any, R any, K any, X any] struct {
	Entry *RegModEntry[S, Q, R, K, X]
}

func (RegEntry[S, Q, R, K, X]) isReloadRegResp() {}

type RegCurrent[S any, Q any, R any, K any, X any] struct {
	Vsn *AlSym
}

func (RegCurrent[S, Q, R, K, X]) isReloadRegResp() {}

type RegHistory[S any, Q any, R any, K any, X any] struct {
	Entries []ReloadAuditEntry
}

func (RegHistory[S, Q, R, K, X]) isReloadRegResp() {}

// Typed pid alias for a versioned code registry actor.
type ReloadRegPid[S any, Q any, R any, K any, X any] = AlPid[otp.Genmsg[ReloadRegReq[S, Q, R, K, X], ReloadRegResp[S, Q, R, K, X], ReloadRegReq[S, Q, R, K, X]]]

// Internal state maintained by the versioned code registry GenServer.
type RegState[S any, Q any, R any, K any, X any] struct {
	Entries map[AlSym]RegModEntry[S, Q, R, K, X]
	Current *AlSym
	HistoryRev []ReloadAuditEntry
	NextSeq int64
	Committed []AlPid[AlSym]
}

func makeRegstate[S any, Q any, R any, K any, X any](entries map[AlSym]RegModEntry[S, Q, R, K, X], current *AlSym, historyRev []ReloadAuditEntry, nextSeq int64, committed []AlPid[AlSym]) RegState[S, Q, R, K, X] {
	return RegState[S, Q, R, K, X]{Entries: entries, Current: current, HistoryRev: historyRev, NextSeq: nextSeq, Committed: committed}
}

// Emit a synchronous registry gen-call extracting one ReloadRegResp variant, returning default on nil/other.
// macro
func regRpc(reg any, msgForm any, timeoutExpr any, default_ any, pat any, expr any) any {
	return []any{
		alSym("let"),
		[]any{[]any{alSym("__resp"), []any{alSym("otp/gen-call"), reg, msgForm, timeoutExpr}}},
		[]any{
			alSym("if"),
			[]any{alSym("null"), alSym("__resp")},
			default_,
			[]any{alSym("match"), alSym("__resp"), []any{pat, expr}, []any{alSym("_"), default_}},
		},
	}
}

// Append a timestamped audit entry to the registry state.
// local
// !caps: !io
func regAppendAudit[S any, Q any, R any, K any, X any](st RegState[S, Q, R, K, X], action AlSym, fromVsn *AlSym, toVsn AlSym, outcome AlSym, detail string) RegState[S, Q, R, K, X] {
	seq := regstateNextSeq(st)
	entry := makeReloadauditentry(seq, sysTimeNs(), action, fromVsn, toVsn, outcome, detail)
	return makeRegstate(
		regstateEntries(st),
		regstateCurrent(st),
		alCons(entry, regstateHistoryRev(st)),
		alWrap((seq + 1)),
		regstateCommitted(st),
	)
}

// Stop all behavior module actors registered in entries.
// local
// !caps: !actors
func regStopModsLoop[S any, Q any, R any, K any, X any](ks []AlSym, entries map[AlSym]RegModEntry[S, Q, R, K, X]) bool {
	if (ks == nil) {
		return true
	} else {
		ent := alMapGetOr(entries, alHead(ks), nil)
		if (!(ent == nil)) {
			send(regmodentryModPid(ent), ModStop{})
		}
		return regStopModsLoop(alTail(ks), entries)
	}
}

// Handle synchronous registry requests inside the acr_otp GenServer loop.
// local
// !caps: (!io !actors)
func regHandleCall[S any, Q any, R any, K any, X any](st RegState[S, Q, R, K, X], req ReloadRegReq[S, Q, R, K, X]) struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] } {
	__xar_m := req
	if __xar_v, ok := __xar_m.(RegRegister[S, Q, R, K, X]); ok {
		entry := __xar_v.Entry
		_ = entry
		action := __xar_v.Action
		_ = action
		detail := __xar_v.Detail
		_ = detail
		vsn := regmodentryVersion(entry)
		if alHas(regstateEntries(st), vsn) {
			return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: st, Tail: RegErr{Reason: "reload: version already registered"}}
		} else {
			entries := alPut(regstateEntries(st), vsn, entry)
			cur := func() any { if (regstateCurrent(st) == nil) { return vsn }; return regstateCurrent(st) }()
			next := makeRegstate(entries, cur, regstateHistoryRev(st), regstateNextSeq(st), regstateCommitted(st))
			return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: regAppendAudit(next, action, regstateCurrent(st), vsn, alSym("ok"), detail), Tail: RegOk{Vsn: vsn}}
		}
	}
	if __xar_v, ok := __xar_m.(RegGetEntry[S, Q, R, K, X]); ok {
		vsn := __xar_v.Vsn
		_ = vsn
		return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: st, Tail: RegEntry{Entry: alMapGetOr(regstateEntries(st), vsn, nil)}}
	}
	if __xar_v, ok := __xar_m.(RegSetCurrent[S, Q, R, K, X]); ok {
		vsn := __xar_v.Vsn
		_ = vsn
		deadline := __xar_v.Deadline
		_ = deadline
		return regPublish(st, vsn, deadline, regstateCommitted(st))
	}
	if __xar_v, ok := __xar_m.(RegCommitFleet[S, Q, R, K, X]); ok {
		owner := __xar_v.Owner
		_ = owner
		vsn := __xar_v.Vsn
		_ = vsn
		deadline := __xar_v.Deadline
		_ = deadline
		return regPublish(st, vsn, deadline, alCons(owner, regstateCommitted(st)))
	}
	if __xar_v, ok := __xar_m.(RegFleetCommitted[S, Q, R, K, X]); ok {
		owner := __xar_v.Owner
		_ = owner
		return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: st, Tail: func() any { if alTruthy(member(owner, regstateCommitted(st))) { return RegOk{Vsn: alSym("committed")} }; return RegErr{Reason: "not committed"} }()}
	}
	if __xar_v, ok := __xar_m.(RegForgetFleet[S, Q, R, K, X]); ok {
		owner := __xar_v.Owner
		_ = owner
		return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: makeRegstate(
			regstateEntries(st),
			regstateCurrent(st),
			regstateHistoryRev(st),
			regstateNextSeq(st),
			forgetFleet(regstateCommitted(st), owner, nil),
		), Tail: RegOk{Vsn: alSym("forgotten")}}
	}
	if _, ok := __xar_m.(RegGetCurrent[S, Q, R, K, X]); ok {
		return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: st, Tail: RegCurrent{Vsn: regstateCurrent(st)}}
	}
	if __xar_v, ok := __xar_m.(RegRecordAudit[S, Q, R, K, X]); ok {
		action := __xar_v.Action
		_ = action
		fromVsn := __xar_v.FromVsn
		_ = fromVsn
		toVsn := __xar_v.ToVsn
		_ = toVsn
		outcome := __xar_v.Outcome
		_ = outcome
		detail := __xar_v.Detail
		_ = detail
		st2 := regAppendAudit(st, action, fromVsn, toVsn, outcome, detail)
		return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: st2, Tail: RegOk{Vsn: toVsn}}
	}
	if _, ok := __xar_m.(RegGetHistory[S, Q, R, K, X]); ok {
		return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: st, Tail: RegHistory{Entries: reverse(regstateHistoryRev(st))}}
	}
	if _, ok := __xar_m.(RegShutdownMods[S, Q, R, K, X]); ok {
		regStopModsLoop(mapKeys(regstateEntries(st)), regstateEntries(st))
		return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: st, Tail: RegOk{Vsn: alSym("stopped")}}
	}
	panic("non-exhaustive")
}

// Remove a resolved fleet decision after all of its workers acknowledged release.
// local
func forgetFleet(xs []AlPid[AlSym], owner AlPid[AlSym], rev []AlPid[AlSym]) []AlPid[AlSym] {
	if (xs == nil) {
		return reverse(rev)
	} else if alEqual(alHead(xs), owner) {
		return append(reverse(rev), alTail(xs))
	} else {
		return forgetFleet(alTail(xs), owner, alCons(alHead(xs), rev))
	}
}

// Publish only a registered version before the request deadline.
// local
// !caps: !io
func regPublish[S any, Q any, R any, K any, X any](st RegState[S, Q, R, K, X], vsn AlSym, deadline int64, owners []AlPid[AlSym]) struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] } {
	if ((deadline > 0) && (remainingMs(deadline) == 0)) {
		return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: st, Tail: RegErr{Reason: "registry deadline expired"}}
	} else if (!(alHas(regstateEntries(st), vsn))) {
		return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: st, Tail: RegErr{Reason: "unknown version"}}
	} else {
		return struct{ Head RegState[S, Q, R, K, X]; Tail ReloadRegResp[S, Q, R, K, X] }{Head: makeRegstate(regstateEntries(st), vsn, regstateHistoryRev(st), regstateNextSeq(st), owners), Tail: RegOk{Vsn: vsn}}
	}
}

// Send local audit events without waiting on the registry from inside the server loop.
// local
// !caps: (!actors !try)
func regAuditAsync[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], action AlSym, from *AlSym, to_2 AlSym, outcome AlSym, detail string) bool {
	r := xaTry(
		func() bool {
			return otp.genCast(
				reg,
				RegRecordAudit{Action: action, FromVsn: from, ToVsn: to_2, Outcome: outcome, Detail: detail},
			)
		},
	)
	return (vecp(r) && alEq(alAt(r, 0), alSym("ok")))
}

// Apply fire-and-forget registry messages through the same state transition as calls.
// local
// !caps: (!io !actors)
func regHandleCast[S any, Q any, R any, K any, X any](st RegState[S, Q, R, K, X], msg ReloadRegReq[S, Q, R, K, X]) RegState[S, Q, R, K, X] {
	return alHead(regHandleCall(st, msg))
}

// Start a new versioned code registry actor backed by acr_otp GenServer.
// !caps: (!io !actors)
func reloadRegistryStart[S any, Q any, R any, K any, X any]() ReloadRegPid[S, Q, R, K, X] {
	var emptyEntries map[AlSym]RegModEntry[S, Q, R, K, X] = map[any]any{}
	var emptyHist []ReloadAuditEntry = nil
	init := makeRegstate(emptyEntries, nil, emptyHist, 1, nil)
	return otp.genStart(init, regHandleCall, regHandleCast)
}

// Append a lifecycle audit event to the registry.
// local
// !caps: (!io !actors)
func regRecordAudit[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], action AlSym, fromVsn *AlSym, toVsn AlSym, outcome AlSym, detail string) bool {
	resp := otp.genCall(
		reg,
		RegRecordAudit{Action: action, FromVsn: fromVsn, ToVsn: toVsn, Outcome: outcome, Detail: detail},
		5000,
	)
	return (!(resp == nil))
}

// Spawn a behavior actor for spec and register it under action/detail, stopping the actor on rejection.
// local
// !caps: (!io !actors !try !e)
func regInstallVersion[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], spec VersionSpecE[S, Q, R, K, X], xao *XaoInfo, action AlSym, detail string) res.Result[AlSym, string] {
	vsn := versionspeceVersion(spec)
	mpid := spawnModActor(spec)
	ent := makeRegmodentry(vsn, mpid, versionspeceMetadata(spec), xao)
	resp := otp.genCall(reg, RegRegister{Entry: ent, Action: action, Detail: detail}, 5000)
	if (resp == nil) {
		send(mpid, ModStop{})
		return res.err("registry call failed")
	} else {
		__xar_m := resp
		if __xar_v, ok := __xar_m.(RegOk); ok {
			v := __xar_v.Vsn
			_ = v
			return res.ok(v)
		}
		if __xar_v, ok := __xar_m.(RegErr); ok {
			reason := __xar_v.Reason
			_ = reason
			send(mpid, ModStop{})
			return res.err(reason)
		}
		send(mpid, ModStop{})
		return res.err("unexpected registry reply")
	}
}

// Register an immutable version identity. Reusing a version name would invalidate saved entries.
// The spec's !e instantiation carries the callbacks' capabilities to this caller, so installing them
// needs no dynamic dispatch.
// !caps: (!io !actors !try !e)
func reloadRegisterVersion[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], spec VersionSpecE[S, Q, R, K, X]) res.Result[AlSym, string] {
	return regInstallVersion(reg, spec, versionspeceXaoInfo(spec), alSym("register"), "registered")
}

// Verify the compiled artifact manifest/checksum alongside the registered in-process behavior.
// This neither loads the XAO's code nor proves that the behavior was built from the artifact.
// !caps: (!io !fs-ro !actors !try !e)
func reloadLoadXaoVersion[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], spec VersionSpecE[S, Q, R, K, X], xaoPath string, expectedSha256 *string, expectedArch *AlSym) res.Result[XaoInfo, string] {
	vsn := versionspeceVersion(spec)
	_ = reloadValidateXaoFile(xaoPath, expectedSha256, expectedArch)
	if false {
		regRecordAudit(
			reg,
			alSym("load-xao"),
			reloadCurrentVersion(reg),
			vsn,
			alSym("rejected"),
			reason,
		)
		return res.err(reason)
	}
	if false {
		detail := alCat("manifest-only (behavior registered separately): xao=", xaoinfoObjId(info), " sha256=", xaoinfoSha256Hex(info))
		_ = regInstallVersion(reg, spec, info, alSym("load-xao"), detail)
		if false {
			return res.ok(info)
		}
		if false {
			return res.err(e)
		}
		panic("non-exhaustive")
	}
	panic("non-exhaustive")
}

// Look up a registered module entry by version symbol, returning nil if absent.
// !caps: (!io !actors)
func reloadGetVersion[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], vsn AlSym) *RegModEntry[S, Q, R, K, X] {
	return regRpc(reg, RegGetEntry{Vsn: vsn}, 5000, nil, RegEntry{Entry: ent}, ent)
}

// Query the registry's current active version symbol.
// !caps: (!io !actors)
func reloadCurrentVersion[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X]) *AlSym {
	return regRpc(reg, RegGetCurrent{}, 5000, nil, RegCurrent{Vsn: vsn}, vsn)
}

// Return the chronological audit history of all registry and reload events.
// !caps: (!io !actors)
func reloadHistory[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X]) []ReloadAuditEntry {
	return regRpc(reg, RegGetHistory{}, 5000, nil, RegHistory{Entries: entries}, entries)
}

// Read the entry using only the remaining shared transition budget.
// local
// !caps: (!io !actors)
func regGetBefore[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], vsn AlSym, deadline int64) *RegModEntry[S, Q, R, K, X] {
	return regRpc(reg, RegGetEntry{Vsn: vsn}, remainingMs(deadline), nil, RegEntry{Entry: ent}, ent)
}

// Recover the fleet decision, keeping absence distinct from a failed registry query.
// local
// !caps: (!io !actors)
func regFleetDecision[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], owner AlPid[AlSym]) AlSym {
	answer := otp.genCall(reg, RegFleetCommitted{Owner: owner}, 500)
	if (answer == nil) {
		return alSym("unknown")
	} else {
		__xar_m := answer
		if _, ok := __xar_m.(RegOk); ok {
			return alSym("committed")
		}
		return alSym("aborted")
	}
}

// Record the commit decision atomically with publication. On missing reply, re-read it.
// local
// !caps: (!io !actors)
func regCommitFleet[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], owner AlPid[AlSym], vsn AlSym, timeout int64) AlSym {
	answer := otp.genCall(reg, RegCommitFleet{Owner: owner, Vsn: vsn, Deadline: deadlineIn(timeout)}, timeout)
	if (answer == nil) {
		return regFleetDecision(reg, owner)
	} else {
		__xar_m := answer
		if _, ok := __xar_m.(RegOk); ok {
			return alSym("committed")
		}
		return alSym("aborted")
	}
}

// Stop all registered behavior module actors and cleanly stop the registry GenServer.
// !caps: (!io !actors)
func reloadRegistryStop[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X]) bool {
	otp.genCall(reg, RegShutdownMods{}, 5000)
	return otp.genStop(reg, 5000)
}

// Buffered business traffic is separate from control messages, with a fixed capacity.
type ReloadPending[Q any, R any, K any] interface {
	isReloadPending()
}

type PendCall[Q any, R any, K any] struct {
	Ref int64
	From AlPid[ReloadSrvReply[R]]
	Req Q
}

func (PendCall[Q, R, K]) isReloadPending() {}

type PendCast[Q any, R any, K any] struct {
	Msg K
}

func (PendCast[Q, R, K]) isReloadPending() {}

// Two-list FIFO keeps takes and pushes amortized constant time.
type ReloadQueue[Q any, R any, K any] struct {
	Front []ReloadPending[Q, R, K]
	Back []ReloadPending[Q, R, K]
	Count int64
}

func makeReloadqueue[Q any, R any, K any](front []ReloadPending[Q, R, K], back []ReloadPending[Q, R, K], count int64) ReloadQueue[Q, R, K] {
	return ReloadQueue[Q, R, K]{Front: front, Back: back, Count: count}
}

// Keep the exact old behavior and state plus a continuously replayed old-schema state.
type RollbackSnap[S any, Q any, R any, K any, X any] struct {
	OldEntry RegModEntry[S, Q, R, K, X]
	OldState S
	ReplayedState S
	CanaryDeadline int64
	Restored bool
}

func makeRollbacksnap[S any, Q any, R any, K any, X any](oldEntry RegModEntry[S, Q, R, K, X], oldState S, replayedState S, canaryDeadline int64, restored bool) RollbackSnap[S, Q, R, K, X] {
	return RollbackSnap[S, Q, R, K, X]{OldEntry: oldEntry, OldState: oldState, ReplayedState: replayedState, CanaryDeadline: canaryDeadline, Restored: restored}
}

// Reserve a server for a coordinator and release it automatically when its lease expires.
type Lease struct {
	Owner *AlPid[AlSym]
	Deadline int64
	Hold bool
}

func makeLease(owner *AlPid[AlSym], deadline int64, hold bool) Lease {
	return Lease{Owner: owner, Deadline: deadline, Hold: hold}
}

// Complete server state; the receive loop serializes all changes to these fields.
type SrvState[S any, Q any, R any, K any, X any] struct {
	Reg ReloadRegPid[S, Q, R, K, X]
	Entry RegModEntry[S, Q, R, K, X]
	App S
	Lease *Lease
	Queue ReloadQueue[Q, R, K]
	Snap *RollbackSnap[S, Q, R, K, X]
	Ups int64
	Downs int64
	Rollbacks int64
	LastError string
	Divergences int64
}

func makeSrvstate[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], entry RegModEntry[S, Q, R, K, X], app S, lease *Lease, queue ReloadQueue[Q, R, K], snap *RollbackSnap[S, Q, R, K, X], ups int64, downs int64, rollbacks int64, lastError string, divergences int64) SrvState[S, Q, R, K, X] {
	return SrvState[S, Q, R, K, X]{Reg: reg, Entry: entry, App: app, Lease: lease, Queue: queue, Snap: snap, Ups: ups, Downs: downs, Rollbacks: rollbacks, LastError: lastError, Divergences: divergences}
}

// Check whether this lease currently holds business traffic.
// local
func srvHeld[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X]) bool {
	lease := srvstateLease(st)
	return ((!(lease == nil)) && alTruthy(leaseHold(lease)))
}

// Identify a fleet reservation without treating a manual lease as a transaction.
// local
func srvOwner[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X]) *AlPid[AlSym] {
	lease := srvstateLease(st)
	if (lease == nil) {
		return nil
	} else {
		return leaseOwner(lease)
	}
}

// A local canary can expire; a fleet canary protects writes until the transaction decides.
// local
// !caps: !io
func srvCanaryActive[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X]) bool {
	snap := srvstateSnap(st)
	return ((!(snap == nil)) &&
		(!alTruthy(rollbacksnapRestored(snap))) &&
		((!(srvOwner(st) == nil)) || (remainingMs(rollbacksnapCanaryDeadline(snap)) > 0)))
}

// Report committed state, including while an isolated rollback hook is still running.
// local
// !caps: !io
func srvMakeStatus[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X]) ReloadStatus {
	return makeReloadstatus(
		regmodentryVersion(srvstateEntry(st)),
		srvHeld(st),
		reloadqueueCount(srvstateQueue(st)),
		srvstateUps(st),
		srvstateDowns(st),
		srvstateRollbacks(st),
		srvCanaryActive(st),
		srvstateLastError(st),
		srvstateDivergences(st),
	)
}

// Emit a make-SrvState expression replacing only the specified (:field expr) pairs on st.
// macro
func updSrvstate(st any, updates ...any) any {
	fields := []any{
		alCons(alSym(":reg"), alSym("srvstate-reg")),
		alCons(alSym(":entry"), alSym("srvstate-entry")),
		alCons(alSym(":app"), alSym("srvstate-app")),
		alCons(alSym(":lease"), alSym("srvstate-lease")),
		alCons(alSym(":queue"), alSym("srvstate-queue")),
		alCons(alSym(":snap"), alSym("srvstate-snap")),
		alCons(alSym(":ups"), alSym("srvstate-ups")),
		alCons(alSym(":downs"), alSym("srvstate-downs")),
		alCons(alSym(":rollbacks"), alSym("srvstate-rollbacks")),
		alCons(alSym(":last-error"), alSym("srvstate-last-error")),
		alCons(alSym(":divergences"), alSym("srvstate-divergences")),
	}
	findU := func(self any, f any, accFn any, us any) any {
		if (us == nil) {
			return []any{accFn, st}
		} else if alEq(alHead(alHead(us)), f) {
			return alHead(alTail(alHead(us)))
		} else {
			return self(self, f, accFn, alTail(us))
		}
	}
	args := func(self any, fs any, acc any) any {
		if (fs == nil) {
			return reverse(acc)
		} else {
			return self(
				self,
				alTail(fs),
				alCons(findU(findU, alHead(alHead(fs)), alTail(alHead(fs)), updates), acc),
			)
		}
	}
	return alCons(alSym("make-srvstate"), args(args, fields, nil))
}

// Emit a synchronous server RPC via srv-rpc (using __from in msg-form), returning default on nil/mismatch.
// macro
func srvCallRpc(srv any, msgForm any, deadlineExpr any, default_ any, pat any, expr any) any {
	return []any{
		alSym("let"),
		[]any{
			[]any{
				alSym("__reply"),
				[]any{
					alSym("srv-rpc"),
					srv,
					[]any{alSym("lambda"), []any{alSym("__from")}, []any{alSym("send"), srv, msgForm}},
					deadlineExpr,
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("null"), alSym("__reply")},
			default_,
			[]any{alSym("match"), alSym("__reply"), []any{pat, expr}, []any{alSym("_"), default_}},
		},
	}
}

// Change only the lease and queue, preserving the exact committed application state.
// local
func srvFlow[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], lease *Lease, qu ReloadQueue[Q, R, K]) SrvState[S, Q, R, K, X] {
	return updSrvstate(st, _lease(lease), _queue(qu))
}

// Commit application state or update the rollback shadow without changing queue order.
// local
func srvApp[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], app S, snap *RollbackSnap[S, Q, R, K, X], err string) SrvState[S, Q, R, K, X] {
	return updSrvstate(st, _app(app), _snap(snap), _lastError(err))
}

// Count one canary request the old version could not replay and record why as the last error.
// local
func srvDiverged[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], why string) SrvState[S, Q, R, K, X] {
	return updSrvstate(
		st,
		_lastError(alCat("canary shadow diverged: ", why)),
		_divergences(alWrap((srvstateDivergences(st) + 1))),
	)
}

// Send from a long-lived server without letting a failed send (a message nested past the wire
// encoder's depth limit, a full mailbox) raise and kill it: t when the runtime took the message, nil
// when the send raised. A send to a dead pid is taken and dropped; links detect dead peers instead.
// local
// !caps: (!actors !try)
func srvSend[M any](p AlPid[M], msg M) bool {
	r := xaTry(
		func() bool {
			return send(p, msg)
		},
	)
	return (vecp(r) && alEq(alAt(r, 0), alSym("ok")))
}

// Fire-and-forget registry update that can never raise inside the server loop.
// local
// !caps: (!actors !try)
func srvRegCast[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], msg ReloadRegReq[S, Q, R, K, X]) bool {
	r := xaTry(
		func() bool {
			return otp.genCast(reg, msg)
		},
	)
	return (vecp(r) && alEq(alAt(r, 0), alSym("ok")))
}

// Reject overflow explicitly for calls; fire-and-forget casts may be dropped and leave a status error.
// local
// !caps: (!actors !try)
func srvEnqueue[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], item ReloadPending[Q, R, K]) SrvState[S, Q, R, K, X] {
	qu := srvstateQueue(st)
	if (reloadqueueCount(qu) >= 4096) {
		err := "reload: suspended queue full"
		{
			__xar_m := item
			if func() bool { _, ok := __xar_m.(PendCall[Q, R, K]); return ok }() {
				ref := __xar_m.(PendCall[Q, R, K]).Ref
				_ = ref
				from := __xar_m.(PendCall[Q, R, K]).From
				_ = from
				srvSend(from, SrvCallFailed{Ref: ref, Reason: err})
			} else {
				_ = nil
			}
		}
		return srvApp(st, srvstateApp(st), srvstateSnap(st), err)
	} else {
		return srvFlow(
			st,
			srvstateLease(st),
			makeReloadqueue(
				reloadqueueFront(qu),
				alCons(item, reloadqueueBack(qu)),
				alWrap((reloadqueueCount(qu) + 1)),
			),
		)
	}
}

// The worker is monitored only once and is always killed on timeout.
// local
// !caps: (!io !actors !try)
func srvAwaitWork[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], ref int64, worker AlPid[AlSym], deadline int64, phase string, statusOk bool) res.Result[WorkValue[S, R], string] {
	ms := remainingMs(deadline)
	timeout := alCat(phase, " timed out")
	if (ms == 0) {
		return res.err(timeout)
	} else {
		__xar_msg := alRecvTimeout(ms) // recv-match
		if __xar_msg == nil {
			return res.err(timeout)
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(SrvWorkDone); ok {
				got := __xar_v.Ref
				_ = got
				outcome := __xar_v.Outcome
				_ = outcome
				if (got == ref) {
					return outcome
				}
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, worker) {
					__xar_msg_2 := alRecvTimeout(0) // recv-match
					if __xar_msg_2 == nil {
						return res.err(alCat(phase, " worker exited"))
					} else {
						__xar_m_2 := alAt(__xar_msg_2, 1)
						if __xar_v, ok := __xar_m_2.(SrvWorkDone); ok {
							got := __xar_v.Ref
							_ = got
							outcome := __xar_v.Outcome
							_ = outcome
							if (got == ref) {
								return outcome
							}
						}
						panic("non-exhaustive")
					}
				}
			}
			if __xar_v, ok := __xar_m.(SrvGetStatus); ok {
				ticket := __xar_v.Ref
				_ = ticket
				from := __xar_v.From
				_ = from
				if alTruthy(statusOk) {
					srvSend(from, SrvStatusReply{Ref: ticket, Status: srvMakeStatus(st)})
					return srvAwaitWork(st, ref, worker, deadline, phase, statusOk)
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Watch the dispatcher through a removable link until its parked worker has been announced.
// local
// !caps: (!io !actors !try)
func srvAwaitWorker[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], ref int64, mp ModActorPid[S, Q, R, K, X], deadline int64, statusOk bool) *AlPid[AlSym] {
	ms := remainingMs(deadline)
	if (ms == 0) {
		return nil
	} else {
		__xar_msg := alRecvTimeout(ms) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(SrvWorkStarted); ok {
				got := __xar_v.Ref
				_ = got
				worker := __xar_v.Worker
				_ = worker
				if (got == ref) {
					return worker
				}
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("exit")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, mp) {
					return nil
				}
			}
			if __xar_v, ok := __xar_m.(SrvGetStatus); ok {
				ticket := __xar_v.Ref
				_ = ticket
				from := __xar_v.From
				_ = from
				if alTruthy(statusOk) {
					srvSend(from, SrvStatusReply{Ref: ticket, Status: srvMakeStatus(st)})
					return srvAwaitWorker(st, ref, mp, deadline, statusOk)
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Leave all business and mutating control traffic in the native FIFO mailbox during work. An operation
// the runtime cannot forward (its payload nested past the wire depth limit) is WorkRefused: no user code ran.
// local
// !caps: (!io !actors !try)
func srvWork[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], ent RegModEntry[S, Q, R, K, X], ref int64, op WorkOp[S, Q, K, X], deadline int64, phase string, statusOk bool) res.Result[WorkValue[S, R], string] {
	if (remainingMs(deadline) == 0) {
		return res.err(alCat(phase, " timed out"))
	} else {
		var me ReloadSrvPid[S, Q, R, K, X] = self()
		mp := regmodentryModPid(ent)
		_watch := sup.link(mp)
		sent := xaTry(
			func() bool {
				return send(mp, ModWork{Ref: ref, ReplyTo: me, Deadline: deadline, Op: op})
			},
		)
		refused := (!(vecp(sent) && alEq(alAt(sent, 0), alSym("ok"))))
		worker := func() any { if alTruthy(refused) { return nil }; return srvAwaitWorker(st, ref, mp, deadline, statusOk) }()
		sup.unlink(mp)
		if alTruthy(refused) {
			return res.ok(WorkRefused{Reason: alCat(phase, " request not deliverable: ", tryErrStr(sent))})
		} else if (worker == nil) {
			return res.err(alCat(phase, func() any { if (remainingMs(deadline) == 0) { return " timed out" }; return " module unavailable" }()))
		} else if (remainingMs(deadline) == 0) {
			sup.exitActor(worker, alSym("kill"))
			return res.err(alCat(phase, " timed out"))
		} else {
			monitor(worker)
			send(worker, alSym("run"))
			outcome := srvAwaitWork(st, ref, worker, deadline, phase, statusOk)
			sup.exitActor(worker, alSym("kill"))
			if (remainingMs(deadline) == 0) {
				return res.err(alCat(phase, " timed out"))
			} else {
				return outcome
			}
		}
	}
}

// Snapshot restoration never runs code-change. The failed version's rollback hook, when it has one,
// sees the CURRENT live state and must preserve its writes (local and fleet restores alike); without
// a successful hook the pre-ack replay shadow is restored.
// local
// !caps: (!io !actors !try)
func srvRestore[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], snap RollbackSnap[S, Q, R, K, X], ref int64, reason string) SrvState[S, Q, R, K, X] {
	ent := srvstateEntry(st)
	old := rollbacksnapOldEntry(snap)
	failed := regmodentryVersion(ent)
	vsn := regmodentryVersion(old)
	fallback := rollbacksnapReplayedState(snap)
	app := func() any {
		_ = srvWork(
			st,
			ent,
			ref,
			DoRollback[S, Q, K, X]{FailedVsn: failed, OldVsn: vsn, LiveState: srvstateApp(st)},
			deadlineIn(2000),
			"rollback hook",
			true,
		)
		if false {
			return v
		}
		return fallback
	}()
	reg := srvstateReg(st)
	owner := srvOwner(st)
	saved := func() any { if (owner == nil) { return nil }; return makeRollbacksnap(old, rollbacksnapOldState(snap), app, rollbacksnapCanaryDeadline(snap), true) }()
	if (owner == nil) {
		srvRegCast(reg, RegSetCurrent[S, Q, R, K, X]{Vsn: vsn, Deadline: 0})
	}
	regAuditAsync(reg, alSym("rollback"), failed, vsn, alSym("rolled-back"), reason)
	return updSrvstate(
		st,
		_entry(old),
		_app(app),
		_snap(saved),
		_rollbacks(alWrap((srvstateRollbacks(st) + 1))),
		_lastError(reason),
	)
}

// Replay an operation the new version already served on the old version, advancing the rollback
// shadow. The replay is diagnostic only: when the old version cannot handle it, the divergence is
// reported (second) and the shadow keeps its last replayed state.
// local
// !caps: (!io !actors !try)
func srvShadow[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], snap RollbackSnap[S, Q, R, K, X], item ReloadPending[Q, R, K], ref int64, deadline int64) struct{ Head RollbackSnap[S, Q, R, K, X]; Tail *string } {
	oldApp := rollbacksnapReplayedState(snap)
	oldOp := func() any {
		__xar_m := item
		if __xar_v, ok := __xar_m.(PendCall[Q, R, K]); ok {
			req := __xar_v.Req
			_ = req
			return DoCall{State: oldApp, Req: req}
		}
		if __xar_v, ok := __xar_m.(PendCast[Q, R, K]); ok {
			msg := __xar_v.Msg
			_ = msg
			return DoCast{State: oldApp, Msg: msg}
		}
		return nil
	}()
	shadow := srvWork(st, rollbacksnapOldEntry(snap), ref, oldOp, deadline, "canary replay", nil)
	_ = shadow
	if false {
		return struct{ Head RollbackSnap[S, Q, R, K, X]; Tail *string }{Head: srvReplayed(snap, v), Tail: nil}
	}
	if false {
		return struct{ Head RollbackSnap[S, Q, R, K, X]; Tail *string }{Head: srvReplayed(snap, v), Tail: nil}
	}
	if false {
		return struct{ Head RollbackSnap[S, Q, R, K, X]; Tail *string }{Head: snap, Tail: why}
	}
	if false {
		return struct{ Head RollbackSnap[S, Q, R, K, X]; Tail *string }{Head: snap, Tail: "unexpected replay reply"}
	}
	if false {
		return struct{ Head RollbackSnap[S, Q, R, K, X]; Tail *string }{Head: snap, Tail: why}
	}
	panic("non-exhaustive")
}

// Advance the old-schema shadow state, keeping the snapshot's entry, base state and canary window.
// local
func srvReplayed[S any, Q any, R any, K any, X any](snap RollbackSnap[S, Q, R, K, X], replayed S) RollbackSnap[S, Q, R, K, X] {
	return makeRollbacksnap(
		rollbacksnapOldEntry(snap),
		rollbacksnapOldState(snap),
		replayed,
		rollbacksnapCanaryDeadline(snap),
		nil,
	)
}

// Run on the new behavior, then replay each successful operation on the old behavior before
// acknowledging it, so a throwing or timed-out rollback hook cannot discard acknowledged writes.
// A handler failure during the canary rolls back and retries on the old version; an operation that
// could not be forwarded is rejected without a rollback (the new version never saw it).
// local
// !caps: (!io !actors !try)
func srvBusiness[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], item ReloadPending[Q, R, K], ref int64, retry bool) SrvState[S, Q, R, K, X] {
	ent := srvstateEntry(st)
	app := srvstateApp(st)
	snap := srvstateSnap(st)
	canary := alAnd((!(snap == nil)), func() any { return srvCanaryActive(st) })
	deadline := deadlineIn(5000)
	op := func() any {
		__xar_m := item
		if __xar_v, ok := __xar_m.(PendCall[Q, R, K]); ok {
			req := __xar_v.Req
			_ = req
			return DoCall{State: app, Req: req}
		}
		if __xar_v, ok := __xar_m.(PendCast[Q, R, K]); ok {
			msg := __xar_v.Msg
			_ = msg
			return DoCast{State: app, Msg: msg}
		}
		return nil
	}()
	result := srvWork(st, ent, ref, op, deadline, "handler", nil)
	_ = result
	if false {
		return srvReject(st, item, why)
	}
	if false {
		if (alTruthy(retry) && alTruthy(canary) && (!(snap == nil))) {
			return srvBusiness(
				srvRestore(st, snap, alWrap((ref + 1)), alCat("canary-crash: ", reason)),
				item,
				alWrap((ref + 2)),
				nil,
			)
		} else {
			return srvReject(st, item, reason)
		}
	}
	if false {
		if (alTruthy(canary) && (!(snap == nil))) {
			sh := srvShadow(st, snap, item, alWrap((ref + 1)), deadline)
			why := alTail(sh)
			return srvAccept(
				func() any { if (why == nil) { return st }; return srvDiverged(st, why) }(),
				item,
				value,
				alHead(sh),
			)
		} else {
			return srvAccept(st, item, value, snap)
		}
	}
	panic("non-exhaustive")
}

// Report a rejected operation without changing either application state.
// local
// !caps: (!actors !try)
func srvReject[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], item ReloadPending[Q, R, K], reason string) SrvState[S, Q, R, K, X] {
	{
		__xar_m := item
		if func() bool { _, ok := __xar_m.(PendCall[Q, R, K]); return ok }() {
			ref := __xar_m.(PendCall[Q, R, K]).Ref
			_ = ref
			from := __xar_m.(PendCall[Q, R, K]).From
			_ = from
			srvSend(from, SrvCallFailed{Ref: ref, Reason: reason})
		} else {
			_ = nil
		}
	}
	return srvApp(st, srvstateApp(st), srvstateSnap(st), reason)
}

// Publish the result only after both new and rollback states have been computed.
// local
// !caps: (!actors !try)
func srvAccept[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], item ReloadPending[Q, R, K], value WorkValue[S, R], snap *RollbackSnap[S, Q, R, K, X]) SrvState[S, Q, R, K, X] {
	__xar_m := value
	if __xar_v, ok := __xar_m.(WorkCall[S, R]); ok {
		app := __xar_v.State
		_ = app
		answer := __xar_v.Reply
		_ = answer
		{
			__xar_m_2 := item
			if func() bool { _, ok := __xar_m_2.(PendCall[Q, R, K]); return ok }() {
				ref := __xar_m_2.(PendCall[Q, R, K]).Ref
				_ = ref
				from := __xar_m_2.(PendCall[Q, R, K]).From
				_ = from
				srvSend(from, SrvCallReply{Ref: ref, Val: answer})
			} else {
				_ = nil
			}
		}
		return srvApp(st, app, snap, srvstateLastError(st))
	}
	if __xar_v, ok := __xar_m.(WorkState[S, R]); ok {
		app := __xar_v.State
		_ = app
		return srvApp(st, app, snap, srvstateLastError(st))
	}
	return srvReject(st, item, "reload: unexpected handler reply")
}

// Keep the original state on failed validation and record the reason without blocking the server.
// local
// !caps: (!actors !try)
func srvTransitionError[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], vsn AlSym, reason string) struct{ Head SrvState[S, Q, R, K, X]; Tail res.Result[AlSym, string] } {
	regAuditAsync(
		srvstateReg(st),
		alSym("rollback"),
		regmodentryVersion(srvstateEntry(st)),
		vsn,
		alSym("rolled-back"),
		reason,
	)
	return struct{ Head SrvState[S, Q, R, K, X]; Tail res.Result[AlSym, string] }{Head: updSrvstate(st, _rollbacks(alWrap((srvstateRollbacks(st) + 1))), _lastError(reason)), Tail: res.err(reason)}
}

// Registry lookup, migration and health check all share the caller's absolute deadline.
// local
// !caps: (!io !actors !try)
func srvRunTransition[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], target AlSym, extra X, deadline int64, canaryMs int64, owner *AlPid[AlSym], down bool, ref int64) struct{ Head SrvState[S, Q, R, K, X]; Tail res.Result[AlSym, string] } {
	lease := srvstateLease(st)
	limit := func() any { if (alTruthy(owner) && alTruthy(lease) && (leaseDeadline(lease) < deadline)) { return leaseDeadline(lease) }; return deadline }()
	old := srvstateEntry(st)
	oldVsn := regmodentryVersion(old)
	app := srvstateApp(st)
	reg := srvstateReg(st)
	if (!(alEqual(owner, srvOwner(st)))) {
		return struct{ Head SrvState[S, Q, R, K, X]; Tail res.Result[AlSym, string] }{Head: st, Tail: res.err("reload: another fleet owns the server")}
	} else if (remainingMs(limit) == 0) {
		return struct{ Head SrvState[S, Q, R, K, X]; Tail res.Result[AlSym, string] }{Head: st, Tail: res.err("reload: upgrade deadline expired")}
	} else if (alTruthy(owner) && alTruthy(srvstateSnap(st))) {
		return struct{ Head SrvState[S, Q, R, K, X]; Tail res.Result[AlSym, string] }{Head: st, Tail: res.err("reload: fleet already upgraded this server")}
	} else {
		ent := regGetBefore(reg, target, limit)
		if (ent == nil) {
			return struct{ Head SrvState[S, Q, R, K, X]; Tail res.Result[AlSym, string] }{Head: st, Tail: res.err(alCat("reload: target version unavailable: ", alStr(target)))}
		} else {
			_ = srvWork(
				st,
				ent,
				ref,
				DoChange[S, Q, K, X]{OldVsn: oldVsn, State: app, Extra: extra},
				limit,
				"code-change",
				nil,
			)
			if false {
				return struct{ Head SrvState[S, Q, R, K, X]; Tail res.Result[AlSym, string] }{Head: st, Tail: res.err(why)}
			}
			if false {
				return srvTransitionError(st, target, err)
			}
			if false {
				_ = srvWork(
					st,
					ent,
					alWrap((ref + 1)),
					DoHealth[S, Q, K, X]{State: migrated},
					limit,
					"health-check",
					nil,
				)
				if false {
					return srvTransitionError(st, target, err)
				}
				if false {
					return srvTransitionError(st, target, why)
				}
				if false {
					snap := makeRollbacksnap(old, app, app, deadlineIn(canaryMs), nil)
					next := updSrvstate(
						st,
						_entry(ent),
						_app(migrated),
						_snap(snap),
						_ups(alWrap((srvstateUps(st) + func() any { if alTruthy(down) { return 0 }; return 1 }()))),
						_downs(alWrap((srvstateDowns(st) + func() any { if alTruthy(down) { return 1 }; return 0 }()))),
						_lastError(""),
					)
					if (remainingMs(limit) == 0) {
						return srvTransitionError(st, target, "reload: upgrade deadline expired")
					} else {
						if (owner == nil) {
							srvRegCast(reg, RegSetCurrent[S, Q, R, K, X]{Vsn: target, Deadline: 0})
						}
						regAuditAsync(
							reg,
							func() any { if alTruthy(down) { return alSym("downgrade") }; return alSym("upgrade") }(),
							oldVsn,
							target,
							alSym("ok"),
							"transition committed",
						)
						return struct{ Head SrvState[S, Q, R, K, X]; Tail res.Result[AlSym, string] }{Head: next, Tail: res.ok(target)}
					}
				}
				return srvTransitionError(st, target, "invalid health reply")
			}
			return srvTransitionError(st, target, "invalid migration reply")
		}
	}
}

// A single self-tick drains one pending item, then yields to FIFO mailbox controls.
// local
// !caps: (!actors !try)
func srvKick[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X]) bool {
	if (alTruthy(srvHeld(st)) || (reloadqueueCount(srvstateQueue(st)) == 0)) {
		return nil
	} else {
		var me ReloadSrvPid[S, Q, R, K, X] = self()
		return srvSend(me, SrvDrain{})
	}
}

// With the fleet decision unconfirmed (registry unreachable), keep holding the staged version and its
// snapshot and re-check after a short re-lease: guessing either way could split the fleet's versions.
// local
// !caps: !io
func srvHoldUnconfirmed[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], lease Lease) SrvState[S, Q, R, K, X] {
	return srvApp(
		srvFlow(st, makeLease(leaseOwner(lease), deadlineIn(1000), leaseHold(lease)), srvstateQueue(st)),
		srvstateApp(st),
		srvstateSnap(st),
		"reload: fleet decision unconfirmed; holding staged version",
	)
}

// An expired fleet lease restores the old snapshot only on a definitive 'aborted decision, keeps the
// staged version on 'committed, and keeps holding while the registry answer is 'unknown.
// local
// !caps: (!io !actors !try)
func srvExpire[S any, Q any, R any, K any, X any](st SrvState[S, Q, R, K, X], ref int64) SrvState[S, Q, R, K, X] {
	lease := srvstateLease(st)
	snap := srvstateSnap(st)
	if (alTruthy(lease) && (remainingMs(leaseDeadline(lease)) == 0)) {
		owner := leaseOwner(lease)
		decision := func() any { if (alTruthy(owner) && alTruthy(snap) && (!alTruthy(rollbacksnapRestored(snap)))) { return regFleetDecision(srvstateReg(st), owner) }; return alSym("released") }()
		if alEq(decision, alSym("unknown")) {
			return srvHoldUnconfirmed(st, lease)
		} else {
			old := func() any { if (alTruthy(snap) && alEq(decision, alSym("aborted"))) { return srvRestore(st, snap, ref, "fleet lease expired") }; return st }()
			released := srvFlow(old, nil, srvstateQueue(old))
			next := func() any { if alTruthy(owner) { return srvApp(released, srvstateApp(old), nil, srvstateLastError(old)) }; return released }()
			srvKick(next)
			return next
		}
	} else if (alTruthy(snap) && (srvOwner(st) == nil) && (!alTruthy(srvCanaryActive(st)))) {
		return srvApp(st, srvstateApp(st), nil, srvstateLastError(st))
	} else {
		return st
	}
}

// Wait for the next server message: block indefinitely when no lease is active (0% idle CPU),
// or bound the wait by the active lease deadline. Discard trapped exit/down notices cleanly.
// local
// !caps: (!io !actors)
func srvNextMsg[S any, Q any, R any, K any, X any](lease *Lease) *ReloadSrvMsg[S, Q, R, K, X] {
	if (lease == nil) {
		__xar_msg := alRecv() // recv-match
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("exit")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			return nil
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			return nil
		}
		m := __xar_msg
		_ = m
		return m
	} else {
		__xar_msg := alRecvTimeout(remainingMs(leaseDeadline(lease))) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("exit")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				return nil
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				return nil
			}
			m := __xar_m
			_ = m
			return m
		}
	}
}

// Receive all public messages in order; only isolated worker completions use selective receive.
// Each turn reserves eight monotonic correlation ids, including for shadow and retry workers.
// local
// !caps: (!io !actors !try)
func srvLoop[S any, Q any, R any, K any, X any](st0 SrvState[S, Q, R, K, X], ref int64) AlSym {
	st := srvExpire(st0, ref)
	next := alWrap((ref + 8))
	lease := srvstateLease(st)
	qu := srvstateQueue(st)
	hold := srvHeld(st)
	msg := srvNextMsg(lease)
	if (msg == nil) {
		return srvLoop(st, next)
	} else {
		__xar_m := msg
		if __xar_v, ok := __xar_m.(SrvCall); ok {
			ticket := __xar_v.Ref
			_ = ticket
			from := __xar_v.From
			_ = from
			req := __xar_v.Req
			_ = req
			item := PendCall{Ref: ticket, From: from, Req: req}
			return srvLoop(
				func() any { if (alTruthy(hold) || (reloadqueueCount(qu) > 0)) { return srvEnqueue(st, item) }; return srvBusiness(st, item, alWrap((ref + 1)), true) }(),
				next,
			)
		}
		if __xar_v, ok := __xar_m.(SrvCast); ok {
			msg_2 := __xar_v.Msg
			_ = msg_2
			item := PendCast{Msg: msg_2}
			return srvLoop(
				func() any { if (alTruthy(hold) || (reloadqueueCount(qu) > 0)) { return srvEnqueue(st, item) }; return srvBusiness(st, item, alWrap((ref + 1)), true) }(),
				next,
			)
		}
		if _, ok := __xar_m.(SrvDrain); ok {
			if (alTruthy(hold) || (reloadqueueCount(qu) == 0)) {
				return srvLoop(st, next)
			} else {
				front := func() any { if (reloadqueueFront(qu) == nil) { return reverse(reloadqueueBack(qu)) }; return reloadqueueFront(qu) }()
				back := func() any { if (reloadqueueFront(qu) == nil) { return nil }; return reloadqueueBack(qu) }()
				rest := makeReloadqueue(alTail(front), back, alWrap((reloadqueueCount(qu) - 1)))
				after := srvBusiness(srvFlow(st, lease, rest), alHead(front), alWrap((ref + 1)), true)
				srvKick(after)
				return srvLoop(after, next)
			}
		}
		if __xar_v, ok := __xar_m.(SrvUpgrade); ok {
			ticket := __xar_v.Ref
			_ = ticket
			from := __xar_v.From
			_ = from
			target := __xar_v.TargetVsn
			_ = target
			extra := __xar_v.Extra
			_ = extra
			deadline := __xar_v.Deadline
			_ = deadline
			canary := __xar_v.CanaryMs
			_ = canary
			owner := __xar_v.Owner
			_ = owner
			down := __xar_v.Downgrade
			_ = down
			tr := srvRunTransition(st, target, extra, deadline, canary, owner, down, alWrap((ref + 1)))
			srvSend(from, SrvUpgradeReply{Ref: ticket, Res: alTail(tr)})
			return srvLoop(alHead(tr), next)
		}
		if __xar_v, ok := __xar_m.(SrvSuspend); ok {
			ticket := __xar_v.Ref
			_ = ticket
			from := __xar_v.From
			_ = from
			deadline := __xar_v.Deadline
			_ = deadline
			expires := __xar_v.Lease
			_ = expires
			owner := __xar_v.Owner
			_ = owner
			newHold := __xar_v.Hold
			_ = newHold
			ok := ((remainingMs(deadline) > 0) &&
				(remainingMs(expires) > 0) &&
				((lease == nil) || alEqual(owner, leaseOwner(lease))))
			base := func() any { if (alTruthy(ok) && alTruthy(owner) && (lease == nil)) { return srvApp(st, srvstateApp(st), nil, srvstateLastError(st)) }; return st }()
			after := func() any { if alTruthy(ok) { return srvFlow(base, makeLease(owner, expires, newHold), qu) }; return st }()
			srvSend(from, SrvBoolReply{Ref: ticket, Ok: ok})
			if (alTruthy(ok) && alTruthy(hold) && (!alTruthy(newHold))) {
				srvKick(after)
			}
			return srvLoop(after, next)
		}
		if __xar_v, ok := __xar_m.(SrvRestoreSnapshot); ok {
			ticket := __xar_v.Ref
			_ = ticket
			from := __xar_v.From
			_ = from
			owner := __xar_v.Owner
			_ = owner
			snap := srvstateSnap(st)
			belongs := alEqual(owner, srvOwner(st))
			outcome := func() any {
				if (!alTruthy(belongs)) {
					return alSym("restore-failed")
				} else if (snap == nil) {
					return alSym("unchanged")
				} else if alTruthy(rollbacksnapRestored(snap)) {
					return alSym("already-restored")
				} else {
					return alSym("restored")
				}
			}()
			after := func() any { if (alTruthy(snap) && alEq(outcome, alSym("restored"))) { return srvRestore(st, snap, alWrap((ref + 1)), "fleet aborted") }; return st }()
			srvSend(from, SrvRestored{Ref: ticket, Outcome: outcome})
			return srvLoop(after, next)
		}
		if __xar_v, ok := __xar_m.(SrvResume); ok {
			ticket := __xar_v.Ref
			_ = ticket
			from := __xar_v.From
			_ = from
			owner := __xar_v.Owner
			_ = owner
			commit := __xar_v.Commit
			_ = commit
			snap := srvstateSnap(st)
			ok := alAnd(
				alEqual(owner, srvOwner(st)),
				func() any {
					return alOr(
						(owner == nil),
						func() any {
							return alOr(
								commit,
								func() any {
									return alOr((snap == nil), func() any { return rollbacksnapRestored(snap) })
								},
							)
						},
					)
				},
			)
			base := func() any { if (alTruthy(ok) && alTruthy(owner)) { return srvApp(st, srvstateApp(st), nil, srvstateLastError(st)) }; return st }()
			after := func() any { if alTruthy(ok) { return srvFlow(base, nil, qu) }; return st }()
			srvSend(from, SrvBoolReply{Ref: ticket, Ok: ok})
			if (alTruthy(ok) && alTruthy(hold)) {
				srvKick(after)
			}
			return srvLoop(after, next)
		}
		if __xar_v, ok := __xar_m.(SrvGetStatus); ok {
			ticket := __xar_v.Ref
			_ = ticket
			from := __xar_v.From
			_ = from
			srvSend(from, SrvStatusReply{Ref: ticket, Status: srvMakeStatus(st)})
			return srvLoop(st, next)
		}
		if __xar_v, ok := __xar_m.(SrvGetFleetStatus); ok {
			ticket := __xar_v.Ref
			_ = ticket
			from := __xar_v.From
			_ = from
			owner := __xar_v.Owner
			_ = owner
			if alEqual(owner, srvOwner(st)) {
				srvSend(from, SrvStatusReply{Ref: ticket, Status: srvMakeStatus(st)})
			} else {
				srvSend(from, SrvBoolReply{Ref: ticket, Ok: nil})
			}
			return srvLoop(st, next)
		}
		if __xar_v, ok := __xar_m.(SrvStop); ok {
			ticket := __xar_v.Ref
			_ = ticket
			from := __xar_v.From
			_ = from
			srvSend(from, SrvStopped{Ref: ticket})
			return alSym("stopped")
		}
		if __xar_v, ok := __xar_m.(SrvWorkStarted); ok {
			worker := __xar_v.Worker
			_ = worker
			sup.exitActor(worker, alSym("kill"))
			return srvLoop(st, next)
		}
		return srvLoop(st, next)
	}
}

// Start a server using the registered version and an empty bounded queue.
// !caps: (!io !actors !try)
func reloadServerStart[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], initVsn AlSym, app S) res.Result[ReloadSrvPid[S, Q, R, K, X], string] {
	ent := reloadGetVersion(reg, initVsn)
	if (ent == nil) {
		return res.err(alCat("reload-server-start: unknown version ", alStr(initVsn)))
	} else {
		var qu ReloadQueue[Q, R, K] = makeReloadqueue(nil, nil, 0)
		st := makeSrvstate(reg, ent, app, nil, qu, nil, 0, 0, 0, "", 0)
		var srv ReloadSrvPid[S, Q, R, K, X] = spawn(
			func() any {
				sup.trapExit(true)
				return srvLoop(st, 1)
			},
			nil,
		)
		return res.ok(srv)
	}
}

// A one-shot proxy watches the server through a removable link, absorbs late replies and
// identifies itself to the caller by pid, so concurrent actors never share a clock-based ref. A request
// the runtime cannot send (nested past the wire depth limit) is answered at once with SrvCallFailed.
// local
// !caps: (!io !actors !try)
func srvRpcProxy[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], request func(AlPid[ReloadSrvReply[R]]) bool, caller AlPid[ReloadSrvReply[R]], deadline int64) AlSym {
	sup.trapExit(true)
	sup.link(srv)
	var me AlPid[ReloadSrvReply[R]] = self()
	var tag AlPid[AlSym] = self()
	sent := xaTry(
		func() bool {
			return request(me)
		},
	)
	answer := func() any {
		if (vecp(sent) && alEq(alAt(sent, 0), alSym("ok"))) {
			__xar_msg := alRecvTimeout(remainingMs(deadline)) // recv-match
			if __xar_msg == nil {
				return nil
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if (alIsPair(__xar_m) &&
					(alHead(__xar_m) == alSym("exit")) &&
					(alIsPair(alTail(__xar_m)) &&
						(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
					p := alHead(alTail(__xar_m))
					_ = p
					if alEqual(p, srv) {
						return nil
					}
				}
				message := __xar_m
				_ = message
				return message
			}
		} else {
			return SrvCallFailed{Ref: 0, Reason: alCat("reload: request not deliverable: ", tryErrStr(sent))}
		}
	}()
	sup.unlink(srv)
	send(caller, SrvRpcDone{Proxy: tag, Reply: answer})
	return alSym("done")
}

// Drain stale proxy completions without mistaking one for this operation or resetting its timer.
// local
// !caps: (!io !actors)
func srvAwaitRpc[R any](proxy AlPid[AlSym], deadline int64) *ReloadSrvReply[R] {
	__xar_msg := alRecvTimeout(remainingMs(deadline)) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(SrvRpcDone); ok {
			p := __xar_v.Proxy
			_ = p
			answer := __xar_v.Reply
			_ = answer
			if alEqual(p, proxy) {
				return answer
			} else if (remainingMs(deadline) == 0) {
				return nil
			} else {
				return srvAwaitRpc(proxy, deadline)
			}
		}
		panic("non-exhaustive")
	}
}

// Use a small bounded grace for scheduling the proxy's final reply.
// local
// !caps: (!io !actors !try)
func srvRpc[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], request func(AlPid[ReloadSrvReply[R]]) bool, deadline int64) *ReloadSrvReply[R] {
	var me AlPid[ReloadSrvReply[R]] = self()
	var proxy AlPid[AlSym] = spawn(
		func() any {
			return srvRpcProxy(srv, request, me, deadline)
		},
		nil,
	)
	return srvAwaitRpc(proxy, alWrap((deadline + 100000000)))
}

// Return the failure reason (including queue overflow) rather than conflating errors with nil. A zero
// timeout can never observe a reply, so it fails at once without sending (no unobserved state change).
// !caps: (!io !actors !try)
func reloadCallResult[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], req Q, timeoutMs int64) res.Result[R, string] {
	if (timeoutMs < 0) {
		return res.err("reload: call timeout must be non-negative")
	} else if (timeoutMs == 0) {
		return res.err("reload: call timed out (zero timeout; request not sent)")
	} else {
		reply := srvRpc(
			srv,
			func(from any) any {
				return send(srv, SrvCall{Ref: 0, From: from, Req: req})
			},
			deadlineIn(boundedMs(timeoutMs, 0)),
		)
		err := "reload: call timed out or server unavailable"
		if (reply == nil) {
			return res.err(err)
		} else {
			__xar_m := reply
			if __xar_v, ok := __xar_m.(SrvCallReply); ok {
				val := __xar_v.Val
				_ = val
				return res.ok(val)
			}
			if __xar_v, ok := __xar_m.(SrvCallFailed); ok {
				reason := __xar_v.Reason
				_ = reason
				return res.err(reason)
			}
			return res.err(err)
		}
	}
}

// Preserve the optional-value call API, rejecting negative timeouts without sending anything.
// !caps: (!io !actors !try)
func reloadCall[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], req Q, timeoutMs int64) *R {
	_ = reloadCallResult(srv, req, timeoutMs)
	if false {
		return val
	}
	return nil
}

// Fire-and-forget casts acknowledge mailbox delivery, not successful application or buffering.
// !caps: !actors
func reloadCast[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], msg K) bool {
	return send(srv, SrvCast{Msg: msg})
}

// Use the deadline computed before enqueue for both the server and its caller.
// local
// !caps: (!io !actors !try)
func requestUpgrade[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], vsn AlSym, extra X, timeoutMs int64, canary int64, owner *AlPid[AlSym], down bool) res.Result[AlSym, string] {
	deadline := deadlineIn(boundedMs(timeoutMs, 5000))
	window := boundedMs(canary, 0)
	err := res.err("reload: upgrade reply timed out or server unavailable")
	return srvCallRpc(
		srv,
		SrvUpgrade{Ref: 0, From: __from, TargetVsn: vsn, Extra: extra, Deadline: deadline, CanaryMs: window, Owner: owner, Downgrade: down},
		alWrap((deadline + 100000000)),
		err,
		SrvUpgradeReply{Ref: _, Res: outcome},
		outcome,
	)
}

// Migrate and health-check under one caller deadline, optionally protecting canary writes.
// !caps: (!io !actors !try)
func reloadUpgrade[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], vsn AlSym, extra X, timeoutMs int64, canaryMs int64) res.Result[AlSym, string] {
	return requestUpgrade(srv, vsn, extra, timeoutMs, canaryMs, nil, nil)
}

// Explicit downgrade deliberately runs the target code-change, unlike snapshot restoration.
// !caps: (!io !actors !try)
func reloadDowngrade[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], vsn AlSym, extra X, timeoutMs int64) res.Result[AlSym, string] {
	return requestUpgrade(srv, vsn, extra, timeoutMs, 0, nil, true)
}

// Reserve or suspend only while this request's deadline and requested lease are still live.
// local
// !caps: (!io !actors !try)
func requestSuspend[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], timeoutMs int64, leaseMs int64, owner *AlPid[AlSym], hold bool) bool {
	deadline := deadlineIn(boundedMs(timeoutMs, 5000))
	lease := deadlineIn(leaseMs)
	return srvCallRpc(
		srv,
		SrvSuspend{Ref: 0, From: __from, Deadline: deadline, Lease: lease, Owner: owner, Hold: hold},
		deadline,
		nil,
		SrvBoolReply{Ref: _, Ok: ok},
		ok,
	)
}

// Buffer business traffic until explicitly resumed or the positive suspend lease elapses.
// !caps: (!io !actors !try)
func reloadSuspendLease[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], timeoutMs int64, leaseMs int64) bool {
	return ((leaseMs > 0) &&
		alTruthy(requestSuspend(srv, timeoutMs, boundedMs(leaseMs, 30000), nil, true)))
}

// Default suspension leases expire after 30 seconds; an abandoned controller cannot wedge the server.
// !caps: (!io !actors !try)
func reloadSuspend[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], timeoutMs int64) bool {
	return reloadSuspendLease(srv, timeoutMs, 30000)
}

// End a reservation only for its owner and never release an unrestored abort snapshot.
// local
// !caps: (!io !actors !try)
func requestResume[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], timeoutMs int64, owner *AlPid[AlSym], commit bool) bool {
	return srvCallRpc(
		srv,
		SrvResume{Ref: 0, From: __from, Owner: owner, Commit: commit},
		deadlineIn(boundedMs(timeoutMs, 5000)),
		nil,
		SrvBoolReply{Ref: _, Ok: ok},
		ok,
	)
}

// Resume pending work in FIFO order without waiting for handlers to finish.
// !caps: (!io !actors !try)
func reloadResume[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], timeoutMs int64) bool {
	return requestResume(srv, timeoutMs, nil, nil)
}

// Query committed live status, or return nil if the server does not respond.
// !caps: (!io !actors !try)
func reloadStatus[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], timeoutMs int64) *ReloadStatus {
	return srvCallRpc(
		srv,
		SrvGetStatus{Ref: 0, From: __from},
		deadlineIn(boundedMs(timeoutMs, 5000)),
		nil,
		SrvStatusReply{Ref: _, Status: st},
		st,
	)
}

// Stop at the next FIFO control opportunity, even when business traffic is suspended.
// !caps: (!io !actors !try)
func reloadServerStop[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], timeoutMs int64) bool {
	return srvCallRpc(
		srv,
		SrvStop{Ref: 0, From: __from},
		deadlineIn(boundedMs(timeoutMs, 5000)),
		nil,
		SrvStopped{Ref: _},
		true,
	)
}

// Kill servers started by a fleet start that failed part-way, so no orphan keeps running.
// local
// !caps: !actors
func fleetKillAll[S any, Q any, R any, K any, X any](srvs []ReloadSrvPid[S, Q, R, K, X]) bool {
	if (srvs == nil) {
		return true
	} else {
		sup.exitActor(alHead(srvs), alSym("kill"))
		return fleetKillAll(alTail(srvs))
	}
}

// Spawn n hot-upgradeable worker actors initialized at init-vsn; on a failure, the servers already
// started are killed before the error is returned.
// local
// !caps: (!io !actors !try)
func fleetStartLoop[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], initVsn AlSym, initState S, rem int64, acc []ReloadSrvPid[S, Q, R, K, X]) res.Result[[]ReloadSrvPid[S, Q, R, K, X], string] {
	if (rem <= 0) {
		return res.ok(reverse(acc))
	} else {
		_ = reloadServerStart(reg, initVsn, initState)
		if false {
			fleetKillAll(acc)
			return res.err(e)
		}
		if false {
			return fleetStartLoop(reg, initVsn, initState, alWrap((rem - 1)), alCons(srv, acc))
		}
		panic("non-exhaustive")
	}
}

// Start a managed fleet of count hot-upgradeable worker actors on init-vsn (all or none).
// !caps: (!io !actors !try)
func reloadFleetStart[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], initVsn AlSym, initState S, count int64) res.Result[[]ReloadSrvPid[S, Q, R, K, X], string] {
	if (count <= 0) {
		return res.err("reload-fleet-start: count must be positive")
	} else {
		return fleetStartLoop(reg, initVsn, initState, count, nil)
	}
}

// Stop all worker actors in a fleet.
// !caps: (!io !actors !try)
func reloadFleetStop[S any, Q any, R any, K any, X any](workers []ReloadSrvPid[S, Q, R, K, X], timeoutMs int64) bool {
	if (workers == nil) {
		return true
	} else {
		reloadServerStop(alHead(workers), timeoutMs)
		return reloadFleetStop(alTail(workers), timeoutMs)
	}
}

// Pair each worker with its rollout state, preserving input order in the final report.
type FleetItem[S any, Q any, R any, K any, X any] struct {
	Worker ReloadSrvPid[S, Q, R, K, X]
	Reserved bool
	Upgrade AlSym
	Error string
}

func makeFleetitem[S any, Q any, R any, K any, X any](worker ReloadSrvPid[S, Q, R, K, X], reserved bool, upgrade AlSym, error string) FleetItem[S, Q, R, K, X] {
	return FleetItem[S, Q, R, K, X]{Worker: worker, Reserved: reserved, Upgrade: upgrade, Error: error}
}

// Scan workers against seen map in O(N) to detect duplicate pids.
// local
func fleetDupGo[S any, Q any, R any, K any, X any](workers []ReloadSrvPid[S, Q, R, K, X], seen map[ReloadSrvPid[S, Q, R, K, X]]bool) bool {
	if (workers == nil) {
		return nil
	} else {
		w := alHead(workers)
		if alHas(seen, w) {
			return true
		} else {
			return fleetDupGo(alTail(workers), alPut(seen, w, true))
		}
	}
}

// True when some pid occurs twice in the worker list in O(N).
// local
func fleetDupP[S any, Q any, R any, K any, X any](workers []ReloadSrvPid[S, Q, R, K, X]) bool {
	return fleetDupGo(workers, map[any]any{})
}

// Reserve and query every worker before starting migration; nil status is a failure, not a skip.
// local
// !caps: (!io !actors !try)
func fleetReserve[S any, Q any, R any, K any, X any](workers []ReloadSrvPid[S, Q, R, K, X], owner AlPid[AlSym], timeout int64, leaseMs int64, probeFirst bool, blocked bool, rev []FleetItem[S, Q, R, K, X]) []FleetItem[S, Q, R, K, X] {
	if (workers == nil) {
		return reverse(rev)
	} else {
		w := alHead(workers)
		status := func() any { if alTruthy(blocked) { return nil }; return reloadStatus(w, timeout) }()
		reserved := alAnd(
			(!(status == nil)),
			func() any {
				return requestSuspend(w, timeout, leaseMs, owner, (!alTruthy(probeFirst)))
			},
		)
		err := func() any {
			if alTruthy(blocked) {
				return ""
			} else if (status == nil) {
				return "worker status unavailable"
			} else if (!alTruthy(reserved)) {
				return "worker reservation failed"
			} else {
				return ""
			}
		}()
		row := makeFleetitem(w, reserved, alSym("not-attempted"), err)
		return fleetReserve(
			alTail(workers),
			owner,
			timeout,
			leaseMs,
			nil,
			alOr(blocked, func() any { return (!alTruthy(reserved)) }),
			alCons(row, rev),
		)
	}
}

// Find the first failed phase, retaining other workers' independent outcomes in the report.
// local
func fleetFirstError[S any, Q any, R any, K any, X any](items []FleetItem[S, Q, R, K, X]) string {
	if (items == nil) {
		return ""
	} else if (!(alEqual(fleetitemError(alHead(items)), ""))) {
		return fleetitemError(alHead(items))
	} else {
		return fleetFirstError(alTail(items))
	}
}

// Catch probe exceptions and verify the canary still serves the new version after the probe.
// local
// !caps: (!io !actors !try)
func fleetProbe[S any, Q any, R any, K any, X any](w ReloadSrvPid[S, Q, R, K, X], target AlSym, timeout int64, probe *func(ReloadSrvPid[S, Q, R, K, X]) res.Result[bool, string]) string {
	err := func() any {
		if (probe == nil) {
			return ""
		} else {
			tr := xaTry(
				func() any {
					return probe(w)
				},
			)
			if alEq(alAt(tr, 0), alSym("ok")) {
				_ = alAt(tr, 1)
				if false {
					if alTruthy(ok) {
						return ""
					} else {
						return "canary probe returned false"
					}
				}
				if false {
					return e
				}
				return nil
			} else {
				return tryErrStr(tr)
			}
		}
	}()
	if (!(alEqual(err, ""))) {
		return err
	} else {
		status := reloadStatus(w, timeout)
		if (status == nil) {
			return "canary status unavailable"
		} else if (!(alEq(target, reloadstatusVersion(status)))) {
			return "canary rolled back"
		} else {
			return ""
		}
	}
}

// Upgrade held workers; only the first canary is allowed to serve traffic before the decision.
// local
// !caps: (!io !actors !try)
func fleetMigrate[S any, Q any, R any, K any, X any](items []FleetItem[S, Q, R, K, X], owner AlPid[AlSym], target AlSym, extra X, timeout int64, leaseMs int64, canaryMs int64, probeFirst bool, probe *func(ReloadSrvPid[S, Q, R, K, X]) res.Result[bool, string], rev []FleetItem[S, Q, R, K, X]) []FleetItem[S, Q, R, K, X] {
	if (items == nil) {
		return reverse(rev)
	} else {
		row := alHead(items)
		w := fleetitemWorker(row)
		_ = requestUpgrade(w, target, extra, timeout, canaryMs, owner, nil)
		if false {
			return append(reverse(alCons(makeFleetitem(w, true, alSym("failed"), e), rev)), alTail(items))
		}
		if false {
			probeErr := func() any { if alTruthy(probeFirst) { return fleetProbe(w, target, timeout, probe) }; return "" }()
			err := func() any {
				if (alTruthy(probeFirst) &&
					(!(alTruthy(requestSuspend(w, timeout, leaseMs, owner, true)))) &&
					alEqual(probeErr, "")) {
					return "canary could not be held"
				} else {
					return probeErr
				}
			}()
			next := makeFleetitem(w, true, alSym("upgraded"), err)
			if alEqual(err, "") {
				return fleetMigrate(
					alTail(items),
					owner,
					target,
					extra,
					timeout,
					leaseMs,
					canaryMs,
					nil,
					probe,
					alCons(next, rev),
				)
			} else {
				return append(reverse(alCons(next, rev)), alTail(items))
			}
		}
		panic("non-exhaustive")
	}
}

// Ensure the held worker still belongs to this transaction when checking its version.
// local
// !caps: (!io !actors !try)
func requestFleetStatus[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], owner AlPid[AlSym], timeout int64) *ReloadStatus {
	return srvCallRpc(
		srv,
		SrvGetFleetStatus{Ref: 0, From: __from, Owner: owner},
		deadlineIn(timeout),
		nil,
		SrvStatusReply{Ref: _, Status: st},
		st,
	)
}

// Check every held worker and reject missing status or uncommitted versions before publication.
// local
// !caps: (!io !actors !try)
func fleetReady[S any, Q any, R any, K any, X any](items []FleetItem[S, Q, R, K, X], owner AlPid[AlSym], target AlSym, timeout int64, rev []FleetItem[S, Q, R, K, X]) []FleetItem[S, Q, R, K, X] {
	if (items == nil) {
		return reverse(rev)
	} else {
		row := alHead(items)
		w := fleetitemWorker(row)
		st := requestFleetStatus(w, owner, timeout)
		err := func() any {
			if (st == nil) {
				return "worker status unavailable before commit"
			} else if (!alTruthy(reloadstatusSuspended(st))) {
				return "worker lost its suspension before commit"
			} else if ((!(alEq(reloadstatusVersion(st), target))) || (!alTruthy(reloadstatusCanaryActive(st)))) {
				return "worker did not retain staged target version"
			} else {
				return ""
			}
		}()
		return fleetReady(
			alTail(items),
			owner,
			target,
			timeout,
			alCons(makeFleetitem(w, true, fleetitemUpgrade(row), err), rev),
		)
	}
}

// Ask the worker to restore its own saved entry and state, and distinguish failure from no-op.
// local
// !caps: (!io !actors !try)
func requestRestore[S any, Q any, R any, K any, X any](srv ReloadSrvPid[S, Q, R, K, X], owner AlPid[AlSym], timeout int64) AlSym {
	return srvCallRpc(
		srv,
		SrvRestoreSnapshot{Ref: 0, From: __from, Owner: owner},
		deadlineIn(timeout),
		alSym("restore-failed"),
		SrvRestored{Ref: _, Outcome: outcome},
		outcome,
	)
}

// Verify restore and resume independently, and report unavailable versions explicitly as nil.
// local
// !caps: (!io !actors !try)
func fleetFinish[S any, Q any, R any, K any, X any](items []FleetItem[S, Q, R, K, X], owner AlPid[AlSym], timeout int64, decision AlSym, rev []FleetWorkerOutcome) []FleetWorkerOutcome {
	if (items == nil) {
		return reverse(rev)
	} else {
		row := alHead(items)
		w := fleetitemWorker(row)
		reserved := fleetitemReserved(row)
		rollback := func() any { if (alTruthy(reserved) && alEq(decision, alSym("aborted"))) { return requestRestore(w, owner, timeout) }; return alSym("not-requested") }()
		status := reloadStatus(w, timeout)
		version := func() any { if (status == nil) { return nil }; return reloadstatusVersion(status) }()
		resumed := func() any {
			if (!alTruthy(reserved)) {
				return alSym("not-requested")
			} else if alEq(decision, alSym("unknown")) {
				return alSym("deferred-to-lease")
			} else if alTruthy(requestResume(w, timeout, owner, alEq(decision, alSym("committed")))) {
				return alSym("resumed")
			} else {
				return alSym("resume-failed")
			}
		}()
		outcome := makeFleetworkeroutcome(version, fleetitemUpgrade(row), rollback, resumed, fleetitemError(row))
		return fleetFinish(alTail(items), owner, timeout, decision, alCons(outcome, rev))
	}
}

// Count only explicit phase acknowledgements and mark unconfirmed cleanup in the report.
// local
func fleetSummary(rows []FleetWorkerOutcome, ups int64, backs int64, clean bool) (int64, int64, bool) {
	if (rows == nil) {
		return ups, backs, clean
	} else {
		row := alHead(rows)
		rb := fleetworkeroutcomeRollback(row)
		resume := fleetworkeroutcomeResume(row)
		return fleetSummary(
			alTail(rows),
			alWrap((ups + func() any { if alEq(fleetworkeroutcomeUpgrade(row), alSym("upgraded")) { return 1 }; return 0 }())),
			alWrap((backs + func() any { if (alEq(rb, alSym("restored")) || alEq(rb, alSym("already-restored"))) { return 1 }; return 0 }())),
			alAnd(
				clean,
				func() any {
					return ((!(alEq(rb, alSym("restore-failed")))) &&
						(!(alEq(resume, alSym("resume-failed")))) &&
						(!(fleetworkeroutcomeVersion(row) == nil)))
				},
			),
		)
	}
}

// Roll out atomically or canary-first. The fleet canary protects writes through the decision;
// once committed, individual workers do not roll back independently. Invalid requests return Err.
// Attempted rollouts return a report in input order. Committed and completed differ if registry
// publication succeeded but a worker's resume could not be confirmed.
// !caps: (!io !actors !try)
func reloadFleetUpgrade[S any, Q any, R any, K any, X any](reg ReloadRegPid[S, Q, R, K, X], workers []ReloadSrvPid[S, Q, R, K, X], target AlSym, extra X, strategy AlSym, timeoutMs int64, canaryMs int64, probe *func(ReloadSrvPid[S, Q, R, K, X]) res.Result[bool, string]) res.Result[FleetUpgradeReport, string] {
	if (workers == nil) {
		return res.err("reload-fleet-upgrade: empty worker fleet")
	} else if (!(alEq(strategy, alSym("atomic")) || alEq(strategy, alSym("canary")))) {
		return res.err("reload-fleet-upgrade: unknown strategy")
	} else if alTruthy(fleetDupP(workers)) {
		return res.err("reload-fleet-upgrade: duplicate worker pid")
	} else {
		var owner AlPid[AlSym] = spawn(
			func() any {
				return alSym("fleet-token")
			},
			nil,
		)
		timeout := func() any { if (timeoutMs <= 0) { return 5000 }; return boundedMs(timeoutMs, 5000) }()
		leaseMs := boundedMs((30000 + ((8 + (10 * alLen(workers))) * timeout)), 86400000)
		canary := alEq(strategy, alSym("canary"))
		old := reloadCurrentVersion(reg)
		reserved := fleetReserve(workers, owner, timeout, leaseMs, canary, nil, nil)
		migrated := func() any { if alEqual(fleetFirstError(reserved), "") { return fleetMigrate(reserved, owner, target, extra, timeout, leaseMs, canaryMs, canary, probe, nil) }; return reserved }()
		ready := func() any { if alEqual(fleetFirstError(migrated), "") { return fleetReady(migrated, owner, target, timeout, nil) }; return migrated }()
		reason := fleetFirstError(ready)
		decision := func() any { if alEqual(reason, "") { return regCommitFleet(reg, owner, target, timeout) }; return alSym("aborted") }()
		committed := alEq(decision, alSym("committed"))
		rows := fleetFinish(ready, owner, timeout, decision, nil)
		up, back, clean := fleetSummary(rows, 0, 0, true)
		err := func() any {
			if (!(alEqual(reason, ""))) {
				return reason
			} else if alEq(decision, alSym("unknown")) {
				return "registry decision unconfirmed; cleanup deferred to lease"
			} else if (!alTruthy(committed)) {
				return "registry rejected commit"
			} else if (!alTruthy(clean)) {
				return "worker cleanup unconfirmed"
			} else {
				return ""
			}
		}()
		if (alTruthy(committed) && alTruthy(clean)) {
			otp.genCast(reg, RegForgetFleet{Owner: owner})
		}
		regRecordAudit(
			reg,
			func() any { if alTruthy(committed) { return alSym("fleet-upgrade") }; return alSym("fleet-abort") }(),
			old,
			target,
			func() any { if alTruthy(committed) { return alSym("ok") }; return alSym("aborted") }(),
			alCat(err, "; restored=", alStr(back)),
		)
		return res.ok(
			makeFleetupgradereport(
				strategy,
				target,
				up,
				back,
				committed,
				alAnd(committed, func() any { return clean }),
				err,
				rows,
			),
		)
	}
}

