// [Alien pure view (go) | 546 fns, 0 structs | 0 effectful]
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
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alApply(fn any, args any) any { _ = args; return fn }

// Alien `int` is an exact integer; this Go view spells it as 64-bit AlInt: int arithmetic is checked and
// panics past the int64 range, and an integer literal beyond it is a compile error.
type AlInt = int64

// List of AIR identifiers, names, tokens, or verifier diagnostic messages.
type XaAirStrList = []string

// List of AIR integer block IDs or indices.
type XaAirIntList = []int64

// String-to-string AIR lookup map alias.
type XaAirStrMap = map[string]string

// String-to-integer AIR index map alias (e.g., block-name to block-ID maps).
type XaAirIdMap = map[string]int64

// String membership set alias for AIR passes.
type XaAirSet = map[string]bool

// Integer membership set alias for AIR CFG and verifier passes.
type XaAirIntSet = map[int64]bool

// Pair of fixnum integers for AIR bounds and counts.
type XaAirIntPair = struct{ Head int64; Tail int64 }

// Tagged AIR parse/verify result pair: `(t . val)` on success, `(nil . msg)` on error.
type XaAirRes = AlPair

// Checked unary mapping function type for AIR list transformers.
type XaAirMapper[A any, B any] = func(A) B

// Wraps a successful AIR parse or verification result in a (t . value) pair.
func xaAirOk(v any) XaAirRes {
	return alCons(true, v)
}

// Constructs a tagged AIR error result (nil . msg) for uniform failure propagation.
func xaAirErr(msg any) XaAirRes {
	return alCons(nil, msg)
}

// Tests whether an AIR result pair represents an error (car is nil).
func xaAirErrP(res XaAirRes) bool {
	return (alHead(res) == nil)
}

// Converts a Lisp list into a fixed-length vector, handling the empty-list case. Lists of up to 16 elements build the
// vector with one direct `vec` call: `apply` on the variadic `vec` walks the list twice and allocates twice.
func xaAirListToVec(xs []any) []any {
	if (xs == nil) {
		return []any{}
	} else {
		t1 := alTail(xs)
		if (t1 == nil) {
			return []any{alHead(xs)}
		} else {
			t2 := alTail(t1)
			if (t2 == nil) {
				return []any{alHead(xs), alHead(t1)}
			} else {
				t3 := alTail(t2)
				if (t3 == nil) {
					return []any{alHead(xs), alHead(t1), alHead(t2)}
				} else {
					t4 := alTail(t3)
					if (t4 == nil) {
						return []any{alHead(xs), alHead(t1), alHead(t2), alHead(t3)}
					} else {
						t5 := alTail(t4)
						if (t5 == nil) {
							return []any{alHead(xs), alHead(t1), alHead(t2), alHead(t3), alHead(t4)}
						} else {
							t6 := alTail(t5)
							if (t6 == nil) {
								return []any{alHead(xs), alHead(t1), alHead(t2), alHead(t3), alHead(t4), alHead(t5)}
							} else {
								t7 := alTail(t6)
								if (t7 == nil) {
									return []any{alHead(xs), alHead(t1), alHead(t2), alHead(t3), alHead(t4), alHead(t5), alHead(t6)}
								} else if (alTail(t7) == nil) {
									return []any{
										alHead(xs),
										alHead(t1),
										alHead(t2),
										alHead(t3),
										alHead(t4),
										alHead(t5),
										alHead(t6),
										alHead(t7),
									}
								} else {
									return xaAirListToVecLong(xs, alTail(t7))
								}
							}
						}
					}
				}
			}
		}
	}
}

// xa-air-list-to-vec for a list of more than 8 elements (`t8`: the cell of its ninth): one direct `vec` call up to 16
// elements, `apply` beyond.
func xaAirListToVecLong(xs []any, t8 any) []any {
	c1 := alTail(xs)
	c2 := alTail(c1)
	c3 := alTail(c2)
	c4 := alTail(c3)
	c5 := alTail(c4)
	c6 := alTail(c5)
	c7 := alTail(c6)
	t9 := alTail(t8)
	if (t9 == nil) {
		return []any{
			alHead(xs),
			alHead(c1),
			alHead(c2),
			alHead(c3),
			alHead(c4),
			alHead(c5),
			alHead(c6),
			alHead(c7),
			alHead(t8),
		}
	} else {
		t10 := alTail(t9)
		if (t10 == nil) {
			return []any{
				alHead(xs),
				alHead(c1),
				alHead(c2),
				alHead(c3),
				alHead(c4),
				alHead(c5),
				alHead(c6),
				alHead(c7),
				alHead(t8),
				alHead(t9),
			}
		} else {
			t11 := alTail(t10)
			if (t11 == nil) {
				return []any{
					alHead(xs),
					alHead(c1),
					alHead(c2),
					alHead(c3),
					alHead(c4),
					alHead(c5),
					alHead(c6),
					alHead(c7),
					alHead(t8),
					alHead(t9),
					alHead(t10),
				}
			} else {
				t12 := alTail(t11)
				if (t12 == nil) {
					return []any{
						alHead(xs),
						alHead(c1),
						alHead(c2),
						alHead(c3),
						alHead(c4),
						alHead(c5),
						alHead(c6),
						alHead(c7),
						alHead(t8),
						alHead(t9),
						alHead(t10),
						alHead(t11),
					}
				} else {
					t13 := alTail(t12)
					if (t13 == nil) {
						return []any{
							alHead(xs),
							alHead(c1),
							alHead(c2),
							alHead(c3),
							alHead(c4),
							alHead(c5),
							alHead(c6),
							alHead(c7),
							alHead(t8),
							alHead(t9),
							alHead(t10),
							alHead(t11),
							alHead(t12),
						}
					} else {
						t14 := alTail(t13)
						if (t14 == nil) {
							return []any{
								alHead(xs),
								alHead(c1),
								alHead(c2),
								alHead(c3),
								alHead(c4),
								alHead(c5),
								alHead(c6),
								alHead(c7),
								alHead(t8),
								alHead(t9),
								alHead(t10),
								alHead(t11),
								alHead(t12),
								alHead(t13),
							}
						} else {
							t15 := alTail(t14)
							if (t15 == nil) {
								return []any{
									alHead(xs),
									alHead(c1),
									alHead(c2),
									alHead(c3),
									alHead(c4),
									alHead(c5),
									alHead(c6),
									alHead(c7),
									alHead(t8),
									alHead(t9),
									alHead(t10),
									alHead(t11),
									alHead(t12),
									alHead(t13),
									alHead(t14),
								}
							} else if (alTail(t15) == nil) {
								return []any{
									alHead(xs),
									alHead(c1),
									alHead(c2),
									alHead(c3),
									alHead(c4),
									alHead(c5),
									alHead(c6),
									alHead(c7),
									alHead(t8),
									alHead(t9),
									alHead(t10),
									alHead(t11),
									alHead(t12),
									alHead(t13),
									alHead(t14),
									alHead(t15),
								}
							} else {
								return alApply(vec, xs)
							}
						}
					}
				}
			}
		}
	}
}

// Tail-recursively maps a unary function over a list into an accumulator, preserving order.
func xaAirMapListLoop[A any, B any](f XaAirMapper[A, B], xs []A, acc []B) []B {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaAirMapListLoop(f, alTail(xs), alCons(f(alHead(xs)), acc))
	}
}

// Validates that an S-expression is nil-terminated rather than an improper dotted pair.
func xaAirProperListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return xaAirProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Normalizes a non-empty symbol or string into an AIR identifier string (downcasing strings).
func xaAirIdentStr(x any) any {
	if symbolp(x) {
		s := symbolToString(x)
		if (alLen(s) > 0) {
			return s
		} else {
			return nil
		}
	} else if stringp(x) {
		if (alLen(x) > 0) {
			return stringDowncase(x)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Extracts a valid SSA value identifier, rejecting empty names and the reserved boolean t.
func xaAirValIdentStr(x any) any {
	s := xaAirIdentStr(x)
	if ((s == nil) || alEqual(s, "t")) {
		return nil
	} else {
		return s
	}
}

// Formats a symbol name for canonical AIR printing, bar-escaping nil and t so they round-trip.
func xaAirSymRepr(s any) string {
	if (!stringp(s)) {
		return xaStdFormatSexp(s)
	} else {
		low := stringDowncase(s)
		if (alEqual(low, "nil") || alEqual(low, "t")) {
			return xaStdSymBarEsc(s, 0, alLen(s), []any{"|"})
		} else {
			return xaStdSymRepr(s)
		}
	}
}

// Tests whether an ASCII byte code is a valid hexadecimal digit (0-9, a-f, A-F).
func xaAirHexCharP(c int64) bool {
	return (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102)) || ((c >= 65) && (c <= 70)))
}

// Tail-recursively checks that all remaining characters from the given index are hex digits.
func xaAirHexDigitsLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(xaAirHexCharP(alAt(s, i))) {
		return xaAirHexDigitsLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Recognizes #x... / #X... hexadecimal float bit-pattern immediates of 1 to 16 digits.
func xaAirHexImmP(s string) bool {
	n := alLen(s)
	if ((n < 3) || (n > 18)) {
		return nil
	} else {
		c0 := alAt(s, 0)
		c1 := alAt(s, 1)
		if ((c0 == 35) && ((c1 == 120) || (c1 == 88))) {
			return xaAirHexDigitsLoop(s, 2, n)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Tail-recursively accumulates string tokens separated by single spaces in reverse order.
func xaAirJoinSpLoop(xs XaAirStrList, acc XaAirStrList) string {
	if (xs == nil) {
		return xaJoinRev(acc)
	} else {
		nxt := alTail(xs)
		if (nxt == nil) {
			return xaJoinRev(alCons(alHead(xs), acc))
		} else {
			return xaAirJoinSpLoop(nxt, alCons(" ", alCons(alHead(xs), acc)))
		}
	}
}

// Joins a list of string tokens with single spaces for canonical AIR rendering.
func xaAirJoinSp(xs XaAirStrList) string {
	if (xs == nil) {
		return ""
	} else {
		return xaAirJoinSpLoop(xs, nil)
	}
}

// Module: (list 'air-mod name data funcs attrs)
func xaAirMkMod(name any, data any, funcs any, attrs any) any {
	return []any{alSym("air-mod"), name, data, funcs, attrs}
}

// Extracts the module name string from an air-mod record.
func xaAirModName(m any) any {
	return nth(1, m)
}

// Extracts the list of static data definitions from an air-mod record.
func xaAirModData(m any) any {
	return nth(2, m)
}

// Extracts the list of air-fn function records from an air-mod record.
func xaAirModFuncs(m any) any {
	return nth(3, m)
}

// Extracts the module-level attribute list from an air-mod record.
func xaAirModAttrs(m any) any {
	return nth(3, func() any { if pairp(m) { return alTail(m) }; return nil }())
}

// Function: (list 'air-fn name params rets effects caps blocks valtbl valord blkidx attrs)
func xaAirMkFn(name any, params any, rets any, effects any, caps any, blocks any, valtbl any, valord any, blkidx any, attrs any) any {
	return []any{alSym("air-fn"), name, params, rets, effects, caps, blocks, valtbl, valord, blkidx, attrs}
}

// Extracts the function symbol name from an air-fn record.
func xaAirFnName(f any) any {
	return nth(1, f)
}

// Extracts the parameter specification list from an air-fn record.
func xaAirFnParams(f any) any {
	return nth(2, f)
}

// Extracts the declared return type list from an air-fn record.
func xaAirFnRets(f any) any {
	return nth(3, f)
}

// Extracts the declared effect bitmask from an air-fn record.
func xaAirFnEffects(f any) any {
	return nth(3, func() any { if pairp(f) { return alTail(f) }; return nil }())
}

// Extracts the declared capability bitmask from an air-fn record.
func xaAirFnCaps(f any) any {
	t1 := func() any { if pairp(f) { return alTail(f) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	return nth(3, t2)
}

// Extracts the ordered list of air-blk basic blocks from an air-fn record.
func xaAirFnBlocks(f any) any {
	t1 := func() any { if pairp(f) { return alTail(f) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	t3 := func() any { if pairp(t2) { return alTail(t2) }; return nil }()
	return nth(3, t3)
}

// Extracts the SSA value table mapping names to type and definition metadata.
func xaAirFnValtbl(f any) any {
	t1 := func() any { if pairp(f) { return alTail(f) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	t3 := func() any { if pairp(t2) { return alTail(t2) }; return nil }()
	t4 := func() any { if pairp(t3) { return alTail(t3) }; return nil }()
	return nth(3, t4)
}

// Extracts the canonical definition-order list of SSA value names in a function.
func xaAirFnValord(f any) any {
	t1 := func() any { if pairp(f) { return alTail(f) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	t3 := func() any { if pairp(t2) { return alTail(t2) }; return nil }()
	t4 := func() any { if pairp(t3) { return alTail(t3) }; return nil }()
	t5 := func() any { if pairp(t4) { return alTail(t4) }; return nil }()
	return nth(3, t5)
}

// Extracts the block-name-to-index map used for fast CFG target lookups.
func xaAirFnBlkidx(f any) any {
	t1 := func() any { if pairp(f) { return alTail(f) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	t3 := func() any { if pairp(t2) { return alTail(t2) }; return nil }()
	t4 := func() any { if pairp(t3) { return alTail(t3) }; return nil }()
	t5 := func() any { if pairp(t4) { return alTail(t4) }; return nil }()
	t6 := func() any { if pairp(t5) { return alTail(t5) }; return nil }()
	return nth(3, t6)
}

// Extracts the function-level attribute list from an air-fn record.
func xaAirFnAttrs(f any) any {
	t1 := func() any { if pairp(f) { return alTail(f) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	t3 := func() any { if pairp(t2) { return alTail(t2) }; return nil }()
	t4 := func() any { if pairp(t3) { return alTail(t3) }; return nil }()
	t5 := func() any { if pairp(t4) { return alTail(t4) }; return nil }()
	t6 := func() any { if pairp(t5) { return alTail(t5) }; return nil }()
	t7 := func() any { if pairp(t6) { return alTail(t6) }; return nil }()
	return nth(3, t7)
}

// Block: (list 'air-blk id name params insts term attrs). Share the immutable empty attribute tail.
func xaAirMkBlk(id any, name any, params any, insts any, term any, attrs any) any {
	return alCons(alSym("air-blk"), alCons(id, alCons(name, alCons(params, alCons(insts, alCons(term, func() any { if (attrs == nil) { return []any{nil} }; return []any{attrs} }()))))))
}

// Extracts the numeric block index from an air-blk record.
func xaAirBlkId(b any) any {
	return nth(1, b)
}

// Extracts the label string from an air-blk record.
func xaAirBlkName(b any) any {
	return nth(2, b)
}

// Extracts the block-argument (SSA phi) parameter list from an air-blk record.
func xaAirBlkParams(b any) any {
	return nth(3, b)
}

// Extracts the sequential air-inst instruction list from an air-blk record.
func xaAirBlkInsts(b any) any {
	return nth(3, func() any { if pairp(b) { return alTail(b) }; return nil }())
}

// Extracts the terminating air-term record that ends a basic block.
func xaAirBlkTerm(b any) any {
	t1 := func() any { if pairp(b) { return alTail(b) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	return nth(3, t2)
}

// Extracts the block-level attribute list from an air-blk record.
func xaAirBlkAttrs(b any) any {
	t1 := func() any { if pairp(b) { return alTail(b) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	t3 := func() any { if pairp(t2) { return alTail(t2) }; return nil }()
	return nth(3, t3)
}

// Inst: (list 'air-inst dsts op args facts src attrs). Reuse absent metadata tails.
func xaAirMkInst(dsts any, op any, args any, facts any, src any, attrs any) any {
	tail := func() any {
		if (!(attrs == nil)) {
			return []any{facts, src, attrs}
		} else if (!(src == nil)) {
			return alCons(facts, alCons(src, []any{nil}))
		} else if (!(facts == nil)) {
			return alCons(facts, []any{nil, nil})
		} else {
			return []any{nil, nil, nil}
		}
	}()
	return alCons(alSym("air-inst"), alCons(dsts, alCons(op, alCons(args, tail))))
}

// Extracts the list of (name type) SSA destinations defined by an instruction.
func xaAirInstDsts(ins any) any {
	return nth(1, ins)
}

// Extracts the operation mnemonic string from an air-inst record.
func xaAirInstOp(ins any) any {
	return nth(2, ins)
}

// Extracts the parsed operand list from an air-inst record.
func xaAirInstArgs(ins any) any {
	return nth(3, ins)
}

// Extracts the refinement facts attached to an instruction's result.
func xaAirInstFacts(ins any) any {
	return nth(3, func() any { if pairp(ins) { return alTail(ins) }; return nil }())
}

// Extracts the optional source-location span tag from an air-inst record.
func xaAirInstSrc(ins any) any {
	t1 := func() any { if pairp(ins) { return alTail(ins) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	return nth(3, t2)
}

// Extracts the trailing (key value) attribute alist from an air-inst record.
func xaAirInstAttrs(ins any) any {
	t1 := func() any { if pairp(ins) { return alTail(ins) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	t3 := func() any { if pairp(t2) { return alTail(t2) }; return nil }()
	return nth(3, t3)
}

// Term: (list 'air-term op args src attrs). Reuse absent metadata tails.
func xaAirMkTerm(op any, args any, src any, attrs any) any {
	tail := func() any {
		if (!(attrs == nil)) {
			return []any{src, attrs}
		} else if (!(src == nil)) {
			return alCons(src, []any{nil})
		} else {
			return []any{nil, nil}
		}
	}()
	return alCons(alSym("air-term"), alCons(op, alCons(args, tail)))
}

// Extracts the terminator mnemonic string from an air-term record.
func xaAirTermOp(tm any) any {
	return nth(1, tm)
}

// Extracts the parsed operand and branch-target list from an air-term record.
func xaAirTermArgs(tm any) any {
	return nth(2, tm)
}

// Extracts the optional source-location span tag from an air-term record.
func xaAirTermSrc(tm any) any {
	return nth(3, tm)
}

// Extracts the trailing (key value) attribute alist from an air-term record.
func xaAirTermAttrs(tm any) any {
	return nth(3, func() any { if pairp(tm) { return alTail(tm) }; return nil }())
}

// Maximum object byte size (32 KiB) eligible for young-generation nursery allocation.
func xaAirYoungMax() int64 {
	return 32768
}

// Maps each AIR scalar type name to its byte width (0 for b1, -1 if unknown).
func xaAirScalarTypeBytes(ty string) int64 {
	if alEqual(ty, "val") {
		return 8
	} else if alEqual(ty, "i64") {
		return 8
	} else if alEqual(ty, "f64") {
		return 8
	} else if alEqual(ty, "ptr") {
		return 8
	} else if alEqual(ty, "i32") {
		return 4
	} else if alEqual(ty, "f32") {
		return 4
	} else if alEqual(ty, "i16") {
		return 2
	} else if alEqual(ty, "i8") {
		return 1
	} else if alEqual(ty, "b1") {
		return 0
	} else {
		return -1
	}
}

// Tests whether a scalar type is a valid SIMD vector lane element (i8..i64, f32, f64).
func xaAirVecElemTypeP(ty string) bool {
	return (alEqual(ty, "i64") ||
		alEqual(ty, "i32") ||
		alEqual(ty, "i16") ||
		alEqual(ty, "i8") ||
		alEqual(ty, "f64") ||
		alEqual(ty, "f32"))
}

// Validates that an AIR type is a known scalar or a (vec elem lanes) with 1..65536 lanes.
func xaAirTypeValidP(ty any) bool {
	if stringp(ty) {
		return (xaAirScalarTypeBytes(ty) >= 0)
	} else if (pairp(ty) &&
		alEqual(alHead(ty), alSym("vec")) &&
		pairp(alTail(ty)) &&
		pairp(alTail(alTail(ty))) &&
		(alTail(alTail(alTail(ty))) == nil)) {
		elem := nth(1, ty)
		lanes := nth(2, ty)
		return (stringp(elem) &&
			alTruthy(xaAirVecElemTypeP(elem)) &&
			numberp(lanes) &&
			(lanes >= 1) &&
			(lanes <= 65536))
	} else {
		return nil
	}
}

// Checks structural equality between two normalized AIR scalar or vector types.
func xaAirTypeEqP(t1 any, t2 any) bool {
	if (stringp(t1) && stringp(t2)) {
		return alEqual(t1, t2)
	} else if (pairp(t1) &&
		pairp(t2) &&
		alEqual(alHead(t1), alSym("vec")) &&
		alEqual(alHead(t2), alSym("vec"))) {
		return (alEqual(nth(1, t1), nth(1, t2)) && alEqual(nth(2, t1), nth(2, t2)))
	} else {
		return nil
	}
}

// Computes the total storage size in bytes for a scalar or SIMD vector AIR type.
func xaAirTypeBytes(ty any) int64 {
	if stringp(ty) {
		b := xaAirScalarTypeBytes(ty)
		if (b >= 0) {
			return b
		} else {
			return 0
		}
	} else if (pairp(ty) &&
		alEqual(alHead(ty), alSym("vec")) &&
		pairp(alTail(ty)) &&
		pairp(alTail(alTail(ty))) &&
		(alTail(alTail(alTail(ty))) == nil)) {
		eb := func() any { if stringp(nth(1, ty)) { return xaAirScalarTypeBytes(nth(1, ty)) }; return -1 }()
		lanes := nth(2, ty)
		if ((eb > 0) && numberp(lanes) && (lanes >= 1) && (lanes <= 65536)) {
			return (eb * lanes)
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Maps a canonical AIR effect name (read..noreturn) to its single-bit mask value.
func xaAirEffBit(name string) int64 {
	if alEqual(name, "read") {
		return 1
	} else if alEqual(name, "write") {
		return 2
	} else if alEqual(name, "alloc") {
		return 4
	} else if alEqual(name, "move") {
		return 8
	} else if alEqual(name, "hp") {
		return 16
	} else if alEqual(name, "trap") {
		return 32
	} else if alEqual(name, "div") {
		return 64
	} else if alEqual(name, "sync") {
		return 128
	} else if alEqual(name, "noreturn") {
		return 256
	} else {
		return 0
	}
}

// Decodes a 9-bit effect bitmask into its canonical ordered list of effect names.
func xaAirEffNames(mask any) XaAirStrList {
	if ((!numberp(mask)) || (mask < 0) || (mask > 511)) {
		return nil
	} else {
		e8 := func() any { if (!(alEqual((mask & 256), 0))) { return []any{"noreturn"} }; return nil }()
		e7 := func() any { if (!(alEqual((mask & 128), 0))) { return alCons("sync", e8) }; return e8 }()
		e6 := func() any { if (!(alEqual((mask & 64), 0))) { return alCons("div", e7) }; return e7 }()
		e5 := func() any { if (!(alEqual((mask & 32), 0))) { return alCons("trap", e6) }; return e6 }()
		e4 := func() any { if (!(alEqual((mask & 16), 0))) { return alCons("hp", e5) }; return e5 }()
		e3 := func() any { if (!(alEqual((mask & 8), 0))) { return alCons("move", e4) }; return e4 }()
		e2 := func() any { if (!(alEqual((mask & 4), 0))) { return alCons("alloc", e3) }; return e3 }()
		e1 := func() any { if (!(alEqual((mask & 2), 0))) { return alCons("write", e2) }; return e2 }()
		if (!(alEqual((mask & 1), 0))) {
			return alCons("read", e1)
		} else {
			return e1
		}
	}
}

// Maps a capability name (io, fs-ro, fs-rw, fs, net, ..., ffi) to its bitmask value.
func xaAirCapBit(name string) int64 {
	if alEqual(name, "io") {
		return 1
	} else if alEqual(name, "fs-ro") {
		return 2
	} else if alEqual(name, "fs-rw") {
		return 4
	} else if alEqual(name, "fs") {
		return 6
	} else if alEqual(name, "net") {
		return 8
	} else if alEqual(name, "exec") {
		return 16
	} else if alEqual(name, "actors") {
		return 32
	} else if alEqual(name, "jit") {
		return 64
	} else if alEqual(name, "try") {
		return 128
	} else if alEqual(name, "dyn") {
		return 256
	} else if alEqual(name, "ffi") {
		return 512
	} else if alEqual(name, "io+ffi") {
		return 513
	} else if alEqual(name, "io+fs-ro") {
		return 3
	} else if alEqual(name, "io+fs-rw") {
		return 5
	} else {
		return 0
	}
}

// Decodes a 10-bit capability bitmask (0..1023) into its canonical ordered list of capability names.
func xaAirCapNames(mask any) XaAirStrList {
	if ((!numberp(mask)) || (mask < 0) || (mask > 1023)) {
		return nil
	} else {
		c9 := func() any { if (!(alEqual((mask & 512), 0))) { return []any{"ffi"} }; return nil }()
		c8 := func() any { if (!(alEqual((mask & 256), 0))) { return alCons("dyn", c9) }; return c9 }()
		c7 := func() any { if (!(alEqual((mask & 128), 0))) { return alCons("try", c8) }; return c8 }()
		c6 := func() any { if (!(alEqual((mask & 64), 0))) { return alCons("jit", c7) }; return c7 }()
		c5 := func() any { if (!(alEqual((mask & 32), 0))) { return alCons("actors", c6) }; return c6 }()
		c4 := func() any { if (!(alEqual((mask & 16), 0))) { return alCons("exec", c5) }; return c5 }()
		c3 := func() any { if (!(alEqual((mask & 8), 0))) { return alCons("net", c4) }; return c4 }()
		c2 := func() any { if (!(alEqual((mask & 4), 0))) { return alCons("fs-rw", c3) }; return c3 }()
		c1 := func() any { if (!(alEqual((mask & 2), 0))) { return alCons("fs-ro", c2) }; return c2 }()
		if (!(alEqual((mask & 1), 0))) {
			return alCons("io", c1)
		} else {
			return c1
		}
	}
}

// Checks whether required capabilities are permitted, treating fs-rw as implying fs-ro.
func xaAirCapAllowedP(req any, allowed any) bool {
	if ((!numberp(req)) ||
		(!numberp(allowed)) ||
		(req < 0) ||
		(req > 1023) ||
		(allowed < 0) ||
		(allowed > 1023)) {
		return nil
	} else {
		eff := func() any { if (!(alEqual((allowed & 4), 0))) { return (allowed | 2) }; return allowed }()
		return alEqual((req & eff), req)
	}
}

// Named target capability-deny bitmasks derived directly from canonical capability bits (io=1..ffi=512).
func xaTgtCapDenyIos() AlInt {
	return (xaAirCapBit("exec") | xaAirCapBit("jit"))
}

// Return the Windows x64 denied capability bitmask (!jit until W^X JIT support is added).
func xaTgtCapDenyWin64() AlInt {
	return xaAirCapBit("jit")
}

// Return the Android NDK denied capability bitmask (!exec | !jit): app sandboxes forbid exec and W^X JIT pages, while
// actors run on Bionic pthreads (stock OS-thread actors and the --acr epoll green-actor runtime).
func xaTgtCapDenyAndroid() AlInt {
	return (xaAirCapBit("exec") | xaAirCapBit("jit"))
}

// Reject capabilities without a runtime implementation on browser wasm32.
func xaTgtCapDenyWasmUnknown() AlInt {
	return (xaAirCapBit("try") | (xaAirCapBit("fs-ro") | (xaAirCapBit("fs-rw") | (xaAirCapBit("net") | (xaAirCapBit("exec") | (xaAirCapBit("actors") | xaAirCapBit("jit")))))))
}

// WASI implements stdio and clocks but not filesystem access or xa-try, so use the same deny mask.
func xaTgtCapDenyWasmWasi() AlInt {
	return xaTgtCapDenyWasmUnknown()
}

// Lookup canonical target descriptor (name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain) or nil.
func xaTgtLookup(rawName any) any {
	if (!stringp(rawName)) {
		return nil
	} else {
		s := stringDowncase(rawName)
		if (alEqual(s, "x86-64-linux") || alEqual(s, "x86_64-linux") || alEqual(s, "x86-64")) {
			return []any{
				"x86-64-linux",
				"x86-64",
				"linux",
				"elf64",
				"",
				0,
				0,
				[]any{"x86-64-linux", "linux-glibc", "linux", "linux-kernel", "x86-64", "portable"},
			}
		} else if (alEqual(s, "aarch64-linux") || alEqual(s, "arm64-linux") || alEqual(s, "aarch64")) {
			return []any{
				"aarch64-linux",
				"aarch64",
				"linux",
				"elf64",
				"",
				0,
				0,
				[]any{"aarch64-linux", "linux-glibc", "linux", "linux-kernel", "aarch64", "portable"},
			}
		} else if (alEqual(s, "aarch64-apple-darwin") ||
			alEqual(s, "arm64-apple-darwin") ||
			alEqual(s, "arm64-macos")) {
			return []any{
				"aarch64-apple-darwin",
				"aarch64",
				"darwin",
				"macho64",
				"_",
				1,
				0,
				[]any{"aarch64-apple-darwin", "darwin", "apple", "aarch64", "portable"},
			}
		} else if (alEqual(s, "aarch64-apple-ios") || alEqual(s, "arm64-ios")) {
			return []any{
				"aarch64-apple-ios",
				"aarch64",
				"ios",
				"macho64",
				"_",
				2,
				xaTgtCapDenyIos(),
				[]any{"aarch64-apple-ios", "ios", "apple", "aarch64", "portable"},
			}
		} else if (alEqual(s, "aarch64-apple-ios-sim") || alEqual(s, "arm64-ios-sim")) {
			return []any{
				"aarch64-apple-ios-sim",
				"aarch64",
				"ios-sim",
				"macho64",
				"_",
				7,
				xaTgtCapDenyIos(),
				[]any{"aarch64-apple-ios-sim", "ios-sim", "ios", "apple", "aarch64", "portable"},
			}
		} else if (alEqual(s, "aarch64-linux-android") ||
			alEqual(s, "arm64-android") ||
			alEqual(s, "android-arm64")) {
			return []any{
				"aarch64-linux-android",
				"aarch64",
				"android",
				"elf64",
				"",
				0,
				xaTgtCapDenyAndroid(),
				[]any{"aarch64-linux-android", "android", "linux-kernel", "aarch64", "portable"},
			}
		} else if (alEqual(s, "x86-64-linux-android") ||
			alEqual(s, "x86_64-linux-android") ||
			alEqual(s, "android-x64")) {
			return []any{
				"x86-64-linux-android",
				"x86-64",
				"android",
				"elf64",
				"",
				0,
				xaTgtCapDenyAndroid(),
				[]any{"x86-64-linux-android", "android", "linux-kernel", "x86-64", "portable"},
			}
		} else if (alEqual(s, "x86-64-pc-windows-msvc") ||
			alEqual(s, "x86_64-pc-windows-msvc") ||
			alEqual(s, "x86-64-windows") ||
			alEqual(s, "win64")) {
			return []any{
				"x86-64-pc-windows-msvc",
				"x86-64",
				"windows",
				"coff64",
				"",
				0,
				xaTgtCapDenyWin64(),
				[]any{"x86-64-pc-windows-msvc", "windows", "x86-64", "portable"},
			}
		} else if (alEqual(s, "wasm32-unknown-unknown") || alEqual(s, "wasm32") || alEqual(s, "wasm32-web")) {
			return []any{
				"wasm32-unknown-unknown",
				"wasm32",
				"wasm",
				"wasm32",
				"",
				0,
				xaTgtCapDenyWasmUnknown(),
				[]any{"wasm32-unknown-unknown", "wasm32", "portable"},
			}
		} else if (alEqual(s, "wasm32-wasi") || alEqual(s, "wasm32-wasip1")) {
			return []any{
				"wasm32-wasi",
				"wasm32",
				"wasi",
				"wasm32",
				"",
				0,
				xaTgtCapDenyWasmWasi(),
				[]any{"wasm32-wasi", "wasi", "wasm32", "portable"},
			}
		} else {
			return nil
		}
	}
}

// Return the canonical triple name string of a target descriptor.
func xaTgtName(td any) any {
	return nth(0, td)
}

// Return the ISA string ("x86-64", "aarch64", or "wasm32") of a target descriptor.
func xaTgtIsa(td any) any {
	return nth(1, td)
}

// Return the OS string ("linux", "darwin", "ios", "ios-sim", "android", "windows", "wasm", or "wasi").
func xaTgtOs(td any) any {
	return nth(2, td)
}

// Return the object format string ("elf64", "macho64", "coff64", or "wasm32") of a target descriptor.
func xaTgtObjFmt(td any) any {
	return nth(3, td)
}

// Return the C symbol prefix string ("" on Linux/Android/Win64/Wasm32, "_" on Apple).
func xaTgtSymPfx(td any) any {
	return nth(4, td)
}

// Return the Mach-O LC_BUILD_VERSION platform ID (0 non-Apple, 1 macOS, 2 iOS, 7 iOS-sim).
func xaTgtMachoPlat(td any) any {
	return nth(5, td)
}

// Return the bitmask of capabilities denied at compile time on this target.
func xaTgtCapsDeny(td any) any {
	return nth(6, td)
}

// Return the ordered (impl ...) fallback key chain for this target descriptor.
func xaTgtImplChain(td any) any {
	return nth(7, td)
}

// Return true when target descriptor represents any Apple OS (macOS, iOS, or iOS Simulator).
func xaTgtAppleP(td any) any {
	return alEqual(nth(3, td), "macho64")
}

// Return true when target descriptor represents macOS (aarch64-apple-darwin).
func xaTgtDarwinP(td any) any {
	return alEqual(nth(2, td), "darwin")
}

// Return true when target descriptor represents iOS device or iOS Simulator.
func xaTgtIosP(td any) any {
	return (alEqual(nth(2, td), "ios") || alEqual(nth(2, td), "ios-sim"))
}

// Return true when target descriptor represents pure GNU/static Linux (x86-64 or AArch64).
func xaTgtLinuxP(td any) any {
	return alEqual(nth(2, td), "linux")
}

// Return true when target descriptor represents Android NDK (aarch64 or x86-64).
func xaTgtAndroidP(td any) any {
	return alEqual(nth(2, td), "android")
}

// Return true when target descriptor uses the Linux kernel ABI (Linux or Android).
func xaTgtLinuxKernelP(td any) any {
	return alOr(xaTgtLinuxP(td), func() any { return xaTgtAndroidP(td) })
}

// Return true when target descriptor represents Windows x64.
func xaTgtWindowsP(td any) any {
	return alEqual(nth(2, td), "windows")
}

// Return true when target descriptor uses the Windows x64 ABI.
func xaTgtWin64AbiP(td any) any {
	return alAnd(xaTgtX64P(td), func() any { return xaTgtWindowsP(td) })
}

// Return true when x86-64 target pins r15 as TC instead of gs: (Windows x64 and x86-64 Android).
func xaTgtTcR15P(td any) any {
	return alOr(
		xaTgtWin64AbiP(td),
		func() any {
			return alAnd(xaTgtX64P(td), func() any { return xaTgtAndroidP(td) })
		},
	)
}

// Return true when target descriptor uses the WebAssembly 32-bit ISA.
func xaTgtWasmP(td any) any {
	return alEqual(nth(1, td), "wasm32")
}

// Return true when target descriptor represents WASI Preview 1 (wasm32-wasi).
func xaTgtWasiP(td any) any {
	return alEqual(nth(2, td), "wasi")
}

// Return true when target descriptor emits ELF64 relocatable objects.
func xaTgtElfP(td any) any {
	return alEqual(nth(3, td), "elf64")
}

// Return true when target descriptor emits PE/COFF x86-64 relocatable objects.
func xaTgtCoffP(td any) any {
	return alEqual(nth(3, td), "coff64")
}

// Return true when target descriptor uses the x86-64 ISA.
func xaTgtX64P(td any) any {
	return alEqual(nth(1, td), "x86-64")
}

// Return true when target descriptor uses the AArch64 ISA.
func xaTgtA64P(td any) any {
	return alEqual(nth(1, td), "aarch64")
}

// Validates that a trap reason name belongs to the fixed set of AIR runtime traps.
func xaAirTrapValidP(name string) bool {
	return (alEqual(name, "type") ||
		alEqual(name, "pair") ||
		alEqual(name, "int") ||
		alEqual(name, "i64") ||
		alEqual(name, "bounds") ||
		alEqual(name, "div0") ||
		alEqual(name, "arity") ||
		alEqual(name, "overflow") ||
		alEqual(name, "cap") ||
		alEqual(name, "stack") ||
		alEqual(name, "fuel") ||
		alEqual(name, "oom") ||
		alEqual(name, "user"))
}

// Validates that an atomic memory ordering is one of rlx, acq, rel, acqrel, or sc.
func xaAirOrdValidP(name any) bool {
	return (alEqual(name, "rlx") ||
		alEqual(name, "acq") ||
		alEqual(name, "rel") ||
		alEqual(name, "acqrel") ||
		alEqual(name, "sc"))
}

// Returns (list kind-num tag min-off max-off var-size-p) or nil
func xaAirKindInfoLo(name any) any {
	if alEqual(name, "bigint") {
		return []any{48, 6, -6, -1, true}
	} else if alEqual(name, "cell") {
		return []any{40, 5, -5, 3, nil}
	} else if alEqual(name, "closure") {
		return []any{32, 4, -4, -1, true}
	} else if alEqual(name, "f32-vec") {
		return []any{88, 5, -5, -1, true}
	} else if alEqual(name, "f64") {
		return []any{216, 5, -5, 3, nil}
	} else if alEqual(name, "f64-vec") {
		return []any{56, 5, -5, -1, true}
	} else if alEqual(name, "future") {
		return []any{176, 5, -5, 11, nil}
	} else if alEqual(name, "hnode") {
		return []any{232, 5, -5, -1, true}
	} else if alEqual(name, "i32-vec") {
		return []any{184, 5, -5, -1, true}
	} else if alEqual(name, "i64-vec") {
		return []any{136, 5, -5, -1, true}
	} else if alEqual(name, "map") {
		return []any{168, 5, -5, 11, nil}
	} else {
		return nil
	}
}

// Upper lookup partition (pair..vec) mapping heap header kinds to (kind-num tag min-off max-off var-size-p).
func xaAirKindInfoHi(name any) any {
	if alEqual(name, "pair") {
		return []any{8, 1, -1, 15, nil}
	} else if alEqual(name, "pid") {
		return []any{72, 5, -5, 3, nil}
	} else if alEqual(name, "raw-f64-struct") {
		return []any{120, 5, -5, -1, true}
	} else if alEqual(name, "raw-i64-struct") {
		return []any{152, 5, -5, -1, true}
	} else if alEqual(name, "slice") {
		return []any{200, 5, -5, 19, nil}
	} else if alEqual(name, "strbuf") {
		return []any{208, 5, -5, -1, true}
	} else if alEqual(name, "string") {
		return []any{16, 2, -2, -1, true}
	} else if alEqual(name, "symbol") {
		return []any{24, 3, -3, 21, nil}
	} else if alEqual(name, "u8-vec") {
		return []any{248, 5, -5, -1, true}
	} else if alEqual(name, "vec") {
		return []any{104, 5, -5, -1, true}
	} else {
		return nil
	}
}

// Dispatches heap object header kind metadata lookup across the split alphabetical tables.
func xaAirKindInfo(name any) any {
	if ((!stringp(name)) || (alLen(name) == 0)) {
		return nil
	} else if (alAt(name, 0) < 112) {
		return xaAirKindInfoLo(name)
	} else {
		return xaAirKindInfoHi(name)
	}
}

// Returns (list off scanned-p) or nil
func xaAirTcSlotInfoLo(name any) any {
	if alEqual(name, "arena-base") {
		return []any{65488, nil}
	} else if alEqual(name, "arena-depth") {
		return []any{65496, nil}
	} else if alEqual(name, "arena-stack") {
		return []any{63424, nil}
	} else if alEqual(name, "base") {
		return []any{0, nil}
	} else if alEqual(name, "caps-mask") {
		return []any{496, nil}
	} else if alEqual(name, "catch-records") {
		return []any{8704, nil}
	} else if alEqual(name, "catch-top") {
		return []any{208, nil}
	} else if alEqual(name, "efw") {
		return []any{66560, nil}
	} else if alEqual(name, "equal-depth") {
		return []any{440, nil}
	} else if alEqual(name, "errbuf") {
		return []any{65536, nil}
	} else if alEqual(name, "extra-argc") {
		return []any{200, nil}
	} else if alEqual(name, "extra-args") {
		return []any{512, true}
	} else if alEqual(name, "ffi-cleanup-top") {
		return []any{70064, nil}
	} else if alEqual(name, "ffi-depth") {
		return []any{70040, nil}
	} else if alEqual(name, "ffi-host-gs") {
		return []any{70032, nil}
	} else if alEqual(name, "ffi-last-err") {
		return []any{70048, nil}
	} else if alEqual(name, "ffi-saved-fp") {
		return []any{70056, nil}
	} else if alEqual(name, "ffi-saved-hl") {
		return []any{70024, nil}
	} else if alEqual(name, "ffi-saved-hp") {
		return []any{70016, nil}
	} else if alEqual(name, "ffi-tramp-prev") {
		return []any{70072, nil}
	} else if alEqual(name, "fmt-depth") {
		return []any{448, nil}
	} else if alEqual(name, "gc-bytes-alloc") {
		return []any{160, nil}
	} else if alEqual(name, "gc-bytes-live") {
		return []any{168, nil}
	} else if alEqual(name, "gc-major-cnt") {
		return []any{152, nil}
	} else if alEqual(name, "gc-minor-cnt") {
		return []any{144, nil}
	} else {
		return nil
	}
}

// Middle lookup partition (is-major..old-start) mapping TC slot names to (offset scanned-p).
func xaAirTcSlotInfoMid(name any) any {
	if alEqual(name, "is-major") {
		return []any{96, nil}
	} else if alEqual(name, "jit-chain") {
		return []any{400, true}
	} else if alEqual(name, "jit-roots") {
		return []any{280, true}
	} else if alEqual(name, "mv-count") {
		return []any{216, nil}
	} else if alEqual(name, "mv-marker") {
		return []any{224, nil}
	} else if alEqual(name, "mv-roots") {
		return []any{232, true}
	} else if alEqual(name, "non-main") {
		return []any{272, nil}
	} else if alEqual(name, "nursery-end") {
		return []any{24, nil}
	} else if alEqual(name, "nursery-size") {
		return []any{32, nil}
	} else if alEqual(name, "nursery-start") {
		return []any{16, nil}
	} else if alEqual(name, "old-alt-end") {
		return []any{72, nil}
	} else if alEqual(name, "old-alt-start") {
		return []any{64, nil}
	} else if alEqual(name, "old-bump") {
		return []any{56, nil}
	} else if alEqual(name, "old-end") {
		return []any{48, nil}
	} else if alEqual(name, "old-start") {
		return []any{40, nil}
	} else {
		return nil
	}
}

// Upper lookup partition (remset-buf..weak-sym-head) mapping TC slot names to (offset scanned-p).
func xaAirTcSlotInfoHi(name any) any {
	if alEqual(name, "remset-buf") {
		return []any{120, nil}
	} else if alEqual(name, "remset-cap") {
		return []any{136, nil}
	} else if alEqual(name, "remset-count") {
		return []any{128, nil}
	} else if alEqual(name, "root-stash") {
		return []any{65480, true}
	} else if alEqual(name, "sandbox") {
		return []any{320, nil}
	} else if alEqual(name, "sb-stack-limit") {
		return []any{65472, nil}
	} else if alEqual(name, "semi-size") {
		return []any{80, nil}
	} else if alEqual(name, "stack-limit") {
		return []any{504, nil}
	} else if alEqual(name, "thread-kind") {
		return []any{8, nil}
	} else if alEqual(name, "weak-sym-dirty") {
		return []any{112, nil}
	} else if alEqual(name, "weak-sym-head") {
		return []any{104, nil}
	} else {
		return nil
	}
}

// Dispatches thread-context (TC) slot metadata lookup by first character across three partitions.
func xaAirTcSlotInfo(name any) any {
	if ((!stringp(name)) || (alLen(name) == 0)) {
		return nil
	} else {
		c0 := alAt(name, 0)
		if (c0 < 105) {
			return xaAirTcSlotInfoLo(name)
		} else if (c0 < 114) {
			return xaAirTcSlotInfoMid(name)
		} else {
			return xaAirTcSlotInfoHi(name)
		}
	}
}

// Identifies the small set of TC slots accessible to non-privileged AIR code (extra-args and mv slots).
func xaAirTcSlotPublicP(slot any) any {
	return (alEqual(slot, "extra-args") ||
		alEqual(slot, "mv-roots") ||
		alEqual(slot, "extra-argc") ||
		alEqual(slot, "mv-count") ||
		alEqual(slot, "mv-marker"))
}

// Returns the 64-bit word count of a named TC slot for bounds-checking indexed TC accesses.
func xaAirTcSlotQwords(slot any) any {
	if alEqual(slot, "mv-roots") {
		return 4
	} else if alEqual(slot, "extra-args") {
		return 1024
	} else if alEqual(slot, "jit-roots") {
		return 2
	} else if alEqual(slot, "sandbox") {
		return 10
	} else if alEqual(slot, "catch-records") {
		return 6836
	} else if alEqual(slot, "arena-stack") {
		return 256
	} else if alEqual(slot, "errbuf") {
		return 128
	} else if alEqual(slot, "efw") {
		return 8
	} else if (!(xaAirTcSlotInfo(slot) == nil)) {
		return 1
	} else {
		return 0
	}
}

// Validates an atomic or structured AIR refinement fact (fix, kind, tag, range, len-of, etc.).
func xaAirFactValidP(f any) any {
	if stringp(f) {
		return (alEqual(f, "fix") ||
			alEqual(f, "nonzero") ||
			alEqual(f, "immutable") ||
			alEqual(f, "unique") ||
			alEqual(f, "young") ||
			alEqual(f, "noescape"))
	} else if (pairp(f) && alTruthy(xaAirProperListP(f))) {
		hd := alHead(f)
		n := xaListLen(f)
		if (alEqual(hd, "kind") && alEqual(n, 2)) {
			return (stringp(nth(1, f)) && (!(xaAirKindInfo(nth(1, f)) == nil)))
		} else if (alEqual(hd, "tag") && alEqual(n, 2)) {
			tg := nth(1, f)
			return (numberp(tg) && (tg >= 0) && (tg <= 7))
		} else if (alEqual(hd, "range") && alEqual(n, 3)) {
			lo := nth(1, f)
			hi := nth(2, f)
			return (numberp(lo) && numberp(hi) && (lo <= hi))
		} else if (alEqual(hd, "len-of") && alEqual(n, 2)) {
			return (stringp(nth(1, f)) && (alLen(nth(1, f)) > 0))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Tests whether a valid AIR fact is dynamically checkable at runtime vs. static ownership metadata.
func xaAirFactDynP(f any) any {
	if (!alTruthy(xaAirFactValidP(f))) {
		return nil
	} else if stringp(f) {
		return (alEqual(f, "fix") || alEqual(f, "nonzero"))
	} else {
		return true
	}
}

// Operation metadata table for AIR-H fixnum arithmetic, bitwise, and comparison ops (h.fx.*).
func xaAirOpInfoHFx(op any) any {
	if alEqual(op, "h.fx.add") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.sub") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.mul") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.div") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.mod") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.and") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.or") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.xor") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.shl") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.shr") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.eq") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.lt") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.le") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.gt") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.fx.ge") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else {
		return nil
	}
}

// Operation metadata table for AIR-H h.c* ops (constants, checks, pairs, closures, catches, cases).
func xaAirOpInfoHC(op any) any {
	if alEqual(op, "h.const") {
		return []any{"h", "op", 1, 1, 0, 0}
	} else if alEqual(op, "h.check") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.cons") {
		return []any{"h", "op", 2, 2, 28, 17}
	} else if alEqual(op, "h.car") {
		return []any{"h", "op", 1, 1, 33, 16}
	} else if alEqual(op, "h.cdr") {
		return []any{"h", "op", 1, 1, 33, 16}
	} else if alEqual(op, "h.clo.new") {
		return []any{"h", "op", 1, -1, 28, 17}
	} else if alEqual(op, "h.catch.enter") {
		return []any{"h", "op", 1, 1, 56, 128}
	} else if alEqual(op, "h.catch.exit") {
		return []any{"h", "op", 0, -1, 24, 273}
	} else if alEqual(op, "h.catch-ret") {
		return []any{"h", "term", 0, -1, 280, 17}
	} else if alEqual(op, "h.case") {
		return []any{"h", "op", 2, -1, 32, 0}
	} else {
		return nil
	}
}

// Operation metadata table for AIR-H h.a*..h.m* ops (generic arithmetic, arenas, f64 box, maps, mv-call).
func xaAirOpInfoHAm(op any) any {
	if alEqual(op, "h.add") {
		return []any{"h", "op", 2, 2, 60, 17}
	} else if alEqual(op, "h.arena.enter") {
		return []any{"h", "op", 0, 0, 48, 32}
	} else if alEqual(op, "h.arena.exit") {
		return []any{"h", "op", 1, -1, 60, 65}
	} else if alEqual(op, "h.div") {
		return []any{"h", "op", 2, 2, 60, 17}
	} else if alEqual(op, "h.eq") {
		return []any{"h", "op", 2, 2, 0, 0}
	} else if alEqual(op, "h.equal") {
		return []any{"h", "op", 2, 2, 1, 16}
	} else if alEqual(op, "h.f64.box") {
		return []any{"h", "op", 1, 1, 28, 17}
	} else if alEqual(op, "h.f64.unbox") {
		return []any{"h", "op", 1, 1, 32, 0}
	} else if alEqual(op, "h.fuel") {
		return []any{"h", "op", 0, 1, 32, 16}
	} else if alEqual(op, "h.ge") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.gt") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.is") {
		return []any{"h", "op", 2, 2, 0, 0}
	} else if alEqual(op, "h.le") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.lt") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.mul") {
		return []any{"h", "op", 2, 2, 60, 17}
	} else if alEqual(op, "h.mod") {
		return []any{"h", "op", 2, 2, 60, 17}
	} else if alEqual(op, "h.map.get") {
		return []any{"h", "op", 2, 2, 33, 16}
	} else if alEqual(op, "h.map.put") {
		return []any{"h", "op", 3, 3, 60, 17}
	} else if alEqual(op, "h.map.put.reuse") {
		return []any{"h", "op", 3, 3, 62, 19}
	} else if alEqual(op, "h.mv.call") {
		return []any{"h", "op", 1, -1, 127, 17}
	} else {
		return nil
	}
}

// Operation metadata table for AIR-H h.n*..h.z* ops (predicates, refinement, strings, structs, vectors).
func xaAirOpInfoHNz(op any) any {
	if alEqual(op, "h.null?") {
		return []any{"h", "op", 1, 1, 0, 0}
	} else if alEqual(op, "h.num.eq") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.ne") {
		return []any{"h", "op", 2, 2, 0, 0}
	} else if alEqual(op, "h.refine") {
		return []any{"h", "op", 2, 2, 0, 4}
	} else if alEqual(op, "h.rev.reuse") {
		return []any{"h", "op", 1, 2, 62, 19}
	} else if alEqual(op, "h.sub") {
		return []any{"h", "op", 2, 2, 60, 17}
	} else if alEqual(op, "h.str.len") {
		return []any{"h", "op", 1, 1, 32, 0}
	} else if alEqual(op, "h.str.byte") {
		return []any{"h", "op", 2, 2, 32, 0}
	} else if alEqual(op, "h.str.cat") {
		return []any{"h", "op", 2, -1, 60, 17}
	} else if alEqual(op, "h.struct.new") {
		return []any{"h", "op", 1, -1, 60, 17}
	} else if alEqual(op, "h.struct.get") {
		return []any{"h", "op", 2, 3, 32, 0}
	} else if alEqual(op, "h.vec.new") {
		return []any{"h", "op", 0, -1, 60, 17}
	} else if alEqual(op, "h.vec.ref") {
		return []any{"h", "op", 2, 2, 33, 16}
	} else if alEqual(op, "h.vec.len") {
		return []any{"h", "op", 1, 1, 32, 0}
	} else if alEqual(op, "h.vec.set") {
		return []any{"h", "op", 3, 3, 60, 17}
	} else if alEqual(op, "h.vec.set.reuse") {
		return []any{"h", "op", 3, 3, 62, 19}
	} else {
		return nil
	}
}

// Dispatches AIR-H operation descriptor lookup by prefix character to keep Stage-0 cond chains shallow.
func xaAirOpInfoH(op any) any {
	if ((alLen(op) < 3) || (!(alAt(op, 1) == 46))) {
		return nil
	} else {
		c2 := alAt(op, 2)
		if (c2 == 99) {
			return xaAirOpInfoHC(op)
		} else if (c2 == 102) {
			if ((alLen(op) >= 4) && (alAt(op, 3) == 120)) {
				return xaAirOpInfoHFx(op)
			} else {
				return xaAirOpInfoHAm(op)
			}
		} else if (c2 <= 109) {
			return xaAirOpInfoHAm(op)
		} else {
			return xaAirOpInfoHNz(op)
		}
	}
}

// Operation metadata table for AIR-L l.a*..l.e* ops (integer arithmetic, alloc, bitcasts, CAS, casts).
func xaAirOpInfoLAe(op any) any {
	if alEqual(op, "l.add") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.add.ovf") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.add.c") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.and") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.alloc") {
		return []any{"l", "op", 2, 2, 28, 17}
	} else if alEqual(op, "l.alloc.fill") {
		return []any{"l", "op", 3, 3, 28, 17}
	} else if alEqual(op, "l.addr") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.alloca") {
		return []any{"l", "op", 1, 1, 0, 1024}
	} else if alEqual(op, "l.bitcast") {
		return []any{"l", "op", 1, 2, 0, 0}
	} else if alEqual(op, "l.bswap") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.cas") {
		return []any{"l", "op", 5, 5, 131, 24}
	} else if alEqual(op, "l.clz") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.ctz") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.cycles") {
		return []any{"l", "op", 0, 0, 129, 528}
	} else if alEqual(op, "l.clo.self") {
		return []any{"l", "op", 0, 0, 0, 0}
	} else if alEqual(op, "l.cpu.has") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.cvt.i64.f64") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.cvt.f64.i64") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.cvt.f32.f64") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.cvt.f64.f32") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.eq") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else {
		return nil
	}
}

// Operation metadata table for AIR-L l.f*..l.l* ops (floats, fences, heap/frame pointers, loads).
func xaAirOpInfoLFl(op any) any {
	if alEqual(op, "l.fadd") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.fsub") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.fmul") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.fdiv") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.fsqrt") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.fma") {
		return []any{"l", "op", 3, 3, 0, 0}
	} else if alEqual(op, "l.fcmp") {
		return []any{"l", "op", 2, 3, 0, 0}
	} else if alEqual(op, "l.fence") {
		return []any{"l", "op", 0, 1, 128, 24}
	} else if alEqual(op, "l.fp.get") {
		return []any{"l", "op", 0, 0, 1, 1040}
	} else if alEqual(op, "l.fix.word") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.ge") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.gt") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.hp.get") {
		return []any{"l", "op", 0, 0, 1, 1040}
	} else if alEqual(op, "l.hp.set") {
		return []any{"l", "op", 1, 1, 16, 1040}
	} else if alEqual(op, "l.hl.get") {
		return []any{"l", "op", 0, 0, 1, 1040}
	} else if alEqual(op, "l.hl.set") {
		return []any{"l", "op", 1, 1, 16, 1040}
	} else if alEqual(op, "l.i64.to.ptr") {
		return []any{"l", "op", 1, 1, 0, 1024}
	} else if alEqual(op, "l.icache.flush") {
		return []any{"l", "op", 2, 2, 128, 1024}
	} else if alEqual(op, "l.le") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.lt") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.load") {
		return []any{"l", "op", 3, 3, 1, 16}
	} else if alEqual(op, "l.load.imm") {
		return []any{"l", "op", 3, 3, 0, 0}
	} else if alEqual(op, "l.load.vol") {
		return []any{"l", "op", 3, 3, 129, 528}
	} else if alEqual(op, "l.loadx") {
		return []any{"l", "op", 4, 5, 1, 16}
	} else if alEqual(op, "l.load.acq") {
		return []any{"l", "op", 3, 3, 129, 24}
	} else if alEqual(op, "l.load.sc") {
		return []any{"l", "op", 3, 3, 129, 24}
	} else {
		return nil
	}
}

// Operation metadata table for AIR-L l.m*..l.p* ops (memcpy/memset, multiply, bitwise, raw pointer math).
func xaAirOpInfoLMp(op any) any {
	if alEqual(op, "l.memcpy") {
		return []any{"l", "op", 3, 3, 3, 16}
	} else if alEqual(op, "l.memset") {
		return []any{"l", "op", 3, 3, 2, 16}
	} else if alEqual(op, "l.mul") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.mul.ovf") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.mulh") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.ne") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.neg") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.not") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.or") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.popcnt") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.ptr.to.i64") {
		return []any{"l", "op", 1, 1, 0, 1024}
	} else if alEqual(op, "l.ptr.add") {
		return []any{"l", "op", 2, 2, 0, 1024}
	} else {
		return nil
	}
}

// Operation metadata table for AIR-L l.r*..l.s* ops (shifts, signed div/rem, select, stores, syscalls).
func xaAirOpInfoLRs(op any) any {
	if alEqual(op, "l.rotr32") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.sar") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.sdiv") {
		return []any{"l", "op", 2, 2, 32, 0}
	} else if alEqual(op, "l.select") {
		return []any{"l", "op", 3, 3, 0, 0}
	} else if alEqual(op, "l.sext") {
		return []any{"l", "op", 1, 2, 0, 0}
	} else if alEqual(op, "l.shl") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.shr") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.spin-hint") {
		return []any{"l", "op", 0, 0, 128, 24}
	} else if alEqual(op, "l.srem") {
		return []any{"l", "op", 2, 2, 32, 0}
	} else if alEqual(op, "l.store") {
		return []any{"l", "op", 4, 4, 2, 16}
	} else if alEqual(op, "l.storex") {
		return []any{"l", "op", 5, 6, 2, 16}
	} else if alEqual(op, "l.store.wb") {
		return []any{"l", "op", 3, 4, 2, 16}
	} else if alEqual(op, "l.store.rel") {
		return []any{"l", "op", 4, 4, 130, 24}
	} else if alEqual(op, "l.store.sc") {
		return []any{"l", "op", 4, 4, 130, 24}
	} else if alEqual(op, "l.sub") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.sub.ovf") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.sub.c") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.sym.addr") {
		return []any{"l", "op", 1, 1, 0, 1024}
	} else if alEqual(op, "l.sys") {
		return []any{"l", "op", 1, 7, 227, 16}
	} else {
		return nil
	}
}

// Operation metadata table for AIR-L l.t*..l.z* ops (tagging, TC access, unsigned div/rem, atomics, casts).
func xaAirOpInfoLTz(op any) any {
	if alEqual(op, "l.tag") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.tc.load") {
		return []any{"l", "op", 1, 3, 1, 16}
	} else if alEqual(op, "l.tc.store") {
		return []any{"l", "op", 2, 4, 2, 16}
	} else if alEqual(op, "l.trunc") {
		return []any{"l", "op", 1, 2, 0, 0}
	} else if alEqual(op, "l.udiv") {
		return []any{"l", "op", 2, 2, 32, 0}
	} else if alEqual(op, "l.uge") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.ugt") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.ule") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.ult") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.umulh") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.urem") {
		return []any{"l", "op", 2, 2, 32, 0}
	} else if alEqual(op, "l.val.bits") {
		return []any{"l", "op", 1, 1, 0, 0}
	} else if alEqual(op, "l.val.from.i64") {
		return []any{"l", "op", 1, 1, 0, 1024}
	} else if alEqual(op, "l.xadd") {
		return []any{"l", "op", 4, 4, 131, 24}
	} else if alEqual(op, "l.xchg") {
		return []any{"l", "op", 4, 4, 131, 24}
	} else if alEqual(op, "l.xor") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "l.zext") {
		return []any{"l", "op", 1, 2, 0, 0}
	} else {
		return nil
	}
}

// Dispatches AIR-L operation descriptor lookup across the five alphabetical sub-tables.
func xaAirOpInfoL(op any) any {
	if ((alLen(op) < 3) || (!(alAt(op, 1) == 46))) {
		return nil
	} else {
		c2 := alAt(op, 2)
		if (c2 <= 101) {
			return xaAirOpInfoLAe(op)
		} else if (c2 <= 108) {
			return xaAirOpInfoLFl(op)
		} else if (c2 <= 112) {
			return xaAirOpInfoLMp(op)
		} else if (c2 <= 115) {
			return xaAirOpInfoLRs(op)
		} else {
			return xaAirOpInfoLTz(op)
		}
	}
}

// Operation metadata table for AIR-L SIMD vector ops (v.*). `v.widen` widens the low lanes of a vector to
// double-width lanes (f32 -> f64 exactly, i32 -> i64 sign-extended); `v.or` is the lane-wise bitwise OR; `v.extract` reads lane k (scalar type) or the k-th narrower sub-vector (vector type);
// `v.zeroupper` marks the end of a 256-bit region (x86-64 `vzeroupper`, a no-op elsewhere).
func xaAirOpInfoV(op any) any {
	if alEqual(op, "v.load") {
		return []any{"l", "op", 3, 3, 1, 16}
	} else if alEqual(op, "v.store") {
		return []any{"l", "op", 4, 4, 2, 16}
	} else if alEqual(op, "v.add") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "v.mul") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "v.or") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "v.fma") {
		return []any{"l", "op", 3, 3, 0, 0}
	} else if alEqual(op, "v.broadcast") {
		return []any{"l", "op", 1, 2, 0, 0}
	} else if alEqual(op, "v.cmpeq") {
		return []any{"l", "op", 2, 2, 0, 0}
	} else if alEqual(op, "v.movemask") {
		return []any{"l", "op", 1, 2, 0, 0}
	} else if alEqual(op, "v.reduce") {
		return []any{"l", "op", 1, 3, 0, 0}
	} else if alEqual(op, "v.widen") {
		return []any{"l", "op", 1, 2, 0, 0}
	} else if alEqual(op, "v.extract") {
		return []any{"l", "op", 3, 3, 0, 0}
	} else if alEqual(op, "v.zeroupper") {
		return []any{"l", "op", 0, 0, 128, 0}
	} else {
		return nil
	}
}

// Operation metadata table for direct, unboxed, closure, runtime, and external C call instructions.
func xaAirOpInfoCall(op any) any {
	if alEqual(op, "call") {
		return []any{"both", "op", 1, -1, 127, 17}
	} else if alEqual(op, "call.u") {
		return []any{"both", "op", 1, -1, 127, 17}
	} else if alEqual(op, "call.clo") {
		return []any{"both", "op", 1, -1, 127, 17}
	} else if alEqual(op, "call.rt") {
		return []any{"both", "op", 1, -1, 127, 17}
	} else if alEqual(op, "call.ext") {
		return []any{"l", "op", 2, -1, 127, 1041}
	} else if alEqual(op, "call.ext.raw") {
		return []any{"l", "op", 2, -1, 35, 1040}
	} else {
		return nil
	}
}

// Operation metadata table for all AIR block terminators (jump, br, switch, ret, tailcalls, trap, etc.).
func xaAirOpInfoTerm(op any) any {
	if alEqual(op, "jump") {
		return []any{"both", "term", 1, -1, 0, 0}
	} else if alEqual(op, "br") {
		return []any{"both", "term", 3, 3, 0, 0}
	} else if alEqual(op, "switch") {
		return []any{"both", "term", 2, -1, 0, 0}
	} else if alEqual(op, "ret") {
		return []any{"both", "term", 0, -1, 0, 0}
	} else if alEqual(op, "tailcall") {
		return []any{"both", "term", 1, -1, 127, 16}
	} else if alEqual(op, "tailcall.u") {
		return []any{"both", "term", 1, -1, 127, 16}
	} else if alEqual(op, "tailcall.clo") {
		return []any{"both", "term", 1, -1, 127, 16}
	} else if alEqual(op, "tailcall.rt") {
		return []any{"both", "term", 1, -1, 127, 16}
	} else if alEqual(op, "h.catch-ret") {
		return []any{"h", "term", 0, -1, 280, 17}
	} else if alEqual(op, "trap") {
		return []any{"both", "term", 1, -1, 288, 16}
	} else if alEqual(op, "unreachable") {
		return []any{"both", "term", 0, 0, 256, 0}
	} else {
		return nil
	}
}

// Top-level operation table lookup returning (level cat min-args max-args eff-mask flags) for any opcode.
func xaAirOpInfo(op any) any {
	if ((!stringp(op)) || (alLen(op) == 0)) {
		return nil
	} else {
		c0 := alAt(op, 0)
		if (c0 == 104) {
			return xaAirOpInfoH(op)
		} else if (c0 == 108) {
			return xaAirOpInfoL(op)
		} else if (c0 == 118) {
			return xaAirOpInfoV(op)
		} else if (c0 == 99) {
			return xaAirOpInfoCall(op)
		} else {
			return xaAirOpInfoTerm(op)
		}
	}
}

// Parses an S-expression scalar or (v/vec elem lanes) vector type into canonical AIR representation.
func xaAirParseType(form any) any {
	if symbolp(form) {
		s := symbolToString(form)
		if alTruthy(xaAirTypeValidP(s)) {
			return xaAirOk(s)
		} else {
			return xaAirErr(alCat("air-parse: invalid type ", s))
		}
	} else if stringp(form) {
		if alTruthy(xaAirTypeValidP(form)) {
			return xaAirOk(form)
		} else {
			return xaAirErr(alCat("air-parse: invalid type ", form))
		}
	} else if (pairp(form) && alTruthy(xaAirProperListP(form)) && alEqual(xaListLen(form), 3)) {
		hd := xaAirIdentStr(alHead(form))
		el := xaAirIdentStr(nth(1, form))
		lanes := nth(2, form)
		if ((alEqual(hd, "v") || alEqual(hd, "vec")) && stringp(el)) {
			vty := []any{alSym("vec"), el, lanes}
			if alTruthy(xaAirTypeValidP(vty)) {
				return xaAirOk(vty)
			} else {
				return xaAirErr("air-parse: invalid vector type")
			}
		} else {
			return xaAirErr("air-parse: invalid type form")
		}
	} else {
		return xaAirErr("air-parse: invalid type form")
	}
}

// Parses an S-expression refinement fact (fix, kind, tag, range, len-of, etc.) with domain validation.
func xaAirParseFact(form any) any {
	if symbolp(form) {
		s := symbolToString(form)
		if alTruthy(xaAirFactValidP(s)) {
			return xaAirOk(s)
		} else {
			return xaAirErr(alCat("air-parse: invalid fact ", s))
		}
	} else if stringp(form) {
		if alTruthy(xaAirFactValidP(form)) {
			return xaAirOk(form)
		} else {
			return xaAirErr(alCat("air-parse: invalid fact ", form))
		}
	} else if (pairp(form) && alTruthy(xaAirProperListP(form))) {
		hd := xaAirIdentStr(alHead(form))
		n := xaListLen(form)
		if (alEqual(hd, "kind") && alEqual(n, 2)) {
			k := xaAirIdentStr(nth(1, form))
			if (stringp(k) && (!(xaAirKindInfo(k) == nil))) {
				return xaAirOk([]any{"kind", k})
			} else {
				return xaAirErr("air-parse: invalid kind in fact")
			}
		} else if (alEqual(hd, "tag") && alEqual(n, 2)) {
			tg := nth(1, form)
			if (numberp(tg) && (tg >= 0) && (tg <= 7)) {
				return xaAirOk([]any{"tag", tg})
			} else {
				return xaAirErr("air-parse: invalid tag in fact")
			}
		} else if (alEqual(hd, "range") && alEqual(n, 3)) {
			lo := nth(1, form)
			hi := nth(2, form)
			if (numberp(lo) && numberp(hi) && (lo <= hi)) {
				return xaAirOk([]any{"range", lo, hi})
			} else {
				return xaAirErr("air-parse: invalid range in fact")
			}
		} else if (alEqual(hd, "len-of") && alEqual(n, 2)) {
			vn := xaAirValIdentStr(nth(1, form))
			if stringp(vn) {
				return xaAirOk([]any{"len-of", vn})
			} else {
				return xaAirErr("air-parse: invalid len-of in fact")
			}
		} else {
			return xaAirErr("air-parse: invalid fact form")
		}
	} else {
		return xaAirErr("air-parse: invalid fact form")
	}
}

// Tail-recursively parses a list of refinement facts, short-circuiting on the first error.
func xaAirParseFactsLoop(xs any, acc any) any {
	if (xs == nil) {
		return xaAirOk(reverse(acc))
	} else {
		fr := xaAirParseFact(alHead(xs))
		if alTruthy(xaAirErrP(fr)) {
			return fr
		} else {
			return xaAirParseFactsLoop(alTail(xs), alCons(alTail(fr), acc))
		}
	}
}

// Parses a function or block parameter (bare name defaulting to val, or typed with optional facts).
func xaAirParseParam(form any) any {
	if symbolp(form) {
		nm := xaAirValIdentStr(form)
		if (nm == nil) {
			return xaAirErr("air-parse: invalid param name")
		} else {
			return xaAirOk([]any{nm, "val", nil})
		}
	} else if (pairp(form) && alTruthy(xaAirProperListP(form)) && (xaListLen(form) >= 2)) {
		nm := xaAirValIdentStr(alHead(form))
		if (nm == nil) {
			return xaAirErr("air-parse: param name must be non-empty symbol or string (not t)")
		} else {
			tr := xaAirParseType(nth(1, form))
			if alTruthy(xaAirErrP(tr)) {
				return tr
			} else {
				rest := alTail(alTail(form))
				if (rest == nil) {
					return xaAirOk([]any{nm, alTail(tr), nil})
				} else if (alTail(rest) == nil) {
					f1 := alHead(rest)
					if (f1 == nil) {
						return xaAirOk([]any{nm, alTail(tr), nil})
					} else {
						sfr := xaAirParseFact(f1)
						if (!alTruthy(xaAirErrP(sfr))) {
							return xaAirOk([]any{nm, alTail(tr), []any{alTail(sfr)}})
						} else if (pairp(f1) && alTruthy(xaAirProperListP(f1))) {
							lfr := xaAirParseFactsLoop(f1, nil)
							if alTruthy(xaAirErrP(lfr)) {
								return lfr
							} else {
								return xaAirOk([]any{nm, alTail(tr), alTail(lfr)})
							}
						} else {
							return sfr
						}
					}
				} else {
					fr := xaAirParseFactsLoop(rest, nil)
					if alTruthy(xaAirErrP(fr)) {
						return fr
					} else {
						return xaAirOk([]any{nm, alTail(tr), alTail(fr)})
					}
				}
			}
		}
	} else {
		return xaAirErr("air-parse: malformed parameter")
	}
}

// Tail-recursively parses a parameter list into canonical (name type facts) entries.
func xaAirParseParamsLoop(xs any, acc any) any {
	if (xs == nil) {
		return xaAirOk(reverse(acc))
	} else {
		pr := xaAirParseParam(alHead(xs))
		if alTruthy(xaAirErrP(pr)) {
			return pr
		} else {
			return xaAirParseParamsLoop(alTail(xs), alCons(alTail(pr), acc))
		}
	}
}

// Rejects duplicate SSA value names within a parameter list using a balanced string map.
func xaAirCheckDupParamsLoop(ps any, seen any) any {
	if (ps == nil) {
		return xaAirOk(true)
	} else {
		nm := nth(0, alHead(ps))
		if alTruthy(xaSbHasP(nm, seen)) {
			return xaAirErr(alCat("air-parse: duplicate SSA value ", nm))
		} else {
			return xaAirCheckDupParamsLoop(alTail(ps), xaSbPut(nm, true, seen))
		}
	}
}

// Tail-recursively parses a function's return type signature list.
func xaAirParseRetsLoop(xs any, acc any) any {
	if (xs == nil) {
		return xaAirOk(reverse(acc))
	} else {
		tr := xaAirParseType(alHead(xs))
		if alTruthy(xaAirErrP(tr)) {
			return tr
		} else {
			return xaAirParseRetsLoop(alTail(xs), alCons(alTail(tr), acc))
		}
	}
}

// Folds a list of effect names or integer masks into a validated 9-bit effect bitmask.
func xaAirParseEffsLoop(xs any, mask any) any {
	if (xs == nil) {
		return xaAirOk(mask)
	} else {
		x := alHead(xs)
		if numberp(x) {
			if ((x >= 0) && (x <= 511)) {
				return xaAirParseEffsLoop(alTail(xs), (mask | x))
			} else {
				return xaAirErr("air-parse: effect mask out of range 0..511")
			}
		} else {
			s := xaAirIdentStr(x)
			if (s == nil) {
				return xaAirErr("air-parse: invalid effect entry")
			} else {
				b := xaAirEffBit(s)
				if alEqual(b, 0) {
					return xaAirErr(alCat("air-parse: unknown effect ", s))
				} else {
					return xaAirParseEffsLoop(alTail(xs), (mask | b))
				}
			}
		}
	}
}

// Folds a list of capability names or integer masks into a validated 10-bit capability bitmask (0..1023).
func xaAirParseCapsLoop(xs any, mask any) any {
	if (xs == nil) {
		return xaAirOk(mask)
	} else {
		x := alHead(xs)
		if numberp(x) {
			if ((x >= 0) && (x <= 1023)) {
				return xaAirParseCapsLoop(alTail(xs), (mask | x))
			} else {
				return xaAirErr("air-parse: cap mask out of range 0..1023")
			}
		} else {
			s := xaAirIdentStr(x)
			if (s == nil) {
				return xaAirErr("air-parse: invalid cap entry")
			} else {
				b := xaAirCapBit(s)
				if alEqual(b, 0) {
					return xaAirErr(alCat("air-parse: unknown cap ", s))
				} else {
					return xaAirParseCapsLoop(alTail(xs), (mask | b))
				}
			}
		}
	}
}

// Canonicalizes textual special floating-point literals (inf, +inf, -inf, nan).
func xaAirSpecialFloatStr(s any) any {
	low := stringDowncase(s)
	if (alEqual(low, "inf") || alEqual(low, "+inf")) {
		return "inf"
	} else if alEqual(low, "-inf") {
		return "-inf"
	} else if alEqual(low, "nan") {
		return "nan"
	} else {
		return nil
	}
}

// Parses an (f ...) float immediate payload, accepting numbers, hex bit patterns, and special floats.
func xaAirParseOperandF(v any) any {
	if f64p(v) {
		return xaAirOk([]any{alSym("imm-f"), f64ToStr(v)})
	} else if numberp(v) {
		return xaAirOk([]any{alSym("imm-f"), f64ToStr(f64(v))})
	} else if symbolp(v) {
		s := symbolToString(v)
		if alTruthy(xaAirHexImmP(s)) {
			return xaAirOk([]any{alSym("imm-f"), s})
		} else {
			sp := xaAirSpecialFloatStr(s)
			if stringp(sp) {
				return xaAirOk([]any{alSym("imm-f"), sp})
			} else {
				return xaAirErr(alCat("air-parse: invalid (f ...) float literal ", s))
			}
		}
	} else if stringp(v) {
		if alTruthy(xaAirHexImmP(v)) {
			return xaAirOk([]any{alSym("imm-f"), v})
		} else if alTruthy(xaStdFlLitP(v)) {
			return xaAirOk([]any{alSym("imm-f"), f64ToStr(f64(v))})
		} else {
			sp := xaAirSpecialFloatStr(v)
			if stringp(sp) {
				return xaAirOk([]any{alSym("imm-f"), sp})
			} else {
				return xaAirErr(alCat("air-parse: invalid (f ...) float literal ", v))
			}
		}
	} else {
		return xaAirErr("air-parse: invalid (f ...) operand")
	}
}

// Parses a non-block-ref AIR operand (literals, SSA vars, and tagged immediate forms).
func xaAirParseSimpleOperand(form any) any {
	if (form == nil) {
		return xaAirOk([]any{alSym("imm-nil")})
	} else if alEqual(form, true) {
		return xaAirOk([]any{alSym("imm-t")})
	} else if symbolp(form) {
		s := symbolToString(form)
		if (alLen(s) > 0) {
			return xaAirOk([]any{alSym("var"), s})
		} else {
			return xaAirErr("air-parse: empty var name")
		}
	} else if numberp(form) {
		return xaAirOk([]any{alSym("imm-i"), form})
	} else if f64p(form) {
		return xaAirOk([]any{alSym("imm-f"), f64ToStr(form)})
	} else if stringp(form) {
		return xaAirOk([]any{alSym("imm-str"), form})
	} else if (pairp(form) && alTruthy(xaAirProperListP(form))) {
		hd := xaAirIdentStr(alHead(form))
		n := xaListLen(form)
		if (alEqual(hd, "i") && alEqual(n, 2) && numberp(nth(1, form))) {
			return xaAirOk([]any{alSym("imm-i"), nth(1, form)})
		} else if (alEqual(hd, "f") && alEqual(n, 2)) {
			return xaAirParseOperandF(nth(1, form))
		} else if (alEqual(hd, "sym") && alEqual(n, 2)) {
			v := nth(1, form)
			if symbolp(v) {
				return xaAirOk([]any{alSym("imm-sym"), symbolToString(v)})
			} else if stringp(v) {
				return xaAirOk([]any{alSym("imm-sym"), stringDowncase(v)})
			} else {
				return xaAirErr("air-parse: invalid (sym ...) operand")
			}
		} else if (alEqual(hd, "str") && alEqual(n, 2) && stringp(nth(1, form))) {
			return xaAirOk([]any{alSym("imm-str"), nth(1, form)})
		} else if (alEqual(hd, "data") && alEqual(n, 2)) {
			lbl := xaAirIdentStr(nth(1, form))
			if (lbl == nil) {
				return xaAirErr("air-parse: invalid (data ...) operand")
			} else {
				return xaAirOk([]any{alSym("imm-data"), lbl})
			}
		} else if (alEqual(hd, "type") && alEqual(n, 2)) {
			tr := xaAirParseType(nth(1, form))
			if alTruthy(xaAirErrP(tr)) {
				return tr
			} else {
				return xaAirOk([]any{alSym("imm-type"), alTail(tr)})
			}
		} else if (alEqual(hd, "kind") && alEqual(n, 2)) {
			k := xaAirIdentStr(nth(1, form))
			if alTruthy(xaAirGuardKindP(k)) {
				return xaAirOk([]any{alSym("imm-kind"), k})
			} else {
				return xaAirErr("air-parse: unknown kind in (kind ...)")
			}
		} else if (alEqual(hd, "fact") && alEqual(n, 2)) {
			fr := xaAirParseFact(nth(1, form))
			if alTruthy(xaAirErrP(fr)) {
				return fr
			} else {
				return xaAirOk([]any{alSym("imm-fact"), alTail(fr)})
			}
		} else if alEqual(hd, "blk") {
			return xaAirErr("air-parse: nested (blk ...) not allowed inside block-ref args")
		} else if (alEqual(hd, "v") || alEqual(hd, "vec")) {
			tr := xaAirParseType(form)
			if alTruthy(xaAirErrP(tr)) {
				return tr
			} else {
				return xaAirOk([]any{alSym("imm-type"), alTail(tr)})
			}
		} else {
			return xaAirErr("air-parse: malformed operand form")
		}
	} else {
		return xaAirErr("air-parse: malformed operand")
	}
}

// Tail-recursively parses the argument operands passed to a block target reference.
func xaAirParseBlkRefArgs(xs any, acc any) any {
	if (xs == nil) {
		return xaAirOk(reverse(acc))
	} else {
		or1 := xaAirParseSimpleOperand(alHead(xs))
		if alTruthy(xaAirErrP(or1)) {
			return or1
		} else {
			return xaAirParseBlkRefArgs(alTail(xs), alCons(alTail(or1), acc))
		}
	}
}

// Parses a block jump target as either a bare label or (label arg...) carrying block arguments.
func xaAirParseBlkRef(form any) any {
	if (symbolp(form) || stringp(form)) {
		bn := xaAirIdentStr(form)
		if (bn == nil) {
			return xaAirErr("air-parse: block ref name must be non-empty symbol or string")
		} else {
			return xaAirOk([]any{alSym("blk-ref"), bn, nil})
		}
	} else if (pairp(form) && alTruthy(xaAirProperListP(form))) {
		bn := xaAirIdentStr(alHead(form))
		if (bn == nil) {
			return xaAirErr("air-parse: block ref name must be non-empty symbol or string")
		} else {
			ar := xaAirParseBlkRefArgs(alTail(form), nil)
			if alTruthy(xaAirErrP(ar)) {
				return ar
			} else {
				return xaAirOk([]any{alSym("blk-ref"), bn, alTail(ar)})
			}
		}
	} else {
		return xaAirErr("air-parse: malformed block ref")
	}
}

// Parses any instruction operand, routing (blk ...) forms to block-ref parsing and others to simple operands.
func xaAirParseOperand(form any) any {
	if (pairp(form) &&
		alTruthy(xaAirProperListP(form)) &&
		(xaListLen(form) >= 2) &&
		alEqual(xaAirIdentStr(alHead(form)), "blk")) {
		return xaAirParseBlkRef(alTail(form))
	} else {
		return xaAirParseSimpleOperand(form)
	}
}

// Tests whether an S-expression is a trailing metadata clause (facts, src, ord, reuse, cap, eff, attr).
func xaAirClauseHeadP(x any) any {
	if (pairp(x) && alTruthy(xaAirProperListP(x))) {
		hd := xaAirIdentStr(alHead(x))
		return (alEqual(hd, "facts") ||
			alEqual(hd, "src") ||
			alEqual(hd, "ord") ||
			alEqual(hd, "reuse") ||
			alEqual(hd, "cap") ||
			alEqual(hd, "eff") ||
			alEqual(hd, "attr"))
	} else {
		return nil
	}
}

// Rejects (attr k v) keys that have dedicated first-class clause syntax.
func xaAirReservedAttrKeyP(k any) any {
	return (alEqual(k, "ord") ||
		alEqual(k, "reuse") ||
		alEqual(k, "cap") ||
		alEqual(k, "eff") ||
		alEqual(k, "facts") ||
		alEqual(k, "src"))
}

// Checks whether an attribute alist already contains a key to detect duplicate clauses.
func xaAirAttrHasKeyP(attrs any, k any) any {
	if (attrs == nil) {
		return nil
	} else if alEqual(nth(0, alHead(attrs)), k) {
		return true
	} else {
		return xaAirAttrHasKeyP(alTail(attrs), k)
	}
}

// Strips trailing metadata clauses off a reversed raw argument list, separating operands from clauses.
func xaAirSplitTailClausesLoop(revXs any, clauses any) any {
	if (pairp(revXs) && alTruthy(xaAirClauseHeadP(alHead(revXs)))) {
		return xaAirSplitTailClausesLoop(alTail(revXs), alCons(alHead(revXs), clauses))
	} else {
		return alCons(reverse(revXs), clauses)
	}
}

// Parses trailing instruction/terminator clauses into (facts src attrs), enforcing uniqueness and domains.
func xaAirParseClausesLoop(xs any, facts any, src any, attrs any) any {
	if (xs == nil) {
		return xaAirOk([]any{facts, src, reverse(attrs)})
	} else {
		cl := alHead(xs)
		if (!(pairp(cl) && alTruthy(xaAirProperListP(cl)))) {
			return xaAirErr("air-parse: malformed trailing clause")
		} else {
			hd := xaAirIdentStr(alHead(cl))
			n := xaListLen(cl)
			if alEqual(hd, "facts") {
				fr := xaAirParseFactsLoop(alTail(cl), nil)
				if alTruthy(xaAirErrP(fr)) {
					return fr
				} else {
					return xaAirParseClausesLoop(alTail(xs), xaAppendFast(facts, alTail(fr)), src, attrs)
				}
			} else if (alEqual(hd, "src") && alEqual(n, 2)) {
				v := nth(1, cl)
				if ((v == nil) || (numberp(v) && (v >= 0) && (v <= 2305843009213693951))) {
					return xaAirParseClausesLoop(alTail(xs), facts, v, attrs)
				} else {
					return xaAirErr("air-parse: (src ...) expects non-negative fixnum or nil")
				}
			} else if (alEqual(hd, "ord") && alEqual(n, 2)) {
				o := xaAirIdentStr(nth(1, cl))
				if ((!stringp(o)) || (!alTruthy(xaAirOrdValidP(o)))) {
					return xaAirErr("air-parse: invalid (ord ...) clause")
				} else if alTruthy(xaAirAttrHasKeyP(attrs, "ord")) {
					return xaAirErr("air-parse: duplicate (ord ...) clause")
				} else {
					return xaAirParseClausesLoop(alTail(xs), facts, src, alCons([]any{"ord", o}, attrs))
				}
			} else if (alEqual(hd, "reuse") && (n <= 2)) {
				rv := func() any { if (n == 2) { return nth(1, cl) }; return true }()
				if ((!(rv == nil)) && (!(alEqual(rv, true)))) {
					return xaAirErr("air-parse: (reuse ...) expects boolean or no args")
				} else if alTruthy(xaAirAttrHasKeyP(attrs, "reuse")) {
					return xaAirErr("air-parse: duplicate (reuse ...) clause")
				} else {
					return xaAirParseClausesLoop(
						alTail(xs),
						facts,
						src,
						alCons([]any{"reuse", func() any { if (rv == nil) { return nil }; return true }()}, attrs),
					)
				}
			} else if (alEqual(hd, "cap") && alEqual(n, 2)) {
				cp := xaAirIdentStr(nth(1, cl))
				if ((!stringp(cp)) || alEqual(xaAirCapBit(cp), 0)) {
					return xaAirErr(alCat("air-parse: invalid (cap ...) clause ", func() any { if stringp(cp) { return cp }; return "" }()))
				} else if alTruthy(xaAirAttrHasKeyP(attrs, "cap")) {
					return xaAirErr("air-parse: duplicate (cap ...) clause")
				} else {
					return xaAirParseClausesLoop(alTail(xs), facts, src, alCons([]any{"cap", cp}, attrs))
				}
			} else if (alEqual(hd, "eff") && (n >= 2)) {
				if alTruthy(xaAirAttrHasKeyP(attrs, "eff")) {
					return xaAirErr("air-parse: duplicate (eff ...) clause")
				} else {
					er := xaAirParseEffsLoop(alTail(cl), 0)
					if alTruthy(xaAirErrP(er)) {
						return er
					} else {
						return xaAirParseClausesLoop(alTail(xs), facts, src, alCons([]any{"eff", alTail(er)}, attrs))
					}
				}
			} else if (alEqual(hd, "attr") && alEqual(n, 3)) {
				ak := xaAirIdentStr(nth(1, cl))
				if (!stringp(ak)) {
					return xaAirErr("air-parse: invalid (attr ...) key")
				} else if alTruthy(xaAirReservedAttrKeyP(ak)) {
					return xaAirErr(alCat("air-parse: reserved attr key ", ak))
				} else {
					return xaAirParseClausesLoop(alTail(xs), facts, src, alCons([]any{ak, nth(2, cl)}, attrs))
				}
			} else {
				return xaAirErr(alCat("air-parse: invalid or unknown clause ", func() any { if stringp(hd) { return hd }; return "" }()))
			}
		}
	}
}

// Tail-recursively parses a homogeneous list of general AIR operands.
func xaAirParseOpListLoop(xs any, acc any) any {
	if (xs == nil) {
		return xaAirOk(reverse(acc))
	} else {
		or1 := xaAirParseOperand(alHead(xs))
		if alTruthy(xaAirErrP(or1)) {
			return or1
		} else {
			return xaAirParseOpListLoop(alTail(xs), alCons(alTail(or1), acc))
		}
	}
}

// Identifies memory and atomic ops whose first argument is a type token rather than a regular operand.
func xaAirOpTakesType0P(op any) any {
	return (alEqual(op, "l.load") ||
		alEqual(op, "l.load.imm") ||
		alEqual(op, "l.load.vol") ||
		alEqual(op, "l.store") ||
		alEqual(op, "l.loadx") ||
		alEqual(op, "l.storex") ||
		alEqual(op, "l.load.acq") ||
		alEqual(op, "l.load.sc") ||
		alEqual(op, "l.store.rel") ||
		alEqual(op, "l.store.sc") ||
		alEqual(op, "l.cas") ||
		alEqual(op, "l.xchg") ||
		alEqual(op, "l.xadd") ||
		alEqual(op, "v.load") ||
		alEqual(op, "v.store"))
}

// Identifies call, trap, syscall, and symbol ops whose first argument is a bare symbol name.
func xaAirOpTakesSym0P(op any) any {
	return (alEqual(op, "call") ||
		alEqual(op, "call.u") ||
		alEqual(op, "call.rt") ||
		alEqual(op, "call.ext") ||
		alEqual(op, "call.ext.raw") ||
		alEqual(op, "tailcall") ||
		alEqual(op, "tailcall.u") ||
		alEqual(op, "tailcall.rt") ||
		alEqual(op, "h.clo.new") ||
		alEqual(op, "l.cpu.has") ||
		alEqual(op, "l.sys") ||
		alEqual(op, "l.sym.addr") ||
		alEqual(op, "trap"))
}

// Identifies guard ops (h.is, h.check) whose first argument is a runtime kind tag.
func xaAirOpTakesKind0P(op any) any {
	return (alEqual(op, "h.is") || alEqual(op, "h.check"))
}

// Tests whether a raw argument parses as an explicit (type ...) form or a bare AIR type name.
func xaAirTypeFormP(x any) any {
	return alOr(
		alAnd(
			pairp(x),
			func() any {
				return alAnd(xaAirProperListP(x), func() any { return alEqual(xaAirIdentStr(alHead(x)), "type") })
			},
		),
		func() any {
			return (!alTruthy(xaAirErrP(xaAirParseType(x))))
		},
	)
}

// Parses a leading type argument, accepting either bare type syntax or explicit (type ...).
func xaAirParseTypeArg0(a0 any) any {
	if (pairp(a0) && alTruthy(xaAirProperListP(a0)) && alEqual(xaAirIdentStr(alHead(a0)), "type")) {
		return xaAirParseSimpleOperand(a0)
	} else {
		tr := xaAirParseType(a0)
		if alTruthy(xaAirErrP(tr)) {
			return tr
		} else {
			return xaAirOk([]any{alSym("imm-type"), alTail(tr)})
		}
	}
}

// Parses a leading symbol argument, promoting bare symbols or strings to (imm-sym ...) immediates.
func xaAirParseSymArg0(a0 any) any {
	if (symbolp(a0) && (!(alEqual(a0, true)))) {
		s := symbolToString(a0)
		if (alLen(s) > 0) {
			return xaAirOk([]any{alSym("imm-sym"), s})
		} else {
			return xaAirErr("air-parse: empty symbol arg")
		}
	} else if stringp(a0) {
		if (alLen(a0) > 0) {
			return xaAirOk([]any{alSym("imm-sym"), a0})
		} else {
			return xaAirErr("air-parse: empty string arg")
		}
	} else {
		return xaAirParseOperand(a0)
	}
}

// Checks whether a string is a valid runtime guard kind (header kinds plus fix, nil, number, and list).
func xaAirGuardKindP(k any) any {
	return (stringp(k) &&
		(!(alEqual(k, "t"))) &&
		(alEqual(k, "fix") ||
			alEqual(k, "nil") ||
			alEqual(k, "number") ||
			alEqual(k, "list") ||
			(!(xaAirKindInfo(k) == nil))))
}

// Parses a leading kind argument for h.is/h.check, accepting bare names or (kind ...).
func xaAirParseKindArg0(a0 any) any {
	if (pairp(a0) && alTruthy(xaAirProperListP(a0)) && alEqual(xaAirIdentStr(alHead(a0)), "kind")) {
		return xaAirParseSimpleOperand(a0)
	} else {
		k := xaAirIdentStr(a0)
		if alTruthy(xaAirGuardKindP(k)) {
			return xaAirOk([]any{alSym("imm-kind"), k})
		} else {
			return xaAirErr(alCat("air-parse: unknown kind ", func() any { if stringp(k) { return k }; return "" }()))
		}
	}
}

// Parses the refinement fact argument of h.refine, accepting bare fact syntax or (fact ...).
func xaAirParseFactArg(a1 any) any {
	if (pairp(a1) && alTruthy(xaAirProperListP(a1)) && alEqual(xaAirIdentStr(alHead(a1)), "fact")) {
		return xaAirParseSimpleOperand(a1)
	} else {
		fr := xaAirParseFact(a1)
		if alTruthy(xaAirErrP(fr)) {
			return fr
		} else {
			return xaAirOk([]any{alSym("imm-fact"), alTail(fr)})
		}
	}
}

// Parses a switch or h.case arm key (integer, symbol, string, (i ...), or (sym ...)).
func xaAirParseSwKey(k any) any {
	if numberp(k) {
		return xaAirOk(k)
	} else if symbolp(k) {
		s := symbolToString(k)
		if (alLen(s) > 0) {
			return xaAirOk(s)
		} else {
			return xaAirErr("air-parse: empty switch key")
		}
	} else if stringp(k) {
		if (alLen(k) > 0) {
			return xaAirOk(k)
		} else {
			return xaAirErr("air-parse: empty switch key")
		}
	} else if (pairp(k) &&
		alTruthy(xaAirProperListP(k)) &&
		alEqual(xaAirIdentStr(alHead(k)), "sym") &&
		alEqual(xaListLen(k), 2)) {
		s := xaAirIdentStr(nth(1, k))
		if stringp(s) {
			return xaAirOk(s)
		} else {
			return xaAirErr("air-parse: invalid switch key")
		}
	} else if (pairp(k) &&
		alTruthy(xaAirProperListP(k)) &&
		alEqual(xaAirIdentStr(alHead(k)), "i") &&
		alEqual(xaListLen(k), 2) &&
		numberp(nth(1, k))) {
		return xaAirOk(nth(1, k))
	} else {
		return xaAirErr("air-parse: invalid switch key")
	}
}

// Parses a single (key target) branch arm into a (sw-arm key blk-ref) record.
func xaAirParseSwArm(arm any) any {
	if (!(pairp(arm) && alTruthy(xaAirProperListP(arm)) && alEqual(xaListLen(arm), 2))) {
		return xaAirErr("air-parse: malformed switch arm")
	} else {
		kr := xaAirParseSwKey(alHead(arm))
		if alTruthy(xaAirErrP(kr)) {
			return kr
		} else {
			br1 := xaAirParseBlkRef(nth(1, arm))
			if alTruthy(xaAirErrP(br1)) {
				return br1
			} else {
				return xaAirOk([]any{alSym("sw-arm"), alTail(kr), alTail(br1)})
			}
		}
	}
}

// Tail-recursively parses a list of switch arms into sw-arm records.
func xaAirParseSwArmsLoop(xs any, acc any) any {
	if (xs == nil) {
		return xaAirOk(reverse(acc))
	} else {
		ar := xaAirParseSwArm(alHead(xs))
		if alTruthy(xaAirErrP(ar)) {
			return ar
		} else {
			return xaAirParseSwArmsLoop(alTail(xs), alCons(alTail(ar), acc))
		}
	}
}

// Checks whether an element has the 2-item proper-list shape of a grouped switch arm.
func xaAirGroupedSwArmElemP(a any) any {
	return alAnd(
		pairp(a),
		func() any {
			return alAnd(xaAirProperListP(a), func() any { return alEqual(xaListLen(a), 2) })
		},
	)
}

// Verifies that every entry in a candidate grouped switch-arm list has valid 2-item arm shape.
func xaAirAllSwArmsP(xs any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xaAirGroupedSwArmElemP(alHead(xs))) {
		return xaAirAllSwArmsP(alTail(xs))
	} else {
		return nil
	}
}

// Distinguishes grouped ((k blk) ...) switch syntax from flat arm lists or tagged (i/sym ...) operands.
func xaAirGroupedSwArmsP(r1 any) any {
	if (r1 == nil) {
		return true
	} else if (pairp(r1) && alTruthy(xaAirProperListP(r1)) && alTruthy(xaAirAllSwArmsP(r1))) {
		a0 := alHead(r1)
		hd := xaAirIdentStr(alHead(a0))
		return (((!(alEqual(hd, "i"))) && (!(alEqual(hd, "sym")))) || pairp(nth(1, a0)))
	} else {
		return nil
	}
}

// Recognizes a (default target) clause in switch and h.case forms.
func xaAirDefaultClauseP(x any) any {
	return alAnd(
		pairp(x),
		func() any {
			return alAnd(
				xaAirProperListP(x),
				func() any {
					return (alEqual(xaListLen(x), 2) && alEqual(xaAirIdentStr(alHead(x)), "default"))
				},
			)
		},
	)
}

// Identifies S-expression heads that denote tagged AIR operands rather than h.case dispatch arms.
func xaAirOperandTagHdP(hd any) any {
	return (alEqual(hd, "i") ||
		alEqual(hd, "f") ||
		alEqual(hd, "sym") ||
		alEqual(hd, "str") ||
		alEqual(hd, "data") ||
		alEqual(hd, "type") ||
		alEqual(hd, "kind") ||
		alEqual(hd, "fact") ||
		alEqual(hd, "blk"))
}

// Parses flat h.case arguments, disambiguating (default ...), tagged operands, and (key target) arms.
func xaAirParseHcaseFlatLoop(xs any, acc any) any {
	if (xs == nil) {
		return xaAirOk(reverse(acc))
	} else {
		x := alHead(xs)
		if (pairp(x) && alTruthy(xaAirProperListP(x)) && alEqual(xaListLen(x), 2)) {
			hd := xaAirIdentStr(alHead(x))
			x1 := nth(1, x)
			if alEqual(hd, "default") {
				dr := xaAirParseBlkRef(x1)
				if alTruthy(xaAirErrP(dr)) {
					return dr
				} else {
					return xaAirParseHcaseFlatLoop(alTail(xs), alCons(alTail(dr), acc))
				}
			} else if (alTruthy(xaAirOperandTagHdP(hd)) && (!pairp(x1))) {
				or1 := xaAirParseOperand(x)
				if alTruthy(xaAirErrP(or1)) {
					return or1
				} else {
					return xaAirParseHcaseFlatLoop(alTail(xs), alCons(alTail(or1), acc))
				}
			} else {
				ar := xaAirParseSwArm(x)
				if alTruthy(xaAirErrP(ar)) {
					return ar
				} else {
					return xaAirParseHcaseFlatLoop(alTail(xs), alCons(alTail(ar), acc))
				}
			}
		} else {
			or1 := xaAirParseOperand(x)
			if alTruthy(xaAirErrP(or1)) {
				return or1
			} else {
				return xaAirParseHcaseFlatLoop(alTail(xs), alCons(alTail(or1), acc))
			}
		}
	}
}

// Parses h.case arms and optional default target in either grouped or flat textual syntax.
func xaAirParseHcaseTail(rest any) any {
	if (rest == nil) {
		return xaAirOk(nil)
	} else {
		r1 := alHead(rest)
		tail := alTail(rest)
		if (alTruthy(xaAirGroupedSwArmsP(r1)) &&
			((tail == nil) || alTruthy(xaAirDefaultClauseP(alHead(tail))))) {
			ar := xaAirParseSwArmsLoop(r1, nil)
			if alTruthy(xaAirErrP(ar)) {
				return ar
			} else if (tail == nil) {
				return xaAirOk(alTail(ar))
			} else {
				dr := xaAirParseBlkRef(nth(1, alHead(tail)))
				rr := xaAirParseOpListLoop(alTail(tail), nil)
				if alTruthy(xaAirErrP(dr)) {
					return dr
				} else if alTruthy(xaAirErrP(rr)) {
					return rr
				} else {
					return xaAirOk(xaAppendFast(alTail(ar), alCons(alTail(dr), alTail(rr))))
				}
			}
		} else {
			return xaAirParseHcaseFlatLoop(rest, nil)
		}
	}
}

// Parses a leading type argument followed by standard operands for typed memory and cast ops.
func xaAirParseTyped0AndRest(a0 any, rest any) any {
	r0 := xaAirParseTypeArg0(a0)
	if alTruthy(xaAirErrP(r0)) {
		return r0
	} else {
		rr := xaAirParseOpListLoop(rest, nil)
		if alTruthy(xaAirErrP(rr)) {
			return rr
		} else {
			return xaAirOk(alCons(alTail(r0), alTail(rr)))
		}
	}
}

// Parses a leading symbol argument followed by standard operands for calls, traps, and intrinsics.
func xaAirParseSym0AndRest(a0 any, rest any) any {
	r0 := xaAirParseSymArg0(a0)
	if alTruthy(xaAirErrP(r0)) {
		return r0
	} else {
		rr := xaAirParseOpListLoop(rest, nil)
		if alTruthy(xaAirErrP(rr)) {
			return rr
		} else {
			return xaAirOk(alCons(alTail(r0), alTail(rr)))
		}
	}
}

// Parses l.tc.load/l.tc.store arguments, handling the optional leading type before the TC slot name.
func xaAirParseTcArgs(op any, a0 any, rest any, n any) any {
	if ((alEqual(op, "l.tc.load") && (alEqual(n, 2) || alEqual(n, 3))) ||
		(alEqual(op, "l.tc.store") && (alEqual(n, 3) || alEqual(n, 4)))) {
		if alTruthy(xaAirTypeFormP(a0)) {
			r0 := xaAirParseTypeArg0(a0)
			r1 := xaAirParseSymArg0(alHead(rest))
			rr := xaAirParseOpListLoop(alTail(rest), nil)
			if alTruthy(xaAirErrP(r0)) {
				return r0
			} else if alTruthy(xaAirErrP(r1)) {
				return r1
			} else if alTruthy(xaAirErrP(rr)) {
				return rr
			} else {
				return xaAirOk(alCons(alTail(r0), alCons(alTail(r1), alTail(rr))))
			}
		} else {
			return xaAirParseSym0AndRest(a0, rest)
		}
	} else {
		return xaAirParseSym0AndRest(a0, rest)
	}
}

// Identifies conversion and broadcast ops that accept an optional leading target-type argument.
func xaAirParseOptWidthOpP(op any) any {
	return (alEqual(op, "l.zext") ||
		alEqual(op, "l.sext") ||
		alEqual(op, "l.trunc") ||
		alEqual(op, "l.bitcast") ||
		alEqual(op, "v.broadcast") ||
		alEqual(op, "v.movemask") ||
		alEqual(op, "v.widen") ||
		alEqual(op, "v.extract"))
}

// Dispatches op-specific argument parsing so bare types, symbols, kinds, facts, and h.case arms normalize cleanly.
func xaAirParseOpArgs(op any, rawArgs any) any {
	if (rawArgs == nil) {
		return xaAirOk(nil)
	} else {
		a0 := alHead(rawArgs)
		rest := alTail(rawArgs)
		n := xaListLen(rawArgs)
		if alTruthy(xaAirOpTakesType0P(op)) {
			return xaAirParseTyped0AndRest(a0, rest)
		} else if (alEqual(op, "l.tc.load") || alEqual(op, "l.tc.store")) {
			return xaAirParseTcArgs(op, a0, rest, n)
		} else if (alEqual(op, "l.store.wb") && alEqual(n, 4) && alTruthy(xaAirTypeFormP(a0))) {
			return xaAirParseTyped0AndRest(a0, rest)
		} else if (alTruthy(xaAirParseOptWidthOpP(op)) && alEqual(n, 2) && alTruthy(xaAirTypeFormP(a0))) {
			return xaAirParseTyped0AndRest(a0, rest)
		} else if alTruthy(xaAirOpTakesSym0P(op)) {
			return xaAirParseSym0AndRest(a0, rest)
		} else if alTruthy(xaAirOpTakesKind0P(op)) {
			r0 := xaAirParseKindArg0(a0)
			if alTruthy(xaAirErrP(r0)) {
				return r0
			} else {
				rr := xaAirParseOpListLoop(rest, nil)
				if alTruthy(xaAirErrP(rr)) {
					return rr
				} else {
					return xaAirOk(alCons(alTail(r0), alTail(rr)))
				}
			}
		} else if (alEqual(op, "h.refine") && alEqual(n, 2)) {
			r0 := xaAirParseOperand(a0)
			if alTruthy(xaAirErrP(r0)) {
				return r0
			} else {
				r1 := xaAirParseFactArg(nth(1, rawArgs))
				if alTruthy(xaAirErrP(r1)) {
					return r1
				} else {
					return xaAirOk([]any{alTail(r0), alTail(r1)})
				}
			}
		} else if (alEqual(op, "h.catch.enter") && alEqual(n, 1)) {
			br1 := func() any { if (pairp(a0) && alTruthy(xaAirProperListP(a0)) && alEqual(xaAirIdentStr(alHead(a0)), "blk")) { return xaAirParseBlkRef(alTail(a0)) }; return xaAirParseBlkRef(a0) }()
			if alTruthy(xaAirErrP(br1)) {
				return br1
			} else {
				return xaAirOk([]any{alTail(br1)})
			}
		} else if (alEqual(op, "l.fcmp") &&
			alEqual(n, 3) &&
			(symbolp(a0) ||
				stringp(a0) ||
				(pairp(a0) && alTruthy(xaAirProperListP(a0)) && alEqual(xaAirIdentStr(alHead(a0)), "sym")))) {
			return xaAirParseSym0AndRest(a0, rest)
		} else if (alEqual(op, "v.reduce") &&
			(alEqual(n, 2) || alEqual(n, 3)) &&
			(symbolp(a0) ||
				stringp(a0) ||
				(pairp(a0) && alTruthy(xaAirProperListP(a0)) && alEqual(xaAirIdentStr(alHead(a0)), "sym")))) {
			return xaAirParseSym0AndRest(a0, rest)
		} else if (alEqual(op, "l.fence") && alEqual(n, 1) && symbolp(a0)) {
			s := xaAirIdentStr(a0)
			if (s == nil) {
				return xaAirErr("air-parse: empty fence ordering")
			} else {
				return xaAirOk([]any{[]any{alSym("imm-sym"), s}})
			}
		} else if alEqual(op, "h.struct.new") {
			k0 := xaAirIdentStr(a0)
			if (stringp(k0) && (!(xaAirKindInfo(k0) == nil))) {
				rr := xaAirParseOpListLoop(rest, nil)
				if alTruthy(xaAirErrP(rr)) {
					return rr
				} else {
					return xaAirOk(alCons([]any{alSym("imm-kind"), k0}, alTail(rr)))
				}
			} else {
				return xaAirParseOpListLoop(rawArgs, nil)
			}
		} else if (alEqual(op, "h.struct.get") && alEqual(n, 3)) {
			k0 := xaAirIdentStr(a0)
			if (stringp(k0) && (!(xaAirKindInfo(k0) == nil))) {
				rr := xaAirParseOpListLoop(rest, nil)
				if alTruthy(xaAirErrP(rr)) {
					return rr
				} else {
					return xaAirOk(alCons([]any{alSym("imm-kind"), k0}, alTail(rr)))
				}
			} else {
				return xaAirParseOpListLoop(rawArgs, nil)
			}
		} else if alEqual(op, "h.case") {
			r0 := xaAirParseOperand(a0)
			if alTruthy(xaAirErrP(r0)) {
				return r0
			} else {
				rr := xaAirParseHcaseTail(rest)
				if alTruthy(xaAirErrP(rr)) {
					return rr
				} else {
					return xaAirOk(alCons(alTail(r0), alTail(rr)))
				}
			}
		} else {
			return xaAirParseOpListLoop(rawArgs, nil)
		}
	}
}

// Parses a single SSA destination as either a bare name (defaulting to val) or (name type).
func xaAirParseDstSpec(spec any) any {
	if symbolp(spec) {
		nm := xaAirValIdentStr(spec)
		if (nm == nil) {
			return xaAirErr("air-parse: invalid dst name")
		} else {
			return xaAirOk([]any{nm, "val"})
		}
	} else if stringp(spec) {
		nm := xaAirValIdentStr(spec)
		if (nm == nil) {
			return xaAirErr("air-parse: invalid dst name")
		} else {
			return xaAirOk([]any{nm, "val"})
		}
	} else if (pairp(spec) && alTruthy(xaAirProperListP(spec)) && alEqual(xaListLen(spec), 2)) {
		nm := xaAirValIdentStr(alHead(spec))
		if (nm == nil) {
			return xaAirErr("air-parse: dst name must be non-empty symbol or string (not t)")
		} else {
			tr := xaAirParseType(nth(1, spec))
			if alTruthy(xaAirErrP(tr)) {
				return tr
			} else {
				return xaAirOk([]any{nm, alTail(tr)})
			}
		}
	} else {
		return xaAirErr("air-parse: malformed dst spec")
	}
}

// Tail-recursively parses a multi-destination list for instructions returning multiple SSA values.
func xaAirParseDstsLoop(xs any, acc any) any {
	if (xs == nil) {
		return xaAirOk(reverse(acc))
	} else {
		dr := xaAirParseDstSpec(alHead(xs))
		if alTruthy(xaAirErrP(dr)) {
			return dr
		} else {
			return xaAirParseDstsLoop(alTail(xs), alCons(alTail(dr), acc))
		}
	}
}

// Disambiguates a single typed destination (v i64) from a 2-element list of untyped destinations.
func xaAirSingleTypedDstP(dstForm any) any {
	if (pairp(dstForm) && alTruthy(xaAirProperListP(dstForm)) && alEqual(xaListLen(dstForm), 2)) {
		nm := alHead(dstForm)
		ty := nth(1, dstForm)
		return ((!(xaAirValIdentStr(nm) == nil)) && (!alTruthy(xaAirErrP(xaAirParseType(ty)))))
	} else {
		return nil
	}
}

// Parses the destination clause of (= dst ...) for bare, single-typed, or multi-value bindings.
func xaAirParseDsts(dstForm any) any {
	if (dstForm == nil) {
		return xaAirOk(nil)
	} else if symbolp(dstForm) {
		nm := xaAirValIdentStr(dstForm)
		if (nm == nil) {
			return xaAirErr("air-parse: invalid dst name")
		} else {
			return xaAirOk([]any{[]any{nm, "val"}})
		}
	} else if alTruthy(xaAirSingleTypedDstP(dstForm)) {
		tr := xaAirParseType(nth(1, dstForm))
		return xaAirOk([]any{[]any{xaAirValIdentStr(alHead(dstForm)), alTail(tr)}})
	} else if (pairp(dstForm) && alTruthy(xaAirProperListP(dstForm))) {
		return xaAirParseDstsLoop(dstForm, nil)
	} else {
		return xaAirErr("air-parse: malformed dst list")
	}
}

// Parses a single AIR instruction in either (= dst (op ...)) or void (op ...) form with trailing clauses.
func xaAirParseInst(form any) any {
	if (!(pairp(form) && alTruthy(xaAirProperListP(form)))) {
		return xaAirErr("air-parse: malformed instruction")
	} else {
		hd := xaAirIdentStr(alHead(form))
		if alEqual(hd, "=") {
			if (xaListLen(form) < 3) {
				return xaAirErr("air-parse: (= dst (op ...)) requires dst and op form")
			} else {
				dr := xaAirParseDsts(nth(1, form))
				opform := nth(2, form)
				clauses := alTail(alTail(alTail(form)))
				if alTruthy(xaAirErrP(dr)) {
					return dr
				} else if (alTail(dr) == nil) {
					return xaAirErr("air-parse: = requires at least one destination")
				} else if (!(pairp(opform) && alTruthy(xaAirProperListP(opform)))) {
					return xaAirErr("air-parse: expected (op args...) in =")
				} else {
					op := xaAirIdentStr(alHead(opform))
					if (op == nil) {
						return xaAirErr("air-parse: op must be non-empty symbol or string")
					} else {
						ar := xaAirParseOpArgs(op, alTail(opform))
						cr := xaAirParseClausesLoop(clauses, nil, nil, nil)
						if alTruthy(xaAirErrP(ar)) {
							return ar
						} else if alTruthy(xaAirErrP(cr)) {
							return cr
						} else {
							cinfo := alTail(cr)
							return xaAirOk(xaAirMkInst(alTail(dr), op, alTail(ar), nth(0, cinfo), nth(1, cinfo), nth(2, cinfo)))
						}
					}
				}
			}
		} else {
			split := xaAirSplitTailClausesLoop(reverse(alTail(form)), nil)
			rawArgs := alHead(split)
			clauses := alTail(split)
			if (hd == nil) {
				return xaAirErr("air-parse: op must be non-empty symbol or string")
			} else {
				ar := xaAirParseOpArgs(hd, rawArgs)
				cr := xaAirParseClausesLoop(clauses, nil, nil, nil)
				if alTruthy(xaAirErrP(ar)) {
					return ar
				} else if alTruthy(xaAirErrP(cr)) {
					return cr
				} else {
					cinfo := alTail(cr)
					return xaAirOk(xaAirMkInst(nil, hd, alTail(ar), nth(0, cinfo), nth(1, cinfo), nth(2, cinfo)))
				}
			}
		}
	}
}

// Parses a jump terminator supporting both (jump (blk args...)) and shorthand (jump blk args...).
func xaAirParseJumpTerm(rawArgs any) any {
	if (rawArgs == nil) {
		return xaAirErr("air-parse: jump requires target block")
	} else if (alEqual(xaListLen(rawArgs), 1) && pairp(alHead(rawArgs))) {
		br1 := xaAirParseBlkRef(alHead(rawArgs))
		if alTruthy(xaAirErrP(br1)) {
			return br1
		} else {
			return xaAirOk([]any{alTail(br1)})
		}
	} else {
		bn := xaAirIdentStr(alHead(rawArgs))
		if (bn == nil) {
			return xaAirErr("air-parse: jump target must be block name")
		} else {
			ar := xaAirParseBlkRefArgs(alTail(rawArgs), nil)
			if alTruthy(xaAirErrP(ar)) {
				return ar
			} else {
				return xaAirOk([]any{[]any{alSym("blk-ref"), bn, alTail(ar)}})
			}
		}
	}
}

// Parses a conditional br terminator's condition operand and true/false block references.
func xaAirParseBrTerm(rawArgs any) any {
	if (!(alEqual(xaListLen(rawArgs), 3))) {
		return xaAirErr("air-parse: br requires cond and 2 branch targets")
	} else {
		cnd := xaAirParseOperand(nth(0, rawArgs))
		b1 := xaAirParseBlkRef(nth(1, rawArgs))
		b2 := xaAirParseBlkRef(nth(2, rawArgs))
		if alTruthy(xaAirErrP(cnd)) {
			return cnd
		} else if alTruthy(xaAirErrP(b1)) {
			return b1
		} else if alTruthy(xaAirErrP(b2)) {
			return b2
		} else {
			return xaAirOk([]any{alTail(cnd), alTail(b1), alTail(b2)})
		}
	}
}

// Splits flat switch arguments at the (default ...) clause into arms, default, and trailing clauses.
func xaAirSplitSwitchFlat(xs any, acc any) any {
	if (xs == nil) {
		return xaAirErr("air-parse: switch missing (default ...) clause")
	} else if alTruthy(xaAirDefaultClauseP(alHead(xs))) {
		return xaAirOk([]any{reverse(acc), alHead(xs), alTail(xs)})
	} else {
		return xaAirSplitSwitchFlat(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Parses a switch terminator in grouped or flat arm syntax along with its default target and clauses.
func xaAirParseSwitchTerm(rawArgs any) any {
	if (xaListLen(rawArgs) < 2) {
		return xaAirErr("air-parse: switch requires value, arms, and default")
	} else {
		vr := xaAirParseOperand(alHead(rawArgs))
		rest := alTail(rawArgs)
		if alTruthy(xaAirErrP(vr)) {
			return vr
		} else {
			r1 := alHead(rest)
			if (alTruthy(xaAirGroupedSwArmsP(r1)) &&
				(xaListLen(rest) >= 2) &&
				alTruthy(xaAirDefaultClauseP(nth(1, rest)))) {
				ar := xaAirParseSwArmsLoop(r1, nil)
				dr := xaAirParseBlkRef(nth(1, nth(1, rest)))
				cr := xaAirParseClausesLoop(alTail(alTail(rest)), nil, nil, nil)
				if alTruthy(xaAirErrP(ar)) {
					return ar
				} else if alTruthy(xaAirErrP(dr)) {
					return dr
				} else if alTruthy(xaAirErrP(cr)) {
					return cr
				} else {
					return xaAirOk([]any{alCons(alTail(vr), xaAppendFast(alTail(ar), []any{alTail(dr)})), alTail(cr)})
				}
			} else {
				sr := xaAirSplitSwitchFlat(rest, nil)
				if alTruthy(xaAirErrP(sr)) {
					return sr
				} else {
					sinfo := alTail(sr)
					ar := xaAirParseSwArmsLoop(nth(0, sinfo), nil)
					dr := xaAirParseBlkRef(nth(1, nth(1, sinfo)))
					cr := xaAirParseClausesLoop(nth(2, sinfo), nil, nil, nil)
					if alTruthy(xaAirErrP(ar)) {
						return ar
					} else if alTruthy(xaAirErrP(dr)) {
						return dr
					} else if alTruthy(xaAirErrP(cr)) {
						return cr
					} else {
						return xaAirOk([]any{alCons(alTail(vr), xaAppendFast(alTail(ar), []any{alTail(dr)})), alTail(cr)})
					}
				}
			}
		}
	}
}

// Validates that a parsed terminator carries no (facts ...) clause and constructs the air-term record.
func xaAirFinishTerm(op any, args any, ci any) any {
	if (!(nth(0, ci) == nil)) {
		return xaAirErr("air-parse: terminators cannot have (facts ...) clause")
	} else {
		return xaAirOk(xaAirMkTerm(op, args, nth(1, ci), nth(2, ci)))
	}
}

// Parses a basic block's final terminator form (br, switch, jump, ret, tailcall, trap, unreachable, h.catch-ret).
func xaAirParseTerm(form any) any {
	if (!(pairp(form) && alTruthy(xaAirProperListP(form)))) {
		return xaAirErr("air-parse: malformed terminator")
	} else {
		op := xaAirIdentStr(alHead(form))
		if (op == nil) {
			return xaAirErr("air-parse: terminator op must be symbol or string")
		} else if alEqual(op, "=") {
			return xaAirErr("air-parse: block cannot end with = instruction")
		} else if alEqual(op, "br") {
			raw := alTail(form)
			if (xaListLen(raw) < 3) {
				return xaAirErr("air-parse: br requires cond and 2 targets")
			} else {
				fixed := []any{nth(0, raw), nth(1, raw), nth(2, raw)}
				clauses := alTail(alTail(alTail(raw)))
				brr := xaAirParseBrTerm(fixed)
				cr := xaAirParseClausesLoop(clauses, nil, nil, nil)
				if alTruthy(xaAirErrP(brr)) {
					return brr
				} else if alTruthy(xaAirErrP(cr)) {
					return cr
				} else {
					return xaAirFinishTerm(op, alTail(brr), alTail(cr))
				}
			}
		} else if alEqual(op, "switch") {
			swr := xaAirParseSwitchTerm(alTail(form))
			if alTruthy(xaAirErrP(swr)) {
				return swr
			} else {
				swi := alTail(swr)
				return xaAirFinishTerm(op, nth(0, swi), nth(1, swi))
			}
		} else if alEqual(op, "jump") {
			raw := alTail(form)
			if (raw == nil) {
				return xaAirErr("air-parse: jump requires target block")
			} else {
				split := xaAirSplitTailClausesLoop(reverse(alTail(raw)), nil)
				rawArgs := alCons(alHead(raw), alHead(split))
				clauses := alTail(split)
				ar := xaAirParseJumpTerm(rawArgs)
				cr := xaAirParseClausesLoop(clauses, nil, nil, nil)
				if alTruthy(xaAirErrP(ar)) {
					return ar
				} else if alTruthy(xaAirErrP(cr)) {
					return cr
				} else {
					return xaAirFinishTerm(op, alTail(ar), alTail(cr))
				}
			}
		} else {
			split := xaAirSplitTailClausesLoop(reverse(alTail(form)), nil)
			rawArgs := alHead(split)
			clauses := alTail(split)
			ar := xaAirParseOpArgs(op, rawArgs)
			cr := xaAirParseClausesLoop(clauses, nil, nil, nil)
			if alTruthy(xaAirErrP(ar)) {
				return ar
			} else if alTruthy(xaAirErrP(cr)) {
				return cr
			} else {
				return xaAirFinishTerm(op, alTail(ar), alTail(cr))
			}
		}
	}
}

// Tests whether an opcode mnemonic names a block terminator rather than an ordinary instruction.
func xaAirTermOpP(op any) any {
	info := xaAirOpInfoTerm(op)
	return (!(info == nil))
}

// Tail-recursively parses a list of non-empty symbol or string attribute tags.
func xaAirParseStrAttrsLoop(xs any, acc any) any {
	if (xs == nil) {
		return xaAirOk(reverse(acc))
	} else {
		s := xaAirIdentStr(alHead(xs))
		if stringp(s) {
			return xaAirParseStrAttrsLoop(alTail(xs), alCons(s, acc))
		} else {
			return xaAirErr("air-parse: attr must be non-empty symbol or string")
		}
	}
}

// Parses a block's body forms into sequential instructions and requires the final form to be a terminator.
func xaAirParseBlkInstsLoop(xs any, acc any) any {
	if (xs == nil) {
		return xaAirErr("air-parse: block missing terminator")
	} else if (alTail(xs) == nil) {
		lastf := alHead(xs)
		if (!(pairp(lastf) && alTruthy(xaAirProperListP(lastf)))) {
			return xaAirErr("air-parse: malformed block terminator")
		} else {
			hd := xaAirIdentStr(alHead(lastf))
			if alEqual(hd, "=") {
				return xaAirErr("air-parse: block cannot end with = instruction")
			} else if (stringp(hd) && (!alTruthy(xaAirTermOpP(hd))) && (!(xaAirOpInfo(hd) == nil))) {
				return xaAirErr(alCat("air-parse: block missing terminator after ", hd))
			} else {
				tr := xaAirParseTerm(lastf)
				if alTruthy(xaAirErrP(tr)) {
					return tr
				} else {
					return xaAirOk(alCons(reverse(acc), alTail(tr)))
				}
			}
		}
	} else {
		ir := xaAirParseInst(alHead(xs))
		if alTruthy(xaAirErrP(ir)) {
			return ir
		} else {
			return xaAirParseBlkInstsLoop(alTail(xs), alCons(alTail(ir), acc))
		}
	}
}

// Parses a (block name (params...) [(attrs ...)] insts... term) form into an air-blk record.
func xaAirParseBlock(form any, blkId any) any {
	if (!(pairp(form) && alTruthy(xaAirProperListP(form)) && (xaListLen(form) >= 4))) {
		return xaAirErr("air-parse: malformed block form")
	} else {
		hd := xaAirIdentStr(alHead(form))
		bname := xaAirIdentStr(nth(1, form))
		pforms := nth(2, form)
		rest := alTail(alTail(alTail(form)))
		if (!(alEqual(hd, "block"))) {
			return xaAirErr("air-parse: expected (block ...)")
		} else if (bname == nil) {
			return xaAirErr("air-parse: block name must be non-empty symbol or string")
		} else if (!alTruthy(xaAirProperListP(pforms))) {
			return xaAirErr("air-parse: block params must be a proper list")
		} else {
			pr := xaAirParseParamsLoop(pforms, nil)
			if alTruthy(xaAirErrP(pr)) {
				return pr
			} else {
				hasAttrs := alAnd(
					pairp(rest),
					func() any {
						return alAnd(
							pairp(alHead(rest)),
							func() any {
								return alAnd(
									xaAirProperListP(alHead(rest)),
									func() any {
										return alEqual(xaAirIdentStr(alHead(alHead(rest))), "attrs")
									},
								)
							},
						)
					},
				)
				ar := func() any { if alTruthy(hasAttrs) { return xaAirParseStrAttrsLoop(alTail(alHead(rest)), nil) }; return xaAirOk(nil) }()
				body := func() any { if alTruthy(hasAttrs) { return alTail(rest) }; return rest }()
				if alTruthy(xaAirErrP(ar)) {
					return ar
				} else {
					br1 := xaAirParseBlkInstsLoop(body, nil)
					if alTruthy(xaAirErrP(br1)) {
						return br1
					} else {
						ilist := alHead(alTail(br1))
						term := alTail(alTail(br1))
						return xaAirOk(xaAirMkBlk(blkId, bname, alTail(pr), xaAirListToVec(ilist), term, alTail(ar)))
					}
				}
			}
		}
	}
}

// Registers block parameter SSA bindings into the function value table, rejecting duplicate names.
func xaAirRegParamsValtbl(params any, blkId any, valtbl any, valordRev any, vid any) any {
	if (params == nil) {
		return xaAirOk([]any{valtbl, valordRev, vid})
	} else {
		p := alHead(params)
		pname := nth(0, p)
		pty := nth(1, p)
		pfacts := nth(2, p)
		if alTruthy(xaSbHasP(pname, valtbl)) {
			return xaAirErr(alCat("air-parse: duplicate SSA value ", pname))
		} else {
			return xaAirRegParamsValtbl(
				alTail(params),
				blkId,
				xaSbPut(pname, []any{vid, pty, pfacts, blkId, -1, "param"}, valtbl),
				alCons(pname, valordRev),
				alWrap((vid + 1)),
			)
		}
	}
}

// Registers an instruction's SSA destination bindings into the value table, rejecting duplicate names.
func xaAirRegDstsValtbl(dsts any, op any, facts any, blkId any, idx any, valtbl any, valordRev any, vid any) any {
	if (dsts == nil) {
		return xaAirOk([]any{valtbl, valordRev, vid})
	} else {
		d := alHead(dsts)
		dname := nth(0, d)
		dty := nth(1, d)
		if alTruthy(xaSbHasP(dname, valtbl)) {
			return xaAirErr(alCat("air-parse: duplicate SSA value ", dname))
		} else {
			return xaAirRegDstsValtbl(
				alTail(dsts),
				op,
				facts,
				blkId,
				idx,
				xaSbPut(dname, []any{vid, dty, facts, blkId, idx, op}, valtbl),
				alCons(dname, valordRev),
				alWrap((vid + 1)),
			)
		}
	}
}

// Walks all instructions in a block to populate the function's SSA value table and definition order.
func xaAirRegInstsValtbl(insts any, i any, n any, blkId any, valtbl any, valordRev any, vid any) any {
	if (i >= n) {
		return xaAirOk([]any{valtbl, valordRev, vid})
	} else {
		ins := alVecRef(insts, i)
		dsts := xaAirInstDsts(ins)
		op := xaAirInstOp(ins)
		facts := xaAirInstFacts(ins)
		str := xaAirRegDstsValtbl(dsts, op, facts, blkId, i, valtbl, valordRev, vid)
		if alTruthy(xaAirErrP(str)) {
			return str
		} else {
			st := alTail(str)
			return xaAirRegInstsValtbl(insts, alWrap((i + 1)), n, blkId, nth(0, st), nth(1, st), nth(2, st))
		}
	}
}

// Parses all blocks in a function while building its value table, definition order, and block-name index.
func xaAirParseBlocksLoop(bforms any, blkId any, blkAcc any, valtbl any, valordRev any, vid any, blkidx any) any {
	if (bforms == nil) {
		return xaAirOk([]any{reverse(blkAcc), valtbl, reverse(valordRev), blkidx})
	} else {
		br1 := xaAirParseBlock(alHead(bforms), blkId)
		if alTruthy(xaAirErrP(br1)) {
			return br1
		} else {
			blk := alTail(br1)
			bname := xaAirBlkName(blk)
			nblkidx := func() any { if (!(alTruthy(xaSbHasP(bname, blkidx)))) { return xaSbPut(bname, blkId, blkidx) }; return blkidx }()
			stpr := xaAirRegParamsValtbl(xaAirBlkParams(blk), blkId, valtbl, valordRev, vid)
			if alTruthy(xaAirErrP(stpr)) {
				return stpr
			} else {
				stp := alTail(stpr)
				insts := xaAirBlkInsts(blk)
				stir := xaAirRegInstsValtbl(insts, 0, alLen(insts), blkId, nth(0, stp), nth(1, stp), nth(2, stp))
				if alTruthy(xaAirErrP(stir)) {
					return stir
				} else {
					sti := alTail(stir)
					return xaAirParseBlocksLoop(
						alTail(bforms),
						alWrap((blkId + 1)),
						alCons(blk, blkAcc),
						nth(0, sti),
						nth(1, sti),
						nth(2, sti),
						nblkidx,
					)
				}
			}
		}
	}
}

// Validates that an (entry ...) function attribute lists at least one valid exported alias.
func xaAirEntryAttrValidP(xs any) any {
	return alAnd(pairp(xs), func() any { return xaAirEntryAliasesOkP(xs) })
}

// Checks that every entry-point alias in an (entry ...) attribute is a non-empty string or non-t symbol.
func xaAirEntryAliasesOkP(xs any) any {
	if (xs == nil) {
		return true
	} else {
		a := alHead(xs)
		if ((stringp(a) && (alLen(a) > 0)) ||
			(symbolp(a) && (!(alEqual(a, true))) && (alLen(symbolToString(a)) > 0))) {
			return xaAirEntryAliasesOkP(alTail(xs))
		} else {
			return nil
		}
	}
}

// Parses a function's (attrs ...) clause, folding effects/caps bitmasks and preserving extra attributes.
func xaAirParseFnAttrsLoop(xs any, effs any, caps any, attrs any) any {
	if (xs == nil) {
		return xaAirOk([]any{effs, caps, reverse(attrs)})
	} else {
		x := alHead(xs)
		if (pairp(x) && alTruthy(xaAirProperListP(x)) && alEqual(xaAirIdentStr(alHead(x)), "effects")) {
			er := xaAirParseEffsLoop(alTail(x), effs)
			if alTruthy(xaAirErrP(er)) {
				return er
			} else {
				return xaAirParseFnAttrsLoop(alTail(xs), alTail(er), caps, attrs)
			}
		} else if (pairp(x) && alTruthy(xaAirProperListP(x)) && alEqual(xaAirIdentStr(alHead(x)), "caps")) {
			cr := xaAirParseCapsLoop(alTail(x), caps)
			if alTruthy(xaAirErrP(cr)) {
				return cr
			} else {
				return xaAirParseFnAttrsLoop(alTail(xs), effs, alTail(cr), attrs)
			}
		} else if (pairp(x) && alTruthy(xaAirProperListP(x)) && alEqual(xaAirIdentStr(alHead(x)), "entry")) {
			if alTruthy(xaAirEntryAttrValidP(alTail(x))) {
				return xaAirParseFnAttrsLoop(alTail(xs), effs, caps, alCons(alCons(alSym("entry"), alTail(x)), attrs))
			} else {
				return xaAirErr("air-parse: (entry ...) requires non-empty string or symbol aliases")
			}
		} else if (symbolp(x) || stringp(x)) {
			s := xaAirIdentStr(x)
			if stringp(s) {
				return xaAirParseFnAttrsLoop(alTail(xs), effs, caps, alCons(s, attrs))
			} else {
				return xaAirErr("air-parse: empty function attr")
			}
		} else if (pairp(x) && alTruthy(xaAirProperListP(x))) {
			return xaAirParseFnAttrsLoop(alTail(xs), effs, caps, alCons(x, attrs))
		} else {
			return xaAirErr("air-parse: invalid function attr")
		}
	}
}

// Parses a (func name (params) [-> (rets)] [(attrs ...)] blocks...) form into an air-fn record.
func xaAirParseFunc(form any) any {
	if (!(pairp(form) && alTruthy(xaAirProperListP(form)) && (xaListLen(form) >= 4))) {
		return xaAirErr("air-parse: malformed func form")
	} else {
		hd := xaAirIdentStr(alHead(form))
		fname := xaAirIdentStr(nth(1, form))
		pforms := nth(2, form)
		afterP := alTail(alTail(alTail(form)))
		if (!(alEqual(hd, "func"))) {
			return xaAirErr("air-parse: expected (func ...)")
		} else if (fname == nil) {
			return xaAirErr("air-parse: func name must be non-empty symbol or string")
		} else if (!alTruthy(xaAirProperListP(pforms))) {
			return xaAirErr("air-parse: func params must be a proper list")
		} else {
			pr := xaAirParseParamsLoop(pforms, nil)
			if alTruthy(xaAirErrP(pr)) {
				return pr
			} else {
				dpr := xaAirCheckDupParamsLoop(alTail(pr), nil)
				if alTruthy(xaAirErrP(dpr)) {
					return dpr
				} else {
					hasArrow := (pairp(afterP) && alEqual(xaAirIdentStr(alHead(afterP)), "->"))
					rr := func() any { if alTruthy(hasArrow) { return func() any { if (pairp(alTail(afterP)) && alTruthy(xaAirProperListP(nth(1, afterP)))) { return xaAirParseRetsLoop(nth(1, afterP), nil) }; return xaAirErr("air-parse: -> must be followed by proper return type list") }() }; return xaAirOk(nil) }()
					body0 := func() any { if alTruthy(hasArrow) { return alTail(alTail(afterP)) }; return afterP }()
					if alTruthy(xaAirErrP(rr)) {
						return rr
					} else {
						hasAttrs := alAnd(
							pairp(body0),
							func() any {
								return alAnd(
									pairp(alHead(body0)),
									func() any {
										return alAnd(
											xaAirProperListP(alHead(body0)),
											func() any {
												return alEqual(xaAirIdentStr(alHead(alHead(body0))), "attrs")
											},
										)
									},
								)
							},
						)
						ar := func() any { if alTruthy(hasAttrs) { return xaAirParseFnAttrsLoop(alTail(alHead(body0)), 0, 0, nil) }; return xaAirOk([]any{0, 0, nil}) }()
						bforms := func() any { if alTruthy(hasAttrs) { return alTail(body0) }; return body0 }()
						if alTruthy(xaAirErrP(ar)) {
							return ar
						} else if (bforms == nil) {
							return xaAirErr("air-parse: func requires at least one block")
						} else {
							br1 := xaAirParseBlocksLoop(bforms, 0, nil, nil, nil, 0, nil)
							if alTruthy(xaAirErrP(br1)) {
								return br1
							} else {
								ai := alTail(ar)
								bi := alTail(br1)
								return xaAirOk(
									xaAirMkFn(
										fname,
										alTail(pr),
										alTail(rr),
										nth(0, ai),
										nth(1, ai),
										xaAirListToVec(nth(0, bi)),
										nth(1, bi),
										nth(2, bi),
										nth(3, bi),
										nth(2, ai),
									),
								)
							}
						}
					}
				}
			}
		}
	}
}

// Tests whether a value is a non-float integer in the unsigned byte range 0..255.
func xaAirVByteIntP(x any) any {
	return (numberp(x) && (!f64p(x)) && (x >= 0) && (x <= 255))
}

// Validates that a proper list contains only unsigned byte integers (0..255) for static data payloads.
func xaAirVByteListOkP(xs any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		if alTruthy(xaAirVByteIntP(alHead(xs))) {
			return xaAirVByteListOkP(alTail(xs))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Tail-recursively verifies that every element of a vector is an unsigned byte (0..255).
func xaAirVByteVecOkLoop(v any, i any, n any) any {
	if (i >= n) {
		return true
	} else if alTruthy(xaAirVByteIntP(alVecRef(v, i))) {
		return xaAirVByteVecOkLoop(v, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Tests whether a value is a vector of valid unsigned bytes (0..255).
func xaAirVByteVecOkP(v any) any {
	return alAnd(vecp(v), func() any { return xaAirVByteVecOkLoop(v, 0, alLen(v)) })
}

// Validates static (data ...) payload shapes for bytes (string/byte-list/byte-vec) and raw (plus integers).
func xaAirVDataPayloadOkP(kind any, payload any) any {
	if alEqual(kind, "bytes") {
		return alOr(
			stringp(payload),
			func() any {
				return alOr(xaAirVByteListOkP(payload), func() any { return xaAirVByteVecOkP(payload) })
			},
		)
	} else if alEqual(kind, "raw") {
		return alOr(
			(numberp(payload) && (!f64p(payload))),
			func() any {
				return alOr(
					stringp(payload),
					func() any {
						return alOr(xaAirVByteListOkP(payload), func() any { return xaAirVByteVecOkP(payload) })
					},
				)
			},
		)
	} else {
		return true
	}
}

// Checks whether a static data kind is a known heap header kind, bytes, or raw.
func xaAirDataKindValidP(k any) any {
	return ((!(xaAirKindInfo(k) == nil)) || alEqual(k, "bytes") || alEqual(k, "raw"))
}

// Parses a module-level (data label kind payload) declaration after validating its kind and payload.
func xaAirParseData(form any) any {
	if (!(pairp(form) && alTruthy(xaAirProperListP(form)) && alEqual(xaListLen(form), 4))) {
		return xaAirErr("air-parse: (data LABEL KIND PAYLOAD) expects 3 arguments")
	} else {
		lbl := xaAirIdentStr(nth(1, form))
		kind := xaAirIdentStr(nth(2, form))
		payload := nth(3, form)
		if ((!stringp(lbl)) || (!stringp(kind))) {
			return xaAirErr("air-parse: data label and kind must be non-empty symbols or strings")
		} else if (!alTruthy(xaAirDataKindValidP(kind))) {
			return xaAirErr(alCat("air-parse: invalid data kind ", kind))
		} else if (!(alTruthy(xaAirVDataPayloadOkP(kind, payload)))) {
			return xaAirErr(xaCat4("air-parse: invalid ", kind, " data payload on ", lbl))
		} else {
			return xaAirOk([]any{lbl, kind, payload})
		}
	}
}

// Partitions top-level module body forms into (attrs ...), (data ...), and (func ...) lists.
func xaAirParseModItems(items any, dataAcc any, fnAcc any, attrAcc any) any {
	if (items == nil) {
		return xaAirOk([]any{reverse(dataAcc), reverse(fnAcc), reverse(attrAcc)})
	} else {
		it := alHead(items)
		if (!(pairp(it) && alTruthy(xaAirProperListP(it)))) {
			return xaAirErr("air-parse: malformed module item")
		} else {
			hd := xaAirIdentStr(alHead(it))
			if alEqual(hd, "attrs") {
				ar := xaAirParseStrAttrsLoop(alTail(it), nil)
				if alTruthy(xaAirErrP(ar)) {
					return ar
				} else {
					return xaAirParseModItems(alTail(items), dataAcc, fnAcc, xaRevPrepend(alTail(ar), attrAcc))
				}
			} else if alEqual(hd, "data") {
				dr := xaAirParseData(it)
				if alTruthy(xaAirErrP(dr)) {
					return dr
				} else {
					return xaAirParseModItems(alTail(items), alCons(alTail(dr), dataAcc), fnAcc, attrAcc)
				}
			} else if alEqual(hd, "func") {
				fr := xaAirParseFunc(it)
				if alTruthy(xaAirErrP(fr)) {
					return fr
				} else {
					return xaAirParseModItems(alTail(items), dataAcc, alCons(alTail(fr), fnAcc), attrAcc)
				}
			} else {
				return xaAirErr(alCat("air-parse: unknown module item ", func() any { if stringp(hd) { return hd }; return "" }()))
			}
		}
	}
}

// Parses an (air-module name ...) S-expression into a complete air-mod record.
func xaAirParseMod(form any) any {
	if (!(pairp(form) && alTruthy(xaAirProperListP(form)) && (xaListLen(form) >= 2))) {
		return xaAirErr("air-parse: expected (air-module NAME ...)")
	} else {
		hd := xaAirIdentStr(alHead(form))
		mname := xaAirIdentStr(nth(1, form))
		if (!(alEqual(hd, "air-module"))) {
			return xaAirErr("air-parse: expected air-module")
		} else if (mname == nil) {
			return xaAirErr("air-parse: module name must be non-empty symbol or string")
		} else {
			ir := xaAirParseModItems(alTail(alTail(form)), nil, nil, nil)
			if alTruthy(xaAirErrP(ir)) {
				return ir
			} else {
				info := alTail(ir)
				return xaAirOk(xaAirMkMod(mname, nth(0, info), nth(1, info), nth(2, info)))
			}
		}
	}
}

// Reads textual AIR source via xa-std-parse-lisp and parses its single top-level air-module.
func xaAirParseStr(src any) any {
	if (!stringp(src)) {
		return xaAirErr("air-parse: expected string source")
	} else {
		forms := xaStdParseLisp(src)
		if (forms == nil) {
			return xaAirErr("air-parse: empty input")
		} else if (!alTruthy(xaAirProperListP(forms))) {
			return xaAirErr("air-parse: malformed top-level forms")
		} else if pairp(alTail(forms)) {
			return xaAirErr("air-parse: expected single air-module form")
		} else {
			return xaAirParseMod(alHead(forms))
		}
	}
}

// Renders a normalized scalar or SIMD vector AIR type to its canonical S-expression string.
func xaAirFmtType(ty any) string {
	if stringp(ty) {
		return xaAirSymRepr(ty)
	} else if (pairp(ty) && alEqual(alHead(ty), alSym("vec"))) {
		return xaCat5("(v ", xaAirSymRepr(nth(1, ty)), " ", numberToString(nth(2, ty)), ")")
	} else {
		return "val"
	}
}

// Renders an atomic or structured AIR refinement fact (kind, tag, range, len-of) to canonical text.
func xaAirFmtFact(f any) string {
	if stringp(f) {
		return xaAirSymRepr(f)
	} else if pairp(f) {
		hd := alHead(f)
		if alEqual(hd, "kind") {
			return alCat("(kind ", alCat(xaAirSymRepr(nth(1, f)), ")"))
		} else if alEqual(hd, "tag") {
			return alCat("(tag ", alCat(numberToString(nth(1, f)), ")"))
		} else if alEqual(hd, "range") {
			return xaCat5("(range ", numberToString(nth(1, f)), " ", numberToString(nth(2, f)), ")")
		} else if alEqual(hd, "len-of") {
			return alCat("(len-of ", alCat(xaAirSymRepr(nth(1, f)), ")"))
		} else {
			return xaStdFormatSexp(f)
		}
	} else {
		return xaStdFormatSexp(f)
	}
}

// Tail-recursively formats a list of refinement facts into printable strings.
func xaAirFmtFactsLoop(fs []any, acc XaAirStrList) XaAirStrList {
	return xaAirMapListLoop(xaAirFmtFact, fs, acc)
}

// Formats a function or block parameter as (name type) or (name type (facts...)).
func xaAirFmtParam(p []any) string {
	nm := xaAirSymRepr(nth(0, p))
	ty := xaAirFmtType(nth(1, p))
	fs := nth(2, p)
	if (fs == nil) {
		return xaCat5("(", nm, " ", ty, ")")
	} else {
		return xaCat5("(", nm, " ", ty, xaCat3(" (", xaAirJoinSp(xaAirFmtFactsLoop(fs, nil)), "))"))
	}
}

// Formats a parameter list as a parenthesized, space-separated sequence.
func xaAirFmtParamsLoop(ps []any, acc XaAirStrList) string {
	if (ps == nil) {
		return xaCat3("(", xaAirJoinSp(reverse(acc)), ")")
	} else {
		return xaAirFmtParamsLoop(alTail(ps), alCons(xaAirFmtParam(alHead(ps)), acc))
	}
}

// Formats a function's return type list as a parenthesized, space-separated sequence.
func xaAirFmtRetsLoop(rs []any, acc XaAirStrList) string {
	if (rs == nil) {
		return xaCat3("(", xaAirJoinSp(reverse(acc)), ")")
	} else {
		return xaAirFmtRetsLoop(alTail(rs), alCons(xaAirFmtType(alHead(rs)), acc))
	}
}

// Renders a float immediate as (f literal) for hex/numeric literals or (f "str") for special values.
func xaAirFmtImmF(s string) string {
	if (alTruthy(xaAirHexImmP(s)) || alTruthy(xaStdFlLitP(s))) {
		return xaCat3("(f ", s, ")")
	} else {
		return xaCat3("(f ", xaStdEscapeStr(s), ")")
	}
}

// Renders a non-block-ref AIR operand (SSA var or tagged immediate) into canonical syntax.
func xaAirFmtSimpleOperand(opnd any) string {
	if (!pairp(opnd)) {
		return xaStdFormatSexp(opnd)
	} else {
		tag := alHead(opnd)
		if alEqual(tag, alSym("var")) {
			return xaAirSymRepr(nth(1, opnd))
		} else if alEqual(tag, alSym("imm-i")) {
			return xaCat3("(i ", numberToString(nth(1, opnd)), ")")
		} else if alEqual(tag, alSym("imm-f")) {
			return xaAirFmtImmF(nth(1, opnd))
		} else if alEqual(tag, alSym("imm-nil")) {
			return "nil"
		} else if alEqual(tag, alSym("imm-t")) {
			return "t"
		} else if alEqual(tag, alSym("imm-sym")) {
			return xaCat3("(sym ", xaAirSymRepr(nth(1, opnd)), ")")
		} else if alEqual(tag, alSym("imm-str")) {
			return xaCat3("(str ", xaStdEscapeStr(nth(1, opnd)), ")")
		} else if alEqual(tag, alSym("imm-data")) {
			return xaCat3("(data ", xaAirSymRepr(nth(1, opnd)), ")")
		} else if alEqual(tag, alSym("imm-type")) {
			return xaCat3("(type ", xaAirFmtType(nth(1, opnd)), ")")
		} else if alEqual(tag, alSym("imm-kind")) {
			return xaCat3("(kind ", xaAirSymRepr(nth(1, opnd)), ")")
		} else if alEqual(tag, alSym("imm-fact")) {
			return xaCat3("(fact ", xaAirFmtFact(nth(1, opnd)), ")")
		} else if alEqual(tag, alSym("blk-ref")) {
			panic("air-print: nested blk-ref not allowed in block-ref args")
		} else {
			return xaStdFormatSexp(opnd)
		}
	}
}

// Tail-recursively formats a list of simple operands into canonical text fragments.
func xaAirFmtSimpleOpListLoop(xs []any, acc XaAirStrList) XaAirStrList {
	return xaAirMapListLoop(xaAirFmtSimpleOperand, xs, acc)
}

// Renders a block reference as a parenthesized (label args...) form (used in switch and h.case arms).
func xaAirFmtBlkRefList(br1 []any) string {
	bn := xaAirSymRepr(nth(1, br1))
	args := nth(2, br1)
	if (args == nil) {
		return xaCat3("(", bn, ")")
	} else {
		return xaCat4("(", bn, " ", alCat(xaAirJoinSp(xaAirFmtSimpleOpListLoop(args, nil)), ")"))
	}
}

// Renders a br target as bare label when nullary or (label args...) when passing block arguments.
func xaAirFmtBlkRefBr(br1 []any) string {
	bn := xaAirSymRepr(nth(1, br1))
	args := nth(2, br1)
	if (args == nil) {
		return bn
	} else {
		return xaCat4("(", bn, " ", alCat(xaAirJoinSp(xaAirFmtSimpleOpListLoop(args, nil)), ")"))
	}
}

// Renders a switch arm key as a decimal integer or canonical AIR symbol.
func xaAirFmtSwKey(k any) string {
	if numberp(k) {
		return numberToString(k)
	} else {
		return xaAirSymRepr(k)
	}
}

// Renders a (sw-arm key blk-ref) entry as (key (label args...)).
func xaAirFmtSwArm(arm []any) string {
	k := xaAirFmtSwKey(nth(1, arm))
	br1 := xaAirFmtBlkRefList(nth(2, arm))
	return xaCat5("(", k, " ", br1, ")")
}

// Renders any instruction operand, including (blk label args...) references and sw-arm entries.
func xaAirFmtOperand(opnd any) string {
	if (!pairp(opnd)) {
		return xaStdFormatSexp(opnd)
	} else {
		tag := alHead(opnd)
		if alEqual(tag, alSym("blk-ref")) {
			bn := xaAirSymRepr(nth(1, opnd))
			args := nth(2, opnd)
			if (args == nil) {
				return xaCat3("(blk ", bn, ")")
			} else {
				return xaCat3("(blk ", bn, alCat(" ", alCat(xaAirJoinSp(xaAirFmtSimpleOpListLoop(args, nil)), ")")))
			}
		} else if alEqual(tag, alSym("sw-arm")) {
			return xaAirFmtSwArm(opnd)
		} else {
			return xaAirFmtSimpleOperand(opnd)
		}
	}
}

// Tail-recursively formats a list of general AIR operands into canonical strings.
func xaAirFmtOpListLoop(xs []any, acc XaAirStrList) XaAirStrList {
	return xaAirMapListLoop(xaAirFmtOperand, xs, acc)
}

// Renders an attribute entry as its dedicated clause (ord/reuse/cap/eff) or generic (attr k v).
func xaAirFmtAttr(kv any) any {
	if (!(pairp(kv) && pairp(alTail(kv)))) {
		return xaCat3("(attr unknown ", xaStdFormatSexp(kv), ")")
	} else {
		k := nth(0, kv)
		v := nth(1, kv)
		if alEqual(k, "ord") {
			return xaCat3(
				"(ord ",
				func() any { if stringp(v) { return xaAirSymRepr(v) }; return xaStdFormatSexp(v) }(),
				")",
			)
		} else if alEqual(k, "reuse") {
			if (v == nil) {
				return "(reuse nil)"
			} else {
				return "(reuse t)"
			}
		} else if alEqual(k, "cap") {
			return xaCat3(
				"(cap ",
				func() any { if stringp(v) { return xaAirSymRepr(v) }; return xaStdFormatSexp(v) }(),
				")",
			)
		} else if alEqual(k, "eff") {
			if numberp(v) {
				names := xaAirEffNames(v)
				if (names == nil) {
					return "(eff 0)"
				} else {
					return xaCat3("(eff ", xaAirJoinSp(names), ")")
				}
			} else {
				return xaCat3(
					"(eff ",
					func() any { if stringp(v) { return xaAirSymRepr(v) }; return xaStdFormatSexp(v) }(),
					")",
				)
			}
		} else {
			return xaCat5(
				"(attr ",
				func() any { if stringp(k) { return xaAirSymRepr(k) }; return xaStdFormatSexp(k) }(),
				" ",
				xaStdFormatSexp(v),
				")",
			)
		}
	}
}

// Tail-recursively formats an instruction or terminator attribute list into trailing clause strings.
func xaAirFmtAttrsClauses(attrs any, acc any) any {
	if (attrs == nil) {
		return reverse(acc)
	} else {
		return xaAirFmtAttrsClauses(alTail(attrs), alCons(xaAirFmtAttr(alHead(attrs)), acc))
	}
}

// Assembles trailing (facts ...), (src ...), and attribute clauses for canonical printing.
func xaAirFmtTailClauses(facts any, src any, attrs any) any {
	c1 := func() any { if (facts == nil) { return nil }; return []any{xaCat3("(facts ", xaAirJoinSp(xaAirFmtFactsLoop(facts, nil)), ")")} }()
	c2 := func() any { if (src == nil) { return c1 }; return xaAppendFast(c1, []any{xaCat3("(src ", numberToString(src), ")")}) }()
	c3 := func() any { if (attrs == nil) { return c2 }; return xaAppendFast(c2, xaAirFmtAttrsClauses(attrs, nil)) }()
	return c3
}

// Formats a single SSA destination binding as (name type).
func xaAirFmtDst(d any) any {
	return xaCat5("(", xaAirSymRepr(nth(0, d)), " ", xaAirFmtType(nth(1, d)), ")")
}

// Formats a multi-value SSA destination list as ((v1 t1) (v2 t2) ...).
func xaAirFmtDstsLoop(ds any, acc any) any {
	if (ds == nil) {
		return xaCat3("(", xaAirJoinSp(reverse(acc)), ")")
	} else {
		return xaAirFmtDstsLoop(alTail(ds), alCons(xaAirFmtDst(alHead(ds)), acc))
	}
}

// Formats an instruction's destination list, omitting outer parens for single-result bindings.
func xaAirFmtDsts(ds any) any {
	if (alTail(ds) == nil) {
		return xaAirFmtDst(alHead(ds))
	} else {
		return xaAirFmtDstsLoop(ds, nil)
	}
}

// Separates h.case arguments into formatted arms, the optional default block ref, and trailing operands.
func xaAirSplitHcaseArgs(xs any, armsAcc any, defBlk any, extraAcc any) any {
	if (xs == nil) {
		return []any{reverse(armsAcc), defBlk, reverse(extraAcc)}
	} else {
		x := alHead(xs)
		if (pairp(x) && alEqual(alHead(x), alSym("sw-arm")) && (defBlk == nil) && (extraAcc == nil)) {
			return xaAirSplitHcaseArgs(alTail(xs), alCons(xaAirFmtSwArm(x), armsAcc), defBlk, extraAcc)
		} else if (pairp(x) && alEqual(alHead(x), alSym("blk-ref")) && (defBlk == nil) && (extraAcc == nil)) {
			return xaAirSplitHcaseArgs(alTail(xs), armsAcc, x, extraAcc)
		} else {
			return xaAirSplitHcaseArgs(alTail(xs), armsAcc, defBlk, alCons(xaAirFmtOperand(x), extraAcc))
		}
	}
}

// Formats h.case into its canonical grouped-arms and (default ...) token sequence.
func xaAirFmtHcaseParts(args any) any {
	if (args == nil) {
		return []any{"h.case"}
	} else {
		vstr := xaAirFmtOperand(alHead(args))
		hc := xaAirSplitHcaseArgs(alTail(args), nil, nil, nil)
		arms := nth(0, hc)
		defBlk := nth(1, hc)
		extras := nth(2, hc)
		armsStr := xaCat3("(", xaAirJoinSp(arms), ")")
		p1 := []any{"h.case", vstr, armsStr}
		p2 := func() any { if (defBlk == nil) { return p1 }; return xaAppendFast(p1, []any{xaCat3("(default ", xaAirFmtBlkRefList(defBlk), ")")}) }()
		return xaAppendFast(p2, extras)
	}
}

// Renders the (op args...) RHS expression of an assignment instruction, special-casing h.case.
func xaAirFmtCallStr(op any, args any) any {
	if alEqual(op, "h.case") {
		return xaCat3("(", xaAirJoinSp(xaAirFmtHcaseParts(args)), ")")
	} else {
		sop := xaAirSymRepr(op)
		if (args == nil) {
			return xaCat3("(", sop, ")")
		} else {
			return xaCat5("(", sop, " ", xaAirJoinSp(xaAirFmtOpListLoop(args, nil)), ")")
		}
	}
}

// Renders a single AIR instruction line (assignment or void form) with 6-space indentation and clauses.
func xaAirFmtInst(ins any) any {
	dsts := xaAirInstDsts(ins)
	op := xaAirInstOp(ins)
	args := xaAirInstArgs(ins)
	facts := xaAirInstFacts(ins)
	src := xaAirInstSrc(ins)
	attrs := xaAirInstAttrs(ins)
	clauses := xaAirFmtTailClauses(facts, src, attrs)
	if (dsts == nil) {
		baseParts := func() any { if alEqual(op, "h.case") { return xaAirFmtHcaseParts(args) }; return alCons(xaAirSymRepr(op), xaAirFmtOpListLoop(args, nil)) }()
		parts := xaAppendFast(baseParts, clauses)
		return xaCat3("      (", xaAirJoinSp(parts), ")")
	} else {
		dstr := xaAirFmtDsts(dsts)
		cstr := xaAirFmtCallStr(op, args)
		if (clauses == nil) {
			return xaCat5("      (= ", dstr, " ", cstr, ")")
		} else {
			return xaCat5("      (= ", dstr, alCat(" ", cstr), alCat(" ", xaAirJoinSp(clauses)), ")")
		}
	}
}

// Splits a switch terminator's argument tail into formatted arms and the final default block ref.
func xaAirFmtSwitchArms(xs any, armsAcc any) any {
	if (xs == nil) {
		return alCons(reverse(armsAcc), nil)
	} else if (alTail(xs) == nil) {
		return alCons(reverse(armsAcc), alHead(xs))
	} else {
		return xaAirFmtSwitchArms(alTail(xs), alCons(xaAirFmtSwArm(alHead(xs)), armsAcc))
	}
}

// Renders a block's terminator line with canonical syntax for jump, br, switch, and general terminators.
func xaAirFmtTerm(tm any) any {
	op := xaAirTermOp(tm)
	args := xaAirTermArgs(tm)
	src := xaAirTermSrc(tm)
	attrs := xaAirTermAttrs(tm)
	clauses := xaAirFmtTailClauses(nil, src, attrs)
	core := func() any {
		if (alEqual(op, "jump") &&
			pairp(args) &&
			pairp(alHead(args)) &&
			alEqual(alHead(alHead(args)), alSym("blk-ref"))) {
			br1 := alHead(args)
			bn := xaAirSymRepr(nth(1, br1))
			bargs := nth(2, br1)
			return alCons("jump", alCons(bn, xaAirFmtSimpleOpListLoop(bargs, nil)))
		} else if (alEqual(op, "br") && alEqual(xaListLen(args), 3)) {
			return []any{
				"br",
				xaAirFmtOperand(nth(0, args)),
				xaAirFmtBlkRefBr(nth(1, args)),
				xaAirFmtBlkRefBr(nth(2, args)),
			}
		} else if (alEqual(op, "switch") && (xaListLen(args) >= 2)) {
			vstr := xaAirFmtOperand(alHead(args))
			sa := xaAirFmtSwitchArms(alTail(args), nil)
			armsStr := xaCat3("(", xaAirJoinSp(alHead(sa)), ")")
			defStr := xaCat3("(default ", xaAirFmtBlkRefList(alTail(sa)), ")")
			return []any{"switch", vstr, armsStr, defStr}
		} else {
			return alCons(xaAirSymRepr(op), xaAirFmtOpListLoop(args, nil))
		}
	}()
	return xaCat3("      (", xaAirJoinSp(xaAppendFast(core, clauses)), ")")
}

// Tail-recursively formats a list of attribute symbol names using canonical escaping.
func xaAirFmtSymList(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaAirFmtSymList(alTail(xs), alCons(xaAirSymRepr(alHead(xs)), acc))
	}
}

// Appends all formatted instructions of a basic block onto a reversed string accumulator.
func xaAirFmtBlkInsts(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirFmtBlkInsts(
			insts,
			alWrap((i + 1)),
			n,
			alCons("\n", alCons(xaAirFmtInst(alVecRef(insts, i)), acc)),
		)
	}
}

// Appends a formatted (block ...) form (header, attrs, instructions, terminator) onto a reversed accumulator.
func xaAirFmtBlock(blk any, acc any) any {
	bname := xaAirSymRepr(xaAirBlkName(blk))
	pstr := xaAirFmtParamsLoop(xaAirBlkParams(blk), nil)
	attrs := xaAirBlkAttrs(blk)
	insts := xaAirBlkInsts(blk)
	term := xaAirBlkTerm(blk)
	acc1 := alCons("\n", alCons(xaCat4("    (block ", bname, " ", pstr), acc))
	acc2 := func() any { if (attrs == nil) { return acc1 }; return alCons("\n", alCons(xaCat3("      (attrs ", xaAirJoinSp(xaAirFmtSymList(attrs, nil)), ")"), acc1)) }()
	acc3 := xaAirFmtBlkInsts(insts, 0, alLen(insts), acc2)
	acc4 := alCons(")", alCons(xaAirFmtTerm(term), acc3))
	return acc4
}

// Appends all formatted basic blocks of a function onto a reversed string accumulator.
func xaAirFmtFnBlocks(blocks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirFmtFnBlocks(
			blocks,
			alWrap((i + 1)),
			n,
			xaAirFmtBlock(alVecRef(blocks, i), alCons("\n", acc)),
		)
	}
}

// Formats non-effects/non-caps function attributes for inclusion in a function's (attrs ...) clause.
func xaAirFmtFnExtraAttrs(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		return xaAirFmtFnExtraAttrs(
			alTail(xs),
			alCons(func() any { if stringp(x) { return xaAirSymRepr(x) }; return xaStdFormatSexp(x) }(), acc),
		)
	}
}

// Collects formatted (effects ...), (caps ...), and extra attribute entries for a function header.
func xaAirFmtFnAttrs(fn any) any {
	effs := xaAirFnEffects(fn)
	caps := xaAirFnCaps(fn)
	extra := xaAirFnAttrs(fn)
	p1 := func() any { if alEqual(effs, 0) { return nil }; return []any{xaCat3("(effects ", xaAirJoinSp(xaAirEffNames(effs)), ")")} }()
	p2 := func() any { if alEqual(caps, 0) { return p1 }; return xaAppendFast(p1, []any{xaCat3("(caps ", xaAirJoinSp(xaAirCapNames(caps)), ")")}) }()
	p3 := func() any { if (extra == nil) { return p2 }; return xaAppendFast(p2, xaAirFmtFnExtraAttrs(extra, nil)) }()
	return p3
}

// Appends a complete formatted (func ...) definition onto a reversed string accumulator.
func xaAirFmtFnInto(fn any, acc any) any {
	fname := xaAirSymRepr(xaAirFnName(fn))
	pstr := xaAirFmtParamsLoop(xaAirFnParams(fn), nil)
	rstr := xaAirFmtRetsLoop(xaAirFnRets(fn), nil)
	fattrs := xaAirFmtFnAttrs(fn)
	blocks := xaAirFnBlocks(fn)
	hdr := xaCat5("  (func ", fname, " ", pstr, alCat(" -> ", rstr))
	acc1 := alCons(hdr, acc)
	__th_1 := func() any { if (fattrs == nil) { return acc1 }; return alCons(xaCat3("    (attrs ", xaAirJoinSp(fattrs), ")"), alCons("\n", acc1)) }()
	__th_2 := xaAirFmtFnBlocks(blocks, 0, alLen(blocks), __th_1)
	return alCons(")", __th_2)
}

// Renders a single air-fn record to a canonical S-expression string.
func xaAirPrintFn(fn any) any {
	return xaJoinRev(xaAirFmtFnInto(fn, nil))
}

// Appends all formatted (data ...) declarations of a module onto a reversed string accumulator.
func xaAirFmtModData(ds any, acc any) any {
	if (ds == nil) {
		return acc
	} else {
		d := alHead(ds)
		line := xaCat5(
			"  (data ",
			xaAirSymRepr(nth(0, d)),
			" ",
			xaAirSymRepr(nth(1, d)),
			alCat(" ", alCat(xaStdFormatSexp(nth(2, d)), ")")),
		)
		return xaAirFmtModData(alTail(ds), alCons(line, alCons("\n", acc)))
	}
}

// Appends all formatted (func ...) definitions of a module onto a reversed string accumulator.
func xaAirFmtModFuncs(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		return xaAirFmtModFuncs(alTail(fns), xaAirFmtFnInto(alHead(fns), alCons("\n", acc)))
	}
}

// Renders a complete air-mod record to a canonical round-trippable S-expression string.
func xaAirPrintMod(mod any) any {
	mname := xaAirSymRepr(xaAirModName(mod))
	attrs := xaAirModAttrs(mod)
	data := xaAirModData(mod)
	funcs := xaAirModFuncs(mod)
	acc0 := []any{alCat("(air-module ", mname)}
	__th_1 := func() any { if (attrs == nil) { return acc0 }; return alCons(xaCat3("  (attrs ", xaAirJoinSp(xaAirFmtSymList(attrs, nil)), ")"), alCons("\n", acc0)) }()
	__th_2 := xaAirFmtModData(data, __th_1)
	__th_3 := xaAirFmtModFuncs(funcs, __th_2)
	__th_4 := alCons(")", __th_3)
	return xaJoinRev(__th_4)
}

// Formats a verifier diagnostic prefixed with [AIR verify], function name, optional block, and src span.
func xaAirVErrFmt(fnName any, blkName any, src any, msg string) string {
	p0 := alCat("[AIR verify] ", alStr(fnName))
	p1 := func() any { if (blkName == nil) { return p0 }; return xaCat4(p0, " (", alStr(blkName), ")") }()
	p2 := func() any { if (src == nil) { return p1 }; return xaCat4(p1, " (src ", alStr(src), ")") }()
	return xaCat3(p2, ": ", msg)
}

// Prepends a formatted AIR verifier diagnostic message to the accumulated error list.
func xaAirVPushErr(errs XaAirStrList, fnName any, blkName any, src any, msg string) XaAirStrList {
	return alCons(xaAirVErrFmt(fnName, blkName, src, msg), errs)
}

// Returns the number of basic blocks whether stored as a vector or a plain list.
func xaAirVNblks(blocks any) int64 {
	if vecp(blocks) {
		return alLen(blocks)
	} else {
		return xaListLen(blocks)
	}
}

// Indexes the i-th basic block in the compiler's vector representation or in a list fixture.
func xaAirVBlkAt(blocks any, i int64) any {
	if pairp(blocks) {
		return nth(i, blocks)
	} else if (blocks == nil) {
		return nil
	} else {
		return alVecRef(blocks, i)
	}
}

// Returns the instruction count of a block whether stored as a vector or a list.
func xaAirVNinsts(insts any) int64 {
	if vecp(insts) {
		return alLen(insts)
	} else {
		return xaListLen(insts)
	}
}

// Indexes the i-th instruction in the compiler's vector representation or in a list fixture.
func xaAirVInstAt(insts any, i int64) any {
	if pairp(insts) {
		return nth(i, insts)
	} else if (insts == nil) {
		return nil
	} else {
		return alVecRef(insts, i)
	}
}

// Safely extracts the SSA name from a (name type [facts]) parameter entry.
func xaAirVParamName(p any) any {
	if pairp(p) {
		return alHead(p)
	} else {
		return nil
	}
}

// Safely extracts the AIR type from a parameter entry.
func xaAirVParamType(p any) any {
	if (pairp(p) && pairp(alTail(p))) {
		return nth(1, p)
	} else {
		return nil
	}
}

// Safely extracts the refinement fact list from a parameter entry.
func xaAirVParamFacts(p any) any {
	if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
		return nth(2, p)
	} else {
		return nil
	}
}

// Safely extracts the SSA variable name from a (name type) instruction destination.
func xaAirVDstName(d any) any {
	if pairp(d) {
		return alHead(d)
	} else {
		return nil
	}
}

// Safely extracts the AIR type from a (name type) instruction destination.
func xaAirVDstType(d any) any {
	if (pairp(d) && pairp(alTail(d))) {
		return nth(1, d)
	} else {
		return nil
	}
}

// Safely extracts the leading tag symbol (var, imm-i, blk-ref, etc.) from a parsed operand.
func xaAirVOpTag(op any) any {
	if pairp(op) {
		return alHead(op)
	} else {
		return nil
	}
}

// Reads the first payload field, returning nil on a short or malformed operand.
func xaAirVOpArg1(op any) any {
	return nth(1, op)
}

// Reads the second payload field, returning nil on a short or malformed operand.
func xaAirVOpArg2(op any) any {
	return nth(2, op)
}

// Linearly tests whether a value is equal to any element of a list.
func xaAirVInListP[A any](x A, xs []A) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return xaAirVInListP(x, alTail(xs))
	}
}

// Tail-recursively deduplicates a list of integer block IDs while preserving first-seen order.
func xaAirVDedupIntsLoop(xs XaAirIntList, seen any, acc XaAirIntList) XaAirIntList {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		if (!(alTruthy(xaSbHasP(x, seen)))) {
			return xaAirVDedupIntsLoop(alTail(xs), xaSbPut(x, true, seen), alCons(x, acc))
		} else {
			return xaAirVDedupIntsLoop(alTail(xs), seen, acc)
		}
	}
}

// Removes duplicate integer IDs from a list while preserving order.
func xaAirVDedupInts(xs XaAirIntList) XaAirIntList {
	return xaAirVDedupIntsLoop(xs, nil, nil)
}

// Tests bare tags and pair heads without formatting the whole pair for a normal tag key.
func xaAirVHasTagP(items []any, key string) bool {
	if (items == nil) {
		return nil
	} else {
		it := alHead(items)
		if alTruthy(func() any {
			if pairp(it) {
				return alOr(
					alEqual(alStr(alHead(it)), key),
					func() any {
						return alAnd(
							alOr(stringEqAt(key, 0, "("), func() any { return stringEqAt(key, 0, "'") }),
							func() any {
								return alEqual(alStr(it), key)
							},
						)
					},
				)
			} else {
				return alEqual(alStr(it), key)
			}
		}()) {
			return true
		} else {
			return xaAirVHasTagP(alTail(items), key)
		}
	}
}

// Looks up a (key val) pair in an attribute or fact list, returning (t . val) or nil.
func xaAirVGetTagVal(items []any, key string) any {
	if (items == nil) {
		return nil
	} else {
		it := alHead(items)
		tail := func() any { if pairp(it) { return alTail(it) }; return nil }()
		if (pairp(tail) && alEqual(alStr(alHead(it)), key)) {
			return alCons(true, alHead(tail))
		} else {
			return xaAirVGetTagVal(alTail(items), key)
		}
	}
}

// Counts how many (key ...) pair entries in a list match a given tag name.
func xaAirVCountTag(items []any, key string, acc int64) int64 {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) && alEqual(alStr(alHead(it)), key)) {
			return xaAirVCountTag(alTail(items), key, alWrap((acc + 1)))
		} else {
			return xaAirVCountTag(alTail(items), key, acc)
		}
	}
}

// Tests whether an attribute list contains a given attribute key.
func xaAirVHasAttrP(attrs []any, key string) bool {
	return xaAirVHasTagP(attrs, key)
}

// Retrieves the value associated with a key in an attribute list as (t . val) or nil.
func xaAirVGetAttr(attrs []any, key string) any {
	return xaAirVGetTagVal(attrs, key)
}

// Tests whether a refinement fact list contains a given fact name.
func xaAirVHasFactP(facts []any, fname string) bool {
	return xaAirVHasTagP(facts, fname)
}

// Retrieves the payload of a structured refinement fact as (t . val) or nil.
func xaAirVGetFact(facts []any, fname string) any {
	return xaAirVGetTagVal(facts, fname)
}

// Removes a key from a map-backed verifier set, treating nil as the empty set.
func xaAirVSetDel(k any, m any) any {
	if (m == nil) {
		return nil
	} else {
		return alDel(m, k)
	}
}

// Removes all block parameter SSA names from a map set (killing block-entry definitions).
func xaAirVSetDelParams(params any, m any) any {
	if (params == nil) {
		return m
	} else {
		return xaAirVSetDelParams(alTail(params), xaAirVSetDel(xaAirVParamName(alHead(params)), m))
	}
}

// Removes all instruction destination SSA names from a map set (killing instruction definitions).
func xaAirVSetDelDsts(dsts any, m any) any {
	if (dsts == nil) {
		return m
	} else {
		return xaAirVSetDelDsts(alTail(dsts), xaAirVSetDel(xaAirVDstName(alHead(dsts)), m))
	}
}

// Merges keys from the first map into an accumulator map during verifier set union.
func xaAirVSetUnionLoop(keys any, m1 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		h := xaSbGet(k, m1)
		if (h == nil) {
			return xaAirVSetUnionLoop(alTail(keys), m1, acc)
		} else {
			return xaAirVSetUnionLoop(alTail(keys), m1, xaSbPut(k, alTail(h), acc))
		}
	}
}

// Inserts only keys absent from the accumulator map so first-map values win on union.
func xaAirVSetUnionMissingLoop(keys any, m2 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		if alTruthy(xaSbHasP(k, acc)) {
			return xaAirVSetUnionMissingLoop(alTail(keys), m2, acc)
		} else {
			h := xaSbGet(k, m2)
			if (h == nil) {
				return xaAirVSetUnionMissingLoop(alTail(keys), m2, acc)
			} else {
				return xaAirVSetUnionMissingLoop(alTail(keys), m2, xaSbPut(k, alTail(h), acc))
			}
		}
	}
}

// Computes the union of two map-backed verifier sets, scanning the smaller map for speed.
func xaAirVSetUnion(m1 any, m2 any, orderedKeys any) any {
	if ((m1 == nil) || (alLen(m1) == 0)) {
		if (m2 == nil) {
			return map[any]any{}
		} else {
			return m2
		}
	} else if ((m2 == nil) || (alLen(m2) == 0)) {
		return m1
	} else if (alLen(m1) <= alLen(m2)) {
		return xaAirVSetUnionLoop(mapKeys(m1), m1, m2)
	} else {
		return xaAirVSetUnionMissingLoop(mapKeys(m2), m2, m1)
	}
}

// Retains keys present in both maps while keeping values from the first map.
func xaAirVSetInterLoop(keys any, m1 any, m2 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		h1 := xaSbGet(k, m1)
		if ((!(h1 == nil)) && alTruthy(xaSbHasP(k, m2))) {
			return xaAirVSetInterLoop(alTail(keys), m1, m2, xaSbPut(k, alTail(h1), acc))
		} else {
			return xaAirVSetInterLoop(alTail(keys), m1, m2, acc)
		}
	}
}

// Computes the intersection of two map-backed verifier sets by scanning the smaller map.
func xaAirVSetInter(m1 any, m2 any, orderedKeys any) any {
	if ((m1 == nil) || (alLen(m1) == 0)) {
		return map[any]any{}
	} else if ((m2 == nil) || (alLen(m2) == 0)) {
		return map[any]any{}
	} else if (alLen(m1) <= alLen(m2)) {
		return xaAirVSetInterLoop(mapKeys(m1), m1, m2, map[any]any{})
	} else {
		return xaAirVSetInterLoop(mapKeys(m2), m1, m2, map[any]any{})
	}
}

// Checks whether every key present in the first map also exists in the second.
func xaAirVSetSubsetLoop(keys any, m1 any, m2 any) any {
	if (keys == nil) {
		return true
	} else {
		k := alHead(keys)
		if (alTruthy(xaSbHasP(k, m1)) && (!(alTruthy(xaSbHasP(k, m2))))) {
			return nil
		} else {
			return xaAirVSetSubsetLoop(alTail(keys), m1, m2)
		}
	}
}

// Tests set equality between two map-backed sets via cardinality and key containment.
func xaAirVSetEqP(m1 any, m2 any, orderedKeys any) any {
	n1 := func() any { if (m1 == nil) { return 0 }; return alLen(m1) }()
	n2 := func() any { if (m2 == nil) { return 0 }; return alLen(m2) }()
	if (!(n1 == n2)) {
		return nil
	} else if (n1 == 0) {
		return true
	} else {
		return xaAirVSetSubsetLoop(mapKeys(m1), m1, m2)
	}
}

// True when `new`, the xa-air-v-set-union of the set `old` (nil for empty) with another set, has more members than
// `old`: a union contains `old`, so equal sizes mean equal sets and no key scan is needed.
func xaAirVSetGrewP(old any, new_2 any) any {
	return (!(func() any { if (old == nil) { return 0 }; return alLen(old) }() == func() any { if (new_2 == nil) { return 0 }; return alLen(new_2) }()))
}

// Pushes a block ID onto a dataflow worklist if not already queued, updating the membership map.
func xaAirVWlPush(b any, wl any, inWl any) any {
	if (!(alTruthy(xaSbHasP(b, inWl)))) {
		return alCons(alCons(b, wl), xaSbPut(b, true, inWl))
	} else {
		return alCons(wl, inWl)
	}
}

// Enqueues a list of block IDs onto a deduplicated dataflow worklist.
func xaAirVWlPushList(bs any, wl any, inWl any) any {
	if (bs == nil) {
		return alCons(wl, inWl)
	} else {
		p := xaAirVWlPush(alHead(bs), wl, inWl)
		return xaAirVWlPushList(alTail(bs), alHead(p), alTail(p))
	}
}

// Initializes a deduplicated dataflow worklist and membership map from an ordered block list.
func xaAirVWlInitLoop(bs any, wl any, inWl any) any {
	if (bs == nil) {
		return alCons(reverse(wl), inWl)
	} else {
		b := alHead(bs)
		if (!(alTruthy(xaSbHasP(b, inWl)))) {
			return xaAirVWlInitLoop(alTail(bs), alCons(b, wl), xaSbPut(b, true, inWl))
		} else {
			return xaAirVWlInitLoop(alTail(bs), wl, inWl)
		}
	}
}

// Records unique SSA destination names of an instruction into a seen-set and ordered list.
func xaAirVCollectAllVarsDsts(dsts any, seen any, acc any) any {
	if (dsts == nil) {
		return alCons(seen, acc)
	} else {
		nm := xaAirVDstName(alHead(dsts))
		if (!(alTruthy(xaSbHasP(nm, seen)))) {
			return xaAirVCollectAllVarsDsts(alTail(dsts), xaSbPut(nm, true, seen), alCons(nm, acc))
		} else {
			return xaAirVCollectAllVarsDsts(alTail(dsts), seen, acc)
		}
	}
}

// Records unique SSA parameter names into a seen-set and ordered list.
func xaAirVCollectAllVarsParams(params any, seen any, acc any) any {
	if (params == nil) {
		return alCons(seen, acc)
	} else {
		nm := xaAirVParamName(alHead(params))
		if (!(alTruthy(xaSbHasP(nm, seen)))) {
			return xaAirVCollectAllVarsParams(alTail(params), xaSbPut(nm, true, seen), alCons(nm, acc))
		} else {
			return xaAirVCollectAllVarsParams(alTail(params), seen, acc)
		}
	}
}

// Collects unique SSA variable names defined across a block's instruction array.
func xaAirVCollectAllVarsInsts(insts any, i any, n any, seen any, acc any) any {
	if (i >= n) {
		return alCons(seen, acc)
	} else {
		inst := xaAirVInstAt(insts, i)
		res := xaAirVCollectAllVarsDsts(xaAirInstDsts(inst), seen, acc)
		return xaAirVCollectAllVarsInsts(insts, alWrap((i + 1)), n, alHead(res), alTail(res))
	}
}

// Collects all SSA variable names defined across every block when valord is not pre-populated.
func xaAirVCollectAllVarsBlks(blocks any, b any, nb any, seen any, acc any) any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		blk := xaAirVBlkAt(blocks, b)
		r1 := xaAirVCollectAllVarsParams(xaAirBlkParams(blk), seen, acc)
		insts := xaAirBlkInsts(blk)
		r2 := xaAirVCollectAllVarsInsts(insts, 0, xaAirVNinsts(insts), alHead(r1), alTail(r1))
		return xaAirVCollectAllVarsBlks(blocks, alWrap((b + 1)), nb, alHead(r2), alTail(r2))
	}
}

// Returns the function's canonical SSA variable order, scanning blocks if valord is absent.
func xaAirVOrderedVars(fn any) any {
	vo := xaAirFnValord(fn)
	if (!(vo == nil)) {
		return vo
	} else {
		blocks := xaAirFnBlocks(fn)
		return xaAirVCollectAllVarsBlks(blocks, 0, xaAirVNblks(blocks), nil, nil)
	}
}

// Looks up an SSA variable's metadata tuple (vid ty facts blk idx op) in valtbl (nil when absent or without a table).
func xaAirVValEntry(vname any, valtbl any) any {
	if (valtbl == nil) {
		return nil
	} else {
		return alGet(valtbl, vname)
	}
}

// Looks up an SSA variable's declared AIR type from valtbl; nth already handles an absent entry.
func xaAirVValType(vname any, valtbl any) any {
	return nth(1, func() any { if (valtbl == nil) { return nil }; return alGet(valtbl, vname) }())
}

// Looks up an SSA variable's declared refinement facts from valtbl.
func xaAirVValFacts(vname any, valtbl any) any {
	return nth(2, func() any { if (valtbl == nil) { return nil }; return alGet(valtbl, vname) }())
}

// Infers an operand's AIR type from valtbl for SSA vars or from immediate literal tags.
func xaAirVOpType(op any, valtbl any) any {
	tag := xaAirVOpTag(op)
	if alEq(tag, alSym("var")) {
		return xaAirVValType(xaAirVOpArg1(op), valtbl)
	} else if alEq(tag, alSym("imm-i")) {
		return "i64"
	} else if alEq(tag, alSym("imm-f")) {
		return "f64"
	} else if alEq(tag, alSym("imm-nil")) {
		return "val"
	} else if alEq(tag, alSym("imm-t")) {
		return "val"
	} else if alEq(tag, alSym("imm-sym")) {
		return "val"
	} else if alEq(tag, alSym("imm-str")) {
		return "val"
	} else if alEq(tag, alSym("imm-data")) {
		return "val"
	} else {
		return nil
	}
}

// Tests whether a non-nil AIR type equals a given scalar type name.
func xaAirVTypeIsP(ty any, name any) any {
	return ((!(ty == nil)) && alEqual(alStr(ty), name))
}

// Checks whether a static data kind represents a tagged heap `val` constant.
func xaAirVDataKindValP(kind any) any {
	return (alEqual(kind, "string") ||
		alEqual(kind, "bytes") ||
		alEqual(kind, "symbol") ||
		alEqual(kind, "bigint") ||
		alEqual(kind, "u8-vec") ||
		alEqual(kind, "i32-vec") ||
		alEqual(kind, "i64-vec") ||
		alEqual(kind, "pair") ||
		alEqual(kind, "vec") ||
		alEqual(kind, "map"))
}

// Checks whether an operand evaluates to a tagged `val`, resolving `imm-data` via the module data-kind map.
func xaAirVOpIsValP(op any, valtbl any, dataMap any) any {
	if alEq(xaAirVOpTag(op), alSym("imm-data")) {
		kind := xaSbGetVal(xaAirVOpArg1(op), dataMap)
		return xaAirVDataKindValP(kind)
	} else {
		return xaAirVTypeIsP(xaAirVOpType(op, valtbl), "val")
	}
}

// Tests whether a type is one of the unboxed raw integer types (i8, i16, i32, i64).
func xaAirVRawIntTypeP(ty any) any {
	s := func() any {
		if stringp(ty) {
			return ty
		} else if symbolp(ty) {
			return alStr(ty)
		} else {
			return ""
		}
	}()
	return (alEqual(s, "i64") || alEqual(s, "i32") || alEqual(s, "i16") || alEqual(s, "i8"))
}

// Tests whether a type is an unboxed scalar float type (f32 or f64).
func xaAirVFloatTypeP(ty any) any {
	s := func() any {
		if stringp(ty) {
			return ty
		} else if symbolp(ty) {
			return alStr(ty)
		} else {
			return ""
		}
	}()
	return (alEqual(s, "f64") || alEqual(s, "f32"))
}

// Tests whether a type is a structured (vec elem lanes) SIMD vector type.
func xaAirVVecTypeP(ty any) any {
	return (pairp(ty) &&
		alEqual(alHead(ty), alSym("vec")) &&
		pairp(alTail(ty)) &&
		pairp(alTail(alTail(ty))))
}

// Whether a `v.extract` sub-vector result is 4, 8 or 16 bytes (the part sizes both backends move as one unit).
func xaAirVExtractPartBytesOkP(vty any) any {
	ety := alStr(nth(1, vty))
	eb := func() any {
		if (alEqual(ety, "i8") || alEqual(ety, "u8")) {
			return 1
		} else if alEqual(ety, "i16") {
			return 2
		} else if (alEqual(ety, "i32") || alEqual(ety, "f32")) {
			return 4
		} else {
			return 8
		}
	}()
	nb := (eb * nth(2, vty))
	return ((nb == 4) || (nb == 8) || (nb == 16))
}

// Tests whether a type belongs to the FP/SIMD register class (scalar float or vector).
func xaAirVFpTypeP(ty any) any {
	return alOr(xaAirVFloatTypeP(ty), func() any { return xaAirVVecTypeP(ty) })
}

// Enforces the ABI limit of at most 8 GPR-class and 8 FP-class multi-value returns.
func xaAirVCheckMvCounts(gcnt any, fcnt any, ctx any, fnName any, blkName any, src any, errs any) any {
	e1 := func() any {
		if (gcnt > 8) {
			return xaAirVPushErr(
				errs,
				fnName,
				blkName,
				src,
				xaCat4(ctx, " exceeds max 8 GPR-class return values (got ", alStr(gcnt), ")"),
			)
		} else {
			return errs
		}
	}()
	if (fcnt > 8) {
		return xaAirVPushErr(
			e1,
			fnName,
			blkName,
			src,
			xaCat4(ctx, " exceeds max 8 FP-class return values (got ", alStr(fcnt), ")"),
		)
	} else {
		return e1
	}
}

// Tallies GPR-class vs. FP-class return slots across a function's return type signature.
func xaAirVCountMvTypes(tys any, gcnt any, fcnt any) any {
	if (tys == nil) {
		return alCons(gcnt, fcnt)
	} else if alTruthy(xaAirVFpTypeP(alHead(tys))) {
		return xaAirVCountMvTypes(alTail(tys), gcnt, alWrap((fcnt + 1)))
	} else {
		return xaAirVCountMvTypes(alTail(tys), alWrap((gcnt + 1)), fcnt)
	}
}

// Tallies GPR-class vs. FP-class return slots across the operands of a ret terminator.
func xaAirVCountMvOps(ops any, valtbl any, gcnt any, fcnt any) any {
	if (ops == nil) {
		return alCons(gcnt, fcnt)
	} else {
		ty := xaAirVOpType(alHead(ops), valtbl)
		if alTruthy(xaAirVFpTypeP(ty)) {
			return xaAirVCountMvOps(alTail(ops), valtbl, gcnt, alWrap((fcnt + 1)))
		} else {
			return xaAirVCountMvOps(alTail(ops), valtbl, alWrap((gcnt + 1)), fcnt)
		}
	}
}

// Tallies GPR-class vs. FP-class return slots across the destinations of a multi-value call.
func xaAirVCountMvDsts(dsts any, gcnt any, fcnt any) any {
	if (dsts == nil) {
		return alCons(gcnt, fcnt)
	} else {
		ty := xaAirVDstType(alHead(dsts))
		if alTruthy(xaAirVFpTypeP(ty)) {
			return xaAirVCountMvDsts(alTail(dsts), gcnt, alWrap((fcnt + 1)))
		} else {
			return xaAirVCountMvDsts(alTail(dsts), alWrap((gcnt + 1)), fcnt)
		}
	}
}

// Counts overflow qwords spilled into TC extra-args beyond 6 GPR and 8 XMM parameter registers.
func xaAirVExtraQwordsParams(params any, gidx any, fidx any, eidx any) any {
	if (params == nil) {
		return eidx
	} else {
		ty := xaAirVParamType(alHead(params))
		if alTruthy(xaAirVVecTypeP(ty)) {
			if (fidx < 8) {
				return xaAirVExtraQwordsParams(alTail(params), gidx, alWrap((fidx + 1)), eidx)
			} else {
				return xaAirVExtraQwordsParams(alTail(params), gidx, alWrap((fidx + 1)), alWrap((eidx + 2)))
			}
		} else if alTruthy(xaAirVFloatTypeP(ty)) {
			if (fidx < 8) {
				return xaAirVExtraQwordsParams(alTail(params), gidx, alWrap((fidx + 1)), eidx)
			} else {
				return xaAirVExtraQwordsParams(alTail(params), gidx, alWrap((fidx + 1)), alWrap((eidx + 1)))
			}
		} else if (gidx < 6) {
			return xaAirVExtraQwordsParams(alTail(params), alWrap((gidx + 1)), fidx, eidx)
		} else {
			return xaAirVExtraQwordsParams(alTail(params), alWrap((gidx + 1)), fidx, alWrap((eidx + 1)))
		}
	}
}

// Counts overflow qwords needed in TC extra-args for a call site's argument operands.
func xaAirVExtraQwordsOps(ops any, valtbl any, gidx any, fidx any, eidx any) any {
	if (ops == nil) {
		return eidx
	} else {
		ty := xaAirVOpType(alHead(ops), valtbl)
		if alTruthy(xaAirVVecTypeP(ty)) {
			if (fidx < 8) {
				return xaAirVExtraQwordsOps(alTail(ops), valtbl, gidx, alWrap((fidx + 1)), eidx)
			} else {
				return xaAirVExtraQwordsOps(alTail(ops), valtbl, gidx, alWrap((fidx + 1)), alWrap((eidx + 2)))
			}
		} else if alTruthy(xaAirVFloatTypeP(ty)) {
			if (fidx < 8) {
				return xaAirVExtraQwordsOps(alTail(ops), valtbl, gidx, alWrap((fidx + 1)), eidx)
			} else {
				return xaAirVExtraQwordsOps(alTail(ops), valtbl, gidx, alWrap((fidx + 1)), alWrap((eidx + 1)))
			}
		} else if (gidx < 6) {
			return xaAirVExtraQwordsOps(alTail(ops), valtbl, alWrap((gidx + 1)), fidx, eidx)
		} else {
			return xaAirVExtraQwordsOps(alTail(ops), valtbl, alWrap((gidx + 1)), fidx, alWrap((eidx + 1)))
		}
	}
}

// Verifies that overflow call arguments fit within the 1024-qword TC extra-args buffer.
func xaAirVCheckExtraArgs(eidx any, ctx any, fnName any, blkName any, src any, errs any) any {
	if (eidx > 1024) {
		return xaAirVPushErr(
			errs,
			fnName,
			blkName,
			src,
			alCat(ctx, ": Too many call arguments (max 1030; extra-args exceeds 1024 qwords)"),
		)
	} else {
		return errs
	}
}

// Extracts all referenced SSA variable names from operands, descending into blk-ref and sw-arm args.
func xaAirVCollectVarsWl(wl any, acc any) any {
	if (wl == nil) {
		return reverse(acc)
	} else {
		op := alHead(wl)
		rem := alTail(wl)
		tag := xaAirVOpTag(op)
		if alEq(tag, alSym("var")) {
			return xaAirVCollectVarsWl(rem, alCons(xaAirVOpArg1(op), acc))
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAirVCollectVarsWl(xaAppendFast(xaAirVOpArg2(op), rem), acc)
		} else if alEq(tag, alSym("sw-arm")) {
			bref := xaAirVOpArg2(op)
			if alEq(xaAirVOpTag(bref), alSym("blk-ref")) {
				return xaAirVCollectVarsWl(xaAppendFast(xaAirVOpArg2(bref), rem), acc)
			} else {
				return xaAirVCollectVarsWl(rem, acc)
			}
		} else {
			return xaAirVCollectVarsWl(rem, acc)
		}
	}
}

// Returns all SSA variable names read by an instruction's operands.
func xaAirVInstVars(inst any) any {
	return xaAirVCollectVarsWl(xaAirInstArgs(inst), nil)
}

// Returns all SSA variable names read by a block terminator's operands and branch arguments.
func xaAirVTermVars(term any) any {
	return xaAirVCollectVarsWl(xaAirTermArgs(term), nil)
}

// Extracts the flags bitmask (field 5) from an xa-air-op-info descriptor.
func xaAirVOpFlags(info any) any {
	if pairp(info) {
		t5 := alTail(alTail(alTail(alTail(alTail(info)))))
		if pairp(t5) {
			return alHead(t5)
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Extracts the default effect bitmask (field 4) from an xa-air-op-info descriptor.
func xaAirVOpEff(info any) any {
	if pairp(info) {
		t4 := alTail(alTail(alTail(alTail(info))))
		if pairp(t4) {
			return alHead(t4)
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Extracts an optional extra capability tag (field 6) from an op descriptor if present.
func xaAirVOpExtraCap(info any) any {
	if pairp(info) {
		t5 := alTail(alTail(alTail(alTail(alTail(info)))))
		if (pairp(t5) && pairp(alTail(t5))) {
			return alHead(alTail(t5))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Extracts the target function or runtime symbol name from the leading argument of a call op.
func xaAirVCalleeName(args any) any {
	if (args == nil) {
		return nil
	} else {
		a0 := alHead(args)
		tag := xaAirVOpTag(a0)
		if (alEq(tag, alSym("imm-sym")) || alEq(tag, alSym("imm-str"))) {
			return alStr(xaAirVOpArg1(a0))
		} else if stringp(a0) {
			return a0
		} else if symbolp(a0) {
			return alStr(a0)
		} else {
			return nil
		}
	}
}

// Tests whether an opcode is a direct function call or tailcall (call, call.u, tailcall, tailcall.u).
func xaAirVCallOpP(opstr any) any {
	return (alEqual(opstr, "call") ||
		alEqual(opstr, "call.u") ||
		alEqual(opstr, "tailcall") ||
		alEqual(opstr, "tailcall.u"))
}

// Tests whether an instruction opcode is any non-tail call (call, call.u, call.clo, call.rt, call.ext, call.ext.raw, h.mv.call).
func xaAirVAnyCallOpP(opstr any) any {
	return (alEqual(opstr, "call") ||
		alEqual(opstr, "call.u") ||
		alEqual(opstr, "call.clo") ||
		alEqual(opstr, "call.rt") ||
		alEqual(opstr, "call.ext") ||
		alEqual(opstr, "call.ext.raw") ||
		alEqual(opstr, "h.mv.call"))
}

// Tests whether a terminator opcode is any tailcall variant.
func xaAirVTailcallOpP(opstr any) any {
	return (alEqual(opstr, "tailcall") ||
		alEqual(opstr, "tailcall.u") ||
		alEqual(opstr, "tailcall.clo") ||
		alEqual(opstr, "tailcall.rt"))
}

// Extracts and ORs numeric (eff ...)/(effects ...) override masks from an instruction's attributes.
func xaAirVAttrEffMask(attrs any, acc any, foundP any) any {
	if (attrs == nil) {
		return alCons(foundP, acc)
	} else {
		a := alHead(attrs)
		if (pairp(a) &&
			(alEqual(alStr(alHead(a)), "eff") || alEqual(alStr(alHead(a)), "effects")) &&
			pairp(alTail(a))) {
			v := nth(1, a)
			if numberp(v) {
				return xaAirVAttrEffMask(alTail(attrs), (acc | v), true)
			} else {
				return xaAirVAttrEffMask(alTail(attrs), acc, foundP)
			}
		} else {
			return xaAirVAttrEffMask(alTail(attrs), acc, foundP)
		}
	}
}

// Shares the safepoint rules with callers that have already decoded the opcode flags.
func xaAirVSafepointOpP(inst any, opstr any, flags any, fnMap any, privP any) any {
	if (alEqual(opstr, "call") || alEqual(opstr, "call.u")) {
		cname := xaAirVCalleeName(xaAirInstArgs(inst))
		callee := func() any { if (cname == nil) { return nil }; return xaSbGetVal(cname, fnMap) }()
		if (callee == nil) {
			return true
		} else {
			ceff := xaAirFnEffects(callee)
			return alAnd(
				(!(ceff == nil)),
				func() any {
					return alOr(
						(!((ceff & 28) == 0)),
						func() any {
							return xaAirVHasAttrP(xaAirInstAttrs(inst), "safepoint")
						},
					)
				},
			)
		}
	} else if (alEqual(opstr, "call.clo") || alEqual(opstr, "h.mv.call")) {
		return true
	} else if alEqual(opstr, "call.ext") {
		return true
	} else if alEqual(opstr, "call.ext.raw") {
		return nil
	} else if alEqual(opstr, "call.rt") {
		if (privP == nil) {
			return true
		} else {
			attrs := xaAirInstAttrs(inst)
			ng := xaAirVGetAttr(attrs, "nogc")
			return (!((!(ng == nil)) &&
				(!(alTail(ng) == nil)) &&
				((alTail(xaAirVAttrEffMask(attrs, 0, nil)) & 28) == 0) &&
				(xaAirVHasAttrP(attrs, "safepoint") == nil)))
		}
	} else if (alEqual(opstr, "l.alloc") || alEqual(opstr, "l.alloc.fill")) {
		return true
	} else {
		return ((!((flags & 65) == 0)) || alEqual(opstr, "h.arena.exit"))
	}
}

// Determines whether an instruction can trigger GC, honoring callee effects and privileged nogc attrs.
func xaAirVIsSafepointP(inst any, fnMap any, privP any) any {
	op := xaAirInstOp(inst)
	return xaAirVSafepointOpP(inst, alStr(op), xaAirVOpFlags(xaAirOpInfo(op)), fnMap, privP)
}

// Determines whether the opcode or its attributes consume a unique operand in place.
func xaAirVConsumingOpP(opstr any, flags any, attrs any) any {
	return alOr(
		(!((flags & 2) == 0)),
		func() any {
			return alOr(
				alEqual(opstr, "h.vec.set.reuse"),
				func() any {
					return alOr(
						alEqual(opstr, "h.map.put.reuse"),
						func() any {
							return alOr(
								alEqual(opstr, "h.rev.reuse"),
								func() any {
									return alAnd(
										(!(attrs == nil)),
										func() any {
											return func() any {
												rattr := xaAirVGetAttr(attrs, "reuse")
												return alOr(
													((!(rattr == nil)) && (!(alTail(rattr) == nil))),
													func() any {
														return alOr(xaAirVInListP("reuse", attrs), func() any { return xaAirVInListP(alSym("reuse"), attrs) })
													},
												)
											}()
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
}

// Determines whether an instruction consumes a unique operand in place (reuse flag, op, or attr).
func xaAirVIsConsumingP(inst any) any {
	op := xaAirInstOp(inst)
	return xaAirVConsumingOpP(alStr(op), xaAirVOpFlags(xaAirOpInfo(op)), xaAirInstAttrs(inst))
}

// For an SSA value defined by h.refine, returns (parent-var . refined-fact) for refinement-chain walks.
func xaAirVRefineInfo(vname any, valtbl any, blocks any) any {
	ve := xaAirVValEntry(vname, valtbl)
	if (ve == nil) {
		return nil
	} else {
		defOp := alStr(nth(5, ve))
		defBlk := nth(3, ve)
		defIdx := nth(4, ve)
		if (alEqual(defOp, "h.refine") && (defBlk >= 0) && (defIdx >= 0)) {
			blk := xaAirVBlkAt(blocks, defBlk)
			inst := xaAirVInstAt(xaAirBlkInsts(blk), defIdx)
			args := xaAirInstArgs(inst)
			pOp := func() any { if pairp(args) { return alHead(args) }; return nil }()
			fOp := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
			pname := func() any { if alEq(xaAirVOpTag(pOp), alSym("var")) { return xaAirVOpArg1(pOp) }; return nil }()
			rfact := func() any { if alEq(xaAirVOpTag(fOp), alSym("imm-fact")) { return xaAirVOpArg1(fOp) }; return nil }()
			return alCons(pname, rfact)
		} else {
			return nil
		}
	}
}

// Walks an SSA value's h.refine chain (up to 64 steps, cycle-guarded) to fetch a structured fact by key.
func xaAirVChainGetFactLoop(vname any, key any, valtbl any, blocks any, visited any, steps any) any {
	if ((vname == nil) || (steps >= 64) || alTruthy(xaSbHasP(vname, visited))) {
		return nil
	} else {
		vf := xaAirVValFacts(vname, valtbl)
		h0 := xaAirVGetFact(vf, key)
		if (!(h0 == nil)) {
			return h0
		} else {
			ri := xaAirVRefineInfo(vname, valtbl, blocks)
			if (ri == nil) {
				return nil
			} else {
				rf := alTail(ri)
				h1 := func() any { if (rf == nil) { return nil }; return xaAirVGetFact([]any{rf}, key) }()
				if (!(h1 == nil)) {
					return h1
				} else {
					return xaAirVChainGetFactLoop(
						alHead(ri),
						key,
						valtbl,
						blocks,
						xaSbPut(vname, true, visited),
						alWrap((steps + 1)),
					)
				}
			}
		}
	}
}

// Walks an SSA value's h.refine chain to test whether a named refinement fact holds on it or an ancestor.
func xaAirVChainHasFactLoop(vname any, key any, valtbl any, blocks any, visited any, steps any) any {
	if ((vname == nil) || (steps >= 64) || alTruthy(xaSbHasP(vname, visited))) {
		return nil
	} else {
		vf := xaAirVValFacts(vname, valtbl)
		if alTruthy(xaAirVHasFactP(vf, key)) {
			return true
		} else {
			ri := xaAirVRefineInfo(vname, valtbl, blocks)
			if (ri == nil) {
				return nil
			} else {
				rf := alTail(ri)
				if ((!(rf == nil)) && alTruthy(xaAirVHasFactP([]any{rf}, key))) {
					return true
				} else {
					return xaAirVChainHasFactLoop(
						alHead(ri),
						key,
						valtbl,
						blocks,
						xaSbPut(vname, true, visited),
						alWrap((steps + 1)),
					)
				}
			}
		}
	}
}

// Follows h.refine parents to test whether an SSA value originates from h.const or static imm-data.
func xaAirVValConstOriginLoop(vname any, valtbl any, blocks any, visited any, steps any) any {
	if ((vname == nil) || (steps >= 64) || alTruthy(xaSbHasP(vname, visited))) {
		return nil
	} else {
		ve := xaAirVValEntry(vname, valtbl)
		if (ve == nil) {
			return nil
		} else {
			defOp := alStr(nth(5, ve))
			if (alEqual(defOp, "h.const") || alEqual(defOp, "imm-data")) {
				return true
			} else if alEqual(defOp, "h.refine") {
				ri := xaAirVRefineInfo(vname, valtbl, blocks)
				if (ri == nil) {
					return nil
				} else {
					return xaAirVValConstOriginLoop(
						alHead(ri),
						valtbl,
						blocks,
						xaSbPut(vname, true, visited),
						alWrap((steps + 1)),
					)
				}
			} else {
				return nil
			}
		}
	}
}

// Checks whether an SSA value is guaranteed immutable via an immutable fact or constant/static-data origin.
func xaAirVValImmutableP(vname any, valtbl any, blocks any) any {
	return alOr(
		xaAirVChainHasFactLoop(vname, "immutable", valtbl, blocks, map[any]any{}, 0),
		func() any {
			return xaAirVValConstOriginLoop(vname, valtbl, blocks, map[any]any{}, 0)
		},
	)
}

// Walks h.refine links back to the underlying root SSA value for aliasing and ownership tracking.
func xaAirVRefineRoot(vname any, valtbl any, blocks any, visited any, steps any) any {
	if ((vname == nil) || (steps >= 64) || alTruthy(xaSbHasP(vname, visited))) {
		return vname
	} else {
		ri := xaAirVRefineInfo(vname, valtbl, blocks)
		if ((ri == nil) || (alHead(ri) == nil)) {
			return vname
		} else {
			return xaAirVRefineRoot(alHead(ri), valtbl, blocks, xaSbPut(vname, true, visited), alWrap((steps + 1)))
		}
	}
}

// Tests whether an instruction's operand list contains any static imm-data reference.
func xaAirVHasImmDataArgP(args any) any {
	if (args == nil) {
		return nil
	} else if alEq(xaAirVOpTag(alHead(args)), alSym("imm-data")) {
		return true
	} else {
		return xaAirVHasImmDataArgP(alTail(args))
	}
}

// Validates every refinement fact in a list against xa-air-fact-valid-p, recording verifier errors.
func xaAirVCheckFactsList(facts any, fnName any, blkName any, src any, ctx any, errs any) any {
	if (facts == nil) {
		return errs
	} else {
		f := alHead(facts)
		if alTruthy(xaAirFactValidP(f)) {
			return xaAirVCheckFactsList(alTail(facts), fnName, blkName, src, ctx, errs)
		} else {
			return xaAirVCheckFactsList(
				alTail(facts),
				fnName,
				blkName,
				src,
				ctx,
				xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Invalid fact ", formatSexp(f), " on ", ctx)),
			)
		}
	}
}

// Validates function parameter uniqueness, types, and facts, rejecting imported young or unique facts.
func xaAirVCheckFnParams(params any, seen any, fnName any, errs any) any {
	if (params == nil) {
		return errs
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		ty := xaAirVParamType(p)
		facts := xaAirVParamFacts(p)
		e0 := func() any { if (!(alTruthy(xaSbHasP(nm, seen)))) { return errs }; return xaAirVPushErr(errs, fnName, nil, nil, alCat("Duplicate function param ", alStr(nm))) }()
		e1 := func() any {
			if alTruthy(xaAirTypeValidP(ty)) {
				return e0
			} else {
				return xaAirVPushErr(
					e0,
					fnName,
					nil,
					nil,
					xaCat4("Invalid type on function param ", alStr(nm), ": ", formatSexp(ty)),
				)
			}
		}()
		e2 := xaAirVCheckFactsList(facts, fnName, nil, nil, alCat("function param ", alStr(nm)), e1)
		e3 := func() any {
			if alTruthy(xaAirVHasFactP(facts, "young")) {
				return xaAirVPushErr(
					e2,
					fnName,
					nil,
					nil,
					alCat("Function param ", alCat(alStr(nm), " cannot carry imported young fact")),
				)
			} else {
				return e2
			}
		}()
		e4 := func() any {
			if alTruthy(xaAirVHasFactP(facts, "unique")) {
				return xaAirVPushErr(
					e3,
					fnName,
					nil,
					nil,
					alCat("Function param ", alCat(alStr(nm), " cannot carry imported unique fact")),
				)
			} else {
				return e3
			}
		}()
		return xaAirVCheckFnParams(alTail(params), xaSbPut(nm, true, seen), fnName, e4)
	}
}

// Validates that every declared return type in a function signature is a well-formed AIR type.
func xaAirVCheckFnRets(rets any, idx any, fnName any, errs any) any {
	if (rets == nil) {
		return errs
	} else {
		ty := alHead(rets)
		e1 := func() any {
			if alTruthy(xaAirTypeValidP(ty)) {
				return errs
			} else {
				return xaAirVPushErr(
					errs,
					fnName,
					nil,
					nil,
					xaCat4("Invalid return type #", alStr(idx), ": ", formatSexp(ty)),
				)
			}
		}()
		return xaAirVCheckFnRets(alTail(rets), alWrap((idx + 1)), fnName, e1)
	}
}

// Checks whether every refinement fact in the first list is structurally present in the second.
func xaAirVFactSetEqLoop(fs any, other any) any {
	if (fs == nil) {
		return true
	} else if alTruthy(xaAirVInListP(alHead(fs), other)) {
		return xaAirVFactSetEqLoop(alTail(fs), other)
	} else {
		return nil
	}
}

// Tests order-independent set equality between two refinement fact lists.
func xaAirVFactsEqP(f1 any, f2 any) any {
	return alAnd(xaAirVFactSetEqLoop(f1, f2), func() any { return xaAirVFactSetEqLoop(f2, f1) })
}

// Verifies that the entry block's parameters match the function signature in count, names, types, and facts.
func xaAirVCheckEntryParamsLoop(fparams any, eparams any, idx any, fnName any, blkName any, errs any) any {
	if ((fparams == nil) && (eparams == nil)) {
		return errs
	} else if ((fparams == nil) || (eparams == nil)) {
		return xaAirVPushErr(
			errs,
			fnName,
			blkName,
			nil,
			"Entry block parameter count does not match function parameter count",
		)
	} else {
		fp := alHead(fparams)
		ep := alHead(eparams)
		fnm := xaAirVParamName(fp)
		fty := xaAirVParamType(fp)
		ffacts := xaAirVParamFacts(fp)
		enm := xaAirVParamName(ep)
		ety := xaAirVParamType(ep)
		efacts := xaAirVParamFacts(ep)
		e1 := func() any {
			if alEqual(fnm, enm) {
				return errs
			} else {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					nil,
					xaCat4(
						"Entry block param #",
						alStr(idx),
						" name ",
						xaCat3(alStr(enm), " does not match function param ", alStr(fnm)),
					),
				)
			}
		}()
		e2 := func() any {
			if (alTruthy(xaAirTypeValidP(fty)) &&
				alTruthy(xaAirTypeValidP(ety)) &&
				alTruthy(xaAirTypeEqP(fty, ety))) {
				return e1
			} else {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					nil,
					xaCat4(
						"Entry block param ",
						alStr(enm),
						" type ",
						xaCat3(formatSexp(ety), " does not match function param type ", formatSexp(fty)),
					),
				)
			}
		}()
		e3 := func() any {
			if alTruthy(xaAirVFactsEqP(ffacts, efacts)) {
				return e2
			} else {
				return xaAirVPushErr(
					e2,
					fnName,
					blkName,
					nil,
					alCat("Entry block param ", alCat(alStr(enm), " facts do not match function param facts")),
				)
			}
		}()
		return xaAirVCheckEntryParamsLoop(
			alTail(fparams),
			alTail(eparams),
			alWrap((idx + 1)),
			fnName,
			blkName,
			e3,
		)
	}
}

// Verifies that every valtbl entry has a valid type, valid facts, and a live defining site in the CFG.
func xaAirVCheckValtblEntries(vnames any, valtbl any, seenDefs any, fnName any, errs any) any {
	if (vnames == nil) {
		return errs
	} else {
		vn := alHead(vnames)
		e := xaAirVValEntry(vn, valtbl)
		if (e == nil) {
			return xaAirVCheckValtblEntries(
				alTail(vnames),
				valtbl,
				seenDefs,
				fnName,
				xaAirVPushErr(errs, fnName, nil, nil, alCat("Missing valtbl entry for ", alStr(vn))),
			)
		} else {
			ty := nth(1, e)
			facts := nth(2, e)
			e1 := func() any {
				if alTruthy(xaAirTypeValidP(ty)) {
					return errs
				} else {
					return xaAirVPushErr(
						errs,
						fnName,
						nil,
						nil,
						xaCat4("Invalid valtbl type for ", alStr(vn), ": ", formatSexp(ty)),
					)
				}
			}()
			e2 := xaAirVCheckFactsList(facts, fnName, nil, nil, alCat("value ", alStr(vn)), e1)
			e3 := func() any {
				if (!(alTruthy(xaSbHasP(vn, seenDefs)))) {
					return xaAirVPushErr(
						e2,
						fnName,
						nil,
						nil,
						alCat("Orphan valtbl entry without defining site: ", alStr(vn)),
					)
				} else {
					return e2
				}
			}()
			return xaAirVCheckValtblEntries(alTail(vnames), valtbl, seenDefs, fnName, e3)
		}
	}
}

// Checks block-argument arity and type compatibility along a CFG edge into a target block.
func xaAirVCheckEdgeArgs(argOps any, bparams any, idx any, bname any, blocks any, blkidx any, valtbl any, fnName any, blkName any, src any, errs any) any {
	if ((argOps == nil) && (bparams == nil)) {
		return errs
	} else if ((argOps == nil) || (bparams == nil)) {
		return xaAirVPushErr(
			errs,
			fnName,
			blkName,
			src,
			xaCat4(
				"Block-param arity mismatch on edge to block ",
				alStr(bname),
				xaCat3(" (got ", alStr(alWrap((idx + xaListLen(argOps)))), ", expected "),
				alCat(alStr(alWrap((idx + xaListLen(bparams)))), ")"),
			),
		)
	} else {
		aop := alHead(argOps)
		bp := alHead(bparams)
		pty := xaAirVParamType(bp)
		aty := xaAirVOpType(aop, valtbl)
		e1 := func() any {
			if ((aty == nil) ||
				(pty == nil) ||
				(!alTruthy(xaAirTypeValidP(pty))) ||
				alTruthy(xaAirTypeEqP(aty, pty))) {
				if ((aty == nil) && (!(alEq(xaAirVOpTag(aop), alSym("var"))))) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						xaCat4(
							"Invalid operand on edge to ",
							alStr(bname),
							alCat(" param ", alStr(xaAirVParamName(bp))),
							alCat(" for expected type ", formatSexp(pty)),
						),
					)
				} else {
					return errs
				}
			} else {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4(
						"Block-param type mismatch on edge to ",
						alStr(bname),
						xaCat3(" param ", alStr(xaAirVParamName(bp)), ": expected "),
						xaCat3(formatSexp(pty), ", got ", formatSexp(aty)),
					),
				)
			}
		}()
		return xaAirVCheckEdgeArgs(
			alTail(argOps),
			alTail(bparams),
			alWrap((idx + 1)),
			bname,
			blocks,
			blkidx,
			valtbl,
			fnName,
			blkName,
			src,
			e1,
		)
	}
}

// Tests whether every parameter of a block has type val (required for omitted-arg catch handlers).
func xaAirVAllValParamsP(bparams any) any {
	if (bparams == nil) {
		return true
	} else if alEqual(xaAirVParamType(alHead(bparams)), "val") {
		return xaAirVAllValParamsP(alTail(bparams))
	} else {
		return nil
	}
}

// Verifies that a block reference names an existing block and satisfies handler or normal edge-arg rules.
func xaAirVCheckBlkref(bname any, argOps any, blocks any, blkidx any, valtbl any, fnName any, blkName any, src any, allowHandlerOmitP any, errs any) any {
	tid := xaSbGetVal(bname, blkidx)
	if (tid == nil) {
		return xaAirVPushErr(errs, fnName, blkName, src, alCat("Unknown target block ", alStr(bname)))
	} else {
		tblk := xaAirVBlkAt(blocks, tid)
		bparams := xaAirBlkParams(tblk)
		isHnd := xaAirVHasAttrP(xaAirBlkAttrs(tblk), "handler")
		if alTruthy(allowHandlerOmitP) {
			if (!alTruthy(isHnd)) {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat("h.catch.enter target block must carry (attrs handler): ", alStr(bname)),
				)
			} else if ((argOps == nil) && alTruthy(xaAirVAllValParamsP(bparams))) {
				return errs
			} else {
				return xaAirVCheckEdgeArgs(
					argOps,
					bparams,
					0,
					bname,
					blocks,
					blkidx,
					valtbl,
					fnName,
					blkName,
					src,
					errs,
				)
			}
		} else {
			return xaAirVCheckEdgeArgs(
				argOps,
				bparams,
				0,
				bname,
				blocks,
				blkidx,
				valtbl,
				fnName,
				blkName,
				src,
				errs,
			)
		}
	}
}

// Recursively validates all operands in an instruction or terminator (vars, types, facts, data, block refs).
func xaAirVCheckOpList(ops any, blocks any, blkidx any, valtbl any, dataMap any, fnName any, blkName any, src any, allowHandlerOmitP any, errs any) any {
	if (ops == nil) {
		return errs
	} else {
		op := alHead(ops)
		tag := xaAirVOpTag(op)
		if alEq(tag, alSym("var")) {
			vn := xaAirVOpArg1(op)
			if (!(alTruthy(xaSbHasP(vn, valtbl)))) {
				return xaAirVCheckOpList(
					alTail(ops),
					blocks,
					blkidx,
					valtbl,
					dataMap,
					fnName,
					blkName,
					src,
					allowHandlerOmitP,
					xaAirVPushErr(errs, fnName, blkName, src, alCat("Undefined variable ", alStr(vn))),
				)
			} else {
				return xaAirVCheckOpList(
					alTail(ops),
					blocks,
					blkidx,
					valtbl,
					dataMap,
					fnName,
					blkName,
					src,
					allowHandlerOmitP,
					errs,
				)
			}
		} else if alEq(tag, alSym("imm-type")) {
			ty := xaAirVOpArg1(op)
			if (xaAirTypeValidP(ty) == nil) {
				return xaAirVCheckOpList(
					alTail(ops),
					blocks,
					blkidx,
					valtbl,
					dataMap,
					fnName,
					blkName,
					src,
					allowHandlerOmitP,
					xaAirVPushErr(errs, fnName, blkName, src, alCat("Invalid imm-type ", formatSexp(ty))),
				)
			} else {
				return xaAirVCheckOpList(
					alTail(ops),
					blocks,
					blkidx,
					valtbl,
					dataMap,
					fnName,
					blkName,
					src,
					allowHandlerOmitP,
					errs,
				)
			}
		} else if alEq(tag, alSym("imm-fact")) {
			f := xaAirVOpArg1(op)
			if (xaAirFactValidP(f) == nil) {
				return xaAirVCheckOpList(
					alTail(ops),
					blocks,
					blkidx,
					valtbl,
					dataMap,
					fnName,
					blkName,
					src,
					allowHandlerOmitP,
					xaAirVPushErr(errs, fnName, blkName, src, alCat("Invalid imm-fact ", formatSexp(f))),
				)
			} else {
				return xaAirVCheckOpList(
					alTail(ops),
					blocks,
					blkidx,
					valtbl,
					dataMap,
					fnName,
					blkName,
					src,
					allowHandlerOmitP,
					errs,
				)
			}
		} else if alEq(tag, alSym("imm-data")) {
			lbl := alStr(xaAirVOpArg1(op))
			if (!(alTruthy(xaSbHasP(lbl, dataMap)))) {
				return xaAirVCheckOpList(
					alTail(ops),
					blocks,
					blkidx,
					valtbl,
					dataMap,
					fnName,
					blkName,
					src,
					allowHandlerOmitP,
					xaAirVPushErr(errs, fnName, blkName, src, alCat("Unknown data label ", lbl)),
				)
			} else {
				return xaAirVCheckOpList(
					alTail(ops),
					blocks,
					blkidx,
					valtbl,
					dataMap,
					fnName,
					blkName,
					src,
					allowHandlerOmitP,
					errs,
				)
			}
		} else if alEq(tag, alSym("blk-ref")) {
			bname := xaAirVOpArg1(op)
			argOps := xaAirVOpArg2(op)
			e1 := xaAirVCheckBlkref(
				bname,
				argOps,
				blocks,
				blkidx,
				valtbl,
				fnName,
				blkName,
				src,
				allowHandlerOmitP,
				errs,
			)
			return xaAirVCheckOpList(
				xaAppendFast(argOps, alTail(ops)),
				blocks,
				blkidx,
				valtbl,
				dataMap,
				fnName,
				blkName,
				src,
				nil,
				e1,
			)
		} else if alEq(tag, alSym("sw-arm")) {
			bref := xaAirVOpArg2(op)
			if alEq(xaAirVOpTag(bref), alSym("blk-ref")) {
				bname := xaAirVOpArg1(bref)
				argOps := xaAirVOpArg2(bref)
				e1 := xaAirVCheckBlkref(bname, argOps, blocks, blkidx, valtbl, fnName, blkName, src, nil, errs)
				return xaAirVCheckOpList(
					xaAppendFast(argOps, alTail(ops)),
					blocks,
					blkidx,
					valtbl,
					dataMap,
					fnName,
					blkName,
					src,
					nil,
					e1,
				)
			} else {
				return xaAirVCheckOpList(
					alTail(ops),
					blocks,
					blkidx,
					valtbl,
					dataMap,
					fnName,
					blkName,
					src,
					nil,
					xaAirVPushErr(errs, fnName, blkName, src, "Invalid sw-arm target (expected blk-ref)"),
				)
			}
		} else {
			return xaAirVCheckOpList(
				alTail(ops),
				blocks,
				blkidx,
				valtbl,
				dataMap,
				fnName,
				blkName,
				src,
				allowHandlerOmitP,
				errs,
			)
		}
	}
}

// Lists AIR opcodes that allocate or tag fresh storage eligible to introduce a unique fact.
func xaAirVUniqueAllocOpP(opstr any) any {
	return (alEqual(opstr, "h.cons") ||
		alEqual(opstr, "h.vec.new") ||
		alEqual(opstr, "h.vec.set") ||
		alEqual(opstr, "h.vec.set.reuse") ||
		alEqual(opstr, "h.map.put") ||
		alEqual(opstr, "h.map.put.reuse") ||
		alEqual(opstr, "h.rev.reuse") ||
		alEqual(opstr, "h.str.cat") ||
		alEqual(opstr, "h.struct.new") ||
		alEqual(opstr, "h.clo.new") ||
		alEqual(opstr, "h.f64.box") ||
		alEqual(opstr, "l.alloc") ||
		alEqual(opstr, "l.alloc.fill") ||
		alEqual(opstr, "l.tag"))
}

// Fresh-allocating runtime calls (results never alias an input)
func xaAirVUniqueAllocRtP(cname any) any {
	return (alEqual(cname, "rt_b_map_put") ||
		alEqual(cname, "rt_b_vec_set") ||
		alEqual(cname, "rt_b_vec") ||
		alEqual(cname, "rt_str_append2") ||
		alEqual(cname, "rt_b_string_append") ||
		alEqual(cname, "rt_f64_box"))
}

// In-place FBIP runtime calls: may only produce unique when marked consuming (reuse)
func xaAirVFbipRtP(cname any) any {
	return (alEqual(cname, "rt_fbip_map_put") ||
		alEqual(cname, "rt_fbip_vec_set") ||
		alEqual(cname, "rt_fbip_reverse"))
}

// Tests whether an instruction's attributes mark it as in-place consuming via (reuse t) or reuse.
func xaAirVReuseAttrP(attrs any) any {
	rattr := xaAirVGetAttr(attrs, "reuse")
	return alOr(
		((!(rattr == nil)) && (!(alTail(rattr) == nil))),
		func() any {
			return alOr(xaAirVInListP("reuse", attrs), func() any { return xaAirVInListP(alSym("reuse"), attrs) })
		},
	)
}

// Checks whether an instruction (AIR op or fresh/FBIP call.rt) may legally produce a unique result.
func xaAirVUniqueAllocInstP(opstr any, args any, attrs any) any {
	return alOr(
		xaAirVUniqueAllocOpP(opstr),
		func() any {
			return alAnd(
				alEqual(opstr, "call.rt"),
				func() any {
					return func() any {
						cn := xaAirVCalleeName(args)
						return alAnd(
							stringp(cn),
							func() any {
								return alOr(
									xaAirVUniqueAllocRtP(cn),
									func() any {
										return alAnd(xaAirVFbipRtP(cn), func() any { return xaAirVReuseAttrP(attrs) })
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

// Verifies that the defining site of a unique-annotated SSA value is a legal fresh or consuming allocation.
func xaAirVUniqueDefOkP(e any, blocks any) any {
	defOp := alStr(nth(5, e))
	if alTruthy(xaAirVUniqueAllocOpP(defOp)) {
		return true
	} else if (alEqual(defOp, "call.rt") && (!(blocks == nil))) {
		b := nth(3, e)
		i := nth(4, e)
		if ((b >= 0) && (b < xaAirVNblks(blocks))) {
			insts := xaAirBlkInsts(xaAirVBlkAt(blocks, b))
			if ((i >= 0) && (i < xaAirVNinsts(insts))) {
				ins := xaAirVInstAt(insts, i)
				return xaAirVUniqueAllocInstP(defOp, xaAirInstArgs(ins), xaAirInstAttrs(ins))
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

// Audits valtbl entries to reject illegal unique facts on constants, entry params, h.refine, or non-alloc ops.
func xaAirVCheckUniqueConstValtblBlks(vnames any, valtbl any, blocks any, fnName any, errs any) any {
	if (vnames == nil) {
		return errs
	} else {
		vn := alHead(vnames)
		e := xaAirVValEntry(vn, valtbl)
		if (e == nil) {
			return xaAirVCheckUniqueConstValtblBlks(alTail(vnames), valtbl, blocks, fnName, errs)
		} else {
			facts := nth(2, e)
			defOp := alStr(nth(5, e))
			if alTruthy(xaAirVHasFactP(facts, "unique")) {
				if (alEqual(defOp, "h.const") || alEqual(defOp, "imm-data") || alEqual(defOp, "h.refine")) {
					return xaAirVCheckUniqueConstValtblBlks(
						alTail(vnames),
						valtbl,
						blocks,
						fnName,
						xaAirVPushErr(
							errs,
							fnName,
							nil,
							nil,
							xaCat3("Illegal unique fact on ", defOp, alCat(" value ", alStr(vn))),
						),
					)
				} else if alEqual(defOp, "param") {
					if (nth(3, e) <= 0) {
						return xaAirVCheckUniqueConstValtblBlks(
							alTail(vnames),
							valtbl,
							blocks,
							fnName,
							xaAirVPushErr(errs, fnName, nil, nil, alCat("Illegal unique fact on param value ", alStr(vn))),
						)
					} else {
						return xaAirVCheckUniqueConstValtblBlks(alTail(vnames), valtbl, blocks, fnName, errs)
					}
				} else if (!(alTruthy(xaAirVUniqueDefOkP(e, blocks)))) {
					return xaAirVCheckUniqueConstValtblBlks(
						alTail(vnames),
						valtbl,
						blocks,
						fnName,
						xaAirVPushErr(
							errs,
							fnName,
							nil,
							nil,
							xaCat3("Illegal unique fact on non-allocating op ", defOp, alCat(" value ", alStr(vn))),
						),
					)
				} else {
					return xaAirVCheckUniqueConstValtblBlks(alTail(vnames), valtbl, blocks, fnName, errs)
				}
			} else {
				return xaAirVCheckUniqueConstValtblBlks(alTail(vnames), valtbl, blocks, fnName, errs)
			}
		}
	}
}

// Convenience wrapper invoking xa-air-v-check-unique-const-valtbl-blks without block lookup.
func xaAirVCheckUniqueConstValtbl(vnames any, valtbl any, fnName any, errs any) any {
	return xaAirVCheckUniqueConstValtblBlks(vnames, valtbl, nil, fnName, errs)
}

// Identifies fixed-offset AIR-L memory and atomic instructions subject to constant-offset bounds checking.
func xaAirVMemOpP(opstr any) any {
	return (alEqual(opstr, "l.load") ||
		alEqual(opstr, "l.load.imm") ||
		alEqual(opstr, "l.load.vol") ||
		alEqual(opstr, "l.store") ||
		alEqual(opstr, "l.store.wb") ||
		alEqual(opstr, "v.load") ||
		alEqual(opstr, "v.store") ||
		alEqual(opstr, "l.load.acq") ||
		alEqual(opstr, "l.load.sc") ||
		alEqual(opstr, "l.store.rel") ||
		alEqual(opstr, "l.store.sc") ||
		alEqual(opstr, "l.cas") ||
		alEqual(opstr, "l.xchg") ||
		alEqual(opstr, "l.xadd"))
}

// Normalizes memory instruction operands into (imm-type base offset val) with or without a leading type.
func xaAirVMemOperands(args any) any {
	if (args == nil) {
		return []any{nil, nil, nil, nil}
	} else if alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) {
		return []any{
			xaAirVOpArg1(alHead(args)),
			func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }(),
			func() any { if pairp(alTail(alTail(args))) { return nth(2, args) }; return nil }(),
			func() any { if pairp(alTail(alTail(alTail(args)))) { return nth(3, args) }; return nil }(),
		}
	} else {
		return []any{
			nil,
			alHead(args),
			func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }(),
			func() any { if pairp(alTail(alTail(args))) { return nth(2, args) }; return nil }(),
		}
	}
}

// Resolves the heap-layout window governing a constant-offset access on a val base: the nearest `kind`
// refinement, or only the header word of a tag-N object when a `tag` refinement contradicts that kind. Facts that
// disagree describe a path no value takes, and the one access the compiler emits there is a union member guard
// reading the header of a tag-5 object it statically knows as a string, so every other offset fails closed and a
// contradicting non-pointer tag (0 or 7) admits none. Returns `(name tag min-off max-off var-size-p)`, or nil when
// no layout is known.
func xaAirVOffsetWindow(bname any, valtbl any, blocks any) any {
	kf := xaAirVChainGetFactLoop(bname, "kind", valtbl, blocks, map[any]any{}, 0)
	if (kf == nil) {
		return nil
	} else {
		kname := alTail(kf)
		kinfo := xaAirKindInfo(kname)
		if (kinfo == nil) {
			return nil
		} else {
			tf := xaAirVChainGetFactLoop(bname, "tag", valtbl, blocks, map[any]any{}, 0)
			tg := func() any { if (tf == nil) { return nil }; return alTail(tf) }()
			if ((!numberp(tg)) || (tg == nth(1, kinfo))) {
				return []any{kname, nth(1, kinfo), nth(2, kinfo), nth(3, kinfo), nth(4, kinfo)}
			} else if ((tg >= 1) && (tg <= 6)) {
				return []any{alCat(kname, alCat(" refined to tag ", alStr(tg))), tg, (0 - tg), (0 - tg), nil}
			} else {
				return []any{alCat(kname, alCat(" refined to non-pointer tag ", alStr(tg))), tg, 0, -8, nil}
			}
		}
	}
}

// Verifies constant byte offsets against known heap object kind bounds (min-off..max-off) and access width.
func xaAirVCheckConstOffset(opstr any, args any, valtbl any, blocks any, fnName any, blkName any, src any, errs any) any {
	if (xaAirVMemOpP(opstr) == nil) {
		return errs
	} else {
		mops := xaAirVMemOperands(args)
		mty := nth(0, mops)
		baseOp := nth(1, mops)
		offOp := nth(2, mops)
		if (alEq(xaAirVOpTag(baseOp), alSym("var")) && alEq(xaAirVOpTag(offOp), alSym("imm-i"))) {
			bname := xaAirVOpArg1(baseOp)
			bty := xaAirVValType(bname, valtbl)
			off := xaAirVOpArg1(offOp)
			win := xaAirVOffsetWindow(bname, valtbl, blocks)
			if (win == nil) {
				return errs
			} else {
				kname := nth(0, win)
				tag := nth(1, win)
				minOff := nth(2, win)
				maxOff := nth(3, win)
				varP := nth(4, win)
				tb := func() any { if (mty == nil) { return 8 }; return xaAirTypeBytes(mty) }()
				w := func() any { if (tb > 0) { return tb }; return 8 }()
				lo := func() any { if alTruthy(xaAirVTypeIsP(bty, "ptr")) { return (minOff + tag) }; return minOff }()
				hiEnd := func() any { if alTruthy(xaAirVTypeIsP(bty, "ptr")) { return ((maxOff + tag) + 8) }; return (maxOff + 8) }()
				if ((off < lo) || ((varP == nil) && ((off + w) > hiEnd))) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						xaCat5(
							"Constant offset ",
							alStr(off),
							" (width ",
							alStr(w),
							xaCat5(
								") out of bounds for kind ",
								alStr(kname),
								" [",
								alStr(lo),
								alCat("..", alCat(alStr((hiEnd - w)), "]")),
							),
						),
					)
				} else {
					return errs
				}
			}
		} else {
			return errs
		}
	}
}

// Extracts the thread-context slot name string from a symbol, string, or kind immediate operand.
func xaAirVTcSlotName(slotOp any) any {
	stag := xaAirVOpTag(slotOp)
	if (alEq(stag, alSym("imm-sym")) || alEq(stag, alSym("imm-str")) || alEq(stag, alSym("imm-kind"))) {
		return alStr(xaAirVOpArg1(slotOp))
	} else if (stringp(slotOp) || symbolp(slotOp)) {
		return alStr(slotOp)
	} else {
		return nil
	}
}

// Validates an indexed TC slot access (i64 index, array-sized slot, bounds check, privileged dynamic index).
func xaAirVCheckTcIdx(idxOp any, opstr any, sname any, qwords any, privP any, valtbl any, fnName any, blkName any, src any, errs any) any {
	ity := xaAirVOpType(idxOp, valtbl)
	e0 := func() any { if alTruthy(xaAirVTypeIsP(ity, "i64")) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " index must have type i64")) }()
	if (qwords == 1) {
		return xaAirVPushErr(
			e0,
			fnName,
			blkName,
			src,
			alCat(opstr, alCat(" indexed form not allowed on scalar slot ", sname)),
		)
	} else if alEq(xaAirVOpTag(idxOp), alSym("imm-i")) {
		k := xaAirVOpArg1(idxOp)
		if ((k < 0) || (k >= qwords)) {
			return xaAirVPushErr(
				e0,
				fnName,
				blkName,
				src,
				xaCat4(opstr, " index out of bounds for TC slot ", sname, alCat(": ", alStr(k))),
			)
		} else {
			return e0
		}
	} else if (privP == nil) {
		return xaAirVPushErr(
			e0,
			fnName,
			blkName,
			src,
			alCat(opstr, " dynamic TC index requires privileged module"),
		)
	} else {
		return e0
	}
}

// Loads that copy a memory word into their destination (plain, indexed, ordered, TC, and atomic old-value reads).
func xaAirVPtrMemLoadOpP(opstr any) any {
	return (alEqual(opstr, "l.load") ||
		alEqual(opstr, "l.load.imm") ||
		alEqual(opstr, "l.load.vol") ||
		alEqual(opstr, "l.load.acq") ||
		alEqual(opstr, "l.load.sc") ||
		alEqual(opstr, "l.loadx") ||
		alEqual(opstr, "l.tc.load") ||
		alEqual(opstr, "l.cas") ||
		alEqual(opstr, "l.xchg") ||
		alEqual(opstr, "l.xadd"))
}

// Stores and atomics whose last operand is the word written to memory (plain, indexed, ordered, and TC stores).
func xaAirVPtrMemStoreOpP(opstr any) any {
	return (alEqual(opstr, "l.store") ||
		alEqual(opstr, "l.storex") ||
		alEqual(opstr, "l.store.rel") ||
		alEqual(opstr, "l.store.sc") ||
		alEqual(opstr, "l.tc.store") ||
		alEqual(opstr, "l.cas") ||
		alEqual(opstr, "l.xchg") ||
		alEqual(opstr, "l.xadd"))
}

// Returns the last operand of an operand list (the value a store or atomic writes), or nil when empty.
func xaAirVLastArg(args any) any {
	if (!pairp(args)) {
		return nil
	} else if (alTail(args) == nil) {
		return alHead(args)
	} else {
		return xaAirVLastArg(alTail(args))
	}
}

// True when any instruction destination is declared with type `ptr`.
func xaAirVAnyPtrDstP(dsts any) any {
	if (dsts == nil) {
		return nil
	} else if alTruthy(xaAirVTypeIsP(xaAirVDstType(alHead(dsts)), "ptr")) {
		return true
	} else {
		return xaAirVAnyPtrDstP(alTail(dsts))
	}
}

// Rejects a raw `ptr` moved through memory (a `(type ptr)` access, a ptr loaded into a dst, or a ptr operand stored)
// outside privileged modules: Rule P1 sees only SSA values there (mirrors alien-ir-verify; lowering never emits one).
func xaAirVCheckPtrMem(opstr any, args any, dsts any, valtbl any, privP any, fnName any, blkName any, src any, errs any) any {
	if (alTruthy(privP) ||
		(!(alTruthy(xaAirVPtrMemLoadOpP(opstr)) || alTruthy(xaAirVPtrMemStoreOpP(opstr))))) {
		return errs
	} else {
		mty := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type"))) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		ldPtr := alAnd(xaAirVPtrMemLoadOpP(opstr), func() any { return xaAirVAnyPtrDstP(dsts) })
		stPtr := alAnd(
			xaAirVPtrMemStoreOpP(opstr),
			func() any {
				return xaAirVTypeIsP(xaAirVOpType(xaAirVLastArg(args), valtbl), "ptr")
			},
		)
		if (alTruthy(xaAirVTypeIsP(mty, "ptr")) || alTruthy(ldPtr) || alTruthy(stPtr)) {
			return xaAirVPushErr(
				errs,
				fnName,
				blkName,
				src,
				alCat(opstr, " moves a raw ptr through memory, which requires a privileged module (Rule P1 cannot track it)"),
			)
		} else {
			return errs
		}
	}
}

// Verifies l.tc.load/l.tc.store slot existence, privilege level, GC-scanned val typing, and index bounds.
// Sandboxed builtin fast paths may read the sandbox mode, but only privileged code can write it.
func xaAirVCheckTcOp(opstr any, args any, dsts any, valtbl any, privP any, fnName any, blkName any, src any, errs any) any {
	if (!(alEqual(opstr, "l.tc.load") || alEqual(opstr, "l.tc.store"))) {
		return errs
	} else {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		slotOp := func() any { if pairp(rem) { return alHead(rem) }; return nil }()
		sname := xaAirVTcSlotName(slotOp)
		sinfo := func() any { if (sname == nil) { return nil }; return xaAirTcSlotInfo(sname) }()
		if (sinfo == nil) {
			return xaAirVPushErr(
				errs,
				fnName,
				blkName,
				src,
				alCat("Unknown or invalid TC slot in ", alCat(opstr, alCat(": ", formatSexp(slotOp)))),
			)
		} else {
			scannedP := nth(1, sinfo)
			qwords := xaAirTcSlotQwords(sname)
			nrem := xaListLen(rem)
			readSandboxP := alAnd(
				alEqual(sname, "sandbox"),
				func() any {
					return alAnd(
						alEqual(opstr, "l.tc.load"),
						func() any {
							return alAnd(
								(nrem == 1),
								func() any {
									return alAnd(pairp(dsts), func() any { return xaAirVTypeIsP(xaAirVDstType(alHead(dsts)), "i64") })
								},
							)
						},
					)
				},
			)
			ep := func() any {
				if ((privP == nil) && (xaAirTcSlotPublicP(sname) == nil) && (readSandboxP == nil)) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						alCat("l.tc.load/store on privileged TC slot requires privileged module: ", sname),
					)
				} else {
					return errs
				}
			}()
			if alEqual(opstr, "l.tc.load") {
				e1 := func() any { if alEqual(xaListLen(dsts), 1) { return ep }; return xaAirVPushErr(ep, fnName, blkName, src, "l.tc.load must have 1 dst") }()
				e2 := func() any {
					if pairp(dsts) {
						dty := xaAirVDstType(alHead(dsts))
						ea := func() any { if ((mty == nil) || alTruthy(xaAirTypeEqP(dty, mty))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.tc.load dst type mismatches imm-type") }()
						if (alTruthy(scannedP) && (xaAirVTypeIsP(dty, "val") == nil)) {
							return xaAirVPushErr(
								ea,
								fnName,
								blkName,
								src,
								alCat("GC-scanned TC slot ", alCat(sname, " requires val dst")),
							)
						} else {
							return ea
						}
					} else {
						return e1
					}
				}()
				if (nrem == 1) {
					return e2
				} else if (nrem == 2) {
					return xaAirVCheckTcIdx(nth(1, rem), opstr, sname, qwords, privP, valtbl, fnName, blkName, src, e2)
				} else {
					return xaAirVPushErr(e2, fnName, blkName, src, "Malformed l.tc.load operands")
				}
			} else {
				e0 := func() any { if (dsts == nil) { return ep }; return xaAirVPushErr(ep, fnName, blkName, src, "l.tc.store cannot have dsts") }()
				if (nrem == 2) {
					valOp := nth(1, rem)
					vty := xaAirVOpType(valOp, valtbl)
					e1 := func() any { if ((mty == nil) || ((!(vty == nil)) && alTruthy(xaAirTypeEqP(vty, mty)))) { return e0 }; return xaAirVPushErr(e0, fnName, blkName, src, "l.tc.store value type mismatches imm-type") }()
					if (alTruthy(scannedP) && ((vty == nil) || (xaAirVTypeIsP(vty, "val") == nil))) {
						return xaAirVPushErr(
							e1,
							fnName,
							blkName,
							src,
							xaCat4("Cannot store non-val type ", formatSexp(vty), " into GC-scanned TC slot ", sname),
						)
					} else {
						return e1
					}
				} else if (nrem == 3) {
					idxOp := nth(1, rem)
					valOp := nth(2, rem)
					vty := xaAirVOpType(valOp, valtbl)
					e1 := xaAirVCheckTcIdx(idxOp, opstr, sname, qwords, privP, valtbl, fnName, blkName, src, e0)
					e2 := func() any { if ((mty == nil) || ((!(vty == nil)) && alTruthy(xaAirTypeEqP(vty, mty)))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.tc.store value type mismatches imm-type") }()
					if (alTruthy(scannedP) && ((vty == nil) || (xaAirVTypeIsP(vty, "val") == nil))) {
						return xaAirVPushErr(
							e2,
							fnName,
							blkName,
							src,
							xaCat4("Cannot store non-val type ", formatSexp(vty), " into GC-scanned TC slot ", sname),
						)
					} else {
						return e2
					}
				} else {
					return xaAirVPushErr(e0, fnName, blkName, src, "Malformed l.tc.store operands")
				}
			}
		}
	}
}

// Rejects memory orderings that are semantically illegal for a specific atomic load, store, or fence op.
func xaAirVAtomicOrdBadP(opstr any, ostr any) any {
	if alEqual(opstr, "l.load.acq") {
		return (alEqual(ostr, "rel") ||
			alEqual(ostr, "release") ||
			alEqual(ostr, "acqrel") ||
			alEqual(ostr, "acq_rel") ||
			alEqual(ostr, "rlx") ||
			alEqual(ostr, "relaxed"))
	} else if alEqual(opstr, "l.load.sc") {
		return (alEqual(ostr, "rel") ||
			alEqual(ostr, "release") ||
			alEqual(ostr, "acqrel") ||
			alEqual(ostr, "acq_rel") ||
			alEqual(ostr, "acq") ||
			alEqual(ostr, "acquire") ||
			alEqual(ostr, "rlx") ||
			alEqual(ostr, "relaxed"))
	} else if alEqual(opstr, "l.store.rel") {
		return (alEqual(ostr, "acq") ||
			alEqual(ostr, "acquire") ||
			alEqual(ostr, "acqrel") ||
			alEqual(ostr, "acq_rel") ||
			alEqual(ostr, "rlx") ||
			alEqual(ostr, "relaxed"))
	} else if alEqual(opstr, "l.store.sc") {
		return (alEqual(ostr, "acq") ||
			alEqual(ostr, "acquire") ||
			alEqual(ostr, "acqrel") ||
			alEqual(ostr, "acq_rel") ||
			alEqual(ostr, "rel") ||
			alEqual(ostr, "release") ||
			alEqual(ostr, "rlx") ||
			alEqual(ostr, "relaxed"))
	} else if alEqual(opstr, "l.fence") {
		return (alEqual(ostr, "rlx") || alEqual(ostr, "relaxed"))
	} else {
		return nil
	}
}

// Extracts the byte-offset operand from an atomic memory instruction's remaining arguments.
func xaAirVAtomicOffOp(opstr any, rem any) any {
	n := xaListLen(rem)
	if (alEqual(opstr, "l.load.acq") || alEqual(opstr, "l.load.sc")) {
		if (n >= 2) {
			return nth(1, rem)
		} else {
			return nil
		}
	} else if (alEqual(opstr, "l.store.rel") ||
		alEqual(opstr, "l.store.sc") ||
		alEqual(opstr, "l.xchg") ||
		alEqual(opstr, "l.xadd")) {
		if (n >= 3) {
			return nth(1, rem)
		} else {
			return nil
		}
	} else if alEqual(opstr, "l.cas") {
		if (n >= 4) {
			return nth(1, rem)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Identifies atomic RMW and fence ops (l.cas, l.xchg, l.xadd, l.fence) requiring an explicit (ord ...) clause.
func xaAirVAtomicNeedsOrdP(opstr any) any {
	return (alEqual(opstr, "l.cas") ||
		alEqual(opstr, "l.xchg") ||
		alEqual(opstr, "l.xadd") ||
		alEqual(opstr, "l.fence"))
}

// Resolves the 3-bit runtime pointer tag for a val base from its tag or kind refinement chain.
func xaAirVValTagNum(bname any, valtbl any, blocks any) any {
	th := xaAirVChainGetFactLoop(bname, "tag", valtbl, blocks, map[any]any{}, 0)
	if (!(th == nil)) {
		return alTail(th)
	} else {
		kh := xaAirVChainGetFactLoop(bname, "kind", valtbl, blocks, map[any]any{}, 0)
		if (kh == nil) {
			return nil
		} else {
			ki := xaAirKindInfo(alTail(kh))
			if (ki == nil) {
				return nil
			} else {
				return nth(1, ki)
			}
		}
	}
}

// Verifies atomic ordering clauses and natural alignment of constant offsets (accounting for tagged val pointers).
func xaAirVCheckAtomic(opstr any, flags any, args any, attrs any, valtbl any, blocks any, fnName any, blkName any, src any, errs any) any {
	if ((flags & 8) == 0) {
		return errs
	} else {
		ordCnt := alWrap((xaAirVCountTag(attrs, "ord", 0) + xaAirVCountTag(attrs, "ordering", 0)))
		e0 := func() any { if (ordCnt > 1) { return xaAirVPushErr(errs, fnName, blkName, src, alCat("Duplicate ord attribute on atomic op ", opstr)) }; return errs }()
		oa1 := xaAirVGetAttr(attrs, "ord")
		oa2 := func() any { if (oa1 == nil) { return xaAirVGetAttr(attrs, "ordering") }; return oa1 }()
		oa := func() any {
			if ((oa2 == nil) &&
				alEqual(opstr, "l.fence") &&
				pairp(args) &&
				(alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")) ||
					alEq(xaAirVOpTag(alHead(args)), alSym("imm-str")))) {
				return alCons(true, xaAirVOpArg1(alHead(args)))
			} else {
				return oa2
			}
		}()
		e1 := func() any {
			if (oa == nil) {
				if alTruthy(xaAirVAtomicNeedsOrdP(opstr)) {
					return xaAirVPushErr(
						e0,
						fnName,
						blkName,
						src,
						alCat("Atomic op ", alCat(opstr, " requires explicit ordering (ord ...)")),
					)
				} else {
					return e0
				}
			} else {
				ord := alTail(oa)
				if (xaAirOrdValidP(ord) == nil) {
					return xaAirVPushErr(e0, fnName, blkName, src, alCat("Invalid atomic ordering ", formatSexp(ord)))
				} else if alTruthy(xaAirVAtomicOrdBadP(opstr, alStr(ord))) {
					return xaAirVPushErr(
						e0,
						fnName,
						blkName,
						src,
						xaCat4("Illegal ordering ", alStr(ord), " for atomic op ", opstr),
					)
				} else {
					return e0
				}
			}
		}()
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		tb := func() any { if (mty == nil) { return 8 }; return xaAirTypeBytes(mty) }()
		align := func() any { if (tb > 0) { return tb }; return 8 }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		baseOp := func() any { if pairp(rem) { return alHead(rem) }; return nil }()
		offOp := xaAirVAtomicOffOp(opstr, rem)
		if (alEq(xaAirVOpTag(baseOp), alSym("var")) && alEq(xaAirVOpTag(offOp), alSym("imm-i"))) {
			bname := xaAirVOpArg1(baseOp)
			bty := xaAirVValType(bname, valtbl)
			off := xaAirVOpArg1(offOp)
			if alTruthy(xaAirVTypeIsP(bty, "ptr")) {
				if (!(alMod(off, align) == 0)) {
					return xaAirVPushErr(
						e1,
						fnName,
						blkName,
						src,
						xaCat5(
							"Misaligned atomic offset ",
							alStr(off),
							" (align ",
							alStr(align),
							alCat(") on ptr in ", opstr),
						),
					)
				} else {
					return e1
				}
			} else if alTruthy(xaAirVTypeIsP(bty, "val")) {
				tg := xaAirVValTagNum(bname, valtbl, blocks)
				if (tg == nil) {
					return xaAirVPushErr(
						e1,
						fnName,
						blkName,
						src,
						alCat("Atomic op on val base without known tag/kind in ", opstr),
					)
				} else if (!(alMod((off + tg), align) == 0)) {
					return xaAirVPushErr(
						e1,
						fnName,
						blkName,
						src,
						xaCat5(
							"Misaligned atomic offset ",
							alStr(off),
							" (tag ",
							alStr(tg),
							alCat(", align ", alCat(alStr(align), alCat(") on val in ", opstr))),
						),
					)
				} else {
					return e1
				}
			} else {
				return e1
			}
		} else {
			return e1
		}
	}
}

// Verifies that every operand in a list has the exact expected AIR type.
func xaAirVCheckAllArgsType(args any, expected any, valtbl any, fnName any, blkName any, src any, opstr any, errs any) any {
	if (args == nil) {
		return errs
	} else {
		aty := xaAirVOpType(alHead(args), valtbl)
		if ((!(aty == nil)) && alTruthy(xaAirTypeEqP(aty, expected))) {
			return xaAirVCheckAllArgsType(alTail(args), expected, valtbl, fnName, blkName, src, opstr, errs)
		} else {
			return xaAirVCheckAllArgsType(
				alTail(args),
				expected,
				valtbl,
				fnName,
				blkName,
				src,
				opstr,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat5(opstr, " expects arg of type ", formatSexp(expected), ", got ", formatSexp(aty)),
				),
			)
		}
	}
}

// Verifies that every operand in a list has an unboxed raw integer type (i8..i64).
func xaAirVCheckAllArgsRawInt(args any, valtbl any, fnName any, blkName any, src any, opstr any, errs any) any {
	if (args == nil) {
		return errs
	} else {
		aty := xaAirVOpType(alHead(args), valtbl)
		if ((!(aty == nil)) && alTruthy(xaAirVRawIntTypeP(aty))) {
			return xaAirVCheckAllArgsRawInt(alTail(args), valtbl, fnName, blkName, src, opstr, errs)
		} else {
			return xaAirVCheckAllArgsRawInt(
				alTail(args),
				valtbl,
				fnName,
				blkName,
				src,
				opstr,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4(opstr, " expects raw integer arg, got ", formatSexp(aty), ""),
				),
			)
		}
	}
}

// Verifies that every operand in a list has a raw integer or ptr type for low-level comparisons.
func xaAirVCheckAllArgsIntOrPtr(args any, valtbl any, fnName any, blkName any, src any, opstr any, errs any) any {
	if (args == nil) {
		return errs
	} else {
		aty := xaAirVOpType(alHead(args), valtbl)
		if ((!(aty == nil)) && (alTruthy(xaAirVRawIntTypeP(aty)) || alTruthy(xaAirVTypeIsP(aty, "ptr")))) {
			return xaAirVCheckAllArgsIntOrPtr(alTail(args), valtbl, fnName, blkName, src, opstr, errs)
		} else {
			return xaAirVCheckAllArgsIntOrPtr(
				alTail(args),
				valtbl,
				fnName,
				blkName,
				src,
				opstr,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4(opstr, " expects raw integer or ptr arg, got ", formatSexp(aty), ""),
				),
			)
		}
	}
}

// Checks direct call argument count and types against the callee function's declared parameters.
func xaAirVCheckCallSigArgs(cargs any, fparams any, idx any, cname any, valtbl any, fnName any, blkName any, src any, opstr any, errs any) any {
	if ((cargs == nil) && (fparams == nil)) {
		return errs
	} else if ((cargs == nil) || (fparams == nil)) {
		return xaAirVPushErr(errs, fnName, blkName, src, xaCat4(opstr, " to ", cname, " arity mismatch"))
	} else {
		aty := xaAirVOpType(alHead(cargs), valtbl)
		pty := xaAirVParamType(alHead(fparams))
		e1 := func() any {
			if ((!(aty == nil)) && (!(pty == nil)) && alTruthy(xaAirTypeEqP(aty, pty))) {
				return errs
			} else {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat5(
						opstr,
						" to ",
						cname,
						" arg #",
						xaCat3(alStr(idx), " type mismatch: expected ", formatSexp(pty)),
					),
				)
			}
		}()
		return xaAirVCheckCallSigArgs(
			alTail(cargs),
			alTail(fparams),
			alWrap((idx + 1)),
			cname,
			valtbl,
			fnName,
			blkName,
			src,
			opstr,
			e1,
		)
	}
}

// Checks direct call destination count and types against the callee function's declared return types.
func xaAirVCheckCallSigRets(dsts any, frets any, idx any, cname any, fnName any, blkName any, src any, opstr any, errs any) any {
	if ((dsts == nil) && (frets == nil)) {
		return errs
	} else if ((dsts == nil) || (frets == nil)) {
		return xaAirVPushErr(
			errs,
			fnName,
			blkName,
			src,
			xaCat4(opstr, " to ", cname, " return arity mismatch"),
		)
	} else {
		dty := xaAirVDstType(alHead(dsts))
		rty := alHead(frets)
		e1 := func() any {
			if ((!(dty == nil)) && (!(rty == nil)) && alTruthy(xaAirTypeEqP(dty, rty))) {
				return errs
			} else {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat5(
						opstr,
						" to ",
						cname,
						" ret #",
						xaCat3(alStr(idx), " type mismatch: expected ", formatSexp(rty)),
					),
				)
			}
		}()
		return xaAirVCheckCallSigRets(
			alTail(dsts),
			alTail(frets),
			alWrap((idx + 1)),
			cname,
			fnName,
			blkName,
			src,
			opstr,
			e1,
		)
	}
}

// Verifies that a tail-callee's return type list matches the enclosing caller's return signature.
func xaAirVCheckTypeListsMatch(t1 any, t2 any, idx any, cname any, fnName any, blkName any, src any, opstr any, errs any) any {
	if ((t1 == nil) && (t2 == nil)) {
		return errs
	} else if ((t1 == nil) || (t2 == nil)) {
		return xaAirVPushErr(
			errs,
			fnName,
			blkName,
			src,
			xaCat4(opstr, " to ", cname, " return arity does not match caller"),
		)
	} else {
		e1 := func() any {
			if alTruthy(xaAirTypeEqP(alHead(t1), alHead(t2))) {
				return errs
			} else {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat5(opstr, " to ", cname, " ret #", alCat(alStr(idx), " does not match caller return type")),
				)
			}
		}()
		return xaAirVCheckTypeListsMatch(
			alTail(t1),
			alTail(t2),
			alWrap((idx + 1)),
			cname,
			fnName,
			blkName,
			src,
			opstr,
			e1,
		)
	}
}

// Verifies that syscall arguments passed to l.sys are all i64 or ptr.
func xaAirVCheckAllArgsI64OrPtr(args any, valtbl any, fnName any, blkName any, src any, opstr any, errs any) any {
	if (args == nil) {
		return errs
	} else {
		aty := xaAirVOpType(alHead(args), valtbl)
		if ((!(aty == nil)) &&
			(alTruthy(xaAirVTypeIsP(aty, "i64")) || alTruthy(xaAirVTypeIsP(aty, "ptr")))) {
			return xaAirVCheckAllArgsI64OrPtr(alTail(args), valtbl, fnName, blkName, src, opstr, errs)
		} else {
			return xaAirVCheckAllArgsI64OrPtr(
				alTail(args),
				valtbl,
				fnName,
				blkName,
				src,
				opstr,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4(opstr, " expects i64 or ptr arg, got ", formatSexp(aty), ""),
				),
			)
		}
	}
}

// Whitelists the supported Linux x86-64 syscall names permitted in l.sys instructions.
func xaAirVKnownSysP(sname any) any {
	return (alEqual(sname, "read") ||
		alEqual(sname, "write") ||
		alEqual(sname, "open") ||
		alEqual(sname, "close") ||
		alEqual(sname, "stat") ||
		alEqual(sname, "fstat") ||
		alEqual(sname, "lstat") ||
		alEqual(sname, "poll") ||
		alEqual(sname, "lseek") ||
		alEqual(sname, "mmap") ||
		alEqual(sname, "mprotect") ||
		alEqual(sname, "munmap") ||
		alEqual(sname, "madvise") ||
		alEqual(sname, "brk") ||
		alEqual(sname, "rt_sigaction") ||
		alEqual(sname, "ioctl") ||
		alEqual(sname, "pread64") ||
		alEqual(sname, "pwrite64") ||
		alEqual(sname, "pipe") ||
		alEqual(sname, "sched_yield") ||
		alEqual(sname, "dup") ||
		alEqual(sname, "dup2") ||
		alEqual(sname, "nanosleep") ||
		alEqual(sname, "getpid") ||
		alEqual(sname, "socket") ||
		alEqual(sname, "connect") ||
		alEqual(sname, "accept") ||
		alEqual(sname, "sendto") ||
		alEqual(sname, "recvfrom") ||
		alEqual(sname, "shutdown") ||
		alEqual(sname, "bind") ||
		alEqual(sname, "listen") ||
		alEqual(sname, "setsockopt") ||
		alEqual(sname, "getsockopt") ||
		alEqual(sname, "clone") ||
		alEqual(sname, "fork") ||
		alEqual(sname, "execve") ||
		alEqual(sname, "exit") ||
		alEqual(sname, "wait4") ||
		alEqual(sname, "waitid") ||
		alEqual(sname, "kill") ||
		alEqual(sname, "setpgid") ||
		alEqual(sname, "fcntl") ||
		alEqual(sname, "flock") ||
		alEqual(sname, "fsync") ||
		alEqual(sname, "fdatasync") ||
		alEqual(sname, "ftruncate") ||
		alEqual(sname, "getcwd") ||
		alEqual(sname, "chdir") ||
		alEqual(sname, "rename") ||
		alEqual(sname, "mkdir") ||
		alEqual(sname, "rmdir") ||
		alEqual(sname, "unlink") ||
		alEqual(sname, "readlink") ||
		alEqual(sname, "chmod") ||
		alEqual(sname, "umask") ||
		alEqual(sname, "getrlimit") ||
		alEqual(sname, "getuid") ||
		alEqual(sname, "getgid") ||
		alEqual(sname, "geteuid") ||
		alEqual(sname, "getegid") ||
		alEqual(sname, "getppid") ||
		alEqual(sname, "arch_prctl") ||
		alEqual(sname, "gettid") ||
		alEqual(sname, "futex") ||
		alEqual(sname, "getdents64") ||
		alEqual(sname, "clock_gettime") ||
		alEqual(sname, "exit_group") ||
		alEqual(sname, "openat") ||
		alEqual(sname, "mkdirat") ||
		alEqual(sname, "newfstatat") ||
		alEqual(sname, "unlinkat") ||
		alEqual(sname, "readlinkat") ||
		alEqual(sname, "renameat") ||
		alEqual(sname, "fchmodat") ||
		alEqual(sname, "ppoll") ||
		alEqual(sname, "dup3") ||
		alEqual(sname, "pipe2") ||
		alEqual(sname, "renameat2") ||
		alEqual(sname, "getrandom") ||
		alEqual(sname, "statx") ||
		alEqual(sname, "prctl") ||
		alEqual(sname, "accept4") ||
		alEqual(sname, "prlimit64") ||
		alEqual(sname, "seccomp") ||
		alEqual(sname, "close_range") ||
		alEqual(sname, "fchmod"))
}

// Checks whether an operand refers to static imm-data or an immutable SSA value.
func xaAirVOpImmutableP(op any, valtbl any, blocks any) any {
	return alOr(
		alEq(xaAirVOpTag(op), alSym("imm-data")),
		func() any {
			return alAnd(
				alEq(xaAirVOpTag(op), alSym("var")),
				func() any {
					return xaAirVValImmutableP(xaAirVOpArg1(op), valtbl, blocks)
				},
			)
		},
	)
}

// Performs per-opcode operand, destination, immutability, and call-signature type checks across AIR instructions.
func xaAirVCheckInstTyping(inst any, valtbl any, blocks any, dataMap any, fnMap any, privP any, fnName any, blkName any, errs any) any {
	opstr := alStr(xaAirInstOp(inst))
	args := xaAirInstArgs(inst)
	dsts := xaAirInstDsts(inst)
	src := xaAirInstSrc(inst)
	ndsts := xaListLen(dsts)
	d0ty := func() any { if pairp(dsts) { return xaAirVDstType(alHead(dsts)) }; return nil }()
	if (alEqual(opstr, "l.load") ||
		alEqual(opstr, "l.load.imm") ||
		alEqual(opstr, "l.load.vol") ||
		alEqual(opstr, "l.load.acq") ||
		alEqual(opstr, "l.load.sc")) {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		baseOp := func() any { if pairp(rem) { return alHead(rem) }; return nil }()
		offOp := func() any { if (pairp(rem) && pairp(alTail(rem))) { return nth(1, rem) }; return nil }()
		bty := xaAirVOpType(baseOp, valtbl)
		oty := xaAirVOpType(offOp, valtbl)
		e1 := func() any { if (ndsts == 1) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " requires 1 dst")) }()
		e2 := func() any { if ((mty == nil) || (d0ty == nil) || alTruthy(xaAirTypeEqP(d0ty, mty))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, alCat(opstr, " dst type mismatches imm-type")) }()
		e3 := func() any {
			if ((!(bty == nil)) &&
				(alTruthy(xaAirVTypeIsP(bty, "val")) || alTruthy(xaAirVTypeIsP(bty, "ptr")))) {
				return e2
			} else {
				return xaAirVPushErr(e2, fnName, blkName, src, alCat(opstr, " base must be val or ptr"))
			}
		}()
		e4 := func() any { if ((!(oty == nil)) && alTruthy(xaAirVTypeIsP(oty, "i64"))) { return e3 }; return xaAirVPushErr(e3, fnName, blkName, src, alCat(opstr, " offset must be i64")) }()
		if alEqual(opstr, "l.load.imm") {
			if (alEq(xaAirVOpTag(baseOp), alSym("var")) &&
				alTruthy(xaAirVValImmutableP(xaAirVOpArg1(baseOp), valtbl, blocks))) {
				return e4
			} else if alEq(xaAirVOpTag(baseOp), alSym("imm-data")) {
				return e4
			} else {
				return xaAirVPushErr(e4, fnName, blkName, src, "l.load.imm requires immutable or constant base")
			}
		} else {
			return e4
		}
	} else if alEqual(opstr, "l.loadx") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		bty := func() any { if pairp(rem) { return xaAirVOpType(alHead(rem), valtbl) }; return nil }()
		ity := func() any { if (pairp(rem) && pairp(alTail(rem))) { return xaAirVOpType(nth(1, rem), valtbl) }; return nil }()
		e1 := func() any { if (ndsts == 1) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.loadx requires 1 dst") }()
		e2 := func() any { if ((mty == nil) || (d0ty == nil) || alTruthy(xaAirTypeEqP(d0ty, mty))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.loadx dst type mismatches imm-type") }()
		e3 := func() any {
			if ((!(bty == nil)) &&
				(alTruthy(xaAirVTypeIsP(bty, "val")) || alTruthy(xaAirVTypeIsP(bty, "ptr")))) {
				return e2
			} else {
				return xaAirVPushErr(e2, fnName, blkName, src, "l.loadx base must be val or ptr")
			}
		}()
		if ((!(ity == nil)) && alTruthy(xaAirVTypeIsP(ity, "i64"))) {
			return e3
		} else {
			return xaAirVPushErr(e3, fnName, blkName, src, "l.loadx index must be i64")
		}
	} else if (alEqual(opstr, "l.store") || alEqual(opstr, "l.store.rel") || alEqual(opstr, "l.store.sc")) {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		bty := func() any { if pairp(rem) { return xaAirVOpType(alHead(rem), valtbl) }; return nil }()
		oty := func() any { if (pairp(rem) && pairp(alTail(rem))) { return xaAirVOpType(nth(1, rem), valtbl) }; return nil }()
		vop := func() any { if (pairp(rem) && pairp(alTail(alTail(rem)))) { return nth(2, rem) }; return nil }()
		vty := xaAirVOpType(vop, valtbl)
		e1 := func() any { if (ndsts == 0) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " cannot have dsts")) }()
		e2 := func() any {
			if ((!(bty == nil)) &&
				(alTruthy(xaAirVTypeIsP(bty, "val")) || alTruthy(xaAirVTypeIsP(bty, "ptr")))) {
				return e1
			} else {
				return xaAirVPushErr(e1, fnName, blkName, src, alCat(opstr, " base must be val or ptr"))
			}
		}()
		e3 := func() any { if ((!(oty == nil)) && alTruthy(xaAirVTypeIsP(oty, "i64"))) { return e2 }; return xaAirVPushErr(e2, fnName, blkName, src, alCat(opstr, " offset must be i64")) }()
		e4 := func() any { if ((!(vty == nil)) && ((mty == nil) || alTruthy(xaAirTypeEqP(vty, mty)))) { return e3 }; return xaAirVPushErr(e3, fnName, blkName, src, alCat(opstr, " stored value mismatches imm-type")) }()
		if (alTruthy(xaAirVTypeIsP(mty, "val")) && (!(alTruthy(xaAirVOpIsValP(vop, valtbl, dataMap))))) {
			return xaAirVPushErr(e4, fnName, blkName, src, alCat(opstr, " val store requires tagged val operand"))
		} else {
			return e4
		}
	} else if alEqual(opstr, "l.storex") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		bty := func() any { if pairp(rem) { return xaAirVOpType(alHead(rem), valtbl) }; return nil }()
		ity := func() any { if (pairp(rem) && pairp(alTail(rem))) { return xaAirVOpType(nth(1, rem), valtbl) }; return nil }()
		vop := func() any { if pairp(rem) { return alHead(reverse(rem)) }; return nil }()
		vty := xaAirVOpType(vop, valtbl)
		e1 := func() any { if (ndsts == 0) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.storex cannot have dsts") }()
		e2 := func() any {
			if ((!(bty == nil)) &&
				(alTruthy(xaAirVTypeIsP(bty, "val")) || alTruthy(xaAirVTypeIsP(bty, "ptr")))) {
				return e1
			} else {
				return xaAirVPushErr(e1, fnName, blkName, src, "l.storex base must be val or ptr")
			}
		}()
		e3 := func() any { if ((!(ity == nil)) && alTruthy(xaAirVTypeIsP(ity, "i64"))) { return e2 }; return xaAirVPushErr(e2, fnName, blkName, src, "l.storex index must be i64") }()
		e4 := func() any { if ((!(vty == nil)) && ((mty == nil) || alTruthy(xaAirTypeEqP(vty, mty)))) { return e3 }; return xaAirVPushErr(e3, fnName, blkName, src, "l.storex stored value mismatches imm-type") }()
		if (alTruthy(xaAirVTypeIsP(mty, "val")) && (!(alTruthy(xaAirVOpIsValP(vop, valtbl, dataMap))))) {
			return xaAirVPushErr(e4, fnName, blkName, src, "l.storex val store requires tagged val operand")
		} else {
			return e4
		}
	} else if alEqual(opstr, "l.store.wb") {
		mops := xaAirVMemOperands(args)
		mty := nth(0, mops)
		baseOp := nth(1, mops)
		offOp := nth(2, mops)
		valOp := nth(3, mops)
		bty := xaAirVOpType(baseOp, valtbl)
		oty := xaAirVOpType(offOp, valtbl)
		e1 := func() any { if (ndsts == 0) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.store.wb cannot have dsts") }()
		e2 := func() any { if ((mty == nil) || alTruthy(xaAirVTypeIsP(mty, "val"))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.store.wb imm-type must be val") }()
		e3 := func() any {
			if ((!(bty == nil)) &&
				(alTruthy(xaAirVTypeIsP(bty, "val")) || alTruthy(xaAirVTypeIsP(bty, "ptr")))) {
				return e2
			} else {
				return xaAirVPushErr(e2, fnName, blkName, src, "l.store.wb base must be val or ptr")
			}
		}()
		e4 := func() any { if ((!(oty == nil)) && alTruthy(xaAirVTypeIsP(oty, "i64"))) { return e3 }; return xaAirVPushErr(e3, fnName, blkName, src, "l.store.wb offset must be i64") }()
		e5 := func() any { if alTruthy(xaAirVOpIsValP(valOp, valtbl, dataMap)) { return e4 }; return xaAirVPushErr(e4, fnName, blkName, src, "l.store.wb value must have tagged val type") }()
		if (alEq(xaAirVOpTag(baseOp), alSym("imm-data")) ||
			(alEq(xaAirVOpTag(baseOp), alSym("var")) &&
				alTruthy(xaAirVValImmutableP(xaAirVOpArg1(baseOp), valtbl, blocks)))) {
			return xaAirVPushErr(e5, fnName, blkName, src, "l.store.wb illegal on immutable or constant base")
		} else {
			return e5
		}
	} else if alEqual(opstr, "l.bitcast") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		srcOp := func() any { if alTruthy(hasTy) { return func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }() }; return alHead(args) }()
		sty := xaAirVOpType(srcOp, valtbl)
		e1 := func() any { if (ndsts == 1) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.bitcast requires 1 dst") }()
		e2 := func() any { if ((mty == nil) || (d0ty == nil) || alTruthy(xaAirTypeEqP(d0ty, mty))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.bitcast dst type mismatches imm-type") }()
		badD := alOr(
			(d0ty == nil),
			func() any {
				return alOr(
					xaAirVTypeIsP(d0ty, "val"),
					func() any {
						return alOr(
							xaAirVTypeIsP(d0ty, "ptr"),
							func() any {
								return alOr(xaAirVTypeIsP(d0ty, "b1"), func() any { return xaAirVVecTypeP(d0ty) })
							},
						)
					},
				)
			},
		)
		badS := alOr(
			(sty == nil),
			func() any {
				return alOr(
					xaAirVTypeIsP(sty, "val"),
					func() any {
						return alOr(
							xaAirVTypeIsP(sty, "ptr"),
							func() any {
								return alOr(xaAirVTypeIsP(sty, "b1"), func() any { return xaAirVVecTypeP(sty) })
							},
						)
					},
				)
			},
		)
		if (alTruthy(badD) || alTruthy(badS) || (!(xaAirTypeBytes(d0ty) == xaAirTypeBytes(sty)))) {
			return xaAirVPushErr(
				e2,
				fnName,
				blkName,
				src,
				xaCat4("Illegal l.bitcast between ", formatSexp(sty), " and ", formatSexp(d0ty)),
			)
		} else {
			return e2
		}
	} else if alEqual(opstr, "l.val.bits") {
		vty := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "i64"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.val.bits must produce 1 i64 dst") }()
		if ((!(vty == nil)) && alTruthy(xaAirVTypeIsP(vty, "val"))) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "l.val.bits arg0 must have type val")
		}
	} else if alEqual(opstr, "l.fix.word") {
		wty := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "val"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.fix.word must produce 1 val dst") }()
		if ((!(wty == nil)) && alTruthy(xaAirVTypeIsP(wty, "i64"))) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "l.fix.word arg0 must have type i64")
		}
	} else if (alEqual(opstr, "l.alloc") || alEqual(opstr, "l.alloc.fill")) {
		nty := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		hty := func() any { if (pairp(args) && pairp(alTail(args))) { return xaAirVOpType(nth(1, args), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "ptr"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must produce 1 ptr dst")) }()
		e2 := func() any { if ((!(nty == nil)) && alTruthy(xaAirVTypeIsP(nty, "i64"))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, alCat(opstr, " size must be i64")) }()
		e3 := func() any { if ((!(hty == nil)) && alTruthy(xaAirVTypeIsP(hty, "i64"))) { return e2 }; return xaAirVPushErr(e2, fnName, blkName, src, alCat(opstr, " header must be i64")) }()
		if alEqual(opstr, "l.alloc.fill") {
			fty := func() any { if (pairp(args) && pairp(alTail(alTail(args)))) { return xaAirVOpType(nth(2, args), valtbl) }; return nil }()
			if ((fty == nil) || alTruthy(xaAirVVecTypeP(fty)) || alTruthy(xaAirVTypeIsP(fty, "ptr"))) {
				return xaAirVPushErr(
					e3,
					fnName,
					blkName,
					src,
					"l.alloc.fill fill operand must be a non-ptr scalar or val",
				)
			} else {
				return e3
			}
		} else {
			return e3
		}
	} else if alEqual(opstr, "l.tag") {
		pty := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		tOp := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "val"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.tag must produce 1 val dst") }()
		e2 := func() any { if ((!(pty == nil)) && alTruthy(xaAirVTypeIsP(pty, "ptr"))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.tag arg0 must have type ptr") }()
		if alEq(xaAirVOpTag(tOp), alSym("imm-i")) {
			tg := xaAirVOpArg1(tOp)
			if ((tg >= 1) && (tg <= 6)) {
				return e2
			} else {
				return xaAirVPushErr(
					e2,
					fnName,
					blkName,
					src,
					alCat("l.tag immediate tag must be in 1..6, got ", alStr(tg)),
				)
			}
		} else {
			return xaAirVPushErr(e2, fnName, blkName, src, "l.tag arg1 must be imm-i in 1..6")
		}
	} else if alEqual(opstr, "l.addr") {
		vty := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "ptr"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.addr must produce 1 ptr dst") }()
		if ((!(vty == nil)) && alTruthy(xaAirVTypeIsP(vty, "val"))) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "l.addr arg0 must have type val")
		}
	} else if (alEqual(opstr, "l.add") ||
		alEqual(opstr, "l.sub") ||
		alEqual(opstr, "l.mul") ||
		alEqual(opstr, "l.and") ||
		alEqual(opstr, "l.or") ||
		alEqual(opstr, "l.xor") ||
		alEqual(opstr, "l.shl") ||
		alEqual(opstr, "l.shr") ||
		alEqual(opstr, "l.sar") ||
		alEqual(opstr, "l.sdiv") ||
		alEqual(opstr, "l.udiv") ||
		alEqual(opstr, "l.srem") ||
		alEqual(opstr, "l.urem") ||
		alEqual(opstr, "l.mulh") ||
		alEqual(opstr, "l.umulh") ||
		alEqual(opstr, "l.not") ||
		alEqual(opstr, "l.neg") ||
		alEqual(opstr, "l.popcnt") ||
		alEqual(opstr, "l.clz") ||
		alEqual(opstr, "l.ctz") ||
		alEqual(opstr, "l.bswap") ||
		alEqual(opstr, "l.rotr32")) {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVRawIntTypeP(d0ty))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must produce 1 raw integer dst")) }()
		return xaAirVCheckAllArgsRawInt(args, valtbl, fnName, blkName, src, opstr, e1)
	} else if (alEqual(opstr, "l.zext") || alEqual(opstr, "l.sext") || alEqual(opstr, "l.trunc")) {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		srcOp := func() any { if alTruthy(hasTy) { return func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }() }; return alHead(args) }()
		sty := xaAirVOpType(srcOp, valtbl)
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVRawIntTypeP(d0ty))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must produce 1 raw integer dst")) }()
		e2 := func() any { if ((mty == nil) || (d0ty == nil) || alTruthy(xaAirTypeEqP(d0ty, mty))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, alCat(opstr, " dst type mismatches imm-type")) }()
		if ((!(sty == nil)) &&
			(alTruthy(xaAirVRawIntTypeP(sty)) ||
				(alEqual(opstr, "l.zext") && alTruthy(xaAirVTypeIsP(sty, "b1"))))) {
			return e2
		} else {
			return xaAirVPushErr(e2, fnName, blkName, src, alCat(opstr, " invalid source type ", formatSexp(sty)))
		}
	} else if (alEqual(opstr, "l.add.ovf") ||
		alEqual(opstr, "l.sub.ovf") ||
		alEqual(opstr, "l.mul.ovf") ||
		alEqual(opstr, "l.add.c") ||
		alEqual(opstr, "l.sub.c")) {
		e1 := func() any {
			if ((ndsts == 2) &&
				alTruthy(xaAirVTypeIsP(xaAirVDstType(nth(0, dsts)), "i64")) &&
				alTruthy(xaAirVTypeIsP(xaAirVDstType(nth(1, dsts)), "b1"))) {
				return errs
			} else {
				return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must have dsts (i64 b1)"))
			}
		}()
		return xaAirVCheckAllArgsType(args, "i64", valtbl, fnName, blkName, src, opstr, e1)
	} else if (alEqual(opstr, "l.eq") ||
		alEqual(opstr, "l.ne") ||
		alEqual(opstr, "l.lt") ||
		alEqual(opstr, "l.le") ||
		alEqual(opstr, "l.gt") ||
		alEqual(opstr, "l.ge") ||
		alEqual(opstr, "l.ult") ||
		alEqual(opstr, "l.ule") ||
		alEqual(opstr, "l.ugt") ||
		alEqual(opstr, "l.uge")) {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "b1"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must produce 1 b1 dst")) }()
		return xaAirVCheckAllArgsIntOrPtr(args, valtbl, fnName, blkName, src, opstr, e1)
	} else if alEqual(opstr, "l.fcmp") {
		rem := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) { return alTail(args) }; return args }()
		a0ty := func() any { if pairp(rem) { return xaAirVOpType(nth(0, rem), valtbl) }; return nil }()
		a1ty := func() any { if (pairp(rem) && pairp(alTail(rem))) { return xaAirVOpType(nth(1, rem), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "b1"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.fcmp must produce 1 b1 dst") }()
		if (alTruthy(xaAirVFloatTypeP(a0ty)) &&
			alTruthy(xaAirVFloatTypeP(a1ty)) &&
			alTruthy(xaAirTypeEqP(a0ty, a1ty))) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "l.fcmp expects matching float operands")
		}
	} else if alEqual(opstr, "l.select") {
		cty := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		t1 := func() any { if (pairp(args) && pairp(alTail(args))) { return xaAirVOpType(nth(1, args), valtbl) }; return nil }()
		t2 := func() any { if (pairp(args) && pairp(alTail(alTail(args)))) { return xaAirVOpType(nth(2, args), valtbl) }; return nil }()
		e1 := func() any { if (ndsts == 1) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.select requires 1 dst") }()
		e2 := func() any { if ((!(cty == nil)) && alTruthy(xaAirVTypeIsP(cty, "b1"))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.select cond must be b1") }()
		if ((!(d0ty == nil)) &&
			(!(t1 == nil)) &&
			(!(t2 == nil)) &&
			alTruthy(xaAirTypeEqP(d0ty, t1)) &&
			alTruthy(xaAirTypeEqP(d0ty, t2))) {
			return e2
		} else {
			return xaAirVPushErr(e2, fnName, blkName, src, "l.select arm types must match dst type")
		}
	} else if (alEqual(opstr, "l.fadd") ||
		alEqual(opstr, "l.fsub") ||
		alEqual(opstr, "l.fmul") ||
		alEqual(opstr, "l.fdiv") ||
		alEqual(opstr, "l.fsqrt") ||
		alEqual(opstr, "l.fma")) {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVFloatTypeP(d0ty))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must produce 1 float dst")) }()
		return xaAirVCheckAllArgsType(args, d0ty, valtbl, fnName, blkName, src, opstr, e1)
	} else if alEqual(opstr, "l.cvt.i64.f64") {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "i64"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.cvt.i64.f64 must produce i64") }()
		return xaAirVCheckAllArgsType(args, "f64", valtbl, fnName, blkName, src, opstr, e1)
	} else if alEqual(opstr, "l.cvt.f64.i64") {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "f64"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.cvt.f64.i64 must produce f64") }()
		return xaAirVCheckAllArgsType(args, "i64", valtbl, fnName, blkName, src, opstr, e1)
	} else if alEqual(opstr, "l.cvt.f32.f64") {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "f32"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.cvt.f32.f64 must produce f32") }()
		return xaAirVCheckAllArgsType(args, "f64", valtbl, fnName, blkName, src, opstr, e1)
	} else if alEqual(opstr, "l.cvt.f64.f32") {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "f64"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.cvt.f64.f32 must produce f64") }()
		return xaAirVCheckAllArgsType(args, "f32", valtbl, fnName, blkName, src, opstr, e1)
	} else if alEqual(opstr, "l.cas") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		bty := func() any { if pairp(rem) { return xaAirVOpType(nth(0, rem), valtbl) }; return nil }()
		oty := func() any { if (pairp(rem) && pairp(alTail(rem))) { return xaAirVOpType(nth(1, rem), valtbl) }; return nil }()
		oldty := func() any { if (pairp(rem) && pairp(alTail(alTail(rem)))) { return xaAirVOpType(nth(2, rem), valtbl) }; return nil }()
		newty := func() any { if (pairp(rem) && pairp(alTail(alTail(alTail(rem))))) { return xaAirVOpType(nth(3, rem), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) || (ndsts == 2)) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.cas must have 1 or 2 dsts") }()
		e2 := func() any {
			if ((!(bty == nil)) &&
				(alTruthy(xaAirVTypeIsP(bty, "val")) || alTruthy(xaAirVTypeIsP(bty, "ptr")))) {
				return e1
			} else {
				return xaAirVPushErr(e1, fnName, blkName, src, "l.cas base must be val or ptr")
			}
		}()
		e3 := func() any { if ((!(oty == nil)) && alTruthy(xaAirVTypeIsP(oty, "i64"))) { return e2 }; return xaAirVPushErr(e2, fnName, blkName, src, "l.cas offset must be i64") }()
		if ((!(mty == nil)) &&
			(!(oldty == nil)) &&
			(!(newty == nil)) &&
			alTruthy(xaAirTypeEqP(oldty, mty)) &&
			alTruthy(xaAirTypeEqP(newty, mty))) {
			return e3
		} else {
			return xaAirVPushErr(e3, fnName, blkName, src, "l.cas old/new types must match imm-type")
		}
	} else if (alEqual(opstr, "l.xchg") || alEqual(opstr, "l.xadd")) {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		bty := func() any { if pairp(rem) { return xaAirVOpType(nth(0, rem), valtbl) }; return nil }()
		oty := func() any { if (pairp(rem) && pairp(alTail(rem))) { return xaAirVOpType(nth(1, rem), valtbl) }; return nil }()
		vty := func() any { if (pairp(rem) && pairp(alTail(alTail(rem)))) { return xaAirVOpType(nth(2, rem), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && ((mty == nil) || alTruthy(xaAirTypeEqP(d0ty, mty)))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " dst must match imm-type")) }()
		e2 := func() any {
			if ((!(bty == nil)) &&
				(alTruthy(xaAirVTypeIsP(bty, "val")) || alTruthy(xaAirVTypeIsP(bty, "ptr")))) {
				return e1
			} else {
				return xaAirVPushErr(e1, fnName, blkName, src, alCat(opstr, " base must be val or ptr"))
			}
		}()
		e3 := func() any { if ((!(oty == nil)) && alTruthy(xaAirVTypeIsP(oty, "i64"))) { return e2 }; return xaAirVPushErr(e2, fnName, blkName, src, alCat(opstr, " offset must be i64")) }()
		if ((!(vty == nil)) && ((mty == nil) || alTruthy(xaAirTypeEqP(vty, mty)))) {
			return e3
		} else {
			return xaAirVPushErr(e3, fnName, blkName, src, alCat(opstr, " value must match imm-type"))
		}
	} else if alEqual(opstr, "h.refine") {
		a0 := func() any { if pairp(args) { return nth(0, args) }; return nil }()
		a1 := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
		a0ty := xaAirVOpType(a0, valtbl)
		e1 := func() any { if ((ndsts == 1) && (!(a0ty == nil)) && alTruthy(xaAirTypeEqP(d0ty, a0ty))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "h.refine dst type must match input type") }()
		if (alEq(xaAirVOpTag(a1), alSym("imm-fact")) && alTruthy(xaAirFactDynP(xaAirVOpArg1(a1)))) {
			return e1
		} else {
			return xaAirVPushErr(
				e1,
				fnName,
				blkName,
				src,
				"h.refine fact must be dynamically checkable (unique/young/immutable/noescape forbidden)",
			)
		}
	} else if alEqual(opstr, "h.f64.unbox") {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "f64"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "h.f64.unbox must produce f64") }()
		return xaAirVCheckAllArgsType(args, "val", valtbl, fnName, blkName, src, opstr, e1)
	} else if alEqual(opstr, "h.f64.box") {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "val"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "h.f64.box must produce val") }()
		return xaAirVCheckAllArgsType(args, "f64", valtbl, fnName, blkName, src, opstr, e1)
	} else if (alEqual(opstr, "h.is") ||
		alEqual(opstr, "h.null?") ||
		alEqual(opstr, "h.fx.eq") ||
		alEqual(opstr, "h.fx.lt") ||
		alEqual(opstr, "h.fx.le") ||
		alEqual(opstr, "h.fx.gt") ||
		alEqual(opstr, "h.fx.ge") ||
		alEqual(opstr, "h.num.eq") ||
		alEqual(opstr, "h.lt") ||
		alEqual(opstr, "h.le") ||
		alEqual(opstr, "h.gt") ||
		alEqual(opstr, "h.ge") ||
		alEqual(opstr, "h.eq") ||
		alEqual(opstr, "h.ne") ||
		alEqual(opstr, "h.equal")) {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "b1"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must produce b1")) }()
		vargs := func() any { if (alEqual(opstr, "h.is") && pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-kind"))) { return alTail(args) }; return args }()
		return xaAirVCheckAllArgsType(vargs, "val", valtbl, fnName, blkName, src, opstr, e1)
	} else if alEqual(opstr, "h.const") {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "val"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "h.const must produce 1 val dst") }()
		a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
		if ((privP == nil) && alEq(xaAirVOpTag(a0), alSym("imm-data"))) {
			dk := xaSbGetVal(xaAirVOpArg1(a0), dataMap)
			if (alTruthy(xaAirVDataKindValP(dk)) || alEqual(dk, "f64")) {
				return e1
			} else {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					alCat("h.const cannot load non-val data kind ", alStr(dk)),
				)
			}
		} else {
			return e1
		}
	} else if (alEqual(opstr, "h.check") ||
		alEqual(opstr, "h.add") ||
		alEqual(opstr, "h.sub") ||
		alEqual(opstr, "h.mul") ||
		alEqual(opstr, "h.div") ||
		alEqual(opstr, "h.mod") ||
		alEqual(opstr, "h.fx.add") ||
		alEqual(opstr, "h.fx.sub") ||
		alEqual(opstr, "h.fx.mul") ||
		alEqual(opstr, "h.fx.div") ||
		alEqual(opstr, "h.fx.mod") ||
		alEqual(opstr, "h.fx.and") ||
		alEqual(opstr, "h.fx.or") ||
		alEqual(opstr, "h.fx.xor") ||
		alEqual(opstr, "h.fx.shl") ||
		alEqual(opstr, "h.fx.shr") ||
		alEqual(opstr, "h.cons") ||
		alEqual(opstr, "h.car") ||
		alEqual(opstr, "h.cdr") ||
		alEqual(opstr, "h.vec.new") ||
		alEqual(opstr, "h.vec.len") ||
		alEqual(opstr, "h.str.len") ||
		alEqual(opstr, "h.str.cat") ||
		alEqual(opstr, "h.map.get") ||
		alEqual(opstr, "h.map.put") ||
		alEqual(opstr, "h.map.put.reuse") ||
		alEqual(opstr, "h.rev.reuse")) {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "val"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must produce 1 val dst")) }()
		vargs := func() any { if (alEqual(opstr, "h.check") && pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-kind"))) { return alTail(args) }; return args }()
		return xaAirVCheckAllArgsType(vargs, "val", valtbl, fnName, blkName, src, opstr, e1)
	} else if (alEqual(opstr, "h.vec.ref") ||
		alEqual(opstr, "h.vec.set") ||
		alEqual(opstr, "h.vec.set.reuse") ||
		alEqual(opstr, "h.str.byte")) {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "val"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must produce 1 val dst")) }()
		a0ty := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		a1ty := func() any { if (pairp(args) && pairp(alTail(args))) { return xaAirVOpType(nth(1, args), valtbl) }; return nil }()
		e2 := func() any { if ((!(a0ty == nil)) && alTruthy(xaAirVTypeIsP(a0ty, "val"))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, alCat(opstr, " arg0 must be val")) }()
		e3 := func() any {
			if ((!(a1ty == nil)) &&
				(alTruthy(xaAirVTypeIsP(a1ty, "val")) || alTruthy(xaAirVTypeIsP(a1ty, "i64")))) {
				return e2
			} else {
				return xaAirVPushErr(e2, fnName, blkName, src, alCat(opstr, " index must be val or i64"))
			}
		}()
		if (alEqual(opstr, "h.vec.set") || alEqual(opstr, "h.vec.set.reuse")) {
			a2ty := func() any { if (pairp(args) && pairp(alTail(alTail(args)))) { return xaAirVOpType(nth(2, args), valtbl) }; return nil }()
			if ((!(a2ty == nil)) && alTruthy(xaAirVTypeIsP(a2ty, "val"))) {
				return e3
			} else {
				return xaAirVPushErr(e3, fnName, blkName, src, alCat(opstr, " elem must be val"))
			}
		} else {
			return e3
		}
	} else if alEqual(opstr, "h.arena.exit") {
		e1 := func() any { if (ndsts == xaListLen(args)) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "h.arena.exit dst count must equal arg count") }()
		return xaAirVCheckAllArgsType(args, "val", valtbl, fnName, blkName, src, opstr, e1)
	} else if alEqual(opstr, "v.load") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		bty := func() any { if pairp(rem) { return xaAirVOpType(nth(0, rem), valtbl) }; return nil }()
		oty := func() any { if (pairp(rem) && pairp(alTail(rem))) { return xaAirVOpType(nth(1, rem), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVVecTypeP(d0ty))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "v.load must produce vec dst") }()
		e2 := func() any { if ((mty == nil) || (d0ty == nil) || alTruthy(xaAirTypeEqP(d0ty, mty))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "v.load dst mismatches imm-type") }()
		e3 := func() any {
			if ((!(bty == nil)) &&
				(alTruthy(xaAirVTypeIsP(bty, "val")) || alTruthy(xaAirVTypeIsP(bty, "ptr")))) {
				return e2
			} else {
				return xaAirVPushErr(e2, fnName, blkName, src, "v.load base must be val or ptr")
			}
		}()
		if ((!(oty == nil)) && alTruthy(xaAirVTypeIsP(oty, "i64"))) {
			return e3
		} else {
			return xaAirVPushErr(e3, fnName, blkName, src, "v.load offset must be i64")
		}
	} else if alEqual(opstr, "v.store") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		bty := func() any { if pairp(rem) { return xaAirVOpType(nth(0, rem), valtbl) }; return nil }()
		oty := func() any { if (pairp(rem) && pairp(alTail(rem))) { return xaAirVOpType(nth(1, rem), valtbl) }; return nil }()
		vty := func() any { if (pairp(rem) && pairp(alTail(alTail(rem)))) { return xaAirVOpType(nth(2, rem), valtbl) }; return nil }()
		e1 := func() any { if (ndsts == 0) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "v.store cannot have dsts") }()
		e2 := func() any {
			if ((!(bty == nil)) &&
				(alTruthy(xaAirVTypeIsP(bty, "val")) || alTruthy(xaAirVTypeIsP(bty, "ptr")))) {
				return e1
			} else {
				return xaAirVPushErr(e1, fnName, blkName, src, "v.store base must be val or ptr")
			}
		}()
		e3 := func() any { if ((!(oty == nil)) && alTruthy(xaAirVTypeIsP(oty, "i64"))) { return e2 }; return xaAirVPushErr(e2, fnName, blkName, src, "v.store offset must be i64") }()
		if (alTruthy(xaAirVVecTypeP(vty)) && ((mty == nil) || alTruthy(xaAirTypeEqP(vty, mty)))) {
			return e3
		} else {
			return xaAirVPushErr(e3, fnName, blkName, src, "v.store value must be vec matching imm-type")
		}
	} else if (alEqual(opstr, "v.add") ||
		alEqual(opstr, "v.mul") ||
		alEqual(opstr, "v.fma") ||
		alEqual(opstr, "v.cmpeq") ||
		alEqual(opstr, "v.or")) {
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVVecTypeP(d0ty))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must produce vec dst")) }()
		return xaAirVCheckAllArgsType(args, d0ty, valtbl, fnName, blkName, src, opstr, e1)
	} else if alEqual(opstr, "v.broadcast") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }() }; return alHead(args) }()
		sty := xaAirVOpType(srcOp, valtbl)
		ety := func() any { if alTruthy(xaAirVVecTypeP(d0ty)) { return nth(1, d0ty) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVVecTypeP(d0ty))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "v.broadcast must produce vec dst") }()
		if ((!(ety == nil)) &&
			(!(sty == nil)) &&
			(alTruthy(xaAirTypeEqP(sty, ety)) ||
				(alTruthy(xaAirVTypeIsP(sty, "i64")) &&
					(alEqual(ety, "i8") || alEqual(ety, "i16") || alEqual(ety, "i32"))) ||
				(alEqual(ety, "f32") && alEq(xaAirVOpTag(srcOp), alSym("imm-f"))))) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "v.broadcast arg must match vec element type")
		}
	} else if alEqual(opstr, "v.widen") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		srcOp := func() any { if pairp(rem) { return alHead(rem) }; return nil }()
		sty := xaAirVOpType(srcOp, valtbl)
		pairOk := alAnd(
			xaAirVVecTypeP(sty),
			func() any {
				return alAnd(
					xaAirVVecTypeP(d0ty),
					func() any {
						return (((alEqual(nth(1, sty), "f32") && alEqual(nth(1, d0ty), "f64")) ||
								(alEqual(nth(1, sty), "i32") && alEqual(nth(1, d0ty), "i64"))) &&
							(nth(2, sty) >= nth(2, d0ty)))
					},
				)
			},
		)
		e0 := func() any { if (pairp(rem) && (alTail(rem) == nil)) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "v.widen expects exactly 1 vector operand") }()
		e1 := func() any { if (ndsts == 1) { return e0 }; return xaAirVPushErr(e0, fnName, blkName, src, "v.widen must produce one vec dst") }()
		e2 := func() any { if ((mty == nil) || (d0ty == nil) || alTruthy(xaAirTypeEqP(d0ty, mty))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "v.widen dst mismatches imm-type") }()
		if alTruthy(pairOk) {
			return e2
		} else {
			return xaAirVPushErr(
				e2,
				fnName,
				blkName,
				src,
				"v.widen needs (vec f32 M)->(vec f64 N) or (vec i32 M)->(vec i64 N), M >= N",
			)
		}
	} else if alEqual(opstr, "v.extract") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		srcOp := func() any { if pairp(rem) { return alHead(rem) }; return nil }()
		kOp := func() any { if (pairp(rem) && pairp(alTail(rem))) { return nth(1, rem) }; return nil }()
		sty := xaAirVOpType(srcOp, valtbl)
		k := func() any { if ((!(kOp == nil)) && alEq(xaAirVOpTag(kOp), alSym("imm-i"))) { return xaAirVOpArg1(kOp) }; return -1 }()
		e0 := func() any { if (alTruthy(hasTy) && (ndsts == 1) && (!(d0ty == nil)) && alTruthy(xaAirTypeEqP(d0ty, mty))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "v.extract needs one dst of its imm-type") }()
		e1 := func() any { if (pairp(rem) && pairp(alTail(rem)) && (alTail(alTail(rem)) == nil) && (k >= 0)) { return e0 }; return xaAirVPushErr(e0, fnName, blkName, src, "v.extract expects a vector and an immediate index") }()
		if (!alTruthy(xaAirVVecTypeP(sty))) {
			return xaAirVPushErr(e1, fnName, blkName, src, "v.extract arg must be vec")
		} else if alTruthy(xaAirVVecTypeP(d0ty)) {
			if (alEqual(nth(1, d0ty), nth(1, sty)) &&
				(alWrap((nth(2, d0ty) * alWrap((k + 1)))) <= nth(2, sty)) &&
				alTruthy(xaAirVExtractPartBytesOkP(d0ty))) {
				return e1
			} else {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					"v.extract sub-vector out of range, element mismatch, or not 4, 8 or 16 bytes",
				)
			}
		} else if ((!(d0ty == nil)) && alTruthy(xaAirTypeEqP(d0ty, nth(1, sty))) && (k < nth(2, sty))) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "v.extract lane out of range or element mismatch")
		}
	} else if alEqual(opstr, "v.zeroupper") {
		if ((ndsts == 0) && (args == nil)) {
			return errs
		} else {
			return xaAirVPushErr(errs, fnName, blkName, src, "v.zeroupper takes no operands and no dsts")
		}
	} else if alEqual(opstr, "v.movemask") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		srcOp := func() any { if pairp(rem) { return alHead(rem) }; return nil }()
		sty := xaAirVOpType(srcOp, valtbl)
		e0 := func() any { if (pairp(rem) && (alTail(rem) == nil)) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "v.movemask expects exactly 1 vector operand") }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "i64"))) { return e0 }; return xaAirVPushErr(e0, fnName, blkName, src, "v.movemask must produce i64 dst") }()
		e2 := func() any { if ((mty == nil) || (sty == nil) || alTruthy(xaAirTypeEqP(sty, mty))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "v.movemask arg mismatches imm-type") }()
		if alTruthy(xaAirVVecTypeP(sty)) {
			return e2
		} else {
			return xaAirVPushErr(e2, fnName, blkName, src, "v.movemask arg must be vec")
		}
	} else if alEqual(opstr, "v.reduce") {
		hasRop := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")))
		rop := func() any { if alTruthy(hasRop) { return stringDowncase(xaAirVOpArg1(alHead(args))) }; return "add" }()
		rem0 := func() any { if alTruthy(hasRop) { return alTail(args) }; return args }()
		hasTy := (pairp(rem0) && alEq(xaAirVOpTag(alHead(rem0)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(rem0)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(rem0) }; return rem0 }()
		srcOp := func() any { if pairp(rem) { return alHead(rem) }; return nil }()
		sty := xaAirVOpType(srcOp, valtbl)
		e0 := func() any { if (pairp(rem) && (alTail(rem) == nil)) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "v.reduce expects exactly 1 vector operand") }()
		e1 := func() any { if ((mty == nil) || (sty == nil) || alTruthy(xaAirTypeEqP(sty, mty))) { return e0 }; return xaAirVPushErr(e0, fnName, blkName, src, "v.reduce arg mismatches imm-type") }()
		ety := func() any { if alTruthy(xaAirVVecTypeP(sty)) { return nth(1, sty) }; return nil }()
		ropOk := func() any {
			if (alEqual(rop, "add") || alEqual(rop, "mul") || alEqual(rop, "min") || alEqual(rop, "max")) {
				return true
			} else if (alEqual(rop, "and") || alEqual(rop, "or") || alEqual(rop, "xor")) {
				return (!alTruthy(xaAirVFloatTypeP(ety)))
			} else {
				return nil
			}
		}()
		e2 := func() any {
			if ((ety == nil) || alTruthy(ropOk)) {
				return e1
			} else {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					xaCat4("v.reduce invalid reduction op ", rop, " for element type ", alStr(ety)),
				)
			}
		}()
		if ((ndsts == 1) && alTruthy(xaAirVVecTypeP(sty)) && alTruthy(xaAirTypeEqP(d0ty, ety))) {
			return e2
		} else {
			return xaAirVPushErr(e2, fnName, blkName, src, "v.reduce dst must match vec element type")
		}
	} else if alEqual(opstr, "l.clo.self") {
		if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "val"))) {
			return errs
		} else {
			return xaAirVPushErr(errs, fnName, blkName, src, "l.clo.self must produce 1 val dst")
		}
	} else if alEqual(opstr, "l.ptr.to.i64") {
		pty := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "i64"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.ptr.to.i64 must produce 1 i64 dst") }()
		if ((!(pty == nil)) && alTruthy(xaAirVTypeIsP(pty, "ptr"))) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "l.ptr.to.i64 arg0 must have type ptr")
		}
	} else if alEqual(opstr, "l.i64.to.ptr") {
		ity := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "ptr"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.i64.to.ptr must produce 1 ptr dst") }()
		if ((!(ity == nil)) && alTruthy(xaAirVTypeIsP(ity, "i64"))) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "l.i64.to.ptr arg0 must have type i64")
		}
	} else if alEqual(opstr, "l.ptr.add") {
		pty := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		ity := func() any { if (pairp(args) && pairp(alTail(args))) { return xaAirVOpType(nth(1, args), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "ptr"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.ptr.add must produce 1 ptr dst") }()
		e2 := func() any { if ((!(pty == nil)) && alTruthy(xaAirVTypeIsP(pty, "ptr"))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.ptr.add arg0 must have type ptr") }()
		if ((!(ity == nil)) && alTruthy(xaAirVTypeIsP(ity, "i64"))) {
			return e2
		} else {
			return xaAirVPushErr(e2, fnName, blkName, src, "l.ptr.add arg1 must have type i64")
		}
	} else if alEqual(opstr, "l.val.from.i64") {
		wty := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "val"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.val.from.i64 must produce 1 val dst") }()
		if ((!(wty == nil)) && alTruthy(xaAirVTypeIsP(wty, "i64"))) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "l.val.from.i64 arg0 must have type i64")
		}
	} else if (alEqual(opstr, "l.hp.get") || alEqual(opstr, "l.hl.get") || alEqual(opstr, "l.fp.get")) {
		if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "i64"))) {
			return errs
		} else {
			return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " must produce 1 i64 dst"))
		}
	} else if (alEqual(opstr, "l.hp.set") || alEqual(opstr, "l.hl.set")) {
		ity := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		e1 := func() any { if (ndsts == 0) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " cannot have dsts")) }()
		if ((!(ity == nil)) && alTruthy(xaAirVTypeIsP(ity, "i64"))) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, alCat(opstr, " arg0 must have type i64"))
		}
	} else if alEqual(opstr, "l.sym.addr") {
		a0 := func() any { if pairp(args) { return nth(0, args) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "i64"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.sym.addr must produce 1 i64 dst") }()
		if alEq(xaAirVOpTag(a0), alSym("imm-sym")) {
			return e1
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "l.sym.addr arg0 must be (sym LABEL)")
		}
	} else if alEqual(opstr, "l.alloca") {
		a0 := func() any { if pairp(args) { return nth(0, args) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "ptr"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.alloca must produce 1 ptr dst") }()
		if alEq(xaAirVOpTag(a0), alSym("imm-i")) {
			n := xaAirVOpArg1(a0)
			if (numberp(n) && (!f64p(n)) && (n >= 1) && (n <= 65536)) {
				return e1
			} else {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					alCat("l.alloca size must be in 1..65536, got ", alStr(n)),
				)
			}
		} else {
			return xaAirVPushErr(e1, fnName, blkName, src, "l.alloca arg0 must be (i N) in 1..65536")
		}
	} else if alEqual(opstr, "l.icache.flush") {
		t0 := func() any { if pairp(args) { return xaAirVOpType(nth(0, args), valtbl) }; return nil }()
		t1 := func() any { if (pairp(args) && pairp(alTail(args))) { return xaAirVOpType(nth(1, args), valtbl) }; return nil }()
		e1 := func() any { if (ndsts == 0) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.icache.flush cannot have dsts") }()
		e2 := func() any { if ((!(t0 == nil)) && alTruthy(xaAirVTypeIsP(t0, "i64"))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.icache.flush arg0 must have type i64") }()
		if ((!(t1 == nil)) && alTruthy(xaAirVTypeIsP(t1, "i64"))) {
			return e2
		} else {
			return xaAirVPushErr(e2, fnName, blkName, src, "l.icache.flush arg1 must have type i64")
		}
	} else if alEqual(opstr, "l.sys") {
		a0 := func() any { if pairp(args) { return nth(0, args) }; return nil }()
		e1 := func() any { if ((ndsts == 1) && alTruthy(xaAirVTypeIsP(d0ty, "i64"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.sys must produce 1 i64 dst") }()
		e2 := func() any {
			if (!(alEq(xaAirVOpTag(a0), alSym("imm-sym")))) {
				return xaAirVPushErr(e1, fnName, blkName, src, "l.sys arg0 must be syscall symbol")
			} else if (!alTruthy(xaAirVKnownSysP(alStr(xaAirVOpArg1(a0))))) {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					alCat("Unknown syscall name in l.sys: ", alStr(xaAirVOpArg1(a0))),
				)
			} else {
				return e1
			}
		}()
		if pairp(args) {
			return xaAirVCheckAllArgsI64OrPtr(alTail(args), valtbl, fnName, blkName, src, opstr, e2)
		} else {
			return e2
		}
	} else if alEqual(opstr, "l.memcpy") {
		dstOp := func() any { if pairp(args) { return nth(0, args) }; return nil }()
		srcOp := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
		dty := xaAirVOpType(dstOp, valtbl)
		sty := xaAirVOpType(srcOp, valtbl)
		nty := func() any { if (pairp(args) && pairp(alTail(alTail(args)))) { return xaAirVOpType(nth(2, args), valtbl) }; return nil }()
		e1 := func() any { if (ndsts == 0) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.memcpy cannot have dsts") }()
		e2 := func() any { if ((!(dty == nil)) && alTruthy(xaAirVTypeIsP(dty, "ptr"))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.memcpy dst must be ptr") }()
		e2b := func() any { if alTruthy(xaAirVOpImmutableP(dstOp, valtbl, blocks)) { return xaAirVPushErr(e2, fnName, blkName, src, "l.memcpy dst cannot be immutable or constant") }; return e2 }()
		e3 := func() any { if ((!(sty == nil)) && alTruthy(xaAirVTypeIsP(sty, "ptr"))) { return e2b }; return xaAirVPushErr(e2b, fnName, blkName, src, "l.memcpy src must be ptr") }()
		if ((!(nty == nil)) && alTruthy(xaAirVTypeIsP(nty, "i64"))) {
			return e3
		} else {
			return xaAirVPushErr(e3, fnName, blkName, src, "l.memcpy size must be i64")
		}
	} else if alEqual(opstr, "l.memset") {
		dstOp := func() any { if pairp(args) { return nth(0, args) }; return nil }()
		dty := xaAirVOpType(dstOp, valtbl)
		bty := func() any { if (pairp(args) && pairp(alTail(args))) { return xaAirVOpType(nth(1, args), valtbl) }; return nil }()
		nty := func() any { if (pairp(args) && pairp(alTail(alTail(args)))) { return xaAirVOpType(nth(2, args), valtbl) }; return nil }()
		e1 := func() any { if (ndsts == 0) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, "l.memset cannot have dsts") }()
		e2 := func() any { if ((!(dty == nil)) && alTruthy(xaAirVTypeIsP(dty, "ptr"))) { return e1 }; return xaAirVPushErr(e1, fnName, blkName, src, "l.memset dst must be ptr") }()
		e2b := func() any { if alTruthy(xaAirVOpImmutableP(dstOp, valtbl, blocks)) { return xaAirVPushErr(e2, fnName, blkName, src, "l.memset dst cannot be immutable or constant") }; return e2 }()
		e3 := func() any { if ((!(bty == nil)) && (alTruthy(xaAirVTypeIsP(bty, "i64")) || alTruthy(xaAirVTypeIsP(bty, "i8")))) { return e2b }; return xaAirVPushErr(e2b, fnName, blkName, src, "l.memset byte must be i64 or i8") }()
		if ((!(nty == nil)) && alTruthy(xaAirVTypeIsP(nty, "i64"))) {
			return e3
		} else {
			return xaAirVPushErr(e3, fnName, blkName, src, "l.memset size must be i64")
		}
	} else if alTruthy(xaAirVAnyCallOpP(opstr)) {
		if (alEqual(opstr, "call.ext") || alEqual(opstr, "call.ext.raw")) {
			return xaAirVCheckInstTypesCallExtHook(opstr, args, dsts, valtbl, fnName, blkName, src, errs)
		} else {
			mvc := xaAirVCountMvDsts(dsts, 0, 0)
			e0 := xaAirVCheckMvCounts(
				alHead(mvc),
				alTail(mvc),
				alCat(opstr, " result"),
				fnName,
				blkName,
				src,
				errs,
			)
			xargs := func() any {
				if alEqual(opstr, "call.rt") {
					if (alEqual(xaAirVCalleeName(args), "rt_b_funcall") && pairp(args) && pairp(alTail(args))) {
						return alTail(alTail(args))
					} else {
						return nil
					}
				} else if pairp(args) {
					return alTail(args)
				} else {
					return nil
				}
			}()
			exqw := func() any { if (xargs == nil) { return 0 }; return xaAirVExtraQwordsOps(xargs, valtbl, 0, 0, 0) }()
			e1 := xaAirVCheckExtraArgs(exqw, opstr, fnName, blkName, src, e0)
			if (alEqual(opstr, "call") || alEqual(opstr, "call.u")) {
				cname := xaAirVCalleeName(args)
				callee := func() any { if (cname == nil) { return nil }; return xaSbGetVal(cname, fnMap) }()
				if (callee == nil) {
					return e1
				} else {
					e2 := xaAirVCheckCallSigArgs(
						alTail(args),
						xaAirFnParams(callee),
						0,
						cname,
						valtbl,
						fnName,
						blkName,
						src,
						opstr,
						e1,
					)
					return xaAirVCheckCallSigRets(dsts, xaAirFnRets(callee), 0, cname, fnName, blkName, src, opstr, e2)
				}
			} else {
				return e1
			}
		}
	} else {
		return errs
	}
}

// Validate that every argument of call.ext/call.ext.raw is a raw machine scalar (never val), and variadic tail args are promoted (i64/ptr/f64).
func xaAirVCheckExtArgs(cargs any, idx any, nfixed any, valtbl any, fnName any, blkName any, src any, opstr any, errs any) any {
	if (cargs == nil) {
		return errs
	} else {
		a := alHead(cargs)
		aty := xaAirVOpType(a, valtbl)
		rawOk := alAnd(
			(!(aty == nil)),
			func() any {
				return alOr(
					xaAirVTypeIsP(aty, "i64"),
					func() any {
						return alOr(
							xaAirVTypeIsP(aty, "ptr"),
							func() any {
								return alOr(xaAirVTypeIsP(aty, "f64"), func() any { return xaAirVTypeIsP(aty, "f32") })
							},
						)
					},
				)
			},
		)
		e1 := func() any {
			if alTruthy(rawOk) {
				return errs
			} else {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat(opstr, " arg must be raw i64/ptr/f64/f32 (never val)"),
				)
			}
		}()
		e2 := func() any {
			if ((nfixed > 0) && (idx >= nfixed) && (!(aty == nil)) && alTruthy(xaAirVTypeIsP(aty, "f32"))) {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					alCat(opstr, " variadic arg must be promoted (i64/ptr/f64, not f32)"),
				)
			} else {
				return e1
			}
		}()
		return xaAirVCheckExtArgs(
			alTail(cargs),
			alWrap((idx + 1)),
			nfixed,
			valtbl,
			fnName,
			blkName,
			src,
			opstr,
			e2,
		)
	}
}

// Validate call.ext / call.ext.raw metadata (sym name, non-negative i nfixed), raw args, and optional single raw return.
func xaAirVCheckExtCall(args any, dsts any, valtbl any, fnName any, blkName any, src any, opstr any, errs any) any {
	a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
	a1 := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
	e0 := func() any { if ((!(a0 == nil)) && alEq(xaAirVOpTag(a0), alSym("imm-sym"))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat(opstr, " arg0 must be (sym C_NAME)")) }()
	nfOk := ((!(a1 == nil)) &&
		alEq(xaAirVOpTag(a1), alSym("imm-i")) &&
		numberp(xaAirVOpArg1(a1)) &&
		(xaAirVOpArg1(a1) >= 0))
	nfixed := func() any { if alTruthy(nfOk) { return xaAirVOpArg1(a1) }; return 0 }()
	e1 := func() any { if alTruthy(nfOk) { return e0 }; return xaAirVPushErr(e0, fnName, blkName, src, alCat(opstr, " arg1 must be non-negative (i nfixed)")) }()
	e2 := func() any {
		if (pairp(dsts) && pairp(alTail(dsts))) {
			return xaAirVPushErr(e1, fnName, blkName, src, alCat(opstr, " supports at most 1 return value"))
		} else if pairp(dsts) {
			rty := xaAirVDstType(alHead(dsts))
			if (alTruthy(xaAirVTypeIsP(rty, "i64")) ||
				alTruthy(xaAirVTypeIsP(rty, "ptr")) ||
				alTruthy(xaAirVTypeIsP(rty, "f64")) ||
				alTruthy(xaAirVTypeIsP(rty, "f32"))) {
				return e1
			} else {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					alCat(opstr, " return must be raw i64/ptr/f64/f32 (never val)"),
				)
			}
		} else {
			return e1
		}
	}()
	cargs := func() any { if (pairp(args) && pairp(alTail(args))) { return alTail(alTail(args)) }; return nil }()
	return xaAirVCheckExtArgs(cargs, 0, nfixed, valtbl, fnName, blkName, src, opstr, e2)
}

// Verifies instruction operand/result types across arithmetic, memory, control, and call operations.
func xaAirVCheckInstTypesCallExtHook(opstr any, args any, dsts any, valtbl any, fnName any, blkName any, src any, errs any) any {
	if (alEqual(opstr, "call.ext") || alEqual(opstr, "call.ext.raw")) {
		return xaAirVCheckExtCall(args, dsts, valtbl, fnName, blkName, src, opstr, errs)
	} else {
		return errs
	}
}

// Verifies ret operand count and types against the function's return signature (honoring var-results).
func xaAirVCheckRetTypes(targs any, rets any, varResults any, idx any, fnName any, blkName any, src any, valtbl any, errs any) any {
	if ((targs == nil) && (alTruthy(varResults) || (rets == nil))) {
		return errs
	} else if ((targs == nil) || (rets == nil)) {
		return xaAirVPushErr(
			errs,
			fnName,
			blkName,
			src,
			"Return operand count does not match function signature",
		)
	} else {
		aty := xaAirVOpType(alHead(targs), valtbl)
		rty := alHead(rets)
		e1 := func() any {
			if ((aty == nil) ||
				(rty == nil) ||
				(!alTruthy(xaAirTypeValidP(rty))) ||
				alTruthy(xaAirTypeEqP(aty, rty))) {
				if ((aty == nil) && (!(alEq(xaAirVOpTag(alHead(targs)), alSym("var"))))) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						xaCat4("Invalid ret operand #", alStr(idx), " for expected type ", formatSexp(rty)),
					)
				} else {
					return errs
				}
			} else {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4(
						"Return type mismatch at #",
						alStr(idx),
						": expected ",
						xaCat3(formatSexp(rty), ", got ", formatSexp(aty)),
					),
				)
			}
		}()
		return xaAirVCheckRetTypes(
			alTail(targs),
			alTail(rets),
			varResults,
			alWrap((idx + 1)),
			fnName,
			blkName,
			src,
			valtbl,
			e1,
		)
	}
}

// Verifies that a trap terminator supplies a recognized AIR runtime trap kind.
func xaAirVCheckTrapTerm(targs any, fnName any, blkName any, src any, errs any) any {
	if (targs == nil) {
		return xaAirVPushErr(errs, fnName, blkName, src, "trap terminator missing kind operand")
	} else {
		a0 := alHead(targs)
		tag := xaAirVOpTag(a0)
		k := func() any {
			if (alEq(tag, alSym("imm-kind")) || alEq(tag, alSym("imm-sym")) || alEq(tag, alSym("imm-str"))) {
				return xaAirVOpArg1(a0)
			} else if (stringp(a0) || symbolp(a0)) {
				return alStr(a0)
			} else {
				return nil
			}
		}()
		if ((k == nil) || (xaAirTrapValidP(k) == nil)) {
			return xaAirVPushErr(errs, fnName, blkName, src, alCat("Invalid trap kind ", formatSexp(a0)))
		} else {
			return errs
		}
	}
}

// Verifies that a switch terminator has unique arm keys and ends with a default blk-ref.
func xaAirVCheckSwitchArms(rest any, seenKeys any, fnName any, blkName any, src any, errs any) any {
	if (rest == nil) {
		return xaAirVPushErr(errs, fnName, blkName, src, "switch missing default blk-ref")
	} else if (alTail(rest) == nil) {
		if alEq(xaAirVOpTag(alHead(rest)), alSym("blk-ref")) {
			return errs
		} else {
			return xaAirVPushErr(errs, fnName, blkName, src, "switch final arg must be default blk-ref")
		}
	} else {
		a := alHead(rest)
		if (!(alEq(xaAirVOpTag(a), alSym("sw-arm")))) {
			return xaAirVPushErr(errs, fnName, blkName, src, "switch arm must be sw-arm")
		} else {
			k := xaAirVOpArg1(a)
			if alTruthy(xaSbHasP(k, seenKeys)) {
				return xaAirVCheckSwitchArms(
					alTail(rest),
					seenKeys,
					fnName,
					blkName,
					src,
					xaAirVPushErr(errs, fnName, blkName, src, alCat("Duplicate switch arm key ", formatSexp(k))),
				)
			} else {
				return xaAirVCheckSwitchArms(alTail(rest), xaSbPut(k, true, seenKeys), fnName, blkName, src, errs)
			}
		}
	}
}

// Computes a feature bitmask (ptr, young, unique) over a parameter list to gate optional verifier passes.
func xaAirVParamsFeatMask(params any, valtbl any, mask any) any {
	if (params == nil) {
		return mask
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		ty := xaAirVParamType(p)
		facts := xaAirVParamFacts(p)
		vty := xaAirVValType(nm, valtbl)
		vfacts := xaAirVValFacts(nm, valtbl)
		b2 := func() any { if (alTruthy(xaAirVTypeIsP(ty, "ptr")) || alTruthy(xaAirVTypeIsP(vty, "ptr"))) { return 2 }; return 0 }()
		b4 := func() any { if (alTruthy(xaAirVHasFactP(facts, "young")) || alTruthy(xaAirVHasFactP(vfacts, "young"))) { return 4 }; return 0 }()
		b16 := func() any { if (alTruthy(xaAirVHasFactP(facts, "unique")) || alTruthy(xaAirVHasFactP(vfacts, "unique"))) { return 16 }; return 0 }()
		return xaAirVParamsFeatMask(alTail(params), valtbl, (mask | ((b2 | b4) | b16)))
	}
}

// Validates block parameters for SSA uniqueness, valid types/facts, valtbl consistency, and entry unique bans.
func xaAirVRegCheckBlkParams(params any, b any, valtbl any, seenDefs any, fmask any, fnName any, blkName any, errs any) any {
	if (params == nil) {
		return []any{seenDefs, errs, fmask}
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		ty := xaAirVParamType(p)
		facts := xaAirVParamFacts(p)
		e0 := func() any { if (!(alTruthy(xaSbHasP(nm, seenDefs)))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, nil, alCat("Duplicate SSA definition of ", alStr(nm))) }()
		ns := func() any { if (!(alTruthy(xaSbHasP(nm, seenDefs)))) { return xaSbPut(nm, []any{ty, b, -1}, seenDefs) }; return seenDefs }()
		e1 := func() any {
			if alTruthy(xaAirTypeValidP(ty)) {
				return e0
			} else {
				return xaAirVPushErr(
					e0,
					fnName,
					blkName,
					nil,
					xaCat4("Invalid block param type on ", alStr(nm), ": ", formatSexp(ty)),
				)
			}
		}()
		e2 := xaAirVCheckFactsList(facts, fnName, blkName, nil, alCat("block param ", alStr(nm)), e1)
		ve := xaAirVValEntry(nm, valtbl)
		e2u := func() any {
			if ((b == 0) &&
				(alTruthy(xaAirVHasFactP(facts, "unique")) ||
					((!(ve == nil)) && alTruthy(xaAirVHasFactP(nth(2, ve), "unique"))))) {
				return xaAirVPushErr(
					e2,
					fnName,
					blkName,
					nil,
					alCat("Entry block param ", alCat(alStr(nm), " cannot carry imported unique fact")),
				)
			} else {
				return e2
			}
		}()
		e3 := func() any {
			if (ve == nil) {
				return xaAirVPushErr(e2u, fnName, blkName, nil, alCat("Block param missing from valtbl: ", alStr(nm)))
			} else if (((!alTruthy(xaAirTypeValidP(ty))) ||
					(!(alTruthy(xaAirTypeValidP(nth(1, ve))))) ||
					alTruthy(xaAirTypeEqP(ty, nth(1, ve)))) &&
				(nth(3, ve) == b) &&
				((nth(4, ve) < 0) || alEqual(alStr(nth(5, ve)), "param"))) {
				return e2u
			} else {
				return xaAirVPushErr(
					e2u,
					fnName,
					blkName,
					nil,
					alCat("valtbl metadata mismatch for block param ", alStr(nm)),
				)
			}
		}()
		b2 := func() any {
			if (alTruthy(xaAirVTypeIsP(ty, "ptr")) ||
				((!(ve == nil)) && alTruthy(xaAirVTypeIsP(nth(1, ve), "ptr")))) {
				return 2
			} else {
				return 0
			}
		}()
		b4 := func() any {
			if (alTruthy(xaAirVHasFactP(facts, "young")) ||
				((!(ve == nil)) && alTruthy(xaAirVHasFactP(nth(2, ve), "young")))) {
				return 4
			} else {
				return 0
			}
		}()
		b16 := func() any {
			if (alTruthy(xaAirVHasFactP(facts, "unique")) ||
				((!(ve == nil)) && alTruthy(xaAirVHasFactP(nth(2, ve), "unique")))) {
				return 16
			} else {
				return 0
			}
		}()
		nmask := (fmask | ((b2 | b4) | b16))
		return xaAirVRegCheckBlkParams(alTail(params), b, valtbl, ns, nmask, fnName, blkName, e3)
	}
}

// Validates instruction destinations for SSA uniqueness, valid types, valtbl consistency, and feature flags.
func xaAirVRegCheckDsts(dsts any, b any, i any, valtbl any, seenDefs any, fmask any, fnName any, blkName any, src any, errs any) any {
	if (dsts == nil) {
		return []any{seenDefs, errs, fmask}
	} else {
		d := alHead(dsts)
		nm := xaAirVDstName(d)
		ty := xaAirVDstType(d)
		e0 := func() any { if (!(alTruthy(xaSbHasP(nm, seenDefs)))) { return errs }; return xaAirVPushErr(errs, fnName, blkName, src, alCat("Duplicate SSA definition of ", alStr(nm))) }()
		ns := func() any { if (!(alTruthy(xaSbHasP(nm, seenDefs)))) { return xaSbPut(nm, []any{ty, b, i}, seenDefs) }; return seenDefs }()
		e1 := func() any {
			if alTruthy(xaAirTypeValidP(ty)) {
				return e0
			} else {
				return xaAirVPushErr(
					e0,
					fnName,
					blkName,
					src,
					xaCat4("Invalid dst type on ", alStr(nm), ": ", formatSexp(ty)),
				)
			}
		}()
		ve := xaAirVValEntry(nm, valtbl)
		e2 := func() any {
			if (ve == nil) {
				return xaAirVPushErr(e1, fnName, blkName, src, alCat("Dst variable missing from valtbl: ", alStr(nm)))
			} else if (((!alTruthy(xaAirTypeValidP(ty))) ||
					(!(alTruthy(xaAirTypeValidP(nth(1, ve))))) ||
					alTruthy(xaAirTypeEqP(ty, nth(1, ve)))) &&
				(nth(3, ve) == b) &&
				(nth(4, ve) == i)) {
				return e1
			} else {
				return xaAirVPushErr(e1, fnName, blkName, src, alCat("valtbl metadata mismatch for dst ", alStr(nm)))
			}
		}()
		b2 := func() any {
			if (alTruthy(xaAirVTypeIsP(ty, "ptr")) ||
				((!(ve == nil)) && alTruthy(xaAirVTypeIsP(nth(1, ve), "ptr")))) {
				return 2
			} else {
				return 0
			}
		}()
		b4 := func() any { if ((!(ve == nil)) && alTruthy(xaAirVHasFactP(nth(2, ve), "young"))) { return 4 }; return 0 }()
		b16 := func() any { if ((!(ve == nil)) && alTruthy(xaAirVHasFactP(nth(2, ve), "unique"))) { return 16 }; return 0 }()
		nmask := (fmask | ((b2 | b4) | b16))
		return xaAirVRegCheckDsts(alTail(dsts), b, i, valtbl, ns, nmask, fnName, blkName, src, e2)
	}
}

// Rejects unique facts attached to destinations of h.const, h.refine, or imm-data operations.
func xaAirVCheckUniqueConstDsts(dsts any, valtbl any, fnName any, blkName any, src any, errs any) any {
	if (dsts == nil) {
		return errs
	} else {
		nm := xaAirVDstName(alHead(dsts))
		facts := xaAirVValFacts(nm, valtbl)
		if alTruthy(xaAirVHasFactP(facts, "unique")) {
			return xaAirVCheckUniqueConstDsts(
				alTail(dsts),
				valtbl,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat("Illegal unique fact on constant/refined value ", alStr(nm)),
				),
			)
		} else {
			return xaAirVCheckUniqueConstDsts(alTail(dsts), valtbl, fnName, blkName, src, errs)
		}
	}
}

// Rejects unique facts attached to destinations of non-allocating instructions.
func xaAirVCheckUniqueNonallocDsts(dsts any, opstr any, valtbl any, fnName any, blkName any, src any, errs any) any {
	if (dsts == nil) {
		return errs
	} else {
		nm := xaAirVDstName(alHead(dsts))
		facts := xaAirVValFacts(nm, valtbl)
		if alTruthy(xaAirVHasFactP(facts, "unique")) {
			return xaAirVCheckUniqueNonallocDsts(
				alTail(dsts),
				opstr,
				valtbl,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4("Illegal unique fact on non-allocating op ", opstr, " value ", alStr(nm)),
				),
			)
		} else {
			return xaAirVCheckUniqueNonallocDsts(alTail(dsts), opstr, valtbl, fnName, blkName, src, errs)
		}
	}
}

// Walks a block's instructions checking op validity, arity, prefix pinning, unique, TC, offsets, atomics, and typing.
func xaAirVCheckInstsStruct(insts any, i any, n any, b any, seenNonRefine any, blocks any, blkidx any, valtbl any, dataMap any, fnMap any, seenDefs any, fmask any, fnName any, blkName any, privP any, errs any) any {
	if (i >= n) {
		return []any{seenDefs, errs, fmask}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		args := xaAirInstArgs(inst)
		dsts := xaAirInstDsts(inst)
		facts := xaAirInstFacts(inst)
		attrs := xaAirInstAttrs(inst)
		src := xaAirInstSrc(inst)
		info := xaAirOpInfo(op)
		nargs := xaListLen(args)
		e1 := func() any {
			if (info == nil) {
				return xaAirVPushErr(errs, fnName, blkName, src, alCat("Unknown instruction op ", opstr))
			} else {
				catstr := alStr(nth(1, info))
				minA := nth(2, info)
				maxA := nth(3, info)
				ea := func() any {
					if alEqual(catstr, "op") {
						return errs
					} else {
						return xaAirVPushErr(
							errs,
							fnName,
							blkName,
							src,
							xaCat4("Expected op category \"op\" for ", opstr, ", got ", catstr),
						)
					}
				}()
				eb := func() any {
					if ((nargs >= minA) && ((maxA == nil) || (maxA < 0) || (nargs <= maxA))) {
						return ea
					} else {
						return xaAirVPushErr(
							ea,
							fnName,
							blkName,
							src,
							xaCat5(
								"Arg count mismatch for ",
								opstr,
								": got ",
								alStr(nargs),
								xaCat5(", expected [", alStr(minA), "..", alStr(maxA), "]"),
							),
						)
					}
				}()
				return eb
			}
		}()
		flags := xaAirVOpFlags(info)
		isRefine := (alEqual(opstr, "h.refine") || (!((flags & 4) == 0)))
		e2 := func() any {
			if (alTruthy(isRefine) && alTruthy(seenNonRefine)) {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					alCat("Pinned op ", opstr, " must appear only in the leading prefix of block"),
				)
			} else {
				return e1
			}
		}()
		nextNonRefine := func() any { if alTruthy(isRefine) { return seenNonRefine }; return true }()
		dres := xaAirVRegCheckDsts(dsts, b, i, valtbl, seenDefs, fmask, fnName, blkName, src, e2)
		ns := nth(0, dres)
		e3 := nth(1, dres)
		fmask1 := nth(2, dres)
		isCatchEnt := ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter"))
		b32 := func() any { if alTruthy(isCatchEnt) { return 32 }; return 0 }()
		b64 := func() any { if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) { return 64 }; return 0 }()
		b1 := func() any { if ((!((flags & 96) == 0)) || alEqual(opstr, "h.arena.enter") || alEqual(opstr, "h.arena.exit")) { return 1 }; return 0 }()
		isPtrOp := (alEqual(opstr, "l.alloc") ||
			alEqual(opstr, "l.alloc.fill") ||
			alEqual(opstr, "l.addr") ||
			alEqual(opstr, "l.tag"))
		b2 := func() any { if alTruthy(isPtrOp) { return 2 }; return 0 }()
		b4 := func() any {
			if (alTruthy(isPtrOp) ||
				alTruthy(xaAirVWbOpP(opstr)) ||
				alTruthy(xaAirVHasFactP(facts, "young")) ||
				(alEqual(opstr, "h.refine") && alTruthy(xaAirVArgsHaveYoungFactP(args)))) {
				return 4
			} else {
				return 0
			}
		}()
		b8 := func() any { if alTruthy(xaAirVConsumingOpP(opstr, flags, attrs)) { return 8 }; return 0 }()
		uniqueFactP := xaAirVHasFactP(facts, "unique")
		b16 := func() any { if alTruthy(uniqueFactP) { return 16 }; return 0 }()
		nmask := (fmask1 | ((b1 | b2) | ((b4 | b8) | (b16 | (b32 | b64)))))
		e4a := func() any { if (facts == nil) { return e3 }; return xaAirVCheckFactsList(facts, fnName, blkName, src, alCat("inst ", opstr), e3) }()
		e4 := func() any {
			if (xaAirVGetAttr(attrs, "ret-guard") == nil) {
				return e4a
			} else {
				return xaAirVPushErr(
					e4a,
					fnName,
					blkName,
					src,
					alCat("ret-guard attribute is only valid on tailcall terminators, not ", opstr),
				)
			}
		}()
		e5 := xaAirVCheckOpList(args, blocks, blkidx, valtbl, dataMap, fnName, blkName, src, isCatchEnt, e4)
		e6 := func() any {
			if (alEqual(opstr, "h.const") ||
				alEqual(opstr, "h.refine") ||
				(alTruthy(xaAirVHasImmDataArgP(args)) &&
					(alEqual(opstr, "l.addr") || alEqual(opstr, "l.tag") || alEqual(opstr, "l.copy")))) {
				ea := xaAirVCheckUniqueConstDsts(dsts, valtbl, fnName, blkName, src, e5)
				if alTruthy(uniqueFactP) {
					return xaAirVPushErr(ea, fnName, blkName, src, alCat("Illegal unique fact on ", opstr))
				} else {
					return ea
				}
			} else if (!(alTruthy(xaAirVUniqueAllocInstP(opstr, args, attrs)))) {
				ea := xaAirVCheckUniqueNonallocDsts(dsts, opstr, valtbl, fnName, blkName, src, e5)
				if alTruthy(uniqueFactP) {
					return xaAirVPushErr(
						ea,
						fnName,
						blkName,
						src,
						alCat("Illegal unique fact on non-allocating op ", opstr),
					)
				} else {
					return ea
				}
			} else {
				return e5
			}
		}()
		__th_1 := func() any {
			if alTruthy(isCatchEnt) {
				if ((nargs == 1) && alEq(xaAirVOpTag(alHead(args)), alSym("blk-ref"))) {
					return e6
				} else {
					return xaAirVPushErr(
						e6,
						fnName,
						blkName,
						src,
						"h.catch.enter requires exactly 1 (blk HANDLER) argument",
					)
				}
			} else {
				return e6
			}
		}()
		__th_2 := xaAirVCheckTcOp(opstr, args, dsts, valtbl, privP, fnName, blkName, src, __th_1)
		__th_3 := xaAirVCheckPtrMem(opstr, args, dsts, valtbl, privP, fnName, blkName, src, __th_2)
		__th_4 := xaAirVCheckConstOffset(opstr, args, valtbl, blocks, fnName, blkName, src, __th_3)
		__th_5 := xaAirVCheckAtomic(opstr, flags, args, attrs, valtbl, blocks, fnName, blkName, src, __th_4)
		__th_6 := xaAirVCheckInstTyping(inst, valtbl, blocks, dataMap, fnMap, privP, fnName, blkName, __th_5)
		return xaAirVCheckInstsStruct(
			insts,
			alWrap((i + 1)),
			n,
			b,
			nextNonRefine,
			blocks,
			blkidx,
			valtbl,
			dataMap,
			fnMap,
			ns,
			nmask,
			fnName,
			blkName,
			privP,
			__th_6,
		)
	}
}

// Returns true when every element of a return/parameter type list is tagged `val`.
func xaAirVAllValTypesP(ts any) any {
	if (ts == nil) {
		return true
	} else if alTruthy(xaAirVTypeIsP(alHead(ts), "val")) {
		return xaAirVAllValTypesP(alTail(ts))
	} else {
		return nil
	}
}

// Validates a tailcall `(attr ret-guard <kind>)` descriptor against the supported runtime guard codes.
func xaAirVRetGuardKindValidP(k any) any {
	return (stringp(k) &&
		(alEqual(k, "any") ||
			alEqual(k, "fix") ||
			alEqual(k, "f64") ||
			alEqual(k, "string") ||
			alEqual(k, "symbol") ||
			alEqual(k, "pair") ||
			alEqual(k, "list") ||
			alEqual(k, "vec") ||
			alEqual(k, "map") ||
			alEqual(k, "closure") ||
			alEqual(k, "slice") ||
			alEqual(k, "strbuf") ||
			alEqual(k, "pid") ||
			alEqual(k, "i64-vec") ||
			alEqual(k, "f64-vec") ||
			alEqual(k, "f32-vec") ||
			alEqual(k, "i32-vec") ||
			alEqual(k, "u8-vec") ||
			alEqual(k, "number") ||
			alEqual(k, "bigint") ||
			alEqual(k, "future") ||
			alEqual(k, "raw-f64-struct") ||
			alEqual(k, "raw-i64-struct")))
}

// Verifies that a `tailcall.rt` target with `(attr ret-guard ...)` returns tagged `val` results.
func xaAirVRtReturnsValP(cname any, fnMap any) any {
	callee := func() any { if (cname == nil) { return nil }; return xaSbGetVal(cname, fnMap) }()
	if (!(callee == nil)) {
		return xaAirVAllValTypesP(xaAirFnRets(callee))
	} else if (!stringp(cname)) {
		return nil
	} else if (alEqual(cname, "rt_call_clo") || alEqual(cname, "rt_call_clo_vec")) {
		return true
	} else if ((alLen(cname) >= 5) && alEqual(alSub(cname, 0, 5), "rt_b_")) {
		return true
	} else {
		return nil
	}
}

// Verifies a block's terminator opcode, arity, operands, ret/catch-ret ABI limits, br/switch/trap, and tailcall sigs.
func xaAirVCheckTermStruct(term any, blocks any, blkidx any, valtbl any, dataMap any, fnMap any, fnRets any, fnName any, blkName any, errs any) any {
	if (term == nil) {
		return xaAirVPushErr(errs, fnName, blkName, nil, "Block is missing a terminator")
	} else {
		op := xaAirTermOp(term)
		opstr := alStr(op)
		args := xaAirTermArgs(term)
		src := xaAirTermSrc(term)
		info := xaAirOpInfo(op)
		nargs := xaListLen(args)
		e1 := func() any {
			if (info == nil) {
				return xaAirVPushErr(errs, fnName, blkName, src, alCat("Unknown terminator op ", opstr))
			} else {
				catstr := alStr(nth(1, info))
				minA := nth(2, info)
				maxA := nth(3, info)
				ea := func() any {
					if alEqual(catstr, "term") {
						return errs
					} else {
						return xaAirVPushErr(
							errs,
							fnName,
							blkName,
							src,
							xaCat4("Expected term category \"term\" for ", opstr, ", got ", catstr),
						)
					}
				}()
				eb := func() any {
					if ((nargs >= minA) && ((maxA == nil) || (maxA < 0) || (nargs <= maxA))) {
						return ea
					} else {
						return xaAirVPushErr(
							ea,
							fnName,
							blkName,
							src,
							xaCat5(
								"Terminator arg count mismatch for ",
								opstr,
								": got ",
								alStr(nargs),
								xaCat5(", expected [", alStr(minA), "..", alStr(maxA), "]"),
							),
						)
					}
				}()
				return eb
			}
		}()
		e2a := xaAirVCheckOpList(args, blocks, blkidx, valtbl, dataMap, fnName, blkName, src, nil, e1)
		e2 := func() any {
			if ((!alTruthy(xaAirVTailcallOpP(opstr))) &&
				(!(xaAirVGetAttr(xaAirTermAttrs(term), "ret-guard") == nil))) {
				return xaAirVPushErr(
					e2a,
					fnName,
					blkName,
					src,
					alCat("ret-guard attribute is only valid on tailcall terminators, not ", opstr),
				)
			} else {
				return e2a
			}
		}()
		e3 := func() any {
			if alEqual(opstr, "ret") {
				mvc := xaAirVCountMvOps(args, valtbl, 0, 0)
				ea := xaAirVCheckMvCounts(alHead(mvc), alTail(mvc), "ret", fnName, blkName, src, e2)
				return xaAirVCheckRetTypes(
					args,
					fnRets,
					xaAirVHasAttrP(xaAirFnAttrs(xaSbGetVal(fnName, fnMap)), "var-results"),
					0,
					fnName,
					blkName,
					src,
					valtbl,
					ea,
				)
			} else if alEqual(opstr, "h.catch-ret") {
				mvc := xaAirVCountMvOps(args, valtbl, 0, 0)
				ea := xaAirVCheckMvCounts(alHead(mvc), 0, "h.catch-ret", fnName, blkName, src, e2)
				if (alTail(mvc) > 0) {
					return xaAirVPushErr(ea, fnName, blkName, src, "h.catch-ret does not support FP/SIMD operands")
				} else {
					return ea
				}
			} else if alEqual(opstr, "jump") {
				if ((nargs == 1) && alEq(xaAirVOpTag(alHead(args)), alSym("blk-ref"))) {
					return e2
				} else {
					return xaAirVPushErr(e2, fnName, blkName, src, "jump requires single blk-ref argument")
				}
			} else if alEqual(opstr, "br") {
				ea := func() any {
					if (nargs == 3) {
						cty := xaAirVOpType(alHead(args), valtbl)
						if ((!(cty == nil)) && alTruthy(xaAirVTypeIsP(cty, "b1"))) {
							return e2
						} else {
							return xaAirVPushErr(
								e2,
								fnName,
								blkName,
								src,
								alCat("br condition must have type b1, got ", formatSexp(cty)),
							)
						}
					} else {
						return e2
					}
				}()
				if ((nargs == 3) &&
					alEq(xaAirVOpTag(nth(1, args)), alSym("blk-ref")) &&
					alEq(xaAirVOpTag(nth(2, args)), alSym("blk-ref"))) {
					return ea
				} else {
					return xaAirVPushErr(ea, fnName, blkName, src, "br requires two blk-ref targets")
				}
			} else if alEqual(opstr, "switch") {
				if pairp(args) {
					sty := xaAirVOpType(alHead(args), valtbl)
					ea := func() any {
						if ((!(sty == nil)) && (alTruthy(xaAirVTypeIsP(sty, "val")) || alTruthy(xaAirVRawIntTypeP(sty)))) {
							return e2
						} else {
							return xaAirVPushErr(
								e2,
								fnName,
								blkName,
								src,
								alCat("switch scrutinee must be val or raw integer, got ", formatSexp(sty)),
							)
						}
					}()
					return xaAirVCheckSwitchArms(alTail(args), map[any]any{}, fnName, blkName, src, ea)
				} else {
					return e2
				}
			} else if alEqual(opstr, "trap") {
				return xaAirVCheckTrapTerm(args, fnName, blkName, src, e2)
			} else if alTruthy(xaAirVTailcallOpP(opstr)) {
				xargs := func() any {
					if alEqual(opstr, "tailcall.rt") {
						if (alEqual(xaAirVCalleeName(args), "rt_b_funcall") && pairp(args) && pairp(alTail(args))) {
							return alTail(alTail(args))
						} else {
							return nil
						}
					} else if pairp(args) {
						return alTail(args)
					} else {
						return nil
					}
				}()
				exqw := func() any { if (xargs == nil) { return 0 }; return xaAirVExtraQwordsOps(xargs, valtbl, 0, 0, 0) }()
				ea0 := xaAirVCheckExtraArgs(exqw, opstr, fnName, blkName, src, e2)
				rgA := xaAirVGetAttr(xaAirTermAttrs(term), "ret-guard")
				ea := func() any {
					if (rgA == nil) {
						return ea0
					} else {
						rk := alTail(rgA)
						curFn := xaSbGetVal(fnName, fnMap)
						vrP := func() any { if (curFn == nil) { return nil }; return xaAirVHasAttrP(xaAirFnAttrs(curFn), "var-results") }()
						if (!alTruthy(xaAirVRetGuardKindValidP(rk))) {
							return xaAirVPushErr(ea0, fnName, blkName, src, alCat("Invalid ret-guard kind on ", opstr))
						} else if (alTruthy(vrP) ||
							(!(pairp(fnRets) && (alTail(fnRets) == nil) && alTruthy(xaAirVTypeIsP(alHead(fnRets), "val"))))) {
							return xaAirVPushErr(
								ea0,
								fnName,
								blkName,
								src,
								alCat(opstr, " ret-guard requires single val return signature"),
							)
						} else {
							return ea0
						}
					}
				}()
				if (alEqual(opstr, "tailcall") || alEqual(opstr, "tailcall.u")) {
					cname := xaAirVCalleeName(args)
					callee := func() any { if (cname == nil) { return nil }; return xaSbGetVal(cname, fnMap) }()
					if (callee == nil) {
						return ea
					} else {
						eb := xaAirVCheckCallSigArgs(
							alTail(args),
							xaAirFnParams(callee),
							0,
							cname,
							valtbl,
							fnName,
							blkName,
							src,
							opstr,
							ea,
						)
						if (!(rgA == nil)) {
							if alTruthy(xaAirVAllValTypesP(xaAirFnRets(callee))) {
								return eb
							} else {
								return xaAirVPushErr(
									eb,
									fnName,
									blkName,
									src,
									xaCat4(opstr, " to ", cname, " ret-guard callee must return val results"),
								)
							}
						} else {
							creTs := xaAirFnRets(callee)
							if (alTruthy(xaAirVAllValTypesP(creTs)) &&
								alTruthy(xaAirVAllValTypesP(fnRets)) &&
								(xaListLen(creTs) <= xaListLen(fnRets))) {
								return eb
							} else {
								return xaAirVCheckTypeListsMatch(creTs, fnRets, 0, cname, fnName, blkName, src, opstr, eb)
							}
						}
					}
				} else if (alEqual(opstr, "tailcall.rt") && (!(rgA == nil))) {
					cname := xaAirVCalleeName(args)
					if alTruthy(xaAirVRtReturnsValP(cname, fnMap)) {
						return ea
					} else {
						return xaAirVPushErr(
							ea,
							fnName,
							blkName,
							src,
							alCat("tailcall.rt ret-guard target must return tagged val: ", alStr(cname)),
						)
					}
				} else {
					return ea
				}
			} else {
				return e2
			}
		}()
		return e3
	}
}

// Iterates over all basic blocks to verify blkidx consistency, block params, instructions, and terminators.
func xaAirVCheckBlksStruct(blocks any, b any, nb any, blkidx any, valtbl any, dataMap any, fnMap any, fnRets any, seenDefs any, fmask any, fnName any, privP any, errs any) any {
	if (b >= nb) {
		return []any{seenDefs, errs, fmask}
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		bid0 := xaSbGetVal(bname, blkidx)
		e1 := func() any { if ((bid0 == nil) || (!(bid0 == b))) { return xaAirVPushErr(errs, fnName, bname, nil, "Block index mismatch in blkidx") }; return errs }()
		pres := xaAirVRegCheckBlkParams(xaAirBlkParams(blk), b, valtbl, seenDefs, fmask, fnName, bname, e1)
		ns1 := nth(0, pres)
		e2 := nth(1, pres)
		fm1 := nth(2, pres)
		ires := xaAirVCheckInstsStruct(
			insts,
			0,
			xaAirVNinsts(insts),
			b,
			nil,
			blocks,
			blkidx,
			valtbl,
			dataMap,
			fnMap,
			ns1,
			fm1,
			fnName,
			bname,
			privP,
			e2,
		)
		ns2 := nth(0, ires)
		fm2 := nth(2, ires)
		__th_1 := ires
		__th_2 := nth(1, __th_1)
		__th_3 := xaAirVCheckTermStruct(
			xaAirBlkTerm(blk),
			blocks,
			blkidx,
			valtbl,
			dataMap,
			fnMap,
			fnRets,
			fnName,
			bname,
			__th_2,
		)
		return xaAirVCheckBlksStruct(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			valtbl,
			dataMap,
			fnMap,
			fnRets,
			ns2,
			fm2,
			fnName,
			privP,
			__th_3,
		)
	}
}

// Extracts outgoing CFG edges (target-bid arg-ops nil) from a terminator's blk-ref and sw-arm arguments.
func xaAirVTermEdgesLoop(args any, blkidx any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		tag := xaAirVOpTag(a)
		if alEq(tag, alSym("blk-ref")) {
			bid := xaSbGetVal(xaAirVOpArg1(a), blkidx)
			if (bid == nil) {
				return xaAirVTermEdgesLoop(alTail(args), blkidx, acc)
			} else {
				return xaAirVTermEdgesLoop(alTail(args), blkidx, alCons([]any{bid, xaAirVOpArg2(a), nil}, acc))
			}
		} else if alEq(tag, alSym("sw-arm")) {
			bref := xaAirVOpArg2(a)
			if alEq(xaAirVOpTag(bref), alSym("blk-ref")) {
				bid := xaSbGetVal(xaAirVOpArg1(bref), blkidx)
				if (bid == nil) {
					return xaAirVTermEdgesLoop(alTail(args), blkidx, acc)
				} else {
					return xaAirVTermEdgesLoop(alTail(args), blkidx, alCons([]any{bid, xaAirVOpArg2(bref), nil}, acc))
				}
			} else {
				return xaAirVTermEdgesLoop(alTail(args), blkidx, acc)
			}
		} else {
			return xaAirVTermEdgesLoop(alTail(args), blkidx, acc)
		}
	}
}

// Extracts exception handler CFG edges (target-bid arg-ops t) from h.catch.enter arguments.
func xaAirVInstHandlerEdgesArgs(args any, blkidx any, acc any) any {
	if (args == nil) {
		return acc
	} else {
		a := alHead(args)
		if alEq(xaAirVOpTag(a), alSym("blk-ref")) {
			bid := xaSbGetVal(xaAirVOpArg1(a), blkidx)
			if (bid == nil) {
				return xaAirVInstHandlerEdgesArgs(alTail(args), blkidx, acc)
			} else {
				return xaAirVInstHandlerEdgesArgs(alTail(args), blkidx, alCons([]any{bid, xaAirVOpArg2(a), true}, acc))
			}
		} else {
			return xaAirVInstHandlerEdgesArgs(alTail(args), blkidx, acc)
		}
	}
}

// Scans for the sole catch-enter opcode, collecting handler CFG edges and target IDs.
func xaAirVCatchEdgesInsts(insts any, i any, n any, blkidx any, acc any, targetsM any) any {
	if (i >= n) {
		return alCons(reverse(acc), targetsM)
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		if alEqual(func() any { if stringp(op) { return op }; return alStr(op) }(), "h.catch.enter") {
			hes := xaAirVInstHandlerEdgesArgs(xaAirInstArgs(inst), blkidx, nil)
			ntm := func() any { if pairp(hes) { return xaSbPut(alHead(alHead(hes)), true, targetsM) }; return targetsM }()
			return xaAirVCatchEdgesInsts(insts, alWrap((i + 1)), n, blkidx, xaRevPrepend(hes, acc), ntm)
		} else {
			return xaAirVCatchEdgesInsts(insts, alWrap((i + 1)), n, blkidx, acc, targetsM)
		}
	}
}

// Projects an edge list to unique successors in first-seen order, without a map for ordinary branches.
func xaAirVEdgesToSuccs(edges any, acc any) any {
	if (edges == nil) {
		return xaAirVDedupInts(reverse(acc))
	} else if ((acc == nil) && (alTail(edges) == nil)) {
		return []any{alHead(alHead(edges))}
	} else if ((acc == nil) && (alTail(alTail(edges)) == nil)) {
		first := alHead(alHead(edges))
		second := alHead(alHead(alTail(edges)))
		if (first == second) {
			return []any{first}
		} else {
			return []any{first, second}
		}
	} else {
		return xaAirVEdgesToSuccs(alTail(edges), alCons(alHead(alHead(edges)), acc))
	}
}

// Records a source block as a predecessor of each target block in the CFG predecessor map.
func xaAirVAddPreds(fromB any, tos any, predsMap any) any {
	if (tos == nil) {
		return predsMap
	} else {
		toB := alHead(tos)
		cur := xaSbGetVal(toB, predsMap)
		return xaAirVAddPreds(fromB, alTail(tos), xaSbPut(toB, alCons(fromB, cur), predsMap))
	}
}

// Records outgoing edges (from-b arg-ops handler-p) into each target block's incoming-edge list.
func xaAirVAddInEdges(fromB any, edges any, inEdgesMap any) any {
	if (edges == nil) {
		return inEdgesMap
	} else {
		ed := alHead(edges)
		toB := alHead(ed)
		argOps := nth(1, ed)
		handlerP := nth(2, ed)
		cur := xaSbGetVal(toB, inEdgesMap)
		return xaAirVAddInEdges(
			fromB,
			alTail(edges),
			xaSbPut(toB, alCons([]any{fromB, argOps, handlerP}, cur), inEdgesMap),
		)
	}
}

// Reverses accumulated predecessor or incoming-edge lists across all blocks to restore block order.
func xaAirVRevMapLists(b any, nb any, m any) any {
	if (b >= nb) {
		return m
	} else {
		xs := xaSbGetVal(b, m)
		if ((xs == nil) || (alTail(xs) == nil)) {
			return xaAirVRevMapLists(alWrap((b + 1)), nb, m)
		} else {
			return xaAirVRevMapLists(alWrap((b + 1)), nb, xaSbPut(b, reverse(xs), m))
		}
	}
}

// Builds the full CFG representation (edges, succs, preds, in-edges, handler-targets) across all blocks.
// A fresh build can prepend from the last block down; incremental callers retain the original accumulation order.
func xaAirVBuildCfgLoop(blocks any, b any, nb any, blkidx any, edgesM any, succsM any, predsM any, inEdgesM any, htargetsM any) any {
	if ((b == 0) &&
		mapp(edgesM) &&
		mapp(succsM) &&
		mapp(predsM) &&
		mapp(inEdgesM) &&
		mapp(htargetsM) &&
		(alLen(edgesM) == 0) &&
		(alLen(succsM) == 0) &&
		(alLen(predsM) == 0) &&
		(alLen(inEdgesM) == 0) &&
		(alLen(htargetsM) == 0)) {
		return xaAirVBuildCfgDesc(
			blocks,
			alWrap((nb - 1)),
			blkidx,
			edgesM,
			succsM,
			predsM,
			inEdgesM,
			htargetsM,
			true,
		)
	} else {
		return xaAirVBuildCfgOpts(blocks, b, nb, blkidx, edgesM, succsM, predsM, inEdgesM, htargetsM, true)
	}
}

// Build fresh predecessor and incoming-edge tables directly in canonical order. Reverse just a source's
// edges when it has more than one: duplicate-target switch arms and handler edges must keep their order.
// local
func xaAirVBuildCfgDesc(blocks any, b any, blkidx any, edgesM any, succsM any, predsM any, inEdgesM any, htargetsM any, catchP any) any {
	if (b < 0) {
		return []any{edgesM, succsM, predsM, inEdgesM, htargetsM}
	} else {
		blk := xaAirVBlkAt(blocks, b)
		term := xaAirBlkTerm(blk)
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		cres := func() any {
			if alTruthy(catchP) {
				insts := xaAirBlkInsts(blk)
				return xaAirVCatchEdgesInsts(insts, 0, xaAirVNinsts(insts), blkidx, nil, htargetsM)
			} else {
				return nil
			}
		}()
		alledges := func() any { if (cres == nil) { return tedges }; return xaAppendFast(tedges, alHead(cres)) }()
		succs := xaAirVEdgesToSuccs(alledges, nil)
		incoming := func() any { if (pairp(alledges) && pairp(alTail(alledges))) { return reverse(alledges) }; return alledges }()
		return xaAirVBuildCfgDesc(
			blocks,
			alWrap((b - 1)),
			blkidx,
			xaSbPut(b, alledges, edgesM),
			xaSbPut(b, succs, succsM),
			xaAirVAddPreds(b, succs, predsM),
			xaAirVAddInEdges(b, incoming, inEdgesM),
			func() any { if (cres == nil) { return htargetsM }; return alTail(cres) }(),
			catchP,
		)
	}
}

// Shares the CFG construction path while eliding the catch-edge rescan for a known catch-free function.
func xaAirVBuildCfgOpts(blocks any, b any, nb any, blkidx any, edgesM any, succsM any, predsM any, inEdgesM any, htargetsM any, catchP any) any {
	if (b >= nb) {
		return []any{
			edgesM,
			succsM,
			xaAirVRevMapLists(0, nb, predsM),
			xaAirVRevMapLists(0, nb, inEdgesM),
			htargetsM,
		}
	} else {
		blk := xaAirVBlkAt(blocks, b)
		term := xaAirBlkTerm(blk)
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		cres := func() any {
			if alTruthy(catchP) {
				insts := xaAirBlkInsts(blk)
				return xaAirVCatchEdgesInsts(insts, 0, xaAirVNinsts(insts), blkidx, nil, htargetsM)
			} else {
				return nil
			}
		}()
		alledges := func() any { if (cres == nil) { return tedges }; return xaAppendFast(tedges, alHead(cres)) }()
		succs := xaAirVEdgesToSuccs(alledges, nil)
		return xaAirVBuildCfgOpts(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			xaSbPut(b, alledges, edgesM),
			xaSbPut(b, succs, succsM),
			xaAirVAddPreds(b, succs, predsM),
			xaAirVAddInEdges(b, alledges, inEdgesM),
			func() any { if (cres == nil) { return htargetsM }; return alTail(cres) }(),
			catchP,
		)
	}
}

// Iterative DFS computing reverse postorder (RPO) over reachable CFG blocks from the entry block.
func xaAirVDfsRpoLoop(stk any, visited any, post any, succsM any) any {
	if (stk == nil) {
		return post
	} else {
		top := alHead(stk)
		return xaAirVDfsRpoCursor(alHead(top), alTail(top), alTail(stk), visited, post, succsM)
	}
}

// Keep the current DFS frame in arguments. Only descent saves a frame; already-visited edges
// advance their cursor without allocating, preserving the original successor and RPO order.
// local
func xaAirVDfsRpoCursor(b any, remS any, parents any, visited any, post any, succsM any) any {
	if (remS == nil) {
		next := alCons(b, post)
		if (parents == nil) {
			return next
		} else {
			top := alHead(parents)
			return xaAirVDfsRpoCursor(alHead(top), alTail(top), alTail(parents), visited, next, succsM)
		}
	} else {
		s := alHead(remS)
		rest := alTail(remS)
		if alTruthy(xaSbHasP(s, visited)) {
			return xaAirVDfsRpoCursor(b, rest, parents, visited, post, succsM)
		} else {
			return xaAirVDfsRpoCursor(
				s,
				xaSbGetVal(s, succsM),
				alCons(alCons(b, rest), parents),
				xaSbPut(s, true, visited),
				post,
				succsM,
			)
		}
	}
}

// Maps each reachable block ID to its 0-based RPO index for Cooper-Harvey-Kennedy dominator computation.
func xaAirVBuildRpoNum(rpo any, idx any, m any) any {
	if (rpo == nil) {
		return m
	} else {
		return xaAirVBuildRpoNum(alTail(rpo), alWrap((idx + 1)), xaSbPut(alHead(rpo), idx, m))
	}
}

// Walks a dominator-tree finger upward along idom links until its RPO index is at or before the target.
func xaAirVChkUp(f any, target any, idom any, rpoNum any) any {
	rf := xaSbGetVal(f, rpoNum)
	rt := xaSbGetVal(target, rpoNum)
	if (rf > rt) {
		return xaAirVChkUp(xaSbGetVal(f, idom), target, idom, rpoNum)
	} else {
		return f
	}
}

// Computes the nearest common dominator of two blocks using the Cooper-Harvey-Kennedy two-finger algorithm.
func xaAirVChkIntersect(b1 any, b2 any, idom any, rpoNum any) any {
	if (b1 == b2) {
		return b1
	} else {
		f1 := xaAirVChkUp(b1, b2, idom, rpoNum)
		f2 := xaAirVChkUp(b2, f1, idom, rpoNum)
		return xaAirVChkIntersect(f1, f2, idom, rpoNum)
	}
}

// Finds the first predecessor of a block that already has a computed idom entry.
func xaAirVChkFirstPred(preds any, idom any) any {
	if (preds == nil) {
		return nil
	} else if (!(alTruthy(xaSbHasP(alHead(preds), idom)))) {
		return xaAirVChkFirstPred(alTail(preds), idom)
	} else {
		return alCons(alHead(preds), alTail(preds))
	}
}

// Intersects all processed predecessors' dominator chains to compute a block's new immediate dominator.
func xaAirVChkMergePreds(preds any, curIdom any, idom any, rpoNum any) any {
	if (preds == nil) {
		return curIdom
	} else {
		p := alHead(preds)
		if (!(alTruthy(xaSbHasP(p, idom)))) {
			return xaAirVChkMergePreds(alTail(preds), curIdom, idom, rpoNum)
		} else {
			return xaAirVChkMergePreds(alTail(preds), xaAirVChkIntersect(p, curIdom, idom, rpoNum), idom, rpoNum)
		}
	}
}

// Runs one iterative Cooper-Harvey-Kennedy pass over RPO blocks, returning updated idom map and changed flag.
func xaAirVChkPass(rpo any, predsM any, idom any, rpoNum any, changed any) any {
	if (rpo == nil) {
		return alCons(idom, changed)
	} else {
		b := alHead(rpo)
		if (b == 0) {
			return xaAirVChkPass(alTail(rpo), predsM, idom, rpoNum, changed)
		} else {
			ps := xaSbGetVal(b, predsM)
			fp := xaAirVChkFirstPred(ps, idom)
			if (fp == nil) {
				return xaAirVChkPass(alTail(rpo), predsM, idom, rpoNum, changed)
			} else {
				newId := xaAirVChkMergePreds(alTail(fp), alHead(fp), idom, rpoNum)
				oldId := xaSbGetVal(b, idom)
				if ((oldId == nil) || (!(oldId == newId))) {
					return xaAirVChkPass(alTail(rpo), predsM, xaSbPut(b, newId, idom), rpoNum, true)
				} else {
					return xaAirVChkPass(alTail(rpo), predsM, idom, rpoNum, changed)
				}
			}
		}
	}
}

// Iterates CHK dominator passes until convergence to produce the exact immediate-dominator tree.
func xaAirVComputeIdomLoop(rpo any, predsM any, idom any, rpoNum any) any {
	res := xaAirVChkPass(rpo, predsM, idom, rpoNum, nil)
	if (alTail(res) == nil) {
		return alHead(res)
	} else {
		return xaAirVComputeIdomLoop(rpo, predsM, alHead(res), rpoNum)
	}
}

// Tests whether block a dominates block b by walking idom links toward the entry block.
func xaAirVDomP(a any, b any, idom any) any {
	if (a == b) {
		return true
	} else if (b == 0) {
		return nil
	} else {
		p := xaSbGetVal(b, idom)
		if (p == nil) {
			return nil
		} else if (p == b) {
			return nil
		} else {
			return xaAirVDomP(a, p, idom)
		}
	}
}

// Verifies that every SSA variable used at (b, idx) is strictly dominated by its defining site.
func xaAirVCheckVarDom(vars any, b any, idx any, reachableP any, valtbl any, idom any, fnName any, blkName any, src any, errs any) any {
	if (vars == nil) {
		return errs
	} else {
		vn := alHead(vars)
		ve := xaAirVValEntry(vn, valtbl)
		if (ve == nil) {
			return xaAirVCheckVarDom(alTail(vars), b, idx, reachableP, valtbl, idom, fnName, blkName, src, errs)
		} else {
			defBlk := nth(3, ve)
			defIdx := nth(4, ve)
			defOp := alStr(nth(5, ve))
			ok := func() any {
				if (defBlk == b) {
					return ((defIdx < 0) || (defIdx < idx) || alEqual(defOp, "param"))
				} else if (reachableP == nil) {
					return true
				} else {
					return xaAirVDomP(defBlk, b, idom)
				}
			}()
			if alTruthy(ok) {
				return xaAirVCheckVarDom(alTail(vars), b, idx, reachableP, valtbl, idom, fnName, blkName, src, errs)
			} else {
				return xaAirVCheckVarDom(
					alTail(vars),
					b,
					idx,
					reachableP,
					valtbl,
					idom,
					fnName,
					blkName,
					src,
					xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						xaCat5(
							"SSA dominance violation: use of ",
							alStr(vn),
							" (defined in blk ",
							alStr(defBlk),
							xaCat3(" idx ", alStr(defIdx), ") not dominated"),
						),
					),
				)
			}
		}
	}
}

// Checks SSA dominance for all operand uses across a block's instruction sequence.
func xaAirVCheckDomInsts(insts any, i any, n any, b any, reachableP any, valtbl any, idom any, fnName any, blkName any, errs any) any {
	if (i >= n) {
		return errs
	} else {
		inst := xaAirVInstAt(insts, i)
		vars := xaAirVInstVars(inst)
		e1 := xaAirVCheckVarDom(
			vars,
			b,
			i,
			reachableP,
			valtbl,
			idom,
			fnName,
			blkName,
			xaAirInstSrc(inst),
			errs,
		)
		return xaAirVCheckDomInsts(insts, alWrap((i + 1)), n, b, reachableP, valtbl, idom, fnName, blkName, e1)
	}
}

// Checks SSA dominance across all blocks and rejects orphan handler blocks untargeted by reachable h.catch.enter.
func xaAirVCheckDomBlks(blocks any, b any, nb any, rpoNum any, valtbl any, idom any, htargetsM any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		n := xaAirVNinsts(insts)
		reachableP := xaSbHasP(b, rpoNum)
		isH := xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")
		e0 := func() any {
			if (alTruthy(isH) && ((reachableP == nil) || (!(alTruthy(xaSbHasP(b, htargetsM)))))) {
				return xaAirVPushErr(
					errs,
					fnName,
					bname,
					nil,
					"Orphan handler block not targeted by any reachable h.catch.enter",
				)
			} else {
				return errs
			}
		}()
		e1 := xaAirVCheckDomInsts(insts, 0, n, b, reachableP, valtbl, idom, fnName, bname, e0)
		term := xaAirBlkTerm(blk)
		e2 := func() any {
			if (term == nil) {
				return e1
			} else {
				return xaAirVCheckVarDom(
					xaAirVTermVars(term),
					b,
					n,
					reachableP,
					valtbl,
					idom,
					fnName,
					bname,
					xaAirTermSrc(term),
					e1,
				)
			}
		}()
		return xaAirVCheckDomBlks(blocks, alWrap((b + 1)), nb, rpoNum, valtbl, idom, htargetsM, fnName, e2)
	}
}

// Enforces that edges into a unique block param pass a single-use, non-constant unique variable.
func xaAirVCheckUniqueEdgeParams(argOps any, bparams any, idx any, valtbl any, blocks any, usesM any, fnName any, blkName any, errs any) any {
	if ((argOps == nil) || (bparams == nil)) {
		return errs
	} else {
		bp := alHead(bparams)
		aop := alHead(argOps)
		bfacts := xaAirVParamFacts(bp)
		bname := xaAirVParamName(bp)
		isU := alOr(
			xaAirVHasFactP(bfacts, "unique"),
			func() any {
				return xaAirVHasFactP(xaAirVValFacts(bname, valtbl), "unique")
			},
		)
		if (isU == nil) {
			return xaAirVCheckUniqueEdgeParams(
				alTail(argOps),
				alTail(bparams),
				alWrap((idx + 1)),
				valtbl,
				blocks,
				usesM,
				fnName,
				blkName,
				errs,
			)
		} else if (alEq(xaAirVOpTag(aop), alSym("var")) &&
			alTruthy(func() any {
				anm := xaAirVOpArg1(aop)
				return alAnd(
					xaAirVHasFactP(xaAirVValFacts(anm, valtbl), "unique"),
					func() any {
						return (xaAirVValConstOriginLoop(anm, valtbl, blocks, map[any]any{}, 0) == nil)
					},
				)
			}())) {
			anm := xaAirVOpArg1(aop)
			aroot := xaAirVRefineRoot(anm, valtbl, blocks, map[any]any{}, 0)
			uc := func() any {
				u := xaSbGetVal(aroot, usesM)
				if (u == nil) {
					return 0
				} else {
					return u
				}
			}()
			e1 := func() any {
				if (uc > 1) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						nil,
						alCat("Block param ", alCat(alStr(bname), alCat(" carries unique fact but edge arg ", alCat(alStr(anm), " has multiple uses")))),
					)
				} else {
					return errs
				}
			}()
			return xaAirVCheckUniqueEdgeParams(
				alTail(argOps),
				alTail(bparams),
				alWrap((idx + 1)),
				valtbl,
				blocks,
				usesM,
				fnName,
				blkName,
				e1,
			)
		} else {
			return xaAirVCheckUniqueEdgeParams(
				alTail(argOps),
				alTail(bparams),
				alWrap((idx + 1)),
				valtbl,
				blocks,
				usesM,
				fnName,
				blkName,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					nil,
					alCat("Block param ", alCat(alStr(bname), " carries unique fact but edge passes non-unique or constant arg")),
				),
			)
		}
	}
}

// Checks all incoming CFG edges to a block against its unique block parameters.
func xaAirVCheckUniqueEdgesLoop(inEdges any, bparams any, valtbl any, blocks any, usesM any, fnName any, blkName any, errs any) any {
	if (inEdges == nil) {
		return errs
	} else {
		ed := alHead(inEdges)
		return xaAirVCheckUniqueEdgesLoop(
			alTail(inEdges),
			bparams,
			valtbl,
			blocks,
			usesM,
			fnName,
			blkName,
			xaAirVCheckUniqueEdgeParams(
				nth(1, ed),
				bparams,
				0,
				valtbl,
				blocks,
				usesM,
				fnName,
				blkName,
				errs,
			),
		)
	}
}

// Audits unique block-parameter ownership transfer across all non-entry blocks using root use counts.
func xaAirVCheckUniqueBlksUses(blocks any, b any, nb any, inEdgesM any, valtbl any, usesM any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		bparams := xaAirBlkParams(blk)
		ies := xaSbGetVal(b, inEdgesM)
		e1 := func() any { if ((b == 0) || (ies == nil)) { return errs }; return xaAirVCheckUniqueEdgesLoop(ies, bparams, valtbl, blocks, usesM, fnName, bname, errs) }()
		return xaAirVCheckUniqueBlksUses(blocks, alWrap((b + 1)), nb, inEdgesM, valtbl, usesM, fnName, e1)
	}
}

// Convenience wrapper invoking xa-air-v-check-unique-blks-uses with an empty use-count map.
func xaAirVCheckUniqueBlks(blocks any, b any, nb any, inEdgesM any, valtbl any, fnName any, errs any) any {
	return xaAirVCheckUniqueBlksUses(blocks, b, nb, inEdgesM, valtbl, map[any]any{}, fnName, errs)
}

// Counts the number of active arena frames currently nested on a LIFO region stack.
func xaAirVStackArenaDepth(rstk any, acc any) any {
	if (rstk == nil) {
		return acc
	} else if alEq(alHead(rstk), alSym("arena")) {
		return xaAirVStackArenaDepth(alTail(rstk), alWrap((acc + 1)))
	} else {
		return xaAirVStackArenaDepth(alTail(rstk), acc)
	}
}

// Returns the innermost active (catch hid blk idx) frame on a LIFO region stack, or nil.
func xaAirVStackCatchFrame(rstk any) any {
	if (rstk == nil) {
		return nil
	} else if (pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) {
		return alHead(rstk)
	} else {
		return xaAirVStackCatchFrame(alTail(rstk))
	}
}

// Returns the arena nesting depth strictly below the innermost active catch frame on `rstk`.
func xaAirVStackCatchArenaDepth(rstk any) any {
	if (rstk == nil) {
		return 0
	} else if (pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) {
		return xaAirVStackArenaDepth(alTail(rstk), 0)
	} else {
		return xaAirVStackCatchArenaDepth(alTail(rstk))
	}
}

// Rejects handler uses of SSA values defined in the same block at or after the h.catch.enter site.
func xaAirVCheckLateCatchVars(vars any, ceBlk any, ceIdx any, valtbl any, fnName any, blkName any, src any, errs any) any {
	if (vars == nil) {
		return errs
	} else {
		vn := alHead(vars)
		ve := xaAirVValEntry(vn, valtbl)
		if (ve == nil) {
			return xaAirVCheckLateCatchVars(alTail(vars), ceBlk, ceIdx, valtbl, fnName, blkName, src, errs)
		} else {
			defBlk := nth(3, ve)
			defIdx := nth(4, ve)
			if ((defBlk == ceBlk) && (defIdx >= ceIdx)) {
				return xaAirVCheckLateCatchVars(
					alTail(vars),
					ceBlk,
					ceIdx,
					valtbl,
					fnName,
					blkName,
					src,
					xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						alCat("Catch handler uses value ", alCat(alStr(vn), " defined after h.catch.enter")),
					),
				)
			} else {
				return xaAirVCheckLateCatchVars(alTail(vars), ceBlk, ceIdx, valtbl, fnName, blkName, src, errs)
			}
		}
	}
}

// Audits all instruction and terminator uses in a handler block for post-h.catch.enter definitions.
func xaAirVCheckLateHandlerBlk(hblk any, ceBlk any, ceIdx any, valtbl any, fnName any, errs any) any {
	bname := xaAirBlkName(hblk)
	insts := xaAirBlkInsts(hblk)
	n := xaAirVNinsts(insts)
	e1 := xaAirVCheckLateHandlerInsts(insts, 0, n, ceBlk, ceIdx, valtbl, fnName, bname, errs)
	term := xaAirBlkTerm(hblk)
	if (term == nil) {
		return e1
	} else {
		return xaAirVCheckLateCatchVars(
			xaAirVTermVars(term),
			ceBlk,
			ceIdx,
			valtbl,
			fnName,
			bname,
			xaAirTermSrc(term),
			e1,
		)
	}
}

// Checks all instructions in a handler-reachable block for illegal late-catch variable uses.
func xaAirVCheckLateHandlerInsts(insts any, i any, n any, ceBlk any, ceIdx any, valtbl any, fnName any, blkName any, errs any) any {
	if (i >= n) {
		return errs
	} else {
		inst := xaAirVInstAt(insts, i)
		return xaAirVCheckLateHandlerInsts(
			insts,
			alWrap((i + 1)),
			n,
			ceBlk,
			ceIdx,
			valtbl,
			fnName,
			blkName,
			xaAirVCheckLateCatchVars(
				xaAirVInstVars(inst),
				ceBlk,
				ceIdx,
				valtbl,
				fnName,
				blkName,
				xaAirInstSrc(inst),
				errs,
			),
		)
	}
}

// Enqueues unvisited successor blocks onto a traversal worklist while updating the visited set.
func xaAirVPushUnvisited(succs any, wl any, visited any) any {
	if (succs == nil) {
		return alCons(wl, visited)
	} else {
		s := alHead(succs)
		if alTruthy(xaSbHasP(s, visited)) {
			return xaAirVPushUnvisited(alTail(succs), wl, visited)
		} else {
			return xaAirVPushUnvisited(alTail(succs), alCons(s, wl), xaSbPut(s, true, visited))
		}
	}
}

// Worklist traversal checking all blocks reachable from a catch handler for post-h.catch.enter uses.
func xaAirVCheckLateHandlerWl(wl any, visited any, ceBlk any, ceIdx any, blocks any, succsM any, valtbl any, fnName any, errs any) any {
	if (wl == nil) {
		return errs
	} else {
		bid := alHead(wl)
		rem := alTail(wl)
		blk := xaAirVBlkAt(blocks, bid)
		e1 := xaAirVCheckLateHandlerBlk(blk, ceBlk, ceIdx, valtbl, fnName, errs)
		succs := xaSbGetVal(bid, succsM)
		pr := xaAirVPushUnvisited(succs, rem, visited)
		return xaAirVCheckLateHandlerWl(
			alHead(pr),
			alTail(pr),
			ceBlk,
			ceIdx,
			blocks,
			succsM,
			valtbl,
			fnName,
			e1,
		)
	}
}

// Initiates handler reachability checking (excluding re-entry to the catch block) for late variable uses.
func xaAirVCheckLateHandlerReach(hid any, ceBlk any, ceIdx any, blocks any, succsM any, valtbl any, fnName any, errs any) any {
	if (hid == ceBlk) {
		return errs
	} else {
		vis := xaSbPut(hid, true, xaSbPut(ceBlk, true, map[any]any{}))
		return xaAirVCheckLateHandlerWl([]any{hid}, vis, ceBlk, ceIdx, blocks, succsM, valtbl, fnName, errs)
	}
}

// Abstractly executes catch/arena enter and exit ops on the LIFO region stack, flagging non-LIFO mismatches.
func xaAirVStepRegionInsts(insts any, i any, n any, b any, rstk any, blocks any, blkidx any, succsM any, valtbl any, fnName any, blkName any, errs any, handlerTargets any) any {
	if (i >= n) {
		return []any{rstk, errs, reverse(handlerTargets)}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		src := xaAirInstSrc(inst)
		if ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter")) {
			hes := xaAirVInstHandlerEdgesArgs(xaAirInstArgs(inst), blkidx, nil)
			hid := func() any { if pairp(hes) { return alHead(alHead(hes)) }; return nil }()
			e1 := func() any {
				if (hid == nil) {
					return errs
				} else if (succsM == nil) {
					return xaAirVCheckLateHandlerBlk(xaAirVBlkAt(blocks, hid), b, i, valtbl, fnName, errs)
				} else {
					return xaAirVCheckLateHandlerReach(hid, b, i, blocks, succsM, valtbl, fnName, errs)
				}
			}()
			nht := func() any { if (hid == nil) { return handlerTargets }; return alCons([]any{hid, rstk}, handlerTargets) }()
			nr := alCons([]any{alSym("catch"), hid, b, i}, rstk)
			return xaAirVStepRegionInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				nr,
				blocks,
				blkidx,
				succsM,
				valtbl,
				fnName,
				blkName,
				e1,
				nht,
			)
		} else if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) {
			if ((rstk == nil) || (!(pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))))) {
				return xaAirVStepRegionInsts(
					insts,
					alWrap((i + 1)),
					n,
					b,
					rstk,
					blocks,
					blkidx,
					succsM,
					valtbl,
					fnName,
					blkName,
					xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						"h.catch.exit without matching active catch frame (non-LIFO)",
					),
					handlerTargets,
				)
			} else {
				return xaAirVStepRegionInsts(
					insts,
					alWrap((i + 1)),
					n,
					b,
					alTail(rstk),
					blocks,
					blkidx,
					succsM,
					valtbl,
					fnName,
					blkName,
					errs,
					handlerTargets,
				)
			}
		} else if ((!((flags & 32) == 0)) || alEqual(opstr, "h.arena.enter")) {
			return xaAirVStepRegionInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				alCons(alSym("arena"), rstk),
				blocks,
				blkidx,
				succsM,
				valtbl,
				fnName,
				blkName,
				errs,
				handlerTargets,
			)
		} else if ((!((flags & 64) == 0)) || alEqual(opstr, "h.arena.exit")) {
			if ((rstk == nil) || (!(alEq(alHead(rstk), alSym("arena"))))) {
				return xaAirVStepRegionInsts(
					insts,
					alWrap((i + 1)),
					n,
					b,
					rstk,
					blocks,
					blkidx,
					succsM,
					valtbl,
					fnName,
					blkName,
					xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						"h.arena.exit without matching active arena frame (non-LIFO)",
					),
					handlerTargets,
				)
			} else {
				return xaAirVStepRegionInsts(
					insts,
					alWrap((i + 1)),
					n,
					b,
					alTail(rstk),
					blocks,
					blkidx,
					succsM,
					valtbl,
					fnName,
					blkName,
					errs,
					handlerTargets,
				)
			}
		} else {
			return xaAirVStepRegionInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				rstk,
				blocks,
				blkidx,
				succsM,
				valtbl,
				fnName,
				blkName,
				errs,
				handlerTargets,
			)
		}
	}
}

// Propagates an exit region stack to successor blocks and flags stack mismatches at CFG merge points.
func xaAirVPropRstackTargets(targets any, rstk any, blocks any, rstackM any, wl any, inWl any, fnName any, src any, errs any) any {
	if (targets == nil) {
		return []any{rstackM, wl, inWl, errs}
	} else {
		tb := alHead(targets)
		rh := xaSbGet(tb, rstackM)
		if (rh == nil) {
			wp := xaAirVWlPush(tb, wl, inWl)
			return xaAirVPropRstackTargets(
				alTail(targets),
				rstk,
				blocks,
				xaSbPut(tb, rstk, rstackM),
				alHead(wp),
				alTail(wp),
				fnName,
				src,
				errs,
			)
		} else if alEqual(alTail(rh), rstk) {
			return xaAirVPropRstackTargets(alTail(targets), rstk, blocks, rstackM, wl, inWl, fnName, src, errs)
		} else {
			tbname := xaAirBlkName(xaAirVBlkAt(blocks, tb))
			return xaAirVPropRstackTargets(
				alTail(targets),
				rstk,
				blocks,
				rstackM,
				wl,
				inWl,
				fnName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					tbname,
					src,
					alCat("Region stack mismatch at merge block ", alStr(tbname)),
				),
			)
		}
	}
}

// Propagates the pre-catch region stack to each h.catch.enter handler target.
func xaAirVPropRstackHandlers(hlist any, blocks any, rstackM any, wl any, inWl any, fnName any, errs any) any {
	if (hlist == nil) {
		return []any{rstackM, wl, inWl, errs}
	} else {
		h := alHead(hlist)
		res := xaAirVPropRstackTargets(
			[]any{alHead(h)},
			nth(1, h),
			blocks,
			rstackM,
			wl,
			inWl,
			fnName,
			nil,
			errs,
		)
		return xaAirVPropRstackHandlers(
			alTail(hlist),
			blocks,
			alHead(res),
			nth(1, res),
			nth(2, res),
			fnName,
			nth(3, res),
		)
	}
}

// Worklist pass verifying consistent LIFO catch/arena stacks across reachable blocks and empty stacks on exit.
func xaAirVRegionDepthLoop(wl any, inWl any, blocks any, blkidx any, succsM any, valtbl any, rstackM any, fnName any, errs any) any {
	if (wl == nil) {
		return alCons(rstackM, errs)
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		rh := xaSbGet(b, rstackM)
		rstk := alTail(rh)
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		sres := xaAirVStepRegionInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			b,
			rstk,
			blocks,
			blkidx,
			succsM,
			valtbl,
			fnName,
			bname,
			errs,
			nil,
		)
		orstk := alHead(sres)
		e1 := nth(1, sres)
		htargets := nth(2, sres)
		term := xaAirBlkTerm(blk)
		e2 := func() any {
			if (term == nil) {
				return e1
			} else {
				top := alStr(xaAirTermOp(term))
				tsrc := xaAirTermSrc(term)
				if alEqual(top, "ret") {
					if (orstk == nil) {
						return e1
					} else {
						return xaAirVPushErr(e1, fnName, bname, tsrc, "ret with non-empty catch/arena region stack")
					}
				} else if alTruthy(xaAirVTailcallOpP(top)) {
					if (orstk == nil) {
						return e1
					} else {
						return xaAirVPushErr(e1, fnName, bname, tsrc, alCat(top, " illegal inside catch/arena region"))
					}
				} else {
					return e1
				}
			}
		}()
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		tsuccs := xaAirVEdgesToSuccs(tedges, nil)
		pres1 := xaAirVPropRstackTargets(
			tsuccs,
			orstk,
			blocks,
			rstackM,
			remWl,
			remIwl,
			fnName,
			func() any { if (term == nil) { return nil }; return xaAirTermSrc(term) }(),
			e2,
		)
		pres2 := xaAirVPropRstackHandlers(
			htargets,
			blocks,
			alHead(pres1),
			nth(1, pres1),
			nth(2, pres1),
			fnName,
			nth(3, pres1),
		)
		return xaAirVRegionDepthLoop(
			nth(1, pres2),
			nth(2, pres2),
			blocks,
			blkidx,
			succsM,
			valtbl,
			alHead(pres2),
			fnName,
			nth(3, pres2),
		)
	}
}

// Moves arena-allocated SSA values deeper than the new arena depth from live avals into the killed set.
func xaAirVKillArenaAbove(vnames any, avals any, killed any, newAd any) any {
	if (vnames == nil) {
		return alCons(avals, killed)
	} else {
		vn := alHead(vnames)
		ad := xaSbGetVal(vn, avals)
		if ((!(ad == nil)) && (ad > newAd)) {
			return xaAirVKillArenaAbove(alTail(vnames), xaAirVSetDel(vn, avals), xaSbPut(vn, true, killed), newAd)
		} else {
			return xaAirVKillArenaAbove(alTail(vnames), avals, killed, newAd)
		}
	}
}

// Records newly defined val destinations at the current arena depth and clears them from the killed set.
func xaAirVAddArenaDsts(dsts any, ad any, avals any, killed any) any {
	if (dsts == nil) {
		return alCons(avals, killed)
	} else {
		d := alHead(dsts)
		nm := xaAirVDstName(d)
		ty := xaAirVDstType(d)
		k2 := xaAirVSetDel(nm, killed)
		a2 := func() any { if ((ad > 0) && alTruthy(xaAirVTypeIsP(ty, "val"))) { return xaSbPut(nm, ad, avals) }; return avals }()
		return xaAirVAddArenaDsts(alTail(dsts), ad, a2, k2)
	}
}

// Reports verifier errors whenever an instruction or terminator references an arena val killed by h.arena.exit.
func xaAirVCheckKilledVars(vars any, killed any, emitP any, fnName any, blkName any, src any, errs any) any {
	if ((emitP == nil) || (vars == nil)) {
		return errs
	} else {
		vn := alHead(vars)
		if (!(alTruthy(xaSbHasP(vn, killed)))) {
			return xaAirVCheckKilledVars(alTail(vars), killed, emitP, fnName, blkName, src, errs)
		} else {
			return xaAirVCheckKilledVars(
				alTail(vars),
				killed,
				emitP,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat("Use of killed arena val ", alCat(alStr(vn), " after h.arena.exit")),
				),
			)
		}
	}
}

// Steps arena-lifetime tracking across a block, killing values on h.arena.exit and collecting handler snapshots.
func xaAirVStepArenaInsts(insts any, i any, n any, rstk any, avals any, killed any, orderedVars any, blkidx any, emitP any, fnName any, blkName any, errs any, handlerOuts any) any {
	if (i >= n) {
		return []any{rstk, avals, killed, errs, handlerOuts}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		dsts := xaAirInstDsts(inst)
		src := xaAirInstSrc(inst)
		ad := xaAirVStackArenaDepth(rstk, 0)
		e1 := xaAirVCheckKilledVars(xaAirVInstVars(inst), killed, emitP, fnName, blkName, src, errs)
		cf := xaAirVStackCatchFrame(rstk)
		nh1 := func() any {
			if ((!(cf == nil)) && (!(nth(1, cf) == nil)) && alTruthy(xaAirVAnyCallOpP(opstr))) {
				hid := nth(1, cf)
				hAd := xaAirVStackCatchArenaDepth(rstk)
				akeys := func() any { if ((avals == nil) || (alLen(avals) == 0)) { return nil }; return mapKeys(avals) }()
				kres := xaAirVKillArenaAbove(akeys, avals, killed, hAd)
				return alCons([]any{[]any{[]any{hid, nil, true}}, alHead(kres), alTail(kres)}, handlerOuts)
			} else {
				return handlerOuts
			}
		}()
		if ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter")) {
			hedges := xaAirVInstHandlerEdgesArgs(xaAirInstArgs(inst), blkidx, nil)
			akeys := func() any { if ((avals == nil) || (alLen(avals) == 0)) { return nil }; return mapKeys(avals) }()
			res := xaAirVKillArenaAbove(akeys, avals, killed, ad)
			hout := []any{hedges, alHead(res), alTail(res)}
			dk := xaAirVAddArenaDsts(dsts, ad, avals, killed)
			hid := func() any { if pairp(hedges) { return alHead(alHead(hedges)) }; return nil }()
			nr := alCons([]any{alSym("catch"), hid, 0, 0}, rstk)
			return xaAirVStepArenaInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				alHead(dk),
				alTail(dk),
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e1,
				alCons(hout, nh1),
			)
		} else if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) {
			nr := func() any { if (pairp(rstk) && pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) { return alTail(rstk) }; return rstk }()
			nad := xaAirVStackArenaDepth(nr, 0)
			dk := xaAirVAddArenaDsts(dsts, nad, avals, killed)
			return xaAirVStepArenaInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				alHead(dk),
				alTail(dk),
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e1,
				nh1,
			)
		} else if ((!((flags & 32) == 0)) || alEqual(opstr, "h.arena.enter")) {
			nr := alCons(alSym("arena"), rstk)
			nad := alWrap((ad + 1))
			dk := xaAirVAddArenaDsts(dsts, nad, avals, killed)
			return xaAirVStepArenaInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				alHead(dk),
				alTail(dk),
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e1,
				nh1,
			)
		} else if ((!((flags & 64) == 0)) || alEqual(opstr, "h.arena.exit")) {
			nr := func() any { if (pairp(rstk) && alEq(alHead(rstk), alSym("arena"))) { return alTail(rstk) }; return rstk }()
			nad := xaAirVStackArenaDepth(nr, 0)
			akeys := func() any { if ((avals == nil) || (alLen(avals) == 0)) { return nil }; return mapKeys(avals) }()
			kres := xaAirVKillArenaAbove(akeys, avals, killed, nad)
			dk := xaAirVAddArenaDsts(dsts, nad, alHead(kres), alTail(kres))
			return xaAirVStepArenaInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				alHead(dk),
				alTail(dk),
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e1,
				nh1,
			)
		} else {
			dk := xaAirVAddArenaDsts(dsts, ad, avals, killed)
			return xaAirVStepArenaInsts(
				insts,
				alWrap((i + 1)),
				n,
				rstk,
				alHead(dk),
				alTail(dk),
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e1,
				nh1,
			)
		}
	}
}

// Joins two arena-depth maps at a merge point by taking the maximum (deepest) arena depth per value.
func xaAirVMergeArenaValsLoop(keys any, m1 any, m2 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		v1 := xaSbGetVal(k, m1)
		v2 := xaSbGetVal(k, m2)
		if ((v1 == nil) && (v2 == nil)) {
			return xaAirVMergeArenaValsLoop(alTail(keys), m1, m2, acc)
		} else if (v1 == nil) {
			return xaAirVMergeArenaValsLoop(alTail(keys), m1, m2, xaSbPut(k, v2, acc))
		} else if (v2 == nil) {
			return xaAirVMergeArenaValsLoop(alTail(keys), m1, m2, xaSbPut(k, v1, acc))
		} else {
			v := func() any { if (v1 >= v2) { return v1 }; return v2 }()
			return xaAirVMergeArenaValsLoop(alTail(keys), m1, m2, xaSbPut(k, v, acc))
		}
	}
}

// Checks key-by-key depth equality between two arena-value depth maps of equal size.
func xaAirVArenaValsEqLoop(keys any, m1 any, m2 any) any {
	if (keys == nil) {
		return true
	} else {
		k := alHead(keys)
		v1 := xaSbGetVal(k, m1)
		v2 := xaSbGetVal(k, m2)
		if ((v1 == nil) && (v2 == nil)) {
			return xaAirVArenaValsEqLoop(alTail(keys), m1, m2)
		} else if ((v1 == nil) || (v2 == nil)) {
			return nil
		} else if (v1 == v2) {
			return xaAirVArenaValsEqLoop(alTail(keys), m1, m2)
		} else {
			return nil
		}
	}
}

// Tests whether two arena-value depth maps are identical for dataflow fixpoint convergence.
func xaAirVArenaValsEqP(m1 any, m2 any, orderedVars any) any {
	n1 := func() any { if (m1 == nil) { return 0 }; return alLen(m1) }()
	n2 := func() any { if (m2 == nil) { return 0 }; return alLen(m2) }()
	if (!(n1 == n2)) {
		return nil
	} else if (n1 == 0) {
		return true
	} else {
		return xaAirVArenaValsEqLoop(mapKeys(m1), m1, m2)
	}
}

// Transfers arena-depth and killed status from edge arguments to a successor block's parameters.
func xaAirVArenaEdgeParams(argOps any, params any, tbAd any, aout any, kout any, aacc any, kacc any) any {
	if ((argOps == nil) || (params == nil)) {
		return alCons(aacc, kacc)
	} else {
		aop := alHead(argOps)
		bp := alHead(params)
		bnm := xaAirVParamName(bp)
		bty := xaAirVParamType(bp)
		if alEq(xaAirVOpTag(aop), alSym("var")) {
			anm := xaAirVOpArg1(aop)
			k2 := func() any { if (!(alTruthy(xaSbHasP(anm, kout)))) { return kacc }; return xaSbPut(bnm, true, kacc) }()
			ad := xaSbGetVal(anm, aout)
			a2 := func() any { if (alTruthy(xaAirVTypeIsP(bty, "val")) && (!(ad == nil))) { return xaSbPut(bnm, ad, aacc) }; return aacc }()
			return xaAirVArenaEdgeParams(alTail(argOps), alTail(params), tbAd, aout, kout, a2, k2)
		} else {
			return xaAirVArenaEdgeParams(alTail(argOps), alTail(params), tbAd, aout, kout, aacc, kacc)
		}
	}
}

// Propagates arena-value and killed sets across outgoing CFG edges, enqueuing successors on changes.
func xaAirVPropArenaEdges(edges any, aout any, kout any, blocks any, rstackM any, ainM any, kinM any, wl any, inWl any, orderedVars any) any {
	if (edges == nil) {
		return []any{ainM, kinM, wl, inWl}
	} else {
		ed := alHead(edges)
		tb := alHead(ed)
		argOps := nth(1, ed)
		tblk := xaAirVBlkAt(blocks, tb)
		tparams := xaAirBlkParams(tblk)
		rh := xaSbGet(tb, rstackM)
		tbAd := func() any { if (rh == nil) { return 0 }; return xaAirVStackArenaDepth(alTail(rh), 0) }()
		aclean := xaAirVSetDelParams(tparams, aout)
		kclean := xaAirVSetDelParams(tparams, kout)
		ep := xaAirVArenaEdgeParams(argOps, tparams, tbAd, aout, kout, aclean, kclean)
		edgeA := alHead(ep)
		edgeK := alTail(ep)
		oldAh := xaSbGet(tb, ainM)
		oldKh := xaSbGet(tb, kinM)
		seenP := (!(oldAh == nil))
		newA := func() any {
			if (seenP == nil) {
				return edgeA
			} else if ((alTail(oldAh) == nil) || (alLen(alTail(oldAh)) == 0)) {
				return edgeA
			} else if ((edgeA == nil) || (alLen(edgeA) == 0)) {
				return alTail(oldAh)
			} else {
				return xaAirVMergeArenaValsLoop(mapKeys(edgeA), alTail(oldAh), edgeA, alTail(oldAh))
			}
		}()
		newK := func() any { if (seenP == nil) { return edgeK }; return xaAirVSetUnion(alTail(oldKh), edgeK, orderedVars) }()
		changed := alOr(
			(seenP == nil),
			func() any {
				return alOr(
					(!(alTruthy(xaAirVArenaValsEqP(alTail(oldAh), newA, orderedVars)))),
					func() any {
						return xaAirVSetGrewP(alTail(oldKh), newK)
					},
				)
			},
		)
		wp := func() any { if alTruthy(changed) { return xaAirVWlPush(tb, wl, inWl) }; return alCons(wl, inWl) }()
		return xaAirVPropArenaEdges(
			alTail(edges),
			aout,
			kout,
			blocks,
			rstackM,
			xaSbPut(tb, newA, ainM),
			xaSbPut(tb, newK, kinM),
			alHead(wp),
			alTail(wp),
			orderedVars,
		)
	}
}

// Propagates mid-block catch/call arena snapshots to handler targets during arena dataflow.
func xaAirVPropArenaHandlers(houts any, blocks any, rstackM any, ainM any, kinM any, wl any, inWl any, orderedVars any) any {
	if (houts == nil) {
		return []any{ainM, kinM, wl, inWl}
	} else {
		ho := alHead(houts)
		res := xaAirVPropArenaEdges(
			alHead(ho),
			nth(1, ho),
			nth(2, ho),
			blocks,
			rstackM,
			ainM,
			kinM,
			wl,
			inWl,
			orderedVars,
		)
		return xaAirVPropArenaHandlers(
			alTail(houts),
			blocks,
			rstackM,
			alHead(res),
			nth(1, res),
			nth(2, res),
			nth(3, res),
			orderedVars,
		)
	}
}

// Forward fixpoint dataflow computing may-be-arena-allocated and may-be-killed value sets across blocks.
func xaAirVArenaDfLoop(wl any, inWl any, blocks any, blkidx any, rstackM any, ainM any, kinM any, orderedVars any) any {
	if (wl == nil) {
		return alCons(ainM, kinM)
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		rh := xaSbGet(b, rstackM)
		if (rh == nil) {
			return xaAirVArenaDfLoop(remWl, remIwl, blocks, blkidx, rstackM, ainM, kinM, orderedVars)
		} else {
			rstk := alTail(rh)
			blk := xaAirVBlkAt(blocks, b)
			insts := xaAirBlkInsts(blk)
			ai := func() any {
				h := xaSbGet(b, ainM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			}()
			ki := func() any {
				h := xaSbGet(b, kinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			}()
			sres := xaAirVStepArenaInsts(
				insts,
				0,
				xaAirVNinsts(insts),
				rstk,
				ai,
				ki,
				orderedVars,
				blkidx,
				nil,
				nil,
				nil,
				nil,
				nil,
			)
			orstk := alHead(sres)
			aout := nth(1, sres)
			kout := nth(2, sres)
			houts0 := nth(4, sres)
			term := xaAirBlkTerm(blk)
			cf := xaAirVStackCatchFrame(orstk)
			houts := func() any {
				if ((!(term == nil)) &&
					(!(cf == nil)) &&
					(!(nth(1, cf) == nil)) &&
					alEqual(alStr(xaAirTermOp(term)), "h.catch-ret")) {
					hid := nth(1, cf)
					hAd := xaAirVStackCatchArenaDepth(orstk)
					akeys := func() any { if ((aout == nil) || (alLen(aout) == 0)) { return nil }; return mapKeys(aout) }()
					kres := xaAirVKillArenaAbove(akeys, aout, kout, hAd)
					return alCons([]any{[]any{[]any{hid, nil, true}}, alHead(kres), alTail(kres)}, houts0)
				} else {
					return houts0
				}
			}()
			tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
			p1 := xaAirVPropArenaEdges(
				tedges,
				aout,
				kout,
				blocks,
				rstackM,
				ainM,
				kinM,
				remWl,
				remIwl,
				orderedVars,
			)
			p2 := xaAirVPropArenaHandlers(
				houts,
				blocks,
				rstackM,
				alHead(p1),
				nth(1, p1),
				nth(2, p1),
				nth(3, p1),
				orderedVars,
			)
			return xaAirVArenaDfLoop(
				nth(2, p2),
				nth(3, p2),
				blocks,
				blkidx,
				rstackM,
				alHead(p2),
				nth(1, p2),
				orderedVars,
			)
		}
	}
}

// Emits final use-after-h.arena.exit diagnostics across all blocks using the converged arena dataflow result.
func xaAirVArenaEmitBlks(blocks any, b any, nb any, rstackM any, ainM any, kinM any, orderedVars any, blkidx any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		ai := func() any {
			h := xaSbGet(b, ainM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		ki := func() any {
			h := xaSbGet(b, kinM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		sres := xaAirVStepArenaInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			ai,
			ki,
			orderedVars,
			blkidx,
			true,
			fnName,
			bname,
			errs,
			nil,
		)
		kout := nth(2, sres)
		e1 := nth(3, sres)
		term := xaAirBlkTerm(blk)
		e2 := func() any { if (term == nil) { return e1 }; return xaAirVCheckKilledVars(xaAirVTermVars(term), kout, true, fnName, bname, xaAirTermSrc(term), e1) }()
		return xaAirVArenaEmitBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			rstackM,
			ainM,
			kinM,
			orderedVars,
			blkidx,
			fnName,
			e2,
		)
	}
}

// Checks unreachable blocks in isolation for non-LIFO region ops and ret/tailcall with open regions.
func xaAirVCheckUnreachRegions(blocks any, b any, nb any, rstackM any, blkidx any, succsM any, valtbl any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else if alTruthy(xaSbHasP(b, rstackM)) {
		return xaAirVCheckUnreachRegions(
			blocks,
			alWrap((b + 1)),
			nb,
			rstackM,
			blkidx,
			succsM,
			valtbl,
			fnName,
			errs,
		)
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		sres := xaAirVStepRegionInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			b,
			nil,
			blocks,
			blkidx,
			succsM,
			valtbl,
			fnName,
			bname,
			errs,
			nil,
		)
		orstk := alHead(sres)
		e1 := nth(1, sres)
		term := xaAirBlkTerm(blk)
		e2 := func() any {
			if (term == nil) {
				return e1
			} else {
				top := alStr(xaAirTermOp(term))
				tsrc := xaAirTermSrc(term)
				if (alEqual(top, "ret") && (!(orstk == nil))) {
					return xaAirVPushErr(e1, fnName, bname, tsrc, "ret with non-empty catch/arena region stack")
				} else if (alTruthy(xaAirVTailcallOpP(top)) && (!(orstk == nil))) {
					return xaAirVPushErr(e1, fnName, bname, tsrc, alCat(top, " illegal inside catch/arena region"))
				} else {
					return e1
				}
			}
		}()
		return xaAirVCheckUnreachRegions(
			blocks,
			alWrap((b + 1)),
			nb,
			rstackM,
			blkidx,
			succsM,
			valtbl,
			fnName,
			e2,
		)
	}
}

// Orchestrates LIFO catch/arena stack verification and (when arena ops exist) arena lifetime kill checking.
func xaAirVCheckRegionsCfg(fn any, orderedVars any, checkArenaP any, succsM any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	blkidx := xaAirFnBlkidx(fn)
	valtbl := xaAirFnValtbl(fn)
	fnName := xaAirFnName(fn)
	dres := xaAirVRegionDepthLoop(
		[]any{0},
		xaSbPut(0, true, map[any]any{}),
		blocks,
		blkidx,
		succsM,
		valtbl,
		xaSbPut(0, nil, map[any]any{}),
		fnName,
		errs,
	)
	rstackM := alHead(dres)
	e1 := alTail(dres)
	e2 := xaAirVCheckUnreachRegions(blocks, 0, nb, rstackM, blkidx, succsM, valtbl, fnName, e1)
	if (checkArenaP == nil) {
		return alCons(rstackM, e2)
	} else {
		ares := xaAirVArenaDfLoop(
			[]any{0},
			xaSbPut(0, true, map[any]any{}),
			blocks,
			blkidx,
			rstackM,
			xaSbPut(0, map[any]any{}, map[any]any{}),
			xaSbPut(0, map[any]any{}, map[any]any{}),
			orderedVars,
		)
		return alCons(rstackM, xaAirVArenaEmitBlks(
			blocks,
			0,
			nb,
			rstackM,
			alHead(ares),
			alTail(ares),
			orderedVars,
			blkidx,
			fnName,
			e2,
		))
	}
}

// Builds the CFG and runs region verification with optional arena-kill checking.
func xaAirVCheckRegionsExt(fn any, orderedVars any, checkArenaP any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	blkidx := xaAirFnBlkidx(fn)
	cfg := xaAirVBuildCfgLoop(
		blocks,
		0,
		nb,
		blkidx,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
	)
	return xaAirVCheckRegionsCfg(fn, orderedVars, checkArenaP, nth(1, cfg), errs)
}

// Runs full catch/arena region and arena-kill verification on a function.
func xaAirVCheckRegions(fn any, orderedVars any, errs any) any {
	return xaAirVCheckRegionsExt(fn, orderedVars, true, errs)
}

// Tests whether any var operand in an argument list is present in a taint or tracking map.
func xaAirVArgsAnyInMapP(args any, m any) any {
	if (args == nil) {
		return nil
	} else {
		a := alHead(args)
		if (alEq(xaAirVOpTag(a), alSym("var")) && alTruthy(xaSbHasP(xaAirVOpArg1(a), m))) {
			return true
		} else {
			return xaAirVArgsAnyInMapP(alTail(args), m)
		}
	}
}

// Tests whether an instruction introduces or propagates a raw heap ptr (l.addr/l.alloc or tainted ptr input).
func xaAirVInstDefinesHeapPtrP(inst any, hptrs any) any {
	dsts := xaAirInstDsts(inst)
	opstr := alStr(xaAirInstOp(inst))
	if (dsts == nil) {
		return nil
	} else if (alEqual(opstr, "l.addr") || alEqual(opstr, "l.alloc") || alEqual(opstr, "l.alloc.fill")) {
		return true
	} else if alTruthy(xaAirVTypeIsP(xaAirVDstType(alHead(dsts)), "ptr")) {
		return xaAirVArgsAnyInMapP(xaAirInstArgs(inst), hptrs)
	} else {
		return nil
	}
}

// Scans a block's instructions to taint newly defined heap-derived ptr SSA values.
func xaAirVHeapPtrInsts(insts any, i any, n any, m any, changed any) any {
	if (i >= n) {
		return alCons(m, changed)
	} else {
		inst := xaAirVInstAt(insts, i)
		dsts := xaAirInstDsts(inst)
		if (pairp(dsts) && alTruthy(xaAirVInstDefinesHeapPtrP(inst, m))) {
			dnm := xaAirVDstName(alHead(dsts))
			if (!(alTruthy(xaSbHasP(dnm, m)))) {
				return xaAirVHeapPtrInsts(insts, alWrap((i + 1)), n, xaSbPut(dnm, true, m), true)
			} else {
				return xaAirVHeapPtrInsts(insts, alWrap((i + 1)), n, m, changed)
			}
		} else {
			return xaAirVHeapPtrInsts(insts, alWrap((i + 1)), n, m, changed)
		}
	}
}

// Propagates heap-pointer taint from CFG edge arguments into successor block parameters.
func xaAirVHeapPtrEdgeParams(argOps any, params any, hptrs any, changed any) any {
	if ((argOps == nil) || (params == nil)) {
		return alCons(hptrs, changed)
	} else {
		aop := alHead(argOps)
		pname := xaAirVParamName(alHead(params))
		if (alEq(xaAirVOpTag(aop), alSym("var")) &&
			alTruthy(xaSbHasP(xaAirVOpArg1(aop), hptrs)) &&
			(!(alTruthy(xaSbHasP(pname, hptrs))))) {
			return xaAirVHeapPtrEdgeParams(alTail(argOps), alTail(params), xaSbPut(pname, true, hptrs), true)
		} else {
			return xaAirVHeapPtrEdgeParams(alTail(argOps), alTail(params), hptrs, changed)
		}
	}
}

// Propagates heap-pointer taint along all outgoing CFG edges of a block.
func xaAirVHeapPtrPropEdges(edges any, blocks any, hptrs any, changed any) any {
	if (edges == nil) {
		return alCons(hptrs, changed)
	} else {
		ed := alHead(edges)
		tb := alHead(ed)
		tparams := xaAirBlkParams(xaAirVBlkAt(blocks, tb))
		res := xaAirVHeapPtrEdgeParams(nth(1, ed), tparams, hptrs, changed)
		return xaAirVHeapPtrPropEdges(alTail(edges), blocks, alHead(res), alTail(res))
	}
}

// Iterates heap-pointer taint propagation over all blocks and edges until fixpoint.
func xaAirVHeapPtrFixpoint(blocks any, b any, nb any, edgesM any, hptrs any, changed any) any {
	if (b >= nb) {
		if (changed == nil) {
			return hptrs
		} else {
			return xaAirVHeapPtrFixpoint(blocks, 0, nb, edgesM, hptrs, nil)
		}
	} else {
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		r1 := xaAirVHeapPtrInsts(insts, 0, xaAirVNinsts(insts), hptrs, changed)
		edges := xaSbGetVal(b, edgesM)
		r2 := xaAirVHeapPtrPropEdges(edges, blocks, alHead(r1), alTail(r1))
		return xaAirVHeapPtrFixpoint(blocks, alWrap((b + 1)), nb, edgesM, alHead(r2), alTail(r2))
	}
}

// Computes the set of all SSA ptr values that may point into the GC-managed heap.
func xaAirVComputeHeapPtrs(blocks any, edgesM any) any {
	return xaAirVHeapPtrFixpoint(blocks, 0, xaAirVNblks(blocks), edgesM, map[any]any{}, nil)
}

// Lists low-level store/atomic opcodes that bypass the GC write barrier and require a young base for val stores.
func xaAirVWbOpP(opstr any) any {
	return (alEqual(opstr, "l.store") ||
		alEqual(opstr, "l.storex") ||
		alEqual(opstr, "l.store.rel") ||
		alEqual(opstr, "l.store.sc") ||
		alEqual(opstr, "l.cas") ||
		alEqual(opstr, "l.xchg") ||
		alEqual(opstr, "v.store"))
}

// Extracts the stored value operand(s) from a barrier-less store, l.xchg, or l.cas instruction.
func xaAirVWbValOps(opstr any, args any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	if (alEqual(opstr, "l.store") ||
		alEqual(opstr, "l.store.rel") ||
		alEqual(opstr, "l.store.sc") ||
		alEqual(opstr, "l.xchg")) {
		if (pairp(rem) && pairp(alTail(alTail(rem)))) {
			return []any{nth(2, rem)}
		} else {
			return nil
		}
	} else if alEqual(opstr, "l.cas") {
		if (pairp(rem) && pairp(alTail(alTail(alTail(rem))))) {
			return []any{nth(2, rem), nth(3, rem)}
		} else {
			return nil
		}
	} else if (alEqual(opstr, "l.storex") || alEqual(opstr, "v.store")) {
		if pairp(rem) {
			return []any{alHead(reverse(rem))}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Tests whether any operand in a list has GC-managed val type.
func xaAirVAnyOpIsValP(ops any, valtbl any) any {
	if (ops == nil) {
		return nil
	} else if alTruthy(xaAirVTypeIsP(xaAirVOpType(alHead(ops), valtbl), "val")) {
		return true
	} else {
		return xaAirVAnyOpIsValP(alTail(ops), valtbl)
	}
}

// Rejects barrier-less val stores into a val or heap-ptr base not provably young (requiring l.store.wb).
func xaAirVCheckWbInst(inst any, valtbl any, hptrs any, yset any, emitP any, fnName any, blkName any, errs any) any {
	if (emitP == nil) {
		return errs
	} else {
		opstr := alStr(xaAirInstOp(inst))
		if (xaAirVWbOpP(opstr) == nil) {
			return errs
		} else {
			args := xaAirInstArgs(inst)
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
			rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
			baseOp := func() any { if pairp(rem) { return alHead(rem) }; return nil }()
			valOps := xaAirVWbValOps(opstr, args)
			isValStore := alOr(xaAirVTypeIsP(mty, "val"), func() any { return xaAirVAnyOpIsValP(valOps, valtbl) })
			if ((isValStore == nil) || (!(alEq(xaAirVOpTag(baseOp), alSym("var"))))) {
				return errs
			} else {
				bname := xaAirVOpArg1(baseOp)
				bty := xaAirVValType(bname, valtbl)
				needsYoung := alOr(xaAirVTypeIsP(bty, "val"), func() any { return xaSbHasP(bname, hptrs) })
				if (alTruthy(needsYoung) && (!(alTruthy(xaSbHasP(bname, yset))))) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						xaAirInstSrc(inst),
						xaCat4(
							"Plain ",
							opstr,
							" of val into non-young base ",
							alCat(alStr(bname), " (requires l.store.wb)"),
						),
					)
				} else {
					return errs
				}
			}
		}
	}
}

// Tests whether an h.refine operand list attempts to assert the young fact.
func xaAirVArgsHaveYoungFactP(args any) any {
	if (args == nil) {
		return nil
	} else {
		a := alHead(args)
		if (alEq(xaAirVOpTag(a), alSym("imm-fact")) && alEqual(alStr(xaAirVOpArg1(a)), "young")) {
			return true
		} else {
			return xaAirVArgsHaveYoungFactP(alTail(args))
		}
	}
}

// Rejects destinations carrying a young fact not backed by the verifier's recomputed young set.
func xaAirVCheckYoungDsts(dsts any, opstr any, args any, valtbl any, instFacts any, yset any, emitP any, fnName any, blkName any, src any, errs any) any {
	if ((emitP == nil) || (dsts == nil)) {
		return errs
	} else {
		dname := xaAirVDstName(alHead(dsts))
		vfacts := xaAirVValFacts(dname, valtbl)
		hasY := alOr(
			xaAirVHasFactP(vfacts, "young"),
			func() any {
				return alOr(
					xaAirVHasFactP(instFacts, "young"),
					func() any {
						return alAnd(alEqual(opstr, "h.refine"), func() any { return xaAirVArgsHaveYoungFactP(args) })
					},
				)
			},
		)
		if (alTruthy(hasY) && (!(alTruthy(xaSbHasP(dname, yset))))) {
			return xaAirVCheckYoungDsts(
				alTail(dsts),
				opstr,
				args,
				valtbl,
				instFacts,
				yset,
				emitP,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat("Value ", alCat(alStr(dname), " carries young fact but is not provably young")),
				),
			)
		} else {
			return xaAirVCheckYoungDsts(
				alTail(dsts),
				opstr,
				args,
				valtbl,
				instFacts,
				yset,
				emitP,
				fnName,
				blkName,
				src,
				errs,
			)
		}
	}
}

// Recomputes provably young values through a block, killing at safepoints/arenas and birthing on small l.alloc.
func xaAirVStepYoungInsts(insts any, i any, n any, yset any, valtbl any, hptrs any, fnMap any, privP any, emitP any, fnName any, blkName any, errs any) any {
	if (i >= n) {
		return alCons(yset, errs)
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		args := xaAirInstArgs(inst)
		dsts := xaAirInstDsts(inst)
		ifacts := xaAirInstFacts(inst)
		src := xaAirInstSrc(inst)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		e1 := func() any { if alTruthy(privP) { return errs }; return xaAirVCheckWbInst(inst, valtbl, hptrs, yset, emitP, fnName, blkName, errs) }()
		killsY := alOr(
			xaAirVSafepointOpP(inst, opstr, flags, fnMap, privP),
			func() any {
				return ((!((flags & 96) == 0)) || alEqual(opstr, "h.arena.enter") || alEqual(opstr, "h.arena.exit"))
			},
		)
		y1 := func() any { if alTruthy(killsY) { return map[any]any{} }; return yset }()
		y2 := func() any {
			if (alEqual(opstr, "l.alloc") || alEqual(opstr, "l.alloc.fill")) {
				if (pairp(dsts) && pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-i"))) {
					sz := xaAirVOpArg1(alHead(args))
					if ((sz > 0) && (sz <= xaAirYoungMax()) && (alMod(sz, 8) == 0)) {
						return xaSbPut(xaAirVDstName(alHead(dsts)), true, y1)
					} else {
						return y1
					}
				} else {
					return y1
				}
			} else if alEqual(opstr, "l.tag") {
				if (pairp(dsts) &&
					pairp(args) &&
					alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
					alTruthy(xaSbHasP(xaAirVOpArg1(alHead(args)), y1))) {
					return xaSbPut(xaAirVDstName(alHead(dsts)), true, y1)
				} else {
					return y1
				}
			} else {
				return xaAirVSetDelDsts(dsts, y1)
			}
		}()
		e2 := xaAirVCheckYoungDsts(dsts, opstr, args, valtbl, ifacts, y2, emitP, fnName, blkName, src, e1)
		return xaAirVStepYoungInsts(
			insts,
			alWrap((i + 1)),
			n,
			y2,
			valtbl,
			hptrs,
			fnMap,
			privP,
			emitP,
			fnName,
			blkName,
			e2,
		)
	}
}

// Propagates provably young membership from CFG edge arguments to successor block parameters.
func xaAirVYoungEdgeParams(argOps any, params any, yout any, m any) any {
	if ((argOps == nil) || (params == nil)) {
		return m
	} else {
		aop := alHead(argOps)
		pname := xaAirVParamName(alHead(params))
		if (alEq(xaAirVOpTag(aop), alSym("var")) && alTruthy(xaSbHasP(xaAirVOpArg1(aop), yout))) {
			return xaAirVYoungEdgeParams(alTail(argOps), alTail(params), yout, xaSbPut(pname, true, m))
		} else {
			return xaAirVYoungEdgeParams(alTail(argOps), alTail(params), yout, m)
		}
	}
}

// Computes the must-be-young set at block entry by intersecting incoming edges (emptying on handler edges).
func xaAirVYoungMeetIn(inEdges any, bparams any, youtM any, orderedVars any, acc any, hasAny any) any {
	if (inEdges == nil) {
		if alTruthy(hasAny) {
			return acc
		} else {
			return map[any]any{}
		}
	} else {
		ed := alHead(inEdges)
		pred := alHead(ed)
		argOps := nth(1, ed)
		handlerP := nth(2, ed)
		ph := xaSbGet(pred, youtM)
		if (ph == nil) {
			return xaAirVYoungMeetIn(alTail(inEdges), bparams, youtM, orderedVars, acc, hasAny)
		} else if alTruthy(handlerP) {
			return map[any]any{}
		} else {
			py := alTail(ph)
			cleanPy := xaAirVSetDelParams(bparams, py)
			edgeY := xaAirVYoungEdgeParams(argOps, bparams, py, cleanPy)
			if (hasAny == nil) {
				return xaAirVYoungMeetIn(alTail(inEdges), bparams, youtM, orderedVars, edgeY, true)
			} else {
				return xaAirVYoungMeetIn(
					alTail(inEdges),
					bparams,
					youtM,
					orderedVars,
					xaAirVSetInter(acc, edgeY, orderedVars),
					true,
				)
			}
		}
	}
}

// Tests whether a block's instruction sequence contains any non-tail call instruction.
func xaAirVBlkHasCatchCallP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		opstr := alStr(xaAirInstOp(xaAirVInstAt(insts, i)))
		if alTruthy(xaAirVAnyCallOpP(opstr)) {
			return true
		} else {
			return xaAirVBlkHasCatchCallP(insts, alWrap((i + 1)), n)
		}
	}
}

// Forward must-analysis worklist computing provably young entry and exit sets across reachable blocks.
func xaAirVYoungDfLoop(wl any, inWl any, blocks any, succsM any, inEdgesM any, yinM any, youtM any, valtbl any, hptrs any, fnMap any, privP any, orderedVars any) any {
	if (wl == nil) {
		return alCons(yinM, youtM)
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		blk := xaAirVBlkAt(blocks, b)
		bparams := xaAirBlkParams(blk)
		newYin := func() any {
			if (b == 0) {
				return map[any]any{}
			} else {
				ies := xaSbGetVal(b, inEdgesM)
				return xaAirVYoungMeetIn(ies, bparams, youtM, orderedVars, nil, nil)
			}
		}()
		oldYinH := xaSbGet(b, yinM)
		oldYoutH := xaSbGet(b, youtM)
		needRun := ((oldYoutH == nil) ||
			(oldYinH == nil) ||
			(!(alTruthy(xaAirVSetEqP(alTail(oldYinH), newYin, orderedVars)))))
		if (needRun == nil) {
			return xaAirVYoungDfLoop(
				remWl,
				remIwl,
				blocks,
				succsM,
				inEdgesM,
				yinM,
				youtM,
				valtbl,
				hptrs,
				fnMap,
				privP,
				orderedVars,
			)
		} else {
			insts := xaAirBlkInsts(blk)
			sres := xaAirVStepYoungInsts(
				insts,
				0,
				xaAirVNinsts(insts),
				newYin,
				valtbl,
				hptrs,
				fnMap,
				privP,
				nil,
				nil,
				nil,
				nil,
			)
			newYout := alHead(sres)
			succs := xaSbGetVal(b, succsM)
			wp := func() any { if ((oldYoutH == nil) || (!(alTruthy(xaAirVSetEqP(alTail(oldYoutH), newYout, orderedVars))))) { return xaAirVWlPushList(succs, remWl, remIwl) }; return alCons(remWl, remIwl) }()
			return xaAirVYoungDfLoop(
				alHead(wp),
				alTail(wp),
				blocks,
				succsM,
				inEdgesM,
				xaSbPut(b, newYin, yinM),
				xaSbPut(b, newYout, youtM),
				valtbl,
				hptrs,
				fnMap,
				privP,
				orderedVars,
			)
		}
	}
}

// Rejects block parameters carrying a young fact that does not hold on all incoming paths.
func xaAirVCheckYoungBlkParams(params any, yin any, valtbl any, fnName any, blkName any, errs any) any {
	if (params == nil) {
		return errs
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		pfacts := xaAirVParamFacts(p)
		vfacts := xaAirVValFacts(nm, valtbl)
		hasY := alOr(xaAirVHasFactP(pfacts, "young"), func() any { return xaAirVHasFactP(vfacts, "young") })
		if (alTruthy(hasY) && (!(alTruthy(xaSbHasP(nm, yin))))) {
			return xaAirVCheckYoungBlkParams(
				alTail(params),
				yin,
				valtbl,
				fnName,
				blkName,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					nil,
					alCat("Parameter ", alCat(alStr(nm), " carries young fact but is not provably young on all paths")),
				),
			)
		} else {
			return xaAirVCheckYoungBlkParams(alTail(params), yin, valtbl, fnName, blkName, errs)
		}
	}
}

// Emits young-fact and write-barrier violations across all blocks using converged young entry sets.
func xaAirVYoungEmitBlks(blocks any, b any, nb any, rpoNum any, yinM any, valtbl any, hptrs any, fnMap any, privP any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		yin := func() any {
			if (!(alTruthy(xaSbHasP(b, rpoNum)))) {
				return map[any]any{}
			} else {
				h := xaSbGet(b, yinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			}
		}()
		e1 := xaAirVCheckYoungBlkParams(xaAirBlkParams(blk), yin, valtbl, fnName, bname, errs)
		insts := xaAirBlkInsts(blk)
		sres := xaAirVStepYoungInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			yin,
			valtbl,
			hptrs,
			fnMap,
			privP,
			true,
			fnName,
			bname,
			e1,
		)
		return xaAirVYoungEmitBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			rpoNum,
			yinM,
			valtbl,
			hptrs,
			fnMap,
			privP,
			fnName,
			alTail(sres),
		)
	}
}

// Runs the young recomputation dataflow pass and checks young facts and write-barrier invariants.
func xaAirVCheckYoungAndWb(fn any, rpo any, rpoNum any, succsM any, inEdgesM any, hptrs any, fnMap any, privP any, orderedVars any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	valtbl := xaAirFnValtbl(fn)
	fnName := xaAirFnName(fn)
	winit := xaAirVWlInitLoop(rpo, nil, map[any]any{})
	dfres := xaAirVYoungDfLoop(
		alHead(winit),
		alTail(winit),
		blocks,
		succsM,
		inEdgesM,
		map[any]any{},
		map[any]any{},
		valtbl,
		hptrs,
		fnMap,
		privP,
		orderedVars,
	)
	return xaAirVYoungEmitBlks(
		blocks,
		0,
		nb,
		rpoNum,
		alHead(dfres),
		valtbl,
		hptrs,
		fnMap,
		privP,
		fnName,
		errs,
	)
}

// Reports Rule P1 violations when an instruction or terminator reads a raw ptr poisoned by a safepoint.
func xaAirVCheckP1Vars(vars any, poisoned any, emitP any, fnName any, blkName any, src any, errs any) any {
	if ((emitP == nil) || (vars == nil)) {
		return errs
	} else {
		vn := alHead(vars)
		if (!(alTruthy(xaSbHasP(vn, poisoned)))) {
			return xaAirVCheckP1Vars(alTail(vars), poisoned, emitP, fnName, blkName, src, errs)
		} else {
			return xaAirVCheckP1Vars(
				alTail(vars),
				poisoned,
				emitP,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat("Rule P1 violation: ptr ", alCat(alStr(vn), " used after a safepoint")),
				),
			)
		}
	}
}

// Reports Rule P1 violations when a live heap ptr is passed to a safepointing external or closure call.
func xaAirVCheckP1CallPtrs(vars any, defd any, emitP any, opstr any, fnName any, blkName any, src any, errs any) any {
	if ((emitP == nil) || (vars == nil)) {
		return errs
	} else {
		vn := alHead(vars)
		if (!(alTruthy(xaSbHasP(vn, defd)))) {
			return xaAirVCheckP1CallPtrs(alTail(vars), defd, emitP, opstr, fnName, blkName, src, errs)
		} else {
			return xaAirVCheckP1CallPtrs(
				alTail(vars),
				defd,
				emitP,
				opstr,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4("Rule P1 violation: live heap ptr ", alStr(vn), " passed to safepointing ", opstr),
				),
			)
		}
	}
}

// Marks all currently live ptr variables in defd as poisoned upon crossing a GC safepoint.
func xaAirVPoisonAll(keys any, defd any, poisoned any) any {
	if (keys == nil) {
		return poisoned
	} else {
		k := alHead(keys)
		if (!(alTruthy(xaSbHasP(k, defd)))) {
			return xaAirVPoisonAll(alTail(keys), defd, poisoned)
		} else {
			return xaAirVPoisonAll(alTail(keys), defd, xaSbPut(k, true, poisoned))
		}
	}
}

// Records newly defined ptr-typed instruction destinations into the live defd set.
func xaAirVAddPtrDsts(dsts any, defd any) any {
	if (dsts == nil) {
		return defd
	} else {
		d := alHead(dsts)
		nd := func() any { if alTruthy(xaAirVTypeIsP(xaAirVDstType(d), "ptr")) { return xaSbPut(xaAirVDstName(d), true, defd) }; return defd }()
		return xaAirVAddPtrDsts(alTail(dsts), nd)
	}
}

// Propagates safepoint poisoning to ptr destinations derived from already-poisoned operands.
func xaAirVPoisonPtrDsts(dsts any, poisoned any) any {
	if (dsts == nil) {
		return poisoned
	} else {
		d := alHead(dsts)
		np := func() any { if alTruthy(xaAirVTypeIsP(xaAirVDstType(d), "ptr")) { return xaSbPut(xaAirVDstName(d), true, poisoned) }; return poisoned }()
		return xaAirVPoisonPtrDsts(alTail(dsts), np)
	}
}

// Rule P1 pseudo-root standing for every memory word that may hold a stored raw ptr: a safepoint poisons it like a
// live SSA ptr, and a ptr reloaded from memory afterwards inherits that poison ("(mem)" is never an AIR SSA name).
func xaAirVP1MemKey() any {
	return "(mem)"
}

// True when a store or atomic writes a live SSA ptr (a member of `defd`) into memory.
func xaAirVP1StoresPtrP(opstr any, args any, defd any) any {
	return alAnd(
		xaAirVPtrMemStoreOpP(opstr),
		func() any {
			return func() any {
				v := xaAirVLastArg(args)
				return alAnd(alEq(xaAirVOpTag(v), alSym("var")), func() any { return xaSbHasP(xaAirVOpArg1(v), defd) })
			}()
		},
	)
}

// Abstractly executes Rule P1 across a block, poisoning raw ptrs at safepoints and snapshotting catch edges.
func xaAirVStepP1Insts(insts any, i any, n any, rstk any, defd any, poisoned any, fnMap any, privP any, orderedVars any, blkidx any, emitP any, fnName any, blkName any, errs any, handlerStates any) any {
	if (i >= n) {
		return []any{rstk, defd, poisoned, errs, handlerStates}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		args := xaAirInstArgs(inst)
		dsts := xaAirInstDsts(inst)
		src := xaAirInstSrc(inst)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		ivars := xaAirVInstVars(inst)
		e1 := xaAirVCheckP1Vars(ivars, poisoned, emitP, fnName, blkName, src, errs)
		spP := xaAirVIsSafepointP(inst, fnMap, privP)
		isCall := xaAirVAnyCallOpP(opstr)
		calleeKnown := alAnd(
			(alEqual(opstr, "call") || alEqual(opstr, "call.u")),
			func() any {
				return func() any {
					cn := xaAirVCalleeName(args)
					return alAnd((!(cn == nil)), func() any { return xaSbHasP(cn, fnMap) })
				}()
			},
		)
		e2 := func() any { if (alTruthy(spP) && alTruthy(isCall) && (calleeKnown == nil)) { return xaAirVCheckP1CallPtrs(ivars, defd, emitP, opstr, fnName, blkName, src, e1) }; return e1 }()
		p1 := func() any { if alTruthy(spP) { return func() any { if ((defd == nil) || (alLen(defd) == 0)) { return poisoned }; return xaAirVPoisonAll(mapKeys(defd), defd, poisoned) }() }; return poisoned }()
		p2 := xaAirVSetDelDsts(dsts, p1)
		defdBase := func() any { if alTruthy(spP) { return map[any]any{} }; return defd }()
		d0 := xaAirVAddPtrDsts(dsts, defdBase)
		d1 := func() any { if alTruthy(xaAirVP1StoresPtrP(opstr, args, defd)) { return xaSbPut(xaAirVP1MemKey(), true, d0) }; return d0 }()
		p3 := func() any {
			if (alTruthy(xaAirVArgsAnyInMapP(args, poisoned)) ||
				(alTruthy(xaAirVPtrMemLoadOpP(opstr)) && alTruthy(xaSbHasP(xaAirVP1MemKey(), poisoned)))) {
				return xaAirVPoisonPtrDsts(dsts, p2)
			} else {
				return p2
			}
		}()
		cf := xaAirVStackCatchFrame(rstk)
		isCe := ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter"))
		needHs := alOr(
			isCe,
			func() any {
				return alAnd(
					(!(cf == nil)),
					func() any {
						return alAnd((!(nth(1, cf) == nil)), func() any { return isCall })
					},
				)
			},
		)
		p3Catch := func() any { if alTruthy(needHs) { return func() any { if ((d1 == nil) || (alLen(d1) == 0)) { return p3 }; return xaAirVPoisonAll(mapKeys(d1), d1, p3) }() }; return p3 }()
		hs1 := func() any {
			if ((!(cf == nil)) && (!(nth(1, cf) == nil)) && alTruthy(isCall)) {
				hid := nth(1, cf)
				return alCons([]any{[]any{[]any{hid, nil, true}}, d1, p3Catch}, handlerStates)
			} else {
				return handlerStates
			}
		}()
		if alTruthy(isCe) {
			hes := xaAirVInstHandlerEdgesArgs(args, blkidx, nil)
			hid := func() any { if pairp(hes) { return alHead(alHead(hes)) }; return nil }()
			hs2 := alCons([]any{hes, d1, p3Catch}, hs1)
			nr := alCons([]any{alSym("catch"), hid, 0, 0}, rstk)
			return xaAirVStepP1Insts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				d1,
				p3,
				fnMap,
				privP,
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e2,
				hs2,
			)
		} else if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) {
			nr := func() any { if (pairp(rstk) && pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) { return alTail(rstk) }; return rstk }()
			return xaAirVStepP1Insts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				d1,
				p3,
				fnMap,
				privP,
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e2,
				hs1,
			)
		} else if ((!((flags & 32) == 0)) || alEqual(opstr, "h.arena.enter")) {
			return xaAirVStepP1Insts(
				insts,
				alWrap((i + 1)),
				n,
				alCons(alSym("arena"), rstk),
				d1,
				p3,
				fnMap,
				privP,
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e2,
				hs1,
			)
		} else if ((!((flags & 64) == 0)) || alEqual(opstr, "h.arena.exit")) {
			nr := func() any { if (pairp(rstk) && alEq(alHead(rstk), alSym("arena"))) { return alTail(rstk) }; return rstk }()
			return xaAirVStepP1Insts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				d1,
				p3,
				fnMap,
				privP,
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e2,
				hs1,
			)
		} else {
			return xaAirVStepP1Insts(
				insts,
				alWrap((i + 1)),
				n,
				rstk,
				d1,
				p3,
				fnMap,
				privP,
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e2,
				hs1,
			)
		}
	}
}

// Transfers live and poisoned ptr status from CFG edge arguments to successor block parameters.
func xaAirVP1EdgeParams(argOps any, params any, dout any, pout any, dacc any, pacc any) any {
	if ((argOps == nil) || (params == nil)) {
		return alCons(dacc, pacc)
	} else {
		aop := alHead(argOps)
		pname := xaAirVParamName(alHead(params))
		if alEq(xaAirVOpTag(aop), alSym("var")) {
			anm := xaAirVOpArg1(aop)
			d2 := func() any { if (!(alTruthy(xaSbHasP(anm, dout)))) { return dacc }; return xaSbPut(pname, true, dacc) }()
			p2 := func() any { if (!(alTruthy(xaSbHasP(anm, pout)))) { return pacc }; return xaSbPut(pname, true, pacc) }()
			return xaAirVP1EdgeParams(alTail(argOps), alTail(params), dout, pout, d2, p2)
		} else {
			return xaAirVP1EdgeParams(alTail(argOps), alTail(params), dout, pout, dacc, pacc)
		}
	}
}

// Propagates Rule P1 defd and poisoned sets along outgoing CFG edges, enqueuing successors on growth.
func xaAirVP1PropEdges(edges any, dout any, pout any, blocks any, dinM any, pinM any, wl any, inWl any, orderedVars any) any {
	if (edges == nil) {
		return []any{dinM, pinM, wl, inWl}
	} else {
		ed := alHead(edges)
		tb := alHead(ed)
		argOps := nth(1, ed)
		tblk := xaAirVBlkAt(blocks, tb)
		tparams := xaAirBlkParams(tblk)
		dclean := xaAirVSetDelParams(tparams, dout)
		pclean := xaAirVSetDelParams(tparams, pout)
		ep := xaAirVP1EdgeParams(argOps, tparams, dout, pout, dclean, pclean)
		edgeD := alHead(ep)
		edgeP := alTail(ep)
		oldDh := xaSbGet(tb, dinM)
		oldPh := xaSbGet(tb, pinM)
		seenP := (!(oldDh == nil))
		newD := func() any { if (seenP == nil) { return edgeD }; return xaAirVSetUnion(alTail(oldDh), edgeD, orderedVars) }()
		newP := func() any { if (seenP == nil) { return edgeP }; return xaAirVSetUnion(alTail(oldPh), edgeP, orderedVars) }()
		changed := alOr(
			(seenP == nil),
			func() any {
				return alOr(
					xaAirVSetGrewP(alTail(oldDh), newD),
					func() any {
						return xaAirVSetGrewP(alTail(oldPh), newP)
					},
				)
			},
		)
		wp := func() any { if alTruthy(changed) { return xaAirVWlPush(tb, wl, inWl) }; return alCons(wl, inWl) }()
		return xaAirVP1PropEdges(
			alTail(edges),
			dout,
			pout,
			blocks,
			xaSbPut(tb, newD, dinM),
			xaSbPut(tb, newP, pinM),
			alHead(wp),
			alTail(wp),
			orderedVars,
		)
	}
}

// Propagates mid-block catch/call Rule P1 states (with live ptrs poisoned) to handler targets.
func xaAirVP1PropHandlers(hstates any, blkidx any, blocks any, dinM any, pinM any, wl any, inWl any, orderedVars any) any {
	if (hstates == nil) {
		return []any{dinM, pinM, wl, inWl}
	} else {
		hs := alHead(hstates)
		raw := alHead(hs)
		hedges := func() any { if (pairp(raw) && pairp(alHead(raw)) && numberp(alHead(alHead(raw)))) { return raw }; return xaAirVInstHandlerEdgesArgs(raw, blkidx, nil) }()
		res := xaAirVP1PropEdges(hedges, nth(1, hs), nth(2, hs), blocks, dinM, pinM, wl, inWl, orderedVars)
		return xaAirVP1PropHandlers(
			alTail(hstates),
			blkidx,
			blocks,
			alHead(res),
			nth(1, res),
			nth(2, res),
			nth(3, res),
			orderedVars,
		)
	}
}

// Forward fixpoint dataflow computing live and safepoint-poisoned ptr sets across reachable blocks.
func xaAirVP1DfLoop(wl any, inWl any, blocks any, blkidx any, rstackM any, dinM any, pinM any, fnMap any, privP any, orderedVars any) any {
	if (wl == nil) {
		return alCons(dinM, pinM)
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		di := func() any {
			h := xaSbGet(b, dinM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		pi := func() any {
			h := xaSbGet(b, pinM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		sres := xaAirVStepP1Insts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			di,
			pi,
			fnMap,
			privP,
			orderedVars,
			blkidx,
			nil,
			nil,
			nil,
			nil,
			nil,
		)
		orstk := alHead(sres)
		dout := nth(1, sres)
		pout := nth(2, sres)
		hstates0 := nth(4, sres)
		term := xaAirBlkTerm(blk)
		cf := xaAirVStackCatchFrame(orstk)
		hstates := func() any {
			if ((!(term == nil)) &&
				(!(cf == nil)) &&
				(!(nth(1, cf) == nil)) &&
				alEqual(alStr(xaAirTermOp(term)), "h.catch-ret")) {
				dkeys := func() any { if ((dout == nil) || (alLen(dout) == 0)) { return nil }; return mapKeys(dout) }()
				return alCons([]any{[]any{[]any{nth(1, cf), nil, true}}, dout, xaAirVPoisonAll(dkeys, dout, pout)}, hstates0)
			} else {
				return hstates0
			}
		}()
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		r1 := xaAirVP1PropEdges(tedges, dout, pout, blocks, dinM, pinM, remWl, remIwl, orderedVars)
		r2 := xaAirVP1PropHandlers(
			hstates,
			blkidx,
			blocks,
			alHead(r1),
			nth(1, r1),
			nth(2, r1),
			nth(3, r1),
			orderedVars,
		)
		return xaAirVP1DfLoop(
			nth(2, r2),
			nth(3, r2),
			blocks,
			blkidx,
			rstackM,
			alHead(r2),
			nth(1, r2),
			fnMap,
			privP,
			orderedVars,
		)
	}
}

// Determines whether a tailcall terminator may trigger GC, honoring callee effects and privileged nogc.
func xaAirVTailcallSafepointP(term any, fnMap any, privP any) any {
	opstr := alStr(xaAirTermOp(term))
	args := xaAirTermArgs(term)
	attrs := xaAirTermAttrs(term)
	if (alEqual(opstr, "tailcall") || alEqual(opstr, "tailcall.u")) {
		cname := xaAirVCalleeName(args)
		if (cname == nil) {
			return true
		} else {
			callee := xaSbGetVal(cname, fnMap)
			if (callee == nil) {
				return true
			} else {
				ceff := xaAirFnEffects(callee)
				if (ceff == nil) {
					return nil
				} else {
					return (!((ceff & 28) == 0))
				}
			}
		}
	} else if alEqual(opstr, "tailcall.clo") {
		return true
	} else if alEqual(opstr, "tailcall.rt") {
		ng := xaAirVGetAttr(attrs, "nogc")
		aeres := xaAirVAttrEffMask(attrs, 0, nil)
		if (alTruthy(privP) && (!(ng == nil)) && (!(alTail(ng) == nil)) && ((alTail(aeres) & 28) == 0)) {
			return nil
		} else {
			return true
		}
	} else {
		return nil
	}
}

// Emits final Rule P1 diagnostics for instructions and terminators across all blocks.
func xaAirVP1EmitBlks(blocks any, b any, nb any, rpoNum any, rstackM any, dinM any, pinM any, blkidx any, fnMap any, privP any, orderedVars any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		reach := xaSbHasP(b, rpoNum)
		di := func() any {
			if alTruthy(reach) {
				h := xaSbGet(b, dinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			} else {
				return map[any]any{}
			}
		}()
		pi := func() any {
			if alTruthy(reach) {
				h := xaSbGet(b, pinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			} else {
				return map[any]any{}
			}
		}()
		sres := xaAirVStepP1Insts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			di,
			pi,
			fnMap,
			privP,
			orderedVars,
			blkidx,
			true,
			fnName,
			bname,
			errs,
			nil,
		)
		dout := nth(1, sres)
		pout := nth(2, sres)
		e1 := nth(3, sres)
		term := xaAirBlkTerm(blk)
		if (term == nil) {
			return xaAirVP1EmitBlks(
				blocks,
				alWrap((b + 1)),
				nb,
				rpoNum,
				rstackM,
				dinM,
				pinM,
				blkidx,
				fnMap,
				privP,
				orderedVars,
				fnName,
				e1,
			)
		} else {
			tvars := xaAirVTermVars(term)
			e2 := xaAirVCheckP1Vars(tvars, pout, true, fnName, bname, xaAirTermSrc(term), e1)
			tcOp := alStr(xaAirTermOp(term))
			tcKnown := alAnd(
				(alEqual(tcOp, "tailcall") || alEqual(tcOp, "tailcall.u")),
				func() any {
					return func() any {
						cn := xaAirVCalleeName(xaAirTermArgs(term))
						return alAnd((!(cn == nil)), func() any { return xaSbHasP(cn, fnMap) })
					}()
				},
			)
			e3 := func() any { if ((tcKnown == nil) && alTruthy(xaAirVTailcallSafepointP(term, fnMap, privP))) { return xaAirVCheckP1CallPtrs(tvars, dout, true, tcOp, fnName, bname, xaAirTermSrc(term), e2) }; return e2 }()
			return xaAirVP1EmitBlks(
				blocks,
				alWrap((b + 1)),
				nb,
				rpoNum,
				rstackM,
				dinM,
				pinM,
				blkidx,
				fnMap,
				privP,
				orderedVars,
				fnName,
				e3,
			)
		}
	}
}

// Maps a numeric heap header kind byte (8, 16, 24, 32, 48, or default) to its 3-bit runtime pointer tag.
func xaAirVHdrKindTag(kind any) any {
	if (kind == 8) {
		return 1
	} else if (kind == 16) {
		return 2
	} else if (kind == 24) {
		return 3
	} else if (kind == 32) {
		return 4
	} else if (kind == 48) {
		return 6
	} else {
		return 5
	}
}

// Validates that an allocation header's low kind byte matches a defined heap object kind.
func xaAirVHdrKindValidP(kind any) any {
	return ((kind == 8) ||
		(kind == 16) ||
		(kind == 24) ||
		(kind == 32) ||
		(kind == 40) ||
		(kind == 48) ||
		(kind == 56) ||
		(kind == 72) ||
		(kind == 88) ||
		(kind == 104) ||
		(kind == 120) ||
		(kind == 136) ||
		(kind == 152) ||
		(kind == 168) ||
		(kind == 176) ||
		(kind == 184) ||
		(kind == 200) ||
		(kind == 216) ||
		(kind == 208) ||
		(kind == 232) ||
		(kind == 248))
}

// Identifies heap object header kinds that contain at least one GC-traced `val` field.
func xaAirVHdrKindHasValP(kind any) any {
	return ((kind == 8) ||
		(kind == 24) ||
		(kind == 32) ||
		(kind == 40) ||
		(kind == 104) ||
		(kind == 120) ||
		(kind == 152) ||
		(kind == 168) ||
		(kind == 176) ||
		(kind == 200) ||
		(kind == 232))
}

// Validates that an allocation byte size satisfies the exact or minimum size rule for a heap header kind.
func xaAirVHdrKindSizeOkP(kind any, sz any) any {
	if (kind == 8) {
		return (sz == 24)
	} else if ((kind == 40) || (kind == 72) || (kind == 216)) {
		return (sz == 16)
	} else if ((kind == 168) || (kind == 176)) {
		return (sz == 24)
	} else if ((kind == 24) || (kind == 200)) {
		return (sz == 32)
	} else if (kind == 48) {
		return (sz >= 24)
	} else if (kind == 32) {
		return (sz >= 40)
	} else if (kind == 208) {
		return (sz >= 56)
	} else if ((kind == 16) ||
		(kind == 56) ||
		(kind == 88) ||
		(kind == 104) ||
		(kind == 120) ||
		(kind == 136) ||
		(kind == 152) ||
		(kind == 184) ||
		(kind == 232) ||
		(kind == 248)) {
		return (sz >= 16)
	} else {
		return nil
	}
}

// Identifies internal runtime header kinds whose allocation is restricted to privileged modules.
func xaAirVHdrKindPrivAllocP(kind any) any {
	return ((kind == 24) ||
		(kind == 32) ||
		(kind == 168) ||
		(kind == 176) ||
		(kind == 200) ||
		(kind == 208) ||
		(kind == 232))
}

// Identifies header kinds with non-`val` payload fields that cannot be initialized solely via `l.alloc.fill`.
func xaAirVHdrKindNoFillP(kind any) any {
	return alOr(xaAirVHdrKindPrivAllocP(kind), func() any { return ((kind == 120) || (kind == 152)) })
}

// Checks whether a byte range `[off, off + width)` overlaps any GC-traced `val` field for a header kind and size.
func xaAirVHdrRangeHitsValP(kind any, hsz any, off any, width any) any {
	end := (off + width)
	if (kind == 8) {
		return ((off < 24) && (end > 8))
	} else if ((kind == 24) ||
		(kind == 40) ||
		(kind == 120) ||
		(kind == 152) ||
		(kind == 176) ||
		(kind == 200)) {
		return ((off < 16) && (end > 8))
	} else if (kind == 168) {
		return ((off < 24) && (end > 16))
	} else if (kind == 32) {
		return ((off < hsz) && (end > 32))
	} else if ((kind == 104) || (kind == 232)) {
		return ((off < hsz) && (end > 16))
	} else {
		return nil
	}
}

// Extracts the destination base-pointer operand from bulk, indexed, vector, or atomic write ops, or nil.
func xaAirVWriteBaseOp(opstr any, args any) any {
	if (alEqual(opstr, "l.memset") || alEqual(opstr, "l.memcpy")) {
		if pairp(args) {
			return alHead(args)
		} else {
			return nil
		}
	} else if (alEqual(opstr, "l.storex") ||
		alEqual(opstr, "v.store") ||
		alEqual(opstr, "l.cas") ||
		alEqual(opstr, "l.xadd") ||
		alEqual(opstr, "l.xchg")) {
		rem := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type"))) { return alTail(args) }; return args }()
		if pairp(rem) {
			return alHead(rem)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Generates an 8-byte-stepped list of field byte offsets up to a size limit for init checking.
func xaAirVSeqOffs(off any, lim any, acc any) any {
	if (off >= lim) {
		return reverse(acc)
	} else {
		return xaAirVSeqOffs(alWrap((off + 8)), lim, alCons(off, acc))
	}
}

// Computes required val field offsets to initialize before l.tag (or fill-only for large variable objects).
func xaAirVReqInitOffsets(hdr any) any {
	if ((hdr == nil) || (!numberp(hdr)) || (hdr < 0) || (!(alMod(hdr, 8) == 0))) {
		return nil
	} else {
		kind := alMod(hdr, 256)
		sz := alDiv((hdr - alMod(hdr, 256)), 256)
		if (kind == 8) {
			return []any{8, 16}
		} else if (kind == 24) {
			return []any{8}
		} else if (kind == 40) {
			return []any{8}
		} else if (kind == 120) {
			return []any{8}
		} else if (kind == 152) {
			return []any{8}
		} else if (kind == 168) {
			return []any{16}
		} else if (kind == 176) {
			return []any{8}
		} else if (kind == 200) {
			return []any{8}
		} else if (kind == 32) {
			if (sz > 4096) {
				return []any{alSym("fill-only")}
			} else if (sz >= 40) {
				return xaAirVSeqOffs(32, sz, nil)
			} else {
				return nil
			}
		} else if ((kind == 104) || (kind == 232)) {
			if (sz > 4096) {
				return []any{alSym("fill-only")}
			} else if (sz >= 24) {
				return xaAirVSeqOffs(16, sz, nil)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Verifies that every required val field offset of an l.alloc pointer was initialized before l.tag.
func xaAirVCheckReqOffs(req any, wmap any, anyP any, pname any, fnName any, blkName any, src any, errs any) any {
	if (alTruthy(anyP) || (req == nil)) {
		return errs
	} else if alEq(alHead(req), alSym("fill-only")) {
		return xaAirVPushErr(
			errs,
			fnName,
			blkName,
			src,
			alCat("Large variable-size val allocation ", alCat(alStr(pname), " requires l.alloc.fill before l.tag")),
		)
	} else {
		off := alHead(req)
		if (!(alTruthy(xaSbHasP(off, wmap)))) {
			return xaAirVCheckReqOffs(
				alTail(req),
				wmap,
				anyP,
				pname,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4(
						"l.alloc ptr ",
						alStr(pname),
						" missing val l.store init at offset ",
						xaCat3(alStr(off), " before l.tag", ""),
					),
				),
			)
		} else {
			return xaAirVCheckReqOffs(alTail(req), wmap, anyP, pname, fnName, blkName, src, errs)
		}
	}
}

// Emits diagnostics for any l.alloc pointers left untagged at a safepoint, catch edge, or exit.
func xaAirVEmitUntaggedErrs(keys any, untagged any, msgSfx any, fnName any, blkName any, src any, errs any) any {
	if (keys == nil) {
		return errs
	} else {
		k := alHead(keys)
		if (!(alTruthy(xaSbHasP(k, untagged)))) {
			return xaAirVEmitUntaggedErrs(alTail(keys), untagged, msgSfx, fnName, blkName, src, errs)
		} else {
			return xaAirVEmitUntaggedErrs(
				alTail(keys),
				untagged,
				msgSfx,
				fnName,
				blkName,
				src,
				xaAirVPushErr(errs, fnName, blkName, src, xaCat3("l.alloc result ", alStr(k), msgSfx)),
			)
		}
	}
}

// Validates constant l.alloc/l.alloc.fill size alignment, header kind validity, and header/size agreement.
func xaAirVCheckAllocImmArgs(opstr any, args any, valtbl any, dataMap any, privP any, fnName any, blkName any, src any, errs any) any {
	a0 := func() any { if pairp(args) { return nth(0, args) }; return nil }()
	a1 := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
	a2 := func() any { if (pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) { return nth(2, args) }; return nil }()
	isFill := alEqual(opstr, "l.alloc.fill")
	fillValP := alAnd(isFill, func() any { return xaAirVOpIsValP(a2, valtbl, dataMap) })
	hasSz := alEq(xaAirVOpTag(a0), alSym("imm-i"))
	sz := func() any { if alTruthy(hasSz) { return xaAirVOpArg1(a0) }; return nil }()
	e1 := func() any {
		if (alTruthy(hasSz) && ((sz < 8) || (!(alMod(sz, 8) == 0)))) {
			return xaAirVPushErr(
				errs,
				fnName,
				blkName,
				src,
				alCat(opstr, " constant size must be >= 8 and 8-byte aligned"),
			)
		} else {
			return errs
		}
	}()
	hasHdr := alEq(xaAirVOpTag(a1), alSym("imm-i"))
	hdr := func() any { if alTruthy(hasHdr) { return xaAirVOpArg1(a1) }; return nil }()
	if (hasHdr == nil) {
		if (privP == nil) {
			return xaAirVPushErr(
				e1,
				fnName,
				blkName,
				src,
				alCat(opstr, " requires constant header in unprivileged mode"),
			)
		} else {
			return e1
		}
	} else if ((hdr < 0) || (!(alMod(hdr, 8) == 0))) {
		return xaAirVPushErr(
			e1,
			fnName,
			blkName,
			src,
			alCat(opstr, " constant header must be >= 0 and multiple of 8"),
		)
	} else {
		kind := alMod(hdr, 256)
		hsz := alDiv((hdr - kind), 256)
		ea := func() any {
			if alTruthy(xaAirVHdrKindValidP(kind)) {
				return e1
			} else {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					alCat(opstr, alCat(" unknown header kind ", alStr(kind))),
				)
			}
		}()
		ea2 := func() any {
			if (alTruthy(xaAirVHdrKindValidP(kind)) && (!(alTruthy(xaAirVHdrKindSizeOkP(kind, hsz))))) {
				return xaAirVPushErr(
					ea,
					fnName,
					blkName,
					src,
					xaCat4(opstr, " header kind ", alStr(kind), alCat(" invalid size ", alStr(hsz))),
				)
			} else {
				return ea
			}
		}()
		eb := func() any {
			if (alTruthy(hasSz) && (!(hsz == sz))) {
				return xaAirVPushErr(
					ea2,
					fnName,
					blkName,
					src,
					xaCat4(opstr, " header size ", alStr(hsz), alCat(" does not match alloc size ", alStr(sz))),
				)
			} else if ((hasSz == nil) && (privP == nil)) {
				return xaAirVPushErr(
					ea2,
					fnName,
					blkName,
					src,
					alCat(opstr, " with constant header requires matching constant size"),
				)
			} else {
				return ea2
			}
		}()
		ec := func() any {
			if ((privP == nil) && alTruthy(xaAirVHdrKindPrivAllocP(kind))) {
				return xaAirVPushErr(
					eb,
					fnName,
					blkName,
					src,
					xaCat4(opstr, " on header kind ", alStr(kind), " requires privileged module"),
				)
			} else if ((privP == nil) && alTruthy(isFill) && alTruthy(xaAirVHdrKindNoFillP(kind))) {
				return xaAirVPushErr(
					eb,
					fnName,
					blkName,
					src,
					alCat("l.alloc.fill not allowed on mixed-layout header kind ", alStr(kind)),
				)
			} else {
				return eb
			}
		}()
		if (alTruthy(isFill) &&
			(!alTruthy(fillValP)) &&
			(alTruthy(xaAirVHdrKindHasValP(kind)) || (!(xaAirVReqInitOffsets(hdr) == nil)))) {
			return xaAirVPushErr(
				ec,
				fnName,
				blkName,
				src,
				alCat("l.alloc.fill on GC-scanned header kind ", alCat(alStr(kind), " requires tagged val fill operand")),
			)
		} else if ((privP == nil) &&
			alTruthy(isFill) &&
			alTruthy(fillValP) &&
			(!alTruthy(xaAirVHdrKindHasValP(kind)))) {
			return xaAirVPushErr(
				ec,
				fnName,
				blkName,
				src,
				alCat("l.alloc.fill with tagged val fill not allowed on raw header kind ", alStr(kind)),
			)
		} else {
			return ec
		}
	}
}

// Validates writes to an untagged unprivileged allocation before `l.tag`, blocking header/OOB/raw-into-val stores.
func xaAirVCheckUntaggedStore(opstr any, args any, st any, valtbl any, dataMap any, privP any, fnName any, blkName any, src any, emitP any, errs any) any {
	mops := xaAirVMemOperands(args)
	mty := nth(0, mops)
	offOp := nth(2, mops)
	valOp := nth(3, mops)
	vty := xaAirVOpType(valOp, valtbl)
	valStoreOk := alAnd(
		alOr(
			alEqual(opstr, "l.store.wb"),
			func() any {
				return alOr((mty == nil), func() any { return xaAirVTypeIsP(mty, "val") })
			},
		),
		func() any {
			return xaAirVOpIsValP(valOp, valtbl, dataMap)
		},
	)
	hdr := alHead(st)
	wmap := nth(1, st)
	pref := nth(2, st)
	hasHdr := (numberp(hdr) && (hdr >= 0) && (alMod(hdr, 8) == 0))
	kind := func() any { if alTruthy(hasHdr) { return alMod(hdr, 256) }; return -1 }()
	hsz := func() any { if alTruthy(hasHdr) { return alDiv((hdr - kind), 256) }; return 0 }()
	tb := func() any {
		if (!(mty == nil)) {
			return xaAirTypeBytes(mty)
		} else if (!(vty == nil)) {
			return xaAirTypeBytes(vty)
		} else {
			return 8
		}
	}()
	sw := func() any { if (tb > 0) { return tb }; return 8 }()
	if (!(alEq(xaAirVOpTag(offOp), alSym("imm-i")))) {
		e1 := func() any {
			if (alTruthy(emitP) && (privP == nil)) {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat(opstr, " to untagged l.alloc ptr requires constant offset"),
				)
			} else {
				return errs
			}
		}()
		return alCons(st, e1)
	} else {
		off := xaAirVOpArg1(offOp)
		if ((privP == nil) && alTruthy(hasHdr) && ((off < 8) || ((off + sw) > hsz))) {
			e1 := func() any {
				if alTruthy(emitP) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						xaCat4(opstr, " to untagged l.alloc ptr offset ", alStr(off), " out of payload bounds"),
					)
				} else {
					return errs
				}
			}()
			return alCons(st, e1)
		} else if (alTruthy(hasHdr) && alTruthy(xaAirVHdrRangeHitsValP(kind, hsz, off, sw))) {
			if (alTruthy(valStoreOk) && (sw == 8) && (alMod(off, 8) == 0)) {
				return alCons([]any{hdr, xaSbPut(off, true, wmap), pref}, errs)
			} else {
				e1 := func() any {
					if (alTruthy(emitP) && (privP == nil)) {
						return xaAirVPushErr(
							errs,
							fnName,
							blkName,
							src,
							xaCat4(
								opstr,
								" non-val or unaligned write to GC-scanned offset ",
								alStr(off),
								" of untagged l.alloc ptr",
							),
						)
					} else {
						return errs
					}
				}()
				return alCons([]any{hdr, xaAirVSetDel(off, wmap), pref}, e1)
			}
		} else if ((privP == nil) && alTruthy(hasHdr) && (kind == 104) && (off < 16)) {
			if ((off == 8) &&
				(sw == 8) &&
				alTruthy(xaAirVTypeIsP(vty, "i64")) &&
				alEq(xaAirVOpTag(valOp), alSym("imm-i")) &&
				(xaAirVOpArg1(valOp) >= 0) &&
				(xaAirVOpArg1(valOp) <= alDiv((hsz - 16), 8))) {
				return alCons([]any{hdr, xaSbPut(alSym("vec-len-ok"), true, wmap), pref}, errs)
			} else {
				e1 := func() any {
					if alTruthy(emitP) {
						return xaAirVPushErr(
							errs,
							fnName,
							blkName,
							src,
							alCat(opstr, " to untagged vec length at offset 8 must be constant i64 in 0..(sz-16)/8"),
						)
					} else {
						return errs
					}
				}()
				return alCons([]any{hdr, xaAirVSetDel(alSym("vec-len-ok"), wmap), pref}, e1)
			}
		} else if alTruthy(valStoreOk) {
			return alCons([]any{hdr, xaSbPut(off, true, wmap), pref}, errs)
		} else {
			return alCons(st, errs)
		}
	}
}

// Steps through one block tracking untagged `l.alloc` pointers and checking pre-`l.tag` init and safepoint safety.
func xaAirVStepAllocInsts(insts any, i any, n any, rstk any, untagged any, valtbl any, dataMap any, fnMap any, privP any, orderedVars any, emitP any, fnName any, blkName any, errs any) any {
	if (i >= n) {
		return []any{rstk, untagged, errs}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		args := xaAirInstArgs(inst)
		dsts := xaAirInstDsts(inst)
		src := xaAirInstSrc(inst)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		spP := xaAirVIsSafepointP(inst, fnMap, privP)
		if (alEqual(opstr, "l.alloc") || alEqual(opstr, "l.alloc.fill")) {
			e0 := func() any { if alTruthy(emitP) { return xaAirVCheckAllocImmArgs(opstr, args, valtbl, dataMap, privP, fnName, blkName, src, errs) }; return errs }()
			e1 := func() any {
				if (alTruthy(emitP) && (alLen(untagged) > 0)) {
					return xaAirVEmitUntaggedErrs(
						orderedVars,
						untagged,
						" not tagged with l.tag before safepoint",
						fnName,
						blkName,
						src,
						e0,
					)
				} else {
					return e0
				}
			}()
			u1 := func() any { if alTruthy(spP) { return map[any]any{} }; return untagged }()
			hdr := func() any { if (pairp(args) && pairp(alTail(args)) && alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) { return xaAirVOpArg1(nth(1, args)) }; return nil }()
			prefilled := alAnd(
				alEqual(opstr, "l.alloc.fill"),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return alAnd(
								pairp(alTail(args)),
								func() any {
									return alAnd(
										pairp(alTail(alTail(args))),
										func() any {
											return xaAirVOpIsValP(nth(2, args), valtbl, dataMap)
										},
									)
								},
							)
						},
					)
				},
			)
			u2 := func() any { if pairp(dsts) { return xaSbPut(xaAirVDstName(alHead(dsts)), []any{hdr, map[any]any{}, prefilled}, u1) }; return u1 }()
			return xaAirVStepAllocInsts(
				insts,
				alWrap((i + 1)),
				n,
				rstk,
				u2,
				valtbl,
				dataMap,
				fnMap,
				privP,
				orderedVars,
				emitP,
				fnName,
				blkName,
				e1,
			)
		} else if (alEqual(opstr, "l.store") ||
			alEqual(opstr, "l.store.rel") ||
			alEqual(opstr, "l.store.sc") ||
			alEqual(opstr, "l.store.wb")) {
			mops := xaAirVMemOperands(args)
			baseOp := nth(1, mops)
			bnm := func() any { if alEq(xaAirVOpTag(baseOp), alSym("var")) { return xaAirVOpArg1(baseOp) }; return nil }()
			st := func() any { if (bnm == nil) { return nil }; return xaSbGetVal(bnm, untagged) }()
			if (st == nil) {
				return xaAirVStepAllocInsts(
					insts,
					alWrap((i + 1)),
					n,
					rstk,
					untagged,
					valtbl,
					dataMap,
					fnMap,
					privP,
					orderedVars,
					emitP,
					fnName,
					blkName,
					errs,
				)
			} else {
				sr := xaAirVCheckUntaggedStore(
					opstr,
					args,
					st,
					valtbl,
					dataMap,
					privP,
					fnName,
					blkName,
					src,
					emitP,
					errs,
				)
				u1 := xaSbPut(bnm, alHead(sr), untagged)
				return xaAirVStepAllocInsts(
					insts,
					alWrap((i + 1)),
					n,
					rstk,
					u1,
					valtbl,
					dataMap,
					fnMap,
					privP,
					orderedVars,
					emitP,
					fnName,
					blkName,
					alTail(sr),
				)
			}
		} else if alEqual(opstr, "l.tag") {
			pOp := func() any { if pairp(args) { return alHead(args) }; return nil }()
			tOp := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
			pname := func() any { if alEq(xaAirVOpTag(pOp), alSym("var")) { return xaAirVOpArg1(pOp) }; return nil }()
			st := func() any { if (pname == nil) { return nil }; return xaSbGetVal(pname, untagged) }()
			e1 := func() any {
				if ((emitP == nil) || (st == nil)) {
					return errs
				} else {
					hdr := alHead(st)
					eTag := func() any {
						if (numberp(hdr) && (hdr >= 0) && (alMod(hdr, 8) == 0) && alEq(xaAirVOpTag(tOp), alSym("imm-i"))) {
							kind := alMod(hdr, 256)
							expTg := xaAirVHdrKindTag(kind)
							gotTg := xaAirVOpArg1(tOp)
							if (gotTg == expTg) {
								return errs
							} else {
								return xaAirVPushErr(
									errs,
									fnName,
									blkName,
									src,
									xaCat5(
										"l.tag tag ",
										alStr(gotTg),
										" does not match header kind ",
										alStr(kind),
										alCat(" (expected ", alCat(alStr(expTg), ")")),
									),
								)
							}
						} else {
							return errs
						}
					}()
					eVlen := func() any {
						if ((privP == nil) &&
							numberp(hdr) &&
							(hdr >= 0) &&
							(alMod(hdr, 8) == 0) &&
							(alMod(hdr, 256) == 104) &&
							(!(alTruthy(xaSbHasP(alSym("vec-len-ok"), nth(1, st)))))) {
							return xaAirVPushErr(
								eTag,
								fnName,
								blkName,
								src,
								alCat("vec allocation ", alCat(alStr(pname), " missing valid i64 length store at offset 8 before l.tag")),
							)
						} else {
							return eTag
						}
					}()
					req := func() any { if alTruthy(nth(2, st)) { return nil }; return xaAirVReqInitOffsets(hdr) }()
					return xaAirVCheckReqOffs(req, nth(1, st), nth(2, st), pname, fnName, blkName, src, eVlen)
				}
			}()
			u1 := func() any { if (pname == nil) { return untagged }; return xaAirVSetDel(pname, untagged) }()
			return xaAirVStepAllocInsts(
				insts,
				alWrap((i + 1)),
				n,
				rstk,
				u1,
				valtbl,
				dataMap,
				fnMap,
				privP,
				orderedVars,
				emitP,
				fnName,
				blkName,
				e1,
			)
		} else {
			wbase := func() any { if (alTruthy(emitP) && (privP == nil)) { return xaAirVWriteBaseOp(opstr, args) }; return nil }()
			e0 := func() any {
				if ((!(wbase == nil)) &&
					alEq(xaAirVOpTag(wbase), alSym("var")) &&
					alTruthy(xaSbHasP(xaAirVOpArg1(wbase), untagged))) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						xaCat3("Illegal ", opstr, " on untagged l.alloc ptr before l.tag"),
					)
				} else {
					return errs
				}
			}()
			isCe := ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter"))
			inCatch := (!(xaAirVStackCatchFrame(rstk) == nil))
			isCatchCall := alAnd(inCatch, func() any { return xaAirVAnyCallOpP(opstr) })
			e1 := func() any {
				if (alTruthy(emitP) &&
					(alTruthy(spP) || alTruthy(isCe) || alTruthy(isCatchCall)) &&
					(alLen(untagged) > 0)) {
					return xaAirVEmitUntaggedErrs(
						orderedVars,
						untagged,
						func() any { if (alTruthy(isCe) || alTruthy(isCatchCall)) { return " not tagged with l.tag before catch handler edge" }; return " not tagged with l.tag before safepoint" }(),
						fnName,
						blkName,
						src,
						e0,
					)
				} else {
					return e0
				}
			}()
			nr := func() any {
				if alTruthy(isCe) {
					return alCons([]any{alSym("catch"), nil, 0, 0}, rstk)
				} else if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) {
					if (pairp(rstk) && pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) {
						return alTail(rstk)
					} else {
						return rstk
					}
				} else if ((!((flags & 32) == 0)) || alEqual(opstr, "h.arena.enter")) {
					return alCons(alSym("arena"), rstk)
				} else if ((!((flags & 64) == 0)) || alEqual(opstr, "h.arena.exit")) {
					if (pairp(rstk) && alEq(alHead(rstk), alSym("arena"))) {
						return alTail(rstk)
					} else {
						return rstk
					}
				} else {
					return rstk
				}
			}()
			u1 := func() any { if alTruthy(spP) { return map[any]any{} }; return xaAirVSetDelDsts(dsts, untagged) }()
			return xaAirVStepAllocInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				u1,
				valtbl,
				dataMap,
				fnMap,
				privP,
				orderedVars,
				emitP,
				fnName,
				blkName,
				e1,
			)
		}
	}
}

// Intersects two initialized-offset maps so only offsets written on all incoming paths stay proven.
func xaAirVAllocMergeWmapLoop(offs any, w1 any, w2 any, acc any) any {
	if (offs == nil) {
		return acc
	} else {
		off := alHead(offs)
		if (alTruthy(xaSbHasP(off, w1)) && alTruthy(xaSbHasP(off, w2))) {
			return xaAirVAllocMergeWmapLoop(alTail(offs), w1, w2, xaSbPut(off, true, acc))
		} else {
			return xaAirVAllocMergeWmapLoop(alTail(offs), w1, w2, acc)
		}
	}
}

// Tests equality between two initialized-offset sets for allocation dataflow convergence.
func xaAirVAllocWmapEqP(w1 any, w2 any) any {
	n1 := alLen(w1)
	n2 := alLen(w2)
	if (!(n1 == n2)) {
		return nil
	} else if (n1 == 0) {
		return true
	} else {
		return (alLen(xaAirVAllocMergeWmapLoop(mapKeys(w1), w1, w2, map[any]any{})) == n1)
	}
}

// Merges two (hdr wmap prefilled) tracking records for the same untagged allocation at a CFG join.
func xaAirVAllocMergeOne(st1 any, st2 any) any {
	hdr := func() any { if alEqual(alHead(st1), alHead(st2)) { return alHead(st1) }; return nil }()
	w1 := nth(1, st1)
	w2 := nth(1, st2)
	w := xaAirVAllocMergeWmapLoop(mapKeys(w1), w1, w2, map[any]any{})
	anyp := alAnd(nth(2, st1), func() any { return nth(2, st2) })
	return []any{hdr, w, anyp}
}

// Joins two untagged-allocation maps at a merge point, combining records for shared pointers.
func xaAirVAllocMergeLoop(keys any, u1 any, u2 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		s1 := xaSbGetVal(k, u1)
		s2 := xaSbGetVal(k, u2)
		if ((s1 == nil) && (s2 == nil)) {
			return xaAirVAllocMergeLoop(alTail(keys), u1, u2, acc)
		} else if (s1 == nil) {
			return xaAirVAllocMergeLoop(alTail(keys), u1, u2, xaSbPut(k, s2, acc))
		} else if (s2 == nil) {
			return xaAirVAllocMergeLoop(alTail(keys), u1, u2, xaSbPut(k, s1, acc))
		} else {
			return xaAirVAllocMergeLoop(alTail(keys), u1, u2, xaSbPut(k, xaAirVAllocMergeOne(s1, s2), acc))
		}
	}
}

// Checks key-by-key equality between two untagged-allocation tracking maps of equal size.
func xaAirVAllocEqLoop(keys any, u1 any, u2 any) any {
	if (keys == nil) {
		return true
	} else {
		k := alHead(keys)
		s1 := xaSbGetVal(k, u1)
		s2 := xaSbGetVal(k, u2)
		if ((s1 == nil) && (s2 == nil)) {
			return xaAirVAllocEqLoop(alTail(keys), u1, u2)
		} else if ((s1 == nil) || (s2 == nil)) {
			return nil
		} else {
			if (alEqual(alHead(s1), alHead(s2)) &&
				alEqual(nth(2, s1), nth(2, s2)) &&
				alTruthy(xaAirVAllocWmapEqP(nth(1, s1), nth(1, s2)))) {
				return xaAirVAllocEqLoop(alTail(keys), u1, u2)
			} else {
				return nil
			}
		}
	}
}

// Tests whether two untagged-allocation maps are identical for fixpoint termination.
func xaAirVAllocEqP(u1 any, u2 any, orderedVars any) any {
	n1 := func() any { if (u1 == nil) { return 0 }; return alLen(u1) }()
	n2 := func() any { if (u2 == nil) { return 0 }; return alLen(u2) }()
	if (!(n1 == n2)) {
		return nil
	} else if (n1 == 0) {
		return true
	} else {
		return xaAirVAllocEqLoop(mapKeys(u1), u1, u2)
	}
}

// Transfers untagged-allocation tracking state from CFG edge arguments into successor block parameters.
func xaAirVAllocEdgeParams(argOps any, params any, uout any, acc any) any {
	if ((argOps == nil) || (params == nil)) {
		return acc
	} else {
		aop := alHead(argOps)
		pname := xaAirVParamName(alHead(params))
		if alEq(xaAirVOpTag(aop), alSym("var")) {
			st := xaSbGetVal(xaAirVOpArg1(aop), uout)
			if (st == nil) {
				return xaAirVAllocEdgeParams(alTail(argOps), alTail(params), uout, acc)
			} else {
				return xaAirVAllocEdgeParams(alTail(argOps), alTail(params), uout, xaSbPut(pname, st, acc))
			}
		} else {
			return xaAirVAllocEdgeParams(alTail(argOps), alTail(params), uout, acc)
		}
	}
}

// Propagates untagged-allocation tracking across outgoing CFG edges, enqueuing successors on changes.
func xaAirVAllocPropEdges(edges any, uout any, blocks any, uinM any, wl any, inWl any, orderedVars any) any {
	if (edges == nil) {
		return []any{uinM, wl, inWl}
	} else {
		ed := alHead(edges)
		tb := alHead(ed)
		argOps := nth(1, ed)
		tparams := xaAirBlkParams(xaAirVBlkAt(blocks, tb))
		uclean := xaAirVSetDelParams(tparams, uout)
		edgeU := xaAirVAllocEdgeParams(argOps, tparams, uout, uclean)
		oldH := xaSbGet(tb, uinM)
		newU := func() any {
			if (oldH == nil) {
				return edgeU
			} else if ((alTail(oldH) == nil) || (alLen(alTail(oldH)) == 0)) {
				return edgeU
			} else if ((edgeU == nil) || (alLen(edgeU) == 0)) {
				return alTail(oldH)
			} else {
				return xaAirVAllocMergeLoop(mapKeys(edgeU), alTail(oldH), edgeU, alTail(oldH))
			}
		}()
		changed := ((oldH == nil) || (!(alTruthy(xaAirVAllocEqP(alTail(oldH), newU, orderedVars)))))
		wp := func() any { if alTruthy(changed) { return xaAirVWlPush(tb, wl, inWl) }; return alCons(wl, inWl) }()
		return xaAirVAllocPropEdges(
			alTail(edges),
			uout,
			blocks,
			xaSbPut(tb, newU, uinM),
			alHead(wp),
			alTail(wp),
			orderedVars,
		)
	}
}

// Forward fixpoint dataflow tracking untagged l.alloc pointers and initialized offsets across blocks.
func xaAirVAllocDfLoop(wl any, inWl any, blocks any, blkidx any, rstackM any, uinM any, valtbl any, dataMap any, fnMap any, privP any, orderedVars any) any {
	if (wl == nil) {
		return uinM
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		ui := func() any {
			h := xaSbGet(b, uinM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		sres := xaAirVStepAllocInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			ui,
			valtbl,
			dataMap,
			fnMap,
			privP,
			orderedVars,
			nil,
			nil,
			nil,
			nil,
		)
		uout := nth(1, sres)
		term := xaAirBlkTerm(blk)
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		r1 := xaAirVAllocPropEdges(tedges, uout, blocks, uinM, remWl, remIwl, orderedVars)
		return xaAirVAllocDfLoop(
			nth(1, r1),
			nth(2, r1),
			blocks,
			blkidx,
			rstackM,
			alHead(r1),
			valtbl,
			dataMap,
			fnMap,
			privP,
			orderedVars,
		)
	}
}

// Identifies function-exiting terminators (ret, trap, h.catch-ret, tailcalls) where untagged allocs are forbidden.
func xaAirVAllocExitTermP(top any) any {
	return alOr(
		alEqual(top, "ret"),
		func() any {
			return alOr(
				alEqual(top, "trap"),
				func() any {
					return alOr(alEqual(top, "h.catch-ret"), func() any { return xaAirVTailcallOpP(top) })
				},
			)
		},
	)
}

// Emits final allocation-initialization and untagged-pointer diagnostics across all blocks.
func xaAirVAllocEmitBlks(blocks any, b any, nb any, rpoNum any, rstackM any, uinM any, valtbl any, dataMap any, fnMap any, privP any, orderedVars any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		ui := func() any {
			if (!(alTruthy(xaSbHasP(b, rpoNum)))) {
				return map[any]any{}
			} else {
				h := xaSbGet(b, uinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			}
		}()
		sres := xaAirVStepAllocInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			ui,
			valtbl,
			dataMap,
			fnMap,
			privP,
			orderedVars,
			true,
			fnName,
			bname,
			errs,
		)
		uout := nth(1, sres)
		e1 := nth(2, sres)
		term := xaAirBlkTerm(blk)
		if ((!(term == nil)) &&
			alTruthy(xaAirVAllocExitTermP(alStr(xaAirTermOp(term)))) &&
			(alLen(uout) > 0)) {
			return xaAirVAllocEmitBlks(
				blocks,
				alWrap((b + 1)),
				nb,
				rpoNum,
				rstackM,
				uinM,
				valtbl,
				dataMap,
				fnMap,
				privP,
				orderedVars,
				fnName,
				xaAirVEmitUntaggedErrs(
					orderedVars,
					uout,
					alCat(" not tagged with l.tag before ", alStr(xaAirTermOp(term))),
					fnName,
					bname,
					xaAirTermSrc(term),
					e1,
				),
			)
		} else {
			return xaAirVAllocEmitBlks(
				blocks,
				alWrap((b + 1)),
				nb,
				rpoNum,
				rstackM,
				uinM,
				valtbl,
				dataMap,
				fnMap,
				privP,
				orderedVars,
				fnName,
				e1,
			)
		}
	}
}

// Seeds the entry block's Rule P1 live-pointer set with any ptr-typed function or entry-block parameters.
func xaAirVSeedPtrParams(params any, valtbl any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		ty := xaAirVParamType(p)
		vty := xaAirVValType(nm, valtbl)
		nacc := func() any { if (alTruthy(xaAirVTypeIsP(ty, "ptr")) || alTruthy(xaAirVTypeIsP(vty, "ptr"))) { return xaSbPut(nm, true, acc) }; return acc }()
		return xaAirVSeedPtrParams(alTail(params), valtbl, nacc)
	}
}

// Runs Rule P1 safepoint checking and/or l.alloc -> init -> l.tag verification as gated by flags.
func xaAirVCheckP1AndAllocExt(fn any, rpoNum any, rstackM any, dataMap any, fnMap any, privP any, orderedVars any, doP1 any, doAlloc any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	blkidx := xaAirFnBlkidx(fn)
	valtbl := xaAirFnValtbl(fn)
	fnName := xaAirFnName(fn)
	e1 := func() any {
		if (doP1 == nil) {
			return errs
		} else {
			p1B0In0 := xaAirVSeedPtrParams(xaAirFnParams(fn), valtbl, map[any]any{})
			p1B0In := func() any { if (nb > 0) { return xaAirVSeedPtrParams(xaAirBlkParams(xaAirVBlkAt(blocks, 0)), valtbl, p1B0In0) }; return p1B0In0 }()
			p1res := xaAirVP1DfLoop(
				[]any{0},
				xaSbPut(0, true, map[any]any{}),
				blocks,
				blkidx,
				rstackM,
				xaSbPut(0, p1B0In, map[any]any{}),
				xaSbPut(0, map[any]any{}, map[any]any{}),
				fnMap,
				privP,
				orderedVars,
			)
			return xaAirVP1EmitBlks(
				blocks,
				0,
				nb,
				rpoNum,
				rstackM,
				alHead(p1res),
				alTail(p1res),
				blkidx,
				fnMap,
				privP,
				orderedVars,
				fnName,
				errs,
			)
		}
	}()
	if (doAlloc == nil) {
		return e1
	} else {
		uinM := xaAirVAllocDfLoop(
			[]any{0},
			xaSbPut(0, true, map[any]any{}),
			blocks,
			blkidx,
			rstackM,
			xaSbPut(0, map[any]any{}, map[any]any{}),
			valtbl,
			dataMap,
			fnMap,
			privP,
			orderedVars,
		)
		return xaAirVAllocEmitBlks(
			blocks,
			0,
			nb,
			rpoNum,
			rstackM,
			uinM,
			valtbl,
			dataMap,
			fnMap,
			privP,
			orderedVars,
			fnName,
			e1,
		)
	}
}

// Runs both Rule P1 and allocation-lifecycle verification unconditionally on a function.
func xaAirVCheckP1AndAlloc(fn any, rpoNum any, rstackM any, fnMap any, privP any, orderedVars any, errs any) any {
	return xaAirVCheckP1AndAllocExt(
		fn,
		rpoNum,
		rstackM,
		map[any]any{},
		fnMap,
		privP,
		orderedVars,
		true,
		true,
		errs,
	)
}

// Tests whether an SSA variable or its h.refine root has been consumed by an in-place reuse op.
func xaAirVVarConsumedP(vn any, consumed any, valtbl any, blocks any) any {
	root := xaAirVRefineRoot(vn, valtbl, blocks, map[any]any{}, 0)
	return alOr(xaSbHasP(vn, consumed), func() any { return xaSbHasP(root, consumed) })
}

// Emits diagnostics when an instruction or terminator reads a value already consumed by a reuse op.
func xaAirVCheckConsumedVars(vars any, consumed any, valtbl any, blocks any, emitP any, fnName any, blkName any, src any, errs any) any {
	if ((emitP == nil) || (vars == nil)) {
		return errs
	} else {
		vn := alHead(vars)
		if (xaAirVVarConsumedP(vn, consumed, valtbl, blocks) == nil) {
			return xaAirVCheckConsumedVars(
				alTail(vars),
				consumed,
				valtbl,
				blocks,
				emitP,
				fnName,
				blkName,
				src,
				errs,
			)
		} else {
			return xaAirVCheckConsumedVars(
				alTail(vars),
				consumed,
				valtbl,
				blocks,
				emitP,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat("Use of consumed value ", alCat(alStr(vn), " after reuse op")),
				),
			)
		}
	}
}

// Increments root SSA use counts for each variable operand after resolving through h.refine chains.
func xaAirVIncUseVars(vars any, valtbl any, blocks any, usesM any) any {
	if (vars == nil) {
		return usesM
	} else {
		root := xaAirVRefineRoot(alHead(vars), valtbl, blocks, map[any]any{}, 0)
		cur := xaSbGetVal(root, usesM)
		nuses := xaSbPut(root, func() any { if (cur == nil) { return 1 }; return alWrap((cur + 1)) }(), usesM)
		return xaAirVIncUseVars(alTail(vars), valtbl, blocks, nuses)
	}
}

// Tallies non-h.refine root SSA uses across all instructions in a block for single-use uniqueness checks.
func xaAirVCountUsesInsts(insts any, i any, n any, valtbl any, blocks any, usesM any) any {
	if (i >= n) {
		return usesM
	} else {
		inst := xaAirVInstAt(insts, i)
		opstr := alStr(xaAirInstOp(inst))
		nuses := func() any { if alEqual(opstr, "h.refine") { return usesM }; return xaAirVIncUseVars(xaAirVInstVars(inst), valtbl, blocks, usesM) }()
		return xaAirVCountUsesInsts(insts, alWrap((i + 1)), n, valtbl, blocks, nuses)
	}
}

// Computes total root SSA use counts across all blocks' instructions and terminators in a function.
func xaAirVCountFnUses(blocks any, b any, nb any, valtbl any, usesM any) any {
	if (b >= nb) {
		return usesM
	} else {
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		u1 := xaAirVCountUsesInsts(insts, 0, xaAirVNinsts(insts), valtbl, blocks, usesM)
		term := xaAirBlkTerm(blk)
		u2 := func() any { if (term == nil) { return u1 }; return xaAirVIncUseVars(xaAirVTermVars(term), valtbl, blocks, u1) }()
		return xaAirVCountFnUses(blocks, alWrap((b + 1)), nb, valtbl, u2)
	}
}

// Verifies consuming reuse ops (unique non-constant single-use operand, no same-inst reuse) and tracks consumed roots.
func xaAirVStepConsumeInsts(insts any, i any, n any, rstk any, consumed any, valtbl any, blocks any, blkidx any, usesM any, emitP any, fnName any, blkName any, errs any, houts any) any {
	if (i >= n) {
		return []any{rstk, consumed, errs, houts}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		args := xaAirInstArgs(inst)
		dsts := xaAirInstDsts(inst)
		src := xaAirInstSrc(inst)
		e1 := xaAirVCheckConsumedVars(
			xaAirVInstVars(inst),
			consumed,
			valtbl,
			blocks,
			emitP,
			fnName,
			blkName,
			src,
			errs,
		)
		isCons := xaAirVIsConsumingP(inst)
		cargs := func() any {
			if ((alEqual(opstr, "call.rt") ||
					alEqual(opstr, "tailcall.rt") ||
					alEqual(opstr, "call") ||
					alEqual(opstr, "call.u") ||
					alEqual(opstr, "tailcall")) &&
				pairp(args) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
				return alTail(args)
			} else {
				return args
			}
		}()
		e2 := func() any {
			if (alTruthy(emitP) && alTruthy(isCons)) {
				if (pairp(cargs) && alEq(xaAirVOpTag(alHead(cargs)), alSym("var"))) {
					xnm := xaAirVOpArg1(alHead(cargs))
					ea := func() any {
						if (alTruthy(xaAirVChainHasFactLoop(xnm, "unique", valtbl, blocks, map[any]any{}, 0)) &&
							(xaAirVValConstOriginLoop(xnm, valtbl, blocks, map[any]any{}, 0) == nil)) {
							return e1
						} else {
							return xaAirVPushErr(
								e1,
								fnName,
								blkName,
								src,
								alCat("Consuming reuse op requires unique non-constant operand on ", alStr(xnm)),
							)
						}
					}()
					restVars := xaAirVCollectVarsWl(alTail(cargs), nil)
					eb := func() any {
						if alTruthy(xaAirVInListP(xnm, restVars)) {
							return xaAirVPushErr(
								ea,
								fnName,
								blkName,
								src,
								alCat("Consumed value ", alCat(alStr(xnm), " reused in same instruction args")),
							)
						} else {
							return ea
						}
					}()
					root := xaAirVRefineRoot(xnm, valtbl, blocks, map[any]any{}, 0)
					uc := func() any {
						u := xaSbGetVal(root, usesM)
						if (u == nil) {
							return 0
						} else {
							return u
						}
					}()
					if (uc > 1) {
						return xaAirVPushErr(
							eb,
							fnName,
							blkName,
							src,
							alCat("Consuming reuse op requires single-use unique operand on ", alCat(alStr(xnm), alCat(" (uses=", alCat(alStr(uc), ")")))),
						)
					} else {
						return eb
					}
				} else {
					return xaAirVPushErr(e1, fnName, blkName, src, "Consuming reuse op requires var as first operand")
				}
			} else {
				return e1
			}
		}()
		c1 := xaAirVSetDelDsts(dsts, consumed)
		c2 := func() any {
			if (alTruthy(isCons) && pairp(cargs) && alEq(xaAirVOpTag(alHead(cargs)), alSym("var"))) {
				xnm := xaAirVOpArg1(alHead(cargs))
				root := xaAirVRefineRoot(xnm, valtbl, blocks, map[any]any{}, 0)
				return xaSbPut(root, true, xaSbPut(xnm, true, c1))
			} else {
				return c1
			}
		}()
		cf := xaAirVStackCatchFrame(rstk)
		nh1 := func() any { if ((!(cf == nil)) && (!(nth(1, cf) == nil)) && alTruthy(xaAirVAnyCallOpP(opstr))) { return alCons([]any{[]any{[]any{nth(1, cf), nil, true}}, c2}, houts) }; return houts }()
		if ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter")) {
			hes := xaAirVInstHandlerEdgesArgs(args, blkidx, nil)
			hid := func() any { if pairp(hes) { return alHead(alHead(hes)) }; return nil }()
			return xaAirVStepConsumeInsts(
				insts,
				alWrap((i + 1)),
				n,
				alCons([]any{alSym("catch"), hid, 0, 0}, rstk),
				c2,
				valtbl,
				blocks,
				blkidx,
				usesM,
				emitP,
				fnName,
				blkName,
				e2,
				alCons([]any{hes, c2}, nh1),
			)
		} else if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) {
			nr := func() any { if (pairp(rstk) && pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) { return alTail(rstk) }; return rstk }()
			return xaAirVStepConsumeInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				c2,
				valtbl,
				blocks,
				blkidx,
				usesM,
				emitP,
				fnName,
				blkName,
				e2,
				nh1,
			)
		} else if ((!((flags & 32) == 0)) || alEqual(opstr, "h.arena.enter")) {
			return xaAirVStepConsumeInsts(
				insts,
				alWrap((i + 1)),
				n,
				alCons(alSym("arena"), rstk),
				c2,
				valtbl,
				blocks,
				blkidx,
				usesM,
				emitP,
				fnName,
				blkName,
				e2,
				nh1,
			)
		} else if ((!((flags & 64) == 0)) || alEqual(opstr, "h.arena.exit")) {
			nr := func() any { if (pairp(rstk) && alEq(alHead(rstk), alSym("arena"))) { return alTail(rstk) }; return rstk }()
			return xaAirVStepConsumeInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				c2,
				valtbl,
				blocks,
				blkidx,
				usesM,
				emitP,
				fnName,
				blkName,
				e2,
				nh1,
			)
		} else {
			return xaAirVStepConsumeInsts(
				insts,
				alWrap((i + 1)),
				n,
				rstk,
				c2,
				valtbl,
				blocks,
				blkidx,
				usesM,
				emitP,
				fnName,
				blkName,
				e2,
				nh1,
			)
		}
	}
}

// Propagates consumed-value status from CFG edge arguments to successor block parameters.
func xaAirVConsumeEdgeParams(argOps any, params any, cout any, valtbl any, blocks any, acc any) any {
	if ((argOps == nil) || (params == nil)) {
		return acc
	} else {
		aop := alHead(argOps)
		pname := xaAirVParamName(alHead(params))
		if (alEq(xaAirVOpTag(aop), alSym("var")) &&
			alTruthy(xaAirVVarConsumedP(xaAirVOpArg1(aop), cout, valtbl, blocks))) {
			return xaAirVConsumeEdgeParams(
				alTail(argOps),
				alTail(params),
				cout,
				valtbl,
				blocks,
				xaSbPut(pname, true, acc),
			)
		} else {
			return xaAirVConsumeEdgeParams(alTail(argOps), alTail(params), cout, valtbl, blocks, acc)
		}
	}
}

// Propagates the may-be-consumed value set along outgoing CFG edges, enqueuing successors on growth.
func xaAirVConsumeProp(edges any, cout any, blocks any, cinM any, wl any, inWl any, valtbl any, orderedVars any) any {
	if (edges == nil) {
		return []any{cinM, wl, inWl}
	} else {
		ed := alHead(edges)
		tb := alHead(ed)
		argOps := nth(1, ed)
		tparams := xaAirBlkParams(xaAirVBlkAt(blocks, tb))
		cclean := xaAirVSetDelParams(tparams, cout)
		edgeC := xaAirVConsumeEdgeParams(argOps, tparams, cout, valtbl, blocks, cclean)
		oldH := xaSbGet(tb, cinM)
		newC := func() any { if (oldH == nil) { return edgeC }; return xaAirVSetUnion(alTail(oldH), edgeC, orderedVars) }()
		changed := alOr((oldH == nil), func() any { return xaAirVSetGrewP(alTail(oldH), newC) })
		wp := func() any { if alTruthy(changed) { return xaAirVWlPush(tb, wl, inWl) }; return alCons(wl, inWl) }()
		return xaAirVConsumeProp(
			alTail(edges),
			cout,
			blocks,
			xaSbPut(tb, newC, cinM),
			alHead(wp),
			alTail(wp),
			valtbl,
			orderedVars,
		)
	}
}

// Propagates mid-block consumed sets to catch handler targets along exception edges.
func xaAirVConsumePropHandlers(houts any, blocks any, cinM any, wl any, inWl any, valtbl any, orderedVars any) any {
	if (houts == nil) {
		return []any{cinM, wl, inWl}
	} else {
		ho := alHead(houts)
		res := xaAirVConsumeProp(alHead(ho), nth(1, ho), blocks, cinM, wl, inWl, valtbl, orderedVars)
		return xaAirVConsumePropHandlers(
			alTail(houts),
			blocks,
			alHead(res),
			nth(1, res),
			nth(2, res),
			valtbl,
			orderedVars,
		)
	}
}

// Forward fixpoint dataflow computing may-be-consumed SSA values across all reachable blocks.
func xaAirVConsumeDfLoop(wl any, inWl any, blocks any, blkidx any, rstackM any, cinM any, valtbl any, orderedVars any) any {
	if (wl == nil) {
		return cinM
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		ci := func() any {
			h := xaSbGet(b, cinM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		sres := xaAirVStepConsumeInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			ci,
			valtbl,
			blocks,
			blkidx,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
		)
		orstk := alHead(sres)
		cout := nth(1, sres)
		houts0 := nth(3, sres)
		term := xaAirBlkTerm(blk)
		cf := xaAirVStackCatchFrame(orstk)
		houts := func() any {
			if ((!(term == nil)) &&
				(!(cf == nil)) &&
				(!(nth(1, cf) == nil)) &&
				alEqual(alStr(xaAirTermOp(term)), "h.catch-ret")) {
				return alCons([]any{[]any{[]any{nth(1, cf), nil, true}}, cout}, houts0)
			} else {
				return houts0
			}
		}()
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		p1 := xaAirVConsumeProp(tedges, cout, blocks, cinM, remWl, remIwl, valtbl, orderedVars)
		p2 := xaAirVConsumePropHandlers(
			houts,
			blocks,
			alHead(p1),
			nth(1, p1),
			nth(2, p1),
			valtbl,
			orderedVars,
		)
		return xaAirVConsumeDfLoop(
			nth(1, p2),
			nth(2, p2),
			blocks,
			blkidx,
			rstackM,
			alHead(p2),
			valtbl,
			orderedVars,
		)
	}
}

// Emits final use-after-consume and reuse-precondition diagnostics across all blocks.
func xaAirVConsumeEmitBlks(blocks any, b any, nb any, rpoNum any, rstackM any, cinM any, valtbl any, blkidx any, usesM any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		ci := func() any {
			if (!(alTruthy(xaSbHasP(b, rpoNum)))) {
				return map[any]any{}
			} else {
				h := xaSbGet(b, cinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			}
		}()
		sres := xaAirVStepConsumeInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			ci,
			valtbl,
			blocks,
			blkidx,
			usesM,
			true,
			fnName,
			bname,
			errs,
			nil,
		)
		cout := nth(1, sres)
		e1 := nth(2, sres)
		term := xaAirBlkTerm(blk)
		e2 := func() any {
			if (term == nil) {
				return e1
			} else {
				return xaAirVCheckConsumedVars(
					xaAirVTermVars(term),
					cout,
					valtbl,
					blocks,
					true,
					fnName,
					bname,
					xaAirTermSrc(term),
					e1,
				)
			}
		}()
		return xaAirVConsumeEmitBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			rpoNum,
			rstackM,
			cinM,
			valtbl,
			blkidx,
			usesM,
			fnName,
			e2,
		)
	}
}

// Runs consume-on-reuse dataflow and error emission using a precomputed root use-count map.
func xaAirVCheckConsumeUses(fn any, rpoNum any, rstackM any, orderedVars any, usesM any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	blkidx := xaAirFnBlkidx(fn)
	valtbl := xaAirFnValtbl(fn)
	fnName := xaAirFnName(fn)
	cinM := xaAirVConsumeDfLoop(
		[]any{0},
		xaSbPut(0, true, map[any]any{}),
		blocks,
		blkidx,
		rstackM,
		xaSbPut(0, map[any]any{}, map[any]any{}),
		valtbl,
		orderedVars,
	)
	return xaAirVConsumeEmitBlks(blocks, 0, nb, rpoNum, rstackM, cinM, valtbl, blkidx, usesM, fnName, errs)
}

// Counts root SSA uses and runs full consume-on-reuse verification on a function.
func xaAirVCheckConsume(fn any, rpoNum any, rstackM any, orderedVars any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	valtbl := xaAirFnValtbl(fn)
	usesM := xaAirVCountFnUses(blocks, 0, nb, valtbl, map[any]any{})
	return xaAirVCheckConsumeUses(fn, rpoNum, rstackM, orderedVars, usesM, errs)
}

// Converts a list of capability names or bitmasks into a combined mask, reporting unknown capabilities.
func xaAirVCapsToMask(caps any, acc any, fnName any, blkName any, src any, errs any) any {
	if (caps == nil) {
		return alCons(acc, errs)
	} else {
		c := alHead(caps)
		if numberp(c) {
			return xaAirVCapsToMask(alTail(caps), (acc | c), fnName, blkName, src, errs)
		} else {
			b := xaAirCapBit(alStr(c))
			if (numberp(b) && (!(b == 0))) {
				return xaAirVCapsToMask(alTail(caps), (acc | b), fnName, blkName, src, errs)
			} else {
				return xaAirVCapsToMask(
					alTail(caps),
					acc,
					fnName,
					blkName,
					src,
					xaAirVPushErr(errs, fnName, blkName, src, alCat("Unknown capability ", alStr(c))),
				)
			}
		}
	}
}

// Verifies each required capability in a list against a function's allowed capability set.
func xaAirVCheckReqCapList(reqs any, allowed any, fnName any, blkName any, src any, ctx any, errs any) any {
	if (reqs == nil) {
		return errs
	} else {
		r := alHead(reqs)
		if numberp(r) {
			if ((r == 0) || alTruthy(xaAirCapAllowedP(r, allowed))) {
				return xaAirVCheckReqCapList(alTail(reqs), allowed, fnName, blkName, src, ctx, errs)
			} else {
				return xaAirVCheckReqCapList(
					alTail(reqs),
					allowed,
					fnName,
					blkName,
					src,
					ctx,
					xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						xaCat4("Capability violation in ", ctx, ": requires ", alStr(r)),
					),
				)
			}
		} else if (xaAirCapBit(alStr(r)) == 0) {
			return xaAirVCheckReqCapList(
				alTail(reqs),
				allowed,
				fnName,
				blkName,
				src,
				ctx,
				xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Unknown capability ", alStr(r), " in ", ctx)),
			)
		} else if alTruthy(xaAirCapAllowedP(alStr(r), allowed)) {
			return xaAirVCheckReqCapList(alTail(reqs), allowed, fnName, blkName, src, ctx, errs)
		} else {
			return xaAirVCheckReqCapList(
				alTail(reqs),
				allowed,
				fnName,
				blkName,
				src,
				ctx,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4("Capability violation in ", ctx, ": requires ", alStr(r)),
				),
			)
		}
	}
}

// Checks whether a single capability, list, or bitmask is permitted by a function's declared capabilities.
func xaAirVCheckCapAllowed(req any, allowed any, fnName any, blkName any, src any, ctx any, errs any) any {
	if ((req == nil) || alEqual(req, 0)) {
		return errs
	} else if numberp(allowed) {
		if numberp(req) {
			if ((req == 0) || alTruthy(xaAirCapAllowedP(req, allowed))) {
				return errs
			} else {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4("Capability violation in ", ctx, ": requires ", formatSexp(req)),
				)
			}
		} else if pairp(req) {
			mr := xaAirVCapsToMask(req, 0, fnName, blkName, src, errs)
			rmask := alHead(mr)
			e1 := alTail(mr)
			if ((rmask == 0) || alTruthy(xaAirCapAllowedP(rmask, allowed))) {
				return e1
			} else {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					xaCat4("Capability violation in ", ctx, ": requires ", formatSexp(req)),
				)
			}
		} else {
			rmask := xaAirCapBit(alStr(req))
			if ((rmask == nil) || (rmask == 0)) {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4("Unknown capability ", alStr(req), " in ", ctx),
				)
			} else if alTruthy(xaAirCapAllowedP(rmask, allowed)) {
				return errs
			} else {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4("Capability violation in ", ctx, ": requires ", alStr(req)),
				)
			}
		}
	} else if pairp(req) {
		return xaAirVCheckReqCapList(req, allowed, fnName, blkName, src, ctx, errs)
	} else {
		if (xaAirCapBit(alStr(req)) == 0) {
			return xaAirVPushErr(
				errs,
				fnName,
				blkName,
				src,
				xaCat4("Unknown capability ", alStr(req), " in ", ctx),
			)
		} else if alTruthy(xaAirCapAllowedP(alStr(req), allowed)) {
			return errs
		} else {
			return xaAirVPushErr(
				errs,
				fnName,
				blkName,
				src,
				xaCat4("Capability violation in ", ctx, ": requires ", alStr(req)),
			)
		}
	}
}

// Validates (cap ...) and (caps ...) instruction/terminator attributes against the function's capabilities.
func xaAirVCheckAttrCaps(attrs any, allowed any, fnName any, blkName any, src any, opstr any, errs any, hasCap any) any {
	if (attrs == nil) {
		return alCons(hasCap, errs)
	} else {
		a := alHead(attrs)
		if (pairp(a) && alEqual(alStr(alHead(a)), "cap") && pairp(alTail(a))) {
			e1 := xaAirVCheckCapAllowed(nth(1, a), allowed, fnName, blkName, src, opstr, errs)
			return xaAirVCheckAttrCaps(alTail(attrs), allowed, fnName, blkName, src, opstr, e1, true)
		} else if (pairp(a) && alEqual(alStr(alHead(a)), "caps")) {
			e1 := xaAirVCheckCapAllowed(alTail(a), allowed, fnName, blkName, src, opstr, errs)
			return xaAirVCheckAttrCaps(
				alTail(attrs),
				allowed,
				fnName,
				blkName,
				src,
				opstr,
				e1,
				alOr(hasCap, func() any { return (!(alTail(a) == nil)) }),
			)
		} else {
			return xaAirVCheckAttrCaps(alTail(attrs), allowed, fnName, blkName, src, opstr, errs, hasCap)
		}
	}
}

// Checks privilege/capability constraints for one op or terminator and accumulates its effect bitmask.
func xaAirVCheckOpCapsEff(op any, args any, attrs any, src any, privP any, fnCaps any, fnMap any, fnName any, blkName any, usedEff any, errs any) any {
	opstr := alStr(op)
	info := xaAirOpInfo(op)
	opEff := xaAirVOpEff(info)
	opFlags := xaAirVOpFlags(info)
	aeres := xaAirVAttrEffMask(attrs, 0, nil)
	hasAttrEff := alHead(aeres)
	attrEff := alTail(aeres)
	extraCap := xaAirVOpExtraCap(info)
	ffiI2pP := alAnd(
		alEqual(opstr, "l.i64.to.ptr"),
		func() any {
			return func() any {
				ca := xaAirVGetAttr(attrs, "cap")
				return ((!(ca == nil)) && alEqual(alStr(alTail(ca)), "ffi"))
			}()
		},
	)
	e0 := func() any {
		if ((privP == nil) && (ffiI2pP == nil) && (!((opFlags & 1024) == 0))) {
			return xaAirVPushErr(
				errs,
				fnName,
				blkName,
				src,
				alCat("Privileged op ", alCat(opstr, " requires privileged module")),
			)
		} else {
			return errs
		}
	}()
	e1 := func() any {
		if alTruthy(privP) {
			return e0
		} else {
			ea := xaAirVCheckCapAllowed(extraCap, fnCaps, fnName, blkName, src, opstr, e0)
			cr := xaAirVCheckAttrCaps(attrs, fnCaps, fnName, blkName, src, opstr, ea, nil)
			hasCap := alHead(cr)
			eb := alTail(cr)
			ec := func() any {
				if (alEqual(opstr, "l.sys") && (hasCap == nil)) {
					return xaAirVPushErr(
						eb,
						fnName,
						blkName,
						src,
						"l.sys requires explicit (cap ...) attribute in non-privileged module",
					)
				} else {
					return eb
				}
			}()
			if (alEqual(opstr, "call.clo") || alEqual(opstr, "tailcall.clo") || alEqual(opstr, "h.mv.call")) {
				pa := xaAirVGetAttr(attrs, "pure")
				if ((!(pa == nil)) && (!(alTail(pa) == nil))) {
					return ec
				} else {
					return xaAirVCheckCapAllowed("dyn", fnCaps, fnName, blkName, src, opstr, ec)
				}
			} else if alEqual(opstr, "h.clo.new") {
				cname := xaAirVCalleeName(args)
				ch := func() any { if (cname == nil) { return nil }; return xaSbHasP(cname, fnMap) }()
				if (ch == nil) {
					return ec
				} else {
					return xaAirVCheckCapAllowed(
						xaAirFnCaps(xaSbGetVal(cname, fnMap)),
						fnCaps,
						fnName,
						blkName,
						src,
						xaCat3(opstr, " ", cname),
						ec,
					)
				}
			} else {
				return ec
			}
		}
	}()
	rgA := xaAirVGetAttr(attrs, "ret-guard")
	rgTrap := func() any { if ((!(rgA == nil)) && (!(alEqual(alTail(rgA), "any")))) { return 32 }; return 0 }()
	if alTruthy(xaAirVCallOpP(opstr)) {
		cname := xaAirVCalleeName(args)
		isNontail := (alEqual(opstr, "call") || alEqual(opstr, "call.u"))
		callTrap := (func() any { if alTruthy(isNontail) { return 32 }; return 0 }() | rgTrap)
		callee := func() any { if (cname == nil) { return nil }; return xaSbGetVal(cname, fnMap) }()
		recDiv := func() any { if alEqual(cname, fnName) { return 64 }; return 0 }()
		if (callee == nil) {
			return alCons((((usedEff | opEff) | attrEff) | callTrap), e1)
		} else {
			ceff := func() any {
				ce := xaAirFnEffects(callee)
				if (ce == nil) {
					return 0
				} else {
					return ce
				}
			}()
			u2 := ((((usedEff | ceff) | attrEff) | callTrap) | recDiv)
			e2 := func() any {
				if alTruthy(privP) {
					return e1
				} else {
					return xaAirVCheckCapAllowed(
						xaAirFnCaps(callee),
						fnCaps,
						fnName,
						blkName,
						src,
						xaCat3(opstr, " ", cname),
						e1,
					)
				}
			}()
			return alCons(u2, e2)
		}
	} else if (alEqual(opstr, "call.rt") || alEqual(opstr, "tailcall.rt")) {
		callTrap := (func() any { if alEqual(opstr, "call.rt") { return 32 }; return 0 }() | rgTrap)
		u1 := func() any { if (alTruthy(privP) && alTruthy(hasAttrEff)) { return ((usedEff | attrEff) | callTrap) }; return (((usedEff | opEff) | attrEff) | callTrap) }()
		return alCons(u1, e1)
	} else if (alEqual(opstr, "call.clo") || alEqual(opstr, "h.mv.call")) {
		return alCons((((usedEff | opEff) | attrEff) | 32), e1)
	} else {
		return alCons((((usedEff | opEff) | attrEff) | rgTrap), e1)
	}
}

// Accumulates effect masks and checks privilege/capability rules across all instructions in a block.
func xaAirVCapsEffInsts(insts any, i any, n any, privP any, fnCaps any, fnMap any, fnName any, blkName any, usedEff any, errs any) any {
	if (i >= n) {
		return alCons(usedEff, errs)
	} else {
		inst := xaAirVInstAt(insts, i)
		res := xaAirVCheckOpCapsEff(
			xaAirInstOp(inst),
			xaAirInstArgs(inst),
			xaAirInstAttrs(inst),
			xaAirInstSrc(inst),
			privP,
			fnCaps,
			fnMap,
			fnName,
			blkName,
			usedEff,
			errs,
		)
		return xaAirVCapsEffInsts(
			insts,
			alWrap((i + 1)),
			n,
			privP,
			fnCaps,
			fnMap,
			fnName,
			blkName,
			alHead(res),
			alTail(res),
		)
	}
}

// Accumulates effect masks and checks privilege/capability rules across all blocks' instructions and terminators.
func xaAirVCapsEffBlks(blocks any, b any, nb any, privP any, fnCaps any, fnMap any, fnName any, usedEff any, errs any) any {
	if (b >= nb) {
		return alCons(usedEff, errs)
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		r1 := xaAirVCapsEffInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			privP,
			fnCaps,
			fnMap,
			fnName,
			bname,
			usedEff,
			errs,
		)
		term := xaAirBlkTerm(blk)
		r2 := func() any {
			if (term == nil) {
				return r1
			} else {
				return xaAirVCheckOpCapsEff(
					xaAirTermOp(term),
					xaAirTermArgs(term),
					xaAirTermAttrs(term),
					xaAirTermSrc(term),
					privP,
					fnCaps,
					fnMap,
					fnName,
					bname,
					alHead(r1),
					alTail(r1),
				)
			}
		}()
		return xaAirVCapsEffBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			privP,
			fnCaps,
			fnMap,
			fnName,
			alHead(r2),
			alTail(r2),
		)
	}
}

// Tests whether any successor block has an RPO index <= the predecessor's (indicating a CFG back-edge).
func xaAirVHasBackEdgeSuccs(succs any, predRpo any, rpoNum any) any {
	if (succs == nil) {
		return nil
	} else {
		srpo := xaSbGetVal(alHead(succs), rpoNum)
		if ((!(srpo == nil)) && (srpo <= predRpo)) {
			return true
		} else {
			return xaAirVHasBackEdgeSuccs(alTail(succs), predRpo, rpoNum)
		}
	}
}

// Detects whether a function's reachable CFG contains any loop back-edge (requiring div unless total).
func xaAirVHasBackEdgeP(rpo any, succsM any, rpoNum any) any {
	if (rpo == nil) {
		return nil
	} else {
		b := alHead(rpo)
		brpo := xaSbGetVal(b, rpoNum)
		succs := xaSbGetVal(b, succsM)
		if ((!(succs == nil)) && alTruthy(xaAirVHasBackEdgeSuccs(succs, brpo, rpoNum))) {
			return true
		} else {
			return xaAirVHasBackEdgeP(alTail(rpo), succsM, rpoNum)
		}
	}
}

// Verifies that declared function effects cover all body, callee, and loop effects and that capability checks hold.
func xaAirVCheckCapsAndEffects(fn any, modAttrs any, allowPrivP any, fnMap any, rpo any, succsM any, rpoNum any, errs any) any {
	fnName := xaAirFnName(fn)
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	privP := alAnd(allowPrivP, func() any { return xaAirVHasAttrP(modAttrs, "privileged") })
	fnCaps := xaAirFnCaps(fn)
	declEff := func() any {
		de := xaAirFnEffects(fn)
		if (de == nil) {
			return 0
		} else {
			return de
		}
	}()
	res := xaAirVCapsEffBlks(blocks, 0, nb, privP, fnCaps, fnMap, fnName, 0, errs)
	loopDiv := func() any {
		if ((xaAirVHasAttrP(xaAirFnAttrs(fn), "total") == nil) &&
			alTruthy(xaAirVHasBackEdgeP(rpo, succsM, rpoNum))) {
			return 64
		} else {
			return 0
		}
	}()
	usedEff := (alHead(res) | loopDiv)
	e1 := alTail(res)
	if ((usedEff & declEff) == usedEff) {
		return e1
	} else {
		missing := alWrap(((usedEff | declEff) - declEff))
		return xaAirVPushErr(
			e1,
			fnName,
			nil,
			nil,
			xaCat4(
				"Effect summary mismatch: declared mask ",
				alStr(declEff),
				" does not cover used effects ",
				alCat(alStr(usedEff), alCat(" (missing bits ", alCat(alStr(missing), ")"))),
			),
		)
	}
}

// Runs the full target-neutral AIR verifier pipeline on one function (structure, SSA, dom, regions, P1, alloc, reuse, caps).
func xaAirVVerifyFnOpts(fn any, modAttrs any, fnMap any, dataMap any, allowPrivP any) any {
	fnName := xaAirFnName(fn)
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	valtbl := xaAirFnValtbl(fn)
	blkidx := xaAirFnBlkidx(fn)
	fparams := xaAirFnParams(fn)
	frets := xaAirFnRets(fn)
	orderedVars := xaAirVOrderedVars(fn)
	privP := alAnd(allowPrivP, func() any { return xaAirVHasAttrP(modAttrs, "privileged") })
	fattrs := xaAirFnAttrs(fn)
	e0 := xaAirVCheckFnParams(fparams, map[any]any{}, fnName, nil)
	e0p := xaAirVCheckExtraArgs(
		xaAirVExtraQwordsParams(fparams, 0, 0, 0),
		"Function parameters",
		fnName,
		nil,
		nil,
		e0,
	)
	e0a := func() any { if ((privP == nil) && alTruthy(xaAirVHasAttrP(fattrs, "noguard"))) { return xaAirVPushErr(e0p, fnName, nil, nil, "Function attr noguard requires privileged module") }; return e0p }()
	e0b := func() any { if ((privP == nil) && alTruthy(xaAirVHasAttrP(fattrs, "entry"))) { return xaAirVPushErr(e0a, fnName, nil, nil, "Function attr entry requires privileged module") }; return e0a }()
	e1a := xaAirVCheckFnRets(frets, 0, fnName, e0b)
	rmvc := xaAirVCountMvTypes(frets, 0, 0)
	e1b := func() any {
		if (alTruthy(xaAirVHasAttrP(fattrs, "var-results")) &&
			(!(alEqual(frets, []any{"val", "val", "val", "val", "val", "val", "val", "val"})))) {
			return xaAirVPushErr(
				e1a,
				fnName,
				nil,
				nil,
				"Function attr var-results requires eight val result slots",
			)
		} else {
			return e1a
		}
	}()
	e1 := xaAirVCheckMvCounts(
		alHead(rmvc),
		alTail(rmvc),
		"Function return signature",
		fnName,
		nil,
		nil,
		e1b,
	)
	if (nb <= 0) {
		errs := reverse(xaAirVPushErr(e1, fnName, nil, nil, "Function has no basic blocks"))
		return []any{(errs == nil), errs}
	} else {
		blk0 := xaAirVBlkAt(blocks, 0)
		e2 := xaAirVCheckEntryParamsLoop(fparams, xaAirBlkParams(blk0), 0, fnName, xaAirBlkName(blk0), e1)
		featMask0 := xaAirVParamsFeatMask(fparams, valtbl, 0)
		sres := xaAirVCheckBlksStruct(
			blocks,
			0,
			nb,
			blkidx,
			valtbl,
			dataMap,
			fnMap,
			frets,
			map[any]any{},
			featMask0,
			fnName,
			privP,
			e2,
		)
		seenDefs := nth(0, sres)
		e3 := nth(1, sres)
		featMask := nth(2, sres)
		e4 := xaAirVCheckValtblEntries(orderedVars, valtbl, seenDefs, fnName, e3)
		e5 := xaAirVCheckUniqueConstValtblBlks(orderedVars, valtbl, blocks, fnName, e4)
		cfg := xaAirVBuildCfgOpts(
			blocks,
			0,
			nb,
			blkidx,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			(!((featMask & 32) == 0)),
		)
		edgesM := nth(0, cfg)
		succsM := nth(1, cfg)
		predsM := nth(2, cfg)
		inEdgesM := nth(3, cfg)
		htargetsM := nth(4, cfg)
		s0 := xaSbGetVal(0, succsM)
		rpo := xaAirVDfsRpoLoop([]any{alCons(0, s0)}, xaSbPut(0, true, map[any]any{}), nil, succsM)
		rpoNum := xaAirVBuildRpoNum(rpo, 0, map[any]any{})
		idom := xaAirVComputeIdomLoop(rpo, predsM, xaSbPut(0, 0, map[any]any{}), rpoNum)
		e6 := xaAirVCheckDomBlks(blocks, 0, nb, rpoNum, valtbl, idom, htargetsM, fnName, e5)
		usesM := func() any { if (!((featMask & 24) == 0)) { return xaAirVCountFnUses(blocks, 0, nb, valtbl, map[any]any{}) }; return map[any]any{} }()
		e7 := xaAirVCheckUniqueBlksUses(blocks, 0, nb, inEdgesM, valtbl, usesM, fnName, e6)
		rres := func() any { if ((e7 == nil) && ((featMask & 97) == 0)) { return alCons(map[any]any{}, e7) }; return xaAirVCheckRegionsCfg(fn, orderedVars, (!((featMask & 1) == 0)), succsM, e7) }()
		rstackM := alHead(rres)
		e8 := alTail(rres)
		doYoungWb := alOr(allowPrivP, func() any { return (!((featMask & 4) == 0)) })
		doP1 := alOr(allowPrivP, func() any { return (!((featMask & 2) == 0)) })
		hptrs := func() any { if alTruthy(doYoungWb) { return xaAirVComputeHeapPtrs(blocks, edgesM) }; return map[any]any{} }()
		e9 := func() any { if alTruthy(doYoungWb) { return xaAirVCheckYoungAndWb(fn, rpo, rpoNum, succsM, inEdgesM, hptrs, fnMap, privP, orderedVars, e8) }; return e8 }()
		e10 := xaAirVCheckP1AndAllocExt(
			fn,
			rpoNum,
			rstackM,
			dataMap,
			fnMap,
			privP,
			orderedVars,
			doP1,
			doYoungWb,
			e9,
		)
		e11 := func() any { if (!((featMask & 8) == 0)) { return xaAirVCheckConsumeUses(fn, rpoNum, rstackM, orderedVars, usesM, e10) }; return e10 }()
		e12 := xaAirVCheckCapsAndEffects(fn, modAttrs, allowPrivP, fnMap, rpo, succsM, rpoNum, e11)
		errs := reverse(e12)
		return []any{(errs == nil), errs}
	}
}

// Verifies a single AIR function with privileged mode enabled and an empty static data map.
func xaAirVerifyFn(fn any, modAttrs any, fnMap any) any {
	return xaAirVVerifyFnOpts(fn, modAttrs, fnMap, map[any]any{}, true)
}

// Builds the module's static data label map while checking for duplicate labels, valid kinds, and valid payloads.
func xaAirVBuildDataMapOpts(dataList any, dataMap any, privP any, errs any) any {
	if (dataList == nil) {
		return alCons(dataMap, errs)
	} else {
		d := alHead(dataList)
		lbl := alStr(nth(0, d))
		kind := alStr(nth(1, d))
		hasPl := (pairp(alTail(d)) && pairp(alTail(alTail(d))))
		payload := func() any { if alTruthy(hasPl) { return nth(2, d) }; return nil }()
		e1 := func() any { if (!(alTruthy(xaSbHasP(lbl, dataMap)))) { return errs }; return xaAirVPushErr(errs, "<module>", nil, nil, alCat("Duplicate data label ", lbl)) }()
		e2 := func() any { if (alTruthy(xaAirDataKindValidP(kind)) || alTruthy(xaAirTypeValidP(kind))) { return e1 }; return xaAirVPushErr(e1, "<module>", nil, nil, xaCat4("Invalid data kind ", kind, " on ", lbl)) }()
		e3 := func() any { if ((hasPl == nil) || alTruthy(xaAirVDataPayloadOkP(kind, payload))) { return e2 }; return xaAirVPushErr(e2, "<module>", nil, nil, xaCat4("Invalid ", kind, " data payload on ", lbl)) }()
		e4 := func() any {
			if ((privP == nil) && alEqual(kind, "raw")) {
				return xaAirVPushErr(
					e3,
					"<module>",
					nil,
					nil,
					alCat("Raw data section requires privileged module on ", lbl),
				)
			} else {
				return e3
			}
		}()
		return xaAirVBuildDataMapOpts(alTail(dataList), xaSbPut(lbl, kind, dataMap), privP, e4)
	}
}

// Builds the module static-data kind map with privileged data kinds enabled by default.
func xaAirVBuildDataMap(dataList any, dataMap any, errs any) any {
	return xaAirVBuildDataMapOpts(dataList, dataMap, true, errs)
}

// Builds the module's function lookup table while rejecting duplicate function names.
func xaAirVBuildFnMap(funcs any, fnMap any, errs any) any {
	if (funcs == nil) {
		return alCons(fnMap, errs)
	} else {
		fn := alHead(funcs)
		nm := xaAirFnName(fn)
		if (!(alTruthy(xaSbHasP(nm, fnMap)))) {
			return xaAirVBuildFnMap(alTail(funcs), xaSbPut(nm, fn, fnMap), errs)
		} else {
			return xaAirVBuildFnMap(
				alTail(funcs),
				fnMap,
				xaAirVPushErr(errs, nm, nil, nil, "Duplicate function name in module"),
			)
		}
	}
}

// Identifies runtime-reserved linker labels (_start, rt_gc_entry, xa_init_program) forbidden as entry aliases.
func xaAirVReservedEntryLblP(lbl any) any {
	return (alEqual(lbl, "_start") || alEqual(lbl, "rt_gc_entry") || alEqual(lbl, "xa_init_program"))
}

// Validates exported (entry ...) alias names against duplicates, function names, and reserved labels.
func xaAirVCheckEntryNamesLoop(xs any, fnName any, fnMap any, seenAliases any, errs any) any {
	if (xs == nil) {
		return alCons(seenAliases, errs)
	} else {
		x := alHead(xs)
		if (stringp(x) || symbolp(x)) {
			anm := func() any { if stringp(x) { return x }; return symbolToString(x) }()
			e1 := func() any { if (!(alTruthy(xaSbHasP(anm, seenAliases)))) { return errs }; return xaAirVPushErr(errs, fnName, nil, nil, alCat("Duplicate entry alias ", anm)) }()
			e2 := func() any { if (!(alTruthy(xaSbHasP(anm, fnMap)))) { return e1 }; return xaAirVPushErr(e1, fnName, nil, nil, alCat("Entry alias collides with function name ", anm)) }()
			e3 := func() any { if (xaAirVReservedEntryLblP(anm) == nil) { return e2 }; return xaAirVPushErr(e2, fnName, nil, nil, alCat("Entry alias collides with reserved label ", anm)) }()
			nsa := func() any { if (!(alTruthy(xaSbHasP(anm, seenAliases)))) { return xaSbPut(anm, true, seenAliases) }; return seenAliases }()
			return xaAirVCheckEntryNamesLoop(alTail(xs), fnName, fnMap, nsa, e3)
		} else if (pairp(x) && alTruthy(xaAirProperListP(x))) {
			return xaAirVCheckEntryNamesLoop(xaAppendFast(x, alTail(xs)), fnName, fnMap, seenAliases, errs)
		} else {
			return xaAirVCheckEntryNamesLoop(alTail(xs), fnName, fnMap, seenAliases, errs)
		}
	}
}

// Scans a function's attribute list to verify all (entry ...) alias declarations.
func xaAirVCheckFnEntryAliases(attrs any, fnName any, fnMap any, seenAliases any, errs any) any {
	if (attrs == nil) {
		return alCons(seenAliases, errs)
	} else {
		it := alHead(attrs)
		if (pairp(it) && alEqual(stringDowncase(alStr(alHead(it))), "entry") && pairp(alTail(it))) {
			res := xaAirVCheckEntryNamesLoop(alTail(it), fnName, fnMap, seenAliases, errs)
			return xaAirVCheckFnEntryAliases(alTail(attrs), fnName, fnMap, alHead(res), alTail(res))
		} else {
			return xaAirVCheckFnEntryAliases(alTail(attrs), fnName, fnMap, seenAliases, errs)
		}
	}
}

// Verifies uniqueness and non-collision of (entry ...) aliases across every function in a module.
func xaAirVCheckAllEntryAliases(funcs any, fnMap any, seenAliases any, errs any) any {
	if (funcs == nil) {
		return errs
	} else {
		fn := alHead(funcs)
		res := xaAirVCheckFnEntryAliases(xaAirFnAttrs(fn), xaAirFnName(fn), fnMap, seenAliases, errs)
		return xaAirVCheckAllEntryAliases(alTail(funcs), fnMap, alHead(res), alTail(res))
	}
}

// Verifies every function in a module sequentially and accumulates all verifier diagnostics.
func xaAirVVerifyFuncsLoop(funcs any, modAttrs any, fnMap any, dataMap any, allowPrivP any, accErrs any) any {
	if (funcs == nil) {
		return accErrs
	} else {
		res := xaAirVVerifyFnOpts(alHead(funcs), modAttrs, fnMap, dataMap, allowPrivP)
		ferrs := nth(1, res)
		return xaAirVVerifyFuncsLoop(
			alTail(funcs),
			modAttrs,
			fnMap,
			dataMap,
			allowPrivP,
			xaRevPrepend(ferrs, accErrs),
		)
	}
}

// Verifies an AIR module's attributes, static data, entry aliases, and functions with optional privilege allowance.
func xaAirVerifyModOpts(mod any, allowPrivP any) any {
	funcs := xaAirModFuncs(mod)
	modAttrs := xaAirModAttrs(mod)
	dataList := xaAirModData(mod)
	ep := func() any { if ((allowPrivP == nil) && alTruthy(xaAirVHasAttrP(modAttrs, "privileged"))) { return []any{alCat("[AIR verify] ", alCat(alStr(xaAirModName(mod)), ": Module declares privileged attr without allow-privileged-p"))} }; return nil }()
	modPrivP := alAnd(allowPrivP, func() any { return xaAirVHasAttrP(modAttrs, "privileged") })
	dmRes := xaAirVBuildDataMapOpts(dataList, map[any]any{}, modPrivP, ep)
	dataMap := alHead(dmRes)
	e0 := alTail(dmRes)
	fmRes := xaAirVBuildFnMap(funcs, map[any]any{}, e0)
	fnMap := alHead(fmRes)
	e1 := alTail(fmRes)
	e1b := xaAirVCheckAllEntryAliases(funcs, fnMap, map[any]any{}, e1)
	e2 := xaAirVVerifyFuncsLoop(funcs, modAttrs, fnMap, dataMap, allowPrivP, e1b)
	errs := reverse(e2)
	return []any{(errs == nil), errs}
}

// Public entry point verifying an unprivileged air-mod record.
func xaAirVerifyMod(mod any) any {
	return xaAirVerifyModOpts(mod, nil)
}

// Parses and verifies textual AIR source as an unprivileged module.
func xaAirVerifyStr(src any) any {
	pr := xaAirParseStr(src)
	if (alHead(pr) == nil) {
		return []any{nil, []any{alTail(pr)}}
	} else {
		return xaAirVerifyMod(alTail(pr))
	}
}

// Parses and verifies textual AIR source with privileged module features permitted.
func xaAirVerifyStrPriv(src any) any {
	pr := xaAirParseStr(src)
	if (alHead(pr) == nil) {
		return []any{nil, []any{alTail(pr)}}
	} else {
		return xaAirVerifyModOpts(alTail(pr), true)
	}
}

// Self-test helper verifying expected byte offsets and non-scanned flags for M4a privileged TC slots.
func xaAirM4aCheckTcSlots(slots any, errs any) any {
	if (slots == nil) {
		return errs
	} else {
		s := alHead(slots)
		nm := alHead(s)
		off := nth(1, s)
		info := xaAirTcSlotInfo(nm)
		e1 := func() any { if (pairp(info) && alEqual(alHead(info), off) && (nth(1, info) == nil)) { return errs }; return alCons(alCat("tc-slot mismatch: ", nm), errs) }()
		return xaAirM4aCheckTcSlots(alTail(slots), e1)
	}
}

// Self-test helper asserting that every negative AIR test case parses cleanly but fails verification.
func xaAirM4aCheckRejectAll(cases any, privOpt any, errs any) any {
	if (cases == nil) {
		return errs
	} else {
		c := alHead(cases)
		tag := alHead(c)
		src := nth(1, c)
		pr := xaAirParseStr(src)
		e1 := func() any {
			if (alHead(pr) == nil) {
				return alCons(alCat(tag, ": parse failed"), errs)
			} else {
				vr := xaAirVerifyModOpts(alTail(pr), privOpt)
				if (alHead(vr) == nil) {
					return errs
				} else {
					return alCons(alCat(tag, ": expected reject, got pass"), errs)
				}
			}
		}()
		return xaAirM4aCheckRejectAll(alTail(cases), privOpt, e1)
	}
}

// Self-test helper asserting that every positive AIR test case parses and passes verification cleanly.
func xaAirM4aCheckPassAll(cases any, privOpt any, errs any) any {
	if (cases == nil) {
		return errs
	} else {
		c := alHead(cases)
		tag := alHead(c)
		src := nth(1, c)
		pr := xaAirParseStr(src)
		e1 := func() any {
			if (alHead(pr) == nil) {
				return alCons(xaCat3(tag, ": parse failed: ", alStr(alTail(pr))), errs)
			} else {
				vr := xaAirVerifyModOpts(alTail(pr), privOpt)
				if alTruthy(alHead(vr)) {
					return errs
				} else {
					return alCons(xaCat3(tag, ": expected pass, got ", alStr(nth(1, vr))), errs)
				}
			}
		}()
		return xaAirM4aCheckPassAll(alTail(cases), privOpt, e1)
	}
}

// Self-test helper asserting that every malformed AIR test case is rejected by the parser.
func xaAirM4aCheckParseReject(cases any, errs any) any {
	if (cases == nil) {
		return errs
	} else {
		c := alHead(cases)
		tag := alHead(c)
		src := nth(1, c)
		pr := xaAirParseStr(src)
		e1 := func() any { if (alHead(pr) == nil) { return errs }; return alCons(alCat(tag, ": expected parse reject, got pass"), errs) }()
		return xaAirM4aCheckParseReject(alTail(cases), e1)
	}
}

// True when some verifier error string in `vr-errs` contains `needle`.
func xaAirM4aErrsHaveP(vrErrs any, needle any) any {
	if (!pairp(vrErrs)) {
		return nil
	} else if (stringp(alHead(vrErrs)) && (stringFind(alHead(vrErrs), needle, 0) >= 0)) {
		return true
	} else {
		return xaAirM4aErrsHaveP(alTail(vrErrs), needle)
	}
}

// Self-test helper asserting each `(tag src needle)` case is rejected with an error containing `needle`, so an
// unrelated rejection cannot mask a missing check.
func xaAirM4aCheckRejectMsg(cases any, privOpt any, errs any) any {
	if (cases == nil) {
		return errs
	} else {
		c := alHead(cases)
		tag := alHead(c)
		pr := xaAirParseStr(nth(1, c))
		e1 := func() any {
			if (alHead(pr) == nil) {
				return alCons(alCat(tag, ": parse failed"), errs)
			} else {
				vr := xaAirVerifyModOpts(alTail(pr), privOpt)
				if alTruthy(alHead(vr)) {
					return alCons(alCat(tag, ": expected reject, got pass"), errs)
				} else if alTruthy(xaAirM4aErrsHaveP(nth(1, vr), nth(2, c))) {
					return errs
				} else {
					return alCons(xaCat3(tag, ": rejected without the expected error: ", alStr(nth(1, vr))), errs)
				}
			}
		}()
		return xaAirM4aCheckRejectMsg(alTail(cases), privOpt, e1)
	}
}

// Raw ptr moved through memory: unprivileged rejects at the access, privileged Rule P1 poisons the reload after a
// safepoint, and a reload before any safepoint (or as a laundered i64) stays legal privileged runtime code.
func xaAirM4aPtrMemErrs(errs any) any {
	helper := "(func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))"
	sig := "(func f ((x val)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) (block entry ((x val)) "
	viaMem := alCat(sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) ", "(= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w)))")
	negUnpriv := []any{
		[]any{
			"unpriv-ptr-through-memory",
			alCat("(air-module m ", helper, " ", viaMem, ")"),
			"moves a raw ptr through memory",
		},
		[]any{
			"unpriv-ptr-loadx",
			alCat("(air-module m ", sig, "(= (q ptr) (l.loadx (type ptr) x (i 0) (i 8) (i 7))) ", "(= (w i64) (l.load (type i64) q (i 0))) (ret w))))"),
			"l.loadx moves a raw ptr",
		},
		[]any{
			"unpriv-ptr-storex",
			alCat("(air-module m ", sig, "(= (p ptr) (l.addr x)) (l.storex (type ptr) x (i 0) (i 8) (i 7) p) (ret (i 0)))))"),
			"l.storex moves a raw ptr",
		},
	}
	negPriv := []any{
		[]any{
			"p1-ptr-through-memory",
			alCat("(air-module m (attrs privileged) ", helper, " ", viaMem, ")"),
			"Rule P1 violation: ptr p2 used after a safepoint",
		},
		[]any{
			"p1-ptr-through-memory-join",
			alCat("(air-module m (attrs privileged) ", helper, " ", "(func f ((x val) (k i64)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) ", "(block entry ((x val) (k i64)) (= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) ", "(= (c b1) (l.eq k (i 0))) (br c sp nosp)) ", "(block sp () (= (_c val) (call helper x)) (jump j)) (block nosp () (jump j)) ", "(block j () (= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w))))"),
			"Rule P1 violation: ptr p2 used after a safepoint",
		},
	}
	posPriv := []any{
		[]any{
			"p1-ptr-memory-before-safepoint",
			alCat("(air-module m (attrs privileged) ", helper, " ", sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (p2 ptr) (l.load (type ptr) x (i 8))) ", "(= (w i64) (l.load (type i64) p2 (i 0))) (= (_c val) (call helper x)) (ret w))))"),
		},
		[]any{
			"p1-ptr-memory-laundered-i64",
			alCat("(air-module m (attrs privileged) ", helper, " ", sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) ", "(= (w i64) (l.load (type i64) x (i 8))) (ret w))))"),
		},
	}
	return xaAirM4aCheckPassAll(
		posPriv,
		true,
		xaAirM4aCheckRejectMsg(negPriv, true, xaAirM4aCheckRejectMsg(negUnpriv, nil, errs)),
	)
}

// End-to-end M4a self-test covering privileged ops, round-trip printing, and negative privilege/P1/TC/data/entry cases.
func xaAirM4aSelftest() any {
	e0 := xaAirM4aCheckTcSlots(
		[]any{
			[]any{"thread-kind", 8},
			[]any{"old-alt-start", 64},
			[]any{"old-alt-end", 72},
			[]any{"semi-size", 80},
			[]any{"is-major", 96},
			[]any{"weak-sym-head", 104},
			[]any{"weak-sym-dirty", 112},
			[]any{"gc-minor-cnt", 144},
			[]any{"gc-major-cnt", 152},
			[]any{"gc-bytes-alloc", 160},
			[]any{"gc-bytes-live", 168},
			[]any{"non-main", 272},
			[]any{"equal-depth", 440},
			[]any{"fmt-depth", 448},
			[]any{"errbuf", 65536},
			[]any{"efw", 66560},
		},
		nil,
	)
	privSrc := "(air-module m4a_priv\n              (attrs privileged)\n              (data d_bytes bytes \"abc\")\n              (data d_bytes_list bytes (65 66 67))\n              (data d_raw raw (1 2 3 4))\n              (data d_str string \"ok\")\n              (func helper ((x val)) -> (val)\n                (attrs (effects alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.cons x x))\n                  (ret c)))\n              (func rt_priv_fn ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) noguard (entry \"rt_b_not\" \"rt_b_not2\"))\n                (block entry ((x val) (n i64))\n                  (= (hp0 i64) (l.hp.get))\n                  (= (hl0 i64) (l.hl.get))\n                  (= (fp0 i64) (l.fp.get))\n                  (= (sa i64) (l.sym.addr (sym rt_symtab)))\n                  (= (p0 ptr) (l.i64.to.ptr hp0))\n                  (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                  (= (i1 i64) (l.ptr.to.i64 p1))\n                  (l.hp.set hp0)\n                  (l.hl.set hl0)\n                  (l.memcpy p1 p0 (i 8))\n                  (l.memset p1 (i 0) (i 8))\n                  (= (_wr i64) (l.sys write (i 1) p0 (i 8)))\n                  (= (ap ptr) (l.addr x))\n                  (= (ai i64) (l.ptr.to.i64 ap))\n                  (= (_c val) (call helper x))\n                  (= (ap2 ptr) (l.i64.to.ptr ai))\n                  (= (ap3 ptr) (l.ptr.add ap2 (i 8)))\n                  (l.store val ap3 (i 0) x)\n                  (= (abuf ptr) (l.alloca (i 24)))\n                  (l.store i64 abuf (i 0) (i 99))\n                  (= (abuf_i i64) (l.ptr.to.i64 abuf))\n                  (l.icache.flush abuf_i (i 32))\n                  (= (_stx i64) (l.sys statx (i -100) abuf (i 0) (i 0) abuf))\n                  (= (_prc i64) (l.sys prctl (i 15) abuf_i (i 0) (i 0) (i 0)))\n                  (= (_sec i64) (l.sys seccomp (i 0) (i 0) abuf))\n                  (= (_cr i64) (l.sys close_range (i 3) (i 10) (i 0)))\n                  (= (_fc i64) (l.sys fchmod (i 3) (i 420)))\n                  (= (_fca i64) (l.sys fchmodat (i -100) abuf (i 420) (i 0)))\n                  (= (_ac4 i64) (l.sys accept4 (i 3) abuf abuf (i 0)))\n                  (= (_prl i64) (l.sys prlimit64 (i 0) (i 7) abuf abuf))\n                  (= (v0 val) (l.val.from.i64 n))\n                  (= (tc0 i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                  (l.tc.store i64 (sym gc-minor-cnt) tc0)\n                  (l.tc.store i64 (sym old-alt-start) n)\n                  (ret v0))))"
	p1 := xaAirParseStr(privSrc)
	e1 := func() any {
		if (alHead(p1) == nil) {
			return alCons(alCat("priv-parse: ", alStr(alTail(p1))), e0)
		} else {
			s1 := xaAirPrintMod(alTail(p1))
			p2 := xaAirParseStr(s1)
			vpriv := xaAirVerifyStrPriv(s1)
			vunpriv := xaAirVerifyStr(s1)
			eRt := func() any { if (alTruthy(alHead(p2)) && alEqual(s1, xaAirPrintMod(alTail(p2)))) { return e0 }; return alCons("priv-roundtrip mismatch", e0) }()
			eVp := func() any { if alTruthy(alHead(vpriv)) { return eRt }; return alCons(alCat("priv-verify failed: ", alStr(nth(1, vpriv))), eRt) }()
			if (alHead(vunpriv) == nil) {
				return eVp
			} else {
				return alCons("priv-mod unexpectedly passed unpriv verify", eVp)
			}
		}
	}()
	posUnprivTc := xaAirVerifyStr("(air-module m_unpriv_tc\n                (func f () -> (val)\n                  (attrs (effects read) (caps))\n                  (block entry ()\n                    (= (v val) (l.tc.load extra-args (i 0)))\n                    (ret v))))")
	e1b := func() any { if alTruthy(alHead(posUnprivTc)) { return e1 }; return alCons(alCat("pos-unpriv-tc failed: ", alStr(nth(1, posUnprivTc))), e1) }()
	negUnpriv := []any{
		[]any{
			"unpriv-ptr-to-i64",
			"(air-module m (func f ((p ptr)) -> (i64) (attrs (effects) (caps)) (block entry ((p ptr)) (= (r i64) (l.ptr.to.i64 p)) (ret r))))",
		},
		[]any{
			"unpriv-i64-to-ptr",
			"(air-module m (func f ((n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((n i64)) (= (p ptr) (l.i64.to.ptr n)) (ret p))))",
		},
		[]any{
			"unpriv-ptr-add",
			"(air-module m (func f ((p ptr) (n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((p ptr) (n i64)) (= (r ptr) (l.ptr.add p n)) (ret r))))",
		},
		[]any{
			"unpriv-val-from-i64",
			"(air-module m (func f ((n i64)) -> (val) (attrs (effects) (caps)) (block entry ((n i64)) (= (r val) (l.val.from.i64 n)) (ret r))))",
		},
		[]any{
			"unpriv-hp-get",
			"(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hp.get)) (ret r))))",
		},
		[]any{
			"unpriv-hp-set",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hp.set n) (ret n))))",
		},
		[]any{
			"unpriv-hl-get",
			"(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hl.get)) (ret r))))",
		},
		[]any{
			"unpriv-hl-set",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hl.set n) (ret n))))",
		},
		[]any{
			"unpriv-fp-get",
			"(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.fp.get)) (ret r))))",
		},
		[]any{
			"unpriv-sym-addr",
			"(air-module m (func f () -> (i64) (attrs (effects) (caps)) (block entry () (= (r i64) (l.sym.addr (sym rt_symtab))) (ret r))))",
		},
		[]any{
			"unpriv-noguard",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects) noguard (caps)) (block entry ((n i64)) (ret n))))",
		},
		[]any{
			"unpriv-entry",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (entry \"bad\") (caps)) (block entry ((n i64)) (ret n))))",
		},
		[]any{
			"unpriv-entry-upper",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (\"ENTRY\" \"foo\") (caps)) (block entry ((n i64)) (ret n))))",
		},
		[]any{
			"unpriv-tc-caps-mask",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store caps-mask n) (ret n))))",
		},
		[]any{
			"unpriv-tc-sandbox-store",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store sandbox n) (ret n))))",
		},
		[]any{
			"unpriv-tc-sandbox-index",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((n i64)) (= (r i64) (l.tc.load sandbox n)) (ret r))))",
		},
		[]any{
			"unpriv-tc-neg-idx",
			"(air-module m (func f ((v val)) -> (val) (attrs (effects write) (caps)) (block entry ((v val)) (l.tc.store extra-args (i -2) v) (ret v))))",
		},
		[]any{
			"unpriv-tc-oob-idx",
			"(air-module m (func f () -> (val) (attrs (effects read) (caps)) (block entry () (= (v val) (l.tc.load extra-args (i 1024))) (ret v))))",
		},
		[]any{
			"unpriv-tc-dyn-idx",
			"(air-module m (func f ((dyn_i i64)) -> (val) (attrs (effects read) (caps)) (block entry ((dyn_i i64)) (= (v val) (l.tc.load extra-args dyn_i)) (ret v))))",
		},
		[]any{
			"unpriv-alloca",
			"(air-module m (func f () -> (ptr) (attrs (effects) (caps)) (block entry () (= (p ptr) (l.alloca (i 16))) (ret p))))",
		},
		[]any{
			"unpriv-icache-flush",
			"(air-module m (func f ((a i64) (n i64)) -> (i64) (attrs (effects sync) (caps)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))",
		},
	}
	e2 := xaAirM4aCheckRejectAll(negUnpriv, true, e1b)
	negPriv := []any{
		[]any{
			"p1-i64-to-ptr",
			"(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (a i64)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (a i64))\n                      (= (p ptr) (l.i64.to.ptr a))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))",
		},
		[]any{
			"p1-ptr-param",
			"(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))",
		},
		[]any{
			"p1-ptr-add-param",
			"(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.ptr.add p (i 8)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))",
		},
		[]any{
			"p1-load-ptr",
			"(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.load ptr p (i 0)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))",
		},
		[]any{
			"priv-tc-scalar-idx",
			"(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((n i64))\n                      (l.tc.store gc-minor-cnt (i 0) n)\n                      (ret n))))",
		},
		[]any{
			"priv-tc-mv-oob",
			"(air-module m (attrs privileged)\n                  (func f () -> (val)\n                    (attrs (effects read) (caps))\n                    (block entry ()\n                      (= (v val) (l.tc.load val mv-roots (i 4)))\n                      (ret v))))",
		},
		[]any{
			"bad-sym-addr-imm",
			"(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sym.addr (i 42)))\n                      (ret r))))",
		},
		[]any{
			"bad-ptr-to-i64",
			"(air-module m (attrs privileged)\n                  (func f ((a i64)) -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ((a i64))\n                      (= (r i64) (l.ptr.to.i64 a))\n                      (ret r))))",
		},
		[]any{
			"bad-sys-arg-val",
			"(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((x val))\n                      (= (r i64) (l.sys write x))\n                      (ret r))))",
		},
		[]any{
			"bad-sys-too-many",
			"(air-module m (attrs privileged)\n                  (func f ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64))\n                      (= (r i64) (l.sys write a b c d e g extra))\n                      (ret r))))",
		},
		[]any{
			"bad-sys-bogus",
			"(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sys bogus_sys))\n                      (ret r))))",
		},
		[]any{
			"bad-memcpy-arg",
			"(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((p ptr))\n                      (l.memcpy p p p)\n                      (ret (i 0)))))",
		},
		[]any{
			"bad-memcpy-val",
			"(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((x val))\n                      (l.memcpy x x (i 4))\n                      (ret (i 0)))))",
		},
		[]any{
			"bad-memset-arg",
			"(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((p ptr))\n                      (l.memset p p (i 8))\n                      (ret (i 0)))))",
		},
		[]any{
			"bad-memset-data",
			"(air-module m (attrs privileged)\n                  (data d string \"abc\")\n                  (func f () -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ()\n                      (l.memset (data d) (i 65) (i 4))\n                      (ret (i 0)))))",
		},
		[]any{
			"dup-entry-alias",
			"(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 1))))\n                  (func f2 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 2)))))",
		},
		[]any{
			"entry-fn-collision",
			"(air-module m (attrs privileged)\n                  (func foo () -> (i64) (attrs (effects)) (block entry () (ret (i 1))))\n                  (func bar () -> (i64) (attrs (effects) (entry \"foo\")) (block entry () (ret (i 2)))))",
		},
		[]any{
			"entry-reserved-collision",
			"(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"_start\")) (block entry () (ret (i 1)))))",
		},
		[]any{
			"bad-alloca-zero",
			"(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 0))) (ret p))))",
		},
		[]any{
			"bad-alloca-too-big",
			"(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 99999))) (ret p))))",
		},
		[]any{
			"bad-alloca-dyn",
			"(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (ptr) (attrs (effects)) (block entry ((n i64)) (= (p ptr) (l.alloca n)) (ret p))))",
		},
		[]any{
			"bad-alloca-dst-i64",
			"(air-module m (attrs privileged)\n                  (func f () -> (i64) (attrs (effects)) (block entry () (= (p i64) (l.alloca (i 16))) (ret p))))",
		},
		[]any{
			"bad-icache-arg0-ptr",
			"(air-module m (attrs privileged)\n                  (func f ((p ptr) (n i64)) -> (i64) (attrs (effects sync)) (block entry ((p ptr) (n i64)) (l.icache.flush p n) (ret n))))",
		},
		[]any{
			"bad-icache-no-sync",
			"(air-module m (attrs privileged)\n                  (func f ((a i64) (n i64)) -> (i64) (attrs (effects)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))",
		},
		[]any{
			"p1-alloca-across-call",
			"(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val))\n                      (= (p ptr) (l.alloca (i 16)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))",
		},
	}
	e3 := xaAirM4aPtrMemErrs(xaAirM4aCheckRejectAll(negPriv, true, e2))
	badDataParse := []any{
		[]any{
			"bad-bytes-int",
			"(air-module m (data b bytes 123) (func f () -> () (attrs (effects)) (block entry () (ret))))",
		},
		[]any{
			"bad-bytes-300",
			"(air-module m (data b bytes (300)) (func f () -> () (attrs (effects)) (block entry () (ret))))",
		},
		[]any{
			"bad-raw-sym",
			"(air-module m (data r raw bad_sym) (func f () -> () (attrs (effects)) (block entry () (ret))))",
		},
	}
	e3b := xaAirM4aCheckParseReject(badDataParse, e3)
	astBadData := xaAirVerifyMod(xaAirMkMod("m_bad_data", []any{[]any{"b", "bytes", 123}}, nil, nil))
	e3c := func() any { if (alHead(astBadData) == nil) { return e3b }; return alCons("ast-bad-data unexpectedly verified", e3b) }()
	badEntry := xaAirParseStr("(air-module m (func f () -> () (attrs (entry)) (block entry () (ret))))")
	e4 := func() any { if (alHead(badEntry) == nil) { return e3c }; return alCons("empty (entry) unexpectedly parsed", e3c) }()
	r1NegUnpriv := []any{
		[]any{
			"r1-3a-fill-raw-pair",
			"(air-module t_af\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (i 1)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"r1-3a-fill-raw-vec",
			"(air-module t_af_vec\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 65536) (i 16777320) (i 1)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"r1-3b-dyn-sz-const-hdr",
			"(air-module t_af2\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc n (i 6152)))\n                      (l.store.wb (type val) p (i 8) nil)\n                      (l.store.wb (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"r1-3b-fill-dyn-sz-const-hdr",
			"(air-module t_af2b\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc.fill n (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"r1-3c-dyn-hdr-unpriv",
			"(air-module t_af3\n                  (func f ((h i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((h i64))\n                      (= (p ptr) (l.alloc (i 24) h))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"r1-7-vmovemask-bad-imm-type",
			"(air-module t_mm_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask (type (vec i32 4)) v))\n                      (ret m))))",
		},
		[]any{
			"r1-7-vreduce-bad-imm-type",
			"(air-module t_red_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) (type (vec i32 4)) v))\n                      (ret r))))",
		},
		[]any{
			"rev-c1-fill-raw-data",
			"(air-module e1\n                  (data bad raw 956347510529)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data bad)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-c1-fill-f64-data",
			"(air-module e1f\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data badf)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-c1-store-f64-data",
			"(air-module e1s\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store (type val) p (i 8) (data badf))\n                      (l.store (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-c2-small-pair",
			"(air-module e3\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2056) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-c2-small-cell",
			"(air-module e3c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2088) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c3-vec-fill-no-len",
			"(air-module e4\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (big val) (h.const (i 10000)))\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) big))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c3-vec-fill-oob-len",
			"(air-module e4b\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 3))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c3-empty-vec-no-len",
			"(air-module e4c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4200)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c3-clo-fill",
			"(air-module e5b\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (z val) (h.const (i 0)))\n                      (= (p ptr) (l.alloc.fill (i 40) (i 10272) z))\n                      (= (clo val) (l.tag p (i 4)))\n                      (ret clo))))",
		},
		[]any{
			"rev-c3-rawstruct-fill",
			"(air-module e5r\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6264) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c4-raw-store-untagged-pair",
			"(air-module e8\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 8) (i 956347510529))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-c4-hdr-store-untagged",
			"(air-module e8h\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 0) (i 0))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-h1-fill-ptr",
			"(air-module e6\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (vp val) (l.tag p (i 1)))\n                      (= (xp ptr) (l.addr vp))\n                      (= (q ptr) (l.alloc.fill (i 32) (i 8328) xp))\n                      (= (vq val) (l.tag q (i 5)))\n                      (ret vq))))",
		},
		[]any{
			"rev-h2-vreduce-bogus-op",
			"(air-module h2a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))",
		},
		[]any{
			"rev-h2-vreduce-two-vecs",
			"(air-module h2b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v1 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (v2 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce v1 v2))\n                      (ret r))))",
		},
		[]any{
			"rev-h2-vreduce-float-and",
			"(air-module h2c\n                  (func f ((p ptr)) -> (f64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (vf (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))",
		},
		[]any{
			"rev-h3-vmovemask-extra-arg",
			"(air-module h3a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))",
		},
		[]any{
			"rev-h3-vreduce-extra-arg",
			"(air-module h3b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) v (i 999)))\n                      (ret r))))",
		},
		[]any{
			"rev-h3-vreduce-type-extra-arg",
			"(air-module h3c\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (type (vec i64 2)) v (i 999)))\n                      (ret r))))",
		},
	}
	e5 := xaAirM4aCheckRejectAll(r1NegUnpriv, nil, e4)
	r1PosUnpriv := []any{
		[]any{
			"r1-3-pos-fill-val-pair",
			"(air-module t_af_ok1\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"r1-3-pos-fill-raw-i64vec",
			"(air-module t_af_ok2\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8328) (i 0)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c3-pos-vec-fill-with-len",
			"(air-module t_af_vec_ok\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 2))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-h2-pos-vreduce-upper-min",
			"(air-module t_red_upper\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))",
		},
		[]any{
			"r1-7-pos-vreduce-sym",
			"(air-module t_red\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r1 i64) (v.reduce (sym min) v))\n                      (= (r2 i64) (v.reduce (sym add) (type (vec i64 2)) v))\n                      (= (r3 i64) (v.reduce (type (vec i64 2)) v))\n                      (= (r4 i64) (v.reduce v))\n                      (= (s1 i64) (l.add r1 r2))\n                      (= (s2 i64) (l.add r3 r4))\n                      (= (s3 i64) (l.add s1 s2))\n                      (ret s3))))",
		},
		[]any{
			"r1-7-pos-vmovemask-type",
			"(air-module t_mm\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m1 i64) (v.movemask (type (vec i64 2)) v))\n                      (= (m2 i64) (v.movemask v))\n                      (= (s i64) (l.add m1 m2))\n                      (ret s))))",
		},
	}
	e6 := xaAirM4aCheckPassAll(r1PosUnpriv, nil, e5)
	owNeg := []any{
		[]any{
			"rev-ow-pair-tag5-far",
			"(air-module ow1 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 4096))) (ret w))))",
		},
		[]any{
			"rev-ow-pair-tag5-car",
			"(air-module ow2 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w val) (l.load val q (i 7))) (ret w))))",
		},
		[]any{
			"rev-ow-string-tag5-past-hdr",
			"(air-module ow3 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 3))) (ret w))))",
		},
		[]any{
			"rev-ow-pair-tag0-word",
			"(air-module ow4 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 0)))\n                    (= (w i64) (l.load i64 q (i 8))) (ret w))))",
		},
	}
	e7 := xaAirM4aCheckRejectAll(owNeg, nil, e6)
	owPos := []any{
		[]any{
			"rev-ow-pos-string-tag5-hdr",
			"(air-module ow5 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i -5))) (ret w))))",
		},
		[]any{
			"rev-ow-pos-pair-tag1-cdr",
			"(air-module ow6 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 1)))\n                    (= (w val) (l.load val q (i 15))) (ret w))))",
		},
	}
	e8 := xaAirM4aCheckPassAll(owPos, nil, e7)
	if (e8 == nil) {
		return []any{true, "xa-air-m4a-selftest"}
	} else {
		return []any{nil, "xa-air-m4a-selftest", reverse(e8)}
	}
}

