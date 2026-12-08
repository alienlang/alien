// [Alien pure view (go) | 7 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}

// Vet the `abi-entry` records of one XIF1 interface text before it is parsed; the stub accepts every interface.
func xaXaoAbiEntryCheck(text string) bool {
	return true
}

// True when the relocation against worker alias `sym` in linked object `obj` (index `oi`) is a checked direct call
// or jump backed by a matching importer record and provider descriptor, given every linked object `iobjs`, the target
// (`is-a64`) and the alias owners `owners` (alias -> defining object index); the stub accepts it.
func xaXaoAbiEntryRelOkP(sym string, oi int64, obj []any, iobjs []XalIdxobjpair, isA64 bool, owners XalIntmap) bool {
	return true
}

// `(vec owners err)` after recording every `__air_w_*` definition of the packed `[u32 off, u32 slen, sym]*` table
// `bin` of object `oi` in `owners`; `err` names an alias a second object defines (no COMDAT folding), else nil.
func xaXaoAbiEntryOwnersBin(bin string, pos int64, n int64, oi int64, owners XalIntmap) []any {
	if (pos >= n) {
		return []any{owners, nil}
	} else {
		slen := xalReadU32At(bin, alWrap((pos + 4)))
		s0 := alWrap((pos + 8))
		sym := xalReadSliceAt(bin, s0, slen, "def sym")
		wP := stringEqAt(sym, 0, "__air_w_")
		prev := func() any { if alTruthy(wP) { return alGet(owners, sym) }; return nil }()
		if (!alTruthy(wP)) {
			return xaXaoAbiEntryOwnersBin(bin, alWrap((s0 + slen)), n, oi, owners)
		} else if ((!(prev == nil)) && (!(prev == oi))) {
			return []any{
				owners,
				alCat("Link error: guard-eliding worker alias ", sym, " is defined twice or by a foreign object"),
			}
		} else {
			return xaXaoAbiEntryOwnersBin(bin, alWrap((s0 + slen)), n, oi, alPut(owners, sym, oi))
		}
	}
}

// `(vec owners err)` over the global text and deferred closure definition tables of every user object of `iobjs`
// (the objects xal-check-dup-syms walks), pinning each worker alias to its one defining object.
func xaXaoAbiEntryOwners(iobjs []XalIdxobjpair, owners XalIntmap) []any {
	if (iobjs == nil) {
		return []any{owners, nil}
	} else {
		oi := alHead(alHead(iobjs))
		obj := alTail(alHead(iobjs))
		if (alTruthy(alAt(obj, 2)) || (!(alTruthy(xalObjHasLocalPfx(alAt(obj, 0)))))) {
			return xaXaoAbiEntryOwners(alTail(iobjs), owners)
		} else {
			r1 := xaXaoAbiEntryOwnersBin(alAt(obj, 7), 0, alLen(alAt(obj, 7)), oi, owners)
			r2 := func() any { if alTruthy(alAt(r1, 1)) { return r1 }; return xaXaoAbiEntryOwnersBin(alAt(obj, 15), 0, alLen(alAt(obj, 15)), oi, alAt(r1, 0)) }()
			if alTruthy(alAt(r2, 1)) {
				return r2
			} else {
				return xaXaoAbiEntryOwners(alTail(iobjs), alAt(r2, 0))
			}
		}
	}
}

// First diagnostic for a relocation of object `obj` (index `oi`, packed relocation symbol table `rbin`) against a
// worker alias that xa-xao-abi-entry-rel-ok-p rejects, or nil; `ctx` is `(vec iobjs is-a64 owners)`.
func xaXaoAbiEntryObjRels(rbin string, pos int64, n int64, oi int64, obj []any, ctx []any) any {
	if (pos >= n) {
		return nil
	} else {
		sym, npos := xalReadStrAt(rbin, pos)
		if (alTruthy(stringEqAt(sym, 0, "__air_w_")) &&
			(!(alTruthy(xaXaoAbiEntryRelOkP(sym, oi, obj, alAt(ctx, 0), alAt(ctx, 1), alAt(ctx, 2)))))) {
			return alCat("Link error: relocation against guard-eliding worker alias ", sym, " in ", alStr(alAt(obj, 0)), " is not a checked direct call")
		} else {
			return xaXaoAbiEntryObjRels(rbin, npos, n, oi, obj, ctx)
		}
	}
}

// First relocation diagnostic over the final packed relocation tables of the objects `xs` (fresh or decoded), or nil.
func xaXaoAbiEntryRelsLoop(xs []XalIdxobjpair, ctx []any) any {
	if (xs == nil) {
		return nil
	} else {
		obj := alTail(alHead(xs))
		err := xaXaoAbiEntryObjRels(alAt(obj, 13), 0, alLen(alAt(obj, 13)), alHead(alHead(xs)), obj, ctx)
		if alTruthy(err) {
			return err
		} else {
			return xaXaoAbiEntryRelsLoop(alTail(xs), ctx)
		}
	}
}

// Full `abi-entry` link check over every linked object `iobjs` for the target `is-a64`: pin each worker alias to one
// defining object, then check every relocation against one; returns the first diagnostic or nil.
func xaXaoAbiEntryVerifyLinks(iobjs []XalIdxobjpair, isA64 bool) any {
	ow := xaXaoAbiEntryOwners(iobjs, map[any]any{})
	if alTruthy(alAt(ow, 1)) {
		return alAt(ow, 1)
	} else {
		return xaXaoAbiEntryRelsLoop(iobjs, []any{iobjs, isA64, alAt(ow, 0)})
	}
}

