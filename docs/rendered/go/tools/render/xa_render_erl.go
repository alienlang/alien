// [Alien pure view (go) | 183 fns, 0 structs | 0 effectful]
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
func alListHeadOr(xs any, d any) any {
	if xs == nil {
		return d
	}
	switch v := xs.(type) {
	case AlPair:
		return v.Head
	case []any:
		if len(v) == 0 {
			return d
		}
		return v[0]
	default:
		panic("list-head-or: expected list")
	}
}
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
func alValues(xs ...any) []any { return xs }

// Erlang reserved keywords (OTP 27+, including maybe/else)
func xarErlKw() map[any]any {
	return xarListToSet(
		[]any{
			"after",
			"and",
			"andalso",
			"band",
			"begin",
			"bnot",
			"bor",
			"bsl",
			"bsr",
			"bxor",
			"case",
			"catch",
			"cond",
			"div",
			"end",
			"fun",
			"if",
			"let",
			"not",
			"of",
			"or",
			"orelse",
			"receive",
			"rem",
			"try",
			"when",
			"xor",
			"maybe",
			"else",
		},
	)
}

// Auto-imported Erlang BIFs that user-defined top-level functions must not shadow
func xarErlBifs() any {
	return xarListToSet(
		[]any{
			"abs",
			"apply",
			"atom_to_binary",
			"atom_to_list",
			"binary_part",
			"binary_to_atom",
			"binary_to_existing_atom",
			"binary_to_float",
			"binary_to_integer",
			"binary_to_list",
			"binary_to_term",
			"bit_size",
			"bitstring_to_list",
			"byte_size",
			"ceil",
			"date",
			"demonitor",
			"element",
			"erase",
			"error",
			"exit",
			"float",
			"float_to_binary",
			"float_to_list",
			"floor",
			"garbage_collect",
			"get",
			"get_keys",
			"group_leader",
			"halt",
			"hd",
			"integer_to_binary",
			"integer_to_list",
			"iolist_size",
			"iolist_to_binary",
			"is_alive",
			"is_atom",
			"is_binary",
			"is_bitstring",
			"is_boolean",
			"is_float",
			"is_function",
			"is_integer",
			"is_list",
			"is_map",
			"is_map_key",
			"is_number",
			"is_pid",
			"is_port",
			"is_process_alive",
			"is_record",
			"is_reference",
			"is_tuple",
			"length",
			"link",
			"list_to_atom",
			"list_to_binary",
			"list_to_bitstring",
			"list_to_existing_atom",
			"list_to_float",
			"list_to_integer",
			"list_to_pid",
			"list_to_port",
			"list_to_ref",
			"list_to_tuple",
			"make_ref",
			"map_get",
			"map_size",
			"max",
			"min",
			"monitor",
			"monitor_node",
			"node",
			"nodes",
			"now",
			"open_port",
			"pid_to_list",
			"port_close",
			"port_command",
			"port_connect",
			"port_control",
			"pre_loaded",
			"process_flag",
			"process_info",
			"processes",
			"purge_module",
			"put",
			"register",
			"registered",
			"round",
			"self",
			"setelement",
			"size",
			"spawn",
			"spawn_link",
			"spawn_monitor",
			"spawn_opt",
			"split_binary",
			"statistics",
			"term_to_binary",
			"throw",
			"time",
			"tl",
			"trunc",
			"tuple_size",
			"tuple_to_list",
			"unlink",
			"unregister",
			"whereis",
		},
	)
}

// Reserved helper names emitted by this renderer
func xarErlHelperNames() any {
	return []any{
		"al_truthy",
		"al_assert",
		"al_div",
		"al_mod",
		"al_wrap",
		"al_equal",
		"al_eq",
		"al_vec",
		"al_at",
		"al_map_get_or",
		"al_vec_get_or",
		"al_list_head_or",
		"al_try_parse_lisp",
		"al_put",
		"al_len",
		"al_sub",
		"al_nth",
		"al_cons",
		"al_car",
		"al_cdr",
		"al_str",
		"al_int",
		"al_f64",
		"al_sym",
		"al_vec_sum",
		"al_apply",
		"al_future",
		"al_force",
		"al_try",
		"al_while",
		"al_pairp",
		"al_null",
		"al_vecp",
		"al_futurep",
		"al_toplevel",
	}
}

// Check whether an ASCII byte is a lowercase letter `a`..`z` for Erlang atom/variable classification.
func xarErlIsLower(cc any) any {
	return ((cc >= 97) && (cc <= 122))
}

// Check whether an ASCII byte is an uppercase letter `A`..`Z` for Erlang variable classification.
func xarErlIsUpper(cc any) any {
	return ((cc >= 65) && (cc <= 90))
}

// Check whether an ASCII byte is an ASCII digit `0`..`9`.
func xarErlIsDigit(cc any) any {
	return ((cc >= 48) && (cc <= 57))
}

// Lowercase an ASCII uppercase byte and return it as a 1-byte string for Erlang atom sanitization.
func xarErlLowCc(cc any) any {
	if alTruthy(xarErlIsUpper(cc)) {
		return bytesByte(alWrap((cc + 32)))
	} else {
		return bytesByte(cc)
	}
}

// Format a byte as an Erlang `\x{NN}` escape for control characters or non-UTF-8 raw bytes.
func xarErlHexEsc(cc any) any {
	return alCat("\\x{", xarHexNibble((alShr(cc, 4) & 15)), xarHexNibble((cc & 15)), "}")
}

// Valid Erlang string / single-quoted atom escaper (handles UTF-8 and raw bytes)
func xarErlEscapeQuotedLoop(s any, i any, n any, qcc any, seg any, acc any) any {
	if (i >= n) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		qstr := bytesByte(qcc)
		return bytesConcat(alCons(qstr, reverse(alCons(qstr, acc2))))
	} else {
		cc := alAt(s, i)
		if ((cc == qcc) || (cc == 92) || (cc < 32) || (cc == 127)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			rep := func() any {
				if (cc == 10) {
					return "\\n"
				} else if (cc == 13) {
					return "\\r"
				} else if (cc == 9) {
					return "\\t"
				} else if (cc == 92) {
					return "\\\\"
				} else if (cc == 34) {
					return "\\\""
				} else if (cc == 39) {
					return "\\'"
				} else {
					return xarErlHexEsc(cc)
				}
			}()
			return xarErlEscapeQuotedLoop(s, alWrap((i + 1)), n, qcc, alWrap((i + 1)), alCons(rep, acc2))
		} else if (cc >= 128) {
			k := xarUtf8SeqLen(s, i, n)
			if (k > 0) {
				return xarErlEscapeQuotedLoop(s, alWrap((i + k)), n, qcc, seg, acc)
			} else {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xarErlEscapeQuotedLoop(
					s,
					alWrap((i + 1)),
					n,
					qcc,
					alWrap((i + 1)),
					alCons(xarErlHexEsc(cc), acc2),
				)
			}
		} else {
			return xarErlEscapeQuotedLoop(s, alWrap((i + 1)), n, qcc, seg, acc)
		}
	}
}

// Wrap a byte string as a double-quoted Erlang string literal with lossless UTF-8 and raw-byte escaping.
func xarErlEscapeStr(s any) any {
	return xarErlEscapeQuotedLoop(s, 0, alLen(s), 34, 0, nil)
}

// Wrap a raw symbol string as a single-quoted Erlang atom literal with lossless escaping.
func xarErlEscapeAtomQ(s any) any {
	return xarErlEscapeQuotedLoop(s, 0, alLen(s), 39, 0, nil)
}

// Check if raw string is a valid bare unquoted Erlang atom
func xarErlBareAtomCharsP(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		cc := alAt(s, i)
		if (alTruthy(xarErlIsLower(cc)) || alTruthy(xarErlIsDigit(cc)) || (cc == 95)) {
			return xarErlBareAtomCharsP(s, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Check whether a raw string is a valid unquoted Erlang atom that does not collide with Erlang keywords.
func xarErlBareAtomP(s any, kw any) any {
	n := alLen(s)
	return alAnd(
		(n > 0),
		func() any {
			return alAnd(
				xarErlIsLower(alAt(s, 0)),
				func() any {
					return alAnd(xarErlBareAtomCharsP(s, 1, n), func() any { return (!(alHas(kw, s))) })
				},
			)
		},
	)
}

// Compute a deterministic 32-bit FNV-1a hash of byte string `s` using 61-bit fixnum arithmetic.
func xarFnv1aLoop(s any, i any, n any, h any) any {
	if (i >= n) {
		return h
	} else {
		return xarFnv1aLoop(s, alWrap((i + 1)), n, (alWrap(((h ^ alAt(s, i)) * 16777619)) & 4294967295))
	}
}

// Format a 32-bit FNV-1a hash as 8 lowercase hexadecimal digits for deterministic long-atom suffixes.
func xarHashHex8(s any) any {
	h := xarFnv1aLoop(s, 0, alLen(s), 2166136261)
	return alCat(xarHexNibble((alShr(h, 28) & 15)), xarHexNibble((alShr(h, 24) & 15)), xarHexNibble((alShr(h, 20) & 15)), xarHexNibble((alShr(h, 16) & 15)), xarHexNibble((alShr(h, 12) & 15)), xarHexNibble((alShr(h, 8) & 15)), xarHexNibble((alShr(h, 4) & 15)), xarHexNibble((h & 15)))
}

// Step back from `lim` past UTF-8 continuation bytes so slicing `s` at the returned offset never splits
// a valid multi-byte UTF-8 sequence.
func xarUtf8SafeCut(s any, lim any) any {
	if (lim <= 0) {
		return 0
	} else {
		b := alAt(s, lim)
		if ((b >= 128) && (b <= 191)) {
			return xarUtf8SafeCut(s, alWrap((lim - 1)))
		} else {
			return lim
		}
	}
}

// Measure the BEAM UTF-8 byte length of an escaped Erlang atom (valid UTF-8 sequences keep their
// byte length; ill-formed bytes `>= 128` escape to `\x{XX}` which occupies 2 UTF-8 bytes in BEAM).
func xarErlAtomUtf8Len(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		cc := alAt(s, i)
		if (cc < 128) {
			return xarErlAtomUtf8Len(s, alWrap((i + 1)), n, alWrap((acc + 1)))
		} else {
			k := xarUtf8SeqLen(s, i, n)
			if (k > 0) {
				return xarErlAtomUtf8Len(s, alWrap((i + k)), n, alWrap((acc + k)))
			} else {
				return xarErlAtomUtf8Len(s, alWrap((i + 1)), n, alWrap((acc + 2)))
			}
		}
	}
}

// Find the largest raw byte prefix offset of `s` whose BEAM UTF-8 atom length does not exceed `lim`,
// never splitting a valid multi-byte UTF-8 sequence.
func xarErlAtomUtf8Cut(s any, i any, n any, lim any, acc any) any {
	if (i >= n) {
		return i
	} else {
		cc := alAt(s, i)
		if (cc < 128) {
			if (alWrap((acc + 1)) > lim) {
				return i
			} else {
				return xarErlAtomUtf8Cut(s, alWrap((i + 1)), n, lim, alWrap((acc + 1)))
			}
		} else {
			k := xarUtf8SeqLen(s, i, n)
			if (k > 0) {
				if (alWrap((acc + k)) > lim) {
					return i
				} else {
					return xarErlAtomUtf8Cut(s, alWrap((i + k)), n, lim, alWrap((acc + k)))
				}
			} else if (alWrap((acc + 2)) > lim) {
				return i
			} else {
				return xarErlAtomUtf8Cut(s, alWrap((i + 1)), n, lim, alWrap((acc + 2)))
			}
		}
	}
}

// Cap an Erlang atom or identifier string to `max-len` BEAM UTF-8 bytes (below BEAM's 255-byte hard
// limit) by keeping a sequence-safe prefix plus a deterministic `_h<8hex>` suffix.
func xarErlCapAtom(s any, maxLen any) any {
	n := alLen(s)
	if (xarErlAtomUtf8Len(s, 0, n, 0) <= maxLen) {
		return s
	} else {
		cut := xarErlAtomUtf8Cut(s, 0, n, alWrap((maxLen - 10)), 0)
		return alCat(alSub(s, 0, cut), "_h", xarHashHex8(s))
	}
}

// Render an Alien symbol as a bare Erlang atom when valid, or a single-quoted Erlang atom otherwise,
// capping BEAM UTF-8 atom length safely below BEAM's 255-byte limit.
func xarErlAtomLit(raw any, kw any) any {
	r := xarErlCapAtom(raw, 240)
	if alTruthy(xarErlBareAtomP(r, kw)) {
		return r
	} else {
		return xarErlEscapeAtomQ(r)
	}
}

// Sanitize raw Alien identifier to lowercase unquoted Erlang atom base
func xarErlSanAtomLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		cc := alAt(s, i)
		if ((cc == 45) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 62)) {
			return xarErlSanAtomLoop(s, alWrap((i + 2)), n, alCons("_to_", acc))
		} else if (cc == 45) {
			return xarErlSanAtomLoop(s, alWrap((i + 1)), n, alCons("_", acc))
		} else if (alTruthy(xarErlIsLower(cc)) || alTruthy(xarErlIsDigit(cc)) || (cc == 95)) {
			return xarErlSanAtomLoop(s, alWrap((i + 1)), n, alCons(bytesByte(cc), acc))
		} else if alTruthy(xarErlIsUpper(cc)) {
			return xarErlSanAtomLoop(s, alWrap((i + 1)), n, alCons(xarErlLowCc(cc), acc))
		} else {
			tok := xarSanSpecial(cc, nil, (!(acc == nil)))
			return xarErlSanAtomLoop(s, alWrap((i + 1)), n, alCons(tok, acc))
		}
	}
}

// Ensure a sanitized Erlang atom starts with a lowercase letter (prefixing `a_`), stays safely below
// BEAM's 255-char atom cap, and avoids Erlang keywords by appending `_`.
func xarErlFixAtomHead(s any, kw any) any {
	s1 := func() any { if (alLen(s) == 0) { return "a_sym" }; return s }()
	c0 := alAt(s1, 0)
	s2 := func() any { if alTruthy(xarErlIsLower(c0)) { return s1 }; return alCat("a_", s1) }()
	s3 := xarErlCapAtom(s2, 220)
	if alHas(kw, s3) {
		return alCat(s3, "_")
	} else {
		return s3
	}
}

// Compute the base lowercase unquoted Erlang atom name for an Alien identifier, mapping `_` to `a_wild`.
func xarErlSanAtomBase(raw any, kw any) any {
	if alEqual(raw, "_") {
		return "a_wild"
	} else {
		return xarErlFixAtomHead(xarErlSanAtomLoop(raw, 0, alLen(raw), nil), kw)
	}
}

// Sanitize and `_`-join dot-separated module path segments into a single lowercase Erlang atom.
func xarErlModSegsLoop(segs any, kw any, acc any) any {
	if (segs == nil) {
		return xarErlFixAtomHead(stringJoin(reverse(acc), "_"), kw)
	} else {
		return xarErlModSegsLoop(alTail(segs), kw, alCons(xarErlSanAtomBase(alHead(segs), kw), acc))
	}
}

// Convert a dotted Alien module name into a valid unquoted Erlang module atom.
func xarErlModAtom(mraw any, kw any) any {
	segs := xarSplitDotLoop(mraw, 0, alLen(mraw), 0, nil)
	return xarErlModSegsLoop(segs, kw, nil)
}

// Precompute base Erlang atom identifiers and a raw-to-base map in one pass so collision assignment avoids re-sanitizing symbols.
func xarErlMangleBasesAndMap(names any, kw any, bases any, bmap any) (any, any) {
	if (names == nil) {
		return bases, bmap
	} else {
		raw := alHead(names)
		b := xarErlSanAtomBase(raw, kw)
		return xarErlMangleBasesAndMap(alTail(names), kw, alPut(bases, b, true), alPut(bmap, raw, b))
	}
}

// Assign unique Erlang atom identifiers across all symbols while populating the `scache` memo table.
func xarErlMangleAssign2(names any, kw any, bases any, bmap any, taken any, ov any, scache any, udefs any) (any, any, any) {
	if (names == nil) {
		return taken, ov, scache
	} else {
		raw := alHead(names)
		b := alGet(bmap, raw)
		hit := alGet(taken, b)
		bifOk := (alEqual(hit, alSym("bif")) && (alGet(udefs, raw) == nil))
		if (alEqual(raw, "_") || (hit == nil) || alTruthy(bifOk)) {
			return xarErlMangleAssign2(
				alTail(names),
				kw,
				bases,
				bmap,
				alPut(taken, b, raw),
				ov,
				alPut(scache, raw, b),
				udefs,
			)
		} else {
			cand := xarMangleFresh(b, 2, taken, bases)
			return xarErlMangleAssign2(
				alTail(names),
				kw,
				bases,
				bmap,
				alPut(taken, cand, raw),
				alPut(ov, alCat("mg: ", raw), cand),
				alPut(scache, raw, cand),
				udefs,
			)
		}
	}
}

// Seed the Erlang mangling table with auto-imported BIF names marked `'bif` so only user-defined functions of the same name get suffixed.
func xarErlMarkBifs(ks any, taken any) any {
	if (ks == nil) {
		return taken
	} else {
		return xarErlMarkBifs(alTail(ks), alPut(taken, alHead(ks), alSym("bif")))
	}
}

// Collect user-defined function, macro, and `defvar` names across top-level and module forms to protect Erlang BIFs and helpers.
func xarErlCollectAllUdefs(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		f := alHead(stk)
		rest := alTail(stk)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarErlCollectAllUdefs(rest, acc)
		} else if ((alEq(alHead(f), alSym("def")) ||
				alEq(alHead(f), alSym("defun")) ||
				alEq(alHead(f), alSym("def-")) ||
				alEq(alHead(f), alSym("defun-local"))) &&
			pairp(alTail(f)) &&
			alTruthy(xarFnHdrP(alHead(alTail(f))))) {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			return xarErlCollectAllUdefs(rest, alPut(acc, fraw, true))
		} else if ((alEq(alHead(f), alSym("defmacro")) || alEq(alHead(f), alSym("defvar"))) &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f)))) {
			return xarErlCollectAllUdefs(rest, alPut(acc, alStr(alHead(alTail(f))), true))
		} else if (alEq(alHead(f), alSym("module")) && pairp(alTail(f))) {
			return xarErlCollectAllUdefs(xarAppendFast(alTail(alTail(f)), rest), acc)
		} else {
			return xarErlCollectAllUdefs(rest, acc)
		}
	}
}

// Build the per-program Erlang keyword, `scache`, and injective atom mangling map preventing symbol, BIF, and `al_*` helper collisions.
func xarErlBuildMangle(forms any, stbl any) any {
	kw00 := alPut(xarErlKw(), "qm-on", true)
	kw0 := xarTopSlashMarks(stbl, xarMergeMap(kw00, xarQualModsLoop(forms, map[any]any{})))
	names := xarCollectSyms(forms, nil, map[any]any{}, nil)
	udefs := xarErlCollectAllUdefs(forms, map[any]any{})
	bifs := xarErlBifs()
	taken0 := xarErlMarkBifs(mapKeys(bifs), xarListToSet(xarErlHelperNames()))
	bases, bmap := xarErlMangleBasesAndMap(names, kw0, map[any]any{}, map[any]any{})
	taken, ov, scache := xarErlMangleAssign2(names, kw0, bases, bmap, taken0, map[any]any{}, map[any]any{}, udefs)
	return alPut(xarMangleMarks(mapKeys(taken), xarMergeMap(kw0, ov)), alSym("scache"), scache)
}

// Look up the injective mangled Erlang atom via `scache` fast path, `mg:` override, or base atom sanitization.
func xarErlAtomIdent(raw any, kw any) any {
	sc := alGet(kw, alSym("scache"))
	shit := func() any { if (sc == nil) { return nil }; return alGet(sc, raw) }()
	if (!(shit == nil)) {
		return shit
	} else {
		hit := alGet(kw, alCat("mg: ", raw))
		if (!(hit == nil)) {
			return hit
		} else {
			return xarErlSanAtomBase(raw, kw)
		}
	}
}

// Sanitize Alien variable name to valid Erlang variable ([A-Z_][A-Za-z0-9_]*)
func xarErlVarLoop(s any, i any, n any, capNext any, acc any) any {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		cc := alAt(s, i)
		if ((cc == 45) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 62)) {
			return xarErlVarLoop(s, alWrap((i + 2)), n, true, alCons("To", acc))
		} else if ((cc == 45) || (cc == 95)) {
			return xarErlVarLoop(s, alWrap((i + 1)), n, true, acc)
		} else if (alTruthy(xarErlIsLower(cc)) || alTruthy(xarErlIsUpper(cc)) || alTruthy(xarErlIsDigit(cc))) {
			ch := func() any { if (alTruthy(capNext) && alTruthy(xarErlIsLower(cc))) { return xarCapCc(cc) }; return bytesByte(cc) }()
			return xarErlVarLoop(s, alWrap((i + 1)), n, nil, alCons(ch, acc))
		} else {
			tok := xarSanSpecial(cc, true, (!(acc == nil)))
			return xarErlVarLoop(s, alWrap((i + 1)), n, true, alCons(tok, acc))
		}
	}
}

// Convert an Alien variable name into a valid Erlang variable base matching `[A-Z_][A-Za-z0-9_]*`,
// capping length safely below BEAM's 255-char limit.
func xarErlVarBase(raw any) any {
	res := func() any {
		if alEqual(raw, "_") {
			return "_"
		} else if (alLen(raw) == 0) {
			return "V"
		} else if (alAt(raw, 0) == 95) {
			rest := xarErlVarLoop(raw, 1, alLen(raw), true, nil)
			if (alLen(rest) == 0) {
				return "_V"
			} else {
				return alCat("_", rest)
			}
		} else {
			b := xarErlVarLoop(raw, 0, alLen(raw), true, nil)
			if (alLen(b) == 0) {
				return "V"
			} else if alTruthy(xarErlIsUpper(alAt(b, 0))) {
				return b
			} else if alTruthy(xarErlIsLower(alAt(b, 0))) {
				return alCat(xarCapCc(alAt(b, 0)), alSub(b, 1, alLen(b)))
			} else {
				return alCat("V", b)
			}
		}
	}()
	if (alLen(res) > 220) {
		return xarErlCapAtom(res, 220)
	} else {
		return res
	}
}

// Erlang env: (vec rmap used kw curmod aliases unqual funs vars)
func xarErlEnvMake(rmap any, used any, kw any, curmod any, aliases any, unqual any, funs any, vars any) any {
	return []any{rmap, used, kw, curmod, aliases, unqual, funs, vars}
}

// Read the local variable rename map slot from an Erlang renderer environment vector.
func xarErlEnvRmap(e any) any {
	return alAt(e, 0)
}

// Read the set of already-allocated Erlang variable names from an Erlang environment vector.
func xarErlEnvUsed(e any) any {
	return alAt(e, 1)
}

// Read the keyword and injective mangling map slot from an Erlang environment vector.
func xarErlEnvKw(e any) any {
	return alAt(e, 2)
}

// Read the enclosing lowercase module name (or nil at top level) from an Erlang environment vector.
func xarErlEnvCurmod(e any) any {
	return alAt(e, 3)
}

// Read the imported module alias map slot from an Erlang environment vector.
func xarErlEnvAliases(e any) any {
	return alAt(e, 4)
}

// Read the unqualified-import lookup map slot from an Erlang environment vector.
func xarErlEnvUnqual(e any) any {
	return alAt(e, 5)
}

// Read the prescanned function name/arity table slot from an Erlang environment vector.
func xarErlEnvFuns(e any) any {
	return alAt(e, 6)
}

// Read the prescanned zero-arity `defvar` thunk table slot from an Erlang environment vector.
func xarErlEnvVars(e any) any {
	return alAt(e, 7)
}

// Return a copy of an Erlang environment with an updated set of allocated variable names, reusing `e` when unchanged.
func xarErlEnvWithUsed(e any, used any) any {
	if alEq(xarErlEnvUsed(e), used) {
		return e
	} else {
		return xarErlEnvMake(
			xarErlEnvRmap(e),
			used,
			xarErlEnvKw(e),
			xarErlEnvCurmod(e),
			xarErlEnvAliases(e),
			xarErlEnvUnqual(e),
			xarErlEnvFuns(e),
			xarErlEnvVars(e),
		)
	}
}

// Return a copy of an Erlang environment with updated current module, import aliases, and unqualified imports.
func xarErlEnvWithMod(e any, curmod any, aliases any, unqual any) any {
	return xarErlEnvMake(
		xarErlEnvRmap(e),
		xarErlEnvUsed(e),
		xarErlEnvKw(e),
		curmod,
		aliases,
		unqual,
		xarErlEnvFuns(e),
		xarErlEnvVars(e),
	)
}

// Probe `Base_1`, `Base_2`, ... until finding an unused Erlang variable name to preserve single-assignment semantics.
func xarErlFreshVarLoop(base any, k any, used any) any {
	cand := alCat(base, "_", alStr(k))
	if alHas(used, cand) {
		return xarErlFreshVarLoop(base, alWrap((k + 1)), used)
	} else {
		return cand
	}
}

// Allocate a fresh single-assignment Erlang variable for a binding (keeping `_` blank) and record it in the scope.
func xarErlAllocVar(rawSym any, env any) (any, any) {
	raw := func() any { if symbolp(rawSym) { return alStr(rawSym) }; return "_v" }()
	if alEqual(raw, "_") {
		return "_", env
	} else {
		base := xarErlVarBase(raw)
		used := xarErlEnvUsed(env)
		chosen := func() any { if alHas(used, base) { return xarErlFreshVarLoop(base, 1, used) }; return base }()
		nrmap := alPut(xarErlEnvRmap(env), raw, chosen)
		nused := alPut(used, chosen, true)
		return chosen, xarErlEnvMake(
			nrmap,
			nused,
			xarErlEnvKw(env),
			xarErlEnvCurmod(env),
			xarErlEnvAliases(env),
			xarErlEnvUnqual(env),
			xarErlEnvFuns(env),
			xarErlEnvVars(env),
		)
	}
}

