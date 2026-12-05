# [Alien pure view (python) | 306 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
    if type(x) is int: return x
    if type(x) is float:
        if x != x or x == float("inf") or x == float("-inf"): raise ValueError("int of a non-finite float")
        return int(x)
    if type(x) is str:
        i, n = 0, len(x)
        while i < n and x[i] in " \t\n\r": i += 1
        j = i + 1 if i < n and x[i] in "+-" else i
        k = j
        while k < n and "0" <= x[k] <= "9": k += 1
        return int(x[i:k]) if k > j else 0
    raise TypeError("int: unsupported operand")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default
    if not isinstance(v, list): raise TypeError("vec-get-or: expected vec")
    if type(i) is not int: raise TypeError("index must be an integer")
    k = i + len(v) if i < 0 else i
    return v[k] if 0 <= k < len(v) else d
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Build 2-space indentation strings in 8-space chunks for C++20 nesting depths beyond the fast-path cache.
def xar_cpp_spaces_loop(n, acc):
    if (n <= 0):
        return bytes_concat(acc)
    elif (n >= 4):
        return xar_cpp_spaces_loop(al_wrap((n - 4)), cons("        ", acc))
    else:
        return xar_cpp_spaces_loop(al_wrap((n - 1)), cons("  ", acc))

# Return 2-space indentation for a C++20 nesting level, fast-pathing depths 0..8.
def xar_cpp_indent(lvl):
    __xar_case_k = lvl
    if al_equal(__xar_case_k, 0):
        return ""
    elif al_equal(__xar_case_k, 1):
        return "  "
    elif al_equal(__xar_case_k, 2):
        return "    "
    elif al_equal(__xar_case_k, 3):
        return "      "
    elif al_equal(__xar_case_k, 4):
        return "        "
    elif al_equal(__xar_case_k, 5):
        return "          "
    elif al_equal(__xar_case_k, 6):
        return "            "
    elif al_equal(__xar_case_k, 7):
        return "              "
    elif al_equal(__xar_case_k, 8):
        return "                "
    else:
        return xar_cpp_spaces_loop(lvl, None)

# Format a byte as a 3-digit C++ octal escape `\NNN` (immune to greedy hex-escape continuation).
def xar_cpp_oct_byte(cc):
    return ("\\" + bytes_byte(al_wrap((48 + ((cc >> 6) & 7)))) + bytes_byte(al_wrap((48 + ((cc >> 3) & 7)))) + bytes_byte(al_wrap((48 + (cc & 7)))))

# Map ASCII control characters, quotes, and backslashes to canonical C++ string escapes.
def xar_cpp_esc_ascii(cc):
    __xar_case_k = cc
    if al_equal(__xar_case_k, 10):
        return "\\n"
    elif al_equal(__xar_case_k, 13):
        return "\\r"
    elif al_equal(__xar_case_k, 9):
        return "\\t"
    elif al_equal(__xar_case_k, 34):
        return "\\\""
    elif al_equal(__xar_case_k, 92):
        return "\\\\"
    else:
        return xar_cpp_oct_byte(cc)

# Check whether byte sequence at `i` in `s` is a UTF-8 bidirectional control character (`-Wbidi-chars`).
def xar_cpp_bidi_len(s, i, n):
    c0 = al_at(s, i)
    if (al_num_eq(c0, 216) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 156)):
        return 2
    elif (al_num_eq(c0, 226) and (al_wrap((i + 2)) < n)):
        c1 = al_at(s, al_wrap((i + 1)))
        c2 = al_at(s, al_wrap((i + 2)))
        if (al_num_eq(c1, 128) and
            (al_num_eq(c2, 142) or al_num_eq(c2, 143) or ((c2 >= 170) and (c2 <= 174)))):
            return 3
        elif (al_num_eq(c1, 129) and (c2 >= 166) and (c2 <= 169)):
            return 3
        else:
            return 0
    else:
        return 0

# Format `k` consecutive raw bytes starting at `i` as 3-digit C++ octal escapes (used for UTF-8 bidi chars).
def xar_cpp_oct_span(s, i, k, acc):
    if (k <= 0):
        return bytes_concat(reverse(acc))
    else:
        return xar_cpp_oct_span(s, al_wrap((i + 1)), al_wrap((k - 1)), cons(xar_cpp_oct_byte(al_at(s, i)), acc))

# Tail-recursively escape a byte string into a lossless C++20 double-quoted literal, escaping `??` and bidi chars and tracking embedded NUL bytes.
def xar_cpp_escape_str_loop(s, i, n, seg, acc, has_nul):
    if (i >= n):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        lit = bytes_concat(cons("\"", reverse(cons("\"", acc2))))
        if al_truthy(has_nul):
            return ("std::string(" + lit + ", " + str(n) + ")")
        else:
            return lit
    else:
        cc = al_at(s, i)
        if (cc < 128):
            if (al_num_eq(cc, 34) or al_num_eq(cc, 92) or (cc < 32) or al_num_eq(cc, 127)):
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xar_cpp_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_cpp_esc_ascii(cc), acc2), (has_nul if al_truthy(has_nul) else al_bool(al_num_eq(cc, 0))))
            elif (al_num_eq(cc, 63) and (i > 0) and al_num_eq(al_at(s, al_wrap((i - 1))), 63)):
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xar_cpp_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("\\?", acc2), has_nul)
            else:
                return xar_cpp_escape_str_loop(s, al_wrap((i + 1)), n, seg, acc, has_nul)
        else:
            bk = xar_cpp_bidi_len(s, i, n)
            if (bk > 0):
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xar_cpp_escape_str_loop(s, al_wrap((i + bk)), n, al_wrap((i + bk)), cons(xar_cpp_oct_span(s, i, bk, None), acc2), has_nul)
            else:
                k = xar_utf8_seq_len(s, i, n)
                if (k > 0):
                    return xar_cpp_escape_str_loop(s, al_wrap((i + k)), n, seg, acc, has_nul)
                else:
                    acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                    return xar_cpp_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_cpp_oct_byte(cc), acc2), has_nul)

# Wrap a byte string in a lossless C++20 string literal (`std::string("...", len)` when NUL is present).
def xar_cpp_escape_str(s):
    return xar_cpp_escape_str_loop(s, 0, al_len(s), 0, None, None)

# Test whether `s` ends with `\` optionally followed by horizontal spaces/tabs (C++20 Phase-2 line splice trigger).
def xar_cpp_ends_with_bs_p(s, i):
    if (i < 0):
        return None
    elif al_truthy((
        lambda c:
            (
                al_bool(al_num_eq(c, 32)) or
                (al_bool(al_num_eq(c, 9)) or (al_bool(al_num_eq(c, 11)) or al_bool(al_num_eq(c, 12))))
            )
    )(al_at(s, i))):
        return xar_cpp_ends_with_bs_p(s, al_wrap((i - 1)))
    else:
        return al_bool(al_num_eq(al_at(s, i), 92))

# Sanitize C++20 comment text: strip line breaks/NUL/bad UTF-8/bidi chars, break `??` trigraphs and block delimiters.
def xar_cpp_sanitize_comment_loop(s, i, n, seg, is_block, acc):
    if (i >= n):
        out = (
            s
            if ((acc is None) and al_num_eq(seg, 0))
            else bytes_concat(reverse((cons(al_sub(s, seg, i), acc) if (i > seg) else acc)))
        )
        if ((not al_truthy(is_block)) and
            al_truthy(xar_cpp_ends_with_bs_p(out, al_wrap((al_len(out) - 1))))):
            return (out + " //")
        else:
            return out
    else:
        cc = al_at(s, i)
        if al_num_eq(cc, 0):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xar_cpp_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons("?", acc2))
        elif (al_num_eq(cc, 10) or al_num_eq(cc, 13)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xar_cpp_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons(" ", acc2))
        elif (al_num_eq(cc, 63) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 63)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xar_cpp_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons("? ", acc2))
        elif (al_truthy(is_block) and
            al_num_eq(cc, 42) and
            (al_wrap((i + 1)) < n) and
            al_num_eq(al_at(s, al_wrap((i + 1))), 47)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xar_cpp_sanitize_comment_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), is_block, cons("* /", acc2))
        elif (al_truthy(is_block) and
            al_num_eq(cc, 47) and
            (al_wrap((i + 1)) < n) and
            al_num_eq(al_at(s, al_wrap((i + 1))), 42)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xar_cpp_sanitize_comment_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), is_block, cons("/ *", acc2))
        elif (al_num_eq(cc, 226) and
            (al_wrap((i + 2)) < n) and
            al_num_eq(al_at(s, al_wrap((i + 1))), 128) and
            (al_num_eq(al_at(s, al_wrap((i + 2))), 168) or al_num_eq(al_at(s, al_wrap((i + 2))), 169))):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xar_cpp_sanitize_comment_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), is_block, cons(" ", acc2))
        elif (cc >= 128):
            bk = xar_cpp_bidi_len(s, i, n)
            if (bk > 0):
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xar_cpp_sanitize_comment_loop(s, al_wrap((i + bk)), n, al_wrap((i + bk)), is_block, cons("?", acc2))
            else:
                k = xar_utf8_seq_len(s, i, n)
                if (k > 0):
                    return xar_cpp_sanitize_comment_loop(s, al_wrap((i + k)), n, seg, is_block, acc)
                else:
                    acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                    return xar_cpp_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons("?", acc2))
        else:
            return xar_cpp_sanitize_comment_loop(s, al_wrap((i + 1)), n, seg, is_block, acc)

# Make arbitrary text safe inside a C++20 single-line or block comment, preventing Phase-2 `\` line splicing and `-Werror` warnings.
def xar_cpp_sanitize_comment(s, is_block):
    return xar_cpp_sanitize_comment_loop(s, 0, al_len(s), 0, is_block, None)

# Format sanitized docblock lines with `/// ` prefixes for C++20 while neutralizing trailing `\` splices, trigraphs, and bidi chars.
def xar_cpp_render_doc_prefix_loop(lines, acc):
    if (lines is None):
        return bytes_concat(reverse(acc))
    else:
        clean = xar_cpp_sanitize_comment(head(lines), None)
        ln = ("///\n" if al_truthy(xar_doc_blank_line_p(clean)) else ("/// " + clean + "\n"))
        return xar_cpp_render_doc_prefix_loop(tail(lines), cons(ln, acc))

# Look up and render the scanned C++20 `///` docblock for an indexed declaration when present.
def xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx):
    if ((docmap is None) or al_num_eq(al_len(doc_pfx), 0) or (not al_truthy(xar_docblock_form_p(f)))):
        return ""
    else:
        lines = docmap.get((doc_pfx + str(idx)))
        if (lines is None):
            return ""
        else:
            return xar_cpp_render_doc_prefix_loop(lines, None)

# Format a C++20 `--annotate` line comment safely neutralized against Phase-2 `\` line splicing and `-Werror` warnings.
def xar_cpp_annotate_line(form):
    raw = format_sexp(form)
    cmp = xar_compact_str_loop(raw, 0, al_len(raw), 0, None, None)
    return ("// Alien: " + xar_cpp_sanitize_comment(cmp, None) + "\n")

# Replace raw NUL and invalid UTF-8 bytes outside string literals with `?` so g++ accepts all comments cleanly.
def xar_cpp_fix_utf8(s):
    return xar_go_fix_utf8(s)

# Return the set of C++20 reserved keywords, alternative operator tokens, prelude/std names, and standard C macros that identifiers must avoid.
def xar_cpp_kw_map() -> dict[Any, Any]:
    return xar_list_to_set(
        [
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
            "exp"
        ]
    )

# List all `al_*` and `sexp` C++20 runtime helper functions emitted selectively on demand.
def xar_cpp_helper_names() -> XarStrlist:
    return [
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
        "al_jit_call"
    ]

# Return C++20 standard types, prelude types, and runtime helper names that user definitions must not shadow.
def xar_cpp_internal_names() -> XarStrset:
    return xar_list_to_set(
        xar_append_fast(
            [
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
                "nullptr_t"
            ],
            xar_cpp_helper_names()
        )
    )

# Check whether every byte of a C++ identifier candidate is `_` so non-wildcard symbols never collapse to `_`.
def xar_cpp_all_under_p(s, i, n):
    if (i >= n):
        return True
    elif al_num_eq(al_at(s, i), 95):
        return xar_cpp_all_under_p(s, al_wrap((i + 1)), n)
    else:
        return None

# Eliminate reserved `__` double-underscore sequences inside a C++20 identifier candidate (`[lex.name]`).
def xar_cpp_no_dunder_loop(s, i, n, seg, acc):
    if (i >= n):
        if ((acc is None) and al_num_eq(seg, 0)):
            return s
        else:
            return bytes_concat(reverse((cons(al_sub(s, seg, i), acc) if (i > seg) else acc)))
    elif (al_num_eq(al_at(s, i), 95) and
        (al_wrap((i + 1)) < n) and
        al_num_eq(al_at(s, al_wrap((i + 1))), 95)):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        return xar_cpp_no_dunder_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), cons("_x_", acc2))
    else:
        return xar_cpp_no_dunder_loop(s, al_wrap((i + 1)), n, seg, acc)

# Ensure a C++ identifier is non-empty, avoids reserved `__` / `_[A-Z]` / leading digits, and avoids C++ keywords and C macros.
def xar_cpp_fix_head(s, kw):
    s0 = ("v_" if (al_num_eq(al_len(s), 0) or al_truthy(xar_cpp_all_under_p(s, 0, al_len(s)))) else s)
    s1 = (xar_cpp_no_dunder_loop(s0, 0, al_len(s0), 0, None) if (string_find(s0, "__", 0) >= 0) else s0)
    c0 = al_at(s1, 0)
    s2 = (("v_" + s1) if ((c0 >= 48) and (c0 <= 57)) else (("v" + s1) if (al_num_eq(c0, 95) and
        (al_len(s1) > 1) and
        al_truthy((lambda c1: (al_bool((c1 >= 65)) and al_bool((c1 <= 90))))(al_at(s1, 1)))) else s1))
    if (s2 in kw):
        return (s2 + "_")
    else:
        return s2

# Sanitize each dot-separated segment of an Alien module path for C++20 `::` namespace formatting.
def xar_cpp_fmt_mod_segs(segs, kw, acc):
    if (segs is None):
        return reverse(acc)
    else:
        return xar_cpp_fmt_mod_segs(tail(segs), kw, cons(xar_cpp_sanitize_ident(head(segs), kw), acc))

# Format a dotted Alien module path as a `::`-joined C++20 nested namespace path.
def xar_cpp_fmt_mod_path(modraw, kw):
    segs = xar_split_dot_loop(modraw, 0, al_len(modraw), 0, None)
    fsegs = xar_cpp_fmt_mod_segs(segs, kw, None)
    return string_join(fsegs, "::")

# Compute the base snake_case C++ identifier for a raw symbol, preserving qualified `mod/member` as `mod::member`.
def xar_cpp_sanitize_ident_base(raw, kw):
    if al_equal(raw, "_"):
        return "_"
    else:
        n = al_len(raw)
        sl = (
            -1
            if (al_equal(raw, "/") or
                al_equal(raw, "fx/") or
                al_equal(raw, "f64/") or
                al_equal(raw, "/=") or
                (bytes_find_byte(raw, 0, 47) < 0))
            else xar_last_slash_loop(raw, 0, n, -1)
        )
        if ((sl > 0) and
            (al_wrap((sl + 1)) < n) and
            al_truthy(xar_qual_prefix_ok(raw, al_sub(raw, 0, sl), kw))):
            pfx = al_sub(raw, 0, sl)
            mem = al_sub(raw, al_wrap((sl + 1)), n)
            return (xar_cpp_fmt_mod_path(pfx, kw) + "::" + xar_cpp_sanitize_ident(mem, kw))
        else:
            return xar_cpp_fix_head(xar_san_loop(raw, 0, n, 0, None, None, None), kw)

# Look up the injective mangled C++ identifier via `scache` fast path, `mg:` override, or base sanitization.
def xar_cpp_sanitize_ident(raw, kw):
    if al_equal(raw, "_"):
        return "_"
    else:
        sc = kw.get(sym("scache"))
        hit = (None if (sc is None) else sc.get(raw))
        if (not (hit is None)):
            return hit
        else:
            mg = kw.get(("mg: " + raw))
            if (not (mg is None)):
                return mg
            else:
                return xar_cpp_sanitize_ident_base(raw, kw)

# Convert a raw Alien name to a keyword-safe PascalCase C++ identifier for structs, ADTs, and template parameters.
def xar_cpp_pascal_ident(raw, kw):
    base = xar_pascal_loop(raw, 0, al_len(raw), True, None)
    return xar_cpp_fix_head(base, kw)

# Look up the scanned original PascalCase declaration name for `raw` in `curmod` (preserving `IntList`, `GirKernel`, etc.).
def xar_cpp_decl_pascal(raw, curmod, stbl, kw):
    low = string_downcase(raw)
    qkey = (low if (curmod is None) else (curmod + "/" + low))
    hit = (None if (stbl is None) else stbl.get(("__pascal_" + qkey)))
    hit2 = (stbl.get(("__pascal_" + low)) if ((hit is None) and (not (stbl is None))) else hit)
    base = (hit2 if stringp(hit2) else xar_pascal_loop(raw, 0, al_len(raw), True, None))
    return xar_cpp_fix_head(base, kw)

# Collect user-defined function, macro, and `defvar` names across top-level and module forms to guard C++ prelude names.
def xar_cpp_user_defs_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        f = head(stk)
        rest = tail(stk)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_cpp_user_defs_loop(rest, acc)
        elif ((al_eq(head(f), sym("def")) or
                al_eq(head(f), sym("defun")) or
                al_eq(head(f), sym("def-")) or
                al_eq(head(f), sym("defun-local"))) and
            pairp(tail(f)) and
            al_truthy(xar_fn_hdr_p(head(tail(f))))):
            _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
            return xar_cpp_user_defs_loop(rest, map_put(acc, fraw, True))
        elif ((al_eq(head(f), sym("defmacro")) or al_eq(head(f), sym("defvar"))) and
            pairp(tail(f)) and
            symbolp(head(tail(f)))):
            return xar_cpp_user_defs_loop(rest, map_put(acc, str(head(tail(f))), True))
        elif (al_eq(head(f), sym("module")) and pairp(tail(f))):
            return xar_cpp_user_defs_loop(xar_append_fast(tail(tail(f)), rest), acc)
        else:
            return xar_cpp_user_defs_loop(rest, acc)

# Mark slash-bearing top-level `def`/`defmacro`/`defvar` declarations with `tl:` so they never split as `mod::member`.
def xar_cpp_top_slash_defs_loop(forms, stbl, kw):
    if (forms is None):
        return kw
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)) and pairp(tail(f)))):
            return xar_cpp_top_slash_defs_loop(rem, stbl, kw)
        elif ((al_eq(head(f), sym("def")) or
                al_eq(head(f), sym("defun")) or
                al_eq(head(f), sym("def-")) or
                al_eq(head(f), sym("defun-local"))) and
            al_truthy(xar_fn_hdr_p(head(tail(f))))):
            _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
            return xar_cpp_top_slash_defs_loop(rem, stbl, (xar_top_slash_mark_one(fraw, stbl, kw) if (bytes_find_byte(fraw, 0, 47) >= 0) else kw))
        elif ((al_eq(head(f), sym("defmacro")) or al_eq(head(f), sym("defvar"))) and symbolp(head(tail(f)))):
            raw = str(head(tail(f)))
            return xar_cpp_top_slash_defs_loop(rem, stbl, (xar_top_slash_mark_one(raw, stbl, kw) if (bytes_find_byte(raw, 0, 47) >= 0) else kw))
        else:
            return xar_cpp_top_slash_defs_loop(rem, stbl, kw)

# Precompute base C++ identifiers and a raw-to-base map in one pass so collision checks avoid re-sanitizing symbols.
def xar_cpp_mangle_bases_and_map(names, kw, bases, bmap):
    if (names is None):
        return (bases, bmap)
    else:
        raw = head(names)
        b = xar_cpp_sanitize_ident_base(raw, kw)
        return xar_cpp_mangle_bases_and_map(tail(names), kw, map_put(bases, b, True), map_put(bmap, raw, b))

# Assign unique C++ identifiers across all symbols while populating the `scache` memo table for slash-free names.
def xar_cpp_mangle_assign2(names, kw, bases, bmap, taken, ov, scache, udefs):
    if (names is None):
        return (taken, ov, scache)
    else:
        raw = head(names)
        b = bmap.get(raw)
        owner_ok = (al_equal(taken.get(b), sym("internal")) and al_bool((udefs.get(raw) is None)))
        cacheable = al_bool((bytes_find_byte(raw, 0, 47) < 0))
        if (al_equal(raw, "_") or (not (b in taken)) or al_truthy(owner_ok)):
            return xar_cpp_mangle_assign2(tail(names), kw, bases, bmap, map_put(taken, b, raw), ov, (map_put(scache, raw, b) if al_truthy(cacheable) else scache), udefs)
        else:
            cand = xar_mangle_fresh(b, 2, taken, bases)
            return xar_cpp_mangle_assign2(tail(names), kw, bases, bmap, map_put(taken, cand, raw), map_put(ov, ("mg: " + raw), cand), (map_put(scache, raw, cand) if al_truthy(cacheable) else scache), udefs)

# Build the per-program C++20 keyword, `tl:` slash-def, `scache`, and injective mangling table.
def xar_cpp_build_mangle(forms, stbl):
    kw00 = map_put(xar_cpp_kw_map(), "qm-on", True)
    kw01 = xar_top_slash_marks(stbl, xar_merge_map(kw00, xar_qual_mods_loop(forms, {})))
    kw0 = xar_cpp_top_slash_defs_loop(forms, stbl, kw01)
    names0 = xar_collect_syms(forms, None, {}, None)
    names = xar_append_fast(names0, xar_synth_ctor_names(forms, xar_name_set(names0, {}), None))
    udefs = xar_cpp_user_defs_loop(forms, {})
    inames = xar_cpp_internal_names()
    res0 = map_put(xar_list_to_set(xar_cpp_helper_names()), "_", True)
    taken0 = xar_mark_internal(map_keys(inames), res0)
    kw1 = xar_mangle_marks_pfx(map_keys(inames), "int: ", kw0)
    bases, bmap = xar_cpp_mangle_bases_and_map(names, kw0, {}, {})
    taken, ov, scache = xar_cpp_mangle_assign2(names, kw0, bases, bmap, taken0, {}, {}, udefs)
    return map_put(xar_mangle_marks(map_keys(taken), xar_merge_map(kw1, ov)), sym("scache"), scache)

# Fetch the prebuilt C++20 mangling/keyword table from the symbol table, falling back to the base keyword set.
def xar_cpp_stbl_kw(stbl):
    k = (None if (stbl is None) else stbl.get("__kw_cpp"))
    if (k is None):
        return xar_cpp_kw_map()
    else:
        return k

# Format a top-level function name for C++20 (`main` is already reserved to `main_` via `xar-cpp-kw-map`).
def xar_cpp_fn_name_for(raw, _curmod, kw):
    return xar_cpp_sanitize_ident(raw, kw)

# Create a fresh C++20 lexical scope environment backed by the symbol table's mangling map.
def xar_cpp_env_empty(stbl):
    return [{}, {}, xar_cpp_stbl_kw(stbl), None, {}, {}]

# Allocate a collision-free C++20 local variable name, appending numeric suffixes when shadowing in-scope names.
def xar_cpp_env_alloc(raw_sym, env):
    raw = (str(raw_sym) if symbolp(raw_sym) else "v_")
    kw = xar_env_kw(env)
    base = xar_cpp_sanitize_ident(raw, kw)
    rmap = xar_env_rmap(env)
    used = xar_env_used(env)
    need_fresh = (al_bool((base in used)) or al_bool((("int: " + base) in kw)))
    chosen = (xar_env_fresh_loop(base, 2, used, kw) if al_truthy(need_fresh) else base)
    nrmap = map_put(rmap, raw, chosen)
    nused = map_put(used, chosen, True)
    return (chosen, [nrmap, nused, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)])

# Allocate a fresh C++20 local variable name while keeping `_` intact as a discard marker.
def xar_cpp_env_alloc_wild(raw_sym, env):
    raw = (str(raw_sym) if symbolp(raw_sym) else "_")
    if al_equal(raw, "_"):
        return ("_", env)
    else:
        return xar_cpp_env_alloc(raw_sym, env)

# Resolve a type or ADT variant name to its C++20 PascalCase identifier, qualifying cross-namespace inline modules with `::`.
def xar_cpp_lookup_pascal(raw, env, stbl, kw):
    cm = xar_env_curmod(env)
    tmod, mem = xar_resolve_mod_sym(raw, True, env, stbl)
    if (not (tmod is None)):
        qlow = (tmod + "/" + string_downcase(mem))
        hit = (None if (stbl is None) else stbl.get(("__pascal_" + qlow)))
        mbase = xar_cpp_fix_head((xar_pascal_loop(mem, 0, al_len(mem), True, None) if (hit is None) else hit), kw)
        if ((not (cm is None)) and al_equal(cm, tmod)):
            return mbase
        else:
            return (xar_cpp_fmt_mod_path(tmod, kw) + "::" + mbase)
    else:
        n = al_len(raw)
        sl = (
            -1
            if (al_equal(raw, "/") or
                al_equal(raw, "fx/") or
                al_equal(raw, "f64/") or
                al_equal(raw, "/=") or
                (bytes_find_byte(raw, 0, 47) < 0))
            else xar_last_slash_loop(raw, 0, n, -1)
        )
        if ((sl > 0) and
            (al_wrap((sl + 1)) < n) and
            al_truthy(xar_qual_prefix_ok(raw, al_sub(raw, 0, sl), kw))):
            pfx = al_sub(raw, 0, sl)
            mem_2 = al_sub(raw, al_wrap((sl + 1)), n)
            low = string_downcase(raw)
            hit = (None if (stbl is None) else stbl.get(("__pascal_" + low)))
            mbase = (xar_pascal_loop(mem_2, 0, al_len(mem_2), True, None) if (hit is None) else hit)
            return (xar_cpp_fmt_mod_path(pfx, kw) + "::" + xar_cpp_fix_head(mbase, kw))
        else:
            low = string_downcase(raw)
            hit = (None if (stbl is None) else stbl.get(("__pascal_" + low)))
            base = (xar_pascal_loop(raw, 0, al_len(raw), True, None) if (hit is None) else hit)
            return xar_cpp_fix_head(base, kw)

# Resolve a symbol reference in C++20 by checking local bindings, inline namespaces (`mod::fn`), and injective mangling.
def xar_cpp_env_lookup(raw, env, stbl):
    hit = xar_env_rmap(env).get(raw)
    if al_truthy(hit):
        return hit
    else:
        kw = xar_env_kw(env)
        cm = xar_env_curmod(env)
        if ((bytes_find_byte(raw, 0, 47) < 0) and
            al_truthy((
                lambda uq:
                    (al_bool((uq is None)) or al_bool((not (string_downcase(raw) in uq))))
            )(xar_env_unqual(env)))):
            return xar_cpp_sanitize_ident(raw, kw)
        else:
            tmod, mem = xar_resolve_mod_sym(raw, None, env, stbl)
            if (not (tmod is None)):
                mfn = xar_cpp_sanitize_ident(mem, kw)
                if ((not (cm is None)) and al_equal(cm, tmod)):
                    return mfn
                else:
                    return (xar_cpp_fmt_mod_path(tmod, kw) + "::" + mfn)
            else:
                return xar_cpp_sanitize_ident(raw, kw)

# Mark sanitized imported symbol names as used in the C++20 scope environment to prevent local shadowing collisions.
def xar_cpp_add_used_idents(ks, kw, used):
    if (ks is None):
        return used
    else:
        return xar_cpp_add_used_idents(tail(ks), kw, map_put(used, xar_cpp_sanitize_ident(head(ks), kw), True))

# Update C++20 scope aliases, unqualified imports, and reserved names from an `(import ...)` form.
def xar_cpp_env_apply_import(env, f, stbl):
    if (not (pairp(tail(f)) and symbolp(head(tail(f))))):
        return env
    else:
        tm = string_downcase(str(head(tail(f))))
        has_al, alias, has_on, onlys = xar_parse_import_opts(tail(tail(f)), None, None, None, None)
        apfx = (string_downcase(str(alias)) if al_truthy(has_al) else tm)
        al0 = xar_env_aliases(env)
        al1 = map_put(({} if (al0 is None) else al0), apfx, tm)
        uq0 = (lambda m: ({} if (m is None) else m))(xar_env_unqual(env))
        uq1 = (xar_env_add_only(uq0, tm, onlys) if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys))) else (uq0 if al_truthy(has_al) else (
            lambda exp_all:
                (
                    lambda exps:
                        (
                            xar_env_add_keys(uq0, tm, map_keys(exps))
                            if ((not al_truthy(exp_all)) and (not (exps is None)))
                            else (
                                lambda defs:
                                    (uq0 if (defs is None) else xar_env_add_keys(uq0, tm, map_keys(defs)))
                            )((None if (stbl is None) else stbl.get(("__mod_defs_" + tm))))
                        )
                )((None if (stbl is None) else stbl.get(("__mod_exps_" + tm))))
        )((None if (stbl is None) else stbl.get(("__mod_exp_all_" + tm))))))
        kw = xar_env_kw(env)
        u1 = xar_cpp_add_used_idents(map_keys(uq1), kw, xar_env_used(env))
        u2 = map_put(u1, xar_cpp_sanitize_ident(apfx, kw), True)
        return xar_env_with_mod(xar_env_with_used(env, u2), xar_env_curmod(env), al1, uq1)

# Pre-register top-level or module function names in the C++20 used-identifier set before rendering bodies.
def xar_cpp_collect_top_defs(forms, kw, curmod, used):
    if (forms is None):
        return used
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (xar_proper_list_len(f) >= 3) and
            (((al_eq(head(f), sym("defun")) or
                        al_eq(head(f), sym("defun-local")) or
                        al_eq(head(f), sym("def")) or
                        al_eq(head(f), sym("def-"))) and
                    al_truthy(xar_fn_hdr_p(head(tail(f))))) or
                (al_eq(head(f), sym("defmacro")) and symbolp(head(tail(f)))))):
            _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
            return xar_cpp_collect_top_defs(rem, kw, curmod, map_put(used, xar_cpp_fn_name_for(fraw, curmod, kw), True))
        else:
            return xar_cpp_collect_top_defs(rem, kw, curmod, used)

# Populate the C++20 lexical rename map with top-level/module function and macro bindings.
def xar_cpp_seed_def_names(forms, rmap, kw, curmod):
    if (forms is None):
        return rmap
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (xar_proper_list_len(f) >= 3) and
            (((al_eq(head(f), sym("def")) or
                        al_eq(head(f), sym("defun")) or
                        al_eq(head(f), sym("def-")) or
                        al_eq(head(f), sym("defun-local"))) and
                    al_truthy(xar_fn_hdr_p(head(tail(f))))) or
                (al_eq(head(f), sym("defmacro")) and symbolp(head(tail(f)))))):
            _fsym, raw, _tps = xar_split_fn_hdr(head(tail(f)))
            return xar_cpp_seed_def_names(tail(forms), map_put(rmap, raw, xar_cpp_fn_name_for(raw, curmod, kw)), kw, curmod)
        else:
            return xar_cpp_seed_def_names(tail(forms), rmap, kw, curmod)

# Seed a C++20 scope environment with top-level or namespace definition names and used-identifier reservations.
def xar_cpp_env_seed_top_defs(forms, env):
    kw = xar_env_kw(env)
    cm = xar_env_curmod(env)
    u1 = xar_cpp_collect_top_defs(forms, kw, cm, xar_env_used(env))
    rm = xar_cpp_seed_def_names(forms, xar_env_rmap(env), kw, cm)
    return [rm, u1, kw, cm, xar_env_aliases(env), xar_env_unqual(env)]

# Pick a collision-free C++20 template parameter name, preferring `<Base>T` (e.g. `OkT`, `ErrT`) before numeric suffixes.
def xar_cpp_tparam_fresh(base, taken):
    cand_t = (base + "T")
    if (not (cand_t in taken)):
        return cand_t
    else:
        return xar_tparam_fresh(base, 2, taken)

# Insert a list of string names into a `taken` set map.
def xar_cpp_add_str_set(xs, m):
    if (xs is None):
        return m
    else:
        return xar_cpp_add_str_set(tail(xs), map_put(m, head(xs), True))

# Disambiguate C++20 template type parameters against prelude types, scope type declarations, and declaring struct/variant names.
def xar_cpp_disambig_tparams_loop(tps, kw, taken, acc_vs, tpmap):
    if (tps is None):
        return (reverse(acc_vs), tpmap)
    else:
        tp = head(tps)
        base = xar_cpp_pascal_ident(tp, kw)
        chosen = (xar_cpp_tparam_fresh(base, taken) if (base in taken) else base)
        ntaken = map_put(taken, chosen, True)
        ntpmap = (tpmap if (tp in tpmap) else map_put(tpmap, tp, chosen))
        return xar_cpp_disambig_tparams_loop(tail(tps), kw, ntaken, cons(chosen, acc_vs), ntpmap)

# Convert C++20 generic header parameters into distinct `typename` names that never shadow declared structs, ADTs, or variants.
def xar_cpp_disambig_tparams(tps, kw, env, stbl, extra_names):
    vtps, _evs = xar_partition_tparams(tps)
    if (vtps is None):
        return (None, None)
    else:
        cm = (None if (env is None) else xar_env_curmod(env))
        top_ts = (None if (stbl is None) else stbl.get("__cpp_decl_types_top"))
        mod_ts = (None if ((stbl is None) or (cm is None)) else stbl.get(("__cpp_decl_types_" + cm)))
        t0 = ({} if (top_ts is None) else top_ts)
        t1 = (t0 if (mod_ts is None) else xar_merge_map(t0, mod_ts))
        t2 = xar_cpp_add_str_set(["AlVal", "AlSym", "AlPid", "AlPair", "AlMap", "AlBox", "Std"], t1)
        taken = xar_cpp_add_str_set(extra_names, t2)
        return xar_cpp_disambig_tparams_loop(vtps, kw, taken, None, {})

# Translate a list of Alien type expressions into C++20 type strings while respecting template type parameters in scope.
def xar_cpp_render_type_list(tys, kw, env, stbl, tpset, acc):
    if (tys is None):
        return reverse(acc)
    else:
        return xar_cpp_render_type_list(tail(tys), kw, env, stbl, tpset, cons(xar_cpp_render_type_tp(head(tys), kw, env, stbl, tpset), acc))

# Translate an Alien gradual type into idiomatic C++20 type syntax (`int64_t`, `double`, `std::vector`, `std::optional`, `AlBox`, etc.).
def xar_cpp_render_type_tp(ty0, kw, env, stbl, tpset):
    ty = xar_canon_or_nil_ty(ty0)
    eff_tp = xar_eff_tpset(tpset, stbl)
    box_set = (None if (stbl is None) else stbl.get("__cpp_box_types"))
    if symbolp(ty):
        isb, nm = xar_strip_bang(string_downcase(str(ty)))
        raw_sym = (al_sub(str(ty), 1, al_len(str(ty))) if al_truthy(isb) else str(ty))
        if ((not (eff_tp is None)) and (nm in eff_tp)):
            hit = eff_tp.get(nm)
            if stringp(hit):
                return hit
            else:
                return xar_cpp_pascal_ident(nm, kw)
        elif (al_equal(nm, "i64") or al_equal(nm, "int") or al_equal(nm, "fixnum")):
            return "int64_t"
        elif al_equal(nm, "i32"):
            return "int32_t"
        elif al_equal(nm, "u32"):
            return "uint32_t"
        elif al_equal(nm, "u64"):
            return "uint64_t"
        elif al_equal(nm, "u8"):
            return "uint8_t"
        elif al_truthy(xar_str_eq2(nm, "f64", "float")):
            return "double"
        elif al_equal(nm, "f32"):
            return "float"
        elif al_truthy(xar_str_eq2(nm, "bool", "boolean")):
            return "bool"
        elif (al_equal(nm, "str") or al_equal(nm, "string") or al_equal(nm, "slice")):
            return "std::string"
        elif al_truthy(xar_str_eq2(nm, "sym", "symbol")):
            return "AlSym"
        elif al_equal(nm, "f64-vec"):
            return "std::vector<double>"
        elif al_equal(nm, "i64-vec"):
            return "std::vector<int64_t>"
        elif al_equal(nm, "f32-vec"):
            return "std::vector<float>"
        elif al_equal(nm, "i32-vec"):
            return "std::vector<int32_t>"
        elif al_equal(nm, "u8-vec"):
            return "std::vector<uint8_t>"
        elif al_equal(nm, "pid"):
            return "AlPid<>"
        elif (al_equal(nm, "any") or al_equal(nm, "val") or al_equal(nm, "t")):
            return "AlVal"
        elif (al_equal(nm, "list") or al_equal(nm, "vec") or al_equal(nm, "vector") or al_equal(nm, "pvec")):
            return "std::vector<AlVal>"
        elif al_equal(nm, "map"):
            return "AlMap"
        elif al_equal(nm, "pair"):
            return "AlPair"
        elif al_equal(nm, "tuple"):
            return "std::vector<AlVal>"
        elif al_equal(nm, "future"):
            return "AlVal"
        else:
            res = xar_cpp_lookup_pascal(raw_sym, env, stbl, kw)
            if ((not (box_set is None)) and (nm in box_set)):
                return ("AlBox<" + res + ">")
            else:
                return res
    elif (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = xar_strip_eff_type_args(tail(ty), hn, stbl, xar_env_to_mod_ctx(env))
        stbl_nobox = (stbl if (box_set is None) else map_put(stbl, "__cpp_box_types", None))
        if al_equal(hn, "?"):
            inner = (xar_cpp_render_type_tp(head(args), kw, env, stbl, tpset) if pairp(args) else "AlVal")
            return ("std::optional<" + inner + ">")
        elif al_equal(hn, "tuple"):
            ts = xar_cpp_render_type_list(args, kw, env, stbl, tpset, None)
            if (ts is None):
                return "std::vector<AlVal>"
            else:
                return ("std::tuple<" + string_join(ts, ", ") + ">")
        elif al_equal(hn, "future"):
            return "AlVal"
        elif (al_equal(hn, "list") or al_equal(hn, "vec") or al_equal(hn, "pvec")):
            elem = (xar_cpp_render_type_tp(head(args), kw, env, stbl_nobox, tpset) if pairp(args) else "AlVal")
            vlen = (-1 if al_equal(hn, "list") else xar_vec_tail_len(args))
            if (vlen < 0):
                return ("std::vector<" + elem + ">")
            else:
                return ("std::vector<" + elem + ">" + xar_len_cmt(vlen))
        elif al_truthy(xar_prim_vec_head_p(hn)):
            vlen = xar_prim_vec_len(args)
            if (vlen < 0):
                return xar_cpp_render_type_tp(head(ty), kw, env, stbl, tpset)
            else:
                return ("std::vector<" + xar_cpp_prim_vec_elem(hn) + ">" + xar_len_cmt(vlen))
        elif al_equal(hn, "map"):
            kt = (xar_cpp_render_type_tp(head(args), kw, env, stbl_nobox, tpset) if pairp(args) else "AlVal")
            vt = (
                xar_cpp_render_type_tp(head(tail(args)), kw, env, stbl_nobox, tpset)
                if (pairp(args) and pairp(tail(args)))
                else "AlVal"
            )
            return ("std::unordered_map<" + kt + ", " + vt + ">")
        elif al_equal(hn, "pair"):
            at = (xar_cpp_render_type_tp(head(args), kw, env, stbl, tpset) if pairp(args) else "AlVal")
            bt = (
                xar_cpp_render_type_tp(head(tail(args)), kw, env, stbl, tpset)
                if (pairp(args) and pairp(tail(args)))
                else "AlVal"
            )
            return ("std::pair<" + at + ", " + bt + ">")
        elif al_equal(hn, "values"):
            ts = xar_cpp_render_type_list(args, kw, env, stbl, tpset, None)
            if (ts is None):
                return "AlVal"
            elif (tail(ts) is None):
                return head(ts)
            else:
                return ("std::tuple<" + string_join(ts, ", ") + ">")
        elif al_truthy(xar_str_eq2(hn, "fn", "function")):
            ps = (
                xar_cpp_render_type_list(head(args), kw, env, stbl_nobox, tpset, None)
                if (pairp(args) and al_truthy(xar_proper_list_p(head(args))))
                else None
            )
            rt = (
                xar_cpp_render_ret_type_tp(head(tail(args)), kw, env, stbl_nobox, tpset)
                if (pairp(args) and pairp(tail(args)))
                else "AlVal"
            )
            return ("std::function<" + rt + "(" + string_join(ps, ", ") + ")>")
        elif al_equal(hn, "struct"):
            if (pairp(args) and (tail(args) is None)):
                return xar_cpp_render_type_tp(head(args), kw, env, stbl, tpset)
            else:
                return "AlVal"
        elif al_equal(hn, "or"):
            ts = xar_dedup_strs(
                xar_strip_blk_cmts_list(
                    xar_cpp_render_type_list(xar_flatten_or_args(args), kw, env, stbl, tpset, None),
                    None
                )
            )
            if (ts is None):
                return "AlVal"
            elif (tail(ts) is None):
                return head(ts)
            else:
                return ("AlVal /* " + string_join(ts, " | ") + " */")
        elif al_equal(hn, "pid"):
            if pairp(args):
                return ("AlPid<" + xar_cpp_render_type_tp(head(args), kw, env, stbl, tpset) + ">")
            else:
                return "AlPid<>"
        else:
            cname = xar_cpp_lookup_pascal(str(head(ty)), env, stbl, kw)
            ts = xar_cpp_render_type_list(args, kw, env, stbl_nobox, eff_tp, None)
            res = (cname if (ts is None) else (cname + "<" + string_join(ts, ", ") + ">"))
            if ((not (box_set is None)) and (hn in box_set)):
                return ("AlBox<" + res + ">")
            else:
                return res
    else:
        return "AlVal"

# Translate an Alien type expression into C++20 syntax without active generic type parameters.
def xar_cpp_render_type(ty, kw, env, stbl):
    return xar_cpp_render_type_tp(ty, kw, env, stbl, None)

# Format a C++20 function return type, mapping `(values ...)` annotations to `std::tuple<...>`.
def xar_cpp_render_ret_type_tp(ty, kw, env, stbl, tpset):
    return xar_cpp_render_type_tp(ty, kw, env, stbl, tpset)

# Format a C++20 function return type without active generic type parameters.
def xar_cpp_render_ret_type(ty, kw, env, stbl):
    return xar_cpp_render_ret_type_tp(ty, kw, env, stbl, None)

# Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2.
def xar_cpp_multi_ret_ty_p(ty):
    return (
        pairp(ty) and
        (
            symbolp(head(ty)) and
            (
                al_equal(string_downcase(str(head(ty))), "values") and
                al_bool((xar_proper_list_len(tail(ty)) >= 2))
            )
        )
    )

# Build a concrete `std::tuple<AlVal, ...>` return type of arity `n` so inferred multi-return functions never emit deduced `auto` prototypes.
def xar_cpp_tuple_alval_loop(n, acc):
    if (n <= 0):
        return ("std::tuple<" + string_join(acc, ", ") + ">")
    else:
        return xar_cpp_tuple_alval_loop(al_wrap((n - 1)), cons("AlVal", acc))

# C++ name of a trait concept, honoring the declaration's own casing.
def xar_cpp_trait_name(traw: str, stbl, kw) -> str:
    return xar_pascal_ident(al_map_get_or(stbl, ("__trait_pascal_" + string_downcase(traw)), traw), kw)

# Per-method parameter name of a concept requirement (`m2_y`), so two methods declaring the same
# parameter name with different types never collapse into one unsatisfiable requirement.
def xar_cpp_concept_pname(mraw: str, pname: str, kw) -> str:
    return xar_cpp_sanitize_ident((string_downcase(mraw) + "-" + pname), kw)

# Collect the `Type name` parameters one trait method contributes to a concept's `requires` clause.
def xar_cpp_concept_params_one(params, mraw: str, env, stbl, kw, tpset, acc):
    if (not pairp(params)):
        return acc
    else:
        psym, has_ty, ty = xar_split_typed_item(head(params))
        return xar_cpp_concept_params_one(tail(params), mraw, env, stbl, kw, tpset, cons(
            ((xar_cpp_render_type_tp(ty, kw, env, stbl, tpset) if al_truthy(has_ty) else "AlVal") + " " + xar_cpp_concept_pname(mraw, str(psym), kw)),
            acc
        ))

# Walk every trait method, gathering the `requires` parameter list of the generated concept.
def xar_cpp_concept_params(ms, env, stbl, kw, tpset, seen, acc):
    if (ms is None):
        return string_join(reverse(acc), ", ")
    else:
        mraw, params, _hr, _rt = xar_trait_method_parts(head(ms))
        return xar_cpp_concept_params(tail(ms), env, stbl, kw, tpset, seen, xar_cpp_concept_params_one(params, mraw, env, stbl, kw, tpset, acc))

# Alien name a C++ impl method is rendered under: its own name, which the overload set keys on, or
# a trait-qualified name when an ordinary top-level function already owns that name.
def xar_cpp_method_raw(tlow: str, mraw: str, stbl) -> str:
    mlow = string_downcase(mraw)
    if al_truthy(xar_trait_owns_method_p(tlow, mlow, stbl)):
        return mraw
    else:
        return (tlow + "-" + mlow)

# Render one C++20 impl member's comment-stripped parameter-type list so overloads whose C++ types
# collapse (zero-arg methods or different-length `std::vector<T>` impls) can be detected.
def xar_cpp_member_ptys_loop(params, kw, env, stbl, acc: XarStrlist) -> str:
    if (not pairp(params)):
        return string_join(reverse(acc), ",")
    else:
        _ps, has_ty, ty = xar_split_typed_item(head(params))
        ts = (xar_strip_blk_cmts(xar_cpp_render_type(ty, kw, env, stbl)) if al_truthy(has_ty) else "auto")
        return xar_cpp_member_ptys_loop(tail(params), kw, env, stbl, cons(ts, acc))

# Canonical C++ overload signature key of an impl member (`name(T1,T2)` with `/* len=N */` stripped).
def xar_cpp_member_sig_key(d, tlow: str, env, stbl) -> str:
    base = xar_cpp_method_raw(tlow, xar_impl_member_name(d), stbl)
    kw = xar_env_kw(env)
    params, _hr, _rt = xar_def_sig_parts(d)
    return (string_downcase(base) + "(" + xar_cpp_member_ptys_loop(params, kw, env, stbl, None) + ")")

# Check whether any member of one impl shares the given C++ overload signature key.
def xar_cpp_impl_has_sig_p(ds, sig: str, tlow: str, env, stbl) -> bool:
    if (ds is None):
        return None
    elif al_equal(xar_cpp_member_sig_key(head(ds), tlow, env, stbl), sig):
        return True
    else:
        return xar_cpp_impl_has_sig_p(tail(ds), sig, tlow, env, stbl)

# True when an earlier impl of trait `tlow` (before `target`) already defines an overload with the
# same C++ parameter signature `sig`.
def xar_cpp_earlier_has_sig_p(impls, target, sig: str, tlow: str, env, stbl) -> bool:
    if (impls is None):
        return None
    elif al_equal(head(impls), target):
        return None
    elif al_truthy(xar_cpp_impl_has_sig_p(xar_impl_members(head(impls)), sig, tlow, env, stbl)):
        return True
    else:
        return xar_cpp_earlier_has_sig_p(tail(impls), target, sig, tlow, env, stbl)

# Test whether a C++20 parameter-type list contains at least one plain `bool` parameter.
def xar_cpp_has_bool_pty_p(ptypes) -> bool:
    if (not pairp(ptypes)):
        return None
    elif al_equal(xar_strip_blk_cmts(head(ptypes)), "bool"):
        return True
    else:
        return xar_cpp_has_bool_pty_p(tail(ptypes))

# True when a `bool` impl member should render its body under a per-impl helper and expose a
# C++20 `std::same_as<bool> || std::same_as<std::nullptr_t>` forwarding template on the trait
# method name, so string literals (`const char*`) bind to `std::string` instead of `bool` and
# `nullptr` (`nil`) binds to `bool` instead of `std::string(nullptr)`.
def xar_cpp_bool_wrap_p(f, d, tlow: str, env, stbl) -> bool:
    _traw, ty = xar_impl_hdr(f)
    if (not al_equal(xar_ty_head_label(ty), "bool")):
        return None
    else:
        sig = xar_cpp_member_sig_key(d, tlow, env, stbl)
        collides = xar_cpp_earlier_has_sig_p(xar_trait_impls(tlow, stbl), f, sig, tlow, env, stbl)
        if al_truthy(collides):
            return None
        else:
            params = head(tail(tail(d)))
            if (not ((params is None) or pairp(params))):
                return None
            else:
                _pns, ptypes, has_rest, _pr, _up, _e1 = xar_cpp_bind_params(params, None, env, stbl)
                return (xar_cpp_has_bool_pty_p(ptypes) if (not al_truthy(has_rest)) else None)

# Assemble template parameters, `requires` clauses, wrapper parameters, and forwarding arguments
# for a C++20 constrained `bool` trait overload.
def xar_cpp_bool_wrap_parts(pnames, ptypes, idx: int, acc_tp, acc_req, acc_p, acc_arg):
    if ((not pairp(pnames)) or (not pairp(ptypes))):
        return (reverse(acc_tp), reverse(acc_req), reverse(acc_p), reverse(acc_arg))
    else:
        pn = head(pnames)
        pt = head(ptypes)
        is_bool = al_equal(xar_strip_blk_cmts(pt), "bool")
        if al_truthy(is_bool):
            tv = ("XarB" + str(idx))
            return xar_cpp_bool_wrap_parts(tail(pnames), tail(ptypes), al_wrap((idx + 1)), cons(("typename " + tv), acc_tp), cons(
                ("(std::same_as<std::decay_t<" + tv + ">, bool> || std::same_as<std::decay_t<" + tv + ">, std::nullptr_t>)"),
                acc_req
            ), cons((tv + " " + pn), acc_p), cons(("static_cast<bool>(" + pn + ")"), acc_arg))
        else:
            return xar_cpp_bool_wrap_parts(tail(pnames), tail(ptypes), al_wrap((idx + 1)), acc_tp, acc_req, cons((pt + " " + pn), acc_p), cons(("std::move(" + pn + ")"), acc_arg))

# Emit the constrained inline forwarding template overload of one `bool` impl member so `const char*`
# never beats `std::string` via pointer-to-bool conversion and `nullptr` dispatches to `bool`.
def xar_cpp_bool_wrap_decl(f, d, tlow: str, env, stbl) -> str:
    traw, ty = xar_impl_hdr(f)
    kw = xar_env_kw(env)
    cm = xar_env_curmod(env)
    mraw = xar_impl_member_name(d)
    ov_name = xar_cpp_fn_name_for(xar_cpp_method_raw(tlow, mraw, stbl), cm, kw)
    helper_name = xar_cpp_fn_name_for((xar_impl_base_raw(traw, ty) + "-" + string_downcase(mraw)), cm, kw)
    params = head(tail(tail(d)))
    rest = tail(tail(tail(d)))
    mod_ctx = xar_env_to_mod_ctx(env)
    has_ret, raw_ret, _hc, _cs, _rq, _en, _dc, body = xar_split_defun_parts_ev(rest, None)
    ret_ty_expr, _hrp, _rpred = (
    xar_split_ret_refinement_tp(raw_ret, stbl, None, mod_ctx)
    if al_truthy(has_ret)
    else (None, None, None)
)
    pnames, ptypes, _has_rest, _pr, _up, env1 = xar_cpp_bind_params(params, None, env, stbl)
    inferred_mv = (0 if al_truthy(has_ret) else xar_cpp_body_values_arity(body))
    ret_ann = (xar_cpp_render_ret_type_tp(ret_ty_expr, kw, env1, stbl, None) if al_truthy(has_ret) else (xar_cpp_tuple_alval_loop(inferred_mv, None) if (inferred_mv >= 2) else "AlVal"))
    tps, reqs, wps, wargs = xar_cpp_bool_wrap_parts(pnames, ptypes, 0, None, None, None, None)
    return ("template <" + string_join(tps, ", ") + ">\n" + "requires (" + string_join(reqs, " && ") + ")\n" + "[[nodiscard]] inline " + ret_ann + " " + ov_name + "(" + string_join(wps, ", ") + ") {\n" + "  return " + helper_name + "(" + string_join(wargs, ", ") + ");\n" + "}\n")

# Rename one C++20 impl member when its trait does not own the bare method name, when an earlier
# impl already claims the exact same C++ overload signature, or when a `bool` impl member is
# fronted by a constrained forwarding template.
def xar_cpp_impl_member_for(f, d, tlow: str, env, stbl):
    mraw = xar_impl_member_name(d)
    sig = xar_cpp_member_sig_key(d, tlow, env, stbl)
    collides = xar_cpp_earlier_has_sig_p(xar_trait_impls(tlow, stbl), f, sig, tlow, env, stbl)
    if (al_truthy(collides) or al_truthy(xar_cpp_bool_wrap_p(f, d, tlow, env, stbl))):
        traw, ty = xar_impl_hdr(f)
        return xar_impl_member_rename(xar_impl_base_raw(traw, ty), d)
    elif al_truthy(xar_trait_owns_method_p(tlow, string_downcase(mraw), stbl)):
        return d
    else:
        return cons(head(d), cons(string_to_symbol(xar_cpp_method_raw(tlow, mraw, stbl)), tail(tail(d))))

# Rename every member of an impl that needs a trait-qualified or collision-disambiguated C++ name.
def xar_cpp_impl_members_named(f, tlow: str, env, stbl):
    return xar_map_list(xar_impl_members(f), (lambda d: xar_cpp_impl_member_for(f, d, tlow, env, stbl)))

# Emit one `{ m(x, y) } -> std::convertible_to<R>;` requirement per trait method.
def xar_cpp_concept_reqs(ms, tlow: str, env, stbl, kw, tpset, acc: XarStrlist) -> str:
    if (ms is None):
        return bytes_concat(reverse(acc))
    else:
        mraw, params, has_ret, ret = xar_trait_method_parts(head(ms))
        call = (xar_cpp_fn_name_for(xar_cpp_method_raw(tlow, mraw, stbl), xar_env_curmod(env), kw) + "(" + xar_cpp_concept_args(params, mraw, kw, None) + ")")
        return xar_cpp_concept_reqs(tail(ms), tlow, env, stbl, kw, tpset, cons(
            (
                ("  { " + call + " } -> std::convertible_to<" + xar_cpp_render_ret_type_tp(ret, kw, env, stbl, tpset) + ">;\n")
                if al_truthy(has_ret)
                else ("  { " + call + " };\n")
            ),
            acc
        ))

# Argument names of one trait method, as the concept's requirement spells them.
def xar_cpp_concept_args(params, mraw: str, kw, acc: XarStrlist) -> str:
    if (not pairp(params)):
        return string_join(reverse(acc), ", ")
    else:
        psym, _ht, _ty = xar_split_typed_item(head(params))
        return xar_cpp_concept_args(tail(params), mraw, kw, cons(xar_cpp_concept_pname(mraw, str(psym), kw), acc))

# Emit prototypes (and constrained `bool` forwarding templates) for every member of one impl.
def xar_cpp_impl_protos_for(f, ds, tlow: str, env, stbl, acc: XarStrlist) -> str:
    if (ds is None):
        return bytes_concat(reverse(acc))
    else:
        d = head(ds)
        named = xar_cpp_impl_member_for(f, d, tlow, env, stbl)
        proto = xar_cpp_render_defun_proto(named, "pub", env, stbl)
        wrap = (
            xar_cpp_bool_wrap_decl(f, d, tlow, env, stbl)
            if al_truthy(xar_cpp_bool_wrap_p(f, d, tlow, env, stbl))
            else ""
        )
        return xar_cpp_impl_protos_for(f, tail(ds), tlow, env, stbl, cons((proto + wrap), acc))

# Emit constrained `bool` forwarding templates for an orphan impl whose trait was not declared here.
def xar_cpp_impl_bool_wraps(f, ds, tlow: str, env, stbl, acc: XarStrlist) -> str:
    if (ds is None):
        return bytes_concat(reverse(acc))
    else:
        d = head(ds)
        wrap = (
            (xar_cpp_bool_wrap_decl(f, d, tlow, env, stbl) + "\n")
            if al_truthy(xar_cpp_bool_wrap_p(f, d, tlow, env, stbl))
            else ""
        )
        return xar_cpp_impl_bool_wraps(f, tail(ds), tlow, env, stbl, (acc if al_num_eq(al_len(wrap), 0) else cons(wrap, acc)))

# Hoist the prototypes of every impl method of a trait above its concept, so unqualified lookup in
# the concept and in later constrained templates finds the whole overload set.
def xar_cpp_trait_impl_protos(impls, tlow: str, env, stbl, acc: XarStrlist) -> str:
    if (impls is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_cpp_trait_impl_protos(tail(impls), tlow, env, stbl, cons(
            xar_cpp_impl_protos_for(head(impls), xar_impl_members(head(impls)), tlow, env, stbl, None),
            acc
        ))

# Prototypes of one impl's members.
def xar_cpp_impl_protos(ds, env, stbl, acc: XarStrlist) -> str:
    if (ds is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_cpp_impl_protos(tail(ds), env, stbl, cons(xar_cpp_render_defun_proto(head(ds), "pub", env, stbl), acc))

# Render a Wave-T9C trait as a C++20 concept: the impls provide plain overloads, so the concept
# states exactly the call expressions a conforming type must support.
def xar_cpp_render_trait_env(f, env, stbl):
    traw, tyvar = xar_trait_hdr(f)
    kw = xar_env_kw(env)
    tlow = string_downcase(traw)
    cname = xar_cpp_trait_name(traw, stbl, kw)
    tvlow = ("a" if al_equal(tyvar, "") else tyvar)
    tv = xar_pascal_ident(tvlow, kw)
    tpset = map_put({}, tvlow, tv)
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    ms = xar_trait_methods(f)
    protos = xar_cpp_trait_impl_protos(xar_trait_impls(tlow, stbl), tlow, env, stbl, None)
    ps = xar_cpp_concept_params(ms, env, stbl_tp, kw, tpset, {}, None)
    reqs = xar_cpp_concept_reqs(ms, tlow, env, stbl_tp, kw, tpset, None)
    return (("" if al_num_eq(al_len(protos), 0) else (protos + "\n")) + "// " + xar_cpp_sanitize_comment(xar_trait_note(cname), None) + "\n" + "template <typename " + tv + ">\n" + (
        ("concept " + cname + " = true;\n\n")
        if al_num_eq(al_len(reqs), 0)
        else ("concept " + cname + " = requires" + ("" if al_num_eq(al_len(ps), 0) else ("(" + ps + ")")) + " {\n" + reqs + "};\n\n")
    ))

# Render a Wave-T9C impl in C++20: each member becomes a plain overload of the trait method, which
# is exactly the zero-overhead static dispatch the concept checks for.
def xar_cpp_render_impl_env(f, env, stbl):
    traw, ty = xar_impl_hdr(f)
    kw = xar_env_kw(env)
    tlow = string_downcase(traw)
    cname = xar_cpp_trait_name(traw, stbl, kw)
    wraps = (
        xar_cpp_impl_bool_wraps(f, xar_impl_members(f), tlow, env, stbl, None)
        if (xar_trait_form_of(tlow, stbl) is None)
        else ""
    )
    return ("// " + xar_cpp_sanitize_comment(("Alien impl (" + cname + " " + xar_ty_expr_label(ty) + ")"), None) + "\n" + xar_cpp_render_impl_defs(xar_cpp_impl_members_named(f, tlow, env, stbl), env, stbl, None) + wraps)

# Render the member definitions of a C++20 impl as overloads of the trait method name.
def xar_cpp_render_impl_defs(ds, env, stbl, acc: XarStrlist) -> str:
    if (ds is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_cpp_render_impl_defs(tail(ds), env, stbl, cons(xar_cpp_render_defun_env(head(ds), "pub", env, stbl), acc))

# Format C++20 template header `template <typename A, typename B>\n` (or with `= AlVal` defaults on class/alias templates).
def xar_cpp_fmt_tparams_decl_opts(tvars, with_defaults, acc):
    if (tvars is None):
        if (acc is None):
            return ""
        else:
            return ("template <" + string_join(reverse(acc), ", ") + ">\n")
    else:
        entry = (
            ("typename " + head(tvars) + " = AlVal")
            if al_truthy(with_defaults)
            else ("typename " + head(tvars))
        )
        return xar_cpp_fmt_tparams_decl_opts(tail(tvars), with_defaults, cons(entry, acc))

# Format C++20 template header `template <typename A, typename B>\n` without default template arguments.
def xar_cpp_fmt_tparams_decl(tvars, acc):
    return xar_cpp_fmt_tparams_decl_opts(tvars, None, acc)

# Format one constrained C++20 template parameter: the terse `Ord A` form for a single constraint,
# plain `typename A` when several constraints move to the trailing `requires` clause.
def xar_cpp_tparam_entry(tv, cs, stbl, kw, with_defaults, multi) -> str:
    head_2 = (
        ("typename " + tv)
        if (al_truthy(multi) or (cs is None))
        else (xar_cpp_trait_name(head(cs), stbl, kw) + " " + tv)
    )
    if al_truthy(with_defaults):
        return (head_2 + " = AlVal")
    else:
        return head_2

# Build the trailing `requires (Ord<A> && Eq<A>)` clause for parameters carrying several constraints.
def xar_cpp_requires_terms(tvars, bounds, stbl, kw, acc: XarStrlist) -> XarStrlist:
    if (tvars is None):
        return reverse(acc)
    else:
        cs = (None if (bounds is None) else head(bounds))
        return xar_cpp_requires_terms(tail(tvars), (None if (bounds is None) else tail(bounds)), stbl, kw, xar_rev_append(
            xar_map_list(cs, (lambda c: (xar_cpp_trait_name(c, stbl, kw) + "<" + head(tvars) + ">"))),
            acc
        ))

# Format the C++20 template header of a Wave-T9C constrained declaration, keeping declaration and
# definition textually identical so the two agree on their constraints.
def xar_cpp_tparams_decl_b(tvars, bounds, stbl, kw, with_defaults, acc: XarStrlist) -> str:
    multi = xar_multi_bound_p(bounds)
    if (tvars is None):
        return ""
    else:
        return ("template <" + string_join(xar_cpp_tparam_entries(tvars, bounds, stbl, kw, with_defaults, multi, None), ", ") + ">\n" + (
            ("requires (" + string_join(xar_cpp_requires_terms(tvars, bounds, stbl, kw, None), " && ") + ")\n")
            if al_truthy(multi)
            else ""
        ))

# Format every constrained template parameter of a declaration in order.
def xar_cpp_tparam_entries(tvars, bounds, stbl, kw, with_defaults, multi, acc: XarStrlist) -> XarStrlist:
    if (tvars is None):
        return reverse(acc)
    else:
        return xar_cpp_tparam_entries(tail(tvars), (None if (bounds is None) else tail(bounds)), stbl, kw, with_defaults, multi, cons(
            xar_cpp_tparam_entry(head(tvars), (None if (bounds is None) else head(bounds)), stbl, kw, with_defaults, multi),
            acc
        ))

# Format C++20 template argument list `<A, B>` when type params are non-empty.
def xar_cpp_fmt_tparams_use(tvars):
    if (tvars is None):
        return ""
    else:
        return ("<" + string_join(tvars, ", ") + ">")

# Follow prescanned C++20 `type` alias expansions up to 8 hops so `OptScore`/`StrList`/`ScoreCard` resolve to `std::optional`/`std::vector`/`std::tuple`.
def xar_cpp_resolve_alias_loop(ty, cm, aliases, depth):
    if ((not stringp(ty)) or (aliases is None) or (depth <= 0)):
        return ty
    else:
        q = (None if (cm is None) else aliases.get((cm + "::" + ty)))
        hit = (q if stringp(q) else aliases.get(ty))
        if (stringp(hit) and (not al_equal(hit, ty))):
            return xar_cpp_resolve_alias_loop(hit, cm, aliases, al_wrap((depth - 1)))
        else:
            return ty

# Resolve a rendered C++20 type string through any prescanned `type` aliases in scope.
def xar_cpp_resolve_alias(ty, env, stbl):
    if ((not stringp(ty)) or (stbl is None)):
        return ty
    else:
        aliases = stbl.get("__cpp_aliases")
        cm = (None if (env is None) else xar_env_curmod(env))
        if (aliases is None):
            return ty
        else:
            return xar_cpp_resolve_alias_loop(ty, cm, aliases, 8)

# Split top-level comma-separated template arguments inside `<...>` respecting nested angle brackets.
def xar_cpp_split_targs_loop(s, i, n, start, depth, acc):
    if (i >= n):
        part = xar_cpp_trim_spaces(al_sub(s, start, n))
        return reverse((cons(part, acc) if (al_len(part) > 0) else acc))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 60):
            return xar_cpp_split_targs_loop(s, al_wrap((i + 1)), n, start, al_wrap((depth + 1)), acc)
        elif al_num_eq(c, 62):
            return xar_cpp_split_targs_loop(s, al_wrap((i + 1)), n, start, (al_wrap((depth - 1)) if (depth > 0) else 0), acc)
        elif (al_num_eq(c, 44) and al_num_eq(depth, 0)):
            part = xar_cpp_trim_spaces(al_sub(s, start, i))
            return xar_cpp_split_targs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), 0, cons(part, acc))
        else:
            return xar_cpp_split_targs_loop(s, al_wrap((i + 1)), n, start, depth, acc)

# Strip leading and trailing ASCII spaces from a template argument slice.
def xar_cpp_trim_spaces_l(s, i, n):
    if ((i < n) and al_num_eq(al_at(s, i), 32)):
        return xar_cpp_trim_spaces_l(s, al_wrap((i + 1)), n)
    else:
        return i

# Strip trailing ASCII spaces from a template argument slice.
def xar_cpp_trim_spaces_r(s, i, lo):
    if ((i > lo) and al_num_eq(al_at(s, al_wrap((i - 1))), 32)):
        return xar_cpp_trim_spaces_r(s, al_wrap((i - 1)), lo)
    else:
        return i

# Trim ASCII spaces around a C++20 type argument string.
def xar_cpp_trim_spaces(s):
    n = al_len(s)
    lo = xar_cpp_trim_spaces_l(s, 0, n)
    hi = xar_cpp_trim_spaces_r(s, n, lo)
    if (al_num_eq(lo, 0) and al_num_eq(hi, n)):
        return s
    else:
        return al_sub(s, lo, hi)

# Extract the list of top-level template argument strings from `"<T1, T2>"`.
def xar_cpp_split_targs(targs_str):
    n = al_len(targs_str)
    if ((n >= 2) and
        al_num_eq(al_at(targs_str, 0), 60) and
        al_num_eq(al_at(targs_str, al_wrap((n - 1))), 62)):
        return xar_cpp_split_targs_loop(targs_str, 1, al_wrap((n - 1)), 1, 0, None)
    else:
        return None

# Extract element type strings from a `std::tuple<T1, T2, ...>` string, or `nil` if not a tuple.
def xar_cpp_tuple_elem_tys(ty_res):
    if (stringp(ty_res) and
        (al_len(ty_res) > 12) and
        al_truthy(string_eq_at(ty_res, 0, "std::tuple<"))):
        return xar_cpp_split_targs(al_sub(ty_res, 10, al_len(ty_res)))
    else:
        return None

# Return true when `stbl` indicates we are currently emitting inside a function or lambda body (so local captures are legal).
def xar_cpp_in_fn_p(stbl):
    return (al_bool((not (stbl is None))) and al_bool((not (stbl.get("__cpp_in_fn") is None))))

# Return `"[&]"` inside a function/lambda body and `"[]"` at namespace scope (C++20 forbids capture-defaults on non-local lambdas).
def xar_cpp_cap_ref(stbl):
    if al_truthy(xar_cpp_in_fn_p(stbl)):
        return "[&]"
    else:
        return "[]"

# Return `"[=]"` inside a function/lambda body and `"[]"` at namespace scope for escaping closures and futures.
def xar_cpp_cap_val(stbl):
    if al_truthy(xar_cpp_in_fn_p(stbl)):
        return "[=]"
    else:
        return "[]"

# Return `stbl` marked with `__cpp_in_fn = t` for rendering inside a function or lambda body.
def xar_cpp_stbl_in_fn(stbl):
    return map_put(({} if (stbl is None) else stbl), "__cpp_in_fn", True)

# Test whether raw symbol string `s` is a self-evaluating Alien keyword symbol (`:code`, `:ok`, etc.).
def xar_cpp_keyword_sym_p(s):
    return (stringp(s) and (al_bool((al_len(s) >= 2)) and al_bool(al_num_eq(al_at(s, 0), 58))))

# Render an integer literal for C++20 as exact `int64_t{...}` (never 32-bit `int`), wrapping values outside 64-bit range in `al_big_int("...")`.
def xar_cpp_int_lit(q):
    if ((q > 9223372036854775807) or (q < -9223372036854775808)):
        return ("al_big_int(\"" + str(q) + "\")")
    elif al_num_eq(q, -9223372036854775808):
        return "int64_t{-9223372036854775807LL-1}"
    elif ((q > 2147483647) or (q < -2147483648)):
        return ("int64_t{" + str(q) + "LL}")
    else:
        return ("int64_t{" + str(q) + "}")

# Render an f64 literal for C++20, mapping NaN and +/-Inf to `al_nan()` and `al_inf(...)`.
def xar_cpp_f64_lit(x):
    t0 = str(x)
    if (not al_num_eq(x, x)):
        return "al_nan()"
    elif al_equal(t0, "inf"):
        return "al_inf(1.0)"
    elif al_equal(t0, "-inf"):
        return "al_inf(-1.0)"
    else:
        return t0

# Fold reversed element expressions into nested `al_cons(...)` calls to preserve dotted list tails in C++20.
def xar_cpp_fold_cons(ritems, tail_str):
    if (ritems is None):
        return tail_str
    else:
        return xar_cpp_fold_cons(tail(ritems), ("al_cons(" + head(ritems) + ", " + tail_str + ")"))

# Render a quoted list as a readable C++20 `sexp(...)` AST builder expression, or `al_cons` for dotted tails.
def xar_cpp_render_quote_list(xs, acc):
    if (xs is None):
        return xar_fmt_delim("sexp(", ")", reverse(acc), "  ", None, 88)
    elif (pairp(xs) and (not (symbolp(head(xs)) and al_eq(head(xs), sym("__xa_vec_lit"))))):
        return xar_cpp_render_quote_list(tail(xs), cons(xar_cpp_render_quote(head(xs)), acc))
    else:
        return xar_cpp_fold_cons(acc, xar_cpp_render_quote(xs))

# Render quoted Alien data into clean C++20 literals (`nullptr`, `true`, `al_sym`, `sexp(...)`, or `al_cons`).
def xar_cpp_render_quote(q):
    if (q is None):
        return "nullptr"
    elif al_eq(q, True):
        return "true"
    elif numberp(q):
        return xar_cpp_int_lit(q)
    elif f64p(q):
        return xar_cpp_f64_lit(q)
    elif stringp(q):
        return xar_cpp_escape_str(q)
    elif symbolp(q):
        return ("al_sym(" + xar_cpp_escape_str(str(q)) + ")")
    elif vecp(q):
        return xar_cpp_render_quote_list(xar_vec_to_list(q), None)
    elif pairp(q):
        if (symbolp(head(q)) and al_eq(head(q), sym("__xa_vec_lit"))):
            return xar_cpp_render_quote_list(tail(q), None)
        else:
            return xar_cpp_render_quote_list(q, None)
    else:
        return xar_cpp_escape_str(format_sexp(q))

# Render a quasiquoted list via `sexp(...)` or `al_cons` chains while threading quasiquote nesting depth.
def xar_cpp_render_qq_list(xs, env, stbl, depth, acc):
    if (xs is None):
        return xar_fmt_delim("sexp(", ")", reverse(acc), "  ", None, 88)
    elif pairp(xs):
        return xar_cpp_render_qq_list(tail(xs), env, stbl, depth, cons(xar_cpp_render_qq(head(xs), env, stbl, depth), acc))
    else:
        return xar_cpp_fold_cons(acc, xar_cpp_render_qq(xs, env, stbl, depth))

# Render a quasiquoted template into C++20 expressions while tracking nesting depth.
def xar_cpp_render_qq(q, env, stbl, depth):
    if (q is None):
        return "nullptr"
    elif al_eq(q, True):
        return "true"
    elif numberp(q):
        return xar_cpp_int_lit(q)
    elif f64p(q):
        return xar_cpp_f64_lit(q)
    elif stringp(q):
        return xar_cpp_escape_str(q)
    elif symbolp(q):
        return ("al_sym(" + xar_cpp_escape_str(str(q)) + ")")
    elif vecp(q):
        return xar_cpp_render_qq_list(xar_vec_to_list(q), env, stbl, depth, None)
    elif pairp(q):
        if (symbolp(head(q)) and al_eq(head(q), sym("unquote")) and pairp(tail(q))):
            if al_num_eq(depth, 1):
                return ("al_unquote(" + xar_cpp_render_expr(head(tail(q)), env, stbl) + ")")
            else:
                return ("sexp(al_sym(\"unquote\"), " + xar_cpp_render_qq(head(tail(q)), env, stbl, al_wrap((depth - 1))) + ")")
        elif (symbolp(head(q)) and al_eq(head(q), sym("unquote-splicing")) and pairp(tail(q))):
            if al_num_eq(depth, 1):
                return ("al_unquote_splice(" + xar_cpp_render_expr(head(tail(q)), env, stbl) + ")")
            else:
                return ("sexp(al_sym(\"unquote-splicing\"), " + xar_cpp_render_qq(head(tail(q)), env, stbl, al_wrap((depth - 1))) + ")")
        elif (symbolp(head(q)) and al_eq(head(q), sym("quasiquote")) and pairp(tail(q))):
            return ("sexp(al_sym(\"quasiquote\"), " + xar_cpp_render_qq(head(tail(q)), env, stbl, al_wrap((depth + 1))) + ")")
        elif (symbolp(head(q)) and al_eq(head(q), sym("__xa_vec_lit"))):
            return xar_cpp_render_qq_list(tail(q), env, stbl, depth, None)
        else:
            return xar_cpp_render_qq_list(q, env, stbl, depth, None)
    else:
        return xar_cpp_escape_str(format_sexp(q))

# Parenthesize a C++20 subexpression when needed so unary operators, member access, or calls bind safely.
def xar_cpp_wrap_recv(s):
    n = al_len(s)
    if al_num_eq(n, 0):
        return "nullptr"
    else:
        c0 = al_at(s, 0)
        c1 = al_at(s, -1)
        if (al_num_eq(c0, 45) or
            al_num_eq(c0, 33) or
            al_num_eq(c0, 126) or
            (al_truthy(xar_str_contains_p(s, " ")) and
                (not (al_num_eq(c0, 40) and al_num_eq(c1, 41))) and
                (not (al_num_eq(c0, 91) and al_num_eq(c1, 93))))):
            return ("(" + s + ")")
        else:
            return s

# Check whether an expression statically yields C++20 `bool` (including `string-eq-at`, `mapp`, `futurep`, and prescanned `-> bool` calls).
def xar_cpp_static_bool_p(expr, env, stbl):
    if al_truthy(xar_static_bool_p(expr, env)):
        return al_bool((not (pairp(expr) and
            symbolp(head(expr)) and
            al_equal(str(head(expr)), "or") and
            (tail(expr) is None))))
    elif (not (pairp(expr) and symbolp(head(expr)))):
        return None
    else:
        hn = str(head(expr))
        local = al_bool((not (xar_env_rmap(env).get(hn) is None)))
        if ((not al_truthy(local)) and
            (al_equal(hn, "string-eq-at") or
                al_equal(hn, "mapp") or
                al_equal(hn, "listp") or
                al_equal(hn, "futurep") or
                al_equal(hn, "pidp") or
                al_equal(hn, "fnp") or
                al_equal(hn, "!=") or
                al_equal(hn, "fx!=") or
                al_equal(hn, "f64!=") or
                al_equal(hn, "/="))):
            return True
        elif ((not (stbl is None)) and (not (stbl.get("__cpp_fn_bool") is None))):
            bfns = stbl.get("__cpp_fn_bool")
            cm = xar_env_curmod(env)
            low = string_downcase(hn)
            return (
                (al_bool((not (cm is None))) and al_bool(((cm + "/" + low) in bfns))) or
                al_bool((low in bfns))
            )
        else:
            return None

# Check whether every expression in a list statically yields C++20 `bool`.
def xar_cpp_all_static_bool_p(xs, env, stbl):
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif al_truthy(xar_cpp_static_bool_p(head(xs), env, stbl)):
        return xar_cpp_all_static_bool_p(tail(xs), env, stbl)
    else:
        return None

# Return true iff an Alien type expression resolves through aliases and optional `?` to a `list` type.
def xar_cpp_alien_ty_is_list_p(ty, env, stbl):
    t1 = xar_canon_or_nil_ty(xar_expand_ty_alias(ty, env, stbl, 8))
    if symbolp(t1):
        _b, nm = xar_strip_bang(string_downcase(str(t1)))
        return al_equal(nm, "list")
    elif (pairp(t1) and symbolp(head(t1))):
        _b, hn = xar_strip_bang(string_downcase(str(head(t1))))
        if al_equal(hn, "list"):
            return True
        elif (al_equal(hn, "?") and pairp(tail(t1))):
            return xar_cpp_alien_ty_is_list_p(head(tail(t1)), env, stbl)
        else:
            return None
    else:
        return None

# Return true iff an Alien expression statically yields a `list`-typed value (distinct from `vec`/`pvec`).
def xar_cpp_expr_is_list_p(expr, env, stbl):
    if (stbl is None):
        return None
    elif (expr is None):
        return None
    elif symbolp(expr):
        nm = xar_cpp_env_lookup(str(expr), env, stbl)
        return al_bool((not (stbl.get(("__cpp_is_list_" + nm)) is None)))
    elif (pairp(expr) and symbolp(head(expr))):
        hn = str(head(expr))
        args = tail(expr)
        n = xar_proper_list_len(args)
        local = al_bool((not (xar_env_rmap(env).get(hn) is None)))
        if ((not al_truthy(local)) and al_equal(hn, "list")):
            return True
        elif ((not al_truthy(local)) and
            (al_equal(hn, "map-keys") or al_equal(hn, "map-vals")) and
            al_num_eq(n, 1)):
            return True
        elif ((not al_truthy(local)) and
            (al_equal(hn, "cdr") or al_equal(hn, "cddr") or al_equal(hn, "cdar") or al_equal(hn, "reverse")) and
            al_num_eq(n, 1)):
            return xar_cpp_expr_is_list_p(head(args), env, stbl)
        elif ((not al_truthy(local)) and al_equal(hn, "cons") and al_num_eq(n, 2)):
            return xar_cpp_expr_is_list_p(head(tail(args)), env, stbl)
        elif ((not al_truthy(local)) and al_equal(hn, "append") and (n >= 2)):
            return xar_cpp_expr_is_list_p(head(args), env, stbl)
        elif ((not al_truthy(local)) and al_equal(hn, "if") and (n >= 2)):
            th = head(tail(args))
            el = (head(tail(tail(args))) if (n >= 3) else None)
            return al_or(
                (
                    (True if (el is None) else xar_cpp_expr_is_list_p(el, env, stbl))
                    if al_truthy(xar_cpp_expr_is_list_p(th, env, stbl))
                    else None
                ),
                lambda: (xar_cpp_expr_is_list_p(el, env, stbl) if (th is None) else None)
            )
        else:
            lfns = stbl.get("__cpp_fn_list")
            if (lfns is None):
                return None
            else:
                cm = xar_env_curmod(env)
                low = string_downcase(hn)
                return (
                    (al_bool((not (cm is None))) and al_bool(((cm + "/" + low) in lfns))) or
                    al_bool((low in lfns))
                )
    else:
        return None

# Render each operand of a boolean `and`/`or` condition into C++20 boolean expressions.
def xar_cpp_render_cond_list(xs, env, stbl, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xar_cpp_render_cond_list(tail(xs), env, stbl, cons(xar_cpp_render_cond(head(xs), env, stbl), acc))

# Render an expression in C++20 boolean context using native `!`/`&&`/`||` and `al_truthy(...)` when non-boolean.
def xar_cpp_render_cond(expr, env, stbl):
    hn = (str(head(expr)) if (pairp(expr) and symbolp(head(expr))) else "")
    local = al_bool((not (xar_env_rmap(env).get(hn) is None)))
    args = (tail(expr) if pairp(expr) else None)
    n = xar_proper_list_len(args)
    if (expr is None):
        return "false"
    elif ((not al_truthy(local)) and al_equal(hn, "not") and al_num_eq(n, 1)):
        return ("(!" + xar_cpp_wrap_recv(xar_cpp_render_cond(head(args), env, stbl)) + ")")
    elif ((not al_truthy(local)) and al_equal(hn, "and") and al_num_eq(n, 0)):
        return "true"
    elif ((not al_truthy(local)) and al_equal(hn, "or") and al_num_eq(n, 0)):
        return "false"
    elif ((not al_truthy(local)) and al_truthy(xar_str_eq2(hn, "and", "or")) and al_num_eq(n, 1)):
        return xar_cpp_render_cond(head(args), env, stbl)
    elif ((not al_truthy(local)) and al_truthy(xar_str_eq2(hn, "and", "or")) and (n >= 2)):
        return xar_fmt_bin_chain(
            xar_cpp_render_cond_list(args, env, stbl, None),
            ("&&" if al_equal(hn, "and") else "||"),
            "  ",
            92
        )
    else:
        s = xar_cpp_render_expr(expr, env, stbl)
        if (al_truthy(xar_cpp_static_bool_p(expr, env, stbl)) or
            (symbolp(expr) and (not (stbl is None)) and al_equal(stbl.get(("__cpp_ltype_" + s)), "bool"))):
            return s
        elif al_truthy(xar_cpp_expr_is_list_p(expr, env, stbl)):
            return ("(!al_list_empty(" + s + "))")
        else:
            return ("al_truthy(" + s + ")")

# Render value-producing `and`/`or` in C++20, using native `&&`/`||` when statically boolean and lazy `al_and`/`al_or` otherwise.
def xar_cpp_render_andor(hn, args, env, stbl):
    n = xar_proper_list_len(args)
    if al_num_eq(n, 0):
        if al_equal(hn, "and"):
            return "true"
        else:
            return "nullptr"
    elif al_num_eq(n, 1):
        return xar_cpp_render_expr(head(args), env, stbl)
    elif al_truthy(xar_cpp_all_static_bool_p(args, env, stbl)):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return xar_fmt_bin_chain(vals, ("&&" if al_equal(hn, "and") else "||"), "  ", 92)
    else:
        cap = xar_cpp_cap_ref(stbl)
        stbl_in = xar_cpp_stbl_in_fn(stbl)
        first_s = xar_cpp_render_expr(head(args), env, stbl)
        rest_s = xar_cpp_render_andor(hn, tail(args), env, stbl_in)
        fn = ("al_and" if al_equal(hn, "and") else "al_or")
        inline = (fn + "(" + first_s + ", " + cap + "() -> AlVal { return " + rest_s + "; })")
        if ((al_len(inline) <= 92) and (string_find(inline, "\n", 0) < 0)):
            return inline
        else:
            return (fn + "(\n  " + xar_indent_cont(first_s, "  ") + ",\n  " + cap + "() -> AlVal {\n    return " + xar_indent_cont(rest_s, "    ") + ";\n  }\n)")

# Map Alien arithmetic, bitwise, and comparison primitives to their corresponding C++20 infix operator tokens.
def xar_cpp_infix_op(hn):
    if (al_equal(hn, "+") or al_equal(hn, "fx+") or al_equal(hn, "f64+")):
        return "+"
    elif (al_equal(hn, "-") or al_equal(hn, "fx-") or al_equal(hn, "f64-")):
        return "-"
    elif (al_equal(hn, "*") or al_equal(hn, "fx*") or al_equal(hn, "f64*")):
        return "*"
    elif (al_equal(hn, "/") or al_equal(hn, "fx/") or al_equal(hn, "f64/")):
        return "/"
    elif (al_equal(hn, "mod") or al_equal(hn, "fxmod") or al_equal(hn, "rem") or al_equal(hn, "%")):
        return "%"
    elif (al_equal(hn, "fxand") or al_equal(hn, "bit-and")):
        return "&"
    elif (al_equal(hn, "fxor") or al_equal(hn, "bit-or")):
        return "|"
    elif (al_equal(hn, "fxxor") or al_equal(hn, "bit-xor")):
        return "^"
    elif (al_equal(hn, "fxshl") or al_equal(hn, "shl") or al_equal(hn, "bit-shl")):
        return "<<"
    elif (al_equal(hn, "fxshr") or al_equal(hn, "shr") or al_equal(hn, "bit-shr")):
        return ">>"
    elif (al_equal(hn, "<") or al_equal(hn, "fx<") or al_equal(hn, "f64<")):
        return "<"
    elif (al_equal(hn, "<=") or al_equal(hn, "fx<=") or al_equal(hn, "f64<=")):
        return "<="
    elif (al_equal(hn, ">") or al_equal(hn, "fx>") or al_equal(hn, "f64>")):
        return ">"
    elif (al_equal(hn, ">=") or al_equal(hn, "fx>=") or al_equal(hn, "f64>=")):
        return ">="
    elif (al_equal(hn, "=") or al_equal(hn, "fx=") or al_equal(hn, "f64=")):
        return "=="
    elif (al_equal(hn, "!=") or al_equal(hn, "fx!=") or al_equal(hn, "f64!=") or al_equal(hn, "/=")):
        return "!="
    else:
        return None

# Check whether a C++20 infix operator is a comparison requiring chained `&&` expansion for 3+ operands.
def xar_cpp_cmp_op_p(op):
    return (
        al_equal(op, "<") or
        (
            al_equal(op, "<=") or
            (al_equal(op, ">") or (al_equal(op, ">=") or (al_equal(op, "==") or al_equal(op, "!="))))
        )
    )

# Check whether every AST argument in a list is a side-effect-free atom (literal or symbol).
def xar_cpp_all_atoms_p(xs):
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif al_truthy((
        lambda a:
            (
                al_bool((a is None)) or
                (al_eq(a, True) or (numberp(a) or (f64p(a) or (stringp(a) or symbolp(a)))))
            )
    )(head(xs))):
        return xar_cpp_all_atoms_p(tail(xs))
    else:
        return None

# Expand variadic Alien comparisons into pairwise C++20 `&&` conjunctions.
def xar_cpp_render_cmp_chain(op, vals, acc):
    if ((vals is None) or (tail(vals) is None)):
        return ("(" + string_join(reverse(acc), " && ") + ")")
    else:
        return xar_cpp_render_cmp_chain(op, tail(vals), cons(("(" + head(vals) + " " + op + " " + head(tail(vals)) + ")"), acc))

# Bind each operand of a 3+ arg comparison once into `xar_cN` temporaries so non-trivial operands are never evaluated twice.
def xar_cpp_cmp_bind_loop(vals, idx, env, acc_decls, acc_nms):
    if (vals is None):
        return (bytes_concat(reverse(acc_decls)), reverse(acc_nms))
    else:
        nm, env2 = xar_cpp_env_alloc(string_to_symbol(("xar_c" + str(idx))), env)
        return xar_cpp_cmp_bind_loop(tail(vals), al_wrap((idx + 1)), env2, cons(("const auto " + nm + " = " + head(vals) + "; "), acc_decls), cons(nm, acc_nms))

# Render a 3+ operand comparison, evaluating non-trivial operands once inside a single-eval IIFE.
def xar_cpp_render_cmp_chain_safe(op, args, vals, env, stbl):
    if al_truthy(xar_cpp_all_atoms_p(args)):
        return xar_cpp_render_cmp_chain(op, vals, None)
    else:
        decls, nms = xar_cpp_cmp_bind_loop(vals, 0, env, None, None)
        return (xar_cpp_cap_ref(stbl) + "() -> bool { " + decls + "return " + xar_cpp_render_cmp_chain(op, nms, None) + "; }()")

# Render an Alien infix call in C++20 with UB-free floored `al_div`/`al_mod`, masked `al_shl`/`al_shr`, unsigned-wrapping `fx*`, and single-eval comparisons.
def xar_cpp_render_infix(hn, args, env, stbl):
    op = xar_cpp_infix_op(hn)
    n = xar_proper_list_len(args)
    if al_num_eq(n, 0):
        if (al_equal(hn, "+") or al_equal(hn, "fx+")):
            return "int64_t{0}"
        elif al_equal(hn, "f64+"):
            return "0.0"
        elif (al_equal(hn, "*") or al_equal(hn, "fx*")):
            return "int64_t{1}"
        elif al_equal(hn, "f64*"):
            return "1.0"
        else:
            return (xar_cpp_sanitize_ident(hn, xar_env_kw(env)) + "()")
    elif al_num_eq(n, 1):
        a0 = xar_cpp_render_expr(head(args), env, stbl)
        if al_equal(hn, "f64-"):
            return ("(-" + xar_cpp_wrap_recv(a0) + ")")
        elif al_equal(hn, "fx-"):
            return ("al_fx_neg(" + a0 + ")")
        elif al_equal(hn, "-"):
            return ("al_neg(" + a0 + ")")
        elif (al_equal(hn, "+") or
            al_equal(hn, "fx+") or
            al_equal(hn, "f64+") or
            al_equal(hn, "*") or
            al_equal(hn, "fx*") or
            al_equal(hn, "f64*")):
            return a0
        else:
            return (xar_cpp_sanitize_ident(hn, xar_env_kw(env)) + "(" + a0 + ")")
    elif al_equal(hn, "/"):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return xar_render_helper_fold("al_div", tail(vals), head(vals))
    elif al_equal(hn, "fx/"):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return xar_render_helper_fold("al_fx_div", tail(vals), head(vals))
    elif (al_equal(hn, "mod") or al_equal(hn, "fxmod") or al_equal(hn, "%")):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return xar_render_helper_fold("al_mod", tail(vals), head(vals))
    elif (al_equal(hn, "fxshl") or al_equal(hn, "shl") or al_equal(hn, "bit-shl")):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return xar_render_helper_fold("al_shl", tail(vals), head(vals))
    elif (al_equal(hn, "fxshr") or al_equal(hn, "shr") or al_equal(hn, "bit-shr")):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return xar_render_helper_fold("al_shr", tail(vals), head(vals))
    elif al_equal(hn, "fx+"):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return xar_render_helper_fold("al_fx_add", tail(vals), head(vals))
    elif al_equal(hn, "fx-"):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return xar_render_helper_fold("al_fx_sub", tail(vals), head(vals))
    elif al_equal(hn, "fx*"):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return xar_render_helper_fold("al_fx_mul", tail(vals), head(vals))
    elif (al_truthy(xar_cpp_cmp_op_p(op)) and (n >= 3)):
        return xar_cpp_render_cmp_chain_safe(op, args, xar_cpp_render_expr_list(args, env, stbl, None), env, stbl)
    else:
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return ("(" + string_join(vals, (" " + op + " ")) + ")")

# Render a list of argument expressions into C++20 expression strings, tolerating improper tails.
def xar_cpp_render_expr_list(xs, env, stbl, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xar_cpp_render_expr_list(tail(xs), env, stbl, cons(xar_cpp_render_expr(head(xs), env, stbl), acc))
    else:
        return reverse(cons(xar_cpp_render_expr(xs, env, stbl), acc))

# Pair alternating key/value C++20 expressions into `{k, v}` entries for a map initializer list.
def xar_cpp_render_map_pairs(vals: XarStrlist, acc: XarStrlist) -> XarStrlist:
    if (vals is None):
        return reverse(acc)
    else:
        k = head(vals)
        v = al_list_head_or(tail(vals), "nullptr")
        rem = (tail(tail(vals)) if pairp(tail(vals)) else None)
        return xar_cpp_render_map_pairs(rem, cons(("{" + k + ", " + v + "}"), acc))

# Render `(map k1 v1 ...)` as a C++20 `AlMap{{k1, v1}, ...}` initializer expression.
def xar_cpp_render_map_expr(args, env, stbl):
    if (args is None):
        return "AlMap{}"
    else:
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        pairs = xar_cpp_render_map_pairs(vals, None)
        return xar_fmt_delim("AlMap{", "}", pairs, "  ", True, 88)

# Resolve a C++20 ADT variant struct name, applying any `<Name>Variant` rename for colliding multi-variant ADTs.
def xar_cpp_adt_vname(hn, env, stbl, kw):
    ak, _bk, _m, _tm = xar_resolve_adt_var(hn, env, stbl)
    ren = (stbl.get(("__cpp_vrename_" + ak)) if ((not (ak is None)) and (not (stbl is None))) else None)
    if stringp(ren):
        return ren
    else:
        return xar_cpp_lookup_pascal(hn, env, stbl, kw)

# Extract the `<T1, T2>` template argument suffix from an instantiated C++20 type string matching `adt-name<...>`.
def xar_cpp_extract_targs(ty_str, adt_name):
    if (stringp(ty_str) and
        stringp(adt_name) and
        (al_len(ty_str) > al_len(adt_name)) and
        al_truthy(string_eq_at(ty_str, 0, (adt_name + "<")))):
        return al_sub(ty_str, al_len(adt_name), al_len(ty_str))
    else:
        return ""

# Return the unqualified trailing identifier after the last `::` in a C++20 qualified name.
def xar_cpp_short_type_name(s):
    if (not stringp(s)):
        return ""
    else:
        pos = xar_cpp_last_colons(s, 0, al_len(s), -1)
        if (pos < 0):
            return s
        else:
            return al_sub(s, al_wrap((pos + 2)), al_len(s))

# Find the last `::` offset in string `s`, or -1 if absent.
def xar_cpp_last_colons(s, i, n, last):
    if (al_wrap((i + 1)) >= n):
        return last
    elif (al_num_eq(al_at(s, i), 58) and al_num_eq(al_at(s, al_wrap((i + 1))), 58)):
        return xar_cpp_last_colons(s, al_wrap((i + 2)), n, i)
    else:
        return xar_cpp_last_colons(s, al_wrap((i + 1)), n, last)

# Test whether C++20 type string `lt` matches `tname` (qualified or unqualified, optionally instantiated with `<...>`).
def xar_cpp_type_matches_p(lt, tname):
    if (not (stringp(lt) and stringp(tname))):
        return None
    else:
        short = xar_cpp_short_type_name(tname)
        return (
            True
            if al_equal(lt, tname)
            else al_or(
                (string_eq_at(lt, 0, (tname + "<")) if (al_len(lt) > al_len(tname)) else None),
                lambda: (
                    True
                    if al_equal(lt, short)
                    else (string_eq_at(lt, 0, (short + "<")) if (al_len(lt) > al_len(short)) else None)
                )
            )
        )

# Extract `<T1, ...>` from `lt` against either qualified `tname` or its unqualified short name.
def xar_cpp_extract_targs_any(lt, tname):
    t1 = xar_cpp_extract_targs(lt, tname)
    if (al_len(t1) > 0):
        return t1
    else:
        return xar_cpp_extract_targs(lt, xar_cpp_short_type_name(tname))

# Build a default `<AlVal, ...>` template argument list of arity `n` for uninstantiated zero-field generic variants.
def xar_cpp_default_targs_loop(n, acc):
    if (n <= 0):
        return ("<" + string_join(acc, ", ") + ">")
    else:
        return xar_cpp_default_targs_loop(al_wrap((n - 1)), cons("AlVal", acc))

# Map generic ADT type parameter names (`tps`) to concrete C++20 type argument strings (`targs`).
def xar_cpp_zip_tmap(tps, targs, acc):
    if ((tps is None) or (targs is None)):
        return acc
    else:
        return xar_cpp_zip_tmap(tail(tps), tail(targs), map_put(acc, head(tps), head(targs)))

# Render ADT constructor field expressions while propagating substituted concrete field types into nested constructors and `if`s, preventing move-ctor hijacking on 1-field self-nested variants.
def xar_cpp_render_adt_fields(ctor_hn, is_unary, args, ftys, tmap, env, stbl, acc):
    if (args is None):
        return reverse(acc)
    elif pairp(args):
        a = head(args)
        ft = (head(ftys) if pairp(ftys) else None)
        rem_ft = (tail(ftys) if pairp(ftys) else None)
        exp_f = (None if (ft is None) else (tmap.get(string_downcase(str(ft))) if (symbolp(ft) and (not (tmap is None)) and (string_downcase(str(ft)) in tmap)) else (xar_cpp_render_type_tp(ft, xar_env_kw(env), env, stbl, tmap) if (not (tmap is None)) else xar_cpp_render_type(ft, xar_env_kw(env), env, stbl))))
        s0 = (
            xar_cpp_render_typed_expr(a, exp_f, env, stbl)
            if (stringp(exp_f) and (al_len(exp_f) > 0))
            else xar_cpp_render_expr(a, env, stbl)
        )
        s = (
            (exp_f + "(" + s0 + ")")
            if (al_truthy(is_unary) and
                stringp(exp_f) and
                (al_len(exp_f) > 0) and
                pairp(a) and
                symbolp(head(a)) and
                al_equal(str(head(a)), ctor_hn))
            else s0
        )
        return xar_cpp_render_adt_fields(ctor_hn, None, tail(args), rem_ft, tmap, env, stbl, cons(s, acc))
    else:
        return reverse(cons(xar_cpp_render_expr(args, env, stbl), acc))

# Render an ADT variant constructor call as a C++20 aggregate brace initialization `Variant<T>{args...}`.
def xar_cpp_render_adt_lit_ty(hn, args, env, stbl, exp_ty):
    ak, _bk, _m, _tm = xar_resolve_adt_var(hn, env, stbl)
    kw = xar_env_kw(env)
    vname0 = xar_cpp_adt_vname(hn, env, stbl, kw)
    adt_tname = (stbl.get(("__cpp_vgeneric_" + ak)) if ((not (ak is None)) and (not (stbl is None))) else None)
    tarity = (stbl.get(("__cpp_vtarity_" + ak)) if ((not (ak is None)) and (not (stbl is None))) else None)
    targs0 = (
        xar_cpp_extract_targs_any(exp_ty, adt_tname)
        if (not (adt_tname is None))
        else xar_cpp_extract_targs_any(exp_ty, vname0)
    )
    vinfo = (stbl.get(("__cpp_vinfo_" + ak)) if ((not (ak is None)) and (not (stbl is None))) else None)
    tmap = (
        xar_cpp_zip_tmap(head(vinfo), xar_cpp_split_targs(targs0), {})
        if ((not (vinfo is None)) and (al_len(targs0) > 0))
        else None
    )
    ftys = (None if (vinfo is None) else tail(vinfo))
    is_u = (pairp(args) and al_bool((tail(args) is None)))
    vals = (
        xar_cpp_render_adt_fields(hn, is_u, args, ftys, tmap, env, stbl, None)
        if ((not (ftys is None)) and (not (args is None)))
        else xar_cpp_render_expr_list(args, env, stbl, None)
    )
    targs = (
        xar_cpp_default_targs_loop(tarity, None)
        if (al_num_eq(al_len(targs0), 0) and (vals is None) and numberp(tarity) and (tarity > 0))
        else targs0
    )
    vname = (vname0 + targs)
    if (vals is None):
        return (vname + "{}")
    else:
        return (vname + "{" + string_join(vals, ", ") + "}")

# Render an ADT variant constructor call as a C++20 aggregate literal without an expected type.
def xar_cpp_render_adt_lit(hn, args, env, stbl):
    return xar_cpp_render_adt_lit_ty(hn, args, env, stbl, None)

# Overlay a callee module's declared names into `env`'s unqualified import map so cross-module parameter types qualify properly.
def xar_cpp_env_for_callee_mod(env, callee_mod, stbl):
    if ((callee_mod is None) or (stbl is None) or al_equal(callee_mod, xar_env_curmod(env))):
        return env
    else:
        mdefs = stbl.get(("__mod_defs_" + callee_mod))
        if (mdefs is None):
            return env
        else:
            uq0 = (lambda m: ({} if (m is None) else m))(xar_env_unqual(env))
            uq1 = xar_env_add_keys(uq0, callee_mod, map_keys(mdefs))
            return xar_env_with_mod(env, xar_env_curmod(env), xar_env_aliases(env), uq1)

# Test whether a type AST expression mentions any generic type parameter in `tpset` (so call sites never emit unbound callee type params).
def xar_cpp_ty_mentions_tpset_p(ty, tpset):
    if (tpset is None):
        return None
    elif symbolp(ty):
        _b, nm = xar_strip_bang(string_downcase(str(ty)))
        return al_bool((nm in tpset))
    elif pairp(ty):
        return al_or(
            xar_cpp_ty_mentions_tpset_p(head(ty), tpset),
            lambda: xar_cpp_ty_mentions_tpset_p(tail(ty), tpset)
        )
    else:
        return None

# Render function call arguments in C++20 while propagating expected parameter types into `nil`, tuples, lists, and generic ADT constructors.
def xar_cpp_render_call_args(xs, ptys, callee_tpset, env, ty_env, stbl, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        a = head(xs)
        et0 = (head(ptys) if pairp(ptys) else None)
        rem_pt = (tail(ptys) if pairp(ptys) else None)
        et_head = (string_downcase(str(head(et0))) if (pairp(et0) and symbolp(head(et0))) else "")
        et_is_tup = al_equal(et_head, "tuple")
        nil_generic = (
            (
                (
                    ("{}" if (al_equal(et_head, "list") or
                        al_equal(et_head, "vec") or
                        al_equal(et_head, "pvec") or
                        al_equal(et_head, "map")) else ("std::nullopt" if al_equal(et_head, "?") else None))
                    if al_truthy(xar_cpp_ty_mentions_tpset_p(et0, callee_tpset))
                    else None
                )
                if (not (et0 is None))
                else None
            )
            if (a is None)
            else None
        )
        et = (
            None
            if ((not (et0 is None)) and
                (not al_truthy(et_is_tup)) and
                al_truthy(xar_cpp_ty_mentions_tpset_p(et0, callee_tpset)))
            else et0
        )
        et_str = (None if (et is None) else xar_cpp_render_type(et, xar_env_kw(env), ty_env, stbl))
        s = (nil_generic if stringp(nil_generic) else (xar_cpp_render_typed_expr(a, et_str, env, stbl) if (stringp(et_str) and (al_len(et_str) > 0)) else xar_cpp_render_expr(a, env, stbl)))
        return xar_cpp_render_call_args(tail(xs), rem_pt, callee_tpset, env, ty_env, stbl, cons(s, acc))
    else:
        return reverse(cons(xar_cpp_render_expr(xs, env, stbl), acc))

# Check whether an expression produces a boxed `AlBox<T>` value (either a boxed struct accessor call or a local var with `AlBox<` type).
def xar_cpp_expr_is_boxed_p(arg, env, stbl):
    if (stbl is None):
        return None
    elif symbolp(arg):
        s = xar_cpp_env_lookup(str(arg), env, stbl)
        lt = stbl.get(("__cpp_ltype_" + s))
        return (
            al_or(string_eq_at(lt, 0, "AlBox<"), lambda: string_eq_at(lt, 0, "std::shared_ptr<"))
            if stringp(lt)
            else None
        )
    elif (pairp(arg) and symbolp(head(arg)) and al_num_eq(xar_proper_list_len(tail(arg)), 1)):
        bx = stbl.get("__cpp_acc_boxed")
        hn = str(head(arg))
        if ((bx is None) or (not (xar_env_rmap(env).get(hn) is None))):
            return None
        else:
            tmod, mem = xar_resolve_mod_sym(hn, None, env, stbl)
            low = (
                (tmod + "/" + string_downcase(mem))
                if (not (tmod is None))
                else (
                    lambda cm, l0:
                        ((cm + "/" + l0) if ((not (cm is None)) and ((cm + "/" + l0) in bx)) else l0)
                )(xar_env_curmod(env), string_downcase(hn))
            )
            return al_bool((low in bx))
    else:
        return None

# Try to resolve a 1-arg `(struct-field x)` call into idiomatic C++20 member access `x.field` (or `x->field` for `AlBox<T>`).
def xar_cpp_try_struct_acc(hn, arg, env, stbl):
    if ((stbl is None) or (not (xar_env_rmap(env).get(hn) is None))):
        return None
    else:
        accs = stbl.get("__cpp_accs")
        if (accs is None):
            return None
        else:
            tmod, mem = xar_resolve_mod_sym(hn, None, env, stbl)
            low = (
                (tmod + "/" + string_downcase(mem))
                if (not (tmod is None))
                else (
                    lambda cm, l0:
                        ((cm + "/" + l0) if ((not (cm is None)) and ((cm + "/" + l0) in accs)) else l0)
                )(xar_env_curmod(env), string_downcase(hn))
            )
            fld = accs.get(low)
            if stringp(fld):
                op = ("->" if al_truthy(xar_cpp_expr_is_boxed_p(arg, env, stbl)) else ".")
                return (xar_cpp_wrap_recv(xar_cpp_render_expr(arg, env, stbl)) + op + fld)
            else:
                return None

# Try to resolve a 1-arg `(struct-p x)` or `(variant-p x)` predicate call into `al_is<Type>(x)` with proper namespace qualification.
def xar_cpp_try_type_pred(hn, arg, env, stbl):
    if ((stbl is None) or (not (xar_env_rmap(env).get(hn) is None))):
        return None
    else:
        preds = stbl.get("__cpp_preds")
        if (preds is None):
            return None
        else:
            tmod, mem = xar_resolve_mod_sym(hn, None, env, stbl)
            cm = xar_env_curmod(env)
            low = (
                (tmod + "/" + string_downcase(mem))
                if (not (tmod is None))
                else (
                    lambda l0:
                        ((cm + "/" + l0) if ((not (cm is None)) and ((cm + "/" + l0) in preds)) else l0)
                )(string_downcase(hn))
            )
            entry = preds.get(low)
            if pairp(entry):
                pm = head(entry)
                pshort = tail(entry)
                tname = (
                    pshort
                    if ((pm is None) or ((not (cm is None)) and al_equal(cm, pm)))
                    else (xar_cpp_fmt_mod_path(pm, xar_env_kw(env)) + "::" + pshort)
                )
                return ("al_is<" + tname + ">(" + xar_cpp_render_expr(arg, env, stbl) + ")")
            else:
                return None

# Identify special form heads that local variables must not shadow as ordinary C++20 function calls.
def xar_cpp_special_head_p(hn):
    return al_or(
        xar_special_head_p(hn),
        lambda: (
            al_equal(hn, "quasiquote") or
            (
                al_equal(hn, "unquote") or
                (
                    al_equal(hn, "unquote-splicing") or
                    (al_equal(hn, "catch-return") or (al_equal(hn, "return-val") or al_equal(hn, "values")))
                )
            )
        )
    )

# Detect statement-like compound forms so expression contexts wrap them in an immediately invoked C++20 lambda.
def xar_cpp_compound_form_p(e):
    return (
        (
            (
                lambda hn:
                    (
                        al_equal(hn, "let") or
                        (
                            al_equal(hn, "par-let") or
                            (
                                al_equal(hn, "let*") or
                                (
                                    al_equal(hn, "mv-let") or
                                    (
                                        al_equal(hn, "bind") or
                                        (
                                            al_equal(hn, "progn") or
                                            (
                                                al_equal(hn, "with-arena") or
                                                (
                                                    al_equal(hn, "if") or
                                                    (
                                                        al_equal(hn, "cond") or
                                                        (
                                                            al_equal(hn, "case") or
                                                            (
                                                                al_equal(hn, "match") or
                                                                (
                                                                    al_equal(hn, "recv-match") or
                                                                    (
                                                                        al_equal(hn, "error") or
                                                                        (
                                                                            al_equal(hn, "catch-return") or
                                                                            (
                                                                                al_equal(hn, "return-val") or
                                                                                (al_equal(hn, "setq") or (al_equal(hn, "while") or al_equal(hn, "->>")))
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
            )(str(head(e)))
            if symbolp(head(e))
            else None
        )
        if pairp(e)
        else None
    )

# Wrap a statement-oriented Alien form in an immediately invoked C++20 lambda returning `ret-ty` (`AlVal` or `std::tuple<AlVal, ...>`).
def xar_cpp_render_iife_ret(expr, ret_ty, multi_ret, env, stbl):
    cap = xar_cpp_cap_ref(stbl)
    rmode = ("ret-typed" if al_truthy(multi_ret) else "ret")
    stbl_any = map_put(xar_cpp_stbl_in_fn(stbl), "__cpp_cur_ret_ty", (ret_ty if al_truthy(multi_ret) else None))
    bstr = xar_cpp_render_stmts([expr], rmode, 1, env, stbl_any, multi_ret, None)
    return (cap + "() -> " + ret_ty + " {\n" + bstr + "}()")

# Wrap a statement-oriented Alien form in an immediately invoked C++20 lambda (`[&]` locally, `[]` at namespace scope).
def xar_cpp_render_iife(expr, env, stbl):
    return xar_cpp_render_iife_ret(expr, "AlVal", None, env, stbl)

# Check whether any `setq` inside `forms` mutates a symbol in `outer-rmap` that is not shadowed by `local-set`.
def xar_cpp_mutates_outer_p(forms, outer_rmap, local_set):
    if (not pairp(forms)):
        return None
    elif (symbolp(head(forms)) and
        (al_eq(head(forms), sym("quote")) or al_eq(head(forms), sym("quasiquote")))):
        return None
    elif (symbolp(head(forms)) and
        al_eq(head(forms), sym("setq")) and
        pairp(tail(forms)) and
        symbolp(head(tail(forms)))):
        nm = str(head(tail(forms)))
        if ((nm in outer_rmap) and (not (nm in local_set))):
            return True
        else:
            return xar_cpp_mutates_outer_p(tail(tail(forms)), outer_rmap, local_set)
    else:
        return al_or(
            xar_cpp_mutates_outer_p(head(forms), outer_rmap, local_set),
            lambda: xar_cpp_mutates_outer_p(tail(forms), outer_rmap, local_set)
        )

# Extract raw parameter name strings into a set for checking whether a lambda mutates outer captured variables.
def xar_cpp_param_raw_set(ps, is_macro, acc):
    if (ps is None):
        return acc
    elif (pairp(ps) and symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
        if pairp(tail(ps)):
            sym_2, _ht, _ty, _hp, _pr = xar_split_typed_param(head(tail(ps)))
            if symbolp(sym_2):
                return map_put(acc, str(sym_2), True)
            else:
                return acc
        else:
            return acc
    elif pairp(ps):
        sym_2, _ht, _ty, _hp, _pr = xar_split_typed_param(head(ps))
        return xar_cpp_param_raw_set(tail(ps), is_macro, (map_put(acc, str(sym_2), True) if symbolp(sym_2) else acc))
    elif symbolp(ps):
        return map_put(acc, str(ps), True)
    else:
        return acc

# Render a `(lambda ((x T) y) [-> RetType] body...)` form as a C++20 `[=](...)` lambda (`[]` at namespace scope, `[&]` only when mutating outer vars via `setq`).
def xar_cpp_render_lambda_expr(params, rest, env, stbl):
    has_ret, raw_ret, body = xar_split_defun_body(rest)
    pnames, ptypes, has_rest, _preqs, _uniqs, env2 = xar_cpp_bind_params(params, None, env, stbl)
    ret_ty_expr, _hrp, _rpred = (
    xar_split_ret_refinement_tp(raw_ret, stbl, xar_eff_tpset(None, stbl), xar_env_to_mod_ctx(env))
    if al_truthy(has_ret)
    else (None, None, None)
)
    kw = xar_env_kw(env)
    b1 = ([None] if (body is None) else body)
    muts0 = (None if (stbl is None) else stbl.get("__cpp_muts"))
    lam_muts = (xar_cpp_collect_muts(b1, {}) if (muts0 is None) else muts0)
    pm_set = (None if (params is None) else xar_cpp_param_raw_set(params, None, {}))
    need_ref = (
        (
            (
                xar_cpp_mutates_outer_p(b1, xar_env_rmap(env), ({} if (pm_set is None) else pm_set))
                if (al_len(map_keys(lam_muts)) > 0)
                else None
            )
            if (not (lam_muts is None))
            else None
        )
        if al_truthy(xar_cpp_in_fn_p(stbl))
        else None
    )
    cap = ("[]" if (not al_truthy(xar_cpp_in_fn_p(stbl))) else ("[&]" if al_truthy(need_ref) else "[=]"))
    used_syms = ({} if (pm_set is None) else xar_cpp_collect_form_refs_in(b1, pm_set, {}))
    pstr = xar_cpp_fmt_params_def(pnames, ptypes, params, has_rest, used_syms, None)
    multi_ret = (xar_cpp_multi_ret_ty_p(ret_ty_expr) if al_truthy(has_ret) else None)
    ret_ann = (
        xar_cpp_render_ret_type_tp(ret_ty_expr, kw, env2, stbl, None)
        if al_truthy(has_ret)
        else "AlVal"
    )
    ret_mode = ("ret" if (al_equal(ret_ann, "AlVal") or al_num_eq(al_len(ret_ann), 0)) else "ret-typed")
    stbl_fn0 = xar_cpp_record_param_types(pnames, ptypes, xar_cpp_stbl_in_fn(stbl))
    stbl_fn = xar_cpp_record_param_lists(pnames, params, None, env2, stbl_fn0)
    stbl_m = map_put(stbl_fn, "__cpp_muts", (None if al_num_eq(al_len(map_keys(lam_muts)), 0) else lam_muts))
    stbl_body = (
        map_put(stbl_m, "__cpp_cur_ret_ty", ret_ann)
        if (al_equal(ret_mode, "ret-typed") and (not al_truthy(multi_ret)))
        else map_put(stbl_m, "__cpp_cur_ret_ty", None)
    )
    bstr = xar_cpp_render_stmts(b1, ret_mode, 1, env2, stbl_body, multi_ret, None)
    return (cap + "(" + pstr + ") -> " + ret_ann + " {\n" + bstr + "}")

# Check whether an expression unconditionally yields `int64_t` regardless of operand types so matching `if` branches can emit bare `?:`.
def xar_cpp_static_int_expr_p(e, env):
    if numberp(e):
        return (al_bool((e <= 9223372036854775807)) and al_bool((e >= -9223372036854775808)))
    elif (pairp(e) and symbolp(head(e))):
        hn = str(head(e))
        return (
            al_bool((xar_env_rmap(env).get(hn) is None)) and
            (
                al_equal(hn, "len") or
                (
                    al_equal(hn, "string-length") or
                    (
                        al_equal(hn, "vec-len") or
                        (
                            al_equal(hn, "i64-vec-len") or
                            (
                                al_equal(hn, "i32-vec-len") or
                                (
                                    al_equal(hn, "u8-vec-len") or
                                    (
                                        al_equal(hn, "string-find") or
                                        (
                                            al_equal(hn, "bytes-find-byte") or
                                            (
                                                al_equal(hn, "bytes-skip-ws") or
                                                (al_equal(hn, "bytes-u32-at") or (al_equal(hn, "int") or al_equal(hn, "f64->int")))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    else:
        return None

# Infer a statically known non-`AlVal` C++20 type for `e` when guaranteed identical across branches (preventing `AlVal` ternary ambiguity).
def xar_cpp_static_ty(e, env, stbl):
    if al_truthy(xar_cpp_static_int_expr_p(e, env)):
        return "int64_t"
    elif al_truthy(xar_cpp_static_bool_p(e, env, stbl)):
        return "bool"
    elif f64p(e):
        return "double"
    elif (pairp(e) and al_eq(head(e), sym("quote")) and symbolp(head(tail(e)))):
        return "AlSym"
    elif (symbolp(e) and (not (e is None)) and (not al_eq(e, True)) and (not (stbl is None))):
        lt = xar_cpp_resolve_alias(stbl.get(("__cpp_ltype_" + xar_cpp_env_lookup(str(e), env, stbl))), env, stbl)
        if (stringp(lt) and
            (not al_equal(lt, "AlVal")) and
            (not al_equal(lt, "auto")) and
            (not al_truthy(string_eq_at(lt, 0, "AlBox<")))):
            return lt
        else:
            return None
    else:
        return None

# Check whether two simple inline `if` branches have guaranteed-identical non-`AlVal` C++20 types safe for bare `?:`.
def xar_cpp_ternary_same_kind_p(a, b, env, stbl):
    return (
        True
        if (stringp(a) and stringp(b))
        else (
            lambda ta, tb:
                (stringp(ta) and (stringp(tb) and al_equal(ta, tb)))
        )(xar_cpp_static_ty(a, env, stbl), xar_cpp_static_ty(b, env, stbl))
    )

# Render each element of a `(vec ...)` expression using matching tuple element types when known.
def xar_cpp_render_tuple_args(xs, etys, env, stbl, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        et = (head(etys) if pairp(etys) else None)
        rem_et = (tail(etys) if pairp(etys) else None)
        s = (
            xar_cpp_render_typed_expr(head(xs), et, env, stbl)
            if (stringp(et) and (al_len(et) > 0))
            else xar_cpp_render_expr(head(xs), env, stbl)
        )
        return xar_cpp_render_tuple_args(tail(xs), rem_et, env, stbl, cons(s, acc))
    else:
        return reverse(cons(xar_cpp_render_expr(xs, env, stbl), acc))

# Render a C++20 expression in typed value/return position, adapting `nil`, `bool`, strings, lists, tuples, pairs, optional narrowing, and generic ADT constructors.
def xar_cpp_render_typed_expr(expr, rty, env, stbl):
    rty_res = xar_cpp_resolve_alias(rty, env, stbl)
    is_opt = (string_eq_at(rty_res, 0, "std::optional<") if stringp(rty_res) else None)
    is_vec = (string_eq_at(rty_res, 0, "std::vector<") if stringp(rty_res) else None)
    is_map = (
        (True if al_equal(rty_res, "AlMap") else string_eq_at(rty_res, 0, "std::unordered_map<"))
        if stringp(rty_res)
        else None
    )
    is_pair = (string_eq_at(rty_res, 0, "std::pair<") if stringp(rty_res) else None)
    tup_ets = xar_cpp_tuple_elem_tys(rty_res)
    if ((expr is None) and al_truthy(is_opt)):
        return "std::nullopt"
    elif ((expr is None) and al_equal(rty_res, "bool")):
        return "false"
    elif ((expr is None) and (al_truthy(is_vec) or al_truthy(is_map))):
        return "{}"
    elif (al_truthy(is_map) and
        pairp(expr) and
        symbolp(head(expr)) and
        ((al_equal(str(head(expr)), "make-map") and (tail(expr) is None)) or
            (al_equal(str(head(expr)), "map") and (tail(expr) is None)))):
        return "{}"
    elif (al_equal(rty_res, "bool") and
        (not (pairp(expr) and symbolp(head(expr)) and al_truthy(xar_cpp_compound_form_p(expr))))):
        return xar_cpp_render_cond(expr, env, stbl)
    elif ((not (tup_ets is None)) and
        pairp(expr) and
        symbolp(head(expr)) and
        al_truthy(xar_str_eq2(str(head(expr)), "vec", "__xa_vec_lit"))):
        vals = xar_cpp_render_tuple_args(tail(expr), tup_ets, env, stbl, None)
        return xar_fmt_delim("std::make_tuple(", ")", vals, "  ", None, 88)
    elif (al_truthy(is_pair) and
        pairp(expr) and
        symbolp(head(expr)) and
        al_equal(str(head(expr)), "cons") and
        al_num_eq(xar_proper_list_len(tail(expr)), 2)):
        return (rty + "{" + xar_cpp_render_expr(head(tail(expr)), env, stbl) + ", " + xar_cpp_render_expr(head(tail(tail(expr))), env, stbl) + "}")
    elif (al_truthy(is_vec) and
        pairp(expr) and
        symbolp(head(expr)) and
        (al_equal(str(head(expr)), "list") or
            al_equal(str(head(expr)), "vec") or
            al_equal(str(head(expr)), "__xa_vec_lit"))):
        vals = xar_cpp_render_expr_list(tail(expr), env, stbl, None)
        if (vals is None):
            return (rty + "{}")
        else:
            return xar_fmt_delim((rty + "{"), "}", vals, "  ", True, 88)
    elif (al_equal(rty_res, "std::string") and
        pairp(expr) and
        symbolp(head(expr)) and
        al_equal(str(head(expr)), "if") and
        (xar_proper_list_len(tail(expr)) >= 2)):
        args = tail(expr)
        a_th = head(tail(args))
        a_el = (head(tail(tail(args))) if pairp(tail(tail(args))) else None)
        c = xar_cpp_render_cond(head(args), env, stbl)
        th = xar_cpp_render_expr(a_th, env, stbl)
        el = (xar_cpp_render_expr(a_el, env, stbl) if pairp(tail(tail(args))) else "\"\"")
        if (al_truthy(xar_str_contains_p(c, "\n")) or
            al_truthy(xar_str_contains_p(th, "\n")) or
            al_truthy(xar_str_contains_p(el, "\n")) or
            al_truthy(xar_cpp_compound_form_p(a_th)) or
            al_truthy(xar_cpp_compound_form_p(a_el))):
            return xar_cpp_render_expr(expr, env, stbl)
        else:
            return ("(" + c + " ? al_str(" + th + ") : al_str(" + el + "))")
    elif (stringp(rty_res) and
        (al_len(rty_res) > 0) and
        pairp(expr) and
        symbolp(head(expr)) and
        al_truthy(xar_adt_ctor_head_p(str(head(expr)), env, stbl))):
        return xar_cpp_render_adt_lit_ty(str(head(expr)), tail(expr), env, stbl, rty_res)
    elif (stringp(rty_res) and
        (al_len(rty_res) > 0) and
        symbolp(expr) and
        (xar_env_rmap(env).get(str(expr)) is None) and
        al_truthy(xar_adt_zero_field_in_p(expr, env, stbl))):
        return xar_cpp_render_adt_lit_ty(str(expr), None, env, stbl, rty_res)
    elif (symbolp(expr) and stringp(rty_res) and (al_len(rty_res) > 0) and (not (stbl is None))):
        v = xar_cpp_render_expr(expr, env, stbl)
        lt0 = xar_cpp_binding_ty(v, stbl)
        lt = xar_cpp_resolve_alias(lt0, env, stbl)
        rty_c = xar_strip_blk_cmts(rty_res)
        lt_c = (xar_strip_blk_cmts(lt) if stringp(lt) else None)
        if ((not al_truthy(is_opt)) and
            (not al_equal(rty_c, "AlVal")) and
            stringp(lt_c) and
            al_truthy(string_eq_at(lt_c, 0, "std::optional<"))):
            if (al_equal(lt_c, "std::optional<>") or al_equal(lt_c, ("std::optional<" + rty_c + ">"))):
                return ("(*" + v + ")")
            else:
                return ("al_narrow<" + rty + ">(" + v + ")")
        elif (al_truthy(is_vec) and
            stringp(lt_c) and
            al_truthy(string_eq_at(lt_c, 0, "std::vector<")) and
            (not al_equal(lt_c, rty_c))):
            return ("al_narrow<" + rty + ">(" + v + ")")
        elif (al_truthy(is_opt) and
            stringp(lt_c) and
            ((al_truthy(string_eq_at(lt_c, 0, "std::optional<")) and
                    (not al_equal(lt_c, "std::optional<>")) and
                    (not al_equal(lt_c, rty_c))) or
                al_equal(lt_c, "AlVal") or
                al_equal(lt_c, "auto"))):
            return ("al_narrow<" + rty + ">(" + v + ")")
        elif (al_equal(lt_c, "auto") and
            (not al_equal(rty_c, "auto")) and
            (not al_equal(rty_c, "void")) and
            (not al_equal(rty_c, "AlVal"))):
            return ("al_narrow<" + rty + ">(" + v + ")")
        else:
            return v
    else:
        return xar_cpp_render_expr(expr, env, stbl)

# Render a C++20 expression in tail return position, propagating the enclosing function's concrete return type.
def xar_cpp_render_ret_expr(expr, env, stbl):
    rty = (None if (stbl is None) else stbl.get("__cpp_cur_ret_ty"))
    s = xar_cpp_render_typed_expr(expr, rty, env, stbl)
    if al_truthy(xar_cpp_ret_needs_narrow_p(expr, rty, s, env, stbl)):
        return ("al_narrow<" + rty + ">(" + s + ")")
    else:
        return s

# Declared C++20 type of a bound name, preferring the `match`-visible local type and falling back to
# the parameter type recorded for the dynamic `AlVal` bindings `match` deliberately skips.
def xar_cpp_binding_ty(nm, stbl):
    if ((stbl is None) or (not stringp(nm))):
        return None
    else:
        lt = stbl.get(("__cpp_ltype_" + nm))
        if stringp(lt):
            return lt
        else:
            return stbl.get(("__cpp_vty_" + nm))

# True when a rendered C++20 type name is a declared alias of a closed union, so its spelling is an
# `AlVal` whose scalar conversions are `explicit` even though the alias name hides that.
def xar_cpp_dyn_alias_p(lt, stbl):
    return (
        (
            (
                lambda tgt:
                    (
                        (
                            lambda c:
                                al_or(
                                    xar_ty_opt_p(c),
                                    lambda: (
                                        pairp(c) and
                                        (
                                            symbolp(head(c)) and
                                            (al_bool((not (head(c) is None))) and al_equal(string_downcase(str(head(c))), "or"))
                                        )
                                    )
                                )
                        )(xar_canon_or_nil_ty(tgt))
                        if (not (tgt is None))
                        else None
                    )
            )(stbl.get(("__type_target_" + string_downcase(lt))))
            if (not (stbl is None))
            else None
        )
        if stringp(lt)
        else None
    )

# True when a tail `return <name>;` needs an explicit `al_narrow<R>` conversion: C++20 declares the
# `AlVal` scalar conversions `explicit` and `std::optional<T>` never converts to `T` at all, so a
# union or nullable binding that a preceding predicate test narrowed would not compile bare.
def xar_cpp_ret_needs_narrow_p(expr, rty, s, env, stbl):
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        lambda lt:
                                            (
                                                (
                                                    (
                                                        True
                                                        if al_equal(lt, "auto")
                                                        else al_or(
                                                            string_eq_at(lt, 0, "AlVal"),
                                                            lambda: al_or(string_eq_at(lt, 0, "std::optional<"), lambda: xar_cpp_dyn_alias_p(lt, stbl))
                                                        )
                                                    )
                                                    if (not al_equal(lt, rty))
                                                    else None
                                                )
                                                if stringp(lt)
                                                else None
                                            )
                                    )(xar_cpp_binding_ty(s, stbl))
                                    if al_equal(s, xar_cpp_env_lookup(str(expr), env, stbl))
                                    else None
                                )
                                if symbolp(expr)
                                else None
                            )
                            if (not (expr is None))
                            else None
                        )
                        if (not al_truthy(string_eq_at(rty, 0, "AlVal")))
                        else None
                    )
                    if (not al_equal(rty, "void"))
                    else None
                )
                if (not al_equal(rty, "auto"))
                else None
            )
            if (al_len(rty) > 0)
            else None
        )
        if stringp(rty)
        else None
    )

# Split rendered C++20 call arguments into `k` fixed leading arguments plus one braced
# `{...}` tail, so a call to a variadic `&rest` function matches the single
# `const std::vector<T>&` parameter its rendered signature declares.
def xar_cpp_pack_args_loop(vals, k, acc):
    if (k <= 0):
        return reverse(cons(("{" + string_join(vals, ", ") + "}"), acc))
    else:
        return xar_cpp_pack_args_loop(tail(vals), al_wrap((k - 1)), cons(head(vals), acc))

# Pack a C++20 call's variadic tail, leaving the arguments untouched for fixed-arity callees and for
# calls that supply fewer arguments than the callee's fixed parameters.
def xar_cpp_pack_args(vals, k):
    if ((k < 0) or (xar_proper_list_len(vals) < k)):
        return vals
    else:
        return xar_cpp_pack_args_loop(vals, k, None)

# Render a call to a user-defined function, resolving the callee's prescanned parameter types (in
# callee module scope) so bare ADT variant arguments and variadic `&rest` tails render against the
# signature they target.
def xar_cpp_render_user_call(hn, args, env, stbl):
    fn = xar_cpp_env_lookup(hn, env, stbl)
    ptmap = (None if (stbl is None) else stbl.get("__cpp_fn_ptys"))
    entry = (
        None
        if (ptmap is None)
        else (
            lambda cm:
                (
                    (
                        lambda low:
                            (
                                lambda h1:
                                    (h1 if (not (h1 is None)) else ptmap.get(low))
                            )((None if (cm is None) else ptmap.get((cm + "/" + low))))
                    )(string_downcase(hn))
                    if ((bytes_find_byte(hn, 0, 47) < 0) and
                        al_truthy((
                            lambda uq:
                                (al_bool((uq is None)) or al_bool((not (string_downcase(hn) in uq))))
                        )(xar_env_unqual(env))))
                    else (
                        lambda tmod, mem:
                            (
                                ptmap.get((tmod + "/" + string_downcase(mem)))
                                if (not (tmod is None))
                                else (
                                    lambda low:
                                        (
                                            lambda h1:
                                                (h1 if (not (h1 is None)) else ptmap.get(low))
                                        )((None if (cm is None) else ptmap.get((cm + "/" + low))))
                                )(string_downcase(hn))
                            )
                    )(*(xar_resolve_mod_sym(hn, None, env, stbl)))
                )
        )(xar_env_curmod(env))
    )
    vals0 = (
        xar_cpp_render_expr_list(args, env, stbl, None)
        if (entry is None)
        else (
            lambda ty_env:
                xar_cpp_render_call_args(args, al_at(entry, 2), al_at(entry, 1), env, ty_env, stbl, None)
        )(xar_cpp_env_for_callee_mod(env, al_at(entry, 0), stbl))
    )
    vals = xar_cpp_pack_args(vals0, xar_varfn_call_k(hn, env, stbl, "cpp"))
    return xar_fmt_delim((fn + "("), ")", vals, "  ", None, 88)

# Render an indexed lookup (`at`/`vec-ref`/`nth`), emitting compile-time `al_at_c<K>(c)` for non-negative integer literals (supporting `std::tuple`).
def xar_cpp_render_index_call(fn_dyn, c_ast, i_ast, env, stbl):
    cs = xar_cpp_render_expr(c_ast, env, stbl)
    if (numberp(i_ast) and (i_ast >= 0) and (i_ast <= 64)):
        return ("al_at_c<" + str(i_ast) + ">(" + cs + ")")
    else:
        return (fn_dyn + "(" + cs + ", " + xar_cpp_render_expr(i_ast, env, stbl) + ")")

# Dispatch symbol-headed call expressions to C++20 special forms, infix operators, runtime helpers, ADT constructors, or function calls.
def xar_cpp_render_builtin_expr(expr, env, stbl):
    hd = head(expr)
    args = tail(expr)
    hn = str(hd)
    n = xar_proper_list_len(args)
    if ((not al_truthy(xar_cpp_special_head_p(hn))) and (not (xar_env_rmap(env).get(hn) is None))):
        return xar_cpp_render_user_call(hn, args, env, stbl)
    elif al_equal(hn, "quote"):
        if pairp(args):
            return xar_cpp_render_quote(head(args))
        else:
            return "nullptr"
    elif al_equal(hn, "quasiquote"):
        if pairp(args):
            return ("al_quasiquote(" + xar_cpp_render_qq(head(args), env, stbl, 1) + ")")
        else:
            return "nullptr"
    elif (al_equal(hn, "unquote") and al_num_eq(n, 1)):
        return ("al_unquote(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "unquote-splicing") and al_num_eq(n, 1)):
        return ("al_unquote_splice(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif al_equal(hn, "->>"):
        return xar_cpp_render_expr(xar_desugar_thread(args, env), env, stbl)
    elif al_equal(hn, "__xa_vec_lit"):
        return xar_fmt_delim(
            "std::vector<AlVal>{",
            "}",
            xar_cpp_render_expr_list(args, env, stbl, None),
            "  ",
            True,
            88
        )
    elif al_truthy(xar_str_eq2(hn, "and", "or")):
        return xar_cpp_render_andor(hn, args, env, stbl)
    elif (al_equal(hn, "eq") and al_num_eq(n, 2)):
        return ("al_eq(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "equal") and al_num_eq(n, 2)):
        return ("al_equal(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_truthy(xar_str_eq2(hn, "fxnot", "bit-not")) and al_num_eq(n, 1)):
        return ("(~" + xar_cpp_wrap_recv(xar_cpp_render_expr(head(args), env, stbl)) + ")")
    elif al_truthy(xar_cpp_infix_op(hn)):
        return xar_cpp_render_infix(hn, args, env, stbl)
    elif (al_equal(hn, "not") and al_num_eq(n, 1)):
        return xar_cpp_render_cond(expr, env, stbl)
    elif (al_equal(hn, "null") and al_num_eq(n, 1)):
        arg = head(args)
        return (("al_list_empty(" if al_truthy(xar_cpp_expr_is_list_p(arg, env, stbl)) else "al_is_null(") + xar_cpp_render_expr(arg, env, stbl) + ")")
    elif (al_equal(hn, "if") and (n >= 2)):
        a_th = head(tail(args))
        a_el = (head(tail(tail(args))) if (n >= 3) else None)
        c = xar_cpp_render_cond(head(args), env, stbl)
        th = xar_cpp_render_expr(a_th, env, stbl)
        el = (xar_cpp_render_expr(a_el, env, stbl) if (n >= 3) else "nullptr")
        if (al_truthy(xar_str_contains_p(c, "\n")) or
            al_truthy(xar_str_contains_p(th, "\n")) or
            al_truthy(xar_str_contains_p(el, "\n")) or
            al_truthy(xar_cpp_compound_form_p(a_th)) or
            al_truthy(xar_cpp_compound_form_p(a_el))):
            return xar_cpp_render_iife(expr, env, stbl)
        elif ((n >= 3) and al_truthy(xar_cpp_ternary_same_kind_p(a_th, a_el, env, stbl))):
            return ("(" + c + " ? " + th + " : " + el + ")")
        else:
            cap = xar_cpp_cap_ref(stbl)
            return ("al_if(" + c + ", " + cap + "() { return " + th + "; }, " + cap + "() { return " + el + "; })")
    elif ((al_equal(hn, "at") or
            al_equal(hn, "char-code-at") or
            al_equal(hn, "byte") or
            al_equal(hn, "elt")) and
        al_num_eq(n, 2)):
        return xar_cpp_render_index_call("al_at", head(args), head(tail(args)), env, stbl)
    elif (al_equal(hn, "char-code") and al_num_eq(n, 1)):
        return ("al_at_c<0>(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "string-ref") and al_num_eq(n, 2)):
        return ("al_string_ref(" + xar_cpp_render_expr(head(args), env, stbl) + ", " + xar_cpp_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_equal(hn, "nth") and al_num_eq(n, 2)):
        return xar_cpp_render_index_call("al_nth", head(args), head(tail(args)), env, stbl)
    elif ((al_equal(hn, "vec-ref") or
            al_equal(hn, "pvec-ref") or
            al_equal(hn, "xa-pvec-ref") or
            al_equal(hn, "i64-vec-ref") or
            al_equal(hn, "f64-vec-ref") or
            al_equal(hn, "f32-vec-ref") or
            al_equal(hn, "i32-vec-ref") or
            al_equal(hn, "u8-vec-ref")) and
        al_num_eq(n, 2)):
        return xar_cpp_render_index_call("al_vec_ref", head(args), head(tail(args)), env, stbl)
    elif (al_equal(hn, "i64-vec-from-list") and al_num_eq(n, 1)):
        return ("al_i64_vec_from_list(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "f64-vec-from-list") and al_num_eq(n, 1)):
        return ("al_f64_vec_from_list(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "f32-vec-from-list") and al_num_eq(n, 1)):
        return ("al_f32_vec_from_list(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "i32-vec-from-list") and al_num_eq(n, 1)):
        return ("al_i32_vec_from_list(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "u8-vec-from-list") and al_num_eq(n, 1)):
        return ("al_u8_vec_from_list(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif ((al_equal(hn, "i64-vec-sum") or
            al_equal(hn, "f64-vec-sum") or
            al_equal(hn, "f32-vec-sum") or
            al_equal(hn, "i32-vec-sum") or
            al_equal(hn, "u8-vec-sum")) and
        al_num_eq(n, 1)):
        return ("al_vec_sum(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "i32-vec-make") and al_num_eq(n, 2)):
        return ("al_i32_vec_make(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "i64-vec-make") and al_num_eq(n, 2)):
        return ("al_i64_vec_make(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "f64-vec-make") and al_num_eq(n, 2)):
        return ("al_f64_vec_make(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "f32-vec-make") and al_num_eq(n, 2)):
        return ("al_f32_vec_make(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "u8-vec-make") and al_num_eq(n, 2)):
        return ("al_u8_vec_make(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "vec-make") and al_num_eq(n, 2)):
        return ("al_vec_make(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif ((al_equal(hn, "vec-set") or
            al_equal(hn, "pvec-set") or
            al_equal(hn, "i32-vec-set") or
            al_equal(hn, "i64-vec-set") or
            al_equal(hn, "f64-vec-set") or
            al_equal(hn, "f32-vec-set") or
            al_equal(hn, "u8-vec-set")) and
        al_num_eq(n, 3)):
        return ("al_vec_set(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif ((al_equal(hn, "vec-push") or al_equal(hn, "pvec-push")) and al_num_eq(n, 2)):
        return ("al_vec_push(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif ((al_equal(hn, "i32-vec-dot") or
            al_equal(hn, "i64-vec-dot") or
            al_equal(hn, "f64-vec-dot") or
            al_equal(hn, "f32-vec-dot")) and
        al_num_eq(n, 2)):
        return ("al_vec_dot(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "u8-vec-find") and al_num_eq(n, 3)):
        return ("al_u8_vec_find(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-get", "get")) and al_num_eq(n, 2)):
        return ("al_get(" + xar_cpp_render_expr(head(args), env, stbl) + ", " + xar_cpp_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-get-or", "get-or")) and al_num_eq(n, 3)):
        return ("al_map_get_or(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_truthy(xar_str_eq2(hn, "vec-get-or", "pvec-get-or")) and al_num_eq(n, 3)):
        return ("al_vec_get_or(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "list-head-or") and al_num_eq(n, 2)):
        return ("al_list_head_or(" + xar_cpp_render_expr(head(args), env, stbl) + ", " + xar_cpp_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-has", "has")) and al_num_eq(n, 2)):
        return ("al_has(" + xar_cpp_render_expr(head(args), env, stbl) + ", " + xar_cpp_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-put", "put")) and al_num_eq(n, 3)):
        return ("al_put(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-del", "del")) and al_num_eq(n, 2)):
        return ("al_del(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "map-keys") and al_num_eq(n, 1)):
        return ("al_map_keys(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "map-vals") and al_num_eq(n, 1)):
        return ("al_map_vals(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif ((al_equal(hn, "slice") or
            al_equal(hn, "substring") or
            al_equal(hn, "sub") or
            al_equal(hn, "vec-slice")) and
        al_num_eq(n, 3)):
        return ("al_sub(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif ((al_equal(hn, "string-length") or
            al_equal(hn, "vec-len") or
            al_equal(hn, "pvec-len") or
            al_equal(hn, "xa-pvec-len") or
            al_equal(hn, "map-len") or
            al_equal(hn, "length") or
            al_equal(hn, "slice-len") or
            al_equal(hn, "bytes-len") or
            al_equal(hn, "i64-vec-len") or
            al_equal(hn, "f64-vec-len") or
            al_equal(hn, "f32-vec-len") or
            al_equal(hn, "i32-vec-len") or
            al_equal(hn, "u8-vec-len") or
            al_equal(hn, "len")) and
        al_num_eq(n, 1)):
        return ("al_len(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif al_truthy(xar_str_eq2(hn, "string-append", "cat")):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        if (vals is None):
            return "std::string{}"
        elif (tail(vals) is None):
            return head(vals)
        else:
            return ("al_cat(" + string_join(vals, ", ") + ")")
    elif ((al_equal(hn, "str") or
            al_equal(hn, "number-to-string") or
            al_equal(hn, "symbol-to-string") or
            al_equal(hn, "f64->str") or
            al_equal(hn, "f64-to-str")) and
        al_num_eq(n, 1)):
        return ("al_str(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_truthy(xar_str_eq2(hn, "string-to-symbol", "sym")) and al_num_eq(n, 1)):
        return ("al_sym(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif ((al_equal(hn, "int") or
            al_equal(hn, "string-to-number") or
            al_equal(hn, "f64->int") or
            al_equal(hn, "f64-to-int")) and
        al_num_eq(n, 1)):
        return ("al_int(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif ((al_equal(hn, "f64") or al_equal(hn, "int->f64") or al_equal(hn, "int-to-f64")) and
        al_num_eq(n, 1)):
        return ("al_f64(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "pairp") and al_num_eq(n, 1)):
        return ("al_is_pair(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif ((al_equal(hn, "vecp") or
            al_equal(hn, "pvecp") or
            al_equal(hn, "i64-vecp") or
            al_equal(hn, "f64-vecp") or
            al_equal(hn, "f32-vecp") or
            al_equal(hn, "i32-vecp") or
            al_equal(hn, "u8-vecp")) and
        al_num_eq(n, 1)):
        return ("al_is_vec(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "symbolp") and al_num_eq(n, 1)):
        return ("al_is_sym(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "stringp") and al_num_eq(n, 1)):
        return ("al_is_str(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "numberp") and al_num_eq(n, 1)):
        return ("al_is_int(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "f64p") and al_num_eq(n, 1)):
        return ("al_is_f64(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "mapp") and al_num_eq(n, 1)):
        return ("al_is_map(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "listp") and al_num_eq(n, 1)):
        return ("al_is_list(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "futurep") and al_num_eq(n, 1)):
        return ("al_is_future(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "pidp") and al_num_eq(n, 1)):
        return ("al_is_pid(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "fnp") and al_num_eq(n, 1)):
        return ("al_is_fn(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "reverse") and al_num_eq(n, 1)):
        return ("al_reverse(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "append") and (n >= 2)):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return xar_render_helper_fold("al_append", tail(vals), head(vals))
    elif (al_equal(hn, "sha256") and al_num_eq(n, 1)):
        return ("al_sha256(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "hmac-sha256") and al_num_eq(n, 2)):
        return ("al_hmac_sha256(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "member") and al_num_eq(n, 2)):
        return ("al_member(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "assoc") and al_num_eq(n, 2)):
        return ("al_assoc(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "format-sexp") and al_num_eq(n, 1)):
        return ("al_format_sexp(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "string-join") and al_num_eq(n, 2)):
        return ("al_string_join(" + xar_cpp_render_expr(head(args), env, stbl) + ", " + xar_cpp_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_equal(hn, "string-downcase") and al_num_eq(n, 1)):
        return ("al_string_downcase(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "string-find") and al_num_eq(n, 3)):
        return ("al_string_find(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "string-eq-at") and al_num_eq(n, 3)):
        return ("al_string_eq_at(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "bytes-concat") and al_num_eq(n, 1)):
        return ("al_bytes_concat(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "bytes-byte") and al_num_eq(n, 1)):
        return ("al_bytes_byte(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "bytes-find-byte") and al_num_eq(n, 3)):
        return ("al_bytes_find_byte(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "bytes-skip-ws") and al_num_eq(n, 2)):
        return ("al_bytes_skip_ws(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "bytes-scan-atom") and al_num_eq(n, 2)):
        return ("al_bytes_scan_atom(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "bytes-u32-at") and al_num_eq(n, 2)):
        return ("al_bytes_u32_at(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "bytes-u32") and al_num_eq(n, 1)):
        return ("al_bytes_u32(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "bytes-u64") and al_num_eq(n, 1)):
        return ("al_bytes_u64(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "bytes-u16") and al_num_eq(n, 1)):
        return ("al_bytes_u16(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "bytes-i64") and al_num_eq(n, 1)):
        return ("al_bytes_i64(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "bytes-write-file") and al_num_eq(n, 2)):
        return ("al_bytes_write_file(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "bytes-read-file") and al_num_eq(n, 1)):
        return ("al_bytes_read_file(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "xa-try") and al_num_eq(n, 1)):
        return ("al_try(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "parse-lisp") and al_num_eq(n, 1)):
        return ("al_parse_lisp(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif ((al_equal(hn, "try-parse-lisp") or al_equal(hn, "xa-std-parse-lisp-try")) and al_num_eq(n, 1)):
        return ("al_try_parse_lisp(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif ((al_equal(hn, "read-file") or al_equal(hn, "mmap-file")) and al_num_eq(n, 1)):
        return ("al_read_file(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "xa-jit-call") and (n >= 2)):
        return ("al_jit_call(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "write-file") and al_num_eq(n, 2)):
        return ("al_write_file(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "write-stdout") and al_num_eq(n, 1)):
        return ("al_write_stdout(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "write-stderr") and al_num_eq(n, 1)):
        return ("al_write_stderr(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "print-err") and al_num_eq(n, 1)):
        return ("al_print_err(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "sys-exec") and al_num_eq(n, 2)):
        return ("al_sys_exec(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "sys-time-ns") and al_num_eq(n, 0)):
        return "al_sys_time_ns()"
    elif (al_equal(hn, "sys-stat") and al_num_eq(n, 1)):
        return ("al_sys_stat(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "sys-argv") and al_num_eq(n, 0)):
        return "al_sys_argv()"
    elif (al_equal(hn, "sys-env") and al_num_eq(n, 1)):
        return ("al_sys_env(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "sys-mkdir") and al_num_eq(n, 1)):
        return ("al_sys_mkdir(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "sys-unlink") and al_num_eq(n, 1)):
        return ("al_sys_unlink(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "sys-rmdir") and al_num_eq(n, 1)):
        return ("al_sys_rmdir(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "sys-exit") and al_num_eq(n, 1)):
        return ("al_sys_exit(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "sys-getpid") and al_num_eq(n, 0)):
        return "al_sys_getpid()"
    elif (al_equal(hn, "sys-sleep-ms") and al_num_eq(n, 1)):
        return ("al_sys_sleep_ms(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "self") and al_num_eq(n, 0)):
        return "al_self()"
    elif (al_equal(hn, "make-pid") and al_num_eq(n, 2)):
        return ("al_make_pid(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "spawn") and (n >= 1)):
        return ("al_spawn(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "send") and al_num_eq(n, 2)):
        return ("al_send(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "recv") and al_num_eq(n, 0)):
        return "al_recv()"
    elif (al_equal(hn, "monitor") and al_num_eq(n, 1)):
        return ("al_monitor(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "node-listen") and (n >= 1)):
        return ("al_node_listen(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "node-connect") and (n >= 1)):
        return ("al_node_connect(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "node-send") and (n >= 2)):
        return ("al_node_send(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif ((al_equal(hn, "pmap") or al_equal(hn, "pmap-vec")) and al_num_eq(n, 2)):
        return ("al_pmap(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "pfold") and al_num_eq(n, 3)):
        return ("al_pfold(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "abs") and al_num_eq(n, 1)):
        return ("al_abs(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "min") and al_num_eq(n, 2)):
        return ("al_min(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "max") and al_num_eq(n, 2)):
        return ("al_max(" + string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "sqrt") and al_num_eq(n, 1)):
        return ("al_sqrt(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "floor") and al_num_eq(n, 1)):
        return ("al_floor(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "ceil") and al_num_eq(n, 1)):
        return ("al_ceil(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "round") and al_num_eq(n, 1)):
        return ("al_round(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "print") and al_num_eq(n, 1)):
        return ("al_print(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "cons") and al_num_eq(n, 2)):
        return ("al_cons(" + xar_cpp_render_expr(head(args), env, stbl) + ", " + xar_cpp_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_equal(hn, "car") and al_num_eq(n, 1)):
        return ("al_head(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "cdr") and al_num_eq(n, 1)):
        return ("al_tail(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "cadr") and al_num_eq(n, 1)):
        return ("al_head(al_tail(" + xar_cpp_render_expr(head(args), env, stbl) + "))")
    elif (al_equal(hn, "cddr") and al_num_eq(n, 1)):
        return ("al_tail(al_tail(" + xar_cpp_render_expr(head(args), env, stbl) + "))")
    elif (al_equal(hn, "caar") and al_num_eq(n, 1)):
        return ("al_head(al_head(" + xar_cpp_render_expr(head(args), env, stbl) + "))")
    elif (al_equal(hn, "cdar") and al_num_eq(n, 1)):
        return ("al_tail(al_head(" + xar_cpp_render_expr(head(args), env, stbl) + "))")
    elif (al_equal(hn, "caddr") and al_num_eq(n, 1)):
        return ("al_head(al_tail(al_tail(" + xar_cpp_render_expr(head(args), env, stbl) + ")))")
    elif (al_equal(hn, "list") and al_num_eq(n, 0)):
        return "nullptr"
    elif al_equal(hn, "list"):
        return xar_fmt_delim("al_list(", ")", xar_cpp_render_expr_list(args, env, stbl, None), "  ", None, 88)
    elif (al_equal(hn, "vec") or al_equal(hn, "pvec")):
        return xar_fmt_delim(
            "std::vector<AlVal>{",
            "}",
            xar_cpp_render_expr_list(args, env, stbl, None),
            "  ",
            True,
            88
        )
    elif (al_equal(hn, "make-map") and al_num_eq(n, 0)):
        return "AlMap{}"
    elif al_equal(hn, "map"):
        return xar_cpp_render_map_expr(args, env, stbl)
    elif (al_equal(hn, "funcall") and (n >= 1)):
        f = xar_cpp_wrap_recv(xar_cpp_render_expr(head(args), env, stbl))
        vals0 = xar_cpp_render_expr_list(tail(args), env, stbl, None)
        rest_vals = xar_cpp_pack_args(vals0, xar_lamvar_call_k(head(args), stbl))
        return (f + "(" + string_join(rest_vals, ", ") + ")")
    elif (al_equal(hn, "apply") and al_num_eq(n, 2)):
        if (symbolp(head(args)) and
            al_equal(str(head(args)), "vec") and
            (xar_env_rmap(env).get("vec") is None)):
            return ("al_vec_from_list(" + xar_cpp_render_expr(head(tail(args)), env, stbl) + ")")
        else:
            return ("al_apply(" + xar_cpp_render_expr(head(args), env, stbl) + ", " + xar_cpp_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_equal(hn, "future") and (n >= 1)):
        cap = xar_cpp_cap_val(stbl)
        stbl_in = map_put(xar_cpp_stbl_in_fn(stbl), "__cpp_cur_ret_ty", None)
        bstr = xar_cpp_render_stmts(args, "ret", 1, env, stbl_in, None, None)
        return ("al_future(" + cap + "() -> AlVal {\n" + bstr + "})")
    elif (al_equal(hn, "force") and al_num_eq(n, 1)):
        return ("al_force(" + xar_cpp_render_expr(head(args), env, stbl) + ")")
    elif al_equal(hn, "values"):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        if (vals is None):
            return "nullptr"
        elif (tail(vals) is None):
            return head(vals)
        else:
            return ("al_values(" + string_join(vals, ", ") + ")")
    elif al_equal(hn, "lambda"):
        if pairp(args):
            return xar_cpp_render_lambda_expr(head(args), tail(args), env, stbl)
        else:
            return xar_cpp_render_lambda_expr(None, None, env, stbl)
    elif al_equal(hn, "catch-return"):
        cap = xar_cpp_cap_ref(stbl)
        stbl_in = map_put(xar_cpp_stbl_in_fn(stbl), "__cpp_cur_ret_ty", None)
        bstr = xar_cpp_render_stmts(([None] if (args is None) else args), "ret", 1, env, stbl_in, None, None)
        return ("al_catch_return(" + cap + "() -> AlVal {\n" + bstr + "})")
    elif al_equal(hn, "return-val"):
        return ("al_return_val(" + ("nullptr" if (args is None) else xar_cpp_render_expr(head(args), env, stbl)) + ")")
    elif al_equal(hn, "error"):
        vals = xar_cpp_render_expr_list(args, env, stbl, None)
        return ("al_error(" + al_list_head_or(vals, "\"error\"") + ")")
    elif (al_equal(hn, "let") or
        al_equal(hn, "par-let") or
        al_equal(hn, "let*") or
        al_equal(hn, "mv-let") or
        al_equal(hn, "bind") or
        al_equal(hn, "progn") or
        al_equal(hn, "with-arena") or
        al_equal(hn, "cond") or
        al_equal(hn, "case") or
        al_equal(hn, "match") or
        al_equal(hn, "recv-match") or
        al_equal(hn, "setq") or
        al_equal(hn, "while")):
        return xar_cpp_render_iife(expr, env, stbl)
    elif al_truthy(xar_adt_ctor_head_p(hn, env, stbl)):
        return xar_cpp_render_adt_lit(hn, args, env, stbl)
    else:
        acc_hit = (xar_cpp_try_struct_acc(hn, head(args), env, stbl) if al_num_eq(n, 1) else None)
        if (not (acc_hit is None)):
            return acc_hit
        else:
            pred_hit = (xar_cpp_try_type_pred(hn, head(args), env, stbl) if al_num_eq(n, 1) else None)
            if (not (pred_hit is None)):
                return pred_hit
            else:
                return xar_cpp_render_user_call(hn, args, env, stbl)

# Render any Alien expression in value position to a C++20 expression string.
def xar_cpp_render_expr(expr, env, stbl):
    if (expr is None):
        return "nullptr"
    elif (al_eq(expr, True) and (xar_env_rmap(env).get("t") is None)):
        return "true"
    elif numberp(expr):
        return xar_cpp_int_lit(expr)
    elif f64p(expr):
        return xar_cpp_f64_lit(expr)
    elif stringp(expr):
        return xar_cpp_escape_str(expr)
    elif symbolp(expr):
        raw = str(expr)
        if (al_truthy(xar_cpp_keyword_sym_p(raw)) and (xar_env_rmap(env).get(raw) is None)):
            return ("al_sym(" + xar_cpp_escape_str(raw) + ")")
        elif ((xar_env_rmap(env).get(raw) is None) and al_truthy(xar_adt_zero_field_in_p(expr, env, stbl))):
            return xar_cpp_render_adt_lit(raw, None, env, stbl)
        else:
            return xar_cpp_env_lookup(raw, env, stbl)
    elif vecp(expr):
        return xar_fmt_delim(
            "std::vector<AlVal>{",
            "}",
            xar_cpp_render_expr_list(xar_vec_to_list(expr), env, stbl, None),
            "  ",
            True,
            88
        )
    elif pairp(expr):
        hd = head(expr)
        if symbolp(hd):
            return xar_cpp_render_builtin_expr(expr, env, stbl)
        else:
            f = xar_cpp_wrap_recv(xar_cpp_render_expr(hd, env, stbl))
            vals = xar_cpp_render_expr_list(tail(expr), env, stbl, None)
            return (f + "(" + string_join(vals, ", ") + ")")
    else:
        return xar_cpp_escape_str(format_sexp(expr))

# Compile an `(or p1 p2 ...)` match pattern into a parenthesized C++20 `||` disjunction of sub-pattern predicates.
def xar_cpp_pat_or(pats, scrut, env, stbl, acc):
    if (pats is None):
        if (acc is None):
            return "false"
        else:
            return ("(" + string_join(reverse(acc), " || ") + ")")
    else:
        return xar_cpp_pat_or(tail(pats), scrut, env, stbl, cons(xar_cpp_pat_cond(head(pats), scrut, env, stbl), acc))

# Compile a fixed-length `(list ...)` match pattern into nested C++20 `al_is_pair`/`al_head`/`al_tail` checks.
def xar_cpp_pat_list(pats, scrut, env, stbl):
    if (pats is None):
        return ("al_is_null(" + scrut + ")")
    else:
        c0 = xar_cpp_pat_cond(head(pats), ("al_head(" + scrut + ")"), env, stbl)
        c1 = xar_cpp_pat_list(tail(pats), ("al_tail(" + scrut + ")"), env, stbl)
        parts = (
            [("al_is_pair(" + scrut + ")"), c1]
            if al_equal(c0, "true")
            else [("al_is_pair(" + scrut + ")"), c0, c1]
        )
        return xar_fmt_bin_chain(parts, "&&", "  ", 92)

# Compile a `(vec ...)` match pattern into a C++20 `al_is_vec` + length check conjoined with element predicates.
def xar_cpp_pat_vec(pats, idx, n, scrut, env, stbl, acc):
    if (pats is None):
        hdr = ("al_is_vec(" + scrut + ") && (al_len(" + scrut + ") == " + xar_cpp_int_lit(n) + ")")
        return ("(" + string_join(cons(hdr, reverse(acc)), " && ") + ")")
    else:
        return xar_cpp_pat_vec(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, cons(xar_cpp_pat_cond(head(pats), ("al_at_c<" + str(idx) + ">(" + scrut + ")"), env, stbl), acc))

# Check whether a C++20 scrutinee variable has a known static struct type matching `sname`.
def xar_cpp_scrut_is_struct_p(scrut, sname, stbl):
    if (stbl is None):
        return None
    else:
        lt = stbl.get(("__cpp_ltype_" + scrut))
        return (
            (
                True
                if al_equal(lt, sname)
                else (string_eq_at(lt, 0, (sname + "<")) if (al_len(lt) > al_len(sname)) else None)
            )
            if stringp(lt)
            else None
        )

# Check whether a C++20 scrutinee variable has a known static `std::variant` ADT type owning variant `hn`.
def xar_cpp_scrut_is_variant_p(scrut, hn, env, stbl):
    if (stbl is None):
        return None
    else:
        ak, _bk, _m, _tm = xar_resolve_adt_var(hn, env, stbl)
        adt_tname = (None if (ak is None) else stbl.get(("__cpp_vowner_" + ak)))
        lt = stbl.get(("__cpp_ltype_" + scrut))
        return (
            (
                (xar_cpp_type_matches_p(lt, adt_tname) if (not (("__cpp_single_" + ak) in stbl)) else None)
                if stringp(lt)
                else None
            )
            if stringp(adt_tname)
            else None
        )

# Check whether an ADT variant belongs to a single-variant same-name ADT emitted as a concrete C++20 struct.
def xar_cpp_single_adt_p(hn, env, stbl):
    ak, _bk, _m, _tm = xar_resolve_adt_var(hn, env, stbl)
    return (
        al_bool((not (ak is None))) and
        (al_bool((not (stbl is None))) and al_bool((("__cpp_single_" + ak) in stbl)))
    )

# Resolve the C++20 struct/variant type name for a `match` pattern, propagating generic `<T>` arguments from scrutinee (or leaving bare template name for `al_get_if<V>`).
def xar_cpp_pat_struct_name(hn, scrut, env, stbl, kw):
    vname0 = xar_cpp_adt_vname(hn, env, stbl, kw)
    ak, _bk, _m, _tm = xar_resolve_adt_var(hn, env, stbl)
    adt_tname = (stbl.get(("__cpp_vgeneric_" + ak)) if ((not (ak is None)) and (not (stbl is None))) else None)
    lt = (None if (stbl is None) else stbl.get(("__cpp_ltype_" + scrut)))
    targs = (
        xar_cpp_extract_targs_any(lt, adt_tname)
        if ((not (adt_tname is None)) and stringp(lt))
        else ""
    )
    return (vname0 + targs)

# Format a C++20 field access over a pointer `v->field` or value `v.field`.
def xar_cpp_field_access(base, is_ptr, raw_field, kw):
    return (base + ("->" if al_truthy(is_ptr) else ".") + xar_cpp_sanitize_ident(raw_field, kw))

# Test whether field `raw-field` on struct/variant `hn` was boxed in `AlBox<T>` during prescan.
def xar_cpp_pat_field_boxed_p(hn, raw_field, env, stbl):
    if ((stbl is None) or (hn is None)):
        return None
    else:
        bx = stbl.get("__cpp_acc_boxed")
        if (bx is None):
            return None
        else:
            flow = string_downcase(raw_field)
            cm = xar_env_curmod(env)
            tmod, mem = xar_resolve_mod_sym(hn, True, env, stbl)
            base = (
                (tmod + "/" + string_downcase(mem) + "-" + flow)
                if (not (tmod is None))
                else (string_downcase(hn) + "-" + flow)
            )
            cm_key = (None if ((not (tmod is None)) or (cm is None)) else (cm + "/" + base))
            return (al_bool((base in bx)) or (al_bool((not (cm_key is None))) and al_bool((cm_key in bx))))

# Compile struct/ADT pattern sub-patterns into C++20 field predicates over a bound pointer or direct struct.
def xar_cpp_pat_struct_fields_direct(fields, args, base, is_ptr, env, stbl, acc):
    if ((fields is None) or (args is None)):
        return reverse(acc)
    else:
        facc = xar_cpp_field_access(base, is_ptr, str(head(fields)), xar_cpp_stbl_kw(stbl))
        sub = xar_cpp_pat_cond(head(args), facc, env, stbl)
        return xar_cpp_pat_struct_fields_direct(tail(fields), tail(args), base, is_ptr, env, stbl, (acc if al_equal(sub, "true") else cons(sub, acc)))

# Compile a nested struct/ADT variant pattern into a C++20 `al_get_if<T>` predicate conjoined with field predicates.
def xar_cpp_pat_struct(hn, fields, args, scrut, env, stbl):
    kw = xar_cpp_stbl_kw(stbl)
    sname = xar_cpp_pat_struct_name(hn, scrut, env, stbl, kw)
    is_single = xar_cpp_single_adt_p(hn, env, stbl)
    direct = (xar_cpp_scrut_is_struct_p(scrut, sname, stbl) if al_truthy(is_single) else None)
    use_std = xar_cpp_scrut_is_variant_p(scrut, hn, env, stbl)
    get_expr = (
        ("std::get_if<" + sname + ">(&" + scrut + ")")
        if al_truthy(use_std)
        else ("al_get_if<" + sname + ">(" + scrut + ")")
    )
    hdr = ("true" if al_truthy(direct) else ("(" + get_expr + " != nullptr)"))
    base = (scrut if al_truthy(direct) else ("(*" + get_expr + ")"))
    subs = xar_cpp_pat_struct_fields_direct(fields, args, base, None, env, stbl, None)
    if (subs is None):
        return hdr
    elif al_truthy(direct):
        if (tail(subs) is None):
            return head(subs)
        else:
            return ("(" + string_join(subs, " && ") + ")")
    else:
        return ("(" + string_join(cons(hdr, subs), " && ") + ")")

# Compile a quoted literal pattern into a C++20 equality test.
def xar_cpp_pat_quote_eq(q, scrut):
    if (q is None):
        return ("al_is_null(" + scrut + ")")
    elif al_eq(q, True):
        return ("al_eq(" + scrut + ", true)")
    elif (numberp(q) or al_truthy(xar_finite_f64_p(q)) or stringp(q) or symbolp(q)):
        return ("al_eq(" + scrut + ", " + xar_cpp_render_quote(q) + ")")
    else:
        return ("al_equal(" + scrut + ", " + xar_cpp_render_quote(q) + ")")

# Compile a single Alien `match` pattern into a C++20 boolean predicate expression over `scrut`, using `al_eq` for literal arms.
def xar_cpp_pat_cond(pat, scrut, env, stbl):
    null_fn = (
        "al_list_empty("
        if ((not (stbl is None)) and al_truthy(stbl.get(("__cpp_is_list_" + scrut))))
        else "al_is_null("
    )
    if (pat is None):
        return (null_fn + scrut + ")")
    elif al_eq(pat, True):
        return ("al_eq(" + scrut + ", true)")
    elif numberp(pat):
        return ("al_eq(" + scrut + ", " + xar_cpp_int_lit(pat) + ")")
    elif f64p(pat):
        if al_truthy(xar_finite_f64_p(pat)):
            return ("al_eq(" + scrut + ", " + xar_cpp_f64_lit(pat) + ")")
        else:
            return ("al_equal(" + scrut + ", " + xar_cpp_f64_lit(pat) + ")")
    elif stringp(pat):
        return ("al_equal(" + scrut + ", " + xar_cpp_escape_str(pat) + ")")
    elif symbolp(pat):
        nm = str(pat)
        if al_equal(nm, "nil"):
            return (null_fn + scrut + ")")
        elif al_equal(nm, "t"):
            return ("al_eq(" + scrut + ", true)")
        elif al_truthy(xar_cpp_keyword_sym_p(nm)):
            return ("al_eq(" + scrut + ", al_sym(" + xar_cpp_escape_str(nm) + "))")
        elif al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)):
            return xar_cpp_pat_struct(nm, None, None, scrut, env, stbl)
        else:
            return "true"
    elif (not pairp(pat)):
        return "true"
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("quote"))):
        if (head(tail(pat)) is None):
            return (null_fn + scrut + ")")
        else:
            return xar_cpp_pat_quote_eq(head(tail(pat)), scrut)
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("__xa_vec_lit"))):
        return ("al_equal(" + scrut + ", " + xar_cpp_render_quote(pat) + ")")
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if al_equal(hn, "or"):
            return xar_cpp_pat_or(args, scrut, env, stbl, None)
        elif al_equal(hn, "cons"):
            if al_num_eq(xar_proper_list_len(args), 2):
                return ("(al_is_pair(" + scrut + ") && " + xar_cpp_pat_cond(head(args), ("al_head(" + scrut + ")"), env, stbl) + " && " + xar_cpp_pat_cond(head(tail(args)), ("al_tail(" + scrut + ")"), env, stbl) + ")")
            else:
                return "false"
        elif al_equal(hn, "list"):
            return xar_cpp_pat_list(args, scrut, env, stbl)
        elif al_equal(hn, "vec"):
            return xar_cpp_pat_vec(args, 0, xar_proper_list_len(args), scrut, env, stbl, None)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            return xar_cpp_pat_struct(hn, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl)
        else:
            return "false"
    else:
        return "false"

# Collect pattern variable bindings from a `(list ...)` pattern by walking nested `al_head`/`al_tail` accessors.
def xar_cpp_pat_collect_list_binds(pats, access, env, stbl, acc):
    if (pats is None):
        return acc
    else:
        return xar_cpp_pat_collect_list_binds(tail(pats), ("al_tail(" + access + ")"), env, stbl, xar_cpp_pat_collect_binds(head(pats), ("al_head(" + access + ")"), env, stbl, acc))

# Collect pattern variable bindings from a `(vec ...)` pattern using indexed `al_at_c<idx>(scrut)` accessors.
def xar_cpp_pat_collect_vec_binds(pats, idx, access, env, stbl, acc):
    if (pats is None):
        return acc
    else:
        return xar_cpp_pat_collect_vec_binds(tail(pats), al_wrap((idx + 1)), access, env, stbl, xar_cpp_pat_collect_binds(head(pats), ("al_at_c<" + str(idx) + ">(" + access + ")"), env, stbl, acc))

# Collect pattern variable bindings from struct/ADT fields over a bound pointer (`v->f`) or value (`v.f`), marking boxed fields.
def xar_cpp_pat_collect_struct_binds_direct(hn, fields, args, base, is_ptr, env, stbl, acc):
    if ((fields is None) or (args is None)):
        return acc
    else:
        fraw = str(head(fields))
        facc = xar_cpp_field_access(base, is_ptr, fraw, xar_cpp_stbl_kw(stbl))
        p = head(args)
        acc2 = (
            cons([p, facc, xar_cpp_pat_field_boxed_p(hn, fraw, env, stbl)], acc)
            if (symbolp(p) and
                (not al_equal(str(p), "_")) and
                (not al_equal(str(p), "nil")) and
                (not al_equal(str(p), "t")) and
                (not al_truthy(xar_cpp_keyword_sym_p(str(p)))) and
                (not al_truthy(xar_adt_zero_field_in_p(p, env, stbl))))
            else xar_cpp_pat_collect_binds(p, facc, env, stbl, acc)
        )
        return xar_cpp_pat_collect_struct_binds_direct(hn, tail(fields), tail(args), base, is_ptr, env, stbl, acc2)

# Walk a `match` pattern and accumulate `#(var access-expr is-boxed)` triples for every non-wildcard pattern variable.
def xar_cpp_pat_collect_binds(pat, access, env, stbl, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or f64p(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        nm = str(pat)
        if (al_equal(nm, "_") or
            al_equal(nm, "nil") or
            al_equal(nm, "t") or
            al_truthy(xar_cpp_keyword_sym_p(nm)) or
            al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))):
            return acc
        else:
            return cons([pat, access, None], acc)
    elif (not pairp(pat)):
        return acc
    elif (symbolp(head(pat)) and
        (al_eq(head(pat), sym("quote")) or
            al_eq(head(pat), sym("__xa_vec_lit")) or
            al_eq(head(pat), sym("or")))):
        return acc
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if (al_equal(hn, "cons") and al_num_eq(xar_proper_list_len(args), 2)):
            return xar_cpp_pat_collect_binds(head(tail(args)), ("al_tail(" + access + ")"), env, stbl, xar_cpp_pat_collect_binds(head(args), ("al_head(" + access + ")"), env, stbl, acc))
        elif al_equal(hn, "list"):
            return xar_cpp_pat_collect_list_binds(args, access, env, stbl, acc)
        elif al_equal(hn, "vec"):
            return xar_cpp_pat_collect_vec_binds(args, 0, access, env, stbl, acc)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            sname = xar_cpp_pat_struct_name(hn, access, env, stbl, xar_cpp_stbl_kw(stbl))
            is_single = xar_cpp_single_adt_p(hn, env, stbl)
            direct = (xar_cpp_scrut_is_struct_p(access, sname, stbl) if al_truthy(is_single) else None)
            use_std = xar_cpp_scrut_is_variant_p(access, hn, env, stbl)
            base = (access if al_truthy(direct) else (("(*std::get_if<" + sname + ">(&" + access + "))") if al_truthy(use_std) else ("(*al_get_if<" + sname + ">(" + access + "))")))
            return xar_cpp_pat_collect_struct_binds_direct(hn, xar_stbl_get_fields_in(hn, env, stbl), args, base, None, env, stbl, acc)
        else:
            return acc
    else:
        return acc

# Test whether raw symbol name starts with `_` (intentional unused binder convention) so C++20 emits `[[maybe_unused]]`.
def xar_cpp_under_prefixed_p(sym_2):
    return (
        (lambda s: (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 95))))(str(sym_2))
        if symbolp(sym_2)
        else None
    )

# Emit pattern variable bindings for a C++20 `match` arm, unwrapping `AlBox<std::variant<...>>` via `al_unbox` and respecting `setq` mutability and `[[maybe_unused]]`.
def xar_cpp_emit_pat_binds(bnds, lvl, env, stbl, body_refs, acc):
    if (bnds is None):
        return (env, stbl, bytes_concat(reverse(acc)))
    else:
        b = head(bnds)
        sym_2 = al_at(b, 0)
        rhs0 = al_at(b, 1)
        is_box = al_at(b, 2)
        rhs = (("al_unbox(" + rhs0 + ")") if al_truthy(is_box) else rhs0)
        pad = xar_cpp_indent(lvl)
        is_mut = xar_cpp_sym_mut_in_p(sym_2, stbl)
        is_unused = al_or(
            xar_cpp_under_prefixed_p(sym_2),
            lambda: (
                al_bool((not (body_refs is None))) and
                (symbolp(sym_2) and al_bool((not (str(sym_2) in body_refs))))
            )
        )
        mu_pfx = ("[[maybe_unused]] " if al_truthy(is_unused) else "")
        c_pfx = ("" if al_truthy(is_mut) else "const ")
        nm, env2 = xar_cpp_env_alloc(sym_2, env)
        stbl2 = (
            map_put(stbl, ("__cpp_ltype_" + nm), "AlBox<>")
            if (al_truthy(is_box) and (not (stbl is None)))
            else stbl
        )
        return xar_cpp_emit_pat_binds(tail(bnds), lvl, env2, stbl2, body_refs, cons((pad + mu_pfx + c_pfx + "auto " + nm + " = " + rhs + ";\n"), acc))

# Inspect whether a top-level `match` pattern is a direct struct or ADT variant pattern for `std::get_if`/`al_get_if`.
def xar_cpp_match_struct_pat_info(pat, scrut, env, stbl):
    kw = xar_cpp_stbl_kw(stbl)
    if (symbolp(pat) and al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))):
        hn = str(pat)
        sname = xar_cpp_pat_struct_name(hn, scrut, env, stbl, kw)
        is_single = xar_cpp_single_adt_p(hn, env, stbl)
        direct = (xar_cpp_scrut_is_struct_p(scrut, sname, stbl) if al_truthy(is_single) else None)
        use_std = xar_cpp_scrut_is_variant_p(scrut, hn, env, stbl)
        return (True, hn, sname, None, None, direct, use_std)
    elif (pairp(pat) and symbolp(head(pat)) and al_truthy(xar_stbl_has_in_p(str(head(pat)), env, stbl))):
        hn = str(head(pat))
        sname = xar_cpp_pat_struct_name(hn, scrut, env, stbl, kw)
        fields = xar_stbl_get_fields_in(hn, env, stbl)
        is_single = xar_cpp_single_adt_p(hn, env, stbl)
        direct = (xar_cpp_scrut_is_struct_p(scrut, sname, stbl) if al_truthy(is_single) else None)
        use_std = xar_cpp_scrut_is_variant_p(scrut, hn, env, stbl)
        return (True, hn, sname, fields, tail(pat), direct, use_std)
    else:
        return (None, None, None, None, None, None, None)

# Non-truncating whitespace flattener for inline C++20 guard lambdas that preserves spaces inside string literals.
def xar_cpp_flatten_ws_loop(s, i, n, seg, in_str, esc, in_ws, acc):
    if (i >= n):
        acc2 = (cons(al_sub(s, seg, i), acc) if ((not al_truthy(in_ws)) and (i > seg)) else acc)
        acc3 = (tail(acc2) if (pairp(acc2) and al_equal(head(acc2), " ")) else acc2)
        return bytes_concat(reverse(acc3))
    else:
        cc = al_at(s, i)
        if al_truthy(in_str):
            if al_truthy(esc):
                return xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, seg, True, None, None, acc)
            elif al_num_eq(cc, 92):
                return xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, seg, True, True, None, acc)
            elif al_num_eq(cc, 34):
                return xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, seg, None, None, None, acc)
            else:
                return xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, seg, True, None, None, acc)
        elif al_num_eq(cc, 34):
            return xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, seg, True, None, None, acc)
        elif (al_num_eq(cc, 10) or al_num_eq(cc, 13)):
            acc2 = (cons(al_sub(s, seg, i), acc) if ((not al_truthy(in_ws)) and (i > seg)) else acc)
            acc3 = (acc2 if (al_truthy(in_ws) or (acc2 is None)) else cons(" ", acc2))
            return xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), None, None, True, acc3)
        elif (al_truthy(in_ws) and (al_num_eq(cc, 32) or al_num_eq(cc, 9))):
            return xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), None, None, True, acc)
        else:
            return xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, (i if al_truthy(in_ws) else seg), None, None, None, acc)

# Flatten multi-line C++20 statements onto a single line without any length truncation.
def xar_cpp_flatten_ws(s):
    return xar_cpp_flatten_ws_loop(s, 0, al_len(s), 0, None, None, True, None)

# Render a `:when` guard expression with pattern bindings available inside a non-truncating C++20 IIFE predicate.
def xar_cpp_render_guard_with_binds(guard, bnds, env, stbl):
    if (bnds is None):
        return xar_cpp_render_cond(guard, env, stbl)
    else:
        grefs = xar_cpp_collect_form_refs(guard, {})
        cap = xar_cpp_cap_ref(stbl)
        stbl_in = xar_cpp_stbl_in_fn(stbl)
        env2, stbl2, bnd_s = xar_cpp_emit_pat_binds(bnds, 0, env, stbl_in, grefs, None)
        gstr = xar_cpp_render_cond(guard, env2, stbl2)
        return (cap + "() -> bool { " + xar_cpp_flatten_ws(bnd_s) + " return " + gstr + "; }()")

# Emit a C++20 fallback statement when a `match`, `cond`, or `if` block ends without matching in return mode.
def xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, _multi_ret):
    pad = xar_cpp_indent(lvl)
    rty0 = (None if (stbl is None) else stbl.get("__cpp_cur_ret_ty"))
    rty = xar_cpp_resolve_alias(rty0, env, stbl)
    if al_equal(mode, "void"):
        return ""
    elif (stringp(rty) and al_truthy(string_eq_at(rty, 0, "std::optional<"))):
        return (pad + "return std::nullopt;\n")
    elif (stringp(rty) and al_equal(rty, "bool")):
        return (pad + "return false;\n")
    elif al_equal(mode, "ret-typed"):
        return (pad + "return {};\n")
    else:
        return (pad + "return nullptr;\n")

# Emit C++20 `if` arms for expanded alternatives of a guarded `(or ...)` pattern.
def xar_cpp_render_match_or_guarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, first, is_adt, multi_ret, done_var, prev_conds, acc):
    if (alts is None):
        acc2 = (acc if al_truthy(first) else cons((xar_cpp_indent(lvl) + "}\n"), acc))
        return xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, acc2)
    else:
        pat = head(alts)
        is_wild = (True if al_eq(pat, sym("_")) else (al_eq(pat, True) if al_truthy(is_adt) else None))
        cond_base = ("true" if al_truthy(is_wild) else xar_cpp_pat_cond(pat, scrut, env, stbl))
        base_true = al_equal(cond_base, "true")
        pad = xar_cpp_indent(lvl)
        bnds = (
            None
            if al_truthy(is_wild)
            else reverse(xar_cpp_pat_collect_binds(pat, scrut, env, stbl, None))
        )
        brefs = xar_cpp_collect_form_refs(body, {})
        env2, stbl2, bnd_s = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, stbl, brefs, None)
        gstr = xar_cpp_render_guard_with_binds(guard, bnds, env, stbl)
        c1 = (gstr if al_truthy(base_true) else (cond_base + " && " + gstr))
        c2 = xar_prepend_prev_negs(prev_conds, c1, "go")
        c3 = (c2 if (done_var is None) else ("!" + done_var + " && (" + c2 + ")"))
        cond_s = xar_indent_cont(c3, pad)
        mark = ("" if (done_var is None) else (xar_cpp_indent(al_wrap((lvl + 1))) + done_var + " = true;\n"))
        bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl2, multi_ret, None)
        hdr = (pad + ("if (" if al_truthy(first) else "} else if (") + cond_s + ") {\n")
        return xar_cpp_render_match_or_guarded(scrut, tail(alts), guard, body, rem, mode, lvl, env, stbl, None, is_adt, multi_ret, done_var, cons(cond_base, prev_conds), cons(bstr, cons(mark, cons(bnd_s, cons(hdr, acc)))))

# Check whether any clause in a `match` clause list carries a `:when` guard (used to add `done` flag in void mode).
def xar_cpp_match_has_guard_p(clauses):
    if (clauses is None):
        return None
    elif (not pairp(head(clauses))):
        return xar_cpp_match_has_guard_p(tail(clauses))
    else:
        _p, has_g, _g, _b = xar_split_match_clause(head(clauses))
        if al_truthy(has_g):
            return True
        else:
            return xar_cpp_match_has_guard_p(tail(clauses))

# Emit sequential C++20 `if` blocks for `match` clauses using `std::get_if<...>(&scrut)` / `al_get_if<...>(scrut)`.
def xar_cpp_render_match_clauses_loop(scrut, clauses, mode, lvl, env, stbl, is_adt, multi_ret, done_var, acc):
    if (clauses is None):
        return bytes_concat(reverse(cons(xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret), acc)))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, acc)
        else:
            pat, has_g, guard, raw_body = xar_split_match_clause(cl)
            body = ([None] if (raw_body is None) else raw_body)
            if al_truthy(xar_pat_has_or_binds_in_p(pat, env, stbl)):
                alts = xar_pat_expand_ors_in(pat, env, stbl)
                if al_truthy(has_g):
                    return xar_cpp_render_match_or_guarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, True, is_adt, multi_ret, done_var, None, acc)
                else:
                    return xar_cpp_render_match_clauses_loop(scrut, xar_or_plain_clauses(alts, body, rem), mode, lvl, env, stbl, is_adt, multi_ret, done_var, acc)
            else:
                is_wild = (True if al_eq(pat, sym("_")) else (al_eq(pat, True) if al_truthy(is_adt) else None))
                pad = xar_cpp_indent(lvl)
                pad1 = xar_cpp_indent(al_wrap((lvl + 1)))
                pad2 = xar_cpp_indent(al_wrap((lvl + 2)))
                mark1 = ("" if (done_var is None) else (pad1 + done_var + " = true;\n"))
                mark2 = ("" if (done_var is None) else (pad2 + done_var + " = true;\n"))
                done_pfx = ("" if (done_var is None) else ("!" + done_var + " && "))
                brefs = ({} if al_truthy(is_wild) else (xar_cpp_collect_form_refs(guard, xar_cpp_collect_form_refs(body, {})) if al_truthy(has_g) else xar_cpp_collect_form_refs(body, {})))
                is_sp, sp_hn, sname, fields, pargs, direct, use_std = (
    (None, None, None, None, None, None, None)
    if al_truthy(is_wild)
    else xar_cpp_match_struct_pat_info(pat, scrut, env, stbl)
)
                if al_truthy(is_sp):
                    if al_truthy(direct):
                        sub_conds = xar_cpp_pat_struct_fields_direct(fields, pargs, scrut, None, env, stbl, None)
                        bnds = reverse(xar_cpp_pat_collect_struct_binds_direct(sp_hn, fields, pargs, scrut, None, env, stbl, None))
                        if ((sub_conds is None) and (not al_truthy(has_g)) and (done_var is None)):
                            env2, stbl2, bs0 = xar_cpp_emit_pat_binds(bnds, lvl, env, stbl, brefs, None)
                            b0 = xar_cpp_render_stmts(body, mode, lvl, env2, stbl2, multi_ret, None)
                            return bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                        else:
                            sub_c = ("true" if (sub_conds is None) else string_join(sub_conds, " && "))
                            full_c = (sub_c if (done_var is None) else (("!" + done_var) if al_equal(sub_c, "true") else ("!" + done_var + " && (" + sub_c + ")")))
                            env2, stbl2, bnd_s = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, stbl, brefs, None)
                            inner = (
                                (
                                    lambda gstr:
                                        (
                                            lambda bstr:
                                                (bnd_s + pad1 + "if (" + gstr + ") {\n" + mark2 + bstr + pad1 + "}\n")
                                        )(xar_cpp_render_stmts(body, mode, al_wrap((lvl + 2)), env2, stbl2, multi_ret, None))
                                )(xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(guard, env2, stbl2)), pad1))
                                if al_truthy(has_g)
                                else (bnd_s + mark1 + xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl2, multi_ret, None))
                            )
                            blk = (pad + "if (" + xar_indent_cont(full_c, pad) + ") {\n" + inner + pad + "}\n")
                            return xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, cons(blk, acc))
                    else:
                        sv, env_s = xar_cpp_env_alloc(sym("xar_v"), env)
                        get_call = (
                            ("std::get_if<" + sname + ">(&" + scrut + ")")
                            if al_truthy(use_std)
                            else ("al_get_if<" + sname + ">(" + scrut + ")")
                        )
                        sub_conds = xar_cpp_pat_struct_fields_direct(fields, pargs, sv, True, env, stbl, None)
                        bnds = reverse(xar_cpp_pat_collect_struct_binds_direct(sp_hn, fields, pargs, sv, True, env, stbl, None))
                        need_void = (al_bool((sub_conds is None)) and al_bool((bnds is None)))
                        cond_tail = ("" if ((done_var is None) and (sub_conds is None)) else (("; !" + done_var + " && " + sv + " != nullptr") if (sub_conds is None) else ("; " + done_pfx + sv + " != nullptr && " + (head(sub_conds) if (tail(sub_conds) is None) else ("(" + string_join(sub_conds, " && ") + ")")))))
                        hdr = (pad + "if (const auto* " + sv + " = " + get_call + cond_tail + ") {\n")
                        env2, stbl2, bnd_s = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env_s, stbl, brefs, None)
                        vvoid = ((pad1 + "(void)" + sv + ";\n") if al_truthy(need_void) else "")
                        inner = (
                            (
                                lambda gstr:
                                    (
                                        lambda bstr:
                                            (vvoid + bnd_s + pad1 + "if (" + gstr + ") {\n" + mark2 + bstr + pad1 + "}\n")
                                    )(xar_cpp_render_stmts(body, mode, al_wrap((lvl + 2)), env2, stbl2, multi_ret, None))
                            )(xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(guard, env2, stbl2)), pad1))
                            if al_truthy(has_g)
                            else (vvoid + bnd_s + mark1 + xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl2, multi_ret, None))
                        )
                        blk = (hdr + inner + pad + "}\n")
                        return xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, cons(blk, acc))
                else:
                    cond_base = ("true" if al_truthy(is_wild) else xar_cpp_pat_cond(pat, scrut, env, stbl))
                    base_true = al_equal(cond_base, "true")
                    bnds = (
                        None
                        if al_truthy(is_wild)
                        else reverse(xar_cpp_pat_collect_binds(pat, scrut, env, stbl, None))
                    )
                    if (al_truthy(base_true) and (not al_truthy(has_g)) and (done_var is None)):
                        env2, stbl2, bs0 = xar_cpp_emit_pat_binds(bnds, lvl, env, stbl, brefs, None)
                        b0 = xar_cpp_render_stmts(body, mode, lvl, env2, stbl2, multi_ret, None)
                        return bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                    elif (al_truthy(base_true) and (not al_truthy(has_g))):
                        env2, stbl2, bnd_s = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, stbl, brefs, None)
                        bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl2, multi_ret, None)
                        blk = (pad + "if (!" + done_var + ") {\n" + bnd_s + mark1 + bstr + pad + "}\n")
                        return bytes_concat(reverse(cons(blk, acc)))
                    elif al_truthy(base_true):
                        env2, stbl2, bnd_s = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, stbl, brefs, None)
                        gstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(guard, env2, stbl2)), pad1)
                        bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 2)), env2, stbl2, multi_ret, None)
                        blk = (
                            (pad + "{\n" + bnd_s + pad1 + "if (" + gstr + ") {\n" + bstr + pad1 + "}\n" + pad + "}\n")
                            if (done_var is None)
                            else (pad + "if (!" + done_var + ") {\n" + bnd_s + pad1 + "if (" + gstr + ") {\n" + mark2 + bstr + pad1 + "}\n" + pad + "}\n")
                        )
                        return xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, cons(blk, acc))
                    else:
                        full_c = (cond_base if (done_var is None) else ("!" + done_var + " && (" + cond_base + ")"))
                        env2, stbl2, bnd_s = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, stbl, brefs, None)
                        inner = (
                            (
                                lambda gstr:
                                    (
                                        lambda bstr:
                                            (bnd_s + pad1 + "if (" + gstr + ") {\n" + mark2 + bstr + pad1 + "}\n")
                                    )(xar_cpp_render_stmts(body, mode, al_wrap((lvl + 2)), env2, stbl2, multi_ret, None))
                            )(xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(guard, env2, stbl2)), pad1))
                            if al_truthy(has_g)
                            else (bnd_s + mark1 + xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl2, multi_ret, None))
                        )
                        blk = (pad + "if (" + xar_indent_cont(xar_cpp_strip_outer_parens(full_c), pad) + ") {\n" + inner + pad + "}\n")
                        return xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, cons(blk, acc))

# Emit all clauses for a C++20 `match` statement, introducing a `done` flag when in void mode.
def xar_cpp_render_match_clauses(scrut, clauses, mode, lvl, env, stbl, is_adt, multi_ret):
    if (al_equal(mode, "void") and
        (pairp(tail(clauses)) or al_truthy(xar_cpp_match_has_guard_p(clauses)))):
        dv, env2 = xar_cpp_env_alloc(sym("xar_mdone"), env)
        return (xar_cpp_indent(lvl) + "bool " + dv + " = false;\n" + xar_cpp_render_match_clauses_loop(scrut, clauses, mode, lvl, env2, stbl, is_adt, multi_ret, dv, None))
    else:
        return xar_cpp_render_match_clauses_loop(scrut, clauses, mode, lvl, env, stbl, is_adt, multi_ret, None, None)

# Pre-scan an AST body once to collect every `(setq sym ...)` target symbol string into a HAMT map for O(1) mutability checks.
def xar_cpp_collect_muts(forms, acc):
    if (not pairp(forms)):
        return acc
    else:
        a = head(forms)
        if symbolp(a):
            if (al_eq(a, sym("quote")) or al_eq(a, sym("quasiquote"))):
                return acc
            elif (al_eq(a, sym("setq")) and pairp(tail(forms)) and symbolp(head(tail(forms)))):
                s = str(head(tail(forms)))
                acc1 = (acc if (s in acc) else map_put(acc, s, True))
                return xar_cpp_collect_muts(tail(tail(forms)), acc1)
            else:
                return xar_cpp_collect_muts(tail(forms), acc)
        elif pairp(a):
            return xar_cpp_collect_muts(tail(forms), xar_cpp_collect_muts(a, acc))
        else:
            return xar_cpp_collect_muts(tail(forms), acc)

# O(1) mutability lookup against the function body's pre-scanned `setq` target map stored in `stbl`.
def xar_cpp_sym_mut_in_p(sym_2, stbl):
    return (
        (
            (lambda m: (al_bool((not (m is None))) and al_bool((str(sym_2) in m))))(stbl.get("__cpp_muts"))
            if (not (stbl is None))
            else None
        )
        if symbolp(sym_2)
        else None
    )

# Emit a rendered C++20 expression as a `return expr;` statement or a void statement.
def xar_cpp_emit_ret_str(s, mode, lvl, _multi_ret):
    pad = xar_cpp_indent(lvl)
    s2 = xar_indent_cont(s, pad)
    if al_equal(mode, "void"):
        return (pad + "(void)(" + s2 + ");\n")
    else:
        return (pad + "return " + s2 + ";\n")

# Format a single C++20 local binding, widening mutable `nullptr` to `AlVal` and marking `_`-prefixed bindings `[[maybe_unused]]`.
def xar_cpp_emit_let_line(nm, rstr, ty_s, is_mut, is_u, is_unused, pad):
    r2 = xar_indent_cont(rstr, pad)
    mu_pfx = ("[[maybe_unused]] " if al_truthy(is_unused) else "")
    c_pfx = ("" if al_truthy(is_mut) else "const ")
    ucmt = (" // !unique" if al_truthy(is_u) else "")
    if al_equal(nm, "_"):
        return (pad + "(void)(" + r2 + ");" + ucmt + "\n")
    elif (not (ty_s is None)):
        return (pad + mu_pfx + c_pfx + ty_s + " " + nm + " = " + r2 + ";" + ucmt + "\n")
    elif (al_truthy(is_mut) and al_equal(rstr, "nullptr")):
        return (pad + mu_pfx + "AlVal " + nm + " = nullptr;" + ucmt + "\n")
    else:
        return (pad + mu_pfx + c_pfx + "auto " + nm + " = " + r2 + ";" + ucmt + "\n")

# Check whether an expression is a call to a prescanned `-> (? T)` function so unannotated `let` bindings track `std::optional<>` for narrowing.
def xar_cpp_expr_is_opt_call_p(e, env, stbl):
    if ((stbl is None) or (not (pairp(e) and symbolp(head(e))))):
        return None
    else:
        ofns = stbl.get("__cpp_fn_opt")
        if (ofns is None):
            return None
        else:
            hn = str(head(e))
            cm = xar_env_curmod(env)
            low = string_downcase(hn)
            return (
                (al_bool((not (cm is None))) and al_bool(((cm + "/" + low) in ofns))) or
                al_bool((low in ofns))
            )

# Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh C++20 names.
def xar_cpp_let_prep_loop(bnds, _body, outer_env, env, stbl, acc):
    if (bnds is None):
        return (reverse(acc), env, stbl)
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        sym_2, has_ty, ty = xar_split_let_lhs(lhs)
        ty_s = (xar_cpp_render_type(ty, xar_env_kw(env), outer_env, stbl) if al_truthy(has_ty) else None)
        rstr = (
            xar_cpp_render_typed_expr(rhs, ty_s, outer_env, stbl)
            if (not (ty_s is None))
            else xar_cpp_render_expr(rhs, outer_env, stbl)
        )
        is_mut = xar_cpp_sym_mut_in_p(sym_2, stbl)
        is_u = (xar_ty_is_unique_p(ty) if al_truthy(has_ty) else None)
        is_unused = xar_cpp_under_prefixed_p(sym_2)
        is_bx = (xar_cpp_expr_is_boxed_p(rhs, outer_env, stbl) if (ty_s is None) else None)
        is_opt = (
            (xar_cpp_expr_is_opt_call_p(rhs, outer_env, stbl) if (not al_truthy(is_bx)) else None)
            if (ty_s is None)
            else None
        )
        is_lst = (
            xar_cpp_alien_ty_is_list_p(ty, outer_env, stbl)
            if al_truthy(has_ty)
            else xar_cpp_expr_is_list_p(rhs, outer_env, stbl)
        )
        nm, env2 = xar_cpp_env_alloc_wild(sym_2, env)
        stbl1 = (map_put(stbl, ("__cpp_ltype_" + nm), ty_s) if ((not al_equal(nm, "_")) and stringp(ty_s) and (not (stbl is None))) else (map_put(stbl, ("__cpp_ltype_" + nm), "AlBox<>") if ((not al_equal(nm, "_")) and al_truthy(is_bx) and (not (stbl is None))) else (map_put(stbl, ("__cpp_ltype_" + nm), "std::optional<>") if ((not al_equal(nm, "_")) and al_truthy(is_opt) and (not (stbl is None))) else stbl)))
        stbl2 = (
            map_put(stbl1, ("__cpp_is_list_" + nm), True)
            if ((not al_equal(nm, "_")) and al_truthy(is_lst) and (not (stbl1 is None)))
            else stbl1
        )
        return xar_cpp_let_prep_loop(tail(bnds), _body, outer_env, env2, stbl2, cons([nm, rstr, ty_s, is_mut, is_u, is_unused], acc))

# Emit prepared `let`/`par-let` variable declarations at the requested C++20 indentation level.
def xar_cpp_emit_let_bnds(pbnds, lvl, acc):
    if (pbnds is None):
        return bytes_concat(reverse(acc))
    else:
        b = head(pbnds)
        line = xar_cpp_emit_let_line(al_at(b, 0), al_at(b, 1), al_at(b, 2), al_at(b, 3), al_at(b, 4), al_at(b, 5), xar_cpp_indent(lvl))
        return xar_cpp_emit_let_bnds(tail(pbnds), lvl, cons(line, acc))

# Emit sequential `let*` bindings in C++20, extending the lexical scope and local type table after each binding.
def xar_cpp_letstar_emit_loop(bnds, _body, lvl, env, stbl, acc):
    if (bnds is None):
        return (env, stbl, bytes_concat(reverse(acc)))
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        sym_2, has_ty, ty = xar_split_let_lhs(lhs)
        ty_s = (xar_cpp_render_type(ty, xar_env_kw(env), env, stbl) if al_truthy(has_ty) else None)
        rstr = (
            xar_cpp_render_typed_expr(rhs, ty_s, env, stbl)
            if (not (ty_s is None))
            else xar_cpp_render_expr(rhs, env, stbl)
        )
        is_mut = xar_cpp_sym_mut_in_p(sym_2, stbl)
        is_u = (xar_ty_is_unique_p(ty) if al_truthy(has_ty) else None)
        is_unused = xar_cpp_under_prefixed_p(sym_2)
        is_bx = (xar_cpp_expr_is_boxed_p(rhs, env, stbl) if (ty_s is None) else None)
        is_opt = (
            (xar_cpp_expr_is_opt_call_p(rhs, env, stbl) if (not al_truthy(is_bx)) else None)
            if (ty_s is None)
            else None
        )
        is_lst = (
            xar_cpp_alien_ty_is_list_p(ty, env, stbl)
            if al_truthy(has_ty)
            else xar_cpp_expr_is_list_p(rhs, env, stbl)
        )
        nm, env2 = xar_cpp_env_alloc_wild(sym_2, env)
        stbl1 = (map_put(stbl, ("__cpp_ltype_" + nm), ty_s) if ((not al_equal(nm, "_")) and stringp(ty_s) and (not (stbl is None))) else (map_put(stbl, ("__cpp_ltype_" + nm), "AlBox<>") if ((not al_equal(nm, "_")) and al_truthy(is_bx) and (not (stbl is None))) else (map_put(stbl, ("__cpp_ltype_" + nm), "std::optional<>") if ((not al_equal(nm, "_")) and al_truthy(is_opt) and (not (stbl is None))) else stbl)))
        stbl2 = (
            map_put(stbl1, ("__cpp_is_list_" + nm), True)
            if ((not al_equal(nm, "_")) and al_truthy(is_lst) and (not (stbl1 is None)))
            else stbl1
        )
        line = xar_cpp_emit_let_line(nm, rstr, ty_s, is_mut, is_u, is_unused, xar_cpp_indent(lvl))
        return xar_cpp_letstar_emit_loop(tail(bnds), _body, lvl, env2, stbl2, cons(line, acc))

# Allocate unique C++20 target variable names for `mv-let`/`bind` structured bindings, tracking mutability and discarded `_` slots.
def xar_cpp_mvlet_bind_loop(vars, env, stbl, acc_n, acc_m, acc_u, acc_disc):
    if (vars is None):
        return (reverse(acc_n), reverse(acc_m), reverse(acc_u), reverse(acc_disc), env)
    else:
        sym_2, _ht, _ty = xar_split_let_lhs(head(vars))
        is_wild = (symbolp(sym_2) and al_equal(str(sym_2), "_"))
        alloc_sym = (sym("xar_unused") if al_truthy(is_wild) else sym_2)
        is_mut = (xar_cpp_sym_mut_in_p(sym_2, stbl) if (not al_truthy(is_wild)) else None)
        is_un = (is_wild if al_truthy(is_wild) else xar_cpp_under_prefixed_p(sym_2))
        nm, env2 = xar_cpp_env_alloc(alloc_sym, env)
        return xar_cpp_mvlet_bind_loop(tail(vars), env2, stbl, cons(nm, acc_n), cons(is_mut, acc_m), cons(is_un, acc_u), (cons(nm, acc_disc) if al_truthy(is_wild) else acc_disc))

# Check whether any boolean in a list is truthy.
def xar_cpp_any_true_p(xs):
    if (xs is None):
        return None
    elif al_truthy(head(xs)):
        return True
    else:
        return xar_cpp_any_true_p(tail(xs))

# Emit `(void)nm;` suppression lines for discarded `_` structured-binding slots so `-Werror=unused-variable` never triggers.
def xar_cpp_emit_void_lines(nms, pad, acc):
    if (nms is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_cpp_emit_void_lines(tail(nms), pad, cons((pad + "(void)" + head(nms) + ";\n"), acc))

# Emit individual `const auto v = e;` (or `auto v = e;`) bindings when `mv-let`/`bind` unpacks a direct `(values ...)` producer, evaluating any surplus values for side effects.
def xar_cpp_emit_mvlet_direct(nms, muts, unuses, vars, exprs, pad, acc):
    if (exprs is None):
        return bytes_concat(reverse(acc))
    elif (nms is None):
        return xar_cpp_emit_mvlet_direct(None, None, None, None, tail(exprs), pad, cons((pad + "(void)(" + xar_indent_cont(head(exprs), pad) + ");\n"), acc))
    else:
        sym_2, _ht, _ty = xar_split_let_lhs(head(vars))
        is_wild = (symbolp(sym_2) and al_equal(str(sym_2), "_"))
        e2 = xar_indent_cont(head(exprs), pad)
        line = (
            (pad + "(void)(" + e2 + ");\n")
            if al_truthy(is_wild)
            else (
                lambda mu, cp:
                    (
                        (pad + mu + "AlVal " + head(nms) + " = nullptr;\n")
                        if (al_truthy(head(muts)) and al_equal(head(exprs), "nullptr"))
                        else (pad + mu + cp + "auto " + head(nms) + " = " + e2 + ";\n")
                    )
            )(("[[maybe_unused]] " if al_truthy(head(unuses)) else ""), ("" if al_truthy(head(muts)) else "const "))
        )
        return xar_cpp_emit_mvlet_direct(tail(nms), tail(muts), tail(unuses), tail(vars), tail(exprs), pad, cons(line, acc))

# Test whether `prod` is a scalar literal that can never evaluate to a multi-value `std::tuple`.
def xar_cpp_scalar_lit_p(prod):
    return (
        al_bool((prod is None)) or
        (al_eq(prod, True) or (numberp(prod) or (f64p(prod) or stringp(prod))))
    )

# Emit a C++20 `bind`/`mv-let` binding: 1-var `bind` unwraps `std::tuple` via `al_first_val` while passing scalars through, direct bindings for `(values ...)`, or structured binding with `setq` mutability.
def xar_cpp_emit_mvlet(vars, prod, lvl, env, stbl):
    pad = xar_cpp_indent(lvl)
    if ((vars is None) or (not al_truthy(xar_proper_list_p(vars)))):
        return (env, stbl, xar_cpp_emit_ret_str(xar_cpp_render_expr(prod, env, stbl), "void", lvl, None))
    elif (tail(vars) is None):
        sym_2, has_ty, ty = xar_split_let_lhs(head(vars))
        ty_s = (xar_cpp_render_type(ty, xar_env_kw(env), env, stbl) if al_truthy(has_ty) else None)
        is_mut = xar_cpp_sym_mut_in_p(sym_2, stbl)
        is_u = (xar_ty_is_unique_p(ty) if al_truthy(has_ty) else None)
        is_un = xar_cpp_under_prefixed_p(sym_2)
        nm, env2 = xar_cpp_env_alloc_wild(sym_2, env)
        stbl2 = (
            map_put(stbl, ("__cpp_ltype_" + nm), ty_s)
            if ((not al_equal(nm, "_")) and stringp(ty_s) and (not (stbl is None)))
            else stbl
        )
        if (pairp(prod) and symbolp(head(prod)) and al_eq(head(prod), sym("values"))):
            vargs = tail(prod)
            e0 = ((
                xar_cpp_render_typed_expr(head(vargs), ty_s, env, stbl)
                if (not (ty_s is None))
                else xar_cpp_render_expr(head(vargs), env, stbl)
            ) if pairp(vargs) else (xar_cpp_render_typed_expr(None, ty_s, env, stbl) if (not (ty_s is None)) else "nullptr"))
            extras = (
                xar_cpp_emit_mvlet_direct(None, None, None, None, xar_cpp_render_expr_list(tail(vargs), env, stbl, None), pad, None)
                if (pairp(vargs) and pairp(tail(vargs)))
                else ""
            )
            return (env2, stbl2, (xar_cpp_emit_let_line(nm, e0, ty_s, is_mut, is_u, is_un, pad) + extras))
        else:
            rstr0 = (
                xar_cpp_render_typed_expr(prod, ty_s, env, stbl)
                if (not (ty_s is None))
                else xar_cpp_render_expr(prod, env, stbl)
            )
            no_wrap = al_or(
                xar_cpp_scalar_lit_p(prod),
                lambda: (al_equal(rstr0, "{}") or al_equal(rstr0, "std::nullopt"))
            )
            rstr = (rstr0 if al_truthy(no_wrap) else ("al_first_val(" + rstr0 + ")"))
            return (env2, stbl2, xar_cpp_emit_let_line(nm, rstr, ty_s, is_mut, is_u, is_un, pad))
    else:
        nms, muts, unuses, discs, env2 = xar_cpp_mvlet_bind_loop(vars, env, stbl, None, None, None, None)
        if (pairp(prod) and
            symbolp(head(prod)) and
            al_eq(head(prod), sym("values")) and
            (xar_proper_list_len(tail(prod)) >= xar_proper_list_len(nms))):
            return (env2, stbl, xar_cpp_emit_mvlet_direct(nms, muts, unuses, vars, xar_cpp_render_expr_list(tail(prod), env, stbl, None), pad, None))
        else:
            raw_rhs = (
                xar_cpp_render_iife_ret(prod, xar_cpp_tuple_alval_loop(xar_proper_list_len(nms), None), True, env, stbl)
                if al_truthy(xar_cpp_compound_form_p(prod))
                else xar_cpp_render_expr(prod, env, stbl)
            )
            rhs = xar_indent_cont(raw_rhs, pad)
            any_mut = xar_cpp_any_true_p(muts)
            c_pfx = ("" if al_truthy(any_mut) else "const ")
            voids = xar_cpp_emit_void_lines(discs, pad, None)
            return (env2, stbl, (pad + c_pfx + "auto [" + string_join(nms, ", ") + "] = " + rhs + ";\n" + voids))

# Check whether an outer `(...)` pair spans the entire string `s` (matching depth stays > 0 until the final byte).
def xar_cpp_wrapped_parens_loop(s, i, last, depth, in_str, esc):
    if (i >= last):
        return al_bool(al_num_eq(depth, 1))
    else:
        c = al_at(s, i)
        if al_truthy(in_str):
            if al_truthy(esc):
                return xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, True, None)
            elif al_num_eq(c, 92):
                return xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, True, True)
            elif al_num_eq(c, 34):
                return xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, None, None)
            else:
                return xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, True, None)
        elif al_num_eq(c, 34):
            return xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, True, None)
        elif al_num_eq(c, 40):
            return xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, al_wrap((depth + 1)), None, None)
        elif al_num_eq(c, 41):
            nd = al_wrap((depth - 1))
            if (nd <= 0):
                return None
            else:
                return xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, nd, None, None)
        else:
            return xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, None, None)

# Strip redundant outermost `(...)` around an `if`/`while` condition so Clang `-Werror=parentheses-equality` never triggers.
def xar_cpp_strip_outer_parens(s):
    n = al_len(s)
    if ((n >= 2) and
        al_num_eq(al_at(s, 0), 40) and
        al_num_eq(al_at(s, al_wrap((n - 1))), 41) and
        al_truthy(xar_cpp_wrapped_parens_loop(s, 1, al_wrap((n - 1)), 1, None, None))):
        return xar_cpp_strip_outer_parens(al_sub(s, 1, al_wrap((n - 1))))
    else:
        return s

# Render nested `(if ...)` trees as flat C++20 `if (...) { ... } else if (...) { ... } else { ... }` chains.
def xar_cpp_render_if_chain(tst, thn, els, mode, lvl, env, stbl, is_first, multi_ret, acc):
    pad = xar_cpp_indent(lvl)
    cstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(tst, env, stbl)), pad)
    hdr = (pad + ("if (" if al_truthy(is_first) else "} else if (") + cstr + ") {\n")
    thn_s = xar_cpp_render_stmts([thn], mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
    acc1 = cons(thn_s, cons(hdr, acc))
    if (pairp(els) and
        symbolp(head(els)) and
        al_eq(head(els), sym("if")) and
        (xar_proper_list_len(tail(els)) >= 2)):
        ea = tail(els)
        et = head(ea)
        eth = head(tail(ea))
        eel = (head(tail(tail(ea))) if pairp(tail(tail(ea))) else None)
        return xar_cpp_render_if_chain(et, eth, eel, mode, lvl, env, stbl, None, multi_ret, acc1)
    elif ((els is None) and al_equal(mode, "void")):
        return bytes_concat(reverse(cons((pad + "}\n"), acc1)))
    elif ((els is None) and al_equal(mode, "ret-typed")):
        ehdr = (pad + "} else {\n")
        return bytes_concat(
            reverse(
                cons(
                    (pad + "}\n"),
                    cons(xar_cpp_emit_nil_fallback(mode, al_wrap((lvl + 1)), env, stbl, multi_ret), cons(ehdr, acc1))
                )
            )
        )
    else:
        ehdr = (pad + "} else {\n")
        els_s = xar_cpp_render_stmts([els], mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
        return bytes_concat(reverse(cons((pad + "}\n"), cons(els_s, cons(ehdr, acc1)))))

# Render `(cond ...)` clauses as C++20 `if / else if / else` statements, preserving single-eval test-only clauses.
def xar_cpp_render_cond_chain(clauses, mode, lvl, env, stbl, is_first, multi_ret, acc):
    if (clauses is None):
        if (not al_equal(mode, "void")):
            pad = xar_cpp_indent(lvl)
            tail_2 = (
                xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret)
                if al_truthy(is_first)
                else (pad + "} else {\n" + xar_cpp_emit_nil_fallback(mode, al_wrap((lvl + 1)), env, stbl, multi_ret) + pad + "}\n")
            )
            return bytes_concat(reverse(cons(tail_2, acc)))
        elif al_truthy(is_first):
            return bytes_concat(reverse(acc))
        else:
            return bytes_concat(reverse(cons((xar_cpp_indent(lvl) + "}\n"), acc)))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_cpp_render_cond_chain(rem, mode, lvl, env, stbl, is_first, multi_ret, acc)
        else:
            tst = head(cl)
            no_body = al_bool((tail(cl) is None))
            body = ([tst] if al_truthy(no_body) else tail(cl))
            is_else = (
                (al_eq(tst, True) and al_bool((xar_env_rmap(env).get("t") is None))) or
                (pairp(tst) and (al_eq(head(tst), sym("quote")) and al_eq(head(tail(tst)), True)))
            )
            pad = xar_cpp_indent(lvl)
            if al_truthy(is_else):
                if al_truthy(is_first):
                    return bytes_concat(reverse(cons(xar_cpp_render_stmts(body, mode, lvl, env, stbl, multi_ret, None), acc)))
                else:
                    hdr = (pad + "} else {\n")
                    bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
                    return bytes_concat(reverse(cons((pad + "}\n"), cons(bstr, cons(hdr, acc)))))
            elif al_truthy(no_body):
                cv, env2 = xar_cpp_env_alloc(sym("xar_cond"), env)
                tstr = xar_indent_cont(xar_cpp_render_expr(tst, env, stbl), pad)
                tchk = (
                    ("!al_list_empty(" + cv + ")")
                    if al_truthy(xar_cpp_expr_is_list_p(tst, env, stbl))
                    else ("al_truthy(" + cv + ")")
                )
                hdr = (pad + ("if (" if al_truthy(is_first) else "} else if (") + "const auto " + cv + " = " + tstr + "; " + tchk + ") {\n")
                bstr = xar_cpp_emit_ret_str(cv, mode, al_wrap((lvl + 1)), multi_ret)
                return xar_cpp_render_cond_chain(rem, mode, lvl, env2, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))
            else:
                cstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(tst, env, stbl)), pad)
                hdr = (pad + ("if (" if al_truthy(is_first) else "} else if (") + cstr + ") {\n")
                bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
                return xar_cpp_render_cond_chain(rem, mode, lvl, env, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))

# Check whether every non-default key in a `(case ...)` clause list is a unique 64-bit integer safe for C++ `switch`.
def xar_cpp_case_keys_int_p(ks, seen):
    if (ks is None):
        return (True, seen)
    elif (not pairp(ks)):
        return (None, seen)
    elif (numberp(head(ks)) and
        (head(ks) <= 9223372036854775807) and
        (head(ks) >= -9223372036854775808) and
        (not (str(head(ks)) in seen))):
        return xar_cpp_case_keys_int_p(tail(ks), map_put(seen, str(head(ks)), True))
    else:
        return (None, seen)

# Check whether all clauses in a `(case ...)` expression can be lowered to a native C++ `switch`.
def xar_cpp_case_all_int_p(clauses, seen, has_key):
    if (clauses is None):
        return has_key
    else:
        cl = head(clauses)
        if (not pairp(cl)):
            return xar_cpp_case_all_int_p(tail(clauses), seen, has_key)
        else:
            kpat = head(cl)
            if al_truthy(xar_case_default_p(kpat)):
                return has_key
            else:
                keys = xar_case_keys(kpat)
                ok, seen2 = xar_cpp_case_keys_int_p(keys, seen)
                if al_truthy(ok):
                    return xar_cpp_case_all_int_p(tail(clauses), seen2, (has_key if al_truthy(has_key) else al_bool((not (keys is None)))))
                else:
                    return None

# Emit `case K:` labels for a list of integer keys inside a C++20 `switch` statement.
def xar_cpp_switch_case_labels(ks, pad, acc):
    if (not pairp(ks)):
        return bytes_concat(reverse(acc))
    else:
        return xar_cpp_switch_case_labels(tail(ks), pad, cons((pad + "case " + xar_cpp_int_lit(head(ks)) + ":\n"), acc))

# Split `(case ...)` clauses into non-default integer clauses and an optional default clause body.
def xar_cpp_split_case_default(clauses, acc):
    if (clauses is None):
        return (reverse(acc), None, None)
    else:
        cl = head(clauses)
        if (not pairp(cl)):
            return xar_cpp_split_case_default(tail(clauses), acc)
        elif al_truthy(xar_case_default_p(head(cl))):
            return (reverse(acc), True, ([None] if (tail(cl) is None) else tail(cl)))
        else:
            return xar_cpp_split_case_default(tail(clauses), cons(cl, acc))

# Emit C++20 `switch` `case`/`default` arms with `{ ... break; }` scoping and optional `hit-var` tracking.
def xar_cpp_render_switch_clauses_opt(clauses, mode, lvl, env, stbl, has_def, multi_ret, hit_var, emit_break_def, acc):
    if (clauses is None):
        acc2 = (cons((xar_cpp_indent(lvl) + "default: break;\n"), acc) if al_truthy(emit_break_def) else (cons(
            (xar_cpp_indent(lvl) + "default: {\n" + xar_cpp_emit_nil_fallback(mode, al_wrap((lvl + 1)), env, stbl, multi_ret) + xar_cpp_indent(lvl) + "}\n"),
            acc
        ) if ((not al_truthy(has_def)) and (not al_equal(mode, "void"))) else acc))
        return bytes_concat(reverse(acc2))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_cpp_render_switch_clauses_opt(rem, mode, lvl, env, stbl, has_def, multi_ret, hit_var, emit_break_def, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pad = xar_cpp_indent(lvl)
            pad1 = xar_cpp_indent(al_wrap((lvl + 1)))
            keys = (None if al_truthy(is_else) else xar_case_keys(kpat))
            if ((not al_truthy(is_else)) and (keys is None)):
                return xar_cpp_render_switch_clauses_opt(rem, mode, lvl, env, stbl, has_def, multi_ret, hit_var, emit_break_def, acc)
            elif (al_truthy(is_else) and al_truthy(has_def)):
                return xar_cpp_render_switch_clauses_opt(None, mode, lvl, env, stbl, has_def, multi_ret, hit_var, emit_break_def, acc)
            else:
                lbl = (
                    (pad + "default: {\n")
                    if al_truthy(is_else)
                    else (xar_cpp_switch_case_labels(keys, pad, None) + pad + "{\n")
                )
                mark = ("" if (hit_var is None) else (pad1 + hit_var + " = true;\n"))
                bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
                brk = ((pad1 + "break;\n") if al_equal(mode, "void") else "")
                arm = (lbl + mark + bstr + brk + pad + "}\n")
                return xar_cpp_render_switch_clauses_opt((None if al_truthy(is_else) else rem), mode, lvl, env, stbl, (has_def if al_truthy(has_def) else is_else), multi_ret, hit_var, emit_break_def, cons(arm, acc))

# Build an `||`-joined C++20 equality test comparing `kv` against each non-integer `case` key.
def xar_cpp_case_if_cond(kv, keys, acc):
    if (not pairp(keys)):
        return string_join(reverse(acc), " || ")
    else:
        return xar_cpp_case_if_cond(kv, tail(keys), cons(("al_equal(" + kv + ", " + xar_cpp_render_quote(head(keys)) + ")"), acc))

# Emit C++20 `if / else if / else` arms for `(case ...)` forms with symbol, string, or mixed keys.
def xar_cpp_render_case_if_clauses(kv, clauses, mode, lvl, env, stbl, is_first, multi_ret, acc):
    if (clauses is None):
        if (not al_equal(mode, "void")):
            pad = xar_cpp_indent(lvl)
            tail_2 = (
                xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret)
                if al_truthy(is_first)
                else (pad + "} else {\n" + xar_cpp_emit_nil_fallback(mode, al_wrap((lvl + 1)), env, stbl, multi_ret) + pad + "}\n")
            )
            return bytes_concat(reverse(cons(tail_2, acc)))
        elif al_truthy(is_first):
            return bytes_concat(reverse(acc))
        else:
            return bytes_concat(reverse(cons((xar_cpp_indent(lvl) + "}\n"), acc)))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_cpp_render_case_if_clauses(kv, rem, mode, lvl, env, stbl, is_first, multi_ret, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pad = xar_cpp_indent(lvl)
            keys = (None if al_truthy(is_else) else xar_case_keys(kpat))
            if ((not al_truthy(is_else)) and (keys is None)):
                return xar_cpp_render_case_if_clauses(kv, rem, mode, lvl, env, stbl, is_first, multi_ret, acc)
            elif al_truthy(is_else):
                if al_truthy(is_first):
                    return bytes_concat(reverse(cons(xar_cpp_render_stmts(body, mode, lvl, env, stbl, multi_ret, None), acc)))
                else:
                    hdr = (pad + "} else {\n")
                    bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
                    return bytes_concat(reverse(cons((pad + "}\n"), cons(bstr, cons(hdr, acc)))))
            else:
                cstr = xar_cpp_case_if_cond(kv, keys, None)
                hdr = (pad + ("if (" if al_truthy(is_first) else "} else if (") + cstr + ") {\n")
                bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
                return xar_cpp_render_case_if_clauses(kv, rem, mode, lvl, env, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))

# Check whether a `case` key expression is statically known to have a C++20 integral type (no `al_is_int` runtime guard needed).
def xar_cpp_static_int_key_p(key, kstr, env, stbl):
    if numberp(key):
        return True
    elif (symbolp(key) and (not (stbl is None))):
        lt = xar_cpp_resolve_alias(stbl.get(("__cpp_ltype_" + kstr)), env, stbl)
        return (
            al_equal(lt, "int64_t") or
            (
                al_equal(lt, "int32_t") or
                (al_equal(lt, "uint32_t") or (al_equal(lt, "uint64_t") or al_equal(lt, "uint8_t")))
            )
        )
    else:
        return None

# Render `(case ...)` as a native C++20 `switch` for integer keys (guarded by `al_is_int` on dynamic `AlVal` keys) or `if`/`else if`.
def xar_cpp_render_case_stmt(key, clauses, mode, lvl, env, stbl, multi_ret):
    pad = xar_cpp_indent(lvl)
    pad1 = xar_cpp_indent(al_wrap((lvl + 1)))
    kstr = xar_indent_cont(xar_cpp_render_expr(key, env, stbl), pad)
    kv, env2 = xar_cpp_env_alloc(sym("xar_case_k"), env)
    if al_truthy(xar_cpp_case_all_int_p(clauses, {}, None)):
        if al_truthy(xar_cpp_static_int_key_p(key, kstr, env, stbl)):
            return (pad + "const auto " + kv + " = " + kstr + ";\n" + pad + "switch (al_int(" + kv + ")) {\n" + xar_cpp_render_switch_clauses_opt(clauses, mode, al_wrap((lvl + 1)), env2, stbl, None, multi_ret, None, None, None) + pad + "}\n")
        else:
            int_cls, has_def, def_body = xar_cpp_split_case_default(clauses, None)
            if al_equal(mode, "void"):
                if al_truthy(has_def):
                    hv, env3 = xar_cpp_env_alloc(sym("xar_case_hit"), env2)
                    return (pad + "const auto " + kv + " = " + kstr + ";\n" + pad + "bool " + hv + " = false;\n" + pad + "if (al_is_int(" + kv + ")) {\n" + pad1 + "switch (al_int(" + kv + ")) {\n" + xar_cpp_render_switch_clauses_opt(int_cls, mode, al_wrap((lvl + 2)), env3, stbl, True, multi_ret, hv, True, None) + pad1 + "}\n" + pad + "}\n" + pad + "if (!" + hv + ") {\n" + xar_cpp_render_stmts(def_body, mode, al_wrap((lvl + 1)), env3, stbl, multi_ret, None) + pad + "}\n")
                else:
                    return (pad + "const auto " + kv + " = " + kstr + ";\n" + pad + "if (al_is_int(" + kv + ")) {\n" + pad1 + "switch (al_int(" + kv + ")) {\n" + xar_cpp_render_switch_clauses_opt(int_cls, mode, al_wrap((lvl + 2)), env2, stbl, True, multi_ret, None, True, None) + pad1 + "}\n" + pad + "}\n")
            else:
                return (pad + "const auto " + kv + " = " + kstr + ";\n" + pad + "if (al_is_int(" + kv + ")) {\n" + pad1 + "switch (al_int(" + kv + ")) {\n" + xar_cpp_render_switch_clauses_opt(int_cls, mode, al_wrap((lvl + 2)), env2, stbl, True, multi_ret, None, True, None) + pad1 + "}\n" + pad + "}\n" + (
                    xar_cpp_render_stmts(def_body, mode, lvl, env2, stbl, multi_ret, None)
                    if al_truthy(has_def)
                    else xar_cpp_emit_nil_fallback(mode, lvl, env2, stbl, multi_ret)
                ))
    else:
        return (pad + "const auto " + kv + " = " + kstr + ";\n" + xar_cpp_render_case_if_clauses(kv, clauses, mode, lvl, env2, stbl, True, multi_ret, None))

# Render `(match ...)` in C++20 by binding the scrutinee once by value (`const auto`) and emitting `std::get_if`/`al_get_if` chains.
def xar_cpp_render_match_stmt(scrut, clauses, mode, lvl, env, stbl, multi_ret):
    pad = xar_cpp_indent(lvl)
    sstr = xar_indent_cont(xar_cpp_render_expr(scrut, env, stbl), pad)
    is_adt = xar_match_adt_in_p(clauses, env, stbl)
    mv, env2 = xar_cpp_env_alloc(sym("xar_m"), env)
    slt = (stbl.get(("__cpp_ltype_" + sstr)) if (symbolp(scrut) and (not (stbl is None))) else None)
    stbl1 = (map_put(stbl, ("__cpp_ltype_" + mv), slt) if stringp(slt) else stbl)
    stbl2 = (
        map_put(stbl1, ("__cpp_is_list_" + mv), True)
        if ((not (stbl1 is None)) and al_truthy(xar_cpp_expr_is_list_p(scrut, env, stbl)))
        else stbl1
    )
    mstr = xar_cpp_render_match_clauses(mv, clauses, mode, lvl, env2, stbl2, is_adt, multi_ret)
    bind_s = (
        (pad + "(void)(" + sstr + ");\n")
        if (not al_truthy(xar_str_contains_p(mstr, mv)))
        else (pad + "const auto " + mv + " = " + sstr + ";\n")
    )
    return (bind_s + mstr)

# Render `(recv-match ...)` in C++20 using `al_recv()` or `al_recv_timeout(...)`.
def xar_cpp_render_recv_match_stmt(clauses, mode, lvl, env, stbl, multi_ret):
    pcls, has_after, to_e, abody = xar_split_recv_clauses(clauses, None)
    pad = xar_cpp_indent(lvl)
    is_adt = xar_match_adt_in_p(pcls, env, stbl)
    if (not al_truthy(has_after)):
        mv, env2 = xar_cpp_env_alloc(sym("xar_msg"), env)
        return (pad + "const auto " + mv + " = al_recv(); // recv-match\n" + (
            xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret)
            if (pcls is None)
            else xar_cpp_render_match_clauses(mv, pcls, mode, lvl, env2, stbl, is_adt, multi_ret)
        ))
    else:
        msgv, env1 = xar_cpp_env_alloc(sym("xar_msg"), env)
        mv, env2 = xar_cpp_env_alloc(sym("xar_m"), env1)
        tstr = xar_cpp_render_expr(to_e, env, stbl)
        pad1 = xar_cpp_indent(al_wrap((lvl + 1)))
        astr = xar_cpp_render_stmts(abody, mode, al_wrap((lvl + 1)), env1, stbl, multi_ret, None)
        mstr = (
            xar_cpp_emit_nil_fallback(mode, al_wrap((lvl + 1)), env, stbl, multi_ret)
            if (pcls is None)
            else xar_cpp_render_match_clauses(mv, pcls, mode, al_wrap((lvl + 1)), env2, stbl, is_adt, multi_ret)
        )
        return (pad + "const auto " + msgv + " = al_recv_timeout(" + tstr + "); // recv-match\n" + pad + "if (al_is_null(" + msgv + ")) {\n" + astr + pad + "} else {\n" + ("" if (pcls is None) else (pad1 + "const auto " + mv + " = al_at_c<1>(" + msgv + ");\n")) + mstr + pad + "}\n")

# Render a sequence of Alien body forms into C++20 statements in `ret`, `ret-typed`, or `void` mode.
def xar_cpp_render_stmts(stmts, mode, lvl, env, stbl, multi_ret, acc):
    if (stmts is None):
        return bytes_concat(reverse(cons(xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret), acc)))
    else:
        cur = head(stmts)
        rem = tail(stmts)
        if pairp(rem):
            s1 = (
                (
                    lambda pad:
                        (pad + "{\n" + xar_cpp_render_stmts([cur], "void", al_wrap((lvl + 1)), env, stbl, None, None) + pad + "}\n")
                )(xar_cpp_indent(lvl))
                if al_truthy(xar_stmt_needs_block_p(cur, True))
                else xar_cpp_render_stmts([cur], "void", lvl, env, stbl, None, None)
            )
            return xar_cpp_render_stmts(rem, mode, lvl, env, stbl, multi_ret, cons(s1, acc))
        elif (pairp(cur) and symbolp(head(cur))):
            hn = str(head(cur))
            args = tail(cur)
            if al_equal(hn, "progn"):
                if (args is None):
                    return bytes_concat(reverse(cons(xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret), acc)))
                else:
                    return xar_cpp_render_stmts(args, mode, lvl, env, stbl, multi_ret, acc)
            elif al_equal(hn, "with-arena"):
                pad = xar_cpp_indent(lvl)
                cbody = ([None] if (args is None) else args)
                return bytes_concat(
                    reverse(
                        cons(
                            (pad + "// with-arena\n" + xar_cpp_render_stmts(cbody, mode, lvl, env, stbl, multi_ret, None)),
                            acc
                        )
                    )
                )
            elif (al_truthy(xar_str_eq2(hn, "let", "par-let")) and pairp(args)):
                bnds = head(args)
                body = ([None] if (tail(args) is None) else tail(args))
                is_par = al_equal(hn, "par-let")
                pad = xar_cpp_indent(lvl)
                if (not al_truthy(xar_proper_list_p(bnds))):
                    return xar_cpp_render_stmts(body, mode, lvl, env, stbl, multi_ret, acc)
                else:
                    pbnds, env2, stbl2 = xar_cpp_let_prep_loop(bnds, body, env, env, stbl, None)
                    cmt = ((pad + "// par-let\n") if al_truthy(is_par) else "")
                    bstr = (cmt + xar_cpp_emit_let_bnds(pbnds, lvl, None))
                    return xar_cpp_render_stmts(body, mode, lvl, env2, stbl2, multi_ret, cons(bstr, acc))
            elif (al_equal(hn, "let*") and pairp(args)):
                bnds = head(args)
                body = ([None] if (tail(args) is None) else tail(args))
                if (not al_truthy(xar_proper_list_p(bnds))):
                    return xar_cpp_render_stmts(body, mode, lvl, env, stbl, multi_ret, acc)
                else:
                    env2, stbl2, bstr = xar_cpp_letstar_emit_loop(bnds, body, lvl, env, stbl, None)
                    return xar_cpp_render_stmts(body, mode, lvl, env2, stbl2, multi_ret, cons(bstr, acc))
            elif (al_truthy(xar_str_eq2(hn, "mv-let", "bind")) and pairp(args) and pairp(tail(args))):
                vars = head(args)
                prod = head(tail(args))
                body = ([None] if (tail(tail(args)) is None) else tail(tail(args)))
                env2, stbl2, bstr = xar_cpp_emit_mvlet(vars, prod, lvl, env, stbl)
                return xar_cpp_render_stmts(body, mode, lvl, env2, stbl2, multi_ret, cons(bstr, acc))
            elif al_equal(hn, "if"):
                n = xar_proper_list_len(args)
                if (n < 2):
                    return bytes_concat(reverse(cons(xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret), acc)))
                else:
                    tst = head(args)
                    thn = head(tail(args))
                    els = (head(tail(tail(args))) if (n >= 3) else None)
                    s = xar_cpp_render_if_chain(tst, thn, els, mode, lvl, env, stbl, True, multi_ret, None)
                    return bytes_concat(reverse(cons(s, acc)))
            elif al_equal(hn, "cond"):
                return bytes_concat(reverse(cons(xar_cpp_render_cond_chain(args, mode, lvl, env, stbl, True, multi_ret, None), acc)))
            elif al_equal(hn, "->>"):
                return xar_cpp_render_stmts([xar_desugar_thread(args, env)], mode, lvl, env, stbl, multi_ret, acc)
            elif (al_equal(hn, "case") and pairp(args)):
                return bytes_concat(reverse(cons(xar_cpp_render_case_stmt(head(args), tail(args), mode, lvl, env, stbl, multi_ret), acc)))
            elif (al_equal(hn, "match") and pairp(args)):
                return bytes_concat(reverse(cons(xar_cpp_render_match_stmt(head(args), tail(args), mode, lvl, env, stbl, multi_ret), acc)))
            elif (al_equal(hn, "recv-match") and pairp(args)):
                return bytes_concat(reverse(cons(xar_cpp_render_recv_match_stmt(args, mode, lvl, env, stbl, multi_ret), acc)))
            elif al_equal(hn, "error"):
                pad = xar_cpp_indent(lvl)
                vals = xar_cpp_render_expr_list(args, env, stbl, None)
                arg_s = al_list_head_or(vals, "\"error\"")
                return bytes_concat(reverse(cons((pad + "throw std::runtime_error(al_str(" + arg_s + "));\n"), acc)))
            elif (al_equal(hn, "setq") and al_num_eq(xar_proper_list_len(args), 2) and symbolp(head(args))):
                pad = xar_cpp_indent(lvl)
                vnm = xar_cpp_env_lookup(str(head(args)), env, stbl)
                val = xar_indent_cont(xar_cpp_render_expr(head(tail(args)), env, stbl), pad)
                asgn = (pad + vnm + " = " + val + ";\n")
                tail_2 = ("" if al_equal(mode, "void") else (pad + "return " + vnm + ";\n"))
                return bytes_concat(reverse(cons((asgn + tail_2), acc)))
            elif (al_equal(hn, "while") and pairp(args)):
                pad = xar_cpp_indent(lvl)
                cstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(head(args), env, stbl)), pad)
                bstr = xar_cpp_render_stmts(tail(args), "void", al_wrap((lvl + 1)), env, stbl, None, None)
                loop_s = (pad + "while (" + cstr + ") {\n" + bstr + pad + "}\n")
                tail_2 = ("" if al_equal(mode, "void") else xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret))
                return bytes_concat(reverse(cons((loop_s + tail_2), acc)))
            elif al_equal(hn, "catch-return"):
                pad = xar_cpp_indent(lvl)
                cap = xar_cpp_cap_ref(stbl)
                cbody = ([None] if (args is None) else args)
                stbl_any = map_put(xar_cpp_stbl_in_fn(stbl), "__cpp_cur_ret_ty", None)
                bstr = xar_cpp_render_stmts(cbody, "ret", al_wrap((lvl + 1)), env, stbl_any, None, None)
                call = ("al_catch_return(" + cap + "() -> AlVal {\n" + bstr + pad + "})")
                return bytes_concat(reverse(cons(xar_cpp_emit_ret_str(call, mode, lvl, multi_ret), acc)))
            elif al_equal(hn, "return-val"):
                pad = xar_cpp_indent(lvl)
                vstr = (
                    "nullptr"
                    if (args is None)
                    else xar_indent_cont(xar_cpp_render_expr(head(args), env, stbl), pad)
                )
                return bytes_concat(reverse(cons((pad + "al_return_val(" + vstr + ");\n"), acc)))
            elif al_equal(hn, "values"):
                rty_cur = (
                    None
                    if ((not al_truthy(multi_ret)) or (stbl is None))
                    else xar_cpp_resolve_alias(stbl.get("__cpp_cur_ret_ty"), env, stbl)
                )
                tup_ets = xar_cpp_tuple_elem_tys(rty_cur)
                vals = (
                    xar_cpp_render_tuple_args(args, tup_ets, env, stbl, None)
                    if (al_truthy(multi_ret) and (not (tup_ets is None)))
                    else xar_cpp_render_expr_list(args, env, stbl, None)
                )
                n = xar_proper_list_len(vals)
                pad = xar_cpp_indent(lvl)
                if al_equal(mode, "void"):
                    return bytes_concat(reverse(cons((pad + "(void)al_values(" + xar_indent_cont(string_join(vals, ", "), pad) + ");\n"), acc)))
                elif al_num_eq(n, 0):
                    return bytes_concat(reverse(cons(xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret), acc)))
                elif al_num_eq(n, 1):
                    return bytes_concat(reverse(cons((pad + "return " + xar_indent_cont(head(vals), pad) + ";\n"), acc)))
                elif al_truthy(multi_ret):
                    return bytes_concat(
                        reverse(
                            cons(
                                (pad + "return std::make_tuple(" + xar_indent_cont(string_join(vals, ", "), pad) + ");\n"),
                                acc
                            )
                        )
                    )
                else:
                    return bytes_concat(reverse(cons((pad + "return al_values(" + xar_indent_cont(string_join(vals, ", "), pad) + ");\n"), acc)))
            else:
                estr = (
                    xar_cpp_render_expr(cur, env, stbl)
                    if al_equal(mode, "void")
                    else xar_cpp_render_ret_expr(cur, env, stbl)
                )
                return bytes_concat(reverse(cons(xar_cpp_emit_ret_str(estr, mode, lvl, multi_ret), acc)))
        else:
            estr = (
                xar_cpp_render_expr(cur, env, stbl)
                if al_equal(mode, "void")
                else xar_cpp_render_ret_expr(cur, env, stbl)
            )
            return bytes_concat(reverse(cons(xar_cpp_emit_ret_str(estr, mode, lvl, multi_ret), acc)))

# Extract raw parameter name strings matching `xar-cpp-bind-params-loop` order (its `&rest` tail binds one name, macro or not) for unused-parameter detection.
def xar_cpp_raw_param_names_loop(ps, is_macro, acc):
    if (ps is None):
        return reverse(acc)
    elif (pairp(ps) and symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
        if pairp(tail(ps)):
            sym_2, _ht, _ty, _hp, _pr = xar_split_typed_param(head(tail(ps)))
            return reverse(cons((str(sym_2) if symbolp(sym_2) else "_"), acc))
        else:
            return reverse(acc)
    elif pairp(ps):
        sym_2, _ht, _ty, _hp, _pr = xar_split_typed_param(head(ps))
        return xar_cpp_raw_param_names_loop(tail(ps), is_macro, cons((str(sym_2) if symbolp(sym_2) else "_"), acc))
    elif symbolp(ps):
        return reverse(cons(str(ps), acc))
    else:
        return reverse(acc)

# Check whether any type expression in a list mentions a template parameter in `tpset`.
def xar_ty_list_mentions_tpset_p(xs, tpset) -> bool:
    if (not pairp(xs)):
        return None
    elif al_truthy(xar_ty_mentions_tpset_p(head(xs), tpset)):
        return True
    else:
        return xar_ty_list_mentions_tpset_p(tail(xs), tpset)

# Check whether a raw type expression mentions any template type parameter in `tpset`, used by
# C++20 to wrap generic `std::function<...>` parameters in `std::type_identity_t<...>` so lambdas
# do not block template argument deduction.
def xar_ty_mentions_tpset_p(ty, tpset) -> bool:
    if (tpset is None):
        return None
    elif symbolp(ty):
        _isb, nm = xar_strip_bang(string_downcase(str(ty)))
        return al_bool((nm in tpset))
    elif (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        if al_truthy(xar_str_eq2(hn, "fn", "function")):
            args = tail(ty)
            return al_or(
                (xar_ty_list_mentions_tpset_p(head(args), tpset) if pairp(args) else None),
                lambda: (
                    (xar_ty_mentions_tpset_p(head(tail(args)), tpset) if pairp(tail(args)) else None)
                    if pairp(args)
                    else None
                )
            )
        else:
            return xar_ty_list_mentions_tpset_p(tail(ty), tpset)
    elif pairp(ty):
        return xar_ty_list_mentions_tpset_p(ty, tpset)
    else:
        return None

# Render a C++20 parameter type, wrapping `std::function<...>` in `std::type_identity_t<...>` when
# it references an enclosing template parameter so callers can pass lambdas directly.
def xar_cpp_render_param_type(ty, kw, env, stbl) -> str:
    base = xar_cpp_render_type(ty, kw, env, stbl)
    tpset = xar_eff_tpset(None, stbl)
    if (al_truthy(xar_ty_is_fn_p(ty)) and
        (not (tpset is None)) and
        al_truthy(xar_ty_mentions_tpset_p(ty, tpset))):
        return ("std::type_identity_t<" + base + ">")
    else:
        return base

# Bind function or lambda parameters into C++20 scope, emitting `auto` for untyped params, typed
# C++20 names when annotated, and the per-element type of a `&rest` tail its `std::vector<T>`
# parameter is built from.
def xar_cpp_bind_params_loop(ps, is_macro, env, stbl, acc_n, acc_t, acc_p, acc_u):
    kw = xar_env_kw(env)
    if (ps is None):
        return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    elif (pairp(ps) and symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
        if pairp(tail(ps)):
            sym_2, has_ty, ty, has_pred, pred = xar_split_typed_param(head(tail(ps)))
            nm, env2 = xar_cpp_env_alloc_wild(sym_2, env)
            tys = (
                xar_cpp_render_type(xar_rest_elem_ty(ty, env, stbl), kw, env, stbl)
                if al_truthy(has_ty)
                else "AlVal"
            )
            nacc_p = (cons(pred, acc_p) if al_truthy(has_pred) else acc_p)
            return (reverse(cons(nm, acc_n)), reverse(cons(tys, acc_t)), True, reverse(nacc_p), reverse(acc_u), env2)
        else:
            return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    elif pairp(ps):
        sym_2, has_ty, ty, has_pred, pred = xar_split_typed_param(head(ps))
        nm, env2 = xar_cpp_env_alloc_wild(sym_2, env)
        tys = (xar_cpp_render_param_type(ty, kw, env, stbl) if al_truthy(has_ty) else "auto")
        nacc_p = (cons(pred, acc_p) if al_truthy(has_pred) else acc_p)
        nacc_u = (
            cons((nm + ": " + str(ty)), acc_u)
            if (al_truthy(has_ty) and al_truthy(xar_ty_is_unique_p(ty)))
            else acc_u
        )
        return xar_cpp_bind_params_loop(tail(ps), is_macro, env2, stbl, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
    elif symbolp(ps):
        nm, env2 = xar_cpp_env_alloc_wild(ps, env)
        return (reverse(cons(nm, acc_n)), reverse(cons("auto", acc_t)), is_macro, reverse(acc_p), reverse(acc_u), env2)
    else:
        return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)

# Bind a parameter list in a fresh local used-set and merge those few param names into `top-used` (O(|params|) instead of O(|globals|)).
def xar_cpp_bind_params(params, is_macro, env0, stbl):
    top_used = xar_env_used(env0)
    param_env0 = xar_env_with_used(env0, {})
    pnames, ptypes, has_rest, preqs, uniq_ps, env1_raw = xar_cpp_bind_params_loop(params, is_macro, param_env0, stbl, None, None, None, None)
    env1 = xar_env_with_used(env1_raw, xar_merge_used_loop(map_keys(xar_env_used(env1_raw)), top_used))
    return (pnames, ptypes, has_rest, preqs, uniq_ps, env1)

# Record rendered C++20 parameter types in `stbl` so `match` knows static `std::variant` and struct scrutinees.
def xar_cpp_record_param_types(pnames, ptypes, stbl):
    if ((pnames is None) or (ptypes is None)):
        return stbl
    else:
        nm = head(pnames)
        ty = head(ptypes)
        return xar_cpp_record_param_types(tail(pnames), tail(ptypes), (
            (
                map_put(stbl, ("__cpp_vty_" + nm), ty)
                if (al_equal(ty, "AlVal") or al_equal(ty, "auto"))
                else map_put(map_put(stbl, ("__cpp_ltype_" + nm), ty), ("__cpp_vty_" + nm), ty)
            )
            if (stringp(ty) and (not al_equal(nm, "_")))
            else stbl
        ))

# Record which bound parameters have static Alien `list` types (including `&rest` tails) so `(null xs)` distinguishes empty lists from empty vectors.
def xar_cpp_record_param_lists(pnames, raw_params, is_macro, env, stbl):
    if ((pnames is None) or (raw_params is None)):
        return stbl
    elif (pairp(raw_params) and
        symbolp(head(raw_params)) and
        al_equal(string_downcase(str(head(raw_params))), "&rest")):
        nm = head(pnames)
        if al_equal(nm, "_"):
            return stbl
        else:
            return map_put(stbl, ("__cpp_is_list_" + nm), True)
    elif pairp(raw_params):
        _sym, has_ty, ty, _hp, _pr = xar_split_typed_param(head(raw_params))
        nm = head(pnames)
        st2 = (
            map_put(stbl, ("__cpp_is_list_" + nm), True)
            if ((not al_equal(nm, "_")) and
                al_truthy(has_ty) and
                al_truthy(xar_cpp_alien_ty_is_list_p(ty, env, stbl)))
            else stbl
        )
        return xar_cpp_record_param_lists(tail(pnames), tail(raw_params), is_macro, env, st2)
    elif (symbolp(raw_params) and al_truthy(is_macro)):
        nm = head(pnames)
        if al_equal(nm, "_"):
            return stbl
        else:
            return map_put(stbl, ("__cpp_is_list_" + nm), True)
    else:
        return stbl

# Format bound parameter names and C++20 types for forward prototypes, collecting a variadic `&rest`
# tail into one `const std::vector<T>& nm` parameter (`T` is `AlVal` when the tail is untyped) and
# emitting unnamed types for `_`.
def xar_cpp_fmt_params(pnames, ptypes, has_rest, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        is_last = al_bool((tail(pnames) is None))
        rest_ty = ("AlVal" if ((ty is None) or al_equal(ty, "auto")) else ty)
        entry = (("const std::vector<" + rest_ty + ">&" + ("" if al_equal(nm, "_") else (" " + nm))) if (al_truthy(has_rest) and al_truthy(is_last)) else (ty if al_equal(nm, "_") else (ty + " " + nm)))
        return xar_cpp_fmt_params(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))

# Format parameter declarations for function/lambda definitions, marking unused parameters `[[maybe_unused]]` for `-Werror=unused-parameter` and keeping the typed `&rest` element type the prototype declares.
def xar_cpp_fmt_params_def_loop(pnames, ptypes, raws, has_rest, used_syms, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        raw = (head(raws) if pairp(raws) else "_")
        rem_r = (tail(raws) if pairp(raws) else None)
        is_last = al_bool((tail(pnames) is None))
        rest_ty = ("AlVal" if ((ty is None) or al_equal(ty, "auto")) else ty)
        is_unused = (
            al_bool((not al_equal(nm, "_"))) and
            (al_bool((not (used_syms is None))) and al_bool((not (raw in used_syms))))
        )
        mu = ("[[maybe_unused]] " if al_truthy(is_unused) else "")
        entry = ((("" if al_equal(nm, "_") else mu) + "const std::vector<" + rest_ty + ">&" + ("" if al_equal(nm, "_") else (" " + nm))) if (al_truthy(has_rest) and al_truthy(is_last)) else (ty if al_equal(nm, "_") else (mu + ty + " " + nm)))
        return xar_cpp_fmt_params_def_loop(tail(pnames), tail(ptypes), rem_r, has_rest, used_syms, cons(entry, acc))

# Format function or lambda definition parameters with `[[maybe_unused]]` on parameters absent from `used-syms`.
def xar_cpp_fmt_params_def(pnames, ptypes, raw_params, has_rest, used_syms, is_macro):
    raws = xar_cpp_raw_param_names_loop(raw_params, is_macro, None)
    return xar_cpp_fmt_params_def_loop(pnames, ptypes, raws, has_rest, used_syms, None)

# Emit `al_assert(..., kind);` statements for function `requires` preconditions or `ensures` postconditions.
def xar_cpp_render_contract_asserts(exprs, kind, env, stbl, acc):
    if (exprs is None):
        return bytes_concat(reverse(acc))
    else:
        es = xar_cpp_render_cond(head(exprs), env, stbl)
        line = ("  al_assert(" + es + ", \"" + kind + "\");\n")
        return xar_cpp_render_contract_asserts(tail(exprs), kind, env, stbl, cons(line, acc))

# Emit C++20 `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts.
def xar_cpp_render_contract_comments(exprs, kind, env, stbl, acc):
    if (exprs is None):
        return bytes_concat(reverse(acc))
    else:
        es = xar_cpp_sanitize_comment(xar_cpp_render_expr(head(exprs), env, stbl), None)
        line = ("  // " + kind + ": " + es + "\n")
        return xar_cpp_render_contract_comments(tail(exprs), kind, env, stbl, cons(line, acc))

# Inspect a list of `cond`/`case`/`match` clauses for a multi-value `(values ...)` tail arity >= 2.
def xar_cpp_clauses_values_arity(clauses, is_match):
    if (not pairp(clauses)):
        return 0
    else:
        cl = head(clauses)
        a = (0 if (not pairp(cl)) else ((lambda _p, _hg, _g, b: xar_cpp_body_values_arity(b))(*(xar_split_match_clause(cl))) if al_truthy(is_match) else (xar_cpp_body_values_arity(tail(cl)) if pairp(tail(cl)) else 0)))
        if (a >= 2):
            return a
        else:
            return xar_cpp_clauses_values_arity(tail(clauses), is_match)

# Inspect a single expression in tail position to infer multi-return `(values ...)` arity (including `cond`/`case`/`match`).
def xar_cpp_expr_values_arity(e):
    if (not (pairp(e) and symbolp(head(e)))):
        return 0
    else:
        hn = str(head(e))
        args = tail(e)
        if al_equal(hn, "values"):
            return xar_proper_list_len(args)
        elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
            if (pairp(args) and pairp(tail(args))):
                return xar_cpp_body_values_arity(tail(args))
            else:
                return 0
        elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
            if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
                return xar_cpp_body_values_arity(tail(tail(args)))
            else:
                return 0
        elif (al_equal(hn, "progn") or al_equal(hn, "with-arena")):
            return xar_cpp_body_values_arity(args)
        elif (al_equal(hn, "if") and (xar_proper_list_len(args) >= 2)):
            a1 = xar_cpp_expr_values_arity(head(tail(args)))
            if (a1 >= 2):
                return a1
            elif pairp(tail(tail(args))):
                return xar_cpp_expr_values_arity(head(tail(tail(args))))
            else:
                return 0
        elif al_equal(hn, "cond"):
            return xar_cpp_clauses_values_arity(args, None)
        elif (al_equal(hn, "case") and pairp(args)):
            return xar_cpp_clauses_values_arity(tail(args), None)
        elif (al_equal(hn, "match") and pairp(args)):
            return xar_cpp_clauses_values_arity(tail(args), True)
        else:
            return 0

# Inspect a function body's tail expression to infer multi-return `(values ...)` arity when unannotated.
def xar_cpp_body_values_arity(body):
    if (body is None):
        return 0
    elif (tail(body) is None):
        return xar_cpp_expr_values_arity(head(body))
    else:
        return xar_cpp_body_values_arity(tail(body))

# Render the prototype line for a C++20 function or macro, using concrete `std::tuple<AlVal, ...>` (never deduced `auto`) for inferred multi-return.
def xar_cpp_render_defun_proto(form, kind_tag, env0, stbl):
    _fn_sym, fn_raw, tparams0 = xar_split_fn_hdr(head(tail(form)))
    tparams, evars = xar_partition_tparams(tparams0)
    params = head(tail(tail(form)))
    rest = tail(tail(tail(form)))
    kw = xar_env_kw(env0)
    cm = xar_env_curmod(env0)
    fn_name = xar_cpp_fn_name_for(fn_raw, cm, kw)
    mod_ctx = xar_env_to_mod_ctx(env0)
    if (not ((params is None) or pairp(params) or symbolp(params))):
        return ""
    else:
        tvars, tpset = xar_cpp_disambig_tparams(tparams, kw, env0, stbl, None)
        bounds = xar_tparam_bounds(tparams, xar_hdr_constraints(head(tail(form))), None)
        tdecl = (
            xar_cpp_tparams_decl_b(tvars, bounds, stbl, kw, None, None)
            if al_truthy(xar_any_bounds_p(bounds))
            else xar_cpp_fmt_tparams_decl_opts(tvars, True, None)
        )
        evset = (None if (evars is None) else xar_tparam_strs_to_set(evars, {}))
        stbl_tp = xar_stbl_with_evset(xar_stbl_with_tpset(stbl, tpset), evset)
        has_ret, raw_ret, _hc, _cs, _rq, _en, _dc, body = xar_split_defun_parts_ev(rest, evset)
        ret_ty_expr, _hrp, _rpred = (
    xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx)
    if al_truthy(has_ret)
    else (None, None, None)
)
        pnames, ptypes, has_rest, _pr, _up, env1 = xar_cpp_bind_params(params, al_equal(kind_tag, "macro"), env0, stbl_tp)
        inferred_mv = (0 if al_truthy(has_ret) else xar_cpp_body_values_arity(body))
        ret_ann = (xar_cpp_render_ret_type_tp(ret_ty_expr, kw, env1, stbl_tp, tpset) if al_truthy(has_ret) else (xar_cpp_tuple_alval_loop(inferred_mv, None) if (inferred_mv >= 2) else "AlVal"))
        pstr = xar_cpp_fmt_params(pnames, ptypes, has_rest, None)
        return (tdecl + "[[nodiscard]] " + ret_ann + " " + fn_name + "(" + pstr + ");\n")

# Collect non-quoted symbols inside a quasiquote template matching `want` (or all when `want` is `nil`), skipping leaf atoms inline.
def xar_cpp_collect_qq_refs_in(expr, depth, want, acc):
    if (not pairp(expr)):
        return acc
    else:
        a = head(expr)
        if (symbolp(a) and
            (al_eq(a, sym("unquote")) or al_eq(a, sym("unquote-splicing"))) and
            pairp(tail(expr))):
            if al_num_eq(depth, 1):
                return xar_cpp_collect_form_refs_in(head(tail(expr)), want, acc)
            else:
                return xar_cpp_collect_qq_refs_in(head(tail(expr)), al_wrap((depth - 1)), want, acc)
        elif (symbolp(a) and al_eq(a, sym("quasiquote")) and pairp(tail(expr))):
            return xar_cpp_collect_qq_refs_in(head(tail(expr)), al_wrap((depth + 1)), want, acc)
        elif pairp(a):
            return xar_cpp_collect_qq_refs_in(tail(expr), depth, want, xar_cpp_collect_qq_refs_in(a, depth, want, acc))
        else:
            return xar_cpp_collect_qq_refs_in(tail(expr), depth, want, acc)

# Single-pass filtered symbol collector inserting referenced symbols matching `want` (or all when `nil`) into `acc`, handling leaf atoms inline.
def xar_cpp_collect_form_refs_in(expr, want, acc):
    if pairp(expr):
        a = head(expr)
        if symbolp(a):
            if al_eq(a, sym("quote")):
                return acc
            elif al_eq(a, sym("quasiquote")):
                if pairp(tail(expr)):
                    return xar_cpp_collect_qq_refs_in(head(tail(expr)), 1, want, acc)
                else:
                    return acc
            else:
                s = str(a)
                acc1 = (map_put(acc, s, True) if (((want is None) or (s in want)) and (not (s in acc))) else acc)
                return xar_cpp_collect_form_refs_in(tail(expr), want, acc1)
        elif pairp(a):
            return xar_cpp_collect_form_refs_in(tail(expr), want, xar_cpp_collect_form_refs_in(a, want, acc))
        else:
            return xar_cpp_collect_form_refs_in(tail(expr), want, acc)
    elif symbolp(expr):
        s = str(expr)
        if (((want is None) or (s in want)) and (not (s in acc))):
            return map_put(acc, s, True)
        else:
            return acc
    else:
        return acc

# Single-pass symbol collector inserting every referenced symbol name in `expr` into HAMT set `acc` (O(|expr|)).
def xar_cpp_collect_form_refs(expr, acc):
    return xar_cpp_collect_form_refs_in(expr, None, acc)

# Fused single-pass AST walk collecting both `(setq sym ...)` targets and referenced symbols in `want` (when non-nil).
def xar_cpp_collect_muts_and_used(expr, want, muts, used):
    if pairp(expr):
        a = head(expr)
        if symbolp(a):
            if al_eq(a, sym("quote")):
                return (muts, used)
            elif al_eq(a, sym("quasiquote")):
                if ((not (want is None)) and pairp(tail(expr))):
                    return (muts, xar_cpp_collect_qq_refs_in(head(tail(expr)), 1, want, used))
                else:
                    return (muts, used)
            elif (al_eq(a, sym("setq")) and pairp(tail(expr)) and symbolp(head(tail(expr)))):
                sv = str(head(tail(expr)))
                m1 = (muts if (sv in muts) else map_put(muts, sv, True))
                u1 = (
                    map_put(used, sv, True)
                    if ((not (want is None)) and (sv in want) and (not (sv in used)))
                    else used
                )
                u2 = (
                    map_put(u1, "setq", True)
                    if ((not (want is None)) and ("setq" in want) and (not ("setq" in u1)))
                    else u1
                )
                return xar_cpp_collect_muts_and_used(tail(tail(expr)), want, m1, u2)
            else:
                u1 = (
                    (lambda s: (map_put(used, s, True) if ((s in want) and (not (s in used))) else used))(str(a))
                    if (not (want is None))
                    else used
                )
                return xar_cpp_collect_muts_and_used(tail(expr), want, muts, u1)
        elif pairp(a):
            m1, u1 = xar_cpp_collect_muts_and_used(a, want, muts, used)
            return xar_cpp_collect_muts_and_used(tail(expr), want, m1, u1)
        else:
            return xar_cpp_collect_muts_and_used(tail(expr), want, muts, used)
    elif ((not (want is None)) and symbolp(expr)):
        s = str(expr)
        if ((s in want) and (not (s in used))):
            return (muts, map_put(used, s, True))
        else:
            return (muts, used)
    else:
        return (muts, used)

# Check whether a form is a `def`/`defun`/`def-`/`defun-local`/`defmacro` callable declaration.
def xar_cpp_is_fn_or_macro_p(f):
    return (
        (
            (
                al_or(
                    (
                        xar_fn_hdr_p(head(tail(f)))
                        if (al_eq(head(f), sym("def")) or
                            al_eq(head(f), sym("defun")) or
                            al_eq(head(f), sym("def-")) or
                            al_eq(head(f), sym("defun-local")))
                        else None
                    ),
                    lambda: (al_eq(head(f), sym("defmacro")) and symbolp(head(tail(f))))
                )
                if (xar_proper_list_len(f) >= 3)
                else None
            )
            if symbolp(head(f))
            else None
        )
        if pairp(f)
        else None
    )

# Extract the raw name and kind tag of a `def`/`defmacro` form, or `nil`.
def xar_cpp_fn_form_info(f):
    if (not al_truthy(xar_cpp_is_fn_or_macro_p(f))):
        return (None, None)
    else:
        hn = head(f)
        if al_eq(hn, sym("defmacro")):
            return (str(head(tail(f))), "macro")
        else:
            _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
            return (fraw, ("local" if (al_eq(hn, sym("def-")) or al_eq(hn, sym("defun-local"))) else "pub"))

# Emit `struct Name;` forward declarations for surviving structs in `forms` right before function prototypes.
def xar_cpp_collect_struct_fwds_loop(forms, idx, last_ty, env, stbl, acc):
    if (forms is None):
        return bytes_concat(reverse(acc))
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (al_eq(head(f), sym("struct")) or al_eq(head(f), sym("defstruct"))) and
            pairp(tail(f)) and
            (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            _ssym, sname_raw, tparams = xar_split_type_hdr(head(tail(f)))
            kw = xar_env_kw(env)
            cm = xar_env_curmod(env)
            cname = xar_cpp_decl_pascal(sname_raw, cm, stbl, kw)
            if (not al_equal(last_ty.get(cname), idx)):
                return xar_cpp_collect_struct_fwds_loop(rem, al_wrap((idx + 1)), last_ty, env, stbl, acc)
            else:
                tvars, _tpset = xar_cpp_disambig_tparams(tparams, kw, env, stbl, [cname])
                tdecl = xar_cpp_fmt_tparams_decl(tvars, None)
                return xar_cpp_collect_struct_fwds_loop(rem, al_wrap((idx + 1)), last_ty, env, stbl, cons((tdecl + "struct " + cname + ";\n"), acc))
        else:
            return xar_cpp_collect_struct_fwds_loop(rem, al_wrap((idx + 1)), last_ty, env, stbl, acc)

# Collect forward declarations and the set of forward-declared C++ function names in O(N).
def xar_cpp_collect_fwd_decls_loop(forms, idx, last_val, want_fns, seen_refs, env, stbl, acc, fwd_set):
    if (forms is None):
        return (("" if (acc is None) else (bytes_concat(reverse(acc)) + "\n")), fwd_set)
    else:
        f = head(forms)
        rem = tail(forms)
        skip_seen = (
            pairp(f) and
            (symbolp(head(f)) and (al_eq(head(f), sym("export")) or al_eq(head(f), sym("import"))))
        )
        kw = xar_env_kw(env)
        cm = xar_env_curmod(env)
        fraw, ktag = xar_cpp_fn_form_info(f)
        cn = (None if (fraw is None) else xar_cpp_fn_name_for(fraw, cm, kw))
        is_surv = (True if (fraw is None) else al_equal(last_val.get(cn), idx))
        needs_fwd = (
            (al_bool((fraw in seen_refs)) if al_truthy(is_surv) else None)
            if (not (fraw is None))
            else None
        )
        proto = (xar_cpp_render_defun_proto(f, ktag, env, stbl) if al_truthy(needs_fwd) else "")
        has_p = al_bool((al_len(proto) > 0))
        acc2 = (cons(proto, acc) if al_truthy(has_p) else acc)
        fwd2 = (map_put(fwd_set, cn, True) if al_truthy(has_p) else fwd_set)
        seen2 = (
            seen_refs
            if (al_truthy(skip_seen) or (not al_truthy(is_surv)))
            else xar_cpp_collect_form_refs_in(f, want_fns, seen_refs)
        )
        return xar_cpp_collect_fwd_decls_loop(rem, al_wrap((idx + 1)), last_val, want_fns, seen2, env, stbl, acc2, fwd2)

# Render a top-level or namespace `def`/`defun`/`def-`/`defmacro` as a clean C++20 function or `inline const auto`.
def xar_cpp_render_defun_env(form, kind_tag, env0, stbl):
    _fn_sym, fn_raw, tparams0 = xar_split_fn_hdr(head(tail(form)))
    tparams, evars = xar_partition_tparams(tparams0)
    params = head(tail(tail(form)))
    rest = tail(tail(tail(form)))
    kw = xar_env_kw(env0)
    cm = xar_env_curmod(env0)
    fn_name = xar_cpp_fn_name_for(fn_raw, cm, kw)
    mod_ctx = xar_env_to_mod_ctx(env0)
    fwd_fns = stbl.get("__cpp_fwd_fns")
    was_fwd = (al_bool((not (fwd_fns is None))) and al_bool((fn_name in fwd_fns)))
    tvars, tpset = xar_cpp_disambig_tparams(tparams, kw, env0, stbl, None)
    bounds = xar_tparam_bounds(tparams, xar_hdr_constraints(head(tail(form))), None)
    tdecl = (
        xar_cpp_tparams_decl_b(tvars, bounds, stbl, kw, None, None)
        if al_truthy(xar_any_bounds_p(bounds))
        else xar_cpp_fmt_tparams_decl_opts(tvars, al_bool((not al_truthy(was_fwd))), None)
    )
    evset = (None if (evars is None) else xar_tparam_strs_to_set(evars, {}))
    stbl_tp = xar_stbl_with_evset(xar_stbl_with_tpset(stbl, tpset), evset)
    if (not ((params is None) or pairp(params) or symbolp(params))):
        return ("inline const auto " + fn_name + " = " + xar_cpp_render_expr(params, env0, stbl) + ";\n\n")
    else:
        has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body = xar_split_defun_parts_ev(rest, evset)
        ret_ty_expr, has_rpred, rpred = (
    xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx)
    if al_truthy(has_ret)
    else (None, None, None)
)
        pnames, ptypes, has_rest, param_reqs, uniq_ps, env1 = xar_cpp_bind_params(params, al_equal(kind_tag, "macro"), env0, stbl_tp)
        is_mac = al_equal(kind_tag, "macro")
        reqs = xar_append_fast(param_reqs, reqs0)
        ens = (cons(rpred, ens0) if al_truthy(has_rpred) else ens0)
        want_ps = (None if (params is None) else xar_cpp_param_raw_set(params, is_mac, {}))
        muts0, used0 = xar_cpp_collect_muts_and_used(body, want_ps, {}, {})
        muts = (None if al_num_eq(al_len(map_keys(muts0)), 0) else muts0)
        stbl_in = map_put(map_put(xar_cpp_stbl_in_fn(stbl_tp), "__cpp_muts", muts), "__cpp_cur_ret_ty", None)
        stbl_fn0 = xar_cpp_record_param_types(pnames, ptypes, stbl_in)
        stbl_fn = xar_cpp_record_param_lists(pnames, params, is_mac, env1, stbl_fn0)
        inferred_mv = (0 if al_truthy(has_ret) else xar_cpp_body_values_arity(body))
        multi_ret = al_or(
            (xar_cpp_multi_ret_ty_p(ret_ty_expr) if al_truthy(has_ret) else None),
            lambda: al_bool((inferred_mv >= 2))
        )
        ret_ann = (xar_cpp_render_ret_type_tp(ret_ty_expr, kw, env1, stbl_fn, tpset) if al_truthy(has_ret) else (xar_cpp_tuple_alval_loop(inferred_mv, None) if (inferred_mv >= 2) else "AlVal"))
        ret_mode = ("ret" if (al_equal(ret_ann, "AlVal") or al_num_eq(al_len(ret_ann), 0)) else "ret-typed")
        stbl_body = (
            map_put(stbl_fn, "__cpp_cur_ret_ty", ret_ann)
            if al_equal(ret_mode, "ret-typed")
            else map_put(stbl_fn, "__cpp_cur_ret_ty", None)
        )
        uniq_all = (
            xar_append_fast(uniq_ps, [("-> " + str(ret_ty_expr))])
            if (al_truthy(has_ret) and al_truthy(xar_ty_is_unique_p(ret_ty_expr)))
            else uniq_ps
        )
        cap_s = (xar_fmt_cap_spec(cap_spec) if al_truthy(has_cap) else (string_join(evars, " ") if (not (evars is None)) else None))
        kind_cmt = ("// local\n" if al_equal(kind_tag, "local") else ("// macro\n" if al_truthy(is_mac) else ""))
        cap_cmt = ("" if (cap_s is None) else ("// effects: " + xar_cpp_sanitize_comment(cap_s, None) + "\n"))
        uniq_cmt = (
            ""
            if (uniq_all is None)
            else ("// !unique: " + xar_cpp_sanitize_comment(string_join(uniq_all, ", "), None) + "\n")
        )
        used1 = (
            used0
            if ((want_ps is None) or (reqs is None))
            else xar_cpp_collect_form_refs_in(reqs, want_ps, used0)
        )
        used2 = (
            used1
            if ((want_ps is None) or (ens is None))
            else xar_cpp_collect_form_refs_in(ens, want_ps, used1)
        )
        used_syms = (
            used2
            if ((want_ps is None) or (decs is None))
            else xar_cpp_collect_form_refs_in(decs, want_ps, used2)
        )
        dec_s = xar_cpp_render_contract_comments(decs, "decreases", env1, stbl_fn, None)
        req_s = xar_cpp_render_contract_asserts(reqs, "requires", env1, stbl_fn, None)
        pstr = xar_cpp_fmt_params_def(pnames, ptypes, params, has_rest, used_syms, is_mac)
        bstr = (xar_cpp_render_stmts(body, ret_mode, 1, env1, stbl_body, multi_ret, None) if (ens is None) else ((xar_cpp_render_contract_comments(ens, "ensures", env1, stbl_fn, None) + xar_cpp_render_stmts(body, ret_mode, 1, env1, stbl_body, multi_ret, None)) if al_truthy(multi_ret) else (
            lambda res_nm, env_ens:
                (
                    lambda stbl_ens:
                        (
                            lambda res_bind:
                                (res_bind + xar_cpp_render_contract_asserts(ens, "ensures", env_ens, stbl_ens, None) + "  return " + res_nm + ";\n")
                        )((
                                ("  const " + ret_ann + " " + res_nm + " = " + xar_cpp_render_ret_expr(head(body), env1, stbl_body) + ";\n")
                                if (pairp(body) and (tail(body) is None) and (not al_truthy(xar_cpp_compound_form_p(head(body)))))
                                else ("  const " + ret_ann + " " + res_nm + " = [&]() -> " + ret_ann + " {\n" + xar_cpp_render_stmts(body, ret_mode, 2, env1, stbl_body, None, None) + "  }();\n")
                            ))
                )((
                        map_put(stbl_fn, ("__cpp_ltype_" + res_nm), ret_ann)
                        if (stringp(ret_ann) and (not al_equal(ret_ann, "AlVal")))
                        else stbl_fn
                    ))
        )(*(xar_cpp_env_alloc(sym("result"), env1)))))
        return (kind_cmt + cap_cmt + uniq_cmt + tdecl + "[[nodiscard]] " + ret_ann + " " + fn_name + "(" + pstr + ") {\n" + dec_s + req_s + bstr + "}\n\n")

# Prepare deduplicated C++20 struct field names, constructor param names, and field types (boxing recursive/incomplete types in `AlBox<T>`).
def xar_cpp_prep_struct_fields(fields, env, stbl, kw, tpset, box_set, acc_fn, acc_pn, acc_t, seen_f):
    if (fields is None):
        return (reverse(acc_fn), reverse(acc_pn), reverse(acc_t))
    else:
        fsym, has_ty, ty = xar_split_typed_item(head(fields))
        fbase = xar_cpp_sanitize_ident(str(fsym), kw)
        fnm = (xar_mangle_fresh(fbase, 2, seen_f, seen_f) if (fbase in seen_f) else fbase)
        pnm = fnm
        stbl_b = (stbl if ((box_set is None) or (stbl is None)) else map_put(stbl, "__cpp_box_types", box_set))
        fty = (xar_cpp_render_type_tp(ty, kw, env, stbl_b, tpset) if al_truthy(has_ty) else "AlVal")
        return xar_cpp_prep_struct_fields(tail(fields), env, stbl, kw, tpset, box_set, cons(fnm, acc_fn), cons(pnm, acc_pn), cons(fty, acc_t), map_put(seen_f, fnm, True))

# Format C++20 struct member declarations as 2-space indented `Type field;` lines.
def xar_cpp_struct_field_lines(fnames, ftypes, acc):
    if (fnames is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_cpp_struct_field_lines(tail(fnames), tail(ftypes), cons(("  " + head(ftypes) + " " + head(fnames) + ";\n"), acc))

# Format constructor parameter declarations as comma-separated `Type name` pairs for C++20 `make_*` helpers.
def xar_cpp_ctor_params(pnames, ftypes, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_cpp_ctor_params(tail(pnames), tail(ftypes), cons((head(ftypes) + " " + head(pnames)), acc))

# Format brace-initializer arguments as comma-separated `std::move(param)` items for C++20 constructors.
def xar_cpp_ctor_inits(pnames, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_cpp_ctor_inits(tail(pnames), cons(("std::move(" + head(pnames) + ")"), acc))

# Render `(struct ...)` / `(defstruct ...)` as a C++20 `struct Name { ... };` plus an inline `make_name` constructor unless user-defined.
def xar_cpp_render_defstruct_env(form, env, stbl, fwd_types, box_set):
    _ssym, sname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    kw = xar_env_kw(env)
    cm = xar_env_curmod(env)
    slow = string_downcase(sname_raw)
    cname = xar_cpp_decl_pascal(sname_raw, cm, stbl, kw)
    was_fwd = (al_bool((not (fwd_types is None))) and al_bool((slow in fwd_types)))
    tvars, tpset = xar_cpp_disambig_tparams(tparams, kw, env, stbl, [cname])
    tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, al_bool((not al_truthy(was_fwd))), None)
    tdecl_ctor = xar_cpp_fmt_tparams_decl(tvars, None)
    tuse = xar_cpp_fmt_tparams_use(tvars)
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    fields = xar_struct_fields_ctx(form, stbl_tp, ({} if (tpset is None) else tpset), xar_env_to_mod_ctx(env))
    bset = map_put(({} if (box_set is None) else box_set), slow, True)
    fnames, pnames, ftypes = xar_cpp_prep_struct_fields(fields, env, stbl_tp, kw, tpset, bset, None, None, None, {})
    sdef = (
        (tdecl + "struct " + cname + " {};\n\n")
        if (fnames is None)
        else (tdecl + "struct " + cname + " {\n" + xar_cpp_struct_field_lines(fnames, ftypes, None) + "};\n\n")
    )
    make_raw = ("make-" + sname_raw)
    user_has_make = al_bool((not (xar_env_rmap(env).get(make_raw) is None)))
    make_fn = xar_cpp_sanitize_ident(make_raw, kw)
    ctor = (
        ""
        if al_truthy(user_has_make)
        else (tdecl_ctor + "[[nodiscard]] inline " + cname + tuse + " " + make_fn + "(" + xar_cpp_ctor_params(pnames, ftypes, None) + ") {\n" + "  return " + cname + tuse + "{" + xar_cpp_ctor_inits(pnames, None) + "};\n" + "}\n\n")
    )
    return (sdef + ctor)

# Collect PascalCase names of a `data`/`deftype` ADT and all its variants for seeding template-parameter disambiguation.
def xar_cpp_data_decl_names(variants, tname, cm, stbl, kw, single_same, acc):
    if (variants is None):
        return cons(tname, acc)
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        vname0 = xar_cpp_decl_pascal(vraw, cm, stbl, kw)
        vname = ((vname0 + "Variant") if ((not al_truthy(single_same)) and al_equal(vname0, tname)) else vname0)
        return xar_cpp_data_decl_names(tail(variants), tname, cm, stbl, kw, single_same, cons(vname, cons(vname0, acc)))

# Check whether a type AST expression references any type name in `tset` (for recursive or forward-referenced types).
def xar_cpp_ty_refs_set_p(ty, tset):
    if (tset is None):
        return None
    elif symbolp(ty):
        _isb, nm = xar_strip_bang(string_downcase(str(ty)))
        return al_bool((nm in tset))
    elif (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        if (hn in tset):
            return True
        elif (al_equal(hn, "?") or al_equal(hn, "tuple") or al_equal(hn, "pair") or al_equal(hn, "struct")):
            return xar_cpp_ty_list_refs_set_p(tail(ty), tset)
        else:
            return None
    else:
        return None

# Check whether any type expression in a list references a type in `tset`.
def xar_cpp_ty_list_refs_set_p(tys, tset):
    if (not pairp(tys)):
        return None
    elif al_truthy(xar_cpp_ty_refs_set_p(head(tys), tset)):
        return True
    else:
        return xar_cpp_ty_list_refs_set_p(tail(tys), tset)

# Collect into `acc` every type name from `cand-set` referenced directly (or inside `?`/`pair`/`tuple`) by `ty`.
def xar_cpp_collect_ty_refs(ty, cand_set, acc):
    if (cand_set is None):
        return acc
    elif symbolp(ty):
        _isb, nm = xar_strip_bang(string_downcase(str(ty)))
        if (nm in cand_set):
            return map_put(acc, nm, True)
        else:
            return acc
    elif (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        a1 = (map_put(acc, hn, True) if (hn in cand_set) else acc)
        return xar_cpp_collect_ty_list_refs(tail(ty), cand_set, a1)
    else:
        return acc

# Collect type references across a list of type expressions.
def xar_cpp_collect_ty_list_refs(tys, cand_set, acc):
    if (not pairp(tys)):
        return acc
    else:
        return xar_cpp_collect_ty_list_refs(tail(tys), cand_set, xar_cpp_collect_ty_refs(head(tys), cand_set, acc))

# Collect type references from a list of struct/variant field descriptors.
def xar_cpp_collect_fields_ty_refs(fields, cand_set, acc):
    if (not pairp(fields)):
        return acc
    else:
        _fs, has_ty, ty = xar_split_typed_item(head(fields))
        return xar_cpp_collect_fields_ty_refs(tail(fields), cand_set, (xar_cpp_collect_ty_refs(ty, cand_set, acc) if al_truthy(has_ty) else acc))

# Collect type references across all variants of a `(data ...)` / `(deftype ...)` form.
def xar_cpp_collect_variants_ty_refs(vs, cand_set, acc):
    if (not pairp(vs)):
        return acc
    else:
        v = head(vs)
        return xar_cpp_collect_variants_ty_refs(tail(vs), cand_set, (xar_cpp_collect_fields_ty_refs(tail(v), cand_set, acc) if pairp(v) else acc))

# Test whether any variant field in a `(data ...)` / `(deftype ...)` form references `tlow` (self-recursive ADT).
def xar_cpp_fields_ref_self_p(fields, tlow):
    if (not pairp(fields)):
        return None
    else:
        _fs, has_ty, ty = xar_split_typed_item(head(fields))
        if (al_truthy(has_ty) and al_truthy(xar_cpp_ty_refs_set_p(ty, map_put({}, tlow, True)))):
            return True
        else:
            return xar_cpp_fields_ref_self_p(tail(fields), tlow)

# Test whether any variant of an ADT is self-recursive.
def xar_cpp_data_is_self_rec_p(variants, tlow):
    if (not pairp(variants)):
        return None
    else:
        v = head(variants)
        if (pairp(v) and al_truthy(xar_cpp_fields_ref_self_p(tail(v), tlow))):
            return True
        else:
            return xar_cpp_data_is_self_rec_p(tail(variants), tlow)

# Collect variant type expressions (`Variant` or `Variant<A>`) for `using Name = std::variant<...>;`.
def xar_cpp_data_variant_types(variants, tname, tvars, cm, stbl, kw, single_same, acc):
    if (variants is None):
        return reverse(acc)
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        vname0 = xar_cpp_decl_pascal(vraw, cm, stbl, kw)
        vname = ((vname0 + "Variant") if ((not al_truthy(single_same)) and al_equal(vname0, tname)) else vname0)
        tuse = xar_cpp_fmt_tparams_use(tvars)
        return xar_cpp_data_variant_types(tail(variants), tname, tvars, cm, stbl, kw, single_same, cons((vname + tuse), acc))

# Emit forward `struct Variant;` declarations (with `= AlVal` defaults on first decl) for recursive or forward-referenced C++20 ADTs.
def xar_cpp_render_data_fwd_decls(variants, tname, tvars, cm, stbl, kw, single_same, acc):
    if (variants is None):
        return bytes_concat(reverse(acc))
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        vname0 = xar_cpp_decl_pascal(vraw, cm, stbl, kw)
        vname = ((vname0 + "Variant") if ((not al_truthy(single_same)) and al_equal(vname0, tname)) else vname0)
        tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, True, None)
        return xar_cpp_render_data_fwd_decls(tail(variants), tname, tvars, cm, stbl, kw, single_same, cons((tdecl + "struct " + vname + ";\n"), acc))

# Render each `(data ...)` / `(deftype ...)` ADT variant as a C++20 `struct` definition.
def xar_cpp_render_data_variants(variants, env, tname, tvars, tpset, stbl, kw, single_same, with_defs, box_set, acc):
    if (variants is None):
        return bytes_concat(reverse(acc))
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        vname0 = xar_cpp_decl_pascal(vraw, xar_env_curmod(env), stbl, kw)
        vname = ((vname0 + "Variant") if ((not al_truthy(single_same)) and al_equal(vname0, tname)) else vname0)
        fields = (tail(v) if pairp(v) else None)
        tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, with_defs, None)
        fnames, _pnames, ftypes = xar_cpp_prep_struct_fields(fields, env, stbl, kw, tpset, box_set, None, None, None, {})
        vdef = (
            (tdecl + "struct " + vname + " {};\n\n")
            if (fnames is None)
            else (tdecl + "struct " + vname + " {\n" + xar_cpp_struct_field_lines(fnames, ftypes, None) + "};\n\n")
        )
        return xar_cpp_render_data_variants(tail(variants), env, tname, tvars, tpset, stbl, kw, single_same, with_defs, box_set, cons(vdef, acc))

# Render an algebraic `(data ...)` / `(deftype ...)` type as variant structs + `using Name = std::variant<...>;` (or `std::monostate` when empty).
def xar_cpp_render_data_env(form, env, stbl, fwd_types, box_set):
    _tsym, tname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    kw = xar_env_kw(env)
    cm = xar_env_curmod(env)
    tlow = string_downcase(tname_raw)
    tname = xar_cpp_decl_pascal(tname_raw, cm, stbl, kw)
    vs = tail(tail(form))
    single_same = (
        (
            (
                lambda v0:
                    (
                        lambda vraw:
                            al_equal(xar_cpp_decl_pascal(vraw, cm, stbl, kw), tname)
                    )((str(head(v0)) if pairp(v0) else str(v0)))
            )(head(vs))
            if (tail(vs) is None)
            else None
        )
        if pairp(vs)
        else None
    )
    decl_names = xar_cpp_data_decl_names(vs, tname, cm, stbl, kw, single_same, None)
    was_fwd = (al_bool((not (fwd_types is None))) and al_bool((tlow in fwd_types)))
    tvars, tpset = xar_cpp_disambig_tparams(tparams, kw, env, stbl, decl_names)
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    tdecl_def = xar_cpp_fmt_tparams_decl_opts(tvars, True, None)
    is_rec = (
        (xar_cpp_data_is_self_rec_p(vs, tlow) if (not (vs is None)) else None)
        if (not al_truthy(single_same))
        else None
    )
    vtypes = xar_cpp_data_variant_types(vs, tname, tvars, cm, stbl, kw, single_same, None)
    bset = map_put(({} if (box_set is None) else box_set), tlow, True)
    alias_def = ("" if al_truthy(single_same) else ((tdecl_def + "using " + tname + " = std::monostate;\n\n") if (vtypes is None) else (tdecl_def + "using " + tname + " = std::variant<" + string_join(vtypes, ", ") + ">;\n\n")))
    if al_truthy(was_fwd):
        return xar_cpp_render_data_variants(vs, env, tname, tvars, tpset, stbl_tp, kw, single_same, None, bset, None)
    elif al_truthy(is_rec):
        return (xar_cpp_render_data_fwd_decls(vs, tname, tvars, cm, stbl, kw, single_same, None) + alias_def + xar_cpp_render_data_variants(vs, env, tname, tvars, tpset, stbl_tp, kw, single_same, None, bset, None))
    else:
        return (xar_cpp_render_data_variants(vs, env, tname, tvars, tpset, stbl_tp, kw, single_same, True, bset, None) + alias_def)

# Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a C++20 `using` alias.
def xar_cpp_render_type_alias_env(form, env, stbl):
    _tsym, tname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    kw = xar_env_kw(env)
    cname = xar_cpp_decl_pascal(tname_raw, xar_env_curmod(env), stbl, kw)
    tvars, tpset = xar_cpp_disambig_tparams(tparams, kw, env, stbl, [cname])
    tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, True, None)
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    rhs = xar_cpp_render_type_tp(head(tail(tail(form))), kw, env, stbl_tp, tpset)
    return (tdecl + "using " + cname + " = " + rhs + ";\n\n")

# Render `(import ...)` forms as clean C++20 `// using ...` / `// namespace ...` comments.
def xar_cpp_render_import(args, kw):
    if ((args is None) or (not symbolp(head(args)))):
        return ""
    else:
        mraw = str(head(args))
        ns = xar_cpp_fmt_mod_path(mraw, kw)
        has_al, alias, has_on, onlys = xar_parse_import_opts(tail(args), None, None, None, None)
        if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys))):
            return ("// using " + xar_cpp_sanitize_comment((ns + "::{" + string_join(xar_export_names(onlys, None), ", ") + "}"), None) + "\n")
        elif al_truthy(has_al):
            return ("// namespace " + xar_cpp_sanitize_comment((xar_cpp_sanitize_ident(str(alias), kw) + " = " + ns), None) + "  (import " + xar_cpp_sanitize_comment(mraw, None) + ")\n")
        else:
            return ("// using namespace " + xar_cpp_sanitize_comment(ns, None) + "  (import " + xar_cpp_sanitize_comment(mraw, None) + ")\n")

# Compute last-definition indices for value/type deduplication plus the set of raw value names defined in this scope.
def xar_cpp_scope_last_defs(forms, idx, env, stbl, last_val, last_ty, all_tys, raw_vals):
    if (forms is None):
        return (last_val, last_ty, all_tys, raw_vals)
    else:
        f = head(forms)
        rem = tail(forms)
        kw = xar_env_kw(env)
        cm = xar_env_curmod(env)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_cpp_scope_last_defs(rem, al_wrap((idx + 1)), env, stbl, last_val, last_ty, all_tys, raw_vals)
        else:
            hn = str(head(f))
            flen = xar_proper_list_len(f)
            if al_truthy(xar_cpp_is_fn_or_macro_p(f)):
                fraw, _kt = xar_cpp_fn_form_info(f)
                cn = xar_cpp_fn_name_for(fraw, cm, kw)
                return xar_cpp_scope_last_defs(rem, al_wrap((idx + 1)), env, stbl, map_put(last_val, cn, idx), last_ty, all_tys, map_put(raw_vals, fraw, True))
            elif (al_equal(hn, "defvar") and (flen >= 2) and symbolp(head(tail(f)))):
                raw = str(head(tail(f)))
                vn = xar_cpp_sanitize_ident(raw, kw)
                return xar_cpp_scope_last_defs(rem, al_wrap((idx + 1)), env, stbl, map_put(last_val, vn, idx), last_ty, all_tys, map_put(raw_vals, raw, True))
            elif ((al_truthy(xar_str_eq2(hn, "struct", "defstruct")) or
                    al_truthy(xar_str_eq2(hn, "data", "deftype")) or
                    al_equal(hn, "type")) and
                (flen >= 2) and
                (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _ts, traw, _tps = xar_split_type_hdr(head(tail(f)))
                cn = xar_cpp_decl_pascal(traw, cm, stbl, kw)
                tlow = string_downcase(traw)
                return xar_cpp_scope_last_defs(rem, al_wrap((idx + 1)), env, stbl, last_val, map_put(last_ty, cn, idx), (all_tys if al_equal(hn, "type") else map_put(all_tys, tlow, True)), raw_vals)
            else:
                return xar_cpp_scope_last_defs(rem, al_wrap((idx + 1)), env, stbl, last_val, last_ty, all_tys, raw_vals)

# Collect raw names of functions, macros, and `defvar`s directly defined inside a module body.
def xar_cpp_mod_local_vals(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        rem = tail(forms)
        if al_truthy(xar_cpp_is_fn_or_macro_p(f)):
            fraw, _kt = xar_cpp_fn_form_info(f)
            return xar_cpp_mod_local_vals(rem, map_put(acc, fraw, True))
        elif (pairp(f) and
            symbolp(head(f)) and
            al_eq(head(f), sym("defvar")) and
            pairp(tail(f)) and
            symbolp(head(tail(f)))):
            return xar_cpp_mod_local_vals(rem, map_put(acc, str(head(tail(f))), True))
        else:
            return xar_cpp_mod_local_vals(rem, acc)

# Check whether an expression references any symbol in `outer-vals` that is not shadowed by `local-vals`.
def xar_cpp_expr_refs_outer_p(expr, outer_vals, local_vals):
    if symbolp(expr):
        s = str(expr)
        return (al_bool((s in outer_vals)) and al_bool((not (s in local_vals))))
    elif (not pairp(expr)):
        return None
    elif (symbolp(head(expr)) and
        (al_eq(head(expr), sym("quote")) or al_eq(head(expr), sym("quasiquote")))):
        return None
    else:
        return al_or(
            xar_cpp_expr_refs_outer_p(head(expr), outer_vals, local_vals),
            lambda: xar_cpp_expr_refs_outer_p(tail(expr), outer_vals, local_vals)
        )

# Check whether an inline `(module ...)` body references any enclosing-scope `def`/`defmacro`/`defvar`.
def xar_cpp_mod_refs_outer_p(mod_body, raw_vals):
    if al_num_eq(al_len(map_keys(raw_vals)), 0):
        return None
    else:
        lvals = xar_cpp_mod_local_vals(mod_body, {})
        return xar_cpp_expr_refs_outer_p(mod_body, raw_vals, lvals)

# Test whether a top-level/module form is a type declaration (`struct`/`defstruct`/`data`/`deftype`/`type`).
def xar_cpp_type_decl_form_p(f):
    return (
        (
            (
                lambda hn, flen:
                    al_or(
                        (
                            (
                                al_bool((flen >= 2)) and
                                (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))
                            )
                            if al_truthy(al_or(xar_str_eq2(hn, "struct", "defstruct"), lambda: xar_str_eq2(hn, "data", "deftype")))
                            else None
                        ),
                        lambda: (
                            al_equal(hn, "type") and
                            (
                                al_bool((flen >= 3)) and
                                (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))
                            )
                        )
                    )
            )(str(head(f)), xar_proper_list_len(f))
            if symbolp(head(f))
            else None
        )
        if pairp(f)
        else None
    )

# Identify sibling `struct`/`data` types referenced before their definition so they get forward declarations and `AlBox<T>` boxing.
def xar_cpp_find_fwd_types(forms, idx, last_ty, all_tys, defined, env, stbl, need_fwd):
    if (forms is None):
        return need_fwd
    else:
        f = head(forms)
        rem = tail(forms)
        kw = xar_env_kw(env)
        cm = xar_env_curmod(env)
        if (not al_truthy(xar_cpp_type_decl_form_p(f))):
            return xar_cpp_find_fwd_types(rem, al_wrap((idx + 1)), last_ty, all_tys, defined, env, stbl, need_fwd)
        else:
            hn = str(head(f))
            _ts, traw, _tps = xar_split_type_hdr(head(tail(f)))
            cn = xar_cpp_decl_pascal(traw, cm, stbl, kw)
            tlow = string_downcase(traw)
            if (not al_equal(last_ty.get(cn), idx)):
                return xar_cpp_find_fwd_types(rem, al_wrap((idx + 1)), last_ty, all_tys, defined, env, stbl, need_fwd)
            else:
                refs = ((
                    lambda fields:
                        xar_cpp_collect_fields_ty_refs(fields, all_tys, {})
                )(xar_struct_fields_ctx(f, stbl, {}, xar_env_to_mod_ctx(env))) if al_truthy(xar_str_eq2(hn, "struct", "defstruct")) else (xar_cpp_collect_variants_ty_refs(tail(tail(f)), all_tys, {}) if al_truthy(xar_str_eq2(hn, "data", "deftype")) else (xar_cpp_collect_ty_refs(head(tail(tail(f))), all_tys, {}) if al_equal(hn, "type") else {})))
                nf2 = xar_cpp_mark_undef_refs(map_keys(refs), defined, tlow, need_fwd)
                return xar_cpp_find_fwd_types(rem, al_wrap((idx + 1)), last_ty, all_tys, map_put(defined, tlow, True), env, stbl, nf2)

# Add any referenced type in `ks` that is neither already defined nor equal to `self-low` into `need-fwd`.
def xar_cpp_mark_undef_refs(ks, defined, self_low, need_fwd):
    if (ks is None):
        return need_fwd
    else:
        k = head(ks)
        return xar_cpp_mark_undef_refs(tail(ks), defined, self_low, (need_fwd if (al_equal(k, self_low) or (k in defined)) else map_put(need_fwd, k, True)))

# Emit forward declarations (`struct B;` or variant structs + `using B = std::variant<...>;`) for sibling types referenced before definition.
def xar_cpp_emit_fwd_types_loop(forms, idx, last_ty, need_fwd, env, stbl, acc):
    if (forms is None):
        if (acc is None):
            return ""
        else:
            return (bytes_concat(reverse(acc)) + "\n")
    else:
        f = head(forms)
        rem = tail(forms)
        kw = xar_env_kw(env)
        cm = xar_env_curmod(env)
        if (not al_truthy(xar_cpp_type_decl_form_p(f))):
            return xar_cpp_emit_fwd_types_loop(rem, al_wrap((idx + 1)), last_ty, need_fwd, env, stbl, acc)
        else:
            hn = str(head(f))
            _ts, traw, tparams = xar_split_type_hdr(head(tail(f)))
            cn = xar_cpp_decl_pascal(traw, cm, stbl, kw)
            tlow = string_downcase(traw)
            if ((not al_equal(last_ty.get(cn), idx)) or (not (tlow in need_fwd))):
                return xar_cpp_emit_fwd_types_loop(rem, al_wrap((idx + 1)), last_ty, need_fwd, env, stbl, acc)
            elif al_truthy(xar_str_eq2(hn, "struct", "defstruct")):
                tvars, _tpset = xar_cpp_disambig_tparams(tparams, kw, env, stbl, [cn])
                tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, True, None)
                return xar_cpp_emit_fwd_types_loop(rem, al_wrap((idx + 1)), last_ty, need_fwd, env, stbl, cons((tdecl + "struct " + cn + ";\n"), acc))
            elif al_truthy(xar_str_eq2(hn, "data", "deftype")):
                vs = tail(tail(f))
                single_same = (
                    (
                        (
                            lambda v0:
                                (
                                    lambda vraw:
                                        al_equal(xar_cpp_decl_pascal(vraw, cm, stbl, kw), cn)
                                )((str(head(v0)) if pairp(v0) else str(v0)))
                        )(head(vs))
                        if (tail(vs) is None)
                        else None
                    )
                    if pairp(vs)
                    else None
                )
                decl_names = xar_cpp_data_decl_names(vs, cn, cm, stbl, kw, single_same, None)
                tvars, _tpset = xar_cpp_disambig_tparams(tparams, kw, env, stbl, decl_names)
                tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, True, None)
                vtypes = xar_cpp_data_variant_types(vs, cn, tvars, cm, stbl, kw, single_same, None)
                vfwds = xar_cpp_render_data_fwd_decls(vs, cn, tvars, cm, stbl, kw, single_same, None)
                alias = ("" if al_truthy(single_same) else ((tdecl + "using " + cn + " = std::monostate;\n") if (vtypes is None) else (tdecl + "using " + cn + " = std::variant<" + string_join(vtypes, ", ") + ">;\n")))
                return xar_cpp_emit_fwd_types_loop(rem, al_wrap((idx + 1)), last_ty, need_fwd, env, stbl, cons((vfwds + alias), acc))
            else:
                return xar_cpp_emit_fwd_types_loop(rem, al_wrap((idx + 1)), last_ty, need_fwd, env, stbl, acc)

# Partition `forms` into Pass 1 (exports, imports, types, and modules in source order) and Pass 2 (`def`/`defmacro`/`defvar`/split module values/exprs).
def xar_cpp_partition_scope(forms, idx, raw_vals, p1, p2, split_mods):
    if (forms is None):
        return (reverse(p1), reverse(p2), split_mods)
    else:
        f = head(forms)
        rem = tail(forms)
        is_pair = (pairp(f) and symbolp(head(f)))
        hn = (str(head(f)) if al_truthy(is_pair) else "")
        flen = (xar_proper_list_len(f) if al_truthy(is_pair) else 0)
        is_mod = (
            (al_equal(hn, "module") and (al_bool((flen >= 2)) and symbolp(head(tail(f)))))
            if al_truthy(is_pair)
            else None
        )
        if al_truthy(is_mod):
            if al_truthy(xar_cpp_mod_refs_outer_p(tail(tail(f)), raw_vals)):
                return xar_cpp_partition_scope(rem, al_wrap((idx + 1)), raw_vals, cons(cons(idx, f), p1), cons(cons(idx, f), p2), map_put(split_mods, idx, True))
            else:
                return xar_cpp_partition_scope(rem, al_wrap((idx + 1)), raw_vals, cons(cons(idx, f), p1), p2, split_mods)
        elif (al_truthy(xar_cpp_type_decl_form_p(f)) or
            al_truthy(xar_trait_form_p(f)) or
            (al_truthy(is_pair) and
                (al_equal(hn, "import") or
                    al_equal(hn, "export") or
                    al_equal(hn, "extern-c") or
                    al_equal(hn, "export-c")))):
            return xar_cpp_partition_scope(rem, al_wrap((idx + 1)), raw_vals, cons(cons(idx, f), p1), p2, split_mods)
        else:
            return xar_cpp_partition_scope(rem, al_wrap((idx + 1)), raw_vals, p1, cons(cons(idx, f), p2), split_mods)

# Build the set of `all-tys` minus `defined` (i.e. types in this scope not yet defined at the current Pass-1 point).
def xar_cpp_diff_sets(ks, defined, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return xar_cpp_diff_sets(tail(ks), defined, (acc if (k in defined) else map_put(acc, k, True)))

# Render the Pass 1 (type/import/export) half of a split `(module ...)` and return saved state for its Pass 2 half.
def xar_cpp_render_module_p1(form, env, stbl, annotate, docmap, doc_pfx):
    mname = str(head(tail(form)))
    mlow = string_downcase(mname)
    kw = xar_env_kw(env)
    ns = xar_cpp_fmt_mod_path(mname, kw)
    body = tail(tail(form))
    menv0 = xar_env_with_mod(xar_env_with_used(xar_cpp_env_empty(stbl), xar_env_used(env)), mlow, {}, {})
    menv = xar_cpp_env_seed_top_defs(body, menv0)
    last_val, last_ty, all_tys, raw_vals = xar_cpp_scope_last_defs(body, 0, menv, stbl, {}, {}, {}, {})
    mp1, mp2, msplit = xar_cpp_partition_scope(body, 0, raw_vals, None, None, {})
    need_fwd = xar_cpp_find_fwd_types(body, 0, last_ty, all_tys, {}, menv, stbl, {})
    type_fwds = xar_cpp_emit_fwd_types_loop(body, 0, last_ty, need_fwd, menv, stbl, None)
    menv1, mp1_str, msplit_st = xar_cpp_render_pass1(mp1, last_ty, all_tys, need_fwd, {}, msplit, {}, stbl, annotate, menv, docmap, doc_pfx, None)
    p1_inner = (type_fwds + mp1_str)
    p1_code = (
        ""
        if al_num_eq(al_len(p1_inner), 0)
        else ("namespace " + ns + " {\n\n" + p1_inner + "}  // namespace " + ns + "\n\n")
    )
    state = [ns, body, menv1, last_val, mp2, msplit, msplit_st, doc_pfx, al_bool((al_len(p1_code) > 0))]
    return (p1_code, state)

# Render Pass 1 forms (exports, imports, types, and modules in source order) before function forward decls.
def xar_cpp_render_pass1(items, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, acc):
    if (items is None):
        return (env, bytes_concat(reverse(acc)), split_states)
    else:
        item = head(items)
        idx = head(item)
        f = tail(item)
        rem = tail(items)
        hn = (str(head(f)) if (pairp(f) and symbolp(head(f))) else "")
        kw = xar_env_kw(env)
        cm = xar_env_curmod(env)
        if al_equal(hn, "import"):
            env2 = xar_cpp_env_apply_import(env, f, stbl)
            code = xar_cpp_render_import(tail(f), kw)
            next_is_imp = (
                pairp(rem) and
                (
                    pairp(tail(head(rem))) and
                    (symbolp(head(tail(head(rem)))) and al_equal(str(head(tail(head(rem)))), "import"))
                )
            )
            code2 = ((code + "\n") if ((not al_truthy(next_is_imp)) and (al_len(code) > 0)) else code)
            ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
            return xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env2, docmap, doc_pfx, cons(code2, cons(ann, acc)))
        elif al_equal(hn, "export"):
            code = ("// export: " + xar_cpp_sanitize_comment(string_join(xar_export_names(tail(f), None), ", "), None) + "\n\n")
            ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
            return xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(ann, acc)))
        elif al_equal(hn, "extern-c"):
            code = xar_render_extern_c(f, env, "cpp")
            ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
            return xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(ann, acc)))
        elif al_equal(hn, "export-c"):
            code = xar_render_export_c(f, env, "cpp")
            ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
            return xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(ann, acc)))
        elif al_truthy(xar_trait_form_p(f)):
            code = xar_cpp_render_trait_env(f, env, stbl)
            ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
            doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx)
            return xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
        elif al_equal(hn, "module"):
            cpfx = (("m:" + str(idx) + ":") if al_equal(doc_pfx, "t:") else "")
            if (idx in split_mods):
                p1_code, mstate = xar_cpp_render_module_p1(f, env, stbl, annotate, docmap, cpfx)
                ann = (xar_cpp_annotate_line(f) if (al_truthy(annotate) and (al_len(p1_code) > 0)) else "")
                doc = (xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx) if (al_len(p1_code) > 0) else "")
                acc2 = (cons(p1_code, cons(doc, cons(ann, acc))) if (al_len(p1_code) > 0) else acc)
                return xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, map_put(split_states, idx, mstate), stbl, annotate, env, docmap, doc_pfx, acc2)
            else:
                code = xar_cpp_render_module_env(f, env, stbl, annotate, docmap, cpfx)
                ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
                doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx)
                return xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
        else:
            _ts, traw, _tps = xar_split_type_hdr(head(tail(f)))
            cn = xar_cpp_decl_pascal(traw, cm, stbl, kw)
            tlow = string_downcase(traw)
            if (not al_equal(last_ty.get(cn), idx)):
                return xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, acc)
            else:
                undef_set = xar_cpp_diff_sets(map_keys(all_tys), defined, {})
                code = (xar_cpp_render_defstruct_env(f, env, stbl, fwd_types, undef_set) if al_truthy(xar_str_eq2(hn, "struct", "defstruct")) else (xar_cpp_render_data_env(f, env, stbl, fwd_types, undef_set) if al_truthy(xar_str_eq2(hn, "data", "deftype")) else xar_cpp_render_type_alias_env(f, env, stbl)))
                ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
                doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx)
                return xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, map_put(defined, tlow, True), split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))

# Add both bare symbol and trailing `/member` suffix into `acc` so cross-module references match split-module forward decls.
def xar_cpp_add_member_refs(ks, acc):
    if (ks is None):
        return acc
    else:
        s = head(ks)
        sl = xar_last_slash_loop(s, 0, al_len(s), -1)
        a1 = map_put(acc, s, True)
        a2 = (
            map_put(a1, al_sub(s, al_wrap((sl + 1)), al_len(s)), True)
            if ((sl > 0) and (al_wrap((sl + 1)) < al_len(s)))
            else a1
        )
        return xar_cpp_add_member_refs(tail(ks), a2)

# Collect prototypes for functions inside a split module referenced by any earlier form in the enclosing scope.
def xar_cpp_collect_mod_needed_protos(body, idx, last_val, want_refs, menv, stbl, acc):
    if (body is None):
        return bytes_concat(reverse(acc))
    else:
        f = head(body)
        kw = xar_env_kw(menv)
        cm = xar_env_curmod(menv)
        fraw, ktag = xar_cpp_fn_form_info(f)
        is_surv = (
            al_bool((not (fraw is None))) and
            al_equal(last_val.get(xar_cpp_fn_name_for(fraw, cm, kw)), idx)
        )
        proto = (
            xar_cpp_render_defun_proto(f, ktag, menv, stbl)
            if (al_truthy(is_surv) and (fraw in want_refs))
            else ""
        )
        acc2 = (cons(proto, acc) if (al_len(proto) > 0) else acc)
        return xar_cpp_collect_mod_needed_protos(tail(body), al_wrap((idx + 1)), last_val, want_refs, menv, stbl, acc2)

# Emit `namespace M { protos... }` forward decls for split modules whose functions are referenced by earlier enclosing forms.
def xar_cpp_emit_split_mod_fwds(forms, idx, split_mods, split_states, seen_refs, stbl, acc):
    if (forms is None):
        return bytes_concat(reverse(acc))
    else:
        f = head(forms)
        rem = tail(forms)
        if (idx in split_mods):
            st = split_states.get(idx)
            ns = al_at(st, 0)
            body = al_at(st, 1)
            menv1 = al_at(st, 2)
            mlast_val = al_at(st, 3)
            want = xar_cpp_add_member_refs(map_keys(seen_refs), {})
            protos = xar_cpp_collect_mod_needed_protos(body, 0, mlast_val, want, menv1, stbl, None)
            blk = (
                ""
                if al_num_eq(al_len(protos), 0)
                else ("namespace " + ns + " {\n" + protos + "}  // namespace " + ns + "\n\n")
            )
            seen2 = xar_cpp_collect_form_refs(f, seen_refs)
            return xar_cpp_emit_split_mod_fwds(rem, al_wrap((idx + 1)), split_mods, split_states, seen2, stbl, (cons(blk, acc) if (al_len(blk) > 0) else acc))
        else:
            skip = (
                pairp(f) and
                (symbolp(head(f)) and (al_eq(head(f), sym("export")) or al_eq(head(f), sym("import"))))
            )
            seen2 = (seen_refs if al_truthy(skip) else xar_cpp_collect_form_refs(f, seen_refs))
            return xar_cpp_emit_split_mod_fwds(rem, al_wrap((idx + 1)), split_mods, split_states, seen2, stbl, acc)

# Render the Pass 2 (value definitions, internal forward decls, and init blocks) half of a split `(module ...)`.
def xar_cpp_render_module_p2(mstate, stbl, annotate, docmap):
    ns = al_at(mstate, 0)
    body = al_at(mstate, 1)
    menv1 = al_at(mstate, 2)
    mlast_val = al_at(mstate, 3)
    mp2 = al_at(mstate, 4)
    msplit = al_at(mstate, 5)
    msplit_st = al_at(mstate, 6)
    cpfx = al_at(mstate, 7)
    mfn_fwds, mfwd_set = xar_cpp_collect_fwd_decls_loop(body, 0, mlast_val, None, {}, menv1, stbl, None, {})
    msplit_fwds = (
        ""
        if al_num_eq(al_len(map_keys(msplit)), 0)
        else xar_cpp_emit_split_mod_fwds(body, 0, msplit, msplit_st, {}, stbl, None)
    )
    mp2_str = xar_cpp_render_pass2(mp2, mlast_val, msplit_st, map_put(stbl, "__cpp_fwd_fns", mfwd_set), annotate, menv1, docmap, cpfx, None)
    inner = (mfn_fwds + msplit_fwds + mp2_str)
    if al_num_eq(al_len(inner), 0):
        return ""
    else:
        return ("namespace " + ns + " {\n\n" + inner + "}  // namespace " + ns + "\n\n")

# Render Pass 2 forms (`def`/`defmacro`/`defvar`/split module values/top-level exprs) skipping shadowed redefinitions.
def xar_cpp_render_pass2(items, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, acc):
    if (items is None):
        return bytes_concat(reverse(acc))
    else:
        item = head(items)
        idx = head(item)
        f = tail(item)
        rem = tail(items)
        kw = xar_env_kw(env)
        cm = xar_env_curmod(env)
        if al_truthy(xar_impl_form_p(f)):
            code = xar_cpp_render_impl_env(f, env, stbl)
            ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
            doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx)
            return xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
        elif al_truthy(xar_cpp_is_fn_or_macro_p(f)):
            fraw, ktag = xar_cpp_fn_form_info(f)
            cn = xar_cpp_fn_name_for(fraw, cm, kw)
            if (not al_equal(last_val.get(cn), idx)):
                return xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, acc)
            else:
                code = xar_cpp_render_defun_env(f, ktag, env, stbl)
                ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
                doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx)
                return xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
        elif (pairp(f) and
            symbolp(head(f)) and
            al_equal(str(head(f)), "defvar") and
            (xar_proper_list_len(f) >= 2) and
            symbolp(head(tail(f)))):
            vn = xar_cpp_sanitize_ident(str(head(tail(f))), kw)
            if (not al_equal(last_val.get(vn), idx)):
                return xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, acc)
            else:
                vval = (
                    xar_cpp_render_expr(head(tail(tail(f))), env, stbl)
                    if (xar_proper_list_len(f) >= 3)
                    else "nullptr"
                )
                ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
                doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx)
                return xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, cons(("inline auto " + vn + " = " + vval + ";\n\n"), cons(doc, cons(ann, acc))))
        elif (pairp(f) and
            symbolp(head(f)) and
            al_equal(str(head(f)), "module") and
            (xar_proper_list_len(f) >= 2) and
            symbolp(head(tail(f)))):
            mstate = (None if (split_states is None) else split_states.get(idx))
            if (not (mstate is None)):
                code = xar_cpp_render_module_p2(mstate, stbl, annotate, docmap)
                had_p1 = al_at(mstate, 8)
                ann = (
                    xar_cpp_annotate_line(f)
                    if (al_truthy(annotate) and (not al_truthy(had_p1)) and (al_len(code) > 0))
                    else ""
                )
                doc = (
                    xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx)
                    if ((not al_truthy(had_p1)) and (al_len(code) > 0))
                    else ""
                )
                acc2 = (cons(code, cons(doc, cons(ann, acc))) if (al_len(code) > 0) else acc)
                return xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, acc2)
            else:
                cpfx = (("m:" + str(idx) + ":") if al_equal(doc_pfx, "t:") else "")
                code = xar_cpp_render_module_env(f, env, stbl, annotate, docmap, cpfx)
                ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
                doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx)
                return xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
        else:
            muts0 = xar_cpp_collect_muts(f, {})
            muts = (None if al_num_eq(al_len(map_keys(muts0)), 0) else muts0)
            stbl_in = map_put(xar_cpp_stbl_in_fn(stbl), "__cpp_muts", muts)
            code = ("[[maybe_unused]] static const int xar_init_" + str(idx) + " = []() -> int {\n" + xar_cpp_render_stmts([f], "void", 1, env, stbl_in, None, None) + "  return 0;\n}();\n\n")
            ann = (xar_cpp_annotate_line(f) if al_truthy(annotate) else "")
            return xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(ann, acc)))

# Render a full C++20 scope (top-level or namespace): type forward decls -> Pass 1 types/imports/modules -> O(N) struct/fn/macro/split-mod forward decls -> Pass 2 defs/inits.
def xar_cpp_render_scope(forms, env, stbl, annotate, docmap, doc_pfx):
    last_val, last_ty, all_tys, raw_vals = xar_cpp_scope_last_defs(forms, 0, env, stbl, {}, {}, {}, {})
    p1, p2, split_mods = xar_cpp_partition_scope(forms, 0, raw_vals, None, None, {})
    need_fwd = xar_cpp_find_fwd_types(forms, 0, last_ty, all_tys, {}, env, stbl, {})
    type_fwds = xar_cpp_emit_fwd_types_loop(forms, 0, last_ty, need_fwd, env, stbl, None)
    env1, p1_str, split_states = xar_cpp_render_pass1(p1, last_ty, all_tys, need_fwd, {}, split_mods, {}, stbl, annotate, env, docmap, doc_pfx, None)
    fn_fwds0, fwd_set = xar_cpp_collect_fwd_decls_loop(forms, 0, last_val, raw_vals, {}, env1, stbl, None, {})
    fn_fwds = (
        ""
        if al_num_eq(al_len(fn_fwds0), 0)
        else (xar_cpp_collect_struct_fwds_loop(forms, 0, last_ty, env1, stbl, None) + fn_fwds0)
    )
    split_fwds = (
        ""
        if al_num_eq(al_len(map_keys(split_mods)), 0)
        else xar_cpp_emit_split_mod_fwds(forms, 0, split_mods, split_states, {}, stbl, None)
    )
    p2_str = xar_cpp_render_pass2(p2, last_val, split_states, map_put(stbl, "__cpp_fwd_fns", fwd_set), annotate, env1, docmap, doc_pfx, None)
    return (type_fwds + p1_str + fn_fwds + split_fwds + p2_str)

# Render a `(module ...)` block as a C++20 `namespace mod::path { ... }  // namespace mod::path` block.
def xar_cpp_render_module_env(form, env, stbl, annotate, docmap, doc_pfx):
    mname = str(head(tail(form)))
    mlow = string_downcase(mname)
    kw = xar_env_kw(env)
    ns = xar_cpp_fmt_mod_path(mname, kw)
    body = tail(tail(form))
    menv0 = xar_env_with_mod(xar_env_with_used(xar_cpp_env_empty(stbl), xar_env_used(env)), mlow, {}, {})
    menv = xar_cpp_env_seed_top_defs(body, menv0)
    bstr = xar_cpp_render_scope(body, menv, stbl, annotate, docmap, doc_pfx)
    return ("namespace " + ns + " {\n\n" + bstr + "}  // namespace " + ns + "\n\n")

# Emit lightweight C++20 definitions only for the `Al*` types and `sexp`/`al_*` helpers referenced in the rendered body.
def xar_cpp_prelude_code(used):
    return ((
        ("struct AlSym {\n" + "  std::string name;\n" + "  bool operator==(const AlSym&) const = default;\n" + "};\n" + "template <> struct std::hash<AlSym> {\n" + "  std::size_t operator()(const AlSym& s) const noexcept { return std::hash<std::string>{}(s.name); }\n" + "};\n\n")
        if (("AlSym" in used) or ("al_sym" in used))
        else ""
    ) + (
        ("template <typename M = void>\n" + "struct AlPid {\n" + "  int64_t id{};\n" + "  AlPid() = default;\n" + "  AlPid(int64_t v) : id(v) {}\n" + "  template <typename U, std::enable_if_t<!std::is_same_v<U, M> && (std::is_void_v<U> || std::is_void_v<M>), int> = 0>\n" + "  AlPid(const AlPid<U>& o) : id(o.id) {}\n" + "  operator int64_t() const { return id; }\n" + "  bool operator==(const AlPid&) const = default;\n" + "};\n\n")
        if ("AlPid" in used)
        else ""
    ) + (
        ("template <typename T, typename U> struct al_box_accepts : std::is_same<T, U> {};\n" + "template <typename... Alts, typename U>\n" + "struct al_box_accepts<std::variant<Alts...>, U>\n" + "  : std::bool_constant<std::is_same_v<std::variant<Alts...>, U> || (std::is_same_v<Alts, U> || ...)> {};\n" + "template <typename T> struct AlBox {\n" + "  std::shared_ptr<T> ptr;\n" + "  AlBox() = default;\n" + "  AlBox(std::nullptr_t) : ptr(nullptr) {}\n" + "  AlBox(std::shared_ptr<T> p) : ptr(std::move(p)) {}\n" + "  template <typename U, std::enable_if_t<al_box_accepts<T, std::decay_t<U>>::value, int> = 0>\n" + "  AlBox(U&& v) : ptr(std::make_shared<T>(std::forward<U>(v))) {}\n" + "  const T& operator*() const { return *ptr; }\n" + "  T& operator*() { return *ptr; }\n" + "  const T* operator->() const { return ptr.get(); }\n" + "  T* operator->() { return ptr.get(); }\n" + "  explicit operator bool() const { return ptr != nullptr; }\n" + "  bool is_null() const { return ptr == nullptr; }\n" + "  operator const T&() const { return *ptr; }\n" + "};\n\n")
        if (("AlBox" in used) or ("al_unbox" in used))
        else ""
    ) + (
        ("struct AlVal {\n" + "  enum class Kind : uint8_t { Nil, Bool, Int, F64, Str, Sym, Other } kind = Kind::Nil;\n" + "  int64_t iv = 0;\n" + "  double fv = 0.0;\n" + "  std::string sv{};\n" + "  AlVal() = default;\n" + "  AlVal(std::nullptr_t) : kind(Kind::Nil) {}\n" + "  AlVal(bool b) : kind(b ? Kind::Bool : Kind::Nil), iv(b ? 1 : 0) {}\n" + "  template <typename T, std::enable_if_t<std::is_integral_v<std::decay_t<T>> && !std::is_same_v<std::decay_t<T>, bool>, int> = 0>\n" + "  AlVal(T x) : kind(Kind::Int), iv(static_cast<int64_t>(x)) {}\n" + "  template <typename T, std::enable_if_t<std::is_floating_point_v<std::decay_t<T>>, int> = 0>\n" + "  AlVal(T x) : kind(Kind::F64), fv(static_cast<double>(x)) {}\n" + "  AlVal(std::string s) : kind(Kind::Str), sv(std::move(s)) {}\n" + "  AlVal(const char* s) : kind(s ? Kind::Str : Kind::Nil), sv(s ? s : \"\") {}\n" + "  AlVal(const AlVal&) = default;\n" + "  AlVal(AlVal&&) = default;\n" + "  AlVal& operator=(const AlVal&) = default;\n" + "  AlVal& operator=(AlVal&&) = default;\n" + "  template <typename T, std::enable_if_t<\n" + "    !std::is_same_v<std::decay_t<T>, AlVal> &&\n" + "    !std::is_same_v<std::decay_t<T>, std::nullptr_t> &&\n" + "    !std::is_same_v<std::decay_t<T>, bool> &&\n" + "    !std::is_integral_v<std::decay_t<T>> &&\n" + "    !std::is_floating_point_v<std::decay_t<T>> &&\n" + "    !std::is_same_v<std::decay_t<T>, std::string> &&\n" + "    !std::is_same_v<std::decay_t<T>, const char*> &&\n" + "    !std::is_same_v<std::decay_t<T>, char*>, int> = 0>\n" + "  AlVal(T&& x) : kind(Kind::Other) {\n" + "    if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) {\n" + "      kind = Kind::Sym; sv = x.name;\n" + "    } else if constexpr (requires { x.has_value(); *x; }) {\n" + "      if (x.has_value()) *this = AlVal(*x);\n" + "      else kind = Kind::Nil;\n" + "    } else { (void)x; }\n" + "  }\n" + "  bool is_null() const { return kind == Kind::Nil; }\n" + "  bool is_int() const { return kind == Kind::Int; }\n" + "  bool is_f64() const { return kind == Kind::F64; }\n" + "  bool is_str() const { return kind == Kind::Str; }\n" + "  bool is_sym() const { return kind == Kind::Sym; }\n" + "  explicit operator bool() const { return !is_null(); }\n" + "  operator int64_t() const { return kind == Kind::Int ? iv : (kind == Kind::F64 ? static_cast<int64_t>(fv) : 0); }\n" + "  explicit operator double() const { return kind == Kind::F64 ? fv : (kind == Kind::Int ? static_cast<double>(iv) : 0.0); }\n" + "  operator std::string() const { return sv; }\n" + (
            "  operator AlSym() const { return AlSym{sv}; }\n"
            if (("AlSym" in used) or ("al_sym" in used))
            else ""
        ) + "  template <typename T> operator std::vector<T>() const { return {}; }\n" + "  template <typename K, typename V> operator std::unordered_map<K, V>() const { return {}; }\n" + "  template <typename A, typename B> operator std::pair<A, B>() const { return {}; }\n" + "  template <typename... Ts> operator std::tuple<Ts...>() const { return {}; }\n" + "  template <typename T> const T* try_as() const { return nullptr; }\n" + "  template <typename... Args> AlVal operator()(Args&&...) const { return {}; }\n" + "  AlVal operator-() const {\n" + "    if (kind == Kind::Int) return AlVal(static_cast<int64_t>(0ULL - static_cast<uint64_t>(iv)));\n" + "    if (kind == Kind::F64) return AlVal(-fv);\n" + "    return {};\n" + "  }\n" + "  AlVal operator~() const { return kind == Kind::Int ? AlVal(~iv) : AlVal{}; }\n" + "  bool operator!() const { return is_null(); }\n" + "  template <typename T> static constexpr bool is_mix_v = std::is_arithmetic_v<std::decay_t<T>> || std::is_same_v<std::decay_t<T>, std::nullptr_t> || std::is_same_v<std::decay_t<T>, std::string> || std::is_same_v<std::decay_t<T>, const char*>;\n" + "  template <typename A, typename B> static constexpr bool is_mixed_pair_v = (std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>) || (is_mix_v<A> && std::is_same_v<std::decay_t<B>, AlVal>);\n" + "  friend AlVal operator+(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) + static_cast<uint64_t>(b.iv)));\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv + b.fv);\n" + "    return {};\n" + "  }\n" + "  friend AlVal operator-(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) - static_cast<uint64_t>(b.iv)));\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv - b.fv);\n" + "    return {};\n" + "  }\n" + "  friend AlVal operator*(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) * static_cast<uint64_t>(b.iv)));\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv * b.fv);\n" + "    return {};\n" + "  }\n" + "  friend AlVal operator/(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv / b.fv);\n" + "    return {};\n" + "  }\n" + "  friend AlVal operator%(const AlVal&, const AlVal&) { return {}; }\n" + "  friend AlVal operator<<(const AlVal&, const AlVal&) { return {}; }\n" + "  friend AlVal operator>>(const AlVal&, const AlVal&) { return {}; }\n" + "  friend AlVal operator&(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv & b.iv) : AlVal{}; }\n" + "  friend AlVal operator|(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv | b.iv) : AlVal{}; }\n" + "  friend AlVal operator^(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv ^ b.iv) : AlVal{}; }\n" + "  friend bool operator==(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind != b.kind) return false;\n" + "    switch (a.kind) {\n" + "      case Kind::Nil: return true;\n" + "      case Kind::Bool:\n" + "      case Kind::Int: return a.iv == b.iv;\n" + "      case Kind::F64: return a.fv == b.fv;\n" + "      case Kind::Str:\n" + "      case Kind::Sym: return a.sv == b.sv;\n" + "      default: return false;\n" + "    }\n" + "  }\n" + "  friend bool operator<(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv < b.iv;\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv < b.fv;\n" + "    return false;\n" + "  }\n" + "  friend bool operator<=(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv <= b.iv;\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv <= b.fv;\n" + "    return false;\n" + "  }\n" + "  friend bool operator>(const AlVal& a, const AlVal& b) { return b < a; }\n" + "  friend bool operator>=(const AlVal& a, const AlVal& b) { return b <= a; }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator+(const A& a, const B& b) { return AlVal(a) + AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator-(const A& a, const B& b) { return AlVal(a) - AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator*(const A& a, const B& b) { return AlVal(a) * AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator/(const A& a, const B& b) { return AlVal(a) / AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator%(const A& a, const B& b) { return AlVal(a) % AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator&(const A& a, const B& b) { return AlVal(a) & AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator|(const A& a, const B& b) { return AlVal(a) | AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator^(const A& a, const B& b) { return AlVal(a) ^ AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>, int> = 0> friend bool operator==(const A& a, const B& b) { return a == AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<(const A& a, const B& b) { return AlVal(a) < AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<=(const A& a, const B& b) { return AlVal(a) <= AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>(const A& a, const B& b) { return AlVal(b) < AlVal(a); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>=(const A& a, const B& b) { return AlVal(b) <= AlVal(a); }\n" + "};\n" + "template <> struct std::hash<AlVal> {\n" + "  std::size_t operator()(const AlVal& v) const noexcept {\n" + "    return std::hash<int64_t>{}(v.iv) ^ std::hash<std::string>{}(v.sv);\n" + "  }\n" + "};\n\n")
        if ("AlVal" in used)
        else ""
    ) + (
        ("struct AlPair {\n" + "  AlVal head;\n" + "  AlVal tail;\n" + "  template <typename A, typename B>\n" + "  operator std::pair<A, B>() const { return {static_cast<A>(head), static_cast<B>(tail)}; }\n" + "};\n\n")
        if ("AlPair" in used)
        else ""
    ) + ("using AlMap = std::unordered_map<AlVal, AlVal>;\n\n" if ("AlMap" in used) else "") + (
        "inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }\n"
        if ("al_sym" in used)
        else ""
    ) + (
        "template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }\n"
        if ("sexp" in used)
        else ""
    ) + (
        "template <typename... Args> inline AlVal al_list(Args&&...) { return {}; }\n"
        if ("al_list" in used)
        else ""
    ) + (
        ("template <typename T> inline bool al_is_null(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return true; }\n" + "  else if constexpr (std::is_same_v<D, bool>) return !x;\n" + "  else if constexpr (requires { x.is_null(); }) return x.is_null();\n" + "  else if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_is_null(*x);\n" + "  else if constexpr (requires { x.has_value(); }) return !x.has_value();\n" + "  else if constexpr (std::is_pointer_v<std::remove_cv_t<std::remove_reference_t<T>>>) return x == nullptr;\n" + "  else { (void)x; return false; }\n" + "}\n")
        if ("al_is_null" in used)
        else ""
    ) + (
        ("template <typename T> inline bool al_list_empty(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);\n" + "  else if constexpr (!std::is_same_v<D, std::string> &&\n" + "                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();\n" + "  else return al_is_null(x);\n" + "}\n")
        if ("al_list_empty" in used)
        else ""
    ) + (
        "template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }\n"
        if ("al_truthy" in used)
        else ""
    ) + (
        ("template <typename R, typename T> inline R al_narrow(T&& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_same_v<D, R>) return static_cast<T&&>(x);\n" + "  else if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return R{}; }\n" + "  else if constexpr (requires { typename R::value_type; std::declval<const R&>().has_value(); *std::declval<const R&>(); }) {\n" + "    if constexpr (requires { x.is_null(); }) return x.is_null() ? R{} : R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));\n" + "    else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? R(al_narrow<typename R::value_type>(*x)) : R{};\n" + "    else return R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));\n" + "  } else if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_narrow<R>(*x) : R{};\n" + "  else if constexpr (!std::is_pointer_v<D> && requires { static_cast<bool>(x); *x; }) return static_cast<bool>(x) ? al_narrow<R>(*x) : R{};\n" + "  else if constexpr (!std::is_same_v<R, std::string> && !std::is_same_v<D, std::string> &&\n" + "                     requires { typename R::value_type; std::declval<R&>().push_back(std::declval<typename R::value_type>()); } &&\n" + "                     requires { x.begin(); x.end(); x.size(); }) {\n" + "    R out;\n" + "    if constexpr (requires { out.reserve(x.size()); }) out.reserve(x.size());\n" + "    for (const auto& e : x) out.push_back(al_narrow<typename R::value_type>(e));\n" + "    return out;\n" + "  } else { (void)x; return R{}; }\n" + "}\n")
        if ("al_narrow" in used)
        else ""
    ) + (
        "template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }\n"
        if ("al_and" in used)
        else ""
    ) + (
        "template <typename A, typename F> inline AlVal al_or(const A& a, F&& b) { return al_truthy(a) ? AlVal(a) : AlVal(b()); }\n"
        if ("al_or" in used)
        else ""
    ) + (
        ("template <typename F1, typename F2> inline auto al_if(bool c, F1&& a, F2&& b) {\n" + "  using R1 = std::decay_t<std::invoke_result_t<F1>>;\n" + "  using R2 = std::decay_t<std::invoke_result_t<F2>>;\n" + "  if constexpr (std::is_same_v<R1, R2>) {\n" + "    return c ? a() : b();\n" + "  } else if constexpr ((std::is_same_v<R1, std::string> && !std::is_same_v<R2, std::nullptr_t> && std::is_convertible_v<R2, std::string_view>) ||\n" + "                       (std::is_same_v<R2, std::string> && !std::is_same_v<R1, std::nullptr_t> && std::is_convertible_v<R1, std::string_view>)) {\n" + "    return c ? std::string(a()) : std::string(b());\n" + "  } else if constexpr (std::is_integral_v<R1> && !std::is_same_v<R1, bool> &&\n" + "                       std::is_integral_v<R2> && !std::is_same_v<R2, bool>) {\n" + "    return c ? static_cast<int64_t>(a()) : static_cast<int64_t>(b());\n" + "  } else {\n" + "    return c ? AlVal(a()) : AlVal(b());\n" + "  }\n" + "}\n")
        if ("al_if" in used)
        else ""
    ) + (
        ("template <typename T> struct al_is_tuple : std::false_type {};\n" + "template <typename... Ts> struct al_is_tuple<std::tuple<Ts...>> : std::true_type {};\n" + "template <typename T> inline auto al_first_val(T&& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (al_is_tuple<D>::value) {\n" + "    if constexpr (std::tuple_size_v<D> > 0) return std::get<0>(std::forward<T>(x));\n" + "    else return nullptr;\n" + "  } else {\n" + "    return std::forward<T>(x);\n" + "  }\n" + "}\n")
        if ("al_first_val" in used)
        else ""
    ) + (
        ("template <typename T> inline const T& al_unbox(const T& x) { return x; }\n" + "template <typename... Alts> inline const std::variant<Alts...>& al_unbox(const AlBox<std::variant<Alts...>>& x) { return *x.ptr; }\n")
        if ("al_unbox" in used)
        else ""
    ) + (
        "inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }\n"
        if (("al_shl" in used) or
            ("al_shr" in used) or
            ("al_fx_add" in used) or
            ("al_fx_sub" in used) or
            ("al_fx_mul" in used) or
            ("al_fx_div" in used) or
            ("al_fx_neg" in used))
        else ""
    ) + (
        ("template <typename A, typename B> inline auto al_div(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {\n" + "    return static_cast<double>(a) / static_cast<double>(b);\n" + "  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);\n" + "    if (y == 0) throw std::runtime_error(\"division by zero\");\n" + "    if (x == (-9223372036854775807LL - 1) && y == -1) return static_cast<int64_t>(-9223372036854775807LL - 1);\n" + "    const int64_t q = x / y, r = x % y;\n" + "    return (r != 0 && ((x < 0) != (y < 0))) ? (q - 1) : q;\n" + "  } else { (void)a; (void)b; return AlVal{}; }\n" + "}\n")
        if (("al_div" in used) or ("al_fx_div" in used))
        else ""
    ) + (
        ("template <typename A, typename B> inline auto al_fx_div(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(al_div(a, b)));\n" + "  } else { return al_div(a, b); }\n" + "}\n")
        if ("al_fx_div" in used)
        else ""
    ) + (
        ("template <typename A, typename B> inline auto al_mod(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);\n" + "    if (y == 0) throw std::runtime_error(\"modulo by zero\");\n" + "    if (x == (-9223372036854775807LL - 1) && y == -1) return int64_t{0};\n" + "    const int64_t m = x % y;\n" + "    return (m != 0 && ((m < 0) != (y < 0))) ? (m + y) : m;\n" + "  } else { (void)a; (void)b; return AlVal{}; }\n" + "}\n")
        if ("al_mod" in used)
        else ""
    ) + (
        ("template <typename A, typename B> inline auto al_shl(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) << (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL));\n" + "  } else { (void)a; (void)b; return AlVal{}; }\n" + "}\n")
        if ("al_shl" in used)
        else ""
    ) + (
        ("template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);\n" + "  } else { (void)a; (void)b; return AlVal{}; }\n" + "}\n")
        if ("al_shr" in used)
        else ""
    ) + (
        ("template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));\n" + "  } else { return AlVal(a) + AlVal(b); }\n" + "}\n")
        if ("al_fx_add" in used)
        else ""
    ) + (
        ("template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));\n" + "  } else { return AlVal(a) - AlVal(b); }\n" + "}\n")
        if ("al_fx_sub" in used)
        else ""
    ) + (
        ("template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));\n" + "  } else { return AlVal(a) * AlVal(b); }\n" + "}\n")
        if ("al_fx_mul" in used)
        else ""
    ) + (
        ("template <typename A> inline auto al_fx_neg(const A& a) {\n" + "  using DA = std::decay_t<A>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool>) {\n" + "    return al_fx_wrap(0ULL - static_cast<uint64_t>(static_cast<int64_t>(a)));\n" + "  } else if constexpr (std::is_floating_point_v<DA>) {\n" + "    return -static_cast<double>(a);\n" + "  } else { return -AlVal(a); }\n" + "}\n")
        if ("al_fx_neg" in used)
        else ""
    ) + (
        ("template <typename A> inline auto al_neg(const A& a) {\n" + "  using DA = std::decay_t<A>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool>) {\n" + "    return static_cast<int64_t>(0ULL - static_cast<uint64_t>(static_cast<int64_t>(a)));\n" + "  } else if constexpr (std::is_floating_point_v<DA>) {\n" + "    return -static_cast<double>(a);\n" + "  } else { return -AlVal(a); }\n" + "}\n")
        if ("al_neg" in used)
        else ""
    ) + (
        ("template <typename A, typename B> inline bool al_eq(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }\n" + "  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {\n" + "    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }\n" + "    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }\n" + "    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }\n" + "    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }\n" + "    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }\n" + "    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }\n" + "    else { (void)a; (void)b; return false; }\n" + "  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;\n" + "  else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);\n" + "  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) return static_cast<double>(a) == static_cast<double>(b);\n" + "  else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) return std::string_view(a) == std::string_view(b);\n" + "  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;\n" + "  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);\n" + "  else { (void)a; (void)b; return false; }\n" + "}\n")
        if ("al_eq" in used)
        else ""
    ) + (
        ("template <typename A, typename B> inline bool al_equal(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }\n" + "  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {\n" + "    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }\n" + "    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }\n" + "    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }\n" + "    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }\n" + "    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }\n" + "    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }\n" + "    else { (void)a; (void)b; return false; }\n" + "  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;\n" + "  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {\n" + "    const double x = static_cast<double>(a), y = static_cast<double>(b);\n" + "    return ((x != x) && (y != y)) || x == y;\n" + "  } else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) {\n" + "    return std::string_view(a) == std::string_view(b);\n" + "  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);\n" + "  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;\n" + "  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);\n" + "  else { (void)a; (void)b; return false; }\n" + "}\n")
        if ("al_equal" in used)
        else ""
    ) + (
        ("template <typename H, typename T> inline auto al_cons(H&& h, const T& t) {\n" + "  using DT = std::decay_t<T>;\n" + "  if constexpr (requires { t.begin(); t.end(); t.size(); typename DT::value_type; requires !std::is_same_v<DT, std::string>; }) {\n" + "    using E = typename DT::value_type;\n" + "    if constexpr (std::is_constructible_v<E, H>) {\n" + "      DT r; r.reserve(t.size() + 1); r.push_back(E(std::forward<H>(h))); r.insert(r.end(), t.begin(), t.end()); return r;\n" + "    } else if constexpr (requires { h.has_value(); *h; requires std::is_constructible_v<E, decltype(*h)>; }) {\n" + "      DT r; r.reserve(t.size() + 1); r.push_back(h.has_value() ? E(*h) : E{}); r.insert(r.end(), t.begin(), t.end()); return r;\n" + "    } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }\n" + "  } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }\n" + "}\n")
        if ("al_cons" in used)
        else ""
    ) + (
        ("template <typename C> inline auto al_head(const C& xs) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { xs.first; xs.second; }) return xs.first;\n" + "  else if constexpr (requires { xs.head; }) return xs.head;\n" + "  else if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<D, std::string>) return xs.empty() ? typename D::value_type{} : static_cast<typename D::value_type>(xs.front());\n" + "  else { (void)xs; return AlVal{}; }\n" + "}\n")
        if ("al_head" in used)
        else ""
    ) + (
        ("template <typename C> inline auto al_tail(const C& xs) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { xs.first; xs.second; }) return xs.second;\n" + "  else if constexpr (requires { xs.tail; }) return xs.tail;\n" + "  else if constexpr (requires { xs.begin(); xs.end(); xs.empty(); } && !std::is_same_v<D, std::string>) {\n" + "    if (xs.empty()) return D{};\n" + "    auto it = xs.begin(); ++it;\n" + "    return D(it, xs.end());\n" + "  } else { (void)xs; return AlVal{}; }\n" + "}\n")
        if ("al_tail" in used)
        else ""
    ) + (
        ("template <typename C, typename D> inline auto al_list_head_or(const C& xs, const D& d) {\n" + "  using DC = std::decay_t<C>;\n" + "  if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<DC, std::string>) {\n" + "    using E = typename DC::value_type;\n" + "    return xs.empty() ? static_cast<E>(d) : xs.front();\n" + "  } else { (void)xs; return AlVal(d); }\n" + "}\n")
        if ("al_list_head_or" in used)
        else ""
    ) + (
        ("template <typename T> inline bool al_is_pair(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (requires { x.head; x.tail; } || requires { x.first; x.second; }) { (void)x; return true; }\n" + "  else if constexpr (requires { x.empty(); } && !std::is_same_v<D, std::string>) return !x.empty();\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_pair(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
        if ("al_is_pair" in used)
        else ""
    ) + (
        ("template <typename T> inline bool al_is_vec(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
        if ("al_is_vec" in used)
        else ""
    ) + (
        ("template <typename T> inline bool al_is_sym(const T& x) {\n" + "  if constexpr (requires { x.is_sym(); }) return x.is_sym();\n" + "  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) { (void)x; return true; }\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_sym(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
        if ("al_is_sym" in used)
        else ""
    ) + (
        ("template <typename T> inline bool al_is_str(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }\n" + "  else if constexpr (requires { x.is_str(); }) return x.is_str();\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
        if ("al_is_str" in used)
        else ""
    ) + (
        ("template <typename T> inline bool al_is_int(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }\n" + "  else if constexpr (requires { x.is_int(); }) return x.is_int();\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
        if ("al_is_int" in used)
        else ""
    ) + (
        ("template <typename T> inline bool al_is_f64(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }\n" + "  else if constexpr (requires { x.is_f64(); }) return x.is_f64();\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
        if ("al_is_f64" in used)
        else ""
    ) + (
        ("template <typename T> inline bool al_is_map(const T& x) {\n" + "  if constexpr (requires { typename std::decay_t<T>::mapped_type; }) { (void)x; return true; }\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_map(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
        if ("al_is_map" in used)
        else ""
    ) + (
        "template <typename T> inline bool al_is_list(const T& x) { return al_is_null(x) || al_is_pair(x); }\n"
        if ("al_is_list" in used)
        else ""
    ) + (
        "template <typename T> inline bool al_is_future(const T&) { return false; }\n"
        if ("al_is_future" in used)
        else ""
    ) + (
        "template <typename T> inline bool al_is_pid(const T& x) { return al_is_int(x); }\n"
        if ("al_is_pid" in used)
        else ""
    ) + (
        "template <typename T> inline bool al_is_fn(const T&) { return false; }\n"
        if ("al_is_fn" in used)
        else ""
    ) + (
        ("template <typename T> inline int64_t al_int(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);\n" + "  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);\n" + "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<int64_t>(x);\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;\n" + "  else { (void)x; return 0; }\n" + "}\n")
        if ("al_int" in used)
        else ""
    ) + (
        ("template <typename T> inline double al_f64(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_arithmetic_v<D> && !std::is_same_v<D, bool>) return static_cast<double>(x);\n" + "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<double>(x);\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_f64(*x) : 0.0;\n" + "  else { (void)x; return 0.0; }\n" + "}\n")
        if ("al_f64" in used)
        else ""
    ) + (
        ("template <typename T> inline std::string al_str(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_same_v<D, std::string>) return x;\n" + "  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>) return std::string(x);\n" + "  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return x ? std::string(x) : std::string{};\n" + "  else if constexpr (std::is_same_v<D, std::string_view>) return std::string(x);\n" + "  else if constexpr (std::is_same_v<D, bool>) return x ? \"t\" : \"nil\";\n" + "  else if constexpr (std::is_integral_v<D>) return std::to_string(static_cast<int64_t>(x));\n" + "  else if constexpr (std::is_floating_point_v<D>) return std::to_string(static_cast<double>(x));\n" + "  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) return x.name;\n" + "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<std::string>(x);\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_str(*x) : std::string(\"nil\");\n" + "  else { (void)x; return {}; }\n" + "}\n")
        if ("al_str" in used)
        else ""
    ) + (
        ("template <typename C, typename I> inline auto al_at(const C& c, const I& idx) {\n" + "  using D = std::decay_t<C>;\n" + "  const int64_t raw = al_int(idx);\n" + "  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {\n" + "    const int64_t n = static_cast<int64_t>(c.size());\n" + "    const int64_t k = raw < 0 ? raw + n : raw;\n" + "    if (k < 0 || k >= n) throw std::out_of_range(\"al_at\");\n" + "    return static_cast<int64_t>(static_cast<unsigned char>(c[static_cast<std::size_t>(k)]));\n" + "  } else if constexpr (requires { c.size(); c[std::size_t{0}]; typename D::value_type; }) {\n" + "    const int64_t n = static_cast<int64_t>(c.size());\n" + "    const int64_t k = raw < 0 ? raw + n : raw;\n" + "    if (k < 0 || k >= n) throw std::out_of_range(\"al_at\");\n" + "    return c[static_cast<std::size_t>(k)];\n" + "  } else { (void)c; (void)raw; return AlVal{}; }\n" + "}\n")
        if ("al_at" in used)
        else ""
    ) + (
        ("template <std::size_t I, typename C> inline auto al_at_c(const C& c) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { std::tuple_size<D>::value; }) {\n" + "    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);\n" + "    else return AlVal{};\n" + "  } else { return al_at(c, static_cast<int64_t>(I)); }\n" + "}\n")
        if ("al_at_c" in used)
        else ""
    ) + (
        "template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }\n"
        if ("al_nth" in used)
        else ""
    ) + (
        "template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }\n"
        if ("al_vec_ref" in used)
        else ""
    ) + (
        ("template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {\n" + "  using DC = std::decay_t<C>;\n" + "  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {\n" + "    using E = typename DC::value_type;\n" + "    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;\n" + "    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);\n" + "  } else { (void)c; (void)idx; return AlVal(d); }\n" + "}\n")
        if ("al_vec_get_or" in used)
        else ""
    ) + (
        ("template <typename C> inline auto al_vec_from_list(const C& xs) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;\n" + "  else { (void)xs; return std::vector<AlVal>{}; }\n" + "}\n")
        if ("al_vec_from_list" in used)
        else ""
    ) + (
        "template <typename C> inline std::vector<int64_t> al_i64_vec_from_list(const C&) { return {}; }\n"
        if ("al_i64_vec_from_list" in used)
        else ""
    ) + (
        "template <typename C> inline std::vector<double> al_f64_vec_from_list(const C&) { return {}; }\n"
        if ("al_f64_vec_from_list" in used)
        else ""
    ) + (
        "template <typename C> inline std::vector<float> al_f32_vec_from_list(const C&) { return {}; }\n"
        if ("al_f32_vec_from_list" in used)
        else ""
    ) + (
        "template <typename C> inline std::vector<int32_t> al_i32_vec_from_list(const C&) { return {}; }\n"
        if ("al_i32_vec_from_list" in used)
        else ""
    ) + (
        "template <typename C> inline std::vector<uint8_t> al_u8_vec_from_list(const C&) { return {}; }\n"
        if ("al_u8_vec_from_list" in used)
        else ""
    ) + (
        ("template <typename C> inline auto al_vec_sum(const C& xs) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { xs.begin(); xs.end(); typename D::value_type; requires !std::is_same_v<D, std::string> && std::is_arithmetic_v<typename D::value_type>; }) {\n" + "    using R = std::conditional_t<std::is_floating_point_v<typename D::value_type>, double, int64_t>;\n" + "    R acc = 0; for (const auto& v : xs) acc += static_cast<R>(v); return acc;\n" + "  } else { (void)xs; return int64_t{0}; }\n" + "}\n")
        if ("al_vec_sum" in used)
        else ""
    ) + (
        "inline std::vector<int32_t> al_i32_vec_make(int64_t n, int64_t v) { return std::vector<int32_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<int32_t>(v)); }\n"
        if ("al_i32_vec_make" in used)
        else ""
    ) + (
        "inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }\n"
        if ("al_i64_vec_make" in used)
        else ""
    ) + (
        "inline std::vector<double> al_f64_vec_make(int64_t n, double v) { return std::vector<double>(static_cast<std::size_t>(n > 0 ? n : 0), v); }\n"
        if ("al_f64_vec_make" in used)
        else ""
    ) + (
        "inline std::vector<float> al_f32_vec_make(int64_t n, double v) { return std::vector<float>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<float>(v)); }\n"
        if ("al_f32_vec_make" in used)
        else ""
    ) + (
        "inline std::vector<uint8_t> al_u8_vec_make(int64_t n, int64_t v) { return std::vector<uint8_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<uint8_t>(v)); }\n"
        if ("al_u8_vec_make" in used)
        else ""
    ) + (
        "inline std::vector<AlVal> al_vec_make(int64_t n, AlVal v) { return std::vector<AlVal>(static_cast<std::size_t>(n > 0 ? n : 0), std::move(v)); }\n"
        if ("al_vec_make" in used)
        else ""
    ) + (
        ("template <typename C, typename I, typename V> inline C al_vec_set(C c, const I& idx, const V& v) {\n" + "  if constexpr (requires { c.size(); c[std::size_t{0}]; typename C::value_type; }) {\n" + "    using E = typename C::value_type;\n" + "    const int64_t k = al_int(idx);\n" + "    if (k >= 0 && k < static_cast<int64_t>(c.size())) {\n" + "      if constexpr (std::is_integral_v<E> && !std::is_same_v<E, bool>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_int(v));\n" + "      else if constexpr (std::is_floating_point_v<E>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_f64(v));\n" + "      else c[static_cast<std::size_t>(k)] = static_cast<E>(v);\n" + "    }\n" + "  } else { (void)idx; (void)v; }\n" + "  return c;\n" + "}\n")
        if ("al_vec_set" in used)
        else ""
    ) + (
        ("template <typename C, typename V> inline C al_vec_push(C c, V&& v) {\n" + "  if constexpr (requires { typename C::value_type; c.push_back(static_cast<typename C::value_type>(v)); }) c.push_back(static_cast<typename C::value_type>(std::forward<V>(v)));\n" + "  else { (void)v; }\n" + "  return c;\n" + "}\n")
        if ("al_vec_push" in used)
        else ""
    ) + (
        ("template <typename C> inline auto al_vec_dot(const C& a, const C& b) {\n" + "  using E = typename std::decay_t<C>::value_type;\n" + "  using R = std::conditional_t<std::is_floating_point_v<E>, double, int64_t>;\n" + "  R acc = 0; const std::size_t n = a.size() < b.size() ? a.size() : b.size();\n" + "  for (std::size_t i = 0; i < n; ++i) acc += static_cast<R>(a[i]) * static_cast<R>(b[i]);\n" + "  return acc;\n" + "}\n")
        if ("al_vec_dot" in used)
        else ""
    ) + (
        ("template <typename C> inline int64_t al_u8_vec_find(const C& v, int64_t byte_val, int64_t start) {\n" + "  for (int64_t i = start < 0 ? 0 : start; i < static_cast<int64_t>(v.size()); ++i) {\n" + "    if (static_cast<int64_t>(v[static_cast<std::size_t>(i)]) == byte_val) return i;\n" + "  }\n" + "  return -1;\n" + "}\n")
        if ("al_u8_vec_find" in used)
        else ""
    ) + (
        ("template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {\n" + "  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());\n" + "  else { (void)b; }\n" + "  return a;\n" + "}\n")
        if ("al_append" in used)
        else ""
    ) + (
        ("template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {\n" + "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n" + "    for (const auto& e : xs) { if (al_equal(x, e)) return true; }\n" + "    return false;\n" + "  } else { (void)x; (void)xs; return false; }\n" + "}\n")
        if ("al_member" in used)
        else ""
    ) + (
        "template <typename K, typename C> inline AlVal al_assoc(const K&, const C&) { return nullptr; }\n"
        if ("al_assoc" in used)
        else ""
    ) + (
        ("template <typename C> inline int64_t al_len(const C& c) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());\n" + "  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;\n" + "  else if constexpr (requires { c.has_value(); *c; }) return c.has_value() ? al_len(*c) : int64_t{0};\n" + "  else if constexpr (requires { std::tuple_size<D>::value; }) { (void)c; return static_cast<int64_t>(std::tuple_size_v<D>); }\n" + "  else if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>) return static_cast<int64_t>(std::string_view(c).size());\n" + "  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return c ? static_cast<int64_t>(std::string_view(c).size()) : 0;\n" + "  else { (void)c; return 0; }\n" + "}\n")
        if ("al_len" in used)
        else ""
    ) + (
        ("template <typename C, typename I1, typename I2> inline auto al_sub(const C& c, const I1& a, const I2& b) {\n" + "  using D = std::decay_t<C>;\n" + "  const int64_t lo0 = al_int(a), hi0 = al_int(b);\n" + "  if constexpr (std::is_same_v<D, std::string>) {\n" + "    const int64_t n = static_cast<int64_t>(c.size());\n" + "    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);\n" + "    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);\n" + "    return c.substr(static_cast<std::size_t>(lo), static_cast<std::size_t>(hi - lo));\n" + "  } else if constexpr (requires { c.begin(); c.size(); }) {\n" + "    const int64_t n = static_cast<int64_t>(c.size());\n" + "    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);\n" + "    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);\n" + "    return D(c.begin() + lo, c.begin() + hi);\n" + "  } else { (void)c; (void)lo0; (void)hi0; return AlVal{}; }\n" + "}\n")
        if ("al_sub" in used)
        else ""
    ) + (
        ("template <typename... Args> inline std::string al_cat(const Args&... args) {\n" + "  std::string out;\n" + "  (out.append(al_str(args)), ...);\n" + "  return out;\n" + "}\n")
        if ("al_cat" in used)
        else ""
    ) + (
        ("template <typename M, typename K> inline auto al_get(const M& m, const K& k) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" + "    auto it = m.find(static_cast<typename DM::key_type>(k));\n" + "    return it != m.end() ? it->second : typename DM::mapped_type{};\n" + "  } else { (void)m; (void)k; return AlVal{}; }\n" + "}\n")
        if ("al_get" in used)
        else ""
    ) + (
        ("template <typename M, typename K, typename D> inline auto al_map_get_or(const M& m, const K& k, const D& d) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" + "    auto it = m.find(static_cast<typename DM::key_type>(k));\n" + "    return it != m.end() ? it->second : static_cast<typename DM::mapped_type>(d);\n" + "  } else { (void)m; (void)k; return AlVal(d); }\n" + "}\n")
        if ("al_map_get_or" in used)
        else ""
    ) + (
        ("template <typename M, typename K, typename V> inline auto al_put(const M& m, const K& k, const V& v) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" + "    DM r = m; r[static_cast<typename DM::key_type>(k)] = static_cast<typename DM::mapped_type>(v); return r;\n" + "  } else if constexpr (requires { m.size(); m[std::size_t{0}]; typename DM::value_type; } && !std::is_same_v<DM, std::string>) {\n" + "    DM r = m; const int64_t idx = al_int(k);\n" + "    if (idx >= 0 && idx < static_cast<int64_t>(r.size())) r[static_cast<std::size_t>(idx)] = static_cast<typename DM::value_type>(v);\n" + "    return r;\n" + "  } else { (void)m; (void)k; (void)v; return AlMap{}; }\n" + "}\n")
        if ("al_put" in used)
        else ""
    ) + (
        ("template <typename M, typename K> inline bool al_has(const M& m, const K& k) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {\n" + "    return m.find(static_cast<typename DM::key_type>(k)) != m.end();\n" + "  } else { (void)m; (void)k; return false; }\n" + "}\n")
        if ("al_has" in used)
        else ""
    ) + (
        ("template <typename M, typename K> inline auto al_del(const M& m, const K& k) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" + "    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;\n" + "  } else { (void)m; (void)k; return AlMap{}; }\n" + "}\n")
        if ("al_del" in used)
        else ""
    ) + (
        ("template <typename M> inline auto al_map_keys(const M& m) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; }) {\n" + "    std::vector<typename DM::key_type> out; out.reserve(m.size());\n" + "    for (const auto& kv : m) out.push_back(kv.first);\n" + "    return out;\n" + "  } else { (void)m; return std::vector<AlVal>{}; }\n" + "}\n")
        if ("al_map_keys" in used)
        else ""
    ) + (
        ("template <typename M> inline auto al_map_vals(const M& m) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::mapped_type; }) {\n" + "    std::vector<typename DM::mapped_type> out; out.reserve(m.size());\n" + "    for (const auto& kv : m) out.push_back(kv.second);\n" + "    return out;\n" + "  } else { (void)m; return std::vector<AlVal>{}; }\n" + "}\n")
        if ("al_map_vals" in used)
        else ""
    ) + (
        "inline AlVal al_apply(const AlVal&, const AlVal&) { return {}; }\n"
        if ("al_apply" in used)
        else ""
    ) + (
        "inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }\n"
        if ("al_assert" in used)
        else ""
    ) + (
        "[[noreturn]] inline AlVal al_error(const AlVal& msg) { throw std::runtime_error(al_str(msg)); }\n"
        if ("al_error" in used)
        else ""
    ) + (
        "inline AlVal al_big_int(const char* s) { return std::string(s); }\n"
        if ("al_big_int" in used)
        else ""
    ) + (
        "inline double al_nan() { return std::numeric_limits<double>::quiet_NaN(); }\n"
        if ("al_nan" in used)
        else ""
    ) + (
        "inline double al_inf(double sign) { return sign * std::numeric_limits<double>::infinity(); }\n"
        if ("al_inf" in used)
        else ""
    ) + (
        "template <typename F> inline AlVal al_catch_return(F&& fn) { try { return fn(); } catch (const AlVal& v) { return v; } }\n"
        if ("al_catch_return" in used)
        else ""
    ) + (
        "[[noreturn]] inline AlVal al_return_val(AlVal v) { throw v; }\n"
        if ("al_return_val" in used)
        else ""
    ) + (
        "template <typename F> inline AlVal al_future(F&& fn) { return fn(); }\n"
        if ("al_future" in used)
        else ""
    ) + ("inline AlVal al_force(AlVal f) { return f; }\n" if ("al_force" in used) else "") + ("inline AlVal al_recv() { return nullptr; }\n" if ("al_recv" in used) else "") + (
        "inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }\n"
        if ("al_recv_timeout" in used)
        else ""
    ) + ("inline AlVal al_quasiquote(AlVal x) { return x; }\n" if ("al_quasiquote" in used) else "") + ("inline AlVal al_unquote(AlVal x) { return x; }\n" if ("al_unquote" in used) else "") + (
        "inline AlVal al_unquote_splice(AlVal x) { return x; }\n"
        if ("al_unquote_splice" in used)
        else ""
    ) + (
        ("inline AlVal al_values() { return {}; }\n" + "template <typename First, typename... Rest> inline std::decay_t<First> al_values(First&& first, Rest&&...) { return std::forward<First>(first); }\n")
        if ("al_values" in used)
        else ""
    ) + (
        ("template <typename C> inline auto al_reverse(const C& xs) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());\n" + "  else return AlVal(xs);\n" + "}\n")
        if ("al_reverse" in used)
        else ""
    ) + (
        "inline std::string al_format_sexp(const AlVal&) { return {}; }\n"
        if ("al_format_sexp" in used)
        else ""
    ) + (
        ("template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {\n" + "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n" + "    std::string out; bool first = true;\n" + "    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }\n" + "    return out;\n" + "  } else { (void)xs; (void)sep; return {}; }\n" + "}\n")
        if ("al_string_join" in used)
        else ""
    ) + (
        ("inline std::string al_string_downcase(std::string s) {\n" + "  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }\n" + "  return s;\n" + "}\n")
        if ("al_string_downcase" in used)
        else ""
    ) + (
        ("inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {\n" + "  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;\n" + "  const auto pos = s.find(pat, static_cast<std::size_t>(start));\n" + "  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);\n" + "}\n")
        if ("al_string_find" in used)
        else ""
    ) + (
        ("inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {\n" + "  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;\n" + "  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;\n" + "}\n")
        if ("al_string_eq_at" in used)
        else ""
    ) + (
        ("inline std::string al_string_ref(const std::string& s, int64_t idx) {\n" + "  const int64_t n = static_cast<int64_t>(s.size()), k = idx < 0 ? idx + n : idx;\n" + "  if (k < 0 || k >= n) throw std::out_of_range(\"al_string_ref\");\n" + "  return std::string(1, s[static_cast<std::size_t>(k)]);\n" + "}\n")
        if ("al_string_ref" in used)
        else ""
    ) + (
        "inline std::string al_sha256(const std::string&) { return std::string(32, '\\0'); }\n"
        if ("al_sha256" in used)
        else ""
    ) + (
        "inline std::string al_hmac_sha256(const std::string&, const std::string&) { return std::string(32, '\\0'); }\n"
        if ("al_hmac_sha256" in used)
        else ""
    ) + ("inline AlVal al_print(const AlVal&) { return nullptr; }\n" if ("al_print" in used) else "") + (
        ("template <typename C> inline std::string al_bytes_concat(const C& xs) {\n" + "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n" + "    std::string out; for (const auto& s : xs) out += al_str(s); return out;\n" + "  } else { (void)xs; return {}; }\n" + "}\n")
        if ("al_bytes_concat" in used)
        else ""
    ) + (
        "inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }\n"
        if ("al_bytes_byte" in used)
        else ""
    ) + (
        ("inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {\n" + "  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;\n" + "  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));\n" + "  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);\n" + "}\n")
        if ("al_bytes_find_byte" in used)
        else ""
    ) + (
        ("inline int64_t al_bytes_skip_ws(const std::string& s, int64_t i) {\n" + "  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {\n" + "    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);\n" + "    if (c == 32 || c == 9 || c == 10 || c == 13) ++i; else break;\n" + "  }\n" + "  return i;\n" + "}\n")
        if ("al_bytes_skip_ws" in used)
        else ""
    ) + (
        ("inline int64_t al_bytes_scan_atom(const std::string& s, int64_t i) {\n" + "  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {\n" + "    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);\n" + "    if (c <= 32 || c == '(' || c == ')' || c == '\"' || c == ';') break;\n" + "    ++i;\n" + "  }\n" + "  return i;\n" + "}\n")
        if ("al_bytes_scan_atom" in used)
        else ""
    ) + (
        ("inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {\n" + "  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;\n" + "  const auto k = static_cast<std::size_t>(i);\n" + "  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |\n" + "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |\n" + "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |\n" + "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));\n" + "}\n")
        if ("al_bytes_u32_at" in used)
        else ""
    ) + (
        "inline std::string al_bytes_u32(int64_t) { return std::string(4, '\\0'); }\n"
        if ("al_bytes_u32" in used)
        else ""
    ) + (
        "inline std::string al_bytes_u64(int64_t) { return std::string(8, '\\0'); }\n"
        if ("al_bytes_u64" in used)
        else ""
    ) + (
        "inline std::string al_bytes_u16(int64_t) { return std::string(2, '\\0'); }\n"
        if ("al_bytes_u16" in used)
        else ""
    ) + (
        "inline std::string al_bytes_i64(int64_t) { return std::string(8, '\\0'); }\n"
        if ("al_bytes_i64" in used)
        else ""
    ) + (
        "inline AlVal al_bytes_write_file(const std::string&, const std::string&) { return nullptr; }\n"
        if ("al_bytes_write_file" in used)
        else ""
    ) + (
        "inline std::string al_bytes_read_file(const std::string&) { return {}; }\n"
        if ("al_bytes_read_file" in used)
        else ""
    ) + (
        "template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }\n"
        if ("al_try" in used)
        else ""
    ) + (
        "inline AlVal al_parse_lisp(const std::string&) { return {}; }\n"
        if ("al_parse_lisp" in used)
        else ""
    ) + (
        "inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }\n"
        if ("al_try_parse_lisp" in used)
        else ""
    ) + (
        "inline std::string al_read_file(const std::string&) { return {}; }\n"
        if ("al_read_file" in used)
        else ""
    ) + (
        "inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }\n"
        if ("al_write_file" in used)
        else ""
    ) + (
        "inline AlVal al_write_stdout(const std::string&) { return nullptr; }\n"
        if ("al_write_stdout" in used)
        else ""
    ) + (
        "inline AlVal al_write_stderr(const std::string&) { return nullptr; }\n"
        if ("al_write_stderr" in used)
        else ""
    ) + (
        "inline AlVal al_print_err(const AlVal&) { return nullptr; }\n"
        if ("al_print_err" in used)
        else ""
    ) + (
        "inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }\n"
        if ("al_sys_exec" in used)
        else ""
    ) + ("inline int64_t al_sys_time_ns() { return 0; }\n" if ("al_sys_time_ns" in used) else "") + (
        "inline AlVal al_sys_stat(const std::string&) { return nullptr; }\n"
        if ("al_sys_stat" in used)
        else ""
    ) + (
        "inline std::vector<std::string> al_sys_argv() { return {}; }\n"
        if ("al_sys_argv" in used)
        else ""
    ) + (
        "inline AlVal al_sys_env(const std::string&) { return nullptr; }\n"
        if ("al_sys_env" in used)
        else ""
    ) + (
        "inline int64_t al_sys_mkdir(const std::string&) { return 0; }\n"
        if ("al_sys_mkdir" in used)
        else ""
    ) + (
        "inline int64_t al_sys_unlink(const std::string&) { return 0; }\n"
        if ("al_sys_unlink" in used)
        else ""
    ) + (
        "inline int64_t al_sys_rmdir(const std::string&) { return 0; }\n"
        if ("al_sys_rmdir" in used)
        else ""
    ) + (
        "[[noreturn]] inline void al_sys_exit(int64_t) { throw std::runtime_error(\"exit\"); }\n"
        if ("al_sys_exit" in used)
        else ""
    ) + ("inline int64_t al_sys_getpid() { return 0; }\n" if ("al_sys_getpid" in used) else "") + (
        "inline AlVal al_sys_sleep_ms(int64_t) { return nullptr; }\n"
        if ("al_sys_sleep_ms" in used)
        else ""
    ) + ("inline AlPid<> al_self() { return 0; }\n" if ("al_self" in used) else "") + (
        "inline AlPid<> al_make_pid(int64_t, int64_t) { return 0; }\n"
        if ("al_make_pid" in used)
        else ""
    ) + (
        "template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }\n"
        if ("al_spawn" in used)
        else ""
    ) + (
        "inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }\n"
        if ("al_send" in used)
        else ""
    ) + (
        "inline AlVal al_monitor(const AlVal&) { return nullptr; }\n"
        if ("al_monitor" in used)
        else ""
    ) + (
        "template <typename... Args> inline AlVal al_node_listen(Args&&...) { return nullptr; }\n"
        if ("al_node_listen" in used)
        else ""
    ) + (
        "template <typename... Args> inline AlVal al_node_connect(Args&&...) { return nullptr; }\n"
        if ("al_node_connect" in used)
        else ""
    ) + (
        "template <typename... Args> inline AlVal al_node_send(Args&&...) { return nullptr; }\n"
        if ("al_node_send" in used)
        else ""
    ) + (
        "inline std::vector<AlVal> al_pmap(const AlVal&, const AlVal&) { return {}; }\n"
        if ("al_pmap" in used)
        else ""
    ) + (
        "inline AlVal al_pfold(const AlVal&, const AlVal&, const AlVal&) { return {}; }\n"
        if ("al_pfold" in used)
        else ""
    ) + (
        "template <typename T> inline auto al_abs(const T& x) { if constexpr (std::is_floating_point_v<std::decay_t<T>>) return std::fabs(x); else { const int64_t v = al_int(x); return v < 0 ? static_cast<int64_t>(0ULL - static_cast<uint64_t>(v)) : v; } }\n"
        if ("al_abs" in used)
        else ""
    ) + (
        "template <typename A, typename B> inline auto al_min(const A& a, const B& b) { return a < b ? a : b; }\n"
        if ("al_min" in used)
        else ""
    ) + (
        "template <typename A, typename B> inline auto al_max(const A& a, const B& b) { return a > b ? a : b; }\n"
        if ("al_max" in used)
        else ""
    ) + ("inline double al_sqrt(double x) { return std::sqrt(x); }\n" if ("al_sqrt" in used) else "") + ("inline double al_floor(double x) { return std::floor(x); }\n" if ("al_floor" in used) else "") + ("inline double al_ceil(double x) { return std::ceil(x); }\n" if ("al_ceil" in used) else "") + ("inline double al_round(double x) { return std::round(x); }\n" if ("al_round" in used) else "") + (
        "template <typename... Args> inline AlVal al_jit_call(Args&&...) { return {}; }\n"
        if ("al_jit_call" in used)
        else ""
    ) + (
        ("template <template <typename...> class V, typename T> struct al_is_spec_of : std::false_type {};\n" + "template <template <typename...> class V, typename... Args> struct al_is_spec_of<V, V<Args...>> : std::true_type {};\n" + "template <template <typename...> class V, typename... Alts> struct al_find_spec { using type = void; };\n" + "template <template <typename...> class V, typename Head, typename... Tail>\n" + "struct al_find_spec<V, Head, Tail...> {\n" + "  using type = std::conditional_t<al_is_spec_of<V, Head>::value, Head, typename al_find_spec<V, Tail...>::type>;\n" + "};\n" + "template <typename T, typename U> inline const T* al_get_if(const U& x) {\n" + "  using D = std::decay_t<U>;\n" + "  if constexpr (std::is_same_v<D, T>) return &x;\n" + "  else if constexpr (requires { std::get_if<T>(&x); }) return std::get_if<T>(&x);\n" + "  else if constexpr (requires { x.ptr; std::get_if<T>(x.ptr.get()); }) return x.ptr ? std::get_if<T>(x.ptr.get()) : nullptr;\n" + "  else if constexpr (requires { x.ptr; requires std::is_same_v<decltype(x.ptr), std::shared_ptr<T>>; }) return x.ptr.get();\n" + "  else if constexpr (requires { x.template try_as<T>(); }) return x.template try_as<T>();\n" + "  else { (void)x; return nullptr; }\n" + "}\n" + "template <template <typename...> class V, typename... Alts>\n" + "inline auto al_get_if(const std::variant<Alts...>& x) {\n" + "  using Match = typename al_find_spec<V, Alts...>::type;\n" + "  if constexpr (std::is_void_v<Match>) return static_cast<const V<>*>(nullptr);\n" + "  else return std::get_if<Match>(&x);\n" + "}\n" + "template <template <typename...> class V, typename U>\n" + "inline auto al_get_if(const U& x) {\n" + "  using D = std::decay_t<U>;\n" + "  if constexpr (al_is_spec_of<V, D>::value) return &x;\n" + "  else if constexpr (requires { x.ptr; al_get_if<V>(*x.ptr); }) {\n" + "    return x.ptr ? al_get_if<V>(*x.ptr) : static_cast<decltype(al_get_if<V>(*x.ptr))>(nullptr);\n" + "  } else if constexpr (requires { x.template try_as<V<>>(); }) return x.template try_as<V<>>();\n" + "  else { (void)x; return static_cast<const V<>*>(nullptr); }\n" + "}\n")
        if ("al_get_if" in used)
        else ""
    ) + (
        ("template <typename T, typename U> inline bool al_is(const U& x) { return al_get_if<T>(x) != nullptr; }\n" + "template <template <typename...> class V, typename U> inline bool al_is(const U& x) { return al_get_if<V>(x) != nullptr; }\n")
        if ("al_is" in used)
        else ""
    ))

# Test whether byte `c` is a C++ identifier character (`[A-Za-z0-9_]`).
def xar_cpp_ident_byte_p(c):
    return (
        (al_bool((c >= 97)) and al_bool((c <= 122))) or
        (
            (al_bool((c >= 65)) and al_bool((c <= 90))) or
            ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 95)))
        )
    )

# Advance `i` past C++ identifier characters `[A-Za-z0-9_]` starting inside `s`.
def xar_cpp_scan_ident_end(s, i, n):
    if ((i < n) and al_truthy(xar_cpp_ident_byte_p(al_at(s, i)))):
        return xar_cpp_scan_ident_end(s, al_wrap((i + 1)), n)
    else:
        return i

# Single linear scan over `body` jumping directly between `"al_"` tokens via `string-find` to detect all referenced `al_*` helpers in one pass.
def xar_cpp_scan_al_loop(body, pos, n, hset, acc):
    hit = string_find(body, "al_", pos)
    if (hit < 0):
        return acc
    else:
        prev_ok = (
            al_bool(al_num_eq(hit, 0)) or
            al_bool((not al_truthy(xar_cpp_ident_byte_p(al_at(body, al_wrap((hit - 1)))))))
        )
        end = xar_cpp_scan_ident_end(body, al_wrap((hit + 3)), n)
        next_ok = (
            (lambda c: (al_bool(al_num_eq(c, 40)) or al_bool(al_num_eq(c, 60))))(al_at(body, end))
            if (end < n)
            else None
        )
        acc2 = (
            (lambda tok: (map_put(acc, tok, True) if (tok in hset) else acc))(al_sub(body, hit, end))
            if (al_truthy(prev_ok) and al_truthy(next_ok))
            else acc
        )
        return xar_cpp_scan_al_loop(body, end, n, hset, acc2)

# Single linear scan over `body` jumping between `"Al"` prefixes to detect `AlVal`/`AlSym`/`AlPid`/`AlPair`/`AlMap`/`AlBox`.
def xar_cpp_scan_altypes_loop(body, pos, n, tset, acc):
    hit = string_find(body, "Al", pos)
    if (hit < 0):
        return acc
    else:
        prev_ok = (
            al_bool(al_num_eq(hit, 0)) or
            al_bool((not al_truthy(xar_cpp_ident_byte_p(al_at(body, al_wrap((hit - 1)))))))
        )
        end = xar_cpp_scan_ident_end(body, al_wrap((hit + 2)), n)
        acc2 = (
            (lambda tok: (map_put(acc, tok, True) if (tok in tset) else acc))(al_sub(body, hit, end))
            if al_truthy(prev_ok)
            else acc
        )
        return xar_cpp_scan_altypes_loop(body, end, n, tset, acc2)

# Compute transitive helper/type dependencies via single-pass linear scanning and emit the selective C++20 runtime prelude.
def xar_cpp_render_prelude(body):
    n = al_len(body)
    hset = xar_list_to_set(xar_cpp_helper_names())
    tset = xar_list_to_set(["AlVal", "AlSym", "AlPid", "AlPair", "AlMap", "AlBox"])
    u0a = xar_cpp_scan_al_loop(body, 0, n, hset, {})
    u0b = (map_put(u0a, "sexp", True) if (string_find(body, "sexp(", 0) >= 0) else u0a)
    u0 = xar_cpp_scan_altypes_loop(body, 0, n, tset, u0b)
    u1 = (map_put(u0, "al_get_if", True) if ("al_is" in u0) else u0)
    u2 = (map_put(u1, "al_truthy", True) if (("al_and" in u1) or ("al_or" in u1)) else u1)
    u3 = (
        map_put(u2, "al_is_null", True)
        if (("al_truthy" in u2) or ("al_is_list" in u2) or ("al_list_empty" in u2))
        else u2
    )
    u3b = (map_put(u3, "al_is_pair", True) if ("al_is_list" in u3) else u3)
    u3c = (map_put(u3b, "al_is_int", True) if ("al_is_pid" in u3b) else u3b)
    u4 = (
        map_put(u3c, "al_str", True)
        if (("al_error" in u3c) or
            ("al_cat" in u3c) or
            ("al_string_join" in u3c) or
            ("al_bytes_concat" in u3c))
        else u3c
    )
    u4b = (
        map_put(u4, "al_at", True)
        if (("al_at_c" in u4) or ("al_nth" in u4) or ("al_vec_ref" in u4))
        else u4
    )
    u4c = (
        map_put(u4b, "al_int", True)
        if (("al_at" in u4b) or
            ("al_vec_get_or" in u4b) or
            ("al_vec_set" in u4b) or
            ("al_sub" in u4b) or
            ("al_abs" in u4b) or
            ("al_put" in u4b))
        else u4b
    )
    u4d = (map_put(u4c, "al_f64", True) if ("al_vec_set" in u4c) else u4c)
    u4e = (map_put(u4d, "al_equal", True) if ("al_member" in u4d) else u4d)
    u5 = (
        map_put(u4e, "AlPid", True)
        if (("al_self" in u4e) or ("al_make_pid" in u4e) or ("al_spawn" in u4e))
        else u4e
    )
    u6 = (map_put(u5, "AlPair", True) if ("al_cons" in u5) else u5)
    u7 = (map_put(u6, "AlMap", True) if (("al_put" in u6) or ("al_del" in u6)) else u6)
    needs_val = (
        al_bool(("AlVal" in u7)) or
        (
            al_bool(("AlPair" in u7)) or
            (
                al_bool(("AlMap" in u7)) or
                (
                    al_bool(("sexp" in u7)) or
                    (
                        al_bool(("al_list" in u7)) or
                        (
                            al_bool(("al_is_null" in u7)) or
                            (
                                al_bool(("al_and" in u7)) or
                                (
                                    al_bool(("al_or" in u7)) or
                                    (
                                        al_bool(("al_if" in u7)) or
                                        (
                                            al_bool(("al_div" in u7)) or
                                            (
                                                al_bool(("al_fx_div" in u7)) or
                                                (
                                                    al_bool(("al_mod" in u7)) or
                                                    (
                                                        al_bool(("al_shl" in u7)) or
                                                        (
                                                            al_bool(("al_shr" in u7)) or
                                                            (
                                                                al_bool(("al_fx_add" in u7)) or
                                                                (
                                                                    al_bool(("al_fx_sub" in u7)) or
                                                                    (
                                                                        al_bool(("al_fx_mul" in u7)) or
                                                                        (
                                                                            al_bool(("al_fx_neg" in u7)) or
                                                                            (
                                                                                al_bool(("al_neg" in u7)) or
                                                                                (
                                                                                    al_bool(("al_eq" in u7)) or
                                                                                    (
                                                                                        al_bool(("al_equal" in u7)) or
                                                                                        (
                                                                                            al_bool(("al_cons" in u7)) or
                                                                                            (
                                                                                                al_bool(("al_head" in u7)) or
                                                                                                (
                                                                                                    al_bool(("al_tail" in u7)) or
                                                                                                    (
                                                                                                        al_bool(("al_list_head_or" in u7)) or
                                                                                                        (
                                                                                                            al_bool(("al_at" in u7)) or
                                                                                                            (
                                                                                                                al_bool(("al_at_c" in u7)) or
                                                                                                                (
                                                                                                                    al_bool(("al_vec_get_or" in u7)) or
                                                                                                                    (
                                                                                                                        al_bool(("al_vec_from_list" in u7)) or
                                                                                                                        (
                                                                                                                            al_bool(("al_vec_make" in u7)) or
                                                                                                                            (
                                                                                                                                al_bool(("al_sub" in u7)) or
                                                                                                                                (
                                                                                                                                    al_bool(("al_int" in u7)) or
                                                                                                                                    (
                                                                                                                                        al_bool(("al_f64" in u7)) or
                                                                                                                                        (
                                                                                                                                            al_bool(("al_str" in u7)) or
                                                                                                                                            (
                                                                                                                                                al_bool(("al_get" in u7)) or
                                                                                                                                                (
                                                                                                                                                    al_bool(("al_map_get_or" in u7)) or
                                                                                                                                                    (
                                                                                                                                                        al_bool(("al_map_keys" in u7)) or
                                                                                                                                                        (
                                                                                                                                                            al_bool(("al_map_vals" in u7)) or
                                                                                                                                                            (
                                                                                                                                                                al_bool(("al_apply" in u7)) or
                                                                                                                                                                (
                                                                                                                                                                    al_bool(("al_error" in u7)) or
                                                                                                                                                                    (
                                                                                                                                                                        al_bool(("al_big_int" in u7)) or
                                                                                                                                                                        (
                                                                                                                                                                            al_bool(("al_catch_return" in u7)) or
                                                                                                                                                                            (
                                                                                                                                                                                al_bool(("al_return_val" in u7)) or
                                                                                                                                                                                (
                                                                                                                                                                                    al_bool(("al_future" in u7)) or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_bool(("al_force" in u7)) or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_bool(("al_recv" in u7)) or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_bool(("al_recv_timeout" in u7)) or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_bool(("al_quasiquote" in u7)) or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_bool(("al_unquote" in u7)) or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_bool(("al_unquote_splice" in u7)) or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_bool(("al_values" in u7)) or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_bool(("al_reverse" in u7)) or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_bool(("al_format_sexp" in u7)) or
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_bool(("al_print" in u7)) or
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                al_bool(("al_print_err" in u7)) or
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    al_bool(("al_bytes_write_file" in u7)) or
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        al_bool(("al_try" in u7)) or
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            al_bool(("al_parse_lisp" in u7)) or
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                al_bool(("al_try_parse_lisp" in u7)) or
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    al_bool(("al_write_file" in u7)) or
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        al_bool(("al_write_stdout" in u7)) or
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            al_bool(("al_write_stderr" in u7)) or
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                al_bool(("al_sys_exec" in u7)) or
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    al_bool(("al_sys_stat" in u7)) or
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        al_bool(("al_sys_env" in u7)) or
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            al_bool(("al_sys_sleep_ms" in u7)) or
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                al_bool(("al_send" in u7)) or
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    al_bool(("al_monitor" in u7)) or
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        al_bool(("al_node_listen" in u7)) or
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            al_bool(("al_node_connect" in u7)) or
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                al_bool(("al_node_send" in u7)) or
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    al_bool(("al_pmap" in u7)) or
                                                                                                                                                                                                                                                                                                    (al_bool(("al_pfold" in u7)) or (al_bool(("al_jit_call" in u7)) or al_bool(("al_assoc" in u7))))
                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                )
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
    u8 = (map_put(u7, "AlVal", True) if al_truthy(needs_val) else u7)
    if al_num_eq(al_len(map_keys(u8)), 0):
        return ""
    else:
        return ("// Alien C++20 lightweight runtime declarations\n" + xar_cpp_prelude_code(u8) + "\n")

# Check whether `needle` appears in the tiny `prelude` first before scanning `body`.
def xar_cpp_has_in_either(prelude, body, needle):
    return al_or(xar_str_contains_p(prelude, needle), lambda: xar_str_contains_p(body, needle))

# Emit minimal standard C++20 `#include` headers, probing the small prelude before scanning `body`.
def xar_cpp_render_includes(prelude, body):
    need_cmath = al_or(
        xar_str_contains_p(prelude, "std::isnan"),
        lambda: al_or(
            xar_str_contains_p(prelude, "std::sqrt"),
            lambda: al_or(
                xar_str_contains_p(prelude, "std::floor"),
                lambda: al_or(
                    xar_str_contains_p(prelude, "std::ceil"),
                    lambda: al_or(
                        xar_str_contains_p(prelude, "std::round"),
                        lambda: xar_str_contains_p(prelude, "std::fabs")
                    )
                )
            )
        )
    )
    need_cstddef = al_or(
        xar_cpp_has_in_either(prelude, body, "std::size_t"),
        lambda: xar_cpp_has_in_either(prelude, body, "std::nullptr_t")
    )
    need_limits = xar_cpp_has_in_either(prelude, body, "std::numeric_limits")
    need_stdexcept = al_or(
        xar_cpp_has_in_either(prelude, body, "std::runtime_error"),
        lambda: xar_str_contains_p(prelude, "std::out_of_range")
    )
    need_sv = xar_str_contains_p(prelude, "std::string_view")
    need_tuple = al_or(
        xar_cpp_has_in_either(prelude, body, "std::tuple"),
        lambda: xar_str_contains_p(body, "std::make_tuple")
    )
    need_tt = al_or(
        xar_str_contains_p(prelude, "std::is_"),
        lambda: al_or(
            xar_str_contains_p(prelude, "std::decay_t"),
            lambda: al_or(
                xar_str_contains_p(prelude, "std::enable_if_t"),
                lambda: al_or(
                    xar_str_contains_p(prelude, "std::conditional_t"),
                    lambda: al_or(
                        xar_str_contains_p(body, "std::type_identity_t"),
                        lambda: xar_str_contains_p(body, "std::decay_t")
                    )
                )
            )
        )
    )
    need_concepts = al_or(
        xar_cpp_has_in_either(prelude, body, "std::convertible_to"),
        lambda: xar_cpp_has_in_either(prelude, body, "std::same_as")
    )
    return (("#include <cmath>\n" if al_truthy(need_cmath) else "") + ("#include <concepts>\n" if al_truthy(need_concepts) else "") + ("#include <cstddef>\n" if al_truthy(need_cstddef) else "") + "#include <cstdint>\n" + "#include <functional>\n" + ("#include <limits>\n" if al_truthy(need_limits) else "") + "#include <memory>\n" + "#include <optional>\n" + ("#include <stdexcept>\n" if al_truthy(need_stdexcept) else "") + "#include <string>\n" + ("#include <string_view>\n" if al_truthy(need_sv) else "") + ("#include <tuple>\n" if al_truthy(need_tuple) else "") + ("#include <type_traits>\n" if al_truthy(need_tt) else "") + "#include <unordered_map>\n" + "#include <utility>\n" + "#include <variant>\n" + "#include <vector>\n\n")

# Emit the C++20 view summary header comment and optional file-level effect summary.
def xar_cpp_render_banner(stats):
    df = al_at(stats, 0)
    st = al_at(stats, 1)
    ef = al_at(stats, 2)
    head_2 = ("// [Alien pure view (cpp) | " + str(df) + " fns, " + str(st) + " structs | " + str(ef) + " effectful]\n")
    eff = xar_format_effects(stats)
    eff_line = ("" if (eff is None) else ("// effects: " + eff + "\n"))
    return (head_2 + eff_line + "\n")

# Record a PascalCase declared type name in `stbl`'s scope-keyed `__cpp_decl_types_*` set for C-C3 template-param disambiguation.
def xar_cpp_record_decl_type(mod_pfx, pname, stbl):
    key = ("__cpp_decl_types_top" if (mod_pfx is None) else ("__cpp_decl_types_" + mod_pfx))
    cur = stbl.get(key)
    m = ({} if (cur is None) else cur)
    return map_put(stbl, key, map_put(m, pname, True))

# Extract field type expressions (or `nil` for untyped fields) from a struct/variant field list.
def xar_cpp_extract_field_tys(fields, acc):
    if (not pairp(fields)):
        return reverse(acc)
    else:
        _fs, has_ty, ty = xar_split_typed_item(head(fields))
        return xar_cpp_extract_field_tys(tail(fields), cons((ty if al_truthy(has_ty) else None), acc))

# Register `<struct>-<field>` accessor mappings (and boxed field flags for `->` access) in `stbl`.
def xar_cpp_prescan_struct_accs(mod_pfx, slow, fields, box_set, kw, stbl):
    if (not pairp(fields)):
        return stbl
    else:
        fsym, has_ty, ty = xar_split_typed_item(head(fields))
        fraw = str(fsym)
        flow = string_downcase(fraw)
        akey = ((slow + "-" + flow) if (mod_pfx is None) else (mod_pfx + "/" + slow + "-" + flow))
        cfld = xar_cpp_sanitize_ident(fraw, kw)
        accs0 = stbl.get("__cpp_accs")
        accs1 = map_put(({} if (accs0 is None) else accs0), akey, cfld)
        s1 = map_put(stbl, "__cpp_accs", accs1)
        is_bx = (
            (
                al_or(
                    (
                        (lambda _b, nm: al_bool((nm in box_set)))(*(xar_strip_bang(string_downcase(str(ty)))))
                        if symbolp(ty)
                        else None
                    ),
                    lambda: (
                        (
                            (lambda _b, hn: al_bool((hn in box_set)))(*(xar_strip_bang(string_downcase(str(head(ty))))))
                            if symbolp(head(ty))
                            else None
                        )
                        if pairp(ty)
                        else None
                    )
                )
                if (not (box_set is None))
                else None
            )
            if al_truthy(has_ty)
            else None
        )
        s2 = (
            (
                lambda bx0:
                    map_put(s1, "__cpp_acc_boxed", map_put(({} if (bx0 is None) else bx0), akey, True))
            )(s1.get("__cpp_acc_boxed"))
            if al_truthy(is_bx)
            else s1
        )
        return xar_cpp_prescan_struct_accs(mod_pfx, slow, tail(fields), box_set, kw, s2)

# Register a qualified predicate entry `(cons mod-pfx pshort)` under `pkey` in `stbl["__cpp_preds"]`.
def xar_cpp_put_pred(pkey, mod_pfx, pshort, stbl):
    pm0 = stbl.get("__cpp_preds")
    return map_put(stbl, "__cpp_preds", map_put(({} if (pm0 is None) else pm0), pkey, cons(mod_pfx, pshort)))

# Collect lowercased names of all `struct`/`defstruct`/`data`/`deftype` declared in a scope for boxed-accessor prescan.
def xar_cpp_prescan_scope_types(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (al_truthy(xar_str_eq2(str(head(f)), "struct", "defstruct")) or
                al_truthy(xar_str_eq2(str(head(f)), "data", "deftype"))) and
            (xar_proper_list_len(f) >= 2) and
            (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            _ts, traw, _tps = xar_split_type_hdr(head(tail(f)))
            return xar_cpp_prescan_scope_types(tail(forms), map_put(acc, string_downcase(traw), True))
        else:
            return xar_cpp_prescan_scope_types(tail(forms), acc)

# Record C++20 generic/single/renamed ADT variant metadata, owner types, field types, qualified predicates, and declared type names in `stbl`.
def xar_cpp_prescan_data_variants(vs, mod_pfx, tlow, tname, tps, is_multi, tarity, box_set, kw, stbl):
    if (not pairp(vs)):
        return stbl
    else:
        v = head(vs)
        vraw = (str(head(v)) if pairp(v) else str(v))
        vlow = string_downcase(vraw)
        vkey = (vlow if (mod_pfx is None) else (mod_pfx + "/" + vlow))
        vshort0 = xar_cpp_decl_pascal(vraw, mod_pfx, stbl, kw)
        same = (al_equal(tlow, vlow) or al_equal(xar_cpp_short_type_name(tname), vshort0))
        vshort = ((vshort0 + "Variant") if (al_truthy(same) and al_truthy(is_multi)) else vshort0)
        s0 = xar_cpp_record_decl_type(mod_pfx, vshort, xar_cpp_record_decl_type(mod_pfx, vshort0, map_put(stbl, ("__cpp_vowner___adt_" + vkey), tname)))
        s1 = (map_put(s0, ("__cpp_single___adt_" + vkey), True) if (al_truthy(same) and (not al_truthy(is_multi))) else ((
            lambda ren:
                map_put(s0, ("__cpp_vrename___adt_" + vkey), ren)
        )((vshort if (mod_pfx is None) else (xar_cpp_fmt_mod_path(mod_pfx, kw) + "::" + vshort))) if (al_truthy(same) and al_truthy(is_multi)) else s0))
        s2 = (
            map_put(map_put(s1, ("__cpp_vgeneric___adt_" + vkey), tname), ("__cpp_vtarity___adt_" + vkey), tarity)
            if (tarity > 0)
            else s1
        )
        ftys = (xar_cpp_extract_field_tys(tail(v), None) if pairp(v) else None)
        s2b = (
            map_put(s2, ("__cpp_vinfo___adt_" + vkey), cons(tps, ftys))
            if (pairp(v) and (not (ftys is None)))
            else s2
        )
        s3 = (xar_cpp_prescan_struct_accs(mod_pfx, vlow, tail(v), box_set, kw, s2b) if pairp(v) else s2b)
        pkey = ((vlow + "-p") if (mod_pfx is None) else (mod_pfx + "/" + vlow + "-p"))
        s4 = xar_cpp_put_pred(pkey, mod_pfx, vshort, s3)
        return xar_cpp_prescan_data_variants(tail(vs), mod_pfx, tlow, tname, tps, is_multi, tarity, box_set, kw, s4)

# Prescan C++20 structs, ADTs, type aliases, field accessors, qualified predicates, `-> bool` functions, and param types into `stbl`.
def xar_cpp_prescan_extras_loop(forms, mod_pfx, kw, stbl, cases, scope_tys, defined_tys):
    if (forms is None):
        return stbl
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, stbl, cases, scope_tys, defined_tys)
        else:
            hn = str(head(f))
            flen = xar_proper_list_len(f)
            if (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
                mpfx = string_downcase(str(head(tail(f))))
                mtys = xar_cpp_prescan_scope_types(tail(tail(f)), {})
                s1 = xar_cpp_prescan_extras_loop(tail(tail(f)), mpfx, kw, stbl, cases, mtys, {})
                return xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, s1, cases, scope_tys, defined_tys)
            elif (al_truthy(xar_str_eq2(hn, "struct", "defstruct")) and
                (flen >= 2) and
                (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _ssym, sraw, _tps = xar_split_type_hdr(head(tail(f)))
                slow = string_downcase(sraw)
                menv = xar_env_with_mod(xar_cpp_env_empty(stbl), mod_pfx, {}, {})
                sshort = xar_cpp_decl_pascal(sraw, mod_pfx, stbl, kw)
                fields = xar_struct_fields_ctx(f, stbl, {}, xar_env_to_mod_ctx(menv))
                undef_set = map_put(xar_cpp_diff_sets(map_keys(scope_tys), defined_tys, {}), slow, True)
                s0 = xar_cpp_record_decl_type(mod_pfx, sshort, stbl)
                s1 = xar_cpp_prescan_struct_accs(mod_pfx, slow, fields, undef_set, kw, s0)
                pkey = ((slow + "-p") if (mod_pfx is None) else (mod_pfx + "/" + slow + "-p"))
                s2 = xar_cpp_put_pred(pkey, mod_pfx, sshort, s1)
                return xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, s2, cases, scope_tys, map_put(defined_tys, slow, True))
            elif (al_truthy(xar_str_eq2(hn, "data", "deftype")) and
                (flen >= 2) and
                (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _tsym, traw, tps0 = xar_split_type_hdr(head(tail(f)))
                vtps, _evs = xar_partition_tparams(tps0)
                vs = tail(tail(f))
                tlow = string_downcase(traw)
                stbl0 = (xar_prescan_data_variants(tlow, vs, stbl, cases, mod_pfx) if al_equal(hn, "deftype") else stbl)
                tshort = xar_cpp_decl_pascal(traw, mod_pfx, stbl0, kw)
                tname = (tshort if (mod_pfx is None) else (xar_cpp_fmt_mod_path(mod_pfx, kw) + "::" + tshort))
                is_multi = (pairp(vs) and pairp(tail(vs)))
                tarity = xar_proper_list_len(vtps)
                undef_set = map_put(xar_cpp_diff_sets(map_keys(scope_tys), defined_tys, {}), tlow, True)
                s0 = xar_cpp_record_decl_type(mod_pfx, tshort, stbl0)
                s0b = (
                    xar_cpp_put_pred(((tlow + "-p") if (mod_pfx is None) else (mod_pfx + "/" + tlow + "-p")), mod_pfx, tshort, s0)
                    if al_num_eq(tarity, 0)
                    else s0
                )
                s1 = xar_cpp_prescan_data_variants(vs, mod_pfx, tlow, tname, vtps, is_multi, tarity, undef_set, kw, s0b)
                return xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, s1, cases, scope_tys, map_put(defined_tys, tlow, True))
            elif (al_equal(hn, "type") and
                (flen >= 3) and
                (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _tsym, traw, tps = xar_split_type_hdr(head(tail(f)))
                cname = xar_cpp_decl_pascal(traw, mod_pfx, stbl, kw)
                s0 = xar_cpp_record_decl_type(mod_pfx, cname, stbl)
                s1 = (
                    (
                        lambda menv:
                            (
                                lambda rhs:
                                    (
                                        lambda al0:
                                            (
                                                lambda al1:
                                                    (
                                                        lambda al2:
                                                            map_put(s0, "__cpp_aliases", al2)
                                                    )((
                                                            map_put(al1, cname, rhs)
                                                            if (mod_pfx is None)
                                                            else map_put(map_put(al1, (mod_pfx + "::" + cname), rhs), (xar_cpp_fmt_mod_path(mod_pfx, kw) + "::" + cname), rhs)
                                                        ))
                                            )(({} if (al0 is None) else al0))
                                    )(s0.get("__cpp_aliases"))
                            )(xar_cpp_render_type(head(tail(tail(f))), kw, menv, s0))
                    )(xar_env_with_mod(xar_cpp_env_empty(s0), mod_pfx, {}, {}))
                    if (tps is None)
                    else s0
                )
                return xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, s1, cases, scope_tys, defined_tys)
            elif ((flen >= 3) and
                (al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                al_truthy(xar_fn_hdr_p(head(tail(f))))):
                _fsym, fraw, tps0 = xar_split_fn_hdr(head(tail(f)))
                vtps, evs = xar_partition_tparams(tps0)
                params = head(tail(tail(f)))
                rest = tail(tail(tail(f)))
                evset = (None if (evs is None) else xar_tparam_strs_to_set(evs, {}))
                vtpset = (None if (vtps is None) else xar_tparam_strs_to_set(vtps, {}))
                ptys = (xar_go_extract_param_tys(params, stbl, None) if pairp(params) else None)
                flow = string_downcase(fraw)
                fkey = (flow if (mod_pfx is None) else (mod_pfx + "/" + flow))
                s1 = (
                    stbl
                    if (ptys is None)
                    else (
                        lambda pm0:
                            map_put(stbl, "__cpp_fn_ptys", map_put(({} if (pm0 is None) else pm0), fkey, [mod_pfx, vtpset, ptys]))
                    )(stbl.get("__cpp_fn_ptys"))
                )
                has_ret, raw_ret, _hc, _cs, _rq, _en, _dc, _body = xar_split_defun_parts_ev(rest, evset)
                is_bool = (
                    (xar_str_eq2(string_downcase(str(raw_ret)), "bool", "boolean") if symbolp(raw_ret) else None)
                    if al_truthy(has_ret)
                    else None
                )
                is_opt = (
                    (
                        pairp(raw_ret) and
                        (symbolp(head(raw_ret)) and al_equal(string_downcase(str(head(raw_ret))), "?"))
                    )
                    if al_truthy(has_ret)
                    else None
                )
                menv = (
                    xar_cpp_env_empty(s1)
                    if (mod_pfx is None)
                    else xar_env_with_mod(xar_cpp_env_empty(s1), mod_pfx, {}, {})
                )
                is_lst = (xar_cpp_alien_ty_is_list_p(raw_ret, menv, s1) if al_truthy(has_ret) else None)
                s2 = (
                    (
                        lambda bm0:
                            map_put(s1, "__cpp_fn_bool", map_put(({} if (bm0 is None) else bm0), fkey, True))
                    )(s1.get("__cpp_fn_bool"))
                    if al_truthy(is_bool)
                    else s1
                )
                s3 = (
                    (
                        lambda om0:
                            map_put(s2, "__cpp_fn_opt", map_put(({} if (om0 is None) else om0), fkey, True))
                    )(s2.get("__cpp_fn_opt"))
                    if al_truthy(is_opt)
                    else s2
                )
                s4 = (
                    (
                        lambda lm0:
                            map_put(s3, "__cpp_fn_list", map_put(({} if (lm0 is None) else lm0), fkey, True))
                    )(s3.get("__cpp_fn_list"))
                    if al_truthy(is_lst)
                    else s3
                )
                return xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, s4, cases, scope_tys, defined_tys)
            else:
                return xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, stbl, cases, scope_tys, defined_tys)

# Entrypoint for C++20 extra prescan collecting scope types, aliases, accessors, predicates, and function signatures.
def xar_cpp_prescan_extras(forms, mod_pfx, kw, stbl, cases):
    stys = xar_cpp_prescan_scope_types(forms, {})
    return xar_cpp_prescan_extras_loop(forms, mod_pfx, kw, stbl, cases, stys, {})

# Full C++20 rendering pipeline combining prescan, injective mangling, scope ordering, forward decls, single-pass prelude, includes, and UTF-8 hygiene.
def xar_render_cpp_program_full(forms, annotate, cases, docs):
    r = (
        lambda stats:
            (
                lambda stbl_base:
                    (
                        lambda kw:
                            (
                                lambda stbl0:
                                    (
                                        lambda stbl:
                                            (
                                                lambda banner:
                                                    (
                                                        lambda env0:
                                                            (
                                                                lambda body:
                                                                    (
                                                                        lambda prelude:
                                                                            (
                                                                                lambda incs:
                                                                                    (
                                                                                        lambda full:
                                                                                            (
                                                                                                lambda out:
                                                                                                    [out, al_at(stats, 0), al_at(stats, 1), al_at(stats, 2), xar_count_lines(out)]
                                                                                            )(xar_cpp_fix_utf8(((banner + incs) if al_num_eq(al_len(body), 0) else (banner + incs + full))))
                                                                                    )((prelude + body))
                                                                            )(xar_cpp_render_includes(prelude, body))
                                                                    )(xar_cpp_render_prelude(body))
                                                            )(xar_cpp_render_scope(forms, env0, stbl, annotate, docs, "t:"))
                                                    )(xar_cpp_env_seed_top_defs(forms, xar_cpp_env_empty(stbl)))
                                            )(xar_cpp_render_banner(stats))
                                    )(xar_cpp_prescan_extras(forms, None, kw, stbl0, cases))
                            )(xar_fix_pascal_collisions(map_put(stbl_base, "__kw_cpp", kw)))
                    )(xar_cpp_build_mangle(forms, stbl_base))
            )(al_at(stats, 7))
    )(xar_prescan_with_cases(forms, cases))
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))

# Render parsed Alien forms to C++20 without raw-source docblocks.
def xar_render_cpp_program(forms, annotate, cases):
    return xar_render_cpp_program_full(forms, annotate, cases, {})

# Render an Alien file to C++20 using raw source text to preserve declaration casing and `///` docblocks.
def xar_render_cpp_program_src(src, forms, annotate):
    return xar_render_cpp_program_full(forms, annotate, xar_scan_decl_cases(src), xar_scan_docblocks(src))

