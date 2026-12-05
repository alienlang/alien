// [Alien pure view (rust) | 306 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Build 2-space indentation strings in 8-space chunks for C++20 nesting depths beyond the fast-path cache.
pub fn xar_cpp_spaces_loop(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        bytes_concat(acc)
    } else if (n >= 4) {
        xar_cpp_spaces_loop(al_wrap((n - 4)), cons("        ", acc))
    } else {
        xar_cpp_spaces_loop(al_wrap((n - 1)), cons("  ", acc))
    }
}

/// Return 2-space indentation for a C++20 nesting level, fast-pathing depths 0..8.
pub fn xar_cpp_indent(lvl: Val) -> Val {
    match lvl {
        0 => {
            ""
        }
        1 => {
            "  "
        }
        2 => {
            "    "
        }
        3 => {
            "      "
        }
        4 => {
            "        "
        }
        5 => {
            "          "
        }
        6 => {
            "            "
        }
        7 => {
            "              "
        }
        8 => {
            "                "
        }
        _ => {
            xar_cpp_spaces_loop(lvl, None)
        }
    }
}

/// Format a byte as a 3-digit C++ octal escape `\NNN` (immune to greedy hex-escape continuation).
pub fn xar_cpp_oct_byte(cc: Val) -> Val {
    concat("\\", bytes_byte(al_wrap((48 + ((cc >> 6) & 7)))), bytes_byte(al_wrap((48 + ((cc >> 3) & 7)))), bytes_byte(al_wrap((48 + (cc & 7)))))
}

/// Map ASCII control characters, quotes, and backslashes to canonical C++ string escapes.
pub fn xar_cpp_esc_ascii(cc: Val) -> Val {
    match cc {
        10 => {
            "\\n"
        }
        13 => {
            "\\r"
        }
        9 => {
            "\\t"
        }
        34 => {
            "\\\""
        }
        92 => {
            "\\\\"
        }
        _ => {
            xar_cpp_oct_byte(cc)
        }
    }
}

/// Check whether byte sequence at `i` in `s` is a UTF-8 bidirectional control character (`-Wbidi-chars`).
pub fn xar_cpp_bidi_len(s: Val, i: Val, n: Val) -> Val {
    let c0 = al_at(s, i);
    if ((c0 == 216) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 156)) {
        2
    } else if ((c0 == 226) && (al_wrap((i + 2)) < n)) {
        let c1 = al_at(s, al_wrap((i + 1)));
        let c2 = al_at(s, al_wrap((i + 2)));
        if ((c1 == 128) && ((c2 == 142) || (c2 == 143) || ((c2 >= 170) && (c2 <= 174)))) {
            3
        } else if ((c1 == 129) && (c2 >= 166) && (c2 <= 169)) {
            3
        } else {
            0
        }
    } else {
        0
    }
}

/// Format `k` consecutive raw bytes starting at `i` as 3-digit C++ octal escapes (used for UTF-8 bidi chars).
pub fn xar_cpp_oct_span(s: Val, i: Val, k: Val, acc: Val) -> Val {
    if (k <= 0) {
        bytes_concat(reverse(acc))
    } else {
        xar_cpp_oct_span(s, al_wrap((i + 1)), al_wrap((k - 1)), cons(xar_cpp_oct_byte(al_at(s, i)), acc))
    }
}

/// Tail-recursively escape a byte string into a lossless C++20 double-quoted literal, escaping `??` and bidi chars and tracking embedded NUL bytes.
pub fn xar_cpp_escape_str_loop(s: Val, i: Val, n: Val, seg: Val, acc: Val, has_nul: Val) -> Val {
    if (i >= n) {
        let acc2 = if (i > seg) {
            cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        let lit = bytes_concat(cons("\"", reverse(cons("\"", acc2))));
        if al_truthy(has_nul) {
            concat("std::string(", lit, ", ", n.to_string(), ")")
        } else {
            lit
        }
    } else {
        let cc = al_at(s, i);
        if (cc < 128) {
            if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
                let acc2 = if (i > seg) {
                    cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                } else {
                    acc
                };
                xar_cpp_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_cpp_esc_ascii(cc), acc2), (if al_truthy(has_nul) { has_nul } else { (cc == 0) }))
            } else if ((cc == 63) && (i > 0) && (al_at(s, al_wrap((i - 1))) == 63)) {
                let acc2 = if (i > seg) {
                    cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                } else {
                    acc
                };
                xar_cpp_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("\\?", acc2), has_nul)
            } else {
                xar_cpp_escape_str_loop(s, al_wrap((i + 1)), n, seg, acc, has_nul)
            }
        } else {
            let bk = xar_cpp_bidi_len(s, i, n);
            if (bk > 0) {
                let acc2 = if (i > seg) {
                    cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                } else {
                    acc
                };
                xar_cpp_escape_str_loop(s, al_wrap((i + bk)), n, al_wrap((i + bk)), cons(xar_cpp_oct_span(s, i, bk, None), acc2), has_nul)
            } else {
                let k = xar_utf8_seq_len(s, i, n);
                if (k > 0) {
                    xar_cpp_escape_str_loop(s, al_wrap((i + k)), n, seg, acc, has_nul)
                } else {
                    let acc2 = if (i > seg) {
                        cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                    } else {
                        acc
                    };
                    xar_cpp_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_cpp_oct_byte(cc), acc2), has_nul)
                }
            }
        }
    }
}

/// Wrap a byte string in a lossless C++20 string literal (`std::string("...", len)` when NUL is present).
pub fn xar_cpp_escape_str(s: Val) -> Val {
    xar_cpp_escape_str_loop(s, 0, s.len(), 0, None, None)
}

/// Test whether `s` ends with `\` optionally followed by horizontal spaces/tabs (C++20 Phase-2 line splice trigger).
pub fn xar_cpp_ends_with_bs_p(s: Val, i: Val) -> Val {
    if (i < 0) {
        None
    } else if al_truthy({
        let c = al_at(s, i);
        ((c == 32) || ((c == 9) || ((c == 11) || (c == 12))))
    }) {
        xar_cpp_ends_with_bs_p(s, al_wrap((i - 1)))
    } else {
        (al_at(s, i) == 92)
    }
}

/// Sanitize C++20 comment text: strip line breaks/NUL/bad UTF-8/bidi chars, break `??` trigraphs and block delimiters.
pub fn xar_cpp_sanitize_comment_loop(s: Val, i: Val, n: Val, seg: Val, is_block: Val, acc: Val) -> Val {
    if (i >= n) {
        let out = if (acc.is_none() && (seg == 0)) {
            s
        } else {
            bytes_concat(
                reverse(
                    if (i > seg) {
                        cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                    } else {
                        acc
                    }
                )
            )
        };
        if ((!al_truthy(is_block)) && al_truthy(xar_cpp_ends_with_bs_p(out, al_wrap((out.len() - 1))))) {
            concat(out, " //")
        } else {
            out
        }
    } else {
        let cc = al_at(s, i);
        if (cc == 0) {
            let acc2 = if (i > seg) {
                cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xar_cpp_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons("?", acc2))
        } else if ((cc == 10) || (cc == 13)) {
            let acc2 = if (i > seg) {
                cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xar_cpp_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons(" ", acc2))
        } else if ((cc == 63) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 63)) {
            let acc2 = if (i > seg) {
                cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xar_cpp_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons("? ", acc2))
        } else if (al_truthy(is_block) &&
            (cc == 42) &&
            (al_wrap((i + 1)) < n) &&
            (al_at(s, al_wrap((i + 1))) == 47)) {
            let acc2 = if (i > seg) {
                cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xar_cpp_sanitize_comment_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), is_block, cons("* /", acc2))
        } else if (al_truthy(is_block) &&
            (cc == 47) &&
            (al_wrap((i + 1)) < n) &&
            (al_at(s, al_wrap((i + 1))) == 42)) {
            let acc2 = if (i > seg) {
                cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xar_cpp_sanitize_comment_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), is_block, cons("/ *", acc2))
        } else if ((cc == 226) &&
            (al_wrap((i + 2)) < n) &&
            (al_at(s, al_wrap((i + 1))) == 128) &&
            ((al_at(s, al_wrap((i + 2))) == 168) || (al_at(s, al_wrap((i + 2))) == 169))) {
            let acc2 = if (i > seg) {
                cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xar_cpp_sanitize_comment_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), is_block, cons(" ", acc2))
        } else if (cc >= 128) {
            let bk = xar_cpp_bidi_len(s, i, n);
            if (bk > 0) {
                let acc2 = if (i > seg) {
                    cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                } else {
                    acc
                };
                xar_cpp_sanitize_comment_loop(s, al_wrap((i + bk)), n, al_wrap((i + bk)), is_block, cons("?", acc2))
            } else {
                let k = xar_utf8_seq_len(s, i, n);
                if (k > 0) {
                    xar_cpp_sanitize_comment_loop(s, al_wrap((i + k)), n, seg, is_block, acc)
                } else {
                    let acc2 = if (i > seg) {
                        cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                    } else {
                        acc
                    };
                    xar_cpp_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons("?", acc2))
                }
            }
        } else {
            xar_cpp_sanitize_comment_loop(s, al_wrap((i + 1)), n, seg, is_block, acc)
        }
    }
}

/// Make arbitrary text safe inside a C++20 single-line or block comment, preventing Phase-2 `\` line splicing and `-Werror` warnings.
pub fn xar_cpp_sanitize_comment(s: Val, is_block: Val) -> Val {
    xar_cpp_sanitize_comment_loop(s, 0, s.len(), 0, is_block, None)
}

/// Format sanitized docblock lines with `/// ` prefixes for C++20 while neutralizing trailing `\` splices, trigraphs, and bidi chars.
pub fn xar_cpp_render_doc_prefix_loop(lines: Val, acc: Val) -> Val {
    if lines.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let clean = xar_cpp_sanitize_comment(head(lines), None);
        let ln = (if al_truthy(xar_doc_blank_line_p(clean)) { "///\n" } else { concat("/// ", clean, "\n") });
        xar_cpp_render_doc_prefix_loop(tail(lines), cons(ln, acc))
    }
}

/// Look up and render the scanned C++20 `///` docblock for an indexed declaration when present.
pub fn xar_cpp_render_docblock_for(f: Val, docmap: Val, doc_pfx: Val, idx: Val) -> Val {
    if (docmap.is_none() || (doc_pfx.len() == 0) || (!al_truthy(xar_docblock_form_p(f)))) {
        ""
    } else {
        let lines = docmap.get(concat(doc_pfx, idx.to_string()));
        if lines.is_none() {
            ""
        } else {
            xar_cpp_render_doc_prefix_loop(lines, None)
        }
    }
}

/// Format a C++20 `--annotate` line comment safely neutralized against Phase-2 `\` line splicing and `-Werror` warnings.
pub fn xar_cpp_annotate_line(form: Val) -> Val {
    let raw = format_sexp(form);
    let cmp = xar_compact_str_loop(raw, 0, raw.len(), 0, None, None);
    concat("// Alien: ", xar_cpp_sanitize_comment(cmp, None), "\n")
}

/// Replace raw NUL and invalid UTF-8 bytes outside string literals with `?` so g++ accepts all comments cleanly.
pub fn xar_cpp_fix_utf8(s: Val) -> Val {
    xar_go_fix_utf8(s)
}

/// Return the set of C++20 reserved keywords, alternative operator tokens, prelude/std names, and standard C macros that identifiers must avoid.
pub fn xar_cpp_kw_map() -> HashMap<Val, Val> {
    xar_list_to_set(
        vec![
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
}

/// List all `al_*` and `sexp` C++20 runtime helper functions emitted selectively on demand.
pub fn xar_cpp_helper_names() -> XarStrlist {
    vec![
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
}

/// Return C++20 standard types, prelude types, and runtime helper names that user definitions must not shadow.
pub fn xar_cpp_internal_names() -> XarStrset {
    xar_list_to_set(
        xar_append_fast(
            vec![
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
}

/// Check whether every byte of a C++ identifier candidate is `_` so non-wildcard symbols never collapse to `_`.
pub fn xar_cpp_all_under_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if (al_at(s, i) == 95) {
        xar_cpp_all_under_p(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Eliminate reserved `__` double-underscore sequences inside a C++20 identifier candidate (`[lex.name]`).
pub fn xar_cpp_no_dunder_loop(s: Val, i: Val, n: Val, seg: Val, acc: Val) -> Val {
    if (i >= n) {
        if (acc.is_none() && (seg == 0)) {
            s
        } else {
            bytes_concat(
                reverse(
                    if (i > seg) {
                        cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                    } else {
                        acc
                    }
                )
            )
        }
    } else if ((al_at(s, i) == 95) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 95)) {
        let acc2 = if (i > seg) {
            cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        xar_cpp_no_dunder_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), cons("_x_", acc2))
    } else {
        xar_cpp_no_dunder_loop(s, al_wrap((i + 1)), n, seg, acc)
    }
}

/// Ensure a C++ identifier is non-empty, avoids reserved `__` / `_[A-Z]` / leading digits, and avoids C++ keywords and C macros.
pub fn xar_cpp_fix_head(s: Val, kw: Val) -> Val {
    let s0 = (if ((s.len() == 0) || al_truthy(xar_cpp_all_under_p(s, 0, s.len()))) { "v_" } else { s });
    let s1 = if (string_find(s0, "__", 0) >= 0) {
        xar_cpp_no_dunder_loop(s0, 0, s0.len(), 0, None)
    } else {
        s0
    };
    let c0 = al_at(s1, 0);
    let s2 = (if ((c0 >= 48) && (c0 <= 57)) { concat("v_", s1) } else { (if ((c0 == 95) &&
        (s1.len() > 1) &&
        al_truthy({
            let c1 = al_at(s1, 1);
            ((c1 >= 65) && (c1 <= 90))
        })) { concat("v", s1) } else { s1 }) });
    if kw.contains_key(s2) {
        concat(s2, "_")
    } else {
        s2
    }
}

/// Sanitize each dot-separated segment of an Alien module path for C++20 `::` namespace formatting.
pub fn xar_cpp_fmt_mod_segs(segs: Val, kw: Val, acc: Val) -> Val {
    if segs.is_none() {
        reverse(acc)
    } else {
        xar_cpp_fmt_mod_segs(tail(segs), kw, cons(xar_cpp_sanitize_ident(head(segs), kw), acc))
    }
}

/// Format a dotted Alien module path as a `::`-joined C++20 nested namespace path.
pub fn xar_cpp_fmt_mod_path(modraw: Val, kw: Val) -> Val {
    let segs = xar_split_dot_loop(modraw, 0, modraw.len(), 0, None);
    let fsegs = xar_cpp_fmt_mod_segs(segs, kw, None);
    string_join(fsegs, "::")
}

/// Compute the base snake_case C++ identifier for a raw symbol, preserving qualified `mod/member` as `mod::member`.
pub fn xar_cpp_sanitize_ident_base(raw: Val, kw: Val) -> Val {
    if (raw == "_") {
        "_"
    } else {
        let n = raw.len();
        let sl = if ((raw == "/") ||
                (raw == "fx/") ||
                (raw == "f64/") ||
                (raw == "/=") ||
                (bytes_find_byte(raw, 0, 47) < 0)) {
            -1
        } else {
            xar_last_slash_loop(raw, 0, n, -1)
        };
        if ((sl > 0) &&
            (al_wrap((sl + 1)) < n) &&
            al_truthy(xar_qual_prefix_ok(
                raw,
                (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                kw
            ))) {
            let pfx = (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            concat(xar_cpp_fmt_mod_path(pfx, kw), "::", xar_cpp_sanitize_ident(mem, kw))
        } else {
            xar_cpp_fix_head(xar_san_loop(raw, 0, n, 0, None, None, None), kw)
        }
    }
}

/// Look up the injective mangled C++ identifier via `scache` fast path, `mg:` override, or base sanitization.
pub fn xar_cpp_sanitize_ident(raw: Val, kw: Val) -> Val {
    if (raw == "_") {
        "_"
    } else {
        let sc = kw.get(sym("scache"));
        let hit = (if sc.is_none() { None } else { sc.get(raw) });
        if (!hit.is_none()) {
            hit
        } else {
            let mg = kw.get(concat("mg: ", raw));
            if (!mg.is_none()) {
                mg
            } else {
                xar_cpp_sanitize_ident_base(raw, kw)
            }
        }
    }
}

/// Convert a raw Alien name to a keyword-safe PascalCase C++ identifier for structs, ADTs, and template parameters.
pub fn xar_cpp_pascal_ident(raw: Val, kw: Val) -> Val {
    let base = xar_pascal_loop(raw, 0, raw.len(), true, None);
    xar_cpp_fix_head(base, kw)
}

/// Look up the scanned original PascalCase declaration name for `raw` in `curmod` (preserving `IntList`, `GirKernel`, etc.).
pub fn xar_cpp_decl_pascal(raw: Val, curmod: Val, stbl: Val, kw: Val) -> Val {
    let low = string_downcase(raw);
    let qkey = (if curmod.is_none() { low } else { concat(curmod, "/", low) });
    let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", qkey)) });
    let hit2 = (if (hit.is_none() && (!stbl.is_none())) { stbl.get(concat("__pascal_", low)) } else { hit });
    let base = (if stringp(hit2) { hit2 } else { xar_pascal_loop(raw, 0, raw.len(), true, None) });
    xar_cpp_fix_head(base, kw)
}

/// Collect user-defined function, macro, and `defvar` names across top-level and module forms to guard C++ prelude names.
pub fn xar_cpp_user_defs_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let f = head(stk);
        let rest = tail(stk);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_cpp_user_defs_loop(rest, acc)
        } else if ((al_eq(head(f), sym("def")) ||
                al_eq(head(f), sym("defun")) ||
                al_eq(head(f), sym("def-")) ||
                al_eq(head(f), sym("defun-local"))) &&
            pairp(tail(f)) &&
            al_truthy(xar_fn_hdr_p(head(tail(f))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            xar_cpp_user_defs_loop(rest, map_put(acc, fraw, true))
        } else if ((al_eq(head(f), sym("defmacro")) || al_eq(head(f), sym("defvar"))) &&
            pairp(tail(f)) &&
            symbolp(head(tail(f)))) {
            xar_cpp_user_defs_loop(rest, map_put(acc, head(tail(f)).to_string(), true))
        } else if (al_eq(head(f), sym("module")) && pairp(tail(f))) {
            xar_cpp_user_defs_loop(xar_append_fast(tail(tail(f)), rest), acc)
        } else {
            xar_cpp_user_defs_loop(rest, acc)
        }
    }
}

/// Mark slash-bearing top-level `def`/`defmacro`/`defvar` declarations with `tl:` so they never split as `mod::member`.
pub fn xar_cpp_top_slash_defs_loop(forms: Val, stbl: Val, kw: Val) -> Val {
    if forms.is_none() {
        kw
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
            xar_cpp_top_slash_defs_loop(rem, stbl, kw)
        } else if ((al_eq(head(f), sym("def")) ||
                al_eq(head(f), sym("defun")) ||
                al_eq(head(f), sym("def-")) ||
                al_eq(head(f), sym("defun-local"))) &&
            al_truthy(xar_fn_hdr_p(head(tail(f))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            xar_cpp_top_slash_defs_loop(rem, stbl, (if (bytes_find_byte(fraw, 0, 47) >= 0) { xar_top_slash_mark_one(fraw, stbl, kw) } else { kw }))
        } else if ((al_eq(head(f), sym("defmacro")) || al_eq(head(f), sym("defvar"))) && symbolp(head(tail(f)))) {
            let raw = head(tail(f)).to_string();
            xar_cpp_top_slash_defs_loop(rem, stbl, (if (bytes_find_byte(raw, 0, 47) >= 0) { xar_top_slash_mark_one(raw, stbl, kw) } else { kw }))
        } else {
            xar_cpp_top_slash_defs_loop(rem, stbl, kw)
        }
    }
}

/// Precompute base C++ identifiers and a raw-to-base map in one pass so collision checks avoid re-sanitizing symbols.
pub fn xar_cpp_mangle_bases_and_map(names: Val, kw: Val, bases: Val, bmap: Val) -> Val {
    if names.is_none() {
        (bases, bmap)
    } else {
        let raw = head(names);
        let b = xar_cpp_sanitize_ident_base(raw, kw);
        xar_cpp_mangle_bases_and_map(tail(names), kw, map_put(bases, b, true), map_put(bmap, raw, b))
    }
}

/// Assign unique C++ identifiers across all symbols while populating the `scache` memo table for slash-free names.
pub fn xar_cpp_mangle_assign2(names: Val, kw: Val, bases: Val, bmap: Val, taken: Val, ov: Val, scache: Val, udefs: Val) -> Val {
    if names.is_none() {
        (taken, ov, scache)
    } else {
        let raw = head(names);
        let b = bmap.get(raw);
        let owner_ok = ((taken.get(b) == sym("internal")) && udefs.get(raw).is_none());
        let cacheable = (bytes_find_byte(raw, 0, 47) < 0);
        if ((raw == "_") || (!taken.contains_key(b)) || al_truthy(owner_ok)) {
            xar_cpp_mangle_assign2(tail(names), kw, bases, bmap, map_put(taken, b, raw), ov, (if al_truthy(cacheable) { map_put(scache, raw, b) } else { scache }), udefs)
        } else {
            let cand = xar_mangle_fresh(b, 2, taken, bases);
            xar_cpp_mangle_assign2(tail(names), kw, bases, bmap, map_put(taken, cand, raw), map_put(ov, concat("mg: ", raw), cand), (if al_truthy(cacheable) { map_put(scache, raw, cand) } else { scache }), udefs)
        }
    }
}

/// Build the per-program C++20 keyword, `tl:` slash-def, `scache`, and injective mangling table.
pub fn xar_cpp_build_mangle(forms: Val, stbl: Val) -> Val {
    let kw00 = map_put(xar_cpp_kw_map(), "qm-on", true);
    let kw01 = xar_top_slash_marks(stbl, xar_merge_map(kw00, xar_qual_mods_loop(forms, HashMap::new())));
    let kw0 = xar_cpp_top_slash_defs_loop(forms, stbl, kw01);
    let names0 = xar_collect_syms(forms, None, HashMap::new(), None);
    let names = xar_append_fast(names0, xar_synth_ctor_names(forms, xar_name_set(names0, HashMap::new()), None));
    let udefs = xar_cpp_user_defs_loop(forms, HashMap::new());
    let inames = xar_cpp_internal_names();
    let res0 = map_put(xar_list_to_set(xar_cpp_helper_names()), "_", true);
    let taken0 = xar_mark_internal(map_keys(inames), res0);
    let kw1 = xar_mangle_marks_pfx(map_keys(inames), "int: ", kw0);
    let (bases, bmap) = xar_cpp_mangle_bases_and_map(names, kw0, HashMap::new(), HashMap::new());
    let (taken, ov, scache) = xar_cpp_mangle_assign2(names, kw0, bases, bmap, taken0, HashMap::new(), HashMap::new(), udefs);
    map_put(xar_mangle_marks(map_keys(taken), xar_merge_map(kw1, ov)), sym("scache"), scache)
}

/// Fetch the prebuilt C++20 mangling/keyword table from the symbol table, falling back to the base keyword set.
pub fn xar_cpp_stbl_kw(stbl: Val) -> Val {
    let k = (if stbl.is_none() { None } else { stbl.get("__kw_cpp") });
    if k.is_none() {
        xar_cpp_kw_map()
    } else {
        k
    }
}

/// Format a top-level function name for C++20 (`main` is already reserved to `main_` via `xar-cpp-kw-map`).
pub fn xar_cpp_fn_name_for(raw: Val, _curmod: Val, kw: Val) -> Val {
    xar_cpp_sanitize_ident(raw, kw)
}

/// Create a fresh C++20 lexical scope environment backed by the symbol table's mangling map.
pub fn xar_cpp_env_empty(stbl: Val) -> Val {
    vec![HashMap::new(), HashMap::new(), xar_cpp_stbl_kw(stbl), None, HashMap::new(), HashMap::new()]
}

/// Allocate a collision-free C++20 local variable name, appending numeric suffixes when shadowing in-scope names.
pub fn xar_cpp_env_alloc(raw_sym: Val, env: Val) -> Val {
    let raw = (if symbolp(raw_sym) { raw_sym.to_string() } else { "v_" });
    let kw = xar_env_kw(env);
    let base = xar_cpp_sanitize_ident(raw, kw);
    let rmap = xar_env_rmap(env);
    let used = xar_env_used(env);
    let need_fresh = (used.contains_key(base) || kw.contains_key(concat("int: ", base)));
    let chosen = (if al_truthy(need_fresh) { xar_env_fresh_loop(base, 2, used, kw) } else { base });
    let nrmap = map_put(rmap, raw, chosen);
    let nused = map_put(used, chosen, true);
    (chosen, vec![nrmap, nused, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)])
}

/// Allocate a fresh C++20 local variable name while keeping `_` intact as a discard marker.
pub fn xar_cpp_env_alloc_wild(raw_sym: Val, env: Val) -> Val {
    let raw = (if symbolp(raw_sym) { raw_sym.to_string() } else { "_" });
    if (raw == "_") {
        ("_", env)
    } else {
        xar_cpp_env_alloc(raw_sym, env)
    }
}

/// Resolve a type or ADT variant name to its C++20 PascalCase identifier, qualifying cross-namespace inline modules with `::`.
pub fn xar_cpp_lookup_pascal(raw: Val, env: Val, stbl: Val, kw: Val) -> Val {
    let cm = xar_env_curmod(env);
    let (tmod, mem) = xar_resolve_mod_sym(raw, true, env, stbl);
    if (!tmod.is_none()) {
        let qlow = concat(tmod, "/", string_downcase(mem));
        let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", qlow)) });
        let mbase = xar_cpp_fix_head((if hit.is_none() { xar_pascal_loop(mem, 0, mem.len(), true, None) } else { hit }), kw);
        if ((!cm.is_none()) && (cm == tmod)) {
            mbase
        } else {
            concat(xar_cpp_fmt_mod_path(tmod, kw), "::", mbase)
        }
    } else {
        let n = raw.len();
        let sl = if ((raw == "/") ||
                (raw == "fx/") ||
                (raw == "f64/") ||
                (raw == "/=") ||
                (bytes_find_byte(raw, 0, 47) < 0)) {
            -1
        } else {
            xar_last_slash_loop(raw, 0, n, -1)
        };
        if ((sl > 0) &&
            (al_wrap((sl + 1)) < n) &&
            al_truthy(xar_qual_prefix_ok(
                raw,
                (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                kw
            ))) {
            let pfx = (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem_2 = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let low = string_downcase(raw);
            let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", low)) });
            let mbase = (if hit.is_none() { xar_pascal_loop(mem_2, 0, mem_2.len(), true, None) } else { hit });
            concat(xar_cpp_fmt_mod_path(pfx, kw), "::", xar_cpp_fix_head(mbase, kw))
        } else {
            let low = string_downcase(raw);
            let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", low)) });
            let base = (if hit.is_none() { xar_pascal_loop(raw, 0, raw.len(), true, None) } else { hit });
            xar_cpp_fix_head(base, kw)
        }
    }
}

/// Resolve a symbol reference in C++20 by checking local bindings, inline namespaces (`mod::fn`), and injective mangling.
pub fn xar_cpp_env_lookup(raw: Val, env: Val, stbl: Val) -> Val {
    let hit = xar_env_rmap(env).get(raw);
    if al_truthy(hit) {
        hit
    } else {
        let kw = xar_env_kw(env);
        let cm = xar_env_curmod(env);
        if ((bytes_find_byte(raw, 0, 47) < 0) &&
            al_truthy({
                let uq = xar_env_unqual(env);
                (uq.is_none() || (!uq.contains_key(string_downcase(raw))))
            })) {
            xar_cpp_sanitize_ident(raw, kw)
        } else {
            let (tmod, mem) = xar_resolve_mod_sym(raw, None, env, stbl);
            if (!tmod.is_none()) {
                let mfn = xar_cpp_sanitize_ident(mem, kw);
                if ((!cm.is_none()) && (cm == tmod)) {
                    mfn
                } else {
                    concat(xar_cpp_fmt_mod_path(tmod, kw), "::", mfn)
                }
            } else {
                xar_cpp_sanitize_ident(raw, kw)
            }
        }
    }
}

/// Mark sanitized imported symbol names as used in the C++20 scope environment to prevent local shadowing collisions.
pub fn xar_cpp_add_used_idents(ks: Val, kw: Val, used: Val) -> Val {
    if ks.is_none() {
        used
    } else {
        xar_cpp_add_used_idents(tail(ks), kw, map_put(used, xar_cpp_sanitize_ident(head(ks), kw), true))
    }
}

/// Update C++20 scope aliases, unqualified imports, and reserved names from an `(import ...)` form.
pub fn xar_cpp_env_apply_import(env: Val, f: Val, stbl: Val) -> Val {
    if (!(pairp(tail(f)) && symbolp(head(tail(f))))) {
        env
    } else {
        let tm = string_downcase(head(tail(f)).to_string());
        let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
        let apfx = (if al_truthy(has_al) { string_downcase(alias.to_string()) } else { tm });
        let al0 = xar_env_aliases(env);
        let al1 = map_put((if al0.is_none() { HashMap::new() } else { al0 }), apfx, tm);
        let uq0 = {
            let m = xar_env_unqual(env);
            if m.is_none() {
                HashMap::new()
            } else {
                m
            }
        };
        let uq1 = (if (al_truthy(has_on) && al_truthy(xar_proper_list_p(onlys))) { xar_env_add_only(uq0, tm, onlys) } else { (if al_truthy(has_al) { uq0 } else { {
            let exp_all = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exp_all_", tm)) });
            let exps = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exps_", tm)) });
            if ((!al_truthy(exp_all)) && (!exps.is_none())) {
                xar_env_add_keys(uq0, tm, map_keys(exps))
            } else {
                let defs = (if stbl.is_none() { None } else { stbl.get(concat("__mod_defs_", tm)) });
                if defs.is_none() {
                    uq0
                } else {
                    xar_env_add_keys(uq0, tm, map_keys(defs))
                }
            }
        } }) });
        let kw = xar_env_kw(env);
        let u1 = xar_cpp_add_used_idents(map_keys(uq1), kw, xar_env_used(env));
        let u2 = map_put(u1, xar_cpp_sanitize_ident(apfx, kw), true);
        xar_env_with_mod(xar_env_with_used(env, u2), xar_env_curmod(env), al1, uq1)
    }
}

/// Pre-register top-level or module function names in the C++20 used-identifier set before rendering bodies.
pub fn xar_cpp_collect_top_defs(forms: Val, kw: Val, curmod: Val, used: Val) -> Val {
    if forms.is_none() {
        used
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (xar_proper_list_len(f) >= 3) &&
            (((al_eq(head(f), sym("defun")) ||
                        al_eq(head(f), sym("defun-local")) ||
                        al_eq(head(f), sym("def")) ||
                        al_eq(head(f), sym("def-"))) &&
                    al_truthy(xar_fn_hdr_p(head(tail(f))))) ||
                (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f)))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            xar_cpp_collect_top_defs(rem, kw, curmod, map_put(used, xar_cpp_fn_name_for(fraw, curmod, kw), true))
        } else {
            xar_cpp_collect_top_defs(rem, kw, curmod, used)
        }
    }
}

/// Populate the C++20 lexical rename map with top-level/module function and macro bindings.
pub fn xar_cpp_seed_def_names(forms: Val, rmap: Val, kw: Val, curmod: Val) -> Val {
    if forms.is_none() {
        rmap
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (xar_proper_list_len(f) >= 3) &&
            (((al_eq(head(f), sym("def")) ||
                        al_eq(head(f), sym("defun")) ||
                        al_eq(head(f), sym("def-")) ||
                        al_eq(head(f), sym("defun-local"))) &&
                    al_truthy(xar_fn_hdr_p(head(tail(f))))) ||
                (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f)))))) {
            let (_fsym, raw, _tps) = xar_split_fn_hdr(head(tail(f)));
            xar_cpp_seed_def_names(tail(forms), map_put(rmap, raw, xar_cpp_fn_name_for(raw, curmod, kw)), kw, curmod)
        } else {
            xar_cpp_seed_def_names(tail(forms), rmap, kw, curmod)
        }
    }
}

/// Seed a C++20 scope environment with top-level or namespace definition names and used-identifier reservations.
pub fn xar_cpp_env_seed_top_defs(forms: Val, env: Val) -> Val {
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let u1 = xar_cpp_collect_top_defs(forms, kw, cm, xar_env_used(env));
    let rm = xar_cpp_seed_def_names(forms, xar_env_rmap(env), kw, cm);
    vec![rm, u1, kw, cm, xar_env_aliases(env), xar_env_unqual(env)]
}

/// Pick a collision-free C++20 template parameter name, preferring `<Base>T` (e.g. `OkT`, `ErrT`) before numeric suffixes.
pub fn xar_cpp_tparam_fresh(base: Val, taken: Val) -> Val {
    let cand_t = concat(base, "T");
    if (!taken.contains_key(cand_t)) {
        cand_t
    } else {
        xar_tparam_fresh(base, 2, taken)
    }
}

/// Insert a list of string names into a `taken` set map.
pub fn xar_cpp_add_str_set(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        xar_cpp_add_str_set(tail(xs), map_put(m, head(xs), true))
    }
}

/// Disambiguate C++20 template type parameters against prelude types, scope type declarations, and declaring struct/variant names.
pub fn xar_cpp_disambig_tparams_loop(tps: Val, kw: Val, taken: Val, acc_vs: Val, tpmap: Val) -> Val {
    if tps.is_none() {
        (reverse(acc_vs), tpmap)
    } else {
        let tp = head(tps);
        let base = xar_cpp_pascal_ident(tp, kw);
        let chosen = (if taken.contains_key(base) { xar_cpp_tparam_fresh(base, taken) } else { base });
        let ntaken = map_put(taken, chosen, true);
        let ntpmap = (if tpmap.contains_key(tp) { tpmap } else { map_put(tpmap, tp, chosen) });
        xar_cpp_disambig_tparams_loop(tail(tps), kw, ntaken, cons(chosen, acc_vs), ntpmap)
    }
}

/// Convert C++20 generic header parameters into distinct `typename` names that never shadow declared structs, ADTs, or variants.
pub fn xar_cpp_disambig_tparams(tps: Val, kw: Val, env: Val, stbl: Val, extra_names: Val) -> Val {
    let (vtps, _evs) = xar_partition_tparams(tps);
    if vtps.is_none() {
        (None, None)
    } else {
        let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
        let top_ts = (if stbl.is_none() { None } else { stbl.get("__cpp_decl_types_top") });
        let mod_ts = if (stbl.is_none() || cm.is_none()) {
            None
        } else {
            stbl.get(concat("__cpp_decl_types_", cm))
        };
        let t0 = (if top_ts.is_none() { HashMap::new() } else { top_ts });
        let t1 = (if mod_ts.is_none() { t0 } else { xar_merge_map(t0, mod_ts) });
        let t2 = xar_cpp_add_str_set(vec!["AlVal", "AlSym", "AlPid", "AlPair", "AlMap", "AlBox", "Std"], t1);
        let taken = xar_cpp_add_str_set(extra_names, t2);
        xar_cpp_disambig_tparams_loop(vtps, kw, taken, None, HashMap::new())
    }
}

/// Translate a list of Alien type expressions into C++20 type strings while respecting template type parameters in scope.
pub fn xar_cpp_render_type_list(tys: Val, kw: Val, env: Val, stbl: Val, tpset: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        xar_cpp_render_type_list(tail(tys), kw, env, stbl, tpset, cons(xar_cpp_render_type_tp(head(tys), kw, env, stbl, tpset), acc))
    }
}

/// Translate an Alien gradual type into idiomatic C++20 type syntax (`int64_t`, `double`, `std::vector`, `std::optional`, `AlBox`, etc.).
pub fn xar_cpp_render_type_tp(ty0: Val, kw: Val, env: Val, stbl: Val, tpset: Val) -> Val {
    let ty = xar_canon_or_nil_ty(ty0);
    let eff_tp = xar_eff_tpset(tpset, stbl);
    let box_set = (if stbl.is_none() { None } else { stbl.get("__cpp_box_types") });
    if symbolp(ty) {
        let (isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        let raw_sym = if al_truthy(isb) {
            (&ty.to_string()[1..ty.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            ty.to_string()
        };
        if ((!eff_tp.is_none()) && eff_tp.contains_key(nm)) {
            let hit = eff_tp.get(nm);
            if stringp(hit) {
                hit
            } else {
                xar_cpp_pascal_ident(nm, kw)
            }
        } else if ((nm == "i64") || (nm == "int") || (nm == "fixnum")) {
            "int64_t"
        } else if (nm == "i32") {
            "int32_t"
        } else if (nm == "u32") {
            "uint32_t"
        } else if (nm == "u64") {
            "uint64_t"
        } else if (nm == "u8") {
            "uint8_t"
        } else if al_truthy(xar_str_eq2(nm, "f64", "float")) {
            "double"
        } else if (nm == "f32") {
            "float"
        } else if al_truthy(xar_str_eq2(nm, "bool", "boolean")) {
            "bool"
        } else if ((nm == "str") || (nm == "string") || (nm == "slice")) {
            "std::string"
        } else if al_truthy(xar_str_eq2(nm, "sym", "symbol")) {
            "AlSym"
        } else if (nm == "f64-vec") {
            "std::vector<double>"
        } else if (nm == "i64-vec") {
            "std::vector<int64_t>"
        } else if (nm == "f32-vec") {
            "std::vector<float>"
        } else if (nm == "i32-vec") {
            "std::vector<int32_t>"
        } else if (nm == "u8-vec") {
            "std::vector<uint8_t>"
        } else if (nm == "pid") {
            "AlPid<>"
        } else if ((nm == "any") || (nm == "val") || (nm == "t")) {
            "AlVal"
        } else if ((nm == "list") || (nm == "vec") || (nm == "vector") || (nm == "pvec")) {
            "std::vector<AlVal>"
        } else if (nm == "map") {
            "AlMap"
        } else if (nm == "pair") {
            "AlPair"
        } else if (nm == "tuple") {
            "std::vector<AlVal>"
        } else if (nm == "future") {
            "AlVal"
        } else {
            let res = xar_cpp_lookup_pascal(raw_sym, env, stbl, kw);
            if ((!box_set.is_none()) && box_set.contains_key(nm)) {
                concat("AlBox<", res, ">")
            } else {
                res
            }
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = xar_strip_eff_type_args(tail(ty), hn, stbl, xar_env_to_mod_ctx(env));
        let stbl_nobox = (if box_set.is_none() { stbl } else { map_put(stbl, "__cpp_box_types", None) });
        if (hn == "?") {
            let inner = (if pairp(args) { xar_cpp_render_type_tp(head(args), kw, env, stbl, tpset) } else { "AlVal" });
            concat("std::optional<", inner, ">")
        } else if (hn == "tuple") {
            let ts = xar_cpp_render_type_list(args, kw, env, stbl, tpset, None);
            if ts.is_none() {
                "std::vector<AlVal>"
            } else {
                concat("std::tuple<", string_join(ts, ", "), ">")
            }
        } else if (hn == "future") {
            "AlVal"
        } else if ((hn == "list") || (hn == "vec") || (hn == "pvec")) {
            let elem = if pairp(args) {
                xar_cpp_render_type_tp(head(args), kw, env, stbl_nobox, tpset)
            } else {
                "AlVal"
            };
            let vlen = (if (hn == "list") { -1 } else { xar_vec_tail_len(args) });
            if (vlen < 0) {
                concat("std::vector<", elem, ">")
            } else {
                concat("std::vector<", elem, ">", xar_len_cmt(vlen))
            }
        } else if al_truthy(xar_prim_vec_head_p(hn)) {
            let vlen = xar_prim_vec_len(args);
            if (vlen < 0) {
                xar_cpp_render_type_tp(head(ty), kw, env, stbl, tpset)
            } else {
                concat("std::vector<", xar_cpp_prim_vec_elem(hn), ">", xar_len_cmt(vlen))
            }
        } else if (hn == "map") {
            let kt = if pairp(args) {
                xar_cpp_render_type_tp(head(args), kw, env, stbl_nobox, tpset)
            } else {
                "AlVal"
            };
            let vt = if (pairp(args) && pairp(tail(args))) {
                xar_cpp_render_type_tp(head(tail(args)), kw, env, stbl_nobox, tpset)
            } else {
                "AlVal"
            };
            concat("std::unordered_map<", kt, ", ", vt, ">")
        } else if (hn == "pair") {
            let at = (if pairp(args) { xar_cpp_render_type_tp(head(args), kw, env, stbl, tpset) } else { "AlVal" });
            let bt = if (pairp(args) && pairp(tail(args))) {
                xar_cpp_render_type_tp(head(tail(args)), kw, env, stbl, tpset)
            } else {
                "AlVal"
            };
            concat("std::pair<", at, ", ", bt, ">")
        } else if (hn == "values") {
            let ts = xar_cpp_render_type_list(args, kw, env, stbl, tpset, None);
            if ts.is_none() {
                "AlVal"
            } else if tail(ts).is_none() {
                head(ts)
            } else {
                concat("std::tuple<", string_join(ts, ", "), ">")
            }
        } else if al_truthy(xar_str_eq2(hn, "fn", "function")) {
            let ps = if (pairp(args) && al_truthy(xar_proper_list_p(head(args)))) {
                xar_cpp_render_type_list(head(args), kw, env, stbl_nobox, tpset, None)
            } else {
                None
            };
            let rt = if (pairp(args) && pairp(tail(args))) {
                xar_cpp_render_ret_type_tp(head(tail(args)), kw, env, stbl_nobox, tpset)
            } else {
                "AlVal"
            };
            concat("std::function<", rt, "(", string_join(ps, ", "), ")>")
        } else if (hn == "struct") {
            if (pairp(args) && tail(args).is_none()) {
                xar_cpp_render_type_tp(head(args), kw, env, stbl, tpset)
            } else {
                "AlVal"
            }
        } else if (hn == "or") {
            let ts = xar_dedup_strs(
                xar_strip_blk_cmts_list(
                    xar_cpp_render_type_list(xar_flatten_or_args(args), kw, env, stbl, tpset, None),
                    None
                )
            );
            if ts.is_none() {
                "AlVal"
            } else if tail(ts).is_none() {
                head(ts)
            } else {
                concat("AlVal /* ", string_join(ts, " | "), " */")
            }
        } else if (hn == "pid") {
            if pairp(args) {
                concat("AlPid<", xar_cpp_render_type_tp(head(args), kw, env, stbl, tpset), ">")
            } else {
                "AlPid<>"
            }
        } else {
            let cname = xar_cpp_lookup_pascal(head(ty).to_string(), env, stbl, kw);
            let ts = xar_cpp_render_type_list(args, kw, env, stbl_nobox, eff_tp, None);
            let res = (if ts.is_none() { cname } else { concat(cname, "<", string_join(ts, ", "), ">") });
            if ((!box_set.is_none()) && box_set.contains_key(hn)) {
                concat("AlBox<", res, ">")
            } else {
                res
            }
        }
    } else {
        "AlVal"
    }
}

/// Translate an Alien type expression into C++20 syntax without active generic type parameters.
pub fn xar_cpp_render_type(ty: Val, kw: Val, env: Val, stbl: Val) -> Val {
    xar_cpp_render_type_tp(ty, kw, env, stbl, None)
}

/// Format a C++20 function return type, mapping `(values ...)` annotations to `std::tuple<...>`.
pub fn xar_cpp_render_ret_type_tp(ty: Val, kw: Val, env: Val, stbl: Val, tpset: Val) -> Val {
    xar_cpp_render_type_tp(ty, kw, env, stbl, tpset)
}

/// Format a C++20 function return type without active generic type parameters.
pub fn xar_cpp_render_ret_type(ty: Val, kw: Val, env: Val, stbl: Val) -> Val {
    xar_cpp_render_ret_type_tp(ty, kw, env, stbl, None)
}

/// Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2.
pub fn xar_cpp_multi_ret_ty_p(ty: Val) -> Val {
    (
        pairp(ty) &&
        (
            symbolp(head(ty)) &&
            ((string_downcase(head(ty).to_string()) == "values") && (xar_proper_list_len(tail(ty)) >= 2))
        )
    )
}

/// Build a concrete `std::tuple<AlVal, ...>` return type of arity `n` so inferred multi-return functions never emit deduced `auto` prototypes.
pub fn xar_cpp_tuple_alval_loop(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        concat("std::tuple<", string_join(acc, ", "), ">")
    } else {
        xar_cpp_tuple_alval_loop(al_wrap((n - 1)), cons("AlVal", acc))
    }
}

/// C++ name of a trait concept, honoring the declaration's own casing.
pub fn xar_cpp_trait_name(traw: String, stbl: Val, kw: Val) -> String {
    xar_pascal_ident(al_map_get_or(stbl, concat("__trait_pascal_", string_downcase(traw)), traw), kw)
}

/// Per-method parameter name of a concept requirement (`m2_y`), so two methods declaring the same
/// parameter name with different types never collapse into one unsatisfiable requirement.
pub fn xar_cpp_concept_pname(mraw: String, pname: String, kw: Val) -> String {
    xar_cpp_sanitize_ident(concat(string_downcase(mraw), "-", pname), kw)
}

/// Collect the `Type name` parameters one trait method contributes to a concept's `requires` clause.
pub fn xar_cpp_concept_params_one(params: Val, mraw: String, env: Val, stbl: Val, kw: Val, tpset: Val, acc: Val) -> Val {
    if (!pairp(params)) {
        acc
    } else {
        let (psym, has_ty, ty) = xar_split_typed_item(head(params));
        xar_cpp_concept_params_one(tail(params), mraw, env, stbl, kw, tpset, cons(
            concat((if al_truthy(has_ty) { xar_cpp_render_type_tp(ty, kw, env, stbl, tpset) } else { "AlVal" }), " ", xar_cpp_concept_pname(mraw, psym.to_string(), kw)),
            acc
        ))
    }
}

/// Walk every trait method, gathering the `requires` parameter list of the generated concept.
pub fn xar_cpp_concept_params(ms: Val, env: Val, stbl: Val, kw: Val, tpset: Val, seen: Val, acc: Val) -> Val {
    if ms.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let (mraw, params, _hr, _rt) = xar_trait_method_parts(head(ms));
        xar_cpp_concept_params(tail(ms), env, stbl, kw, tpset, seen, xar_cpp_concept_params_one(params, mraw, env, stbl, kw, tpset, acc))
    }
}

/// Alien name a C++ impl method is rendered under: its own name, which the overload set keys on, or
/// a trait-qualified name when an ordinary top-level function already owns that name.
pub fn xar_cpp_method_raw(tlow: String, mraw: String, stbl: Val) -> String {
    let mlow = string_downcase(mraw);
    if al_truthy(xar_trait_owns_method_p(tlow, mlow, stbl)) {
        mraw
    } else {
        concat(tlow, "-", mlow)
    }
}

/// Render one C++20 impl member's comment-stripped parameter-type list so overloads whose C++ types
/// collapse (zero-arg methods or different-length `std::vector<T>` impls) can be detected.
pub fn xar_cpp_member_ptys_loop(params: Val, kw: Val, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if (!pairp(params)) {
        string_join(reverse(acc), ",")
    } else {
        let (_ps, has_ty, ty) = xar_split_typed_item(head(params));
        let ts = if al_truthy(has_ty) {
            xar_strip_blk_cmts(xar_cpp_render_type(ty, kw, env, stbl))
        } else {
            "auto"
        };
        xar_cpp_member_ptys_loop(tail(params), kw, env, stbl, cons(ts, acc))
    }
}

/// Canonical C++ overload signature key of an impl member (`name(T1,T2)` with `/* len=N */` stripped).
pub fn xar_cpp_member_sig_key(d: Val, tlow: String, env: Val, stbl: Val) -> String {
    let base = xar_cpp_method_raw(tlow, xar_impl_member_name(d), stbl);
    let kw = xar_env_kw(env);
    let (params, _hr, _rt) = xar_def_sig_parts(d);
    concat(string_downcase(base), "(", xar_cpp_member_ptys_loop(params, kw, env, stbl, None), ")")
}

/// Check whether any member of one impl shares the given C++ overload signature key.
pub fn xar_cpp_impl_has_sig_p(ds: Val, sig: String, tlow: String, env: Val, stbl: Val) -> bool {
    if ds.is_none() {
        None
    } else if (xar_cpp_member_sig_key(head(ds), tlow, env, stbl) == sig) {
        true
    } else {
        xar_cpp_impl_has_sig_p(tail(ds), sig, tlow, env, stbl)
    }
}

/// True when an earlier impl of trait `tlow` (before `target`) already defines an overload with the
/// same C++ parameter signature `sig`.
pub fn xar_cpp_earlier_has_sig_p(impls: Val, target: Val, sig: String, tlow: String, env: Val, stbl: Val) -> bool {
    if impls.is_none() {
        None
    } else if (head(impls) == target) {
        None
    } else if al_truthy(xar_cpp_impl_has_sig_p(xar_impl_members(head(impls)), sig, tlow, env, stbl)) {
        true
    } else {
        xar_cpp_earlier_has_sig_p(tail(impls), target, sig, tlow, env, stbl)
    }
}

/// Test whether a C++20 parameter-type list contains at least one plain `bool` parameter.
pub fn xar_cpp_has_bool_pty_p(ptypes: Val) -> bool {
    if (!pairp(ptypes)) {
        None
    } else if (xar_strip_blk_cmts(head(ptypes)) == "bool") {
        true
    } else {
        xar_cpp_has_bool_pty_p(tail(ptypes))
    }
}

/// True when a `bool` impl member should render its body under a per-impl helper and expose a
/// C++20 `std::same_as<bool> || std::same_as<std::nullptr_t>` forwarding template on the trait
/// method name, so string literals (`const char*`) bind to `std::string` instead of `bool` and
/// `nullptr` (`nil`) binds to `bool` instead of `std::string(nullptr)`.
pub fn xar_cpp_bool_wrap_p(f: Val, d: Val, tlow: String, env: Val, stbl: Val) -> bool {
    let (_traw, ty) = xar_impl_hdr(f);
    if (!(xar_ty_head_label(ty) == "bool")) {
        None
    } else {
        let sig = xar_cpp_member_sig_key(d, tlow, env, stbl);
        let collides = xar_cpp_earlier_has_sig_p(xar_trait_impls(tlow, stbl), f, sig, tlow, env, stbl);
        if al_truthy(collides) {
            None
        } else {
            let params = head(tail(tail(d)));
            if (!(params.is_none() || pairp(params))) {
                None
            } else {
                let (_pns, ptypes, has_rest, _pr, _up, _e1) = xar_cpp_bind_params(params, None, env, stbl);
                (if (!al_truthy(has_rest)) { xar_cpp_has_bool_pty_p(ptypes) } else { None })
            }
        }
    }
}

/// Assemble template parameters, `requires` clauses, wrapper parameters, and forwarding arguments
/// for a C++20 constrained `bool` trait overload.
pub fn xar_cpp_bool_wrap_parts(pnames: Val, ptypes: Val, idx: i64, acc_tp: Val, acc_req: Val, acc_p: Val, acc_arg: Val) -> Val {
    if ((!pairp(pnames)) || (!pairp(ptypes))) {
        (reverse(acc_tp), reverse(acc_req), reverse(acc_p), reverse(acc_arg))
    } else {
        let pn = head(pnames);
        let pt = head(ptypes);
        let is_bool = (xar_strip_blk_cmts(pt) == "bool");
        if al_truthy(is_bool) {
            let tv = concat("XarB", idx.to_string());
            xar_cpp_bool_wrap_parts(tail(pnames), tail(ptypes), al_wrap((idx + 1)), cons(concat("typename ", tv), acc_tp), cons(
                concat("(std::same_as<std::decay_t<", tv, ">, bool> || std::same_as<std::decay_t<", tv, ">, std::nullptr_t>)"),
                acc_req
            ), cons(concat(tv, " ", pn), acc_p), cons(concat("static_cast<bool>(", pn, ")"), acc_arg))
        } else {
            xar_cpp_bool_wrap_parts(tail(pnames), tail(ptypes), al_wrap((idx + 1)), acc_tp, acc_req, cons(concat(pt, " ", pn), acc_p), cons(concat("std::move(", pn, ")"), acc_arg))
        }
    }
}

/// Emit the constrained inline forwarding template overload of one `bool` impl member so `const char*`
/// never beats `std::string` via pointer-to-bool conversion and `nullptr` dispatches to `bool`.
pub fn xar_cpp_bool_wrap_decl(f: Val, d: Val, tlow: String, env: Val, stbl: Val) -> String {
    let (traw, ty) = xar_impl_hdr(f);
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let mraw = xar_impl_member_name(d);
    let ov_name = xar_cpp_fn_name_for(xar_cpp_method_raw(tlow, mraw, stbl), cm, kw);
    let helper_name = xar_cpp_fn_name_for(concat(xar_impl_base_raw(traw, ty), "-", string_downcase(mraw)), cm, kw);
    let params = head(tail(tail(d)));
    let rest = tail(tail(tail(d)));
    let mod_ctx = xar_env_to_mod_ctx(env);
    let (has_ret, raw_ret, _hc, _cs, _rq, _en, _dc, body) = xar_split_defun_parts_ev(rest, None);
    let (ret_ty_expr, _hrp, _rpred) = if al_truthy(has_ret) {
    xar_split_ret_refinement_tp(raw_ret, stbl, None, mod_ctx)
} else {
    (None, None, None)
};
    let (pnames, ptypes, _has_rest, _pr, _up, env1) = xar_cpp_bind_params(params, None, env, stbl);
    let inferred_mv = (if al_truthy(has_ret) { 0 } else { xar_cpp_body_values_arity(body) });
    let ret_ann = (if al_truthy(has_ret) { xar_cpp_render_ret_type_tp(ret_ty_expr, kw, env1, stbl, None) } else { (if (inferred_mv >= 2) { xar_cpp_tuple_alval_loop(inferred_mv, None) } else { "AlVal" }) });
    let (tps, reqs, wps, wargs) = xar_cpp_bool_wrap_parts(pnames, ptypes, 0, None, None, None, None);
    concat("template <", string_join(tps, ", "), ">\n", "requires (", string_join(reqs, " && "), ")\n", "[[nodiscard]] inline ", ret_ann, " ", ov_name, "(", string_join(wps, ", "), ") {\n", "  return ", helper_name, "(", string_join(wargs, ", "), ");\n", "}\n")
}

/// Rename one C++20 impl member when its trait does not own the bare method name, when an earlier
/// impl already claims the exact same C++ overload signature, or when a `bool` impl member is
/// fronted by a constrained forwarding template.
pub fn xar_cpp_impl_member_for(f: Val, d: Val, tlow: String, env: Val, stbl: Val) -> Val {
    let mraw = xar_impl_member_name(d);
    let sig = xar_cpp_member_sig_key(d, tlow, env, stbl);
    let collides = xar_cpp_earlier_has_sig_p(xar_trait_impls(tlow, stbl), f, sig, tlow, env, stbl);
    if (al_truthy(collides) || al_truthy(xar_cpp_bool_wrap_p(f, d, tlow, env, stbl))) {
        let (traw, ty) = xar_impl_hdr(f);
        xar_impl_member_rename(xar_impl_base_raw(traw, ty), d)
    } else if al_truthy(xar_trait_owns_method_p(tlow, string_downcase(mraw), stbl)) {
        d
    } else {
        cons(head(d), cons(string_to_symbol(xar_cpp_method_raw(tlow, mraw, stbl)), tail(tail(d))))
    }
}

/// Rename every member of an impl that needs a trait-qualified or collision-disambiguated C++ name.
pub fn xar_cpp_impl_members_named(f: Val, tlow: String, env: Val, stbl: Val) -> Val {
    xar_map_list(
        xar_impl_members(f),
        (|d| {
            xar_cpp_impl_member_for(f, d, tlow, env, stbl)
        })
    )
}

/// Emit one `{ m(x, y) } -> std::convertible_to<R>;` requirement per trait method.
pub fn xar_cpp_concept_reqs(ms: Val, tlow: String, env: Val, stbl: Val, kw: Val, tpset: Val, acc: XarStrlist) -> String {
    if ms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let (mraw, params, has_ret, ret) = xar_trait_method_parts(head(ms));
        let call = concat(xar_cpp_fn_name_for(xar_cpp_method_raw(tlow, mraw, stbl), xar_env_curmod(env), kw), "(", xar_cpp_concept_args(params, mraw, kw, None), ")");
        xar_cpp_concept_reqs(tail(ms), tlow, env, stbl, kw, tpset, cons(
            if al_truthy(has_ret) {
                concat("  { ", call, " } -> std::convertible_to<", xar_cpp_render_ret_type_tp(ret, kw, env, stbl, tpset), ">;\n")
            } else {
                concat("  { ", call, " };\n")
            },
            acc
        ))
    }
}

/// Argument names of one trait method, as the concept's requirement spells them.
pub fn xar_cpp_concept_args(params: Val, mraw: String, kw: Val, acc: XarStrlist) -> String {
    if (!pairp(params)) {
        string_join(reverse(acc), ", ")
    } else {
        let (psym, _ht, _ty) = xar_split_typed_item(head(params));
        xar_cpp_concept_args(tail(params), mraw, kw, cons(xar_cpp_concept_pname(mraw, psym.to_string(), kw), acc))
    }
}

/// Emit prototypes (and constrained `bool` forwarding templates) for every member of one impl.
pub fn xar_cpp_impl_protos_for(f: Val, ds: Val, tlow: String, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if ds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let d = head(ds);
        let named = xar_cpp_impl_member_for(f, d, tlow, env, stbl);
        let proto = xar_cpp_render_defun_proto(named, "pub", env, stbl);
        let wrap = if al_truthy(xar_cpp_bool_wrap_p(f, d, tlow, env, stbl)) {
            xar_cpp_bool_wrap_decl(f, d, tlow, env, stbl)
        } else {
            ""
        };
        xar_cpp_impl_protos_for(f, tail(ds), tlow, env, stbl, cons(concat(proto, wrap), acc))
    }
}

/// Emit constrained `bool` forwarding templates for an orphan impl whose trait was not declared here.
pub fn xar_cpp_impl_bool_wraps(f: Val, ds: Val, tlow: String, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if ds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let d = head(ds);
        let wrap = if al_truthy(xar_cpp_bool_wrap_p(f, d, tlow, env, stbl)) {
            concat(xar_cpp_bool_wrap_decl(f, d, tlow, env, stbl), "\n")
        } else {
            ""
        };
        xar_cpp_impl_bool_wraps(f, tail(ds), tlow, env, stbl, (if (wrap.len() == 0) { acc } else { cons(wrap, acc) }))
    }
}

/// Hoist the prototypes of every impl method of a trait above its concept, so unqualified lookup in
/// the concept and in later constrained templates finds the whole overload set.
pub fn xar_cpp_trait_impl_protos(impls: Val, tlow: String, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if impls.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_cpp_trait_impl_protos(tail(impls), tlow, env, stbl, cons(
            xar_cpp_impl_protos_for(head(impls), xar_impl_members(head(impls)), tlow, env, stbl, None),
            acc
        ))
    }
}

/// Prototypes of one impl's members.
pub fn xar_cpp_impl_protos(ds: Val, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if ds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_cpp_impl_protos(tail(ds), env, stbl, cons(xar_cpp_render_defun_proto(head(ds), "pub", env, stbl), acc))
    }
}

/// Render a Wave-T9C trait as a C++20 concept: the impls provide plain overloads, so the concept
/// states exactly the call expressions a conforming type must support.
pub fn xar_cpp_render_trait_env(f: Val, env: Val, stbl: Val) -> Val {
    let (traw, tyvar) = xar_trait_hdr(f);
    let kw = xar_env_kw(env);
    let tlow = string_downcase(traw);
    let cname = xar_cpp_trait_name(traw, stbl, kw);
    let tvlow = (if (tyvar == "") { "a" } else { tyvar });
    let tv = xar_pascal_ident(tvlow, kw);
    let tpset = map_put(HashMap::new(), tvlow, tv);
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let ms = xar_trait_methods(f);
    let protos = xar_cpp_trait_impl_protos(xar_trait_impls(tlow, stbl), tlow, env, stbl, None);
    let ps = xar_cpp_concept_params(ms, env, stbl_tp, kw, tpset, HashMap::new(), None);
    let reqs = xar_cpp_concept_reqs(ms, tlow, env, stbl_tp, kw, tpset, None);
    concat((if (protos.len() == 0) { "" } else { concat(protos, "\n") }), "// ", xar_cpp_sanitize_comment(xar_trait_note(cname), None), "\n", "template <typename ", tv, ">\n", if (reqs.len() == 0) {
        concat("concept ", cname, " = true;\n\n")
    } else {
        concat("concept ", cname, " = requires", (if (ps.len() == 0) { "" } else { concat("(", ps, ")") }), " {\n", reqs, "};\n\n")
    })
}

/// Render a Wave-T9C impl in C++20: each member becomes a plain overload of the trait method, which
/// is exactly the zero-overhead static dispatch the concept checks for.
pub fn xar_cpp_render_impl_env(f: Val, env: Val, stbl: Val) -> Val {
    let (traw, ty) = xar_impl_hdr(f);
    let kw = xar_env_kw(env);
    let tlow = string_downcase(traw);
    let cname = xar_cpp_trait_name(traw, stbl, kw);
    let wraps = if (xar_trait_form_of(tlow, stbl)).is_none() {
        xar_cpp_impl_bool_wraps(f, xar_impl_members(f), tlow, env, stbl, None)
    } else {
        ""
    };
    concat("// ", xar_cpp_sanitize_comment(concat("Alien impl (", cname, " ", xar_ty_expr_label(ty), ")"), None), "\n", xar_cpp_render_impl_defs(xar_cpp_impl_members_named(f, tlow, env, stbl), env, stbl, None), wraps)
}

/// Render the member definitions of a C++20 impl as overloads of the trait method name.
pub fn xar_cpp_render_impl_defs(ds: Val, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if ds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_cpp_render_impl_defs(tail(ds), env, stbl, cons(xar_cpp_render_defun_env(head(ds), "pub", env, stbl), acc))
    }
}

/// Format C++20 template header `template <typename A, typename B>\n` (or with `= AlVal` defaults on class/alias templates).
pub fn xar_cpp_fmt_tparams_decl_opts(tvars: Val, with_defaults: Val, acc: Val) -> Val {
    if tvars.is_none() {
        if acc.is_none() {
            ""
        } else {
            concat("template <", string_join(reverse(acc), ", "), ">\n")
        }
    } else {
        let entry = if al_truthy(with_defaults) {
            concat("typename ", head(tvars), " = AlVal")
        } else {
            concat("typename ", head(tvars))
        };
        xar_cpp_fmt_tparams_decl_opts(tail(tvars), with_defaults, cons(entry, acc))
    }
}

/// Format C++20 template header `template <typename A, typename B>\n` without default template arguments.
pub fn xar_cpp_fmt_tparams_decl(tvars: Val, acc: Val) -> Val {
    xar_cpp_fmt_tparams_decl_opts(tvars, None, acc)
}

/// Format one constrained C++20 template parameter: the terse `Ord A` form for a single constraint,
/// plain `typename A` when several constraints move to the trailing `requires` clause.
pub fn xar_cpp_tparam_entry(tv: Val, cs: Val, stbl: Val, kw: Val, with_defaults: Val, multi: Val) -> String {
    let head_2 = if (al_truthy(multi) || cs.is_none()) {
        concat("typename ", tv)
    } else {
        concat(xar_cpp_trait_name(head(cs), stbl, kw), " ", tv)
    };
    if al_truthy(with_defaults) {
        concat(head_2, " = AlVal")
    } else {
        head_2
    }
}

/// Build the trailing `requires (Ord<A> && Eq<A>)` clause for parameters carrying several constraints.
pub fn xar_cpp_requires_terms(tvars: Val, bounds: Val, stbl: Val, kw: Val, acc: XarStrlist) -> XarStrlist {
    if tvars.is_none() {
        reverse(acc)
    } else {
        let cs = (if bounds.is_none() { None } else { head(bounds) });
        xar_cpp_requires_terms(tail(tvars), (if bounds.is_none() { None } else { tail(bounds) }), stbl, kw, xar_rev_append(
            xar_map_list(
                cs,
                (|c| {
                    concat(xar_cpp_trait_name(c, stbl, kw), "<", head(tvars), ">")
                })
            ),
            acc
        ))
    }
}

/// Format the C++20 template header of a Wave-T9C constrained declaration, keeping declaration and
/// definition textually identical so the two agree on their constraints.
pub fn xar_cpp_tparams_decl_b(tvars: Val, bounds: Val, stbl: Val, kw: Val, with_defaults: Val, acc: XarStrlist) -> String {
    let multi = xar_multi_bound_p(bounds);
    if tvars.is_none() {
        ""
    } else {
        concat("template <", string_join(xar_cpp_tparam_entries(tvars, bounds, stbl, kw, with_defaults, multi, None), ", "), ">\n", if al_truthy(multi) {
            concat("requires (", string_join(xar_cpp_requires_terms(tvars, bounds, stbl, kw, None), " && "), ")\n")
        } else {
            ""
        })
    }
}

/// Format every constrained template parameter of a declaration in order.
pub fn xar_cpp_tparam_entries(tvars: Val, bounds: Val, stbl: Val, kw: Val, with_defaults: Val, multi: Val, acc: XarStrlist) -> XarStrlist {
    if tvars.is_none() {
        reverse(acc)
    } else {
        xar_cpp_tparam_entries(tail(tvars), (if bounds.is_none() { None } else { tail(bounds) }), stbl, kw, with_defaults, multi, cons(
            xar_cpp_tparam_entry(head(tvars), (if bounds.is_none() { None } else { head(bounds) }), stbl, kw, with_defaults, multi),
            acc
        ))
    }
}

/// Format C++20 template argument list `<A, B>` when type params are non-empty.
pub fn xar_cpp_fmt_tparams_use(tvars: Val) -> Val {
    if tvars.is_none() {
        ""
    } else {
        concat("<", string_join(tvars, ", "), ">")
    }
}

/// Follow prescanned C++20 `type` alias expansions up to 8 hops so `OptScore`/`StrList`/`ScoreCard` resolve to `std::optional`/`std::vector`/`std::tuple`.
pub fn xar_cpp_resolve_alias_loop(ty: Val, cm: Val, aliases: Val, depth: Val) -> Val {
    if ((!stringp(ty)) || aliases.is_none() || (depth <= 0)) {
        ty
    } else {
        let q = (if cm.is_none() { None } else { aliases.get(concat(cm, "::", ty)) });
        let hit = (if stringp(q) { q } else { aliases.get(ty) });
        if (stringp(hit) && (!(hit == ty))) {
            xar_cpp_resolve_alias_loop(hit, cm, aliases, al_wrap((depth - 1)))
        } else {
            ty
        }
    }
}

/// Resolve a rendered C++20 type string through any prescanned `type` aliases in scope.
pub fn xar_cpp_resolve_alias(ty: Val, env: Val, stbl: Val) -> Val {
    if ((!stringp(ty)) || stbl.is_none()) {
        ty
    } else {
        let aliases = stbl.get("__cpp_aliases");
        let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
        if aliases.is_none() {
            ty
        } else {
            xar_cpp_resolve_alias_loop(ty, cm, aliases, 8)
        }
    }
}

/// Split top-level comma-separated template arguments inside `<...>` respecting nested angle brackets.
pub fn xar_cpp_split_targs_loop(s: Val, i: Val, n: Val, start: Val, depth: Val, acc: Val) -> Val {
    if (i >= n) {
        let part = xar_cpp_trim_spaces((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        reverse((if (part.len() > 0) { cons(part, acc) } else { acc }))
    } else {
        let c = al_at(s, i);
        if (c == 60) {
            xar_cpp_split_targs_loop(s, al_wrap((i + 1)), n, start, al_wrap((depth + 1)), acc)
        } else if (c == 62) {
            xar_cpp_split_targs_loop(s, al_wrap((i + 1)), n, start, (if (depth > 0) { al_wrap((depth - 1)) } else { 0 }), acc)
        } else if ((c == 44) && (depth == 0)) {
            let part = xar_cpp_trim_spaces((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            xar_cpp_split_targs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), 0, cons(part, acc))
        } else {
            xar_cpp_split_targs_loop(s, al_wrap((i + 1)), n, start, depth, acc)
        }
    }
}

/// Strip leading and trailing ASCII spaces from a template argument slice.
pub fn xar_cpp_trim_spaces_l(s: Val, i: Val, n: Val) -> Val {
    if ((i < n) && (al_at(s, i) == 32)) {
        xar_cpp_trim_spaces_l(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Strip trailing ASCII spaces from a template argument slice.
pub fn xar_cpp_trim_spaces_r(s: Val, i: Val, lo: Val) -> Val {
    if ((i > lo) && (al_at(s, al_wrap((i - 1))) == 32)) {
        xar_cpp_trim_spaces_r(s, al_wrap((i - 1)), lo)
    } else {
        i
    }
}

/// Trim ASCII spaces around a C++20 type argument string.
pub fn xar_cpp_trim_spaces(s: Val) -> Val {
    let n = s.len();
    let lo = xar_cpp_trim_spaces_l(s, 0, n);
    let hi = xar_cpp_trim_spaces_r(s, n, lo);
    if ((lo == 0) && (hi == n)) {
        s
    } else {
        (&s[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Extract the list of top-level template argument strings from `"<T1, T2>"`.
pub fn xar_cpp_split_targs(targs_str: Val) -> Val {
    let n = targs_str.len();
    if ((n >= 2) && (al_at(targs_str, 0) == 60) && (al_at(targs_str, al_wrap((n - 1))) == 62)) {
        xar_cpp_split_targs_loop(targs_str, 1, al_wrap((n - 1)), 1, 0, None)
    } else {
        None
    }
}

/// Extract element type strings from a `std::tuple<T1, T2, ...>` string, or `nil` if not a tuple.
pub fn xar_cpp_tuple_elem_tys(ty_res: Val) -> Val {
    if (stringp(ty_res) && (ty_res.len() > 12) && al_truthy(string_eq_at(ty_res, 0, "std::tuple<"))) {
        xar_cpp_split_targs((&ty_res[10..ty_res.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        None
    }
}

/// Return true when `stbl` indicates we are currently emitting inside a function or lambda body (so local captures are legal).
pub fn xar_cpp_in_fn_p(stbl: Val) -> Val {
    ((!stbl.is_none()) && (!stbl.get("__cpp_in_fn").is_none()))
}

/// Return `"[&]"` inside a function/lambda body and `"[]"` at namespace scope (C++20 forbids capture-defaults on non-local lambdas).
pub fn xar_cpp_cap_ref(stbl: Val) -> Val {
    if al_truthy(xar_cpp_in_fn_p(stbl)) {
        "[&]"
    } else {
        "[]"
    }
}

/// Return `"[=]"` inside a function/lambda body and `"[]"` at namespace scope for escaping closures and futures.
pub fn xar_cpp_cap_val(stbl: Val) -> Val {
    if al_truthy(xar_cpp_in_fn_p(stbl)) {
        "[=]"
    } else {
        "[]"
    }
}

/// Return `stbl` marked with `__cpp_in_fn = t` for rendering inside a function or lambda body.
pub fn xar_cpp_stbl_in_fn(stbl: Val) -> Val {
    map_put((if stbl.is_none() { HashMap::new() } else { stbl }), "__cpp_in_fn", true)
}

/// Test whether raw symbol string `s` is a self-evaluating Alien keyword symbol (`:code`, `:ok`, etc.).
pub fn xar_cpp_keyword_sym_p(s: Val) -> Val {
    (stringp(s) && ((s.len() >= 2) && (al_at(s, 0) == 58)))
}

/// Render an integer literal for C++20 as exact `int64_t{...}` (never 32-bit `int`), wrapping values outside 64-bit range in `al_big_int("...")`.
pub fn xar_cpp_int_lit(q: Val) -> Val {
    if ((q > 9223372036854775807) || (q < -9223372036854775808)) {
        concat("al_big_int(\"", q.to_string(), "\")")
    } else if (q == -9223372036854775808) {
        "int64_t{-9223372036854775807LL-1}"
    } else if ((q > 2147483647) || (q < -2147483648)) {
        concat("int64_t{", q.to_string(), "LL}")
    } else {
        concat("int64_t{", q.to_string(), "}")
    }
}

/// Render an f64 literal for C++20, mapping NaN and +/-Inf to `al_nan()` and `al_inf(...)`.
pub fn xar_cpp_f64_lit(x: Val) -> Val {
    let t0 = x.to_string();
    if (!(x == x)) {
        "al_nan()"
    } else if (t0 == "inf") {
        "al_inf(1.0)"
    } else if (t0 == "-inf") {
        "al_inf(-1.0)"
    } else {
        t0
    }
}

/// Fold reversed element expressions into nested `al_cons(...)` calls to preserve dotted list tails in C++20.
pub fn xar_cpp_fold_cons(ritems: Val, tail_str: Val) -> Val {
    if ritems.is_none() {
        tail_str
    } else {
        xar_cpp_fold_cons(tail(ritems), concat("al_cons(", head(ritems), ", ", tail_str, ")"))
    }
}

/// Render a quoted list as a readable C++20 `sexp(...)` AST builder expression, or `al_cons` for dotted tails.
pub fn xar_cpp_render_quote_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xar_fmt_delim("sexp(", ")", reverse(acc), "  ", None, 88)
    } else if (pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit"))))) {
        xar_cpp_render_quote_list(tail(xs), cons(xar_cpp_render_quote(head(xs)), acc))
    } else {
        xar_cpp_fold_cons(acc, xar_cpp_render_quote(xs))
    }
}

/// Render quoted Alien data into clean C++20 literals (`nullptr`, `true`, `al_sym`, `sexp(...)`, or `al_cons`).
pub fn xar_cpp_render_quote(q: Val) -> Val {
    if q.is_none() {
        "nullptr"
    } else if al_eq(q, true) {
        "true"
    } else if numberp(q) {
        xar_cpp_int_lit(q)
    } else if f64p(q) {
        xar_cpp_f64_lit(q)
    } else if stringp(q) {
        xar_cpp_escape_str(q)
    } else if symbolp(q) {
        concat("al_sym(", xar_cpp_escape_str(q.to_string()), ")")
    } else if vecp(q) {
        xar_cpp_render_quote_list(xar_vec_to_list(q), None)
    } else if pairp(q) {
        if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            xar_cpp_render_quote_list(tail(q), None)
        } else {
            xar_cpp_render_quote_list(q, None)
        }
    } else {
        xar_cpp_escape_str(format_sexp(q))
    }
}

/// Render a quasiquoted list via `sexp(...)` or `al_cons` chains while threading quasiquote nesting depth.
pub fn xar_cpp_render_qq_list(xs: Val, env: Val, stbl: Val, depth: Val, acc: Val) -> Val {
    if xs.is_none() {
        xar_fmt_delim("sexp(", ")", reverse(acc), "  ", None, 88)
    } else if pairp(xs) {
        xar_cpp_render_qq_list(tail(xs), env, stbl, depth, cons(xar_cpp_render_qq(head(xs), env, stbl, depth), acc))
    } else {
        xar_cpp_fold_cons(acc, xar_cpp_render_qq(xs, env, stbl, depth))
    }
}

/// Render a quasiquoted template into C++20 expressions while tracking nesting depth.
pub fn xar_cpp_render_qq(q: Val, env: Val, stbl: Val, depth: Val) -> Val {
    if q.is_none() {
        "nullptr"
    } else if al_eq(q, true) {
        "true"
    } else if numberp(q) {
        xar_cpp_int_lit(q)
    } else if f64p(q) {
        xar_cpp_f64_lit(q)
    } else if stringp(q) {
        xar_cpp_escape_str(q)
    } else if symbolp(q) {
        concat("al_sym(", xar_cpp_escape_str(q.to_string()), ")")
    } else if vecp(q) {
        xar_cpp_render_qq_list(xar_vec_to_list(q), env, stbl, depth, None)
    } else if pairp(q) {
        if (symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q))) {
            if (depth == 1) {
                concat("al_unquote(", xar_cpp_render_expr(head(tail(q)), env, stbl), ")")
            } else {
                concat("sexp(al_sym(\"unquote\"), ", xar_cpp_render_qq(head(tail(q)), env, stbl, al_wrap((depth - 1))), ")")
            }
        } else if (symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q))) {
            if (depth == 1) {
                concat("al_unquote_splice(", xar_cpp_render_expr(head(tail(q)), env, stbl), ")")
            } else {
                concat("sexp(al_sym(\"unquote-splicing\"), ", xar_cpp_render_qq(head(tail(q)), env, stbl, al_wrap((depth - 1))), ")")
            }
        } else if (symbolp(head(q)) && al_eq(head(q), sym("quasiquote")) && pairp(tail(q))) {
            concat("sexp(al_sym(\"quasiquote\"), ", xar_cpp_render_qq(head(tail(q)), env, stbl, al_wrap((depth + 1))), ")")
        } else if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            xar_cpp_render_qq_list(tail(q), env, stbl, depth, None)
        } else {
            xar_cpp_render_qq_list(q, env, stbl, depth, None)
        }
    } else {
        xar_cpp_escape_str(format_sexp(q))
    }
}

/// Parenthesize a C++20 subexpression when needed so unary operators, member access, or calls bind safely.
pub fn xar_cpp_wrap_recv(s: Val) -> Val {
    let n = s.len();
    if (n == 0) {
        "nullptr"
    } else {
        let c0 = al_at(s, 0);
        let c1 = al_at(s, -1);
        if ((c0 == 45) ||
            (c0 == 33) ||
            (c0 == 126) ||
            (al_truthy(xar_str_contains_p(s, " ")) &&
                (!((c0 == 40) && (c1 == 41))) &&
                (!((c0 == 91) && (c1 == 93))))) {
            concat("(", s, ")")
        } else {
            s
        }
    }
}

/// Check whether an expression statically yields C++20 `bool` (including `string-eq-at`, `mapp`, `futurep`, and prescanned `-> bool` calls).
pub fn xar_cpp_static_bool_p(expr: Val, env: Val, stbl: Val) -> Val {
    if al_truthy(xar_static_bool_p(expr, env)) {
        (!(pairp(expr) && symbolp(head(expr)) && (head(expr).to_string() == "or") && tail(expr).is_none()))
    } else if (!(pairp(expr) && symbolp(head(expr)))) {
        None
    } else {
        let hn = head(expr).to_string();
        let local = (!xar_env_rmap(env).get(hn).is_none());
        if ((!al_truthy(local)) &&
            ((hn == "string-eq-at") ||
                (hn == "mapp") ||
                (hn == "listp") ||
                (hn == "futurep") ||
                (hn == "pidp") ||
                (hn == "fnp") ||
                (hn == "!=") ||
                (hn == "fx!=") ||
                (hn == "f64!=") ||
                (hn == "/="))) {
            true
        } else if ((!stbl.is_none()) && (!stbl.get("__cpp_fn_bool").is_none())) {
            let bfns = stbl.get("__cpp_fn_bool");
            let cm = xar_env_curmod(env);
            let low = string_downcase(hn);
            (((!cm.is_none()) && bfns.contains_key(concat(cm, "/", low))) || bfns.contains_key(low))
        } else {
            None
        }
    }
}

/// Check whether every expression in a list statically yields C++20 `bool`.
pub fn xar_cpp_all_static_bool_p(xs: Val, env: Val, stbl: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if al_truthy(xar_cpp_static_bool_p(head(xs), env, stbl)) {
        xar_cpp_all_static_bool_p(tail(xs), env, stbl)
    } else {
        None
    }
}

/// Return true iff an Alien type expression resolves through aliases and optional `?` to a `list` type.
pub fn xar_cpp_alien_ty_is_list_p(ty: Val, env: Val, stbl: Val) -> Val {
    let t1 = xar_canon_or_nil_ty(xar_expand_ty_alias(ty, env, stbl, 8));
    if symbolp(t1) {
        let (_b, nm) = xar_strip_bang(string_downcase(t1.to_string()));
        (nm == "list")
    } else if (pairp(t1) && symbolp(head(t1))) {
        let (_b, hn) = xar_strip_bang(string_downcase(head(t1).to_string()));
        if (hn == "list") {
            true
        } else if ((hn == "?") && pairp(tail(t1))) {
            xar_cpp_alien_ty_is_list_p(head(tail(t1)), env, stbl)
        } else {
            None
        }
    } else {
        None
    }
}

/// Return true iff an Alien expression statically yields a `list`-typed value (distinct from `vec`/`pvec`).
pub fn xar_cpp_expr_is_list_p(expr: Val, env: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else if expr.is_none() {
        None
    } else if symbolp(expr) {
        let nm = xar_cpp_env_lookup(expr.to_string(), env, stbl);
        (!(stbl.get(concat("__cpp_is_list_", nm))).is_none())
    } else if (pairp(expr) && symbolp(head(expr))) {
        let hn = head(expr).to_string();
        let args = tail(expr);
        let n = xar_proper_list_len(args);
        let local = (!xar_env_rmap(env).get(hn).is_none());
        if ((!al_truthy(local)) && (hn == "list")) {
            true
        } else if ((!al_truthy(local)) && ((hn == "map-keys") || (hn == "map-vals")) && (n == 1)) {
            true
        } else if ((!al_truthy(local)) &&
            ((hn == "cdr") || (hn == "cddr") || (hn == "cdar") || (hn == "reverse")) &&
            (n == 1)) {
            xar_cpp_expr_is_list_p(head(args), env, stbl)
        } else if ((!al_truthy(local)) && (hn == "cons") && (n == 2)) {
            xar_cpp_expr_is_list_p(head(tail(args)), env, stbl)
        } else if ((!al_truthy(local)) && (hn == "append") && (n >= 2)) {
            xar_cpp_expr_is_list_p(head(args), env, stbl)
        } else if ((!al_truthy(local)) && (hn == "if") && (n >= 2)) {
            let th = head(tail(args));
            let el = (if (n >= 3) { head(tail(tail(args))) } else { None });
            al_or(
                if al_truthy(xar_cpp_expr_is_list_p(th, env, stbl)) {
                    (if el.is_none() { true } else { xar_cpp_expr_is_list_p(el, env, stbl) })
                } else {
                    None
                },
                || (if th.is_none() { xar_cpp_expr_is_list_p(el, env, stbl) } else { None })
            )
        } else {
            let lfns = stbl.get("__cpp_fn_list");
            if lfns.is_none() {
                None
            } else {
                let cm = xar_env_curmod(env);
                let low = string_downcase(hn);
                (((!cm.is_none()) && lfns.contains_key(concat(cm, "/", low))) || lfns.contains_key(low))
            }
        }
    } else {
        None
    }
}

/// Render each operand of a boolean `and`/`or` condition into C++20 boolean expressions.
pub fn xar_cpp_render_cond_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xar_cpp_render_cond_list(tail(xs), env, stbl, cons(xar_cpp_render_cond(head(xs), env, stbl), acc))
    }
}

/// Render an expression in C++20 boolean context using native `!`/`&&`/`||` and `al_truthy(...)` when non-boolean.
pub fn xar_cpp_render_cond(expr: Val, env: Val, stbl: Val) -> Val {
    let hn = (if (pairp(expr) && symbolp(head(expr))) { head(expr).to_string() } else { "" });
    let local = (!xar_env_rmap(env).get(hn).is_none());
    let args = (if pairp(expr) { tail(expr) } else { None });
    let n = xar_proper_list_len(args);
    if expr.is_none() {
        "false"
    } else if ((!al_truthy(local)) && (hn == "not") && (n == 1)) {
        concat("(!", xar_cpp_wrap_recv(xar_cpp_render_cond(head(args), env, stbl)), ")")
    } else if ((!al_truthy(local)) && (hn == "and") && (n == 0)) {
        "true"
    } else if ((!al_truthy(local)) && (hn == "or") && (n == 0)) {
        "false"
    } else if ((!al_truthy(local)) && al_truthy(xar_str_eq2(hn, "and", "or")) && (n == 1)) {
        xar_cpp_render_cond(head(args), env, stbl)
    } else if ((!al_truthy(local)) && al_truthy(xar_str_eq2(hn, "and", "or")) && (n >= 2)) {
        xar_fmt_bin_chain(
            xar_cpp_render_cond_list(args, env, stbl, None),
            (if (hn == "and") { "&&" } else { "||" }),
            "  ",
            92
        )
    } else {
        let s = xar_cpp_render_expr(expr, env, stbl);
        if (al_truthy(xar_cpp_static_bool_p(expr, env, stbl)) ||
            (symbolp(expr) && (!stbl.is_none()) && (stbl.get(concat("__cpp_ltype_", s)) == "bool"))) {
            s
        } else if al_truthy(xar_cpp_expr_is_list_p(expr, env, stbl)) {
            concat("(!al_list_empty(", s, "))")
        } else {
            concat("al_truthy(", s, ")")
        }
    }
}

/// Render value-producing `and`/`or` in C++20, using native `&&`/`||` when statically boolean and lazy `al_and`/`al_or` otherwise.
pub fn xar_cpp_render_andor(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let n = xar_proper_list_len(args);
    if (n == 0) {
        if (hn == "and") {
            "true"
        } else {
            "nullptr"
        }
    } else if (n == 1) {
        xar_cpp_render_expr(head(args), env, stbl)
    } else if al_truthy(xar_cpp_all_static_bool_p(args, env, stbl)) {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        xar_fmt_bin_chain(vals, (if (hn == "and") { "&&" } else { "||" }), "  ", 92)
    } else {
        let cap = xar_cpp_cap_ref(stbl);
        let stbl_in = xar_cpp_stbl_in_fn(stbl);
        let first_s = xar_cpp_render_expr(head(args), env, stbl);
        let rest_s = xar_cpp_render_andor(hn, tail(args), env, stbl_in);
        let fn_ = (if (hn == "and") { "al_and" } else { "al_or" });
        let inline = concat(fn_, "(", first_s, ", ", cap, "() -> AlVal { return ", rest_s, "; })");
        if ((inline.len() <= 92) && (string_find(inline, "\n", 0) < 0)) {
            inline
        } else {
            concat(fn_, "(\n  ", xar_indent_cont(first_s, "  "), ",\n  ", cap, "() -> AlVal {\n    return ", xar_indent_cont(rest_s, "    "), ";\n  }\n)")
        }
    }
}

/// Map Alien arithmetic, bitwise, and comparison primitives to their corresponding C++20 infix operator tokens.
pub fn xar_cpp_infix_op(hn: Val) -> Val {
    if ((hn == "+") || (hn == "fx+") || (hn == "f64+")) {
        "+"
    } else if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
        "-"
    } else if ((hn == "*") || (hn == "fx*") || (hn == "f64*")) {
        "*"
    } else if ((hn == "/") || (hn == "fx/") || (hn == "f64/")) {
        "/"
    } else if ((hn == "mod") || (hn == "fxmod") || (hn == "rem") || (hn == "%")) {
        "%"
    } else if ((hn == "fxand") || (hn == "bit-and")) {
        "&"
    } else if ((hn == "fxor") || (hn == "bit-or")) {
        "|"
    } else if ((hn == "fxxor") || (hn == "bit-xor")) {
        "^"
    } else if ((hn == "fxshl") || (hn == "shl") || (hn == "bit-shl")) {
        "<<"
    } else if ((hn == "fxshr") || (hn == "shr") || (hn == "bit-shr")) {
        ">>"
    } else if ((hn == "<") || (hn == "fx<") || (hn == "f64<")) {
        "<"
    } else if ((hn == "<=") || (hn == "fx<=") || (hn == "f64<=")) {
        "<="
    } else if ((hn == ">") || (hn == "fx>") || (hn == "f64>")) {
        ">"
    } else if ((hn == ">=") || (hn == "fx>=") || (hn == "f64>=")) {
        ">="
    } else if ((hn == "=") || (hn == "fx=") || (hn == "f64=")) {
        "=="
    } else if ((hn == "!=") || (hn == "fx!=") || (hn == "f64!=") || (hn == "/=")) {
        "!="
    } else {
        None
    }
}

/// Check whether a C++20 infix operator is a comparison requiring chained `&&` expansion for 3+ operands.
pub fn xar_cpp_cmp_op_p(op: Val) -> Val {
    (
        (op == "<") ||
        ((op == "<=") || ((op == ">") || ((op == ">=") || ((op == "==") || (op == "!=")))))
    )
}

/// Check whether every AST argument in a list is a side-effect-free atom (literal or symbol).
pub fn xar_cpp_all_atoms_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if al_truthy({
        let a = head(xs);
        (a.is_none() || (al_eq(a, true) || (numberp(a) || (f64p(a) || (stringp(a) || symbolp(a))))))
    }) {
        xar_cpp_all_atoms_p(tail(xs))
    } else {
        None
    }
}

/// Expand variadic Alien comparisons into pairwise C++20 `&&` conjunctions.
pub fn xar_cpp_render_cmp_chain(op: Val, vals: Val, acc: Val) -> Val {
    if (vals.is_none() || tail(vals).is_none()) {
        concat("(", string_join(reverse(acc), " && "), ")")
    } else {
        xar_cpp_render_cmp_chain(op, tail(vals), cons(concat("(", head(vals), " ", op, " ", head(tail(vals)), ")"), acc))
    }
}

/// Bind each operand of a 3+ arg comparison once into `xar_cN` temporaries so non-trivial operands are never evaluated twice.
pub fn xar_cpp_cmp_bind_loop(vals: Val, idx: Val, env: Val, acc_decls: Val, acc_nms: Val) -> Val {
    if vals.is_none() {
        (bytes_concat(reverse(acc_decls)), reverse(acc_nms))
    } else {
        let (nm, env2) = xar_cpp_env_alloc(string_to_symbol(concat("xar_c", idx.to_string())), env);
        xar_cpp_cmp_bind_loop(tail(vals), al_wrap((idx + 1)), env2, cons(concat("const auto ", nm, " = ", head(vals), "; "), acc_decls), cons(nm, acc_nms))
    }
}

/// Render a 3+ operand comparison, evaluating non-trivial operands once inside a single-eval IIFE.
pub fn xar_cpp_render_cmp_chain_safe(op: Val, args: Val, vals: Val, env: Val, stbl: Val) -> Val {
    if al_truthy(xar_cpp_all_atoms_p(args)) {
        xar_cpp_render_cmp_chain(op, vals, None)
    } else {
        let (decls, nms) = xar_cpp_cmp_bind_loop(vals, 0, env, None, None);
        concat(xar_cpp_cap_ref(stbl), "() -> bool { ", decls, "return ", xar_cpp_render_cmp_chain(op, nms, None), "; }()")
    }
}

/// Render an Alien infix call in C++20 with UB-free floored `al_div`/`al_mod`, masked `al_shl`/`al_shr`, unsigned-wrapping `fx*`, and single-eval comparisons.
pub fn xar_cpp_render_infix(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let op = xar_cpp_infix_op(hn);
    let n = xar_proper_list_len(args);
    if (n == 0) {
        if ((hn == "+") || (hn == "fx+")) {
            "int64_t{0}"
        } else if (hn == "f64+") {
            "0.0"
        } else if ((hn == "*") || (hn == "fx*")) {
            "int64_t{1}"
        } else if (hn == "f64*") {
            "1.0"
        } else {
            concat(xar_cpp_sanitize_ident(hn, xar_env_kw(env)), "()")
        }
    } else if (n == 1) {
        let a0 = xar_cpp_render_expr(head(args), env, stbl);
        if (hn == "f64-") {
            concat("(-", xar_cpp_wrap_recv(a0), ")")
        } else if (hn == "fx-") {
            concat("al_fx_neg(", a0, ")")
        } else if (hn == "-") {
            concat("al_neg(", a0, ")")
        } else if ((hn == "+") ||
            (hn == "fx+") ||
            (hn == "f64+") ||
            (hn == "*") ||
            (hn == "fx*") ||
            (hn == "f64*")) {
            a0
        } else {
            concat(xar_cpp_sanitize_ident(hn, xar_env_kw(env)), "(", a0, ")")
        }
    } else if (hn == "/") {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        xar_render_helper_fold("al_div", tail(vals), head(vals))
    } else if (hn == "fx/") {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        xar_render_helper_fold("al_fx_div", tail(vals), head(vals))
    } else if ((hn == "mod") || (hn == "fxmod") || (hn == "%")) {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        xar_render_helper_fold("al_mod", tail(vals), head(vals))
    } else if ((hn == "fxshl") || (hn == "shl") || (hn == "bit-shl")) {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        xar_render_helper_fold("al_shl", tail(vals), head(vals))
    } else if ((hn == "fxshr") || (hn == "shr") || (hn == "bit-shr")) {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        xar_render_helper_fold("al_shr", tail(vals), head(vals))
    } else if (hn == "fx+") {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        xar_render_helper_fold("al_fx_add", tail(vals), head(vals))
    } else if (hn == "fx-") {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        xar_render_helper_fold("al_fx_sub", tail(vals), head(vals))
    } else if (hn == "fx*") {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        xar_render_helper_fold("al_fx_mul", tail(vals), head(vals))
    } else if (al_truthy(xar_cpp_cmp_op_p(op)) && (n >= 3)) {
        xar_cpp_render_cmp_chain_safe(op, args, xar_cpp_render_expr_list(args, env, stbl, None), env, stbl)
    } else {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        concat("(", string_join(vals, concat(" ", op, " ")), ")")
    }
}

/// Render a list of argument expressions into C++20 expression strings, tolerating improper tails.
pub fn xar_cpp_render_expr_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xar_cpp_render_expr_list(tail(xs), env, stbl, cons(xar_cpp_render_expr(head(xs), env, stbl), acc))
    } else {
        reverse(cons(xar_cpp_render_expr(xs, env, stbl), acc))
    }
}

/// Pair alternating key/value C++20 expressions into `{k, v}` entries for a map initializer list.
pub fn xar_cpp_render_map_pairs(vals: XarStrlist, acc: XarStrlist) -> XarStrlist {
    if vals.is_none() {
        reverse(acc)
    } else {
        let k = head(vals);
        let v = al_list_head_or(tail(vals), "nullptr");
        let rem = (if pairp(tail(vals)) { tail(tail(vals)) } else { None });
        xar_cpp_render_map_pairs(rem, cons(concat("{", k, ", ", v, "}"), acc))
    }
}

/// Render `(map k1 v1 ...)` as a C++20 `AlMap{{k1, v1}, ...}` initializer expression.
pub fn xar_cpp_render_map_expr(args: Val, env: Val, stbl: Val) -> Val {
    if args.is_none() {
        "AlMap{}"
    } else {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        let pairs = xar_cpp_render_map_pairs(vals, None);
        xar_fmt_delim("AlMap{", "}", pairs, "  ", true, 88)
    }
}

/// Resolve a C++20 ADT variant struct name, applying any `<Name>Variant` rename for colliding multi-variant ADTs.
pub fn xar_cpp_adt_vname(hn: Val, env: Val, stbl: Val, kw: Val) -> Val {
    let (ak, _bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
    let ren = if ((!ak.is_none()) && (!stbl.is_none())) {
        stbl.get(concat("__cpp_vrename_", ak))
    } else {
        None
    };
    if stringp(ren) {
        ren
    } else {
        xar_cpp_lookup_pascal(hn, env, stbl, kw)
    }
}

/// Extract the `<T1, T2>` template argument suffix from an instantiated C++20 type string matching `adt-name<...>`.
pub fn xar_cpp_extract_targs(ty_str: Val, adt_name: Val) -> Val {
    if (stringp(ty_str) &&
        stringp(adt_name) &&
        (ty_str.len() > adt_name.len()) &&
        al_truthy(string_eq_at(ty_str, 0, concat(adt_name, "<")))) {
        (&ty_str[adt_name.len()..ty_str.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        ""
    }
}

/// Return the unqualified trailing identifier after the last `::` in a C++20 qualified name.
pub fn xar_cpp_short_type_name(s: Val) -> Val {
    if (!stringp(s)) {
        ""
    } else {
        let pos = xar_cpp_last_colons(s, 0, s.len(), -1);
        if (pos < 0) {
            s
        } else {
            (&s[al_wrap((pos + 2))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Find the last `::` offset in string `s`, or -1 if absent.
pub fn xar_cpp_last_colons(s: Val, i: Val, n: Val, last: Val) -> Val {
    if (al_wrap((i + 1)) >= n) {
        last
    } else if ((al_at(s, i) == 58) && (al_at(s, al_wrap((i + 1))) == 58)) {
        xar_cpp_last_colons(s, al_wrap((i + 2)), n, i)
    } else {
        xar_cpp_last_colons(s, al_wrap((i + 1)), n, last)
    }
}

/// Test whether C++20 type string `lt` matches `tname` (qualified or unqualified, optionally instantiated with `<...>`).
pub fn xar_cpp_type_matches_p(lt: Val, tname: Val) -> Val {
    if (!(stringp(lt) && stringp(tname))) {
        None
    } else {
        let short = xar_cpp_short_type_name(tname);
        if (lt == tname) {
            true
        } else {
            al_or(
                (if (lt.len() > tname.len()) { string_eq_at(lt, 0, concat(tname, "<")) } else { None }),
                || if (lt == short) {
                    true
                } else {
                    (if (lt.len() > short.len()) { string_eq_at(lt, 0, concat(short, "<")) } else { None })
                }
            )
        }
    }
}

/// Extract `<T1, ...>` from `lt` against either qualified `tname` or its unqualified short name.
pub fn xar_cpp_extract_targs_any(lt: Val, tname: Val) -> Val {
    let t1 = xar_cpp_extract_targs(lt, tname);
    if (t1.len() > 0) {
        t1
    } else {
        xar_cpp_extract_targs(lt, xar_cpp_short_type_name(tname))
    }
}

/// Build a default `<AlVal, ...>` template argument list of arity `n` for uninstantiated zero-field generic variants.
pub fn xar_cpp_default_targs_loop(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        concat("<", string_join(acc, ", "), ">")
    } else {
        xar_cpp_default_targs_loop(al_wrap((n - 1)), cons("AlVal", acc))
    }
}

/// Map generic ADT type parameter names (`tps`) to concrete C++20 type argument strings (`targs`).
pub fn xar_cpp_zip_tmap(tps: Val, targs: Val, acc: Val) -> Val {
    if (tps.is_none() || targs.is_none()) {
        acc
    } else {
        xar_cpp_zip_tmap(tail(tps), tail(targs), map_put(acc, head(tps), head(targs)))
    }
}

/// Render ADT constructor field expressions while propagating substituted concrete field types into nested constructors and `if`s, preventing move-ctor hijacking on 1-field self-nested variants.
pub fn xar_cpp_render_adt_fields(ctor_hn: Val, is_unary: Val, args: Val, ftys: Val, tmap: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else if pairp(args) {
        let a = head(args);
        let ft = (if pairp(ftys) { head(ftys) } else { None });
        let rem_ft = (if pairp(ftys) { tail(ftys) } else { None });
        let exp_f = (if ft.is_none() { None } else { (if (symbolp(ft) && (!tmap.is_none()) && tmap.contains_key(string_downcase(ft.to_string()))) { tmap.get(string_downcase(ft.to_string())) } else { (if (!tmap.is_none()) { xar_cpp_render_type_tp(ft, xar_env_kw(env), env, stbl, tmap) } else { xar_cpp_render_type(ft, xar_env_kw(env), env, stbl) }) }) });
        let s0 = if (stringp(exp_f) && (exp_f.len() > 0)) {
            xar_cpp_render_typed_expr(a, exp_f, env, stbl)
        } else {
            xar_cpp_render_expr(a, env, stbl)
        };
        let s = if (al_truthy(is_unary) &&
                stringp(exp_f) &&
                (exp_f.len() > 0) &&
                pairp(a) &&
                symbolp(head(a)) &&
                (head(a).to_string() == ctor_hn)) {
            concat(exp_f, "(", s0, ")")
        } else {
            s0
        };
        xar_cpp_render_adt_fields(ctor_hn, None, tail(args), rem_ft, tmap, env, stbl, cons(s, acc))
    } else {
        reverse(cons(xar_cpp_render_expr(args, env, stbl), acc))
    }
}

/// Render an ADT variant constructor call as a C++20 aggregate brace initialization `Variant<T>{args...}`.
pub fn xar_cpp_render_adt_lit_ty(hn: Val, args: Val, env: Val, stbl: Val, exp_ty: Val) -> Val {
    let (ak, _bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
    let kw = xar_env_kw(env);
    let vname0 = xar_cpp_adt_vname(hn, env, stbl, kw);
    let adt_tname = if ((!ak.is_none()) && (!stbl.is_none())) {
        stbl.get(concat("__cpp_vgeneric_", ak))
    } else {
        None
    };
    let tarity = if ((!ak.is_none()) && (!stbl.is_none())) {
        stbl.get(concat("__cpp_vtarity_", ak))
    } else {
        None
    };
    let targs0 = if (!adt_tname.is_none()) {
        xar_cpp_extract_targs_any(exp_ty, adt_tname)
    } else {
        xar_cpp_extract_targs_any(exp_ty, vname0)
    };
    let vinfo = if ((!ak.is_none()) && (!stbl.is_none())) {
        stbl.get(concat("__cpp_vinfo_", ak))
    } else {
        None
    };
    let tmap = if ((!vinfo.is_none()) && (targs0.len() > 0)) {
        xar_cpp_zip_tmap(head(vinfo), xar_cpp_split_targs(targs0), HashMap::new())
    } else {
        None
    };
    let ftys = (if vinfo.is_none() { None } else { tail(vinfo) });
    let is_u = (pairp(args) && tail(args).is_none());
    let vals = if ((!ftys.is_none()) && (!args.is_none())) {
        xar_cpp_render_adt_fields(hn, is_u, args, ftys, tmap, env, stbl, None)
    } else {
        xar_cpp_render_expr_list(args, env, stbl, None)
    };
    let targs = if ((targs0.len() == 0) && vals.is_none() && numberp(tarity) && (tarity > 0)) {
        xar_cpp_default_targs_loop(tarity, None)
    } else {
        targs0
    };
    let vname = concat(vname0, targs);
    if vals.is_none() {
        concat(vname, "{}")
    } else {
        concat(vname, "{", string_join(vals, ", "), "}")
    }
}

/// Render an ADT variant constructor call as a C++20 aggregate literal without an expected type.
pub fn xar_cpp_render_adt_lit(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    xar_cpp_render_adt_lit_ty(hn, args, env, stbl, None)
}

/// Overlay a callee module's declared names into `env`'s unqualified import map so cross-module parameter types qualify properly.
pub fn xar_cpp_env_for_callee_mod(env: Val, callee_mod: Val, stbl: Val) -> Val {
    if (callee_mod.is_none() || stbl.is_none() || (callee_mod == xar_env_curmod(env))) {
        env
    } else {
        let mdefs = stbl.get(concat("__mod_defs_", callee_mod));
        if mdefs.is_none() {
            env
        } else {
            let uq0 = {
                let m = xar_env_unqual(env);
                if m.is_none() {
                    HashMap::new()
                } else {
                    m
                }
            };
            let uq1 = xar_env_add_keys(uq0, callee_mod, map_keys(mdefs));
            xar_env_with_mod(env, xar_env_curmod(env), xar_env_aliases(env), uq1)
        }
    }
}

/// Test whether a type AST expression mentions any generic type parameter in `tpset` (so call sites never emit unbound callee type params).
pub fn xar_cpp_ty_mentions_tpset_p(ty: Val, tpset: Val) -> Val {
    if tpset.is_none() {
        None
    } else if symbolp(ty) {
        let (_b, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        tpset.contains_key(nm)
    } else if pairp(ty) {
        al_or(
            xar_cpp_ty_mentions_tpset_p(head(ty), tpset),
            || xar_cpp_ty_mentions_tpset_p(tail(ty), tpset)
        )
    } else {
        None
    }
}

/// Render function call arguments in C++20 while propagating expected parameter types into `nil`, tuples, lists, and generic ADT constructors.
pub fn xar_cpp_render_call_args(xs: Val, ptys: Val, callee_tpset: Val, env: Val, ty_env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        let a = head(xs);
        let et0 = (if pairp(ptys) { head(ptys) } else { None });
        let rem_pt = (if pairp(ptys) { tail(ptys) } else { None });
        let et_head = (if (pairp(et0) && symbolp(head(et0))) { string_downcase(head(et0).to_string()) } else { "" });
        let et_is_tup = (et_head == "tuple");
        let nil_generic = if a.is_none() {
            if (!et0.is_none()) {
                if al_truthy(xar_cpp_ty_mentions_tpset_p(et0, callee_tpset)) {
                    (if ((et_head == "list") || (et_head == "vec") || (et_head == "pvec") || (et_head == "map")) { "{}" } else { (if (et_head == "?") { "std::nullopt" } else { None }) })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        let et = if ((!et0.is_none()) &&
                (!al_truthy(et_is_tup)) &&
                al_truthy(xar_cpp_ty_mentions_tpset_p(et0, callee_tpset))) {
            None
        } else {
            et0
        };
        let et_str = (if et.is_none() { None } else { xar_cpp_render_type(et, xar_env_kw(env), ty_env, stbl) });
        let s = (if stringp(nil_generic) { nil_generic } else { (if (stringp(et_str) && (et_str.len() > 0)) { xar_cpp_render_typed_expr(a, et_str, env, stbl) } else { xar_cpp_render_expr(a, env, stbl) }) });
        xar_cpp_render_call_args(tail(xs), rem_pt, callee_tpset, env, ty_env, stbl, cons(s, acc))
    } else {
        reverse(cons(xar_cpp_render_expr(xs, env, stbl), acc))
    }
}

/// Check whether an expression produces a boxed `AlBox<T>` value (either a boxed struct accessor call or a local var with `AlBox<` type).
pub fn xar_cpp_expr_is_boxed_p(arg: Val, env: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else if symbolp(arg) {
        let s = xar_cpp_env_lookup(arg.to_string(), env, stbl);
        let lt = stbl.get(concat("__cpp_ltype_", s));
        if stringp(lt) {
            al_or(string_eq_at(lt, 0, "AlBox<"), || string_eq_at(lt, 0, "std::shared_ptr<"))
        } else {
            None
        }
    } else if (pairp(arg) && symbolp(head(arg)) && (xar_proper_list_len(tail(arg)) == 1)) {
        let bx = stbl.get("__cpp_acc_boxed");
        let hn = head(arg).to_string();
        if (bx.is_none() || (!xar_env_rmap(env).get(hn).is_none())) {
            None
        } else {
            let (tmod, mem) = xar_resolve_mod_sym(hn, None, env, stbl);
            let low = if (!tmod.is_none()) {
                concat(tmod, "/", string_downcase(mem))
            } else {
                {
                    let cm = xar_env_curmod(env);
                    let l0 = string_downcase(hn);
                    if ((!cm.is_none()) && bx.contains_key(concat(cm, "/", l0))) {
                        concat(cm, "/", l0)
                    } else {
                        l0
                    }
                }
            };
            bx.contains_key(low)
        }
    } else {
        None
    }
}

/// Try to resolve a 1-arg `(struct-field x)` call into idiomatic C++20 member access `x.field` (or `x->field` for `AlBox<T>`).
pub fn xar_cpp_try_struct_acc(hn: Val, arg: Val, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() || (!xar_env_rmap(env).get(hn).is_none())) {
        None
    } else {
        let accs = stbl.get("__cpp_accs");
        if accs.is_none() {
            None
        } else {
            let (tmod, mem) = xar_resolve_mod_sym(hn, None, env, stbl);
            let low = if (!tmod.is_none()) {
                concat(tmod, "/", string_downcase(mem))
            } else {
                {
                    let cm = xar_env_curmod(env);
                    let l0 = string_downcase(hn);
                    if ((!cm.is_none()) && accs.contains_key(concat(cm, "/", l0))) {
                        concat(cm, "/", l0)
                    } else {
                        l0
                    }
                }
            };
            let fld = accs.get(low);
            if stringp(fld) {
                let op = (if al_truthy(xar_cpp_expr_is_boxed_p(arg, env, stbl)) { "->" } else { "." });
                concat(xar_cpp_wrap_recv(xar_cpp_render_expr(arg, env, stbl)), op, fld)
            } else {
                None
            }
        }
    }
}

/// Try to resolve a 1-arg `(struct-p x)` or `(variant-p x)` predicate call into `al_is<Type>(x)` with proper namespace qualification.
pub fn xar_cpp_try_type_pred(hn: Val, arg: Val, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() || (!xar_env_rmap(env).get(hn).is_none())) {
        None
    } else {
        let preds = stbl.get("__cpp_preds");
        if preds.is_none() {
            None
        } else {
            let (tmod, mem) = xar_resolve_mod_sym(hn, None, env, stbl);
            let cm = xar_env_curmod(env);
            let low = if (!tmod.is_none()) {
                concat(tmod, "/", string_downcase(mem))
            } else {
                {
                    let l0 = string_downcase(hn);
                    if ((!cm.is_none()) && preds.contains_key(concat(cm, "/", l0))) {
                        concat(cm, "/", l0)
                    } else {
                        l0
                    }
                }
            };
            let entry = preds.get(low);
            if pairp(entry) {
                let pm = head(entry);
                let pshort = tail(entry);
                let tname = if (pm.is_none() || ((!cm.is_none()) && (cm == pm))) {
                    pshort
                } else {
                    concat(xar_cpp_fmt_mod_path(pm, xar_env_kw(env)), "::", pshort)
                };
                concat("al_is<", tname, ">(", xar_cpp_render_expr(arg, env, stbl), ")")
            } else {
                None
            }
        }
    }
}

/// Identify special form heads that local variables must not shadow as ordinary C++20 function calls.
pub fn xar_cpp_special_head_p(hn: Val) -> Val {
    al_or(
        xar_special_head_p(hn),
        || (
            (hn == "quasiquote") ||
            (
                (hn == "unquote") ||
                (
                    (hn == "unquote-splicing") ||
                    ((hn == "catch-return") || ((hn == "return-val") || (hn == "values")))
                )
            )
        )
    )
}

/// Detect statement-like compound forms so expression contexts wrap them in an immediately invoked C++20 lambda.
pub fn xar_cpp_compound_form_p(e: Val) -> Val {
    if pairp(e) {
        if symbolp(head(e)) {
            {
                let hn = head(e).to_string();
                (
                    (hn == "let") ||
                    (
                        (hn == "par-let") ||
                        (
                            (hn == "let*") ||
                            (
                                (hn == "mv-let") ||
                                (
                                    (hn == "bind") ||
                                    (
                                        (hn == "progn") ||
                                        (
                                            (hn == "with-arena") ||
                                            (
                                                (hn == "if") ||
                                                (
                                                    (hn == "cond") ||
                                                    (
                                                        (hn == "case") ||
                                                        (
                                                            (hn == "match") ||
                                                            (
                                                                (hn == "recv-match") ||
                                                                (
                                                                    (hn == "error") ||
                                                                    (
                                                                        (hn == "catch-return") ||
                                                                        ((hn == "return-val") || ((hn == "setq") || ((hn == "while") || (hn == "->>"))))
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
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Wrap a statement-oriented Alien form in an immediately invoked C++20 lambda returning `ret-ty` (`AlVal` or `std::tuple<AlVal, ...>`).
pub fn xar_cpp_render_iife_ret(expr: Val, ret_ty: Val, multi_ret: Val, env: Val, stbl: Val) -> Val {
    let cap = xar_cpp_cap_ref(stbl);
    let rmode = (if al_truthy(multi_ret) { "ret-typed" } else { "ret" });
    let stbl_any = map_put(xar_cpp_stbl_in_fn(stbl), "__cpp_cur_ret_ty", (if al_truthy(multi_ret) { ret_ty } else { None }));
    let bstr = xar_cpp_render_stmts(vec![expr], rmode, 1, env, stbl_any, multi_ret, None);
    concat(cap, "() -> ", ret_ty, " {\n", bstr, "}()")
}

/// Wrap a statement-oriented Alien form in an immediately invoked C++20 lambda (`[&]` locally, `[]` at namespace scope).
pub fn xar_cpp_render_iife(expr: Val, env: Val, stbl: Val) -> Val {
    xar_cpp_render_iife_ret(expr, "AlVal", None, env, stbl)
}

/// Check whether any `setq` inside `forms` mutates a symbol in `outer-rmap` that is not shadowed by `local-set`.
pub fn xar_cpp_mutates_outer_p(forms: Val, outer_rmap: Val, local_set: Val) -> Val {
    if (!pairp(forms)) {
        None
    } else if (symbolp(head(forms)) &&
        (al_eq(head(forms), sym("quote")) || al_eq(head(forms), sym("quasiquote")))) {
        None
    } else if (symbolp(head(forms)) &&
        al_eq(head(forms), sym("setq")) &&
        pairp(tail(forms)) &&
        symbolp(head(tail(forms)))) {
        let nm = head(tail(forms)).to_string();
        if (outer_rmap.contains_key(nm) && (!local_set.contains_key(nm))) {
            true
        } else {
            xar_cpp_mutates_outer_p(tail(tail(forms)), outer_rmap, local_set)
        }
    } else {
        al_or(
            xar_cpp_mutates_outer_p(head(forms), outer_rmap, local_set),
            || xar_cpp_mutates_outer_p(tail(forms), outer_rmap, local_set)
        )
    }
}

/// Extract raw parameter name strings into a set for checking whether a lambda mutates outer captured variables.
pub fn xar_cpp_param_raw_set(ps: Val, is_macro: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if (pairp(ps) && symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
        if pairp(tail(ps)) {
            let (sym_2, _ht, _ty, _hp, _pr) = xar_split_typed_param(head(tail(ps)));
            if symbolp(sym_2) {
                map_put(acc, sym_2.to_string(), true)
            } else {
                acc
            }
        } else {
            acc
        }
    } else if pairp(ps) {
        let (sym_2, _ht, _ty, _hp, _pr) = xar_split_typed_param(head(ps));
        xar_cpp_param_raw_set(tail(ps), is_macro, (if symbolp(sym_2) { map_put(acc, sym_2.to_string(), true) } else { acc }))
    } else if symbolp(ps) {
        map_put(acc, ps.to_string(), true)
    } else {
        acc
    }
}

/// Render a `(lambda ((x T) y) [-> RetType] body...)` form as a C++20 `[=](...)` lambda (`[]` at namespace scope, `[&]` only when mutating outer vars via `setq`).
pub fn xar_cpp_render_lambda_expr(params: Val, rest: Val, env: Val, stbl: Val) -> Val {
    let (has_ret, raw_ret, body) = xar_split_defun_body(rest);
    let (pnames, ptypes, has_rest, _preqs, _uniqs, env2) = xar_cpp_bind_params(params, None, env, stbl);
    let (ret_ty_expr, _hrp, _rpred) = if al_truthy(has_ret) {
    xar_split_ret_refinement_tp(raw_ret, stbl, xar_eff_tpset(None, stbl), xar_env_to_mod_ctx(env))
} else {
    (None, None, None)
};
    let kw = xar_env_kw(env);
    let b1 = (if body.is_none() { vec![None] } else { body });
    let muts0 = (if stbl.is_none() { None } else { stbl.get("__cpp_muts") });
    let lam_muts = (if muts0.is_none() { xar_cpp_collect_muts(b1, HashMap::new()) } else { muts0 });
    let pm_set = (if params.is_none() { None } else { xar_cpp_param_raw_set(params, None, HashMap::new()) });
    let need_ref = if al_truthy(xar_cpp_in_fn_p(stbl)) {
        if (!lam_muts.is_none()) {
            if (map_keys(lam_muts).len() > 0) {
                xar_cpp_mutates_outer_p(b1, xar_env_rmap(env), (if pm_set.is_none() { HashMap::new() } else { pm_set }))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let cap = (if (!al_truthy(xar_cpp_in_fn_p(stbl))) { "[]" } else { (if al_truthy(need_ref) { "[&]" } else { "[=]" }) });
    let used_syms = if pm_set.is_none() {
        HashMap::new()
    } else {
        xar_cpp_collect_form_refs_in(b1, pm_set, HashMap::new())
    };
    let pstr = xar_cpp_fmt_params_def(pnames, ptypes, params, has_rest, used_syms, None);
    let multi_ret = (if al_truthy(has_ret) { xar_cpp_multi_ret_ty_p(ret_ty_expr) } else { None });
    let ret_ann = if al_truthy(has_ret) {
        xar_cpp_render_ret_type_tp(ret_ty_expr, kw, env2, stbl, None)
    } else {
        "AlVal"
    };
    let ret_mode = (if ((ret_ann == "AlVal") || (ret_ann.len() == 0)) { "ret" } else { "ret-typed" });
    let stbl_fn0 = xar_cpp_record_param_types(pnames, ptypes, xar_cpp_stbl_in_fn(stbl));
    let stbl_fn = xar_cpp_record_param_lists(pnames, params, None, env2, stbl_fn0);
    let stbl_m = map_put(stbl_fn, "__cpp_muts", (if (map_keys(lam_muts).len() == 0) { None } else { lam_muts }));
    let stbl_body = if ((ret_mode == "ret-typed") && (!al_truthy(multi_ret))) {
        map_put(stbl_m, "__cpp_cur_ret_ty", ret_ann)
    } else {
        map_put(stbl_m, "__cpp_cur_ret_ty", None)
    };
    let bstr = xar_cpp_render_stmts(b1, ret_mode, 1, env2, stbl_body, multi_ret, None);
    concat(cap, "(", pstr, ") -> ", ret_ann, " {\n", bstr, "}")
}

/// Check whether an expression unconditionally yields `int64_t` regardless of operand types so matching `if` branches can emit bare `?:`.
pub fn xar_cpp_static_int_expr_p(e: Val, env: Val) -> Val {
    if numberp(e) {
        ((e <= 9223372036854775807) && (e >= -9223372036854775808))
    } else if (pairp(e) && symbolp(head(e))) {
        let hn = head(e).to_string();
        (
            xar_env_rmap(env).get(hn).is_none() &&
            (
                (hn == "len") ||
                (
                    (hn == "string-length") ||
                    (
                        (hn == "vec-len") ||
                        (
                            (hn == "i64-vec-len") ||
                            (
                                (hn == "i32-vec-len") ||
                                (
                                    (hn == "u8-vec-len") ||
                                    (
                                        (hn == "string-find") ||
                                        (
                                            (hn == "bytes-find-byte") ||
                                            ((hn == "bytes-skip-ws") || ((hn == "bytes-u32-at") || ((hn == "int") || (hn == "f64->int"))))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    } else {
        None
    }
}

/// Infer a statically known non-`AlVal` C++20 type for `e` when guaranteed identical across branches (preventing `AlVal` ternary ambiguity).
pub fn xar_cpp_static_ty(e: Val, env: Val, stbl: Val) -> Val {
    if al_truthy(xar_cpp_static_int_expr_p(e, env)) {
        "int64_t"
    } else if al_truthy(xar_cpp_static_bool_p(e, env, stbl)) {
        "bool"
    } else if f64p(e) {
        "double"
    } else if (pairp(e) && al_eq(head(e), sym("quote")) && symbolp(head(tail(e)))) {
        "AlSym"
    } else if (symbolp(e) && (!e.is_none()) && (!(al_eq(e, true))) && (!stbl.is_none())) {
        let lt = xar_cpp_resolve_alias(stbl.get(concat("__cpp_ltype_", xar_cpp_env_lookup(e.to_string(), env, stbl))), env, stbl);
        if (stringp(lt) &&
            (!(lt == "AlVal")) &&
            (!(lt == "auto")) &&
            (!(al_truthy(string_eq_at(lt, 0, "AlBox<"))))) {
            lt
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether two simple inline `if` branches have guaranteed-identical non-`AlVal` C++20 types safe for bare `?:`.
pub fn xar_cpp_ternary_same_kind_p(a: Val, b: Val, env: Val, stbl: Val) -> Val {
    if (stringp(a) && stringp(b)) {
        true
    } else {
        {
            let ta = xar_cpp_static_ty(a, env, stbl);
            let tb = xar_cpp_static_ty(b, env, stbl);
            (stringp(ta) && (stringp(tb) && (ta == tb)))
        }
    }
}

/// Render each element of a `(vec ...)` expression using matching tuple element types when known.
pub fn xar_cpp_render_tuple_args(xs: Val, etys: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        let et = (if pairp(etys) { head(etys) } else { None });
        let rem_et = (if pairp(etys) { tail(etys) } else { None });
        let s = if (stringp(et) && (et.len() > 0)) {
            xar_cpp_render_typed_expr(head(xs), et, env, stbl)
        } else {
            xar_cpp_render_expr(head(xs), env, stbl)
        };
        xar_cpp_render_tuple_args(tail(xs), rem_et, env, stbl, cons(s, acc))
    } else {
        reverse(cons(xar_cpp_render_expr(xs, env, stbl), acc))
    }
}

/// Render a C++20 expression in typed value/return position, adapting `nil`, `bool`, strings, lists, tuples, pairs, optional narrowing, and generic ADT constructors.
pub fn xar_cpp_render_typed_expr(expr: Val, rty: Val, env: Val, stbl: Val) -> Val {
    let rty_res = xar_cpp_resolve_alias(rty, env, stbl);
    let is_opt = (if stringp(rty_res) { string_eq_at(rty_res, 0, "std::optional<") } else { None });
    let is_vec = (if stringp(rty_res) { string_eq_at(rty_res, 0, "std::vector<") } else { None });
    let is_map = if stringp(rty_res) {
        (if (rty_res == "AlMap") { true } else { string_eq_at(rty_res, 0, "std::unordered_map<") })
    } else {
        None
    };
    let is_pair = (if stringp(rty_res) { string_eq_at(rty_res, 0, "std::pair<") } else { None });
    let tup_ets = xar_cpp_tuple_elem_tys(rty_res);
    if (expr.is_none() && al_truthy(is_opt)) {
        "std::nullopt"
    } else if (expr.is_none() && (rty_res == "bool")) {
        "false"
    } else if (expr.is_none() && (al_truthy(is_vec) || al_truthy(is_map))) {
        "{}"
    } else if (al_truthy(is_map) &&
        pairp(expr) &&
        symbolp(head(expr)) &&
        (((head(expr).to_string() == "make-map") && tail(expr).is_none()) ||
            ((head(expr).to_string() == "map") && tail(expr).is_none()))) {
        "{}"
    } else if ((rty_res == "bool") &&
        (!(pairp(expr) && symbolp(head(expr)) && al_truthy(xar_cpp_compound_form_p(expr))))) {
        xar_cpp_render_cond(expr, env, stbl)
    } else if ((!tup_ets.is_none()) &&
        pairp(expr) &&
        symbolp(head(expr)) &&
        al_truthy(xar_str_eq2(head(expr).to_string(), "vec", "__xa_vec_lit"))) {
        let vals = xar_cpp_render_tuple_args(tail(expr), tup_ets, env, stbl, None);
        xar_fmt_delim("std::make_tuple(", ")", vals, "  ", None, 88)
    } else if (al_truthy(is_pair) &&
        pairp(expr) &&
        symbolp(head(expr)) &&
        (head(expr).to_string() == "cons") &&
        (xar_proper_list_len(tail(expr)) == 2)) {
        concat(rty, "{", xar_cpp_render_expr(head(tail(expr)), env, stbl), ", ", xar_cpp_render_expr(head(tail(tail(expr))), env, stbl), "}")
    } else if (al_truthy(is_vec) &&
        pairp(expr) &&
        symbolp(head(expr)) &&
        ((head(expr).to_string() == "list") ||
            (head(expr).to_string() == "vec") ||
            (head(expr).to_string() == "__xa_vec_lit"))) {
        let vals = xar_cpp_render_expr_list(tail(expr), env, stbl, None);
        if vals.is_none() {
            concat(rty, "{}")
        } else {
            xar_fmt_delim(concat(rty, "{"), "}", vals, "  ", true, 88)
        }
    } else if ((rty_res == "std::string") &&
        pairp(expr) &&
        symbolp(head(expr)) &&
        (head(expr).to_string() == "if") &&
        (xar_proper_list_len(tail(expr)) >= 2)) {
        let args = tail(expr);
        let a_th = head(tail(args));
        let a_el = (if pairp(tail(tail(args))) { head(tail(tail(args))) } else { None });
        let c = xar_cpp_render_cond(head(args), env, stbl);
        let th = xar_cpp_render_expr(a_th, env, stbl);
        let el = (if pairp(tail(tail(args))) { xar_cpp_render_expr(a_el, env, stbl) } else { "\"\"" });
        if (al_truthy(xar_str_contains_p(c, "\n")) ||
            al_truthy(xar_str_contains_p(th, "\n")) ||
            al_truthy(xar_str_contains_p(el, "\n")) ||
            al_truthy(xar_cpp_compound_form_p(a_th)) ||
            al_truthy(xar_cpp_compound_form_p(a_el))) {
            xar_cpp_render_expr(expr, env, stbl)
        } else {
            concat("(", c, " ? al_str(", th, ") : al_str(", el, "))")
        }
    } else if (stringp(rty_res) &&
        (rty_res.len() > 0) &&
        pairp(expr) &&
        symbolp(head(expr)) &&
        al_truthy(xar_adt_ctor_head_p(head(expr).to_string(), env, stbl))) {
        xar_cpp_render_adt_lit_ty(head(expr).to_string(), tail(expr), env, stbl, rty_res)
    } else if (stringp(rty_res) &&
        (rty_res.len() > 0) &&
        symbolp(expr) &&
        xar_env_rmap(env).get(expr.to_string()).is_none() &&
        al_truthy(xar_adt_zero_field_in_p(expr, env, stbl))) {
        xar_cpp_render_adt_lit_ty(expr.to_string(), None, env, stbl, rty_res)
    } else if (symbolp(expr) && stringp(rty_res) && (rty_res.len() > 0) && (!stbl.is_none())) {
        let v = xar_cpp_render_expr(expr, env, stbl);
        let lt0 = xar_cpp_binding_ty(v, stbl);
        let lt = xar_cpp_resolve_alias(lt0, env, stbl);
        let rty_c = xar_strip_blk_cmts(rty_res);
        let lt_c = (if stringp(lt) { xar_strip_blk_cmts(lt) } else { None });
        if ((!al_truthy(is_opt)) &&
            (!(rty_c == "AlVal")) &&
            stringp(lt_c) &&
            al_truthy(string_eq_at(lt_c, 0, "std::optional<"))) {
            if ((lt_c == "std::optional<>") || (lt_c == concat("std::optional<", rty_c, ">"))) {
                concat("(*", v, ")")
            } else {
                concat("al_narrow<", rty, ">(", v, ")")
            }
        } else if (al_truthy(is_vec) &&
            stringp(lt_c) &&
            al_truthy(string_eq_at(lt_c, 0, "std::vector<")) &&
            (!(lt_c == rty_c))) {
            concat("al_narrow<", rty, ">(", v, ")")
        } else if (al_truthy(is_opt) &&
            stringp(lt_c) &&
            ((al_truthy(string_eq_at(lt_c, 0, "std::optional<")) &&
                    (!(lt_c == "std::optional<>")) &&
                    (!(lt_c == rty_c))) ||
                (lt_c == "AlVal") ||
                (lt_c == "auto"))) {
            concat("al_narrow<", rty, ">(", v, ")")
        } else if ((lt_c == "auto") && (!(rty_c == "auto")) && (!(rty_c == "void")) && (!(rty_c == "AlVal"))) {
            concat("al_narrow<", rty, ">(", v, ")")
        } else {
            v
        }
    } else {
        xar_cpp_render_expr(expr, env, stbl)
    }
}

/// Render a C++20 expression in tail return position, propagating the enclosing function's concrete return type.
pub fn xar_cpp_render_ret_expr(expr: Val, env: Val, stbl: Val) -> Val {
    let rty = (if stbl.is_none() { None } else { stbl.get("__cpp_cur_ret_ty") });
    let s = xar_cpp_render_typed_expr(expr, rty, env, stbl);
    if al_truthy(xar_cpp_ret_needs_narrow_p(expr, rty, s, env, stbl)) {
        concat("al_narrow<", rty, ">(", s, ")")
    } else {
        s
    }
}

/// Declared C++20 type of a bound name, preferring the `match`-visible local type and falling back to
/// the parameter type recorded for the dynamic `AlVal` bindings `match` deliberately skips.
pub fn xar_cpp_binding_ty(nm: Val, stbl: Val) -> Val {
    if (stbl.is_none() || (!stringp(nm))) {
        None
    } else {
        let lt = stbl.get(concat("__cpp_ltype_", nm));
        if stringp(lt) {
            lt
        } else {
            stbl.get(concat("__cpp_vty_", nm))
        }
    }
}

/// True when a rendered C++20 type name is a declared alias of a closed union, so its spelling is an
/// `AlVal` whose scalar conversions are `explicit` even though the alias name hides that.
pub fn xar_cpp_dyn_alias_p(lt: Val, stbl: Val) -> Val {
    if stringp(lt) {
        if (!stbl.is_none()) {
            {
                let tgt = stbl.get(concat("__type_target_", string_downcase(lt)));
                if (!tgt.is_none()) {
                    {
                        let c = xar_canon_or_nil_ty(tgt);
                        al_or(
                            xar_ty_opt_p(c),
                            || (
                                pairp(c) &&
                                (symbolp(head(c)) && ((!head(c).is_none()) && (string_downcase(head(c).to_string()) == "or")))
                            )
                        )
                    }
                } else {
                    None
                }
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// True when a tail `return <name>;` needs an explicit `al_narrow<R>` conversion: C++20 declares the
/// `AlVal` scalar conversions `explicit` and `std::optional<T>` never converts to `T` at all, so a
/// union or nullable binding that a preceding predicate test narrowed would not compile bare.
pub fn xar_cpp_ret_needs_narrow_p(expr: Val, rty: Val, s: Val, env: Val, stbl: Val) -> Val {
    if stringp(rty) {
        if (rty.len() > 0) {
            if (!(rty == "auto")) {
                if (!(rty == "void")) {
                    if (!(al_truthy(string_eq_at(rty, 0, "AlVal")))) {
                        if (!expr.is_none()) {
                            if symbolp(expr) {
                                if (s == xar_cpp_env_lookup(expr.to_string(), env, stbl)) {
                                    {
                                        let lt = xar_cpp_binding_ty(s, stbl);
                                        if stringp(lt) {
                                            if (!(lt == rty)) {
                                                if (lt == "auto") {
                                                    true
                                                } else {
                                                    al_or(
                                                        string_eq_at(lt, 0, "AlVal"),
                                                        || al_or(string_eq_at(lt, 0, "std::optional<"), || xar_cpp_dyn_alias_p(lt, stbl))
                                                    )
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Split rendered C++20 call arguments into `k` fixed leading arguments plus one braced
/// `{...}` tail, so a call to a variadic `&rest` function matches the single
/// `const std::vector<T>&` parameter its rendered signature declares.
pub fn xar_cpp_pack_args_loop(vals: Val, k: Val, acc: Val) -> Val {
    if (k <= 0) {
        reverse(cons(concat("{", string_join(vals, ", "), "}"), acc))
    } else {
        xar_cpp_pack_args_loop(tail(vals), al_wrap((k - 1)), cons(head(vals), acc))
    }
}

/// Pack a C++20 call's variadic tail, leaving the arguments untouched for fixed-arity callees and for
/// calls that supply fewer arguments than the callee's fixed parameters.
pub fn xar_cpp_pack_args(vals: Val, k: Val) -> Val {
    if ((k < 0) || (xar_proper_list_len(vals) < k)) {
        vals
    } else {
        xar_cpp_pack_args_loop(vals, k, None)
    }
}

/// Render a call to a user-defined function, resolving the callee's prescanned parameter types (in
/// callee module scope) so bare ADT variant arguments and variadic `&rest` tails render against the
/// signature they target.
pub fn xar_cpp_render_user_call(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let fn_ = xar_cpp_env_lookup(hn, env, stbl);
    let ptmap = (if stbl.is_none() { None } else { stbl.get("__cpp_fn_ptys") });
    let entry = if ptmap.is_none() {
        None
    } else {
        {
            let cm = xar_env_curmod(env);
            if ((bytes_find_byte(hn, 0, 47) < 0) &&
                al_truthy({
                    let uq = xar_env_unqual(env);
                    (uq.is_none() || (!uq.contains_key(string_downcase(hn))))
                })) {
                let low = string_downcase(hn);
                let h1 = (if cm.is_none() { None } else { ptmap.get(concat(cm, "/", low)) });
                if (!h1.is_none()) {
                    h1
                } else {
                    ptmap.get(low)
                }
            } else {
                let (tmod, mem) = xar_resolve_mod_sym(hn, None, env, stbl);
                if (!tmod.is_none()) {
                    ptmap.get(concat(tmod, "/", string_downcase(mem)))
                } else {
                    let low = string_downcase(hn);
                    let h1 = (if cm.is_none() { None } else { ptmap.get(concat(cm, "/", low)) });
                    if (!h1.is_none()) {
                        h1
                    } else {
                        ptmap.get(low)
                    }
                }
            }
        }
    };
    let vals0 = if entry.is_none() {
        xar_cpp_render_expr_list(args, env, stbl, None)
    } else {
        {
            let ty_env = xar_cpp_env_for_callee_mod(env, al_at(entry, 0), stbl);
            xar_cpp_render_call_args(args, al_at(entry, 2), al_at(entry, 1), env, ty_env, stbl, None)
        }
    };
    let vals = xar_cpp_pack_args(vals0, xar_varfn_call_k(hn, env, stbl, "cpp"));
    xar_fmt_delim(concat(fn_, "("), ")", vals, "  ", None, 88)
}

/// Render an indexed lookup (`at`/`vec-ref`/`nth`), emitting compile-time `al_at_c<K>(c)` for non-negative integer literals (supporting `std::tuple`).
pub fn xar_cpp_render_index_call(fn_dyn: Val, c_ast: Val, i_ast: Val, env: Val, stbl: Val) -> Val {
    let cs = xar_cpp_render_expr(c_ast, env, stbl);
    if (numberp(i_ast) && (i_ast >= 0) && (i_ast <= 64)) {
        concat("al_at_c<", i_ast.to_string(), ">(", cs, ")")
    } else {
        concat(fn_dyn, "(", cs, ", ", xar_cpp_render_expr(i_ast, env, stbl), ")")
    }
}

/// Dispatch symbol-headed call expressions to C++20 special forms, infix operators, runtime helpers, ADT constructors, or function calls.
pub fn xar_cpp_render_builtin_expr(expr: Val, env: Val, stbl: Val) -> Val {
    let hd = head(expr);
    let args = tail(expr);
    let hn = hd.to_string();
    let n = xar_proper_list_len(args);
    if ((!al_truthy(xar_cpp_special_head_p(hn))) && (!xar_env_rmap(env).get(hn).is_none())) {
        xar_cpp_render_user_call(hn, args, env, stbl)
    } else if (hn == "quote") {
        if pairp(args) {
            xar_cpp_render_quote(head(args))
        } else {
            "nullptr"
        }
    } else if (hn == "quasiquote") {
        if pairp(args) {
            concat("al_quasiquote(", xar_cpp_render_qq(head(args), env, stbl, 1), ")")
        } else {
            "nullptr"
        }
    } else if ((hn == "unquote") && (n == 1)) {
        concat("al_unquote(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "unquote-splicing") && (n == 1)) {
        concat("al_unquote_splice(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if (hn == "->>") {
        xar_cpp_render_expr(xar_desugar_thread(args, env), env, stbl)
    } else if (hn == "__xa_vec_lit") {
        xar_fmt_delim(
            "std::vector<AlVal>{",
            "}",
            xar_cpp_render_expr_list(args, env, stbl, None),
            "  ",
            true,
            88
        )
    } else if al_truthy(xar_str_eq2(hn, "and", "or")) {
        xar_cpp_render_andor(hn, args, env, stbl)
    } else if ((hn == "eq") && (n == 2)) {
        concat("al_eq(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "equal") && (n == 2)) {
        concat("al_equal(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (al_truthy(xar_str_eq2(hn, "fxnot", "bit-not")) && (n == 1)) {
        concat("(~", xar_cpp_wrap_recv(xar_cpp_render_expr(head(args), env, stbl)), ")")
    } else if al_truthy(xar_cpp_infix_op(hn)) {
        xar_cpp_render_infix(hn, args, env, stbl)
    } else if ((hn == "not") && (n == 1)) {
        xar_cpp_render_cond(expr, env, stbl)
    } else if ((hn == "null") && (n == 1)) {
        let arg = head(args);
        concat(if al_truthy(xar_cpp_expr_is_list_p(arg, env, stbl)) {
            "al_list_empty("
        } else {
            "al_is_null("
        }, xar_cpp_render_expr(arg, env, stbl), ")")
    } else if ((hn == "if") && (n >= 2)) {
        let a_th = head(tail(args));
        let a_el = (if (n >= 3) { head(tail(tail(args))) } else { None });
        let c = xar_cpp_render_cond(head(args), env, stbl);
        let th = xar_cpp_render_expr(a_th, env, stbl);
        let el = (if (n >= 3) { xar_cpp_render_expr(a_el, env, stbl) } else { "nullptr" });
        if (al_truthy(xar_str_contains_p(c, "\n")) ||
            al_truthy(xar_str_contains_p(th, "\n")) ||
            al_truthy(xar_str_contains_p(el, "\n")) ||
            al_truthy(xar_cpp_compound_form_p(a_th)) ||
            al_truthy(xar_cpp_compound_form_p(a_el))) {
            xar_cpp_render_iife(expr, env, stbl)
        } else if ((n >= 3) && al_truthy(xar_cpp_ternary_same_kind_p(a_th, a_el, env, stbl))) {
            concat("(", c, " ? ", th, " : ", el, ")")
        } else {
            let cap = xar_cpp_cap_ref(stbl);
            concat("al_if(", c, ", ", cap, "() { return ", th, "; }, ", cap, "() { return ", el, "; })")
        }
    } else if (((hn == "at") || (hn == "char-code-at") || (hn == "byte") || (hn == "elt")) && (n == 2)) {
        xar_cpp_render_index_call("al_at", head(args), head(tail(args)), env, stbl)
    } else if ((hn == "char-code") && (n == 1)) {
        concat("al_at_c<0>(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "string-ref") && (n == 2)) {
        concat("al_string_ref(", xar_cpp_render_expr(head(args), env, stbl), ", ", xar_cpp_render_expr(head(tail(args)), env, stbl), ")")
    } else if ((hn == "nth") && (n == 2)) {
        xar_cpp_render_index_call("al_nth", head(args), head(tail(args)), env, stbl)
    } else if (((hn == "vec-ref") ||
            (hn == "pvec-ref") ||
            (hn == "xa-pvec-ref") ||
            (hn == "i64-vec-ref") ||
            (hn == "f64-vec-ref") ||
            (hn == "f32-vec-ref") ||
            (hn == "i32-vec-ref") ||
            (hn == "u8-vec-ref")) &&
        (n == 2)) {
        xar_cpp_render_index_call("al_vec_ref", head(args), head(tail(args)), env, stbl)
    } else if ((hn == "i64-vec-from-list") && (n == 1)) {
        concat("al_i64_vec_from_list(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "f64-vec-from-list") && (n == 1)) {
        concat("al_f64_vec_from_list(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "f32-vec-from-list") && (n == 1)) {
        concat("al_f32_vec_from_list(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "i32-vec-from-list") && (n == 1)) {
        concat("al_i32_vec_from_list(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "u8-vec-from-list") && (n == 1)) {
        concat("al_u8_vec_from_list(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if (((hn == "i64-vec-sum") ||
            (hn == "f64-vec-sum") ||
            (hn == "f32-vec-sum") ||
            (hn == "i32-vec-sum") ||
            (hn == "u8-vec-sum")) &&
        (n == 1)) {
        concat("al_vec_sum(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "i32-vec-make") && (n == 2)) {
        concat("al_i32_vec_make(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "i64-vec-make") && (n == 2)) {
        concat("al_i64_vec_make(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "f64-vec-make") && (n == 2)) {
        concat("al_f64_vec_make(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "f32-vec-make") && (n == 2)) {
        concat("al_f32_vec_make(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "u8-vec-make") && (n == 2)) {
        concat("al_u8_vec_make(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "vec-make") && (n == 2)) {
        concat("al_vec_make(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (((hn == "vec-set") ||
            (hn == "pvec-set") ||
            (hn == "i32-vec-set") ||
            (hn == "i64-vec-set") ||
            (hn == "f64-vec-set") ||
            (hn == "f32-vec-set") ||
            (hn == "u8-vec-set")) &&
        (n == 3)) {
        concat("al_vec_set(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (((hn == "vec-push") || (hn == "pvec-push")) && (n == 2)) {
        concat("al_vec_push(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (((hn == "i32-vec-dot") ||
            (hn == "i64-vec-dot") ||
            (hn == "f64-vec-dot") ||
            (hn == "f32-vec-dot")) &&
        (n == 2)) {
        concat("al_vec_dot(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "u8-vec-find") && (n == 3)) {
        concat("al_u8_vec_find(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-get", "get")) && (n == 2)) {
        concat("al_get(", xar_cpp_render_expr(head(args), env, stbl), ", ", xar_cpp_render_expr(head(tail(args)), env, stbl), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-get-or", "get-or")) && (n == 3)) {
        concat("al_map_get_or(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (al_truthy(xar_str_eq2(hn, "vec-get-or", "pvec-get-or")) && (n == 3)) {
        concat("al_vec_get_or(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "list-head-or") && (n == 2)) {
        concat("al_list_head_or(", xar_cpp_render_expr(head(args), env, stbl), ", ", xar_cpp_render_expr(head(tail(args)), env, stbl), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-has", "has")) && (n == 2)) {
        concat("al_has(", xar_cpp_render_expr(head(args), env, stbl), ", ", xar_cpp_render_expr(head(tail(args)), env, stbl), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-put", "put")) && (n == 3)) {
        concat("al_put(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-del", "del")) && (n == 2)) {
        concat("al_del(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "map-keys") && (n == 1)) {
        concat("al_map_keys(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "map-vals") && (n == 1)) {
        concat("al_map_vals(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if (((hn == "slice") || (hn == "substring") || (hn == "sub") || (hn == "vec-slice")) && (n == 3)) {
        concat("al_sub(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (((hn == "string-length") ||
            (hn == "vec-len") ||
            (hn == "pvec-len") ||
            (hn == "xa-pvec-len") ||
            (hn == "map-len") ||
            (hn == "length") ||
            (hn == "slice-len") ||
            (hn == "bytes-len") ||
            (hn == "i64-vec-len") ||
            (hn == "f64-vec-len") ||
            (hn == "f32-vec-len") ||
            (hn == "i32-vec-len") ||
            (hn == "u8-vec-len") ||
            (hn == "len")) &&
        (n == 1)) {
        concat("al_len(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if al_truthy(xar_str_eq2(hn, "string-append", "cat")) {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        if vals.is_none() {
            "std::string{}"
        } else if tail(vals).is_none() {
            head(vals)
        } else {
            concat("al_cat(", string_join(vals, ", "), ")")
        }
    } else if (((hn == "str") ||
            (hn == "number-to-string") ||
            (hn == "symbol-to-string") ||
            (hn == "f64->str") ||
            (hn == "f64-to-str")) &&
        (n == 1)) {
        concat("al_str(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if (al_truthy(xar_str_eq2(hn, "string-to-symbol", "sym")) && (n == 1)) {
        concat("al_sym(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if (((hn == "int") || (hn == "string-to-number") || (hn == "f64->int") || (hn == "f64-to-int")) &&
        (n == 1)) {
        concat("al_int(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if (((hn == "f64") || (hn == "int->f64") || (hn == "int-to-f64")) && (n == 1)) {
        concat("al_f64(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "pairp") && (n == 1)) {
        concat("al_is_pair(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if (((hn == "vecp") ||
            (hn == "pvecp") ||
            (hn == "i64-vecp") ||
            (hn == "f64-vecp") ||
            (hn == "f32-vecp") ||
            (hn == "i32-vecp") ||
            (hn == "u8-vecp")) &&
        (n == 1)) {
        concat("al_is_vec(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "symbolp") && (n == 1)) {
        concat("al_is_sym(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "stringp") && (n == 1)) {
        concat("al_is_str(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "numberp") && (n == 1)) {
        concat("al_is_int(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "f64p") && (n == 1)) {
        concat("al_is_f64(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "mapp") && (n == 1)) {
        concat("al_is_map(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "listp") && (n == 1)) {
        concat("al_is_list(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "futurep") && (n == 1)) {
        concat("al_is_future(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "pidp") && (n == 1)) {
        concat("al_is_pid(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "fnp") && (n == 1)) {
        concat("al_is_fn(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "reverse") && (n == 1)) {
        concat("al_reverse(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "append") && (n >= 2)) {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        xar_render_helper_fold("al_append", tail(vals), head(vals))
    } else if ((hn == "sha256") && (n == 1)) {
        concat("al_sha256(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "hmac-sha256") && (n == 2)) {
        concat("al_hmac_sha256(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "member") && (n == 2)) {
        concat("al_member(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "assoc") && (n == 2)) {
        concat("al_assoc(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "format-sexp") && (n == 1)) {
        concat("al_format_sexp(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "string-join") && (n == 2)) {
        concat("al_string_join(", xar_cpp_render_expr(head(args), env, stbl), ", ", xar_cpp_render_expr(head(tail(args)), env, stbl), ")")
    } else if ((hn == "string-downcase") && (n == 1)) {
        concat("al_string_downcase(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "string-find") && (n == 3)) {
        concat("al_string_find(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "string-eq-at") && (n == 3)) {
        concat("al_string_eq_at(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "bytes-concat") && (n == 1)) {
        concat("al_bytes_concat(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "bytes-byte") && (n == 1)) {
        concat("al_bytes_byte(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "bytes-find-byte") && (n == 3)) {
        concat("al_bytes_find_byte(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "bytes-skip-ws") && (n == 2)) {
        concat("al_bytes_skip_ws(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "bytes-scan-atom") && (n == 2)) {
        concat("al_bytes_scan_atom(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "bytes-u32-at") && (n == 2)) {
        concat("al_bytes_u32_at(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "bytes-u32") && (n == 1)) {
        concat("al_bytes_u32(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "bytes-u64") && (n == 1)) {
        concat("al_bytes_u64(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "bytes-u16") && (n == 1)) {
        concat("al_bytes_u16(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "bytes-i64") && (n == 1)) {
        concat("al_bytes_i64(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "bytes-write-file") && (n == 2)) {
        concat("al_bytes_write_file(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "bytes-read-file") && (n == 1)) {
        concat("al_bytes_read_file(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "xa-try") && (n == 1)) {
        concat("al_try(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "parse-lisp") && (n == 1)) {
        concat("al_parse_lisp(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if (((hn == "try-parse-lisp") || (hn == "xa-std-parse-lisp-try")) && (n == 1)) {
        concat("al_try_parse_lisp(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if (((hn == "read-file") || (hn == "mmap-file")) && (n == 1)) {
        concat("al_read_file(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "xa-jit-call") && (n >= 2)) {
        concat("al_jit_call(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "write-file") && (n == 2)) {
        concat("al_write_file(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "write-stdout") && (n == 1)) {
        concat("al_write_stdout(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "write-stderr") && (n == 1)) {
        concat("al_write_stderr(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "print-err") && (n == 1)) {
        concat("al_print_err(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "sys-exec") && (n == 2)) {
        concat("al_sys_exec(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "sys-time-ns") && (n == 0)) {
        "al_sys_time_ns()"
    } else if ((hn == "sys-stat") && (n == 1)) {
        concat("al_sys_stat(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "sys-argv") && (n == 0)) {
        "al_sys_argv()"
    } else if ((hn == "sys-env") && (n == 1)) {
        concat("al_sys_env(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "sys-mkdir") && (n == 1)) {
        concat("al_sys_mkdir(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "sys-unlink") && (n == 1)) {
        concat("al_sys_unlink(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "sys-rmdir") && (n == 1)) {
        concat("al_sys_rmdir(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "sys-exit") && (n == 1)) {
        concat("al_sys_exit(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "sys-getpid") && (n == 0)) {
        "al_sys_getpid()"
    } else if ((hn == "sys-sleep-ms") && (n == 1)) {
        concat("al_sys_sleep_ms(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "self") && (n == 0)) {
        "al_self()"
    } else if ((hn == "make-pid") && (n == 2)) {
        concat("al_make_pid(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "spawn") && (n >= 1)) {
        concat("al_spawn(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "send") && (n == 2)) {
        concat("al_send(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "recv") && (n == 0)) {
        "al_recv()"
    } else if ((hn == "monitor") && (n == 1)) {
        concat("al_monitor(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "node-listen") && (n >= 1)) {
        concat("al_node_listen(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "node-connect") && (n >= 1)) {
        concat("al_node_connect(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "node-send") && (n >= 2)) {
        concat("al_node_send(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (((hn == "pmap") || (hn == "pmap-vec")) && (n == 2)) {
        concat("al_pmap(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "pfold") && (n == 3)) {
        concat("al_pfold(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "abs") && (n == 1)) {
        concat("al_abs(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "min") && (n == 2)) {
        concat("al_min(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "max") && (n == 2)) {
        concat("al_max(", string_join(xar_cpp_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "sqrt") && (n == 1)) {
        concat("al_sqrt(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "floor") && (n == 1)) {
        concat("al_floor(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "ceil") && (n == 1)) {
        concat("al_ceil(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "round") && (n == 1)) {
        concat("al_round(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "print") && (n == 1)) {
        concat("al_print(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "cons") && (n == 2)) {
        concat("al_cons(", xar_cpp_render_expr(head(args), env, stbl), ", ", xar_cpp_render_expr(head(tail(args)), env, stbl), ")")
    } else if ((hn == "car") && (n == 1)) {
        concat("al_head(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "cdr") && (n == 1)) {
        concat("al_tail(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "cadr") && (n == 1)) {
        concat("al_head(al_tail(", xar_cpp_render_expr(head(args), env, stbl), "))")
    } else if ((hn == "cddr") && (n == 1)) {
        concat("al_tail(al_tail(", xar_cpp_render_expr(head(args), env, stbl), "))")
    } else if ((hn == "caar") && (n == 1)) {
        concat("al_head(al_head(", xar_cpp_render_expr(head(args), env, stbl), "))")
    } else if ((hn == "cdar") && (n == 1)) {
        concat("al_tail(al_head(", xar_cpp_render_expr(head(args), env, stbl), "))")
    } else if ((hn == "caddr") && (n == 1)) {
        concat("al_head(al_tail(al_tail(", xar_cpp_render_expr(head(args), env, stbl), ")))")
    } else if ((hn == "list") && (n == 0)) {
        "nullptr"
    } else if (hn == "list") {
        xar_fmt_delim("al_list(", ")", xar_cpp_render_expr_list(args, env, stbl, None), "  ", None, 88)
    } else if ((hn == "vec") || (hn == "pvec")) {
        xar_fmt_delim(
            "std::vector<AlVal>{",
            "}",
            xar_cpp_render_expr_list(args, env, stbl, None),
            "  ",
            true,
            88
        )
    } else if ((hn == "make-map") && (n == 0)) {
        "AlMap{}"
    } else if (hn == "map") {
        xar_cpp_render_map_expr(args, env, stbl)
    } else if ((hn == "funcall") && (n >= 1)) {
        let f = xar_cpp_wrap_recv(xar_cpp_render_expr(head(args), env, stbl));
        let vals0 = xar_cpp_render_expr_list(tail(args), env, stbl, None);
        let rest_vals = xar_cpp_pack_args(vals0, xar_lamvar_call_k(head(args), stbl));
        concat(f, "(", string_join(rest_vals, ", "), ")")
    } else if ((hn == "apply") && (n == 2)) {
        if (symbolp(head(args)) &&
            (head(args).to_string() == "vec") &&
            xar_env_rmap(env).get("vec").is_none()) {
            concat("al_vec_from_list(", xar_cpp_render_expr(head(tail(args)), env, stbl), ")")
        } else {
            concat("al_apply(", xar_cpp_render_expr(head(args), env, stbl), ", ", xar_cpp_render_expr(head(tail(args)), env, stbl), ")")
        }
    } else if ((hn == "future") && (n >= 1)) {
        let cap = xar_cpp_cap_val(stbl);
        let stbl_in = map_put(xar_cpp_stbl_in_fn(stbl), "__cpp_cur_ret_ty", None);
        let bstr = xar_cpp_render_stmts(args, "ret", 1, env, stbl_in, None, None);
        concat("al_future(", cap, "() -> AlVal {\n", bstr, "})")
    } else if ((hn == "force") && (n == 1)) {
        concat("al_force(", xar_cpp_render_expr(head(args), env, stbl), ")")
    } else if (hn == "values") {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        if vals.is_none() {
            "nullptr"
        } else if tail(vals).is_none() {
            head(vals)
        } else {
            concat("al_values(", string_join(vals, ", "), ")")
        }
    } else if (hn == "lambda") {
        if pairp(args) {
            xar_cpp_render_lambda_expr(head(args), tail(args), env, stbl)
        } else {
            xar_cpp_render_lambda_expr(None, None, env, stbl)
        }
    } else if (hn == "catch-return") {
        let cap = xar_cpp_cap_ref(stbl);
        let stbl_in = map_put(xar_cpp_stbl_in_fn(stbl), "__cpp_cur_ret_ty", None);
        let bstr = xar_cpp_render_stmts((if args.is_none() { vec![None] } else { args }), "ret", 1, env, stbl_in, None, None);
        concat("al_catch_return(", cap, "() -> AlVal {\n", bstr, "})")
    } else if (hn == "return-val") {
        concat("al_return_val(", (if args.is_none() { "nullptr" } else { xar_cpp_render_expr(head(args), env, stbl) }), ")")
    } else if (hn == "error") {
        let vals = xar_cpp_render_expr_list(args, env, stbl, None);
        concat("al_error(", al_list_head_or(vals, "\"error\""), ")")
    } else if ((hn == "let") ||
        (hn == "par-let") ||
        (hn == "let*") ||
        (hn == "mv-let") ||
        (hn == "bind") ||
        (hn == "progn") ||
        (hn == "with-arena") ||
        (hn == "cond") ||
        (hn == "case") ||
        (hn == "match") ||
        (hn == "recv-match") ||
        (hn == "setq") ||
        (hn == "while")) {
        xar_cpp_render_iife(expr, env, stbl)
    } else if al_truthy(xar_adt_ctor_head_p(hn, env, stbl)) {
        xar_cpp_render_adt_lit(hn, args, env, stbl)
    } else {
        let acc_hit = (if (n == 1) { xar_cpp_try_struct_acc(hn, head(args), env, stbl) } else { None });
        if (!acc_hit.is_none()) {
            acc_hit
        } else {
            let pred_hit = (if (n == 1) { xar_cpp_try_type_pred(hn, head(args), env, stbl) } else { None });
            if (!pred_hit.is_none()) {
                pred_hit
            } else {
                xar_cpp_render_user_call(hn, args, env, stbl)
            }
        }
    }
}

/// Render any Alien expression in value position to a C++20 expression string.
pub fn xar_cpp_render_expr(expr: Val, env: Val, stbl: Val) -> Val {
    if expr.is_none() {
        "nullptr"
    } else if (al_eq(expr, true) && xar_env_rmap(env).get("t").is_none()) {
        "true"
    } else if numberp(expr) {
        xar_cpp_int_lit(expr)
    } else if f64p(expr) {
        xar_cpp_f64_lit(expr)
    } else if stringp(expr) {
        xar_cpp_escape_str(expr)
    } else if symbolp(expr) {
        let raw = expr.to_string();
        if (al_truthy(xar_cpp_keyword_sym_p(raw)) && xar_env_rmap(env).get(raw).is_none()) {
            concat("al_sym(", xar_cpp_escape_str(raw), ")")
        } else if (xar_env_rmap(env).get(raw).is_none() && al_truthy(xar_adt_zero_field_in_p(expr, env, stbl))) {
            xar_cpp_render_adt_lit(raw, None, env, stbl)
        } else {
            xar_cpp_env_lookup(raw, env, stbl)
        }
    } else if vecp(expr) {
        xar_fmt_delim(
            "std::vector<AlVal>{",
            "}",
            xar_cpp_render_expr_list(xar_vec_to_list(expr), env, stbl, None),
            "  ",
            true,
            88
        )
    } else if pairp(expr) {
        let hd = head(expr);
        if symbolp(hd) {
            xar_cpp_render_builtin_expr(expr, env, stbl)
        } else {
            let f = xar_cpp_wrap_recv(xar_cpp_render_expr(hd, env, stbl));
            let vals = xar_cpp_render_expr_list(tail(expr), env, stbl, None);
            concat(f, "(", string_join(vals, ", "), ")")
        }
    } else {
        xar_cpp_escape_str(format_sexp(expr))
    }
}

/// Compile an `(or p1 p2 ...)` match pattern into a parenthesized C++20 `||` disjunction of sub-pattern predicates.
pub fn xar_cpp_pat_or(pats: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        if acc.is_none() {
            "false"
        } else {
            concat("(", string_join(reverse(acc), " || "), ")")
        }
    } else {
        xar_cpp_pat_or(tail(pats), scrut, env, stbl, cons(xar_cpp_pat_cond(head(pats), scrut, env, stbl), acc))
    }
}

/// Compile a fixed-length `(list ...)` match pattern into nested C++20 `al_is_pair`/`al_head`/`al_tail` checks.
pub fn xar_cpp_pat_list(pats: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    if pats.is_none() {
        concat("al_is_null(", scrut, ")")
    } else {
        let c0 = xar_cpp_pat_cond(head(pats), concat("al_head(", scrut, ")"), env, stbl);
        let c1 = xar_cpp_pat_list(tail(pats), concat("al_tail(", scrut, ")"), env, stbl);
        let parts = if (c0 == "true") {
            vec![concat("al_is_pair(", scrut, ")"), c1]
        } else {
            vec![concat("al_is_pair(", scrut, ")"), c0, c1]
        };
        xar_fmt_bin_chain(parts, "&&", "  ", 92)
    }
}

/// Compile a `(vec ...)` match pattern into a C++20 `al_is_vec` + length check conjoined with element predicates.
pub fn xar_cpp_pat_vec(pats: Val, idx: Val, n: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        let hdr = concat("al_is_vec(", scrut, ") && (al_len(", scrut, ") == ", xar_cpp_int_lit(n), ")");
        concat("(", string_join(cons(hdr, reverse(acc)), " && "), ")")
    } else {
        xar_cpp_pat_vec(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, cons(
            xar_cpp_pat_cond(head(pats), concat("al_at_c<", idx.to_string(), ">(", scrut, ")"), env, stbl),
            acc
        ))
    }
}

/// Check whether a C++20 scrutinee variable has a known static struct type matching `sname`.
pub fn xar_cpp_scrut_is_struct_p(scrut: Val, sname: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else {
        let lt = stbl.get(concat("__cpp_ltype_", scrut));
        if stringp(lt) {
            if (lt == sname) {
                true
            } else {
                (if (lt.len() > sname.len()) { string_eq_at(lt, 0, concat(sname, "<")) } else { None })
            }
        } else {
            None
        }
    }
}

/// Check whether a C++20 scrutinee variable has a known static `std::variant` ADT type owning variant `hn`.
pub fn xar_cpp_scrut_is_variant_p(scrut: Val, hn: Val, env: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else {
        let (ak, _bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
        let adt_tname = (if ak.is_none() { None } else { stbl.get(concat("__cpp_vowner_", ak)) });
        let lt = stbl.get(concat("__cpp_ltype_", scrut));
        if stringp(adt_tname) {
            if stringp(lt) {
                if (!(stbl.contains_key(concat("__cpp_single_", ak)))) {
                    xar_cpp_type_matches_p(lt, adt_tname)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Check whether an ADT variant belongs to a single-variant same-name ADT emitted as a concrete C++20 struct.
pub fn xar_cpp_single_adt_p(hn: Val, env: Val, stbl: Val) -> Val {
    let (ak, _bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
    ((!ak.is_none()) && ((!stbl.is_none()) && stbl.contains_key(concat("__cpp_single_", ak))))
}

/// Resolve the C++20 struct/variant type name for a `match` pattern, propagating generic `<T>` arguments from scrutinee (or leaving bare template name for `al_get_if<V>`).
pub fn xar_cpp_pat_struct_name(hn: Val, scrut: Val, env: Val, stbl: Val, kw: Val) -> Val {
    let vname0 = xar_cpp_adt_vname(hn, env, stbl, kw);
    let (ak, _bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
    let adt_tname = if ((!ak.is_none()) && (!stbl.is_none())) {
        stbl.get(concat("__cpp_vgeneric_", ak))
    } else {
        None
    };
    let lt = (if stbl.is_none() { None } else { stbl.get(concat("__cpp_ltype_", scrut)) });
    let targs = if ((!adt_tname.is_none()) && stringp(lt)) {
        xar_cpp_extract_targs_any(lt, adt_tname)
    } else {
        ""
    };
    concat(vname0, targs)
}

/// Format a C++20 field access over a pointer `v->field` or value `v.field`.
pub fn xar_cpp_field_access(base: Val, is_ptr: Val, raw_field: Val, kw: Val) -> Val {
    concat(base, (if al_truthy(is_ptr) { "->" } else { "." }), xar_cpp_sanitize_ident(raw_field, kw))
}

/// Test whether field `raw-field` on struct/variant `hn` was boxed in `AlBox<T>` during prescan.
pub fn xar_cpp_pat_field_boxed_p(hn: Val, raw_field: Val, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() || hn.is_none()) {
        None
    } else {
        let bx = stbl.get("__cpp_acc_boxed");
        if bx.is_none() {
            None
        } else {
            let flow = string_downcase(raw_field);
            let cm = xar_env_curmod(env);
            let (tmod, mem) = xar_resolve_mod_sym(hn, true, env, stbl);
            let base = if (!tmod.is_none()) {
                concat(tmod, "/", string_downcase(mem), "-", flow)
            } else {
                concat(string_downcase(hn), "-", flow)
            };
            let cm_key = (if ((!tmod.is_none()) || cm.is_none()) { None } else { concat(cm, "/", base) });
            (bx.contains_key(base) || ((!cm_key.is_none()) && bx.contains_key(cm_key)))
        }
    }
}

/// Compile struct/ADT pattern sub-patterns into C++20 field predicates over a bound pointer or direct struct.
pub fn xar_cpp_pat_struct_fields_direct(fields: Val, args: Val, base: Val, is_ptr: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        reverse(acc)
    } else {
        let facc = xar_cpp_field_access(base, is_ptr, head(fields).to_string(), xar_cpp_stbl_kw(stbl));
        let sub = xar_cpp_pat_cond(head(args), facc, env, stbl);
        xar_cpp_pat_struct_fields_direct(tail(fields), tail(args), base, is_ptr, env, stbl, (if (sub == "true") { acc } else { cons(sub, acc) }))
    }
}

/// Compile a nested struct/ADT variant pattern into a C++20 `al_get_if<T>` predicate conjoined with field predicates.
pub fn xar_cpp_pat_struct(hn: Val, fields: Val, args: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_cpp_stbl_kw(stbl);
    let sname = xar_cpp_pat_struct_name(hn, scrut, env, stbl, kw);
    let is_single = xar_cpp_single_adt_p(hn, env, stbl);
    let direct = (if al_truthy(is_single) { xar_cpp_scrut_is_struct_p(scrut, sname, stbl) } else { None });
    let use_std = xar_cpp_scrut_is_variant_p(scrut, hn, env, stbl);
    let get_expr = if al_truthy(use_std) {
        concat("std::get_if<", sname, ">(&", scrut, ")")
    } else {
        concat("al_get_if<", sname, ">(", scrut, ")")
    };
    let hdr = (if al_truthy(direct) { "true" } else { concat("(", get_expr, " != nullptr)") });
    let base = (if al_truthy(direct) { scrut } else { concat("(*", get_expr, ")") });
    let subs = xar_cpp_pat_struct_fields_direct(fields, args, base, None, env, stbl, None);
    if subs.is_none() {
        hdr
    } else if al_truthy(direct) {
        if tail(subs).is_none() {
            head(subs)
        } else {
            concat("(", string_join(subs, " && "), ")")
        }
    } else {
        concat("(", string_join(cons(hdr, subs), " && "), ")")
    }
}

/// Compile a quoted literal pattern into a C++20 equality test.
pub fn xar_cpp_pat_quote_eq(q: Val, scrut: Val) -> Val {
    if q.is_none() {
        concat("al_is_null(", scrut, ")")
    } else if al_eq(q, true) {
        concat("al_eq(", scrut, ", true)")
    } else if (numberp(q) || al_truthy(xar_finite_f64_p(q)) || stringp(q) || symbolp(q)) {
        concat("al_eq(", scrut, ", ", xar_cpp_render_quote(q), ")")
    } else {
        concat("al_equal(", scrut, ", ", xar_cpp_render_quote(q), ")")
    }
}

/// Compile a single Alien `match` pattern into a C++20 boolean predicate expression over `scrut`, using `al_eq` for literal arms.
pub fn xar_cpp_pat_cond(pat: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    let null_fn = if ((!stbl.is_none()) && al_truthy(stbl.get(concat("__cpp_is_list_", scrut)))) {
        "al_list_empty("
    } else {
        "al_is_null("
    };
    if pat.is_none() {
        concat(null_fn, scrut, ")")
    } else if al_eq(pat, true) {
        concat("al_eq(", scrut, ", true)")
    } else if numberp(pat) {
        concat("al_eq(", scrut, ", ", xar_cpp_int_lit(pat), ")")
    } else if f64p(pat) {
        if al_truthy(xar_finite_f64_p(pat)) {
            concat("al_eq(", scrut, ", ", xar_cpp_f64_lit(pat), ")")
        } else {
            concat("al_equal(", scrut, ", ", xar_cpp_f64_lit(pat), ")")
        }
    } else if stringp(pat) {
        concat("al_equal(", scrut, ", ", xar_cpp_escape_str(pat), ")")
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if (nm == "nil") {
            concat(null_fn, scrut, ")")
        } else if (nm == "t") {
            concat("al_eq(", scrut, ", true)")
        } else if al_truthy(xar_cpp_keyword_sym_p(nm)) {
            concat("al_eq(", scrut, ", al_sym(", xar_cpp_escape_str(nm), "))")
        } else if al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)) {
            xar_cpp_pat_struct(nm, None, None, scrut, env, stbl)
        } else {
            "true"
        }
    } else if (!pairp(pat)) {
        "true"
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("quote"))) {
        if head(tail(pat)).is_none() {
            concat(null_fn, scrut, ")")
        } else {
            xar_cpp_pat_quote_eq(head(tail(pat)), scrut)
        }
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit"))) {
        concat("al_equal(", scrut, ", ", xar_cpp_render_quote(pat), ")")
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            xar_cpp_pat_or(args, scrut, env, stbl, None)
        } else if (hn == "cons") {
            if (xar_proper_list_len(args) == 2) {
                concat("(al_is_pair(", scrut, ") && ", xar_cpp_pat_cond(head(args), concat("al_head(", scrut, ")"), env, stbl), " && ", xar_cpp_pat_cond(head(tail(args)), concat("al_tail(", scrut, ")"), env, stbl), ")")
            } else {
                "false"
            }
        } else if (hn == "list") {
            xar_cpp_pat_list(args, scrut, env, stbl)
        } else if (hn == "vec") {
            xar_cpp_pat_vec(args, 0, xar_proper_list_len(args), scrut, env, stbl, None)
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            xar_cpp_pat_struct(hn, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl)
        } else {
            "false"
        }
    } else {
        "false"
    }
}

/// Collect pattern variable bindings from a `(list ...)` pattern by walking nested `al_head`/`al_tail` accessors.
pub fn xar_cpp_pat_collect_list_binds(pats: Val, access: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else {
        xar_cpp_pat_collect_list_binds(tail(pats), concat("al_tail(", access, ")"), env, stbl, xar_cpp_pat_collect_binds(head(pats), concat("al_head(", access, ")"), env, stbl, acc))
    }
}

/// Collect pattern variable bindings from a `(vec ...)` pattern using indexed `al_at_c<idx>(scrut)` accessors.
pub fn xar_cpp_pat_collect_vec_binds(pats: Val, idx: Val, access: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else {
        xar_cpp_pat_collect_vec_binds(tail(pats), al_wrap((idx + 1)), access, env, stbl, xar_cpp_pat_collect_binds(head(pats), concat("al_at_c<", idx.to_string(), ">(", access, ")"), env, stbl, acc))
    }
}

/// Collect pattern variable bindings from struct/ADT fields over a bound pointer (`v->f`) or value (`v.f`), marking boxed fields.
pub fn xar_cpp_pat_collect_struct_binds_direct(hn: Val, fields: Val, args: Val, base: Val, is_ptr: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        acc
    } else {
        let fraw = head(fields).to_string();
        let facc = xar_cpp_field_access(base, is_ptr, fraw, xar_cpp_stbl_kw(stbl));
        let p = head(args);
        let acc2 = if (symbolp(p) &&
                (!(p.to_string() == "_")) &&
                (!(p.to_string() == "nil")) &&
                (!(p.to_string() == "t")) &&
                (!al_truthy(xar_cpp_keyword_sym_p(p.to_string()))) &&
                (!(al_truthy(xar_adt_zero_field_in_p(p, env, stbl))))) {
            cons(vec![p, facc, xar_cpp_pat_field_boxed_p(hn, fraw, env, stbl)], acc)
        } else {
            xar_cpp_pat_collect_binds(p, facc, env, stbl, acc)
        };
        xar_cpp_pat_collect_struct_binds_direct(hn, tail(fields), tail(args), base, is_ptr, env, stbl, acc2)
    }
}

/// Walk a `match` pattern and accumulate `#(var access-expr is-boxed)` triples for every non-wildcard pattern variable.
pub fn xar_cpp_pat_collect_binds(pat: Val, access: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if ((nm == "_") ||
            (nm == "nil") ||
            (nm == "t") ||
            al_truthy(xar_cpp_keyword_sym_p(nm)) ||
            al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))) {
            acc
        } else {
            cons(vec![pat, access, None], acc)
        }
    } else if (!pairp(pat)) {
        acc
    } else if (symbolp(head(pat)) &&
        (al_eq(head(pat), sym("quote")) ||
            al_eq(head(pat), sym("__xa_vec_lit")) ||
            al_eq(head(pat), sym("or")))) {
        acc
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if ((hn == "cons") && (xar_proper_list_len(args) == 2)) {
            xar_cpp_pat_collect_binds(head(tail(args)), concat("al_tail(", access, ")"), env, stbl, xar_cpp_pat_collect_binds(head(args), concat("al_head(", access, ")"), env, stbl, acc))
        } else if (hn == "list") {
            xar_cpp_pat_collect_list_binds(args, access, env, stbl, acc)
        } else if (hn == "vec") {
            xar_cpp_pat_collect_vec_binds(args, 0, access, env, stbl, acc)
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            let sname = xar_cpp_pat_struct_name(hn, access, env, stbl, xar_cpp_stbl_kw(stbl));
            let is_single = xar_cpp_single_adt_p(hn, env, stbl);
            let direct = (if al_truthy(is_single) { xar_cpp_scrut_is_struct_p(access, sname, stbl) } else { None });
            let use_std = xar_cpp_scrut_is_variant_p(access, hn, env, stbl);
            let base = (if al_truthy(direct) { access } else { (if al_truthy(use_std) { concat("(*std::get_if<", sname, ">(&", access, "))") } else { concat("(*al_get_if<", sname, ">(", access, "))") }) });
            xar_cpp_pat_collect_struct_binds_direct(hn, xar_stbl_get_fields_in(hn, env, stbl), args, base, None, env, stbl, acc)
        } else {
            acc
        }
    } else {
        acc
    }
}

/// Test whether raw symbol name starts with `_` (intentional unused binder convention) so C++20 emits `[[maybe_unused]]`.
pub fn xar_cpp_under_prefixed_p(sym_2: Val) -> Val {
    if symbolp(sym_2) {
        {
            let s = sym_2.to_string();
            ((s.len() > 1) && (al_at(s, 0) == 95))
        }
    } else {
        None
    }
}

/// Emit pattern variable bindings for a C++20 `match` arm, unwrapping `AlBox<std::variant<...>>` via `al_unbox` and respecting `setq` mutability and `[[maybe_unused]]`.
pub fn xar_cpp_emit_pat_binds(bnds: Val, lvl: Val, env: Val, stbl: Val, body_refs: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (env, stbl, bytes_concat(reverse(acc)))
    } else {
        let b = head(bnds);
        let sym_2 = al_at(b, 0);
        let rhs0 = al_at(b, 1);
        let is_box = al_at(b, 2);
        let rhs = (if al_truthy(is_box) { concat("al_unbox(", rhs0, ")") } else { rhs0 });
        let pad = xar_cpp_indent(lvl);
        let is_mut = xar_cpp_sym_mut_in_p(sym_2, stbl);
        let is_unused = al_or(
            xar_cpp_under_prefixed_p(sym_2),
            || ((!body_refs.is_none()) && (symbolp(sym_2) && (!body_refs.contains_key(sym_2.to_string()))))
        );
        let mu_pfx = (if al_truthy(is_unused) { "[[maybe_unused]] " } else { "" });
        let c_pfx = (if al_truthy(is_mut) { "" } else { "const " });
        let (nm, env2) = xar_cpp_env_alloc(sym_2, env);
        let stbl2 = if (al_truthy(is_box) && (!stbl.is_none())) {
            map_put(stbl, concat("__cpp_ltype_", nm), "AlBox<>")
        } else {
            stbl
        };
        xar_cpp_emit_pat_binds(tail(bnds), lvl, env2, stbl2, body_refs, cons(concat(pad, mu_pfx, c_pfx, "auto ", nm, " = ", rhs, ";\n"), acc))
    }
}

/// Inspect whether a top-level `match` pattern is a direct struct or ADT variant pattern for `std::get_if`/`al_get_if`.
pub fn xar_cpp_match_struct_pat_info(pat: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_cpp_stbl_kw(stbl);
    if (symbolp(pat) && al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))) {
        let hn = pat.to_string();
        let sname = xar_cpp_pat_struct_name(hn, scrut, env, stbl, kw);
        let is_single = xar_cpp_single_adt_p(hn, env, stbl);
        let direct = (if al_truthy(is_single) { xar_cpp_scrut_is_struct_p(scrut, sname, stbl) } else { None });
        let use_std = xar_cpp_scrut_is_variant_p(scrut, hn, env, stbl);
        (true, hn, sname, None, None, direct, use_std)
    } else if (pairp(pat) &&
        symbolp(head(pat)) &&
        al_truthy(xar_stbl_has_in_p(head(pat).to_string(), env, stbl))) {
        let hn = head(pat).to_string();
        let sname = xar_cpp_pat_struct_name(hn, scrut, env, stbl, kw);
        let fields = xar_stbl_get_fields_in(hn, env, stbl);
        let is_single = xar_cpp_single_adt_p(hn, env, stbl);
        let direct = (if al_truthy(is_single) { xar_cpp_scrut_is_struct_p(scrut, sname, stbl) } else { None });
        let use_std = xar_cpp_scrut_is_variant_p(scrut, hn, env, stbl);
        (true, hn, sname, fields, tail(pat), direct, use_std)
    } else {
        (None, None, None, None, None, None, None)
    }
}

/// Non-truncating whitespace flattener for inline C++20 guard lambdas that preserves spaces inside string literals.
pub fn xar_cpp_flatten_ws_loop(s: Val, i: Val, n: Val, seg: Val, in_str: Val, esc: Val, in_ws: Val, acc: Val) -> Val {
    if (i >= n) {
        let acc2 = if ((!al_truthy(in_ws)) && (i > seg)) {
            cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        let acc3 = (if (pairp(acc2) && (head(acc2) == " ")) { tail(acc2) } else { acc2 });
        bytes_concat(reverse(acc3))
    } else {
        let cc = al_at(s, i);
        if al_truthy(in_str) {
            if al_truthy(esc) {
                xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, seg, true, None, None, acc)
            } else if (cc == 92) {
                xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, seg, true, true, None, acc)
            } else if (cc == 34) {
                xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, seg, None, None, None, acc)
            } else {
                xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, seg, true, None, None, acc)
            }
        } else if (cc == 34) {
            xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, seg, true, None, None, acc)
        } else if ((cc == 10) || (cc == 13)) {
            let acc2 = if ((!al_truthy(in_ws)) && (i > seg)) {
                cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            let acc3 = (if (al_truthy(in_ws) || acc2.is_none()) { acc2 } else { cons(" ", acc2) });
            xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), None, None, true, acc3)
        } else if (al_truthy(in_ws) && ((cc == 32) || (cc == 9))) {
            xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), None, None, true, acc)
        } else {
            xar_cpp_flatten_ws_loop(s, al_wrap((i + 1)), n, (if al_truthy(in_ws) { i } else { seg }), None, None, None, acc)
        }
    }
}

/// Flatten multi-line C++20 statements onto a single line without any length truncation.
pub fn xar_cpp_flatten_ws(s: Val) -> Val {
    xar_cpp_flatten_ws_loop(s, 0, s.len(), 0, None, None, true, None)
}

/// Render a `:when` guard expression with pattern bindings available inside a non-truncating C++20 IIFE predicate.
pub fn xar_cpp_render_guard_with_binds(guard: Val, bnds: Val, env: Val, stbl: Val) -> Val {
    if bnds.is_none() {
        xar_cpp_render_cond(guard, env, stbl)
    } else {
        let grefs = xar_cpp_collect_form_refs(guard, HashMap::new());
        let cap = xar_cpp_cap_ref(stbl);
        let stbl_in = xar_cpp_stbl_in_fn(stbl);
        let (env2, stbl2, bnd_s) = xar_cpp_emit_pat_binds(bnds, 0, env, stbl_in, grefs, None);
        let gstr = xar_cpp_render_cond(guard, env2, stbl2);
        concat(cap, "() -> bool { ", xar_cpp_flatten_ws(bnd_s), " return ", gstr, "; }()")
    }
}

/// Emit a C++20 fallback statement when a `match`, `cond`, or `if` block ends without matching in return mode.
pub fn xar_cpp_emit_nil_fallback(mode: Val, lvl: Val, env: Val, stbl: Val, _multi_ret: Val) -> Val {
    let pad = xar_cpp_indent(lvl);
    let rty0 = (if stbl.is_none() { None } else { stbl.get("__cpp_cur_ret_ty") });
    let rty = xar_cpp_resolve_alias(rty0, env, stbl);
    if (mode == "void") {
        ""
    } else if (stringp(rty) && al_truthy(string_eq_at(rty, 0, "std::optional<"))) {
        concat(pad, "return std::nullopt;\n")
    } else if (stringp(rty) && (rty == "bool")) {
        concat(pad, "return false;\n")
    } else if (mode == "ret-typed") {
        concat(pad, "return {};\n")
    } else {
        concat(pad, "return nullptr;\n")
    }
}

/// Emit C++20 `if` arms for expanded alternatives of a guarded `(or ...)` pattern.
pub fn xar_cpp_render_match_or_guarded(scrut: Val, alts: Val, guard: Val, body: Val, rem: Val, mode: Val, lvl: Val, env: Val, stbl: Val, first: Val, is_adt: Val, multi_ret: Val, done_var: Val, prev_conds: Val, acc: Val) -> Val {
    if alts.is_none() {
        let acc2 = (if al_truthy(first) { acc } else { cons(concat(xar_cpp_indent(lvl), "}\n"), acc) });
        xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, acc2)
    } else {
        let pat = head(alts);
        let is_wild = if al_eq(pat, sym("_")) {
            true
        } else {
            (if al_truthy(is_adt) { al_eq(pat, true) } else { None })
        };
        let cond_base = (if al_truthy(is_wild) { "true" } else { xar_cpp_pat_cond(pat, scrut, env, stbl) });
        let base_true = (cond_base == "true");
        let pad = xar_cpp_indent(lvl);
        let bnds = if al_truthy(is_wild) {
            None
        } else {
            reverse(xar_cpp_pat_collect_binds(pat, scrut, env, stbl, None))
        };
        let brefs = xar_cpp_collect_form_refs(body, HashMap::new());
        let (env2, stbl2, bnd_s) = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, stbl, brefs, None);
        let gstr = xar_cpp_render_guard_with_binds(guard, bnds, env, stbl);
        let c1 = (if al_truthy(base_true) { gstr } else { concat(cond_base, " && ", gstr) });
        let c2 = xar_prepend_prev_negs(prev_conds, c1, "go");
        let c3 = (if done_var.is_none() { c2 } else { concat("!", done_var, " && (", c2, ")") });
        let cond_s = xar_indent_cont(c3, pad);
        let mark = if done_var.is_none() {
            ""
        } else {
            concat(xar_cpp_indent(al_wrap((lvl + 1))), done_var, " = true;\n")
        };
        let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl2, multi_ret, None);
        let hdr = concat(pad, (if al_truthy(first) { "if (" } else { "} else if (" }), cond_s, ") {\n");
        xar_cpp_render_match_or_guarded(scrut, tail(alts), guard, body, rem, mode, lvl, env, stbl, None, is_adt, multi_ret, done_var, cons(cond_base, prev_conds), cons(bstr, cons(mark, cons(bnd_s, cons(hdr, acc)))))
    }
}

/// Check whether any clause in a `match` clause list carries a `:when` guard (used to add `done` flag in void mode).
pub fn xar_cpp_match_has_guard_p(clauses: Val) -> Val {
    if clauses.is_none() {
        None
    } else if (!pairp(head(clauses))) {
        xar_cpp_match_has_guard_p(tail(clauses))
    } else {
        let (_p, has_g, _g, _b) = xar_split_match_clause(head(clauses));
        if al_truthy(has_g) {
            true
        } else {
            xar_cpp_match_has_guard_p(tail(clauses))
        }
    }
}

/// Emit sequential C++20 `if` blocks for `match` clauses using `std::get_if<...>(&scrut)` / `al_get_if<...>(scrut)`.
pub fn xar_cpp_render_match_clauses_loop(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_adt: Val, multi_ret: Val, done_var: Val, acc: Val) -> Val {
    if clauses.is_none() {
        bytes_concat(reverse(cons(xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret), acc)))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let body = (if raw_body.is_none() { vec![None] } else { raw_body });
            if al_truthy(xar_pat_has_or_binds_in_p(pat, env, stbl)) {
                let alts = xar_pat_expand_ors_in(pat, env, stbl);
                if al_truthy(has_g) {
                    xar_cpp_render_match_or_guarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, true, is_adt, multi_ret, done_var, None, acc)
                } else {
                    xar_cpp_render_match_clauses_loop(scrut, xar_or_plain_clauses(alts, body, rem), mode, lvl, env, stbl, is_adt, multi_ret, done_var, acc)
                }
            } else {
                let is_wild = if al_eq(pat, sym("_")) {
                    true
                } else {
                    (if al_truthy(is_adt) { al_eq(pat, true) } else { None })
                };
                let pad = xar_cpp_indent(lvl);
                let pad1 = xar_cpp_indent(al_wrap((lvl + 1)));
                let pad2 = xar_cpp_indent(al_wrap((lvl + 2)));
                let mark1 = (if done_var.is_none() { "" } else { concat(pad1, done_var, " = true;\n") });
                let mark2 = (if done_var.is_none() { "" } else { concat(pad2, done_var, " = true;\n") });
                let done_pfx = (if done_var.is_none() { "" } else { concat("!", done_var, " && ") });
                let brefs = (if al_truthy(is_wild) { HashMap::new() } else { (if al_truthy(has_g) { xar_cpp_collect_form_refs(guard, xar_cpp_collect_form_refs(body, HashMap::new())) } else { xar_cpp_collect_form_refs(body, HashMap::new()) }) });
                let (is_sp, sp_hn, sname, fields, pargs, direct, use_std) = if al_truthy(is_wild) {
    (None, None, None, None, None, None, None)
} else {
    xar_cpp_match_struct_pat_info(pat, scrut, env, stbl)
};
                if al_truthy(is_sp) {
                    if al_truthy(direct) {
                        let sub_conds = xar_cpp_pat_struct_fields_direct(fields, pargs, scrut, None, env, stbl, None);
                        let bnds = reverse(xar_cpp_pat_collect_struct_binds_direct(sp_hn, fields, pargs, scrut, None, env, stbl, None));
                        if (sub_conds.is_none() && (!al_truthy(has_g)) && done_var.is_none()) {
                            let (env2, stbl2, bs0) = xar_cpp_emit_pat_binds(bnds, lvl, env, stbl, brefs, None);
                            let b0 = xar_cpp_render_stmts(body, mode, lvl, env2, stbl2, multi_ret, None);
                            bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                        } else {
                            let sub_c = (if sub_conds.is_none() { "true" } else { string_join(sub_conds, " && ") });
                            let full_c = (if done_var.is_none() { sub_c } else { (if (sub_c == "true") { concat("!", done_var) } else { concat("!", done_var, " && (", sub_c, ")") }) });
                            let (env2, stbl2, bnd_s) = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, stbl, brefs, None);
                            let inner = if al_truthy(has_g) {
                                {
                                    let gstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(guard, env2, stbl2)), pad1);
                                    let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 2)), env2, stbl2, multi_ret, None);
                                    concat(bnd_s, pad1, "if (", gstr, ") {\n", mark2, bstr, pad1, "}\n")
                                }
                            } else {
                                concat(bnd_s, mark1, xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl2, multi_ret, None))
                            };
                            let blk = concat(pad, "if (", xar_indent_cont(full_c, pad), ") {\n", inner, pad, "}\n");
                            xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, cons(blk, acc))
                        }
                    } else {
                        let (sv, env_s) = xar_cpp_env_alloc(sym("xar_v"), env);
                        let get_call = if al_truthy(use_std) {
                            concat("std::get_if<", sname, ">(&", scrut, ")")
                        } else {
                            concat("al_get_if<", sname, ">(", scrut, ")")
                        };
                        let sub_conds = xar_cpp_pat_struct_fields_direct(fields, pargs, sv, true, env, stbl, None);
                        let bnds = reverse(xar_cpp_pat_collect_struct_binds_direct(sp_hn, fields, pargs, sv, true, env, stbl, None));
                        let need_void = (sub_conds.is_none() && bnds.is_none());
                        let cond_tail = (if (done_var.is_none() && sub_conds.is_none()) { "" } else { (if sub_conds.is_none() { concat("; !", done_var, " && ", sv, " != nullptr") } else { concat("; ", done_pfx, sv, " != nullptr && ", if tail(sub_conds).is_none() {
                            head(sub_conds)
                        } else {
                            concat("(", string_join(sub_conds, " && "), ")")
                        }) }) });
                        let hdr = concat(pad, "if (const auto* ", sv, " = ", get_call, cond_tail, ") {\n");
                        let (env2, stbl2, bnd_s) = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env_s, stbl, brefs, None);
                        let vvoid = (if al_truthy(need_void) { concat(pad1, "(void)", sv, ";\n") } else { "" });
                        let inner = if al_truthy(has_g) {
                            {
                                let gstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(guard, env2, stbl2)), pad1);
                                let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 2)), env2, stbl2, multi_ret, None);
                                concat(vvoid, bnd_s, pad1, "if (", gstr, ") {\n", mark2, bstr, pad1, "}\n")
                            }
                        } else {
                            concat(vvoid, bnd_s, mark1, xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl2, multi_ret, None))
                        };
                        let blk = concat(hdr, inner, pad, "}\n");
                        xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, cons(blk, acc))
                    }
                } else {
                    let cond_base = (if al_truthy(is_wild) { "true" } else { xar_cpp_pat_cond(pat, scrut, env, stbl) });
                    let base_true = (cond_base == "true");
                    let bnds = if al_truthy(is_wild) {
                        None
                    } else {
                        reverse(xar_cpp_pat_collect_binds(pat, scrut, env, stbl, None))
                    };
                    if (al_truthy(base_true) && (!al_truthy(has_g)) && done_var.is_none()) {
                        let (env2, stbl2, bs0) = xar_cpp_emit_pat_binds(bnds, lvl, env, stbl, brefs, None);
                        let b0 = xar_cpp_render_stmts(body, mode, lvl, env2, stbl2, multi_ret, None);
                        bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                    } else if (al_truthy(base_true) && (!al_truthy(has_g))) {
                        let (env2, stbl2, bnd_s) = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, stbl, brefs, None);
                        let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl2, multi_ret, None);
                        let blk = concat(pad, "if (!", done_var, ") {\n", bnd_s, mark1, bstr, pad, "}\n");
                        bytes_concat(reverse(cons(blk, acc)))
                    } else if al_truthy(base_true) {
                        let (env2, stbl2, bnd_s) = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, stbl, brefs, None);
                        let gstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(guard, env2, stbl2)), pad1);
                        let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 2)), env2, stbl2, multi_ret, None);
                        let blk = if done_var.is_none() {
                            concat(pad, "{\n", bnd_s, pad1, "if (", gstr, ") {\n", bstr, pad1, "}\n", pad, "}\n")
                        } else {
                            concat(pad, "if (!", done_var, ") {\n", bnd_s, pad1, "if (", gstr, ") {\n", mark2, bstr, pad1, "}\n", pad, "}\n")
                        };
                        xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, cons(blk, acc))
                    } else {
                        let full_c = (if done_var.is_none() { cond_base } else { concat("!", done_var, " && (", cond_base, ")") });
                        let (env2, stbl2, bnd_s) = xar_cpp_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, stbl, brefs, None);
                        let inner = if al_truthy(has_g) {
                            {
                                let gstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(guard, env2, stbl2)), pad1);
                                let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 2)), env2, stbl2, multi_ret, None);
                                concat(bnd_s, pad1, "if (", gstr, ") {\n", mark2, bstr, pad1, "}\n")
                            }
                        } else {
                            concat(bnd_s, mark1, xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl2, multi_ret, None))
                        };
                        let blk = concat(pad, "if (", xar_indent_cont(xar_cpp_strip_outer_parens(full_c), pad), ") {\n", inner, pad, "}\n");
                        xar_cpp_render_match_clauses_loop(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, done_var, cons(blk, acc))
                    }
                }
            }
        }
    }
}

/// Emit all clauses for a C++20 `match` statement, introducing a `done` flag when in void mode.
pub fn xar_cpp_render_match_clauses(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_adt: Val, multi_ret: Val) -> Val {
    if ((mode == "void") && (pairp(tail(clauses)) || al_truthy(xar_cpp_match_has_guard_p(clauses)))) {
        let (dv, env2) = xar_cpp_env_alloc(sym("xar_mdone"), env);
        concat(xar_cpp_indent(lvl), "bool ", dv, " = false;\n", xar_cpp_render_match_clauses_loop(scrut, clauses, mode, lvl, env2, stbl, is_adt, multi_ret, dv, None))
    } else {
        xar_cpp_render_match_clauses_loop(scrut, clauses, mode, lvl, env, stbl, is_adt, multi_ret, None, None)
    }
}

/// Pre-scan an AST body once to collect every `(setq sym ...)` target symbol string into a HAMT map for O(1) mutability checks.
pub fn xar_cpp_collect_muts(forms: Val, acc: Val) -> Val {
    if (!pairp(forms)) {
        acc
    } else {
        let a = head(forms);
        if symbolp(a) {
            if (al_eq(a, sym("quote")) || al_eq(a, sym("quasiquote"))) {
                acc
            } else if (al_eq(a, sym("setq")) && pairp(tail(forms)) && symbolp(head(tail(forms)))) {
                let s = head(tail(forms)).to_string();
                let acc1 = (if acc.contains_key(s) { acc } else { map_put(acc, s, true) });
                xar_cpp_collect_muts(tail(tail(forms)), acc1)
            } else {
                xar_cpp_collect_muts(tail(forms), acc)
            }
        } else if pairp(a) {
            xar_cpp_collect_muts(tail(forms), xar_cpp_collect_muts(a, acc))
        } else {
            xar_cpp_collect_muts(tail(forms), acc)
        }
    }
}

/// O(1) mutability lookup against the function body's pre-scanned `setq` target map stored in `stbl`.
pub fn xar_cpp_sym_mut_in_p(sym_2: Val, stbl: Val) -> Val {
    if symbolp(sym_2) {
        if (!stbl.is_none()) {
            {
                let m = stbl.get("__cpp_muts");
                ((!m.is_none()) && m.contains_key(sym_2.to_string()))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Emit a rendered C++20 expression as a `return expr;` statement or a void statement.
pub fn xar_cpp_emit_ret_str(s: Val, mode: Val, lvl: Val, _multi_ret: Val) -> Val {
    let pad = xar_cpp_indent(lvl);
    let s2 = xar_indent_cont(s, pad);
    if (mode == "void") {
        concat(pad, "(void)(", s2, ");\n")
    } else {
        concat(pad, "return ", s2, ";\n")
    }
}

/// Format a single C++20 local binding, widening mutable `nullptr` to `AlVal` and marking `_`-prefixed bindings `[[maybe_unused]]`.
pub fn xar_cpp_emit_let_line(nm: Val, rstr: Val, ty_s: Val, is_mut: Val, is_u: Val, is_unused: Val, pad: Val) -> Val {
    let r2 = xar_indent_cont(rstr, pad);
    let mu_pfx = (if al_truthy(is_unused) { "[[maybe_unused]] " } else { "" });
    let c_pfx = (if al_truthy(is_mut) { "" } else { "const " });
    let ucmt = (if al_truthy(is_u) { " // !unique" } else { "" });
    if (nm == "_") {
        concat(pad, "(void)(", r2, ");", ucmt, "\n")
    } else if (!ty_s.is_none()) {
        concat(pad, mu_pfx, c_pfx, ty_s, " ", nm, " = ", r2, ";", ucmt, "\n")
    } else if (al_truthy(is_mut) && (rstr == "nullptr")) {
        concat(pad, mu_pfx, "AlVal ", nm, " = nullptr;", ucmt, "\n")
    } else {
        concat(pad, mu_pfx, c_pfx, "auto ", nm, " = ", r2, ";", ucmt, "\n")
    }
}

/// Check whether an expression is a call to a prescanned `-> (? T)` function so unannotated `let` bindings track `std::optional<>` for narrowing.
pub fn xar_cpp_expr_is_opt_call_p(e: Val, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() || (!(pairp(e) && symbolp(head(e))))) {
        None
    } else {
        let ofns = stbl.get("__cpp_fn_opt");
        if ofns.is_none() {
            None
        } else {
            let hn = head(e).to_string();
            let cm = xar_env_curmod(env);
            let low = string_downcase(hn);
            (((!cm.is_none()) && ofns.contains_key(concat(cm, "/", low))) || ofns.contains_key(low))
        }
    }
}

/// Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh C++20 names.
pub fn xar_cpp_let_prep_loop(bnds: Val, _body: Val, outer_env: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc), env, stbl)
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let ty_s = if al_truthy(has_ty) {
            xar_cpp_render_type(ty, xar_env_kw(env), outer_env, stbl)
        } else {
            None
        };
        let rstr = if (!ty_s.is_none()) {
            xar_cpp_render_typed_expr(rhs, ty_s, outer_env, stbl)
        } else {
            xar_cpp_render_expr(rhs, outer_env, stbl)
        };
        let is_mut = xar_cpp_sym_mut_in_p(sym_2, stbl);
        let is_u = (if al_truthy(has_ty) { xar_ty_is_unique_p(ty) } else { None });
        let is_unused = xar_cpp_under_prefixed_p(sym_2);
        let is_bx = (if ty_s.is_none() { xar_cpp_expr_is_boxed_p(rhs, outer_env, stbl) } else { None });
        let is_opt = if ty_s.is_none() {
            (if (!al_truthy(is_bx)) { xar_cpp_expr_is_opt_call_p(rhs, outer_env, stbl) } else { None })
        } else {
            None
        };
        let is_lst = if al_truthy(has_ty) {
            xar_cpp_alien_ty_is_list_p(ty, outer_env, stbl)
        } else {
            xar_cpp_expr_is_list_p(rhs, outer_env, stbl)
        };
        let (nm, env2) = xar_cpp_env_alloc_wild(sym_2, env);
        let stbl1 = (if ((!(nm == "_")) && stringp(ty_s) && (!stbl.is_none())) { map_put(stbl, concat("__cpp_ltype_", nm), ty_s) } else { (if ((!(nm == "_")) && al_truthy(is_bx) && (!stbl.is_none())) { map_put(stbl, concat("__cpp_ltype_", nm), "AlBox<>") } else { (if ((!(nm == "_")) && al_truthy(is_opt) && (!stbl.is_none())) { map_put(stbl, concat("__cpp_ltype_", nm), "std::optional<>") } else { stbl }) }) });
        let stbl2 = if ((!(nm == "_")) && al_truthy(is_lst) && (!stbl1.is_none())) {
            map_put(stbl1, concat("__cpp_is_list_", nm), true)
        } else {
            stbl1
        };
        xar_cpp_let_prep_loop(tail(bnds), _body, outer_env, env2, stbl2, cons(vec![nm, rstr, ty_s, is_mut, is_u, is_unused], acc))
    }
}

/// Emit prepared `let`/`par-let` variable declarations at the requested C++20 indentation level.
pub fn xar_cpp_emit_let_bnds(pbnds: Val, lvl: Val, acc: Val) -> Val {
    if pbnds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let b = head(pbnds);
        let line = xar_cpp_emit_let_line(al_at(b, 0), al_at(b, 1), al_at(b, 2), al_at(b, 3), al_at(b, 4), al_at(b, 5), xar_cpp_indent(lvl));
        xar_cpp_emit_let_bnds(tail(pbnds), lvl, cons(line, acc))
    }
}

/// Emit sequential `let*` bindings in C++20, extending the lexical scope and local type table after each binding.
pub fn xar_cpp_letstar_emit_loop(bnds: Val, _body: Val, lvl: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (env, stbl, bytes_concat(reverse(acc)))
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let ty_s = (if al_truthy(has_ty) { xar_cpp_render_type(ty, xar_env_kw(env), env, stbl) } else { None });
        let rstr = if (!ty_s.is_none()) {
            xar_cpp_render_typed_expr(rhs, ty_s, env, stbl)
        } else {
            xar_cpp_render_expr(rhs, env, stbl)
        };
        let is_mut = xar_cpp_sym_mut_in_p(sym_2, stbl);
        let is_u = (if al_truthy(has_ty) { xar_ty_is_unique_p(ty) } else { None });
        let is_unused = xar_cpp_under_prefixed_p(sym_2);
        let is_bx = (if ty_s.is_none() { xar_cpp_expr_is_boxed_p(rhs, env, stbl) } else { None });
        let is_opt = if ty_s.is_none() {
            (if (!al_truthy(is_bx)) { xar_cpp_expr_is_opt_call_p(rhs, env, stbl) } else { None })
        } else {
            None
        };
        let is_lst = if al_truthy(has_ty) {
            xar_cpp_alien_ty_is_list_p(ty, env, stbl)
        } else {
            xar_cpp_expr_is_list_p(rhs, env, stbl)
        };
        let (nm, env2) = xar_cpp_env_alloc_wild(sym_2, env);
        let stbl1 = (if ((!(nm == "_")) && stringp(ty_s) && (!stbl.is_none())) { map_put(stbl, concat("__cpp_ltype_", nm), ty_s) } else { (if ((!(nm == "_")) && al_truthy(is_bx) && (!stbl.is_none())) { map_put(stbl, concat("__cpp_ltype_", nm), "AlBox<>") } else { (if ((!(nm == "_")) && al_truthy(is_opt) && (!stbl.is_none())) { map_put(stbl, concat("__cpp_ltype_", nm), "std::optional<>") } else { stbl }) }) });
        let stbl2 = if ((!(nm == "_")) && al_truthy(is_lst) && (!stbl1.is_none())) {
            map_put(stbl1, concat("__cpp_is_list_", nm), true)
        } else {
            stbl1
        };
        let line = xar_cpp_emit_let_line(nm, rstr, ty_s, is_mut, is_u, is_unused, xar_cpp_indent(lvl));
        xar_cpp_letstar_emit_loop(tail(bnds), _body, lvl, env2, stbl2, cons(line, acc))
    }
}

/// Allocate unique C++20 target variable names for `mv-let`/`bind` structured bindings, tracking mutability and discarded `_` slots.
pub fn xar_cpp_mvlet_bind_loop(vars: Val, env: Val, stbl: Val, acc_n: Val, acc_m: Val, acc_u: Val, acc_disc: Val) -> Val {
    if vars.is_none() {
        (reverse(acc_n), reverse(acc_m), reverse(acc_u), reverse(acc_disc), env)
    } else {
        let (sym_2, _ht, _ty) = xar_split_let_lhs(head(vars));
        let is_wild = (symbolp(sym_2) && (sym_2.to_string() == "_"));
        let alloc_sym = (if al_truthy(is_wild) { sym("xar_unused") } else { sym_2 });
        let is_mut = (if (!al_truthy(is_wild)) { xar_cpp_sym_mut_in_p(sym_2, stbl) } else { None });
        let is_un = (if al_truthy(is_wild) { is_wild } else { xar_cpp_under_prefixed_p(sym_2) });
        let (nm, env2) = xar_cpp_env_alloc(alloc_sym, env);
        xar_cpp_mvlet_bind_loop(tail(vars), env2, stbl, cons(nm, acc_n), cons(is_mut, acc_m), cons(is_un, acc_u), (if al_truthy(is_wild) { cons(nm, acc_disc) } else { acc_disc }))
    }
}

/// Check whether any boolean in a list is truthy.
pub fn xar_cpp_any_true_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(head(xs)) {
        true
    } else {
        xar_cpp_any_true_p(tail(xs))
    }
}

/// Emit `(void)nm;` suppression lines for discarded `_` structured-binding slots so `-Werror=unused-variable` never triggers.
pub fn xar_cpp_emit_void_lines(nms: Val, pad: Val, acc: Val) -> Val {
    if nms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_cpp_emit_void_lines(tail(nms), pad, cons(concat(pad, "(void)", head(nms), ";\n"), acc))
    }
}

/// Emit individual `const auto v = e;` (or `auto v = e;`) bindings when `mv-let`/`bind` unpacks a direct `(values ...)` producer, evaluating any surplus values for side effects.
pub fn xar_cpp_emit_mvlet_direct(nms: Val, muts: Val, unuses: Val, vars: Val, exprs: Val, pad: Val, acc: Val) -> Val {
    if exprs.is_none() {
        bytes_concat(reverse(acc))
    } else if nms.is_none() {
        xar_cpp_emit_mvlet_direct(None, None, None, None, tail(exprs), pad, cons(concat(pad, "(void)(", xar_indent_cont(head(exprs), pad), ");\n"), acc))
    } else {
        let (sym_2, _ht, _ty) = xar_split_let_lhs(head(vars));
        let is_wild = (symbolp(sym_2) && (sym_2.to_string() == "_"));
        let e2 = xar_indent_cont(head(exprs), pad);
        let line = if al_truthy(is_wild) {
            concat(pad, "(void)(", e2, ");\n")
        } else {
            {
                let mu = (if al_truthy(head(unuses)) { "[[maybe_unused]] " } else { "" });
                let cp = (if al_truthy(head(muts)) { "" } else { "const " });
                if (al_truthy(head(muts)) && (head(exprs) == "nullptr")) {
                    concat(pad, mu, "AlVal ", head(nms), " = nullptr;\n")
                } else {
                    concat(pad, mu, cp, "auto ", head(nms), " = ", e2, ";\n")
                }
            }
        };
        xar_cpp_emit_mvlet_direct(tail(nms), tail(muts), tail(unuses), tail(vars), tail(exprs), pad, cons(line, acc))
    }
}

/// Test whether `prod` is a scalar literal that can never evaluate to a multi-value `std::tuple`.
pub fn xar_cpp_scalar_lit_p(prod: Val) -> Val {
    (prod.is_none() || (al_eq(prod, true) || (numberp(prod) || (f64p(prod) || stringp(prod)))))
}

/// Emit a C++20 `bind`/`mv-let` binding: 1-var `bind` unwraps `std::tuple` via `al_first_val` while passing scalars through, direct bindings for `(values ...)`, or structured binding with `setq` mutability.
pub fn xar_cpp_emit_mvlet(vars: Val, prod: Val, lvl: Val, env: Val, stbl: Val) -> Val {
    let pad = xar_cpp_indent(lvl);
    if (vars.is_none() || (!al_truthy(xar_proper_list_p(vars)))) {
        (env, stbl, xar_cpp_emit_ret_str(xar_cpp_render_expr(prod, env, stbl), "void", lvl, None))
    } else if tail(vars).is_none() {
        let (sym_2, has_ty, ty) = xar_split_let_lhs(head(vars));
        let ty_s = (if al_truthy(has_ty) { xar_cpp_render_type(ty, xar_env_kw(env), env, stbl) } else { None });
        let is_mut = xar_cpp_sym_mut_in_p(sym_2, stbl);
        let is_u = (if al_truthy(has_ty) { xar_ty_is_unique_p(ty) } else { None });
        let is_un = xar_cpp_under_prefixed_p(sym_2);
        let (nm, env2) = xar_cpp_env_alloc_wild(sym_2, env);
        let stbl2 = if ((!(nm == "_")) && stringp(ty_s) && (!stbl.is_none())) {
            map_put(stbl, concat("__cpp_ltype_", nm), ty_s)
        } else {
            stbl
        };
        if (pairp(prod) && symbolp(head(prod)) && al_eq(head(prod), sym("values"))) {
            let vargs = tail(prod);
            let e0 = (if pairp(vargs) { if (!ty_s.is_none()) {
                xar_cpp_render_typed_expr(head(vargs), ty_s, env, stbl)
            } else {
                xar_cpp_render_expr(head(vargs), env, stbl)
            } } else { (if (!ty_s.is_none()) { xar_cpp_render_typed_expr(None, ty_s, env, stbl) } else { "nullptr" }) });
            let extras = if (pairp(vargs) && pairp(tail(vargs))) {
                xar_cpp_emit_mvlet_direct(None, None, None, None, xar_cpp_render_expr_list(tail(vargs), env, stbl, None), pad, None)
            } else {
                ""
            };
            (env2, stbl2, concat(xar_cpp_emit_let_line(nm, e0, ty_s, is_mut, is_u, is_un, pad), extras))
        } else {
            let rstr0 = if (!ty_s.is_none()) {
                xar_cpp_render_typed_expr(prod, ty_s, env, stbl)
            } else {
                xar_cpp_render_expr(prod, env, stbl)
            };
            let no_wrap = al_or(xar_cpp_scalar_lit_p(prod), || ((rstr0 == "{}") || (rstr0 == "std::nullopt")));
            let rstr = (if al_truthy(no_wrap) { rstr0 } else { concat("al_first_val(", rstr0, ")") });
            (env2, stbl2, xar_cpp_emit_let_line(nm, rstr, ty_s, is_mut, is_u, is_un, pad))
        }
    } else {
        let (nms, muts, unuses, discs, env2) = xar_cpp_mvlet_bind_loop(vars, env, stbl, None, None, None, None);
        if (pairp(prod) &&
            symbolp(head(prod)) &&
            al_eq(head(prod), sym("values")) &&
            (xar_proper_list_len(tail(prod)) >= xar_proper_list_len(nms))) {
            (env2, stbl, xar_cpp_emit_mvlet_direct(nms, muts, unuses, vars, xar_cpp_render_expr_list(tail(prod), env, stbl, None), pad, None))
        } else {
            let raw_rhs = if al_truthy(xar_cpp_compound_form_p(prod)) {
                xar_cpp_render_iife_ret(prod, xar_cpp_tuple_alval_loop(xar_proper_list_len(nms), None), true, env, stbl)
            } else {
                xar_cpp_render_expr(prod, env, stbl)
            };
            let rhs = xar_indent_cont(raw_rhs, pad);
            let any_mut = xar_cpp_any_true_p(muts);
            let c_pfx = (if al_truthy(any_mut) { "" } else { "const " });
            let voids = xar_cpp_emit_void_lines(discs, pad, None);
            (env2, stbl, concat(pad, c_pfx, "auto [", string_join(nms, ", "), "] = ", rhs, ";\n", voids))
        }
    }
}

/// Check whether an outer `(...)` pair spans the entire string `s` (matching depth stays > 0 until the final byte).
pub fn xar_cpp_wrapped_parens_loop(s: Val, i: Val, last: Val, depth: Val, in_str: Val, esc: Val) -> Val {
    if (i >= last) {
        (depth == 1)
    } else {
        let c = al_at(s, i);
        if al_truthy(in_str) {
            if al_truthy(esc) {
                xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, true, None)
            } else if (c == 92) {
                xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, true, true)
            } else if (c == 34) {
                xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, None, None)
            } else {
                xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, true, None)
            }
        } else if (c == 34) {
            xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, true, None)
        } else if (c == 40) {
            xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, al_wrap((depth + 1)), None, None)
        } else if (c == 41) {
            let nd = al_wrap((depth - 1));
            if (nd <= 0) {
                None
            } else {
                xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, nd, None, None)
            }
        } else {
            xar_cpp_wrapped_parens_loop(s, al_wrap((i + 1)), last, depth, None, None)
        }
    }
}

/// Strip redundant outermost `(...)` around an `if`/`while` condition so Clang `-Werror=parentheses-equality` never triggers.
pub fn xar_cpp_strip_outer_parens(s: Val) -> Val {
    let n = s.len();
    if ((n >= 2) &&
        (al_at(s, 0) == 40) &&
        (al_at(s, al_wrap((n - 1))) == 41) &&
        al_truthy(xar_cpp_wrapped_parens_loop(s, 1, al_wrap((n - 1)), 1, None, None))) {
        xar_cpp_strip_outer_parens((&s[1..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        s
    }
}

/// Render nested `(if ...)` trees as flat C++20 `if (...) { ... } else if (...) { ... } else { ... }` chains.
pub fn xar_cpp_render_if_chain(tst: Val, thn: Val, els: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_first: Val, multi_ret: Val, acc: Val) -> Val {
    let pad = xar_cpp_indent(lvl);
    let cstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(tst, env, stbl)), pad);
    let hdr = concat(pad, (if al_truthy(is_first) { "if (" } else { "} else if (" }), cstr, ") {\n");
    let thn_s = xar_cpp_render_stmts(vec![thn], mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
    let acc1 = cons(thn_s, cons(hdr, acc));
    if (pairp(els) &&
        symbolp(head(els)) &&
        al_eq(head(els), sym("if")) &&
        (xar_proper_list_len(tail(els)) >= 2)) {
        let ea = tail(els);
        let et = head(ea);
        let eth = head(tail(ea));
        let eel = (if pairp(tail(tail(ea))) { head(tail(tail(ea))) } else { None });
        xar_cpp_render_if_chain(et, eth, eel, mode, lvl, env, stbl, None, multi_ret, acc1)
    } else if (els.is_none() && (mode == "void")) {
        bytes_concat(reverse(cons(concat(pad, "}\n"), acc1)))
    } else if (els.is_none() && (mode == "ret-typed")) {
        let ehdr = concat(pad, "} else {\n");
        bytes_concat(
            reverse(
                cons(
                    concat(pad, "}\n"),
                    cons(xar_cpp_emit_nil_fallback(mode, al_wrap((lvl + 1)), env, stbl, multi_ret), cons(ehdr, acc1))
                )
            )
        )
    } else {
        let ehdr = concat(pad, "} else {\n");
        let els_s = xar_cpp_render_stmts(vec![els], mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
        bytes_concat(reverse(cons(concat(pad, "}\n"), cons(els_s, cons(ehdr, acc1)))))
    }
}

/// Render `(cond ...)` clauses as C++20 `if / else if / else` statements, preserving single-eval test-only clauses.
pub fn xar_cpp_render_cond_chain(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_first: Val, multi_ret: Val, acc: Val) -> Val {
    if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_cpp_indent(lvl);
            let tail_2 = if al_truthy(is_first) {
                xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret)
            } else {
                concat(pad, "} else {\n", xar_cpp_emit_nil_fallback(mode, al_wrap((lvl + 1)), env, stbl, multi_ret), pad, "}\n")
            };
            bytes_concat(reverse(cons(tail_2, acc)))
        } else if al_truthy(is_first) {
            bytes_concat(reverse(acc))
        } else {
            bytes_concat(reverse(cons(concat(xar_cpp_indent(lvl), "}\n"), acc)))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_cpp_render_cond_chain(rem, mode, lvl, env, stbl, is_first, multi_ret, acc)
        } else {
            let tst = head(cl);
            let no_body = tail(cl).is_none();
            let body = (if al_truthy(no_body) { vec![tst] } else { tail(cl) });
            let is_else = (
                (al_eq(tst, true) && xar_env_rmap(env).get("t").is_none()) ||
                (pairp(tst) && (al_eq(head(tst), sym("quote")) && al_eq(head(tail(tst)), true)))
            );
            let pad = xar_cpp_indent(lvl);
            if al_truthy(is_else) {
                if al_truthy(is_first) {
                    bytes_concat(reverse(cons(xar_cpp_render_stmts(body, mode, lvl, env, stbl, multi_ret, None), acc)))
                } else {
                    let hdr = concat(pad, "} else {\n");
                    let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                    bytes_concat(reverse(cons(concat(pad, "}\n"), cons(bstr, cons(hdr, acc)))))
                }
            } else if al_truthy(no_body) {
                let (cv, env2) = xar_cpp_env_alloc(sym("xar_cond"), env);
                let tstr = xar_indent_cont(xar_cpp_render_expr(tst, env, stbl), pad);
                let tchk = if al_truthy(xar_cpp_expr_is_list_p(tst, env, stbl)) {
                    concat("!al_list_empty(", cv, ")")
                } else {
                    concat("al_truthy(", cv, ")")
                };
                let hdr = concat(pad, (if al_truthy(is_first) { "if (" } else { "} else if (" }), "const auto ", cv, " = ", tstr, "; ", tchk, ") {\n");
                let bstr = xar_cpp_emit_ret_str(cv, mode, al_wrap((lvl + 1)), multi_ret);
                xar_cpp_render_cond_chain(rem, mode, lvl, env2, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))
            } else {
                let cstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(tst, env, stbl)), pad);
                let hdr = concat(pad, (if al_truthy(is_first) { "if (" } else { "} else if (" }), cstr, ") {\n");
                let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                xar_cpp_render_cond_chain(rem, mode, lvl, env, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))
            }
        }
    }
}

/// Check whether every non-default key in a `(case ...)` clause list is a unique 64-bit integer safe for C++ `switch`.
pub fn xar_cpp_case_keys_int_p(ks: Val, seen: Val) -> Val {
    if ks.is_none() {
        (true, seen)
    } else if (!pairp(ks)) {
        (None, seen)
    } else if (numberp(head(ks)) &&
        (head(ks) <= 9223372036854775807) &&
        (head(ks) >= -9223372036854775808) &&
        (!seen.contains_key(head(ks).to_string()))) {
        xar_cpp_case_keys_int_p(tail(ks), map_put(seen, head(ks).to_string(), true))
    } else {
        (None, seen)
    }
}

/// Check whether all clauses in a `(case ...)` expression can be lowered to a native C++ `switch`.
pub fn xar_cpp_case_all_int_p(clauses: Val, seen: Val, has_key: Val) -> Val {
    if clauses.is_none() {
        has_key
    } else {
        let cl = head(clauses);
        if (!pairp(cl)) {
            xar_cpp_case_all_int_p(tail(clauses), seen, has_key)
        } else {
            let kpat = head(cl);
            if al_truthy(xar_case_default_p(kpat)) {
                has_key
            } else {
                let keys = xar_case_keys(kpat);
                let (ok, seen2) = xar_cpp_case_keys_int_p(keys, seen);
                if al_truthy(ok) {
                    xar_cpp_case_all_int_p(tail(clauses), seen2, (if al_truthy(has_key) { has_key } else { (!keys.is_none()) }))
                } else {
                    None
                }
            }
        }
    }
}

/// Emit `case K:` labels for a list of integer keys inside a C++20 `switch` statement.
pub fn xar_cpp_switch_case_labels(ks: Val, pad: Val, acc: Val) -> Val {
    if (!pairp(ks)) {
        bytes_concat(reverse(acc))
    } else {
        xar_cpp_switch_case_labels(tail(ks), pad, cons(concat(pad, "case ", xar_cpp_int_lit(head(ks)), ":\n"), acc))
    }
}

/// Split `(case ...)` clauses into non-default integer clauses and an optional default clause body.
pub fn xar_cpp_split_case_default(clauses: Val, acc: Val) -> Val {
    if clauses.is_none() {
        (reverse(acc), None, None)
    } else {
        let cl = head(clauses);
        if (!pairp(cl)) {
            xar_cpp_split_case_default(tail(clauses), acc)
        } else if al_truthy(xar_case_default_p(head(cl))) {
            (reverse(acc), true, (if tail(cl).is_none() { vec![None] } else { tail(cl) }))
        } else {
            xar_cpp_split_case_default(tail(clauses), cons(cl, acc))
        }
    }
}

/// Emit C++20 `switch` `case`/`default` arms with `{ ... break; }` scoping and optional `hit-var` tracking.
pub fn xar_cpp_render_switch_clauses_opt(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, has_def: Val, multi_ret: Val, hit_var: Val, emit_break_def: Val, acc: Val) -> Val {
    if clauses.is_none() {
        let acc2 = (if al_truthy(emit_break_def) { cons(concat(xar_cpp_indent(lvl), "default: break;\n"), acc) } else { (if ((!al_truthy(has_def)) && (!(mode == "void"))) { cons(
            concat(xar_cpp_indent(lvl), "default: {\n", xar_cpp_emit_nil_fallback(mode, al_wrap((lvl + 1)), env, stbl, multi_ret), xar_cpp_indent(lvl), "}\n"),
            acc
        ) } else { acc }) });
        bytes_concat(reverse(acc2))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_cpp_render_switch_clauses_opt(rem, mode, lvl, env, stbl, has_def, multi_ret, hit_var, emit_break_def, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pad = xar_cpp_indent(lvl);
            let pad1 = xar_cpp_indent(al_wrap((lvl + 1)));
            let keys = (if al_truthy(is_else) { None } else { xar_case_keys(kpat) });
            if ((!al_truthy(is_else)) && keys.is_none()) {
                xar_cpp_render_switch_clauses_opt(rem, mode, lvl, env, stbl, has_def, multi_ret, hit_var, emit_break_def, acc)
            } else if (al_truthy(is_else) && al_truthy(has_def)) {
                xar_cpp_render_switch_clauses_opt(None, mode, lvl, env, stbl, has_def, multi_ret, hit_var, emit_break_def, acc)
            } else {
                let lbl = if al_truthy(is_else) {
                    concat(pad, "default: {\n")
                } else {
                    concat(xar_cpp_switch_case_labels(keys, pad, None), pad, "{\n")
                };
                let mark = (if hit_var.is_none() { "" } else { concat(pad1, hit_var, " = true;\n") });
                let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                let brk = (if (mode == "void") { concat(pad1, "break;\n") } else { "" });
                let arm = concat(lbl, mark, bstr, brk, pad, "}\n");
                xar_cpp_render_switch_clauses_opt((if al_truthy(is_else) { None } else { rem }), mode, lvl, env, stbl, (if al_truthy(has_def) { has_def } else { is_else }), multi_ret, hit_var, emit_break_def, cons(arm, acc))
            }
        }
    }
}

/// Build an `||`-joined C++20 equality test comparing `kv` against each non-integer `case` key.
pub fn xar_cpp_case_if_cond(kv: Val, keys: Val, acc: Val) -> Val {
    if (!pairp(keys)) {
        string_join(reverse(acc), " || ")
    } else {
        xar_cpp_case_if_cond(kv, tail(keys), cons(concat("al_equal(", kv, ", ", xar_cpp_render_quote(head(keys)), ")"), acc))
    }
}

/// Emit C++20 `if / else if / else` arms for `(case ...)` forms with symbol, string, or mixed keys.
pub fn xar_cpp_render_case_if_clauses(kv: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_first: Val, multi_ret: Val, acc: Val) -> Val {
    if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_cpp_indent(lvl);
            let tail_2 = if al_truthy(is_first) {
                xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret)
            } else {
                concat(pad, "} else {\n", xar_cpp_emit_nil_fallback(mode, al_wrap((lvl + 1)), env, stbl, multi_ret), pad, "}\n")
            };
            bytes_concat(reverse(cons(tail_2, acc)))
        } else if al_truthy(is_first) {
            bytes_concat(reverse(acc))
        } else {
            bytes_concat(reverse(cons(concat(xar_cpp_indent(lvl), "}\n"), acc)))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_cpp_render_case_if_clauses(kv, rem, mode, lvl, env, stbl, is_first, multi_ret, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pad = xar_cpp_indent(lvl);
            let keys = (if al_truthy(is_else) { None } else { xar_case_keys(kpat) });
            if ((!al_truthy(is_else)) && keys.is_none()) {
                xar_cpp_render_case_if_clauses(kv, rem, mode, lvl, env, stbl, is_first, multi_ret, acc)
            } else if al_truthy(is_else) {
                if al_truthy(is_first) {
                    bytes_concat(reverse(cons(xar_cpp_render_stmts(body, mode, lvl, env, stbl, multi_ret, None), acc)))
                } else {
                    let hdr = concat(pad, "} else {\n");
                    let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                    bytes_concat(reverse(cons(concat(pad, "}\n"), cons(bstr, cons(hdr, acc)))))
                }
            } else {
                let cstr = xar_cpp_case_if_cond(kv, keys, None);
                let hdr = concat(pad, (if al_truthy(is_first) { "if (" } else { "} else if (" }), cstr, ") {\n");
                let bstr = xar_cpp_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                xar_cpp_render_case_if_clauses(kv, rem, mode, lvl, env, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))
            }
        }
    }
}

/// Check whether a `case` key expression is statically known to have a C++20 integral type (no `al_is_int` runtime guard needed).
pub fn xar_cpp_static_int_key_p(key: Val, kstr: Val, env: Val, stbl: Val) -> Val {
    if numberp(key) {
        true
    } else if (symbolp(key) && (!stbl.is_none())) {
        let lt = xar_cpp_resolve_alias(stbl.get(concat("__cpp_ltype_", kstr)), env, stbl);
        (
            (lt == "int64_t") ||
            ((lt == "int32_t") || ((lt == "uint32_t") || ((lt == "uint64_t") || (lt == "uint8_t"))))
        )
    } else {
        None
    }
}

/// Render `(case ...)` as a native C++20 `switch` for integer keys (guarded by `al_is_int` on dynamic `AlVal` keys) or `if`/`else if`.
pub fn xar_cpp_render_case_stmt(key: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val) -> Val {
    let pad = xar_cpp_indent(lvl);
    let pad1 = xar_cpp_indent(al_wrap((lvl + 1)));
    let kstr = xar_indent_cont(xar_cpp_render_expr(key, env, stbl), pad);
    let (kv, env2) = xar_cpp_env_alloc(sym("xar_case_k"), env);
    if al_truthy(xar_cpp_case_all_int_p(clauses, HashMap::new(), None)) {
        if al_truthy(xar_cpp_static_int_key_p(key, kstr, env, stbl)) {
            concat(pad, "const auto ", kv, " = ", kstr, ";\n", pad, "switch (al_int(", kv, ")) {\n", xar_cpp_render_switch_clauses_opt(clauses, mode, al_wrap((lvl + 1)), env2, stbl, None, multi_ret, None, None, None), pad, "}\n")
        } else {
            let (int_cls, has_def, def_body) = xar_cpp_split_case_default(clauses, None);
            if (mode == "void") {
                if al_truthy(has_def) {
                    let (hv, env3) = xar_cpp_env_alloc(sym("xar_case_hit"), env2);
                    concat(pad, "const auto ", kv, " = ", kstr, ";\n", pad, "bool ", hv, " = false;\n", pad, "if (al_is_int(", kv, ")) {\n", pad1, "switch (al_int(", kv, ")) {\n", xar_cpp_render_switch_clauses_opt(int_cls, mode, al_wrap((lvl + 2)), env3, stbl, true, multi_ret, hv, true, None), pad1, "}\n", pad, "}\n", pad, "if (!", hv, ") {\n", xar_cpp_render_stmts(def_body, mode, al_wrap((lvl + 1)), env3, stbl, multi_ret, None), pad, "}\n")
                } else {
                    concat(pad, "const auto ", kv, " = ", kstr, ";\n", pad, "if (al_is_int(", kv, ")) {\n", pad1, "switch (al_int(", kv, ")) {\n", xar_cpp_render_switch_clauses_opt(int_cls, mode, al_wrap((lvl + 2)), env2, stbl, true, multi_ret, None, true, None), pad1, "}\n", pad, "}\n")
                }
            } else {
                concat(pad, "const auto ", kv, " = ", kstr, ";\n", pad, "if (al_is_int(", kv, ")) {\n", pad1, "switch (al_int(", kv, ")) {\n", xar_cpp_render_switch_clauses_opt(int_cls, mode, al_wrap((lvl + 2)), env2, stbl, true, multi_ret, None, true, None), pad1, "}\n", pad, "}\n", if al_truthy(has_def) {
                    xar_cpp_render_stmts(def_body, mode, lvl, env2, stbl, multi_ret, None)
                } else {
                    xar_cpp_emit_nil_fallback(mode, lvl, env2, stbl, multi_ret)
                })
            }
        }
    } else {
        concat(pad, "const auto ", kv, " = ", kstr, ";\n", xar_cpp_render_case_if_clauses(kv, clauses, mode, lvl, env2, stbl, true, multi_ret, None))
    }
}

/// Render `(match ...)` in C++20 by binding the scrutinee once by value (`const auto`) and emitting `std::get_if`/`al_get_if` chains.
pub fn xar_cpp_render_match_stmt(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val) -> Val {
    let pad = xar_cpp_indent(lvl);
    let sstr = xar_indent_cont(xar_cpp_render_expr(scrut, env, stbl), pad);
    let is_adt = xar_match_adt_in_p(clauses, env, stbl);
    let (mv, env2) = xar_cpp_env_alloc(sym("xar_m"), env);
    let slt = if (symbolp(scrut) && (!stbl.is_none())) {
        stbl.get(concat("__cpp_ltype_", sstr))
    } else {
        None
    };
    let stbl1 = (if stringp(slt) { map_put(stbl, concat("__cpp_ltype_", mv), slt) } else { stbl });
    let stbl2 = if ((!stbl1.is_none()) && al_truthy(xar_cpp_expr_is_list_p(scrut, env, stbl))) {
        map_put(stbl1, concat("__cpp_is_list_", mv), true)
    } else {
        stbl1
    };
    let mstr = xar_cpp_render_match_clauses(mv, clauses, mode, lvl, env2, stbl2, is_adt, multi_ret);
    let bind_s = if (!(al_truthy(xar_str_contains_p(mstr, mv)))) {
        concat(pad, "(void)(", sstr, ");\n")
    } else {
        concat(pad, "const auto ", mv, " = ", sstr, ";\n")
    };
    concat(bind_s, mstr)
}

/// Render `(recv-match ...)` in C++20 using `al_recv()` or `al_recv_timeout(...)`.
pub fn xar_cpp_render_recv_match_stmt(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val) -> Val {
    let (pcls, has_after, to_e, abody) = xar_split_recv_clauses(clauses, None);
    let pad = xar_cpp_indent(lvl);
    let is_adt = xar_match_adt_in_p(pcls, env, stbl);
    if (!al_truthy(has_after)) {
        let (mv, env2) = xar_cpp_env_alloc(sym("xar_msg"), env);
        concat(pad, "const auto ", mv, " = al_recv(); // recv-match\n", if pcls.is_none() {
            xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret)
        } else {
            xar_cpp_render_match_clauses(mv, pcls, mode, lvl, env2, stbl, is_adt, multi_ret)
        })
    } else {
        let (msgv, env1) = xar_cpp_env_alloc(sym("xar_msg"), env);
        let (mv, env2) = xar_cpp_env_alloc(sym("xar_m"), env1);
        let tstr = xar_cpp_render_expr(to_e, env, stbl);
        let pad1 = xar_cpp_indent(al_wrap((lvl + 1)));
        let astr = xar_cpp_render_stmts(abody, mode, al_wrap((lvl + 1)), env1, stbl, multi_ret, None);
        let mstr = if pcls.is_none() {
            xar_cpp_emit_nil_fallback(mode, al_wrap((lvl + 1)), env, stbl, multi_ret)
        } else {
            xar_cpp_render_match_clauses(mv, pcls, mode, al_wrap((lvl + 1)), env2, stbl, is_adt, multi_ret)
        };
        concat(pad, "const auto ", msgv, " = al_recv_timeout(", tstr, "); // recv-match\n", pad, "if (al_is_null(", msgv, ")) {\n", astr, pad, "} else {\n", if pcls.is_none() {
            ""
        } else {
            concat(pad1, "const auto ", mv, " = al_at_c<1>(", msgv, ");\n")
        }, mstr, pad, "}\n")
    }
}

/// Render a sequence of Alien body forms into C++20 statements in `ret`, `ret-typed`, or `void` mode.
pub fn xar_cpp_render_stmts(stmts: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val, acc: Val) -> Val {
    if stmts.is_none() {
        bytes_concat(reverse(cons(xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret), acc)))
    } else {
        let cur = head(stmts);
        let rem = tail(stmts);
        if pairp(rem) {
            let s1 = if al_truthy(xar_stmt_needs_block_p(cur, true)) {
                {
                    let pad = xar_cpp_indent(lvl);
                    concat(pad, "{\n", xar_cpp_render_stmts(vec![cur], "void", al_wrap((lvl + 1)), env, stbl, None, None), pad, "}\n")
                }
            } else {
                xar_cpp_render_stmts(vec![cur], "void", lvl, env, stbl, None, None)
            };
            xar_cpp_render_stmts(rem, mode, lvl, env, stbl, multi_ret, cons(s1, acc))
        } else if (pairp(cur) && symbolp(head(cur))) {
            let hn = head(cur).to_string();
            let args = tail(cur);
            if (hn == "progn") {
                if args.is_none() {
                    bytes_concat(reverse(cons(xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret), acc)))
                } else {
                    xar_cpp_render_stmts(args, mode, lvl, env, stbl, multi_ret, acc)
                }
            } else if (hn == "with-arena") {
                let pad = xar_cpp_indent(lvl);
                let cbody = (if args.is_none() { vec![None] } else { args });
                bytes_concat(
                    reverse(
                        cons(
                            concat(pad, "// with-arena\n", xar_cpp_render_stmts(cbody, mode, lvl, env, stbl, multi_ret, None)),
                            acc
                        )
                    )
                )
            } else if (al_truthy(xar_str_eq2(hn, "let", "par-let")) && pairp(args)) {
                let bnds = head(args);
                let body = (if tail(args).is_none() { vec![None] } else { tail(args) });
                let is_par = (hn == "par-let");
                let pad = xar_cpp_indent(lvl);
                if (!al_truthy(xar_proper_list_p(bnds))) {
                    xar_cpp_render_stmts(body, mode, lvl, env, stbl, multi_ret, acc)
                } else {
                    let (pbnds, env2, stbl2) = xar_cpp_let_prep_loop(bnds, body, env, env, stbl, None);
                    let cmt = (if al_truthy(is_par) { concat(pad, "// par-let\n") } else { "" });
                    let bstr = concat(cmt, xar_cpp_emit_let_bnds(pbnds, lvl, None));
                    xar_cpp_render_stmts(body, mode, lvl, env2, stbl2, multi_ret, cons(bstr, acc))
                }
            } else if ((hn == "let*") && pairp(args)) {
                let bnds = head(args);
                let body = (if tail(args).is_none() { vec![None] } else { tail(args) });
                if (!al_truthy(xar_proper_list_p(bnds))) {
                    xar_cpp_render_stmts(body, mode, lvl, env, stbl, multi_ret, acc)
                } else {
                    let (env2, stbl2, bstr) = xar_cpp_letstar_emit_loop(bnds, body, lvl, env, stbl, None);
                    xar_cpp_render_stmts(body, mode, lvl, env2, stbl2, multi_ret, cons(bstr, acc))
                }
            } else if (al_truthy(xar_str_eq2(hn, "mv-let", "bind")) && pairp(args) && pairp(tail(args))) {
                let vars = head(args);
                let prod = head(tail(args));
                let body = (if tail(tail(args)).is_none() { vec![None] } else { tail(tail(args)) });
                let (env2, stbl2, bstr) = xar_cpp_emit_mvlet(vars, prod, lvl, env, stbl);
                xar_cpp_render_stmts(body, mode, lvl, env2, stbl2, multi_ret, cons(bstr, acc))
            } else if (hn == "if") {
                let n = xar_proper_list_len(args);
                if (n < 2) {
                    bytes_concat(reverse(cons(xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret), acc)))
                } else {
                    let tst = head(args);
                    let thn = head(tail(args));
                    let els = (if (n >= 3) { head(tail(tail(args))) } else { None });
                    let s = xar_cpp_render_if_chain(tst, thn, els, mode, lvl, env, stbl, true, multi_ret, None);
                    bytes_concat(reverse(cons(s, acc)))
                }
            } else if (hn == "cond") {
                bytes_concat(reverse(cons(xar_cpp_render_cond_chain(args, mode, lvl, env, stbl, true, multi_ret, None), acc)))
            } else if (hn == "->>") {
                xar_cpp_render_stmts(vec![xar_desugar_thread(args, env)], mode, lvl, env, stbl, multi_ret, acc)
            } else if ((hn == "case") && pairp(args)) {
                bytes_concat(reverse(cons(xar_cpp_render_case_stmt(head(args), tail(args), mode, lvl, env, stbl, multi_ret), acc)))
            } else if ((hn == "match") && pairp(args)) {
                bytes_concat(reverse(cons(xar_cpp_render_match_stmt(head(args), tail(args), mode, lvl, env, stbl, multi_ret), acc)))
            } else if ((hn == "recv-match") && pairp(args)) {
                bytes_concat(reverse(cons(xar_cpp_render_recv_match_stmt(args, mode, lvl, env, stbl, multi_ret), acc)))
            } else if (hn == "error") {
                let pad = xar_cpp_indent(lvl);
                let vals = xar_cpp_render_expr_list(args, env, stbl, None);
                let arg_s = al_list_head_or(vals, "\"error\"");
                bytes_concat(reverse(cons(concat(pad, "throw std::runtime_error(al_str(", arg_s, "));\n"), acc)))
            } else if ((hn == "setq") && (xar_proper_list_len(args) == 2) && symbolp(head(args))) {
                let pad = xar_cpp_indent(lvl);
                let vnm = xar_cpp_env_lookup(head(args).to_string(), env, stbl);
                let val = xar_indent_cont(xar_cpp_render_expr(head(tail(args)), env, stbl), pad);
                let asgn = concat(pad, vnm, " = ", val, ";\n");
                let tail_2 = (if (mode == "void") { "" } else { concat(pad, "return ", vnm, ";\n") });
                bytes_concat(reverse(cons(concat(asgn, tail_2), acc)))
            } else if ((hn == "while") && pairp(args)) {
                let pad = xar_cpp_indent(lvl);
                let cstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(head(args), env, stbl)), pad);
                let bstr = xar_cpp_render_stmts(tail(args), "void", al_wrap((lvl + 1)), env, stbl, None, None);
                let loop_s = concat(pad, "while (", cstr, ") {\n", bstr, pad, "}\n");
                let tail_2 = (if (mode == "void") { "" } else { xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret) });
                bytes_concat(reverse(cons(concat(loop_s, tail_2), acc)))
            } else if (hn == "catch-return") {
                let pad = xar_cpp_indent(lvl);
                let cap = xar_cpp_cap_ref(stbl);
                let cbody = (if args.is_none() { vec![None] } else { args });
                let stbl_any = map_put(xar_cpp_stbl_in_fn(stbl), "__cpp_cur_ret_ty", None);
                let bstr = xar_cpp_render_stmts(cbody, "ret", al_wrap((lvl + 1)), env, stbl_any, None, None);
                let call = concat("al_catch_return(", cap, "() -> AlVal {\n", bstr, pad, "})");
                bytes_concat(reverse(cons(xar_cpp_emit_ret_str(call, mode, lvl, multi_ret), acc)))
            } else if (hn == "return-val") {
                let pad = xar_cpp_indent(lvl);
                let vstr = if args.is_none() {
                    "nullptr"
                } else {
                    xar_indent_cont(xar_cpp_render_expr(head(args), env, stbl), pad)
                };
                bytes_concat(reverse(cons(concat(pad, "al_return_val(", vstr, ");\n"), acc)))
            } else if (hn == "values") {
                let rty_cur = if ((!al_truthy(multi_ret)) || stbl.is_none()) {
                    None
                } else {
                    xar_cpp_resolve_alias(stbl.get("__cpp_cur_ret_ty"), env, stbl)
                };
                let tup_ets = xar_cpp_tuple_elem_tys(rty_cur);
                let vals = if (al_truthy(multi_ret) && (!tup_ets.is_none())) {
                    xar_cpp_render_tuple_args(args, tup_ets, env, stbl, None)
                } else {
                    xar_cpp_render_expr_list(args, env, stbl, None)
                };
                let n = xar_proper_list_len(vals);
                let pad = xar_cpp_indent(lvl);
                if (mode == "void") {
                    bytes_concat(reverse(cons(concat(pad, "(void)al_values(", xar_indent_cont(string_join(vals, ", "), pad), ");\n"), acc)))
                } else if (n == 0) {
                    bytes_concat(reverse(cons(xar_cpp_emit_nil_fallback(mode, lvl, env, stbl, multi_ret), acc)))
                } else if (n == 1) {
                    bytes_concat(reverse(cons(concat(pad, "return ", xar_indent_cont(head(vals), pad), ";\n"), acc)))
                } else if al_truthy(multi_ret) {
                    bytes_concat(
                        reverse(
                            cons(
                                concat(pad, "return std::make_tuple(", xar_indent_cont(string_join(vals, ", "), pad), ");\n"),
                                acc
                            )
                        )
                    )
                } else {
                    bytes_concat(reverse(cons(concat(pad, "return al_values(", xar_indent_cont(string_join(vals, ", "), pad), ");\n"), acc)))
                }
            } else {
                let estr = if (mode == "void") {
                    xar_cpp_render_expr(cur, env, stbl)
                } else {
                    xar_cpp_render_ret_expr(cur, env, stbl)
                };
                bytes_concat(reverse(cons(xar_cpp_emit_ret_str(estr, mode, lvl, multi_ret), acc)))
            }
        } else {
            let estr = if (mode == "void") {
                xar_cpp_render_expr(cur, env, stbl)
            } else {
                xar_cpp_render_ret_expr(cur, env, stbl)
            };
            bytes_concat(reverse(cons(xar_cpp_emit_ret_str(estr, mode, lvl, multi_ret), acc)))
        }
    }
}

/// Extract raw parameter name strings matching `xar-cpp-bind-params-loop` order (its `&rest` tail binds one name, macro or not) for unused-parameter detection.
pub fn xar_cpp_raw_param_names_loop(ps: Val, is_macro: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if (pairp(ps) && symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
        if pairp(tail(ps)) {
            let (sym_2, _ht, _ty, _hp, _pr) = xar_split_typed_param(head(tail(ps)));
            reverse(cons((if symbolp(sym_2) { sym_2.to_string() } else { "_" }), acc))
        } else {
            reverse(acc)
        }
    } else if pairp(ps) {
        let (sym_2, _ht, _ty, _hp, _pr) = xar_split_typed_param(head(ps));
        xar_cpp_raw_param_names_loop(tail(ps), is_macro, cons((if symbolp(sym_2) { sym_2.to_string() } else { "_" }), acc))
    } else if symbolp(ps) {
        reverse(cons(ps.to_string(), acc))
    } else {
        reverse(acc)
    }
}

/// Check whether any type expression in a list mentions a template parameter in `tpset`.
pub fn xar_ty_list_mentions_tpset_p(xs: Val, tpset: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if al_truthy(xar_ty_mentions_tpset_p(head(xs), tpset)) {
        true
    } else {
        xar_ty_list_mentions_tpset_p(tail(xs), tpset)
    }
}

/// Check whether a raw type expression mentions any template type parameter in `tpset`, used by
/// C++20 to wrap generic `std::function<...>` parameters in `std::type_identity_t<...>` so lambdas
/// do not block template argument deduction.
pub fn xar_ty_mentions_tpset_p(ty: Val, tpset: Val) -> bool {
    if tpset.is_none() {
        None
    } else if symbolp(ty) {
        let (_isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        tpset.contains_key(nm)
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        if al_truthy(xar_str_eq2(hn, "fn", "function")) {
            let args = tail(ty);
            al_or(
                (if pairp(args) { xar_ty_list_mentions_tpset_p(head(args), tpset) } else { None }),
                || if pairp(args) {
                    (if pairp(tail(args)) { xar_ty_mentions_tpset_p(head(tail(args)), tpset) } else { None })
                } else {
                    None
                }
            )
        } else {
            xar_ty_list_mentions_tpset_p(tail(ty), tpset)
        }
    } else if pairp(ty) {
        xar_ty_list_mentions_tpset_p(ty, tpset)
    } else {
        None
    }
}

/// Render a C++20 parameter type, wrapping `std::function<...>` in `std::type_identity_t<...>` when
/// it references an enclosing template parameter so callers can pass lambdas directly.
pub fn xar_cpp_render_param_type(ty: Val, kw: Val, env: Val, stbl: Val) -> String {
    let base = xar_cpp_render_type(ty, kw, env, stbl);
    let tpset = xar_eff_tpset(None, stbl);
    if (al_truthy(xar_ty_is_fn_p(ty)) &&
        (!tpset.is_none()) &&
        al_truthy(xar_ty_mentions_tpset_p(ty, tpset))) {
        concat("std::type_identity_t<", base, ">")
    } else {
        base
    }
}

/// Bind function or lambda parameters into C++20 scope, emitting `auto` for untyped params, typed
/// C++20 names when annotated, and the per-element type of a `&rest` tail its `std::vector<T>`
/// parameter is built from.
pub fn xar_cpp_bind_params_loop(ps: Val, is_macro: Val, env: Val, stbl: Val, acc_n: Val, acc_t: Val, acc_p: Val, acc_u: Val) -> Val {
    let kw = xar_env_kw(env);
    if ps.is_none() {
        (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    } else if (pairp(ps) && symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
        if pairp(tail(ps)) {
            let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(tail(ps)));
            let (nm, env2) = xar_cpp_env_alloc_wild(sym_2, env);
            let tys = if al_truthy(has_ty) {
                xar_cpp_render_type(xar_rest_elem_ty(ty, env, stbl), kw, env, stbl)
            } else {
                "AlVal"
            };
            let nacc_p = (if al_truthy(has_pred) { cons(pred, acc_p) } else { acc_p });
            (reverse(cons(nm, acc_n)), reverse(cons(tys, acc_t)), true, reverse(nacc_p), reverse(acc_u), env2)
        } else {
            (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
        }
    } else if pairp(ps) {
        let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(ps));
        let (nm, env2) = xar_cpp_env_alloc_wild(sym_2, env);
        let tys = (if al_truthy(has_ty) { xar_cpp_render_param_type(ty, kw, env, stbl) } else { "auto" });
        let nacc_p = (if al_truthy(has_pred) { cons(pred, acc_p) } else { acc_p });
        let nacc_u = if (al_truthy(has_ty) && al_truthy(xar_ty_is_unique_p(ty))) {
            cons(concat(nm, ": ", ty.to_string()), acc_u)
        } else {
            acc_u
        };
        xar_cpp_bind_params_loop(tail(ps), is_macro, env2, stbl, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
    } else if symbolp(ps) {
        let (nm, env2) = xar_cpp_env_alloc_wild(ps, env);
        (reverse(cons(nm, acc_n)), reverse(cons("auto", acc_t)), is_macro, reverse(acc_p), reverse(acc_u), env2)
    } else {
        (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    }
}

/// Bind a parameter list in a fresh local used-set and merge those few param names into `top-used` (O(|params|) instead of O(|globals|)).
pub fn xar_cpp_bind_params(params: Val, is_macro: Val, env0: Val, stbl: Val) -> Val {
    let top_used = xar_env_used(env0);
    let param_env0 = xar_env_with_used(env0, HashMap::new());
    let (pnames, ptypes, has_rest, preqs, uniq_ps, env1_raw) = xar_cpp_bind_params_loop(params, is_macro, param_env0, stbl, None, None, None, None);
    let env1 = xar_env_with_used(env1_raw, xar_merge_used_loop(map_keys(xar_env_used(env1_raw)), top_used));
    (pnames, ptypes, has_rest, preqs, uniq_ps, env1)
}

/// Record rendered C++20 parameter types in `stbl` so `match` knows static `std::variant` and struct scrutinees.
pub fn xar_cpp_record_param_types(pnames: Val, ptypes: Val, stbl: Val) -> Val {
    if (pnames.is_none() || ptypes.is_none()) {
        stbl
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        xar_cpp_record_param_types(tail(pnames), tail(ptypes), if (stringp(ty) && (!(nm == "_"))) {
            if ((ty == "AlVal") || (ty == "auto")) {
                map_put(stbl, concat("__cpp_vty_", nm), ty)
            } else {
                map_put(map_put(stbl, concat("__cpp_ltype_", nm), ty), concat("__cpp_vty_", nm), ty)
            }
        } else {
            stbl
        })
    }
}

/// Record which bound parameters have static Alien `list` types (including `&rest` tails) so `(null xs)` distinguishes empty lists from empty vectors.
pub fn xar_cpp_record_param_lists(pnames: Val, raw_params: Val, is_macro: Val, env: Val, stbl: Val) -> Val {
    if (pnames.is_none() || raw_params.is_none()) {
        stbl
    } else if (pairp(raw_params) &&
        symbolp(head(raw_params)) &&
        (string_downcase(head(raw_params).to_string()) == "&rest")) {
        let nm = head(pnames);
        if (nm == "_") {
            stbl
        } else {
            map_put(stbl, concat("__cpp_is_list_", nm), true)
        }
    } else if pairp(raw_params) {
        let (_sym, has_ty, ty, _hp, _pr) = xar_split_typed_param(head(raw_params));
        let nm = head(pnames);
        let st2 = if ((!(nm == "_")) && al_truthy(has_ty) && al_truthy(xar_cpp_alien_ty_is_list_p(ty, env, stbl))) {
            map_put(stbl, concat("__cpp_is_list_", nm), true)
        } else {
            stbl
        };
        xar_cpp_record_param_lists(tail(pnames), tail(raw_params), is_macro, env, st2)
    } else if (symbolp(raw_params) && al_truthy(is_macro)) {
        let nm = head(pnames);
        if (nm == "_") {
            stbl
        } else {
            map_put(stbl, concat("__cpp_is_list_", nm), true)
        }
    } else {
        stbl
    }
}

/// Format bound parameter names and C++20 types for forward prototypes, collecting a variadic `&rest`
/// tail into one `const std::vector<T>& nm` parameter (`T` is `AlVal` when the tail is untyped) and
/// emitting unnamed types for `_`.
pub fn xar_cpp_fmt_params(pnames: Val, ptypes: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let is_last = tail(pnames).is_none();
        let rest_ty = (if (ty.is_none() || (ty == "auto")) { "AlVal" } else { ty });
        let entry = (if (al_truthy(has_rest) && al_truthy(is_last)) { concat("const std::vector<", rest_ty, ">&", (if (nm == "_") { "" } else { concat(" ", nm) })) } else { (if (nm == "_") { ty } else { concat(ty, " ", nm) }) });
        xar_cpp_fmt_params(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))
    }
}

/// Format parameter declarations for function/lambda definitions, marking unused parameters `[[maybe_unused]]` for `-Werror=unused-parameter` and keeping the typed `&rest` element type the prototype declares.
pub fn xar_cpp_fmt_params_def_loop(pnames: Val, ptypes: Val, raws: Val, has_rest: Val, used_syms: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let raw = (if pairp(raws) { head(raws) } else { "_" });
        let rem_r = (if pairp(raws) { tail(raws) } else { None });
        let is_last = tail(pnames).is_none();
        let rest_ty = (if (ty.is_none() || (ty == "auto")) { "AlVal" } else { ty });
        let is_unused = ((!(nm == "_")) && ((!used_syms.is_none()) && (!used_syms.contains_key(raw))));
        let mu = (if al_truthy(is_unused) { "[[maybe_unused]] " } else { "" });
        let entry = (if (al_truthy(has_rest) && al_truthy(is_last)) { concat((if (nm == "_") { "" } else { mu }), "const std::vector<", rest_ty, ">&", (if (nm == "_") { "" } else { concat(" ", nm) })) } else { (if (nm == "_") { ty } else { concat(mu, ty, " ", nm) }) });
        xar_cpp_fmt_params_def_loop(tail(pnames), tail(ptypes), rem_r, has_rest, used_syms, cons(entry, acc))
    }
}

/// Format function or lambda definition parameters with `[[maybe_unused]]` on parameters absent from `used-syms`.
pub fn xar_cpp_fmt_params_def(pnames: Val, ptypes: Val, raw_params: Val, has_rest: Val, used_syms: Val, is_macro: Val) -> Val {
    let raws = xar_cpp_raw_param_names_loop(raw_params, is_macro, None);
    xar_cpp_fmt_params_def_loop(pnames, ptypes, raws, has_rest, used_syms, None)
}

/// Emit `al_assert(..., kind);` statements for function `requires` preconditions or `ensures` postconditions.
pub fn xar_cpp_render_contract_asserts(exprs: Val, kind: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if exprs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let es = xar_cpp_render_cond(head(exprs), env, stbl);
        let line = concat("  al_assert(", es, ", \"", kind, "\");\n");
        xar_cpp_render_contract_asserts(tail(exprs), kind, env, stbl, cons(line, acc))
    }
}

/// Emit C++20 `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts.
pub fn xar_cpp_render_contract_comments(exprs: Val, kind: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if exprs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let es = xar_cpp_sanitize_comment(xar_cpp_render_expr(head(exprs), env, stbl), None);
        let line = concat("  // ", kind, ": ", es, "\n");
        xar_cpp_render_contract_comments(tail(exprs), kind, env, stbl, cons(line, acc))
    }
}

/// Inspect a list of `cond`/`case`/`match` clauses for a multi-value `(values ...)` tail arity >= 2.
pub fn xar_cpp_clauses_values_arity(clauses: Val, is_match: Val) -> Val {
    if (!pairp(clauses)) {
        0
    } else {
        let cl = head(clauses);
        let a = (if (!pairp(cl)) { 0 } else { (if al_truthy(is_match) { {
            let (_p, _hg, _g, b) = xar_split_match_clause(cl);
            xar_cpp_body_values_arity(b)
        } } else { (if pairp(tail(cl)) { xar_cpp_body_values_arity(tail(cl)) } else { 0 }) }) });
        if (a >= 2) {
            a
        } else {
            xar_cpp_clauses_values_arity(tail(clauses), is_match)
        }
    }
}

/// Inspect a single expression in tail position to infer multi-return `(values ...)` arity (including `cond`/`case`/`match`).
pub fn xar_cpp_expr_values_arity(e: Val) -> Val {
    if (!(pairp(e) && symbolp(head(e)))) {
        0
    } else {
        let hn = head(e).to_string();
        let args = tail(e);
        if (hn == "values") {
            xar_proper_list_len(args)
        } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
            if (pairp(args) && pairp(tail(args))) {
                xar_cpp_body_values_arity(tail(args))
            } else {
                0
            }
        } else if ((hn == "mv-let") || (hn == "bind")) {
            if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
                xar_cpp_body_values_arity(tail(tail(args)))
            } else {
                0
            }
        } else if ((hn == "progn") || (hn == "with-arena")) {
            xar_cpp_body_values_arity(args)
        } else if ((hn == "if") && (xar_proper_list_len(args) >= 2)) {
            let a1 = xar_cpp_expr_values_arity(head(tail(args)));
            if (a1 >= 2) {
                a1
            } else if pairp(tail(tail(args))) {
                xar_cpp_expr_values_arity(head(tail(tail(args))))
            } else {
                0
            }
        } else if (hn == "cond") {
            xar_cpp_clauses_values_arity(args, None)
        } else if ((hn == "case") && pairp(args)) {
            xar_cpp_clauses_values_arity(tail(args), None)
        } else if ((hn == "match") && pairp(args)) {
            xar_cpp_clauses_values_arity(tail(args), true)
        } else {
            0
        }
    }
}

/// Inspect a function body's tail expression to infer multi-return `(values ...)` arity when unannotated.
pub fn xar_cpp_body_values_arity(body: Val) -> Val {
    if body.is_none() {
        0
    } else if tail(body).is_none() {
        xar_cpp_expr_values_arity(head(body))
    } else {
        xar_cpp_body_values_arity(tail(body))
    }
}

/// Render the prototype line for a C++20 function or macro, using concrete `std::tuple<AlVal, ...>` (never deduced `auto`) for inferred multi-return.
pub fn xar_cpp_render_defun_proto(form: Val, kind_tag: Val, env0: Val, stbl: Val) -> Val {
    let (_fn_sym, fn_raw, tparams0) = xar_split_fn_hdr(head(tail(form)));
    let (tparams, evars) = xar_partition_tparams(tparams0);
    let params = head(tail(tail(form)));
    let rest = tail(tail(tail(form)));
    let kw = xar_env_kw(env0);
    let cm = xar_env_curmod(env0);
    let fn_name = xar_cpp_fn_name_for(fn_raw, cm, kw);
    let mod_ctx = xar_env_to_mod_ctx(env0);
    if (!(params.is_none() || pairp(params) || symbolp(params))) {
        ""
    } else {
        let (tvars, tpset) = xar_cpp_disambig_tparams(tparams, kw, env0, stbl, None);
        let bounds = xar_tparam_bounds(tparams, xar_hdr_constraints(head(tail(form))), None);
        let tdecl = if al_truthy(xar_any_bounds_p(bounds)) {
            xar_cpp_tparams_decl_b(tvars, bounds, stbl, kw, None, None)
        } else {
            xar_cpp_fmt_tparams_decl_opts(tvars, true, None)
        };
        let evset = (if evars.is_none() { None } else { xar_tparam_strs_to_set(evars, HashMap::new()) });
        let stbl_tp = xar_stbl_with_evset(xar_stbl_with_tpset(stbl, tpset), evset);
        let (has_ret, raw_ret, _hc, _cs, _rq, _en, _dc, body) = xar_split_defun_parts_ev(rest, evset);
        let (ret_ty_expr, _hrp, _rpred) = if al_truthy(has_ret) {
    xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx)
} else {
    (None, None, None)
};
        let (pnames, ptypes, has_rest, _pr, _up, env1) = xar_cpp_bind_params(params, (kind_tag == "macro"), env0, stbl_tp);
        let inferred_mv = (if al_truthy(has_ret) { 0 } else { xar_cpp_body_values_arity(body) });
        let ret_ann = (if al_truthy(has_ret) { xar_cpp_render_ret_type_tp(ret_ty_expr, kw, env1, stbl_tp, tpset) } else { (if (inferred_mv >= 2) { xar_cpp_tuple_alval_loop(inferred_mv, None) } else { "AlVal" }) });
        let pstr = xar_cpp_fmt_params(pnames, ptypes, has_rest, None);
        concat(tdecl, "[[nodiscard]] ", ret_ann, " ", fn_name, "(", pstr, ");\n")
    }
}

/// Collect non-quoted symbols inside a quasiquote template matching `want` (or all when `want` is `nil`), skipping leaf atoms inline.
pub fn xar_cpp_collect_qq_refs_in(expr: Val, depth: Val, want: Val, acc: Val) -> Val {
    if (!pairp(expr)) {
        acc
    } else {
        let a = head(expr);
        if (symbolp(a) &&
            (al_eq(a, sym("unquote")) || al_eq(a, sym("unquote-splicing"))) &&
            pairp(tail(expr))) {
            if (depth == 1) {
                xar_cpp_collect_form_refs_in(head(tail(expr)), want, acc)
            } else {
                xar_cpp_collect_qq_refs_in(head(tail(expr)), al_wrap((depth - 1)), want, acc)
            }
        } else if (symbolp(a) && al_eq(a, sym("quasiquote")) && pairp(tail(expr))) {
            xar_cpp_collect_qq_refs_in(head(tail(expr)), al_wrap((depth + 1)), want, acc)
        } else if pairp(a) {
            xar_cpp_collect_qq_refs_in(tail(expr), depth, want, xar_cpp_collect_qq_refs_in(a, depth, want, acc))
        } else {
            xar_cpp_collect_qq_refs_in(tail(expr), depth, want, acc)
        }
    }
}

/// Single-pass filtered symbol collector inserting referenced symbols matching `want` (or all when `nil`) into `acc`, handling leaf atoms inline.
pub fn xar_cpp_collect_form_refs_in(expr: Val, want: Val, acc: Val) -> Val {
    if pairp(expr) {
        let a = head(expr);
        if symbolp(a) {
            if al_eq(a, sym("quote")) {
                acc
            } else if al_eq(a, sym("quasiquote")) {
                if pairp(tail(expr)) {
                    xar_cpp_collect_qq_refs_in(head(tail(expr)), 1, want, acc)
                } else {
                    acc
                }
            } else {
                let s = a.to_string();
                let acc1 = if ((want.is_none() || want.contains_key(s)) && (!acc.contains_key(s))) {
                    map_put(acc, s, true)
                } else {
                    acc
                };
                xar_cpp_collect_form_refs_in(tail(expr), want, acc1)
            }
        } else if pairp(a) {
            xar_cpp_collect_form_refs_in(tail(expr), want, xar_cpp_collect_form_refs_in(a, want, acc))
        } else {
            xar_cpp_collect_form_refs_in(tail(expr), want, acc)
        }
    } else if symbolp(expr) {
        let s = expr.to_string();
        if ((want.is_none() || want.contains_key(s)) && (!acc.contains_key(s))) {
            map_put(acc, s, true)
        } else {
            acc
        }
    } else {
        acc
    }
}

/// Single-pass symbol collector inserting every referenced symbol name in `expr` into HAMT set `acc` (O(|expr|)).
pub fn xar_cpp_collect_form_refs(expr: Val, acc: Val) -> Val {
    xar_cpp_collect_form_refs_in(expr, None, acc)
}

/// Fused single-pass AST walk collecting both `(setq sym ...)` targets and referenced symbols in `want` (when non-nil).
pub fn xar_cpp_collect_muts_and_used(expr: Val, want: Val, muts: Val, used: Val) -> Val {
    if pairp(expr) {
        let a = head(expr);
        if symbolp(a) {
            if al_eq(a, sym("quote")) {
                (muts, used)
            } else if al_eq(a, sym("quasiquote")) {
                if ((!want.is_none()) && pairp(tail(expr))) {
                    (muts, xar_cpp_collect_qq_refs_in(head(tail(expr)), 1, want, used))
                } else {
                    (muts, used)
                }
            } else if (al_eq(a, sym("setq")) && pairp(tail(expr)) && symbolp(head(tail(expr)))) {
                let sv = head(tail(expr)).to_string();
                let m1 = (if muts.contains_key(sv) { muts } else { map_put(muts, sv, true) });
                let u1 = if ((!want.is_none()) && want.contains_key(sv) && (!used.contains_key(sv))) {
                    map_put(used, sv, true)
                } else {
                    used
                };
                let u2 = if ((!want.is_none()) && want.contains_key("setq") && (!u1.contains_key("setq"))) {
                    map_put(u1, "setq", true)
                } else {
                    u1
                };
                xar_cpp_collect_muts_and_used(tail(tail(expr)), want, m1, u2)
            } else {
                let u1 = if (!want.is_none()) {
                    {
                        let s = a.to_string();
                        if (want.contains_key(s) && (!used.contains_key(s))) {
                            map_put(used, s, true)
                        } else {
                            used
                        }
                    }
                } else {
                    used
                };
                xar_cpp_collect_muts_and_used(tail(expr), want, muts, u1)
            }
        } else if pairp(a) {
            let (m1, u1) = xar_cpp_collect_muts_and_used(a, want, muts, used);
            xar_cpp_collect_muts_and_used(tail(expr), want, m1, u1)
        } else {
            xar_cpp_collect_muts_and_used(tail(expr), want, muts, used)
        }
    } else if ((!want.is_none()) && symbolp(expr)) {
        let s = expr.to_string();
        if (want.contains_key(s) && (!used.contains_key(s))) {
            (muts, map_put(used, s, true))
        } else {
            (muts, used)
        }
    } else {
        (muts, used)
    }
}

/// Check whether a form is a `def`/`defun`/`def-`/`defun-local`/`defmacro` callable declaration.
pub fn xar_cpp_is_fn_or_macro_p(f: Val) -> Val {
    if pairp(f) {
        if symbolp(head(f)) {
            if (xar_proper_list_len(f) >= 3) {
                al_or(
                    if (al_eq(head(f), sym("def")) ||
                            al_eq(head(f), sym("defun")) ||
                            al_eq(head(f), sym("def-")) ||
                            al_eq(head(f), sym("defun-local"))) {
                        xar_fn_hdr_p(head(tail(f)))
                    } else {
                        None
                    },
                    || (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f))))
                )
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Extract the raw name and kind tag of a `def`/`defmacro` form, or `nil`.
pub fn xar_cpp_fn_form_info(f: Val) -> Val {
    if (!al_truthy(xar_cpp_is_fn_or_macro_p(f))) {
        (None, None)
    } else {
        let hn = head(f);
        if al_eq(hn, sym("defmacro")) {
            (head(tail(f)).to_string(), "macro")
        } else {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            (fraw, (if (al_eq(hn, sym("def-")) || al_eq(hn, sym("defun-local"))) { "local" } else { "pub" }))
        }
    }
}

/// Emit `struct Name;` forward declarations for surviving structs in `forms` right before function prototypes.
pub fn xar_cpp_collect_struct_fwds_loop(forms: Val, idx: Val, last_ty: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if forms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (al_eq(head(f), sym("struct")) || al_eq(head(f), sym("defstruct"))) &&
            pairp(tail(f)) &&
            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            let (_ssym, sname_raw, tparams) = xar_split_type_hdr(head(tail(f)));
            let kw = xar_env_kw(env);
            let cm = xar_env_curmod(env);
            let cname = xar_cpp_decl_pascal(sname_raw, cm, stbl, kw);
            if (!(last_ty.get(cname) == idx)) {
                xar_cpp_collect_struct_fwds_loop(rem, al_wrap((idx + 1)), last_ty, env, stbl, acc)
            } else {
                let (tvars, _tpset) = xar_cpp_disambig_tparams(tparams, kw, env, stbl, vec![cname]);
                let tdecl = xar_cpp_fmt_tparams_decl(tvars, None);
                xar_cpp_collect_struct_fwds_loop(rem, al_wrap((idx + 1)), last_ty, env, stbl, cons(concat(tdecl, "struct ", cname, ";\n"), acc))
            }
        } else {
            xar_cpp_collect_struct_fwds_loop(rem, al_wrap((idx + 1)), last_ty, env, stbl, acc)
        }
    }
}

/// Collect forward declarations and the set of forward-declared C++ function names in O(N).
pub fn xar_cpp_collect_fwd_decls_loop(forms: Val, idx: Val, last_val: Val, want_fns: Val, seen_refs: Val, env: Val, stbl: Val, acc: Val, fwd_set: Val) -> Val {
    if forms.is_none() {
        ((if acc.is_none() { "" } else { concat(bytes_concat(reverse(acc)), "\n") }), fwd_set)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        let skip_seen = (
            pairp(f) &&
            (symbolp(head(f)) && (al_eq(head(f), sym("export")) || al_eq(head(f), sym("import"))))
        );
        let kw = xar_env_kw(env);
        let cm = xar_env_curmod(env);
        let (fraw, ktag) = xar_cpp_fn_form_info(f);
        let cn = (if fraw.is_none() { None } else { xar_cpp_fn_name_for(fraw, cm, kw) });
        let is_surv = (if fraw.is_none() { true } else { (last_val.get(cn) == idx) });
        let needs_fwd = if (!fraw.is_none()) {
            (if al_truthy(is_surv) { seen_refs.contains_key(fraw) } else { None })
        } else {
            None
        };
        let proto = (if al_truthy(needs_fwd) { xar_cpp_render_defun_proto(f, ktag, env, stbl) } else { "" });
        let has_p = (proto.len() > 0);
        let acc2 = (if al_truthy(has_p) { cons(proto, acc) } else { acc });
        let fwd2 = (if al_truthy(has_p) { map_put(fwd_set, cn, true) } else { fwd_set });
        let seen2 = if (al_truthy(skip_seen) || (!al_truthy(is_surv))) {
            seen_refs
        } else {
            xar_cpp_collect_form_refs_in(f, want_fns, seen_refs)
        };
        xar_cpp_collect_fwd_decls_loop(rem, al_wrap((idx + 1)), last_val, want_fns, seen2, env, stbl, acc2, fwd2)
    }
}

/// Render a top-level or namespace `def`/`defun`/`def-`/`defmacro` as a clean C++20 function or `inline const auto`.
pub fn xar_cpp_render_defun_env(form: Val, kind_tag: Val, env0: Val, stbl: Val) -> Val {
    let (_fn_sym, fn_raw, tparams0) = xar_split_fn_hdr(head(tail(form)));
    let (tparams, evars) = xar_partition_tparams(tparams0);
    let params = head(tail(tail(form)));
    let rest = tail(tail(tail(form)));
    let kw = xar_env_kw(env0);
    let cm = xar_env_curmod(env0);
    let fn_name = xar_cpp_fn_name_for(fn_raw, cm, kw);
    let mod_ctx = xar_env_to_mod_ctx(env0);
    let fwd_fns = stbl.get("__cpp_fwd_fns");
    let was_fwd = ((!fwd_fns.is_none()) && fwd_fns.contains_key(fn_name));
    let (tvars, tpset) = xar_cpp_disambig_tparams(tparams, kw, env0, stbl, None);
    let bounds = xar_tparam_bounds(tparams, xar_hdr_constraints(head(tail(form))), None);
    let tdecl = if al_truthy(xar_any_bounds_p(bounds)) {
        xar_cpp_tparams_decl_b(tvars, bounds, stbl, kw, None, None)
    } else {
        xar_cpp_fmt_tparams_decl_opts(tvars, (!al_truthy(was_fwd)), None)
    };
    let evset = (if evars.is_none() { None } else { xar_tparam_strs_to_set(evars, HashMap::new()) });
    let stbl_tp = xar_stbl_with_evset(xar_stbl_with_tpset(stbl, tpset), evset);
    if (!(params.is_none() || pairp(params) || symbolp(params))) {
        concat("inline const auto ", fn_name, " = ", xar_cpp_render_expr(params, env0, stbl), ";\n\n")
    } else {
        let (has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body) = xar_split_defun_parts_ev(rest, evset);
        let (ret_ty_expr, has_rpred, rpred) = if al_truthy(has_ret) {
    xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx)
} else {
    (None, None, None)
};
        let (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1) = xar_cpp_bind_params(params, (kind_tag == "macro"), env0, stbl_tp);
        let is_mac = (kind_tag == "macro");
        let reqs = xar_append_fast(param_reqs, reqs0);
        let ens = (if al_truthy(has_rpred) { cons(rpred, ens0) } else { ens0 });
        let want_ps = (if params.is_none() { None } else { xar_cpp_param_raw_set(params, is_mac, HashMap::new()) });
        let (muts0, used0) = xar_cpp_collect_muts_and_used(body, want_ps, HashMap::new(), HashMap::new());
        let muts = (if (map_keys(muts0).len() == 0) { None } else { muts0 });
        let stbl_in = map_put(map_put(xar_cpp_stbl_in_fn(stbl_tp), "__cpp_muts", muts), "__cpp_cur_ret_ty", None);
        let stbl_fn0 = xar_cpp_record_param_types(pnames, ptypes, stbl_in);
        let stbl_fn = xar_cpp_record_param_lists(pnames, params, is_mac, env1, stbl_fn0);
        let inferred_mv = (if al_truthy(has_ret) { 0 } else { xar_cpp_body_values_arity(body) });
        let multi_ret = al_or(
            (if al_truthy(has_ret) { xar_cpp_multi_ret_ty_p(ret_ty_expr) } else { None }),
            || (inferred_mv >= 2)
        );
        let ret_ann = (if al_truthy(has_ret) { xar_cpp_render_ret_type_tp(ret_ty_expr, kw, env1, stbl_fn, tpset) } else { (if (inferred_mv >= 2) { xar_cpp_tuple_alval_loop(inferred_mv, None) } else { "AlVal" }) });
        let ret_mode = (if ((ret_ann == "AlVal") || (ret_ann.len() == 0)) { "ret" } else { "ret-typed" });
        let stbl_body = if (ret_mode == "ret-typed") {
            map_put(stbl_fn, "__cpp_cur_ret_ty", ret_ann)
        } else {
            map_put(stbl_fn, "__cpp_cur_ret_ty", None)
        };
        let uniq_all = if (al_truthy(has_ret) && al_truthy(xar_ty_is_unique_p(ret_ty_expr))) {
            xar_append_fast(uniq_ps, vec![concat("-> ", ret_ty_expr.to_string())])
        } else {
            uniq_ps
        };
        let cap_s = (if al_truthy(has_cap) { xar_fmt_cap_spec(cap_spec) } else { (if (!evars.is_none()) { string_join(evars, " ") } else { None }) });
        let kind_cmt = (if (kind_tag == "local") { "// local\n" } else { (if al_truthy(is_mac) { "// macro\n" } else { "" }) });
        let cap_cmt = if cap_s.is_none() {
            ""
        } else {
            concat("// effects: ", xar_cpp_sanitize_comment(cap_s, None), "\n")
        };
        let uniq_cmt = if uniq_all.is_none() {
            ""
        } else {
            concat("// !unique: ", xar_cpp_sanitize_comment(string_join(uniq_all, ", "), None), "\n")
        };
        let used1 = if (want_ps.is_none() || reqs.is_none()) {
            used0
        } else {
            xar_cpp_collect_form_refs_in(reqs, want_ps, used0)
        };
        let used2 = if (want_ps.is_none() || ens.is_none()) {
            used1
        } else {
            xar_cpp_collect_form_refs_in(ens, want_ps, used1)
        };
        let used_syms = if (want_ps.is_none() || decs.is_none()) {
            used2
        } else {
            xar_cpp_collect_form_refs_in(decs, want_ps, used2)
        };
        let dec_s = xar_cpp_render_contract_comments(decs, "decreases", env1, stbl_fn, None);
        let req_s = xar_cpp_render_contract_asserts(reqs, "requires", env1, stbl_fn, None);
        let pstr = xar_cpp_fmt_params_def(pnames, ptypes, params, has_rest, used_syms, is_mac);
        let bstr = (if ens.is_none() { xar_cpp_render_stmts(body, ret_mode, 1, env1, stbl_body, multi_ret, None) } else { (if al_truthy(multi_ret) { concat(xar_cpp_render_contract_comments(ens, "ensures", env1, stbl_fn, None), xar_cpp_render_stmts(body, ret_mode, 1, env1, stbl_body, multi_ret, None)) } else { {
            let (res_nm, env_ens) = xar_cpp_env_alloc(sym("result"), env1);
            let stbl_ens = if (stringp(ret_ann) && (!(ret_ann == "AlVal"))) {
                map_put(stbl_fn, concat("__cpp_ltype_", res_nm), ret_ann)
            } else {
                stbl_fn
            };
            let res_bind = if (pairp(body) && tail(body).is_none() && (!al_truthy(xar_cpp_compound_form_p(head(body))))) {
                concat("  const ", ret_ann, " ", res_nm, " = ", xar_cpp_render_ret_expr(head(body), env1, stbl_body), ";\n")
            } else {
                concat("  const ", ret_ann, " ", res_nm, " = [&]() -> ", ret_ann, " {\n", xar_cpp_render_stmts(body, ret_mode, 2, env1, stbl_body, None, None), "  }();\n")
            };
            concat(res_bind, xar_cpp_render_contract_asserts(ens, "ensures", env_ens, stbl_ens, None), "  return ", res_nm, ";\n")
        } }) });
        concat(kind_cmt, cap_cmt, uniq_cmt, tdecl, "[[nodiscard]] ", ret_ann, " ", fn_name, "(", pstr, ") {\n", dec_s, req_s, bstr, "}\n\n")
    }
}

/// Prepare deduplicated C++20 struct field names, constructor param names, and field types (boxing recursive/incomplete types in `AlBox<T>`).
pub fn xar_cpp_prep_struct_fields(fields: Val, env: Val, stbl: Val, kw: Val, tpset: Val, box_set: Val, acc_fn: Val, acc_pn: Val, acc_t: Val, seen_f: Val) -> Val {
    if fields.is_none() {
        (reverse(acc_fn), reverse(acc_pn), reverse(acc_t))
    } else {
        let (fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        let fbase = xar_cpp_sanitize_ident(fsym.to_string(), kw);
        let fnm = (if seen_f.contains_key(fbase) { xar_mangle_fresh(fbase, 2, seen_f, seen_f) } else { fbase });
        let pnm = fnm;
        let stbl_b = if (box_set.is_none() || stbl.is_none()) {
            stbl
        } else {
            map_put(stbl, "__cpp_box_types", box_set)
        };
        let fty = (if al_truthy(has_ty) { xar_cpp_render_type_tp(ty, kw, env, stbl_b, tpset) } else { "AlVal" });
        xar_cpp_prep_struct_fields(tail(fields), env, stbl, kw, tpset, box_set, cons(fnm, acc_fn), cons(pnm, acc_pn), cons(fty, acc_t), map_put(seen_f, fnm, true))
    }
}

/// Format C++20 struct member declarations as 2-space indented `Type field;` lines.
pub fn xar_cpp_struct_field_lines(fnames: Val, ftypes: Val, acc: Val) -> Val {
    if fnames.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_cpp_struct_field_lines(tail(fnames), tail(ftypes), cons(concat("  ", head(ftypes), " ", head(fnames), ";\n"), acc))
    }
}

/// Format constructor parameter declarations as comma-separated `Type name` pairs for C++20 `make_*` helpers.
pub fn xar_cpp_ctor_params(pnames: Val, ftypes: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_cpp_ctor_params(tail(pnames), tail(ftypes), cons(concat(head(ftypes), " ", head(pnames)), acc))
    }
}

/// Format brace-initializer arguments as comma-separated `std::move(param)` items for C++20 constructors.
pub fn xar_cpp_ctor_inits(pnames: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_cpp_ctor_inits(tail(pnames), cons(concat("std::move(", head(pnames), ")"), acc))
    }
}

/// Render `(struct ...)` / `(defstruct ...)` as a C++20 `struct Name { ... };` plus an inline `make_name` constructor unless user-defined.
pub fn xar_cpp_render_defstruct_env(form: Val, env: Val, stbl: Val, fwd_types: Val, box_set: Val) -> Val {
    let (_ssym, sname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let slow = string_downcase(sname_raw);
    let cname = xar_cpp_decl_pascal(sname_raw, cm, stbl, kw);
    let was_fwd = ((!fwd_types.is_none()) && fwd_types.contains_key(slow));
    let (tvars, tpset) = xar_cpp_disambig_tparams(tparams, kw, env, stbl, vec![cname]);
    let tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, (!al_truthy(was_fwd)), None);
    let tdecl_ctor = xar_cpp_fmt_tparams_decl(tvars, None);
    let tuse = xar_cpp_fmt_tparams_use(tvars);
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let fields = xar_struct_fields_ctx(
        form,
        stbl_tp,
        (if tpset.is_none() { HashMap::new() } else { tpset }),
        xar_env_to_mod_ctx(env)
    );
    let bset = map_put((if box_set.is_none() { HashMap::new() } else { box_set }), slow, true);
    let (fnames, pnames, ftypes) = xar_cpp_prep_struct_fields(fields, env, stbl_tp, kw, tpset, bset, None, None, None, HashMap::new());
    let sdef = if fnames.is_none() {
        concat(tdecl, "struct ", cname, " {};\n\n")
    } else {
        concat(tdecl, "struct ", cname, " {\n", xar_cpp_struct_field_lines(fnames, ftypes, None), "};\n\n")
    };
    let make_raw = concat("make-", sname_raw);
    let user_has_make = (!xar_env_rmap(env).get(make_raw).is_none());
    let make_fn = xar_cpp_sanitize_ident(make_raw, kw);
    let ctor = if al_truthy(user_has_make) {
        ""
    } else {
        concat(tdecl_ctor, "[[nodiscard]] inline ", cname, tuse, " ", make_fn, "(", xar_cpp_ctor_params(pnames, ftypes, None), ") {\n", "  return ", cname, tuse, "{", xar_cpp_ctor_inits(pnames, None), "};\n", "}\n\n")
    };
    concat(sdef, ctor)
}

/// Collect PascalCase names of a `data`/`deftype` ADT and all its variants for seeding template-parameter disambiguation.
pub fn xar_cpp_data_decl_names(variants: Val, tname: Val, cm: Val, stbl: Val, kw: Val, single_same: Val, acc: Val) -> Val {
    if variants.is_none() {
        cons(tname, acc)
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let vname0 = xar_cpp_decl_pascal(vraw, cm, stbl, kw);
        let vname = if ((!al_truthy(single_same)) && (vname0 == tname)) {
            concat(vname0, "Variant")
        } else {
            vname0
        };
        xar_cpp_data_decl_names(tail(variants), tname, cm, stbl, kw, single_same, cons(vname, cons(vname0, acc)))
    }
}

/// Check whether a type AST expression references any type name in `tset` (for recursive or forward-referenced types).
pub fn xar_cpp_ty_refs_set_p(ty: Val, tset: Val) -> Val {
    if tset.is_none() {
        None
    } else if symbolp(ty) {
        let (_isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        tset.contains_key(nm)
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        if tset.contains_key(hn) {
            true
        } else if ((hn == "?") || (hn == "tuple") || (hn == "pair") || (hn == "struct")) {
            xar_cpp_ty_list_refs_set_p(tail(ty), tset)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether any type expression in a list references a type in `tset`.
pub fn xar_cpp_ty_list_refs_set_p(tys: Val, tset: Val) -> Val {
    if (!pairp(tys)) {
        None
    } else if al_truthy(xar_cpp_ty_refs_set_p(head(tys), tset)) {
        true
    } else {
        xar_cpp_ty_list_refs_set_p(tail(tys), tset)
    }
}

/// Collect into `acc` every type name from `cand-set` referenced directly (or inside `?`/`pair`/`tuple`) by `ty`.
pub fn xar_cpp_collect_ty_refs(ty: Val, cand_set: Val, acc: Val) -> Val {
    if cand_set.is_none() {
        acc
    } else if symbolp(ty) {
        let (_isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        if cand_set.contains_key(nm) {
            map_put(acc, nm, true)
        } else {
            acc
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let a1 = (if cand_set.contains_key(hn) { map_put(acc, hn, true) } else { acc });
        xar_cpp_collect_ty_list_refs(tail(ty), cand_set, a1)
    } else {
        acc
    }
}

/// Collect type references across a list of type expressions.
pub fn xar_cpp_collect_ty_list_refs(tys: Val, cand_set: Val, acc: Val) -> Val {
    if (!pairp(tys)) {
        acc
    } else {
        xar_cpp_collect_ty_list_refs(tail(tys), cand_set, xar_cpp_collect_ty_refs(head(tys), cand_set, acc))
    }
}

/// Collect type references from a list of struct/variant field descriptors.
pub fn xar_cpp_collect_fields_ty_refs(fields: Val, cand_set: Val, acc: Val) -> Val {
    if (!pairp(fields)) {
        acc
    } else {
        let (_fs, has_ty, ty) = xar_split_typed_item(head(fields));
        xar_cpp_collect_fields_ty_refs(tail(fields), cand_set, (if al_truthy(has_ty) { xar_cpp_collect_ty_refs(ty, cand_set, acc) } else { acc }))
    }
}

/// Collect type references across all variants of a `(data ...)` / `(deftype ...)` form.
pub fn xar_cpp_collect_variants_ty_refs(vs: Val, cand_set: Val, acc: Val) -> Val {
    if (!pairp(vs)) {
        acc
    } else {
        let v = head(vs);
        xar_cpp_collect_variants_ty_refs(tail(vs), cand_set, (if pairp(v) { xar_cpp_collect_fields_ty_refs(tail(v), cand_set, acc) } else { acc }))
    }
}

/// Test whether any variant field in a `(data ...)` / `(deftype ...)` form references `tlow` (self-recursive ADT).
pub fn xar_cpp_fields_ref_self_p(fields: Val, tlow: Val) -> Val {
    if (!pairp(fields)) {
        None
    } else {
        let (_fs, has_ty, ty) = xar_split_typed_item(head(fields));
        if (al_truthy(has_ty) && al_truthy(xar_cpp_ty_refs_set_p(ty, map_put(HashMap::new(), tlow, true)))) {
            true
        } else {
            xar_cpp_fields_ref_self_p(tail(fields), tlow)
        }
    }
}

/// Test whether any variant of an ADT is self-recursive.
pub fn xar_cpp_data_is_self_rec_p(variants: Val, tlow: Val) -> Val {
    if (!pairp(variants)) {
        None
    } else {
        let v = head(variants);
        if (pairp(v) && al_truthy(xar_cpp_fields_ref_self_p(tail(v), tlow))) {
            true
        } else {
            xar_cpp_data_is_self_rec_p(tail(variants), tlow)
        }
    }
}

/// Collect variant type expressions (`Variant` or `Variant<A>`) for `using Name = std::variant<...>;`.
pub fn xar_cpp_data_variant_types(variants: Val, tname: Val, tvars: Val, cm: Val, stbl: Val, kw: Val, single_same: Val, acc: Val) -> Val {
    if variants.is_none() {
        reverse(acc)
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let vname0 = xar_cpp_decl_pascal(vraw, cm, stbl, kw);
        let vname = if ((!al_truthy(single_same)) && (vname0 == tname)) {
            concat(vname0, "Variant")
        } else {
            vname0
        };
        let tuse = xar_cpp_fmt_tparams_use(tvars);
        xar_cpp_data_variant_types(tail(variants), tname, tvars, cm, stbl, kw, single_same, cons(concat(vname, tuse), acc))
    }
}

/// Emit forward `struct Variant;` declarations (with `= AlVal` defaults on first decl) for recursive or forward-referenced C++20 ADTs.
pub fn xar_cpp_render_data_fwd_decls(variants: Val, tname: Val, tvars: Val, cm: Val, stbl: Val, kw: Val, single_same: Val, acc: Val) -> Val {
    if variants.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let vname0 = xar_cpp_decl_pascal(vraw, cm, stbl, kw);
        let vname = if ((!al_truthy(single_same)) && (vname0 == tname)) {
            concat(vname0, "Variant")
        } else {
            vname0
        };
        let tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, true, None);
        xar_cpp_render_data_fwd_decls(tail(variants), tname, tvars, cm, stbl, kw, single_same, cons(concat(tdecl, "struct ", vname, ";\n"), acc))
    }
}

/// Render each `(data ...)` / `(deftype ...)` ADT variant as a C++20 `struct` definition.
pub fn xar_cpp_render_data_variants(variants: Val, env: Val, tname: Val, tvars: Val, tpset: Val, stbl: Val, kw: Val, single_same: Val, with_defs: Val, box_set: Val, acc: Val) -> Val {
    if variants.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let vname0 = xar_cpp_decl_pascal(vraw, xar_env_curmod(env), stbl, kw);
        let vname = if ((!al_truthy(single_same)) && (vname0 == tname)) {
            concat(vname0, "Variant")
        } else {
            vname0
        };
        let fields = (if pairp(v) { tail(v) } else { None });
        let tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, with_defs, None);
        let (fnames, _pnames, ftypes) = xar_cpp_prep_struct_fields(fields, env, stbl, kw, tpset, box_set, None, None, None, HashMap::new());
        let vdef = if fnames.is_none() {
            concat(tdecl, "struct ", vname, " {};\n\n")
        } else {
            concat(tdecl, "struct ", vname, " {\n", xar_cpp_struct_field_lines(fnames, ftypes, None), "};\n\n")
        };
        xar_cpp_render_data_variants(tail(variants), env, tname, tvars, tpset, stbl, kw, single_same, with_defs, box_set, cons(vdef, acc))
    }
}

/// Render an algebraic `(data ...)` / `(deftype ...)` type as variant structs + `using Name = std::variant<...>;` (or `std::monostate` when empty).
pub fn xar_cpp_render_data_env(form: Val, env: Val, stbl: Val, fwd_types: Val, box_set: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let tlow = string_downcase(tname_raw);
    let tname = xar_cpp_decl_pascal(tname_raw, cm, stbl, kw);
    let vs = tail(tail(form));
    let single_same = if pairp(vs) {
        if tail(vs).is_none() {
            {
                let v0 = head(vs);
                let vraw = (if pairp(v0) { head(v0).to_string() } else { v0.to_string() });
                (xar_cpp_decl_pascal(vraw, cm, stbl, kw) == tname)
            }
        } else {
            None
        }
    } else {
        None
    };
    let decl_names = xar_cpp_data_decl_names(vs, tname, cm, stbl, kw, single_same, None);
    let was_fwd = ((!fwd_types.is_none()) && fwd_types.contains_key(tlow));
    let (tvars, tpset) = xar_cpp_disambig_tparams(tparams, kw, env, stbl, decl_names);
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let tdecl_def = xar_cpp_fmt_tparams_decl_opts(tvars, true, None);
    let is_rec = if (!al_truthy(single_same)) {
        (if (!vs.is_none()) { xar_cpp_data_is_self_rec_p(vs, tlow) } else { None })
    } else {
        None
    };
    let vtypes = xar_cpp_data_variant_types(vs, tname, tvars, cm, stbl, kw, single_same, None);
    let bset = map_put((if box_set.is_none() { HashMap::new() } else { box_set }), tlow, true);
    let alias_def = (if al_truthy(single_same) { "" } else { (if vtypes.is_none() { concat(tdecl_def, "using ", tname, " = std::monostate;\n\n") } else { concat(tdecl_def, "using ", tname, " = std::variant<", string_join(vtypes, ", "), ">;\n\n") }) });
    if al_truthy(was_fwd) {
        xar_cpp_render_data_variants(vs, env, tname, tvars, tpset, stbl_tp, kw, single_same, None, bset, None)
    } else if al_truthy(is_rec) {
        concat(xar_cpp_render_data_fwd_decls(vs, tname, tvars, cm, stbl, kw, single_same, None), alias_def, xar_cpp_render_data_variants(vs, env, tname, tvars, tpset, stbl_tp, kw, single_same, None, bset, None))
    } else {
        concat(xar_cpp_render_data_variants(vs, env, tname, tvars, tpset, stbl_tp, kw, single_same, true, bset, None), alias_def)
    }
}

/// Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a C++20 `using` alias.
pub fn xar_cpp_render_type_alias_env(form: Val, env: Val, stbl: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let cname = xar_cpp_decl_pascal(tname_raw, xar_env_curmod(env), stbl, kw);
    let (tvars, tpset) = xar_cpp_disambig_tparams(tparams, kw, env, stbl, vec![cname]);
    let tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, true, None);
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let rhs = xar_cpp_render_type_tp(head(tail(tail(form))), kw, env, stbl_tp, tpset);
    concat(tdecl, "using ", cname, " = ", rhs, ";\n\n")
}

/// Render `(import ...)` forms as clean C++20 `// using ...` / `// namespace ...` comments.
pub fn xar_cpp_render_import(args: Val, kw: Val) -> Val {
    if (args.is_none() || (!symbolp(head(args)))) {
        ""
    } else {
        let mraw = head(args).to_string();
        let ns = xar_cpp_fmt_mod_path(mraw, kw);
        let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(args), None, None, None, None);
        if (al_truthy(has_on) && al_truthy(xar_proper_list_p(onlys))) {
            concat("// using ", xar_cpp_sanitize_comment(concat(ns, "::{", string_join(xar_export_names(onlys, None), ", "), "}"), None), "\n")
        } else if al_truthy(has_al) {
            concat("// namespace ", xar_cpp_sanitize_comment(concat(xar_cpp_sanitize_ident(alias.to_string(), kw), " = ", ns), None), "  (import ", xar_cpp_sanitize_comment(mraw, None), ")\n")
        } else {
            concat("// using namespace ", xar_cpp_sanitize_comment(ns, None), "  (import ", xar_cpp_sanitize_comment(mraw, None), ")\n")
        }
    }
}

/// Compute last-definition indices for value/type deduplication plus the set of raw value names defined in this scope.
pub fn xar_cpp_scope_last_defs(forms: Val, idx: Val, env: Val, stbl: Val, last_val: Val, last_ty: Val, all_tys: Val, raw_vals: Val) -> Val {
    if forms.is_none() {
        (last_val, last_ty, all_tys, raw_vals)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        let kw = xar_env_kw(env);
        let cm = xar_env_curmod(env);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_cpp_scope_last_defs(rem, al_wrap((idx + 1)), env, stbl, last_val, last_ty, all_tys, raw_vals)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if al_truthy(xar_cpp_is_fn_or_macro_p(f)) {
                let (fraw, _kt) = xar_cpp_fn_form_info(f);
                let cn = xar_cpp_fn_name_for(fraw, cm, kw);
                xar_cpp_scope_last_defs(rem, al_wrap((idx + 1)), env, stbl, map_put(last_val, cn, idx), last_ty, all_tys, map_put(raw_vals, fraw, true))
            } else if ((hn == "defvar") && (flen >= 2) && symbolp(head(tail(f)))) {
                let raw = head(tail(f)).to_string();
                let vn = xar_cpp_sanitize_ident(raw, kw);
                xar_cpp_scope_last_defs(rem, al_wrap((idx + 1)), env, stbl, map_put(last_val, vn, idx), last_ty, all_tys, map_put(raw_vals, raw, true))
            } else if ((al_truthy(xar_str_eq2(hn, "struct", "defstruct")) ||
                    al_truthy(xar_str_eq2(hn, "data", "deftype")) ||
                    (hn == "type")) &&
                (flen >= 2) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_ts, traw, _tps) = xar_split_type_hdr(head(tail(f)));
                let cn = xar_cpp_decl_pascal(traw, cm, stbl, kw);
                let tlow = string_downcase(traw);
                xar_cpp_scope_last_defs(rem, al_wrap((idx + 1)), env, stbl, last_val, map_put(last_ty, cn, idx), (if (hn == "type") { all_tys } else { map_put(all_tys, tlow, true) }), raw_vals)
            } else {
                xar_cpp_scope_last_defs(rem, al_wrap((idx + 1)), env, stbl, last_val, last_ty, all_tys, raw_vals)
            }
        }
    }
}

/// Collect raw names of functions, macros, and `defvar`s directly defined inside a module body.
pub fn xar_cpp_mod_local_vals(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if al_truthy(xar_cpp_is_fn_or_macro_p(f)) {
            let (fraw, _kt) = xar_cpp_fn_form_info(f);
            xar_cpp_mod_local_vals(rem, map_put(acc, fraw, true))
        } else if (pairp(f) &&
            symbolp(head(f)) &&
            al_eq(head(f), sym("defvar")) &&
            pairp(tail(f)) &&
            symbolp(head(tail(f)))) {
            xar_cpp_mod_local_vals(rem, map_put(acc, head(tail(f)).to_string(), true))
        } else {
            xar_cpp_mod_local_vals(rem, acc)
        }
    }
}

/// Check whether an expression references any symbol in `outer-vals` that is not shadowed by `local-vals`.
pub fn xar_cpp_expr_refs_outer_p(expr: Val, outer_vals: Val, local_vals: Val) -> Val {
    if symbolp(expr) {
        let s = expr.to_string();
        (outer_vals.contains_key(s) && (!local_vals.contains_key(s)))
    } else if (!pairp(expr)) {
        None
    } else if (symbolp(head(expr)) &&
        (al_eq(head(expr), sym("quote")) || al_eq(head(expr), sym("quasiquote")))) {
        None
    } else {
        al_or(
            xar_cpp_expr_refs_outer_p(head(expr), outer_vals, local_vals),
            || xar_cpp_expr_refs_outer_p(tail(expr), outer_vals, local_vals)
        )
    }
}

/// Check whether an inline `(module ...)` body references any enclosing-scope `def`/`defmacro`/`defvar`.
pub fn xar_cpp_mod_refs_outer_p(mod_body: Val, raw_vals: Val) -> Val {
    if (map_keys(raw_vals).len() == 0) {
        None
    } else {
        let lvals = xar_cpp_mod_local_vals(mod_body, HashMap::new());
        xar_cpp_expr_refs_outer_p(mod_body, raw_vals, lvals)
    }
}

/// Test whether a top-level/module form is a type declaration (`struct`/`defstruct`/`data`/`deftype`/`type`).
pub fn xar_cpp_type_decl_form_p(f: Val) -> Val {
    if pairp(f) {
        if symbolp(head(f)) {
            {
                let hn = head(f).to_string();
                let flen = xar_proper_list_len(f);
                al_or(
                    if al_truthy(al_or(xar_str_eq2(hn, "struct", "defstruct"), || xar_str_eq2(hn, "data", "deftype"))) {
                        (
                            (flen >= 2) &&
                            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))
                        )
                    } else {
                        None
                    },
                    || (
                        (hn == "type") &&
                        (
                            (flen >= 3) &&
                            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))
                        )
                    )
                )
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Identify sibling `struct`/`data` types referenced before their definition so they get forward declarations and `AlBox<T>` boxing.
pub fn xar_cpp_find_fwd_types(forms: Val, idx: Val, last_ty: Val, all_tys: Val, defined: Val, env: Val, stbl: Val, need_fwd: Val) -> Val {
    if forms.is_none() {
        need_fwd
    } else {
        let f = head(forms);
        let rem = tail(forms);
        let kw = xar_env_kw(env);
        let cm = xar_env_curmod(env);
        if (!al_truthy(xar_cpp_type_decl_form_p(f))) {
            xar_cpp_find_fwd_types(rem, al_wrap((idx + 1)), last_ty, all_tys, defined, env, stbl, need_fwd)
        } else {
            let hn = head(f).to_string();
            let (_ts, traw, _tps) = xar_split_type_hdr(head(tail(f)));
            let cn = xar_cpp_decl_pascal(traw, cm, stbl, kw);
            let tlow = string_downcase(traw);
            if (!(last_ty.get(cn) == idx)) {
                xar_cpp_find_fwd_types(rem, al_wrap((idx + 1)), last_ty, all_tys, defined, env, stbl, need_fwd)
            } else {
                let refs = (if al_truthy(xar_str_eq2(hn, "struct", "defstruct")) { {
                    let fields = xar_struct_fields_ctx(f, stbl, HashMap::new(), xar_env_to_mod_ctx(env));
                    xar_cpp_collect_fields_ty_refs(fields, all_tys, HashMap::new())
                } } else { (if al_truthy(xar_str_eq2(hn, "data", "deftype")) { xar_cpp_collect_variants_ty_refs(tail(tail(f)), all_tys, HashMap::new()) } else { (if (hn == "type") { xar_cpp_collect_ty_refs(head(tail(tail(f))), all_tys, HashMap::new()) } else { HashMap::new() }) }) });
                let nf2 = xar_cpp_mark_undef_refs(map_keys(refs), defined, tlow, need_fwd);
                xar_cpp_find_fwd_types(rem, al_wrap((idx + 1)), last_ty, all_tys, map_put(defined, tlow, true), env, stbl, nf2)
            }
        }
    }
}

/// Add any referenced type in `ks` that is neither already defined nor equal to `self-low` into `need-fwd`.
pub fn xar_cpp_mark_undef_refs(ks: Val, defined: Val, self_low: Val, need_fwd: Val) -> Val {
    if ks.is_none() {
        need_fwd
    } else {
        let k = head(ks);
        xar_cpp_mark_undef_refs(tail(ks), defined, self_low, if ((k == self_low) || defined.contains_key(k)) {
            need_fwd
        } else {
            map_put(need_fwd, k, true)
        })
    }
}

/// Emit forward declarations (`struct B;` or variant structs + `using B = std::variant<...>;`) for sibling types referenced before definition.
pub fn xar_cpp_emit_fwd_types_loop(forms: Val, idx: Val, last_ty: Val, need_fwd: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if forms.is_none() {
        if acc.is_none() {
            ""
        } else {
            concat(bytes_concat(reverse(acc)), "\n")
        }
    } else {
        let f = head(forms);
        let rem = tail(forms);
        let kw = xar_env_kw(env);
        let cm = xar_env_curmod(env);
        if (!al_truthy(xar_cpp_type_decl_form_p(f))) {
            xar_cpp_emit_fwd_types_loop(rem, al_wrap((idx + 1)), last_ty, need_fwd, env, stbl, acc)
        } else {
            let hn = head(f).to_string();
            let (_ts, traw, tparams) = xar_split_type_hdr(head(tail(f)));
            let cn = xar_cpp_decl_pascal(traw, cm, stbl, kw);
            let tlow = string_downcase(traw);
            if ((!(last_ty.get(cn) == idx)) || (!need_fwd.contains_key(tlow))) {
                xar_cpp_emit_fwd_types_loop(rem, al_wrap((idx + 1)), last_ty, need_fwd, env, stbl, acc)
            } else if al_truthy(xar_str_eq2(hn, "struct", "defstruct")) {
                let (tvars, _tpset) = xar_cpp_disambig_tparams(tparams, kw, env, stbl, vec![cn]);
                let tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, true, None);
                xar_cpp_emit_fwd_types_loop(rem, al_wrap((idx + 1)), last_ty, need_fwd, env, stbl, cons(concat(tdecl, "struct ", cn, ";\n"), acc))
            } else if al_truthy(xar_str_eq2(hn, "data", "deftype")) {
                let vs = tail(tail(f));
                let single_same = if pairp(vs) {
                    if tail(vs).is_none() {
                        {
                            let v0 = head(vs);
                            let vraw = (if pairp(v0) { head(v0).to_string() } else { v0.to_string() });
                            (xar_cpp_decl_pascal(vraw, cm, stbl, kw) == cn)
                        }
                    } else {
                        None
                    }
                } else {
                    None
                };
                let decl_names = xar_cpp_data_decl_names(vs, cn, cm, stbl, kw, single_same, None);
                let (tvars, _tpset) = xar_cpp_disambig_tparams(tparams, kw, env, stbl, decl_names);
                let tdecl = xar_cpp_fmt_tparams_decl_opts(tvars, true, None);
                let vtypes = xar_cpp_data_variant_types(vs, cn, tvars, cm, stbl, kw, single_same, None);
                let vfwds = xar_cpp_render_data_fwd_decls(vs, cn, tvars, cm, stbl, kw, single_same, None);
                let alias = (if al_truthy(single_same) { "" } else { (if vtypes.is_none() { concat(tdecl, "using ", cn, " = std::monostate;\n") } else { concat(tdecl, "using ", cn, " = std::variant<", string_join(vtypes, ", "), ">;\n") }) });
                xar_cpp_emit_fwd_types_loop(rem, al_wrap((idx + 1)), last_ty, need_fwd, env, stbl, cons(concat(vfwds, alias), acc))
            } else {
                xar_cpp_emit_fwd_types_loop(rem, al_wrap((idx + 1)), last_ty, need_fwd, env, stbl, acc)
            }
        }
    }
}

/// Partition `forms` into Pass 1 (exports, imports, types, and modules in source order) and Pass 2 (`def`/`defmacro`/`defvar`/split module values/exprs).
pub fn xar_cpp_partition_scope(forms: Val, idx: Val, raw_vals: Val, p1: Val, p2: Val, split_mods: Val) -> Val {
    if forms.is_none() {
        (reverse(p1), reverse(p2), split_mods)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        let is_pair = (pairp(f) && symbolp(head(f)));
        let hn = (if al_truthy(is_pair) { head(f).to_string() } else { "" });
        let flen = (if al_truthy(is_pair) { xar_proper_list_len(f) } else { 0 });
        let is_mod = if al_truthy(is_pair) {
            ((hn == "module") && ((flen >= 2) && symbolp(head(tail(f)))))
        } else {
            None
        };
        if al_truthy(is_mod) {
            if al_truthy(xar_cpp_mod_refs_outer_p(tail(tail(f)), raw_vals)) {
                xar_cpp_partition_scope(rem, al_wrap((idx + 1)), raw_vals, cons(cons(idx, f), p1), cons(cons(idx, f), p2), map_put(split_mods, idx, true))
            } else {
                xar_cpp_partition_scope(rem, al_wrap((idx + 1)), raw_vals, cons(cons(idx, f), p1), p2, split_mods)
            }
        } else if (al_truthy(xar_cpp_type_decl_form_p(f)) ||
            al_truthy(xar_trait_form_p(f)) ||
            (al_truthy(is_pair) &&
                ((hn == "import") || (hn == "export") || (hn == "extern-c") || (hn == "export-c")))) {
            xar_cpp_partition_scope(rem, al_wrap((idx + 1)), raw_vals, cons(cons(idx, f), p1), p2, split_mods)
        } else {
            xar_cpp_partition_scope(rem, al_wrap((idx + 1)), raw_vals, p1, cons(cons(idx, f), p2), split_mods)
        }
    }
}

/// Build the set of `all-tys` minus `defined` (i.e. types in this scope not yet defined at the current Pass-1 point).
pub fn xar_cpp_diff_sets(ks: Val, defined: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        xar_cpp_diff_sets(tail(ks), defined, (if defined.contains_key(k) { acc } else { map_put(acc, k, true) }))
    }
}

/// Render the Pass 1 (type/import/export) half of a split `(module ...)` and return saved state for its Pass 2 half.
pub fn xar_cpp_render_module_p1(form: Val, env: Val, stbl: Val, annotate: Val, docmap: Val, doc_pfx: Val) -> Val {
    let mname = head(tail(form)).to_string();
    let mlow = string_downcase(mname);
    let kw = xar_env_kw(env);
    let ns = xar_cpp_fmt_mod_path(mname, kw);
    let body = tail(tail(form));
    let menv0 = xar_env_with_mod(
        xar_env_with_used(xar_cpp_env_empty(stbl), xar_env_used(env)),
        mlow,
        HashMap::new(),
        HashMap::new()
    );
    let menv = xar_cpp_env_seed_top_defs(body, menv0);
    let (last_val, last_ty, all_tys, raw_vals) = xar_cpp_scope_last_defs(body, 0, menv, stbl, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
    let (mp1, mp2, msplit) = xar_cpp_partition_scope(body, 0, raw_vals, None, None, HashMap::new());
    let need_fwd = xar_cpp_find_fwd_types(body, 0, last_ty, all_tys, HashMap::new(), menv, stbl, HashMap::new());
    let type_fwds = xar_cpp_emit_fwd_types_loop(body, 0, last_ty, need_fwd, menv, stbl, None);
    let (menv1, mp1_str, msplit_st) = xar_cpp_render_pass1(mp1, last_ty, all_tys, need_fwd, HashMap::new(), msplit, HashMap::new(), stbl, annotate, menv, docmap, doc_pfx, None);
    let p1_inner = concat(type_fwds, mp1_str);
    let p1_code = if (p1_inner.len() == 0) {
        ""
    } else {
        concat("namespace ", ns, " {\n\n", p1_inner, "}  // namespace ", ns, "\n\n")
    };
    let state = vec![ns, body, menv1, last_val, mp2, msplit, msplit_st, doc_pfx, (p1_code.len() > 0)];
    (p1_code, state)
}

/// Render Pass 1 forms (exports, imports, types, and modules in source order) before function forward decls.
pub fn xar_cpp_render_pass1(items: Val, last_ty: Val, all_tys: Val, fwd_types: Val, defined: Val, split_mods: Val, split_states: Val, stbl: Val, annotate: Val, env: Val, docmap: Val, doc_pfx: Val, acc: Val) -> Val {
    if items.is_none() {
        (env, bytes_concat(reverse(acc)), split_states)
    } else {
        let item = head(items);
        let idx = head(item);
        let f = tail(item);
        let rem = tail(items);
        let hn = (if (pairp(f) && symbolp(head(f))) { head(f).to_string() } else { "" });
        let kw = xar_env_kw(env);
        let cm = xar_env_curmod(env);
        if (hn == "import") {
            let env2 = xar_cpp_env_apply_import(env, f, stbl);
            let code = xar_cpp_render_import(tail(f), kw);
            let next_is_imp = (
                pairp(rem) &&
                (
                    pairp(tail(head(rem))) &&
                    (symbolp(head(tail(head(rem)))) && (head(tail(head(rem))).to_string() == "import"))
                )
            );
            let code2 = (if ((!al_truthy(next_is_imp)) && (code.len() > 0)) { concat(code, "\n") } else { code });
            let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
            xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env2, docmap, doc_pfx, cons(code2, cons(ann, acc)))
        } else if (hn == "export") {
            let code = concat("// export: ", xar_cpp_sanitize_comment(string_join(xar_export_names(tail(f), None), ", "), None), "\n\n");
            let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
            xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(ann, acc)))
        } else if (hn == "extern-c") {
            let code = xar_render_extern_c(f, env, "cpp");
            let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
            xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(ann, acc)))
        } else if (hn == "export-c") {
            let code = xar_render_export_c(f, env, "cpp");
            let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
            xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(ann, acc)))
        } else if al_truthy(xar_trait_form_p(f)) {
            let code = xar_cpp_render_trait_env(f, env, stbl);
            let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
            let doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx);
            xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
        } else if (hn == "module") {
            let cpfx = (if (doc_pfx == "t:") { concat("m:", idx.to_string(), ":") } else { "" });
            if split_mods.contains_key(idx) {
                let (p1_code, mstate) = xar_cpp_render_module_p1(f, env, stbl, annotate, docmap, cpfx);
                let ann = (if (al_truthy(annotate) && (p1_code.len() > 0)) { xar_cpp_annotate_line(f) } else { "" });
                let doc = (if (p1_code.len() > 0) { xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx) } else { "" });
                let acc2 = (if (p1_code.len() > 0) { cons(p1_code, cons(doc, cons(ann, acc))) } else { acc });
                xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, map_put(split_states, idx, mstate), stbl, annotate, env, docmap, doc_pfx, acc2)
            } else {
                let code = xar_cpp_render_module_env(f, env, stbl, annotate, docmap, cpfx);
                let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
                let doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx);
                xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
            }
        } else {
            let (_ts, traw, _tps) = xar_split_type_hdr(head(tail(f)));
            let cn = xar_cpp_decl_pascal(traw, cm, stbl, kw);
            let tlow = string_downcase(traw);
            if (!(last_ty.get(cn) == idx)) {
                xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, defined, split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, acc)
            } else {
                let undef_set = xar_cpp_diff_sets(map_keys(all_tys), defined, HashMap::new());
                let code = (if al_truthy(xar_str_eq2(hn, "struct", "defstruct")) { xar_cpp_render_defstruct_env(f, env, stbl, fwd_types, undef_set) } else { (if al_truthy(xar_str_eq2(hn, "data", "deftype")) { xar_cpp_render_data_env(f, env, stbl, fwd_types, undef_set) } else { xar_cpp_render_type_alias_env(f, env, stbl) }) });
                let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
                let doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx);
                xar_cpp_render_pass1(rem, last_ty, all_tys, fwd_types, map_put(defined, tlow, true), split_mods, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
            }
        }
    }
}

/// Add both bare symbol and trailing `/member` suffix into `acc` so cross-module references match split-module forward decls.
pub fn xar_cpp_add_member_refs(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let s = head(ks);
        let sl = xar_last_slash_loop(s, 0, s.len(), -1);
        let a1 = map_put(acc, s, true);
        let a2 = if ((sl > 0) && (al_wrap((sl + 1)) < s.len())) {
            map_put(a1, (&s[al_wrap((sl + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), true)
        } else {
            a1
        };
        xar_cpp_add_member_refs(tail(ks), a2)
    }
}

/// Collect prototypes for functions inside a split module referenced by any earlier form in the enclosing scope.
pub fn xar_cpp_collect_mod_needed_protos(body: Val, idx: Val, last_val: Val, want_refs: Val, menv: Val, stbl: Val, acc: Val) -> Val {
    if body.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let f = head(body);
        let kw = xar_env_kw(menv);
        let cm = xar_env_curmod(menv);
        let (fraw, ktag) = xar_cpp_fn_form_info(f);
        let is_surv = ((!fraw.is_none()) && (last_val.get(xar_cpp_fn_name_for(fraw, cm, kw)) == idx));
        let proto = if (al_truthy(is_surv) && want_refs.contains_key(fraw)) {
            xar_cpp_render_defun_proto(f, ktag, menv, stbl)
        } else {
            ""
        };
        let acc2 = (if (proto.len() > 0) { cons(proto, acc) } else { acc });
        xar_cpp_collect_mod_needed_protos(tail(body), al_wrap((idx + 1)), last_val, want_refs, menv, stbl, acc2)
    }
}

/// Emit `namespace M { protos... }` forward decls for split modules whose functions are referenced by earlier enclosing forms.
pub fn xar_cpp_emit_split_mod_fwds(forms: Val, idx: Val, split_mods: Val, split_states: Val, seen_refs: Val, stbl: Val, acc: Val) -> Val {
    if forms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if split_mods.contains_key(idx) {
            let st = split_states.get(idx);
            let ns = al_at(st, 0);
            let body = al_at(st, 1);
            let menv1 = al_at(st, 2);
            let mlast_val = al_at(st, 3);
            let want = xar_cpp_add_member_refs(map_keys(seen_refs), HashMap::new());
            let protos = xar_cpp_collect_mod_needed_protos(body, 0, mlast_val, want, menv1, stbl, None);
            let blk = if (protos.len() == 0) {
                ""
            } else {
                concat("namespace ", ns, " {\n", protos, "}  // namespace ", ns, "\n\n")
            };
            let seen2 = xar_cpp_collect_form_refs(f, seen_refs);
            xar_cpp_emit_split_mod_fwds(rem, al_wrap((idx + 1)), split_mods, split_states, seen2, stbl, (if (blk.len() > 0) { cons(blk, acc) } else { acc }))
        } else {
            let skip = (
                pairp(f) &&
                (symbolp(head(f)) && (al_eq(head(f), sym("export")) || al_eq(head(f), sym("import"))))
            );
            let seen2 = (if al_truthy(skip) { seen_refs } else { xar_cpp_collect_form_refs(f, seen_refs) });
            xar_cpp_emit_split_mod_fwds(rem, al_wrap((idx + 1)), split_mods, split_states, seen2, stbl, acc)
        }
    }
}

/// Render the Pass 2 (value definitions, internal forward decls, and init blocks) half of a split `(module ...)`.
pub fn xar_cpp_render_module_p2(mstate: Val, stbl: Val, annotate: Val, docmap: Val) -> Val {
    let ns = al_at(mstate, 0);
    let body = al_at(mstate, 1);
    let menv1 = al_at(mstate, 2);
    let mlast_val = al_at(mstate, 3);
    let mp2 = al_at(mstate, 4);
    let msplit = al_at(mstate, 5);
    let msplit_st = al_at(mstate, 6);
    let cpfx = al_at(mstate, 7);
    let (mfn_fwds, mfwd_set) = xar_cpp_collect_fwd_decls_loop(body, 0, mlast_val, None, HashMap::new(), menv1, stbl, None, HashMap::new());
    let msplit_fwds = if (map_keys(msplit).len() == 0) {
        ""
    } else {
        xar_cpp_emit_split_mod_fwds(body, 0, msplit, msplit_st, HashMap::new(), stbl, None)
    };
    let mp2_str = xar_cpp_render_pass2(mp2, mlast_val, msplit_st, map_put(stbl, "__cpp_fwd_fns", mfwd_set), annotate, menv1, docmap, cpfx, None);
    let inner = concat(mfn_fwds, msplit_fwds, mp2_str);
    if (inner.len() == 0) {
        ""
    } else {
        concat("namespace ", ns, " {\n\n", inner, "}  // namespace ", ns, "\n\n")
    }
}

/// Render Pass 2 forms (`def`/`defmacro`/`defvar`/split module values/top-level exprs) skipping shadowed redefinitions.
pub fn xar_cpp_render_pass2(items: Val, last_val: Val, split_states: Val, stbl: Val, annotate: Val, env: Val, docmap: Val, doc_pfx: Val, acc: Val) -> Val {
    if items.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let item = head(items);
        let idx = head(item);
        let f = tail(item);
        let rem = tail(items);
        let kw = xar_env_kw(env);
        let cm = xar_env_curmod(env);
        if al_truthy(xar_impl_form_p(f)) {
            let code = xar_cpp_render_impl_env(f, env, stbl);
            let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
            let doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx);
            xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
        } else if al_truthy(xar_cpp_is_fn_or_macro_p(f)) {
            let (fraw, ktag) = xar_cpp_fn_form_info(f);
            let cn = xar_cpp_fn_name_for(fraw, cm, kw);
            if (!(last_val.get(cn) == idx)) {
                xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, acc)
            } else {
                let code = xar_cpp_render_defun_env(f, ktag, env, stbl);
                let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
                let doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx);
                xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
            }
        } else if (pairp(f) &&
            symbolp(head(f)) &&
            (head(f).to_string() == "defvar") &&
            (xar_proper_list_len(f) >= 2) &&
            symbolp(head(tail(f)))) {
            let vn = xar_cpp_sanitize_ident(head(tail(f)).to_string(), kw);
            if (!(last_val.get(vn) == idx)) {
                xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, acc)
            } else {
                let vval = if (xar_proper_list_len(f) >= 3) {
                    xar_cpp_render_expr(head(tail(tail(f))), env, stbl)
                } else {
                    "nullptr"
                };
                let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
                let doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx);
                xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, cons(concat("inline auto ", vn, " = ", vval, ";\n\n"), cons(doc, cons(ann, acc))))
            }
        } else if (pairp(f) &&
            symbolp(head(f)) &&
            (head(f).to_string() == "module") &&
            (xar_proper_list_len(f) >= 2) &&
            symbolp(head(tail(f)))) {
            let mstate = (if split_states.is_none() { None } else { split_states.get(idx) });
            if (!mstate.is_none()) {
                let code = xar_cpp_render_module_p2(mstate, stbl, annotate, docmap);
                let had_p1 = al_at(mstate, 8);
                let ann = if (al_truthy(annotate) && (!al_truthy(had_p1)) && (code.len() > 0)) {
                    xar_cpp_annotate_line(f)
                } else {
                    ""
                };
                let doc = if ((!al_truthy(had_p1)) && (code.len() > 0)) {
                    xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx)
                } else {
                    ""
                };
                let acc2 = (if (code.len() > 0) { cons(code, cons(doc, cons(ann, acc))) } else { acc });
                xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, acc2)
            } else {
                let cpfx = (if (doc_pfx == "t:") { concat("m:", idx.to_string(), ":") } else { "" });
                let code = xar_cpp_render_module_env(f, env, stbl, annotate, docmap, cpfx);
                let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
                let doc = xar_cpp_render_docblock_for(f, docmap, doc_pfx, idx);
                xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(doc, cons(ann, acc))))
            }
        } else {
            let muts0 = xar_cpp_collect_muts(f, HashMap::new());
            let muts = (if (map_keys(muts0).len() == 0) { None } else { muts0 });
            let stbl_in = map_put(xar_cpp_stbl_in_fn(stbl), "__cpp_muts", muts);
            let code = concat("[[maybe_unused]] static const int xar_init_", idx.to_string(), " = []() -> int {\n", xar_cpp_render_stmts(vec![f], "void", 1, env, stbl_in, None, None), "  return 0;\n}();\n\n");
            let ann = (if al_truthy(annotate) { xar_cpp_annotate_line(f) } else { "" });
            xar_cpp_render_pass2(rem, last_val, split_states, stbl, annotate, env, docmap, doc_pfx, cons(code, cons(ann, acc)))
        }
    }
}

/// Render a full C++20 scope (top-level or namespace): type forward decls -> Pass 1 types/imports/modules -> O(N) struct/fn/macro/split-mod forward decls -> Pass 2 defs/inits.
pub fn xar_cpp_render_scope(forms: Val, env: Val, stbl: Val, annotate: Val, docmap: Val, doc_pfx: Val) -> Val {
    let (last_val, last_ty, all_tys, raw_vals) = xar_cpp_scope_last_defs(forms, 0, env, stbl, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
    let (p1, p2, split_mods) = xar_cpp_partition_scope(forms, 0, raw_vals, None, None, HashMap::new());
    let need_fwd = xar_cpp_find_fwd_types(forms, 0, last_ty, all_tys, HashMap::new(), env, stbl, HashMap::new());
    let type_fwds = xar_cpp_emit_fwd_types_loop(forms, 0, last_ty, need_fwd, env, stbl, None);
    let (env1, p1_str, split_states) = xar_cpp_render_pass1(p1, last_ty, all_tys, need_fwd, HashMap::new(), split_mods, HashMap::new(), stbl, annotate, env, docmap, doc_pfx, None);
    let (fn_fwds0, fwd_set) = xar_cpp_collect_fwd_decls_loop(forms, 0, last_val, raw_vals, HashMap::new(), env1, stbl, None, HashMap::new());
    let fn_fwds = if (fn_fwds0.len() == 0) {
        ""
    } else {
        concat(xar_cpp_collect_struct_fwds_loop(forms, 0, last_ty, env1, stbl, None), fn_fwds0)
    };
    let split_fwds = if (map_keys(split_mods).len() == 0) {
        ""
    } else {
        xar_cpp_emit_split_mod_fwds(forms, 0, split_mods, split_states, HashMap::new(), stbl, None)
    };
    let p2_str = xar_cpp_render_pass2(p2, last_val, split_states, map_put(stbl, "__cpp_fwd_fns", fwd_set), annotate, env1, docmap, doc_pfx, None);
    concat(type_fwds, p1_str, fn_fwds, split_fwds, p2_str)
}

/// Render a `(module ...)` block as a C++20 `namespace mod::path { ... }  // namespace mod::path` block.
pub fn xar_cpp_render_module_env(form: Val, env: Val, stbl: Val, annotate: Val, docmap: Val, doc_pfx: Val) -> Val {
    let mname = head(tail(form)).to_string();
    let mlow = string_downcase(mname);
    let kw = xar_env_kw(env);
    let ns = xar_cpp_fmt_mod_path(mname, kw);
    let body = tail(tail(form));
    let menv0 = xar_env_with_mod(
        xar_env_with_used(xar_cpp_env_empty(stbl), xar_env_used(env)),
        mlow,
        HashMap::new(),
        HashMap::new()
    );
    let menv = xar_cpp_env_seed_top_defs(body, menv0);
    let bstr = xar_cpp_render_scope(body, menv, stbl, annotate, docmap, doc_pfx);
    concat("namespace ", ns, " {\n\n", bstr, "}  // namespace ", ns, "\n\n")
}

/// Emit lightweight C++20 definitions only for the `Al*` types and `sexp`/`al_*` helpers referenced in the rendered body.
pub fn xar_cpp_prelude_code(used: Val) -> Val {
    concat(if (used.contains_key("AlSym") || used.contains_key("al_sym")) {
        concat("struct AlSym {\n", "  std::string name;\n", "  bool operator==(const AlSym&) const = default;\n", "};\n", "template <> struct std::hash<AlSym> {\n", "  std::size_t operator()(const AlSym& s) const noexcept { return std::hash<std::string>{}(s.name); }\n", "};\n\n")
    } else {
        ""
    }, if used.contains_key("AlPid") {
        concat("template <typename M = void>\n", "struct AlPid {\n", "  int64_t id{};\n", "  AlPid() = default;\n", "  AlPid(int64_t v) : id(v) {}\n", "  template <typename U, std::enable_if_t<!std::is_same_v<U, M> && (std::is_void_v<U> || std::is_void_v<M>), int> = 0>\n", "  AlPid(const AlPid<U>& o) : id(o.id) {}\n", "  operator int64_t() const { return id; }\n", "  bool operator==(const AlPid&) const = default;\n", "};\n\n")
    } else {
        ""
    }, if (used.contains_key("AlBox") || used.contains_key("al_unbox")) {
        concat("template <typename T, typename U> struct al_box_accepts : std::is_same<T, U> {};\n", "template <typename... Alts, typename U>\n", "struct al_box_accepts<std::variant<Alts...>, U>\n", "  : std::bool_constant<std::is_same_v<std::variant<Alts...>, U> || (std::is_same_v<Alts, U> || ...)> {};\n", "template <typename T> struct AlBox {\n", "  std::shared_ptr<T> ptr;\n", "  AlBox() = default;\n", "  AlBox(std::nullptr_t) : ptr(nullptr) {}\n", "  AlBox(std::shared_ptr<T> p) : ptr(std::move(p)) {}\n", "  template <typename U, std::enable_if_t<al_box_accepts<T, std::decay_t<U>>::value, int> = 0>\n", "  AlBox(U&& v) : ptr(std::make_shared<T>(std::forward<U>(v))) {}\n", "  const T& operator*() const { return *ptr; }\n", "  T& operator*() { return *ptr; }\n", "  const T* operator->() const { return ptr.get(); }\n", "  T* operator->() { return ptr.get(); }\n", "  explicit operator bool() const { return ptr != nullptr; }\n", "  bool is_null() const { return ptr == nullptr; }\n", "  operator const T&() const { return *ptr; }\n", "};\n\n")
    } else {
        ""
    }, if used.contains_key("AlVal") {
        concat("struct AlVal {\n", "  enum class Kind : uint8_t { Nil, Bool, Int, F64, Str, Sym, Other } kind = Kind::Nil;\n", "  int64_t iv = 0;\n", "  double fv = 0.0;\n", "  std::string sv{};\n", "  AlVal() = default;\n", "  AlVal(std::nullptr_t) : kind(Kind::Nil) {}\n", "  AlVal(bool b) : kind(b ? Kind::Bool : Kind::Nil), iv(b ? 1 : 0) {}\n", "  template <typename T, std::enable_if_t<std::is_integral_v<std::decay_t<T>> && !std::is_same_v<std::decay_t<T>, bool>, int> = 0>\n", "  AlVal(T x) : kind(Kind::Int), iv(static_cast<int64_t>(x)) {}\n", "  template <typename T, std::enable_if_t<std::is_floating_point_v<std::decay_t<T>>, int> = 0>\n", "  AlVal(T x) : kind(Kind::F64), fv(static_cast<double>(x)) {}\n", "  AlVal(std::string s) : kind(Kind::Str), sv(std::move(s)) {}\n", "  AlVal(const char* s) : kind(s ? Kind::Str : Kind::Nil), sv(s ? s : \"\") {}\n", "  AlVal(const AlVal&) = default;\n", "  AlVal(AlVal&&) = default;\n", "  AlVal& operator=(const AlVal&) = default;\n", "  AlVal& operator=(AlVal&&) = default;\n", "  template <typename T, std::enable_if_t<\n", "    !std::is_same_v<std::decay_t<T>, AlVal> &&\n", "    !std::is_same_v<std::decay_t<T>, std::nullptr_t> &&\n", "    !std::is_same_v<std::decay_t<T>, bool> &&\n", "    !std::is_integral_v<std::decay_t<T>> &&\n", "    !std::is_floating_point_v<std::decay_t<T>> &&\n", "    !std::is_same_v<std::decay_t<T>, std::string> &&\n", "    !std::is_same_v<std::decay_t<T>, const char*> &&\n", "    !std::is_same_v<std::decay_t<T>, char*>, int> = 0>\n", "  AlVal(T&& x) : kind(Kind::Other) {\n", "    if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) {\n", "      kind = Kind::Sym; sv = x.name;\n", "    } else if constexpr (requires { x.has_value(); *x; }) {\n", "      if (x.has_value()) *this = AlVal(*x);\n", "      else kind = Kind::Nil;\n", "    } else { (void)x; }\n", "  }\n", "  bool is_null() const { return kind == Kind::Nil; }\n", "  bool is_int() const { return kind == Kind::Int; }\n", "  bool is_f64() const { return kind == Kind::F64; }\n", "  bool is_str() const { return kind == Kind::Str; }\n", "  bool is_sym() const { return kind == Kind::Sym; }\n", "  explicit operator bool() const { return !is_null(); }\n", "  operator int64_t() const { return kind == Kind::Int ? iv : (kind == Kind::F64 ? static_cast<int64_t>(fv) : 0); }\n", "  explicit operator double() const { return kind == Kind::F64 ? fv : (kind == Kind::Int ? static_cast<double>(iv) : 0.0); }\n", "  operator std::string() const { return sv; }\n", if (used.contains_key("AlSym") || used.contains_key("al_sym")) {
            "  operator AlSym() const { return AlSym{sv}; }\n"
        } else {
            ""
        }, "  template <typename T> operator std::vector<T>() const { return {}; }\n", "  template <typename K, typename V> operator std::unordered_map<K, V>() const { return {}; }\n", "  template <typename A, typename B> operator std::pair<A, B>() const { return {}; }\n", "  template <typename... Ts> operator std::tuple<Ts...>() const { return {}; }\n", "  template <typename T> const T* try_as() const { return nullptr; }\n", "  template <typename... Args> AlVal operator()(Args&&...) const { return {}; }\n", "  AlVal operator-() const {\n", "    if (kind == Kind::Int) return AlVal(static_cast<int64_t>(0ULL - static_cast<uint64_t>(iv)));\n", "    if (kind == Kind::F64) return AlVal(-fv);\n", "    return {};\n", "  }\n", "  AlVal operator~() const { return kind == Kind::Int ? AlVal(~iv) : AlVal{}; }\n", "  bool operator!() const { return is_null(); }\n", "  template <typename T> static constexpr bool is_mix_v = std::is_arithmetic_v<std::decay_t<T>> || std::is_same_v<std::decay_t<T>, std::nullptr_t> || std::is_same_v<std::decay_t<T>, std::string> || std::is_same_v<std::decay_t<T>, const char*>;\n", "  template <typename A, typename B> static constexpr bool is_mixed_pair_v = (std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>) || (is_mix_v<A> && std::is_same_v<std::decay_t<B>, AlVal>);\n", "  friend AlVal operator+(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) + static_cast<uint64_t>(b.iv)));\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv + b.fv);\n", "    return {};\n", "  }\n", "  friend AlVal operator-(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) - static_cast<uint64_t>(b.iv)));\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv - b.fv);\n", "    return {};\n", "  }\n", "  friend AlVal operator*(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) * static_cast<uint64_t>(b.iv)));\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv * b.fv);\n", "    return {};\n", "  }\n", "  friend AlVal operator/(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv / b.fv);\n", "    return {};\n", "  }\n", "  friend AlVal operator%(const AlVal&, const AlVal&) { return {}; }\n", "  friend AlVal operator<<(const AlVal&, const AlVal&) { return {}; }\n", "  friend AlVal operator>>(const AlVal&, const AlVal&) { return {}; }\n", "  friend AlVal operator&(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv & b.iv) : AlVal{}; }\n", "  friend AlVal operator|(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv | b.iv) : AlVal{}; }\n", "  friend AlVal operator^(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv ^ b.iv) : AlVal{}; }\n", "  friend bool operator==(const AlVal& a, const AlVal& b) {\n", "    if (a.kind != b.kind) return false;\n", "    switch (a.kind) {\n", "      case Kind::Nil: return true;\n", "      case Kind::Bool:\n", "      case Kind::Int: return a.iv == b.iv;\n", "      case Kind::F64: return a.fv == b.fv;\n", "      case Kind::Str:\n", "      case Kind::Sym: return a.sv == b.sv;\n", "      default: return false;\n", "    }\n", "  }\n", "  friend bool operator<(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv < b.iv;\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv < b.fv;\n", "    return false;\n", "  }\n", "  friend bool operator<=(const AlVal& a, const AlVal& b) {\n", "    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv <= b.iv;\n", "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv <= b.fv;\n", "    return false;\n", "  }\n", "  friend bool operator>(const AlVal& a, const AlVal& b) { return b < a; }\n", "  friend bool operator>=(const AlVal& a, const AlVal& b) { return b <= a; }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator+(const A& a, const B& b) { return AlVal(a) + AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator-(const A& a, const B& b) { return AlVal(a) - AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator*(const A& a, const B& b) { return AlVal(a) * AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator/(const A& a, const B& b) { return AlVal(a) / AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator%(const A& a, const B& b) { return AlVal(a) % AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator&(const A& a, const B& b) { return AlVal(a) & AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator|(const A& a, const B& b) { return AlVal(a) | AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator^(const A& a, const B& b) { return AlVal(a) ^ AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>, int> = 0> friend bool operator==(const A& a, const B& b) { return a == AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<(const A& a, const B& b) { return AlVal(a) < AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<=(const A& a, const B& b) { return AlVal(a) <= AlVal(b); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>(const A& a, const B& b) { return AlVal(b) < AlVal(a); }\n", "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>=(const A& a, const B& b) { return AlVal(b) <= AlVal(a); }\n", "};\n", "template <> struct std::hash<AlVal> {\n", "  std::size_t operator()(const AlVal& v) const noexcept {\n", "    return std::hash<int64_t>{}(v.iv) ^ std::hash<std::string>{}(v.sv);\n", "  }\n", "};\n\n")
    } else {
        ""
    }, if used.contains_key("AlPair") {
        concat("struct AlPair {\n", "  AlVal head;\n", "  AlVal tail;\n", "  template <typename A, typename B>\n", "  operator std::pair<A, B>() const { return {static_cast<A>(head), static_cast<B>(tail)}; }\n", "};\n\n")
    } else {
        ""
    }, if used.contains_key("AlMap") {
        "using AlMap = std::unordered_map<AlVal, AlVal>;\n\n"
    } else {
        ""
    }, if used.contains_key("al_sym") {
        "inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }\n"
    } else {
        ""
    }, if used.contains_key("sexp") {
        "template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_list") {
        "template <typename... Args> inline AlVal al_list(Args&&...) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_is_null") {
        concat("template <typename T> inline bool al_is_null(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return true; }\n", "  else if constexpr (std::is_same_v<D, bool>) return !x;\n", "  else if constexpr (requires { x.is_null(); }) return x.is_null();\n", "  else if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_is_null(*x);\n", "  else if constexpr (requires { x.has_value(); }) return !x.has_value();\n", "  else if constexpr (std::is_pointer_v<std::remove_cv_t<std::remove_reference_t<T>>>) return x == nullptr;\n", "  else { (void)x; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_list_empty") {
        concat("template <typename T> inline bool al_list_empty(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);\n", "  else if constexpr (!std::is_same_v<D, std::string> &&\n", "                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();\n", "  else return al_is_null(x);\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_truthy") {
        "template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }\n"
    } else {
        ""
    }, if used.contains_key("al_narrow") {
        concat("template <typename R, typename T> inline R al_narrow(T&& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_same_v<D, R>) return static_cast<T&&>(x);\n", "  else if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return R{}; }\n", "  else if constexpr (requires { typename R::value_type; std::declval<const R&>().has_value(); *std::declval<const R&>(); }) {\n", "    if constexpr (requires { x.is_null(); }) return x.is_null() ? R{} : R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));\n", "    else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? R(al_narrow<typename R::value_type>(*x)) : R{};\n", "    else return R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));\n", "  } else if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_narrow<R>(*x) : R{};\n", "  else if constexpr (!std::is_pointer_v<D> && requires { static_cast<bool>(x); *x; }) return static_cast<bool>(x) ? al_narrow<R>(*x) : R{};\n", "  else if constexpr (!std::is_same_v<R, std::string> && !std::is_same_v<D, std::string> &&\n", "                     requires { typename R::value_type; std::declval<R&>().push_back(std::declval<typename R::value_type>()); } &&\n", "                     requires { x.begin(); x.end(); x.size(); }) {\n", "    R out;\n", "    if constexpr (requires { out.reserve(x.size()); }) out.reserve(x.size());\n", "    for (const auto& e : x) out.push_back(al_narrow<typename R::value_type>(e));\n", "    return out;\n", "  } else { (void)x; return R{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_and") {
        "template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }\n"
    } else {
        ""
    }, if used.contains_key("al_or") {
        "template <typename A, typename F> inline AlVal al_or(const A& a, F&& b) { return al_truthy(a) ? AlVal(a) : AlVal(b()); }\n"
    } else {
        ""
    }, if used.contains_key("al_if") {
        concat("template <typename F1, typename F2> inline auto al_if(bool c, F1&& a, F2&& b) {\n", "  using R1 = std::decay_t<std::invoke_result_t<F1>>;\n", "  using R2 = std::decay_t<std::invoke_result_t<F2>>;\n", "  if constexpr (std::is_same_v<R1, R2>) {\n", "    return c ? a() : b();\n", "  } else if constexpr ((std::is_same_v<R1, std::string> && !std::is_same_v<R2, std::nullptr_t> && std::is_convertible_v<R2, std::string_view>) ||\n", "                       (std::is_same_v<R2, std::string> && !std::is_same_v<R1, std::nullptr_t> && std::is_convertible_v<R1, std::string_view>)) {\n", "    return c ? std::string(a()) : std::string(b());\n", "  } else if constexpr (std::is_integral_v<R1> && !std::is_same_v<R1, bool> &&\n", "                       std::is_integral_v<R2> && !std::is_same_v<R2, bool>) {\n", "    return c ? static_cast<int64_t>(a()) : static_cast<int64_t>(b());\n", "  } else {\n", "    return c ? AlVal(a()) : AlVal(b());\n", "  }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_first_val") {
        concat("template <typename T> struct al_is_tuple : std::false_type {};\n", "template <typename... Ts> struct al_is_tuple<std::tuple<Ts...>> : std::true_type {};\n", "template <typename T> inline auto al_first_val(T&& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (al_is_tuple<D>::value) {\n", "    if constexpr (std::tuple_size_v<D> > 0) return std::get<0>(std::forward<T>(x));\n", "    else return nullptr;\n", "  } else {\n", "    return std::forward<T>(x);\n", "  }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_unbox") {
        concat("template <typename T> inline const T& al_unbox(const T& x) { return x; }\n", "template <typename... Alts> inline const std::variant<Alts...>& al_unbox(const AlBox<std::variant<Alts...>>& x) { return *x.ptr; }\n")
    } else {
        ""
    }, if (used.contains_key("al_shl") ||
            used.contains_key("al_shr") ||
            used.contains_key("al_fx_add") ||
            used.contains_key("al_fx_sub") ||
            used.contains_key("al_fx_mul") ||
            used.contains_key("al_fx_div") ||
            used.contains_key("al_fx_neg")) {
        "inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }\n"
    } else {
        ""
    }, if (used.contains_key("al_div") || used.contains_key("al_fx_div")) {
        concat("template <typename A, typename B> inline auto al_div(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {\n", "    return static_cast<double>(a) / static_cast<double>(b);\n", "  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);\n", "    if (y == 0) throw std::runtime_error(\"division by zero\");\n", "    if (x == (-9223372036854775807LL - 1) && y == -1) return static_cast<int64_t>(-9223372036854775807LL - 1);\n", "    const int64_t q = x / y, r = x % y;\n", "    return (r != 0 && ((x < 0) != (y < 0))) ? (q - 1) : q;\n", "  } else { (void)a; (void)b; return AlVal{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_fx_div") {
        concat("template <typename A, typename B> inline auto al_fx_div(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(al_div(a, b)));\n", "  } else { return al_div(a, b); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_mod") {
        concat("template <typename A, typename B> inline auto al_mod(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);\n", "    if (y == 0) throw std::runtime_error(\"modulo by zero\");\n", "    if (x == (-9223372036854775807LL - 1) && y == -1) return int64_t{0};\n", "    const int64_t m = x % y;\n", "    return (m != 0 && ((m < 0) != (y < 0))) ? (m + y) : m;\n", "  } else { (void)a; (void)b; return AlVal{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_shl") {
        concat("template <typename A, typename B> inline auto al_shl(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) << (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL));\n", "  } else { (void)a; (void)b; return AlVal{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_shr") {
        concat("template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);\n", "  } else { (void)a; (void)b; return AlVal{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_fx_add") {
        concat("template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));\n", "  } else { return AlVal(a) + AlVal(b); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_fx_sub") {
        concat("template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));\n", "  } else { return AlVal(a) - AlVal(b); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_fx_mul") {
        concat("template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n", "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));\n", "  } else { return AlVal(a) * AlVal(b); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_fx_neg") {
        concat("template <typename A> inline auto al_fx_neg(const A& a) {\n", "  using DA = std::decay_t<A>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool>) {\n", "    return al_fx_wrap(0ULL - static_cast<uint64_t>(static_cast<int64_t>(a)));\n", "  } else if constexpr (std::is_floating_point_v<DA>) {\n", "    return -static_cast<double>(a);\n", "  } else { return -AlVal(a); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_neg") {
        concat("template <typename A> inline auto al_neg(const A& a) {\n", "  using DA = std::decay_t<A>;\n", "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool>) {\n", "    return static_cast<int64_t>(0ULL - static_cast<uint64_t>(static_cast<int64_t>(a)));\n", "  } else if constexpr (std::is_floating_point_v<DA>) {\n", "    return -static_cast<double>(a);\n", "  } else { return -AlVal(a); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_eq") {
        concat("template <typename A, typename B> inline bool al_eq(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }\n", "  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {\n", "    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }\n", "    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }\n", "    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }\n", "    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }\n", "    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }\n", "    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }\n", "    else { (void)a; (void)b; return false; }\n", "  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;\n", "  else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);\n", "  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) return static_cast<double>(a) == static_cast<double>(b);\n", "  else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) return std::string_view(a) == std::string_view(b);\n", "  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;\n", "  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);\n", "  else { (void)a; (void)b; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_equal") {
        concat("template <typename A, typename B> inline bool al_equal(const A& a, const B& b) {\n", "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n", "  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }\n", "  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {\n", "    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }\n", "    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }\n", "    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }\n", "    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }\n", "    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }\n", "    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }\n", "    else { (void)a; (void)b; return false; }\n", "  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;\n", "  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {\n", "    const double x = static_cast<double>(a), y = static_cast<double>(b);\n", "    return ((x != x) && (y != y)) || x == y;\n", "  } else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) {\n", "    return std::string_view(a) == std::string_view(b);\n", "  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);\n", "  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;\n", "  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);\n", "  else { (void)a; (void)b; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_cons") {
        concat("template <typename H, typename T> inline auto al_cons(H&& h, const T& t) {\n", "  using DT = std::decay_t<T>;\n", "  if constexpr (requires { t.begin(); t.end(); t.size(); typename DT::value_type; requires !std::is_same_v<DT, std::string>; }) {\n", "    using E = typename DT::value_type;\n", "    if constexpr (std::is_constructible_v<E, H>) {\n", "      DT r; r.reserve(t.size() + 1); r.push_back(E(std::forward<H>(h))); r.insert(r.end(), t.begin(), t.end()); return r;\n", "    } else if constexpr (requires { h.has_value(); *h; requires std::is_constructible_v<E, decltype(*h)>; }) {\n", "      DT r; r.reserve(t.size() + 1); r.push_back(h.has_value() ? E(*h) : E{}); r.insert(r.end(), t.begin(), t.end()); return r;\n", "    } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }\n", "  } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_head") {
        concat("template <typename C> inline auto al_head(const C& xs) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { xs.first; xs.second; }) return xs.first;\n", "  else if constexpr (requires { xs.head; }) return xs.head;\n", "  else if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<D, std::string>) return xs.empty() ? typename D::value_type{} : static_cast<typename D::value_type>(xs.front());\n", "  else { (void)xs; return AlVal{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_tail") {
        concat("template <typename C> inline auto al_tail(const C& xs) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { xs.first; xs.second; }) return xs.second;\n", "  else if constexpr (requires { xs.tail; }) return xs.tail;\n", "  else if constexpr (requires { xs.begin(); xs.end(); xs.empty(); } && !std::is_same_v<D, std::string>) {\n", "    if (xs.empty()) return D{};\n", "    auto it = xs.begin(); ++it;\n", "    return D(it, xs.end());\n", "  } else { (void)xs; return AlVal{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_list_head_or") {
        concat("template <typename C, typename D> inline auto al_list_head_or(const C& xs, const D& d) {\n", "  using DC = std::decay_t<C>;\n", "  if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<DC, std::string>) {\n", "    using E = typename DC::value_type;\n", "    return xs.empty() ? static_cast<E>(d) : xs.front();\n", "  } else { (void)xs; return AlVal(d); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_is_pair") {
        concat("template <typename T> inline bool al_is_pair(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (requires { x.head; x.tail; } || requires { x.first; x.second; }) { (void)x; return true; }\n", "  else if constexpr (requires { x.empty(); } && !std::is_same_v<D, std::string>) return !x.empty();\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_pair(*x);\n", "  else { (void)x; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_is_vec") {
        concat("template <typename T> inline bool al_is_vec(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);\n", "  else { (void)x; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_is_sym") {
        concat("template <typename T> inline bool al_is_sym(const T& x) {\n", "  if constexpr (requires { x.is_sym(); }) return x.is_sym();\n", "  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) { (void)x; return true; }\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_sym(*x);\n", "  else { (void)x; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_is_str") {
        concat("template <typename T> inline bool al_is_str(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }\n", "  else if constexpr (requires { x.is_str(); }) return x.is_str();\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);\n", "  else { (void)x; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_is_int") {
        concat("template <typename T> inline bool al_is_int(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }\n", "  else if constexpr (requires { x.is_int(); }) return x.is_int();\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);\n", "  else { (void)x; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_is_f64") {
        concat("template <typename T> inline bool al_is_f64(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }\n", "  else if constexpr (requires { x.is_f64(); }) return x.is_f64();\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);\n", "  else { (void)x; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_is_map") {
        concat("template <typename T> inline bool al_is_map(const T& x) {\n", "  if constexpr (requires { typename std::decay_t<T>::mapped_type; }) { (void)x; return true; }\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_map(*x);\n", "  else { (void)x; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_is_list") {
        "template <typename T> inline bool al_is_list(const T& x) { return al_is_null(x) || al_is_pair(x); }\n"
    } else {
        ""
    }, if used.contains_key("al_is_future") {
        "template <typename T> inline bool al_is_future(const T&) { return false; }\n"
    } else {
        ""
    }, if used.contains_key("al_is_pid") {
        "template <typename T> inline bool al_is_pid(const T& x) { return al_is_int(x); }\n"
    } else {
        ""
    }, if used.contains_key("al_is_fn") {
        "template <typename T> inline bool al_is_fn(const T&) { return false; }\n"
    } else {
        ""
    }, if used.contains_key("al_int") {
        concat("template <typename T> inline int64_t al_int(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);\n", "  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);\n", "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<int64_t>(x);\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;\n", "  else { (void)x; return 0; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_f64") {
        concat("template <typename T> inline double al_f64(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_arithmetic_v<D> && !std::is_same_v<D, bool>) return static_cast<double>(x);\n", "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<double>(x);\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_f64(*x) : 0.0;\n", "  else { (void)x; return 0.0; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_str") {
        concat("template <typename T> inline std::string al_str(const T& x) {\n", "  using D = std::decay_t<T>;\n", "  if constexpr (std::is_same_v<D, std::string>) return x;\n", "  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>) return std::string(x);\n", "  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return x ? std::string(x) : std::string{};\n", "  else if constexpr (std::is_same_v<D, std::string_view>) return std::string(x);\n", "  else if constexpr (std::is_same_v<D, bool>) return x ? \"t\" : \"nil\";\n", "  else if constexpr (std::is_integral_v<D>) return std::to_string(static_cast<int64_t>(x));\n", "  else if constexpr (std::is_floating_point_v<D>) return std::to_string(static_cast<double>(x));\n", "  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) return x.name;\n", "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<std::string>(x);\n", "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_str(*x) : std::string(\"nil\");\n", "  else { (void)x; return {}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_at") {
        concat("template <typename C, typename I> inline auto al_at(const C& c, const I& idx) {\n", "  using D = std::decay_t<C>;\n", "  const int64_t raw = al_int(idx);\n", "  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {\n", "    const int64_t n = static_cast<int64_t>(c.size());\n", "    const int64_t k = raw < 0 ? raw + n : raw;\n", "    if (k < 0 || k >= n) throw std::out_of_range(\"al_at\");\n", "    return static_cast<int64_t>(static_cast<unsigned char>(c[static_cast<std::size_t>(k)]));\n", "  } else if constexpr (requires { c.size(); c[std::size_t{0}]; typename D::value_type; }) {\n", "    const int64_t n = static_cast<int64_t>(c.size());\n", "    const int64_t k = raw < 0 ? raw + n : raw;\n", "    if (k < 0 || k >= n) throw std::out_of_range(\"al_at\");\n", "    return c[static_cast<std::size_t>(k)];\n", "  } else { (void)c; (void)raw; return AlVal{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_at_c") {
        concat("template <std::size_t I, typename C> inline auto al_at_c(const C& c) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { std::tuple_size<D>::value; }) {\n", "    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);\n", "    else return AlVal{};\n", "  } else { return al_at(c, static_cast<int64_t>(I)); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_nth") {
        "template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }\n"
    } else {
        ""
    }, if used.contains_key("al_vec_ref") {
        "template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }\n"
    } else {
        ""
    }, if used.contains_key("al_vec_get_or") {
        concat("template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {\n", "  using DC = std::decay_t<C>;\n", "  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {\n", "    using E = typename DC::value_type;\n", "    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;\n", "    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);\n", "  } else { (void)c; (void)idx; return AlVal(d); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_vec_from_list") {
        concat("template <typename C> inline auto al_vec_from_list(const C& xs) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;\n", "  else { (void)xs; return std::vector<AlVal>{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_i64_vec_from_list") {
        "template <typename C> inline std::vector<int64_t> al_i64_vec_from_list(const C&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_f64_vec_from_list") {
        "template <typename C> inline std::vector<double> al_f64_vec_from_list(const C&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_f32_vec_from_list") {
        "template <typename C> inline std::vector<float> al_f32_vec_from_list(const C&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_i32_vec_from_list") {
        "template <typename C> inline std::vector<int32_t> al_i32_vec_from_list(const C&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_u8_vec_from_list") {
        "template <typename C> inline std::vector<uint8_t> al_u8_vec_from_list(const C&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_vec_sum") {
        concat("template <typename C> inline auto al_vec_sum(const C& xs) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { xs.begin(); xs.end(); typename D::value_type; requires !std::is_same_v<D, std::string> && std::is_arithmetic_v<typename D::value_type>; }) {\n", "    using R = std::conditional_t<std::is_floating_point_v<typename D::value_type>, double, int64_t>;\n", "    R acc = 0; for (const auto& v : xs) acc += static_cast<R>(v); return acc;\n", "  } else { (void)xs; return int64_t{0}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_i32_vec_make") {
        "inline std::vector<int32_t> al_i32_vec_make(int64_t n, int64_t v) { return std::vector<int32_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<int32_t>(v)); }\n"
    } else {
        ""
    }, if used.contains_key("al_i64_vec_make") {
        "inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }\n"
    } else {
        ""
    }, if used.contains_key("al_f64_vec_make") {
        "inline std::vector<double> al_f64_vec_make(int64_t n, double v) { return std::vector<double>(static_cast<std::size_t>(n > 0 ? n : 0), v); }\n"
    } else {
        ""
    }, if used.contains_key("al_f32_vec_make") {
        "inline std::vector<float> al_f32_vec_make(int64_t n, double v) { return std::vector<float>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<float>(v)); }\n"
    } else {
        ""
    }, if used.contains_key("al_u8_vec_make") {
        "inline std::vector<uint8_t> al_u8_vec_make(int64_t n, int64_t v) { return std::vector<uint8_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<uint8_t>(v)); }\n"
    } else {
        ""
    }, if used.contains_key("al_vec_make") {
        "inline std::vector<AlVal> al_vec_make(int64_t n, AlVal v) { return std::vector<AlVal>(static_cast<std::size_t>(n > 0 ? n : 0), std::move(v)); }\n"
    } else {
        ""
    }, if used.contains_key("al_vec_set") {
        concat("template <typename C, typename I, typename V> inline C al_vec_set(C c, const I& idx, const V& v) {\n", "  if constexpr (requires { c.size(); c[std::size_t{0}]; typename C::value_type; }) {\n", "    using E = typename C::value_type;\n", "    const int64_t k = al_int(idx);\n", "    if (k >= 0 && k < static_cast<int64_t>(c.size())) {\n", "      if constexpr (std::is_integral_v<E> && !std::is_same_v<E, bool>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_int(v));\n", "      else if constexpr (std::is_floating_point_v<E>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_f64(v));\n", "      else c[static_cast<std::size_t>(k)] = static_cast<E>(v);\n", "    }\n", "  } else { (void)idx; (void)v; }\n", "  return c;\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_vec_push") {
        concat("template <typename C, typename V> inline C al_vec_push(C c, V&& v) {\n", "  if constexpr (requires { typename C::value_type; c.push_back(static_cast<typename C::value_type>(v)); }) c.push_back(static_cast<typename C::value_type>(std::forward<V>(v)));\n", "  else { (void)v; }\n", "  return c;\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_vec_dot") {
        concat("template <typename C> inline auto al_vec_dot(const C& a, const C& b) {\n", "  using E = typename std::decay_t<C>::value_type;\n", "  using R = std::conditional_t<std::is_floating_point_v<E>, double, int64_t>;\n", "  R acc = 0; const std::size_t n = a.size() < b.size() ? a.size() : b.size();\n", "  for (std::size_t i = 0; i < n; ++i) acc += static_cast<R>(a[i]) * static_cast<R>(b[i]);\n", "  return acc;\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_u8_vec_find") {
        concat("template <typename C> inline int64_t al_u8_vec_find(const C& v, int64_t byte_val, int64_t start) {\n", "  for (int64_t i = start < 0 ? 0 : start; i < static_cast<int64_t>(v.size()); ++i) {\n", "    if (static_cast<int64_t>(v[static_cast<std::size_t>(i)]) == byte_val) return i;\n", "  }\n", "  return -1;\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_append") {
        concat("template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {\n", "  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());\n", "  else { (void)b; }\n", "  return a;\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_member") {
        concat("template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {\n", "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n", "    for (const auto& e : xs) { if (al_equal(x, e)) return true; }\n", "    return false;\n", "  } else { (void)x; (void)xs; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_assoc") {
        "template <typename K, typename C> inline AlVal al_assoc(const K&, const C&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_len") {
        concat("template <typename C> inline int64_t al_len(const C& c) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());\n", "  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;\n", "  else if constexpr (requires { c.has_value(); *c; }) return c.has_value() ? al_len(*c) : int64_t{0};\n", "  else if constexpr (requires { std::tuple_size<D>::value; }) { (void)c; return static_cast<int64_t>(std::tuple_size_v<D>); }\n", "  else if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>) return static_cast<int64_t>(std::string_view(c).size());\n", "  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return c ? static_cast<int64_t>(std::string_view(c).size()) : 0;\n", "  else { (void)c; return 0; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_sub") {
        concat("template <typename C, typename I1, typename I2> inline auto al_sub(const C& c, const I1& a, const I2& b) {\n", "  using D = std::decay_t<C>;\n", "  const int64_t lo0 = al_int(a), hi0 = al_int(b);\n", "  if constexpr (std::is_same_v<D, std::string>) {\n", "    const int64_t n = static_cast<int64_t>(c.size());\n", "    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);\n", "    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);\n", "    return c.substr(static_cast<std::size_t>(lo), static_cast<std::size_t>(hi - lo));\n", "  } else if constexpr (requires { c.begin(); c.size(); }) {\n", "    const int64_t n = static_cast<int64_t>(c.size());\n", "    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);\n", "    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);\n", "    return D(c.begin() + lo, c.begin() + hi);\n", "  } else { (void)c; (void)lo0; (void)hi0; return AlVal{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_cat") {
        concat("template <typename... Args> inline std::string al_cat(const Args&... args) {\n", "  std::string out;\n", "  (out.append(al_str(args)), ...);\n", "  return out;\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_get") {
        concat("template <typename M, typename K> inline auto al_get(const M& m, const K& k) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n", "    auto it = m.find(static_cast<typename DM::key_type>(k));\n", "    return it != m.end() ? it->second : typename DM::mapped_type{};\n", "  } else { (void)m; (void)k; return AlVal{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_map_get_or") {
        concat("template <typename M, typename K, typename D> inline auto al_map_get_or(const M& m, const K& k, const D& d) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n", "    auto it = m.find(static_cast<typename DM::key_type>(k));\n", "    return it != m.end() ? it->second : static_cast<typename DM::mapped_type>(d);\n", "  } else { (void)m; (void)k; return AlVal(d); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_put") {
        concat("template <typename M, typename K, typename V> inline auto al_put(const M& m, const K& k, const V& v) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n", "    DM r = m; r[static_cast<typename DM::key_type>(k)] = static_cast<typename DM::mapped_type>(v); return r;\n", "  } else if constexpr (requires { m.size(); m[std::size_t{0}]; typename DM::value_type; } && !std::is_same_v<DM, std::string>) {\n", "    DM r = m; const int64_t idx = al_int(k);\n", "    if (idx >= 0 && idx < static_cast<int64_t>(r.size())) r[static_cast<std::size_t>(idx)] = static_cast<typename DM::value_type>(v);\n", "    return r;\n", "  } else { (void)m; (void)k; (void)v; return AlMap{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_has") {
        concat("template <typename M, typename K> inline bool al_has(const M& m, const K& k) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {\n", "    return m.find(static_cast<typename DM::key_type>(k)) != m.end();\n", "  } else { (void)m; (void)k; return false; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_del") {
        concat("template <typename M, typename K> inline auto al_del(const M& m, const K& k) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n", "    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;\n", "  } else { (void)m; (void)k; return AlMap{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_map_keys") {
        concat("template <typename M> inline auto al_map_keys(const M& m) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::key_type; }) {\n", "    std::vector<typename DM::key_type> out; out.reserve(m.size());\n", "    for (const auto& kv : m) out.push_back(kv.first);\n", "    return out;\n", "  } else { (void)m; return std::vector<AlVal>{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_map_vals") {
        concat("template <typename M> inline auto al_map_vals(const M& m) {\n", "  using DM = std::decay_t<M>;\n", "  if constexpr (requires { typename DM::mapped_type; }) {\n", "    std::vector<typename DM::mapped_type> out; out.reserve(m.size());\n", "    for (const auto& kv : m) out.push_back(kv.second);\n", "    return out;\n", "  } else { (void)m; return std::vector<AlVal>{}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_apply") {
        "inline AlVal al_apply(const AlVal&, const AlVal&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_assert") {
        "inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }\n"
    } else {
        ""
    }, if used.contains_key("al_error") {
        "[[noreturn]] inline AlVal al_error(const AlVal& msg) { throw std::runtime_error(al_str(msg)); }\n"
    } else {
        ""
    }, if used.contains_key("al_big_int") {
        "inline AlVal al_big_int(const char* s) { return std::string(s); }\n"
    } else {
        ""
    }, if used.contains_key("al_nan") {
        "inline double al_nan() { return std::numeric_limits<double>::quiet_NaN(); }\n"
    } else {
        ""
    }, if used.contains_key("al_inf") {
        "inline double al_inf(double sign) { return sign * std::numeric_limits<double>::infinity(); }\n"
    } else {
        ""
    }, if used.contains_key("al_catch_return") {
        "template <typename F> inline AlVal al_catch_return(F&& fn) { try { return fn(); } catch (const AlVal& v) { return v; } }\n"
    } else {
        ""
    }, if used.contains_key("al_return_val") {
        "[[noreturn]] inline AlVal al_return_val(AlVal v) { throw v; }\n"
    } else {
        ""
    }, if used.contains_key("al_future") {
        "template <typename F> inline AlVal al_future(F&& fn) { return fn(); }\n"
    } else {
        ""
    }, if used.contains_key("al_force") {
        "inline AlVal al_force(AlVal f) { return f; }\n"
    } else {
        ""
    }, (if used.contains_key("al_recv") { "inline AlVal al_recv() { return nullptr; }\n" } else { "" }), if used.contains_key("al_recv_timeout") {
        "inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_quasiquote") {
        "inline AlVal al_quasiquote(AlVal x) { return x; }\n"
    } else {
        ""
    }, if used.contains_key("al_unquote") {
        "inline AlVal al_unquote(AlVal x) { return x; }\n"
    } else {
        ""
    }, if used.contains_key("al_unquote_splice") {
        "inline AlVal al_unquote_splice(AlVal x) { return x; }\n"
    } else {
        ""
    }, if used.contains_key("al_values") {
        concat("inline AlVal al_values() { return {}; }\n", "template <typename First, typename... Rest> inline std::decay_t<First> al_values(First&& first, Rest&&...) { return std::forward<First>(first); }\n")
    } else {
        ""
    }, if used.contains_key("al_reverse") {
        concat("template <typename C> inline auto al_reverse(const C& xs) {\n", "  using D = std::decay_t<C>;\n", "  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());\n", "  else return AlVal(xs);\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_format_sexp") {
        "inline std::string al_format_sexp(const AlVal&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_string_join") {
        concat("template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {\n", "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n", "    std::string out; bool first = true;\n", "    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }\n", "    return out;\n", "  } else { (void)xs; (void)sep; return {}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_string_downcase") {
        concat("inline std::string al_string_downcase(std::string s) {\n", "  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }\n", "  return s;\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_string_find") {
        concat("inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {\n", "  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;\n", "  const auto pos = s.find(pat, static_cast<std::size_t>(start));\n", "  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_string_eq_at") {
        concat("inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {\n", "  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;\n", "  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_string_ref") {
        concat("inline std::string al_string_ref(const std::string& s, int64_t idx) {\n", "  const int64_t n = static_cast<int64_t>(s.size()), k = idx < 0 ? idx + n : idx;\n", "  if (k < 0 || k >= n) throw std::out_of_range(\"al_string_ref\");\n", "  return std::string(1, s[static_cast<std::size_t>(k)]);\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_sha256") {
        "inline std::string al_sha256(const std::string&) { return std::string(32, '\\0'); }\n"
    } else {
        ""
    }, if used.contains_key("al_hmac_sha256") {
        "inline std::string al_hmac_sha256(const std::string&, const std::string&) { return std::string(32, '\\0'); }\n"
    } else {
        ""
    }, if used.contains_key("al_print") {
        "inline AlVal al_print(const AlVal&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_bytes_concat") {
        concat("template <typename C> inline std::string al_bytes_concat(const C& xs) {\n", "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n", "    std::string out; for (const auto& s : xs) out += al_str(s); return out;\n", "  } else { (void)xs; return {}; }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_bytes_byte") {
        "inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }\n"
    } else {
        ""
    }, if used.contains_key("al_bytes_find_byte") {
        concat("inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {\n", "  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;\n", "  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));\n", "  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_bytes_skip_ws") {
        concat("inline int64_t al_bytes_skip_ws(const std::string& s, int64_t i) {\n", "  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {\n", "    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);\n", "    if (c == 32 || c == 9 || c == 10 || c == 13) ++i; else break;\n", "  }\n", "  return i;\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_bytes_scan_atom") {
        concat("inline int64_t al_bytes_scan_atom(const std::string& s, int64_t i) {\n", "  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {\n", "    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);\n", "    if (c <= 32 || c == '(' || c == ')' || c == '\"' || c == ';') break;\n", "    ++i;\n", "  }\n", "  return i;\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_bytes_u32_at") {
        concat("inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {\n", "  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;\n", "  const auto k = static_cast<std::size_t>(i);\n", "  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |\n", "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |\n", "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |\n", "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_bytes_u32") {
        "inline std::string al_bytes_u32(int64_t) { return std::string(4, '\\0'); }\n"
    } else {
        ""
    }, if used.contains_key("al_bytes_u64") {
        "inline std::string al_bytes_u64(int64_t) { return std::string(8, '\\0'); }\n"
    } else {
        ""
    }, if used.contains_key("al_bytes_u16") {
        "inline std::string al_bytes_u16(int64_t) { return std::string(2, '\\0'); }\n"
    } else {
        ""
    }, if used.contains_key("al_bytes_i64") {
        "inline std::string al_bytes_i64(int64_t) { return std::string(8, '\\0'); }\n"
    } else {
        ""
    }, if used.contains_key("al_bytes_write_file") {
        "inline AlVal al_bytes_write_file(const std::string&, const std::string&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_bytes_read_file") {
        "inline std::string al_bytes_read_file(const std::string&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_try") {
        "template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }\n"
    } else {
        ""
    }, if used.contains_key("al_parse_lisp") {
        "inline AlVal al_parse_lisp(const std::string&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_try_parse_lisp") {
        "inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_read_file") {
        "inline std::string al_read_file(const std::string&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_write_file") {
        "inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_write_stdout") {
        "inline AlVal al_write_stdout(const std::string&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_write_stderr") {
        "inline AlVal al_write_stderr(const std::string&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_print_err") {
        "inline AlVal al_print_err(const AlVal&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_exec") {
        "inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_time_ns") {
        "inline int64_t al_sys_time_ns() { return 0; }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_stat") {
        "inline AlVal al_sys_stat(const std::string&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_argv") {
        "inline std::vector<std::string> al_sys_argv() { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_env") {
        "inline AlVal al_sys_env(const std::string&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_mkdir") {
        "inline int64_t al_sys_mkdir(const std::string&) { return 0; }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_unlink") {
        "inline int64_t al_sys_unlink(const std::string&) { return 0; }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_rmdir") {
        "inline int64_t al_sys_rmdir(const std::string&) { return 0; }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_exit") {
        "[[noreturn]] inline void al_sys_exit(int64_t) { throw std::runtime_error(\"exit\"); }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_getpid") {
        "inline int64_t al_sys_getpid() { return 0; }\n"
    } else {
        ""
    }, if used.contains_key("al_sys_sleep_ms") {
        "inline AlVal al_sys_sleep_ms(int64_t) { return nullptr; }\n"
    } else {
        ""
    }, (if used.contains_key("al_self") { "inline AlPid<> al_self() { return 0; }\n" } else { "" }), if used.contains_key("al_make_pid") {
        "inline AlPid<> al_make_pid(int64_t, int64_t) { return 0; }\n"
    } else {
        ""
    }, if used.contains_key("al_spawn") {
        "template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }\n"
    } else {
        ""
    }, if used.contains_key("al_send") {
        "inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_monitor") {
        "inline AlVal al_monitor(const AlVal&) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_node_listen") {
        "template <typename... Args> inline AlVal al_node_listen(Args&&...) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_node_connect") {
        "template <typename... Args> inline AlVal al_node_connect(Args&&...) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_node_send") {
        "template <typename... Args> inline AlVal al_node_send(Args&&...) { return nullptr; }\n"
    } else {
        ""
    }, if used.contains_key("al_pmap") {
        "inline std::vector<AlVal> al_pmap(const AlVal&, const AlVal&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_pfold") {
        "inline AlVal al_pfold(const AlVal&, const AlVal&, const AlVal&) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_abs") {
        "template <typename T> inline auto al_abs(const T& x) { if constexpr (std::is_floating_point_v<std::decay_t<T>>) return std::fabs(x); else { const int64_t v = al_int(x); return v < 0 ? static_cast<int64_t>(0ULL - static_cast<uint64_t>(v)) : v; } }\n"
    } else {
        ""
    }, if used.contains_key("al_min") {
        "template <typename A, typename B> inline auto al_min(const A& a, const B& b) { return a < b ? a : b; }\n"
    } else {
        ""
    }, if used.contains_key("al_max") {
        "template <typename A, typename B> inline auto al_max(const A& a, const B& b) { return a > b ? a : b; }\n"
    } else {
        ""
    }, if used.contains_key("al_sqrt") {
        "inline double al_sqrt(double x) { return std::sqrt(x); }\n"
    } else {
        ""
    }, if used.contains_key("al_floor") {
        "inline double al_floor(double x) { return std::floor(x); }\n"
    } else {
        ""
    }, if used.contains_key("al_ceil") {
        "inline double al_ceil(double x) { return std::ceil(x); }\n"
    } else {
        ""
    }, if used.contains_key("al_round") {
        "inline double al_round(double x) { return std::round(x); }\n"
    } else {
        ""
    }, if used.contains_key("al_jit_call") {
        "template <typename... Args> inline AlVal al_jit_call(Args&&...) { return {}; }\n"
    } else {
        ""
    }, if used.contains_key("al_get_if") {
        concat("template <template <typename...> class V, typename T> struct al_is_spec_of : std::false_type {};\n", "template <template <typename...> class V, typename... Args> struct al_is_spec_of<V, V<Args...>> : std::true_type {};\n", "template <template <typename...> class V, typename... Alts> struct al_find_spec { using type = void; };\n", "template <template <typename...> class V, typename Head, typename... Tail>\n", "struct al_find_spec<V, Head, Tail...> {\n", "  using type = std::conditional_t<al_is_spec_of<V, Head>::value, Head, typename al_find_spec<V, Tail...>::type>;\n", "};\n", "template <typename T, typename U> inline const T* al_get_if(const U& x) {\n", "  using D = std::decay_t<U>;\n", "  if constexpr (std::is_same_v<D, T>) return &x;\n", "  else if constexpr (requires { std::get_if<T>(&x); }) return std::get_if<T>(&x);\n", "  else if constexpr (requires { x.ptr; std::get_if<T>(x.ptr.get()); }) return x.ptr ? std::get_if<T>(x.ptr.get()) : nullptr;\n", "  else if constexpr (requires { x.ptr; requires std::is_same_v<decltype(x.ptr), std::shared_ptr<T>>; }) return x.ptr.get();\n", "  else if constexpr (requires { x.template try_as<T>(); }) return x.template try_as<T>();\n", "  else { (void)x; return nullptr; }\n", "}\n", "template <template <typename...> class V, typename... Alts>\n", "inline auto al_get_if(const std::variant<Alts...>& x) {\n", "  using Match = typename al_find_spec<V, Alts...>::type;\n", "  if constexpr (std::is_void_v<Match>) return static_cast<const V<>*>(nullptr);\n", "  else return std::get_if<Match>(&x);\n", "}\n", "template <template <typename...> class V, typename U>\n", "inline auto al_get_if(const U& x) {\n", "  using D = std::decay_t<U>;\n", "  if constexpr (al_is_spec_of<V, D>::value) return &x;\n", "  else if constexpr (requires { x.ptr; al_get_if<V>(*x.ptr); }) {\n", "    return x.ptr ? al_get_if<V>(*x.ptr) : static_cast<decltype(al_get_if<V>(*x.ptr))>(nullptr);\n", "  } else if constexpr (requires { x.template try_as<V<>>(); }) return x.template try_as<V<>>();\n", "  else { (void)x; return static_cast<const V<>*>(nullptr); }\n", "}\n")
    } else {
        ""
    }, if used.contains_key("al_is") {
        concat("template <typename T, typename U> inline bool al_is(const U& x) { return al_get_if<T>(x) != nullptr; }\n", "template <template <typename...> class V, typename U> inline bool al_is(const U& x) { return al_get_if<V>(x) != nullptr; }\n")
    } else {
        ""
    })
}

/// Test whether byte `c` is a C++ identifier character (`[A-Za-z0-9_]`).
pub fn xar_cpp_ident_byte_p(c: Val) -> Val {
    (
        ((c >= 97) && (c <= 122)) ||
        (((c >= 65) && (c <= 90)) || (((c >= 48) && (c <= 57)) || (c == 95)))
    )
}

/// Advance `i` past C++ identifier characters `[A-Za-z0-9_]` starting inside `s`.
pub fn xar_cpp_scan_ident_end(s: Val, i: Val, n: Val) -> Val {
    if ((i < n) && al_truthy(xar_cpp_ident_byte_p(al_at(s, i)))) {
        xar_cpp_scan_ident_end(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Single linear scan over `body` jumping directly between `"al_"` tokens via `string-find` to detect all referenced `al_*` helpers in one pass.
pub fn xar_cpp_scan_al_loop(body: Val, pos: Val, n: Val, hset: Val, acc: Val) -> Val {
    let hit = string_find(body, "al_", pos);
    if (hit < 0) {
        acc
    } else {
        let prev_ok = ((hit == 0) || (!(al_truthy(xar_cpp_ident_byte_p(al_at(body, al_wrap((hit - 1))))))));
        let end = xar_cpp_scan_ident_end(body, al_wrap((hit + 3)), n);
        let next_ok = if (end < n) {
            {
                let c = al_at(body, end);
                ((c == 40) || (c == 60))
            }
        } else {
            None
        };
        let acc2 = if (al_truthy(prev_ok) && al_truthy(next_ok)) {
            {
                let tok = (&body[hit..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if hset.contains_key(tok) {
                    map_put(acc, tok, true)
                } else {
                    acc
                }
            }
        } else {
            acc
        };
        xar_cpp_scan_al_loop(body, end, n, hset, acc2)
    }
}

/// Single linear scan over `body` jumping between `"Al"` prefixes to detect `AlVal`/`AlSym`/`AlPid`/`AlPair`/`AlMap`/`AlBox`.
pub fn xar_cpp_scan_altypes_loop(body: Val, pos: Val, n: Val, tset: Val, acc: Val) -> Val {
    let hit = string_find(body, "Al", pos);
    if (hit < 0) {
        acc
    } else {
        let prev_ok = ((hit == 0) || (!(al_truthy(xar_cpp_ident_byte_p(al_at(body, al_wrap((hit - 1))))))));
        let end = xar_cpp_scan_ident_end(body, al_wrap((hit + 2)), n);
        let acc2 = if al_truthy(prev_ok) {
            {
                let tok = (&body[hit..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if tset.contains_key(tok) {
                    map_put(acc, tok, true)
                } else {
                    acc
                }
            }
        } else {
            acc
        };
        xar_cpp_scan_altypes_loop(body, end, n, tset, acc2)
    }
}

/// Compute transitive helper/type dependencies via single-pass linear scanning and emit the selective C++20 runtime prelude.
pub fn xar_cpp_render_prelude(body: Val) -> Val {
    let n = body.len();
    let hset = xar_list_to_set(xar_cpp_helper_names());
    let tset = xar_list_to_set(vec!["AlVal", "AlSym", "AlPid", "AlPair", "AlMap", "AlBox"]);
    let u0a = xar_cpp_scan_al_loop(body, 0, n, hset, HashMap::new());
    let u0b = (if (string_find(body, "sexp(", 0) >= 0) { map_put(u0a, "sexp", true) } else { u0a });
    let u0 = xar_cpp_scan_altypes_loop(body, 0, n, tset, u0b);
    let u1 = (if u0.contains_key("al_is") { map_put(u0, "al_get_if", true) } else { u0 });
    let u2 = if (u1.contains_key("al_and") || u1.contains_key("al_or")) {
        map_put(u1, "al_truthy", true)
    } else {
        u1
    };
    let u3 = if (u2.contains_key("al_truthy") ||
            u2.contains_key("al_is_list") ||
            u2.contains_key("al_list_empty")) {
        map_put(u2, "al_is_null", true)
    } else {
        u2
    };
    let u3b = (if u3.contains_key("al_is_list") { map_put(u3, "al_is_pair", true) } else { u3 });
    let u3c = (if u3b.contains_key("al_is_pid") { map_put(u3b, "al_is_int", true) } else { u3b });
    let u4 = if (u3c.contains_key("al_error") ||
            u3c.contains_key("al_cat") ||
            u3c.contains_key("al_string_join") ||
            u3c.contains_key("al_bytes_concat")) {
        map_put(u3c, "al_str", true)
    } else {
        u3c
    };
    let u4b = if (u4.contains_key("al_at_c") || u4.contains_key("al_nth") || u4.contains_key("al_vec_ref")) {
        map_put(u4, "al_at", true)
    } else {
        u4
    };
    let u4c = if (u4b.contains_key("al_at") ||
            u4b.contains_key("al_vec_get_or") ||
            u4b.contains_key("al_vec_set") ||
            u4b.contains_key("al_sub") ||
            u4b.contains_key("al_abs") ||
            u4b.contains_key("al_put")) {
        map_put(u4b, "al_int", true)
    } else {
        u4b
    };
    let u4d = (if u4c.contains_key("al_vec_set") { map_put(u4c, "al_f64", true) } else { u4c });
    let u4e = (if u4d.contains_key("al_member") { map_put(u4d, "al_equal", true) } else { u4d });
    let u5 = if (u4e.contains_key("al_self") || u4e.contains_key("al_make_pid") || u4e.contains_key("al_spawn")) {
        map_put(u4e, "AlPid", true)
    } else {
        u4e
    };
    let u6 = (if u5.contains_key("al_cons") { map_put(u5, "AlPair", true) } else { u5 });
    let u7 = if (u6.contains_key("al_put") || u6.contains_key("al_del")) {
        map_put(u6, "AlMap", true)
    } else {
        u6
    };
    let needs_val = (
        u7.contains_key("AlVal") ||
        (
            u7.contains_key("AlPair") ||
            (
                u7.contains_key("AlMap") ||
                (
                    u7.contains_key("sexp") ||
                    (
                        u7.contains_key("al_list") ||
                        (
                            u7.contains_key("al_is_null") ||
                            (
                                u7.contains_key("al_and") ||
                                (
                                    u7.contains_key("al_or") ||
                                    (
                                        u7.contains_key("al_if") ||
                                        (
                                            u7.contains_key("al_div") ||
                                            (
                                                u7.contains_key("al_fx_div") ||
                                                (
                                                    u7.contains_key("al_mod") ||
                                                    (
                                                        u7.contains_key("al_shl") ||
                                                        (
                                                            u7.contains_key("al_shr") ||
                                                            (
                                                                u7.contains_key("al_fx_add") ||
                                                                (
                                                                    u7.contains_key("al_fx_sub") ||
                                                                    (
                                                                        u7.contains_key("al_fx_mul") ||
                                                                        (
                                                                            u7.contains_key("al_fx_neg") ||
                                                                            (
                                                                                u7.contains_key("al_neg") ||
                                                                                (
                                                                                    u7.contains_key("al_eq") ||
                                                                                    (
                                                                                        u7.contains_key("al_equal") ||
                                                                                        (
                                                                                            u7.contains_key("al_cons") ||
                                                                                            (
                                                                                                u7.contains_key("al_head") ||
                                                                                                (
                                                                                                    u7.contains_key("al_tail") ||
                                                                                                    (
                                                                                                        u7.contains_key("al_list_head_or") ||
                                                                                                        (
                                                                                                            u7.contains_key("al_at") ||
                                                                                                            (
                                                                                                                u7.contains_key("al_at_c") ||
                                                                                                                (
                                                                                                                    u7.contains_key("al_vec_get_or") ||
                                                                                                                    (
                                                                                                                        u7.contains_key("al_vec_from_list") ||
                                                                                                                        (
                                                                                                                            u7.contains_key("al_vec_make") ||
                                                                                                                            (
                                                                                                                                u7.contains_key("al_sub") ||
                                                                                                                                (
                                                                                                                                    u7.contains_key("al_int") ||
                                                                                                                                    (
                                                                                                                                        u7.contains_key("al_f64") ||
                                                                                                                                        (
                                                                                                                                            u7.contains_key("al_str") ||
                                                                                                                                            (
                                                                                                                                                u7.contains_key("al_get") ||
                                                                                                                                                (
                                                                                                                                                    u7.contains_key("al_map_get_or") ||
                                                                                                                                                    (
                                                                                                                                                        u7.contains_key("al_map_keys") ||
                                                                                                                                                        (
                                                                                                                                                            u7.contains_key("al_map_vals") ||
                                                                                                                                                            (
                                                                                                                                                                u7.contains_key("al_apply") ||
                                                                                                                                                                (
                                                                                                                                                                    u7.contains_key("al_error") ||
                                                                                                                                                                    (
                                                                                                                                                                        u7.contains_key("al_big_int") ||
                                                                                                                                                                        (
                                                                                                                                                                            u7.contains_key("al_catch_return") ||
                                                                                                                                                                            (
                                                                                                                                                                                u7.contains_key("al_return_val") ||
                                                                                                                                                                                (
                                                                                                                                                                                    u7.contains_key("al_future") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        u7.contains_key("al_force") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            u7.contains_key("al_recv") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                u7.contains_key("al_recv_timeout") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    u7.contains_key("al_quasiquote") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        u7.contains_key("al_unquote") ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            u7.contains_key("al_unquote_splice") ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                u7.contains_key("al_values") ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    u7.contains_key("al_reverse") ||
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        u7.contains_key("al_format_sexp") ||
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            u7.contains_key("al_print") ||
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                u7.contains_key("al_print_err") ||
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    u7.contains_key("al_bytes_write_file") ||
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        u7.contains_key("al_try") ||
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            u7.contains_key("al_parse_lisp") ||
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                u7.contains_key("al_try_parse_lisp") ||
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    u7.contains_key("al_write_file") ||
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        u7.contains_key("al_write_stdout") ||
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            u7.contains_key("al_write_stderr") ||
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                u7.contains_key("al_sys_exec") ||
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    u7.contains_key("al_sys_stat") ||
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        u7.contains_key("al_sys_env") ||
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            u7.contains_key("al_sys_sleep_ms") ||
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                u7.contains_key("al_send") ||
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    u7.contains_key("al_monitor") ||
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        u7.contains_key("al_node_listen") ||
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            u7.contains_key("al_node_connect") ||
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                u7.contains_key("al_node_send") ||
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    u7.contains_key("al_pmap") ||
                                                                                                                                                                                                                                                                                                    (u7.contains_key("al_pfold") || (u7.contains_key("al_jit_call") || u7.contains_key("al_assoc")))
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
    );
    let u8 = (if al_truthy(needs_val) { map_put(u7, "AlVal", true) } else { u7 });
    if (map_keys(u8).len() == 0) {
        ""
    } else {
        concat("// Alien C++20 lightweight runtime declarations\n", xar_cpp_prelude_code(u8), "\n")
    }
}

/// Check whether `needle` appears in the tiny `prelude` first before scanning `body`.
pub fn xar_cpp_has_in_either(prelude: Val, body: Val, needle: Val) -> Val {
    al_or(xar_str_contains_p(prelude, needle), || xar_str_contains_p(body, needle))
}

/// Emit minimal standard C++20 `#include` headers, probing the small prelude before scanning `body`.
pub fn xar_cpp_render_includes(prelude: Val, body: Val) -> Val {
    let need_cmath = al_or(
        xar_str_contains_p(prelude, "std::isnan"),
        || al_or(
            xar_str_contains_p(prelude, "std::sqrt"),
            || al_or(
                xar_str_contains_p(prelude, "std::floor"),
                || al_or(
                    xar_str_contains_p(prelude, "std::ceil"),
                    || al_or(xar_str_contains_p(prelude, "std::round"), || xar_str_contains_p(prelude, "std::fabs"))
                )
            )
        )
    );
    let need_cstddef = al_or(
        xar_cpp_has_in_either(prelude, body, "std::size_t"),
        || xar_cpp_has_in_either(prelude, body, "std::nullptr_t")
    );
    let need_limits = xar_cpp_has_in_either(prelude, body, "std::numeric_limits");
    let need_stdexcept = al_or(
        xar_cpp_has_in_either(prelude, body, "std::runtime_error"),
        || xar_str_contains_p(prelude, "std::out_of_range")
    );
    let need_sv = xar_str_contains_p(prelude, "std::string_view");
    let need_tuple = al_or(
        xar_cpp_has_in_either(prelude, body, "std::tuple"),
        || xar_str_contains_p(body, "std::make_tuple")
    );
    let need_tt = al_or(
        xar_str_contains_p(prelude, "std::is_"),
        || al_or(
            xar_str_contains_p(prelude, "std::decay_t"),
            || al_or(
                xar_str_contains_p(prelude, "std::enable_if_t"),
                || al_or(
                    xar_str_contains_p(prelude, "std::conditional_t"),
                    || al_or(
                        xar_str_contains_p(body, "std::type_identity_t"),
                        || xar_str_contains_p(body, "std::decay_t")
                    )
                )
            )
        )
    );
    let need_concepts = al_or(
        xar_cpp_has_in_either(prelude, body, "std::convertible_to"),
        || xar_cpp_has_in_either(prelude, body, "std::same_as")
    );
    concat((if al_truthy(need_cmath) { "#include <cmath>\n" } else { "" }), (if al_truthy(need_concepts) { "#include <concepts>\n" } else { "" }), (if al_truthy(need_cstddef) { "#include <cstddef>\n" } else { "" }), "#include <cstdint>\n", "#include <functional>\n", (if al_truthy(need_limits) { "#include <limits>\n" } else { "" }), "#include <memory>\n", "#include <optional>\n", (if al_truthy(need_stdexcept) { "#include <stdexcept>\n" } else { "" }), "#include <string>\n", (if al_truthy(need_sv) { "#include <string_view>\n" } else { "" }), (if al_truthy(need_tuple) { "#include <tuple>\n" } else { "" }), (if al_truthy(need_tt) { "#include <type_traits>\n" } else { "" }), "#include <unordered_map>\n", "#include <utility>\n", "#include <variant>\n", "#include <vector>\n\n")
}

/// Emit the C++20 view summary header comment and optional file-level effect summary.
pub fn xar_cpp_render_banner(stats: Val) -> Val {
    let df = al_at(stats, 0);
    let st = al_at(stats, 1);
    let ef = al_at(stats, 2);
    let head_2 = concat("// [Alien pure view (cpp) | ", df.to_string(), " fns, ", st.to_string(), " structs | ", ef.to_string(), " effectful]\n");
    let eff = xar_format_effects(stats);
    let eff_line = (if eff.is_none() { "" } else { concat("// effects: ", eff, "\n") });
    concat(head_2, eff_line, "\n")
}

/// Record a PascalCase declared type name in `stbl`'s scope-keyed `__cpp_decl_types_*` set for C-C3 template-param disambiguation.
pub fn xar_cpp_record_decl_type(mod_pfx: Val, pname: Val, stbl: Val) -> Val {
    let key = (if mod_pfx.is_none() { "__cpp_decl_types_top" } else { concat("__cpp_decl_types_", mod_pfx) });
    let cur = stbl.get(key);
    let m = (if cur.is_none() { HashMap::new() } else { cur });
    map_put(stbl, key, map_put(m, pname, true))
}

/// Extract field type expressions (or `nil` for untyped fields) from a struct/variant field list.
pub fn xar_cpp_extract_field_tys(fields: Val, acc: Val) -> Val {
    if (!pairp(fields)) {
        reverse(acc)
    } else {
        let (_fs, has_ty, ty) = xar_split_typed_item(head(fields));
        xar_cpp_extract_field_tys(tail(fields), cons((if al_truthy(has_ty) { ty } else { None }), acc))
    }
}

/// Register `<struct>-<field>` accessor mappings (and boxed field flags for `->` access) in `stbl`.
pub fn xar_cpp_prescan_struct_accs(mod_pfx: Val, slow: Val, fields: Val, box_set: Val, kw: Val, stbl: Val) -> Val {
    if (!pairp(fields)) {
        stbl
    } else {
        let (fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        let fraw = fsym.to_string();
        let flow = string_downcase(fraw);
        let akey = if mod_pfx.is_none() {
            concat(slow, "-", flow)
        } else {
            concat(mod_pfx, "/", slow, "-", flow)
        };
        let cfld = xar_cpp_sanitize_ident(fraw, kw);
        let accs0 = stbl.get("__cpp_accs");
        let accs1 = map_put((if accs0.is_none() { HashMap::new() } else { accs0 }), akey, cfld);
        let s1 = map_put(stbl, "__cpp_accs", accs1);
        let is_bx = if al_truthy(has_ty) {
            if (!box_set.is_none()) {
                al_or(
                    if symbolp(ty) {
                        {
                            let (_b, nm) = xar_strip_bang(string_downcase(ty.to_string()));
                            box_set.contains_key(nm)
                        }
                    } else {
                        None
                    },
                    || if pairp(ty) {
                        if symbolp(head(ty)) {
                            {
                                let (_b, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
                                box_set.contains_key(hn)
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                )
            } else {
                None
            }
        } else {
            None
        };
        let s2 = if al_truthy(is_bx) {
            {
                let bx0 = s1.get("__cpp_acc_boxed");
                map_put(s1, "__cpp_acc_boxed", map_put((if bx0.is_none() { HashMap::new() } else { bx0 }), akey, true))
            }
        } else {
            s1
        };
        xar_cpp_prescan_struct_accs(mod_pfx, slow, tail(fields), box_set, kw, s2)
    }
}

/// Register a qualified predicate entry `(cons mod-pfx pshort)` under `pkey` in `stbl["__cpp_preds"]`.
pub fn xar_cpp_put_pred(pkey: Val, mod_pfx: Val, pshort: Val, stbl: Val) -> Val {
    let pm0 = stbl.get("__cpp_preds");
    map_put(stbl, "__cpp_preds", map_put((if pm0.is_none() { HashMap::new() } else { pm0 }), pkey, cons(mod_pfx, pshort)))
}

/// Collect lowercased names of all `struct`/`defstruct`/`data`/`deftype` declared in a scope for boxed-accessor prescan.
pub fn xar_cpp_prescan_scope_types(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (al_truthy(xar_str_eq2(head(f).to_string(), "struct", "defstruct")) ||
                al_truthy(xar_str_eq2(head(f).to_string(), "data", "deftype"))) &&
            (xar_proper_list_len(f) >= 2) &&
            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            let (_ts, traw, _tps) = xar_split_type_hdr(head(tail(f)));
            xar_cpp_prescan_scope_types(tail(forms), map_put(acc, string_downcase(traw), true))
        } else {
            xar_cpp_prescan_scope_types(tail(forms), acc)
        }
    }
}

/// Record C++20 generic/single/renamed ADT variant metadata, owner types, field types, qualified predicates, and declared type names in `stbl`.
pub fn xar_cpp_prescan_data_variants(vs: Val, mod_pfx: Val, tlow: Val, tname: Val, tps: Val, is_multi: Val, tarity: Val, box_set: Val, kw: Val, stbl: Val) -> Val {
    if (!pairp(vs)) {
        stbl
    } else {
        let v = head(vs);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let vlow = string_downcase(vraw);
        let vkey = (if mod_pfx.is_none() { vlow } else { concat(mod_pfx, "/", vlow) });
        let vshort0 = xar_cpp_decl_pascal(vraw, mod_pfx, stbl, kw);
        let same = ((tlow == vlow) || (xar_cpp_short_type_name(tname) == vshort0));
        let vshort = (if (al_truthy(same) && al_truthy(is_multi)) { concat(vshort0, "Variant") } else { vshort0 });
        let s0 = xar_cpp_record_decl_type(mod_pfx, vshort, xar_cpp_record_decl_type(mod_pfx, vshort0, map_put(stbl, concat("__cpp_vowner___adt_", vkey), tname)));
        let s1 = (if (al_truthy(same) && (!al_truthy(is_multi))) { map_put(s0, concat("__cpp_single___adt_", vkey), true) } else { (if (al_truthy(same) && al_truthy(is_multi)) { {
            let ren = if mod_pfx.is_none() {
                vshort
            } else {
                concat(xar_cpp_fmt_mod_path(mod_pfx, kw), "::", vshort)
            };
            map_put(s0, concat("__cpp_vrename___adt_", vkey), ren)
        } } else { s0 }) });
        let s2 = if (tarity > 0) {
            map_put(map_put(s1, concat("__cpp_vgeneric___adt_", vkey), tname), concat("__cpp_vtarity___adt_", vkey), tarity)
        } else {
            s1
        };
        let ftys = (if pairp(v) { xar_cpp_extract_field_tys(tail(v), None) } else { None });
        let s2b = if (pairp(v) && (!ftys.is_none())) {
            map_put(s2, concat("__cpp_vinfo___adt_", vkey), cons(tps, ftys))
        } else {
            s2
        };
        let s3 = if pairp(v) {
            xar_cpp_prescan_struct_accs(mod_pfx, vlow, tail(v), box_set, kw, s2b)
        } else {
            s2b
        };
        let pkey = (if mod_pfx.is_none() { concat(vlow, "-p") } else { concat(mod_pfx, "/", vlow, "-p") });
        let s4 = xar_cpp_put_pred(pkey, mod_pfx, vshort, s3);
        xar_cpp_prescan_data_variants(tail(vs), mod_pfx, tlow, tname, tps, is_multi, tarity, box_set, kw, s4)
    }
}

/// Prescan C++20 structs, ADTs, type aliases, field accessors, qualified predicates, `-> bool` functions, and param types into `stbl`.
pub fn xar_cpp_prescan_extras_loop(forms: Val, mod_pfx: Val, kw: Val, stbl: Val, cases: Val, scope_tys: Val, defined_tys: Val) -> Val {
    if forms.is_none() {
        stbl
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, stbl, cases, scope_tys, defined_tys)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mpfx = string_downcase(head(tail(f)).to_string());
                let mtys = xar_cpp_prescan_scope_types(tail(tail(f)), HashMap::new());
                let s1 = xar_cpp_prescan_extras_loop(tail(tail(f)), mpfx, kw, stbl, cases, mtys, HashMap::new());
                xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, s1, cases, scope_tys, defined_tys)
            } else if (al_truthy(xar_str_eq2(hn, "struct", "defstruct")) &&
                (flen >= 2) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_ssym, sraw, _tps) = xar_split_type_hdr(head(tail(f)));
                let slow = string_downcase(sraw);
                let menv = xar_env_with_mod(xar_cpp_env_empty(stbl), mod_pfx, HashMap::new(), HashMap::new());
                let sshort = xar_cpp_decl_pascal(sraw, mod_pfx, stbl, kw);
                let fields = xar_struct_fields_ctx(f, stbl, HashMap::new(), xar_env_to_mod_ctx(menv));
                let undef_set = map_put(xar_cpp_diff_sets(map_keys(scope_tys), defined_tys, HashMap::new()), slow, true);
                let s0 = xar_cpp_record_decl_type(mod_pfx, sshort, stbl);
                let s1 = xar_cpp_prescan_struct_accs(mod_pfx, slow, fields, undef_set, kw, s0);
                let pkey = (if mod_pfx.is_none() { concat(slow, "-p") } else { concat(mod_pfx, "/", slow, "-p") });
                let s2 = xar_cpp_put_pred(pkey, mod_pfx, sshort, s1);
                xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, s2, cases, scope_tys, map_put(defined_tys, slow, true))
            } else if (al_truthy(xar_str_eq2(hn, "data", "deftype")) &&
                (flen >= 2) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_tsym, traw, tps0) = xar_split_type_hdr(head(tail(f)));
                let (vtps, _evs) = xar_partition_tparams(tps0);
                let vs = tail(tail(f));
                let tlow = string_downcase(traw);
                let stbl0 = if (hn == "deftype") {
                    xar_prescan_data_variants(tlow, vs, stbl, cases, mod_pfx)
                } else {
                    stbl
                };
                let tshort = xar_cpp_decl_pascal(traw, mod_pfx, stbl0, kw);
                let tname = if mod_pfx.is_none() {
                    tshort
                } else {
                    concat(xar_cpp_fmt_mod_path(mod_pfx, kw), "::", tshort)
                };
                let is_multi = (pairp(vs) && pairp(tail(vs)));
                let tarity = xar_proper_list_len(vtps);
                let undef_set = map_put(xar_cpp_diff_sets(map_keys(scope_tys), defined_tys, HashMap::new()), tlow, true);
                let s0 = xar_cpp_record_decl_type(mod_pfx, tshort, stbl0);
                let s0b = if (tarity == 0) {
                    xar_cpp_put_pred((if mod_pfx.is_none() { concat(tlow, "-p") } else { concat(mod_pfx, "/", tlow, "-p") }), mod_pfx, tshort, s0)
                } else {
                    s0
                };
                let s1 = xar_cpp_prescan_data_variants(vs, mod_pfx, tlow, tname, vtps, is_multi, tarity, undef_set, kw, s0b);
                xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, s1, cases, scope_tys, map_put(defined_tys, tlow, true))
            } else if ((hn == "type") &&
                (flen >= 3) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_tsym, traw, tps) = xar_split_type_hdr(head(tail(f)));
                let cname = xar_cpp_decl_pascal(traw, mod_pfx, stbl, kw);
                let s0 = xar_cpp_record_decl_type(mod_pfx, cname, stbl);
                let s1 = if tps.is_none() {
                    {
                        let menv = xar_env_with_mod(xar_cpp_env_empty(s0), mod_pfx, HashMap::new(), HashMap::new());
                        let rhs = xar_cpp_render_type(head(tail(tail(f))), kw, menv, s0);
                        let al0 = s0.get("__cpp_aliases");
                        let al1 = (if al0.is_none() { HashMap::new() } else { al0 });
                        let al2 = if mod_pfx.is_none() {
                            map_put(al1, cname, rhs)
                        } else {
                            map_put(map_put(al1, concat(mod_pfx, "::", cname), rhs), concat(xar_cpp_fmt_mod_path(mod_pfx, kw), "::", cname), rhs)
                        };
                        map_put(s0, "__cpp_aliases", al2)
                    }
                } else {
                    s0
                };
                xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, s1, cases, scope_tys, defined_tys)
            } else if ((flen >= 3) &&
                ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                al_truthy(xar_fn_hdr_p(head(tail(f))))) {
                let (_fsym, fraw, tps0) = xar_split_fn_hdr(head(tail(f)));
                let (vtps, evs) = xar_partition_tparams(tps0);
                let params = head(tail(tail(f)));
                let rest = tail(tail(tail(f)));
                let evset = (if evs.is_none() { None } else { xar_tparam_strs_to_set(evs, HashMap::new()) });
                let vtpset = (if vtps.is_none() { None } else { xar_tparam_strs_to_set(vtps, HashMap::new()) });
                let ptys = (if pairp(params) { xar_go_extract_param_tys(params, stbl, None) } else { None });
                let flow = string_downcase(fraw);
                let fkey = (if mod_pfx.is_none() { flow } else { concat(mod_pfx, "/", flow) });
                let s1 = if ptys.is_none() {
                    stbl
                } else {
                    {
                        let pm0 = stbl.get("__cpp_fn_ptys");
                        map_put(stbl, "__cpp_fn_ptys", map_put((if pm0.is_none() { HashMap::new() } else { pm0 }), fkey, vec![mod_pfx, vtpset, ptys]))
                    }
                };
                let (has_ret, raw_ret, _hc, _cs, _rq, _en, _dc, _body) = xar_split_defun_parts_ev(rest, evset);
                let is_bool = if al_truthy(has_ret) {
                    if symbolp(raw_ret) {
                        xar_str_eq2(string_downcase(raw_ret.to_string()), "bool", "boolean")
                    } else {
                        None
                    }
                } else {
                    None
                };
                let is_opt = if al_truthy(has_ret) {
                    (
                        pairp(raw_ret) &&
                        (symbolp(head(raw_ret)) && (string_downcase(head(raw_ret).to_string()) == "?"))
                    )
                } else {
                    None
                };
                let menv = if mod_pfx.is_none() {
                    xar_cpp_env_empty(s1)
                } else {
                    xar_env_with_mod(xar_cpp_env_empty(s1), mod_pfx, HashMap::new(), HashMap::new())
                };
                let is_lst = (if al_truthy(has_ret) { xar_cpp_alien_ty_is_list_p(raw_ret, menv, s1) } else { None });
                let s2 = if al_truthy(is_bool) {
                    {
                        let bm0 = s1.get("__cpp_fn_bool");
                        map_put(s1, "__cpp_fn_bool", map_put((if bm0.is_none() { HashMap::new() } else { bm0 }), fkey, true))
                    }
                } else {
                    s1
                };
                let s3 = if al_truthy(is_opt) {
                    {
                        let om0 = s2.get("__cpp_fn_opt");
                        map_put(s2, "__cpp_fn_opt", map_put((if om0.is_none() { HashMap::new() } else { om0 }), fkey, true))
                    }
                } else {
                    s2
                };
                let s4 = if al_truthy(is_lst) {
                    {
                        let lm0 = s3.get("__cpp_fn_list");
                        map_put(s3, "__cpp_fn_list", map_put((if lm0.is_none() { HashMap::new() } else { lm0 }), fkey, true))
                    }
                } else {
                    s3
                };
                xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, s4, cases, scope_tys, defined_tys)
            } else {
                xar_cpp_prescan_extras_loop(rem, mod_pfx, kw, stbl, cases, scope_tys, defined_tys)
            }
        }
    }
}

/// Entrypoint for C++20 extra prescan collecting scope types, aliases, accessors, predicates, and function signatures.
pub fn xar_cpp_prescan_extras(forms: Val, mod_pfx: Val, kw: Val, stbl: Val, cases: Val) -> Val {
    let stys = xar_cpp_prescan_scope_types(forms, HashMap::new());
    xar_cpp_prescan_extras_loop(forms, mod_pfx, kw, stbl, cases, stys, HashMap::new())
}

/// Full C++20 rendering pipeline combining prescan, injective mangling, scope ordering, forward decls, single-pass prelude, includes, and UTF-8 hygiene.
pub fn xar_render_cpp_program_full(forms: Val, annotate: Val, cases: Val, docs: Val) -> Val {
    let r = {
        let stats = xar_prescan_with_cases(forms, cases);
        let stbl_base = al_at(stats, 7);
        let kw = xar_cpp_build_mangle(forms, stbl_base);
        let stbl0 = xar_fix_pascal_collisions(map_put(stbl_base, "__kw_cpp", kw));
        let stbl = xar_cpp_prescan_extras(forms, None, kw, stbl0, cases);
        let banner = xar_cpp_render_banner(stats);
        let env0 = xar_cpp_env_seed_top_defs(forms, xar_cpp_env_empty(stbl));
        let body = xar_cpp_render_scope(forms, env0, stbl, annotate, docs, "t:");
        let prelude = xar_cpp_render_prelude(body);
        let incs = xar_cpp_render_includes(prelude, body);
        let full = concat(prelude, body);
        let out = xar_cpp_fix_utf8((if (body.len() == 0) { concat(banner, incs) } else { concat(banner, incs, full) }));
        vec![out, al_at(stats, 0), al_at(stats, 1), al_at(stats, 2), xar_count_lines(out)]
    };
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))
}

/// Render parsed Alien forms to C++20 without raw-source docblocks.
pub fn xar_render_cpp_program(forms: Val, annotate: Val, cases: Val) -> Val {
    xar_render_cpp_program_full(forms, annotate, cases, HashMap::new())
}

/// Render an Alien file to C++20 using raw source text to preserve declaration casing and `///` docblocks.
pub fn xar_render_cpp_program_src(src: Val, forms: Val, annotate: Val) -> Val {
    xar_render_cpp_program_full(forms, annotate, xar_scan_decl_cases(src), xar_scan_docblocks(src))
}