// Allocate a fresh synthetic Erlang temporary variable (e.g. `AlCond_1`, `Result_1`) and mark it used.
func xarErlFreshTmp(pfx any, env any) (any, any) {
	used := xarErlEnvUsed(env)
	chosen := xarErlFreshVarLoop(pfx, 1, used)
	return chosen, xarErlEnvWithUsed(env, alPut(used, chosen, true))
}

// Float literal normalizer (Erlang requires digits on both sides of '.', no NaN/Inf literals)
func xarErlFindCharLoop(s any, i any, n any, cc any) any {
	if (i >= n) {
		return -1
	} else if (alAt(s, i) == cc) {
		return i
	} else {
		return xarErlFindCharLoop(s, alWrap((i + 1)), n, cc)
	}
}

// Normalize numeric string syntax to satisfy Erlang's strict float grammar requiring digits on both sides of `.`.
func xarErlFixFloatStr(s any) any {
	n := alLen(s)
	dot := xarErlFindCharLoop(s, 0, n, 46)
	el := xarErlFindCharLoop(s, 0, n, 101)
	eu := xarErlFindCharLoop(s, 0, n, 69)
	epos := func() any { if (el >= 0) { return el }; return eu }()
	if ((dot < 0) && (epos >= 0)) {
		return alCat(alSub(s, 0, epos), ".0", alSub(s, epos, n))
	} else if (dot < 0) {
		return alCat(s, ".0")
	} else if (dot == 0) {
		return alCat("0", s)
	} else if ((dot == 1) && (alAt(s, 0) == 45)) {
		return alCat("-0", alSub(s, 1, n))
	} else if (alWrap((dot + 1)) == n) {
		return alCat(s, "0")
	} else if ((epos >= 0) && (alWrap((dot + 1)) == epos)) {
		return alCat(alSub(s, 0, alWrap((dot + 1))), "0", alSub(s, epos, n))
	} else {
		return s
	}
}

// Render an f64 literal for Erlang, mapping NaN and +/-Inf to atoms (`al_nan`, `al_inf`, `al_neg_inf`) since BEAM rejects non-finite floats.
func xarErlF64Lit(x any) any {
	t0 := alStr(x)
	if (!(x == x)) {
		return "al_nan"
	} else if alEqual(t0, "inf") {
		return "al_inf"
	} else if alEqual(t0, "-inf") {
		return "al_neg_inf"
	} else {
		return xarErlFixFloatStr(t0)
	}
}

// Dispatch numeric literals to Erlang's float normalizer or exact arbitrary-precision integer printing.
func xarErlNumLit(x any) any {
	if f64p(x) {
		return xarErlF64Lit(x)
	} else {
		return alStr(x)
	}
}

// Render a compacted single-line `% Alien: (...)` source annotation comment for `--annotate` mode.
func xarErlAnnotateLine(form any) any {
	raw := formatSexp(form)
	cmp := xarCompactStrLoop(raw, 0, alLen(raw), 0, nil, nil)
	return alCat("% Alien: ", cmp, "\n")
}

// Verify whether a file contains exactly one top-level `(module ...)` form and no sibling top-level forms.
func xarErlDetectSingleModLoop(forms any, found any) any {
	if (forms == nil) {
		return found
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEq(alHead(f), alSym("module")) &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f))) &&
			(found == nil)) {
			return xarErlDetectSingleModLoop(alTail(forms), stringDowncase(alStr(alHead(alTail(f)))))
		} else {
			return nil
		}
	}
}

// Return the lowercased name of the sole top-level `(module ...)` form, or nil if the file has multiple/other top-level forms.
func xarErlSingleMod(forms any) any {
	return xarErlDetectSingleModLoop(forms, nil)
}

// Check whether a module name is the file's sole top-level module so its definitions omit redundant `mod__` prefixes.
func xarErlIsSingleModP(mlow any, stbl any) any {
	return ((!(mlow == nil)) && (!(stbl == nil)) && alEqual(alGet(stbl, "__erl_single_mod"), mlow))
}

// Compute a function or record's Erlang atom name, prefixing `mod__` when multiple modules share one Erlang module.
func xarErlFlatFnName(raw any, curmod any, kw any, stbl any) any {
	base := xarErlAtomIdent(raw, kw)
	if ((curmod == nil) || alTruthy(xarErlIsSingleModP(curmod, stbl))) {
		return base
	} else {
		return xarErlFixAtomHead(alCat(xarErlModAtom(curmod, kw), "__", base), kw)
	}
}

// Compute a function's Erlang arity from its parameter list, skipping the `&rest` marker itself so a
// variadic tail counts as the single list argument callers pack it into.
func xarErlCountParamsLoop(ps any, isMacro any, acc any) any {
	if (ps == nil) {
		return acc
	} else if pairp(ps) {
		if (symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
			return xarErlCountParamsLoop(alTail(ps), isMacro, acc)
		} else {
			return xarErlCountParamsLoop(alTail(ps), isMacro, alWrap((acc + 1)))
		}
	} else if symbolp(ps) {
		return alWrap((acc + 1))
	} else {
		return acc
	}
}

// Return the number of fixed leading parameters of a variadic function or `defmacro`, or -1 when the
// parameter list is fixed-arity. A dotted tail `(a . xs)` counts as variadic only for `defmacro`, so
// ordinary dotted-tail functions keep the same shape Python, JS, TS, Rust, and Go give them.
func xarFnFixedArity(ps any, allowDot any, acc any) any {
	if (ps == nil) {
		return -1
	} else if pairp(ps) {
		if (symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
			if pairp(alTail(ps)) {
				return acc
			} else {
				return -1
			}
		} else {
			return xarFnFixedArity(alTail(ps), allowDot, alWrap((acc + 1)))
		}
	} else if symbolp(ps) {
		if alTruthy(allowDot) {
			return acc
		} else {
			return -1
		}
	} else {
		return -1
	}
}

// Bind function or lambda parameters to fresh Erlang variables while collecting `-spec` types,
// refinement predicates, and `!unique` notes (skipping the `&rest` marker itself).
func xarErlBindParamsEx(ps any, isMacro any, env any, stbl any, accN any, accT any, accP any, accU any) any {
	if (ps == nil) {
		return alValues(reverse(accN), reverse(accT), reverse(accP), reverse(accU), env)
	} else if pairp(ps) {
		if (symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
			return xarErlBindParamsEx(alTail(ps), isMacro, env, stbl, accN, accT, accP, accU)
		} else {
			sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(ps))
			nm, env2 := xarErlAllocVar(sym, env)
			tys := func() any { if alTruthy(hasTy) { return xarErlRenderType(ty, env, stbl, nil) }; return nil }()
			naccP := func() any { if alTruthy(hasPred) { return alCons(pred, accP) }; return accP }()
			naccU := func() any { if (alTruthy(hasTy) && alTruthy(xarTyIsUniqueP(ty))) { return alCons(alCat(nm, ": ", alStr(ty)), accU) }; return accU }()
			return xarErlBindParamsEx(
				alTail(ps),
				isMacro,
				env2,
				stbl,
				alCons(nm, accN),
				alCons(tys, accT),
				naccP,
				naccU,
			)
		}
	} else if symbolp(ps) {
		nm, env2 := xarErlAllocVar(ps, env)
		return alValues(reverse(alCons(nm, accN)), reverse(alCons(nil, accT)), reverse(accP), reverse(accU), env2)
	} else {
		return alValues(reverse(accN), reverse(accT), reverse(accP), reverse(accU), env)
	}
}

// Render a list of Alien type expressions into Erlang `-type`/`-spec` syntax strings.
func xarErlRenderTypeList(tys any, env any, stbl any, tpset any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		return xarErlRenderTypeList(
			alTail(tys),
			env,
			stbl,
			tpset,
			alCons(xarErlRenderType(alHead(tys), env, stbl, tpset), acc),
		)
	}
}

// Resolve a user type reference in Erlang across module-qualified, module-local, and imported scopes,
// returning `(values rendered-name is-remote)`.
func xarErlResolveTypeAtom(raw any, env any, stbl any) (any, any) {
	kw := xarErlEnvKw(env)
	low := stringDowncase(raw)
	cm := xarErlEnvCurmod(env)
	if ((!(cm == nil)) && alTruthy(xarModHasTypeP(cm, low, stbl))) {
		return xarErlFlatFnName(raw, cm, kw, stbl), nil
	} else {
		n := alLen(raw)
		sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
		if ((sl > 0) &&
			(alWrap((sl + 1)) < n) &&
			alTruthy(xarQualPrefixOk(raw, alSub(raw, 0, sl), kw)) &&
			(!(alTruthy(xarTopTypeP(raw, stbl))))) {
			pfx := stringDowncase(alSub(raw, 0, sl))
			mem := alSub(raw, alWrap((sl + 1)), n)
			al := xarErlEnvAliases(env)
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			if alTruthy(xarInlineModP(tm, stbl)) {
				return xarErlFlatFnName(mem, tm, kw, stbl), nil
			} else {
				return alCat(xarErlModAtom(tm, kw), ":", xarErlAtomIdent(mem, kw)), true
			}
		} else if alTruthy(func() any {
			uq := xarErlEnvUnqual(env)
			tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
			return alAnd(
				(!(tm == nil)),
				func() any {
					return alAnd(xarInlineModP(tm, stbl), func() any { return xarModHasTypeP(tm, low, stbl) })
				},
			)
		}()) {
			return xarErlFlatFnName(raw, alGet(xarErlEnvUnqual(env), low), kw, stbl), nil
		} else {
			return xarErlAtomIdent(low, kw), nil
		}
	}
}

// Convert a type parameter name to a valid Erlang type variable, mapping bare `_` to `_V` so `erlc` never rejects `-type t(_)`.
func xarErlTvarName(tp any) any {
	v := xarErlVarBase(tp)
	if alEqual(v, "_") {
		return "_V"
	} else {
		return v
	}
}

// Translate an Alien gradual type expression into idiomatic Erlang Dialyzer type syntax (`integer()`, `list(...)`, `fun(...)`, etc.).
func xarErlRenderType(ty0 any, env any, stbl any, tpset any) any {
	ty := xarCanonOrNilTy(ty0)
	effTp := xarEffTpset(tpset, stbl)
	if symbolp(ty) {
		isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		rawSym := func() any { if alTruthy(isb) { return alSub(alStr(ty), 1, alLen(alStr(ty))) }; return alStr(ty) }()
		if ((!(effTp == nil)) && alHas(effTp, nm)) {
			return xarErlTvarName(nm)
		} else if (alEqual(nm, "i64") || alEqual(nm, "int") || alEqual(nm, "fixnum")) {
			return "integer()"
		} else if alTruthy(xarStrEq2(nm, "f64", "float")) {
			return "float()"
		} else if alTruthy(xarStrEq2(nm, "bool", "boolean")) {
			return "boolean()"
		} else if (alEqual(nm, "str") || alEqual(nm, "string") || alEqual(nm, "slice")) {
			return "string()"
		} else if alTruthy(xarStrEq2(nm, "sym", "symbol")) {
			return "atom()"
		} else if alEqual(nm, "pid") {
			return "pid()"
		} else if (alEqual(nm, "any") || alEqual(nm, "val") || alEqual(nm, "t")) {
			return "any()"
		} else if (alEqual(nm, "f64-vec") || alEqual(nm, "f32-vec")) {
			return "list(float())"
		} else if (alEqual(nm, "i64-vec") || alEqual(nm, "i32-vec") || alEqual(nm, "u8-vec")) {
			return "list(integer())"
		} else if (alEqual(nm, "list") || alEqual(nm, "vec") || alEqual(nm, "vector") || alEqual(nm, "pvec")) {
			return "list()"
		} else if alEqual(nm, "map") {
			return "map()"
		} else if alEqual(nm, "pair") {
			return "{any(), any()}"
		} else if alEqual(nm, "tuple") {
			return "tuple()"
		} else if alEqual(nm, "future") {
			return "any()"
		} else {
			tatom, _rem := xarErlResolveTypeAtom(rawSym, env, stbl)
			return alCat(tatom, "()")
		}
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := xarStripEffTypeArgs(alTail(ty), hn, stbl, xarEnvToModCtx(env))
		rawHd := func() any { if alTruthy(isb) { return alSub(alStr(alHead(ty)), 1, alLen(alStr(alHead(ty)))) }; return alStr(alHead(ty)) }()
		if alEqual(hn, "?") {
			el := func() any { if pairp(args) { return xarErlRenderType(alHead(args), env, stbl, effTp) }; return "any()" }()
			return alCat(el, " | nil")
		} else if alEqual(hn, "tuple") {
			ts := xarErlRenderTypeList(args, env, stbl, effTp, nil)
			return alCat("{", stringJoin(ts, ", "), "}")
		} else if alEqual(hn, "future") {
			return "any()"
		} else if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			el := func() any { if pairp(args) { return xarErlRenderType(alHead(args), env, stbl, effTp) }; return "any()" }()
			return alCat("list(", el, ")")
		} else if alTruthy(xarPrimVecHeadP(hn)) {
			if (xarPrimVecLen(args) < 0) {
				return xarErlRenderType(alHead(ty), env, stbl, effTp)
			} else {
				return alCat("list(", xarErlPrimVecElem(hn), ")")
			}
		} else if alEqual(hn, "map") {
			kt := func() any { if pairp(args) { return xarErlRenderType(alHead(args), env, stbl, effTp) }; return "any()" }()
			vt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarErlRenderType(alHead(alTail(args)), env, stbl, effTp) }; return "any()" }()
			return alCat("#{", kt, " => ", vt, "}")
		} else if alEqual(hn, "pair") {
			at := func() any { if pairp(args) { return xarErlRenderType(alHead(args), env, stbl, effTp) }; return "any()" }()
			bt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarErlRenderType(alHead(alTail(args)), env, stbl, effTp) }; return "any()" }()
			return alCat("{", at, ", ", bt, "}")
		} else if alEqual(hn, "values") {
			ts := xarErlRenderTypeList(args, env, stbl, effTp, nil)
			if (ts == nil) {
				return "{}"
			} else if (alTail(ts) == nil) {
				return alHead(ts)
			} else {
				return alCat("{", stringJoin(ts, ", "), "}")
			}
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			ps := func() any { if (pairp(args) && alTruthy(xarProperListP(alHead(args)))) { return xarErlRenderTypeList(alHead(args), env, stbl, effTp, nil) }; return nil }()
			rt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarErlRenderType(alHead(alTail(args)), env, stbl, effTp) }; return "any()" }()
			return alCat("fun((", stringJoin(ps, ", "), ") -> ", rt, ")")
		} else if alEqual(hn, "struct") {
			if (pairp(args) && (alTail(args) == nil)) {
				return xarErlRenderType(alHead(args), env, stbl, effTp)
			} else {
				return "any()"
			}
		} else if alEqual(hn, "or") {
			ts := xarDedupStrs(xarErlRenderTypeList(xarFlattenOrArgs(args), env, stbl, effTp, nil))
			if (ts == nil) {
				return "any()"
			} else {
				return stringJoin(ts, " | ")
			}
		} else if alEqual(hn, "pid") {
			return "pid()"
		} else {
			tatom, _rem := xarErlResolveTypeAtom(rawHd, env, stbl)
			ts := xarErlRenderTypeList(args, env, stbl, effTp, nil)
			return alCat(tatom, "(", stringJoin(ts, ", "), ")")
		}
	} else {
		return "any()"
	}
}

// Prescan all top-level and module declarations to build function arity tables, `defvar` thunk tables, and the deduplicated `-export([...])` list.
func xarErlCollectFunsLoop(forms any, curmod any, kw any, stbl any, funs any, vars any, exps any, expSeen any) (any, any, any) {
	if (forms == nil) {
		return funs, vars, reverse(exps)
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs, vars, exps, expSeen)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				mlow := stringDowncase(alStr(alHead(alTail(f))))
				f1, v1, e1 := xarErlCollectFunsLoop(alTail(alTail(f)), mlow, kw, stbl, funs, vars, nil, expSeen)
				exps2 := xarRevAppend(e1, exps)
				seen2 := xarErlAddSeenList(e1, expSeen)
				return xarErlCollectFunsLoop(rem, curmod, kw, stbl, f1, v1, exps2, seen2)
			} else if alTruthy(xarImplFormP(f)) {
				return xarErlCollectFunsLoop(
					xarAppendFast(xarImplExpansionDefs(f, stbl), rem),
					curmod,
					kw,
					stbl,
					funs,
					vars,
					exps,
					expSeen,
				)
			} else if ((flen >= 3) &&
				(((alEqual(hn, "def") ||
							alEqual(hn, "defun") ||
							alEqual(hn, "def-") ||
							alEqual(hn, "defun-local")) &&
						alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
					(alEqual(hn, "defmacro") && symbolp(alHead(alTail(f)))))) {
				_fsym, raw, _tps := xarSplitFnHdr(alHead(alTail(f)))
				low := stringDowncase(raw)
				isMac := alEqual(hn, "defmacro")
				plist := alHead(alTail(alTail(f)))
				arity := xarErlCountParamsLoop(plist, isMac, 0)
				fixK := xarFnFixedArity(plist, isMac, 0)
				ename := xarErlFlatFnName(raw, curmod, kw, stbl)
				key := func() any { if (curmod == nil) { return low }; return alCat(curmod, "/", low) }()
				eaKey := alCat(ename, "/", alStr(arity))
				funs0 := alPut(alPut(funs, key, alCons(ename, arity)), alCat("__def_", eaKey), true)
				funs1 := func() any { if (fixK >= 0) { return alPut(funs0, alCat("__var_macro_", key), fixK) }; return funs0 }()
				isPub := xarStrEq2(hn, "def", "defun")
				addExp := alAnd(isPub, func() any { return (!(alHas(expSeen, eaKey))) })
				return xarErlCollectFunsLoop(
					rem,
					curmod,
					kw,
					stbl,
					funs1,
					vars,
					func() any { if alTruthy(addExp) { return alCons(eaKey, exps) }; return exps }(),
					func() any { if alTruthy(addExp) { return alPut(expSeen, eaKey, true) }; return expSeen }(),
				)
			} else if (alEqual(hn, "defvar") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				raw := alStr(alHead(alTail(f)))
				low := stringDowncase(raw)
				ename := xarErlFlatFnName(raw, curmod, kw, stbl)
				key := func() any { if (curmod == nil) { return low }; return alCat(curmod, "/", low) }()
				eaKey := alCat(ename, "/0")
				funs1 := alPut(funs, alCat("__def_", eaKey), true)
				vars1 := alPut(vars, key, ename)
				return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs1, vars1, exps, expSeen)
			} else {
				return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs, vars, exps, expSeen)
			}
		}
	}
}

// Insert a list of exported `name/arity` keys into the export deduplication map.
func xarErlAddSeenList(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		return xarErlAddSeenList(alTail(xs), alPut(m, alHead(xs), true))
	}
}

// Resolve a symbol call target to an Erlang local function, flattened inline-module function, or remote `mod:fn` call.
func xarErlResolveCallTarget(raw any, env any, stbl any) any {
	kw := xarErlEnvKw(env)
	n := alLen(raw)
	sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
	if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(raw, alSub(raw, 0, sl), kw))) {
		pfx := stringDowncase(alSub(raw, 0, sl))
		mem := alSub(raw, alWrap((sl + 1)), n)
		al := xarErlEnvAliases(env)
		tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
		if alTruthy(xarInlineModP(tm, stbl)) {
			return xarErlFlatFnName(mem, tm, kw, stbl)
		} else {
			return alCat(xarErlModAtom(tm, kw), ":", xarErlAtomIdent(mem, kw))
		}
	} else {
		low := stringDowncase(raw)
		cm := xarErlEnvCurmod(env)
		if ((!(cm == nil)) &&
			(alTruthy(xarModHasDefP(cm, low, stbl)) || alHas(xarErlEnvFuns(env), alCat(cm, "/", low)))) {
			return xarErlFlatFnName(raw, cm, kw, stbl)
		} else if alTruthy(func() any {
			uq := xarErlEnvUnqual(env)
			return alAnd(
				(!(uq == nil)),
				func() any {
					return alAnd((!(alGet(uq, low) == nil)), func() any { return xarInlineModP(alGet(uq, low), stbl) })
				},
			)
		}()) {
			return xarErlFlatFnName(raw, alGet(xarErlEnvUnqual(env), low), kw, stbl)
		} else {
			return xarErlAtomIdent(raw, kw)
		}
	}
}

// Look up a function's prescanned `(erlang-name . arity)` pair so bare function-value references emit `fun name/arity`.
func xarErlLookupFunEntry(raw any, env any, stbl any) any {
	funs := xarErlEnvFuns(env)
	kw := xarErlEnvKw(env)
	n := alLen(raw)
	sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
	if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(raw, alSub(raw, 0, sl), kw))) {
		pfx := stringDowncase(alSub(raw, 0, sl))
		meml := stringDowncase(alSub(raw, alWrap((sl + 1)), n))
		al := xarErlEnvAliases(env)
		tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
		return alGet(funs, alCat(tm, "/", meml))
	} else {
		low := stringDowncase(raw)
		cm := xarErlEnvCurmod(env)
		hitCm := func() any { if (cm == nil) { return nil }; return alGet(funs, alCat(cm, "/", low)) }()
		if (!(hitCm == nil)) {
			return hitCm
		} else {
			uq := xarErlEnvUnqual(env)
			tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
			hitUq := func() any { if (tm == nil) { return nil }; return alGet(funs, alCat(tm, "/", low)) }()
			if (!(hitUq == nil)) {
				return hitUq
			} else {
				return alGet(funs, low)
			}
		}
	}
}

// Look up the fixed leading parameter count of a variadic function or `defmacro` (`&rest` or dotted
// tail) in scope, returning nil for fixed-arity callees.
func xarErlLookupVarMacro(raw any, env any, stbl any) any {
	funs := xarErlEnvFuns(env)
	kw := xarErlEnvKw(env)
	n := alLen(raw)
	sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
	if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(raw, alSub(raw, 0, sl), kw))) {
		pfx := stringDowncase(alSub(raw, 0, sl))
		meml := stringDowncase(alSub(raw, alWrap((sl + 1)), n))
		al := xarErlEnvAliases(env)
		tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
		return alGet(funs, alCat("__var_macro_", tm, "/", meml))
	} else {
		low := stringDowncase(raw)
		cm := xarErlEnvCurmod(env)
		hitCm := func() any { if (cm == nil) { return nil }; return alGet(funs, alCat("__var_macro_", cm, "/", low)) }()
		if (!(hitCm == nil)) {
			return hitCm
		} else {
			uq := xarErlEnvUnqual(env)
			tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
			hitUq := func() any { if (tm == nil) { return nil }; return alGet(funs, alCat("__var_macro_", tm, "/", low)) }()
			if (!(hitUq == nil)) {
				return hitUq
			} else {
				return alGet(funs, alCat("__var_macro_", low))
			}
		}
	}
}

// Split rendered call arguments into `k` fixed leading arguments (padding with `nil` if short) plus
// one Erlang list packing all remaining variadic arguments for a `&rest` macro call.
func xarErlPackVarArgs(avals any, k any, acc any) any {
	if (k <= 0) {
		return reverse(alCons(alCat("[", stringJoin(avals, ", "), "]"), acc))
	} else if (avals == nil) {
		return xarErlPackVarArgs(nil, alWrap((k - 1)), alCons("nil", acc))
	} else {
		return xarErlPackVarArgs(alTail(avals), alWrap((k - 1)), alCons(alHead(avals), acc))
	}
}

// Pack an Erlang call's trailing arguments into one list after `k` fixed leading arguments, leaving
// a fixed-arity callee and an under-applied call untouched.
func xarErlPackRestArgs(avals any, k any) any {
	if ((k < 0) || (xarProperListLen(avals) < k)) {
		return avals
	} else {
		return xarErlPackVarArgs(avals, k, nil)
	}
}

// Look up a `defvar` binding in scope so value references emit a zero-arity thunk call `var()`.
func xarErlLookupVarDef(raw any, env any) any {
	vars := xarErlEnvVars(env)
	low := stringDowncase(raw)
	cm := xarErlEnvCurmod(env)
	hitCm := func() any { if (cm == nil) { return nil }; return alGet(vars, alCat(cm, "/", low)) }()
	if (!(hitCm == nil)) {
		return hitCm
	} else {
		return alGet(vars, low)
	}
}

// Resolve ADT variant tag atom (clean idiomatic lowercase atom: None -> none, WorkResult -> work_result)
func xarErlAdtTag(vmem any, kw any) any {
	return xarErlAtomIdent(vmem, kw)
}

// Resolve struct record name atom, keeping a top-level name whose own text contains a slash
// (`|S/a|` -> `s_div_a`) intact instead of reading it as a `module/member` record.
func xarErlStructRecName(raw any, env any, stbl any) any {
	kw := xarErlEnvKw(env)
	key := xarStblResolveKey(raw, env, stbl)
	if (key == nil) {
		return xarErlAtomIdent(raw, kw)
	} else {
		sl := xarLastSlashLoop(key, 0, alLen(key), -1)
		if ((sl > 0) &&
			(alWrap((sl + 1)) < alLen(key)) &&
			alTruthy(xarModHasTypeP(alSub(key, 0, sl), alSub(key, alWrap((sl + 1)), alLen(key)), stbl))) {
			tm := alSub(key, 0, sl)
			mem := alSub(key, alWrap((sl + 1)), alLen(key))
			return xarErlFlatFnName(mem, tm, kw, stbl)
		} else {
			return xarErlAtomIdent(
				func() any { if alEqual(stringDowncase(raw), key) { return raw }; return key }(),
				kw,
			)
		}
	}
}

