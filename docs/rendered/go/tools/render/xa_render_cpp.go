// [Alien pure view (go) | 306 fns, 0 structs | 0 effectful]
package alien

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

// Build 2-space indentation strings in 8-space chunks for C++20 nesting depths beyond the fast-path cache.
func xarCppSpacesLoop(n any, acc any) any {
	if (n <= 0) {
		return bytesConcat(acc)
	} else if (n >= 4) {
		return xarCppSpacesLoop(alWrap((n - 4)), alCons("        ", acc))
	} else {
		return xarCppSpacesLoop(alWrap((n - 1)), alCons("  ", acc))
	}
}

// Return 2-space indentation for a C++20 nesting level, fast-pathing depths 0..8.
func xarCppIndent(lvl any) any {
	__xar_case_k := lvl
	switch __xar_case_k {
	case 0:
		return ""
	case 1:
		return "  "
	case 2:
		return "    "
	case 3:
		return "      "
	case 4:
		return "        "
	case 5:
		return "          "
	case 6:
		return "            "
	case 7:
		return "              "
	case 8:
		return "                "
	default:
		return xarCppSpacesLoop(lvl, nil)
	}
}

// Format a byte as a 3-digit C++ octal escape `\NNN` (immune to greedy hex-escape continuation).
func xarCppOctByte(cc any) any {
	return alCat("\\", bytesByte(alWrap((48 + (alShr(cc, 6) & 7)))), bytesByte(alWrap((48 + (alShr(cc, 3) & 7)))), bytesByte(alWrap((48 + (cc & 7)))))
}

// Map ASCII control characters, quotes, and backslashes to canonical C++ string escapes.
func xarCppEscAscii(cc any) any {
	__xar_case_k := cc
	switch __xar_case_k {
	case 10:
		return "\\n"
	case 13:
		return "\\r"
	case 9:
		return "\\t"
	case 34:
		return "\\\""
	case 92:
		return "\\\\"
	default:
		return xarCppOctByte(cc)
	}
}

// Check whether byte sequence at `i` in `s` is a UTF-8 bidirectional control character (`-Wbidi-chars`).
func xarCppBidiLen(s any, i any, n any) any {
	c0 := alAt(s, i)
	if ((c0 == 216) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 156)) {
		return 2
	} else if ((c0 == 226) && (alWrap((i + 2)) < n)) {
		c1 := alAt(s, alWrap((i + 1)))
		c2 := alAt(s, alWrap((i + 2)))
		if ((c1 == 128) && ((c2 == 142) || (c2 == 143) || ((c2 >= 170) && (c2 <= 174)))) {
			return 3
		} else if ((c1 == 129) && (c2 >= 166) && (c2 <= 169)) {
			return 3
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Format `k` consecutive raw bytes starting at `i` as 3-digit C++ octal escapes (used for UTF-8 bidi chars).
func xarCppOctSpan(s any, i any, k any, acc any) any {
	if (k <= 0) {
		return bytesConcat(reverse(acc))
	} else {
		return xarCppOctSpan(s, alWrap((i + 1)), alWrap((k - 1)), alCons(xarCppOctByte(alAt(s, i)), acc))
	}
}

// Tail-recursively escape a byte string into a lossless C++20 double-quoted literal, escaping `??` and bidi chars and tracking embedded NUL bytes.
func xarCppEscapeStrLoop(s any, i any, n any, seg any, acc any, hasNul any) any {
	if (i >= n) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		lit := bytesConcat(alCons("\"", reverse(alCons("\"", acc2))))
		if alTruthy(hasNul) {
			return alCat("std::string(", lit, ", ", alStr(n), ")")
		} else {
			return lit
		}
	} else {
		cc := alAt(s, i)
		if (cc < 128) {
			if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xarCppEscapeStrLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((i + 1)),
					alCons(xarCppEscAscii(cc), acc2),
					alOr(hasNul, func() any { return (cc == 0) }),
				)
			} else if ((cc == 63) && (i > 0) && (alAt(s, alWrap((i - 1))) == 63)) {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xarCppEscapeStrLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons("\\?", acc2), hasNul)
			} else {
				return xarCppEscapeStrLoop(s, alWrap((i + 1)), n, seg, acc, hasNul)
			}
		} else {
			bk := xarCppBidiLen(s, i, n)
			if (bk > 0) {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xarCppEscapeStrLoop(
					s,
					alWrap((i + bk)),
					n,
					alWrap((i + bk)),
					alCons(xarCppOctSpan(s, i, bk, nil), acc2),
					hasNul,
				)
			} else {
				k := xarUtf8SeqLen(s, i, n)
				if (k > 0) {
					return xarCppEscapeStrLoop(s, alWrap((i + k)), n, seg, acc, hasNul)
				} else {
					acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
					return xarCppEscapeStrLoop(
						s,
						alWrap((i + 1)),
						n,
						alWrap((i + 1)),
						alCons(xarCppOctByte(cc), acc2),
						hasNul,
					)
				}
			}
		}
	}
}

// Wrap a byte string in a lossless C++20 string literal (`std::string("...", len)` when NUL is present).
func xarCppEscapeStr(s any) any {
	return xarCppEscapeStrLoop(s, 0, alLen(s), 0, nil, nil)
}

// Test whether `s` ends with `\` optionally followed by horizontal spaces/tabs (C++20 Phase-2 line splice trigger).
func xarCppEndsWithBsP(s any, i any) any {
	if (i < 0) {
		return nil
	} else if alTruthy(func() any {
		c := alAt(s, i)
		return ((c == 32) || (c == 9) || (c == 11) || (c == 12))
	}()) {
		return xarCppEndsWithBsP(s, alWrap((i - 1)))
	} else {
		return (alAt(s, i) == 92)
	}
}

// Sanitize C++20 comment text: strip line breaks/NUL/bad UTF-8/bidi chars, break `??` trigraphs and block delimiters.
func xarCppSanitizeCommentLoop(s any, i any, n any, seg any, isBlock any, acc any) any {
	if (i >= n) {
		out := func() any { if ((acc == nil) && (seg == 0)) { return s }; return bytesConcat(reverse(func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }())) }()
		if ((!alTruthy(isBlock)) && alTruthy(xarCppEndsWithBsP(out, alWrap((alLen(out) - 1))))) {
			return alCat(out, " //")
		} else {
			return out
		}
	} else {
		cc := alAt(s, i)
		if (cc == 0) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xarCppSanitizeCommentLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), isBlock, alCons("?", acc2))
		} else if ((cc == 10) || (cc == 13)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xarCppSanitizeCommentLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), isBlock, alCons(" ", acc2))
		} else if ((cc == 63) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 63)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xarCppSanitizeCommentLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), isBlock, alCons("? ", acc2))
		} else if (alTruthy(isBlock) && (cc == 42) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 47)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xarCppSanitizeCommentLoop(s, alWrap((i + 2)), n, alWrap((i + 2)), isBlock, alCons("* /", acc2))
		} else if (alTruthy(isBlock) && (cc == 47) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 42)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xarCppSanitizeCommentLoop(s, alWrap((i + 2)), n, alWrap((i + 2)), isBlock, alCons("/ *", acc2))
		} else if ((cc == 226) &&
			(alWrap((i + 2)) < n) &&
			(alAt(s, alWrap((i + 1))) == 128) &&
			((alAt(s, alWrap((i + 2))) == 168) || (alAt(s, alWrap((i + 2))) == 169))) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xarCppSanitizeCommentLoop(s, alWrap((i + 3)), n, alWrap((i + 3)), isBlock, alCons(" ", acc2))
		} else if (cc >= 128) {
			bk := xarCppBidiLen(s, i, n)
			if (bk > 0) {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xarCppSanitizeCommentLoop(s, alWrap((i + bk)), n, alWrap((i + bk)), isBlock, alCons("?", acc2))
			} else {
				k := xarUtf8SeqLen(s, i, n)
				if (k > 0) {
					return xarCppSanitizeCommentLoop(s, alWrap((i + k)), n, seg, isBlock, acc)
				} else {
					acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
					return xarCppSanitizeCommentLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), isBlock, alCons("?", acc2))
				}
			}
		} else {
			return xarCppSanitizeCommentLoop(s, alWrap((i + 1)), n, seg, isBlock, acc)
		}
	}
}

// Make arbitrary text safe inside a C++20 single-line or block comment, preventing Phase-2 `\` line splicing and `-Werror` warnings.
func xarCppSanitizeComment(s any, isBlock any) any {
	return xarCppSanitizeCommentLoop(s, 0, alLen(s), 0, isBlock, nil)
}

// Format sanitized docblock lines with `/// ` prefixes for C++20 while neutralizing trailing `\` splices, trigraphs, and bidi chars.
func xarCppRenderDocPrefixLoop(lines any, acc any) any {
	if (lines == nil) {
		return bytesConcat(reverse(acc))
	} else {
		clean := xarCppSanitizeComment(alHead(lines), nil)
		ln := func() any { if alTruthy(xarDocBlankLineP(clean)) { return "///\n" }; return alCat("/// ", clean, "\n") }()
		return xarCppRenderDocPrefixLoop(alTail(lines), alCons(ln, acc))
	}
}

// Look up and render the scanned C++20 `///` docblock for an indexed declaration when present.
func xarCppRenderDocblockFor(f any, docmap any, docPfx any, idx any) any {
	if ((docmap == nil) || (alLen(docPfx) == 0) || (!alTruthy(xarDocblockFormP(f)))) {
		return ""
	} else {
		lines := alGet(docmap, alCat(docPfx, alStr(idx)))
		if (lines == nil) {
			return ""
		} else {
			return xarCppRenderDocPrefixLoop(lines, nil)
		}
	}
}

// Format a C++20 `--annotate` line comment safely neutralized against Phase-2 `\` line splicing and `-Werror` warnings.
func xarCppAnnotateLine(form any) any {
	raw := formatSexp(form)
	cmp := xarCompactStrLoop(raw, 0, alLen(raw), 0, nil, nil)
	return alCat("// Alien: ", xarCppSanitizeComment(cmp, nil), "\n")
}

// Replace raw NUL and invalid UTF-8 bytes outside string literals with `?` so g++ accepts all comments cleanly.
func xarCppFixUtf8(s any) any {
	return xarGoFixUtf8(s)
}

// Return the set of C++20 reserved keywords, alternative operator tokens, prelude/std names, and standard C macros that identifiers must avoid.
func xarCppKwMap() map[any]any {
	return xarListToSet(
		[]any{
			"alignas",
			"alignof",
			"and",
			"and_eq",
			"asm",
			"auto",
			"bitand",
			"bitor",
			"bool",
			"break",
			"case",
			"catch",
			"char",
			"char8_t",
			"char16_t",
			"char32_t",
			"class",
			"compl",
			"concept",
			"const",
			"consteval",
			"constexpr",
			"constinit",
			"const_cast",
			"continue",
			"co_await",
			"co_return",
			"co_yield",
			"decltype",
			"default",
			"delete",
			"do",
			"double",
			"dynamic_cast",
			"else",
			"enum",
			"explicit",
			"export",
			"extern",
			"false",
			"final",
			"float",
			"for",
			"friend",
			"goto",
			"if",
			"import",
			"inline",
			"int",
			"long",
			"module",
			"mutable",
			"namespace",
			"new",
			"noexcept",
			"not",
			"not_eq",
			"nullptr",
			"operator",
			"or",
			"or_eq",
			"override",
			"private",
			"protected",
			"public",
			"register",
			"reinterpret_cast",
			"requires",
			"return",
			"short",
			"signed",
			"sizeof",
			"static",
			"static_assert",
			"static_cast",
			"struct",
			"switch",
			"template",
			"this",
			"thread_local",
			"throw",
			"true",
			"try",
			"typedef",
			"typeid",
			"typename",
			"union",
			"unsigned",
			"using",
			"virtual",
			"void",
			"volatile",
			"wchar_t",
			"while",
			"xor",
			"xor_eq",
			"main",
			"std",
			"AlVal",
			"AlSym",
			"AlPid",
			"AlPair",
			"AlMap",
			"AlBox",
			"errno",
			"NULL",
			"EOF",
			"stdin",
			"stdout",
			"stderr",
			"INT8_MIN",
			"INT8_MAX",
			"UINT8_MAX",
			"INT16_MIN",
			"INT16_MAX",
			"UINT16_MAX",
			"INT32_MIN",
			"INT32_MAX",
			"UINT32_MAX",
			"INT64_MIN",
			"INT64_MAX",
			"UINT64_MAX",
			"INT64_C",
			"UINT64_C",
			"SIZE_MAX",
			"PTRDIFF_MIN",
			"PTRDIFF_MAX",
			"INTPTR_MIN",
			"INTPTR_MAX",
			"UINTPTR_MAX",
			"NAN",
			"INFINITY",
			"HUGE_VAL",
			"linux",
			"unix",
			"major",
			"minor",
			"assert",
			"offsetof",
			"exp",
		},
	)
}

// List all `al_*` and `sexp` C++20 runtime helper functions emitted selectively on demand.
func xarCppHelperNames() XarStrlist {
	return []any{
		"sexp",
		"al_sym",
		"al_list",
		"al_is_null",
		"al_list_empty",
		"al_truthy",
		"al_and",
		"al_or",
		"al_if",
		"al_first_val",
		"al_unbox",
		"al_div",
		"al_mod",
		"al_shl",
		"al_shr",
		"al_fx_add",
		"al_fx_sub",
		"al_fx_mul",
		"al_fx_div",
		"al_fx_neg",
		"al_neg",
		"al_eq",
		"al_equal",
		"al_cons",
		"al_head",
		"al_tail",
		"al_list_head_or",
		"al_is_pair",
		"al_is_vec",
		"al_is_sym",
		"al_is_str",
		"al_is_int",
		"al_is_f64",
		"al_is_map",
		"al_is_list",
		"al_is_future",
		"al_is_pid",
		"al_is_fn",
		"al_at",
		"al_at_c",
		"al_nth",
		"al_vec_ref",
		"al_vec_get_or",
		"al_vec_from_list",
		"al_vec_sum",
		"al_i64_vec_from_list",
		"al_f64_vec_from_list",
		"al_f32_vec_from_list",
		"al_i32_vec_from_list",
		"al_u8_vec_from_list",
		"al_vec_set",
		"al_vec_push",
		"al_vec_dot",
		"al_vec_make",
		"al_i32_vec_make",
		"al_i64_vec_make",
		"al_f64_vec_make",
		"al_f32_vec_make",
		"al_u8_vec_make",
		"al_u8_vec_find",
		"al_append",
		"al_member",
		"al_assoc",
		"al_len",
		"al_sub",
		"al_int",
		"al_f64",
		"al_str",
		"al_cat",
		"al_get",
		"al_map_get_or",
		"al_put",
		"al_has",
		"al_del",
		"al_map_keys",
		"al_map_vals",
		"al_apply",
		"al_assert",
		"al_error",
		"al_big_int",
		"al_nan",
		"al_inf",
		"al_catch_return",
		"al_return_val",
		"al_future",
		"al_force",
		"al_recv",
		"al_recv_timeout",
		"al_quasiquote",
		"al_unquote",
		"al_unquote_splice",
		"al_values",
		"al_reverse",
		"al_format_sexp",
		"al_string_join",
		"al_string_downcase",
		"al_string_find",
		"al_string_eq_at",
		"al_string_ref",
		"al_print",
		"al_get_if",
		"al_is",
		"al_narrow",
		"al_sha256",
		"al_hmac_sha256",
		"al_bytes_concat",
		"al_bytes_byte",
		"al_bytes_find_byte",
		"al_bytes_skip_ws",
		"al_bytes_scan_atom",
		"al_bytes_u32_at",
		"al_bytes_u32",
		"al_bytes_u64",
		"al_bytes_u16",
		"al_bytes_i64",
		"al_bytes_write_file",
		"al_bytes_read_file",
		"al_try",
		"al_parse_lisp",
		"al_try_parse_lisp",
		"al_read_file",
		"al_write_file",
		"al_write_stdout",
		"al_write_stderr",
		"al_print_err",
		"al_sys_exec",
		"al_sys_time_ns",
		"al_sys_stat",
		"al_sys_argv",
		"al_sys_env",
		"al_sys_mkdir",
		"al_sys_unlink",
		"al_sys_rmdir",
		"al_sys_exit",
		"al_sys_getpid",
		"al_sys_sleep_ms",
		"al_self",
		"al_make_pid",
		"al_spawn",
		"al_send",
		"al_monitor",
		"al_node_listen",
		"al_node_connect",
		"al_node_send",
		"al_pmap",
		"al_pfold",
		"al_abs",
		"al_min",
		"al_max",
		"al_sqrt",
		"al_floor",
		"al_ceil",
		"al_round",
		"al_jit_call",
	}
}

// Return C++20 standard types, prelude types, and runtime helper names that user definitions must not shadow.
func xarCppInternalNames() XarStrset {
	return xarListToSet(
		xarAppendFast(
			[]any{
				"AlVal",
				"AlSym",
				"AlPid",
				"AlPair",
				"AlMap",
				"AlBox",
				"std",
				"main",
				"int8_t",
				"int16_t",
				"int32_t",
				"int64_t",
				"uint8_t",
				"uint16_t",
				"uint32_t",
				"uint64_t",
				"size_t",
				"ptrdiff_t",
				"nullptr_t",
			},
			xarCppHelperNames(),
		),
	)
}

// Check whether every byte of a C++ identifier candidate is `_` so non-wildcard symbols never collapse to `_`.
func xarCppAllUnderP(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if (alAt(s, i) == 95) {
		return xarCppAllUnderP(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Eliminate reserved `__` double-underscore sequences inside a C++20 identifier candidate (`[lex.name]`).
func xarCppNoDunderLoop(s any, i any, n any, seg any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (seg == 0)) {
			return s
		} else {
			return bytesConcat(reverse(func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()))
		}
	} else if ((alAt(s, i) == 95) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 95)) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		return xarCppNoDunderLoop(s, alWrap((i + 2)), n, alWrap((i + 2)), alCons("_x_", acc2))
	} else {
		return xarCppNoDunderLoop(s, alWrap((i + 1)), n, seg, acc)
	}
}

// Ensure a C++ identifier is non-empty, avoids reserved `__` / `_[A-Z]` / leading digits, and avoids C++ keywords and C macros.
func xarCppFixHead(s any, kw any) any {
	s0 := func() any { if ((alLen(s) == 0) || alTruthy(xarCppAllUnderP(s, 0, alLen(s)))) { return "v_" }; return s }()
	s1 := func() any { if (stringFind(s0, "__", 0) >= 0) { return xarCppNoDunderLoop(s0, 0, alLen(s0), 0, nil) }; return s0 }()
	c0 := alAt(s1, 0)
	s2 := func() any {
		if ((c0 >= 48) && (c0 <= 57)) {
			return alCat("v_", s1)
		} else if ((c0 == 95) &&
			(alLen(s1) > 1) &&
			alTruthy(func() any {
				c1 := alAt(s1, 1)
				return ((c1 >= 65) && (c1 <= 90))
			}())) {
			return alCat("v", s1)
		} else {
			return s1
		}
	}()
	if alHas(kw, s2) {
		return alCat(s2, "_")
	} else {
		return s2
	}
}

// Sanitize each dot-separated segment of an Alien module path for C++20 `::` namespace formatting.
func xarCppFmtModSegs(segs any, kw any, acc any) any {
	if (segs == nil) {
		return reverse(acc)
	} else {
		return xarCppFmtModSegs(alTail(segs), kw, alCons(xarCppSanitizeIdent(alHead(segs), kw), acc))
	}
}

// Format a dotted Alien module path as a `::`-joined C++20 nested namespace path.
func xarCppFmtModPath(modraw any, kw any) any {
	segs := xarSplitDotLoop(modraw, 0, alLen(modraw), 0, nil)
	fsegs := xarCppFmtModSegs(segs, kw, nil)
	return stringJoin(fsegs, "::")
}

// Compute the base snake_case C++ identifier for a raw symbol, preserving qualified `mod/member` as `mod::member`.
func xarCppSanitizeIdentBase(raw any, kw any) any {
	if alEqual(raw, "_") {
		return "_"
	} else {
		n := alLen(raw)
		sl := func() any {
			if (alEqual(raw, "/") ||
				alEqual(raw, "fx/") ||
				alEqual(raw, "f64/") ||
				alEqual(raw, "/=") ||
				(bytesFindByte(raw, 0, 47) < 0)) {
				return -1
			} else {
				return xarLastSlashLoop(raw, 0, n, -1)
			}
		}()
		if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(raw, alSub(raw, 0, sl), kw))) {
			pfx := alSub(raw, 0, sl)
			mem := alSub(raw, alWrap((sl + 1)), n)
			return alCat(xarCppFmtModPath(pfx, kw), "::", xarCppSanitizeIdent(mem, kw))
		} else {
			return xarCppFixHead(xarSanLoop(raw, 0, n, 0, nil, nil, nil), kw)
		}
	}
}

// Look up the injective mangled C++ identifier via `scache` fast path, `mg:` override, or base sanitization.
func xarCppSanitizeIdent(raw any, kw any) any {
	if alEqual(raw, "_") {
		return "_"
	} else {
		sc := alGet(kw, alSym("scache"))
		hit := func() any { if (sc == nil) { return nil }; return alGet(sc, raw) }()
		if (!(hit == nil)) {
			return hit
		} else {
			mg := alGet(kw, alCat("mg: ", raw))
			if (!(mg == nil)) {
				return mg
			} else {
				return xarCppSanitizeIdentBase(raw, kw)
			}
		}
	}
}

// Convert a raw Alien name to a keyword-safe PascalCase C++ identifier for structs, ADTs, and template parameters.
func xarCppPascalIdent(raw any, kw any) any {
	base := xarPascalLoop(raw, 0, alLen(raw), true, nil)
	return xarCppFixHead(base, kw)
}

// Look up the scanned original PascalCase declaration name for `raw` in `curmod` (preserving `IntList`, `GirKernel`, etc.).
func xarCppDeclPascal(raw any, curmod any, stbl any, kw any) any {
	low := stringDowncase(raw)
	qkey := func() any { if (curmod == nil) { return low }; return alCat(curmod, "/", low) }()
	hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", qkey)) }()
	hit2 := func() any { if ((hit == nil) && (!(stbl == nil))) { return alGet(stbl, alCat("__pascal_", low)) }; return hit }()
	base := func() any { if stringp(hit2) { return hit2 }; return xarPascalLoop(raw, 0, alLen(raw), true, nil) }()
	return xarCppFixHead(base, kw)
}

// Collect user-defined function, macro, and `defvar` names across top-level and module forms to guard C++ prelude names.
func xarCppUserDefsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		f := alHead(stk)
		rest := alTail(stk)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarCppUserDefsLoop(rest, acc)
		} else if ((alEq(alHead(f), alSym("def")) ||
				alEq(alHead(f), alSym("defun")) ||
				alEq(alHead(f), alSym("def-")) ||
				alEq(alHead(f), alSym("defun-local"))) &&
			pairp(alTail(f)) &&
			alTruthy(xarFnHdrP(alHead(alTail(f))))) {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			return xarCppUserDefsLoop(rest, alPut(acc, fraw, true))
		} else if ((alEq(alHead(f), alSym("defmacro")) || alEq(alHead(f), alSym("defvar"))) &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f)))) {
			return xarCppUserDefsLoop(rest, alPut(acc, alStr(alHead(alTail(f))), true))
		} else if (alEq(alHead(f), alSym("module")) && pairp(alTail(f))) {
			return xarCppUserDefsLoop(xarAppendFast(alTail(alTail(f)), rest), acc)
		} else {
			return xarCppUserDefsLoop(rest, acc)
		}
	}
}

// Mark slash-bearing top-level `def`/`defmacro`/`defvar` declarations with `tl:` so they never split as `mod::member`.
func xarCppTopSlashDefsLoop(forms any, stbl any, kw any) any {
	if (forms == nil) {
		return kw
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)) && pairp(alTail(f)))) {
			return xarCppTopSlashDefsLoop(rem, stbl, kw)
		} else if ((alEq(alHead(f), alSym("def")) ||
				alEq(alHead(f), alSym("defun")) ||
				alEq(alHead(f), alSym("def-")) ||
				alEq(alHead(f), alSym("defun-local"))) &&
			alTruthy(xarFnHdrP(alHead(alTail(f))))) {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			return xarCppTopSlashDefsLoop(
				rem,
				stbl,
				func() any { if (bytesFindByte(fraw, 0, 47) >= 0) { return xarTopSlashMarkOne(fraw, stbl, kw) }; return kw }(),
			)
		} else if ((alEq(alHead(f), alSym("defmacro")) || alEq(alHead(f), alSym("defvar"))) &&
			symbolp(alHead(alTail(f)))) {
			raw := alStr(alHead(alTail(f)))
			return xarCppTopSlashDefsLoop(
				rem,
				stbl,
				func() any { if (bytesFindByte(raw, 0, 47) >= 0) { return xarTopSlashMarkOne(raw, stbl, kw) }; return kw }(),
			)
		} else {
			return xarCppTopSlashDefsLoop(rem, stbl, kw)
		}
	}
}

// Precompute base C++ identifiers and a raw-to-base map in one pass so collision checks avoid re-sanitizing symbols.
func xarCppMangleBasesAndMap(names any, kw any, bases any, bmap any) (any, any) {
	if (names == nil) {
		return bases, bmap
	} else {
		raw := alHead(names)
		b := xarCppSanitizeIdentBase(raw, kw)
		return xarCppMangleBasesAndMap(alTail(names), kw, alPut(bases, b, true), alPut(bmap, raw, b))
	}
}

// Assign unique C++ identifiers across all symbols while populating the `scache` memo table for slash-free names.
func xarCppMangleAssign2(names any, kw any, bases any, bmap any, taken any, ov any, scache any, udefs any) (any, any, any) {
	if (names == nil) {
		return taken, ov, scache
	} else {
		raw := alHead(names)
		b := alGet(bmap, raw)
		ownerOk := (alEqual(alGet(taken, b), alSym("internal")) && (alGet(udefs, raw) == nil))
		cacheable := (bytesFindByte(raw, 0, 47) < 0)
		if (alEqual(raw, "_") || (!(alHas(taken, b))) || alTruthy(ownerOk)) {
			return xarCppMangleAssign2(
				alTail(names),
				kw,
				bases,
				bmap,
				alPut(taken, b, raw),
				ov,
				func() any { if alTruthy(cacheable) { return alPut(scache, raw, b) }; return scache }(),
				udefs,
			)
		} else {
			cand := xarMangleFresh(b, 2, taken, bases)
			return xarCppMangleAssign2(
				alTail(names),
				kw,
				bases,
				bmap,
				alPut(taken, cand, raw),
				alPut(ov, alCat("mg: ", raw), cand),
				func() any { if alTruthy(cacheable) { return alPut(scache, raw, cand) }; return scache }(),
				udefs,
			)
		}
	}
}

// Build the per-program C++20 keyword, `tl:` slash-def, `scache`, and injective mangling table.
func xarCppBuildMangle(forms any, stbl any) any {
	kw00 := alPut(xarCppKwMap(), "qm-on", true)
	kw01 := xarTopSlashMarks(stbl, xarMergeMap(kw00, xarQualModsLoop(forms, map[any]any{})))
	kw0 := xarCppTopSlashDefsLoop(forms, stbl, kw01)
	names0 := xarCollectSyms(forms, nil, map[any]any{}, nil)
	names := xarAppendFast(names0, xarSynthCtorNames(forms, xarNameSet(names0, map[any]any{}), nil))
	udefs := xarCppUserDefsLoop(forms, map[any]any{})
	inames := xarCppInternalNames()
	res0 := alPut(xarListToSet(xarCppHelperNames()), "_", true)
	taken0 := xarMarkInternal(mapKeys(inames), res0)
	kw1 := xarMangleMarksPfx(mapKeys(inames), "int: ", kw0)
	bases, bmap := xarCppMangleBasesAndMap(names, kw0, map[any]any{}, map[any]any{})
	taken, ov, scache := xarCppMangleAssign2(names, kw0, bases, bmap, taken0, map[any]any{}, map[any]any{}, udefs)
	return alPut(xarMangleMarks(mapKeys(taken), xarMergeMap(kw1, ov)), alSym("scache"), scache)
}

// Fetch the prebuilt C++20 mangling/keyword table from the symbol table, falling back to the base keyword set.
func xarCppStblKw(stbl any) any {
	k := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__kw_cpp") }()
	if (k == nil) {
		return xarCppKwMap()
	} else {
		return k
	}
}

// Format a top-level function name for C++20 (`main` is already reserved to `main_` via `xar-cpp-kw-map`).
func xarCppFnNameFor(raw any, _curmod any, kw any) any {
	return xarCppSanitizeIdent(raw, kw)
}

// Create a fresh C++20 lexical scope environment backed by the symbol table's mangling map.
func xarCppEnvEmpty(stbl any) any {
	return []any{map[any]any{}, map[any]any{}, xarCppStblKw(stbl), nil, map[any]any{}, map[any]any{}}
}

// Allocate a collision-free C++20 local variable name, appending numeric suffixes when shadowing in-scope names.
func xarCppEnvAlloc(rawSym any, env any) (any, any) {
	raw := func() any { if symbolp(rawSym) { return alStr(rawSym) }; return "v_" }()
	kw := xarEnvKw(env)
	base := xarCppSanitizeIdent(raw, kw)
	rmap := xarEnvRmap(env)
	used := xarEnvUsed(env)
	needFresh := (alHas(used, base) || alHas(kw, alCat("int: ", base)))
	chosen := func() any { if alTruthy(needFresh) { return xarEnvFreshLoop(base, 2, used, kw) }; return base }()
	nrmap := alPut(rmap, raw, chosen)
	nused := alPut(used, chosen, true)
	return chosen, []any{nrmap, nused, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)}
}

// Allocate a fresh C++20 local variable name while keeping `_` intact as a discard marker.
func xarCppEnvAllocWild(rawSym any, env any) (any, any) {
	raw := func() any { if symbolp(rawSym) { return alStr(rawSym) }; return "_" }()
	if alEqual(raw, "_") {
		return "_", env
	} else {
		return xarCppEnvAlloc(rawSym, env)
	}
}

// Resolve a type or ADT variant name to its C++20 PascalCase identifier, qualifying cross-namespace inline modules with `::`.
func xarCppLookupPascal(raw any, env any, stbl any, kw any) any {
	cm := xarEnvCurmod(env)
	tmod, mem := xarResolveModSym(raw, true, env, stbl)
	if (!(tmod == nil)) {
		qlow := alCat(tmod, "/", stringDowncase(mem))
		hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", qlow)) }()
		mbase := xarCppFixHead(
			func() any { if (hit == nil) { return xarPascalLoop(mem, 0, alLen(mem), true, nil) }; return hit }(),
			kw,
		)
		if ((!(cm == nil)) && alEqual(cm, tmod)) {
			return mbase
		} else {
			return alCat(xarCppFmtModPath(tmod, kw), "::", mbase)
		}
	} else {
		n := alLen(raw)
		sl := func() any {
			if (alEqual(raw, "/") ||
				alEqual(raw, "fx/") ||
				alEqual(raw, "f64/") ||
				alEqual(raw, "/=") ||
				(bytesFindByte(raw, 0, 47) < 0)) {
				return -1
			} else {
				return xarLastSlashLoop(raw, 0, n, -1)
			}
		}()
		if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(raw, alSub(raw, 0, sl), kw))) {
			pfx := alSub(raw, 0, sl)
			mem_2 := alSub(raw, alWrap((sl + 1)), n)
			low := stringDowncase(raw)
			hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", low)) }()
			mbase := func() any { if (hit == nil) { return xarPascalLoop(mem_2, 0, alLen(mem_2), true, nil) }; return hit }()
			return alCat(xarCppFmtModPath(pfx, kw), "::", xarCppFixHead(mbase, kw))
		} else {
			low := stringDowncase(raw)
			hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", low)) }()
			base := func() any { if (hit == nil) { return xarPascalLoop(raw, 0, alLen(raw), true, nil) }; return hit }()
			return xarCppFixHead(base, kw)
		}
	}
}

// Resolve a symbol reference in C++20 by checking local bindings, inline namespaces (`mod::fn`), and injective mangling.
func xarCppEnvLookup(raw any, env any, stbl any) any {
	hit := alGet(xarEnvRmap(env), raw)
	if alTruthy(hit) {
		return hit
	} else {
		kw := xarEnvKw(env)
		cm := xarEnvCurmod(env)
		if ((bytesFindByte(raw, 0, 47) < 0) &&
			alTruthy(func() any {
				uq := xarEnvUnqual(env)
				return ((uq == nil) || (!(alHas(uq, stringDowncase(raw)))))
			}())) {
			return xarCppSanitizeIdent(raw, kw)
		} else {
			tmod, mem := xarResolveModSym(raw, nil, env, stbl)
			if (!(tmod == nil)) {
				mfn := xarCppSanitizeIdent(mem, kw)
				if ((!(cm == nil)) && alEqual(cm, tmod)) {
					return mfn
				} else {
					return alCat(xarCppFmtModPath(tmod, kw), "::", mfn)
				}
			} else {
				return xarCppSanitizeIdent(raw, kw)
			}
		}
	}
}

// Mark sanitized imported symbol names as used in the C++20 scope environment to prevent local shadowing collisions.
func xarCppAddUsedIdents(ks any, kw any, used any) any {
	if (ks == nil) {
		return used
	} else {
		return xarCppAddUsedIdents(alTail(ks), kw, alPut(used, xarCppSanitizeIdent(alHead(ks), kw), true))
	}
}

// Update C++20 scope aliases, unqualified imports, and reserved names from an `(import ...)` form.
func xarCppEnvApplyImport(env any, f any, stbl any) any {
	if (!(pairp(alTail(f)) && symbolp(alHead(alTail(f))))) {
		return env
	} else {
		tm := stringDowncase(alStr(alHead(alTail(f))))
		hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
		apfx := func() any { if alTruthy(hasAl) { return stringDowncase(alStr(alias)) }; return tm }()
		al0 := xarEnvAliases(env)
		al1 := alPut(func() any { if (al0 == nil) { return map[any]any{} }; return al0 }(), apfx, tm)
		uq0 := func() any {
			m := xarEnvUnqual(env)
			if (m == nil) {
				return map[any]any{}
			} else {
				return m
			}
		}()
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
		kw := xarEnvKw(env)
		u1 := xarCppAddUsedIdents(mapKeys(uq1), kw, xarEnvUsed(env))
		u2 := alPut(u1, xarCppSanitizeIdent(apfx, kw), true)
		return xarEnvWithMod(xarEnvWithUsed(env, u2), xarEnvCurmod(env), al1, uq1)
	}
}

// Pre-register top-level or module function names in the C++20 used-identifier set before rendering bodies.
func xarCppCollectTopDefs(forms any, kw any, curmod any, used any) any {
	if (forms == nil) {
		return used
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(xarProperListLen(f) >= 3) &&
			(((alEq(alHead(f), alSym("defun")) ||
						alEq(alHead(f), alSym("defun-local")) ||
						alEq(alHead(f), alSym("def")) ||
						alEq(alHead(f), alSym("def-"))) &&
					alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
				(alEq(alHead(f), alSym("defmacro")) && symbolp(alHead(alTail(f)))))) {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			return xarCppCollectTopDefs(rem, kw, curmod, alPut(used, xarCppFnNameFor(fraw, curmod, kw), true))
		} else {
			return xarCppCollectTopDefs(rem, kw, curmod, used)
		}
	}
}

// Populate the C++20 lexical rename map with top-level/module function and macro bindings.
func xarCppSeedDefNames(forms any, rmap any, kw any, curmod any) any {
	if (forms == nil) {
		return rmap
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(xarProperListLen(f) >= 3) &&
			(((alEq(alHead(f), alSym("def")) ||
						alEq(alHead(f), alSym("defun")) ||
						alEq(alHead(f), alSym("def-")) ||
						alEq(alHead(f), alSym("defun-local"))) &&
					alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
				(alEq(alHead(f), alSym("defmacro")) && symbolp(alHead(alTail(f)))))) {
			_fsym, raw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			return xarCppSeedDefNames(
				alTail(forms),
				alPut(rmap, raw, xarCppFnNameFor(raw, curmod, kw)),
				kw,
				curmod,
			)
		} else {
			return xarCppSeedDefNames(alTail(forms), rmap, kw, curmod)
		}
	}
}

// Seed a C++20 scope environment with top-level or namespace definition names and used-identifier reservations.
func xarCppEnvSeedTopDefs(forms any, env any) any {
	kw := xarEnvKw(env)
	cm := xarEnvCurmod(env)
	u1 := xarCppCollectTopDefs(forms, kw, cm, xarEnvUsed(env))
	rm := xarCppSeedDefNames(forms, xarEnvRmap(env), kw, cm)
	return []any{rm, u1, kw, cm, xarEnvAliases(env), xarEnvUnqual(env)}
}

// Pick a collision-free C++20 template parameter name, preferring `<Base>T` (e.g. `OkT`, `ErrT`) before numeric suffixes.
func xarCppTparamFresh(base any, taken any) any {
	candT := alCat(base, "T")
	if (!(alHas(taken, candT))) {
		return candT
	} else {
		return xarTparamFresh(base, 2, taken)
	}
}

// Insert a list of string names into a `taken` set map.
func xarCppAddStrSet(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		return xarCppAddStrSet(alTail(xs), alPut(m, alHead(xs), true))
	}
}

// Disambiguate C++20 template type parameters against prelude types, scope type declarations, and declaring struct/variant names.
func xarCppDisambigTparamsLoop(tps any, kw any, taken any, accVs any, tpmap any) (any, any) {
	if (tps == nil) {
		return reverse(accVs), tpmap
	} else {
		tp := alHead(tps)
		base := xarCppPascalIdent(tp, kw)
		chosen := func() any { if alHas(taken, base) { return xarCppTparamFresh(base, taken) }; return base }()
		ntaken := alPut(taken, chosen, true)
		ntpmap := func() any { if alHas(tpmap, tp) { return tpmap }; return alPut(tpmap, tp, chosen) }()
		return xarCppDisambigTparamsLoop(alTail(tps), kw, ntaken, alCons(chosen, accVs), ntpmap)
	}
}

// Convert C++20 generic header parameters into distinct `typename` names that never shadow declared structs, ADTs, or variants.
func xarCppDisambigTparams(tps any, kw any, env any, stbl any, extraNames any) (any, any) {
	vtps, _evs := xarPartitionTparams(tps)
	if (vtps == nil) {
		return nil, nil
	} else {
		cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
		topTs := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__cpp_decl_types_top") }()
		modTs := func() any { if ((stbl == nil) || (cm == nil)) { return nil }; return alGet(stbl, alCat("__cpp_decl_types_", cm)) }()
		t0 := func() any { if (topTs == nil) { return map[any]any{} }; return topTs }()
		t1 := func() any { if (modTs == nil) { return t0 }; return xarMergeMap(t0, modTs) }()
		t2 := xarCppAddStrSet([]any{"AlVal", "AlSym", "AlPid", "AlPair", "AlMap", "AlBox", "Std"}, t1)
		taken := xarCppAddStrSet(extraNames, t2)
		return xarCppDisambigTparamsLoop(vtps, kw, taken, nil, map[any]any{})
	}
}

// Translate a list of Alien type expressions into C++20 type strings while respecting template type parameters in scope.
func xarCppRenderTypeList(tys any, kw any, env any, stbl any, tpset any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		return xarCppRenderTypeList(
			alTail(tys),
			kw,
			env,
			stbl,
			tpset,
			alCons(xarCppRenderTypeTp(alHead(tys), kw, env, stbl, tpset), acc),
		)
	}
}

// Translate an Alien gradual type into idiomatic C++20 type syntax (`int64_t`, `double`, `std::vector`, `std::optional`, `AlBox`, etc.).
func xarCppRenderTypeTp(ty0 any, kw any, env any, stbl any, tpset any) any {
	ty := xarCanonOrNilTy(ty0)
	effTp := xarEffTpset(tpset, stbl)
	boxSet := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__cpp_box_types") }()
	if symbolp(ty) {
		isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		rawSym := func() any { if alTruthy(isb) { return alSub(alStr(ty), 1, alLen(alStr(ty))) }; return alStr(ty) }()
		if ((!(effTp == nil)) && alHas(effTp, nm)) {
			hit := alGet(effTp, nm)
			if stringp(hit) {
				return hit
			} else {
				return xarCppPascalIdent(nm, kw)
			}
		} else if (alEqual(nm, "i64") || alEqual(nm, "int") || alEqual(nm, "fixnum")) {
			return "int64_t"
		} else if alEqual(nm, "i32") {
			return "int32_t"
		} else if alEqual(nm, "u32") {
			return "uint32_t"
		} else if alEqual(nm, "u64") {
			return "uint64_t"
		} else if alEqual(nm, "u8") {
			return "uint8_t"
		} else if alTruthy(xarStrEq2(nm, "f64", "float")) {
			return "double"
		} else if alEqual(nm, "f32") {
			return "float"
		} else if alTruthy(xarStrEq2(nm, "bool", "boolean")) {
			return "bool"
		} else if (alEqual(nm, "str") || alEqual(nm, "string") || alEqual(nm, "slice")) {
			return "std::string"
		} else if alTruthy(xarStrEq2(nm, "sym", "symbol")) {
			return "AlSym"
		} else if alEqual(nm, "f64-vec") {
			return "std::vector<double>"
		} else if alEqual(nm, "i64-vec") {
			return "std::vector<int64_t>"
		} else if alEqual(nm, "f32-vec") {
			return "std::vector<float>"
		} else if alEqual(nm, "i32-vec") {
			return "std::vector<int32_t>"
		} else if alEqual(nm, "u8-vec") {
			return "std::vector<uint8_t>"
		} else if alEqual(nm, "pid") {
			return "AlPid<>"
		} else if (alEqual(nm, "any") || alEqual(nm, "val") || alEqual(nm, "t")) {
			return "AlVal"
		} else if (alEqual(nm, "list") || alEqual(nm, "vec") || alEqual(nm, "vector") || alEqual(nm, "pvec")) {
			return "std::vector<AlVal>"
		} else if alEqual(nm, "map") {
			return "AlMap"
		} else if alEqual(nm, "pair") {
			return "AlPair"
		} else if alEqual(nm, "tuple") {
			return "std::vector<AlVal>"
		} else if alEqual(nm, "future") {
			return "AlVal"
		} else {
			res := xarCppLookupPascal(rawSym, env, stbl, kw)
			if ((!(boxSet == nil)) && alHas(boxSet, nm)) {
				return alCat("AlBox<", res, ">")
			} else {
				return res
			}
		}
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := xarStripEffTypeArgs(alTail(ty), hn, stbl, xarEnvToModCtx(env))
		stblNobox := func() any { if (boxSet == nil) { return stbl }; return alPut(stbl, "__cpp_box_types", nil) }()
		if alEqual(hn, "?") {
			inner := func() any { if pairp(args) { return xarCppRenderTypeTp(alHead(args), kw, env, stbl, tpset) }; return "AlVal" }()
			return alCat("std::optional<", inner, ">")
		} else if alEqual(hn, "tuple") {
			ts := xarCppRenderTypeList(args, kw, env, stbl, tpset, nil)
			if (ts == nil) {
				return "std::vector<AlVal>"
			} else {
				return alCat("std::tuple<", stringJoin(ts, ", "), ">")
			}
		} else if alEqual(hn, "future") {
			return "AlVal"
		} else if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			elem := func() any { if pairp(args) { return xarCppRenderTypeTp(alHead(args), kw, env, stblNobox, tpset) }; return "AlVal" }()
			vlen := func() any { if alEqual(hn, "list") { return -1 }; return xarVecTailLen(args) }()
			if (vlen < 0) {
				return alCat("std::vector<", elem, ">")
			} else {
				return alCat("std::vector<", elem, ">", xarLenCmt(vlen))
			}
		} else if alTruthy(xarPrimVecHeadP(hn)) {
			vlen := xarPrimVecLen(args)
			if (vlen < 0) {
				return xarCppRenderTypeTp(alHead(ty), kw, env, stbl, tpset)
			} else {
				return alCat("std::vector<", xarCppPrimVecElem(hn), ">", xarLenCmt(vlen))
			}
		} else if alEqual(hn, "map") {
			kt := func() any { if pairp(args) { return xarCppRenderTypeTp(alHead(args), kw, env, stblNobox, tpset) }; return "AlVal" }()
			vt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarCppRenderTypeTp(alHead(alTail(args)), kw, env, stblNobox, tpset) }; return "AlVal" }()
			return alCat("std::unordered_map<", kt, ", ", vt, ">")
		} else if alEqual(hn, "pair") {
			at := func() any { if pairp(args) { return xarCppRenderTypeTp(alHead(args), kw, env, stbl, tpset) }; return "AlVal" }()
			bt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarCppRenderTypeTp(alHead(alTail(args)), kw, env, stbl, tpset) }; return "AlVal" }()
			return alCat("std::pair<", at, ", ", bt, ">")
		} else if alEqual(hn, "values") {
			ts := xarCppRenderTypeList(args, kw, env, stbl, tpset, nil)
			if (ts == nil) {
				return "AlVal"
			} else if (alTail(ts) == nil) {
				return alHead(ts)
			} else {
				return alCat("std::tuple<", stringJoin(ts, ", "), ">")
			}
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			ps := func() any { if (pairp(args) && alTruthy(xarProperListP(alHead(args)))) { return xarCppRenderTypeList(alHead(args), kw, env, stblNobox, tpset, nil) }; return nil }()
			rt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarCppRenderRetTypeTp(alHead(alTail(args)), kw, env, stblNobox, tpset) }; return "AlVal" }()
			return alCat("std::function<", rt, "(", stringJoin(ps, ", "), ")>")
		} else if alEqual(hn, "struct") {
			if (pairp(args) && (alTail(args) == nil)) {
				return xarCppRenderTypeTp(alHead(args), kw, env, stbl, tpset)
			} else {
				return "AlVal"
			}
		} else if alEqual(hn, "or") {
			ts := xarDedupStrs(
				xarStripBlkCmtsList(
					xarCppRenderTypeList(xarFlattenOrArgs(args), kw, env, stbl, tpset, nil),
					nil,
				),
			)
			if (ts == nil) {
				return "AlVal"
			} else if (alTail(ts) == nil) {
				return alHead(ts)
			} else {
				return alCat("AlVal /* ", stringJoin(ts, " | "), " */")
			}
		} else if alEqual(hn, "pid") {
			if pairp(args) {
				return alCat("AlPid<", xarCppRenderTypeTp(alHead(args), kw, env, stbl, tpset), ">")
			} else {
				return "AlPid<>"
			}
		} else {
			cname := xarCppLookupPascal(alStr(alHead(ty)), env, stbl, kw)
			ts := xarCppRenderTypeList(args, kw, env, stblNobox, effTp, nil)
			res := func() any { if (ts == nil) { return cname }; return alCat(cname, "<", stringJoin(ts, ", "), ">") }()
			if ((!(boxSet == nil)) && alHas(boxSet, hn)) {
				return alCat("AlBox<", res, ">")
			} else {
				return res
			}
		}
	} else {
		return "AlVal"
	}
}

// Translate an Alien type expression into C++20 syntax without active generic type parameters.
func xarCppRenderType(ty any, kw any, env any, stbl any) any {
	return xarCppRenderTypeTp(ty, kw, env, stbl, nil)
}

// Format a C++20 function return type, mapping `(values ...)` annotations to `std::tuple<...>`.
func xarCppRenderRetTypeTp(ty any, kw any, env any, stbl any, tpset any) any {
	return xarCppRenderTypeTp(ty, kw, env, stbl, tpset)
}

// Format a C++20 function return type without active generic type parameters.
func xarCppRenderRetType(ty any, kw any, env any, stbl any) any {
	return xarCppRenderRetTypeTp(ty, kw, env, stbl, nil)
}

// Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2.
func xarCppMultiRetTyP(ty any) any {
	return (pairp(ty) &&
		symbolp(alHead(ty)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "values") &&
		(xarProperListLen(alTail(ty)) >= 2))
}

// Build a concrete `std::tuple<AlVal, ...>` return type of arity `n` so inferred multi-return functions never emit deduced `auto` prototypes.
func xarCppTupleAlvalLoop(n any, acc any) any {
	if (n <= 0) {
		return alCat("std::tuple<", stringJoin(acc, ", "), ">")
	} else {
		return xarCppTupleAlvalLoop(alWrap((n - 1)), alCons("AlVal", acc))
	}
}

// C++ name of a trait concept, honoring the declaration's own casing.
func xarCppTraitName(traw string, stbl any, kw any) string {
	return xarPascalIdent(alMapGetOr(stbl, alCat("__trait_pascal_", stringDowncase(traw)), traw), kw)
}

// Per-method parameter name of a concept requirement (`m2_y`), so two methods declaring the same
// parameter name with different types never collapse into one unsatisfiable requirement.
func xarCppConceptPname(mraw string, pname string, kw any) string {
	return xarCppSanitizeIdent(alCat(stringDowncase(mraw), "-", pname), kw)
}

// Collect the `Type name` parameters one trait method contributes to a concept's `requires` clause.
func xarCppConceptParamsOne(params any, mraw string, env any, stbl any, kw any, tpset any, acc any) any {
	if (!pairp(params)) {
		return acc
	} else {
		psym, hasTy, ty := xarSplitTypedItem(alHead(params))
		return xarCppConceptParamsOne(
			alTail(params),
			mraw,
			env,
			stbl,
			kw,
			tpset,
			alCons(alCat(func() any { if alTruthy(hasTy) { return xarCppRenderTypeTp(ty, kw, env, stbl, tpset) }; return "AlVal" }(), " ", xarCppConceptPname(mraw, alStr(psym), kw)), acc),
		)
	}
}

// Walk every trait method, gathering the `requires` parameter list of the generated concept.
func xarCppConceptParams(ms any, env any, stbl any, kw any, tpset any, seen any, acc any) any {
	if (ms == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		mraw, params, _hr, _rt := xarTraitMethodParts(alHead(ms))
		return xarCppConceptParams(
			alTail(ms),
			env,
			stbl,
			kw,
			tpset,
			seen,
			xarCppConceptParamsOne(params, mraw, env, stbl, kw, tpset, acc),
		)
	}
}

// Alien name a C++ impl method is rendered under: its own name, which the overload set keys on, or
// a trait-qualified name when an ordinary top-level function already owns that name.
func xarCppMethodRaw(tlow string, mraw string, stbl any) string {
	mlow := stringDowncase(mraw)
	if alTruthy(xarTraitOwnsMethodP(tlow, mlow, stbl)) {
		return mraw
	} else {
		return alCat(tlow, "-", mlow)
	}
}

// Render one C++20 impl member's comment-stripped parameter-type list so overloads whose C++ types
// collapse (zero-arg methods or different-length `std::vector<T>` impls) can be detected.
func xarCppMemberPtysLoop(params any, kw any, env any, stbl any, acc XarStrlist) string {
	if (!pairp(params)) {
		return stringJoin(reverse(acc), ",")
	} else {
		_ps, hasTy, ty := xarSplitTypedItem(alHead(params))
		ts := func() any { if alTruthy(hasTy) { return xarStripBlkCmts(xarCppRenderType(ty, kw, env, stbl)) }; return "auto" }()
		return xarCppMemberPtysLoop(alTail(params), kw, env, stbl, alCons(ts, acc))
	}
}

// Canonical C++ overload signature key of an impl member (`name(T1,T2)` with `/* len=N */` stripped).
func xarCppMemberSigKey(d any, tlow string, env any, stbl any) string {
	base := xarCppMethodRaw(tlow, xarImplMemberName(d), stbl)
	kw := xarEnvKw(env)
	params, _hr, _rt := xarDefSigParts(d)
	return alCat(stringDowncase(base), "(", xarCppMemberPtysLoop(params, kw, env, stbl, nil), ")")
}

// Check whether any member of one impl shares the given C++ overload signature key.
func xarCppImplHasSigP(ds any, sig string, tlow string, env any, stbl any) bool {
	if (ds == nil) {
		return nil
	} else if alEqual(xarCppMemberSigKey(alHead(ds), tlow, env, stbl), sig) {
		return true
	} else {
		return xarCppImplHasSigP(alTail(ds), sig, tlow, env, stbl)
	}
}

// True when an earlier impl of trait `tlow` (before `target`) already defines an overload with the
// same C++ parameter signature `sig`.
func xarCppEarlierHasSigP(impls any, target any, sig string, tlow string, env any, stbl any) bool {
	if (impls == nil) {
		return nil
	} else if alEqual(alHead(impls), target) {
		return nil
	} else if alTruthy(xarCppImplHasSigP(xarImplMembers(alHead(impls)), sig, tlow, env, stbl)) {
		return true
	} else {
		return xarCppEarlierHasSigP(alTail(impls), target, sig, tlow, env, stbl)
	}
}

// Test whether a C++20 parameter-type list contains at least one plain `bool` parameter.
func xarCppHasBoolPtyP(ptypes any) bool {
	if (!pairp(ptypes)) {
		return nil
	} else if alEqual(xarStripBlkCmts(alHead(ptypes)), "bool") {
		return true
	} else {
		return xarCppHasBoolPtyP(alTail(ptypes))
	}
}

// True when a `bool` impl member should render its body under a per-impl helper and expose a
// C++20 `std::same_as<bool> || std::same_as<std::nullptr_t>` forwarding template on the trait
// method name, so string literals (`const char*`) bind to `std::string` instead of `bool` and
// `nullptr` (`nil`) binds to `bool` instead of `std::string(nullptr)`.
func xarCppBoolWrapP(f any, d any, tlow string, env any, stbl any) bool {
	_traw, ty := xarImplHdr(f)
	if (!(alEqual(xarTyHeadLabel(ty), "bool"))) {
		return nil
	} else {
		sig := xarCppMemberSigKey(d, tlow, env, stbl)
		collides := xarCppEarlierHasSigP(xarTraitImpls(tlow, stbl), f, sig, tlow, env, stbl)
		if alTruthy(collides) {
			return nil
		} else {
			params := alHead(alTail(alTail(d)))
			if (!((params == nil) || pairp(params))) {
				return nil
			} else {
				_pns, ptypes, hasRest, _pr, _up, _e1 := xarCppBindParams(params, nil, env, stbl)
				return alAnd((!alTruthy(hasRest)), func() any { return xarCppHasBoolPtyP(ptypes) })
			}
		}
	}
}

// Assemble template parameters, `requires` clauses, wrapper parameters, and forwarding arguments
// for a C++20 constrained `bool` trait overload.
func xarCppBoolWrapParts(pnames any, ptypes any, idx int64, accTp any, accReq any, accP any, accArg any) (any, any, any, any) {
	if ((!pairp(pnames)) || (!pairp(ptypes))) {
		return reverse(accTp), reverse(accReq), reverse(accP), reverse(accArg)
	} else {
		pn := alHead(pnames)
		pt := alHead(ptypes)
		isBool := alEqual(xarStripBlkCmts(pt), "bool")
		if alTruthy(isBool) {
			tv := alCat("XarB", alStr(idx))
			return xarCppBoolWrapParts(
				alTail(pnames),
				alTail(ptypes),
				alWrap((idx + 1)),
				alCons(alCat("typename ", tv), accTp),
				alCons(alCat("(std::same_as<std::decay_t<", tv, ">, bool> || std::same_as<std::decay_t<", tv, ">, std::nullptr_t>)"), accReq),
				alCons(alCat(tv, " ", pn), accP),
				alCons(alCat("static_cast<bool>(", pn, ")"), accArg),
			)
		} else {
			return xarCppBoolWrapParts(
				alTail(pnames),
				alTail(ptypes),
				alWrap((idx + 1)),
				accTp,
				accReq,
				alCons(alCat(pt, " ", pn), accP),
				alCons(alCat("std::move(", pn, ")"), accArg),
			)
		}
	}
}

// Emit the constrained inline forwarding template overload of one `bool` impl member so `const char*`
// never beats `std::string` via pointer-to-bool conversion and `nullptr` dispatches to `bool`.
func xarCppBoolWrapDecl(f any, d any, tlow string, env any, stbl any) string {
	traw, ty := xarImplHdr(f)
	kw := xarEnvKw(env)
	cm := xarEnvCurmod(env)
	mraw := xarImplMemberName(d)
	ovName := xarCppFnNameFor(xarCppMethodRaw(tlow, mraw, stbl), cm, kw)
	helperName := xarCppFnNameFor(alCat(xarImplBaseRaw(traw, ty), "-", stringDowncase(mraw)), cm, kw)
	params := alHead(alTail(alTail(d)))
	rest := alTail(alTail(alTail(d)))
	modCtx := xarEnvToModCtx(env)
	hasRet, rawRet, _hc, _cs, _rq, _en, _dc, body := xarSplitDefunPartsEv(rest, nil)
	retTyExpr, _hrp, _rpred := func() any { if alTruthy(hasRet) { return xarSplitRetRefinementTp(rawRet, stbl, nil, modCtx) }; return alValues(nil, nil, nil) }()
	pnames, ptypes, _hasRest, _pr, _up, env1 := xarCppBindParams(params, nil, env, stbl)
	inferredMv := func() any { if alTruthy(hasRet) { return 0 }; return xarCppBodyValuesArity(body) }()
	retAnn := func() any {
		if alTruthy(hasRet) {
			return xarCppRenderRetTypeTp(retTyExpr, kw, env1, stbl, nil)
		} else if (inferredMv >= 2) {
			return xarCppTupleAlvalLoop(inferredMv, nil)
		} else {
			return "AlVal"
		}
	}()
	tps, reqs, wps, wargs := xarCppBoolWrapParts(pnames, ptypes, 0, nil, nil, nil, nil)
	return alCat("template <", stringJoin(tps, ", "), ">\n", "requires (", stringJoin(reqs, " && "), ")\n", "[[nodiscard]] inline ", retAnn, " ", ovName, "(", stringJoin(wps, ", "), ") {\n", "  return ", helperName, "(", stringJoin(wargs, ", "), ");\n", "}\n")
}

// Rename one C++20 impl member when its trait does not own the bare method name, when an earlier
// impl already claims the exact same C++ overload signature, or when a `bool` impl member is
// fronted by a constrained forwarding template.
func xarCppImplMemberFor(f any, d any, tlow string, env any, stbl any) any {
	mraw := xarImplMemberName(d)
	sig := xarCppMemberSigKey(d, tlow, env, stbl)
	collides := xarCppEarlierHasSigP(xarTraitImpls(tlow, stbl), f, sig, tlow, env, stbl)
	if (alTruthy(collides) || alTruthy(xarCppBoolWrapP(f, d, tlow, env, stbl))) {
		traw, ty := xarImplHdr(f)
		return xarImplMemberRename(xarImplBaseRaw(traw, ty), d)
	} else if alTruthy(xarTraitOwnsMethodP(tlow, stringDowncase(mraw), stbl)) {
		return d
	} else {
		return alCons(alHead(d), alCons(alSym(xarCppMethodRaw(tlow, mraw, stbl)), alTail(alTail(d))))
	}
}

// Rename every member of an impl that needs a trait-qualified or collision-disambiguated C++ name.
func xarCppImplMembersNamed(f any, tlow string, env any, stbl any) any {
	return xarMapList(
		xarImplMembers(f),
		func(d any) any {
			return xarCppImplMemberFor(f, d, tlow, env, stbl)
		},
	)
}

// Emit one `{ m(x, y) } -> std::convertible_to<R>;` requirement per trait method.
func xarCppConceptReqs(ms any, tlow string, env any, stbl any, kw any, tpset any, acc XarStrlist) string {
	if (ms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		mraw, params, hasRet, ret := xarTraitMethodParts(alHead(ms))
		call := alCat(xarCppFnNameFor(xarCppMethodRaw(tlow, mraw, stbl), xarEnvCurmod(env), kw), "(", xarCppConceptArgs(params, mraw, kw, nil), ")")
		return xarCppConceptReqs(
			alTail(ms),
			tlow,
			env,
			stbl,
			kw,
			tpset,
			alCons(func() any { if alTruthy(hasRet) { return alCat("  { ", call, " } -> std::convertible_to<", xarCppRenderRetTypeTp(ret, kw, env, stbl, tpset), ">;\n") }; return alCat("  { ", call, " };\n") }(), acc),
		)
	}
}

// Argument names of one trait method, as the concept's requirement spells them.
func xarCppConceptArgs(params any, mraw string, kw any, acc XarStrlist) string {
	if (!pairp(params)) {
		return stringJoin(reverse(acc), ", ")
	} else {
		psym, _ht, _ty := xarSplitTypedItem(alHead(params))
		return xarCppConceptArgs(
			alTail(params),
			mraw,
			kw,
			alCons(xarCppConceptPname(mraw, alStr(psym), kw), acc),
		)
	}
}

// Emit prototypes (and constrained `bool` forwarding templates) for every member of one impl.
func xarCppImplProtosFor(f any, ds any, tlow string, env any, stbl any, acc XarStrlist) string {
	if (ds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		d := alHead(ds)
		named := xarCppImplMemberFor(f, d, tlow, env, stbl)
		proto := xarCppRenderDefunProto(named, "pub", env, stbl)
		wrap := func() any { if alTruthy(xarCppBoolWrapP(f, d, tlow, env, stbl)) { return xarCppBoolWrapDecl(f, d, tlow, env, stbl) }; return "" }()
		return xarCppImplProtosFor(f, alTail(ds), tlow, env, stbl, alCons(alCat(proto, wrap), acc))
	}
}

// Emit constrained `bool` forwarding templates for an orphan impl whose trait was not declared here.
func xarCppImplBoolWraps(f any, ds any, tlow string, env any, stbl any, acc XarStrlist) string {
	if (ds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		d := alHead(ds)
		wrap := func() any { if alTruthy(xarCppBoolWrapP(f, d, tlow, env, stbl)) { return alCat(xarCppBoolWrapDecl(f, d, tlow, env, stbl), "\n") }; return "" }()
		return xarCppImplBoolWraps(
			f,
			alTail(ds),
			tlow,
			env,
			stbl,
			func() any { if (alLen(wrap) == 0) { return acc }; return alCons(wrap, acc) }(),
		)
	}
}

// Hoist the prototypes of every impl method of a trait above its concept, so unqualified lookup in
// the concept and in later constrained templates finds the whole overload set.
func xarCppTraitImplProtos(impls any, tlow string, env any, stbl any, acc XarStrlist) string {
	if (impls == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarCppTraitImplProtos(
			alTail(impls),
			tlow,
			env,
			stbl,
			alCons(xarCppImplProtosFor(alHead(impls), xarImplMembers(alHead(impls)), tlow, env, stbl, nil), acc),
		)
	}
}

// Prototypes of one impl's members.
func xarCppImplProtos(ds any, env any, stbl any, acc XarStrlist) string {
	if (ds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarCppImplProtos(
			alTail(ds),
			env,
			stbl,
			alCons(xarCppRenderDefunProto(alHead(ds), "pub", env, stbl), acc),
		)
	}
}

// Render a Wave-T9C trait as a C++20 concept: the impls provide plain overloads, so the concept
// states exactly the call expressions a conforming type must support.
func xarCppRenderTraitEnv(f any, env any, stbl any) any {
	traw, tyvar := xarTraitHdr(f)
	kw := xarEnvKw(env)
	tlow := stringDowncase(traw)
	cname := xarCppTraitName(traw, stbl, kw)
	tvlow := func() any { if alEqual(tyvar, "") { return "a" }; return tyvar }()
	tv := xarPascalIdent(tvlow, kw)
	tpset := alPut(map[any]any{}, tvlow, tv)
	stblTp := xarStblWithTpset(stbl, tpset)
	ms := xarTraitMethods(f)
	protos := xarCppTraitImplProtos(xarTraitImpls(tlow, stbl), tlow, env, stbl, nil)
	ps := xarCppConceptParams(ms, env, stblTp, kw, tpset, map[any]any{}, nil)
	reqs := xarCppConceptReqs(ms, tlow, env, stblTp, kw, tpset, nil)
	return alCat(func() any { if (alLen(protos) == 0) { return "" }; return alCat(protos, "\n") }(), "// ", xarCppSanitizeComment(xarTraitNote(cname), nil), "\n", "template <typename ", tv, ">\n", func() any { if (alLen(reqs) == 0) { return alCat("concept ", cname, " = true;\n\n") }; return alCat("concept ", cname, " = requires", func() any { if (alLen(ps) == 0) { return "" }; return alCat("(", ps, ")") }(), " {\n", reqs, "};\n\n") }())
}

// Render a Wave-T9C impl in C++20: each member becomes a plain overload of the trait method, which
// is exactly the zero-overhead static dispatch the concept checks for.
func xarCppRenderImplEnv(f any, env any, stbl any) any {
	traw, ty := xarImplHdr(f)
	kw := xarEnvKw(env)
	tlow := stringDowncase(traw)
	cname := xarCppTraitName(traw, stbl, kw)
	wraps := func() any { if (xarTraitFormOf(tlow, stbl) == nil) { return xarCppImplBoolWraps(f, xarImplMembers(f), tlow, env, stbl, nil) }; return "" }()
	return alCat("// ", xarCppSanitizeComment(alCat("Alien impl (", cname, " ", xarTyExprLabel(ty), ")"), nil), "\n", xarCppRenderImplDefs(xarCppImplMembersNamed(f, tlow, env, stbl), env, stbl, nil), wraps)
}

// Render the member definitions of a C++20 impl as overloads of the trait method name.
func xarCppRenderImplDefs(ds any, env any, stbl any, acc XarStrlist) string {
	if (ds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarCppRenderImplDefs(
			alTail(ds),
			env,
			stbl,
			alCons(xarCppRenderDefunEnv(alHead(ds), "pub", env, stbl), acc),
		)
	}
}

// Format C++20 template header `template <typename A, typename B>\n` (or with `= AlVal` defaults on class/alias templates).
func xarCppFmtTparamsDeclOpts(tvars any, withDefaults any, acc any) any {
	if (tvars == nil) {
		if (acc == nil) {
			return ""
		} else {
			return alCat("template <", stringJoin(reverse(acc), ", "), ">\n")
		}
	} else {
		entry := func() any { if alTruthy(withDefaults) { return alCat("typename ", alHead(tvars), " = AlVal") }; return alCat("typename ", alHead(tvars)) }()
		return xarCppFmtTparamsDeclOpts(alTail(tvars), withDefaults, alCons(entry, acc))
	}
}

// Format C++20 template header `template <typename A, typename B>\n` without default template arguments.
func xarCppFmtTparamsDecl(tvars any, acc any) any {
	return xarCppFmtTparamsDeclOpts(tvars, nil, acc)
}

// Format one constrained C++20 template parameter: the terse `Ord A` form for a single constraint,
// plain `typename A` when several constraints move to the trailing `requires` clause.
func xarCppTparamEntry(tv any, cs any, stbl any, kw any, withDefaults any, multi any) string {
	head := func() any { if (alTruthy(multi) || (cs == nil)) { return alCat("typename ", tv) }; return alCat(xarCppTraitName(alHead(cs), stbl, kw), " ", tv) }()
	if alTruthy(withDefaults) {
		return alCat(head, " = AlVal")
	} else {
		return head
	}
}

// Build the trailing `requires (Ord<A> && Eq<A>)` clause for parameters carrying several constraints.
func xarCppRequiresTerms(tvars any, bounds any, stbl any, kw any, acc XarStrlist) XarStrlist {
	if (tvars == nil) {
		return reverse(acc)
	} else {
		cs := func() any { if (bounds == nil) { return nil }; return alHead(bounds) }()
		return xarCppRequiresTerms(
			alTail(tvars),
			func() any { if (bounds == nil) { return nil }; return alTail(bounds) }(),
			stbl,
			kw,
			xarRevAppend(
				xarMapList(
					cs,
					func(c any) any {
						return alCat(xarCppTraitName(c, stbl, kw), "<", alHead(tvars), ">")
					},
				),
				acc,
			),
		)
	}
}

// Format the C++20 template header of a Wave-T9C constrained declaration, keeping declaration and
// definition textually identical so the two agree on their constraints.
func xarCppTparamsDeclB(tvars any, bounds any, stbl any, kw any, withDefaults any, acc XarStrlist) string {
	multi := xarMultiBoundP(bounds)
	if (tvars == nil) {
		return ""
	} else {
		return alCat("template <", stringJoin(xarCppTparamEntries(tvars, bounds, stbl, kw, withDefaults, multi, nil), ", "), ">\n", func() any { if alTruthy(multi) { return alCat("requires (", stringJoin(xarCppRequiresTerms(tvars, bounds, stbl, kw, nil), " && "), ")\n") }; return "" }())
	}
}

// Format every constrained template parameter of a declaration in order.
func xarCppTparamEntries(tvars any, bounds any, stbl any, kw any, withDefaults any, multi any, acc XarStrlist) XarStrlist {
	if (tvars == nil) {
		return reverse(acc)
	} else {
		return xarCppTparamEntries(
			alTail(tvars),
			func() any { if (bounds == nil) { return nil }; return alTail(bounds) }(),
			stbl,
			kw,
			withDefaults,
			multi,
			alCons(xarCppTparamEntry(
				alHead(tvars),
				func() any { if (bounds == nil) { return nil }; return alHead(bounds) }(),
				stbl,
				kw,
				withDefaults,
				multi,
			), acc),
		)
	}
}

// Format C++20 template argument list `<A, B>` when type params are non-empty.
func xarCppFmtTparamsUse(tvars any) any {
	if (tvars == nil) {
		return ""
	} else {
		return alCat("<", stringJoin(tvars, ", "), ">")
	}
}

// Follow prescanned C++20 `type` alias expansions up to 8 hops so `OptScore`/`StrList`/`ScoreCard` resolve to `std::optional`/`std::vector`/`std::tuple`.
func xarCppResolveAliasLoop(ty any, cm any, aliases any, depth any) any {
	if ((!stringp(ty)) || (aliases == nil) || (depth <= 0)) {
		return ty
	} else {
		q := func() any { if (cm == nil) { return nil }; return alGet(aliases, alCat(cm, "::", ty)) }()
		hit := func() any { if stringp(q) { return q }; return alGet(aliases, ty) }()
		if (stringp(hit) && (!(alEqual(hit, ty)))) {
			return xarCppResolveAliasLoop(hit, cm, aliases, alWrap((depth - 1)))
		} else {
			return ty
		}
	}
}

// Resolve a rendered C++20 type string through any prescanned `type` aliases in scope.
func xarCppResolveAlias(ty any, env any, stbl any) any {
	if ((!stringp(ty)) || (stbl == nil)) {
		return ty
	} else {
		aliases := alGet(stbl, "__cpp_aliases")
		cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
		if (aliases == nil) {
			return ty
		} else {
			return xarCppResolveAliasLoop(ty, cm, aliases, 8)
		}
	}
}

// Split top-level comma-separated template arguments inside `<...>` respecting nested angle brackets.
func xarCppSplitTargsLoop(s any, i any, n any, start any, depth any, acc any) any {
	if (i >= n) {
		part := xarCppTrimSpaces(alSub(s, start, n))
		return reverse(func() any { if (alLen(part) > 0) { return alCons(part, acc) }; return acc }())
	} else {
		c := alAt(s, i)
		if (c == 60) {
			return xarCppSplitTargsLoop(s, alWrap((i + 1)), n, start, alWrap((depth + 1)), acc)
		} else if (c == 62) {
			return xarCppSplitTargsLoop(
				s,
				alWrap((i + 1)),
				n,
				start,
				func() any { if (depth > 0) { return alWrap((depth - 1)) }; return 0 }(),
				acc,
			)
		} else if ((c == 44) && (depth == 0)) {
			part := xarCppTrimSpaces(alSub(s, start, i))
			return xarCppSplitTargsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), 0, alCons(part, acc))
		} else {
			return xarCppSplitTargsLoop(s, alWrap((i + 1)), n, start, depth, acc)
		}
	}
}

// Strip leading and trailing ASCII spaces from a template argument slice.
func xarCppTrimSpacesL(s any, i any, n any) any {
	if ((i < n) && (alAt(s, i) == 32)) {
		return xarCppTrimSpacesL(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Strip trailing ASCII spaces from a template argument slice.
func xarCppTrimSpacesR(s any, i any, lo any) any {
	if ((i > lo) && (alAt(s, alWrap((i - 1))) == 32)) {
		return xarCppTrimSpacesR(s, alWrap((i - 1)), lo)
	} else {
		return i
	}
}

// Trim ASCII spaces around a C++20 type argument string.
func xarCppTrimSpaces(s any) any {
	n := alLen(s)
	lo := xarCppTrimSpacesL(s, 0, n)
	hi := xarCppTrimSpacesR(s, n, lo)
	if ((lo == 0) && (hi == n)) {
		return s
	} else {
		return alSub(s, lo, hi)
	}
}

// Extract the list of top-level template argument strings from `"<T1, T2>"`.
func xarCppSplitTargs(targsStr any) any {
	n := alLen(targsStr)
	if ((n >= 2) && (alAt(targsStr, 0) == 60) && (alAt(targsStr, alWrap((n - 1))) == 62)) {
		return xarCppSplitTargsLoop(targsStr, 1, alWrap((n - 1)), 1, 0, nil)
	} else {
		return nil
	}
}

// Extract element type strings from a `std::tuple<T1, T2, ...>` string, or `nil` if not a tuple.
func xarCppTupleElemTys(tyRes any) any {
	if (stringp(tyRes) && (alLen(tyRes) > 12) && alTruthy(stringEqAt(tyRes, 0, "std::tuple<"))) {
		return xarCppSplitTargs(alSub(tyRes, 10, alLen(tyRes)))
	} else {
		return nil
	}
}

// Return true when `stbl` indicates we are currently emitting inside a function or lambda body (so local captures are legal).
func xarCppInFnP(stbl any) any {
	return ((!(stbl == nil)) && (!(alGet(stbl, "__cpp_in_fn") == nil)))
}

// Return `"[&]"` inside a function/lambda body and `"[]"` at namespace scope (C++20 forbids capture-defaults on non-local lambdas).
func xarCppCapRef(stbl any) any {
	if alTruthy(xarCppInFnP(stbl)) {
		return "[&]"
	} else {
		return "[]"
	}
}

// Return `"[=]"` inside a function/lambda body and `"[]"` at namespace scope for escaping closures and futures.
func xarCppCapVal(stbl any) any {
	if alTruthy(xarCppInFnP(stbl)) {
		return "[=]"
	} else {
		return "[]"
	}
}

// Return `stbl` marked with `__cpp_in_fn = t` for rendering inside a function or lambda body.
func xarCppStblInFn(stbl any) any {
	return alPut(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__cpp_in_fn", true)
}

// Test whether raw symbol string `s` is a self-evaluating Alien keyword symbol (`:code`, `:ok`, etc.).
func xarCppKeywordSymP(s any) any {
	return (stringp(s) && (alLen(s) >= 2) && (alAt(s, 0) == 58))
}

// Render an integer literal for C++20 as exact `int64_t{...}` (never 32-bit `int`), wrapping values outside 64-bit range in `al_big_int("...")`.
func xarCppIntLit(q any) any {
	if ((q > 9223372036854775807) || (q < -9223372036854775808)) {
		return alCat("al_big_int(\"", alStr(q), "\")")
	} else if (q == -9223372036854775808) {
		return "int64_t{-9223372036854775807LL-1}"
	} else if ((q > 2147483647) || (q < -2147483648)) {
		return alCat("int64_t{", alStr(q), "LL}")
	} else {
		return alCat("int64_t{", alStr(q), "}")
	}
}

// Render an f64 literal for C++20, mapping NaN and +/-Inf to `al_nan()` and `al_inf(...)`.
func xarCppF64Lit(x any) any {
	t0 := alStr(x)
	if (!(x == x)) {
		return "al_nan()"
	} else if alEqual(t0, "inf") {
		return "al_inf(1.0)"
	} else if alEqual(t0, "-inf") {
		return "al_inf(-1.0)"
	} else {
		return t0
	}
}

// Fold reversed element expressions into nested `al_cons(...)` calls to preserve dotted list tails in C++20.
func xarCppFoldCons(ritems any, tailStr any) any {
	if (ritems == nil) {
		return tailStr
	} else {
		return xarCppFoldCons(alTail(ritems), alCat("al_cons(", alHead(ritems), ", ", tailStr, ")"))
	}
}

// Render a quoted list as a readable C++20 `sexp(...)` AST builder expression, or `al_cons` for dotted tails.
func xarCppRenderQuoteList(xs any, acc any) any {
	if (xs == nil) {
		return xarFmtDelim("sexp(", ")", reverse(acc), "  ", nil, 88)
	} else if (pairp(xs) && (!(symbolp(alHead(xs)) && alEq(alHead(xs), alSym("__xa_vec_lit"))))) {
		return xarCppRenderQuoteList(alTail(xs), alCons(xarCppRenderQuote(alHead(xs)), acc))
	} else {
		return xarCppFoldCons(acc, xarCppRenderQuote(xs))
	}
}

// Render quoted Alien data into clean C++20 literals (`nullptr`, `true`, `al_sym`, `sexp(...)`, or `al_cons`).
func xarCppRenderQuote(q any) any {
	if (q == nil) {
		return "nullptr"
	} else if alEq(q, true) {
		return "true"
	} else if numberp(q) {
		return xarCppIntLit(q)
	} else if f64p(q) {
		return xarCppF64Lit(q)
	} else if stringp(q) {
		return xarCppEscapeStr(q)
	} else if symbolp(q) {
		return alCat("al_sym(", xarCppEscapeStr(alStr(q)), ")")
	} else if vecp(q) {
		return xarCppRenderQuoteList(xarVecToList(q), nil)
	} else if pairp(q) {
		if (symbolp(alHead(q)) && alEq(alHead(q), alSym("__xa_vec_lit"))) {
			return xarCppRenderQuoteList(alTail(q), nil)
		} else {
			return xarCppRenderQuoteList(q, nil)
		}
	} else {
		return xarCppEscapeStr(formatSexp(q))
	}
}

// Render a quasiquoted list via `sexp(...)` or `al_cons` chains while threading quasiquote nesting depth.
func xarCppRenderQqList(xs any, env any, stbl any, depth any, acc any) any {
	if (xs == nil) {
		return xarFmtDelim("sexp(", ")", reverse(acc), "  ", nil, 88)
	} else if pairp(xs) {
		return xarCppRenderQqList(
			alTail(xs),
			env,
			stbl,
			depth,
			alCons(xarCppRenderQq(alHead(xs), env, stbl, depth), acc),
		)
	} else {
		return xarCppFoldCons(acc, xarCppRenderQq(xs, env, stbl, depth))
	}
}

// Render a quasiquoted template into C++20 expressions while tracking nesting depth.
func xarCppRenderQq(q any, env any, stbl any, depth any) any {
	if (q == nil) {
		return "nullptr"
	} else if alEq(q, true) {
		return "true"
	} else if numberp(q) {
		return xarCppIntLit(q)
	} else if f64p(q) {
		return xarCppF64Lit(q)
	} else if stringp(q) {
		return xarCppEscapeStr(q)
	} else if symbolp(q) {
		return alCat("al_sym(", xarCppEscapeStr(alStr(q)), ")")
	} else if vecp(q) {
		return xarCppRenderQqList(xarVecToList(q), env, stbl, depth, nil)
	} else if pairp(q) {
		if (symbolp(alHead(q)) && alEq(alHead(q), alSym("unquote")) && pairp(alTail(q))) {
			if (depth == 1) {
				return alCat("al_unquote(", xarCppRenderExpr(alHead(alTail(q)), env, stbl), ")")
			} else {
				return alCat("sexp(al_sym(\"unquote\"), ", xarCppRenderQq(alHead(alTail(q)), env, stbl, alWrap((depth - 1))), ")")
			}
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("unquote-splicing")) && pairp(alTail(q))) {
			if (depth == 1) {
				return alCat("al_unquote_splice(", xarCppRenderExpr(alHead(alTail(q)), env, stbl), ")")
			} else {
				return alCat("sexp(al_sym(\"unquote-splicing\"), ", xarCppRenderQq(alHead(alTail(q)), env, stbl, alWrap((depth - 1))), ")")
			}
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("quasiquote")) && pairp(alTail(q))) {
			return alCat("sexp(al_sym(\"quasiquote\"), ", xarCppRenderQq(alHead(alTail(q)), env, stbl, alWrap((depth + 1))), ")")
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("__xa_vec_lit"))) {
			return xarCppRenderQqList(alTail(q), env, stbl, depth, nil)
		} else {
			return xarCppRenderQqList(q, env, stbl, depth, nil)
		}
	} else {
		return xarCppEscapeStr(formatSexp(q))
	}
}

// Parenthesize a C++20 subexpression when needed so unary operators, member access, or calls bind safely.
func xarCppWrapRecv(s any) any {
	n := alLen(s)
	if (n == 0) {
		return "nullptr"
	} else {
		c0 := alAt(s, 0)
		c1 := alAt(s, -1)
		if ((c0 == 45) ||
			(c0 == 33) ||
			(c0 == 126) ||
			(alTruthy(xarStrContainsP(s, " ")) &&
				(!((c0 == 40) && (c1 == 41))) &&
				(!((c0 == 91) && (c1 == 93))))) {
			return alCat("(", s, ")")
		} else {
			return s
		}
	}
}

// Check whether an expression statically yields C++20 `bool` (including `string-eq-at`, `mapp`, `futurep`, and prescanned `-> bool` calls).
func xarCppStaticBoolP(expr any, env any, stbl any) any {
	if alTruthy(xarStaticBoolP(expr, env)) {
		return (!(pairp(expr) &&
			symbolp(alHead(expr)) &&
			alEqual(alStr(alHead(expr)), "or") &&
			(alTail(expr) == nil)))
	} else if (!(pairp(expr) && symbolp(alHead(expr)))) {
		return nil
	} else {
		hn := alStr(alHead(expr))
		local := (!(alGet(xarEnvRmap(env), hn) == nil))
		if ((!alTruthy(local)) &&
			(alEqual(hn, "string-eq-at") ||
				alEqual(hn, "mapp") ||
				alEqual(hn, "listp") ||
				alEqual(hn, "futurep") ||
				alEqual(hn, "pidp") ||
				alEqual(hn, "fnp") ||
				alEqual(hn, "!=") ||
				alEqual(hn, "fx!=") ||
				alEqual(hn, "f64!=") ||
				alEqual(hn, "/="))) {
			return true
		} else if ((!(stbl == nil)) && (!(alGet(stbl, "__cpp_fn_bool") == nil))) {
			bfns := alGet(stbl, "__cpp_fn_bool")
			cm := xarEnvCurmod(env)
			low := stringDowncase(hn)
			return (((!(cm == nil)) && alHas(bfns, alCat(cm, "/", low))) || alHas(bfns, low))
		} else {
			return nil
		}
	}
}

// Check whether every expression in a list statically yields C++20 `bool`.
func xarCppAllStaticBoolP(xs any, env any, stbl any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if alTruthy(xarCppStaticBoolP(alHead(xs), env, stbl)) {
		return xarCppAllStaticBoolP(alTail(xs), env, stbl)
	} else {
		return nil
	}
}

// Return true iff an Alien type expression resolves through aliases and optional `?` to a `list` type.
func xarCppAlienTyIsListP(ty any, env any, stbl any) any {
	t1 := xarCanonOrNilTy(xarExpandTyAlias(ty, env, stbl, 8))
	if symbolp(t1) {
		_b, nm := xarStripBang(stringDowncase(alStr(t1)))
		return alEqual(nm, "list")
	} else if (pairp(t1) && symbolp(alHead(t1))) {
		_b, hn := xarStripBang(stringDowncase(alStr(alHead(t1))))
		if alEqual(hn, "list") {
			return true
		} else if (alEqual(hn, "?") && pairp(alTail(t1))) {
			return xarCppAlienTyIsListP(alHead(alTail(t1)), env, stbl)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Return true iff an Alien expression statically yields a `list`-typed value (distinct from `vec`/`pvec`).
func xarCppExprIsListP(expr any, env any, stbl any) any {
	if (stbl == nil) {
		return nil
	} else if (expr == nil) {
		return nil
	} else if symbolp(expr) {
		nm := xarCppEnvLookup(alStr(expr), env, stbl)
		return (!(alGet(stbl, alCat("__cpp_is_list_", nm)) == nil))
	} else if (pairp(expr) && symbolp(alHead(expr))) {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		n := xarProperListLen(args)
		local := (!(alGet(xarEnvRmap(env), hn) == nil))
		if ((!alTruthy(local)) && alEqual(hn, "list")) {
			return true
		} else if ((!alTruthy(local)) && (alEqual(hn, "map-keys") || alEqual(hn, "map-vals")) && (n == 1)) {
			return true
		} else if ((!alTruthy(local)) &&
			(alEqual(hn, "cdr") || alEqual(hn, "cddr") || alEqual(hn, "cdar") || alEqual(hn, "reverse")) &&
			(n == 1)) {
			return xarCppExprIsListP(alHead(args), env, stbl)
		} else if ((!alTruthy(local)) && alEqual(hn, "cons") && (n == 2)) {
			return xarCppExprIsListP(alHead(alTail(args)), env, stbl)
		} else if ((!alTruthy(local)) && alEqual(hn, "append") && (n >= 2)) {
			return xarCppExprIsListP(alHead(args), env, stbl)
		} else if ((!alTruthy(local)) && alEqual(hn, "if") && (n >= 2)) {
			th := alHead(alTail(args))
			el := func() any { if (n >= 3) { return alHead(alTail(alTail(args))) }; return nil }()
			return alOr(
				alAnd(
					xarCppExprIsListP(th, env, stbl),
					func() any {
						return alOr((el == nil), func() any { return xarCppExprIsListP(el, env, stbl) })
					},
				),
				func() any {
					return alAnd((th == nil), func() any { return xarCppExprIsListP(el, env, stbl) })
				},
			)
		} else {
			lfns := alGet(stbl, "__cpp_fn_list")
			if (lfns == nil) {
				return nil
			} else {
				cm := xarEnvCurmod(env)
				low := stringDowncase(hn)
				return (((!(cm == nil)) && alHas(lfns, alCat(cm, "/", low))) || alHas(lfns, low))
			}
		}
	} else {
		return nil
	}
}

// Render each operand of a boolean `and`/`or` condition into C++20 boolean expressions.
func xarCppRenderCondList(xs any, env any, stbl any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xarCppRenderCondList(
			alTail(xs),
			env,
			stbl,
			alCons(xarCppRenderCond(alHead(xs), env, stbl), acc),
		)
	}
}

// Render an expression in C++20 boolean context using native `!`/`&&`/`||` and `al_truthy(...)` when non-boolean.
func xarCppRenderCond(expr any, env any, stbl any) any {
	hn := func() any { if (pairp(expr) && symbolp(alHead(expr))) { return alStr(alHead(expr)) }; return "" }()
	local := (!(alGet(xarEnvRmap(env), hn) == nil))
	args := func() any { if pairp(expr) { return alTail(expr) }; return nil }()
	n := xarProperListLen(args)
	if (expr == nil) {
		return "false"
	} else if ((!alTruthy(local)) && alEqual(hn, "not") && (n == 1)) {
		return alCat("(!", xarCppWrapRecv(xarCppRenderCond(alHead(args), env, stbl)), ")")
	} else if ((!alTruthy(local)) && alEqual(hn, "and") && (n == 0)) {
		return "true"
	} else if ((!alTruthy(local)) && alEqual(hn, "or") && (n == 0)) {
		return "false"
	} else if ((!alTruthy(local)) && alTruthy(xarStrEq2(hn, "and", "or")) && (n == 1)) {
		return xarCppRenderCond(alHead(args), env, stbl)
	} else if ((!alTruthy(local)) && alTruthy(xarStrEq2(hn, "and", "or")) && (n >= 2)) {
		return xarFmtBinChain(
			xarCppRenderCondList(args, env, stbl, nil),
			func() any { if alEqual(hn, "and") { return "&&" }; return "||" }(),
			"  ",
			92,
		)
	} else {
		s := xarCppRenderExpr(expr, env, stbl)
		if (alTruthy(xarCppStaticBoolP(expr, env, stbl)) ||
			(symbolp(expr) && (!(stbl == nil)) && alEqual(alGet(stbl, alCat("__cpp_ltype_", s)), "bool"))) {
			return s
		} else if alTruthy(xarCppExprIsListP(expr, env, stbl)) {
			return alCat("(!al_list_empty(", s, "))")
		} else {
			return alCat("al_truthy(", s, ")")
		}
	}
}

// Render value-producing `and`/`or` in C++20, using native `&&`/`||` when statically boolean and lazy `al_and`/`al_or` otherwise.
func xarCppRenderAndor(hn any, args any, env any, stbl any) any {
	n := xarProperListLen(args)
	if (n == 0) {
		if alEqual(hn, "and") {
			return "true"
		} else {
			return "nullptr"
		}
	} else if (n == 1) {
		return xarCppRenderExpr(alHead(args), env, stbl)
	} else if alTruthy(xarCppAllStaticBoolP(args, env, stbl)) {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return xarFmtBinChain(
			vals,
			func() any { if alEqual(hn, "and") { return "&&" }; return "||" }(),
			"  ",
			92,
		)
	} else {
		cap_2 := xarCppCapRef(stbl)
		stblIn := xarCppStblInFn(stbl)
		firstS := xarCppRenderExpr(alHead(args), env, stbl)
		restS := xarCppRenderAndor(hn, alTail(args), env, stblIn)
		fn := func() any { if alEqual(hn, "and") { return "al_and" }; return "al_or" }()
		inline := alCat(fn, "(", firstS, ", ", cap_2, "() -> AlVal { return ", restS, "; })")
		if ((alLen(inline) <= 92) && (stringFind(inline, "\n", 0) < 0)) {
			return inline
		} else {
			return alCat(fn, "(\n  ", xarIndentCont(firstS, "  "), ",\n  ", cap_2, "() -> AlVal {\n    return ", xarIndentCont(restS, "    "), ";\n  }\n)")
		}
	}
}

// Map Alien arithmetic, bitwise, and comparison primitives to their corresponding C++20 infix operator tokens.
func xarCppInfixOp(hn any) any {
	if (alEqual(hn, "+") || alEqual(hn, "fx+") || alEqual(hn, "f64+")) {
		return "+"
	} else if (alEqual(hn, "-") || alEqual(hn, "fx-") || alEqual(hn, "f64-")) {
		return "-"
	} else if (alEqual(hn, "*") || alEqual(hn, "fx*") || alEqual(hn, "f64*")) {
		return "*"
	} else if (alEqual(hn, "/") || alEqual(hn, "fx/") || alEqual(hn, "f64/")) {
		return "/"
	} else if (alEqual(hn, "mod") || alEqual(hn, "fxmod") || alEqual(hn, "rem") || alEqual(hn, "%")) {
		return "%"
	} else if (alEqual(hn, "fxand") || alEqual(hn, "bit-and")) {
		return "&"
	} else if (alEqual(hn, "fxor") || alEqual(hn, "bit-or")) {
		return "|"
	} else if (alEqual(hn, "fxxor") || alEqual(hn, "bit-xor")) {
		return "^"
	} else if (alEqual(hn, "fxshl") || alEqual(hn, "shl") || alEqual(hn, "bit-shl")) {
		return "<<"
	} else if (alEqual(hn, "fxshr") || alEqual(hn, "shr") || alEqual(hn, "bit-shr")) {
		return ">>"
	} else if (alEqual(hn, "<") || alEqual(hn, "fx<") || alEqual(hn, "f64<")) {
		return "<"
	} else if (alEqual(hn, "<=") || alEqual(hn, "fx<=") || alEqual(hn, "f64<=")) {
		return "<="
	} else if (alEqual(hn, ">") || alEqual(hn, "fx>") || alEqual(hn, "f64>")) {
		return ">"
	} else if (alEqual(hn, ">=") || alEqual(hn, "fx>=") || alEqual(hn, "f64>=")) {
		return ">="
	} else if (alEqual(hn, "=") || alEqual(hn, "fx=") || alEqual(hn, "f64=")) {
		return "=="
	} else if (alEqual(hn, "!=") || alEqual(hn, "fx!=") || alEqual(hn, "f64!=") || alEqual(hn, "/=")) {
		return "!="
	} else {
		return nil
	}
}

// Check whether a C++20 infix operator is a comparison requiring chained `&&` expansion for 3+ operands.
func xarCppCmpOpP(op any) any {
	return (alEqual(op, "<") ||
		alEqual(op, "<=") ||
		alEqual(op, ">") ||
		alEqual(op, ">=") ||
		alEqual(op, "==") ||
		alEqual(op, "!="))
}

// Check whether every AST argument in a list is a side-effect-free atom (literal or symbol).
func xarCppAllAtomsP(xs any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if alTruthy(func() any {
		a := alHead(xs)
		return ((a == nil) || alEq(a, true) || numberp(a) || f64p(a) || stringp(a) || symbolp(a))
	}()) {
		return xarCppAllAtomsP(alTail(xs))
	} else {
		return nil
	}
}

// Expand variadic Alien comparisons into pairwise C++20 `&&` conjunctions.
func xarCppRenderCmpChain(op any, vals any, acc any) any {
	if ((vals == nil) || (alTail(vals) == nil)) {
		return alCat("(", stringJoin(reverse(acc), " && "), ")")
	} else {
		return xarCppRenderCmpChain(
			op,
			alTail(vals),
			alCons(alCat("(", alHead(vals), " ", op, " ", alHead(alTail(vals)), ")"), acc),
		)
	}
}

// Bind each operand of a 3+ arg comparison once into `xar_cN` temporaries so non-trivial operands are never evaluated twice.
func xarCppCmpBindLoop(vals any, idx any, env any, accDecls any, accNms any) (any, any) {
	if (vals == nil) {
		return bytesConcat(reverse(accDecls)), reverse(accNms)
	} else {
		nm, env2 := xarCppEnvAlloc(alSym(alCat("xar_c", alStr(idx))), env)
		return xarCppCmpBindLoop(
			alTail(vals),
			alWrap((idx + 1)),
			env2,
			alCons(alCat("const auto ", nm, " = ", alHead(vals), "; "), accDecls),
			alCons(nm, accNms),
		)
	}
}

// Render a 3+ operand comparison, evaluating non-trivial operands once inside a single-eval IIFE.
func xarCppRenderCmpChainSafe(op any, args any, vals any, env any, stbl any) any {
	if alTruthy(xarCppAllAtomsP(args)) {
		return xarCppRenderCmpChain(op, vals, nil)
	} else {
		decls, nms := xarCppCmpBindLoop(vals, 0, env, nil, nil)
		return alCat(xarCppCapRef(stbl), "() -> bool { ", decls, "return ", xarCppRenderCmpChain(op, nms, nil), "; }()")
	}
}

// Render an Alien infix call in C++20 with UB-free floored `al_div`/`al_mod`, masked `al_shl`/`al_shr`, unsigned-wrapping `fx*`, and single-eval comparisons.
func xarCppRenderInfix(hn any, args any, env any, stbl any) any {
	op := xarCppInfixOp(hn)
	n := xarProperListLen(args)
	if (n == 0) {
		if (alEqual(hn, "+") || alEqual(hn, "fx+")) {
			return "int64_t{0}"
		} else if alEqual(hn, "f64+") {
			return "0.0"
		} else if (alEqual(hn, "*") || alEqual(hn, "fx*")) {
			return "int64_t{1}"
		} else if alEqual(hn, "f64*") {
			return "1.0"
		} else {
			return alCat(xarCppSanitizeIdent(hn, xarEnvKw(env)), "()")
		}
	} else if (n == 1) {
		a0 := xarCppRenderExpr(alHead(args), env, stbl)
		if alEqual(hn, "f64-") {
			return alCat("(-", xarCppWrapRecv(a0), ")")
		} else if alEqual(hn, "fx-") {
			return alCat("al_fx_neg(", a0, ")")
		} else if alEqual(hn, "-") {
			return alCat("al_neg(", a0, ")")
		} else if (alEqual(hn, "+") ||
			alEqual(hn, "fx+") ||
			alEqual(hn, "f64+") ||
			alEqual(hn, "*") ||
			alEqual(hn, "fx*") ||
			alEqual(hn, "f64*")) {
			return a0
		} else {
			return alCat(xarCppSanitizeIdent(hn, xarEnvKw(env)), "(", a0, ")")
		}
	} else if alEqual(hn, "/") {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return xarRenderHelperFold("al_div", alTail(vals), alHead(vals))
	} else if alEqual(hn, "fx/") {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return xarRenderHelperFold("al_fx_div", alTail(vals), alHead(vals))
	} else if (alEqual(hn, "mod") || alEqual(hn, "fxmod") || alEqual(hn, "%")) {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return xarRenderHelperFold("al_mod", alTail(vals), alHead(vals))
	} else if (alEqual(hn, "fxshl") || alEqual(hn, "shl") || alEqual(hn, "bit-shl")) {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return xarRenderHelperFold("al_shl", alTail(vals), alHead(vals))
	} else if (alEqual(hn, "fxshr") || alEqual(hn, "shr") || alEqual(hn, "bit-shr")) {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return xarRenderHelperFold("al_shr", alTail(vals), alHead(vals))
	} else if alEqual(hn, "fx+") {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return xarRenderHelperFold("al_fx_add", alTail(vals), alHead(vals))
	} else if alEqual(hn, "fx-") {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return xarRenderHelperFold("al_fx_sub", alTail(vals), alHead(vals))
	} else if alEqual(hn, "fx*") {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return xarRenderHelperFold("al_fx_mul", alTail(vals), alHead(vals))
	} else if (alTruthy(xarCppCmpOpP(op)) && (n >= 3)) {
		return xarCppRenderCmpChainSafe(op, args, xarCppRenderExprList(args, env, stbl, nil), env, stbl)
	} else {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return alCat("(", stringJoin(vals, alCat(" ", op, " ")), ")")
	}
}

// Render a list of argument expressions into C++20 expression strings, tolerating improper tails.
func xarCppRenderExprList(xs any, env any, stbl any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xarCppRenderExprList(
			alTail(xs),
			env,
			stbl,
			alCons(xarCppRenderExpr(alHead(xs), env, stbl), acc),
		)
	} else {
		return reverse(alCons(xarCppRenderExpr(xs, env, stbl), acc))
	}
}

// Pair alternating key/value C++20 expressions into `{k, v}` entries for a map initializer list.
func xarCppRenderMapPairs(vals XarStrlist, acc XarStrlist) XarStrlist {
	if (vals == nil) {
		return reverse(acc)
	} else {
		k := alHead(vals)
		v := alListHeadOr(alTail(vals), "nullptr")
		rem := func() any { if pairp(alTail(vals)) { return alTail(alTail(vals)) }; return nil }()
		return xarCppRenderMapPairs(rem, alCons(alCat("{", k, ", ", v, "}"), acc))
	}
}

// Render `(map k1 v1 ...)` as a C++20 `AlMap{{k1, v1}, ...}` initializer expression.
func xarCppRenderMapExpr(args any, env any, stbl any) any {
	if (args == nil) {
		return "AlMap{}"
	} else {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		pairs := xarCppRenderMapPairs(vals, nil)
		return xarFmtDelim("AlMap{", "}", pairs, "  ", true, 88)
	}
}

// Resolve a C++20 ADT variant struct name, applying any `<Name>Variant` rename for colliding multi-variant ADTs.
func xarCppAdtVname(hn any, env any, stbl any, kw any) any {
	ak, _bk, _m, _tm := xarResolveAdtVar(hn, env, stbl)
	ren := func() any { if ((!(ak == nil)) && (!(stbl == nil))) { return alGet(stbl, alCat("__cpp_vrename_", ak)) }; return nil }()
	if stringp(ren) {
		return ren
	} else {
		return xarCppLookupPascal(hn, env, stbl, kw)
	}
}

// Extract the `<T1, T2>` template argument suffix from an instantiated C++20 type string matching `adt-name<...>`.
func xarCppExtractTargs(tyStr any, adtName any) any {
	if (stringp(tyStr) &&
		stringp(adtName) &&
		(alLen(tyStr) > alLen(adtName)) &&
		alTruthy(stringEqAt(tyStr, 0, alCat(adtName, "<")))) {
		return alSub(tyStr, alLen(adtName), alLen(tyStr))
	} else {
		return ""
	}
}

// Return the unqualified trailing identifier after the last `::` in a C++20 qualified name.
func xarCppShortTypeName(s any) any {
	if (!stringp(s)) {
		return ""
	} else {
		pos := xarCppLastColons(s, 0, alLen(s), -1)
		if (pos < 0) {
			return s
		} else {
			return alSub(s, alWrap((pos + 2)), alLen(s))
		}
	}
}

// Find the last `::` offset in string `s`, or -1 if absent.
func xarCppLastColons(s any, i any, n any, last any) any {
	if (alWrap((i + 1)) >= n) {
		return last
	} else if ((alAt(s, i) == 58) && (alAt(s, alWrap((i + 1))) == 58)) {
		return xarCppLastColons(s, alWrap((i + 2)), n, i)
	} else {
		return xarCppLastColons(s, alWrap((i + 1)), n, last)
	}
}

// Test whether C++20 type string `lt` matches `tname` (qualified or unqualified, optionally instantiated with `<...>`).
func xarCppTypeMatchesP(lt any, tname any) any {
	if (!(stringp(lt) && stringp(tname))) {
		return nil
	} else {
		short := xarCppShortTypeName(tname)
		return alOr(
			alEqual(lt, tname),
			func() any {
				return alOr(
					alAnd((alLen(lt) > alLen(tname)), func() any { return stringEqAt(lt, 0, alCat(tname, "<")) }),
					func() any {
						return alOr(
							alEqual(lt, short),
							func() any {
								return alAnd((alLen(lt) > alLen(short)), func() any { return stringEqAt(lt, 0, alCat(short, "<")) })
							},
						)
					},
				)
			},
		)
	}
}

// Extract `<T1, ...>` from `lt` against either qualified `tname` or its unqualified short name.
func xarCppExtractTargsAny(lt any, tname any) any {
	t1 := xarCppExtractTargs(lt, tname)
	if (alLen(t1) > 0) {
		return t1
	} else {
		return xarCppExtractTargs(lt, xarCppShortTypeName(tname))
	}
}

// Build a default `<AlVal, ...>` template argument list of arity `n` for uninstantiated zero-field generic variants.
func xarCppDefaultTargsLoop(n any, acc any) any {
	if (n <= 0) {
		return alCat("<", stringJoin(acc, ", "), ">")
	} else {
		return xarCppDefaultTargsLoop(alWrap((n - 1)), alCons("AlVal", acc))
	}
}

// Map generic ADT type parameter names (`tps`) to concrete C++20 type argument strings (`targs`).
func xarCppZipTmap(tps any, targs any, acc any) any {
	if ((tps == nil) || (targs == nil)) {
		return acc
	} else {
		return xarCppZipTmap(alTail(tps), alTail(targs), alPut(acc, alHead(tps), alHead(targs)))
	}
}

// Render ADT constructor field expressions while propagating substituted concrete field types into nested constructors and `if`s, preventing move-ctor hijacking on 1-field self-nested variants.
func xarCppRenderAdtFields(ctorHn any, isUnary any, args any, ftys any, tmap any, env any, stbl any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else if pairp(args) {
		a := alHead(args)
		ft := func() any { if pairp(ftys) { return alHead(ftys) }; return nil }()
		remFt := func() any { if pairp(ftys) { return alTail(ftys) }; return nil }()
		expF := func() any {
			if (ft == nil) {
				return nil
			} else if (symbolp(ft) && (!(tmap == nil)) && alHas(tmap, stringDowncase(alStr(ft)))) {
				return alGet(tmap, stringDowncase(alStr(ft)))
			} else if (!(tmap == nil)) {
				return xarCppRenderTypeTp(ft, xarEnvKw(env), env, stbl, tmap)
			} else {
				return xarCppRenderType(ft, xarEnvKw(env), env, stbl)
			}
		}()
		s0 := func() any { if (stringp(expF) && (alLen(expF) > 0)) { return xarCppRenderTypedExpr(a, expF, env, stbl) }; return xarCppRenderExpr(a, env, stbl) }()
		s := func() any {
			if (alTruthy(isUnary) &&
				stringp(expF) &&
				(alLen(expF) > 0) &&
				pairp(a) &&
				symbolp(alHead(a)) &&
				alEqual(alStr(alHead(a)), ctorHn)) {
				return alCat(expF, "(", s0, ")")
			} else {
				return s0
			}
		}()
		return xarCppRenderAdtFields(ctorHn, nil, alTail(args), remFt, tmap, env, stbl, alCons(s, acc))
	} else {
		return reverse(alCons(xarCppRenderExpr(args, env, stbl), acc))
	}
}

// Render an ADT variant constructor call as a C++20 aggregate brace initialization `Variant<T>{args...}`.
func xarCppRenderAdtLitTy(hn any, args any, env any, stbl any, expTy any) any {
	ak, _bk, _m, _tm := xarResolveAdtVar(hn, env, stbl)
	kw := xarEnvKw(env)
	vname0 := xarCppAdtVname(hn, env, stbl, kw)
	adtTname := func() any { if ((!(ak == nil)) && (!(stbl == nil))) { return alGet(stbl, alCat("__cpp_vgeneric_", ak)) }; return nil }()
	tarity := func() any { if ((!(ak == nil)) && (!(stbl == nil))) { return alGet(stbl, alCat("__cpp_vtarity_", ak)) }; return nil }()
	targs0 := func() any { if (!(adtTname == nil)) { return xarCppExtractTargsAny(expTy, adtTname) }; return xarCppExtractTargsAny(expTy, vname0) }()
	vinfo := func() any { if ((!(ak == nil)) && (!(stbl == nil))) { return alGet(stbl, alCat("__cpp_vinfo_", ak)) }; return nil }()
	tmap := func() any { if ((!(vinfo == nil)) && (alLen(targs0) > 0)) { return xarCppZipTmap(alHead(vinfo), xarCppSplitTargs(targs0), map[any]any{}) }; return nil }()
	ftys := func() any { if (vinfo == nil) { return nil }; return alTail(vinfo) }()
	isU := (pairp(args) && (alTail(args) == nil))
	vals := func() any { if ((!(ftys == nil)) && (!(args == nil))) { return xarCppRenderAdtFields(hn, isU, args, ftys, tmap, env, stbl, nil) }; return xarCppRenderExprList(args, env, stbl, nil) }()
	targs := func() any { if ((alLen(targs0) == 0) && (vals == nil) && numberp(tarity) && (tarity > 0)) { return xarCppDefaultTargsLoop(tarity, nil) }; return targs0 }()
	vname := alCat(vname0, targs)
	if (vals == nil) {
		return alCat(vname, "{}")
	} else {
		return alCat(vname, "{", stringJoin(vals, ", "), "}")
	}
}

// Render an ADT variant constructor call as a C++20 aggregate literal without an expected type.
func xarCppRenderAdtLit(hn any, args any, env any, stbl any) any {
	return xarCppRenderAdtLitTy(hn, args, env, stbl, nil)
}

// Overlay a callee module's declared names into `env`'s unqualified import map so cross-module parameter types qualify properly.
func xarCppEnvForCalleeMod(env any, calleeMod any, stbl any) any {
	if ((calleeMod == nil) || (stbl == nil) || alEqual(calleeMod, xarEnvCurmod(env))) {
		return env
	} else {
		mdefs := alGet(stbl, alCat("__mod_defs_", calleeMod))
		if (mdefs == nil) {
			return env
		} else {
			uq0 := func() any {
				m := xarEnvUnqual(env)
				if (m == nil) {
					return map[any]any{}
				} else {
					return m
				}
			}()
			uq1 := xarEnvAddKeys(uq0, calleeMod, mapKeys(mdefs))
			return xarEnvWithMod(env, xarEnvCurmod(env), xarEnvAliases(env), uq1)
		}
	}
}

// Test whether a type AST expression mentions any generic type parameter in `tpset` (so call sites never emit unbound callee type params).
func xarCppTyMentionsTpsetP(ty any, tpset any) any {
	if (tpset == nil) {
		return nil
	} else if symbolp(ty) {
		_b, nm := xarStripBang(stringDowncase(alStr(ty)))
		return alHas(tpset, nm)
	} else if pairp(ty) {
		return alOr(
			xarCppTyMentionsTpsetP(alHead(ty), tpset),
			func() any {
				return xarCppTyMentionsTpsetP(alTail(ty), tpset)
			},
		)
	} else {
		return nil
	}
}

// Render function call arguments in C++20 while propagating expected parameter types into `nil`, tuples, lists, and generic ADT constructors.
func xarCppRenderCallArgs(xs any, ptys any, calleeTpset any, env any, tyEnv any, stbl any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		a := alHead(xs)
		et0 := func() any { if pairp(ptys) { return alHead(ptys) }; return nil }()
		remPt := func() any { if pairp(ptys) { return alTail(ptys) }; return nil }()
		etHead := func() any { if (pairp(et0) && symbolp(alHead(et0))) { return stringDowncase(alStr(alHead(et0))) }; return "" }()
		etIsTup := alEqual(etHead, "tuple")
		nilGeneric := alAnd(
			(a == nil),
			func() any {
				return alAnd(
					(!(et0 == nil)),
					func() any {
						return alAnd(
							xarCppTyMentionsTpsetP(et0, calleeTpset),
							func() any {
								return func() any {
									if (alEqual(etHead, "list") ||
										alEqual(etHead, "vec") ||
										alEqual(etHead, "pvec") ||
										alEqual(etHead, "map")) {
										return "{}"
									} else if alEqual(etHead, "?") {
										return "std::nullopt"
									} else {
										return nil
									}
								}()
							},
						)
					},
				)
			},
		)
		et := func() any { if ((!(et0 == nil)) && (!alTruthy(etIsTup)) && alTruthy(xarCppTyMentionsTpsetP(et0, calleeTpset))) { return nil }; return et0 }()
		etStr := func() any { if (et == nil) { return nil }; return xarCppRenderType(et, xarEnvKw(env), tyEnv, stbl) }()
		s := func() any {
			if stringp(nilGeneric) {
				return nilGeneric
			} else if (stringp(etStr) && (alLen(etStr) > 0)) {
				return xarCppRenderTypedExpr(a, etStr, env, stbl)
			} else {
				return xarCppRenderExpr(a, env, stbl)
			}
		}()
		return xarCppRenderCallArgs(alTail(xs), remPt, calleeTpset, env, tyEnv, stbl, alCons(s, acc))
	} else {
		return reverse(alCons(xarCppRenderExpr(xs, env, stbl), acc))
	}
}

// Check whether an expression produces a boxed `AlBox<T>` value (either a boxed struct accessor call or a local var with `AlBox<` type).
func xarCppExprIsBoxedP(arg any, env any, stbl any) any {
	if (stbl == nil) {
		return nil
	} else if symbolp(arg) {
		s := xarCppEnvLookup(alStr(arg), env, stbl)
		lt := alGet(stbl, alCat("__cpp_ltype_", s))
		return alAnd(
			stringp(lt),
			func() any {
				return alOr(stringEqAt(lt, 0, "AlBox<"), func() any { return stringEqAt(lt, 0, "std::shared_ptr<") })
			},
		)
	} else if (pairp(arg) && symbolp(alHead(arg)) && (xarProperListLen(alTail(arg)) == 1)) {
		bx := alGet(stbl, "__cpp_acc_boxed")
		hn := alStr(alHead(arg))
		if ((bx == nil) || (!(alGet(xarEnvRmap(env), hn) == nil))) {
			return nil
		} else {
			tmod, mem := xarResolveModSym(hn, nil, env, stbl)
			low := func() any {
				if (!(tmod == nil)) {
					return alCat(tmod, "/", stringDowncase(mem))
				} else {
					cm := xarEnvCurmod(env)
					l0 := stringDowncase(hn)
					if ((!(cm == nil)) && alHas(bx, alCat(cm, "/", l0))) {
						return alCat(cm, "/", l0)
					} else {
						return l0
					}
				}
			}()
			return alHas(bx, low)
		}
	} else {
		return nil
	}
}

// Try to resolve a 1-arg `(struct-field x)` call into idiomatic C++20 member access `x.field` (or `x->field` for `AlBox<T>`).
func xarCppTryStructAcc(hn any, arg any, env any, stbl any) any {
	if ((stbl == nil) || (!(alGet(xarEnvRmap(env), hn) == nil))) {
		return nil
	} else {
		accs := alGet(stbl, "__cpp_accs")
		if (accs == nil) {
			return nil
		} else {
			tmod, mem := xarResolveModSym(hn, nil, env, stbl)
			low := func() any {
				if (!(tmod == nil)) {
					return alCat(tmod, "/", stringDowncase(mem))
				} else {
					cm := xarEnvCurmod(env)
					l0 := stringDowncase(hn)
					if ((!(cm == nil)) && alHas(accs, alCat(cm, "/", l0))) {
						return alCat(cm, "/", l0)
					} else {
						return l0
					}
				}
			}()
			fld := alGet(accs, low)
			if stringp(fld) {
				op := func() any { if alTruthy(xarCppExprIsBoxedP(arg, env, stbl)) { return "->" }; return "." }()
				return alCat(xarCppWrapRecv(xarCppRenderExpr(arg, env, stbl)), op, fld)
			} else {
				return nil
			}
		}
	}
}

// Try to resolve a 1-arg `(struct-p x)` or `(variant-p x)` predicate call into `al_is<Type>(x)` with proper namespace qualification.
func xarCppTryTypePred(hn any, arg any, env any, stbl any) any {
	if ((stbl == nil) || (!(alGet(xarEnvRmap(env), hn) == nil))) {
		return nil
	} else {
		preds := alGet(stbl, "__cpp_preds")
		if (preds == nil) {
			return nil
		} else {
			tmod, mem := xarResolveModSym(hn, nil, env, stbl)
			cm := xarEnvCurmod(env)
			low := func() any {
				if (!(tmod == nil)) {
					return alCat(tmod, "/", stringDowncase(mem))
				} else {
					l0 := stringDowncase(hn)
					if ((!(cm == nil)) && alHas(preds, alCat(cm, "/", l0))) {
						return alCat(cm, "/", l0)
					} else {
						return l0
					}
				}
			}()
			entry := alGet(preds, low)
			if pairp(entry) {
				pm := alHead(entry)
				pshort := alTail(entry)
				tname := func() any { if ((pm == nil) || ((!(cm == nil)) && alEqual(cm, pm))) { return pshort }; return alCat(xarCppFmtModPath(pm, xarEnvKw(env)), "::", pshort) }()
				return alCat("al_is<", tname, ">(", xarCppRenderExpr(arg, env, stbl), ")")
			} else {
				return nil
			}
		}
	}
}

// Identify special form heads that local variables must not shadow as ordinary C++20 function calls.
func xarCppSpecialHeadP(hn any) any {
	return alOr(
		xarSpecialHeadP(hn),
		func() any {
			return (alEqual(hn, "quasiquote") ||
				alEqual(hn, "unquote") ||
				alEqual(hn, "unquote-splicing") ||
				alEqual(hn, "catch-return") ||
				alEqual(hn, "return-val") ||
				alEqual(hn, "values"))
		},
	)
}

// Detect statement-like compound forms so expression contexts wrap them in an immediately invoked C++20 lambda.
func xarCppCompoundFormP(e any) any {
	return alAnd(
		pairp(e),
		func() any {
			return alAnd(
				symbolp(alHead(e)),
				func() any {
					return func() any {
						hn := alStr(alHead(e))
						return (alEqual(hn, "let") ||
							alEqual(hn, "par-let") ||
							alEqual(hn, "let*") ||
							alEqual(hn, "mv-let") ||
							alEqual(hn, "bind") ||
							alEqual(hn, "progn") ||
							alEqual(hn, "with-arena") ||
							alEqual(hn, "if") ||
							alEqual(hn, "cond") ||
							alEqual(hn, "case") ||
							alEqual(hn, "match") ||
							alEqual(hn, "recv-match") ||
							alEqual(hn, "error") ||
							alEqual(hn, "catch-return") ||
							alEqual(hn, "return-val") ||
							alEqual(hn, "setq") ||
							alEqual(hn, "while") ||
							alEqual(hn, "->>"))
					}()
				},
			)
		},
	)
}

// Wrap a statement-oriented Alien form in an immediately invoked C++20 lambda returning `ret-ty` (`AlVal` or `std::tuple<AlVal, ...>`).
func xarCppRenderIifeRet(expr any, retTy any, multiRet any, env any, stbl any) any {
	cap_2 := xarCppCapRef(stbl)
	rmode := func() any { if alTruthy(multiRet) { return "ret-typed" }; return "ret" }()
	stblAny := alPut(xarCppStblInFn(stbl), "__cpp_cur_ret_ty", func() any { if alTruthy(multiRet) { return retTy }; return nil }())
	bstr := xarCppRenderStmts([]any{expr}, rmode, 1, env, stblAny, multiRet, nil)
	return alCat(cap_2, "() -> ", retTy, " {\n", bstr, "}()")
}

// Wrap a statement-oriented Alien form in an immediately invoked C++20 lambda (`[&]` locally, `[]` at namespace scope).
func xarCppRenderIife(expr any, env any, stbl any) any {
	return xarCppRenderIifeRet(expr, "AlVal", nil, env, stbl)
}

// Check whether any `setq` inside `forms` mutates a symbol in `outer-rmap` that is not shadowed by `local-set`.
func xarCppMutatesOuterP(forms any, outerRmap any, localSet any) any {
	if (!pairp(forms)) {
		return nil
	} else if (symbolp(alHead(forms)) &&
		(alEq(alHead(forms), alSym("quote")) || alEq(alHead(forms), alSym("quasiquote")))) {
		return nil
	} else if (symbolp(alHead(forms)) &&
		alEq(alHead(forms), alSym("setq")) &&
		pairp(alTail(forms)) &&
		symbolp(alHead(alTail(forms)))) {
		nm := alStr(alHead(alTail(forms)))
		if (alHas(outerRmap, nm) && (!(alHas(localSet, nm)))) {
			return true
		} else {
			return xarCppMutatesOuterP(alTail(alTail(forms)), outerRmap, localSet)
		}
	} else {
		return alOr(
			xarCppMutatesOuterP(alHead(forms), outerRmap, localSet),
			func() any {
				return xarCppMutatesOuterP(alTail(forms), outerRmap, localSet)
			},
		)
	}
}

// Extract raw parameter name strings into a set for checking whether a lambda mutates outer captured variables.
func xarCppParamRawSet(ps any, isMacro any, acc any) any {
	if (ps == nil) {
		return acc
	} else if (pairp(ps) && symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		if pairp(alTail(ps)) {
			sym, _ht, _ty, _hp, _pr := xarSplitTypedParam(alHead(alTail(ps)))
			if symbolp(sym) {
				return alPut(acc, alStr(sym), true)
			} else {
				return acc
			}
		} else {
			return acc
		}
	} else if pairp(ps) {
		sym, _ht, _ty, _hp, _pr := xarSplitTypedParam(alHead(ps))
		return xarCppParamRawSet(
			alTail(ps),
			isMacro,
			func() any { if symbolp(sym) { return alPut(acc, alStr(sym), true) }; return acc }(),
		)
	} else if symbolp(ps) {
		return alPut(acc, alStr(ps), true)
	} else {
		return acc
	}
}

// Render a `(lambda ((x T) y) [-> RetType] body...)` form as a C++20 `[=](...)` lambda (`[]` at namespace scope, `[&]` only when mutating outer vars via `setq`).
func xarCppRenderLambdaExpr(params any, rest any, env any, stbl any) any {
	hasRet, rawRet, body := xarSplitDefunBody(rest)
	pnames, ptypes, hasRest, _preqs, _uniqs, env2 := xarCppBindParams(params, nil, env, stbl)
	retTyExpr, _hrp, _rpred := func() any { if alTruthy(hasRet) { return xarSplitRetRefinementTp(rawRet, stbl, xarEffTpset(nil, stbl), xarEnvToModCtx(env)) }; return alValues(nil, nil, nil) }()
	kw := xarEnvKw(env)
	b1 := func() any { if (body == nil) { return []any{nil} }; return body }()
	muts0 := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__cpp_muts") }()
	lamMuts := func() any { if (muts0 == nil) { return xarCppCollectMuts(b1, map[any]any{}) }; return muts0 }()
	pmSet := func() any { if (params == nil) { return nil }; return xarCppParamRawSet(params, nil, map[any]any{}) }()
	needRef := alAnd(
		xarCppInFnP(stbl),
		func() any {
			return alAnd(
				(!(lamMuts == nil)),
				func() any {
					return alAnd(
						(alLen(mapKeys(lamMuts)) > 0),
						func() any {
							return xarCppMutatesOuterP(
								b1,
								xarEnvRmap(env),
								func() any { if (pmSet == nil) { return map[any]any{} }; return pmSet }(),
							)
						},
					)
				},
			)
		},
	)
	cap_2 := func() any {
		if (!alTruthy(xarCppInFnP(stbl))) {
			return "[]"
		} else if alTruthy(needRef) {
			return "[&]"
		} else {
			return "[=]"
		}
	}()
	usedSyms := func() any { if (pmSet == nil) { return map[any]any{} }; return xarCppCollectFormRefsIn(b1, pmSet, map[any]any{}) }()
	pstr := xarCppFmtParamsDef(pnames, ptypes, params, hasRest, usedSyms, nil)
	multiRet := alAnd(hasRet, func() any { return xarCppMultiRetTyP(retTyExpr) })
	retAnn := func() any { if alTruthy(hasRet) { return xarCppRenderRetTypeTp(retTyExpr, kw, env2, stbl, nil) }; return "AlVal" }()
	retMode := func() any { if (alEqual(retAnn, "AlVal") || (alLen(retAnn) == 0)) { return "ret" }; return "ret-typed" }()
	stblFn0 := xarCppRecordParamTypes(pnames, ptypes, xarCppStblInFn(stbl))
	stblFn := xarCppRecordParamLists(pnames, params, nil, env2, stblFn0)
	stblM := alPut(stblFn, "__cpp_muts", func() any { if (alLen(mapKeys(lamMuts)) == 0) { return nil }; return lamMuts }())
	stblBody := func() any { if (alEqual(retMode, "ret-typed") && (!alTruthy(multiRet))) { return alPut(stblM, "__cpp_cur_ret_ty", retAnn) }; return alPut(stblM, "__cpp_cur_ret_ty", nil) }()
	bstr := xarCppRenderStmts(b1, retMode, 1, env2, stblBody, multiRet, nil)
	return alCat(cap_2, "(", pstr, ") -> ", retAnn, " {\n", bstr, "}")
}

// Check whether an expression unconditionally yields `int64_t` regardless of operand types so matching `if` branches can emit bare `?:`.
func xarCppStaticIntExprP(e any, env any) any {
	if numberp(e) {
		return ((e <= 9223372036854775807) && (e >= -9223372036854775808))
	} else if (pairp(e) && symbolp(alHead(e))) {
		hn := alStr(alHead(e))
		return ((alGet(xarEnvRmap(env), hn) == nil) &&
			(alEqual(hn, "len") ||
				alEqual(hn, "string-length") ||
				alEqual(hn, "vec-len") ||
				alEqual(hn, "i64-vec-len") ||
				alEqual(hn, "i32-vec-len") ||
				alEqual(hn, "u8-vec-len") ||
				alEqual(hn, "string-find") ||
				alEqual(hn, "bytes-find-byte") ||
				alEqual(hn, "bytes-skip-ws") ||
				alEqual(hn, "bytes-u32-at") ||
				alEqual(hn, "int") ||
				alEqual(hn, "f64->int")))
	} else {
		return nil
	}
}

// Infer a statically known non-`AlVal` C++20 type for `e` when guaranteed identical across branches (preventing `AlVal` ternary ambiguity).
func xarCppStaticTy(e any, env any, stbl any) any {
	if alTruthy(xarCppStaticIntExprP(e, env)) {
		return "int64_t"
	} else if alTruthy(xarCppStaticBoolP(e, env, stbl)) {
		return "bool"
	} else if f64p(e) {
		return "double"
	} else if (pairp(e) && alEq(alHead(e), alSym("quote")) && symbolp(alHead(alTail(e)))) {
		return "AlSym"
	} else if (symbolp(e) && (!(e == nil)) && (!(alEq(e, true))) && (!(stbl == nil))) {
		lt := xarCppResolveAlias(
			alGet(stbl, alCat("__cpp_ltype_", xarCppEnvLookup(alStr(e), env, stbl))),
			env,
			stbl,
		)
		if (stringp(lt) &&
			(!(alEqual(lt, "AlVal"))) &&
			(!(alEqual(lt, "auto"))) &&
			(!(alTruthy(stringEqAt(lt, 0, "AlBox<"))))) {
			return lt
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether two simple inline `if` branches have guaranteed-identical non-`AlVal` C++20 types safe for bare `?:`.
func xarCppTernarySameKindP(a any, b any, env any, stbl any) any {
	return alOr(
		(stringp(a) && stringp(b)),
		func() any {
			return func() any {
				ta := xarCppStaticTy(a, env, stbl)
				tb := xarCppStaticTy(b, env, stbl)
				return (stringp(ta) && stringp(tb) && alEqual(ta, tb))
			}()
		},
	)
}

// Render each element of a `(vec ...)` expression using matching tuple element types when known.
func xarCppRenderTupleArgs(xs any, etys any, env any, stbl any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		et := func() any { if pairp(etys) { return alHead(etys) }; return nil }()
		remEt := func() any { if pairp(etys) { return alTail(etys) }; return nil }()
		s := func() any { if (stringp(et) && (alLen(et) > 0)) { return xarCppRenderTypedExpr(alHead(xs), et, env, stbl) }; return xarCppRenderExpr(alHead(xs), env, stbl) }()
		return xarCppRenderTupleArgs(alTail(xs), remEt, env, stbl, alCons(s, acc))
	} else {
		return reverse(alCons(xarCppRenderExpr(xs, env, stbl), acc))
	}
}

// Render a C++20 expression in typed value/return position, adapting `nil`, `bool`, strings, lists, tuples, pairs, optional narrowing, and generic ADT constructors.
func xarCppRenderTypedExpr(expr any, rty any, env any, stbl any) any {
	rtyRes := xarCppResolveAlias(rty, env, stbl)
	isOpt := alAnd(stringp(rtyRes), func() any { return stringEqAt(rtyRes, 0, "std::optional<") })
	isVec := alAnd(stringp(rtyRes), func() any { return stringEqAt(rtyRes, 0, "std::vector<") })
	isMap := alAnd(
		stringp(rtyRes),
		func() any {
			return alOr(
				alEqual(rtyRes, "AlMap"),
				func() any {
					return stringEqAt(rtyRes, 0, "std::unordered_map<")
				},
			)
		},
	)
	isPair := alAnd(stringp(rtyRes), func() any { return stringEqAt(rtyRes, 0, "std::pair<") })
	tupEts := xarCppTupleElemTys(rtyRes)
	if ((expr == nil) && alTruthy(isOpt)) {
		return "std::nullopt"
	} else if ((expr == nil) && alEqual(rtyRes, "bool")) {
		return "false"
	} else if ((expr == nil) && (alTruthy(isVec) || alTruthy(isMap))) {
		return "{}"
	} else if (alTruthy(isMap) &&
		pairp(expr) &&
		symbolp(alHead(expr)) &&
		((alEqual(alStr(alHead(expr)), "make-map") && (alTail(expr) == nil)) ||
			(alEqual(alStr(alHead(expr)), "map") && (alTail(expr) == nil)))) {
		return "{}"
	} else if (alEqual(rtyRes, "bool") &&
		(!(pairp(expr) && symbolp(alHead(expr)) && alTruthy(xarCppCompoundFormP(expr))))) {
		return xarCppRenderCond(expr, env, stbl)
	} else if ((!(tupEts == nil)) &&
		pairp(expr) &&
		symbolp(alHead(expr)) &&
		alTruthy(xarStrEq2(alStr(alHead(expr)), "vec", "__xa_vec_lit"))) {
		vals := xarCppRenderTupleArgs(alTail(expr), tupEts, env, stbl, nil)
		return xarFmtDelim("std::make_tuple(", ")", vals, "  ", nil, 88)
	} else if (alTruthy(isPair) &&
		pairp(expr) &&
		symbolp(alHead(expr)) &&
		alEqual(alStr(alHead(expr)), "cons") &&
		(xarProperListLen(alTail(expr)) == 2)) {
		return alCat(rty, "{", xarCppRenderExpr(alHead(alTail(expr)), env, stbl), ", ", xarCppRenderExpr(alHead(alTail(alTail(expr))), env, stbl), "}")
	} else if (alTruthy(isVec) &&
		pairp(expr) &&
		symbolp(alHead(expr)) &&
		(alEqual(alStr(alHead(expr)), "list") ||
			alEqual(alStr(alHead(expr)), "vec") ||
			alEqual(alStr(alHead(expr)), "__xa_vec_lit"))) {
		vals := xarCppRenderExprList(alTail(expr), env, stbl, nil)
		if (vals == nil) {
			return alCat(rty, "{}")
		} else {
			return xarFmtDelim(alCat(rty, "{"), "}", vals, "  ", true, 88)
		}
	} else if (alEqual(rtyRes, "std::string") &&
		pairp(expr) &&
		symbolp(alHead(expr)) &&
		alEqual(alStr(alHead(expr)), "if") &&
		(xarProperListLen(alTail(expr)) >= 2)) {
		args := alTail(expr)
		aTh := alHead(alTail(args))
		aEl := func() any { if pairp(alTail(alTail(args))) { return alHead(alTail(alTail(args))) }; return nil }()
		c := xarCppRenderCond(alHead(args), env, stbl)
		th := xarCppRenderExpr(aTh, env, stbl)
		el := func() any { if pairp(alTail(alTail(args))) { return xarCppRenderExpr(aEl, env, stbl) }; return "\"\"" }()
		if (alTruthy(xarStrContainsP(c, "\n")) ||
			alTruthy(xarStrContainsP(th, "\n")) ||
			alTruthy(xarStrContainsP(el, "\n")) ||
			alTruthy(xarCppCompoundFormP(aTh)) ||
			alTruthy(xarCppCompoundFormP(aEl))) {
			return xarCppRenderExpr(expr, env, stbl)
		} else {
			return alCat("(", c, " ? al_str(", th, ") : al_str(", el, "))")
		}
	} else if (stringp(rtyRes) &&
		(alLen(rtyRes) > 0) &&
		pairp(expr) &&
		symbolp(alHead(expr)) &&
		alTruthy(xarAdtCtorHeadP(alStr(alHead(expr)), env, stbl))) {
		return xarCppRenderAdtLitTy(alStr(alHead(expr)), alTail(expr), env, stbl, rtyRes)
	} else if (stringp(rtyRes) &&
		(alLen(rtyRes) > 0) &&
		symbolp(expr) &&
		(alGet(xarEnvRmap(env), alStr(expr)) == nil) &&
		alTruthy(xarAdtZeroFieldInP(expr, env, stbl))) {
		return xarCppRenderAdtLitTy(alStr(expr), nil, env, stbl, rtyRes)
	} else if (symbolp(expr) && stringp(rtyRes) && (alLen(rtyRes) > 0) && (!(stbl == nil))) {
		v := xarCppRenderExpr(expr, env, stbl)
		lt0 := xarCppBindingTy(v, stbl)
		lt := xarCppResolveAlias(lt0, env, stbl)
		rtyC := xarStripBlkCmts(rtyRes)
		ltC := func() any { if stringp(lt) { return xarStripBlkCmts(lt) }; return nil }()
		if ((!alTruthy(isOpt)) &&
			(!(alEqual(rtyC, "AlVal"))) &&
			stringp(ltC) &&
			alTruthy(stringEqAt(ltC, 0, "std::optional<"))) {
			if (alEqual(ltC, "std::optional<>") || alEqual(ltC, alCat("std::optional<", rtyC, ">"))) {
				return alCat("(*", v, ")")
			} else {
				return alCat("al_narrow<", rty, ">(", v, ")")
			}
		} else if (alTruthy(isVec) &&
			stringp(ltC) &&
			alTruthy(stringEqAt(ltC, 0, "std::vector<")) &&
			(!(alEqual(ltC, rtyC)))) {
			return alCat("al_narrow<", rty, ">(", v, ")")
		} else if (alTruthy(isOpt) &&
			stringp(ltC) &&
			((alTruthy(stringEqAt(ltC, 0, "std::optional<")) &&
					(!(alEqual(ltC, "std::optional<>"))) &&
					(!(alEqual(ltC, rtyC)))) ||
				alEqual(ltC, "AlVal") ||
				alEqual(ltC, "auto"))) {
			return alCat("al_narrow<", rty, ">(", v, ")")
		} else if (alEqual(ltC, "auto") &&
			(!(alEqual(rtyC, "auto"))) &&
			(!(alEqual(rtyC, "void"))) &&
			(!(alEqual(rtyC, "AlVal")))) {
			return alCat("al_narrow<", rty, ">(", v, ")")
		} else {
			return v
		}
	} else {
		return xarCppRenderExpr(expr, env, stbl)
	}
}

// Render a C++20 expression in tail return position, propagating the enclosing function's concrete return type.
func xarCppRenderRetExpr(expr any, env any, stbl any) any {
	rty := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__cpp_cur_ret_ty") }()
	s := xarCppRenderTypedExpr(expr, rty, env, stbl)
	if alTruthy(xarCppRetNeedsNarrowP(expr, rty, s, env, stbl)) {
		return alCat("al_narrow<", rty, ">(", s, ")")
	} else {
		return s
	}
}

// Declared C++20 type of a bound name, preferring the `match`-visible local type and falling back to
// the parameter type recorded for the dynamic `AlVal` bindings `match` deliberately skips.
func xarCppBindingTy(nm any, stbl any) any {
	if ((stbl == nil) || (!stringp(nm))) {
		return nil
	} else {
		lt := alGet(stbl, alCat("__cpp_ltype_", nm))
		if stringp(lt) {
			return lt
		} else {
			return alGet(stbl, alCat("__cpp_vty_", nm))
		}
	}
}

// True when a rendered C++20 type name is a declared alias of a closed union, so its spelling is an
// `AlVal` whose scalar conversions are `explicit` even though the alias name hides that.
func xarCppDynAliasP(lt any, stbl any) any {
	return alAnd(
		stringp(lt),
		func() any {
			return alAnd(
				(!(stbl == nil)),
				func() any {
					return func() any {
						tgt := alGet(stbl, alCat("__type_target_", stringDowncase(lt)))
						return alAnd(
							(!(tgt == nil)),
							func() any {
								return func() any {
									c := xarCanonOrNilTy(tgt)
									return alOr(
										xarTyOptP(c),
										func() any {
											return (pairp(c) &&
												symbolp(alHead(c)) &&
												(!(alHead(c) == nil)) &&
												alEqual(stringDowncase(alStr(alHead(c))), "or"))
										},
									)
								}()
							},
						)
					}()
				},
			)
		},
	)
}

// True when a tail `return <name>;` needs an explicit `al_narrow<R>` conversion: C++20 declares the
// `AlVal` scalar conversions `explicit` and `std::optional<T>` never converts to `T` at all, so a
// union or nullable binding that a preceding predicate test narrowed would not compile bare.
func xarCppRetNeedsNarrowP(expr any, rty any, s any, env any, stbl any) any {
	return alAnd(
		stringp(rty),
		func() any {
			return alAnd(
				(alLen(rty) > 0),
				func() any {
					return alAnd(
						(!(alEqual(rty, "auto"))),
						func() any {
							return alAnd(
								(!(alEqual(rty, "void"))),
								func() any {
									return alAnd(
										(!(alTruthy(stringEqAt(rty, 0, "AlVal")))),
										func() any {
											return alAnd(
												(!(expr == nil)),
												func() any {
													return alAnd(
														symbolp(expr),
														func() any {
															return alAnd(
																alEqual(s, xarCppEnvLookup(alStr(expr), env, stbl)),
																func() any {
																	return func() any {
																		lt := xarCppBindingTy(s, stbl)
																		return alAnd(
																			stringp(lt),
																			func() any {
																				return alAnd(
																					(!(alEqual(lt, rty))),
																					func() any {
																						return alOr(
																							alEqual(lt, "auto"),
																							func() any {
																								return alOr(
																									stringEqAt(lt, 0, "AlVal"),
																									func() any {
																										return alOr(stringEqAt(lt, 0, "std::optional<"), func() any { return xarCppDynAliasP(lt, stbl) })
																									},
																								)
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
}

// Split rendered C++20 call arguments into `k` fixed leading arguments plus one braced
// `{...}` tail, so a call to a variadic `&rest` function matches the single
// `const std::vector<T>&` parameter its rendered signature declares.
func xarCppPackArgsLoop(vals any, k any, acc any) any {
	if (k <= 0) {
		return reverse(alCons(alCat("{", stringJoin(vals, ", "), "}"), acc))
	} else {
		return xarCppPackArgsLoop(alTail(vals), alWrap((k - 1)), alCons(alHead(vals), acc))
	}
}

// Pack a C++20 call's variadic tail, leaving the arguments untouched for fixed-arity callees and for
// calls that supply fewer arguments than the callee's fixed parameters.
func xarCppPackArgs(vals any, k any) any {
	if ((k < 0) || (xarProperListLen(vals) < k)) {
		return vals
	} else {
		return xarCppPackArgsLoop(vals, k, nil)
	}
}

// Render a call to a user-defined function, resolving the callee's prescanned parameter types (in
// callee module scope) so bare ADT variant arguments and variadic `&rest` tails render against the
// signature they target.
func xarCppRenderUserCall(hn any, args any, env any, stbl any) any {
	fn := xarCppEnvLookup(hn, env, stbl)
	ptmap := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__cpp_fn_ptys") }()
	entry := func() any {
		if (ptmap == nil) {
			return nil
		} else {
			cm := xarEnvCurmod(env)
			if ((bytesFindByte(hn, 0, 47) < 0) &&
				alTruthy(func() any {
					uq := xarEnvUnqual(env)
					return ((uq == nil) || (!(alHas(uq, stringDowncase(hn)))))
				}())) {
				low := stringDowncase(hn)
				h1 := func() any { if (cm == nil) { return nil }; return alGet(ptmap, alCat(cm, "/", low)) }()
				if (!(h1 == nil)) {
					return h1
				} else {
					return alGet(ptmap, low)
				}
			} else {
				tmod, mem := xarResolveModSym(hn, nil, env, stbl)
				if (!(tmod == nil)) {
					return alGet(ptmap, alCat(tmod, "/", stringDowncase(mem)))
				} else {
					low := stringDowncase(hn)
					h1 := func() any { if (cm == nil) { return nil }; return alGet(ptmap, alCat(cm, "/", low)) }()
					if (!(h1 == nil)) {
						return h1
					} else {
						return alGet(ptmap, low)
					}
				}
			}
		}
	}()
	vals0 := func() any {
		if (entry == nil) {
			return xarCppRenderExprList(args, env, stbl, nil)
		} else {
			tyEnv := xarCppEnvForCalleeMod(env, alAt(entry, 0), stbl)
			return xarCppRenderCallArgs(args, alAt(entry, 2), alAt(entry, 1), env, tyEnv, stbl, nil)
		}
	}()
	vals := xarCppPackArgs(vals0, xarVarfnCallK(hn, env, stbl, "cpp"))
	return xarFmtDelim(alCat(fn, "("), ")", vals, "  ", nil, 88)
}

// Render an indexed lookup (`at`/`vec-ref`/`nth`), emitting compile-time `al_at_c<K>(c)` for non-negative integer literals (supporting `std::tuple`).
func xarCppRenderIndexCall(fnDyn any, cAst any, iAst any, env any, stbl any) any {
	cs := xarCppRenderExpr(cAst, env, stbl)
	if (numberp(iAst) && (iAst >= 0) && (iAst <= 64)) {
		return alCat("al_at_c<", alStr(iAst), ">(", cs, ")")
	} else {
		return alCat(fnDyn, "(", cs, ", ", xarCppRenderExpr(iAst, env, stbl), ")")
	}
}

// Dispatch symbol-headed call expressions to C++20 special forms, infix operators, runtime helpers, ADT constructors, or function calls.
func xarCppRenderBuiltinExpr(expr any, env any, stbl any) any {
	hd := alHead(expr)
	args := alTail(expr)
	hn := alStr(hd)
	n := xarProperListLen(args)
	if ((!alTruthy(xarCppSpecialHeadP(hn))) && (!(alGet(xarEnvRmap(env), hn) == nil))) {
		return xarCppRenderUserCall(hn, args, env, stbl)
	} else if alEqual(hn, "quote") {
		if pairp(args) {
			return xarCppRenderQuote(alHead(args))
		} else {
			return "nullptr"
		}
	} else if alEqual(hn, "quasiquote") {
		if pairp(args) {
			return alCat("al_quasiquote(", xarCppRenderQq(alHead(args), env, stbl, 1), ")")
		} else {
			return "nullptr"
		}
	} else if (alEqual(hn, "unquote") && (n == 1)) {
		return alCat("al_unquote(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "unquote-splicing") && (n == 1)) {
		return alCat("al_unquote_splice(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if alEqual(hn, "->>") {
		return xarCppRenderExpr(xarDesugarThread(args, env), env, stbl)
	} else if alEqual(hn, "__xa_vec_lit") {
		return xarFmtDelim(
			"std::vector<AlVal>{",
			"}",
			xarCppRenderExprList(args, env, stbl, nil),
			"  ",
			true,
			88,
		)
	} else if alTruthy(xarStrEq2(hn, "and", "or")) {
		return xarCppRenderAndor(hn, args, env, stbl)
	} else if (alEqual(hn, "eq") && (n == 2)) {
		return alCat("al_eq(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "equal") && (n == 2)) {
		return alCat("al_equal(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alTruthy(xarStrEq2(hn, "fxnot", "bit-not")) && (n == 1)) {
		return alCat("(~", xarCppWrapRecv(xarCppRenderExpr(alHead(args), env, stbl)), ")")
	} else if alTruthy(xarCppInfixOp(hn)) {
		return xarCppRenderInfix(hn, args, env, stbl)
	} else if (alEqual(hn, "not") && (n == 1)) {
		return xarCppRenderCond(expr, env, stbl)
	} else if (alEqual(hn, "null") && (n == 1)) {
		arg := alHead(args)
		return alCat(func() any { if alTruthy(xarCppExprIsListP(arg, env, stbl)) { return "al_list_empty(" }; return "al_is_null(" }(), xarCppRenderExpr(arg, env, stbl), ")")
	} else if (alEqual(hn, "if") && (n >= 2)) {
		aTh := alHead(alTail(args))
		aEl := func() any { if (n >= 3) { return alHead(alTail(alTail(args))) }; return nil }()
		c := xarCppRenderCond(alHead(args), env, stbl)
		th := xarCppRenderExpr(aTh, env, stbl)
		el := func() any { if (n >= 3) { return xarCppRenderExpr(aEl, env, stbl) }; return "nullptr" }()
		if (alTruthy(xarStrContainsP(c, "\n")) ||
			alTruthy(xarStrContainsP(th, "\n")) ||
			alTruthy(xarStrContainsP(el, "\n")) ||
			alTruthy(xarCppCompoundFormP(aTh)) ||
			alTruthy(xarCppCompoundFormP(aEl))) {
			return xarCppRenderIife(expr, env, stbl)
		} else if ((n >= 3) && alTruthy(xarCppTernarySameKindP(aTh, aEl, env, stbl))) {
			return alCat("(", c, " ? ", th, " : ", el, ")")
		} else {
			cap_2 := xarCppCapRef(stbl)
			return alCat("al_if(", c, ", ", cap_2, "() { return ", th, "; }, ", cap_2, "() { return ", el, "; })")
		}
	} else if ((alEqual(hn, "at") || alEqual(hn, "char-code-at") || alEqual(hn, "byte") || alEqual(hn, "elt")) &&
		(n == 2)) {
		return xarCppRenderIndexCall("al_at", alHead(args), alHead(alTail(args)), env, stbl)
	} else if (alEqual(hn, "char-code") && (n == 1)) {
		return alCat("al_at_c<0>(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "string-ref") && (n == 2)) {
		return alCat("al_string_ref(", xarCppRenderExpr(alHead(args), env, stbl), ", ", xarCppRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alEqual(hn, "nth") && (n == 2)) {
		return xarCppRenderIndexCall("al_nth", alHead(args), alHead(alTail(args)), env, stbl)
	} else if ((alEqual(hn, "vec-ref") ||
			alEqual(hn, "pvec-ref") ||
			alEqual(hn, "xa-pvec-ref") ||
			alEqual(hn, "i64-vec-ref") ||
			alEqual(hn, "f64-vec-ref") ||
			alEqual(hn, "f32-vec-ref") ||
			alEqual(hn, "i32-vec-ref") ||
			alEqual(hn, "u8-vec-ref")) &&
		(n == 2)) {
		return xarCppRenderIndexCall("al_vec_ref", alHead(args), alHead(alTail(args)), env, stbl)
	} else if (alEqual(hn, "i64-vec-from-list") && (n == 1)) {
		return alCat("al_i64_vec_from_list(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "f64-vec-from-list") && (n == 1)) {
		return alCat("al_f64_vec_from_list(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "f32-vec-from-list") && (n == 1)) {
		return alCat("al_f32_vec_from_list(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "i32-vec-from-list") && (n == 1)) {
		return alCat("al_i32_vec_from_list(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "u8-vec-from-list") && (n == 1)) {
		return alCat("al_u8_vec_from_list(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if ((alEqual(hn, "i64-vec-sum") ||
			alEqual(hn, "f64-vec-sum") ||
			alEqual(hn, "f32-vec-sum") ||
			alEqual(hn, "i32-vec-sum") ||
			alEqual(hn, "u8-vec-sum")) &&
		(n == 1)) {
		return alCat("al_vec_sum(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "i32-vec-make") && (n == 2)) {
		return alCat("al_i32_vec_make(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "i64-vec-make") && (n == 2)) {
		return alCat("al_i64_vec_make(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "f64-vec-make") && (n == 2)) {
		return alCat("al_f64_vec_make(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "f32-vec-make") && (n == 2)) {
		return alCat("al_f32_vec_make(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "u8-vec-make") && (n == 2)) {
		return alCat("al_u8_vec_make(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "vec-make") && (n == 2)) {
		return alCat("al_vec_make(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if ((alEqual(hn, "vec-set") ||
			alEqual(hn, "pvec-set") ||
			alEqual(hn, "i32-vec-set") ||
			alEqual(hn, "i64-vec-set") ||
			alEqual(hn, "f64-vec-set") ||
			alEqual(hn, "f32-vec-set") ||
			alEqual(hn, "u8-vec-set")) &&
		(n == 3)) {
		return alCat("al_vec_set(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if ((alEqual(hn, "vec-push") || alEqual(hn, "pvec-push")) && (n == 2)) {
		return alCat("al_vec_push(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if ((alEqual(hn, "i32-vec-dot") ||
			alEqual(hn, "i64-vec-dot") ||
			alEqual(hn, "f64-vec-dot") ||
			alEqual(hn, "f32-vec-dot")) &&
		(n == 2)) {
		return alCat("al_vec_dot(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "u8-vec-find") && (n == 3)) {
		return alCat("al_u8_vec_find(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-get", "get")) && (n == 2)) {
		return alCat("al_get(", xarCppRenderExpr(alHead(args), env, stbl), ", ", xarCppRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-get-or", "get-or")) && (n == 3)) {
		return alCat("al_map_get_or(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alTruthy(xarStrEq2(hn, "vec-get-or", "pvec-get-or")) && (n == 3)) {
		return alCat("al_vec_get_or(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "list-head-or") && (n == 2)) {
		return alCat("al_list_head_or(", xarCppRenderExpr(alHead(args), env, stbl), ", ", xarCppRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-has", "has")) && (n == 2)) {
		return alCat("al_has(", xarCppRenderExpr(alHead(args), env, stbl), ", ", xarCppRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-put", "put")) && (n == 3)) {
		return alCat("al_put(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-del", "del")) && (n == 2)) {
		return alCat("al_del(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "map-keys") && (n == 1)) {
		return alCat("al_map_keys(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "map-vals") && (n == 1)) {
		return alCat("al_map_vals(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if ((alEqual(hn, "slice") ||
			alEqual(hn, "substring") ||
			alEqual(hn, "sub") ||
			alEqual(hn, "vec-slice")) &&
		(n == 3)) {
		return alCat("al_sub(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if ((alEqual(hn, "string-length") ||
			alEqual(hn, "vec-len") ||
			alEqual(hn, "pvec-len") ||
			alEqual(hn, "xa-pvec-len") ||
			alEqual(hn, "map-len") ||
			alEqual(hn, "length") ||
			alEqual(hn, "slice-len") ||
			alEqual(hn, "bytes-len") ||
			alEqual(hn, "i64-vec-len") ||
			alEqual(hn, "f64-vec-len") ||
			alEqual(hn, "f32-vec-len") ||
			alEqual(hn, "i32-vec-len") ||
			alEqual(hn, "u8-vec-len") ||
			alEqual(hn, "len")) &&
		(n == 1)) {
		return alCat("al_len(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if alTruthy(xarStrEq2(hn, "string-append", "cat")) {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		if (vals == nil) {
			return "std::string{}"
		} else if (alTail(vals) == nil) {
			return alHead(vals)
		} else {
			return alCat("al_cat(", stringJoin(vals, ", "), ")")
		}
	} else if ((alEqual(hn, "str") ||
			alEqual(hn, "number-to-string") ||
			alEqual(hn, "symbol-to-string") ||
			alEqual(hn, "f64->str") ||
			alEqual(hn, "f64-to-str")) &&
		(n == 1)) {
		return alCat("al_str(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alTruthy(xarStrEq2(hn, "string-to-symbol", "sym")) && (n == 1)) {
		return alCat("al_sym(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if ((alEqual(hn, "int") ||
			alEqual(hn, "string-to-number") ||
			alEqual(hn, "f64->int") ||
			alEqual(hn, "f64-to-int")) &&
		(n == 1)) {
		return alCat("al_int(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if ((alEqual(hn, "f64") || alEqual(hn, "int->f64") || alEqual(hn, "int-to-f64")) && (n == 1)) {
		return alCat("al_f64(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "pairp") && (n == 1)) {
		return alCat("al_is_pair(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if ((alEqual(hn, "vecp") ||
			alEqual(hn, "pvecp") ||
			alEqual(hn, "i64-vecp") ||
			alEqual(hn, "f64-vecp") ||
			alEqual(hn, "f32-vecp") ||
			alEqual(hn, "i32-vecp") ||
			alEqual(hn, "u8-vecp")) &&
		(n == 1)) {
		return alCat("al_is_vec(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "symbolp") && (n == 1)) {
		return alCat("al_is_sym(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "stringp") && (n == 1)) {
		return alCat("al_is_str(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "numberp") && (n == 1)) {
		return alCat("al_is_int(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "f64p") && (n == 1)) {
		return alCat("al_is_f64(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "mapp") && (n == 1)) {
		return alCat("al_is_map(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "listp") && (n == 1)) {
		return alCat("al_is_list(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "futurep") && (n == 1)) {
		return alCat("al_is_future(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "pidp") && (n == 1)) {
		return alCat("al_is_pid(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "fnp") && (n == 1)) {
		return alCat("al_is_fn(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "reverse") && (n == 1)) {
		return alCat("al_reverse(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "append") && (n >= 2)) {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return xarRenderHelperFold("al_append", alTail(vals), alHead(vals))
	} else if (alEqual(hn, "sha256") && (n == 1)) {
		return alCat("al_sha256(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "hmac-sha256") && (n == 2)) {
		return alCat("al_hmac_sha256(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "member") && (n == 2)) {
		return alCat("al_member(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "assoc") && (n == 2)) {
		return alCat("al_assoc(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "format-sexp") && (n == 1)) {
		return alCat("al_format_sexp(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "string-join") && (n == 2)) {
		return alCat("al_string_join(", xarCppRenderExpr(alHead(args), env, stbl), ", ", xarCppRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alEqual(hn, "string-downcase") && (n == 1)) {
		return alCat("al_string_downcase(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "string-find") && (n == 3)) {
		return alCat("al_string_find(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "string-eq-at") && (n == 3)) {
		return alCat("al_string_eq_at(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "bytes-concat") && (n == 1)) {
		return alCat("al_bytes_concat(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "bytes-byte") && (n == 1)) {
		return alCat("al_bytes_byte(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "bytes-find-byte") && (n == 3)) {
		return alCat("al_bytes_find_byte(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "bytes-skip-ws") && (n == 2)) {
		return alCat("al_bytes_skip_ws(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "bytes-scan-atom") && (n == 2)) {
		return alCat("al_bytes_scan_atom(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "bytes-u32-at") && (n == 2)) {
		return alCat("al_bytes_u32_at(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "bytes-u32") && (n == 1)) {
		return alCat("al_bytes_u32(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "bytes-u64") && (n == 1)) {
		return alCat("al_bytes_u64(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "bytes-u16") && (n == 1)) {
		return alCat("al_bytes_u16(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "bytes-i64") && (n == 1)) {
		return alCat("al_bytes_i64(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "bytes-write-file") && (n == 2)) {
		return alCat("al_bytes_write_file(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "bytes-read-file") && (n == 1)) {
		return alCat("al_bytes_read_file(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "xa-try") && (n == 1)) {
		return alCat("al_try(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "parse-lisp") && (n == 1)) {
		return alCat("al_parse_lisp(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if ((alEqual(hn, "try-parse-lisp") || alEqual(hn, "xa-std-parse-lisp-try")) && (n == 1)) {
		return alCat("al_try_parse_lisp(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if ((alEqual(hn, "read-file") || alEqual(hn, "mmap-file")) && (n == 1)) {
		return alCat("al_read_file(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "xa-jit-call") && (n >= 2)) {
		return alCat("al_jit_call(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "write-file") && (n == 2)) {
		return alCat("al_write_file(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "write-stdout") && (n == 1)) {
		return alCat("al_write_stdout(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "write-stderr") && (n == 1)) {
		return alCat("al_write_stderr(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "print-err") && (n == 1)) {
		return alCat("al_print_err(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "sys-exec") && (n == 2)) {
		return alCat("al_sys_exec(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "sys-time-ns") && (n == 0)) {
		return "al_sys_time_ns()"
	} else if (alEqual(hn, "sys-stat") && (n == 1)) {
		return alCat("al_sys_stat(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "sys-argv") && (n == 0)) {
		return "al_sys_argv()"
	} else if (alEqual(hn, "sys-env") && (n == 1)) {
		return alCat("al_sys_env(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "sys-mkdir") && (n == 1)) {
		return alCat("al_sys_mkdir(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "sys-unlink") && (n == 1)) {
		return alCat("al_sys_unlink(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "sys-rmdir") && (n == 1)) {
		return alCat("al_sys_rmdir(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "sys-exit") && (n == 1)) {
		return alCat("al_sys_exit(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "sys-getpid") && (n == 0)) {
		return "al_sys_getpid()"
	} else if (alEqual(hn, "sys-sleep-ms") && (n == 1)) {
		return alCat("al_sys_sleep_ms(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "self") && (n == 0)) {
		return "al_self()"
	} else if (alEqual(hn, "make-pid") && (n == 2)) {
		return alCat("al_make_pid(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "spawn") && (n >= 1)) {
		return alCat("al_spawn(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "send") && (n == 2)) {
		return alCat("al_send(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "recv") && (n == 0)) {
		return "al_recv()"
	} else if (alEqual(hn, "monitor") && (n == 1)) {
		return alCat("al_monitor(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "node-listen") && (n >= 1)) {
		return alCat("al_node_listen(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "node-connect") && (n >= 1)) {
		return alCat("al_node_connect(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "node-send") && (n >= 2)) {
		return alCat("al_node_send(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if ((alEqual(hn, "pmap") || alEqual(hn, "pmap-vec")) && (n == 2)) {
		return alCat("al_pmap(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "pfold") && (n == 3)) {
		return alCat("al_pfold(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "abs") && (n == 1)) {
		return alCat("al_abs(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "min") && (n == 2)) {
		return alCat("al_min(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "max") && (n == 2)) {
		return alCat("al_max(", stringJoin(xarCppRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "sqrt") && (n == 1)) {
		return alCat("al_sqrt(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "floor") && (n == 1)) {
		return alCat("al_floor(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "ceil") && (n == 1)) {
		return alCat("al_ceil(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "round") && (n == 1)) {
		return alCat("al_round(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "print") && (n == 1)) {
		return alCat("al_print(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "cons") && (n == 2)) {
		return alCat("al_cons(", xarCppRenderExpr(alHead(args), env, stbl), ", ", xarCppRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alEqual(hn, "car") && (n == 1)) {
		return alCat("al_head(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "cdr") && (n == 1)) {
		return alCat("al_tail(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "cadr") && (n == 1)) {
		return alCat("al_head(al_tail(", xarCppRenderExpr(alHead(args), env, stbl), "))")
	} else if (alEqual(hn, "cddr") && (n == 1)) {
		return alCat("al_tail(al_tail(", xarCppRenderExpr(alHead(args), env, stbl), "))")
	} else if (alEqual(hn, "caar") && (n == 1)) {
		return alCat("al_head(al_head(", xarCppRenderExpr(alHead(args), env, stbl), "))")
	} else if (alEqual(hn, "cdar") && (n == 1)) {
		return alCat("al_tail(al_head(", xarCppRenderExpr(alHead(args), env, stbl), "))")
	} else if (alEqual(hn, "caddr") && (n == 1)) {
		return alCat("al_head(al_tail(al_tail(", xarCppRenderExpr(alHead(args), env, stbl), ")))")
	} else if (alEqual(hn, "list") && (n == 0)) {
		return "nullptr"
	} else if alEqual(hn, "list") {
		return xarFmtDelim("al_list(", ")", xarCppRenderExprList(args, env, stbl, nil), "  ", nil, 88)
	} else if (alEqual(hn, "vec") || alEqual(hn, "pvec")) {
		return xarFmtDelim(
			"std::vector<AlVal>{",
			"}",
			xarCppRenderExprList(args, env, stbl, nil),
			"  ",
			true,
			88,
		)
	} else if (alEqual(hn, "make-map") && (n == 0)) {
		return "AlMap{}"
	} else if alEqual(hn, "map") {
		return xarCppRenderMapExpr(args, env, stbl)
	} else if (alEqual(hn, "funcall") && (n >= 1)) {
		f := xarCppWrapRecv(xarCppRenderExpr(alHead(args), env, stbl))
		vals0 := xarCppRenderExprList(alTail(args), env, stbl, nil)
		restVals := xarCppPackArgs(vals0, xarLamvarCallK(alHead(args), stbl))
		return alCat(f, "(", stringJoin(restVals, ", "), ")")
	} else if (alEqual(hn, "apply") && (n == 2)) {
		if (symbolp(alHead(args)) &&
			alEqual(alStr(alHead(args)), "vec") &&
			(alGet(xarEnvRmap(env), "vec") == nil)) {
			return alCat("al_vec_from_list(", xarCppRenderExpr(alHead(alTail(args)), env, stbl), ")")
		} else {
			return alCat("al_apply(", xarCppRenderExpr(alHead(args), env, stbl), ", ", xarCppRenderExpr(alHead(alTail(args)), env, stbl), ")")
		}
	} else if (alEqual(hn, "future") && (n >= 1)) {
		cap_2 := xarCppCapVal(stbl)
		stblIn := alPut(xarCppStblInFn(stbl), "__cpp_cur_ret_ty", nil)
		bstr := xarCppRenderStmts(args, "ret", 1, env, stblIn, nil, nil)
		return alCat("al_future(", cap_2, "() -> AlVal {\n", bstr, "})")
	} else if (alEqual(hn, "force") && (n == 1)) {
		return alCat("al_force(", xarCppRenderExpr(alHead(args), env, stbl), ")")
	} else if alEqual(hn, "values") {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		if (vals == nil) {
			return "nullptr"
		} else if (alTail(vals) == nil) {
			return alHead(vals)
		} else {
			return alCat("al_values(", stringJoin(vals, ", "), ")")
		}
	} else if alEqual(hn, "lambda") {
		if pairp(args) {
			return xarCppRenderLambdaExpr(alHead(args), alTail(args), env, stbl)
		} else {
			return xarCppRenderLambdaExpr(nil, nil, env, stbl)
		}
	} else if alEqual(hn, "catch-return") {
		cap_2 := xarCppCapRef(stbl)
		stblIn := alPut(xarCppStblInFn(stbl), "__cpp_cur_ret_ty", nil)
		bstr := xarCppRenderStmts(
			func() any { if (args == nil) { return []any{nil} }; return args }(),
			"ret",
			1,
			env,
			stblIn,
			nil,
			nil,
		)
		return alCat("al_catch_return(", cap_2, "() -> AlVal {\n", bstr, "})")
	} else if alEqual(hn, "return-val") {
		return alCat("al_return_val(", func() any { if (args == nil) { return "nullptr" }; return xarCppRenderExpr(alHead(args), env, stbl) }(), ")")
	} else if alEqual(hn, "error") {
		vals := xarCppRenderExprList(args, env, stbl, nil)
		return alCat("al_error(", alListHeadOr(vals, "\"error\""), ")")
	} else if (alEqual(hn, "let") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "setq") ||
		alEqual(hn, "while")) {
		return xarCppRenderIife(expr, env, stbl)
	} else if alTruthy(xarAdtCtorHeadP(hn, env, stbl)) {
		return xarCppRenderAdtLit(hn, args, env, stbl)
	} else {
		accHit := func() any { if (n == 1) { return xarCppTryStructAcc(hn, alHead(args), env, stbl) }; return nil }()
		if (!(accHit == nil)) {
			return accHit
		} else {
			predHit := func() any { if (n == 1) { return xarCppTryTypePred(hn, alHead(args), env, stbl) }; return nil }()
			if (!(predHit == nil)) {
				return predHit
			} else {
				return xarCppRenderUserCall(hn, args, env, stbl)
			}
		}
	}
}

// Render any Alien expression in value position to a C++20 expression string.
func xarCppRenderExpr(expr any, env any, stbl any) any {
	if (expr == nil) {
		return "nullptr"
	} else if (alEq(expr, true) && (alGet(xarEnvRmap(env), "t") == nil)) {
		return "true"
	} else if numberp(expr) {
		return xarCppIntLit(expr)
	} else if f64p(expr) {
		return xarCppF64Lit(expr)
	} else if stringp(expr) {
		return xarCppEscapeStr(expr)
	} else if symbolp(expr) {
		raw := alStr(expr)
		if (alTruthy(xarCppKeywordSymP(raw)) && (alGet(xarEnvRmap(env), raw) == nil)) {
			return alCat("al_sym(", xarCppEscapeStr(raw), ")")
		} else if ((alGet(xarEnvRmap(env), raw) == nil) && alTruthy(xarAdtZeroFieldInP(expr, env, stbl))) {
			return xarCppRenderAdtLit(raw, nil, env, stbl)
		} else {
			return xarCppEnvLookup(raw, env, stbl)
		}
	} else if vecp(expr) {
		return xarFmtDelim(
			"std::vector<AlVal>{",
			"}",
			xarCppRenderExprList(xarVecToList(expr), env, stbl, nil),
			"  ",
			true,
			88,
		)
	} else if pairp(expr) {
		hd := alHead(expr)
		if symbolp(hd) {
			return xarCppRenderBuiltinExpr(expr, env, stbl)
		} else {
			f := xarCppWrapRecv(xarCppRenderExpr(hd, env, stbl))
			vals := xarCppRenderExprList(alTail(expr), env, stbl, nil)
			return alCat(f, "(", stringJoin(vals, ", "), ")")
		}
	} else {
		return xarCppEscapeStr(formatSexp(expr))
	}
}

// Compile an `(or p1 p2 ...)` match pattern into a parenthesized C++20 `||` disjunction of sub-pattern predicates.
func xarCppPatOr(pats any, scrut any, env any, stbl any, acc any) any {
	if (pats == nil) {
		if (acc == nil) {
			return "false"
		} else {
			return alCat("(", stringJoin(reverse(acc), " || "), ")")
		}
	} else {
		return xarCppPatOr(
			alTail(pats),
			scrut,
			env,
			stbl,
			alCons(xarCppPatCond(alHead(pats), scrut, env, stbl), acc),
		)
	}
}

// Compile a fixed-length `(list ...)` match pattern into nested C++20 `al_is_pair`/`al_head`/`al_tail` checks.
func xarCppPatList(pats any, scrut any, env any, stbl any) any {
	if (pats == nil) {
		return alCat("al_is_null(", scrut, ")")
	} else {
		c0 := xarCppPatCond(alHead(pats), alCat("al_head(", scrut, ")"), env, stbl)
		c1 := xarCppPatList(alTail(pats), alCat("al_tail(", scrut, ")"), env, stbl)
		parts := func() any { if alEqual(c0, "true") { return []any{alCat("al_is_pair(", scrut, ")"), c1} }; return []any{alCat("al_is_pair(", scrut, ")"), c0, c1} }()
		return xarFmtBinChain(parts, "&&", "  ", 92)
	}
}

// Compile a `(vec ...)` match pattern into a C++20 `al_is_vec` + length check conjoined with element predicates.
func xarCppPatVec(pats any, idx any, n any, scrut any, env any, stbl any, acc any) any {
	if (pats == nil) {
		hdr := alCat("al_is_vec(", scrut, ") && (al_len(", scrut, ") == ", xarCppIntLit(n), ")")
		return alCat("(", stringJoin(alCons(hdr, reverse(acc)), " && "), ")")
	} else {
		return xarCppPatVec(
			alTail(pats),
			alWrap((idx + 1)),
			n,
			scrut,
			env,
			stbl,
			alCons(xarCppPatCond(alHead(pats), alCat("al_at_c<", alStr(idx), ">(", scrut, ")"), env, stbl), acc),
		)
	}
}

// Check whether a C++20 scrutinee variable has a known static struct type matching `sname`.
func xarCppScrutIsStructP(scrut any, sname any, stbl any) any {
	if (stbl == nil) {
		return nil
	} else {
		lt := alGet(stbl, alCat("__cpp_ltype_", scrut))
		return alAnd(
			stringp(lt),
			func() any {
				return alOr(
					alEqual(lt, sname),
					func() any {
						return alAnd((alLen(lt) > alLen(sname)), func() any { return stringEqAt(lt, 0, alCat(sname, "<")) })
					},
				)
			},
		)
	}
}

// Check whether a C++20 scrutinee variable has a known static `std::variant` ADT type owning variant `hn`.
func xarCppScrutIsVariantP(scrut any, hn any, env any, stbl any) any {
	if (stbl == nil) {
		return nil
	} else {
		ak, _bk, _m, _tm := xarResolveAdtVar(hn, env, stbl)
		adtTname := func() any { if (ak == nil) { return nil }; return alGet(stbl, alCat("__cpp_vowner_", ak)) }()
		lt := alGet(stbl, alCat("__cpp_ltype_", scrut))
		return alAnd(
			stringp(adtTname),
			func() any {
				return alAnd(
					stringp(lt),
					func() any {
						return alAnd(
							(!(alHas(stbl, alCat("__cpp_single_", ak)))),
							func() any {
								return xarCppTypeMatchesP(lt, adtTname)
							},
						)
					},
				)
			},
		)
	}
}

// Check whether an ADT variant belongs to a single-variant same-name ADT emitted as a concrete C++20 struct.
func xarCppSingleAdtP(hn any, env any, stbl any) any {
	ak, _bk, _m, _tm := xarResolveAdtVar(hn, env, stbl)
	return ((!(ak == nil)) && (!(stbl == nil)) && alHas(stbl, alCat("__cpp_single_", ak)))
}

// Resolve the C++20 struct/variant type name for a `match` pattern, propagating generic `<T>` arguments from scrutinee (or leaving bare template name for `al_get_if<V>`).
func xarCppPatStructName(hn any, scrut any, env any, stbl any, kw any) any {
	vname0 := xarCppAdtVname(hn, env, stbl, kw)
	ak, _bk, _m, _tm := xarResolveAdtVar(hn, env, stbl)
	adtTname := func() any { if ((!(ak == nil)) && (!(stbl == nil))) { return alGet(stbl, alCat("__cpp_vgeneric_", ak)) }; return nil }()
	lt := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__cpp_ltype_", scrut)) }()
	targs := func() any { if ((!(adtTname == nil)) && stringp(lt)) { return xarCppExtractTargsAny(lt, adtTname) }; return "" }()
	return alCat(vname0, targs)
}

// Format a C++20 field access over a pointer `v->field` or value `v.field`.
func xarCppFieldAccess(base any, isPtr any, rawField any, kw any) any {
	return alCat(base, func() any { if alTruthy(isPtr) { return "->" }; return "." }(), xarCppSanitizeIdent(rawField, kw))
}

// Test whether field `raw-field` on struct/variant `hn` was boxed in `AlBox<T>` during prescan.
func xarCppPatFieldBoxedP(hn any, rawField any, env any, stbl any) any {
	if ((stbl == nil) || (hn == nil)) {
		return nil
	} else {
		bx := alGet(stbl, "__cpp_acc_boxed")
		if (bx == nil) {
			return nil
		} else {
			flow := stringDowncase(rawField)
			cm := xarEnvCurmod(env)
			tmod, mem := xarResolveModSym(hn, true, env, stbl)
			base := func() any { if (!(tmod == nil)) { return alCat(tmod, "/", stringDowncase(mem), "-", flow) }; return alCat(stringDowncase(hn), "-", flow) }()
			cmKey := func() any { if ((!(tmod == nil)) || (cm == nil)) { return nil }; return alCat(cm, "/", base) }()
			return (alHas(bx, base) || ((!(cmKey == nil)) && alHas(bx, cmKey)))
		}
	}
}

// Compile struct/ADT pattern sub-patterns into C++20 field predicates over a bound pointer or direct struct.
func xarCppPatStructFieldsDirect(fields any, args any, base any, isPtr any, env any, stbl any, acc any) any {
	if ((fields == nil) || (args == nil)) {
		return reverse(acc)
	} else {
		facc := xarCppFieldAccess(base, isPtr, alStr(alHead(fields)), xarCppStblKw(stbl))
		sub := xarCppPatCond(alHead(args), facc, env, stbl)
		return xarCppPatStructFieldsDirect(
			alTail(fields),
			alTail(args),
			base,
			isPtr,
			env,
			stbl,
			func() any { if alEqual(sub, "true") { return acc }; return alCons(sub, acc) }(),
		)
	}
}

// Compile a nested struct/ADT variant pattern into a C++20 `al_get_if<T>` predicate conjoined with field predicates.
func xarCppPatStruct(hn any, fields any, args any, scrut any, env any, stbl any) any {
	kw := xarCppStblKw(stbl)
	sname := xarCppPatStructName(hn, scrut, env, stbl, kw)
	isSingle := xarCppSingleAdtP(hn, env, stbl)
	direct := alAnd(isSingle, func() any { return xarCppScrutIsStructP(scrut, sname, stbl) })
	useStd := xarCppScrutIsVariantP(scrut, hn, env, stbl)
	getExpr := func() any { if alTruthy(useStd) { return alCat("std::get_if<", sname, ">(&", scrut, ")") }; return alCat("al_get_if<", sname, ">(", scrut, ")") }()
	hdr := func() any { if alTruthy(direct) { return "true" }; return alCat("(", getExpr, " != nullptr)") }()
	base := func() any { if alTruthy(direct) { return scrut }; return alCat("(*", getExpr, ")") }()
	subs := xarCppPatStructFieldsDirect(fields, args, base, nil, env, stbl, nil)
	if (subs == nil) {
		return hdr
	} else if alTruthy(direct) {
		if (alTail(subs) == nil) {
			return alHead(subs)
		} else {
			return alCat("(", stringJoin(subs, " && "), ")")
		}
	} else {
		return alCat("(", stringJoin(alCons(hdr, subs), " && "), ")")
	}
}

// Compile a quoted literal pattern into a C++20 equality test.
func xarCppPatQuoteEq(q any, scrut any) any {
	if (q == nil) {
		return alCat("al_is_null(", scrut, ")")
	} else if alEq(q, true) {
		return alCat("al_eq(", scrut, ", true)")
	} else if (numberp(q) || alTruthy(xarFiniteF64P(q)) || stringp(q) || symbolp(q)) {
		return alCat("al_eq(", scrut, ", ", xarCppRenderQuote(q), ")")
	} else {
		return alCat("al_equal(", scrut, ", ", xarCppRenderQuote(q), ")")
	}
}

// Compile a single Alien `match` pattern into a C++20 boolean predicate expression over `scrut`, using `al_eq` for literal arms.
func xarCppPatCond(pat any, scrut any, env any, stbl any) any {
	nullFn := func() any { if ((!(stbl == nil)) && alTruthy(alGet(stbl, alCat("__cpp_is_list_", scrut)))) { return "al_list_empty(" }; return "al_is_null(" }()
	if (pat == nil) {
		return alCat(nullFn, scrut, ")")
	} else if alEq(pat, true) {
		return alCat("al_eq(", scrut, ", true)")
	} else if numberp(pat) {
		return alCat("al_eq(", scrut, ", ", xarCppIntLit(pat), ")")
	} else if f64p(pat) {
		if alTruthy(xarFiniteF64P(pat)) {
			return alCat("al_eq(", scrut, ", ", xarCppF64Lit(pat), ")")
		} else {
			return alCat("al_equal(", scrut, ", ", xarCppF64Lit(pat), ")")
		}
	} else if stringp(pat) {
		return alCat("al_equal(", scrut, ", ", xarCppEscapeStr(pat), ")")
	} else if symbolp(pat) {
		nm := alStr(pat)
		if alEqual(nm, "nil") {
			return alCat(nullFn, scrut, ")")
		} else if alEqual(nm, "t") {
			return alCat("al_eq(", scrut, ", true)")
		} else if alTruthy(xarCppKeywordSymP(nm)) {
			return alCat("al_eq(", scrut, ", al_sym(", xarCppEscapeStr(nm), "))")
		} else if alTruthy(xarAdtZeroFieldInP(pat, env, stbl)) {
			return xarCppPatStruct(nm, nil, nil, scrut, env, stbl)
		} else {
			return "true"
		}
	} else if (!pairp(pat)) {
		return "true"
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("quote"))) {
		if (alHead(alTail(pat)) == nil) {
			return alCat(nullFn, scrut, ")")
		} else {
			return xarCppPatQuoteEq(alHead(alTail(pat)), scrut)
		}
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return alCat("al_equal(", scrut, ", ", xarCppRenderQuote(pat), ")")
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if alEqual(hn, "or") {
			return xarCppPatOr(args, scrut, env, stbl, nil)
		} else if alEqual(hn, "cons") {
			if (xarProperListLen(args) == 2) {
				return alCat("(al_is_pair(", scrut, ") && ", xarCppPatCond(alHead(args), alCat("al_head(", scrut, ")"), env, stbl), " && ", xarCppPatCond(alHead(alTail(args)), alCat("al_tail(", scrut, ")"), env, stbl), ")")
			} else {
				return "false"
			}
		} else if alEqual(hn, "list") {
			return xarCppPatList(args, scrut, env, stbl)
		} else if alEqual(hn, "vec") {
			return xarCppPatVec(args, 0, xarProperListLen(args), scrut, env, stbl, nil)
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			return xarCppPatStruct(hn, xarStblGetFieldsIn(hn, env, stbl), args, scrut, env, stbl)
		} else {
			return "false"
		}
	} else {
		return "false"
	}
}

// Collect pattern variable bindings from a `(list ...)` pattern by walking nested `al_head`/`al_tail` accessors.
func xarCppPatCollectListBinds(pats any, access any, env any, stbl any, acc any) any {
	if (pats == nil) {
		return acc
	} else {
		return xarCppPatCollectListBinds(
			alTail(pats),
			alCat("al_tail(", access, ")"),
			env,
			stbl,
			xarCppPatCollectBinds(alHead(pats), alCat("al_head(", access, ")"), env, stbl, acc),
		)
	}
}

// Collect pattern variable bindings from a `(vec ...)` pattern using indexed `al_at_c<idx>(scrut)` accessors.
func xarCppPatCollectVecBinds(pats any, idx any, access any, env any, stbl any, acc any) any {
	if (pats == nil) {
		return acc
	} else {
		return xarCppPatCollectVecBinds(
			alTail(pats),
			alWrap((idx + 1)),
			access,
			env,
			stbl,
			xarCppPatCollectBinds(
				alHead(pats),
				alCat("al_at_c<", alStr(idx), ">(", access, ")"),
				env,
				stbl,
				acc,
			),
		)
	}
}

// Collect pattern variable bindings from struct/ADT fields over a bound pointer (`v->f`) or value (`v.f`), marking boxed fields.
func xarCppPatCollectStructBindsDirect(hn any, fields any, args any, base any, isPtr any, env any, stbl any, acc any) any {
	if ((fields == nil) || (args == nil)) {
		return acc
	} else {
		fraw := alStr(alHead(fields))
		facc := xarCppFieldAccess(base, isPtr, fraw, xarCppStblKw(stbl))
		p := alHead(args)
		acc2 := func() any {
			if (symbolp(p) &&
				(!(alEqual(alStr(p), "_"))) &&
				(!(alEqual(alStr(p), "nil"))) &&
				(!(alEqual(alStr(p), "t"))) &&
				(!alTruthy(xarCppKeywordSymP(alStr(p)))) &&
				(!(alTruthy(xarAdtZeroFieldInP(p, env, stbl))))) {
				return alCons([]any{p, facc, xarCppPatFieldBoxedP(hn, fraw, env, stbl)}, acc)
			} else {
				return xarCppPatCollectBinds(p, facc, env, stbl, acc)
			}
		}()
		return xarCppPatCollectStructBindsDirect(
			hn,
			alTail(fields),
			alTail(args),
			base,
			isPtr,
			env,
			stbl,
			acc2,
		)
	}
}

// Walk a `match` pattern and accumulate `#(var access-expr is-boxed)` triples for every non-wildcard pattern variable.
func xarCppPatCollectBinds(pat any, access any, env any, stbl any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		nm := alStr(pat)
		if (alEqual(nm, "_") ||
			alEqual(nm, "nil") ||
			alEqual(nm, "t") ||
			alTruthy(xarCppKeywordSymP(nm)) ||
			alTruthy(xarAdtZeroFieldInP(pat, env, stbl))) {
			return acc
		} else {
			return alCons([]any{pat, access, nil}, acc)
		}
	} else if (!pairp(pat)) {
		return acc
	} else if (symbolp(alHead(pat)) &&
		(alEq(alHead(pat), alSym("quote")) ||
			alEq(alHead(pat), alSym("__xa_vec_lit")) ||
			alEq(alHead(pat), alSym("or")))) {
		return acc
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if (alEqual(hn, "cons") && (xarProperListLen(args) == 2)) {
			return xarCppPatCollectBinds(
				alHead(alTail(args)),
				alCat("al_tail(", access, ")"),
				env,
				stbl,
				xarCppPatCollectBinds(alHead(args), alCat("al_head(", access, ")"), env, stbl, acc),
			)
		} else if alEqual(hn, "list") {
			return xarCppPatCollectListBinds(args, access, env, stbl, acc)
		} else if alEqual(hn, "vec") {
			return xarCppPatCollectVecBinds(args, 0, access, env, stbl, acc)
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			sname := xarCppPatStructName(hn, access, env, stbl, xarCppStblKw(stbl))
			isSingle := xarCppSingleAdtP(hn, env, stbl)
			direct := alAnd(isSingle, func() any { return xarCppScrutIsStructP(access, sname, stbl) })
			useStd := xarCppScrutIsVariantP(access, hn, env, stbl)
			base := func() any {
				if alTruthy(direct) {
					return access
				} else if alTruthy(useStd) {
					return alCat("(*std::get_if<", sname, ">(&", access, "))")
				} else {
					return alCat("(*al_get_if<", sname, ">(", access, "))")
				}
			}()
			return xarCppPatCollectStructBindsDirect(
				hn,
				xarStblGetFieldsIn(hn, env, stbl),
				args,
				base,
				nil,
				env,
				stbl,
				acc,
			)
		} else {
			return acc
		}
	} else {
		return acc
	}
}

// Test whether raw symbol name starts with `_` (intentional unused binder convention) so C++20 emits `[[maybe_unused]]`.
func xarCppUnderPrefixedP(sym any) any {
	return alAnd(
		symbolp(sym),
		func() any {
			return func() any {
				s := alStr(sym)
				return ((alLen(s) > 1) && (alAt(s, 0) == 95))
			}()
		},
	)
}

// Emit pattern variable bindings for a C++20 `match` arm, unwrapping `AlBox<std::variant<...>>` via `al_unbox` and respecting `setq` mutability and `[[maybe_unused]]`.
func xarCppEmitPatBinds(bnds any, lvl any, env any, stbl any, bodyRefs any, acc any) (any, any, any) {
	if (bnds == nil) {
		return env, stbl, bytesConcat(reverse(acc))
	} else {
		b := alHead(bnds)
		sym := alAt(b, 0)
		rhs0 := alAt(b, 1)
		isBox := alAt(b, 2)
		rhs := func() any { if alTruthy(isBox) { return alCat("al_unbox(", rhs0, ")") }; return rhs0 }()
		pad := xarCppIndent(lvl)
		isMut := xarCppSymMutInP(sym, stbl)
		isUnused := alOr(
			xarCppUnderPrefixedP(sym),
			func() any {
				return ((!(bodyRefs == nil)) && symbolp(sym) && (!(alHas(bodyRefs, alStr(sym)))))
			},
		)
		muPfx := func() any { if alTruthy(isUnused) { return "[[maybe_unused]] " }; return "" }()
		cPfx := func() any { if alTruthy(isMut) { return "" }; return "const " }()
		nm, env2 := xarCppEnvAlloc(sym, env)
		stbl2 := func() any { if (alTruthy(isBox) && (!(stbl == nil))) { return alPut(stbl, alCat("__cpp_ltype_", nm), "AlBox<>") }; return stbl }()
		return xarCppEmitPatBinds(
			alTail(bnds),
			lvl,
			env2,
			stbl2,
			bodyRefs,
			alCons(alCat(pad, muPfx, cPfx, "auto ", nm, " = ", rhs, ";\n"), acc),
		)
	}
}

// Inspect whether a top-level `match` pattern is a direct struct or ADT variant pattern for `std::get_if`/`al_get_if`.
func xarCppMatchStructPatInfo(pat any, scrut any, env any, stbl any) any {
	kw := xarCppStblKw(stbl)
	if (symbolp(pat) && alTruthy(xarAdtZeroFieldInP(pat, env, stbl))) {
		hn := alStr(pat)
		sname := xarCppPatStructName(hn, scrut, env, stbl, kw)
		isSingle := xarCppSingleAdtP(hn, env, stbl)
		direct := alAnd(isSingle, func() any { return xarCppScrutIsStructP(scrut, sname, stbl) })
		useStd := xarCppScrutIsVariantP(scrut, hn, env, stbl)
		return alValues(true, hn, sname, nil, nil, direct, useStd)
	} else if (pairp(pat) && symbolp(alHead(pat)) && alTruthy(xarStblHasInP(alStr(alHead(pat)), env, stbl))) {
		hn := alStr(alHead(pat))
		sname := xarCppPatStructName(hn, scrut, env, stbl, kw)
		fields := xarStblGetFieldsIn(hn, env, stbl)
		isSingle := xarCppSingleAdtP(hn, env, stbl)
		direct := alAnd(isSingle, func() any { return xarCppScrutIsStructP(scrut, sname, stbl) })
		useStd := xarCppScrutIsVariantP(scrut, hn, env, stbl)
		return alValues(true, hn, sname, fields, alTail(pat), direct, useStd)
	} else {
		return alValues(nil, nil, nil, nil, nil, nil, nil)
	}
}

// Non-truncating whitespace flattener for inline C++20 guard lambdas that preserves spaces inside string literals.
func xarCppFlattenWsLoop(s any, i any, n any, seg any, inStr any, esc any, inWs any, acc any) any {
	if (i >= n) {
		acc2 := func() any { if ((!alTruthy(inWs)) && (i > seg)) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		acc3 := func() any { if (pairp(acc2) && alEqual(alHead(acc2), " ")) { return alTail(acc2) }; return acc2 }()
		return bytesConcat(reverse(acc3))
	} else {
		cc := alAt(s, i)
		if alTruthy(inStr) {
			if alTruthy(esc) {
				return xarCppFlattenWsLoop(s, alWrap((i + 1)), n, seg, true, nil, nil, acc)
			} else if (cc == 92) {
				return xarCppFlattenWsLoop(s, alWrap((i + 1)), n, seg, true, true, nil, acc)
			} else if (cc == 34) {
				return xarCppFlattenWsLoop(s, alWrap((i + 1)), n, seg, nil, nil, nil, acc)
			} else {
				return xarCppFlattenWsLoop(s, alWrap((i + 1)), n, seg, true, nil, nil, acc)
			}
		} else if (cc == 34) {
			return xarCppFlattenWsLoop(s, alWrap((i + 1)), n, seg, true, nil, nil, acc)
		} else if ((cc == 10) || (cc == 13)) {
			acc2 := func() any { if ((!alTruthy(inWs)) && (i > seg)) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			acc3 := func() any { if (alTruthy(inWs) || (acc2 == nil)) { return acc2 }; return alCons(" ", acc2) }()
			return xarCppFlattenWsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), nil, nil, true, acc3)
		} else if (alTruthy(inWs) && ((cc == 32) || (cc == 9))) {
			return xarCppFlattenWsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), nil, nil, true, acc)
		} else {
			return xarCppFlattenWsLoop(
				s,
				alWrap((i + 1)),
				n,
				func() any { if alTruthy(inWs) { return i }; return seg }(),
				nil,
				nil,
				nil,
				acc,
			)
		}
	}
}

// Flatten multi-line C++20 statements onto a single line without any length truncation.
func xarCppFlattenWs(s any) any {
	return xarCppFlattenWsLoop(s, 0, alLen(s), 0, nil, nil, true, nil)
}

// Render a `:when` guard expression with pattern bindings available inside a non-truncating C++20 IIFE predicate.
func xarCppRenderGuardWithBinds(guard any, bnds any, env any, stbl any) any {
	if (bnds == nil) {
		return xarCppRenderCond(guard, env, stbl)
	} else {
		grefs := xarCppCollectFormRefs(guard, map[any]any{})
		cap_2 := xarCppCapRef(stbl)
		stblIn := xarCppStblInFn(stbl)
		env2, stbl2, bndS := xarCppEmitPatBinds(bnds, 0, env, stblIn, grefs, nil)
		gstr := xarCppRenderCond(guard, env2, stbl2)
		return alCat(cap_2, "() -> bool { ", xarCppFlattenWs(bndS), " return ", gstr, "; }()")
	}
}

// Emit a C++20 fallback statement when a `match`, `cond`, or `if` block ends without matching in return mode.
func xarCppEmitNilFallback(mode any, lvl any, env any, stbl any, _multiRet any) any {
	pad := xarCppIndent(lvl)
	rty0 := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__cpp_cur_ret_ty") }()
	rty := xarCppResolveAlias(rty0, env, stbl)
	if alEqual(mode, "void") {
		return ""
	} else if (stringp(rty) && alTruthy(stringEqAt(rty, 0, "std::optional<"))) {
		return alCat(pad, "return std::nullopt;\n")
	} else if (stringp(rty) && alEqual(rty, "bool")) {
		return alCat(pad, "return false;\n")
	} else if alEqual(mode, "ret-typed") {
		return alCat(pad, "return {};\n")
	} else {
		return alCat(pad, "return nullptr;\n")
	}
}

// Emit C++20 `if` arms for expanded alternatives of a guarded `(or ...)` pattern.
func xarCppRenderMatchOrGuarded(scrut any, alts any, guard any, body any, rem any, mode any, lvl any, env any, stbl any, first any, isAdt any, multiRet any, doneVar any, prevConds any, acc any) any {
	if (alts == nil) {
		acc2 := func() any { if alTruthy(first) { return acc }; return alCons(alCat(xarCppIndent(lvl), "}\n"), acc) }()
		return xarCppRenderMatchClausesLoop(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, doneVar, acc2)
	} else {
		pat := alHead(alts)
		isWild := alOr(
			alEq(pat, alSym("_")),
			func() any {
				return alAnd(isAdt, func() any { return alEq(pat, true) })
			},
		)
		condBase := func() any { if alTruthy(isWild) { return "true" }; return xarCppPatCond(pat, scrut, env, stbl) }()
		baseTrue := alEqual(condBase, "true")
		pad := xarCppIndent(lvl)
		bnds := func() any { if alTruthy(isWild) { return nil }; return reverse(xarCppPatCollectBinds(pat, scrut, env, stbl, nil)) }()
		brefs := xarCppCollectFormRefs(body, map[any]any{})
		env2, stbl2, bndS := xarCppEmitPatBinds(bnds, alWrap((lvl + 1)), env, stbl, brefs, nil)
		gstr := xarCppRenderGuardWithBinds(guard, bnds, env, stbl)
		c1 := func() any { if alTruthy(baseTrue) { return gstr }; return alCat(condBase, " && ", gstr) }()
		c2 := xarPrependPrevNegs(prevConds, c1, "go")
		c3 := func() any { if (doneVar == nil) { return c2 }; return alCat("!", doneVar, " && (", c2, ")") }()
		condS := xarIndentCont(c3, pad)
		mark := func() any { if (doneVar == nil) { return "" }; return alCat(xarCppIndent(alWrap((lvl + 1))), doneVar, " = true;\n") }()
		bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 1)), env2, stbl2, multiRet, nil)
		hdr := alCat(pad, func() any { if alTruthy(first) { return "if (" }; return "} else if (" }(), condS, ") {\n")
		return xarCppRenderMatchOrGuarded(
			scrut,
			alTail(alts),
			guard,
			body,
			rem,
			mode,
			lvl,
			env,
			stbl,
			nil,
			isAdt,
			multiRet,
			doneVar,
			alCons(condBase, prevConds),
			alCons(bstr, alCons(mark, alCons(bndS, alCons(hdr, acc)))),
		)
	}
}

// Check whether any clause in a `match` clause list carries a `:when` guard (used to add `done` flag in void mode).
func xarCppMatchHasGuardP(clauses any) any {
	if (clauses == nil) {
		return nil
	} else if (!pairp(alHead(clauses))) {
		return xarCppMatchHasGuardP(alTail(clauses))
	} else {
		_p, hasG, _g, _b := xarSplitMatchClause(alHead(clauses))
		if alTruthy(hasG) {
			return true
		} else {
			return xarCppMatchHasGuardP(alTail(clauses))
		}
	}
}

// Emit sequential C++20 `if` blocks for `match` clauses using `std::get_if<...>(&scrut)` / `al_get_if<...>(scrut)`.
func xarCppRenderMatchClausesLoop(scrut any, clauses any, mode any, lvl any, env any, stbl any, isAdt any, multiRet any, doneVar any, acc any) any {
	if (clauses == nil) {
		return bytesConcat(reverse(alCons(xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet), acc)))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarCppRenderMatchClausesLoop(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, doneVar, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			body := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			if alTruthy(xarPatHasOrBindsInP(pat, env, stbl)) {
				alts := xarPatExpandOrsIn(pat, env, stbl)
				if alTruthy(hasG) {
					return xarCppRenderMatchOrGuarded(
						scrut,
						alts,
						guard,
						body,
						rem,
						mode,
						lvl,
						env,
						stbl,
						true,
						isAdt,
						multiRet,
						doneVar,
						nil,
						acc,
					)
				} else {
					return xarCppRenderMatchClausesLoop(
						scrut,
						xarOrPlainClauses(alts, body, rem),
						mode,
						lvl,
						env,
						stbl,
						isAdt,
						multiRet,
						doneVar,
						acc,
					)
				}
			} else {
				isWild := alOr(
					alEq(pat, alSym("_")),
					func() any {
						return alAnd(isAdt, func() any { return alEq(pat, true) })
					},
				)
				pad := xarCppIndent(lvl)
				pad1 := xarCppIndent(alWrap((lvl + 1)))
				pad2 := xarCppIndent(alWrap((lvl + 2)))
				mark1 := func() any { if (doneVar == nil) { return "" }; return alCat(pad1, doneVar, " = true;\n") }()
				mark2 := func() any { if (doneVar == nil) { return "" }; return alCat(pad2, doneVar, " = true;\n") }()
				donePfx := func() any { if (doneVar == nil) { return "" }; return alCat("!", doneVar, " && ") }()
				brefs := func() any {
					if alTruthy(isWild) {
						return map[any]any{}
					} else if alTruthy(hasG) {
						return xarCppCollectFormRefs(guard, xarCppCollectFormRefs(body, map[any]any{}))
					} else {
						return xarCppCollectFormRefs(body, map[any]any{})
					}
				}()
				isSp, spHn, sname, fields, pargs, direct, useStd := func() any { if alTruthy(isWild) { return alValues(nil, nil, nil, nil, nil, nil, nil) }; return xarCppMatchStructPatInfo(pat, scrut, env, stbl) }()
				if alTruthy(isSp) {
					if alTruthy(direct) {
						subConds := xarCppPatStructFieldsDirect(fields, pargs, scrut, nil, env, stbl, nil)
						bnds := reverse(xarCppPatCollectStructBindsDirect(spHn, fields, pargs, scrut, nil, env, stbl, nil))
						if ((subConds == nil) && (!alTruthy(hasG)) && (doneVar == nil)) {
							env2, stbl2, bs0 := xarCppEmitPatBinds(bnds, lvl, env, stbl, brefs, nil)
							b0 := xarCppRenderStmts(body, mode, lvl, env2, stbl2, multiRet, nil)
							return bytesConcat(reverse(alCons(b0, alCons(bs0, acc))))
						} else {
							subC := func() any { if (subConds == nil) { return "true" }; return stringJoin(subConds, " && ") }()
							fullC := func() any {
								if (doneVar == nil) {
									return subC
								} else if alEqual(subC, "true") {
									return alCat("!", doneVar)
								} else {
									return alCat("!", doneVar, " && (", subC, ")")
								}
							}()
							env2, stbl2, bndS := xarCppEmitPatBinds(bnds, alWrap((lvl + 1)), env, stbl, brefs, nil)
							inner := func() any {
								if alTruthy(hasG) {
									gstr := xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(guard, env2, stbl2)), pad1)
									bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 2)), env2, stbl2, multiRet, nil)
									return alCat(bndS, pad1, "if (", gstr, ") {\n", mark2, bstr, pad1, "}\n")
								} else {
									return alCat(bndS, mark1, xarCppRenderStmts(body, mode, alWrap((lvl + 1)), env2, stbl2, multiRet, nil))
								}
							}()
							blk := alCat(pad, "if (", xarIndentCont(fullC, pad), ") {\n", inner, pad, "}\n")
							return xarCppRenderMatchClausesLoop(
								scrut,
								rem,
								mode,
								lvl,
								env,
								stbl,
								isAdt,
								multiRet,
								doneVar,
								alCons(blk, acc),
							)
						}
					} else {
						sv, envS := xarCppEnvAlloc(alSym("xar_v"), env)
						getCall := func() any { if alTruthy(useStd) { return alCat("std::get_if<", sname, ">(&", scrut, ")") }; return alCat("al_get_if<", sname, ">(", scrut, ")") }()
						subConds := xarCppPatStructFieldsDirect(fields, pargs, sv, true, env, stbl, nil)
						bnds := reverse(xarCppPatCollectStructBindsDirect(spHn, fields, pargs, sv, true, env, stbl, nil))
						needVoid := ((subConds == nil) && (bnds == nil))
						condTail := func() any {
							if ((doneVar == nil) && (subConds == nil)) {
								return ""
							} else if (subConds == nil) {
								return alCat("; !", doneVar, " && ", sv, " != nullptr")
							} else {
								return alCat("; ", donePfx, sv, " != nullptr && ", func() any { if (alTail(subConds) == nil) { return alHead(subConds) }; return alCat("(", stringJoin(subConds, " && "), ")") }())
							}
						}()
						hdr := alCat(pad, "if (const auto* ", sv, " = ", getCall, condTail, ") {\n")
						env2, stbl2, bndS := xarCppEmitPatBinds(bnds, alWrap((lvl + 1)), envS, stbl, brefs, nil)
						vvoid := func() any { if alTruthy(needVoid) { return alCat(pad1, "(void)", sv, ";\n") }; return "" }()
						inner := func() any {
							if alTruthy(hasG) {
								gstr := xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(guard, env2, stbl2)), pad1)
								bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 2)), env2, stbl2, multiRet, nil)
								return alCat(vvoid, bndS, pad1, "if (", gstr, ") {\n", mark2, bstr, pad1, "}\n")
							} else {
								return alCat(vvoid, bndS, mark1, xarCppRenderStmts(body, mode, alWrap((lvl + 1)), env2, stbl2, multiRet, nil))
							}
						}()
						blk := alCat(hdr, inner, pad, "}\n")
						return xarCppRenderMatchClausesLoop(
							scrut,
							rem,
							mode,
							lvl,
							env,
							stbl,
							isAdt,
							multiRet,
							doneVar,
							alCons(blk, acc),
						)
					}
				} else {
					condBase := func() any { if alTruthy(isWild) { return "true" }; return xarCppPatCond(pat, scrut, env, stbl) }()
					baseTrue := alEqual(condBase, "true")
					bnds := func() any { if alTruthy(isWild) { return nil }; return reverse(xarCppPatCollectBinds(pat, scrut, env, stbl, nil)) }()
					if (alTruthy(baseTrue) && (!alTruthy(hasG)) && (doneVar == nil)) {
						env2, stbl2, bs0 := xarCppEmitPatBinds(bnds, lvl, env, stbl, brefs, nil)
						b0 := xarCppRenderStmts(body, mode, lvl, env2, stbl2, multiRet, nil)
						return bytesConcat(reverse(alCons(b0, alCons(bs0, acc))))
					} else if (alTruthy(baseTrue) && (!alTruthy(hasG))) {
						env2, stbl2, bndS := xarCppEmitPatBinds(bnds, alWrap((lvl + 1)), env, stbl, brefs, nil)
						bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 1)), env2, stbl2, multiRet, nil)
						blk := alCat(pad, "if (!", doneVar, ") {\n", bndS, mark1, bstr, pad, "}\n")
						return bytesConcat(reverse(alCons(blk, acc)))
					} else if alTruthy(baseTrue) {
						env2, stbl2, bndS := xarCppEmitPatBinds(bnds, alWrap((lvl + 1)), env, stbl, brefs, nil)
						gstr := xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(guard, env2, stbl2)), pad1)
						bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 2)), env2, stbl2, multiRet, nil)
						blk := func() any { if (doneVar == nil) { return alCat(pad, "{\n", bndS, pad1, "if (", gstr, ") {\n", bstr, pad1, "}\n", pad, "}\n") }; return alCat(pad, "if (!", doneVar, ") {\n", bndS, pad1, "if (", gstr, ") {\n", mark2, bstr, pad1, "}\n", pad, "}\n") }()
						return xarCppRenderMatchClausesLoop(
							scrut,
							rem,
							mode,
							lvl,
							env,
							stbl,
							isAdt,
							multiRet,
							doneVar,
							alCons(blk, acc),
						)
					} else {
						fullC := func() any { if (doneVar == nil) { return condBase }; return alCat("!", doneVar, " && (", condBase, ")") }()
						env2, stbl2, bndS := xarCppEmitPatBinds(bnds, alWrap((lvl + 1)), env, stbl, brefs, nil)
						inner := func() any {
							if alTruthy(hasG) {
								gstr := xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(guard, env2, stbl2)), pad1)
								bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 2)), env2, stbl2, multiRet, nil)
								return alCat(bndS, pad1, "if (", gstr, ") {\n", mark2, bstr, pad1, "}\n")
							} else {
								return alCat(bndS, mark1, xarCppRenderStmts(body, mode, alWrap((lvl + 1)), env2, stbl2, multiRet, nil))
							}
						}()
						blk := alCat(pad, "if (", xarIndentCont(xarCppStripOuterParens(fullC), pad), ") {\n", inner, pad, "}\n")
						return xarCppRenderMatchClausesLoop(
							scrut,
							rem,
							mode,
							lvl,
							env,
							stbl,
							isAdt,
							multiRet,
							doneVar,
							alCons(blk, acc),
						)
					}
				}
			}
		}
	}
}

// Emit all clauses for a C++20 `match` statement, introducing a `done` flag when in void mode.
func xarCppRenderMatchClauses(scrut any, clauses any, mode any, lvl any, env any, stbl any, isAdt any, multiRet any) any {
	if (alEqual(mode, "void") && (pairp(alTail(clauses)) || alTruthy(xarCppMatchHasGuardP(clauses)))) {
		dv, env2 := xarCppEnvAlloc(alSym("xar_mdone"), env)
		return alCat(xarCppIndent(lvl), "bool ", dv, " = false;\n", xarCppRenderMatchClausesLoop(scrut, clauses, mode, lvl, env2, stbl, isAdt, multiRet, dv, nil))
	} else {
		return xarCppRenderMatchClausesLoop(scrut, clauses, mode, lvl, env, stbl, isAdt, multiRet, nil, nil)
	}
}

// Pre-scan an AST body once to collect every `(setq sym ...)` target symbol string into a HAMT map for O(1) mutability checks.
func xarCppCollectMuts(forms any, acc any) any {
	if (!pairp(forms)) {
		return acc
	} else {
		a := alHead(forms)
		if symbolp(a) {
			if (alEq(a, alSym("quote")) || alEq(a, alSym("quasiquote"))) {
				return acc
			} else if (alEq(a, alSym("setq")) && pairp(alTail(forms)) && symbolp(alHead(alTail(forms)))) {
				s := alStr(alHead(alTail(forms)))
				acc1 := func() any { if alHas(acc, s) { return acc }; return alPut(acc, s, true) }()
				return xarCppCollectMuts(alTail(alTail(forms)), acc1)
			} else {
				return xarCppCollectMuts(alTail(forms), acc)
			}
		} else if pairp(a) {
			return xarCppCollectMuts(alTail(forms), xarCppCollectMuts(a, acc))
		} else {
			return xarCppCollectMuts(alTail(forms), acc)
		}
	}
}

// O(1) mutability lookup against the function body's pre-scanned `setq` target map stored in `stbl`.
func xarCppSymMutInP(sym any, stbl any) any {
	return alAnd(
		symbolp(sym),
		func() any {
			return alAnd(
				(!(stbl == nil)),
				func() any {
					return func() any {
						m := alGet(stbl, "__cpp_muts")
						return ((!(m == nil)) && alHas(m, alStr(sym)))
					}()
				},
			)
		},
	)
}

// Emit a rendered C++20 expression as a `return expr;` statement or a void statement.
func xarCppEmitRetStr(s any, mode any, lvl any, _multiRet any) any {
	pad := xarCppIndent(lvl)
	s2 := xarIndentCont(s, pad)
	if alEqual(mode, "void") {
		return alCat(pad, "(void)(", s2, ");\n")
	} else {
		return alCat(pad, "return ", s2, ";\n")
	}
}

// Format a single C++20 local binding, widening mutable `nullptr` to `AlVal` and marking `_`-prefixed bindings `[[maybe_unused]]`.
func xarCppEmitLetLine(nm any, rstr any, tyS any, isMut any, isU any, isUnused any, pad any) any {
	r2 := xarIndentCont(rstr, pad)
	muPfx := func() any { if alTruthy(isUnused) { return "[[maybe_unused]] " }; return "" }()
	cPfx := func() any { if alTruthy(isMut) { return "" }; return "const " }()
	ucmt := func() any { if alTruthy(isU) { return " // !unique" }; return "" }()
	if alEqual(nm, "_") {
		return alCat(pad, "(void)(", r2, ");", ucmt, "\n")
	} else if (!(tyS == nil)) {
		return alCat(pad, muPfx, cPfx, tyS, " ", nm, " = ", r2, ";", ucmt, "\n")
	} else if (alTruthy(isMut) && alEqual(rstr, "nullptr")) {
		return alCat(pad, muPfx, "AlVal ", nm, " = nullptr;", ucmt, "\n")
	} else {
		return alCat(pad, muPfx, cPfx, "auto ", nm, " = ", r2, ";", ucmt, "\n")
	}
}

// Check whether an expression is a call to a prescanned `-> (? T)` function so unannotated `let` bindings track `std::optional<>` for narrowing.
func xarCppExprIsOptCallP(e any, env any, stbl any) any {
	if ((stbl == nil) || (!(pairp(e) && symbolp(alHead(e))))) {
		return nil
	} else {
		ofns := alGet(stbl, "__cpp_fn_opt")
		if (ofns == nil) {
			return nil
		} else {
			hn := alStr(alHead(e))
			cm := xarEnvCurmod(env)
			low := stringDowncase(hn)
			return (((!(cm == nil)) && alHas(ofns, alCat(cm, "/", low))) || alHas(ofns, low))
		}
	}
}

// Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh C++20 names.
func xarCppLetPrepLoop(bnds any, _body any, outerEnv any, env any, stbl any, acc any) (any, any, any) {
	if (bnds == nil) {
		return reverse(acc), env, stbl
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		sym, hasTy, ty := xarSplitLetLhs(lhs)
		tyS := func() any { if alTruthy(hasTy) { return xarCppRenderType(ty, xarEnvKw(env), outerEnv, stbl) }; return nil }()
		rstr := func() any { if (!(tyS == nil)) { return xarCppRenderTypedExpr(rhs, tyS, outerEnv, stbl) }; return xarCppRenderExpr(rhs, outerEnv, stbl) }()
		isMut := xarCppSymMutInP(sym, stbl)
		isU := alAnd(hasTy, func() any { return xarTyIsUniqueP(ty) })
		isUnused := xarCppUnderPrefixedP(sym)
		isBx := alAnd((tyS == nil), func() any { return xarCppExprIsBoxedP(rhs, outerEnv, stbl) })
		isOpt := alAnd(
			(tyS == nil),
			func() any {
				return alAnd((!alTruthy(isBx)), func() any { return xarCppExprIsOptCallP(rhs, outerEnv, stbl) })
			},
		)
		isLst := func() any { if alTruthy(hasTy) { return xarCppAlienTyIsListP(ty, outerEnv, stbl) }; return xarCppExprIsListP(rhs, outerEnv, stbl) }()
		nm, env2 := xarCppEnvAllocWild(sym, env)
		stbl1 := func() any {
			if ((!(alEqual(nm, "_"))) && stringp(tyS) && (!(stbl == nil))) {
				return alPut(stbl, alCat("__cpp_ltype_", nm), tyS)
			} else if ((!(alEqual(nm, "_"))) && alTruthy(isBx) && (!(stbl == nil))) {
				return alPut(stbl, alCat("__cpp_ltype_", nm), "AlBox<>")
			} else if ((!(alEqual(nm, "_"))) && alTruthy(isOpt) && (!(stbl == nil))) {
				return alPut(stbl, alCat("__cpp_ltype_", nm), "std::optional<>")
			} else {
				return stbl
			}
		}()
		stbl2 := func() any { if ((!(alEqual(nm, "_"))) && alTruthy(isLst) && (!(stbl1 == nil))) { return alPut(stbl1, alCat("__cpp_is_list_", nm), true) }; return stbl1 }()
		return xarCppLetPrepLoop(
			alTail(bnds),
			_body,
			outerEnv,
			env2,
			stbl2,
			alCons([]any{nm, rstr, tyS, isMut, isU, isUnused}, acc),
		)
	}
}

// Emit prepared `let`/`par-let` variable declarations at the requested C++20 indentation level.
func xarCppEmitLetBnds(pbnds any, lvl any, acc any) any {
	if (pbnds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		b := alHead(pbnds)
		line := xarCppEmitLetLine(
			alAt(b, 0),
			alAt(b, 1),
			alAt(b, 2),
			alAt(b, 3),
			alAt(b, 4),
			alAt(b, 5),
			xarCppIndent(lvl),
		)
		return xarCppEmitLetBnds(alTail(pbnds), lvl, alCons(line, acc))
	}
}

// Emit sequential `let*` bindings in C++20, extending the lexical scope and local type table after each binding.
func xarCppLetstarEmitLoop(bnds any, _body any, lvl any, env any, stbl any, acc any) (any, any, any) {
	if (bnds == nil) {
		return env, stbl, bytesConcat(reverse(acc))
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		sym, hasTy, ty := xarSplitLetLhs(lhs)
		tyS := func() any { if alTruthy(hasTy) { return xarCppRenderType(ty, xarEnvKw(env), env, stbl) }; return nil }()
		rstr := func() any { if (!(tyS == nil)) { return xarCppRenderTypedExpr(rhs, tyS, env, stbl) }; return xarCppRenderExpr(rhs, env, stbl) }()
		isMut := xarCppSymMutInP(sym, stbl)
		isU := alAnd(hasTy, func() any { return xarTyIsUniqueP(ty) })
		isUnused := xarCppUnderPrefixedP(sym)
		isBx := alAnd((tyS == nil), func() any { return xarCppExprIsBoxedP(rhs, env, stbl) })
		isOpt := alAnd(
			(tyS == nil),
			func() any {
				return alAnd((!alTruthy(isBx)), func() any { return xarCppExprIsOptCallP(rhs, env, stbl) })
			},
		)
		isLst := func() any { if alTruthy(hasTy) { return xarCppAlienTyIsListP(ty, env, stbl) }; return xarCppExprIsListP(rhs, env, stbl) }()
		nm, env2 := xarCppEnvAllocWild(sym, env)
		stbl1 := func() any {
			if ((!(alEqual(nm, "_"))) && stringp(tyS) && (!(stbl == nil))) {
				return alPut(stbl, alCat("__cpp_ltype_", nm), tyS)
			} else if ((!(alEqual(nm, "_"))) && alTruthy(isBx) && (!(stbl == nil))) {
				return alPut(stbl, alCat("__cpp_ltype_", nm), "AlBox<>")
			} else if ((!(alEqual(nm, "_"))) && alTruthy(isOpt) && (!(stbl == nil))) {
				return alPut(stbl, alCat("__cpp_ltype_", nm), "std::optional<>")
			} else {
				return stbl
			}
		}()
		stbl2 := func() any { if ((!(alEqual(nm, "_"))) && alTruthy(isLst) && (!(stbl1 == nil))) { return alPut(stbl1, alCat("__cpp_is_list_", nm), true) }; return stbl1 }()
		line := xarCppEmitLetLine(nm, rstr, tyS, isMut, isU, isUnused, xarCppIndent(lvl))
		return xarCppLetstarEmitLoop(alTail(bnds), _body, lvl, env2, stbl2, alCons(line, acc))
	}
}

// Allocate unique C++20 target variable names for `mv-let`/`bind` structured bindings, tracking mutability and discarded `_` slots.
func xarCppMvletBindLoop(vars any, env any, stbl any, accN any, accM any, accU any, accDisc any) (any, any, any, any, any) {
	if (vars == nil) {
		return reverse(accN), reverse(accM), reverse(accU), reverse(accDisc), env
	} else {
		sym, _ht, _ty := xarSplitLetLhs(alHead(vars))
		isWild := (symbolp(sym) && alEqual(alStr(sym), "_"))
		allocSym := func() any { if alTruthy(isWild) { return alSym("xar_unused") }; return sym }()
		isMut := alAnd((!alTruthy(isWild)), func() any { return xarCppSymMutInP(sym, stbl) })
		isUn := alOr(isWild, func() any { return xarCppUnderPrefixedP(sym) })
		nm, env2 := xarCppEnvAlloc(allocSym, env)
		return xarCppMvletBindLoop(
			alTail(vars),
			env2,
			stbl,
			alCons(nm, accN),
			alCons(isMut, accM),
			alCons(isUn, accU),
			func() any { if alTruthy(isWild) { return alCons(nm, accDisc) }; return accDisc }(),
		)
	}
}

// Check whether any boolean in a list is truthy.
func xarCppAnyTrueP(xs any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(alHead(xs)) {
		return true
	} else {
		return xarCppAnyTrueP(alTail(xs))
	}
}

// Emit `(void)nm;` suppression lines for discarded `_` structured-binding slots so `-Werror=unused-variable` never triggers.
func xarCppEmitVoidLines(nms any, pad any, acc any) any {
	if (nms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarCppEmitVoidLines(alTail(nms), pad, alCons(alCat(pad, "(void)", alHead(nms), ";\n"), acc))
	}
}

// Emit individual `const auto v = e;` (or `auto v = e;`) bindings when `mv-let`/`bind` unpacks a direct `(values ...)` producer, evaluating any surplus values for side effects.
func xarCppEmitMvletDirect(nms any, muts any, unuses any, vars any, exprs any, pad any, acc any) any {
	if (exprs == nil) {
		return bytesConcat(reverse(acc))
	} else if (nms == nil) {
		return xarCppEmitMvletDirect(
			nil,
			nil,
			nil,
			nil,
			alTail(exprs),
			pad,
			alCons(alCat(pad, "(void)(", xarIndentCont(alHead(exprs), pad), ");\n"), acc),
		)
	} else {
		sym, _ht, _ty := xarSplitLetLhs(alHead(vars))
		isWild := (symbolp(sym) && alEqual(alStr(sym), "_"))
		e2 := xarIndentCont(alHead(exprs), pad)
		line := func() any {
			if alTruthy(isWild) {
				return alCat(pad, "(void)(", e2, ");\n")
			} else {
				mu := func() any { if alTruthy(alHead(unuses)) { return "[[maybe_unused]] " }; return "" }()
				cp := func() any { if alTruthy(alHead(muts)) { return "" }; return "const " }()
				if (alTruthy(alHead(muts)) && alEqual(alHead(exprs), "nullptr")) {
					return alCat(pad, mu, "AlVal ", alHead(nms), " = nullptr;\n")
				} else {
					return alCat(pad, mu, cp, "auto ", alHead(nms), " = ", e2, ";\n")
				}
			}
		}()
		return xarCppEmitMvletDirect(
			alTail(nms),
			alTail(muts),
			alTail(unuses),
			alTail(vars),
			alTail(exprs),
			pad,
			alCons(line, acc),
		)
	}
}

// Test whether `prod` is a scalar literal that can never evaluate to a multi-value `std::tuple`.
func xarCppScalarLitP(prod any) any {
	return ((prod == nil) || alEq(prod, true) || numberp(prod) || f64p(prod) || stringp(prod))
}

// Emit a C++20 `bind`/`mv-let` binding: 1-var `bind` unwraps `std::tuple` via `al_first_val` while passing scalars through, direct bindings for `(values ...)`, or structured binding with `setq` mutability.
func xarCppEmitMvlet(vars any, prod any, lvl any, env any, stbl any) any {
	pad := xarCppIndent(lvl)
	if ((vars == nil) || (!alTruthy(xarProperListP(vars)))) {
		return alValues(env, stbl, xarCppEmitRetStr(xarCppRenderExpr(prod, env, stbl), "void", lvl, nil))
	} else if (alTail(vars) == nil) {
		sym, hasTy, ty := xarSplitLetLhs(alHead(vars))
		tyS := func() any { if alTruthy(hasTy) { return xarCppRenderType(ty, xarEnvKw(env), env, stbl) }; return nil }()
		isMut := xarCppSymMutInP(sym, stbl)
		isU := alAnd(hasTy, func() any { return xarTyIsUniqueP(ty) })
		isUn := xarCppUnderPrefixedP(sym)
		nm, env2 := xarCppEnvAllocWild(sym, env)
		stbl2 := func() any { if ((!(alEqual(nm, "_"))) && stringp(tyS) && (!(stbl == nil))) { return alPut(stbl, alCat("__cpp_ltype_", nm), tyS) }; return stbl }()
		if (pairp(prod) && symbolp(alHead(prod)) && alEq(alHead(prod), alSym("values"))) {
			vargs := alTail(prod)
			e0 := func() any {
				if pairp(vargs) {
					if (!(tyS == nil)) {
						return xarCppRenderTypedExpr(alHead(vargs), tyS, env, stbl)
					} else {
						return xarCppRenderExpr(alHead(vargs), env, stbl)
					}
				} else if (!(tyS == nil)) {
					return xarCppRenderTypedExpr(nil, tyS, env, stbl)
				} else {
					return "nullptr"
				}
			}()
			extras := func() any {
				if (pairp(vargs) && pairp(alTail(vargs))) {
					return xarCppEmitMvletDirect(
						nil,
						nil,
						nil,
						nil,
						xarCppRenderExprList(alTail(vargs), env, stbl, nil),
						pad,
						nil,
					)
				} else {
					return ""
				}
			}()
			return alValues(env2, stbl2, alCat(xarCppEmitLetLine(nm, e0, tyS, isMut, isU, isUn, pad), extras))
		} else {
			rstr0 := func() any { if (!(tyS == nil)) { return xarCppRenderTypedExpr(prod, tyS, env, stbl) }; return xarCppRenderExpr(prod, env, stbl) }()
			noWrap := alOr(
				xarCppScalarLitP(prod),
				func() any {
					return (alEqual(rstr0, "{}") || alEqual(rstr0, "std::nullopt"))
				},
			)
			rstr := func() any { if alTruthy(noWrap) { return rstr0 }; return alCat("al_first_val(", rstr0, ")") }()
			return alValues(env2, stbl2, xarCppEmitLetLine(nm, rstr, tyS, isMut, isU, isUn, pad))
		}
	} else {
		nms, muts, unuses, discs, env2 := xarCppMvletBindLoop(vars, env, stbl, nil, nil, nil, nil)
		if (pairp(prod) &&
			symbolp(alHead(prod)) &&
			alEq(alHead(prod), alSym("values")) &&
			(xarProperListLen(alTail(prod)) >= xarProperListLen(nms))) {
			return alValues(env2, stbl, xarCppEmitMvletDirect(
				nms,
				muts,
				unuses,
				vars,
				xarCppRenderExprList(alTail(prod), env, stbl, nil),
				pad,
				nil,
			))
		} else {
			rawRhs := func() any { if alTruthy(xarCppCompoundFormP(prod)) { return xarCppRenderIifeRet(prod, xarCppTupleAlvalLoop(xarProperListLen(nms), nil), true, env, stbl) }; return xarCppRenderExpr(prod, env, stbl) }()
			rhs := xarIndentCont(rawRhs, pad)
			anyMut := xarCppAnyTrueP(muts)
			cPfx := func() any { if alTruthy(anyMut) { return "" }; return "const " }()
			voids := xarCppEmitVoidLines(discs, pad, nil)
			return alValues(env2, stbl, alCat(pad, cPfx, "auto [", stringJoin(nms, ", "), "] = ", rhs, ";\n", voids))
		}
	}
}

// Check whether an outer `(...)` pair spans the entire string `s` (matching depth stays > 0 until the final byte).
func xarCppWrappedParensLoop(s any, i any, last any, depth any, inStr any, esc any) any {
	if (i >= last) {
		return (depth == 1)
	} else {
		c := alAt(s, i)
		if alTruthy(inStr) {
			if alTruthy(esc) {
				return xarCppWrappedParensLoop(s, alWrap((i + 1)), last, depth, true, nil)
			} else if (c == 92) {
				return xarCppWrappedParensLoop(s, alWrap((i + 1)), last, depth, true, true)
			} else if (c == 34) {
				return xarCppWrappedParensLoop(s, alWrap((i + 1)), last, depth, nil, nil)
			} else {
				return xarCppWrappedParensLoop(s, alWrap((i + 1)), last, depth, true, nil)
			}
		} else if (c == 34) {
			return xarCppWrappedParensLoop(s, alWrap((i + 1)), last, depth, true, nil)
		} else if (c == 40) {
			return xarCppWrappedParensLoop(s, alWrap((i + 1)), last, alWrap((depth + 1)), nil, nil)
		} else if (c == 41) {
			nd := alWrap((depth - 1))
			if (nd <= 0) {
				return nil
			} else {
				return xarCppWrappedParensLoop(s, alWrap((i + 1)), last, nd, nil, nil)
			}
		} else {
			return xarCppWrappedParensLoop(s, alWrap((i + 1)), last, depth, nil, nil)
		}
	}
}

// Strip redundant outermost `(...)` around an `if`/`while` condition so Clang `-Werror=parentheses-equality` never triggers.
func xarCppStripOuterParens(s any) any {
	n := alLen(s)
	if ((n >= 2) &&
		(alAt(s, 0) == 40) &&
		(alAt(s, alWrap((n - 1))) == 41) &&
		alTruthy(xarCppWrappedParensLoop(s, 1, alWrap((n - 1)), 1, nil, nil))) {
		return xarCppStripOuterParens(alSub(s, 1, alWrap((n - 1))))
	} else {
		return s
	}
}

// Render nested `(if ...)` trees as flat C++20 `if (...) { ... } else if (...) { ... } else { ... }` chains.
func xarCppRenderIfChain(tst any, thn any, els any, mode any, lvl any, env any, stbl any, isFirst any, multiRet any, acc any) any {
	pad := xarCppIndent(lvl)
	cstr := xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(tst, env, stbl)), pad)
	hdr := alCat(pad, func() any { if alTruthy(isFirst) { return "if (" }; return "} else if (" }(), cstr, ") {\n")
	thnS := xarCppRenderStmts([]any{thn}, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
	acc1 := alCons(thnS, alCons(hdr, acc))
	if (pairp(els) &&
		symbolp(alHead(els)) &&
		alEq(alHead(els), alSym("if")) &&
		(xarProperListLen(alTail(els)) >= 2)) {
		ea := alTail(els)
		et := alHead(ea)
		eth := alHead(alTail(ea))
		eel := func() any { if pairp(alTail(alTail(ea))) { return alHead(alTail(alTail(ea))) }; return nil }()
		return xarCppRenderIfChain(et, eth, eel, mode, lvl, env, stbl, nil, multiRet, acc1)
	} else if ((els == nil) && alEqual(mode, "void")) {
		return bytesConcat(reverse(alCons(alCat(pad, "}\n"), acc1)))
	} else if ((els == nil) && alEqual(mode, "ret-typed")) {
		ehdr := alCat(pad, "} else {\n")
		return bytesConcat(reverse(alCons(alCat(pad, "}\n"), alCons(xarCppEmitNilFallback(mode, alWrap((lvl + 1)), env, stbl, multiRet), alCons(ehdr, acc1)))))
	} else {
		ehdr := alCat(pad, "} else {\n")
		elsS := xarCppRenderStmts([]any{els}, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
		return bytesConcat(reverse(alCons(alCat(pad, "}\n"), alCons(elsS, alCons(ehdr, acc1)))))
	}
}

// Render `(cond ...)` clauses as C++20 `if / else if / else` statements, preserving single-eval test-only clauses.
func xarCppRenderCondChain(clauses any, mode any, lvl any, env any, stbl any, isFirst any, multiRet any, acc any) any {
	if (clauses == nil) {
		if (!(alEqual(mode, "void"))) {
			pad := xarCppIndent(lvl)
			tail := func() any { if alTruthy(isFirst) { return xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet) }; return alCat(pad, "} else {\n", xarCppEmitNilFallback(mode, alWrap((lvl + 1)), env, stbl, multiRet), pad, "}\n") }()
			return bytesConcat(reverse(alCons(tail, acc)))
		} else if alTruthy(isFirst) {
			return bytesConcat(reverse(acc))
		} else {
			return bytesConcat(reverse(alCons(alCat(xarCppIndent(lvl), "}\n"), acc)))
		}
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarCppRenderCondChain(rem, mode, lvl, env, stbl, isFirst, multiRet, acc)
		} else {
			tst := alHead(cl)
			noBody := (alTail(cl) == nil)
			body := func() any { if alTruthy(noBody) { return []any{tst} }; return alTail(cl) }()
			isElse := ((alEq(tst, true) && (alGet(xarEnvRmap(env), "t") == nil)) ||
				(pairp(tst) && alEq(alHead(tst), alSym("quote")) && alEq(alHead(alTail(tst)), true)))
			pad := xarCppIndent(lvl)
			if alTruthy(isElse) {
				if alTruthy(isFirst) {
					return bytesConcat(reverse(alCons(xarCppRenderStmts(body, mode, lvl, env, stbl, multiRet, nil), acc)))
				} else {
					hdr := alCat(pad, "} else {\n")
					bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
					return bytesConcat(reverse(alCons(alCat(pad, "}\n"), alCons(bstr, alCons(hdr, acc)))))
				}
			} else if alTruthy(noBody) {
				cv, env2 := xarCppEnvAlloc(alSym("xar_cond"), env)
				tstr := xarIndentCont(xarCppRenderExpr(tst, env, stbl), pad)
				tchk := func() any { if alTruthy(xarCppExprIsListP(tst, env, stbl)) { return alCat("!al_list_empty(", cv, ")") }; return alCat("al_truthy(", cv, ")") }()
				hdr := alCat(pad, func() any { if alTruthy(isFirst) { return "if (" }; return "} else if (" }(), "const auto ", cv, " = ", tstr, "; ", tchk, ") {\n")
				bstr := xarCppEmitRetStr(cv, mode, alWrap((lvl + 1)), multiRet)
				return xarCppRenderCondChain(rem, mode, lvl, env2, stbl, nil, multiRet, alCons(bstr, alCons(hdr, acc)))
			} else {
				cstr := xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(tst, env, stbl)), pad)
				hdr := alCat(pad, func() any { if alTruthy(isFirst) { return "if (" }; return "} else if (" }(), cstr, ") {\n")
				bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
				return xarCppRenderCondChain(rem, mode, lvl, env, stbl, nil, multiRet, alCons(bstr, alCons(hdr, acc)))
			}
		}
	}
}

// Check whether every non-default key in a `(case ...)` clause list is a unique 64-bit integer safe for C++ `switch`.
func xarCppCaseKeysIntP(ks any, seen any) any {
	if (ks == nil) {
		return alValues(true, seen)
	} else if (!pairp(ks)) {
		return alValues(nil, seen)
	} else if (numberp(alHead(ks)) &&
		(alHead(ks) <= 9223372036854775807) &&
		(alHead(ks) >= -9223372036854775808) &&
		(!(alHas(seen, alStr(alHead(ks)))))) {
		return xarCppCaseKeysIntP(alTail(ks), alPut(seen, alStr(alHead(ks)), true))
	} else {
		return alValues(nil, seen)
	}
}

// Check whether all clauses in a `(case ...)` expression can be lowered to a native C++ `switch`.
func xarCppCaseAllIntP(clauses any, seen any, hasKey any) any {
	if (clauses == nil) {
		return hasKey
	} else {
		cl := alHead(clauses)
		if (!pairp(cl)) {
			return xarCppCaseAllIntP(alTail(clauses), seen, hasKey)
		} else {
			kpat := alHead(cl)
			if alTruthy(xarCaseDefaultP(kpat)) {
				return hasKey
			} else {
				keys := xarCaseKeys(kpat)
				ok, seen2 := xarCppCaseKeysIntP(keys, seen)
				if alTruthy(ok) {
					return xarCppCaseAllIntP(alTail(clauses), seen2, alOr(hasKey, func() any { return (!(keys == nil)) }))
				} else {
					return nil
				}
			}
		}
	}
}

// Emit `case K:` labels for a list of integer keys inside a C++20 `switch` statement.
func xarCppSwitchCaseLabels(ks any, pad any, acc any) any {
	if (!pairp(ks)) {
		return bytesConcat(reverse(acc))
	} else {
		return xarCppSwitchCaseLabels(
			alTail(ks),
			pad,
			alCons(alCat(pad, "case ", xarCppIntLit(alHead(ks)), ":\n"), acc),
		)
	}
}

// Split `(case ...)` clauses into non-default integer clauses and an optional default clause body.
func xarCppSplitCaseDefault(clauses any, acc any) (any, any, any) {
	if (clauses == nil) {
		return reverse(acc), nil, nil
	} else {
		cl := alHead(clauses)
		if (!pairp(cl)) {
			return xarCppSplitCaseDefault(alTail(clauses), acc)
		} else if alTruthy(xarCaseDefaultP(alHead(cl))) {
			return reverse(acc), true, func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
		} else {
			return xarCppSplitCaseDefault(alTail(clauses), alCons(cl, acc))
		}
	}
}

// Emit C++20 `switch` `case`/`default` arms with `{ ... break; }` scoping and optional `hit-var` tracking.
func xarCppRenderSwitchClausesOpt(clauses any, mode any, lvl any, env any, stbl any, hasDef any, multiRet any, hitVar any, emitBreakDef any, acc any) any {
	if (clauses == nil) {
		acc2 := func() any {
			if alTruthy(emitBreakDef) {
				return alCons(alCat(xarCppIndent(lvl), "default: break;\n"), acc)
			} else if ((!alTruthy(hasDef)) && (!(alEqual(mode, "void")))) {
				return alCons(alCat(xarCppIndent(lvl), "default: {\n", xarCppEmitNilFallback(mode, alWrap((lvl + 1)), env, stbl, multiRet), xarCppIndent(lvl), "}\n"), acc)
			} else {
				return acc
			}
		}()
		return bytesConcat(reverse(acc2))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarCppRenderSwitchClausesOpt(
				rem,
				mode,
				lvl,
				env,
				stbl,
				hasDef,
				multiRet,
				hitVar,
				emitBreakDef,
				acc,
			)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pad := xarCppIndent(lvl)
			pad1 := xarCppIndent(alWrap((lvl + 1)))
			keys := func() any { if alTruthy(isElse) { return nil }; return xarCaseKeys(kpat) }()
			if ((!alTruthy(isElse)) && (keys == nil)) {
				return xarCppRenderSwitchClausesOpt(
					rem,
					mode,
					lvl,
					env,
					stbl,
					hasDef,
					multiRet,
					hitVar,
					emitBreakDef,
					acc,
				)
			} else if (alTruthy(isElse) && alTruthy(hasDef)) {
				return xarCppRenderSwitchClausesOpt(
					nil,
					mode,
					lvl,
					env,
					stbl,
					hasDef,
					multiRet,
					hitVar,
					emitBreakDef,
					acc,
				)
			} else {
				lbl := func() any { if alTruthy(isElse) { return alCat(pad, "default: {\n") }; return alCat(xarCppSwitchCaseLabels(keys, pad, nil), pad, "{\n") }()
				mark := func() any { if (hitVar == nil) { return "" }; return alCat(pad1, hitVar, " = true;\n") }()
				bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
				brk := func() any { if alEqual(mode, "void") { return alCat(pad1, "break;\n") }; return "" }()
				arm := alCat(lbl, mark, bstr, brk, pad, "}\n")
				return xarCppRenderSwitchClausesOpt(
					func() any { if alTruthy(isElse) { return nil }; return rem }(),
					mode,
					lvl,
					env,
					stbl,
					alOr(hasDef, func() any { return isElse }),
					multiRet,
					hitVar,
					emitBreakDef,
					alCons(arm, acc),
				)
			}
		}
	}
}

// Build an `||`-joined C++20 equality test comparing `kv` against each non-integer `case` key.
func xarCppCaseIfCond(kv any, keys any, acc any) any {
	if (!pairp(keys)) {
		return stringJoin(reverse(acc), " || ")
	} else {
		return xarCppCaseIfCond(
			kv,
			alTail(keys),
			alCons(alCat("al_equal(", kv, ", ", xarCppRenderQuote(alHead(keys)), ")"), acc),
		)
	}
}

// Emit C++20 `if / else if / else` arms for `(case ...)` forms with symbol, string, or mixed keys.
func xarCppRenderCaseIfClauses(kv any, clauses any, mode any, lvl any, env any, stbl any, isFirst any, multiRet any, acc any) any {
	if (clauses == nil) {
		if (!(alEqual(mode, "void"))) {
			pad := xarCppIndent(lvl)
			tail := func() any { if alTruthy(isFirst) { return xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet) }; return alCat(pad, "} else {\n", xarCppEmitNilFallback(mode, alWrap((lvl + 1)), env, stbl, multiRet), pad, "}\n") }()
			return bytesConcat(reverse(alCons(tail, acc)))
		} else if alTruthy(isFirst) {
			return bytesConcat(reverse(acc))
		} else {
			return bytesConcat(reverse(alCons(alCat(xarCppIndent(lvl), "}\n"), acc)))
		}
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarCppRenderCaseIfClauses(kv, rem, mode, lvl, env, stbl, isFirst, multiRet, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pad := xarCppIndent(lvl)
			keys := func() any { if alTruthy(isElse) { return nil }; return xarCaseKeys(kpat) }()
			if ((!alTruthy(isElse)) && (keys == nil)) {
				return xarCppRenderCaseIfClauses(kv, rem, mode, lvl, env, stbl, isFirst, multiRet, acc)
			} else if alTruthy(isElse) {
				if alTruthy(isFirst) {
					return bytesConcat(reverse(alCons(xarCppRenderStmts(body, mode, lvl, env, stbl, multiRet, nil), acc)))
				} else {
					hdr := alCat(pad, "} else {\n")
					bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
					return bytesConcat(reverse(alCons(alCat(pad, "}\n"), alCons(bstr, alCons(hdr, acc)))))
				}
			} else {
				cstr := xarCppCaseIfCond(kv, keys, nil)
				hdr := alCat(pad, func() any { if alTruthy(isFirst) { return "if (" }; return "} else if (" }(), cstr, ") {\n")
				bstr := xarCppRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
				return xarCppRenderCaseIfClauses(
					kv,
					rem,
					mode,
					lvl,
					env,
					stbl,
					nil,
					multiRet,
					alCons(bstr, alCons(hdr, acc)),
				)
			}
		}
	}
}

// Check whether a `case` key expression is statically known to have a C++20 integral type (no `al_is_int` runtime guard needed).
func xarCppStaticIntKeyP(key any, kstr any, env any, stbl any) any {
	if numberp(key) {
		return true
	} else if (symbolp(key) && (!(stbl == nil))) {
		lt := xarCppResolveAlias(alGet(stbl, alCat("__cpp_ltype_", kstr)), env, stbl)
		return (alEqual(lt, "int64_t") ||
			alEqual(lt, "int32_t") ||
			alEqual(lt, "uint32_t") ||
			alEqual(lt, "uint64_t") ||
			alEqual(lt, "uint8_t"))
	} else {
		return nil
	}
}

// Render `(case ...)` as a native C++20 `switch` for integer keys (guarded by `al_is_int` on dynamic `AlVal` keys) or `if`/`else if`.
func xarCppRenderCaseStmt(key any, clauses any, mode any, lvl any, env any, stbl any, multiRet any) any {
	pad := xarCppIndent(lvl)
	pad1 := xarCppIndent(alWrap((lvl + 1)))
	kstr := xarIndentCont(xarCppRenderExpr(key, env, stbl), pad)
	kv, env2 := xarCppEnvAlloc(alSym("xar_case_k"), env)
	if alTruthy(xarCppCaseAllIntP(clauses, map[any]any{}, nil)) {
		if alTruthy(xarCppStaticIntKeyP(key, kstr, env, stbl)) {
			return alCat(pad, "const auto ", kv, " = ", kstr, ";\n", pad, "switch (al_int(", kv, ")) {\n", xarCppRenderSwitchClausesOpt(
				clauses,
				mode,
				alWrap((lvl + 1)),
				env2,
				stbl,
				nil,
				multiRet,
				nil,
				nil,
				nil,
			), pad, "}\n")
		} else {
			intCls, hasDef, defBody := xarCppSplitCaseDefault(clauses, nil)
			if alEqual(mode, "void") {
				if alTruthy(hasDef) {
					hv, env3 := xarCppEnvAlloc(alSym("xar_case_hit"), env2)
					return alCat(pad, "const auto ", kv, " = ", kstr, ";\n", pad, "bool ", hv, " = false;\n", pad, "if (al_is_int(", kv, ")) {\n", pad1, "switch (al_int(", kv, ")) {\n", xarCppRenderSwitchClausesOpt(
						intCls,
						mode,
						alWrap((lvl + 2)),
						env3,
						stbl,
						true,
						multiRet,
						hv,
						true,
						nil,
					), pad1, "}\n", pad, "}\n", pad, "if (!", hv, ") {\n", xarCppRenderStmts(defBody, mode, alWrap((lvl + 1)), env3, stbl, multiRet, nil), pad, "}\n")
				} else {
					return alCat(pad, "const auto ", kv, " = ", kstr, ";\n", pad, "if (al_is_int(", kv, ")) {\n", pad1, "switch (al_int(", kv, ")) {\n", xarCppRenderSwitchClausesOpt(
						intCls,
						mode,
						alWrap((lvl + 2)),
						env2,
						stbl,
						true,
						multiRet,
						nil,
						true,
						nil,
					), pad1, "}\n", pad, "}\n")
				}
			} else {
				return alCat(pad, "const auto ", kv, " = ", kstr, ";\n", pad, "if (al_is_int(", kv, ")) {\n", pad1, "switch (al_int(", kv, ")) {\n", xarCppRenderSwitchClausesOpt(
					intCls,
					mode,
					alWrap((lvl + 2)),
					env2,
					stbl,
					true,
					multiRet,
					nil,
					true,
					nil,
				), pad1, "}\n", pad, "}\n", func() any { if alTruthy(hasDef) { return xarCppRenderStmts(defBody, mode, lvl, env2, stbl, multiRet, nil) }; return xarCppEmitNilFallback(mode, lvl, env2, stbl, multiRet) }())
			}
		}
	} else {
		return alCat(pad, "const auto ", kv, " = ", kstr, ";\n", xarCppRenderCaseIfClauses(kv, clauses, mode, lvl, env2, stbl, true, multiRet, nil))
	}
}

// Render `(match ...)` in C++20 by binding the scrutinee once by value (`const auto`) and emitting `std::get_if`/`al_get_if` chains.
func xarCppRenderMatchStmt(scrut any, clauses any, mode any, lvl any, env any, stbl any, multiRet any) any {
	pad := xarCppIndent(lvl)
	sstr := xarIndentCont(xarCppRenderExpr(scrut, env, stbl), pad)
	isAdt := xarMatchAdtInP(clauses, env, stbl)
	mv, env2 := xarCppEnvAlloc(alSym("xar_m"), env)
	slt := func() any { if (symbolp(scrut) && (!(stbl == nil))) { return alGet(stbl, alCat("__cpp_ltype_", sstr)) }; return nil }()
	stbl1 := func() any { if stringp(slt) { return alPut(stbl, alCat("__cpp_ltype_", mv), slt) }; return stbl }()
	stbl2 := func() any { if ((!(stbl1 == nil)) && alTruthy(xarCppExprIsListP(scrut, env, stbl))) { return alPut(stbl1, alCat("__cpp_is_list_", mv), true) }; return stbl1 }()
	mstr := xarCppRenderMatchClauses(mv, clauses, mode, lvl, env2, stbl2, isAdt, multiRet)
	bindS := func() any { if (!(alTruthy(xarStrContainsP(mstr, mv)))) { return alCat(pad, "(void)(", sstr, ");\n") }; return alCat(pad, "const auto ", mv, " = ", sstr, ";\n") }()
	return alCat(bindS, mstr)
}

// Render `(recv-match ...)` in C++20 using `al_recv()` or `al_recv_timeout(...)`.
func xarCppRenderRecvMatchStmt(clauses any, mode any, lvl any, env any, stbl any, multiRet any) any {
	pcls, hasAfter, toE, abody := xarSplitRecvClauses(clauses, nil)
	pad := xarCppIndent(lvl)
	isAdt := xarMatchAdtInP(pcls, env, stbl)
	if (!alTruthy(hasAfter)) {
		mv, env2 := xarCppEnvAlloc(alSym("xar_msg"), env)
		return alCat(pad, "const auto ", mv, " = al_recv(); // recv-match\n", func() any { if (pcls == nil) { return xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet) }; return xarCppRenderMatchClauses(mv, pcls, mode, lvl, env2, stbl, isAdt, multiRet) }())
	} else {
		msgv, env1 := xarCppEnvAlloc(alSym("xar_msg"), env)
		mv, env2 := xarCppEnvAlloc(alSym("xar_m"), env1)
		tstr := xarCppRenderExpr(toE, env, stbl)
		pad1 := xarCppIndent(alWrap((lvl + 1)))
		astr := xarCppRenderStmts(abody, mode, alWrap((lvl + 1)), env1, stbl, multiRet, nil)
		mstr := func() any { if (pcls == nil) { return xarCppEmitNilFallback(mode, alWrap((lvl + 1)), env, stbl, multiRet) }; return xarCppRenderMatchClauses(mv, pcls, mode, alWrap((lvl + 1)), env2, stbl, isAdt, multiRet) }()
		return alCat(pad, "const auto ", msgv, " = al_recv_timeout(", tstr, "); // recv-match\n", pad, "if (al_is_null(", msgv, ")) {\n", astr, pad, "} else {\n", func() any { if (pcls == nil) { return "" }; return alCat(pad1, "const auto ", mv, " = al_at_c<1>(", msgv, ");\n") }(), mstr, pad, "}\n")
	}
}

// Render a sequence of Alien body forms into C++20 statements in `ret`, `ret-typed`, or `void` mode.
func xarCppRenderStmts(stmts any, mode any, lvl any, env any, stbl any, multiRet any, acc any) any {
	if (stmts == nil) {
		return bytesConcat(reverse(alCons(xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet), acc)))
	} else {
		cur := alHead(stmts)
		rem := alTail(stmts)
		if pairp(rem) {
			s1 := func() any {
				if alTruthy(xarStmtNeedsBlockP(cur, true)) {
					pad := xarCppIndent(lvl)
					return alCat(pad, "{\n", xarCppRenderStmts([]any{cur}, "void", alWrap((lvl + 1)), env, stbl, nil, nil), pad, "}\n")
				} else {
					return xarCppRenderStmts([]any{cur}, "void", lvl, env, stbl, nil, nil)
				}
			}()
			return xarCppRenderStmts(rem, mode, lvl, env, stbl, multiRet, alCons(s1, acc))
		} else if (pairp(cur) && symbolp(alHead(cur))) {
			hn := alStr(alHead(cur))
			args := alTail(cur)
			if alEqual(hn, "progn") {
				if (args == nil) {
					return bytesConcat(reverse(alCons(xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet), acc)))
				} else {
					return xarCppRenderStmts(args, mode, lvl, env, stbl, multiRet, acc)
				}
			} else if alEqual(hn, "with-arena") {
				pad := xarCppIndent(lvl)
				cbody := func() any { if (args == nil) { return []any{nil} }; return args }()
				return bytesConcat(reverse(alCons(alCat(pad, "// with-arena\n", xarCppRenderStmts(cbody, mode, lvl, env, stbl, multiRet, nil)), acc)))
			} else if (alTruthy(xarStrEq2(hn, "let", "par-let")) && pairp(args)) {
				bnds := alHead(args)
				body := func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }()
				isPar := alEqual(hn, "par-let")
				pad := xarCppIndent(lvl)
				if (!alTruthy(xarProperListP(bnds))) {
					return xarCppRenderStmts(body, mode, lvl, env, stbl, multiRet, acc)
				} else {
					pbnds, env2, stbl2 := xarCppLetPrepLoop(bnds, body, env, env, stbl, nil)
					cmt := func() any { if alTruthy(isPar) { return alCat(pad, "// par-let\n") }; return "" }()
					bstr := alCat(cmt, xarCppEmitLetBnds(pbnds, lvl, nil))
					return xarCppRenderStmts(body, mode, lvl, env2, stbl2, multiRet, alCons(bstr, acc))
				}
			} else if (alEqual(hn, "let*") && pairp(args)) {
				bnds := alHead(args)
				body := func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }()
				if (!alTruthy(xarProperListP(bnds))) {
					return xarCppRenderStmts(body, mode, lvl, env, stbl, multiRet, acc)
				} else {
					env2, stbl2, bstr := xarCppLetstarEmitLoop(bnds, body, lvl, env, stbl, nil)
					return xarCppRenderStmts(body, mode, lvl, env2, stbl2, multiRet, alCons(bstr, acc))
				}
			} else if (alTruthy(xarStrEq2(hn, "mv-let", "bind")) && pairp(args) && pairp(alTail(args))) {
				vars := alHead(args)
				prod := alHead(alTail(args))
				body := func() any { if (alTail(alTail(args)) == nil) { return []any{nil} }; return alTail(alTail(args)) }()
				env2, stbl2, bstr := xarCppEmitMvlet(vars, prod, lvl, env, stbl)
				return xarCppRenderStmts(body, mode, lvl, env2, stbl2, multiRet, alCons(bstr, acc))
			} else if alEqual(hn, "if") {
				n := xarProperListLen(args)
				if (n < 2) {
					return bytesConcat(reverse(alCons(xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet), acc)))
				} else {
					tst := alHead(args)
					thn := alHead(alTail(args))
					els := func() any { if (n >= 3) { return alHead(alTail(alTail(args))) }; return nil }()
					s := xarCppRenderIfChain(tst, thn, els, mode, lvl, env, stbl, true, multiRet, nil)
					return bytesConcat(reverse(alCons(s, acc)))
				}
			} else if alEqual(hn, "cond") {
				return bytesConcat(reverse(alCons(xarCppRenderCondChain(args, mode, lvl, env, stbl, true, multiRet, nil), acc)))
			} else if alEqual(hn, "->>") {
				return xarCppRenderStmts([]any{xarDesugarThread(args, env)}, mode, lvl, env, stbl, multiRet, acc)
			} else if (alEqual(hn, "case") && pairp(args)) {
				return bytesConcat(reverse(alCons(xarCppRenderCaseStmt(alHead(args), alTail(args), mode, lvl, env, stbl, multiRet), acc)))
			} else if (alEqual(hn, "match") && pairp(args)) {
				return bytesConcat(reverse(alCons(xarCppRenderMatchStmt(alHead(args), alTail(args), mode, lvl, env, stbl, multiRet), acc)))
			} else if (alEqual(hn, "recv-match") && pairp(args)) {
				return bytesConcat(reverse(alCons(xarCppRenderRecvMatchStmt(args, mode, lvl, env, stbl, multiRet), acc)))
			} else if alEqual(hn, "error") {
				pad := xarCppIndent(lvl)
				vals := xarCppRenderExprList(args, env, stbl, nil)
				argS := alListHeadOr(vals, "\"error\"")
				return bytesConcat(reverse(alCons(alCat(pad, "throw std::runtime_error(al_str(", argS, "));\n"), acc)))
			} else if (alEqual(hn, "setq") && (xarProperListLen(args) == 2) && symbolp(alHead(args))) {
				pad := xarCppIndent(lvl)
				vnm := xarCppEnvLookup(alStr(alHead(args)), env, stbl)
				val := xarIndentCont(xarCppRenderExpr(alHead(alTail(args)), env, stbl), pad)
				asgn := alCat(pad, vnm, " = ", val, ";\n")
				tail := func() any { if alEqual(mode, "void") { return "" }; return alCat(pad, "return ", vnm, ";\n") }()
				return bytesConcat(reverse(alCons(alCat(asgn, tail), acc)))
			} else if (alEqual(hn, "while") && pairp(args)) {
				pad := xarCppIndent(lvl)
				cstr := xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(alHead(args), env, stbl)), pad)
				bstr := xarCppRenderStmts(alTail(args), "void", alWrap((lvl + 1)), env, stbl, nil, nil)
				loopS := alCat(pad, "while (", cstr, ") {\n", bstr, pad, "}\n")
				tail := func() any { if alEqual(mode, "void") { return "" }; return xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet) }()
				return bytesConcat(reverse(alCons(alCat(loopS, tail), acc)))
			} else if alEqual(hn, "catch-return") {
				pad := xarCppIndent(lvl)
				cap_2 := xarCppCapRef(stbl)
				cbody := func() any { if (args == nil) { return []any{nil} }; return args }()
				stblAny := alPut(xarCppStblInFn(stbl), "__cpp_cur_ret_ty", nil)
				bstr := xarCppRenderStmts(cbody, "ret", alWrap((lvl + 1)), env, stblAny, nil, nil)
				call := alCat("al_catch_return(", cap_2, "() -> AlVal {\n", bstr, pad, "})")
				return bytesConcat(reverse(alCons(xarCppEmitRetStr(call, mode, lvl, multiRet), acc)))
			} else if alEqual(hn, "return-val") {
				pad := xarCppIndent(lvl)
				vstr := func() any { if (args == nil) { return "nullptr" }; return xarIndentCont(xarCppRenderExpr(alHead(args), env, stbl), pad) }()
				return bytesConcat(reverse(alCons(alCat(pad, "al_return_val(", vstr, ");\n"), acc)))
			} else if alEqual(hn, "values") {
				rtyCur := func() any { if ((!alTruthy(multiRet)) || (stbl == nil)) { return nil }; return xarCppResolveAlias(alGet(stbl, "__cpp_cur_ret_ty"), env, stbl) }()
				tupEts := xarCppTupleElemTys(rtyCur)
				vals := func() any { if (alTruthy(multiRet) && (!(tupEts == nil))) { return xarCppRenderTupleArgs(args, tupEts, env, stbl, nil) }; return xarCppRenderExprList(args, env, stbl, nil) }()
				n := xarProperListLen(vals)
				pad := xarCppIndent(lvl)
				if alEqual(mode, "void") {
					return bytesConcat(reverse(alCons(alCat(pad, "(void)al_values(", xarIndentCont(stringJoin(vals, ", "), pad), ");\n"), acc)))
				} else if (n == 0) {
					return bytesConcat(reverse(alCons(xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet), acc)))
				} else if (n == 1) {
					return bytesConcat(reverse(alCons(alCat(pad, "return ", xarIndentCont(alHead(vals), pad), ";\n"), acc)))
				} else if alTruthy(multiRet) {
					return bytesConcat(reverse(alCons(alCat(pad, "return std::make_tuple(", xarIndentCont(stringJoin(vals, ", "), pad), ");\n"), acc)))
				} else {
					return bytesConcat(reverse(alCons(alCat(pad, "return al_values(", xarIndentCont(stringJoin(vals, ", "), pad), ");\n"), acc)))
				}
			} else {
				estr := func() any { if alEqual(mode, "void") { return xarCppRenderExpr(cur, env, stbl) }; return xarCppRenderRetExpr(cur, env, stbl) }()
				return bytesConcat(reverse(alCons(xarCppEmitRetStr(estr, mode, lvl, multiRet), acc)))
			}
		} else {
			estr := func() any { if alEqual(mode, "void") { return xarCppRenderExpr(cur, env, stbl) }; return xarCppRenderRetExpr(cur, env, stbl) }()
			return bytesConcat(reverse(alCons(xarCppEmitRetStr(estr, mode, lvl, multiRet), acc)))
		}
	}
}

// Extract raw parameter name strings matching `xar-cpp-bind-params-loop` order (its `&rest` tail binds one name, macro or not) for unused-parameter detection.
func xarCppRawParamNamesLoop(ps any, isMacro any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (pairp(ps) && symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		if pairp(alTail(ps)) {
			sym, _ht, _ty, _hp, _pr := xarSplitTypedParam(alHead(alTail(ps)))
			return reverse(alCons(func() any { if symbolp(sym) { return alStr(sym) }; return "_" }(), acc))
		} else {
			return reverse(acc)
		}
	} else if pairp(ps) {
		sym, _ht, _ty, _hp, _pr := xarSplitTypedParam(alHead(ps))
		return xarCppRawParamNamesLoop(
			alTail(ps),
			isMacro,
			alCons(func() any { if symbolp(sym) { return alStr(sym) }; return "_" }(), acc),
		)
	} else if symbolp(ps) {
		return reverse(alCons(alStr(ps), acc))
	} else {
		return reverse(acc)
	}
}

// Check whether any type expression in a list mentions a template parameter in `tpset`.
func xarTyListMentionsTpsetP(xs any, tpset any) bool {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xarTyMentionsTpsetP(alHead(xs), tpset)) {
		return true
	} else {
		return xarTyListMentionsTpsetP(alTail(xs), tpset)
	}
}

// Check whether a raw type expression mentions any template type parameter in `tpset`, used by
// C++20 to wrap generic `std::function<...>` parameters in `std::type_identity_t<...>` so lambdas
// do not block template argument deduction.
func xarTyMentionsTpsetP(ty any, tpset any) bool {
	if (tpset == nil) {
		return nil
	} else if symbolp(ty) {
		_isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		return alHas(tpset, nm)
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		if alTruthy(xarStrEq2(hn, "fn", "function")) {
			args := alTail(ty)
			return alOr(
				alAnd(pairp(args), func() any { return xarTyListMentionsTpsetP(alHead(args), tpset) }),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return alAnd(
								pairp(alTail(args)),
								func() any {
									return xarTyMentionsTpsetP(alHead(alTail(args)), tpset)
								},
							)
						},
					)
				},
			)
		} else {
			return xarTyListMentionsTpsetP(alTail(ty), tpset)
		}
	} else if pairp(ty) {
		return xarTyListMentionsTpsetP(ty, tpset)
	} else {
		return nil
	}
}

// Render a C++20 parameter type, wrapping `std::function<...>` in `std::type_identity_t<...>` when
// it references an enclosing template parameter so callers can pass lambdas directly.
func xarCppRenderParamType(ty any, kw any, env any, stbl any) string {
	base := xarCppRenderType(ty, kw, env, stbl)
	tpset := xarEffTpset(nil, stbl)
	if (alTruthy(xarTyIsFnP(ty)) && (!(tpset == nil)) && alTruthy(xarTyMentionsTpsetP(ty, tpset))) {
		return alCat("std::type_identity_t<", base, ">")
	} else {
		return base
	}
}

// Bind function or lambda parameters into C++20 scope, emitting `auto` for untyped params, typed
// C++20 names when annotated, and the per-element type of a `&rest` tail its `std::vector<T>`
// parameter is built from.
func xarCppBindParamsLoop(ps any, isMacro any, env any, stbl any, accN any, accT any, accP any, accU any) any {
	kw := xarEnvKw(env)
	if (ps == nil) {
		return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
	} else if (pairp(ps) && symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		if pairp(alTail(ps)) {
			sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(alTail(ps)))
			nm, env2 := xarCppEnvAllocWild(sym, env)
			tys := func() any { if alTruthy(hasTy) { return xarCppRenderType(xarRestElemTy(ty, env, stbl), kw, env, stbl) }; return "AlVal" }()
			naccP := func() any { if alTruthy(hasPred) { return alCons(pred, accP) }; return accP }()
			return alValues(reverse(alCons(nm, accN)), reverse(alCons(tys, accT)), true, reverse(naccP), reverse(accU), env2)
		} else {
			return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
		}
	} else if pairp(ps) {
		sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(ps))
		nm, env2 := xarCppEnvAllocWild(sym, env)
		tys := func() any { if alTruthy(hasTy) { return xarCppRenderParamType(ty, kw, env, stbl) }; return "auto" }()
		naccP := func() any { if alTruthy(hasPred) { return alCons(pred, accP) }; return accP }()
		naccU := func() any { if (alTruthy(hasTy) && alTruthy(xarTyIsUniqueP(ty))) { return alCons(alCat(nm, ": ", alStr(ty)), accU) }; return accU }()
		return xarCppBindParamsLoop(
			alTail(ps),
			isMacro,
			env2,
			stbl,
			alCons(nm, accN),
			alCons(tys, accT),
			naccP,
			naccU,
		)
	} else if symbolp(ps) {
		nm, env2 := xarCppEnvAllocWild(ps, env)
		return alValues(reverse(alCons(nm, accN)), reverse(alCons("auto", accT)), isMacro, reverse(accP), reverse(accU), env2)
	} else {
		return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
	}
}

// Bind a parameter list in a fresh local used-set and merge those few param names into `top-used` (O(|params|) instead of O(|globals|)).
func xarCppBindParams(params any, isMacro any, env0 any, stbl any) (any, any, any, any, any, any) {
	topUsed := xarEnvUsed(env0)
	paramEnv0 := xarEnvWithUsed(env0, map[any]any{})
	pnames, ptypes, hasRest, preqs, uniqPs, env1Raw := xarCppBindParamsLoop(params, isMacro, paramEnv0, stbl, nil, nil, nil, nil)
	env1 := xarEnvWithUsed(env1Raw, xarMergeUsedLoop(mapKeys(xarEnvUsed(env1Raw)), topUsed))
	return pnames, ptypes, hasRest, preqs, uniqPs, env1
}

// Record rendered C++20 parameter types in `stbl` so `match` knows static `std::variant` and struct scrutinees.
func xarCppRecordParamTypes(pnames any, ptypes any, stbl any) any {
	if ((pnames == nil) || (ptypes == nil)) {
		return stbl
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		return xarCppRecordParamTypes(
			alTail(pnames),
			alTail(ptypes),
			func() any { if (stringp(ty) && (!(alEqual(nm, "_")))) { return func() any { if (alEqual(ty, "AlVal") || alEqual(ty, "auto")) { return alPut(stbl, alCat("__cpp_vty_", nm), ty) }; return alPut(alPut(stbl, alCat("__cpp_ltype_", nm), ty), alCat("__cpp_vty_", nm), ty) }() }; return stbl }(),
		)
	}
}

// Record which bound parameters have static Alien `list` types (including `&rest` tails) so `(null xs)` distinguishes empty lists from empty vectors.
func xarCppRecordParamLists(pnames any, rawParams any, isMacro any, env any, stbl any) any {
	if ((pnames == nil) || (rawParams == nil)) {
		return stbl
	} else if (pairp(rawParams) &&
		symbolp(alHead(rawParams)) &&
		alEqual(stringDowncase(alStr(alHead(rawParams))), "&rest")) {
		nm := alHead(pnames)
		if alEqual(nm, "_") {
			return stbl
		} else {
			return alPut(stbl, alCat("__cpp_is_list_", nm), true)
		}
	} else if pairp(rawParams) {
		_sym, hasTy, ty, _hp, _pr := xarSplitTypedParam(alHead(rawParams))
		nm := alHead(pnames)
		st2 := func() any { if ((!(alEqual(nm, "_"))) && alTruthy(hasTy) && alTruthy(xarCppAlienTyIsListP(ty, env, stbl))) { return alPut(stbl, alCat("__cpp_is_list_", nm), true) }; return stbl }()
		return xarCppRecordParamLists(alTail(pnames), alTail(rawParams), isMacro, env, st2)
	} else if (symbolp(rawParams) && alTruthy(isMacro)) {
		nm := alHead(pnames)
		if alEqual(nm, "_") {
			return stbl
		} else {
			return alPut(stbl, alCat("__cpp_is_list_", nm), true)
		}
	} else {
		return stbl
	}
}

// Format bound parameter names and C++20 types for forward prototypes, collecting a variadic `&rest`
// tail into one `const std::vector<T>& nm` parameter (`T` is `AlVal` when the tail is untyped) and
// emitting unnamed types for `_`.
func xarCppFmtParams(pnames any, ptypes any, hasRest any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		isLast := (alTail(pnames) == nil)
		restTy := func() any { if ((ty == nil) || alEqual(ty, "auto")) { return "AlVal" }; return ty }()
		entry := func() any {
			if (alTruthy(hasRest) && alTruthy(isLast)) {
				return alCat("const std::vector<", restTy, ">&", func() any { if alEqual(nm, "_") { return "" }; return alCat(" ", nm) }())
			} else if alEqual(nm, "_") {
				return ty
			} else {
				return alCat(ty, " ", nm)
			}
		}()
		return xarCppFmtParams(alTail(pnames), alTail(ptypes), hasRest, alCons(entry, acc))
	}
}

// Format parameter declarations for function/lambda definitions, marking unused parameters `[[maybe_unused]]` for `-Werror=unused-parameter` and keeping the typed `&rest` element type the prototype declares.
func xarCppFmtParamsDefLoop(pnames any, ptypes any, raws any, hasRest any, usedSyms any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		raw := func() any { if pairp(raws) { return alHead(raws) }; return "_" }()
		remR := func() any { if pairp(raws) { return alTail(raws) }; return nil }()
		isLast := (alTail(pnames) == nil)
		restTy := func() any { if ((ty == nil) || alEqual(ty, "auto")) { return "AlVal" }; return ty }()
		isUnused := ((!(alEqual(nm, "_"))) && (!(usedSyms == nil)) && (!(alHas(usedSyms, raw))))
		mu := func() any { if alTruthy(isUnused) { return "[[maybe_unused]] " }; return "" }()
		entry := func() any {
			if (alTruthy(hasRest) && alTruthy(isLast)) {
				return alCat(func() any { if alEqual(nm, "_") { return "" }; return mu }(), "const std::vector<", restTy, ">&", func() any { if alEqual(nm, "_") { return "" }; return alCat(" ", nm) }())
			} else if alEqual(nm, "_") {
				return ty
			} else {
				return alCat(mu, ty, " ", nm)
			}
		}()
		return xarCppFmtParamsDefLoop(
			alTail(pnames),
			alTail(ptypes),
			remR,
			hasRest,
			usedSyms,
			alCons(entry, acc),
		)
	}
}

// Format function or lambda definition parameters with `[[maybe_unused]]` on parameters absent from `used-syms`.
func xarCppFmtParamsDef(pnames any, ptypes any, rawParams any, hasRest any, usedSyms any, isMacro any) any {
	raws := xarCppRawParamNamesLoop(rawParams, isMacro, nil)
	return xarCppFmtParamsDefLoop(pnames, ptypes, raws, hasRest, usedSyms, nil)
}

// Emit `al_assert(..., kind);` statements for function `requires` preconditions or `ensures` postconditions.
func xarCppRenderContractAsserts(exprs any, kind any, env any, stbl any, acc any) any {
	if (exprs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		es := xarCppRenderCond(alHead(exprs), env, stbl)
		line := alCat("  al_assert(", es, ", \"", kind, "\");\n")
		return xarCppRenderContractAsserts(alTail(exprs), kind, env, stbl, alCons(line, acc))
	}
}

// Emit C++20 `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts.
func xarCppRenderContractComments(exprs any, kind any, env any, stbl any, acc any) any {
	if (exprs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		es := xarCppSanitizeComment(xarCppRenderExpr(alHead(exprs), env, stbl), nil)
		line := alCat("  // ", kind, ": ", es, "\n")
		return xarCppRenderContractComments(alTail(exprs), kind, env, stbl, alCons(line, acc))
	}
}

// Inspect a list of `cond`/`case`/`match` clauses for a multi-value `(values ...)` tail arity >= 2.
func xarCppClausesValuesArity(clauses any, isMatch any) any {
	if (!pairp(clauses)) {
		return 0
	} else {
		cl := alHead(clauses)
		a := func() any {
			if (!pairp(cl)) {
				return 0
			} else if alTruthy(isMatch) {
				_p, _hg, _g, b := xarSplitMatchClause(cl)
				return xarCppBodyValuesArity(b)
			} else if pairp(alTail(cl)) {
				return xarCppBodyValuesArity(alTail(cl))
			} else {
				return 0
			}
		}()
		if (a >= 2) {
			return a
		} else {
			return xarCppClausesValuesArity(alTail(clauses), isMatch)
		}
	}
}

// Inspect a single expression in tail position to infer multi-return `(values ...)` arity (including `cond`/`case`/`match`).
func xarCppExprValuesArity(e any) any {
	if (!(pairp(e) && symbolp(alHead(e)))) {
		return 0
	} else {
		hn := alStr(alHead(e))
		args := alTail(e)
		if alEqual(hn, "values") {
			return xarProperListLen(args)
		} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
			if (pairp(args) && pairp(alTail(args))) {
				return xarCppBodyValuesArity(alTail(args))
			} else {
				return 0
			}
		} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
			if (pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
				return xarCppBodyValuesArity(alTail(alTail(args)))
			} else {
				return 0
			}
		} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena")) {
			return xarCppBodyValuesArity(args)
		} else if (alEqual(hn, "if") && (xarProperListLen(args) >= 2)) {
			a1 := xarCppExprValuesArity(alHead(alTail(args)))
			if (a1 >= 2) {
				return a1
			} else if pairp(alTail(alTail(args))) {
				return xarCppExprValuesArity(alHead(alTail(alTail(args))))
			} else {
				return 0
			}
		} else if alEqual(hn, "cond") {
			return xarCppClausesValuesArity(args, nil)
		} else if (alEqual(hn, "case") && pairp(args)) {
			return xarCppClausesValuesArity(alTail(args), nil)
		} else if (alEqual(hn, "match") && pairp(args)) {
			return xarCppClausesValuesArity(alTail(args), true)
		} else {
			return 0
		}
	}
}

// Inspect a function body's tail expression to infer multi-return `(values ...)` arity when unannotated.
func xarCppBodyValuesArity(body any) any {
	if (body == nil) {
		return 0
	} else if (alTail(body) == nil) {
		return xarCppExprValuesArity(alHead(body))
	} else {
		return xarCppBodyValuesArity(alTail(body))
	}
}

// Render the prototype line for a C++20 function or macro, using concrete `std::tuple<AlVal, ...>` (never deduced `auto`) for inferred multi-return.
func xarCppRenderDefunProto(form any, kindTag any, env0 any, stbl any) any {
	_fnSym, fnRaw, tparams0 := xarSplitFnHdr(alHead(alTail(form)))
	tparams, evars := xarPartitionTparams(tparams0)
	params := alHead(alTail(alTail(form)))
	rest := alTail(alTail(alTail(form)))
	kw := xarEnvKw(env0)
	cm := xarEnvCurmod(env0)
	fnName := xarCppFnNameFor(fnRaw, cm, kw)
	modCtx := xarEnvToModCtx(env0)
	if (!((params == nil) || pairp(params) || symbolp(params))) {
		return ""
	} else {
		tvars, tpset := xarCppDisambigTparams(tparams, kw, env0, stbl, nil)
		bounds := xarTparamBounds(tparams, xarHdrConstraints(alHead(alTail(form))), nil)
		tdecl := func() any { if alTruthy(xarAnyBoundsP(bounds)) { return xarCppTparamsDeclB(tvars, bounds, stbl, kw, nil, nil) }; return xarCppFmtTparamsDeclOpts(tvars, true, nil) }()
		evset := func() any { if (evars == nil) { return nil }; return xarTparamStrsToSet(evars, map[any]any{}) }()
		stblTp := xarStblWithEvset(xarStblWithTpset(stbl, tpset), evset)
		hasRet, rawRet, _hc, _cs, _rq, _en, _dc, body := xarSplitDefunPartsEv(rest, evset)
		retTyExpr, _hrp, _rpred := func() any { if alTruthy(hasRet) { return xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx) }; return alValues(nil, nil, nil) }()
		pnames, ptypes, hasRest, _pr, _up, env1 := xarCppBindParams(params, alEqual(kindTag, "macro"), env0, stblTp)
		inferredMv := func() any { if alTruthy(hasRet) { return 0 }; return xarCppBodyValuesArity(body) }()
		retAnn := func() any {
			if alTruthy(hasRet) {
				return xarCppRenderRetTypeTp(retTyExpr, kw, env1, stblTp, tpset)
			} else if (inferredMv >= 2) {
				return xarCppTupleAlvalLoop(inferredMv, nil)
			} else {
				return "AlVal"
			}
		}()
		pstr := xarCppFmtParams(pnames, ptypes, hasRest, nil)
		return alCat(tdecl, "[[nodiscard]] ", retAnn, " ", fnName, "(", pstr, ");\n")
	}
}

// Collect non-quoted symbols inside a quasiquote template matching `want` (or all when `want` is `nil`), skipping leaf atoms inline.
func xarCppCollectQqRefsIn(expr any, depth any, want any, acc any) any {
	if (!pairp(expr)) {
		return acc
	} else {
		a := alHead(expr)
		if (symbolp(a) &&
			(alEq(a, alSym("unquote")) || alEq(a, alSym("unquote-splicing"))) &&
			pairp(alTail(expr))) {
			if (depth == 1) {
				return xarCppCollectFormRefsIn(alHead(alTail(expr)), want, acc)
			} else {
				return xarCppCollectQqRefsIn(alHead(alTail(expr)), alWrap((depth - 1)), want, acc)
			}
		} else if (symbolp(a) && alEq(a, alSym("quasiquote")) && pairp(alTail(expr))) {
			return xarCppCollectQqRefsIn(alHead(alTail(expr)), alWrap((depth + 1)), want, acc)
		} else if pairp(a) {
			return xarCppCollectQqRefsIn(alTail(expr), depth, want, xarCppCollectQqRefsIn(a, depth, want, acc))
		} else {
			return xarCppCollectQqRefsIn(alTail(expr), depth, want, acc)
		}
	}
}

// Single-pass filtered symbol collector inserting referenced symbols matching `want` (or all when `nil`) into `acc`, handling leaf atoms inline.
func xarCppCollectFormRefsIn(expr any, want any, acc any) any {
	if pairp(expr) {
		a := alHead(expr)
		if symbolp(a) {
			if alEq(a, alSym("quote")) {
				return acc
			} else if alEq(a, alSym("quasiquote")) {
				if pairp(alTail(expr)) {
					return xarCppCollectQqRefsIn(alHead(alTail(expr)), 1, want, acc)
				} else {
					return acc
				}
			} else {
				s := alStr(a)
				acc1 := func() any { if (((want == nil) || alHas(want, s)) && (!(alHas(acc, s)))) { return alPut(acc, s, true) }; return acc }()
				return xarCppCollectFormRefsIn(alTail(expr), want, acc1)
			}
		} else if pairp(a) {
			return xarCppCollectFormRefsIn(alTail(expr), want, xarCppCollectFormRefsIn(a, want, acc))
		} else {
			return xarCppCollectFormRefsIn(alTail(expr), want, acc)
		}
	} else if symbolp(expr) {
		s := alStr(expr)
		if (((want == nil) || alHas(want, s)) && (!(alHas(acc, s)))) {
			return alPut(acc, s, true)
		} else {
			return acc
		}
	} else {
		return acc
	}
}

// Single-pass symbol collector inserting every referenced symbol name in `expr` into HAMT set `acc` (O(|expr|)).
func xarCppCollectFormRefs(expr any, acc any) any {
	return xarCppCollectFormRefsIn(expr, nil, acc)
}

// Fused single-pass AST walk collecting both `(setq sym ...)` targets and referenced symbols in `want` (when non-nil).
func xarCppCollectMutsAndUsed(expr any, want any, muts any, used any) any {
	if pairp(expr) {
		a := alHead(expr)
		if symbolp(a) {
			if alEq(a, alSym("quote")) {
				return alValues(muts, used)
			} else if alEq(a, alSym("quasiquote")) {
				if ((!(want == nil)) && pairp(alTail(expr))) {
					return alValues(muts, xarCppCollectQqRefsIn(alHead(alTail(expr)), 1, want, used))
				} else {
					return alValues(muts, used)
				}
			} else if (alEq(a, alSym("setq")) && pairp(alTail(expr)) && symbolp(alHead(alTail(expr)))) {
				sv := alStr(alHead(alTail(expr)))
				m1 := func() any { if alHas(muts, sv) { return muts }; return alPut(muts, sv, true) }()
				u1 := func() any { if ((!(want == nil)) && alHas(want, sv) && (!(alHas(used, sv)))) { return alPut(used, sv, true) }; return used }()
				u2 := func() any { if ((!(want == nil)) && alHas(want, "setq") && (!(alHas(u1, "setq")))) { return alPut(u1, "setq", true) }; return u1 }()
				return xarCppCollectMutsAndUsed(alTail(alTail(expr)), want, m1, u2)
			} else {
				u1 := func() any {
					if (!(want == nil)) {
						s := alStr(a)
						if (alHas(want, s) && (!(alHas(used, s)))) {
							return alPut(used, s, true)
						} else {
							return used
						}
					} else {
						return used
					}
				}()
				return xarCppCollectMutsAndUsed(alTail(expr), want, muts, u1)
			}
		} else if pairp(a) {
			m1, u1 := xarCppCollectMutsAndUsed(a, want, muts, used)
			return xarCppCollectMutsAndUsed(alTail(expr), want, m1, u1)
		} else {
			return xarCppCollectMutsAndUsed(alTail(expr), want, muts, used)
		}
	} else if ((!(want == nil)) && symbolp(expr)) {
		s := alStr(expr)
		if (alHas(want, s) && (!(alHas(used, s)))) {
			return alValues(muts, alPut(used, s, true))
		} else {
			return alValues(muts, used)
		}
	} else {
		return alValues(muts, used)
	}
}

// Check whether a form is a `def`/`defun`/`def-`/`defun-local`/`defmacro` callable declaration.
func xarCppIsFnOrMacroP(f any) any {
	return alAnd(
		pairp(f),
		func() any {
			return alAnd(
				symbolp(alHead(f)),
				func() any {
					return alAnd(
						(xarProperListLen(f) >= 3),
						func() any {
							return alOr(
								alAnd(
									(alEq(alHead(f), alSym("def")) ||
										alEq(alHead(f), alSym("defun")) ||
										alEq(alHead(f), alSym("def-")) ||
										alEq(alHead(f), alSym("defun-local"))),
									func() any {
										return xarFnHdrP(alHead(alTail(f)))
									},
								),
								func() any {
									return (alEq(alHead(f), alSym("defmacro")) && symbolp(alHead(alTail(f))))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Extract the raw name and kind tag of a `def`/`defmacro` form, or `nil`.
func xarCppFnFormInfo(f any) (any, any) {
	if (!alTruthy(xarCppIsFnOrMacroP(f))) {
		return nil, nil
	} else {
		hn := alHead(f)
		if alEq(hn, alSym("defmacro")) {
			return alStr(alHead(alTail(f))), "macro"
		} else {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			return fraw, func() any { if (alEq(hn, alSym("def-")) || alEq(hn, alSym("defun-local"))) { return "local" }; return "pub" }()
		}
	}
}

// Emit `struct Name;` forward declarations for surviving structs in `forms` right before function prototypes.
func xarCppCollectStructFwdsLoop(forms any, idx any, lastTy any, env any, stbl any, acc any) any {
	if (forms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(alEq(alHead(f), alSym("struct")) || alEq(alHead(f), alSym("defstruct"))) &&
			pairp(alTail(f)) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			_ssym, snameRaw, tparams := xarSplitTypeHdr(alHead(alTail(f)))
			kw := xarEnvKw(env)
			cm := xarEnvCurmod(env)
			cname := xarCppDeclPascal(snameRaw, cm, stbl, kw)
			if (!(alEqual(alGet(lastTy, cname), idx))) {
				return xarCppCollectStructFwdsLoop(rem, alWrap((idx + 1)), lastTy, env, stbl, acc)
			} else {
				tvars, _tpset := xarCppDisambigTparams(tparams, kw, env, stbl, []any{cname})
				tdecl := xarCppFmtTparamsDecl(tvars, nil)
				return xarCppCollectStructFwdsLoop(
					rem,
					alWrap((idx + 1)),
					lastTy,
					env,
					stbl,
					alCons(alCat(tdecl, "struct ", cname, ";\n"), acc),
				)
			}
		} else {
			return xarCppCollectStructFwdsLoop(rem, alWrap((idx + 1)), lastTy, env, stbl, acc)
		}
	}
}

// Collect forward declarations and the set of forward-declared C++ function names in O(N).
func xarCppCollectFwdDeclsLoop(forms any, idx any, lastVal any, wantFns any, seenRefs any, env any, stbl any, acc any, fwdSet any) (any, any) {
	if (forms == nil) {
		return func() any { if (acc == nil) { return "" }; return alCat(bytesConcat(reverse(acc)), "\n") }(), fwdSet
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		skipSeen := (pairp(f) &&
			symbolp(alHead(f)) &&
			(alEq(alHead(f), alSym("export")) || alEq(alHead(f), alSym("import"))))
		kw := xarEnvKw(env)
		cm := xarEnvCurmod(env)
		fraw, ktag := xarCppFnFormInfo(f)
		cn := func() any { if (fraw == nil) { return nil }; return xarCppFnNameFor(fraw, cm, kw) }()
		isSurv := func() any { if (fraw == nil) { return true }; return alEqual(alGet(lastVal, cn), idx) }()
		needsFwd := alAnd(
			(!(fraw == nil)),
			func() any {
				return alAnd(isSurv, func() any { return alHas(seenRefs, fraw) })
			},
		)
		proto := func() any { if alTruthy(needsFwd) { return xarCppRenderDefunProto(f, ktag, env, stbl) }; return "" }()
		hasP := (alLen(proto) > 0)
		acc2 := func() any { if alTruthy(hasP) { return alCons(proto, acc) }; return acc }()
		fwd2 := func() any { if alTruthy(hasP) { return alPut(fwdSet, cn, true) }; return fwdSet }()
		seen2 := func() any { if (alTruthy(skipSeen) || (!alTruthy(isSurv))) { return seenRefs }; return xarCppCollectFormRefsIn(f, wantFns, seenRefs) }()
		return xarCppCollectFwdDeclsLoop(
			rem,
			alWrap((idx + 1)),
			lastVal,
			wantFns,
			seen2,
			env,
			stbl,
			acc2,
			fwd2,
		)
	}
}

// Render a top-level or namespace `def`/`defun`/`def-`/`defmacro` as a clean C++20 function or `inline const auto`.
func xarCppRenderDefunEnv(form any, kindTag any, env0 any, stbl any) any {
	_fnSym, fnRaw, tparams0 := xarSplitFnHdr(alHead(alTail(form)))
	tparams, evars := xarPartitionTparams(tparams0)
	params := alHead(alTail(alTail(form)))
	rest := alTail(alTail(alTail(form)))
	kw := xarEnvKw(env0)
	cm := xarEnvCurmod(env0)
	fnName := xarCppFnNameFor(fnRaw, cm, kw)
	modCtx := xarEnvToModCtx(env0)
	fwdFns := alGet(stbl, "__cpp_fwd_fns")
	wasFwd := ((!(fwdFns == nil)) && alHas(fwdFns, fnName))
	tvars, tpset := xarCppDisambigTparams(tparams, kw, env0, stbl, nil)
	bounds := xarTparamBounds(tparams, xarHdrConstraints(alHead(alTail(form))), nil)
	tdecl := func() any { if alTruthy(xarAnyBoundsP(bounds)) { return xarCppTparamsDeclB(tvars, bounds, stbl, kw, nil, nil) }; return xarCppFmtTparamsDeclOpts(tvars, (!alTruthy(wasFwd)), nil) }()
	evset := func() any { if (evars == nil) { return nil }; return xarTparamStrsToSet(evars, map[any]any{}) }()
	stblTp := xarStblWithEvset(xarStblWithTpset(stbl, tpset), evset)
	if (!((params == nil) || pairp(params) || symbolp(params))) {
		return alCat("inline const auto ", fnName, " = ", xarCppRenderExpr(params, env0, stbl), ";\n\n")
	} else {
		hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body := xarSplitDefunPartsEv(rest, evset)
		retTyExpr, hasRpred, rpred := func() any { if alTruthy(hasRet) { return xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx) }; return alValues(nil, nil, nil) }()
		pnames, ptypes, hasRest, paramReqs, uniqPs, env1 := xarCppBindParams(params, alEqual(kindTag, "macro"), env0, stblTp)
		isMac := alEqual(kindTag, "macro")
		reqs := xarAppendFast(paramReqs, reqs0)
		ens := func() any { if alTruthy(hasRpred) { return alCons(rpred, ens0) }; return ens0 }()
		wantPs := func() any { if (params == nil) { return nil }; return xarCppParamRawSet(params, isMac, map[any]any{}) }()
		muts0, used0 := xarCppCollectMutsAndUsed(body, wantPs, map[any]any{}, map[any]any{})
		muts := func() any { if (alLen(mapKeys(muts0)) == 0) { return nil }; return muts0 }()
		stblIn := alPut(alPut(xarCppStblInFn(stblTp), "__cpp_muts", muts), "__cpp_cur_ret_ty", nil)
		stblFn0 := xarCppRecordParamTypes(pnames, ptypes, stblIn)
		stblFn := xarCppRecordParamLists(pnames, params, isMac, env1, stblFn0)
		inferredMv := func() any { if alTruthy(hasRet) { return 0 }; return xarCppBodyValuesArity(body) }()
		multiRet := alOr(
			alAnd(hasRet, func() any { return xarCppMultiRetTyP(retTyExpr) }),
			func() any {
				return (inferredMv >= 2)
			},
		)
		retAnn := func() any {
			if alTruthy(hasRet) {
				return xarCppRenderRetTypeTp(retTyExpr, kw, env1, stblFn, tpset)
			} else if (inferredMv >= 2) {
				return xarCppTupleAlvalLoop(inferredMv, nil)
			} else {
				return "AlVal"
			}
		}()
		retMode := func() any { if (alEqual(retAnn, "AlVal") || (alLen(retAnn) == 0)) { return "ret" }; return "ret-typed" }()
		stblBody := func() any { if alEqual(retMode, "ret-typed") { return alPut(stblFn, "__cpp_cur_ret_ty", retAnn) }; return alPut(stblFn, "__cpp_cur_ret_ty", nil) }()
		uniqAll := func() any { if (alTruthy(hasRet) && alTruthy(xarTyIsUniqueP(retTyExpr))) { return xarAppendFast(uniqPs, []any{alCat("-> ", alStr(retTyExpr))}) }; return uniqPs }()
		capS := func() any {
			if alTruthy(hasCap) {
				return xarFmtCapSpec(capSpec)
			} else if (!(evars == nil)) {
				return stringJoin(evars, " ")
			} else {
				return nil
			}
		}()
		kindCmt := func() any {
			if alEqual(kindTag, "local") {
				return "// local\n"
			} else if alTruthy(isMac) {
				return "// macro\n"
			} else {
				return ""
			}
		}()
		capCmt := func() any { if (capS == nil) { return "" }; return alCat("// effects: ", xarCppSanitizeComment(capS, nil), "\n") }()
		uniqCmt := func() any { if (uniqAll == nil) { return "" }; return alCat("// !unique: ", xarCppSanitizeComment(stringJoin(uniqAll, ", "), nil), "\n") }()
		used1 := func() any { if ((wantPs == nil) || (reqs == nil)) { return used0 }; return xarCppCollectFormRefsIn(reqs, wantPs, used0) }()
		used2 := func() any { if ((wantPs == nil) || (ens == nil)) { return used1 }; return xarCppCollectFormRefsIn(ens, wantPs, used1) }()
		usedSyms := func() any { if ((wantPs == nil) || (decs == nil)) { return used2 }; return xarCppCollectFormRefsIn(decs, wantPs, used2) }()
		decS := xarCppRenderContractComments(decs, "decreases", env1, stblFn, nil)
		reqS := xarCppRenderContractAsserts(reqs, "requires", env1, stblFn, nil)
		pstr := xarCppFmtParamsDef(pnames, ptypes, params, hasRest, usedSyms, isMac)
		bstr := func() any {
			if (ens == nil) {
				return xarCppRenderStmts(body, retMode, 1, env1, stblBody, multiRet, nil)
			} else if alTruthy(multiRet) {
				return alCat(xarCppRenderContractComments(ens, "ensures", env1, stblFn, nil), xarCppRenderStmts(body, retMode, 1, env1, stblBody, multiRet, nil))
			} else {
				resNm, envEns := xarCppEnvAlloc(alSym("result"), env1)
				stblEns := func() any { if (stringp(retAnn) && (!(alEqual(retAnn, "AlVal")))) { return alPut(stblFn, alCat("__cpp_ltype_", resNm), retAnn) }; return stblFn }()
				resBind := func() any { if (pairp(body) && (alTail(body) == nil) && (!alTruthy(xarCppCompoundFormP(alHead(body))))) { return alCat("  const ", retAnn, " ", resNm, " = ", xarCppRenderRetExpr(alHead(body), env1, stblBody), ";\n") }; return alCat("  const ", retAnn, " ", resNm, " = [&]() -> ", retAnn, " {\n", xarCppRenderStmts(body, retMode, 2, env1, stblBody, nil, nil), "  }();\n") }()
				return alCat(resBind, xarCppRenderContractAsserts(ens, "ensures", envEns, stblEns, nil), "  return ", resNm, ";\n")
			}
		}()
		return alCat(kindCmt, capCmt, uniqCmt, tdecl, "[[nodiscard]] ", retAnn, " ", fnName, "(", pstr, ") {\n", decS, reqS, bstr, "}\n\n")
	}
}

// Prepare deduplicated C++20 struct field names, constructor param names, and field types (boxing recursive/incomplete types in `AlBox<T>`).
func xarCppPrepStructFields(fields any, env any, stbl any, kw any, tpset any, boxSet any, accFn any, accPn any, accT any, seenF any) (any, any, any) {
	if (fields == nil) {
		return reverse(accFn), reverse(accPn), reverse(accT)
	} else {
		fsym, hasTy, ty := xarSplitTypedItem(alHead(fields))
		fbase := xarCppSanitizeIdent(alStr(fsym), kw)
		fnm := func() any { if alHas(seenF, fbase) { return xarMangleFresh(fbase, 2, seenF, seenF) }; return fbase }()
		pnm := fnm
		stblB := func() any { if ((boxSet == nil) || (stbl == nil)) { return stbl }; return alPut(stbl, "__cpp_box_types", boxSet) }()
		fty := func() any { if alTruthy(hasTy) { return xarCppRenderTypeTp(ty, kw, env, stblB, tpset) }; return "AlVal" }()
		return xarCppPrepStructFields(
			alTail(fields),
			env,
			stbl,
			kw,
			tpset,
			boxSet,
			alCons(fnm, accFn),
			alCons(pnm, accPn),
			alCons(fty, accT),
			alPut(seenF, fnm, true),
		)
	}
}

// Format C++20 struct member declarations as 2-space indented `Type field;` lines.
func xarCppStructFieldLines(fnames any, ftypes any, acc any) any {
	if (fnames == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarCppStructFieldLines(
			alTail(fnames),
			alTail(ftypes),
			alCons(alCat("  ", alHead(ftypes), " ", alHead(fnames), ";\n"), acc),
		)
	}
}

// Format constructor parameter declarations as comma-separated `Type name` pairs for C++20 `make_*` helpers.
func xarCppCtorParams(pnames any, ftypes any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarCppCtorParams(
			alTail(pnames),
			alTail(ftypes),
			alCons(alCat(alHead(ftypes), " ", alHead(pnames)), acc),
		)
	}
}

// Format brace-initializer arguments as comma-separated `std::move(param)` items for C++20 constructors.
func xarCppCtorInits(pnames any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarCppCtorInits(alTail(pnames), alCons(alCat("std::move(", alHead(pnames), ")"), acc))
	}
}

// Render `(struct ...)` / `(defstruct ...)` as a C++20 `struct Name { ... };` plus an inline `make_name` constructor unless user-defined.
func xarCppRenderDefstructEnv(form any, env any, stbl any, fwdTypes any, boxSet any) any {
	_ssym, snameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	kw := xarEnvKw(env)
	cm := xarEnvCurmod(env)
	slow := stringDowncase(snameRaw)
	cname := xarCppDeclPascal(snameRaw, cm, stbl, kw)
	wasFwd := ((!(fwdTypes == nil)) && alHas(fwdTypes, slow))
	tvars, tpset := xarCppDisambigTparams(tparams, kw, env, stbl, []any{cname})
	tdecl := xarCppFmtTparamsDeclOpts(tvars, (!alTruthy(wasFwd)), nil)
	tdeclCtor := xarCppFmtTparamsDecl(tvars, nil)
	tuse := xarCppFmtTparamsUse(tvars)
	stblTp := xarStblWithTpset(stbl, tpset)
	fields := xarStructFieldsCtx(
		form,
		stblTp,
		func() any { if (tpset == nil) { return map[any]any{} }; return tpset }(),
		xarEnvToModCtx(env),
	)
	bset := alPut(func() any { if (boxSet == nil) { return map[any]any{} }; return boxSet }(), slow, true)
	fnames, pnames, ftypes := xarCppPrepStructFields(fields, env, stblTp, kw, tpset, bset, nil, nil, nil, map[any]any{})
	sdef := func() any { if (fnames == nil) { return alCat(tdecl, "struct ", cname, " {};\n\n") }; return alCat(tdecl, "struct ", cname, " {\n", xarCppStructFieldLines(fnames, ftypes, nil), "};\n\n") }()
	makeRaw := alCat("make-", snameRaw)
	userHasMake := (!(alGet(xarEnvRmap(env), makeRaw) == nil))
	makeFn := xarCppSanitizeIdent(makeRaw, kw)
	ctor := func() any { if alTruthy(userHasMake) { return "" }; return alCat(tdeclCtor, "[[nodiscard]] inline ", cname, tuse, " ", makeFn, "(", xarCppCtorParams(pnames, ftypes, nil), ") {\n", "  return ", cname, tuse, "{", xarCppCtorInits(pnames, nil), "};\n", "}\n\n") }()
	return alCat(sdef, ctor)
}

// Collect PascalCase names of a `data`/`deftype` ADT and all its variants for seeding template-parameter disambiguation.
func xarCppDataDeclNames(variants any, tname any, cm any, stbl any, kw any, singleSame any, acc any) any {
	if (variants == nil) {
		return alCons(tname, acc)
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		vname0 := xarCppDeclPascal(vraw, cm, stbl, kw)
		vname := func() any { if ((!alTruthy(singleSame)) && alEqual(vname0, tname)) { return alCat(vname0, "Variant") }; return vname0 }()
		return xarCppDataDeclNames(
			alTail(variants),
			tname,
			cm,
			stbl,
			kw,
			singleSame,
			alCons(vname, alCons(vname0, acc)),
		)
	}
}

// Check whether a type AST expression references any type name in `tset` (for recursive or forward-referenced types).
func xarCppTyRefsSetP(ty any, tset any) any {
	if (tset == nil) {
		return nil
	} else if symbolp(ty) {
		_isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		return alHas(tset, nm)
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		if alHas(tset, hn) {
			return true
		} else if (alEqual(hn, "?") || alEqual(hn, "tuple") || alEqual(hn, "pair") || alEqual(hn, "struct")) {
			return xarCppTyListRefsSetP(alTail(ty), tset)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether any type expression in a list references a type in `tset`.
func xarCppTyListRefsSetP(tys any, tset any) any {
	if (!pairp(tys)) {
		return nil
	} else if alTruthy(xarCppTyRefsSetP(alHead(tys), tset)) {
		return true
	} else {
		return xarCppTyListRefsSetP(alTail(tys), tset)
	}
}

// Collect into `acc` every type name from `cand-set` referenced directly (or inside `?`/`pair`/`tuple`) by `ty`.
func xarCppCollectTyRefs(ty any, candSet any, acc any) any {
	if (candSet == nil) {
		return acc
	} else if symbolp(ty) {
		_isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		if alHas(candSet, nm) {
			return alPut(acc, nm, true)
		} else {
			return acc
		}
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		a1 := func() any { if alHas(candSet, hn) { return alPut(acc, hn, true) }; return acc }()
		return xarCppCollectTyListRefs(alTail(ty), candSet, a1)
	} else {
		return acc
	}
}

// Collect type references across a list of type expressions.
func xarCppCollectTyListRefs(tys any, candSet any, acc any) any {
	if (!pairp(tys)) {
		return acc
	} else {
		return xarCppCollectTyListRefs(alTail(tys), candSet, xarCppCollectTyRefs(alHead(tys), candSet, acc))
	}
}

// Collect type references from a list of struct/variant field descriptors.
func xarCppCollectFieldsTyRefs(fields any, candSet any, acc any) any {
	if (!pairp(fields)) {
		return acc
	} else {
		_fs, hasTy, ty := xarSplitTypedItem(alHead(fields))
		return xarCppCollectFieldsTyRefs(
			alTail(fields),
			candSet,
			func() any { if alTruthy(hasTy) { return xarCppCollectTyRefs(ty, candSet, acc) }; return acc }(),
		)
	}
}

// Collect type references across all variants of a `(data ...)` / `(deftype ...)` form.
func xarCppCollectVariantsTyRefs(vs any, candSet any, acc any) any {
	if (!pairp(vs)) {
		return acc
	} else {
		v := alHead(vs)
		return xarCppCollectVariantsTyRefs(
			alTail(vs),
			candSet,
			func() any { if pairp(v) { return xarCppCollectFieldsTyRefs(alTail(v), candSet, acc) }; return acc }(),
		)
	}
}

// Test whether any variant field in a `(data ...)` / `(deftype ...)` form references `tlow` (self-recursive ADT).
func xarCppFieldsRefSelfP(fields any, tlow any) any {
	if (!pairp(fields)) {
		return nil
	} else {
		_fs, hasTy, ty := xarSplitTypedItem(alHead(fields))
		if (alTruthy(hasTy) && alTruthy(xarCppTyRefsSetP(ty, alPut(map[any]any{}, tlow, true)))) {
			return true
		} else {
			return xarCppFieldsRefSelfP(alTail(fields), tlow)
		}
	}
}

// Test whether any variant of an ADT is self-recursive.
func xarCppDataIsSelfRecP(variants any, tlow any) any {
	if (!pairp(variants)) {
		return nil
	} else {
		v := alHead(variants)
		if (pairp(v) && alTruthy(xarCppFieldsRefSelfP(alTail(v), tlow))) {
			return true
		} else {
			return xarCppDataIsSelfRecP(alTail(variants), tlow)
		}
	}
}

// Collect variant type expressions (`Variant` or `Variant<A>`) for `using Name = std::variant<...>;`.
func xarCppDataVariantTypes(variants any, tname any, tvars any, cm any, stbl any, kw any, singleSame any, acc any) any {
	if (variants == nil) {
		return reverse(acc)
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		vname0 := xarCppDeclPascal(vraw, cm, stbl, kw)
		vname := func() any { if ((!alTruthy(singleSame)) && alEqual(vname0, tname)) { return alCat(vname0, "Variant") }; return vname0 }()
		tuse := xarCppFmtTparamsUse(tvars)
		return xarCppDataVariantTypes(
			alTail(variants),
			tname,
			tvars,
			cm,
			stbl,
			kw,
			singleSame,
			alCons(alCat(vname, tuse), acc),
		)
	}
}

// Emit forward `struct Variant;` declarations (with `= AlVal` defaults on first decl) for recursive or forward-referenced C++20 ADTs.
func xarCppRenderDataFwdDecls(variants any, tname any, tvars any, cm any, stbl any, kw any, singleSame any, acc any) any {
	if (variants == nil) {
		return bytesConcat(reverse(acc))
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		vname0 := xarCppDeclPascal(vraw, cm, stbl, kw)
		vname := func() any { if ((!alTruthy(singleSame)) && alEqual(vname0, tname)) { return alCat(vname0, "Variant") }; return vname0 }()
		tdecl := xarCppFmtTparamsDeclOpts(tvars, true, nil)
		return xarCppRenderDataFwdDecls(
			alTail(variants),
			tname,
			tvars,
			cm,
			stbl,
			kw,
			singleSame,
			alCons(alCat(tdecl, "struct ", vname, ";\n"), acc),
		)
	}
}

// Render each `(data ...)` / `(deftype ...)` ADT variant as a C++20 `struct` definition.
func xarCppRenderDataVariants(variants any, env any, tname any, tvars any, tpset any, stbl any, kw any, singleSame any, withDefs any, boxSet any, acc any) any {
	if (variants == nil) {
		return bytesConcat(reverse(acc))
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		vname0 := xarCppDeclPascal(vraw, xarEnvCurmod(env), stbl, kw)
		vname := func() any { if ((!alTruthy(singleSame)) && alEqual(vname0, tname)) { return alCat(vname0, "Variant") }; return vname0 }()
		fields := func() any { if pairp(v) { return alTail(v) }; return nil }()
		tdecl := xarCppFmtTparamsDeclOpts(tvars, withDefs, nil)
		fnames, _pnames, ftypes := xarCppPrepStructFields(fields, env, stbl, kw, tpset, boxSet, nil, nil, nil, map[any]any{})
		vdef := func() any { if (fnames == nil) { return alCat(tdecl, "struct ", vname, " {};\n\n") }; return alCat(tdecl, "struct ", vname, " {\n", xarCppStructFieldLines(fnames, ftypes, nil), "};\n\n") }()
		return xarCppRenderDataVariants(
			alTail(variants),
			env,
			tname,
			tvars,
			tpset,
			stbl,
			kw,
			singleSame,
			withDefs,
			boxSet,
			alCons(vdef, acc),
		)
	}
}

// Render an algebraic `(data ...)` / `(deftype ...)` type as variant structs + `using Name = std::variant<...>;` (or `std::monostate` when empty).
func xarCppRenderDataEnv(form any, env any, stbl any, fwdTypes any, boxSet any) any {
	_tsym, tnameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	kw := xarEnvKw(env)
	cm := xarEnvCurmod(env)
	tlow := stringDowncase(tnameRaw)
	tname := xarCppDeclPascal(tnameRaw, cm, stbl, kw)
	vs := alTail(alTail(form))
	singleSame := alAnd(
		pairp(vs),
		func() any {
			return alAnd(
				(alTail(vs) == nil),
				func() any {
					return func() any {
						v0 := alHead(vs)
						vraw := func() any { if pairp(v0) { return alStr(alHead(v0)) }; return alStr(v0) }()
						return alEqual(xarCppDeclPascal(vraw, cm, stbl, kw), tname)
					}()
				},
			)
		},
	)
	declNames := xarCppDataDeclNames(vs, tname, cm, stbl, kw, singleSame, nil)
	wasFwd := ((!(fwdTypes == nil)) && alHas(fwdTypes, tlow))
	tvars, tpset := xarCppDisambigTparams(tparams, kw, env, stbl, declNames)
	stblTp := xarStblWithTpset(stbl, tpset)
	tdeclDef := xarCppFmtTparamsDeclOpts(tvars, true, nil)
	isRec := alAnd(
		(!alTruthy(singleSame)),
		func() any {
			return alAnd((!(vs == nil)), func() any { return xarCppDataIsSelfRecP(vs, tlow) })
		},
	)
	vtypes := xarCppDataVariantTypes(vs, tname, tvars, cm, stbl, kw, singleSame, nil)
	bset := alPut(func() any { if (boxSet == nil) { return map[any]any{} }; return boxSet }(), tlow, true)
	aliasDef := func() any {
		if alTruthy(singleSame) {
			return ""
		} else if (vtypes == nil) {
			return alCat(tdeclDef, "using ", tname, " = std::monostate;\n\n")
		} else {
			return alCat(tdeclDef, "using ", tname, " = std::variant<", stringJoin(vtypes, ", "), ">;\n\n")
		}
	}()
	if alTruthy(wasFwd) {
		return xarCppRenderDataVariants(vs, env, tname, tvars, tpset, stblTp, kw, singleSame, nil, bset, nil)
	} else if alTruthy(isRec) {
		return alCat(xarCppRenderDataFwdDecls(vs, tname, tvars, cm, stbl, kw, singleSame, nil), aliasDef, xarCppRenderDataVariants(vs, env, tname, tvars, tpset, stblTp, kw, singleSame, nil, bset, nil))
	} else {
		return alCat(xarCppRenderDataVariants(vs, env, tname, tvars, tpset, stblTp, kw, singleSame, true, bset, nil), aliasDef)
	}
}

// Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a C++20 `using` alias.
func xarCppRenderTypeAliasEnv(form any, env any, stbl any) any {
	_tsym, tnameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	kw := xarEnvKw(env)
	cname := xarCppDeclPascal(tnameRaw, xarEnvCurmod(env), stbl, kw)
	tvars, tpset := xarCppDisambigTparams(tparams, kw, env, stbl, []any{cname})
	tdecl := xarCppFmtTparamsDeclOpts(tvars, true, nil)
	stblTp := xarStblWithTpset(stbl, tpset)
	rhs := xarCppRenderTypeTp(alHead(alTail(alTail(form))), kw, env, stblTp, tpset)
	return alCat(tdecl, "using ", cname, " = ", rhs, ";\n\n")
}

// Render `(import ...)` forms as clean C++20 `// using ...` / `// namespace ...` comments.
func xarCppRenderImport(args any, kw any) any {
	if ((args == nil) || (!symbolp(alHead(args)))) {
		return ""
	} else {
		mraw := alStr(alHead(args))
		ns := xarCppFmtModPath(mraw, kw)
		hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(args), nil, nil, nil, nil)
		if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) {
			return alCat("// using ", xarCppSanitizeComment(alCat(ns, "::{", stringJoin(xarExportNames(onlys, nil), ", "), "}"), nil), "\n")
		} else if alTruthy(hasAl) {
			return alCat("// namespace ", xarCppSanitizeComment(alCat(xarCppSanitizeIdent(alStr(alias), kw), " = ", ns), nil), "  (import ", xarCppSanitizeComment(mraw, nil), ")\n")
		} else {
			return alCat("// using namespace ", xarCppSanitizeComment(ns, nil), "  (import ", xarCppSanitizeComment(mraw, nil), ")\n")
		}
	}
}

// Compute last-definition indices for value/type deduplication plus the set of raw value names defined in this scope.
func xarCppScopeLastDefs(forms any, idx any, env any, stbl any, lastVal any, lastTy any, allTys any, rawVals any) (any, any, any, any) {
	if (forms == nil) {
		return lastVal, lastTy, allTys, rawVals
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		kw := xarEnvKw(env)
		cm := xarEnvCurmod(env)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarCppScopeLastDefs(rem, alWrap((idx + 1)), env, stbl, lastVal, lastTy, allTys, rawVals)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			if alTruthy(xarCppIsFnOrMacroP(f)) {
				fraw, _kt := xarCppFnFormInfo(f)
				cn := xarCppFnNameFor(fraw, cm, kw)
				return xarCppScopeLastDefs(
					rem,
					alWrap((idx + 1)),
					env,
					stbl,
					alPut(lastVal, cn, idx),
					lastTy,
					allTys,
					alPut(rawVals, fraw, true),
				)
			} else if (alEqual(hn, "defvar") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				raw := alStr(alHead(alTail(f)))
				vn := xarCppSanitizeIdent(raw, kw)
				return xarCppScopeLastDefs(
					rem,
					alWrap((idx + 1)),
					env,
					stbl,
					alPut(lastVal, vn, idx),
					lastTy,
					allTys,
					alPut(rawVals, raw, true),
				)
			} else if ((alTruthy(xarStrEq2(hn, "struct", "defstruct")) ||
					alTruthy(xarStrEq2(hn, "data", "deftype")) ||
					alEqual(hn, "type")) &&
				(flen >= 2) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_ts, traw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
				cn := xarCppDeclPascal(traw, cm, stbl, kw)
				tlow := stringDowncase(traw)
				return xarCppScopeLastDefs(
					rem,
					alWrap((idx + 1)),
					env,
					stbl,
					lastVal,
					alPut(lastTy, cn, idx),
					func() any { if alEqual(hn, "type") { return allTys }; return alPut(allTys, tlow, true) }(),
					rawVals,
				)
			} else {
				return xarCppScopeLastDefs(rem, alWrap((idx + 1)), env, stbl, lastVal, lastTy, allTys, rawVals)
			}
		}
	}
}

// Collect raw names of functions, macros, and `defvar`s directly defined inside a module body.
func xarCppModLocalVals(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if alTruthy(xarCppIsFnOrMacroP(f)) {
			fraw, _kt := xarCppFnFormInfo(f)
			return xarCppModLocalVals(rem, alPut(acc, fraw, true))
		} else if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEq(alHead(f), alSym("defvar")) &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f)))) {
			return xarCppModLocalVals(rem, alPut(acc, alStr(alHead(alTail(f))), true))
		} else {
			return xarCppModLocalVals(rem, acc)
		}
	}
}

// Check whether an expression references any symbol in `outer-vals` that is not shadowed by `local-vals`.
func xarCppExprRefsOuterP(expr any, outerVals any, localVals any) any {
	if symbolp(expr) {
		s := alStr(expr)
		return (alHas(outerVals, s) && (!(alHas(localVals, s))))
	} else if (!pairp(expr)) {
		return nil
	} else if (symbolp(alHead(expr)) &&
		(alEq(alHead(expr), alSym("quote")) || alEq(alHead(expr), alSym("quasiquote")))) {
		return nil
	} else {
		return alOr(
			xarCppExprRefsOuterP(alHead(expr), outerVals, localVals),
			func() any {
				return xarCppExprRefsOuterP(alTail(expr), outerVals, localVals)
			},
		)
	}
}

// Check whether an inline `(module ...)` body references any enclosing-scope `def`/`defmacro`/`defvar`.
func xarCppModRefsOuterP(modBody any, rawVals any) any {
	if (alLen(mapKeys(rawVals)) == 0) {
		return nil
	} else {
		lvals := xarCppModLocalVals(modBody, map[any]any{})
		return xarCppExprRefsOuterP(modBody, rawVals, lvals)
	}
}

// Test whether a top-level/module form is a type declaration (`struct`/`defstruct`/`data`/`deftype`/`type`).
func xarCppTypeDeclFormP(f any) any {
	return alAnd(
		pairp(f),
		func() any {
			return alAnd(
				symbolp(alHead(f)),
				func() any {
					return func() any {
						hn := alStr(alHead(f))
						flen := xarProperListLen(f)
						return alOr(
							alAnd(
								alOr(
									xarStrEq2(hn, "struct", "defstruct"),
									func() any {
										return xarStrEq2(hn, "data", "deftype")
									},
								),
								func() any {
									return ((flen >= 2) &&
										(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f)))))))
								},
							),
							func() any {
								return (alEqual(hn, "type") &&
									(flen >= 3) &&
									(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f)))))))
							},
						)
					}()
				},
			)
		},
	)
}

// Identify sibling `struct`/`data` types referenced before their definition so they get forward declarations and `AlBox<T>` boxing.
func xarCppFindFwdTypes(forms any, idx any, lastTy any, allTys any, defined any, env any, stbl any, needFwd any) any {
	if (forms == nil) {
		return needFwd
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		kw := xarEnvKw(env)
		cm := xarEnvCurmod(env)
		if (!alTruthy(xarCppTypeDeclFormP(f))) {
			return xarCppFindFwdTypes(rem, alWrap((idx + 1)), lastTy, allTys, defined, env, stbl, needFwd)
		} else {
			hn := alStr(alHead(f))
			_ts, traw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
			cn := xarCppDeclPascal(traw, cm, stbl, kw)
			tlow := stringDowncase(traw)
			if (!(alEqual(alGet(lastTy, cn), idx))) {
				return xarCppFindFwdTypes(rem, alWrap((idx + 1)), lastTy, allTys, defined, env, stbl, needFwd)
			} else {
				refs := func() any {
					if alTruthy(xarStrEq2(hn, "struct", "defstruct")) {
						fields := xarStructFieldsCtx(f, stbl, map[any]any{}, xarEnvToModCtx(env))
						return xarCppCollectFieldsTyRefs(fields, allTys, map[any]any{})
					} else if alTruthy(xarStrEq2(hn, "data", "deftype")) {
						return xarCppCollectVariantsTyRefs(alTail(alTail(f)), allTys, map[any]any{})
					} else if alEqual(hn, "type") {
						return xarCppCollectTyRefs(alHead(alTail(alTail(f))), allTys, map[any]any{})
					} else {
						return map[any]any{}
					}
				}()
				nf2 := xarCppMarkUndefRefs(mapKeys(refs), defined, tlow, needFwd)
				return xarCppFindFwdTypes(
					rem,
					alWrap((idx + 1)),
					lastTy,
					allTys,
					alPut(defined, tlow, true),
					env,
					stbl,
					nf2,
				)
			}
		}
	}
}

// Add any referenced type in `ks` that is neither already defined nor equal to `self-low` into `need-fwd`.
func xarCppMarkUndefRefs(ks any, defined any, selfLow any, needFwd any) any {
	if (ks == nil) {
		return needFwd
	} else {
		k := alHead(ks)
		return xarCppMarkUndefRefs(
			alTail(ks),
			defined,
			selfLow,
			func() any { if (alEqual(k, selfLow) || alHas(defined, k)) { return needFwd }; return alPut(needFwd, k, true) }(),
		)
	}
}

// Emit forward declarations (`struct B;` or variant structs + `using B = std::variant<...>;`) for sibling types referenced before definition.
func xarCppEmitFwdTypesLoop(forms any, idx any, lastTy any, needFwd any, env any, stbl any, acc any) any {
	if (forms == nil) {
		if (acc == nil) {
			return ""
		} else {
			return alCat(bytesConcat(reverse(acc)), "\n")
		}
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		kw := xarEnvKw(env)
		cm := xarEnvCurmod(env)
		if (!alTruthy(xarCppTypeDeclFormP(f))) {
			return xarCppEmitFwdTypesLoop(rem, alWrap((idx + 1)), lastTy, needFwd, env, stbl, acc)
		} else {
			hn := alStr(alHead(f))
			_ts, traw, tparams := xarSplitTypeHdr(alHead(alTail(f)))
			cn := xarCppDeclPascal(traw, cm, stbl, kw)
			tlow := stringDowncase(traw)
			if ((!(alEqual(alGet(lastTy, cn), idx))) || (!(alHas(needFwd, tlow)))) {
				return xarCppEmitFwdTypesLoop(rem, alWrap((idx + 1)), lastTy, needFwd, env, stbl, acc)
			} else if alTruthy(xarStrEq2(hn, "struct", "defstruct")) {
				tvars, _tpset := xarCppDisambigTparams(tparams, kw, env, stbl, []any{cn})
				tdecl := xarCppFmtTparamsDeclOpts(tvars, true, nil)
				return xarCppEmitFwdTypesLoop(
					rem,
					alWrap((idx + 1)),
					lastTy,
					needFwd,
					env,
					stbl,
					alCons(alCat(tdecl, "struct ", cn, ";\n"), acc),
				)
			} else if alTruthy(xarStrEq2(hn, "data", "deftype")) {
				vs := alTail(alTail(f))
				singleSame := alAnd(
					pairp(vs),
					func() any {
						return alAnd(
							(alTail(vs) == nil),
							func() any {
								return func() any {
									v0 := alHead(vs)
									vraw := func() any { if pairp(v0) { return alStr(alHead(v0)) }; return alStr(v0) }()
									return alEqual(xarCppDeclPascal(vraw, cm, stbl, kw), cn)
								}()
							},
						)
					},
				)
				declNames := xarCppDataDeclNames(vs, cn, cm, stbl, kw, singleSame, nil)
				tvars, _tpset := xarCppDisambigTparams(tparams, kw, env, stbl, declNames)
				tdecl := xarCppFmtTparamsDeclOpts(tvars, true, nil)
				vtypes := xarCppDataVariantTypes(vs, cn, tvars, cm, stbl, kw, singleSame, nil)
				vfwds := xarCppRenderDataFwdDecls(vs, cn, tvars, cm, stbl, kw, singleSame, nil)
				alias := func() any {
					if alTruthy(singleSame) {
						return ""
					} else if (vtypes == nil) {
						return alCat(tdecl, "using ", cn, " = std::monostate;\n")
					} else {
						return alCat(tdecl, "using ", cn, " = std::variant<", stringJoin(vtypes, ", "), ">;\n")
					}
				}()
				return xarCppEmitFwdTypesLoop(
					rem,
					alWrap((idx + 1)),
					lastTy,
					needFwd,
					env,
					stbl,
					alCons(alCat(vfwds, alias), acc),
				)
			} else {
				return xarCppEmitFwdTypesLoop(rem, alWrap((idx + 1)), lastTy, needFwd, env, stbl, acc)
			}
		}
	}
}

// Partition `forms` into Pass 1 (exports, imports, types, and modules in source order) and Pass 2 (`def`/`defmacro`/`defvar`/split module values/exprs).
func xarCppPartitionScope(forms any, idx any, rawVals any, p1 any, p2 any, splitMods any) (any, any, any) {
	if (forms == nil) {
		return reverse(p1), reverse(p2), splitMods
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		isPair := (pairp(f) && symbolp(alHead(f)))
		hn := func() any { if alTruthy(isPair) { return alStr(alHead(f)) }; return "" }()
		flen := func() any { if alTruthy(isPair) { return xarProperListLen(f) }; return 0 }()
		isMod := alAnd(
			isPair,
			func() any {
				return (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f))))
			},
		)
		if alTruthy(isMod) {
			if alTruthy(xarCppModRefsOuterP(alTail(alTail(f)), rawVals)) {
				return xarCppPartitionScope(
					rem,
					alWrap((idx + 1)),
					rawVals,
					alCons(alCons(idx, f), p1),
					alCons(alCons(idx, f), p2),
					alPut(splitMods, idx, true),
				)
			} else {
				return xarCppPartitionScope(rem, alWrap((idx + 1)), rawVals, alCons(alCons(idx, f), p1), p2, splitMods)
			}
		} else if (alTruthy(xarCppTypeDeclFormP(f)) ||
			alTruthy(xarTraitFormP(f)) ||
			(alTruthy(isPair) &&
				(alEqual(hn, "import") ||
					alEqual(hn, "export") ||
					alEqual(hn, "extern-c") ||
					alEqual(hn, "export-c")))) {
			return xarCppPartitionScope(rem, alWrap((idx + 1)), rawVals, alCons(alCons(idx, f), p1), p2, splitMods)
		} else {
			return xarCppPartitionScope(rem, alWrap((idx + 1)), rawVals, p1, alCons(alCons(idx, f), p2), splitMods)
		}
	}
}

// Build the set of `all-tys` minus `defined` (i.e. types in this scope not yet defined at the current Pass-1 point).
func xarCppDiffSets(ks any, defined any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xarCppDiffSets(
			alTail(ks),
			defined,
			func() any { if alHas(defined, k) { return acc }; return alPut(acc, k, true) }(),
		)
	}
}

// Render the Pass 1 (type/import/export) half of a split `(module ...)` and return saved state for its Pass 2 half.
func xarCppRenderModuleP1(form any, env any, stbl any, annotate any, docmap any, docPfx any) (any, any) {
	mname := alStr(alHead(alTail(form)))
	mlow := stringDowncase(mname)
	kw := xarEnvKw(env)
	ns := xarCppFmtModPath(mname, kw)
	body := alTail(alTail(form))
	menv0 := xarEnvWithMod(
		xarEnvWithUsed(xarCppEnvEmpty(stbl), xarEnvUsed(env)),
		mlow,
		map[any]any{},
		map[any]any{},
	)
	menv := xarCppEnvSeedTopDefs(body, menv0)
	lastVal, lastTy, allTys, rawVals := xarCppScopeLastDefs(
	body,
	0,
	menv,
	stbl,
	map[any]any{},
	map[any]any{},
	map[any]any{},
	map[any]any{},
)
	mp1, mp2, msplit := xarCppPartitionScope(body, 0, rawVals, nil, nil, map[any]any{})
	needFwd := xarCppFindFwdTypes(body, 0, lastTy, allTys, map[any]any{}, menv, stbl, map[any]any{})
	typeFwds := xarCppEmitFwdTypesLoop(body, 0, lastTy, needFwd, menv, stbl, nil)
	menv1, mp1Str, msplitSt := xarCppRenderPass1(
	mp1,
	lastTy,
	allTys,
	needFwd,
	map[any]any{},
	msplit,
	map[any]any{},
	stbl,
	annotate,
	menv,
	docmap,
	docPfx,
	nil,
)
	p1Inner := alCat(typeFwds, mp1Str)
	p1Code := func() any { if (alLen(p1Inner) == 0) { return "" }; return alCat("namespace ", ns, " {\n\n", p1Inner, "}  // namespace ", ns, "\n\n") }()
	state := []any{ns, body, menv1, lastVal, mp2, msplit, msplitSt, docPfx, (alLen(p1Code) > 0)}
	return p1Code, state
}

// Render Pass 1 forms (exports, imports, types, and modules in source order) before function forward decls.
func xarCppRenderPass1(items any, lastTy any, allTys any, fwdTypes any, defined any, splitMods any, splitStates any, stbl any, annotate any, env any, docmap any, docPfx any, acc any) (any, any, any) {
	if (items == nil) {
		return env, bytesConcat(reverse(acc)), splitStates
	} else {
		item := alHead(items)
		idx := alHead(item)
		f := alTail(item)
		rem := alTail(items)
		hn := func() any { if (pairp(f) && symbolp(alHead(f))) { return alStr(alHead(f)) }; return "" }()
		kw := xarEnvKw(env)
		cm := xarEnvCurmod(env)
		if alEqual(hn, "import") {
			env2 := xarCppEnvApplyImport(env, f, stbl)
			code := xarCppRenderImport(alTail(f), kw)
			nextIsImp := (pairp(rem) &&
				pairp(alTail(alHead(rem))) &&
				symbolp(alHead(alTail(alHead(rem)))) &&
				alEqual(alStr(alHead(alTail(alHead(rem)))), "import"))
			code2 := func() any { if ((!alTruthy(nextIsImp)) && (alLen(code) > 0)) { return alCat(code, "\n") }; return code }()
			ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
			return xarCppRenderPass1(
				rem,
				lastTy,
				allTys,
				fwdTypes,
				defined,
				splitMods,
				splitStates,
				stbl,
				annotate,
				env2,
				docmap,
				docPfx,
				alCons(code2, alCons(ann, acc)),
			)
		} else if alEqual(hn, "export") {
			code := alCat("// export: ", xarCppSanitizeComment(stringJoin(xarExportNames(alTail(f), nil), ", "), nil), "\n\n")
			ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
			return xarCppRenderPass1(
				rem,
				lastTy,
				allTys,
				fwdTypes,
				defined,
				splitMods,
				splitStates,
				stbl,
				annotate,
				env,
				docmap,
				docPfx,
				alCons(code, alCons(ann, acc)),
			)
		} else if alEqual(hn, "extern-c") {
			code := xarRenderExternC(f, env, "cpp")
			ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
			return xarCppRenderPass1(
				rem,
				lastTy,
				allTys,
				fwdTypes,
				defined,
				splitMods,
				splitStates,
				stbl,
				annotate,
				env,
				docmap,
				docPfx,
				alCons(code, alCons(ann, acc)),
			)
		} else if alEqual(hn, "export-c") {
			code := xarRenderExportC(f, env, "cpp")
			ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
			return xarCppRenderPass1(
				rem,
				lastTy,
				allTys,
				fwdTypes,
				defined,
				splitMods,
				splitStates,
				stbl,
				annotate,
				env,
				docmap,
				docPfx,
				alCons(code, alCons(ann, acc)),
			)
		} else if alTruthy(xarTraitFormP(f)) {
			code := xarCppRenderTraitEnv(f, env, stbl)
			ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
			doc := xarCppRenderDocblockFor(f, docmap, docPfx, idx)
			return xarCppRenderPass1(
				rem,
				lastTy,
				allTys,
				fwdTypes,
				defined,
				splitMods,
				splitStates,
				stbl,
				annotate,
				env,
				docmap,
				docPfx,
				alCons(code, alCons(doc, alCons(ann, acc))),
			)
		} else if alEqual(hn, "module") {
			cpfx := func() any { if alEqual(docPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return "" }()
			if alHas(splitMods, idx) {
				p1Code, mstate := xarCppRenderModuleP1(f, env, stbl, annotate, docmap, cpfx)
				ann := func() any { if (alTruthy(annotate) && (alLen(p1Code) > 0)) { return xarCppAnnotateLine(f) }; return "" }()
				doc := func() any { if (alLen(p1Code) > 0) { return xarCppRenderDocblockFor(f, docmap, docPfx, idx) }; return "" }()
				acc2 := func() any { if (alLen(p1Code) > 0) { return alCons(p1Code, alCons(doc, alCons(ann, acc))) }; return acc }()
				return xarCppRenderPass1(
					rem,
					lastTy,
					allTys,
					fwdTypes,
					defined,
					splitMods,
					alPut(splitStates, idx, mstate),
					stbl,
					annotate,
					env,
					docmap,
					docPfx,
					acc2,
				)
			} else {
				code := xarCppRenderModuleEnv(f, env, stbl, annotate, docmap, cpfx)
				ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
				doc := xarCppRenderDocblockFor(f, docmap, docPfx, idx)
				return xarCppRenderPass1(
					rem,
					lastTy,
					allTys,
					fwdTypes,
					defined,
					splitMods,
					splitStates,
					stbl,
					annotate,
					env,
					docmap,
					docPfx,
					alCons(code, alCons(doc, alCons(ann, acc))),
				)
			}
		} else {
			_ts, traw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
			cn := xarCppDeclPascal(traw, cm, stbl, kw)
			tlow := stringDowncase(traw)
			if (!(alEqual(alGet(lastTy, cn), idx))) {
				return xarCppRenderPass1(
					rem,
					lastTy,
					allTys,
					fwdTypes,
					defined,
					splitMods,
					splitStates,
					stbl,
					annotate,
					env,
					docmap,
					docPfx,
					acc,
				)
			} else {
				undefSet := xarCppDiffSets(mapKeys(allTys), defined, map[any]any{})
				code := func() any {
					if alTruthy(xarStrEq2(hn, "struct", "defstruct")) {
						return xarCppRenderDefstructEnv(f, env, stbl, fwdTypes, undefSet)
					} else if alTruthy(xarStrEq2(hn, "data", "deftype")) {
						return xarCppRenderDataEnv(f, env, stbl, fwdTypes, undefSet)
					} else {
						return xarCppRenderTypeAliasEnv(f, env, stbl)
					}
				}()
				ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
				doc := xarCppRenderDocblockFor(f, docmap, docPfx, idx)
				return xarCppRenderPass1(
					rem,
					lastTy,
					allTys,
					fwdTypes,
					alPut(defined, tlow, true),
					splitMods,
					splitStates,
					stbl,
					annotate,
					env,
					docmap,
					docPfx,
					alCons(code, alCons(doc, alCons(ann, acc))),
				)
			}
		}
	}
}

// Add both bare symbol and trailing `/member` suffix into `acc` so cross-module references match split-module forward decls.
func xarCppAddMemberRefs(ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		s := alHead(ks)
		sl := xarLastSlashLoop(s, 0, alLen(s), -1)
		a1 := alPut(acc, s, true)
		a2 := func() any { if ((sl > 0) && (alWrap((sl + 1)) < alLen(s))) { return alPut(a1, alSub(s, alWrap((sl + 1)), alLen(s)), true) }; return a1 }()
		return xarCppAddMemberRefs(alTail(ks), a2)
	}
}

// Collect prototypes for functions inside a split module referenced by any earlier form in the enclosing scope.
func xarCppCollectModNeededProtos(body any, idx any, lastVal any, wantRefs any, menv any, stbl any, acc any) any {
	if (body == nil) {
		return bytesConcat(reverse(acc))
	} else {
		f := alHead(body)
		kw := xarEnvKw(menv)
		cm := xarEnvCurmod(menv)
		fraw, ktag := xarCppFnFormInfo(f)
		isSurv := ((!(fraw == nil)) && alEqual(alGet(lastVal, xarCppFnNameFor(fraw, cm, kw)), idx))
		proto := func() any { if (alTruthy(isSurv) && alHas(wantRefs, fraw)) { return xarCppRenderDefunProto(f, ktag, menv, stbl) }; return "" }()
		acc2 := func() any { if (alLen(proto) > 0) { return alCons(proto, acc) }; return acc }()
		return xarCppCollectModNeededProtos(
			alTail(body),
			alWrap((idx + 1)),
			lastVal,
			wantRefs,
			menv,
			stbl,
			acc2,
		)
	}
}

// Emit `namespace M { protos... }` forward decls for split modules whose functions are referenced by earlier enclosing forms.
func xarCppEmitSplitModFwds(forms any, idx any, splitMods any, splitStates any, seenRefs any, stbl any, acc any) any {
	if (forms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if alHas(splitMods, idx) {
			st := alGet(splitStates, idx)
			ns := alAt(st, 0)
			body := alAt(st, 1)
			menv1 := alAt(st, 2)
			mlastVal := alAt(st, 3)
			want := xarCppAddMemberRefs(mapKeys(seenRefs), map[any]any{})
			protos := xarCppCollectModNeededProtos(body, 0, mlastVal, want, menv1, stbl, nil)
			blk := func() any { if (alLen(protos) == 0) { return "" }; return alCat("namespace ", ns, " {\n", protos, "}  // namespace ", ns, "\n\n") }()
			seen2 := xarCppCollectFormRefs(f, seenRefs)
			return xarCppEmitSplitModFwds(
				rem,
				alWrap((idx + 1)),
				splitMods,
				splitStates,
				seen2,
				stbl,
				func() any { if (alLen(blk) > 0) { return alCons(blk, acc) }; return acc }(),
			)
		} else {
			skip := (pairp(f) &&
				symbolp(alHead(f)) &&
				(alEq(alHead(f), alSym("export")) || alEq(alHead(f), alSym("import"))))
			seen2 := func() any { if alTruthy(skip) { return seenRefs }; return xarCppCollectFormRefs(f, seenRefs) }()
			return xarCppEmitSplitModFwds(rem, alWrap((idx + 1)), splitMods, splitStates, seen2, stbl, acc)
		}
	}
}

// Render the Pass 2 (value definitions, internal forward decls, and init blocks) half of a split `(module ...)`.
func xarCppRenderModuleP2(mstate any, stbl any, annotate any, docmap any) any {
	ns := alAt(mstate, 0)
	body := alAt(mstate, 1)
	menv1 := alAt(mstate, 2)
	mlastVal := alAt(mstate, 3)
	mp2 := alAt(mstate, 4)
	msplit := alAt(mstate, 5)
	msplitSt := alAt(mstate, 6)
	cpfx := alAt(mstate, 7)
	mfnFwds, mfwdSet := xarCppCollectFwdDeclsLoop(
	body,
	0,
	mlastVal,
	nil,
	map[any]any{},
	menv1,
	stbl,
	nil,
	map[any]any{},
)
	msplitFwds := func() any { if (alLen(mapKeys(msplit)) == 0) { return "" }; return xarCppEmitSplitModFwds(body, 0, msplit, msplitSt, map[any]any{}, stbl, nil) }()
	mp2Str := xarCppRenderPass2(
		mp2,
		mlastVal,
		msplitSt,
		alPut(stbl, "__cpp_fwd_fns", mfwdSet),
		annotate,
		menv1,
		docmap,
		cpfx,
		nil,
	)
	inner := alCat(mfnFwds, msplitFwds, mp2Str)
	if (alLen(inner) == 0) {
		return ""
	} else {
		return alCat("namespace ", ns, " {\n\n", inner, "}  // namespace ", ns, "\n\n")
	}
}

// Render Pass 2 forms (`def`/`defmacro`/`defvar`/split module values/top-level exprs) skipping shadowed redefinitions.
func xarCppRenderPass2(items any, lastVal any, splitStates any, stbl any, annotate any, env any, docmap any, docPfx any, acc any) any {
	if (items == nil) {
		return bytesConcat(reverse(acc))
	} else {
		item := alHead(items)
		idx := alHead(item)
		f := alTail(item)
		rem := alTail(items)
		kw := xarEnvKw(env)
		cm := xarEnvCurmod(env)
		if alTruthy(xarImplFormP(f)) {
			code := xarCppRenderImplEnv(f, env, stbl)
			ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
			doc := xarCppRenderDocblockFor(f, docmap, docPfx, idx)
			return xarCppRenderPass2(
				rem,
				lastVal,
				splitStates,
				stbl,
				annotate,
				env,
				docmap,
				docPfx,
				alCons(code, alCons(doc, alCons(ann, acc))),
			)
		} else if alTruthy(xarCppIsFnOrMacroP(f)) {
			fraw, ktag := xarCppFnFormInfo(f)
			cn := xarCppFnNameFor(fraw, cm, kw)
			if (!(alEqual(alGet(lastVal, cn), idx))) {
				return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, acc)
			} else {
				code := xarCppRenderDefunEnv(f, ktag, env, stbl)
				ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
				doc := xarCppRenderDocblockFor(f, docmap, docPfx, idx)
				return xarCppRenderPass2(
					rem,
					lastVal,
					splitStates,
					stbl,
					annotate,
					env,
					docmap,
					docPfx,
					alCons(code, alCons(doc, alCons(ann, acc))),
				)
			}
		} else if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(alStr(alHead(f)), "defvar") &&
			(xarProperListLen(f) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			vn := xarCppSanitizeIdent(alStr(alHead(alTail(f))), kw)
			if (!(alEqual(alGet(lastVal, vn), idx))) {
				return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, acc)
			} else {
				vval := func() any { if (xarProperListLen(f) >= 3) { return xarCppRenderExpr(alHead(alTail(alTail(f))), env, stbl) }; return "nullptr" }()
				ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
				doc := xarCppRenderDocblockFor(f, docmap, docPfx, idx)
				return xarCppRenderPass2(
					rem,
					lastVal,
					splitStates,
					stbl,
					annotate,
					env,
					docmap,
					docPfx,
					alCons(alCat("inline auto ", vn, " = ", vval, ";\n\n"), alCons(doc, alCons(ann, acc))),
				)
			}
		} else if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(alStr(alHead(f)), "module") &&
			(xarProperListLen(f) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			mstate := func() any { if (splitStates == nil) { return nil }; return alGet(splitStates, idx) }()
			if (!(mstate == nil)) {
				code := xarCppRenderModuleP2(mstate, stbl, annotate, docmap)
				hadP1 := alAt(mstate, 8)
				ann := func() any { if (alTruthy(annotate) && (!alTruthy(hadP1)) && (alLen(code) > 0)) { return xarCppAnnotateLine(f) }; return "" }()
				doc := func() any { if ((!alTruthy(hadP1)) && (alLen(code) > 0)) { return xarCppRenderDocblockFor(f, docmap, docPfx, idx) }; return "" }()
				acc2 := func() any { if (alLen(code) > 0) { return alCons(code, alCons(doc, alCons(ann, acc))) }; return acc }()
				return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, acc2)
			} else {
				cpfx := func() any { if alEqual(docPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return "" }()
				code := xarCppRenderModuleEnv(f, env, stbl, annotate, docmap, cpfx)
				ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
				doc := xarCppRenderDocblockFor(f, docmap, docPfx, idx)
				return xarCppRenderPass2(
					rem,
					lastVal,
					splitStates,
					stbl,
					annotate,
					env,
					docmap,
					docPfx,
					alCons(code, alCons(doc, alCons(ann, acc))),
				)
			}
		} else {
			muts0 := xarCppCollectMuts(f, map[any]any{})
			muts := func() any { if (alLen(mapKeys(muts0)) == 0) { return nil }; return muts0 }()
			stblIn := alPut(xarCppStblInFn(stbl), "__cpp_muts", muts)
			code := alCat("[[maybe_unused]] static const int xar_init_", alStr(idx), " = []() -> int {\n", xarCppRenderStmts([]any{f}, "void", 1, env, stblIn, nil, nil), "  return 0;\n}();\n\n")
			ann := func() any { if alTruthy(annotate) { return xarCppAnnotateLine(f) }; return "" }()
			return xarCppRenderPass2(
				rem,
				lastVal,
				splitStates,
				stbl,
				annotate,
				env,
				docmap,
				docPfx,
				alCons(code, alCons(ann, acc)),
			)
		}
	}
}

// Render a full C++20 scope (top-level or namespace): type forward decls -> Pass 1 types/imports/modules -> O(N) struct/fn/macro/split-mod forward decls -> Pass 2 defs/inits.
func xarCppRenderScope(forms any, env any, stbl any, annotate any, docmap any, docPfx any) any {
	lastVal, lastTy, allTys, rawVals := xarCppScopeLastDefs(
	forms,
	0,
	env,
	stbl,
	map[any]any{},
	map[any]any{},
	map[any]any{},
	map[any]any{},
)
	p1, p2, splitMods := xarCppPartitionScope(forms, 0, rawVals, nil, nil, map[any]any{})
	needFwd := xarCppFindFwdTypes(forms, 0, lastTy, allTys, map[any]any{}, env, stbl, map[any]any{})
	typeFwds := xarCppEmitFwdTypesLoop(forms, 0, lastTy, needFwd, env, stbl, nil)
	env1, p1Str, splitStates := xarCppRenderPass1(
	p1,
	lastTy,
	allTys,
	needFwd,
	map[any]any{},
	splitMods,
	map[any]any{},
	stbl,
	annotate,
	env,
	docmap,
	docPfx,
	nil,
)
	fnFwds0, fwdSet := xarCppCollectFwdDeclsLoop(
	forms,
	0,
	lastVal,
	rawVals,
	map[any]any{},
	env1,
	stbl,
	nil,
	map[any]any{},
)
	fnFwds := func() any { if (alLen(fnFwds0) == 0) { return "" }; return alCat(xarCppCollectStructFwdsLoop(forms, 0, lastTy, env1, stbl, nil), fnFwds0) }()
	splitFwds := func() any { if (alLen(mapKeys(splitMods)) == 0) { return "" }; return xarCppEmitSplitModFwds(forms, 0, splitMods, splitStates, map[any]any{}, stbl, nil) }()
	p2Str := xarCppRenderPass2(
		p2,
		lastVal,
		splitStates,
		alPut(stbl, "__cpp_fwd_fns", fwdSet),
		annotate,
		env1,
		docmap,
		docPfx,
		nil,
	)
	return alCat(typeFwds, p1Str, fnFwds, splitFwds, p2Str)
}

// Render a `(module ...)` block as a C++20 `namespace mod::path { ... }  // namespace mod::path` block.
func xarCppRenderModuleEnv(form any, env any, stbl any, annotate any, docmap any, docPfx any) any {
	mname := alStr(alHead(alTail(form)))
	mlow := stringDowncase(mname)
	kw := xarEnvKw(env)
	ns := xarCppFmtModPath(mname, kw)
	body := alTail(alTail(form))
	menv0 := xarEnvWithMod(
		xarEnvWithUsed(xarCppEnvEmpty(stbl), xarEnvUsed(env)),
		mlow,
		map[any]any{},
		map[any]any{},
	)
	menv := xarCppEnvSeedTopDefs(body, menv0)
	bstr := xarCppRenderScope(body, menv, stbl, annotate, docmap, docPfx)
	return alCat("namespace ", ns, " {\n\n", bstr, "}  // namespace ", ns, "\n\n")
}

// Emit lightweight C++20 definitions only for the `Al*` types and `sexp`/`al_*` helpers referenced in the rendered body.
func xarCppPreludeCode(used any) any {
	return alCat(func() any { if (alHas(used, "AlSym") || alHas(used, "al_sym")) { return alCat("struct AlSym {\n", "  std::string name;\n", "  bool operator==(const AlSym&) const = default;\n", "};\n", "template <> struct std::hash<AlSym> {\n", "  std::size_t operator()(const AlSym& s) const noexcept { return std::hash<std::string>{}(s.name); }\n", "};\n\n") }; return "" }(), func() any { if alHas(used, "AlPid") { return alCat("template <typename M = void>\n", "struct AlPid {\n", "  int64_t id{};\n", "  AlPid() = default;\n", "  AlPid(int64_t v) : id(v) {}\n", "  template <typename U, std::enable_if_t<!std::is_same_v<U, M> && (std::is_void_v<U> || std::is_void_v<M>), int> = 0>\n", "  AlPid(const AlPid<U>& o) : id(o.id) {}\n", "  operator int64_t() const { return id; }\n", "  bool operator==(const AlPid&) const = default;\n", "};\n\n") }; return "" }(), func() any { if (alHas(used, "AlBox") || alHas(used, "al_unbox")) { return alCat("template <typename T, typename U> struct al_box_accepts : std::is_same<T, U> {};\n", "template <typename... Alts, typename U>\n", "struct al_box_accepts<std::variant<Alts...>, U>\n", "  : std::bool_constant<std::is_same_v<std::variant<Alts...>, U> || (std::is_same_v<Alts, U> || ...)> {};\n", "template <typename T> struct AlBox {\n", "  std::shared_ptr<T> ptr;\n", "  AlBox() = default;\n", "  AlBox(std::nullptr_t) : ptr(nullptr) {}\n", "  AlBox(std::shared_ptr<T> p) : ptr(std::move(p)) {}\n", "  template <typename U, std::enable_if_t<al_box_accepts<T, std::decay_t<U>>::value, int> = 0>\n", "  AlBox(U&& v) : ptr(std::make_shared<T>(std::forward<U>(v))) {}\n", "  const T& operator*() const { return *ptr; }\n", "  T& operator*() { return *ptr; }\n", "  const T* operator->() const { return ptr.get(); }\n", "  T* operator->() { return ptr.get(); }\n", "  explicit operator bool() const { return ptr != nullptr; }\n", "  bool is_null() const { return ptr == nullptr; }\n", "  operator const T&() const { return *ptr; }\n", "};\n\n") }; return "" }(), func() any { if alHas(used, "AlVal") { return alCat("struct AlVal {\n", "  enum class Kind : uint8_t { Nil, Bool, Int, F64, Str, Sym, Other } kind = Kind::Nil;\n", "  int64_t iv = 0;\n", "  double fv = 0.0;\n", "  std::string sv{};\n", "  AlVal() = default;\n", "  AlVal(std::nullptr_t) : kind(Kind::Nil) {}\n", "  AlVal(bool b) : kind(b ? Kind::Bool : Kind::Nil), iv(b ? 1 : 0) {}\n", "  template <typename T, std::enable_if_t<std::is_integral_v<std::decay_t<T>> && !std::is_same_v<std::decay_t<T>, bool>, int> = 0>\n", "  AlVal(T x) : kind(Kind::Int), iv(static_cast<int64_t>(x)) {}\n", "  template <typename T, std::enable_if_t<std::is_floating_point_v<std::decay_t<T>>, int> = 0>\n", "  AlVal(T x) : kind(Kind::F64), fv(static_cast<double>(x)) {}\n", "  AlVal(std::string s) : kind(Kind::Str), sv(std::move(s)) {}\n", "  AlVal(const char* s) : kind(s ? Kind::Str : Kind::Nil), sv(s ? s : \"\") {}\n", "  AlVal(const AlVal&) = default;\n", "  AlVal(AlVal&&) = default;\n", "  AlVal& operator=(const AlVal&) = default;\n", "  AlVal& operator=(AlVal&&) = default;\n", "  template <typename T, std::enable_if_t<\n", "    !std::is_same_v<std::decay_t<T>, AlVal> &&\n", "    !std::is_same_v<std::decay_t<T>, std::nullptr_t> &&\n", "    !std::is_same_v<std::decay_t<T>, bool> &&\n", "    !std::is_integral_v<std::decay_t<T>> &&\n", "    !std::is_floating_point_v<std::decay_t<T>> &&\n", "    !std::is_same_v<std::decay_t<T>, std::string> &&\n", "    !std::is_same_v<std::decay_t<T>, const char*> &&\n", "    !std::is_same_v<std::decay_t<T>, char*>, int> = 0>\n", "  AlVal(T&& x) : kind(Kind::Other) {\n", "    if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) {\n", "      kind = Kind::Sym; sv = x.name;\n", "    } else if constexpr (requires { x.has_value(); *x; }) {\n", "      if (x.has_value()) *this = AlVal(*x);\n", "      else kind = Kind::Nil;\n", "    } else { (void)x; }\n", "  }\n", "  bool is_null() const { return kind == Kind::Nil; }\n", "  bool is_int() const { return kind == Kind::Int; }\n", "  bool is_f64() const { return kind == Kind::F64; }\n", "  bool is_str() const { return kind == Kind::Str; }\n", "  bool is_sym() const { return kind == Kind::Sym; }\n", "  explicit operator bool() const { return !is_null(); }\n", "  operator int64_t() const { return kind == Kind::Int ? iv : (kind == Kind::F64 ? static_cast<int64_t>(fv) : 0); }\n", "  explicit operator double() const { return kind == Kind::F64 ? fv : (kind == Kind::Int ? static_cast<double>(iv) : 0.0); }\n", "  operator std::string() const { return sv; }\n", func() any { if (alHas(used, "AlSym") || alHas(used, "al_sym")) { return "  operator AlSym() const { return AlSym{sv}; }\n" }; return "" }(), "  template <typename T> operator std::vector<T>() const { return {}; }\n", "  template <typename K, typename V> operator std::unordered_map<K, V>() const { return {}; }\n", "  template <typename A, typename B> operator std::pair<A, B>() const { return {}; }\n", "  template <typename... Ts> operator std::tuple<Ts...>() const { return {}; }\n", "  template <typename T> const T* try_as() const { return nullptr; }\n", "  template <typename... Args> AlVal operator()(Args&&...) const { return {}; }\n", "  AlVal operator-() const {\n", "    if (kind == Kind::Int) return AlVal(static_cast<int64_t>(0ULL - static_cast<uint64_t>(iv)));\n", "    if (kind == Kind::F64) return AlVal(-fv);\n", "    return {};\n", "  }\n", "  AlVal operator~() const { return kind == Kind::Int ? AlVal(~iv) : AlVal{}; }\n", "  bool operator!() const { return is_null(); }\n", "  template <typename T> static constexpr bool is_mix_v = std::is_arithmetic_v<std::decay_t<T>> || std::is_same_v<std::decay_t<T>, std::nullptr_t> || std::is_same_v<std::decay_t<T>, std::string> || std::is_same_v<std::decay_t<T>, const char*>;\n", "  template <typename A, typename B> static constexpr bool is_mixed_pair_v = (std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>) || (is_mix_v<A> && std::is_same_v<std::decay_t<B>, AlVal>);\n", "  friend AlVal operator+(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) + static_cast<uint64_t>(b.iv)));\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv + b.fv);\n", "    return {};\n", "  }\n", "  friend AlVal operator-(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) - static_cast<uint64_t>(b.iv)));\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv - b.fv);\n", "    return {};\n", "  }\n", "  friend AlVal operator*(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) * static_cast<uint64_t>(b.iv)));\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv * b.fv);\n", "    return {};\n", "  }\n", "  friend AlVal operator/(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv / b.fv);\n", "    return {};\n", "  }\n", "  friend AlVal operator%(const AlVal&, const AlVal&) { return {}; }\n", "  friend AlVal operator<<(const AlVal&, const AlVal&) { return {}; }\n", "  friend AlVal operator>>(const AlVal&, const AlVal&) { return {}; }\n", "  friend AlVal operator&(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv & b.iv) : AlVal{}; }\n", "  friend AlVal operator|(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv | b.iv) : AlVal{}; }\n", "  friend AlVal operator^(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv ^ b.iv) : AlVal{}; }\n", "  friend bool operator==(const AlVal& a, const AlVal& b) {\n", "    if (a.kind != b.kind) return false;\n", "    switch (a.kind) {\n", "      case Kind::Nil: return true;\n", "      case Kind::Bool:\n", "      case Kind::Int: return a.iv == b.iv;\n", "      case Kind::F64: return a.fv == b.fv;\n", "      case Kind::Str:\n", "      case Kind::Sym: return a.sv == b.sv;\n", "      default: return false;\n", "    }\n", "  }\n", "  friend bool operator<(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv < b.iv;\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv < b.fv;\n", "    return false;\n", "  }\n", "  friend bool operator<=(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv <= b.iv;\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv <= b.fv;\n", "    return false;\n", "  }\n", "  friend bool operator>(const AlVal& a, const AlVal& b) { return b < a; }\n", "  friend bool operator>=(const AlVal& a, const AlVal& b) { return b <= a; }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator+(const A& a, const B& b) { return AlVal(a) + AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator-(const A& a, const B& b) { return AlVal(a) - AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator*(const A& a, const B& b) { return AlVal(a) * AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator/(const A& a, const B& b) { return AlVal(a) / AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator%(const A& a, const B& b) { return AlVal(a) % AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator&(const A& a, const B& b) { return AlVal(a) & AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator|(const A& a, const B& b) { return AlVal(a) | AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator^(const A& a, const B& b) { return AlVal(a) ^ AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>, int> = 0> friend bool operator==(const A& a, const B& b) { return a == AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<(const A& a, const B& b) { return AlVal(a) < AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<=(const A& a, const B& b) { return AlVal(a) <= AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>(const A& a, const B& b) { return AlVal(b) < AlVal(a); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>=(const A& a, const B& b) { return AlVal(b) <= AlVal(a); }\n", "};\n", "template <> struct std::hash<AlVal> {\n", "  std::size_t operator()(const AlVal& v) const noexcept {\n", "    return std::hash<int64_t>{}(v.iv) ^ std::hash<std::string>{}(v.sv);\n", "  }\n", "};\n\n") }; return "" }(), func() any { if alHas(used, "AlPair") { return alCat("struct AlPair {\n", "  AlVal head;\n", "  AlVal tail;\n", "  template <typename A, typename B>\n", "  operator std::pair<A, B>() const { return {static_cast<A>(head), static_cast<B>(tail)}; }\n", "};\n\n") }; return "" }(), func() any { if alHas(used, "AlMap") { return "using AlMap = std::unordered_map<AlVal, AlVal>;\n\n" }; return "" }(), func() any { if alHas(used, "al_sym") { return "inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }\n" }; return "" }(), func() any { if alHas(used, "sexp") { return "template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_list") { return "template <typename... Args> inline AlVal al_list(Args&&...) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_is_null") { return alCat("template <typename T> inline bool al_is_null(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return true; }\n", "  else if constexpr (std::is_same_v<D, bool>) return !x;\n", "  else if constexpr (requires { x.is_null(); }) return x.is_null();\n", "  else if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_is_null(*x);\n", "  else if constexpr (requires { x.has_value(); }) return !x.has_value();\n", "  else if constexpr (std::is_pointer_v<std::remove_cv_t<std::remove_reference_t<T>>>) return x == nullptr;\n", "  else { (void)x; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_list_empty") { return alCat("template <typename T> inline bool al_list_empty(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);\n", "  else if constexpr (!std::is_same_v<D, std::string> &&\n", "                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();\n", "  else return al_is_null(x);\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_truthy") { return "template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }\n" }; return "" }(), func() any { if alHas(used, "al_narrow") { return alCat("template <typename R, typename T> inline R al_narrow(T&& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_same_v<D, R>) return static_cast<T&&>(x);\n", "  else if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return R{}; }\n", "  else if constexpr (requires { typename R::value_type; std::declval<const R&>().has_value(); *std::declval<const R&>(); }) {\n", "    if constexpr (requires { x.is_null(); }) return x.is_null() ? R{} : R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));\n", "    else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? R(al_narrow<typename R::value_type>(*x)) : R{};\n", "    else return R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));\n", "  } else if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_narrow<R>(*x) : R{};\n", "  else if constexpr (!std::is_pointer_v<D> && requires { static_cast<bool>(x); *x; }) return static_cast<bool>(x) ? al_narrow<R>(*x) : R{};\n", "  else if constexpr (!std::is_same_v<R, std::string> && !std::is_same_v<D, std::string> &&\n", "                     requires { typename R::value_type; std::declval<R&>().push_back(std::declval<typename R::value_type>()); } &&\n", "                     requires { x.begin(); x.end(); x.size(); }) {\n", "    R out;\n", "    if constexpr (requires { out.reserve(x.size()); }) out.reserve(x.size());\n", "    for (const auto& e : x) out.push_back(al_narrow<typename R::value_type>(e));\n", "    return out;\n", "  } else { (void)x; return R{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_and") { return "template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }\n" }; return "" }(), func() any { if alHas(used, "al_or") { return "template <typename A, typename F> inline AlVal al_or(const A& a, F&& b) { return al_truthy(a) ? AlVal(a) : AlVal(b()); }\n" }; return "" }(), func() any { if alHas(used, "al_if") { return alCat("template <typename F1, typename F2> inline auto al_if(bool c, F1&& a, F2&& b) {\n", "  using R1 = std::decay_t<std::invoke_result_t<F1>>;\n", "  using R2 = std::decay_t<std::invoke_result_t<F2>>;\n", "  if constexpr (std::is_same_v<R1, R2>) {\n", "    return c ? a() : b();\n", "  } else if constexpr ((std::is_same_v<R1, std::string> && !std::is_same_v<R2, std::nullptr_t> && std::is_convertible_v<R2, std::string_view>) ||\n", "                       (std::is_same_v<R2, std::string> && !std::is_same_v<R1, std::nullptr_t> && std::is_convertible_v<R1, std::string_view>)) {\n", "    return c ? std::string(a()) : std::string(b());\n", "  } else if constexpr (std::is_integral_v<R1> && !std::is_same_v<R1, bool> &&\n", "                       std::is_integral_v<R2> && !std::is_same_v<R2, bool>) {\n", "    return c ? static_cast<int64_t>(a()) : static_cast<int64_t>(b());\n", "  } else {\n", "    return c ? AlVal(a()) : AlVal(b());\n", "  }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_first_val") { return alCat("template <typename T> struct al_is_tuple : std::false_type {};\n", "template <typename... Ts> struct al_is_tuple<std::tuple<Ts...>> : std::true_type {};\n", "template <typename T> inline auto al_first_val(T&& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (al_is_tuple<D>::value) {\n", "    if constexpr (std::tuple_size_v<D> > 0) return std::get<0>(std::forward<T>(x));\n", "    else return nullptr;\n", "  } else {\n", "    return std::forward<T>(x);\n", "  }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_unbox") { return alCat("template <typename T> inline const T& al_unbox(const T& x) { return x; }\n", "template <typename... Alts> inline const std::variant<Alts...>& al_unbox(const AlBox<std::variant<Alts...>>& x) { return *x.ptr; }\n") }; return "" }(), func() any {
		if (alHas(used, "al_shl") ||
			alHas(used, "al_shr") ||
			alHas(used, "al_fx_add") ||
			alHas(used, "al_fx_sub") ||
			alHas(used, "al_fx_mul") ||
			alHas(used, "al_fx_div") ||
			alHas(used, "al_fx_neg")) {
			return "inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }\n"
		} else {
			return ""
		}
	}(), func() any { if (alHas(used, "al_div") || alHas(used, "al_fx_div")) { return alCat("template <typename A, typename B> inline auto al_div(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {\n", "    return static_cast<double>(a) / static_cast<double>(b);\n", "  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);\n", "    if (y == 0) throw std::runtime_error(\"division by zero\");\n", "    if (x == (-9223372036854775807LL - 1) && y == -1) return static_cast<int64_t>(-9223372036854775807LL - 1);\n", "    const int64_t q = x / y, r = x % y;\n", "    return (r != 0 && ((x < 0) != (y < 0))) ? (q - 1) : q;\n", "  } else { (void)a; (void)b; return AlVal{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_fx_div") { return alCat("template <typename A, typename B> inline auto al_fx_div(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(al_div(a, b)));\n", "  } else { return al_div(a, b); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_mod") { return alCat("template <typename A, typename B> inline auto al_mod(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);\n", "    if (y == 0) throw std::runtime_error(\"modulo by zero\");\n", "    if (x == (-9223372036854775807LL - 1) && y == -1) return int64_t{0};\n", "    const int64_t m = x % y;\n", "    return (m != 0 && ((m < 0) != (y < 0))) ? (m + y) : m;\n", "  } else { (void)a; (void)b; return AlVal{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_shl") { return alCat("template <typename A, typename B> inline auto al_shl(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) << (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL));\n", "  } else { (void)a; (void)b; return AlVal{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_shr") { return alCat("template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);\n", "  } else { (void)a; (void)b; return AlVal{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_fx_add") { return alCat("template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));\n", "  } else { return AlVal(a) + AlVal(b); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_fx_sub") { return alCat("template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));\n", "  } else { return AlVal(a) - AlVal(b); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_fx_mul") { return alCat("template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));\n", "  } else { return AlVal(a) * AlVal(b); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_fx_neg") { return alCat("template <typename A> inline auto al_fx_neg(const A& a) {\n", "  using DA = std::decay_t<A>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool>) {\n", "    return al_fx_wrap(0ULL - static_cast<uint64_t>(static_cast<int64_t>(a)));\n", "  } else if constexpr (std::is_floating_point_v<DA>) {\n", "    return -static_cast<double>(a);\n", "  } else { return -AlVal(a); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_neg") { return alCat("template <typename A> inline auto al_neg(const A& a) {\n", "  using DA = std::decay_t<A>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool>) {\n", "    return static_cast<int64_t>(0ULL - static_cast<uint64_t>(static_cast<int64_t>(a)));\n", "  } else if constexpr (std::is_floating_point_v<DA>) {\n", "    return -static_cast<double>(a);\n", "  } else { return -AlVal(a); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_eq") { return alCat("template <typename A, typename B> inline bool al_eq(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }\n", "  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {\n", "    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }\n", "    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }\n", "    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }\n", "    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }\n", "    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }\n", "    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }\n", "    else { (void)a; (void)b; return false; }\n", "  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;\n", "  else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);\n", "  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) return static_cast<double>(a) == static_cast<double>(b);\n", "  else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) return std::string_view(a) == std::string_view(b);\n", "  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;\n", "  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);\n", "  else { (void)a; (void)b; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_equal") { return alCat("template <typename A, typename B> inline bool al_equal(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }\n", "  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {\n", "    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }\n", "    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }\n", "    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }\n", "    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }\n", "    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }\n", "    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }\n", "    else { (void)a; (void)b; return false; }\n", "  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;\n", "  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {\n", "    const double x = static_cast<double>(a), y = static_cast<double>(b);\n", "    return ((x != x) && (y != y)) || x == y;\n", "  } else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) {\n", "    return std::string_view(a) == std::string_view(b);\n", "  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);\n", "  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;\n", "  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);\n", "  else { (void)a; (void)b; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_cons") { return alCat("template <typename H, typename T> inline auto al_cons(H&& h, const T& t) {\n", "  using DT = std::decay_t<T>;\n", "  if constexpr (requires { t.begin(); t.end(); t.size(); typename DT::value_type; requires !std::is_same_v<DT, std::string>; }) {\n", "    using E = typename DT::value_type;\n", "    if constexpr (std::is_constructible_v<E, H>) {\n", "      DT r; r.reserve(t.size() + 1); r.push_back(E(std::forward<H>(h))); r.insert(r.end(), t.begin(), t.end()); return r;\n", "    } else if constexpr (requires { h.has_value(); *h; requires std::is_constructible_v<E, decltype(*h)>; }) {\n", "      DT r; r.reserve(t.size() + 1); r.push_back(h.has_value() ? E(*h) : E{}); r.insert(r.end(), t.begin(), t.end()); return r;\n", "    } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }\n", "  } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_head") { return alCat("template <typename C> inline auto al_head(const C& xs) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { xs.first; xs.second; }) return xs.first;\n", "  else if constexpr (requires { xs.head; }) return xs.head;\n", "  else if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<D, std::string>) return xs.empty() ? typename D::value_type{} : static_cast<typename D::value_type>(xs.front());\n", "  else { (void)xs; return AlVal{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_tail") { return alCat("template <typename C> inline auto al_tail(const C& xs) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { xs.first; xs.second; }) return xs.second;\n", "  else if constexpr (requires { xs.tail; }) return xs.tail;\n", "  else if constexpr (requires { xs.begin(); xs.end(); xs.empty(); } && !std::is_same_v<D, std::string>) {\n", "    if (xs.empty()) return D{};\n", "    auto it = xs.begin(); ++it;\n", "    return D(it, xs.end());\n", "  } else { (void)xs; return AlVal{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_list_head_or") { return alCat("template <typename C, typename D> inline auto al_list_head_or(const C& xs, const D& d) {\n", "  using DC = std::decay_t<C>;\n", "  if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<DC, std::string>) {\n", "    using E = typename DC::value_type;\n", "    return xs.empty() ? static_cast<E>(d) : xs.front();\n", "  } else { (void)xs; return AlVal(d); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_is_pair") { return alCat("template <typename T> inline bool al_is_pair(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (requires { x.head; x.tail; } || requires { x.first; x.second; }) { (void)x; return true; }\n", "  else if constexpr (requires { x.empty(); } && !std::is_same_v<D, std::string>) return !x.empty();\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_pair(*x);\n", "  else { (void)x; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_is_vec") { return alCat("template <typename T> inline bool al_is_vec(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);\n", "  else { (void)x; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_is_sym") { return alCat("template <typename T> inline bool al_is_sym(const T& x) {\n", "  if constexpr (requires { x.is_sym(); }) return x.is_sym();\n", "  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) { (void)x; return true; }\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_sym(*x);\n", "  else { (void)x; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_is_str") { return alCat("template <typename T> inline bool al_is_str(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }\n", "  else if constexpr (requires { x.is_str(); }) return x.is_str();\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);\n", "  else { (void)x; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_is_int") { return alCat("template <typename T> inline bool al_is_int(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }\n", "  else if constexpr (requires { x.is_int(); }) return x.is_int();\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);\n", "  else { (void)x; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_is_f64") { return alCat("template <typename T> inline bool al_is_f64(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }\n", "  else if constexpr (requires { x.is_f64(); }) return x.is_f64();\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);\n", "  else { (void)x; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_is_map") { return alCat("template <typename T> inline bool al_is_map(const T& x) {\n", "  if constexpr (requires { typename std::decay_t<T>::mapped_type; }) { (void)x; return true; }\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_map(*x);\n", "  else { (void)x; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_is_list") { return "template <typename T> inline bool al_is_list(const T& x) { return al_is_null(x) || al_is_pair(x); }\n" }; return "" }(), func() any { if alHas(used, "al_is_future") { return "template <typename T> inline bool al_is_future(const T&) { return false; }\n" }; return "" }(), func() any { if alHas(used, "al_is_pid") { return "template <typename T> inline bool al_is_pid(const T& x) { return al_is_int(x); }\n" }; return "" }(), func() any { if alHas(used, "al_is_fn") { return "template <typename T> inline bool al_is_fn(const T&) { return false; }\n" }; return "" }(), func() any { if alHas(used, "al_int") { return alCat("template <typename T> inline int64_t al_int(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);\n", "  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);\n", "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<int64_t>(x);\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;\n", "  else { (void)x; return 0; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_f64") { return alCat("template <typename T> inline double al_f64(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_arithmetic_v<D> && !std::is_same_v<D, bool>) return static_cast<double>(x);\n", "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<double>(x);\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_f64(*x) : 0.0;\n", "  else { (void)x; return 0.0; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_str") { return alCat("template <typename T> inline std::string al_str(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_same_v<D, std::string>) return x;\n", "  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>) return std::string(x);\n", "  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return x ? std::string(x) : std::string{};\n", "  else if constexpr (std::is_same_v<D, std::string_view>) return std::string(x);\n", "  else if constexpr (std::is_same_v<D, bool>) return x ? \"t\" : \"nil\";\n", "  else if constexpr (std::is_integral_v<D>) return std::to_string(static_cast<int64_t>(x));\n", "  else if constexpr (std::is_floating_point_v<D>) return std::to_string(static_cast<double>(x));\n", "  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) return x.name;\n", "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<std::string>(x);\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_str(*x) : std::string(\"nil\");\n", "  else { (void)x; return {}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_at") { return alCat("template <typename C, typename I> inline auto al_at(const C& c, const I& idx) {\n", "  using D = std::decay_t<C>;\n", "  const int64_t raw = al_int(idx);\n", "  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {\n", "    const int64_t n = static_cast<int64_t>(c.size());\n", "    const int64_t k = raw < 0 ? raw + n : raw;\n", "    if (k < 0 || k >= n) throw std::out_of_range(\"al_at\");\n", "    return static_cast<int64_t>(static_cast<unsigned char>(c[static_cast<std::size_t>(k)]));\n", "  } else if constexpr (requires { c.size(); c[std::size_t{0}]; typename D::value_type; }) {\n", "    const int64_t n = static_cast<int64_t>(c.size());\n", "    const int64_t k = raw < 0 ? raw + n : raw;\n", "    if (k < 0 || k >= n) throw std::out_of_range(\"al_at\");\n", "    return c[static_cast<std::size_t>(k)];\n", "  } else { (void)c; (void)raw; return AlVal{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_at_c") { return alCat("template <std::size_t I, typename C> inline auto al_at_c(const C& c) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { std::tuple_size<D>::value; }) {\n", "    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);\n", "    else return AlVal{};\n", "  } else { return al_at(c, static_cast<int64_t>(I)); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_nth") { return "template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }\n" }; return "" }(), func() any { if alHas(used, "al_vec_ref") { return "template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }\n" }; return "" }(), func() any { if alHas(used, "al_vec_get_or") { return alCat("template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {\n", "  using DC = std::decay_t<C>;\n", "  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {\n", "    using E = typename DC::value_type;\n", "    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;\n", "    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);\n", "  } else { (void)c; (void)idx; return AlVal(d); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_vec_from_list") { return alCat("template <typename C> inline auto al_vec_from_list(const C& xs) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;\n", "  else { (void)xs; return std::vector<AlVal>{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_i64_vec_from_list") { return "template <typename C> inline std::vector<int64_t> al_i64_vec_from_list(const C&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_f64_vec_from_list") { return "template <typename C> inline std::vector<double> al_f64_vec_from_list(const C&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_f32_vec_from_list") { return "template <typename C> inline std::vector<float> al_f32_vec_from_list(const C&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_i32_vec_from_list") { return "template <typename C> inline std::vector<int32_t> al_i32_vec_from_list(const C&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_u8_vec_from_list") { return "template <typename C> inline std::vector<uint8_t> al_u8_vec_from_list(const C&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_vec_sum") { return alCat("template <typename C> inline auto al_vec_sum(const C& xs) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { xs.begin(); xs.end(); typename D::value_type; requires !std::is_same_v<D, std::string> && std::is_arithmetic_v<typename D::value_type>; }) {\n", "    using R = std::conditional_t<std::is_floating_point_v<typename D::value_type>, double, int64_t>;\n", "    R acc = 0; for (const auto& v : xs) acc += static_cast<R>(v); return acc;\n", "  } else { (void)xs; return int64_t{0}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_i32_vec_make") { return "inline std::vector<int32_t> al_i32_vec_make(int64_t n, int64_t v) { return std::vector<int32_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<int32_t>(v)); }\n" }; return "" }(), func() any { if alHas(used, "al_i64_vec_make") { return "inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }\n" }; return "" }(), func() any { if alHas(used, "al_f64_vec_make") { return "inline std::vector<double> al_f64_vec_make(int64_t n, double v) { return std::vector<double>(static_cast<std::size_t>(n > 0 ? n : 0), v); }\n" }; return "" }(), func() any { if alHas(used, "al_f32_vec_make") { return "inline std::vector<float> al_f32_vec_make(int64_t n, double v) { return std::vector<float>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<float>(v)); }\n" }; return "" }(), func() any { if alHas(used, "al_u8_vec_make") { return "inline std::vector<uint8_t> al_u8_vec_make(int64_t n, int64_t v) { return std::vector<uint8_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<uint8_t>(v)); }\n" }; return "" }(), func() any { if alHas(used, "al_vec_make") { return "inline std::vector<AlVal> al_vec_make(int64_t n, AlVal v) { return std::vector<AlVal>(static_cast<std::size_t>(n > 0 ? n : 0), std::move(v)); }\n" }; return "" }(), func() any { if alHas(used, "al_vec_set") { return alCat("template <typename C, typename I, typename V> inline C al_vec_set(C c, const I& idx, const V& v) {\n", "  if constexpr (requires { c.size(); c[std::size_t{0}]; typename C::value_type; }) {\n", "    using E = typename C::value_type;\n", "    const int64_t k = al_int(idx);\n", "    if (k >= 0 && k < static_cast<int64_t>(c.size())) {\n", "      if constexpr (std::is_integral_v<E> && !std::is_same_v<E, bool>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_int(v));\n", "      else if constexpr (std::is_floating_point_v<E>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_f64(v));\n", "      else c[static_cast<std::size_t>(k)] = static_cast<E>(v);\n", "    }\n", "  } else { (void)idx; (void)v; }\n", "  return c;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_vec_push") { return alCat("template <typename C, typename V> inline C al_vec_push(C c, V&& v) {\n", "  if constexpr (requires { typename C::value_type; c.push_back(static_cast<typename C::value_type>(v)); }) c.push_back(static_cast<typename C::value_type>(std::forward<V>(v)));\n", "  else { (void)v; }\n", "  return c;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_vec_dot") { return alCat("template <typename C> inline auto al_vec_dot(const C& a, const C& b) {\n", "  using E = typename std::decay_t<C>::value_type;\n", "  using R = std::conditional_t<std::is_floating_point_v<E>, double, int64_t>;\n", "  R acc = 0; const std::size_t n = a.size() < b.size() ? a.size() : b.size();\n", "  for (std::size_t i = 0; i < n; ++i) acc += static_cast<R>(a[i]) * static_cast<R>(b[i]);\n", "  return acc;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_u8_vec_find") { return alCat("template <typename C> inline int64_t al_u8_vec_find(const C& v, int64_t byte_val, int64_t start) {\n", "  for (int64_t i = start < 0 ? 0 : start; i < static_cast<int64_t>(v.size()); ++i) {\n", "    if (static_cast<int64_t>(v[static_cast<std::size_t>(i)]) == byte_val) return i;\n", "  }\n", "  return -1;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_append") { return alCat("template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {\n", "  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());\n", "  else { (void)b; }\n", "  return a;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_member") { return alCat("template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {\n", "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n", "    for (const auto& e : xs) { if (al_equal(x, e)) return true; }\n", "    return false;\n", "  } else { (void)x; (void)xs; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_assoc") { return "template <typename K, typename C> inline AlVal al_assoc(const K&, const C&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_len") { return alCat("template <typename C> inline int64_t al_len(const C& c) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());\n", "  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;\n", "  else if constexpr (requires { c.has_value(); *c; }) return c.has_value() ? al_len(*c) : int64_t{0};\n", "  else if constexpr (requires { std::tuple_size<D>::value; }) { (void)c; return static_cast<int64_t>(std::tuple_size_v<D>); }\n", "  else if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>) return static_cast<int64_t>(std::string_view(c).size());\n", "  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return c ? static_cast<int64_t>(std::string_view(c).size()) : 0;\n", "  else { (void)c; return 0; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_sub") { return alCat("template <typename C, typename I1, typename I2> inline auto al_sub(const C& c, const I1& a, const I2& b) {\n", "  using D = std::decay_t<C>;\n", "  const int64_t lo0 = al_int(a), hi0 = al_int(b);\n", "  if constexpr (std::is_same_v<D, std::string>) {\n", "    const int64_t n = static_cast<int64_t>(c.size());\n", "    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);\n", "    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);\n", "    return c.substr(static_cast<std::size_t>(lo), static_cast<std::size_t>(hi - lo));\n", "  } else if constexpr (requires { c.begin(); c.size(); }) {\n", "    const int64_t n = static_cast<int64_t>(c.size());\n", "    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);\n", "    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);\n", "    return D(c.begin() + lo, c.begin() + hi);\n", "  } else { (void)c; (void)lo0; (void)hi0; return AlVal{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_cat") { return alCat("template <typename... Args> inline std::string al_cat(const Args&... args) {\n", "  std::string out;\n", "  (out.append(al_str(args)), ...);\n", "  return out;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_get") { return alCat("template <typename M, typename K> inline auto al_get(const M& m, const K& k) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n", "    auto it = m.find(static_cast<typename DM::key_type>(k));\n", "    return it != m.end() ? it->second : typename DM::mapped_type{};\n", "  } else { (void)m; (void)k; return AlVal{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_map_get_or") { return alCat("template <typename M, typename K, typename D> inline auto al_map_get_or(const M& m, const K& k, const D& d) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n", "    auto it = m.find(static_cast<typename DM::key_type>(k));\n", "    return it != m.end() ? it->second : static_cast<typename DM::mapped_type>(d);\n", "  } else { (void)m; (void)k; return AlVal(d); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_put") { return alCat("template <typename M, typename K, typename V> inline auto al_put(const M& m, const K& k, const V& v) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n", "    DM r = m; r[static_cast<typename DM::key_type>(k)] = static_cast<typename DM::mapped_type>(v); return r;\n", "  } else if constexpr (requires { m.size(); m[std::size_t{0}]; typename DM::value_type; } && !std::is_same_v<DM, std::string>) {\n", "    DM r = m; const int64_t idx = al_int(k);\n", "    if (idx >= 0 && idx < static_cast<int64_t>(r.size())) r[static_cast<std::size_t>(idx)] = static_cast<typename DM::value_type>(v);\n", "    return r;\n", "  } else { (void)m; (void)k; (void)v; return AlMap{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_has") { return alCat("template <typename M, typename K> inline bool al_has(const M& m, const K& k) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {\n", "    return m.find(static_cast<typename DM::key_type>(k)) != m.end();\n", "  } else { (void)m; (void)k; return false; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_del") { return alCat("template <typename M, typename K> inline auto al_del(const M& m, const K& k) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n", "    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;\n", "  } else { (void)m; (void)k; return AlMap{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_map_keys") { return alCat("template <typename M> inline auto al_map_keys(const M& m) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; }) {\n", "    std::vector<typename DM::key_type> out; out.reserve(m.size());\n", "    for (const auto& kv : m) out.push_back(kv.first);\n", "    return out;\n", "  } else { (void)m; return std::vector<AlVal>{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_map_vals") { return alCat("template <typename M> inline auto al_map_vals(const M& m) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::mapped_type; }) {\n", "    std::vector<typename DM::mapped_type> out; out.reserve(m.size());\n", "    for (const auto& kv : m) out.push_back(kv.second);\n", "    return out;\n", "  } else { (void)m; return std::vector<AlVal>{}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_apply") { return "inline AlVal al_apply(const AlVal&, const AlVal&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_assert") { return "inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }\n" }; return "" }(), func() any { if alHas(used, "al_error") { return "[[noreturn]] inline AlVal al_error(const AlVal& msg) { throw std::runtime_error(al_str(msg)); }\n" }; return "" }(), func() any { if alHas(used, "al_big_int") { return "inline AlVal al_big_int(const char* s) { return std::string(s); }\n" }; return "" }(), func() any { if alHas(used, "al_nan") { return "inline double al_nan() { return std::numeric_limits<double>::quiet_NaN(); }\n" }; return "" }(), func() any { if alHas(used, "al_inf") { return "inline double al_inf(double sign) { return sign * std::numeric_limits<double>::infinity(); }\n" }; return "" }(), func() any { if alHas(used, "al_catch_return") { return "template <typename F> inline AlVal al_catch_return(F&& fn) { try { return fn(); } catch (const AlVal& v) { return v; } }\n" }; return "" }(), func() any { if alHas(used, "al_return_val") { return "[[noreturn]] inline AlVal al_return_val(AlVal v) { throw v; }\n" }; return "" }(), func() any { if alHas(used, "al_future") { return "template <typename F> inline AlVal al_future(F&& fn) { return fn(); }\n" }; return "" }(), func() any { if alHas(used, "al_force") { return "inline AlVal al_force(AlVal f) { return f; }\n" }; return "" }(), func() any { if alHas(used, "al_recv") { return "inline AlVal al_recv() { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_recv_timeout") { return "inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_quasiquote") { return "inline AlVal al_quasiquote(AlVal x) { return x; }\n" }; return "" }(), func() any { if alHas(used, "al_unquote") { return "inline AlVal al_unquote(AlVal x) { return x; }\n" }; return "" }(), func() any { if alHas(used, "al_unquote_splice") { return "inline AlVal al_unquote_splice(AlVal x) { return x; }\n" }; return "" }(), func() any { if alHas(used, "al_values") { return alCat("inline AlVal al_values() { return {}; }\n", "template <typename First, typename... Rest> inline std::decay_t<First> al_values(First&& first, Rest&&...) { return std::forward<First>(first); }\n") }; return "" }(), func() any { if alHas(used, "al_reverse") { return alCat("template <typename C> inline auto al_reverse(const C& xs) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());\n", "  else return AlVal(xs);\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_format_sexp") { return "inline std::string al_format_sexp(const AlVal&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_string_join") { return alCat("template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {\n", "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n", "    std::string out; bool first = true;\n", "    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }\n", "    return out;\n", "  } else { (void)xs; (void)sep; return {}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_string_downcase") { return alCat("inline std::string al_string_downcase(std::string s) {\n", "  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }\n", "  return s;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_string_find") { return alCat("inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {\n", "  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;\n", "  const auto pos = s.find(pat, static_cast<std::size_t>(start));\n", "  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_string_eq_at") { return alCat("inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {\n", "  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;\n", "  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_string_ref") { return alCat("inline std::string al_string_ref(const std::string& s, int64_t idx) {\n", "  const int64_t n = static_cast<int64_t>(s.size()), k = idx < 0 ? idx + n : idx;\n", "  if (k < 0 || k >= n) throw std::out_of_range(\"al_string_ref\");\n", "  return std::string(1, s[static_cast<std::size_t>(k)]);\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_sha256") { return "inline std::string al_sha256(const std::string&) { return std::string(32, '\\0'); }\n" }; return "" }(), func() any { if alHas(used, "al_hmac_sha256") { return "inline std::string al_hmac_sha256(const std::string&, const std::string&) { return std::string(32, '\\0'); }\n" }; return "" }(), func() any { if alHas(used, "al_print") { return "inline AlVal al_print(const AlVal&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_bytes_concat") { return alCat("template <typename C> inline std::string al_bytes_concat(const C& xs) {\n", "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n", "    std::string out; for (const auto& s : xs) out += al_str(s); return out;\n", "  } else { (void)xs; return {}; }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_bytes_byte") { return "inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }\n" }; return "" }(), func() any { if alHas(used, "al_bytes_find_byte") { return alCat("inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {\n", "  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;\n", "  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));\n", "  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_bytes_skip_ws") { return alCat("inline int64_t al_bytes_skip_ws(const std::string& s, int64_t i) {\n", "  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {\n", "    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);\n", "    if (c == 32 || c == 9 || c == 10 || c == 13) ++i; else break;\n", "  }\n", "  return i;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_bytes_scan_atom") { return alCat("inline int64_t al_bytes_scan_atom(const std::string& s, int64_t i) {\n", "  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {\n", "    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);\n", "    if (c <= 32 || c == '(' || c == ')' || c == '\"' || c == ';') break;\n", "    ++i;\n", "  }\n", "  return i;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_bytes_u32_at") { return alCat("inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {\n", "  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;\n", "  const auto k = static_cast<std::size_t>(i);\n", "  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |\n", "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |\n", "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |\n", "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_bytes_u32") { return "inline std::string al_bytes_u32(int64_t) { return std::string(4, '\\0'); }\n" }; return "" }(), func() any { if alHas(used, "al_bytes_u64") { return "inline std::string al_bytes_u64(int64_t) { return std::string(8, '\\0'); }\n" }; return "" }(), func() any { if alHas(used, "al_bytes_u16") { return "inline std::string al_bytes_u16(int64_t) { return std::string(2, '\\0'); }\n" }; return "" }(), func() any { if alHas(used, "al_bytes_i64") { return "inline std::string al_bytes_i64(int64_t) { return std::string(8, '\\0'); }\n" }; return "" }(), func() any { if alHas(used, "al_bytes_write_file") { return "inline AlVal al_bytes_write_file(const std::string&, const std::string&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_bytes_read_file") { return "inline std::string al_bytes_read_file(const std::string&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_try") { return "template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }\n" }; return "" }(), func() any { if alHas(used, "al_parse_lisp") { return "inline AlVal al_parse_lisp(const std::string&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_try_parse_lisp") { return "inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_read_file") { return "inline std::string al_read_file(const std::string&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_write_file") { return "inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_write_stdout") { return "inline AlVal al_write_stdout(const std::string&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_write_stderr") { return "inline AlVal al_write_stderr(const std::string&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_print_err") { return "inline AlVal al_print_err(const AlVal&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_sys_exec") { return "inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_sys_time_ns") { return "inline int64_t al_sys_time_ns() { return 0; }\n" }; return "" }(), func() any { if alHas(used, "al_sys_stat") { return "inline AlVal al_sys_stat(const std::string&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_sys_argv") { return "inline std::vector<std::string> al_sys_argv() { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_sys_env") { return "inline AlVal al_sys_env(const std::string&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_sys_mkdir") { return "inline int64_t al_sys_mkdir(const std::string&) { return 0; }\n" }; return "" }(), func() any { if alHas(used, "al_sys_unlink") { return "inline int64_t al_sys_unlink(const std::string&) { return 0; }\n" }; return "" }(), func() any { if alHas(used, "al_sys_rmdir") { return "inline int64_t al_sys_rmdir(const std::string&) { return 0; }\n" }; return "" }(), func() any { if alHas(used, "al_sys_exit") { return "[[noreturn]] inline void al_sys_exit(int64_t) { throw std::runtime_error(\"exit\"); }\n" }; return "" }(), func() any { if alHas(used, "al_sys_getpid") { return "inline int64_t al_sys_getpid() { return 0; }\n" }; return "" }(), func() any { if alHas(used, "al_sys_sleep_ms") { return "inline AlVal al_sys_sleep_ms(int64_t) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_self") { return "inline AlPid<> al_self() { return 0; }\n" }; return "" }(), func() any { if alHas(used, "al_make_pid") { return "inline AlPid<> al_make_pid(int64_t, int64_t) { return 0; }\n" }; return "" }(), func() any { if alHas(used, "al_spawn") { return "template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }\n" }; return "" }(), func() any { if alHas(used, "al_send") { return "inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_monitor") { return "inline AlVal al_monitor(const AlVal&) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_node_listen") { return "template <typename... Args> inline AlVal al_node_listen(Args&&...) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_node_connect") { return "template <typename... Args> inline AlVal al_node_connect(Args&&...) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_node_send") { return "template <typename... Args> inline AlVal al_node_send(Args&&...) { return nullptr; }\n" }; return "" }(), func() any { if alHas(used, "al_pmap") { return "inline std::vector<AlVal> al_pmap(const AlVal&, const AlVal&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_pfold") { return "inline AlVal al_pfold(const AlVal&, const AlVal&, const AlVal&) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_abs") { return "template <typename T> inline auto al_abs(const T& x) { if constexpr (std::is_floating_point_v<std::decay_t<T>>) return std::fabs(x); else { const int64_t v = al_int(x); return v < 0 ? static_cast<int64_t>(0ULL - static_cast<uint64_t>(v)) : v; } }\n" }; return "" }(), func() any { if alHas(used, "al_min") { return "template <typename A, typename B> inline auto al_min(const A& a, const B& b) { return a < b ? a : b; }\n" }; return "" }(), func() any { if alHas(used, "al_max") { return "template <typename A, typename B> inline auto al_max(const A& a, const B& b) { return a > b ? a : b; }\n" }; return "" }(), func() any { if alHas(used, "al_sqrt") { return "inline double al_sqrt(double x) { return std::sqrt(x); }\n" }; return "" }(), func() any { if alHas(used, "al_floor") { return "inline double al_floor(double x) { return std::floor(x); }\n" }; return "" }(), func() any { if alHas(used, "al_ceil") { return "inline double al_ceil(double x) { return std::ceil(x); }\n" }; return "" }(), func() any { if alHas(used, "al_round") { return "inline double al_round(double x) { return std::round(x); }\n" }; return "" }(), func() any { if alHas(used, "al_jit_call") { return "template <typename... Args> inline AlVal al_jit_call(Args&&...) { return {}; }\n" }; return "" }(), func() any { if alHas(used, "al_get_if") { return alCat("template <template <typename...> class V, typename T> struct al_is_spec_of : std::false_type {};\n", "template <template <typename...> class V, typename... Args> struct al_is_spec_of<V, V<Args...>> : std::true_type {};\n", "template <template <typename...> class V, typename... Alts> struct al_find_spec { using type = void; };\n", "template <template <typename...> class V, typename Head, typename... Tail>\n", "struct al_find_spec<V, Head, Tail...> {\n", "  using type = std::conditional_t<al_is_spec_of<V, Head>::value, Head, typename al_find_spec<V, Tail...>::type>;\n", "};\n", "template <typename T, typename U> inline const T* al_get_if(const U& x) {\n", "  using D = std::decay_t<U>;\n", "  if constexpr (std::is_same_v<D, T>) return &x;\n", "  else if constexpr (requires { std::get_if<T>(&x); }) return std::get_if<T>(&x);\n", "  else if constexpr (requires { x.ptr; std::get_if<T>(x.ptr.get()); }) return x.ptr ? std::get_if<T>(x.ptr.get()) : nullptr;\n", "  else if constexpr (requires { x.ptr; requires std::is_same_v<decltype(x.ptr), std::shared_ptr<T>>; }) return x.ptr.get();\n", "  else if constexpr (requires { x.template try_as<T>(); }) return x.template try_as<T>();\n", "  else { (void)x; return nullptr; }\n", "}\n", "template <template <typename...> class V, typename... Alts>\n", "inline auto al_get_if(const std::variant<Alts...>& x) {\n", "  using Match = typename al_find_spec<V, Alts...>::type;\n", "  if constexpr (std::is_void_v<Match>) return static_cast<const V<>*>(nullptr);\n", "  else return std::get_if<Match>(&x);\n", "}\n", "template <template <typename...> class V, typename U>\n", "inline auto al_get_if(const U& x) {\n", "  using D = std::decay_t<U>;\n", "  if constexpr (al_is_spec_of<V, D>::value) return &x;\n", "  else if constexpr (requires { x.ptr; al_get_if<V>(*x.ptr); }) {\n", "    return x.ptr ? al_get_if<V>(*x.ptr) : static_cast<decltype(al_get_if<V>(*x.ptr))>(nullptr);\n", "  } else if constexpr (requires { x.template try_as<V<>>(); }) return x.template try_as<V<>>();\n", "  else { (void)x; return static_cast<const V<>*>(nullptr); }\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_is") { return alCat("template <typename T, typename U> inline bool al_is(const U& x) { return al_get_if<T>(x) != nullptr; }\n", "template <template <typename...> class V, typename U> inline bool al_is(const U& x) { return al_get_if<V>(x) != nullptr; }\n") }; return "" }())
}

// Test whether byte `c` is a C++ identifier character (`[A-Za-z0-9_]`).
func xarCppIdentByteP(c any) any {
	return (((c >= 97) && (c <= 122)) || ((c >= 65) && (c <= 90)) || ((c >= 48) && (c <= 57)) || (c == 95))
}

// Advance `i` past C++ identifier characters `[A-Za-z0-9_]` starting inside `s`.
func xarCppScanIdentEnd(s any, i any, n any) any {
	if ((i < n) && alTruthy(xarCppIdentByteP(alAt(s, i)))) {
		return xarCppScanIdentEnd(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Single linear scan over `body` jumping directly between `"al_"` tokens via `string-find` to detect all referenced `al_*` helpers in one pass.
func xarCppScanAlLoop(body any, pos any, n any, hset any, acc any) any {
	hit := stringFind(body, "al_", pos)
	if (hit < 0) {
		return acc
	} else {
		prevOk := ((hit == 0) || (!(alTruthy(xarCppIdentByteP(alAt(body, alWrap((hit - 1))))))))
		end := xarCppScanIdentEnd(body, alWrap((hit + 3)), n)
		nextOk := alAnd(
			(end < n),
			func() any {
				return func() any {
					c := alAt(body, end)
					return ((c == 40) || (c == 60))
				}()
			},
		)
		acc2 := func() any {
			if (alTruthy(prevOk) && alTruthy(nextOk)) {
				tok := alSub(body, hit, end)
				if alHas(hset, tok) {
					return alPut(acc, tok, true)
				} else {
					return acc
				}
			} else {
				return acc
			}
		}()
		return xarCppScanAlLoop(body, end, n, hset, acc2)
	}
}

// Single linear scan over `body` jumping between `"Al"` prefixes to detect `AlVal`/`AlSym`/`AlPid`/`AlPair`/`AlMap`/`AlBox`.
func xarCppScanAltypesLoop(body any, pos any, n any, tset any, acc any) any {
	hit := stringFind(body, "Al", pos)
	if (hit < 0) {
		return acc
	} else {
		prevOk := ((hit == 0) || (!(alTruthy(xarCppIdentByteP(alAt(body, alWrap((hit - 1))))))))
		end := xarCppScanIdentEnd(body, alWrap((hit + 2)), n)
		acc2 := func() any {
			if alTruthy(prevOk) {
				tok := alSub(body, hit, end)
				if alHas(tset, tok) {
					return alPut(acc, tok, true)
				} else {
					return acc
				}
			} else {
				return acc
			}
		}()
		return xarCppScanAltypesLoop(body, end, n, tset, acc2)
	}
}

// Compute transitive helper/type dependencies via single-pass linear scanning and emit the selective C++20 runtime prelude.
func xarCppRenderPrelude(body any) any {
	n := alLen(body)
	hset := xarListToSet(xarCppHelperNames())
	tset := xarListToSet([]any{"AlVal", "AlSym", "AlPid", "AlPair", "AlMap", "AlBox"})
	u0a := xarCppScanAlLoop(body, 0, n, hset, map[any]any{})
	u0b := func() any { if (stringFind(body, "sexp(", 0) >= 0) { return alPut(u0a, "sexp", true) }; return u0a }()
	u0 := xarCppScanAltypesLoop(body, 0, n, tset, u0b)
	u1 := func() any { if alHas(u0, "al_is") { return alPut(u0, "al_get_if", true) }; return u0 }()
	u2 := func() any { if (alHas(u1, "al_and") || alHas(u1, "al_or")) { return alPut(u1, "al_truthy", true) }; return u1 }()
	u3 := func() any { if (alHas(u2, "al_truthy") || alHas(u2, "al_is_list") || alHas(u2, "al_list_empty")) { return alPut(u2, "al_is_null", true) }; return u2 }()
	u3b := func() any { if alHas(u3, "al_is_list") { return alPut(u3, "al_is_pair", true) }; return u3 }()
	u3c := func() any { if alHas(u3b, "al_is_pid") { return alPut(u3b, "al_is_int", true) }; return u3b }()
	u4 := func() any {
		if (alHas(u3c, "al_error") ||
			alHas(u3c, "al_cat") ||
			alHas(u3c, "al_string_join") ||
			alHas(u3c, "al_bytes_concat")) {
			return alPut(u3c, "al_str", true)
		} else {
			return u3c
		}
	}()
	u4b := func() any { if (alHas(u4, "al_at_c") || alHas(u4, "al_nth") || alHas(u4, "al_vec_ref")) { return alPut(u4, "al_at", true) }; return u4 }()
	u4c := func() any {
		if (alHas(u4b, "al_at") ||
			alHas(u4b, "al_vec_get_or") ||
			alHas(u4b, "al_vec_set") ||
			alHas(u4b, "al_sub") ||
			alHas(u4b, "al_abs") ||
			alHas(u4b, "al_put")) {
			return alPut(u4b, "al_int", true)
		} else {
			return u4b
		}
	}()
	u4d := func() any { if alHas(u4c, "al_vec_set") { return alPut(u4c, "al_f64", true) }; return u4c }()
	u4e := func() any { if alHas(u4d, "al_member") { return alPut(u4d, "al_equal", true) }; return u4d }()
	u5 := func() any { if (alHas(u4e, "al_self") || alHas(u4e, "al_make_pid") || alHas(u4e, "al_spawn")) { return alPut(u4e, "AlPid", true) }; return u4e }()
	u6 := func() any { if alHas(u5, "al_cons") { return alPut(u5, "AlPair", true) }; return u5 }()
	u7 := func() any { if (alHas(u6, "al_put") || alHas(u6, "al_del")) { return alPut(u6, "AlMap", true) }; return u6 }()
	needsVal := (alHas(u7, "AlVal") ||
		alHas(u7, "AlPair") ||
		alHas(u7, "AlMap") ||
		alHas(u7, "sexp") ||
		alHas(u7, "al_list") ||
		alHas(u7, "al_is_null") ||
		alHas(u7, "al_and") ||
		alHas(u7, "al_or") ||
		alHas(u7, "al_if") ||
		alHas(u7, "al_div") ||
		alHas(u7, "al_fx_div") ||
		alHas(u7, "al_mod") ||
		alHas(u7, "al_shl") ||
		alHas(u7, "al_shr") ||
		alHas(u7, "al_fx_add") ||
		alHas(u7, "al_fx_sub") ||
		alHas(u7, "al_fx_mul") ||
		alHas(u7, "al_fx_neg") ||
		alHas(u7, "al_neg") ||
		alHas(u7, "al_eq") ||
		alHas(u7, "al_equal") ||
		alHas(u7, "al_cons") ||
		alHas(u7, "al_head") ||
		alHas(u7, "al_tail") ||
		alHas(u7, "al_list_head_or") ||
		alHas(u7, "al_at") ||
		alHas(u7, "al_at_c") ||
		alHas(u7, "al_vec_get_or") ||
		alHas(u7, "al_vec_from_list") ||
		alHas(u7, "al_vec_make") ||
		alHas(u7, "al_sub") ||
		alHas(u7, "al_int") ||
		alHas(u7, "al_f64") ||
		alHas(u7, "al_str") ||
		alHas(u7, "al_get") ||
		alHas(u7, "al_map_get_or") ||
		alHas(u7, "al_map_keys") ||
		alHas(u7, "al_map_vals") ||
		alHas(u7, "al_apply") ||
		alHas(u7, "al_error") ||
		alHas(u7, "al_big_int") ||
		alHas(u7, "al_catch_return") ||
		alHas(u7, "al_return_val") ||
		alHas(u7, "al_future") ||
		alHas(u7, "al_force") ||
		alHas(u7, "al_recv") ||
		alHas(u7, "al_recv_timeout") ||
		alHas(u7, "al_quasiquote") ||
		alHas(u7, "al_unquote") ||
		alHas(u7, "al_unquote_splice") ||
		alHas(u7, "al_values") ||
		alHas(u7, "al_reverse") ||
		alHas(u7, "al_format_sexp") ||
		alHas(u7, "al_print") ||
		alHas(u7, "al_print_err") ||
		alHas(u7, "al_bytes_write_file") ||
		alHas(u7, "al_try") ||
		alHas(u7, "al_parse_lisp") ||
		alHas(u7, "al_try_parse_lisp") ||
		alHas(u7, "al_write_file") ||
		alHas(u7, "al_write_stdout") ||
		alHas(u7, "al_write_stderr") ||
		alHas(u7, "al_sys_exec") ||
		alHas(u7, "al_sys_stat") ||
		alHas(u7, "al_sys_env") ||
		alHas(u7, "al_sys_sleep_ms") ||
		alHas(u7, "al_send") ||
		alHas(u7, "al_monitor") ||
		alHas(u7, "al_node_listen") ||
		alHas(u7, "al_node_connect") ||
		alHas(u7, "al_node_send") ||
		alHas(u7, "al_pmap") ||
		alHas(u7, "al_pfold") ||
		alHas(u7, "al_jit_call") ||
		alHas(u7, "al_assoc"))
	u8 := func() any { if alTruthy(needsVal) { return alPut(u7, "AlVal", true) }; return u7 }()
	if (alLen(mapKeys(u8)) == 0) {
		return ""
	} else {
		return alCat("// Alien C++20 lightweight runtime declarations\n", xarCppPreludeCode(u8), "\n")
	}
}

// Check whether `needle` appears in the tiny `prelude` first before scanning `body`.
func xarCppHasInEither(prelude any, body any, needle any) any {
	return alOr(xarStrContainsP(prelude, needle), func() any { return xarStrContainsP(body, needle) })
}

// Emit minimal standard C++20 `#include` headers, probing the small prelude before scanning `body`.
func xarCppRenderIncludes(prelude any, body any) any {
	needCmath := alOr(
		xarStrContainsP(prelude, "std::isnan"),
		func() any {
			return alOr(
				xarStrContainsP(prelude, "std::sqrt"),
				func() any {
					return alOr(
						xarStrContainsP(prelude, "std::floor"),
						func() any {
							return alOr(
								xarStrContainsP(prelude, "std::ceil"),
								func() any {
									return alOr(
										xarStrContainsP(prelude, "std::round"),
										func() any {
											return xarStrContainsP(prelude, "std::fabs")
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
	needCstddef := alOr(
		xarCppHasInEither(prelude, body, "std::size_t"),
		func() any {
			return xarCppHasInEither(prelude, body, "std::nullptr_t")
		},
	)
	needLimits := xarCppHasInEither(prelude, body, "std::numeric_limits")
	needStdexcept := alOr(
		xarCppHasInEither(prelude, body, "std::runtime_error"),
		func() any {
			return xarStrContainsP(prelude, "std::out_of_range")
		},
	)
	needSv := xarStrContainsP(prelude, "std::string_view")
	needTuple := alOr(
		xarCppHasInEither(prelude, body, "std::tuple"),
		func() any {
			return xarStrContainsP(body, "std::make_tuple")
		},
	)
	needTt := alOr(
		xarStrContainsP(prelude, "std::is_"),
		func() any {
			return alOr(
				xarStrContainsP(prelude, "std::decay_t"),
				func() any {
					return alOr(
						xarStrContainsP(prelude, "std::enable_if_t"),
						func() any {
							return alOr(
								xarStrContainsP(prelude, "std::conditional_t"),
								func() any {
									return alOr(
										xarStrContainsP(body, "std::type_identity_t"),
										func() any {
											return xarStrContainsP(body, "std::decay_t")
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
	needConcepts := alOr(
		xarCppHasInEither(prelude, body, "std::convertible_to"),
		func() any {
			return xarCppHasInEither(prelude, body, "std::same_as")
		},
	)
	return alCat(func() any { if alTruthy(needCmath) { return "#include <cmath>\n" }; return "" }(), func() any { if alTruthy(needConcepts) { return "#include <concepts>\n" }; return "" }(), func() any { if alTruthy(needCstddef) { return "#include <cstddef>\n" }; return "" }(), "#include <cstdint>\n", "#include <functional>\n", func() any { if alTruthy(needLimits) { return "#include <limits>\n" }; return "" }(), "#include <memory>\n", "#include <optional>\n", func() any { if alTruthy(needStdexcept) { return "#include <stdexcept>\n" }; return "" }(), "#include <string>\n", func() any { if alTruthy(needSv) { return "#include <string_view>\n" }; return "" }(), func() any { if alTruthy(needTuple) { return "#include <tuple>\n" }; return "" }(), func() any { if alTruthy(needTt) { return "#include <type_traits>\n" }; return "" }(), "#include <unordered_map>\n", "#include <utility>\n", "#include <variant>\n", "#include <vector>\n\n")
}

// Emit the C++20 view summary header comment and optional file-level effect summary.
func xarCppRenderBanner(stats any) any {
	df := alAt(stats, 0)
	st := alAt(stats, 1)
	ef := alAt(stats, 2)
	head := alCat("// [Alien pure view (cpp) | ", alStr(df), " fns, ", alStr(st), " structs | ", alStr(ef), " effectful]\n")
	eff := xarFormatEffects(stats)
	effLine := func() any { if (eff == nil) { return "" }; return alCat("// effects: ", eff, "\n") }()
	return alCat(head, effLine, "\n")
}

// Record a PascalCase declared type name in `stbl`'s scope-keyed `__cpp_decl_types_*` set for C-C3 template-param disambiguation.
func xarCppRecordDeclType(modPfx any, pname any, stbl any) any {
	key := func() any { if (modPfx == nil) { return "__cpp_decl_types_top" }; return alCat("__cpp_decl_types_", modPfx) }()
	cur := alGet(stbl, key)
	m := func() any { if (cur == nil) { return map[any]any{} }; return cur }()
	return alPut(stbl, key, alPut(m, pname, true))
}

// Extract field type expressions (or `nil` for untyped fields) from a struct/variant field list.
func xarCppExtractFieldTys(fields any, acc any) any {
	if (!pairp(fields)) {
		return reverse(acc)
	} else {
		_fs, hasTy, ty := xarSplitTypedItem(alHead(fields))
		return xarCppExtractFieldTys(
			alTail(fields),
			alCons(func() any { if alTruthy(hasTy) { return ty }; return nil }(), acc),
		)
	}
}

// Register `<struct>-<field>` accessor mappings (and boxed field flags for `->` access) in `stbl`.
func xarCppPrescanStructAccs(modPfx any, slow any, fields any, boxSet any, kw any, stbl any) any {
	if (!pairp(fields)) {
		return stbl
	} else {
		fsym, hasTy, ty := xarSplitTypedItem(alHead(fields))
		fraw := alStr(fsym)
		flow := stringDowncase(fraw)
		akey := func() any { if (modPfx == nil) { return alCat(slow, "-", flow) }; return alCat(modPfx, "/", slow, "-", flow) }()
		cfld := xarCppSanitizeIdent(fraw, kw)
		accs0 := alGet(stbl, "__cpp_accs")
		accs1 := alPut(func() any { if (accs0 == nil) { return map[any]any{} }; return accs0 }(), akey, cfld)
		s1 := alPut(stbl, "__cpp_accs", accs1)
		isBx := alAnd(
			hasTy,
			func() any {
				return alAnd(
					(!(boxSet == nil)),
					func() any {
						return alOr(
							alAnd(
								symbolp(ty),
								func() any {
									return func() any {
										_b, nm := xarStripBang(stringDowncase(alStr(ty)))
										return alHas(boxSet, nm)
									}()
								},
							),
							func() any {
								return alAnd(
									pairp(ty),
									func() any {
										return alAnd(
											symbolp(alHead(ty)),
											func() any {
												return func() any {
													_b, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
													return alHas(boxSet, hn)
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
		s2 := func() any {
			if alTruthy(isBx) {
				bx0 := alGet(s1, "__cpp_acc_boxed")
				return alPut(s1, "__cpp_acc_boxed", alPut(func() any { if (bx0 == nil) { return map[any]any{} }; return bx0 }(), akey, true))
			} else {
				return s1
			}
		}()
		return xarCppPrescanStructAccs(modPfx, slow, alTail(fields), boxSet, kw, s2)
	}
}

// Register a qualified predicate entry `(cons mod-pfx pshort)` under `pkey` in `stbl["__cpp_preds"]`.
func xarCppPutPred(pkey any, modPfx any, pshort any, stbl any) any {
	pm0 := alGet(stbl, "__cpp_preds")
	return alPut(stbl, "__cpp_preds", alPut(func() any { if (pm0 == nil) { return map[any]any{} }; return pm0 }(), pkey, alCons(modPfx, pshort)))
}

// Collect lowercased names of all `struct`/`defstruct`/`data`/`deftype` declared in a scope for boxed-accessor prescan.
func xarCppPrescanScopeTypes(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(alTruthy(xarStrEq2(alStr(alHead(f)), "struct", "defstruct")) ||
				alTruthy(xarStrEq2(alStr(alHead(f)), "data", "deftype"))) &&
			(xarProperListLen(f) >= 2) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			_ts, traw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
			return xarCppPrescanScopeTypes(alTail(forms), alPut(acc, stringDowncase(traw), true))
		} else {
			return xarCppPrescanScopeTypes(alTail(forms), acc)
		}
	}
}

// Record C++20 generic/single/renamed ADT variant metadata, owner types, field types, qualified predicates, and declared type names in `stbl`.
func xarCppPrescanDataVariants(vs any, modPfx any, tlow any, tname any, tps any, isMulti any, tarity any, boxSet any, kw any, stbl any) any {
	if (!pairp(vs)) {
		return stbl
	} else {
		v := alHead(vs)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		vlow := stringDowncase(vraw)
		vkey := func() any { if (modPfx == nil) { return vlow }; return alCat(modPfx, "/", vlow) }()
		vshort0 := xarCppDeclPascal(vraw, modPfx, stbl, kw)
		same := (alEqual(tlow, vlow) || alEqual(xarCppShortTypeName(tname), vshort0))
		vshort := func() any { if (alTruthy(same) && alTruthy(isMulti)) { return alCat(vshort0, "Variant") }; return vshort0 }()
		s0 := xarCppRecordDeclType(
			modPfx,
			vshort,
			xarCppRecordDeclType(modPfx, vshort0, alPut(stbl, alCat("__cpp_vowner___adt_", vkey), tname)),
		)
		s1 := func() any {
			if (alTruthy(same) && (!alTruthy(isMulti))) {
				return alPut(s0, alCat("__cpp_single___adt_", vkey), true)
			} else if (alTruthy(same) && alTruthy(isMulti)) {
				ren := func() any { if (modPfx == nil) { return vshort }; return alCat(xarCppFmtModPath(modPfx, kw), "::", vshort) }()
				return alPut(s0, alCat("__cpp_vrename___adt_", vkey), ren)
			} else {
				return s0
			}
		}()
		s2 := func() any { if (tarity > 0) { return alPut(alPut(s1, alCat("__cpp_vgeneric___adt_", vkey), tname), alCat("__cpp_vtarity___adt_", vkey), tarity) }; return s1 }()
		ftys := func() any { if pairp(v) { return xarCppExtractFieldTys(alTail(v), nil) }; return nil }()
		s2b := func() any { if (pairp(v) && (!(ftys == nil))) { return alPut(s2, alCat("__cpp_vinfo___adt_", vkey), alCons(tps, ftys)) }; return s2 }()
		s3 := func() any { if pairp(v) { return xarCppPrescanStructAccs(modPfx, vlow, alTail(v), boxSet, kw, s2b) }; return s2b }()
		pkey := func() any { if (modPfx == nil) { return alCat(vlow, "-p") }; return alCat(modPfx, "/", vlow, "-p") }()
		s4 := xarCppPutPred(pkey, modPfx, vshort, s3)
		return xarCppPrescanDataVariants(alTail(vs), modPfx, tlow, tname, tps, isMulti, tarity, boxSet, kw, s4)
	}
}

// Prescan C++20 structs, ADTs, type aliases, field accessors, qualified predicates, `-> bool` functions, and param types into `stbl`.
func xarCppPrescanExtrasLoop(forms any, modPfx any, kw any, stbl any, cases any, scopeTys any, definedTys any) any {
	if (forms == nil) {
		return stbl
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarCppPrescanExtrasLoop(rem, modPfx, kw, stbl, cases, scopeTys, definedTys)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				mpfx := stringDowncase(alStr(alHead(alTail(f))))
				mtys := xarCppPrescanScopeTypes(alTail(alTail(f)), map[any]any{})
				s1 := xarCppPrescanExtrasLoop(alTail(alTail(f)), mpfx, kw, stbl, cases, mtys, map[any]any{})
				return xarCppPrescanExtrasLoop(rem, modPfx, kw, s1, cases, scopeTys, definedTys)
			} else if (alTruthy(xarStrEq2(hn, "struct", "defstruct")) &&
				(flen >= 2) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_ssym, sraw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
				slow := stringDowncase(sraw)
				menv := xarEnvWithMod(xarCppEnvEmpty(stbl), modPfx, map[any]any{}, map[any]any{})
				sshort := xarCppDeclPascal(sraw, modPfx, stbl, kw)
				fields := xarStructFieldsCtx(f, stbl, map[any]any{}, xarEnvToModCtx(menv))
				undefSet := alPut(xarCppDiffSets(mapKeys(scopeTys), definedTys, map[any]any{}), slow, true)
				s0 := xarCppRecordDeclType(modPfx, sshort, stbl)
				s1 := xarCppPrescanStructAccs(modPfx, slow, fields, undefSet, kw, s0)
				pkey := func() any { if (modPfx == nil) { return alCat(slow, "-p") }; return alCat(modPfx, "/", slow, "-p") }()
				s2 := xarCppPutPred(pkey, modPfx, sshort, s1)
				return xarCppPrescanExtrasLoop(rem, modPfx, kw, s2, cases, scopeTys, alPut(definedTys, slow, true))
			} else if (alTruthy(xarStrEq2(hn, "data", "deftype")) &&
				(flen >= 2) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_tsym, traw, tps0 := xarSplitTypeHdr(alHead(alTail(f)))
				vtps, _evs := xarPartitionTparams(tps0)
				vs := alTail(alTail(f))
				tlow := stringDowncase(traw)
				stbl0 := func() any { if alEqual(hn, "deftype") { return xarPrescanDataVariants(tlow, vs, stbl, cases, modPfx) }; return stbl }()
				tshort := xarCppDeclPascal(traw, modPfx, stbl0, kw)
				tname := func() any { if (modPfx == nil) { return tshort }; return alCat(xarCppFmtModPath(modPfx, kw), "::", tshort) }()
				isMulti := (pairp(vs) && pairp(alTail(vs)))
				tarity := xarProperListLen(vtps)
				undefSet := alPut(xarCppDiffSets(mapKeys(scopeTys), definedTys, map[any]any{}), tlow, true)
				s0 := xarCppRecordDeclType(modPfx, tshort, stbl0)
				s0b := func() any {
					if (tarity == 0) {
						return xarCppPutPred(
							func() any { if (modPfx == nil) { return alCat(tlow, "-p") }; return alCat(modPfx, "/", tlow, "-p") }(),
							modPfx,
							tshort,
							s0,
						)
					} else {
						return s0
					}
				}()
				s1 := xarCppPrescanDataVariants(vs, modPfx, tlow, tname, vtps, isMulti, tarity, undefSet, kw, s0b)
				return xarCppPrescanExtrasLoop(rem, modPfx, kw, s1, cases, scopeTys, alPut(definedTys, tlow, true))
			} else if (alEqual(hn, "type") &&
				(flen >= 3) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_tsym, traw, tps := xarSplitTypeHdr(alHead(alTail(f)))
				cname := xarCppDeclPascal(traw, modPfx, stbl, kw)
				s0 := xarCppRecordDeclType(modPfx, cname, stbl)
				s1 := func() any {
					if (tps == nil) {
						menv := xarEnvWithMod(xarCppEnvEmpty(s0), modPfx, map[any]any{}, map[any]any{})
						rhs := xarCppRenderType(alHead(alTail(alTail(f))), kw, menv, s0)
						al0 := alGet(s0, "__cpp_aliases")
						al1 := func() any { if (al0 == nil) { return map[any]any{} }; return al0 }()
						al2 := func() any { if (modPfx == nil) { return alPut(al1, cname, rhs) }; return alPut(alPut(al1, alCat(modPfx, "::", cname), rhs), alCat(xarCppFmtModPath(modPfx, kw), "::", cname), rhs) }()
						return alPut(s0, "__cpp_aliases", al2)
					} else {
						return s0
					}
				}()
				return xarCppPrescanExtrasLoop(rem, modPfx, kw, s1, cases, scopeTys, definedTys)
			} else if ((flen >= 3) &&
				(alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				alTruthy(xarFnHdrP(alHead(alTail(f))))) {
				_fsym, fraw, tps0 := xarSplitFnHdr(alHead(alTail(f)))
				vtps, evs := xarPartitionTparams(tps0)
				params := alHead(alTail(alTail(f)))
				rest := alTail(alTail(alTail(f)))
				evset := func() any { if (evs == nil) { return nil }; return xarTparamStrsToSet(evs, map[any]any{}) }()
				vtpset := func() any { if (vtps == nil) { return nil }; return xarTparamStrsToSet(vtps, map[any]any{}) }()
				ptys := func() any { if pairp(params) { return xarGoExtractParamTys(params, stbl, nil) }; return nil }()
				flow := stringDowncase(fraw)
				fkey := func() any { if (modPfx == nil) { return flow }; return alCat(modPfx, "/", flow) }()
				s1 := func() any {
					if (ptys == nil) {
						return stbl
					} else {
						pm0 := alGet(stbl, "__cpp_fn_ptys")
						return alPut(stbl, "__cpp_fn_ptys", alPut(func() any { if (pm0 == nil) { return map[any]any{} }; return pm0 }(), fkey, []any{modPfx, vtpset, ptys}))
					}
				}()
				hasRet, rawRet, _hc, _cs, _rq, _en, _dc, _body := xarSplitDefunPartsEv(rest, evset)
				isBool := alAnd(
					hasRet,
					func() any {
						return alAnd(
							symbolp(rawRet),
							func() any {
								return xarStrEq2(stringDowncase(alStr(rawRet)), "bool", "boolean")
							},
						)
					},
				)
				isOpt := alAnd(
					hasRet,
					func() any {
						return (pairp(rawRet) &&
							symbolp(alHead(rawRet)) &&
							alEqual(stringDowncase(alStr(alHead(rawRet))), "?"))
					},
				)
				menv := func() any { if (modPfx == nil) { return xarCppEnvEmpty(s1) }; return xarEnvWithMod(xarCppEnvEmpty(s1), modPfx, map[any]any{}, map[any]any{}) }()
				isLst := alAnd(hasRet, func() any { return xarCppAlienTyIsListP(rawRet, menv, s1) })
				s2 := func() any {
					if alTruthy(isBool) {
						bm0 := alGet(s1, "__cpp_fn_bool")
						return alPut(s1, "__cpp_fn_bool", alPut(func() any { if (bm0 == nil) { return map[any]any{} }; return bm0 }(), fkey, true))
					} else {
						return s1
					}
				}()
				s3 := func() any {
					if alTruthy(isOpt) {
						om0 := alGet(s2, "__cpp_fn_opt")
						return alPut(s2, "__cpp_fn_opt", alPut(func() any { if (om0 == nil) { return map[any]any{} }; return om0 }(), fkey, true))
					} else {
						return s2
					}
				}()
				s4 := func() any {
					if alTruthy(isLst) {
						lm0 := alGet(s3, "__cpp_fn_list")
						return alPut(s3, "__cpp_fn_list", alPut(func() any { if (lm0 == nil) { return map[any]any{} }; return lm0 }(), fkey, true))
					} else {
						return s3
					}
				}()
				return xarCppPrescanExtrasLoop(rem, modPfx, kw, s4, cases, scopeTys, definedTys)
			} else {
				return xarCppPrescanExtrasLoop(rem, modPfx, kw, stbl, cases, scopeTys, definedTys)
			}
		}
	}
}

// Entrypoint for C++20 extra prescan collecting scope types, aliases, accessors, predicates, and function signatures.
func xarCppPrescanExtras(forms any, modPfx any, kw any, stbl any, cases any) any {
	stys := xarCppPrescanScopeTypes(forms, map[any]any{})
	return xarCppPrescanExtrasLoop(forms, modPfx, kw, stbl, cases, stys, map[any]any{})
}

// Full C++20 rendering pipeline combining prescan, injective mangling, scope ordering, forward decls, single-pass prelude, includes, and UTF-8 hygiene.
func xarRenderCppProgramFull(forms any, annotate any, cases any, docs any) (any, any, any, any, any) {
	r := func() any {
		// with-arena
		stats := xarPrescanWithCases(forms, cases)
		stblBase := alAt(stats, 7)
		kw := xarCppBuildMangle(forms, stblBase)
		stbl0 := xarFixPascalCollisions(alPut(stblBase, "__kw_cpp", kw))
		stbl := xarCppPrescanExtras(forms, nil, kw, stbl0, cases)
		banner := xarCppRenderBanner(stats)
		env0 := xarCppEnvSeedTopDefs(forms, xarCppEnvEmpty(stbl))
		body := xarCppRenderScope(forms, env0, stbl, annotate, docs, "t:")
		prelude := xarCppRenderPrelude(body)
		incs := xarCppRenderIncludes(prelude, body)
		full := alCat(prelude, body)
		out := xarCppFixUtf8(func() any { if (alLen(body) == 0) { return alCat(banner, incs) }; return alCat(banner, incs, full) }())
		return []any{out, alAt(stats, 0), alAt(stats, 1), alAt(stats, 2), xarCountLines(out)}
	}()
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3), alAt(r, 4)
}

// Render parsed Alien forms to C++20 without raw-source docblocks.
func xarRenderCppProgram(forms any, annotate any, cases any) any {
	return xarRenderCppProgramFull(forms, annotate, cases, map[any]any{})
}

// Render an Alien file to C++20 using raw source text to preserve declaration casing and `///` docblocks.
func xarRenderCppProgramSrc(src any, forms any, annotate any) any {
	return xarRenderCppProgramFull(forms, annotate, xarScanDeclCases(src), xarScanDocblocks(src))
}

