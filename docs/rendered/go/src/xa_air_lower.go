// [Alien pure view (go) | 933 fns, 0 structs | 0 effectful]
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
func alVecRef(v any, i int64) any { return alAt(v, i) }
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
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// List of SSA variable names, diagnostic messages, or reserved identifier strings.
type XaAirLStrList = []string

// List of generated or parameter symbol names in AST lowering.
type XaAirLSymList = []AlSym

// Pair of AIR-H opcode strings for compound accessor expansions (`cadr`/`cddr`/etc.).
type XaAirLStrPair = struct{ Head string; Tail string }

// String-to-string lookup map used by lowering environments and kind maps.
type XaAirLStrMap = map[string]string

// String membership set used by Tarjan SCC and f64 box-elision analyses.
type XaAirLStrSet = map[string]bool

// Function-name to effect-bitmask map used by interprocedural effect summarization.
type XaAirLEffMap = map[string]int64

// Check whether an integer fits in the signed 61-bit tagged fixnum range ([-2^60, 2^60-1]).
func xaAirLFixnumFits(n any) bool {
	return ((n >= -1152921504606846976) && (n <= 1152921504606846975))
}

// Test whether a value is a symbol whose print name equals the target string.
func xaAirLSymEq(s any, target string) bool {
	return (symbolp(s) && alEqual(symbolToString(s), target))
}

// Extract the leading symbol name of a list form as a string, or nil for non-symbol heads.
func xaAirLHeadName(expr any) any {
	if (pairp(expr) && symbolp(alHead(expr))) {
		return symbolToString(alHead(expr))
	} else {
		return nil
	}
}

// Concatenate verifier error entries into a single `; `-delimited diagnostic string.
func xaAirLJoinErrs(errs any, acc string) string {
	if (errs == nil) {
		return acc
	} else if pairp(errs) {
		hd := alHead(errs)
		s := func() any { if stringp(hd) { return hd }; return alStr(hd) }()
		nxt := func() any { if alEqual(acc, "") { return s }; return xaCat3(acc, "; ", s) }()
		return xaAirLJoinErrs(alTail(errs), nxt)
	} else {
		s := func() any { if stringp(errs) { return errs }; return alStr(errs) }()
		if alEqual(acc, "") {
			return s
		} else {
			return xaCat3(acc, "; ", s)
		}
	}
}

// Build an AIR return-type list containing the requested count of `val` entries.
func xaAirLNVals(n int64, acc XaAirLStrList) XaAirLStrList {
	if (n <= 0) {
		return acc
	} else {
		return xaAirLNVals(alWrap((n - 1)), alCons("val", acc))
	}
}

// Take the first N elements of a list, padding missing tail slots with nil.
func xaAirLTakeN(xs []any, n int64, acc []any) []any {
	if (n <= 0) {
		return reverse(acc)
	} else if (xs == nil) {
		return xaAirLTakeN(nil, alWrap((n - 1)), alCons(nil, acc))
	} else {
		return xaAirLTakeN(alTail(xs), alWrap((n - 1)), alCons(alHead(xs), acc))
	}
}

// Wrap SSA variable names into `(var <name>)` AIR instruction operands.
func xaAirLMapVars(vnames XaAirLStrList, acc []any) []any {
	if (vnames == nil) {
		return reverse(acc)
	} else {
		return xaAirLMapVars(alTail(vnames), alCons([]any{alSym("var"), alHead(vnames)}, acc))
	}
}

// Recognize `!`-prefixed capability or annotation symbols (length > 1, leading `!`).
func xaAirLBangSymP(x any) bool {
	return (symbolp(x) &&
		alTruthy(func() any {
			s := symbolToString(x)
			return ((alLen(s) > 1) && (alAt(s, 0) == 33))
		}()))
}

// Check that a syntactic keyword is not shadowed by a lexical binding or user function.
func xaAirLKwFreeP(nm string, env any, fnSigs any) bool {
	return ((xaSbHasP(nm, env) == nil) && (xaSbHasP(nm, fnSigs) == nil))
}

// State vector: 5-slot hot (vec vid insts-rev blk-hdr fblks cold) + 25-slot cold
// Hot slots:
//  0: next-vid          1: cur-binsts-rev    2: blk-hdr (nil or (vec bname bparams battrs))
//  3: finished-blks-rev 4: cold (25 slots)
// Cold slots:
//  0: cur-fn            1: cur-arity         2: cur-ret-count     3: fn-sigs
//  4: data-tbl          5: data-rev          6: next-data-id      7: next-bid
//  8: used-names        9: loop-hdr-p       10: arena-depth      11: catch-stack
//  12: req-caps         13: fn-caps          14: ret-guards       15: (self-target . pguards)
//  16: pure-clo-p       17: is-main-p        18: next-lam-id      19: lifted-fns-rev
//  20: setq-names       21: mut-keys         22: mut-vals         23: next-mut-id
//  24: root-fn
func xaAirLMkSt(fnSigs any, dataTbl any, dataRev any, nextDataId any) any {
	return []any{
		0,
		nil,
		nil,
		nil,
		[]any{
			nil,
			0,
			1,
			fnSigs,
			dataTbl,
			dataRev,
			nextDataId,
			0,
			map[any]any{},
			nil,
			0,
			nil,
			0,
			0,
			nil,
			alCons("entry", nil),
			nil,
			nil,
			0,
			nil,
			nil,
			nil,
			nil,
			0,
			nil,
			nil,
		},
	}
}

// Read the name of the function currently being lowered from cold state.
func xaAirLStFn(st any) any {
	return alVecRef(alVecRef(st, 4), 0)
}

// Read the parameter count of the function currently being lowered.
func xaAirLStArity(st any) any {
	return alVecRef(alVecRef(st, 4), 1)
}

// Read the declared or inferred return arity of the current function (negative means callee-forwarded).
func xaAirLStRetcnt(st any) any {
	return alVecRef(alVecRef(st, 4), 2)
}

// Read the module function signature map (`name -> (arity retcnt caps ret-guards)`).
func xaAirLStFnsigs(st any) any {
	return alVecRef(alVecRef(st, 4), 3)
}

// Read the deduplication map from interned constant keys to module data labels.
func xaAirLStDatatbl(st any) any {
	return alVecRef(alVecRef(st, 4), 4)
}

// Read the reversed list of interned module data entries emitted so far.
func xaAirLStDatarev(st any) any {
	return alVecRef(alVecRef(st, 4), 5)
}

// Read the next sequential counter for interned module data labels.
func xaAirLStDataid(st any) any {
	return alVecRef(alVecRef(st, 4), 6)
}

// Read the next SSA value counter used to mint fresh virtual register names.
func xaAirLStVid(st any) any {
	return alVecRef(st, 0)
}

// Read the next basic-block counter used to mint fresh block labels.
func xaAirLStBid(st any) any {
	return alVecRef(alVecRef(st, 4), 7)
}

// Read the set of reserved SSA names (such as parameters) that fresh value IDs must avoid.
func xaAirLStUsed(st any) any {
	return alVecRef(alVecRef(st, 4), 8)
}

// Read the label of the currently open basic block, or nil when no block is open.
func xaAirLStBname(st any) any {
	h := alVecRef(st, 2)
	if (h == nil) {
		return nil
	} else {
		return alVecRef(h, 0)
	}
}

// Read the SSA block-parameter list of the currently open basic block.
func xaAirLStBparams(st any) any {
	h := alVecRef(st, 2)
	if (h == nil) {
		return nil
	} else {
		return alVecRef(h, 1)
	}
}

// Read the reversed instruction list accumulated in the currently open basic block.
func xaAirLStBinsts(st any) any {
	return alVecRef(st, 1)
}

// Read the attribute list (e.g. `cold`, `handler`) of the currently open basic block.
func xaAirLStBattrs(st any) any {
	h := alVecRef(st, 2)
	if (h == nil) {
		return nil
	} else {
		return alVecRef(h, 2)
	}
}

// Read the reversed list of finalized raw basic blocks for the current function.
func xaAirLStFblks(st any) any {
	return alVecRef(st, 3)
}

// Read whether a self-tail-call back-edge was emitted, requiring a `loop-header` block attribute.
func xaAirLStLoophdr(st any) any {
	return alVecRef(alVecRef(st, 4), 9)
}

// Read the current lexical nesting depth of enclosing `with-arena` regions.
func xaAirLStAdepth(st any) any {
	return alVecRef(alVecRef(st, 4), 10)
}

// Read the stack of lexically enclosing `catch-return` frames for local early-return lowering.
func xaAirLStCstack(st any) any {
	return alVecRef(alVecRef(st, 4), 11)
}

// Read the bitmask of capabilities dynamically required by instructions lowered in the current function.
func xaAirLStRcaps(st any) any {
	return alVecRef(alVecRef(st, 4), 12)
}

// Read the declared capability bitmask of the function currently being lowered.
func xaAirLStFncaps(st any) any {
	return alVecRef(alVecRef(st, 4), 13)
}

// Read the per-slot return type guard kinds enforced before returning from the current function.
func xaAirLStRetguards(st any) any {
	return alVecRef(alVecRef(st, 4), 14)
}

// Read the target block label for self-tail-call jumps (`entry` or `body_0` after parameter guards).
func xaAirLStSelftgt(st any) any {
	return alHead(alVecRef(alVecRef(st, 4), 15))
}

// Read the per-parameter scalar guard kinds re-enforced on self-tail-call back-edges, or nil when none exist.
func xaAirLStPguards(st any) any {
	return alTail(alVecRef(alVecRef(st, 4), 15))
}

// Read whether closures in this module are statically verified pure (omitting `dyn` caps on calls).
func xaAirLStPureclop(st any) any {
	return alVecRef(alVecRef(st, 4), 16)
}

// Read whether the function currently being lowered is the synthetic top-level entry function.
func xaAirLStIsmainp(st any) any {
	return alVecRef(alVecRef(st, 4), 17)
}

// Read the next sequential counter for naming lifted `lambda` functions.
func xaAirLStLamid(st any) any {
	return alVecRef(alVecRef(st, 4), 18)
}

// Read the reversed list of lifted `lambda` AIR functions accumulated across the module.
func xaAirLStLifted(st any) any {
	return alVecRef(alVecRef(st, 4), 19)
}

// Read the set of variable names assigned via `__xa_setq` anywhere in the current function.
func xaAirLStSetqnames(st any) any {
	return alVecRef(alVecRef(st, 4), 20)
}

// Read the ordered list of active mutable-variable keys threaded as implicit SSA block parameters.
func xaAirLStMutkeys(st any) any {
	return alVecRef(alVecRef(st, 4), 21)
}

// Read the map from active mutable-variable keys to their current SSA value names.
func xaAirLStMutvals(st any) any {
	return alVecRef(alVecRef(st, 4), 22)
}

// Read the next disambiguating ID counter for unique mutable-variable keys (`name@id`).
func xaAirLStMutid(st any) any {
	return alVecRef(alVecRef(st, 4), 23)
}

// Read the enclosing top-level function name used to namespace lifted lambda symbols.
func xaAirLStRootfn(st any) any {
	return alVecRef(alVecRef(st, 4), 24)
}

// Read the current function's FBIP linear-ownership SSA variable maps `(rlin mlin vlin)`, or nil.
func xaAirLStFbip(st any) any {
	return alVecRef(alVecRef(st, 4), 25)
}

// Rebuild the hot 5-slot lowering state vector with a replacement cold state vector.
func xaAirLStWithCold(st any, ncold any) any {
	return []any{alVecRef(st, 0), alVecRef(st, 1), alVecRef(st, 2), alVecRef(st, 3), ncold}
}

// Reset per-function lowering state (blocks, counters, caps, mutables) while preserving module-wide data
// and lifted lambdas.
func xaAirLStResetFn(st any, fname any, arity any, retcnt any, used any, fnCaps any, retGuards any, selfTgt any, pguards any) any {
	c := alVecRef(st, 4)
	return []any{
		0,
		nil,
		nil,
		nil,
		[]any{
			fname,
			arity,
			retcnt,
			alVecRef(c, 3),
			alVecRef(c, 4),
			alVecRef(c, 5),
			alVecRef(c, 6),
			0,
			used,
			nil,
			0,
			nil,
			0,
			fnCaps,
			retGuards,
			alCons(selfTgt, pguards),
			alVecRef(c, 16),
			alVecRef(c, 17),
			alVecRef(c, 18),
			alVecRef(c, 19),
			alVecRef(c, 20),
			nil,
			map[any]any{},
			0,
			alVecRef(c, 24),
			nil,
		},
	}
}

// Replace the currently open basic block header and instruction list in the lowering state.
func xaAirLStSetBlk(st any, bname any, bparams any, binsts any, battrs any) any {
	hdr := func() any { if ((bname == nil) && (bparams == nil) && (battrs == nil)) { return nil }; return []any{bname, bparams, battrs} }()
	return []any{alVecRef(st, 0), binsts, hdr, alVecRef(st, 3), alVecRef(st, 4)}
}

// Prepend a closed raw block to the function's finished block list and clear the open block.
func xaAirLStAddFblk(st any, fblk any) any {
	return []any{alVecRef(st, 0), nil, nil, alCons(fblk, alVecRef(st, 3)), alVecRef(st, 4)}
}

// Update both the next SSA value counter and the reserved-names map.
func xaAirLStSetVid(st any, vid any, used any) any {
	c := alVecRef(st, 4)
	return []any{
		vid,
		alVecRef(st, 1),
		alVecRef(st, 2),
		alVecRef(st, 3),
		[]any{
			alVecRef(c, 0),
			alVecRef(c, 1),
			alVecRef(c, 2),
			alVecRef(c, 3),
			alVecRef(c, 4),
			alVecRef(c, 5),
			alVecRef(c, 6),
			alVecRef(c, 7),
			used,
			alVecRef(c, 9),
			alVecRef(c, 10),
			alVecRef(c, 11),
			alVecRef(c, 12),
			alVecRef(c, 13),
			alVecRef(c, 14),
			alVecRef(c, 15),
			alVecRef(c, 16),
			alVecRef(c, 17),
			alVecRef(c, 18),
			alVecRef(c, 19),
			alVecRef(c, 20),
			alVecRef(c, 21),
			alVecRef(c, 22),
			alVecRef(c, 23),
			alVecRef(c, 24),
			alVecRef(c, 25),
		},
	}
}

// Advance the hot SSA value counter without reallocating the cold state vector.
func xaAirLStSetVidOnly(st any, vid any) any {
	return []any{vid, alVecRef(st, 1), alVecRef(st, 2), alVecRef(st, 3), alVecRef(st, 4)}
}

// Atomically advance the SSA value counter and prepend an emitted instruction to the open block.
func xaAirLStSetVidInst(st any, vid any, ins any) any {
	return []any{vid, alCons(ins, alVecRef(st, 1)), alVecRef(st, 2), alVecRef(st, 3), alVecRef(st, 4)}
}

// Prepend an instruction onto the currently open basic block's reversed instruction list.
func xaAirLStPushInst(st any, ins any) any {
	return []any{
		alVecRef(st, 0),
		alCons(ins, alVecRef(st, 1)),
		alVecRef(st, 2),
		alVecRef(st, 3),
		alVecRef(st, 4),
	}
}

// Update the next basic-block ID counter in the cold lowering state.
func xaAirLStSetBid(st any, bid any) any {
	c := alVecRef(st, 4)
	return xaAirLStWithCold(st, vecSet(c, 7, bid))
}

// Update the module interned-data lookup table, reversed entry list, and next data ID counter.
func xaAirLStSetData(st any, dataTbl any, dataRev any, dataId any) any {
	c := alVecRef(st, 4)
	return xaAirLStWithCold(
		st,
		[]any{
			alVecRef(c, 0),
			alVecRef(c, 1),
			alVecRef(c, 2),
			alVecRef(c, 3),
			dataTbl,
			dataRev,
			dataId,
			alVecRef(c, 7),
			alVecRef(c, 8),
			alVecRef(c, 9),
			alVecRef(c, 10),
			alVecRef(c, 11),
			alVecRef(c, 12),
			alVecRef(c, 13),
			alVecRef(c, 14),
			alVecRef(c, 15),
			alVecRef(c, 16),
			alVecRef(c, 17),
			alVecRef(c, 18),
			alVecRef(c, 19),
			alVecRef(c, 20),
			alVecRef(c, 21),
			alVecRef(c, 22),
			alVecRef(c, 23),
			alVecRef(c, 24),
			alVecRef(c, 25),
		},
	)
}

// Mark the current function as having a self-tail-call back-edge so its target block gets `loop-header`.
func xaAirLStSetLoophdr(st any) any {
	c := alVecRef(st, 4)
	return xaAirLStWithCold(st, vecSet(c, 9, true))
}

// Update the active `with-arena` nesting depth in the lowering state.
func xaAirLStSetAdepth(st any, ad any) any {
	c := alVecRef(st, 4)
	return xaAirLStWithCold(st, vecSet(c, 10, ad))
}

// Replace the active lexical `catch-return` handler stack in the lowering state.
func xaAirLStSetCstack(st any, cs any) any {
	c := alVecRef(st, 4)
	return xaAirLStWithCold(st, vecSet(c, 11, cs))
}

// Bitwise-OR a required capability bitmask into the current function's observed capability set.
func xaAirLStAddCap(st any, capBit any) any {
	c := alVecRef(st, 4)
	if ((alVecRef(c, 12) & capBit) == capBit) {
		return st
	} else {
		return xaAirLStWithCold(st, vecSet(c, 12, (alVecRef(c, 12) | capBit)))
	}
}

// Configure per-function lowering options: immutable module-wide pure-closure mode, entry-function flag, `setq` set,
// and root function name.
func xaAirLStSetOpts(st any, pureCloP any, isMainP any, setqNames any, rootFn any) any {
	c := alVecRef(st, 4)
	return xaAirLStWithCold(
		st,
		[]any{
			alVecRef(c, 0),
			alVecRef(c, 1),
			alVecRef(c, 2),
			alVecRef(c, 3),
			alVecRef(c, 4),
			alVecRef(c, 5),
			alVecRef(c, 6),
			alVecRef(c, 7),
			alVecRef(c, 8),
			alVecRef(c, 9),
			alVecRef(c, 10),
			alVecRef(c, 11),
			alVecRef(c, 12),
			alVecRef(c, 13),
			alVecRef(c, 14),
			alVecRef(c, 15),
			pureCloP,
			isMainP,
			alVecRef(c, 18),
			alVecRef(c, 19),
			setqNames,
			alVecRef(c, 21),
			alVecRef(c, 22),
			alVecRef(c, 23),
			rootFn,
			alVecRef(c, 25),
		},
	)
}

// Set the current function's FBIP linear-ownership SSA variable maps `(rlin mlin vlin)`.
func xaAirLStSetFbip(st any, fbipVars any) any {
	c := alVecRef(st, 4)
	return xaAirLStWithCold(st, vecSet(c, 25, fbipVars))
}

// Update the SSA mutable-variable threading state (key order, key-to-SSA map, and key counter).
func xaAirLStSetMut(st any, mutKeys any, mutVals any, mutId any) any {
	c := alVecRef(st, 4)
	return xaAirLStWithCold(
		st,
		[]any{
			alVecRef(c, 0),
			alVecRef(c, 1),
			alVecRef(c, 2),
			alVecRef(c, 3),
			alVecRef(c, 4),
			alVecRef(c, 5),
			alVecRef(c, 6),
			alVecRef(c, 7),
			alVecRef(c, 8),
			alVecRef(c, 9),
			alVecRef(c, 10),
			alVecRef(c, 11),
			alVecRef(c, 12),
			alVecRef(c, 13),
			alVecRef(c, 14),
			alVecRef(c, 15),
			alVecRef(c, 16),
			alVecRef(c, 17),
			alVecRef(c, 18),
			alVecRef(c, 19),
			alVecRef(c, 20),
			mutKeys,
			mutVals,
			mutId,
			alVecRef(c, 24),
			alVecRef(c, 25),
		},
	)
}

// Update module-wide function signatures, lambda counter, and lifted lambda list.
func xaAirLStSetLam(st any, fnSigs any, lamId any, liftedFns any) any {
	c := alVecRef(st, 4)
	return xaAirLStWithCold(
		st,
		[]any{
			alVecRef(c, 0),
			alVecRef(c, 1),
			alVecRef(c, 2),
			fnSigs,
			alVecRef(c, 4),
			alVecRef(c, 5),
			alVecRef(c, 6),
			alVecRef(c, 7),
			alVecRef(c, 8),
			alVecRef(c, 9),
			alVecRef(c, 10),
			alVecRef(c, 11),
			alVecRef(c, 12),
			alVecRef(c, 13),
			alVecRef(c, 14),
			alVecRef(c, 15),
			alVecRef(c, 16),
			alVecRef(c, 17),
			lamId,
			liftedFns,
			alVecRef(c, 20),
			alVecRef(c, 21),
			alVecRef(c, 22),
			alVecRef(c, 23),
			alVecRef(c, 24),
			alVecRef(c, 25),
		},
	)
}

// Construct a fresh per-function lowering state for a lifted `lambda` while sharing module data and
// lambda counters.
func xaAirLStMkLam(st any, lamName any, arity any, retcnt any, fnSigs0 any, rguards any, selfTgt any, pguards any, nlamId any, sq any, root0 any, used0 any) any {
	c := alVecRef(st, 4)
	return []any{
		0,
		nil,
		nil,
		nil,
		[]any{
			lamName,
			arity,
			retcnt,
			fnSigs0,
			alVecRef(c, 4),
			alVecRef(c, 5),
			alVecRef(c, 6),
			0,
			used0,
			nil,
			0,
			nil,
			0,
			alVecRef(c, 13),
			rguards,
			alCons(selfTgt, pguards),
			alVecRef(c, 16),
			nil,
			nlamId,
			alVecRef(c, 19),
			sq,
			nil,
			map[any]any{},
			0,
			root0,
			nil,
		},
	}
}

// Restore the enclosing function's lowering state after compiling a lambda, merging back data,
// signatures, and lifted lambdas.
func xaAirLStRestoreLam(st any, stEnd any, fnSigs1 any, nlifted any) any {
	c := alVecRef(st, 4)
	return xaAirLStWithCold(
		st,
		[]any{
			alVecRef(c, 0),
			alVecRef(c, 1),
			alVecRef(c, 2),
			fnSigs1,
			xaAirLStDatatbl(stEnd),
			xaAirLStDatarev(stEnd),
			xaAirLStDataid(stEnd),
			alVecRef(c, 7),
			alVecRef(c, 8),
			alVecRef(c, 9),
			alVecRef(c, 10),
			alVecRef(c, 11),
			alVecRef(c, 12),
			alVecRef(c, 13),
			alVecRef(c, 14),
			alVecRef(c, 15),
			alVecRef(c, 16),
			alVecRef(c, 17),
			xaAirLStLamid(stEnd),
			nlifted,
			alVecRef(c, 20),
			alVecRef(c, 21),
			alVecRef(c, 22),
			alVecRef(c, 23),
			alVecRef(c, 24),
			alVecRef(c, 25),
		},
	)
}

// Scan forward from the value counter until finding a prefixed SSA name absent from the reserved set.
func xaAirLFreshValLoop(pfx any, vid any, used any) any {
	cand := alCat(pfx, numberToString(vid))
	if (alHas(used, cand) == nil) {
		return alCons(cand, alWrap((vid + 1)))
	} else {
		return xaAirLFreshValLoop(pfx, alWrap((vid + 1)), used)
	}
}

// Allocate a single fresh SSA variable name and advance the lowering state's value counter.
func xaAirLFreshVal(pfx any, st any) any {
	r := xaAirLFreshValLoop(pfx, xaAirLStVid(st), xaAirLStUsed(st))
	return alCons(alHead(r), xaAirLStSetVidOnly(st, alTail(r)))
}

// Allocate a sequence of fresh SSA variable names for multi-value destinations or block parameters.
func xaAirLFreshValsLoop(pfx any, n any, st any, acc any) any {
	if (n <= 0) {
		return alCons(reverse(acc), st)
	} else {
		vr := xaAirLFreshVal(pfx, st)
		return xaAirLFreshValsLoop(pfx, alWrap((n - 1)), alTail(vr), alCons(alHead(vr), acc))
	}
}

// Allocate a fresh basic-block label and advance the lowering state's block counter.
func xaAirLFreshBlk(pfx any, st any) any {
	bid := xaAirLStBid(st)
	nm := alCat(pfx, numberToString(bid))
	st1 := xaAirLStSetBid(st, alWrap((bid + 1)))
	return alCons(nm, st1)
}

// Deduplicate a constant payload into module data, returning an existing label on hit or allocating a new entry.
func xaAirLInternData(pfx any, kind any, key any, payload any, st any) any {
	tbl := xaAirLStDatatbl(st)
	lbl0 := alGet(tbl, key)
	if (!(lbl0 == nil)) {
		return alCons(lbl0, st)
	} else {
		did := xaAirLStDataid(st)
		lbl := alCat(pfx, numberToString(did))
		ntbl := alPut(tbl, key, lbl)
		ndata := alCons([]any{lbl, kind, payload}, xaAirLStDatarev(st))
		st1 := xaAirLStSetData(st, ntbl, ndata, alWrap((did + 1)))
		return alCons(lbl, st1)
	}
}

// Push vector elements `i..n-1` onto the bounded-size traversal stack `stk` tail-recursively.
func xaAirLSmallVecPush(v any, i any, n any, stk any) any {
	if (i >= n) {
		return stk
	} else {
		return xaAirLSmallVecPush(v, alWrap((i + 1)), n, alCons(alVecRef(v, i), stk))
	}
}

// Tail-recursively check whether an S-expression datum (pairs and vectors) contains at most `rem` nodes.
func xaAirLSmallSexpP(cur any, stk any, rem any) any {
	if (rem <= 0) {
		return nil
	} else if pairp(cur) {
		return xaAirLSmallSexpP(alHead(cur), alCons(alTail(cur), stk), alWrap((rem - 1)))
	} else if vecp(cur) {
		n := alLen(cur)
		if (n >= rem) {
			return nil
		} else if (n == 0) {
			if (stk == nil) {
				return true
			} else {
				return xaAirLSmallSexpP(alHead(stk), alTail(stk), alWrap((rem - 1)))
			}
		} else {
			return xaAirLSmallSexpP(alVecRef(cur, 0), xaAirLSmallVecPush(cur, 1, n, stk), alWrap((rem - 1)))
		}
	} else if (stk == nil) {
		return true
	} else {
		return xaAirLSmallSexpP(alHead(stk), alTail(stk), alWrap((rem - 1)))
	}
}

// Encode a capability bitmask into AIR `cap` or `caps` instruction attributes (collapsing mask 6 to `fs`).
func xaAirLCapsAttrs(mask any) any {
	if (mask == 0) {
		return nil
	} else if (mask == 6) {
		return []any{[]any{"cap", "fs"}}
	} else {
		names := xaAirCapNames(mask)
		if (pairp(names) && (alTail(names) == nil)) {
			return []any{[]any{"cap", alHead(names)}}
		} else {
			return []any{[]any{"caps", mask}}
		}
	}
}

// Open a new basic block with empty instructions, explicit parameters, and attributes.
func xaAirLOpenBlk(bname any, bparams any, battrs any, st any) any {
	return xaAirLStSetBlk(st, bname, bparams, nil, battrs)
}

// Append a constructed AIR instruction to the currently open basic block.
func xaAirLEmitInst(ins any, st any) any {
	return xaAirLStPushInst(st, ins)
}

// Finalize the open basic block with a terminator, reversing its instructions into program order.
func xaAirLCloseBlk(term any, st any) any {
	fblk := []any{
		xaAirLStBname(st),
		xaAirLStBparams(st),
		reverse(xaAirLStBinsts(st)),
		term,
		xaAirLStBattrs(st),
	}
	return xaAirLStAddFblk(st, fblk)
}

// Emit a single-result AIR instruction with a fresh SSA destination and no attributes.
func xaAirLEmit1(pfx any, ty any, op any, args any, st any) any {
	vr := xaAirLFreshValLoop(pfx, xaAirLStVid(st), xaAirLStUsed(st))
	vn := alHead(vr)
	ins := xaAirMkInst([]any{[]any{vn, ty}}, op, args, nil, nil, nil)
	return alCons(vn, xaAirLStSetVidInst(st, alTail(vr), ins))
}

// Emit a single-result AIR instruction with a fresh SSA destination and explicit attributes.
func xaAirLEmit1Attrs(pfx any, ty any, op any, args any, attrs any, st any) any {
	vr := xaAirLFreshValLoop(pfx, xaAirLStVid(st), xaAirLStUsed(st))
	vn := alHead(vr)
	ins := xaAirMkInst([]any{[]any{vn, ty}}, op, args, nil, nil, attrs)
	return alCons(vn, xaAirLStSetVidInst(st, alTail(vr), ins))
}

// Like xa-air-l-emit1, attaching `facts` to the single destination (e.g. a callee's enforced return kind).
func xaAirLEmit1Facts(pfx any, ty any, op any, args any, facts any, st any) any {
	vr := xaAirLFreshValLoop(pfx, xaAirLStVid(st), xaAirLStUsed(st))
	vn := alHead(vr)
	ins := xaAirMkInst([]any{[]any{vn, ty}}, op, args, facts, nil, nil)
	return alCons(vn, xaAirLStSetVidInst(st, alTail(vr), ins))
}

// Convert SSA variable names into `(name "val")` instruction destination descriptors.
func xaAirLMkDstSpecs(vns any, acc any) any {
	if (vns == nil) {
		return reverse(acc)
	} else {
		return xaAirLMkDstSpecs(alTail(vns), alCons([]any{alHead(vns), "val"}, acc))
	}
}

// Emit a multi-value AIR instruction producing multiple fresh `val` SSA destinations.
func xaAirLEmitMv(pfx any, n any, op any, args any, attrs any, st any) any {
	vr := xaAirLFreshValsLoop(pfx, n, st, nil)
	vns := alHead(vr)
	st1 := alTail(vr)
	dsts := xaAirLMkDstSpecs(vns, nil)
	ins := xaAirMkInst(dsts, op, args, nil, nil, attrs)
	return alCons(vns, xaAirLEmitInst(ins, st1))
}

// Emit a zero-result side-effecting AIR instruction (e.g. region enter/exit or store).
func xaAirLEmit0(op any, args any, st any) any {
	return xaAirLEmitInst(xaAirMkInst(nil, op, args, nil, nil, nil), st)
}

// Intern a string literal in module data and emit an `h.const` referencing its label with `(kind string)` fact.
func xaAirLEmitStrConst(s any, st any) any {
	dr := xaAirLInternData("str_", "string", alCat("S:", s), s, st)
	return xaAirLEmit1Facts(
		"v",
		"val",
		"h.const",
		[]any{[]any{alSym("imm-data"), alHead(dr)}},
		[]any{[]any{"kind", "string"}},
		alTail(dr),
	)
}

// Emit an `h.const` producing the immediate `nil` value.
func xaAirLEmitNil(st any) any {
	return xaAirLEmit1("v", "val", "h.const", []any{[]any{alSym("imm-nil")}}, st)
}

// Emit an `h.const` producing the immediate `t` value.
func xaAirLEmitT(st any) any {
	return xaAirLEmit1("v", "val", "h.const", []any{[]any{alSym("imm-t")}}, st)
}

// Emit an immediate `h.const` for 61-bit fixnums, or intern wider integers as `bigint` module data.
func xaAirLEmitInt(n any, st any) any {
	if alTruthy(xaAirLFixnumFits(n)) {
		return xaAirLEmit1("v", "val", "h.const", []any{[]any{alSym("imm-i"), n}}, st)
	} else {
		dr := xaAirLInternData("bi_", "bigint", alCat("B:", numberToString(n)), n, st)
		return xaAirLEmit1Facts(
			"v",
			"val",
			"h.const",
			[]any{[]any{alSym("imm-data"), alHead(dr)}},
			[]any{[]any{"kind", "bigint"}},
			alTail(dr),
		)
	}
}

// Intern an `f64` constant in module data and emit an `h.const` referencing its label. No `(kind f64)` fact is
// attached: a speculative fixed-offset load inside a branch the optimizer has not yet proven dead would then be
// bounds-checked against the `f64` header window and rejected by `xa-air-verify-mod`.
func xaAirLEmitF64(f any, st any) any {
	dr := xaAirLInternData("f64_", "f64", alCat("F:", f64ToStr(f)), f, st)
	return xaAirLEmit1("v", "val", "h.const", []any{[]any{alSym("imm-data"), alHead(dr)}}, alTail(dr))
}

// True when element x is a list headed by the reader's `__xa_vec_lit` vector-literal marker.
func xaAirLVecLitHeadP(x any) bool {
	return (pairp(x) && symbolp(alHead(x)) && alTruthy(xaAirLSymEq(alHead(x), "__xa_vec_lit")))
}

// Push every car of list spine x, then a non-nil improper tail (or embedded `__xa_vec_lit` tail), onto the element worklist.
func xaAirLMlSpinePush(x any, work any) any {
	if alTruthy(xaAirLVecLitHeadP(x)) {
		return alCons(x, work)
	} else if pairp(x) {
		return xaAirLMlSpinePush(alTail(x), alCons(alHead(x), work))
	} else if (x == nil) {
		return work
	} else {
		return alCons(x, work)
	}
}

// Push the elements of vector v from index i onto acc (the result is the element list reversed).
func xaAirLMlVecRev(v any, i int64, acc any) any {
	if (i >= alLen(v)) {
		return acc
	} else {
		return xaAirLMlVecRev(v, alWrap((i + 1)), alCons(alVecRef(v, i), acc))
	}
}

// Scan a worklist of element-position values for a `(__xa_vec_lit ...)` form inside pairs or vectors.
func xaAirLHasVecLitLoop(work any) bool {
	if (work == nil) {
		return nil
	} else {
		x := alHead(work)
		if alTruthy(xaAirLVecLitHeadP(x)) {
			return true
		} else if pairp(x) {
			return xaAirLHasVecLitLoop(xaAirLMlSpinePush(x, alTail(work)))
		} else if vecp(x) {
			return xaAirLHasVecLitLoop(xaAirLMlVecRev(x, 0, alTail(work)))
		} else {
			return xaAirLHasVecLitLoop(alTail(work))
		}
	}
}

// Turn reversed elements into `(v e)` conversion items in source order ahead of work.
func xaAirLMlPushRev(rev any, work any) any {
	if (rev == nil) {
		return work
	} else {
		return xaAirLMlPushRev(alTail(rev), alCons([]any{alSym("v"), alHead(rev)}, work))
	}
}

// Pop n converted values from vals onto acc (restoring source order); returns (acc . remaining-vals).
func xaAirLMlPop(n int64, vals any, acc any) any {
	if (n <= 0) {
		return alCons(acc, vals)
	} else {
		return xaAirLMlPop(alWrap((n - 1)), alTail(vals), alCons(alHead(vals), acc))
	}
}

// Walk list spine x collecting its cars reversed and their count (stopping before embedded proper `__xa_vec_lit` tails); returns (rev-cars n tail).
func xaAirLMlSpine(x any, rev any, n int64) any {
	if (pairp(x) && (!((n > 0) && alTruthy(xaAirLVecLitHeadP(x)) && alTruthy(xaAirProperListP(x))))) {
		return xaAirLMlSpine(alTail(x), alCons(alHead(x), rev), alWrap((n + 1)))
	} else {
		return []any{rev, n, x}
	}
}

// Iterative post-order rebuild: `(v x)` converts an element, `(w n)` pops n values into a vector and
// `(l n tail?)` pops n cars (after the converted improper tail when tail? is set) into a list.
func xaAirLMlLoop(work any, vals any) any {
	if (work == nil) {
		return alHead(vals)
	} else {
		it := alHead(work)
		rest := alTail(work)
		tag := alHead(it)
		if alEq(tag, alSym("v")) {
			x := nth(1, it)
			if (alTruthy(xaAirLVecLitHeadP(x)) && alTruthy(xaAirProperListP(x))) {
				return xaAirLMlLoop(
					xaAirLMlPushRev(reverse(alTail(x)), alCons([]any{alSym("w"), xaListLen(alTail(x))}, rest)),
					vals,
				)
			} else if pairp(x) {
				sp := xaAirLMlSpine(x, nil, 0)
				tl := nth(2, sp)
				hasTl := (!(tl == nil))
				rev := func() any { if alTruthy(hasTl) { return alCons(tl, alHead(sp)) }; return alHead(sp) }()
				return xaAirLMlLoop(xaAirLMlPushRev(rev, alCons([]any{alSym("l"), nth(1, sp), hasTl}, rest)), vals)
			} else if vecp(x) {
				return xaAirLMlLoop(
					xaAirLMlPushRev(xaAirLMlVecRev(x, 0, nil), alCons([]any{alSym("w"), alLen(x)}, rest)),
					vals,
				)
			} else {
				return xaAirLMlLoop(rest, alCons(x, vals))
			}
		} else if alEq(tag, alSym("w")) {
			pr := xaAirLMlPop(nth(1, it), vals, nil)
			return xaAirLMlLoop(rest, alCons(xaAirListToVec(alHead(pr)), alTail(pr)))
		} else {
			hasTl := nth(2, it)
			tl := func() any { if alTruthy(hasTl) { return alHead(vals) }; return nil }()
			vals1 := func() any { if alTruthy(hasTl) { return alTail(vals) }; return vals }()
			pr := xaAirLMlPop(nth(1, it), vals1, tl)
			return xaAirLMlLoop(rest, alCons(alHead(pr), alTail(pr)))
		}
	}
}

// Materialize every nested `(__xa_vec_lit ...)` form of quoted or vector literal data into a real vector (improper
// pairs preserved) so module data, `--emit-air` text and alien-air-eval agree with native code; marker-free data is
// returned unchanged.
func xaAirLMaterializeVecLits(x any) any {
	if alTruthy(xaAirLHasVecLitLoop([]any{x})) {
		return xaAirLMlLoop([]any{[]any{alSym("v"), x}}, nil)
	} else {
		return x
	}
}

// Emit a quoted cons-list constant keyed by source datum identity `src` (distinct source literals never alias under
// `eq`, while copies sharing one source datum share its label). No `(kind pair)` fact is attached: speculative tag-5
// header reads (`rt_b_at`, `vecp`) inside a branch the optimizer has not yet proven dead would then be bounds-checked
// against the pair window `[-1..15]` and rejected by `xa-air-verify-mod`.
func xaAirLEmitPairDataSrc(src any, p0 any, st any) any {
	p := xaAirLMaterializeVecLits(p0)
	dr := xaAirLIdentData("pair_", "pair", src, p, st)
	return xaAirLEmit1("v", "val", "h.const", []any{[]any{alSym("imm-data"), alHead(dr)}}, alTail(dr))
}

// Emit a constant vector literal keyed by source datum identity `src` (distinct source literals never alias under
// `eq`, while copies sharing one source datum share its label) with `(kind vec)` fact.
func xaAirLEmitVecDataSrc(src any, v0 any, st any) any {
	v := xaAirLMaterializeVecLits(v0)
	dr := xaAirLIdentData("vec_", "vec", src, v, st)
	return xaAirLEmit1Facts(
		"v",
		"val",
		"h.const",
		[]any{[]any{alSym("imm-data"), alHead(dr)}},
		[]any{[]any{"kind", "vec"}},
		alTail(dr),
	)
}

// Emit a constant vector literal keyed by `v0`'s own object identity.
func xaAirLEmitVecData(v0 any, st any) any {
	return xaAirLEmitVecDataSrc(v0, v0, st)
}

// Emit an `h.const` producing an immediate symbol value.
func xaAirLEmitSym(s any, st any) any {
	return xaAirLEmit1("v", "val", "h.const", []any{[]any{alSym("imm-sym"), s}}, st)
}

// Materialize a `b1` condition into a boxed Lisp boolean (`t` or `nil`) using a branch diamond and join block.
func xaAirLB1ToVal(cvar any, st any) any {
	brt := xaAirLFreshBlk("bt_", st)
	bt := alHead(brt)
	brf := xaAirLFreshBlk("bf_", alTail(brt))
	bf := alHead(brf)
	brj := xaAirLFreshBlk("bj_", alTail(brf))
	bj := alHead(brj)
	vr := xaAirLFreshVal("b_", alTail(brj))
	rnm := alHead(vr)
	st1 := alTail(vr)
	term := xaAirMkTerm(
		"br",
		[]any{
			[]any{alSym("var"), cvar},
			[]any{alSym("blk-ref"), bt, nil},
			[]any{alSym("blk-ref"), bf, nil},
		},
		nil,
		nil,
	)
	st2 := xaAirLCloseBlk(term, st1)
	st3 := xaAirLOpenBlk(bt, nil, nil, st2)
	rt := xaAirLEmitT(st3)
	st4 := xaAirLCloseBlk(
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), bj, []any{[]any{alSym("var"), alHead(rt)}}}},
			nil,
			nil,
		),
		alTail(rt),
	)
	st5 := xaAirLOpenBlk(bf, nil, nil, st4)
	rf := xaAirLEmitNil(st5)
	__th_1 := xaAirLCloseBlk(
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), bj, []any{[]any{alSym("var"), alHead(rf)}}}},
			nil,
			nil,
		),
		alTail(rf),
	)
	__th_2 := xaAirLOpenBlk(bj, []any{[]any{rnm, "val", nil}}, nil, __th_1)
	return alCons(rnm, __th_2)
}

// Normalize a list of SSA values to a target arity by truncating or padding trailing slots with `nil`.
func xaAirLPadValsLoop(vns any, targetN any, st any, acc any) any {
	if (targetN <= 0) {
		return alCons(reverse(acc), st)
	} else if pairp(vns) {
		return xaAirLPadValsLoop(alTail(vns), alWrap((targetN - 1)), st, alCons(alHead(vns), acc))
	} else {
		nr := xaAirLEmitNil(st)
		return xaAirLPadValsLoop(nil, alWrap((targetN - 1)), alTail(nr), alCons(alHead(nr), acc))
	}
}

// Map a canonical lowercase type annotation name (e.g. `i64`, `str`, `fn`) to its AIR runtime guard kind.
func xaAirLGuardKindSym(s any) any {
	low := stringDowncase(s)
	if (alEqual(low, "i64") || alEqual(low, "fixnum") || alEqual(low, "fix")) {
		return "fix"
	} else if (alEqual(low, "int") || alEqual(low, "integer")) {
		return "int"
	} else if (alEqual(low, "num") || alEqual(low, "number")) {
		return "number"
	} else if (alEqual(low, "str") || alEqual(low, "string")) {
		return "string"
	} else if (alEqual(low, "sym") || alEqual(low, "symbol")) {
		return "symbol"
	} else if (alEqual(low, "vec") || alEqual(low, "vector")) {
		return "vec"
	} else if alEqual(low, "map") {
		return "map"
	} else if alEqual(low, "pair") {
		return "pair"
	} else if alEqual(low, "list") {
		return "list"
	} else if (alEqual(low, "f64") || alEqual(low, "float")) {
		return "f64"
	} else if alEqual(low, "pid") {
		return "pid"
	} else if alEqual(low, "slice") {
		return "slice"
	} else if alEqual(low, "strbuf") {
		return "strbuf"
	} else if (alEqual(low, "closure") || alEqual(low, "fn") || alEqual(low, "function")) {
		return "closure"
	} else if (alEqual(low, "f64-vec") ||
		alEqual(low, "i64-vec") ||
		alEqual(low, "f32-vec") ||
		alEqual(low, "i32-vec") ||
		alEqual(low, "u8-vec") ||
		alEqual(low, "bigint") ||
		alEqual(low, "future") ||
		alEqual(low, "cell") ||
		alEqual(low, "hnode") ||
		alEqual(low, "raw-f64-struct") ||
		alEqual(low, "raw-i64-struct")) {
		return low
	} else {
		return nil
	}
}

// Extract an AIR guard kind from a parameter or return type annotation (stripping leading `!` and
// handling compound heads).
func xaAirLGuardKind(typ any) any {
	if symbolp(typ) {
		s := symbolToString(typ)
		if ((alLen(s) > 1) && (alAt(s, 0) == 33)) {
			return xaAirLGuardKindSym(alSub(s, 1, alLen(s)))
		} else {
			return xaAirLGuardKindSym(s)
		}
	} else if stringp(typ) {
		return xaAirLGuardKindSym(typ)
	} else if (pairp(typ) && alTruthy(xaAirProperListP(typ)) && symbolp(alHead(typ))) {
		hs := stringDowncase(symbolToString(alHead(typ)))
		if alEqual(hs, "pair") {
			return "pair"
		} else if alEqual(hs, "list") {
			return "list"
		} else if (alEqual(hs, "vec") || alEqual(hs, "vector") || alEqual(hs, "!vec")) {
			return "vec"
		} else if (alEqual(hs, "map") || alEqual(hs, "!map")) {
			return "map"
		} else if alEqual(hs, "future") {
			return "future"
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether a parameter name can serve directly as an AIR SSA identifier without alpha-renaming.
func xaAirLValidSsaNmP(nm any) any {
	return (stringp(nm) &&
		(alLen(nm) > 0) &&
		(!(alEqual(nm, "t"))) &&
		(!(alEqual(nm, "nil"))) &&
		(!(xaAirValIdentStr(alSym(nm)) == nil)))
}

// Synthesize a collision-free `p_<raw>_<idx>` SSA identifier for a parameter whose source name is not
// valid in AIR.
func xaAirLFreshParamName(rawNm any, idx any, seen any) any {
	cand := xaCat4("p_", rawNm, "_", numberToString(idx))
	if (alTruthy(xaAirLValidSsaNmP(cand)) && (xaSbHasP(cand, seen) == nil)) {
		return alCons(cand, alWrap((idx + 1)))
	} else {
		return xaAirLFreshParamName(rawNm, alWrap((idx + 1)), seen)
	}
}

// Extract an Alien source variable name from a symbol (allowing the empty symbol `||`).
func xaAirLVarSymStr(x any) any {
	if symbolp(x) {
		return symbolToString(x)
	} else {
		return nil
	}
}

// Parse a single untyped `x` or typed `(x Type)` parameter form into `(name . guard-kind)`.
func xaAirLParseParam(p any) any {
	if symbolp(p) {
		nm := xaAirLVarSymStr(p)
		if (nm == nil) {
			return xaAirErr("air-lower: invalid parameter name")
		} else {
			return xaAirOk(alCons(nm, nil))
		}
	} else if (pairp(p) && alTruthy(xaAirProperListP(p)) && (xaListLen(p) >= 2)) {
		nm := xaAirLVarSymStr(alHead(p))
		if (nm == nil) {
			return xaAirErr("air-lower: invalid typed parameter name")
		} else {
			return xaAirOk(alCons(nm, xaAirLGuardKind(nth(1, p))))
		}
	} else {
		return xaAirErr("air-lower: malformed parameter")
	}
}

// Validate parameter forms in order, rejecting malformed entries and duplicate names.
func xaAirLParseParamsCollect(ps any, seen any, rawsRev any) any {
	if (ps == nil) {
		return xaAirOk(alCons(reverse(rawsRev), seen))
	} else {
		pr := xaAirLParseParam(alHead(ps))
		if alTruthy(xaAirErrP(pr)) {
			return pr
		} else {
			nm := alHead(alTail(pr))
			gk := alTail(alTail(pr))
			if alTruthy(xaSbHasP(nm, seen)) {
				return xaAirErr(alCat("air-lower: duplicate parameter ", nm))
			} else {
				return xaAirLParseParamsCollect(alTail(ps), xaSbPut(nm, true, seen), alCons(alCons(nm, gk), rawsRev))
			}
		}
	}
}

// Assign valid AIR SSA identifiers to parsed parameters while preserving their guard kinds and raw source names.
func xaAirLFinalizeParamsLoop(raws any, seen any, idx any, pacc any, gacc any, rnacc any) any {
	if (raws == nil) {
		return []any{reverse(pacc), reverse(gacc), reverse(rnacc)}
	} else {
		it := alHead(raws)
		rawNm := alHead(it)
		gk := alTail(it)
		if alTruthy(xaAirLValidSsaNmP(rawNm)) {
			return xaAirLFinalizeParamsLoop(
				alTail(raws),
				seen,
				idx,
				alCons([]any{rawNm, "val", nil}, pacc),
				alCons(gk, gacc),
				alCons(rawNm, rnacc),
			)
		} else {
			fr := xaAirLFreshParamName(rawNm, idx, seen)
			ssaNm := alHead(fr)
			return xaAirLFinalizeParamsLoop(
				alTail(raws),
				xaSbPut(ssaNm, true, seen),
				alTail(fr),
				alCons([]any{ssaNm, "val", nil}, pacc),
				alCons(gk, gacc),
				alCons(rawNm, rnacc),
			)
		}
	}
}

// Parse a parameter list into `(ssa-params guard-kinds raw-names)` ready for entry block construction.
func xaAirLParseParamsFull(ps any) any {
	cr := xaAirLParseParamsCollect(ps, map[any]any{}, nil)
	if alTruthy(xaAirErrP(cr)) {
		return cr
	} else {
		raws := alHead(alTail(cr))
		seen := alTail(alTail(cr))
		return xaAirOk(xaAirLFinalizeParamsLoop(raws, seen, 0, nil, nil, nil))
	}
}

// Parse a parameter list and return only the `(ssa-params . guard-kinds)` projection.
func xaAirLParseParamsLoop(ps any, seen any, acc any, gacc any) any {
	fr := xaAirLParseParamsFull(ps)
	if alTruthy(xaAirErrP(fr)) {
		return fr
	} else {
		return xaAirOk(alCons(nth(0, alTail(fr)), nth(1, alTail(fr))))
	}
}

// Parse a single `!cap` symbol into its capability bitmask, rejecting removed `!pure` and unknown caps.
func xaAirLParseOneCap(sym any) any {
	if (!alTruthy(xaAirLBangSymP(sym))) {
		return xaAirErr(alCat("air-lower: invalid capability annotation ", alStr(sym)))
	} else {
		raw := symbolToString(sym)
		low := stringDowncase(alSub(raw, 1, alLen(raw)))
		bit := xaAirCapBit(low)
		if alEqual(low, "pure") {
			return xaAirErr("air-lower: !pure is removed; functions are pure by default")
		} else if (bit == 0) {
			return xaAirErr(alCat("air-lower: unknown capability ", raw))
		} else {
			return xaAirOk(bit)
		}
	}
}

// Combine a list of `!cap` capability symbols into a bitwise-OR capability mask.
func xaAirLParseCapList(xs any, mask any) any {
	if (xs == nil) {
		return xaAirOk(mask)
	} else {
		cr := xaAirLParseOneCap(alHead(xs))
		if alTruthy(xaAirErrP(cr)) {
			return cr
		} else {
			return xaAirLParseCapList(alTail(xs), (mask | alTail(cr)))
		}
	}
}

// Parse either a single `!cap` annotation or a non-empty list of capability annotations into a bitmask.
func xaAirLParseCaps(c0 any) any {
	if symbolp(c0) {
		return xaAirLParseOneCap(c0)
	} else if (pairp(c0) && alTruthy(xaAirProperListP(c0))) {
		if (c0 == nil) {
			return xaAirErr("air-lower: empty capability list")
		} else {
			return xaAirLParseCapList(c0, 0)
		}
	} else {
		return xaAirErr("air-lower: malformed capability spec")
	}
}

// Drop leading `requires`, `ensures`, and `decreases` contract clauses before lowering a function body.
func xaAirLStripContracts(body any) any {
	if (pairp(body) && pairp(alTail(body))) {
		hn := xaAirLHeadName(alHead(body))
		if (alEqual(hn, "requires") || alEqual(hn, "ensures") || alEqual(hn, "decreases")) {
			return xaAirLStripContracts(alTail(body))
		} else {
			return body
		}
	} else {
		return body
	}
}

// Determine the declared return-value count from a return type (`(values ...)` arity or 1).
func xaAirLRetCountFromType(rawret any) any {
	if (pairp(rawret) &&
		alTruthy(xaAirProperListP(rawret)) &&
		alTruthy(xaAirLSymEq(alHead(rawret), "values"))) {
		return xaListLen(alTail(rawret))
	} else {
		return 1
	}
}

// Map a list of `(values ...)` return types to guard kinds, returning nil when none require runtime checks.
func xaAirLRetGuardsList(ts any, hasAny any, acc any) any {
	if (ts == nil) {
		if alTruthy(hasAny) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		gk := xaAirLGuardKind(alHead(ts))
		return xaAirLRetGuardsList(
			alTail(ts),
			alOr(hasAny, func() any { return (!(gk == nil)) }),
			alCons(gk, acc),
		)
	}
}

// Extract per-slot return guard kinds from a scalar or `(values ...)` return type annotation.
func xaAirLRetGuardsFromType(rawret any) any {
	if (pairp(rawret) &&
		alTruthy(xaAirProperListP(rawret)) &&
		alTruthy(xaAirLSymEq(alHead(rawret), "values"))) {
		return xaAirLRetGuardsList(alTail(rawret), nil, nil)
	} else {
		gk := xaAirLGuardKind(rawret)
		if (gk == nil) {
			return nil
		} else {
			return []any{gk}
		}
	}
}

// Parse a `let`/`let*` binding (`(x e)`, `((x T) e)`, or `(x !T e)`) into `(name rhs-expr)`.
func xaAirLLetBindName(b any) any {
	if (!(pairp(b) && alTruthy(xaAirProperListP(b)))) {
		return nil
	} else if ((xaListLen(b) == 2) && symbolp(alHead(b))) {
		return []any{symbolToString(alHead(b)), nth(1, b)}
	} else if ((xaListLen(b) == 2) &&
		pairp(alHead(b)) &&
		alTruthy(xaAirProperListP(alHead(b))) &&
		symbolp(alHead(alHead(b)))) {
		return []any{symbolToString(alHead(alHead(b))), nth(1, b)}
	} else if ((xaListLen(b) == 3) && symbolp(alHead(b)) && alTruthy(xaAirLBangSymP(nth(1, b)))) {
		return []any{symbolToString(alHead(b)), nth(2, b)}
	} else {
		return nil
	}
}

// Recognize special forms that are lowered structurally rather than called as ordinary functions or `->>` steps.
func xaAirLSpecialFormP(hn any) any {
	return (alEqual(hn, "quote") ||
		alEqual(hn, "__xa_vec_lit") ||
		alEqual(hn, "__xa_uniq") ||
		alEqual(hn, "__xa_while") ||
		alEqual(hn, "__xa_setq") ||
		alEqual(hn, "__xa_raw_f64_struct") ||
		alEqual(hn, "__xa_raw_f64_ref") ||
		alEqual(hn, "__xa_raw_i64_struct") ||
		alEqual(hn, "__xa_raw_i64_ref") ||
		alEqual(hn, "__xa_plain_vec_p") ||
		alEqual(hn, "__xa_raw_f64_struct_p") ||
		alEqual(hn, "__xa_raw_i64_struct_p") ||
		alEqual(hn, "__xa_lam_ret") ||
		alEqual(hn, "lambda") ||
		alEqual(hn, "->>") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "if") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "and") ||
		alEqual(hn, "or") ||
		alEqual(hn, "values") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "catch-return") ||
		alEqual(hn, "return-val") ||
		alEqual(hn, "def") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "defun-local") ||
		alEqual(hn, "export"))
}

// Push every expression in a list onto the return-count analysis worklist with the same mode and environment.
func xaAirLPushAllMode(exprs any, mode any, env any, inCatch any, stk any) any {
	if (exprs == nil) {
		return stk
	} else {
		return xaAirLPushAllMode(
			alTail(exprs),
			mode,
			env,
			inCatch,
			alCons([]any{mode, alHead(exprs), env, inCatch}, stk),
		)
	}
}

// Push a sequential body onto the return-count worklist, analyzing only the tail form in `mode` (and
// non-tail forms when inside `catch-return`).
func xaAirLPushSeqMode(exprs any, mode any, env any, inCatch any, stk any) any {
	if (exprs == nil) {
		return stk
	} else if (alTail(exprs) == nil) {
		return alCons([]any{mode, alHead(exprs), env, inCatch}, stk)
	} else if alTruthy(inCatch) {
		return xaAirLPushSeqMode(
			alTail(exprs),
			mode,
			env,
			inCatch,
			alCons([]any{alSym("scan-ret"), alHead(exprs), env, true}, stk),
		)
	} else {
		return xaAirLPushSeqMode(alTail(exprs), mode, env, inCatch, stk)
	}
}

// Add all names bound by a `let` binding list into a lexical shadowing set.
func xaAirLBindLetNames(bs any, env any) any {
	if (bs == nil) {
		return env
	} else {
		bn := xaAirLLetBindName(alHead(bs))
		if (bn == nil) {
			return xaAirLBindLetNames(alTail(bs), env)
		} else {
			return xaAirLBindLetNames(alTail(bs), xaSbPut(alHead(bn), true, env))
		}
	}
}

// Add a list of symbol names (e.g. `mv-let`/`bind` targets) into a lexical shadowing set.
func xaAirLBindSymNames(vs any, env any) any {
	if (vs == nil) {
		return env
	} else {
		nm := xaAirLVarSymStr(alHead(vs))
		if (nm == nil) {
			return xaAirLBindSymNames(alTail(vs), env)
		} else {
			return xaAirLBindSymNames(alTail(vs), xaSbPut(nm, true, env))
		}
	}
}

// Walk `let`/`let*` bindings for return-count inference, scanning RHS forms inside `catch-return` and
// updating sequential shadowing.
func xaAirLPushLetBinds(bs any, seqP any, modeRhs any, env any, inCatch any, stk any) any {
	if (bs == nil) {
		return alCons(env, stk)
	} else {
		bn := xaAirLLetBindName(alHead(bs))
		s1 := func() any { if (alTruthy(inCatch) && (!(bn == nil))) { return alCons([]any{alSym("scan-ret"), nth(1, bn), env, true}, stk) }; return stk }()
		nenv := func() any { if (alTruthy(seqP) && (!(bn == nil))) { return xaSbPut(alHead(bn), true, env) }; return env }()
		return xaAirLPushLetBinds(alTail(bs), seqP, modeRhs, nenv, inCatch, s1)
	}
}

// Push `cond` test and body expressions onto the return-count inference worklist.
func xaAirLPushCondClauses(cls any, mode any, env any, inCatch any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
			return xaAirLPushCondClauses(alTail(cls), mode, env, inCatch, stk)
		} else {
			tst := alHead(cl)
			cbdy := alTail(cl)
			if (cbdy == nil) {
				return xaAirLPushCondClauses(
					alTail(cls),
					mode,
					env,
					inCatch,
					alCons([]any{mode, tst, env, inCatch}, stk),
				)
			} else {
				__th_1 := func() any { if alTruthy(inCatch) { return alCons([]any{alSym("scan-ret"), tst, env, true}, stk) }; return stk }()
				__th_2 := xaAirLPushSeqMode(cbdy, mode, env, inCatch, __th_1)
				return xaAirLPushCondClauses(alTail(cls), mode, env, inCatch, __th_2)
			}
		}
	}
}

// Push `case` clause bodies onto the return-count worklist and track whether any clause has an empty body.
func xaAirLPushCaseClauses(cls any, mode any, env any, inCatch any, stk any, hasEmpty any) any {
	if (cls == nil) {
		return alCons(hasEmpty, stk)
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
			return xaAirLPushCaseClauses(alTail(cls), mode, env, inCatch, stk, hasEmpty)
		} else {
			cbdy := alTail(cl)
			if (cbdy == nil) {
				return xaAirLPushCaseClauses(alTail(cls), mode, env, inCatch, stk, true)
			} else {
				return xaAirLPushCaseClauses(
					alTail(cls),
					mode,
					env,
					inCatch,
					xaAirLPushSeqMode(cbdy, mode, env, inCatch, stk),
					hasEmpty,
				)
			}
		}
	}
}

// Inside `catch-return`, queue non-final `->>` step arguments for `return-val` scanning.
func xaAirLPushThreadNonlast(steps any, env any, stk any) any {
	if ((steps == nil) || (alTail(steps) == nil)) {
		return stk
	} else {
		s := alHead(steps)
		s1 := func() any { if (pairp(s) && alTruthy(xaAirProperListP(s))) { return xaAirLPushAllMode(alTail(s), alSym("scan-ret"), env, true, stk) }; return stk }()
		return xaAirLPushThreadNonlast(alTail(steps), env, s1)
	}
}

// A negative inferred count describes a function whose actual result arity
// follows its tail callee. Its AIR signature reserves up to eight value lanes.
func xaAirLRetcntCapacity(rc any) any {
	if (rc < 0) {
		return 8
	} else {
		return rc
	}
}

// Query either the scalar arities used during the module fixpoint or a read-only signature table view.
// The latter avoids projecting the whole module before inferring each lambda or return-val expression.
// local
func xaAirLRetcntGet(name any, arities any) any {
	if pairp(arities) {
		return nth(1, xaSbGetVal(name, alHead(arities)))
	} else {
		return xaSbGetVal(name, arities)
	}
}

// Test membership independently of the result count, preserving catch-return's unknown-callee rules.
// local
func xaAirLRetcntHasP(name any, arities any) any {
	return xaSbHasP(name, func() any { if pairp(arities) { return alHead(arities) }; return arities }())
}

// Look up the inferred return-value count of a call target, returning -1 for dynamic/higher-order callees.
func xaAirLInferCallRetcnt(hn any, env any, fnRetMap any) any {
	aliasP := alAnd((!(hn == nil)), func() any { return xaBiAliasP(hn) })
	name := func() any { if alTruthy(aliasP) { return xaBiName(hn) }; return hn }()
	lexicalP := alAnd(
		(!alTruthy(aliasP)),
		func() any {
			return alAnd((!(name == nil)), func() any { return xaSbHasP(name, env) })
		},
	)
	rc := func() any { if (alTruthy(aliasP) || alTruthy(lexicalP) || (name == nil)) { return nil }; return xaAirLRetcntGet(name, fnRetMap) }()
	if (!(rc == nil)) {
		return rc
	} else if ((!alTruthy(lexicalP)) && alEqual(name, "ffi-f64-dot-norm-ptr")) {
		return 2
	} else if ((name == nil) || alTruthy(lexicalP) || alEqual(name, "funcall") || alEqual(name, "apply")) {
		return -1
	} else {
		return 1
	}
}

// Infer the return-value count of a call with arguments, resolving unshadowed known-fn/builtin `funcall`/`apply` targets.
func xaAirLInferCallRetcntArgs(hn any, args any, env any, fnRetMap any) any {
	aliasP := alAnd((!(hn == nil)), func() any { return xaBiAliasP(hn) })
	name := func() any { if alTruthy(aliasP) { return xaBiName(hn) }; return hn }()
	lexicalP := alAnd(
		(!alTruthy(aliasP)),
		func() any {
			return alAnd((!(name == nil)), func() any { return xaSbHasP(name, env) })
		},
	)
	rc := func() any { if (alTruthy(aliasP) || alTruthy(lexicalP) || (name == nil)) { return nil }; return xaAirLRetcntGet(name, fnRetMap) }()
	if (!(rc == nil)) {
		return rc
	} else if ((!alTruthy(lexicalP)) && alEqual(name, "ffi-f64-dot-norm-ptr")) {
		return 2
	} else if ((!alTruthy(lexicalP)) && (alEqual(name, "funcall") || alEqual(name, "apply"))) {
		if (pairp(args) &&
			symbolp(alHead(args)) &&
			(!(alHead(args) == nil)) &&
			(!(alEq(alHead(args), true)))) {
			tnm := symbolToString(alHead(args))
			tAlias := xaBiAliasP(tnm)
			tBase := func() any { if alTruthy(tAlias) { return xaBiName(tnm) }; return tnm }()
			if (alEqual(tBase, "funcall") || alEqual(tBase, "apply")) {
				return -1
			} else if ((!alTruthy(tAlias)) && alTruthy(xaSbHasP(tBase, env))) {
				return -1
			} else if ((!alTruthy(tAlias)) && alTruthy(xaAirLRetcntHasP(tBase, fnRetMap))) {
				return xaAirLRetcntGet(tBase, fnRetMap)
			} else if alEqual(tBase, "ffi-f64-dot-norm-ptr") {
				return 2
			} else if alTruthy(xaAirLBuiltinSymP(tBase)) {
				return 1
			} else {
				return -1
			}
		} else {
			return -1
		}
	} else if ((name == nil) || alTruthy(lexicalP)) {
		return -1
	} else {
		return 1
	}
}

// Worklist-driven analyzer inferring a function body's return arity (1, N, or -1 for callee-forwarded
// dynamic arity).
func xaAirLInferRetcntLoop(stk any, fnRetMap any, hasMv any, maxCnt any) any {
	if (stk == nil) {
		if alTruthy(hasMv) {
			return maxCnt
		} else {
			return 1
		}
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		mode := nth(0, it)
		e := nth(1, it)
		env := nth(2, it)
		inCatch := nth(3, it)
		if (!pairp(e)) {
			nc := func() any { if (alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
			return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, nc)
		} else if (!alTruthy(xaAirProperListP(e))) {
			return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt)
		} else if (!symbolp(alHead(e))) {
			if (alEq(mode, alSym("tail")) || alTruthy(inCatch)) {
				return -1
			} else {
				return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt)
			}
		} else {
			hn := symbolToString(alHead(e))
			args := alTail(e)
			if (alEqual(hn, "quote") || alEqual(hn, "lambda") || alEqual(hn, "__xa_vec_lit")) {
				nc := func() any { if (alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
				return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, nc)
			} else if (alEqual(hn, "__xa_while") ||
				alEqual(hn, "__xa_raw_f64_struct") ||
				alEqual(hn, "__xa_raw_f64_ref") ||
				alEqual(hn, "__xa_raw_i64_struct") ||
				alEqual(hn, "__xa_raw_i64_ref") ||
				alEqual(hn, "__xa_plain_vec_p") ||
				alEqual(hn, "__xa_raw_f64_struct_p") ||
				alEqual(hn, "__xa_raw_i64_struct_p") ||
				alEqual(hn, "__xa_lam_ret")) {
				s1 := func() any { if alTruthy(inCatch) { return xaAirLPushAllMode(args, alSym("scan-ret"), env, true, rem) }; return rem }()
				nc := func() any { if (alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
				return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, nc)
			} else if alEqual(hn, "__xa_setq") {
				s1 := func() any { if (alTruthy(inCatch) && pairp(alTail(args))) { return alCons([]any{alSym("scan-ret"), nth(1, args), env, true}, rem) }; return rem }()
				nc := func() any { if (alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
				return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, nc)
			} else if alEqual(hn, "__xa_uniq") {
				if pairp(alTail(args)) {
					return xaAirLInferRetcntLoop(
						alCons([]any{mode, nth(1, args), env, inCatch}, rem),
						fnRetMap,
						hasMv,
						maxCnt,
					)
				} else {
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt)
				}
			} else if alEqual(hn, "values") {
				s1 := func() any { if alTruthy(inCatch) { return xaAirLPushAllMode(args, alSym("scan-ret"), env, true, rem) }; return rem }()
				if alEq(mode, alSym("tail")) {
					nv := xaListLen(args)
					return xaAirLInferRetcntLoop(
						s1,
						fnRetMap,
						true,
						func() any { if (nv > maxCnt) { return nv }; return maxCnt }(),
					)
				} else {
					return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, maxCnt)
				}
			} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena")) {
				if (args == nil) {
					nc := func() any { if (alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, nc)
				} else {
					return xaAirLInferRetcntLoop(xaAirLPushSeqMode(args, mode, env, inCatch, rem), fnRetMap, hasMv, maxCnt)
				}
			} else if alEqual(hn, "catch-return") {
				if alEq(mode, alSym("scan-ret")) {
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt)
				} else if (args == nil) {
					return xaAirLInferRetcntLoop(
						rem,
						fnRetMap,
						hasMv,
						func() any { if (maxCnt < 1) { return 1 }; return maxCnt }(),
					)
				} else {
					return xaAirLInferRetcntLoop(
						xaAirLPushSeqMode(args, alSym("tail"), env, true, rem),
						fnRetMap,
						hasMv,
						maxCnt,
					)
				}
			} else if alEqual(hn, "return-val") {
				if alTruthy(inCatch) {
					if pairp(args) {
						return xaAirLInferRetcntLoop(
							alCons([]any{alSym("tail"), alHead(args), env, true}, rem),
							fnRetMap,
							hasMv,
							maxCnt,
						)
					} else {
						return xaAirLInferRetcntLoop(
							rem,
							fnRetMap,
							hasMv,
							func() any { if (maxCnt < 1) { return 1 }; return maxCnt }(),
						)
					}
				} else {
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt)
				}
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				if ((args == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt)
				} else {
					seqP := alEqual(hn, "let*")
					pr := xaAirLPushLetBinds(alHead(args), seqP, alSym("scan-ret"), env, inCatch, rem)
					nenv := func() any { if alTruthy(seqP) { return alHead(pr) }; return xaAirLBindLetNames(alHead(args), env) }()
					s1 := alTail(pr)
					bdy := alTail(args)
					if (bdy == nil) {
						nc := func() any { if (alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
						return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, nc)
					} else {
						return xaAirLInferRetcntLoop(xaAirLPushSeqMode(bdy, mode, nenv, inCatch, s1), fnRetMap, hasMv, maxCnt)
					}
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if ((args == nil) || (alTail(args) == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt)
				} else {
					vars := alHead(args)
					prod := nth(1, args)
					bdy := alTail(alTail(args))
					nenv := xaAirLBindSymNames(vars, env)
					s1 := func() any { if alTruthy(inCatch) { return alCons([]any{alSym("scan-ret"), prod, env, true}, rem) }; return rem }()
					if (bdy == nil) {
						nc := func() any { if (alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
						return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, nc)
					} else {
						return xaAirLInferRetcntLoop(xaAirLPushSeqMode(bdy, mode, nenv, inCatch, s1), fnRetMap, hasMv, maxCnt)
					}
				}
			} else if alEqual(hn, "if") {
				if (alTail(args) == nil) {
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt)
				} else {
					s1 := func() any { if alTruthy(inCatch) { return alCons([]any{alSym("scan-ret"), nth(0, args), env, true}, rem) }; return rem }()
					s2 := alCons([]any{mode, nth(1, args), env, inCatch}, s1)
					hasEls := pairp(alTail(alTail(args)))
					s3 := func() any { if alTruthy(hasEls) { return alCons([]any{mode, nth(2, args), env, inCatch}, s2) }; return s2 }()
					nc := func() any { if ((!alTruthy(hasEls)) && alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
					return xaAirLInferRetcntLoop(s3, fnRetMap, hasMv, nc)
				}
			} else if alEqual(hn, "cond") {
				if (args == nil) {
					nc := func() any { if (alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, nc)
				} else {
					return xaAirLInferRetcntLoop(
						xaAirLPushCondClauses(args, mode, env, inCatch, rem),
						fnRetMap,
						hasMv,
						maxCnt,
					)
				}
			} else if alEqual(hn, "case") {
				if (args == nil) {
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt)
				} else {
					s1 := func() any { if alTruthy(inCatch) { return alCons([]any{alSym("scan-ret"), alHead(args), env, true}, rem) }; return rem }()
					cr := xaAirLPushCaseClauses(alTail(args), mode, env, inCatch, s1, nil)
					nc := func() any { if (((alTail(args) == nil) || alTruthy(alHead(cr))) && alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
					return xaAirLInferRetcntLoop(alTail(cr), fnRetMap, hasMv, nc)
				}
			} else if (alEqual(hn, "and") || alEqual(hn, "or")) {
				if (args == nil) {
					nc := func() any { if (alEq(mode, alSym("tail")) && (maxCnt < 1)) { return 1 }; return maxCnt }()
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, nc)
				} else {
					return xaAirLInferRetcntLoop(xaAirLPushSeqMode(args, mode, env, inCatch, rem), fnRetMap, hasMv, maxCnt)
				}
			} else if (alEqual(hn, "->>") && alTruthy(inCatch) && pairp(alTail(args))) {
				return -1
			} else if alEqual(hn, "->>") {
				if (args == nil) {
					return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt)
				} else {
					init := alHead(args)
					steps := alTail(args)
					if (steps == nil) {
						return xaAirLInferRetcntLoop(alCons([]any{mode, init, env, inCatch}, rem), fnRetMap, hasMv, maxCnt)
					} else {
						s1 := func() any { if alTruthy(inCatch) { return alCons([]any{alSym("scan-ret"), init, env, true}, rem) }; return rem }()
						s2 := func() any { if alTruthy(inCatch) { return xaAirLPushThreadNonlast(steps, env, s1) }; return s1 }()
						ls := alHead(reverse(steps))
						s3 := func() any { if (alTruthy(inCatch) && pairp(ls) && alTruthy(xaAirProperListP(ls))) { return xaAirLPushAllMode(alTail(ls), alSym("scan-ret"), env, true, s2) }; return s2 }()
						lhn := func() any {
							if symbolp(ls) {
								return symbolToString(ls)
							} else if (pairp(ls) && alTruthy(xaAirProperListP(ls)) && symbolp(alHead(ls))) {
								return symbolToString(alHead(ls))
							} else {
								return nil
							}
						}()
						if (!(alEq(mode, alSym("tail")))) {
							return xaAirLInferRetcntLoop(s3, fnRetMap, hasMv, maxCnt)
						} else {
							rc := xaAirLInferCallRetcnt(lhn, env, fnRetMap)
							if (rc < 0) {
								return -1
							} else if (rc == 1) {
								return xaAirLInferRetcntLoop(
									s3,
									fnRetMap,
									hasMv,
									func() any { if (maxCnt < 1) { return 1 }; return maxCnt }(),
								)
							} else {
								return xaAirLInferRetcntLoop(
									s3,
									fnRetMap,
									true,
									func() any { if (rc > maxCnt) { return rc }; return maxCnt }(),
								)
							}
						}
					}
				}
			} else {
				s1 := func() any { if alTruthy(inCatch) { return xaAirLPushAllMode(args, alSym("scan-ret"), env, true, rem) }; return rem }()
				rc := xaAirLInferCallRetcntArgs(hn, args, env, fnRetMap)
				bn := func() any { if alTruthy(xaBiAliasP(hn)) { return xaBiName(hn) }; return hn }()
				if (alTruthy(inCatch) &&
					((rc < 0) ||
						alTruthy(xaAirLRetcntHasP(hn, fnRetMap)) ||
						alEqual(bn, "funcall") ||
						alEqual(bn, "apply"))) {
					return -1
				} else if (!(alEq(mode, alSym("tail")))) {
					return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, maxCnt)
				} else if (rc < 0) {
					return -1
				} else if (rc == 1) {
					return xaAirLInferRetcntLoop(
						s1,
						fnRetMap,
						hasMv,
						func() any { if (maxCnt < 1) { return 1 }; return maxCnt }(),
					)
				} else {
					return xaAirLInferRetcntLoop(
						s1,
						fnRetMap,
						true,
						func() any { if (rc > maxCnt) { return rc }; return maxCnt }(),
					)
				}
			}
		}
	}
}

// Seed a lexical shadowing set with parameter names from either string names or `(name ...)` descriptors.
func xaAirLSeedParamNamesSet(params any, m any) any {
	if (params == nil) {
		return m
	} else {
		it := alHead(params)
		return xaAirLSeedParamNamesSet(
			alTail(params),
			xaSbPut(func() any { if stringp(it) { return it }; return nth(0, it) }(), true, m),
		)
	}
}

// Infer the return-value arity of a single expression in tail position.
func xaAirLInferExprRetcnt(expr any, env any, fnRetMap any) any {
	return xaAirLInferRetcntLoop([]any{[]any{alSym("tail"), expr, env, nil}}, fnRetMap, nil, 0)
}

// Infer the return-value arity of a function or lambda from its tail body expression and parameter shadowing set.
func xaAirLInferFnRetcnt(body any, params any, fnRetMap any) any {
	lastB := alHead(reverse(body))
	env0 := xaAirLSeedParamNamesSet(params, map[any]any{})
	return xaAirLInferExprRetcnt(lastB, env0, fnRetMap)
}

// Initialize the function return-count map from parsed top-level definition records.
func xaAirLFnsigsToRetmapDefs(defs any, m any) any {
	if (defs == nil) {
		return m
	} else {
		d := alHead(defs)
		return xaAirLFnsigsToRetmapDefs(alTail(defs), xaSbPut(nth(0, d), nth(2, d), m))
	}
}

// The prefilter must admit every call the fixed-point pass could widen.
func xaAirLCallCanMvP(hn any, env any, mvSet any, fnRetMap any) any {
	return alOr(
		(!(xaAirLInferCallRetcnt(hn, env, fnRetMap) == 1)),
		func() any {
			return alAnd(
				(!(hn == nil)),
				func() any {
					return alAnd((!alTruthy(xaBiAliasP(hn))), func() any { return xaSbHasP(hn, mvSet) })
				},
			)
		},
	)
}

// Prefilter helper checking whether a call (including `funcall`/`apply` of a candidate callee) may yield multiple values.
func xaAirLCallCanMvPArgs(hn any, args any, env any, mvSet any, fnRetMap any) any {
	return alOr(
		(!(xaAirLInferCallRetcntArgs(hn, args, env, fnRetMap) == 1)),
		func() any {
			return alOr(
				alAnd(
					(!(hn == nil)),
					func() any {
						return alAnd((!alTruthy(xaBiAliasP(hn))), func() any { return xaSbHasP(hn, mvSet) })
					},
				),
				func() any {
					return func() any {
						bn := func() any { if ((!(hn == nil)) && alTruthy(xaBiAliasP(hn))) { return xaBiName(hn) }; return hn }()
						return alAnd(
							(alEqual(bn, "funcall") || alEqual(bn, "apply")),
							func() any {
								return alAnd(
									pairp(args),
									func() any {
										return alAnd(
											symbolp(alHead(args)),
											func() any {
												return func() any {
													tnm := symbolToString(alHead(args))
													return alAnd((!alTruthy(xaBiAliasP(tnm))), func() any { return xaSbHasP(tnm, mvSet) })
												}()
											},
										)
									},
								)
							},
						)
					}()
				},
			)
		},
	)
}

// Fast prefilter worklist checking whether an expression can return multiple values or forward a dynamic
// multi-value tail call.
func xaAirLExprCanMvLoop(stk any, mvSet any, fnRetMap any) any {
	if (stk == nil) {
		return nil
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		mode := nth(0, it)
		e := nth(1, it)
		env := nth(2, it)
		inCatch := nth(3, it)
		if ((!pairp(e)) || (!alTruthy(xaAirProperListP(e)))) {
			return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
		} else if (!symbolp(alHead(e))) {
			return alOr(
				alEq(mode, alSym("tail")),
				func() any {
					return alOr(inCatch, func() any { return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap) })
				},
			)
		} else {
			hn := symbolToString(alHead(e))
			args := alTail(e)
			if (alEqual(hn, "quote") || alEqual(hn, "lambda") || alEqual(hn, "__xa_vec_lit")) {
				return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
			} else if (alEqual(hn, "__xa_while") ||
				alEqual(hn, "__xa_raw_f64_struct") ||
				alEqual(hn, "__xa_raw_f64_ref") ||
				alEqual(hn, "__xa_raw_i64_struct") ||
				alEqual(hn, "__xa_raw_i64_ref") ||
				alEqual(hn, "__xa_plain_vec_p") ||
				alEqual(hn, "__xa_raw_f64_struct_p") ||
				alEqual(hn, "__xa_raw_i64_struct_p") ||
				alEqual(hn, "__xa_lam_ret")) {
				return xaAirLExprCanMvLoop(
					func() any { if alTruthy(inCatch) { return xaAirLPushAllMode(args, alSym("scan-ret"), env, true, rem) }; return rem }(),
					mvSet,
					fnRetMap,
				)
			} else if alEqual(hn, "__xa_setq") {
				return xaAirLExprCanMvLoop(
					func() any { if (alTruthy(inCatch) && pairp(alTail(args))) { return alCons([]any{alSym("scan-ret"), nth(1, args), env, true}, rem) }; return rem }(),
					mvSet,
					fnRetMap,
				)
			} else if alEqual(hn, "__xa_uniq") {
				return xaAirLExprCanMvLoop(
					func() any { if pairp(alTail(args)) { return alCons([]any{mode, nth(1, args), env, inCatch}, rem) }; return rem }(),
					mvSet,
					fnRetMap,
				)
			} else if alEqual(hn, "values") {
				if (alEq(mode, alSym("tail")) && (!(xaListLen(args) == 1))) {
					return true
				} else {
					return xaAirLExprCanMvLoop(
						func() any { if alTruthy(inCatch) { return xaAirLPushAllMode(args, alSym("scan-ret"), env, true, rem) }; return rem }(),
						mvSet,
						fnRetMap,
					)
				}
			} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena") || alEqual(hn, "and") || alEqual(hn, "or")) {
				return xaAirLExprCanMvLoop(
					func() any { if (args == nil) { return rem }; return xaAirLPushSeqMode(args, mode, env, inCatch, rem) }(),
					mvSet,
					fnRetMap,
				)
			} else if alEqual(hn, "catch-return") {
				if (alEq(mode, alSym("scan-ret")) || (args == nil)) {
					return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
				} else {
					return xaAirLExprCanMvLoop(xaAirLPushSeqMode(args, alSym("tail"), env, true, rem), mvSet, fnRetMap)
				}
			} else if alEqual(hn, "return-val") {
				return xaAirLExprCanMvLoop(
					func() any { if (alTruthy(inCatch) && pairp(args)) { return alCons([]any{alSym("tail"), alHead(args), env, true}, rem) }; return rem }(),
					mvSet,
					fnRetMap,
				)
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				if ((args == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
				} else {
					seqP := alEqual(hn, "let*")
					pr := xaAirLPushLetBinds(alHead(args), seqP, alSym("scan-ret"), env, inCatch, rem)
					nenv := func() any { if alTruthy(seqP) { return alHead(pr) }; return xaAirLBindLetNames(alHead(args), env) }()
					s1 := alTail(pr)
					bdy := alTail(args)
					return xaAirLExprCanMvLoop(
						func() any { if (bdy == nil) { return s1 }; return xaAirLPushSeqMode(bdy, mode, nenv, inCatch, s1) }(),
						mvSet,
						fnRetMap,
					)
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if ((args == nil) || (alTail(args) == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
				} else {
					nenv := xaAirLBindSymNames(alHead(args), env)
					s1 := func() any { if alTruthy(inCatch) { return alCons([]any{alSym("scan-ret"), nth(1, args), env, true}, rem) }; return rem }()
					bdy := alTail(alTail(args))
					return xaAirLExprCanMvLoop(
						func() any { if (bdy == nil) { return s1 }; return xaAirLPushSeqMode(bdy, mode, nenv, inCatch, s1) }(),
						mvSet,
						fnRetMap,
					)
				}
			} else if alEqual(hn, "if") {
				if (alTail(args) == nil) {
					return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
				} else {
					s1 := func() any { if alTruthy(inCatch) { return alCons([]any{alSym("scan-ret"), nth(0, args), env, true}, rem) }; return rem }()
					s2 := alCons([]any{mode, nth(1, args), env, inCatch}, s1)
					s3 := func() any { if pairp(alTail(alTail(args))) { return alCons([]any{mode, nth(2, args), env, inCatch}, s2) }; return s2 }()
					return xaAirLExprCanMvLoop(s3, mvSet, fnRetMap)
				}
			} else if alEqual(hn, "cond") {
				return xaAirLExprCanMvLoop(
					func() any { if (args == nil) { return rem }; return xaAirLPushCondClauses(args, mode, env, inCatch, rem) }(),
					mvSet,
					fnRetMap,
				)
			} else if alEqual(hn, "case") {
				if (args == nil) {
					return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
				} else {
					s1 := func() any { if alTruthy(inCatch) { return alCons([]any{alSym("scan-ret"), alHead(args), env, true}, rem) }; return rem }()
					cr := xaAirLPushCaseClauses(alTail(args), mode, env, inCatch, s1, nil)
					return xaAirLExprCanMvLoop(alTail(cr), mvSet, fnRetMap)
				}
			} else if alEqual(hn, "->>") {
				if (args == nil) {
					return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
				} else if (alTail(args) == nil) {
					return xaAirLExprCanMvLoop(alCons([]any{mode, alHead(args), env, inCatch}, rem), mvSet, fnRetMap)
				} else if alTruthy(inCatch) {
					return true
				} else if alEq(mode, alSym("tail")) {
					step := alHead(reverse(alTail(args)))
					head := func() any { if pairp(step) { return alHead(step) }; return step }()
					lhn := func() any { if symbolp(head) { return symbolToString(head) }; return nil }()
					return alOr(
						xaAirLCallCanMvP(lhn, env, mvSet, fnRetMap),
						func() any {
							return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
						},
					)
				} else {
					return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
				}
			} else {
				bn := func() any { if alTruthy(xaBiAliasP(hn)) { return xaBiName(hn) }; return hn }()
				return alOr(
					alAnd(
						alOr(inCatch, func() any { return alEq(mode, alSym("tail")) }),
						func() any {
							return xaAirLCallCanMvPArgs(hn, args, env, mvSet, fnRetMap)
						},
					),
					func() any {
						return alOr(
							alAnd(
								inCatch,
								func() any {
									return alOr(
										xaSbHasP(hn, fnRetMap),
										func() any {
											return (alEqual(bn, "funcall") || alEqual(bn, "apply"))
										},
									)
								},
							),
							func() any {
								return xaAirLExprCanMvLoop(
									func() any { if alTruthy(inCatch) { return xaAirLPushAllMode(args, alSym("scan-ret"), env, true, rem) }; return rem }(),
									mvSet,
									fnRetMap,
								)
							},
						)
					},
				)
			}
		}
	}
}

// Collect top-level functions lacking explicit return annotations as candidates for multi-value arity widening.
func xaAirLBuildMvCandSet(defs any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		d := alHead(defs)
		return xaAirLBuildMvCandSet(
			alTail(defs),
			func() any { if (alTruthy(nth(5, d)) || alTruthy(nth(8, d))) { return acc }; return xaSbPut(nth(0, d), true, acc) }(),
		)
	}
}

// Filter unannotated definitions down to those whose bodies can potentially return multiple values.
func xaAirLFilterMvDefs(defs any, mvSet any, fnRetMap any, acc any) any {
	if (defs == nil) {
		return reverse(acc)
	} else {
		d := alHead(defs)
		isMain := nth(5, d)
		hasRet := nth(8, d)
		if (alTruthy(isMain) || alTruthy(hasRet)) {
			return xaAirLFilterMvDefs(alTail(defs), mvSet, fnRetMap, acc)
		} else {
			lastB := alHead(reverse(nth(4, d)))
			env0 := xaAirLSeedParamNamesSet(nth(9, d), map[any]any{})
			keep := xaAirLExprCanMvLoop([]any{[]any{alSym("tail"), lastB, env0, nil}}, mvSet, fnRetMap)
			return xaAirLFilterMvDefs(
				alTail(defs),
				mvSet,
				fnRetMap,
				func() any { if alTruthy(keep) { return alCons(d, acc) }; return acc }(),
			)
		}
	}
}

// Run one fixpoint pass updating inferred return counts across candidate multi-value definitions.
func xaAirLRetcntFpPass(defs any, fnRetMap any, changed any) any {
	if (defs == nil) {
		return alCons(fnRetMap, changed)
	} else {
		d := alHead(defs)
		fname := nth(0, d)
		params := nth(9, d)
		body := nth(4, d)
		isMain := nth(5, d)
		hasRet := nth(8, d)
		if (alTruthy(isMain) || alTruthy(hasRet)) {
			return xaAirLRetcntFpPass(alTail(defs), fnRetMap, changed)
		} else {
			oldRc := xaSbGetVal(fname, fnRetMap)
			newRc := xaAirLInferFnRetcnt(body, params, fnRetMap)
			if (oldRc == newRc) {
				return xaAirLRetcntFpPass(alTail(defs), fnRetMap, changed)
			} else {
				return xaAirLRetcntFpPass(alTail(defs), xaSbPut(fname, newRc, fnRetMap), true)
			}
		}
	}
}

// Iterate return-count inference until fixpoint or the iteration bound is reached.
func xaAirLRetcntFpLoop(defs any, fnRetMap any, iters any) any {
	if (iters <= 0) {
		return fnRetMap
	} else {
		res := xaAirLRetcntFpPass(defs, fnRetMap, nil)
		if (alTail(res) == nil) {
			return alHead(res)
		} else {
			return xaAirLRetcntFpLoop(defs, alHead(res), alWrap((iters - 1)))
		}
	}
}

// Write converged return counts back into parsed definition records and the module signature table; a sig's fifth
// element marks callees that return exactly `rc` values on every path (see `xa-air-l-exact-mv-loop`).
func xaAirLApplyRetcntDefs(defs any, fnRetMap any, exactM any, fnSigs any, acc any) any {
	if (defs == nil) {
		return []any{fnSigs, reverse(acc)}
	} else {
		d := alHead(defs)
		fname := nth(0, d)
		params := nth(1, d)
		rc := xaSbGetVal(fname, fnRetMap)
		caps := nth(3, d)
		fbip := func() any { if (xaListLen(d) > 10) { return nth(10, d) }; return nil }()
		nd := xaAppendFast(
			[]any{
				fname,
				params,
				rc,
				caps,
				nth(4, d),
				nth(5, d),
				nth(6, d),
				nth(7, d),
				nth(8, d),
				nth(9, d),
				fbip,
			},
			xaAirLDefTail(d, 11),
		)
		nsigs := xaSbPut(fname, []any{xaListLen(params), rc, caps, nth(7, d), xaSbGetVal(fname, exactM)}, fnSigs)
		return xaAirLApplyRetcntDefs(alTail(defs), fnRetMap, exactM, nsigs, alCons(nd, acc))
	}
}

// Optional trailing fields of a def record from index `k` on (`kst` at 11, struct guard info at 12), or nil.
func xaAirLDefTail(d any, k any) any {
	if (d == nil) {
		return nil
	} else if (k <= 0) {
		return d
	} else {
		return xaAirLDefTail(alTail(d), alWrap((k - 1)))
	}
}

// Parse a top-level `def`/`defun` form into a normalized definition record with params, return guards,
// caps, and stripped body.
func xaAirLParseDef(form any) any {
	if ((!alTruthy(xaAirProperListP(form))) || (xaListLen(form) < 4)) {
		return xaAirErr("air-lower: malformed def form")
	} else {
		fname := xaAirIdentStr(nth(1, form))
		pforms := nth(2, form)
		rest := alTail(alTail(alTail(form)))
		if (fname == nil) {
			return xaAirErr("air-lower: def name must be non-empty symbol")
		} else if (!alTruthy(xaAirProperListP(pforms))) {
			return xaAirErr("air-lower: def params must be proper list")
		} else {
			pr := xaAirLParseParamsFull(pforms)
			if alTruthy(xaAirErrP(pr)) {
				return pr
			} else {
				pinfo := alTail(pr)
				params := nth(0, pinfo)
				pguards := nth(1, pinfo)
				rawPnames := nth(2, pinfo)
				hasRet := alAnd(
					pairp(rest),
					func() any {
						return alAnd(xaAirLSymEq(alHead(rest), "->"), func() any { return pairp(alTail(rest)) })
					},
				)
				rawret := func() any { if alTruthy(hasRet) { return nth(1, rest) }; return nil }()
				afterRet := func() any { if alTruthy(hasRet) { return alTail(alTail(rest)) }; return rest }()
				hasCap := alAnd(
					pairp(afterRet),
					func() any {
						return alAnd(
							pairp(alTail(afterRet)),
							func() any {
								return alOr(
									xaAirLBangSymP(alHead(afterRet)),
									func() any {
										return alAnd(pairp(alHead(afterRet)), func() any { return xaAirLBangSymP(alHead(alHead(afterRet))) })
									},
								)
							},
						)
					},
				)
				cr := func() any { if alTruthy(hasCap) { return xaAirLParseCaps(alHead(afterRet)) }; return xaAirOk(0) }()
				body0 := func() any { if alTruthy(hasCap) { return alTail(afterRet) }; return afterRet }()
				body := xaAirLStripContracts(body0)
				if alTruthy(xaAirErrP(cr)) {
					return cr
				} else if (xaListLen(params) > 1030) {
					return xaAirErr(alCat("air-lower: Too many function parameters (max 1030) in ", fname))
				} else if (body == nil) {
					return xaAirErr(alCat("air-lower: empty body in ", fname))
				} else {
					retcnt := func() any { if alTruthy(hasRet) { return xaAirLRetCountFromType(rawret) }; return 1 }()
					rguards := func() any { if alTruthy(hasRet) { return xaAirLRetGuardsFromType(rawret) }; return nil }()
					if (retcnt > 8) {
						return xaAirErr("values: more than 8 return values not supported")
					} else {
						return xaAirOk([]any{fname, params, retcnt, alTail(cr), body, nil, pguards, rguards, hasRet, rawPnames})
					}
				}
			}
		}
	}
}

// Run the multi-value prefilter and fixpoint return-arity inference across all module definitions, then find the
// exact multi-value functions. Imported signatures (`sigs0` entries no local def overrides, e.g. XAO externs whose
// dynamic -1 count is unknown) seed the map so a local tail call to them widens the caller exactly as a funcall does.
func xaAirLResolveRetcnts(defs0 any, sigs0 any) any {
	rm0 := xaAirLFnsigsToRetmapDefs(defs0, xaAirLFnsigsToRetmap(sigs0))
	mvSet := xaAirLBuildMvCandSet(defs0, map[any]any{})
	mvDefs := xaAirLFilterMvDefs(defs0, mvSet, rm0, nil)
	rm1 := func() any { if (mvDefs == nil) { return rm0 }; return xaAirLRetcntFpLoop(mvDefs, rm0, alWrap((xaListLen(mvDefs) + 2))) }()
	ex0 := xaAirLExactCands(mvDefs, rm1, map[any]any{})
	ex1 := func() any { if (alLen(ex0) == 0) { return ex0 }; return xaAirLExactFpLoop(mvDefs, rm1, sigs0, ex0, alWrap((xaListLen(mvDefs) + 2))) }()
	return xaAirLApplyRetcntDefs(defs0, rm1, ex1, sigs0, nil)
}

// Tail-position worklist: t when every path returns exactly `n` values (non-call tails pad to `n`; tail calls must hit an
// exact local function of count `n`); nil for other user/imported, closure, funcall/apply, `->>` or catch tails.
func xaAirLExactMvLoop(stk any, n any, fnRetMap any, sigs any, exactM any) any {
	if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := nth(1, it)
		env := nth(2, it)
		if (!pairp(e)) {
			return xaAirLExactMvLoop(rem, n, fnRetMap, sigs, exactM)
		} else if ((!alTruthy(xaAirProperListP(e))) || (!symbolp(alHead(e)))) {
			return nil
		} else {
			hn := symbolToString(alHead(e))
			args := alTail(e)
			if (alEqual(hn, "quote") ||
				alEqual(hn, "lambda") ||
				alEqual(hn, "values") ||
				alEqual(hn, "__xa_vec_lit") ||
				alEqual(hn, "__xa_while") ||
				alEqual(hn, "__xa_setq") ||
				alEqual(hn, "__xa_raw_f64_struct") ||
				alEqual(hn, "__xa_raw_f64_ref") ||
				alEqual(hn, "__xa_raw_i64_struct") ||
				alEqual(hn, "__xa_raw_i64_ref") ||
				alEqual(hn, "__xa_plain_vec_p") ||
				alEqual(hn, "__xa_raw_f64_struct_p") ||
				alEqual(hn, "__xa_raw_i64_struct_p") ||
				alEqual(hn, "__xa_lam_ret")) {
				return xaAirLExactMvLoop(rem, n, fnRetMap, sigs, exactM)
			} else if alEqual(hn, "__xa_uniq") {
				return xaAirLExactMvLoop(
					func() any { if pairp(alTail(args)) { return alCons([]any{alSym("tail"), nth(1, args), env, nil}, rem) }; return rem }(),
					n,
					fnRetMap,
					sigs,
					exactM,
				)
			} else if (alEqual(hn, "catch-return") || alEqual(hn, "return-val") || alEqual(hn, "->>")) {
				return nil
			} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena") || alEqual(hn, "and") || alEqual(hn, "or")) {
				return xaAirLExactMvLoop(
					xaAirLPushSeqMode(args, alSym("tail"), env, nil, rem),
					n,
					fnRetMap,
					sigs,
					exactM,
				)
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				if ((args == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return nil
				} else {
					return xaAirLExactMvLoop(
						xaAirLPushSeqMode(alTail(args), alSym("tail"), xaAirLBindLetNames(alHead(args), env), nil, rem),
						n,
						fnRetMap,
						sigs,
						exactM,
					)
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if ((args == nil) || (alTail(args) == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return nil
				} else {
					return xaAirLExactMvLoop(
						xaAirLPushSeqMode(
							alTail(alTail(args)),
							alSym("tail"),
							xaAirLBindSymNames(alHead(args), env),
							nil,
							rem,
						),
						n,
						fnRetMap,
						sigs,
						exactM,
					)
				}
			} else if alEqual(hn, "if") {
				s1 := func() any { if pairp(alTail(args)) { return alCons([]any{alSym("tail"), nth(1, args), env, nil}, rem) }; return rem }()
				s2 := func() any { if (pairp(alTail(args)) && pairp(alTail(alTail(args)))) { return alCons([]any{alSym("tail"), nth(2, args), env, nil}, s1) }; return s1 }()
				return xaAirLExactMvLoop(s2, n, fnRetMap, sigs, exactM)
			} else if alEqual(hn, "cond") {
				return xaAirLExactMvLoop(
					xaAirLPushCondClauses(args, alSym("tail"), env, nil, rem),
					n,
					fnRetMap,
					sigs,
					exactM,
				)
			} else if alEqual(hn, "case") {
				if (args == nil) {
					return xaAirLExactMvLoop(rem, n, fnRetMap, sigs, exactM)
				} else {
					return xaAirLExactMvLoop(
						alTail(xaAirLPushCaseClauses(alTail(args), alSym("tail"), env, nil, rem, nil)),
						n,
						fnRetMap,
						sigs,
						exactM,
					)
				}
			} else {
				aliasP := xaBiAliasP(hn)
				bn := func() any { if alTruthy(aliasP) { return xaBiName(hn) }; return hn }()
				if ((!alTruthy(aliasP)) && alTruthy(xaSbHasP(hn, env))) {
					return nil
				} else if ((!alTruthy(aliasP)) && (alTruthy(xaSbHasP(hn, fnRetMap)) || alTruthy(xaSbHasP(hn, sigs)))) {
					if (alTruthy(xaSbGetVal(hn, exactM)) && alEqual(xaSbGetVal(hn, fnRetMap), n)) {
						return xaAirLExactMvLoop(rem, n, fnRetMap, sigs, exactM)
					} else {
						return nil
					}
				} else if (alEqual(bn, "funcall") || alEqual(bn, "apply")) {
					return nil
				} else {
					return xaAirLExactMvLoop(rem, n, fnRetMap, sigs, exactM)
				}
			}
		}
	}
}

// Optimistic exact-MV candidates: unannotated non-entry definitions whose inferred return count is >= 2.
func xaAirLExactCands(defs any, fnRetMap any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		d := alHead(defs)
		rc := xaSbGetVal(nth(0, d), fnRetMap)
		return xaAirLExactCands(
			alTail(defs),
			fnRetMap,
			func() any { if (numberp(rc) && (rc >= 2) && (!(alTruthy(nth(5, d)))) && (!(alTruthy(nth(8, d))))) { return xaSbPut(nth(0, d), true, acc) }; return acc }(),
		)
	}
}

// One pass dropping candidates that have an inexact tail position under the current exact set.
func xaAirLExactFpPass(defs any, fnRetMap any, sigs any, exactM any, changed any) any {
	if (defs == nil) {
		return alCons(exactM, changed)
	} else {
		d := alHead(defs)
		fname := nth(0, d)
		if (!(alTruthy(xaSbGetVal(fname, exactM)))) {
			return xaAirLExactFpPass(alTail(defs), fnRetMap, sigs, exactM, changed)
		} else {
			n := xaSbGetVal(fname, fnRetMap)
			env0 := xaAirLSeedParamNamesSet(nth(9, d), map[any]any{})
			ok := xaAirLExactMvLoop(
				[]any{[]any{alSym("tail"), alHead(reverse(nth(4, d))), env0, nil}},
				n,
				fnRetMap,
				sigs,
				exactM,
			)
			if alTruthy(ok) {
				return xaAirLExactFpPass(alTail(defs), fnRetMap, sigs, exactM, changed)
			} else {
				return xaAirLExactFpPass(alTail(defs), fnRetMap, sigs, xaSbPut(fname, nil, exactM), true)
			}
		}
	}
}

// Iterate the exact-MV pass to its greatest fixpoint (a non-converged bound falls back to no exact functions).
func xaAirLExactFpLoop(defs any, fnRetMap any, sigs any, exactM any, iters any) any {
	if (iters <= 0) {
		return map[any]any{}
	} else {
		res := xaAirLExactFpPass(defs, fnRetMap, sigs, exactM, nil)
		if (alTail(res) == nil) {
			return alHead(res)
		} else {
			return xaAirLExactFpLoop(defs, fnRetMap, sigs, alHead(res), alWrap((iters - 1)))
		}
	}
}

// Partition top-level forms into function definitions and top-level statements, synthesizing the entry
// function and resolving return arities.
func xaAirLScanTopLoop(forms any, fnSigs any, defsRev any, topsRev any, topFnName any) any {
	if (forms == nil) {
		tfn := func() any { if (stringp(topFnName) && (alLen(topFnName) > 0)) { return topFnName }; return "xa_main" }()
		baseRes := func() any {
			if (topsRev == nil) {
				return xaAirOk([]any{fnSigs, reverse(defsRev)})
			} else if alTruthy(xaSbHasP(tfn, fnSigs)) {
				return xaAirErr(alCat("air-lower: top-level expressions conflict with existing ", alCat(tfn, " definition")))
			} else {
				mainDef := []any{tfn, nil, 1, 0, reverse(topsRev), true, nil, nil, true, nil}
				nsigs := xaSbPut(tfn, []any{0, 1, 0}, fnSigs)
				return xaAirOk([]any{nsigs, reverse(alCons(mainDef, defsRev))})
			}
		}()
		if alTruthy(xaAirErrP(baseRes)) {
			return baseRes
		} else {
			return xaAirOk(xaAirLResolveRetcnts(nth(1, alTail(baseRes)), nth(0, alTail(baseRes))))
		}
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if pairp(f) {
			hn := xaAirLHeadName(f)
			if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				dr := xaAirLParseDef(f)
				if alTruthy(xaAirErrP(dr)) {
					return dr
				} else {
					d := alTail(dr)
					fnm := nth(0, d)
					if alTruthy(xaSbHasP(fnm, fnSigs)) {
						return xaAirErr(alCat("air-lower: duplicate function ", fnm))
					} else {
						nsigs := xaSbPut(fnm, []any{xaListLen(nth(1, d)), nth(2, d), nth(3, d), nth(7, d)}, fnSigs)
						return xaAirLScanTopLoop(rem, nsigs, alCons(d, defsRev), topsRev, topFnName)
					}
				}
			} else if alEqual(hn, "extern-c") {
				d := xaFfiParseExtern(f)
				anm := xaFfiExtAlienName(d)
				csym := xaFfiExtCSym(d)
				ps := xaFfiExtParams(d)
				rty := xaFfiExtRet(d)
				if alTruthy(xaSbHasP(anm, fnSigs)) {
					return xaAirErr(alCat("air-lower: duplicate function ", anm))
				} else {
					nsigs := xaSbPut(
						anm,
						[]any{xaFfiListLen(ps), 1, 512, nil, nil, nil, alSym("extern-c"), csym, ps, rty},
						fnSigs,
					)
					return xaAirLScanTopLoop(rem, nsigs, defsRev, topsRev, topFnName)
				}
			} else if (alEqual(hn, "export") ||
				alEqual(hn, "export-c") ||
				alEqual(hn, "module") ||
				alEqual(hn, "import") ||
				alEqual(hn, "declare")) {
				return xaAirLScanTopLoop(rem, fnSigs, defsRev, topsRev, topFnName)
			} else {
				return xaAirLScanTopLoop(rem, fnSigs, defsRev, alCons(f, topsRev), topFnName)
			}
		} else {
			return xaAirLScanTopLoop(rem, fnSigs, defsRev, alCons(f, topsRev), topFnName)
		}
	}
}

// Verify that every `->>` pipeline step is a callable symbol or proper list and not a special form.
func xaAirLValidateThreadSteps(steps any) any {
	if (steps == nil) {
		return xaAirOk(true)
	} else {
		s := alHead(steps)
		if (symbolp(s) && (!(s == nil)) && (!(alEq(s, true)))) {
			if alTruthy(xaAirLSpecialFormP(symbolToString(s))) {
				return xaAirErr(alCat("air-lower: special form not allowed as ->> step: ", symbolToString(s)))
			} else {
				return xaAirLValidateThreadSteps(alTail(steps))
			}
		} else if (pairp(s) && alTruthy(xaAirProperListP(s))) {
			if (symbolp(alHead(s)) && alTruthy(xaAirLSpecialFormP(symbolToString(alHead(s))))) {
				return xaAirErr(alCat("air-lower: special form not allowed as ->> step: ", symbolToString(alHead(s))))
			} else {
				return xaAirLValidateThreadSteps(alTail(steps))
			}
		} else {
			return xaAirErr("air-lower: invalid ->> step")
		}
	}
}

// Lower a `quote` datum into an `h.const` immediate or interned module data reference.
func xaAirLQuoteEval(qval any, st any) any {
	if (qval == nil) {
		return xaAirLEmitNil(st)
	} else if alEq(qval, true) {
		return xaAirLEmitT(st)
	} else if numberp(qval) {
		return xaAirLEmitInt(qval, st)
	} else if f64p(qval) {
		return xaAirLEmitF64(qval, st)
	} else if stringp(qval) {
		return xaAirLEmitStrConst(qval, st)
	} else if symbolp(qval) {
		return xaAirLEmitSym(symbolToString(qval), st)
	} else if vecp(qval) {
		return xaAirLEmitVecDataSrc(qval, qval, st)
	} else if pairp(qval) {
		if (alTruthy(xaAirProperListP(qval)) &&
			symbolp(alHead(qval)) &&
			alTruthy(xaAirLSymEq(alHead(qval), "__xa_vec_lit"))) {
			return xaAirLEmitVecDataSrc(qval, xaAirListToVec(alTail(qval)), st)
		} else {
			return xaAirLEmitPairDataSrc(qval, qval, st)
		}
	} else {
		return xaAirLEmitNil(st)
	}
}

// Builtins the lowerer expands inline rather than via a runtime `rt_clo_*` symbol. `fixnump` is the whole list:
// direct calls lower to one `h.is fix` tag test on x86-64 and AArch64, and value-position references synthesize
// a zero-capture pure lambda `(lambda (__xa_fp_x) (__xa_b_fixnump __xa_fp_x))` so `(map fixnump xs)` and
// Phase 19 builtin parity work without adding a runtime template entry.
func xaAirLInlineOnlyBuiltinP(bnm any) any {
	return alEqual(bnm, "fixnump")
}

// Map a single-argument type predicate builtin (e.g. `pairp`, `f64p`) to its AIR `h.is` kind name. `fixnump`
// and the compiler-synthesized `__xa_fixp` (user code cannot name `__xa_` operators) share the one-op `fix`
// tag test, so `fixnump` needs no runtime routine and no x86-64 template entry of its own.
func xaAirLPredKind(hn any) any {
	if alEqual(hn, "pairp") {
		return "pair"
	} else if alEqual(hn, "stringp") {
		return "string"
	} else if alEqual(hn, "symbolp") {
		return "symbol"
	} else if alEqual(hn, "vecp") {
		return "vec"
	} else if alEqual(hn, "f64p") {
		return "f64"
	} else if alEqual(hn, "mapp") {
		return "map"
	} else if alEqual(hn, "pidp") {
		return "pid"
	} else if alEqual(hn, "slicep") {
		return "slice"
	} else if alEqual(hn, "strbufp") {
		return "strbuf"
	} else if alEqual(hn, "functionp") {
		return "closure"
	} else if alEqual(hn, "i64-vecp") {
		return "i64-vec"
	} else if alEqual(hn, "f64-vecp") {
		return "f64-vec"
	} else if alEqual(hn, "f32-vecp") {
		return "f32-vec"
	} else if alEqual(hn, "i32-vecp") {
		return "i32-vec"
	} else if alEqual(hn, "u8-vecp") {
		return "u8-vec"
	} else if alEqual(hn, "futurep") {
		return "future"
	} else if (alEqual(hn, "fixnump") || alEqual(hn, "__xa_fixp")) {
		return "fix"
	} else {
		return nil
	}
}

// Map a binary comparison builtin (generic, fixnum, `eq`, `equal`) to its AIR-H `b1`-producing opcode.
func xaAirLCmpOp(hn string) any {
	if alEqual(hn, "<") {
		return "h.lt"
	} else if alEqual(hn, "<=") {
		return "h.le"
	} else if alEqual(hn, ">") {
		return "h.gt"
	} else if (alEqual(hn, ">=") || alEqual(hn, "__xa_contract_nonnegative")) {
		return "h.ge"
	} else if alEqual(hn, "=") {
		return "h.num.eq"
	} else if alEqual(hn, "fx<") {
		return "h.fx.lt"
	} else if alEqual(hn, "fx<=") {
		return "h.fx.le"
	} else if alEqual(hn, "fx>") {
		return "h.fx.gt"
	} else if alEqual(hn, "fx>=") {
		return "h.fx.ge"
	} else if alEqual(hn, "fx=") {
		return "h.fx.eq"
	} else if alEqual(hn, "eq") {
		return "h.eq"
	} else if alEqual(hn, "equal") {
		return "h.equal"
	} else {
		return nil
	}
}

// Map a unary structural builtin (`car`, `cdr`, `vec-len`, `string-length`) to its AIR-H opcode.
func xaAirLUnaryHOp(hn string) any {
	if alEqual(hn, "car") {
		return "h.car"
	} else if alEqual(hn, "cdr") {
		return "h.cdr"
	} else if alEqual(hn, "vec-len") {
		return "h.vec.len"
	} else if alEqual(hn, "string-length") {
		return "h.str.len"
	} else {
		return nil
	}
}

// Expand 2-deep cons accessors (`cadr`, `cddr`, `caar`, `cdar`) into ordered pairs of `h.car`/`h.cdr` opcodes.
func xaAirLCompoundPairOps(hn string) any {
	if alEqual(hn, "cadr") {
		return alCons("h.cdr", "h.car")
	} else if alEqual(hn, "cddr") {
		return alCons("h.cdr", "h.cdr")
	} else if alEqual(hn, "caar") {
		return alCons("h.car", "h.car")
	} else if alEqual(hn, "cdar") {
		return alCons("h.car", "h.cdr")
	} else {
		return nil
	}
}

// Map a binary fixnum, pair, vector, string-byte, or map builtin to its AIR-H opcode.
func xaAirLBinaryHOp(hn string) any {
	if alEqual(hn, "fx+") {
		return "h.fx.add"
	} else if alEqual(hn, "fx*") {
		return "h.fx.mul"
	} else if alEqual(hn, "fx/") {
		return "h.fx.div"
	} else if alEqual(hn, "fxmod") {
		return "h.fx.mod"
	} else if alEqual(hn, "fxand") {
		return "h.fx.and"
	} else if alEqual(hn, "fxor") {
		return "h.fx.or"
	} else if alEqual(hn, "fxxor") {
		return "h.fx.xor"
	} else if alEqual(hn, "fxshl") {
		return "h.fx.shl"
	} else if alEqual(hn, "fxshr") {
		return "h.fx.shr"
	} else if alEqual(hn, "cons") {
		return "h.cons"
	} else if alEqual(hn, "mod") {
		return "h.mod"
	} else if alEqual(hn, "vec-ref") {
		return "h.vec.ref"
	} else if (alEqual(hn, "char-code-at") || alEqual(hn, "byte")) {
		return "h.str.byte"
	} else if (alEqual(hn, "get") || alEqual(hn, "map-get")) {
		return "h.map.get"
	} else {
		return nil
	}
}

// Map a ternary container update builtin (`vec-set`, `map-put`) to its AIR-H opcode.
func xaAirLTernaryHOp(hn any) any {
	if alEqual(hn, "vec-set") {
		return "h.vec.set"
	} else if alEqual(hn, "map-put") {
		return "h.map.put"
	} else {
		return nil
	}
}

// Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte `< 109` (`_`..`l`), else nil.
func xaAirLRtBuiltinLo(hn any) any {
	if alEqual(hn, "len") {
		return []any{1, 1, "rt_b_len", nil}
	} else if alEqual(hn, "length") {
		return []any{1, 1, "rt_b_length", nil}
	} else if alEqual(hn, "at") {
		return []any{2, 2, "rt_b_at", nil}
	} else if alEqual(hn, "elt") {
		return []any{2, 2, "rt_b_elt", nil}
	} else if alEqual(hn, "append") {
		return []any{0, -1, "rt_b_append", nil}
	} else if alEqual(hn, "assoc") {
		return []any{2, 2, "rt_b_assoc", nil}
	} else if alEqual(hn, "del") {
		return []any{2, 2, "rt_b_map_del", nil}
	} else if alEqual(hn, "has") {
		return []any{2, 2, "rt_b_map_has", nil}
	} else if alEqual(hn, "apply") {
		return []any{2, -1, "rt_b_apply", "dyn"}
	} else if alEqual(hn, "funcall") {
		return []any{1, -1, "rt_b_funcall", "dyn"}
	} else if alEqual(hn, "char-code") {
		return []any{1, 1, "rt_b_char_code", nil}
	} else if alEqual(hn, "int") {
		return []any{1, 1, "rt_b_int", nil}
	} else if alEqual(hn, "f64") {
		return []any{1, 1, "rt_b_f64", nil}
	} else if alEqual(hn, "f64->int") {
		return []any{1, 1, "rt_b_f64_to_int", nil}
	} else if alEqual(hn, "f64->str") {
		return []any{1, 1, "rt_b_f64_to_str", nil}
	} else if alEqual(hn, "f64+") {
		return []any{2, 2, "rt_b_f64_add", nil}
	} else if alEqual(hn, "f64-") {
		return []any{2, 2, "rt_b_f64_sub", nil}
	} else if alEqual(hn, "f64*") {
		return []any{2, 2, "rt_b_f64_mul", nil}
	} else if alEqual(hn, "f64/") {
		return []any{2, 2, "rt_b_f64_div", nil}
	} else if alEqual(hn, "f64sqrt") {
		return []any{1, 1, "rt_b_f64_sqrt", nil}
	} else if alEqual(hn, "f64<") {
		return []any{2, 2, "rt_b_f64_lt", nil}
	} else if alEqual(hn, "f64>") {
		return []any{2, 2, "rt_b_f64_gt", nil}
	} else if alEqual(hn, "f64=") {
		return []any{2, 2, "rt_b_f64_eq", nil}
	} else if alEqual(hn, "format-sexp") {
		return []any{1, 1, "rt_b_format_sexp", nil}
	} else if alEqual(hn, "ffi-ptr-add") {
		return []any{2, 2, "rt_ffi_ptr_add", "ffi"}
	} else if alEqual(hn, "ffi-read-bytes") {
		return []any{2, 2, "rt_ffi_read_bytes", "ffi"}
	} else if alEqual(hn, "ffi-write-bytes") {
		return []any{3, 3, "rt_ffi_write_bytes", "ffi"}
	} else if alEqual(hn, "ffi-read-str") {
		return []any{2, 2, "rt_ffi_read_str", "ffi"}
	} else if alEqual(hn, "ffi-read-cstr") {
		return []any{2, 2, "rt_ffi_read_cstr", "ffi"}
	} else if alEqual(hn, "ffi-read-i64") {
		return []any{2, 2, "rt_ffi_read_i64", "ffi"}
	} else if alEqual(hn, "ffi-write-i64") {
		return []any{3, 3, "rt_ffi_write_i64", "ffi"}
	} else if alEqual(hn, "ffi-read-f64") {
		return []any{2, 2, "rt_ffi_read_f64", "ffi"}
	} else if alEqual(hn, "ffi-write-f64") {
		return []any{3, 3, "rt_ffi_write_f64", "ffi"}
	} else if alEqual(hn, "ffi-alloc-buf") {
		return []any{1, 1, "rt_ffi_alloc_buf", "ffi"}
	} else if alEqual(hn, "ffi-free-buf") {
		return []any{2, 2, "rt_ffi_free_buf", "ffi"}
	} else if alEqual(hn, "ffi-read-u8") {
		return []any{2, 2, "rt_ffi_read_u8", "ffi"}
	} else if alEqual(hn, "ffi-write-u8") {
		return []any{3, 3, "rt_ffi_write_u8", "ffi"}
	} else if alEqual(hn, "ffi-memcpy") {
		return []any{3, 3, "rt_ffi_memcpy", "ffi"}
	} else if alEqual(hn, "ffi-memset") {
		return []any{3, 3, "rt_ffi_memset", "ffi"}
	} else if alEqual(hn, "ffi-find-json-special") {
		return []any{3, 3, "rt_ffi_find_json_special", "ffi"}
	} else if alEqual(hn, "ffi-skip-json-ws") {
		return []any{3, 3, "rt_ffi_skip_json_ws", "ffi"}
	} else if alEqual(hn, "ffi-span-eq") {
		return []any{3, 3, "rt_ffi_span_eq", "ffi"}
	} else if alEqual(hn, "ffi-copy-at") {
		return []any{5, 5, "rt_ffi_copy_at", "ffi"}
	} else if alEqual(hn, "ffi-scan-copy-json-str") {
		return []any{6, 6, "rt_ffi_scan_copy_json_str", "ffi"}
	} else if alEqual(hn, "ffi-parse-i64-to") {
		return []any{5, 5, "rt_ffi_parse_i64_to", "ffi"}
	} else if alEqual(hn, "ffi-parse-f64-to") {
		return []any{5, 5, "rt_ffi_parse_f64_to", "ffi"}
	} else if alEqual(hn, "ffi-read-f64-vec") {
		return []any{2, 2, "rt_ffi_read_f64_vec", "ffi"}
	} else if alEqual(hn, "ffi-read-f64-vec-into!") {
		return []any{3, 3, "rt_ffi_read_f64_vec_into", "ffi"}
	} else if alEqual(hn, "ffi-write-f64-vec") {
		return []any{3, 3, "rt_ffi_write_f64_vec", "ffi"}
	} else if alEqual(hn, "ffi-read-i64-vec") {
		return []any{2, 2, "rt_ffi_read_i64_vec", "ffi"}
	} else if alEqual(hn, "ffi-write-i64-vec") {
		return []any{3, 3, "rt_ffi_write_i64_vec", "ffi"}
	} else if alEqual(hn, "ffi-f64-dot-ptr") {
		return []any{3, 3, "rt_ffi_f64_dot_ptr", "ffi"}
	} else if alEqual(hn, "ffi-f64-dot-norm-ptr") {
		return []any{3, 3, "rt_ffi_f64_dot_norm_ptr", "ffi"}
	} else if alEqual(hn, "cli-args") {
		return []any{0, 0, "rt_b_cli_args", "io"}
	} else if alEqual(hn, "append-file") {
		return []any{2, 2, "rt_b_append_file", "fs-rw"}
	} else if alEqual(hn, "fd-open") {
		return []any{3, 3, "rt_b_fd_open", "fs-rw"}
	} else if alEqual(hn, "fd-close") {
		return []any{1, 1, "rt_b_fd_close", "fs-rw"}
	} else if alEqual(hn, "fd-size") {
		return []any{1, 1, "rt_b_fd_size", "fs-ro"}
	} else if alEqual(hn, "fd-pread") {
		return []any{3, 3, "rt_b_fd_pread", "fs-ro"}
	} else if alEqual(hn, "fd-pwrite") {
		return []any{3, 3, "rt_b_fd_pwrite", "fs-rw"}
	} else if alEqual(hn, "fd-write-append") {
		return []any{2, 2, "rt_b_fd_write_append", "fs-rw"}
	} else if alEqual(hn, "fd-pread-u8") {
		return []any{3, 3, "rt_b_fd_pread_u8", "fs-ro"}
	} else if alEqual(hn, "fd-pwrite-u8") {
		return []any{5, 5, "rt_b_fd_pwrite_u8", "fs-rw"}
	} else if alEqual(hn, "fd-fdatasync") {
		return []any{1, 1, "rt_b_fd_fdatasync", "fs-rw"}
	} else if alEqual(hn, "fd-ftruncate") {
		return []any{2, 2, "rt_b_fd_ftruncate", "fs-rw"}
	} else if alEqual(hn, "fd-fsync-dir") {
		return []any{1, 1, "rt_b_fd_fsync_dir", "fs-rw"}
	} else if alEqual(hn, "fd-flock") {
		return []any{2, 2, "rt_b_fd_flock", "fs-rw"}
	} else if alEqual(hn, "fd-mmap-ro") {
		return []any{3, 3, "rt_b_fd_mmap_ro", "fs-ro"}
	} else if alEqual(hn, "fd-munmap") {
		return []any{1, 1, "rt_b_fd_munmap", "fs-ro"}
	} else if alEqual(hn, "fd-mmap-len") {
		return []any{1, 1, "rt_b_fd_mmap_len", "fs-ro"}
	} else if alEqual(hn, "fd-mmap-read-u8") {
		return []any{3, 3, "rt_b_fd_mmap_read_u8", "fs-ro"}
	} else if alEqual(hn, "fd-mmap-read-i64") {
		return []any{2, 2, "rt_b_fd_mmap_read_i64", "fs-ro"}
	} else if alEqual(hn, "fd-mmap-read-i64-vec") {
		return []any{3, 3, "rt_b_fd_mmap_read_i64_vec", "fs-ro"}
	} else if alEqual(hn, "fd-mmap-read-f64-vec") {
		return []any{3, 3, "rt_b_fd_mmap_read_f64_vec", "fs-ro"}
	} else if alEqual(hn, "__xa_b_f64") {
		return []any{1, 1, "rt_b_f64", nil}
	} else if alEqual(hn, "__xa_slice_chk") {
		return []any{3, 3, "rt_slice_chk", nil}
	} else if alEqual(hn, "__xa_str_range_to_str") {
		return []any{3, 3, "rt_str_range_to_str", nil}
	} else if alEqual(hn, "__xa_str_range_to_sym") {
		return []any{3, 3, "rt_str_range_to_sym", nil}
	} else if alEqual(hn, "__xa_map_get_str_range") {
		return []any{4, 4, "rt_map_get_str_range", nil}
	} else if alEqual(hn, "__xa_str_range_eq") {
		return []any{4, 4, "rt_str_range_eq", nil}
	} else {
		return nil
	}
}

// Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte in `109..114` (`m`..`r`), else nil.
func xaAirLRtBuiltinMid(hn any) any {
	if alEqual(hn, "nth") {
		return []any{2, 2, "rt_b_nth", nil}
	} else if alEqual(hn, "put") {
		return []any{3, 3, "rt_b_put", nil}
	} else if alEqual(hn, "reverse") {
		return []any{1, 1, "rt_b_reverse", nil}
	} else if alEqual(hn, "member") {
		return []any{2, 2, "rt_b_member", nil}
	} else if alEqual(hn, "make-map") {
		return []any{0, 0, "rt_b_make_map", nil}
	} else if alEqual(hn, "map-has") {
		return []any{2, 2, "rt_b_map_has", nil}
	} else if alEqual(hn, "map-del") {
		return []any{2, 2, "rt_b_map_del", nil}
	} else if alEqual(hn, "map-len") {
		return []any{1, 1, "rt_b_map_len", nil}
	} else if alEqual(hn, "map-keys") {
		return []any{1, 1, "rt_b_map_keys", nil}
	} else if alEqual(hn, "map-from-pairs") {
		return []any{1, 1, "rt_b_map_from_pairs", nil}
	} else if alEqual(hn, "map-merge") {
		return []any{2, 2, "rt_b_map_merge", nil}
	} else if alEqual(hn, "number-to-string") {
		return []any{1, 1, "rt_b_number_to_string", nil}
	} else if alEqual(hn, "numberp") {
		return []any{1, 1, "rt_b_numberp", nil}
	} else if alEqual(hn, "parse-lisp") {
		return []any{1, 1, "rt_b_parse_lisp", nil}
	} else if alEqual(hn, "print") {
		return []any{0, -1, "rt_b_print", "io"}
	} else if alEqual(hn, "print-err") {
		return []any{0, -1, "rt_b_print_err", "io"}
	} else if alEqual(hn, "read-line") {
		return []any{0, 0, "rt_b_read_line", "io"}
	} else if alEqual(hn, "proc-spawn") {
		return []any{1, 1, "rt_b_proc_spawn", "exec"}
	} else if alEqual(hn, "proc-write") {
		return []any{2, 2, "rt_b_proc_write", "exec"}
	} else if alEqual(hn, "proc-read-line") {
		return []any{1, 1, "rt_b_proc_read_line", "exec"}
	} else if alEqual(hn, "proc-wait") {
		return []any{1, 1, "rt_b_proc_wait", "exec"}
	} else if alEqual(hn, "read-file") {
		return []any{1, 1, "rt_b_read_file", "fs-ro"}
	} else {
		return nil
	}
}

// Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte `>= 115` (`s`..`z`), else nil.
func xaAirLRtBuiltinHi(hn any) any {
	if alEqual(hn, "str") {
		return []any{1, 1, "rt_b_str", nil}
	} else if alEqual(hn, "sym") {
		return []any{1, 1, "rt_b_sym", nil}
	} else if (alEqual(hn, "sub") || alEqual(hn, "substring")) {
		return []any{3, 3, "rt_b_substring", nil}
	} else if alEqual(hn, "symbol-to-string") {
		return []any{1, 1, "rt_b_symbol_to_string", nil}
	} else if alEqual(hn, "string-downcase") {
		return []any{1, 1, "rt_b_string_downcase", nil}
	} else if alEqual(hn, "string-to-symbol") {
		return []any{1, 1, "rt_b_string_to_symbol", nil}
	} else if alEqual(hn, "string-to-number") {
		return []any{1, 1, "rt_b_string_to_number", nil}
	} else if alEqual(hn, "string-ref") {
		return []any{2, 2, "rt_b_string_ref", nil}
	} else if alEqual(hn, "string-find") {
		return []any{3, 3, "rt_b_string_find", nil}
	} else if alEqual(hn, "string-eq-at") {
		return []any{3, 3, "rt_b_string_eq_at", nil}
	} else if alEqual(hn, "string-join") {
		return []any{2, 2, "rt_b_string_join", nil}
	} else if alEqual(hn, "sha256") {
		return []any{1, 1, "rt_b_sha256", nil}
	} else if alEqual(hn, "sys-argv") {
		return []any{0, 0, "rt_b_sys_argv", "io"}
	} else if alEqual(hn, "sys-time-ns") {
		return []any{0, 0, "rt_b_sys_time_ns", "io"}
	} else if alEqual(hn, "sys-random-bytes") {
		return []any{1, 1, "rt_b_sys_random_bytes", "fs-ro"}
	} else if alEqual(hn, "sys-fd-read-ptr") {
		return []any{3, 3, "rt_b_sys_fd_read_ptr", "io+ffi"}
	} else if alEqual(hn, "sys-fd-read-exact-ptr") {
		return []any{3, 3, "rt_b_sys_fd_read_exact_ptr", "io+ffi"}
	} else if alEqual(hn, "sys-fd-write-ptr") {
		return []any{3, 3, "rt_b_sys_fd_write_ptr", "io+ffi"}
	} else if alEqual(hn, "sys-fd-read-bytes") {
		return []any{2, 2, "rt_b_sys_fd_read_bytes", "io+fs-ro"}
	} else if alEqual(hn, "sys-fd-write-bytes") {
		return []any{4, 4, "rt_b_sys_fd_write_bytes", "io+fs-rw"}
	} else if alEqual(hn, "write-file") {
		return []any{2, 2, "rt_b_write_file", "fs-rw"}
	} else if alEqual(hn, "write-stdout") {
		return []any{1, 1, "rt_b_write_stdout", "io"}
	} else if alEqual(hn, "xa-try") {
		return []any{1, 1, "rt_b_xa_try", "try"}
	} else if alEqual(hn, "uring-probe") {
		return []any{0, 0, "rt_b_uring_probe", "fs-ro"}
	} else if alEqual(hn, "uring-batch-pwrite-sync") {
		return []any{4, 4, "rt_b_uring_batch_pwrite_sync", "fs-rw"}
	} else if alEqual(hn, "uring-batch-pread-u8") {
		return []any{3, 3, "rt_b_uring_batch_pread_u8", "fs-ro"}
	} else {
		return nil
	}
}

// Returns `(list min-args max-args rt-name cap-or-nil)` or nil, dispatched by first character before general fallback.
func xaAirLRtBuiltin(hn any) any {
	c0 := func() any { if (stringp(hn) && (alLen(hn) > 0)) { return alAt(hn, 0) }; return 0 }()
	hit := func() any {
		if (c0 < 109) {
			return xaAirLRtBuiltinLo(hn)
		} else if (c0 < 115) {
			return xaAirLRtBuiltinMid(hn)
		} else {
			return xaAirLRtBuiltinHi(hn)
		}
	}()
	if (!(hit == nil)) {
		return hit
	} else {
		bi := xaBuiltinInfo(hn)
		if (bi == nil) {
			return nil
		} else {
			ar := nth(0, bi)
			rt := nth(1, bi)
			rng := xaBuiltinArityRange(hn, ar)
			cap_2 := xaOpRequiredCap(hn)
			return []any{alHead(rng), alTail(rng), rt, cap_2}
		}
	}
}

// Left-fold a variadic arithmetic operator over evaluated SSA operands using binary AIR-H instructions.
func xaAirLFoldBinopLoop(op any, acc any, vnames any, st any) any {
	if (vnames == nil) {
		return alCons(acc, st)
	} else {
		r := xaAirLEmit1(
			"v",
			"val",
			op,
			[]any{[]any{alSym("var"), acc}, []any{alSym("var"), alHead(vnames)}},
			st,
		)
		return xaAirLFoldBinopLoop(op, alHead(r), alTail(vnames), alTail(r))
	}
}

// Fold the third and later operands of a direct +, - or * call, tagging each step `(attr vfold t)` so its cold path
// (rt_add2_fold / rt_sub2_fold / rt_mul2_fold) raises alien-eval's f64-fold diagnostic for a non-f64 operand.
func xaAirLFoldArithLoop(op any, acc any, vnames any, st any) any {
	if (vnames == nil) {
		return alCons(acc, st)
	} else {
		r := xaAirLEmit1Attrs(
			"v",
			"val",
			op,
			[]any{[]any{alSym("var"), acc}, []any{alSym("var"), alHead(vnames)}},
			[]any{[]any{"vfold", true}},
			st,
		)
		return xaAirLFoldArithLoop(op, alHead(r), alTail(vnames), alTail(r))
	}
}

// Left-fold a direct 2+ operand +, - or *: the first binary step is a plain AIR-H op (so (+ 1.5 2) still raises
// "Expected integer") and every later step continues the fold through xa-air-l-fold-arith-loop.
func xaAirLFoldArith(op any, vnames any, st any) any {
	r := xaAirLEmit1(
		"v",
		"val",
		op,
		[]any{[]any{alSym("var"), alHead(vnames)}, []any{alSym("var"), alHead(alTail(vnames))}},
		st,
	)
	return xaAirLFoldArithLoop(op, alHead(r), alTail(alTail(vnames)), alTail(r))
}

// Right-fold reversed evaluated element SSA values into a linked list via `h.cons` instructions.
func xaAirLBuildListLoop(revVs any, tailV any, st any) any {
	if (revVs == nil) {
		return alCons(tailV, st)
	} else {
		r := xaAirLEmit1(
			"p",
			"val",
			"h.cons",
			[]any{[]any{alSym("var"), alHead(revVs)}, []any{alSym("var"), tailV}},
			st,
		)
		return xaAirLBuildListLoop(alTail(revVs), alHead(r), alTail(r))
	}
}

// Sequentially insert evaluated key/value SSA pairs into a map via `h.map.put` instructions.
func xaAirLBuildMapLoop(vs any, curM any, st any) any {
	if (vs == nil) {
		return alCons(curM, st)
	} else {
		k := alHead(vs)
		v := nth(1, vs)
		r := xaAirLEmit1(
			"m",
			"val",
			"h.map.put",
			[]any{[]any{alSym("var"), curM}, []any{alSym("var"), k}, []any{alSym("var"), v}},
			st,
		)
		return xaAirLBuildMapLoop(alTail(alTail(vs)), alHead(r), alTail(r))
	}
}

// Validate parallel `let` bindings for syntactic well-formedness and duplicate variable names.
func xaAirLCheckLetBinds(bs any, seen any) any {
	if (bs == nil) {
		return xaAirOk(true)
	} else {
		bn := xaAirLLetBindName(alHead(bs))
		if (bn == nil) {
			return xaAirErr("air-lower: malformed let binding")
		} else {
			nm := alHead(bn)
			if alTruthy(xaSbHasP(nm, seen)) {
				return xaAirErr(alCat("air-lower: duplicate let binding ", nm))
			} else {
				return xaAirLCheckLetBinds(alTail(bs), xaSbPut(nm, true, seen))
			}
		}
	}
}

// Validate `mv-let`/`bind` target variable symbols, rejecting non-symbols and duplicates.
func xaAirLCheckMvVars(vars any, seen any) any {
	if (vars == nil) {
		return xaAirOk(true)
	} else {
		v := alHead(vars)
		if (!symbolp(v)) {
			return xaAirErr("air-lower: mv-let/bind target must be symbol")
		} else {
			nm := xaAirLVarSymStr(v)
			if (nm == nil) {
				return xaAirErr("air-lower: invalid mv-let/bind variable")
			} else if alTruthy(xaSbHasP(nm, seen)) {
				return xaAirErr(alCat("air-lower: duplicate mv-let/bind variable ", nm))
			} else {
				return xaAirLCheckMvVars(alTail(vars), xaSbPut(nm, true, seen))
			}
		}
	}
}

// Resolve an environment entry to its current SSA variable name, dereferencing `(mut key)` slots via state.
func xaAirLLookupVar(vh any, st any) any {
	if (pairp(vh) && alEq(alHead(vh), alSym("mut"))) {
		return xaSbGetVal(nth(1, vh), xaAirLStMutvals(st))
	} else {
		return vh
	}
}

// Bind a lexical variable in the environment, allocating a threaded `(mut key)` slot when the name is
// mutated by `__xa_setq`.
func xaAirLBindLex(nm any, ssaVar any, env any, st0 any) any {
	st := func() any { if (xaAirLStFbip(st0) == nil) { return st0 }; return xaAirLUniqBind(st0, nm, ssaVar) }()
	sq := xaAirLStSetqnames(st)
	if ((sq == nil) || (xaSbHasP(nm, sq) == nil)) {
		return alCons(xaSbPut(nm, ssaVar, env), st)
	} else {
		mid := xaAirLStMutid(st)
		mkey := alCat(nm, alCat("@", numberToString(mid)))
		nenv := xaSbPut(nm, []any{alSym("mut"), mkey}, env)
		st1 := xaAirLStSetMut(
			st,
			xaAppendFast(xaAirLStMutkeys(st), []any{mkey}),
			xaSbPut(mkey, ssaVar, xaAirLStMutvals(st)),
			alWrap((mid + 1)),
		)
		return alCons(nenv, st1)
	}
}

// Commit all evaluated parallel `let` bindings into the lexical environment and mutable-variable state.
func xaAirLBindParallelEnvSt(pairs any, env any, st any) any {
	if (pairs == nil) {
		return alCons(env, st)
	} else {
		p := alHead(pairs)
		br := xaAirLBindLex(alHead(p), alTail(p), env, st)
		return xaAirLBindParallelEnvSt(alTail(pairs), alHead(br), alTail(br))
	}
}

// Bind `mv-let`/`bind` target variables to produced SSA values, threading mutable slots for `setq`-assigned names.
func xaAirLBindMvEnvSt(vars any, vnames any, env any, st any) any {
	if (vars == nil) {
		return alCons(env, st)
	} else {
		nm := xaAirLVarSymStr(alHead(vars))
		if (nm == nil) {
			return xaAirLBindMvEnvSt(alTail(vars), alTail(vnames), env, st)
		} else {
			br := xaAirLBindLex(nm, alHead(vnames), env, st)
			return xaAirLBindMvEnvSt(alTail(vars), alTail(vnames), alHead(br), alTail(br))
		}
	}
}

// Bind a list of `(name . ssa-var)` pairs directly into an immutable lexical environment.
func xaAirLBindParallelEnv(pairs any, env any) any {
	if (pairs == nil) {
		return env
	} else {
		p := alHead(pairs)
		return xaAirLBindParallelEnv(alTail(pairs), xaSbPut(alHead(p), alTail(p), env))
	}
}

// Bind target variable symbols to SSA value names directly into an immutable lexical environment.
func xaAirLBindMvEnv(vars any, vnames any, env any) any {
	if (vars == nil) {
		return env
	} else {
		nm := xaAirLVarSymStr(alHead(vars))
		if (nm == nil) {
			return xaAirLBindMvEnv(alTail(vars), alTail(vnames), env)
		} else {
			return xaAirLBindMvEnv(alTail(vars), alTail(vnames), xaSbPut(nm, alHead(vnames), env))
		}
	}
}

// Collect `(var <ssa>)` branch arguments for an ordered list of active mutable-variable keys.
func xaAirLMutBlkArgsKeys(mkeys any, mvals any, acc any) any {
	if (mkeys == nil) {
		return reverse(acc)
	} else {
		mv := xaSbGetVal(alHead(mkeys), mvals)
		return xaAirLMutBlkArgsKeys(
			alTail(mkeys),
			mvals,
			alCons([]any{alSym("var"), func() any { if (mv == nil) { return "" }; return mv }()}, acc),
		)
	}
}

// Collect implicit branch arguments for all currently active mutable variables in state.
func xaAirLMutBlkArgs(st any) any {
	mkeys := xaAirLStMutkeys(st)
	if (mkeys == nil) {
		return nil
	} else {
		return xaAirLMutBlkArgsKeys(mkeys, xaAirLStMutvals(st), nil)
	}
}

// Rebind active mutable-variable keys to the fresh SSA block parameters of a newly opened block.
func xaAirLPutMutParams(mkeys any, mpnames any, mvals any) any {
	if ((mkeys == nil) || (mpnames == nil)) {
		return mvals
	} else {
		return xaAirLPutMutParams(
			alTail(mkeys),
			alTail(mpnames),
			xaSbPut(alHead(mkeys), alHead(mpnames), mvals),
		)
	}
}

// Open a basic block and append fresh SSA block parameters for all active mutable variables.
func xaAirLOpenBlkMut(bname any, bparams any, battrs any, st any) any {
	mkeys := xaAirLStMutkeys(st)
	if (mkeys == nil) {
		return xaAirLOpenBlk(bname, bparams, battrs, st)
	} else {
		vr := xaAirLFreshValsLoop("mv_", xaListLen(mkeys), st, nil)
		mpnames := alHead(vr)
		st1 := alTail(vr)
		mparams := xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(mpnames, nil), nil)
		nmvals := xaAirLPutMutParams(mkeys, mpnames, xaAirLStMutvals(st1))
		st2 := xaAirLStSetMut(st1, mkeys, nmvals, xaAirLStMutid(st1))
		return xaAirLOpenBlk(bname, xaAppendFast(bparams, mparams), battrs, st2)
	}
}

// Build an unconditional `jump` terminator forwarding explicit arguments plus all active
// mutable-variable SSA values.
func xaAirLJumpTerm(target any, argVars any, st any) any {
	vargs := xaAirLMapVars(argVars, nil)
	margs := xaAirLMutBlkArgs(st)
	return xaAirMkTerm(
		"jump",
		[]any{
			[]any{
				alSym("blk-ref"),
				target,
				func() any { if (margs == nil) { return vargs }; return xaAppendFast(vargs, margs) }(),
			},
		},
		nil,
		nil,
	)
}

// Build a conditional `br` terminator forwarding all active mutable-variable SSA values along both branches.
func xaAirLBrTerm(cvar any, tBlk any, fBlk any, st any) any {
	margs := xaAirLMutBlkArgs(st)
	return xaAirMkTerm(
		"br",
		[]any{
			[]any{alSym("var"), cvar},
			[]any{alSym("blk-ref"), tBlk, margs},
			[]any{alSym("blk-ref"), fBlk, margs},
		},
		nil,
		nil,
	)
}

// Emit an `h.refine` flow-sensitive type narrowing instruction at a branch target and rebind the refined variable
// (the fixnum kind is the bare `fix` fact; every other predicate kind is a `(kind K)` fact).
func xaAirLApplyRefine(bname any, refInfo any, env any, st any) any {
	if ((!(refInfo == nil)) && alEqual(bname, nth(0, refInfo))) {
		sym := nth(1, refInfo)
		origV := nth(2, refInfo)
		kind := nth(3, refInfo)
		rr := xaAirLEmit1(
			alCat(sym, "_r"),
			"val",
			"h.refine",
			[]any{
				[]any{alSym("var"), origV},
				[]any{
					alSym("imm-fact"),
					func() any { if alEqual(kind, "fix") { return "fix" }; return []any{"kind", kind} }(),
				},
			},
			st,
		)
		return alCons(xaSbPut(sym, alHead(rr), env), alTail(rr))
	} else {
		return alCons(env, st)
	}
}

// Emit `h.check` runtime guards for each non-nil parameter guard slot on a self-tail-call edge so
// recursive iterations enforce declared scalar parameter types identically to function entry. A descriptor
// with no single AIR kind (the `int` union) re-enforces through the same member chain function entry uses.
func xaAirLApplyPguardsLoop(vnames any, pguards any, st any, acc any) any {
	if ((vnames == nil) || (pguards == nil)) {
		return alCons(xaRevPrepend(acc, vnames), st)
	} else if (alHead(pguards) == nil) {
		return xaAirLApplyPguardsLoop(alTail(vnames), alTail(pguards), st, alCons(alHead(vnames), acc))
	} else if stringp(xaAirLGkExpand(alHead(pguards))) {
		r := xaAirLEmit1(
			"pg",
			"val",
			"h.check",
			[]any{
				[]any{alSym("imm-kind"), xaAirLGkExpand(alHead(pguards))},
				[]any{alSym("var"), alHead(vnames)},
			},
			st,
		)
		return xaAirLApplyPguardsLoop(alTail(vnames), alTail(pguards), alTail(r), alCons(alHead(r), acc))
	} else {
		r := xaAirLEmitOneRetguardNonopt(alHead(vnames), xaAirLGkExpand(alHead(pguards)), st)
		return xaAirLApplyPguardsLoop(alTail(vnames), alTail(pguards), alTail(r), alCons(alHead(r), acc))
	}
}

// Build a plain conditional `br` terminator without mutable-variable block arguments for local guard checks.
func xaAirLEmitBrPlain(cvar any, tBlk any, fBlk any) any {
	return xaAirMkTerm(
		"br",
		[]any{
			[]any{alSym("var"), cvar},
			[]any{alSym("blk-ref"), tBlk, nil},
			[]any{alSym("blk-ref"), fBlk, nil},
		},
		nil,
		nil,
	)
}

// Branch to `bok` iff `v` is a plain tag-5 boxed vector (subtag 104 only, rejecting raw structs 120/152), else `btr`.
// The vec-family test goes through `h.is`, whose own header read is lowered in H->L (so no AIR-H kind window
// applies), and the subtag read is taken through an `h.refine (kind vec)` justified by that test, keeping the
// `-5` offset in bounds for `xa-air-verify-mod` even when `v` still carries a disjoint fact such as `(kind pair)`.
func xaAirLEmitPlainVecGuardBr(v any, bok any, btr any, st any) any {
	kr := xaAirLEmit1(
		"pvk",
		"b1",
		"h.is",
		[]any{[]any{alSym("imm-kind"), "vec"}, []any{alSym("var"), v}},
		st,
	)
	bh := xaAirLFreshBlk("pvh_", alTail(kr))
	st1 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(kr), alHead(bh), btr), alTail(bh))
	st2 := xaAirLOpenBlk(alHead(bh), nil, nil, st1)
	vvr := xaAirLEmit1(
		"pvv",
		"val",
		"h.refine",
		[]any{[]any{alSym("var"), v}, []any{alSym("imm-fact"), []any{"kind", "vec"}}},
		st2,
	)
	hdr := xaAirLEmit1(
		"pvhd",
		"i64",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "i64"},
			[]any{alSym("var"), alHead(vvr)},
			[]any{alSym("imm-i"), -5},
		},
		alTail(vvr),
	)
	subr := xaAirLEmit1(
		"pvsb",
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(hdr)}, []any{alSym("imm-i"), 248}},
		alTail(hdr),
	)
	i104 := xaAirLEmit1(
		"pv104",
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 104}},
		alTail(subr),
	)
	return xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(i104), bok, btr), alTail(i104))
}

// Mint a guard's success block, reusing the caller's block when a union member supplies one.
func xaAirLGuardOkBlk(pfx any, bok0 any, st any) any {
	if (bok0 == nil) {
		return xaAirLFreshBlk(pfx, st)
	} else {
		return alCons(bok0, st)
	}
}

// Mint a guard's failure block: the caller's next-member block for a union member, else a private trap block.
func xaAirLGuardFailBlk(pfx any, bfail any, st any) any {
	if (bfail == nil) {
		return xaAirLFreshBlk(pfx, st)
	} else {
		return alCons(bfail, st)
	}
}

// Close a guard emitted in trapping mode by raising `Type error` on the cold failure block and opening the
// success block; a union member (non-nil `bfail`) leaves both blocks to the chain that owns them.
func xaAirLFinishGuardBlks(bok any, btr any, bfail any, st any) any {
	if (bfail == nil) {
		__th_1 := st
		__th_2 := xaAirLOpenBlk(btr, nil, []any{"cold"}, __th_1)
		__th_3 := xaAirLCloseBlk(xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), "type"}}, nil, nil), __th_2)
		return xaAirLOpenBlk(bok, nil, nil, __th_3)
	} else {
		return st
	}
}

// Emit a runtime return guard validating a `(tuple ...)` plain boxed vector (subtag 104) of exact length `n`.
// `bok0`/`bfail` are nil for a standalone guard (own success block, trap on failure) and name the chain's
// blocks when this is one member of a `(or ...)` union guard.
func xaAirLEmitTupRetguard(v any, n any, bok0 any, bfail any, st any) any {
	bl := xaAirLFreshBlk("tgl_", st)
	okr := xaAirLGuardOkBlk("tgok_", bok0, alTail(bl))
	trr := xaAirLGuardFailBlk("tgtr_", bfail, alTail(okr))
	bok := alHead(okr)
	btr := alHead(trr)
	if (n == nil) {
		__th_1 := xaAirLEmitPlainVecGuardBr(v, bok, btr, alTail(trr))
		__th_2 := xaAirLFinishGuardBlks(bok, btr, bfail, __th_1)
		return alCons(v, __th_2)
	} else {
		st1 := xaAirLEmitPlainVecGuardBr(v, alHead(bl), btr, alTail(trr))
		st2 := xaAirLOpenBlk(alHead(bl), nil, nil, st1)
		vvr := xaAirLEmit1(
			"tgv",
			"val",
			"h.refine",
			[]any{[]any{alSym("var"), v}, []any{alSym("imm-fact"), []any{"kind", "vec"}}},
			st2,
		)
		lnr := xaAirLEmit1(
			"tgln",
			"i64",
			"l.load",
			[]any{
				[]any{alSym("imm-type"), "i64"},
				[]any{alSym("var"), alHead(vvr)},
				[]any{alSym("imm-i"), 3},
			},
			alTail(vvr),
		)
		lck := xaAirLEmit1(
			"tglk",
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(lnr)}, []any{alSym("imm-i"), n}},
			alTail(lnr),
		)
		__th_1 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(lck), bok, btr), alTail(lck))
		__th_2 := xaAirLFinishGuardBlks(bok, btr, bfail, __th_1)
		return alCons(alHead(vvr), __th_2)
	}
}

// Emit a runtime return guard validating a Wave-T9B length-indexed typed vector (`f64-vec` .. `u8-vec`) of
// exact length `n`: the AIR kind test, then the element count the header stores at +3. The count load runs on
// the refined value, so its offset stays inside that kind's layout window for `xa-air-verify-mod`.
// `bok0`/`bfail` are nil for a standalone guard and name the chain's blocks inside a `(or ...)` union guard.
func xaAirLEmitTvecRetguard(v any, kind any, n any, bok0 any, bfail any, st any) any {
	bl := xaAirLFreshBlk("tvl_", st)
	okr := xaAirLGuardOkBlk("tvok_", bok0, alTail(bl))
	trr := xaAirLGuardFailBlk("tvtr_", bfail, alTail(okr))
	bok := alHead(okr)
	btr := alHead(trr)
	kr := xaAirLEmit1(
		"tvk",
		"b1",
		"h.is",
		[]any{[]any{alSym("imm-kind"), kind}, []any{alSym("var"), v}},
		alTail(trr),
	)
	st1 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(kr), alHead(bl), btr), alTail(kr))
	st2 := xaAirLOpenBlk(alHead(bl), nil, nil, st1)
	vvr := xaAirLEmit1(
		"tvv",
		"val",
		"h.refine",
		[]any{[]any{alSym("var"), v}, []any{alSym("imm-fact"), []any{"kind", kind}}},
		st2,
	)
	lnr := xaAirLEmit1(
		"tvln",
		"i64",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "i64"},
			[]any{alSym("var"), alHead(vvr)},
			[]any{alSym("imm-i"), 3},
		},
		alTail(vvr),
	)
	lck := xaAirLEmit1(
		"tvlk",
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(lnr)}, []any{alSym("imm-i"), n}},
		alTail(lnr),
	)
	__th_1 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(lck), bok, btr), alTail(lck))
	__th_2 := xaAirLFinishGuardBlks(bok, btr, bfail, __th_1)
	return alCons(alHead(vvr), __th_2)
}

// Emit a runtime guard validating an ADT value: a plain boxed vector whose slot-0 fixnum tag lies in
// `[base, base + nvars)`. Returns the `vec`-refined value so field reads inside the guarded region stay in bounds.
func xaAirLEmitAdtRetguard(v any, base any, nvars any, bok0 any, bfail any, st any) any {
	bl := xaAirLFreshBlk("agl_", st)
	bt := xaAirLFreshBlk("agt_", alTail(bl))
	blo := xaAirLFreshBlk("aglo_", alTail(bt))
	bhi := xaAirLFreshBlk("aghi_", alTail(blo))
	okr := xaAirLGuardOkBlk("agok_", bok0, alTail(bhi))
	trr := xaAirLGuardFailBlk("agtr_", bfail, alTail(okr))
	bok := alHead(okr)
	btr := alHead(trr)
	st1 := xaAirLEmitPlainVecGuardBr(v, alHead(bl), btr, alTail(trr))
	st2 := xaAirLOpenBlk(alHead(bl), nil, nil, st1)
	vvr := xaAirLEmit1(
		"agv",
		"val",
		"h.refine",
		[]any{[]any{alSym("var"), v}, []any{alSym("imm-fact"), []any{"kind", "vec"}}},
		st2,
	)
	lnr := xaAirLEmit1(
		"agln",
		"i64",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "i64"},
			[]any{alSym("var"), alHead(vvr)},
			[]any{alSym("imm-i"), 3},
		},
		alTail(vvr),
	)
	lck := xaAirLEmit1(
		"aglk",
		"b1",
		"l.ge",
		[]any{[]any{alSym("var"), alHead(lnr)}, []any{alSym("imm-i"), 1}},
		alTail(lnr),
	)
	st3 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(lck), alHead(bt), btr), alTail(lck))
	st4 := xaAirLOpenBlk(alHead(bt), nil, nil, st3)
	t0r := xaAirLEmit1(
		"agtg",
		"val",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "val"},
			[]any{alSym("var"), alHead(vvr)},
			[]any{alSym("imm-i"), 11},
		},
		st4,
	)
	fkr := xaAirLEmit1(
		"agfk",
		"b1",
		"h.is",
		[]any{[]any{alSym("imm-kind"), "fix"}, []any{alSym("var"), alHead(t0r)}},
		alTail(t0r),
	)
	st5 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(fkr), alHead(blo), btr), alTail(fkr))
	st6 := xaAirLOpenBlk(alHead(blo), nil, nil, st5)
	tfr := xaAirLEmit1(
		"agtf",
		"val",
		"h.refine",
		[]any{[]any{alSym("var"), alHead(t0r)}, []any{alSym("imm-fact"), "fix"}},
		st6,
	)
	cbr := xaAirLEmitInt(base, alTail(tfr))
	g1r := xaAirLEmit1(
		"agg1",
		"b1",
		"h.fx.ge",
		[]any{[]any{alSym("var"), alHead(tfr)}, []any{alSym("var"), alHead(cbr)}},
		alTail(cbr),
	)
	st7 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(g1r), alHead(bhi), btr), alTail(g1r))
	st8 := xaAirLOpenBlk(alHead(bhi), nil, nil, st7)
	cer := xaAirLEmitInt(alWrap((base + nvars)), st8)
	g2r := xaAirLEmit1(
		"agg2",
		"b1",
		"h.fx.lt",
		[]any{[]any{alSym("var"), alHead(tfr)}, []any{alSym("var"), alHead(cer)}},
		alTail(cer),
	)
	__th_1 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(g2r), bok, btr), alTail(g2r))
	__th_2 := xaAirLFinishGuardBlks(bok, btr, bfail, __th_1)
	return alCons(alHead(vvr), __th_2)
}

// Emit a runtime guard validating a boxed (`struct`) or raw (`raw-f64-struct` / `raw-i64-struct`) struct value:
// its kind, its exact field count, and its slot-0 tag symbol. The field reads go through an `h.refine` justified
// by the kind test just branched on, so the header and slot offsets stay in bounds for `xa-air-verify-mod` even
// when `v` still carries a disjoint fact such as `(kind pair)` (a union member sees exactly that).
func xaAirLEmitStructRetguard(v any, gk any, bok0 any, bfail any, st any) any {
	isBoxed := alEq(alHead(gk), alSym("struct"))
	kstr := func() any {
		if alEq(alHead(gk), alSym("raw-f64-struct")) {
			return "raw-f64-struct"
		} else if alEq(alHead(gk), alSym("raw-i64-struct")) {
			return "raw-i64-struct"
		} else {
			return "vec"
		}
	}()
	nf := nth(1, gk)
	tsymStr := nth(2, gk)
	bl := xaAirLFreshBlk("sgl_", st)
	bt := xaAirLFreshBlk("sgt_", alTail(bl))
	okr := xaAirLGuardOkBlk("sgok_", bok0, alTail(bt))
	trr := xaAirLGuardFailBlk("sgtr_", bfail, alTail(okr))
	bok := alHead(okr)
	btr := alHead(trr)
	st1 := func() any {
		if alTruthy(isBoxed) {
			return xaAirLEmitPlainVecGuardBr(v, alHead(bl), btr, alTail(trr))
		} else {
			kr := xaAirLEmit1(
				"sgk",
				"b1",
				"h.is",
				[]any{[]any{alSym("imm-kind"), kstr}, []any{alSym("var"), v}},
				alTail(trr),
			)
			return xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(kr), alHead(bl), btr), alTail(kr))
		}
	}()
	st2 := xaAirLOpenBlk(alHead(bl), nil, nil, st1)
	vvr := xaAirLEmit1(
		"sgv",
		"val",
		"h.refine",
		[]any{[]any{alSym("var"), v}, []any{alSym("imm-fact"), []any{"kind", kstr}}},
		st2,
	)
	sv := alHead(vvr)
	rawP := (!(alEq(alHead(gk), alSym("struct"))))
	lck := func() any {
		if alTruthy(rawP) {
			hdr := xaAirLEmit1(
				"sghd",
				"i64",
				"l.load",
				[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), sv}, []any{alSym("imm-i"), -5}},
				alTail(vvr),
			)
			szr := xaAirLEmit1(
				"sgsz",
				"i64",
				"l.shr",
				[]any{[]any{alSym("var"), alHead(hdr)}, []any{alSym("imm-i"), 8}},
				alTail(hdr),
			)
			return xaAirLEmit1(
				"sglk",
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(szr)}, []any{alSym("imm-i"), alWrap((8 * alWrap((nf + 2))))}},
				alTail(szr),
			)
		} else {
			lnr := xaAirLEmit1(
				"sgln",
				"i64",
				"l.load",
				[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), sv}, []any{alSym("imm-i"), 3}},
				alTail(vvr),
			)
			return xaAirLEmit1(
				"sglk",
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(lnr)}, []any{alSym("imm-i"), alWrap((nf + 1))}},
				alTail(lnr),
			)
		}
	}()
	st3 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(lck), alHead(bt), btr), alTail(lck))
	st4 := xaAirLOpenBlk(alHead(bt), nil, nil, st3)
	t0r := xaAirLEmit1(
		"sgt0",
		"val",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "val"},
			[]any{alSym("var"), sv},
			[]any{alSym("imm-i"), func() any { if alTruthy(rawP) { return 3 }; return 11 }()},
		},
		st4,
	)
	tgr := xaAirLQuoteEval(alSym(tsymStr), alTail(t0r))
	tck := xaAirLEmit1(
		"sgtk",
		"b1",
		"h.eq",
		[]any{[]any{alSym("var"), alHead(t0r)}, []any{alSym("var"), alHead(tgr)}},
		alTail(tgr),
	)
	__th_1 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(tck), bok, btr), alTail(tck))
	__th_2 := xaAirLFinishGuardBlks(bok, btr, bfail, __th_1)
	return alCons(sv, __th_2)
}

// Emit one non-optional return-type guard (scalar `h.check`, boxed/raw struct, ADT, `pvec`, `tup`, or `(or ...)`
// union) on `v`; a nested `(opt ...)` descriptor goes back through the nullable wrapper.
func xaAirLEmitOneRetguardNonopt(v any, gk0 any, st any) any {
	gk := xaAirLGkExpand(gk0)
	if stringp(gk) {
		return xaAirLEmit1(
			"rg",
			"val",
			"h.check",
			[]any{[]any{alSym("imm-kind"), gk}, []any{alSym("var"), v}},
			st,
		)
	} else if alTruthy(xaAirLGkOrP(gk)) {
		return xaAirLEmitOrRetguard(v, alTail(gk), st)
	} else if (pairp(gk) && alEq(alHead(gk), alSym("opt"))) {
		return xaAirLEmitOneRetguard(v, gk, st)
	} else if (pairp(gk) && alEq(alHead(gk), alSym("adt"))) {
		return xaAirLEmitAdtRetguard(v, nth(1, gk), nth(2, gk), nil, nil, st)
	} else if (pairp(gk) &&
		(alEq(alHead(gk), alSym("struct")) ||
			alEq(alHead(gk), alSym("raw-f64-struct")) ||
			alEq(alHead(gk), alSym("raw-i64-struct")))) {
		return xaAirLEmitStructRetguard(v, gk, nil, nil, st)
	} else if (pairp(gk) && alEq(alHead(gk), alSym("pvec"))) {
		return xaAirLEmitPvecRetguard(v, nil, nil, st)
	} else if (pairp(gk) && alEq(alHead(gk), alSym("tup"))) {
		return xaAirLEmitTupRetguard(v, nth(1, gk), nil, nil, st)
	} else if alTruthy(xaAirLGkTvecP(gk)) {
		return xaAirLEmitTvecRetguard(v, nth(1, gk), nth(2, gk), nil, nil, st)
	} else {
		return alCons(v, st)
	}
}

// True for a union guard descriptor `(cons 'or members)`: the value must satisfy at least one member.
func xaAirLGkOrP(gk any) any {
	return (pairp(gk) && alEq(alHead(gk), alSym("or")))
}

// True for the `int` guard descriptor (spelled `int` or `integer` in source): the Alien integer type, whose
// values are the 61-bit tagged fixnums and the heap BigInts alike, never an `f64`. It is kept as a descriptor
// string rather than an AIR kind because no single header kind covers both representations, so the closed-world
// analysis can still reason about it while `xa-air-l-gk-expand` turns it into a test at every emission site.
func xaAirLGkIntP(gk any) any {
	return (stringp(gk) && (alEqual(gk, "int") || alEqual(gk, "integer")))
}

// Expand a scalar guard descriptor into one an emitter can lower directly: `int` becomes the `(or fix bigint)`
// union matching `integerp` (a BigInt argument must never trap), `num` the `number` kind matching `numberp`
// (fixnum, BigInt or `f64`), and every other descriptor passes through untouched. Both expansions use only
// kinds `h.is` already lowers, so x86-64 and AArch64, `-O1` and `-O2` enforce the identical test.
func xaAirLGkExpand(gk any) any {
	if alTruthy(xaAirLGkIntP(gk)) {
		return []any{alSym("or"), "fix", "bigint"}
	} else if (stringp(gk) && alEqual(gk, "num")) {
		return "number"
	} else {
		return gk
	}
}

// True for the kinds the `int` guard accepts: a tagged fixnum or a heap BigInt (never `f64`).
func xaAirLIntKindP(k any) any {
	return (alEqual(k, "fix") || alEqual(k, "bigint"))
}

// True for the head symbol of a composite guard descriptor, so a descriptor carried as the cdr of a dotted
// `(cons 'opt inner)` is recognized as the whole inner descriptor and never read as a one-element list.
func xaAirLGkHeadP(h any) any {
	return (alEq(h, alSym("or")) ||
		alEq(h, alSym("opt")) ||
		alEq(h, alSym("pvec")) ||
		alEq(h, alSym("tup")) ||
		alEq(h, alSym("adt")) ||
		alEq(h, alSym("tvec")) ||
		alEq(h, alSym("struct")) ||
		alEq(h, alSym("raw-f64-struct")) ||
		alEq(h, alSym("raw-i64-struct")))
}

// Inner descriptor of a nullable guard descriptor, accepting the canonical `(list 'opt inner)` spelling and the
// dotted `(cons 'opt inner)` one a normalized `(? T)` type carries.
func xaAirLGkOptInner(gk any) any {
	d := alTail(gk)
	if (!pairp(d)) {
		return d
	} else if alTruthy(xaAirLGkHeadP(alHead(d))) {
		return d
	} else if (alTail(d) == nil) {
		return alHead(d)
	} else {
		return d
	}
}

// True for an AIR kind name `h.is` can test (exactly the names `xa-air-h2l-kind-spec` lowers); an unknown name
// would lower to a constant-false test, so a guard naming one is elided instead of rejecting every value.
func xaAirLKindTestableP(k any) any {
	return (stringp(k) && (!(xaAirH2lKindSpec(k) == nil)))
}

// Emit an unconditional jump to `blk`, used when a guard descriptor carries no runtime check.
func xaAirLEmitGuardJump(v any, blk any, st any) any {
	return alCons(v, xaAirLCloseBlk(xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), blk, nil}}, nil, nil), st))
}

// Emit a scalar kind test on `v` branching to `bok` or `bfail` (the non-trapping `h.is` form of `h.check`).
func xaAirLEmitKindTestBr(v any, k any, bok any, bfail any, st any) any {
	if (xaAirLKindTestableP(k) == nil) {
		return xaAirLEmitGuardJump(v, bok, st)
	} else {
		kr := xaAirLEmit1("mgk", "b1", "h.is", []any{[]any{alSym("imm-kind"), k}, []any{alSym("var"), v}}, st)
		return alCons(v, xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(kr), bok, bfail), alTail(kr)))
	}
}

// Emit a nullable guard test: `nil` short-circuits to `bok`, any other value must satisfy `inner`.
func xaAirLEmitOptTestBr(v any, inner any, bok any, bfail any, st any) any {
	knil := xaAirLEmit1("ogn", "b1", "h.null?", []any{[]any{alSym("var"), v}}, st)
	bchk := xaAirLFreshBlk("ogc_", alTail(knil))
	st1 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(knil), bok, alHead(bchk)), alTail(bchk))
	return xaAirLEmitGuardTestBr(v, inner, bok, bfail, xaAirLOpenBlk(alHead(bchk), nil, nil, st1))
}

// Emit one guard descriptor as a test on `v` branching to `bok` (passes) or `bfail` (fails), never trapping:
// the building block union members chain through. An unrecognized descriptor jumps to `bok` (no check).
func xaAirLEmitGuardTestBr(v any, gk0 any, bok any, bfail any, st any) any {
	gk := xaAirLGkExpand(gk0)
	if alEqual(gk, 1) {
		return xaAirLEmitKindTestBr(v, "fix", bok, bfail, st)
	} else if stringp(gk) {
		return xaAirLEmitKindTestBr(v, gk, bok, bfail, st)
	} else if (!pairp(gk)) {
		return xaAirLEmitGuardJump(v, bok, st)
	} else if alEq(alHead(gk), alSym("or")) {
		return xaAirLEmitOrMembersBr(v, alTail(gk), bok, bfail, st)
	} else if alEq(alHead(gk), alSym("opt")) {
		return xaAirLEmitOptTestBr(v, xaAirLGkOptInner(gk), bok, bfail, st)
	} else if alEq(alHead(gk), alSym("adt")) {
		return xaAirLEmitAdtRetguard(v, nth(1, gk), nth(2, gk), bok, bfail, st)
	} else if (alEq(alHead(gk), alSym("struct")) ||
		alEq(alHead(gk), alSym("raw-f64-struct")) ||
		alEq(alHead(gk), alSym("raw-i64-struct"))) {
		return xaAirLEmitStructRetguard(v, gk, bok, bfail, st)
	} else if alEq(alHead(gk), alSym("pvec")) {
		return xaAirLEmitPvecRetguard(v, bok, bfail, st)
	} else if alEq(alHead(gk), alSym("tup")) {
		return xaAirLEmitTupRetguard(v, nth(1, gk), bok, bfail, st)
	} else if alEq(alHead(gk), alSym("tvec")) {
		return xaAirLEmitTvecRetguard(v, nth(1, gk), nth(2, gk), bok, bfail, st)
	} else {
		return xaAirLEmitGuardJump(v, bok, st)
	}
}

// Emit a short-circuiting chain of union member tests: the first member that accepts `v` jumps to `bok`, and
// the last member's failure falls through to `bfail`. An empty member list carries no check.
func xaAirLEmitOrMembersBr(v any, ms any, bok any, bfail any, st any) any {
	if (ms == nil) {
		return xaAirLEmitGuardJump(v, bok, st)
	} else if (alTail(ms) == nil) {
		return xaAirLEmitGuardTestBr(v, alHead(ms), bok, bfail, st)
	} else {
		bn := xaAirLFreshBlk("orn_", st)
		r := xaAirLEmitGuardTestBr(v, alHead(ms), bok, alHead(bn), alTail(bn))
		return xaAirLEmitOrMembersBr(v, alTail(ms), bok, bfail, xaAirLOpenBlk(alHead(bn), nil, nil, alTail(r)))
	}
}

// Emit a union return guard: `v` must satisfy at least one member descriptor, else it raises `Type error`.
// The result keeps the unrefined value because each member proves a different kind on its own edge.
func xaAirLEmitOrRetguard(v any, ms any, st any) any {
	bok := xaAirLFreshBlk("orok_", st)
	btr := xaAirLFreshBlk("ortr_", alTail(bok))
	r := xaAirLEmitOrMembersBr(v, ms, alHead(bok), alHead(btr), alTail(btr))
	__th_1 := alTail(r)
	__th_2 := xaAirLOpenBlk(alHead(btr), nil, []any{"cold"}, __th_1)
	__th_3 := xaAirLCloseBlk(xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), "type"}}, nil, nil), __th_2)
	__th_4 := xaAirLOpenBlk(alHead(bok), nil, nil, __th_3)
	return alCons(v, __th_4)
}

// Emit one return-type guard on `v`, handling optional `(? T)` (`(opt inner-gk)`) by short-circuiting `nil`.
func xaAirLEmitOneRetguard(v any, gk any, st any) any {
	if (pairp(gk) && alEq(alHead(gk), alSym("opt"))) {
		knil := xaAirLEmit1("ogn", "b1", "h.null?", []any{[]any{alSym("var"), v}}, st)
		bchk := xaAirLFreshBlk("ogc_", alTail(knil))
		bok := xaAirLFreshBlk("ogok_", alTail(bchk))
		st1 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(knil), alHead(bok), alHead(bchk)), alTail(bok))
		st2 := xaAirLOpenBlk(alHead(bchk), nil, nil, st1)
		ir := xaAirLEmitOneRetguardNonopt(v, xaAirLGkOptInner(gk), st2)
		__th_1 := xaAirLCloseBlk(
			xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), alHead(bok), nil}}, nil, nil),
			alTail(ir),
		)
		__th_2 := xaAirLOpenBlk(alHead(bok), nil, nil, __th_1)
		return alCons(v, __th_2)
	} else {
		return xaAirLEmitOneRetguardNonopt(v, gk, st)
	}
}

// Emit a full AIR-H return guard validating all `xa-pvec-ok-p` invariants (N-10) on value `v`:
// 5-slot plain vec tagged `'__pvec`, fixnum `cnt >= 0`, fixnum `shift` in `{5,10,...,60}`,
// 32-slot `tail` vec, and `nil` or 32-slot `root` vec. `bok0`/`bfail` name the chain's blocks when this is
// one member of a `(or ...)` union guard, and are nil for a standalone trapping guard.
func xaAirLEmitPvecRetguard(v any, bok0 any, bfail any, st any) any {
	bl := xaAirLFreshBlk("pvl_", st)
	bt := xaAirLFreshBlk("pvt_", alTail(bl))
	bc := xaAirLFreshBlk("pvc_", alTail(bt))
	bcg := xaAirLFreshBlk("pvcg_", alTail(bc))
	bs := xaAirLFreshBlk("pvs_", alTail(bcg))
	bsg := xaAirLFreshBlk("pvsg_", alTail(bs))
	bsl := xaAirLFreshBlk("pvsl_", alTail(bsg))
	bsm := xaAirLFreshBlk("pvsm_", alTail(bsl))
	btl := xaAirLFreshBlk("pvtl_", alTail(bsm))
	btll := xaAirLFreshBlk("pvtll_", alTail(btl))
	br := xaAirLFreshBlk("pvr_", alTail(btll))
	brv := xaAirLFreshBlk("pvrv_", alTail(br))
	brvl := xaAirLFreshBlk("pvrvl_", alTail(brv))
	okr := xaAirLGuardOkBlk("pvok_", bok0, alTail(brvl))
	trr := xaAirLGuardFailBlk("pvtr_", bfail, alTail(okr))
	bok := alHead(okr)
	btr := alHead(trr)
	st1 := xaAirLEmitPlainVecGuardBr(v, alHead(bl), btr, alTail(trr))
	st2 := xaAirLOpenBlk(alHead(bl), nil, nil, st1)
	lnr := xaAirLEmit1("pvln", "val", "h.vec.len", []any{[]any{alSym("var"), v}}, st2)
	c5 := xaAirLEmitInt(5, alTail(lnr))
	lck := xaAirLEmit1(
		"pvlk",
		"b1",
		"h.fx.eq",
		[]any{[]any{alSym("var"), alHead(lnr)}, []any{alSym("var"), alHead(c5)}},
		alTail(c5),
	)
	st3 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(lck), alHead(bt), btr), alTail(lck))
	st4 := xaAirLOpenBlk(alHead(bt), nil, nil, st3)
	c0 := xaAirLEmitInt(0, st4)
	t0r := xaAirLEmit1(
		"pvt0",
		"val",
		"h.vec.ref",
		[]any{[]any{alSym("var"), v}, []any{alSym("var"), alHead(c0)}},
		alTail(c0),
	)
	tgr := xaAirLQuoteEval(alSym("__pvec"), alTail(t0r))
	tck := xaAirLEmit1(
		"pvtk",
		"b1",
		"h.eq",
		[]any{[]any{alSym("var"), alHead(t0r)}, []any{alSym("var"), alHead(tgr)}},
		alTail(tgr),
	)
	st5 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(tck), alHead(bc), btr), alTail(tck))
	st6 := xaAirLOpenBlk(alHead(bc), nil, nil, st5)
	c1 := xaAirLEmitInt(1, st6)
	cntr := xaAirLEmit1(
		"pvcnt",
		"val",
		"h.vec.ref",
		[]any{[]any{alSym("var"), v}, []any{alSym("var"), alHead(c1)}},
		alTail(c1),
	)
	cfix := xaAirLEmit1(
		"pvcf",
		"b1",
		"h.is",
		[]any{[]any{alSym("imm-kind"), "fix"}, []any{alSym("var"), alHead(cntr)}},
		alTail(cntr),
	)
	st7 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(cfix), alHead(bcg), btr), alTail(cfix))
	st8 := xaAirLOpenBlk(alHead(bcg), nil, nil, st7)
	z0 := xaAirLEmitInt(0, st8)
	cge := xaAirLEmit1(
		"pvcg",
		"b1",
		"h.fx.ge",
		[]any{[]any{alSym("var"), alHead(cntr)}, []any{alSym("var"), alHead(z0)}},
		alTail(z0),
	)
	st9 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(cge), alHead(bs), btr), alTail(cge))
	st10 := xaAirLOpenBlk(alHead(bs), nil, nil, st9)
	c2 := xaAirLEmitInt(2, st10)
	shfr := xaAirLEmit1(
		"pvshf",
		"val",
		"h.vec.ref",
		[]any{[]any{alSym("var"), v}, []any{alSym("var"), alHead(c2)}},
		alTail(c2),
	)
	sfix := xaAirLEmit1(
		"pvsf",
		"b1",
		"h.is",
		[]any{[]any{alSym("imm-kind"), "fix"}, []any{alSym("var"), alHead(shfr)}},
		alTail(shfr),
	)
	st11 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(sfix), alHead(bsg), btr), alTail(sfix))
	st12 := xaAirLOpenBlk(alHead(bsg), nil, nil, st11)
	k5 := xaAirLEmitInt(5, st12)
	sge5 := xaAirLEmit1(
		"pvsg5",
		"b1",
		"h.fx.ge",
		[]any{[]any{alSym("var"), alHead(shfr)}, []any{alSym("var"), alHead(k5)}},
		alTail(k5),
	)
	st13 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(sge5), alHead(bsl), btr), alTail(sge5))
	st14 := xaAirLOpenBlk(alHead(bsl), nil, nil, st13)
	k60 := xaAirLEmitInt(60, st14)
	sle60 := xaAirLEmit1(
		"pvsl60",
		"b1",
		"h.fx.le",
		[]any{[]any{alSym("var"), alHead(shfr)}, []any{alSym("var"), alHead(k60)}},
		alTail(k60),
	)
	st15 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(sle60), alHead(bsm), btr), alTail(sle60))
	st16 := xaAirLOpenBlk(alHead(bsm), nil, nil, st15)
	k60b := xaAirLEmitInt(60, st16)
	seq60 := xaAirLEmit1(
		"pvse60",
		"b1",
		"h.fx.eq",
		[]any{[]any{alSym("var"), alHead(shfr)}, []any{alSym("var"), alHead(k60b)}},
		alTail(k60b),
	)
	bmask := xaAirLFreshBlk("pvmk_", alTail(seq60))
	st17 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(seq60), alHead(btl), alHead(bmask)), alTail(bmask))
	st18 := xaAirLOpenBlk(alHead(bmask), nil, nil, st17)
	km := xaAirLEmitInt(37191016277640224, st18)
	k1 := xaAirLEmitInt(1, alTail(km))
	shr1 := xaAirLEmit1(
		"pvshr",
		"val",
		"h.fx.shr",
		[]any{[]any{alSym("var"), alHead(km)}, []any{alSym("var"), alHead(shfr)}},
		alTail(k1),
	)
	and1 := xaAirLEmit1(
		"pvand",
		"val",
		"h.fx.and",
		[]any{[]any{alSym("var"), alHead(shr1)}, []any{alSym("var"), alHead(k1)}},
		alTail(shr1),
	)
	meq1 := xaAirLEmit1(
		"pvmeq",
		"b1",
		"h.fx.eq",
		[]any{[]any{alSym("var"), alHead(and1)}, []any{alSym("var"), alHead(k1)}},
		alTail(and1),
	)
	st19 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(meq1), alHead(btl), btr), alTail(meq1))
	st20 := xaAirLOpenBlk(alHead(btl), nil, nil, st19)
	c4 := xaAirLEmitInt(4, st20)
	tlr := xaAirLEmit1(
		"pvtl",
		"val",
		"h.vec.ref",
		[]any{[]any{alSym("var"), v}, []any{alSym("var"), alHead(c4)}},
		alTail(c4),
	)
	tlvec := xaAirLEmit1(
		"pvtlv",
		"b1",
		"h.is",
		[]any{[]any{alSym("imm-kind"), "vec"}, []any{alSym("var"), alHead(tlr)}},
		alTail(tlr),
	)
	st21 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(tlvec), alHead(btll), btr), alTail(tlvec))
	st22 := xaAirLOpenBlk(alHead(btll), nil, nil, st21)
	tlln := xaAirLEmit1("pvtll", "val", "h.vec.len", []any{[]any{alSym("var"), alHead(tlr)}}, st22)
	k32a := xaAirLEmitInt(32, alTail(tlln))
	tllck := xaAirLEmit1(
		"pvtlk",
		"b1",
		"h.fx.eq",
		[]any{[]any{alSym("var"), alHead(tlln)}, []any{alSym("var"), alHead(k32a)}},
		alTail(k32a),
	)
	st23 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(tllck), alHead(br), btr), alTail(tllck))
	st24 := xaAirLOpenBlk(alHead(br), nil, nil, st23)
	c3 := xaAirLEmitInt(3, st24)
	rtr := xaAirLEmit1(
		"pvrt",
		"val",
		"h.vec.ref",
		[]any{[]any{alSym("var"), v}, []any{alSym("var"), alHead(c3)}},
		alTail(c3),
	)
	rtnil := xaAirLEmit1("pvrn", "b1", "h.null?", []any{[]any{alSym("var"), alHead(rtr)}}, alTail(rtr))
	st25 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(rtnil), bok, alHead(brv)), alTail(rtnil))
	st26 := xaAirLOpenBlk(alHead(brv), nil, nil, st25)
	rtvec := xaAirLEmit1(
		"pvrv",
		"b1",
		"h.is",
		[]any{[]any{alSym("imm-kind"), "vec"}, []any{alSym("var"), alHead(rtr)}},
		st26,
	)
	st27 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(rtvec), alHead(brvl), btr), alTail(rtvec))
	st28 := xaAirLOpenBlk(alHead(brvl), nil, nil, st27)
	rtln := xaAirLEmit1("pvrl", "val", "h.vec.len", []any{[]any{alSym("var"), alHead(rtr)}}, st28)
	k32b := xaAirLEmitInt(32, alTail(rtln))
	rtlck := xaAirLEmit1(
		"pvrlk",
		"b1",
		"h.fx.eq",
		[]any{[]any{alSym("var"), alHead(rtln)}, []any{alSym("var"), alHead(k32b)}},
		alTail(k32b),
	)
	__th_1 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(rtlck), bok, btr), alTail(rtlck))
	__th_2 := xaAirLFinishGuardBlks(bok, btr, bfail, __th_1)
	return alCons(v, __th_2)
}

// Emit return type guards for each non-nil guard slot before a function returns.
func xaAirLApplyRetguardsLoop(rvars any, rguards any, st any, acc any) any {
	if ((rvars == nil) || (rguards == nil)) {
		return alCons(xaRevPrepend(acc, rvars), st)
	} else if (alHead(rguards) == nil) {
		return xaAirLApplyRetguardsLoop(alTail(rvars), alTail(rguards), st, alCons(alHead(rvars), acc))
	} else {
		r := xaAirLEmitOneRetguard(alHead(rvars), alHead(rguards), st)
		return xaAirLApplyRetguardsLoop(alTail(rvars), alTail(rguards), alTail(r), alCons(alHead(r), acc))
	}
}

// Classify the current function's tail-call return guard for `rt_tail_guard`: nil (var-results, direct tailcall),
// `"any"` (MV truncation only), `"<kind>"` (primitive type guard + truncation, which `(pid M)` normalizes into),
// or `'unsupported` (struct/ADT/`pvec`/tuple/union/MV, all composite checks that need a full post-call guard).
func xaAirLTailRetguardKind(st any) any {
	rcnt := xaAirLStRetcnt(st)
	rguards := xaAirLStRetguards(st)
	if ((rcnt < 0) && (rguards == nil)) {
		return nil
	} else if (rcnt == 1) {
		if (rguards == nil) {
			return "any"
		} else if (alTail(rguards) == nil) {
			g0 := alHead(rguards)
			if (g0 == nil) {
				return "any"
			} else if alEqual(g0, "strbuf") {
				return alSym("unsupported")
			} else if alTruthy(xaAirLGkIntP(g0)) {
				return alSym("unsupported")
			} else if stringp(g0) {
				return g0
			} else {
				return alSym("unsupported")
			}
		} else {
			return alSym("unsupported")
		}
	} else {
		return alSym("unsupported")
	}
}

// Extract the static or dynamic (`"call"` / join / handler) result-count metadata carried by a lowered
// value result.
func xaAirLResultCount(vres any) any {
	count := nth(3, vres)
	if (!(count == nil)) {
		return count
	} else if alEq(alHead(vres), alSym("ok")) {
		return 1
	} else {
		return xaListLen(nth(1, vres))
	}
}

// Emit `h.catch.exit` on normal or local-return exit from `catch-return`, attaching result-count
// metadata for multi-value handlers.
func xaAirLEmitCatchExit(handler any, vres any, st any) any {
	if (handler == nil) {
		return xaAirLEmit0("h.catch.exit", nil, st)
	} else {
		count := xaAirLResultCount(vres)
		args := func() any { if alEqual(count, "call") { return []any{[]any{alSym("var"), alHead(nth(1, vres))}} }; return nil }()
		attrs := []any{[]any{"catch-result-count", count}}
		return xaAirLEmitInst(xaAirMkInst(nil, "h.catch.exit", args, nil, nil, attrs), st)
	}
}

// Coerce a lowered expression result to the caller's expected value arity, or emit return guards and
// close the block with `ret` in tail position.
func xaAirLFinishVal(vres any, inTail any, wantMv any, st any) any {
	if (alEq(alHead(vres), alSym("err")) || alEq(alHead(vres), alSym("term"))) {
		return alCons(vres, st)
	} else if (inTail == nil) {
		tag := alHead(vres)
		if (alEq(tag, alSym("ok")) && (wantMv > 1)) {
			pr := xaAirLPadValsLoop([]any{nth(1, vres)}, wantMv, st, nil)
			return alCons([]any{alSym("mv"), alHead(pr), nil, 1}, alTail(pr))
		} else if (alEq(tag, alSym("mv")) && (wantMv == 1)) {
			vs := nth(1, vres)
			if pairp(vs) {
				return alCons([]any{alSym("ok"), alHead(vs)}, st)
			} else {
				nr := xaAirLEmitNil(st)
				return alCons([]any{alSym("ok"), alHead(nr)}, alTail(nr))
			}
		} else {
			return alCons(vres, st)
		}
	} else {
		rcnt := xaAirLStRetcnt(st)
		vs := func() any { if alEq(alHead(vres), alSym("ok")) { return []any{nth(1, vres)} }; return nth(1, vres) }()
		pr := func() any {
			if (rcnt < 0) {
				return alCons(vs, st)
			} else if (xaListLen(vs) < rcnt) {
				return xaAirLPadValsLoop(vs, rcnt, st, nil)
			} else {
				return alCons(xaAirLTakeN(vs, rcnt, nil), st)
			}
		}()
		rguards := xaAirLStRetguards(st)
		gr0 := func() any { if (rguards == nil) { return pr }; return xaAirLApplyRetguardsLoop(alHead(pr), rguards, alTail(pr), nil) }()
		gr := func() any {
			if ((rcnt == 1) && pairp(alHead(gr0)) && alEqual(xaAirLRccCurRty(alTail(gr0)), "f64")) {
				u := xaAirLEmit1(
					"ur",
					"f64",
					"h.f64.unbox",
					[]any{[]any{alSym("var"), alHead(alHead(gr0))}},
					alTail(gr0),
				)
				return alCons([]any{alHead(u)}, alTail(u))
			} else {
				return gr0
			}
		}()
		rvars := alHead(gr)
		st1 := alTail(gr)
		attrs := func() any { if (rcnt < 0) { return func() any { if (nth(3, vres) == nil) { return nth(2, vres) }; return []any{[]any{"catch-result-count", nth(3, vres)}} }() }; return nil }()
		term := xaAirMkTerm("ret", xaAirLMapVars(rvars, nil), nil, attrs)
		return alCons([]any{alSym("term")}, xaAirLCloseBlk(term, st1))
	}
}

// True when every non-nil caller return guard slot is implied by the callee's own (identical) declared guard,
// i.e. a tail call may skip the caller's guard because the callee checks its result itself.
func xaAirLRetGuardsCoveredP(caller any, callee any) any {
	if (caller == nil) {
		return true
	} else if (callee == nil) {
		return nil
	} else if ((alHead(caller) == nil) || alEqual(alHead(caller), alHead(callee))) {
		return xaAirLRetGuardsCoveredP(alTail(caller), alTail(callee))
	} else {
		return nil
	}
}

// Finalize a lowered expression value for the current tail/multi-value context and invoke the
// continuation machine.
func xaAirLReturn(vres any, inTail any, wantMv any, kstk any, st any) any {
	fr := xaAirLFinishVal(vres, inTail, wantMv, st)
	return xaAirLCont(alHead(fr), kstk, alTail(fr))
}

// Emit a `jump` to a control-flow join block, attaching `catch-result-count` when joining multi-value results.
func xaAirLJumpResult(jblk any, vals any, vres any, wantMv any, st any) any {
	jump := xaAirLJumpTerm(jblk, vals, st)
	if (wantMv <= 1) {
		return jump
	} else {
		return xaAirMkTerm(
			"jump",
			xaAirTermArgs(jump),
			nil,
			[]any{[]any{"catch-result-count", xaAirLResultCount(vres)}},
		)
	}
}

// Open a control-flow join block with fresh result parameters (plus mutable threads) and continue with
// its merged value(s).
func xaAirLOpenJoinReturn(jblk any, wantMv any, inTail any, rem any, st any) any {
	vr := xaAirLFreshValsLoop("mr_", wantMv, st, nil)
	pnames := alHead(vr)
	jparams := xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(pnames, nil), nil)
	st1 := xaAirLOpenBlkMut(jblk, jparams, nil, alTail(vr))
	return xaAirLReturn(
		func() any { if (wantMv == 1) { return []any{alSym("ok"), alHead(pnames)} }; return []any{alSym("mv"), pnames, nil, []any{"join", jblk}} }(),
		inTail,
		wantMv,
		rem,
		st1,
	)
}

// Normalize an `(ok v)` or `(mv vs ...)` result to an exact list of `want-n` SSA variables, padding with
// `nil` or truncating.
func xaAirLResToVars(vres any, wantN any, st any) any {
	vs := func() any { if alEq(alHead(vres), alSym("ok")) { return []any{nth(1, vres)} }; return nth(1, vres) }()
	n := xaListLen(vs)
	if (n == wantN) {
		return alCons(vs, st)
	} else if (n < wantN) {
		return xaAirLPadValsLoop(vs, wantN, st, nil)
	} else {
		return alCons(xaAirLTakeN(vs, wantN, nil), st)
	}
}

// Check whether indirect closure calls may be marked `pure`: the per-function declared caps lack `!dyn`
// (bit 256) AND either the module-wide pure-clo flag is set or the capability checker already verified
// this module (pureclop = `'caps-verified`), so per-function declared caps are authoritative.
func xaAirLPureCloOkP(st any) any {
	return ((!(xaAirLStPureclop(st) == nil)) && ((xaAirLStFncaps(st) & 256) == 0))
}

// Return `((pure t))` when closure calls are statically known pure, otherwise `nil`.
func xaAirLCloCallAttrs(st any) any {
	if alTruthy(xaAirLPureCloOkP(st)) {
		return []any{[]any{"pure", true}}
	} else {
		return nil
	}
}

// Recognize a `case` catch-all clause key (`t` or `else`).
func xaAirLIsCaseDefaultP(hd any) any {
	return (alEq(hd, true) || (symbolp(hd) && alEqual(symbolToString(hd), "else")))
}

// Recognize an unshadowed `cond` default clause test (`t`, `else`, or `otherwise`).
func xaAirLIsCondDefaultP(tst any, env any, fnSigs any) any {
	return alOr(
		alAnd(alEq(tst, true), func() any { return xaAirLKwFreeP("t", env, fnSigs) }),
		func() any {
			return alOr(
				alAnd(
					symbolp(tst),
					func() any {
						return alAnd(
							alEqual(symbolToString(tst), "else"),
							func() any {
								return xaAirLKwFreeP("else", env, fnSigs)
							},
						)
					},
				),
				func() any {
					return alAnd(
						symbolp(tst),
						func() any {
							return alAnd(
								alEqual(symbolToString(tst), "otherwise"),
								func() any {
									return xaAirLKwFreeP("otherwise", env, fnSigs)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Emit `n` nested `h.arena.exit` instructions along a local `return-val` exit, promoting surviving
// result values out of each arena.
func xaAirLUnwindArenasLoop(n any, vars any, st any) any {
	if (n <= 0) {
		return alCons(vars, st)
	} else if (vars == nil) {
		nr := xaAirLEmitNil(st)
		er := xaAirLEmit1("ev", "val", "h.arena.exit", []any{[]any{alSym("var"), alHead(nr)}}, alTail(nr))
		return xaAirLUnwindArenasLoop(alWrap((n - 1)), nil, alTail(er))
	} else {
		er := xaAirLEmitMv("ev", xaListLen(vars), "h.arena.exit", xaAirLMapVars(vars, nil), nil, st)
		return xaAirLUnwindArenasLoop(alWrap((n - 1)), alHead(er), alTail(er))
	}
}

// Lower a sequential expression list (`progn`/body), discarding non-final results and forwarding tail/MV
// context to the last form.
func xaAirLEvalSeq(exprs any, env any, inTail any, wantMv any, kstk any, st any) any {
	if (exprs == nil) {
		nr := xaAirLEmitNil(st)
		return xaAirLReturn([]any{alSym("ok"), alHead(nr)}, inTail, wantMv, kstk, alTail(nr))
	} else if (alTail(exprs) == nil) {
		return xaAirLEval(alHead(exprs), env, inTail, wantMv, kstk, st)
	} else {
		return xaAirLEval(
			alHead(exprs),
			env,
			nil,
			1,
			alCons([]any{alSym("seq"), alTail(exprs), env, inTail, wantMv}, kstk),
			st,
		)
	}
}

// Check whether `args` of an `and` condition is the exact shadow-proof 61-bit fixnum guard pattern
// `((__xa_b_numberp x) (__xa_b_not (__xa_b_f64p x)) (__xa_b_>= x -2^60) (__xa_b_<= x 2^60-1))`, returning `x` or nil.
func xaAirLCondFixnumAndSym(args any) any {
	if (!(xaListLen(args) == 4)) {
		return nil
	} else {
		c0 := nth(0, args)
		if (!(pairp(c0) &&
			alTruthy(xaAirProperListP(c0)) &&
			(xaListLen(c0) == 2) &&
			alTruthy(xaAirLSymEq(alHead(c0), "__xa_b_numberp")) &&
			symbolp(nth(1, c0)) &&
			(!(nth(1, c0) == nil)) &&
			(!(alEq(nth(1, c0), true))))) {
			return nil
		} else {
			vs := nth(1, c0)
			cNf := nth(1, args)
			cLo := nth(2, args)
			cHi := nth(3, args)
			if (pairp(cNf) &&
				alTruthy(xaAirProperListP(cNf)) &&
				(xaListLen(cNf) == 2) &&
				alTruthy(xaAirLSymEq(alHead(cNf), "__xa_b_not")) &&
				alTruthy(func() any {
					nf1 := nth(1, cNf)
					return alAnd(
						pairp(nf1),
						func() any {
							return alAnd(
								xaAirProperListP(nf1),
								func() any {
									return alAnd(
										(xaListLen(nf1) == 2),
										func() any {
											return alAnd(xaAirLSymEq(alHead(nf1), "__xa_b_f64p"), func() any { return alEq(nth(1, nf1), vs) })
										},
									)
								},
							)
						},
					)
				}()) &&
				pairp(cLo) &&
				alTruthy(xaAirProperListP(cLo)) &&
				(xaListLen(cLo) == 3) &&
				alTruthy(xaAirLSymEq(alHead(cLo), "__xa_b_>=")) &&
				alEq(nth(1, cLo), vs) &&
				alEqual(nth(2, cLo), -1152921504606846976) &&
				pairp(cHi) &&
				alTruthy(xaAirProperListP(cHi)) &&
				(xaListLen(cHi) == 3) &&
				alTruthy(xaAirLSymEq(alHead(cHi), "__xa_b_<=")) &&
				alEq(nth(1, cHi), vs) &&
				alEqual(nth(2, cHi), 1152921504606846975)) {
				return vs
			} else {
				return nil
			}
		}
	}
}

// Return the immutable lexical variable name of symbol expression `e` when `allow` is true, else nil.
func xaAirLCondRefSym(allow any, e any, env any) any {
	if (alTruthy(allow) && symbolp(e) && (!(e == nil)) && (!(alEq(e, true)))) {
		sn := symbolToString(e)
		vh := xaSbGetVal(sn, env)
		if stringp(vh) {
			return sn
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Return the proven non-nil refinement kind of an elided `opt:<inner>` parameter named by symbol `e`, else nil.
func xaAirLKnownOptKind(e any, env any, st any) any {
	fb := xaAirLStFbip(st)
	if ((!pairp(fb)) ||
		(!pairp(alTail(fb))) ||
		(!pairp(alTail(alTail(fb)))) ||
		(!symbolp(e)) ||
		(e == nil) ||
		alEq(e, true)) {
		return nil
	} else {
		km := nth(2, fb)
		vh := xaSbGetVal(symbolToString(e), env)
		hit := func() any { if (stringp(vh) && (!(km == nil))) { return xaSbGetVal(vh, km) }; return nil }()
		if (pairp(hit) && alEq(alHead(hit), alSym("opt"))) {
			return alTail(hit)
		} else {
			return nil
		}
	}
}

// Lower a boolean condition directly into control-flow branches
// (`and`/`or`/`not`/`null`/comparisons/`h.is`/plain-vec/raw-struct) with type-refinement propagation.
func xaAirLEvalCond(test any, env any, trueBlk any, falseBlk any, allowT any, allowF any, kstk any, st any) any {
	if (!(pairp(test) && alTruthy(xaAirProperListP(test)) && symbolp(alHead(test)))) {
		okind := func() any { if alTruthy(allowT) { return xaAirLKnownOptKind(test, env, st) }; return nil }()
		rsym := func() any { if (okind == nil) { return nil }; return xaAirLCondRefSym(allowT, test, env) }()
		return xaAirLEval(
			test,
			env,
			nil,
			1,
			alCons([]any{alSym("cond-val"), trueBlk, falseBlk, env, rsym, okind}, kstk),
			st,
		)
	} else {
		hn0 := symbolToString(alHead(test))
		isAlias := xaBiAliasP(hn0)
		hn := func() any { if alTruthy(isAlias) { return xaBiName(hn0) }; return hn0 }()
		args := alTail(test)
		fnSigs := xaAirLStFnsigs(st)
		if ((!alTruthy(isAlias)) && alEqual(hn, "and")) {
			fxSym := xaAirLCondFixnumAndSym(args)
			if (!(fxSym == nil)) {
				refSym := xaAirLCondRefSym(allowT, fxSym, env)
				return xaAirLEval(
					fxSym,
					env,
					nil,
					1,
					alCons([]any{alSym("cond-is"), "fix", refSym, trueBlk, falseBlk, env}, kstk),
					st,
				)
			} else if (args == nil) {
				st1 := xaAirLCloseBlk(xaAirLJumpTerm(trueBlk, nil, st), st)
				return xaAirLCont([]any{alSym("cond-done"), nil, true, nil, env, env}, kstk, st1)
			} else if (alTail(args) == nil) {
				return xaAirLEvalCond(alHead(args), env, trueBlk, falseBlk, allowT, allowF, kstk, st)
			} else {
				br := xaAirLFreshBlk("and_", st)
				nxt := alHead(br)
				st1 := alTail(br)
				return xaAirLEvalCond(
					alHead(args),
					env,
					nxt,
					falseBlk,
					true,
					nil,
					alCons([]any{alSym("cond-and-next"), nxt, alTail(args), env, trueBlk, falseBlk, allowT, allowF}, kstk),
					st1,
				)
			}
		} else if ((!alTruthy(isAlias)) && alEqual(hn, "or")) {
			if (args == nil) {
				st1 := xaAirLCloseBlk(xaAirLJumpTerm(falseBlk, nil, st), st)
				return xaAirLCont([]any{alSym("cond-done"), nil, nil, true, env, env}, kstk, st1)
			} else if (alTail(args) == nil) {
				return xaAirLEvalCond(alHead(args), env, trueBlk, falseBlk, allowT, allowF, kstk, st)
			} else {
				br := xaAirLFreshBlk("or_", st)
				nxt := alHead(br)
				st1 := alTail(br)
				return xaAirLEvalCond(
					alHead(args),
					env,
					trueBlk,
					nxt,
					nil,
					true,
					alCons([]any{alSym("cond-or-next"), nxt, alTail(args), env, trueBlk, falseBlk, allowT, allowF}, kstk),
					st1,
				)
			}
		} else if ((!alTruthy(isAlias)) && alEqual(hn, "progn")) {
			return xaAirLEvalCondBody(args, env, trueBlk, falseBlk, allowT, allowF, nil, kstk, st)
		} else if ((!alTruthy(isAlias)) &&
			(alEqual(hn, "let") || alEqual(hn, "let*")) &&
			alTruthy(xaAirLCondLetOkP(alEqual(hn, "let*"), args, st))) {
			return xaAirLEvalCondLet(alEqual(hn, "let*"), args, env, trueBlk, falseBlk, allowT, allowF, kstk, st)
		} else if ((!alTruthy(isAlias)) && alEqual(hn, "__xa_plain_vec_p") && (xaListLen(args) == 1)) {
			a0 := alHead(args)
			refSym := xaAirLCondRefSym(allowT, a0, env)
			return xaAirLEval(
				a0,
				env,
				nil,
				1,
				alCons([]any{alSym("cond-plain-vec-p"), refSym, trueBlk, falseBlk, env}, kstk),
				st,
			)
		} else if ((!alTruthy(isAlias)) &&
			(alEqual(hn, "__xa_raw_f64_struct_p") || alEqual(hn, "__xa_raw_i64_struct_p")) &&
			(xaListLen(args) == 3) &&
			alTruthy(func() any {
				nf := nth(1, args)
				tagSym := xaAirLUnwrapTagSym(nth(2, args))
				return alAnd(
					numberp(nf),
					func() any {
						return alAnd(
							(!f64p(nf)),
							func() any {
								return alAnd(
									(nf >= 0),
									func() any {
										return alAnd(xaAirLFixnumFits((nf + 1)), func() any { return symbolp(tagSym) })
									},
								)
							},
						)
					},
				)
			}())) {
			sub := func() any { if alEqual(hn, "__xa_raw_f64_struct_p") { return 120 }; return 152 }()
			a0 := alHead(args)
			nf := nth(1, args)
			tagSym := xaAirLUnwrapTagSym(nth(2, args))
			refSym := xaAirLCondRefSym(allowT, a0, env)
			return xaAirLEval(
				a0,
				env,
				nil,
				1,
				alCons([]any{alSym("cond-raw-struct-p"), sub, nf, tagSym, refSym, trueBlk, falseBlk, env}, kstk),
				st,
			)
		} else if ((!alTruthy(isAlias)) && (!(alTruthy(xaAirLKwFreeP(hn, env, fnSigs))))) {
			return xaAirLEval(
				test,
				env,
				nil,
				1,
				alCons([]any{alSym("cond-val"), trueBlk, falseBlk, env, nil, nil}, kstk),
				st,
			)
		} else if (alEqual(hn, "not") && (xaListLen(args) == 1)) {
			return xaAirLEvalCond(
				alHead(args),
				env,
				falseBlk,
				trueBlk,
				allowF,
				allowT,
				alCons([]any{alSym("cond-swap")}, kstk),
				st,
			)
		} else if (alEqual(hn, "null") && (xaListLen(args) == 1)) {
			a0 := alHead(args)
			okind := func() any { if alTruthy(allowF) { return xaAirLKnownOptKind(a0, env, st) }; return nil }()
			rsym := func() any { if (okind == nil) { return nil }; return xaAirLCondRefSym(allowF, a0, env) }()
			return xaAirLEval(
				a0,
				env,
				nil,
				1,
				alCons([]any{alSym("cond-null"), trueBlk, falseBlk, env, rsym, okind}, kstk),
				st,
			)
		} else if ((!(xaAirLCmpOp(hn) == nil)) && (xaListLen(args) == 2)) {
			cop := xaAirLCmpOp(hn)
			return xaAirLEval(
				alHead(args),
				env,
				nil,
				1,
				alCons([]any{alSym("cond-cmp-l"), cop, nth(1, args), env, trueBlk, falseBlk}, kstk),
				st,
			)
		} else if ((!(xaAirLPredKind(hn) == nil)) && (xaListLen(args) == 1)) {
			pk := xaAirLPredKind(hn)
			a0 := alHead(args)
			refSym := func() any { if (!(alEqual(pk, "number"))) { return xaAirLCondRefSym(allowT, a0, env) }; return nil }()
			return xaAirLEval(
				a0,
				env,
				nil,
				1,
				alCons([]any{alSym("cond-is"), pk, refSym, trueBlk, falseBlk, env}, kstk),
				st,
			)
		} else {
			return xaAirLEval(
				test,
				env,
				nil,
				1,
				alCons([]any{alSym("cond-val"), trueBlk, falseBlk, env, nil, nil}, kstk),
				st,
			)
		}
	}
}

// Lower a `progn`/`let` body in test position: earlier forms as discarded values, the final form as the condition.
// `outer-env` is nil when the body binds nothing (its branch scopes then stand), else the scope of the `let` itself:
// the condition's scopes and refinement mention the `let` names, so the `cond-env-exit` frame reports `outer-env`.
func xaAirLEvalCondBody(body any, env any, trueBlk any, falseBlk any, allowT any, allowF any, outerEnv any, kstk any, st any) any {
	if (body == nil) {
		st1 := xaAirLCloseBlk(xaAirLJumpTerm(falseBlk, nil, st), st)
		oe := func() any { if (outerEnv == nil) { return env }; return outerEnv }()
		return xaAirLCont([]any{alSym("cond-done"), nil, nil, true, oe, oe}, kstk, st1)
	} else if (alTail(body) == nil) {
		return xaAirLEvalCond(
			alHead(body),
			env,
			trueBlk,
			falseBlk,
			allowT,
			allowF,
			func() any { if (outerEnv == nil) { return kstk }; return alCons([]any{alSym("cond-env-exit"), outerEnv}, kstk) }(),
			st,
		)
	} else {
		return xaAirLEval(
			alHead(body),
			env,
			nil,
			1,
			alCons([]any{alSym("cond-seq"), alTail(body), env, trueBlk, falseBlk, allowT, allowF, outerEnv}, kstk),
			st,
		)
	}
}

// True for a well-formed `let`/`let*` (proper binding list, every binding parseable, no duplicate `let` names) that
// binds no `__xa_setq`-assigned name (whose mutable slot would add block arguments to the condition's edges).
func xaAirLCondLetOkP(seqP any, args any, st any) any {
	return alAnd(
		pairp(args),
		func() any {
			return alAnd(
				xaAirProperListP(alHead(args)),
				func() any {
					return alAnd(
						xaAirLCondLetBindsOkP(alHead(args), xaAirLStSetqnames(st)),
						func() any {
							return alOr(
								seqP,
								func() any {
									return (!(alTruthy(xaAirErrP(xaAirLCheckLetBinds(alHead(args), map[any]any{})))))
								},
							)
						},
					)
				},
			)
		},
	)
}

// True when every binding parses and none of the bound names is in the setq name set `sq`.
func xaAirLCondLetBindsOkP(bs any, sq any) any {
	if (bs == nil) {
		return true
	} else {
		bn := xaAirLLetBindName(alHead(bs))
		return alAnd(
			(!(bn == nil)),
			func() any {
				return alAnd(
					((sq == nil) || (xaSbHasP(alHead(bn), sq) == nil)),
					func() any {
						return xaAirLCondLetBindsOkP(alTail(bs), sq)
					},
				)
			},
		)
	}
}

// Lower a well-formed `let`/`let*` in test position: bindings evaluate exactly as in value position, then the body
// runs in test position (`xa-air-l-eval-cond-body`) and the branch scopes revert to `env`.
func xaAirLEvalCondLet(seqP any, args any, env any, trueBlk any, falseBlk any, allowT any, allowF any, kstk any, st any) any {
	bs := alHead(args)
	body := alTail(args)
	if (bs == nil) {
		return xaAirLEvalCondBody(body, env, trueBlk, falseBlk, allowT, allowF, nil, kstk, st)
	} else {
		b0 := xaAirLLetBindName(alHead(bs))
		return xaAirLEval(
			nth(1, b0),
			env,
			nil,
			1,
			alCons(func() any {
				if alTruthy(seqP) {
					return []any{
						alSym("cond-letstar-rhs"),
						alHead(b0),
						alTail(bs),
						body,
						env,
						trueBlk,
						falseBlk,
						allowT,
						allowF,
						env,
					}
				} else {
					return []any{
						alSym("cond-let-rhs"),
						alHead(b0),
						alTail(bs),
						nil,
						body,
						env,
						trueBlk,
						falseBlk,
						allowT,
						allowF,
					}
				}
			}(), kstk),
			st,
		)
	}
}

// Emit a chain of `h.null?`/`h.eq`/`h.equal` branches testing a `case` subject against one clause's literal keys.
func xaAirLEvalCaseKeys(keys any, subj any, hitBlk any, nextBlk any, env any, kstk any, st any) any {
	if (keys == nil) {
		st1 := xaAirLCloseBlk(xaAirLJumpTerm(nextBlk, nil, st), st)
		return xaAirLCont([]any{alSym("case-keys-done")}, kstk, st1)
	} else {
		k := alHead(keys)
		rem := alTail(keys)
		kr := func() any {
			if (k == nil) {
				return xaAirLEmit1("c", "b1", "h.null?", []any{[]any{alSym("var"), subj}}, st)
			} else if alEq(k, true) {
				r0 := xaAirLEmitT(st)
				r1 := xaAirLEmit1(
					"c",
					"b1",
					"h.eq",
					[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(r0)}},
					alTail(r0),
				)
				return r1
			} else if (numberp(k) && alTruthy(xaAirLFixnumFits(k))) {
				r0 := xaAirLEmitInt(k, st)
				r1 := xaAirLEmit1(
					"c",
					"b1",
					"h.eq",
					[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(r0)}},
					alTail(r0),
				)
				return r1
			} else if symbolp(k) {
				r0 := xaAirLEmitSym(symbolToString(k), st)
				r1 := xaAirLEmit1(
					"c",
					"b1",
					"h.eq",
					[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(r0)}},
					alTail(r0),
				)
				return r1
			} else {
				r0 := xaAirLQuoteEval(k, st)
				r1 := xaAirLEmit1(
					"c",
					"b1",
					"h.equal",
					[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(r0)}},
					alTail(r0),
				)
				return r1
			}
		}()
		cvar := alHead(kr)
		st1 := alTail(kr)
		if (rem == nil) {
			st2 := xaAirLCloseBlk(xaAirLBrTerm(cvar, hitBlk, nextBlk, st1), st1)
			return xaAirLCont([]any{alSym("case-keys-done")}, kstk, st2)
		} else {
			br := xaAirLFreshBlk("ck_", st1)
			nk := alHead(br)
			__th_1 := br
			__th_2 := alTail(__th_1)
			__th_3 := xaAirLCloseBlk(xaAirLBrTerm(cvar, hitBlk, nk, alTail(br)), __th_2)
			__th_4 := xaAirLOpenBlkMut(nk, nil, nil, __th_3)
			return xaAirLEvalCaseKeys(rem, subj, hitBlk, nextBlk, env, kstk, __th_4)
		}
	}
}

// Advance lowering through `case` clauses one by one, dispatching key tests or default/fallback `nil` arms.
func xaAirLStepCaseClause(cls any, subj any, env any, inTail any, wantMv any, jblk any, jcnt any, kstk any, st any) any {
	if (cls == nil) {
		nr := xaAirLEmitNil(st)
		return xaAirLReturn(
			[]any{alSym("ok"), alHead(nr)},
			inTail,
			wantMv,
			alCons([]any{alSym("cond-def-end"), inTail, wantMv, jblk, jcnt}, kstk),
			alTail(nr),
		)
	} else {
		cl := alHead(cls)
		rem := alTail(cls)
		if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
			return xaAirLCont([]any{alSym("err"), "air-lower: malformed case clause"}, kstk, st)
		} else {
			hd := alHead(cl)
			body := alTail(cl)
			if alTruthy(xaAirLIsCaseDefaultP(hd)) {
				return xaAirLEvalSeq(
					body,
					env,
					inTail,
					wantMv,
					alCons([]any{alSym("cond-def-end"), inTail, wantMv, jblk, jcnt}, kstk),
					st,
				)
			} else if (pairp(hd) && (!alTruthy(xaAirProperListP(hd)))) {
				return xaAirLCont([]any{alSym("err"), "air-lower: malformed case key list"}, kstk, st)
			} else {
				keys := func() any {
					if (hd == nil) {
						return nil
					} else if pairp(hd) {
						return hd
					} else {
						return []any{hd}
					}
				}()
				if (keys == nil) {
					return xaAirLStepCaseClause(rem, subj, env, inTail, wantMv, jblk, jcnt, kstk, st)
				} else {
					brh := xaAirLFreshBlk("chit_", st)
					hitB := alHead(brh)
					brn := xaAirLFreshBlk("cnxt_", alTail(brh))
					nxtB := alHead(brn)
					st1 := alTail(brn)
					return xaAirLEvalCaseKeys(
						keys,
						subj,
						hitB,
						nxtB,
						env,
						alCons([]any{alSym("case-after-keys"), hitB, nxtB, body, rem, subj, env, inTail, wantMv, jblk, jcnt}, kstk),
						st1,
					)
				}
			}
		}
	}
}

// Advance lowering through `cond` clauses, handling default clauses, 1-element value-returning tests,
// and guarded test/body arms.
func xaAirLStepCondClause(cls any, env any, inTail any, wantMv any, jblk any, jcnt any, kstk any, st any) any {
	if (cls == nil) {
		nr := xaAirLEmitNil(st)
		return xaAirLReturn(
			[]any{alSym("ok"), alHead(nr)},
			inTail,
			wantMv,
			alCons([]any{alSym("cond-def-end"), inTail, wantMv, jblk, jcnt}, kstk),
			alTail(nr),
		)
	} else {
		cl := alHead(cls)
		rem := alTail(cls)
		if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
			return xaAirLCont([]any{alSym("err"), "air-lower: malformed cond clause"}, kstk, st)
		} else {
			tst := alHead(cl)
			body := alTail(cl)
			if alTruthy(xaAirLIsCondDefaultP(tst, env, xaAirLStFnsigs(st))) {
				if (body == nil) {
					tr := xaAirLEmitT(st)
					return xaAirLReturn(
						[]any{alSym("ok"), alHead(tr)},
						inTail,
						wantMv,
						alCons([]any{alSym("cond-def-end"), inTail, wantMv, jblk, jcnt}, kstk),
						alTail(tr),
					)
				} else {
					return xaAirLEvalSeq(
						body,
						env,
						inTail,
						wantMv,
						alCons([]any{alSym("cond-def-end"), inTail, wantMv, jblk, jcnt}, kstk),
						st,
					)
				}
			} else if ((!(body == nil)) && (numberp(tst) || stringp(tst))) {
				return xaAirLEvalSeq(
					body,
					env,
					inTail,
					wantMv,
					alCons([]any{alSym("cond-def-end"), inTail, wantMv, jblk, jcnt}, kstk),
					st,
				)
			} else if (body == nil) {
				return xaAirLEval(
					tst,
					env,
					nil,
					1,
					alCons([]any{alSym("cond-1test"), rem, env, inTail, wantMv, jblk, jcnt}, kstk),
					st,
				)
			} else {
				brt := xaAirLFreshBlk("cth_", st)
				thnB := alHead(brt)
				bre := xaAirLFreshBlk("cel_", alTail(brt))
				elsB := alHead(bre)
				st1 := alTail(bre)
				return xaAirLEvalCond(
					tst,
					env,
					thnB,
					elsB,
					true,
					true,
					alCons([]any{alSym("cond-after-test"), thnB, elsB, body, rem, env, inTail, wantMv, jblk, jcnt}, kstk),
					st1,
				)
			}
		}
	}
}

// Return t when `rt-name` is one of the 6 scalar FFI builtins lowered inline to AIR-L.
func xaAirLFfiInlineP(rtName any) any {
	return (alEqual(rtName, "rt_ffi_ptr_add") ||
		alEqual(rtName, "rt_ffi_read_i64") ||
		alEqual(rtName, "rt_ffi_write_i64") ||
		alEqual(rtName, "rt_ffi_read_u8") ||
		alEqual(rtName, "rt_ffi_write_u8") ||
		alEqual(rtName, "rt_ffi_write_f64"))
}

// Shared helper: convert the fixnum-sum result `(sum . st)` from `xa-air-l-emit-ffi-addr-guard` into a
// cap-ffi-tagged raw foreign pointer; returns `(ptr-var . st)` for the open fast block.
func xaAirLEmitFfiAddrPtr(gr any) any {
	addr := xaAirLEmit1(
		"ffa",
		"i64",
		"l.shr",
		[]any{[]any{alSym("var"), alHead(gr)}, []any{alSym("imm-i"), 3}},
		alTail(gr),
	)
	return xaAirLEmit1Attrs(
		"ffp",
		"ptr",
		"l.i64.to.ptr",
		[]any{[]any{alSym("var"), alHead(addr)}},
		[]any{[]any{"cap", "ffi"}},
		alTail(addr),
	)
}

// Guard inline scalar FFI base pointer and offset as fixnums with `wp > 0` and non-wrapping sum; branch to
// `b-cold` on any edge case and leave the fast block open returning `(sum . st)`.
func xaAirLEmitFfiAddrGuard(pv any, offv any, allowZeroSumP any, bCold any, st any) any {
	wpr := xaAirLEmit1("fpw", "i64", "l.val.bits", []any{[]any{alSym("var"), pv}}, st)
	wp := alHead(wpr)
	ptg := xaAirLEmit1(
		"fpt",
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), wp}, []any{alSym("imm-i"), 7}},
		alTail(wpr),
	)
	pfix := xaAirLEmit1(
		"fpf",
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(ptg)}, []any{alSym("imm-i"), 0}},
		alTail(ptg),
	)
	bp1 := xaAirLFreshBlk("ffp_", alTail(pfix))
	st1 := xaAirLCloseBlk(
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), alHead(pfix)},
				[]any{alSym("blk-ref"), alHead(bp1), nil},
				[]any{alSym("blk-ref"), bCold, nil},
			},
			nil,
			nil,
		),
		alTail(bp1),
	)
	st1o := xaAirLOpenBlk(alHead(bp1), nil, nil, st1)
	ppos := xaAirLEmit1("fpp", "b1", "l.gt", []any{[]any{alSym("var"), wp}, []any{alSym("imm-i"), 0}}, st1o)
	bp2 := xaAirLFreshBlk("ffo_", alTail(ppos))
	st2 := xaAirLCloseBlk(
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), alHead(ppos)},
				[]any{alSym("blk-ref"), alHead(bp2), nil},
				[]any{alSym("blk-ref"), bCold, nil},
			},
			nil,
			nil,
		),
		alTail(bp2),
	)
	st2o := xaAirLOpenBlk(alHead(bp2), nil, nil, st2)
	wor := xaAirLEmit1("fow", "i64", "l.val.bits", []any{[]any{alSym("var"), offv}}, st2o)
	wo := alHead(wor)
	otg := xaAirLEmit1(
		"fot",
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), wo}, []any{alSym("imm-i"), 7}},
		alTail(wor),
	)
	ofix := xaAirLEmit1(
		"fof",
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(otg)}, []any{alSym("imm-i"), 0}},
		alTail(otg),
	)
	bp3 := xaAirLFreshBlk("ffs_", alTail(ofix))
	st3 := xaAirLCloseBlk(
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), alHead(ofix)},
				[]any{alSym("blk-ref"), alHead(bp3), nil},
				[]any{alSym("blk-ref"), bCold, nil},
			},
			nil,
			nil,
		),
		alTail(bp3),
	)
	st3o := xaAirLOpenBlk(alHead(bp3), nil, nil, st3)
	sumr := xaAirLEmit1(
		"fsu",
		"i64",
		"l.add",
		[]any{[]any{alSym("var"), wp}, []any{alSym("var"), wo}},
		st3o,
	)
	sum := alHead(sumr)
	sok := xaAirLEmit1(
		"fsk",
		"b1",
		func() any { if alTruthy(allowZeroSumP) { return "l.ge" }; return "l.gt" }(),
		[]any{[]any{alSym("var"), sum}, []any{alSym("imm-i"), 0}},
		alTail(sumr),
	)
	bfast := xaAirLFreshBlk("fff_", alTail(sok))
	st4 := xaAirLCloseBlk(
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), alHead(sok)},
				[]any{alSym("blk-ref"), alHead(bfast), nil},
				[]any{alSym("blk-ref"), bCold, nil},
			},
			nil,
			nil,
		),
		alTail(bfast),
	)
	return alCons(sum, xaAirLOpenBlk(alHead(bfast), nil, nil, st4))
}

// Guard an inline FFI write value as a fixnum (and in `[0..255]` when `u8-p` is true), branching to
// `b-cold` on failure and returning `(wv . st)` in the open fast block.
func xaAirLEmitFfiValGuard(vv any, u8P any, bCold any, st any) any {
	wvr := xaAirLEmit1("fvw", "i64", "l.val.bits", []any{[]any{alSym("var"), vv}}, st)
	wv := alHead(wvr)
	vtg := xaAirLEmit1(
		"fvt",
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), 7}},
		alTail(wvr),
	)
	vfix := xaAirLEmit1(
		"fvf",
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(vtg)}, []any{alSym("imm-i"), 0}},
		alTail(vtg),
	)
	bv1 := xaAirLFreshBlk("ffv_", alTail(vfix))
	st1 := xaAirLCloseBlk(
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), alHead(vfix)},
				[]any{alSym("blk-ref"), alHead(bv1), nil},
				[]any{alSym("blk-ref"), bCold, nil},
			},
			nil,
			nil,
		),
		alTail(bv1),
	)
	st1o := xaAirLOpenBlk(alHead(bv1), nil, nil, st1)
	if (u8P == nil) {
		return alCons(wv, st1o)
	} else {
		vok := xaAirLEmit1(
			"fvu",
			"b1",
			"l.ule",
			[]any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), 2040}},
			st1o,
		)
		bv2 := xaAirLFreshBlk("ffb_", alTail(vok))
		st2 := xaAirLCloseBlk(
			xaAirMkTerm(
				"br",
				[]any{
					[]any{alSym("var"), alHead(vok)},
					[]any{alSym("blk-ref"), alHead(bv2), nil},
					[]any{alSym("blk-ref"), bCold, nil},
				},
				nil,
				nil,
			),
			alTail(bv2),
		)
		return alCons(wv, xaAirLOpenBlk(alHead(bv2), nil, nil, st2))
	}
}

// Emit the cold `call.rt` fallback block for an inline scalar FFI op and open `b-join` with its `val` result.
func xaAirLEmitFfiColdJoin(rtName any, vnames any, bCold any, bJoin any, st any) any {
	stc := xaAirLOpenBlk(bCold, nil, []any{"cold"}, st)
	cargs := alCons([]any{alSym("imm-sym"), rtName}, xaAirLMapVars(vnames, nil))
	cr := xaAirLEmit1Attrs("ffc", "val", "call.rt", cargs, []any{[]any{"cap", "ffi"}}, stc)
	st1 := xaAirLCloseBlk(
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), bJoin, []any{[]any{alSym("var"), alHead(cr)}}}},
			nil,
			nil,
		),
		alTail(cr),
	)
	resr := xaAirLFreshVal("ffr_", st1)
	return alCons(alHead(resr), xaAirLOpenBlk(bJoin, []any{[]any{alHead(resr), "val", nil}}, nil, alTail(resr)))
}

// Lower scalar FFI builtins (`ffi-ptr-add`, `ffi-read/write-i64`, `ffi-read/write-u8`) to inline AIR-L fast paths,
// using `call.rt rt_ffi_*` on edge cases and, for memory accesses, in a Tier-1 sandbox (its entry gate refuses).
func xaAirLEmitFfiScalar(rtName any, vnames any, st any) any {
	bc := xaAirLFreshBlk("ffcl_", st)
	bj := xaAirLFreshBlk("ffjn_", alTail(bc))
	bCold := alHead(bc)
	bJoin := alHead(bj)
	st0 := func() any { if alEqual(rtName, "rt_ffi_ptr_add") { return alTail(bj) }; return xaAirLEmitSb2Br(bCold, alTail(bj)) }()
	pv := nth(0, vnames)
	offv := nth(1, vnames)
	if alEqual(rtName, "rt_ffi_ptr_add") {
		gr := xaAirLEmitFfiAddrGuard(pv, offv, true, bCold, st0)
		fwr := xaAirLEmit1Attrs(
			"ffx",
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(gr)}},
			[]any{[]any{"tag0", true}},
			alTail(gr),
		)
		stf := xaAirLCloseBlk(
			xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), bJoin, []any{[]any{alSym("var"), alHead(fwr)}}}},
				nil,
				nil,
			),
			alTail(fwr),
		)
		return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf)
	} else if alEqual(rtName, "rt_ffi_read_i64") {
		gr := xaAirLEmitFfiAddrGuard(pv, offv, nil, bCold, st0)
		ptr := xaAirLEmitFfiAddrPtr(gr)
		raw := xaAirLEmit1(
			"ffv",
			"i64",
			"l.load",
			[]any{
				[]any{alSym("imm-type"), "i64"},
				[]any{alSym("var"), alHead(ptr)},
				[]any{alSym("imm-i"), 0},
			},
			alTail(ptr),
		)
		sh := xaAirLEmit1(
			"ffh",
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(raw)}, []any{alSym("imm-i"), 3}},
			alTail(raw),
		)
		chk := xaAirLEmit1(
			"ffk",
			"i64",
			"l.sar",
			[]any{[]any{alSym("var"), alHead(sh)}, []any{alSym("imm-i"), 3}},
			alTail(sh),
		)
		fits := xaAirLEmit1(
			"ffq",
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(chk)}, []any{alSym("var"), alHead(raw)}},
			alTail(chk),
		)
		bok := xaAirLFreshBlk("ffok_", alTail(fits))
		st1 := xaAirLCloseBlk(
			xaAirMkTerm(
				"br",
				[]any{
					[]any{alSym("var"), alHead(fits)},
					[]any{alSym("blk-ref"), alHead(bok), nil},
					[]any{alSym("blk-ref"), bCold, nil},
				},
				nil,
				nil,
			),
			alTail(bok),
		)
		fwr := xaAirLEmit1Attrs(
			"ffx",
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sh)}},
			[]any{[]any{"tag0", true}},
			xaAirLOpenBlk(alHead(bok), nil, nil, st1),
		)
		stf := xaAirLCloseBlk(
			xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), bJoin, []any{[]any{alSym("var"), alHead(fwr)}}}},
				nil,
				nil,
			),
			alTail(fwr),
		)
		return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf)
	} else if alEqual(rtName, "rt_ffi_write_i64") {
		gr := xaAirLEmitFfiAddrGuard(pv, offv, nil, bCold, st0)
		vr := xaAirLEmitFfiValGuard(nth(2, vnames), nil, bCold, alTail(gr))
		ptr := xaAirLEmitFfiAddrPtr(alCons(alHead(gr), alTail(vr)))
		iv := xaAirLEmit1(
			"ffi",
			"i64",
			"l.sar",
			[]any{[]any{alSym("var"), alHead(vr)}, []any{alSym("imm-i"), 3}},
			alTail(ptr),
		)
		sts := xaAirLEmit0(
			"l.store",
			[]any{
				[]any{alSym("imm-type"), "i64"},
				[]any{alSym("var"), alHead(ptr)},
				[]any{alSym("imm-i"), 0},
				[]any{alSym("var"), alHead(iv)},
			},
			alTail(iv),
		)
		nr := xaAirLEmitNil(sts)
		stf := xaAirLCloseBlk(
			xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), bJoin, []any{[]any{alSym("var"), alHead(nr)}}}},
				nil,
				nil,
			),
			alTail(nr),
		)
		return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf)
	} else if alEqual(rtName, "rt_ffi_read_u8") {
		gr := xaAirLEmitFfiAddrGuard(pv, offv, nil, bCold, st0)
		ptr := xaAirLEmitFfiAddrPtr(gr)
		br := xaAirLEmit1(
			"ffb",
			"i8",
			"l.load",
			[]any{
				[]any{alSym("imm-type"), "i8"},
				[]any{alSym("var"), alHead(ptr)},
				[]any{alSym("imm-i"), 0},
			},
			alTail(ptr),
		)
		zr := xaAirLEmit1(
			"ffz",
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(br)}},
			alTail(br),
		)
		sh := xaAirLEmit1(
			"ffh",
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(zr)}, []any{alSym("imm-i"), 3}},
			alTail(zr),
		)
		fwr := xaAirLEmit1Attrs(
			"ffx",
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sh)}},
			[]any{[]any{"tag0", true}},
			alTail(sh),
		)
		stf := xaAirLCloseBlk(
			xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), bJoin, []any{[]any{alSym("var"), alHead(fwr)}}}},
				nil,
				nil,
			),
			alTail(fwr),
		)
		return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf)
	} else if alEqual(rtName, "rt_ffi_write_f64") {
		gr := xaAirLEmitFfiAddrGuard(pv, offv, nil, bCold, st0)
		wvr := xaAirLEmit1("fvw", "i64", "l.val.bits", []any{[]any{alSym("var"), nth(2, vnames)}}, alTail(gr))
		vtg := xaAirLEmit1(
			"fvt",
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(wvr)}, []any{alSym("imm-i"), 7}},
			alTail(wvr),
		)
		vok1 := xaAirLEmit1(
			"fv1",
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(vtg)}, []any{alSym("imm-i"), 5}},
			alTail(vtg),
		)
		bv1 := xaAirLFreshBlk("ffvf_", alTail(vok1))
		st1o := xaAirLOpenBlk(
			alHead(bv1),
			nil,
			nil,
			xaAirLCloseBlk(
				xaAirMkTerm(
					"br",
					[]any{
						[]any{alSym("var"), alHead(vok1)},
						[]any{alSym("blk-ref"), alHead(bv1), nil},
						[]any{alSym("blk-ref"), bCold, nil},
					},
					nil,
					nil,
				),
				alTail(bv1),
			),
		)
		hoff := xaAirLEmit1(
			"fvo",
			"i64",
			"l.sub",
			[]any{[]any{alSym("var"), alHead(wvr)}, []any{alSym("imm-i"), 5}},
			st1o,
		)
		hp := xaAirLEmit1Attrs(
			"fvhp",
			"ptr",
			"l.i64.to.ptr",
			[]any{[]any{alSym("var"), alHead(hoff)}},
			[]any{[]any{"cap", "ffi"}},
			alTail(hoff),
		)
		hdr := xaAirLEmit1(
			"fvh",
			"i64",
			"l.load",
			[]any{
				[]any{alSym("imm-type"), "i64"},
				[]any{alSym("var"), alHead(hp)},
				[]any{alSym("imm-i"), 0},
			},
			alTail(hp),
		)
		sub := xaAirLEmit1(
			"fvs",
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(hdr)}, []any{alSym("imm-i"), 248}},
			alTail(hdr),
		)
		vok2 := xaAirLEmit1(
			"fv2",
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(sub)}, []any{alSym("imm-i"), 216}},
			alTail(sub),
		)
		bv2 := xaAirLFreshBlk("ffvf2_", alTail(vok2))
		st2o := xaAirLOpenBlk(
			alHead(bv2),
			nil,
			nil,
			xaAirLCloseBlk(
				xaAirMkTerm(
					"br",
					[]any{
						[]any{alSym("var"), alHead(vok2)},
						[]any{alSym("blk-ref"), alHead(bv2), nil},
						[]any{alSym("blk-ref"), bCold, nil},
					},
					nil,
					nil,
				),
				alTail(bv2),
			),
		)
		payld := xaAirLEmit1(
			"fvf",
			"f64",
			"l.load",
			[]any{
				[]any{alSym("imm-type"), "f64"},
				[]any{alSym("var"), alHead(hp)},
				[]any{alSym("imm-i"), 8},
			},
			st2o,
		)
		ptr := xaAirLEmitFfiAddrPtr(alCons(alHead(gr), alTail(payld)))
		sts := xaAirLEmit0(
			"l.store",
			[]any{
				[]any{alSym("imm-type"), "f64"},
				[]any{alSym("var"), alHead(ptr)},
				[]any{alSym("imm-i"), 0},
				[]any{alSym("var"), alHead(payld)},
			},
			alTail(ptr),
		)
		nr := xaAirLEmitNil(sts)
		stf := xaAirLCloseBlk(
			xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), bJoin, []any{[]any{alSym("var"), alHead(nr)}}}},
				nil,
				nil,
			),
			alTail(nr),
		)
		return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf)
	} else {
		gr := xaAirLEmitFfiAddrGuard(pv, offv, nil, bCold, st0)
		vr := xaAirLEmitFfiValGuard(nth(2, vnames), true, bCold, alTail(gr))
		ptr := xaAirLEmitFfiAddrPtr(alCons(alHead(gr), alTail(vr)))
		iv := xaAirLEmit1(
			"ffi",
			"i64",
			"l.shr",
			[]any{[]any{alSym("var"), alHead(vr)}, []any{alSym("imm-i"), 3}},
			alTail(ptr),
		)
		bv := xaAirLEmit1(
			"ffb",
			"i8",
			"l.trunc",
			[]any{[]any{alSym("imm-type"), "i8"}, []any{alSym("var"), alHead(iv)}},
			alTail(iv),
		)
		sts := xaAirLEmit0(
			"l.store",
			[]any{
				[]any{alSym("imm-type"), "i8"},
				[]any{alSym("var"), alHead(ptr)},
				[]any{alSym("imm-i"), 0},
				[]any{alSym("var"), alHead(bv)},
			},
			alTail(bv),
		)
		nr := xaAirLEmitNil(sts)
		stf := xaAirLCloseBlk(
			xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), bJoin, []any{[]any{alSym("var"), alHead(nr)}}}},
				nil,
				nil,
			),
			alTail(nr),
		)
		return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf)
	}
}

// Emit the AIR-H instruction or terminator for a planned primitive, raw-struct op, direct call, runtime
// call, or closure call after all arguments are evaluated.
func xaAirLFinishArgs(tag any, data any, vnames any, env any, kstk any, st any) any {
	if alEq(tag, alSym("values")) {
		inTail := nth(0, data)
		wantMv := nth(1, data)
		return xaAirLReturn([]any{alSym("mv"), vnames}, inTail, wantMv, kstk, st)
	} else if alEq(tag, alSym("prim-h")) {
		r := xaAirLEmit1("v", "val", nth(0, data), xaAirLMapVars(vnames, nil), st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(1, data), nth(2, data), kstk, alTail(r))
	} else if alEq(tag, alSym("prim-pair2")) {
		r1 := xaAirLEmit1("v", "val", nth(0, data), []any{[]any{alSym("var"), alHead(vnames)}}, st)
		r2 := xaAirLEmit1("v", "val", nth(1, data), []any{[]any{alSym("var"), alHead(r1)}}, alTail(r1))
		return xaAirLReturn([]any{alSym("ok"), alHead(r2)}, nth(2, data), nth(3, data), kstk, alTail(r2))
	} else if alEq(tag, alSym("prim-null")) {
		rc := xaAirLEmit1("c", "b1", "h.null?", []any{[]any{alSym("var"), alHead(vnames)}}, st)
		rb := xaAirLB1ToVal(alHead(rc), alTail(rc))
		return xaAirLReturn([]any{alSym("ok"), alHead(rb)}, nth(0, data), nth(1, data), kstk, alTail(rb))
	} else if alEq(tag, alSym("prim-is")) {
		rc := xaAirLEmit1(
			"c",
			"b1",
			"h.is",
			[]any{[]any{alSym("imm-kind"), nth(0, data)}, []any{alSym("var"), alHead(vnames)}},
			st,
		)
		rb := xaAirLB1ToVal(alHead(rc), alTail(rc))
		return xaAirLReturn([]any{alSym("ok"), alHead(rb)}, nth(1, data), nth(2, data), kstk, alTail(rb))
	} else if alEq(tag, alSym("val-cmp")) {
		rc := xaAirLEmit1("c", "b1", nth(0, data), xaAirLMapVars(vnames, nil), st)
		rb := xaAirLB1ToVal(alHead(rc), alTail(rc))
		return xaAirLReturn([]any{alSym("ok"), alHead(rb)}, nth(1, data), nth(2, data), kstk, alTail(rb))
	} else if alEq(tag, alSym("prim-add")) {
		if (vnames == nil) {
			r := xaAirLEmitInt(0, st)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		} else if (alTail(vnames) == nil) {
			rz := xaAirLEmitInt(0, st)
			r := xaAirLEmit1(
				"v",
				"val",
				"h.add",
				[]any{[]any{alSym("var"), alHead(vnames)}, []any{alSym("var"), alHead(rz)}},
				alTail(rz),
			)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		} else {
			r := xaAirLFoldArith("h.add", vnames, st)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		}
	} else if alEq(tag, alSym("prim-sub")) {
		if (alTail(vnames) == nil) {
			rz := xaAirLEmitInt(0, st)
			r := xaAirLEmit1(
				"v",
				"val",
				"h.sub",
				[]any{[]any{alSym("var"), alHead(rz)}, []any{alSym("var"), alHead(vnames)}},
				alTail(rz),
			)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		} else {
			r := xaAirLFoldArith("h.sub", vnames, st)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		}
	} else if alEq(tag, alSym("prim-mul")) {
		if (vnames == nil) {
			r := xaAirLEmitInt(1, st)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		} else if (alTail(vnames) == nil) {
			ro := xaAirLEmitInt(1, st)
			r := xaAirLEmit1(
				"v",
				"val",
				"h.mul",
				[]any{[]any{alSym("var"), alHead(vnames)}, []any{alSym("var"), alHead(ro)}},
				alTail(ro),
			)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		} else {
			r := xaAirLFoldArith("h.mul", vnames, st)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		}
	} else if alEq(tag, alSym("prim-div")) {
		r := xaAirLFoldBinopLoop("h.div", alHead(vnames), alTail(vnames), st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
	} else if alEq(tag, alSym("prim-fxsub")) {
		if (alTail(vnames) == nil) {
			rz := xaAirLEmitInt(0, st)
			r := xaAirLEmit1(
				"v",
				"val",
				"h.fx.sub",
				[]any{[]any{alSym("var"), alHead(rz)}, []any{alSym("var"), alHead(vnames)}},
				alTail(rz),
			)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		} else {
			r := xaAirLEmit1("v", "val", "h.fx.sub", xaAirLMapVars(vnames, nil), st)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		}
	} else if alEq(tag, alSym("prim-list")) {
		if (vnames == nil) {
			rn := xaAirLEmitNil(st)
			return xaAirLReturn([]any{alSym("ok"), alHead(rn)}, nth(0, data), nth(1, data), kstk, alTail(rn))
		} else {
			rn := xaAirLEmitNil(st)
			rl := xaAirLBuildListLoop(reverse(vnames), alHead(rn), alTail(rn))
			return xaAirLReturn([]any{alSym("ok"), alHead(rl)}, nth(0, data), nth(1, data), kstk, alTail(rl))
		}
	} else if alEq(tag, alSym("prim-cat")) {
		if (vnames == nil) {
			r := xaAirLEmitStrConst("", st)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		} else if (alTail(vnames) == nil) {
			re := xaAirLEmitStrConst("", st)
			rc := xaAirLEmit1(
				"s",
				"val",
				"h.str.cat",
				[]any{[]any{alSym("var"), alHead(vnames)}, []any{alSym("var"), alHead(re)}},
				alTail(re),
			)
			return xaAirLReturn([]any{alSym("ok"), alHead(rc)}, nth(0, data), nth(1, data), kstk, alTail(rc))
		} else {
			r := xaAirLEmit1("v", "val", "h.str.cat", xaAirLMapVars(vnames, nil), st)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
		}
	} else if alEq(tag, alSym("prim-map")) {
		rm := xaAirLEmit1("m", "val", "call.rt", []any{[]any{alSym("imm-sym"), "rt_b_make_map"}}, st)
		rp := xaAirLBuildMapLoop(vnames, alHead(rm), alTail(rm))
		return xaAirLReturn([]any{alSym("ok"), alHead(rp)}, nth(0, data), nth(1, data), kstk, alTail(rp))
	} else if alEq(tag, alSym("prim-call-rt")) {
		rtName := nth(0, data)
		cap_2 := nth(1, data)
		inTail := nth(2, data)
		wantMv := nth(3, data)
		xattrs := xaAirLNthOrNil(data, 4)
		attrs := func() any { if (cap_2 == nil) { return xattrs }; return alCons([]any{"cap", cap_2}, xattrs) }()
		st1 := func() any { if (cap_2 == nil) { return st }; return xaAirLStAddCap(st, xaAirCapBit(cap_2)) }()
		mvRtP := (alEqual(rtName, "rt_b_apply") ||
			alEqual(rtName, "rt_b_funcall") ||
			alEqual(rtName, "rt_ffi_f64_dot_norm_ptr"))
		rcnt := xaAirLStRetcnt(st1)
		effMv0 := func() any { if (alTruthy(inTail) && (xaAirLRetcntCapacity(rcnt) > wantMv)) { return xaAirLRetcntCapacity(rcnt) }; return wantMv }()
		effMv := func() any { if (alEqual(rtName, "rt_ffi_f64_dot_norm_ptr") && (effMv0 < 2)) { return 2 }; return effMv0 }()
		callArgs := alCons([]any{alSym("imm-sym"), rtName}, xaAirLMapVars(vnames, nil))
		tg := xaAirLTailRetguardKind(st1)
		tgOk := ((tg == nil) || stringp(tg))
		if (alEqual(rtName, "rt_b_funcall") && pairp(vnames) && (xaListLen(alTail(vnames)) > 1030)) {
			return xaAirLCont([]any{alSym("err"), "Too many call arguments (max 1030)"}, kstk, st1)
		} else if (alEqual(rtName, "rt_b_funcall") &&
			pairp(vnames) &&
			alTruthy(inTail) &&
			alTruthy(tgOk) &&
			(xaAirLStAdepth(st1) == 0) &&
			(xaAirLStCstack(st1) == nil)) {
			a0 := func() any { if (cap_2 == nil) { return []any{[]any{"pure", true}} }; return nil }()
			a1 := func() any { if stringp(tg) { return alCons([]any{"ret-guard", tg}, a0) }; return a0 }()
			st2 := xaAirLCloseBlk(xaAirMkTerm("tailcall.clo", xaAirLMapVars(vnames, nil), nil, a1), st1)
			return xaAirLCont([]any{alSym("term")}, kstk, st2)
		} else if (alTruthy(mvRtP) &&
			alTruthy(inTail) &&
			alTruthy(tgOk) &&
			(xaAirLStAdepth(st1) == 0) &&
			(xaAirLStCstack(st1) == nil)) {
			a1 := func() any { if stringp(tg) { return alCons([]any{"ret-guard", tg}, attrs) }; return attrs }()
			st2 := xaAirLCloseBlk(xaAirMkTerm("tailcall.rt", callArgs, nil, a1), st1)
			return xaAirLCont([]any{alSym("term")}, kstk, st2)
		} else if (alTruthy(mvRtP) && (effMv > 8)) {
			return xaAirLCont([]any{alSym("err"), "air-lower: call.rt exceeds max 8 return values"}, kstk, st1)
		} else if (alTruthy(mvRtP) && (effMv > 1)) {
			r := xaAirLEmitMv("r", effMv, "call.rt", callArgs, attrs, st1)
			return xaAirLReturn([]any{alSym("mv"), alHead(r), nil, "call"}, inTail, wantMv, kstk, alTail(r))
		} else if alTruthy(xaAirLFfiInlineP(rtName)) {
			r := xaAirLEmitFfiScalar(rtName, vnames, st1)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
		} else {
			r := xaAirLEmit1Attrs("r", "val", "call.rt", callArgs, attrs, st1)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
		}
	} else if alEq(tag, alSym("prim-ffi-null-ptr")) {
		r := xaAirLEmitInt(0, st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(0, data), nth(1, data), kstk, alTail(r))
	} else if alEq(tag, alSym("prim-ffi-ptr-null-p")) {
		rz := xaAirLEmitInt(0, st)
		rc := xaAirLEmit1(
			"c",
			"b1",
			"h.eq",
			[]any{[]any{alSym("var"), alHead(vnames)}, []any{alSym("var"), alHead(rz)}},
			alTail(rz),
		)
		rb := xaAirLB1ToVal(alHead(rc), alTail(rc))
		return xaAirLReturn([]any{alSym("ok"), alHead(rb)}, nth(0, data), nth(1, data), kstk, alTail(rb))
	} else if alEq(tag, alSym("call-ext")) {
		csym := nth(0, data)
		params := nth(1, data)
		rty := nth(2, data)
		inTail := nth(3, data)
		wantMv := nth(4, data)
		st0 := xaAirLEmitFfiSbGate(xaAirLStAddCap(st, 512))
		mr := xaAirLExtMarshalArgs(vnames, params, nil, 0, st0)
		rawOps := nth(0, mr)
		cstrCnt := nth(1, mr)
		st1 := nth(2, mr)
		cargs := alCons([]any{alSym("imm-sym"), csym}, alCons([]any{alSym("imm-i"), 0}, rawOps))
		attrs := []any{[]any{"cap", "ffi"}}
		cr := xaAirLExtEmitCall(rty, cargs, attrs, st1)
		rawRet := alHead(cr)
		st2 := xaAirLExtEmitCleanups(cstrCnt, alTail(cr))
		ur := xaAirLExtUnmarshalRet(rty, rawRet, st2)
		return xaAirLReturn([]any{alSym("ok"), alHead(ur)}, inTail, wantMv, kstk, alTail(ur))
	} else if alEq(tag, alSym("prim-error")) {
		if (vnames == nil) {
			rm := xaAirLEmitStrConst("error", st)
			st1 := xaAirLCloseBlk(
				xaAirMkTerm(
					"trap",
					[]any{[]any{alSym("imm-sym"), "user"}, []any{alSym("var"), alHead(rm)}},
					nil,
					nil,
				),
				alTail(rm),
			)
			return xaAirLCont([]any{alSym("term")}, kstk, st1)
		} else {
			st1 := xaAirLCloseBlk(
				xaAirMkTerm(
					"trap",
					alCons([]any{alSym("imm-sym"), "user"}, xaAirLMapVars(vnames, nil)),
					nil,
					nil,
				),
				st,
			)
			return xaAirLCont([]any{alSym("term")}, kstk, st1)
		}
	} else if alEq(tag, alSym("raw-f64-struct")) {
		r := xaAirLEmitRawF64Struct(nth(0, data), vnames, st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(1, data), nth(2, data), kstk, alTail(r))
	} else if alEq(tag, alSym("raw-i64-struct")) {
		r := xaAirLEmitRawI64Struct(nth(0, data), vnames, st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(1, data), nth(2, data), kstk, alTail(r))
	} else if alEq(tag, alSym("raw-f64-ref")) {
		ci := nth(0, data)
		if numberp(ci) {
			r := func() any { if alTruthy(nth(3, data)) { return xaAirLEmitRawKnownF64Ref(nth(0, vnames), ci, st) }; return xaAirLEmitRawCheckedRef(120, nth(0, vnames), ci, st) }()
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(1, data), nth(2, data), kstk, alTail(r))
		} else {
			r := xaAirLEmit1(
				"rr",
				"val",
				"call.rt",
				alCons([]any{alSym("imm-sym"), "rt_b_vec_ref"}, xaAirLMapVars(vnames, nil)),
				st,
			)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(1, data), nth(2, data), kstk, alTail(r))
		}
	} else if alEq(tag, alSym("raw-i64-ref")) {
		ci := nth(0, data)
		if numberp(ci) {
			r := func() any { if alTruthy(nth(3, data)) { return xaAirLEmitRawKnownI64Ref(nth(0, vnames), ci, st) }; return xaAirLEmitRawCheckedRef(152, nth(0, vnames), ci, st) }()
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(1, data), nth(2, data), kstk, alTail(r))
		} else {
			r := xaAirLEmit1(
				"rr",
				"val",
				"call.rt",
				alCons([]any{alSym("imm-sym"), "rt_b_vec_ref"}, xaAirLMapVars(vnames, nil)),
				st,
			)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, nth(1, data), nth(2, data), kstk, alTail(r))
		}
	} else if alEq(tag, alSym("call-fn")) {
		fname := nth(0, data)
		retcnt := nth(1, data)
		fcaps := nth(2, data)
		inTail := nth(3, data)
		wantMv := nth(4, data)
		calleeRg := nth(5, data)
		rcc := nth(7, data)
		st00 := xaAirLStAddCap(st, fcaps)
		effTail := alAnd(
			inTail,
			func() any {
				return ((xaAirLStAdepth(st00) == 0) && (xaAirLStCstack(st00) == nil))
			},
		)
		hasRg := (!(alTruthy(xaAirLRetGuardsCoveredP(xaAirLStRetguards(st00), calleeRg))))
		selfTgt := xaAirLStSelftgt(st00)
		selfP := alAnd(
			effTail,
			func() any {
				return (alEqual(fname, xaAirLStFn(st00)) && (xaListLen(vnames) == xaAirLStArity(st00)))
			},
		)
		cvr := func() any { if ((rcc == nil) || alTruthy(selfP)) { return alCons(xaAirLMapVars(vnames, nil), st00) }; return xaAirLRccConvArgs(vnames, alHead(rcc), st00, nil) }()
		vargs := alHead(cvr)
		st0 := alTail(cvr)
		calleeRty := func() any { if (rcc == nil) { return "val" }; return alTail(rcc) }()
		rtyOk := alEqual(calleeRty, xaAirLRccCurRty(st0))
		tg := xaAirLTailRetguardKind(st0)
		if (xaListLen(vnames) > 1030) {
			return xaAirLCont([]any{alSym("err"), "Too many call arguments (max 1030)"}, kstk, st0)
		} else if (retcnt > 8) {
			return xaAirLCont(
				[]any{alSym("err"), alCat("air-lower: call exceeds max 8 return values calling ", fname)},
				kstk,
				st0,
			)
		} else if alTruthy(selfP) {
			pguards := xaAirLStPguards(st0)
			pgr := func() any { if (pguards == nil) { return alCons(vnames, st0) }; return xaAirLApplyPguardsLoop(vnames, pguards, st0, nil) }()
			sr := func() any { if (rcc == nil) { return alCons(xaAirLMapVars(alHead(pgr), nil), alTail(pgr)) }; return xaAirLRccConvArgs(alHead(pgr), alHead(rcc), alTail(pgr), nil) }()
			cvargs := alHead(sr)
			__th_1 := alTail(sr)
			__th_2 := xaAirLStSetLoophdr(__th_1)
			__th_3 := xaAirLCloseBlk(
				xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), selfTgt, cvargs}}, nil, nil),
				__th_2,
			)
			return xaAirLCont([]any{alSym("term")}, kstk, __th_3)
		} else if (alTruthy(effTail) &&
			(!alTruthy(hasRg)) &&
			alTruthy(rtyOk) &&
			((retcnt == xaAirLStRetcnt(st0)) ||
				((retcnt >= 0) && ((xaAirLStRetcnt(st0) < 0) || (retcnt <= xaAirLStRetcnt(st0)))))) {
			st1 := xaAirLCloseBlk(
				xaAirMkTerm("tailcall", alCons([]any{alSym("imm-sym"), fname}, vargs), nil, nil),
				st0,
			)
			return xaAirLCont([]any{alSym("term")}, kstk, st1)
		} else if (alTruthy(effTail) && stringp(tg) && alTruthy(rtyOk)) {
			st1 := xaAirLCloseBlk(
				xaAirMkTerm(
					"tailcall",
					alCons([]any{alSym("imm-sym"), fname}, vargs),
					nil,
					[]any{[]any{"ret-guard", tg}},
				),
				st0,
			)
			return xaAirLCont([]any{alSym("term")}, kstk, st1)
		} else if (retcnt == 0) {
			st1 := xaAirLEmit0("call", alCons([]any{alSym("imm-sym"), fname}, vargs), st0)
			return xaAirLReturn([]any{alSym("mv"), nil}, inTail, wantMv, kstk, st1)
		} else if ((retcnt == 1) && alEqual(calleeRty, "f64")) {
			r := xaAirLEmit1("rf", "f64", "call", alCons([]any{alSym("imm-sym"), fname}, vargs), st0)
			b := xaAirLEmit1Facts(
				"r",
				"val",
				"h.f64.box",
				[]any{[]any{alSym("var"), alHead(r)}},
				[]any{[]any{"kind", "f64"}},
				alTail(r),
			)
			return xaAirLReturn([]any{alSym("ok"), alHead(b)}, inTail, wantMv, kstk, alTail(b))
		} else if (retcnt == 1) {
			rg0 := func() any { if (pairp(calleeRg) && (alTail(calleeRg) == nil)) { return alHead(calleeRg) }; return nil }()
			rfact := func() any {
				if stringp(rg0) {
					if alEqual(rg0, "fix") {
						return "fix"
					} else if alTruthy(xaAirLGkIntP(rg0)) {
						return nil
					} else if (!(xaAirKindInfo(rg0) == nil)) {
						return []any{"kind", rg0}
					} else {
						return nil
					}
				} else if pairp(rg0) {
					if (alEq(alHead(rg0), alSym("tup")) ||
						alEq(alHead(rg0), alSym("struct")) ||
						alEq(alHead(rg0), alSym("adt")) ||
						alEq(alHead(rg0), alSym("pvec"))) {
						return []any{"kind", "vec"}
					} else if alEq(alHead(rg0), alSym("tvec")) {
						return []any{"kind", nth(1, rg0)}
					} else if alEq(alHead(rg0), alSym("raw-f64-struct")) {
						return []any{"kind", "raw-f64-struct"}
					} else if alEq(alHead(rg0), alSym("raw-i64-struct")) {
						return []any{"kind", "raw-i64-struct"}
					} else {
						return nil
					}
				} else {
					return nil
				}
			}()
			r := func() any {
				if (rfact == nil) {
					return xaAirLEmit1("r", "val", "call", alCons([]any{alSym("imm-sym"), fname}, vargs), st0)
				} else {
					return xaAirLEmit1Facts(
						"r",
						"val",
						"call",
						alCons([]any{alSym("imm-sym"), fname}, vargs),
						[]any{rfact},
						st0,
					)
				}
			}()
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
		} else {
			r := xaAirLEmitMv(
				"r",
				xaAirLRetcntCapacity(retcnt),
				"call",
				alCons([]any{alSym("imm-sym"), fname}, vargs),
				func() any { if (alTruthy(nth(6, data)) && (retcnt >= 2)) { return []any{[]any{"mv-exact", true}} }; return nil }(),
				st0,
			)
			return xaAirLReturn(
				[]any{
					alSym("mv"),
					alHead(r),
					nil,
					func() any { if (retcnt < 0) { return "call" }; return nil }(),
				},
				inTail,
				wantMv,
				kstk,
				alTail(r),
			)
		}
	} else {
		inTail := nth(0, data)
		wantMv := nth(1, data)
		pureOk := xaAirLPureCloOkP(st)
		st0 := func() any { if alTruthy(pureOk) { return st }; return xaAirLStAddCap(st, 256) }()
		effTail := alAnd(
			inTail,
			func() any {
				return ((xaAirLStAdepth(st0) == 0) && (xaAirLStCstack(st0) == nil))
			},
		)
		tg := xaAirLTailRetguardKind(st0)
		vargs := xaAirLMapVars(vnames, nil)
		cattrs := xaAirLCloCallAttrs(st0)
		if (pairp(vnames) && (xaListLen(alTail(vnames)) > 1030)) {
			return xaAirLCont([]any{alSym("err"), "Too many call arguments (max 1030)"}, kstk, st0)
		} else if (wantMv > 8) {
			return xaAirLCont([]any{alSym("err"), "air-lower: h.mv.call exceeds max 8 return values"}, kstk, st0)
		} else if (alTruthy(effTail) && ((tg == nil) || stringp(tg))) {
			tattrs := func() any { if stringp(tg) { return alCons([]any{"ret-guard", tg}, cattrs) }; return cattrs }()
			st1 := xaAirLCloseBlk(xaAirMkTerm("tailcall.clo", vargs, nil, tattrs), st0)
			return xaAirLCont([]any{alSym("term")}, kstk, st1)
		} else if (wantMv > 1) {
			r := xaAirLEmitMv("r", wantMv, "h.mv.call", vargs, cattrs, st0)
			return xaAirLReturn([]any{alSym("mv"), alHead(r), nil, "call"}, inTail, wantMv, kstk, alTail(r))
		} else {
			r := xaAirLEmit1Attrs("r", "val", "call.clo", vargs, cattrs, st0)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
		}
	}
}

// Evaluate call argument expressions left-to-right via the continuation stack and append pre-evaluated
// trailing values (used by `->>`).
func xaAirLEvalArgsLast(exprs any, lastVs any, env any, tag any, data any, kstk any, st any) any {
	if (exprs == nil) {
		return xaAirLFinishArgs(tag, data, lastVs, env, kstk, st)
	} else {
		return xaAirLEval(
			alHead(exprs),
			env,
			nil,
			1,
			alCons([]any{alSym("args-next"), alTail(exprs), env, nil, tag, data, lastVs}, kstk),
			st,
		)
	}
}

// Evaluate call argument expressions left-to-right before dispatching to `xa-air-l-finish-args`.
func xaAirLEvalArgs(exprs any, env any, tag any, data any, kstk any, st any) any {
	return xaAirLEvalArgsLast(exprs, nil, env, tag, data, kstk, st)
}

// Check whether a symbol passed as the callee to `apply`/`funcall` resolves to a statically known user
// function or non-higher-order builtin whose exact capabilities are verified directly on `h.clo.new`.
func xaAirLDirectCalleeSymP(s any, env any, fnSigs any) any {
	if ((!symbolp(s)) || alEq(s, true)) {
		return nil
	} else {
		raw := symbolToString(s)
		isAlias := xaBiAliasP(raw)
		nm := func() any { if alTruthy(isAlias) { return xaBiName(raw) }; return raw }()
		if alTruthy(isAlias) {
			return alAnd(xaAirLBuiltinSymP(nm), func() any { return (xaFncapHoKind(nm) == nil) })
		} else if alTruthy(xaSbHasP(nm, env)) {
			return nil
		} else if alTruthy(xaSbHasP(nm, fnSigs)) {
			return true
		} else if alTruthy(xaAirLBuiltinSymP(nm)) {
			return (xaFncapHoKind(nm) == nil)
		} else {
			return nil
		}
	}
}

// Check whether a `funcall`/`apply` callee expression is a statically known non-HO symbol or unshadowed inline
// `lambda` whose capabilities are checked directly on its `h.clo.new`.
func xaAirLDirectCalleeP(s any, env any, fnSigs any) any {
	return alOr(
		xaAirLDirectCalleeSymP(s, env, fnSigs),
		func() any {
			return alAnd(
				pairp(s),
				func() any {
					return alAnd(
						xaAirProperListP(s),
						func() any {
							return alAnd(
								xaAirLSymEq(alHead(s), "lambda"),
								func() any {
									return alAnd(pairp(alTail(s)), func() any { return xaAirLKwFreeP("lambda", env, fnSigs) })
								},
							)
						},
					)
				},
			)
		},
	)
}

// Format a compile-time call arity mismatch error.
func xaAirLArityErr(name any, lo any, hi any, argc any) any {
	return xaAirErr(
		alCat("Arity mismatch: ", alCat(name, alCat(" expects ", alCat(func() any {
			if (lo == hi) {
				return alCat(numberToString(lo), func() any { if (lo == 1) { return " argument" }; return " arguments" }())
			} else if (hi < 0) {
				return alCat("at least ", alCat(numberToString(lo), func() any { if (lo == 1) { return " argument" }; return " arguments" }()))
			} else {
				return alCat(numberToString(lo), alCat(" to ", alCat(numberToString(hi), " arguments")))
			}
		}(), alCat(", got ", numberToString(argc)))))),
	)
}

// Validate arity and select the AIR-H lowering plan (tag + metadata) for a builtin or runtime primitive call.
func xaAirLPlanBuiltinOpts(fnName any, argc any, args any, env any, fnSigs any, inTail any, wantMv any, pureCloOk any) any {
	if (alEqual(fnName, "not") || alEqual(fnName, "null")) {
		if (!(argc == 1)) {
			return xaAirLArityErr(fnName, 1, 1, argc)
		} else {
			return xaAirOk([]any{alSym("prim-null"), []any{inTail, wantMv}})
		}
	} else if (!(xaAirLPredKind(fnName) == nil)) {
		if (!(argc == 1)) {
			return xaAirLArityErr(fnName, 1, 1, argc)
		} else {
			return xaAirOk([]any{alSym("prim-is"), []any{xaAirLPredKind(fnName), inTail, wantMv}})
		}
	} else if (!(xaAirLCmpOp(fnName) == nil)) {
		if (!(argc == 2)) {
			return xaAirLArityErr(fnName, 2, 2, argc)
		} else {
			return xaAirOk([]any{alSym("val-cmp"), []any{xaAirLCmpOp(fnName), inTail, wantMv}})
		}
	} else if alEqual(fnName, "+") {
		return xaAirOk([]any{alSym("prim-add"), []any{inTail, wantMv}})
	} else if alEqual(fnName, "-") {
		if (argc == 0) {
			return xaAirLArityErr(fnName, 1, -1, argc)
		} else {
			return xaAirOk([]any{alSym("prim-sub"), []any{inTail, wantMv}})
		}
	} else if alEqual(fnName, "*") {
		return xaAirOk([]any{alSym("prim-mul"), []any{inTail, wantMv}})
	} else if alEqual(fnName, "/") {
		if (!(argc == 2)) {
			return xaAirLArityErr(fnName, 2, 2, argc)
		} else {
			return xaAirOk([]any{alSym("prim-div"), []any{inTail, wantMv}})
		}
	} else if alEqual(fnName, "fx-") {
		if ((argc < 1) || (argc > 2)) {
			return xaAirLArityErr(fnName, 1, 2, argc)
		} else {
			return xaAirOk([]any{alSym("prim-fxsub"), []any{inTail, wantMv}})
		}
	} else if (!(xaAirLUnaryHOp(fnName) == nil)) {
		if (!(argc == 1)) {
			return xaAirLArityErr(fnName, 1, 1, argc)
		} else {
			return xaAirOk([]any{alSym("prim-h"), []any{xaAirLUnaryHOp(fnName), inTail, wantMv}})
		}
	} else if (!(xaAirLCompoundPairOps(fnName) == nil)) {
		if (!(argc == 1)) {
			return xaAirLArityErr(fnName, 1, 1, argc)
		} else {
			ops := xaAirLCompoundPairOps(fnName)
			return xaAirOk([]any{alSym("prim-pair2"), []any{alHead(ops), alTail(ops), inTail, wantMv}})
		}
	} else if (!(xaAirLBinaryHOp(fnName) == nil)) {
		if (!(argc == 2)) {
			return xaAirLArityErr(fnName, 2, 2, argc)
		} else {
			return xaAirOk([]any{alSym("prim-h"), []any{xaAirLBinaryHOp(fnName), inTail, wantMv}})
		}
	} else if (!(xaAirLTernaryHOp(fnName) == nil)) {
		if (!(argc == 3)) {
			return xaAirLArityErr(fnName, 3, 3, argc)
		} else {
			return xaAirOk([]any{alSym("prim-h"), []any{xaAirLTernaryHOp(fnName), inTail, wantMv}})
		}
	} else if alEqual(fnName, "list") {
		return xaAirOk([]any{alSym("prim-list"), []any{inTail, wantMv}})
	} else if alEqual(fnName, "vec") {
		return xaAirOk([]any{alSym("prim-h"), []any{"h.vec.new", inTail, wantMv}})
	} else if (alEqual(fnName, "cat") || alEqual(fnName, "string-append")) {
		return xaAirOk([]any{alSym("prim-cat"), []any{inTail, wantMv}})
	} else if alEqual(fnName, "map") {
		if (!(alMod(argc, 2) == 0)) {
			return xaAirErr("air-lower: map literal requires even number of args")
		} else {
			return xaAirOk([]any{alSym("prim-map"), []any{inTail, wantMv}})
		}
	} else if alEqual(fnName, "ffi-null-ptr") {
		if (!(argc == 0)) {
			return xaAirLArityErr(fnName, 0, 0, argc)
		} else {
			return xaAirOk([]any{alSym("prim-ffi-null-ptr"), []any{inTail, wantMv}})
		}
	} else if alEqual(fnName, "ffi-ptr-null?") {
		if (!(argc == 1)) {
			return xaAirLArityErr(fnName, 1, 1, argc)
		} else {
			return xaAirOk([]any{alSym("prim-ffi-ptr-null-p"), []any{inTail, wantMv}})
		}
	} else if (alEqual(fnName, "error") || alEqual(fnName, "__xa_contract_fail")) {
		return xaAirOk([]any{alSym("prim-error"), nil})
	} else if (!(xaAirLRtBuiltin(fnName) == nil)) {
		bi := xaAirLRtBuiltin(fnName)
		mn := nth(0, bi)
		mx := nth(1, bi)
		rtn := nth(2, bi)
		cap0 := func() any { if alTruthy(xaOpStdioFdCallP(fnName, args)) { return "io" }; return nth(3, bi) }()
		cap_2 := func() any {
			if (alEqual(cap0, "dyn") &&
				(alTruthy(pureCloOk) ||
					(pairp(args) && alTruthy(xaAirLDirectCalleeP(alHead(args), env, fnSigs))))) {
				return nil
			} else {
				return cap0
			}
		}()
		if ((argc < mn) || ((mx >= 0) && (argc > mx))) {
			return xaAirLArityErr(fnName, mn, mx, argc)
		} else if (alEqual(rtn, "rt_b_funcall") && (alWrap((argc - 1)) > 1030)) {
			return xaAirErr("Too many call arguments (max 1030)")
		} else {
			return xaAirOk([]any{alSym("prim-call-rt"), []any{rtn, cap_2, inTail, wantMv}})
		}
	} else {
		if (xaBuiltinInfo(fnName) == nil) {
			return xaAirErr(alCat("Unbound variable: ", fnName))
		} else {
			return xaAirErr(alCat("air-lower: unknown function ", fnName))
		}
	}
}

// Plan a builtin call with `pure-clo-ok` disabled.
func xaAirLPlanBuiltin(fnName any, argc any, args any, env any, fnSigs any, inTail any, wantMv any) any {
	return xaAirLPlanBuiltinOpts(fnName, argc, args, env, fnSigs, inTail, wantMv, nil)
}

// Resolve a symbol call following Lisp-1 precedence: `__xa_b_` aliases, lexical bindings (closure call),
// user functions, then builtins.
func xaAirLPlanCallOpts(fnName any, argc any, args any, env any, fnSigs any, inTail any, wantMv any, pureCloOk any) any {
	if alTruthy(xaBiAliasP(fnName)) {
		return xaAirLPlanBuiltinOpts(xaBiName(fnName), argc, args, env, fnSigs, inTail, wantMv, pureCloOk)
	} else if alTruthy(xaSbHasP(fnName, env)) {
		if (argc > 1030) {
			return xaAirErr("Too many call arguments (max 1030)")
		} else {
			return xaAirOk([]any{alSym("call-clo-sym"), []any{inTail, wantMv}})
		}
	} else if alTruthy(xaSbHasP(fnName, fnSigs)) {
		sig := xaSbGetVal(fnName, fnSigs)
		arity := nth(0, sig)
		retcnt := nth(1, sig)
		fcaps := nth(2, sig)
		if (!(argc == arity)) {
			return xaAirLArityErr(fnName, arity, arity, argc)
		} else if ((xaListLen(sig) > 6) && alEq(nth(6, sig), alSym("extern-c"))) {
			return xaAirOk([]any{alSym("call-ext"), []any{nth(7, sig), nth(8, sig), nth(9, sig), inTail, wantMv}})
		} else if (argc > 1030) {
			return xaAirErr("Too many call arguments (max 1030)")
		} else {
			return xaAirOk(
				[]any{
					alSym("call-fn"),
					[]any{
						fnName,
						retcnt,
						fcaps,
						inTail,
						wantMv,
						nth(3, sig),
						nth(4, sig),
						func() any { if (xaListLen(sig) > 5) { return nth(5, sig) }; return nil }(),
					},
				},
			)
		}
	} else if (alEqual(fnName, "t") || alEqual(fnName, "nil")) {
		if (argc > 1030) {
			return xaAirErr("Too many call arguments (max 1030)")
		} else {
			return xaAirOk([]any{alSym("call-clo-sym"), []any{inTail, wantMv}})
		}
	} else {
		return xaAirLPlanBuiltinOpts(fnName, argc, args, env, fnSigs, inTail, wantMv, pureCloOk)
	}
}

// Plan a symbol call with `pure-clo-ok` disabled.
func xaAirLPlanCall(fnName any, argc any, args any, env any, fnSigs any, inTail any, wantMv any) any {
	return xaAirLPlanCallOpts(fnName, argc, args, env, fnSigs, inTail, wantMv, nil)
}

// Lower one `->>` pipeline step by planning the step callee with the threaded value appended as its
// final argument.
func xaAirLEvalThreadStep(step any, lastV any, env any, inTail any, wantMv any, kstk any, st any) any {
	hd := func() any { if symbolp(step) { return step }; return alHead(step) }()
	explicitArgs := func() any { if symbolp(step) { return nil }; return alTail(step) }()
	argc := alWrap((xaListLen(explicitArgs) + 1))
	if (!symbolp(hd)) {
		return xaAirLEvalArgsLast(
			alCons(hd, explicitArgs),
			[]any{lastV},
			env,
			alSym("call-clo"),
			[]any{inTail, wantMv},
			kstk,
			st,
		)
	} else {
		fnName := symbolToString(hd)
		pr := xaAirLPlanCallOpts(
			fnName,
			argc,
			explicitArgs,
			env,
			xaAirLStFnsigs(st),
			inTail,
			wantMv,
			xaAirLPureCloOkP(st),
		)
		if alTruthy(xaAirErrP(pr)) {
			return xaAirLCont([]any{alSym("err"), alTail(pr)}, kstk, st)
		} else {
			plan := alTail(pr)
			tag := nth(0, plan)
			data := nth(1, plan)
			if alEq(tag, alSym("call-clo-sym")) {
				return xaAirLEvalArgsLast(
					alCons(hd, explicitArgs),
					[]any{lastV},
					env,
					alSym("call-clo"),
					data,
					kstk,
					st,
				)
			} else {
				return xaAirLEvalArgsLast(explicitArgs, []any{lastV}, env, tag, data, kstk, st)
			}
		}
	}
}

// Push all elements of a list onto an iterative AST scan worklist, optionally pairing each with an extra
// tag/context.
func xaAirLPushListItems(xs any, itemTag any, extra any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaAirLPushListItems(
			alTail(xs),
			itemTag,
			extra,
			alCons(func() any { if (itemTag == nil) { return alHead(xs) }; return []any{alHead(xs), extra} }(), acc),
		)
	}
}

// Queue only potential assignment-containing children, preserving the scanner's visit order.
// local
func xaAirLPushSetqForms(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		e := alHead(xs)
		return xaAirLPushSetqForms(
			alTail(xs),
			func() any { if pairp(e) { return alCons(e, acc) }; return acc }(),
		)
	}
}

// Queue all `cond` clause test and body forms onto the `__xa_setq` scanner worklist.
func xaAirLPushCondScan(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
			return xaAirLPushCondScan(alTail(cls), acc)
		} else {
			return xaAirLPushCondScan(alTail(cls), xaAirLPushSetqForms(cl, acc))
		}
	}
}

// Queue all `case` clause body forms onto the `__xa_setq` scanner worklist.
func xaAirLPushCaseScan(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
			return xaAirLPushCaseScan(alTail(cls), acc)
		} else {
			return xaAirLPushCaseScan(alTail(cls), xaAirLPushSetqForms(alTail(cl), acc))
		}
	}
}

// Find `__xa_setq` targets without descending into quoted data or nested lambdas.
func xaAirLScanSetqLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (!(pairp(e) && alTruthy(xaAirProperListP(e)))) {
			return xaAirLScanSetqLoop(rem, acc)
		} else if (!symbolp(alHead(e))) {
			return xaAirLScanSetqLoop(xaAirLPushSetqForms(e, rem), acc)
		} else {
			hn := alHead(e)
			args := alTail(e)
			if (alEq(hn, alSym("quote")) || alEq(hn, alSym("lambda")) || alEq(hn, alSym("__xa_vec_lit"))) {
				return xaAirLScanSetqLoop(rem, acc)
			} else if alEq(hn, alSym("__xa_setq")) {
				nm := func() any { if (pairp(args) && symbolp(alHead(args))) { return symbolToString(alHead(args)) }; return nil }()
				nacc := func() any { if (nm == nil) { return acc }; return xaSbPut(nm, true, acc) }()
				rhs := nth(1, args)
				return xaAirLScanSetqLoop(func() any { if pairp(rhs) { return alCons(rhs, rem) }; return rem }(), nacc)
			} else if alEq(hn, alSym("case")) {
				tail := xaAirLPushCaseScan(alTail(args), rem)
				return xaAirLScanSetqLoop(
					func() any { if pairp(alHead(args)) { return alCons(alHead(args), tail) }; return tail }(),
					acc,
				)
			} else if alEq(hn, alSym("cond")) {
				return xaAirLScanSetqLoop(xaAirLPushCondScan(args, rem), acc)
			} else {
				return xaAirLScanSetqLoop(xaAirLPushSetqForms(args, rem), acc)
			}
		}
	}
}

// Pre-scan a function or lambda body (which may be entirely immutable) for `__xa_setq` targets.
func xaAirLScanSetqNames(body any) any {
	return xaAirLScanSetqLoop(body, nil)
}

// Push every expression in a list onto a scope-aware AST worklist paired with the current bound-names set.
func xaAirLPushBoundAll(xs any, bnd any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaAirLPushBoundAll(alTail(xs), bnd, alCons([]any{alHead(xs), bnd}, acc))
	}
}

// Queue `let`/`let*` RHS expressions with their active bound-name set and return the extended sequential
// binding set.
func xaAirLPushLetBnd(bs any, seqP any, bnd any, acc any) any {
	if (bs == nil) {
		return alCons(bnd, acc)
	} else {
		bn := xaAirLLetBindName(alHead(bs))
		if (bn == nil) {
			return xaAirLPushLetBnd(alTail(bs), seqP, bnd, acc)
		} else {
			s1 := alCons([]any{nth(1, bn), bnd}, acc)
			nb := func() any { if alTruthy(seqP) { return xaSbPut(alHead(bn), true, bnd) }; return bnd }()
			return xaAirLPushLetBnd(alTail(bs), seqP, nb, s1)
		}
	}
}

// Queue `cond` clause test and body forms paired with the current lexical bound-name set.
func xaAirLPushCondBnd(cls any, bnd any, acc any) any {
	if (cls == nil) {
		return acc
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
			return xaAirLPushCondBnd(alTail(cls), bnd, acc)
		} else {
			return xaAirLPushCondBnd(
				alTail(cls),
				bnd,
				xaAirLPushBoundAll(alTail(cl), bnd, alCons([]any{alHead(cl), bnd}, acc)),
			)
		}
	}
}

// Queue `case` clause body forms paired with the current lexical bound-name set.
func xaAirLPushCaseBnd(cls any, bnd any, acc any) any {
	if (cls == nil) {
		return acc
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
			return xaAirLPushCaseBnd(alTail(cls), bnd, acc)
		} else {
			return xaAirLPushCaseBnd(alTail(cls), bnd, xaAirLPushBoundAll(alTail(cl), bnd, acc))
		}
	}
}

// Walk expressions tracking lexical shadowing to find outer mutable-variable keys written by `__xa_setq`.
func xaAirLCollectMkeysLoop(stk any, env any, seen any, accRev any) any {
	if (stk == nil) {
		return reverse(accRev)
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := nth(0, it)
		bnd := nth(1, it)
		if (!(pairp(e) && alTruthy(xaAirProperListP(e)))) {
			return xaAirLCollectMkeysLoop(rem, env, seen, accRev)
		} else if (!symbolp(alHead(e))) {
			return xaAirLCollectMkeysLoop(xaAirLPushBoundAll(e, bnd, rem), env, seen, accRev)
		} else {
			hn := symbolToString(alHead(e))
			args := alTail(e)
			if (alEqual(hn, "quote") || alEqual(hn, "lambda") || alEqual(hn, "__xa_vec_lit")) {
				return xaAirLCollectMkeysLoop(rem, env, seen, accRev)
			} else if alEqual(hn, "__xa_setq") {
				nm := func() any { if (pairp(args) && symbolp(alHead(args))) { return symbolToString(alHead(args)) }; return nil }()
				vh := func() any { if ((!(nm == nil)) && (xaSbHasP(nm, bnd) == nil)) { return xaSbGetVal(nm, env) }; return nil }()
				mkey := func() any { if (pairp(vh) && alEq(alHead(vh), alSym("mut"))) { return nth(1, vh) }; return nil }()
				addP := ((!(mkey == nil)) && (xaSbHasP(mkey, seen) == nil))
				nseen := func() any { if alTruthy(addP) { return xaSbPut(mkey, true, seen) }; return seen }()
				nacc := func() any { if alTruthy(addP) { return alCons(mkey, accRev) }; return accRev }()
				nstk := func() any { if pairp(alTail(args)) { return alCons([]any{nth(1, args), bnd}, rem) }; return rem }()
				return xaAirLCollectMkeysLoop(nstk, env, nseen, nacc)
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				if ((args == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return xaAirLCollectMkeysLoop(rem, env, seen, accRev)
				} else {
					seqP := alEqual(hn, "let*")
					pr := xaAirLPushLetBnd(alHead(args), seqP, bnd, rem)
					nbnd := func() any { if alTruthy(seqP) { return alHead(pr) }; return xaAirLBindLetNames(alHead(args), bnd) }()
					return xaAirLCollectMkeysLoop(xaAirLPushBoundAll(alTail(args), nbnd, alTail(pr)), env, seen, accRev)
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if ((args == nil) || (alTail(args) == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return xaAirLCollectMkeysLoop(rem, env, seen, accRev)
				} else {
					nbnd := xaAirLBindSymNames(alHead(args), bnd)
					s1 := alCons([]any{nth(1, args), bnd}, rem)
					return xaAirLCollectMkeysLoop(xaAirLPushBoundAll(alTail(alTail(args)), nbnd, s1), env, seen, accRev)
				}
			} else if alEqual(hn, "case") {
				nstk := func() any { if pairp(args) { return alCons([]any{alHead(args), bnd}, xaAirLPushCaseBnd(alTail(args), bnd, rem)) }; return rem }()
				return xaAirLCollectMkeysLoop(nstk, env, seen, accRev)
			} else if alEqual(hn, "cond") {
				return xaAirLCollectMkeysLoop(xaAirLPushCondBnd(args, bnd, rem), env, seen, accRev)
			} else {
				return xaAirLCollectMkeysLoop(xaAirLPushBoundAll(args, bnd, rem), env, seen, accRev)
			}
		}
	}
}

// Deduplicate and append mutable-variable keys while preserving first-seen order.
func xaAirLUnionMkeysLoop(xs any, seen any, accRev any) any {
	if (xs == nil) {
		return reverse(accRev)
	} else {
		k := alHead(xs)
		if alTruthy(xaSbHasP(k, seen)) {
			return xaAirLUnionMkeysLoop(alTail(xs), seen, accRev)
		} else {
			return xaAirLUnionMkeysLoop(alTail(xs), xaSbPut(k, true, seen), alCons(k, accRev))
		}
	}
}

// Collect the ordered union of outer mutable-variable keys and any keys mutated within a list of expressions.
func xaAirLCollectSetqMkeys(exprs any, env any, outerMkeys any) any {
	initStk := xaAirLPushBoundAll(exprs, map[any]any{}, nil)
	found := xaAirLCollectMkeysLoop(initStk, env, map[any]any{}, nil)
	return xaAirLUnionMkeysLoop(
		found,
		map[any]any{},
		reverse(xaAirLUnionMkeysLoop(outerMkeys, map[any]any{}, nil)),
	)
}

// Queue `->>` step symbols and subexpressions paired with the current lexical bound-name set for
// free-variable analysis.
func xaAirLPushThreadBnd(steps any, bnd any, acc any) any {
	if (steps == nil) {
		return acc
	} else {
		s := alHead(steps)
		s1 := func() any {
			if symbolp(s) {
				return alCons([]any{s, bnd}, acc)
			} else if (pairp(s) && alTruthy(xaAirProperListP(s))) {
				return xaAirLPushBoundAll(s, bnd, acc)
			} else {
				return acc
			}
		}()
		return xaAirLPushThreadBnd(alTail(steps), bnd, s1)
	}
}

// Compute the ordered list of captured `(name . outer-ssa)` free variables referenced inside a `lambda` body.
func xaAirLFreeVarsLoop(stk any, env any, st any, seen any, accRev any) any {
	if (stk == nil) {
		return reverse(accRev)
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := nth(0, it)
		bnd := nth(1, it)
		if symbolp(e) {
			nm := symbolToString(e)
			if ((!alTruthy(xaBiAliasP(nm))) && (xaSbHasP(nm, bnd) == nil) && (xaSbHasP(nm, seen) == nil)) {
				ev := xaSbGetVal(nm, env)
				if (!(ev == nil)) {
					ssa := xaAirLLookupVar(ev, st)
					return xaAirLFreeVarsLoop(rem, env, st, xaSbPut(nm, true, seen), alCons(alCons(nm, ssa), accRev))
				} else {
					return xaAirLFreeVarsLoop(rem, env, st, seen, accRev)
				}
			} else {
				return xaAirLFreeVarsLoop(rem, env, st, seen, accRev)
			}
		} else if (!(pairp(e) && alTruthy(xaAirProperListP(e)))) {
			return xaAirLFreeVarsLoop(rem, env, st, seen, accRev)
		} else if (!symbolp(alHead(e))) {
			return xaAirLFreeVarsLoop(xaAirLPushBoundAll(e, bnd, rem), env, st, seen, accRev)
		} else {
			hn := symbolToString(alHead(e))
			args := alTail(e)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaAirLFreeVarsLoop(rem, env, st, seen, accRev)
			} else if alEqual(hn, "lambda") {
				if ((args == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return xaAirLFreeVarsLoop(rem, env, st, seen, accRev)
				} else {
					pr := xaAirLParseParamsFull(alHead(args))
					if alTruthy(xaAirErrP(pr)) {
						return xaAirLFreeVarsLoop(rem, env, st, seen, accRev)
					} else {
						rns := nth(2, alTail(pr))
						nbnd := xaAirLSeedParamNamesSet(rns, bnd)
						return xaAirLFreeVarsLoop(xaAirLPushBoundAll(alTail(args), nbnd, rem), env, st, seen, accRev)
					}
				}
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				if ((args == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return xaAirLFreeVarsLoop(rem, env, st, seen, accRev)
				} else {
					seqP := alEqual(hn, "let*")
					pr := xaAirLPushLetBnd(alHead(args), seqP, bnd, rem)
					nbnd := func() any { if alTruthy(seqP) { return alHead(pr) }; return xaAirLBindLetNames(alHead(args), bnd) }()
					return xaAirLFreeVarsLoop(xaAirLPushBoundAll(alTail(args), nbnd, alTail(pr)), env, st, seen, accRev)
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if ((args == nil) || (alTail(args) == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return xaAirLFreeVarsLoop(rem, env, st, seen, accRev)
				} else {
					nbnd := xaAirLBindSymNames(alHead(args), bnd)
					s1 := alCons([]any{nth(1, args), bnd}, rem)
					return xaAirLFreeVarsLoop(xaAirLPushBoundAll(alTail(alTail(args)), nbnd, s1), env, st, seen, accRev)
				}
			} else if alEqual(hn, "case") {
				nstk := func() any { if pairp(args) { return alCons([]any{alHead(args), bnd}, xaAirLPushCaseBnd(alTail(args), bnd, rem)) }; return rem }()
				return xaAirLFreeVarsLoop(nstk, env, st, seen, accRev)
			} else if alEqual(hn, "cond") {
				return xaAirLFreeVarsLoop(xaAirLPushCondBnd(args, bnd, rem), env, st, seen, accRev)
			} else if alEqual(hn, "->>") {
				if (args == nil) {
					return xaAirLFreeVarsLoop(rem, env, st, seen, accRev)
				} else {
					return xaAirLFreeVarsLoop(
						alCons([]any{alHead(args), bnd}, xaAirLPushThreadBnd(alTail(args), bnd, rem)),
						env,
						st,
						seen,
						accRev,
					)
				}
			} else if (alTruthy(xaAirLSpecialFormP(hn)) || alTruthy(xaBiAliasP(hn))) {
				return xaAirLFreeVarsLoop(xaAirLPushBoundAll(args, bnd, rem), env, st, seen, accRev)
			} else {
				return xaAirLFreeVarsLoop(xaAirLPushBoundAll(e, bnd, rem), env, st, seen, accRev)
			}
		}
	}
}

// Seed a function or lambda entry environment from parameters, allocating mutable slots for any
// parameter mutated by `__xa_setq`.
func xaAirLSeedParamEnvMut(params any, rawPnames any, env any, used any, st any) any {
	if (params == nil) {
		return []any{env, used, st}
	} else {
		ssaNm := nth(0, alHead(params))
		rawNm := func() any { if pairp(rawPnames) { return alHead(rawPnames) }; return ssaNm }()
		br := xaAirLBindLex(rawNm, ssaNm, env, st)
		return xaAirLSeedParamEnvMut(
			alTail(params),
			func() any { if pairp(rawPnames) { return alTail(rawPnames) }; return nil }(),
			alHead(br),
			xaSbPut(ssaNm, true, used),
			alTail(br),
		)
	}
}

// Bind post-guard `body_0` SSA block parameters back to source parameter names, creating mutable slots
// where needed.
func xaAirLBindBodyParamsMut(rawPnames any, bnames any, env any, bparamsAcc any, st any) any {
	if (rawPnames == nil) {
		return []any{env, reverse(bparamsAcc), st}
	} else {
		rawNm := alHead(rawPnames)
		bnm := alHead(bnames)
		br := xaAirLBindLex(rawNm, bnm, env, st)
		return xaAirLBindBodyParamsMut(
			alTail(rawPnames),
			alTail(bnames),
			alHead(br),
			alCons([]any{bnm, "val", nil}, bparamsAcc),
			alTail(br),
		)
	}
}

// Emit `l.load` instructions at offsets `36 + 8*i` from `l.clo.self` to unpack captured closure
// variables into the lambda entry environment.
func xaAirLEmitLamCapsLoop(caps any, selfClo any, idx any, env any, st any) any {
	if (caps == nil) {
		return alCons(env, st)
	} else {
		origNm := alHead(alHead(caps))
		off := alWrap((36 + alWrap((8 * idx))))
		lr := xaAirLEmit1(
			"cap",
			"val",
			"l.load",
			[]any{[]any{alSym("imm-type"), "val"}, []any{alSym("var"), selfClo}, []any{alSym("imm-i"), off}},
			st,
		)
		br := xaAirLBindLex(origNm, alHead(lr), env, alTail(lr))
		return xaAirLEmitLamCapsLoop(alTail(caps), selfClo, alWrap((idx + 1)), alHead(br), alTail(br))
	}
}

// Mint a unique lifted lambda function name `__air_lam_<root>_<id>` avoiding collisions with existing signatures.
func xaAirLFreshLamName(rootFn any, lamId any, fnSigs any) any {
	cand := xaCat4("__air_lam_", rootFn, "_", numberToString(lamId))
	if (xaSbHasP(cand, fnSigs) == nil) {
		return alCons(cand, alWrap((lamId + 1)))
	} else {
		return xaAirLFreshLamName(rootFn, alWrap((lamId + 1)), fnSigs)
	}
}

// Extract `(var <ssa>)` operands for captured outer values to pass into `h.clo.new`.
func xaAirLCapVarsLoop(caps any, acc any) any {
	if (caps == nil) {
		return reverse(acc)
	} else {
		return xaAirLCapVarsLoop(alTail(caps), alCons([]any{alSym("var"), alTail(alHead(caps))}, acc))
	}
}

// Extract a compiler-injected leading `(__xa_lam_ret "<kind>")` return-guard directive from a lambda body,
// returning `(cons kind-str remaining-body)` or `(cons nil body0)` when absent.
func xaAirLExtractLamRet(body0 any) any {
	if (pairp(body0) && pairp(alTail(body0))) {
		hd := alHead(body0)
		if (pairp(hd) &&
			alTruthy(xaAirProperListP(hd)) &&
			(xaListLen(hd) == 2) &&
			alTruthy(xaAirLSymEq(alHead(hd), "__xa_lam_ret")) &&
			stringp(nth(1, hd))) {
			return alCons(nth(1, hd), alTail(body0))
		} else {
			return alCons(nil, body0)
		}
	} else {
		return alCons(nil, body0)
	}
}

// Lambda-lift an anonymous `(lambda params body...)` into a top-level AIR function, record it in module
// state, and emit `h.clo.new` with its captures.
func xaAirLLowerLambda(pforms any, body0 any, env any, st any) any {
	if (!alTruthy(xaAirProperListP(pforms))) {
		return alCons(xaAirErr("air-lower: lambda params must be proper list"), st)
	} else {
		pr := xaAirLParseParamsFull(pforms)
		if alTruthy(xaAirErrP(pr)) {
			return alCons(pr, st)
		} else {
			pinfo := alTail(pr)
			params := nth(0, pinfo)
			pguards := nth(1, pinfo)
			rawPnames := nth(2, pinfo)
			lret := xaAirLExtractLamRet(body0)
			lamRetGk := alHead(lret)
			body := xaAirLStripContracts(alTail(lret))
			if (xaListLen(params) > 1030) {
				return alCons(xaAirErr("air-lower: Too many function parameters (max 1030)"), st)
			} else if (body == nil) {
				return alCons(xaAirErr("air-lower: empty lambda body"), st)
			} else {
				bnd0 := xaAirLSeedParamNamesSet(rawPnames, map[any]any{})
				caps := xaAirLFreeVarsLoop(xaAirLPushBoundAll(body, bnd0, nil), env, st, map[any]any{}, nil)
				fnSigs0 := xaAirLStFnsigs(st)
				root0 := func() any {
					rf := xaAirLStRootfn(st)
					if (stringp(rf) && (alLen(rf) > 0)) {
						return rf
					} else {
						cf := xaAirLStFn(st)
						if stringp(cf) {
							return cf
						} else {
							return "fn"
						}
					}
				}()
				lnr := xaAirLFreshLamName(root0, xaAirLStLamid(st), fnSigs0)
				lamName := alHead(lnr)
				nlamId := alTail(lnr)
				retcnt := func() any { if (!(lamRetGk == nil)) { return 1 }; return xaAirLInferFnRetcnt(body, xaAppendFast(rawPnames, caps), alCons(fnSigs0, true)) }()
				rguards := func() any {
					if ((lamRetGk == nil) || alEqual(lamRetGk, "any")) {
						return nil
					} else {
						gk := xaAirLGuardKindSym(lamRetGk)
						if (gk == nil) {
							return nil
						} else {
							return []any{gk}
						}
					}
				}()
				if (retcnt > 8) {
					return alCons(xaAirErr("values: more than 8 return values not supported"), st)
				} else {
					hasPguards := xaAirLHasNonnilP(pguards)
					selfTgt := func() any { if alTruthy(hasPguards) { return "body_0" }; return "entry" }()
					sq := xaAirLScanSetqNames(body)
					eu := xaAirLSeedParamEnv(params, map[any]any{}, map[any]any{})
					used0 := alTail(eu)
					stLam1 := xaAirLStMkLam(
						st,
						lamName,
						xaListLen(params),
						retcnt,
						fnSigs0,
						rguards,
						selfTgt,
						func() any { if alTruthy(hasPguards) { return pguards }; return nil }(),
						nlamId,
						sq,
						root0,
						used0,
					)
					stEnt0 := xaAirLOpenBlk("entry", params, nil, stLam1)
					capRes := func() any {
						if (caps == nil) {
							return alCons(map[any]any{}, stEnt0)
						} else {
							scr := xaAirLEmit1("sclo", "val", "l.clo.self", nil, stEnt0)
							return xaAirLEmitLamCapsLoop(caps, alHead(scr), 0, map[any]any{}, alTail(scr))
						}
					}()
					env1 := alHead(capRes)
					stEnt1 := alTail(capRes)
					prep := func() any {
						if (!alTruthy(hasPguards)) {
							se := xaAirLSeedParamEnvMut(params, rawPnames, env1, used0, stEnt1)
							return alCons(nth(0, se), nth(2, se))
						} else {
							gr := xaAirLEmitParamGuardsLoop(params, pguards, stEnt1, nil)
							gvars := alHead(gr)
							st1 := xaAirLCloseBlk(xaAirLJumpTerm("body_0", gvars, alTail(gr)), alTail(gr))
							bvr := xaAirLFreshValsLoop("bp_", xaListLen(params), st1, nil)
							bpnames := alHead(bvr)
							bpSpecs := xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(bpnames, nil), nil)
							st2 := xaAirLOpenBlkMut("body_0", bpSpecs, nil, alTail(bvr))
							bb := xaAirLBindBodyParamsMut(rawPnames, bpnames, env1, nil, st2)
							return alCons(nth(0, bb), nth(2, bb))
						}
					}()
					res := xaAirLEvalSeq(body, alHead(prep), true, xaAirLRetcntCapacity(retcnt), nil, alTail(prep))
					vres := alHead(res)
					stEnd := alTail(res)
					if alEq(alHead(vres), alSym("err")) {
						return alCons(xaAirErr(nth(1, vres)), st)
					} else {
						rawBlks := reverse(xaAirLStFblks(stEnd))
						bi := xaAirLBuildBlksLoop(
							rawBlks,
							0,
							xaAirLStLoophdr(stEnd),
							selfTgt,
							nil,
							map[any]any{},
							nil,
							0,
							map[any]any{},
						)
						rets := xaAirLNVals(xaAirLRetcntCapacity(retcnt), nil)
						lamCaps := xaAirLStRcaps(stEnd)
						lamFn := xaAirMkFn(
							lamName,
							params,
							rets,
							0,
							lamCaps,
							xaAirListToVec(nth(0, bi)),
							nth(1, bi),
							nth(2, bi),
							nth(3, bi),
							func() any { if (retcnt < 0) { return []any{"var-results"} }; return nil }(),
						)
						fnSigs1 := xaSbPut(lamName, []any{xaListLen(params), retcnt, lamCaps, rguards}, xaAirLStFnsigs(stEnd))
						nlifted := alCons(lamFn, xaAirLStLifted(stEnd))
						stBack := xaAirLStRestoreLam(st, stEnd, fnSigs1, nlifted)
						cattrs := xaAirLCapsAttrs(lamCaps)
						stCap := xaAirLStAddCap(stBack, lamCaps)
						cloArgs := alCons([]any{alSym("imm-sym"), lamName}, xaAirLCapVarsLoop(caps, nil))
						cr := xaAirLEmit1Attrs("clo", "val", "h.clo.new", cloArgs, cattrs, stCap)
						return alCons(xaAirOk(alHead(cr)), alTail(cr))
					}
				}
			}
		}
	}
}

// Unbox raw-f64-struct constructor fields: an `h.check` of kind `f64` (trapping with `type` like a field type guard;
// dropped when the field is proven f64) then `h.f64.unbox`, which reuses the raw register of a same-block f64 result
// whose box H->L lowering then elides.
func xaAirLUnboxF64Loop(vnames any, st any, acc any) any {
	if (vnames == nil) {
		return alCons(reverse(acc), st)
	} else {
		v := alHead(vnames)
		cr := xaAirLEmit1(
			"fc",
			"val",
			"h.check",
			[]any{[]any{alSym("imm-kind"), "f64"}, []any{alSym("var"), v}},
			st,
		)
		ur := xaAirLEmit1("fu", "f64", "h.f64.unbox", []any{[]any{alSym("var"), alHead(cr)}}, alTail(cr))
		return xaAirLUnboxF64Loop(alTail(vnames), alTail(ur), alCons(alHead(ur), acc))
	}
}

// Store unboxed `f64` or `i64` field values sequentially at byte offsets `16 + 8*i` of a freshly
// allocated raw struct.
func xaAirLStoreRawFields(mty any, p any, uvars any, idx any, st any) any {
	if (uvars == nil) {
		return st
	} else {
		st1 := xaAirLEmit0(
			"l.store",
			[]any{
				[]any{alSym("imm-type"), mty},
				[]any{alSym("var"), p},
				[]any{alSym("imm-i"), alWrap((16 + alWrap((idx * 8))))},
				[]any{alSym("var"), alHead(uvars)},
			},
			st,
		)
		return xaAirLStoreRawFields(mty, p, alTail(uvars), alWrap((idx + 1)), st1)
	}
}

// Strip an outer `(quote sym)` wrapper from a raw-struct tag argument if present.
func xaAirLUnwrapTagSym(tagQ any) any {
	if (pairp(tagQ) &&
		alTruthy(xaAirProperListP(tagQ)) &&
		alTruthy(xaAirLSymEq(alHead(tagQ), "quote")) &&
		pairp(alTail(tagQ))) {
		return nth(1, tagQ)
	} else {
		return tagQ
	}
}

// Lower `__xa_raw_f64_struct`: unbox f64 fields, allocate a subtag-120 object, store its tag and unboxed
// fields, and tag as pointer 5.
func xaAirLEmitRawF64Struct(tagQ any, vnames any, st any) any {
	ur := xaAirLUnboxF64Loop(vnames, st, nil)
	uvars := alHead(ur)
	st1 := alTail(ur)
	tr := xaAirLQuoteEval(xaAirLUnwrapTagSym(tagQ), st1)
	tagV := alHead(tr)
	st2 := alTail(tr)
	k := xaListLen(uvars)
	totb := alWrap((16 + alWrap((k * 8))))
	hdr := alWrap((alWrap((totb * 256)) + 120))
	pr := xaAirLEmit1(
		"rs",
		"ptr",
		"l.alloc",
		[]any{[]any{alSym("imm-i"), totb}, []any{alSym("imm-i"), hdr}},
		st2,
	)
	p := alHead(pr)
	__th_1 := xaAirLEmit0(
		"l.store",
		[]any{
			[]any{alSym("imm-type"), "val"},
			[]any{alSym("var"), p},
			[]any{alSym("imm-i"), 8},
			[]any{alSym("var"), tagV},
		},
		alTail(pr),
	)
	__th_2 := xaAirLStoreRawFields("f64", p, uvars, 0, __th_1)
	return xaAirLEmit1(
		"rfs",
		"val",
		"l.tag",
		[]any{[]any{alSym("var"), p}, []any{alSym("imm-i"), 5}},
		__th_2,
	)
}

// Emit inline fixnum-shift fast paths plus bignum `rt_val_to_raw_i64` / `trap i64` slow paths to unbox
// raw-i64-struct fields.
func xaAirLUnboxI64Loop(vnames any, st any, acc any) any {
	if (vnames == nil) {
		return alCons(reverse(acc), st)
	} else {
		v := alHead(vnames)
		wr := xaAirLEmit1("iw", "i64", "l.val.bits", []any{[]any{alSym("var"), v}}, st)
		w := alHead(wr)
		tgr := xaAirLEmit1(
			"itg",
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), w}, []any{alSym("imm-i"), 7}},
			alTail(wr),
		)
		isf := xaAirLEmit1(
			"ifx",
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 0}},
			alTail(tgr),
		)
		bf := xaAirLFreshBlk("rif_", alTail(isf))
		bs := xaAirLFreshBlk("ris_", alTail(bf))
		bd := xaAirLFreshBlk("rid_", alTail(bs))
		bt := xaAirLFreshBlk("rit_", alTail(bd))
		bb := xaAirLFreshBlk("rib_", alTail(bt))
		st1 := xaAirLCloseBlk(
			xaAirMkTerm(
				"br",
				[]any{
					[]any{alSym("var"), alHead(isf)},
					[]any{alSym("blk-ref"), alHead(bf), nil},
					[]any{alSym("blk-ref"), alHead(bs), nil},
				},
				nil,
				nil,
			),
			alTail(bb),
		)
		st2 := xaAirLOpenBlk(alHead(bf), nil, nil, st1)
		rfr := xaAirLEmit1("irf", "i64", "l.sar", []any{[]any{alSym("var"), w}, []any{alSym("imm-i"), 3}}, st2)
		st3 := xaAirLCloseBlk(
			xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), alHead(bd), []any{[]any{alSym("var"), alHead(rfr)}}}},
				nil,
				nil,
			),
			alTail(rfr),
		)
		st4 := xaAirLOpenBlk(alHead(bs), nil, []any{"cold"}, st3)
		is6 := xaAirLEmit1(
			"ib6",
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 6}},
			st4,
		)
		st4a := xaAirLCloseBlk(
			xaAirMkTerm(
				"br",
				[]any{
					[]any{alSym("var"), alHead(is6)},
					[]any{alSym("blk-ref"), alHead(bb), nil},
					[]any{alSym("blk-ref"), alHead(bt), nil},
				},
				nil,
				nil,
			),
			alTail(is6),
		)
		st4b := xaAirLOpenBlk(alHead(bt), nil, []any{"cold"}, st4a)
		st4c := xaAirLCloseBlk(
			xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), "i64"}, []any{alSym("var"), v}}, nil, nil),
			st4b,
		)
		st4d := xaAirLOpenBlk(alHead(bb), nil, []any{"cold"}, st4c)
		rsr := xaAirLEmit1(
			"irs",
			"i64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_val_to_raw_i64"}, []any{alSym("var"), v}},
			st4d,
		)
		st5 := xaAirLCloseBlk(
			xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), alHead(bd), []any{[]any{alSym("var"), alHead(rsr)}}}},
				nil,
				nil,
			),
			alTail(rsr),
		)
		rvr := xaAirLFreshVal("iru_", st5)
		st6 := xaAirLOpenBlk(alHead(bd), []any{[]any{alHead(rvr), "i64", nil}}, nil, alTail(rvr))
		return xaAirLUnboxI64Loop(alTail(vnames), st6, alCons(alHead(rvr), acc))
	}
}

// Lower `__xa_raw_i64_struct`: unbox i64 fields, allocate a subtag-152 object, store its tag and unboxed
// fields, and tag as pointer 5.
func xaAirLEmitRawI64Struct(tagQ any, vnames any, st any) any {
	ur := xaAirLUnboxI64Loop(vnames, st, nil)
	rvars := alHead(ur)
	st1 := alTail(ur)
	tr := xaAirLQuoteEval(xaAirLUnwrapTagSym(tagQ), st1)
	tagV := alHead(tr)
	st2 := alTail(tr)
	k := xaListLen(rvars)
	totb := alWrap((16 + alWrap((k * 8))))
	hdr := alWrap((alWrap((totb * 256)) + 152))
	pr := xaAirLEmit1(
		"rs",
		"ptr",
		"l.alloc",
		[]any{[]any{alSym("imm-i"), totb}, []any{alSym("imm-i"), hdr}},
		st2,
	)
	p := alHead(pr)
	__th_1 := xaAirLEmit0(
		"l.store",
		[]any{
			[]any{alSym("imm-type"), "val"},
			[]any{alSym("var"), p},
			[]any{alSym("imm-i"), 8},
			[]any{alSym("var"), tagV},
		},
		alTail(pr),
	)
	__th_2 := xaAirLStoreRawFields("i64", p, rvars, 0, __th_1)
	return xaAirLEmit1(
		"ris",
		"val",
		"l.tag",
		[]any{[]any{alSym("var"), p}, []any{alSym("imm-i"), 5}},
		__th_2,
	)
}

// Lower constant-index `__xa_raw_f64_ref` on a raw f64 struct known to hold field `ci`: load the field and box it with
// `h.f64.box` (elided by H->L lowering when only same-block f64 consumers use it).
func xaAirLEmitRawKnownF64Ref(objV any, ci any, st any) any {
	fvr := xaAirLEmit1(
		"rfv",
		"f64",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "f64"},
			[]any{alSym("var"), objV},
			[]any{alSym("imm-i"), alWrap((11 + alWrap((alWrap((ci - 1)) * 8))))},
		},
		st,
	)
	return xaAirLEmit1("rfb", "val", "h.f64.box", []any{[]any{alSym("var"), alHead(fvr)}}, alTail(fvr))
}

// Lower constant-index `__xa_raw_i64_ref` on a raw i64 struct known to hold field `ci`: load the field and box it as a
// fixnum, or as a bignum through cold `rt_i64_to_val` when it does not fit.
func xaAirLEmitRawKnownI64Ref(objV any, ci any, st any) any {
	rvr := xaAirLEmit1(
		"rrv",
		"i64",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "i64"},
			[]any{alSym("var"), objV},
			[]any{alSym("imm-i"), alWrap((11 + alWrap((alWrap((ci - 1)) * 8))))},
		},
		st,
	)
	rv := alHead(rvr)
	shr := xaAirLFreshVal("rsh_", alTail(rvr))
	ovfr := xaAirLFreshVal("rov_", alTail(shr))
	st1 := xaAirLEmitInst(
		xaAirMkInst(
			[]any{[]any{alHead(shr), "i64"}, []any{alHead(ovfr), "b1"}},
			"l.mul.ovf",
			[]any{[]any{alSym("var"), rv}, []any{alSym("imm-i"), 8}},
			nil,
			nil,
			nil,
		),
		alTail(ovfr),
	)
	bo := xaAirLFreshBlk("rso_", st1)
	bv := xaAirLFreshBlk("rsv_", alTail(bo))
	bj := xaAirLFreshBlk("rsj_", alTail(bv))
	st2 := xaAirLCloseBlk(
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), alHead(ovfr)},
				[]any{alSym("blk-ref"), alHead(bv), nil},
				[]any{alSym("blk-ref"), alHead(bo), nil},
			},
			nil,
			nil,
		),
		alTail(bj),
	)
	fwr := xaAirLEmit1(
		"rfx",
		"val",
		"l.fix.word",
		[]any{[]any{alSym("var"), alHead(shr)}},
		xaAirLOpenBlk(alHead(bo), nil, nil, st2),
	)
	st3 := xaAirLCloseBlk(
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), alHead(bj), []any{[]any{alSym("var"), alHead(fwr)}}}},
			nil,
			nil,
		),
		alTail(fwr),
	)
	bvr := xaAirLEmit1(
		"rbg",
		"val",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_i64_to_val"}, []any{alSym("var"), rv}},
		xaAirLOpenBlk(alHead(bv), nil, []any{"cold"}, st3),
	)
	st4 := xaAirLCloseBlk(
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), alHead(bj), []any{[]any{alSym("var"), alHead(bvr)}}}},
			nil,
			nil,
		),
		alTail(bvr),
	)
	resr := xaAirLFreshVal("rr_", st4)
	return alCons(alHead(resr), xaAirLOpenBlk(alHead(bj), []any{[]any{alHead(resr), "val", nil}}, nil, alTail(resr)))
}

// Field count of the raw struct (subtag `sub`) that symbol `e` names in `env` when it is a struct parameter whose
// guard dominates the whole body (or was elided as proven): the third table of the function's FBIP slot. Else nil.
func xaAirLKnownRawStructNf(sub any, e any, env any, st any) any {
	fb := xaAirLStFbip(st)
	if ((!pairp(fb)) || (!pairp(alTail(fb))) || (!pairp(alTail(alTail(fb)))) || (!symbolp(e))) {
		return nil
	} else {
		km := nth(2, fb)
		vh := xaSbGetVal(symbolToString(e), env)
		hit := func() any { if (stringp(vh) && (!(km == nil))) { return xaSbGetVal(vh, km) }; return nil }()
		if (pairp(hit) && alEqual(alHead(hit), sub)) {
			return alTail(hit)
		} else {
			return nil
		}
	}
}

// Map `(pname sub nf)` struct/tuple and `(pname 'opt kind)` optional parameter entries through the entry
// environment to SSA name -> `(sub . nf)` or `('opt . kind)`.
func xaAirLKnownStructMap(kst any, env any, acc any) any {
	if (kst == nil) {
		return acc
	} else {
		it := alHead(kst)
		vh := xaSbGetVal(nth(0, it), env)
		tag := nth(1, it)
		return xaAirLKnownStructMap(
			alTail(kst),
			env,
			func() any { if (stringp(vh) && (numberp(tag) || alEq(tag, alSym("opt")))) { return xaSbPut(vh, alCons(tag, nth(2, it)), acc) }; return acc }(),
		)
	}
}

// Map `(pname uniq base)` unique (`!T`) parameter entries through the entry environment to ownership entries at arena
// depth 0 (the `__u:<param>` seeds).
func xaAirLUniqParamMap(kst any, env any, acc any) any {
	if (kst == nil) {
		return acc
	} else {
		vh := xaSbGetVal(nth(0, alHead(kst)), env)
		return xaAirLUniqParamMap(
			alTail(kst),
			env,
			func() any { if (stringp(vh) && alEq(nth(1, alHead(kst)), alSym("uniq"))) { return xaSbPut(xaAirLUniqKey(nth(0, alHead(kst)), vh), alCons(nth(2, alHead(kst)), 0), acc) }; return acc }(),
		)
	}
}

// Lower constant-index `__xa_raw_{f64,i64}_ref`: check tag/subtag via `h.is`, refine to the exact raw-struct kind
// after the subtag check, verify header size, load and box the raw field (with overflow-to-bignum for i64), or
// fall back to `rt_b_vec_ref`.
func xaAirLEmitRawCheckedRef(sub any, objV any, ci any, st any) any {
	reqb := alWrap((16 + alWrap((ci * 8))))
	off := alWrap((11 + alWrap((alWrap((ci - 1)) * 8))))
	kstr := func() any { if (sub == 120) { return "raw-f64-struct" }; return "raw-i64-struct" }()
	kr := xaAirLEmit1(
		"rsk",
		"b1",
		"h.is",
		[]any{[]any{alSym("imm-kind"), kstr}, []any{alSym("var"), objV}},
		st,
	)
	bl := xaAirLFreshBlk("rsl_", alTail(kr))
	bf := xaAirLFreshBlk("rsf_", alTail(bl))
	bs := xaAirLFreshBlk("rss_", alTail(bf))
	bj := xaAirLFreshBlk("rsj_", alTail(bs))
	st1 := xaAirLCloseBlk(
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), alHead(kr)},
				[]any{alSym("blk-ref"), alHead(bl), nil},
				[]any{alSym("blk-ref"), alHead(bs), nil},
			},
			nil,
			nil,
		),
		alTail(bj),
	)
	st2 := xaAirLOpenBlk(alHead(bl), nil, nil, st1)
	vrv := xaAirLEmit1(
		"rsr",
		"val",
		"h.refine",
		[]any{[]any{alSym("var"), objV}, []any{alSym("imm-fact"), []any{"kind", kstr}}},
		st2,
	)
	rv := alHead(vrv)
	hdrr := xaAirLEmit1(
		"rhdr",
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), rv}, []any{alSym("imm-i"), -5}},
		alTail(vrv),
	)
	szr := xaAirLEmit1(
		"rsz",
		"i64",
		"l.shr",
		[]any{[]any{alSym("var"), alHead(hdrr)}, []any{alSym("imm-i"), 8}},
		alTail(hdrr),
	)
	szok := xaAirLEmit1(
		"rlen",
		"b1",
		"l.uge",
		[]any{[]any{alSym("var"), alHead(szr)}, []any{alSym("imm-i"), reqb}},
		alTail(szr),
	)
	st3 := xaAirLCloseBlk(
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), alHead(szok)},
				[]any{alSym("blk-ref"), alHead(bf), nil},
				[]any{alSym("blk-ref"), alHead(bs), nil},
			},
			nil,
			nil,
		),
		alTail(szok),
	)
	st4 := xaAirLOpenBlk(alHead(bf), nil, nil, st3)
	st5 := func() any {
		if (sub == 120) {
			fvr := xaAirLEmit1(
				"rfv",
				"f64",
				"l.load",
				[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), rv}, []any{alSym("imm-i"), off}},
				st4,
			)
			bpr := xaAirLEmit1(
				"fbp",
				"ptr",
				"l.alloc",
				[]any{[]any{alSym("imm-i"), 16}, []any{alSym("imm-i"), 4312}},
				alTail(fvr),
			)
			st4a := xaAirLEmit0(
				"l.store",
				[]any{
					[]any{alSym("imm-type"), "f64"},
					[]any{alSym("var"), alHead(bpr)},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("var"), alHead(fvr)},
				},
				alTail(bpr),
			)
			bxr := xaAirLEmit1(
				"fbx",
				"val",
				"l.tag",
				[]any{[]any{alSym("var"), alHead(bpr)}, []any{alSym("imm-i"), 5}},
				st4a,
			)
			return xaAirLCloseBlk(
				xaAirMkTerm(
					"jump",
					[]any{[]any{alSym("blk-ref"), alHead(bj), []any{[]any{alSym("var"), alHead(bxr)}}}},
					nil,
					nil,
				),
				alTail(bxr),
			)
		} else {
			rvr := xaAirLEmit1(
				"rrv",
				"i64",
				"l.load",
				[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), rv}, []any{alSym("imm-i"), off}},
				st4,
			)
			iv := alHead(rvr)
			shr := xaAirLFreshVal("rsh_", alTail(rvr))
			ovfr := xaAirLFreshVal("rov_", alTail(shr))
			st4a := xaAirLEmitInst(
				xaAirMkInst(
					[]any{[]any{alHead(shr), "i64"}, []any{alHead(ovfr), "b1"}},
					"l.mul.ovf",
					[]any{[]any{alSym("var"), iv}, []any{alSym("imm-i"), 8}},
					nil,
					nil,
					nil,
				),
				alTail(ovfr),
			)
			bo := xaAirLFreshBlk("rso_", st4a)
			bv := xaAirLFreshBlk("rsv_", alTail(bo))
			st4b := xaAirLCloseBlk(
				xaAirMkTerm(
					"br",
					[]any{
						[]any{alSym("var"), alHead(ovfr)},
						[]any{alSym("blk-ref"), alHead(bv), nil},
						[]any{alSym("blk-ref"), alHead(bo), nil},
					},
					nil,
					nil,
				),
				alTail(bv),
			)
			st4c := xaAirLOpenBlk(alHead(bo), nil, nil, st4b)
			fwr := xaAirLEmit1("rfx", "val", "l.fix.word", []any{[]any{alSym("var"), alHead(shr)}}, st4c)
			st4d := xaAirLCloseBlk(
				xaAirMkTerm(
					"jump",
					[]any{[]any{alSym("blk-ref"), alHead(bj), []any{[]any{alSym("var"), alHead(fwr)}}}},
					nil,
					nil,
				),
				alTail(fwr),
			)
			st4e := xaAirLOpenBlk(alHead(bv), nil, []any{"cold"}, st4d)
			bvr := xaAirLEmit1(
				"rbg",
				"val",
				"call.rt",
				[]any{[]any{alSym("imm-sym"), "rt_i64_to_val"}, []any{alSym("var"), iv}},
				st4e,
			)
			return xaAirLCloseBlk(
				xaAirMkTerm(
					"jump",
					[]any{[]any{alSym("blk-ref"), alHead(bj), []any{[]any{alSym("var"), alHead(bvr)}}}},
					nil,
					nil,
				),
				alTail(bvr),
			)
		}
	}()
	st6 := xaAirLOpenBlk(alHead(bs), nil, []any{"cold"}, st5)
	cir := xaAirLEmitInt(ci, st6)
	svr := xaAirLEmit1(
		"rsv",
		"val",
		"call.rt",
		[]any{
			[]any{alSym("imm-sym"), "rt_b_vec_ref"},
			[]any{alSym("var"), objV},
			[]any{alSym("var"), alHead(cir)},
		},
		alTail(cir),
	)
	st7 := xaAirLCloseBlk(
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), alHead(bj), []any{[]any{alSym("var"), alHead(svr)}}}},
			nil,
			nil,
		),
		alTail(svr),
	)
	resr := xaAirLFreshVal("rr_", st7)
	st8 := xaAirLOpenBlk(alHead(bj), []any{[]any{alHead(resr), "val", nil}}, nil, alTail(resr))
	return alCons(alHead(resr), st8)
}

// Return true when every byte of `s` from index `i` through `n - 1` is 7-bit ASCII (< 128).
func xaAirLSymcaseAsciiP(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if (alAt(s, i) >= 128) {
		return nil
	} else {
		return xaAirLSymcaseAsciiP(s, alWrap((i + 1)), n)
	}
}

// Sample one discriminating byte from a symbol name (`>= 0` fixed offset, `-1` last, `-2` mid, `<= -100` clamped).
func xaAirLSymcaseByteAt(s any, sel any) any {
	if (sel >= 0) {
		return alAt(s, sel)
	} else if (sel == -1) {
		return alAt(s, alWrap((alLen(s) - 1)))
	} else if (sel <= -100) {
		k := alWrap((-100 - sel))
		lst := alWrap((alLen(s) - 1))
		return alAt(s, func() any { if (k < lst) { return k }; return lst }())
	} else {
		return alAt(s, alShr(alLen(s), 1))
	}
}

// Pack symbol length and up to two sampled bytes into a compact hash pre-key.
func xaAirLSymcaseKey(s any, sel1 any, sel2 any) any {
	n := alLen(s)
	b1 := func() any { if (sel1 == nil) { return 0 }; return xaAirLSymcaseByteAt(s, sel1) }()
	b2 := func() any { if (sel2 == nil) { return 0 }; return xaAirLSymcaseByteAt(s, sel2) }()
	return alWrap((alWrap(alShl(n, 16)) + alWrap((alWrap(alShl(b1, 8)) + b2))))
}

// Combine symbol length and three sampled bytes via shifts and XOR when two bytes cannot disambiguate all keys.
func xaAirLSymcaseKey3(s any, sel1 any, sel2 any, sel3 any) any {
	n := alLen(s)
	b1 := xaAirLSymcaseByteAt(s, sel1)
	b2 := xaAirLSymcaseByteAt(s, sel2)
	b3 := xaAirLSymcaseByteAt(s, sel3)
	return (((alWrap(alShl(n, 18)) ^ alWrap(alShl(b1, 11))) ^ alWrap(alShl(b2, 5))) ^ b3)
}

// Build candidate byte-offset selectors `0..lim-1` plus `-1` (last byte) and `-2` (midpoint).
func xaAirLSymcaseCandsLoop(cur any, lim any, acc any) any {
	if (cur >= lim) {
		return reverse(alCons(-2, alCons(-1, acc)))
	} else {
		return xaAirLSymcaseCandsLoop(alWrap((cur + 1)), lim, alCons(cur, acc))
	}
}

// Build clamped byte-offset selectors `-100 - k` for offsets `k` in `cur..lim-1` to distinguish mixed-length names.
func xaAirLSymcaseClampCandsLoop(cur any, lim any, acc any) any {
	if (cur >= lim) {
		return reverse(acc)
	} else {
		return xaAirLSymcaseClampCandsLoop(alWrap((cur + 1)), lim, alCons(alWrap((-100 - cur)), acc))
	}
}

// Take at most `n` leading elements of `xs` to bound the 3-byte selector triple search.
func xaAirLSymcaseTake(xs any, n any, acc any) any {
	if ((xs == nil) || (n <= 0)) {
		return reverse(acc)
	} else {
		return xaAirLSymcaseTake(alTail(xs), alWrap((n - 1)), alCons(alHead(xs), acc))
	}
}

// Test whether a 0-, 1-, or 2-byte selector tuple assigns a unique pre-key to every symbol entry.
func xaAirLSymcasePairKeys(syms any, sel1 any, sel2 any, seen any, acc any) any {
	if (syms == nil) {
		return reverse(acc)
	} else {
		it := alHead(syms)
		k := xaAirLSymcaseKey(alHead(it), sel1, sel2)
		if alTruthy(xaSbHasP(k, seen)) {
			return nil
		} else {
			return xaAirLSymcasePairKeys(
				alTail(syms),
				sel1,
				sel2,
				xaSbPut(k, true, seen),
				alCons(alCons(k, it), acc),
			)
		}
	}
}

// Test whether a 3-byte selector triple assigns a unique pre-key to every symbol entry.
func xaAirLSymcasePairKeys3(syms any, sel1 any, sel2 any, sel3 any, seen any, acc any) any {
	if (syms == nil) {
		return reverse(acc)
	} else {
		it := alHead(syms)
		k := xaAirLSymcaseKey3(alHead(it), sel1, sel2, sel3)
		if alTruthy(xaSbHasP(k, seen)) {
			return nil
		} else {
			return xaAirLSymcasePairKeys3(
				alTail(syms),
				sel1,
				sel2,
				sel3,
				xaSbPut(k, true, seen),
				alCons(alCons(k, it), acc),
			)
		}
	}
}

// Search pairs of byte-offset selectors for a collision-free symbol pre-key.
func xaAirLSymcaseFindSels2(syms any, c1 any, rem2 any, allc any) any {
	if (c1 == nil) {
		return nil
	} else if (rem2 == nil) {
		nx := alTail(c1)
		if ((nx == nil) || (alTail(nx) == nil)) {
			return nil
		} else {
			return xaAirLSymcaseFindSels2(syms, nx, alTail(nx), allc)
		}
	} else {
		res := xaAirLSymcasePairKeys(syms, alHead(c1), alHead(rem2), nil, nil)
		if (!(res == nil)) {
			return []any{alHead(c1), alHead(rem2), res}
		} else {
			return xaAirLSymcaseFindSels2(syms, c1, alTail(rem2), allc)
		}
	}
}

// Try single byte-offset selectors first before falling back to 2-byte selector pairs.
func xaAirLSymcaseFindSels1(syms any, cands any, allc any) any {
	if (cands == nil) {
		return xaAirLSymcaseFindSels2(
			syms,
			allc,
			func() any { if pairp(allc) { return alTail(allc) }; return nil }(),
			allc,
		)
	} else {
		res := xaAirLSymcasePairKeys(syms, alHead(cands), nil, nil, nil)
		if (!(res == nil)) {
			return []any{alHead(cands), nil, res}
		} else {
			return xaAirLSymcaseFindSels1(syms, alTail(cands), allc)
		}
	}
}

// Search ordered selector triples from the candidate list for a collision-free 3-byte pre-key.
func xaAirLSymcaseFindSels3(syms any, c1 any, c2 any, c3 any) any {
	if (c1 == nil) {
		return nil
	} else if ((c2 == nil) || (alTail(c2) == nil)) {
		if (alTail(c1) == nil) {
			return nil
		} else {
			n2 := alTail(alTail(c1))
			return xaAirLSymcaseFindSels3(
				syms,
				alTail(c1),
				n2,
				func() any { if pairp(n2) { return alTail(n2) }; return nil }(),
			)
		}
	} else if (c3 == nil) {
		return xaAirLSymcaseFindSels3(syms, c1, alTail(c2), alTail(alTail(c2)))
	} else {
		r := xaAirLSymcasePairKeys3(syms, alHead(c1), alHead(c2), alHead(c3), nil, nil)
		if (!(r == nil)) {
			return []any{alHead(c1), alHead(c2), alHead(c3), r}
		} else {
			return xaAirLSymcaseFindSels3(syms, c1, c2, alTail(c3))
		}
	}
}

// Find the simplest collision-free byte-selector tuple (0, 1, 2, or 3 bytes) distinguishing all case symbols.
func xaAirLSymcaseFindSels(syms any, minlen any, maxlen any) any {
	res0 := xaAirLSymcasePairKeys(syms, nil, nil, nil, nil)
	if (!(res0 == nil)) {
		return []any{nil, nil, nil, res0}
	} else {
		lim := func() any { if (minlen < 16) { return minlen }; return 16 }()
		clim := func() any { if (maxlen < 16) { return maxlen }; return 16 }()
		cands := xaAppendFast(xaAirLSymcaseCandsLoop(0, lim, nil), xaAirLSymcaseClampCandsLoop(lim, clim, nil))
		r12 := xaAirLSymcaseFindSels1(syms, cands, cands)
		if (!(r12 == nil)) {
			return []any{alHead(r12), nth(1, r12), nil, nth(2, r12)}
		} else {
			r3 := xaAirLSymcasePairKeys3(syms, 0, -2, -1, nil, nil)
			if (!(r3 == nil)) {
				return []any{0, -2, -1, r3}
			} else {
				tc := xaAirLSymcaseTake(cands, 12, nil)
				return xaAirLSymcaseFindSels3(
					syms,
					tc,
					func() any { if pairp(tc) { return alTail(tc) }; return nil }(),
					func() any { if (pairp(tc) && pairp(alTail(tc))) { return alTail(alTail(tc)) }; return nil }(),
				)
			}
		}
	}
}

// Round a symbol count up to the next power of two (minimum `p`) for perfect-hash table sizing.
func xaAirLSymcaseNextPow2(n any, p any) any {
	if (p >= n) {
		return p
	} else {
		return xaAirLSymcaseNextPow2(n, alWrap((p * 2)))
	}
}

// Test whether `((key * mult) >> sh) & mask` maps every symbol pre-key to a distinct table slot.
func xaAirLSymcaseTrySlots(klist any, mask any, mult any, sh any, smap any) any {
	if (klist == nil) {
		return smap
	} else {
		it := alHead(klist)
		key := alHead(it)
		slot := (alShr(alWrap((key * mult)), sh) & mask)
		if alTruthy(xaSbHasP(slot, smap)) {
			return nil
		} else {
			return xaAirLSymcaseTrySlots(alTail(klist), mask, mult, sh, xaSbPut(slot, alTail(it), smap))
		}
	}
}

// Search candidate right-shift amounts for a collision-free multiplicative perfect hash.
func xaAirLSymcaseTryShifts(klist any, mask any, mult any, shifts any) any {
	if (shifts == nil) {
		return nil
	} else {
		sh := alHead(shifts)
		hit := xaAirLSymcaseTrySlots(klist, mask, mult, sh, nil)
		if (!(hit == nil)) {
			return alCons(sh, hit)
		} else {
			return xaAirLSymcaseTryShifts(klist, mask, mult, alTail(shifts))
		}
	}
}

// Search candidate hash multipliers for a collision-free slot mapping.
func xaAirLSymcaseTryMults(klist any, mask any, mults any, shifts any) any {
	if (mults == nil) {
		return nil
	} else {
		mult := alHead(mults)
		hit := xaAirLSymcaseTryShifts(klist, mask, mult, shifts)
		if (!(hit == nil)) {
			return alCons(mult, hit)
		} else {
			return xaAirLSymcaseTryMults(klist, mask, alTail(mults), shifts)
		}
	}
}

// Search candidate power-of-two table sizes (up to 256) for a minimal collision-free perfect hash.
func xaAirLSymcaseTryMs(klist any, ms any, mults any, shifts any) any {
	if (ms == nil) {
		return nil
	} else {
		m := alHead(ms)
		hit := xaAirLSymcaseTryMults(klist, alWrap((m - 1)), mults, shifts)
		if (!(hit == nil)) {
			return []any{m, alHead(hit), alHead(alTail(hit)), alTail(alTail(hit))}
		} else {
			return xaAirLSymcaseTryMs(klist, alTail(ms), mults, shifts)
		}
	}
}

// Solve an O(1) multiplicative perfect hash `(sel1 sel2 msz mult sh smap sel3)` for a symbol `case`, or nil.
func xaAirLSymcaseSolve(syms any, cnt any, minlen any, maxlen any) any {
	sels := xaAirLSymcaseFindSels(syms, minlen, maxlen)
	if (sels == nil) {
		return nil
	} else {
		sel1 := alHead(sels)
		sel2 := nth(1, sels)
		sel3 := nth(2, sels)
		klist := nth(3, sels)
		m0 := xaAirLSymcaseNextPow2(cnt, 4)
		m1 := func() any { if (alWrap((m0 * 2)) < 256) { return alWrap((m0 * 2)) }; return 256 }()
		m2 := func() any { if (alWrap((m0 * 4)) < 256) { return alWrap((m0 * 4)) }; return 256 }()
		ms := func() any {
			if (m0 > 256) {
				return nil
			} else if (m0 == 256) {
				return []any{256}
			} else if (m1 == m2) {
				return []any{m0, m1}
			} else {
				return []any{m0, m1, m2}
			}
		}()
		s1 := []any{16, 8, 0, 12, 4, 20, 24, 28, 22, 18, 14, 10, 6, 2, 26, 30, 32, 34, 36}
		h1 := xaAirLSymcaseTryMs(klist, ms, []any{1}, []any{0, 8, 16, 1, 2, 4, 12, 20})
		sol := func() any {
			if (!(h1 == nil)) {
				return h1
			} else {
				return xaAirLSymcaseTryMs(
					klist,
					ms,
					[]any{
						1103515245,
						1664525,
						2147483629,
						1597334677,
						2050157723,
						1839767929,
						134775813,
						2000000033,
						1013904223,
						48271,
					},
					s1,
				)
			}
		}()
		if (sol == nil) {
			return nil
		} else {
			return []any{sel1, sel2, alHead(sol), nth(1, sol), nth(2, sol), nth(3, sol), sel3}
		}
	}
}

// Bucket canonical symbol names by first byte and length. Reject skewed tables rather than growing a linear search.
func xaAirLSymcasePrefixSlots(syms any, mask any, slots any) any {
	if (syms == nil) {
		return slots
	} else {
		it := alHead(syms)
		s := alHead(it)
		k := (alWrap((alAt(s, 0) + alWrap(alShl(alLen(s), 2)))) & mask)
		bucket := xaSbGetVal(k, slots)
		if (pairp(bucket) && pairp(alTail(bucket)) && pairp(alTail(alTail(bucket)))) {
			return nil
		} else {
			return xaAirLSymcasePrefixSlots(alTail(syms), mask, xaSbPut(k, alCons(alTail(it), bucket), slots))
		}
	}
}

// Prefer a cheap bounded prefix dispatch on medium-sized, well-distributed cases; keep the PHF for skewed names.
func xaAirLSymcasePrefix(syms any, cnt any) any {
	if ((cnt >= 12) && (cnt <= 64)) {
		n := xaAirLSymcaseNextPow2(alWrap((cnt * 2)), 32)
		slots := xaAirLSymcasePrefixSlots(syms, alWrap((n - 1)), map[any]any{})
		if (slots == nil) {
			return nil
		} else {
			return []any{alSym("prefix"), n, slots}
		}
	} else {
		return nil
	}
}

// Classify and deduplicate one `case` clause's keys (nil, t, PHF/non-PHF symbol, fixnum, other), keeping first match.
func xaAirLCaseScanKeys(keys any, armIdx any, pst any, keptP any) any {
	if (keys == nil) {
		return alCons(keptP, pst)
	} else {
		k := alHead(keys)
		rem := alTail(keys)
		seenSym := nth(0, pst)
		seenFx := nth(1, pst)
		seenNil := nth(2, pst)
		tArm := nth(3, pst)
		pi := nth(4, pst)
		nonphf := nth(5, pst)
		fi := nth(6, pst)
		allRev := nth(7, pst)
		if (k == nil) {
			if alTruthy(seenNil) {
				return xaAirLCaseScanKeys(rem, armIdx, pst, keptP)
			} else {
				return xaAirLCaseScanKeys(
					rem,
					armIdx,
					[]any{seenSym, seenFx, true, tArm, pi, nonphf, fi, alCons([]any{nil, nil, armIdx}, allRev)},
					true,
				)
			}
		} else if (alEq(k, true) || (symbolp(k) && alEqual(stringDowncase(symbolToString(k)), "t"))) {
			if (!(tArm == nil)) {
				return xaAirLCaseScanKeys(rem, armIdx, pst, keptP)
			} else {
				return xaAirLCaseScanKeys(
					rem,
					armIdx,
					[]any{
						seenSym,
						seenFx,
						seenNil,
						armIdx,
						pi,
						nonphf,
						fi,
						alCons([]any{true, true, armIdx}, allRev),
					},
					true,
				)
			}
		} else if symbolp(k) {
			orig := symbolToString(k)
			low := stringDowncase(orig)
			if alTruthy(xaSbHasP(low, seenSym)) {
				return xaAirLCaseScanKeys(rem, armIdx, pst, keptP)
			} else {
				nsym := xaSbPut(low, true, seenSym)
				slen := alLen(low)
				if ((slen >= 1) && (slen < 256) && alTruthy(xaAirLSymcaseAsciiP(low, 0, slen))) {
					pc := nth(1, pi)
					nmin := func() any {
						if (pc == 0) {
							return slen
						} else if (slen < nth(2, pi)) {
							return slen
						} else {
							return nth(2, pi)
						}
					}()
					nmax := func() any {
						if (pc == 0) {
							return slen
						} else if (slen > nth(3, pi)) {
							return slen
						} else {
							return nth(3, pi)
						}
					}()
					npi := []any{alCons([]any{low, orig, armIdx}, nth(0, pi)), alWrap((pc + 1)), nmin, nmax}
					return xaAirLCaseScanKeys(
						rem,
						armIdx,
						[]any{
							nsym,
							seenFx,
							seenNil,
							tArm,
							npi,
							nonphf,
							fi,
							alCons([]any{alSym("phf-sym"), orig, armIdx}, allRev),
						},
						true,
					)
				} else {
					return xaAirLCaseScanKeys(
						rem,
						armIdx,
						[]any{
							nsym,
							seenFx,
							seenNil,
							tArm,
							pi,
							alCons([]any{orig, armIdx}, nonphf),
							fi,
							alCons([]any{alSym("nonphf-sym"), orig, armIdx}, allRev),
						},
						true,
					)
				}
			}
		} else if (numberp(k) && (!f64p(k)) && alTruthy(xaAirLFixnumFits(k))) {
			if alTruthy(xaSbHasP(k, seenFx)) {
				return xaAirLCaseScanKeys(rem, armIdx, pst, keptP)
			} else {
				nfx := xaSbPut(k, true, seenFx)
				fc := nth(1, fi)
				nmin := func() any {
					if (fc == 0) {
						return k
					} else if (k < nth(2, fi)) {
						return k
					} else {
						return nth(2, fi)
					}
				}()
				nmax := func() any {
					if (fc == 0) {
						return k
					} else if (k > nth(3, fi)) {
						return k
					} else {
						return nth(3, fi)
					}
				}()
				nfi := []any{alCons(alCons(k, armIdx), nth(0, fi)), alWrap((fc + 1)), nmin, nmax}
				return xaAirLCaseScanKeys(
					rem,
					armIdx,
					[]any{
						seenSym,
						nfx,
						seenNil,
						tArm,
						pi,
						nonphf,
						nfi,
						alCons([]any{alSym("fix"), k, armIdx}, allRev),
					},
					true,
				)
			}
		} else {
			return xaAirLCaseScanKeys(
				rem,
				armIdx,
				[]any{
					seenSym,
					seenFx,
					seenNil,
					tArm,
					pi,
					nonphf,
					fi,
					alCons([]any{alSym("other"), k, armIdx}, allRev),
				},
				true,
			)
		}
	}
}

// Scan `case` clauses up to the first default clause; return `(pst arms def-body)` or nil on malformed syntax.
func xaAirLCaseScanClauses(cls any, pst any, armsRev any, nextArm any) any {
	if (cls == nil) {
		return []any{pst, reverse(armsRev), nil}
	} else {
		cl := alHead(cls)
		rem := alTail(cls)
		if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
			return nil
		} else {
			hd := alHead(cl)
			body := alTail(cl)
			if alTruthy(xaAirLIsCaseDefaultP(hd)) {
				return []any{pst, reverse(armsRev), body}
			} else if (pairp(hd) && (!alTruthy(xaAirProperListP(hd)))) {
				return nil
			} else {
				keys := func() any {
					if (hd == nil) {
						return nil
					} else if pairp(hd) {
						return hd
					} else {
						return []any{hd}
					}
				}()
				if (keys == nil) {
					return xaAirLCaseScanClauses(rem, pst, armsRev, nextArm)
				} else {
					kr := xaAirLCaseScanKeys(keys, nextArm, pst, nil)
					if alTruthy(alHead(kr)) {
						return xaAirLCaseScanClauses(
							rem,
							alTail(kr),
							alCons(alCons(nextArm, body), armsRev),
							alWrap((nextArm + 1)),
						)
					} else {
						return xaAirLCaseScanClauses(rem, alTail(kr), armsRev, nextArm)
					}
				}
			}
		}
	}
}

// Keep only keys that can still match in the fallback chain after tag-partitioned symbol PHF and/or fixnum dispatch.
func xaAirLCaseFilterRem(items any, useSym any, useFx any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		it := alHead(items)
		kd := nth(0, it)
		rem := alTail(items)
		if (alEq(kd, alSym("phf-sym")) || alEq(kd, alSym("nonphf-sym"))) {
			if alTruthy(useSym) {
				return xaAirLCaseFilterRem(rem, useSym, useFx, acc)
			} else {
				return xaAirLCaseFilterRem(
					rem,
					useSym,
					useFx,
					alCons([]any{alSym("sym"), nth(1, it), nth(2, it)}, acc),
				)
			}
		} else if alEq(kd, true) {
			if alTruthy(useSym) {
				return xaAirLCaseFilterRem(rem, useSym, useFx, acc)
			} else {
				return xaAirLCaseFilterRem(rem, useSym, useFx, alCons(it, acc))
			}
		} else if alEq(kd, alSym("fix")) {
			if alTruthy(useFx) {
				return xaAirLCaseFilterRem(rem, useSym, useFx, acc)
			} else {
				return xaAirLCaseFilterRem(rem, useSym, useFx, alCons(it, acc))
			}
		} else {
			return xaAirLCaseFilterRem(rem, useSym, useFx, alCons(it, acc))
		}
	}
}

// Plan fast-path `case` lowering (symbol PHF and/or fixnum switch/BST plus remaining chain), or nil to use the linear chain.
func xaAirLCasePlan(cls any) any {
	initPst := []any{
		map[any]any{},
		map[any]any{},
		nil,
		nil,
		[]any{nil, 0, 0, 0},
		nil,
		[]any{nil, 0, 0, 0},
		nil,
	}
	sc := xaAirLCaseScanClauses(cls, initPst, nil, 0)
	if (sc == nil) {
		return nil
	} else {
		pst := nth(0, sc)
		arms := nth(1, sc)
		defBody := nth(2, sc)
		tArm := nth(3, pst)
		pi := nth(4, pst)
		phfSyms := reverse(nth(0, pi))
		phfCnt := nth(1, pi)
		phfMin := nth(2, pi)
		phfMax := nth(3, pi)
		nonphf := reverse(nth(5, pst))
		fi := nth(6, pst)
		fxItems := reverse(nth(0, fi))
		fxCnt := nth(1, fi)
		fxMin := nth(2, fi)
		fxMax := nth(3, fi)
		allItems := reverse(nth(7, pst))
		prefix := xaAirLSymcasePrefix(phfSyms, phfCnt)
		sol := func() any {
			if alTruthy(prefix) {
				return prefix
			} else if ((phfCnt >= 4) && (phfCnt <= 256)) {
				return xaAirLSymcaseSolve(phfSyms, phfCnt, phfMin, phfMax)
			} else {
				return nil
			}
		}()
		useSym := (!(sol == nil))
		useFx := (fxCnt >= 4)
		if ((!alTruthy(useSym)) && (!alTruthy(useFx))) {
			return nil
		} else {
			symSpec := func() any { if alTruthy(useSym) { return []any{sol, phfMin, phfMax, tArm, nonphf} }; return nil }()
			fxSpec := func() any { if alTruthy(useFx) { return []any{fxItems, fxCnt, fxMin, fxMax} }; return nil }()
			remItems := xaAirLCaseFilterRem(allItems, useSym, useFx, nil)
			return []any{arms, defBody, symSpec, fxSpec, remItems}
		}
	}
}

// Allocate one shared arm block per reachable `case` clause and return `(arm-blk-map arm-blks st)`.
func xaAirLCaseAllocArms(arms any, abMap any, abAcc any, st any) any {
	if (arms == nil) {
		return []any{abMap, reverse(abAcc), st}
	} else {
		a := alHead(arms)
		br := xaAirLFreshBlk("csa_", st)
		ab := alHead(br)
		return xaAirLCaseAllocArms(
			alTail(arms),
			xaSbPut(alHead(a), ab, abMap),
			alCons(alCons(ab, alTail(a)), abAcc),
			alTail(br),
		)
	}
}

// Emit AIR-L instructions loading and zero-extending one discriminating byte from symbol name `nm` (length `ln`).
func xaAirLSymcaseEmitByte(nm any, ln any, lm1Opt any, sel any, st any) any {
	if (sel >= 0) {
		rb := xaAirLEmit1(
			"csb",
			"i8",
			"l.load",
			[]any{
				[]any{alSym("imm-type"), "i8"},
				[]any{alSym("var"), nm},
				[]any{alSym("imm-i"), alWrap((14 + sel))},
			},
			st,
		)
		return xaAirLEmit1(
			"csbz",
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(rb)}},
			alTail(rb),
		)
	} else if (sel == -1) {
		ri := func() any { if (lm1Opt == nil) { return xaAirLEmit1("csi", "i64", "l.sub", []any{[]any{alSym("var"), ln}, []any{alSym("imm-i"), 1}}, st) }; return alCons(lm1Opt, st) }()
		rb := xaAirLEmit1(
			"csb",
			"i8",
			"l.loadx",
			[]any{
				[]any{alSym("imm-type"), "i8"},
				[]any{alSym("var"), nm},
				[]any{alSym("var"), alHead(ri)},
				[]any{alSym("imm-i"), 1},
				[]any{alSym("imm-i"), 14},
			},
			alTail(ri),
		)
		return xaAirLEmit1(
			"csbz",
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(rb)}},
			alTail(rb),
		)
	} else if (sel <= -100) {
		k := alWrap((-100 - sel))
		rl := func() any { if (lm1Opt == nil) { return xaAirLEmit1("csl", "i64", "l.sub", []any{[]any{alSym("var"), ln}, []any{alSym("imm-i"), 1}}, st) }; return alCons(lm1Opt, st) }()
		rc := xaAirLEmit1(
			"csc",
			"b1",
			"l.ult",
			[]any{[]any{alSym("var"), alHead(rl)}, []any{alSym("imm-i"), k}},
			alTail(rl),
		)
		ri := xaAirLEmit1(
			"csi",
			"i64",
			"l.select",
			[]any{
				[]any{alSym("var"), alHead(rc)},
				[]any{alSym("var"), alHead(rl)},
				[]any{alSym("imm-i"), k},
			},
			alTail(rc),
		)
		rb := xaAirLEmit1(
			"csb",
			"i8",
			"l.loadx",
			[]any{
				[]any{alSym("imm-type"), "i8"},
				[]any{alSym("var"), nm},
				[]any{alSym("var"), alHead(ri)},
				[]any{alSym("imm-i"), 1},
				[]any{alSym("imm-i"), 14},
			},
			alTail(ri),
		)
		return xaAirLEmit1(
			"csbz",
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(rb)}},
			alTail(rb),
		)
	} else {
		ri := xaAirLEmit1("csi", "i64", "l.shr", []any{[]any{alSym("var"), ln}, []any{alSym("imm-i"), 1}}, st)
		rb := xaAirLEmit1(
			"csb",
			"i8",
			"l.loadx",
			[]any{
				[]any{alSym("imm-type"), "i8"},
				[]any{alSym("var"), nm},
				[]any{alSym("var"), alHead(ri)},
				[]any{alSym("imm-i"), 1},
				[]any{alSym("imm-i"), 14},
			},
			alTail(ri),
		)
		return xaAirLEmit1(
			"csbz",
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(rb)}},
			alTail(rb),
		)
	}
}

// Emit AIR-L instructions computing the packed length+bytes hash pre-key matching `xa-air-l-symcase-key`/`key3`.
func xaAirLSymcaseEmitKey(nm any, ln any, lm1Opt any, sel1 any, sel2 any, sel3 any, st any) any {
	if (!(sel3 == nil)) {
		k0 := xaAirLEmit1(
			"csk",
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), ln}, []any{alSym("imm-i"), 18}},
			st,
		)
		b1 := xaAirLSymcaseEmitByte(nm, ln, lm1Opt, sel1, alTail(k0))
		s1 := xaAirLEmit1(
			"css",
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(b1)}, []any{alSym("imm-i"), 11}},
			alTail(b1),
		)
		k1 := xaAirLEmit1(
			"csk",
			"i64",
			"l.xor",
			[]any{[]any{alSym("var"), alHead(k0)}, []any{alSym("var"), alHead(s1)}},
			alTail(s1),
		)
		b2 := xaAirLSymcaseEmitByte(nm, ln, lm1Opt, sel2, alTail(k1))
		s2 := xaAirLEmit1(
			"css",
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(b2)}, []any{alSym("imm-i"), 5}},
			alTail(b2),
		)
		k2 := xaAirLEmit1(
			"csk",
			"i64",
			"l.xor",
			[]any{[]any{alSym("var"), alHead(k1)}, []any{alSym("var"), alHead(s2)}},
			alTail(s2),
		)
		b3 := xaAirLSymcaseEmitByte(nm, ln, lm1Opt, sel3, alTail(k2))
		return xaAirLEmit1(
			"csk",
			"i64",
			"l.xor",
			[]any{[]any{alSym("var"), alHead(k2)}, []any{alSym("var"), alHead(b3)}},
			alTail(b3),
		)
	} else {
		k0 := xaAirLEmit1(
			"csk",
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), ln}, []any{alSym("imm-i"), 16}},
			st,
		)
		k1 := func() any {
			if (sel1 == nil) {
				return k0
			} else {
				b1 := xaAirLSymcaseEmitByte(nm, ln, lm1Opt, sel1, alTail(k0))
				s1 := xaAirLEmit1(
					"css",
					"i64",
					"l.shl",
					[]any{[]any{alSym("var"), alHead(b1)}, []any{alSym("imm-i"), 8}},
					alTail(b1),
				)
				return xaAirLEmit1(
					"csk",
					"i64",
					"l.or",
					[]any{[]any{alSym("var"), alHead(k0)}, []any{alSym("var"), alHead(s1)}},
					alTail(s1),
				)
			}
		}()
		if (sel2 == nil) {
			return k1
		} else {
			b2 := xaAirLSymcaseEmitByte(nm, ln, lm1Opt, sel2, alTail(k1))
			return xaAirLEmit1(
				"csk",
				"i64",
				"l.or",
				[]any{[]any{alSym("var"), alHead(k1)}, []any{alSym("var"), alHead(b2)}},
				alTail(b2),
			)
		}
	}
}

// Build dense `sw-arm` entries for all `0..lim-1` PHF slots, allocating a verification block for each occupied slot.
func xaAirLSymcaseBuildSlots(idx any, lim any, smap any, abMap any, missB any, margs any, swAcc any, sbAcc any, st any) any {
	if (idx >= lim) {
		return []any{reverse(swAcc), reverse(sbAcc), st}
	} else {
		hit := xaSbGetVal(idx, smap)
		if (hit == nil) {
			return xaAirLSymcaseBuildSlots(
				alWrap((idx + 1)),
				lim,
				smap,
				abMap,
				missB,
				margs,
				alCons([]any{alSym("sw-arm"), idx, []any{alSym("blk-ref"), missB, margs}}, swAcc),
				sbAcc,
				st,
			)
		} else {
			br := xaAirLFreshBlk("css_", st)
			sb := alHead(br)
			ab := xaSbGetVal(nth(2, hit), abMap)
			return xaAirLSymcaseBuildSlots(
				alWrap((idx + 1)),
				lim,
				smap,
				abMap,
				missB,
				margs,
				alCons([]any{alSym("sw-arm"), idx, []any{alSym("blk-ref"), sb, margs}}, swAcc),
				alCons([]any{sb, nth(1, hit), ab}, sbAcc),
				alTail(br),
			)
		}
	}
}

// Emit exact `h.eq` symbol verification blocks for every occupied PHF slot.
func xaAirLSymcaseEmitSlotBlks(sblks any, subj any, missB any, st any) any {
	if (sblks == nil) {
		return st
	} else {
		it := alHead(sblks)
		sb := nth(0, it)
		orig := nth(1, it)
		ab := nth(2, it)
		st1 := xaAirLOpenBlkMut(sb, nil, nil, st)
		sr := xaAirLEmitSym(orig, st1)
		er := xaAirLEmit1(
			"cse",
			"b1",
			"h.eq",
			[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(sr)}},
			alTail(sr),
		)
		st2 := xaAirLCloseBlk(xaAirLBrTerm(alHead(er), ab, missB, alTail(er)), alTail(er))
		return xaAirLSymcaseEmitSlotBlks(alTail(sblks), subj, missB, st2)
	}
}

// Emit the linear `h.eq` tail chain for excluded non-PHF symbol keys (empty, >= 256 bytes, or non-ASCII).
func xaAirLSymcaseEmitNonphf(items any, subj any, abMap any, defB any, st any) any {
	it := alHead(items)
	rem := alTail(items)
	ab := xaSbGetVal(nth(1, it), abMap)
	sr := xaAirLEmitSym(nth(0, it), st)
	er := xaAirLEmit1(
		"csne",
		"b1",
		"h.eq",
		[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(sr)}},
		alTail(sr),
	)
	if (rem == nil) {
		return xaAirLCloseBlk(xaAirLBrTerm(alHead(er), ab, defB, alTail(er)), alTail(er))
	} else {
		br := xaAirLFreshBlk("csnt_", alTail(er))
		nb := alHead(br)
		__th_1 := br
		__th_2 := alTail(__th_1)
		__th_3 := xaAirLCloseBlk(xaAirLBrTerm(alHead(er), ab, nb, alTail(br)), __th_2)
		__th_4 := xaAirLOpenBlkMut(nb, nil, nil, __th_3)
		return xaAirLSymcaseEmitNonphf(rem, subj, abMap, defB, __th_4)
	}
}

// Build a dense switch with one exact-match chain per nonempty bucket; misses keep the non-PHF fallback.
func xaAirLSymcasePrefixArms(idx any, n any, slots any, missB any, margs any, arms any, checks any, st any) any {
	if (idx >= n) {
		return []any{reverse(arms), checks, st}
	} else {
		bucket := xaSbGetVal(idx, slots)
		b := func() any { if (bucket == nil) { return alCons(missB, st) }; return xaAirLFreshBlk("csp_", st) }()
		return xaAirLSymcasePrefixArms(
			alWrap((idx + 1)),
			n,
			slots,
			missB,
			margs,
			alCons([]any{alSym("sw-arm"), idx, []any{alSym("blk-ref"), alHead(b), margs}}, arms),
			func() any { if (bucket == nil) { return checks }; return alCons(alCons(alHead(b), bucket), checks) }(),
			alTail(b),
		)
	}
}

// Compare the interned symbol, not just the hash, so an unlisted name can never select a case body.
func xaAirLSymcasePrefixChecks(checks any, subj any, abMap any, missB any, st any) any {
	if (checks == nil) {
		return st
	} else {
		entry := alHead(checks)
		__th_1 := st
		__th_2 := xaAirLOpenBlkMut(alHead(entry), nil, nil, __th_1)
		__th_3 := xaAirLSymcaseEmitNonphf(reverse(alTail(entry)), subj, abMap, missB, __th_2)
		return xaAirLSymcasePrefixChecks(alTail(checks), subj, abMap, missB, __th_3)
	}
}

// Dispatch on a canonical name's first byte and length. Even an empty name has a NUL byte at offset zero.
func xaAirLSymcaseEmitPrefix(nm any, ln any, subj any, sol any, abMap any, missB any, st any) any {
	n := nth(1, sol)
	br := xaAirLSymcaseEmitByte(nm, ln, nil, 0, st)
	lr := xaAirLEmit1(
		"cspl",
		"i64",
		"l.shl",
		[]any{[]any{alSym("var"), ln}, []any{alSym("imm-i"), 2}},
		alTail(br),
	)
	kr := xaAirLEmit1(
		"cspk",
		"i64",
		"l.add",
		[]any{[]any{alSym("var"), alHead(br)}, []any{alSym("var"), alHead(lr)}},
		alTail(lr),
	)
	sr := xaAirLEmit1(
		"csps",
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(kr)}, []any{alSym("imm-i"), alWrap((n - 1))}},
		alTail(kr),
	)
	margs := xaAirLMutBlkArgs(alTail(sr))
	ar := xaAirLSymcasePrefixArms(0, n, nth(2, sol), missB, margs, nil, nil, alTail(sr))
	sw := xaAirMkTerm(
		"switch",
		alCons([]any{alSym("var"), alHead(sr)}, xaAppendFast(nth(0, ar), []any{[]any{alSym("blk-ref"), missB, margs}})),
		nil,
		nil,
	)
	st1 := xaAirLCloseBlk(sw, nth(2, ar))
	return xaAirLSymcasePrefixChecks(nth(1, ar), subj, abMap, missB, st1)
}

// Emit the O(1) symbol dispatch subgraph and check its candidate names by identity.
func xaAirLSymcaseEmit(symB any, subj any, symSpec any, abMap any, defB any, st any) any {
	sol := nth(0, symSpec)
	tArm := nth(3, symSpec)
	nonphf := nth(4, symSpec)
	mr := func() any { if (nonphf == nil) { return alCons(defB, st) }; return xaAirLFreshBlk("csnp_", st) }()
	missB := alHead(mr)
	st0 := xaAirLOpenBlkMut(symB, nil, nil, alTail(mr))
	st1 := func() any {
		if (tArm == nil) {
			return st0
		} else {
			tab := xaSbGetVal(tArm, abMap)
			tv := xaAirLEmitT(st0)
			te := xaAirLEmit1(
				"cst",
				"b1",
				"h.eq",
				[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(tv)}},
				alTail(tv),
			)
			bp := xaAirLFreshBlk("csph_", alTail(te))
			__th_1 := bp
			__th_2 := alTail(__th_1)
			__th_3 := xaAirLCloseBlk(xaAirLBrTerm(alHead(te), tab, alHead(bp), alTail(bp)), __th_2)
			return xaAirLOpenBlkMut(alHead(bp), nil, nil, __th_3)
		}
	}()
	subjr := xaAirLEmit1(
		"cssr",
		"val",
		"h.refine",
		[]any{[]any{alSym("var"), subj}, []any{alSym("imm-fact"), []any{"kind", "symbol"}}},
		st1,
	)
	nmr := xaAirLEmit1(
		"csnm",
		"val",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "val"},
			[]any{alSym("var"), alHead(subjr)},
			[]any{alSym("imm-i"), 5},
		},
		alTail(subjr),
	)
	nm := alHead(nmr)
	lnr := xaAirLEmit1(
		"csln",
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), nm}, []any{alSym("imm-i"), 6}},
		alTail(nmr),
	)
	ln := alHead(lnr)
	st2 := func() any { if alEq(alHead(sol), alSym("prefix")) { return xaAirLSymcaseEmitPrefix(nm, ln, subj, sol, abMap, missB, alTail(lnr)) }; return xaAirLSymcaseEmitPhf(nm, ln, subj, symSpec, abMap, missB, alTail(lnr)) }()
	if (nonphf == nil) {
		return st2
	} else {
		return xaAirLSymcaseEmitNonphf(nonphf, subj, abMap, defB, xaAirLOpenBlkMut(missB, nil, nil, st2))
	}
}

// Emit the multiplicative PHF when the bounded prefix buckets are unsuitable.
func xaAirLSymcaseEmitPhf(nm any, ln any, subj any, symSpec any, abMap any, missB any, st any) any {
	sol := nth(0, symSpec)
	minlen := nth(1, symSpec)
	maxlen := nth(2, symSpec)
	sel1 := nth(0, sol)
	sel2 := nth(1, sol)
	msz := nth(2, sol)
	mult := nth(3, sol)
	sh := nth(4, sol)
	smap := nth(5, sol)
	sel3 := nth(6, sol)
	lres := func() any {
		if (minlen == maxlen) {
			r := xaAirLEmit1(
				"cslk",
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), ln}, []any{alSym("imm-i"), minlen}},
				st,
			)
			return []any{nil, alHead(r), alTail(r)}
		} else {
			dr := xaAirLEmit1(
				"csld",
				"i64",
				"l.sub",
				[]any{[]any{alSym("var"), ln}, []any{alSym("imm-i"), minlen}},
				st,
			)
			r := xaAirLEmit1(
				"cslk",
				"b1",
				"l.ule",
				[]any{[]any{alSym("var"), alHead(dr)}, []any{alSym("imm-i"), alWrap((maxlen - minlen))}},
				alTail(dr),
			)
			return []any{func() any { if (minlen == 1) { return alHead(dr) }; return nil }(), alHead(r), alTail(r)}
		}
	}()
	lm1Opt := nth(0, lres)
	lokV := nth(1, lres)
	bh := xaAirLFreshBlk("csh_", nth(2, lres))
	st2 := func() any {
		__th_1 := bh
		__th_2 := alTail(__th_1)
		__th_3 := xaAirLCloseBlk(xaAirLBrTerm(lokV, alHead(bh), missB, alTail(bh)), __th_2)
		return xaAirLOpenBlkMut(alHead(bh), nil, nil, __th_3)
	}()
	sr := func() any {
		if ((sel1 == nil) && (sel2 == nil) && (sel3 == nil) && (mult == 1) && (sh == 16)) {
			return alCons(ln, st2)
		} else {
			kr := xaAirLSymcaseEmitKey(nm, ln, lm1Opt, sel1, sel2, sel3, st2)
			pr := func() any {
				if (mult == 1) {
					return kr
				} else {
					return xaAirLEmit1(
						"csm",
						"i64",
						"l.mul",
						[]any{[]any{alSym("var"), alHead(kr)}, []any{alSym("imm-i"), mult}},
						alTail(kr),
					)
				}
			}()
			if (sh == 0) {
				return pr
			} else {
				return xaAirLEmit1(
					"csh",
					"i64",
					"l.shr",
					[]any{[]any{alSym("var"), alHead(pr)}, []any{alSym("imm-i"), sh}},
					alTail(pr),
				)
			}
		}
	}()
	slr := xaAirLEmit1(
		"cssl",
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(sr)}, []any{alSym("imm-i"), alWrap((msz - 1))}},
		alTail(sr),
	)
	margs := xaAirLMutBlkArgs(alTail(slr))
	slb := xaAirLSymcaseBuildSlots(0, msz, smap, abMap, missB, margs, nil, nil, alTail(slr))
	swArms := nth(0, slb)
	sblks := nth(1, slb)
	swTerm := xaAirMkTerm(
		"switch",
		alCons([]any{alSym("var"), alHead(slr)}, xaAppendFast(swArms, []any{[]any{alSym("blk-ref"), missB, margs}})),
		nil,
		nil,
	)
	st3 := xaAirLCloseBlk(swTerm, nth(2, slb))
	return xaAirLSymcaseEmitSlotBlks(sblks, subj, missB, st3)
}

// Wrap each `(key . arm-idx)` pair into a singleton sorted run for bottom-up tail-recursive merge sort.
func xaAirLCaseFxRuns(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaAirLCaseFxRuns(alTail(xs), alCons([]any{alHead(xs)}, acc))
	}
}

// Merge two sorted lists of `(key . arm-idx)` pairs by ascending fixnum key.
func xaAirLCaseFxMerge(a any, b any, acc any) any {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if (alHead(alHead(a)) < alHead(alHead(b))) {
		return xaAirLCaseFxMerge(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaAirLCaseFxMerge(a, alTail(b), alCons(alHead(b), acc))
	}
}

// Perform one pairwise merge pass over a list of sorted fixnum-key runs.
func xaAirLCaseFxMergePass(runs any, acc any) any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaAirLCaseFxMergePass(
			alTail(alTail(runs)),
			alCons(xaAirLCaseFxMerge(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Sort `(key . arm-idx)` runs to a single ascending list using bottom-up merge sort.
func xaAirLCaseFxSortLoop(runs any) any {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaAirLCaseFxSortLoop(xaAirLCaseFxMergePass(runs, nil))
	}
}

// Build `sw-arm` operands mapping each fixnum `(key . arm-idx)` entry to its shared arm block.
func xaAirLCaseFxMkArms(items any, abMap any, margs any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		it := alHead(items)
		ab := xaSbGetVal(alTail(it), abMap)
		return xaAirLCaseFxMkArms(
			alTail(items),
			abMap,
			margs,
			alCons([]any{alSym("sw-arm"), alHead(it), []any{alSym("blk-ref"), ab, margs}}, acc),
		)
	}
}

// Emit a balanced binary search tree of `l.lt`/`l.eq` compares over sorted vector `arr` using an explicit worklist.
func xaAirLCaseFxEmitBst(work any, arr any, kv any, abMap any, defB any, st any) any {
	if (work == nil) {
		return st
	} else {
		item := alHead(work)
		rem := alTail(work)
		blk := nth(0, item)
		lo := nth(1, item)
		hi := nth(2, item)
		openP := nth(3, item)
		n := alWrap((hi - lo))
		st0 := func() any { if alTruthy(openP) { return st }; return xaAirLOpenBlkMut(blk, nil, nil, st) }()
		if (n == 1) {
			e0 := alVecRef(arr, lo)
			ab0 := xaSbGetVal(alTail(e0), abMap)
			cr := xaAirLEmit1(
				"csbe",
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), kv}, []any{alSym("imm-i"), alHead(e0)}},
				st0,
			)
			st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(cr), ab0, defB, alTail(cr)), alTail(cr))
			return xaAirLCaseFxEmitBst(rem, arr, kv, abMap, defB, st1)
		} else if (n == 2) {
			e0 := alVecRef(arr, lo)
			ab0 := xaSbGetVal(alTail(e0), abMap)
			br1 := xaAirLFreshBlk("csb_", st0)
			cr := xaAirLEmit1(
				"csbe",
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), kv}, []any{alSym("imm-i"), alHead(e0)}},
				alTail(br1),
			)
			st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(cr), ab0, alHead(br1), alTail(cr)), alTail(cr))
			return xaAirLCaseFxEmitBst(
				alCons([]any{alHead(br1), alWrap((lo + 1)), hi, nil}, rem),
				arr,
				kv,
				abMap,
				defB,
				st1,
			)
		} else {
			mid := alWrap((lo + alShr(n, 1)))
			piv := alHead(alVecRef(arr, mid))
			brl := xaAirLFreshBlk("csbl_", st0)
			brr := xaAirLFreshBlk("csbr_", alTail(brl))
			cr := xaAirLEmit1(
				"csbl",
				"b1",
				"l.lt",
				[]any{[]any{alSym("var"), kv}, []any{alSym("imm-i"), piv}},
				alTail(brr),
			)
			st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(cr), alHead(brl), alHead(brr), alTail(cr)), alTail(cr))
			return xaAirLCaseFxEmitBst(
				alCons([]any{alHead(brl), lo, mid, nil}, alCons([]any{alHead(brr), mid, hi, nil}, rem)),
				arr,
				kv,
				abMap,
				defB,
				st1,
			)
		}
	}
}

// Emit fixnum `case` dispatch inside `int-b`: unbox `k`, then emit a dense/small `switch` or O(log n) balanced BST.
func xaAirLCaseFxEmit(intB any, subj any, bitsOpt any, fxSpec any, abMap any, defB any, st any) any {
	fxItems := nth(0, fxSpec)
	fxCnt := nth(1, fxSpec)
	fxMin := nth(2, fxSpec)
	fxMax := nth(3, fxSpec)
	span := ((fxMax - fxMin) + 1)
	denseP := ((span > 0) && (span <= 256) && (span <= (alWrap((2 * fxCnt)) + 8)))
	st0 := xaAirLOpenBlkMut(intB, nil, nil, st)
	wr := func() any { if (bitsOpt == nil) { return xaAirLEmit1("sww", "i64", "l.val.bits", []any{[]any{alSym("var"), subj}}, st0) }; return alCons(bitsOpt, st0) }()
	kr := xaAirLEmit1(
		"swk",
		"i64",
		"l.sar",
		[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 3}},
		alTail(wr),
	)
	if (alTruthy(denseP) || (fxCnt < 8)) {
		margs := xaAirLMutBlkArgs(alTail(kr))
		swArms := xaAirLCaseFxMkArms(fxItems, abMap, margs, nil)
		swTerm := xaAirMkTerm(
			"switch",
			alCons([]any{alSym("var"), alHead(kr)}, xaAppendFast(swArms, []any{[]any{alSym("blk-ref"), defB, margs}})),
			nil,
			nil,
		)
		return xaAirLCloseBlk(swTerm, alTail(kr))
	} else {
		sorted := xaAirLCaseFxSortLoop(xaAirLCaseFxRuns(fxItems, nil))
		arr := xaAirListToVec(sorted)
		return xaAirLCaseFxEmitBst(
			[]any{[]any{intB, 0, fxCnt, true}},
			arr,
			alHead(kr),
			abMap,
			defB,
			alTail(kr),
		)
	}
}

// Emit one condition check (`h.null?`, `h.eq`, or `h.equal`) for a fallback-chain `case` key item.
func xaAirLCaseEmitRemTest(it any, subj any, st any) any {
	kd := nth(0, it)
	k := nth(1, it)
	if alEq(kd, nil) {
		return xaAirLEmit1("c", "b1", "h.null?", []any{[]any{alSym("var"), subj}}, st)
	} else if alEq(kd, true) {
		r0 := xaAirLEmitT(st)
		return xaAirLEmit1(
			"c",
			"b1",
			"h.eq",
			[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(r0)}},
			alTail(r0),
		)
	} else if alEq(kd, alSym("sym")) {
		r0 := xaAirLEmitSym(k, st)
		return xaAirLEmit1(
			"c",
			"b1",
			"h.eq",
			[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(r0)}},
			alTail(r0),
		)
	} else if alEq(kd, alSym("fix")) {
		r0 := xaAirLEmitInt(k, st)
		return xaAirLEmit1(
			"c",
			"b1",
			"h.eq",
			[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(r0)}},
			alTail(r0),
		)
	} else {
		r0 := xaAirLQuoteEval(k, st)
		return xaAirLEmit1(
			"c",
			"b1",
			"h.equal",
			[]any{[]any{alSym("var"), subj}, []any{alSym("var"), alHead(r0)}},
			alTail(r0),
		)
	}
}

// Emit the remaining linear chain over keys not handled by symbol PHF or fixnum dispatch, falling through to `def-b`.
func xaAirLCaseEmitRemChain(items any, subj any, abMap any, defB any, st any) any {
	it := alHead(items)
	rem := alTail(items)
	ab := xaSbGetVal(nth(2, it), abMap)
	cr := xaAirLCaseEmitRemTest(it, subj, st)
	if (rem == nil) {
		return xaAirLCloseBlk(xaAirLBrTerm(alHead(cr), ab, defB, alTail(cr)), alTail(cr))
	} else {
		br := xaAirLFreshBlk("csr_", alTail(cr))
		nb := alHead(br)
		__th_1 := br
		__th_2 := alTail(__th_1)
		__th_3 := xaAirLCloseBlk(xaAirLBrTerm(alHead(cr), ab, nb, alTail(br)), __th_2)
		__th_4 := xaAirLOpenBlkMut(nb, nil, nil, __th_3)
		return xaAirLCaseEmitRemChain(rem, subj, abMap, defB, __th_4)
	}
}

// Lower each fast-path `case` arm block sequentially, finishing with the default block once all arms are emitted.
func xaAirLStepSwArm(armBlks any, defB any, defBody any, env any, inTail any, wantMv any, jblk any, jcnt any, kstk any, st any) any {
	if (armBlks == nil) {
		st1 := xaAirLOpenBlkMut(defB, nil, nil, st)
		if (defBody == nil) {
			nr := xaAirLEmitNil(st1)
			return xaAirLReturn(
				[]any{alSym("ok"), alHead(nr)},
				inTail,
				wantMv,
				alCons([]any{alSym("cond-def-end"), inTail, wantMv, jblk, jcnt}, kstk),
				alTail(nr),
			)
		} else {
			return xaAirLEvalSeq(
				defBody,
				env,
				inTail,
				wantMv,
				alCons([]any{alSym("cond-def-end"), inTail, wantMv, jblk, jcnt}, kstk),
				st1,
			)
		}
	} else {
		arm := alHead(armBlks)
		ab := alHead(arm)
		body := alTail(arm)
		rem := alTail(armBlks)
		st1 := xaAirLOpenBlkMut(ab, nil, nil, st)
		if (body == nil) {
			nr := xaAirLEmitNil(st1)
			return xaAirLReturn(
				[]any{alSym("ok"), alHead(nr)},
				inTail,
				wantMv,
				alCons([]any{alSym("switch-after-arm"), rem, defB, defBody, env, inTail, wantMv, jblk, jcnt}, kstk),
				alTail(nr),
			)
		} else {
			return xaAirLEvalSeq(
				body,
				env,
				inTail,
				wantMv,
				alCons([]any{alSym("switch-after-arm"), rem, defB, defBody, env, inTail, wantMv, jblk, jcnt}, kstk),
				st1,
			)
		}
	}
}

// Lower a planned fast-path `case`: partition by scrutinee tag into symbol PHF, fixnum switch/BST, and remaining chain.
func xaAirLEmitCasePlan(subj any, plan any, env any, inTail any, wantMv any, kstk any, st any) any {
	arms := nth(0, plan)
	defBody := nth(1, plan)
	symSpec := nth(2, plan)
	fxSpec := nth(3, plan)
	remItems := nth(4, plan)
	hasSym := (!(symSpec == nil))
	hasFx := (!(fxSpec == nil))
	hasRem := (!(remItems == nil))
	ar := xaAirLCaseAllocArms(arms, map[any]any{}, nil, st)
	abMap := nth(0, ar)
	armBlks := nth(1, ar)
	brd := xaAirLFreshBlk("csd_", nth(2, ar))
	defB := alHead(brd)
	brj := xaAirLFreshBlk("csj_", alTail(brd))
	jblk := alHead(brj)
	brn := func() any { if alTruthy(hasRem) { return xaAirLFreshBlk("csn_", alTail(brj)) }; return alCons(defB, alTail(brj)) }()
	nextB := alHead(brn)
	brs := func() any { if alTruthy(hasSym) { return xaAirLFreshBlk("cssy_", alTail(brn)) }; return alCons(nil, alTail(brn)) }()
	symB := alHead(brs)
	bri := func() any { if alTruthy(hasFx) { return xaAirLFreshBlk("csi_", alTail(brs)) }; return alCons(nil, alTail(brs)) }()
	intB := alHead(bri)
	st1 := alTail(bri)
	st2 := func() any {
		if (alTruthy(hasSym) && alTruthy(hasFx)) {
			brc := xaAirLFreshBlk("csci_", st1)
			chkB := alHead(brc)
			wr := xaAirLEmit1("csw", "i64", "l.val.bits", []any{[]any{alSym("var"), subj}}, alTail(brc))
			tgr := xaAirLEmit1(
				"cstg",
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
				alTail(wr),
			)
			iss := xaAirLEmit1(
				"cssm",
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 3}},
				alTail(tgr),
			)
			sa := xaAirLCloseBlk(xaAirLBrTerm(alHead(iss), symB, chkB, alTail(iss)), alTail(iss))
			sb := xaAirLSymcaseEmit(symB, subj, symSpec, abMap, defB, sa)
			sc := xaAirLOpenBlkMut(chkB, nil, nil, sb)
			isf := xaAirLEmit1(
				"csfx",
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 0}},
				sc,
			)
			sd := xaAirLCloseBlk(xaAirLBrTerm(alHead(isf), intB, nextB, alTail(isf)), alTail(isf))
			return xaAirLCaseFxEmit(intB, subj, alHead(wr), fxSpec, abMap, defB, sd)
		} else if alTruthy(hasSym) {
			iss := xaAirLEmit1(
				"cssm",
				"b1",
				"h.is",
				[]any{[]any{alSym("imm-kind"), "symbol"}, []any{alSym("var"), subj}},
				st1,
			)
			sa := xaAirLCloseBlk(xaAirLBrTerm(alHead(iss), symB, nextB, alTail(iss)), alTail(iss))
			return xaAirLSymcaseEmit(symB, subj, symSpec, abMap, defB, sa)
		} else {
			isf := xaAirLEmit1(
				"csfx",
				"b1",
				"h.is",
				[]any{[]any{alSym("imm-kind"), "fix"}, []any{alSym("var"), subj}},
				st1,
			)
			sa := xaAirLCloseBlk(xaAirLBrTerm(alHead(isf), intB, nextB, alTail(isf)), alTail(isf))
			return xaAirLCaseFxEmit(intB, subj, nil, fxSpec, abMap, defB, sa)
		}
	}()
	st3 := func() any { if alTruthy(hasRem) { return xaAirLCaseEmitRemChain(remItems, subj, abMap, defB, xaAirLOpenBlkMut(nextB, nil, nil, st2)) }; return st2 }()
	return xaAirLStepSwArm(armBlks, defB, defBody, env, inTail, wantMv, jblk, 0, kstk, st3)
}

// True when leading byte `c0` can begin a special form dispatched by `xa-air-l-eval-call`.
func xaAirLSpecialC0P(c0 any) any {
	return ((c0 == 45) || ((c0 >= 95) && (c0 <= 119) && ((alShr(26174493, alWrap((c0 - 95))) & 1) == 1)))
}

// Rewrite a closure call with more than 1030 arguments (past the register + 1024-qword call ABI) into
// `(apply f (list a...))`, spelled with the shadow-proof `__xa_b_` builtin aliases.
func xaAirLWideCallForm(fexpr any, args any) any {
	return []any{alSym("__xa_b_apply"), fexpr, alCons(alSym("__xa_b_list"), args)}
}

// Lower list expressions, sending special forms and ordinary calls through separate dispatchers.
func xaAirLEvalCall(expr any, env any, inTail any, wantMv any, kstk any, st any) any {
	if (!alTruthy(xaAirProperListP(expr))) {
		return xaAirLCont([]any{alSym("err"), "air-lower: improper list in call"}, kstk, st)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (!symbolp(hd)) {
			if (xaListLen(args) > 1030) {
				return xaAirLEval(xaAirLWideCallForm(hd, args), env, inTail, wantMv, kstk, st)
			} else {
				return xaAirLEvalArgs(alCons(hd, args), env, alSym("call-clo"), []any{inTail, wantMv}, kstk, st)
			}
		} else {
			hn := symbolToString(hd)
			argc := xaListLen(args)
			fnSigs := xaAirLStFnsigs(st)
			c0 := func() any { if (alLen(hn) > 0) { return alAt(hn, 0) }; return 0 }()
			if alTruthy(xaAirLSpecialC0P(c0)) {
				return xaAirLEvalCallLiteral(expr, hd, hn, argc, c0, args, env, fnSigs, inTail, wantMv, kstk, st)
			} else {
				return xaAirLEvalCallPlanned(hd, hn, argc, args, env, fnSigs, inTail, wantMv, kstk, st)
			}
		}
	}
}

// Lower literals, lambdas and internal forms before dispatching surface control forms.
func xaAirLEvalCallLiteral(expr any, hd any, hn any, argc any, c0 any, args any, env any, fnSigs any, inTail any, wantMv any, kstk any, st any) any {
	if alEqual(hn, "quote") {
		if (!(argc == 1)) {
			return xaAirLCont([]any{alSym("err"), "air-lower: quote expects 1 arg"}, kstk, st)
		} else {
			qr := xaAirLQuoteEval(alHead(args), st)
			return xaAirLReturn([]any{alSym("ok"), alHead(qr)}, inTail, wantMv, kstk, alTail(qr))
		}
	} else if ((c0 == 95) && alEqual(hn, "__xa_vec_lit")) {
		r := xaAirLEmitVecDataSrc(expr, xaAirListToVec(args), st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
	} else if ((c0 == 95) && alEqual(hn, "__xa_ffi_cb")) {
		return xaAirLLowerFfiCb(expr, inTail, wantMv, kstk, st)
	} else if ((c0 == 95) && alEqual(hn, "__xa_uniq")) {
		if (argc < 2) {
			return xaAirLCont([]any{alSym("err"), "air-lower: malformed __xa_uniq"}, kstk, st)
		} else if (alTruthy(inTail) || (!(alEqual(wantMv, 1))) || (!stringp(alHead(args)))) {
			return xaAirLEval(nth(1, args), env, inTail, wantMv, kstk, st)
		} else {
			return xaAirLEval(nth(1, args), env, nil, 1, alCons([]any{alSym("uniq-mark"), alHead(args)}, kstk), st)
		}
	} else if alEqual(hn, "lambda") {
		if (argc < 2) {
			return xaAirLCont([]any{alSym("err"), "air-lower: lambda requires params and body"}, kstk, st)
		} else {
			lr := xaAirLLowerLambda(alHead(args), alTail(args), env, st)
			if alTruthy(xaAirErrP(alHead(lr))) {
				return xaAirLCont([]any{alSym("err"), alTail(alHead(lr))}, kstk, alTail(lr))
			} else {
				return xaAirLReturn([]any{alSym("ok"), alTail(alHead(lr))}, inTail, wantMv, kstk, alTail(lr))
			}
		}
	} else if ((c0 == 95) && alEqual(hn, "__xa_while")) {
		if (argc < 1) {
			return xaAirLCont([]any{alSym("err"), "air-lower: __xa_while requires condition"}, kstk, st)
		} else {
			brh := xaAirLFreshBlk("wh_", st)
			hdrB := alHead(brh)
			brb := xaAirLFreshBlk("wb_", alTail(brh))
			bodyB := alHead(brb)
			brx := xaAirLFreshBlk("wx_", alTail(brb))
			exitB := alHead(brx)
			st1 := alTail(brx)
			__th_1 := st1
			__th_2 := xaAirLCloseBlk(xaAirLJumpTerm(hdrB, nil, st1), __th_1)
			__th_3 := xaAirLOpenBlkMut(hdrB, nil, []any{"loop-header"}, __th_2)
			return xaAirLEvalCond(
				alHead(args),
				env,
				bodyB,
				exitB,
				true,
				true,
				alCons([]any{alSym("while-after-cond"), bodyB, exitB, alTail(args), env, inTail, wantMv, hdrB}, kstk),
				__th_3,
			)
		}
	} else if ((c0 == 95) && alEqual(hn, "__xa_setq")) {
		if (!((argc == 2) && symbolp(alHead(args)))) {
			return xaAirLCont([]any{alSym("err"), "air-lower: __xa_setq requires var and expr"}, kstk, st)
		} else {
			nm := symbolToString(alHead(args))
			vh := xaSbGetVal(nm, env)
			if (!(pairp(vh) && alEq(alHead(vh), alSym("mut")))) {
				return xaAirLCont(
					[]any{alSym("err"), alCat("air-lower: __xa_setq on non-mutable or unbound var ", nm)},
					kstk,
					st,
				)
			} else {
				return xaAirLEval(
					nth(1, args),
					env,
					nil,
					1,
					alCons([]any{alSym("setq-val"), nth(1, vh), inTail, wantMv}, kstk),
					st,
				)
			}
		}
	} else if ((c0 == 95) && alEqual(hn, "__xa_raw_f64_struct")) {
		if (argc < 1) {
			return xaAirLCont([]any{alSym("err"), "air-lower: __xa_raw_f64_struct expects tag"}, kstk, st)
		} else {
			return xaAirLEvalArgs(
				alTail(args),
				env,
				alSym("raw-f64-struct"),
				[]any{alHead(args), inTail, wantMv},
				kstk,
				st,
			)
		}
	} else if ((c0 == 95) && alEqual(hn, "__xa_raw_i64_struct")) {
		if (argc < 1) {
			return xaAirLCont([]any{alSym("err"), "air-lower: __xa_raw_i64_struct expects tag"}, kstk, st)
		} else {
			return xaAirLEvalArgs(
				alTail(args),
				env,
				alSym("raw-i64-struct"),
				[]any{alHead(args), inTail, wantMv},
				kstk,
				st,
			)
		}
	} else if ((c0 == 95) && alEqual(hn, "__xa_raw_f64_ref")) {
		if (!(argc == 2)) {
			return xaAirLCont([]any{alSym("err"), "air-lower: __xa_raw_f64_ref expects 2 args"}, kstk, st)
		} else {
			idxE := nth(1, args)
			ci := func() any { if (numberp(idxE) && (idxE >= 1) && (idxE <= 6)) { return idxE }; return nil }()
			knf := func() any { if (ci == nil) { return nil }; return xaAirLKnownRawStructNf(120, alHead(args), env, st) }()
			evalList := func() any { if (ci == nil) { return args }; return []any{alHead(args)} }()
			return xaAirLEvalArgs(
				evalList,
				env,
				alSym("raw-f64-ref"),
				[]any{ci, inTail, wantMv, (numberp(knf) && (ci <= knf))},
				kstk,
				st,
			)
		}
	} else if ((c0 == 95) && alEqual(hn, "__xa_raw_i64_ref")) {
		if (!(argc == 2)) {
			return xaAirLCont([]any{alSym("err"), "air-lower: __xa_raw_i64_ref expects 2 args"}, kstk, st)
		} else {
			idxE := nth(1, args)
			ci := func() any { if (numberp(idxE) && (idxE >= 1) && (idxE <= 6)) { return idxE }; return nil }()
			knf := func() any { if (ci == nil) { return nil }; return xaAirLKnownRawStructNf(152, alHead(args), env, st) }()
			evalList := func() any { if (ci == nil) { return args }; return []any{alHead(args)} }()
			return xaAirLEvalArgs(
				evalList,
				env,
				alSym("raw-i64-ref"),
				[]any{ci, inTail, wantMv, (numberp(knf) && (ci <= knf))},
				kstk,
				st,
			)
		}
	} else if ((c0 == 95) && alEqual(hn, "__xa_lam_ret")) {
		nr := xaAirLEmitNil(st)
		return xaAirLReturn([]any{alSym("ok"), alHead(nr)}, inTail, wantMv, kstk, alTail(nr))
	} else if ((c0 == 95) && alEqual(hn, "__xa_plain_vec_p")) {
		if (!(argc == 1)) {
			return xaAirLCont([]any{alSym("err"), "air-lower: __xa_plain_vec_p expects 1 arg"}, kstk, st)
		} else {
			return xaAirLEval(
				nth(0, args),
				env,
				nil,
				1,
				alCons([]any{alSym("plain-vec-p"), inTail, wantMv}, kstk),
				st,
			)
		}
	} else if ((c0 == 95) && (alEqual(hn, "__xa_raw_f64_struct_p") || alEqual(hn, "__xa_raw_i64_struct_p"))) {
		sub := func() any { if alEqual(hn, "__xa_raw_f64_struct_p") { return 120 }; return 152 }()
		if (!(argc == 3)) {
			return xaAirLCont([]any{alSym("err"), alCat("air-lower: ", alCat(hn, " expects 3 args"))}, kstk, st)
		} else {
			nf := nth(1, args)
			tagSym := xaAirLUnwrapTagSym(nth(2, args))
			if ((!numberp(nf)) || f64p(nf) || (nf < 0) || (!(alTruthy(xaAirLFixnumFits((nf + 1)))))) {
				return xaAirLCont(
					[]any{alSym("err"), alCat("air-lower: ", alCat(hn, " expects valid field count"))},
					kstk,
					st,
				)
			} else if (!symbolp(tagSym)) {
				return xaAirLCont(
					[]any{alSym("err"), alCat("air-lower: ", alCat(hn, " expects quoted symbol tag"))},
					kstk,
					st,
				)
			} else {
				return xaAirLEval(
					nth(0, args),
					env,
					nil,
					1,
					alCons([]any{alSym("raw-struct-p"), sub, nf, tagSym, inTail, wantMv}, kstk),
					st,
				)
			}
		}
	} else {
		return xaAirLEvalCallControl(hd, hn, argc, args, env, fnSigs, inTail, wantMv, kstk, st)
	}
}

// Lower lexical bindings, branches, sequencing and multiple-value forms.
func xaAirLEvalCallControl(hd any, hn any, argc any, args any, env any, fnSigs any, inTail any, wantMv any, kstk any, st any) any {
	if alEqual(hn, "->>") {
		if (argc < 1) {
			return xaAirLCont([]any{alSym("err"), "air-lower: ->> requires at least 1 argument"}, kstk, st)
		} else {
			vr := xaAirLValidateThreadSteps(alTail(args))
			if alTruthy(xaAirErrP(vr)) {
				return xaAirLCont([]any{alSym("err"), alTail(vr)}, kstk, st)
			} else if (alTail(args) == nil) {
				return xaAirLEval(alHead(args), env, inTail, wantMv, kstk, st)
			} else {
				return xaAirLEval(
					alHead(args),
					env,
					nil,
					1,
					alCons([]any{alSym("thread-step"), alTail(args), env, inTail, wantMv}, kstk),
					st,
				)
			}
		}
	} else if alEqual(hn, "progn") {
		return xaAirLEvalSeq(args, env, inTail, wantMv, kstk, st)
	} else if alEqual(hn, "let") {
		if (argc < 1) {
			return xaAirLCont([]any{alSym("err"), "air-lower: let requires bindings"}, kstk, st)
		} else if (!alTruthy(xaAirProperListP(alHead(args)))) {
			return xaAirLCont([]any{alSym("err"), "air-lower: let bindings must be proper list"}, kstk, st)
		} else {
			cr := xaAirLCheckLetBinds(alHead(args), map[any]any{})
			if alTruthy(xaAirErrP(cr)) {
				return xaAirLCont([]any{alSym("err"), alTail(cr)}, kstk, st)
			} else if (alHead(args) == nil) {
				return xaAirLEvalSeq(alTail(args), env, inTail, wantMv, kstk, st)
			} else {
				b0 := xaAirLLetBindName(alHead(alHead(args)))
				return xaAirLEval(
					nth(1, b0),
					env,
					nil,
					1,
					alCons([]any{
						alSym("let-rhs"),
						alHead(b0),
						alTail(alHead(args)),
						nil,
						alTail(args),
						env,
						inTail,
						wantMv,
					}, kstk),
					st,
				)
			}
		}
	} else if alEqual(hn, "let*") {
		if (argc < 1) {
			return xaAirLCont([]any{alSym("err"), "air-lower: let* requires bindings"}, kstk, st)
		} else if (!alTruthy(xaAirProperListP(alHead(args)))) {
			return xaAirLCont([]any{alSym("err"), "air-lower: let* bindings must be proper list"}, kstk, st)
		} else if (alHead(args) == nil) {
			return xaAirLEvalSeq(alTail(args), env, inTail, wantMv, kstk, st)
		} else {
			b0 := xaAirLLetBindName(alHead(alHead(args)))
			if (b0 == nil) {
				return xaAirLCont([]any{alSym("err"), "air-lower: malformed let* binding"}, kstk, st)
			} else {
				k1 := func() any { if (xaAirLStSetqnames(st) == nil) { return kstk }; return alCons([]any{alSym("restore-mkeys"), xaAirLStMutkeys(st)}, kstk) }()
				return xaAirLEval(
					nth(1, b0),
					env,
					nil,
					1,
					alCons([]any{alSym("letstar-rhs"), alHead(b0), alTail(alHead(args)), alTail(args), env, inTail, wantMv}, k1),
					st,
				)
			}
		}
	} else if alEqual(hn, "if") {
		if ((argc < 2) || (argc > 3)) {
			return xaAirLCont([]any{alSym("err"), "air-lower: if expects 2 or 3 arguments"}, kstk, st)
		} else {
			tst := nth(0, args)
			thn := nth(1, args)
			els := func() any { if (argc == 3) { return nth(2, args) }; return nil }()
			brt := xaAirLFreshBlk("thn_", st)
			thnB := alHead(brt)
			bre := xaAirLFreshBlk("els_", alTail(brt))
			elsB := alHead(bre)
			st1 := alTail(bre)
			return xaAirLEvalCond(
				tst,
				env,
				thnB,
				elsB,
				true,
				true,
				alCons([]any{alSym("if-after-test"), thnB, elsB, thn, els, env, inTail, wantMv}, kstk),
				st1,
			)
		}
	} else if alEqual(hn, "cond") {
		if (args == nil) {
			nr := xaAirLEmitNil(st)
			return xaAirLReturn([]any{alSym("ok"), alHead(nr)}, inTail, wantMv, kstk, alTail(nr))
		} else {
			brj := xaAirLFreshBlk("cdj_", st)
			jblk := alHead(brj)
			st1 := alTail(brj)
			return xaAirLStepCondClause(args, env, inTail, wantMv, jblk, 0, kstk, st1)
		}
	} else if alEqual(hn, "case") {
		if (argc < 1) {
			return xaAirLCont([]any{alSym("err"), "air-lower: case expects subject"}, kstk, st)
		} else {
			return xaAirLEval(
				alHead(args),
				env,
				nil,
				1,
				alCons([]any{alSym("case-subj"), alTail(args), env, inTail, wantMv}, kstk),
				st,
			)
		}
	} else if alEqual(hn, "and") {
		if (args == nil) {
			tr := xaAirLEmitT(st)
			return xaAirLReturn([]any{alSym("ok"), alHead(tr)}, inTail, wantMv, kstk, alTail(tr))
		} else if (alTail(args) == nil) {
			return xaAirLEval(alHead(args), env, inTail, wantMv, kstk, st)
		} else {
			brj := xaAirLFreshBlk("anj_", st)
			jblk := alHead(brj)
			st1 := alTail(brj)
			return xaAirLEval(
				alHead(args),
				env,
				nil,
				1,
				alCons([]any{alSym("and-next"), alTail(args), env, inTail, wantMv, jblk, 0}, kstk),
				st1,
			)
		}
	} else if alEqual(hn, "or") {
		if (args == nil) {
			nr := xaAirLEmitNil(st)
			return xaAirLReturn([]any{alSym("ok"), alHead(nr)}, inTail, wantMv, kstk, alTail(nr))
		} else if (alTail(args) == nil) {
			return xaAirLEval(alHead(args), env, inTail, wantMv, kstk, st)
		} else {
			brj := xaAirLFreshBlk("orj_", st)
			jblk := alHead(brj)
			st1 := alTail(brj)
			return xaAirLEval(
				alHead(args),
				env,
				nil,
				1,
				alCons([]any{alSym("or-next"), alTail(args), env, inTail, wantMv, jblk, 0}, kstk),
				st1,
			)
		}
	} else if alEqual(hn, "values") {
		if (argc > 8) {
			return xaAirLCont([]any{alSym("err"), "values: more than 8 return values not supported"}, kstk, st)
		} else {
			return xaAirLEvalArgs(args, env, alSym("values"), []any{inTail, wantMv}, kstk, st)
		}
	} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
		if ((argc < 2) || (!alTruthy(xaAirProperListP(alHead(args))))) {
			return xaAirLCont([]any{alSym("err"), "air-lower: mv-let requires var list and producer"}, kstk, st)
		} else {
			vars := alHead(args)
			vr := xaAirLCheckMvVars(vars, map[any]any{})
			if alTruthy(xaAirErrP(vr)) {
				return xaAirLCont([]any{alSym("err"), alTail(vr)}, kstk, st)
			} else {
				nv := xaListLen(vars)
				prod := nth(1, args)
				body := alTail(alTail(args))
				return xaAirLEval(
					prod,
					env,
					nil,
					func() any {
						if (nv > 8) {
							return 8
						} else if (nv > 0) {
							return nv
						} else {
							return 1
						}
					}(),
					alCons([]any{alSym("mvlet-prod"), vars, nv, body, env, inTail, wantMv}, kstk),
					st,
				)
			}
		}
	} else {
		return xaAirLEvalCallRegion(hd, hn, argc, args, env, fnSigs, inTail, wantMv, kstk, st)
	}
}

// Lower regions and nonlocal returns, preserving ordinary call precedence when no special form matches.
func xaAirLEvalCallRegion(hd any, hn any, argc any, args any, env any, fnSigs any, inTail any, wantMv any, kstk any, st any) any {
	if alEqual(hn, "with-arena") {
		if (args == nil) {
			nr := xaAirLEmitNil(st)
			return xaAirLReturn([]any{alSym("ok"), alHead(nr)}, inTail, wantMv, kstk, alTail(nr))
		} else {
			oldAd := xaAirLStAdepth(st)
			st1 := xaAirLEmit0("h.arena.enter", nil, st)
			st2 := xaAirLStSetAdepth(st1, alWrap((oldAd + 1)))
			bmv := func() any { if alTruthy(inTail) { return xaAirLRetcntCapacity(xaAirLStRetcnt(st2)) }; return wantMv }()
			return xaAirLEvalSeq(
				args,
				env,
				nil,
				bmv,
				alCons([]any{alSym("arena-end"), oldAd, inTail, wantMv}, kstk),
				st2,
			)
		}
	} else if alEqual(hn, "catch-return") {
		if (args == nil) {
			nr := xaAirLEmitNil(st)
			return xaAirLReturn([]any{alSym("ok"), alHead(nr)}, inTail, wantMv, kstk, alTail(nr))
		} else {
			bmv := func() any { if alTruthy(inTail) { return xaAirLRetcntCapacity(xaAirLStRetcnt(st)) }; return wantMv }()
			if (bmv > 8) {
				return xaAirLCont([]any{alSym("err"), "air-lower: catch-return exceeds max 8 values"}, kstk, st)
			} else {
				brh := xaAirLFreshBlk("ch_", st)
				hblk := alHead(brh)
				brj := xaAirLFreshBlk("cj_", alTail(brh))
				jblk := alHead(brj)
				st1 := alTail(brj)
				oldCs := xaAirLStCstack(st1)
				curAd := xaAirLStAdepth(st1)
				catchMkeys := xaAirLStMutkeys(st1)
				preMvals := xaAirLStMutvals(st1)
				st2 := xaAirLEmit0("h.catch.enter", []any{[]any{alSym("blk-ref"), hblk, nil}}, st1)
				handler := func() any { if (bmv > 1) { return hblk }; return nil }()
				st3 := xaAirLStSetCstack(st2, alCons([]any{jblk, curAd, bmv, catchMkeys, handler}, oldCs))
				return xaAirLEvalSeq(
					args,
					env,
					nil,
					bmv,
					alCons([]any{alSym("catch-end"), hblk, jblk, bmv, oldCs, inTail, wantMv, catchMkeys, preMvals}, kstk),
					st3,
				)
			}
		}
	} else if alEqual(hn, "return-val") {
		cs := xaAirLStCstack(st)
		if (argc > 1) {
			return xaAirLCont([]any{alSym("err"), "air-lower: return-val expects at most 1 arg"}, kstk, st)
		} else if (args == nil) {
			nr := xaAirLEmitNil(st)
			return xaAirLCont(
				[]any{alSym("ok"), alHead(nr)},
				alCons([]any{alSym("ret-val-done")}, kstk),
				alTail(nr),
			)
		} else if (!(cs == nil)) {
			cmv := nth(2, alHead(cs))
			return xaAirLEval(alHead(args), env, nil, cmv, alCons([]any{alSym("ret-val-done")}, kstk), st)
		} else {
			rmv := xaAirLRetcntCapacity(xaAirLInferExprRetcnt(alHead(args), env, alCons(fnSigs, true)))
			if (rmv > 8) {
				return xaAirLCont([]any{alSym("err"), "air-lower: return-val exceeds max 8 return values"}, kstk, st)
			} else {
				return xaAirLEval(alHead(args), env, nil, rmv, alCons([]any{alSym("ret-val-done")}, kstk), st)
			}
		}
	} else {
		return xaAirLEvalCallPlanned(hd, hn, argc, args, env, fnSigs, inTail, wantMv, kstk, st)
	}
}

// Plan and lower a non-special-form symbol-headed call (direct function, builtin, FBIP, or closure).
func xaAirLEvalCallPlanned(hd any, hn any, argc any, args any, env any, fnSigs any, inTail any, wantMv any, kstk any, st any) any {
	if ((argc > 1030) && (!alTruthy(xaBiAliasP(hn))) && alTruthy(xaSbHasP(hn, env))) {
		return xaAirLEval(xaAirLWideCallForm(hd, args), env, inTail, wantMv, kstk, st)
	} else if ((argc > 1031) &&
		(alEqual(hn, "__xa_b_funcall") ||
			(alEqual(hn, "funcall") && (xaSbHasP(hn, env) == nil) && (xaSbHasP(hn, fnSigs) == nil)))) {
		return xaAirLEval(xaAirLWideCallForm(alHead(args), alTail(args)), env, inTail, wantMv, kstk, st)
	} else {
		pr := xaAirLPlanCallOpts(hn, argc, args, env, fnSigs, inTail, wantMv, xaAirLPureCloOkP(st))
		if alTruthy(xaAirErrP(pr)) {
			return xaAirLCont([]any{alSym("err"), alTail(pr)}, kstk, st)
		} else {
			plan := alTail(pr)
			tag := nth(0, plan)
			data := nth(1, plan)
			if alEq(tag, alSym("call-clo-sym")) {
				return xaAirLEvalArgs(alCons(hd, args), env, alSym("call-clo"), data, kstk, st)
			} else if (alEq(tag, alSym("prim-call-rt")) &&
				alEqual(nth(0, data), "rt_b_funcall") &&
				pairp(args) &&
				symbolp(alHead(args)) &&
				(!(alHead(args) == nil)) &&
				(!(alEq(alHead(args), true))) &&
				alTruthy(func() any {
					fnm := symbolToString(alHead(args))
					sig := func() any { if (alTruthy(xaBiAliasP(fnm)) || alTruthy(xaSbHasP(fnm, env))) { return nil }; return xaSbGetVal(fnm, fnSigs) }()
					return ((!(sig == nil)) && (xaListLen(alTail(args)) == nth(0, sig)))
				}())) {
				fnm := symbolToString(alHead(args))
				sig := xaSbGetVal(fnm, fnSigs)
				return xaAirLEvalArgs(
					alTail(args),
					env,
					alSym("call-fn"),
					[]any{fnm, nth(1, sig), nth(2, sig), inTail, wantMv, nth(3, sig), nth(4, sig)},
					kstk,
					st,
				)
			} else if (alEq(tag, alSym("prim-call-rt")) &&
				alEqual(nth(0, data), "rt_b_apply") &&
				alTruthy(inTail) &&
				alTruthy(xaAirLApplySpreadP(args, env, fnSigs))) {
				return xaAirLEval(
					alCons(alSym("__xa_b_funcall"), xaAirLApplySpreadArgs(args, nil)),
					env,
					inTail,
					wantMv,
					kstk,
					st,
				)
			} else if (alEq(tag, alSym("prim-call-rt")) &&
				alEqual(hn, "apply") &&
				alTruthy(inTail) &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alTruthy(xaAirProperListP(args)) &&
				(xaListLen(args) <= 7) &&
				(xaAirLStAdepth(st) == 0) &&
				(xaAirLStCstack(st) == nil) &&
				(alTruthy(xaAirLPureCloOkP(st)) ||
					(!(nth(1, data) == nil)) ||
					alTruthy(xaAirLDirectCalleeSymP(alHead(args), env, fnSigs))) &&
				alTruthy(func() any {
					tg := xaAirLTailRetguardKind(st)
					return ((tg == nil) || stringp(tg))
				}())) {
				return xaAirLEval(xaAirLApplyDispatch(args, env, fnSigs), env, inTail, wantMv, kstk, st)
			} else if (alEq(tag, alSym("prim-call-rt")) &&
				alEqual(nth(0, data), "rt_b_f64") &&
				(argc == 1) &&
				alTruthy(func() any {
					a0 := alHead(args)
					return alOr(
						f64p(a0),
						func() any {
							return alAnd(numberp(a0), func() any { return xaAirLFixnumFits(a0) })
						},
					)
				}())) {
				a0 := alHead(args)
				r := xaAirLEmitF64(func() any { if f64p(a0) { return a0 }; return f64(a0) }(), st)
				return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
			} else if (alEq(tag, alSym("prim-h")) &&
				(alEqual(nth(0, data), "h.fx.shl") || alEqual(nth(0, data), "h.fx.shr")) &&
				(argc == 2) &&
				numberp(nth(1, args)) &&
				(!(f64p(nth(1, args)))) &&
				(!(alEqual(nth(1, args), alMod(nth(1, args), 64))))) {
				return xaAirLEvalArgs([]any{alHead(args), alMod(nth(1, args), 64)}, env, tag, data, kstk, st)
			} else if (alEq(tag, alSym("prim-call-rt")) &&
				alEqual(nth(0, data), "rt_b_reverse") &&
				(argc == 1) &&
				alTruthy(xaAirLFbipVarP(0, alHead(args), env, st))) {
				return xaAirLEvalArgs(
					args,
					env,
					alSym("prim-call-rt"),
					[]any{"rt_fbip_reverse", nil, inTail, wantMv},
					kstk,
					st,
				)
			} else if (alEq(tag, alSym("prim-h")) &&
				alEqual(nth(0, data), "h.map.put") &&
				(argc == 3) &&
				alTruthy(xaAirLFbipVarP(1, alHead(args), env, st))) {
				return xaAirLEvalArgs(
					args,
					env,
					alSym("prim-call-rt"),
					[]any{"rt_fbip_map_put", nil, inTail, wantMv},
					kstk,
					st,
				)
			} else if ((argc == 1) &&
				((alEq(tag, alSym("prim-h")) && alEqual(nth(0, data), "h.vec.len")) ||
					(alEq(tag, alSym("prim-call-rt")) && alEqual(nth(0, data), "rt_b_len"))) &&
				numberp(xaAirLKnownRawStructNf(104, alHead(args), env, st))) {
				r := xaAirLEmitInt(xaAirLKnownRawStructNf(104, alHead(args), env, st), st)
				return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
			} else if ((argc == 2) &&
				((alEq(tag, alSym("prim-h")) && alEqual(nth(0, data), "h.vec.ref")) ||
					(alEq(tag, alSym("prim-call-rt")) && alEqual(nth(0, data), "rt_b_at"))) &&
				numberp(nth(1, args)) &&
				(!(f64p(nth(1, args)))) &&
				alTruthy(func() any {
					kn := xaAirLKnownRawStructNf(104, alHead(args), env, st)
					idx := nth(1, args)
					isAt := alEq(tag, alSym("prim-call-rt"))
					return alAnd(
						numberp(kn),
						func() any {
							return alOr(
								((idx >= 0) && (idx < kn)),
								func() any {
									return alAnd(isAt, func() any { return ((idx < 0) && ((kn + idx) >= 0)) })
								},
							)
						},
					)
				}())) {
				kn := xaAirLKnownRawStructNf(104, alHead(args), env, st)
				idx := nth(1, args)
				slot := func() any { if (idx < 0) { return alWrap((kn + idx)) }; return idx }()
				vn := xaSbGetVal(symbolToString(alHead(args)), env)
				r := xaAirLEmit1(
					"tv",
					"val",
					"l.load",
					[]any{
						[]any{alSym("imm-type"), "val"},
						[]any{alSym("var"), vn},
						[]any{alSym("imm-i"), alWrap((11 + alWrap((8 * slot))))},
					},
					st,
				)
				return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
			} else if ((alEq(tag, alSym("prim-h")) || alEq(tag, alSym("prim-call-rt"))) &&
				((argc == 3) || alTruthy(stringEqAt(xaBiName(hn), 0, "strbuf-"))) &&
				(!(xaAirLFbipUpdLbl(hn, args, env, st) == nil))) {
				return xaAirLEvalArgs(
					args,
					env,
					alSym("prim-call-rt"),
					[]any{
						xaAirLFbipUpdLbl(hn, args, env, st),
						func() any { if alEq(tag, alSym("prim-call-rt")) { return nth(1, data) }; return nil }(),
						inTail,
						wantMv,
					},
					kstk,
					st,
				)
			} else if (alEq(tag, alSym("prim-call-rt")) &&
				alEqual(nth(0, data), "rt_b_send") &&
				(argc == 2) &&
				(!(xaAirLSendMoveKind(nth(1, args), env, st) == nil))) {
				return xaAirLEvalArgs(
					args,
					env,
					alSym("prim-call-rt"),
					[]any{
						"rt_b_send",
						nth(1, data),
						inTail,
						wantMv,
						[]any{[]any{"send-move", xaAirLSendMoveKind(nth(1, args), env, st)}},
					},
					kstk,
					st,
				)
			} else {
				return xaAirLEvalArgs(args, env, tag, data, kstk, st)
			}
		}
	}
}

// Packed vector kind ("i64-vec" or "f64-vec") of a uniquely owned `send` message, else nil. Only stock-inert
// metadata: the `send-move` attr it yields is read solely by the opt-in ACR pass (`rt_acr_send_move`).
func xaAirLSendMoveKind(e any, env any, st any) any {
	ub := xaAirLUniqExprBase(e, env, st)
	if (alEqual(ub, "i64-vec") || alEqual(ub, "f64-vec")) {
		return ub
	} else {
		return nil
	}
}

// Test whether symbol expression `arg-expr` resolves in `env` to an unshadowed FBIP linear-ownership parameter
// in slot `kind-idx` (0=rlin, 1=mlin) of the current function's FBIP table.
func xaAirLFbipVarP(kindIdx any, argExpr any, env any, st any) any {
	fb := xaAirLStFbip(st)
	if ((fb == nil) || (!symbolp(argExpr))) {
		return nil
	} else {
		fm := nth(kindIdx, fb)
		if (fm == nil) {
			return nil
		} else {
			vh := xaSbGetVal(symbolToString(argExpr), env)
			return alAnd(stringp(vh), func() any { return xaSbHasP(vh, fm) })
		}
	}
}

// Element `i` of a list, or nil past its end.
func xaAirLNthOrNil(xs any, i any) any {
	if (!pairp(xs)) {
		return nil
	} else if (i <= 0) {
		return alHead(xs)
	} else {
		return xaAirLNthOrNil(alTail(xs), alWrap((i - 1)))
	}
}

// The function's FBIP slot `(rlin-map mlin-map known-struct-map uniq-map uniq-pending)` with element `i` replaced.
func xaAirLStSetFbipAt(st any, i any, v any) any {
	fb := xaAirLStFbip(st)
	return xaAirLStSetFbip(
		st,
		[]any{
			func() any { if (i == 0) { return v }; return xaAirLNthOrNil(fb, 0) }(),
			func() any { if (i == 1) { return v }; return xaAirLNthOrNil(fb, 1) }(),
			func() any { if (i == 2) { return v }; return xaAirLNthOrNil(fb, 2) }(),
			func() any { if (i == 3) { return v }; return xaAirLNthOrNil(fb, 3) }(),
			func() any { if (i == 4) { return v }; return xaAirLNthOrNil(fb, 4) }(),
		},
	)
}

// Key of a uniquely owned binding: the variable name and the SSA value it is bound to (so an alias under another
// name, or a rebinding, never inherits the ownership).
func xaAirLUniqKey(nm any, v any) any {
	return alCat(nm, alCat(" ", v))
}

// Record that the `__xa_uniq` (`!T` let initializer) result `v` owns a container of `base` at the current arena
// depth; the binding that receives it (`xa-air-l-uniq-bind`) claims the ownership.
func xaAirLUniqPend(st any, v any, base any) any {
	pm := xaAirLNthOrNil(xaAirLStFbip(st), 4)
	return xaAirLStSetFbipAt(
		st,
		4,
		xaSbPut(
			v,
			alCons(base, xaAirLStAdepth(st)),
			func() any { if (pm == nil) { return map[any]any{} }; return pm }(),
		),
	)
}

// Track unique ownership through a lexical binding of `nm` to `v`, mirroring the `__u:` entries: binding a
// pending `__xa_uniq` result makes `nm` its owner; any other binding of `nm` to `v` drops a stale ownership.
func xaAirLUniqBind(st any, nm any, v any) any {
	fb := xaAirLStFbip(st)
	um := xaAirLNthOrNil(fb, 3)
	pm := xaAirLNthOrNil(fb, 4)
	if (!stringp(v)) {
		return st
	} else if ((!(pm == nil)) && alTruthy(xaSbHasP(v, pm))) {
		return xaAirLStSetFbipAt(
			xaAirLStSetFbipAt(st, 4, alDel(pm, v)),
			3,
			xaSbPut(
				xaAirLUniqKey(nm, v),
				xaSbGetVal(v, pm),
				func() any { if (um == nil) { return map[any]any{} }; return um }(),
			),
		)
	} else if ((!(um == nil)) && alTruthy(xaSbHasP(xaAirLUniqKey(nm, v), um))) {
		return xaAirLStSetFbipAt(st, 3, alDel(um, xaAirLUniqKey(nm, v)))
	} else {
		return st
	}
}

// Container kind owned by the immutable variable `e` names in `env`, when it was created at the current arena depth.
func xaAirLUniqSymBase(e any, env any, st any) any {
	um := xaAirLNthOrNil(xaAirLStFbip(st), 3)
	if ((um == nil) || (!symbolp(e)) || (e == nil) || alEq(e, true)) {
		return nil
	} else {
		nm := symbolToString(e)
		vh := xaSbGetVal(nm, env)
		ent := func() any { if stringp(vh) { return xaSbGetVal(xaAirLUniqKey(nm, vh), um) }; return nil }()
		if (pairp(ent) && alEqual(alTail(ent), xaAirLStAdepth(st))) {
			return alHead(ent)
		} else {
			return nil
		}
	}
}

// Builtins always allocating a fresh container, mapped to its kind, else nil.
func xaAirLUniqFreshBase(bn any, argc any) any {
	if ((argc == 1) && alEqual(bn, "strbuf-new")) {
		return "strbuf"
	} else if alEqual(bn, "vec") {
		return "vec"
	} else if ((alEqual(bn, "make-map") || alEqual(bn, "map")) && (argc == 0)) {
		return "map"
	} else if (((argc == 2) && (alEqual(bn, "i64-vec-make") || alEqual(bn, "ffi-read-i64-vec"))) ||
		((argc == 1) && alEqual(bn, "i64-vec-from-list"))) {
		return "i64-vec"
	} else if (((argc == 1) && alEqual(bn, "f64-vec-from-list")) ||
		((argc == 2) &&
			(alEqual(bn, "f64-vec-add") ||
				alEqual(bn, "f64-vec-mul") ||
				alEqual(bn, "f64-vec-scale") ||
				alEqual(bn, "ffi-read-f64-vec")))) {
		return "f64-vec"
	} else if (((argc == 1) && alEqual(bn, "f32-vec-from-list")) ||
		((argc == 2) &&
			(alEqual(bn, "f32-vec-make") || alEqual(bn, "f32-vec-add") || alEqual(bn, "f32-vec-scale")))) {
		return "f32-vec"
	} else if (((argc == 1) && alEqual(bn, "i32-vec-from-list")) ||
		((argc == 2) && (alEqual(bn, "i32-vec-make") || alEqual(bn, "i32-vec-add")))) {
		return "i32-vec"
	} else if (((argc == 1) && alEqual(bn, "u8-vec-from-list")) ||
		((argc == 2) &&
			(alEqual(bn, "u8-vec-make") ||
				alEqual(bn, "ffi-read-bytes") ||
				alEqual(bn, "sys-fd-read-bytes")))) {
		return "u8-vec"
	} else {
		return nil
	}
}

// Argument index of the container an ownership-preserving update builtin returns, else -1.
func xaAirLUniqUpdIdx(bn any, argc any) any {
	if (alTruthy(xaStrbufUpdateP(bn, argc)) || ((argc == 1) && alEqual(bn, "strbuf-clear!"))) {
		return 0
	} else if ((argc == 3) && alEqual(bn, "f64-vec-axpy")) {
		return 2
	} else if ((argc == 3) &&
		(alEqual(bn, "put") ||
			alEqual(bn, "vec-set") ||
			alEqual(bn, "i64-vec-set") ||
			alEqual(bn, "f64-vec-set") ||
			alEqual(bn, "f32-vec-set") ||
			alEqual(bn, "i32-vec-set") ||
			alEqual(bn, "u8-vec-set") ||
			alEqual(bn, "u8-vec-copy-str") ||
			alEqual(bn, "map-put") ||
			alEqual(bn, "ffi-read-f64-vec-into!"))) {
		return 0
	} else {
		return -1
	}
}

// Container kind of a uniquely owned value an expression yields: an owning variable,
// a `__xa_uniq` initializer, a fresh-container builtin, or an update chain on one; else nil.
func xaAirLUniqExprBase(e any, env any, st any) any {
	if symbolp(e) {
		return xaAirLUniqSymBase(e, env, st)
	} else if (!(pairp(e) && symbolp(alHead(e)) && alTruthy(xaAirProperListP(e)))) {
		return nil
	} else {
		hn := symbolToString(alHead(e))
		args := alTail(e)
		argc := xaListLen(args)
		if alEqual(hn, "__xa_uniq") {
			if pairp(alTail(args)) {
				return xaAirLUniqExprBase(nth(1, args), env, st)
			} else {
				return nil
			}
		} else if ((!alTruthy(xaBiAliasP(hn))) &&
			(alTruthy(xaSbHasP(hn, env)) || alTruthy(xaSbHasP(hn, xaAirLStFnsigs(st))))) {
			return nil
		} else {
			bn := xaBiName(hn)
			fp := xaAirLUniqFreshBase(bn, argc)
			ui := func() any { if (fp == nil) { return xaAirLUniqUpdIdx(bn, argc) }; return -1 }()
			if (!(fp == nil)) {
				return fp
			} else if (ui >= 0) {
				return xaAirLUniqExprBase(nth(ui, args), env, st)
			} else {
				return nil
			}
		}
	}
}

// In-place `rt_fbip_*` routine for an update on a uniquely owned container, else nil.
func xaAirLFbipUpdLbl(hn any, args any, env any, st any) any {
	bn := xaBiName(hn)
	if (alTruthy(stringEqAt(bn, 0, "strbuf-")) &&
		(alTruthy(xaStrbufUpdateP(bn, xaListLen(args))) ||
			(alEqual(bn, "strbuf-clear!") && (xaListLen(args) == 1)))) {
		if alEqual(xaAirLUniqExprBase(alHead(args), env, st), "strbuf") {
			return alCat("rt_fbip", alSub(nth(1, xaBuiltinInfo(bn)), 4, alLen(nth(1, xaBuiltinInfo(bn)))))
		} else {
			return nil
		}
	} else if alEqual(bn, "put") {
		ub := xaAirLUniqExprBase(alHead(args), env, st)
		if alEqual(ub, "map") {
			return "rt_fbip_map_put"
		} else if alEqual(ub, "i64-vec") {
			return "rt_fbip_i64_vec_set"
		} else if alEqual(ub, "f64-vec") {
			return "rt_fbip_f64_vec_set"
		} else if alEqual(ub, "f32-vec") {
			return "rt_fbip_f32_vec_set"
		} else if alEqual(ub, "i32-vec") {
			return "rt_fbip_i32_vec_set"
		} else if alEqual(ub, "u8-vec") {
			return "rt_fbip_u8_vec_set"
		} else if alEqual(ub, "vec") {
			return "rt_fbip_vec_set"
		} else {
			return nil
		}
	} else if alEqual(bn, "f64-vec-axpy") {
		if (xaAirLUniqExprBase(nth(2, args), env, st) == nil) {
			return nil
		} else {
			return "rt_fbip_f64_vec_axpy"
		}
	} else if alEqual(bn, "u8-vec-copy-str") {
		if alEqual(xaAirLUniqExprBase(alHead(args), env, st), "u8-vec") {
			return "rt_fbip_u8_vec_copy_str"
		} else {
			return nil
		}
	} else if alEqual(bn, "ffi-read-f64-vec-into!") {
		if alEqual(xaAirLUniqExprBase(alHead(args), env, st), "f64-vec") {
			return "rt_fbip_ffi_read_f64_vec_into"
		} else {
			return nil
		}
	} else if (!(alEqual(bn, "vec-set") ||
		alEqual(bn, "i64-vec-set") ||
		alEqual(bn, "f64-vec-set") ||
		alEqual(bn, "f32-vec-set") ||
		alEqual(bn, "i32-vec-set") ||
		alEqual(bn, "u8-vec-set") ||
		alEqual(bn, "map-put"))) {
		return nil
	} else if (xaAirLUniqExprBase(alHead(args), env, st) == nil) {
		return nil
	} else if alEqual(bn, "vec-set") {
		return "rt_fbip_vec_set"
	} else if alEqual(bn, "map-put") {
		return "rt_fbip_map_put"
	} else {
		return alCat("rt_fbip_", alCat(alSub(bn, 0, alWrap((alLen(bn) - 8))), "_vec_set"))
	}
}

// Map a list of certified FBIP parameter names through the function's entry environment into SSA-name lookup maps.
func xaAirLFbipBindMap(pnames any, env any, acc any) any {
	if (pnames == nil) {
		return acc
	} else {
		vh := xaSbGetVal(alHead(pnames), env)
		return xaAirLFbipBindMap(
			alTail(pnames),
			env,
			func() any { if stringp(vh) { return xaSbPut(vh, true, acc) }; return acc }(),
		)
	}
}

// Collect certified FBIP linear-ownership parameter names `(rlin-names mlin-names)` for `fname` from `-O2` `lintbl`.
func xaAirLCmodFbipPnamesLoop(fname any, pnames any, cmod any, rAcc any, mAcc any) any {
	if (pnames == nil) {
		if ((rAcc == nil) && (mAcc == nil)) {
			return nil
		} else {
			return []any{rAcc, mAcc}
		}
	} else {
		pn := alHead(pnames)
		return xaAirLCmodFbipPnamesLoop(
			fname,
			alTail(pnames),
			cmod,
			func() any { if alTruthy(xaO2ParamRlinP(fname, pn, cmod)) { return alCons(pn, rAcc) }; return rAcc }(),
			func() any { if alTruthy(xaO2ParamMlinP(fname, pn, cmod)) { return alCons(pn, mAcc) }; return mAcc }(),
		)
	}
}

// Desugar of a tail (apply f p1..pk L) with runtime list L. f/p/L are evaluated once, in order.
// Synthesize a numbered temporary symbol (`pfx + i`) used in tail `apply` desugaring.
func xaAirLApSym(pfx any, i any) any {
	return alSym(alCat(pfx, numberToString(i)))
}

// Generate a list of `n` numbered temporary parameter symbols for tail `apply` prefix arguments.
func xaAirLApNames(pfx any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaAirLApNames(pfx, alWrap((i + 1)), n, alCons(xaAirLApSym(pfx, i), acc))
	}
}

// Pair temporary symbols with prefix argument expressions into `let*` binding forms.
func xaAirLApBinds(names any, exprs any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xaAirLApBinds(alTail(names), alTail(exprs), alCons([]any{alHead(names), alHead(exprs)}, acc))
	}
}

// (cdr^i lv)
// Build nested `__xa_b_cdr` calls indexing the i-th tail of a runtime `apply` argument list.
func xaAirLApTailExpr(lv any, i any) any {
	if (i == 0) {
		return lv
	} else {
		return xaAirLApTailExpr([]any{alSym("__xa_b_cdr"), lv}, alWrap((i - 1)))
	}
}

// Build `(__xa_b_car (cdr^i lv))` extraction forms for elements `0..n-1` of a runtime `apply` list.
func xaAirLApElems(lv any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaAirLApElems(
			lv,
			alWrap((i + 1)),
			n,
			alCons([]any{alSym("__xa_b_car"), xaAirLApTailExpr(lv, i)}, acc),
		)
	}
}

// Build `(__xa_b_pairp (cdr^i lv))` guards verifying a runtime `apply` list has at least `n` cons cells.
func xaAirLApPairs(lv any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaAirLApPairs(
			lv,
			alWrap((i + 1)),
			n,
			alCons([]any{alSym("__xa_b_pairp"), xaAirLApTailExpr(lv, i)}, acc),
		)
	}
}

// Construct one `cond` branch matching an exact `n`-element runtime list and tail-calling via `__xa_b_funcall`.
func xaAirLApClause(fv any, pnames any, lv any, n any) any {
	return []any{
		alCons(alSym("and"), append(
			xaAirLApPairs(lv, 0, n, nil),
			[]any{[]any{alSym("__xa_b_null"), xaAirLApTailExpr(lv, n)}},
		)),
		alCons(alSym("__xa_b_funcall"), alCons(fv, append(pnames, xaAirLApElems(lv, 0, n, nil)))),
	}
}

// Generate `cond` dispatch clauses for runtime `apply` list lengths from `n` up to `max`.
func xaAirLApClauses(fv any, pnames any, lv any, n any, max_2 any, acc any) any {
	if (n > max_2) {
		return reverse(acc)
	} else {
		return xaAirLApClauses(
			fv,
			pnames,
			lv,
			alWrap((n + 1)),
			max_2,
			alCons(xaAirLApClause(fv, pnames, lv, n), acc),
		)
	}
}

// Desugar a tail `(apply f p1..pk L)` into a `let*` + `cond` dispatching list lengths up to 6 total args
// to guaranteed tail `__xa_b_funcall` calls.
func xaAirLApplyDispatch(args any, env any, fnSigs any) any {
	f := alHead(args)
	k := alWrap((xaListLen(args) - 2))
	ps := alTail(reverse(alTail(reverse(args))))
	lexpr := alHead(reverse(args))
	direct := xaAirLDirectCalleeSymP(f, env, fnSigs)
	fsym := alSym("__xa_ap_f")
	fv := func() any { if alTruthy(direct) { return f }; return fsym }()
	pnames := xaAirLApNames("__xa_ap_a", 0, k, nil)
	lv := alSym("__xa_ap_l")
	binds := append(
		func() any { if alTruthy(direct) { return nil }; return []any{[]any{fsym, f}} }(),
		append(xaAirLApBinds(pnames, ps, nil), []any{[]any{lv, lexpr}}),
	)
	clauses := xaAirLApClauses(fv, pnames, lv, 0, alWrap((6 - k)), nil)
	fallback := []any{1, alCons(alSym("__xa_b_apply"), alCons(fv, append(pnames, []any{lv})))}
	return []any{alSym("let*"), binds, alCons(alSym("cond"), append(clauses, []any{fallback}))}
}

// (apply f p... (list e...)) whose last argument is a literal (list ...) call of the builtin list
func xaAirLApplySpreadP(args any, env any, fnSigs any) any {
	return alAnd(
		pairp(args),
		func() any {
			return alAnd(
				pairp(alTail(args)),
				func() any {
					return alAnd(
						xaAirProperListP(args),
						func() any {
							return func() any {
								l := alHead(reverse(args))
								return alAnd(
									pairp(l),
									func() any {
										return alAnd(
											xaAirProperListP(l),
											func() any {
												return (symbolp(alHead(l)) &&
													alEqual(symbolToString(alHead(l)), "list") &&
													(xaSbHasP("list", env) == nil) &&
													(xaSbHasP("list", fnSigs) == nil) &&
													(alWrap((xaListLen(args) + xaListLen(alTail(l)))) <= 1031))
											},
										)
									},
								)
							}()
						},
					)
				},
			)
		},
	)
}

// Splice the trailing literal `(list ...)` elements directly into the preceding `apply` argument list.
func xaAirLApplySpreadArgs(args any, acc any) any {
	if (alTail(args) == nil) {
		return append(reverse(acc), alTail(alHead(args)))
	} else {
		return xaAirLApplySpreadArgs(alTail(args), alCons(alHead(args), acc))
	}
}

// Populate a `name -> retcnt` map by iterating over all keys of the module function signature table.
func xaAirLFnsigsRetmapKeys(ks any, fnSigs any, m any) any {
	if (ks == nil) {
		return m
	} else {
		k := alHead(ks)
		sig := xaSbGetVal(k, fnSigs)
		return xaAirLFnsigsRetmapKeys(alTail(ks), fnSigs, xaSbPut(k, nth(1, sig), m))
	}
}

// Project the module `fn-sigs` table down to a `name -> retcnt` map for return-arity inference.
func xaAirLFnsigsToRetmap(fnSigs any) any {
	return xaAirLFnsigsRetmapKeys(mapKeys(fnSigs), fnSigs, map[any]any{})
}

// Check whether a symbol name denotes any recognized builtin or primitive (used for first-class builtin
// closure references and purity checks).
func xaAirLBuiltinSymP(hn any) any {
	return ((!(xaAirLPredKind(hn) == nil)) ||
		(!(xaAirLCmpOp(hn) == nil)) ||
		(!(xaAirLUnaryHOp(hn) == nil)) ||
		(!(xaAirLCompoundPairOps(hn) == nil)) ||
		(!(xaAirLBinaryHOp(hn) == nil)) ||
		(!(xaAirLTernaryHOp(hn) == nil)) ||
		(!(xaAirLRtBuiltin(hn) == nil)) ||
		alEqual(hn, "+") ||
		alEqual(hn, "-") ||
		alEqual(hn, "*") ||
		alEqual(hn, "/") ||
		alEqual(hn, "fx-") ||
		alEqual(hn, "list") ||
		alEqual(hn, "vec") ||
		alEqual(hn, "map") ||
		alEqual(hn, "cat") ||
		alEqual(hn, "string-append") ||
		alEqual(hn, "not") ||
		alEqual(hn, "null") ||
		alEqual(hn, "error") ||
		alEqual(hn, "__xa_contract_fail"))
}

// Main AST expression lowering entry: emit constants, resolve variables/functions/builtins as values, or
// dispatch list forms to `xa-air-l-eval-call`.
func xaAirLEval(expr any, env any, inTail any, wantMv any, kstk any, st any) any {
	if (expr == nil) {
		r := xaAirLEmitNil(st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
	} else if (alEq(expr, true) && (xaSbHasP("t", env) == nil)) {
		r := xaAirLEmitT(st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
	} else if numberp(expr) {
		r := xaAirLEmitInt(expr, st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
	} else if f64p(expr) {
		r := xaAirLEmitF64(expr, st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
	} else if stringp(expr) {
		r := xaAirLEmitStrConst(expr, st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
	} else if vecp(expr) {
		r := xaAirLEmitVecData(expr, st)
		return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
	} else if symbolp(expr) {
		nm := symbolToString(expr)
		isAlias := xaBiAliasP(nm)
		bnm := func() any { if alTruthy(isAlias) { return xaBiName(nm) }; return nm }()
		vh := func() any { if alTruthy(isAlias) { return nil }; return xaSbGetVal(nm, env) }()
		fh := func() any { if alTruthy(isAlias) { return nil }; return xaSbGetVal(nm, xaAirLStFnsigs(st)) }()
		if (!(vh == nil)) {
			return xaAirLReturn([]any{alSym("ok"), xaAirLLookupVar(vh, st)}, inTail, wantMv, kstk, st)
		} else if (!(fh == nil)) {
			fcaps := nth(2, fh)
			attrs := xaAirLCapsAttrs(fcaps)
			st0 := xaAirLStAddCap(st, fcaps)
			r := xaAirLEmit1Attrs("clo", "val", "h.clo.new", []any{[]any{alSym("imm-sym"), nm}}, attrs, st0)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
		} else if (alTruthy(xaAirLBuiltinSymP(bnm)) && alTruthy(xaAirLInlineOnlyBuiltinP(bnm))) {
			lr := xaAirLLowerLambda(
				[]any{alSym("__xa_fp_x")},
				[]any{[]any{alSym(alCat("__xa_b_", bnm)), alSym("__xa_fp_x")}},
				nil,
				st,
			)
			if alTruthy(xaAirErrP(alHead(lr))) {
				return xaAirLCont([]any{alSym("err"), alTail(alHead(lr))}, kstk, alTail(lr))
			} else {
				return xaAirLReturn([]any{alSym("ok"), alTail(alHead(lr))}, inTail, wantMv, kstk, alTail(lr))
			}
		} else if alTruthy(xaAirLBuiltinSymP(bnm)) {
			bi := xaAirLRtBuiltin(bnm)
			cap0 := func() any { if (bi == nil) { return xaOpRequiredCap(bnm) }; return nth(3, bi) }()
			cap_2 := func() any { if (alEqual(cap0, "dyn") && alTruthy(xaAirLPureCloOkP(st))) { return nil }; return cap0 }()
			attrs := func() any { if (cap_2 == nil) { return nil }; return []any{[]any{"cap", cap_2}} }()
			st0 := func() any { if (cap_2 == nil) { return st }; return xaAirLStAddCap(st, xaAirCapBit(cap_2)) }()
			r := xaAirLEmit1Attrs("clo", "val", "h.clo.new", []any{[]any{alSym("imm-sym"), nm}}, attrs, st0)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
		} else if alEqual(nm, "t") {
			r := xaAirLEmitT(st)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
		} else if alEqual(nm, "nil") {
			r := xaAirLEmitNil(st)
			return xaAirLReturn([]any{alSym("ok"), alHead(r)}, inTail, wantMv, kstk, alTail(r))
		} else {
			return xaAirLCont([]any{alSym("err"), alCat("Unbound variable: ", nm)}, kstk, st)
		}
	} else if pairp(expr) {
		return xaAirLEvalCall(expr, env, inTail, wantMv, kstk, st)
	} else {
		return xaAirLCont([]any{alSym("err"), "air-lower: unsupported expression form"}, kstk, st)
	}
}

// Identify continuation frame tags that simply propagate an already-terminated (`term`) control-flow
// result upward without emitting dead code.
func xaAirLContTermPassP(tag any) any {
	return (alEq(tag, alSym("seq")) ||
		alEq(tag, alSym("args-next")) ||
		alEq(tag, alSym("thread-step")) ||
		alEq(tag, alSym("let-rhs")) ||
		alEq(tag, alSym("letstar-rhs")) ||
		alEq(tag, alSym("mvlet-prod")) ||
		alEq(tag, alSym("setq-val")) ||
		alEq(tag, alSym("cond-val")) ||
		alEq(tag, alSym("cond-null")) ||
		alEq(tag, alSym("cond-cmp-l")) ||
		alEq(tag, alSym("cond-cmp-r")) ||
		alEq(tag, alSym("cond-is")) ||
		alEq(tag, alSym("cond-plain-vec-p")) ||
		alEq(tag, alSym("cond-raw-struct-p")) ||
		alEq(tag, alSym("cond-seq")) ||
		alEq(tag, alSym("cond-env-exit")) ||
		alEq(tag, alSym("cond-let-rhs")) ||
		alEq(tag, alSym("cond-letstar-rhs")) ||
		alEq(tag, alSym("case-subj")) ||
		alEq(tag, alSym("ret-val-done")) ||
		alEq(tag, alSym("val-null")) ||
		alEq(tag, alSym("val-is")) ||
		alEq(tag, alSym("val-cmp")) ||
		alEq(tag, alSym("bin-with-val")) ||
		alEq(tag, alSym("pair2")) ||
		alEq(tag, alSym("plain-vec-p")) ||
		alEq(tag, alSym("raw-struct-p")))
}

// Lower `__xa_plain_vec_p`: return `t` iff `v` is a tag-5 boxed vector with subtag 104 (excluding raw structs
// 120/152). The vec-family test uses `h.is` and the subtag read goes through an `h.refine (kind vec)` justified
// by it, so the `-5` header offset stays inside a verified AIR-H kind window.
func xaAirLEmitPlainVecP(v any, inTail any, wantMv any, rem any, st any) any {
	kr := xaAirLEmit1(
		"pvk",
		"b1",
		"h.is",
		[]any{[]any{alSym("imm-kind"), "vec"}, []any{alSym("var"), v}},
		st,
	)
	bh := xaAirLFreshBlk("pvh_", alTail(kr))
	bok := xaAirLFreshBlk("pvo_", alTail(bh))
	bf := xaAirLFreshBlk("pvf_", alTail(bok))
	bj := xaAirLFreshBlk("pvj_", alTail(bf))
	st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(kr), alHead(bh), alHead(bf), alTail(bj)), alTail(bj))
	st2 := xaAirLOpenBlkMut(alHead(bh), nil, nil, st1)
	vvr := xaAirLEmit1(
		"pvv",
		"val",
		"h.refine",
		[]any{[]any{alSym("var"), v}, []any{alSym("imm-fact"), []any{"kind", "vec"}}},
		st2,
	)
	hdr := xaAirLEmit1(
		"pvhd",
		"i64",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "i64"},
			[]any{alSym("var"), alHead(vvr)},
			[]any{alSym("imm-i"), -5},
		},
		alTail(vvr),
	)
	subr := xaAirLEmit1(
		"pvsb",
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(hdr)}, []any{alSym("imm-i"), 248}},
		alTail(hdr),
	)
	i104 := xaAirLEmit1(
		"pv104",
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 104}},
		alTail(subr),
	)
	st3 := xaAirLCloseBlk(xaAirLBrTerm(alHead(i104), alHead(bok), alHead(bf), alTail(i104)), alTail(i104))
	st4 := xaAirLOpenBlkMut(alHead(bok), nil, nil, st3)
	tvr := xaAirLEmitT(st4)
	st5 := xaAirLCloseBlk(xaAirLJumpTerm(alHead(bj), []any{alHead(tvr)}, alTail(tvr)), alTail(tvr))
	st6 := xaAirLOpenBlkMut(alHead(bf), nil, nil, st5)
	nvr := xaAirLEmitNil(st6)
	st7 := xaAirLCloseBlk(xaAirLJumpTerm(alHead(bj), []any{alHead(nvr)}, alTail(nvr)), alTail(nvr))
	vr := xaAirLFreshValsLoop("mr_", 1, st7, nil)
	pnames := alHead(vr)
	jparams := xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(pnames, nil), nil)
	st8 := xaAirLOpenBlkMut(alHead(bj), jparams, nil, alTail(vr))
	return xaAirLReturn([]any{alSym("ok"), alHead(pnames)}, inTail, wantMv, rem, st8)
}

// Lower `__xa_raw_{f64,i64}_struct_p`: emit short-circuiting kind (`h.is`, foldable by facts), exact header size
// (`8 * (nf + 2)` bytes, i.e. `nf + 1` slots) and slot-0 tag checks, reading the object directly; returns `t` or `nil`.
// The header and slot reads go through an `h.refine` justified by the kind test just branched on, so their negative
// and positive offsets stay in bounds for `xa-air-verify-mod` even when `v` still carries a disjoint static kind.
func xaAirLEmitRawStructP(v any, sub any, nf any, tagSym any, inTail any, wantMv any, rem any, st any) any {
	kindStr := func() any { if (sub == 120) { return "raw-f64-struct" }; return "raw-i64-struct" }()
	kr := xaAirLEmit1(
		"rk",
		"b1",
		"h.is",
		[]any{[]any{alSym("imm-kind"), kindStr}, []any{alSym("var"), v}},
		st,
	)
	bl := xaAirLFreshBlk("rsl_", alTail(kr))
	bt := xaAirLFreshBlk("rst_", alTail(bl))
	bok := xaAirLFreshBlk("rso_", alTail(bt))
	bf := xaAirLFreshBlk("rsf_", alTail(bok))
	bj := xaAirLFreshBlk("rsj_", alTail(bf))
	st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(kr), alHead(bl), alHead(bf), alTail(bj)), alTail(bj))
	st2 := xaAirLOpenBlkMut(alHead(bl), nil, nil, st1)
	vvr := xaAirLEmit1(
		"rsv",
		"val",
		"h.refine",
		[]any{[]any{alSym("var"), v}, []any{alSym("imm-fact"), []any{"kind", kindStr}}},
		st2,
	)
	sv := alHead(vvr)
	hdr := xaAirLEmit1(
		"rhd",
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), sv}, []any{alSym("imm-i"), -5}},
		alTail(vvr),
	)
	szr := xaAirLEmit1(
		"rsz",
		"i64",
		"l.shr",
		[]any{[]any{alSym("var"), alHead(hdr)}, []any{alSym("imm-i"), 8}},
		alTail(hdr),
	)
	lck := xaAirLEmit1(
		"rlk",
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(szr)}, []any{alSym("imm-i"), alWrap((8 * alWrap((nf + 2))))}},
		alTail(szr),
	)
	st3 := xaAirLCloseBlk(xaAirLBrTerm(alHead(lck), alHead(bt), alHead(bf), alTail(lck)), alTail(lck))
	st4 := xaAirLOpenBlkMut(alHead(bt), nil, nil, st3)
	t0r := xaAirLEmit1(
		"rt0_",
		"val",
		"l.load",
		[]any{[]any{alSym("imm-type"), "val"}, []any{alSym("var"), sv}, []any{alSym("imm-i"), 3}},
		st4,
	)
	tgr := xaAirLQuoteEval(tagSym, alTail(t0r))
	tck := xaAirLEmit1(
		"rtk",
		"b1",
		"h.eq",
		[]any{[]any{alSym("var"), alHead(t0r)}, []any{alSym("var"), alHead(tgr)}},
		alTail(tgr),
	)
	st5 := xaAirLCloseBlk(xaAirLBrTerm(alHead(tck), alHead(bok), alHead(bf), alTail(tck)), alTail(tck))
	st6 := xaAirLOpenBlkMut(alHead(bok), nil, nil, st5)
	tvr := xaAirLEmitT(st6)
	st7 := xaAirLCloseBlk(xaAirLJumpTerm(alHead(bj), []any{alHead(tvr)}, alTail(tvr)), alTail(tvr))
	st8 := xaAirLOpenBlkMut(alHead(bf), nil, nil, st7)
	nvr := xaAirLEmitNil(st8)
	st9 := xaAirLCloseBlk(xaAirLJumpTerm(alHead(bj), []any{alHead(nvr)}, alTail(nvr)), alTail(nvr))
	vr := xaAirLFreshValsLoop("mr_", 1, st9, nil)
	pnames := alHead(vr)
	jparams := xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(pnames, nil), nil)
	st10 := xaAirLOpenBlkMut(alHead(bj), jparams, nil, alTail(vr))
	return xaAirLReturn([]any{alSym("ok"), alHead(pnames)}, inTail, wantMv, rem, st10)
}

// Tail-recursive continuation-machine dispatcher resuming every suspended lowering step
// (`seq`, args, `->>`, bindings, `setq`, `while`, conditionals, `with-arena`, `catch-return`).
func xaAirLCont(vres any, kstk any, st any) any {
	if (kstk == nil) {
		return alCons(vres, st)
	} else if alEq(alHead(vres), alSym("err")) {
		return alCons(vres, st)
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		tag := alHead(fr)
		if (alEq(alHead(vres), alSym("term")) && alTruthy(xaAirLContTermPassP(tag))) {
			return xaAirLCont(vres, rem, st)
		} else if alEq(tag, alSym("restore-mkeys")) {
			st1 := xaAirLStSetMut(st, nth(1, fr), xaAirLStMutvals(st), xaAirLStMutid(st))
			return xaAirLCont(vres, rem, st1)
		} else if alEq(tag, alSym("uniq-mark")) {
			return xaAirLCont(
				vres,
				rem,
				func() any { if (alEq(alHead(vres), alSym("ok")) && stringp(nth(1, vres))) { return xaAirLUniqPend(st, nth(1, vres), nth(1, fr)) }; return st }(),
			)
		} else if alEq(tag, alSym("seq")) {
			return xaAirLEvalSeq(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), rem, st)
		} else if alEq(tag, alSym("args-next")) {
			todo := nth(1, fr)
			env := nth(2, fr)
			done := alCons(nth(1, vres), nth(3, fr))
			ctag := nth(4, fr)
			cdata := nth(5, fr)
			lastVs := nth(6, fr)
			if (todo == nil) {
				return xaAirLFinishArgs(ctag, cdata, xaAppendFast(reverse(done), lastVs), env, rem, st)
			} else {
				return xaAirLEval(
					alHead(todo),
					env,
					nil,
					1,
					alCons([]any{alSym("args-next"), alTail(todo), env, done, ctag, cdata, lastVs}, rem),
					st,
				)
			}
		} else if alEq(tag, alSym("thread-step")) {
			steps := nth(1, fr)
			env := nth(2, fr)
			inTail := nth(3, fr)
			wantMv := nth(4, fr)
			step := alHead(steps)
			rsteps := alTail(steps)
			if (rsteps == nil) {
				return xaAirLEvalThreadStep(step, nth(1, vres), env, inTail, wantMv, rem, st)
			} else {
				return xaAirLEvalThreadStep(
					step,
					nth(1, vres),
					env,
					nil,
					1,
					alCons([]any{alSym("thread-step"), rsteps, env, inTail, wantMv}, rem),
					st,
				)
			}
		} else if alEq(tag, alSym("let-rhs")) {
			nm := nth(1, fr)
			todo := nth(2, fr)
			done := alCons(alCons(nm, nth(1, vres)), nth(3, fr))
			body := nth(4, fr)
			env := nth(5, fr)
			inTail := nth(6, fr)
			wantMv := nth(7, fr)
			if (todo == nil) {
				oldMkeys := xaAirLStMutkeys(st)
				br := xaAirLBindParallelEnvSt(reverse(done), env, st)
				nenv := alHead(br)
				st1 := alTail(br)
				rem1 := func() any { if (xaListLen(xaAirLStMutkeys(st1)) == xaListLen(oldMkeys)) { return rem }; return alCons([]any{alSym("restore-mkeys"), oldMkeys}, rem) }()
				return xaAirLEvalSeq(body, nenv, inTail, wantMv, rem1, st1)
			} else {
				bn := xaAirLLetBindName(alHead(todo))
				return xaAirLEval(
					nth(1, bn),
					env,
					nil,
					1,
					alCons([]any{alSym("let-rhs"), alHead(bn), alTail(todo), done, body, env, inTail, wantMv}, rem),
					st,
				)
			}
		} else if alEq(tag, alSym("letstar-rhs")) {
			nm := nth(1, fr)
			todo := nth(2, fr)
			body := nth(3, fr)
			br := xaAirLBindLex(nm, nth(1, vres), nth(4, fr), st)
			nenv := alHead(br)
			st1 := alTail(br)
			inTail := nth(5, fr)
			wantMv := nth(6, fr)
			if (todo == nil) {
				return xaAirLEvalSeq(body, nenv, inTail, wantMv, rem, st1)
			} else {
				bn := xaAirLLetBindName(alHead(todo))
				if (bn == nil) {
					return xaAirLCont([]any{alSym("err"), "air-lower: malformed let* binding"}, rem, st1)
				} else {
					return xaAirLEval(
						nth(1, bn),
						nenv,
						nil,
						1,
						alCons([]any{alSym("letstar-rhs"), alHead(bn), alTail(todo), body, nenv, inTail, wantMv}, rem),
						st1,
					)
				}
			}
		} else if alEq(tag, alSym("mvlet-prod")) {
			vars := nth(1, fr)
			nv := nth(2, fr)
			body := nth(3, fr)
			env := nth(4, fr)
			inTail := nth(5, fr)
			wantMv := nth(6, fr)
			pr := xaAirLResToVars(vres, nv, st)
			oldMkeys := xaAirLStMutkeys(alTail(pr))
			br := xaAirLBindMvEnvSt(vars, alHead(pr), env, alTail(pr))
			nenv := alHead(br)
			st1 := alTail(br)
			rem1 := func() any { if (xaListLen(xaAirLStMutkeys(st1)) == xaListLen(oldMkeys)) { return rem }; return alCons([]any{alSym("restore-mkeys"), oldMkeys}, rem) }()
			return xaAirLEvalSeq(body, nenv, inTail, wantMv, rem1, st1)
		} else if alEq(tag, alSym("setq-val")) {
			mkey := nth(1, fr)
			inTail := nth(2, fr)
			wantMv := nth(3, fr)
			v := nth(1, vres)
			st1 := xaAirLStSetMut(
				st,
				xaAirLStMutkeys(st),
				xaSbPut(mkey, v, xaAirLStMutvals(st)),
				xaAirLStMutid(st),
			)
			return xaAirLReturn([]any{alSym("ok"), v}, inTail, wantMv, rem, st1)
		} else if alEq(tag, alSym("while-after-cond")) {
			if alEq(alHead(vres), alSym("term")) {
				return xaAirLCont(vres, rem, st)
			} else {
				bodyB := nth(1, fr)
				exitB := nth(2, fr)
				body := nth(3, fr)
				inTail := nth(5, fr)
				wantMv := nth(6, fr)
				hdrB := nth(7, fr)
				rinfo := nth(1, vres)
				ht := nth(2, vres)
				hf := nth(3, vres)
				tenv := nth(4, vres)
				fenv := nth(5, vres)
				if alTruthy(ht) {
					st1 := xaAirLOpenBlkMut(bodyB, nil, nil, st)
					ar := xaAirLApplyRefine(bodyB, rinfo, tenv, st1)
					return xaAirLEvalSeq(
						body,
						alHead(ar),
						nil,
						1,
						alCons([]any{alSym("while-after-body"), hdrB, exitB, hf, inTail, wantMv, fenv, rinfo}, rem),
						alTail(ar),
					)
				} else if alTruthy(hf) {
					st1 := xaAirLOpenBlkMut(exitB, nil, nil, st)
					ar := xaAirLApplyRefine(exitB, rinfo, fenv, st1)
					nr := xaAirLEmitNil(alTail(ar))
					return xaAirLReturn([]any{alSym("ok"), alHead(nr)}, inTail, wantMv, rem, alTail(nr))
				} else {
					return xaAirLCont([]any{alSym("term")}, rem, st)
				}
			}
		} else if alEq(tag, alSym("while-after-body")) {
			hdrB := nth(1, fr)
			exitB := nth(2, fr)
			hf := nth(3, fr)
			inTail := nth(4, fr)
			wantMv := nth(5, fr)
			st1 := func() any { if alEq(alHead(vres), alSym("term")) { return st }; return xaAirLCloseBlk(xaAirLJumpTerm(hdrB, nil, st), st) }()
			if (hf == nil) {
				return xaAirLCont([]any{alSym("term")}, rem, st1)
			} else {
				st2 := xaAirLOpenBlkMut(exitB, nil, nil, st1)
				nr := xaAirLEmitNil(st2)
				return xaAirLReturn([]any{alSym("ok"), alHead(nr)}, inTail, wantMv, rem, alTail(nr))
			}
		} else if alEq(tag, alSym("cond-swap")) {
			if alEq(alHead(vres), alSym("term")) {
				return xaAirLCont(vres, rem, st)
			} else {
				return xaAirLCont(
					[]any{alSym("cond-done"), nth(1, vres), nth(3, vres), nth(2, vres), nth(5, vres), nth(4, vres)},
					rem,
					st,
				)
			}
		} else if alEq(tag, alSym("cond-val")) {
			tv := nth(1, vres)
			tb := nth(1, fr)
			fb := nth(2, fr)
			env := nth(3, fr)
			rsym := func() any { if (xaListLen(fr) > 4) { return nth(4, fr) }; return nil }()
			okind := func() any { if (xaListLen(fr) > 5) { return nth(5, fr) }; return nil }()
			rc := xaAirLEmit1("c", "b1", "h.null?", []any{[]any{alSym("var"), tv}}, st)
			st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(rc), fb, tb, alTail(rc)), alTail(rc))
			rinfo := func() any { if ((!(rsym == nil)) && (!(okind == nil))) { return []any{tb, rsym, tv, okind} }; return nil }()
			return xaAirLCont([]any{alSym("cond-done"), rinfo, true, true, env, env}, rem, st1)
		} else if alEq(tag, alSym("cond-null")) {
			tv := nth(1, vres)
			tb := nth(1, fr)
			fb := nth(2, fr)
			env := nth(3, fr)
			rsym := func() any { if (xaListLen(fr) > 4) { return nth(4, fr) }; return nil }()
			okind := func() any { if (xaListLen(fr) > 5) { return nth(5, fr) }; return nil }()
			rc := xaAirLEmit1("c", "b1", "h.null?", []any{[]any{alSym("var"), tv}}, st)
			st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(rc), tb, fb, alTail(rc)), alTail(rc))
			rinfo := func() any { if ((!(rsym == nil)) && (!(okind == nil))) { return []any{fb, rsym, tv, okind} }; return nil }()
			return xaAirLCont([]any{alSym("cond-done"), rinfo, true, true, env, env}, rem, st1)
		} else if alEq(tag, alSym("cond-plain-vec-p")) {
			refSym := nth(1, fr)
			tb := nth(2, fr)
			fb := nth(3, fr)
			env := nth(4, fr)
			va := nth(1, vres)
			kr := xaAirLEmit1(
				"pvk",
				"b1",
				"h.is",
				[]any{[]any{alSym("imm-kind"), "vec"}, []any{alSym("var"), va}},
				st,
			)
			bh := xaAirLFreshBlk("pvh_", alTail(kr))
			st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(kr), alHead(bh), fb, alTail(bh)), alTail(bh))
			st2 := xaAirLOpenBlkMut(alHead(bh), nil, nil, st1)
			vvr := xaAirLEmit1(
				"pvv",
				"val",
				"h.refine",
				[]any{[]any{alSym("var"), va}, []any{alSym("imm-fact"), []any{"kind", "vec"}}},
				st2,
			)
			hdr := xaAirLEmit1(
				"pvhd",
				"i64",
				"l.load",
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), alHead(vvr)},
					[]any{alSym("imm-i"), -5},
				},
				alTail(vvr),
			)
			subr := xaAirLEmit1(
				"pvsb",
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(hdr)}, []any{alSym("imm-i"), 248}},
				alTail(hdr),
			)
			i104 := xaAirLEmit1(
				"pv104",
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 104}},
				alTail(subr),
			)
			st3 := xaAirLCloseBlk(xaAirLBrTerm(alHead(i104), tb, fb, alTail(i104)), alTail(i104))
			rinfo := func() any { if (refSym == nil) { return nil }; return []any{tb, refSym, va, "vec"} }()
			return xaAirLCont([]any{alSym("cond-done"), rinfo, true, true, env, env}, rem, st3)
		} else if alEq(tag, alSym("cond-raw-struct-p")) {
			sub := nth(1, fr)
			nf := nth(2, fr)
			tagSym := nth(3, fr)
			refSym := nth(4, fr)
			tb := nth(5, fr)
			fb := nth(6, fr)
			env := nth(7, fr)
			va := nth(1, vres)
			kindStr := func() any { if (sub == 120) { return "raw-f64-struct" }; return "raw-i64-struct" }()
			kr := xaAirLEmit1(
				"rk",
				"b1",
				"h.is",
				[]any{[]any{alSym("imm-kind"), kindStr}, []any{alSym("var"), va}},
				st,
			)
			bl := xaAirLFreshBlk("rsl_", alTail(kr))
			bt := xaAirLFreshBlk("rst_", alTail(bl))
			st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(kr), alHead(bl), fb, alTail(bt)), alTail(bt))
			st2 := xaAirLOpenBlkMut(alHead(bl), nil, nil, st1)
			vvr := xaAirLEmit1(
				"rsv",
				"val",
				"h.refine",
				[]any{[]any{alSym("var"), va}, []any{alSym("imm-fact"), []any{"kind", kindStr}}},
				st2,
			)
			sv := alHead(vvr)
			hdr := xaAirLEmit1(
				"rhd",
				"i64",
				"l.load",
				[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), sv}, []any{alSym("imm-i"), -5}},
				alTail(vvr),
			)
			szr := xaAirLEmit1(
				"rsz",
				"i64",
				"l.shr",
				[]any{[]any{alSym("var"), alHead(hdr)}, []any{alSym("imm-i"), 8}},
				alTail(hdr),
			)
			lck := xaAirLEmit1(
				"rlk",
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(szr)}, []any{alSym("imm-i"), alWrap((8 * alWrap((nf + 2))))}},
				alTail(szr),
			)
			st3 := xaAirLCloseBlk(xaAirLBrTerm(alHead(lck), alHead(bt), fb, alTail(lck)), alTail(lck))
			st4 := xaAirLOpenBlkMut(alHead(bt), nil, nil, st3)
			t0r := xaAirLEmit1(
				"rt0_",
				"val",
				"l.load",
				[]any{[]any{alSym("imm-type"), "val"}, []any{alSym("var"), sv}, []any{alSym("imm-i"), 3}},
				st4,
			)
			tgr := xaAirLQuoteEval(tagSym, alTail(t0r))
			tck := xaAirLEmit1(
				"rtk",
				"b1",
				"h.eq",
				[]any{[]any{alSym("var"), alHead(t0r)}, []any{alSym("var"), alHead(tgr)}},
				alTail(tgr),
			)
			st5 := xaAirLCloseBlk(xaAirLBrTerm(alHead(tck), tb, fb, alTail(tck)), alTail(tck))
			rinfo := func() any { if (refSym == nil) { return nil }; return []any{tb, refSym, va, kindStr} }()
			return xaAirLCont([]any{alSym("cond-done"), rinfo, true, true, env, env}, rem, st5)
		} else if alEq(tag, alSym("cond-cmp-l")) {
			cop := nth(1, fr)
			e2 := nth(2, fr)
			env := nth(3, fr)
			tb := nth(4, fr)
			fb := nth(5, fr)
			return xaAirLEval(
				e2,
				env,
				nil,
				1,
				alCons([]any{alSym("cond-cmp-r"), cop, nth(1, vres), tb, fb, env}, rem),
				st,
			)
		} else if alEq(tag, alSym("cond-cmp-r")) {
			cop := nth(1, fr)
			v1 := nth(2, fr)
			v2 := nth(1, vres)
			tb := nth(3, fr)
			fb := nth(4, fr)
			env := nth(5, fr)
			rc := xaAirLEmit1("c", "b1", cop, []any{[]any{alSym("var"), v1}, []any{alSym("var"), v2}}, st)
			st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(rc), tb, fb, alTail(rc)), alTail(rc))
			return xaAirLCont([]any{alSym("cond-done"), nil, true, true, env, env}, rem, st1)
		} else if alEq(tag, alSym("cond-is")) {
			pk := nth(1, fr)
			refSym := nth(2, fr)
			tb := nth(3, fr)
			fb := nth(4, fr)
			env := nth(5, fr)
			va := nth(1, vres)
			rc := xaAirLEmit1("c", "b1", "h.is", []any{[]any{alSym("imm-kind"), pk}, []any{alSym("var"), va}}, st)
			st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(rc), tb, fb, alTail(rc)), alTail(rc))
			rinfo := func() any { if (refSym == nil) { return nil }; return []any{tb, refSym, va, pk} }()
			return xaAirLCont([]any{alSym("cond-done"), rinfo, true, true, env, env}, rem, st1)
		} else if alEq(tag, alSym("cond-and-next")) {
			if alEq(alHead(vres), alSym("term")) {
				return xaAirLCont(vres, rem, st)
			} else if (nth(2, vres) == nil) {
				return xaAirLCont([]any{alSym("cond-done"), nil, nil, nth(3, vres), nth(3, fr), nth(3, fr)}, rem, st)
			} else {
				nxt := nth(1, fr)
				args := nth(2, fr)
				env := nth(3, fr)
				tb := nth(4, fr)
				fb := nth(5, fr)
				at := nth(6, fr)
				af := nth(7, fr)
				rinfo := nth(1, vres)
				hadF := nth(3, vres)
				st1 := xaAirLOpenBlkMut(nxt, nil, nil, st)
				ar := xaAirLApplyRefine(nxt, rinfo, nth(4, vres), st1)
				env1 := alHead(ar)
				st2 := alTail(ar)
				if (alTail(args) == nil) {
					return xaAirLEvalCond(
						alHead(args),
						env1,
						tb,
						fb,
						at,
						nil,
						alCons([]any{alSym("cond-join-hf"), hadF, env}, rem),
						st2,
					)
				} else {
					br := xaAirLFreshBlk("and_", st2)
					nxt2 := alHead(br)
					return xaAirLEvalCond(
						alHead(args),
						env1,
						nxt2,
						fb,
						true,
						nil,
						alCons([]any{alSym("cond-and-next"), nxt2, alTail(args), env1, tb, fb, at, af}, alCons([]any{alSym("cond-join-hf"), hadF, env}, rem)),
						alTail(br),
					)
				}
			}
		} else if alEq(tag, alSym("cond-or-next")) {
			if alEq(alHead(vres), alSym("term")) {
				return xaAirLCont(vres, rem, st)
			} else if (nth(3, vres) == nil) {
				return xaAirLCont([]any{alSym("cond-done"), nil, nth(2, vres), nil, nth(3, fr), nth(3, fr)}, rem, st)
			} else {
				nxt := nth(1, fr)
				args := nth(2, fr)
				env := nth(3, fr)
				tb := nth(4, fr)
				fb := nth(5, fr)
				at := nth(6, fr)
				af := nth(7, fr)
				rinfo := nth(1, vres)
				hadT := nth(2, vres)
				st1 := xaAirLOpenBlkMut(nxt, nil, nil, st)
				ar := xaAirLApplyRefine(nxt, rinfo, nth(5, vres), st1)
				env1 := alHead(ar)
				st2 := alTail(ar)
				if (alTail(args) == nil) {
					return xaAirLEvalCond(
						alHead(args),
						env1,
						tb,
						fb,
						nil,
						af,
						alCons([]any{alSym("cond-join-ht"), hadT, env}, rem),
						st2,
					)
				} else {
					br := xaAirLFreshBlk("or_", st2)
					nxt2 := alHead(br)
					return xaAirLEvalCond(
						alHead(args),
						env1,
						tb,
						nxt2,
						nil,
						true,
						alCons([]any{alSym("cond-or-next"), nxt2, alTail(args), env1, tb, fb, at, af}, alCons([]any{alSym("cond-join-ht"), hadT, env}, rem)),
						alTail(br),
					)
				}
			}
		} else if alEq(tag, alSym("cond-join-hf")) {
			hadF := nth(1, fr)
			origEnv := nth(2, fr)
			if alEq(alHead(vres), alSym("term")) {
				if alTruthy(hadF) {
					return xaAirLCont([]any{alSym("cond-done"), nil, nil, true, origEnv, origEnv}, rem, st)
				} else {
					return xaAirLCont(vres, rem, st)
				}
			} else {
				return xaAirLCont(
					[]any{
						alSym("cond-done"),
						nth(1, vres),
						nth(2, vres),
						alOr(hadF, func() any { return nth(3, vres) }),
						nth(4, vres),
						origEnv,
					},
					rem,
					st,
				)
			}
		} else if alEq(tag, alSym("cond-join-ht")) {
			hadT := nth(1, fr)
			origEnv := nth(2, fr)
			if alEq(alHead(vres), alSym("term")) {
				if alTruthy(hadT) {
					return xaAirLCont([]any{alSym("cond-done"), nil, true, nil, origEnv, origEnv}, rem, st)
				} else {
					return xaAirLCont(vres, rem, st)
				}
			} else {
				return xaAirLCont(
					[]any{
						alSym("cond-done"),
						nth(1, vres),
						alOr(hadT, func() any { return nth(2, vres) }),
						nth(3, vres),
						origEnv,
						nth(5, vres),
					},
					rem,
					st,
				)
			}
		} else if alEq(tag, alSym("cond-seq")) {
			return xaAirLEvalCondBody(
				nth(1, fr),
				nth(2, fr),
				nth(3, fr),
				nth(4, fr),
				nth(5, fr),
				nth(6, fr),
				nth(7, fr),
				rem,
				st,
			)
		} else if alEq(tag, alSym("cond-env-exit")) {
			return xaAirLCont(
				[]any{alSym("cond-done"), nil, nth(2, vres), nth(3, vres), nth(1, fr), nth(1, fr)},
				rem,
				st,
			)
		} else if alEq(tag, alSym("cond-let-rhs")) {
			todo := nth(2, fr)
			done := alCons(alCons(nth(1, fr), nth(1, vres)), nth(3, fr))
			env := nth(5, fr)
			if (todo == nil) {
				br := xaAirLBindParallelEnvSt(reverse(done), env, st)
				return xaAirLEvalCondBody(
					nth(4, fr),
					alHead(br),
					nth(6, fr),
					nth(7, fr),
					nth(8, fr),
					nth(9, fr),
					env,
					rem,
					alTail(br),
				)
			} else {
				bn := xaAirLLetBindName(alHead(todo))
				return xaAirLEval(
					nth(1, bn),
					env,
					nil,
					1,
					alCons([]any{
						alSym("cond-let-rhs"),
						alHead(bn),
						alTail(todo),
						done,
						nth(4, fr),
						env,
						nth(6, fr),
						nth(7, fr),
						nth(8, fr),
						nth(9, fr),
					}, rem),
					st,
				)
			}
		} else if alEq(tag, alSym("cond-letstar-rhs")) {
			todo := nth(2, fr)
			br := xaAirLBindLex(nth(1, fr), nth(1, vres), nth(4, fr), st)
			nenv := alHead(br)
			st1 := alTail(br)
			if (todo == nil) {
				return xaAirLEvalCondBody(
					nth(3, fr),
					nenv,
					nth(5, fr),
					nth(6, fr),
					nth(7, fr),
					nth(8, fr),
					nth(9, fr),
					rem,
					st1,
				)
			} else {
				bn := xaAirLLetBindName(alHead(todo))
				return xaAirLEval(
					nth(1, bn),
					nenv,
					nil,
					1,
					alCons([]any{
						alSym("cond-letstar-rhs"),
						alHead(bn),
						alTail(todo),
						nth(3, fr),
						nenv,
						nth(5, fr),
						nth(6, fr),
						nth(7, fr),
						nth(8, fr),
						nth(9, fr),
					}, rem),
					st1,
				)
			}
		} else if alEq(tag, alSym("if-after-test")) {
			if alEq(alHead(vres), alSym("term")) {
				return xaAirLCont(vres, rem, st)
			} else {
				thnB := nth(1, fr)
				elsB := nth(2, fr)
				thn := nth(3, fr)
				els := nth(4, fr)
				inTail := nth(6, fr)
				wantMv := nth(7, fr)
				rinfo := nth(1, vres)
				ht := nth(2, vres)
				hf := nth(3, vres)
				tenv := nth(4, vres)
				fenv := nth(5, vres)
				if (alTruthy(ht) && alTruthy(hf)) {
					st1 := xaAirLOpenBlkMut(thnB, nil, nil, st)
					ar := xaAirLApplyRefine(thnB, rinfo, tenv, st1)
					return xaAirLEval(
						thn,
						alHead(ar),
						inTail,
						wantMv,
						alCons([]any{alSym("if-after-then"), elsB, els, fenv, rinfo, inTail, wantMv}, rem),
						alTail(ar),
					)
				} else if alTruthy(ht) {
					st1 := xaAirLOpenBlkMut(thnB, nil, nil, st)
					ar := xaAirLApplyRefine(thnB, rinfo, tenv, st1)
					return xaAirLEval(thn, alHead(ar), inTail, wantMv, rem, alTail(ar))
				} else if alTruthy(hf) {
					st1 := xaAirLOpenBlkMut(elsB, nil, nil, st)
					ar := xaAirLApplyRefine(elsB, rinfo, fenv, st1)
					return xaAirLEval(els, alHead(ar), inTail, wantMv, rem, alTail(ar))
				} else {
					return xaAirLCont([]any{alSym("term")}, rem, st)
				}
			}
		} else if alEq(tag, alSym("if-after-then")) {
			elsB := nth(1, fr)
			els := nth(2, fr)
			env := nth(3, fr)
			rinfo := nth(4, fr)
			inTail := nth(5, fr)
			wantMv := nth(6, fr)
			if (alTruthy(inTail) || alEq(alHead(vres), alSym("term"))) {
				st1 := xaAirLOpenBlkMut(elsB, nil, nil, st)
				ar := xaAirLApplyRefine(elsB, rinfo, env, st1)
				return xaAirLEval(
					els,
					alHead(ar),
					inTail,
					wantMv,
					alCons([]any{alSym("if-after-else"), nil, nil, wantMv}, rem),
					alTail(ar),
				)
			} else {
				brj := xaAirLFreshBlk("ifj_", st)
				jblk := alHead(brj)
				pr := xaAirLResToVars(vres, wantMv, alTail(brj))
				tvs := alHead(pr)
				st1 := xaAirLCloseBlk(xaAirLJumpResult(jblk, tvs, vres, wantMv, alTail(pr)), alTail(pr))
				st2 := xaAirLOpenBlkMut(elsB, nil, nil, st1)
				ar := xaAirLApplyRefine(elsB, rinfo, env, st2)
				return xaAirLEval(
					els,
					alHead(ar),
					nil,
					wantMv,
					alCons([]any{alSym("if-after-else"), jblk, true, wantMv}, rem),
					alTail(ar),
				)
			}
		} else if alEq(tag, alSym("if-after-else")) {
			jblk := nth(1, fr)
			thnJoined := nth(2, fr)
			wantMv := nth(3, fr)
			if (thnJoined == nil) {
				return xaAirLCont(vres, rem, st)
			} else if alEq(alHead(vres), alSym("term")) {
				return xaAirLOpenJoinReturn(jblk, wantMv, nil, rem, st)
			} else {
				pr := xaAirLResToVars(vres, wantMv, st)
				evs := alHead(pr)
				st1 := xaAirLCloseBlk(xaAirLJumpResult(jblk, evs, vres, wantMv, alTail(pr)), alTail(pr))
				return xaAirLOpenJoinReturn(jblk, wantMv, nil, rem, st1)
			}
		} else if alEq(tag, alSym("cond-after-test")) {
			if alEq(alHead(vres), alSym("term")) {
				inTail := nth(6, fr)
				wantMv := nth(7, fr)
				jblk := nth(8, fr)
				jcnt := nth(9, fr)
				if ((inTail == nil) && (jcnt > 0)) {
					return xaAirLOpenJoinReturn(jblk, wantMv, nil, rem, st)
				} else {
					return xaAirLCont(vres, rem, st)
				}
			} else {
				thnB := nth(1, fr)
				elsB := nth(2, fr)
				body := nth(3, fr)
				remcls := nth(4, fr)
				inTail := nth(6, fr)
				wantMv := nth(7, fr)
				jblk := nth(8, fr)
				jcnt := nth(9, fr)
				rinfo := nth(1, vres)
				ht := nth(2, vres)
				hf := nth(3, vres)
				tenv := nth(4, vres)
				fenv := nth(5, vres)
				if (alTruthy(ht) && alTruthy(hf)) {
					st1 := xaAirLOpenBlkMut(thnB, nil, nil, st)
					ar := xaAirLApplyRefine(thnB, rinfo, tenv, st1)
					return xaAirLEvalSeq(
						body,
						alHead(ar),
						inTail,
						wantMv,
						alCons([]any{alSym("cond-after-body"), elsB, remcls, fenv, rinfo, inTail, wantMv, jblk, jcnt}, rem),
						alTail(ar),
					)
				} else if alTruthy(ht) {
					st1 := xaAirLOpenBlkMut(thnB, nil, nil, st)
					ar := xaAirLApplyRefine(thnB, rinfo, tenv, st1)
					return xaAirLEvalSeq(
						body,
						alHead(ar),
						inTail,
						wantMv,
						alCons([]any{alSym("cond-def-end"), inTail, wantMv, jblk, jcnt}, rem),
						alTail(ar),
					)
				} else if alTruthy(hf) {
					st1 := xaAirLOpenBlkMut(elsB, nil, nil, st)
					ar := xaAirLApplyRefine(elsB, rinfo, fenv, st1)
					return xaAirLStepCondClause(remcls, alHead(ar), inTail, wantMv, jblk, jcnt, rem, alTail(ar))
				} else {
					return xaAirLCont([]any{alSym("term")}, rem, st)
				}
			}
		} else if alEq(tag, alSym("cond-after-body")) {
			elsB := nth(1, fr)
			remcls := nth(2, fr)
			env := nth(3, fr)
			rinfo := nth(4, fr)
			inTail := nth(5, fr)
			wantMv := nth(6, fr)
			jblk := nth(7, fr)
			jcnt := nth(8, fr)
			if (alTruthy(inTail) || alEq(alHead(vres), alSym("term"))) {
				st1 := xaAirLOpenBlkMut(elsB, nil, nil, st)
				ar := xaAirLApplyRefine(elsB, rinfo, env, st1)
				return xaAirLStepCondClause(remcls, alHead(ar), inTail, wantMv, jblk, jcnt, rem, alTail(ar))
			} else {
				pr := xaAirLResToVars(vres, wantMv, st)
				st1 := xaAirLCloseBlk(xaAirLJumpResult(jblk, alHead(pr), vres, wantMv, alTail(pr)), alTail(pr))
				st2 := xaAirLOpenBlkMut(elsB, nil, nil, st1)
				ar := xaAirLApplyRefine(elsB, rinfo, env, st2)
				return xaAirLStepCondClause(remcls, alHead(ar), nil, wantMv, jblk, alWrap((jcnt + 1)), rem, alTail(ar))
			}
		} else if alEq(tag, alSym("cond-1test")) {
			remcls := nth(1, fr)
			env := nth(2, fr)
			inTail := nth(3, fr)
			wantMv := nth(4, fr)
			jblk := nth(5, fr)
			jcnt := nth(6, fr)
			if alEq(alHead(vres), alSym("term")) {
				if ((inTail == nil) && (jcnt > 0)) {
					return xaAirLOpenJoinReturn(jblk, wantMv, nil, rem, st)
				} else {
					return xaAirLCont(vres, rem, st)
				}
			} else {
				tv := nth(1, vres)
				brh := xaAirLFreshBlk("ch1_", st)
				hblk := alHead(brh)
				brn := xaAirLFreshBlk("cn1_", alTail(brh))
				nblk := alHead(brn)
				rc := xaAirLEmit1("c", "b1", "h.null?", []any{[]any{alSym("var"), tv}}, alTail(brn))
				st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(rc), nblk, hblk, alTail(rc)), alTail(rc))
				st2 := xaAirLOpenBlkMut(hblk, nil, nil, st1)
				if alTruthy(inTail) {
					__th_1 := st2
					__th_2 := xaAirLFinishVal([]any{alSym("ok"), tv}, true, wantMv, __th_1)
					__th_3 := alTail(__th_2)
					__th_4 := xaAirLOpenBlkMut(nblk, nil, nil, __th_3)
					return xaAirLStepCondClause(remcls, env, true, wantMv, jblk, jcnt, rem, __th_4)
				} else {
					pr := xaAirLResToVars([]any{alSym("ok"), tv}, wantMv, st2)
					__th_1 := xaAirLCloseBlk(
						xaAirLJumpResult(jblk, alHead(pr), []any{alSym("ok"), tv}, wantMv, alTail(pr)),
						alTail(pr),
					)
					__th_2 := xaAirLOpenBlkMut(nblk, nil, nil, __th_1)
					return xaAirLStepCondClause(remcls, env, nil, wantMv, jblk, alWrap((jcnt + 1)), rem, __th_2)
				}
			}
		} else if (alEq(tag, alSym("cond-arm-end")) ||
			alEq(tag, alSym("cond-def-end")) ||
			alEq(tag, alSym("case-arm-end"))) {
			inTail := func() any { if alEq(tag, alSym("cond-arm-end")) { return nth(3, fr) }; return nth(1, fr) }()
			wantMv := func() any { if alEq(tag, alSym("cond-arm-end")) { return nth(4, fr) }; return nth(2, fr) }()
			jblk := func() any { if alEq(tag, alSym("cond-arm-end")) { return nth(5, fr) }; return nth(3, fr) }()
			jcnt := func() any { if alEq(tag, alSym("cond-arm-end")) { return nth(6, fr) }; return nth(4, fr) }()
			res := func() any { if alEq(tag, alSym("cond-arm-end")) { return nth(1, fr) }; return vres }()
			if alEq(alHead(res), alSym("term")) {
				if (jcnt == 0) {
					return xaAirLCont(res, rem, st)
				} else {
					return xaAirLOpenJoinReturn(jblk, wantMv, inTail, rem, st)
				}
			} else if (jcnt == 0) {
				return xaAirLReturn(res, inTail, wantMv, rem, st)
			} else {
				pr := xaAirLResToVars(res, wantMv, st)
				st1 := xaAirLCloseBlk(xaAirLJumpResult(jblk, alHead(pr), res, wantMv, alTail(pr)), alTail(pr))
				return xaAirLOpenJoinReturn(jblk, wantMv, inTail, rem, st1)
			}
		} else if alEq(tag, alSym("case-subj")) {
			cls := nth(1, fr)
			env := nth(2, fr)
			inTail := nth(3, fr)
			wantMv := nth(4, fr)
			subj := nth(1, vres)
			if (cls == nil) {
				nr := xaAirLEmitNil(st)
				return xaAirLReturn([]any{alSym("ok"), alHead(nr)}, inTail, wantMv, rem, alTail(nr))
			} else {
				plan := xaAirLCasePlan(cls)
				if (!(plan == nil)) {
					return xaAirLEmitCasePlan(subj, plan, env, inTail, wantMv, rem, st)
				} else {
					brj := xaAirLFreshBlk("csj_", st)
					return xaAirLStepCaseClause(cls, subj, env, inTail, wantMv, alHead(brj), 0, rem, alTail(brj))
				}
			}
		} else if alEq(tag, alSym("switch-after-arm")) {
			remArms := nth(1, fr)
			defB := nth(2, fr)
			defBody := nth(3, fr)
			env := nth(4, fr)
			inTail := nth(5, fr)
			wantMv := nth(6, fr)
			jblk := nth(7, fr)
			jcnt := nth(8, fr)
			if (alTruthy(inTail) || alEq(alHead(vres), alSym("term"))) {
				return xaAirLStepSwArm(remArms, defB, defBody, env, inTail, wantMv, jblk, jcnt, rem, st)
			} else {
				pr := xaAirLResToVars(vres, wantMv, st)
				st1 := xaAirLCloseBlk(xaAirLJumpResult(jblk, alHead(pr), vres, wantMv, alTail(pr)), alTail(pr))
				return xaAirLStepSwArm(remArms, defB, defBody, env, nil, wantMv, jblk, alWrap((jcnt + 1)), rem, st1)
			}
		} else if alEq(tag, alSym("case-after-keys")) {
			hitB := nth(1, fr)
			nxtB := nth(2, fr)
			body := nth(3, fr)
			remcls := nth(4, fr)
			subj := nth(5, fr)
			env := nth(6, fr)
			inTail := nth(7, fr)
			wantMv := nth(8, fr)
			jblk := nth(9, fr)
			jcnt := nth(10, fr)
			st1 := xaAirLOpenBlkMut(hitB, nil, nil, st)
			if (body == nil) {
				nr := xaAirLEmitNil(st1)
				return xaAirLReturn(
					[]any{alSym("ok"), alHead(nr)},
					inTail,
					wantMv,
					alCons([]any{alSym("case-after-body"), nxtB, remcls, subj, env, inTail, wantMv, jblk, jcnt}, rem),
					alTail(nr),
				)
			} else {
				return xaAirLEvalSeq(
					body,
					env,
					inTail,
					wantMv,
					alCons([]any{alSym("case-after-body"), nxtB, remcls, subj, env, inTail, wantMv, jblk, jcnt}, rem),
					st1,
				)
			}
		} else if alEq(tag, alSym("case-after-body")) {
			nxtB := nth(1, fr)
			remcls := nth(2, fr)
			subj := nth(3, fr)
			env := nth(4, fr)
			inTail := nth(5, fr)
			wantMv := nth(6, fr)
			jblk := nth(7, fr)
			jcnt := nth(8, fr)
			if (alTruthy(inTail) || alEq(alHead(vres), alSym("term"))) {
				st1 := xaAirLOpenBlkMut(nxtB, nil, nil, st)
				return xaAirLStepCaseClause(remcls, subj, env, inTail, wantMv, jblk, jcnt, rem, st1)
			} else {
				pr := xaAirLResToVars(vres, wantMv, st)
				__th_1 := xaAirLCloseBlk(xaAirLJumpResult(jblk, alHead(pr), vres, wantMv, alTail(pr)), alTail(pr))
				__th_2 := xaAirLOpenBlkMut(nxtB, nil, nil, __th_1)
				return xaAirLStepCaseClause(remcls, subj, env, nil, wantMv, jblk, alWrap((jcnt + 1)), rem, __th_2)
			}
		} else if alEq(tag, alSym("and-next")) {
			todo := nth(1, fr)
			env := nth(2, fr)
			inTail := nth(3, fr)
			wantMv := nth(4, fr)
			jblk := nth(5, fr)
			jcnt := nth(6, fr)
			if alEq(alHead(vres), alSym("term")) {
				if (alTruthy(inTail) || (jcnt == 0)) {
					return xaAirLCont(vres, rem, st)
				} else {
					return xaAirLOpenJoinReturn(jblk, wantMv, nil, rem, st)
				}
			} else {
				v := nth(1, vres)
				rc := xaAirLEmit1("c", "b1", "h.null?", []any{[]any{alSym("var"), v}}, st)
				brf := xaAirLFreshBlk("af_", alTail(rc))
				fblk := alHead(brf)
				brn := xaAirLFreshBlk("an_", alTail(brf))
				nblk := alHead(brn)
				st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(rc), fblk, nblk, alTail(brn)), alTail(brn))
				st2 := xaAirLOpenBlkMut(fblk, nil, nil, st1)
				if alTruthy(inTail) {
					fr1 := xaAirLFinishVal([]any{alSym("ok"), v}, true, wantMv, st2)
					st3 := xaAirLOpenBlkMut(nblk, nil, nil, alTail(fr1))
					if (alTail(todo) == nil) {
						return xaAirLEval(alHead(todo), env, true, wantMv, rem, st3)
					} else {
						return xaAirLEval(
							alHead(todo),
							env,
							nil,
							1,
							alCons([]any{alSym("and-next"), alTail(todo), env, true, wantMv, jblk, jcnt}, rem),
							st3,
						)
					}
				} else {
					pr := xaAirLResToVars([]any{alSym("ok"), v}, wantMv, st2)
					st3 := xaAirLCloseBlk(
						xaAirLJumpResult(jblk, alHead(pr), []any{alSym("ok"), v}, wantMv, alTail(pr)),
						alTail(pr),
					)
					st4 := xaAirLOpenBlkMut(nblk, nil, nil, st3)
					if (alTail(todo) == nil) {
						return xaAirLEval(
							alHead(todo),
							env,
							nil,
							wantMv,
							alCons([]any{alSym("cond-def-end"), nil, wantMv, jblk, alWrap((jcnt + 1))}, rem),
							st4,
						)
					} else {
						return xaAirLEval(
							alHead(todo),
							env,
							nil,
							1,
							alCons([]any{alSym("and-next"), alTail(todo), env, nil, wantMv, jblk, alWrap((jcnt + 1))}, rem),
							st4,
						)
					}
				}
			}
		} else if alEq(tag, alSym("or-next")) {
			todo := nth(1, fr)
			env := nth(2, fr)
			inTail := nth(3, fr)
			wantMv := nth(4, fr)
			jblk := nth(5, fr)
			jcnt := nth(6, fr)
			if alEq(alHead(vres), alSym("term")) {
				if (alTruthy(inTail) || (jcnt == 0)) {
					return xaAirLCont(vres, rem, st)
				} else {
					return xaAirLOpenJoinReturn(jblk, wantMv, nil, rem, st)
				}
			} else {
				v := nth(1, vres)
				rc := xaAirLEmit1("c", "b1", "h.null?", []any{[]any{alSym("var"), v}}, st)
				brh := xaAirLFreshBlk("oh_", alTail(rc))
				hblk := alHead(brh)
				brn := xaAirLFreshBlk("on_", alTail(brh))
				nblk := alHead(brn)
				st1 := xaAirLCloseBlk(xaAirLBrTerm(alHead(rc), nblk, hblk, alTail(brn)), alTail(brn))
				st2 := xaAirLOpenBlkMut(hblk, nil, nil, st1)
				if alTruthy(inTail) {
					fr1 := xaAirLFinishVal([]any{alSym("ok"), v}, true, wantMv, st2)
					st3 := xaAirLOpenBlkMut(nblk, nil, nil, alTail(fr1))
					if (alTail(todo) == nil) {
						return xaAirLEval(alHead(todo), env, true, wantMv, rem, st3)
					} else {
						return xaAirLEval(
							alHead(todo),
							env,
							nil,
							1,
							alCons([]any{alSym("or-next"), alTail(todo), env, true, wantMv, jblk, jcnt}, rem),
							st3,
						)
					}
				} else {
					pr := xaAirLResToVars([]any{alSym("ok"), v}, wantMv, st2)
					st3 := xaAirLCloseBlk(
						xaAirLJumpResult(jblk, alHead(pr), []any{alSym("ok"), v}, wantMv, alTail(pr)),
						alTail(pr),
					)
					st4 := xaAirLOpenBlkMut(nblk, nil, nil, st3)
					if (alTail(todo) == nil) {
						return xaAirLEval(
							alHead(todo),
							env,
							nil,
							wantMv,
							alCons([]any{alSym("cond-def-end"), nil, wantMv, jblk, alWrap((jcnt + 1))}, rem),
							st4,
						)
					} else {
						return xaAirLEval(
							alHead(todo),
							env,
							nil,
							1,
							alCons([]any{alSym("or-next"), alTail(todo), env, nil, wantMv, jblk, alWrap((jcnt + 1))}, rem),
							st4,
						)
					}
				}
			}
		} else if alEq(tag, alSym("arena-end")) {
			oldAd := nth(1, fr)
			inTail := nth(2, fr)
			wantMv := nth(3, fr)
			st1 := xaAirLStSetAdepth(st, oldAd)
			if alEq(alHead(vres), alSym("term")) {
				return xaAirLCont(vres, rem, st1)
			} else {
				vs := func() any { if alEq(alHead(vres), alSym("ok")) { return []any{nth(1, vres)} }; return nth(1, vres) }()
				nvs := xaListLen(vs)
				if (nvs == 0) {
					nr := xaAirLEmitNil(st1)
					er := xaAirLEmit1("ev", "val", "h.arena.exit", []any{[]any{alSym("var"), alHead(nr)}}, alTail(nr))
					return xaAirLReturn([]any{alSym("mv"), nil}, inTail, wantMv, rem, alTail(er))
				} else {
					attrs := func() any { if (nvs > 1) { return []any{[]any{"catch-result-count", xaAirLResultCount(vres)}} }; return nil }()
					er := xaAirLEmitMv("ev", nvs, "h.arena.exit", xaAirLMapVars(vs, nil), attrs, st1)
					return xaAirLReturn(
						func() any { if (nvs == 1) { return []any{alSym("ok"), alHead(alHead(er))} }; return []any{alSym("mv"), alHead(er), nil, "call"} }(),
						inTail,
						wantMv,
						rem,
						alTail(er),
					)
				}
			}
		} else if alEq(tag, alSym("catch-end")) {
			hblk := nth(1, fr)
			jblk := nth(2, fr)
			bmv := nth(3, fr)
			oldCs := nth(4, fr)
			inTail := nth(5, fr)
			wantMv := nth(6, fr)
			catchMkeys := nth(7, fr)
			preMvals := nth(8, fr)
			st1 := xaAirLStSetCstack(st, oldCs)
			st2 := func() any {
				if alEq(alHead(vres), alSym("term")) {
					return st1
				} else {
					pr := xaAirLResToVars(vres, bmv, st1)
					handler := func() any { if (bmv > 1) { return hblk }; return nil }()
					stEx := xaAirLEmitCatchExit(handler, vres, alTail(pr))
					vargs := xaAirLMapVars(alHead(pr), nil)
					margs := func() any { if (catchMkeys == nil) { return nil }; return xaAirLMutBlkArgsKeys(catchMkeys, xaAirLStMutvals(stEx), nil) }()
					jargs := func() any { if (margs == nil) { return vargs }; return xaAppendFast(vargs, margs) }()
					return xaAirLCloseBlk(xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), jblk, jargs}}, nil, nil), stEx)
				}
			}()
			hvr := xaAirLFreshValsLoop("ch_", bmv, st2, nil)
			hpnames := alHead(hvr)
			hparams := xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(hpnames, nil), nil)
			st3 := xaAirLOpenBlk(hblk, hparams, []any{"handler"}, alTail(hvr))
			hvargs := xaAirLMapVars(hpnames, nil)
			hmargs := func() any { if (catchMkeys == nil) { return nil }; return xaAirLMutBlkArgsKeys(catchMkeys, preMvals, nil) }()
			hjargs := func() any { if (hmargs == nil) { return hvargs }; return xaAppendFast(hvargs, hmargs) }()
			st4 := xaAirLCloseBlk(xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), jblk, hjargs}}, nil, nil), st3)
			st4m := xaAirLStSetMut(st4, catchMkeys, xaAirLStMutvals(st4), xaAirLStMutid(st4))
			vr := xaAirLFreshValsLoop("cr_", bmv, st4m, nil)
			pnames := alHead(vr)
			jparams := xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(pnames, nil), nil)
			st5 := xaAirLOpenBlkMut(jblk, jparams, nil, alTail(vr))
			return xaAirLReturn(
				func() any { if (bmv == 1) { return []any{alSym("ok"), alHead(pnames)} }; return []any{alSym("mv"), pnames, []any{[]any{"catch-result-handler", hblk}}, []any{"handler", hblk}} }(),
				inTail,
				wantMv,
				rem,
				st5,
			)
		} else if alEq(tag, alSym("ret-val-done")) {
			cs := xaAirLStCstack(st)
			if (cs == nil) {
				vs := func() any { if alEq(alHead(vres), alSym("ok")) { return []any{nth(1, vres)} }; return nth(1, vres) }()
				if (xaListLen(vs) > 8) {
					return xaAirLCont([]any{alSym("err"), "air-lower: h.catch-ret exceeds max 8 return values"}, rem, st)
				} else {
					st1 := xaAirLCloseBlk(
						xaAirMkTerm(
							"h.catch-ret",
							xaAirLMapVars(vs, nil),
							nil,
							func() any { if (nth(3, vres) == nil) { return nil }; return []any{[]any{"catch-result-count", nth(3, vres)}} }(),
						),
						st,
					)
					return xaAirLCont([]any{alSym("term")}, rem, st1)
				}
			} else {
				cf := alHead(cs)
				jblk := nth(0, cf)
				catchAd := nth(1, cf)
				catchMv := nth(2, cf)
				catchMkeys := nth(3, cf)
				curAd := xaAirLStAdepth(st)
				unwindCnt := alWrap((curAd - catchAd))
				pr := xaAirLResToVars(vres, catchMv, st)
				ur := xaAirLUnwindArenasLoop(unwindCnt, alHead(pr), alTail(pr))
				st1 := xaAirLEmitCatchExit(nth(4, cf), vres, alTail(ur))
				vargs := xaAirLMapVars(alHead(ur), nil)
				margs := func() any { if (catchMkeys == nil) { return nil }; return xaAirLMutBlkArgsKeys(catchMkeys, xaAirLStMutvals(st1), nil) }()
				jargs := func() any { if (margs == nil) { return vargs }; return xaAppendFast(vargs, margs) }()
				st2 := xaAirLCloseBlk(xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), jblk, jargs}}, nil, nil), st1)
				return xaAirLCont([]any{alSym("term")}, rem, st2)
			}
		} else if alEq(tag, alSym("plain-vec-p")) {
			return xaAirLEmitPlainVecP(nth(1, vres), nth(1, fr), nth(2, fr), rem, st)
		} else if alEq(tag, alSym("raw-struct-p")) {
			return xaAirLEmitRawStructP(
				nth(1, vres),
				nth(1, fr),
				nth(2, fr),
				nth(3, fr),
				nth(4, fr),
				nth(5, fr),
				rem,
				st,
			)
		} else {
			return xaAirLCont([]any{alSym("err"), "air-lower: unknown continuation frame"}, rem, st)
		}
	}
}

// Upgrade `(name type)` destination specs into `(name type nil)` block-parameter triples with empty fact lists.
func xaAirLParamsAddNilFacts(dsts any, acc any) any {
	if (dsts == nil) {
		return reverse(acc)
	} else {
		d := alHead(dsts)
		return xaAirLParamsAddNilFacts(alTail(dsts), alCons([]any{nth(0, d), nth(1, d), nil}, acc))
	}
}

// Register a basic block's SSA parameters into the function value table (`valtbl`) and definition-order
// list (`valord`).
func xaAirLRegParamsVt(params any, blkId any, valtbl any, valordRev any, vid any) any {
	if (params == nil) {
		return []any{valtbl, valordRev, vid}
	} else {
		p := alHead(params)
		pname := nth(0, p)
		pty := nth(1, p)
		pfacts := nth(2, p)
		return xaAirLRegParamsVt(
			alTail(params),
			blkId,
			alPut(valtbl, pname, []any{vid, pty, pfacts, blkId, -1, "param"}),
			alCons(pname, valordRev),
			alWrap((vid + 1)),
		)
	}
}

// Register an instruction's SSA destinations into the function value table and definition-order list.
func xaAirLRegDstsVt(dsts any, op any, facts any, blkId any, idx any, valtbl any, valordRev any, vid any) any {
	if (dsts == nil) {
		return []any{valtbl, valordRev, vid}
	} else {
		d := alHead(dsts)
		dname := nth(0, d)
		dty := nth(1, d)
		return xaAirLRegDstsVt(
			alTail(dsts),
			op,
			facts,
			blkId,
			idx,
			alPut(valtbl, dname, []any{vid, dty, facts, blkId, idx, op}),
			alCons(dname, valordRev),
			alWrap((vid + 1)),
		)
	}
}

// Iterate over a block's instruction vector to populate `valtbl` and `valord`, inlining the common 0-dst and
// 1-dst cases directly without tuple allocation and walking the air-inst spine once for dsts, op and facts.
func xaAirLRegInstsVt(insts any, i any, n any, blkId any, valtbl any, valordRev any, vid any) any {
	if (i >= n) {
		return []any{valtbl, valordRev, vid}
	} else {
		ins := alVecRef(insts, i)
		ia := func() any { if pairp(ins) { return alTail(ins) }; return nil }()
		dsts := func() any { if pairp(ia) { return alHead(ia) }; return nil }()
		if (dsts == nil) {
			return xaAirLRegInstsVt(insts, alWrap((i + 1)), n, blkId, valtbl, valordRev, vid)
		} else {
			ib := func() any { if pairp(ia) { return alTail(ia) }; return nil }()
			op := func() any { if pairp(ib) { return alHead(ib) }; return nil }()
			ic := func() any { if pairp(ib) { return alTail(ib) }; return nil }()
			id := func() any { if pairp(ic) { return alTail(ic) }; return nil }()
			facts := func() any { if pairp(id) { return alHead(id) }; return nil }()
			if (alTail(dsts) == nil) {
				d := alHead(dsts)
				dname := alHead(d)
				return xaAirLRegInstsVt(
					insts,
					alWrap((i + 1)),
					n,
					blkId,
					alPut(valtbl, dname, []any{vid, alHead(alTail(d)), facts, blkId, i, op}),
					alCons(dname, valordRev),
					alWrap((vid + 1)),
				)
			} else {
				st := xaAirLRegDstsVt(dsts, op, facts, blkId, i, valtbl, valordRev, vid)
				return xaAirLRegInstsVt(insts, alWrap((i + 1)), n, blkId, nth(0, st), nth(1, st), nth(2, st))
			}
		}
	}
}

// Finalize raw lowered blocks into indexed AIR block records, attaching `loop-header` where needed and
// building `valtbl`, `valord`, and `blkidx`.
func xaAirLBuildBlksLoop(rawBlks any, blkId any, loophdr any, selfTgt any, blkAcc any, valtbl any, valordRev any, vid any, blkidx any) any {
	if (rawBlks == nil) {
		return []any{reverse(blkAcc), valtbl, reverse(valordRev), blkidx}
	} else {
		rb := alHead(rawBlks)
		r1 := func() any { if pairp(rb) { return alTail(rb) }; return nil }()
		r2 := func() any { if pairp(r1) { return alTail(r1) }; return nil }()
		r3 := func() any { if pairp(r2) { return alTail(r2) }; return nil }()
		r4 := func() any { if pairp(r3) { return alTail(r3) }; return nil }()
		bname := func() any { if pairp(rb) { return alHead(rb) }; return nil }()
		bparams := func() any { if pairp(r1) { return alHead(r1) }; return nil }()
		instsVec := xaAirListToVec(func() any { if pairp(r2) { return alHead(r2) }; return nil }())
		term := func() any { if pairp(r3) { return alHead(r3) }; return nil }()
		battrs0 := alHead(r4)
		battrs := func() any { if (alTruthy(loophdr) && alEqual(bname, selfTgt)) { return alCons("loop-header", battrs0) }; return battrs0 }()
		blk := xaAirMkBlk(blkId, bname, bparams, instsVec, term, battrs)
		nblkidx := alPut(blkidx, bname, blkId)
		instN := alLen(instsVec)
		sti := func() any {
			if (bparams == nil) {
				return xaAirLRegInstsVt(instsVec, 0, instN, blkId, valtbl, valordRev, vid)
			} else {
				stp := xaAirLRegParamsVt(bparams, blkId, valtbl, valordRev, vid)
				return xaAirLRegInstsVt(instsVec, 0, instN, blkId, alHead(stp), alHead(alTail(stp)), nth(2, stp))
			}
		}()
		return xaAirLBuildBlksLoop(
			alTail(rawBlks),
			alWrap((blkId + 1)),
			loophdr,
			selfTgt,
			alCons(blk, blkAcc),
			nth(0, sti),
			nth(1, sti),
			nth(2, sti),
			nblkidx,
		)
	}
}

// Populate an identity lexical environment and reserved-name set from a function's SSA parameter specs.
func xaAirLSeedParamEnv(params any, env any, used any) any {
	if (params == nil) {
		return alCons(env, used)
	} else {
		nm := nth(0, alHead(params))
		return xaAirLSeedParamEnv(alTail(params), alPut(env, nm, nm), alPut(used, nm, true))
	}
}

// Check whether a guard-kind list contains at least one non-nil runtime check.
func xaAirLHasNonnilP(xs any) any {
	if (xs == nil) {
		return nil
	} else if (!(alHead(xs) == nil)) {
		return true
	} else {
		return xaAirLHasNonnilP(alTail(xs))
	}
}

// Emit `h.check` instructions in the entry block for each typed parameter guard, passing checked SSA
// values into `body_0`. A descriptor with no single AIR kind (the `int` union) lowers to the same
// short-circuiting member chain a return guard uses, trapping `type` when no member accepts the value.
func xaAirLEmitParamGuardsLoop(params any, pguards any, st any, argAcc any) any {
	if (params == nil) {
		return alCons(reverse(argAcc), st)
	} else {
		pnm := nth(0, alHead(params))
		gk := xaAirLGkExpand(alHead(pguards))
		if (gk == nil) {
			return xaAirLEmitParamGuardsLoop(alTail(params), alTail(pguards), st, alCons(pnm, argAcc))
		} else if stringp(gk) {
			r := xaAirLEmit1(
				alCat(pnm, "_g"),
				"val",
				"h.check",
				[]any{[]any{alSym("imm-kind"), gk}, []any{alSym("var"), pnm}},
				st,
			)
			return xaAirLEmitParamGuardsLoop(alTail(params), alTail(pguards), alTail(r), alCons(alHead(r), argAcc))
		} else {
			r := xaAirLEmitOneRetguardNonopt(pnm, gk, st)
			return xaAirLEmitParamGuardsLoop(alTail(params), alTail(pguards), alTail(r), alCons(alHead(r), argAcc))
		}
	}
}

// Map original parameter names to post-guard `body_0` SSA parameter names and construct `body_0`'s
// block-parameter specs.
func xaAirLBindBodyParamsLoop(params any, bnames any, env any, bparamsAcc any) any {
	if (params == nil) {
		return alCons(env, reverse(bparamsAcc))
	} else {
		pnm := nth(0, alHead(params))
		bnm := alHead(bnames)
		return xaAirLBindBodyParamsLoop(
			alTail(params),
			alTail(bnames),
			xaSbPut(pnm, bnm, env),
			alCons([]any{bnm, "val", nil}, bparamsAcc),
		)
	}
}

// True when some parameter carries an imported `f64` fact (a closed-world elided guard); such a function keeps a
// separate `body_0` self-tail-call header so the loop-carried f64 stays an unboxable block parameter.
func xaAirLParamsHaveFactsP(params any) any {
	if (params == nil) {
		return nil
	} else if alTruthy(xaAirVInListP([]any{"kind", "f64"}, nth(2, alHead(params)))) {
		return true
	} else {
		return xaAirLParamsHaveFactsP(alTail(params))
	}
}

// Copy each function parameter's imported facts (closed-world elided guards) onto the matching `body_0` parameter.
func xaAirLCopyParamFacts(bparams any, params any, acc any) any {
	if (bparams == nil) {
		return reverse(acc)
	} else {
		bp := alHead(bparams)
		pf := func() any { if pairp(params) { return nth(2, alHead(params)) }; return nil }()
		return xaAirLCopyParamFacts(
			alTail(bparams),
			func() any { if pairp(params) { return alTail(params) }; return nil }(),
			alCons(func() any { if (pf == nil) { return bp }; return []any{nth(0, bp), nth(1, bp), pf} }(), acc),
		)
	}
}

// Parameter specs with each raw-`f64` position (per `ptys`) retyped `f64` (facts dropped: the value is raw).
func xaAirLRccParamSpecs(params any, ptys any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		p := alHead(params)
		return xaAirLRccParamSpecs(
			alTail(params),
			func() any { if pairp(ptys) { return alTail(ptys) }; return nil }(),
			alCons(func() any { if (pairp(ptys) && alEqual(alHead(ptys), "f64")) { return []any{nth(0, p), "f64", nil} }; return p }(), acc),
		)
	}
}

// `body_0` parameter specs under the original `bp_*` names (the bound names differ for raw positions).
func xaAirLRccBpSpecs(bpnames any, bspecs any, acc any) any {
	if (bpnames == nil) {
		return reverse(acc)
	} else {
		return xaAirLRccBpSpecs(
			alTail(bpnames),
			func() any { if pairp(bspecs) { return alTail(bspecs) }; return nil }(),
			alCons([]any{
				alHead(bpnames),
				"val",
				func() any { if pairp(bspecs) { return nth(2, alHead(bspecs)) }; return nil }(),
			}, acc),
		)
	}
}

// Names the body binds to `body_0` parameters: a fresh `pb_*` box name for each raw-`f64` position, else the
// parameter itself. Returns `(names . st)`.
func xaAirLRccBoxNames(bpnames any, ptys any, st any, acc any) any {
	if (bpnames == nil) {
		return alCons(reverse(acc), st)
	} else if (pairp(ptys) && alEqual(alHead(ptys), "f64")) {
		r := xaAirLFreshVal("pb_", st)
		return xaAirLRccBoxNames(alTail(bpnames), alTail(ptys), alTail(r), alCons(alHead(r), acc))
	} else {
		return xaAirLRccBoxNames(
			alTail(bpnames),
			func() any { if pairp(ptys) { return alTail(ptys) }; return nil }(),
			st,
			alCons(alHead(bpnames), acc),
		)
	}
}

// Box each raw-`f64` `body_0` parameter into its bound name at the top of `body_0` (a known boxed f64).
func xaAirLRccEmitBoxes(bpnames any, bxnames any, ptys any, st any) any {
	if (bpnames == nil) {
		return st
	} else if (pairp(ptys) && alEqual(alHead(ptys), "f64")) {
		return xaAirLRccEmitBoxes(
			alTail(bpnames),
			alTail(bxnames),
			alTail(ptys),
			xaAirLEmitInst(
				xaAirMkInst(
					[]any{[]any{alHead(bxnames), "val"}},
					"h.f64.box",
					[]any{[]any{alSym("var"), alHead(bpnames)}},
					[]any{[]any{"kind", "f64"}},
					nil,
					nil,
				),
				st,
			),
		)
	} else {
		return xaAirLRccEmitBoxes(
			alTail(bpnames),
			alTail(bxnames),
			func() any { if pairp(ptys) { return alTail(ptys) }; return nil }(),
			st,
		)
	}
}

// Convert call arguments to a callee's representations: `h.f64.unbox` each raw-`f64` position. Returns
// `(arg-operands . st)`.
func xaAirLRccConvArgs(vnames any, ptys any, st any, acc any) any {
	if (vnames == nil) {
		return alCons(reverse(acc), st)
	} else if (pairp(ptys) && alEqual(alHead(ptys), "f64")) {
		r := xaAirLEmit1("ua", "f64", "h.f64.unbox", []any{[]any{alSym("var"), alHead(vnames)}}, st)
		return xaAirLRccConvArgs(
			alTail(vnames),
			alTail(ptys),
			alTail(r),
			alCons([]any{alSym("var"), alHead(r)}, acc),
		)
	} else {
		return xaAirLRccConvArgs(
			alTail(vnames),
			func() any { if pairp(ptys) { return alTail(ptys) }; return nil }(),
			st,
			alCons([]any{alSym("var"), alHead(vnames)}, acc),
		)
	}
}

// Return representation of the function being lowered ("f64" for a raw `f64` return, else "val").
func xaAirLRccCurRty(st any) any {
	rcc := xaAirLRccOf(xaAirLStFn(st), xaAirLStFnsigs(st))
	if (rcc == nil) {
		return "val"
	} else {
		return alTail(rcc)
	}
}

// Lower one top-level function definition into a complete AIR-H function record, including parameter
// guards, body lowering, and block finalization.
func xaAirLLowerDef(defItem any, st any) any {
	fname := nth(0, defItem)
	params := nth(1, defItem)
	retcnt := nth(2, defItem)
	caps := nth(3, defItem)
	body := nth(4, defItem)
	isMain := nth(5, defItem)
	pguards := nth(6, defItem)
	rguards := nth(7, defItem)
	rawPnames := nth(9, defItem)
	fbipPnames := func() any { if (xaListLen(defItem) > 10) { return nth(10, defItem) }; return nil }()
	kst := func() any { if (xaListLen(defItem) > 11) { return nth(11, defItem) }; return nil }()
	if (xaListLen(params) > 1030) {
		return alCons(xaAirErr(alCat("air-lower: Too many function parameters (max 1030) in ", fname)), st)
	} else if (retcnt > 8) {
		return alCons(xaAirErr("values: more than 8 return values not supported"), st)
	} else {
		rcc := xaAirLRccOf(fname, xaAirLStFnsigs(st))
		ptys := func() any { if (rcc == nil) { return nil }; return alHead(rcc) }()
		rawP := xaAirLRccAnyF64P(ptys)
		eparams := func() any { if alTruthy(rawP) { return xaAirLRccParamSpecs(params, ptys, nil) }; return params }()
		hasPguards := xaAirLHasNonnilP(pguards)
		useBody0 := alOr(
			hasPguards,
			func() any {
				return alOr(rawP, func() any { return xaAirLParamsHaveFactsP(params) })
			},
		)
		selfTgt := func() any { if alTruthy(useBody0) { return "body_0" }; return "entry" }()
		sq := xaAirLScanSetqNames(body)
		eu0 := xaAirLSeedParamEnv(params, map[any]any{}, map[any]any{})
		used0 := alTail(eu0)
		st0 := xaAirLStResetFn(
			st,
			fname,
			xaListLen(params),
			retcnt,
			used0,
			caps,
			rguards,
			selfTgt,
			func() any { if alTruthy(hasPguards) { return pguards }; return nil }(),
		)
		st0a := xaAirLStSetOpts(st0, xaAirLStPureclop(st0), isMain, sq, fname)
		stEnt := xaAirLOpenBlk("entry", eparams, nil, st0a)
		prep := func() any {
			if (!alTruthy(useBody0)) {
				eu := xaAirLSeedParamEnvMut(params, rawPnames, map[any]any{}, used0, stEnt)
				return alCons(nth(0, eu), nth(2, eu))
			} else {
				gr := xaAirLEmitParamGuardsLoop(params, pguards, stEnt, nil)
				gvars := alHead(gr)
				st1 := xaAirLCloseBlk(
					xaAirMkTerm(
						"jump",
						[]any{[]any{alSym("blk-ref"), "body_0", xaAirLMapVars(gvars, nil)}},
						nil,
						nil,
					),
					alTail(gr),
				)
				bvr := xaAirLFreshValsLoop("bp_", xaListLen(params), st1, nil)
				bpnames := alHead(bvr)
				bxr := func() any { if alTruthy(rawP) { return xaAirLRccBoxNames(bpnames, ptys, alTail(bvr), nil) }; return alCons(bpnames, alTail(bvr)) }()
				st2 := alTail(bxr)
				bb := xaAirLBindBodyParamsMut(rawPnames, alHead(bxr), map[any]any{}, nil, st2)
				bspecs := xaAirLCopyParamFacts(nth(1, bb), params, nil)
				st3 := xaAirLOpenBlk(
					"body_0",
					func() any { if alTruthy(rawP) { return xaAirLRccParamSpecs(xaAirLRccBpSpecs(bpnames, bspecs, nil), ptys, nil) }; return bspecs }(),
					nil,
					nth(2, bb),
				)
				st4 := func() any { if alTruthy(rawP) { return xaAirLRccEmitBoxes(bpnames, alHead(bxr), ptys, st3) }; return st3 }()
				return alCons(nth(0, bb), st4)
			}
		}()
		stBody := func() any {
			if ((fbipPnames == nil) && (kst == nil)) {
				return alTail(prep)
			} else {
				env0 := alHead(prep)
				rm := func() any { if (nth(0, fbipPnames) == nil) { return nil }; return xaAirLFbipBindMap(nth(0, fbipPnames), env0, map[any]any{}) }()
				mm := func() any { if (nth(1, fbipPnames) == nil) { return nil }; return xaAirLFbipBindMap(nth(1, fbipPnames), env0, map[any]any{}) }()
				km := func() any { if (kst == nil) { return nil }; return xaAirLKnownStructMap(kst, env0, map[any]any{}) }()
				um := func() any { if (kst == nil) { return nil }; return xaAirLUniqParamMap(kst, env0, map[any]any{}) }()
				return xaAirLStSetFbip(alTail(prep), []any{rm, mm, km, um, nil})
			}
		}()
		res := xaAirLEvalSeq(body, alHead(prep), true, xaAirLRetcntCapacity(retcnt), nil, stBody)
		vres := alHead(res)
		st2 := alTail(res)
		if alEq(alHead(vres), alSym("err")) {
			return alCons(xaAirErr(nth(1, vres)), st2)
		} else {
			rawBlks := reverse(xaAirLStFblks(st2))
			bi := xaAirLBuildBlksLoop(
				rawBlks,
				0,
				xaAirLStLoophdr(st2),
				selfTgt,
				nil,
				map[any]any{},
				nil,
				0,
				map[any]any{},
			)
			rets := func() any { if ((!(rcc == nil)) && alEqual(alTail(rcc), "f64")) { return []any{"f64"} }; return xaAirLNVals(xaAirLRetcntCapacity(retcnt), nil) }()
			finalCaps := func() any { if alTruthy(isMain) { return xaAirLStRcaps(st2) }; return caps }()
			fn := xaAirMkFn(
				fname,
				eparams,
				rets,
				0,
				finalCaps,
				xaAirListToVec(nth(0, bi)),
				nth(1, bi),
				nth(2, bi),
				nth(3, bi),
				func() any { if (retcnt < 0) { return []any{"var-results"} }; return nil }(),
			)
			return alCons(xaAirOk(fn), st2)
		}
	}
}

// Lower all top-level module definitions in order, appending any lifted lambda functions and finalized
// module data entries.
func xaAirLLowerDefsLoop(defs any, st any, acc any) any {
	if (defs == nil) {
		lifted := reverse(xaAirLStLifted(st))
		allFns := xaAppendFast(reverse(acc), lifted)
		return xaAirOk(alCons(allFns, reverse(xaAirLStDatarev(st))))
	} else {
		r := xaAirLLowerDef(alHead(defs), st)
		fres := alHead(r)
		st1 := alTail(r)
		if alTruthy(xaAirErrP(fres)) {
			return fres
		} else {
			return xaAirLLowerDefsLoop(alTail(defs), st1, alCons(alTail(fres), acc))
		}
	}
}

// Accumulate the local effect bitmask of one AIR op/terminator (including non-tail call trap bit 32 and
// self-recursion divergence bit 64) and record intra-module callees.
// Read the effect attribute once: `call.rt`/`tailcall.rt` honor an explicit override only when
// `priv-p` is true, matching `xa-air-v-check-op-caps-eff`.
func xaAirLOpLocalEff(op any, args any, attrs any, fnName any, fnMap any, privP any, accEff any, callees any) any {
	opstr := alStr(op)
	info := xaAirOpInfo(op)
	opEff := xaAirVOpEff(info)
	ae := func() any { if (attrs == nil) { return alCons(nil, 0) }; return xaAirVAttrEffMask(attrs, 0, nil) }()
	attrEff := alTail(ae)
	rgAttr := func() any { if (attrs == nil) { return nil }; return xaAirVGetAttr(attrs, "ret-guard") }()
	rgTrap := func() any { if ((!(rgAttr == nil)) && (!(alEqual(alTail(rgAttr), "any")))) { return 32 }; return 0 }()
	if alTruthy(xaAirVCallOpP(opstr)) {
		cname := xaAirVCalleeName(args)
		isNontail := (alEqual(opstr, "call") || alEqual(opstr, "call.u"))
		callTrap := (func() any { if alTruthy(isNontail) { return 32 }; return 0 }() | rgTrap)
		recDiv := func() any { if alEqual(cname, fnName) { return 64 }; return 0 }()
		ch := func() any { if (cname == nil) { return nil }; return xaSbHasP(cname, fnMap) }()
		if (ch == nil) {
			return alCons((((accEff | opEff) | attrEff) | callTrap), callees)
		} else {
			return alCons((((accEff | attrEff) | callTrap) | recDiv), alCons(cname, callees))
		}
	} else if (alEqual(opstr, "call.rt") || alEqual(opstr, "tailcall.rt")) {
		callTrap := (func() any { if alEqual(opstr, "call.rt") { return 32 }; return 0 }() | rgTrap)
		useEff := func() any { if (alTruthy(privP) && alTruthy(alHead(ae))) { return attrEff }; return (opEff | attrEff) }()
		return alCons(((accEff | useEff) | callTrap), callees)
	} else if (alEqual(opstr, "call.clo") || alEqual(opstr, "h.mv.call")) {
		return alCons((((accEff | opEff) | attrEff) | 32), callees)
	} else {
		return alCons((((accEff | opEff) | attrEff) | rgTrap), callees)
	}
}

// Scan a block's instruction vector to aggregate local effects and intra-module call targets.
func xaAirLScanInstsEff(insts any, i any, n any, fnName any, fnMap any, privP any, eff any, callees any) any {
	if (i >= n) {
		return alCons(eff, callees)
	} else {
		ins := alVecRef(insts, i)
		r := xaAirLOpLocalEff(
			xaAirInstOp(ins),
			xaAirInstArgs(ins),
			xaAirInstAttrs(ins),
			fnName,
			fnMap,
			privP,
			eff,
			callees,
		)
		return xaAirLScanInstsEff(insts, alWrap((i + 1)), n, fnName, fnMap, privP, alHead(r), alTail(r))
	}
}

// Scan all blocks and terminators of a function to collect its local effect bitmask and intra-module callee list.
func xaAirLScanBlksEff(blocks any, b any, nb any, fnName any, fnMap any, privP any, eff any, callees any) any {
	if (b >= nb) {
		return alCons(eff, callees)
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		r1 := xaAirLScanInstsEff(insts, 0, alLen(insts), fnName, fnMap, privP, eff, callees)
		term := xaAirBlkTerm(blk)
		r2 := func() any {
			if (term == nil) {
				return r1
			} else {
				return xaAirLOpLocalEff(
					xaAirTermOp(term),
					xaAirTermArgs(term),
					xaAirTermAttrs(term),
					fnName,
					fnMap,
					privP,
					alHead(r1),
					alTail(r1),
				)
			}
		}()
		return xaAirLScanBlksEff(blocks, alWrap((b + 1)), nb, fnName, fnMap, privP, alHead(r2), alTail(r2))
	}
}

// Extract successor block indices referenced by `blk-ref` and `sw-arm` operands of a block terminator.
func xaAirLTermSuccs(args any, blkidx any, acc any) any {
	if (args == nil) {
		return acc
	} else {
		a := alHead(args)
		tag := xaAirVOpTag(a)
		if alEq(tag, alSym("blk-ref")) {
			b := xaSbGetVal(xaAirVOpArg1(a), blkidx)
			return xaAirLTermSuccs(
				alTail(args),
				blkidx,
				func() any { if (b == nil) { return acc }; return alCons(b, acc) }(),
			)
		} else if alEq(tag, alSym("sw-arm")) {
			bref := xaAirVOpArg2(a)
			if alEq(xaAirVOpTag(bref), alSym("blk-ref")) {
				b := xaSbGetVal(xaAirVOpArg1(bref), blkidx)
				return xaAirLTermSuccs(
					alTail(args),
					blkidx,
					func() any { if (b == nil) { return acc }; return alCons(b, acc) }(),
				)
			} else {
				return xaAirLTermSuccs(alTail(args), blkidx, acc)
			}
		} else {
			return xaAirLTermSuccs(alTail(args), blkidx, acc)
		}
	}
}

// Extract exceptional CFG successors from `h.catch.enter` instructions in a block.
// It is the only instruction that carries the catch-entry flag used by the opcode table.
func xaAirLCatchSuccs(insts any, i any, n any, blkidx any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		inst := alVecRef(insts, i)
		op := xaAirInstOp(inst)
		if alEqual(func() any { if stringp(op) { return op }; return alStr(op) }(), "h.catch.enter") {
			args := xaAirInstArgs(inst)
			a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
			b := func() any { if ((!(a0 == nil)) && alEq(xaAirVOpTag(a0), alSym("blk-ref"))) { return xaSbGetVal(xaAirVOpArg1(a0), blkidx) }; return nil }()
			return xaAirLCatchSuccs(
				insts,
				alWrap((i + 1)),
				n,
				blkidx,
				func() any { if (b == nil) { return acc }; return alCons(b, acc) }(),
			)
		} else {
			return xaAirLCatchSuccs(insts, alWrap((i + 1)), n, blkidx, acc)
		}
	}
}

// Collect all CFG successor block indices of a block from both `h.catch.enter` handlers and its terminator.
func xaAirLBlkSuccs(blk any, blkidx any) any {
	insts := xaAirBlkInsts(blk)
	term := xaAirBlkTerm(blk)
	acc0 := xaAirLCatchSuccs(insts, 0, alLen(insts), blkidx, nil)
	if (term == nil) {
		return acc0
	} else {
		return xaAirLTermSuccs(xaAirTermArgs(term), blkidx, acc0)
	}
}

// Iterative DFS over a function's CFG detecting any cycle/back-edge (which implies potential divergence).
func xaAirLHasBackEdgeDfs(stk any, vis any, onStk any, blocks any, blkidx any) any {
	if (stk == nil) {
		return nil
	} else {
		top := alHead(stk)
		b := alHead(top)
		rem := alTail(top)
		if (rem == nil) {
			return xaAirLHasBackEdgeDfs(alTail(stk), vis, alDel(onStk, b), blocks, blkidx)
		} else {
			s := alHead(rem)
			nstk := alCons(alCons(b, alTail(rem)), alTail(stk))
			if alTruthy(xaSbHasP(s, onStk)) {
				return true
			} else if (xaSbHasP(s, vis) == nil) {
				return xaAirLHasBackEdgeDfs(
					alCons(alCons(s, xaAirLBlkSuccs(alVecRef(blocks, s), blkidx)), nstk),
					xaSbPut(s, true, vis),
					xaSbPut(s, true, onStk),
					blocks,
					blkidx,
				)
			} else {
				return xaAirLHasBackEdgeDfs(nstk, vis, onStk, blocks, blkidx)
			}
		}
	}
}

// Test whether a function's CFG reachable from block 0 contains a loop back-edge.
func xaAirLHasBackEdgeFastP(blocks any, blkidx any) any {
	s0 := xaAirLBlkSuccs(alVecRef(blocks, 0), blkidx)
	if (s0 == nil) {
		return nil
	} else {
		return xaAirLHasBackEdgeDfs(
			[]any{alCons(0, s0)},
			xaSbPut(0, true, map[any]any{}),
			xaSbPut(0, true, map[any]any{}),
			blocks,
			blkidx,
		)
	}
}

// Compute `(fn-name local-eff callees)` for one AIR function, adding divergence bit 64 when its CFG has
// a back-edge.
func xaAirLFnLocalInfo(fn any, fnMap any, privP any) any {
	fname := xaAirFnName(fn)
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	blkidx := xaAirFnBlkidx(fn)
	r := xaAirLScanBlksEff(blocks, 0, nb, fname, fnMap, privP, 0, nil)
	leff0 := alHead(r)
	loopDiv := func() any {
		if ((nb <= 0) || (!((leff0 & 64) == 0))) {
			return 0
		} else if alTruthy(xaAirLHasBackEdgeFastP(blocks, blkidx)) {
			return 64
		} else {
			return 0
		}
	}()
	return []any{fname, (leff0 | loopDiv), alTail(r)}
}

// Index all AIR functions in a module by name for intra-module call lookup during effect analysis.
func xaAirLBuildFnMap(fns any, m any) any {
	if (fns == nil) {
		return m
	} else {
		fn := alHead(fns)
		return xaAirLBuildFnMap(alTail(fns), xaSbPut(xaAirFnName(fn), fn, m))
	}
}

// Compute local effect masks and callee lists for every function in the module.
func xaAirLCollectLocalInfos(fns any, fnMap any, privP any, infoAcc any) any {
	if (fns == nil) {
		return reverse(infoAcc)
	} else {
		return xaAirLCollectLocalInfos(
			alTail(fns),
			fnMap,
			privP,
			alCons(xaAirLFnLocalInfo(alHead(fns), fnMap, privP), infoAcc),
		)
	}
}

// Split per-function local info records into separate `name -> local-eff` and call-graph adjacency maps.
func xaAirLBuildLeffAdj(infos any, leffM any, adjM any) any {
	if (infos == nil) {
		return alCons(leffM, adjM)
	} else {
		info := alHead(infos)
		return xaAirLBuildLeffAdj(
			alTail(infos),
			xaSbPut(nth(0, info), nth(1, info), leffM),
			xaSbPut(nth(0, info), nth(2, info), adjM),
		)
	}
}

// Linear membership test for a string in a callee list (used to detect direct self-recursion cycles).
func xaAirLHasStrP(xs XaAirLStrList, target string) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), target) {
		return true
	} else {
		return xaAirLHasStrP(alTail(xs), target)
	}
}

// Pop nodes off Tarjan's SCC stack down to the component root and remove them from the on-stack set.
func xaAirLTarjanPopScc(sccStk XaAirLStrList, onScc XaAirLStrSet, root string, sccAcc XaAirLStrList) []any {
	if (sccStk == nil) {
		return []any{sccAcc, nil, onScc}
	} else {
		x := alHead(sccStk)
		remStk := alTail(sccStk)
		on1 := alDel(onScc, x)
		acc1 := alCons(x, sccAcc)
		if alEqual(x, root) {
			return []any{acc1, remStk, on1}
		} else {
			return xaAirLTarjanPopScc(remStk, on1, root, acc1)
		}
	}
}

// Bitwise-OR the already-solved effect summaries of all outgoing callees from a node in an SCC.
func xaAirLSccCalleesEff(callees XaAirLStrList, effM XaAirLEffMap, acc int64) int64 {
	if (callees == nil) {
		return acc
	} else {
		e := xaSbGetVal(alHead(callees), effM)
		return xaAirLSccCalleesEff(
			alTail(callees),
			effM,
			func() any { if (e == nil) { return acc }; return (acc | e) }(),
		)
	}
}

// Compute the combined effect bitmask for an entire strongly connected component from its local effects
// and outgoing callee summaries.
func xaAirLSccComputeEff(nodes any, leffM any, adjM any, effM any, acc any) any {
	if (nodes == nil) {
		return acc
	} else {
		u := alHead(nodes)
		le := xaSbGetVal(u, leffM)
		ah := xaSbGet(u, adjM)
		acc1 := func() any { if (le == nil) { return acc }; return (acc | le) }()
		acc2 := func() any { if (ah == nil) { return acc1 }; return xaAirLSccCalleesEff(alTail(ah), effM, acc1) }()
		return xaAirLSccComputeEff(alTail(nodes), leffM, adjM, effM, acc2)
	}
}

// Record the solved SCC effect summary for every function belonging to the component.
func xaAirLSccStoreEff(nodes any, sccEff any, effM any) any {
	if (nodes == nil) {
		return effM
	} else {
		return xaAirLSccStoreEff(alTail(nodes), sccEff, xaSbPut(alHead(nodes), sccEff, effM))
	}
}

// Iterative Tarjan's SCC traversal over the call graph, solving effect summaries bottom-up and marking
// cyclic SCCs with divergence bit 64.
func xaAirLTarjanDfs(dfsStk any, leffM any, adjM any, idxM any, lowM any, nextIdx any, sccStk any, onScc any, effM any) any {
	if (dfsStk == nil) {
		return []any{idxM, lowM, nextIdx, sccStk, onScc, effM}
	} else {
		top := alHead(dfsStk)
		u := nth(0, top)
		rem := nth(1, top)
		if pairp(rem) {
			v := alHead(rem)
			dfs1 := alCons([]any{u, alTail(rem)}, alTail(dfsStk))
			vIdx := xaSbGetVal(v, idxM)
			if (vIdx == nil) {
				ah := xaSbGet(v, adjM)
				vc := func() any { if (ah == nil) { return nil }; return alTail(ah) }()
				return xaAirLTarjanDfs(
					alCons([]any{v, vc}, dfs1),
					leffM,
					adjM,
					xaSbPut(v, nextIdx, idxM),
					xaSbPut(v, nextIdx, lowM),
					alWrap((nextIdx + 1)),
					alCons(v, sccStk),
					xaSbPut(v, true, onScc),
					effM,
				)
			} else if alTruthy(xaSbHasP(v, onScc)) {
				uLow := xaSbGetVal(u, lowM)
				low1 := func() any { if (vIdx < uLow) { return xaSbPut(u, vIdx, lowM) }; return lowM }()
				return xaAirLTarjanDfs(dfs1, leffM, adjM, idxM, low1, nextIdx, sccStk, onScc, effM)
			} else {
				return xaAirLTarjanDfs(dfs1, leffM, adjM, idxM, lowM, nextIdx, sccStk, onScc, effM)
			}
		} else {
			remDfs := alTail(dfsStk)
			uIdx := xaSbGetVal(u, idxM)
			uLow := xaSbGetVal(u, lowM)
			low1 := func() any {
				if pairp(remDfs) {
					p := nth(0, alHead(remDfs))
					pLow := xaSbGetVal(p, lowM)
					if (uLow < pLow) {
						return xaSbPut(p, uLow, lowM)
					} else {
						return lowM
					}
				} else {
					return lowM
				}
			}()
			if (!(uLow == uIdx)) {
				return xaAirLTarjanDfs(remDfs, leffM, adjM, idxM, low1, nextIdx, sccStk, onScc, effM)
			} else {
				pr := xaAirLTarjanPopScc(sccStk, onScc, u, nil)
				nodes := nth(0, pr)
				sccStk1 := nth(1, pr)
				onScc1 := nth(2, pr)
				cycP := alOr(
					pairp(alTail(nodes)),
					func() any {
						return func() any {
							ah := xaSbGet(u, adjM)
							return alAnd((!(ah == nil)), func() any { return xaAirLHasStrP(alTail(ah), u) })
						}()
					},
				)
				baseEff := func() any { if alTruthy(cycP) { return 64 }; return 0 }()
				sccEff := xaAirLSccComputeEff(nodes, leffM, adjM, effM, baseEff)
				effM1 := xaAirLSccStoreEff(nodes, sccEff, effM)
				return xaAirLTarjanDfs(remDfs, leffM, adjM, idxM, low1, nextIdx, sccStk1, onScc1, effM1)
			}
		}
	}
}

// Drive Tarjan's SCC effect propagation across all unvisited functions in the module.
func xaAirLTarjanOuter(infos any, leffM any, adjM any, idxM any, lowM any, nextIdx any, sccStk any, onScc any, effM any) any {
	if (infos == nil) {
		return effM
	} else {
		u := nth(0, alHead(infos))
		if alTruthy(xaSbHasP(u, idxM)) {
			return xaAirLTarjanOuter(alTail(infos), leffM, adjM, idxM, lowM, nextIdx, sccStk, onScc, effM)
		} else {
			ah := xaSbGet(u, adjM)
			uc := func() any { if (ah == nil) { return nil }; return alTail(ah) }()
			st := xaAirLTarjanDfs(
				[]any{[]any{u, uc}},
				leffM,
				adjM,
				xaSbPut(u, nextIdx, idxM),
				xaSbPut(u, nextIdx, lowM),
				alWrap((nextIdx + 1)),
				alCons(u, sccStk),
				xaSbPut(u, true, onScc),
				effM,
			)
			return xaAirLTarjanOuter(
				alTail(infos),
				leffM,
				adjM,
				nth(0, st),
				nth(1, st),
				nth(2, st),
				nth(3, st),
				nth(4, st),
				nth(5, st),
			)
		}
	}
}

// Rebuild each AIR function record with its converged interprocedural effect summary bitmask.
func xaAirLApplyEffs(fns any, effM any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		fname := xaAirFnName(fn)
		eff := xaSbGetVal(fname, effM)
		nfn := xaAirMkFn(
			fname,
			xaAirFnParams(fn),
			xaAirFnRets(fn),
			eff,
			xaAirFnCaps(fn),
			xaAirFnBlocks(fn),
			xaAirFnValtbl(fn),
			xaAirFnValord(fn),
			xaAirFnBlkidx(fn),
			xaAirFnAttrs(fn),
		)
		return xaAirLApplyEffs(alTail(fns), effM, alCons(nfn, acc))
	}
}

// Run the call-graph SCC effect summary fixpoint pass with explicit privilege flag (`priv-p`).
func xaAirLFixEffectsOpts(fns any, privP any) any {
	fnMap := xaAirLBuildFnMap(fns, map[any]any{})
	infos := xaAirLCollectLocalInfos(fns, fnMap, privP, nil)
	maps := xaAirLBuildLeffAdj(infos, map[any]any{}, map[any]any{})
	effM := xaAirLTarjanOuter(
		infos,
		alHead(maps),
		alTail(maps),
		map[any]any{},
		map[any]any{},
		0,
		nil,
		map[any]any{},
		map[any]any{},
	)
	return xaAirLApplyEffs(fns, effM, nil)
}

// Run the call-graph SCC effect summary fixpoint pass (unprivileged default) and attach effect masks to all functions.
func xaAirLFixEffects(fns any) any {
	return xaAirLFixEffectsOpts(fns, nil)
}

// Marshal one evaluated Alien `val` argument into its raw C-ABI AIR scalar for `call.ext`.
func xaAirLExtMarshalOne(v any, ty any, st any) any {
	if alEqual(ty, "i64") {
		return xaAirLEmit1(
			"fa",
			"i64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_val_to_i64"}, []any{alSym("var"), v}},
			st,
		)
	} else if (alEqual(ty, "u64") || alEqual(ty, "c-ptr")) {
		return xaAirLEmit1(
			"fa",
			"i64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_val_to_u64"}, []any{alSym("var"), v}},
			st,
		)
	} else if alEqual(ty, "i32") {
		return xaAirLEmit1(
			"fa",
			"i64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_val_to_i32"}, []any{alSym("var"), v}},
			st,
		)
	} else if alEqual(ty, "u32") {
		return xaAirLEmit1(
			"fa",
			"i64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_val_to_u32"}, []any{alSym("var"), v}},
			st,
		)
	} else if alEqual(ty, "f64") {
		return xaAirLEmit1(
			"fa",
			"f64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_val_to_f64"}, []any{alSym("var"), v}},
			st,
		)
	} else if alEqual(ty, "f32") {
		return xaAirLEmit1(
			"fa",
			"f32",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_val_to_f32"}, []any{alSym("var"), v}},
			st,
		)
	} else if alEqual(ty, "bool") {
		return xaAirLEmit1(
			"fa",
			"i64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_val_to_bool"}, []any{alSym("var"), v}},
			st,
		)
	} else if alEqual(ty, "c-str") {
		return xaAirLEmit1(
			"fa",
			"i64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_val_to_cstr_buf"}, []any{alSym("var"), v}},
			st,
		)
	} else if alTruthy(xaFfiCFnTyP(ty)) {
		return xaAirLEmit1(
			"fa",
			"i64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_val_to_u64"}, []any{alSym("var"), v}},
			st,
		)
	} else {
		return xaAirLEmit1(
			"fa",
			"i64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_val_to_i64"}, []any{alSym("var"), v}},
			st,
		)
	}
}

// Lower a canonical `(__xa_ffi_cb "afn" "names" "sig")` form, behind the Tier-1 gate, to the address of its static C-ABI
// trampoline label (`l.sym.addr`, privileged) boxed as a `c-ptr` value; the label comes from the module callback table.
func xaAirLLowerFfiCb(expr any, inTail any, wantMv any, kstk any, st any) any {
	if (!alTruthy(xaFfiCbCanonP(expr))) {
		return xaAirLCont([]any{alSym("err"), "air-lower: malformed internal ffi-callback form"}, kstk, st)
	} else {
		cb := xaFfiCbDecode(expr)
		lbl := alGet(xaAirLStDatatbl(st), alCat("CB:", xaFfiCbSigKey(nth(1, cb), nth(2, cb), nth(3, cb))))
		if (!stringp(lbl)) {
			return xaAirLCont(
				[]any{
					alSym("err"),
					alCat("air-lower: ffi-callback trampoline label not registered for ", nth(1, cb)),
				},
				kstk,
				st,
			)
		} else {
			st0 := xaAirLEmitFfiSbGate(xaAirLStAddCap(st, 512))
			ra := xaAirLEmit1("cba", "i64", "l.sym.addr", []any{[]any{alSym("imm-sym"), lbl}}, st0)
			rv := xaAirLEmit1(
				"cbv",
				"val",
				"call.rt",
				[]any{[]any{alSym("imm-sym"), "rt_ffi_u64_to_val"}, []any{alSym("var"), alHead(ra)}},
				alTail(ra),
			)
			return xaAirLReturn([]any{alSym("ok"), alHead(rv)}, inTail, wantMv, kstk, alTail(rv))
		}
	}
}

// Seed a lowering data table with `"CB:<sig-key>" -> "__alien_cb_<N>_<fn>"` entries from a callback key map.
func xaAirLSeedCbTbl(ks any, cbMap any, tbl any) any {
	if (ks == nil) {
		return tbl
	} else {
		return xaAirLSeedCbTbl(
			alTail(ks),
			cbMap,
			alPut(tbl, alCat("CB:", alHead(ks)), alGet(cbMap, alHead(ks))),
		)
	}
}

// Build the initial lowering data table holding the module's callback labels (empty map when there are none).
func xaAirLCbDataTbl(cbMap any) any {
	if ((cbMap == nil) || (alLen(cbMap) == 0)) {
		return map[any]any{}
	} else {
		return xaAirLSeedCbTbl(mapKeys(cbMap), cbMap, map[any]any{})
	}
}

// Tail-recursively marshal all evaluated Alien arguments of an `extern-c` call into raw AIR operands, counting `c-str` args.
func xaAirLExtMarshalArgs(vnames any, params any, acc any, cstrCnt any, st any) any {
	if ((vnames == nil) || (params == nil)) {
		return []any{reverse(acc), cstrCnt, st}
	} else {
		ty := alTail(alHead(params))
		r := xaAirLExtMarshalOne(alHead(vnames), ty, st)
		nc := func() any { if alEqual(ty, "c-str") { return alWrap((cstrCnt + 1)) }; return cstrCnt }()
		return xaAirLExtMarshalArgs(
			alTail(vnames),
			alTail(params),
			alCons([]any{alSym("var"), alHead(r)}, acc),
			nc,
			alTail(r),
		)
	}
}

// Emit the `call.ext` instruction with raw return type matching `rty` (or 0 dsts for `"void"`).
func xaAirLExtEmitCall(rty any, cargs any, attrs any, st any) any {
	if alEqual(rty, "void") {
		return alCons(nil, xaAirLEmitInst(xaAirMkInst(nil, "call.ext", cargs, nil, nil, attrs), st))
	} else if alEqual(rty, "f64") {
		return xaAirLEmit1Attrs("er", "f64", "call.ext", cargs, attrs, st)
	} else if alEqual(rty, "f32") {
		return xaAirLEmit1Attrs("er", "f32", "call.ext", cargs, attrs, st)
	} else {
		return xaAirLEmit1Attrs("er", "i64", "call.ext", cargs, attrs, st)
	}
}

// Emit `cnt` calls to `rt_ffi_cleanup_pop_one` to unwind temporary `c-str` argument buffers after `call.ext`.
func xaAirLExtEmitCleanups(cnt any, st any) any {
	if (cnt <= 0) {
		return st
	} else {
		return xaAirLExtEmitCleanups(
			alWrap((cnt - 1)),
			xaAirLEmit0("call.rt", []any{[]any{alSym("imm-sym"), "rt_ffi_cleanup_pop_one"}}, st),
		)
	}
}

// Unmarshal the raw C-ABI return value of `call.ext` back into a tagged Alien `val` (a C `bool` keeps only its
// ABI-defined low byte, so garbage above bit 7 in x0/rax never reads as true).
func xaAirLExtUnmarshalRet(rty any, rawV any, st any) any {
	if alEqual(rty, "void") {
		return xaAirLEmitNil(st)
	} else if alEqual(rty, "i64") {
		return xaAirLEmit1(
			"rv",
			"val",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_i64_to_val"}, []any{alSym("var"), rawV}},
			st,
		)
	} else if (alEqual(rty, "u64") || alEqual(rty, "c-ptr")) {
		return xaAirLEmit1(
			"rv",
			"val",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_u64_to_val"}, []any{alSym("var"), rawV}},
			st,
		)
	} else if alEqual(rty, "i32") {
		r1 := xaAirLEmit1(
			"s1",
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), rawV}, []any{alSym("imm-i"), 32}},
			st,
		)
		r2 := xaAirLEmit1(
			"s2",
			"i64",
			"l.sar",
			[]any{[]any{alSym("var"), alHead(r1)}, []any{alSym("imm-i"), 32}},
			alTail(r1),
		)
		return xaAirLEmit1(
			"rv",
			"val",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_i64_to_val"}, []any{alSym("var"), alHead(r2)}},
			alTail(r2),
		)
	} else if alEqual(rty, "u32") {
		r1 := xaAirLEmit1(
			"u1",
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), rawV}, []any{alSym("imm-i"), 4294967295}},
			st,
		)
		return xaAirLEmit1(
			"rv",
			"val",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_u64_to_val"}, []any{alSym("var"), alHead(r1)}},
			alTail(r1),
		)
	} else if alEqual(rty, "f64") {
		return xaAirLEmit1(
			"rv",
			"val",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_box_f64"}, []any{alSym("var"), rawV}},
			st,
		)
	} else if alEqual(rty, "f32") {
		r1 := xaAirLEmit1("fd", "f64", "l.cvt.f64.f32", []any{[]any{alSym("var"), rawV}}, st)
		return xaAirLEmit1(
			"rv",
			"val",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_box_f64"}, []any{alSym("var"), alHead(r1)}},
			alTail(r1),
		)
	} else if alEqual(rty, "bool") {
		r1 := xaAirLEmit1(
			"b8",
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), rawV}, []any{alSym("imm-i"), 255}},
			st,
		)
		return xaAirLEmit1(
			"rv",
			"val",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_ffi_bool_to_val"}, []any{alSym("var"), alHead(r1)}},
			alTail(r1),
		)
	} else {
		return xaAirLEmitNil(st)
	}
}

// Test whether any signature entry in `fn-sigs` represents an `(extern-c ...)` declaration.
func xaAirLHasExternCSigsLoop(ks any, fnSigs any) any {
	if (ks == nil) {
		return nil
	} else {
		sig := xaSbGetVal(alHead(ks), fnSigs)
		if (pairp(sig) && (xaListLen(sig) > 6) && alEq(nth(6, sig), alSym("extern-c"))) {
			return true
		} else {
			return xaAirLHasExternCSigsLoop(alTail(ks), fnSigs)
		}
	}
}

// Return true when `fn-sigs` contains at least one `(extern-c ...)` declaration.
func xaAirLHasExternCSigsP(fnSigs any) any {
	if (fnSigs == nil) {
		return nil
	} else {
		return xaAirLHasExternCSigsLoop(mapKeys(fnSigs), fnSigs)
	}
}

// Seed `fn-sigs` with `(extern-c ...)` declarations collected on `cmod`.
func xaAirLCmodAddExterns(exts any, fnSigs any) any {
	if (exts == nil) {
		return fnSigs
	} else {
		d := alHead(exts)
		anm := xaFfiExtAlienName(d)
		csym := xaFfiExtCSym(d)
		ps := xaFfiExtParams(d)
		rty := xaFfiExtRet(d)
		return xaAirLCmodAddExterns(
			alTail(exts),
			xaSbPut(
				anm,
				[]any{xaFfiListLen(ps), 1, 512, nil, nil, nil, alSym("extern-c"), csym, ps, rty},
				fnSigs,
			),
		)
	}
}

// Lower a module's top-level S-expression forms into an AIR-H module, supporting custom entry name,
// pure-closure flag, and external function signatures.
func xaAirLowerModFormsExt(modName any, forms0 any, topFnName any, pureCloVerified any, extSigs any) any {
	mn := func() any {
		s := xaAirIdentStr(modName)
		if stringp(s) {
			return s
		} else {
			return "module"
		}
	}()
	tfn := func() any {
		if (topFnName == nil) {
			return "xa_main"
		} else if (stringp(topFnName) && (alLen(topFnName) > 0)) {
			return topFnName
		} else {
			ts := xaAirIdentStr(topFnName)
			if stringp(ts) {
				return ts
			} else {
				return "xa_main"
			}
		}
	}()
	if (!alTruthy(xaAirProperListP(forms0))) {
		return xaAirErr("air-lower: forms must be a proper list")
	} else {
		forms := alHead(xaFfiCbRewriteBody(forms0))
		cbMap := alTail(xaFfiCollectCallbacksForms(forms))
		sr := xaAirLScanTopLoop(
			forms,
			func() any { if (extSigs == nil) { return map[any]any{} }; return extSigs }(),
			nil,
			nil,
			tfn,
		)
		if alTruthy(xaAirErrP(sr)) {
			return sr
		} else {
			fnSigs := nth(0, alTail(sr))
			defs := nth(1, alTail(sr))
			hasExt := alOr(xaAirLHasExternCSigsP(fnSigs), func() any { return (alLen(cbMap) > 0) })
			st0 := xaAirLMkSt(fnSigs, xaAirLCbDataTbl(cbMap), nil, 0)
			st0a := xaAirLStSetOpts(st0, pureCloVerified, nil, nil, tfn)
			lr := xaAirLLowerDefsLoop(defs, st0a, nil)
			if alTruthy(xaAirErrP(lr)) {
				return lr
			} else {
				fns0 := alHead(alTail(lr))
				data := alTail(alTail(lr))
				fns := xaAirLFixEffectsOpts(fns0, hasExt)
				mattrs := func() any { if alTruthy(hasExt) { return []any{"target-independent", "privileged"} }; return []any{"target-independent"} }()
				return xaAirOk(xaAirMkMod(mn, data, fns, mattrs))
			}
		}
	}
}

// Internal wrapper forwarding module-form lowering with no external signatures.
func xaAirLLowerModFormsOpts(modName any, forms any, topFnName any, pureCloVerified any) any {
	return xaAirLowerModFormsExt(modName, forms, topFnName, pureCloVerified, nil)
}

// Test whether a string appears in a list of strings (used for reserved-name and capability-list checks).
func xaAirLCmodInStrListP(s string, xs XaAirLStrList) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(s, alHead(xs)) {
		return true
	} else {
		return xaAirLCmodInStrListP(s, alTail(xs))
	}
}

// Convert a compiler-module `struct:<name>` type string into its runtime tag symbol name `__struct_<name>`.
func xaAirLCmodTagSymName(pt string) string {
	low := stringDowncase(pt)
	if ((alLen(low) >= 7) && alEqual(alSub(low, 0, 7), "struct:")) {
		return alCat("__struct_", alSub(low, 7, alLen(low)))
	} else {
		return alCat("__struct_", low)
	}
}

// Collapse a function body expression list into a single expression (wrapping multi-form bodies in `progn`).
func xaAirLCmodBodyExpr(body []any) any {
	if (body == nil) {
		return nil
	} else if (alTail(body) == nil) {
		return alHead(body)
	} else {
		return alCons(alSym("progn"), body)
	}
}

// Tail-recursively parse a non-empty unsigned decimal integer string, returning `nil` on invalid characters.
func xaAirLParseUintLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xaAirLParseUintLoop(s, alWrap((i + 1)), n, alWrap((alWrap((acc * 10)) + alWrap((c - 48)))))
		} else {
			return nil
		}
	}
}

// Parse a non-empty unsigned decimal string into an integer, or `nil` if empty or non-decimal.
func xaAirLParseUint(s any) any {
	if (stringp(s) && (alLen(s) > 0)) {
		return xaAirLParseUintLoop(s, 0, alLen(s), 0)
	} else {
		return nil
	}
}

// Strip one or more leading `"opt:"` prefixes from a normalized optional runtime type string.
func xaAirLStripOptPfx(s any) any {
	if (stringp(s) && (alLen(s) >= 5) && alEqual(alSub(s, 0, 4), "opt:")) {
		return xaAirLStripOptPfx(alSub(s, 4, alLen(s)))
	} else {
		return s
	}
}

// True when string `s` starts with prefix `p` and carries at least one byte after it.
func xaAirLVnPfxP(s any, p any) any {
	return ((alLen(s) > alLen(p)) && alEqual(alSub(s, 0, alLen(p)), p))
}

// Pair a length-indexed descriptor's AIR kind with the fixed length parsed from its `<N>` suffix, or nil
// when the suffix is not a decimal count.
func xaAirLVnMk(kind any, ns any) any {
	if alTruthy(xaVecnSymSuffixP(ns)) {
		return alCons(kind, nil)
	} else {
		n := xaAirLParseUint(ns)
		if (n == nil) {
			return nil
		} else {
			return alCons(kind, n)
		}
	}
}

// Split a Wave-T9B length-indexed vector descriptor (`"vecn:4"`, `"f64vn:16"`, `"i64vn:15"`, `"f32vn:8"`,
// `"i32vn:4"`, `"u8vn:16"`) into `(air-kind . N)`; nil for every other normalized type code. `"vecn:<N>"` is a
// plain boxed vector (subtag 104) of exactly `N` elements, exactly the shape `"tup:<N>"` already describes.
func xaAirLVnSpec(pt any) any {
	if (!stringp(pt)) {
		return nil
	} else if alTruthy(xaAirLVnPfxP(pt, "vecn:")) {
		return xaAirLVnMk("vec", alSub(pt, 5, alLen(pt)))
	} else if alTruthy(xaAirLVnPfxP(pt, "f64vn:")) {
		return xaAirLVnMk("f64-vec", alSub(pt, 6, alLen(pt)))
	} else if alTruthy(xaAirLVnPfxP(pt, "i64vn:")) {
		return xaAirLVnMk("i64-vec", alSub(pt, 6, alLen(pt)))
	} else if alTruthy(xaAirLVnPfxP(pt, "f32vn:")) {
		return xaAirLVnMk("f32-vec", alSub(pt, 6, alLen(pt)))
	} else if alTruthy(xaAirLVnPfxP(pt, "i32vn:")) {
		return xaAirLVnMk("i32-vec", alSub(pt, 6, alLen(pt)))
	} else if alTruthy(xaAirLVnPfxP(pt, "u8vn:")) {
		return xaAirLVnMk("u8-vec", alSub(pt, 5, alLen(pt)))
	} else {
		return nil
	}
}

// True for a typed (non plain-vector) length-indexed guard descriptor `(tvec <air-kind> N)`.
func xaAirLGkTvecP(gk any) any {
	return (pairp(gk) && alEq(alHead(gk), alSym("tvec")))
}

// Synthesize an inline primitive predicate expression for the inner type of an `"opt:<inner>"` guard.
func xaAirLCmodPrimGuardExpr(varSym any, pt any) any {
	if alEqual(pt, "i64") {
		return []any{alSym("__xa_fixp"), varSym}
	} else if (alEqual(pt, "int") || alEqual(pt, "integer")) {
		return []any{
			alSym("and"),
			[]any{alSym("__xa_b_numberp"), varSym},
			[]any{alSym("__xa_b_not"), []any{alSym("__xa_b_f64p"), varSym}},
		}
	} else if (alEqual(pt, "num") || alEqual(pt, "number")) {
		return []any{alSym("or"), []any{alSym("__xa_b_numberp"), varSym}, []any{alSym("__xa_b_f64p"), varSym}}
	} else if alEqual(pt, "f64") {
		return []any{alSym("__xa_b_f64p"), varSym}
	} else if alEqual(pt, "str") {
		return []any{alSym("__xa_b_stringp"), varSym}
	} else if alEqual(pt, "sym") {
		return []any{alSym("__xa_b_symbolp"), varSym}
	} else if alTruthy(xaSymLitP(pt)) {
		return xaSymGuardAst(varSym, xaSymLitName(pt))
	} else if alEqual(pt, "pair") {
		return []any{alSym("__xa_b_pairp"), varSym}
	} else if alEqual(pt, "list") {
		return []any{alSym("or"), []any{alSym("__xa_b_null"), varSym}, []any{alSym("__xa_b_pairp"), varSym}}
	} else if alEqual(pt, "fn") {
		return []any{alSym("__xa_b_functionp"), varSym}
	} else if alEqual(pt, "vec") {
		return []any{alSym("__xa_b_vecp"), varSym}
	} else if alEqual(pt, "map") {
		return []any{alSym("__xa_b_mapp"), varSym}
	} else if alEqual(pt, "slice") {
		return []any{alSym("__xa_b_slicep"), varSym}
	} else if alEqual(pt, "strbuf") {
		return []any{alSym("__xa_b_strbufp"), varSym}
	} else if alEqual(pt, "pid") {
		return []any{alSym("__xa_b_pidp"), varSym}
	} else if alEqual(pt, "future") {
		return []any{alSym("__xa_b_futurep"), varSym}
	} else if alEqual(pt, "i64-vec") {
		return []any{alSym("__xa_b_i64-vecp"), varSym}
	} else if alEqual(pt, "f64-vec") {
		return []any{alSym("__xa_b_f64-vecp"), varSym}
	} else if alEqual(pt, "f32-vec") {
		return []any{alSym("__xa_b_f32-vecp"), varSym}
	} else if alEqual(pt, "i32-vec") {
		return []any{alSym("__xa_b_i32-vecp"), varSym}
	} else if alEqual(pt, "u8-vec") {
		return []any{alSym("__xa_b_u8-vecp"), varSym}
	} else {
		return nil
	}
}

// Synthesize a source-level runtime guard expression for non-optional complex types (`pvec`, `tup:<N>`,
// the Wave-T9B length-indexed vector descriptors, boxed/raw structs, and ADTs). `future` and `strbuf` use
// scalar `h.check`, preserving the entry binding's ownership facts.
func xaAirLCmodStructGuardNonopt(varSym any, pt any, cmod any) any {
	if (!stringp(pt)) {
		return nil
	} else if alTruthy(xaSymLitP(pt)) {
		return xaSymGuardAst(varSym, xaSymLitName(pt))
	} else if (!(xaAirLVnSpec(pt) == nil)) {
		sp := xaAirLVnSpec(pt)
		if alEqual(alHead(sp), "vec") {
			return xaVecnGuardAndLen(
				[]any{alSym("__xa_plain_vec_p"), varSym},
				[]any{alSym("__xa_b_vec-len"), varSym},
				alTail(sp),
			)
		} else {
			return xaVecnGuardAndLen(
				xaAirLCmodPrimGuardExpr(varSym, alHead(sp)),
				[]any{alSym("__xa_b_len"), varSym},
				alTail(sp),
			)
		}
	} else if ((alLen(pt) >= 5) && alEqual(alSub(pt, 0, 4), "tup:")) {
		n := xaAirLParseUint(alSub(pt, 4, alLen(pt)))
		if (n == nil) {
			return nil
		} else {
			return []any{
				alSym("and"),
				[]any{alSym("__xa_plain_vec_p"), varSym},
				[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), varSym}, n},
			}
		}
	} else if alEqual(pt, "pvec") {
		return []any{
			alSym("and"),
			[]any{alSym("__xa_plain_vec_p"), varSym},
			[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), varSym}, 5},
			[]any{
				alSym("__xa_b_eq"),
				[]any{alSym("__xa_b_vec-ref"), varSym, 0},
				[]any{alSym("quote"), alSym("__pvec")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("__air_pcnt"), []any{alSym("__xa_b_vec-ref"), varSym, 1}},
					[]any{alSym("__air_pshf"), []any{alSym("__xa_b_vec-ref"), varSym, 2}},
					[]any{alSym("__air_proot"), []any{alSym("__xa_b_vec-ref"), varSym, 3}},
					[]any{alSym("__air_ptail"), []any{alSym("__xa_b_vec-ref"), varSym, 4}},
				},
				[]any{
					alSym("and"),
					[]any{alSym("__xa_b_numberp"), alSym("__air_pcnt")},
					[]any{alSym("__xa_b_>="), alSym("__air_pcnt"), 0},
					[]any{alSym("__xa_b_<="), alSym("__air_pcnt"), 1152921504606846975},
					[]any{alSym("__xa_b_numberp"), alSym("__air_pshf")},
					[]any{alSym("__xa_b_>="), alSym("__air_pshf"), 5},
					[]any{alSym("__xa_b_<="), alSym("__air_pshf"), 60},
					[]any{
						alSym("if"),
						[]any{alSym("__xa_b_fx="), alSym("__air_pshf"), 60},
						true,
						[]any{
							alSym("__xa_b_fx="),
							[]any{
								alSym("__xa_b_fxand"),
								[]any{alSym("__xa_b_fxshr"), 37191016277640224, alSym("__air_pshf")},
								1,
							},
							1,
						},
					},
					[]any{alSym("__xa_b_vecp"), alSym("__air_ptail")},
					[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), alSym("__air_ptail")}, 32},
					[]any{
						alSym("or"),
						[]any{alSym("__xa_b_null"), alSym("__air_proot")},
						[]any{
							alSym("and"),
							[]any{alSym("__xa_b_vecp"), alSym("__air_proot")},
							[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), alSym("__air_proot")}, 32},
						},
					},
				},
			},
		}
	} else {
		nf := xaTypStructNf(pt, cmod)
		if numberp(nf) {
			tsym := alSym(xaAirLCmodTagSymName(pt))
			if (alTruthy(xaTypStructAllF64P(pt, cmod)) && (nf >= 1)) {
				return []any{alSym("__xa_raw_f64_struct_p"), varSym, nf, []any{alSym("quote"), tsym}}
			} else if (alTruthy(xaTypStructAllI64P(pt, cmod)) && (nf >= 1)) {
				return []any{alSym("__xa_raw_i64_struct_p"), varSym, nf, []any{alSym("quote"), tsym}}
			} else {
				return []any{
					alSym("and"),
					[]any{alSym("__xa_plain_vec_p"), varSym},
					[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), varSym}, (nf + 1)},
					[]any{
						alSym("__xa_b_eq"),
						[]any{alSym("__xa_b_vec-ref"), varSym, 0},
						[]any{alSym("quote"), tsym},
					},
				}
			}
		} else if ((!(xaTypDataRec(pt, cmod) == nil)) || ((alLen(pt) >= 4) && alEqual(alSub(pt, 0, 4), "adt:"))) {
			dpt := func() any { if ((alLen(pt) >= 4) && alEqual(alSub(pt, 0, 4), "adt:")) { return alCat("data:", alSub(pt, 4, alLen(pt))) }; return pt }()
			drec := xaTypDataRec(dpt, cmod)
			if (drec == nil) {
				return nil
			} else {
				base := alHead(drec)
				nvars := xaListLen(nth(1, drec))
				return []any{
					alSym("and"),
					[]any{alSym("__xa_plain_vec_p"), varSym},
					[]any{alSym("__xa_b_fx>="), []any{alSym("__xa_b_vec-len"), varSym}, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("__air_tag"), []any{alSym("__xa_b_vec-ref"), varSym, 0}}},
						[]any{
							alSym("or"),
							[]any{
								alSym("and"),
								[]any{alSym("__xa_fixp"), alSym("__air_tag")},
								[]any{alSym("__xa_b_fx>="), alSym("__air_tag"), base},
								[]any{alSym("__xa_b_fx<"), alSym("__air_tag"), (base + nvars)},
							},
							[]any{
								alSym("and"),
								[]any{alSym("__xa_b_numberp"), alSym("__air_tag")},
								[]any{alSym("__xa_b_>="), alSym("__air_tag"), base},
								[]any{alSym("__xa_b_<"), alSym("__air_tag"), (base + nvars)},
							},
						},
					},
				}
			}
		} else {
			return nil
		}
	}
}

// True for a normalized union type `(cons 'or members)`: a value satisfying any member satisfies the union.
func xaAirLTyOrP(pt any) any {
	return (pairp(pt) && alEq(alHead(pt), alSym("or")))
}

// True for a normalized nullable type `(cons 'opt inner)`.
func xaAirLTyOptP(pt any) any {
	return (pairp(pt) && alEq(alHead(pt), alSym("opt")))
}

// Inner type of a normalized nullable type, accepting both the dotted `(cons 'opt inner)` spelling and the
// `(list 'opt inner)` one.
func xaAirLTyOptInner(pt any) any {
	d := alTail(pt)
	if (!pairp(d)) {
		return d
	} else if (alEq(alHead(d), alSym("or")) || alEq(alHead(d), alSym("opt"))) {
		return d
	} else if (alTail(d) == nil) {
		return alHead(d)
	} else {
		return d
	}
}

// Worklist flattening of a normalized union or nullable type into `(nullable . member-types)`: nested
// `(or ...)` members collapse into one list and every `(opt ...)` or `"opt:<inner>"` member contributes a
// single `nil` short-circuit, so one guard chain covers the whole type.
func xaAirLTyFlattenLoop(stk any, nullable any, acc any) any {
	if (stk == nil) {
		return alCons(nullable, reverse(acc))
	} else if alTruthy(xaAirLTyOrP(alHead(stk))) {
		ms := alTail(alHead(stk))
		if alTruthy(xaAirProperListP(ms)) {
			return xaAirLTyFlattenLoop(xaAppendFast(ms, alTail(stk)), nullable, acc)
		} else {
			return xaAirLTyFlattenLoop(alTail(stk), nullable, alCons(0, acc))
		}
	} else if alTruthy(xaAirLTyOptP(alHead(stk))) {
		return xaAirLTyFlattenLoop(alCons(xaAirLTyOptInner(alHead(stk)), alTail(stk)), true, acc)
	} else if (stringp(alHead(stk)) && (alLen(alHead(stk)) >= 5) && alEqual(alSub(alHead(stk), 0, 4), "opt:")) {
		return xaAirLTyFlattenLoop(alCons(xaAirLStripOptPfx(alHead(stk)), alTail(stk)), true, acc)
	} else {
		return xaAirLTyFlattenLoop(alTail(stk), nullable, alCons(alHead(stk), acc))
	}
}

// Flatten a normalized union or nullable type into `(nullable . member-types)`.
func xaAirLTyFlatten(pt any) any {
	return xaAirLTyFlattenLoop([]any{pt}, nil, nil)
}

// Source-level guard expression for one flattened union member: `1` is a fixnum, a primitive type its own
// predicate (a `!T` unique annotation guards as its base type), and anything else its struct, ADT, `pvec` or
// tuple shape check (nil when it has no guard).
func xaAirLCmodMemberGuardExpr(varSym any, m any, cmod any) any {
	if alEqual(m, 1) {
		return []any{alSym("__xa_fixp"), varSym}
	} else if (!stringp(m)) {
		return nil
	} else {
		b := func() any { if ((alLen(m) > 1) && (alAt(m, 0) == 33)) { return alSub(m, 1, alLen(m)) }; return m }()
		return alOr(
			xaAirLCmodPrimGuardExpr(varSym, b),
			func() any {
				return xaAirLCmodStructGuardNonopt(varSym, b, cmod)
			},
		)
	}
}

// Guard expressions of all union members in order, or nil as soon as one member has no synthesizable guard:
// an unguardable member makes the union unconstrained, so no guard may be emitted for it at all.
func xaAirLCmodOrGuardLoop(varSym any, ms any, cmod any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		g := xaAirLCmodMemberGuardExpr(varSym, alHead(ms), cmod)
		if (g == nil) {
			return nil
		} else {
			return xaAirLCmodOrGuardLoop(varSym, alTail(ms), cmod, alCons(g, acc))
		}
	}
}

// Synthesize a source-level runtime guard expression for a normalized string type code (`opt:<inner>`,
// `tup:<N>`, `pvec`, struct or ADT).
func xaAirLCmodStrGuardExpr(varSym any, pt any, cmod any) any {
	if ((alLen(pt) >= 5) && alEqual(alSub(pt, 0, 4), "opt:")) {
		inner := xaAirLStripOptPfx(pt)
		ig := alOr(
			xaAirLCmodPrimGuardExpr(varSym, inner),
			func() any {
				return xaAirLCmodStructGuardNonopt(varSym, inner, cmod)
			},
		)
		if (ig == nil) {
			return nil
		} else {
			return []any{alSym("or"), []any{alSym("__xa_b_null"), varSym}, ig}
		}
	} else {
		return xaAirLCmodStructGuardNonopt(varSym, pt, cmod)
	}
}

// Synthesize a source-level runtime guard expression validating a struct, ADT, `pvec`, `future`,
// `tup:<N>`, `opt:<inner>`, `(or ...)` union, or `(opt ...)` nullable value.
func xaAirLCmodStructGuardExpr(varSym any, pt any, cmod any) any {
	if stringp(pt) {
		return xaAirLCmodStrGuardExpr(varSym, pt, cmod)
	} else if (alTruthy(xaAirLTyOrP(pt)) || alTruthy(xaAirLTyOptP(pt))) {
		fl := xaAirLTyFlatten(pt)
		gs := xaAirLCmodOrGuardLoop(varSym, alTail(fl), cmod, nil)
		if (gs == nil) {
			return nil
		} else if (alHead(fl) == nil) {
			if (alTail(gs) == nil) {
				return alHead(gs)
			} else {
				return alCons(alSym("or"), gs)
			}
		} else {
			return alCons(alSym("or"), alCons([]any{alSym("__xa_b_null"), varSym}, gs))
		}
	} else {
		return nil
	}
}

// Wrap a compiler-module function body in a `let` checking its struct/ADT return guard before returning.
func xaAirLCmodWrapRetGuard(body any, rtype any, cmod any) any {
	g := xaAirLCmodStructGuardExpr(alSym("__air_ret"), rtype, cmod)
	if (g == nil) {
		return body
	} else {
		return []any{
			[]any{
				alSym("let"),
				[]any{[]any{alSym("__air_ret"), xaAirLCmodBodyExpr(body)}},
				[]any{alSym("if"), g, alSym("__air_ret"), []any{alSym("__xa_b_error"), "Runtime type error\n"}},
			},
		}
	}
}

// Check whether any parameter in a compiler-module function signature requires a synthesized struct/ADT/union
// runtime guard.
func xaAirLCmodHasStructParamP(ptypes any, cmod any) any {
	if (ptypes == nil) {
		return nil
	} else {
		pt := alHead(ptypes)
		if (!(xaAirLCmodStructGuardExpr(alSym("p"), pt, cmod) == nil)) {
			return true
		} else {
			return xaAirLCmodHasStructParamP(alTail(ptypes), cmod)
		}
	}
}

// Zip parameter symbols with their declared types in reverse order for inside-out guard wrapping.
func xaAirLCmodRevParamTypes(params []any, ptypes []any, pacc []any, tacc []any) struct{ Head []any; Tail []any } {
	if (params == nil) {
		return alCons(pacc, tacc)
	} else {
		pt := func() any { if pairp(ptypes) { return alHead(ptypes) }; return 0 }()
		npt := func() any { if pairp(ptypes) { return alTail(ptypes) }; return nil }()
		return xaAirLCmodRevParamTypes(alTail(params), npt, alCons(alHead(params), pacc), alCons(pt, tacc))
	}
}

// Wrap a function body in nested `if` runtime struct/ADT parameter guards preserving left-to-right check order.
func xaAirLCmodWrapParamGuardsRev(rparams []any, rptypes []any, body []any, cmod any) []any {
	if ((rparams == nil) || (rptypes == nil)) {
		return body
	} else {
		p := alHead(rparams)
		pt := alHead(rptypes)
		g0 := xaAirLCmodStructGuardExpr(p, pt, cmod)
		g := xaVecnJoinGuard(g0, xaVecnParamLenGuard(p, pt, alTail(rparams), alTail(rptypes)))
		nbody := func() any {
			if (g == nil) {
				return body
			} else {
				return []any{
					[]any{
						alSym("if"),
						g,
						xaAirLCmodBodyExpr(body),
						[]any{alSym("__xa_b_error"), "Runtime type error\n"},
					},
				}
			}
		}()
		return xaAirLCmodWrapParamGuardsRev(alTail(rparams), alTail(rptypes), nbody, cmod)
	}
}

// The struct/ADT guards are emitted as source calls to `__xa_b_*` aliases and special forms (and bind
// `__air_ret`/`__air_tag`). A user parameter with one of these names would capture them, so such params
// are alpha-renamed first.
func xaAirLCmodGuardReservedNames() XaAirLStrList {
	return []any{
		"__xa_b_vecp",
		"__xa_b_vec-len",
		"__xa_b_vec-ref",
		"__xa_b_eq",
		"__xa_b_fx=",
		"__xa_b_fx>=",
		"__xa_b_fx<",
		"__xa_fixp",
		"__xa_b_numberp",
		"__xa_b_>=",
		"__xa_b_<",
		"__xa_b_<=",
		"__xa_b_fxand",
		"__xa_b_fxshr",
		"__xa_b_null",
		"__xa_b_f64p",
		"__xa_b_stringp",
		"__xa_b_symbolp",
		"__xa_b_pairp",
		"__xa_b_not",
		"__xa_b_functionp",
		"__xa_b_mapp",
		"__xa_b_slicep",
		"__xa_b_strbufp",
		"__xa_b_pidp",
		"__xa_b_futurep",
		"__xa_b_i64-vecp",
		"__xa_b_f64-vecp",
		"__xa_b_f32-vecp",
		"__xa_b_i32-vecp",
		"__xa_b_u8-vecp",
		"__xa_b_len",
		"__xa_b_error",
		"and",
		"or",
		"if",
		"let",
		"quote",
		"__air_ret",
		"__air_tag",
		"__air_pcnt",
		"__air_pshf",
		"__air_proot",
		"__air_ptail",
		"__xa_plain_vec_p",
		"__xa_raw_f64_struct_p",
		"__xa_raw_i64_struct_p",
	}
}

// Check whether any parameter name collides with the builtins/temporaries referenced by synthesized
// struct/ADT guards.
func xaAirLCmodAnyReservedParamP(params []any) bool {
	if (params == nil) {
		return nil
	} else if (symbolp(alHead(params)) &&
		alTruthy(xaAirLCmodInStrListP(alStr(alHead(params)), xaAirLCmodGuardReservedNames()))) {
		return true
	} else {
		return xaAirLCmodAnyReservedParamP(alTail(params))
	}
}

// Generate fresh `__xa_gp<idx>` alpha-renamed parameter symbols so guard expressions cannot be shadowed
// by user parameters.
func xaAirLCmodGuardFreshParams(params []any, idx int64, acc XaAirLSymList) XaAirLSymList {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaAirLCmodGuardFreshParams(
			alTail(params),
			(idx + 1),
			alCons(alSym(alCat("__xa_gp", alStr(idx))), acc),
		)
	}
}

// Recognize a genuine pre-`-O2` generated `__xa_raw_i64_ref` field accessor (whose i64 result can be a bignum,
// skipping a fixnum-only return guard).
func xaAirLCmodRawI64RefP(fname string, body []any, cmod any) bool {
	tt := xaCmodTyptbl(cmod)
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	return xaTypStypesHasRi64RefP(fname, body, st)
}

// Recognize a genuine pre-`-O2` generated raw-i64-struct constructor or single-field `vec-set` updater whose `i64`
// parameters accept bignums within 64-bit range.
func xaAirLCmodRawI64CtorP(fname string, rtype any, body any, cmod any) any {
	if (xaTypStructAllI64P(rtype, cmod) == nil) {
		return nil
	} else {
		tt := xaCmodTyptbl(cmod)
		st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
		return xaTypStypesHasRi64CtorP(fname, body, st)
	}
}

// Map a compiler-module type code (`1` -> `i64`, primitive type string) to a scalar AIR guard name,
// excluding `any`/`bool`/struct/ADT/`pvec`/`tup:`/`opt:`/length-indexed types (`future` uses scalar `h.check`).
func xaAirLCmodTypeSymName(tc any, allowbig any) any {
	if (alTruthy(allowbig) && alEqual(tc, 1)) {
		return nil
	} else if ((tc == nil) || alEqual(tc, 0) || alEqual(tc, "bool") || alEqual(tc, "pvec")) {
		return nil
	} else if alEqual(tc, 1) {
		return "i64"
	} else if (!(xaAirLVnSpec(tc) == nil)) {
		return nil
	} else if alTruthy(xaSymLitP(tc)) {
		return nil
	} else if stringp(tc) {
		if (((alLen(tc) >= 7) && alEqual(alSub(tc, 0, 7), "struct:")) ||
			((alLen(tc) >= 4) && alEqual(alSub(tc, 0, 4), "adt:")) ||
			((alLen(tc) >= 5) && alEqual(alSub(tc, 0, 4), "tup:")) ||
			((alLen(tc) >= 5) && alEqual(alSub(tc, 0, 4), "opt:"))) {
			return nil
		} else {
			return tc
		}
	} else {
		return nil
	}
}

// Map a type string (stripping any leading `!`) to its canonical AIR guard kind.
func xaAirLCmodGuardKindStr(s any) any {
	if ((alLen(s) > 1) && (alAt(s, 0) == 33)) {
		return xaAirLGuardKindSym(alSub(s, 1, alLen(s)))
	} else {
		return xaAirLGuardKindSym(s)
	}
}

// Validate compiler-module function parameters and pair each name with its scalar AIR guard kind.
func xaAirLCmodCollectParams(ps any, ptypes any, allowbig any, seen any, rawsRev any) any {
	if (ps == nil) {
		return xaAirOk(alCons(reverse(rawsRev), seen))
	} else {
		p := alHead(ps)
		if (!symbolp(p)) {
			return xaAirErr("air-lower: malformed parameter")
		} else {
			nm := xaAirLVarSymStr(p)
			if (nm == nil) {
				return xaAirErr("air-lower: invalid parameter name")
			} else if alTruthy(xaSbHasP(nm, seen)) {
				return xaAirErr(alCat("air-lower: duplicate parameter ", nm))
			} else {
				pt := func() any { if pairp(ptypes) { return alHead(ptypes) }; return 0 }()
				npt := func() any { if pairp(ptypes) { return alTail(ptypes) }; return nil }()
				ts := xaAirLCmodTypeSymName(pt, allowbig)
				gk := func() any { if (ts == nil) { return nil }; return xaAirLCmodGuardKindStr(ts) }()
				return xaAirLCmodCollectParams(
					alTail(ps),
					npt,
					allowbig,
					xaSbPut(nm, true, seen),
					alCons(alCons(nm, gk), rawsRev),
				)
			}
		}
	}
}

// Convert a compiler-module function's list of declared capability strings into an AIR capability bitmask.
func xaAirLCmodCapsMask(dcaps any, mask any) any {
	if (dcaps == nil) {
		return xaAirOk(mask)
	} else {
		raw := alHead(dcaps)
		low := stringDowncase(raw)
		bit := xaAirCapBit(low)
		if alEqual(low, "pure") {
			return xaAirErr("air-lower: !pure is removed; functions are pure by default")
		} else if (bit == 0) {
			return xaAirErr(alCat("air-lower: unknown capability !", raw))
		} else {
			return xaAirLCmodCapsMask(alTail(dcaps), (mask | bit))
		}
	}
}

// Build a non-optional structured return-guard descriptor for structs, `pvec`, `future`, `tup:<N>`, the
// Wave-T9B length-indexed vector descriptors, or ADTs.
func xaAirLCmodStructRetGuardNonopt(pt any, cmod any) any {
	if (!stringp(pt)) {
		return nil
	} else if alEqual(pt, "pvec") {
		return []any{alSym("pvec")}
	} else if alEqual(pt, "future") {
		return "future"
	} else if (!(xaAirLVnSpec(pt) == nil)) {
		sp := xaAirLVnSpec(pt)
		if alEqual(alHead(sp), "vec") {
			return []any{alSym("tup"), alTail(sp)}
		} else if (alTail(sp) == nil) {
			return xaAirLCmodGuardKindStr(alHead(sp))
		} else {
			return []any{alSym("tvec"), alHead(sp), alTail(sp)}
		}
	} else if ((alLen(pt) >= 5) && alEqual(alSub(pt, 0, 4), "tup:")) {
		n := xaAirLParseUint(alSub(pt, 4, alLen(pt)))
		if (n == nil) {
			return nil
		} else {
			return []any{alSym("tup"), n}
		}
	} else {
		nf := xaTypStructNf(pt, cmod)
		if numberp(nf) {
			tsym := xaAirLCmodTagSymName(pt)
			if (alTruthy(xaTypStructAllF64P(pt, cmod)) && (nf >= 1)) {
				return []any{alSym("raw-f64-struct"), nf, tsym}
			} else if (alTruthy(xaTypStructAllI64P(pt, cmod)) && (nf >= 1)) {
				return []any{alSym("raw-i64-struct"), nf, tsym}
			} else {
				return []any{alSym("struct"), nf, tsym}
			}
		} else if ((!(xaTypDataRec(pt, cmod) == nil)) || ((alLen(pt) >= 4) && alEqual(alSub(pt, 0, 4), "adt:"))) {
			dpt := func() any { if ((alLen(pt) >= 4) && alEqual(alSub(pt, 0, 4), "adt:")) { return alCat("data:", alSub(pt, 4, alLen(pt))) }; return pt }()
			drec := xaTypDataRec(dpt, cmod)
			if (drec == nil) {
				return nil
			} else {
				return []any{alSym("adt"), alHead(drec), xaListLen(nth(1, drec))}
			}
		} else {
			return nil
		}
	}
}

// Structured guard descriptor for one flattened union member: a scalar AIR kind name, or the composite
// descriptor of a struct, ADT, `pvec` or tuple member (nil when the member has no runtime guard).
func xaAirLCmodMemberRetGuard(m any, cmod any) any {
	if alEqual(m, 1) {
		return "fix"
	} else if (!stringp(m)) {
		return nil
	} else {
		return alOr(xaAirLCmodStructRetGuardNonopt(m, cmod), func() any { return xaAirLCmodGuardKindStr(m) })
	}
}

// Member descriptors of a union in order, or nil as soon as one member has no guard (which leaves the union
// unconstrained, so no guard may be emitted for it).
func xaAirLCmodOrRetGuardLoop(ms any, cmod any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		d := xaAirLCmodMemberRetGuard(alHead(ms), cmod)
		if (d == nil) {
			return nil
		} else {
			return xaAirLCmodOrRetGuardLoop(alTail(ms), cmod, alCons(d, acc))
		}
	}
}

// Build a structured return-guard descriptor for a struct, `pvec`, `future`, `tup:<N>`, `opt:<inner>`, ADT,
// `(or ...)` union, or `(opt ...)` nullable return type.
func xaAirLCmodStructRetGuard(pt any, cmod any) any {
	if (alTruthy(xaAirLTyOrP(pt)) || alTruthy(xaAirLTyOptP(pt))) {
		fl := xaAirLTyFlatten(pt)
		ds := xaAirLCmodOrRetGuardLoop(alTail(fl), cmod, nil)
		if (ds == nil) {
			return nil
		} else if (alHead(fl) == nil) {
			if (alTail(ds) == nil) {
				return alHead(ds)
			} else {
				return alCons(alSym("or"), ds)
			}
		} else {
			return []any{
				alSym("opt"),
				func() any { if (alTail(ds) == nil) { return alHead(ds) }; return alCons(alSym("or"), ds) }(),
			}
		}
	} else if (!stringp(pt)) {
		return nil
	} else if ((alLen(pt) >= 5) && alEqual(alSub(pt, 0, 4), "opt:")) {
		inner := xaAirLStripOptPfx(pt)
		ig := alOr(
			xaAirLCmodStructRetGuardNonopt(inner, cmod),
			func() any {
				return xaAirLGuardKindSym(inner)
			},
		)
		if (ig == nil) {
			return nil
		} else {
			return []any{alSym("opt"), ig}
		}
	} else {
		return xaAirLCmodStructRetGuardNonopt(pt, cmod)
	}
}

// Convert one compiled-module (`cmod`) function record into an AIR-lowerable def record with struct/ADT
// guards, tracing, and caps.
func xaAirLCmodBuildDef(fname any, frec any, cmod any, ftypes any, fncaps any, tfn any) any {
	if alEqual(fname, "xa-std-lparen") {
		return xaAirOk([]any{"xa-std-lparen", nil, 1, 0, []any{xaStdLparen()}, nil, nil, nil, nil, nil})
	} else if alEqual(fname, "xa-std-rparen") {
		return xaAirOk([]any{"xa-std-rparen", nil, 1, 0, []any{xaStdRparen()}, nil, nil, nil, nil, nil})
	} else {
		oparams0 := nth(2, frec)
		body0 := nth(3, frec)
		obody1 := func() any { if (body0 == nil) { return []any{nil} }; return body0 }()
		fthit := func() any { if (ftypes == nil) { return nil }; return xaSbGet(fname, ftypes) }()
		ptypes := func() any { if (fthit == nil) { return nil }; return alHead(alTail(fthit)) }()
		rtype := func() any { if (fthit == nil) { return 0 }; return alTail(alTail(fthit)) }()
		sguard := xaAirLCmodStructRetGuard(rtype, cmod)
		symret := func() any { if (sguard == nil) { return xaAirLCmodStructGuardExpr(alSym("__air_ret"), rtype, cmod) }; return nil }()
		guardP := alOr((!(symret == nil)), func() any { return xaAirLCmodHasStructParamP(ptypes, cmod) })
		renameP := alAnd(guardP, func() any { return xaAirLCmodAnyReservedParamP(oparams0) })
		params0 := func() any { if alTruthy(renameP) { return xaAirLCmodGuardFreshParams(oparams0, 0, nil) }; return oparams0 }()
		body1 := func() any { if alTruthy(renameP) { return []any{alCons(alSym("let"), alCons(xaTraceParamBnds(oparams0, params0, nil), obody1))} }; return obody1 }()
		tracedP := alAnd((!(tfn == nil)), func() any { return xaTraceMatchesP(tfn, fname) })
		tr := func() any { if alTruthy(tracedP) { return xaMaybeTraceFn(fname, params0, body1, cmod) }; return alCons(params0, body1) }()
		useParams := alHead(tr)
		body3 := alTail(tr)
		body3r := xaVecnWrapRetGuards(body3, rtype, symret, useParams, ptypes, cmod)
		body4 := func() any {
			if (!alTruthy(guardP)) {
				return body3r
			} else {
				rp := xaAirLCmodRevParamTypes(useParams, ptypes, nil, nil)
				return xaAirLCmodWrapParamGuardsRev(alHead(rp), alTail(rp), body3r, cmod)
			}
		}()
		body := xaAirLStripContracts(body4)
		allowbig := xaAirLCmodRawI64CtorP(fname, rtype, obody1, cmod)
		pr := xaAirLCmodCollectParams(useParams, ptypes, allowbig, map[any]any{}, nil)
		if alTruthy(xaAirErrP(pr)) {
			return pr
		} else if (xaListLen(useParams) > 1030) {
			return xaAirErr(alCat("air-lower: Too many function parameters (max 1030) in ", fname))
		} else if (body == nil) {
			return xaAirErr(alCat("air-lower: empty body in ", fname))
		} else {
			chit := func() any { if (fncaps == nil) { return nil }; return xaSbGet(fname, fncaps) }()
			cspec := func() any { if ((chit == nil) || (alTail(chit) == nil)) { return nil }; return alTail(chit) }()
			dcaps0 := func() any { if (cspec == nil) { return nil }; return alHead(cspec) }()
			needIo := alAnd(
				(!(tfn == nil)),
				func() any {
					return alOr(tracedP, func() any { return (!alTruthy(xaTraceStdHelperP(fname))) })
				},
			)
			dcaps := func() any { if (alTruthy(needIo) && (xaAirLCmodInStrListP("io", dcaps0) == nil)) { return alCons("io", dcaps0) }; return dcaps0 }()
			cr := func() any { if (dcaps == nil) { return xaAirOk(0) }; return xaAirLCmodCapsMask(dcaps, 0) }()
			if alTruthy(xaAirErrP(cr)) {
				return cr
			} else {
				pinfo := xaAirLFinalizeParamsLoop(alHead(alTail(pr)), alTail(alTail(pr)), 0, nil, nil, nil)
				rsymStr := func() any {
					if (!(sguard == nil)) {
						return nil
					} else if (alEqual(rtype, 1) && alTruthy(xaAirLCmodRawI64RefP(fname, obody1, cmod))) {
						return nil
					} else if ((alEqual(rtype, 0) ||
							alEqual(rtype, "bool") ||
							alTruthy(xaAirLTyOrP(rtype)) ||
							alTruthy(xaAirLTyOptP(rtype))) &&
						alEqual(xaCmodDeclaredRetcnt(fname, cmod), 1)) {
						return "any"
					} else {
						return xaAirLCmodTypeSymName(rtype, nil)
					}
				}()
				hasRet := ((!(sguard == nil)) || (!(rsymStr == nil)))
				rgk := func() any {
					if (!(sguard == nil)) {
						return sguard
					} else if alTruthy(hasRet) {
						return xaAirLCmodGuardKindStr(rsymStr)
					} else {
						return nil
					}
				}()
				rguards := func() any { if (rgk == nil) { return nil }; return []any{rgk} }()
				fbipPn := func() any { if alTruthy(xaCmodO2P(cmod)) { return xaAirLCmodFbipPnamesLoop(fname, nth(2, pinfo), cmod, nil, nil) }; return nil }()
				kst := xaAppendFast(
					func() any { if alTruthy(guardP) { return xaAirLCmodRawStructParams(useParams, ptypes, cmod, nil) }; return nil }(),
					xaAirLCmodUniqParams(fname, useParams, cmod),
				)
				sgi := func() any { if (alTruthy(guardP) && (!alTruthy(tracedP))) { return []any{body3r, useParams, ptypes, xaAirLCmodParamDescs(useParams, ptypes, cmod, nil)} }; return nil }()
				return xaAirOk(
					[]any{
						fname,
						nth(0, pinfo),
						1,
						alTail(cr),
						body,
						nil,
						nth(1, pinfo),
						rguards,
						hasRet,
						nth(2, pinfo),
						fbipPn,
						kst,
						sgi,
					},
				)
			}
		}
	}
}

// Unique (`!T`) parameters `(pname uniq base)` of a definition from the uniqueness table (whose checker guarantees
// affine use), for in-place updates (`xa-air-l-fbip-upd-lbl`).
func xaAirLCmodUniqParams(fname any, params any, cmod any) any {
	uhit := xaUqUtblGet(fname, xaCmodUtbl(cmod))
	if ((uhit == nil) || (!pairp(alTail(uhit)))) {
		return nil
	} else {
		return xaAirLCmodUniqParamsLoop(params, alHead(alTail(uhit)), nil)
	}
}

// Zip parameter names with their unique container kinds.
func xaAirLCmodUniqParamsLoop(params any, puniqs any, acc any) any {
	if ((params == nil) || (!pairp(puniqs))) {
		return reverse(acc)
	} else {
		pn := func() any { if symbolp(alHead(params)) { return symbolToString(alHead(params)) }; return alHead(params) }()
		return xaAirLCmodUniqParamsLoop(
			alTail(params),
			alTail(puniqs),
			func() any { if (stringp(pn) && stringp(alHead(puniqs))) { return alCons([]any{pn, alSym("uniq"), alHead(puniqs)}, acc) }; return acc }(),
		)
	}
}

// Struct guard descriptor (`xa-air-l-cmod-struct-ret-guard`) of each parameter's type, nil for the unguarded ones.
func xaAirLCmodParamDescs(params any, ptypes any, cmod any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaAirLCmodParamDescs(
			alTail(params),
			func() any { if pairp(ptypes) { return alTail(ptypes) }; return nil }(),
			cmod,
			alCons(func() any { if pairp(ptypes) { return xaAirLCmodStructRetGuard(alHead(ptypes), cmod) }; return nil }(), acc),
		)
	}
}

// Raw f64/i64 struct parameters `(pname sub nf)` of a definition: each one's struct guard wraps the whole body, so its
// fields can be read unchecked inside it (see `xa-air-l-known-raw-struct-nf`).
func xaAirLCmodRawStructParams(params any, ptypes any, cmod any, acc any) any {
	if ((params == nil) || (!pairp(ptypes))) {
		return reverse(acc)
	} else {
		d := xaAirLCmodStructRetGuard(alHead(ptypes), cmod)
		pn := func() any { if symbolp(alHead(params)) { return symbolToString(alHead(params)) }; return alHead(params) }()
		return xaAirLCmodRawStructParams(
			alTail(params),
			alTail(ptypes),
			cmod,
			func() any {
				if (!(pairp(d) && stringp(pn))) {
					return acc
				} else if alEq(alHead(d), alSym("raw-f64-struct")) {
					return alCons([]any{pn, 120, nth(1, d)}, acc)
				} else if alEq(alHead(d), alSym("raw-i64-struct")) {
					return alCons([]any{pn, 152, nth(1, d)}, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Iterate over a compiler module's ordered function names to build normalized AIR def records and
// signature entries.
func xaAirLCmodScanDefsLoop(names any, funs any, cmod any, ftypes any, fncaps any, tfn any, fnSigs any, defsRev any) any {
	if (names == nil) {
		return xaAirOk(alCons(fnSigs, defsRev))
	} else {
		fname := alHead(names)
		fhit := xaSbGet(fname, funs)
		if (fhit == nil) {
			return xaAirLCmodScanDefsLoop(alTail(names), funs, cmod, ftypes, fncaps, tfn, fnSigs, defsRev)
		} else if alTruthy(xaSbHasP(fname, fnSigs)) {
			return xaAirErr(alCat("air-lower: duplicate function ", fname))
		} else {
			dr := xaAirLCmodBuildDef(fname, alTail(fhit), cmod, ftypes, fncaps, tfn)
			if alTruthy(xaAirErrP(dr)) {
				return dr
			} else {
				d := alTail(dr)
				nsigs := xaSbPut(fname, []any{xaListLen(nth(1, d)), nth(2, d), nth(3, d), nth(7, d)}, fnSigs)
				return xaAirLCmodScanDefsLoop(
					alTail(names),
					funs,
					cmod,
					ftypes,
					fncaps,
					tfn,
					nsigs,
					alCons(d, defsRev),
				)
			}
		}
	}
}

// Parse keyword-style `cmod` lowering options (`mod-name`, `pure-clo`, `ext-sigs`) from a property list.
func xaAirLCmodParsePlist(xs any, mn any, pc any, es any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return []any{mn, pc, es}
	} else {
		k := stringDowncase(alStr(alHead(xs)))
		v := alHead(alTail(xs))
		if (alEqual(k, "mod-name") || alEqual(k, ":mod-name")) {
			return xaAirLCmodParsePlist(
				alTail(alTail(xs)),
				func() any { if stringp(v) { return v }; return mn }(),
				pc,
				es,
			)
		} else if (alEqual(k, "pure-clo") ||
			alEqual(k, ":pure-clo") ||
			alEqual(k, "pure-clo-verified") ||
			alEqual(k, ":pure-clo-verified")) {
			return xaAirLCmodParsePlist(alTail(alTail(xs)), mn, v, es)
		} else if (alEqual(k, "ext-sigs") || alEqual(k, ":ext-sigs")) {
			return xaAirLCmodParsePlist(alTail(alTail(xs)), mn, pc, v)
		} else {
			return xaAirLCmodParsePlist(alTail(alTail(xs)), mn, pc, es)
		}
	}
}

// Normalize flexible `cmod` lowering options (nil, bool, map, plist, or positional list) into `(mod-name
// pure-clo ext-sigs)`.
func xaAirLCmodParseOpts(opts any) any {
	if (opts == nil) {
		return []any{"module", nil, nil}
	} else if alEq(opts, true) {
		return []any{"module", true, nil}
	} else if mapp(opts) {
		mn := alGet(opts, "mod-name")
		return []any{
			func() any { if stringp(mn) { return mn }; return "module" }(),
			alGet(opts, "pure-clo"),
			alGet(opts, "ext-sigs"),
		}
	} else if pairp(opts) {
		if symbolp(alHead(opts)) {
			return xaAirLCmodParsePlist(opts, "module", nil, nil)
		} else {
			mn := nth(0, opts)
			return []any{
				func() any { if stringp(mn) { return mn }; return "module" }(),
				func() any { if pairp(alTail(opts)) { return nth(1, opts) }; return nil }(),
				func() any { if (pairp(alTail(opts)) && pairp(alTail(alTail(opts)))) { return nth(2, opts) }; return nil }(),
			}
		}
	} else {
		return []any{"module", (!(opts == nil)), nil}
	}
}

// True for the kinds a `list` guard accepts (`pair`, `nil`, or the `list` union itself).
func xaAirLCwListKP(k any) any {
	return (alEqual(k, "pair") || alEqual(k, "nil") || alEqual(k, "list"))
}

// True for the kinds a `number` guard accepts (fixnum, bigint, boxed `f64`, or the `number` union itself).
func xaAirLCwNumKP(k any) any {
	return (alEqual(k, "fix") || alEqual(k, "bigint") || alEqual(k, "f64") || alEqual(k, "number"))
}

// True for a struct/tuple kind: `(S . desc)` for a value passing guard descriptor `desc` (`(raw-f64-struct nf tag)`,
// `(raw-i64-struct nf tag)`, `(struct nf tag)`, `(adt base nvars)`, `(pvec)`, or `(tup n)`), or `(R lo hi [len])`
// for a plain vector whose slot 0 is a fixnum ADT tag in `[lo, hi]` with optional exact length `len`.
func xaAirLCwStP(k any) any {
	return (pairp(k) && (alEq(alHead(k), alSym("s")) || alEq(alHead(k), alSym("r"))))
}

// True for an optional nullable kind `(O . inner)`.
func xaAirLCwOptP(k any) any {
	return (pairp(k) && alEq(alHead(k), alSym("o")))
}

// Exact plain boxed vector (subtag 104) length of a struct/tuple kind, or nil when unknown or raw-struct.
func xaAirLCwStPlainLen(k any) any {
	if (!alTruthy(xaAirLCwStP(k))) {
		return nil
	} else if alEq(alHead(k), alSym("s")) {
		t1 := nth(1, k)
		if alEq(t1, alSym("tup")) {
			return nth(2, k)
		} else if alEq(t1, alSym("struct")) {
			return alWrap((nth(2, k) + 1))
		} else if alEq(t1, alSym("pvec")) {
			return 5
		} else {
			return nil
		}
	} else if (xaListLen(k) > 3) {
		return nth(3, k)
	} else {
		return nil
	}
}

// AIR kind every value of struct/tuple kind `k` has: raw structs and length-indexed typed vectors keep their
// own subtag kind, the others are plain vectors.
func xaAirLCwStBase(k any) any {
	if (alEq(alHead(k), alSym("s")) && alEq(nth(1, k), alSym("raw-f64-struct"))) {
		return "raw-f64-struct"
	} else if (alEq(alHead(k), alSym("s")) && alEq(nth(1, k), alSym("raw-i64-struct"))) {
		return "raw-i64-struct"
	} else if (alEq(alHead(k), alSym("s")) && alEq(nth(1, k), alSym("tvec"))) {
		return nth(2, k)
	} else {
		return "vec"
	}
}

// Closed-world kind of a non-optional structured guard descriptor (`struct`, `raw-*`, `adt`, `pvec`, `tup`,
// `tvec`), else `'none`. A `(or ...)` union admits values of several kinds at once, so it is deliberately
// unknown here: no caller may read one concrete kind out of it, and no guard of it is ever proven redundant.
func xaAirLCwDescKindNonopt(d any) any {
	if stringp(d) {
		return d
	} else if alTruthy(xaAirLGkOrP(d)) {
		return alSym("none")
	} else if (pairp(d) &&
		(alEq(alHead(d), alSym("raw-f64-struct")) ||
			alEq(alHead(d), alSym("raw-i64-struct")) ||
			alEq(alHead(d), alSym("struct")) ||
			alEq(alHead(d), alSym("adt")) ||
			alEq(alHead(d), alSym("pvec")) ||
			alEq(alHead(d), alSym("tup")) ||
			alEq(alHead(d), alSym("tvec")))) {
		return alCons(alSym("s"), d)
	} else {
		return alSym("none")
	}
}

// Closed-world kind of a structured guard descriptor (`struct`, `raw-*`, `adt`, `pvec`, `tup`, `tvec`, `opt`),
// else `'none`.
func xaAirLCwDescKind(d any) any {
	if (pairp(d) && alEq(alHead(d), alSym("opt"))) {
		ik := xaAirLCwDescKindNonopt(xaAirLGkOptInner(d))
		if (alEq(ik, alSym("none")) || alEqual(ik, "nil")) {
			return alSym("none")
		} else {
			return alCons(alSym("o"), ik)
		}
	} else {
		return xaAirLCwDescKindNonopt(d)
	}
}

// True when every value of struct/tuple kind `k` passes the guard of struct/tuple kind `g`: equal kinds, an ADT tag
// range inside `[base, base + nvars)`, or a plain-vec kind with exact length matching `(S tup n)`.
func xaAirLCwStSatP(k any, g any) any {
	if alEqual(k, g) {
		return true
	} else if (pairp(k) &&
		alEq(alHead(k), alSym("r")) &&
		alEq(alHead(g), alSym("s")) &&
		alEq(nth(1, g), alSym("adt"))) {
		return ((nth(1, k) >= nth(2, g)) && (nth(2, k) < (nth(2, g) + nth(3, g))))
	} else if (alEq(alHead(g), alSym("s")) && alEq(nth(1, g), alSym("tup"))) {
		kl := xaAirLCwStPlainLen(k)
		return (numberp(kl) && alEqual(kl, nth(2, g)))
	} else {
		return nil
	}
}

// Join of two struct/tuple kinds: equal kind, hull of two ADT tag ranges (preserving equal length), ADT guard covering
// a range, common exact plain-vec length `(S tup n)`, else join of their AIR kinds.
func xaAirLCwStJoin(a any, b any) any {
	if alEqual(a, b) {
		return a
	} else if (alEq(alHead(a), alSym("r")) && alEq(alHead(b), alSym("r"))) {
		la := xaAirLCwStPlainLen(a)
		lb := xaAirLCwStPlainLen(b)
		lo := func() any { if (nth(1, a) < nth(1, b)) { return nth(1, a) }; return nth(1, b) }()
		hi := func() any { if (nth(2, a) > nth(2, b)) { return nth(2, a) }; return nth(2, b) }()
		if (numberp(la) && alEqual(la, lb)) {
			return []any{alSym("r"), lo, hi, la}
		} else {
			return []any{alSym("r"), lo, hi}
		}
	} else if (alEq(alHead(a), alSym("r")) && alEq(alHead(b), alSym("s")) && alTruthy(xaAirLCwStSatP(a, b))) {
		return b
	} else if (alEq(alHead(b), alSym("r")) && alEq(alHead(a), alSym("s")) && alTruthy(xaAirLCwStSatP(b, a))) {
		return a
	} else {
		la := xaAirLCwStPlainLen(a)
		lb := xaAirLCwStPlainLen(b)
		if (numberp(la) && alEqual(la, lb)) {
			return []any{alSym("s"), alSym("tup"), la}
		} else {
			return xaAirLCwJoin(xaAirLCwStBase(a), xaAirLCwStBase(b))
		}
	}
}

// True for the members of the AIR `vec` family a `vec` guard accepts (plain vectors, raw f64/i64 structs and the
// struct kinds). A length-indexed typed vector (`(S tvec "f64-vec" N)`) is NOT one: `f64-vec` .. `u8-vec` carry
// their own header subtags and fail a plain `vec` check.
func xaAirLCwVecKP(k any) any {
	return alOr(
		alEqual(k, "vec"),
		func() any {
			return alOr(
				alEqual(k, "raw-f64-struct"),
				func() any {
					return alOr(
						alEqual(k, "raw-i64-struct"),
						func() any {
							return alAnd(
								xaAirLCwStP(k),
								func() any {
									return (!(alEq(alHead(k), alSym("s")) && alEq(nth(1, k), alSym("tvec"))))
								},
							)
						},
					)
				},
			)
		},
	)
}

// True for a multiple-value kind `(mv k0 k1 ...)`.
func xaAirLCwMvP(k any) any {
	return (pairp(k) && alEq(alHead(k), alSym("mv")))
}

// Single-value view of a kind: slot 0 of a multiple-value kind (`nil` for zero values), else the kind itself.
func xaAirLCwK1(k any) any {
	if (!alTruthy(xaAirLCwMvP(k))) {
		return k
	} else if pairp(alTail(k)) {
		return nth(1, k)
	} else {
		return "nil"
	}
}

// Non-nil projection of a single-value kind (used for short-circuiting non-final `or` operands).
func xaAirLCwNonnil(k any) any {
	k1 := xaAirLCwK1(k)
	if alEqual(k1, "nil") {
		return alSym("bot")
	} else if alTruthy(xaAirLCwOptP(k1)) {
		return alTail(k1)
	} else if alEqual(k1, "list") {
		return "pair"
	} else {
		return k1
	}
}

// Slotwise join of two multiple-value slot lists; a slot only one side has becomes `'none` (it may be padded).
func xaAirLCwJoinSlots(as any, bs any, acc any) any {
	if ((as == nil) && (bs == nil)) {
		return alCons(alSym("mv"), reverse(acc))
	} else if ((as == nil) || (bs == nil)) {
		return xaAirLCwJoinSlots(
			func() any { if pairp(as) { return alTail(as) }; return nil }(),
			func() any { if pairp(bs) { return alTail(bs) }; return nil }(),
			alCons(alSym("none"), acc),
		)
	} else {
		return xaAirLCwJoinSlots(alTail(as), alTail(bs), alCons(xaAirLCwJoin(alHead(as), alHead(bs)), acc))
	}
}

// Wrap a non-nil joined kind into `(O . j)` unless it is already unknown, multi-value, `nil`, or `list`.
func xaAirLCwWrapOpt(j any) any {
	if (alEq(j, alSym("none")) || alTruthy(xaAirLCwMvP(j))) {
		return alSym("none")
	} else if alEq(j, alSym("bot")) {
		return "nil"
	} else if (alEqual(j, "nil") || alEqual(j, "list") || alTruthy(xaAirLCwOptP(j))) {
		return j
	} else if alEqual(j, "pair") {
		return "list"
	} else {
		return alCons(alSym("o"), j)
	}
}

// Least upper bound of two non-optional, non-nil, single-value closed-world kinds.
func xaAirLCwJoinNonopt(a any, b any) any {
	if alEq(a, alSym("bot")) {
		return b
	} else if alEq(b, alSym("bot")) {
		return a
	} else if (alEq(a, alSym("none")) || alEq(b, alSym("none"))) {
		return alSym("none")
	} else if alEqual(a, b) {
		return a
	} else if (alTruthy(xaAirLCwStP(a)) && alTruthy(xaAirLCwStP(b))) {
		return xaAirLCwStJoin(a, b)
	} else if alTruthy(xaAirLCwStP(a)) {
		if stringp(b) {
			return xaAirLCwJoinNonopt(xaAirLCwStBase(a), b)
		} else {
			return alSym("none")
		}
	} else if alTruthy(xaAirLCwStP(b)) {
		if stringp(a) {
			return xaAirLCwJoinNonopt(a, xaAirLCwStBase(b))
		} else {
			return alSym("none")
		}
	} else if ((!stringp(a)) || (!stringp(b))) {
		return alSym("none")
	} else if (alTruthy(xaAirLCwListKP(a)) && alTruthy(xaAirLCwListKP(b))) {
		return "list"
	} else if (alTruthy(xaAirLCwNumKP(a)) && alTruthy(xaAirLCwNumKP(b))) {
		return "number"
	} else if (alTruthy(xaAirLCwVecKP(a)) && alTruthy(xaAirLCwVecKP(b))) {
		return "vec"
	} else {
		return alSym("none")
	}
}

// Least upper bound of two closed-world kinds: `'bot` is the identity, `'none` absorbs, multiple-value kinds join
// slotwise (a single value counting as one slot), `nil` joins with concrete kinds to `(O . k)` (or `list` for `pair`),
// and mixed list, number or vec family kinds widen to their AIR union.
func xaAirLCwJoin(a any, b any) any {
	if alEq(a, alSym("bot")) {
		return b
	} else if alEq(b, alSym("bot")) {
		return a
	} else if (alEq(a, alSym("none")) || alEq(b, alSym("none"))) {
		return alSym("none")
	} else if (alTruthy(xaAirLCwMvP(a)) || alTruthy(xaAirLCwMvP(b))) {
		return xaAirLCwJoinSlots(
			func() any { if alTruthy(xaAirLCwMvP(a)) { return alTail(a) }; return []any{a} }(),
			func() any { if alTruthy(xaAirLCwMvP(b)) { return alTail(b) }; return []any{b} }(),
			nil,
		)
	} else if alEqual(a, b) {
		return a
	} else if alEqual(a, "nil") {
		return xaAirLCwWrapOpt(b)
	} else if alEqual(b, "nil") {
		return xaAirLCwWrapOpt(a)
	} else if (alTruthy(xaAirLCwOptP(a)) && alTruthy(xaAirLCwOptP(b))) {
		return xaAirLCwWrapOpt(xaAirLCwJoinNonopt(alTail(a), alTail(b)))
	} else if alTruthy(xaAirLCwOptP(a)) {
		return xaAirLCwWrapOpt(xaAirLCwJoinNonopt(alTail(a), b))
	} else if alTruthy(xaAirLCwOptP(b)) {
		return xaAirLCwWrapOpt(xaAirLCwJoinNonopt(a, alTail(b)))
	} else {
		return xaAirLCwJoinNonopt(a, b)
	}
}

// True when every value of kind `k` passes the runtime check of guard kind `g`: an `h.check` kind, a struct/tuple
// guard kind, or an optional `(O . inner)` guard kind (`'bot` passes vacuously).
func xaAirLCwSatP(k any, g any) any {
	if alEq(k, alSym("bot")) {
		return true
	} else if alTruthy(xaAirLCwOptP(g)) {
		if alEqual(k, "nil") {
			return true
		} else if alTruthy(xaAirLCwOptP(k)) {
			return xaAirLCwSatP(alTail(k), alTail(g))
		} else {
			return xaAirLCwSatP(k, alTail(g))
		}
	} else if alTruthy(xaAirLCwOptP(k)) {
		return alAnd(alEqual(g, "list"), func() any { return xaAirLCwSatP(alTail(k), "list") })
	} else if alTruthy(xaAirLCwStP(g)) {
		return xaAirLCwStSatP(k, g)
	} else if (alTruthy(xaAirLCwStP(k)) && stringp(g)) {
		return xaAirLCwSatP(xaAirLCwStBase(k), g)
	} else if ((!stringp(k)) || (!stringp(g))) {
		return nil
	} else if alEqual(k, g) {
		return true
	} else if alEqual(g, "list") {
		return xaAirLCwListKP(k)
	} else if alEqual(g, "int") {
		return xaAirLIntKindP(k)
	} else if alEqual(g, "number") {
		return xaAirLCwNumKP(k)
	} else if alEqual(g, "vec") {
		return xaAirLCwVecKP(k)
	} else {
		return nil
	}
}

// Runtime kind of a quoted or self-evaluating datum (quoted vectors are plain subtag-104 tuples of known length).
// A quoted vector literal reaches the walk as the reader's `(__xa_vec_lit e ...)` marker list, never as a `vecp`,
// so it must be classified as a tuple before the `pairp` arm (matching `xa-air-l-emit-quoted`); misreading it as
// `"pair"` would elide a `pair` guard on a value that is really a boxed vector.
func xaAirLCwDatumKind(d any) any {
	if (d == nil) {
		return "nil"
	} else if f64p(d) {
		return "f64"
	} else if numberp(d) {
		if alTruthy(xaAirLFixnumFits(d)) {
			return "fix"
		} else {
			return "bigint"
		}
	} else if stringp(d) {
		return "string"
	} else if symbolp(d) {
		return "symbol"
	} else if (alTruthy(xaAirLVecLitHeadP(d)) && alTruthy(xaAirProperListP(d))) {
		return []any{alSym("s"), alSym("tup"), xaListLen(alTail(d))}
	} else if pairp(d) {
		return "pair"
	} else if vecp(d) {
		return []any{alSym("s"), alSym("tup"), alLen(d)}
	} else {
		return alSym("none")
	}
}

// Kind proven by an AIR result fact (`fix`, `(kind K)` or `(tag 7)`), else `'none`.
func xaAirLCwFactKind(f any) any {
	if alEqual(f, "fix") {
		return "fix"
	} else if (pairp(f) && alEqual(alHead(f), "kind") && pairp(alTail(f)) && stringp(nth(1, f))) {
		return nth(1, f)
	} else if (pairp(f) && alEqual(alHead(f), "tag") && pairp(alTail(f)) && alEqual(nth(1, f), 7)) {
		return "nil"
	} else {
		return alSym("none")
	}
}

// Result kind of builtin `bn` applied to argument kinds `kinds` (`argc` of them): the AIR-H proven result fact of the
// op or runtime routine `xa-air-l-plan-builtin-opts` lowers it to, refined for kind-preserving `put` and string `at`
// (`'bot` for `error`, `'none` when unknown).
func xaAirLCwBiKind(bn any, argc any, kinds any) any {
	hop := func() any {
		if (!(xaAirLUnaryHOp(bn) == nil)) {
			return xaAirLUnaryHOp(bn)
		} else if (!(xaAirLBinaryHOp(bn) == nil)) {
			return xaAirLBinaryHOp(bn)
		} else if (!(xaAirLTernaryHOp(bn) == nil)) {
			return xaAirLTernaryHOp(bn)
		} else {
			return nil
		}
	}()
	if (alEqual(bn, "error") || alEqual(bn, "__xa_contract_fail")) {
		return alSym("bot")
	} else if (alEqual(bn, "not") ||
		alEqual(bn, "null") ||
		(!(xaAirLPredKind(bn) == nil)) ||
		(!(xaAirLCmpOp(bn) == nil))) {
		return alSym("none")
	} else if alEqual(bn, "fx-") {
		return "fix"
	} else if alEqual(bn, "__xa_future") {
		return "future"
	} else if alEqual(bn, "vec-set") {
		k0 := func() any { if pairp(kinds) { return alHead(kinds) }; return alSym("none") }()
		pl := xaAirLCwStPlainLen(k0)
		if alEq(k0, alSym("bot")) {
			return alSym("bot")
		} else if numberp(pl) {
			return []any{alSym("s"), alSym("tup"), pl}
		} else {
			return "vec"
		}
	} else if (!(hop == nil)) {
		return xaAirLCwFactKind(xaAirOptHDefProvenFact(hop, nil))
	} else if alEqual(bn, "list") {
		if (argc == 0) {
			return "nil"
		} else {
			return "pair"
		}
	} else if alEqual(bn, "vec") {
		return []any{alSym("s"), alSym("tup"), argc}
	} else if (alEqual(bn, "cat") || alEqual(bn, "string-append")) {
		return "string"
	} else if alEqual(bn, "map") {
		return "map"
	} else if alEqual(bn, "put") {
		k0 := func() any { if pairp(kinds) { return alHead(kinds) }; return alSym("none") }()
		if alEq(k0, alSym("bot")) {
			return alSym("bot")
		} else if numberp(xaAirLCwStPlainLen(k0)) {
			return []any{alSym("s"), alSym("tup"), xaAirLCwStPlainLen(k0)}
		} else if (alTruthy(xaAirLCwStP(k0)) && alEq(alHead(k0), alSym("s")) && alEq(nth(1, k0), alSym("tvec"))) {
			return k0
		} else if alTruthy(xaAirLCwVecKP(k0)) {
			return "vec"
		} else if (alEqual(k0, "map") ||
			alEqual(k0, "i64-vec") ||
			alEqual(k0, "f64-vec") ||
			alEqual(k0, "f32-vec") ||
			alEqual(k0, "i32-vec") ||
			alEqual(k0, "u8-vec")) {
			return k0
		} else {
			return alSym("none")
		}
	} else if alEqual(bn, "at") {
		if (!pairp(kinds)) {
			return alSym("none")
		} else if alEq(alHead(kinds), alSym("bot")) {
			return alSym("bot")
		} else if alEqual(alHead(kinds), "string") {
			return "fix"
		} else {
			return alSym("none")
		}
	} else {
		bi := xaAirLRtBuiltin(bn)
		if (bi == nil) {
			return alSym("none")
		} else {
			return xaAirLCwFactKind(xaAirOptHRtProvenFact(nth(2, bi)))
		}
	}
}

// Struct kind of a raw struct constructor `(__xa_raw_{f64,i64}_struct 'tag f1 ... fn)`: its `n` fields and tag are
// exactly what the struct guard checks (the plain raw kind when the tag is not a symbol).
func xaAirLCwRawCtorKind(f64P any, args any, argc any) any {
	tg := func() any { if pairp(args) { return xaAirLUnwrapTagSym(alHead(args)) }; return nil }()
	if (symbolp(tg) && (!(tg == nil)) && (argc >= 2)) {
		return []any{
			alSym("s"),
			func() any { if alTruthy(f64P) { return alSym("raw-f64-struct") }; return alSym("raw-i64-struct") }(),
			alWrap((argc - 1)),
			symbolToString(tg),
		}
	} else if alTruthy(f64P) {
		return "raw-f64-struct"
	} else {
		return "raw-i64-struct"
	}
}

// Struct/tuple kind of a builtin `(vec x0 ...)` call: boxed struct when `x0` is a quoted non-nil symbol, ADT tag range
// with exact length when `x0` is a fixnum literal, else plain tuple `(S tup argc)`.
func xaAirLCwVecLitKind(args any, argc any) any {
	a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
	if (argc < 1) {
		return []any{alSym("s"), alSym("tup"), 0}
	} else if (pairp(a0) &&
		alTruthy(xaAirProperListP(a0)) &&
		(xaListLen(a0) == 2) &&
		alTruthy(xaAirLSymEq(alHead(a0), "quote")) &&
		symbolp(nth(1, a0)) &&
		(!(nth(1, a0) == nil))) {
		return []any{alSym("s"), alSym("struct"), alWrap((argc - 1)), symbolToString(nth(1, a0))}
	} else if (numberp(a0) && (!f64p(a0)) && alTruthy(xaAirLFixnumFits(a0))) {
		return []any{alSym("r"), a0, a0, argc}
	} else {
		return []any{alSym("s"), alSym("tup"), argc}
	}
}

// Result kind of a direct call to `nm`: the kind of a single-value scalar return guard (which the callee checks on
// every value it returns), else the kind inferred for an unguarded body (`ret-kinds`), else unknown.
func xaAirLCwRetKind(nm any, ctx any) any {
	return xaAirLCwRetKindRk(xaSbGetVal(nm, alVecRef(ctx, 1)), xaSbGetVal(nm, alVecRef(ctx, 4)))
}

// xa-air-l-cw-ret-kind for a callee whose signature `sig` and `ret-kinds` entry `rk` (nil when absent) the call site
// already read. Signatures are lists and inferred kinds are never nil, so each read decides membership too.
func xaAirLCwRetKindRk(sig any, rk any) any {
	rg := func() any {
		if (pairp(sig) &&
			pairp(alTail(sig)) &&
			pairp(alTail(alTail(sig))) &&
			pairp(alTail(alTail(alTail(sig))))) {
			return alHead(alTail(alTail(alTail(sig))))
		} else {
			return nil
		}
	}()
	if pairp(rg) {
		if (!((alTail(rg) == nil) && alEqual(nth(1, sig), 1))) {
			return alSym("none")
		} else if stringp(alHead(rg)) {
			return alHead(rg)
		} else {
			return xaAirLCwDescKind(alHead(rg))
		}
	} else if (rk == nil) {
		return alSym("none")
	} else {
		return rk
	}
}

// Replace slot `i` of the closed-world context `#(cands fn-sigs proofs escaped ret-kinds callers cur-fn log bi-kinds)`,
// where `log` is nil or, while a fixpoint walk records its escape and call events, `('log . events-newest-first)`, and
// `bi-kinds` memoizes the builtin result kinds that depend on the builtin's name alone (xa-air-l-cw-bi-memo).
func xaAirLCwCtxSet(ctx any, i any, v any) any {
	return []any{
		func() any { if (i == 0) { return v }; return alVecRef(ctx, 0) }(),
		func() any { if (i == 1) { return v }; return alVecRef(ctx, 1) }(),
		func() any { if (i == 2) { return v }; return alVecRef(ctx, 2) }(),
		func() any { if (i == 3) { return v }; return alVecRef(ctx, 3) }(),
		func() any { if (i == 4) { return v }; return alVecRef(ctx, 4) }(),
		func() any { if (i == 5) { return v }; return alVecRef(ctx, 5) }(),
		func() any { if (i == 6) { return v }; return alVecRef(ctx, 6) }(),
		func() any { if (i == 7) { return v }; return alVecRef(ctx, 7) }(),
		func() any { if (i == 8) { return v }; return alVecRef(ctx, 8) }(),
	}
}

// Replace slot `i` (2 or 3) of the closed-world context with `v`, appending event `ev` to its event log when one is
// being recorded.
func xaAirLCwCtxSetLogged(ctx any, i any, v any, ev any) any {
	lg := alVecRef(ctx, 7)
	return []any{
		alVecRef(ctx, 0),
		alVecRef(ctx, 1),
		func() any { if (i == 2) { return v }; return alVecRef(ctx, 2) }(),
		func() any { if (i == 3) { return v }; return alVecRef(ctx, 3) }(),
		alVecRef(ctx, 4),
		alVecRef(ctx, 5),
		alVecRef(ctx, 6),
		func() any { if (lg == nil) { return nil }; return alCons(alSym("log"), alCons(ev, alTail(lg))) }(),
		alVecRef(ctx, 8),
	}
}

// Mark candidate `nm` as escaped (used as a value, shadowed, or called with a mismatched arity).
func xaAirLCwEscape(nm any, ctx any) any {
	if alTruthy(xaSbHasP(nm, alVecRef(ctx, 0))) {
		return xaAirLCwCtxSetLogged(ctx, 3, xaSbPut(nm, true, alVecRef(ctx, 3)), alCons(alSym("esc"), nm))
	} else {
		return ctx
	}
}

// While inferring return kinds (`cur-fn` set), remember that the current function calls `nm` so a change of `nm`'s
// inferred kind re-queues it.
func xaAirLCwNoteCall(nm any, ctx any) any {
	return xaAirLCwNoteCallRk(nm, xaSbHasP(nm, alVecRef(ctx, 4)), ctx)
}

// xa-air-l-cw-note-call given whether `nm` has an inferred kind (`in-rk`).
func xaAirLCwNoteCallRk(nm any, inRk any, ctx any) any {
	cur := alVecRef(ctx, 6)
	if ((!stringp(cur)) || (!alTruthy(inRk))) {
		return ctx
	} else {
		cs := xaSbGetVal(nm, alVecRef(ctx, 5))
		if ((!(cs == nil)) && alTruthy(xaSbHasP(cur, cs))) {
			return ctx
		} else {
			return xaAirLCwCtxSet(
				ctx,
				5,
				xaSbPut(
					nm,
					xaSbPut(cur, true, func() any { if (cs == nil) { return map[any]any{} }; return cs }()),
					alVecRef(ctx, 5),
				),
			)
		}
	}
}

// Bind `nm` to kind `k` in a closed-world scope `(vars . setq-set)` (unknown when the scope reassigns it); binding a
// candidate's name shadows the function, so the candidate is conservatively escaped. Returns `(env . ctx)`.
func xaAirLCwBind(nm any, k any, env any, ctx any) any {
	sq := alTail(env)
	return alCons(alCons(xaSbPut(
		nm,
		func() any { if ((!(sq == nil)) && alTruthy(xaSbHasP(nm, sq))) { return alSym("none") }; return xaAirLCwK1(k) }(),
		alHead(env),
	), sq), xaAirLCwEscape(nm, ctx))
}

// Bind a name list to a kind list in order (parallel `let`), returning `(env . ctx)`.
func xaAirLCwBindAll(names any, kinds any, env any, ctx any) any {
	if (names == nil) {
		return alCons(env, ctx)
	} else {
		br := xaAirLCwBind(
			alHead(names),
			func() any { if pairp(kinds) { return alHead(kinds) }; return alSym("none") }(),
			env,
			ctx,
		)
		return xaAirLCwBindAll(
			alTail(names),
			func() any { if pairp(kinds) { return alTail(kinds) }; return nil }(),
			alHead(br),
			alTail(br),
		)
	}
}

// Bind `lambda` or `mv-let` names (bare symbols or typed `(x T)` forms) as unknown kinds, returning `(env . ctx)`.
func xaAirLCwBindUnknown(ps any, env any, ctx any) any {
	if (!pairp(ps)) {
		return alCons(env, ctx)
	} else {
		p := alHead(ps)
		nm := func() any {
			if symbolp(p) {
				return symbolToString(p)
			} else if (pairp(p) && symbolp(alHead(p))) {
				return symbolToString(alHead(p))
			} else {
				return nil
			}
		}()
		if (nm == nil) {
			return xaAirLCwBindUnknown(alTail(ps), env, ctx)
		} else {
			br := xaAirLCwBind(nm, alSym("none"), env, ctx)
			return xaAirLCwBindUnknown(alTail(ps), alHead(br), alTail(br))
		}
	}
}

// Bind `mv-let`/`bind` names to the slots of producer kind `p`: per-slot kinds of a multiple-value kind, a single
// value's kind for the first name, `'bot` for all when `p` yields nothing, and unknown otherwise. Returns `(env . ctx)`.
func xaAirLCwBindMv(vars any, p any, env any, ctx any) any {
	if (!pairp(vars)) {
		return alCons(env, ctx)
	} else {
		v := alHead(vars)
		nm := func() any { if symbolp(v) { return symbolToString(v) }; return nil }()
		k := func() any {
			if alEq(p, alSym("bot")) {
				return alSym("bot")
			} else if alTruthy(xaAirLCwMvP(p)) {
				if pairp(alTail(p)) {
					return nth(1, p)
				} else {
					return alSym("none")
				}
			} else {
				return p
			}
		}()
		np := func() any {
			if alEq(p, alSym("bot")) {
				return alSym("bot")
			} else if alTruthy(xaAirLCwMvP(p)) {
				if pairp(alTail(p)) {
					return alCons(alSym("mv"), alTail(alTail(p)))
				} else {
					return alSym("none")
				}
			} else {
				return alSym("none")
			}
		}()
		br := func() any { if (nm == nil) { return alCons(env, ctx) }; return xaAirLCwBind(nm, k, env, ctx) }()
		return xaAirLCwBindMv(alTail(vars), np, alHead(br), alTail(br))
	}
}

// Make the bound names among `names` unknown (variables a `lambda` body reassigns; captures are by value, so every
// other captured variable keeps its kind).
func xaAirLCwForget(names any, vm any) any {
	if (names == nil) {
		return vm
	} else if alTruthy(xaSbHasP(alHead(names), vm)) {
		return xaAirLCwForget(alTail(names), xaSbPut(alHead(names), alSym("none"), vm))
	} else {
		return xaAirLCwForget(alTail(names), vm)
	}
}

// Kind of a symbol reference resolved like `xa-air-l-eval`; a candidate used as a value escapes. Returns `(k . ctx)`.
// Scope kinds are never nil, so one lookup both finds a bound name and reads its kind.
func xaAirLCwSymKind(e any, env any, ctx any) any {
	nm := symbolToString(e)
	alias := xaBiAliasP(nm)
	vk := func() any { if alTruthy(alias) { return nil }; return xaSbGetVal(nm, alHead(env)) }()
	if alTruthy(alias) {
		return alCons("closure", ctx)
	} else if (!(vk == nil)) {
		return alCons(vk, ctx)
	} else if alEq(e, true) {
		return alCons("symbol", ctx)
	} else if alTruthy(xaSbHasP(nm, alVecRef(ctx, 0))) {
		return alCons("closure", xaAirLCwEscape(nm, ctx))
	} else if alTruthy(xaSbHasP(nm, alVecRef(ctx, 1))) {
		return alCons("closure", ctx)
	} else if alEqual(nm, "nil") {
		return alCons("nil", ctx)
	} else if alEqual(nm, "t") {
		return alCons("symbol", ctx)
	} else {
		return alCons(alSym("none"), ctx)
	}
}

// Prepend a lazy `(evs exprs . env)` frame evaluating `exprs` left to right (xa-air-l-cw-run evaluates the first and
// re-queues the rest), leaving one kind per expression on the kind stack.
func xaAirLCwPushArgs(exprs any, env any, ks any) any {
	if pairp(exprs) {
		return alCons(alCons(alSym("evs"), alCons(exprs, env)), ks)
	} else {
		return ks
	}
}

// Prepend frames evaluating a body sequence (each non-final value popped) so only its last kind remains; an empty
// body yields `nil`.
func xaAirLCwPushSeq(body any, env any, ks any) any {
	if (body == nil) {
		return alCons([]any{alSym("push"), "nil"}, ks)
	} else {
		return xaAirLCwPushSeqRev(reverse(body), env, ks, true)
	}
}

// Prepend the frames of a reversed body sequence; `last-p` marks the final expression, whose kind is kept.
func xaAirLCwPushSeqRev(rbody any, env any, ks any, lastP any) any {
	if (rbody == nil) {
		return ks
	} else {
		return xaAirLCwPushSeqRev(
			alTail(rbody),
			env,
			func() any { if alTruthy(lastP) { return alCons([]any{alSym("ev"), alHead(rbody), env}, ks) }; return alCons([]any{alSym("ev"), alHead(rbody), env}, alCons([]any{alSym("pop")}, ks)) }(),
			nil,
		)
	}
}

// Pop `n` kinds, returning `(kinds-in-push-order . rest)`.
func xaAirLCwTake(vs any, n any, acc any) any {
	if ((n <= 0) || (vs == nil)) {
		return alCons(acc, vs)
	} else {
		return xaAirLCwTake(alTail(vs), alWrap((n - 1)), alCons(alHead(vs), acc))
	}
}

// Drop `n` kinds from the kind stack.
func xaAirLCwDrop(vs any, n any) any {
	if ((n <= 0) || (vs == nil)) {
		return vs
	} else {
		return xaAirLCwDrop(alTail(vs), alWrap((n - 1)))
	}
}

// Pop `n` kinds and push their join.
func xaAirLCwPopJoin(vs any, n any, acc any) any {
	if ((n <= 0) || (vs == nil)) {
		return alCons(acc, vs)
	} else {
		return xaAirLCwPopJoin(alTail(vs), alWrap((n - 1)), xaAirLCwJoin(acc, alHead(vs)))
	}
}

// Builtin a call head resolves to (an `__xa_b_` alias, else a name no local or user function shadows), or nil.
func xaAirLCwBiHead(hd any, env any, ctx any) any {
	if ((hd == nil) || (!symbolp(hd))) {
		return nil
	} else {
		hn := symbolToString(hd)
		if alTruthy(xaBiAliasP(hn)) {
			return xaBiName(hn)
		} else if (alTruthy(xaSbHasP(hn, alHead(env))) || alTruthy(xaSbHasP(hn, alVecRef(ctx, 1)))) {
			return nil
		} else {
			return hn
		}
	}
}

// Narrow variable `x` to kind `k` in a branch scope, keeping an already more precise kind and leaving reassigned
// (`__xa_setq`) or unbound names alone.
func xaAirLCwNarrow(x any, k any, env any) any {
	nm := symbolToString(x)
	vm := alHead(env)
	sq := alTail(env)
	if ((!(alTruthy(xaSbHasP(nm, vm)))) ||
		((!(sq == nil)) && alTruthy(xaSbHasP(nm, sq))) ||
		alTruthy(xaAirLCwSatP(xaSbGetVal(nm, vm), k))) {
		return env
	} else {
		return alCons(xaSbPut(nm, k, vm), sq)
	}
}

// Branch scopes `(then-env . else-env)` of an atomic test: a builtin type predicate applied to a variable, or a bare
// `list`-kinded variable (non-nil means `pair`); any other test refines nothing.
func xaAirLCwRefineAtom(tst any, env any, ctx any) any {
	if (pairp(tst) &&
		symbolp(alHead(tst)) &&
		alTruthy(xaAirProperListP(tst)) &&
		(xaListLen(tst) == 4) &&
		(alEqual(alStr(alHead(tst)), "__xa_raw_f64_struct_p") ||
			alEqual(alStr(alHead(tst)), "__xa_raw_i64_struct_p")) &&
		symbolp(nth(1, tst)) &&
		(!(nth(1, tst) == nil)) &&
		(!(alEq(nth(1, tst), true))) &&
		numberp(nth(2, tst)) &&
		(!(f64p(nth(2, tst)))) &&
		alTruthy(xaAirLFixnumFits(nth(2, tst))) &&
		(nth(2, tst) >= 1) &&
		symbolp(xaAirLUnwrapTagSym(nth(3, tst))) &&
		(!(xaAirLUnwrapTagSym(nth(3, tst)) == nil))) {
		return alCons(xaAirLCwNarrow(
			nth(1, tst),
			[]any{
				alSym("s"),
				func() any { if alEqual(alStr(alHead(tst)), "__xa_raw_f64_struct_p") { return alSym("raw-f64-struct") }; return alSym("raw-i64-struct") }(),
				nth(2, tst),
				symbolToString(xaAirLUnwrapTagSym(nth(3, tst))),
			},
			env,
		), env)
	} else if (pairp(tst) &&
		symbolp(alHead(tst)) &&
		alTruthy(xaAirProperListP(tst)) &&
		(xaListLen(tst) == 2) &&
		alEqual(alStr(alHead(tst)), "__xa_plain_vec_p") &&
		symbolp(nth(1, tst)) &&
		(!(nth(1, tst) == nil)) &&
		(!(alEq(nth(1, tst), true)))) {
		return alCons(xaAirLCwNarrow(nth(1, tst), "vec", env), env)
	} else if (symbolp(tst) &&
		(!(tst == nil)) &&
		(!(alEq(tst, true))) &&
		alTruthy(func() any {
			vk := xaSbGetVal(symbolToString(tst), alHead(env))
			return alOr(alEqual(vk, "list"), func() any { return xaAirLCwOptP(vk) })
		}())) {
		vk := xaSbGetVal(symbolToString(tst), alHead(env))
		if alEqual(vk, "list") {
			return alCons(xaAirLCwNarrow(tst, "pair", env), xaAirLCwNarrow(tst, "nil", env))
		} else {
			return alCons(xaAirLCwNarrow(tst, alTail(vk), env), xaAirLCwNarrow(tst, "nil", env))
		}
	} else if (pairp(tst) &&
		pairp(alTail(tst)) &&
		(alTail(alTail(tst)) == nil) &&
		symbolp(nth(1, tst)) &&
		(!(nth(1, tst) == nil)) &&
		(!(alEq(nth(1, tst), true)))) {
		bn := xaAirLCwBiHead(alHead(tst), env, ctx)
		k := func() any { if (bn == nil) { return nil }; return xaAirLPredKind(bn) }()
		if (k == nil) {
			return alCons(env, env)
		} else {
			return alCons(xaAirLCwNarrow(nth(1, tst), k, env), env)
		}
	} else {
		return alCons(env, env)
	}
}

// Then-scope of an `and` of tests: each atomic conjunct narrows the scope seen by the rest.
func xaAirLCwRefineAnd(conj any, env any, ctx any) any {
	if (!pairp(conj)) {
		return env
	} else {
		return xaAirLCwRefineAnd(alTail(conj), alHead(xaAirLCwRefineAtom(alHead(conj), env, ctx)), ctx)
	}
}

// Branch scopes of a test: an atomic test, its builtin `null`/`not` negation (scopes swapped), or an `and` form.
func xaAirLCwRefine(tst any, env any, ctx any) any {
	bn := func() any { if (pairp(tst) && alTruthy(xaAirProperListP(tst))) { return xaAirLCwBiHead(alHead(tst), env, ctx) }; return nil }()
	if ((alEqual(bn, "null") || alEqual(bn, "not")) &&
		pairp(alTail(tst)) &&
		(alTail(alTail(tst)) == nil)) {
		r := xaAirLCwRefineAtom(nth(1, tst), env, ctx)
		return alCons(alTail(r), alHead(r))
	} else if alEqual(bn, "and") {
		return alCons(xaAirLCwRefineAnd(alTail(tst), env, ctx), env)
	} else {
		return xaAirLCwRefineAtom(tst, env, ctx)
	}
}

// Pair each `and` operand with its scope (narrowed by the atomic tests before it), in reverse order.
func xaAirLCwAndScopes(args any, env any, ctx any, acc any) any {
	if (!pairp(args)) {
		return acc
	} else {
		return xaAirLCwAndScopes(
			alTail(args),
			alHead(xaAirLCwRefineAtom(alHead(args), env, ctx)),
			ctx,
			alCons(alCons(alHead(args), env), acc),
		)
	}
}

// Prepend frames for reversed `(expr . scope)` pairs, popping every value but the last.
func xaAirLCwPushScopedRev(rpairs any, ks any, lastP any) any {
	if (rpairs == nil) {
		return ks
	} else {
		return xaAirLCwPushScopedRev(
			alTail(rpairs),
			func() any { if alTruthy(lastP) { return alCons([]any{alSym("ev"), alHead(alHead(rpairs)), alTail(alHead(rpairs))}, ks) }; return alCons([]any{alSym("ev"), alHead(alHead(rpairs)), alTail(alHead(rpairs))}, alCons([]any{alSym("pop")}, ks)) }(),
			nil,
		)
	}
}

// Prepend frames for reversed `or` operands, projecting each non-final result to its non-nil slot-0 kind.
func xaAirLCwPushOrRev(rargs any, env any, ks any, lastP any) any {
	if (rargs == nil) {
		return ks
	} else {
		return xaAirLCwPushOrRev(
			alTail(rargs),
			env,
			alCons([]any{alSym("ev"), alHead(rargs), env}, func() any { if alTruthy(lastP) { return ks }; return alCons([]any{alSym("one-nonnil")}, ks) }()),
			nil,
		)
	}
}

// True when some `cond` clause always matches (an unshadowed `t`/`else`/`otherwise` test, or a literal test with a body).
func xaAirLCwCondHasDef(cls any, env any, fnSigs any) any {
	if (cls == nil) {
		return nil
	} else if (pairp(alHead(cls)) &&
		alTruthy(func() any {
			tst := alHead(alHead(cls))
			return alOr(
				xaAirLIsCondDefaultP(tst, alHead(env), fnSigs),
				func() any {
					return (pairp(alTail(alHead(cls))) && (numberp(tst) || stringp(tst)))
				},
			)
		}())) {
		return true
	} else {
		return xaAirLCwCondHasDef(alTail(cls), env, fnSigs)
	}
}

// Prepend the frames of reversed `cond` clauses: a default yields its body (or `t`), a 1-element clause its test value,
// any other clause its body (in the test's then-scope) after the popped test. Malformed clauses yield `'none`.
func xaAirLCwPushCondRev(rcls any, env any, ctx any, ks any) any {
	if (rcls == nil) {
		return ks
	} else {
		cl := alHead(rcls)
		fnSigs := alVecRef(ctx, 1)
		return xaAirLCwPushCondRev(
			alTail(rcls),
			env,
			ctx,
			func() any {
				if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
					return alCons([]any{alSym("push"), alSym("none")}, ks)
				} else {
					tst := alHead(cl)
					body := alTail(cl)
					dflt := alOr(
						xaAirLIsCondDefaultP(tst, alHead(env), fnSigs),
						func() any {
							return ((!(body == nil)) && (numberp(tst) || stringp(tst)))
						},
					)
					if (alTruthy(dflt) && (body == nil)) {
						return alCons([]any{alSym("push"), "symbol"}, ks)
					} else if alTruthy(dflt) {
						return xaAirLCwPushSeq(body, env, ks)
					} else if (body == nil) {
						return alCons([]any{alSym("ev"), tst, env}, alCons([]any{alSym("one")}, ks))
					} else {
						return alCons([]any{alSym("ev"), tst, env}, alCons([]any{alSym("pop")}, xaAirLCwPushSeq(body, alHead(xaAirLCwRefine(tst, env, ctx)), ks)))
					}
				}
			}(),
		)
	}
}

// Prepend the frames of reversed `case` clauses (keys are literal data; empty bodies yield `nil`).
func xaAirLCwPushCaseRev(rcls any, env any, ks any) any {
	if (rcls == nil) {
		return ks
	} else {
		cl := alHead(rcls)
		return xaAirLCwPushCaseRev(
			alTail(rcls),
			env,
			func() any { if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) { return alCons([]any{alSym("push"), alSym("none")}, ks) }; return xaAirLCwPushSeq(alTail(cl), env, ks) }(),
		)
	}
}

// True when some `case` clause is a `t`/`else` default.
func xaAirLCwCaseHasDef(cls any) any {
	if (cls == nil) {
		return nil
	} else if (pairp(alHead(cls)) && alTruthy(xaAirLIsCaseDefaultP(alHead(alHead(cls))))) {
		return true
	} else {
		return xaAirLCwCaseHasDef(alTail(cls))
	}
}

// Collect `(name rhs)` pairs of a `let` binding list via `xa-air-l-let-bind-name`, or `'bad` for a malformed binding.
func xaAirLCwLetPairs(bs any, acc any) any {
	if (bs == nil) {
		return reverse(acc)
	} else if (!pairp(bs)) {
		return alSym("bad")
	} else {
		b0 := xaAirLLetBindName(alHead(bs))
		if (b0 == nil) {
			return alSym("bad")
		} else {
			return xaAirLCwLetPairs(alTail(bs), alCons(b0, acc))
		}
	}
}

// Project the names (`which` = 0) or right-hand sides (`which` = 1) of `(name rhs)` binding pairs.
func xaAirLCwPairCol(ps any, which any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaAirLCwPairCol(alTail(ps), which, alCons(nth(which, alHead(ps)), acc))
	}
}

// Evaluate the next `let*` binding's right-hand side (bound by a `lets` frame), or queue the body once all are bound.
func xaAirLCwLetsStep(bs any, body any, env any, ks any, vs any, ctx any) any {
	if (bs == nil) {
		return xaAirLCwRun(xaAirLCwPushSeq(body, env, ks), vs, ctx)
	} else {
		b0 := func() any { if pairp(bs) { return xaAirLLetBindName(alHead(bs)) }; return nil }()
		if (b0 == nil) {
			return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
		} else {
			return xaAirLCwEv(
				nth(1, b0),
				env,
				alCons([]any{alSym("lets"), alHead(b0), alTail(bs), body, env}, ks),
				vs,
				ctx,
			)
		}
	}
}

// Queue the next `->>` step as a call whose last argument is the threaded value already on the kind stack, resolving
// the step head like `xa-air-l-eval-thread-step`.
func xaAirLCwThread(steps any, env any, ks any, vs any, ctx any) any {
	if (steps == nil) {
		return xaAirLCwRun(ks, vs, ctx)
	} else {
		step := alHead(steps)
		if (pairp(step) && (!alTruthy(xaAirProperListP(step)))) {
			return xaAirLCwRun(ks, alCons(alSym("none"), xaAirLCwDrop(vs, 1)), ctx)
		} else {
			hd := func() any { if pairp(step) { return alHead(step) }; return step }()
			eargs := func() any { if pairp(step) { return alTail(step) }; return nil }()
			argc := alWrap((xaListLen(eargs) + 1))
			k1 := alCons([]any{alSym("thread"), alTail(steps), env}, ks)
			if ((hd == nil) || (!symbolp(hd))) {
				return xaAirLCwRun(
					xaAirLCwPushArgs(
						alCons(hd, eargs),
						env,
						alCons([]any{alSym("popn"), alWrap((argc + 1)), alSym("none")}, k1),
					),
					vs,
					ctx,
				)
			} else {
				hn := symbolToString(hd)
				if alTruthy(xaBiAliasP(hn)) {
					return xaAirLCwRun(
						xaAirLCwPushArgs(eargs, env, alCons([]any{alSym("bit"), xaBiName(hn), argc}, k1)),
						vs,
						ctx,
					)
				} else if alTruthy(xaSbHasP(hn, alHead(env))) {
					return xaAirLCwRun(
						xaAirLCwPushArgs(eargs, env, alCons([]any{alSym("popn"), argc, alSym("none")}, k1)),
						vs,
						ctx,
					)
				} else if alTruthy(xaSbHasP(hn, alVecRef(ctx, 1))) {
					if (argc == nth(0, xaSbGetVal(hn, alVecRef(ctx, 1)))) {
						return xaAirLCwRun(xaAirLCwPushArgs(eargs, env, alCons([]any{alSym("callt"), hn, argc}, k1)), vs, ctx)
					} else {
						return xaAirLCwRun(
							xaAirLCwPushArgs(eargs, env, alCons([]any{alSym("popn"), argc, alSym("none")}, k1)),
							vs,
							xaAirLCwEscape(hn, ctx),
						)
					}
				} else {
					return xaAirLCwRun(xaAirLCwPushArgs(eargs, env, alCons([]any{alSym("bit"), hn, argc}, k1)), vs, ctx)
				}
			}
		}
	}
}

// Queue a call whose head symbol resolves like `xa-air-l-plan-call-opts`: `__xa_b_` alias, lexical closure, user
// function (a direct call site, or an escape on an arity mismatch), then builtin.
func xaAirLCwEvCall(hn any, args any, argc any, env any, ks any, vs any, ctx any) any {
	if ((alEqual(hn, "vec") || alEqual(hn, "__xa_b_vec")) &&
		(!(alTruthy(xaSbHasP(hn, alHead(env))))) &&
		(alTruthy(xaBiAliasP(hn)) || (!(alTruthy(xaSbHasP(hn, alVecRef(ctx, 1)))))) &&
		(!(xaAirLCwVecLitKind(args, argc) == nil))) {
		return xaAirLCwRun(
			xaAirLCwPushArgs(
				args,
				env,
				alCons([]any{alSym("popn"), argc, xaAirLCwVecLitKind(args, argc)}, ks),
			),
			vs,
			ctx,
		)
	} else if alTruthy(xaBiAliasP(hn)) {
		return xaAirLCwRun(
			xaAirLCwPushArgs(args, env, alCons([]any{alSym("bi"), xaBiName(hn), argc}, ks)),
			vs,
			ctx,
		)
	} else if alTruthy(xaSbHasP(hn, alHead(env))) {
		return xaAirLCwRun(
			xaAirLCwPushArgs(args, env, alCons([]any{alSym("popn"), argc, alSym("none")}, ks)),
			vs,
			ctx,
		)
	} else {
		sig := xaSbGetVal(hn, alVecRef(ctx, 1))
		if (sig == nil) {
			return xaAirLCwRun(xaAirLCwPushArgs(args, env, alCons([]any{alSym("bi"), hn, argc}, ks)), vs, ctx)
		} else if (argc == nth(0, sig)) {
			return xaAirLCwRun(
				xaAirLCwPushArgs(args, env, alCons([]any{alSym("call"), hn, argc, sig}, ks)),
				vs,
				ctx,
			)
		} else {
			return xaAirLCwRun(
				xaAirLCwPushArgs(args, env, alCons([]any{alSym("popn"), argc, alSym("none")}, ks)),
				vs,
				xaAirLCwEscape(hn, ctx),
			)
		}
	}
}

// True when leading byte `c0` can begin a special form dispatched by `xa-air-l-cw-ev-list`.
func xaAirLCwSpecialC0P(c0 any) any {
	return ((c0 == 45) || ((c0 >= 95) && (c0 <= 119) && ((alShr(26174589, alWrap((c0 - 95))) & 1) == 1)))
}

// Element count of a proper list, or -1 for an improper one (xa-air-proper-list-p and xa-list-len in one pass).
func xaAirLCwPlen(xs any, n int64) int64 {
	if (xs == nil) {
		return n
	} else if pairp(xs) {
		return xaAirLCwPlen(alTail(xs), alWrap((n + 1)))
	} else {
		return -1
	}
}

// Dispatch a list form, mirroring the special forms of `xa-air-l-eval-call` (anything malformed yields `'none`, since
// lowering rejects it anyway). `e` is a pair, so it is a proper list exactly when its argument list is.
func xaAirLCwEvList(e any, env any, ks any, vs any, ctx any) any {
	return xaAirLCwEvForm(e, xaAirLCwPlen(alTail(e), 0), env, ks, vs, ctx)
}

// xa-air-l-cw-ev-list for a form with argument count `argc` (-1 for an improper list).
func xaAirLCwEvForm(e any, argc any, env any, ks any, vs any, ctx any) any {
	if (argc < 0) {
		return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
	} else {
		hd := alHead(e)
		args := alTail(e)
		hn := func() any { if symbolp(hd) { return symbolToString(hd) }; return "" }()
		c0 := func() any { if (alLen(hn) > 0) { return alAt(hn, 0) }; return 0 }()
		if (!symbolp(hd)) {
			return xaAirLCwRun(
				xaAirLCwPushArgs(e, env, alCons([]any{alSym("popn"), alWrap((argc + 1)), alSym("none")}, ks)),
				vs,
				ctx,
			)
		} else if (!alTruthy(xaAirLCwSpecialC0P(c0))) {
			return xaAirLCwEvCall(hn, args, argc, env, ks, vs, ctx)
		} else if alEqual(hn, "quote") {
			return xaAirLCwRun(
				ks,
				alCons(func() any { if (argc == 1) { return xaAirLCwDatumKind(alHead(args)) }; return alSym("none") }(), vs),
				ctx,
			)
		} else if ((c0 == 95) && alEqual(hn, "__xa_vec_lit")) {
			k := func() any {
				if ((argc >= 1) &&
					numberp(alHead(args)) &&
					(!f64p(alHead(args))) &&
					alTruthy(xaAirLFixnumFits(alHead(args)))) {
					return []any{alSym("r"), alHead(args), alHead(args), argc}
				} else {
					return []any{alSym("s"), alSym("tup"), argc}
				}
			}()
			return xaAirLCwRun(ks, alCons(k, vs), ctx)
		} else if ((c0 == 95) && alEqual(hn, "__xa_uniq")) {
			if (argc >= 2) {
				return xaAirLCwEv(nth(1, args), env, ks, vs, ctx)
			} else {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			}
		} else if alEqual(hn, "lambda") {
			if ((argc < 2) || (!alTruthy(xaAirProperListP(alHead(args))))) {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			} else {
				lsq := xaAirLScanSetqNames(alTail(args))
				lvm := func() any { if (lsq == nil) { return alHead(env) }; return xaAirLCwForget(mapKeys(lsq), alHead(env)) }()
				br := xaAirLCwBindUnknown(alHead(args), alCons(lvm, lsq), ctx)
				return xaAirLCwRun(
					xaAirLCwPushSeq(alTail(args), alHead(br), alCons([]any{alSym("popn"), 1, "closure"}, ks)),
					vs,
					alTail(br),
				)
			}
		} else if ((c0 == 95) && alEqual(hn, "__xa_while")) {
			return xaAirLCwRun(
				xaAirLCwPushArgs(args, env, alCons([]any{alSym("popn"), argc, alSym("none")}, ks)),
				vs,
				ctx,
			)
		} else if alEqual(hn, "values") {
			return xaAirLCwRun(xaAirLCwPushArgs(args, env, alCons([]any{alSym("values"), argc}, ks)), vs, ctx)
		} else if ((c0 == 95) && alEqual(hn, "__xa_setq")) {
			if (argc == 2) {
				return xaAirLCwEv(nth(1, args), env, alCons([]any{alSym("popn"), 1, alSym("none")}, ks), vs, ctx)
			} else {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			}
		} else if ((c0 == 95) && (alEqual(hn, "__xa_raw_f64_struct") || alEqual(hn, "__xa_raw_i64_struct"))) {
			if (argc < 1) {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			} else {
				return xaAirLCwRun(
					xaAirLCwPushArgs(
						alTail(args),
						env,
						alCons([]any{
							alSym("popn"),
							alWrap((argc - 1)),
							xaAirLCwRawCtorKind(alEqual(hn, "__xa_raw_f64_struct"), args, argc),
						}, ks),
					),
					vs,
					ctx,
				)
			}
		} else if ((c0 == 95) && alEqual(hn, "__xa_raw_f64_ref")) {
			if (argc == 2) {
				return xaAirLCwRun(
					xaAirLCwPushArgs(args, env, alCons([]any{alSym("rawref"), nth(1, args)}, ks)),
					vs,
					ctx,
				)
			} else {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			}
		} else if ((c0 == 95) &&
			(alEqual(hn, "__xa_raw_i64_ref") ||
				alEqual(hn, "__xa_plain_vec_p") ||
				alEqual(hn, "__xa_raw_f64_struct_p") ||
				alEqual(hn, "__xa_raw_i64_struct_p") ||
				alEqual(hn, "__xa_lam_ret"))) {
			return xaAirLCwRun(
				xaAirLCwPushArgs(args, env, alCons([]any{alSym("popn"), argc, alSym("none")}, ks)),
				vs,
				ctx,
			)
		} else if alEqual(hn, "->>") {
			if (argc < 1) {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			} else {
				return xaAirLCwEv(alHead(args), env, alCons([]any{alSym("thread"), alTail(args), env}, ks), vs, ctx)
			}
		} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena")) {
			return xaAirLCwRun(xaAirLCwPushSeq(args, env, ks), vs, ctx)
		} else if alEqual(hn, "let") {
			ps := func() any { if (pairp(args) && alTruthy(xaAirProperListP(alHead(args)))) { return xaAirLCwLetPairs(alHead(args), nil) }; return alSym("bad") }()
			if alEq(ps, alSym("bad")) {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			} else {
				return xaAirLCwRun(
					xaAirLCwPushArgs(
						xaAirLCwPairCol(ps, 1, nil),
						env,
						alCons([]any{alSym("letb"), xaAirLCwPairCol(ps, 0, nil), alTail(args), env}, ks),
					),
					vs,
					ctx,
				)
			}
		} else if alEqual(hn, "let*") {
			if (pairp(args) && alTruthy(xaAirProperListP(alHead(args)))) {
				return xaAirLCwLetsStep(alHead(args), alTail(args), env, ks, vs, ctx)
			} else {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			}
		} else if alEqual(hn, "if") {
			if ((argc < 2) || (argc > 3)) {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			} else {
				rf := xaAirLCwRefine(nth(0, args), env, ctx)
				return xaAirLCwEv(
					nth(0, args),
					env,
					alCons([]any{alSym("pop")}, alCons([]any{alSym("ev"), nth(1, args), alHead(rf)}, alCons(func() any { if (argc == 3) { return []any{alSym("ev"), nth(2, args), alTail(rf)} }; return []any{alSym("push"), "nil"} }(), alCons([]any{alSym("join"), 2}, ks)))),
					vs,
					ctx,
				)
			}
		} else if alEqual(hn, "cond") {
			hasdef := xaAirLCwCondHasDef(args, env, alVecRef(ctx, 1))
			tail := func() any { if alTruthy(hasdef) { return alCons([]any{alSym("join"), argc}, ks) }; return alCons([]any{alSym("push"), "nil"}, alCons([]any{alSym("join"), alWrap((argc + 1))}, ks)) }()
			return xaAirLCwRun(xaAirLCwPushCondRev(reverse(args), env, ctx, tail), vs, ctx)
		} else if alEqual(hn, "case") {
			if (argc < 1) {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			} else {
				cls := alTail(args)
				ncl := xaListLen(cls)
				tail := func() any { if alTruthy(xaAirLCwCaseHasDef(cls)) { return alCons([]any{alSym("join"), ncl}, ks) }; return alCons([]any{alSym("push"), "nil"}, alCons([]any{alSym("join"), alWrap((ncl + 1))}, ks)) }()
				return xaAirLCwEv(
					alHead(args),
					env,
					alCons([]any{alSym("pop")}, xaAirLCwPushCaseRev(reverse(cls), env, tail)),
					vs,
					ctx,
				)
			}
		} else if alEqual(hn, "and") {
			if (args == nil) {
				return xaAirLCwRun(ks, alCons("symbol", vs), ctx)
			} else if (alTail(args) == nil) {
				return xaAirLCwEv(alHead(args), env, ks, vs, ctx)
			} else {
				return xaAirLCwRun(
					xaAirLCwPushScopedRev(
						xaAirLCwAndScopes(args, env, ctx, nil),
						alCons([]any{alSym("push"), "nil"}, alCons([]any{alSym("join"), 2}, ks)),
						true,
					),
					vs,
					ctx,
				)
			}
		} else if alEqual(hn, "or") {
			if (args == nil) {
				return xaAirLCwRun(ks, alCons("nil", vs), ctx)
			} else {
				return xaAirLCwRun(
					xaAirLCwPushOrRev(reverse(args), env, alCons([]any{alSym("join"), argc}, ks), true),
					vs,
					ctx,
				)
			}
		} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
			if ((argc < 2) || (!alTruthy(xaAirProperListP(alHead(args))))) {
				return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
			} else {
				return xaAirLCwEv(
					nth(1, args),
					env,
					alCons([]any{alSym("mvbind"), alHead(args), alTail(alTail(args)), env}, ks),
					vs,
					ctx,
				)
			}
		} else if alEqual(hn, "catch-return") {
			return xaAirLCwRun(
				xaAirLCwPushSeq(args, env, alCons([]any{alSym("popn"), 1, alSym("none")}, ks)),
				vs,
				ctx,
			)
		} else if alEqual(hn, "return-val") {
			return xaAirLCwRun(
				xaAirLCwPushArgs(args, env, alCons([]any{alSym("popn"), argc, alSym("bot")}, ks)),
				vs,
				ctx,
			)
		} else if (alEqual(hn, "def") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun") ||
			alEqual(hn, "defun-local") ||
			alEqual(hn, "export")) {
			return xaAirLCwRun(ks, alCons(alSym("none"), vs), ctx)
		} else {
			return xaAirLCwEvCall(hn, args, argc, env, ks, vs, ctx)
		}
	}
}

// Evaluate one AST expression of the closed-world walk: push its kind, or the frames computing it, and resume.
func xaAirLCwEv(e any, env any, ks any, vs any, ctx any) any {
	if (e == nil) {
		return xaAirLCwRun(ks, alCons("nil", vs), ctx)
	} else if symbolp(e) {
		nm := symbolToString(e)
		vk := func() any { if alTruthy(xaBiAliasP(nm)) { return nil }; return xaSbGetVal(nm, alHead(env)) }()
		if (!(vk == nil)) {
			return xaAirLCwRun(ks, alCons(vk, vs), ctx)
		} else {
			r := xaAirLCwSymKind(e, env, ctx)
			return xaAirLCwRun(ks, alCons(alHead(r), vs), alTail(r))
		}
	} else if pairp(e) {
		return xaAirLCwEvList(e, env, ks, vs, ctx)
	} else {
		return xaAirLCwRun(ks, alCons(xaAirLCwDatumKind(e), vs), ctx)
	}
}

// Elementwise AND of a candidate's guard proofs with whether each argument kind satisfies its parameter's guard.
func xaAirLCwAndProofs(pg any, kinds any, old any, acc any) any {
	if (pg == nil) {
		return reverse(acc)
	} else {
		ok := alAnd(
			pairp(old),
			func() any {
				return alAnd(
					alHead(old),
					func() any {
						return alOr(
							(alHead(pg) == nil),
							func() any {
								return xaAirLCwSatP(
									func() any { if pairp(kinds) { return xaAirLCwK1(alHead(kinds)) }; return alSym("none") }(),
									alHead(pg),
								)
							},
						)
					},
				)
			},
		)
		return xaAirLCwAndProofs(
			alTail(pg),
			func() any { if pairp(kinds) { return alTail(kinds) }; return nil }(),
			func() any { if pairp(old) { return alTail(old) }; return nil }(),
			alCons(func() any { if alTruthy(ok) { return true }; return nil }(), acc),
		)
	}
}

// Record one direct call of `nm` with argument kinds `kinds` (in order) against its guard proofs.
func xaAirLCwRecord(nm any, kinds any, ctx any) any {
	pg := xaSbGetVal(nm, alVecRef(ctx, 0))
	if (pg == nil) {
		return ctx
	} else if alTruthy(xaSbHasP(nm, alVecRef(ctx, 3))) {
		if (alVecRef(ctx, 7) == nil) {
			return ctx
		} else {
			return xaAirLCwCtxSetLogged(ctx, 2, alVecRef(ctx, 2), alCons(alSym("rec"), alCons(nm, kinds)))
		}
	} else {
		return xaAirLCwCtxSetLogged(
			ctx,
			2,
			xaSbPut(
				nm,
				xaAirLCwAndProofs(pg, kinds, xaSbGetVal(nm, alVecRef(ctx, 2)), nil),
				alVecRef(ctx, 2),
			),
			alCons(alSym("rec"), alCons(nm, kinds)),
		)
	}
}

// Single-value views of a kind list (builtin arguments).
func xaAirLCwK1All(ks any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		return xaAirLCwK1All(alTail(ks), alCons(xaAirLCwK1(alHead(ks)), acc))
	}
}

// True for the builtins whose xa-air-l-cw-bi-kind result reads their argument kinds (`vec-set`, `put`, `at`) or count
// (`list`, `vec`); every other builtin's result kind depends on its name alone.
func xaAirLCwBiDepP(bn any) any {
	return (alEqual(bn, "put") ||
		alEqual(bn, "at") ||
		alEqual(bn, "list") ||
		alEqual(bn, "vec") ||
		alEqual(bn, "vec-set"))
}

// Result kind of a builtin outside xa-air-l-cw-bi-dep-p through the context's per-module memo (result kinds are never
// nil, so a nil read is a miss). Returns `(kind . ctx)`.
func xaAirLCwBiMemo(bn any, ctx any) any {
	hit := xaSbGetVal(bn, alVecRef(ctx, 8))
	if (!(hit == nil)) {
		return alCons(hit, ctx)
	} else {
		k := xaAirLCwBiKind(bn, 0, nil)
		return alCons(k, xaAirLCwCtxSet(ctx, 8, xaSbPut(bn, k, alVecRef(ctx, 8))))
	}
}

// Frame interpreter of the closed-world walk over the continuation stack `ks` and kind stack `vs`, returning the final
// `(vs . ctx)`; `ctx` is the closed-world context of xa-air-l-cw-ctx-set.
func xaAirLCwRun(ks any, vs any, ctx any) any {
	if (ks == nil) {
		return alCons(vs, ctx)
	} else {
		fr := alHead(ks)
		rem := alTail(ks)
		tag := alHead(fr)
		if alEq(tag, alSym("ev")) {
			d := alTail(fr)
			return xaAirLCwEv(alHead(d), alHead(alTail(d)), rem, vs, ctx)
		} else if alEq(tag, alSym("evs")) {
			d := alTail(fr)
			xs := alHead(d)
			env := alTail(d)
			return xaAirLCwEv(
				alHead(xs),
				env,
				func() any { if pairp(alTail(xs)) { return alCons(alCons(alSym("evs"), alCons(alTail(xs), env)), rem) }; return rem }(),
				vs,
				ctx,
			)
		} else if alEq(tag, alSym("pop")) {
			return xaAirLCwRun(rem, alTail(vs), ctx)
		} else if alEq(tag, alSym("push")) {
			return xaAirLCwRun(rem, alCons(alHead(alTail(fr)), vs), ctx)
		} else if alEq(tag, alSym("one")) {
			return xaAirLCwRun(rem, alCons(xaAirLCwK1(alHead(vs)), alTail(vs)), ctx)
		} else if alEq(tag, alSym("one-nonnil")) {
			return xaAirLCwRun(rem, alCons(xaAirLCwNonnil(alHead(vs)), alTail(vs)), ctx)
		} else if alEq(tag, alSym("popn")) {
			d := alTail(fr)
			return xaAirLCwRun(rem, alCons(alHead(alTail(d)), xaAirLCwDrop(vs, alHead(d))), ctx)
		} else if alEq(tag, alSym("join")) {
			pr := xaAirLCwPopJoin(vs, alHead(alTail(fr)), alSym("bot"))
			return xaAirLCwRun(rem, alCons(alHead(pr), alTail(pr)), ctx)
		} else if alEq(tag, alSym("bi")) {
			d := alTail(fr)
			bn := alHead(d)
			n := alHead(alTail(d))
			if alTruthy(xaAirLCwBiDepP(bn)) {
				pr := xaAirLCwTake(vs, n, nil)
				return xaAirLCwRun(rem, alCons(xaAirLCwBiKind(bn, n, xaAirLCwK1All(alHead(pr), nil)), alTail(pr)), ctx)
			} else {
				mk := xaAirLCwBiMemo(bn, ctx)
				return xaAirLCwRun(rem, alCons(alHead(mk), xaAirLCwDrop(vs, n)), alTail(mk))
			}
		} else if alEq(tag, alSym("bit")) {
			if alTruthy(xaAirLCwBiDepP(nth(1, fr))) {
				pr := xaAirLCwTake(vs, alWrap((nth(2, fr) - 1)), nil)
				prev := func() any { if pairp(alTail(pr)) { return alHead(alTail(pr)) }; return alSym("none") }()
				return xaAirLCwRun(
					rem,
					alCons(xaAirLCwBiKind(
						nth(1, fr),
						nth(2, fr),
						xaAirLCwK1All(xaAppendFast(alHead(pr), []any{prev}), nil),
					), xaAirLCwDrop(alTail(pr), 1)),
					ctx,
				)
			} else {
				mk := xaAirLCwBiMemo(nth(1, fr), ctx)
				return xaAirLCwRun(rem, alCons(alHead(mk), xaAirLCwDrop(vs, nth(2, fr))), alTail(mk))
			}
		} else if alEq(tag, alSym("call")) {
			d := alTail(fr)
			nm := alHead(d)
			pr := xaAirLCwTake(vs, alHead(alTail(d)), nil)
			rk := xaSbGetVal(nm, alVecRef(ctx, 4))
			return xaAirLCwRun(
				rem,
				alCons(xaAirLCwRetKindRk(alHead(alTail(alTail(d))), rk), alTail(pr)),
				xaAirLCwNoteCallRk(nm, (!(rk == nil)), xaAirLCwRecord(nm, alHead(pr), ctx)),
			)
		} else if alEq(tag, alSym("callt")) {
			pr := xaAirLCwTake(vs, alWrap((nth(2, fr) - 1)), nil)
			prev := func() any { if pairp(alTail(pr)) { return alHead(alTail(pr)) }; return alSym("none") }()
			return xaAirLCwRun(
				rem,
				alCons(xaAirLCwRetKind(nth(1, fr), ctx), xaAirLCwDrop(alTail(pr), 1)),
				xaAirLCwNoteCall(
					nth(1, fr),
					xaAirLCwRecord(nth(1, fr), xaAppendFast(alHead(pr), []any{prev}), ctx),
				),
			)
		} else if alEq(tag, alSym("values")) {
			pr := xaAirLCwTake(vs, nth(1, fr), nil)
			return xaAirLCwRun(rem, alCons(alCons(alSym("mv"), xaAirLCwK1All(alHead(pr), nil)), alTail(pr)), ctx)
		} else if alEq(tag, alSym("rawref")) {
			obj := xaAirLCwK1(nth(1, vs))
			idx := nth(1, fr)
			return xaAirLCwRun(
				rem,
				alCons(func() any {
					if alEq(obj, alSym("bot")) {
						return alSym("bot")
					} else if (!(numberp(idx) && (!f64p(idx)) && alTruthy(xaAirLFixnumFits(idx)) && (idx >= 1))) {
						return alSym("none")
					} else if (alEqual(obj, "raw-f64-struct") ||
						(alTruthy(xaAirLCwStP(obj)) && alEqual(xaAirLCwStBase(obj), "raw-f64-struct"))) {
						return "f64"
					} else {
						return alSym("none")
					}
				}(), xaAirLCwDrop(vs, 2)),
				ctx,
			)
		} else if alEq(tag, alSym("letb")) {
			names := nth(1, fr)
			pr := xaAirLCwTake(vs, xaListLen(names), nil)
			br := xaAirLCwBindAll(names, alHead(pr), nth(3, fr), ctx)
			return xaAirLCwRun(xaAirLCwPushSeq(nth(2, fr), alHead(br), rem), alTail(pr), alTail(br))
		} else if alEq(tag, alSym("lets")) {
			br := xaAirLCwBind(nth(1, fr), alHead(vs), nth(4, fr), ctx)
			return xaAirLCwLetsStep(nth(2, fr), nth(3, fr), alHead(br), rem, alTail(vs), alTail(br))
		} else if alEq(tag, alSym("mvbind")) {
			br := xaAirLCwBindMv(nth(1, fr), alHead(vs), nth(3, fr), ctx)
			return xaAirLCwRun(xaAirLCwPushSeq(nth(2, fr), alHead(br), rem), alTail(vs), alTail(br))
		} else if alEq(tag, alSym("thread")) {
			return xaAirLCwThread(nth(1, fr), nth(2, fr), rem, vs, ctx)
		} else {
			return xaAirLCwRun(rem, vs, ctx)
		}
	}
}

// Map each parameter's source name to its runtime guard kind (unknown when unguarded or reassigned by `__xa_setq`).
func xaAirLCwParamEnv(rnames any, pguards any, sq any, vm any) any {
	if (!pairp(rnames)) {
		return vm
	} else {
		nm := alHead(rnames)
		g := func() any { if pairp(pguards) { return alHead(pguards) }; return nil }()
		k := func() any { if ((g == nil) || ((!(sq == nil)) && alTruthy(xaSbHasP(nm, sq)))) { return alSym("none") }; return g }()
		return xaAirLCwParamEnv(
			alTail(rnames),
			func() any { if pairp(pguards) { return alTail(pguards) }; return nil }(),
			sq,
			xaSbPut(nm, k, vm),
		)
	}
}

// Mark candidates shadowed by a definition's parameter names as escaped.
func xaAirLCwMarkNames(rnames any, ctx any) any {
	if (!pairp(rnames)) {
		return ctx
	} else {
		return xaAirLCwMarkNames(
			alTail(rnames),
			func() any { if stringp(alHead(rnames)) { return xaAirLCwEscape(alHead(rnames), ctx) }; return ctx }(),
		)
	}
}

// Walk one definition body with its parameters' guard kinds in scope, returning `(body-kind . ctx)`. `sq` is the
// body's `__xa_setq` name set (xa-air-l-scan-setq-names), computed once so repeated fixpoint walks reuse it.
func xaAirLCwWalkDefSq(d any, sq any, ctx any) any {
	body := nth(4, d)
	rnames := nth(9, d)
	env := alCons(xaAirLCwParamEnv(rnames, xaAirLCwGuards(d), sq, map[any]any{}), sq)
	r := xaAirLCwRun(xaAirLCwPushSeq(body, env, nil), nil, xaAirLCwMarkNames(rnames, ctx))
	return alCons(func() any { if pairp(alHead(r)) { return alHead(alHead(r)) }; return alSym("none") }(), alTail(r))
}

// Record every definition's direct calls and escapes (the final pass, with converged return kinds); returns
// `(ctx . body-kinds)` (a name defined twice gets the unknown kind). `sqs` lists each definition's setq name set.
func xaAirLCwScanDefs(defs any, sqs any, ctx any, bks any) any {
	if (defs == nil) {
		return alCons(ctx, bks)
	} else {
		r := xaAirLCwWalkDefSq(alHead(defs), alHead(sqs), ctx)
		nm := nth(0, alHead(defs))
		return xaAirLCwScanDefs(
			alTail(defs),
			alTail(sqs),
			alTail(r),
			func() any {
				if (!stringp(nm)) {
					return bks
				} else if alTruthy(xaSbHasP(nm, bks)) {
					return xaSbPut(nm, alSym("none"), bks)
				} else {
					return xaSbPut(nm, alHead(r), bks)
				}
			}(),
		)
	}
}

// The setq name set (xa-air-l-scan-setq-names) of every definition body, in definition order.
func xaAirLCwSetqSets(defs any, acc any) any {
	if (defs == nil) {
		return reverse(acc)
	} else {
		return xaAirLCwSetqSets(alTail(defs), alCons(xaAirLScanSetqNames(nth(4, alHead(defs))), acc))
	}
}

// Def records with optional field 12 (struct guard info, used only by this analysis) dropped.
func xaAirLCwStripDefs(defs any, acc any) any {
	if (defs == nil) {
		return reverse(acc)
	} else {
		return xaAirLCwStripDefs(alTail(defs), alCons(xaAirLCwFirstN(alHead(defs), 12, nil), acc))
	}
}

// Definitions whose call results are inferred from their bodies: neither the entry function nor return-guarded.
// Maps each such name to `(def . setq-set)` (`sqs` lists the setq sets of `defs`).
func xaAirLCwInferDefs(defs any, sqs any, dm any, acc any) any {
	if (defs == nil) {
		return alCons(dm, reverse(acc))
	} else {
		d := alHead(defs)
		if ((!(nth(5, d) == nil)) ||
			pairp(nth(7, d)) ||
			(!(stringp(nth(0, d)))) ||
			alTruthy(xaSbHasP(nth(0, d), dm))) {
			return xaAirLCwInferDefs(alTail(defs), alTail(sqs), dm, acc)
		} else {
			return xaAirLCwInferDefs(
				alTail(defs),
				alTail(sqs),
				xaSbPut(nth(0, d), alCons(d, alHead(sqs)), dm),
				alCons(nth(0, d), acc),
			)
		}
	}
}

// Seed every inferred definition's return kind to `'bot` (least fixpoint start).
func xaAirLCwBotKinds(names any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaAirLCwBotKinds(alTail(names), xaSbPut(alHead(names), alSym("bot"), acc))
	}
}

// Push the forms of a body sequence onto the tail-self worklist as `(form . tail-p)` items: the last proper element
// with flag `tl`, every other element (an improper tail atom included) non-tail.
func xaAirLCwTselfSeq(forms any, tl any, stk any) any {
	if (forms == nil) {
		return stk
	} else if (!pairp(forms)) {
		return alCons(alCons(forms, nil), stk)
	} else if (alTail(forms) == nil) {
		return alCons(alCons(alHead(forms), tl), stk)
	} else {
		return xaAirLCwTselfSeq(alTail(forms), tl, alCons(alCons(alHead(forms), nil), stk))
	}
}

// Push every element of a (possibly improper) list onto the tail-self worklist as non-tail.
func xaAirLCwTselfAll(xs any, stk any) any {
	if (xs == nil) {
		return stk
	} else if (!pairp(xs)) {
		return alCons(alCons(xs, nil), stk)
	} else {
		return xaAirLCwTselfAll(alTail(xs), alCons(alCons(alHead(xs), nil), stk))
	}
}

// Push the clauses of a `cond` (test non-tail, body tail `tl`; a test-only or malformed clause wholly non-tail).
func xaAirLCwTselfCond(cls any, tl any, stk any) any {
	if (!pairp(cls)) {
		return xaAirLCwTselfAll(cls, stk)
	} else {
		cl := alHead(cls)
		return xaAirLCwTselfCond(
			alTail(cls),
			tl,
			func() any { if (pairp(cl) && alTruthy(xaAirProperListP(cl)) && pairp(alTail(cl))) { return alCons(alCons(alHead(cl), nil), xaAirLCwTselfSeq(alTail(cl), tl, stk)) }; return alCons(alCons(cl, nil), stk) }(),
		)
	}
}

// Push the clauses of a `case` (literal keys skipped, body tail `tl`; a malformed clause wholly non-tail).
func xaAirLCwTselfCase(cls any, tl any, stk any) any {
	if (!pairp(cls)) {
		return xaAirLCwTselfAll(cls, stk)
	} else {
		cl := alHead(cls)
		return xaAirLCwTselfCase(
			alTail(cls),
			tl,
			func() any { if (pairp(cl) && alTruthy(xaAirProperListP(cl))) { return xaAirLCwTselfSeq(alTail(cl), tl, stk) }; return alCons(alCons(cl, nil), stk) }(),
		)
	}
}

// Worklist of xa-air-l-cw-tail-self-p over `(form . tail-p)` items; nil at the first use of `self` that is not the head
// of a tail-position call.
func xaAirLCwTselfLoop(stk any, self any) any {
	if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		e := alHead(it)
		tl := alTail(it)
		rem := alTail(stk)
		if alEq(e, self) {
			return nil
		} else if (!pairp(e)) {
			return xaAirLCwTselfLoop(rem, self)
		} else if (!alTruthy(xaAirProperListP(e))) {
			return xaAirLCwTselfLoop(xaAirLCwTselfAll(e, rem), self)
		} else {
			hd := alHead(e)
			args := alTail(e)
			argc := xaListLen(alTail(e))
			if alEq(hd, self) {
				if alTruthy(tl) {
					return xaAirLCwTselfLoop(xaAirLCwTselfAll(args, rem), self)
				} else {
					return nil
				}
			} else if alEq(hd, alSym("quote")) {
				return xaAirLCwTselfLoop(rem, self)
			} else if (alEq(hd, alSym("if")) && ((argc == 2) || (argc == 3))) {
				return xaAirLCwTselfLoop(
					alCons(alCons(alHead(args), nil), xaAirLCwTselfSeqAll(alTail(args), tl, rem)),
					self,
				)
			} else if alEq(hd, alSym("cond")) {
				return xaAirLCwTselfLoop(xaAirLCwTselfCond(args, tl, rem), self)
			} else if (alEq(hd, alSym("case")) && (argc >= 1)) {
				return xaAirLCwTselfLoop(
					alCons(alCons(alHead(args), nil), xaAirLCwTselfCase(alTail(args), tl, rem)),
					self,
				)
			} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("let*"))) && (argc >= 1)) {
				return xaAirLCwTselfLoop(
					xaAirLCwTselfBinds(alHead(args), xaAirLCwTselfSeq(alTail(args), tl, rem)),
					self,
				)
			} else if ((alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) && (argc >= 2)) {
				return xaAirLCwTselfLoop(
					xaAirLCwTselfAll(
						alHead(args),
						alCons(alCons(nth(1, args), nil), xaAirLCwTselfSeq(alTail(alTail(args)), tl, rem)),
					),
					self,
				)
			} else if (alEq(hd, alSym("progn")) ||
				alEq(hd, alSym("with-arena")) ||
				alEq(hd, alSym("and")) ||
				alEq(hd, alSym("or"))) {
				return xaAirLCwTselfLoop(xaAirLCwTselfSeq(args, tl, rem), self)
			} else {
				return xaAirLCwTselfLoop(xaAirLCwTselfAll(e, rem), self)
			}
		}
	}
}

// Push every element of each `let` binding (name, type and right-hand side alike) onto the tail-self worklist as
// non-tail, so a binding is never mistaken for a form headed by its name.
func xaAirLCwTselfBinds(bs any, stk any) any {
	if (!pairp(bs)) {
		if (bs == nil) {
			return stk
		} else {
			return alCons(alCons(bs, nil), stk)
		}
	} else if pairp(alHead(bs)) {
		return xaAirLCwTselfBinds(alTail(bs), xaAirLCwTselfAll(alHead(bs), stk))
	} else {
		return xaAirLCwTselfBinds(alTail(bs), alCons(alCons(alHead(bs), nil), stk))
	}
}

// Push every element of a list onto the tail-self worklist with flag `tl` (both `if` branches).
func xaAirLCwTselfSeqAll(xs any, tl any, stk any) any {
	if pairp(xs) {
		return xaAirLCwTselfSeqAll(alTail(xs), tl, alCons(alCons(alHead(xs), tl), stk))
	} else {
		return stk
	}
}

// True when every occurrence of definition `nm`'s name in its body heads a call in tail position. The walk then joins
// the definition's own kind into the body kind and nowhere else (no argument, binding or test sees it), so when the
// new kind `nk` is single-valued (every joined kind then is: an `mv` operand keeps a join `mv` unless `'none` absorbs
// it) the semilattice laws give `F(nk) = F(old) = nk`: a re-walk caused only by that change logs the same body kind
// and events and changes nothing, so xa-air-l-cw-fix skips it.
func xaAirLCwTailSelfP(nm any, body any) any {
	return xaAirLCwTselfLoop(xaAirLCwTselfSeq(body, true, nil), alSym(nm))
}

// Copy of a name list without `nm`.
func xaAirLCwDropName(names any, nm any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else if alEqual(alHead(names), nm) {
		return xaAirLCwDropName(alTail(names), nm, acc)
	} else {
		return xaAirLCwDropName(alTail(names), nm, alCons(alHead(names), acc))
	}
}

// Queue each caller in a caller set that is not already queued; returns `(queue . queued-set)`.
func xaAirLCwEnqueue(names any, q any, qs any) any {
	if (names == nil) {
		return alCons(q, qs)
	} else if alTruthy(xaSbHasP(alHead(names), qs)) {
		return xaAirLCwEnqueue(alTail(names), q, qs)
	} else {
		return xaAirLCwEnqueue(alTail(names), alCons(alHead(names), q), xaSbPut(alHead(names), true, qs))
	}
}

// Worklist least fixpoint of the inferred return kinds: re-walk a queued definition, join its body kind into its
// return kind, and re-queue its callers when that grows. `fuel` bounds the walks; on exhaustion every inferred kind
// becomes unknown (sound). Returns `(ctx . logs)`: `logs` maps each walked name to `(body-kind . events)` of its last
// walk (escape and call events in walk order), or is nil when the fuel ran out.
func xaAirLCwFix(q any, qs any, dm any, ctx any, fuel any, logs any) any {
	if (q == nil) {
		return alCons(ctx, logs)
	} else if (fuel <= 0) {
		return alCons(xaAirLCwCtxSet(ctx, 4, xaAirLCwNoneKinds(mapKeys(alVecRef(ctx, 4)), alVecRef(ctx, 4))), nil)
	} else {
		nm := alHead(q)
		qs1 := alDel(qs, nm)
		de := xaSbGetVal(nm, dm)
		r := xaAirLCwWalkDefSq(
			alHead(de),
			alTail(de),
			xaAirLCwCtxSet(xaAirLCwCtxSet(ctx, 6, nm), 7, []any{alSym("log")}),
		)
		ctx1 := xaAirLCwCtxSet(alTail(r), 7, nil)
		nlogs := xaSbPut(nm, alCons(alHead(r), reverse(alTail(alVecRef(alTail(r), 7)))), logs)
		old := xaSbGetVal(nm, alVecRef(ctx1, 4))
		nk := xaAirLCwJoin(old, alHead(r))
		if alEqual(nk, old) {
			return xaAirLCwFix(alTail(q), qs1, dm, ctx1, alWrap((fuel - 1)), nlogs)
		} else {
			ctx2 := xaAirLCwCtxSet(ctx1, 4, xaSbPut(nm, nk, alVecRef(ctx1, 4)))
			cs := xaSbGetVal(nm, alVecRef(ctx2, 5))
			ks := func() any { if (cs == nil) { return nil }; return mapKeys(cs) }()
			eq1 := xaAirLCwEnqueue(
				func() any {
					if (alTruthy(xaSbHasP(nm, cs)) &&
						(!alTruthy(xaAirLCwMvP(nk))) &&
						alTruthy(xaAirLCwTailSelfP(nm, nth(4, alHead(de))))) {
						return xaAirLCwDropName(ks, nm, nil)
					} else {
						return ks
					}
				}(),
				alTail(q),
				qs1,
			)
			return xaAirLCwFix(alHead(eq1), alTail(eq1), dm, ctx2, alWrap((fuel - 1)), nlogs)
		}
	}
}

// Replays one walk's escape and call events (xa-air-l-cw-escape / xa-air-l-cw-record, in walk order) into `ctx`.
func xaAirLCwReplay(evs any, ctx any) any {
	if (evs == nil) {
		return ctx
	} else if alEq(alHead(alHead(evs)), alSym("esc")) {
		return xaAirLCwReplay(alTail(evs), xaAirLCwEscape(alTail(alHead(evs)), ctx))
	} else {
		return xaAirLCwReplay(
			alTail(evs),
			xaAirLCwRecord(alHead(alTail(alHead(evs))), alTail(alTail(alHead(evs))), ctx),
		)
	}
}

// xa-air-l-cw-scan-defs reusing the fixpoint: when the worklist drains, the last walk of every inferred definition
// already saw the final return kinds (any later change would have re-queued it), so its body kind and its escape and
// call events equal those of a fresh walk, and replaying the events in definition order reproduces the scan. Other
// definitions (entry, return-guarded, a repeated name) are walked as before.
func xaAirLCwScanLogged(defs any, sqs any, dm any, logs any, ctx any, bks any) any {
	if (defs == nil) {
		return alCons(ctx, bks)
	} else {
		d := alHead(defs)
		nm := nth(0, d)
		lg := func() any { if stringp(nm) { return xaSbGetVal(nm, logs) }; return nil }()
		de := func() any { if (lg == nil) { return nil }; return xaSbGetVal(nm, dm) }()
		r := func() any { if (pairp(de) && alEq(alHead(de), d)) { return alCons(alHead(lg), xaAirLCwReplay(alTail(lg), ctx)) }; return xaAirLCwWalkDefSq(d, alHead(sqs), ctx) }()
		return xaAirLCwScanLogged(
			alTail(defs),
			alTail(sqs),
			dm,
			logs,
			alTail(r),
			func() any {
				if (!stringp(nm)) {
					return bks
				} else if alTruthy(xaSbHasP(nm, bks)) {
					return xaSbPut(nm, alSym("none"), bks)
				} else {
					return xaSbPut(nm, alHead(r), bks)
				}
			}(),
		)
	}
}

// Map every inferred return kind to unknown.
func xaAirLCwNoneKinds(names any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaAirLCwNoneKinds(alTail(names), xaSbPut(alHead(names), alSym("none"), acc))
	}
}

// Names the runtime or toolchain may invoke directly (stdlib hooks, `pvec` helpers, the CLI entry, `__xa_b_` aliases).
func xaAirLCwHookNameP(nm string) bool {
	return (alTruthy(xaBiAliasP(nm)) ||
		((alLen(nm) >= 7) && alEqual(alSub(nm, 0, 7), "xa-std-")) ||
		((alLen(nm) >= 4) && alEqual(alSub(nm, 0, 4), "pvec")) ||
		alEqual(nm, "xa-cli-main"))
}

// A definition's parameter guard kinds: scalar `h.check` kinds, plus struct kinds for parameters whose struct guard
// wraps the body (def field 12, `(body3r use-params ptypes sdescs)`, present only for struct-guarded definitions).
func xaAirLCwGuards(d any) any {
	sg := func() any { if (xaListLen(d) > 12) { return nth(12, d) }; return nil }()
	if (sg == nil) {
		return nth(6, d)
	} else {
		return xaAirLCwGuardsLoop(nth(6, d), nth(3, sg), nil)
	}
}

// Zip scalar parameter guards with struct guard descriptors (a scalar guard wins; there is never both).
func xaAirLCwGuardsLoop(pg any, sd any, acc any) any {
	if ((pg == nil) && (sd == nil)) {
		return reverse(acc)
	} else {
		g := func() any { if pairp(pg) { return alHead(pg) }; return nil }()
		d := func() any { if pairp(sd) { return alHead(sd) }; return nil }()
		k := func() any {
			if (!(g == nil)) {
				return g
			} else if (d == nil) {
				return nil
			} else {
				dk := xaAirLCwDescKind(d)
				if alEq(dk, alSym("none")) {
					return nil
				} else {
					return dk
				}
			}
		}()
		return xaAirLCwGuardsLoop(
			func() any { if pairp(pg) { return alTail(pg) }; return nil }(),
			func() any { if pairp(sd) { return alTail(sd) }; return nil }(),
			alCons(k, acc),
		)
	}
}

// Candidates: non-entry `def-` functions (never hook names, never named by an explicit `(export ...)`, which makes
// them resolvable by `--call`) with at least one scalar or struct parameter guard, mapped to their guard kind lists.
func xaAirLCwCands(defs any, locals any, exports any, tfn any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		d := alHead(defs)
		nm := nth(0, d)
		localP := alAnd(stringp(nm), func() any { return xaSbGetVal(nm, locals) })
		keep := alAnd(
			localP,
			func() any {
				return ((nth(5, d) == nil) &&
					(!(alEqual(nm, tfn))) &&
					(!alTruthy(xaAirLCwHookNameP(nm))) &&
					(!(alTruthy(xaSbHasP(nm, exports)))) &&
					(!(alTruthy(xaSbHasP(nm, acc)))))
			},
		)
		guards := func() any { if alTruthy(keep) { return xaAirLCwGuards(d) }; return nil }()
		return xaAirLCwCands(
			alTail(defs),
			locals,
			exports,
			tfn,
			func() any { if (alTruthy(keep) && (alTruthy(xaAirLHasNonnilP(guards)) || pairp(nth(7, d)))) { return xaSbPut(nm, guards, acc) }; return acc }(),
		)
	}
}

// Set of the explicitly exported function names (`(export ...)` entries, as strings).
func xaAirLCwExportSet(names any, acc any) any {
	if (!pairp(names)) {
		return acc
	} else if stringp(alHead(names)) {
		return xaAirLCwExportSet(alTail(names), xaSbPut(alHead(names), true, acc))
	} else if (symbolp(alHead(names)) && (!(alHead(names) == nil))) {
		return xaAirLCwExportSet(alTail(names), xaSbPut(symbolToString(alHead(names)), true, acc))
	} else {
		return xaAirLCwExportSet(alTail(names), acc)
	}
}

// Seed every candidate's guard proofs to all-true (one slot per parameter).
func xaAirLCwInitProofs(names any, cands any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaAirLCwInitProofs(
			alTail(names),
			cands,
			xaSbPut(alHead(names), xaAirLCwTrues(xaSbGetVal(alHead(names), cands), nil), acc),
		)
	}
}

// One `t` per element of `xs`.
func xaAirLCwTrues(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaAirLCwTrues(alTail(xs), alCons(true, acc))
	}
}

// Imported fact for guard kind `g`: `fix`, `(kind K)` for a concrete AIR kind, or nil for the `int`/`list`/`number`
// unions, whose values span several kinds (a fixnum-only `fix` fact on an `int` would let a BigInt be read as one).
func xaAirLCwKindFact(g any) any {
	if alEqual(g, "fix") {
		return "fix"
	} else if alTruthy(xaAirLGkIntP(g)) {
		return nil
	} else if (!(xaAirKindInfo(g) == nil)) {
		return []any{"kind", g}
	} else {
		return nil
	}
}

// Drop each proven guard of the guard kinds `cg` (a nil slot in the scalar guards `pg`; a struct/tuple/opt guard is
// dropped by `xa-air-l-cw-rewrap-body`) and move its AIR kind onto the parameter spec as a fact (none for nullable `O`);
// returns `(params . pguards)`.
func xaAirLCwRewriteParams(ps any, cg any, pg any, proofs any, pacc any, gacc any) any {
	if (ps == nil) {
		return alCons(reverse(pacc), reverse(gacc))
	} else {
		p := alHead(ps)
		g := func() any { if pairp(cg) { return alHead(cg) }; return nil }()
		ok := alAnd(
			(!(g == nil)),
			func() any {
				return alAnd(pairp(proofs), func() any { return alHead(proofs) })
			},
		)
		f := func() any {
			if (!alTruthy(ok)) {
				return nil
			} else if stringp(g) {
				return xaAirLCwKindFact(g)
			} else if alTruthy(xaAirLCwOptP(g)) {
				return nil
			} else {
				return xaAirLCwKindFact(xaAirLCwStBase(g))
			}
		}()
		return xaAirLCwRewriteParams(
			alTail(ps),
			func() any { if pairp(cg) { return alTail(cg) }; return nil }(),
			func() any { if pairp(pg) { return alTail(pg) }; return nil }(),
			func() any { if pairp(proofs) { return alTail(proofs) }; return nil }(),
			alCons(func() any { if (f == nil) { return p }; return []any{nth(0, p), nth(1, p), []any{f}} }(), pacc),
			alCons(func() any { if (alTruthy(ok) || (!pairp(pg))) { return nil }; return alHead(pg) }(), gacc),
		)
	}
}

// Per-parameter flags: a struct/tuple/opt guard kind proven at every call site (its body-wrapping guard is dropped).
func xaAirLCwStDrops(cg any, proofs any, acc any) any {
	if (cg == nil) {
		return reverse(acc)
	} else {
		return xaAirLCwStDrops(
			alTail(cg),
			func() any { if pairp(proofs) { return alTail(proofs) }; return nil }(),
			alCons(alAnd(
				alOr(xaAirLCwStP(alHead(cg)), func() any { return xaAirLCwOptP(alHead(cg)) }),
				func() any {
					return alAnd(pairp(proofs), func() any { return alAnd(alHead(proofs), func() any { return true }) })
				},
			), acc),
		)
	}
}

// AIR refinement kind string for the inner type of a dropped `(O . inner)` parameter, or nil for unions
// (the `int` union included: no single kind covers both a fixnum and a BigInt).
func xaAirLCwOptRefineKind(inner any) any {
	if alEqual(inner, "fix") {
		return "fix"
	} else if alTruthy(xaAirLGkIntP(inner)) {
		return nil
	} else if stringp(inner) {
		if (!(xaAirKindInfo(inner) == nil)) {
			return inner
		} else {
			return nil
		}
	} else if alTruthy(xaAirLCwStP(inner)) {
		return xaAirLCwStBase(inner)
	} else {
		return nil
	}
}

// Build extra `kst` entries for CW-dropped plain-vec (`(pn 104 len)`) and optional (`(pn 'opt kind)`) parameters.
func xaAirLCwDroppedKst(rnames any, cg any, proofs any, acc any) any {
	if ((rnames == nil) || (cg == nil)) {
		return acc
	} else {
		pn := alHead(rnames)
		g := alHead(cg)
		ok := alAnd(
			stringp(pn),
			func() any {
				return alAnd(pairp(proofs), func() any { return alHead(proofs) })
			},
		)
		pl := func() any { if alTruthy(ok) { return xaAirLCwStPlainLen(g) }; return nil }()
		oknd := func() any { if (alTruthy(ok) && alTruthy(xaAirLCwOptP(g))) { return xaAirLCwOptRefineKind(alTail(g)) }; return nil }()
		nacc := func() any {
			if numberp(pl) {
				return alCons([]any{pn, 104, pl}, acc)
			} else if (!(oknd == nil)) {
				return alCons([]any{pn, alSym("opt"), oknd}, acc)
			} else {
				return acc
			}
		}()
		return xaAirLCwDroppedKst(
			alTail(rnames),
			alTail(cg),
			func() any { if pairp(proofs) { return alTail(proofs) }; return nil }(),
			nacc,
		)
	}
}

// Rebuild a body from struct guard info `(body3r use-params ptypes sdescs)` exactly as `xa-air-l-cmod-build-def` does,
// leaving out the struct guards of the dropped parameters.
func xaAirLCwRewrapBody(sgi any, drops any, cmod any) any {
	rp := xaAirLCmodRevParamTypes(nth(1, sgi), xaVecnCwDropTypes(nth(2, sgi), drops, nil), nil, nil)
	return xaAirLStripContracts(xaAirLCmodWrapParamGuardsRev(alHead(rp), alTail(rp), nth(0, sgi), cmod))
}

// True when single return guard list `rg` of a one-value definition is satisfied by its body kind `bk`.
func xaAirLCwRetProvenP(rg any, rc any, bk any) any {
	return alAnd(
		pairp(rg),
		func() any {
			return alAnd(
				(alTail(rg) == nil),
				func() any {
					return alAnd(
						alEqual(rc, 1),
						func() any {
							return alAnd(
								(!(bk == nil)),
								func() any {
									return xaAirLCwSatP(
										bk,
										func() any { if stringp(alHead(rg)) { return alHead(rg) }; return xaAirLCwDescKind(alHead(rg)) }(),
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// First `n` elements of a list.
func xaAirLCwFirstN(xs any, n any, acc any) any {
	if ((xs == nil) || (n <= 0)) {
		return reverse(acc)
	} else {
		return xaAirLCwFirstN(alTail(xs), alWrap((n - 1)), alCons(alHead(xs), acc))
	}
}

// Append extra `kst` entries onto a 10..12-element def tail `(fbip-pn [kst])`.
func xaAirLCwAppendKst(tail any, extra any) any {
	if (extra == nil) {
		return tail
	} else if (tail == nil) {
		return []any{nil, extra}
	} else if (alTail(tail) == nil) {
		return []any{alHead(tail), extra}
	} else {
		return []any{alHead(tail), xaAppendFast(nth(1, tail), extra)}
	}
}

// Rewrite non-escaped `def-` candidates (eliding proven scalar/struct/tuple/opt parameter guards and adding dropped
// plain-vec/opt `kst` hints) and elide proven single return guards on all non-entry definitions; drops field 12.
func xaAirLCwRewriteDefs(defs any, ctx any, bks any, cmod any, tfn any, acc any) any {
	if (defs == nil) {
		return reverse(acc)
	} else {
		d := alHead(defs)
		nm := nth(0, d)
		live := alAnd(
			xaSbHasP(nm, alVecRef(ctx, 0)),
			func() any {
				return (!(alTruthy(xaSbHasP(nm, alVecRef(ctx, 3)))))
			},
		)
		pf := func() any { if alTruthy(live) { return xaSbGetVal(nm, alVecRef(ctx, 2)) }; return nil }()
		d12 := xaAirLCwFirstN(d, 12, nil)
		rgElide := alAnd(
			(nth(5, d) == nil),
			func() any {
				return alAnd(
					(!(alEqual(nm, tfn))),
					func() any {
						return xaAirLCwRetProvenP(nth(7, d), nth(2, d), xaSbGetVal(nm, bks))
					},
				)
			},
		)
		rg := func() any { if alTruthy(rgElide) { return nil }; return nth(7, d) }()
		nd := func() any {
			if alTruthy(live) {
				cg := xaAirLCwGuards(d)
				pr := xaAirLCwRewriteParams(nth(1, d), cg, nth(6, d), pf, nil, nil)
				sgi := func() any { if (xaListLen(d) > 12) { return nth(12, d) }; return nil }()
				drops := xaAirLCwStDrops(cg, pf, nil)
				body := func() any { if ((!(sgi == nil)) && alTruthy(xaAirLHasNonnilP(drops))) { return xaAirLCwRewrapBody(sgi, drops, cmod) }; return nth(4, d) }()
				ekst := xaAirLCwDroppedKst(nth(9, d), cg, pf, nil)
				return xaAppendFast(
					[]any{
						nth(0, d),
						alHead(pr),
						nth(2, d),
						nth(3, d),
						body,
						nth(5, d),
						alTail(pr),
						rg,
						nth(8, d),
						nth(9, d),
					},
					xaAirLCwAppendKst(xaAirLDefTail(d12, 10), ekst),
				)
			} else if alTruthy(rgElide) {
				return xaAppendFast(
					[]any{
						nth(0, d),
						nth(1, d),
						nth(2, d),
						nth(3, d),
						nth(4, d),
						nth(5, d),
						nth(6, d),
						nil,
						nth(8, d),
						nth(9, d),
					},
					xaAirLDefTail(d12, 10),
				)
			} else {
				return d12
			}
		}()
		return xaAirLCwRewriteDefs(alTail(defs), ctx, bks, cmod, tfn, alCons(nd, acc))
	}
}

// True when an AST body contains a form the raw-return lowering does not handle (`catch-return`, `return-val`,
// `with-arena`, `__xa_setq`, `__xa_while`) anywhere (worklist walk).
func xaAirLRccBodyBadP(stk any) any {
	if (stk == nil) {
		return nil
	} else if (!pairp(alHead(stk))) {
		return xaAirLRccBodyBadP(alTail(stk))
	} else {
		e := alHead(stk)
		hd := alHead(e)
		if (symbolp(hd) &&
			alTruthy(func() any {
				hn := symbolToString(hd)
				return (alEqual(hn, "catch-return") ||
					alEqual(hn, "return-val") ||
					alEqual(hn, "with-arena") ||
					alEqual(hn, "__xa_setq") ||
					alEqual(hn, "__xa_while"))
			}())) {
			return true
		} else {
			return xaAirLRccBodyBadP(xaAirLRccPushItems(e, alTail(stk)))
		}
	}
}

// Push the elements of a (possibly improper) list onto a worklist.
func xaAirLRccPushItems(e any, stk any) any {
	if pairp(e) {
		return xaAirLRccPushItems(alTail(e), alCons(alHead(e), stk))
	} else {
		return stk
	}
}

// Possibly-tail positions of an expression list body: push its last form.
func xaAirLRccPushLast(body any, stk any) any {
	if pairp(body) {
		return alCons(alHead(reverse(body)), stk)
	} else {
		return stk
	}
}

// Push the last body form of each `cond`/`case` clause (clauses with a body only).
func xaAirLRccPushClauses(cls any, stk any) any {
	if (!pairp(cls)) {
		return stk
	} else if (pairp(alHead(cls)) && pairp(alTail(alHead(cls)))) {
		return xaAirLRccPushClauses(alTail(cls), xaAirLRccPushLast(alTail(alHead(cls)), stk))
	} else {
		return xaAirLRccPushClauses(alTail(cls), stk)
	}
}

// Over-approximate the user functions an expression calls in tail position (`fn-sigs` names, shadowing ignored):
// walks `if` branches, `cond`/`case` clause bodies, the last form of `let`/`let*`/`progn`/`bind`/`mv-let`/`and`/`or`/
// `__xa_uniq`/`with-arena`/`catch-return` and the last `->>` step. Returns the name set.
func xaAirLRccTails(stk any, fnSigs any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (!pairp(e)) {
			return xaAirLRccTails(rem, fnSigs, acc)
		} else if (!symbolp(alHead(e))) {
			return xaAirLRccTails(rem, fnSigs, acc)
		} else {
			hn := symbolToString(alHead(e))
			args := alTail(e)
			if alEqual(hn, "if") {
				return xaAirLRccTails(
					func() any { if pairp(args) { return xaAirLRccPushItems(alTail(args), rem) }; return rem }(),
					fnSigs,
					acc,
				)
			} else if (alEqual(hn, "cond") || alEqual(hn, "case")) {
				return xaAirLRccTails(
					xaAirLRccPushClauses(
						func() any { if alEqual(hn, "case") { return func() any { if pairp(args) { return alTail(args) }; return nil }() }; return args }(),
						rem,
					),
					fnSigs,
					acc,
				)
			} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
				return xaAirLRccTails(
					func() any { if pairp(args) { return xaAirLRccPushLast(alTail(args), rem) }; return rem }(),
					fnSigs,
					acc,
				)
			} else if (alEqual(hn, "progn") ||
				alEqual(hn, "and") ||
				alEqual(hn, "or") ||
				alEqual(hn, "with-arena") ||
				alEqual(hn, "catch-return") ||
				alEqual(hn, "__xa_uniq")) {
				return xaAirLRccTails(xaAirLRccPushLast(args, rem), fnSigs, acc)
			} else if alEqual(hn, "->>") {
				ls := func() any { if (pairp(args) && pairp(alTail(args))) { return alHead(reverse(args)) }; return nil }()
				lh := func() any {
					if symbolp(ls) {
						return ls
					} else if (pairp(ls) && symbolp(alHead(ls))) {
						return alHead(ls)
					} else {
						return nil
					}
				}()
				return xaAirLRccTails(
					rem,
					fnSigs,
					func() any { if ((!(lh == nil)) && alTruthy(xaSbHasP(symbolToString(lh), fnSigs))) { return xaSbPut(symbolToString(lh), true, acc) }; return acc }(),
				)
			} else if alTruthy(xaSbHasP(hn, fnSigs)) {
				return xaAirLRccTails(rem, fnSigs, xaSbPut(hn, true, acc))
			} else {
				return xaAirLRccTails(rem, fnSigs, acc)
			}
		}
	}
}

// Every `lambda` form inside an AST (worklist walk), as a list.
func xaAirLRccLambdas(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else if (!pairp(alHead(stk))) {
		return xaAirLRccLambdas(alTail(stk), acc)
	} else {
		e := alHead(stk)
		return xaAirLRccLambdas(
			xaAirLRccPushItems(e, alTail(stk)),
			func() any { if (symbolp(alHead(e)) && alEqual(symbolToString(alHead(e)), "lambda")) { return alCons(e, acc) }; return acc }(),
		)
	}
}

// Tail-call map `callee -> (caller-set)` over all definitions; lambda bodies count as the caller "" (never raw).
func xaAirLRccTailMap(defs any, fnSigs any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		d := alHead(defs)
		nm := nth(0, d)
		body := nth(4, d)
		t1 := xaAirLRccTails(xaAirLRccPushLast(body, nil), fnSigs, map[any]any{})
		acc1 := xaAirLRccAddCallers(
			func() any { if (t1 == nil) { return nil }; return mapKeys(t1) }(),
			func() any { if stringp(nm) { return nm }; return "" }(),
			acc,
		)
		lams := xaAirLRccLambdas([]any{body}, nil)
		return xaAirLRccTailMap(alTail(defs), fnSigs, xaAirLRccLamTails(lams, fnSigs, acc1))
	}
}

// Record each lambda body's tail callees with caller "".
func xaAirLRccLamTails(lams any, fnSigs any, acc any) any {
	if (lams == nil) {
		return acc
	} else {
		lm := alHead(lams)
		body := func() any { if (pairp(alTail(lm)) && pairp(alTail(alTail(lm)))) { return alTail(alTail(lm)) }; return nil }()
		t1 := xaAirLRccTails(xaAirLRccPushLast(body, nil), fnSigs, map[any]any{})
		return xaAirLRccLamTails(
			alTail(lams),
			fnSigs,
			xaAirLRccAddCallers(func() any { if (t1 == nil) { return nil }; return mapKeys(t1) }(), "", acc),
		)
	}
}

// Add `caller` to the caller set of every callee in `callees`.
func xaAirLRccAddCallers(callees any, caller any, acc any) any {
	if (callees == nil) {
		return acc
	} else {
		cs := xaSbGetVal(alHead(callees), acc)
		return xaAirLRccAddCallers(
			alTail(callees),
			caller,
			xaSbPut(
				alHead(callees),
				xaSbPut(caller, true, func() any { if (cs == nil) { return map[any]any{} }; return cs }()),
				acc,
			),
		)
	}
}

// True when some caller in `callers` other than `self` is outside the raw-return set `rset`.
func xaAirLRccBadCallerP(callers any, self any, rset any) any {
	if (callers == nil) {
		return nil
	} else if ((!(alEqual(alHead(callers), self))) && (!(alTruthy(xaSbHasP(alHead(callers), rset))))) {
		return true
	} else {
		return xaAirLRccBadCallerP(alTail(callers), self, rset)
	}
}

// One pass removing raw-return functions tail-called from outside the set; returns `(rset . changed)`.
func xaAirLRccRetPass(names any, tmap any, rset any, changed any) any {
	if (names == nil) {
		return alCons(rset, changed)
	} else {
		nm := alHead(names)
		cs := xaSbGetVal(nm, tmap)
		if ((!(cs == nil)) && alTruthy(xaAirLRccBadCallerP(mapKeys(cs), nm, rset))) {
			return xaAirLRccRetPass(alTail(names), tmap, alDel(rset, nm), true)
		} else {
			return xaAirLRccRetPass(alTail(names), tmap, rset, changed)
		}
	}
}

// Greatest fixpoint of the raw-return set (bounded; on exhaustion no function returns raw).
func xaAirLRccRetFix(tmap any, rset any, iters any) any {
	if (alLen(rset) == 0) {
		return rset
	} else if (iters <= 0) {
		return map[any]any{}
	} else {
		r := xaAirLRccRetPass(mapKeys(rset), tmap, rset, nil)
		if alTruthy(alTail(r)) {
			return xaAirLRccRetFix(tmap, alHead(r), alWrap((iters - 1)))
		} else {
			return alHead(r)
		}
	}
}

// Parameter representation list of a live candidate: "f64" where its `f64` guard is proven at every call site and
// the body never reassigns the parameter, else "val".
func xaAirLRccPtys(cg any, proofs any, rnames any, sq any, acc any) any {
	if (cg == nil) {
		return reverse(acc)
	} else {
		ok := alAnd(
			alEqual(alHead(cg), "f64"),
			func() any {
				return alAnd(
					pairp(proofs),
					func() any {
						return alAnd(
							alHead(proofs),
							func() any {
								return (pairp(rnames) &&
									stringp(alHead(rnames)) &&
									(!((!(sq == nil)) && alTruthy(xaSbHasP(alHead(rnames), sq)))))
							},
						)
					},
				)
			},
		)
		return xaAirLRccPtys(
			alTail(cg),
			func() any { if pairp(proofs) { return alTail(proofs) }; return nil }(),
			func() any { if pairp(rnames) { return alTail(rnames) }; return nil }(),
			sq,
			alCons(func() any { if alTruthy(ok) { return "f64" }; return "val" }(), acc),
		)
	}
}

// True when a representation list holds an "f64".
func xaAirLRccAnyF64P(ptys any) any {
	if (ptys == nil) {
		return nil
	} else if alEqual(alHead(ptys), "f64") {
		return true
	} else {
		return xaAirLRccAnyF64P(alTail(ptys))
	}
}

// First pass over the original definitions: parameter representations of live candidates with at most six
// parameters, and the raw-return seed set (single `f64` return guard, one result, a body the lowering supports).
// Returns `(ptys-map . rset)`.
func xaAirLRccSeed(defs any, ctx any, pm any, rset any) any {
	if (defs == nil) {
		return alCons(pm, rset)
	} else {
		d := alHead(defs)
		nm := nth(0, d)
		live := alAnd(
			stringp(nm),
			func() any {
				return alAnd(
					xaSbHasP(nm, alVecRef(ctx, 0)),
					func() any {
						return ((!(alTruthy(xaSbHasP(nm, alVecRef(ctx, 3))))) && (xaListLen(nth(1, d)) <= 6))
					},
				)
			},
		)
		ptys := func() any {
			if alTruthy(live) {
				return xaAirLRccPtys(
					xaAirLCwGuards(d),
					xaSbGetVal(nm, alVecRef(ctx, 2)),
					nth(9, d),
					xaAirLScanSetqNames(nth(4, d)),
					nil,
				)
			} else {
				return nil
			}
		}()
		rg := nth(7, d)
		rraw := alAnd(
			live,
			func() any {
				return (alEqual(nth(2, d), 1) &&
					pairp(rg) &&
					(alTail(rg) == nil) &&
					alEqual(alHead(rg), "f64") &&
					(!(alTruthy(xaAirLRccBodyBadP(nth(4, d))))))
			},
		)
		return xaAirLRccSeed(
			alTail(defs),
			ctx,
			func() any { if (alTruthy(live) && alTruthy(xaAirLRccAnyF64P(ptys))) { return xaSbPut(nm, ptys, pm) }; return pm }(),
			func() any { if alTruthy(rraw) { return xaSbPut(nm, true, rset) }; return rset }(),
		)
	}
}

// Canonical builtin name of a call head (`__xa_b_` alias prefix stripped), or nil when the head is not a symbol.
func xaAirLRccHead(e any) any {
	if (pairp(e) && symbolp(alHead(e))) {
		return xaBiName(symbolToString(alHead(e)))
	} else {
		return nil
	}
}

// 2 for a binary f64 builtin H->L lowering consumes unboxed (arithmetic, comparison), 1 for a unary one
// (`f64sqrt`, `f64->str`), else 0 (user functions shadow builtins).
func xaAirLRccF64OpClass(hn any, fnSigs any) any {
	if alTruthy(xaSbHasP(hn, fnSigs)) {
		return 0
	} else if (alEqual(hn, "f64+") ||
		alEqual(hn, "f64-") ||
		alEqual(hn, "f64*") ||
		alEqual(hn, "f64/") ||
		alEqual(hn, "f64<") ||
		alEqual(hn, "f64>") ||
		alEqual(hn, "f64=")) {
		return 2
	} else if (alEqual(hn, "f64sqrt") || alEqual(hn, "f64->str")) {
		return 1
	} else {
		return 0
	}
}

// True when an expression is statically an f64: a literal, a proven-f64 parameter (`fpar`), an f64 builtin result, or
// a call to a function with a single `f64` return guard.
func xaAirLRccKnownF64P(e any, fpar any, fnSigs any) any {
	if f64p(e) {
		return true
	} else if symbolp(e) {
		return xaSbHasP(symbolToString(e), fpar)
	} else {
		hn := xaAirLRccHead(e)
		if (hn == nil) {
			return nil
		} else if alEqual(hn, "quote") {
			return (pairp(alTail(e)) && f64p(alHead(alTail(e))))
		} else if alTruthy(xaSbHasP(hn, fnSigs)) {
			rg := nth(3, xaSbGetVal(hn, fnSigs))
			return (pairp(rg) && (alTail(rg) == nil) && alEqual(alHead(rg), "f64"))
		} else {
			return (alEqual(hn, "f64+") ||
				alEqual(hn, "f64-") ||
				alEqual(hn, "f64*") ||
				alEqual(hn, "f64/") ||
				alEqual(hn, "f64sqrt") ||
				alEqual(hn, "f64"))
		}
	}
}

// Push each form of a body: the last with context `ctx`, the others with 'none.
func xaAirLRccPushBody(forms any, ctx any, stk any) any {
	if (!pairp(forms)) {
		return stk
	} else if (!pairp(alTail(forms))) {
		return alCons(alCons(alHead(forms), ctx), stk)
	} else {
		return xaAirLRccPushBody(alTail(forms), ctx, alCons(alCons(alHead(forms), alSym("none")), stk))
	}
}

// Push every element of a (possibly improper) list with context 'none.
func xaAirLRccPushNone(xs any, stk any) any {
	if pairp(xs) {
		return xaAirLRccPushNone(alTail(xs), alCons(alCons(alHead(xs), alSym("none")), stk))
	} else {
		return stk
	}
}

// Push the bodies of `cond` clauses (tests 'none, bodies per `xa-air-l-rcc-push-body`), or of `case` clauses when
// `case-p` (keys are data).
func xaAirLRccPushClausesCtx(cls any, ctx any, caseP any, stk any) any {
	if (!pairp(cls)) {
		return stk
	} else if (!pairp(alHead(cls))) {
		return xaAirLRccPushClausesCtx(alTail(cls), ctx, caseP, stk)
	} else {
		c := alHead(cls)
		s1 := func() any { if alTruthy(caseP) { return stk }; return alCons(alCons(alHead(c), alSym("none")), stk) }()
		return xaAirLRccPushClausesCtx(alTail(cls), ctx, caseP, xaAirLRccPushBody(alTail(c), ctx, s1))
	}
}

// Push the arguments of a binary/unary f64 builtin, skipping a `p` operand the builtin consumes unboxed (a binary
// operand needs the other operand statically f64).
func xaAirLRccPushF64Args(args any, p any, cls any, fpar any, fnSigs any, stk any) any {
	if ((cls == 2) && pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
		a := alHead(args)
		b := alHead(alTail(args))
		ap := (symbolp(a) && alEqual(symbolToString(a), p))
		bp := (symbolp(b) && alEqual(symbolToString(b), p))
		s1 := func() any { if (alTruthy(ap) && alTruthy(xaAirLRccKnownF64P(b, fpar, fnSigs))) { return stk }; return alCons(alCons(a, alSym("none")), stk) }()
		if (alTruthy(bp) && alTruthy(xaAirLRccKnownF64P(a, fpar, fnSigs))) {
			return s1
		} else {
			return alCons(alCons(b, alSym("none")), s1)
		}
	} else if ((cls == 1) &&
		pairp(args) &&
		(alTail(args) == nil) &&
		symbolp(alHead(args)) &&
		alEqual(symbolToString(alHead(args)), p)) {
		return stk
	} else {
		return xaAirLRccPushNone(args, stk)
	}
}

// Push the arguments of a raw-convention call, skipping a `p` argument at a raw-`f64` position.
func xaAirLRccPushCallArgs(args any, ptys any, p any, stk any) any {
	if (!pairp(args)) {
		return stk
	} else {
		return xaAirLRccPushCallArgs(
			alTail(args),
			func() any { if pairp(ptys) { return alTail(ptys) }; return nil }(),
			p,
			func() any {
				if (pairp(ptys) &&
					alEqual(alHead(ptys), "f64") &&
					symbolp(alHead(args)) &&
					alEqual(symbolToString(alHead(args)), p)) {
					return stk
				} else {
					return alCons(alCons(alHead(args), alSym("none")), stk)
				}
			}(),
		)
	}
}

// Profitability check for a raw `f64` parameter `p`: true when every occurrence in the body is consumed unboxed (an f64
// builtin operand, a raw-position argument of a raw-convention call in `pm`, or a tail result of a raw-return
// function when `rraw`), so the callee never needs to box it. Worklist items are `(expr . ctx)`, ctx 'tail or 'none.
// Correctness does not depend on this (H->L lowering boxes whenever a use needs the box).
func xaAirLRccUsesOkP(stk any, p any, rraw any, fpar any, pm any, fnSigs any) any {
	if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		e := alHead(it)
		tl := alTail(it)
		rem := alTail(stk)
		if symbolp(e) {
			if (alEqual(symbolToString(e), p) && (!(alTruthy(rraw) && alEq(tl, alSym("tail"))))) {
				return nil
			} else {
				return xaAirLRccUsesOkP(rem, p, rraw, fpar, pm, fnSigs)
			}
		} else if (!pairp(e)) {
			return xaAirLRccUsesOkP(rem, p, rraw, fpar, pm, fnSigs)
		} else if (!symbolp(alHead(e))) {
			return xaAirLRccUsesOkP(xaAirLRccPushNone(e, rem), p, rraw, fpar, pm, fnSigs)
		} else {
			hn0 := symbolToString(alHead(e))
			hn := xaBiName(hn0)
			args := alTail(e)
			cls := xaAirLRccF64OpClass(hn, fnSigs)
			return xaAirLRccUsesOkP(
				func() any {
					if (alEqual(hn0, "quote") || alEqual(hn0, "__xa_vec_lit")) {
						return rem
					} else if alEqual(hn0, "if") {
						if pairp(args) {
							return alCons(alCons(alHead(args), alSym("none")), xaAirLRccPushNoneCtx(alTail(args), tl, rem))
						} else {
							return rem
						}
					} else if alEqual(hn0, "cond") {
						return xaAirLRccPushClausesCtx(args, tl, nil, rem)
					} else if alEqual(hn0, "case") {
						if pairp(args) {
							return alCons(alCons(alHead(args), alSym("none")), xaAirLRccPushClausesCtx(alTail(args), tl, true, rem))
						} else {
							return rem
						}
					} else if (alEqual(hn0, "let") || alEqual(hn0, "let*") || alEqual(hn0, "bind") || alEqual(hn0, "mv-let")) {
						if pairp(args) {
							return alCons(alCons(alHead(args), alSym("none")), xaAirLRccPushBody(alTail(args), tl, rem))
						} else {
							return rem
						}
					} else if (alEqual(hn0, "progn") || alEqual(hn0, "and") || alEqual(hn0, "or")) {
						return xaAirLRccPushBody(args, tl, rem)
					} else if alEqual(hn0, "lambda") {
						return xaAirLRccPushNone(args, rem)
					} else if (cls > 0) {
						return xaAirLRccPushF64Args(args, p, cls, fpar, fnSigs, rem)
					} else if alTruthy(xaSbHasP(hn0, pm)) {
						return xaAirLRccPushCallArgs(args, xaSbGetVal(hn0, pm), p, rem)
					} else {
						return xaAirLRccPushNone(args, rem)
					}
				}(),
				p,
				rraw,
				fpar,
				pm,
				fnSigs,
			)
		}
	}
}

// Push every element of a list with context `ctx` (the branches of an `if`).
func xaAirLRccPushNoneCtx(xs any, ctx any, stk any) any {
	if pairp(xs) {
		return xaAirLRccPushNoneCtx(alTail(xs), ctx, alCons(alCons(alHead(xs), ctx), stk))
	} else {
		return stk
	}
}

// Proven-f64 parameter names of a function: the source names at the `f64` positions of `ptys`.
func xaAirLRccFpar(names any, ptys any, acc any) any {
	if ((names == nil) || (ptys == nil)) {
		return acc
	} else {
		return xaAirLRccFpar(
			alTail(names),
			alTail(ptys),
			func() any { if (alEqual(alHead(ptys), "f64") && stringp(alHead(names))) { return xaSbPut(alHead(names), true, acc) }; return acc }(),
		)
	}
}

// Re-check each raw position of one function's representation list; returns the new list.
func xaAirLRccRecheck(names any, ptys any, body any, rraw any, fpar any, pm any, fnSigs any, acc any) any {
	if (ptys == nil) {
		return reverse(acc)
	} else {
		ok := alOr(
			(!(alEqual(alHead(ptys), "f64"))),
			func() any {
				return xaAirLRccUsesOkP(
					xaAirLRccPushBody(body, alSym("tail"), nil),
					alHead(names),
					rraw,
					fpar,
					pm,
					fnSigs,
				)
			},
		)
		return xaAirLRccRecheck(
			alTail(names),
			alTail(ptys),
			body,
			rraw,
			fpar,
			pm,
			fnSigs,
			alCons(func() any { if alTruthy(ok) { return alHead(ptys) }; return "val" }(), acc),
		)
	}
}

// One pass of the raw-parameter profitability fixpoint over `defs`; returns `(pm . changed)`.
func xaAirLRccParamPass(defs any, pm0 any, pm any, rset any, fpars any, fnSigs any, changed any) any {
	if (defs == nil) {
		return alCons(pm, changed)
	} else {
		d := alHead(defs)
		nm := nth(0, d)
		ptys := func() any { if stringp(nm) { return xaSbGetVal(nm, pm) }; return nil }()
		if (ptys == nil) {
			return xaAirLRccParamPass(alTail(defs), pm0, pm, rset, fpars, fnSigs, changed)
		} else {
			np := xaAirLRccRecheck(
				nth(9, d),
				ptys,
				nth(4, d),
				xaSbHasP(nm, rset),
				xaSbGetVal(nm, fpars),
				pm,
				fnSigs,
				nil,
			)
			same := alEqual(np, ptys)
			return xaAirLRccParamPass(
				alTail(defs),
				pm0,
				func() any {
					if alTruthy(same) {
						return pm
					} else if alTruthy(xaAirLRccAnyF64P(np)) {
						return xaSbPut(nm, np, pm)
					} else {
						return alDel(pm, nm)
					}
				}(),
				rset,
				fpars,
				fnSigs,
				alOr(changed, func() any { return (!alTruthy(same)) }),
			)
		}
	}
}

// Greatest fixpoint of raw parameter positions (bounded; on exhaustion no parameter is raw).
func xaAirLRccParamFix(defs any, pm any, rset any, fpars any, fnSigs any, iters any) any {
	if (alLen(pm) == 0) {
		return pm
	} else if (iters <= 0) {
		return map[any]any{}
	} else {
		r := xaAirLRccParamPass(defs, pm, pm, rset, fpars, fnSigs, nil)
		if alTruthy(alTail(r)) {
			return xaAirLRccParamFix(defs, alHead(r), rset, fpars, fnSigs, alWrap((iters - 1)))
		} else {
			return alHead(r)
		}
	}
}

// Proven-f64 parameter name sets of every function in `pm`.
func xaAirLRccFpars(defs any, pm any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		d := alHead(defs)
		nm := nth(0, d)
		ptys := func() any { if stringp(nm) { return xaSbGetVal(nm, pm) }; return nil }()
		return xaAirLRccFpars(
			alTail(defs),
			pm,
			func() any { if (ptys == nil) { return acc }; return xaSbPut(nm, xaAirLRccFpar(nth(9, d), ptys, map[any]any{}), acc) }(),
		)
	}
}

// Attach `(ptys . rty)` to the signature of every function with a raw parameter or a raw return.
func xaAirLRccAttach(names any, pm any, rset any, arities any, fnSigs any) any {
	if (names == nil) {
		return fnSigs
	} else {
		nm := alHead(names)
		sig := xaSbGetVal(nm, fnSigs)
		ptys0 := xaSbGetVal(nm, pm)
		ptys := func() any { if (ptys0 == nil) { return xaAirLNVals(xaSbGetVal(nm, arities), nil) }; return ptys0 }()
		rty := func() any { if alTruthy(xaSbHasP(nm, rset)) { return "f64" }; return "val" }()
		return xaAirLRccAttach(
			alTail(names),
			pm,
			rset,
			arities,
			func() any {
				if ((!pairp(sig)) || (xaListLen(sig) < 5)) {
					return fnSigs
				} else {
					return xaSbPut(
						nm,
						[]any{nth(0, sig), nth(1, sig), nth(2, sig), nth(3, sig), nth(4, sig), alCons(ptys, rty)},
						fnSigs,
					)
				}
			}(),
		)
	}
}

// Arity map of definitions.
func xaAirLRccArities(defs any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		return xaAirLRccArities(
			alTail(defs),
			func() any { if stringp(nth(0, alHead(defs))) { return xaSbPut(nth(0, alHead(defs)), xaListLen(nth(1, alHead(defs))), acc) }; return acc }(),
		)
	}
}

// Choose the unboxed-f64 representations (original definitions `defs`, final closed-world context `ctx`) and return
// the updated signature table.
func xaAirLRccApply(defs any, ctx any, fnSigs any) any {
	sr := xaAirLRccSeed(defs, ctx, map[any]any{}, map[any]any{})
	pm0 := alHead(sr)
	rset0 := alTail(sr)
	rset := func() any {
		if (alLen(rset0) == 0) {
			return rset0
		} else {
			return xaAirLRccRetFix(
				xaAirLRccTailMap(defs, fnSigs, map[any]any{}),
				rset0,
				alWrap((alLen(rset0) + 2)),
			)
		}
	}()
	pm := func() any {
		if (alLen(pm0) == 0) {
			return pm0
		} else {
			return xaAirLRccParamFix(
				defs,
				pm0,
				rset,
				xaAirLRccFpars(defs, pm0, map[any]any{}),
				fnSigs,
				alWrap((alLen(pm0) + 8)),
			)
		}
	}()
	names := xaAirLRccUnion(mapKeys(pm), rset)
	if (names == nil) {
		return fnSigs
	} else {
		return xaAirLRccAttach(names, pm, rset, xaAirLRccArities(defs, map[any]any{}), fnSigs)
	}
}

// Names of `xs` plus the keys of `m` not already in `xs`.
func xaAirLRccUnion(xs any, m any) any {
	return xaAirLRccUnionLoop(mapKeys(m), xaAirLRccNameSet(xs, map[any]any{}), xs)
}

// Set of names.
func xaAirLRccNameSet(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaAirLRccNameSet(alTail(xs), xaSbPut(alHead(xs), true, acc))
	}
}

// Append the names not in `seen`.
func xaAirLRccUnionLoop(ks any, seen any, acc any) any {
	if (ks == nil) {
		return acc
	} else if alTruthy(xaSbHasP(alHead(ks), seen)) {
		return xaAirLRccUnionLoop(alTail(ks), seen, acc)
	} else {
		return xaAirLRccUnionLoop(alTail(ks), xaSbPut(alHead(ks), true, seen), alCons(alHead(ks), acc))
	}
}

// The `(ptys . rty)` representation of function `nm` in `fn-sigs`, or nil for the boxed convention.
func xaAirLRccOf(nm any, fnSigs any) any {
	sig := func() any { if stringp(nm) { return xaSbGetVal(nm, fnSigs) }; return nil }()
	if (pairp(sig) && (xaListLen(sig) > 5)) {
		return nth(5, sig)
	} else {
		return nil
	}
}

// True when at least one non-entry definition carries a single-value return guard eligible for return-guard elision.
func xaAirLCwAnyRetguardP(defs any, tfn any) any {
	if (defs == nil) {
		return nil
	} else if alTruthy(func() any {
		d := alHead(defs)
		return ((nth(5, d) == nil) &&
			(!(alEqual(nth(0, d), tfn))) &&
			alEqual(nth(2, d), 1) &&
			pairp(nth(7, d)) &&
			(alTail(nth(7, d)) == nil))
	}()) {
		return true
	} else {
		return xaAirLCwAnyRetguardP(alTail(defs), tfn)
	}
}

// Closed-world guard elision over resolved `(fn-sigs defs)`: disabled under `--trace` and `--no-typecheck`.
func xaAirLCwApply(sd any, cmod any, tfn any) any {
	fnSigs := nth(0, sd)
	defs := nth(1, sd)
	if ((!(xaCmodTraceFn(cmod) == nil)) || alTruthy(xaCmodNoTypecheckP(cmod))) {
		return []any{fnSigs, xaAirLCwStripDefs(defs, nil)}
	} else {
		cands := xaAirLCwCands(
			defs,
			xaCmodXcmlocals(cmod),
			xaAirLCwExportSet(xaCmodXcmexports(cmod), map[any]any{}),
			tfn,
			map[any]any{},
		)
		if ((alLen(cands) == 0) && (!(alTruthy(xaAirLCwAnyRetguardP(defs, tfn))))) {
			return []any{fnSigs, xaAirLCwStripDefs(defs, nil)}
		} else {
			sqs := xaAirLCwSetqSets(defs, nil)
			ir := xaAirLCwInferDefs(defs, sqs, map[any]any{}, nil)
			names := alTail(ir)
			bottoms := xaAirLCwBotKinds(names, map[any]any{})
			ctx0 := []any{
				cands,
				fnSigs,
				map[any]any{},
				map[any]any{},
				bottoms,
				map[any]any{},
				nil,
				nil,
				map[any]any{},
			}
			fx_2 := xaAirLCwFix(
				names,
				bottoms,
				alHead(ir),
				ctx0,
				alWrap((alWrap((8 * xaListLen(names))) + 64)),
				map[any]any{},
			)
			ctx1 := alHead(fx_2)
			sctx := []any{
				cands,
				fnSigs,
				xaAirLCwInitProofs(mapKeys(cands), cands, map[any]any{}),
				map[any]any{},
				alVecRef(ctx1, 4),
				map[any]any{},
				nil,
				nil,
				alVecRef(ctx1, 8),
			}
			sr := func() any { if (alTail(fx_2) == nil) { return xaAirLCwScanDefs(defs, sqs, sctx, map[any]any{}) }; return xaAirLCwScanLogged(defs, sqs, alHead(ir), alTail(fx_2), sctx, map[any]any{}) }()
			return []any{
				xaAirLRccApply(defs, alHead(sr), fnSigs),
				xaAirLCwRewriteDefs(defs, alHead(sr), alTail(sr), cmod, tfn, nil),
			}
		}
	}
}

// Extract function definitions and top-level forms from a compiler module (`cmod`), append `xa_main`,
// and resolve return arities.
func xaAirLScanCmod(cmod0 any, topFn any, extSigs any) any {
	cmod := xaRstlLowerCmod(cmod0)
	tfn := func() any {
		if (topFn == nil) {
			return "xa_main"
		} else if (stringp(topFn) && (alLen(topFn) > 0)) {
			return topFn
		} else {
			ts := xaAirIdentStr(topFn)
			if stringp(ts) {
				return ts
			} else {
				return "xa_main"
			}
		}
	}()
	tt := xaCmodTyptbl(cmod)
	ftypes := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	ffi := xaCmodFfi(cmod)
	exts := func() any { if pairp(ffi) { return alHead(ffi) }; return nil }()
	sigsSeed := xaAirLCmodAddExterns(
		exts,
		func() any { if (extSigs == nil) { return map[any]any{} }; return extSigs }(),
	)
	dr := xaAirLCmodScanDefsLoop(
		xaCmodXcmfunord(cmod),
		xaCmodXcmfuns(cmod),
		cmod,
		ftypes,
		xaCmodFncaps(cmod),
		xaCmodTraceFn(cmod),
		sigsSeed,
		nil,
	)
	if alTruthy(xaAirErrP(dr)) {
		return dr
	} else {
		fnSigs0 := alHead(alTail(dr))
		defsRev := alTail(alTail(dr))
		tops := xaCmodXcmtops(cmod)
		sr := func() any { if (tops == nil) { return xaAirOk(xaAirLResolveRetcnts(reverse(defsRev), fnSigs0)) }; return xaAirLScanTopLoop(tops, fnSigs0, defsRev, nil, tfn) }()
		if alTruthy(xaAirErrP(sr)) {
			return sr
		} else {
			return xaAirOk(xaAirLCwApply(alTail(sr), cmod, tfn))
		}
	}
}

// Determine module-wide `pureclop` for `cmod` lowering: true when requested because the capability
// checker (`xa-check-fn-caps-mod`) already validated per-function `!dyn` requirements, so the
// per-function declared-caps test in `xa-air-l-pure-clo-ok-p` is authoritative even when the
// module has escaping effectful closures (`" ?xe " = 1`).
func xaAirLCmodPureCloP(cmod any, pureCloVerified any) any {
	return (!(pureCloVerified == nil))
}

// Lower an entire compiler module (`cmod`) into a target-independent AIR-H module with converged
// interprocedural effects.
func xaAirLLowerModCmodOpts(cmod any, topFn any, opts any) any {
	op := xaAirLCmodParseOpts(opts)
	modName := nth(0, op)
	pureCloVerified := xaAirLCmodPureCloP(cmod, nth(1, op))
	extSigs := nth(2, op)
	mn := func() any {
		s := xaAirIdentStr(modName)
		if stringp(s) {
			return s
		} else {
			return "module"
		}
	}()
	tfn := func() any {
		if (topFn == nil) {
			return "xa_main"
		} else if (stringp(topFn) && (alLen(topFn) > 0)) {
			return topFn
		} else {
			ts := xaAirIdentStr(topFn)
			if stringp(ts) {
				return ts
			} else {
				return "xa_main"
			}
		}
	}()
	sr := xaAirLScanCmod(cmod, tfn, extSigs)
	if alTruthy(xaAirErrP(sr)) {
		return sr
	} else {
		fnSigs := nth(0, alTail(sr))
		defs := nth(1, alTail(sr))
		cbMap := xaFfiCollectCallbackMap(cmod)
		hasCb := ((!(cbMap == nil)) && (alLen(cbMap) > 0))
		hasExt := alOr(xaAirLHasExternCSigsP(fnSigs), func() any { return hasCb })
		st0 := xaAirLMkSt(fnSigs, xaAirLCbDataTbl(cbMap), nil, 0)
		st0a := xaAirLStSetOpts(st0, pureCloVerified, nil, nil, tfn)
		lr := xaAirLLowerDefsLoop(defs, st0a, nil)
		if alTruthy(xaAirErrP(lr)) {
			return lr
		} else {
			fns0 := alHead(alTail(lr))
			data := alTail(alTail(lr))
			fns := xaAirLFixEffectsOpts(fns0, hasExt)
			mattrs := func() any { if alTruthy(hasExt) { return []any{"target-independent", "privileged"} }; return []any{"target-independent"} }()
			return xaAirOk(xaAirMkMod(mn, data, fns, mattrs))
		}
	}
}

// Public API: lower module forms to AIR-H with a custom entry function name and pure-closure verification flag.
func xaAirLowerModFormsOpts(modName any, forms any, topFnName any, pureCloVerified any) any {
	return xaAirLowerModFormsExt(modName, forms, topFnName, pureCloVerified, nil)
}

// Public API: lower module forms to AIR-H with a custom entry function name.
func xaAirLowerModForms(modName any, forms any, topFnName any) any {
	return xaAirLowerModFormsOpts(modName, forms, topFnName, nil)
}

// Public API: lower module forms to AIR-H using the default `xa_main` entry function name.
func xaAirLowerForms(modName any, forms any) any {
	return xaAirLowerModForms(modName, forms, "xa_main")
}

// Public API: parse an ALIEN source string and lower it into an AIR-H module.
func xaAirLowerStr(modName any, src any) any {
	if (!stringp(src)) {
		return xaAirErr("air-lower: expected string source")
	} else {
		forms := xaStdParseLisp(src)
		return xaAirLowerForms(modName, forms)
	}
}

// Public API: parse, lower to AIR-H, verify, and pretty-print the module as AIR text.
func xaAirLowerToText(modName any, src any) any {
	lr := xaAirLowerStr(modName, src)
	if alTruthy(xaAirErrP(lr)) {
		return lr
	} else {
		mod := alTail(lr)
		privP := xaAirVHasAttrP(xaAirModAttrs(mod), "privileged")
		vr := xaAirVerifyModOpts(mod, privP)
		if (alHead(vr) == nil) {
			return xaAirErr(xaAirLJoinErrs(nth(1, vr), ""))
		} else {
			return xaAirOk(xaAirPrintMod(mod))
		}
	}
}

// State vector: 6-slot hot (vec vid insts-rev fblks-rev bid blk-hdr cold) + 11-slot cold
// Hot slots:
//  0: next-vid       1: cur-binsts-rev  2: fblks-rev       3: next-bid
//  4: blk-hdr (nil or (vec bname bparams battrs))           5: cold (11 slots)
// Cold slots:
//  0: used-vals      1: used-blks       2: subst           3: cur-src
//  4: kind-map       5: data-kind-map   6: f64-unbox-map   7: elide-box-set
//  8: trap-type (nil or (cons bid src))
//  9: vector shape facts (nil or 9-slot vec, see xa-air-h2l-vs-*)
// 10: block-local `h.f64.unbox` results (used only in their defining block; renamed instead of copied)
func xaAirH2lMkSt(usedVals any, usedBlks any, subst any) any {
	return []any{
		0,
		nil,
		nil,
		0,
		nil,
		[]any{
			usedVals,
			usedBlks,
			subst,
			nil,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			nil,
			nil,
			nil,
		},
	}
}

// Read the next SSA value counter for fresh `l_*` AIR-L virtual registers.
func xaAirH2lStVid(st any) any {
	return alVecRef(st, 0)
}

// Read the reversed instruction list accumulated in the currently open AIR-L block.
func xaAirH2lStInsts(st any) any {
	return alVecRef(st, 1)
}

// Read the reversed list of finalized raw AIR-L basic blocks for the current function.
func xaAirH2lStFblks(st any) any {
	return alVecRef(st, 2)
}

// Read the next basic-block counter for fresh `lb_*` AIR-L block labels.
func xaAirH2lStBid(st any) any {
	return alVecRef(st, 3)
}

// Read the set of pre-existing SSA value names in the function that fresh `l_*` names must skip.
func xaAirH2lStUvals(st any) any {
	return alVecRef(alVecRef(st, 5), 0)
}

// Read the set of pre-existing basic-block labels in the function that fresh `lb_*` names must skip.
func xaAirH2lStUblks(st any) any {
	return alVecRef(alVecRef(st, 5), 1)
}

// Read the variable substitution map collapsing eliminated `h.refine`/`h.check` results to their source
// SSA values.
func xaAirH2lStSubst(st any) any {
	return alVecRef(alVecRef(st, 5), 2)
}

// Read the source-location metadata attached to the AIR-H instruction currently being lowered.
func xaAirH2lStSrc(st any) any {
	return alVecRef(alVecRef(st, 5), 3)
}

// Read the SSA value-to-kind map used to elide redundant tag checks during H->L lowering.
func xaAirH2lStKmap(st any) any {
	return alVecRef(alVecRef(st, 5), 4)
}

// Read the module data-label-to-kind map used to infer constant kinds from `imm-data` operands.
func xaAirH2lStDkmap(st any) any {
	return alVecRef(alVecRef(st, 5), 5)
}

// Read the per-block map from boxed `val` f64 destinations to their live unboxed `f64` SSA counterparts.
func xaAirH2lStF64map(st any) any {
	return alVecRef(alVecRef(st, 5), 6)
}

// Read the set of f64-producing SSA destinations whose heap box allocation can be elided safely.
func xaAirH2lStElidebox(st any) any {
	return alVecRef(alVecRef(st, 5), 7)
}

// Read the shared per-function trap-block alist `(kind bid . src)`, or `'no-share` inside arena/catch regions.
func xaAirH2lStTraptype(st any) any {
	return alVecRef(alVecRef(st, 5), 8)
}

// Rebuild the hot 6-slot H->L state vector with a replacement cold state vector.
func xaAirH2lStWithCold(st any, ncold any) any {
	return []any{
		alVecRef(st, 0),
		alVecRef(st, 1),
		alVecRef(st, 2),
		alVecRef(st, 3),
		alVecRef(st, 4),
		ncold,
	}
}

// Advance the hot `l_*` SSA value counter in the H->L state.
func xaAirH2lStSetVid(st any, vid any) any {
	return []any{vid, alVecRef(st, 1), alVecRef(st, 2), alVecRef(st, 3), alVecRef(st, 4), alVecRef(st, 5)}
}

// Atomically advance the `l_*` SSA value counter and prepend an emitted AIR-L instruction.
func xaAirH2lStSetVidInst(st any, vid any, ins any) any {
	return []any{
		vid,
		alCons(ins, alVecRef(st, 1)),
		alVecRef(st, 2),
		alVecRef(st, 3),
		alVecRef(st, 4),
		alVecRef(st, 5),
	}
}

// Prepend a lowered AIR-L instruction onto the currently open block's reversed instruction list.
func xaAirH2lStPushInst(st any, ins any) any {
	return vecSet(st, 1, alCons(ins, alVecRef(st, 1)))
}

// Update the next `lb_*` basic-block ID counter in the hot H->L state.
func xaAirH2lStSetBid(st any, bid any) any {
	return []any{alVecRef(st, 0), alVecRef(st, 1), alVecRef(st, 2), bid, alVecRef(st, 4), alVecRef(st, 5)}
}

// Replace the currently open AIR-L block header and instruction list.
func xaAirH2lStSetBlk(st any, bname any, bparams any, binsts any, battrs any) any {
	hdr := func() any { if ((bname == nil) && (bparams == nil) && (battrs == nil)) { return nil }; return []any{bname, bparams, battrs} }()
	return []any{alVecRef(st, 0), binsts, alVecRef(st, 2), alVecRef(st, 3), hdr, alVecRef(st, 5)}
}

// Append a closed raw AIR-L block to the finished list and clear the open block header and instructions.
func xaAirH2lStAddFblk(st any, fblk any) any {
	return []any{
		alVecRef(st, 0),
		nil,
		alCons(fblk, alVecRef(st, 2)),
		alVecRef(st, 3),
		nil,
		alVecRef(st, 5),
	}
}

// Set the current source-location tag propagated to all AIR-L instructions emitted for the active H instruction.
func xaAirH2lStSetSrc(st any, src any) any {
	c := alVecRef(st, 5)
	if alEq(alVecRef(c, 3), src) {
		return st
	} else {
		return xaAirH2lStWithCold(st, vecSet(c, 3, src))
	}
}

// Install the precomputed SSA `kind-map` and module `data-kind-map` into the H->L state.
func xaAirH2lStSetKinds(st any, kindMap any, dataMap any) any {
	c := alVecRef(st, 5)
	return xaAirH2lStWithCold(
		st,
		[]any{
			alVecRef(c, 0),
			alVecRef(c, 1),
			alVecRef(c, 2),
			alVecRef(c, 3),
			kindMap,
			dataMap,
			alVecRef(c, 6),
			alVecRef(c, 7),
			alVecRef(c, 8),
			alVecRef(c, 9),
			alVecRef(c, 10),
		},
	)
}

// Replace the intra-block boxed-to-unboxed `f64` tracking map (reset at block boundaries).
func xaAirH2lStSetF64map(st any, f64map any) any {
	c := alVecRef(st, 5)
	if alEq(alVecRef(c, 6), f64map) {
		return st
	} else {
		return xaAirH2lStWithCold(st, vecSet(c, 6, f64map))
	}
}

// Install the precomputed set of f64 destinations whose heap boxing can be elided.
func xaAirH2lStSetElidebox(st any, elidebox any) any {
	c := alVecRef(st, 5)
	return xaAirH2lStWithCold(st, vecSet(c, 7, elidebox))
}

// Update the shared trap-block registry (or set `'no-share` for functions containing regions).
func xaAirH2lStSetTraptype(st any, tt any) any {
	c := alVecRef(st, 5)
	return xaAirH2lStWithCold(st, vecSet(c, 8, tt))
}

// Read the set of block-local `h.f64.unbox` results.
func xaAirH2lStLocalf(st any) any {
	return alVecRef(alVecRef(st, 5), 10)
}

// Install the set of block-local `h.f64.unbox` results.
func xaAirH2lStSetLocalf(st any, m any) any {
	c := alVecRef(st, 5)
	return xaAirH2lStWithCold(st, vecSet(c, 10, m))
}

// Replace the substitution map (block-local renames are added and dropped around one block).
func xaAirH2lStSetSubst(st any, subst any) any {
	c := alVecRef(st, 5)
	if alEq(alVecRef(c, 2), subst) {
		return st
	} else {
		return xaAirH2lStWithCold(st, vecSet(c, 2, subst))
	}
}

// Read the per-function vector shape facts (`xa-air-h2l-vs-analyze`), or nil when disabled.
func xaAirH2lStVs(st any) any {
	return alVecRef(alVecRef(st, 5), 9)
}

// Replace the vector shape facts.
func xaAirH2lStSetVs(st any, vs any) any {
	c := alVecRef(st, 5)
	return xaAirH2lStWithCold(st, vecSet(c, 9, vs))
}

// Allocate a fresh `l_*` SSA variable name avoiding all pre-existing value names in the function.
func xaAirH2lFreshVal(st any) any {
	r := xaAirLFreshValLoop("l_", xaAirH2lStVid(st), xaAirH2lStUvals(st))
	return alCons(alHead(r), xaAirH2lStSetVid(st, alTail(r)))
}

// Allocate a fresh `lb_*` basic-block label avoiding all pre-existing block labels in the function.
func xaAirH2lFreshBlk(st any) any {
	r := xaAirLFreshValLoop("lb_", xaAirH2lStBid(st), xaAirH2lStUblks(st))
	return alCons(alHead(r), xaAirH2lStSetBid(st, alTail(r)))
}

// Look up an existing shared trap block entry by trap kind in the function's trap alist.
func xaAirH2lTrapFind(kind any, lst any) any {
	if (lst == nil) {
		return nil
	} else if alEqual(alHead(alHead(lst)), kind) {
		return alHead(lst)
	} else {
		return xaAirH2lTrapFind(kind, alTail(lst))
	}
}

// Shared per-function trap blocks, one per trap kind (an alist of (kind bid . src)); 'no-share inside regions.
func xaAirH2lEnsureTypeTrapBlk(kind any, src any, st any) any {
	cur := xaAirH2lStTraptype(st)
	ent := func() any { if pairp(cur) { return xaAirH2lTrapFind(kind, cur) }; return nil }()
	if pairp(ent) {
		return alCons(alHead(alTail(ent)), st)
	} else if alEq(cur, alSym("no-share")) {
		return xaAirH2lFreshBlk(st)
	} else {
		brt := xaAirH2lFreshBlk(st)
		tblk := alHead(brt)
		return alCons(tblk, xaAirH2lStSetTraptype(alTail(brt), alCons(alCons(kind, alCons(tblk, src)), cur)))
	}
}

// Emit a local cold trap block immediately when trap-block sharing is disabled (`'no-share`); no-op when shared.
func xaAirH2lFinishLocalTrapBlk(kind any, tblk any, src any, st any) any {
	if alEq(xaAirH2lStTraptype(st), alSym("no-share")) {
		return xaAirH2lEmitTrapBlk(tblk, kind, src, st)
	} else {
		return st
	}
}

// Trap block carrying the offending value (kind "i64": typed-i64 guard failure needs the value's type for the message).
// Always emitted locally (the value is only in scope here), right after the branch that targets it.
func xaAirH2lEmitTrapBlkVal(bname any, trapKind any, vop any, src any, st any) any {
	__th_1 := st
	__th_2 := xaAirH2lOpenBlk(bname, nil, []any{"cold"}, __th_1)
	return xaAirH2lCloseBlk(
		xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), trapKind}, vop}, src, nil),
		__th_2,
	)
}

// Open an AIR-L basic block with empty instructions, explicit parameters, and attributes.
func xaAirH2lOpenBlk(bname any, bparams any, battrs any, st any) any {
	return xaAirH2lStSetBlk(st, bname, bparams, nil, battrs)
}

// Append a pre-constructed AIR-L instruction to the currently open block.
func xaAirH2lEmitInst(ins any, st any) any {
	return xaAirH2lStPushInst(st, ins)
}

// Record a raw block in lowering order, unpacking the shared header only once.
func xaAirH2lCloseBlk(term any, st any) any {
	hdr := alVecRef(st, 4)
	insts := reverse(xaAirH2lStInsts(st))
	fblk := func() any { if (hdr == nil) { return []any{nil, nil, insts, term, nil} }; return []any{alVecRef(hdr, 0), alVecRef(hdr, 1), insts, term, alVecRef(hdr, 2)} }()
	return xaAirH2lStAddFblk(st, fblk)
}

// Emit an AIR-L instruction carrying the current source location and empty fact list.
func xaAirH2lEmit(dsts any, op any, args any, attrs any, st any) any {
	return xaAirH2lEmitInst(xaAirMkInst(dsts, op, args, nil, xaAirH2lStSrc(st), attrs), st)
}

// Emit an AIR-L instruction preserving explicit type/aliasing facts and attributes.
func xaAirH2lEmitFacts(dsts any, op any, args any, facts any, attrs any, st any) any {
	return xaAirH2lEmitInst(xaAirMkInst(dsts, op, args, facts, xaAirH2lStSrc(st), attrs), st)
}

// Emit a single-destination AIR-L instruction writing into an already-named SSA variable.
func xaAirH2lEmitDst(dname any, ty any, op any, args any, attrs any, st any) any {
	return xaAirH2lEmit([]any{[]any{dname, ty}}, op, args, attrs, st)
}

// Emit a single-destination AIR-L instruction into a fresh `l_*` SSA variable with no attributes.
func xaAirH2lEmitFresh(ty any, op any, args any, st any) any {
	vr := xaAirLFreshValLoop("l_", xaAirH2lStVid(st), xaAirH2lStUvals(st))
	vn := alHead(vr)
	ins := xaAirMkInst([]any{[]any{vn, ty}}, op, args, nil, xaAirH2lStSrc(st), nil)
	return alCons(vn, xaAirH2lStSetVidInst(st, alTail(vr), ins))
}

// Emit a single-destination AIR-L instruction into a fresh `l_*` SSA variable with explicit attributes.
func xaAirH2lEmitFreshAttrs(ty any, op any, args any, attrs any, st any) any {
	vr := xaAirLFreshValLoop("l_", xaAirH2lStVid(st), xaAirH2lStUvals(st))
	vn := alHead(vr)
	ins := xaAirMkInst([]any{[]any{vn, ty}}, op, args, nil, xaAirH2lStSrc(st), attrs)
	return alCons(vn, xaAirH2lStSetVidInst(st, alTail(vr), ins))
}

// Construct an unconditional AIR-L `jump` terminator forwarding SSA variable arguments.
func xaAirH2lJumpTerm(target any, argVars any, src any) any {
	return xaAirMkTerm(
		"jump",
		[]any{[]any{alSym("blk-ref"), target, xaAirLMapVars(argVars, nil)}},
		src,
		nil,
	)
}

// Construct a conditional AIR-L `br` terminator forwarding branch arguments to both target blocks.
func xaAirH2lBrTerm(condV any, tBlk any, tArgs any, fBlk any, fArgs any, src any) any {
	return xaAirMkTerm(
		"br",
		[]any{
			[]any{alSym("var"), condV},
			[]any{alSym("blk-ref"), tBlk, xaAirLMapVars(tArgs, nil)},
			[]any{alSym("blk-ref"), fBlk, xaAirLMapVars(fArgs, nil)},
		},
		src,
		nil,
	)
}

// Emit a standalone cold basic block terminating immediately with `(trap <kind>)`.
func xaAirH2lEmitTrapBlk(bname any, trapKind any, src any, st any) any {
	__th_1 := st
	__th_2 := xaAirH2lOpenBlk(bname, nil, []any{"cold"}, __th_1)
	return xaAirH2lCloseBlk(
		xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), trapKind}}, src, nil),
		__th_2,
	)
}

// Fact / kind helpers for H->L
// Map each module data label to its runtime kind string (`string`, `f64`, `vec`, `pair`, `bigint`); a string
// payload of at most 32 bytes is also kept under "$s:<label>" for `xa-air-h2l-short-str-const`.
func xaAirH2lBuildDataKinds(data any, acc any) any {
	if (data == nil) {
		return acc
	} else {
		d := alHead(data)
		return xaAirH2lBuildDataKinds(
			alTail(data),
			func() any {
				if (pairp(d) && pairp(alTail(d)) && stringp(nth(0, d))) {
					acc1 := xaSbPut(nth(0, d), alStr(nth(1, d)), acc)
					if (alEqual(alStr(nth(1, d)), "string") &&
						pairp(alTail(alTail(d))) &&
						stringp(nth(2, d)) &&
						(alLen(nth(2, d)) <= 32)) {
						return xaSbPut(alCat("$s:", nth(0, d)), nth(2, d), acc1)
					} else {
						return acc1
					}
				} else {
					return acc
				}
			}(),
		)
	}
}

// Extract the first recognized runtime kind name from an AIR fact list (`"pair"`, `("kind" "pair")`, or the
// fixnum fact `"fix"`, which maps to kind "fix").
func xaAirH2lExtractFactKind(facts any) any {
	if (facts == nil) {
		return nil
	} else {
		f := alHead(facts)
		if stringp(f) {
			if (alEqual(f, "fix") || (!(xaAirKindInfo(f) == nil))) {
				return f
			} else {
				return xaAirH2lExtractFactKind(alTail(facts))
			}
		} else if (pairp(f) && alEqual(alStr(alHead(f)), "kind") && pairp(alTail(f))) {
			return alStr(nth(1, f))
		} else {
			return xaAirH2lExtractFactKind(alTail(facts))
		}
	}
}

// Check whether a variable operand is recorded as having `target-kind` in the function's kind map.
func xaAirH2lOpIsKindP(origOp any, kindMap any, targetKind any) any {
	return (alEq(xaAirVOpTag(origOp), alSym("var")) &&
		alEqual(xaSbGetVal(xaAirVOpArg1(origOp), kindMap), targetKind))
}

// Normalize short kind aliases (`str`/`sym`/`clo`/`struct`) before kind-disjointness checks.
func xaAirH2lNormKind(k any) any {
	if alEqual(k, "str") {
		return "string"
	} else if alEqual(k, "sym") {
		return "symbol"
	} else if alEqual(k, "clo") {
		return "closure"
	} else if alEqual(k, "struct") {
		return "vec"
	} else {
		return k
	}
}

// Return the known static kind string of a variable operand from `kind-map` or the verifier fact chain, else nil.
func xaAirH2lOpKnownKind(op any, kindMap any, valtbl any, blocks any) any {
	if (!(alEq(xaAirVOpTag(op), alSym("var")))) {
		return nil
	} else {
		vn := xaAirVOpArg1(op)
		km := xaSbGetVal(vn, kindMap)
		if stringp(km) {
			return km
		} else if ((valtbl == nil) || (blocks == nil)) {
			return nil
		} else {
			kf := xaAirVChainGetFactLoop(vn, "kind", valtbl, blocks, map[any]any{}, 0)
			if (kf == nil) {
				return nil
			} else {
				return alStr(alTail(kf))
			}
		}
	}
}

// Test whether a value statically known to have kind `known` (or nil if unknown) can possibly match `target`.
func xaAirH2lKindMayBeP(known any, target any) any {
	if (known == nil) {
		return true
	} else {
		kk := xaAirH2lNormKind(known)
		tk := xaAirH2lNormKind(target)
		if alEqual(kk, tk) {
			return true
		} else if alEqual(tk, "vec") {
			return (alEqual(kk, "raw-f64-struct") || alEqual(kk, "raw-i64-struct"))
		} else if (alEqual(tk, "raw-f64-struct") || alEqual(tk, "raw-i64-struct")) {
			return alEqual(kk, "vec")
		} else if alEqual(tk, "pair") {
			return alEqual(kk, "list")
		} else if alEqual(tk, "nil") {
			return alEqual(kk, "list")
		} else if alEqual(tk, "list") {
			return (alEqual(kk, "pair") || alEqual(kk, "nil"))
		} else if alEqual(tk, "number") {
			return (alEqual(kk, "fix") || alEqual(kk, "bigint") || alEqual(kk, "f64"))
		} else if (alEqual(tk, "fix") || alEqual(tk, "bigint") || alEqual(tk, "f64")) {
			return alEqual(kk, "number")
		} else {
			return nil
		}
	}
}

// Test whether `op` can possibly have runtime kind `target`, avoiding dead tagged loads on conflicting `(kind ...)` facts.
func xaAirH2lOpMayBeKindP(op any, kindMap any, valtbl any, blocks any, target any) any {
	return xaAirH2lKindMayBeP(xaAirH2lOpKnownKind(op, kindMap, valtbl, blocks), target)
}

// Infer the static runtime kind produced by an AIR-H instruction from its facts, opcode, constant
// payload, or runtime callee.
func xaAirH2lInstKind(op any, args any, facts any, kindMap any, dataMap any) any {
	fk := xaAirH2lExtractFactKind(facts)
	if (!(fk == nil)) {
		return fk
	} else if alEqual(op, "h.const") {
		if (args == nil) {
			return nil
		} else {
			tg := xaAirVOpTag(alHead(args))
			if alEq(tg, alSym("imm-i")) {
				return "fix"
			} else if alEq(tg, alSym("imm-nil")) {
				return "nil"
			} else if alEq(tg, alSym("imm-sym")) {
				return "symbol"
			} else if alEq(tg, alSym("imm-str")) {
				return "string"
			} else if alEq(tg, alSym("imm-data")) {
				return xaSbGetVal(alStr(xaAirVOpArg1(alHead(args))), dataMap)
			} else {
				return nil
			}
		}
	} else if alEqual(op, "l.fix.word") {
		return "fix"
	} else if alTruthy(stringEqAt(op, 0, "l.")) {
		return nil
	} else if alEqual(op, "h.refine") {
		f1 := func() any { if pairp(alTail(args)) { return xaAirVOpArg1(nth(1, args)) }; return nil }()
		rk := func() any { if (f1 == nil) { return nil }; return xaAirH2lExtractFactKind([]any{f1}) }()
		if (!(rk == nil)) {
			return rk
		} else if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
			return xaSbGetVal(xaAirVOpArg1(alHead(args)), kindMap)
		} else {
			return nil
		}
	} else if alEqual(op, "h.check") {
		if pairp(args) {
			return alStr(xaAirVOpArg1(alHead(args)))
		} else {
			return nil
		}
	} else if alEqual(op, "h.cons") {
		return "pair"
	} else if alEqual(op, "h.vec.new") {
		return "vec"
	} else if alEqual(op, "h.f64.box") {
		return "f64"
	} else if (alEqual(op, "h.map.put") || alEqual(op, "h.map.put.reuse")) {
		return "map"
	} else if ((alTruthy(stringEqAt(op, 0, "h.fx.")) &&
			((!(xaAirH2lFxBinLOp(op) == nil)) ||
				alEqual(op, "h.fx.mul") ||
				alEqual(op, "h.fx.shl") ||
				alEqual(op, "h.fx.shr") ||
				alEqual(op, "h.fx.div") ||
				alEqual(op, "h.fx.mod"))) ||
		alEqual(op, "h.vec.len") ||
		alEqual(op, "h.str.len") ||
		alEqual(op, "h.str.byte")) {
		return "fix"
	} else if alEqual(op, "call.rt") {
		rtn := func() any { if (pairp(args) && alEq(xaAirVOpTag(nth(0, args)), alSym("imm-sym"))) { return alStr(xaAirVOpArg1(nth(0, args))) }; return nil }()
		if (alEqual(rtn, "rt_b_f64_add") ||
			alEqual(rtn, "rt_b_f64_sub") ||
			alEqual(rtn, "rt_b_f64_mul") ||
			alEqual(rtn, "rt_b_f64_div") ||
			alEqual(rtn, "rt_b_f64_sqrt") ||
			alEqual(rtn, "rt_b_f64")) {
			return "f64"
		} else if (alEqual(rtn, "rt_b_make_map") ||
			alEqual(rtn, "rt_b_map_put") ||
			alEqual(rtn, "rt_fbip_map_put") ||
			alEqual(rtn, "rt_b_map_from_pairs") ||
			alEqual(rtn, "rt_b_map_merge") ||
			alEqual(rtn, "rt_b_map_del")) {
			return "map"
		} else if (alEqual(rtn, "rt_b_sym") ||
			alEqual(rtn, "rt_b_string_to_symbol") ||
			alEqual(rtn, "rt_str_range_to_sym")) {
			return "symbol"
		} else if (alEqual(rtn, "rt_b_f64_to_str") ||
			alEqual(rtn, "rt_b_str") ||
			alEqual(rtn, "rt_str_append2") ||
			alEqual(rtn, "rt_b_string_append") ||
			alEqual(rtn, "rt_b_number_to_string") ||
			alEqual(rtn, "rt_b_symbol_to_string") ||
			alEqual(rtn, "rt_b_mmap_file") ||
			alEqual(rtn, "rt_b_read_file") ||
			alEqual(rtn, "rt_b_bytes_concat") ||
			alEqual(rtn, "rt_b_strbuf_to_str")) {
			return "string"
		} else if (alEqual(rtn, "rt_b_vec") || alEqual(rtn, "rt_b_vec_set") || alEqual(rtn, "rt_fbip_vec_set")) {
			return "vec"
		} else if (alEqual(rtn, "rt_b_f64_vec_ref") ||
			(alEqual(rtn, "rt_b_at") &&
				(xaListLen(args) == 3) &&
				alTruthy(xaAirH2lOpIsKindP(nth(1, args), kindMap, "f64-vec")))) {
			return "f64"
		} else if alEqual(rtn, "rt_b_future") {
			return "future"
		} else if (alEqual(rtn, "rt_b_len") ||
			alEqual(rtn, "rt_b_length") ||
			alEqual(rtn, "rt_b_i64_vec_len") ||
			alEqual(rtn, "rt_b_f64_vec_len") ||
			alEqual(rtn, "rt_b_vec_len") ||
			alEqual(rtn, "rt_b_string_length") ||
			alEqual(rtn, "rt_b_bytes_skip_ws") ||
			alEqual(rtn, "rt_b_bytes_scan_atom") ||
			alEqual(rtn, "rt_b_bytes_find_byte") ||
			alEqual(rtn, "rt_b_bytes_u32_at") ||
			alEqual(rtn, "rt_b_bytes_find_byte_in") ||
			alEqual(rtn, "rt_b_bytes_find_json_special") ||
			alEqual(rtn, "rt_b_bytes_skip_json_ws") ||
			alEqual(rtn, "rt_b_strbuf_len")) {
			return "fix"
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when an `h.refine` re-proves a heap kind contradicting the static kind its input already carries, so
// collapsing the refinement into that input would strip the justification a guarded header or field read at a
// negative offset needs to pass `xa-air-verify-mod` on the AIR-L module. Such a refinement is lowered as a
// real AIR-L instruction (both backend kits emit it as a move) instead of being substituted away.
func xaAirH2lRefineNarrowsP(args any, kindMap any) any {
	if ((!pairp(args)) || (!pairp(alTail(args))) || (!(alEq(xaAirVOpTag(alHead(args)), alSym("var"))))) {
		return nil
	} else {
		f1 := xaAirVOpArg1(nth(1, args))
		rk := func() any { if (f1 == nil) { return nil }; return xaAirH2lExtractFactKind([]any{f1}) }()
		pk := xaSbGetVal(xaAirVOpArg1(alHead(args)), kindMap)
		return ((!(rk == nil)) && (!(pk == nil)) && (!(alEqual(rk, pk))))
	}
}

// Seed the kind map from function and block parameter facts, in lowering order.
// local
func xaAirH2lSeedParams(ps any, kindMap any) any {
	if (ps == nil) {
		return kindMap
	} else {
		p := alHead(ps)
		pk := xaAirH2lExtractFactKind(nth(2, p))
		return xaAirH2lSeedParams(
			alTail(ps),
			func() any { if (pk == nil) { return kindMap }; return alPut(kindMap, alHead(p), pk) }(),
		)
	}
}

// Keep function-signature names reserved even in parsed AIR where only block parameters are indexed.
// local
func xaAirH2lReserveParams(ps any, used any) any {
	if (ps == nil) {
		return used
	} else {
		name := alHead(alHead(ps))
		return xaAirH2lReserveParams(
			alTail(ps),
			func() any { if alHas(used, name) { return used }; return xaSbPut(name, true, used) }(),
		)
	}
}

// Shortlist box producers before edge kind propagation. An immediate runtime callee cannot change under SSA substitution.
// local
func xaAirH2lF64SiteP(op any, args any) any {
	return alOr(
		alEqual(op, "h.f64.box"),
		func() any {
			return alAnd(
				alEqual(op, "call.rt"),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return alAnd(
								alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")),
								func() any {
									return func() any {
										callee := alStr(xaAirVOpArg1(alHead(args)))
										return alOr(alEqual(callee, "rt_b_at"), func() any { return stringEqAt(callee, 0, "rt_b_f64") })
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// Seed a block's aliases and kinds, and collect only potential box producers and raw unbox definitions.
// Candidate classification waits until edge kinds and vector-read substitutions are complete.
// local
func xaAirH2lSeedInsts(insts any, i any, n any, b any, subst any, kindMap any, sites any, localf any, dataMap any) any {
	if (i >= n) {
		return []any{subst, kindMap, sites, localf}
	} else {
		ins := alVecRef(insts, i)
		dsts := xaAirInstDsts(ins)
		if ((dsts == nil) || (!(alTail(dsts) == nil))) {
			return xaAirH2lSeedInsts(insts, alWrap((i + 1)), n, b, subst, kindMap, sites, localf, dataMap)
		} else {
			dnm := alHead(alHead(dsts))
			op0 := xaAirInstOp(ins)
			op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
			args := xaAirInstArgs(ins)
			ns := func() any {
				if (alEqual(op, "h.refine") && pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
					if alTruthy(xaAirH2lRefineNarrowsP(args, kindMap)) {
						return subst
					} else {
						return alPut(subst, dnm, xaAirVOpArg1(alHead(args)))
					}
				} else if (alEqual(op, "h.check") && pairp(alTail(args)) && alEq(xaAirVOpTag(nth(1, args)), alSym("var"))) {
					return alPut(subst, dnm, xaAirVOpArg1(nth(1, args)))
				} else {
					return subst
				}
			}()
			ik := xaAirH2lInstKind(op, args, xaAirInstFacts(ins), kindMap, dataMap)
			nkm := func() any { if (ik == nil) { return kindMap }; return alPut(kindMap, dnm, ik) }()
			nl := func() any { if alEqual(op, "h.f64.unbox") { return alPut(localf, dnm, b) }; return localf }()
			nsites := func() any { if alTruthy(xaAirH2lF64SiteP(op, args)) { return alCons(alCons(b, ins), sites) }; return sites }()
			return xaAirH2lSeedInsts(insts, alWrap((i + 1)), n, b, ns, nkm, nsites, nl, dataMap)
		}
	}
}

// Seed H-to-L metadata in block order, reusing the AIR function's existing name indices for fresh-name checks.
// local
func xaAirH2lSeedBlks(blocks any, b any, nb any, subst any, kindMap any, sites any, localf any, dataMap any) any {
	if (b >= nb) {
		return []any{subst, kindMap, sites, localf}
	} else {
		blk := alVecRef(blocks, b)
		km := xaAirH2lSeedParams(xaAirBlkParams(blk), kindMap)
		insts := xaAirBlkInsts(blk)
		r := xaAirH2lSeedInsts(insts, 0, alLen(insts), b, subst, km, sites, localf, dataMap)
		return xaAirH2lSeedBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			alHead(r),
			nth(1, r),
			nth(2, r),
			nth(3, r),
			dataMap,
		)
	}
}

// Propagate known kinds (fixnum immediates or typed variables) from a single predecessor's branch
// arguments to target block parameters.
func xaAirH2lPropParamKinds(params any, args any, kindMap any) any {
	if ((params == nil) || (args == nil)) {
		return kindMap
	} else {
		pnm := nth(0, alHead(params))
		a := alHead(args)
		ak := func() any {
			if alEq(xaAirVOpTag(a), alSym("imm-i")) {
				return "fix"
			} else if alEq(xaAirVOpTag(a), alSym("var")) {
				return xaSbGetVal(xaAirVOpArg1(a), kindMap)
			} else {
				return nil
			}
		}()
		nkm := func() any { if ((!(ak == nil)) && (xaSbHasP(pnm, kindMap) == nil)) { return xaSbPut(pnm, ak, kindMap) }; return kindMap }()
		return xaAirH2lPropParamKinds(alTail(params), alTail(args), nkm)
	}
}

// Propagate kinds along a non-handler block's only forward edge. Instruction-level targets may have extra edges.
// local
func xaAirH2lPropSinglePred(blocks any, b any, nb any, emap any, irefs any, kindMap any) any {
	if (b >= nb) {
		return kindMap
	} else {
		blk := alVecRef(blocks, b)
		ps := xaAirBlkParams(blk)
		bname := xaAirBlkName(blk)
		edges := func() any { if pairp(ps) { return alGet(emap, bname) }; return nil }()
		edge := func() any { if (pairp(edges) && (alTail(edges) == nil)) { return alHead(edges) }; return nil }()
		nkm := func() any {
			if (pairp(edge) &&
				(alHead(edge) < b) &&
				(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) &&
				(!(alHas(irefs, bname))) &&
				(xaListLen(ps) == xaListLen(alTail(edge)))) {
				return xaAirH2lPropParamKinds(ps, alTail(edge), kindMap)
			} else {
				return kindMap
			}
		}()
		return xaAirH2lPropSinglePred(blocks, alWrap((b + 1)), nb, emap, irefs, nkm)
	}
}

// Record terminator edges as target -> list of (source index . arguments), including repeated switch targets.
// local
func xaAirH2lRecEdgeArgs(ops any, b any, emap any) any {
	if (ops == nil) {
		return emap
	} else {
		opnd := alHead(ops)
		if alEq(xaAirVOpTag(opnd), alSym("blk-ref")) {
			tname := nth(1, opnd)
			return xaAirH2lRecEdgeArgs(
				alTail(ops),
				b,
				alPut(emap, tname, alCons(alCons(b, nth(2, opnd)), alGet(emap, tname))),
			)
		} else if (pairp(opnd) && alEq(alHead(opnd), alSym("sw-arm"))) {
			return xaAirH2lRecEdgeArgs(alCons(nth(2, opnd), alTail(ops)), b, emap)
		} else {
			return xaAirH2lRecEdgeArgs(alTail(ops), b, emap)
		}
	}
}

// Add the blocks named by blk-ref operands (bare or inside sw-arm groups) of one non-terminator instruction (catch
// handlers, h.case arms) to `acc`.
func xaAirH2lMarkInstBlkrefs(ops any, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		o := alHead(ops)
		tag := func() any { if pairp(o) { return alHead(o) }; return nil }()
		if alEq(tag, alSym("blk-ref")) {
			return xaAirH2lMarkInstBlkrefs(alTail(ops), xaSbPut(alHead(alTail(o)), true, acc))
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirH2lMarkInstBlkrefs(alCons(nth(2, o), alTail(ops)), acc)
		} else {
			return xaAirH2lMarkInstBlkrefs(alTail(ops), acc)
		}
	}
}

// Collect instruction-level edges, region barriers and vector-shape eligibility in one walk.
// Once an instruction names a block or opens/closes a region, vector analysis is disabled.
// local
func xaAirH2lScanInstMeta(insts any, i any, n any, subst any, valtbl any, blocks any, irefs any, region any, cls any) any {
	if (i >= n) {
		return []any{irefs, region, cls}
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		args := xaAirInstArgs(ins)
		nextRefs := xaAirH2lMarkInstBlkrefs(args, irefs)
		nextRegion := alOr(
			region,
			func() any {
				return (alEqual(op, "h.arena.enter") ||
					alEqual(op, "h.arena.exit") ||
					alEqual(op, "h.catch.enter") ||
					alEqual(op, "h.catch.exit"))
			},
		)
		nextCls := func() any {
			if (alTruthy(nextRegion) || (!(nextRefs == nil))) {
				return alSym("none")
			} else if alEq(cls, alSym("fbip")) {
				return cls
			} else if alTruthy(xaAirH2lVsFbipP(op, args)) {
				return alSym("fbip")
			} else if (alEq(cls, alSym("none")) && (!(xaAirH2lVsDesc(op, ins, subst, valtbl, blocks) == nil))) {
				return alSym("ok")
			} else {
				return cls
			}
		}()
		return xaAirH2lScanInstMeta(
			insts,
			alWrap((i + 1)),
			n,
			subst,
			valtbl,
			blocks,
			nextRefs,
			nextRegion,
			nextCls,
		)
	}
}

// Compute ((terminator edges . instruction edges) region? vector-class) for one AIR-H function.
// local
func xaAirH2lScanMeta(blocks any, b any, nb any, subst any, valtbl any, emap any, irefs any, region any, cls any) any {
	if (b >= nb) {
		return []any{
			alCons(emap, func() any { if (irefs == nil) { return map[any]any{} }; return irefs }()),
			region,
			cls,
		}
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		insts := xaAirBlkInsts(blk)
		nemap := func() any { if (term == nil) { return emap }; return xaAirH2lRecEdgeArgs(xaAirTermArgs(term), b, emap) }()
		meta := xaAirH2lScanInstMeta(
			insts,
			0,
			alLen(insts),
			subst,
			valtbl,
			blocks,
			irefs,
			alOr(region, func() any { return xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler") }),
			cls,
		)
		return xaAirH2lScanMeta(
			blocks,
			alWrap((b + 1)),
			nb,
			subst,
			valtbl,
			nemap,
			alHead(meta),
			nth(1, meta),
			nth(2, meta),
		)
	}
}

// True iff every recorded edge passes exactly np arguments.
func xaAirH2lMpEdgesArityP(edges any, np any) any {
	if (edges == nil) {
		return true
	} else if (xaListLen(alTail(alHead(edges))) == np) {
		return xaAirH2lMpEdgesArityP(alTail(edges), np)
	} else {
		return nil
	}
}

// Param blocks eligible for edge-based kind inference: (bname params edges) for each non-entry, non-handler block
// that no instruction operand names and whose recorded edges all pass one argument per param.
func xaAirH2lMpCands(blocks any, b any, nb any, emap any, irefs any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		ps := xaAirBlkParams(blk)
		edges := xaSbGetVal(bname, emap)
		ok := alAnd(
			pairp(ps),
			func() any {
				return alAnd(
					pairp(edges),
					func() any {
						return alAnd(
							(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))),
							func() any {
								return alAnd(
									(xaSbGetVal(bname, irefs) == nil),
									func() any {
										return xaAirH2lMpEdgesArityP(edges, xaListLen(ps))
									},
								)
							},
						)
					},
				)
			},
		)
		return xaAirH2lMpCands(
			blocks,
			alWrap((b + 1)),
			nb,
			emap,
			irefs,
			func() any { if alTruthy(ok) { return alCons([]any{bname, ps, edges}, acc) }; return acc }(),
		)
	}
}

// Add the val-typed params of one candidate block that have no kind yet to the candidate set.
func xaAirH2lMpCsetParams(ps any, kindMap any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		pnm := nth(0, alHead(ps))
		return xaAirH2lMpCsetParams(
			alTail(ps),
			kindMap,
			func() any { if (alTruthy(xaSbHasP(pnm, kindMap)) || (!(alEqual(alStr(nth(1, alHead(ps))), "val")))) { return acc }; return xaSbPut(pnm, true, acc) }(),
		)
	}
}

// Set of all not-yet-kinded params of the candidate blocks.
func xaAirH2lMpCset(cands any, kindMap any, acc any) any {
	if (cands == nil) {
		return acc
	} else {
		return xaAirH2lMpCset(
			alTail(cands),
			kindMap,
			xaAirH2lMpCsetParams(nth(1, alHead(cands)), kindMap, acc),
		)
	}
}

// Canonical name of a kind that edge-based param inference propagates (fixnums, the list family, the vector family,
// strings, symbols, maps and typed vectors; the `str`/`sym` kind aliases of `h.check` canonicalize), else nil. Boxed
// `f64` stays out: an `f64` param kind selects the unboxed-loop rewrite.
func xaAirH2lMpKind(k any) any {
	if alEqual(k, "str") {
		return "string"
	} else if alEqual(k, "sym") {
		return "symbol"
	} else if (alEqual(k, "fix") ||
		alEqual(k, "pair") ||
		alEqual(k, "nil") ||
		alEqual(k, "list") ||
		alEqual(k, "vec") ||
		alEqual(k, "struct") ||
		alEqual(k, "raw-f64-struct") ||
		alEqual(k, "raw-i64-struct") ||
		alEqual(k, "string") ||
		alEqual(k, "symbol") ||
		alEqual(k, "map") ||
		alEqual(k, "future") ||
		alEqual(k, "i64-vec") ||
		alEqual(k, "f64-vec") ||
		alEqual(k, "f32-vec") ||
		alEqual(k, "i32-vec") ||
		alEqual(k, "u8-vec")) {
		return k
	} else {
		return nil
	}
}

// True for the members of the list family (`pair`, `nil`, `list`).
func xaAirH2lMpListFamP(k any) any {
	return (alEqual(k, "pair") || alEqual(k, "nil") || alEqual(k, "list"))
}

// True for the members of the vector family (every one a tag-5 object with subtag 104, 120 or 152).
func xaAirH2lMpVecFamP(k any) any {
	return (alEqual(k, "vec") ||
		alEqual(k, "struct") ||
		alEqual(k, "raw-f64-struct") ||
		alEqual(k, "raw-i64-struct"))
}

// Kind of one edge argument under the current assumption: a propagated kind (`xa-air-h2l-mp-kind`; fixnum literals
// count as "fix"), 'top (undecided candidate param) or 'none.
func xaAirH2lMpArgKind(a any, kindMap any, cset any, pk any) any {
	tg := xaAirVOpTag(a)
	if alEq(tg, alSym("imm-i")) {
		if alTruthy(xaAirLFixnumFits(xaAirVOpArg1(a))) {
			return "fix"
		} else {
			return alSym("none")
		}
	} else if alEq(tg, alSym("imm-nil")) {
		return "nil"
	} else if alEq(tg, alSym("var")) {
		vn := xaAirVOpArg1(a)
		k := xaSbGetVal(vn, kindMap)
		if (!(k == nil)) {
			ck := xaAirH2lMpKind(k)
			if (ck == nil) {
				return alSym("none")
			} else {
				return ck
			}
		} else if alTruthy(xaSbHasP(vn, pk)) {
			return xaSbGetVal(vn, pk)
		} else if alTruthy(xaSbHasP(vn, cset)) {
			return alSym("top")
		} else {
			return alSym("none")
		}
	} else {
		return alSym("none")
	}
}

// Lattice join of edge kinds: 'top is the identity, 'none absorbs, equal kinds stay, two members of the list or vector
// family widen to `list` or `vec`, and any other pair is 'none.
func xaAirH2lMpMeet(acc any, k any) any {
	if alEq(k, alSym("top")) {
		return acc
	} else if alEq(acc, alSym("top")) {
		return k
	} else if (alEq(acc, alSym("none")) || alEq(k, alSym("none"))) {
		return alSym("none")
	} else if alEqual(acc, k) {
		return acc
	} else if (alTruthy(xaAirH2lMpListFamP(acc)) && alTruthy(xaAirH2lMpListFamP(k))) {
		return "list"
	} else if (alTruthy(xaAirH2lMpVecFamP(acc)) && alTruthy(xaAirH2lMpVecFamP(k))) {
		return "vec"
	} else {
		return alSym("none")
	}
}

// Meet of argument j over every edge.
func xaAirH2lMpEdgesMeet(edges any, j any, kindMap any, cset any, pk any, acc any) any {
	if ((edges == nil) || alEq(acc, alSym("none"))) {
		return acc
	} else {
		return xaAirH2lMpEdgesMeet(
			alTail(edges),
			j,
			kindMap,
			cset,
			pk,
			xaAirH2lMpMeet(acc, xaAirH2lMpArgKind(nth(j, alTail(alHead(edges))), kindMap, cset, pk)),
		)
	}
}

// Re-evaluate the candidate params of one block; returns (pk . changed). States only descend (top -> kind -> family
// kind -> none).
func xaAirH2lMpUpdateParams(ps any, j any, edges any, kindMap any, cset any, pk any, changed any) any {
	if (ps == nil) {
		return alCons(pk, changed)
	} else {
		pnm := nth(0, alHead(ps))
		if (!(alTruthy(xaSbHasP(pnm, cset)))) {
			return xaAirH2lMpUpdateParams(alTail(ps), alWrap((j + 1)), edges, kindMap, cset, pk, changed)
		} else {
			cur := func() any { if alTruthy(xaSbHasP(pnm, pk)) { return xaSbGetVal(pnm, pk) }; return alSym("top") }()
			nk := xaAirH2lMpEdgesMeet(edges, j, kindMap, cset, pk, alSym("top"))
			if (alEq(nk, alSym("top")) || alEqual(nk, cur)) {
				return xaAirH2lMpUpdateParams(alTail(ps), alWrap((j + 1)), edges, kindMap, cset, pk, changed)
			} else {
				return xaAirH2lMpUpdateParams(
					alTail(ps),
					alWrap((j + 1)),
					edges,
					kindMap,
					cset,
					xaSbPut(pnm, nk, pk),
					true,
				)
			}
		}
	}
}

// One pass over all candidate blocks; returns (pk . changed).
func xaAirH2lMpPass(cands any, kindMap any, cset any, pk any, changed any) any {
	if (cands == nil) {
		return alCons(pk, changed)
	} else {
		c := alHead(cands)
		r := xaAirH2lMpUpdateParams(nth(1, c), 0, nth(2, c), kindMap, cset, pk, changed)
		return xaAirH2lMpPass(alTail(cands), kindMap, cset, alHead(r), alTail(r))
	}
}

// Iterate passes to the greatest fixpoint; a run that has not converged within `iters` passes infers nothing.
func xaAirH2lMpFix(cands any, kindMap any, cset any, pk any, iters any) any {
	r := xaAirH2lMpPass(cands, kindMap, cset, pk, nil)
	if (alTail(r) == nil) {
		return alHead(r)
	} else if (iters <= 0) {
		return map[any]any{}
	} else {
		return xaAirH2lMpFix(cands, kindMap, cset, alHead(r), alWrap((iters - 1)))
	}
}

// Copy the params that settled on a concrete kind into the kind map.
func xaAirH2lMpMerge(ks any, pk any, kindMap any) any {
	if (ks == nil) {
		return kindMap
	} else {
		k := xaSbGetVal(alHead(ks), pk)
		return xaAirH2lMpMerge(
			alTail(ks),
			pk,
			func() any { if stringp(k) { return xaSbPut(alHead(ks), k, kindMap) }; return kindMap }(),
		)
	}
}

// Edge-based kinds for params of multi-predecessor blocks (loop headers, joins): a param gets the join of the kinds
// every incoming terminator edge passes, with params passed around a cycle optimistically assumed to agree until some
// edge disagrees (`sc` is the edge pair from xa-air-h2l-scan-meta). Lets h2l drop tag checks on loop-carried typed counters,
// accumulators and lists (a `list` param tested non-nil is a pair).
func xaAirH2lPropMultiPred(blocks any, nb any, sc any, kindMap any) any {
	cands := xaAirH2lMpCands(blocks, 1, nb, alHead(sc), alTail(sc), nil)
	cset := xaAirH2lMpCset(cands, kindMap, map[any]any{})
	if (alLen(cset) == 0) {
		return kindMap
	} else {
		pk := xaAirH2lMpFix(cands, kindMap, cset, map[any]any{}, alWrap((alWrap((3 * alLen(cset))) + 3)))
		return xaAirH2lMpMerge(mapKeys(pk), pk, kindMap)
	}
}

// Chase the `h.refine`/`h.check` substitution map up to 64 hops to find the underlying SSA value name.
func xaAirH2lResolveVar(vn any, subst any, steps any) any {
	if (steps >= 64) {
		return vn
	} else {
		nv := xaSbGetVal(vn, subst)
		if (nv == nil) {
			return vn
		} else {
			return xaAirH2lResolveVar(nv, subst, alWrap((steps + 1)))
		}
	}
}

// Rewrite SSA variable arguments inside a `blk-ref` operand through the substitution map.
func xaAirH2lSubstBlkref(opnd any, subst any) any {
	if (pairp(opnd) && alEq(alHead(opnd), alSym("blk-ref"))) {
		args := nth(2, opnd)
		next := xaAirH2lSubstOps(args, subst)
		if alEq(args, next) {
			return opnd
		} else {
			return []any{alSym("blk-ref"), nth(1, opnd), next}
		}
	} else {
		return opnd
	}
}

// Rewrite a single AIR operand, keeping the original record when an alias does not change it.
func xaAirH2lSubstOp(opnd any, subst any) any {
	if (!pairp(opnd)) {
		return opnd
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("var")) {
			v := alHead(alTail(opnd))
			root := xaAirH2lResolveVar(v, subst, 0)
			if alEq(v, root) {
				return opnd
			} else {
				return []any{alSym("var"), root}
			}
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAirH2lSubstBlkref(opnd, subst)
		} else if alEq(tag, alSym("sw-arm")) {
			ref := nth(2, opnd)
			next := xaAirH2lSubstBlkref(ref, subst)
			if alEq(ref, next) {
				return opnd
			} else {
				return []any{alSym("sw-arm"), nth(1, opnd), next}
			}
		} else {
			return opnd
		}
	}
}

// Copy the checked prefix only after finding a changed operand.
// local
func xaAirH2lSubstPrefix(ops any, stop any, acc any) any {
	if alEq(ops, stop) {
		return acc
	} else {
		return xaAirH2lSubstPrefix(alTail(ops), stop, alCons(alHead(ops), acc))
	}
}

// Rewrite the suffix once the first alias is found.
// local
func xaAirH2lSubstTail(ops any, subst any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		return xaAirH2lSubstTail(alTail(ops), subst, alCons(xaAirH2lSubstOp(alHead(ops), subst), acc))
	}
}

// Find the first changed operand, returning the input list without allocation if nothing changes.
// local
func xaAirH2lSubstScan(ops any, orig any, subst any) any {
	if (ops == nil) {
		return orig
	} else {
		next := xaAirH2lSubstOp(alHead(ops), subst)
		if alEq(next, alHead(ops)) {
			return xaAirH2lSubstScan(alTail(ops), orig, subst)
		} else {
			return xaAirH2lSubstTail(alTail(ops), subst, alCons(next, xaAirH2lSubstPrefix(orig, ops, nil)))
		}
	}
}

// Reuse the original operand list unless the refine/check map actually rewrites it.
func xaAirH2lSubstOps(ops any, subst any) any {
	if ((ops == nil) || (alLen(subst) == 0)) {
		return ops
	} else {
		return xaAirH2lSubstScan(ops, ops, subst)
	}
}

// Kind classification for h.is / h.check
// Classify an AIR kind name into its low-level representation test: exact word (`nil`), 3-bit low tag,
// heap header subtag list, `list`, or `number`.
func xaAirH2lKindSpec(k any) any {
	if alEqual(k, "nil") {
		return alCons(alSym("word"), 7)
	} else if alEqual(k, "fix") {
		return alCons(alSym("tag"), 0)
	} else if alEqual(k, "pair") {
		return alCons(alSym("tag"), 1)
	} else if (alEqual(k, "string") || alEqual(k, "str")) {
		return alCons(alSym("tag"), 2)
	} else if (alEqual(k, "symbol") || alEqual(k, "sym")) {
		return alCons(alSym("tag"), 3)
	} else if (alEqual(k, "closure") || alEqual(k, "clo")) {
		return alCons(alSym("tag"), 4)
	} else if alEqual(k, "bigint") {
		return alCons(alSym("tag"), 6)
	} else if alEqual(k, "number") {
		return alCons(alSym("number"), nil)
	} else if alEqual(k, "list") {
		return alCons(alSym("list"), nil)
	} else if alEqual(k, "cell") {
		return alCons(alSym("subtags"), []any{40})
	} else if alEqual(k, "f64-vec") {
		return alCons(alSym("subtags"), []any{56})
	} else if alEqual(k, "pid") {
		return alCons(alSym("subtags"), []any{72})
	} else if alEqual(k, "f32-vec") {
		return alCons(alSym("subtags"), []any{88})
	} else if (alEqual(k, "vec") || alEqual(k, "struct")) {
		return alCons(alSym("subtags"), []any{104, 120, 152})
	} else if alEqual(k, "raw-f64-struct") {
		return alCons(alSym("subtags"), []any{120})
	} else if alEqual(k, "i64-vec") {
		return alCons(alSym("subtags"), []any{136})
	} else if alEqual(k, "raw-i64-struct") {
		return alCons(alSym("subtags"), []any{152})
	} else if alEqual(k, "map") {
		return alCons(alSym("subtags"), []any{168})
	} else if alEqual(k, "future") {
		return alCons(alSym("subtags"), []any{176})
	} else if alEqual(k, "i32-vec") {
		return alCons(alSym("subtags"), []any{184})
	} else if alEqual(k, "slice") {
		return alCons(alSym("subtags"), []any{200})
	} else if alEqual(k, "strbuf") {
		return alCons(alSym("subtags"), []any{208})
	} else if alEqual(k, "f64") {
		return alCons(alSym("subtags"), []any{216})
	} else if alEqual(k, "hnode") {
		return alCons(alSym("subtags"), []any{232})
	} else if alEqual(k, "u8-vec") {
		return alCons(alSym("subtags"), []any{248})
	} else {
		return nil
	}
}

// Refine a value on the edge where its 3-bit pointer tag was just proven to be 5, so the header read at `-5`
// stays inside the window `xa-air-verify-mod` checks even when the value still carries a disjoint static kind
// fact. A union member guard reaches exactly that: `(or f64 str)` tests the `f64` subtag on a value the
// compiler already knows is a string. Non-variable operands carry no facts and pass through unchanged.
func xaAirH2lRefineTag5(xOp any, st any) any {
	if (!(alEq(xaAirVOpTag(xOp), alSym("var")))) {
		return alCons(xOp, st)
	} else {
		rr := xaAirH2lEmitFresh("val", "h.refine", []any{xOp, []any{alSym("imm-fact"), []any{"tag", 5}}}, st)
		return alCons([]any{alSym("var"), alHead(rr)}, alTail(rr))
	}
}

// Emit a short-circuiting chain of `l.eq` branches checking an object's masked header subtag against one
// or more valid subtag codes.
func xaAirH2lEmitSubtagLoop(subv any, subtags any, jblk any, src any, st any) any {
	st1 := alHead(subtags)
	rem := alTail(subtags)
	if (rem == nil) {
		cr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), subv}, []any{alSym("imm-i"), st1}},
			st,
		)
		st2 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(cr)}, src), alTail(cr))
		return st2
	} else {
		cr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), subv}, []any{alSym("imm-i"), st1}},
			st,
		)
		brn := xaAirH2lFreshBlk(alTail(cr))
		nblk := alHead(brn)
		__th_1 := xaAirH2lCloseBlk(
			xaAirH2lBrTerm(alHead(cr), jblk, []any{alHead(cr)}, nblk, nil, src),
			alTail(brn),
		)
		__th_2 := xaAirH2lOpenBlk(nblk, nil, nil, __th_1)
		return xaAirH2lEmitSubtagLoop(subv, rem, jblk, src, __th_2)
	}
}

// Choose the destination `b1` SSA variable name for a multi-block `h.is` join block (reusing `dst-opt`
// or allocating fresh).
func xaAirH2lEmitIsJoinRes(dstOpt any, st any) any {
	if (dstOpt == nil) {
		return xaAirH2lFreshVal(st)
	} else {
		return alCons(dstOpt, st)
	}
}

// Lower an `h.is` / `h.check` runtime kind test into AIR-L low-tag, word, or tag-5 header subtag comparisons.
func xaAirH2lEmitIs(kind any, xOp any, dstOpt any, st any) any {
	spec := xaAirH2lKindSpec(kind)
	known := xaAirH2lOpKnownKind(xOp, xaAirH2lStKmap(st), nil, nil)
	src := xaAirH2lStSrc(st)
	if ((spec == nil) || (!(alTruthy(xaAirH2lKindMayBeP(known, kind))))) {
		if (dstOpt == nil) {
			return xaAirH2lEmitFresh("b1", "l.eq", []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 1}}, st)
		} else {
			return alCons(dstOpt, xaAirH2lEmitDst(
				dstOpt,
				"b1",
				"l.eq",
				[]any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 1}},
				nil,
				st,
			))
		}
	} else if (alEq(alHead(spec), alSym("number")) &&
		(alEqual(known, "fix") ||
			alEqual(known, "bigint") ||
			alEqual(known, "f64") ||
			alEqual(known, "number"))) {
		if (dstOpt == nil) {
			return xaAirH2lEmitFresh("b1", "l.eq", []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}}, st)
		} else {
			return alCons(dstOpt, xaAirH2lEmitDst(
				dstOpt,
				"b1",
				"l.eq",
				[]any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}},
				nil,
				st,
			))
		}
	} else {
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st)
		wv := alHead(wr)
		st1 := alTail(wr)
		if alEq(alHead(spec), alSym("word")) {
			if (dstOpt == nil) {
				return xaAirH2lEmitFresh(
					"b1",
					"l.eq",
					[]any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), alTail(spec)}},
					st1,
				)
			} else {
				return alCons(dstOpt, xaAirH2lEmitDst(
					dstOpt,
					"b1",
					"l.eq",
					[]any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), alTail(spec)}},
					nil,
					st1,
				))
			}
		} else if alEq(alHead(spec), alSym("tag")) {
			tr := xaAirH2lEmitFresh("i64", "l.and", []any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), 7}}, st1)
			tv := alHead(tr)
			st2 := alTail(tr)
			if (dstOpt == nil) {
				return xaAirH2lEmitFresh(
					"b1",
					"l.eq",
					[]any{[]any{alSym("var"), tv}, []any{alSym("imm-i"), alTail(spec)}},
					st2,
				)
			} else {
				return alCons(dstOpt, xaAirH2lEmitDst(
					dstOpt,
					"b1",
					"l.eq",
					[]any{[]any{alSym("var"), tv}, []any{alSym("imm-i"), alTail(spec)}},
					nil,
					st2,
				))
			}
		} else if alEq(alHead(spec), alSym("list")) {
			nr := xaAirH2lEmitFresh("b1", "l.eq", []any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), 7}}, st1)
			isNil := alHead(nr)
			brp := xaAirH2lFreshBlk(alTail(nr))
			pblk := alHead(brp)
			brj := xaAirH2lFreshBlk(alTail(brp))
			jblk := alHead(brj)
			st2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(isNil, jblk, []any{isNil}, pblk, nil, src), alTail(brj))
			st3 := xaAirH2lOpenBlk(pblk, nil, nil, st2)
			tr := xaAirH2lEmitFresh("i64", "l.and", []any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), 7}}, st3)
			pr := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(tr)}, []any{alSym("imm-i"), 1}},
				alTail(tr),
			)
			st4 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(pr)}, src), alTail(pr))
			rr := xaAirH2lEmitIsJoinRes(dstOpt, st4)
			rv := alHead(rr)
			return alCons(rv, xaAirH2lOpenBlk(jblk, []any{[]any{rv, "b1", nil}}, nil, alTail(rr)))
		} else if alEq(alHead(spec), alSym("subtags")) {
			tr := xaAirH2lEmitFresh("i64", "l.and", []any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), 7}}, st1)
			t5r := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(tr)}, []any{alSym("imm-i"), 5}},
				alTail(tr),
			)
			isT5 := alHead(t5r)
			brh := xaAirH2lFreshBlk(alTail(t5r))
			hblk := alHead(brh)
			brj := xaAirH2lFreshBlk(alTail(brh))
			jblk := alHead(brj)
			st2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(isT5, hblk, nil, jblk, []any{isT5}, src), alTail(brj))
			st3 := xaAirH2lOpenBlk(hblk, nil, nil, st2)
			rfr := xaAirH2lRefineTag5(xOp, st3)
			hr := xaAirH2lEmitFresh(
				"i64",
				"l.load",
				[]any{[]any{alSym("imm-type"), "i64"}, alHead(rfr), []any{alSym("imm-i"), -5}},
				alTail(rfr),
			)
			sr := xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(hr)}, []any{alSym("imm-i"), 248}},
				alTail(hr),
			)
			st4 := xaAirH2lEmitSubtagLoop(alHead(sr), alTail(spec), jblk, src, alTail(sr))
			rr := xaAirH2lEmitIsJoinRes(dstOpt, st4)
			rv := alHead(rr)
			return alCons(rv, xaAirH2lOpenBlk(jblk, []any{[]any{rv, "b1", nil}}, nil, alTail(rr)))
		} else {
			tr := xaAirH2lEmitFresh("i64", "l.and", []any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), 7}}, st1)
			tg := alHead(tr)
			fr := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), tg}, []any{alSym("imm-i"), 0}},
				alTail(tr),
			)
			isFix := alHead(fr)
			brb := xaAirH2lFreshBlk(alTail(fr))
			bblk := alHead(brb)
			br5 := xaAirH2lFreshBlk(alTail(brb))
			t5blk := alHead(br5)
			brh := xaAirH2lFreshBlk(alTail(br5))
			hblk := alHead(brh)
			brj := xaAirH2lFreshBlk(alTail(brh))
			jblk := alHead(brj)
			st2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(isFix, jblk, []any{isFix}, bblk, nil, src), alTail(brj))
			st3 := xaAirH2lOpenBlk(bblk, nil, nil, st2)
			bir := xaAirH2lEmitFresh("b1", "l.eq", []any{[]any{alSym("var"), tg}, []any{alSym("imm-i"), 6}}, st3)
			st4 := xaAirH2lCloseBlk(
				xaAirH2lBrTerm(alHead(bir), jblk, []any{alHead(bir)}, t5blk, nil, src),
				alTail(bir),
			)
			st5 := xaAirH2lOpenBlk(t5blk, nil, nil, st4)
			t5r := xaAirH2lEmitFresh("b1", "l.eq", []any{[]any{alSym("var"), tg}, []any{alSym("imm-i"), 5}}, st5)
			st6 := xaAirH2lCloseBlk(
				xaAirH2lBrTerm(alHead(t5r), hblk, nil, jblk, []any{alHead(t5r)}, src),
				alTail(t5r),
			)
			st7 := xaAirH2lOpenBlk(hblk, nil, nil, st6)
			rfr := xaAirH2lRefineTag5(xOp, st7)
			hr := xaAirH2lEmitFresh(
				"i64",
				"l.load",
				[]any{[]any{alSym("imm-type"), "i64"}, alHead(rfr), []any{alSym("imm-i"), -5}},
				alTail(rfr),
			)
			sr := xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(hr)}, []any{alSym("imm-i"), 248}},
				alTail(hr),
			)
			f64r := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(sr)}, []any{alSym("imm-i"), 216}},
				alTail(sr),
			)
			st8 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(f64r)}, src), alTail(f64r))
			rr := xaAirH2lEmitIsJoinRes(dstOpt, st8)
			rv := alHead(rr)
			return alCons(rv, xaAirH2lOpenBlk(jblk, []any{[]any{rv, "b1", nil}}, nil, alTail(rr)))
		}
	}
}

// Constant fixnum, known-fixnum, and power-of-2 helpers
// Resolve an SSA operand back to its compile-time 61-bit fixnum immediate `(t . n)` if defined by
// `h.const`, else nil.
func xaAirH2lConstFixnum(opnd any, valtbl any, blocks any) any {
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return nil
	} else {
		ve := xaAirVValEntry(xaAirVOpArg1(opnd), valtbl)
		if (ve == nil) {
			return nil
		} else {
			defSite := alTail(alTail(alTail(ve)))
			defInst := alTail(defSite)
			op0 := alHead(alTail(defInst))
			if (!(alEqual(func() any { if stringp(op0) { return op0 }; return alStr(op0) }(), "h.const"))) {
				return nil
			} else {
				b := alHead(defSite)
				i := alHead(defInst)
				if ((b >= 0) && (i >= 0)) {
					blk := xaAirVBlkAt(blocks, b)
					inst := xaAirVInstAt(xaAirBlkInsts(blk), i)
					iargs := xaAirInstArgs(inst)
					if (pairp(iargs) && alEq(xaAirVOpTag(alHead(iargs)), alSym("imm-i"))) {
						n := xaAirVOpArg1(alHead(iargs))
						if (numberp(n) && (!f64p(n)) && alTruthy(xaAirLFixnumFits(n))) {
							return alCons(true, n)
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
		}
	}
}

// Check whether an operand is statically known to hold a tagged fixnum via immediate, `fix` fact chain,
// or `h.const`.
func xaAirH2lOpKnownFixP(opnd any, valtbl any, blocks any) any {
	tg := xaAirVOpTag(opnd)
	if alEq(tg, alSym("imm-i")) {
		return xaAirLFixnumFits(xaAirVOpArg1(opnd))
	} else if alEq(tg, alSym("var")) {
		vn := xaAirVOpArg1(opnd)
		return alOr(
			xaAirVChainHasFactLoop(vn, "fix", valtbl, blocks, map[any]any{}, 0),
			func() any {
				return (!(xaAirH2lConstFixnum(opnd, valtbl, blocks) == nil))
			},
		)
	} else {
		return nil
	}
}

// Check whether an SSA operand is directly produced by `h.vec.new` (guaranteeing standard boxed vector
// layout, subtag 104).
func xaAirH2lKnownVecNewP(opnd any, valtbl any) any {
	return alAnd(
		alEq(xaAirVOpTag(opnd), alSym("var")),
		func() any {
			return func() any {
				ve := xaAirVValEntry(xaAirVOpArg1(opnd), valtbl)
				return ((!(ve == nil)) && alEqual(alStr(nth(5, ve)), "h.vec.new"))
			}()
		},
	)
}

// Repeatedly divide by 2 to find the exponent `k` (<= 59) of a power-of-two integer, or return -1.
func xaAirH2lPow2ExpLoop(n any, k int64) int64 {
	if (k > 59) {
		return -1
	} else if (n == 1) {
		return k
	} else if (!(alMod(n, 2) == 0)) {
		return -1
	} else {
		return xaAirH2lPow2ExpLoop(alDiv(n, 2), alWrap((k + 1)))
	}
}

// Return `k >= 1` when `n` is a positive integer power of two (`2^k`), or -1 otherwise.
func xaAirH2lPow2Exp(n any) int64 {
	if ((!numberp(n)) || f64p(n) || (n <= 1)) {
		return -1
	} else {
		return xaAirH2lPow2ExpLoop(n, 0)
	}
}

// Compute `2^k` iteratively for building power-of-two modulo bitmasks.
func xaAirH2lPow2ValLoop(k int64, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xaAirH2lPow2ValLoop(alWrap((k - 1)), (acc * 2))
	}
}

// Extract a tagged fixnum operand's 64-bit bit pattern (folded to `n * 8` when constant, or via `l.val.bits`).
func xaAirH2lFxUnbox(opnd any, cnst any, st any) any {
	if (!(cnst == nil)) {
		return alCons([]any{alSym("imm-i"), (alTail(cnst) * 8)}, st)
	} else {
		r := xaAirH2lEmitFresh("i64", "l.val.bits", []any{opnd}, st)
		return alCons([]any{alSym("var"), alHead(r)}, alTail(r))
	}
}

// Emit the minimal low-3-bit tag-zero check covering only operands not statically proven to be fixnums.
func xaAirH2lFxTagCond(waOp any, wbOp any, aFix any, bFix any, st any) any {
	if (alTruthy(aFix) && alTruthy(bFix)) {
		return alCons(nil, st)
	} else if alTruthy(aFix) {
		andr := xaAirH2lEmitFresh("i64", "l.and", []any{wbOp, []any{alSym("imm-i"), 7}}, st)
		okr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(andr)}, []any{alSym("imm-i"), 0}},
			alTail(andr),
		)
		return alCons(alHead(okr), alTail(okr))
	} else if alTruthy(bFix) {
		andr := xaAirH2lEmitFresh("i64", "l.and", []any{waOp, []any{alSym("imm-i"), 7}}, st)
		okr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(andr)}, []any{alSym("imm-i"), 0}},
			alTail(andr),
		)
		return alCons(alHead(okr), alTail(okr))
	} else {
		orr := xaAirH2lEmitFresh("i64", "l.or", []any{waOp, wbOp}, st)
		andr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(orr)}, []any{alSym("imm-i"), 7}},
			alTail(orr),
		)
		okr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(andr)}, []any{alSym("imm-i"), 0}},
			alTail(andr),
		)
		return alCons(alHead(okr), alTail(okr))
	}
}

// Fixnum guard + op lowering for h.fx.*
// Unbox two `h.fx.*` operands and emit a branch to an `int` type-trap block if either operand lacks a
// static fixnum proof.
func xaAirH2lGuardFx2(aOp any, bOp any, aFix any, bFix any, aConst any, bConst any, st any) any {
	src := xaAirH2lStSrc(st)
	ar := xaAirH2lFxUnbox(aOp, aConst, st)
	waOp := alHead(ar)
	br := xaAirH2lFxUnbox(bOp, bConst, alTail(ar))
	wbOp := alHead(br)
	cr := xaAirH2lFxTagCond(waOp, wbOp, aFix, bFix, alTail(br))
	okV := alHead(cr)
	st1 := alTail(cr)
	if (okV == nil) {
		return []any{waOp, wbOp, st1}
	} else {
		bro := xaAirH2lFreshBlk(st1)
		oblk := alHead(bro)
		brt := xaAirH2lEnsureTypeTrapBlk("int", src, alTail(bro))
		tblk := alHead(brt)
		__th_1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(okV, oblk, nil, tblk, nil, src), alTail(brt))
		__th_2 := xaAirH2lFinishLocalTrapBlk("int", tblk, src, __th_1)
		__th_3 := xaAirH2lOpenBlk(oblk, nil, nil, __th_2)
		return []any{waOp, wbOp, __th_3}
	}
}

// Map fixnum arithmetic/bitwise AIR-H opcodes whose tagged-word representations operate directly (`add`,
// `sub`, `and`, `or`, `xor`) to AIR-L ops.
func xaAirH2lFxBinLOp(op any) any {
	if alEqual(op, "h.fx.add") {
		return "l.add"
	} else if alEqual(op, "h.fx.sub") {
		return "l.sub"
	} else if alEqual(op, "h.fx.and") {
		return "l.and"
	} else if alEqual(op, "h.fx.or") {
		return "l.or"
	} else if alEqual(op, "h.fx.xor") {
		return "l.xor"
	} else {
		return nil
	}
}

// Map fixnum comparison AIR-H opcodes (`h.fx.eq`/`lt`/`le`/`gt`/`ge`) to signed AIR-L integer comparisons.
func xaAirH2lFxCmpLOp(op any) any {
	if alEqual(op, "h.fx.eq") {
		return "l.eq"
	} else if alEqual(op, "h.fx.lt") {
		return "l.lt"
	} else if alEqual(op, "h.fx.le") {
		return "l.le"
	} else if alEqual(op, "h.fx.gt") {
		return "l.gt"
	} else if alEqual(op, "h.fx.ge") {
		return "l.ge"
	} else {
		return nil
	}
}

// Emit strength-reduced floored division (`sar k` + mask `-8`) or modulo (`and (2^k - 1)*8`) on tagged
// fixnum words for power-of-two divisors.
func xaAirH2lEmitPow2DivmodBody(isDiv any, waOp any, k any, dstOpt any, attrs any, st any) any {
	rr := func() any {
		if alTruthy(isDiv) {
			sr := xaAirH2lEmitFresh("i64", "l.sar", []any{waOp, []any{alSym("imm-i"), k}}, st)
			return xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(sr)}, []any{alSym("imm-i"), -8}},
				alTail(sr),
			)
		} else {
			mask := ((xaAirH2lPow2ValLoop(k, 1) - 1) * 8)
			return xaAirH2lEmitFresh("i64", "l.and", []any{waOp, []any{alSym("imm-i"), mask}}, st)
		}
	}()
	fattrs := func() any { if alTruthy(xaAirVHasAttrP(attrs, "tag0")) { return attrs }; return alCons([]any{"tag0", true}, attrs) }()
	if (dstOpt == nil) {
		return xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(rr)}},
			fattrs,
			alTail(rr),
		)
	} else {
		return xaAirH2lEmitDst(
			dstOpt,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(rr)}},
			fattrs,
			alTail(rr),
		)
	}
}

// Produce -1 when the truncated remainder must be adjusted for a variable divisor, else 0.
// A fixnum remainder cannot be INT64_MIN: xor/sub can select rem or -rem before testing its sign.
func xaAirH2lFloorAdjustMask(rem any, buOp any, st any) any {
	sign := xaAirH2lEmitFresh("i64", "l.sar", []any{buOp, []any{alSym("imm-i"), 63}}, st)
	sop := []any{alSym("var"), alHead(sign)}
	flip := xaAirH2lEmitFresh("i64", "l.xor", []any{[]any{alSym("var"), rem}, sop}, alTail(sign))
	dir := xaAirH2lEmitFresh("i64", "l.sub", []any{[]any{alSym("var"), alHead(flip)}, sop}, alTail(flip))
	return xaAirH2lEmitFresh(
		"i64",
		"l.sar",
		[]any{[]any{alSym("var"), alHead(dir)}, []any{alSym("imm-i"), 63}},
		alTail(dir),
	)
}

// Branch-free floor fix for a constant divisor d != 0: m = (d > 0 ? rem : -rem) >> 63 is -1 iff rem's sign opposes d
// (|rem| < |d|, no overflow); the floored result is q + m or rem + (m & d). Returns (i64-var . st).
func xaAirH2lFloorAdjustConst(isDiv any, q any, rem any, d any, st any) any {
	tr := func() any { if (d > 0) { return alCons(rem, st) }; return xaAirH2lEmitFresh("i64", "l.sub", []any{[]any{alSym("imm-i"), 0}, []any{alSym("var"), rem}}, st) }()
	mr := xaAirH2lEmitFresh(
		"i64",
		"l.sar",
		[]any{[]any{alSym("var"), alHead(tr)}, []any{alSym("imm-i"), 63}},
		alTail(tr),
	)
	if alTruthy(isDiv) {
		return xaAirH2lEmitFresh(
			"i64",
			"l.add",
			[]any{[]any{alSym("var"), q}, []any{alSym("var"), alHead(mr)}},
			alTail(mr),
		)
	} else {
		ar := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(mr)}, []any{alSym("imm-i"), d}},
			alTail(mr),
		)
		return xaAirH2lEmitFresh(
			"i64",
			"l.add",
			[]any{[]any{alSym("var"), rem}, []any{alSym("var"), alHead(ar)}},
			alTail(ar),
		)
	}
}

// Lower general fixnum floored division or modulo using signed `l.sdiv`/`l.srem` with branchless
// sign-mismatch floor adjustment.
func xaAirH2lEmitFlooredDivmodBody(isDiv any, waOp any, wbOp any, aConst any, bConst any, dstOpt any, attrs any, st any) any {
	aur := func() any {
		if (!(aConst == nil)) {
			return alCons([]any{alSym("imm-i"), alTail(aConst)}, st)
		} else {
			r := xaAirH2lEmitFresh("i64", "l.sar", []any{waOp, []any{alSym("imm-i"), 3}}, st)
			return alCons([]any{alSym("var"), alHead(r)}, alTail(r))
		}
	}()
	auOp := alHead(aur)
	bur := func() any {
		if (!(bConst == nil)) {
			return alCons([]any{alSym("imm-i"), alTail(bConst)}, alTail(aur))
		} else {
			r := xaAirH2lEmitFresh("i64", "l.sar", []any{wbOp, []any{alSym("imm-i"), 3}}, alTail(aur))
			return alCons([]any{alSym("var"), alHead(r)}, alTail(r))
		}
	}()
	buOp := alHead(bur)
	qrr := func() any {
		if alTruthy(isDiv) {
			qr := xaAirH2lEmitFresh("i64", "l.sdiv", []any{auOp, buOp}, alTail(bur))
			qv := alHead(qr)
			pr := xaAirH2lEmitFresh("i64", "l.mul", []any{[]any{alSym("var"), qv}, buOp}, alTail(qr))
			rr := xaAirH2lEmitFresh("i64", "l.sub", []any{auOp, []any{alSym("var"), alHead(pr)}}, alTail(pr))
			return []any{qv, alHead(rr), alTail(rr)}
		} else {
			rr := xaAirH2lEmitFresh("i64", "l.srem", []any{auOp, buOp}, alTail(bur))
			return []any{nil, alHead(rr), alTail(rr)}
		}
	}()
	q := nth(0, qrr)
	rem := nth(1, qrr)
	selr := func() any {
		if ((!(bConst == nil)) && (!(alTail(bConst) == 0))) {
			return xaAirH2lFloorAdjustConst(isDiv, q, rem, alTail(bConst), nth(2, qrr))
		} else {
			mr := xaAirH2lFloorAdjustMask(rem, buOp, nth(2, qrr))
			mask := []any{alSym("var"), alHead(mr)}
			if alTruthy(isDiv) {
				return xaAirH2lEmitFresh("i64", "l.add", []any{[]any{alSym("var"), q}, mask}, alTail(mr))
			} else {
				ar := xaAirH2lEmitFresh("i64", "l.and", []any{mask, buOp}, alTail(mr))
				return xaAirH2lEmitFresh(
					"i64",
					"l.add",
					[]any{[]any{alSym("var"), rem}, []any{alSym("var"), alHead(ar)}},
					alTail(ar),
				)
			}
		}
	}()
	shr := xaAirH2lEmitFresh(
		"i64",
		"l.shl",
		[]any{[]any{alSym("var"), alHead(selr)}, []any{alSym("imm-i"), 3}},
		alTail(selr),
	)
	fattrs := func() any { if alTruthy(xaAirVHasAttrP(attrs, "tag0")) { return attrs }; return alCons([]any{"tag0", true}, attrs) }()
	if (dstOpt == nil) {
		return xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(shr)}},
			fattrs,
			alTail(shr),
		)
	} else {
		return xaAirH2lEmitDst(
			dstOpt,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(shr)}},
			fattrs,
			alTail(shr),
		)
	}
}

// Lower `h.fx.div`/`h.fx.mod` with a zero-divisor `div0` trap check (skipped for non-zero constants) and
// power-of-two fast path.
func xaAirH2lEmitFxDivmod(isDiv any, waOp any, wbOp any, aConst any, bConst any, dst any, attrs any, st any) any {
	src := xaAirH2lStSrc(st)
	nb := func() any { if (bConst == nil) { return nil }; return alTail(bConst) }()
	p2k := func() any { if (nb == nil) { return -1 }; return xaAirH2lPow2Exp(nb) }()
	isPow2Fast := alAnd((p2k >= 1), func() any { return alOr(isDiv, func() any { return (p2k <= 28) }) })
	stBody := func() any {
		if ((!(nb == nil)) && (!(nb == 0))) {
			return st
		} else {
			nzr := xaAirH2lEmitFresh("b1", "l.ne", []any{wbOp, []any{alSym("imm-i"), 0}}, st)
			brd := xaAirH2lFreshBlk(alTail(nzr))
			dblk := alHead(brd)
			br0 := xaAirH2lFreshBlk(alTail(brd))
			zblk := alHead(br0)
			__th_1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(nzr), dblk, nil, zblk, nil, src), alTail(br0))
			__th_2 := xaAirH2lEmitTrapBlk(zblk, "div0", src, __th_1)
			return xaAirH2lOpenBlk(dblk, nil, nil, __th_2)
		}
	}()
	if alTruthy(isPow2Fast) {
		return xaAirH2lEmitPow2DivmodBody(isDiv, waOp, p2k, dst, attrs, stBody)
	} else {
		return xaAirH2lEmitFlooredDivmodBody(isDiv, waOp, wbOp, aConst, bConst, dst, attrs, stBody)
	}
}

// Split a positive integer into `(s . q)` with `n = 2^s * q` and `q` odd.
func xaAirH2lOddSplit(n any, s int64) any {
	if (alMod(n, 2) == 0) {
		return xaAirH2lOddSplit(alDiv(n, 2), alWrap((s + 1)))
	} else {
		return alCons(s, n)
	}
}

// One Newton step `x * (2 - q*x) mod 2^64` per call (operands kept non-negative), doubling the correct low
// bits of the inverse of odd `q`; the seed `q` is right to 3 bits, so 5 steps reach 64.
func xaAirH2lU64InvLoop(q any, x any, k int64) any {
	if (k <= 0) {
		return x
	} else {
		w := alBigInt("18446744073709551616")
		qx := alMod((q * x), w)
		f := alMod(((w + 2) - qx), w)
		return xaAirH2lU64InvLoop(q, alMod((x * f), w), alWrap((k - 1)))
	}
}

// The inverse of odd `q` modulo 2^64, in signed i64 form for an `imm-i` operand.
func xaAirH2lU64Inv(q any) any {
	x := xaAirH2lU64InvLoop(q, q, 5)
	if (x >= alBigInt("9223372036854775808")) {
		return (x - alBigInt("18446744073709551616"))
	} else {
		return x
	}
}

// `(x . d)` when operand `m` (unsubstituted, so it still names the dividend's `h.fx.mod`) is the result of
// `(h.fx.mod x C)` for a variable dividend `x` (after substitution) and a constant C whose |C| = d has an odd
// factor of at least 3 (powers of two keep their cheaper mask lowering), else nil.
func xaAirH2lFxmodDef(mOrig any, mOp any, valtbl any, blocks any, subst any) any {
	if ((!(alEq(xaAirVOpTag(mOrig), alSym("var")))) || (!(alEqual(mOrig, mOp)))) {
		return nil
	} else {
		ve := xaAirVValEntry(xaAirVOpArg1(mOrig), valtbl)
		if ((ve == nil) ||
			(!(alEqual(alStr(nth(5, ve)), "h.fx.mod"))) ||
			(nth(3, ve) < 0) ||
			(nth(4, ve) < 0)) {
			return nil
		} else {
			iargs := xaAirInstArgs(xaAirVInstAt(xaAirBlkInsts(xaAirVBlkAt(blocks, nth(3, ve))), nth(4, ve)))
			if (!(pairp(iargs) && pairp(alTail(iargs)))) {
				return nil
			} else {
				c := xaAirH2lConstFixnum(alHead(alTail(iargs)), valtbl, blocks)
				cv := func() any { if (c == nil) { return 0 }; return alTail(c) }()
				d := func() any { if (cv < 0) { return (0 - cv) }; return cv }()
				x := alHead(xaAirH2lSubstOps([]any{alHead(iargs)}, subst))
				if ((d > 2) && alEq(xaAirVOpTag(x), alSym("var")) && (alTail(xaAirH2lOddSplit(d, 0)) > 1)) {
					return alCons(x, d)
				} else {
					return nil
				}
			}
		}
	}
}

// `(x . d)` when an `h.fx.eq` compares a qualifying `(h.fx.mod x C)` result (xa-air-h2l-fxmod-def) with the
// constant 0, on either side, else nil.
func xaAirH2lFxEq0Mod(origArgs any, args any, aConst any, bConst any, valtbl any, blocks any, subst any) any {
	if (!(pairp(args) && pairp(alTail(args)) && pairp(origArgs) && pairp(alTail(origArgs)))) {
		return nil
	} else if ((!(bConst == nil)) && (alTail(bConst) == 0) && (aConst == nil)) {
		return xaAirH2lFxmodDef(alHead(origArgs), alHead(args), valtbl, blocks, subst)
	} else if ((!(aConst == nil)) && (alTail(aConst) == 0) && (bConst == nil)) {
		return xaAirH2lFxmodDef(alHead(alTail(origArgs)), alHead(alTail(args)), valtbl, blocks, subst)
	} else {
		return nil
	}
}

// Lower `(fx= (fxmod x C) 0)` to a multiply divisibility test on the dividend (the `h.fx.mod`, which dominates the
// compare, already checked x's fixnum tag; its value goes dead when the compare was its only use). With |C| = d =
// 2^s * q, q odd: x' = x + K*d (K*d = ceil(2^60/d)*d) is a non-negative u64 below 2^62 and d | x iff d | x', and
// d | x' iff rotr64(x' * q^-1 mod 2^64, s) <=u floor((2^64 - 1) / d).
func xaAirH2lEmitFxDivisible(x any, d any, dst any, st any) any {
	sq := xaAirH2lOddSplit(d, 0)
	s := alHead(sq)
	kd := (alDiv((1152921504606846975 + d), d) * d)
	xb := xaAirH2lEmitFresh("i64", "l.val.bits", []any{x}, st)
	xu := xaAirH2lEmitFresh(
		"i64",
		"l.sar",
		[]any{[]any{alSym("var"), alHead(xb)}, []any{alSym("imm-i"), 3}},
		alTail(xb),
	)
	xp := xaAirH2lEmitFresh(
		"i64",
		"l.add",
		[]any{[]any{alSym("var"), alHead(xu)}, []any{alSym("imm-i"), kd}},
		alTail(xu),
	)
	pr := xaAirH2lEmitFresh(
		"i64",
		"l.mul",
		[]any{[]any{alSym("var"), alHead(xp)}, []any{alSym("imm-i"), xaAirH2lU64Inv(alTail(sq))}},
		alTail(xp),
	)
	rr := func() any {
		if (s == 0) {
			return pr
		} else {
			lo := xaAirH2lEmitFresh(
				"i64",
				"l.shr",
				[]any{[]any{alSym("var"), alHead(pr)}, []any{alSym("imm-i"), s}},
				alTail(pr),
			)
			hi := xaAirH2lEmitFresh(
				"i64",
				"l.shl",
				[]any{[]any{alSym("var"), alHead(pr)}, []any{alSym("imm-i"), alWrap((64 - s))}},
				alTail(lo),
			)
			return xaAirH2lEmitFresh(
				"i64",
				"l.or",
				[]any{[]any{alSym("var"), alHead(lo)}, []any{alSym("var"), alHead(hi)}},
				alTail(hi),
			)
		}
	}()
	return xaAirH2lEmitDst(
		dst,
		"b1",
		"l.ule",
		[]any{
			[]any{alSym("var"), alHead(rr)},
			[]any{alSym("imm-i"), alDiv(alBigInt("18446744073709551615"), d)},
		},
		nil,
		alTail(rr),
	)
}

// Lower any `h.fx.*` arithmetic, bitwise, shift, comparison, or divmod instruction into guarded AIR-L
// integer operations.
func xaAirH2lEmitFx(op any, aOp any, bOp any, dst any, attrs any, aFix any, bFix any, aConst any, bConst any, st any) any {
	gr := xaAirH2lGuardFx2(aOp, bOp, aFix, bFix, aConst, bConst, st)
	waOp := nth(0, gr)
	wbOp := nth(1, gr)
	st1 := nth(2, gr)
	binop := xaAirH2lFxBinLOp(op)
	cmpop := xaAirH2lFxCmpLOp(op)
	t0Attrs := func() any { if alTruthy(xaAirVHasAttrP(attrs, "tag0")) { return attrs }; return alCons([]any{"tag0", true}, attrs) }()
	if (!(binop == nil)) {
		rr := xaAirH2lEmitFresh("i64", binop, []any{waOp, wbOp}, st1)
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(rr)}},
			t0Attrs,
			alTail(rr),
		)
	} else if (!(cmpop == nil)) {
		return xaAirH2lEmitDst(dst, "b1", cmpop, []any{waOp, wbOp}, attrs, st1)
	} else if alEqual(op, "h.fx.mul") {
		rr := func() any {
			if (!(aConst == nil)) {
				return xaAirH2lEmitFresh("i64", "l.mul", []any{[]any{alSym("imm-i"), alTail(aConst)}, wbOp}, st1)
			} else if (!(bConst == nil)) {
				return xaAirH2lEmitFresh("i64", "l.mul", []any{waOp, []any{alSym("imm-i"), alTail(bConst)}}, st1)
			} else {
				aur := xaAirH2lEmitFresh("i64", "l.sar", []any{waOp, []any{alSym("imm-i"), 3}}, st1)
				return xaAirH2lEmitFresh("i64", "l.mul", []any{[]any{alSym("var"), alHead(aur)}, wbOp}, alTail(aur))
			}
		}()
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(rr)}},
			t0Attrs,
			alTail(rr),
		)
	} else if alEqual(op, "h.fx.shl") {
		sr := func() any {
			if (!(bConst == nil)) {
				return alCons([]any{alSym("imm-i"), alTail(bConst)}, st1)
			} else {
				r := xaAirH2lEmitFresh("i64", "l.sar", []any{wbOp, []any{alSym("imm-i"), 3}}, st1)
				return alCons([]any{alSym("var"), alHead(r)}, alTail(r))
			}
		}()
		rr := xaAirH2lEmitFresh("i64", "l.shl", []any{waOp, alHead(sr)}, alTail(sr))
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(rr)}},
			t0Attrs,
			alTail(rr),
		)
	} else if alEqual(op, "h.fx.shr") {
		aur := func() any {
			if (!(aConst == nil)) {
				return alCons([]any{alSym("imm-i"), alTail(aConst)}, st1)
			} else {
				r := xaAirH2lEmitFresh("i64", "l.sar", []any{waOp, []any{alSym("imm-i"), 3}}, st1)
				return alCons([]any{alSym("var"), alHead(r)}, alTail(r))
			}
		}()
		sr := func() any {
			if (!(bConst == nil)) {
				return alCons([]any{alSym("imm-i"), alTail(bConst)}, alTail(aur))
			} else {
				r := xaAirH2lEmitFresh("i64", "l.sar", []any{wbOp, []any{alSym("imm-i"), 3}}, alTail(aur))
				return alCons([]any{alSym("var"), alHead(r)}, alTail(r))
			}
		}()
		rur := xaAirH2lEmitFresh("i64", "l.sar", []any{alHead(aur), alHead(sr)}, alTail(sr))
		rr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(rur)}, []any{alSym("imm-i"), 3}},
			alTail(rur),
		)
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(rr)}},
			t0Attrs,
			alTail(rr),
		)
	} else {
		return xaAirH2lEmitFxDivmod(alEqual(op, "h.fx.div"), waOp, wbOp, aConst, bConst, dst, attrs, st1)
	}
}

// Generic arithmetic (h.add / h.sub / h.mul) and comparisons (h.lt / h.le / h.gt / h.ge / h.num.eq)
// Map generic `h.add`/`h.sub`/`h.mul` to `(overflow-l-op runtime-fallback is-mul)` descriptors.
func xaAirH2lGenArithInfo(op any) any {
	if alEqual(op, "h.add") {
		return []any{"l.add.ovf", "rt_add2", nil}
	} else if alEqual(op, "h.sub") {
		return []any{"l.sub.ovf", "rt_sub2", nil}
	} else if alEqual(op, "h.mul") {
		return []any{"l.mul.ovf", "rt_mul2", true}
	} else {
		return nil
	}
}

// Like xa-air-h2l-gen-arith-info, but a later step of a direct n-ary fold (`(attr vfold t)`) falls back to the
// rt_*2_fold routine, which raises the f64-fold diagnostic when the accumulator is f64 and the operand is not.
func xaAirH2lGenArithInfoAttrs(op any, attrs any) any {
	if (!(alTruthy(xaAirVHasAttrP(attrs, "vfold")))) {
		return xaAirH2lGenArithInfo(op)
	} else if alEqual(op, "h.add") {
		return []any{"l.add.ovf", "rt_add2_fold", nil}
	} else if alEqual(op, "h.sub") {
		return []any{"l.sub.ovf", "rt_sub2_fold", nil}
	} else if alEqual(op, "h.mul") {
		return []any{"l.mul.ovf", "rt_mul2_fold", true}
	} else {
		return nil
	}
}

// Map generic numeric comparisons (`h.lt`/`le`/`gt`/`ge`/`h.num.eq`) to `(l-cmp-op runtime-fallback)` descriptors.
func xaAirH2lGenCmpInfo(op any) any {
	if alEqual(op, "h.lt") {
		return []any{"l.lt", "rt_b_lt"}
	} else if alEqual(op, "h.le") {
		return []any{"l.le", "rt_b_le"}
	} else if alEqual(op, "h.gt") {
		return []any{"l.gt", "rt_b_gt"}
	} else if alEqual(op, "h.ge") {
		return []any{"l.ge", "rt_b_ge"}
	} else if alEqual(op, "h.num.eq") {
		return []any{"l.eq", "rt_b_num_eq"}
	} else {
		return nil
	}
}

// True when a generic `h.mul` fast path by fixnum constant `c` must untag its variable operand `w-op` first. The
// tagged word times the untagged `c` is tag-correct only for a proven fixnum, and a fact-trusted operand (`trusted`:
// no tag check was emitted, as for a typed call result or a closed-world `def-` parameter) carries no proof that
// alien-ir-verify can see, so its product would be raw (R1) whenever it stays live across a GC call.
func xaAirH2lMulUntagP(wOp any, c any, trusted any) any {
	return alAnd(trusted, func() any { return (alEq(alHead(wOp), alSym("var")) && (!(alMod(c, 8) == 0))) })
}

// Emit the fixnum fast-path overflow-checked arithmetic op (`l.add/sub/mul.ovf`) branching to the slow
// path on signed overflow. A constant multiplier against a fact-trusted operand (xa-air-h2l-mul-untag-p) multiplies
// `(w >> 3)` by the tagged constant `8c` like the variable-multiplier path: the same product and overflow flag for
// every fixnum `w`, with the low 3 bits zero whatever `w` holds, so the result is a fixnum word by construction.
func xaAirH2lEmitGenArithBody(ovfOp any, isMul any, waOp any, wbOp any, aConst any, bConst any, trusted any, oblk any, sblk any, src any, st any) any {
	lr := func() any {
		if (!alTruthy(isMul)) {
			return []any{waOp, wbOp, st}
		} else if ((!(aConst == nil)) && alTruthy(xaAirH2lMulUntagP(wbOp, alTail(aConst), trusted))) {
			sr := xaAirH2lEmitFresh("i64", "l.sar", []any{wbOp, []any{alSym("imm-i"), 3}}, st)
			return []any{[]any{alSym("imm-i"), (alTail(aConst) * 8)}, []any{alSym("var"), alHead(sr)}, alTail(sr)}
		} else if (!(aConst == nil)) {
			return []any{[]any{alSym("imm-i"), alTail(aConst)}, wbOp, st}
		} else if ((!(bConst == nil)) && alTruthy(xaAirH2lMulUntagP(waOp, alTail(bConst), trusted))) {
			sr := xaAirH2lEmitFresh("i64", "l.sar", []any{waOp, []any{alSym("imm-i"), 3}}, st)
			return []any{[]any{alSym("var"), alHead(sr)}, []any{alSym("imm-i"), (alTail(bConst) * 8)}, alTail(sr)}
		} else if (!(bConst == nil)) {
			return []any{waOp, []any{alSym("imm-i"), alTail(bConst)}, st}
		} else {
			sr := xaAirH2lEmitFresh("i64", "l.sar", []any{waOp, []any{alSym("imm-i"), 3}}, st)
			return []any{[]any{alSym("var"), alHead(sr)}, wbOp, alTail(sr)}
		}
	}()
	lhs := nth(0, lr)
	rhs := nth(1, lr)
	st1 := nth(2, lr)
	rwr := xaAirH2lFreshVal(st1)
	rw := alHead(rwr)
	ovfr := xaAirH2lFreshVal(alTail(rwr))
	ovf := alHead(ovfr)
	__th_1 := xaAirH2lEmit(
		[]any{[]any{rw, "i64"}, []any{ovf, "b1"}},
		ovfOp,
		[]any{lhs, rhs},
		nil,
		alTail(ovfr),
	)
	__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(ovf, sblk, nil, oblk, nil, src), __th_1)
	return alCons(rw, __th_2)
}

// Lower generic `h.add`/`h.sub`/`h.mul` into an inline fixnum fast path with overflow check and cold
// runtime fallback (`rt_add2`/`sub2`/`mul2`).
func xaAirH2lEmitGenArith(info any, aOp any, bOp any, dst any, aFix any, bFix any, aConst any, bConst any, st any) any {
	ovfOp := nth(0, info)
	rtLbl := nth(1, info)
	isMul := nth(2, info)
	src := xaAirH2lStSrc(st)
	ar := xaAirH2lFxUnbox(aOp, aConst, st)
	waOp := alHead(ar)
	br := xaAirH2lFxUnbox(bOp, bConst, alTail(ar))
	wbOp := alHead(br)
	cr := xaAirH2lFxTagCond(waOp, wbOp, aFix, bFix, alTail(br))
	okV := alHead(cr)
	st1 := alTail(cr)
	bro := xaAirH2lFreshBlk(st1)
	oblk := alHead(bro)
	brs := xaAirH2lFreshBlk(alTail(bro))
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	st2 := func() any {
		if (okV == nil) {
			return alTail(brj)
		} else {
			brf := xaAirH2lFreshBlk(alTail(brj))
			fblk := alHead(brf)
			s0 := xaAirH2lCloseBlk(xaAirH2lBrTerm(okV, fblk, nil, sblk, nil, src), alTail(brf))
			return xaAirH2lOpenBlk(fblk, nil, nil, s0)
		}
	}()
	bdr := xaAirH2lEmitGenArithBody(
		ovfOp,
		isMul,
		waOp,
		wbOp,
		aConst,
		bConst,
		(okV == nil),
		oblk,
		sblk,
		src,
		st2,
	)
	rw := alHead(bdr)
	st5 := alTail(bdr)
	st6 := xaAirH2lOpenBlk(oblk, nil, nil, st5)
	fvr := xaAirH2lEmitFreshAttrs(
		"val",
		"l.fix.word",
		[]any{[]any{alSym("var"), rw}},
		[]any{[]any{"tag0", true}},
		st6,
	)
	st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fvr)}, src), alTail(fvr))
	st8 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st7)
	svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtLbl}, aOp, bOp}, st8)
	st9 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
	return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st9)
}

// Lower generic numeric comparisons into an inline fixnum comparison fast path with cold runtime
// fallback for bignums/f64.
func xaAirH2lEmitGenCmp(info any, aOp any, bOp any, dst any, aFix any, bFix any, aConst any, bConst any, st any) any {
	lcmp := nth(0, info)
	rtLbl := nth(1, info)
	src := xaAirH2lStSrc(st)
	ar := xaAirH2lFxUnbox(aOp, aConst, st)
	waOp := alHead(ar)
	br := xaAirH2lFxUnbox(bOp, bConst, alTail(ar))
	wbOp := alHead(br)
	cr := xaAirH2lFxTagCond(waOp, wbOp, aFix, bFix, alTail(br))
	okV := alHead(cr)
	st1 := alTail(cr)
	if (okV == nil) {
		return xaAirH2lEmitDst(dst, "b1", lcmp, []any{waOp, wbOp}, nil, st1)
	} else {
		brf := xaAirH2lFreshBlk(st1)
		fblk := alHead(brf)
		brs := xaAirH2lFreshBlk(alTail(brf))
		sblk := alHead(brs)
		brj := xaAirH2lFreshBlk(alTail(brs))
		jblk := alHead(brj)
		st2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(okV, fblk, nil, sblk, nil, src), alTail(brj))
		st3 := xaAirH2lOpenBlk(fblk, nil, nil, st2)
		fcr := xaAirH2lEmitFresh("b1", lcmp, []any{waOp, wbOp}, st3)
		st4 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fcr)}, src), alTail(fcr))
		st5 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st4)
		srr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtLbl}, aOp, bOp}, st5)
		swr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{[]any{alSym("var"), alHead(srr)}}, alTail(srr))
		scr := xaAirH2lEmitFresh(
			"b1",
			"l.ne",
			[]any{[]any{alSym("var"), alHead(swr)}, []any{alSym("imm-i"), 7}},
			alTail(swr),
		)
		st6 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(scr)}, src), alTail(scr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "b1", nil}}, nil, st6)
	}
}

// Emit the chained fast-path guards (fixnum tags, non-zero divisor, and `INT_MIN / -1` overflow) routing
// edge cases to the runtime fallback.
func xaAirH2lEmitGenDivmodGuards(waOp any, wbOp any, aFix any, bFix any, aConst any, nb any, needTag any, needNz any, needOvf any, fblk any, sblk any, src any, st any) any {
	st1 := func() any {
		if (!alTruthy(needTag)) {
			return st
		} else {
			cr := xaAirH2lFxTagCond(waOp, wbOp, aFix, bFix, st)
			okV := alHead(cr)
			if (alTruthy(needNz) || alTruthy(needOvf)) {
				br := xaAirH2lFreshBlk(alTail(cr))
				nxblk := alHead(br)
				s0 := xaAirH2lCloseBlk(xaAirH2lBrTerm(okV, nxblk, nil, sblk, nil, src), alTail(br))
				return xaAirH2lOpenBlk(nxblk, nil, nil, s0)
			} else {
				return xaAirH2lCloseBlk(xaAirH2lBrTerm(okV, fblk, nil, sblk, nil, src), alTail(cr))
			}
		}
	}()
	st2 := func() any {
		if (!alTruthy(needNz)) {
			return st1
		} else {
			nzr := xaAirH2lEmitFresh("b1", "l.ne", []any{wbOp, []any{alSym("imm-i"), 0}}, st1)
			if alTruthy(needOvf) {
				br := xaAirH2lFreshBlk(alTail(nzr))
				ovblk := alHead(br)
				s0 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(nzr), ovblk, nil, sblk, nil, src), alTail(br))
				return xaAirH2lOpenBlk(ovblk, nil, nil, s0)
			} else {
				return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(nzr), fblk, nil, sblk, nil, src), alTail(nzr))
			}
		}
	}()
	if (!alTruthy(needOvf)) {
		return st2
	} else if ((!(nb == nil)) && (nb == -1)) {
		nminr := xaAirH2lEmitFresh("b1", "l.ne", []any{waOp, []any{alSym("imm-i"), -9223372036854775808}}, st2)
		return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(nminr), fblk, nil, sblk, nil, src), alTail(nminr))
	} else {
		ism1r := xaAirH2lEmitFresh("b1", "l.eq", []any{wbOp, []any{alSym("imm-i"), -8}}, st2)
		brm := xaAirH2lFreshBlk(alTail(ism1r))
		m1blk := alHead(brm)
		s0 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ism1r), m1blk, nil, fblk, nil, src), alTail(brm))
		s1 := xaAirH2lOpenBlk(m1blk, nil, []any{"cold"}, s0)
		nminr := xaAirH2lEmitFresh("b1", "l.ne", []any{waOp, []any{alSym("imm-i"), -9223372036854775808}}, s1)
		return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(nminr), fblk, nil, sblk, nil, src), alTail(nminr))
	}
}

// Lower generic `h.div`/`h.mod` using power-of-two or floored fixnum fast paths with cold
// `rt_div2`/`rt_mod2` fallback for bignums, zero, or overflow.
func xaAirH2lEmitGenDivmod(isDiv any, aOp any, bOp any, dst any, aFix any, bFix any, aConst any, bConst any, st any) any {
	src := xaAirH2lStSrc(st)
	rtLbl := func() any { if alTruthy(isDiv) { return "rt_div2" }; return "rt_mod2" }()
	nb := func() any { if (bConst == nil) { return nil }; return alTail(bConst) }()
	p2k := func() any { if (nb == nil) { return -1 }; return xaAirH2lPow2Exp(nb) }()
	isPow2Fast := alAnd((p2k >= 1), func() any { return alOr(isDiv, func() any { return (p2k <= 28) }) })
	if ((!(nb == nil)) && (nb == 0)) {
		return xaAirH2lEmitDst(dst, "val", "call.rt", []any{[]any{alSym("imm-sym"), rtLbl}, aOp, bOp}, nil, st)
	} else if alTruthy(isPow2Fast) {
		ar := xaAirH2lFxUnbox(aOp, aConst, st)
		waOp := alHead(ar)
		st1 := alTail(ar)
		if alTruthy(aFix) {
			return xaAirH2lEmitPow2DivmodBody(isDiv, waOp, p2k, dst, nil, st1)
		} else {
			andr := xaAirH2lEmitFresh("i64", "l.and", []any{waOp, []any{alSym("imm-i"), 7}}, st1)
			fxr := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(andr)}, []any{alSym("imm-i"), 0}},
				alTail(andr),
			)
			brf := xaAirH2lFreshBlk(alTail(fxr))
			fblk := alHead(brf)
			brs := xaAirH2lFreshBlk(alTail(brf))
			sblk := alHead(brs)
			brj := xaAirH2lFreshBlk(alTail(brs))
			jblk := alHead(brj)
			st2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(fxr), fblk, nil, sblk, nil, src), alTail(brj))
			st3 := xaAirH2lOpenBlk(fblk, nil, nil, st2)
			rr := xaAirH2lEmitPow2DivmodBody(isDiv, waOp, p2k, nil, nil, st3)
			st4 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(rr)}, src), alTail(rr))
			st5 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st4)
			svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtLbl}, aOp, bOp}, st5)
			st6 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
			return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st6)
		}
	} else {
		ar := xaAirH2lFxUnbox(aOp, aConst, st)
		waOp := alHead(ar)
		br := xaAirH2lFxUnbox(bOp, bConst, alTail(ar))
		wbOp := alHead(br)
		st1 := alTail(br)
		needTag := (!(alTruthy(aFix) && alTruthy(bFix)))
		needNz := (nb == nil)
		needOvf := (((nb == nil) || (nb == -1)) && ((aConst == nil) || (alTail(aConst) == -1152921504606846976)))
		if ((!alTruthy(needTag)) && (!alTruthy(needNz)) && (!alTruthy(needOvf))) {
			return xaAirH2lEmitFlooredDivmodBody(isDiv, waOp, wbOp, aConst, bConst, dst, nil, st1)
		} else {
			brf := xaAirH2lFreshBlk(st1)
			fblk := alHead(brf)
			brs := xaAirH2lFreshBlk(alTail(brf))
			sblk := alHead(brs)
			brj := xaAirH2lFreshBlk(alTail(brs))
			jblk := alHead(brj)
			st2 := xaAirH2lEmitGenDivmodGuards(
				waOp,
				wbOp,
				aFix,
				bFix,
				aConst,
				nb,
				needTag,
				needNz,
				needOvf,
				fblk,
				sblk,
				src,
				alTail(brj),
			)
			st3 := xaAirH2lOpenBlk(fblk, nil, nil, st2)
			rr := xaAirH2lEmitFlooredDivmodBody(isDiv, waOp, wbOp, aConst, bConst, nil, nil, st3)
			st4 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(rr)}, src), alTail(rr))
			st5 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st4)
			svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtLbl}, aOp, bOp}, st5)
			st6 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
			return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st6)
		}
	}
}

// Direct runtime-mapped H ops (fallback for larger vec.new or ops without inline fast paths)
func xaAirH2lRtOpName(op any, args any) any {
	if alEqual(op, "h.div") {
		return "rt_div2"
	} else if alEqual(op, "h.mod") {
		return "rt_mod2"
	} else if alEqual(op, "h.vec.len") {
		return "rt_b_vec_len"
	} else if alEqual(op, "h.vec.new") {
		return "rt_b_vec"
	} else if alEqual(op, "h.vec.ref") {
		return "rt_b_vec_ref"
	} else if alEqual(op, "h.vec.set") {
		return "rt_b_vec_set"
	} else if alEqual(op, "h.vec.set.reuse") {
		return "rt_fbip_vec_set"
	} else if alEqual(op, "h.str.len") {
		return "rt_b_string_length"
	} else if alEqual(op, "h.str.byte") {
		return "rt_b_char_code_at"
	} else if alEqual(op, "h.str.cat") {
		if (xaListLen(args) == 2) {
			return "rt_str_append2"
		} else {
			return "rt_b_string_append"
		}
	} else if alEqual(op, "h.map.get") {
		return "rt_b_map_get"
	} else if alEqual(op, "h.map.put") {
		return "rt_b_map_put"
	} else if alEqual(op, "h.map.put.reuse") {
		return "rt_fbip_map_put"
	} else if alEqual(op, "h.rev.reuse") {
		return "rt_fbip_reverse"
	} else if alEqual(op, "h.f64.box") {
		return "rt_f64_box"
	} else if alEqual(op, "h.f64.unbox") {
		return "rt_f64_unbox"
	} else if alEqual(op, "h.fuel") {
		return "rt_sandbox_tick"
	} else {
		return nil
	}
}

// Pair alloc / car / cdr
// Lower `h.cons` into a 24-byte `l.alloc` (header 6152), car/cdr stores at offsets 8 and 16, and tag-1
// pointer tagging.
func xaAirH2lEmitCons(aOp any, bOp any, dst any, facts any, attrs any, st any) any {
	pr := xaAirH2lEmitFresh(
		"ptr",
		"l.alloc",
		[]any{[]any{alSym("imm-i"), 24}, []any{alSym("imm-i"), 6152}},
		st,
	)
	p := alHead(pr)
	__th_1 := xaAirH2lEmit(
		nil,
		"l.store",
		[]any{[]any{alSym("imm-type"), "val"}, []any{alSym("var"), p}, []any{alSym("imm-i"), 8}, aOp},
		nil,
		alTail(pr),
	)
	__th_2 := xaAirH2lEmit(
		nil,
		"l.store",
		[]any{[]any{alSym("imm-type"), "val"}, []any{alSym("var"), p}, []any{alSym("imm-i"), 16}, bOp},
		nil,
		__th_1,
	)
	return xaAirH2lEmitFacts(
		[]any{[]any{dst, "val"}},
		"l.tag",
		[]any{[]any{alSym("var"), p}, []any{alSym("imm-i"), 1}},
		facts,
		attrs,
		__th_2,
	)
}

// Lower `h.car`/`h.cdr` into a direct `l.load` when known-pair, a tag-1 trap-pair check when proven
// non-nil, otherwise check tag 1, return `nil` on `nil` (word 7), or trap `pair`.
func xaAirH2lEmitCarCdr(off any, xOp any, dst any, knownPair any, nonNilP any, st any) any {
	if alTruthy(knownPair) {
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.load",
			[]any{[]any{alSym("imm-type"), "val"}, xOp, []any{alSym("imm-i"), off}},
			nil,
			st,
		)
	} else if alTruthy(nonNilP) {
		src := xaAirH2lStSrc(st)
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st)
		tgr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
			alTail(wr),
		)
		ipr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 1}},
			alTail(tgr),
		)
		brp := xaAirH2lFreshBlk(alTail(ipr))
		pblk := alHead(brp)
		brt := xaAirH2lEnsureTypeTrapBlk("pair", src, alTail(brp))
		tblk := alHead(brt)
		__th_1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ipr), pblk, nil, tblk, nil, src), alTail(brt))
		__th_2 := xaAirH2lFinishLocalTrapBlk("pair", tblk, src, __th_1)
		__th_3 := xaAirH2lOpenBlk(pblk, nil, nil, __th_2)
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.load",
			[]any{[]any{alSym("imm-type"), "val"}, xOp, []any{alSym("imm-i"), off}},
			nil,
			__th_3,
		)
	} else {
		src := xaAirH2lStSrc(st)
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st)
		w := alHead(wr)
		tgr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), w}, []any{alSym("imm-i"), 7}},
			alTail(wr),
		)
		ipr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 1}},
			alTail(tgr),
		)
		brp := xaAirH2lFreshBlk(alTail(ipr))
		pblk := alHead(brp)
		brc := xaAirH2lFreshBlk(alTail(brp))
		cblk := alHead(brc)
		brn := xaAirH2lFreshBlk(alTail(brc))
		nblk := alHead(brn)
		brt := xaAirH2lEnsureTypeTrapBlk("pair", src, alTail(brn))
		tblk := alHead(brt)
		brj := xaAirH2lFreshBlk(alTail(brt))
		jblk := alHead(brj)
		st1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ipr), pblk, nil, cblk, nil, src), alTail(brj))
		st2 := xaAirH2lOpenBlk(pblk, nil, nil, st1)
		lr := xaAirH2lEmitFresh(
			"val",
			"l.load",
			[]any{[]any{alSym("imm-type"), "val"}, xOp, []any{alSym("imm-i"), off}},
			st2,
		)
		st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(lr)}, src), alTail(lr))
		st4 := xaAirH2lOpenBlk(cblk, nil, []any{"cold"}, st3)
		inr := xaAirH2lEmitFresh("b1", "l.eq", []any{[]any{alSym("var"), w}, []any{alSym("imm-i"), 7}}, st4)
		st5 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(inr), nblk, nil, tblk, nil, src), alTail(inr))
		st5b := xaAirH2lFinishLocalTrapBlk("pair", tblk, src, st5)
		st6 := xaAirH2lOpenBlk(nblk, nil, []any{"cold"}, st5b)
		rnr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-nil")}}, st6)
		__th_1 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(rnr)}, src), alTail(rnr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, __th_1)
	}
}

// For a proven pair-or-nil, branch on nil alone and retain the nil result without touching memory.
func xaAirH2lEmitListField(off any, xOp any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st)
	nr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
		alTail(wr),
	)
	p := xaAirH2lFreshBlk(alTail(nr))
	n := xaAirH2lFreshBlk(alTail(p))
	j := xaAirH2lFreshBlk(alTail(n))
	ps := func() any {
		__th_1 := alTail(j)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(nr), alHead(n), nil, alHead(p), nil, src), __th_1)
		return xaAirH2lOpenBlk(alHead(p), nil, nil, __th_2)
	}()
	lr := xaAirH2lEmitFresh(
		"val",
		"l.load",
		[]any{[]any{alSym("imm-type"), "val"}, xOp, []any{alSym("imm-i"), off}},
		ps,
	)
	ns := func() any {
		__th_1 := alTail(lr)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(j), []any{alHead(lr)}, src), __th_1)
		return xaAirH2lOpenBlk(alHead(n), nil, []any{"cold"}, __th_2)
	}()
	nv := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-nil")}}, ns)
	__th_1 := alTail(nv)
	__th_2 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(j), []any{alHead(nv)}, src), __th_1)
	return xaAirH2lOpenBlk(alHead(j), []any{[]any{dst, "val", nil}}, nil, __th_2)
}

// Lower pair access without computing arithmetic metadata, selecting the weakest check needed by the operand facts.
func xaAirH2lLowerCarCdr(op any, dsts any, origArgs any, args any, attrs any, valtbl any, blocks any, st any) any {
	x := alHead(args)
	o := alHead(origArgs)
	kmap := xaAirH2lStKmap(st)
	k := xaAirVGetAttr(attrs, "k0")
	nn := (!(xaAirVGetAttr(attrs, "non-nil") == nil))
	dst := func() any { if pairp(dsts) { return alHead(alHead(dsts)) }; return nil }()
	off := func() any { if alEqual(op, "h.car") { return 7 }; return 15 }()
	xk := xaAirH2lOpKnownKind(x, kmap, valtbl, blocks)
	kp := alOr(
		alEqual(alTail(k), "pair"),
		func() any {
			return alOr(
				xaAirH2lOpIsKindP(o, kmap, "pair"),
				func() any {
					return xaAirH2lOpIsKindP(x, kmap, "pair")
				},
			)
		},
	)
	kl := alAnd(
		(!alTruthy(kp)),
		func() any {
			return alOr(
				alEqual(alTail(k), "list"),
				func() any {
					return alOr(
						xaAirH2lOpIsKindP(o, kmap, "list"),
						func() any {
							return xaAirH2lOpIsKindP(x, kmap, "list")
						},
					)
				},
			)
		},
	)
	if ((!alTruthy(kp)) && (!alTruthy(kl)) && (!(alTruthy(xaAirH2lKindMayBeP(xk, "pair"))))) {
		if alEqual(xk, "nil") {
			return xaAirH2lEmitDst(dst, "val", "h.const", []any{[]any{alSym("imm-nil")}}, nil, st)
		} else {
			return xaAirH2lEmitFacts(
				dsts,
				"call.rt",
				[]any{
					[]any{
						alSym("imm-sym"),
						func() any { if alEqual(op, "h.car") { return "rt_b_car" }; return "rt_b_cdr" }(),
					},
					x,
				},
				nil,
				attrs,
				st,
			)
		}
	} else if (alTruthy(kl) && (!alTruthy(nn))) {
		return xaAirH2lEmitListField(off, x, dst, st)
	} else {
		return xaAirH2lEmitCarCdr(
			off,
			x,
			dst,
			alOr(kp, func() any { return alAnd(kl, func() any { return nn }) }),
			nn,
			st,
		)
	}
}

// Lower `(at x i)` of unknown kind: a plain vector (tag 5, subtag 104) with a fixnum 0 <= i < len loads inline; any
// other value or index takes a cold `rt_b_at` call, so results and errors are unchanged.
func xaAirH2lEmitAtFast(xOp any, iOp any, constK any, knownFix any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	brs := xaAirH2lFreshBlk(st)
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, alTail(brj))
	tgr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
		alTail(wr),
	)
	i5r := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 5}},
		alTail(tgr),
	)
	brh := xaAirH2lFreshBlk(alTail(i5r))
	st1 := func() any {
		__th_1 := alTail(brh)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i5r), alHead(brh), nil, sblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(alHead(brh), nil, nil, __th_2)
	}()
	hdrr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), -5}},
		st1,
	)
	subr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(hdrr)}, []any{alSym("imm-i"), 248}},
		alTail(hdrr),
	)
	isr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 104}},
		alTail(subr),
	)
	brl := xaAirH2lFreshBlk(alTail(isr))
	st2 := func() any {
		__th_1 := alTail(brl)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), alHead(brl), nil, sblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(alHead(brl), nil, nil, __th_2)
	}()
	st3 := func() any {
		if ((!(constK == nil)) || alTruthy(knownFix)) {
			return st2
		} else {
			wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{iOp}, st2)
			itr := xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
				alTail(wir),
			)
			ifr := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
				alTail(itr),
			)
			bri := xaAirH2lFreshBlk(alTail(ifr))
			__th_1 := alTail(bri)
			__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), alHead(bri), nil, sblk, nil, src), __th_1)
			return xaAirH2lOpenBlk(alHead(bri), nil, nil, __th_2)
		}
	}()
	uir := func() any {
		if (!(constK == nil)) {
			return alCons([]any{alSym("imm-i"), constK}, st3)
		} else {
			wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{iOp}, st3)
			sr := xaAirH2lEmitFresh(
				"i64",
				"l.sar",
				[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 3}},
				alTail(wir),
			)
			return alCons([]any{alSym("var"), alHead(sr)}, alTail(sr))
		}
	}()
	uiOp := alHead(uir)
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 3}},
		alTail(uir),
	)
	bndr := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), alHead(lr)}}, alTail(lr))
	brf := xaAirH2lFreshBlk(alTail(bndr))
	st4 := func() any {
		__th_1 := alTail(brf)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(bndr), alHead(brf), nil, sblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(alHead(brf), nil, nil, __th_2)
	}()
	er := func() any {
		if (!(constK == nil)) {
			return xaAirH2lEmitFresh(
				"val",
				"l.load",
				[]any{[]any{alSym("imm-type"), "val"}, xOp, []any{alSym("imm-i"), (11 + (8 * constK))}},
				st4,
			)
		} else {
			return xaAirH2lEmitFresh(
				"val",
				"l.loadx",
				[]any{
					[]any{alSym("imm-type"), "val"},
					xOp,
					uiOp,
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 11},
				},
				st4,
			)
		}
	}()
	st5 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(er)}, src), alTail(er))
	st6 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st5)
	svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), "rt_b_at"}, xOp, iOp}, st6)
	st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
	return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st7)
}

// Emit the tag-5 and header-subtag `sub` checks on `x-op`, branching to `fail-blk` on a mismatch; returns the state
// positioned in the block where both checks passed.
func xaAirH2lEmitSubtagGuard(xOp any, sub any, failBlk any, src any, st any) any {
	wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st)
	tgr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
		alTail(wr),
	)
	i5r := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 5}},
		alTail(tgr),
	)
	brh := xaAirH2lFreshBlk(alTail(i5r))
	st1 := func() any {
		__th_1 := alTail(brh)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i5r), alHead(brh), nil, failBlk, nil, src), __th_1)
		return xaAirH2lOpenBlk(alHead(brh), nil, nil, __th_2)
	}()
	hdrr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), -5}},
		st1,
	)
	subr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(hdrr)}, []any{alSym("imm-i"), 248}},
		alTail(hdrr),
	)
	isr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), sub}},
		alTail(subr),
	)
	brl := xaAirH2lFreshBlk(alTail(isr))
	__th_1 := alTail(brl)
	__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), alHead(brl), nil, failBlk, nil, src), __th_1)
	return xaAirH2lOpenBlk(alHead(brl), nil, nil, __th_2)
}

// Emit the fixnum-tag check on `i-op`, branching to `fail-blk` otherwise; returns the state positioned in the block
// where it passed.
func xaAirH2lEmitFixGuard(iOp any, failBlk any, src any, st any) any {
	wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{iOp}, st)
	itr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
		alTail(wir),
	)
	ifr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
		alTail(itr),
	)
	bri := xaAirH2lFreshBlk(alTail(ifr))
	__th_1 := alTail(bri)
	__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), alHead(bri), nil, failBlk, nil, src), __th_1)
	return xaAirH2lOpenBlk(alHead(bri), nil, nil, __th_2)
}

// Continue in a fresh block after a successful runtime guard, or branch to the shared fallback.
// local
func xaAirH2lGuard(cmp any, args any, fail any, src any, st any) any {
	test := xaAirH2lEmitFresh("b1", cmp, args, st)
	next := xaAirH2lFreshBlk(alTail(test))
	__th_1 := alTail(next)
	__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(test), alHead(next), nil, fail, nil, src), __th_1)
	return xaAirH2lOpenBlk(alHead(next), nil, nil, __th_2)
}

// Inline only already-certified affine packed setters. Non-nursery objects and unusual inputs use the full
// FBIP routine, which owns the old-space, negative-index, large-value, and error cases.
// local
func xaAirH2lEmitPackedSet(rtn any, args any, dst any, st any) any {
	v := nth(1, args)
	idx := nth(2, args)
	x := nth(3, args)
	u8 := alEqual(rtn, "rt_fbip_u8_vec_set")
	ty := func() any { if alTruthy(u8) { return "i8" }; return "i64" }()
	src := xaAirH2lStSrc(st)
	slow := xaAirH2lFreshBlk(st)
	fail := alHead(slow)
	join := xaAirH2lFreshBlk(alTail(slow))
	sb := xaAirH2lEmitFresh(
		"i64",
		"l.tc.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
		alTail(join),
	)
	s0 := xaAirH2lGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(sb)}, []any{alSym("imm-i"), 2}},
		fail,
		src,
		alTail(sb),
	)
	s1 := xaAirH2lEmitSubtagGuard(
		v,
		func() any { if alTruthy(u8) { return 248 }; return 136 }(),
		fail,
		src,
		s0,
	)
	vw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{v}, s1)
	obj := xaAirH2lEmitFresh(
		"i64",
		"l.sub",
		[]any{[]any{alSym("var"), alHead(vw)}, []any{alSym("imm-i"), 5}},
		alTail(vw),
	)
	owner := xaAirH2lEmitFresh(
		"i64",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_w1d_in_nursery"}, []any{alSym("var"), alHead(obj)}},
		alTail(obj),
	)
	s3 := xaAirH2lGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(owner)}, []any{alSym("imm-i"), 0}},
		fail,
		src,
		alTail(owner),
	)
	s4 := xaAirH2lEmitFixGuard(idx, fail, src, s3)
	iw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idx}, s4)
	i := xaAirH2lEmitFresh(
		"i64",
		"l.sar",
		[]any{[]any{alSym("var"), alHead(iw)}, []any{alSym("imm-i"), 3}},
		alTail(iw),
	)
	lenr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, v, []any{alSym("imm-i"), 3}},
		alTail(i),
	)
	s5 := xaAirH2lGuard(
		"l.ult",
		[]any{[]any{alSym("var"), alHead(i)}, []any{alSym("var"), alHead(lenr)}},
		fail,
		src,
		alTail(lenr),
	)
	s6 := xaAirH2lEmitFixGuard(x, fail, src, s5)
	xw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{x}, s6)
	raw := xaAirH2lEmitFresh(
		"i64",
		"l.sar",
		[]any{[]any{alSym("var"), alHead(xw)}, []any{alSym("imm-i"), 3}},
		alTail(xw),
	)
	lane := func() any {
		if alTruthy(u8) {
			ok := xaAirH2lGuard(
				"l.ule",
				[]any{[]any{alSym("var"), alHead(raw)}, []any{alSym("imm-i"), 255}},
				fail,
				src,
				alTail(raw),
			)
			return xaAirH2lEmitFresh(
				"i8",
				"l.trunc",
				[]any{[]any{alSym("imm-type"), "i8"}, []any{alSym("var"), alHead(raw)}},
				ok,
			)
		} else {
			return raw
		}
	}()
	s7 := xaAirH2lEmitFacts(
		nil,
		"l.storex",
		[]any{
			[]any{alSym("imm-type"), ty},
			v,
			[]any{alSym("var"), alHead(i)},
			[]any{alSym("imm-i"), func() any { if alTruthy(u8) { return 1 }; return 8 }()},
			[]any{alSym("imm-i"), 11},
			[]any{alSym("var"), alHead(lane)},
		},
		nil,
		nil,
		alTail(lane),
	)
	s8 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{xaAirVOpArg1(v)}, src), s7)
	s9 := xaAirH2lOpenBlk(fail, nil, []any{"cold"}, s8)
	ret := xaAirH2lEmitFresh("val", "call.rt", args, s9)
	s10 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{alHead(ret)}, src), alTail(ret))
	return xaAirH2lOpenBlk(alHead(join), []any{[]any{dst, "val", nil}}, nil, s10)
}

// Inline certified affine `strbuf-push-byte!` updates for nursery-resident builders with spare capacity.
// Old-space, full, sandboxed, and ill-typed calls branch to the cold `rt_fbip_strbuf_push_byte` slow path.
// local
func xaAirH2lEmitStrbufPushByte(args any, kf any, dst any, st any) any {
	sbOp := nth(1, args)
	bOp := nth(2, args)
	src := xaAirH2lStSrc(st)
	slow := xaAirH2lFreshBlk(st)
	fail := alHead(slow)
	join := xaAirH2lFreshBlk(alTail(slow))
	sbm := xaAirH2lEmitFresh(
		"i64",
		"l.tc.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
		alTail(join),
	)
	s0 := xaAirH2lGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(sbm)}, []any{alSym("imm-i"), 2}},
		fail,
		src,
		alTail(sbm),
	)
	s1 := xaAirH2lEmitSubtagGuard(sbOp, 208, fail, src, s0)
	s2 := func() any { if alTruthy(kf) { return s1 }; return xaAirH2lEmitFixGuard(bOp, fail, src, s1) }()
	vw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{sbOp}, s2)
	obj := xaAirH2lEmitFresh(
		"i64",
		"l.sub",
		[]any{[]any{alSym("var"), alHead(vw)}, []any{alSym("imm-i"), 5}},
		alTail(vw),
	)
	owner := xaAirH2lEmitFresh(
		"i64",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_w1d_in_nursery"}, []any{alSym("var"), alHead(obj)}},
		alTail(obj),
	)
	s3 := xaAirH2lGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(owner)}, []any{alSym("imm-i"), 0}},
		fail,
		src,
		alTail(owner),
	)
	nr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sbOp, []any{alSym("imm-i"), 3}},
		s3,
	)
	capr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sbOp, []any{alSym("imm-i"), 11}},
		alTail(nr),
	)
	s4 := xaAirH2lGuard(
		"l.ult",
		[]any{[]any{alSym("var"), alHead(nr)}, []any{alSym("var"), alHead(capr)}},
		fail,
		src,
		alTail(capr),
	)
	bw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{bOp}, s4)
	raw := xaAirH2lEmitFresh(
		"i64",
		"l.sar",
		[]any{[]any{alSym("var"), alHead(bw)}, []any{alSym("imm-i"), 3}},
		alTail(bw),
	)
	b8 := xaAirH2lEmitFresh(
		"i8",
		"l.trunc",
		[]any{[]any{alSym("imm-type"), "i8"}, []any{alSym("var"), alHead(raw)}},
		alTail(raw),
	)
	s5 := xaAirH2lEmitFacts(
		nil,
		"l.storex",
		[]any{
			[]any{alSym("imm-type"), "i8"},
			sbOp,
			[]any{alSym("var"), alHead(nr)},
			[]any{alSym("imm-i"), 1},
			[]any{alSym("imm-i"), 19},
			[]any{alSym("var"), alHead(b8)},
		},
		nil,
		nil,
		alTail(b8),
	)
	n1 := xaAirH2lEmitFresh(
		"i64",
		"l.add",
		[]any{[]any{alSym("var"), alHead(nr)}, []any{alSym("imm-i"), 1}},
		s5,
	)
	s6 := xaAirH2lEmitFacts(
		nil,
		"l.store",
		[]any{
			[]any{alSym("imm-type"), "i64"},
			sbOp,
			[]any{alSym("imm-i"), 3},
			[]any{alSym("var"), alHead(n1)},
		},
		nil,
		nil,
		alTail(n1),
	)
	s7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{xaAirVOpArg1(sbOp)}, src), s6)
	s8 := xaAirH2lOpenBlk(fail, nil, []any{"cold"}, s7)
	ret := xaAirH2lEmitFresh("val", "call.rt", args, s8)
	s9 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{alHead(ret)}, src), alTail(ret))
	return xaAirH2lOpenBlk(alHead(join), []any{[]any{dst, "val", nil}}, nil, s9)
}

// Lower a length read whose exact value a dominating fact proved (a `len == N` guard edge, or an
// `h.vec.new` of `N` elements) as that fixnum constant: no header load at all. Alien vectors never change
// length, so the fact holds for every later read of the same value.
func xaAirH2lEmitConstLen(nlen any, dst any, st any) any {
	return xaAirH2lEmitDst(dst, "val", "h.const", []any{[]any{alSym("imm-i"), nlen}}, nil, st)
}

// Lower the length of a typed vector or map (`rt_b_len` on a known one, `rt_b_i64_vec_len`, `rt_b_f64_vec_len`) inline
// as the element count at +3, the runtime's own formula. Unless `known`, the tag-5/subtag-`sub` check comes first and a
// mismatch calls `rtn` (cold) for its result or error.
func xaAirH2lEmitTvecLen(xOp any, sub any, known any, rtn any, dst any, st any) any {
	if alTruthy(known) {
		lr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 3}},
			st,
		)
		shr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(lr)}, []any{alSym("imm-i"), 3}},
			alTail(lr),
		)
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(shr)}},
			[]any{[]any{"tag0", true}},
			alTail(shr),
		)
	} else {
		src := xaAirH2lStSrc(st)
		brs := xaAirH2lFreshBlk(st)
		sblk := alHead(brs)
		brj := xaAirH2lFreshBlk(alTail(brs))
		jblk := alHead(brj)
		st1 := xaAirH2lEmitSubtagGuard(xOp, sub, sblk, src, alTail(brj))
		lr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 3}},
			st1,
		)
		shr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(lr)}, []any{alSym("imm-i"), 3}},
			alTail(lr),
		)
		fwr := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(shr)}},
			[]any{[]any{"tag0", true}},
			alTail(shr),
		)
		st2 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
		st3 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st2)
		svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtn}, xOp}, st3)
		st4 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st4)
	}
}

// Lower an element read of an `f64-vec` (`ek` 'f64) or `i64-vec` ('i64) inline: fixnum index, unsigned bounds check
// against the count at +3, raw element load at +11 (the runtime routines' fast path). Every other case calls `rtn`
// (cold): an unproven kind (`known` nil) failing the subtag check, a negative or out-of-range index, and an i64 element
// outside the fixnum range. An f64 element joins unboxed into `f64-unbox-map`, boxed unless the box is elided.
// `inb` (a constant index the vector-shape pass proved below a dominating exact or minimum length, see
// `xa-air-h2l-vs-inb-p`) drops the bounds check entirely; with a proven kind and an f64 element that leaves a
// single raw load with no cold path at all.
func xaAirH2lEmitTvecRef(ek any, rtn any, xOp any, iOp any, known any, constK any, knownFix any, inb any, dst any, facts any, attrs any, st any) any {
	if (alTruthy(inb) && alTruthy(known) && (!(constK == nil)) && alEq(ek, alSym("f64"))) {
		er := xaAirH2lEmitFresh(
			"f64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "f64"}, xOp, []any{alSym("imm-i"), (11 + (8 * constK))}},
			st,
		)
		return alTail(xaAirH2lBoxF64To(alHead(er), dst, facts, attrs, alTail(er)))
	} else {
		return xaAirH2lEmitTvecRefChk(ek, rtn, xOp, iOp, known, constK, knownFix, inb, dst, facts, attrs, st)
	}
}

// Emit the checked form of a typed element read (see `xa-air-h2l-emit-tvec-ref`), skipping only the bounds
// comparison when `inb` proves the constant index is inside the vector's length.
func xaAirH2lEmitTvecRefChk(ek any, rtn any, xOp any, iOp any, known any, constK any, knownFix any, inb any, dst any, facts any, attrs any, st any) any {
	src := xaAirH2lStSrc(st)
	brs := xaAirH2lFreshBlk(st)
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	st1 := func() any {
		if alTruthy(known) {
			return alTail(brj)
		} else {
			return xaAirH2lEmitSubtagGuard(
				xOp,
				func() any { if alEq(ek, alSym("f64")) { return 56 }; return 136 }(),
				sblk,
				src,
				alTail(brj),
			)
		}
	}()
	st2 := func() any { if ((!(constK == nil)) || alTruthy(knownFix)) { return st1 }; return xaAirH2lEmitFixGuard(iOp, sblk, src, st1) }()
	uir := func() any {
		if (!(constK == nil)) {
			return alCons([]any{alSym("imm-i"), constK}, st2)
		} else {
			wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{iOp}, st2)
			sr := xaAirH2lEmitFresh(
				"i64",
				"l.sar",
				[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 3}},
				alTail(wir),
			)
			return alCons([]any{alSym("var"), alHead(sr)}, alTail(sr))
		}
	}()
	uiOp := alHead(uir)
	bce := alAnd(inb, func() any { return (!(constK == nil)) })
	st3 := func() any {
		if alTruthy(bce) {
			return alTail(uir)
		} else {
			lr := xaAirH2lEmitFresh(
				"i64",
				"l.load",
				[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 3}},
				alTail(uir),
			)
			bndr := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), alHead(lr)}}, alTail(lr))
			brf := xaAirH2lFreshBlk(alTail(bndr))
			__th_1 := alTail(brf)
			__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(bndr), alHead(brf), nil, sblk, nil, src), __th_1)
			return xaAirH2lOpenBlk(alHead(brf), nil, nil, __th_2)
		}
	}()
	ety := func() any { if alEq(ek, alSym("f64")) { return "f64" }; return "i64" }()
	er := func() any {
		if (!(constK == nil)) {
			return xaAirH2lEmitFresh(
				ety,
				"l.load",
				[]any{[]any{alSym("imm-type"), ety}, xOp, []any{alSym("imm-i"), (11 + (8 * constK))}},
				st3,
			)
		} else {
			return xaAirH2lEmitFresh(
				ety,
				"l.loadx",
				[]any{
					[]any{alSym("imm-type"), ety},
					xOp,
					uiOp,
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 11},
				},
				st3,
			)
		}
	}()
	if alEq(ek, alSym("f64")) {
		st4 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(er)}, src), alTail(er))
		st5 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st4)
		svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtn}, xOp, iOp}, st5)
		uvr := xaAirH2lEmitFresh(
			"f64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_f64_unbox"}, []any{alSym("var"), alHead(svr)}},
			alTail(svr),
		)
		st6 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(uvr)}, src), alTail(uvr))
		fvr := xaAirH2lFreshVal(st6)
		st7 := xaAirH2lOpenBlk(jblk, []any{[]any{alHead(fvr), "f64", nil}}, nil, alTail(fvr))
		return alTail(xaAirH2lBoxF64To(alHead(fvr), dst, facts, attrs, st7))
	} else {
		sxr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(er)}, []any{alSym("imm-i"), 3}},
			alTail(er),
		)
		bxr := xaAirH2lEmitFresh(
			"i64",
			"l.sar",
			[]any{[]any{alSym("var"), alHead(sxr)}, []any{alSym("imm-i"), 3}},
			alTail(sxr),
		)
		okr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(bxr)}, []any{alSym("var"), alHead(er)}},
			alTail(bxr),
		)
		bro := xaAirH2lFreshBlk(alTail(okr))
		st4 := func() any {
			__th_1 := alTail(bro)
			__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(okr), alHead(bro), nil, sblk, nil, src), __th_1)
			return xaAirH2lOpenBlk(alHead(bro), nil, nil, __th_2)
		}()
		fwr := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sxr)}},
			[]any{[]any{"tag0", true}},
			st4,
		)
		st5 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
		st6 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st5)
		svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtn}, xOp, iOp}, st6)
		st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st7)
	}
}

// True when argument `j` of an instruction is known to have `kind`: its `kJ` attribute value `ak`, or the kind map
// entry of the operand before or after substitution.
func xaAirH2lArgKindP(j any, ak any, origArgs any, args any, kmap any, kind any) any {
	return alOr(
		alEqual(ak, kind),
		func() any {
			return alOr(
				alAnd(
					(j < xaListLen(origArgs)),
					func() any {
						return xaAirH2lOpIsKindP(nth(j, origArgs), kmap, kind)
					},
				),
				func() any {
					return alAnd((j < xaListLen(args)), func() any { return xaAirH2lOpIsKindP(nth(j, args), kmap, kind) })
				},
			)
		},
	)
}

// Typed element read lowered by `xa-air-h2l-emit-tvec-ref`: 'f64 or 'i64 for an explicit `f64-vec-ref`/`i64-vec-ref`
// or an `at` on a vector known to be an `f64-vec`/`i64-vec`, else nil. The f64 box-elision scan uses it too, so the
// reads it lets join unboxed are exactly the ones lowered that way.
func xaAirH2lTvecRefKind(cname any, args any, origArgs any, dsts any, attrs any, kmap any, valtbl any) any {
	if (!((alEqual(cname, "rt_b_at") ||
			alEqual(cname, "rt_b_f64_vec_ref") ||
			alEqual(cname, "rt_b_i64_vec_ref")) &&
		(xaListLen(args) == 3) &&
		pairp(dsts) &&
		(alTail(dsts) == nil) &&
		(!(nth(0, alHead(dsts)) == nil)) &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
		alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
		alEqual(xaAirVOpType(nth(2, args), valtbl), "val"))) {
		return nil
	} else if alEqual(cname, "rt_b_f64_vec_ref") {
		return alSym("f64")
	} else if alEqual(cname, "rt_b_i64_vec_ref") {
		return alSym("i64")
	} else {
		ak1h := xaAirVGetAttr(attrs, "k1")
		ak1 := func() any { if (ak1h == nil) { return nil }; return alTail(ak1h) }()
		if alTruthy(xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "f64-vec")) {
			return alSym("f64")
		} else if alTruthy(xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "i64-vec")) {
			return alSym("i64")
		} else {
			return nil
		}
	}
}

// Header subtag of a typed vector or map kind whose length `rt_b_len` reads at +3, else nil.
func xaAirH2lTlenSubtag(k any) any {
	if alEqual(k, "i64-vec") {
		return 136
	} else if alEqual(k, "f64-vec") {
		return 56
	} else if alEqual(k, "f32-vec") {
		return 88
	} else if alEqual(k, "i32-vec") {
		return 184
	} else if alEqual(k, "u8-vec") {
		return 248
	} else if alEqual(k, "map") {
		return 168
	} else {
		return nil
	}
}

// Proven typed vector or map kind (`xa-air-h2l-tlen-subtag`) of argument `j`, else nil.
func xaAirH2lArgTlenKind(j any, ak any, origArgs any, args any, kmap any) any {
	oa := func() any { if (j < xaListLen(origArgs)) { return nth(j, origArgs) }; return nil }()
	a := func() any { if (j < xaListLen(args)) { return nth(j, args) }; return nil }()
	ko := func() any { if ((!(oa == nil)) && alEq(xaAirVOpTag(oa), alSym("var"))) { return xaSbGetVal(xaAirVOpArg1(oa), kmap) }; return nil }()
	ka := func() any { if ((!(a == nil)) && alEq(xaAirVOpTag(a), alSym("var"))) { return xaSbGetVal(xaAirVOpArg1(a), kmap) }; return nil }()
	if (!(xaAirH2lTlenSubtag(ak) == nil)) {
		return ak
	} else if (!(xaAirH2lTlenSubtag(ko) == nil)) {
		return ko
	} else if (!(xaAirH2lTlenSubtag(ka) == nil)) {
		return ka
	} else {
		return nil
	}
}

// Lower `(nth k lst)` for a constant 0 <= k <= 3 inline: k pair-guarded cdr steps then a pair-guarded car, any
// non-pair yielding nil, exactly rt_b_nth's walk for a non-negative fixnum index; no allocation or call.
func xaAirH2lEmitNth(k any, lstOp any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	brn := xaAirH2lFreshBlk(st)
	nblk := alHead(brn)
	brj := xaAirH2lFreshBlk(alTail(brn))
	jblk := alHead(brj)
	r := xaAirH2lNthSteps(k, lstOp, nblk, src, alTail(brj))
	lr := xaAirH2lEmitFresh(
		"val",
		"l.load",
		[]any{[]any{alSym("imm-type"), "val"}, alHead(r), []any{alSym("imm-i"), 7}},
		alTail(r),
	)
	st1 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(lr)}, src), alTail(lr))
	st2 := xaAirH2lOpenBlk(nblk, nil, nil, st1)
	rnr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-nil")}}, st2)
	__th_1 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(rnr)}, src), alTail(rnr))
	return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, __th_1)
}

// Emit the pair guard on `cur-op` (a non-pair jumps to `nblk`) and, while `k` > 0, a cdr step; returns the operand
// known to be a pair, with the state positioned after its guard.
func xaAirH2lNthSteps(k any, curOp any, nblk any, src any, st any) any {
	wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{curOp}, st)
	tgr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
		alTail(wr),
	)
	ipr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 1}},
		alTail(tgr),
	)
	brp := xaAirH2lFreshBlk(alTail(ipr))
	st1 := func() any {
		__th_1 := alTail(brp)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ipr), alHead(brp), nil, nblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(alHead(brp), nil, nil, __th_2)
	}()
	if (k == 0) {
		return alCons(curOp, st1)
	} else {
		dr := xaAirH2lEmitFresh(
			"val",
			"l.load",
			[]any{[]any{alSym("imm-type"), "val"}, curOp, []any{alSym("imm-i"), 15}},
			st1,
		)
		return xaAirH2lNthSteps(alWrap((k - 1)), []any{alSym("var"), alHead(dr)}, nblk, src, alTail(dr))
	}
}

// Inline vec.new / vec.len / vec.ref / str.len / str.byte
// Emit sequential `l.store` instructions writing vector element operands at byte offsets `16 + 8*i`.
func xaAirH2lStoreVecElems(p any, elems any, idx any, st any) any {
	if (elems == nil) {
		return st
	} else {
		st1 := xaAirH2lEmit(
			nil,
			"l.store",
			[]any{
				[]any{alSym("imm-type"), "val"},
				[]any{alSym("var"), p},
				[]any{alSym("imm-i"), alWrap((16 + alWrap((idx * 8))))},
				alHead(elems),
			},
			nil,
			st,
		)
		return xaAirH2lStoreVecElems(p, alTail(elems), alWrap((idx + 1)), st1)
	}
}

// Lower small `h.vec.new` (<= 12 elems) inline via `l.alloc` (subtag 104), length store at offset 8,
// element stores, and tag 5.
func xaAirH2lEmitVecNew(args any, dst any, facts any, attrs any, st any) any {
	n := xaListLen(args)
	totb := alWrap((16 + alWrap((n * 8))))
	hdr := alWrap((alWrap((totb * 256)) + 104))
	pr := xaAirH2lEmitFresh(
		"ptr",
		"l.alloc",
		[]any{[]any{alSym("imm-i"), totb}, []any{alSym("imm-i"), hdr}},
		st,
	)
	p := alHead(pr)
	__th_1 := xaAirH2lEmit(
		nil,
		"l.store",
		[]any{
			[]any{alSym("imm-type"), "i64"},
			[]any{alSym("var"), p},
			[]any{alSym("imm-i"), 8},
			[]any{alSym("imm-i"), n},
		},
		nil,
		alTail(pr),
	)
	__th_2 := xaAirH2lStoreVecElems(p, args, 0, __th_1)
	return xaAirH2lEmitFacts(
		[]any{[]any{dst, "val"}},
		"l.tag",
		[]any{[]any{alSym("var"), p}, []any{alSym("imm-i"), 5}},
		facts,
		attrs,
		__th_2,
	)
}

// Lower `rt_b_numberp` inline as `(tag == 0 || tag == 6)` (fixnum or bigint, excluding f64) into a
// boolean `val` via `l.select` so AIR-L jump-threading eliminates the select in branch positions.
func xaAirH2lEmitNumberp(xOp any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st)
	tr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
		alTail(wr),
	)
	tg := alHead(tr)
	f0r := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), tg}, []any{alSym("imm-i"), 0}},
		alTail(tr),
	)
	is0 := alHead(f0r)
	br6 := xaAirH2lFreshBlk(alTail(f0r))
	b6 := alHead(br6)
	brj := xaAirH2lFreshBlk(alTail(br6))
	jblk := alHead(brj)
	st1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(is0, jblk, []any{is0}, b6, nil, src), alTail(brj))
	st2 := xaAirH2lOpenBlk(b6, nil, nil, st1)
	f6r := xaAirH2lEmitFresh("b1", "l.eq", []any{[]any{alSym("var"), tg}, []any{alSym("imm-i"), 6}}, st2)
	st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(f6r)}, src), alTail(f6r))
	vr := xaAirH2lFreshVal(st3)
	rv := alHead(vr)
	st4 := xaAirH2lOpenBlk(jblk, []any{[]any{rv, "b1", nil}}, nil, alTail(vr))
	tvr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-t")}}, st4)
	nvr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-nil")}}, alTail(tvr))
	return xaAirH2lEmitDst(
		dst,
		"val",
		"l.select",
		[]any{
			[]any{alSym("var"), rv},
			[]any{alSym("var"), alHead(tvr)},
			[]any{alSym("var"), alHead(nvr)},
		},
		nil,
		alTail(nvr),
	)
}

// Lower `h.vec.len` inline for known `h.vec.new` (direct load), known `vec` (subtag 104 vs raw-struct
// 120/152 with zero runtime fallback), or general values falling back to `rt_b_vec_len`.
func xaAirH2lEmitVecLen(vOp any, dst any, knownVecNew any, knownVec any, st any) any {
	if alTruthy(knownVecNew) {
		lr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, vOp, []any{alSym("imm-i"), 3}},
			st,
		)
		shr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(lr)}, []any{alSym("imm-i"), 3}},
			alTail(lr),
		)
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(shr)}},
			[]any{[]any{"tag0", true}},
			alTail(shr),
		)
	} else if alTruthy(knownVec) {
		src := xaAirH2lStSrc(st)
		hr := xaAirH2lVsHdr(vOp, st)
		isr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(hr)}, []any{alSym("imm-i"), 104}},
			alTail(hr),
		)
		brf := xaAirH2lFreshBlk(alTail(isr))
		fblk := alHead(brf)
		brrb := xaAirH2lFreshBlk(alTail(brf))
		rblk := alHead(brrb)
		brj := xaAirH2lFreshBlk(alTail(brrb))
		jblk := alHead(brj)
		st1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), fblk, nil, rblk, nil, src), alTail(brj))
		st2 := xaAirH2lOpenBlk(fblk, nil, nil, st1)
		lr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, vOp, []any{alSym("imm-i"), 3}},
			st2,
		)
		shr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(lr)}, []any{alSym("imm-i"), 3}},
			alTail(lr),
		)
		fwr := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(shr)}},
			[]any{[]any{"tag0", true}},
			alTail(shr),
		)
		st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
		st4 := xaAirH2lOpenBlk(rblk, nil, []any{"cold"}, st3)
		hdrr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, vOp, []any{alSym("imm-i"), -5}},
			st4,
		)
		szr := xaAirH2lEmitFresh(
			"i64",
			"l.shr",
			[]any{[]any{alSym("var"), alHead(hdrr)}, []any{alSym("imm-i"), 8}},
			alTail(hdrr),
		)
		sub8 := xaAirH2lEmitFresh(
			"i64",
			"l.sub",
			[]any{[]any{alSym("var"), alHead(szr)}, []any{alSym("imm-i"), 8}},
			alTail(szr),
		)
		fwr0 := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sub8)}},
			[]any{[]any{"tag0", true}},
			alTail(sub8),
		)
		st5 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr0)}, src), alTail(fwr0))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st5)
	} else {
		src := xaAirH2lStSrc(st)
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{vOp}, st)
		tgr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
			alTail(wr),
		)
		i5r := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 5}},
			alTail(tgr),
		)
		brh := xaAirH2lFreshBlk(alTail(i5r))
		hblk := alHead(brh)
		brr := xaAirH2lFreshBlk(alTail(brh))
		rcblk := alHead(brr)
		brr2 := xaAirH2lFreshBlk(alTail(brr))
		rc2blk := alHead(brr2)
		brrb := xaAirH2lFreshBlk(alTail(brr2))
		rblk := alHead(brrb)
		brf := xaAirH2lFreshBlk(alTail(brrb))
		fblk := alHead(brf)
		brs := xaAirH2lFreshBlk(alTail(brf))
		sblk := alHead(brs)
		brj := xaAirH2lFreshBlk(alTail(brs))
		jblk := alHead(brj)
		st1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i5r), hblk, nil, sblk, nil, src), alTail(brj))
		st2 := xaAirH2lOpenBlk(hblk, nil, nil, st1)
		hdrr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, vOp, []any{alSym("imm-i"), -5}},
			st2,
		)
		subr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(hdrr)}, []any{alSym("imm-i"), 248}},
			alTail(hdrr),
		)
		isr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 104}},
			alTail(subr),
		)
		st2a := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), fblk, nil, rcblk, nil, src), alTail(isr))
		st2b := xaAirH2lOpenBlk(rcblk, nil, nil, st2a)
		i120r := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 120}},
			st2b,
		)
		st2b2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i120r), rblk, nil, rc2blk, nil, src), alTail(i120r))
		st2b3 := xaAirH2lOpenBlk(rc2blk, nil, nil, st2b2)
		i152r := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 152}},
			st2b3,
		)
		st2c := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i152r), rblk, nil, sblk, nil, src), alTail(i152r))
		st2d := xaAirH2lOpenBlk(rblk, nil, nil, st2c)
		szr := xaAirH2lEmitFresh(
			"i64",
			"l.shr",
			[]any{[]any{alSym("var"), alHead(hdrr)}, []any{alSym("imm-i"), 8}},
			st2d,
		)
		sub8 := xaAirH2lEmitFresh(
			"i64",
			"l.sub",
			[]any{[]any{alSym("var"), alHead(szr)}, []any{alSym("imm-i"), 8}},
			alTail(szr),
		)
		fwr0 := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sub8)}},
			[]any{[]any{"tag0", true}},
			alTail(sub8),
		)
		st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr0)}, src), alTail(fwr0))
		st4 := xaAirH2lOpenBlk(fblk, nil, nil, st3)
		lr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, vOp, []any{alSym("imm-i"), 3}},
			st4,
		)
		shr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(lr)}, []any{alSym("imm-i"), 3}},
			alTail(lr),
		)
		fwr := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(shr)}},
			[]any{[]any{"tag0", true}},
			alTail(shr),
		)
		st5 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
		st6 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st5)
		svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), "rt_b_vec_len"}, vOp}, st6)
		st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st7)
	}
}

// Re-box an unboxed `i64` index operand as a tagged fixnum `val` for slow-path runtime calls, clamping
// overflowing indices out of bounds.
func xaAirH2lBoxI64Idx(idxOp any, st any) any {
	if alEq(xaAirVOpTag(idxOp), alSym("imm-i")) {
		n := xaAirVOpArg1(idxOp)
		sn := func() any { if (numberp(n) && (!f64p(n)) && alTruthy(xaAirLFixnumFits(n))) { return n }; return 1152921504606846975 }()
		cr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-i"), sn}}, st)
		return alCons([]any{alSym("var"), alHead(cr)}, alTail(cr))
	} else {
		shvr := xaAirH2lFreshVal(st)
		ovvr := xaAirH2lFreshVal(alTail(shvr))
		st1 := xaAirH2lEmit(
			[]any{[]any{alHead(shvr), "i64"}, []any{alHead(ovvr), "b1"}},
			"l.mul.ovf",
			[]any{idxOp, []any{alSym("imm-i"), 8}},
			nil,
			alTail(ovvr),
		)
		selr := xaAirH2lEmitFresh(
			"i64",
			"l.select",
			[]any{
				[]any{alSym("var"), alHead(ovvr)},
				[]any{alSym("imm-i"), 9223372036854775800},
				[]any{alSym("var"), alHead(shvr)},
			},
			st1,
		)
		fwr := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(selr)}},
			[]any{[]any{"tag0", true}},
			alTail(selr),
		)
		return alCons([]any{alSym("var"), alHead(fwr)}, alTail(fwr))
	}
}

// Lower `h.vec.ref` into inline tag/subtag/bounds checks and `l.load`/`l.loadx` (emitting a single `l.load`
// with zero extra blocks when known plain subtag-104 vec + proven in-bounds constant index, skipping tag-5
// checks when `known-vec`, trapping `bounds` directly for known-nonneg constant OOB, and omitting cold
// `rt_b_vec_ref` when unreachable).
func xaAirH2lEmitVecRef(vOp any, idxOp any, isI64Idx any, knownFixIdx any, knownVecNew any, knownVec any, constK any, dst any, st any) any {
	inb := alAnd((!(constK == nil)), func() any { return xaAirH2lVsInbP(dst, st) })
	if (alTruthy(knownVecNew) && alTruthy(inb)) {
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.load",
			[]any{[]any{alSym("imm-type"), "val"}, vOp, []any{alSym("imm-i"), (11 + (8 * constK))}},
			nil,
			st,
		)
	} else {
		src := xaAirH2lStSrc(st)
		hasConstK := (!(constK == nil))
		idxKnown := alOr(isI64Idx, func() any { return alOr(knownFixIdx, func() any { return hasConstK }) })
		noSblk := alOr(
			alAnd(knownVecNew, func() any { return hasConstK }),
			func() any {
				return alAnd(knownVec, func() any { return alAnd(hasConstK, func() any { return (constK == 0) }) })
			},
		)
		brf := xaAirH2lFreshBlk(st)
		fblk := alHead(brf)
		brs := func() any { if alTruthy(noSblk) { return alCons(nil, alTail(brf)) }; return xaAirH2lFreshBlk(alTail(brf)) }()
		sblk := alHead(brs)
		brj := xaAirH2lFreshBlk(alTail(brs))
		jblk := alHead(brj)
		st1 := alTail(brj)
		st4 := func() any {
			if alTruthy(knownVecNew) {
				if alTruthy(idxKnown) {
					return st1
				} else {
					brl := xaAirH2lFreshBlk(st1)
					lblk := alHead(brl)
					wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, alTail(brl))
					itr := xaAirH2lEmitFresh(
						"i64",
						"l.and",
						[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
						alTail(wir),
					)
					ifr := xaAirH2lEmitFresh(
						"b1",
						"l.eq",
						[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
						alTail(itr),
					)
					s0 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), lblk, nil, sblk, nil, src), alTail(ifr))
					return xaAirH2lOpenBlk(lblk, nil, nil, s0)
				}
			} else if alTruthy(knownVec) {
				brl := xaAirH2lFreshBlk(st1)
				lblk := alHead(brl)
				hr := xaAirH2lVsHdr(vOp, alTail(brl))
				isr := xaAirH2lEmitFresh(
					"b1",
					"l.eq",
					[]any{[]any{alSym("var"), alHead(hr)}, []any{alSym("imm-i"), 104}},
					alTail(hr),
				)
				s2 := func() any {
					if (alTruthy(hasConstK) && (constK == 0)) {
						br0 := xaAirH2lFreshBlk(alTail(isr))
						r0blk := alHead(br0)
						s2a := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), lblk, nil, r0blk, nil, src), alTail(br0))
						s2d := xaAirH2lOpenBlk(r0blk, nil, []any{"cold"}, s2a)
						er0 := xaAirH2lEmitFresh(
							"val",
							"l.load",
							[]any{[]any{alSym("imm-type"), "val"}, vOp, []any{alSym("imm-i"), 3}},
							s2d,
						)
						return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(er0)}, src), alTail(er0))
					} else if alTruthy(idxKnown) {
						return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), lblk, nil, sblk, nil, src), alTail(isr))
					} else {
						brix := xaAirH2lFreshBlk(alTail(isr))
						ixblk := alHead(brix)
						s2a := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), ixblk, nil, sblk, nil, src), alTail(brix))
						s2b := xaAirH2lOpenBlk(ixblk, nil, nil, s2a)
						wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, s2b)
						itr := xaAirH2lEmitFresh(
							"i64",
							"l.and",
							[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
							alTail(wir),
						)
						ifr := xaAirH2lEmitFresh(
							"b1",
							"l.eq",
							[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
							alTail(itr),
						)
						return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), lblk, nil, sblk, nil, src), alTail(ifr))
					}
				}()
				return xaAirH2lOpenBlk(lblk, nil, nil, s2)
			} else {
				wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{vOp}, st1)
				tgr := xaAirH2lEmitFresh(
					"i64",
					"l.and",
					[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
					alTail(wr),
				)
				i5r := xaAirH2lEmitFresh(
					"b1",
					"l.eq",
					[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 5}},
					alTail(tgr),
				)
				brh := xaAirH2lFreshBlk(alTail(i5r))
				hblk := alHead(brh)
				brl := xaAirH2lFreshBlk(alTail(brh))
				lblk := alHead(brl)
				s0 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i5r), hblk, nil, sblk, nil, src), alTail(brl))
				s1 := xaAirH2lOpenBlk(hblk, nil, nil, s0)
				hdrr := xaAirH2lEmitFresh(
					"i64",
					"l.load",
					[]any{[]any{alSym("imm-type"), "i64"}, vOp, []any{alSym("imm-i"), -5}},
					s1,
				)
				subr := xaAirH2lEmitFresh(
					"i64",
					"l.and",
					[]any{[]any{alSym("var"), alHead(hdrr)}, []any{alSym("imm-i"), 248}},
					alTail(hdrr),
				)
				isr := xaAirH2lEmitFresh(
					"b1",
					"l.eq",
					[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 104}},
					alTail(subr),
				)
				s2 := func() any {
					if (alTruthy(hasConstK) && (constK == 0)) {
						brr := xaAirH2lFreshBlk(alTail(isr))
						rchkBlk := alHead(brr)
						brr2 := xaAirH2lFreshBlk(alTail(brr))
						rchk2Blk := alHead(brr2)
						br0 := xaAirH2lFreshBlk(alTail(brr2))
						r0blk := alHead(br0)
						s2a := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), lblk, nil, rchkBlk, nil, src), alTail(br0))
						s2b := xaAirH2lOpenBlk(rchkBlk, nil, nil, s2a)
						i120r := xaAirH2lEmitFresh(
							"b1",
							"l.eq",
							[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 120}},
							s2b,
						)
						s2b2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i120r), r0blk, nil, rchk2Blk, nil, src), alTail(i120r))
						s2b3 := xaAirH2lOpenBlk(rchk2Blk, nil, nil, s2b2)
						i152r := xaAirH2lEmitFresh(
							"b1",
							"l.eq",
							[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 152}},
							s2b3,
						)
						s2c := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i152r), r0blk, nil, sblk, nil, src), alTail(i152r))
						s2d := xaAirH2lOpenBlk(r0blk, nil, nil, s2c)
						er0 := xaAirH2lEmitFresh(
							"val",
							"l.load",
							[]any{[]any{alSym("imm-type"), "val"}, vOp, []any{alSym("imm-i"), 3}},
							s2d,
						)
						return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(er0)}, src), alTail(er0))
					} else if alTruthy(idxKnown) {
						return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), lblk, nil, sblk, nil, src), alTail(isr))
					} else {
						brix := xaAirH2lFreshBlk(alTail(isr))
						ixblk := alHead(brix)
						s2a := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), ixblk, nil, sblk, nil, src), alTail(brix))
						s2b := xaAirH2lOpenBlk(ixblk, nil, nil, s2a)
						wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, s2b)
						itr := xaAirH2lEmitFresh(
							"i64",
							"l.and",
							[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
							alTail(wir),
						)
						ifr := xaAirH2lEmitFresh(
							"b1",
							"l.eq",
							[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
							alTail(itr),
						)
						return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), lblk, nil, sblk, nil, src), alTail(ifr))
					}
				}()
				return xaAirH2lOpenBlk(lblk, nil, nil, s2)
			}
		}()
		uir := func() any {
			if alTruthy(hasConstK) {
				return alCons([]any{alSym("imm-i"), constK}, st4)
			} else if alTruthy(isI64Idx) {
				return alCons(idxOp, st4)
			} else {
				wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, st4)
				sr := xaAirH2lEmitFresh(
					"i64",
					"l.sar",
					[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 3}},
					alTail(wir),
				)
				return alCons([]any{alSym("var"), alHead(sr)}, alTail(sr))
			}
		}()
		uiOp := alHead(uir)
		st6 := func() any {
			if alTruthy(inb) {
				return alTail(uir)
			} else {
				lr := xaAirH2lEmitFresh(
					"i64",
					"l.load",
					[]any{[]any{alSym("imm-type"), "i64"}, vOp, []any{alSym("imm-i"), 3}},
					alTail(uir),
				)
				bndr := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), alHead(lr)}}, alTail(lr))
				st5 := func() any {
					if alTruthy(hasConstK) {
						brt := xaAirH2lEnsureTypeTrapBlk("bounds", src, alTail(bndr))
						tblk := alHead(brt)
						__th_1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(bndr), fblk, nil, tblk, nil, src), alTail(brt))
						return xaAirH2lFinishLocalTrapBlk("bounds", tblk, src, __th_1)
					} else {
						return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(bndr), fblk, nil, sblk, nil, src), alTail(bndr))
					}
				}()
				return xaAirH2lOpenBlk(fblk, nil, nil, st5)
			}
		}()
		er := func() any {
			if alTruthy(hasConstK) {
				return xaAirH2lEmitFresh(
					"val",
					"l.load",
					[]any{[]any{alSym("imm-type"), "val"}, vOp, []any{alSym("imm-i"), (11 + (8 * constK))}},
					st6,
				)
			} else {
				return xaAirH2lEmitFresh(
					"val",
					"l.loadx",
					[]any{
						[]any{alSym("imm-type"), "val"},
						vOp,
						uiOp,
						[]any{alSym("imm-i"), 8},
						[]any{alSym("imm-i"), 11},
					},
					st6,
				)
			}
		}()
		st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(er)}, src), alTail(er))
		st9 := func() any {
			if alTruthy(noSblk) {
				return st7
			} else {
				st8 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st7)
				boxr := func() any { if alTruthy(isI64Idx) { return xaAirH2lBoxI64Idx(idxOp, st8) }; return alCons(idxOp, st8) }()
				svr := xaAirH2lEmitFresh(
					"val",
					"call.rt",
					[]any{[]any{alSym("imm-sym"), "rt_b_vec_ref"}, vOp, alHead(boxr)},
					alTail(boxr),
				)
				return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
			}
		}()
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st9)
	}
}

// Lower `h.str.len` into a direct offset-6 length load shifted to fixnum when known-string, or tag-2
// check with cold `rt_b_string_length` fallback.
func xaAirH2lEmitStrLen(sOp any, dst any, knownStr any, st any) any {
	if alTruthy(knownStr) {
		lr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, sOp, []any{alSym("imm-i"), 6}},
			st,
		)
		shr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(lr)}, []any{alSym("imm-i"), 3}},
			alTail(lr),
		)
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(shr)}},
			[]any{[]any{"tag0", true}},
			alTail(shr),
		)
	} else {
		src := xaAirH2lStSrc(st)
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{sOp}, st)
		tgr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
			alTail(wr),
		)
		i2r := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 2}},
			alTail(tgr),
		)
		brf := xaAirH2lFreshBlk(alTail(i2r))
		fblk := alHead(brf)
		brs := xaAirH2lFreshBlk(alTail(brf))
		sblk := alHead(brs)
		brj := xaAirH2lFreshBlk(alTail(brs))
		jblk := alHead(brj)
		st1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i2r), fblk, nil, sblk, nil, src), alTail(brj))
		st2 := xaAirH2lOpenBlk(fblk, nil, nil, st1)
		lr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, sOp, []any{alSym("imm-i"), 6}},
			st2,
		)
		shr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(lr)}, []any{alSym("imm-i"), 3}},
			alTail(lr),
		)
		fwr := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(shr)}},
			[]any{[]any{"tag0", true}},
			alTail(shr),
		)
		st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
		st4 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st3)
		svr := xaAirH2lEmitFresh(
			"val",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_b_string_length"}, sOp},
			st4,
		)
		st5 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st5)
	}
}

// Inline a checked byte read, preserving char-code-at as the cold fallback.
func xaAirH2lEmitStrByte(sOp any, idxOp any, isI64Idx any, knownStr any, knownFixIdx any, constK any, dst any, st any) any {
	return xaAirH2lEmitStrWord(
		sOp,
		idxOp,
		isI64Idx,
		knownStr,
		knownFixIdx,
		constK,
		"i8",
		"rt_b_char_code_at",
		dst,
		st,
	)
}

// Share tag and index guards between byte reads and unaligned little-endian u32 reads.
func xaAirH2lEmitStrWord(sOp any, idxOp any, isI64Idx any, knownStr any, knownFixIdx any, constK any, ty any, rtn any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	hasConstK := (!(constK == nil))
	idxKnown := alOr(isI64Idx, func() any { return alOr(knownFixIdx, func() any { return hasConstK }) })
	brf := xaAirH2lFreshBlk(st)
	fblk := alHead(brf)
	brs := xaAirH2lFreshBlk(alTail(brf))
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	st1 := alTail(brj)
	st4 := func() any {
		if (alTruthy(knownStr) && alTruthy(idxKnown)) {
			return st1
		} else if alTruthy(knownStr) {
			brl := xaAirH2lFreshBlk(st1)
			lblk := alHead(brl)
			wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, alTail(brl))
			itr := xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
				alTail(wir),
			)
			ifr := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
				alTail(itr),
			)
			s0 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), lblk, nil, sblk, nil, src), alTail(ifr))
			return xaAirH2lOpenBlk(lblk, nil, nil, s0)
		} else {
			brl := xaAirH2lFreshBlk(st1)
			lblk := alHead(brl)
			wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{sOp}, alTail(brl))
			tgr := xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
				alTail(wr),
			)
			i2r := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 2}},
				alTail(tgr),
			)
			s0 := func() any {
				if alTruthy(idxKnown) {
					return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i2r), lblk, nil, sblk, nil, src), alTail(i2r))
				} else {
					brix := xaAirH2lFreshBlk(alTail(i2r))
					ixblk := alHead(brix)
					s0a := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i2r), ixblk, nil, sblk, nil, src), alTail(brix))
					s0b := xaAirH2lOpenBlk(ixblk, nil, nil, s0a)
					wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, s0b)
					itr := xaAirH2lEmitFresh(
						"i64",
						"l.and",
						[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
						alTail(wir),
					)
					ifr := xaAirH2lEmitFresh(
						"b1",
						"l.eq",
						[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
						alTail(itr),
					)
					return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), lblk, nil, sblk, nil, src), alTail(ifr))
				}
			}()
			return xaAirH2lOpenBlk(lblk, nil, nil, s0)
		}
	}()
	uir := func() any {
		if alTruthy(hasConstK) {
			return alCons([]any{alSym("imm-i"), constK}, st4)
		} else if alTruthy(isI64Idx) {
			return alCons(idxOp, st4)
		} else {
			wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, st4)
			sr := xaAirH2lEmitFresh(
				"i64",
				"l.sar",
				[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 3}},
				alTail(wir),
			)
			return alCons([]any{alSym("var"), alHead(sr)}, alTail(sr))
		}
	}()
	uiOp := alHead(uir)
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sOp, []any{alSym("imm-i"), 6}},
		alTail(uir),
	)
	bndr := func() any {
		if alEqual(ty, "i8") {
			return xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), alHead(lr)}}, alTail(lr))
		} else {
			first := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), alHead(lr)}}, alTail(lr))
			more := xaAirH2lFreshBlk(alTail(first))
			sb := func() any {
				__th_1 := alTail(more)
				__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(first), alHead(more), nil, sblk, nil, src), __th_1)
				return xaAirH2lOpenBlk(alHead(more), nil, nil, __th_2)
			}()
			last := xaAirH2lEmitFresh("i64", "l.add", []any{uiOp, []any{alSym("imm-i"), 3}}, sb)
			return xaAirH2lEmitFresh(
				"b1",
				"l.ult",
				[]any{[]any{alSym("var"), alHead(last)}, []any{alSym("var"), alHead(lr)}},
				alTail(last),
			)
		}
	}()
	st5 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(bndr), fblk, nil, sblk, nil, src), alTail(bndr))
	st6 := xaAirH2lOpenBlk(fblk, nil, nil, st5)
	b8r := func() any {
		if alTruthy(hasConstK) {
			return xaAirH2lEmitFresh(
				ty,
				"l.load",
				[]any{[]any{alSym("imm-type"), ty}, sOp, []any{alSym("imm-i"), (14 + constK)}},
				st6,
			)
		} else {
			return xaAirH2lEmitFresh(
				ty,
				"l.loadx",
				[]any{
					[]any{alSym("imm-type"), ty},
					sOp,
					uiOp,
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), 14},
				},
				st6,
			)
		}
	}()
	zr := xaAirH2lEmitFresh(
		"i64",
		"l.zext",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(b8r)}},
		alTail(b8r),
	)
	shr := xaAirH2lEmitFresh(
		"i64",
		"l.shl",
		[]any{[]any{alSym("var"), alHead(zr)}, []any{alSym("imm-i"), 3}},
		alTail(zr),
	)
	fwr := xaAirH2lEmitFreshAttrs(
		"val",
		"l.fix.word",
		[]any{[]any{alSym("var"), alHead(shr)}},
		[]any{[]any{"tag0", true}},
		alTail(shr),
	)
	st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
	st8 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st7)
	boxr := func() any { if alTruthy(isI64Idx) { return xaAirH2lBoxI64Idx(idxOp, st8) }; return alCons(idxOp, st8) }()
	svr := xaAirH2lEmitFresh(
		"val",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), rtn}, sOp, alHead(boxr)},
		alTail(boxr),
	)
	st9 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
	return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st9)
}

// Tagged bits of an `h.const` fixnum or nil operand, or nil: `equal` against such a value is word identity, since
// rt_equal_bool treats equal words as equal for these kinds and differing words (any tag) as unequal.
func xaAirH2lEqvImmBits(opnd any, valtbl any, blocks any) any {
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return nil
	} else {
		c := xaAirH2lConstFixnum(opnd, valtbl, blocks)
		if pairp(c) {
			return (alTail(c) * 8)
		} else {
			ve := xaAirVValEntry(xaAirVOpArg1(opnd), valtbl)
			if ((ve == nil) ||
				(!(alEqual(alStr(nth(5, ve)), "h.const"))) ||
				(!(numberp(nth(3, ve)))) ||
				(!(numberp(nth(4, ve)))) ||
				(nth(3, ve) < 0) ||
				(nth(4, ve) < 0)) {
				return nil
			} else {
				iargs := xaAirInstArgs(xaAirVInstAt(xaAirBlkInsts(xaAirVBlkAt(blocks, nth(3, ve))), nth(4, ve)))
				if (pairp(iargs) && alEq(xaAirVOpTag(alHead(iargs)), alSym("imm-nil"))) {
					return 7
				} else {
					return nil
				}
			}
		}
	}
}

// The payload of a short ASCII string constant operand (a var defined by `h.const` of string data kept in the
// data-kind map, see xa-air-h2l-build-data-kinds), or nil.
func xaAirH2lShortStrConst(opnd any, valtbl any, blocks any, dkmap any) any {
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return nil
	} else {
		ve := xaAirVValEntry(xaAirVOpArg1(opnd), valtbl)
		if ((ve == nil) ||
			(!(alEqual(alStr(nth(5, ve)), "h.const"))) ||
			(!(numberp(nth(3, ve)))) ||
			(!(numberp(nth(4, ve)))) ||
			(nth(3, ve) < 0) ||
			(nth(4, ve) < 0)) {
			return nil
		} else {
			inst := xaAirVInstAt(xaAirBlkInsts(xaAirVBlkAt(blocks, nth(3, ve))), nth(4, ve))
			iargs := xaAirInstArgs(inst)
			s := func() any { if (pairp(iargs) && alEq(xaAirVOpTag(alHead(iargs)), alSym("imm-data"))) { return xaSbGetVal(alCat("$s:", alStr(xaAirVOpArg1(alHead(iargs)))), dkmap) }; return nil }()
			if (stringp(s) && alTruthy(xaAirH2lAsciiP(s, 0, alLen(s)))) {
				return s
			} else {
				return nil
			}
		}
	}
}

// True when every byte of `s` from index `i` is 7-bit ASCII.
func xaAirH2lAsciiP(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if (alAt(s, i) >= 128) {
		return nil
	} else {
		return xaAirH2lAsciiP(s, alWrap((i + 1)), n)
	}
}

// Little-endian word of the bytes of `s` from `off` (at most 8, fewer at the end; `mul` = 256^k); ASCII keeps it
// below 2^63.
func xaAirH2lStrWord(s any, off any, k any, n any, mul any, acc any) any {
	if ((k >= 8) || (alWrap((off + k)) >= n)) {
		return acc
	} else {
		return xaAirH2lStrWord(
			s,
			off,
			alWrap((k + 1)),
			n,
			(mul * 256),
			(acc + (alAt(s, alWrap((off + k))) * mul)),
		)
	}
}

// Lower `(equal x "lit")` (short ASCII literal) inline as rt_equal_bool's string case: tag 2, equal length, equal data
// words (last one masked); each failing check passes its false condition to the join. No allocation or call.
func xaAirH2lEmitEqualStr(xOp any, s any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	brj := xaAirH2lFreshBlk(st)
	jblk := alHead(brj)
	wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, alTail(brj))
	tr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
		alTail(wr),
	)
	cr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(tr)}, []any{alSym("imm-i"), 2}},
		alTail(tr),
	)
	brl := xaAirH2lFreshBlk(alTail(cr))
	st1 := func() any {
		__th_1 := alTail(brl)
		__th_2 := xaAirH2lCloseBlk(
			xaAirH2lBrTerm(alHead(cr), alHead(brl), nil, jblk, []any{alHead(cr)}, src),
			__th_1,
		)
		return xaAirH2lOpenBlk(alHead(brl), nil, nil, __th_2)
	}()
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 6}},
		st1,
	)
	n := alLen(s)
	er := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(lr)}, []any{alSym("imm-i"), n}},
		alTail(lr),
	)
	st2 := xaAirH2lEqualStrWords(xOp, s, 0, n, alHead(er), jblk, src, alTail(er))
	return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "b1", nil}}, nil, st2)
}

// Emit the word compares of xa-air-h2l-emit-equal-str from byte `off`; `cv` is the previous check's condition.
func xaAirH2lEqualStrWords(xOp any, s any, off any, n any, cv any, jblk any, src any, st any) any {
	if (off >= n) {
		return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{cv}, src), st)
	} else {
		brw := xaAirH2lFreshBlk(st)
		st1 := func() any {
			__th_1 := alTail(brw)
			__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(cv, alHead(brw), nil, jblk, []any{cv}, src), __th_1)
			return xaAirH2lOpenBlk(alHead(brw), nil, nil, __th_2)
		}()
		rem := alWrap((n - off))
		wr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), alWrap((14 + off))}},
			st1,
		)
		mr := func() any {
			if (rem >= 8) {
				return wr
			} else {
				return xaAirH2lEmitFresh(
					"i64",
					"l.and",
					[]any{
						[]any{alSym("var"), alHead(wr)},
						[]any{alSym("imm-i"), alWrap((alWrap(alShl(1, alWrap((8 * rem)))) - 1))},
					},
					alTail(wr),
				)
			}
		}()
		er := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{
				[]any{alSym("var"), alHead(mr)},
				[]any{alSym("imm-i"), xaAirH2lStrWord(s, off, 0, n, 1, 0)},
			},
			alTail(mr),
		)
		return xaAirH2lEqualStrWords(xOp, s, alWrap((off + 8)), n, alHead(er), jblk, src, alTail(er))
	}
}

// Lower `bytes-skip-ws` inline for token boundaries (byte at idx > 32 -> idx; one space then > 32 -> idx + 1).
// In sandbox mode 2 use the cold runtime call even at a token boundary; it accounts for fuel as well as scanning.
func xaAirH2lEmitSkipWs(sOp any, iOp any, knownStr any, knownFix any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	iNm := xaAirVOpArg1(iOp)
	brs := xaAirH2lFreshBlk(st)
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	brf := xaAirH2lFreshBlk(alTail(brj))
	fblk := alHead(brf)
	sbr := xaAirH2lEmitFresh(
		"i64",
		"l.tc.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
		alTail(brf),
	)
	scr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(sbr)}, []any{alSym("imm-i"), 2}},
		alTail(sbr),
	)
	stf := func() any {
		__th_1 := alTail(scr)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(scr), sblk, nil, fblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(fblk, nil, nil, __th_2)
	}()
	st1 := func() any {
		if alTruthy(knownStr) {
			return stf
		} else {
			brn := xaAirH2lFreshBlk(stf)
			wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{sOp}, alTail(brn))
			tr := xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
				alTail(wr),
			)
			cr := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(tr)}, []any{alSym("imm-i"), 2}},
				alTail(tr),
			)
			__th_1 := alTail(cr)
			__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(cr), alHead(brn), nil, sblk, nil, src), __th_1)
			return xaAirH2lOpenBlk(alHead(brn), nil, nil, __th_2)
		}
	}()
	wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{iOp}, st1)
	wiOp := []any{alSym("var"), alHead(wir)}
	st2 := func() any {
		if alTruthy(knownFix) {
			return alTail(wir)
		} else {
			brn := xaAirH2lFreshBlk(alTail(wir))
			tr := xaAirH2lEmitFresh("i64", "l.and", []any{wiOp, []any{alSym("imm-i"), 7}}, alTail(brn))
			cr := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(tr)}, []any{alSym("imm-i"), 0}},
				alTail(tr),
			)
			__th_1 := alTail(cr)
			__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(cr), alHead(brn), nil, sblk, nil, src), __th_1)
			return xaAirH2lOpenBlk(alHead(brn), nil, nil, __th_2)
		}
	}()
	posr := xaAirH2lEmitFresh("i64", "l.sar", []any{wiOp, []any{alSym("imm-i"), 3}}, st2)
	posOp := []any{alSym("var"), alHead(posr)}
	lenr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sOp, []any{alSym("imm-i"), 6}},
		alTail(posr),
	)
	lenOp := []any{alSym("var"), alHead(lenr)}
	in0r := xaAirH2lEmitFresh("b1", "l.ult", []any{posOp, lenOp}, alTail(lenr))
	br0 := xaAirH2lFreshBlk(alTail(in0r))
	b0blk := alHead(br0)
	st3 := func() any {
		__th_1 := alTail(br0)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(in0r), b0blk, nil, sblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(b0blk, nil, nil, __th_2)
	}()
	c0r := xaAirH2lEmitFresh(
		"i8",
		"l.loadx",
		[]any{
			[]any{alSym("imm-type"), "i8"},
			sOp,
			posOp,
			[]any{alSym("imm-i"), 1},
			[]any{alSym("imm-i"), 14},
		},
		st3,
	)
	z0r := xaAirH2lEmitFresh(
		"i64",
		"l.zext",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(c0r)}},
		alTail(c0r),
	)
	z0Op := []any{alSym("var"), alHead(z0r)}
	g0r := xaAirH2lEmitFresh("b1", "l.gt", []any{z0Op, []any{alSym("imm-i"), 32}}, alTail(z0r))
	brsp := xaAirH2lFreshBlk(alTail(g0r))
	spblk := alHead(brsp)
	st4 := func() any {
		__th_1 := alTail(brsp)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(g0r), jblk, []any{iNm}, spblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(spblk, nil, nil, __th_2)
	}()
	e0r := xaAirH2lEmitFresh("b1", "l.eq", []any{z0Op, []any{alSym("imm-i"), 32}}, st4)
	brn1 := xaAirH2lFreshBlk(alTail(e0r))
	n1blk := alHead(brn1)
	st5 := func() any {
		__th_1 := alTail(brn1)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(e0r), n1blk, nil, sblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(n1blk, nil, nil, __th_2)
	}()
	p1r := xaAirH2lEmitFresh("i64", "l.add", []any{posOp, []any{alSym("imm-i"), 1}}, st5)
	p1Op := []any{alSym("var"), alHead(p1r)}
	in1r := xaAirH2lEmitFresh("b1", "l.ult", []any{p1Op, lenOp}, alTail(p1r))
	br1 := xaAirH2lFreshBlk(alTail(in1r))
	b1blk := alHead(br1)
	st6 := func() any {
		__th_1 := alTail(br1)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(in1r), b1blk, nil, sblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(b1blk, nil, nil, __th_2)
	}()
	c1r := xaAirH2lEmitFresh(
		"i8",
		"l.loadx",
		[]any{
			[]any{alSym("imm-type"), "i8"},
			sOp,
			p1Op,
			[]any{alSym("imm-i"), 1},
			[]any{alSym("imm-i"), 14},
		},
		st6,
	)
	z1r := xaAirH2lEmitFresh(
		"i64",
		"l.zext",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(c1r)}},
		alTail(c1r),
	)
	g1r := xaAirH2lEmitFresh(
		"b1",
		"l.gt",
		[]any{[]any{alSym("var"), alHead(z1r)}, []any{alSym("imm-i"), 32}},
		alTail(z1r),
	)
	bra := xaAirH2lFreshBlk(alTail(g1r))
	ablk := alHead(bra)
	st7 := func() any {
		__th_1 := alTail(bra)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(g1r), ablk, nil, sblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(ablk, nil, nil, __th_2)
	}()
	w8r := xaAirH2lEmitFresh("i64", "l.add", []any{wiOp, []any{alSym("imm-i"), 8}}, st7)
	fwr := xaAirH2lEmitFreshAttrs(
		"val",
		"l.fix.word",
		[]any{[]any{alSym("var"), alHead(w8r)}},
		[]any{[]any{"tag0", true}},
		alTail(w8r),
	)
	st8 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
	st9 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st8)
	svr := xaAirH2lEmitFresh(
		"val",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_b_bytes_skip_ws"}, sOp, iOp},
		st9,
	)
	st10 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
	return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st10)
}

// Inline empty-root fast path for h.map.get when map kind is known and key is statically known non-symbol.
func xaAirH2lEmitMapGetRaw(mOp any, kOp any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	bre := xaAirH2lFreshBlk(st)
	eblk := alHead(bre)
	brs := xaAirH2lFreshBlk(alTail(bre))
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	rootr := xaAirH2lEmitFresh(
		"val",
		"l.load",
		[]any{[]any{alSym("imm-type"), "val"}, mOp, []any{alSym("imm-i"), 11}},
		alTail(brj),
	)
	rwr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{[]any{alSym("var"), alHead(rootr)}}, alTail(rootr))
	ier := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(rwr)}, []any{alSym("imm-i"), 7}},
		alTail(rwr),
	)
	st1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ier), eblk, nil, sblk, nil, src), alTail(ier))
	st2 := xaAirH2lOpenBlk(eblk, nil, nil, st1)
	nilr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-nil")}}, st2)
	st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(nilr)}, src), alTail(nilr))
	st4 := xaAirH2lOpenBlk(sblk, nil, nil, st3)
	rvr := xaAirH2lEmitFresh(
		"val",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_b_map_get_raw"}, mOp, kOp},
		st4,
	)
	st5 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(rvr)}, src), alTail(rvr))
	return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st5)
}

// Inline 1-level HAMT root lookup for h.map.get when map kind is known
func xaAirH2lEmitMapGet(mOp any, kOp any, knownSym any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	bre := xaAirH2lFreshBlk(st)
	eblk := alHead(bre)
	brh := xaAirH2lFreshBlk(alTail(bre))
	hblk := alHead(brh)
	brm := xaAirH2lFreshBlk(alTail(brh))
	mblk := alHead(brm)
	brsl := xaAirH2lFreshBlk(alTail(brm))
	slotblk := alHead(brsl)
	brp := xaAirH2lFreshBlk(alTail(brsl))
	pairblk := alHead(brp)
	brv := xaAirH2lFreshBlk(alTail(brp))
	valblk := alHead(brv)
	brss := xaAirH2lFreshBlk(alTail(brv))
	sblkSym := alHead(brss)
	brj := xaAirH2lFreshBlk(alTail(brss))
	jblk := alHead(brj)
	rootr := xaAirH2lEmitFresh(
		"val",
		"l.load",
		[]any{[]any{alSym("imm-type"), "val"}, mOp, []any{alSym("imm-i"), 11}},
		alTail(brj),
	)
	root := alHead(rootr)
	rwr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{[]any{alSym("var"), root}}, alTail(rootr))
	ier := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(rwr)}, []any{alSym("imm-i"), 7}},
		alTail(rwr),
	)
	st1 := func() any {
		if alTruthy(knownSym) {
			return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ier), eblk, nil, hblk, nil, src), alTail(ier))
		} else {
			brc := xaAirH2lFreshBlk(alTail(ier))
			cblk := alHead(brc)
			brsr := xaAirH2lFreshBlk(alTail(brc))
			sblkRaw := alHead(brsr)
			s0 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ier), eblk, nil, cblk, nil, src), alTail(brsr))
			s1 := xaAirH2lOpenBlk(cblk, nil, nil, s0)
			kwr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{kOp}, s1)
			ktgr := xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(kwr)}, []any{alSym("imm-i"), 7}},
				alTail(kwr),
			)
			isr := xaAirH2lEmitFresh(
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(ktgr)}, []any{alSym("imm-i"), 3}},
				alTail(ktgr),
			)
			s2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), hblk, nil, sblkRaw, nil, src), alTail(isr))
			s3 := xaAirH2lOpenBlk(sblkRaw, nil, []any{"cold"}, s2)
			rvr := xaAirH2lEmitFresh(
				"val",
				"call.rt",
				[]any{[]any{alSym("imm-sym"), "rt_b_map_get_raw"}, mOp, kOp},
				s3,
			)
			return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(rvr)}, src), alTail(rvr))
		}
	}()
	st2 := xaAirH2lOpenBlk(hblk, nil, nil, st1)
	hr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, kOp, []any{alSym("imm-i"), 13}},
		st2,
	)
	bmr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), root}, []any{alSym("imm-i"), 3}},
		alTail(hr),
	)
	colr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(bmr)}, []any{alSym("imm-i"), 4294967296}},
		alTail(bmr),
	)
	ncr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(colr)}, []any{alSym("imm-i"), 0}},
		alTail(colr),
	)
	st3 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ncr), mblk, nil, sblkSym, nil, src), alTail(ncr))
	st4 := xaAirH2lOpenBlk(mblk, nil, nil, st3)
	idx5r := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(hr)}, []any{alSym("imm-i"), 31}},
		st4,
	)
	bitr := xaAirH2lEmitFresh(
		"i64",
		"l.shl",
		[]any{[]any{alSym("imm-i"), 1}, []any{alSym("var"), alHead(idx5r)}},
		alTail(idx5r),
	)
	presr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(bmr)}, []any{alSym("var"), alHead(bitr)}},
		alTail(bitr),
	)
	hasr := xaAirH2lEmitFresh(
		"b1",
		"l.ne",
		[]any{[]any{alSym("var"), alHead(presr)}, []any{alSym("imm-i"), 0}},
		alTail(presr),
	)
	st5 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(hasr), slotblk, nil, eblk, nil, src), alTail(hasr))
	st6 := xaAirH2lOpenBlk(slotblk, nil, nil, st5)
	maskr := xaAirH2lEmitFresh(
		"i64",
		"l.sub",
		[]any{[]any{alSym("var"), alHead(bitr)}, []any{alSym("imm-i"), 1}},
		st6,
	)
	maskedr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(bmr)}, []any{alSym("var"), alHead(maskr)}},
		alTail(maskr),
	)
	slotr := xaAirH2lEmitFresh(
		"i64",
		"l.popcnt",
		[]any{[]any{alSym("var"), alHead(maskedr)}},
		alTail(maskedr),
	)
	entr := xaAirH2lEmitFresh(
		"val",
		"l.loadx",
		[]any{
			[]any{alSym("imm-type"), "val"},
			[]any{alSym("var"), root},
			[]any{alSym("var"), alHead(slotr)},
			[]any{alSym("imm-i"), 8},
			[]any{alSym("imm-i"), 11},
		},
		alTail(slotr),
	)
	ewr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{[]any{alSym("var"), alHead(entr)}}, alTail(entr))
	etgr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(ewr)}, []any{alSym("imm-i"), 7}},
		alTail(ewr),
	)
	ispr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(etgr)}, []any{alSym("imm-i"), 1}},
		alTail(etgr),
	)
	st7 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ispr), pairblk, nil, sblkSym, nil, src), alTail(ispr))
	st8 := xaAirH2lOpenBlk(pairblk, nil, nil, st7)
	ekr := xaAirH2lEmitFresh(
		"val",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "val"},
			[]any{alSym("var"), alHead(entr)},
			[]any{alSym("imm-i"), 7},
		},
		st8,
	)
	ekwr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{[]any{alSym("var"), alHead(ekr)}}, alTail(ekr))
	kwr2 := xaAirH2lEmitFresh("i64", "l.val.bits", []any{kOp}, alTail(ekwr))
	kmr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(ekwr)}, []any{alSym("var"), alHead(kwr2)}},
		alTail(kwr2),
	)
	st9 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(kmr), valblk, nil, eblk, nil, src), alTail(kmr))
	st10 := xaAirH2lOpenBlk(valblk, nil, nil, st9)
	vr := xaAirH2lEmitFresh(
		"val",
		"l.load",
		[]any{
			[]any{alSym("imm-type"), "val"},
			[]any{alSym("var"), alHead(entr)},
			[]any{alSym("imm-i"), 15},
		},
		st10,
	)
	st11 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(vr)}, src), alTail(vr))
	st12 := xaAirH2lOpenBlk(eblk, nil, nil, st11)
	nilr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-nil")}}, st12)
	st13 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(nilr)}, src), alTail(nilr))
	st14 := xaAirH2lOpenBlk(sblkSym, nil, []any{"cold"}, st13)
	svr := xaAirH2lEmitFresh(
		"val",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_b_map_get_sym_raw"}, mOp, kOp},
		st14,
	)
	st15 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
	return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st15)
}

// Inline f64 math, comparisons & box/unbox
// Map binary f64 runtime builtin names (`rt_b_f64_{add,sub,mul,div}`) to their AIR-L floating-point opcodes.
func xaAirH2lF64BinLop(rtn any) any {
	if alEqual(rtn, "rt_b_f64_add") {
		return "l.fadd"
	} else if alEqual(rtn, "rt_b_f64_sub") {
		return "l.fsub"
	} else if alEqual(rtn, "rt_b_f64_mul") {
		return "l.fmul"
	} else if alEqual(rtn, "rt_b_f64_div") {
		return "l.fdiv"
	} else {
		return nil
	}
}

// Map f64 comparison runtime builtin names (`rt_b_f64_{lt,gt,eq}`) to ordered `l.fcmp` predicates
// (`olt`/`ogt`/`oeq`).
func xaAirH2lF64CmpPred(rtn any) any {
	if alEqual(rtn, "rt_b_f64_lt") {
		return "olt"
	} else if alEqual(rtn, "rt_b_f64_gt") {
		return "ogt"
	} else if alEqual(rtn, "rt_b_f64_eq") {
		return "oeq"
	} else {
		return nil
	}
}

// Look up whether a boxed `val` operand has an already-live unboxed `f64` SSA register in the current
// block's `f64-unbox-map`.
func xaAirH2lLookupUnboxedF64(xOp any, st any) any {
	if alEq(xaAirVOpTag(xOp), alSym("var")) {
		return xaSbGetVal(xaAirVOpArg1(xOp), xaAirH2lStF64map(st))
	} else {
		return nil
	}
}

// Obtain an unboxed `f64` SSA value by reusing `f64-unbox-map`, directly loading offset 3 if known-f64,
// or checking tag 5 / subtag 216 before loading.
func xaAirH2lUnboxF64Chk(xOp any, knownF64 any, failBlk any, src any, st any) any {
	uv := xaAirH2lLookupUnboxedF64(xOp, st)
	if (!(uv == nil)) {
		return alCons(uv, st)
	} else if alTruthy(knownF64) {
		return xaAirH2lEmitFresh(
			"f64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "f64"}, xOp, []any{alSym("imm-i"), 3}},
			st,
		)
	} else {
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st)
		tgr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
			alTail(wr),
		)
		i5r := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 5}},
			alTail(tgr),
		)
		brh := xaAirH2lFreshBlk(alTail(i5r))
		hblk := alHead(brh)
		bro := xaAirH2lFreshBlk(alTail(brh))
		oblk := alHead(bro)
		st1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i5r), hblk, nil, failBlk, nil, src), alTail(bro))
		st2 := xaAirH2lOpenBlk(hblk, nil, nil, st1)
		hdrr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), -5}},
			st2,
		)
		subr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(hdrr)}, []any{alSym("imm-i"), 248}},
			alTail(hdrr),
		)
		isr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(subr)}, []any{alSym("imm-i"), 216}},
			alTail(subr),
		)
		__th_1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(isr), oblk, nil, failBlk, nil, src), alTail(isr))
		__th_2 := xaAirH2lOpenBlk(oblk, nil, nil, __th_1)
		return xaAirH2lEmitFresh(
			"f64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "f64"}, xOp, []any{alSym("imm-i"), 3}},
			__th_2,
		)
	}
}

// Box an `f64` SSA value into a 16-byte tag-5/header-4312 heap object, recording it in `f64-unbox-map`
// and skipping allocation when in `elide-box-set`.
func xaAirH2lBoxF64To(fvar any, dst any, facts any, attrs any, st any) any {
	if (dst == nil) {
		pr := xaAirH2lEmitFresh(
			"ptr",
			"l.alloc",
			[]any{[]any{alSym("imm-i"), 16}, []any{alSym("imm-i"), 4312}},
			st,
		)
		p := alHead(pr)
		st1 := xaAirH2lEmit(
			nil,
			"l.store",
			[]any{
				[]any{alSym("imm-type"), "f64"},
				[]any{alSym("var"), p},
				[]any{alSym("imm-i"), 8},
				[]any{alSym("var"), fvar},
			},
			nil,
			alTail(pr),
		)
		return xaAirH2lEmitFresh("val", "l.tag", []any{[]any{alSym("var"), p}, []any{alSym("imm-i"), 5}}, st1)
	} else {
		stRec := xaAirH2lStSetF64map(st, xaSbPut(dst, fvar, xaAirH2lStF64map(st)))
		if alTruthy(xaSbHasP(dst, xaAirH2lStElidebox(stRec))) {
			return alCons(dst, stRec)
		} else {
			pr := xaAirH2lEmitFresh(
				"ptr",
				"l.alloc",
				[]any{[]any{alSym("imm-i"), 16}, []any{alSym("imm-i"), 4312}},
				stRec,
			)
			p := alHead(pr)
			st1 := xaAirH2lEmit(
				nil,
				"l.store",
				[]any{
					[]any{alSym("imm-type"), "f64"},
					[]any{alSym("var"), p},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("var"), fvar},
				},
				nil,
				alTail(pr),
			)
			return alCons(dst, xaAirH2lEmitFacts(
				[]any{[]any{dst, "val"}},
				"l.tag",
				[]any{[]any{alSym("var"), p}, []any{alSym("imm-i"), 5}},
				facts,
				attrs,
				st1,
			))
		}
	}
}

// Lower `(f64 x)` on a known fixnum via `l.cvt.f64.i64` followed by (potentially elided) f64 boxing.
func xaAirH2lEmitF64FromFix(xOp any, aConst any, dst any, facts any, attrs any, st any) any {
	fr := func() any {
		if (!(aConst == nil)) {
			return xaAirH2lEmitFresh("f64", "l.cvt.f64.i64", []any{[]any{alSym("imm-i"), alTail(aConst)}}, st)
		} else {
			wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st)
			sr := xaAirH2lEmitFresh(
				"i64",
				"l.sar",
				[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 3}},
				alTail(wr),
			)
			return xaAirH2lEmitFresh("f64", "l.cvt.f64.i64", []any{[]any{alSym("var"), alHead(sr)}}, alTail(sr))
		}
	}()
	return alTail(xaAirH2lBoxF64To(alHead(fr), dst, facts, attrs, alTail(fr)))
}

// Lower an elided-box `(f64 x)` on a dynamic value directly into an unboxed `f64` join value (inline
// fixnum convert or cold `rt_b_f64` + unbox).
func xaAirH2lEmitF64DynUnboxed(numOp any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{numOp}, st)
	w := alHead(wr)
	tgr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), w}, []any{alSym("imm-i"), 7}},
		alTail(wr),
	)
	ifr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 0}},
		alTail(tgr),
	)
	brf := xaAirH2lFreshBlk(alTail(ifr))
	fblk := alHead(brf)
	brs := xaAirH2lFreshBlk(alTail(brf))
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	fvr := xaAirH2lFreshVal(alTail(brj))
	f_res := alHead(fvr)
	st1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), fblk, nil, sblk, nil, src), alTail(fvr))
	st2 := xaAirH2lOpenBlk(fblk, nil, nil, st1)
	sr := xaAirH2lEmitFresh("i64", "l.sar", []any{[]any{alSym("var"), w}, []any{alSym("imm-i"), 3}}, st2)
	cvr := xaAirH2lEmitFresh("f64", "l.cvt.f64.i64", []any{[]any{alSym("var"), alHead(sr)}}, alTail(sr))
	st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(cvr)}, src), alTail(cvr))
	st4 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st3)
	bvr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), "rt_b_f64"}, numOp}, st4)
	uvr := xaAirH2lEmitFresh(
		"f64",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_f64_unbox"}, []any{alSym("var"), alHead(bvr)}},
		alTail(bvr),
	)
	st5 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(uvr)}, src), alTail(uvr))
	st6 := xaAirH2lOpenBlk(jblk, []any{[]any{f_res, "f64", nil}}, nil, st5)
	return xaAirH2lStSetF64map(st6, xaSbPut(dst, f_res, xaAirH2lStF64map(st6)))
}

// Lower `rt_b_f64_{add,sub,mul,div}` into inline unbox + `l.fadd/fsub/fmul/fdiv` + box (eliding
// guards/boxing when proven safe), with cold runtime fallback.
func xaAirH2lEmitF64Bin(lop any, rtn any, aOp any, bOp any, ka any, kb any, dst any, facts any, attrs any, st any) any {
	ka1 := alOr(ka, func() any { return (!(xaAirH2lLookupUnboxedF64(aOp, st) == nil)) })
	kb1 := alOr(kb, func() any { return (!(xaAirH2lLookupUnboxedF64(bOp, st) == nil)) })
	if (alTruthy(ka1) && alTruthy(kb1)) {
		src := xaAirH2lStSrc(st)
		ar := xaAirH2lUnboxF64Chk(aOp, true, nil, src, st)
		br := xaAirH2lUnboxF64Chk(bOp, true, nil, src, alTail(ar))
		vr := xaAirH2lEmitFresh(
			"f64",
			lop,
			[]any{[]any{alSym("var"), alHead(ar)}, []any{alSym("var"), alHead(br)}},
			alTail(br),
		)
		return alTail(xaAirH2lBoxF64To(alHead(vr), dst, facts, attrs, alTail(vr)))
	} else {
		src := xaAirH2lStSrc(st)
		brs := xaAirH2lFreshBlk(st)
		sblk := alHead(brs)
		brj := xaAirH2lFreshBlk(alTail(brs))
		jblk := alHead(brj)
		ar := xaAirH2lUnboxF64Chk(aOp, ka1, sblk, src, alTail(brj))
		br := xaAirH2lUnboxF64Chk(bOp, kb1, sblk, src, alTail(ar))
		vr := xaAirH2lEmitFresh(
			"f64",
			lop,
			[]any{[]any{alSym("var"), alHead(ar)}, []any{alSym("var"), alHead(br)}},
			alTail(br),
		)
		bxr := xaAirH2lBoxF64To(alHead(vr), nil, nil, nil, alTail(vr))
		st1 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(bxr)}, src), alTail(bxr))
		st2 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st1)
		svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtn}, aOp, bOp}, st2)
		st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st3)
	}
}

// Lower `rt_b_f64_sqrt` into inline unbox + `l.fsqrt` + box, falling back to the runtime call if the
// operand is not known f64.
func xaAirH2lEmitF64Sqrt(aOp any, ka any, dst any, facts any, attrs any, st any) any {
	ka1 := alOr(ka, func() any { return (!(xaAirH2lLookupUnboxedF64(aOp, st) == nil)) })
	if alTruthy(ka1) {
		ar := xaAirH2lUnboxF64Chk(aOp, true, nil, xaAirH2lStSrc(st), st)
		vr := xaAirH2lEmitFresh("f64", "l.fsqrt", []any{[]any{alSym("var"), alHead(ar)}}, alTail(ar))
		return alTail(xaAirH2lBoxF64To(alHead(vr), dst, facts, attrs, alTail(vr)))
	} else {
		src := xaAirH2lStSrc(st)
		brs := xaAirH2lFreshBlk(st)
		sblk := alHead(brs)
		brj := xaAirH2lFreshBlk(alTail(brs))
		jblk := alHead(brj)
		ar := xaAirH2lUnboxF64Chk(aOp, nil, sblk, src, alTail(brj))
		vr := xaAirH2lEmitFresh("f64", "l.fsqrt", []any{[]any{alSym("var"), alHead(ar)}}, alTail(ar))
		bxr := xaAirH2lBoxF64To(alHead(vr), nil, nil, nil, alTail(vr))
		st1 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(bxr)}, src), alTail(bxr))
		st2 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st1)
		svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), "rt_b_f64_sqrt"}, aOp}, st2)
		st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st3)
	}
}

// Lower `rt_b_f64_{lt,gt,eq}` into inline unbox + `l.fcmp` + `l.select` of `t`/`nil`, with cold runtime
// fallback on non-f64 inputs.
func xaAirH2lEmitF64Cmp(pred any, rtn any, aOp any, bOp any, ka any, kb any, dst any, st any) any {
	ka1 := alOr(ka, func() any { return (!(xaAirH2lLookupUnboxedF64(aOp, st) == nil)) })
	kb1 := alOr(kb, func() any { return (!(xaAirH2lLookupUnboxedF64(bOp, st) == nil)) })
	if (alTruthy(ka1) && alTruthy(kb1)) {
		src := xaAirH2lStSrc(st)
		ar := xaAirH2lUnboxF64Chk(aOp, true, nil, src, st)
		br := xaAirH2lUnboxF64Chk(bOp, true, nil, src, alTail(ar))
		cr := xaAirH2lEmitFresh(
			"b1",
			"l.fcmp",
			[]any{
				[]any{alSym("imm-sym"), pred},
				[]any{alSym("var"), alHead(ar)},
				[]any{alSym("var"), alHead(br)},
			},
			alTail(br),
		)
		tvr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-t")}}, alTail(cr))
		nvr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-nil")}}, alTail(tvr))
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.select",
			[]any{
				[]any{alSym("var"), alHead(cr)},
				[]any{alSym("var"), alHead(tvr)},
				[]any{alSym("var"), alHead(nvr)},
			},
			nil,
			alTail(nvr),
		)
	} else {
		src := xaAirH2lStSrc(st)
		brs := xaAirH2lFreshBlk(st)
		sblk := alHead(brs)
		brj := xaAirH2lFreshBlk(alTail(brs))
		jblk := alHead(brj)
		ar := xaAirH2lUnboxF64Chk(aOp, ka1, sblk, src, alTail(brj))
		br := xaAirH2lUnboxF64Chk(bOp, kb1, sblk, src, alTail(ar))
		cr := xaAirH2lEmitFresh(
			"b1",
			"l.fcmp",
			[]any{
				[]any{alSym("imm-sym"), pred},
				[]any{alSym("var"), alHead(ar)},
				[]any{alSym("var"), alHead(br)},
			},
			alTail(br),
		)
		tvr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-t")}}, alTail(cr))
		nvr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-nil")}}, alTail(tvr))
		selr := xaAirH2lEmitFresh(
			"val",
			"l.select",
			[]any{
				[]any{alSym("var"), alHead(cr)},
				[]any{alSym("var"), alHead(tvr)},
				[]any{alSym("var"), alHead(nvr)},
			},
			alTail(nvr),
		)
		st1 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(selr)}, src), alTail(selr))
		st2 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st1)
		svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtn}, aOp, bOp}, st2)
		st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st3)
	}
}

// Lower `h.f64.unbox` by forwarding a cached unboxed `f64`, loading offset 3 for known f64, or guarding
// with cold `rt_f64_unbox` fallback.
func xaAirH2lEmitF64Unbox(xOp any, knownF64 any, dst any, st any) any {
	uv := xaAirH2lLookupUnboxedF64(xOp, st)
	if ((!(uv == nil)) && (!(dst == nil)) && alTruthy(xaSbHasP(dst, xaAirH2lStLocalf(st)))) {
		return xaAirH2lStSetSubst(st, xaSbPut(dst, uv, xaAirH2lStSubst(st)))
	} else if (!(uv == nil)) {
		return xaAirH2lEmitDst(
			dst,
			"f64",
			"l.fsub",
			[]any{[]any{alSym("var"), uv}, []any{alSym("imm-f"), "0.0"}},
			nil,
			st,
		)
	} else if alTruthy(knownF64) {
		return xaAirH2lEmitDst(
			dst,
			"f64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "f64"}, xOp, []any{alSym("imm-i"), 3}},
			nil,
			st,
		)
	} else {
		src := xaAirH2lStSrc(st)
		brs := xaAirH2lFreshBlk(st)
		sblk := alHead(brs)
		brj := xaAirH2lFreshBlk(alTail(brs))
		jblk := alHead(brj)
		fr := xaAirH2lUnboxF64Chk(xOp, nil, sblk, src, alTail(brj))
		st1 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fr)}, src), alTail(fr))
		st2 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st1)
		svr := xaAirH2lEmitFresh("f64", "call.rt", []any{[]any{alSym("imm-sym"), "rt_f64_unbox"}, xOp}, st2)
		st3 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "f64", nil}}, nil, st3)
	}
}

// Re-box an `i64` index operand back to `val` before lowering container ops (`h.vec.ref`/`set`,
// `h.str.byte`) to runtime fallback calls.
func xaAirH2lBoxI64IdxOp(op any, args any, valtbl any, st any) any {
	if ((alEqual(op, "h.vec.ref") ||
			alEqual(op, "h.vec.set") ||
			alEqual(op, "h.vec.set.reuse") ||
			alEqual(op, "h.str.byte")) &&
		pairp(args) &&
		pairp(alTail(args)) &&
		alEqual(xaAirVOpType(nth(1, args), valtbl), "i64")) {
		br := xaAirH2lBoxI64Idx(nth(1, args), st)
		vop := alHead(br)
		nargs := func() any { if pairp(alTail(alTail(args))) { return alCons(nth(0, args), alCons(vop, alTail(alTail(args)))) }; return []any{nth(0, args), vop} }()
		return alCons(nargs, alTail(br))
	} else {
		return alCons(args, st)
	}
}

// Ensure FBIP in-place reuse ops (`*.reuse`) retain a `("reuse" t)` attribute when lowered to `call.rt`.
func xaAirH2lReuseAttrs(op any, attrs any) any {
	if ((alEqual(op, "h.vec.set.reuse") || alEqual(op, "h.map.put.reuse") || alEqual(op, "h.rev.reuse")) &&
		(xaAirVGetAttr(attrs, "reuse") == nil) &&
		(!(alTruthy(xaAirVInListP("reuse", attrs))))) {
		return alCons([]any{"reuse", true}, attrs)
	} else {
		return attrs
	}
}

// Extract a compile-time non-negative index within `[0, max-k]` from an `i64` immediate or constant
// fixnum for direct-offset loads.
func xaAirH2lConstNonnegIdx(idxOp any, isI64 any, bConst any, maxK any) any {
	if alTruthy(isI64) {
		if alEq(xaAirVOpTag(idxOp), alSym("imm-i")) {
			k := xaAirVOpArg1(idxOp)
			if (numberp(k) && (!f64p(k)) && (k >= 0) && (k <= maxK)) {
				return k
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if ((!(bConst == nil)) && (alTail(bConst) >= 0) && (alTail(bConst) <= maxK)) {
		return alTail(bConst)
	} else {
		return nil
	}
}

// Lower `rt_b_f64_to_str` to `rt_f64_to_str_raw` when the input is an unboxed/known f64 or known fixnum,
// avoiding intermediate boxing.
func xaAirH2lEmitF64ToStr(ins any, args any, origArgs any, dsts any, facts any, attrs any, kmap any, kfix1 any, bConst any, src any, st any) any {
	a0 := nth(1, args)
	oa0 := func() any { if (pairp(origArgs) && pairp(alTail(origArgs))) { return nth(1, origArgs) }; return a0 }()
	uv := xaAirH2lLookupUnboxedF64(a0, st)
	kf := alOr(
		xaAirH2lOpIsKindP(oa0, kmap, "f64"),
		func() any {
			return xaAirH2lOpIsKindP(a0, kmap, "f64")
		},
	)
	if (!(uv == nil)) {
		return xaAirH2lEmitFacts(
			dsts,
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_f64_to_str_raw"}, []any{alSym("var"), uv}},
			facts,
			attrs,
			st,
		)
	} else if alTruthy(kf) {
		fr := xaAirH2lEmitFresh(
			"f64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "f64"}, a0, []any{alSym("imm-i"), 3}},
			st,
		)
		return xaAirH2lEmitFacts(
			dsts,
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_f64_to_str_raw"}, []any{alSym("var"), alHead(fr)}},
			facts,
			attrs,
			alTail(fr),
		)
	} else if alTruthy(kfix1) {
		fr := func() any {
			if (!(bConst == nil)) {
				return xaAirH2lEmitFresh("f64", "l.cvt.f64.i64", []any{[]any{alSym("imm-i"), alTail(bConst)}}, st)
			} else {
				wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{a0}, st)
				sr := xaAirH2lEmitFresh(
					"i64",
					"l.sar",
					[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 3}},
					alTail(wr),
				)
				return xaAirH2lEmitFresh("f64", "l.cvt.f64.i64", []any{[]any{alSym("var"), alHead(sr)}}, alTail(sr))
			}
		}()
		return xaAirH2lEmitFacts(
			dsts,
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_f64_to_str_raw"}, []any{alSym("var"), alHead(fr)}},
			facts,
			attrs,
			alTail(fr),
		)
	} else {
		return xaAirH2lEmitInst(xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs), st)
	}
}

// Dispatch one AIR-H instruction. Walk the fixed record spine once, and do not unpack
// facts or attributes when an unchanged instruction can be forwarded verbatim.
func xaAirH2lInst(ins any, valtbl any, blocks any, st any) any {
	fields := alTail(ins)
	opArgs := alTail(fields)
	argMeta := alTail(opArgs)
	meta := alTail(argMeta)
	op0 := alHead(opArgs)
	op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	dsts := alHead(fields)
	src := alHead(alTail(meta))
	st0 := xaAirH2lStSetSrc(st, src)
	action := xaAirH2lVsAction(dsts, xaAirH2lStVs(st0))
	if alEq(action, alSym("skip")) {
		return st0
	} else if (!(action == nil)) {
		return xaAirH2lEmitDst(
			alHead(alHead(dsts)),
			"b1",
			"l.eq",
			[]any{
				[]any{alSym("imm-i"), 0},
				[]any{alSym("imm-i"), func() any { if alEq(action, true) { return 0 }; return 1 }()},
			},
			nil,
			st0,
		)
	} else {
		origArgs := alHead(argMeta)
		subst := xaAirH2lStSubst(st0)
		args := func() any { if ((origArgs == nil) || (alLen(subst) == 0)) { return origArgs }; return xaAirH2lSubstScan(origArgs, origArgs, subst) }()
		if (alTruthy(stringEqAt(op, 0, "l.")) ||
			alEqual(op, "h.const") ||
			alEqual(op, "call") ||
			alEqual(op, "call.clo")) {
			return xaAirH2lEmitInst(
				func() any { if alEq(args, origArgs) { return ins }; return xaAirMkInst(dsts, op0, args, alHead(meta), src, nth(2, meta)) }(),
				st0,
			)
		} else {
			return xaAirH2lInstH(
				ins,
				op0,
				op,
				dsts,
				origArgs,
				args,
				alHead(meta),
				src,
				nth(2, meta),
				subst,
				valtbl,
				blocks,
				st0,
			)
		}
	}
}

// Lower simple H-ops before handing arithmetic and runtime specializations to the slow dispatch.
// local
func xaAirH2lInstH(ins any, op0 any, op any, dsts any, origArgs any, args any, facts any, src any, attrs any, subst any, valtbl any, blocks any, st0 any) any {
	if alEqual(op, "h.refine") {
		a0 := nth(0, args)
		if (alEq(xaAirVOpTag(a0), alSym("var")) &&
			pairp(dsts) &&
			(xaSbGetVal(alHead(alHead(dsts)), subst) == nil)) {
			return xaAirH2lEmitInst(
				func() any { if alEq(args, origArgs) { return ins }; return xaAirMkInst(dsts, op0, args, facts, src, attrs) }(),
				st0,
			)
		} else if alEq(xaAirVOpTag(a0), alSym("var")) {
			return st0
		} else {
			d0ty := func() any { if pairp(dsts) { return xaAirVDstType(alHead(dsts)) }; return nil }()
			ty := func() any { if (d0ty == nil) { return "val" }; return d0ty }()
			if alEqual(ty, "i64") {
				return xaAirH2lEmitFacts(dsts, "l.add", []any{a0, []any{alSym("imm-i"), 0}}, facts, attrs, st0)
			} else {
				return xaAirH2lEmitFacts(dsts, "h.const", []any{a0}, facts, attrs, st0)
			}
		}
	} else if alEqual(op, "h.check") {
		kind := xaAirVOpArg1(nth(0, args))
		xOp := nth(1, args)
		isVar := alEq(xaAirVOpTag(xOp), alSym("var"))
		imr := func() any { if alTruthy(isVar) { return alCons(nil, st0) }; return xaAirH2lEmitFresh("val", "h.const", []any{xOp}, st0) }()
		chkOp := func() any { if alTruthy(isVar) { return xOp }; return []any{alSym("var"), alHead(imr)} }()
		ir := xaAirH2lEmitIs(kind, chkOp, nil, alTail(imr))
		cvar := alHead(ir)
		bro := xaAirH2lFreshBlk(alTail(ir))
		oblk := alHead(bro)
		i64P := alEqual(kind, "fix")
		brt := func() any { if alTruthy(i64P) { return xaAirH2lFreshBlk(alTail(bro)) }; return xaAirH2lEnsureTypeTrapBlk("type", src, alTail(bro)) }()
		tblk := alHead(brt)
		st1 := func() any {
			if alTruthy(i64P) {
				__th_1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(cvar, oblk, nil, tblk, nil, src), alTail(brt))
				__th_2 := xaAirH2lEmitTrapBlkVal(tblk, "i64", chkOp, src, __th_1)
				return xaAirH2lOpenBlk(oblk, nil, nil, __th_2)
			} else {
				__th_1 := xaAirH2lCloseBlk(xaAirH2lBrTerm(cvar, oblk, nil, tblk, nil, src), alTail(brt))
				__th_2 := xaAirH2lFinishLocalTrapBlk("type", tblk, src, __th_1)
				return xaAirH2lOpenBlk(oblk, nil, nil, __th_2)
			}
		}()
		if alTruthy(isVar) {
			return st1
		} else {
			return xaAirH2lEmitFacts(dsts, "h.const", []any{xOp}, facts, attrs, st1)
		}
	} else if alEqual(op, "h.null?") {
		dst := func() any { if pairp(dsts) { return nth(0, alHead(dsts)) }; return nil }()
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{nth(0, args)}, st0)
		return xaAirH2lEmitDst(
			dst,
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
			attrs,
			alTail(wr),
		)
	} else if (alEqual(op, "h.eq") || alEqual(op, "h.ne")) {
		dst := func() any { if pairp(dsts) { return nth(0, alHead(dsts)) }; return nil }()
		lcmp := func() any { if alEqual(op, "h.eq") { return "l.eq" }; return "l.ne" }()
		ar := xaAirH2lEmitFresh("i64", "l.val.bits", []any{nth(0, args)}, st0)
		br := xaAirH2lEmitFresh("i64", "l.val.bits", []any{nth(1, args)}, alTail(ar))
		return xaAirH2lEmitDst(
			dst,
			"b1",
			lcmp,
			[]any{[]any{alSym("var"), alHead(ar)}, []any{alSym("var"), alHead(br)}},
			attrs,
			alTail(br),
		)
	} else if alEqual(op, "h.is") {
		dst := func() any { if pairp(dsts) { return nth(0, alHead(dsts)) }; return nil }()
		kind := xaAirVOpArg1(nth(0, args))
		xOp := nth(1, args)
		return alTail(xaAirH2lEmitIs(kind, xOp, dst, st0))
	} else if alEqual(op, "h.cons") {
		return xaAirH2lEmitCons(
			nth(0, args),
			nth(1, args),
			func() any { if pairp(dsts) { return nth(0, alHead(dsts)) }; return nil }(),
			facts,
			attrs,
			st0,
		)
	} else if alEqual(op, "h.equal") {
		dst := func() any { if pairp(dsts) { return nth(0, alHead(dsts)) }; return nil }()
		hasA0 := pairp(args)
		hasA1 := alAnd(hasA0, func() any { return pairp(alTail(args)) })
		dkm := xaAirH2lStDkmap(st0)
		kb1 := func() any { if alTruthy(hasA1) { return xaAirH2lEqvImmBits(nth(1, args), valtbl, blocks) }; return nil }()
		kb0 := func() any { if ((kb1 == nil) && alTruthy(hasA0)) { return xaAirH2lEqvImmBits(nth(0, args), valtbl, blocks) }; return nil }()
		s1 := func() any { if alTruthy(hasA1) { return xaAirH2lShortStrConst(nth(1, args), valtbl, blocks, dkm) }; return nil }()
		s0 := func() any { if ((s1 == nil) && alTruthy(hasA0)) { return xaAirH2lShortStrConst(nth(0, args), valtbl, blocks, dkm) }; return nil }()
		if ((!(kb1 == nil)) && alTruthy(hasA0) && alEq(xaAirVOpTag(nth(0, args)), alSym("var"))) {
			wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{nth(0, args)}, st0)
			return xaAirH2lEmitDst(
				dst,
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), kb1}},
				attrs,
				alTail(wr),
			)
		} else if ((!(kb0 == nil)) && alTruthy(hasA1) && alEq(xaAirVOpTag(nth(1, args)), alSym("var"))) {
			wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{nth(1, args)}, st0)
			return xaAirH2lEmitDst(
				dst,
				"b1",
				"l.eq",
				[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), kb0}},
				attrs,
				alTail(wr),
			)
		} else if ((!(s1 == nil)) &&
			alTruthy(hasA0) &&
			alEq(xaAirVOpTag(nth(0, args)), alSym("var")) &&
			alTruthy(xaAirH2lOpMayBeKindP(nth(0, args), xaAirH2lStKmap(st0), valtbl, blocks, "string"))) {
			return xaAirH2lEmitEqualStr(nth(0, args), s1, dst, st0)
		} else if ((!(s0 == nil)) &&
			alTruthy(hasA1) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
			alTruthy(xaAirH2lOpMayBeKindP(nth(1, args), xaAirH2lStKmap(st0), valtbl, blocks, "string"))) {
			return xaAirH2lEmitEqualStr(nth(1, args), s0, dst, st0)
		} else {
			srr := xaAirH2lEmitFresh("val", "call.rt", alCons([]any{alSym("imm-sym"), "rt_b_equal"}, args), st0)
			swr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{[]any{alSym("var"), alHead(srr)}}, alTail(srr))
			return xaAirH2lEmitDst(
				dst,
				"b1",
				"l.ne",
				[]any{[]any{alSym("var"), alHead(swr)}, []any{alSym("imm-i"), 7}},
				attrs,
				alTail(swr),
			)
		}
	} else if (alEqual(op, "h.car") || alEqual(op, "h.cdr")) {
		return xaAirH2lLowerCarCdr(op, dsts, origArgs, args, attrs, valtbl, blocks, st0)
	} else if (alEqual(op, "h.vec.new") && (xaListLen(args) <= 12)) {
		return xaAirH2lEmitVecNew(
			args,
			func() any { if pairp(dsts) { return nth(0, alHead(dsts)) }; return nil }(),
			facts,
			attrs,
			st0,
		)
	} else {
		return xaAirH2lInstSlow(ins, op, dsts, origArgs, args, facts, src, attrs, valtbl, blocks, st0)
	}
}

// Check the kind attribute and the operand's aliases before looking up its defining AIR instruction.
func xaAirH2lArgFixP(j any, ak any, origArgs any, args any, kmap any, valtbl any, blocks any) any {
	return alOr(
		alEqual(ak, "fix"),
		func() any {
			return alOr(
				xaAirH2lOpIsKindP(nth(j, origArgs), kmap, "fix"),
				func() any {
					return func() any {
						a := nth(j, args)
						return alOr(
							xaAirH2lOpIsKindP(a, kmap, "fix"),
							func() any {
								return xaAirH2lOpKnownFixP(a, valtbl, blocks)
							},
						)
					}()
				},
			)
		},
	)
}

// Lower arithmetic, comparison, container-access, f64, and `call.rt` AIR-H ops requiring kind/constant analysis.
// Dispatches non-arithmetic ops (`h.car`/`h.cdr`, `h.vec.*`, `h.str.*`, `h.map.get`, `h.f64.*`, `call.rt`) before
// computing fixnum-pair metadata needed only by arithmetic and comparison ops.
func xaAirH2lInstSlow(ins any, op any, dsts any, origArgs any, args any, facts any, src any, attrs any, valtbl any, blocks any, st0 any) any {
	kmap := xaAirH2lStKmap(st0)
	dst := func() any { if pairp(dsts) { return nth(0, alHead(dsts)) }; return nil }()
	d0ty := func() any { if pairp(dsts) { return xaAirVDstType(alHead(dsts)) }; return nil }()
	hasA0 := pairp(args)
	hasA1 := alAnd(hasA0, func() any { return pairp(alTail(args)) })
	ak0 := func() any { if (attrs == nil) { return nil }; return alTail(xaAirVGetAttr(attrs, "k0")) }()
	ak1 := func() any { if (attrs == nil) { return nil }; return alTail(xaAirVGetAttr(attrs, "k1")) }()
	ak2 := func() any { if (attrs == nil) { return nil }; return alTail(xaAirVGetAttr(attrs, "k2")) }()
	if (alEqual(op, "h.vec.len") && (!(xaAirH2lVsLenKnown(dst, st0) == nil))) {
		return xaAirH2lEmitConstLen(xaAirH2lVsLenKnown(dst, st0), dst, st0)
	} else if (alEqual(op, "h.vec.len") &&
		alTruthy(hasA0) &&
		alTruthy(xaAirH2lOpMayBeKindP(nth(0, args), kmap, valtbl, blocks, "vec"))) {
		kvn := alOr(
			xaAirH2lKnownVecNewP(nth(0, args), valtbl),
			func() any {
				return xaAirH2lVsPlainP(dst, st0)
			},
		)
		kv := alOr(
			kvn,
			func() any {
				return alOr(
					alEqual(ak0, "vec"),
					func() any {
						return alOr(
							alAnd(pairp(origArgs), func() any { return xaAirH2lOpIsKindP(nth(0, origArgs), kmap, "vec") }),
							func() any {
								return alOr(
									alAnd(hasA0, func() any { return xaAirH2lOpIsKindP(nth(0, args), kmap, "vec") }),
									func() any {
										return alAnd(hasA0, func() any { return (!(xaAirH2lVsHdrGet(nth(0, args), st0) == nil)) })
									},
								)
							},
						)
					},
				)
			},
		)
		return xaAirH2lEmitVecLen(nth(0, args), dst, kvn, kv, st0)
	} else if (alEqual(op, "h.vec.ref") &&
		alTruthy(hasA0) &&
		alTruthy(xaAirH2lOpMayBeKindP(nth(0, args), kmap, valtbl, blocks, "vec"))) {
		isI64 := alEqual(xaAirVOpType(nth(1, args), valtbl), "i64")
		bConst := func() any { if alTruthy(isI64) { return nil }; return xaAirH2lConstFixnum(nth(1, args), valtbl, blocks) }()
		kfix1 := alOr(
			(!(bConst == nil)),
			func() any {
				return xaAirH2lArgFixP(1, ak1, origArgs, args, kmap, valtbl, blocks)
			},
		)
		kvn := alOr(
			xaAirH2lKnownVecNewP(nth(0, args), valtbl),
			func() any {
				return xaAirH2lVsPlainP(dst, st0)
			},
		)
		kv := alOr(
			kvn,
			func() any {
				return alOr(
					alEqual(ak0, "vec"),
					func() any {
						return alOr(
							alAnd(pairp(origArgs), func() any { return xaAirH2lOpIsKindP(nth(0, origArgs), kmap, "vec") }),
							func() any {
								return alOr(
									alAnd(hasA0, func() any { return xaAirH2lOpIsKindP(nth(0, args), kmap, "vec") }),
									func() any {
										return alAnd(hasA0, func() any { return (!(xaAirH2lVsHdrGet(nth(0, args), st0) == nil)) })
									},
								)
							},
						)
					},
				)
			},
		)
		ck0 := xaAirH2lConstNonnegIdx(nth(1, args), isI64, bConst, 268435454)
		ck := func() any { if (ck0 == nil) { return xaAirH2lVsNegk(dst, st0) }; return ck0 }()
		return xaAirH2lEmitVecRef(nth(0, args), nth(1, args), isI64, kfix1, kvn, kv, ck, dst, st0)
	} else if (alEqual(op, "h.str.len") &&
		alTruthy(hasA0) &&
		alTruthy(xaAirH2lOpMayBeKindP(nth(0, args), kmap, valtbl, blocks, "string"))) {
		ks := alOr(
			alEqual(ak0, "string"),
			func() any {
				return alOr(
					alAnd(
						pairp(origArgs),
						func() any {
							return xaAirH2lOpIsKindP(nth(0, origArgs), kmap, "string")
						},
					),
					func() any {
						return alAnd(hasA0, func() any { return xaAirH2lOpIsKindP(nth(0, args), kmap, "string") })
					},
				)
			},
		)
		return xaAirH2lEmitStrLen(nth(0, args), dst, ks, st0)
	} else if (alEqual(op, "h.str.byte") &&
		alTruthy(hasA0) &&
		alTruthy(xaAirH2lOpMayBeKindP(nth(0, args), kmap, valtbl, blocks, "string"))) {
		ks := alOr(
			alEqual(ak0, "string"),
			func() any {
				return alOr(
					alAnd(
						pairp(origArgs),
						func() any {
							return xaAirH2lOpIsKindP(nth(0, origArgs), kmap, "string")
						},
					),
					func() any {
						return alAnd(hasA0, func() any { return xaAirH2lOpIsKindP(nth(0, args), kmap, "string") })
					},
				)
			},
		)
		isI64 := alEqual(xaAirVOpType(nth(1, args), valtbl), "i64")
		bConst := func() any { if alTruthy(isI64) { return nil }; return xaAirH2lConstFixnum(nth(1, args), valtbl, blocks) }()
		kfix1 := alOr(
			(!(bConst == nil)),
			func() any {
				return xaAirH2lArgFixP(1, ak1, origArgs, args, kmap, valtbl, blocks)
			},
		)
		ck := xaAirH2lConstNonnegIdx(nth(1, args), isI64, bConst, 2147483600)
		return xaAirH2lEmitStrByte(nth(0, args), nth(1, args), isI64, ks, kfix1, ck, dst, st0)
	} else if (alEqual(op, "h.map.get") &&
		(alEqual(ak0, "map") ||
			(pairp(origArgs) && alTruthy(xaAirH2lOpIsKindP(nth(0, origArgs), kmap, "map"))) ||
			(alTruthy(hasA0) && alTruthy(xaAirH2lOpIsKindP(nth(0, args), kmap, "map"))))) {
		ksym := alOr(
			alEqual(ak1, "symbol"),
			func() any {
				return alOr(
					alAnd(
						pairp(origArgs),
						func() any {
							return alAnd(
								pairp(alTail(origArgs)),
								func() any {
									return alOr(
										xaAirH2lOpIsKindP(nth(1, origArgs), kmap, "symbol"),
										func() any {
											return xaAirH2lOpIsKindP(nth(1, origArgs), kmap, "sym")
										},
									)
								},
							)
						},
					),
					func() any {
						return alAnd(
							hasA1,
							func() any {
								return alOr(
									xaAirH2lOpIsKindP(nth(1, args), kmap, "symbol"),
									func() any {
										return xaAirH2lOpIsKindP(nth(1, args), kmap, "sym")
									},
								)
							},
						)
					},
				)
			},
		)
		maySym := alOr(
			(!alTruthy(hasA1)),
			func() any {
				return xaAirH2lOpMayBeKindP(nth(1, args), kmap, valtbl, blocks, "symbol")
			},
		)
		if (alTruthy(ksym) || alTruthy(maySym)) {
			return xaAirH2lEmitMapGet(nth(0, args), nth(1, args), ksym, dst, st0)
		} else {
			return xaAirH2lEmitMapGetRaw(nth(0, args), nth(1, args), dst, st0)
		}
	} else if (alEqual(op, "h.f64.box") &&
		(xaListLen(args) == 1) &&
		alEqual(xaAirVOpType(nth(0, args), valtbl), "f64") &&
		((d0ty == nil) || alEqual(d0ty, "val"))) {
		fv := func() any { if alEq(xaAirVOpTag(nth(0, args)), alSym("var")) { return xaAirVOpArg1(nth(0, args)) }; return nil }()
		if (fv == nil) {
			return xaAirH2lEmitFacts(
				dsts,
				"call.rt",
				alCons([]any{alSym("imm-sym"), "rt_f64_box"}, args),
				facts,
				attrs,
				st0,
			)
		} else {
			return alTail(xaAirH2lBoxF64To(fv, dst, facts, attrs, st0))
		}
	} else if (alEqual(op, "h.f64.unbox") &&
		(xaListLen(args) == 1) &&
		alEqual(xaAirVOpType(nth(0, args), valtbl), "val") &&
		alEqual(d0ty, "f64") &&
		alTruthy(xaAirH2lOpMayBeKindP(nth(0, args), kmap, valtbl, blocks, "f64"))) {
		kf := alOr(
			alEqual(ak0, "f64"),
			func() any {
				return alOr(
					alAnd(pairp(origArgs), func() any { return xaAirH2lOpIsKindP(nth(0, origArgs), kmap, "f64") }),
					func() any {
						return alAnd(hasA0, func() any { return xaAirH2lOpIsKindP(nth(0, args), kmap, "f64") })
					},
				)
			},
		)
		return xaAirH2lEmitF64Unbox(nth(0, args), kf, dst, st0)
	} else if (alEqual(op, "call.rt") &&
		pairp(dsts) &&
		(alTail(dsts) == nil) &&
		((d0ty == nil) || alEqual(d0ty, "val")) &&
		(xaAirVGetAttr(attrs, "cap") == nil) &&
		pairp(args) &&
		alEq(xaAirVOpTag(nth(0, args)), alSym("imm-sym"))) {
		cname := alStr(xaAirVOpArg1(nth(0, args)))
		f64Name := stringEqAt(cname, 0, "rt_b_f64_")
		blop := func() any { if alTruthy(f64Name) { return xaAirH2lF64BinLop(cname) }; return nil }()
		cpred := func() any { if alTruthy(f64Name) { return xaAirH2lF64CmpPred(cname) }; return nil }()
		tvk0 := xaAirH2lTvecRefKind(cname, args, origArgs, dsts, attrs, kmap, valtbl)
		tvk := func() any {
			if ((tvk0 == nil) &&
				(!(dst == nil)) &&
				(xaListLen(args) == 3) &&
				(alEqual(cname, "rt_b_at") || alEqual(cname, "rt_b_f64_vec_ref")) &&
				alTruthy(xaSbHasP(dst, xaAirH2lStElidebox(st0)))) {
				return alSym("f64")
			} else {
				return tvk0
			}
		}()
		if (alEqual(cname, "rt_b_numberp") &&
			(xaListLen(args) == 2) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val")) {
			if alTruthy(xaAirH2lArgFixP(1, ak1, origArgs, args, kmap, valtbl, blocks)) {
				return xaAirH2lEmitDst(dst, "val", "h.const", []any{[]any{alSym("imm-t")}}, nil, st0)
			} else {
				return xaAirH2lEmitNumberp(nth(1, args), dst, st0)
			}
		} else if ((!(dst == nil)) &&
			(!(xaAirH2lVsLenKnown(dst, st0) == nil)) &&
			(alTruthy(xaAirH2lVsTlenRtP(cname)) || alEqual(cname, "rt_b_len")) &&
			(xaListLen(args) == 2)) {
			return xaAirH2lEmitConstLen(xaAirH2lVsLenKnown(dst, st0), dst, st0)
		} else if ((alEqual(cname, "rt_b_i64_vec_len") || alEqual(cname, "rt_b_f64_vec_len")) &&
			(xaListLen(args) == 2) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
			(!(dst == nil)) &&
			alTruthy(xaAirH2lOpMayBeKindP(
				nth(1, args),
				kmap,
				valtbl,
				blocks,
				func() any { if alEqual(cname, "rt_b_i64_vec_len") { return "i64-vec" }; return "f64-vec" }(),
			))) {
			kd := func() any { if alEqual(cname, "rt_b_i64_vec_len") { return "i64-vec" }; return "f64-vec" }()
			return xaAirH2lEmitTvecLen(
				nth(1, args),
				xaAirH2lTlenSubtag(kd),
				xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, kd),
				cname,
				dst,
				st0,
			)
		} else if ((!(tvk == nil)) &&
			(((!(dst == nil)) && alTruthy(xaSbHasP(dst, xaAirH2lStElidebox(st0)))) ||
				alTruthy(xaAirH2lOpMayBeKindP(
					nth(1, args),
					kmap,
					valtbl,
					blocks,
					func() any { if alEq(tvk, alSym("f64")) { return "f64-vec" }; return "i64-vec" }(),
				)))) {
			a1 := nth(2, args)
			c2 := xaAirH2lConstFixnum(a1, valtbl, blocks)
			kf2 := alOr(
				alEqual(ak2, "fix"),
				func() any {
					return alOr(
						(!(c2 == nil)),
						func() any {
							return alOr(
								xaAirH2lOpIsKindP(a1, kmap, "fix"),
								func() any {
									return xaAirH2lOpKnownFixP(a1, valtbl, blocks)
								},
							)
						},
					)
				},
			)
			ck1 := xaAirH2lConstNonnegIdx(a1, nil, c2, 268435454)
			ck := func() any { if (ck1 == nil) { return xaAirH2lVsNegk(dst, st0) }; return ck1 }()
			known := func() any {
				if alEqual(cname, "rt_b_at") {
					return (!(tvk0 == nil))
				} else {
					return xaAirH2lArgKindP(
						1,
						ak1,
						origArgs,
						args,
						kmap,
						func() any { if alEq(tvk, alSym("f64")) { return "f64-vec" }; return "i64-vec" }(),
					)
				}
			}()
			inb := alAnd((!(ck == nil)), func() any { return xaAirH2lVsInbP(dst, st0) })
			return xaAirH2lEmitTvecRef(tvk, cname, nth(1, args), a1, known, ck, kf2, inb, dst, facts, attrs, st0)
		} else if (alEqual(cname, "rt_b_len") &&
			(xaListLen(args) == 2) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val")) {
			a0 := nth(1, args)
			oa0 := func() any { if (pairp(origArgs) && pairp(alTail(origArgs))) { return nth(1, origArgs) }; return a0 }()
			ks := alOr(
				alEqual(ak1, "string"),
				func() any {
					return alOr(
						xaAirH2lOpIsKindP(oa0, kmap, "string"),
						func() any {
							return alOr(
								xaAirH2lOpIsKindP(oa0, kmap, "str"),
								func() any {
									return alOr(
										xaAirH2lOpIsKindP(a0, kmap, "string"),
										func() any {
											return xaAirH2lOpIsKindP(a0, kmap, "str")
										},
									)
								},
							)
						},
					)
				},
			)
			kvn := alOr(xaAirH2lKnownVecNewP(a0, valtbl), func() any { return xaAirH2lVsPlainP(dst, st0) })
			kv := alOr(
				kvn,
				func() any {
					return alOr(
						alEqual(ak1, "vec"),
						func() any {
							return alOr(
								xaAirH2lOpIsKindP(oa0, kmap, "vec"),
								func() any {
									return alOr(
										xaAirH2lOpIsKindP(a0, kmap, "vec"),
										func() any {
											return (!(xaAirH2lVsHdrGet(a0, st0) == nil))
										},
									)
								},
							)
						},
					)
				},
			)
			tl := xaAirH2lArgTlenKind(1, ak1, origArgs, args, kmap)
			if alTruthy(ks) {
				return xaAirH2lEmitStrLen(a0, dst, true, st0)
			} else if alTruthy(kv) {
				return xaAirH2lEmitVecLen(a0, dst, kvn, true, st0)
			} else if ((!(tl == nil)) && (!(dst == nil))) {
				return xaAirH2lEmitTvecLen(a0, xaAirH2lTlenSubtag(tl), true, cname, dst, st0)
			} else {
				return xaAirH2lEmitInst(xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs), st0)
			}
		} else if (alEqual(cname, "rt_b_nth") &&
			(xaListLen(args) == 3) &&
			alEq(xaAirVOpTag(nth(2, args)), alSym("var")) &&
			alEqual(xaAirVOpType(nth(2, args), valtbl), "val") &&
			alTruthy(xaAirH2lOpMayBeKindP(nth(2, args), kmap, valtbl, blocks, "pair")) &&
			alTruthy(func() any {
				c := xaAirH2lConstFixnum(nth(1, args), valtbl, blocks)
				return (pairp(c) && (alTail(c) >= 0) && (alTail(c) <= 3))
			}())) {
			return xaAirH2lEmitNth(
				alTail(xaAirH2lConstFixnum(nth(1, args), valtbl, blocks)),
				nth(2, args),
				dst,
				st0,
			)
		} else if (alEqual(cname, "rt_b_at") &&
			(xaListLen(args) == 3) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
			alEqual(xaAirVOpType(nth(2, args), valtbl), "val")) {
			a0 := nth(1, args)
			a1 := nth(2, args)
			oa0 := func() any { if (pairp(origArgs) && pairp(alTail(origArgs))) { return nth(1, origArgs) }; return a0 }()
			ks := alOr(
				alEqual(ak1, "string"),
				func() any {
					return alOr(
						xaAirH2lOpIsKindP(oa0, kmap, "string"),
						func() any {
							return alOr(
								xaAirH2lOpIsKindP(oa0, kmap, "str"),
								func() any {
									return alOr(
										xaAirH2lOpIsKindP(a0, kmap, "string"),
										func() any {
											return xaAirH2lOpIsKindP(a0, kmap, "str")
										},
									)
								},
							)
						},
					)
				},
			)
			kvn := alOr(xaAirH2lKnownVecNewP(a0, valtbl), func() any { return xaAirH2lVsPlainP(dst, st0) })
			kv := alOr(
				kvn,
				func() any {
					return alOr(
						alEqual(ak1, "vec"),
						func() any {
							return alOr(
								xaAirH2lOpIsKindP(oa0, kmap, "vec"),
								func() any {
									return alOr(
										xaAirH2lOpIsKindP(a0, kmap, "vec"),
										func() any {
											return (!(xaAirH2lVsHdrGet(a0, st0) == nil))
										},
									)
								},
							)
						},
					)
				},
			)
			c2 := xaAirH2lConstFixnum(a1, valtbl, blocks)
			kf2 := alOr(
				alEqual(ak2, "fix"),
				func() any {
					return alOr(
						(!(c2 == nil)),
						func() any {
							return alOr(
								xaAirH2lOpIsKindP(a1, kmap, "fix"),
								func() any {
									return xaAirH2lOpKnownFixP(a1, valtbl, blocks)
								},
							)
						},
					)
				},
			)
			ck := xaAirH2lConstNonnegIdx(a1, nil, c2, 268435454)
			if alTruthy(ks) {
				return xaAirH2lEmitStrByte(a0, a1, nil, true, kf2, ck, dst, st0)
			} else if alTruthy(kv) {
				return xaAirH2lEmitVecRef(a0, a1, nil, kf2, kvn, true, ck, dst, st0)
			} else if (alEq(xaAirVOpTag(a0), alSym("var")) &&
				alEq(xaAirVOpTag(a1), alSym("var")) &&
				(!(dst == nil)) &&
				alTruthy(xaAirH2lOpMayBeKindP(a0, kmap, valtbl, blocks, "vec"))) {
				return xaAirH2lEmitAtFast(a0, a1, ck, kf2, dst, st0)
			} else {
				return xaAirH2lEmitInst(xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs), st0)
			}
		} else if ((alEqual(cname, "rt_fbip_u8_vec_set") || alEqual(cname, "rt_fbip_i64_vec_set")) &&
			(xaListLen(args) == 4) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
			alEqual(xaAirVOpType(nth(2, args), valtbl), "val") &&
			alEqual(xaAirVOpType(nth(3, args), valtbl), "val")) {
			return xaAirH2lEmitPackedSet(cname, args, dst, st0)
		} else if (alEqual(cname, "rt_fbip_strbuf_push_byte") &&
			(!(dst == nil)) &&
			(xaListLen(args) == 3) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
			alEqual(xaAirVOpType(nth(2, args), valtbl), "val")) {
			bOp := nth(2, args)
			kf := alOr(
				alEqual(ak2, "fix"),
				func() any {
					return alOr(
						xaAirH2lOpIsKindP(bOp, kmap, "fix"),
						func() any {
							return xaAirH2lOpKnownFixP(bOp, valtbl, blocks)
						},
					)
				},
			)
			return xaAirH2lEmitStrbufPushByte(args, kf, dst, st0)
		} else if (alEqual(cname, "rt_b_bytes_u32_at") &&
			(xaListLen(args) == 3) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
			alEqual(xaAirVOpType(nth(2, args), valtbl), "val") &&
			alTruthy(xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "string"))) {
			idx := nth(2, args)
			c := xaAirH2lConstFixnum(idx, valtbl, blocks)
			ck := xaAirH2lConstNonnegIdx(idx, nil, c, 268435450)
			kf := alOr(alEqual(ak2, "fix"), func() any { return xaAirH2lOpKnownFixP(idx, valtbl, blocks) })
			return xaAirH2lEmitStrWord(nth(1, args), idx, nil, true, kf, ck, "i32", cname, dst, st0)
		} else if (alEqual(cname, "rt_b_bytes_skip_ws") &&
			(xaListLen(args) == 3) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(2, args)), alSym("var")) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
			alEqual(xaAirVOpType(nth(2, args), valtbl), "val") &&
			alTruthy(xaAirH2lOpMayBeKindP(nth(1, args), kmap, valtbl, blocks, "string"))) {
			a0 := nth(1, args)
			a1 := nth(2, args)
			oa0 := func() any { if (pairp(origArgs) && pairp(alTail(origArgs))) { return nth(1, origArgs) }; return a0 }()
			oa1 := func() any { if (pairp(origArgs) && pairp(alTail(origArgs)) && pairp(alTail(alTail(origArgs)))) { return nth(2, origArgs) }; return a1 }()
			ks := alOr(
				alEqual(ak1, "string"),
				func() any {
					return alOr(
						xaAirH2lOpIsKindP(oa0, kmap, "string"),
						func() any {
							return alOr(
								xaAirH2lOpIsKindP(oa0, kmap, "str"),
								func() any {
									return alOr(
										xaAirH2lOpIsKindP(a0, kmap, "string"),
										func() any {
											return xaAirH2lOpIsKindP(a0, kmap, "str")
										},
									)
								},
							)
						},
					)
				},
			)
			kf := alOr(
				alEqual(ak2, "fix"),
				func() any {
					return alOr(
						xaAirH2lOpIsKindP(oa1, kmap, "fix"),
						func() any {
							return alOr(
								xaAirH2lOpIsKindP(a1, kmap, "fix"),
								func() any {
									return xaAirH2lOpKnownFixP(a1, valtbl, blocks)
								},
							)
						},
					)
				},
			)
			return xaAirH2lEmitSkipWs(a0, a1, ks, kf, dst, st0)
		} else if (alEqual(cname, "rt_b_f64") &&
			(xaListLen(args) == 2) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val")) {
			bConst := xaAirH2lConstFixnum(nth(1, args), valtbl, blocks)
			kfix1 := alOr(
				(!(bConst == nil)),
				func() any {
					return xaAirH2lArgFixP(1, ak1, origArgs, args, kmap, valtbl, blocks)
				},
			)
			if alTruthy(kfix1) {
				return xaAirH2lEmitF64FromFix(nth(1, args), bConst, dst, facts, attrs, st0)
			} else if ((!(dst == nil)) && alTruthy(xaSbHasP(dst, xaAirH2lStElidebox(st0)))) {
				return xaAirH2lEmitF64DynUnboxed(nth(1, args), dst, st0)
			} else {
				return xaAirH2lEmitInst(xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs), st0)
			}
		} else if (alEqual(cname, "rt_b_f64_to_str") &&
			(xaListLen(args) == 2) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val")) {
			bConst := xaAirH2lConstFixnum(nth(1, args), valtbl, blocks)
			kfix1 := alOr(
				(!(bConst == nil)),
				func() any {
					return xaAirH2lArgFixP(1, ak1, origArgs, args, kmap, valtbl, blocks)
				},
			)
			return xaAirH2lEmitF64ToStr(ins, args, origArgs, dsts, facts, attrs, kmap, kfix1, bConst, src, st0)
		} else if ((!(blop == nil)) &&
			(xaListLen(args) == 3) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
			alEqual(xaAirVOpType(nth(2, args), valtbl), "val") &&
			alTruthy(xaAirH2lOpMayBeKindP(nth(1, args), kmap, valtbl, blocks, "f64")) &&
			alTruthy(xaAirH2lOpMayBeKindP(nth(2, args), kmap, valtbl, blocks, "f64"))) {
			ka := alOr(
				xaAirH2lOpIsKindP(nth(1, origArgs), kmap, "f64"),
				func() any {
					return xaAirH2lOpIsKindP(nth(1, args), kmap, "f64")
				},
			)
			kb := alOr(
				xaAirH2lOpIsKindP(nth(2, origArgs), kmap, "f64"),
				func() any {
					return xaAirH2lOpIsKindP(nth(2, args), kmap, "f64")
				},
			)
			return xaAirH2lEmitF64Bin(blop, cname, nth(1, args), nth(2, args), ka, kb, dst, facts, attrs, st0)
		} else if (alEqual(cname, "rt_b_f64_sqrt") &&
			(xaListLen(args) == 2) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
			alTruthy(xaAirH2lOpMayBeKindP(nth(1, args), kmap, valtbl, blocks, "f64"))) {
			ka := alOr(
				xaAirH2lOpIsKindP(nth(1, origArgs), kmap, "f64"),
				func() any {
					return xaAirH2lOpIsKindP(nth(1, args), kmap, "f64")
				},
			)
			return xaAirH2lEmitF64Sqrt(nth(1, args), ka, dst, facts, attrs, st0)
		} else if ((!(cpred == nil)) &&
			(xaListLen(args) == 3) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
			alEqual(xaAirVOpType(nth(2, args), valtbl), "val") &&
			alTruthy(xaAirH2lOpMayBeKindP(nth(1, args), kmap, valtbl, blocks, "f64")) &&
			alTruthy(xaAirH2lOpMayBeKindP(nth(2, args), kmap, valtbl, blocks, "f64"))) {
			ka := alOr(
				xaAirH2lOpIsKindP(nth(1, origArgs), kmap, "f64"),
				func() any {
					return xaAirH2lOpIsKindP(nth(1, args), kmap, "f64")
				},
			)
			kb := alOr(
				xaAirH2lOpIsKindP(nth(2, origArgs), kmap, "f64"),
				func() any {
					return xaAirH2lOpIsKindP(nth(2, args), kmap, "f64")
				},
			)
			return xaAirH2lEmitF64Cmp(cpred, cname, nth(1, args), nth(2, args), ka, kb, dst, st0)
		} else {
			return xaAirH2lEmitInst(xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs), st0)
		}
	} else {
		fxP := stringEqAt(op, 0, "h.fx.")
		gai := func() any { if alTruthy(fxP) { return nil }; return xaAirH2lGenArithInfoAttrs(op, attrs) }()
		gci := func() any { if alTruthy(fxP) { return nil }; return xaAirH2lGenCmpInfo(op) }()
		if ((alTruthy(fxP) &&
				((!(xaAirH2lFxBinLOp(op) == nil)) ||
					(!(xaAirH2lFxCmpLOp(op) == nil)) ||
					alEqual(op, "h.fx.mul") ||
					alEqual(op, "h.fx.shl") ||
					alEqual(op, "h.fx.shr") ||
					alEqual(op, "h.fx.div") ||
					alEqual(op, "h.fx.mod"))) ||
			(!(gai == nil)) ||
			(!(gci == nil)) ||
			alEqual(op, "h.div") ||
			alEqual(op, "h.mod")) {
			aConst := func() any { if alTruthy(hasA0) { return xaAirH2lConstFixnum(nth(0, args), valtbl, blocks) }; return nil }()
			bConst := func() any { if alTruthy(hasA1) { return xaAirH2lConstFixnum(nth(1, args), valtbl, blocks) }; return nil }()
			kfix0 := alOr(
				(!(aConst == nil)),
				func() any {
					return xaAirH2lArgFixP(0, ak0, origArgs, args, kmap, valtbl, blocks)
				},
			)
			kfix1 := alOr(
				(!(bConst == nil)),
				func() any {
					return xaAirH2lArgFixP(1, ak1, origArgs, args, kmap, valtbl, blocks)
				},
			)
			dvp := func() any { if (alEqual(op, "h.fx.eq") && (!(dst == nil))) { return xaAirH2lFxEq0Mod(origArgs, args, aConst, bConst, valtbl, blocks, xaAirH2lStSubst(st0)) }; return nil }()
			if (!(dvp == nil)) {
				return xaAirH2lEmitFxDivisible(alHead(dvp), alTail(dvp), dst, st0)
			} else if (!(gai == nil)) {
				return xaAirH2lEmitGenArith(gai, nth(0, args), nth(1, args), dst, kfix0, kfix1, aConst, bConst, st0)
			} else if (!(gci == nil)) {
				return xaAirH2lEmitGenCmp(gci, nth(0, args), nth(1, args), dst, kfix0, kfix1, aConst, bConst, st0)
			} else if (alEqual(op, "h.div") || alEqual(op, "h.mod")) {
				return xaAirH2lEmitGenDivmod(
					alEqual(op, "h.div"),
					nth(0, args),
					nth(1, args),
					dst,
					kfix0,
					kfix1,
					aConst,
					bConst,
					st0,
				)
			} else {
				return xaAirH2lEmitFx(op, nth(0, args), nth(1, args), dst, attrs, kfix0, kfix1, aConst, bConst, st0)
			}
		} else {
			rtn := xaAirH2lRtOpName(op, args)
			if (rtn == nil) {
				return xaAirH2lEmitInst(
					func() any { if alEq(args, origArgs) { return ins }; return xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs) }(),
					st0,
				)
			} else {
				br := xaAirH2lBoxI64IdxOp(op, args, valtbl, st0)
				rargs := alHead(br)
				st1 := alTail(br)
				rattrs := xaAirH2lReuseAttrs(op, attrs)
				return xaAirH2lEmitFacts(
					dsts,
					"call.rt",
					alCons([]any{alSym("imm-sym"), rtn}, rargs),
					facts,
					rattrs,
					st1,
				)
			}
		}
	}
}

// Classify an instruction as an inline unboxed-f64 consumer (`'unbox`, `'sqrt`, `'f64-to-str`, or
// `'bin`) that can read `f64-unbox-map` directly.
func xaAirH2lIsF64ConsumerOpP(op any, args any, dsts any, attrs any, valtbl any) any {
	if (alEqual(op, "h.f64.unbox") &&
		(xaListLen(args) == 1) &&
		pairp(dsts) &&
		(alTail(dsts) == nil) &&
		alEqual(xaAirVOpType(nth(0, args), valtbl), "val") &&
		alEqual(xaAirVDstType(alHead(dsts)), "f64")) {
		return alSym("unbox")
	} else if (alEqual(op, "call.rt") &&
		pairp(dsts) &&
		(alTail(dsts) == nil) &&
		alTruthy(func() any {
			d0ty := xaAirVDstType(alHead(dsts))
			return ((d0ty == nil) || alEqual(d0ty, "val"))
		}()) &&
		(xaAirVGetAttr(attrs, "cap") == nil) &&
		pairp(args) &&
		alEq(xaAirVOpTag(nth(0, args)), alSym("imm-sym"))) {
		cname := alStr(xaAirVOpArg1(nth(0, args)))
		if (alEqual(cname, "rt_b_f64_sqrt") &&
			(xaListLen(args) == 2) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val")) {
			return alSym("sqrt")
		} else if (alEqual(cname, "rt_b_f64_to_str") &&
			(xaListLen(args) == 2) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val")) {
			return alSym("f64-to-str")
		} else if (((!(xaAirH2lF64BinLop(cname) == nil)) || (!(xaAirH2lF64CmpPred(cname) == nil))) &&
			(xaListLen(args) == 3) &&
			alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
			alEqual(xaAirVOpType(nth(2, args), valtbl), "val")) {
			return alSym("bin")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether an instruction produces a boxed `f64` (`h.f64.box`, known-f64 `f64` math/sqrt, `rt_b_f64`, or a
// typed `f64-vec` element read) eligible for box elision.
func xaAirH2lIsF64BoxCandP(op any, args any, origArgs any, dsts any, attrs any, valtbl any, blocks any, kmap any) any {
	if (!(pairp(dsts) && (alTail(dsts) == nil))) {
		return nil
	} else {
		d0ty := xaAirVDstType(alHead(dsts))
		if (alEqual(op, "h.f64.box") &&
			(xaListLen(args) == 1) &&
			alEqual(xaAirVOpType(nth(0, args), valtbl), "f64") &&
			((d0ty == nil) || alEqual(d0ty, "val")) &&
			alEq(xaAirVOpTag(nth(0, args)), alSym("var"))) {
			return true
		} else if (alEqual(op, "call.rt") &&
			((d0ty == nil) || alEqual(d0ty, "val")) &&
			(xaAirVGetAttr(attrs, "cap") == nil) &&
			pairp(args) &&
			alEq(xaAirVOpTag(nth(0, args)), alSym("imm-sym"))) {
			cname := alStr(xaAirVOpArg1(nth(0, args)))
			if ((!(xaAirH2lF64BinLop(cname) == nil)) &&
				(xaListLen(args) == 3) &&
				alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
				alEqual(xaAirVOpType(nth(2, args), valtbl), "val")) {
				return alAnd(
					alOr(
						xaAirH2lOpIsKindP(nth(1, origArgs), kmap, "f64"),
						func() any {
							return xaAirH2lOpIsKindP(nth(1, args), kmap, "f64")
						},
					),
					func() any {
						return alOr(
							xaAirH2lOpIsKindP(nth(2, origArgs), kmap, "f64"),
							func() any {
								return xaAirH2lOpIsKindP(nth(2, args), kmap, "f64")
							},
						)
					},
				)
			} else if (alEqual(cname, "rt_b_f64_sqrt") &&
				(xaListLen(args) == 2) &&
				alEqual(xaAirVOpType(nth(1, args), valtbl), "val")) {
				return alOr(
					xaAirH2lOpIsKindP(nth(1, origArgs), kmap, "f64"),
					func() any {
						return xaAirH2lOpIsKindP(nth(1, args), kmap, "f64")
					},
				)
			} else if (alEqual(cname, "rt_b_f64") &&
				(xaListLen(args) == 2) &&
				alEqual(xaAirVOpType(nth(1, args), valtbl), "val")) {
				return true
			} else if alEq(xaAirH2lTvecRefKind(cname, args, origArgs, dsts, attrs, kmap, valtbl), alSym("f64")) {
				return true
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Boxes of raw f64 parameters may unbox from their dominating parameter in every block.
// local
func xaAirH2lPboxAdd(op any, dst any, args any, valtbl any, pbox any) any {
	if (alEqual(op, "h.f64.box") &&
		pairp(args) &&
		(alTail(args) == nil) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
		name := xaAirVOpArg1(alHead(args))
		ve := xaAirVValEntry(name, valtbl)
		if ((!(ve == nil)) && alEqual(alStr(nth(1, ve)), "f64") && alEqual(alStr(nth(5, ve)), "param")) {
			return alPut(pbox, dst, name)
		} else {
			return pbox
		}
	} else {
		return pbox
	}
}

// Confirm post-propagation box-elision candidates and collect raw parameter boxes from the same shortlist.
// local
func xaAirH2lF64Sites(sites any, valtbl any, blocks any, subst any, kmap any, defBlk any, cands any, pbox any) any {
	if (sites == nil) {
		return []any{defBlk, cands, pbox}
	} else {
		site := alHead(sites)
		ins := alTail(site)
		dsts := xaAirInstDsts(ins)
		dst := alHead(alHead(dsts))
		op := alStr(xaAirInstOp(ins))
		origArgs := xaAirInstArgs(ins)
		args := xaAirH2lSubstOps(origArgs, subst)
		cand := xaAirH2lIsF64BoxCandP(op, args, origArgs, dsts, xaAirInstAttrs(ins), valtbl, blocks, kmap)
		return xaAirH2lF64Sites(
			alTail(sites),
			valtbl,
			blocks,
			subst,
			kmap,
			func() any { if alTruthy(cand) { return alPut(defBlk, dst, alHead(site)) }; return defBlk }(),
			func() any { if alTruthy(cand) { return alCons(dst, cands) }; return cands }(),
			xaAirH2lPboxAdd(op, dst, origArgs, valtbl, pbox),
		)
	}
}

// Mark every SSA variable (and its substitution root) referenced in arbitrary operands or terminators as
// requiring a boxed representation.
func xaAirH2lMarkVarsStk(stk any, subst any, mustBox any) any {
	if (stk == nil) {
		return mustBox
	} else {
		opnd := alHead(stk)
		rem := alTail(stk)
		if (!pairp(opnd)) {
			return xaAirH2lMarkVarsStk(rem, subst, mustBox)
		} else {
			tag := alHead(opnd)
			if alEq(tag, alSym("var")) {
				vn := nth(1, opnd)
				rv := xaAirH2lResolveVar(vn, subst, 0)
				mb1 := xaSbPut(vn, true, mustBox)
				return xaAirH2lMarkVarsStk(
					rem,
					subst,
					func() any { if alEqual(rv, vn) { return mb1 }; return xaSbPut(rv, true, mb1) }(),
				)
			} else if alEq(tag, alSym("blk-ref")) {
				return xaAirH2lMarkVarsStk(xaAppendFast(nth(2, opnd), rem), subst, mustBox)
			} else if alEq(tag, alSym("sw-arm")) {
				return xaAirH2lMarkVarsStk(alCons(nth(2, opnd), rem), subst, mustBox)
			} else {
				return xaAirH2lMarkVarsStk(rem, subst, mustBox)
			}
		}
	}
}

// Mark an f64 consumer operand as `must-box` if it crosses a basic-block boundary, differs from its
// substitution alias, or pairs with a non-f64 sibling.
func xaAirH2lMarkF64Arg(opnd any, origOpnd any, b any, otherOp any, otherOrigOp any, isBin any, defBlk any, kmap any, pbox any, mustBox any) any {
	mb0 := func() any {
		if (alEq(xaAirVOpTag(origOpnd), alSym("var")) &&
			((!(alEq(xaAirVOpTag(opnd), alSym("var")))) ||
				(!(alEqual(xaAirVOpArg1(origOpnd), xaAirVOpArg1(opnd)))))) {
			return xaSbPut(xaAirVOpArg1(origOpnd), true, mustBox)
		} else {
			return mustBox
		}
	}()
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return mb0
	} else {
		vn := xaAirVOpArg1(opnd)
		db := xaSbGetVal(vn, defBlk)
		if (((db == nil) || (!(db == b))) && (!(alTruthy(xaSbHasP(vn, pbox))))) {
			return xaSbPut(vn, true, mb0)
		} else if (alTruthy(isBin) &&
			(!(alTruthy(xaAirH2lOpIsKindP(otherOrigOp, kmap, "f64")) ||
				alTruthy(xaAirH2lOpIsKindP(otherOp, kmap, "f64"))))) {
			return xaSbPut(vn, true, mb0)
		} else {
			return mb0
		}
	}
}

// Scan a block's instructions to mark every SSA value that escapes an intra-block unboxed f64 consumer
// as `must-box`.
func xaAirH2lScanF64UsesInsts(insts any, i any, n any, b any, valtbl any, subst any, defBlk any, kmap any, pbox any, mustBox any) any {
	if (i >= n) {
		return mustBox
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		dsts := xaAirInstDsts(ins)
		origArgs := xaAirInstArgs(ins)
		args := xaAirH2lSubstOps(origArgs, subst)
		ckind := xaAirH2lIsF64ConsumerOpP(op, args, dsts, xaAirInstAttrs(ins), valtbl)
		nmb := func() any {
			if alEq(ckind, alSym("unbox")) {
				return xaAirH2lMarkF64Arg(
					nth(0, args),
					nth(0, origArgs),
					b,
					nil,
					nil,
					nil,
					defBlk,
					kmap,
					pbox,
					mustBox,
				)
			} else if alEq(ckind, alSym("sqrt")) {
				return xaAirH2lMarkF64Arg(
					nth(1, args),
					nth(1, origArgs),
					b,
					nil,
					nil,
					nil,
					defBlk,
					kmap,
					pbox,
					mustBox,
				)
			} else if alEq(ckind, alSym("f64-to-str")) {
				return xaAirH2lMarkF64Arg(
					nth(1, args),
					nth(1, origArgs),
					b,
					nil,
					nil,
					nil,
					defBlk,
					kmap,
					pbox,
					mustBox,
				)
			} else if alEq(ckind, alSym("bin")) {
				mb1 := xaAirH2lMarkF64Arg(
					nth(1, args),
					nth(1, origArgs),
					b,
					nth(2, args),
					nth(2, origArgs),
					true,
					defBlk,
					kmap,
					pbox,
					mustBox,
				)
				return xaAirH2lMarkF64Arg(
					nth(2, args),
					nth(2, origArgs),
					b,
					nth(1, args),
					nth(1, origArgs),
					true,
					defBlk,
					kmap,
					pbox,
					mb1,
				)
			} else {
				return xaAirH2lMarkVarsStk(origArgs, subst, mustBox)
			}
		}()
		return xaAirH2lScanF64UsesInsts(insts, alWrap((i + 1)), n, b, valtbl, subst, defBlk, kmap, pbox, nmb)
	}
}

// Mark the edge arguments of one `blk-ref` as `must-box`, except an argument defined in this block `b` that flows into
// an unboxed f64 parameter (`conv`): its raw value is still in the block's `f64-unbox-map` at the terminator.
func xaAirH2lFpMarkEdgeArgs(args any, qs any, b any, subst any, defBlk any, conv any, mustBox any) any {
	if (args == nil) {
		return mustBox
	} else {
		a := alHead(args)
		q := func() any { if pairp(qs) { return alHead(qs) }; return nil }()
		rv := func() any { if alEq(xaAirVOpTag(a), alSym("var")) { return xaAirH2lResolveVar(xaAirVOpArg1(a), subst, 0) }; return nil }()
		keep := alAnd(
			(!(rv == nil)),
			func() any {
				return alAnd(
					pairp(q),
					func() any {
						return alAnd(xaSbHasP(nth(0, q), conv), func() any { return alEqual(xaSbGetVal(rv, defBlk), b) })
					},
				)
			},
		)
		return xaAirH2lFpMarkEdgeArgs(
			alTail(args),
			func() any { if pairp(qs) { return alTail(qs) }; return nil }(),
			b,
			subst,
			defBlk,
			conv,
			func() any { if alTruthy(keep) { return mustBox }; return xaAirH2lMarkVarsStk([]any{a}, subst, mustBox) }(),
		)
	}
}

// Mark terminator operands as `must-box` (see `xa-air-h2l-fp-mark-edge-args` for edges into unboxed f64 params).
func xaAirH2lFpMarkTerm(ops any, b any, subst any, defBlk any, conv any, bpm any, mustBox any) any {
	if (ops == nil) {
		return mustBox
	} else {
		o := alHead(ops)
		if (pairp(o) && alEq(alHead(o), alSym("blk-ref"))) {
			return xaAirH2lFpMarkTerm(
				alTail(ops),
				b,
				subst,
				defBlk,
				conv,
				bpm,
				xaAirH2lFpMarkEdgeArgs(nth(2, o), xaSbGetVal(nth(1, o), bpm), b, subst, defBlk, conv, mustBox),
			)
		} else if (pairp(o) && alEq(alHead(o), alSym("sw-arm"))) {
			return xaAirH2lFpMarkTerm(alCons(nth(2, o), alTail(ops)), b, subst, defBlk, conv, bpm, mustBox)
		} else {
			return xaAirH2lFpMarkTerm(
				alTail(ops),
				b,
				subst,
				defBlk,
				conv,
				bpm,
				xaAirH2lMarkVarsStk([]any{o}, subst, mustBox),
			)
		}
	}
}

// Scan all instructions and terminators of a function to compute the complete `must-box` set for f64
// box-elision analysis.
func xaAirH2lScanF64UsesBlks(blocks any, b any, nb any, valtbl any, subst any, defBlk any, kmap any, conv any, bpm any, pbox any, mustBox any) any {
	if (b >= nb) {
		return mustBox
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		mb1 := xaAirH2lScanF64UsesInsts(insts, 0, alLen(insts), b, valtbl, subst, defBlk, kmap, pbox, mustBox)
		term := xaAirBlkTerm(blk)
		mb2 := func() any {
			if (term == nil) {
				return mb1
			} else if (alLen(conv) == 0) {
				return xaAirH2lMarkVarsStk(xaAirTermArgs(term), subst, mb1)
			} else {
				return xaAirH2lFpMarkTerm(xaAirTermArgs(term), b, subst, defBlk, conv, bpm, mb1)
			}
		}()
		return xaAirH2lScanF64UsesBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			valtbl,
			subst,
			defBlk,
			kmap,
			conv,
			bpm,
			pbox,
			mb2,
		)
	}
}

// Subtract `must-box` variables from box-elision candidates to form the final `elide-box-set`.
func xaAirH2lBuildElideSet(cands XaAirLStrList, mustBox XaAirLStrSet, acc XaAirLStrSet) XaAirLStrSet {
	if (cands == nil) {
		return acc
	} else {
		v := alHead(cands)
		return xaAirH2lBuildElideSet(
			alTail(cands),
			mustBox,
			func() any { if alHas(mustBox, v) { return acc }; return alPut(acc, v, true) }(),
		)
	}
}

// For converted loop edges, preserve the same-block test even when substitution roots are not box candidates.
// local
func xaAirH2lSingleDefBlocks(blocks any, b any, nb any, insts any, i any, n any, acc any) any {
	if (i < n) {
		ds := xaAirInstDsts(alVecRef(insts, i))
		return xaAirH2lSingleDefBlocks(
			blocks,
			b,
			nb,
			insts,
			alWrap((i + 1)),
			n,
			func() any { if (pairp(ds) && (alTail(ds) == nil)) { return alPut(acc, alHead(alHead(ds)), alWrap((b - 1))) }; return acc }(),
		)
	} else if (b >= nb) {
		return acc
	} else {
		v := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirH2lSingleDefBlocks(blocks, alWrap((b + 1)), nb, v, 0, alLen(v), acc)
	}
}

// Compute the subset of box candidates whose uses can consume their unboxed representations.
// local
func xaAirH2lF64ElideSet(blocks any, nb any, valtbl any, subst any, kmap any, conv any, bpm any, info any) any {
	cands := nth(1, info)
	if (cands == nil) {
		return map[any]any{}
	} else {
		defs := func() any { if (alLen(conv) == 0) { return alHead(info) }; return xaAirH2lSingleDefBlocks(blocks, 0, nb, nil, 0, 0, map[any]any{}) }()
		mb := xaAirH2lScanF64UsesBlks(
			blocks,
			0,
			nb,
			valtbl,
			subst,
			defs,
			kmap,
			conv,
			bpm,
			nth(2, info),
			map[any]any{},
		)
		return xaAirH2lBuildElideSet(cands, mb, map[any]any{})
	}
}

// Drop candidates used by an instruction or terminator of another block.
func xaAirH2lLocalfPrune(blocks any, b any, nb any, cands any) any {
	if (b >= nb) {
		return cands
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		c1 := xaAirH2lLocalfPruneInsts(xaAirBlkInsts(blk), 0, b, cands)
		return xaAirH2lLocalfPrune(
			blocks,
			alWrap((b + 1)),
			nb,
			func() any { if (term == nil) { return c1 }; return xaAirH2lLocalfPruneOps(xaAirTermArgs(term), b, c1) }(),
		)
	}
}

// Prune over one block's instruction operands.
func xaAirH2lLocalfPruneInsts(insts any, i any, b any, cands any) any {
	if (i >= alLen(insts)) {
		return cands
	} else {
		return xaAirH2lLocalfPruneInsts(
			insts,
			alWrap((i + 1)),
			b,
			xaAirH2lLocalfPruneOps(xaAirInstArgs(alVecRef(insts, i)), b, cands),
		)
	}
}

// Prune over an operand list (nested `blk-ref`/`sw-arm` arguments included).
func xaAirH2lLocalfPruneOps(ops any, b any, cands any) any {
	if (ops == nil) {
		return cands
	} else {
		o := alHead(ops)
		if (!pairp(o)) {
			return xaAirH2lLocalfPruneOps(alTail(ops), b, cands)
		} else if alEq(alHead(o), alSym("var")) {
			db := xaSbGetVal(nth(1, o), cands)
			return xaAirH2lLocalfPruneOps(
				alTail(ops),
				b,
				func() any { if ((db == nil) || (db == b)) { return cands }; return alDel(cands, nth(1, o)) }(),
			)
		} else if alEq(alHead(o), alSym("blk-ref")) {
			return xaAirH2lLocalfPruneOps(xaAppendFast(nth(2, o), alTail(ops)), b, cands)
		} else if alEq(alHead(o), alSym("sw-arm")) {
			return xaAirH2lLocalfPruneOps(alCons(nth(2, o), alTail(ops)), b, cands)
		} else {
			return xaAirH2lLocalfPruneOps(alTail(ops), b, cands)
		}
	}
}

// Union of two `name -> raw` maps (entries of `b` win).
func xaAirH2lMergeMaps(ks any, b any, a any) any {
	if (ks == nil) {
		return a
	} else {
		return xaAirH2lMergeMaps(alTail(ks), b, xaSbPut(alHead(ks), xaSbGetVal(alHead(ks), b), a))
	}
}

// Map block names to their AIR-H parameter lists (edge positions -> target parameters).
func xaAirH2lFpBparams(blocks any, b any, nb any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		return xaAirH2lFpBparams(
			blocks,
			alWrap((b + 1)),
			nb,
			xaSbPut(xaAirBlkName(blk), xaAirBlkParams(blk), acc),
		)
	}
}

// True when an operand list holds only SSA variables.
func xaAirH2lFpAllVarsP(ops any) any {
	if (ops == nil) {
		return true
	} else if alEq(xaAirVOpTag(alHead(ops)), alSym("var")) {
		return xaAirH2lFpAllVarsP(alTail(ops))
	} else {
		return nil
	}
}

// Unbox only arguments of unconditional jumps; a load on a conditional edge could execute on its untaken path.
// local
func xaAirH2lFpEdgesOkP(edges any, nps any, blocks any) any {
	if (edges == nil) {
		return true
	} else {
		edge := alHead(edges)
		args := alTail(edge)
		term := xaAirBlkTerm(alVecRef(blocks, alHead(edge)))
		return alAnd(
			alEqual(alStr(xaAirTermOp(term)), "jump"),
			func() any {
				return alAnd(
					(xaListLen(args) == nps),
					func() any {
						return alAnd(
							xaAirH2lFpAllVarsP(args),
							func() any {
								return xaAirH2lFpEdgesOkP(alTail(edges), nps, blocks)
							},
						)
					},
				)
			},
		)
	}
}

// Add a block's `val` parameters whose kind is `f64` to the candidate set.
func xaAirH2lFpCandParams(ps any, kmap any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		p := alHead(ps)
		return xaAirH2lFpCandParams(
			alTail(ps),
			kmap,
			func() any { if (alEqual(alStr(nth(1, p)), "val") && alEqual(xaSbGetVal(nth(0, p), kmap), "f64")) { return xaSbPut(nth(0, p), true, acc) }; return acc }(),
		)
	}
}

// Candidate parameters of non-entry, non-handler `loop-header` blocks that no instruction operand names, that only
// unconditional `jump`s enter, and whose incoming edges all pass one variable per parameter.
// local
func xaAirH2lFpCands(blocks any, b any, nb any, emap any, irefs any, kmap any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		ps := xaAirBlkParams(blk)
		attrs := xaAirBlkAttrs(blk)
		edges := xaSbGetVal(bname, emap)
		ok := alAnd(
			pairp(ps),
			func() any {
				return alAnd(
					pairp(edges),
					func() any {
						return alAnd(
							xaAirVHasAttrP(attrs, "loop-header"),
							func() any {
								return alAnd(
									(!(alTruthy(xaAirVHasAttrP(attrs, "handler")))),
									func() any {
										return alAnd(
											(xaSbGetVal(bname, irefs) == nil),
											func() any {
												return xaAirH2lFpEdgesOkP(edges, xaListLen(ps), blocks)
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
		return xaAirH2lFpCands(
			blocks,
			alWrap((b + 1)),
			nb,
			emap,
			irefs,
			kmap,
			func() any { if alTruthy(ok) { return xaAirH2lFpCandParams(ps, kmap, acc) }; return acc }(),
		)
	}
}

// Mark every candidate variable occurring anywhere in an operand stack (nested `blk-ref`/`sw-arm` included) as bad.
func xaAirH2lFpBadOps(stk any, cands any, bad any) any {
	if (stk == nil) {
		return bad
	} else {
		o := alHead(stk)
		rem := alTail(stk)
		if (!pairp(o)) {
			return xaAirH2lFpBadOps(rem, cands, bad)
		} else if alEq(alHead(o), alSym("var")) {
			return xaAirH2lFpBadOps(
				rem,
				cands,
				func() any { if alTruthy(xaSbHasP(nth(1, o), cands)) { return xaSbPut(nth(1, o), true, bad) }; return bad }(),
			)
		} else if alEq(alHead(o), alSym("blk-ref")) {
			return xaAirH2lFpBadOps(xaAppendFast(nth(2, o), rem), cands, bad)
		} else if alEq(alHead(o), alSym("sw-arm")) {
			return xaAirH2lFpBadOps(alCons(nth(2, o), rem), cands, bad)
		} else {
			return xaAirH2lFpBadOps(rem, cands, bad)
		}
	}
}

// A candidate operand of a binary f64 op stays raw only when the other operand is known f64 (else the op's cold
// runtime fallback would need the box).
func xaAirH2lFpBinOpnd(opnd any, other any, otherOrig any, cands any, kmap any, bad any) any {
	if (alEq(xaAirVOpTag(opnd), alSym("var")) &&
		alTruthy(xaSbHasP(xaAirVOpArg1(opnd), cands)) &&
		(!(alTruthy(xaAirH2lOpIsKindP(other, kmap, "f64")) ||
			alTruthy(xaAirH2lOpIsKindP(otherOrig, kmap, "f64"))))) {
		return xaSbPut(xaAirVOpArg1(opnd), true, bad)
	} else {
		return bad
	}
}

// Scan one block's instructions: candidates are fine as inline f64 consumer operands, bad anywhere else.
func xaAirH2lFpScanInsts(insts any, i any, n any, subst any, valtbl any, cands any, kmap any, bad any) any {
	if (i >= n) {
		return bad
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		origArgs := xaAirInstArgs(ins)
		args := xaAirH2lSubstOps(origArgs, subst)
		ck := func() any { if alEqual(op, "h.refine") { return alSym("skip") }; return xaAirH2lIsF64ConsumerOpP(op, args, xaAirInstDsts(ins), xaAirInstAttrs(ins), valtbl) }()
		nbad := func() any {
			if (alEq(ck, alSym("skip")) ||
				alEq(ck, alSym("unbox")) ||
				alEq(ck, alSym("sqrt")) ||
				alEq(ck, alSym("f64-to-str"))) {
				return bad
			} else if alEq(ck, alSym("bin")) {
				return xaAirH2lFpBinOpnd(
					nth(2, args),
					nth(1, args),
					nth(1, origArgs),
					cands,
					kmap,
					xaAirH2lFpBinOpnd(nth(1, args), nth(2, args), nth(2, origArgs), cands, kmap, bad),
				)
			} else {
				return xaAirH2lFpBadOps(args, cands, bad)
			}
		}()
		return xaAirH2lFpScanInsts(insts, alWrap((i + 1)), n, subst, valtbl, cands, kmap, nbad)
	}
}

// Record the edge uses of one `blk-ref`: a candidate passed to a candidate parameter depends on it, to anything
// else it is bad. Returns `(bad . deps)`.
func xaAirH2lFpEdgeUses(args any, qs any, cands any, bad any, deps any) any {
	if (args == nil) {
		return alCons(bad, deps)
	} else {
		a := alHead(args)
		q := func() any { if pairp(qs) { return alHead(qs) }; return nil }()
		v := func() any { if alEq(xaAirVOpTag(a), alSym("var")) { return xaAirVOpArg1(a) }; return nil }()
		if ((v == nil) || (!(alTruthy(xaSbHasP(v, cands))))) {
			return xaAirH2lFpEdgeUses(
				alTail(args),
				func() any { if pairp(qs) { return alTail(qs) }; return nil }(),
				cands,
				bad,
				deps,
			)
		} else if (pairp(q) && alTruthy(xaSbHasP(nth(0, q), cands))) {
			return xaAirH2lFpEdgeUses(
				alTail(args),
				alTail(qs),
				cands,
				bad,
				xaSbPut(v, alCons(nth(0, q), xaSbGetVal(v, deps)), deps),
			)
		} else {
			return xaAirH2lFpEdgeUses(
				alTail(args),
				func() any { if pairp(qs) { return alTail(qs) }; return nil }(),
				cands,
				xaSbPut(v, true, bad),
				deps,
			)
		}
	}
}

// Scan terminator operands: edges via `xa-air-h2l-fp-edge-uses`, a lone candidate under `ret` is fine, anything else
// bad. Returns `(bad . deps)`.
func xaAirH2lFpScanTerm(ops any, cands any, bpm any, bad any, deps any) any {
	if (ops == nil) {
		return alCons(bad, deps)
	} else {
		o := alHead(ops)
		if (pairp(o) && alEq(alHead(o), alSym("blk-ref"))) {
			r := xaAirH2lFpEdgeUses(nth(2, o), xaSbGetVal(nth(1, o), bpm), cands, bad, deps)
			return xaAirH2lFpScanTerm(alTail(ops), cands, bpm, alHead(r), alTail(r))
		} else if (pairp(o) && alEq(alHead(o), alSym("sw-arm"))) {
			return xaAirH2lFpScanTerm(alCons(nth(2, o), alTail(ops)), cands, bpm, bad, deps)
		} else {
			return xaAirH2lFpScanTerm(alTail(ops), cands, bpm, xaAirH2lFpBadOps([]any{o}, cands, bad), deps)
		}
	}
}

// Scan every block for candidate uses, returning `((bad . deps) . rets)` where `rets` holds the candidates a
// single-value `ret` returns.
func xaAirH2lFpScanBlks(blocks any, b any, nb any, subst any, valtbl any, cands any, kmap any, bpm any, bad any, deps any, rets any) any {
	if (b >= nb) {
		return alCons(alCons(bad, deps), rets)
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		bad1 := xaAirH2lFpScanInsts(insts, 0, alLen(insts), subst, valtbl, cands, kmap, bad)
		term := xaAirBlkTerm(blk)
		targs := func() any { if (term == nil) { return nil }; return xaAirH2lSubstOps(xaAirTermArgs(term), subst) }()
		top := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
		ret1 := (alEqual(top, "ret") &&
			pairp(targs) &&
			(alTail(targs) == nil) &&
			alEq(xaAirVOpTag(alHead(targs)), alSym("var")))
		r := func() any {
			if (term == nil) {
				return alCons(bad1, deps)
			} else if alTruthy(ret1) {
				return alCons(bad1, deps)
			} else if (alEqual(top, "jump") || alEqual(top, "br") || alEqual(top, "switch")) {
				return xaAirH2lFpScanTerm(targs, cands, bpm, bad1, deps)
			} else {
				return alCons(xaAirH2lFpBadOps(targs, cands, bad1), deps)
			}
		}()
		return xaAirH2lFpScanBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			subst,
			valtbl,
			cands,
			kmap,
			bpm,
			alHead(r),
			alTail(r),
			func() any { if alTruthy(ret1) { return xaSbPut(xaAirVOpArg1(alHead(targs)), true, rets) }; return rets }(),
		)
	}
}

// Candidates that are neither bad nor (transitively) passed to a dropped candidate parameter.
func xaAirH2lFpKeep(names any, bad any, deps any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaAirH2lFpKeep(
			alTail(names),
			bad,
			deps,
			func() any { if alTruthy(xaSbHasP(alHead(names), bad)) { return acc }; return xaSbPut(alHead(names), true, acc) }(),
		)
	}
}

// Drop every kept candidate with a dependency outside the kept set; returns `(set . changed)`.
func xaAirH2lFpPrune(names any, deps any, keep any, changed any) any {
	if (names == nil) {
		return alCons(keep, changed)
	} else {
		v := alHead(names)
		ds := xaSbGetVal(v, deps)
		ok := xaAirH2lFpAllInP(ds, keep)
		if (alTruthy(ok) || (!(alTruthy(xaSbHasP(v, keep))))) {
			return xaAirH2lFpPrune(alTail(names), deps, keep, changed)
		} else {
			return xaAirH2lFpPrune(alTail(names), deps, alDel(keep, v), true)
		}
	}
}

// True when every name of a list is in set `m`.
func xaAirH2lFpAllInP(xs any, m any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xaSbHasP(alHead(xs), m)) {
		return xaAirH2lFpAllInP(alTail(xs), m)
	} else {
		return nil
	}
}

// Iterate `xa-air-h2l-fp-prune` to its fixpoint (each pass removes at least one name, so it terminates).
func xaAirH2lFpPruneFix(deps any, keep any) any {
	r := xaAirH2lFpPrune(mapKeys(keep), deps, keep, nil)
	if alTruthy(alTail(r)) {
		return xaAirH2lFpPruneFix(deps, alHead(r))
	} else {
		return alHead(r)
	}
}

// Selected parameters that need a memo: those returned by a `ret`, and (transitively) those passed to one that does.
func xaAirH2lFpMemoFix(names any, deps any, keep any, memo any) any {
	r := xaAirH2lFpMemoPass(names, deps, keep, memo, nil)
	if alTruthy(alTail(r)) {
		return xaAirH2lFpMemoFix(names, deps, keep, alHead(r))
	} else {
		return alHead(r)
	}
}

// One propagation pass of `xa-air-h2l-fp-memo-fix`; returns `(memo . changed)`.
func xaAirH2lFpMemoPass(names any, deps any, keep any, memo any, changed any) any {
	if (names == nil) {
		return alCons(memo, changed)
	} else {
		v := alHead(names)
		if (alTruthy(xaSbHasP(v, memo)) ||
			(!(alTruthy(xaSbHasP(v, keep)))) ||
			(!(alTruthy(xaAirH2lFpAnyInP(xaSbGetVal(v, deps), memo))))) {
			return xaAirH2lFpMemoPass(alTail(names), deps, keep, memo, changed)
		} else {
			return xaAirH2lFpMemoPass(alTail(names), deps, keep, xaSbPut(v, true, memo), true)
		}
	}
}

// True when some name of a list is in set `m`.
func xaAirH2lFpAnyInP(xs any, m any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaSbHasP(alHead(xs), m)) {
		return true
	} else {
		return xaAirH2lFpAnyInP(alTail(xs), m)
	}
}

// Kept members of a candidate set.
func xaAirH2lFpOnlyKept(names any, keep any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaAirH2lFpOnlyKept(
			alTail(names),
			keep,
			func() any { if alTruthy(xaSbHasP(alHead(names), keep)) { return xaSbPut(alHead(names), true, acc) }; return acc }(),
		)
	}
}

// The loop-carried f64 parameters to unbox and the subset needing a memo. Build the block-parameter index only
// when at least one candidate needs edge-use analysis.
// local
func xaAirH2lFpSelect(blocks any, nb any, escan any, kmap any, subst any, valtbl any) any {
	cands := xaAirH2lFpCands(blocks, 1, nb, alHead(escan), alTail(escan), kmap, map[any]any{})
	if (alLen(cands) == 0) {
		return []any{cands, map[any]any{}, nil}
	} else {
		bpm := xaAirH2lFpBparams(blocks, 0, nb, map[any]any{})
		r := xaAirH2lFpScanBlks(
			blocks,
			0,
			nb,
			subst,
			valtbl,
			cands,
			kmap,
			bpm,
			map[any]any{},
			map[any]any{},
			map[any]any{},
		)
		deps := alTail(alHead(r))
		keep := xaAirH2lFpPruneFix(deps, xaAirH2lFpKeep(mapKeys(cands), alHead(alHead(r)), deps, map[any]any{}))
		names := mapKeys(keep)
		return []any{
			keep,
			xaAirH2lFpMemoFix(
				names,
				deps,
				keep,
				xaAirH2lFpOnlyKept(mapKeys(alTail(r)), keep, map[any]any{}),
			),
			bpm,
		}
	}
}

// Assign fresh raw `f64` names (and memo `val` names where `memo` asks) to each selected parameter: returns
// `((conv . seed) . st)` with `conv`: name -> (raw . memo-or-nil) and `seed`: name -> raw (the `f64-unbox-map` every
// block starts with).
func xaAirH2lFpNames(names any, memo any, conv any, seed any, st any) any {
	if (names == nil) {
		return alCons(alCons(conv, seed), st)
	} else {
		rr := xaAirH2lFreshVal(st)
		mr := func() any { if alTruthy(xaSbHasP(alHead(names), memo)) { return xaAirH2lFreshVal(alTail(rr)) }; return alCons(nil, alTail(rr)) }()
		return xaAirH2lFpNames(
			alTail(names),
			memo,
			xaSbPut(alHead(names), alCons(alHead(rr), alHead(mr)), conv),
			xaSbPut(alHead(names), alHead(rr), seed),
			alTail(mr),
		)
	}
}

// Rewrite a block's parameters: each selected one becomes its raw `f64` parameter, and the memo `val` parameters are
// appended in order.
func xaAirH2lFpBlockParams(ps any, conv any, pacc any, macc any) any {
	if (ps == nil) {
		return xaAppendFast(reverse(pacc), reverse(macc))
	} else {
		p := alHead(ps)
		c := xaSbGetVal(nth(0, p), conv)
		if (c == nil) {
			return xaAirH2lFpBlockParams(alTail(ps), conv, alCons(p, pacc), macc)
		} else {
			return xaAirH2lFpBlockParams(
				alTail(ps),
				conv,
				alCons([]any{alHead(c), "f64", nil}, pacc),
				func() any { if (alTail(c) == nil) { return macc }; return alCons([]any{alTail(c), "val", nil}, macc) }(),
			)
		}
	}
}

// Raw f64 operand and (when `want-memo`) memo operand for edge argument `a` into a selected parameter: a selected
// parameter forwards its own pair; a value with a live unboxed register passes it (memo `nil` when its box was elided,
// else the box); any other (known f64) value is loaded. Returns `((raw . memo) . st)`.
func xaAirH2lFpEdgeArg(a any, conv any, wantMemo any, st any) any {
	v := xaAirVOpArg1(a)
	c := xaSbGetVal(v, conv)
	uv := xaSbGetVal(v, xaAirH2lStF64map(st))
	if (!(c == nil)) {
		return alCons(alCons([]any{alSym("var"), alHead(c)}, func() any { if alTruthy(wantMemo) { return []any{alSym("var"), alTail(c)} }; return nil }()), st)
	} else if ((!(uv == nil)) && alTruthy(xaSbHasP(v, xaAirH2lStElidebox(st)))) {
		if alTruthy(wantMemo) {
			nr := xaAirH2lEmitFresh("val", "h.const", []any{[]any{alSym("imm-nil")}}, st)
			return alCons(alCons([]any{alSym("var"), uv}, []any{alSym("var"), alHead(nr)}), alTail(nr))
		} else {
			return alCons(alCons([]any{alSym("var"), uv}, nil), st)
		}
	} else if (!(uv == nil)) {
		return alCons(alCons([]any{alSym("var"), uv}, a), st)
	} else {
		lr := xaAirH2lEmitFresh(
			"f64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "f64"}, a, []any{alSym("imm-i"), 3}},
			st,
		)
		return alCons(alCons([]any{alSym("var"), alHead(lr)}, a), alTail(lr))
	}
}

// Rewrite the arguments of one edge into a block with selected parameters (memo arguments appended in order).
// Returns `(args . st)`.
func xaAirH2lFpEdgeArgs(args any, qs any, conv any, racc any, macc any, st any) any {
	if (args == nil) {
		return alCons(xaAppendFast(reverse(racc), reverse(macc)), st)
	} else {
		a := alHead(args)
		q := func() any { if pairp(qs) { return alHead(qs) }; return nil }()
		if (pairp(q) && alTruthy(xaSbHasP(nth(0, q), conv))) {
			wm := (!(alTail(xaSbGetVal(nth(0, q), conv)) == nil))
			r := xaAirH2lFpEdgeArg(a, conv, wm, st)
			return xaAirH2lFpEdgeArgs(
				alTail(args),
				alTail(qs),
				conv,
				alCons(alHead(alHead(r)), racc),
				func() any { if alTruthy(wm) { return alCons(alTail(alHead(r)), macc) }; return macc }(),
				alTail(r),
			)
		} else {
			return xaAirH2lFpEdgeArgs(
				alTail(args),
				func() any { if pairp(qs) { return alTail(qs) }; return nil }(),
				conv,
				alCons(a, racc),
				macc,
				st,
			)
		}
	}
}

// Rewrite the `blk-ref`/`sw-arm` operands of a terminator for targets with selected parameters. Returns `(ops . st)`.
func xaAirH2lFpTermOps(ops any, conv any, bpm any, acc any, st any) any {
	if (ops == nil) {
		return alCons(reverse(acc), st)
	} else {
		o := alHead(ops)
		if (pairp(o) && alEq(alHead(o), alSym("blk-ref"))) {
			r := xaAirH2lFpEdgeArgs(nth(2, o), xaSbGetVal(nth(1, o), bpm), conv, nil, nil, st)
			return xaAirH2lFpTermOps(
				alTail(ops),
				conv,
				bpm,
				alCons([]any{alSym("blk-ref"), nth(1, o), alHead(r)}, acc),
				alTail(r),
			)
		} else if (pairp(o) &&
			alEq(alHead(o), alSym("sw-arm")) &&
			pairp(nth(2, o)) &&
			alEq(alHead(nth(2, o)), alSym("blk-ref"))) {
			b := nth(2, o)
			r := xaAirH2lFpEdgeArgs(nth(2, b), xaSbGetVal(nth(1, b), bpm), conv, nil, nil, st)
			return xaAirH2lFpTermOps(
				alTail(ops),
				conv,
				bpm,
				alCons([]any{alSym("sw-arm"), nth(1, o), []any{alSym("blk-ref"), nth(1, b), alHead(r)}}, acc),
				alTail(r),
			)
		} else {
			return xaAirH2lFpTermOps(alTail(ops), conv, bpm, alCons(o, acc), st)
		}
	}
}

// Close the current block with a (substituted) terminator, unboxing edges into selected parameters; a `ret` of a
// selected parameter returns its memo box when present and boxes the raw value otherwise.
func xaAirH2lFpClose(term any, conv any, bpm any, st any) any {
	top := alStr(xaAirTermOp(term))
	targs := xaAirTermArgs(term)
	src := xaAirTermSrc(term)
	tattrs := xaAirTermAttrs(term)
	c := func() any {
		if (alEqual(top, "ret") &&
			pairp(targs) &&
			(alTail(targs) == nil) &&
			alEq(xaAirVOpTag(alHead(targs)), alSym("var"))) {
			return xaSbGetVal(xaAirVOpArg1(alHead(targs)), conv)
		} else {
			return nil
		}
	}()
	if (!(c == nil)) {
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{[]any{alSym("var"), alTail(c)}}, st)
		cr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
			alTail(wr),
		)
		brb := xaAirH2lFreshBlk(alTail(cr))
		brr := xaAirH2lFreshBlk(alTail(brb))
		st1 := xaAirH2lCloseBlk(
			xaAirH2lBrTerm(alHead(cr), alHead(brb), nil, alHead(brr), nil, src),
			alTail(brr),
		)
		st2 := xaAirH2lCloseBlk(
			xaAirMkTerm("ret", []any{[]any{alSym("var"), alTail(c)}}, src, tattrs),
			xaAirH2lOpenBlk(alHead(brr), nil, nil, st1),
		)
		bxr := xaAirH2lBoxF64To(alHead(c), nil, nil, nil, xaAirH2lOpenBlk(alHead(brb), nil, nil, st2))
		return xaAirH2lCloseBlk(
			xaAirMkTerm("ret", []any{[]any{alSym("var"), alHead(bxr)}}, src, tattrs),
			alTail(bxr),
		)
	} else if (alEqual(top, "jump") || alEqual(top, "br") || alEqual(top, "switch")) {
		r := xaAirH2lFpTermOps(targs, conv, bpm, nil, st)
		return xaAirH2lCloseBlk(xaAirMkTerm(xaAirTermOp(term), alHead(r), src, tattrs), alTail(r))
	} else {
		return xaAirH2lCloseBlk(term, st)
	}
}

// Lower all AIR-H instructions in a block's instruction vector sequentially into AIR-L.
func xaAirH2lInstsLoop(insts any, i any, n any, valtbl any, blocks any, st any) any {
	if (i >= n) {
		return st
	} else {
		return xaAirH2lInstsLoop(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			xaAirH2lInst(alVecRef(insts, i), valtbl, blocks, st),
		)
	}
}

// Lower every basic block of a function from AIR-H to AIR-L, resetting `f64-unbox-map` per block (to the raw
// registers of unboxed f64 parameters, `fp` = `(conv seed bpm)` or nil) and substituting terminator operands.
func xaAirH2lBlksLoop(blocks any, b any, nb any, valtbl any, fp any, seed any, st any) any {
	if (b >= nb) {
		return st
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		bparams0 := xaAirBlkParams(blk)
		bparams := func() any { if (fp == nil) { return bparams0 }; return xaAirH2lFpBlockParams(bparams0, nth(0, fp), nil, nil) }()
		battrs := xaAirBlkAttrs(blk)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		st1 := xaAirH2lStSetF64map(xaAirH2lOpenBlk(bname, bparams, battrs, xaAirH2lVsEnter(b, st)), seed)
		vs1 := xaAirH2lStVs(st1)
		fz := func() any { if (vs1 == nil) { return nil }; return xaSbGetVal(b, alVecRef(vs1, 7)) }()
		if (!(fz == nil)) {
			return xaAirH2lBlksLoop(
				blocks,
				alWrap((b + 1)),
				nb,
				valtbl,
				fp,
				seed,
				xaAirH2lStSetSubst(
					xaAirH2lEmitIsBr(
						fz,
						xaAirH2lVsLeave(b, xaAirH2lInstsLoop(insts, 0, alWrap((alLen(insts) - 1)), valtbl, blocks, st1)),
					),
					xaAirH2lStSubst(st),
				),
			)
		} else {
			return xaAirH2lBlksLoopTerm(blocks, b, nb, valtbl, fp, seed, insts, term, st1, st)
		}
	}
}

// Lower block `b`'s instructions and its own terminator (the unfused path of `xa-air-h2l-blks-loop`), then continue.
func xaAirH2lBlksLoopTerm(blocks any, b any, nb any, valtbl any, fp any, seed any, insts any, term any, st1 any, st any) any {
	st2 := xaAirH2lVsLeave(b, xaAirH2lInstsLoop(insts, 0, alLen(insts), valtbl, blocks, st1))
	nterm := func() any {
		if (term == nil) {
			return nil
		} else {
			return xaAirMkTerm(
				xaAirTermOp(term),
				xaAirH2lSubstOps(xaAirTermArgs(term), xaAirH2lStSubst(st2)),
				xaAirTermSrc(term),
				xaAirTermAttrs(term),
			)
		}
	}()
	return xaAirH2lBlksLoop(
		blocks,
		alWrap((b + 1)),
		nb,
		valtbl,
		fp,
		seed,
		xaAirH2lStSetSubst(
			func() any { if ((fp == nil) || (nterm == nil)) { return xaAirH2lCloseBlk(nterm, st2) }; return xaAirH2lFpClose(nterm, nth(0, fp), nth(2, fp), st2) }(),
			xaAirH2lStSubst(st),
		),
	)
}

// Append all deferred per-function shared cold trap blocks at the end of the lowered function.
func xaAirH2lEmitSharedTrapBlks(ents any, st any) any {
	if (ents == nil) {
		return st
	} else {
		e := alHead(ents)
		return xaAirH2lEmitSharedTrapBlks(
			alTail(ents),
			xaAirH2lEmitTrapBlk(alHead(alTail(e)), alHead(e), alTail(alTail(e)), st),
		)
	}
}

// Root SSA name of a `var` operand through the refine/check substitution map, else nil.
func xaAirH2lVsRoot(op any, subst any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaAirH2lResolveVar(xaAirVOpArg1(op), subst, 0)
	} else {
		return nil
	}
}

// Constant non-negative index `k` of an element-read index operand (a raw `i64` immediate or a constant fixnum).
func xaAirH2lVsConstIdx(io any, valtbl any, blocks any) any {
	isI64 := alEqual(xaAirVOpType(io, valtbl), "i64")
	return xaAirH2lConstNonnegIdx(
		io,
		isI64,
		func() any { if alTruthy(isI64) { return nil }; return xaAirH2lConstFixnum(io, valtbl, blocks) }(),
		268435454,
	)
}

// True for the runtime length routines of a vector family whose result is the element count the header stores at
// +3: exactly the quantity `vec-len`/`len` return and every element bounds check compares against.
func xaAirH2lVsTlenRtP(cn any) any {
	return (alEqual(cn, "rt_b_vec_len") ||
		alEqual(cn, "rt_b_f64_vec_len") ||
		alEqual(cn, "rt_b_i64_vec_len") ||
		alEqual(cn, "rt_b_f32_vec_len") ||
		alEqual(cn, "rt_b_i32_vec_len") ||
		alEqual(cn, "rt_b_u8_vec_len"))
}

// Kind a length routine verifies before returning the count, as the short tag the length keys carry: "gen" for
// polymorphic `len` (which accepts strings, lists and maps and verifies no vector kind at all) and one tag per
// vector family. Nil for anything that is not a length routine. Keys are partitioned by this tag so a length a
// dominating read produced under one kind never stands in for a read that must still verify a different one.
func xaAirH2lVsLenKt(cn any) any {
	if alEqual(cn, "rt_b_len") {
		return "gen"
	} else if alEqual(cn, "rt_b_vec_len") {
		return "vec"
	} else if alEqual(cn, "rt_b_f64_vec_len") {
		return "f64v"
	} else if alEqual(cn, "rt_b_i64_vec_len") {
		return "i64v"
	} else if alEqual(cn, "rt_b_f32_vec_len") {
		return "f32v"
	} else if alEqual(cn, "rt_b_i32_vec_len") {
		return "i32v"
	} else if alEqual(cn, "rt_b_u8_vec_len") {
		return "u8v"
	} else {
		return nil
	}
}

// Verified kind of a length-read descriptor tag, else nil for the element-read and `h.vec.new` tags. `h.vec.len`
// ("L") verifies the plain vector kind exactly as `rt_b_vec_len` ("Nvec") does, so both carry "vec".
func xaAirH2lVsTagKt(tag any) any {
	if alEqual(tag, "L") {
		return "vec"
	} else if alEqual(tag, "Ngen") {
		return "gen"
	} else if alEqual(tag, "Nvec") {
		return "vec"
	} else if alEqual(tag, "Nf64v") {
		return "f64v"
	} else if alEqual(tag, "Ni64v") {
		return "i64v"
	} else if alEqual(tag, "Nf32v") {
		return "f32v"
	} else if alEqual(tag, "Ni32v") {
		return "i32v"
	} else if alEqual(tag, "Nu8v") {
		return "u8v"
	} else {
		return nil
	}
}

// Kind tags of the typed length families, in key order: the facts a polymorphic `len` may soundly reuse, since
// each one was established by a routine that proved its vector kind before returning the element count.
func xaAirH2lVsKindTags() any {
	return []any{"vec", "f64v", "i64v", "f32v", "i32v", "u8v"}
}

// True for the runtime element-read routines of a typed vector: a completed read proves the stored count
// exceeds the index (unlike `rt_b_at` on a list, which yields nil past the end).
func xaAirH2lVsTrefRtP(cn any) any {
	return (alEqual(cn, "rt_b_f64_vec_ref") ||
		alEqual(cn, "rt_b_i64_vec_ref") ||
		alEqual(cn, "rt_b_f32_vec_ref") ||
		alEqual(cn, "rt_b_i32_vec_ref") ||
		alEqual(cn, "rt_b_u8_vec_ref"))
}

// Constant negative index `k` (`-1` = last element) of an element-read index operand, else nil. Only `vec-ref`
// and the typed `*-vec-ref` routines resolve a negative index against the length, so only they use this.
func xaAirH2lVsNegIdx(io any, valtbl any, blocks any) any {
	isI64 := alEqual(xaAirVOpType(io, valtbl), "i64")
	k := func() any {
		if (alTruthy(isI64) && alEq(xaAirVOpTag(io), alSym("imm-i"))) {
			return xaAirVOpArg1(io)
		} else if alTruthy(isI64) {
			return nil
		} else {
			c := xaAirH2lConstFixnum(io, valtbl, blocks)
			if pairp(c) {
				return alTail(c)
			} else {
				return nil
			}
		}
	}()
	if (numberp(k) && (f64p(k) == nil) && (k < 0) && (k > -268435454)) {
		return k
	} else {
		return nil
	}
}

// Vector-read descriptor `(tag root k)` of a single-destination AIR-H instruction: "L" `h.vec.len`, "N<kind>" a
// length routine tagged with the kind it verifies ("Ngen" polymorphic `rt_b_len`, "Nvec", "Nf64v", "Ni64v",
// "Nf32v", "Ni32v", "Nu8v"), "R" constant-index `h.vec.ref`, "A" constant-index `rt_b_at`, "T" constant-index
// typed `rt_b_*_vec_ref`, "G" negative constant-index `vec-ref` / typed `*-vec-ref`, "V" `h.vec.new`
// (root = its result, k = its length).
func xaAirH2lVsDesc(op any, ins any, subst any, valtbl any, blocks any) any {
	if (!(alEqual(op, "call.rt") || alTruthy(stringEqAt(op, 0, "h.vec.")))) {
		return nil
	} else {
		args := xaAirInstArgs(ins)
		dsts := xaAirInstDsts(ins)
		if ((!pairp(dsts)) || pairp(alTail(dsts)) || (!(alEqual(xaAirVDstType(alHead(dsts)), "val")))) {
			return nil
		} else if alEqual(op, "h.vec.len") {
			r := func() any { if pairp(args) { return xaAirH2lVsRoot(alHead(args), subst) }; return nil }()
			if (r == nil) {
				return nil
			} else {
				return []any{"L", r, nil}
			}
		} else if alEqual(op, "h.vec.ref") {
			if (pairp(args) && pairp(alTail(args))) {
				r := xaAirH2lVsRoot(alHead(args), subst)
				k := xaAirH2lVsConstIdx(nth(1, args), valtbl, blocks)
				if (r == nil) {
					return nil
				} else if (!(k == nil)) {
					return []any{"R", r, k}
				} else {
					nk := xaAirH2lVsNegIdx(nth(1, args), valtbl, blocks)
					if (nk == nil) {
						return nil
					} else {
						return []any{"G", r, nk}
					}
				}
			} else {
				return nil
			}
		} else if alEqual(op, "h.vec.new") {
			return []any{"V", alHead(alHead(dsts)), xaListLen(args)}
		} else if (alEqual(op, "call.rt") && pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
			cn := alStr(xaAirVOpArg1(alHead(args)))
			if ((!(xaAirH2lVsLenKt(cn) == nil)) && (xaListLen(args) == 2)) {
				r := xaAirH2lVsRoot(nth(1, args), subst)
				if (r == nil) {
					return nil
				} else {
					return []any{alCat("N", xaAirH2lVsLenKt(cn)), r, nil}
				}
			} else if (alEqual(cn, "rt_b_at") && (xaListLen(args) == 3)) {
				r := xaAirH2lVsRoot(nth(1, args), subst)
				k := xaAirH2lVsConstIdx(nth(2, args), valtbl, blocks)
				if ((r == nil) || (k == nil)) {
					return nil
				} else {
					return []any{"A", r, k}
				}
			} else if (alTruthy(xaAirH2lVsTrefRtP(cn)) && (xaListLen(args) == 3)) {
				r := xaAirH2lVsRoot(nth(1, args), subst)
				k := xaAirH2lVsConstIdx(nth(2, args), valtbl, blocks)
				if (r == nil) {
					return nil
				} else if (!(k == nil)) {
					return []any{"T", r, k}
				} else {
					nk := xaAirH2lVsNegIdx(nth(2, args), valtbl, blocks)
					if (nk == nil) {
						return nil
					} else {
						return []any{"G", r, nk}
					}
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// In-place FBIP updates disable vector read reuse, but not length facts or header-subtag checks.
func xaAirH2lVsFbipP(op any, args any) any {
	return alOr(
		alAnd((alLen(op) >= 6), func() any { return stringEqAt(op, alWrap((alLen(op) - 6)), ".reuse") }),
		func() any {
			return alAnd(
				alEqual(op, "call.rt"),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return alAnd(
								alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")),
								func() any {
									return stringEqAt(alStr(xaAirVOpArg1(alHead(args))), 0, "rt_fbip_")
								},
							)
						},
					)
				},
			)
		},
	)
}

// Read-key string of descriptor tag `tag` on `root` (with constant index `k` for element reads).
func xaAirH2lVsKey(tag any, root any, k any) any {
	if (k == nil) {
		return xaCat3(tag, "|", root)
	} else {
		return xaCat5(tag, "|", root, "|", alStr(k))
	}
}

// Defining AIR-H instruction of SSA value `vn` (via the value table), or nil for parameters and unknown values.
func xaAirH2lVsDefInst(vn any, valtbl any, blocks any) any {
	ve := xaAirVValEntry(vn, valtbl)
	vb := func() any { if pairp(ve) { return nth(3, ve) }; return nil }()
	vi := func() any { if pairp(ve) { return alHead(alTail(alTail(alTail(alTail(ve))))) }; return nil }()
	if ((ve == nil) ||
		(!numberp(vb)) ||
		(!numberp(vi)) ||
		(vb < 0) ||
		(vi < 0) ||
		(vb >= alLen(blocks))) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, vb))
		if (vi >= alLen(insts)) {
			return nil
		} else {
			return alVecRef(insts, vi)
		}
	}
}

// Relation of a comparison opcode on fixnums as 'ge/'gt/'le/'lt/'eq, else nil.
func xaAirH2lVsRel(op any) any {
	if (alEqual(op, "h.fx.ge") || alEqual(op, "h.ge")) {
		return alSym("ge")
	} else if (alEqual(op, "h.fx.gt") || alEqual(op, "h.gt")) {
		return alSym("gt")
	} else if (alEqual(op, "h.fx.le") || alEqual(op, "h.le")) {
		return alSym("le")
	} else if (alEqual(op, "h.fx.lt") || alEqual(op, "h.lt")) {
		return alSym("lt")
	} else if (alEqual(op, "h.fx.eq") || alEqual(op, "h.num.eq") || alEqual(op, "h.eq")) {
		return alSym("eq")
	} else {
		return nil
	}
}

// Relation with its operands swapped.
func xaAirH2lVsFlip(rel any) any {
	if alEq(rel, alSym("ge")) {
		return alSym("le")
	} else if alEq(rel, alSym("gt")) {
		return alSym("lt")
	} else if alEq(rel, alSym("le")) {
		return alSym("ge")
	} else if alEq(rel, alSym("lt")) {
		return alSym("gt")
	} else {
		return rel
	}
}

// Raise the proven minimum length of `root` in `ml` to `n` (bounds below 1 prove nothing).
func xaAirH2lVsRaise(root any, n any, ml any) any {
	old := xaSbGetVal(root, ml)
	if ((n < 1) || ((!(old == nil)) && (old >= n))) {
		return ml
	} else {
		return xaSbPut(root, n, ml)
	}
}

// Key of the exact-length fact of `root` under verified kind `kt` in the length-fact map (`E|<kt>|<root>`): the
// length read of `root` on this edge is exactly `N`, not merely at least `N`, and the routine that proved it
// verified kind `kt`. Partitioning by kind keeps a fact a polymorphic `len` (or one vector family) established
// from folding a read that must still verify a different kind. `P|` and `A|` (`at` reads) share the same map.
func xaAirH2lVsExactKey(root any, kt any) any {
	return xaCat4("E|", kt, "|", root)
}

// Record `length(root) == n` as verified under kind `kt` (a `len == N` branch edge, or the exact size of an
// `h.vec.new`). A later contradictory fact of the same kind simply replaces this one: it dominates, and two
// different exact lengths of one value make the code holding both unreachable.
func xaAirH2lVsSetExact(root any, kt any, n any, ml any) any {
	if ((root == nil) || (kt == nil) || (n < 0)) {
		return ml
	} else {
		return xaSbPut(xaAirH2lVsExactKey(root, kt), n, ml)
	}
}

// Exact length proven for `root` under verified kind `kt`, else nil.
func xaAirH2lVsExactGet(root any, kt any, ml any) any {
	if ((root == nil) || (kt == nil)) {
		return nil
	} else {
		return xaSbGetVal(xaAirH2lVsExactKey(root, kt), ml)
	}
}

// Exact length proven for `root` under any kind in `kts`, else nil. Only a read whose own verification is implied
// by the fact's kind may use this: a fact of any vector family proves both the kind and the element count a
// polymorphic `len` would return, and every negative constant index resolves against that same count once the
// read's own kind check has passed.
func xaAirH2lVsExactAny(root any, kts any, ml any) any {
	if ((root == nil) || (kts == nil)) {
		return nil
	} else {
		v := xaAirH2lVsExactGet(root, alHead(kts), ml)
		if (v == nil) {
			return xaAirH2lVsExactAny(root, alTail(kts), ml)
		} else {
			return v
		}
	}
}

// Exact length of `root` proven under any kind: the polymorphic fact first, then each vector family's. Only a read
// whose own verification the fact's kind implies may use it: every family's fact proves both the kind and the
// element count `len` returns, and a negative constant index resolves against that count once the read's own kind
// check has passed.
func xaAirH2lVsExactAnyKind(root any, ml any) any {
	g := xaAirH2lVsExactGet(root, "gen", ml)
	if (g == nil) {
		return xaAirH2lVsExactAny(root, xaAirH2lVsKindTags(), ml)
	} else {
		return g
	}
}

// Minimum length implied by `len REL k` having truth value `truth` (nil when it bounds nothing from below).
func xaAirH2lVsBound(rel any, truth any, k any) any {
	if (alTruthy(truth) && (alEq(rel, alSym("ge")) || alEq(rel, alSym("eq")))) {
		return k
	} else if (alTruthy(truth) && alEq(rel, alSym("gt"))) {
		return alWrap((k + 1))
	} else if ((!alTruthy(truth)) && alEq(rel, alSym("lt"))) {
		return k
	} else if ((!alTruthy(truth)) && alEq(rel, alSym("le"))) {
		return alWrap((k + 1))
	} else {
		return nil
	}
}

// Add the length facts of branch condition `c-op` taking value `truth`: a comparison of a length read (`lenof` maps
// length-read results to `(root . kind)`, the value read and the kind that read verified) with a fixnum constant
// raises the minimum length, and a true `len == N` edge also pins the exact length under that kind (which folds
// later length reads verifying the same kind, and proves constant indices in bounds).
func xaAirH2lVsCondFact(cOp any, truth any, valtbl any, blocks any, lenof any, ml any) any {
	ins := func() any { if alEq(xaAirVOpTag(cOp), alSym("var")) { return xaAirH2lVsDefInst(xaAirVOpArg1(cOp), valtbl, blocks) }; return nil }()
	if (ins == nil) {
		return ml
	} else {
		rel := xaAirH2lVsRel(alStr(xaAirInstOp(ins)))
		args := xaAirInstArgs(ins)
		if ((rel == nil) || (!(xaListLen(args) == 2))) {
			return ml
		} else {
			a := nth(0, args)
			b := nth(1, args)
			ra := func() any { if alEq(xaAirVOpTag(a), alSym("var")) { return xaSbGetVal(xaAirVOpArg1(a), lenof) }; return nil }()
			rb := func() any { if alEq(xaAirVOpTag(b), alSym("var")) { return xaSbGetVal(xaAirVOpArg1(b), lenof) }; return nil }()
			kb := func() any { if (ra == nil) { return nil }; return xaAirH2lConstFixnum(b, valtbl, blocks) }()
			ka := func() any { if ((!(ra == nil)) || (rb == nil)) { return nil }; return xaAirH2lConstFixnum(a, valtbl, blocks) }()
			rp := func() any { if (kb == nil) { return rb }; return ra }()
			root := func() any { if (rp == nil) { return nil }; return alHead(rp) }()
			kt := func() any { if (rp == nil) { return nil }; return alTail(rp) }()
			rel2 := func() any { if (kb == nil) { return xaAirH2lVsFlip(rel) }; return rel }()
			kc := func() any { if (kb == nil) { return ka }; return kb }()
			k := func() any { if (kc == nil) { return nil }; return alTail(kc) }()
			n := func() any { if (k == nil) { return nil }; return xaAirH2lVsBound(rel2, truth, k) }()
			ml1 := func() any { if ((n == nil) || (root == nil)) { return ml }; return xaAirH2lVsRaise(root, n, ml) }()
			if (alTruthy(truth) && alEq(rel2, alSym("eq")) && (!(k == nil)) && (k >= 0)) {
				return xaAirH2lVsSetExact(root, kt, k, ml1)
			} else {
				return ml1
			}
		}
	}
}

// Length facts on entry to block `b` from its single predecessor `p`'s `br` terminator.
func xaAirH2lVsEdgeFact(p any, b any, blocks any, valtbl any, lenof any, ml any) any {
	term := xaAirBlkTerm(alVecRef(blocks, p))
	targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	if ((term == nil) ||
		(!(alEqual(alStr(xaAirTermOp(term)), "br"))) ||
		(!(xaListLen(targs) == 3)) ||
		(!(alEq(xaAirVOpTag(nth(1, targs)), alSym("blk-ref")))) ||
		(!(alEq(xaAirVOpTag(nth(2, targs)), alSym("blk-ref"))))) {
		return ml
	} else {
		bname := xaAirBlkName(alVecRef(blocks, b))
		tn := nth(1, nth(1, targs))
		fname := nth(1, nth(2, targs))
		if (alEqual(tn, bname) && (!(alEqual(fname, bname)))) {
			return xaAirH2lVsCondFact(nth(0, targs), true, valtbl, blocks, lenof, ml)
		} else if (alEqual(fname, bname) && (!(alEqual(tn, bname)))) {
			return xaAirH2lVsCondFact(nth(0, targs), nil, valtbl, blocks, lenof, ml)
		} else {
			return ml
		}
	}
}

// Truth of comparison `ins` (a length read against a fixnum constant, either operand order) implied by the proven
// minimum lengths `ml` (lengths are never negative): 't, 'f, or nil when undecided. Only plain `ml` keys count: the
// `A|` keys that `at` reads raise do not bound list lengths (`at` past a list's end yields nil).
func xaAirH2lVsCmpTruth(op any, ins any, valtbl any, blocks any, lenof any, ml any) any {
	rel := xaAirH2lVsRel(op)
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	if ((rel == nil) ||
		(!(xaListLen(args) == 2)) ||
		(!pairp(dsts)) ||
		pairp(alTail(dsts)) ||
		(!(alEqual(xaAirVDstType(alHead(dsts)), "b1")))) {
		return nil
	} else {
		a := nth(0, args)
		b := nth(1, args)
		ra := func() any { if alEq(xaAirVOpTag(a), alSym("var")) { return xaSbGetVal(xaAirVOpArg1(a), lenof) }; return nil }()
		rb := func() any { if ((ra == nil) && alEq(xaAirVOpTag(b), alSym("var"))) { return xaSbGetVal(xaAirVOpArg1(b), lenof) }; return nil }()
		kc := func() any {
			if (!(ra == nil)) {
				return xaAirH2lConstFixnum(b, valtbl, blocks)
			} else if (!(rb == nil)) {
				return xaAirH2lConstFixnum(a, valtbl, blocks)
			} else {
				return nil
			}
		}()
		if (kc == nil) {
			return nil
		} else {
			r := func() any { if (ra == nil) { return xaAirH2lVsFlip(rel) }; return rel }()
			m0 := xaSbGetVal(alHead(func() any { if (ra == nil) { return rb }; return ra }()), ml)
			m := func() any { if (m0 == nil) { return 0 }; return m0 }()
			k := alTail(kc)
			if (alEq(r, alSym("ge")) && (m >= k)) {
				return true
			} else if (alEq(r, alSym("gt")) && (m > k)) {
				return true
			} else if (alEq(r, alSym("lt")) && (m >= k)) {
				return alSym("f")
			} else if (alEq(r, alSym("le")) && (m > k)) {
				return alSym("f")
			} else if (alEq(r, alSym("eq")) && (m > k)) {
				return alSym("f")
			} else {
				return nil
			}
		}
	}
}

// Extract the `var` operand when `c-op` is `l.eq (l.and (l.load i64 v -5) 248) 104`, proving `v` is a plain
// tag-5 boxed vector (subtag 104); returns its resolved root name or nil.
func xaAirH2lVsPlainCondRoot(cOp any, subst any, valtbl any, blocks any) any {
	cins := func() any { if alEq(xaAirVOpTag(cOp), alSym("var")) { return xaAirH2lVsDefInst(xaAirVOpArg1(cOp), valtbl, blocks) }; return nil }()
	if ((cins == nil) ||
		(!(alEqual(alStr(xaAirInstOp(cins)), "l.eq"))) ||
		(!(xaListLen(xaAirInstArgs(cins)) == 2))) {
		return nil
	} else {
		ca := xaAirInstArgs(cins)
		subOp := func() any {
			if (alEq(xaAirVOpTag(nth(1, ca)), alSym("imm-i")) && alEqual(xaAirVOpArg1(nth(1, ca)), 104)) {
				return nth(0, ca)
			} else if (alEq(xaAirVOpTag(nth(0, ca)), alSym("imm-i")) && alEqual(xaAirVOpArg1(nth(0, ca)), 104)) {
				return nth(1, ca)
			} else {
				return nil
			}
		}()
		sins := func() any { if ((!(subOp == nil)) && alEq(xaAirVOpTag(subOp), alSym("var"))) { return xaAirH2lVsDefInst(xaAirVOpArg1(subOp), valtbl, blocks) }; return nil }()
		if ((sins == nil) ||
			(!(alEqual(alStr(xaAirInstOp(sins)), "l.and"))) ||
			(!(xaListLen(xaAirInstArgs(sins)) == 2))) {
			return nil
		} else {
			sa := xaAirInstArgs(sins)
			hdrOp := func() any {
				if (alEq(xaAirVOpTag(nth(1, sa)), alSym("imm-i")) && alEqual(xaAirVOpArg1(nth(1, sa)), 248)) {
					return nth(0, sa)
				} else if (alEq(xaAirVOpTag(nth(0, sa)), alSym("imm-i")) && alEqual(xaAirVOpArg1(nth(0, sa)), 248)) {
					return nth(1, sa)
				} else {
					return nil
				}
			}()
			hins := func() any { if ((!(hdrOp == nil)) && alEq(xaAirVOpTag(hdrOp), alSym("var"))) { return xaAirH2lVsDefInst(xaAirVOpArg1(hdrOp), valtbl, blocks) }; return nil }()
			if ((!(hins == nil)) &&
				alEqual(alStr(xaAirInstOp(hins)), "l.load") &&
				(xaListLen(xaAirInstArgs(hins)) == 3) &&
				alTruthy(func() any {
					ha := xaAirInstArgs(hins)
					return (alEq(xaAirVOpTag(nth(0, ha)), alSym("imm-type")) &&
						alEqual(alStr(xaAirVOpArg1(nth(0, ha))), "i64") &&
						alEq(xaAirVOpTag(nth(2, ha)), alSym("imm-i")) &&
						alEqual(xaAirVOpArg1(nth(2, ha)), -5))
				}())) {
				return xaAirH2lVsRoot(nth(1, xaAirInstArgs(hins)), subst)
			} else {
				return nil
			}
		}
	}
}

// Plain-vector (`subtag 104`) edge facts on entry to block `b` from its single predecessor `p`'s `br` terminator.
func xaAirH2lVsEdgePlain(p any, b any, blocks any, subst any, valtbl any, plain any) any {
	term := xaAirBlkTerm(alVecRef(blocks, p))
	targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	if ((term == nil) ||
		(!(alEqual(alStr(xaAirTermOp(term)), "br"))) ||
		(!(xaListLen(targs) == 3)) ||
		(!(alEq(xaAirVOpTag(nth(1, targs)), alSym("blk-ref")))) ||
		(!(alEq(xaAirVOpTag(nth(2, targs)), alSym("blk-ref"))))) {
		return plain
	} else {
		bname := xaAirBlkName(alVecRef(blocks, b))
		tn := nth(1, nth(1, targs))
		fname := nth(1, nth(2, targs))
		if (alEqual(tn, bname) && (!(alEqual(fname, bname)))) {
			pr := xaAirH2lVsPlainCondRoot(nth(0, targs), subst, valtbl, blocks)
			if (pr == nil) {
				return plain
			} else {
				return xaSbPut(pr, true, plain)
			}
		} else {
			return plain
		}
	}
}

// Extract vector root for dynamic-index `h.vec.ref` / `rt_b_at` (for recording plain-vec reads).
func xaAirH2lVsDynVecRoot(ins any, subst any) any {
	op0 := xaAirInstOp(ins)
	op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	if ((!pairp(dsts)) || pairp(alTail(dsts)) || (!(alEqual(xaAirVDstType(alHead(dsts)), "val")))) {
		return nil
	} else if (alEqual(op, "h.vec.ref") && pairp(args)) {
		return xaAirH2lVsRoot(alHead(args), subst)
	} else if (alEqual(op, "call.rt") &&
		(xaListLen(args) == 3) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")) &&
		alEqual(alStr(xaAirVOpArg1(alHead(args))), "rt_b_at")) {
		return xaAirH2lVsRoot(nth(1, args), subst)
	} else {
		return nil
	}
}

// Collect resolved SSA variable names of `h.vec.new` arguments (<= 12 elements, all `'var`), or nil.
func xaAirH2lVsVnArgs(args any, subst any, cse any, acc any) any {
	if (args == nil) {
		return xaAirListToVec(reverse(acc))
	} else if (!(alEq(xaAirVOpTag(alHead(args)), alSym("var")))) {
		return nil
	} else {
		r0 := xaAirH2lResolveVar(xaAirVOpArg1(alHead(args)), subst, 0)
		r1 := xaAirH2lResolveVar(r0, cse, 0)
		return xaAirH2lVsVnArgs(alTail(args), subst, cse, alCons(r1, acc))
	}
}

// Recognize `(l.load (imm-type "val") v (imm-i off))` at a plain-vector element slot (`off = 11 + 8*k`, `k >= 0`),
// returning `(root . k)` or nil.
func xaAirH2lVsVloadSlot(ins any, subst any) any {
	op0 := xaAirInstOp(ins)
	op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	dsts := xaAirInstDsts(ins)
	args := xaAirInstArgs(ins)
	if (alEqual(op, "l.load") &&
		pairp(dsts) &&
		(alTail(dsts) == nil) &&
		alEqual(xaAirVDstType(alHead(dsts)), "val") &&
		(xaListLen(args) == 3) &&
		alEq(xaAirVOpTag(nth(0, args)), alSym("imm-type")) &&
		alEqual(alStr(xaAirVOpArg1(nth(0, args))), "val") &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(2, args)), alSym("imm-i"))) {
		off := xaAirVOpArg1(nth(2, args))
		if (numberp(off) && (!f64p(off)) && (off >= 11) && ((alWrap((off - 11)) & 7) == 0)) {
			return alCons(xaAirH2lVsRoot(nth(1, args), subst), alShr(alWrap((off - 11)), 3))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when `ins` is a call or raw store that could potentially mutate a heap vector (all `call`/`call.clo`/`call.u`/
// `h.mv.call`, `l.store*`, and `call.rt` other than pure read-only accessors), requiring `vne` forwarding to reset.
func xaAirH2lVsCallClobbersP(ins any) any {
	op0 := xaAirInstOp(ins)
	op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	if (alEqual(op, "call") ||
		alEqual(op, "call.clo") ||
		alEqual(op, "call.u") ||
		alEqual(op, "h.mv.call") ||
		alEqual(op, "l.store") ||
		alEqual(op, "l.storex") ||
		alEqual(op, "l.store.rel") ||
		alEqual(op, "l.store.sc") ||
		alEqual(op, "l.store.wb")) {
		return true
	} else if alEqual(op, "call.rt") {
		args := xaAirInstArgs(ins)
		cn := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) { return alStr(xaAirVOpArg1(alHead(args))) }; return "" }()
		return (!(alEqual(cn, "rt_b_at") ||
			alEqual(cn, "rt_b_len") ||
			alEqual(cn, "rt_b_vec_len") ||
			alEqual(cn, "rt_b_vec_ref") ||
			alEqual(cn, "rt_b_string_length") ||
			alEqual(cn, "rt_b_char_code_at")))
	} else {
		return nil
	}
}

// Look up an intra-block forwarded element variable from `vne` (`root -> elem-vec`) for slot `k`, else nil.
func xaAirH2lVsVneGet(root any, k any, vne any) any {
	if ((alLen(vne) == 0) || (root == nil) || (k == nil) || (k < 0)) {
		return nil
	} else {
		ev := xaSbGetVal(root, vne)
		if ((!(ev == nil)) && (k < alLen(ev))) {
			return alVecRef(ev, k)
		} else {
			return nil
		}
	}
}

// Walk one block's instructions with the reads available (`avail`: key -> result), length bounds (`ml`),
// proven plain-vector (`subtag 104`) set (`plain`), and intra-block `h.vec.new` elements (`vne`).
// `acc` is `(vec cse inb lenof cmpk plain-insts)`. Returns `((list avail ml plain) . acc)`.
// True when element read `tag` on `root` may stand in for a dominated identical read: never for `at` ("A": each read
// of a packed float or wide i64 element boxes afresh), and for `h.vec.ref` ("R") only on a vector this function built
// with `h.vec.new` (marked `P|root` in `ml`: its slots hold values, whereas a raw f64 struct field boxes afresh).
func xaAirH2lVsReuseP(tag any, root any, ml any) any {
	return (alEqual(tag, "R") && (!(xaSbGetVal(alCat("P|", root), ml) == nil)))
}

// Result of a dominating length read of `root` that a polymorphic `len` read may stand down for: any typed
// family's read, which verified its kind and returned the same element count `len` would. The reverse never
// holds, so a typed read only ever reuses its own kind's key.
func xaAirH2lVsGenPrev(root any, kts any, avail any) any {
	if (kts == nil) {
		return nil
	} else {
		v := xaSbGetVal(xaAirH2lVsKey(alCat("N", alHead(kts)), root, nil), avail)
		if (v == nil) {
			return xaAirH2lVsGenPrev(root, alTail(kts), avail)
		} else {
			return v
		}
	}
}

func xaAirH2lVsInsts(insts any, i any, n any, subst any, valtbl any, blocks any, dataMap any, cseOk any, avail any, ml any, plain any, vne any, acc any) any {
	if (i >= n) {
		return alCons([]any{avail, ml, plain}, acc)
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		d := xaAirH2lVsDesc(op, ins, subst, valtbl, blocks)
		if (d == nil) {
			vl := func() any { if (alTruthy(cseOk) && (alLen(vne) > 0)) { return xaAirH2lVsVloadSlot(ins, subst) }; return nil }()
			fwd := func() any { if (vl == nil) { return nil }; return xaAirH2lVsVneGet(alHead(vl), alTail(vl), vne) }()
			if (!(fwd == nil)) {
				return xaAirH2lVsInsts(
					insts,
					alWrap((i + 1)),
					n,
					subst,
					valtbl,
					blocks,
					dataMap,
					cseOk,
					avail,
					ml,
					plain,
					vne,
					[]any{
						xaSbPut(alHead(alHead(xaAirInstDsts(ins))), fwd, alVecRef(acc, 0)),
						alVecRef(acc, 1),
						alVecRef(acc, 2),
						alVecRef(acc, 3),
						alVecRef(acc, 4),
						alVecRef(acc, 5),
						alVecRef(acc, 6),
					},
				)
			} else {
				lenof := alVecRef(acc, 2)
				ct := func() any { if (alLen(lenof) == 0) { return nil }; return xaAirH2lVsCmpTruth(op, ins, valtbl, blocks, lenof, ml) }()
				dsts := xaAirInstDsts(ins)
				args := xaAirInstArgs(ins)
				isConstVec := (alEqual(op, "h.const") &&
					pairp(dsts) &&
					(alTail(dsts) == nil) &&
					pairp(args) &&
					alEq(xaAirVOpTag(alHead(args)), alSym("imm-data")) &&
					alEqual(xaSbGetVal(alStr(xaAirVOpArg1(alHead(args))), dataMap), "vec"))
				nplain := func() any { if alTruthy(isConstVec) { return xaSbPut(alHead(alHead(dsts)), true, plain) }; return plain }()
				nvne := func() any { if ((alLen(vne) > 0) && alTruthy(xaAirH2lVsCallClobbersP(ins))) { return map[any]any{} }; return vne }()
				dr := func() any { if (alLen(nplain) == 0) { return nil }; return xaAirH2lVsDynVecRoot(ins, subst) }()
				pi := func() any { if ((!(dr == nil)) && alTruthy(xaSbHasP(dr, nplain))) { return xaSbPut(alHead(alHead(dsts)), true, alVecRef(acc, 4)) }; return alVecRef(acc, 4) }()
				nacc := func() any {
					if ((ct == nil) && alEq(pi, alVecRef(acc, 4))) {
						return acc
					} else {
						return []any{
							alVecRef(acc, 0),
							alVecRef(acc, 1),
							alVecRef(acc, 2),
							func() any { if (ct == nil) { return alVecRef(acc, 3) }; return xaSbPut(alHead(alHead(dsts)), ct, alVecRef(acc, 3)) }(),
							pi,
							alVecRef(acc, 5),
							alVecRef(acc, 6),
						}
					}
				}()
				return xaAirH2lVsInsts(
					insts,
					alWrap((i + 1)),
					n,
					subst,
					valtbl,
					blocks,
					dataMap,
					cseOk,
					avail,
					ml,
					nplain,
					nvne,
					nacc,
				)
			}
		} else {
			tag := nth(0, d)
			root := nth(1, d)
			k := nth(2, d)
			kt := xaAirH2lVsTagKt(tag)
			dst := alHead(alHead(xaAirInstDsts(ins)))
			key := xaAirH2lVsKey(tag, root, k)
			fwd := func() any { if (alTruthy(cseOk) && (alEqual(tag, "R") || alEqual(tag, "A"))) { return xaAirH2lVsVneGet(root, k, vne) }; return nil }()
			prev := func() any {
				if (!(fwd == nil)) {
					return fwd
				} else if ((!alTruthy(cseOk)) ||
					alEqual(tag, "V") ||
					alEqual(tag, "A") ||
					alEqual(tag, "T") ||
					alEqual(tag, "G") ||
					(alEqual(tag, "R") && (!(alTruthy(xaAirH2lVsReuseP(tag, root, ml)))))) {
					return nil
				} else if (!(xaSbGetVal(key, avail) == nil)) {
					return xaSbGetVal(key, avail)
				} else if alEqual(tag, "Ngen") {
					return xaAirH2lVsGenPrev(root, xaAirH2lVsKindTags(), avail)
				} else {
					return nil
				}
			}()
			lenof := func() any { if (kt == nil) { return alVecRef(acc, 2) }; return xaSbPut(dst, alCons(root, kt), alVecRef(acc, 2)) }()
			pi := func() any { if ((!(alEqual(tag, "V"))) && alTruthy(xaSbHasP(root, plain))) { return xaSbPut(dst, true, alVecRef(acc, 4)) }; return alVecRef(acc, 4) }()
			if alEqual(tag, "V") {
				vargs := xaAirInstArgs(ins)
				ev := func() any { if (alTruthy(cseOk) && (k <= 12)) { return xaAirH2lVsVnArgs(vargs, subst, alVecRef(acc, 0), nil) }; return nil }()
				nvne := func() any { if (ev == nil) { return vne }; return xaSbPut(root, ev, vne) }()
				return xaAirH2lVsInsts(
					insts,
					alWrap((i + 1)),
					n,
					subst,
					valtbl,
					blocks,
					dataMap,
					cseOk,
					avail,
					xaSbPut(alCat("P|", root), 1, xaAirH2lVsSetExact(root, "vec", k, xaAirH2lVsRaise(root, k, ml))),
					xaSbPut(root, true, plain),
					nvne,
					acc,
				)
			} else if (!(prev == nil)) {
				return xaAirH2lVsInsts(
					insts,
					alWrap((i + 1)),
					n,
					subst,
					valtbl,
					blocks,
					dataMap,
					cseOk,
					avail,
					ml,
					plain,
					vne,
					[]any{
						xaSbPut(dst, prev, alVecRef(acc, 0)),
						alVecRef(acc, 1),
						lenof,
						alVecRef(acc, 3),
						pi,
						alVecRef(acc, 5),
						alVecRef(acc, 6),
					},
				)
			} else if (!(kt == nil)) {
				ex := func() any { if alEqual(kt, "gen") { return xaAirH2lVsExactAnyKind(root, ml) }; return xaAirH2lVsExactGet(root, kt, ml) }()
				lenk := func() any { if (ex == nil) { return alVecRef(acc, 5) }; return xaSbPut(dst, ex, alVecRef(acc, 5)) }()
				return xaAirH2lVsInsts(
					insts,
					alWrap((i + 1)),
					n,
					subst,
					valtbl,
					blocks,
					dataMap,
					cseOk,
					func() any { if alTruthy(cseOk) { return xaSbPut(key, dst, avail) }; return avail }(),
					ml,
					plain,
					vne,
					[]any{alVecRef(acc, 0), alVecRef(acc, 1), lenof, alVecRef(acc, 3), pi, lenk, alVecRef(acc, 6)},
				)
			} else if alEqual(tag, "G") {
				ex := xaAirH2lVsExactAnyKind(root, ml)
				nk := func() any { if (ex == nil) { return nil }; return alWrap((ex + k)) }()
				ok := ((!(nk == nil)) && (nk >= 0))
				inb := func() any { if alTruthy(ok) { return xaSbPut(dst, true, alVecRef(acc, 1)) }; return alVecRef(acc, 1) }()
				negk := func() any { if alTruthy(ok) { return xaSbPut(dst, nk, alVecRef(acc, 6)) }; return alVecRef(acc, 6) }()
				return xaAirH2lVsInsts(
					insts,
					alWrap((i + 1)),
					n,
					subst,
					valtbl,
					blocks,
					dataMap,
					cseOk,
					avail,
					ml,
					plain,
					vne,
					[]any{alVecRef(acc, 0), inb, lenof, alVecRef(acc, 3), pi, alVecRef(acc, 5), negk},
				)
			} else {
				akey := alCat("A|", root)
				h0 := xaSbGetVal(root, ml)
				h1 := xaSbGetVal(akey, ml)
				have := func() any {
					if (h1 == nil) {
						return h0
					} else if (h0 == nil) {
						return h1
					} else if (h1 > h0) {
						return h1
					} else {
						return h0
					}
				}()
				inb := func() any { if ((!(have == nil)) && (have > k)) { return xaSbPut(dst, true, alVecRef(acc, 1)) }; return alVecRef(acc, 1) }()
				return xaAirH2lVsInsts(
					insts,
					alWrap((i + 1)),
					n,
					subst,
					valtbl,
					blocks,
					dataMap,
					cseOk,
					func() any { if (alTruthy(cseOk) && alTruthy(xaAirH2lVsReuseP(tag, root, ml))) { return xaSbPut(key, dst, avail) }; return avail }(),
					xaAirH2lVsRaise(
						func() any { if alEqual(tag, "A") { return akey }; return root }(),
						alWrap((k + 1)),
						ml,
					),
					plain,
					vne,
					[]any{alVecRef(acc, 0), inb, lenof, alVecRef(acc, 3), pi, alVecRef(acc, 5), alVecRef(acc, 6)},
				)
			}
		}
	}
}

// Walk the reachable blocks in reverse postorder, starting each from the facts at the end of its immediate dominator
// plus its single-predecessor edge facts (the entry block starts empty). Returns `acc`.
func xaAirH2lVsWalk(rpo any, blocks any, idom any, predsM any, subst any, valtbl any, dataMap any, cseOk any, ends any, acc any) any {
	if (rpo == nil) {
		return acc
	} else {
		b := alHead(rpo)
		d := func() any { if (b == 0) { return nil }; return xaSbGetVal(b, idom) }()
		base := func() any { if (d == nil) { return nil }; return xaSbGetVal(d, ends) }()
		avail0 := func() any { if (base == nil) { return map[any]any{} }; return nth(0, base) }()
		ml0 := func() any { if (base == nil) { return map[any]any{} }; return nth(1, base) }()
		plain0 := func() any { if (base == nil) { return map[any]any{} }; return nth(2, base) }()
		ps := func() any { if (base == nil) { return nil }; return xaSbGetVal(b, predsM) }()
		singleP := (pairp(ps) && (alTail(ps) == nil) && (alHead(ps) == d))
		ml1 := func() any { if alTruthy(singleP) { return xaAirH2lVsEdgeFact(d, b, blocks, valtbl, alVecRef(acc, 2), ml0) }; return ml0 }()
		plain1 := func() any { if alTruthy(singleP) { return xaAirH2lVsEdgePlain(d, b, blocks, subst, valtbl, plain0) }; return plain0 }()
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		r := xaAirH2lVsInsts(
			insts,
			0,
			alLen(insts),
			subst,
			valtbl,
			blocks,
			dataMap,
			cseOk,
			avail0,
			ml1,
			plain1,
			map[any]any{},
			acc,
		)
		return xaAirH2lVsWalk(
			alTail(rpo),
			blocks,
			idom,
			predsM,
			subst,
			valtbl,
			dataMap,
			cseOk,
			xaSbPut(b, alHead(r), ends),
			alTail(r),
		)
	}
}

// Vector shape facts of a region-free AIR-H function: `(cse . vs)` where `cse` maps each skipped read's result to the
// reused one (merged into the substitution map) and `vs` is the 9-slot H->L state vector
// `(vec skip inb hdr-cur hdr-ends idom cmpk edge-hdrs fuse plain-insts)`; nil when the function has no vector reads.
func xaAirH2lVsAnalyze(fn any, subst any, valtbl any, dataMap any, cls any) any {
	if alEq(cls, alSym("none")) {
		return nil
	} else {
		blocks := xaAirFnBlocks(fn)
		cr := xaAirOptBlksPri(blocks, xaAirFnBlkidx(fn))
		predsM := nth(0, cr)
		idom := nth(2, cr)
		acc := xaAirH2lVsWalk(
			nth(1, cr),
			blocks,
			idom,
			predsM,
			subst,
			valtbl,
			dataMap,
			alEq(cls, alSym("ok")),
			map[any]any{},
			[]any{
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
			},
		)
		cse := alVecRef(acc, 0)
		return alCons(cse, []any{
			cse,
			alVecRef(acc, 1),
			map[any]any{},
			map[any]any{},
			idom,
			alVecRef(acc, 3),
			map[any]any{},
			map[any]any{},
			alVecRef(acc, 4),
			alVecRef(acc, 5),
			alVecRef(acc, 6),
		})
	}
}

// True when vector read `dst` operates on a value proven to be a plain subtag-104 boxed vector.
func xaAirH2lVsPlainP(dst any, st any) any {
	vs := xaAirH2lStVs(st)
	return alAnd(
		(!(vs == nil)),
		func() any {
			return alAnd((!(dst == nil)), func() any { return xaSbHasP(dst, alVecRef(vs, 8)) })
		},
	)
}

// Published header subtag of vector root `v-op` visible in the current block, or nil.
func xaAirH2lVsHdrGet(vOp any, st any) any {
	vs := xaAirH2lStVs(st)
	if ((vs == nil) || (!(alEq(xaAirVOpTag(vOp), alSym("var"))))) {
		return nil
	} else {
		return xaSbGetVal(xaAirVOpArg1(vOp), alVecRef(vs, 2))
	}
}

// Header subtag of known vector `v-op`: the published subtag, else a fresh header load and mask whose subtag is
// published for the reads this one dominates (only the masked subtag, so the full header word never stays live
// across later safepoints). Returns `(sub . st)`.
func xaAirH2lVsHdr(vOp any, st any) any {
	hit := xaAirH2lVsHdrGet(vOp, st)
	if (!(hit == nil)) {
		return alCons(hit, st)
	} else {
		hdrr := xaAirH2lEmitFresh(
			"i64",
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, vOp, []any{alSym("imm-i"), -5}},
			st,
		)
		subr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(hdrr)}, []any{alSym("imm-i"), 248}},
			alTail(hdrr),
		)
		vs := xaAirH2lStVs(alTail(subr))
		return alCons(alHead(subr), func() any {
			if ((vs == nil) || (!(alEq(xaAirVOpTag(vOp), alSym("var"))))) {
				return alTail(subr)
			} else {
				return xaAirH2lStSetVs(
					alTail(subr),
					xaAirH2lVsWith(vs, 2, xaSbPut(xaAirVOpArg1(vOp), alHead(subr), alVecRef(vs, 2))),
				)
			}
		}())
	}
}

// Exact constant length a dominating fact proved for the vector whose length read produced `dst`, else nil:
// the length folds to that constant instead of reloading the header count.
func xaAirH2lVsLenKnown(dst any, st any) any {
	vs := xaAirH2lStVs(st)
	if ((vs == nil) || (dst == nil)) {
		return nil
	} else {
		return xaSbGetVal(dst, alVecRef(vs, 9))
	}
}

// Non-negative index a negative constant index normalized to (`E + k` for a value of proven exact length
// `E`), else nil: the read lowers as that constant index, with no runtime index resolution.
func xaAirH2lVsNegk(dst any, st any) any {
	vs := xaAirH2lStVs(st)
	if ((vs == nil) || (dst == nil)) {
		return nil
	} else {
		return xaSbGetVal(dst, alVecRef(vs, 10))
	}
}

// True when element read `dst` was proven in bounds of the plain-vector length.
func xaAirH2lVsInbP(dst any, st any) any {
	vs := xaAirH2lStVs(st)
	return alAnd(
		(!(vs == nil)),
		func() any {
			return alAnd((!(dst == nil)), func() any { return xaSbHasP(dst, alVecRef(vs, 1)) })
		},
	)
}

// Skip a read replaced by a dominating one, fold a decided length comparison ('t / 'f), or lower normally (nil).
// local
func xaAirH2lVsAction(dsts any, vs any) any {
	if ((!(vs == nil)) && pairp(dsts) && (alTail(dsts) == nil)) {
		dst := alHead(alHead(dsts))
		if alTruthy(xaSbHasP(dst, alVecRef(vs, 0))) {
			return alSym("skip")
		} else {
			return xaSbGetVal(dst, alVecRef(vs, 5))
		}
	} else {
		return nil
	}
}

// Start lowering block `b`: the published headers are those at the end of its immediate dominator when that block
// was already lowered (blocks lower in index order), else none; plus the subtag a fused vector test published for its
// true edge into `b` (`xa-air-h2l-emit-is-br`).
func xaAirH2lVsEnter(b any, st any) any {
	vs := xaAirH2lStVs(st)
	if (vs == nil) {
		return st
	} else {
		d := func() any { if (b == 0) { return nil }; return xaSbGetVal(b, alVecRef(vs, 4)) }()
		cur0 := func() any { if (d == nil) { return nil }; return xaSbGetVal(d, alVecRef(vs, 3)) }()
		cur1 := func() any { if (cur0 == nil) { return map[any]any{} }; return cur0 }()
		eh := xaSbGetVal(b, alVecRef(vs, 6))
		return xaAirH2lStSetVs(
			st,
			xaAirH2lVsWith(
				vs,
				2,
				func() any { if (eh == nil) { return cur1 }; return xaSbPut(alHead(eh), alTail(eh), cur1) }(),
			),
		)
	}
}

// Blocks whose `br` terminator only tests the vector-family `h.is` the block computes last: block index ->
// `(cvar x-op subtags t-name f-name t-idx src)`. The test result has no other use, neither target takes arguments, and the
// true target has no other predecessor (nor an instruction operand naming it), so the subtag the fused test loads
// dominates that target (`xa-air-h2l-emit-is-br`).
func xaAirH2lFuseBlocks(blocks any, nb any, blkidx any, emap any, irefs any) any {
	cands := xaAirH2lFuseCands(blocks, 0, nb, blkidx, emap, irefs, map[any]any{})
	if (alLen(cands) == 0) {
		return cands
	} else {
		ks := mapKeys(cands)
		uses := xaAirH2lFuseUses(blocks, 0, nb, xaAirH2lFuseCvars(ks, cands, map[any]any{}), map[any]any{})
		return xaAirH2lFuseKeep(ks, cands, uses, map[any]any{})
	}
}

// Collect `xa-air-h2l-fuse-cand` entries of blocks `b..nb-1` into `acc`.
func xaAirH2lFuseCands(blocks any, b any, nb any, blkidx any, emap any, irefs any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		c := xaAirH2lFuseCand(alVecRef(blocks, b), blkidx, emap, irefs)
		return xaAirH2lFuseCands(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			emap,
			irefs,
			func() any { if (c == nil) { return acc }; return xaSbPut(b, c, acc) }(),
		)
	}
}

// Fusion entry of one block (see `xa-air-h2l-fuse-blocks`; the single-use check comes later), else nil.
func xaAirH2lFuseCand(blk any, blkidx any, emap any, irefs any) any {
	term := xaAirBlkTerm(blk)
	insts := xaAirBlkInsts(blk)
	n := alLen(insts)
	targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	if ((term == nil) ||
		(n == 0) ||
		(!(alEqual(alStr(xaAirTermOp(term)), "br"))) ||
		(!(xaListLen(targs) == 3))) {
		return nil
	} else {
		cop := nth(0, targs)
		tref := nth(1, targs)
		fref := nth(2, targs)
		ins := alVecRef(insts, alWrap((n - 1)))
		dsts := xaAirInstDsts(ins)
		iargs := xaAirInstArgs(ins)
		kd := func() any { if ((xaListLen(iargs) == 2) && alEq(xaAirVOpTag(nth(0, iargs)), alSym("imm-kind"))) { return alStr(xaAirVOpArg1(nth(0, iargs))) }; return nil }()
		if (alEq(xaAirVOpTag(cop), alSym("var")) &&
			alEq(xaAirVOpTag(tref), alSym("blk-ref")) &&
			alEq(xaAirVOpTag(fref), alSym("blk-ref")) &&
			(nth(2, tref) == nil) &&
			(nth(2, fref) == nil) &&
			(!(alEqual(nth(1, tref), nth(1, fref)))) &&
			pairp(dsts) &&
			(alTail(dsts) == nil) &&
			alEqual(alHead(alHead(dsts)), xaAirVOpArg1(cop)) &&
			alEqual(alStr(xaAirInstOp(ins)), "h.is") &&
			(!(kd == nil)) &&
			alTruthy(xaAirH2lMpVecFamP(kd)) &&
			alEq(xaAirVOpTag(nth(1, iargs)), alSym("var")) &&
			alTruthy(func() any {
				edges := alGet(emap, nth(1, tref))
				return (pairp(edges) && (alTail(edges) == nil))
			}()) &&
			(xaSbGetVal(nth(1, tref), irefs) == nil) &&
			alTruthy(xaSbHasP(nth(1, tref), blkidx))) {
			return []any{
				xaAirVOpArg1(cop),
				nth(1, iargs),
				alTail(xaAirH2lKindSpec(kd)),
				nth(1, tref),
				nth(1, fref),
				xaSbGetVal(nth(1, tref), blkidx),
				xaAirInstSrc(ins),
			}
		} else {
			return nil
		}
	}
}

// Set of the candidates' test result names.
func xaAirH2lFuseCvars(ks any, cands any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaAirH2lFuseCvars(alTail(ks), cands, xaSbPut(alHead(xaSbGetVal(alHead(ks), cands)), true, acc))
	}
}

// Count the operand uses of the names in `cset` across every instruction and terminator of blocks `b..nb-1`.
func xaAirH2lFuseUses(blocks any, b any, nb any, cset any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		a1 := xaAirH2lFuseUsesInsts(insts, 0, alLen(insts), cset, acc)
		return xaAirH2lFuseUses(
			blocks,
			alWrap((b + 1)),
			nb,
			cset,
			func() any { if (term == nil) { return a1 }; return xaAirH2lFuseCountOps(xaAirTermArgs(term), cset, a1) }(),
		)
	}
}

// Count candidate uses in the operands of instructions `i..n-1`.
func xaAirH2lFuseUsesInsts(insts any, i any, n any, cset any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirH2lFuseUsesInsts(
			insts,
			alWrap((i + 1)),
			n,
			cset,
			xaAirH2lFuseCountOps(xaAirInstArgs(alVecRef(insts, i)), cset, acc),
		)
	}
}

// Count candidate `var` operands, including those inside `blk-ref` argument lists and `sw-arm` groups.
func xaAirH2lFuseCountOps(ops any, cset any, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		o := alHead(ops)
		if (!pairp(o)) {
			return xaAirH2lFuseCountOps(alTail(ops), cset, acc)
		} else if alEq(alHead(o), alSym("var")) {
			nm := nth(1, o)
			return xaAirH2lFuseCountOps(
				alTail(ops),
				cset,
				func() any {
					if alTruthy(xaSbHasP(nm, cset)) {
						return xaSbPut(
							nm,
							alWrap((1 + func() any { if alTruthy(xaSbHasP(nm, acc)) { return xaSbGetVal(nm, acc) }; return 0 }())),
							acc,
						)
					} else {
						return acc
					}
				}(),
			)
		} else if alEq(alHead(o), alSym("blk-ref")) {
			return xaAirH2lFuseCountOps(xaAppendFast(nth(2, o), alTail(ops)), cset, acc)
		} else if alEq(alHead(o), alSym("sw-arm")) {
			return xaAirH2lFuseCountOps(alCons(nth(2, o), alTail(ops)), cset, acc)
		} else {
			return xaAirH2lFuseCountOps(alTail(ops), cset, acc)
		}
	}
}

// Keep the candidates whose test result is used exactly once (by their own `br`).
func xaAirH2lFuseKeep(ks any, cands any, uses any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		c := xaSbGetVal(alHead(ks), cands)
		return xaAirH2lFuseKeep(
			alTail(ks),
			cands,
			uses,
			func() any { if alEqual(xaSbGetVal(alHead(c), uses), 1) { return xaSbPut(alHead(ks), c, acc) }; return acc }(),
		)
	}
}

// Lower a fused vector-family test and `br` (`xa-air-h2l-fuse-blocks` entry `fz`) into tag-5 and header-subtag
// branches straight to the targets, publishing the loaded subtag for the true target, whose only predecessor this
// test is: its first vector read reuses the subtag instead of reloading the header.
func xaAirH2lEmitIsBr(fz any, st any) any {
	xOp := xaAirH2lSubstOp(nth(1, fz), xaAirH2lStSubst(st))
	subtags := nth(2, fz)
	tblk := nth(3, fz)
	fblk := nth(4, fz)
	src := nth(6, fz)
	st0 := xaAirH2lStSetSrc(st, src)
	wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, st0)
	tr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
		alTail(wr),
	)
	t5r := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(tr)}, []any{alSym("imm-i"), 5}},
		alTail(tr),
	)
	brh := xaAirH2lFreshBlk(alTail(t5r))
	hblk := alHead(brh)
	st1 := func() any {
		__th_1 := alTail(brh)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(t5r), hblk, nil, fblk, nil, src), __th_1)
		return xaAirH2lOpenBlk(hblk, nil, nil, __th_2)
	}()
	hr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), -5}},
		st1,
	)
	sr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(hr)}, []any{alSym("imm-i"), 248}},
		alTail(hr),
	)
	st2 := xaAirH2lEmitSubtagBr(alHead(sr), subtags, tblk, fblk, src, alTail(sr))
	vs := xaAirH2lStVs(st2)
	if ((vs == nil) || (!(alEq(xaAirVOpTag(xOp), alSym("var"))))) {
		return st2
	} else {
		return xaAirH2lStSetVs(
			st2,
			xaAirH2lVsWith(
				vs,
				6,
				xaSbPut(nth(5, fz), alCons(xaAirVOpArg1(xOp), alHead(sr)), alVecRef(vs, 6)),
			),
		)
	}
}

// Branch on masked subtag `subv`: each listed subtag jumps to `tblk`, and a mismatch of the last one to `fblk`.
func xaAirH2lEmitSubtagBr(subv any, subtags any, tblk any, fblk any, src any, st any) any {
	cr := xaAirH2lEmitFresh(
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), subv}, []any{alSym("imm-i"), alHead(subtags)}},
		st,
	)
	if (alTail(subtags) == nil) {
		return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(cr), tblk, nil, fblk, nil, src), alTail(cr))
	} else {
		brn := xaAirH2lFreshBlk(alTail(cr))
		__th_1 := alTail(brn)
		__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(cr), tblk, nil, alHead(brn), nil, src), __th_1)
		__th_3 := xaAirH2lOpenBlk(alHead(brn), nil, nil, __th_2)
		return xaAirH2lEmitSubtagBr(subv, alTail(subtags), tblk, fblk, src, __th_3)
	}
}

// Copy of the 9-slot vector shape state `vs` with slot `i` replaced by `v`.
func xaAirH2lVsWith(vs any, i any, v any) any {
	return []any{
		func() any { if (i == 0) { return v }; return alVecRef(vs, 0) }(),
		func() any { if (i == 1) { return v }; return alVecRef(vs, 1) }(),
		func() any { if (i == 2) { return v }; return alVecRef(vs, 2) }(),
		func() any { if (i == 3) { return v }; return alVecRef(vs, 3) }(),
		func() any { if (i == 4) { return v }; return alVecRef(vs, 4) }(),
		func() any { if (i == 5) { return v }; return alVecRef(vs, 5) }(),
		func() any { if (i == 6) { return v }; return alVecRef(vs, 6) }(),
		func() any { if (i == 7) { return v }; return alVecRef(vs, 7) }(),
		func() any { if (i == 8) { return v }; return alVecRef(vs, 8) }(),
		func() any { if (i == 9) { return v }; return alVecRef(vs, 9) }(),
		func() any { if (i == 10) { return v }; return alVecRef(vs, 10) }(),
	}
}

// Add each skipped read's `result -> reused result` pair to the refine/check substitution map.
func xaAirH2lVsMergeSubst(ks any, cse any, subst any) any {
	if (ks == nil) {
		return subst
	} else {
		return xaAirH2lVsMergeSubst(alTail(ks), cse, xaSbPut(alHead(ks), xaSbGetVal(alHead(ks), cse), subst))
	}
}

// Finish lowering block `b`: remember its published headers for the blocks it dominates.
func xaAirH2lVsLeave(b any, st any) any {
	vs := xaAirH2lStVs(st)
	if (vs == nil) {
		return st
	} else {
		return xaAirH2lStSetVs(st, xaAirH2lVsWith(vs, 3, xaSbPut(b, alVecRef(vs, 2), alVecRef(vs, 3))))
	}
}

// Legalize one AIR-H function into AIR-L using module data kinds: seed kinds/substs, compute f64 box
// elision, lower all blocks, and rebuild indices.
func xaAirH2lFnWithData(fn any, dataMap any) any {
	fparams := xaAirFnParams(fn)
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	valtbl := xaAirFnValtbl(fn)
	blkidx := xaAirFnBlkidx(fn)
	sr := xaAirH2lSeedBlks(
		blocks,
		0,
		nb,
		map[any]any{},
		xaAirH2lSeedParams(fparams, map[any]any{}),
		nil,
		map[any]any{},
		dataMap,
	)
	meta := xaAirH2lScanMeta(blocks, 0, nb, alHead(sr), valtbl, map[any]any{}, nil, nil, alSym("none"))
	escan := alHead(meta)
	kmap1 := xaAirH2lPropMultiPred(
		blocks,
		nb,
		escan,
		xaAirH2lPropSinglePred(blocks, 1, nb, alHead(escan), alTail(escan), nth(1, sr)),
	)
	hasReg := nth(1, meta)
	vsr := func() any { if (alTruthy(hasReg) || (alLen(alTail(escan)) > 0)) { return nil }; return xaAirH2lVsAnalyze(fn, alHead(sr), valtbl, dataMap, nth(2, meta)) }()
	subst0 := func() any { if (vsr == nil) { return alHead(sr) }; return xaAirH2lVsMergeSubst(mapKeys(alHead(vsr)), alHead(vsr), alHead(sr)) }()
	fsel := func() any { if alTruthy(hasReg) { return []any{map[any]any{}, map[any]any{}, nil} }; return xaAirH2lFpSelect(blocks, nb, escan, kmap1, subst0, valtbl) }()
	conv0 := alHead(fsel)
	bpm := nth(2, fsel)
	finfo := xaAirH2lF64Sites(
		reverse(nth(2, sr)),
		valtbl,
		blocks,
		subst0,
		kmap1,
		map[any]any{},
		nil,
		map[any]any{},
	)
	pbox := nth(2, finfo)
	elideM := xaAirH2lF64ElideSet(blocks, nb, valtbl, subst0, kmap1, conv0, bpm, finfo)
	st0a := xaAirH2lStSetElidebox(
		xaAirH2lStSetKinds(
			xaAirH2lMkSt(xaAirH2lReserveParams(fparams, valtbl), blkidx, subst0),
			kmap1,
			dataMap,
		),
		elideM,
	)
	lc := nth(3, sr)
	st0l := xaAirH2lStSetLocalf(
		st0a,
		func() any { if (alLen(lc) == 0) { return lc }; return xaAirH2lLocalfPrune(blocks, 0, nb, lc) }(),
	)
	st0v := func() any {
		if (vsr == nil) {
			return st0l
		} else {
			return xaAirH2lStSetVs(
				st0l,
				xaAirH2lVsWith(
					alTail(vsr),
					7,
					xaAirH2lFuseBlocks(blocks, nb, blkidx, alHead(escan), alTail(escan)),
				),
			)
		}
	}()
	st0b := func() any { if alTruthy(hasReg) { return xaAirH2lStSetTraptype(st0v, alSym("no-share")) }; return st0v }()
	fpn := func() any { if (alLen(conv0) == 0) { return nil }; return xaAirH2lFpNames(mapKeys(conv0), nth(1, fsel), map[any]any{}, map[any]any{}, st0b) }()
	fp := func() any { if (fpn == nil) { return nil }; return []any{alHead(alHead(fpn)), alTail(alHead(fpn)), bpm} }()
	st0 := func() any { if (fpn == nil) { return st0b }; return alTail(fpn) }()
	seed := func() any {
		if (alLen(pbox) == 0) {
			if (fp == nil) {
				return map[any]any{}
			} else {
				return nth(1, fp)
			}
		} else if (fp == nil) {
			return pbox
		} else {
			return xaAirH2lMergeMaps(mapKeys(pbox), pbox, nth(1, fp))
		}
	}()
	st1 := xaAirH2lBlksLoop(blocks, 0, nb, valtbl, fp, seed, st0)
	tt := xaAirH2lStTraptype(st1)
	st2 := func() any { if pairp(tt) { return xaAirH2lEmitSharedTrapBlks(tt, st1) }; return st1 }()
	rawBlks := reverse(xaAirH2lStFblks(st2))
	bi := xaAirLBuildBlksLoop(rawBlks, 0, nil, nil, nil, map[any]any{}, nil, 0, map[any]any{})
	return xaAirMkFn(
		xaAirFnName(fn),
		fparams,
		xaAirFnRets(fn),
		xaAirFnEffects(fn),
		xaAirFnCaps(fn),
		xaAirListToVec(nth(0, bi)),
		nth(1, bi),
		nth(2, bi),
		nth(3, bi),
		xaAirFnAttrs(fn),
	)
}

// Legalize a standalone AIR-H function into AIR-L with an empty module data-kind map.
func xaAirH2lFn(fn any) any {
	return xaAirH2lFnWithData(fn, map[any]any{})
}

// Legalize every function in a module from AIR-H to AIR-L in order.
func xaAirH2lFnsLoop(fns any, dataMap any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirH2lFnsLoop(alTail(fns), dataMap, alCons(xaAirH2lFnWithData(alHead(fns), dataMap), acc))
	}
}

// Legalize an entire AIR-H module into AIR-L and recompute exact interprocedural effect summaries on the
// lowered functions.
func xaAirH2lMod(hmod any) any {
	dataMap := xaAirH2lBuildDataKinds(xaAirModData(hmod), map[any]any{})
	fns1 := xaAirH2lFnsLoop(xaAirModFuncs(hmod), dataMap, nil)
	privP := xaAirVHasAttrP(xaAirModAttrs(hmod), "privileged")
	fns := xaAirLFixEffectsOpts(fns1, privP)
	return xaAirOk(xaAirMkMod(xaAirModName(hmod), xaAirModData(hmod), fns, xaAirModAttrs(hmod)))
}

// Public API: lower module forms to AIR-H, verify, legalize to AIR-L, and verify the resulting AIR-L module.
func xaAirLowerToLModForms(modName any, forms any, topFnName any) any {
	hr := xaAirLowerModForms(modName, forms, topFnName)
	if alTruthy(xaAirErrP(hr)) {
		return hr
	} else {
		hmod := alTail(hr)
		privP := xaAirVHasAttrP(xaAirModAttrs(hmod), "privileged")
		vr1 := xaAirVerifyModOpts(hmod, privP)
		if (alHead(vr1) == nil) {
			return xaAirErr(xaAirLJoinErrs(nth(1, vr1), ""))
		} else {
			lr := xaAirH2lMod(hmod)
			if alTruthy(xaAirErrP(lr)) {
				return lr
			} else {
				lmod := alTail(lr)
				vr2 := xaAirVerifyModOpts(lmod, privP)
				if (alHead(vr2) == nil) {
					return xaAirErr(xaAirLJoinErrs(nth(1, vr2), ""))
				} else {
					return xaAirOk(lmod)
				}
			}
		}
	}
}

// Public API: lower module forms to verified AIR-L using the default `xa_main` entry function name.
func xaAirLowerToLForms(modName any, forms any) any {
	return xaAirLowerToLModForms(modName, forms, "xa_main")
}

// Public API: parse an ALIEN source string, lower and verify to AIR-L, and pretty-print as AIR text.
func xaAirLowerToLText(modName any, src any) any {
	if (!stringp(src)) {
		return xaAirErr("air-lower: expected string source")
	} else {
		forms := xaStdParseLisp(src)
		lr := xaAirLowerToLForms(modName, forms)
		if alTruthy(xaAirErrP(lr)) {
			return lr
		} else {
			return xaAirOk(xaAirPrintMod(alTail(lr)))
		}
	}
}

// Test TC `sandbox` == 2, the Tier-1 mode in which AOT code runs for a host closure handed to `xa-jit-sandbox`;
// no sandbox holds `ffi`, so foreign code must not run there. Returns `(b1-var . st)`.
func xaAirLEmitSb2Test(st any) any {
	sr := xaAirLEmit1(
		"sbm",
		"i64",
		"l.tc.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
		st,
	)
	return xaAirLEmit1(
		"sbc",
		"b1",
		"l.eq",
		[]any{[]any{alSym("var"), alHead(sr)}, []any{alSym("imm-i"), 2}},
		alTail(sr),
	)
}

// Emit the Tier-1 gate ahead of an `extern-c` call or an `ffi-callback` address: under a Tier-1 sandbox a cold block
// traps "Capability violation" (trap kind `cap`). The normal path is one TC load, a compare and a not-taken branch;
// returns the state positioned in the passing block.
func xaAirLEmitFfiSbGate(st any) any {
	cr := xaAirLEmitSb2Test(st)
	bt := xaAirLFreshBlk("sbt_", alTail(cr))
	bo := xaAirLFreshBlk("sbo_", alTail(bt))
	__th_1 := alTail(bo)
	__th_2 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(cr), alHead(bt), alHead(bo)), __th_1)
	__th_3 := xaAirLOpenBlk(alHead(bt), nil, []any{"cold"}, __th_2)
	__th_4 := xaAirLCloseBlk(xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), "cap"}}, nil, nil), __th_3)
	return xaAirLOpenBlk(alHead(bo), nil, nil, __th_4)
}

// Under a Tier-1 sandbox, branch to block `b-tier1` (an inline FFI op's cold `call.rt` path, whose runtime entry gate
// raises "Capability violation"); returns the state positioned in a fresh fall-through block.
func xaAirLEmitSb2Br(bTier1 any, st any) any {
	cr := xaAirLEmitSb2Test(st)
	bo := xaAirLFreshBlk("sbo_", alTail(cr))
	__th_1 := alTail(bo)
	__th_2 := xaAirLCloseBlk(xaAirLEmitBrPlain(alHead(cr), bTier1, alHead(bo)), __th_1)
	return xaAirLOpenBlk(alHead(bo), nil, nil, __th_2)
}