// Render a quoted list as an Erlang `[...]` list literal, using `[... | Tail]` syntax on improper/dotted tails.
func xarErlQuoteList(xs any, kw any, acc any) any {
	if (xs == nil) {
		return xarFmtDelim("[", "]", reverse(acc), "    ", nil, 100)
	} else if (pairp(xs) && (!(symbolp(alHead(xs)) && alEq(alHead(xs), alSym("__xa_vec_lit"))))) {
		return xarErlQuoteList(alTail(xs), kw, alCons(xarErlRenderQuote(alHead(xs), kw), acc))
	} else {
		tailS := xarErlRenderQuote(xs, kw)
		return alCat("[", stringJoin(reverse(acc), ", "), " | ", tailS, "]")
	}
}

// Render quoted Alien data into Erlang literals (`nil`, `true`, atoms, strings, `{al_vec, [...]}` tuples, or lists).
func xarErlRenderQuote(q any, kw any) any {
	if (q == nil) {
		return "nil"
	} else if alEq(q, true) {
		return "true"
	} else if numberp(q) {
		return alStr(q)
	} else if f64p(q) {
		return xarErlF64Lit(q)
	} else if stringp(q) {
		return xarErlEscapeStr(q)
	} else if symbolp(q) {
		return xarErlAtomLit(alStr(q), kw)
	} else if vecp(q) {
		return alCat("{al_vec, ", xarErlQuoteList(xarVecToList(q), kw, nil), "}")
	} else if pairp(q) {
		if (symbolp(alHead(q)) && alEq(alHead(q), alSym("__xa_vec_lit"))) {
			return alCat("{al_vec, ", xarErlQuoteList(alTail(q), kw, nil), "}")
		} else {
			return xarErlQuoteList(q, kw, nil)
		}
	} else {
		return xarErlEscapeStr(formatSexp(q))
	}
}

// Quasiquote renderer: tracks nesting depth so (unquote x) and (unquote-splicing xs) evaluate only at depth 1.
func xarErlQqListHasSpliceP(xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if (pairp(alHead(xs)) &&
		symbolp(alHead(alHead(xs))) &&
		alEq(alHead(alHead(xs)), alSym("unquote-splicing"))) {
		return true
	} else {
		return xarErlQqListHasSpliceP(alTail(xs))
	}
}

// Render a splice-free quasiquoted list as an Erlang `[...]` (or `[... | Tail]`) list expression while
// threading quasiquote nesting depth.
func xarErlQqPlainList(xs any, env any, stbl any, depth any, acc any) any {
	if (xs == nil) {
		return alValues(alCat("[", stringJoin(reverse(acc), ", "), "]"), xarErlEnvUsed(env))
	} else if pairp(xs) {
		s, u1 := xarErlRenderQqDepth(alHead(xs), env, stbl, depth)
		return xarErlQqPlainList(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, depth, alCons(s, acc))
	} else {
		ts, u1 := xarErlRenderQqDepth(xs, env, stbl, depth)
		return alValues(alCat("[", stringJoin(reverse(acc), ", "), " | ", ts, "]"), u1)
	}
}

// Render a depth-1 quasiquoted list containing `unquote-splicing` by concatenating singleton lists and
// spliced subexpressions with `++`.
func xarErlQqSpliceParts(xs any, env any, stbl any, depth any, acc any) any {
	if (xs == nil) {
		return alValues(alCat("(", stringJoin(reverse(acc), " ++ "), ")"), xarErlEnvUsed(env))
	} else if pairp(xs) {
		it := alHead(xs)
		if ((depth == 1) &&
			pairp(it) &&
			symbolp(alHead(it)) &&
			alEq(alHead(it), alSym("unquote-splicing")) &&
			pairp(alTail(it))) {
			s, u1 := xarErlExpr(alHead(alTail(it)), env, stbl, nil, 0)
			return xarErlQqSpliceParts(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, depth, alCons(s, acc))
		} else {
			s, u1 := xarErlRenderQqDepth(it, env, stbl, depth)
			return xarErlQqSpliceParts(
				alTail(xs),
				xarErlEnvWithUsed(env, u1),
				stbl,
				depth,
				alCons(alCat("[", s, "]"), acc),
			)
		}
	} else {
		ts, u1 := xarErlRenderQqDepth(xs, env, stbl, depth)
		return alValues(alCat("(", stringJoin(reverse(alCons(ts, acc)), " ++ "), ")"), u1)
	}
}

// Render a quasiquoted template into Erlang expressions while tracking nesting depth so nested
// quasiquotes emit `[quasiquote, ...]` / `[unquote, ...]` data rather than undefined calls.
func xarErlRenderQqDepth(q any, env any, stbl any, depth any) any {
	kw := xarErlEnvKw(env)
	u := xarErlEnvUsed(env)
	if (q == nil) {
		return alValues("nil", u)
	} else if alEq(q, true) {
		return alValues("true", u)
	} else if numberp(q) {
		return alValues(alStr(q), u)
	} else if f64p(q) {
		return alValues(xarErlF64Lit(q), u)
	} else if stringp(q) {
		return alValues(xarErlEscapeStr(q), u)
	} else if symbolp(q) {
		return alValues(xarErlAtomLit(alStr(q), kw), u)
	} else if vecp(q) {
		ls, u1 := xarErlQqPlainList(xarVecToList(q), env, stbl, depth, nil)
		return alValues(alCat("al_vec(", ls, ")"), u1)
	} else if pairp(q) {
		if (symbolp(alHead(q)) && alEq(alHead(q), alSym("unquote")) && pairp(alTail(q))) {
			if (depth == 1) {
				return xarErlExpr(alHead(alTail(q)), env, stbl, nil, 0)
			} else {
				inner, u1 := xarErlRenderQqDepth(alHead(alTail(q)), env, stbl, alWrap((depth - 1)))
				return alValues(alCat("[unquote, ", inner, "]"), u1)
			}
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("unquote-splicing")) && pairp(alTail(q))) {
			if (depth == 1) {
				return xarErlExpr(alHead(alTail(q)), env, stbl, nil, 0)
			} else {
				inner, u1 := xarErlRenderQqDepth(alHead(alTail(q)), env, stbl, alWrap((depth - 1)))
				return alValues(alCat("['unquote-splicing', ", inner, "]"), u1)
			}
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("quasiquote")) && pairp(alTail(q))) {
			inner, u1 := xarErlRenderQqDepth(alHead(alTail(q)), env, stbl, alWrap((depth + 1)))
			return alValues(alCat("[quasiquote, ", inner, "]"), u1)
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("__xa_vec_lit"))) {
			ls, u1 := xarErlQqPlainList(alTail(q), env, stbl, depth, nil)
			return alValues(alCat("al_vec(", ls, ")"), u1)
		} else if ((depth == 1) && alTruthy(xarErlQqListHasSpliceP(q))) {
			return xarErlQqSpliceParts(q, env, stbl, depth, nil)
		} else {
			return xarErlQqPlainList(q, env, stbl, depth, nil)
		}
	} else {
		return alValues(xarErlEscapeStr(formatSexp(q)), u)
	}
}

// Render a top-level quasiquoted template (starting at nesting depth 1) into Erlang expressions.
func xarErlRenderQq(q any, env any, stbl any) any {
	return xarErlRenderQqDepth(q, env, stbl, 1)
}

// Zero-allocation check whether an Alien head name is guaranteed to evaluate to an Erlang boolean.
// local
func xarErlBoolHeadP(hn string) bool {
	if (alLen(hn) == 0) {
		return nil
	} else {
		__xar_case_k := alAt(hn, 0)
		switch __xar_case_k {
		case 60:
			return (alEqual(hn, "<") || alEqual(hn, "<="))
		case 62:
			return (alEqual(hn, ">") || alEqual(hn, ">="))
		case 61:
			return alEqual(hn, "=")
		case 102:
			return (alEqual(hn, "fx<") ||
				alEqual(hn, "fx<=") ||
				alEqual(hn, "fx>") ||
				alEqual(hn, "fx>=") ||
				alEqual(hn, "fx=") ||
				alEqual(hn, "f64<") ||
				alEqual(hn, "f64>") ||
				alEqual(hn, "f64<=") ||
				alEqual(hn, "f64>=") ||
				alEqual(hn, "f64=") ||
				alEqual(hn, "f64p") ||
				alEqual(hn, "futurep") ||
				alEqual(hn, "f64-vecp") ||
				alEqual(hn, "f32-vecp"))
		case 101:
			return (alEqual(hn, "eq") || alEqual(hn, "equal"))
		case 110:
			return (alEqual(hn, "null") || alEqual(hn, "not") || alEqual(hn, "numberp"))
		case 112:
			return (alEqual(hn, "pairp") || alEqual(hn, "pidp"))
		case 115:
			return (alEqual(hn, "symbolp") || alEqual(hn, "stringp"))
		case 118:
			return alEqual(hn, "vecp")
		case 109:
			return (alEqual(hn, "mapp") || alEqual(hn, "map-has"))
		case 104:
			return alEqual(hn, "has")
		case 105:
			return (alEqual(hn, "i64-vecp") || alEqual(hn, "i32-vecp"))
		case 117:
			return alEqual(hn, "u8-vecp")
		default:
			return nil
		}
	}
}

// Determine whether an expression statically produces an Erlang boolean so `al_truthy(...)` wrapping can be omitted.
func xarErlStaticBoolP(expr any, env any) any {
	if alEq(expr, true) {
		return (alGet(xarErlEnvRmap(env), "t") == nil)
	} else if (!pairp(expr)) {
		return nil
	} else if (!symbolp(alHead(expr))) {
		return nil
	} else {
		hn := alStr(alHead(expr))
		if (!(alGet(xarErlEnvRmap(env), hn) == nil)) {
			return nil
		} else if alTruthy(xarStrEq2(hn, "and", "or")) {
			return alAnd(
				xarProperListP(alTail(expr)),
				func() any {
					return xarErlAllStaticBoolP(alTail(expr), env)
				},
			)
		} else {
			return xarErlBoolHeadP(hn)
		}
	}
}

// Check that every operand in an `and`/`or` argument list is statically boolean so Erlang `andalso`/`orelse` suffices.
func xarErlAllStaticBoolP(xs any, env any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xarErlStaticBoolP(alHead(xs), env)) {
		return xarErlAllStaticBoolP(alTail(xs), env)
	} else {
		return nil
	}
}

// Zero-allocation check whether an Alien operator lowers to a legal Erlang `when` guard expression in value position.
// local
func xarErlGuardOpP(hn string) bool {
	if (alLen(hn) == 0) {
		return nil
	} else {
		__xar_case_k := alAt(hn, 0)
		switch __xar_case_k {
		case 60:
			return (alEqual(hn, "<") || alEqual(hn, "<="))
		case 62:
			return (alEqual(hn, ">") || alEqual(hn, ">="))
		case 61:
			return alEqual(hn, "=")
		case 43:
			return alEqual(hn, "+")
		case 45:
			return alEqual(hn, "-")
		case 42:
			return alEqual(hn, "*")
		case 101:
			return (alEqual(hn, "eq") || alEqual(hn, "equal"))
		case 102:
			return (alEqual(hn, "fx<") ||
				alEqual(hn, "fx<=") ||
				alEqual(hn, "fx>") ||
				alEqual(hn, "fx>=") ||
				alEqual(hn, "fx=") ||
				alEqual(hn, "f64<") ||
				alEqual(hn, "f64>") ||
				alEqual(hn, "f64<=") ||
				alEqual(hn, "f64>=") ||
				alEqual(hn, "f64=") ||
				alEqual(hn, "f64+") ||
				alEqual(hn, "f64-") ||
				alEqual(hn, "f64*"))
		default:
			return nil
		}
	}
}

// Zero-allocation check whether a unary predicate head maps directly to a 1-arg Erlang guard BIF.
// local
func xarErlGuardUnaryPredP(hn string) bool {
	return (alEqual(hn, "numberp") ||
		alEqual(hn, "f64p") ||
		alEqual(hn, "symbolp") ||
		alEqual(hn, "mapp") ||
		alEqual(hn, "pidp") ||
		alEqual(hn, "stringp"))
}

// Recursively verify that every argument to a candidate Erlang guard operation is itself guard-safe
// under the requested boolean-vs-value guard context.
func xarErlGuardArgsSafeInP(xs any, env any, boolCtx any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return alAnd(
			xarErlGuardSafeInP(alHead(xs), env, boolCtx),
			func() any {
				return xarErlGuardArgsSafeInP(alTail(xs), env, boolCtx)
			},
		)
	} else {
		return nil
	}
}

// Check whether an expression is safe in an Erlang `when` guard under `bool-ctx` (`t` for top-level
// boolean guard position where `not`/`and`/`or` lower directly; `nil` for value position).
func xarErlGuardSafeInP(expr any, env any, boolCtx any) any {
	if ((expr == nil) || alEq(expr, true) || numberp(expr) || f64p(expr) || stringp(expr)) {
		return true
	} else if symbolp(expr) {
		return (!(alGet(xarErlEnvRmap(env), alStr(expr)) == nil))
	} else if (pairp(expr) && symbolp(alHead(expr))) {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		if alEqual(hn, "quote") {
			return true
		} else if (!(alGet(xarErlEnvRmap(env), hn) == nil)) {
			return nil
		} else if alEqual(hn, "not") {
			return alAnd(
				boolCtx,
				func() any {
					return alAnd(
						(xarProperListLen(args) == 1),
						func() any {
							return xarErlGuardSafeInP(alHead(args), env, true)
						},
					)
				},
			)
		} else if alTruthy(xarStrEq2(hn, "and", "or")) {
			return alAnd(
				boolCtx,
				func() any {
					return alAnd(xarProperListP(args), func() any { return xarErlGuardArgsSafeInP(args, env, true) })
				},
			)
		} else if (alEqual(hn, "null") || alEqual(hn, "pairp") || alEqual(hn, "vecp")) {
			return alAnd(
				(xarProperListLen(args) == 1),
				func() any {
					return alAnd(
						xarAtomExprP(alHead(args)),
						func() any {
							return xarErlGuardSafeInP(alHead(args), env, nil)
						},
					)
				},
			)
		} else if alTruthy(xarErlGuardUnaryPredP(hn)) {
			return alAnd(
				(xarProperListLen(args) == 1),
				func() any {
					return xarErlGuardSafeInP(alHead(args), env, nil)
				},
			)
		} else if (alTruthy(xarErlGuardOpP(hn)) && alTruthy(xarProperListP(args))) {
			return xarErlGuardArgsSafeInP(args, env, nil)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether a `:when` guard expression can be emitted directly in an Erlang `when` clause without
// violating BEAM guard restrictions.
func xarErlGuardSafeP(expr any, env any) any {
	return xarErlGuardSafeInP(expr, env, true)
}

// Render a boolean condition expression (always evaluates to true/false)
func xarErlCondList(xs any, env any, stbl any, acc any) (any, any) {
	if (xs == nil) {
		return reverse(acc), xarErlEnvUsed(env)
	} else {
		s, u1 := xarErlCond(alHead(xs), env, stbl)
		return xarErlCondList(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, alCons(s, acc))
	}
}

// Render an expression in Erlang boolean context using `not`/`andalso`/`orelse` and wrapping non-booleans in `al_truthy(...)`.
func xarErlCond(expr any, env any, stbl any) any {
	hn := func() any { if (pairp(expr) && symbolp(alHead(expr))) { return alStr(alHead(expr)) }; return "" }()
	local := (!(alGet(xarErlEnvRmap(env), hn) == nil))
	args := func() any { if pairp(expr) { return alTail(expr) }; return nil }()
	n := xarProperListLen(args)
	if ((!alTruthy(local)) && alEqual(hn, "not") && (n == 1)) {
		s, u1 := xarErlCond(alHead(args), env, stbl)
		return alValues(alCat("(not ", s, ")"), u1)
	} else if ((!alTruthy(local)) && alTruthy(xarStrEq2(hn, "and", "or")) && (n >= 2)) {
		parts, u1 := xarErlCondList(args, env, stbl, nil)
		op := func() any { if alEqual(hn, "and") { return "andalso" }; return "orelse" }()
		return alValues(xarFmtBinChain(parts, op, "    ", 96), u1)
	} else {
		s, u1 := xarErlExpr(expr, env, stbl, nil, 0)
		if alTruthy(xarErlStaticBoolP(expr, env)) {
			return alValues(s, u1)
		} else {
			return alValues(alCat("al_truthy(", s, ")"), u1)
		}
	}
}

// Render each operand of an `and`/`or` guard list in BEAM-legal Erlang `when` guard context.
func xarErlGuardExprList(xs any, env any, stbl any, acc any) (any, any) {
	if (xs == nil) {
		return reverse(acc), xarErlEnvUsed(env)
	} else {
		s, u1 := xarErlGuardExpr(alHead(xs), env, stbl)
		return xarErlGuardExprList(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, alCons(s, acc))
	}
}

// Render a guard-safe expression in Erlang `when` context without ever calling local `al_truthy(...)`,
// using inline `((X =/= nil) andalso (X =/= false))` for non-statically-boolean subexpressions.
func xarErlGuardExpr(expr any, env any, stbl any) any {
	hn := func() any { if (pairp(expr) && symbolp(alHead(expr))) { return alStr(alHead(expr)) }; return "" }()
	local := (!(alGet(xarErlEnvRmap(env), hn) == nil))
	args := func() any { if pairp(expr) { return alTail(expr) }; return nil }()
	n := xarProperListLen(args)
	if ((!alTruthy(local)) && alEqual(hn, "not") && (n == 1)) {
		s, u1 := xarErlGuardExpr(alHead(args), env, stbl)
		return alValues(alCat("(not ", s, ")"), u1)
	} else if ((!alTruthy(local)) && alEqual(hn, "and") && (n == 0)) {
		return alValues("true", xarErlEnvUsed(env))
	} else if ((!alTruthy(local)) && alEqual(hn, "or") && (n == 0)) {
		return alValues("false", xarErlEnvUsed(env))
	} else if ((!alTruthy(local)) && alTruthy(xarStrEq2(hn, "and", "or")) && (n == 1)) {
		return xarErlGuardExpr(alHead(args), env, stbl)
	} else if ((!alTruthy(local)) && alTruthy(xarStrEq2(hn, "and", "or")) && (n >= 2)) {
		parts, u1 := xarErlGuardExprList(args, env, stbl, nil)
		op := func() any { if alEqual(hn, "and") { return " andalso " }; return " orelse " }()
		return alValues(alCat("(", stringJoin(parts, op), ")"), u1)
	} else {
		s, u1 := xarErlExpr(expr, env, stbl, nil, 0)
		if alTruthy(xarErlStaticBoolP(expr, env)) {
			return alValues(s, u1)
		} else {
			return alValues(alCat("((", s, " =/= nil) andalso (", s, " =/= false))"), u1)
		}
	}
}

// Compute the Cartesian expansion of a pattern argument list so nested `(or ...)` patterns flatten into separate Erlang clauses.
func xarErlPatExpandList(pats any, acc any) any {
	if (pats == nil) {
		return []any{reverse(acc)}
	} else {
		alts := xarErlExpandOrPat(alHead(pats))
		return xarErlPatExpandListAlts(alts, alTail(pats), acc, nil)
	}
}

// Helper folding each alternative of a head sub-pattern across the expanded tails of the remaining pattern arguments.
func xarErlPatExpandListAlts(alts any, rem any, acc any, out any) any {
	if (alts == nil) {
		return out
	} else {
		sub := xarErlPatExpandList(rem, alCons(alHead(alts), acc))
		return xarErlPatExpandListAlts(alTail(alts), rem, acc, xarAppendFast(out, sub))
	}
}

// Flatten all branches of an `(or p1 p2 ...)` pattern into a single list of expanded alternative patterns.
func xarErlExpandOrList(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xarErlExpandOrList(alTail(xs), xarAppendFast(acc, xarErlExpandOrPat(alHead(xs))))
	}
}

// Expand any `(or ...)` sub-patterns inside an Alien pattern into a list of concrete patterns Erlang `case`/`receive` accepts.
func xarErlExpandOrPat(pat any) any {
	if (!pairp(pat)) {
		return []any{pat}
	} else if (symbolp(alHead(pat)) &&
		(alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit")))) {
		return []any{pat}
	} else if (symbolp(alHead(pat)) &&
		alEq(alHead(pat), alSym("or")) &&
		alTruthy(xarProperListP(alTail(pat)))) {
		if (alTail(pat) == nil) {
			return []any{alSym("_")}
		} else {
			return xarErlExpandOrList(alTail(pat), nil)
		}
	} else if (symbolp(alHead(pat)) && alTruthy(xarProperListP(alTail(pat)))) {
		argLists := xarErlPatExpandList(alTail(pat), nil)
		return xarErlPrependHead(alHead(pat), argLists, nil)
	} else {
		return []any{pat}
	}
}

// Re-attach a constructor head symbol to each expanded argument tuple produced by `(or ...)` pattern expansion.
func xarErlPrependHead(hd any, argLists any, acc any) any {
	if (argLists == nil) {
		return reverse(acc)
	} else {
		return xarErlPrependHead(hd, alTail(argLists), alCons(alCons(hd, alHead(argLists)), acc))
	}
}

// Render a sequence of sub-patterns into Erlang patterns while threading pattern-local variable bindings for non-linear checks.
func xarErlPatList(pats any, env any, stbl any, isAdt any, pvars any, acc any) (any, any, any) {
	if (pats == nil) {
		return reverse(acc), env, pvars
	} else {
		ps, env1, pv1 := xarErlRenderPat(alHead(pats), env, stbl, isAdt, pvars)
		return xarErlPatList(alTail(pats), env1, stbl, isAdt, pv1, alCons(ps, acc))
	}
}

// Render struct pattern fields as Erlang `#rec{field = Pat}` matches, omitting wildcard `_` slots.
func xarErlPatStructFields(fields any, args any, env any, stbl any, isAdt any, pvars any, kw any, acc any) (any, any, any) {
	if ((fields == nil) || (args == nil)) {
		return reverse(acc), env, pvars
	} else {
		fname := xarErlAtomIdent(alStr(alHead(fields)), kw)
		apat := alHead(args)
		if (symbolp(apat) && alEqual(alStr(apat), "_")) {
			return xarErlPatStructFields(alTail(fields), alTail(args), env, stbl, isAdt, pvars, kw, acc)
		} else {
			ps, env1, pv1 := xarErlRenderPat(apat, env, stbl, isAdt, pvars)
			return xarErlPatStructFields(
				alTail(fields),
				alTail(args),
				env1,
				stbl,
				isAdt,
				pv1,
				kw,
				alCons(alCat(fname, " = ", ps), acc),
			)
		}
	}
}

// Render an Alien pattern (literals, variables, cons/list/vec, ADT tagged tuples, or `#record{}`) into native Erlang pattern syntax.
func xarErlRenderPat(pat any, env any, stbl any, isAdt any, pvars any) any {
	kw := xarErlEnvKw(env)
	if (pat == nil) {
		return alValues("nil", env, pvars)
	} else if alEq(pat, true) {
		return alValues(func() any { if alTruthy(isAdt) { return "_" }; return "true" }(), env, pvars)
	} else if numberp(pat) {
		return alValues(alStr(pat), env, pvars)
	} else if f64p(pat) {
		return alValues(xarErlF64Lit(pat), env, pvars)
	} else if stringp(pat) {
		return alValues(xarErlEscapeStr(pat), env, pvars)
	} else if symbolp(pat) {
		nm := alStr(pat)
		if alEqual(nm, "_") {
			return alValues("_", env, pvars)
		} else if alEqual(nm, "nil") {
			return alValues("nil", env, pvars)
		} else if alEqual(nm, "t") {
			return alValues(func() any { if alTruthy(isAdt) { return "_" }; return "true" }(), env, pvars)
		} else if alTruthy(xarAdtZeroFieldInP(pat, env, stbl)) {
			_ak, _bk, vmem, _tm := xarResolveAdtVar(nm, env, stbl)
			return alValues(alCat("{", xarErlAdtTag(vmem, kw), "}"), env, pvars)
		} else if (!(alGet(pvars, nm) == nil)) {
			return alValues(alGet(pvars, nm), env, pvars)
		} else {
			vnm, env1 := xarErlAllocVar(pat, env)
			return alValues(vnm, env1, alPut(pvars, nm, vnm))
		}
	} else if (!pairp(pat)) {
		return alValues("_", env, pvars)
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("quote"))) {
		return alValues(xarErlRenderQuote(
			func() any { if pairp(alTail(pat)) { return alHead(alTail(pat)) }; return nil }(),
			kw,
		), env, pvars)
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		els, env1, pv1 := xarErlPatList(alTail(pat), env, stbl, isAdt, pvars, nil)
		return alValues(alCat("{al_vec, [", stringJoin(els, ", "), "]}"), env1, pv1)
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if (alEqual(hn, "cons") && (xarProperListLen(args) == 2)) {
			hs, env1, pv1 := xarErlRenderPat(alHead(args), env, stbl, isAdt, pvars)
			ts, env2, pv2 := xarErlRenderPat(alHead(alTail(args)), env1, stbl, isAdt, pv1)
			return alValues(alCat("[", hs, " | ", ts, "]"), env2, pv2)
		} else if alEqual(hn, "list") {
			els, env1, pv1 := xarErlPatList(args, env, stbl, isAdt, pvars, nil)
			return alValues(alCat("[", stringJoin(els, ", "), "]"), env1, pv1)
		} else if alEqual(hn, "vec") {
			els, env1, pv1 := xarErlPatList(args, env, stbl, isAdt, pvars, nil)
			return alValues(alCat("{al_vec, [", stringJoin(els, ", "), "]}"), env1, pv1)
		} else if alTruthy(xarAdtCtorHeadP(hn, env, stbl)) {
			_ak, _bk, vmem, _tm := xarResolveAdtVar(hn, env, stbl)
			els, env1, pv1 := xarErlPatList(args, env, stbl, isAdt, pvars, nil)
			tag := xarErlAdtTag(vmem, kw)
			if (els == nil) {
				return alValues(alCat("{", tag, "}"), env1, pv1)
			} else {
				return alValues(alCat("{", tag, ", ", stringJoin(els, ", "), "}"), env1, pv1)
			}
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			rname := xarErlStructRecName(hn, env, stbl)
			fields := xarStblGetFieldsIn(hn, env, stbl)
			fls, env1, pv1 := xarErlPatStructFields(fields, args, env, stbl, isAdt, pvars, kw, nil)
			return alValues(alCat("#", rname, "{", stringJoin(fls, ", "), "}"), env1, pv1)
		} else {
			return alValues("_", env, pvars)
		}
	} else {
		return alValues("_", env, pvars)
	}
}

// Render a list of argument expressions into Erlang expression strings while threading the used-variable set.
func xarErlExprList(xs any, env any, stbl any, acc any) any {
	if (xs == nil) {
		return alValues(reverse(acc), xarErlEnvUsed(env))
	} else if pairp(xs) {
		s, u1 := xarErlExpr(alHead(xs), env, stbl, nil, 0)
		return xarErlExprList(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, alCons(s, acc))
	} else {
		s, u1 := xarErlExpr(xs, env, stbl, nil, 0)
		return alValues(reverse(alCons(s, acc)), u1)
	}
}

// Left-fold rendered operands with an Erlang binary infix operator, parenthesizing each step to preserve Lisp precedence.
func xarErlFoldBin(op any, vals any, acc any) any {
	if (vals == nil) {
		return acc
	} else {
		return xarErlFoldBin(op, alTail(vals), alCat("(", acc, " ", op, " ", alHead(vals), ")"))
	}
}

// Expand 2+ comparison operands into pairwise Erlang `andalso`-chained comparisons.
func xarErlFoldCmp(op any, vals any, acc any) any {
	if ((vals == nil) || (alTail(vals) == nil)) {
		if (acc == nil) {
			return "true"
		} else if (alTail(acc) == nil) {
			return alHead(acc)
		} else {
			return alCat("(", stringJoin(reverse(acc), " andalso "), ")")
		}
	} else {
		return xarErlFoldCmp(
			op,
			alTail(vals),
			alCons(alCat("(", alHead(vals), " ", op, " ", alHead(alTail(vals)), ")"), acc),
		)
	}
}

// Map Alien arithmetic and bitwise primitives to Erlang infix operators (`+`, `-`, `*`, `/`, `band`, `bor`, `bxor`, `bsl`, `bsr`).
func xarErlInfixOp(hn any) any {
	if (alEqual(hn, "+") || alEqual(hn, "fx+") || alEqual(hn, "f64+")) {
		return "+"
	} else if (alEqual(hn, "-") || alEqual(hn, "fx-") || alEqual(hn, "f64-")) {
		return "-"
	} else if (alEqual(hn, "*") || alEqual(hn, "fx*") || alEqual(hn, "f64*")) {
		return "*"
	} else if alEqual(hn, "f64/") {
		return "/"
	} else if alEqual(hn, "fxand") {
		return "band"
	} else if alEqual(hn, "fxor") {
		return "bor"
	} else if alEqual(hn, "fxxor") {
		return "bxor"
	} else if alEqual(hn, "fxshl") {
		return "bsl"
	} else if alEqual(hn, "fxshr") {
		return "bsr"
	} else {
		return nil
	}
}

// Map Alien ordering and equality primitives to Erlang comparison operators (`<`, `=<`, `>`, `>=`, `==`, `=:=`).
func xarErlCmpOp(hn any) any {
	if (alEqual(hn, "<") || alEqual(hn, "fx<") || alEqual(hn, "f64<")) {
		return "<"
	} else if (alEqual(hn, "<=") || alEqual(hn, "fx<=") || alEqual(hn, "f64<=")) {
		return "=<"
	} else if (alEqual(hn, ">") || alEqual(hn, "fx>") || alEqual(hn, "f64>")) {
		return ">"
	} else if (alEqual(hn, ">=") || alEqual(hn, "fx>=") || alEqual(hn, "f64>=")) {
		return ">="
	} else if (alEqual(hn, "=") || alEqual(hn, "f64=")) {
		return "=="
	} else if (alEqual(hn, "fx=") || alEqual(hn, "eq") || alEqual(hn, "equal")) {
		return "=:="
	} else {
		return nil
	}
}

// Render sequence of expressions (progn / body). If in-seq is nil and >1 expr, wrap in begin..end.
func xarErlRenderSeqItems(exprs any, env any, stbl any, lvl any, acc any) (any, any) {
	if (exprs == nil) {
		return reverse(acc), xarErlEnvUsed(env)
	} else {
		isLast := (alTail(exprs) == nil)
		s, u1 := xarErlExpr(alHead(exprs), env, stbl, isLast, lvl)
		return xarErlRenderSeqItems(alTail(exprs), xarErlEnvWithUsed(env, u1), stbl, lvl, alCons(s, acc))
	}
}

// Render a sequence of expressions as comma-separated Erlang statements, wrapping multi-expression bodies in `begin ... end` when needed.
func xarErlRenderBody(exprs any, env any, stbl any, inSeq any, lvl any) any {
	pad := xarIndent(lvl)
	if (exprs == nil) {
		return alValues("nil", xarErlEnvUsed(env))
	} else if (alTail(exprs) == nil) {
		return xarErlExpr(alHead(exprs), env, stbl, inSeq, lvl)
	} else {
		items, u1 := xarErlRenderSeqItems(
	exprs,
	env,
	stbl,
	func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }(),
	nil,
)
		sep := alCat(",\n", xarIndent(func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }()))
		if alTruthy(inSeq) {
			return alValues(stringJoin(items, sep), u1)
		} else {
			return alValues(alCat("begin\n", xarIndent(alWrap((lvl + 1))), stringJoin(items, sep), "\n", pad, "end"), u1)
		}
	}
}

// let / par-let (parallel RHS evaluation in outer-env, fresh LHS vars)
func xarErlLetPrep(bnds any, outerEnv any, bindEnv any, stbl any, lvl any, acc any) (any, any) {
	if (bnds == nil) {
		return reverse(acc), bindEnv
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		rstr, u1 := xarErlExpr(rhs, xarErlEnvWithUsed(outerEnv, xarErlEnvUsed(bindEnv)), stbl, nil, lvl)
		benv1 := xarErlEnvWithUsed(bindEnv, u1)
		sym, _ht, _ty := xarSplitLetLhs(lhs)
		nm, benv2 := xarErlAllocVar(sym, benv1)
		return xarErlLetPrep(alTail(bnds), outerEnv, benv2, stbl, lvl, alCons(alCat(nm, " = ", rstr), acc))
	}
}

// Render `(let ...)` / `(par-let ...)` in Erlang by evaluating RHS forms in the outer scope before binding fresh LHS variables.
func xarErlRenderLet(bnds any, body any, isPar any, env any, stbl any, inSeq any, lvl any) (any, any) {
	if ((bnds == nil) || (!alTruthy(xarProperListP(bnds)))) {
		return xarErlRenderBody(body, env, stbl, inSeq, lvl)
	} else {
		ilvl := func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }()
		assigns, env2 := xarErlLetPrep(bnds, env, env, stbl, ilvl, nil)
		bstr, u2 := xarErlRenderBody(body, env2, stbl, true, ilvl)
		pad := xarIndent(ilvl)
		sep := alCat(",\n", pad)
		cmt := func() any { if alTruthy(isPar) { return alCat("% par-let\n", pad) }; return "" }()
		seq := alCat(cmt, stringJoin(assigns, sep), sep, bstr)
		if alTruthy(inSeq) {
			return seq, u2
		} else {
			return alCat("begin\n", pad, seq, "\n", xarIndent(lvl), "end"), u2
		}
	}
}

// let* (sequential bindings)
func xarErlLetstarLoop(bnds any, env any, stbl any, lvl any, acc any) (any, any) {
	if (bnds == nil) {
		return reverse(acc), env
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		rstr, u1 := xarErlExpr(rhs, env, stbl, nil, lvl)
		env1 := xarErlEnvWithUsed(env, u1)
		sym, _ht, _ty := xarSplitLetLhs(lhs)
		nm, env2 := xarErlAllocVar(sym, env1)
		return xarErlLetstarLoop(alTail(bnds), env2, stbl, lvl, alCons(alCat(nm, " = ", rstr), acc))
	}
}

// Render sequential `(let* ...)` bindings in Erlang, wrapping in `begin ... end` when outside a statement sequence.
func xarErlRenderLetstar(bnds any, body any, env any, stbl any, inSeq any, lvl any) (any, any) {
	if ((bnds == nil) || (!alTruthy(xarProperListP(bnds)))) {
		return xarErlRenderBody(body, env, stbl, inSeq, lvl)
	} else {
		ilvl := func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }()
		assigns, env2 := xarErlLetstarLoop(bnds, env, stbl, ilvl, nil)
		bstr, u2 := xarErlRenderBody(body, env2, stbl, true, ilvl)
		pad := xarIndent(ilvl)
		sep := alCat(",\n", pad)
		seq := alCat(stringJoin(assigns, sep), sep, bstr)
		if alTruthy(inSeq) {
			return seq, u2
		} else {
			return alCat("begin\n", pad, seq, "\n", xarIndent(lvl), "end"), u2
		}
	}
}

// bind / mv-let (multiple values via {values, A, B, ...})
func xarErlBindVarsLoop(vars any, env any, acc any) (any, any) {
	if (vars == nil) {
		return reverse(acc), env
	} else {
		sym, _ht, _ty := xarSplitLetLhs(alHead(vars))
		nm, env1 := xarErlAllocVar(sym, env)
		return xarErlBindVarsLoop(alTail(vars), env1, alCons(nm, acc))
	}
}

// Render `(mv-let ...)` / `(bind ...)` in Erlang by pattern-matching single results or `{values, ...}` tuples.
func xarErlRenderMvlet(vars any, prod any, body any, env any, stbl any, inSeq any, lvl any) (any, any) {
	ilvl := func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }()
	pstr, u1 := xarErlExpr(prod, env, stbl, nil, ilvl)
	env1 := xarErlEnvWithUsed(env, u1)
	if ((vars == nil) || (!alTruthy(xarProperListP(vars)))) {
		bstr, u2 := xarErlRenderBody(body, env1, stbl, true, ilvl)
		pad := xarIndent(ilvl)
		seq := alCat("_ = ", pstr, ",\n", pad, bstr)
		if alTruthy(inSeq) {
			return seq, u2
		} else {
			return alCat("begin\n", pad, seq, "\n", xarIndent(lvl), "end"), u2
		}
	} else {
		vnames, env2 := xarErlBindVarsLoop(vars, env1, nil)
		bstr, u2 := xarErlRenderBody(body, env2, stbl, true, ilvl)
		pad := xarIndent(ilvl)
		lhs := func() any { if (alTail(vnames) == nil) { return alHead(vnames) }; return alCat("{values, ", stringJoin(vnames, ", "), "}") }()
		seq := alCat(lhs, " = ", pstr, ",\n", pad, bstr)
		if alTruthy(inSeq) {
			return seq, u2
		} else {
			return alCat("begin\n", pad, seq, "\n", xarIndent(lvl), "end"), u2
		}
	}
}

// if / cond (using case ... of true -> ...; false -> ... end so ANY expression is valid!)
func xarErlFmtBranch(cpad any, head any, bstr any, blvl any) any {
	if alTruthy(xarStrContainsP(bstr, "\n")) {
		return alCat(cpad, head, " ->\n", xarIndent(blvl), bstr)
	} else {
		return alCat(cpad, head, " -> ", bstr)
	}
}

// Render `(if ...)` as an Erlang `case <cond> of true -> ...; false -> ... end` so arbitrary expressions work in test position.
func xarErlRenderIf(tst any, thn any, els any, env any, stbl any, lvl any) (any, any) {
	cstr, u1 := xarErlCond(tst, env, stbl)
	env1 := xarErlEnvWithUsed(env, u1)
	clvl := alWrap((lvl + 1))
	blvl := alWrap((lvl + 2))
	pad := xarIndent(lvl)
	cpad := xarIndent(alWrap((lvl + 1)))
	tstr, u2 := xarErlExpr(thn, env1, stbl, true, blvl)
	estr, u3 := xarErlExpr(els, xarErlEnvWithUsed(env1, u2), stbl, true, blvl)
	return alCat("case ", xarIndentCont(cstr, pad), " of\n", xarErlFmtBranch(cpad, "true", tstr, blvl), ";\n", xarErlFmtBranch(cpad, "false", estr, blvl), "\n", pad, "end"), u3
}

// Render `(cond ...)` clauses as nested Erlang `case` expressions, preserving single-eval test-only clauses and `t`/`else` defaults.
func xarErlRenderCondLoop(clauses any, env any, stbl any, lvl any) (any, any) {
	if (clauses == nil) {
		return "nil", xarErlEnvUsed(env)
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarErlRenderCondLoop(rem, env, stbl, lvl)
		} else {
			test := alHead(cl)
			body := alTail(cl)
			if ((alEq(test, true) && (alGet(xarErlEnvRmap(env), "t") == nil)) ||
				(alEq(test, alSym("else")) && (alGet(xarErlEnvRmap(env), "else") == nil)) ||
				(pairp(test) && alEq(alHead(test), alSym("quote")) && alEq(alHead(alTail(test)), true))) {
				if (body == nil) {
					return "true", xarErlEnvUsed(env)
				} else {
					return xarErlRenderBody(body, env, stbl, true, lvl)
				}
			} else if (body == nil) {
				ts, u1 := xarErlExpr(test, env, stbl, nil, 0)
				vnm, env1 := xarErlFreshTmp("AlCond", xarErlEnvWithUsed(env, u1))
				restS, u2 := xarErlRenderCondLoop(rem, env1, stbl, alWrap((lvl + 1)))
				pad := xarIndent(lvl)
				cpad := xarIndent(alWrap((lvl + 1)))
				return alCat("case ", ts, " of\n", cpad, vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, ";\n", cpad, "_ -> ", restS, "\n", pad, "end"), u2
			} else {
				cstr, u1 := xarErlCond(test, env, stbl)
				env1 := xarErlEnvWithUsed(env, u1)
				clvl := alWrap((lvl + 1))
				pad := xarIndent(lvl)
				cpad := xarIndent(alWrap((lvl + 1)))
				bstr, u2 := xarErlRenderBody(body, env1, stbl, true, clvl)
				restS, u3 := xarErlRenderCondLoop(rem, xarErlEnvWithUsed(env1, u2), stbl, clvl)
				return alCat("case ", xarIndentCont(cstr, pad), " of\n", cpad, "true -> ", bstr, ";\n", cpad, "false -> ", restS, "\n", pad, "end"), u3
			}
		}
	}
}

// Format an Erlang delimited list or argument list (never emitting a trailing comma) aligned to indent LVL.
func xarErlFmtDelim(open string, close_2 string, items XarStrlist, lvl int64, limit int64) string {
	return xarIndentCont(xarFmtDelim(open, close_2, items, "    ", nil, limit), xarIndent(lvl))
}

// and / or in value position (preserves Alien deciding-operand semantics)
func xarErlRenderAndor(hn any, args any, env any, stbl any, lvl any) any {
	n := xarProperListLen(args)
	pad := xarIndent(lvl)
	cpad := xarIndent(alWrap((lvl + 1)))
	bpad := xarIndent(alWrap((lvl + 2)))
	if (n == 0) {
		return alValues(func() any { if alEqual(hn, "and") { return "true" }; return "nil" }(), xarErlEnvUsed(env))
	} else if (n == 1) {
		return xarErlExpr(alHead(args), env, stbl, nil, lvl)
	} else if alTruthy(xarErlAllStaticBoolP(args, env)) {
		parts, u1 := xarErlExprList(args, env, stbl, nil)
		op := func() any { if alEqual(hn, "and") { return "andalso" }; return "orelse" }()
		return alValues(xarIndentCont(xarFmtBinChain(parts, op, "    ", 96), pad), u1)
	} else if alEqual(hn, "and") {
		cstr, u1 := xarErlCond(alHead(args), env, stbl)
		rstr, u2 := xarErlRenderAndor(hn, alTail(args), xarErlEnvWithUsed(env, u1), stbl, alWrap((lvl + 2)))
		inline := alCat("case ", cstr, " of true -> ", rstr, "; false -> nil end")
		if ((alLen(inline) <= 96) && (stringFind(inline, "\n", 0) < 0)) {
			return alValues(inline, u2)
		} else {
			return alValues(alCat("case ", xarIndentCont(cstr, pad), " of\n", cpad, "true ->\n", bpad, rstr, ";\n", cpad, "false -> nil\n", pad, "end"), u2)
		}
	} else {
		fstr, u1 := xarErlExpr(alHead(args), env, stbl, nil, lvl)
		vnm, env1 := xarErlFreshTmp("AlOr", xarErlEnvWithUsed(env, u1))
		rstr, u2 := xarErlRenderAndor(hn, alTail(args), env1, stbl, alWrap((lvl + 2)))
		inline := alCat("case ", fstr, " of ", vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, "; _ -> ", rstr, " end")
		if ((alLen(inline) <= 96) && (stringFind(inline, "\n", 0) < 0)) {
			return alValues(inline, u2)
		} else {
			return alValues(alCat("case ", fstr, " of\n", cpad, vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, ";\n", cpad, "_ ->\n", bpad, rstr, "\n", pad, "end"), u2)
		}
	}
}

// case (Alien multi-key equality dispatch)
func xarErlCaseGuardList(vnm any, keys any, kw any, acc any) any {
	if (!pairp(keys)) {
		return stringJoin(reverse(acc), "; ")
	} else {
		return xarErlCaseGuardList(
			vnm,
			alTail(keys),
			kw,
			alCons(alCat(vnm, " =:= ", xarErlRenderQuote(alHead(keys), kw)), acc),
		)
	}
}

// Render `(case ...)` datum arms into Erlang `case` clauses, using `when V =:= ...` guards for multi-key clauses and stopping at defaults.
func xarErlRenderCaseClauses(clauses any, env any, stbl any, lvl any, hasDef any, acc any) (any, any) {
	if ((clauses == nil) || alTruthy(hasDef)) {
		cpad := xarIndent(alWrap((lvl + 1)))
		finalAcc := func() any { if alTruthy(hasDef) { return acc }; return alCons(alCat(cpad, "_ -> nil"), acc) }()
		return reverse(finalAcc), xarErlEnvUsed(env)
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarErlRenderCaseClauses(rem, env, stbl, lvl, hasDef, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			cpad := xarIndent(alWrap((lvl + 1)))
			kw := xarErlEnvKw(env)
			if alTruthy(xarCaseDefaultP(kpat)) {
				bstr, u1 := xarErlRenderBody(body, env, stbl, true, alWrap((lvl + 1)))
				return xarErlRenderCaseClauses(
					nil,
					xarErlEnvWithUsed(env, u1),
					stbl,
					lvl,
					true,
					alCons(alCat(cpad, "_ -> ", bstr), acc),
				)
			} else if (xarCaseKeys(kpat) == nil) {
				return xarErlRenderCaseClauses(rem, env, stbl, lvl, nil, acc)
			} else {
				keys := xarCaseKeys(kpat)
				if (alTail(keys) == nil) {
					klit := xarErlRenderQuote(alHead(keys), kw)
					bstr, u1 := xarErlRenderBody(body, env, stbl, true, alWrap((lvl + 1)))
					return xarErlRenderCaseClauses(
						rem,
						xarErlEnvWithUsed(env, u1),
						stbl,
						lvl,
						nil,
						alCons(alCat(cpad, klit, " -> ", bstr), acc),
					)
				} else {
					vnm, env1 := xarErlFreshTmp("AlCase", env)
					grd := xarErlCaseGuardList(vnm, keys, kw, nil)
					bstr, u1 := xarErlRenderBody(body, env1, stbl, true, alWrap((lvl + 1)))
					return xarErlRenderCaseClauses(
						rem,
						xarErlEnvWithUsed(env1, u1),
						stbl,
						lvl,
						nil,
						alCons(alCat(cpad, vnm, " when ", grd, " -> ", bstr), acc),
					)
				}
			}
		}
	}
}

// Render `(case ...)` as an Erlang `case <scrut> of ... end` expression, falling back to `nil` when clauses are empty.
func xarErlRenderCase(scrut any, clauses any, env any, stbl any, lvl any) (any, any) {
	sstr, u1 := xarErlExpr(scrut, env, stbl, nil, 0)
	env1 := xarErlEnvWithUsed(env, u1)
	pad := xarIndent(lvl)
	if (clauses == nil) {
		return alCat("begin _ = ", sstr, ", nil end"), u1
	} else {
		cls, u2 := xarErlRenderCaseClauses(clauses, env1, stbl, lvl, nil, nil)
		return alCat("case ", sstr, " of\n", stringJoin(cls, ";\n"), "\n", pad, "end"), u2
	}
}

// match (Alien structural/ADT pattern matching with :when guards and or-patterns)
func xarErlPatIsWildP(pat any, env any, stbl any, isAdt any) any {
	if alEq(pat, alSym("_")) {
		return true
	} else if alEq(pat, alSym("else")) {
		return true
	} else if (alTruthy(isAdt) && alEq(pat, true)) {
		return true
	} else if symbolp(pat) {
		nm := alStr(pat)
		return ((!(alEqual(nm, "nil"))) &&
			(!(alEqual(nm, "t"))) &&
			(!(alTruthy(xarAdtZeroFieldInP(pat, env, stbl)))))
	} else {
		return nil
	}
}

// Emit Erlang `case` clauses for each expanded pattern alternative, placing guard-safe `:when` tests in `when` and user-call guards in body fallbacks.
func xarErlRenderMatchAlts(alts any, hasG any, guard any, body any, remClauses any, env any, stbl any, isAdt any, lvl any, acc any) (any, any) {
	if (alts == nil) {
		return acc, xarErlEnvUsed(env)
	} else {
		pat := alHead(alts)
		cpad := xarIndent(alWrap((lvl + 1)))
		pstr, env1, _pv := xarErlRenderPat(pat, env, stbl, isAdt, map[any]any{})
		if (!alTruthy(hasG)) {
			bstr, u2 := xarErlRenderBody(body, env1, stbl, true, alWrap((lvl + 1)))
			return xarErlRenderMatchAlts(
				alTail(alts),
				hasG,
				guard,
				body,
				remClauses,
				xarErlEnvWithUsed(env, u2),
				stbl,
				isAdt,
				lvl,
				alCons(alCat(cpad, pstr, " -> ", bstr), acc),
			)
		} else if alTruthy(xarErlGuardSafeP(guard, env1)) {
			gstr, u2 := xarErlGuardExpr(guard, env1, stbl)
			bstr, u3 := xarErlRenderBody(body, xarErlEnvWithUsed(env1, u2), stbl, true, alWrap((lvl + 1)))
			return xarErlRenderMatchAlts(
				alTail(alts),
				hasG,
				guard,
				body,
				remClauses,
				xarErlEnvWithUsed(env, u3),
				stbl,
				isAdt,
				lvl,
				alCons(alCat(cpad, pstr, " when ", gstr, " -> ", bstr), acc),
			)
		} else {
			gstr, u2 := xarErlCond(guard, env1, stbl)
			env2 := xarErlEnvWithUsed(env1, u2)
			bstr, u3 := xarErlRenderBody(body, env2, stbl, true, alWrap((lvl + 2)))
			vnm, env3 := xarErlFreshTmp("AlVal", xarErlEnvWithUsed(env, u3))
			fstr, u4 := func() any { if (remClauses == nil) { return alValues("nil", xarErlEnvUsed(env3)) }; return xarErlRenderMatchOnVar(vnm, remClauses, env3, stbl, isAdt, alWrap((lvl + 2))) }()
			pbind := func() any { if alEqual(pstr, "_") { return vnm }; return alCat(pstr, " = ", vnm) }()
			bpad := xarIndent(alWrap((lvl + 2)))
			clS := alCat(cpad, pbind, " ->\n", bpad, "case ", gstr, " of\n", bpad, "    true -> ", bstr, ";\n", bpad, "    false -> ", fstr, "\n", bpad, "end")
			return xarErlRenderMatchAlts(
				alTail(alts),
				hasG,
				guard,
				body,
				remClauses,
				xarErlEnvWithUsed(env, u4),
				stbl,
				isAdt,
				lvl,
				alCons(clS, acc),
			)
		}
	}
}

// Walk `(match ...)` clauses expanding `(or ...)` patterns, stopping after an unguarded wildcard, and appending `_ -> nil` if non-exhaustive.
func xarErlRenderMatchClauses(clauses any, env any, stbl any, isAdt any, lvl any, hasWild any, acc any) (any, any) {
	if ((clauses == nil) || alTruthy(hasWild)) {
		cpad := xarIndent(alWrap((lvl + 1)))
		finalAcc := func() any { if alTruthy(hasWild) { return acc }; return alCons(alCat(cpad, "_ -> nil"), acc) }()
		return reverse(finalAcc), xarErlEnvUsed(env)
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarErlRenderMatchClauses(rem, env, stbl, isAdt, lvl, hasWild, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			body := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			alts := xarErlExpandOrPat(pat)
			wildNow := alAnd((!alTruthy(hasG)), func() any { return xarErlPatIsWildP(pat, env, stbl, isAdt) })
			acc1, u1 := xarErlRenderMatchAlts(alts, hasG, guard, body, rem, env, stbl, isAdt, lvl, acc)
			return xarErlRenderMatchClauses(
				func() any { if alTruthy(wildNow) { return nil }; return rem }(),
				xarErlEnvWithUsed(env, u1),
				stbl,
				isAdt,
				lvl,
				wildNow,
				acc1,
			)
		}
	}
}

// Emit a fallback `case Var of ... end` over remaining match clauses when a non-guard-safe `:when` predicate evaluates false.
func xarErlRenderMatchOnVar(vnm any, clauses any, env any, stbl any, isAdt any, lvl any) (any, any) {
	pad := xarIndent(lvl)
	cls, u1 := xarErlRenderMatchClauses(clauses, env, stbl, isAdt, lvl, nil, nil)
	return alCat("case ", vnm, " of\n", stringJoin(cls, ";\n"), "\n", pad, "end"), u1
}

// Render `(match ...)` as a native Erlang `case` expression with ADT-aware pattern matching and `:when` guards.
func xarErlRenderMatch(scrut any, clauses any, env any, stbl any, lvl any) (any, any) {
	sstr, u1 := xarErlExpr(scrut, env, stbl, nil, 0)
	env1 := xarErlEnvWithUsed(env, u1)
	pad := xarIndent(lvl)
	if (clauses == nil) {
		return alCat("begin _ = ", sstr, ", nil end"), u1
	} else {
		isAdt := xarMatchAdtInP(clauses, env1, stbl)
		cls, u2 := xarErlRenderMatchClauses(clauses, env1, stbl, isAdt, lvl, nil, nil)
		return alCat("case ", sstr, " of\n", stringJoin(cls, ";\n"), "\n", pad, "end"), u2
	}
}

// recv-match -> native Erlang `receive ... after ... end`!
func xarErlFindWildClause(clauses any, env any, stbl any, isAdt any) any {
	if (clauses == nil) {
		return nil
	} else {
		cl := alHead(clauses)
		if pairp(cl) {
			pat, hasG, _g, rawBody := xarSplitMatchClause(cl)
			if ((!alTruthy(hasG)) && alTruthy(xarErlPatIsWildP(pat, env, stbl, isAdt))) {
				if (rawBody == nil) {
					return []any{nil}
				} else {
					return rawBody
				}
			} else {
				return xarErlFindWildClause(alTail(clauses), env, stbl, isAdt)
			}
		} else {
			return xarErlFindWildClause(alTail(clauses), env, stbl, isAdt)
		}
	}
}

// Emit Erlang `receive` clauses for expanded `recv-match` patterns, falling back to a body check when a `:when` guard calls user functions.
func xarErlRenderRecvAlts(alts any, hasG any, guard any, body any, wildBody any, env any, stbl any, isAdt any, lvl any, acc any) (any, any) {
	if (alts == nil) {
		return acc, xarErlEnvUsed(env)
	} else {
		pat := alHead(alts)
		cpad := xarIndent(alWrap((lvl + 1)))
		pstr, env1, _pv := xarErlRenderPat(pat, env, stbl, isAdt, map[any]any{})
		if (!alTruthy(hasG)) {
			bstr, u2 := xarErlRenderBody(body, env1, stbl, true, alWrap((lvl + 1)))
			return xarErlRenderRecvAlts(
				alTail(alts),
				hasG,
				guard,
				body,
				wildBody,
				xarErlEnvWithUsed(env, u2),
				stbl,
				isAdt,
				lvl,
				alCons(alCat(cpad, pstr, " -> ", bstr), acc),
			)
		} else if alTruthy(xarErlGuardSafeP(guard, env1)) {
			gstr, u2 := xarErlGuardExpr(guard, env1, stbl)
			bstr, u3 := xarErlRenderBody(body, xarErlEnvWithUsed(env1, u2), stbl, true, alWrap((lvl + 1)))
			return xarErlRenderRecvAlts(
				alTail(alts),
				hasG,
				guard,
				body,
				wildBody,
				xarErlEnvWithUsed(env, u3),
				stbl,
				isAdt,
				lvl,
				alCons(alCat(cpad, pstr, " when ", gstr, " -> ", bstr), acc),
			)
		} else {
			gstr, u2 := xarErlCond(guard, env1, stbl)
			env2 := xarErlEnvWithUsed(env1, u2)
			bstr, u3 := xarErlRenderBody(body, env2, stbl, true, alWrap((lvl + 2)))
			fstr, u4 := func() any { if (!(wildBody == nil)) { return xarErlRenderBody(wildBody, xarErlEnvWithUsed(env, u3), stbl, true, alWrap((lvl + 2))) }; return alValues("error(invalid_message)", u3) }()
			bpad := xarIndent(alWrap((lvl + 2)))
			clS := alCat(cpad, pstr, " ->\n", bpad, "case ", gstr, " of\n", bpad, "    true -> ", bstr, ";\n", bpad, "    false -> ", fstr, "\n", bpad, "end")
			return xarErlRenderRecvAlts(
				alTail(alts),
				hasG,
				guard,
				body,
				wildBody,
				xarErlEnvWithUsed(env, u4),
				stbl,
				isAdt,
				lvl,
				alCons(clS, acc),
			)
		}
	}
}

// Walk `recv-match` pattern clauses, expanding `(or ...)` patterns and rendering each into Erlang `receive` arms.
func xarErlRenderRecvClauses(clauses any, wildBody any, env any, stbl any, isAdt any, lvl any, acc any) (any, any) {
	if (clauses == nil) {
		return reverse(acc), xarErlEnvUsed(env)
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarErlRenderRecvClauses(rem, wildBody, env, stbl, isAdt, lvl, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			body := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			alts := xarErlExpandOrPat(pat)
			acc1, u1 := xarErlRenderRecvAlts(alts, hasG, guard, body, wildBody, env, stbl, isAdt, lvl, acc)
			return xarErlRenderRecvClauses(rem, wildBody, xarErlEnvWithUsed(env, u1), stbl, isAdt, lvl, acc1)
		}
	}
}

// Render `(recv-match ...)` as a native Erlang `receive ... [after Timeout -> ...] end` block.
func xarErlRenderRecvMatch(args any, env any, stbl any, lvl any) (any, any) {
	pcls, hasAfter, toE, abody := xarSplitRecvClauses(args, nil)
	if ((pcls == nil) && (!alTruthy(hasAfter))) {
		return "nil", xarErlEnvUsed(env)
	} else {
		isAdt := xarMatchAdtInP(pcls, env, stbl)
		wildBody := xarErlFindWildClause(pcls, env, stbl, isAdt)
		pad := xarIndent(lvl)
		cpad := xarIndent(alWrap((lvl + 1)))
		cls, u1 := xarErlRenderRecvClauses(pcls, wildBody, env, stbl, isAdt, lvl, nil)
		env1 := xarErlEnvWithUsed(env, u1)
		pstr := func() any { if (cls == nil) { return "" }; return alCat("\n", stringJoin(cls, ";\n")) }()
		if (!alTruthy(hasAfter)) {
			return alCat("receive", pstr, "\n", pad, "end"), u1
		} else {
			tstr, u2 := xarErlExpr(toE, env1, stbl, nil, 0)
			astr, u3 := xarErlRenderBody(abody, xarErlEnvWithUsed(env1, u2), stbl, true, alWrap((lvl + 1)))
			return alCat("receive", pstr, "\n", pad, "after ", tstr, " ->\n", cpad, astr, "\n", pad, "end"), u3
		}
	}
}

// Pair alternating key/value expressions into `K => V` entries for an Erlang `#{...}` map literal.
func xarErlMapPairs(vals XarStrlist, acc XarStrlist) XarStrlist {
	if (vals == nil) {
		return reverse(acc)
	} else {
		k := alHead(vals)
		v := alListHeadOr(alTail(vals), "nil")
		rem := func() any { if pairp(alTail(vals)) { return alTail(alTail(vals)) }; return nil }()
		return xarErlMapPairs(rem, alCons(alCat(k, " => ", v), acc))
	}
}

// Render `(spawn fn [args])` as an Erlang `spawn(fun() -> ... end)` expression, unboxing literal `(list ...)` arg lists directly.
func xarErlRenderSpawn(args any, env any, stbl any) any {
	n := xarProperListLen(args)
	if (n == 0) {
		return alValues("spawn(fun() -> nil end)", xarErlEnvUsed(env))
	} else if (n == 1) {
		fnE := alHead(args)
		if (symbolp(fnE) && (alGet(xarErlEnvRmap(env), alStr(fnE)) == nil)) {
			return alValues(alCat("spawn(fun() -> ", xarErlResolveCallTarget(alStr(fnE), env, stbl), "() end)"), xarErlEnvUsed(env))
		} else {
			fs, u1 := xarErlExpr(fnE, env, stbl, nil, 0)
			return alValues(alCat("spawn(fun() -> (", fs, ")() end)"), u1)
		}
	} else {
		fnE := alHead(args)
		alst := alHead(alTail(args))
		if (pairp(alst) &&
			symbolp(alHead(alst)) &&
			alEq(alHead(alst), alSym("list")) &&
			alTruthy(xarProperListP(alTail(alst)))) {
			avals, u1 := xarErlExprList(alTail(alst), env, stbl, nil)
			if (symbolp(fnE) && (alGet(xarErlEnvRmap(env), alStr(fnE)) == nil)) {
				return alValues(alCat("spawn(fun() -> ", xarErlResolveCallTarget(alStr(fnE), env, stbl), "(", stringJoin(avals, ", "), ") end)"), u1)
			} else {
				fs, u2 := xarErlExpr(fnE, xarErlEnvWithUsed(env, u1), stbl, nil, 0)
				return alValues(alCat("spawn(fun() -> (", fs, ")(", stringJoin(avals, ", "), ") end)"), u2)
			}
		} else {
			fs, u1 := xarErlExpr(fnE, env, stbl, nil, 0)
			as, u2 := xarErlExpr(alst, xarErlEnvWithUsed(env, u1), stbl, nil, 0)
			return alValues(alCat("spawn(fun() -> al_apply(", fs, ", ", as, ") end)"), u2)
		}
	}
}

// Render any Alien expression to Erlang syntax (atoms, vars, zero-field ADTs, `defvar` thunks, `fun f/n` refs, higher-order calls) threading used vars.
func xarErlExpr(expr any, env any, stbl any, inSeq any, lvl any) any {
	kw := xarErlEnvKw(env)
	u := xarErlEnvUsed(env)
	if (expr == nil) {
		return alValues("nil", u)
	} else if (alEq(expr, true) && (alGet(xarErlEnvRmap(env), "t") == nil)) {
		return alValues("true", u)
	} else if numberp(expr) {
		return alValues(alStr(expr), u)
	} else if f64p(expr) {
		return alValues(xarErlF64Lit(expr), u)
	} else if stringp(expr) {
		return alValues(xarErlEscapeStr(expr), u)
	} else if symbolp(expr) {
		raw := alStr(expr)
		lhit := alGet(xarErlEnvRmap(env), raw)
		if (!(lhit == nil)) {
			return alValues(lhit, u)
		} else if alEqual(raw, "nil") {
			return alValues("nil", u)
		} else if alEqual(raw, "t") {
			return alValues("true", u)
		} else if alTruthy(xarAdtZeroFieldInP(expr, env, stbl)) {
			_ak, _bk, vmem, _tm := xarResolveAdtVar(raw, env, stbl)
			return alValues(alCat("{", xarErlAdtTag(vmem, kw), "}"), u)
		} else if (!(xarErlLookupVarDef(raw, env) == nil)) {
			return alValues(alCat(xarErlLookupVarDef(raw, env), "()"), u)
		} else if (!(xarErlLookupFunEntry(raw, env, stbl) == nil)) {
			fe := xarErlLookupFunEntry(raw, env, stbl)
			return alValues(alCat("fun ", alHead(fe), "/", alStr(alTail(fe))), u)
		} else {
			return alValues(xarErlAtomLit(raw, kw), u)
		}
	} else if (!pairp(expr)) {
		return alValues(xarErlEscapeStr(formatSexp(expr)), u)
	} else if (!symbolp(alHead(expr))) {
		fs, u1 := xarErlExpr(alHead(expr), env, stbl, nil, 0)
		avals, u2 := xarErlExprList(alTail(expr), xarErlEnvWithUsed(env, u1), stbl, nil)
		return alValues(alCat("(", fs, ")(", stringJoin(avals, ", "), ")"), u2)
	} else {
		return xarErlCallExpr(expr, env, stbl, inSeq, lvl)
	}
}

// Dispatch symbol-headed call expressions to Erlang special forms, actors, arithmetic, type predicates, collections, ADTs, or function calls.
func xarErlCallExpr(expr any, env any, stbl any, inSeq any, lvl any) any {
	hd := alHead(expr)
	args := alTail(expr)
	hn := alStr(hd)
	n := xarProperListLen(args)
	kw := xarErlEnvKw(env)
	u := xarErlEnvUsed(env)
	lhit := alGet(xarErlEnvRmap(env), hn)
	if ((!alTruthy(xarSpecialHeadP(hn))) && (!(lhit == nil))) {
		avals0, u1 := xarErlExprList(args, env, stbl, nil)
		avals := xarErlPackRestArgs(avals0, xarLamvarCallK(hd, stbl))
		return alValues(alCat(lhit, "(", stringJoin(avals, ", "), ")"), u1)
	} else if alEqual(hn, "quote") {
		return alValues(func() any { if pairp(args) { return xarIndentCont(xarErlRenderQuote(alHead(args), kw), xarIndent(lvl)) }; return "nil" }(), u)
	} else if alEqual(hn, "quasiquote") {
		if pairp(args) {
			return xarErlRenderQq(alHead(args), env, stbl)
		} else {
			return alValues("nil", u)
		}
	} else if alEqual(hn, "__xa_vec_lit") {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(xarErlFmtDelim("al_vec([", "])", avals, lvl, 100), u1)
	} else if alEqual(hn, "->>") {
		return xarErlExpr(xarDesugarThread(args, env), env, stbl, inSeq, lvl)
	} else if alEqual(hn, "if") {
		if (n < 2) {
			return alValues("nil", u)
		} else {
			return xarErlRenderIf(
				alHead(args),
				alHead(alTail(args)),
				func() any { if (n >= 3) { return alHead(alTail(alTail(args))) }; return nil }(),
				env,
				stbl,
				lvl,
			)
		}
	} else if alEqual(hn, "cond") {
		return xarErlRenderCondLoop(args, env, stbl, lvl)
	} else if alTruthy(xarStrEq2(hn, "and", "or")) {
		return xarErlRenderAndor(hn, args, env, stbl, lvl)
	} else if (alEqual(hn, "not") && (n == 1)) {
		s, u1 := xarErlCond(alHead(args), env, stbl)
		return alValues(alCat("(not ", s, ")"), u1)
	} else if alTruthy(xarStrEq2(hn, "let", "par-let")) {
		if (!pairp(args)) {
			return alValues("nil", u)
		} else {
			return xarErlRenderLet(
				alHead(args),
				func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }(),
				alEqual(hn, "par-let"),
				env,
				stbl,
				inSeq,
				lvl,
			)
		}
	} else if alEqual(hn, "let*") {
		if (!pairp(args)) {
			return alValues("nil", u)
		} else {
			return xarErlRenderLetstar(
				alHead(args),
				func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }(),
				env,
				stbl,
				inSeq,
				lvl,
			)
		}
	} else if alTruthy(xarStrEq2(hn, "bind", "mv-let")) {
		if (n < 2) {
			return alValues("nil", u)
		} else {
			return xarErlRenderMvlet(
				alHead(args),
				alHead(alTail(args)),
				func() any { if (alTail(alTail(args)) == nil) { return []any{nil} }; return alTail(alTail(args)) }(),
				env,
				stbl,
				inSeq,
				lvl,
			)
		}
	} else if alEqual(hn, "progn") {
		return xarErlRenderBody(args, env, stbl, inSeq, lvl)
	} else if alEqual(hn, "with-arena") {
		ilvl := func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }()
		bstr, u1 := xarErlRenderBody(args, env, stbl, true, ilvl)
		if alTruthy(inSeq) {
			return alValues(alCat("% with-arena\n", xarIndent(ilvl), bstr), u1)
		} else {
			return alValues(alCat("begin\n", xarIndent(ilvl), "% with-arena\n", xarIndent(ilvl), bstr, "\n", xarIndent(lvl), "end"), u1)
		}
	} else if alEqual(hn, "case") {
		if (!pairp(args)) {
			return alValues("nil", u)
		} else {
			return xarErlRenderCase(alHead(args), alTail(args), env, stbl, lvl)
		}
	} else if alEqual(hn, "match") {
		if (!pairp(args)) {
			return alValues("nil", u)
		} else {
			return xarErlRenderMatch(alHead(args), alTail(args), env, stbl, lvl)
		}
	} else if (alEqual(hn, "self") && (n == 0)) {
		return alValues("self()", u)
	} else if alEqual(hn, "spawn") {
		return xarErlRenderSpawn(args, env, stbl)
	} else if (alEqual(hn, "monitor") && (n == 1)) {
		p, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("erlang:monitor(process, ", p, ")"), u1)
	} else if (alEqual(hn, "demonitor") && (n == 1)) {
		r, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("erlang:demonitor(", r, ")"), u1)
	} else if (alEqual(hn, "send") && (n == 2)) {
		p, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		m, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("(", p, " ! ", m, ")"), u2)
	} else if (alEqual(hn, "recv") && (n == 0)) {
		mv, env1 := xarErlFreshTmp("AlMsg", env)
		return alValues(alCat("receive ", mv, " -> ", mv, " end"), xarErlEnvUsed(env1))
	} else if (alEqual(hn, "recv-timeout") && (n == 1)) {
		ms, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		mv, env1 := xarErlFreshTmp("AlMsg", xarErlEnvWithUsed(env, u1))
		return alValues(alCat("receive ", mv, " -> ", mv, " after ", ms, " -> nil end"), xarErlEnvUsed(env1))
	} else if alEqual(hn, "recv-match") {
		return xarErlRenderRecvMatch(args, env, stbl, lvl)
	} else if alEqual(hn, "lambda") {
		params := func() any { if pairp(args) { return alHead(args) }; return nil }()
		rest := func() any { if (pairp(args) && pairp(alTail(args))) { return alTail(args) }; return []any{nil} }()
		_hasRet, _retTy, body := xarSplitDefunBody(rest)
		pnames, _pt, _pr, _pu, env1 := xarErlBindParamsEx(params, nil, env, stbl, nil, nil, nil, nil)
		bstr, u1 := xarErlRenderBody(body, env1, stbl, true, alWrap((lvl + 1)))
		return alValues(alCat("fun(", stringJoin(pnames, ", "), ") -> ", bstr, " end"), u1)
	} else if (alEqual(hn, "funcall") && (n >= 1)) {
		fs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		avals0, u2 := xarErlExprList(alTail(args), xarErlEnvWithUsed(env, u1), stbl, nil)
		fcall := func() any { if (symbolp(alHead(args)) && (!(alGet(xarErlEnvRmap(env), alStr(alHead(args))) == nil))) { return fs }; return alCat("(", fs, ")") }()
		avals := xarErlPackRestArgs(avals0, xarLamvarCallK(alHead(args), stbl))
		return alValues(alCat(fcall, "(", stringJoin(avals, ", "), ")"), u2)
	} else if (alEqual(hn, "apply") && (n == 2)) {
		fs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		as, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("al_apply(", fs, ", ", as, ")"), u2)
	} else if alEqual(hn, "values") {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		if (avals == nil) {
			return alValues("{values}", u1)
		} else if (alTail(avals) == nil) {
			return alValues(alHead(avals), u1)
		} else {
			return alValues(alCat("{values, ", stringJoin(avals, ", "), "}"), u1)
		}
	} else if alEqual(hn, "error") {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		if (avals == nil) {
			return alValues("error(alien_error)", u1)
		} else if (alTail(avals) == nil) {
			return alValues(alCat("error(", alHead(avals), ")"), u1)
		} else {
			return alValues(alCat("error({", stringJoin(avals, ", "), "})"), u1)
		}
	} else if alEqual(hn, "catch-return") {
		cbody := func() any { if (args == nil) { return []any{nil} }; return args }()
		bstr, u1 := xarErlRenderBody(cbody, env, stbl, true, alWrap((lvl + 1)))
		rv, env1 := xarErlFreshTmp("AlRv", xarErlEnvWithUsed(env, u1))
		pad := xarIndent(lvl)
		cpad := xarIndent(alWrap((lvl + 1)))
		return alValues(alCat("try\n", cpad, bstr, "\n", pad, "catch\n", cpad, "throw:{al_return, ", rv, "} -> ", rv, "\n", pad, "end"), xarErlEnvUsed(env1))
	} else if alEqual(hn, "return-val") {
		vstr, u1 := func() any { if (args == nil) { return alValues("nil", u) }; return xarErlExpr(alHead(args), env, stbl, nil, 0) }()
		return alValues(alCat("throw({al_return, ", vstr, "})"), u1)
	} else if (alEqual(hn, "future") && (n >= 1)) {
		bstr, u1 := xarErlRenderBody(args, env, stbl, true, alWrap((lvl + 1)))
		return alValues(alCat("al_future(fun() -> ", bstr, " end)"), u1)
	} else if (alEqual(hn, "force") && (n == 1)) {
		fs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_force(", fs, ")"), u1)
	} else if (alEqual(hn, "futurep") && (n == 1)) {
		xs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		if alTruthy(xarAtomExprP(alHead(args))) {
			return alValues(alCat("(is_tuple(", xs, ") andalso element(1, ", xs, ") =:= al_future)"), u1)
		} else {
			return alValues(alCat("al_futurep(", xs, ")"), u1)
		}
	} else if (alEqual(hn, "xa-try") && (n == 1)) {
		ts, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_try(", ts, ")"), u1)
	} else if (alEqual(hn, "setq") && (n == 2) && symbolp(alHead(args))) {
		katom := xarErlAtomLit(alStr(alHead(args)), kw)
		vs, u1 := xarErlExpr(alHead(alTail(args)), env, stbl, nil, 0)
		tv, env1 := xarErlFreshTmp("AlSet", xarErlEnvWithUsed(env, u1))
		return alValues(alCat("begin ", tv, " = ", vs, ", _ = put(", katom, ", ", tv, "), ", tv, " end"), xarErlEnvUsed(env1))
	} else if (alEqual(hn, "while") && (n >= 1)) {
		cs, u1 := xarErlCond(alHead(args), env, stbl)
		bs, u2 := xarErlRenderBody(
	func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }(),
	xarErlEnvWithUsed(env, u1),
	stbl,
	true,
	alWrap((lvl + 1)),
)
		return alValues(alCat("al_while(fun() -> ", cs, " end, fun() -> ", bs, " end)"), u2)
	} else if (alTruthy(xarStrEq2(hn, "/", "fx/")) && (n >= 2)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		res := xarRenderHelperFold("al_div", alTail(avals), alHead(avals))
		return alValues(func() any { if alEqual(hn, "fx/") { return alCat("al_wrap(", res, ")") }; return res }(), u1)
	} else if (alTruthy(xarStrEq2(hn, "mod", "fxmod")) && (n >= 2)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(xarRenderHelperFold("al_mod", alTail(avals), alHead(avals)), u1)
	} else if (!(xarErlInfixOp(hn) == nil)) {
		op := xarErlInfixOp(hn)
		wrap := xarFxWrapOpP(hn)
		if (n == 0) {
			if (alEqual(hn, "+") || alEqual(hn, "fx+") || alEqual(hn, "f64+")) {
				return alValues("0", u)
			} else if (alEqual(hn, "*") || alEqual(hn, "fx*") || alEqual(hn, "f64*")) {
				return alValues("1", u)
			} else {
				return alValues("0", u)
			}
		} else if (n == 1) {
			a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
			if (alEqual(hn, "-") || alEqual(hn, "fx-") || alEqual(hn, "f64-")) {
				r := alCat("(-", xarWrapRecv(a0), ")")
				return alValues(func() any { if alTruthy(wrap) { return alCat("al_wrap(", r, ")") }; return r }(), u1)
			} else {
				return alValues(a0, u1)
			}
		} else if (alTruthy(xarStrEq2(hn, "fxshl", "fxshr")) && (n == 2)) {
			a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
			a1Ast := alHead(alTail(args))
			a1, u2 := xarErlExpr(a1Ast, xarErlEnvWithUsed(env, u1), stbl, nil, 0)
			rhs := func() any { if (numberp(a1Ast) && (a1Ast >= 0) && (a1Ast <= 63)) { return a1 }; return alCat("(", a1, " band 63)") }()
			r := alCat("(", a0, " ", op, " ", rhs, ")")
			return alValues(func() any { if alTruthy(wrap) { return alCat("al_wrap(", r, ")") }; return r }(), u2)
		} else {
			avals, u1 := xarErlExprList(args, env, stbl, nil)
			r := xarErlFoldBin(op, alTail(avals), alHead(avals))
			return alValues(func() any { if alTruthy(wrap) { return alCat("al_wrap(", r, ")") }; return r }(), u1)
		}
	} else if (!(xarErlCmpOp(hn) == nil)) {
		op := xarErlCmpOp(hn)
		if (n < 2) {
			return alValues("true", u)
		} else {
			avals, u1 := xarErlExprList(args, env, stbl, nil)
			return alValues(xarErlFoldCmp(op, avals, nil), u1)
		}
	} else if (alEqual(hn, "null") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		if alTruthy(xarAtomExprP(alHead(args))) {
			return alValues(alCat("(", a0, " =:= nil orelse ", a0, " =:= [])"), u1)
		} else {
			return alValues(alCat("al_null(", a0, ")"), u1)
		}
	} else if (alEqual(hn, "pairp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		if alTruthy(xarAtomExprP(alHead(args))) {
			return alValues(alCat("(is_list(", a0, ") andalso ", a0, " =/= [])"), u1)
		} else {
			return alValues(alCat("al_pairp(", a0, ")"), u1)
		}
	} else if (alEqual(hn, "numberp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_number(", a0, ")"), u1)
	} else if (alEqual(hn, "f64p") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_float(", a0, ")"), u1)
	} else if (alEqual(hn, "symbolp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_atom(", a0, ")"), u1)
	} else if (alEqual(hn, "stringp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_list(", a0, ")"), u1)
	} else if (alEqual(hn, "mapp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_map(", a0, ")"), u1)
	} else if (alEqual(hn, "pidp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_pid(", a0, ")"), u1)
	} else if (alEqual(hn, "pvecp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_vecp(", a0, ")"), u1)
	} else if ((alEqual(hn, "vecp") ||
			alEqual(hn, "i64-vecp") ||
			alEqual(hn, "f64-vecp") ||
			alEqual(hn, "f32-vecp") ||
			alEqual(hn, "i32-vecp") ||
			alEqual(hn, "u8-vecp")) &&
		(n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		if alTruthy(xarAtomExprP(alHead(args))) {
			return alValues(alCat("(is_tuple(", a0, ") andalso element(1, ", a0, ") =:= al_vec)"), u1)
		} else {
			return alValues(alCat("al_vecp(", a0, ")"), u1)
		}
	} else if (alEqual(hn, "cons") && (n == 2)) {
		h, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		tlAst := alHead(alTail(args))
		if ((tlAst == nil) ||
			(pairp(tlAst) &&
				symbolp(alHead(tlAst)) &&
				alEq(alHead(tlAst), alSym("quote")) &&
				(alHead(alTail(tlAst)) == nil))) {
			return alValues(alCat("[", h, "]"), u1)
		} else if (pairp(tlAst) &&
			symbolp(alHead(tlAst)) &&
			alTruthy(xarStrEq2(alStr(alHead(tlAst)), "list", "cons"))) {
			tl, u2 := xarErlExpr(tlAst, xarErlEnvWithUsed(env, u1), stbl, nil, 0)
			return alValues(alCat("[", h, " | ", tl, "]"), u2)
		} else {
			tl, u2 := xarErlExpr(tlAst, xarErlEnvWithUsed(env, u1), stbl, nil, 0)
			return alValues(alCat("al_cons(", h, ", ", tl, ")"), u2)
		}
	} else if (alEqual(hn, "car") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_car(", a0, ")"), u1)
	} else if (alEqual(hn, "cdr") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_cdr(", a0, ")"), u1)
	} else if (alEqual(hn, "cadr") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_car(al_cdr(", a0, "))"), u1)
	} else if (alEqual(hn, "cddr") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_cdr(al_cdr(", a0, "))"), u1)
	} else if alEqual(hn, "list") {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(xarErlFmtDelim("[", "]", avals, lvl, 100), u1)
	} else if alEqual(hn, "vec") {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(xarErlFmtDelim("al_vec([", "])", avals, lvl, 100), u1)
	} else if (alEqual(hn, "nth") && (n == 2)) {
		i, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		xs, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("al_nth(", i, ", ", xs, ")"), u2)
	} else if (alEqual(hn, "reverse") && (n == 1)) {
		xs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("lists:reverse(", xs, ")"), u1)
	} else if (alEqual(hn, "append") && (n == 2)) {
		a, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		b, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("(", a, " ++ ", b, ")"), u2)
	} else if (alEqual(hn, "make-map") && (n == 0)) {
		return alValues("#{}", u)
	} else if alEqual(hn, "map") {
		if (args == nil) {
			return alValues("#{}", u)
		} else {
			avals, u1 := xarErlExprList(args, env, stbl, nil)
			return alValues(alCat("#{", stringJoin(xarErlMapPairs(avals, nil), ", "), "}"), u1)
		}
	} else if (alTruthy(xarStrEq2(hn, "map-get", "get")) && (n == 2)) {
		m, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		k, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("maps:get(", k, ", ", m, ", nil)"), u2)
	} else if (alTruthy(xarStrEq2(hn, "map-get-or", "get-or")) && (n == 3)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("al_map_get_or(", stringJoin(avals, ", "), ")"), u1)
	} else if (alTruthy(xarStrEq2(hn, "vec-get-or", "pvec-get-or")) && (n == 3)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("al_vec_get_or(", stringJoin(avals, ", "), ")"), u1)
	} else if (alEqual(hn, "list-head-or") && (n == 2)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("al_list_head_or(", stringJoin(avals, ", "), ")"), u1)
	} else if (alEqual(hn, "try-parse-lisp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_try_parse_lisp(", a0, ")"), u1)
	} else if (alTruthy(xarStrEq2(hn, "map-has", "has")) && (n == 2)) {
		m, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		k, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("maps:is_key(", k, ", ", m, ")"), u2)
	} else if (alEqual(hn, "map-put") && (n == 3)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("maps:put(", alHead(alTail(avals)), ", ", alHead(alTail(alTail(avals))), ", ", alHead(avals), ")"), u1)
	} else if (alEqual(hn, "put") && (n == 3)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("al_put(", stringJoin(avals, ", "), ")"), u1)
	} else if (alTruthy(xarStrEq2(hn, "map-del", "del")) && (n == 2)) {
		m, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		k, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("maps:remove(", k, ", ", m, ")"), u2)
	} else if (alEqual(hn, "map-keys") && (n == 1)) {
		m, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("maps:keys(", m, ")"), u1)
	} else if alTruthy(xarStrEq2(hn, "string-append", "cat")) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		if (avals == nil) {
			return alValues("\"\"", u1)
		} else if (alTail(avals) == nil) {
			return alValues(alHead(avals), u1)
		} else {
			return alValues(alCat("(", stringJoin(avals, " ++ "), ")"), u1)
		}
	} else if (alEqual(hn, "str") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_str(", a0, ")"), u1)
	} else if (alEqual(hn, "int") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_int(", a0, ")"), u1)
	} else if (alEqual(hn, "f64") && (n == 1)) {
		a0Ast := alHead(args)
		if (numberp(a0Ast) && (a0Ast >= -9223372036854775808) && (a0Ast <= 9223372036854775807)) {
			return alValues(alCat(alStr(a0Ast), ".0"), u)
		} else {
			a0, u1 := xarErlExpr(a0Ast, env, stbl, nil, 0)
			return alValues(alCat("al_f64(", a0, ")"), u1)
		}
	} else if (alEqual(hn, "f64->int") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("trunc(", a0, ")"), u1)
	} else if (alEqual(hn, "f64->str") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_str(", a0, ")"), u1)
	} else if (alTruthy(xarStrEq2(hn, "string-to-symbol", "sym")) && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_sym(", a0, ")"), u1)
	} else if (alEqual(hn, "string-downcase") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("string:lowercase(", a0, ")"), u1)
	} else if ((alEqual(hn, "string-length") ||
			alEqual(hn, "vec-len") ||
			alEqual(hn, "pvec-len") ||
			alEqual(hn, "map-len") ||
			alEqual(hn, "length") ||
			alEqual(hn, "slice-len") ||
			alEqual(hn, "i64-vec-len") ||
			alEqual(hn, "f64-vec-len") ||
			alEqual(hn, "f32-vec-len") ||
			alEqual(hn, "i32-vec-len") ||
			alEqual(hn, "u8-vec-len") ||
			alEqual(hn, "len")) &&
		(n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_len(", a0, ")"), u1)
	} else if ((alEqual(hn, "at") ||
			alEqual(hn, "vec-ref") ||
			alEqual(hn, "pvec-ref") ||
			alEqual(hn, "char-code-at") ||
			alEqual(hn, "byte") ||
			alEqual(hn, "i64-vec-ref") ||
			alEqual(hn, "f64-vec-ref") ||
			alEqual(hn, "f32-vec-ref") ||
			alEqual(hn, "i32-vec-ref") ||
			alEqual(hn, "u8-vec-ref")) &&
		(n == 2)) {
		v, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		i, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("al_at(", v, ", ", i, ")"), u2)
	} else if ((alEqual(hn, "sub") || alEqual(hn, "slice") || alEqual(hn, "substring")) && (n == 3)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("al_sub(", stringJoin(avals, ", "), ")"), u1)
	} else if ((alEqual(hn, "i64-vec-from-list") ||
			alEqual(hn, "f64-vec-from-list") ||
			alEqual(hn, "f32-vec-from-list") ||
			alEqual(hn, "i32-vec-from-list") ||
			alEqual(hn, "u8-vec-from-list")) &&
		(n == 1)) {
		xs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_vec(", xs, ")"), u1)
	} else if ((alEqual(hn, "i64-vec-make") ||
			alEqual(hn, "f32-vec-make") ||
			alEqual(hn, "i32-vec-make") ||
			alEqual(hn, "u8-vec-make")) &&
		(n == 2)) {
		cnt, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		fill, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("al_vec(lists:duplicate(", cnt, ", ", fill, "))"), u2)
	} else if ((alEqual(hn, "i64-vec-sum") ||
			alEqual(hn, "f64-vec-sum") ||
			alEqual(hn, "f32-vec-sum") ||
			alEqual(hn, "i32-vec-sum") ||
			alEqual(hn, "u8-vec-sum")) &&
		(n == 1)) {
		v, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_vec_sum(", v, ")"), u1)
	} else if alTruthy(xarAdtCtorHeadP(hn, env, stbl)) {
		_ak, _bk, vmem, _tm := xarResolveAdtVar(hn, env, stbl)
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		tag := xarErlAdtTag(vmem, kw)
		if (avals == nil) {
			return alValues(alCat("{", tag, "}"), u1)
		} else {
			return alValues(alCat("{", tag, ", ", stringJoin(avals, ", "), "}"), u1)
		}
	} else {
		target := xarErlResolveCallTarget(hn, env, stbl)
		vk := xarErlLookupVarMacro(hn, env, stbl)
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		fvals := func() any { if (vk == nil) { return avals }; return xarErlPackVarArgs(avals, vk, nil) }()
		return alValues(xarErlFmtDelim(alCat(target, "("), ")", fvals, lvl, 100), u1)
	}
}

// Render `requires` or `ensures` contract predicates as indented `al_assert(..., kind)` Erlang expressions.
func xarErlRenderAsserts(exprs any, kind any, env any, stbl any, acc any) (any, any) {
	if (exprs == nil) {
		return reverse(acc), xarErlEnvUsed(env)
	} else {
		cs, u1 := xarErlCond(alHead(exprs), env, stbl)
		return xarErlRenderAsserts(
			alTail(exprs),
			kind,
			xarErlEnvWithUsed(env, u1),
			stbl,
			alCons(alCat("    al_assert(", cs, ", \"", kind, "\")"), acc),
		)
	}
}

// Render termination `(decreases ...)` measures as indented `% decreases:` comments inside Erlang function bodies.
func xarErlRenderDecreases(decs any, env any, stbl any, acc any) any {
	if (decs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		es, _u := xarErlExpr(alHead(decs), env, stbl, nil, 0)
		return xarErlRenderDecreases(
			alTail(decs),
			env,
			stbl,
			alCons(alCat("    % decreases: ", xarSanitizeComment(es, nil), "\n"), acc),
		)
	}
}

// Format parameter type annotations into a comma-separated Erlang `-spec` argument list, defaulting untyped slots to `any()`.
func xarErlFmtSpecParams(ptypes any, acc any) any {
	if (ptypes == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarErlFmtSpecParams(
			alTail(ptypes),
			alCons(func() any { if (alHead(ptypes) == nil) { return "any()" }; return alHead(ptypes) }(), acc),
		)
	}
}

// Check whether at least one parameter carries a type annotation so `-spec` comments are emitted only when typed.
func xarErlHasAnyTypeP(ptypes any) any {
	if (ptypes == nil) {
		return nil
	} else if (!(alHead(ptypes) == nil)) {
		return true
	} else {
		return xarErlHasAnyTypeP(alTail(ptypes))
	}
}

// Render a `def`/`defun`/`def-`/`defmacro` as an Erlang function clause with docblocks, `-spec` comments, contracts, and `Result` postcondition checks.
func xarErlRenderDefun(form any, isLocal any, isMacro any, env0 any, stbl any, doc any, annotate any) any {
	_fnSym, rawFn, tparams0 := xarSplitFnHdr(alHead(alTail(form)))
	tparams, evars := xarPartitionTparams(tparams0)
	params := alHead(alTail(alTail(form)))
	rest := alTail(alTail(alTail(form)))
	kw := xarErlEnvKw(env0)
	cm := xarErlEnvCurmod(env0)
	fnName := xarErlFlatFnName(rawFn, cm, kw, stbl)
	modCtx := xarEnvToModCtx(xarEnvWithMod(xarEnvEmpty("py"), cm, xarErlEnvAliases(env0), xarErlEnvUnqual(env0)))
	tpset := func() any { if (tparams == nil) { return nil }; return xarTparamStrsToSet(tparams, map[any]any{}) }()
	evset := func() any { if (evars == nil) { return nil }; return xarTparamStrsToSet(evars, map[any]any{}) }()
	stblTp := xarStblWithEvset(xarStblWithTpset(stbl, tpset), evset)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(form) }; return "" }()
	hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body := xarSplitDefunPartsEv(rest, evset)
	retTyExpr, hasRpred, rpred := func() any { if alTruthy(hasRet) { return xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx) }; return alValues(nil, nil, nil) }()
	fnEnv0 := xarErlEnvMake(
		map[any]any{},
		map[any]any{},
		kw,
		cm,
		xarErlEnvAliases(env0),
		xarErlEnvUnqual(env0),
		xarErlEnvFuns(env0),
		xarErlEnvVars(env0),
	)
	pnames, ptypes, paramReqs, uniqPs, env1 := xarErlBindParamsEx(params, isMacro, fnEnv0, stblTp, nil, nil, nil, nil)
	reqs := xarAppendFast(paramReqs, reqs0)
	ens := func() any { if alTruthy(hasRpred) { return alCons(rpred, ens0) }; return ens0 }()
	retTy := func() any { if alTruthy(hasRet) { return xarErlRenderType(retTyExpr, env1, stblTp, tpset) }; return nil }()
	uniqAll := func() any { if (alTruthy(hasRet) && alTruthy(xarTyIsUniqueP(retTyExpr))) { return xarAppendFast(uniqPs, []any{alCat("-> ", alStr(retTyExpr))}) }; return uniqPs }()
	specCmt := func() any { if (alTruthy(hasRet) || alTruthy(xarErlHasAnyTypeP(ptypes))) { return alCat("% -spec ", fnName, "(", xarErlFmtSpecParams(ptypes, nil), ") -> ", func() any { if alTruthy(hasRet) { return retTy }; return "any()" }(), ".\n") }; return "" }()
	bounds := xarTparamBounds(tparams, xarHdrConstraints(alHead(alTail(form))), nil)
	reqCmt := func() any {
		if alTruthy(xarAnyBoundsP(bounds)) {
			return alCat("% requires: ", xarSanitizeComment(
				xarBoundsNote(xarPascalTparams(tparams, kw, nil), bounds, stbl, kw, nil),
				nil,
			), "\n")
		} else {
			return ""
		}
	}()
	locCmt := func() any {
		if alTruthy(isMacro) {
			return "% @macro\n"
		} else if alTruthy(isLocal) {
			return "% local\n"
		} else {
			return ""
		}
	}()
	capS := func() any {
		if alTruthy(hasCap) {
			return xarFmtCapSpec(capSpec)
		} else if (!(evars == nil)) {
			return stringJoin(evars, " ")
		} else {
			return nil
		}
	}()
	capCmt := func() any { if (capS == nil) { return "" }; return alCat("% !caps: ", xarSanitizeComment(capS, nil), "\n") }()
	uniqCmt := func() any { if (uniqAll == nil) { return "" }; return alCat("% !unique: ", xarSanitizeComment(stringJoin(uniqAll, ", "), nil), "\n") }()
	decS := xarErlRenderDecreases(decs, env1, stblTp, nil)
	reqLines, u1 := xarErlRenderAsserts(reqs, "requires", env1, stblTp, nil)
	env2 := xarErlEnvWithUsed(env1, u1)
	reqPfx := func() any { if (reqLines == nil) { return "" }; return alCat(stringJoin(reqLines, ",\n"), ",\n") }()
	if (ens == nil) {
		bstr, _u2 := xarErlRenderBody(body, env2, stblTp, true, 1)
		return alCat(ann, doc, locCmt, capCmt, uniqCmt, reqCmt, specCmt, fnName, "(", stringJoin(pnames, ", "), ") ->\n", decS, reqPfx, "    ", bstr, ".\n\n")
	} else {
		rvar, env3 := xarErlFreshTmp("Result", env2)
		bstr, u2 := xarErlRenderBody(body, env3, stblTp, nil, 1)
		ensEnv := xarErlEnvMake(
			alPut(xarErlEnvRmap(env3), "result", rvar),
			u2,
			kw,
			cm,
			xarErlEnvAliases(env3),
			xarErlEnvUnqual(env3),
			xarErlEnvFuns(env3),
			xarErlEnvVars(env3),
		)
		ensLines, _u3 := xarErlRenderAsserts(ens, "ensures", ensEnv, stblTp, nil)
		return alCat(ann, doc, locCmt, capCmt, uniqCmt, reqCmt, specCmt, fnName, "(", stringJoin(pnames, ", "), ") ->\n", decS, reqPfx, "    ", rvar, " = ", bstr, ",\n", stringJoin(ensLines, ",\n"), ",\n", "    ", rvar, ".\n\n")
	}
}

// Struct -> -record(name, {f1, f2}). + non-colliding make_/p/getter/with_ helpers
// Collect `(raw-field-str . mangled-field-atom)` pairs so getters/updaters derive names from raw
// Alien field spellings while record patterns match the mangled Erlang field atoms.
func xarErlStructFieldPairs(fields any, kw any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		fsym, _ht, _ty := xarSplitTypedItem(alHead(fields))
		raw := alStr(fsym)
		return xarErlStructFieldPairs(alTail(fields), kw, alCons(alCons(raw, xarErlAtomIdent(raw, kw)), acc))
	}
}

// Extract the mangled Erlang field atom list from `(raw . atom)` struct field pairs.
func xarErlPairCdrs(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xarErlPairCdrs(alTail(ps), alCons(alTail(alHead(ps)), acc))
	}
}

// Build deduplicated Erlang constructor variable names and `field = Var` record initializer pairs from
// a struct's field atoms so distinct fields like `a-1` and `a1` never collide in the head pattern.
func xarErlStructCtorArgs(fatoms any, used any, accV any, accP any) (any, any) {
	if (fatoms == nil) {
		return reverse(accV), reverse(accP)
	} else {
		fa := alHead(fatoms)
		base := xarErlVarBase(fa)
		vn := func() any { if alHas(used, base) { return xarErlFreshVarLoop(base, 1, used) }; return base }()
		return xarErlStructCtorArgs(
			alTail(fatoms),
			alPut(used, vn, true),
			alCons(vn, accV),
			alCons(alCat(fa, " = ", vn), accP),
		)
	}
}

// Emit non-colliding per-field record getter and functional-update (`with_`) helper functions for an
// Erlang `-record`, deriving function names from raw Alien field names and threading `seen`.
func xarErlStructFieldHelpers(rname any, sraw any, curmod any, fentries any, kw any, stbl any, seen any, acc any) (any, any) {
	if (fentries == nil) {
		return bytesConcat(reverse(acc)), seen
	} else {
		fraw := alHead(alHead(fentries))
		fa := alTail(alHead(fentries))
		gfn := xarErlFlatFnName(alCat(sraw, "-", fraw), curmod, kw, stbl)
		wfn := xarErlFlatFnName(alCat(sraw, "-with-", fraw), curmod, kw, stbl)
		gkey := alCat("__def_", gfn, "/1")
		wkey := alCat("__def_", wfn, "/2")
		hasG := alHas(seen, gkey)
		gline := func() any { if alTruthy(hasG) { return "" }; return alCat(gfn, "(#", rname, "{", fa, " = Val}) -> Val.\n") }()
		seen1 := func() any { if alTruthy(hasG) { return seen }; return alPut(seen, gkey, true) }()
		hasW := alHas(seen1, wkey)
		wline := func() any { if alTruthy(hasW) { return "" }; return alCat(wfn, "(Rec, Val) -> Rec#", rname, "{", fa, " = Val}.\n") }()
		seen2 := func() any { if alTruthy(hasW) { return seen1 }; return alPut(seen1, wkey, true) }()
		return xarErlStructFieldHelpers(
			rname,
			sraw,
			curmod,
			alTail(fentries),
			kw,
			stbl,
			seen2,
			alCons(alCat(gline, wline), acc),
		)
	}
}

// Render `(struct ...)` / `(defstruct ...)` as an Erlang `-record(...)` declaration plus non-colliding
// `make_*`, `*_p`, getter, and updater helpers (giving a field named `p` priority over `s_p/1` as in Alien).
func xarErlRenderStruct(form any, env any, stbl any, doc any, annotate any) (any, any, any) {
	_ssym, snameRaw, tparams0 := xarSplitTypeHdr(alHead(alTail(form)))
	tparams, _evs := xarPartitionTparams(tparams0)
	kw := xarErlEnvKw(env)
	cm := xarErlEnvCurmod(env)
	rname := xarErlFlatFnName(snameRaw, cm, kw, stbl)
	modCtx := xarEnvToModCtx(xarEnvWithMod(xarEnvEmpty("py"), cm, xarErlEnvAliases(env), xarErlEnvUnqual(env)))
	fields := xarStructFieldsCtx(form, stbl, xarTparamStrsToSet(tparams, map[any]any{}), modCtx)
	fentries := xarErlStructFieldPairs(fields, kw, nil)
	fatoms := xarErlPairCdrs(fentries, nil)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(form) }; return "" }()
	recDecl := alCat(ann, doc, "-record(", rname, ", {", stringJoin(fatoms, ", "), "}).\n\n")
	funs := xarErlEnvFuns(env)
	nfields := xarProperListLen(fatoms)
	mkFn := xarErlFlatFnName(alCat("make-", snameRaw), cm, kw, stbl)
	pFn := xarErlFlatFnName(alCat(snameRaw, "-p"), cm, kw, stbl)
	mkKey := alCat("__def_", mkFn, "/", alStr(nfields))
	pKey := alCat("__def_", pFn, "/1")
	vargs, fpairs := xarErlStructCtorArgs(fatoms, map[any]any{}, nil, nil)
	hasMk := alHas(funs, mkKey)
	mkLine := func() any { if alTruthy(hasMk) { return "" }; return alCat(mkFn, "(", stringJoin(vargs, ", "), ") -> #", rname, "{", stringJoin(fpairs, ", "), "}.\n") }()
	seen1 := func() any { if alTruthy(hasMk) { return funs }; return alPut(funs, mkKey, true) }()
	flines, seen2 := xarErlStructFieldHelpers(rname, snameRaw, cm, fentries, kw, stbl, seen1, nil)
	hasP := alHas(seen2, pKey)
	pLine := func() any { if alTruthy(hasP) { return "" }; return alCat(pFn, "(X) -> is_record(X, ", rname, ").\n") }()
	seen3 := func() any { if alTruthy(hasP) { return seen2 }; return alPut(seen2, pKey, true) }()
	hblock := alCat(mkLine, pLine, flines)
	return recDecl, func() any { if (alLen(hblock) == 0) { return "" }; return alCat(hblock, "\n") }(), seen3
}

// Data ADT -> tagged tuple -type comment/spec
func xarErlDataVarType(v any, env any, stbl any, tpset any) any {
	kw := xarErlEnvKw(env)
	if symbolp(v) {
		return alCat("{", xarErlAdtTag(alStr(v), kw), "}")
	} else {
		vraw := alStr(alHead(v))
		tag := xarErlAdtTag(vraw, kw)
		ftys := xarErlDataFieldTypes(alTail(v), env, stbl, tpset, nil)
		if (ftys == nil) {
			return alCat("{", tag, "}")
		} else {
			return alCat("{", tag, ", ", stringJoin(ftys, ", "), "}")
		}
	}
}

// Render the field types of an ADT variant into Erlang Dialyzer type strings, defaulting untyped fields to `any()`.
func xarErlDataFieldTypes(fields any, env any, stbl any, tpset any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		_fsym, hasTy, ty := xarSplitTypedItem(alHead(fields))
		return xarErlDataFieldTypes(
			alTail(fields),
			env,
			stbl,
			tpset,
			alCons(func() any { if alTruthy(hasTy) { return xarErlRenderType(ty, env, stbl, tpset) }; return "any()" }(), acc),
		)
	}
}

// Render all variants of a `(data ...)` sum type into `{tag, ...}` Erlang tagged-tuple type expressions.
func xarErlDataVariantsTypes(vs any, env any, stbl any, tpset any, acc any) any {
	if (vs == nil) {
		return reverse(acc)
	} else {
		return xarErlDataVariantsTypes(
			alTail(vs),
			env,
			stbl,
			tpset,
			alCons(xarErlDataVarType(alHead(vs), env, stbl, tpset), acc),
		)
	}
}

// Convert generic type parameter names into Erlang capitalized type variables for `%% -type` comments.
func xarErlTparamsVars(tps any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else {
		return xarErlTparamsVars(alTail(tps), alCons(xarErlTvarName(alHead(tps)), acc))
	}
}

// Render an algebraic `(data ...)` type as a `%% -type name(Params) :: {tag, ...} | ...` tagged-tuple specification comment.
func xarErlRenderData(form any, env any, stbl any, doc any, annotate any) any {
	_tsym, tnameRaw, tparams0 := xarSplitTypeHdr(alHead(alTail(form)))
	tparams, _evs := xarPartitionTparams(tparams0)
	kw := xarErlEnvKw(env)
	cm := xarErlEnvCurmod(env)
	tatom := xarErlFlatFnName(tnameRaw, cm, kw, stbl)
	tpset := xarTparamStrsToSet(tparams, map[any]any{})
	tvars := xarErlTparamsVars(tparams, nil)
	vstrs := xarErlDataVariantsTypes(alTail(alTail(form)), env, stbl, tpset, nil)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(form) }; return "" }()
	rhs := func() any { if (vstrs == nil) { return "none()" }; return stringJoin(vstrs, " | ") }()
	return alCat(ann, doc, "%% -type ", tatom, "(", stringJoin(tvars, ", "), ") :: ", rhs, ".\n\n")
}

// Recognize Alien primitive/container names that translate directly to built-in Erlang Dialyzer types.
func xarErlPrimTypeP(nm any) any {
	return (alEqual(nm, "i64") ||
		alEqual(nm, "int") ||
		alEqual(nm, "fixnum") ||
		alEqual(nm, "f64") ||
		alEqual(nm, "float") ||
		alEqual(nm, "bool") ||
		alEqual(nm, "boolean") ||
		alEqual(nm, "str") ||
		alEqual(nm, "string") ||
		alEqual(nm, "slice") ||
		alEqual(nm, "sym") ||
		alEqual(nm, "symbol") ||
		alEqual(nm, "pid") ||
		alEqual(nm, "any") ||
		alEqual(nm, "val") ||
		alEqual(nm, "t") ||
		alEqual(nm, "f64-vec") ||
		alEqual(nm, "f32-vec") ||
		alEqual(nm, "i64-vec") ||
		alEqual(nm, "i32-vec") ||
		alEqual(nm, "u8-vec") ||
		alEqual(nm, "list") ||
		alEqual(nm, "vec") ||
		alEqual(nm, "vector") ||
		alEqual(nm, "pvec") ||
		alEqual(nm, "map") ||
		alEqual(nm, "pair") ||
		alEqual(nm, "tuple") ||
		alEqual(nm, "future"))
}

// Return the set of built-in Erlang `name/arity` type keys that must not be redefined by user `-type` attributes.
func xarErlBuiltinTypeSet() any {
	return xarListToSet(
		[]any{
			"integer/0",
			"string/0",
			"list/0",
			"list/1",
			"map/0",
			"boolean/0",
			"term/0",
			"number/0",
			"node/0",
			"timeout/0",
			"byte/0",
			"char/0",
			"any/0",
			"none/0",
			"tuple/0",
			"atom/0",
			"float/0",
			"binary/0",
			"bitstring/0",
			"pid/0",
			"port/0",
			"reference/0",
			"function/0",
			"fun/0",
			"iolist/0",
			"iodata/0",
			"module/0",
			"mfa/0",
			"arity/0",
			"identifier/0",
			"no_return/0",
			"pos_integer/0",
			"neg_integer/0",
			"non_neg_integer/0",
			"nonempty_list/0",
			"nonempty_list/1",
			"maybe_improper_list/0",
			"maybe_improper_list/2",
			"nonempty_improper_list/2",
			"nonempty_maybe_improper_list/0",
			"nonempty_maybe_improper_list/2",
			"nonempty_string/0",
			"nonempty_binary/0",
			"nonempty_bitstring/0",
			"nil/0",
			"dynamic/0",
		},
	)
}

// Check whether a list of type parameter names contains duplicate Erlang variable spellings.
func xarErlTparamsDupP(tps any, seen any) any {
	if (tps == nil) {
		return nil
	} else {
		v := xarErlTvarName(alHead(tps))
		if alHas(seen, v) {
			return true
		} else {
			return xarErlTparamsDupP(alTail(tps), alPut(seen, v, true))
		}
	}
}

// Check whether a lowercased type parameter occurs anywhere inside a proper list of Alien type expressions.
func xarErlTvarUsedListP(tp any, xs any) any {
	if (xs == nil) {
		return nil
	} else if pairp(xs) {
		if alTruthy(xarErlTvarUsedP(tp, alHead(xs))) {
			return true
		} else {
			return xarErlTvarUsedListP(tp, alTail(xs))
		}
	} else {
		return nil
	}
}

// Check whether a lowercased type parameter is actually emitted by `xar-erl-render-type` for `ty`, matching its exact arity rules so unused Erlang `-type` params get `_`-prefixed.
func xarErlTvarUsedP(tp any, ty any) any {
	if symbolp(ty) {
		_isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		return alEqual(nm, tp)
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := alTail(ty)
		if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec") || alEqual(hn, "?")) {
			return alAnd(pairp(args), func() any { return xarErlTvarUsedP(tp, alHead(args)) })
		} else if alTruthy(xarStrEq2(hn, "map", "pair")) {
			return alOr(
				alAnd(pairp(args), func() any { return xarErlTvarUsedP(tp, alHead(args)) }),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return alAnd(pairp(alTail(args)), func() any { return xarErlTvarUsedP(tp, alHead(alTail(args))) })
						},
					)
				},
			)
		} else if alTruthy(xarStrEq2(hn, "values", "tuple")) {
			return alAnd(xarProperListP(args), func() any { return xarErlTvarUsedListP(tp, args) })
		} else if alEqual(hn, "future") {
			return nil
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			return alOr(
				alAnd(
					pairp(args),
					func() any {
						return alAnd(xarProperListP(alHead(args)), func() any { return xarErlTvarUsedListP(tp, alHead(args)) })
					},
				),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return alAnd(pairp(alTail(args)), func() any { return xarErlTvarUsedP(tp, alHead(alTail(args))) })
						},
					)
				},
			)
		} else if alEqual(hn, "struct") {
			return alAnd(
				pairp(args),
				func() any {
					return alAnd((alTail(args) == nil), func() any { return xarErlTvarUsedP(tp, alHead(args)) })
				},
			)
		} else if alEqual(hn, "or") {
			return alAnd(xarProperListP(args), func() any { return xarErlTvarUsedListP(tp, args) })
		} else if alEqual(hn, "pid") {
			return nil
		} else {
			return alAnd(xarProperListP(args), func() any { return xarErlTvarUsedListP(tp, args) })
		}
	} else {
		return nil
	}
}

// Format generic type parameters for an Erlang `-type` header, mapping bare `_` to `_V` and prefixing `_` on parameters unused in the RHS so `erlc` accepts them.
func xarErlAliasTparamsVars(tps any, ty any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else {
		tp := alHead(tps)
		v0 := xarErlTvarName(tp)
		v := func() any { if (alTruthy(xarErlTvarUsedP(tp, ty)) || ((alLen(v0) > 0) && (alAt(v0, 0) == 95))) { return v0 }; return alCat("_", v0) }()
		return xarErlAliasTparamsVars(alTail(tps), ty, alCons(v, acc))
	}
}

// Validate that every type expression in a list is safe to emit inside a real Erlang `-type` attribute.
func xarErlTypeSafeListP(xs any, env any, stbl any, tpset any, safeSet any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		if alTruthy(xarErlTypeSafeP(alHead(xs), env, stbl, tpset, safeSet)) {
			return xarErlTypeSafeListP(alTail(xs), env, stbl, tpset, safeSet)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether an Alien type expression references only built-in Erlang types, scoped type vars, and declared safe `-type` aliases.
func xarErlTypeSafeP(ty any, env any, stbl any, tpset any, safeSet any) any {
	if symbolp(ty) {
		isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		rawSym := func() any { if alTruthy(isb) { return alSub(alStr(ty), 1, alLen(alStr(ty))) }; return alStr(ty) }()
		if ((!(tpset == nil)) && alHas(tpset, nm)) {
			return true
		} else if alTruthy(xarErlPrimTypeP(nm)) {
			return true
		} else {
			tatom, isRem := xarErlResolveTypeAtom(rawSym, env, stbl)
			return ((!alTruthy(isRem)) && alHas(safeSet, alCat(tatom, "/0")))
		}
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := alTail(ty)
		rawHd := func() any { if alTruthy(isb) { return alSub(alStr(alHead(ty)), 1, alLen(alStr(alHead(ty)))) }; return alStr(alHead(ty)) }()
		if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec") || alEqual(hn, "?")) {
			if pairp(args) {
				return xarErlTypeSafeP(alHead(args), env, stbl, tpset, safeSet)
			} else {
				return true
			}
		} else if alTruthy(xarStrEq2(hn, "map", "pair")) {
			return alAnd(
				func() any { if pairp(args) { return xarErlTypeSafeP(alHead(args), env, stbl, tpset, safeSet) }; return true }(),
				func() any {
					return func() any { if (pairp(args) && pairp(alTail(args))) { return xarErlTypeSafeP(alHead(alTail(args)), env, stbl, tpset, safeSet) }; return true }()
				},
			)
		} else if alTruthy(xarStrEq2(hn, "values", "tuple")) {
			return alAnd(
				xarProperListP(args),
				func() any {
					return xarErlTypeSafeListP(args, env, stbl, tpset, safeSet)
				},
			)
		} else if alEqual(hn, "future") {
			return true
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			return alAnd(
				func() any { if (pairp(args) && alTruthy(xarProperListP(alHead(args)))) { return xarErlTypeSafeListP(alHead(args), env, stbl, tpset, safeSet) }; return true }(),
				func() any {
					return func() any { if (pairp(args) && pairp(alTail(args))) { return xarErlTypeSafeP(alHead(alTail(args)), env, stbl, tpset, safeSet) }; return true }()
				},
			)
		} else if alEqual(hn, "struct") {
			if (pairp(args) && (alTail(args) == nil)) {
				return xarErlTypeSafeP(alHead(args), env, stbl, tpset, safeSet)
			} else {
				return true
			}
		} else if alEqual(hn, "or") {
			return alAnd(
				xarProperListP(args),
				func() any {
					return xarErlTypeSafeListP(args, env, stbl, tpset, safeSet)
				},
			)
		} else if alEqual(hn, "pid") {
			return true
		} else if alTruthy(xarPrimVecHeadP(hn)) {
			return (xarPrimVecLen(args) >= 0)
		} else {
			tatom, isRem := xarErlResolveTypeAtom(rawHd, env, stbl)
			vargs := xarStripEffTypeArgs(args, stringDowncase(alStr(alHead(ty))), stbl, xarEnvToModCtx(env))
			n := xarProperListLen(vargs)
			return alAnd(
				(!alTruthy(isRem)),
				func() any {
					return alAnd(
						(n >= 0),
						func() any {
							return alAnd(
								alHas(safeSet, alCat(tatom, "/", alStr(n))),
								func() any {
									return xarErlTypeSafeListP(vargs, env, stbl, tpset, safeSet)
								},
							)
						},
					)
				},
			)
		}
	} else {
		return true
	}
}

// Collect all `(type ...)` alias declarations across top-level and module forms, skipping duplicates and built-in Erlang type keys.
func xarErlCollectTypeAliasesLoop(forms any, env any, stbl any, posPfx any, idx any, builtins any, seen any, acc any) (any, any) {
	if (forms == nil) {
		return reverse(acc), seen
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		nidx := alWrap((idx + 1))
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			if alEqual(hn, "import") {
				return xarErlCollectTypeAliasesLoop(
					rem,
					xarErlEnvApplyImport(env, f, stbl),
					stbl,
					posPfx,
					nidx,
					builtins,
					seen,
					acc,
				)
			} else if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				mlow := stringDowncase(alStr(alHead(alTail(f))))
				cpfx := func() any { if alEqual(posPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return alCat(posPfx, alStr(idx), ":") }()
				menv := xarErlEnvWithMod(env, mlow, map[any]any{}, map[any]any{})
				subEntries, seen1 := xarErlCollectTypeAliasesLoop(alTail(alTail(f)), menv, stbl, cpfx, 0, builtins, seen, nil)
				return xarErlCollectTypeAliasesLoop(
					rem,
					env,
					stbl,
					posPfx,
					nidx,
					builtins,
					seen1,
					xarRevAppend(subEntries, acc),
				)
			} else if (alEqual(hn, "type") &&
				(flen >= 3) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_tsym, traw, tparams0 := xarSplitTypeHdr(alHead(alTail(f)))
				tparams, _evs := xarPartitionTparams(tparams0)
				kw := xarErlEnvKw(env)
				cm := xarErlEnvCurmod(env)
				tatom := xarErlFlatFnName(traw, cm, kw, stbl)
				arity := xarProperListLen(tparams)
				taKey := alCat(tatom, "/", alStr(arity))
				posKey := alCat(posPfx, alStr(idx))
				dupTp := xarErlTparamsDupP(tparams, map[any]any{})
				if (alTruthy(dupTp) || alHas(seen, taKey) || alHas(builtins, taKey)) {
					return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc)
				} else {
					return xarErlCollectTypeAliasesLoop(
						rem,
						env,
						stbl,
						posPfx,
						nidx,
						builtins,
						alPut(seen, taKey, true),
						alCons([]any{taKey, posKey, tparams, alHead(alTail(alTail(f))), env}, acc),
					)
				}
			} else {
				return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc)
			}
		}
	}
}

// Run one filtering pass over collected Erlang type aliases, retaining only those whose RHS is `erlc`-safe under `safe-set`.
func xarErlFilterSafeOnce(entries any, stbl any, safeSet any, nextSet any, dropped any) (any, any) {
	if (entries == nil) {
		return nextSet, dropped
	} else {
		e := alHead(entries)
		taKey := alAt(e, 0)
		tparams := alAt(e, 2)
		target := alAt(e, 3)
		eenv := alAt(e, 4)
		if (!(alHas(safeSet, taKey))) {
			return xarErlFilterSafeOnce(alTail(entries), stbl, safeSet, nextSet, dropped)
		} else {
			tpset := func() any { if (tparams == nil) { return nil }; return xarTparamStrsToSet(tparams, map[any]any{}) }()
			if alTruthy(xarErlTypeSafeP(target, eenv, stbl, tpset, safeSet)) {
				return xarErlFilterSafeOnce(alTail(entries), stbl, safeSet, alPut(nextSet, taKey, true), dropped)
			} else {
				return xarErlFilterSafeOnce(alTail(entries), stbl, safeSet, nextSet, true)
			}
		}
	}
}

// Compute the greatest fixed point of mutually `erlc`-safe Erlang `-type` aliases.
func xarErlComputeSafeTypes(entries any, stbl any, safeSet any) any {
	nextSet, dropped := xarErlFilterSafeOnce(entries, stbl, safeSet, map[any]any{}, nil)
	if alTruthy(dropped) {
		return xarErlComputeSafeTypes(entries, stbl, nextSet)
	} else {
		return nextSet
	}
}

// Extract positional keys and ordered `atom/arity` export entries for all `erlc`-safe Erlang type aliases.
func xarErlFinalizeSafeTypes(entries any, safeSet any, safePos any, expAcc any) (any, any) {
	if (entries == nil) {
		return safePos, reverse(expAcc)
	} else {
		e := alHead(entries)
		taKey := alAt(e, 0)
		posKey := alAt(e, 1)
		if alHas(safeSet, taKey) {
			return xarErlFinalizeSafeTypes(
				alTail(entries),
				safeSet,
				alPut(safePos, posKey, true),
				alCons(taKey, expAcc),
			)
		} else {
			return xarErlFinalizeSafeTypes(alTail(entries), safeSet, safePos, expAcc)
		}
	}
}

// Render a `(type Alias Target)` or `(type (Alias tp1 ...) Target)` form as a real Erlang `-type` attribute when `erlc`-safe, or a `%% -type` comment otherwise.
func xarErlRenderTypeAlias(form any, env any, stbl any, doc any, annotate any, posKey any) any {
	_tsym, tnameRaw, tparams0 := xarSplitTypeHdr(alHead(alTail(form)))
	tparams, _evs := xarPartitionTparams(tparams0)
	targetTy := alHead(alTail(alTail(form)))
	kw := xarErlEnvKw(env)
	cm := xarErlEnvCurmod(env)
	tatom := xarErlFlatFnName(tnameRaw, cm, kw, stbl)
	tpset := func() any { if (tparams == nil) { return nil }; return xarTparamStrsToSet(tparams, map[any]any{}) }()
	stblTp := xarStblWithTpset(stbl, tpset)
	tvars := xarErlAliasTparamsVars(tparams, targetTy, nil)
	rhs := xarErlRenderType(targetTy, env, stblTp, tpset)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(form) }; return "" }()
	spos := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__erl_safe_pos") }()
	pfx := func() any { if ((!(spos == nil)) && alHas(spos, posKey)) { return "-type " }; return "%% -type " }()
	return alCat(ann, doc, pfx, tatom, "(", stringJoin(tvars, ", "), ") :: ", rhs, ".\n\n")
}

// Apply (import ...) to Erlang env
func xarErlEnvApplyImport(env any, f any, stbl any) any {
	if (!(pairp(alTail(f)) && symbolp(alHead(alTail(f))))) {
		return env
	} else {
		tm := stringDowncase(alStr(alHead(alTail(f))))
		hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
		apfx := func() any { if alTruthy(hasAl) { return stringDowncase(alStr(alias)) }; return tm }()
		al1 := alPut(xarErlEnvAliases(env), apfx, tm)
		uq0 := xarErlEnvUnqual(env)
		uq1 := func() any {
			if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) {
				return xarEnvAddOnly(uq0, tm, onlys)
			} else if alTruthy(hasAl) {
				return uq0
			} else {
				expAll := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exp_all_", tm)) }()
				exps := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exps_", tm)) }()
				if ((!alTruthy(expAll)) && (!(exps == nil))) {
					return xarEnvAddKeys(uq0, tm, mapKeys(exps))
				} else {
					defs := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_defs_", tm)) }()
					if (defs == nil) {
						return uq0
					} else {
						return xarEnvAddKeys(uq0, tm, mapKeys(defs))
					}
				}
			}
		}()
		return xarErlEnvWithMod(env, xarErlEnvCurmod(env), al1, uq1)
	}
}

// Top-level walk collecting records, type specs, functions, and stray expressions with positional docblocks and recursive `pos-pfx` keys.
func xarErlRenderFormsLoop(forms any, env any, stbl any, docs any, docPfx any, posPfx any, idx any, annotate any, recAcc any, typeAcc any, fnAcc any, topAcc any) (any, any, any, any) {
	if (forms == nil) {
		return recAcc, typeAcc, fnAcc, topAcc
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		nidx := alWrap((idx + 1))
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarErlRenderFormsLoop(
				rem,
				env,
				stbl,
				docs,
				docPfx,
				posPfx,
				nidx,
				annotate,
				recAcc,
				typeAcc,
				fnAcc,
				alCons(f, topAcc),
			)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			doc := xarRenderDocblockFor(f, docs, docPfx, idx, "erl")
			if ((flen >= 3) &&
				(((alEqual(hn, "def") ||
							alEqual(hn, "defun") ||
							alEqual(hn, "def-") ||
							alEqual(hn, "defun-local")) &&
						alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
					(alEqual(hn, "defmacro") && symbolp(alHead(alTail(f)))))) {
				code := xarErlRenderDefun(
					f,
					xarStrEq2(hn, "def-", "defun-local"),
					alEqual(hn, "defmacro"),
					env,
					stbl,
					doc,
					annotate,
				)
				return xarErlRenderFormsLoop(
					rem,
					env,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					typeAcc,
					alCons(code, fnAcc),
					topAcc,
				)
			} else if (alTruthy(xarStrEq2(hn, "struct", "defstruct")) &&
				(flen >= 2) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				rdecl, hcode, funs2 := xarErlRenderStruct(f, env, stbl, doc, annotate)
				env2 := xarErlEnvMake(
					xarErlEnvRmap(env),
					xarErlEnvUsed(env),
					xarErlEnvKw(env),
					xarErlEnvCurmod(env),
					xarErlEnvAliases(env),
					xarErlEnvUnqual(env),
					funs2,
					xarErlEnvVars(env),
				)
				return xarErlRenderFormsLoop(
					rem,
					env2,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					alCons(rdecl, recAcc),
					typeAcc,
					func() any { if (alLen(hcode) == 0) { return fnAcc }; return alCons(hcode, fnAcc) }(),
					topAcc,
				)
			} else if (alEqual(hn, "data") &&
				(flen >= 2) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				tdecl := xarErlRenderData(f, env, stbl, doc, annotate)
				return xarErlRenderFormsLoop(
					rem,
					env,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					alCons(tdecl, typeAcc),
					fnAcc,
					topAcc,
				)
			} else if (alEqual(hn, "type") &&
				(flen >= 3) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				tdecl := xarErlRenderTypeAlias(f, env, stbl, doc, annotate, alCat(posPfx, alStr(idx)))
				return xarErlRenderFormsLoop(
					rem,
					env,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					alCons(tdecl, typeAcc),
					fnAcc,
					topAcc,
				)
			} else if (alEqual(hn, "defvar") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				raw := alStr(alHead(alTail(f)))
				kw := xarErlEnvKw(env)
				cm := xarErlEnvCurmod(env)
				vfn := xarErlFlatFnName(raw, cm, kw, stbl)
				init := func() any { if (flen >= 3) { return alHead(alTail(alTail(f))) }; return nil }()
				ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(f) }; return "" }()
				istr, _u := xarErlExpr(init, env, stbl, true, 1)
				code := alCat(ann, vfn, "() ->\n    ", istr, ".\n\n")
				return xarErlRenderFormsLoop(
					rem,
					env,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					typeAcc,
					alCons(code, fnAcc),
					topAcc,
				)
			} else if alTruthy(xarTraitFormP(f)) {
				tdecl := xarErlRenderTrait(f, env, stbl, doc, annotate)
				return xarErlRenderFormsLoop(
					rem,
					env,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					alCons(tdecl, typeAcc),
					fnAcc,
					topAcc,
				)
			} else if alTruthy(xarImplFormP(f)) {
				code := xarErlRenderImpl(f, env, stbl, doc, annotate)
				return xarErlRenderFormsLoop(
					rem,
					env,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					typeAcc,
					alCons(code, fnAcc),
					topAcc,
				)
			} else if alEqual(hn, "export") {
				return xarErlRenderFormsLoop(
					rem,
					env,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					typeAcc,
					fnAcc,
					topAcc,
				)
			} else if alEqual(hn, "extern-c") {
				code := alCat(doc, xarRenderExternC(f, xarEnvEmptyS("erl", stbl), "erl"))
				return xarErlRenderFormsLoop(
					rem,
					env,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					typeAcc,
					alCons(code, fnAcc),
					topAcc,
				)
			} else if alEqual(hn, "export-c") {
				code := alCat(doc, xarRenderExportC(f, xarEnvEmptyS("erl", stbl), "erl"))
				return xarErlRenderFormsLoop(
					rem,
					env,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					typeAcc,
					alCons(code, fnAcc),
					topAcc,
				)
			} else if alEqual(hn, "import") {
				env2 := xarErlEnvApplyImport(env, f, stbl)
				return xarErlRenderFormsLoop(
					rem,
					env2,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					typeAcc,
					fnAcc,
					topAcc,
				)
			} else if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				mraw := alStr(alHead(alTail(f)))
				mlow := stringDowncase(mraw)
				cpfx := func() any { if alEqual(docPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return "" }()
				pcpfx := func() any { if alEqual(posPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return alCat(posPfx, alStr(idx), ":") }()
				mhdr := alCat(doc, "% module ", xarSanitizeComment(mraw, nil), "\n\n")
				menv := xarErlEnvWithMod(env, mlow, map[any]any{}, map[any]any{})
				r1, t1, f1, top1 := xarErlRenderFormsLoop(
	alTail(alTail(f)),
	menv,
	stbl,
	docs,
	cpfx,
	pcpfx,
	0,
	annotate,
	recAcc,
	typeAcc,
	alCons(mhdr, fnAcc),
	topAcc,
)
				return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, r1, t1, f1, top1)
			} else {
				return xarErlRenderFormsLoop(
					rem,
					env,
					stbl,
					docs,
					docPfx,
					posPfx,
					nidx,
					annotate,
					recAcc,
					typeAcc,
					fnAcc,
					alCons(f, topAcc),
				)
			}
		}
	}
}

// Scan rendered Erlang code for referenced `al_*` helpers and close transitive helper dependencies (`al_assert` -> `al_truthy`, `al_f64` -> `al_int`).
func xarErlHelpersUsed(body any) any {
	u0 := xarListToSet(xarHelpersUsedLoop(xarErlHelperNames(), body, nil))
	u1 := func() any { if alHas(u0, "al_assert") { return alPut(u0, "al_truthy", true) }; return u0 }()
	u2 := func() any { if alHas(u1, "al_f64") { return alPut(u1, "al_int", true) }; return u1 }()
	return u2
}

// Emit minimal Erlang definitions for only the `al_*` Alien semantics helper functions referenced in the rendered module.
func xarErlRenderHelpers(body any) any {
	used := xarErlHelpersUsed(body)
	if (mapKeys(used) == nil) {
		return ""
	} else {
		return alCat("%% Alien semantics helpers\n\n", func() any { if alHas(used, "al_truthy") { return alCat("al_truthy(nil) -> false;\n", "al_truthy(false) -> false;\n", "al_truthy(_) -> true.\n\n") }; return "" }(), func() any { if alHas(used, "al_assert") { return alCat("al_assert(Cond, Kind) ->\n", "    case al_truthy(Cond) of\n", "        true -> ok;\n", "        false -> erlang:error({contract_failed, Kind})\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_div") { return alCat("al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n", "    Q = A div B,\n", "    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of\n", "        true -> Q - 1;\n", "        false -> Q\n", "    end;\n", "al_div(A, B) when is_float(A), is_float(B) ->\n", "    A / B.\n\n") }; return "" }(), func() any { if alHas(used, "al_mod") { return alCat("al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n", "    M = A rem B,\n", "    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of\n", "        true -> M + B;\n", "        false -> M\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_wrap") { return alCat("al_wrap(X) when is_integer(X) ->\n", "    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).\n\n") }; return "" }(), func() any { if alHas(used, "al_equal") { return "al_equal(A, B) -> A =:= B.\n\n" }; return "" }(), func() any { if alHas(used, "al_eq") { return "al_eq(A, B) -> A =:= B.\n\n" }; return "" }(), func() any { if alHas(used, "al_vec") { return "al_vec(Xs) -> {al_vec, Xs}.\n\n" }; return "" }(), func() any { if alHas(used, "al_at") { return alCat("al_at(nil, _) -> nil;\n", "al_at({al_vec, L}, I) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    lists:nth(K + 1, L);\n", "al_at(L, I) when is_list(L) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    lists:nth(K + 1, L).\n\n") }; return "" }(), func() any { if alHas(used, "al_map_get_or") { return alCat("al_map_get_or(M, K, D) when is_map(M) ->\n", "    case maps:find(K, M) of\n", "        {ok, V} -> V;\n", "        error -> D\n", "    end;\n", "al_map_get_or(_, _, _) -> erlang:error(badarg).\n\n") }; return "" }(), func() any { if alHas(used, "al_vec_get_or") { return alCat("al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    case K >= 0 andalso K < Len of\n", "        true -> lists:nth(K + 1, L);\n", "        false -> D\n", "    end;\n", "al_vec_get_or(_, _, _) -> erlang:error(badarg).\n\n") }; return "" }(), func() any { if alHas(used, "al_list_head_or") { return alCat("al_list_head_or(nil, D) -> D;\n", "al_list_head_or([], D) -> D;\n", "al_list_head_or([H | _], _) -> H;\n", "al_list_head_or(_, _) -> erlang:error(badarg).\n\n") }; return "" }(), func() any { if alHas(used, "al_try_parse_lisp") { return alCat("al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);\n", "al_try_parse_lisp(_) -> erlang:error(badarg).\n\n") }; return "" }(), func() any { if alHas(used, "al_put") { return alCat("al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);\n", "al_put({al_vec, L}, I, V) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    {Prefix, [_ | Suffix]} = lists:split(K, L),\n", "    {al_vec, Prefix ++ [V | Suffix]}.\n\n") }; return "" }(), func() any { if alHas(used, "al_len") { return alCat("al_len(nil) -> 0;\n", "al_len({al_vec, L}) -> length(L);\n", "al_len(M) when is_map(M) -> map_size(M);\n", "al_len(L) when is_list(L) -> length(L);\n", "al_len(B) when is_binary(B) -> byte_size(B).\n\n") }; return "" }(), func() any { if alHas(used, "al_sub") { return alCat("al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};\n", "al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).\n\n") }; return "" }(), func() any { if alHas(used, "al_nth") { return alCat("al_nth(I, L) when is_list(L), I >= 0 ->\n", "    case I < length(L) of\n", "        true -> lists:nth(I + 1, L);\n", "        false -> nil\n", "    end;\n", "al_nth(_, _) -> nil.\n\n") }; return "" }(), func() any { if alHas(used, "al_cons") { return alCat("al_cons(H, nil) -> [H];\n", "al_cons(H, T) -> [H | T].\n\n") }; return "" }(), func() any { if alHas(used, "al_car") { return alCat("al_car([H | _]) -> H;\n", "al_car(_) -> nil.\n\n") }; return "" }(), func() any { if alHas(used, "al_cdr") { return alCat("al_cdr([_ | T]) -> T;\n", "al_cdr(_) -> nil.\n\n") }; return "" }(), func() any { if alHas(used, "al_str") { return alCat("al_str(X) when is_integer(X) -> integer_to_list(X);\n", "al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);\n", "al_str(X) when is_atom(X) -> atom_to_list(X);\n", "al_str(X) when is_list(X) -> X;\n", "al_str(X) -> lists:flatten(io_lib:format(\"~p\", [X])).\n\n") }; return "" }(), func() any { if alHas(used, "al_int") { return alCat("al_int(X) when is_integer(X) -> X;\n", "al_int(X) when is_float(X) -> trunc(X);\n", "al_int(S) when is_list(S) ->\n", "    case string:to_integer(string:trim(S, leading)) of\n", "        {N, _} when is_integer(N) -> N;\n", "        _ -> 0\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_f64") { return alCat("al_f64(X) when is_float(X) -> X;\n", "al_f64(X) when is_integer(X) ->\n", "    try float(X)\n", "    catch\n", "        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;\n", "        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end\n", "    end;\n", "al_f64(S) when is_list(S) ->\n", "    case string:to_float(S) of\n", "        {F, _} when is_float(F) -> F;\n", "        _ -> al_f64(al_int(S))\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_sym") { return alCat("al_sym(S) when is_list(S) -> list_to_atom(S);\n", "al_sym(A) when is_atom(A) -> A.\n\n") }; return "" }(), func() any { if alHas(used, "al_vec_sum") { return alCat("al_vec_sum({al_vec, L}) -> lists:sum(L);\n", "al_vec_sum(L) when is_list(L) -> lists:sum(L).\n\n") }; return "" }(), func() any { if alHas(used, "al_apply") { return "al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).\n\n" }; return "" }(), func() any { if alHas(used, "al_future") { return alCat("al_future(Thunk) ->\n", "    Ref = make_ref(),\n", "    Parent = self(),\n", "    spawn(fun() -> Parent ! {Ref, Thunk()} end),\n", "    {al_future, Ref}.\n\n") }; return "" }(), func() any { if alHas(used, "al_force") { return alCat("al_force({al_future, Ref}) ->\n", "    receive {Ref, Val} -> Val end.\n\n") }; return "" }(), func() any { if alHas(used, "al_try") { return alCat("al_try(Thunk) ->\n", "    try {al_vec, [ok, Thunk()]}\n", "    catch _:Reason -> {al_vec, [err, Reason]}\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_while") { return alCat("al_while(Cond, Body) ->\n", "    case Cond() of\n", "        true -> Body(), al_while(Cond, Body);\n", "        false -> nil\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_pairp") { return alCat("al_pairp([_ | _]) -> true;\n", "al_pairp(_) -> false.\n\n") }; return "" }(), func() any { if alHas(used, "al_null") { return alCat("al_null(nil) -> true;\n", "al_null([]) -> true;\n", "al_null(_) -> false.\n\n") }; return "" }(), func() any { if alHas(used, "al_vecp") { return alCat("al_vecp({al_vec, _}) -> true;\n", "al_vecp(_) -> false.\n\n") }; return "" }(), func() any { if alHas(used, "al_futurep") { return alCat("al_futurep({al_future, _}) -> true;\n", "al_futurep(_) -> false.\n\n") }; return "" }())
	}
}

// Render the parameter types of a trait method header for an Erlang callback comment.
func xarErlTraitPtys(params any, env any, stbl any, tpset any, acc XarStrlist) string {
	if (!pairp(params)) {
		return stringJoin(reverse(acc), ", ")
	} else {
		_ps, hasTy, ty := xarSplitTypedItem(alHead(params))
		return xarErlTraitPtys(
			alTail(params),
			env,
			stbl,
			tpset,
			alCons(func() any { if alTruthy(hasTy) { return xarErlRenderType(ty, env, stbl, tpset) }; return "any()" }(), acc),
		)
	}
}

// Emit one `-callback` comment per trait method, the Erlang reading of the contract each impl meets.
func xarErlTraitCallbacks(ms any, env any, stbl any, kw any, tpset any, acc XarStrlist) string {
	if (ms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		mraw, params, hasRet, ret := xarTraitMethodParts(alHead(ms))
		return xarErlTraitCallbacks(
			alTail(ms),
			env,
			stbl,
			kw,
			tpset,
			alCons(alCat("% -callback ", xarErlFlatFnName(mraw, nil, kw, stbl), "(", xarErlTraitPtys(params, env, stbl, tpset, nil), ") -> ", func() any { if alTruthy(hasRet) { return xarErlRenderType(ret, env, stbl, tpset) }; return "any()" }(), ".\n"), acc),
		)
	}
}

// Render a Wave-T9C trait in Erlang: a commented callback block, since the dispatch itself is
// resolved before any Erlang code exists.
func xarErlRenderTrait(f any, env any, stbl any, doc any, annotate any) any {
	traw, tyvar := xarTraitHdr(f)
	kw := xarErlEnvKw(env)
	tname := alMapGetOr(stbl, alCat("__trait_pascal_", stringDowncase(traw)), traw)
	tpset := func() any { if alEqual(tyvar, "") { return nil }; return xarTparamStrsToSet([]any{tyvar}, map[any]any{}) }()
	stblTp := xarStblWithTpset(stbl, tpset)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(f) }; return "" }()
	return alCat(doc, ann, "% ", xarSanitizeComment(xarTraitNote(tname), nil), "\n", xarErlTraitCallbacks(xarTraitMethods(f), env, stblTp, kw, tpset, nil), "\n")
}

// Append an Erlang first-element guard on `{al_vec, L}` containers so `(vec i64 4)` and
// `(f64-vec 4)` stay disjoint regardless of impl declaration order.
func xarErlVecElemGuard(base string, vn string, elem string) string {
	if alEqual(elem, "f64") {
		return alCat(base, ", (element(2, ", vn, ") =:= [] orelse is_float(hd(element(2, ", vn, "))))")
	} else if alEqual(elem, "i64") {
		return alCat(base, ", (element(2, ", vn, ") =:= [] orelse is_integer(hd(element(2, ", vn, "))))")
	} else if alEqual(elem, "bool") {
		return alCat(base, ", (element(2, ", vn, ") =:= [] orelse is_boolean(hd(element(2, ", vn, "))) orelse hd(element(2, ", vn, ")) =:= nil)")
	} else if alEqual(elem, "str") {
		return alCat(base, ", (element(2, ", vn, ") =:= [] orelse is_list(hd(element(2, ", vn, "))))")
	} else {
		return base
	}
}

// Resolve a concrete impl type head label (`point`, `color`, `m/color`) to its canonical struct or
// ADT key in `stbl` using Erlang's module scope, aliases, and unqualified imports.
func xarErlImplResolveTkey(tlab string, env any, stbl any) any {
	if ((stbl == nil) || (alLen(tlab) == 0)) {
		return nil
	} else {
		n := alLen(tlab)
		sl := xarLastSlashLoop(tlab, 0, n, -1)
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := stringDowncase(alSub(tlab, 0, sl))
			meml := stringDowncase(alSub(tlab, alWrap((sl + 1)), n))
			al := func() any { if (env == nil) { return nil }; return xarErlEnvAliases(env) }()
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			qk := alCat(tm, "/", meml)
			if (alHas(stbl, alCat("__is_struct_", qk)) || alHas(stbl, alCat("__adt_vraws_", qk))) {
				return qk
			} else {
				return nil
			}
		} else {
			cm := func() any { if (env == nil) { return nil }; return xarErlEnvCurmod(env) }()
			uq := func() any { if (env == nil) { return nil }; return xarErlEnvUnqual(env) }()
			tm := func() any { if (uq == nil) { return nil }; return alGet(uq, tlab) }()
			ck := func() any { if (cm == nil) { return nil }; return alCat(cm, "/", tlab) }()
			uk := func() any { if (tm == nil) { return nil }; return alCat(tm, "/", tlab) }()
			if ((!(ck == nil)) &&
				(alHas(stbl, alCat("__is_struct_", ck)) || alHas(stbl, alCat("__adt_vraws_", ck)))) {
				return ck
			} else if ((!(uk == nil)) &&
				(alHas(stbl, alCat("__is_struct_", uk)) || alHas(stbl, alCat("__adt_vraws_", uk)))) {
				return uk
			} else if (alHas(stbl, alCat("__is_struct_", tlab)) || alHas(stbl, alCat("__adt_vraws_", tlab))) {
				return tlab
			} else {
				return nil
			}
		}
	}
}

// Build `element(1, X) =:= <tag>` disjuncts for every variant of an Erlang ADT tuple guard.
func xarErlAdtTagChecks(vraws any, vn string, kw any, acc any) any {
	if (!pairp(vraws)) {
		return reverse(acc)
	} else {
		tag := xarErlAdtTag(alHead(vraws), kw)
		return xarErlAdtTagChecks(alTail(vraws), vn, kw, alCons(alCat("element(1, ", vn, ") =:= ", tag), acc))
	}
}

// Compute the Erlang record atom for a resolved struct key (`point` or `m/point`).
func xarErlStructKeyAtom(tkey string, kw any, stbl any) string {
	sl := xarLastSlashLoop(tkey, 0, alLen(tkey), -1)
	if ((sl > 0) &&
		(alWrap((sl + 1)) < alLen(tkey)) &&
		alTruthy(xarModHasTypeP(alSub(tkey, 0, sl), alSub(tkey, alWrap((sl + 1)), alLen(tkey)), stbl))) {
		return xarErlFlatFnName(alSub(tkey, alWrap((sl + 1)), alLen(tkey)), alSub(tkey, 0, sl), kw, stbl)
	} else {
		return xarErlFlatFnName(tkey, nil, kw, stbl)
	}
}

// Erlang guard testing one impl's concrete type (including primitives, nil-inclusive booleans,
// non-boolean symbols, structs, ADTs, `{al_vec, L}` vectors, and length-indexed vectors), or `""`
// when the type has no cheap guard and becomes the catch-all.
func xarErlTypeGuard(ty any, vn string, env any, stbl any) string {
	tlab := xarTyHeadLabel(ty)
	vlen := xarTySizedLen(ty)
	elem := xarTyElemHead(ty)
	kw := func() any { if (env == nil) { return nil }; return xarErlEnvKw(env) }()
	tkey := xarErlImplResolveTkey(tlab, env, stbl)
	vraws := func() any { if (tkey == nil) { return nil }; return alGet(stbl, alCat("__adt_vraws_", tkey)) }()
	isStruct := ((!(tkey == nil)) && alHas(stbl, alCat("__is_struct_", tkey)))
	if alEqual(tlab, "i64") {
		return alCat("is_integer(", vn, ")")
	} else if alEqual(tlab, "f64") {
		return alCat("is_float(", vn, ")")
	} else if alEqual(tlab, "bool") {
		return alCat("(is_boolean(", vn, ") orelse ", vn, " =:= nil)")
	} else if (alEqual(tlab, "f64-vec") || alEqual(tlab, "f32-vec")) {
		base := alCat("is_tuple(", vn, "), tuple_size(", vn, ") =:= 2, element(1, ", vn, ") =:= al_vec, is_list(element(2, ", vn, "))")
		lchk := func() any { if (vlen >= 0) { return alCat(", length(element(2, ", vn, ")) =:= ", alStr(vlen)) }; return "" }()
		return xarErlVecElemGuard(alCat(base, lchk), vn, "f64")
	} else if (alEqual(tlab, "i64-vec") || alEqual(tlab, "i32-vec") || alEqual(tlab, "u8-vec")) {
		base := alCat("is_tuple(", vn, "), tuple_size(", vn, ") =:= 2, element(1, ", vn, ") =:= al_vec, is_list(element(2, ", vn, "))")
		lchk := func() any { if (vlen >= 0) { return alCat(", length(element(2, ", vn, ")) =:= ", alStr(vlen)) }; return "" }()
		return xarErlVecElemGuard(alCat(base, lchk), vn, "i64")
	} else if (alEqual(tlab, "vec") || alEqual(tlab, "pvec")) {
		base := alCat("is_tuple(", vn, "), tuple_size(", vn, ") =:= 2, element(1, ", vn, ") =:= al_vec, is_list(element(2, ", vn, "))")
		lchk := func() any { if (vlen >= 0) { return alCat(", length(element(2, ", vn, ")) =:= ", alStr(vlen)) }; return "" }()
		return xarErlVecElemGuard(alCat(base, lchk), vn, elem)
	} else if (alEqual(tlab, "str") || alEqual(tlab, "list")) {
		return alCat("is_list(", vn, ")")
	} else if alEqual(tlab, "sym") {
		return alCat("is_atom(", vn, ") andalso not is_boolean(", vn, ") andalso ", vn, " =/= nil")
	} else if alEqual(tlab, "map") {
		return alCat("is_map(", vn, ")")
	} else if alTruthy(isStruct) {
		rname := xarErlStructKeyAtom(tkey, kw, stbl)
		return alCat("is_tuple(", vn, "), tuple_size(", vn, ") >= 1, element(1, ", vn, ") =:= ", rname)
	} else if (!(vraws == nil)) {
		chks := xarErlAdtTagChecks(vraws, vn, kw, nil)
		if (chks == nil) {
			return ""
		} else if (alTail(chks) == nil) {
			return alCat("is_tuple(", vn, "), tuple_size(", vn, ") >= 1, ", alHead(chks))
		} else {
			return alCat("is_tuple(", vn, "), tuple_size(", vn, ") >= 1, (", stringJoin(chks, " orelse "), ")")
		}
	} else {
		return ""
	}
}

// Split Erlang impls into those with a guard and those without, so the unguarded one lands last.
func xarErlSplitGuarded(impls any, vn string, env any, stbl any, accG any, accU any) (any, any) {
	if (impls == nil) {
		return reverse(accG), reverse(accU)
	} else {
		_tr, ty := xarImplHdr(alHead(impls))
		if (alLen(xarErlTypeGuard(ty, vn, env, stbl)) == 0) {
			return xarErlSplitGuarded(alTail(impls), vn, env, stbl, accG, alCons(alHead(impls), accU))
		} else {
			return xarErlSplitGuarded(alTail(impls), vn, env, stbl, alCons(alHead(impls), accG), accU)
		}
	}
}

// Order Erlang dispatch impls: every guarded clause first, then the single catch-all clause.
func xarErlOrderImpls(impls any, vn string, env any, stbl any) any {
	g, u := xarErlSplitGuarded(impls, vn, env, stbl, nil, nil)
	if (u == nil) {
		return g
	} else {
		return xarAppendFast(g, []any{alHead(u)})
	}
}

// Erlang variable names of a parameter list, the arguments a dispatch clause threads through.
func xarErlParamVars(params any, acc XarStrlist) XarStrlist {
	if (!pairp(params)) {
		return reverse(acc)
	} else {
		psym, _ht, _ty := xarSplitTypedItem(alHead(params))
		return xarErlParamVars(alTail(params), alCons(xarErlVarBase(alStr(psym)), acc))
	}
}

// Emit the guarded clauses of an Erlang trait-method dispatcher, the last impl staying unguarded so
// the function is total.
func xarErlDispatchClauses(nm string, mlow string, impls any, vars XarStrlist, vn string, env any, kw any, stbl any, acc XarStrlist) string {
	if (impls == nil) {
		return bytesConcat(reverse(acc))
	} else {
		traw, ty := xarImplHdr(alHead(impls))
		last := (alTail(impls) == nil)
		g := func() any { if alTruthy(last) { return "" }; return xarErlTypeGuard(ty, vn, env, stbl) }()
		call := alCat(xarErlFlatFnName(
			alCat(xarImplBaseRaw(traw, ty), "-", mlow),
			alGet(stbl, "__erl_disp_mod"),
			kw,
			stbl,
		), "(", stringJoin(vars, ", "), ")")
		head := alCat(nm, "(", stringJoin(vars, ", "), ")", func() any { if (alLen(g) == 0) { return "" }; return alCat(" when ", g) }(), " ->\n    ", call, func() any { if alTruthy(last) { return ".\n\n" }; return ";\n" }())
		return xarErlDispatchClauses(nm, mlow, alTail(impls), vars, vn, env, kw, stbl, alCons(head, acc))
	}
}

// Render the Erlang dispatchers of a trait's multi-impl methods as one guarded multi-clause
// function each, the idiomatic Erlang stand-in for a dispatch Alien already resolved.
func xarErlTraitDispatchers(mlows any, tlow any, impls any, env any, stbl any, acc XarStrlist) string {
	if (mlows == nil) {
		return bytesConcat(reverse(acc))
	} else {
		mlow := alHead(mlows)
		kw := xarErlEnvKw(env)
		defs := xarFilter(
			impls,
			func(i any) any {
				return xarImplHasMemberP(i, mlow)
			},
		)
		return xarErlTraitDispatchers(
			alTail(mlows),
			tlow,
			impls,
			env,
			stbl,
			func() any {
				if ((defs == nil) || (alTail(defs) == nil) || (!(alTruthy(xarTraitOwnsMethodP(tlow, mlow, stbl))))) {
					return acc
				} else {
					d := alHead(xarFilter(
						xarImplMembers(alHead(defs)),
						func(m any) any {
							return alEqual(stringDowncase(xarImplMemberName(m)), mlow)
						},
					))
					params, _hr, _rt := xarDefSigParts(d)
					vars := xarErlParamVars(params, nil)
					didx := xarTraitDispatchIdx(mlow, xarTraitFormOf(tlow, stbl))
					vn := func() any { if ((didx < 0) || (didx >= xarProperListLen(vars))) { return "" }; return nth(didx, vars) }()
					ordered := func() any { if alEqual(vn, "") { return []any{alHead(defs)} }; return xarErlOrderImpls(defs, vn, env, stbl) }()
					return alCons(alCat("% ", xarSanitizeComment(
						alCat("Alien resolves trait method ", mlow, " statically; this view dispatches on the implementing argument."),
						nil,
					), "\n", xarErlDispatchClauses(
						xarErlFlatFnName(mlow, xarErlEnvCurmod(env), kw, stbl),
						mlow,
						ordered,
						vars,
						func() any { if alEqual(vn, "") { return func() any { if (vars == nil) { return "X" }; return alHead(vars) }() }; return vn }(),
						env,
						kw,
						stbl,
						nil,
					)), acc)
				}
			}(),
		)
	}
}

// Render every definition one impl expands to with the ordinary Erlang function renderer.
func xarErlRenderImplDefs(ds any, env any, stbl any, annotate any, acc XarStrlist) string {
	if (ds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarErlRenderImplDefs(
			alTail(ds),
			env,
			stbl,
			annotate,
			alCons(xarErlRenderDefun(alHead(ds), nil, nil, env, stbl, "", annotate), acc),
		)
	}
}

// Render a Wave-T9C impl in Erlang: the per-impl functions plus, at the trait's last impl, the
// monomorphic forwarders a bare trait-method call resolves through.
func xarErlRenderImpl(f any, env any, stbl any, doc any, annotate any) any {
	traw, ty := xarImplHdr(f)
	tlow := stringDowncase(traw)
	tname := alMapGetOr(stbl, alCat("__trait_pascal_", tlow), traw)
	impls := xarTraitImpls(tlow, stbl)
	isLast := xarImplIsLastP(f, impls)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(f) }; return "" }()
	defs := xarAppendFast(
		xarImplRenamedMembers(f),
		func() any { if alTruthy(isLast) { return xarTraitForwarderDefs(tlow, stbl) }; return nil }(),
	)
	disp := func() any {
		if alTruthy(isLast) {
			return xarErlTraitDispatchers(
				xarTraitMethodLows(xarTraitFormOf(tlow, stbl), impls),
				tlow,
				impls,
				env,
				alPut(stbl, "__erl_disp_mod", xarErlEnvCurmod(env)),
				nil,
			)
		} else {
			return ""
		}
	}()
	return alCat(doc, ann, "% ", xarSanitizeComment(alCat("Alien impl (", tname, " ", xarTyExprLabel(ty), ")"), nil), "\n", xarErlRenderImplDefs(defs, env, stbl, annotate, nil), disp)
}

// Full Erlang rendering pipeline combining prescan, injective mangling, single-module naming,
// records, functions, `al_toplevel/0`, and selective helpers.
func xarRenderErlProgramDocs(forms any, annotate any, cases any, docs any) (any, any, any, any, any) {
	r := func() any {
		// with-arena
		stats := xarPrescanWithCases(forms, cases)
		df := alAt(stats, 0)
		st := alAt(stats, 1)
		ef := alAt(stats, 2)
		kw := xarErlBuildMangle(forms, alAt(stats, 7))
		smod := xarErlSingleMod(forms)
		stbl0 := alPut(alAt(stats, 7), "__kw_erl", kw)
		stbl := func() any { if (smod == nil) { return stbl0 }; return alPut(stbl0, "__erl_single_mod", smod) }()
		modName := func() any { if (smod == nil) { return "alien_mod" }; return xarErlModAtom(smod, kw) }()
		eff := xarFormatEffects(stats)
		banner := alCat("% [Alien pure view (erlang) | ", alStr(df), " fns, ", alStr(st), " structs | ", alStr(ef), " effectful]\n", func() any { if (eff == nil) { return "" }; return alCat("% effects: ", eff, "\n") }())
		funs, vars, exps := xarErlCollectFunsLoop(forms, nil, kw, stbl, map[any]any{}, map[any]any{}, nil, map[any]any{})
		env0 := xarErlEnvMake(map[any]any{}, map[any]any{}, kw, nil, map[any]any{}, map[any]any{}, funs, vars)
		taEntries, taSeen := xarErlCollectTypeAliasesLoop(
		forms,
		env0,
		stbl,
		"t:",
		0,
		xarErlBuiltinTypeSet(),
		map[any]any{},
		nil,
	)
		safeKeys := xarErlComputeSafeTypes(taEntries, stbl, taSeen)
		safePos, expTypes := xarErlFinalizeSafeTypes(taEntries, safeKeys, map[any]any{}, nil)
		stbl2 := alPut(stbl, "__erl_safe_pos", safePos)
		recAcc, typeAcc, fnAcc, topAcc := xarErlRenderFormsLoop(forms, env0, stbl2, docs, "t:", "t:", 0, annotate, nil, nil, nil, nil)
		topExprs := reverse(topAcc)
		topFn := func() any {
			if (topExprs == nil) {
				return ""
			} else {
				tb, _u := xarErlRenderBody(topExprs, env0, stbl2, true, 1)
				return alCat("al_toplevel() ->\n    ", tb, ".\n\n")
			}
		}()
		expsAll := func() any { if (topExprs == nil) { return exps }; return xarAppendFast(exps, []any{"al_toplevel/0"}) }()
		expTypeLine := func() any { if (expTypes == nil) { return "" }; return alCat("-export_type([", stringJoin(expTypes, ", "), "]).\n") }()
		modHdr := alCat("-module(", modName, ").\n", func() any { if (expsAll == nil) { return "-export([]).\n" }; return alCat("-export([", stringJoin(expsAll, ", "), "]).\n") }(), expTypeLine, "\n")
		recStr := bytesConcat(reverse(recAcc))
		typeStr := bytesConcat(reverse(typeAcc))
		fnStr := alCat(bytesConcat(reverse(fnAcc)), topFn)
		helperStr := xarErlRenderHelpers(fnStr)
		out := xarGoFixUtf8(alCat(banner, modHdr, recStr, typeStr, fnStr, helperStr))
		return []any{out, df, st, ef, xarCountLines(out)}
	}()
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3), alAt(r, 4)
}

// Render parsed Alien forms to Erlang without raw-source docblocks.
func xarRenderErlProgram(forms any, annotate any, cases any) any {
	return xarRenderErlProgramDocs(forms, annotate, cases, map[any]any{})
}

